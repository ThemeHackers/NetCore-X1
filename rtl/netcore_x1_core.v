`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_x1_core (
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire                     s_tvalid,
    output wire                     s_tready,
    input  wire [511:0]             s_tdata,
    input  wire [63:0]              s_tkeep,
    input  wire                     s_tlast,
    output wire                     m_tvalid,
    input  wire                     m_tready,
    output wire [511:0]             m_tdata,
    output wire [63:0]              m_tkeep,
    output wire                     m_tlast,
    input  wire                     cfg_tcam_we,
    input  wire                     cfg_tcam_shadow,
    input  wire [`TCAM_BANK_W-1:0]  cfg_tcam_bank,
    input  wire [`TCAM_ENTRY_W-1:0] cfg_tcam_entry,
    input  wire [`TCAM_KEY_W-1:0]   cfg_tcam_key,
    input  wire [`TCAM_KEY_W-1:0]   cfg_tcam_mask,
    input  wire                     cfg_tcam_valid,
    input  wire [1:0]               cfg_tcam_op,
    input  wire [1:0]               cfg_tcam_off,
    input  wire                     cfg_swap,
    input  wire                     cfg_lpm_we,
    input  wire [31:0]              cfg_lpm_prefix,
    input  wire [5:0]               cfg_lpm_plen,
    input  wire [7:0]               cfg_lpm_egress,
    input  wire [`LPM_IDX_W-1:0]    cfg_lpm_index,
    input  wire                     cfg_lpm_valid,
    input  wire                     cfg_crypto_we,
    input  wire [31:0]              cfg_crypto_ip,
    input  wire [15:0]              cfg_crypto_dport,
    input  wire [`CRYPTO_IDX_W-1:0] cfg_crypto_index,
    input  wire                     cfg_crypto_valid,
    output wire                     dbg_drop_pulse,
    output wire                     dbg_done_pulse,
    output wire [1:0]               dbg_offload,
    output wire [7:0]               dbg_egress,
    output wire                     dbg_active_shadow,
    output wire [`TCAM_IDX_W-1:0]   dbg_tcam_idx
);
    reg                  in_active;
    reg [`BUF_LEN_W-1:0] beat_cnt;
    reg [`BUF_PTR_W-1:0] cur_ptr;

    wire [`BUF_PTR_W-1:0] buf_alloc_ptr;
    wire                  buf_alloc_empty;
    wire                  buf_beat_full;
    wire                  beat_is_first = !in_active;
    wire                  accept_beat   = s_tvalid && s_tready;

    assign s_tready = ~buf_beat_full & (~beat_is_first | ~buf_alloc_empty);

    integer kk;
    reg [6:0] in_keep_cnt;
    always @* begin
        in_keep_cnt = 7'd0;
        for (kk = 0; kk < 64; kk = kk + 1)
            if (s_tkeep[63-kk])
                in_keep_cnt = in_keep_cnt + 7'd1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            in_active <= 1'b0;
            beat_cnt  <= {`BUF_LEN_W{1'b0}};
            cur_ptr   <= {`BUF_PTR_W{1'b0}};
        end else if (accept_beat) begin
            if (beat_is_first)
                cur_ptr <= buf_alloc_ptr;
            if (s_tlast) begin
                in_active <= 1'b0;
                beat_cnt  <= {`BUF_LEN_W{1'b0}};
            end else begin
                in_active <= 1'b1;
                beat_cnt  <= beat_cnt + {{(`BUF_LEN_W-1){1'b0}}, 1'b1};
            end
        end
    end

    wire                  buf_head_valid;
    wire                  buf_head_committed;
    wire                  buf_rd_valid;
    wire [`BUF_PTR_W-1:0] buf_head_ptr;
    wire [`BUF_LEN_W-1:0] buf_beats;
    wire [6:0]            buf_lastkeep;
    wire [511:0]          buf_rd_data;
    wire                  dep_pop;
    wire                  dep_free;

    pkt_buffer_ctrl #(
        .BEAT_ADDR_W(6),
        .PTR_W(`BUF_PTR_W)
    ) u_buf (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_en(accept_beat && beat_is_first),
        .alloc_ptr(buf_alloc_ptr),
        .alloc_empty(buf_alloc_empty),
        .wr_en(accept_beat),
        .wr_data(s_tdata),
        .beat_full(buf_beat_full),
        .commit_en(accept_beat && s_tlast),
        .commit_ptr(beat_is_first ? buf_alloc_ptr : cur_ptr),
        .commit_beats(beat_cnt + {{(`BUF_LEN_W-1){1'b0}}, 1'b1}),
        .commit_lastkeep(in_keep_cnt),
        .head_ptr(buf_head_ptr),
        .head_beats(buf_beats),
        .head_lastkeep(buf_lastkeep),
        .head_valid(buf_head_valid),
        .head_committed(buf_head_committed),
        .pop_beat_en(dep_pop),
        .rd_data(buf_rd_data),
        .rd_valid(buf_rd_valid),
        .free_en(dep_free)
    );

    wire              par_valid;
    wire [`PHV_W-1:0] par_phv;

    netcore_parser_512b u_parser (
        .clk(clk),
        .rst_n(rst_n),
        .s_tvalid(accept_beat && beat_is_first),
        .s_hdr_data({s_tdata[511:240], s_tdata[223:208]}),
        .s_tkeep(s_tkeep),
        .s_tlast(s_tlast),
        .s_pkt_ptr(buf_alloc_ptr),
        .s_beat_is_first(beat_is_first),
        .phv_valid(par_valid),
        .phv(par_phv)
    );

    wire                   tcam_hit;
    wire                   tcam_valid;
    wire [1:0]             tcam_op;
    wire [1:0]             tcam_off;
    wire [`TCAM_IDX_W-1:0] tcam_idx;

    tcam_acl_lookup u_tcam (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(par_valid),
        .lookup_key({par_phv[`PHV_IPDST +: 32], par_phv[`PHV_DPORT +: 16], par_phv[`PHV_PROTO +: 8]}),
        .hit_o(tcam_hit),
        .op_o(tcam_op),
        .offload_o(tcam_off),
        .index_o(tcam_idx),
        .valid_o(tcam_valid),
        .cfg_we(cfg_tcam_we),
        .cfg_shadow(cfg_tcam_shadow),
        .cfg_bank(cfg_tcam_bank),
        .cfg_entry(cfg_tcam_entry),
        .cfg_key(cfg_tcam_key),
        .cfg_mask(cfg_tcam_mask),
        .cfg_valid_i(cfg_tcam_valid),
        .cfg_op(cfg_tcam_op),
        .cfg_offload(cfg_tcam_off),
        .swap_req(cfg_swap),
        .active_shadow_o(dbg_active_shadow)
    );

    assign dbg_tcam_idx = tcam_idx;

    wire              s1_valid;
    wire [`PHV_W-1:0] s1_phv;

    netcore_ma_stage1_acl #(.TCAM_LATENCY(`TCAM_LATENCY)) u_stage1 (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(par_valid),
        .in_phv(par_phv),
        .tcam_valid(tcam_valid),
        .tcam_hit(tcam_hit),
        .tcam_op(tcam_op),
        .tcam_offload(tcam_off),
        .out_valid(s1_valid),
        .out_phv(s1_phv)
    );

    wire       lpm_hit;
    wire       lpm_valid;
    wire [7:0] lpm_egress;

    lpm_ipv4_lookup #(.IDX_W(`LPM_IDX_W)) u_lpm (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(s1_valid),
        .lookup_ip(s1_phv[`PHV_IPDST +: 32]),
        .hit_o(lpm_hit),
        .egress_o(lpm_egress),
        .valid_o(lpm_valid),
        .cfg_we(cfg_lpm_we),
        .cfg_prefix(cfg_lpm_prefix),
        .cfg_plen(cfg_lpm_plen),
        .cfg_egress(cfg_lpm_egress),
        .cfg_index(cfg_lpm_index),
        .cfg_valid_i(cfg_lpm_valid)
    );

    wire               s2_valid;
    wire               s2_l4_valid;
    wire [31:0]        s2_ip_dst;
    wire [15:0]        s2_dport;
    wire [`DESC_W-1:0] s2_desc;

    netcore_ma_stage2_lpm #(.LPM_LATENCY(1)) u_stage2 (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(s1_valid),
        .in_phv(s1_phv),
        .lpm_valid(lpm_valid),
        .lpm_hit(lpm_hit),
        .lpm_egress(lpm_egress),
        .out_valid(s2_valid),
        .out_l4_valid(s2_l4_valid),
        .out_ip_dst(s2_ip_dst),
        .out_dport(s2_dport),
        .out_desc(s2_desc)
    );

    wire cry_hit;
    wire cry_valid;

    crypto_policy_exact #(.IDX_W(`CRYPTO_IDX_W)) u_crypto (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(s2_valid),
        .lookup_ip(s2_ip_dst),
        .lookup_dport(s2_dport),
        .lookup_l4_valid(s2_l4_valid),
        .hit_o(cry_hit),
        .valid_o(cry_valid),
        .cfg_we(cfg_crypto_we),
        .cfg_ip(cfg_crypto_ip),
        .cfg_dport(cfg_crypto_dport),
        .cfg_index(cfg_crypto_index),
        .cfg_valid_i(cfg_crypto_valid)
    );

    reg               s3_dly_v;
    reg [`DESC_W-1:0] s3_dly_desc;
    reg               s3_valid;
    reg [`DESC_W-1:0] s3_desc;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s3_dly_v    <= 1'b0;
            s3_dly_desc <= {`DESC_W{1'b0}};
            s3_valid    <= 1'b0;
            s3_desc     <= {`DESC_W{1'b0}};
        end else begin
            s3_dly_v    <= s2_valid;
            s3_dly_desc <= s2_desc;
            s3_valid    <= s3_dly_v;
            s3_desc     <= s3_dly_desc;
            if (s3_dly_v) begin
                if (s3_dly_desc[`DESC_DROP]) begin
                    s3_desc[`DESC_EGRESS +: 8] <= 8'd0;
                end else if (cry_valid && cry_hit) begin
                    s3_desc[`DESC_OFFLOAD +: 2] <= s3_dly_desc[`DESC_OFFLOAD +: 2] | `OFFLOAD_CRYPTO;
                end
            end
        end
    end

    reg [`DESC_W-1:0]    desc_mem [0:`BUF_PKT_SLOTS-1];
    reg [`BUF_PTR_W-1:0] desc_rptr;
    reg [`BUF_PTR_W-1:0] desc_wptr;
    reg [`BUF_PTR_W:0]   desc_cnt;

    localparam [`BUF_PTR_W:0] DESC_DEPTH_C = {{`BUF_PTR_W{1'b0}}, 1'b1} << `BUF_PTR_W;

    wire dep_ready;
    wire desc_valid = (desc_cnt != {(`BUF_PTR_W+1){1'b0}});
    wire desc_full  = (desc_cnt == DESC_DEPTH_C);
    wire desc_pop   = desc_valid && dep_ready;
    wire desc_push  = s3_valid && (!desc_full || desc_pop);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            desc_rptr <= {`BUF_PTR_W{1'b0}};
            desc_wptr <= {`BUF_PTR_W{1'b0}};
            desc_cnt  <= {(`BUF_PTR_W+1){1'b0}};
        end else begin
            if (desc_push) begin
                desc_mem[desc_wptr] <= s3_desc;
                desc_wptr           <= desc_wptr + {{(`BUF_PTR_W-1){1'b0}}, 1'b1};
            end
            if (desc_pop) begin
                desc_rptr <= desc_rptr + {{(`BUF_PTR_W-1){1'b0}}, 1'b1};
            end
            case ({desc_push, desc_pop})
                2'b10:   desc_cnt <= desc_cnt + {{`BUF_PTR_W{1'b0}}, 1'b1};
                2'b01:   desc_cnt <= desc_cnt - {{`BUF_PTR_W{1'b0}}, 1'b1};
                default: desc_cnt <= desc_cnt;
            endcase
        end
    end

    netcore_deparser_512b u_dep (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(desc_valid),
        .in_ready(dep_ready),
        .in_desc(desc_mem[desc_rptr]),
        .buf_head_ptr(buf_head_ptr),
        .buf_beats(buf_beats),
        .buf_lastkeep(buf_lastkeep),
        .buf_head_valid(buf_head_valid),
        .buf_head_committed(buf_head_committed),
        .buf_rd_data(buf_rd_data),
        .buf_rd_valid(buf_rd_valid),
        .buf_pop(dep_pop),
        .buf_free(dep_free),
        .m_tvalid(m_tvalid),
        .m_tready(m_tready),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .drop_pulse(dbg_drop_pulse),
        .done_pulse(dbg_done_pulse),
        .last_offload(dbg_offload),
        .last_egress(dbg_egress)
    );
endmodule
