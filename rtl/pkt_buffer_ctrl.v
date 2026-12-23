`timescale 1ns/1ps
// pkt_buffer_ctrl.v - Payload beat FIFO (beats 1..N; beat 0 travels with the PHV)
// plus a packet-slot free-list and per-slot length metadata. alloc at beat 0,
// commit at tlast, free returns the head slot. Scaled-down sim sizes (see docs).
`include "netcore_pkg.vh"
module pkt_buffer_ctrl #(
    parameter BEAT_DEPTH = 64,   // payload beats stored (sim scale-down)
    parameter PKT_SLOTS  = 16,   // packet slots (free-list entries)
    parameter PTR_W      = 8
) (
    input  wire                     clk,
    input  wire                     rst_n,
    // alloc / write side
    input  wire                     alloc_en,
    output wire [PTR_W-1:0]         alloc_ptr,
    output wire                     alloc_empty,
    input  wire                     wr_en,
    input  wire [511:0]             wr_data,
    input  wire                     commit_en,       // with slot = commit_ptr
    // PTR_W is generic; sim uses 16 slots so upper pointer bits are reserved.
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [PTR_W-1:0]         commit_ptr,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire [7:0]               commit_beats,    // total beats incl beat0
    input  wire [6:0]               commit_lastkeep, // valid bytes in last beat
    // read side (head packet)
    output wire [PTR_W-1:0]         head_ptr,
    output wire [7:0]               head_beats,
    output wire [6:0]               head_lastkeep,
    output wire                     head_valid,
    output wire                     head_committed,
    input  wire                     pop_beat_en,
    output wire [511:0]             rd_data,
    output wire                     rd_valid,        // beat FIFO non-empty
    input  wire                     free_en
);
    // beat FIFO
    reg [511:0] beat_mem [0:BEAT_DEPTH-1];
    reg [6:0]   wr_ptr, rd_ptr;   // BEAT_DEPTH<=128 assumed for sim model

    // per-slot metadata SRAMs
    reg [7:0] len_beats_mem [0:PKT_SLOTS-1];
    reg [6:0] len_keep_mem  [0:PKT_SLOTS-1];
    reg       slot_committed[0:PKT_SLOTS-1];

    // free-list stack (LIFO) + order queue (FIFO of allocated slots)
    reg [PTR_W-1:0] free_stack [0:PKT_SLOTS-1];
    reg [PTR_W-1:0] order_q    [0:PKT_SLOTS-1];
    integer free_cnt;             // number of entries in free_stack
    integer ord_head, ord_tail;   // circular indices into order_q

    integer i;
`ifndef SYNTHESIS
    initial begin
        for (i = 0; i < PKT_SLOTS; i = i + 1) begin
            free_stack[i] = i[PTR_W-1:0];            // slot i
            len_beats_mem[i] = 0; len_keep_mem[i] = 0; slot_committed[i] = 0;
            order_q[i] = 0;
        end
    end
`endif

    // free_cnt / ord_* power-on values come from the reset branch.
    assign alloc_empty = (free_cnt <= 0);
    assign alloc_ptr   = free_stack[(free_cnt > 0) ? free_cnt-1 : 0];
    assign head_ptr    = order_q[ord_head];
    assign head_valid  = (ord_tail != ord_head);
    assign head_committed = slot_committed[head_ptr[3:0]];
    assign head_beats  = len_beats_mem[head_ptr[3:0]];
    assign head_lastkeep = len_keep_mem[head_ptr[3:0]];
    assign rd_valid    = (wr_ptr != rd_ptr);
    assign rd_data     = beat_mem[rd_ptr[5:0]];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 0; rd_ptr <= 0;
            free_cnt <= PKT_SLOTS;
            ord_head <= 0; ord_tail <= 0;
            for (i = 0; i < PKT_SLOTS; i = i + 1) begin
                free_stack[i] <= i[PTR_W-1:0];
                slot_committed[i] <= 1'b0;
            end
        end else begin
            // alloc and free can coincide; free_cnt is updated once in the
            // combined case at the end of this block.
            if (alloc_en && (free_cnt > 0)) begin
                order_q[ord_tail] <= free_stack[free_cnt-1];
                ord_tail <= (ord_tail == PKT_SLOTS-1) ? 0 : ord_tail + 1;
            end
            if (wr_en) begin
                beat_mem[wr_ptr[5:0]] <= wr_data;
                wr_ptr <= (wr_ptr == BEAT_DEPTH-1) ? 7'd0 : wr_ptr + 7'd1;
            end
            if (commit_en) begin
                len_beats_mem[commit_ptr[3:0]] <= commit_beats;
                len_keep_mem[commit_ptr[3:0]]  <= commit_lastkeep;
                slot_committed[commit_ptr[3:0]] <= 1'b1;
            end
            if (pop_beat_en && rd_valid) begin
                rd_ptr <= (rd_ptr == BEAT_DEPTH-1) ? 7'd0 : rd_ptr + 7'd1;
            end
            if (free_en && (ord_tail != ord_head)) begin
                if (alloc_en && (free_cnt > 0))
                    free_stack[free_cnt-1] <= order_q[ord_head]; // replace popped top
                else
                    free_stack[free_cnt] <= order_q[ord_head];
                ord_head <= (ord_head == PKT_SLOTS-1) ? 0 : ord_head + 1;
                slot_committed[order_q[ord_head][3:0]] <= 1'b0;
            end
            case ({(alloc_en && (free_cnt > 0)),
                   (free_en && (ord_tail != ord_head))})
                2'b10: free_cnt <= free_cnt - 1;
                2'b01: free_cnt <= free_cnt + 1;
                default: free_cnt <= free_cnt;
            endcase
        end
    end
endmodule
