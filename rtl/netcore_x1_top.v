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
    input  wire                   s_tuser,
    output wire                   m_tvalid,
    input  wire                   m_tready,
    output wire [511:0]           m_tdata,
    output wire [63:0]            m_tkeep,
    output wire                   m_tlast,
    input  wire [2:0]             csr_addr,
    input  wire                   csr_clr,
    output wire [31:0]            csr_rdata,
    output wire                   dbg_drop_pulse,
    output wire                   dbg_abort_pulse,
    output wire                   dbg_done_pulse,
    output wire [1:0]             dbg_offload,
    output wire [7:0]             dbg_egress,
    output wire                   dbg_active_shadow,
    output wire [`TCAM_IDX_W-1:0] dbg_tcam_idx
);
    wire core_rst_sync_n;
    wire cfg_rst_sync_n;

    rst_sync #(.STAGES(2)) u_rst_core (
        .clk(clk),
        .rst_n_in(rst_n),
        .rst_n_out(core_rst_sync_n)
    );

    rst_sync #(.STAGES(2)) u_rst_cfg (
        .clk(cfg_clk),
        .rst_n_in(cfg_rst_n),
        .rst_n_out(cfg_rst_sync_n)
    );

    wire [`CMD_W-1:0] fifo_rd_data;
    wire              fifo_rd_empty;
    reg               cmd_pending;
    wire              fifo_rd_en = !fifo_rd_empty && !cmd_pending;
    wire [1:0]        rd_kind    = fifo_rd_data[125:124];

    reg                      dec_tcam_we;
    reg                      dec_swap;
    reg                      dec_lpm_we;
    reg                      dec_cry_we;

    reg                      tcam_valid_r;
    reg                      tcam_shadow_r;
    reg [`TCAM_BANK_W-1:0]   tcam_bank_r;
    reg [`TCAM_ENTRY_W-1:0]  tcam_entry_r;
    reg [1:0]                tcam_op_r;
    reg [1:0]                tcam_off_r;
    reg [`TCAM_KEY_W-1:0]    tcam_key_r;
    reg [`TCAM_KEY_W-1:0]    tcam_mask_r;

    reg                      lpm_valid_r;
    reg [31:0]               lpm_prefix_r;
    reg [5:0]                lpm_plen_r;
    reg [7:0]                lpm_egress_r;
    reg [`LPM_IDX_W-1:0]     lpm_index_r;

    reg                      cry_valid_r;
    reg [31:0]               cry_ip_r;
    reg [15:0]               cry_dport_r;
    reg [`CRYPTO_IDX_W-1:0]  cry_index_r;

    cdc_async_fifo #(
        .DATA_W(`CMD_W),
        .ADDR_W(4)
    ) u_cdc (
        .wr_clk(cfg_clk),
        .wr_rst_n(cfg_rst_sync_n),
        .wr_en(cdc_wr_en),
        .wr_data(cdc_wr_data),
        .wr_full(cdc_wr_full),
        .rd_clk(clk),
        .rd_rst_n(core_rst_sync_n),
        .rd_en(fifo_rd_en),
        .rd_data(fifo_rd_data),
        .rd_empty(fifo_rd_empty)
    );

    always @(posedge clk or negedge core_rst_sync_n) begin
        if (!core_rst_sync_n) begin
            cmd_pending   <= 1'b0;
            dec_tcam_we   <= 1'b0;
            dec_swap      <= 1'b0;
            dec_lpm_we    <= 1'b0;
            dec_cry_we    <= 1'b0;
            tcam_valid_r  <= 1'b0;
            tcam_shadow_r <= 1'b0;
            tcam_bank_r   <= {`TCAM_BANK_W{1'b0}};
            tcam_entry_r  <= {`TCAM_ENTRY_W{1'b0}};
            tcam_op_r     <= 2'b00;
            tcam_off_r    <= 2'b00;
            tcam_key_r    <= {`TCAM_KEY_W{1'b0}};
            tcam_mask_r   <= {`TCAM_KEY_W{1'b0}};
            lpm_valid_r   <= 1'b0;
            lpm_prefix_r  <= 32'd0;
            lpm_plen_r    <= 6'd0;
            lpm_egress_r  <= 8'd0;
            lpm_index_r   <= {`LPM_IDX_W{1'b0}};
            cry_valid_r   <= 1'b0;
            cry_ip_r      <= 32'd0;
            cry_dport_r   <= 16'd0;
            cry_index_r   <= {`CRYPTO_IDX_W{1'b0}};
        end else begin
            cmd_pending <= fifo_rd_en;
            dec_tcam_we <= fifo_rd_en && (rd_kind == `CMD_KIND_TCAM);
            dec_swap    <= fifo_rd_en && (rd_kind == `CMD_KIND_SWAP);
            dec_lpm_we  <= fifo_rd_en && (rd_kind == `CMD_KIND_LPM);
            dec_cry_we  <= fifo_rd_en && (rd_kind == `CMD_KIND_CRYPTO);
            if (fifo_rd_en && (rd_kind == `CMD_KIND_TCAM)) begin
                tcam_valid_r  <= fifo_rd_data[123];
                tcam_shadow_r <= fifo_rd_data[122];
                tcam_bank_r   <= fifo_rd_data[121:120];
                tcam_entry_r  <= fifo_rd_data[119:116];
                tcam_op_r     <= fifo_rd_data[115:114];
                tcam_off_r    <= fifo_rd_data[113:112];
                tcam_key_r    <= fifo_rd_data[111:56];
                tcam_mask_r   <= fifo_rd_data[55:0];
            end
            if (fifo_rd_en && (rd_kind == `CMD_KIND_LPM)) begin
                lpm_valid_r  <= fifo_rd_data[123];
                lpm_prefix_r <= fifo_rd_data[122:91];
                lpm_plen_r   <= fifo_rd_data[90:85];
                lpm_egress_r <= fifo_rd_data[84:77];
                lpm_index_r  <= fifo_rd_data[76:73];
            end
            if (fifo_rd_en && (rd_kind == `CMD_KIND_CRYPTO)) begin
                cry_valid_r <= fifo_rd_data[123];
                cry_ip_r    <= fifo_rd_data[122:91];
                cry_dport_r <= fifo_rd_data[90:75];
                cry_index_r <= fifo_rd_data[74:71];
            end
        end
    end

    netcore_x1_core u_core (
        .clk(clk),
        .rst_n(core_rst_sync_n),
        .s_tvalid(s_tvalid),
        .s_tready(s_tready),
        .s_tdata(s_tdata),
        .s_tkeep(s_tkeep),
        .s_tlast(s_tlast),
        .s_tuser(s_tuser),
        .m_tvalid(m_tvalid),
        .m_tready(m_tready),
        .m_tdata(m_tdata),
        .m_tkeep(m_tkeep),
        .m_tlast(m_tlast),
        .cfg_tcam_we(dec_tcam_we),
        .cfg_tcam_shadow(tcam_shadow_r),
        .cfg_tcam_bank(tcam_bank_r),
        .cfg_tcam_entry(tcam_entry_r),
        .cfg_tcam_key(tcam_key_r),
        .cfg_tcam_mask(tcam_mask_r),
        .cfg_tcam_valid(tcam_valid_r),
        .cfg_tcam_op(tcam_op_r),
        .cfg_tcam_off(tcam_off_r),
        .cfg_swap(dec_swap),
        .cfg_lpm_we(dec_lpm_we),
        .cfg_lpm_prefix(lpm_prefix_r),
        .cfg_lpm_plen(lpm_plen_r),
        .cfg_lpm_egress(lpm_egress_r),
        .cfg_lpm_index(lpm_index_r),
        .cfg_lpm_valid(lpm_valid_r),
        .cfg_crypto_we(dec_cry_we),
        .cfg_crypto_ip(cry_ip_r),
        .cfg_crypto_dport(cry_dport_r),
        .cfg_crypto_index(cry_index_r),
        .cfg_crypto_valid(cry_valid_r),
        .cfg_cmd_pulse(cmd_pending),
        .cdc_rd_empty_i(fifo_rd_empty),
        .csr_addr(csr_addr),
        .csr_clr(csr_clr),
        .csr_rdata(csr_rdata),
        .dbg_drop_pulse(dbg_drop_pulse),
        .dbg_abort_pulse(dbg_abort_pulse),
        .dbg_done_pulse(dbg_done_pulse),
        .dbg_offload(dbg_offload),
        .dbg_egress(dbg_egress),
        .dbg_active_shadow(dbg_active_shadow),
        .dbg_tcam_idx(dbg_tcam_idx)
    );
endmodule
