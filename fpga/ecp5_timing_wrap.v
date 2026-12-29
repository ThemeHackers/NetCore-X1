`timescale 1ns/1ps
`include "netcore_pkg.vh"
module ecp5_timing_wrap (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       cfg_clk,
    input  wire       cfg_rst_n,
    input  wire       shift_en,
    input  wire       shift_in,
    input  wire       cfg_shift_en,
    input  wire       cfg_shift_in,
    input  wire       cdc_wr_en_i,
    input  wire       s_tvalid_i,
    input  wire       s_tlast_i,
    input  wire       s_tuser_i,
    input  wire       m_tready_i,
    input  wire [2:0] csr_addr_i,
    input  wire       csr_clr_i,
    output reg        s_tready_o,
    output reg        cdc_wr_full_o,
    output reg        m_tvalid_o,
    output reg        m_tlast_o,
    output reg        m_data_xor_o,
    output reg        m_keep_xor_o,
    output reg        csr_xor_o,
    output reg        dbg_xor_o
);
    reg [511:0] s_tdata_r;
    reg [63:0]  s_tkeep_r;
    reg         s_tvalid_r;
    reg         s_tlast_r;
    reg         s_tuser_r;
    reg         m_tready_r;
    reg [2:0]   csr_addr_r;
    reg         csr_clr_r;

    reg [`CMD_W-1:0] cdc_data_r;
    reg              cdc_wr_en_r;

    always @(posedge cfg_clk or negedge cfg_rst_n) begin
        if (!cfg_rst_n) begin
            cdc_data_r  <= {`CMD_W{1'b0}};
            cdc_wr_en_r <= 1'b0;
        end else begin
            cdc_wr_en_r <= cdc_wr_en_i;
            if (cfg_shift_en)
                cdc_data_r <= {cdc_data_r[`CMD_W-2:0], cfg_shift_in};
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_tdata_r  <= 512'd0;
            s_tkeep_r  <= 64'd0;
            s_tvalid_r <= 1'b0;
            s_tlast_r  <= 1'b0;
            s_tuser_r  <= 1'b0;
            m_tready_r <= 1'b0;
            csr_addr_r <= 3'd0;
            csr_clr_r  <= 1'b0;
        end else begin
            s_tvalid_r <= s_tvalid_i;
            s_tlast_r  <= s_tlast_i;
            s_tuser_r  <= s_tuser_i;
            m_tready_r <= m_tready_i;
            csr_addr_r <= csr_addr_i;
            csr_clr_r  <= csr_clr_i;
            if (shift_en) begin
                s_tdata_r <= {s_tdata_r[510:0], shift_in};
                s_tkeep_r <= {s_tkeep_r[62:0], s_tdata_r[511]};
            end
        end
    end

    wire                   cdc_wr_full_w;
    wire                   s_tready_w;
    wire                   m_tvalid_w;
    wire [511:0]           m_tdata_w;
    wire [63:0]            m_tkeep_w;
    wire                   m_tlast_w;
    wire [31:0]            csr_rdata_w;
    wire                   dbg_drop_w;
    wire                   dbg_abort_w;
    wire                   dbg_done_w;
    wire [1:0]             dbg_off_w;
    wire [7:0]             dbg_egr_w;
    wire                   dbg_shdw_w;
    wire [`TCAM_IDX_W-1:0] dbg_tidx_w;

    netcore_x1_top u_dut (
        .clk(clk),
        .rst_n(rst_n),
        .cfg_clk(cfg_clk),
        .cfg_rst_n(cfg_rst_n),
        .cdc_wr_en(cdc_wr_en_r),
        .cdc_wr_data(cdc_data_r),
        .cdc_wr_full(cdc_wr_full_w),
        .s_tvalid(s_tvalid_r),
        .s_tready(s_tready_w),
        .s_tdata(s_tdata_r),
        .s_tkeep(s_tkeep_r),
        .s_tlast(s_tlast_r),
        .s_tuser(s_tuser_r),
        .m_tvalid(m_tvalid_w),
        .m_tready(m_tready_r),
        .m_tdata(m_tdata_w),
        .m_tkeep(m_tkeep_w),
        .m_tlast(m_tlast_w),
        .csr_addr(csr_addr_r),
        .csr_clr(csr_clr_r),
        .csr_rdata(csr_rdata_w),
        .dbg_drop_pulse(dbg_drop_w),
        .dbg_abort_pulse(dbg_abort_w),
        .dbg_done_pulse(dbg_done_w),
        .dbg_offload(dbg_off_w),
        .dbg_egress(dbg_egr_w),
        .dbg_active_shadow(dbg_shdw_w),
        .dbg_tcam_idx(dbg_tidx_w)
    );

    reg [63:0] d_red1;
    reg [7:0]  d_red2;
    reg [7:0]  k_red1;
    reg [7:0]  c_red1;
    reg [4:0]  dbg_red1;
    integer    ri;

    always @(posedge cfg_clk or negedge cfg_rst_n) begin
        if (!cfg_rst_n)
            cdc_wr_full_o <= 1'b0;
        else
            cdc_wr_full_o <= cdc_wr_full_w;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_tready_o   <= 1'b0;
            m_tvalid_o   <= 1'b0;
            m_tlast_o    <= 1'b0;
            d_red1       <= 64'd0;
            d_red2       <= 8'd0;
            k_red1       <= 8'd0;
            c_red1       <= 8'd0;
            dbg_red1     <= 5'd0;
            m_data_xor_o <= 1'b0;
            m_keep_xor_o <= 1'b0;
            csr_xor_o    <= 1'b0;
            dbg_xor_o    <= 1'b0;
        end else begin
            s_tready_o <= s_tready_w;
            m_tvalid_o <= m_tvalid_w;
            m_tlast_o  <= m_tlast_w;
            for (ri = 0; ri < 64; ri = ri + 1)
                d_red1[ri] <= ^m_tdata_w[ri*8 +: 8];
            for (ri = 0; ri < 8; ri = ri + 1) begin
                d_red2[ri] <= ^d_red1[ri*8 +: 8];
                k_red1[ri] <= ^m_tkeep_w[ri*8 +: 8];
                c_red1[ri] <= ^csr_rdata_w[ri*4 +: 4];
            end
            dbg_red1 <= {dbg_drop_w, dbg_abort_w, dbg_done_w, (^dbg_off_w) ^ (^dbg_egr_w), dbg_shdw_w ^ (^dbg_tidx_w)};
            m_data_xor_o <= ^d_red2;
            m_keep_xor_o <= ^k_red1;
            csr_xor_o    <= ^c_red1;
            dbg_xor_o    <= ^dbg_red1;
        end
    end
endmodule
