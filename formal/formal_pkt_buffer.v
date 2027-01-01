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

    localparam SLOTS = 8;

    wire do_alloc = alloc_en && !alloc_empty;
    wire do_free = free_en && head_valid;

    reg        f_past_valid = 1'b0;
    reg [7:0]  in_use;
    reg [7:0]  sh_commit;
    reg [7:0]  sh_err;
    reg [2:0]  sh_order [0:7];
    reg [2:0]  sh_head;
    reg [2:0]  sh_tail;
    reg [3:0]  sh_cnt;

    reg [3:0] use_cnt;
    integer ci_c;
    always @* begin
        use_cnt = 4'd0;
        for (ci_c = 0; ci_c < SLOTS; ci_c = ci_c + 1)
            use_cnt = use_cnt + {3'd0, in_use[ci_c]};
    end
    integer ci_s;

    always @(posedge clk) begin
        f_past_valid <= 1'b1;
        if (!f_past_valid) begin
            assume(!rst_n);
            in_use    <= 8'd0;
            sh_commit <= 8'd0;
            sh_err    <= 8'd0;
            sh_head   <= 3'd0;
            sh_tail   <= 3'd0;
            sh_cnt    <= 4'd0;
            for (ci_s = 0; ci_s < SLOTS; ci_s = ci_s + 1)
                sh_order[ci_s] <= 3'd0;
        end else begin
            assume(rst_n);
            if (commit_en) begin
                assume(sh_commit[commit_ptr] || in_use[commit_ptr] ||
                       (do_alloc && (commit_ptr == alloc_ptr)));
                assume(commit_beats != 4'd0);
                assume(commit_beats <= 4'd8);
                if (do_free)
                    assume(commit_ptr != head_ptr);
            end
            assert(head_valid == (use_cnt != 4'd0));
            assert(alloc_empty == (use_cnt == 4'd8));
            if (do_alloc)
                assert(!in_use[alloc_ptr]);
            if (do_free)
                assert(in_use[head_ptr]);
            if (head_valid) begin
                assert(in_use[head_ptr]);
                assert(head_ptr == sh_order[sh_head]);
                assert(head_committed == sh_commit[head_ptr]);
                assert(head_err == sh_err[head_ptr]);
            end

            if (do_alloc) begin
                in_use[alloc_ptr] <= 1'b1;
                sh_order[sh_tail] <= alloc_ptr;
                sh_tail <= sh_tail + 3'd1;
            end
            if (do_free) begin
                in_use[head_ptr] <= 1'b0;
                sh_commit[head_ptr] <= 1'b0;
                sh_err[head_ptr] <= 1'b0;
                sh_head <= sh_head + 3'd1;
            end
            if (commit_en) begin
                sh_commit[commit_ptr] <= 1'b1;
                sh_err[commit_ptr] <= commit_err;
            end
            case ({do_alloc, do_free})
                2'b10: sh_cnt <= sh_cnt + 4'd1;
                2'b01: sh_cnt <= sh_cnt - 4'd1;
                default: sh_cnt <= sh_cnt;
            endcase
            assert(sh_cnt == use_cnt);
            cover(do_alloc);
            cover(do_alloc && commit_en && (commit_ptr == alloc_ptr) && commit_err);
            cover(head_valid && head_committed);
            cover(head_valid && head_err);
            cover(do_free);
            cover(do_alloc && do_free);
            cover(rd_valid && pop_beat_en);
            cover(beat_full && wr_en);
        end
    end
endmodule
