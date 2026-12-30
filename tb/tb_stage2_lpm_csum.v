`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_stage2_lpm_csum;
    reg clk = 0;
    reg rst_n = 0;
    always #2 clk = ~clk;

    reg                   in_valid = 0;
    reg [`PHV_W-1:0]      in_phv = 0;
    wire                  lpm_hit;
    wire                  lpm_valid;
    wire [7:0]            lpm_egress;
    wire                  out_valid;
    wire                  out_l4_valid;
    wire [31:0]           out_ip_dst;
    wire [15:0]           out_dport;
    wire [`DESC_W-1:0]    out_desc;

    reg                   lcfg_we = 0;
    reg                   lcfg_valid = 0;
    reg [31:0]            lcfg_prefix = 0;
    reg [5:0]             lcfg_plen = 0;
    reg [7:0]             lcfg_egress = 0;
    reg [`LPM_IDX_W-1:0]  lcfg_index = 0;

    lpm_ipv4_lookup #(.IDX_W(`LPM_IDX_W)) u_lpm (
        .clk(clk),
        .rst_n(rst_n),
        .lookup_valid(in_valid),
        .lookup_ip(in_phv[`PHV_IPDST +: 32]),
        .hit_o(lpm_hit),
        .egress_o(lpm_egress),
        .valid_o(lpm_valid),
        .cfg_we(lcfg_we),
        .cfg_prefix(lcfg_prefix),
        .cfg_plen(lcfg_plen),
        .cfg_egress(lcfg_egress),
        .cfg_index(lcfg_index),
        .cfg_valid_i(lcfg_valid)
    );

    netcore_ma_stage2_lpm #(.LPM_LATENCY(3)) u_s2 (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_phv(in_phv[`PHV_PIPE_W-1:0]),
        .lpm_valid(lpm_valid),
        .lpm_hit(lpm_hit),
        .lpm_egress(lpm_egress),
        .out_valid(out_valid),
        .out_l4_valid(out_l4_valid),
        .out_ip_dst(out_ip_dst),
        .out_dport(out_dport),
        .out_desc(out_desc)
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
        input [31:0] src;
        input [31:0] dst;
        input [7:0]  ttl;
        input [7:0]  proto;
        input [15:0] id;
        input [15:0] totlen;
        reg [31:0] s;
        begin
            s = 32'h4500 + totlen + id + 16'h4000 + ((ttl << 8) | proto) +
                (src >> 16) + (src & 32'hFFFF) + (dst >> 16) + (dst & 32'hFFFF);
            full_csum = ~oc_sum(s);
        end
    endfunction

    function [15:0] rfc1624_ref;
        input [15:0] hc;
        input [15:0] mold;
        input [15:0] mnew;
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
        input [31:0]           pref;
        input [5:0]            plen;
        input [7:0]            egr;
        input [`LPM_IDX_W-1:0] idx;
        input                  vld;
        begin
            @(negedge clk);
            lcfg_prefix = pref;
            lcfg_plen   = plen;
            lcfg_egress = egr;
            lcfg_index  = idx;
            lcfg_valid  = vld;
            lcfg_we     = 1'b1;
            @(posedge clk);
            @(negedge clk);
            lcfg_we     = 1'b0;
        end
    endtask

    function [`PHV_W-1:0] mkphv;
        input [31:0] dstip;
        input [7:0]  ttl;
        input [15:0] csum;
        input        drop;
        input        vlan;
        reg [`PHV_W-1:0] p;
        begin
            p = {`PHV_W{1'b0}};
            p[`PHV_ISIPV4]      = 1'b1;
            p[`PHV_DROP]        = drop;
            p[`PHV_L4VALID]     = 1'b1;
            p[`PHV_SMAC +: 48]  = 48'h66778899AABB;
            p[`PHV_DMAC +: 48]  = 48'h001122334455;
            p[`PHV_IPDST +: 32] = dstip;
            p[`PHV_TTL +: 8]    = ttl;
            p[`PHV_PROTO +: 8]  = 8'd6;
            p[`PHV_CSUM +: 16]  = csum;
            p[`PHV_DPORT +: 16] = 16'd443;
            p[`PHV_VLAN]        = vlan;
            mkphv = p;
        end
    endfunction

    task run_case;
        input  [`PHV_W-1:0]  phv;
        output [`DESC_W-1:0] result;
        integer c;
        integer lat2;
        begin
            @(negedge clk);
            in_valid = 1'b1;
            in_phv   = phv;
            @(posedge clk);
            @(negedge clk);
            in_valid = 1'b0;
            lat2   = -1;
            result = {`DESC_W{1'b0}};
            for (c = 0; c < 12 && lat2 < 0; c = c + 1) begin
                @(posedge clk);
                #1;
                if (out_valid) begin
                    lat2   = c + 1;
                    result = out_desc;
                end
            end
            $display("  stage2 lat=%0d", lat2);
        end
    endtask

    reg [`DESC_W-1:0] r;
    reg [15:0] cs0;
    reg [15:0] cs_exp;
    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        lpm_write(32'h0A000000, 6'd8,  8'd9, 4'd0, 1'b1);
        lpm_write(32'h0A000000, 6'd24, 8'd7, 4'd1, 1'b1);

        cs0    = full_csum(32'h0A000001, 32'h0A00005A, 8'd64, 8'd6, 16'h1234, 16'd40);
        cs_exp = full_csum(32'h0A000001, 32'h0A00005A, 8'd63, 8'd6, 16'h1234, 16'd40);
        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b0, 1'b0), r);
        check(r[`DESC_EGRESS +: 8] === 8'd7 && out_l4_valid === 1'b1 && out_ip_dst === 32'h0A00005A && out_dport === 16'd443,
              "L1 longest-prefix /24 egress=7 and metadata out");
        check(r[`DESC_DMAC +: 48] === 48'h66778899AABB && r[`DESC_SMAC +: 48] === 48'h001122334455,
              "L1 MAC swap");
        check(r[`DESC_TTL +: 8] === 8'd63 && r[`DESC_CSUM +: 16] === cs_exp && r[`DESC_DROP] === 1'b0 && r[`DESC_VLAN] === 1'b0,
              "L1 TTL-1 and RFC1624 match full RFC791 recompute");

        run_case(mkphv(32'hC0A80101, 8'd64, cs0, 1'b0, 1'b0), r);
        check(r[`DESC_DROP] === 1'b1 && r[`DESC_EGRESS +: 8] === 8'd0, "L2 LPM miss drops");

        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b1, 1'b0), r);
        check(r[`DESC_DROP] === 1'b1 && r[`DESC_EGRESS +: 8] === 8'd0 && r[`DESC_SMAC +: 48] === 48'h66778899AABB,
              "L3 drop-lock preserves drop and MACs");

        run_case(mkphv(32'h0A00005A, 8'd0, cs0, 1'b0, 1'b0), r);
        check(r[`DESC_DROP] === 1'b1 && r[`DESC_TTL +: 8] === 8'd0, "L4 standalone TTL=0 guard prevents underflow");

        run_case(mkphv(32'h0A00005A, 8'd64, 16'hFEFF, 1'b0, 1'b0), r);
        check(r[`DESC_CSUM +: 16] === rfc1624_ref(16'hFEFF, 16'h4006, 16'h3F06),
              "T8 csum=FEFF end-around carry");
        run_case(mkphv(32'h0A00005A, 8'd64, 16'hFFFF, 1'b0, 1'b0), r);
        check(r[`DESC_CSUM +: 16] === rfc1624_ref(16'hFFFF, 16'h4006, 16'h3F06),
              "T8 csum=FFFF edge");
        run_case(mkphv(32'h0A00005A, 8'd64, 16'h0000, 1'b0, 1'b0), r);
        check(r[`DESC_CSUM +: 16] === rfc1624_ref(16'h0000, 16'h4006, 16'h3F06),
              "T8 csum=0000 edge");

        lpm_write(32'h0A000000, 6'd24, 8'd7, 4'd1, 1'b0);
        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b0, 1'b0), r);
        check(r[`DESC_EGRESS +: 8] === 8'd9, "L5 deleting /24 falls back to /8");

        run_case(mkphv(32'h0A00005A, 8'd64, cs0, 1'b0, 1'b1), r);
        check(r[`DESC_VLAN] === 1'b1 && r[`DESC_EGRESS +: 8] === 8'd9 && r[`DESC_DROP] === 1'b0,
              "L6 PHV_VLAN propagates to DESC_VLAN across 3-stage LPM");

        if (errors == 0)
            $display("tb_stage2_lpm_csum: ALL PASS");
        else begin
            $display("tb_stage2_lpm_csum: %0d FAILURES", errors);
            $fatal(1, "tb_stage2 FAILED");
        end
        $finish;
    end
endmodule
