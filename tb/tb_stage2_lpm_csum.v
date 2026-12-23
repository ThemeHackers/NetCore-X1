// tb_stage2_lpm_csum.v - LPM + Stage-2 unit test: longest prefix, MAC swap, TTL-1,
// RFC 1624 checksum incl. end-around-carry edges (T8), drop-lock.
`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_stage2_lpm_csum;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg in_valid = 0;
    reg [`PHV_W-1:0] in_phv = 0;
    wire lpm_hit, lpm_valid;
    wire [7:0] lpm_egress;
    wire out_valid;
    wire [`PHV_W-1:0] out_phv;

    reg        lcfg_we = 0, lcfg_valid = 0;
    reg [31:0] lcfg_prefix = 0;
    reg [5:0]  lcfg_plen = 0;
    reg [7:0]  lcfg_egress = 0, lcfg_index = 0;

    lpm_ipv4_lookup #(.DEPTH(16)) u_lpm (
        .clk(clk), .rst_n(rst_n),
        .lookup_valid(in_valid), .lookup_ip(in_phv[`PHV_IPDST +: 32]),
        .hit_o(lpm_hit), .egress_o(lpm_egress), .valid_o(lpm_valid),
        .cfg_we(lcfg_we), .cfg_prefix(lcfg_prefix), .cfg_plen(lcfg_plen),
        .cfg_egress(lcfg_egress), .cfg_index(lcfg_index), .cfg_valid_i(lcfg_valid));

    netcore_ma_stage2_lpm #(.LPM_LATENCY(1)) u_s2 (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_phv(in_phv),
        .lpm_valid(lpm_valid), .lpm_hit(lpm_hit), .lpm_egress(lpm_egress),
        .out_valid(out_valid), .out_phv(out_phv));

    integer errors = 0;
    task check;
        input cond; input [8*48-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    // independent one's-complement checksum (integer arithmetic, RFC1071 fold)
    function [15:0] oc_sum;
        input [31:0] v;
        reg [31:0] s;
        begin
            s = v;
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            oc_sum = s[15:0];
        end
    endfunction
    function [15:0] full_csum;
        input [31:0] src; input [31:0] dst;
        input [7:0] ttl; input [7:0] proto; input [15:0] id; input [15:0] totlen;
        reg [31:0] s;
        begin
            s = 32'h4500 + totlen + id + 16'h4000 + ((ttl << 8) | proto) +
                (src >> 16) + (src & 32'hFFFF) + (dst >> 16) + (dst & 32'hFFFF);
            full_csum = ~oc_sum(s);
        end
    endfunction
    // independent RFC1624 with integer math
    function [15:0] rfc1624_ref;
        input [15:0] hc; input [15:0] mold; input [15:0] mnew;
        reg [31:0] s;
        begin
            s = (~hc & 32'hFFFF) + (~mold & 32'hFFFF);
            s = (s & 32'hFFFF) + (s >> 16);
            s = s + mnew;
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            rfc1624_ref = ~s[15:0];
        end
    endfunction

    task lpm_write;
        input [31:0] pref; input [5:0] plen; input [7:0] egr; input [7:0] idx;
        begin
            @(negedge clk);
            lcfg_prefix = pref; lcfg_plen = plen; lcfg_egress = egr;
            lcfg_index = idx; lcfg_valid = 1; lcfg_we = 1;
            @(posedge clk); @(negedge clk); lcfg_we = 0;
        end
    endtask

    function [`PHV_W-1:0] mkphv;
        input [31:0] dstip; input [7:0] ttl; input [15:0] csum; input drop;
        reg [`PHV_W-1:0] p;
        begin
            p = {`PHV_W{1'b0}};
            p[`PHV_VALID] = 1'b1; p[`PHV_ISIPV4] = 1'b1; p[`PHV_DROP] = drop;
            p[`PHV_SMAC +: 48] = 48'h66778899AABB;
            p[`PHV_DMAC +: 48] = 48'h001122334455;
            p[`PHV_IPSRC +: 32] = 32'h0A000001;
            p[`PHV_IPDST +: 32] = dstip;
            p[`PHV_TTL +: 8] = ttl; p[`PHV_PROTO +: 8] = 8'd6;
            p[`PHV_CSUM +: 16] = csum;
            mkphv = p;
        end
    endfunction

    task run_case;
        input [`PHV_W-1:0] phv;
        output [`PHV_W-1:0] result;
        integer c; integer lat2;
        begin
            @(negedge clk); in_valid = 1; in_phv = phv;
            @(posedge clk); @(negedge clk); in_valid = 0;
            lat2 = -1; result = 0;
            for (c = 0; c < 8 && lat2 < 0; c = c + 1) begin
                @(posedge clk); #1;
                if (out_valid) begin lat2 = c + 1; result = out_phv; end
            end
            result = out_phv;
            $display("  stage2 lat=%0d", lat2);
        end
    endtask

    reg [`PHV_W-1:0] r;
    reg [15:0] cs0, cs_exp;
    initial begin
        repeat (3) @(posedge clk); rst_n = 1; @(negedge clk);
        lpm_write(32'h0A000000, 6'd8,  8'd9, 8'd0);  // 10.0.0.0/8  -> 9
        lpm_write(32'h0A000000, 6'd24, 8'd7, 8'd1);  // 10.0.0.0/24 -> 7 (longer wins)

        // L1: hit /24 (longest), swap MAC, TTL-1, RFC1624 == full recompute
        cs0 = full_csum(32'h0A000001, 32'h0A00005A, 8'd64, 8'd6, 16'h1234, 16'd40);
        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b0), r);
        cs_exp = full_csum(32'h0A000001, 32'h0A00005A, 8'd63, 8'd6, 16'h1234, 16'd40);
        check(r[`PHV_EGRESS +: 8] === 8'd7, "L1 longest-prefix /24 egress=7 (not /8=9)");
        check(r[`PHV_DMAC +: 48] === 48'h66778899AABB, "L1 dst MAC = old src (swap)");
        check(r[`PHV_SMAC +: 48] === 48'h001122334455, "L1 src MAC = old dst (swap)");
        check(r[`PHV_TTL +: 8] === 8'd63, "L1 TTL decremented");
        check(r[`PHV_CSUM +: 16] === cs_exp, "L1 RFC1624 == full RFC791 recompute");
        check(r[`PHV_DROP] === 1'b0, "L1 not dropped");

        // L2: LPM miss -> drop, egress 0
        run_case(mkphv(32'hC0A80101, 8'd64, cs0, 1'b0), r);
        check(r[`PHV_DROP] === 1'b1, "L2 LPM miss drops");
        check(r[`PHV_EGRESS +: 8] === 8'd0, "L2 miss egress=0");

        // L3/T10: drop-lock (incoming drop + LPM hit) -> stays dropped, no swap
        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b1), r);
        check(r[`PHV_DROP] === 1'b1, "L3 drop-lock keeps drop");
        check(r[`PHV_EGRESS +: 8] === 8'd0, "L3 drop-lock egress=0 despite LPM hit");
        check(r[`PHV_SMAC +: 48] === 48'h66778899AABB, "L3 drop-lock MACs untouched");

        // T8: RFC1624 end-around-carry edges (old word 0x4006 -> new 0x3F06)
        run_case(mkphv(32'h0A00005A, 8'd64, 16'hFEFF, 1'b0), r);
        $display("  edge FEFF -> %h (ref %h)", r[`PHV_CSUM +: 16],
                 rfc1624_ref(16'hFEFF, 16'h4006, 16'h3F06));
        check(r[`PHV_CSUM +: 16] === rfc1624_ref(16'hFEFF, 16'h4006, 16'h3F06),
              "T8 csum=FEFF end-around carry");
        run_case(mkphv(32'h0A00005A, 8'd64, 16'hFFFF, 1'b0), r);
        $display("  edge FFFF -> %h (ref %h)", r[`PHV_CSUM +: 16],
                 rfc1624_ref(16'hFFFF, 16'h4006, 16'h3F06));
        check(r[`PHV_CSUM +: 16] === rfc1624_ref(16'hFFFF, 16'h4006, 16'h3F06),
              "T8 csum=FFFF edge");
        run_case(mkphv(32'h0A00005A, 8'd64, 16'h0000, 1'b0), r);
        $display("  edge 0000 -> %h (ref %h)", r[`PHV_CSUM +: 16],
                 rfc1624_ref(16'h0000, 16'h4006, 16'h3F06));
        check(r[`PHV_CSUM +: 16] === rfc1624_ref(16'h0000, 16'h4006, 16'h3F06),
              "T8 csum=0000 edge");

        if (errors == 0) $display("tb_stage2_lpm_csum: ALL PASS");
        else $display("tb_stage2_lpm_csum: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_stage2 FAILED");
        $finish;
    end
endmodule
