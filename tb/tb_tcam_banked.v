// tb_tcam_banked.v - TCAM unit test at full scale (8x512): cross-bank/cross-group
// priority (T3) and shadow-bank atomic swap (T12 module part).
`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_tcam_banked;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg        lookup_valid = 0;
    reg [55:0] lookup_key = 0;
    wire       hit_o, valid_o;
    wire [1:0] op_o, offload_o;
    wire [11:0] index_o;
    reg        cfg_we = 0, cfg_shadow = 0, cfg_valid_i = 0, swap_req = 0;
    reg [2:0]  cfg_bank = 0;
    reg [8:0]  cfg_entry = 0;
    reg [55:0] cfg_key = 0, cfg_mask = 0;
    reg [1:0]  cfg_op = 0, cfg_offload = 0;
    wire       active_shadow;

    tcam_acl_lookup dut (
        .clk(clk), .rst_n(rst_n),
        .lookup_valid(lookup_valid), .lookup_key(lookup_key),
        .hit_o(hit_o), .op_o(op_o), .offload_o(offload_o),
        .index_o(index_o), .valid_o(valid_o),
        .cfg_we(cfg_we), .cfg_shadow(cfg_shadow), .cfg_bank(cfg_bank),
        .cfg_entry(cfg_entry), .cfg_key(cfg_key), .cfg_mask(cfg_mask),
        .cfg_valid_i(cfg_valid_i), .cfg_op(cfg_op), .cfg_offload(cfg_offload),
        .swap_req(swap_req), .active_shadow_o(active_shadow));

    integer errors = 0;
    integer cyc_at_lookup;

    task check;
        input cond; input [8*48-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    task write_entry;
        input shadow; input [2:0] bank; input [8:0] entry;
        input [31:0] ip; input [15:0] port; input [7:0] proto;
        input [1:0] op; input [1:0] off;
        begin
            @(negedge clk);
            cfg_shadow = shadow; cfg_bank = bank; cfg_entry = entry;
            cfg_key = {ip, port, proto}; cfg_mask = {56{1'b1}};
            cfg_valid_i = 1; cfg_op = op; cfg_offload = off; cfg_we = 1;
            @(posedge clk); @(negedge clk); cfg_we = 0;
        end
    endtask

    // drive lookup for 1 cycle; wait for valid_o; capture outputs; return latency
    task lookup;
        input [31:0] ip; input [15:0] port; input [7:0] proto;
        output integer lat;
        integer c;
        begin
            @(negedge clk); lookup_key = {ip, port, proto}; lookup_valid = 1;
            cyc_at_lookup = 0;
            @(posedge clk); @(negedge clk); lookup_valid = 0;
            lat = -1;
            for (c = 0; c < 20 && lat < 0; c = c + 1) begin
                @(posedge clk); #1;
                if (valid_o && lat < 0) lat = c + 1; // cycles after sample edge
            end
        end
    endtask

    integer lat;
    initial begin
        repeat (3) @(posedge clk); rst_n = 1; @(negedge clk);

        // shadow0 rules
        write_entry(0, 3'd0, 9'd5,   32'h0A000001, 16'd80,  8'd6, `OP_DROP,    2'b00);
        write_entry(0, 3'd5, 9'd3,   32'h0A000001, 16'd80,  8'd6, `OP_OFFLOAD, 2'b10);
        write_entry(0, 3'd0, 9'd200, 32'h0A000002, 16'd443, 8'd6, `OP_DROP,    2'b00);
        write_entry(0, 3'd0, 9'd130, 32'h0A000002, 16'd443, 8'd6, `OP_OFFLOAD, 2'b01);
        check(active_shadow === 1'b0, "T3 shadow0 active initially");

        // T3a: cross-bank conflict bank0/entry5 (DROP) vs bank5/entry3 (OFFLOAD)
        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        $display("lookup1 lat=%0d hit=%b op=%0d idx=%0d", lat, hit_o, op_o, index_o);
        check(hit_o === 1'b1, "T3a hit");
        check(index_o === 12'd5, "T3a lowest global index (bank0 entry5) wins over bank5");
        check(op_o === `OP_DROP, "T3a winner action DROP");

        // T3b: same-bank cross-group conflict entry130 (grp2) vs entry200 (grp3)
        lookup(32'h0A000002, 16'd443, 8'd6, lat);
        $display("lookup2 lat=%0d hit=%b op=%0d idx=%0d", lat, hit_o, op_o, index_o);
        check(hit_o === 1'b1, "T3b hit");
        check(index_o === 12'd130, "T3b lowest entry (130, grp2) wins over 200 (grp3)");

        // miss
        lookup(32'h0A000099, 16'd1, 8'd17, lat);
        check(valid_o === 1'b1 || lat >= 0, "T3c valid pulse on miss lookup");
        check(hit_o === 1'b0, "T3c miss -> hit=0");

        // shadow1: same key1 -> PASS at bank0 entry5
        write_entry(1, 3'd0, 9'd5, 32'h0A000001, 16'd80, 8'd6, `OP_PASS, 2'b00);
        // before swap: still old (DROP)
        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        check(op_o === `OP_DROP, "T12 pre-swap old ruleset still active");
        // atomic swap (1-cycle pulse)
        @(negedge clk); swap_req = 1;
        @(posedge clk); @(negedge clk); swap_req = 0;
        check(active_shadow === 1'b1, "T12 active_shadow flipped after swap edge");
        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        check(hit_o === 1'b1 && op_o === `OP_PASS, "T12 post-swap new ruleset (PASS) active");
        check(index_o === 12'd5, "T12 post-swap index");
        // key2 exists only in shadow0 -> miss after swap (no half-old/half-new mix)
        lookup(32'h0A000002, 16'd443, 8'd6, lat);
        check(hit_o === 1'b0, "T12 post-swap shadow0-only rule gone (atomic, not mixed)");

        if (errors == 0) $display("tb_tcam_banked: ALL PASS");
        else $display("tb_tcam_banked: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_tcam_banked FAILED");
        $finish;
    end
endmodule
