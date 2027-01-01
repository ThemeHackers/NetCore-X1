`timescale 1ns/1ps
`include "netcore_pkg.vh"
module pkt_buffer_ctrl #(
    parameter BEAT_ADDR_W = 6,
    parameter PTR_W       = `BUF_PTR_W
) (
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 alloc_en,
    output wire [PTR_W-1:0]     alloc_ptr,
    output wire                 alloc_empty,
    input  wire                 wr_en,
    input  wire [511:0]         wr_data,
    output wire                 beat_full,
    input  wire                 commit_en,
    input  wire                 commit_err,
    input  wire [PTR_W-1:0]     commit_ptr,
    input  wire [BEAT_ADDR_W:0] commit_beats,
    input  wire [6:0]           commit_lastkeep,
    output wire [PTR_W-1:0]     head_ptr,
    output wire [BEAT_ADDR_W:0] head_beats,
    output wire [6:0]           head_lastkeep,
    output wire                 head_valid,
    output wire                 head_committed,
    output wire                 head_err,
    input  wire                 pop_beat_en,
    output wire [511:0]         rd_data,
    output wire                 rd_valid,
    input  wire                 free_en
);
    localparam BEAT_DEPTH = (1 << BEAT_ADDR_W);
    localparam PKT_SLOTS  = (1 << PTR_W);
    localparam LEN_W      = BEAT_ADDR_W + 1;
    localparam [LEN_W-1:0] BEAT_DEPTH_C = {{BEAT_ADDR_W{1'b0}}, 1'b1} << BEAT_ADDR_W;
    localparam [PTR_W:0]   PKT_SLOTS_C  = {{PTR_W{1'b0}}, 1'b1} << PTR_W;

    reg [511:0]                beat_mem        [0:BEAT_DEPTH-1];
    reg [511:0]                rd_data_q;
    reg                        rd_prefetched;
    reg [BEAT_ADDR_W-1:0]      wr_ptr;
    reg [BEAT_ADDR_W-1:0]      rd_ptr;
    reg [LEN_W-1:0]            beat_cnt_used;

    reg [LEN_W-1:0]            len_beats_mem   [0:PKT_SLOTS-1];
    reg [6:0]                  len_keep_mem    [0:PKT_SLOTS-1];
    reg [PKT_SLOTS-1:0]        slot_committed;
    reg [PKT_SLOTS-1:0]        slot_err;

    reg [PTR_W-1:0]            free_stack      [0:PKT_SLOTS-1];
    reg [PTR_W-1:0]            order_q         [0:PKT_SLOTS-1];
    reg [PTR_W:0]              free_cnt;
    reg [PTR_W-1:0]            ord_head;
    reg [PTR_W-1:0]            ord_tail;
    reg [PTR_W:0]              ord_cnt;
    reg [PTR_W-1:0]            ord_head_slot_q;

    wire [PTR_W-1:0]       alloc_slot_idx = free_cnt[PTR_W-1:0] - {{(PTR_W-1){1'b0}}, 1'b1};
    wire [PTR_W-1:0]       free_top_ptr   = free_stack[alloc_slot_idx];
    wire [PTR_W-1:0]       ord_head_p1    = ord_head + {{(PTR_W-1){1'b0}}, 1'b1};
    wire [PTR_W-1:0]       ord_head_slot  = ord_head_slot_q;
    wire                   do_wr          = wr_en && !beat_full;
    wire                   do_pop         = pop_beat_en && rd_valid;
    wire                   do_alloc       = alloc_en && !alloc_empty;
    wire                   do_free        = free_en && head_valid;
    wire [BEAT_ADDR_W-1:0] rd_ptr_plus1   = rd_ptr + {{(BEAT_ADDR_W-1){1'b0}}, 1'b1};
    wire [BEAT_ADDR_W-1:0] rd_addr_next   = do_pop ? rd_ptr_plus1 : rd_ptr;
    wire                   rd_wr_hazard   = do_wr && (wr_ptr == rd_addr_next);

    assign beat_full      = (beat_cnt_used == BEAT_DEPTH_C);
    assign rd_valid       = (beat_cnt_used != {LEN_W{1'b0}}) && rd_prefetched;
    assign rd_data        = rd_data_q;
    assign alloc_empty    = (free_cnt == {(PTR_W+1){1'b0}});
    assign alloc_ptr      = alloc_empty ? {PTR_W{1'b0}} : free_top_ptr;
    assign head_ptr       = ord_head_slot;
    assign head_valid     = (ord_cnt != {(PTR_W+1){1'b0}});
    assign head_committed = slot_committed[ord_head_slot];
    assign head_err       = slot_err[ord_head_slot];
    assign head_beats     = len_beats_mem[ord_head_slot];
    assign head_lastkeep  = len_keep_mem[ord_head_slot];

    always @(posedge clk) begin
        if (do_wr)
            beat_mem[wr_ptr] <= wr_data;
        rd_data_q <= beat_mem[rd_addr_next];
    end

    integer ri;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr        <= {BEAT_ADDR_W{1'b0}};
            rd_ptr        <= {BEAT_ADDR_W{1'b0}};
            beat_cnt_used <= {LEN_W{1'b0}};
            rd_prefetched <= 1'b0;
            free_cnt      <= PKT_SLOTS_C;
            for (ri = 0; ri < PKT_SLOTS; ri = ri + 1)
                free_stack[ri] <= ri[PTR_W-1:0];
            slot_committed <= {PKT_SLOTS{1'b0}};
            slot_err       <= {PKT_SLOTS{1'b0}};
            ord_head       <= {PTR_W{1'b0}};
            ord_tail       <= {PTR_W{1'b0}};
            ord_cnt        <= {(PTR_W+1){1'b0}};
            ord_head_slot_q <= {PTR_W{1'b0}};
        end else begin
            if (do_wr)
                wr_ptr <= wr_ptr + {{(BEAT_ADDR_W-1){1'b0}}, 1'b1};
            if (do_pop)
                rd_ptr <= rd_ptr_plus1;

            if (rd_wr_hazard)
                rd_prefetched <= 1'b0;
            else if (do_pop)
                rd_prefetched <= (beat_cnt_used > {{(LEN_W-1){1'b0}}, 1'b1}) || do_wr;
            else if (!rd_prefetched && (beat_cnt_used != {LEN_W{1'b0}}))
                rd_prefetched <= 1'b1;

            case ({do_wr, do_pop})
                2'b10:   beat_cnt_used <= beat_cnt_used + {{(LEN_W-1){1'b0}}, 1'b1};
                2'b01:   beat_cnt_used <= beat_cnt_used - {{(LEN_W-1){1'b0}}, 1'b1};
                default: beat_cnt_used <= beat_cnt_used;
            endcase

            if (commit_en) begin
                len_beats_mem[commit_ptr]  <= commit_beats;
                len_keep_mem[commit_ptr]   <= commit_lastkeep;
                for (ri = 0; ri < PKT_SLOTS; ri = ri + 1) begin
                    if (commit_ptr == ri[PTR_W-1:0]) begin
                        slot_committed[ri] <= 1'b1;
                        slot_err[ri]       <= commit_err;
                    end
                end
            end

            if (do_alloc) begin
                order_q[ord_tail] <= free_top_ptr;
                ord_tail          <= ord_tail + {{(PTR_W-1){1'b0}}, 1'b1};
            end
            if (do_free) begin
                if (do_alloc)
                    free_stack[alloc_slot_idx] <= ord_head_slot;
                else
                    free_stack[free_cnt[PTR_W-1:0]] <= ord_head_slot;
                ord_head <= ord_head_p1;
                if (do_alloc && (ord_cnt == {{PTR_W{1'b0}}, 1'b1}))
                    ord_head_slot_q <= free_top_ptr;
                else
                    ord_head_slot_q <= order_q[ord_head_p1];
                for (ri = 0; ri < PKT_SLOTS; ri = ri + 1) begin
                    if (ord_head_slot == ri[PTR_W-1:0]) begin
                        slot_committed[ri] <= 1'b0;
                        slot_err[ri]       <= 1'b0;
                    end
                end
            end
            if (do_alloc && (ord_cnt == {(PTR_W+1){1'b0}}))
                ord_head_slot_q <= free_top_ptr;
            case ({do_alloc, do_free})
                2'b10: begin
                    free_cnt <= free_cnt - {{PTR_W{1'b0}}, 1'b1};
                    ord_cnt  <= ord_cnt + {{PTR_W{1'b0}}, 1'b1};
                end
                2'b01: begin
                    free_cnt <= free_cnt + {{PTR_W{1'b0}}, 1'b1};
                    ord_cnt  <= ord_cnt - {{PTR_W{1'b0}}, 1'b1};
                end
                default: begin
                    free_cnt <= free_cnt;
                    ord_cnt  <= ord_cnt;
                end
            endcase
        end
    end

`ifdef FORMAL
    reg f_past_valid = 1'b0;
    reg f_prev_full = 1'b0;
    reg f_prev_wr = 1'b0;
    reg f_prev_pop = 1'b0;
    reg [LEN_W-1:0] f_prev_cnt = {LEN_W{1'b0}};
    reg [BEAT_ADDR_W-1:0] f_prev_wrptr = {BEAT_ADDR_W{1'b0}};
    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            f_prev_full  <= 1'b0;
            f_prev_wr    <= 1'b0;
            f_prev_pop   <= 1'b0;
            f_prev_cnt   <= {LEN_W{1'b0}};
            f_prev_wrptr <= {BEAT_ADDR_W{1'b0}};
        end else begin
            assume(rst_n);
            assert((free_cnt + ord_cnt) == PKT_SLOTS_C);
            assert(free_cnt <= PKT_SLOTS_C);
            assert(ord_cnt <= PKT_SLOTS_C);
            assert(beat_cnt_used <= BEAT_DEPTH_C);
            assert(alloc_empty == (free_cnt == {(PTR_W+1){1'b0}}));
            assert(beat_full == (beat_cnt_used == BEAT_DEPTH_C));
            assert(!rd_valid || (beat_cnt_used != {LEN_W{1'b0}}));
            assert(head_valid == (ord_cnt != {(PTR_W+1){1'b0}}));
            assert((slot_err & ~slot_committed) == {PKT_SLOTS{1'b0}});
            assert((ord_cnt == {(PTR_W+1){1'b0}}) || (ord_head_slot_q == order_q[ord_head]));
            if (f_prev_full && f_prev_wr) begin
                assert(beat_cnt_used == (f_prev_pop ? (f_prev_cnt - {{(LEN_W-1){1'b0}}, 1'b1}) : f_prev_cnt));
                assert(wr_ptr == f_prev_wrptr);
            end
            f_prev_full  <= beat_full;
            f_prev_wr    <= wr_en;
            f_prev_pop   <= do_pop;
            f_prev_cnt   <= beat_cnt_used;
            f_prev_wrptr <= wr_ptr;
        end
    end
`endif
endmodule
