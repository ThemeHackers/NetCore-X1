`timescale 1ns/1ps
`include "netcore_pkg.vh"
module cdc_async_fifo #(
    parameter DATA_W = `CMD_W,
    parameter ADDR_W = 4
) (
    input  wire              wr_clk,
    input  wire              wr_rst_n,
    input  wire              wr_en,
    input  wire [DATA_W-1:0] wr_data,
    output wire              wr_full,
    input  wire              rd_clk,
    input  wire              rd_rst_n,
    input  wire              rd_en,
    output wire [DATA_W-1:0] rd_data,
    output wire              rd_empty
);
    localparam DEPTH = (1 << ADDR_W);

    reg [DATA_W-1:0] mem [0:DEPTH-1];
    reg [DATA_W-1:0] rd_data_q;
    reg              rd_valid;
    reg [ADDR_W:0]   wr_bin;
    reg [ADDR_W:0]   wr_gray;
    reg [ADDR_W:0]   rd_bin;
    reg [ADDR_W:0]   rd_gray;
    reg [ADDR_W:0]   wr_gray_sync1;
    reg [ADDR_W:0]   wr_gray_sync2;
    reg [ADDR_W:0]   rd_gray_sync1;
    reg [ADDR_W:0]   rd_gray_sync2;

    wire [ADDR_W:0] wr_bin_next  = wr_bin + {{ADDR_W{1'b0}}, 1'b1};
    wire [ADDR_W:0] rd_bin_next  = rd_bin + {{ADDR_W{1'b0}}, 1'b1};
    wire [ADDR_W:0] wr_gray_next = wr_bin_next ^ (wr_bin_next >> 1);
    wire [ADDR_W:0] rd_gray_next = rd_bin_next ^ (rd_bin_next >> 1);
    wire            wr_en_gated  = wr_en & ~wr_full;
    wire            mem_empty    = (rd_gray == wr_gray_sync2);
    wire            mem_rd_en    = !mem_empty && (!rd_valid || rd_en);

    assign wr_full  = (wr_gray == {~rd_gray_sync2[ADDR_W:ADDR_W-1], rd_gray_sync2[ADDR_W-2:0]});
    assign rd_empty = ~rd_valid;
    assign rd_data  = rd_data_q;

    always @(posedge wr_clk) begin
        if (wr_en_gated)
            mem[wr_bin[ADDR_W-1:0]] <= wr_data;
    end

    always @(posedge rd_clk) begin
        if (mem_rd_en)
            rd_data_q <= mem[rd_bin[ADDR_W-1:0]];
    end

    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_bin  <= {(ADDR_W+1){1'b0}};
            wr_gray <= {(ADDR_W+1){1'b0}};
        end else if (wr_en_gated) begin
            wr_bin  <= wr_bin_next;
            wr_gray <= wr_gray_next;
        end
    end

    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            rd_gray_sync1 <= {(ADDR_W+1){1'b0}};
            rd_gray_sync2 <= {(ADDR_W+1){1'b0}};
        end else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
        end
    end

    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_bin   <= {(ADDR_W+1){1'b0}};
            rd_gray  <= {(ADDR_W+1){1'b0}};
            rd_valid <= 1'b0;
        end else begin
            if (mem_rd_en) begin
                rd_bin   <= rd_bin_next;
                rd_gray  <= rd_gray_next;
                rd_valid <= 1'b1;
            end else if (rd_en && rd_valid) begin
                rd_valid <= 1'b0;
            end
        end
    end

    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            wr_gray_sync1 <= {(ADDR_W+1){1'b0}};
            wr_gray_sync2 <= {(ADDR_W+1){1'b0}};
        end else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
        end
    end

`ifdef FORMAL
    reg f_wr_past = 1'b0;
    reg [ADDR_W:0] f_prev_wr_gray = {(ADDR_W+1){1'b0}};
    reg [ADDR_W:0] f_prev_wr_bin = {(ADDR_W+1){1'b0}};
    reg f_prev_full = 1'b0;
    reg f_prev_wr_en = 1'b0;
    wire [ADDR_W:0] f_wr_diff = wr_gray ^ f_prev_wr_gray;
    wire [ADDR_W:0] f_occ = wr_bin - rd_bin;

    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            f_wr_past <= 1'b0;
            f_prev_wr_gray <= {(ADDR_W+1){1'b0}};
            f_prev_wr_bin <= {(ADDR_W+1){1'b0}};
            f_prev_full <= 1'b0;
            f_prev_wr_en <= 1'b0;
        end else begin
            f_wr_past <= 1'b1;
            if (f_wr_past) begin
                assert(wr_gray == (wr_bin ^ (wr_bin >> 1)));
                assert((f_wr_diff & (f_wr_diff - {{ADDR_W{1'b0}}, 1'b1})) == {(ADDR_W+1){1'b0}});
                assert(f_occ <= DEPTH[ADDR_W:0]);
                if (f_prev_full && f_prev_wr_en)
                    assert(wr_bin == f_prev_wr_bin);
            end
            f_prev_wr_gray <= wr_gray;
            f_prev_wr_bin <= wr_bin;
            f_prev_full <= wr_full;
            f_prev_wr_en <= wr_en;
        end
    end

    reg f_rd_past = 1'b0;
    reg [ADDR_W:0] f_prev_rd_gray = {(ADDR_W+1){1'b0}};
    reg [ADDR_W:0] f_prev_rd_bin = {(ADDR_W+1){1'b0}};
    reg f_prev_mem_empty = 1'b1;
    wire [ADDR_W:0] f_rd_diff = rd_gray ^ f_prev_rd_gray;

    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            f_rd_past <= 1'b0;
            f_prev_rd_gray <= {(ADDR_W+1){1'b0}};
            f_prev_rd_bin <= {(ADDR_W+1){1'b0}};
            f_prev_mem_empty <= 1'b1;
        end else begin
            f_rd_past <= 1'b1;
            if (f_rd_past) begin
                assert(rd_gray == (rd_bin ^ (rd_bin >> 1)));
                assert((f_rd_diff & (f_rd_diff - {{ADDR_W{1'b0}}, 1'b1})) == {(ADDR_W+1){1'b0}});
                if (f_prev_mem_empty)
                    assert(rd_bin == f_prev_rd_bin);
            end
            f_prev_rd_gray <= rd_gray;
            f_prev_rd_bin <= rd_bin;
            f_prev_mem_empty <= mem_empty;
        end
    end
`endif
endmodule
