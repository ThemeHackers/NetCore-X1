// tb_stage1_acl.v - Stage-1 unit test: delay-match alignment, TTL early drop,
// offload OR, drop-lock. TCAM results are driven aligned as the real TCAM presents them.
`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_stage1_acl;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg in_valid = 0;
    reg [`PHV_W-1:0] in_phv = 0;
    reg tcam_valid = 0, tcam_hit = 0;
    reg [1:0] tcam_op = 0, tcam_offload = 0;
    wire out_valid;
    wire [`PHV_W-1:0] out_phv;

    netcore_ma_stage1_acl dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_phv(in_phv),
        .tcam_valid(tcam_valid), .tcam_hit(tcam_hit), .tcam_op(tcam_op),
        .tcam_offload(tcam_offload), .out_valid(out_valid), .out_phv(out_phv));

    integer errors = 0;
    task check;
        input cond; input [8*48-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    function [`PHV_W-1:0] mkphv;
        input [7:0] ttl; input drop; input pdop; input [1:0] flags;
        reg [`PHV_W-1:0] p;
        begin
            p = {`PHV_W{1'b0}};
            p[`PHV_VALID] = 1'b1;
            p[`PHV_ISIPV4] = 1'b1;
            p[`PHV_DROP] = drop;
            p[`PHV_PDROP] = pdop;
            p[`PHV_TTL +: 8] = ttl;
            p[`PHV_OFFLOAD +: 2] = flags;
            p[`PHV_IPDST +: 32] = 32'h0A000001;
            mkphv = p;
        end
    endfunction

    // Drive one packet through: in_valid sampled at edge P0 (input cycle T),
    // tcam result presented during cycle T+3 (set at negedge after P2),
    // stage1 output visible at T+4. Global cycle counter measures latency.
    integer cyc = 0;
    always @(posedge clk) cyc = cyc + 1;
    task run_case;
        input [`PHV_W-1:0] phv;
        input thit; input [1:0] top_; input [1:0] toff;
        output [`PHV_W-1:0] result;
        output integer lat;
        integer c; integer in_cyc;
        begin
            @(negedge clk); in_valid = 1; in_phv = phv;
            @(posedge clk); #1; in_cyc = cyc;
            @(negedge clk); in_valid = 0;
            repeat (2) @(posedge clk);   // now at P2 edge; negedge next is cycle T+3
            @(negedge clk);
            tcam_valid = 1; tcam_hit = thit; tcam_op = top_; tcam_offload = toff;
            @(posedge clk);              // P3 samples tcam result (visible T+3)
            @(negedge clk); tcam_valid = 0; tcam_hit = 0; tcam_offload = 0;
            lat = -1; result = 0;
            // out_* are registers visible during the cycle after P3;
            // sample mid-cycle (negedge) so we see the launching cycle.
            for (c = 0; c < 6 && lat < 0; c = c + 1) begin
                #1;
                if (out_valid) begin lat = cyc - in_cyc; result = out_phv; end
                @(posedge clk); @(negedge clk);
            end
            if (lat < 0) result = out_phv;
        end
    endtask

    reg [`PHV_W-1:0] r;
    integer lat;
    initial begin
        repeat (3) @(posedge clk); rst_n = 1; @(negedge clk);

        // S1: ACL offload OR (anomaly bit1)
        run_case(mkphv(8'd64, 1'b0, 1'b0, 2'b00), 1'b1, `OP_OFFLOAD, 2'b10, r, lat);
        $display("S1 lat=%0d flags=%b drop=%b", lat, r[`PHV_OFFLOAD +: 2], r[`PHV_DROP]);
        check(lat == 3, "S1 stage1 latency: output 3 edges after input sample (=visible cycle +4)");
        check(r[`PHV_OFFLOAD +: 2] === 2'b10, "S1 anomaly offload OR applied");
        check(r[`PHV_DROP] === 1'b0, "S1 not dropped");

        // S1b: offload OR preserves existing bit0 (never overwrite)
        run_case(mkphv(8'd64, 1'b0, 1'b0, 2'b01), 1'b1, `OP_OFFLOAD, 2'b10, r, lat);
        check(r[`PHV_OFFLOAD +: 2] === 2'b11, "S1b OR preserves prior bit (01|10=11)");

        // S2/T4: early drop TTL=1 beats ACL offload
        run_case(mkphv(8'd1, 1'b0, 1'b0, 2'b00), 1'b1, `OP_OFFLOAD, 2'b10, r, lat);
        $display("S2 flags=%b drop=%b egress=%0d", r[`PHV_OFFLOAD +: 2], r[`PHV_DROP], r[`PHV_EGRESS +: 8]);
        check(r[`PHV_DROP] === 1'b1, "T4 TTL=1 early drop");
        check(r[`PHV_OFFLOAD +: 2] === 2'b00, "T4 early drop: ACL offload NOT applied");
        check(r[`PHV_EGRESS +: 8] === 8'd0, "T4 egress forced 0");

        // S3: drop-lock (already dropped input) + ACL offload hit -> unchanged
        run_case(mkphv(8'd64, 1'b1, 1'b0, 2'b00), 1'b1, `OP_OFFLOAD, 2'b10, r, lat);
        check(r[`PHV_DROP] === 1'b1, "S3 drop-lock keeps drop");
        check(r[`PHV_OFFLOAD +: 2] === 2'b00, "S3 drop-lock: offload not applied");

        // S4: TCAM DROP op
        run_case(mkphv(8'd64, 1'b0, 1'b0, 2'b00), 1'b1, `OP_DROP, 2'b00, r, lat);
        check(r[`PHV_DROP] === 1'b1, "S4 ACL DROP op drops");

        // S5: parse_drop input passes as drop
        run_case(mkphv(8'd64, 1'b0, 1'b1, 2'b00), 1'b0, `OP_PASS, 2'b00, r, lat);
        check(r[`PHV_DROP] === 1'b1, "S5 parse_drop propagates as drop");

        if (errors == 0) $display("tb_stage1_acl: ALL PASS");
        else $display("tb_stage1_acl: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_stage1_acl FAILED");
        $finish;
    end
endmodule
