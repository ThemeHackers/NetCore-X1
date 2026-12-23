`timescale 1ns/1ps
// cdc_async_fifo.v - Dual-clock async FIFO (Gray pointers, 2-FF sync). Wr: 500 MHz, rd: 1 GHz (targets).
`include "netcore_pkg.vh"
module cdc_async_fifo #(
    parameter DATA_W = `CMD_W,
    parameter ADDR_W = 4              // depth = 2**ADDR_W = 16
) (
    input  wire            wr_clk,
    input  wire            wr_rst_n,
    input  wire            wr_en,
    input  wire [DATA_W-1:0] wr_data,
    output wire            wr_full,

    input  wire            rd_clk,
    input  wire            rd_rst_n,
    input  wire            rd_en,
    output wire [DATA_W-1:0] rd_data,
    output wire            rd_empty
);
    localparam DEPTH = (1 << ADDR_W);

    reg [DATA_W-1:0] mem [0:DEPTH-1];
    reg [ADDR_W:0]   wr_bin, wr_gray, rd_bin, rd_gray;
    reg [ADDR_W:0]   wr_gray_sync1, wr_gray_sync2; // in rd domain
    reg [ADDR_W:0]   rd_gray_sync1, rd_gray_sync2; // in wr domain

    // Ungated +1 pointers; flags compare registered pointers only
    // (gating a next-pointer with its own flag would form a comb. loop).
    wire [ADDR_W:0] wr_bin_next = wr_bin + {{ADDR_W{1'b0}}, 1'b1};
    wire [ADDR_W:0] rd_bin_next = rd_bin + {{ADDR_W{1'b0}}, 1'b1};
    wire [ADDR_W:0] wr_gray_next = wr_bin_next ^ (wr_bin_next >> 1);
    wire [ADDR_W:0] rd_gray_next = rd_bin_next ^ (rd_bin_next >> 1);
    wire            wr_en_gated = wr_en & ~wr_full;
    wire            rd_en_gated = rd_en & ~rd_empty;

    // full when current wr_gray matches the inverted synced read pointer
    assign wr_full = (wr_gray == {~rd_gray_sync2[ADDR_W:ADDR_W-1],
                                  rd_gray_sync2[ADDR_W-2:0]});
    assign rd_empty = (rd_gray == wr_gray_sync2);

    // write side
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            wr_bin <= 0; wr_gray <= 0;
        end else begin
            if (wr_en_gated) begin
                mem[wr_bin[ADDR_W-1:0]] <= wr_data;
                wr_bin  <= wr_bin_next;
                wr_gray <= wr_gray_next;
            end
        end
    end
    always @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n) begin
            rd_gray_sync1 <= 0; rd_gray_sync2 <= 0;
        end else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
        end
    end

    // read side (asynchronous read of mem at rd_bin gives current head word)
    assign rd_data = mem[rd_bin[ADDR_W-1:0]];
    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            rd_bin <= 0; rd_gray <= 0;
        end else begin
            if (rd_en_gated) begin
                rd_bin  <= rd_bin_next;
                rd_gray <= rd_gray_next;
            end
        end
    end
    always @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n) begin
            wr_gray_sync1 <= 0; wr_gray_sync2 <= 0;
        end else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
        end
    end
endmodule
