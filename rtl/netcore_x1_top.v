`timescale 1ns/1ps
// netcore_x1_top.v - Single-pipe datapath (parser->TCAM->LPM->crypto->deparser)
// and the dual-pipe wrapper: two independent pipes sharing one CDC async FIFO
// whose decoded commands broadcast to both pipes. Measured latency: see
// reports/verification_report.md (13 cycles, input beat to first output beat).
`include "netcore_pkg.vh"

// Two modules in one file by design (single-pipe + dual-pipe wrapper).
/* verilator lint_off DECLFILENAME */
module netcore_x1_single_pipe (
    input  wire                         clk,
    input  wire                         rst_n,
    // AXI-Stream input/output (512-bit, byte0 = MSB)
    input  wire                         s_tvalid,
    output wire                         s_tready,
    input  wire [511:0]                 s_tdata,
    input  wire [63:0]                  s_tkeep,
    input  wire                         s_tlast,
    output wire                         m_tvalid,
    input  wire                         m_tready,
    output wire [511:0]                 m_tdata,
    output wire [63:0]                  m_tkeep,
    output wire                         m_tlast,
    // table config (synchronous to clk; broadcast by wrapper CDC decoder)
    input  wire                         cfg_tcam_we,
    input  wire                         cfg_tcam_shadow,
    input  wire [2:0]                   cfg_tcam_bank,
    input  wire [8:0]                   cfg_tcam_entry,
    input  wire [`TCAM_KEY_W-1:0]       cfg_tcam_key,
    input  wire [`TCAM_KEY_W-1:0]       cfg_tcam_mask,
    input  wire                         cfg_tcam_valid,
    input  wire [1:0]                   cfg_tcam_op,
    input  wire [1:0]                   cfg_tcam_off,
    input  wire                         cfg_swap,
    input  wire                         cfg_lpm_we,
    input  wire [31:0]                  cfg_lpm_prefix,
    input  wire [5:0]                   cfg_lpm_plen,
    input  wire [7:0]                   cfg_lpm_egress,
    input  wire [7:0]                   cfg_lpm_index,
    input  wire                         cfg_lpm_valid,
    input  wire                         cfg_crypto_we,
    input  wire [31:0]                  cfg_crypto_ip,
    input  wire [15:0]                  cfg_crypto_dport,
    input  wire [7:0]                   cfg_crypto_index,
    input  wire                         cfg_crypto_valid,
    // observability
    output wire                         dbg_drop_pulse,
    output wire                         dbg_done_pulse,
    output wire [1:0]                   dbg_offload,
    output wire [7:0]                   dbg_egress,
    output wire                         dbg_active_shadow
);
    // ---------- input beat tracking / buffer allocation ----------
    reg        in_active;
    reg [7:0]  beat_cnt;
    reg [7:0]  cur_ptr;
    wire       beat_is_first = !in_active;
    wire [7:0] buf_alloc_ptr;      // from pkt_buffer_ctrl below (declared here: used above)
    wire       buf_alloc_empty;
    assign s_tready = ~buf_alloc_empty | ~beat_is_first;

    integer kk;
    reg [6:0] in_keep_cnt;
    always @* begin
        in_keep_cnt = 7'd0;
        for (kk = 0; kk < 64; kk = kk + 1)
            if (s_tkeep[63-kk]) in_keep_cnt = in_keep_cnt + 7'd1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            in_active <= 1'b0; beat_cnt <= 8'd0; cur_ptr <= 8'd0;
        end else if (s_tvalid && s_tready) begin
            if (beat_is_first)
                cur_ptr <= buf_alloc_ptr;
            if (s_tlast) begin
                in_active <= 1'b0; beat_cnt <= 8'd0;
            end else begin
                in_active <= 1'b1;
                beat_cnt <= beat_cnt + 8'd1;
            end
        end
    end

    // ---------- packet buffer ----------
    wire       buf_head_valid, buf_head_committed, buf_rd_valid;
    wire [7:0] buf_head_ptr, buf_beats;
    wire [6:0] buf_lastkeep;
    wire [511:0] buf_rd_data;
    wire       dep_pop, dep_free;

    pkt_buffer_ctrl #(.BEAT_DEPTH(64), .PKT_SLOTS(16)) u_buf (
        .clk(clk), .rst_n(rst_n),
        .alloc_en(s_tvalid && s_tready && beat_is_first),
        .alloc_ptr(buf_alloc_ptr), .alloc_empty(buf_alloc_empty),
        .wr_en(s_tvalid && s_tready && !beat_is_first),
        .wr_data(s_tdata),
        .commit_en(s_tvalid && s_tready && s_tlast),
        .commit_ptr(beat_is_first ? buf_alloc_ptr : cur_ptr),
        .commit_beats(beat_cnt + 8'd1),
        .commit_lastkeep(in_keep_cnt),
        .head_ptr(buf_head_ptr), .head_beats(buf_beats),
        .head_lastkeep(buf_lastkeep), .head_valid(buf_head_valid),
        .head_committed(buf_head_committed),
        .pop_beat_en(dep_pop), .rd_data(buf_rd_data), .rd_valid(buf_rd_valid),
        .free_en(dep_free)
    );

    // ---------- parser ----------
    wire        par_valid;
    wire [`PHV_W-1:0] par_phv;
    // Parser ready intentionally unconnected; pipe generates its own s_tready.
    /* verilator lint_off PINCONNECTEMPTY */
    netcore_parser_512b u_parser (
        .clk(clk), .rst_n(rst_n),
        .s_tvalid(s_tvalid && s_tready), .s_tready(), // ready internal
        .s_tdata(s_tdata), .s_tkeep(s_tkeep), .s_tlast(s_tlast),
        .s_pkt_ptr(buf_alloc_ptr), .s_beat_is_first(beat_is_first),
        .phv_valid(par_valid), .phv(par_phv)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    // ---------- TCAM + Stage1 ----------
    wire        tcam_hit, tcam_valid;
    wire [1:0]  tcam_op, tcam_off;
    wire [11:0] tcam_idx;
    tcam_acl_lookup u_tcam (
        .clk(clk), .rst_n(rst_n),
        .lookup_valid(par_valid),
        .lookup_key({par_phv[`PHV_IPDST +: 32], par_phv[`PHV_DPORT +: 16],
                     par_phv[`PHV_PROTO +: 8]}),
        .hit_o(tcam_hit), .op_o(tcam_op), .offload_o(tcam_off),
        .index_o(tcam_idx), .valid_o(tcam_valid),
        .cfg_we(cfg_tcam_we), .cfg_shadow(cfg_tcam_shadow),
        .cfg_bank(cfg_tcam_bank), .cfg_entry(cfg_tcam_entry),
        .cfg_key(cfg_tcam_key), .cfg_mask(cfg_tcam_mask),
        .cfg_valid_i(cfg_tcam_valid), .cfg_op(cfg_tcam_op),
        .cfg_offload(cfg_tcam_off),
        .swap_req(cfg_swap), .active_shadow_o(dbg_active_shadow)
    );
    wire        s1_valid;
    wire [`PHV_W-1:0] s1_phv;
    netcore_ma_stage1_acl #(.TCAM_LATENCY(`TCAM_LATENCY)) u_stage1 (
        .clk(clk), .rst_n(rst_n),
        .in_valid(par_valid), .in_phv(par_phv),
        .tcam_valid(tcam_valid), .tcam_hit(tcam_hit),
        .tcam_op(tcam_op), .tcam_offload(tcam_off),
        .out_valid(s1_valid), .out_phv(s1_phv)
    );

    // ---------- LPM + Stage2 ----------
    wire lpm_hit, lpm_valid;
    wire [7:0] lpm_egress;
    lpm_ipv4_lookup #(.DEPTH(16)) u_lpm (
        .clk(clk), .rst_n(rst_n),
        .lookup_valid(s1_valid), .lookup_ip(s1_phv[`PHV_IPDST +: 32]),
        .hit_o(lpm_hit), .egress_o(lpm_egress), .valid_o(lpm_valid),
        .cfg_we(cfg_lpm_we), .cfg_prefix(cfg_lpm_prefix),
        .cfg_plen(cfg_lpm_plen), .cfg_egress(cfg_lpm_egress),
        .cfg_index(cfg_lpm_index), .cfg_valid_i(cfg_lpm_valid)
    );
    wire        s2_valid;
    wire [`PHV_W-1:0] s2_phv;
    netcore_ma_stage2_lpm #(.LPM_LATENCY(1)) u_stage2 (
        .clk(clk), .rst_n(rst_n),
        .in_valid(s1_valid), .in_phv(s1_phv),
        .lpm_valid(lpm_valid), .lpm_hit(lpm_hit), .lpm_egress(lpm_egress),
        .out_valid(s2_valid), .out_phv(s2_phv)
    );

    // ---------- Crypto policy (Stage3 table) + top delay/apply ----------
    wire cry_hit, cry_valid;
    crypto_policy_exact #(.DEPTH(16)) u_crypto (
        .clk(clk), .rst_n(rst_n),
        .lookup_valid(s2_valid), .lookup_ip(s2_phv[`PHV_IPDST +: 32]),
        .lookup_dport(s2_phv[`PHV_DPORT +: 16]),
        .lookup_l4_valid(s2_phv[`PHV_L4VALID]),
        .hit_o(cry_hit), .valid_o(cry_valid),
        .cfg_we(cfg_crypto_we), .cfg_ip(cfg_crypto_ip),
        .cfg_dport(cfg_crypto_dport), .cfg_index(cfg_crypto_index),
        .cfg_valid_i(cfg_crypto_valid)
    );
    reg                  s3_dly_v;
    reg [`PHV_W-1:0]     s3_dly_phv;
    reg                  s3_valid;
    reg [`PHV_W-1:0]     s3_phv;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s3_dly_v <= 0; s3_dly_phv <= 0;
            s3_valid <= 0; s3_phv <= 0;
        end else begin
            s3_dly_v   <= s2_valid;
            s3_dly_phv <= s2_phv;
            s3_valid   <= s3_dly_v;
            s3_phv     <= s3_dly_phv;
            if (s3_dly_v) begin
                if (s3_dly_phv[`PHV_DROP] || s3_dly_phv[`PHV_PDROP] ||
                    !s3_dly_phv[`PHV_ISIPV4]) begin
                    // drop-lock: crypto bit is NOT set on dropped packets
                    s3_phv[`PHV_EGRESS +: 8] <= 8'd0;
                end else if (cry_valid && cry_hit) begin
                    s3_phv[`PHV_OFFLOAD +: 2] <=
                        s3_dly_phv[`PHV_OFFLOAD +: 2] |
                        {1'b0, 1'b1}; // OFFLOAD_BIT_CRYPTO = bit0
                end
            end
        end
    end

    // Descriptor skid FIFO (Stage3 -> deparser), depth 16.
    reg [`PHV_W-1:0] desc_mem [0:15];
    reg [3:0] desc_rptr, desc_wptr;
    reg [4:0] desc_cnt;
    wire        dep_ready;
    wire        desc_valid = (desc_cnt != 5'd0);
    wire        desc_pop   = desc_valid && dep_ready;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            desc_rptr <= 0; desc_wptr <= 0; desc_cnt <= 0;
        end else begin
            if (s3_valid && ((desc_cnt < 5'd16) || desc_pop)) begin
                desc_mem[desc_wptr] <= s3_phv;
                desc_wptr <= desc_wptr + 4'd1;
            end
            if (desc_pop)
                desc_rptr <= desc_rptr + 4'd1;
            case ({s3_valid, desc_pop})
                2'b10: desc_cnt <= desc_cnt + 5'd1;
                2'b01: desc_cnt <= desc_cnt - 5'd1;
                default: desc_cnt <= desc_cnt;
            endcase
        end
    end

    // ---------- deparser ----------
    netcore_deparser_512b u_dep (
        .clk(clk), .rst_n(rst_n),
        .in_valid(desc_valid), .in_ready(dep_ready),
        .in_phv(desc_mem[desc_rptr]),
        .buf_head_ptr(buf_head_ptr), .buf_beats(buf_beats),
        .buf_lastkeep(buf_lastkeep), .buf_head_valid(buf_head_valid),
        .buf_head_committed(buf_head_committed),
        .buf_rd_data(buf_rd_data), .buf_rd_valid(buf_rd_valid),
        .buf_pop(dep_pop), .buf_free(dep_free),
        .m_tvalid(m_tvalid), .m_tready(m_tready), .m_tdata(m_tdata),
        .m_tkeep(m_tkeep), .m_tlast(m_tlast),
        .drop_pulse(dbg_drop_pulse), .done_pulse(dbg_done_pulse),
        .last_offload(dbg_offload), .last_egress(dbg_egress)
    );
    // keep tcam_idx observable to synthesis tools (not functionally used)
    wire unused_tcam_idx = &tcam_idx;
endmodule

// Wrapper is the lint top; legacy parser is a separate reference module.
/* verilator lint_off MULTITOP */
module netcore_x1_top (
    input  wire                         clk,        // data plane 1.0 GHz (target)
    input  wire                         rst_n,
    input  wire                         cfg_clk,    // control plane 500 MHz (target)
    input  wire                         cfg_rst_n,
    input  wire                         cdc_wr_en,
    input  wire [`CMD_W-1:0]            cdc_wr_data,
    output wire                         cdc_wr_full,
    // pipe 0
    input  wire                         s0_tvalid,
    output wire                         s0_tready,
    input  wire [511:0]                 s0_tdata,
    input  wire [63:0]                  s0_tkeep,
    input  wire                         s0_tlast,
    output wire                         m0_tvalid,
    input  wire                         m0_tready,
    output wire [511:0]                 m0_tdata,
    output wire [63:0]                  m0_tkeep,
    output wire                         m0_tlast,
    output wire                         dbg0_drop_pulse,
    output wire                         dbg0_done_pulse,
    output wire [1:0]                   dbg0_offload,
    output wire [7:0]                   dbg0_egress,
    output wire                         dbg0_active_shadow,
    // pipe 1
    input  wire                         s1_tvalid,
    output wire                         s1_tready,
    input  wire [511:0]                 s1_tdata,
    input  wire [63:0]                  s1_tkeep,
    input  wire                         s1_tlast,
    output wire                         m1_tvalid,
    input  wire                         m1_tready,
    output wire [511:0]                 m1_tdata,
    output wire [63:0]                  m1_tkeep,
    output wire                         m1_tlast,
    output wire                         dbg1_drop_pulse,
    output wire                         dbg1_done_pulse,
    output wire [1:0]                   dbg1_offload,
    output wire [7:0]                   dbg1_egress,
    output wire                         dbg1_active_shadow
);
    // ---------- shared CDC FIFO + decoder (broadcast to both pipes) ----------
    wire [`CMD_W-1:0] fifo_rd_data;
    wire              fifo_rd_empty;
    reg               cmd_pending;
    // cmd_reg[28:0] are reserved bits (always zero, never decoded).
    /* verilator lint_off UNUSEDSIGNAL */
    reg [`CMD_W-1:0]  cmd_reg;
    /* verilator lint_on UNUSEDSIGNAL */
    wire              fifo_rd_en = !fifo_rd_empty && !cmd_pending;

    cdc_async_fifo #(.DATA_W(`CMD_W), .ADDR_W(4)) u_cdc (
        .wr_clk(cfg_clk), .wr_rst_n(cfg_rst_n),
        .wr_en(cdc_wr_en), .wr_data(cdc_wr_data), .wr_full(cdc_wr_full),
        .rd_clk(clk), .rd_rst_n(rst_n),
        .rd_en(fifo_rd_en), .rd_data(fifo_rd_data), .rd_empty(fifo_rd_empty)
    );
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cmd_pending <= 1'b0; cmd_reg <= {`CMD_W{1'b0}};
        end else if (fifo_rd_en) begin
            cmd_reg <= fifo_rd_data;
            cmd_pending <= 1'b1;
        end else begin
            cmd_pending <= 1'b0;
        end
    end

    wire [1:0] cmd_kind = cmd_reg[`CMD_W-1 -: 2];
    wire dec_tcam_we    = cmd_pending && (cmd_kind == `CMD_KIND_TCAM);
    wire dec_swap       = cmd_pending && (cmd_kind == `CMD_KIND_SWAP);
    wire dec_lpm_we     = cmd_pending && (cmd_kind == `CMD_KIND_LPM);
    wire dec_crypto_we  = cmd_pending && (cmd_kind == `CMD_KIND_CRYPTO);

    // TCAM fields
    wire        d_shadow = cmd_reg[157];
    wire [2:0]  d_bank   = cmd_reg[156:154];
    wire [8:0]  d_entry  = cmd_reg[153:145];
    wire [1:0]  d_op     = cmd_reg[144:143];
    wire [1:0]  d_off    = cmd_reg[142:141];
    wire [`TCAM_KEY_W-1:0] d_key  = cmd_reg[140:85];
    wire [`TCAM_KEY_W-1:0] d_mask = cmd_reg[84:29];
    // LPM / crypto fields (overlapping region, kind-selected)
    wire [31:0] d_prefix = cmd_reg[125:94];
    wire [5:0]  d_plen   = cmd_reg[93:88];
    wire [7:0]  d_egress = cmd_reg[87:80];
    wire [7:0]  d_lpmidx = {2'b00, cmd_reg[79:74]};
    wire [15:0] d_dport  = cmd_reg[93:78];
    wire [7:0]  d_cryidx = {2'b00, cmd_reg[77:72]};

    netcore_x1_single_pipe u_pipe0 (
        .clk(clk), .rst_n(rst_n),
        .s_tvalid(s0_tvalid), .s_tready(s0_tready), .s_tdata(s0_tdata),
        .s_tkeep(s0_tkeep), .s_tlast(s0_tlast),
        .m_tvalid(m0_tvalid), .m_tready(m0_tready), .m_tdata(m0_tdata),
        .m_tkeep(m0_tkeep), .m_tlast(m0_tlast),
        .cfg_tcam_we(dec_tcam_we), .cfg_tcam_shadow(d_shadow),
        .cfg_tcam_bank(d_bank), .cfg_tcam_entry(d_entry),
        .cfg_tcam_key(d_key), .cfg_tcam_mask(d_mask),
        .cfg_tcam_valid(1'b1), .cfg_tcam_op(d_op), .cfg_tcam_off(d_off),
        .cfg_swap(dec_swap),
        .cfg_lpm_we(dec_lpm_we), .cfg_lpm_prefix(d_prefix),
        .cfg_lpm_plen(d_plen), .cfg_lpm_egress(d_egress),
        .cfg_lpm_index(d_lpmidx), .cfg_lpm_valid(1'b1),
        .cfg_crypto_we(dec_crypto_we), .cfg_crypto_ip(d_prefix),
        .cfg_crypto_dport(d_dport), .cfg_crypto_index(d_cryidx),
        .cfg_crypto_valid(1'b1),
        .dbg_drop_pulse(dbg0_drop_pulse), .dbg_done_pulse(dbg0_done_pulse),
        .dbg_offload(dbg0_offload), .dbg_egress(dbg0_egress),
        .dbg_active_shadow(dbg0_active_shadow)
    );
    netcore_x1_single_pipe u_pipe1 (
        .clk(clk), .rst_n(rst_n),
        .s_tvalid(s1_tvalid), .s_tready(s1_tready), .s_tdata(s1_tdata),
        .s_tkeep(s1_tkeep), .s_tlast(s1_tlast),
        .m_tvalid(m1_tvalid), .m_tready(m1_tready), .m_tdata(m1_tdata),
        .m_tkeep(m1_tkeep), .m_tlast(m1_tlast),
        .cfg_tcam_we(dec_tcam_we), .cfg_tcam_shadow(d_shadow),
        .cfg_tcam_bank(d_bank), .cfg_tcam_entry(d_entry),
        .cfg_tcam_key(d_key), .cfg_tcam_mask(d_mask),
        .cfg_tcam_valid(1'b1), .cfg_tcam_op(d_op), .cfg_tcam_off(d_off),
        .cfg_swap(dec_swap),
        .cfg_lpm_we(dec_lpm_we), .cfg_lpm_prefix(d_prefix),
        .cfg_lpm_plen(d_plen), .cfg_lpm_egress(d_egress),
        .cfg_lpm_index(d_lpmidx), .cfg_lpm_valid(1'b1),
        .cfg_crypto_we(dec_crypto_we), .cfg_crypto_ip(d_prefix),
        .cfg_crypto_dport(d_dport), .cfg_crypto_index(d_cryidx),
        .cfg_crypto_valid(1'b1),
        .dbg_drop_pulse(dbg1_drop_pulse), .dbg_done_pulse(dbg1_done_pulse),
        .dbg_offload(dbg1_offload), .dbg_egress(dbg1_egress),
        .dbg_active_shadow(dbg1_active_shadow)
    );
endmodule
