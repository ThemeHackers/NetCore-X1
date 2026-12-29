`include "netcore_pkg.vh"
module formal_pkt_buffer (
    input wire         clk,
    input wire         rst_n,
    input wire         alloc_en,
    input wire         wr_en,
    input wire [511:0] wr_data,
    input wire         commit_en,
    input wire         commit_err,
    input wire [2:0]   commit_ptr,
    input wire [3:0]   commit_beats,
    input wire [6:0]   commit_lastkeep,
    input wire         pop_beat_en,
    input wire         free_en
);
    wire [2:0]   alloc_ptr;
    wire         alloc_empty;
    wire         beat_full;
    wire [2:0]   head_ptr;
    wire [3:0]   head_beats;
    wire [6:0]   head_lastkeep;
    wire         head_valid;
    wire         head_committed;
    wire         head_err;
    wire [511:0] rd_data;
    wire         rd_valid;

    pkt_buffer_ctrl #(.BEAT_ADDR_W(3), .PTR_W(3)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .alloc_en(alloc_en),
        .alloc_ptr(alloc_ptr),
        .alloc_empty(alloc_empty),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .beat_full(beat_full),
        .commit_en(commit_en),
        .commit_err(commit_err),
        .commit_ptr(commit_ptr),
        .commit_beats(commit_beats),
        .commit_lastkeep(commit_lastkeep),
        .head_ptr(head_ptr),
        .head_beats(head_beats),
        .head_lastkeep(head_lastkeep),
        .head_valid(head_valid),
        .head_committed(head_committed),
        .head_err(head_err),
        .pop_beat_en(pop_beat_en),
        .rd_data(rd_data),
        .rd_valid(rd_valid),
        .free_en(free_en)
    );
endmodule
