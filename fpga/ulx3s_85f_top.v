`timescale 1ns/1ps
`include "netcore_pkg.vh"
module ulx3s_85f_top (
    input  wire       clk_25mhz,
    input  wire       btn_n,
    output wire [7:0] led,
    output wire       ftdi_rxd
);
    wire clk_100;
    wire clk_50;
    wire pll_locked;

    ulx3s_pll u_pll (
        .reset(~btn_n),
        .clk_25mhz(clk_25mhz),
        .clk_100(clk_100),
        .clk_50(clk_50),
        .locked(pll_locked)
    );

    wire core_rst_n = btn_n & pll_locked;

    wire [31:0] csr_rdata;
    wire        s_tready;
    wire        m_tvalid;
    wire [511:0] m_tdata;
    wire [63:0] m_tkeep;
    wire        m_tlast;
    wire        cdc_wr_full;
    wire        dbg_drop;
    wire        dbg_abort;
    wire        dbg_done;
    wire [1:0]  dbg_offload;
    wire [7:0]  dbg_egress;
    wire        dbg_shadow;
    wire [`TCAM_IDX_W-1:0] dbg_tcam_idx;

    netcore_x1_top u_top (
        .clk(clk_50),
        .rst_n(core_rst_n),
        .cfg_clk(clk_100),
        .cfg_rst_n(core_rst_n),
        .cdc_wr_en(1'b0),
        .cdc_wr_data({`CMD_W{1'b0}}),
        .cdc_wr_full(cdc_wr_full),
        .s_tvalid(1'b0),
        .s_tready(s_tready),
        .s_tdata(512'd0),
        .s_tkeep(64'd0),
        .s_tlast(1'b0),
        .s_tuser(1'b0),
        .m_tvalid(m_tvalid),
        .m_tready(1'b1),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .csr_addr(3'd7),
        .csr_clr(1'b0),
        .csr_rdata(csr_rdata),
        .dbg_drop_pulse(dbg_drop),
        .dbg_abort_pulse(dbg_abort),
        .dbg_done_pulse(dbg_done),
        .dbg_offload(dbg_offload),
        .dbg_egress(dbg_egress),
        .dbg_active_shadow(dbg_shadow),
        .dbg_tcam_idx(dbg_tcam_idx)
    );

    reg [24:0] hb;
    always @(posedge clk_100 or negedge core_rst_n) begin
        if (!core_rst_n)
            hb <= 25'd0;
        else
            hb <= hb + 25'd1;
    end

    assign led[0] = hb[24];
    assign led[1] = pll_locked;
    assign led[2] = s_tready;
    assign led[3] = m_tvalid;
    assign led[4] = cdc_wr_full;
    assign led[5] = dbg_shadow;
    assign led[6] = dbg_done;
    assign led[7] = (^csr_rdata) ^ (^m_tdata) ^ (^m_tkeep) ^ m_tlast ^
                    dbg_drop ^ dbg_abort ^ (^dbg_offload) ^ (^dbg_egress) ^ (^dbg_tcam_idx);
    assign ftdi_rxd = 1'b1;
endmodule
