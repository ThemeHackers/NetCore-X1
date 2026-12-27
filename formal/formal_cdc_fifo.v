`include "netcore_pkg.vh"
module formal_cdc_fifo (
    input wire       clk,
    input wire       rst_n,
    input wire       wr_en,
    input wire [7:0] wr_data,
    input wire       rd_en
);
    wire       wr_full;
    wire [7:0] rd_data;
    wire       rd_empty;

    cdc_async_fifo #(.DATA_W(8), .ADDR_W(4)) dut (
        .wr_clk(clk),
        .wr_rst_n(rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .wr_full(wr_full),
        .rd_clk(clk),
        .rd_rst_n(rst_n),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .rd_empty(rd_empty)
    );
endmodule
