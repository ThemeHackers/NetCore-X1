`include "netcore_pkg.vh"
module formal_deparser (
    input wire                    clk,
    input wire                    rst_n,
    input wire                    in_valid,
    input wire [`DESC_W-1:0]      in_desc,
    input wire [`BUF_PTR_W-1:0]   buf_head_ptr,
    input wire [`BUF_LEN_W-1:0]   buf_beats,
    input wire [6:0]              buf_lastkeep,
    input wire                    buf_head_valid,
    input wire                    buf_head_committed,
    input wire                    buf_head_err,
    input wire [511:0]            buf_rd_data,
    input wire                    buf_rd_valid,
    input wire                    m_tready
);
    wire                  in_ready;
    wire [`DESC_W-1:0]    in_desc_w = in_desc;
    wire                  buf_pop;
    wire                  buf_free;
    wire                  m_tvalid;
    wire [511:0]          m_tdata;
    wire [63:0]           m_tkeep;
    wire                  m_tlast;
    wire                  drop_pulse;
    wire                  abort_pulse;
    wire                  done_pulse;
    wire [1:0]            last_offload;
    wire [7:0]            last_egress;

    netcore_deparser_512b dut (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_ready(in_ready),
        .in_desc(in_desc_w),
        .buf_head_ptr(buf_head_ptr),
        .buf_beats(buf_beats),
        .buf_lastkeep(buf_lastkeep),
        .buf_head_valid(buf_head_valid),
        .buf_head_committed(buf_head_committed),
        .buf_head_err(buf_head_err),
        .buf_rd_data(buf_rd_data),
        .buf_rd_valid(buf_rd_valid),
        .buf_pop(buf_pop),
        .buf_free(buf_free),
        .m_tvalid(m_tvalid),
        .m_tready(m_tready),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .drop_pulse(drop_pulse),
        .abort_pulse(abort_pulse),
        .done_pulse(done_pulse),
        .last_offload(last_offload),
        .last_egress(last_egress)
    );

    wire [63:0] cap_keep_mask;
    genvar gk;
    generate
        for (gk = 0; gk < 64; gk = gk + 1) begin : gen_keep_mask
            assign cap_keep_mask[63-gk] = (cap_lastkeep > gk[6:0]);
        end
    endgenerate

    reg             f_past_valid = 1'b0;
    reg             active;
    reg             first_pop_seen;
    reg [8:0]       total_beats;
    reg [8:0]       pops;
    reg [6:0]       cap_lastkeep;
    reg [511:0]     cap_buf0;
    reg [`DESC_W-1:0] cap_desc;
    reg             exp_drop;
    reg             exp_err;
    reg [8:0]       tx_idx;
    reg             prev_free;

    wire [511:0] exp_hdr = cap_desc[`DESC_VLAN] ?
        {cap_desc[`DESC_DMAC +: 48], cap_desc[`DESC_SMAC +: 48], cap_buf0[415:304],
         cap_desc[`DESC_TTL +: 8], cap_buf0[295:288], cap_desc[`DESC_CSUM +: 16], cap_buf0[271:0]} :
        {cap_desc[`DESC_DMAC +: 48], cap_desc[`DESC_SMAC +: 48], cap_buf0[415:336],
         cap_desc[`DESC_TTL +: 8], cap_buf0[327:320], cap_desc[`DESC_CSUM +: 16], cap_buf0[303:0]};

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            active         <= 1'b0;
            first_pop_seen <= 1'b0;
            total_beats    <= 9'd0;
            pops           <= 9'd0;
            cap_lastkeep   <= 7'd0;
            cap_buf0       <= 512'd0;
            cap_desc       <= {`DESC_W{1'b0}};
            exp_drop       <= 1'b0;
            exp_err        <= 1'b0;
            tx_idx         <= 9'd0;
            prev_free      <= 1'b0;
        end else begin
            assume(rst_n);
            if (buf_head_valid && buf_head_committed)
                assume(buf_beats != 9'd0);

            assert(in_ready == !active);
            assert(!buf_free || active);
            if (prev_free) begin
                assert(done_pulse == 1'b1);
                assert(drop_pulse == (exp_drop || exp_err));
                assert(abort_pulse == exp_err);
            end else begin
                assert(done_pulse == 1'b0);
                assert(drop_pulse == 1'b0);
                assert(abort_pulse == 1'b0);
            end
            if (buf_free) begin
                assert(first_pop_seen);
                assert(pops == total_beats);
            end
            if (first_pop_seen) begin
                assert(pops <= total_beats);
                assert(tx_idx <= total_beats);
            end
            if (buf_pop && active && !first_pop_seen)
                assert(buf_head_valid && buf_head_committed && buf_rd_valid);
            if (m_tvalid) begin
                assert(active && first_pop_seen && !buf_free);
                assert(!exp_drop && !exp_err);
                assert(tx_idx < total_beats);
                if (tx_idx == 9'd0) begin
                    assert(m_tdata == exp_hdr);
                    assert(m_tlast == (total_beats == 9'd1));
                    assert(m_tkeep == ((total_beats == 9'd1) ? cap_keep_mask : {64{1'b1}}));
                end else begin
                    assert(m_tdata == buf_rd_data);
                    assert(m_tlast == (tx_idx == (total_beats - 9'd1)));
                    assert(m_tkeep == ((tx_idx == (total_beats - 9'd1)) ? cap_keep_mask : {64{1'b1}}));
                end
            end
            if (buf_free && !exp_drop && !exp_err)
                assert(tx_idx == total_beats);

            prev_free <= buf_free;
            if (m_tvalid && m_tready)
                tx_idx <= tx_idx + 9'd1;
            if (buf_pop && active) begin
                pops <= pops + 9'd1;
                if (!first_pop_seen) begin
                    total_beats    <= buf_beats;
                    cap_lastkeep   <= buf_lastkeep;
                    cap_buf0       <= buf_rd_data;
                    exp_err        <= buf_head_err;
                    first_pop_seen <= 1'b1;
                end
            end
            if (buf_free) begin
                active         <= 1'b0;
                first_pop_seen <= 1'b0;
            end
            if (in_valid && in_ready) begin
                active         <= 1'b1;
                first_pop_seen <= 1'b0;
                pops           <= 9'd0;
                tx_idx         <= 9'd0;
                cap_desc       <= in_desc_w;
                exp_drop       <= in_desc_w[`DESC_DROP];
                exp_err        <= 1'b0;
            end
        end
    end
endmodule
