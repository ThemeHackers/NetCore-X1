`timescale 1ns/1ps
`include "netcore_pkg.vh"
module netcore_x1_top (
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   cfg_clk,
    input  wire                   cfg_rst_n,
    input  wire                   cdc_wr_en,
    input  wire [`CMD_W-1:0]      cdc_wr_data,
    output wire                   cdc_wr_full,
    input  wire                   s_tvalid,
    output wire                   s_tready,
    input  wire [511:0]           s_tdata,
    input  wire [63:0]            s_tkeep,
    input  wire                   s_tlast,
    output wire                   m_tvalid,
    input  wire                   m_tready,
    output wire [511:0]           m_tdata,
    output wire [63:0]            m_tkeep,
    output wire                   m_tlast,
    output wire                   dbg_drop_pulse,
    output wire                   dbg_done_pulse,
    output wire [1:0]             dbg_offload,
    output wire [7:0]             dbg_egress,
    output wire                   dbg_active_shadow,
    output wire [`TCAM_IDX_W-1:0] dbg_tcam_idx
);
    wire [`CMD_W-1:0] fifo_rd_data;
    wire              fifo_rd_empty;
    reg               cmd_pending;
    reg [`CMD_W-1:0]  cmd_reg;
    wire              fifo_rd_en = !fifo_rd_empty && !cmd_pending;

    cdc_async_fifo #(
        .DATA_W(`CMD_W),
        .ADDR_W(4)
    ) u_cdc (
        .wr_clk(cfg_clk),
        .wr_rst_n(cfg_rst_n),
        .wr_en(cdc_wr_en),
        .wr_data(cdc_wr_data),
        .wr_full(cdc_wr_full),
        .rd_clk(clk),
        .rd_rst_n(rst_n),
        .rd_en(fifo_rd_en),
        .rd_data(fifo_rd_data),
        .rd_empty(fifo_rd_empty)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cmd_pending <= 1'b0;
            cmd_reg     <= {`CMD_W{1'b0}};
        end else if (fifo_rd_en) begin
            cmd_reg     <= fifo_rd_data;
            cmd_pending <= 1'b1;
        end else begin
            cmd_pending <= 1'b0;
        end
    end

    wire [1:0]              cmd_kind    = cmd_reg[125:124];
    wire                    cmd_valid   = cmd_reg[123];
    wire                    dec_tcam_we = cmd_pending && (cmd_kind == `CMD_KIND_TCAM);
    wire                    dec_swap    = cmd_pending && (cmd_kind == `CMD_KIND_SWAP);
    wire                    dec_lpm_we  = cmd_pending && (cmd_kind == `CMD_KIND_LPM);
    wire                    dec_cry_we  = cmd_pending && (cmd_kind == `CMD_KIND_CRYPTO);

    wire                    d_shadow = cmd_reg[122];
    wire [`TCAM_BANK_W-1:0] d_bank   = cmd_reg[121:120];
    wire [`TCAM_ENTRY_W-1:0] d_entry = cmd_reg[119:116];
    wire [1:0]              d_op     = cmd_reg[115:114];
    wire [1:0]              d_off    = cmd_reg[113:112];
    wire [`TCAM_KEY_W-1:0]  d_key    = cmd_reg[111:56];
    wire [`TCAM_KEY_W-1:0]  d_mask   = cmd_reg[55:0];

    wire [31:0]             d_prefix = cmd_reg[122:91];
    wire [5:0]              d_plen   = cmd_reg[90:85];
    wire [7:0]              d_egress = cmd_reg[84:77];
    wire [`LPM_IDX_W-1:0]   d_lpmidx = cmd_reg[76:73];

    wire [15:0]             d_dport  = cmd_reg[90:75];
    wire [`CRYPTO_IDX_W-1:0] d_cryidx = cmd_reg[74:71];

    netcore_x1_core u_core (
        .clk(clk),
        .rst_n(rst_n),
        .s_tvalid(s_tvalid),
        .s_tready(s_tready),
        .s_tdata(s_tdata),
        .s_tkeep(s_tkeep),
        .s_tlast(s_tlast),
        .m_tvalid(m_tvalid),
        .m_tready(m_tready),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .cfg_tcam_we(dec_tcam_we),
        .cfg_tcam_shadow(d_shadow),
        .cfg_tcam_bank(d_bank),
        .cfg_tcam_entry(d_entry),
        .cfg_tcam_key(d_key),
        .cfg_tcam_mask(d_mask),
        .cfg_tcam_valid(cmd_valid),
        .cfg_tcam_op(d_op),
        .cfg_tcam_off(d_off),
        .cfg_swap(dec_swap),
        .cfg_lpm_we(dec_lpm_we),
        .cfg_lpm_prefix(d_prefix),
        .cfg_lpm_plen(d_plen),
        .cfg_lpm_egress(d_egress),
        .cfg_lpm_index(d_lpmidx),
        .cfg_lpm_valid(cmd_valid),
        .cfg_crypto_we(dec_cry_we),
        .cfg_crypto_ip(d_prefix),
        .cfg_crypto_dport(d_dport),
        .cfg_crypto_index(d_cryidx),
        .cfg_crypto_valid(cmd_valid),
        .dbg_drop_pulse(dbg_drop_pulse),
        .dbg_done_pulse(dbg_done_pulse),
        .dbg_offload(dbg_offload),
        .dbg_egress(dbg_egress),
        .dbg_active_shadow(dbg_active_shadow),
        .dbg_tcam_idx(dbg_tcam_idx)
    );
endmodule
