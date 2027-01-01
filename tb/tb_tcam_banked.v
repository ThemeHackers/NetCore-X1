`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_tcam_banked;
    reg clk = 0;
    reg rst_n = 0;
    always #2 clk = ~clk;

    reg                     lookup_valid = 0;
    reg [`TCAM_KEY_W-1:0]   lookup_key = 0;
    wire                    hit_o;
    wire                    valid_o;
    wire [1:0]              op_o;
    wire [1:0]              offload_o;
    wire [`TCAM_IDX_W-1:0]  index_o;
    reg                     cfg_we = 0;
    reg                     cfg_shadow = 0;
    reg                     cfg_valid_i = 0;
    reg                     swap_req = 0;
    reg [`TCAM_BANK_W-1:0]  cfg_bank = 0;
    reg [`TCAM_ENTRY_W-1:0] cfg_entry = 0;
    reg [`TCAM_KEY_W-1:0]   cfg_key = 0;
    reg [`TCAM_KEY_W-1:0]   cfg_mask = 0;
    reg [1:0]               cfg_op = 0;
    reg [1:0]               cfg_offload = 0;
    wire                    active_shadow;

    tcam_acl_lookup dut (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(lookup_valid),
        .lookup_key(lookup_key),
        .hit_o(hit_o),
        .op_o(op_o),
        .offload_o(offload_o),
        .index_o(index_o),
        .valid_o(valid_o),
        .cfg_we(cfg_we),
        .cfg_shadow(cfg_shadow),
        .cfg_bank(cfg_bank),
        .cfg_entry(cfg_entry),
        .cfg_key(cfg_key),
        .cfg_mask(cfg_mask),
        .cfg_valid_i(cfg_valid_i),
        .cfg_op(cfg_op),
        .cfg_offload(cfg_offload),
        .swap_req(swap_req),
        .active_shadow_o(active_shadow)
    );

    integer errors = 0;

    task check;
        input cond;
        input [8*56-1:0] name;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FAIL: %0s", name);
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    task write_entry;
        input shadow;
        input [`TCAM_BANK_W-1:0]  bank;
        input [`TCAM_ENTRY_W-1:0] entry;
        input [31:0] ip;
        input [15:0] port;
        input [7:0]  proto;
        input valid_i;
        input [1:0]  op;
        input [1:0]  off;
        begin
            @(negedge clk);
            cfg_shadow  = shadow;
            cfg_bank    = bank;
            cfg_entry   = entry;
            cfg_key     = {ip, port, proto};
            cfg_mask    = {`TCAM_KEY_W{1'b1}};
            cfg_valid_i = valid_i;
            cfg_op      = op;
            cfg_offload = off;
            cfg_we      = 1'b1;
            @(posedge clk);
            @(negedge clk);
            cfg_we      = 1'b0;
        end
    endtask

    task lookup;
        input [31:0] ip;
        input [15:0] port;
        input [7:0]  proto;
        output integer lat;
        integer c;
        begin
            @(negedge clk);
            lookup_key   = {ip, port, proto};
            lookup_valid = 1'b1;
            @(posedge clk);
            @(negedge clk);
            lookup_valid = 1'b0;
            lat = -1;
            for (c = 0; c < 12 && lat < 0; c = c + 1) begin
                @(posedge clk);
                #1;
                if (valid_o && lat < 0)
                    lat = c + 1;
            end
        end
    endtask

    integer lat;
    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        write_entry(1'b0, 2'd0, 4'd5,  32'h0A000001, 16'd80,  8'd6, 1'b1, `OP_DROP,    2'b00);
        write_entry(1'b0, 2'd2, 4'd1,  32'h0A000001, 16'd80,  8'd6, 1'b1, `OP_OFFLOAD, 2'b10);
        write_entry(1'b0, 2'd0, 4'd11, 32'h0A000002, 16'd443, 8'd6, 1'b1, `OP_DROP,    2'b00);
        write_entry(1'b0, 2'd0, 4'd6,  32'h0A000002, 16'd443, 8'd6, 1'b1, `OP_OFFLOAD, 2'b01);
        write_entry(1'b0, 2'd1, 4'd3,  32'h0A000003, 16'd53,  8'd17, 1'b1, `OP_OFFLOAD, 2'b10);
        write_entry(1'b0, 2'd1, 4'd1,  32'h0A000003, 16'd53,  8'd17, 1'b1, `OP_DROP,    2'b00);
        check(active_shadow === 1'b0, "T3 shadow0 active initially");

        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        $display("lookup1 lat=%0d hit=%b op=%0d idx=%0d", lat, hit_o, op_o, index_o);
        check(lat == 3, "T3a TCAM 4-stage result ready 3 edges after sample");
        check(hit_o === 1'b1 && index_o === {2'd0, 4'd5} && op_o === `OP_DROP,
              "T3a cross-bank lowest index wins");

        lookup(32'h0A000002, 16'd443, 8'd6, lat);
        check(hit_o === 1'b1 && index_o === {2'd0, 4'd6} && offload_o === 2'b01,
              "T3b cross-group lowest entry wins");

        lookup(32'h0A000003, 16'd53, 8'd17, lat);
        check(hit_o === 1'b1 && index_o === {2'd1, 4'd1} && op_o === `OP_DROP,
              "T3c intra-group lowest offset wins");

        lookup(32'h0A000099, 16'd1, 8'd17, lat);
        check(hit_o === 1'b0 && lat == 3, "T3d miss returns valid with hit=0");

        write_entry(1'b0, 2'd1, 4'd1, 32'h0A000003, 16'd53, 8'd17, 1'b0, `OP_DROP, 2'b00);
        lookup(32'h0A000003, 16'd53, 8'd17, lat);
        check(hit_o === 1'b1 && index_o === {2'd1, 4'd3} && op_o === `OP_OFFLOAD,
              "T3e invalidating entry promotes next lowest priority");

        write_entry(1'b1, 2'd0, 4'd5, 32'h0A000001, 16'd80, 8'd6, 1'b1, `OP_PASS, 2'b00);
        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        check(op_o === `OP_DROP, "T12 pre-swap old ruleset still active");

        @(negedge clk);
        swap_req = 1'b1;
        @(posedge clk);
        @(negedge clk);
        swap_req = 1'b0;
        check(active_shadow === 1'b1, "T12 active_shadow flipped after swap edge");

        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        check(hit_o === 1'b1 && op_o === `OP_PASS && index_o === {2'd0, 4'd5},
              "T12 post-swap new ruleset active");

        lookup(32'h0A000002, 16'd443, 8'd6, lat);
        check(hit_o === 1'b0, "T12 post-swap shadow0-only rule absent");

        @(negedge clk);
        lookup_key   = {32'h0A000001, 16'd80, 8'd6};
        lookup_valid = 1'b1;
        @(posedge clk);
        @(negedge clk);
        lookup_valid = 1'b0;
        cfg_shadow   = 1'b1;
        cfg_bank     = 2'd0;
        cfg_entry    = 4'd5;
        cfg_key      = {32'h0A000001, 16'd80, 8'd6};
        cfg_mask     = {`TCAM_KEY_W{1'b1}};
        cfg_valid_i  = 1'b1;
        cfg_op       = `OP_DROP;
        cfg_offload  = 2'b11;
        cfg_we       = 1'b1;
        @(posedge clk);
        @(negedge clk);
        cfg_we       = 1'b0;
        @(posedge clk);
        @(posedge clk);
        #1;
        check(valid_o === 1'b1 && hit_o === 1'b1 && op_o === `OP_PASS && offload_o === 2'b00,
              "T13 mid-pipeline cfg_we does not tear op/off");

        lookup(32'h0A000001, 16'd80, 8'd6, lat);
        check(hit_o === 1'b1 && op_o === `OP_DROP && offload_o === 2'b11,
              "T13 subsequent lookup sees updated op/off");

        if (errors == 0)
            $display("tb_tcam_banked: ALL PASS");
        else begin
            $display("tb_tcam_banked: %0d FAILURES", errors);
            $fatal(1, "tb_tcam_banked FAILED");
        end
        $finish;
    end
endmodule
