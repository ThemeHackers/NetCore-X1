// tb_parser_512b.v - Parser unit test: normal, truncated, non-IPv4, ICMP, back-to-back.
`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_parser_512b;
    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    reg         s_tvalid = 0, s_tlast = 0, s_first = 1;
    reg [511:0] s_tdata = 0;
    reg [63:0]  s_tkeep = 0;
    wire        s_tready, phv_valid;
    wire [`PHV_W-1:0] phv;

    netcore_parser_512b dut (
        .clk(clk), .rst_n(rst_n), .s_tvalid(s_tvalid), .s_tready(s_tready),
        .s_tdata(s_tdata), .s_tkeep(s_tkeep), .s_tlast(s_tlast),
        .s_pkt_ptr(8'hA5), .s_beat_is_first(s_first),
        .phv_valid(phv_valid), .phv(phv));

    integer errors = 0;
    reg [511:0] cap_data; reg [63:0] cap_keep;
    reg cap_valid;

    // IPv4 header checksum (RFC 791) over a 20-byte header given fields.
    function [15:0] ip_csum;
        input [31:0] src; input [31:0] dst;
        input [7:0] ttl; input [7:0] proto; input [15:0] id; input [15:0] totlen;
        reg [31:0] s;
        begin
            s = 32'h4500 + totlen + id + 16'h4000 +
                ((ttl << 8) | proto) + (src >> 16) + (src & 32'hFFFF) +
                (dst >> 16) + (dst & 32'hFFFF);
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            ip_csum = ~s[15:0];
        end
    endfunction

    // Build beat0. len_bytes = bytes on wire (<=64). ethertype/proto select.
    task build_frame;
        input [47:0] dmac; input [47:0] smac; input [15:0] etype;
        input [31:0] ipsrc; input [31:0] ipdst;
        input [7:0] ttl; input [7:0] proto; input [15:0] sport; input [15:0] dport;
        input integer len_bytes;
        reg [15:0] cs; integer i;
        begin
            cap_data = {512{1'b0}};
            cs = ip_csum(ipsrc, ipdst, ttl, proto, 16'h1234, 16'd40);
            cap_data[511 -: 48] = dmac;
            cap_data[463 -: 48] = smac;
            cap_data[415 -: 16] = etype;
            cap_data[399 -: 8]  = 8'h45;
            cap_data[383 -: 16] = 16'd40;        // totlen bytes 16-17
            cap_data[367 -: 16] = 16'h1234;       // id bytes 18-19
            cap_data[351 -: 16] = 16'h4000;       // flags bytes 20-21
            cap_data[335 -: 8]  = ttl;
            cap_data[327 -: 8]  = proto;
            cap_data[319 -: 16] = cs;
            cap_data[303 -: 32] = ipsrc;
            cap_data[271 -: 32] = ipdst;
            cap_data[239 -: 16] = sport;
            cap_data[223 -: 16] = dport;
            for (i = 38; i < 64; i = i + 1) cap_data[511-8*i -: 8] = i[7:0];
            cap_keep = 64'd0;
            for (i = 0; i < len_bytes; i = i + 1) cap_keep[63-i] = 1'b1;
        end
    endtask

    task send1; // drive one single-beat frame, capture phv next cycle
        begin
            @(negedge clk);
            s_tvalid = 1; s_tdata = cap_data; s_tkeep = cap_keep; s_tlast = 1; s_first = 1;
            @(posedge clk); #1;
            @(negedge clk); s_tvalid = 0; s_tlast = 0;
        end
    endtask

    task check;
        input cond; input [8*40-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    reg [511:0] saved;
    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1; @(negedge clk);

        // P1: normal IPv4/TCP
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1;
        check(phv_valid === 1'b1, "P1 phv_valid pulse");
        check(phv[`PHV_ISIPV4] === 1'b1, "P1 is_ipv4");
        check(phv[`PHV_IPDST +: 32] === 32'h0A000002, "P1 ip_dst");
        check(phv[`PHV_IPSRC +: 32] === 32'h0A000001, "P1 ip_src");
        check(phv[`PHV_TTL +: 8] === 8'd64, "P1 ttl");
        check(phv[`PHV_SPORT +: 16] === 16'd1234, "P1 sport");
        check(phv[`PHV_DPORT +: 16] === 16'd80, "P1 dport");
        check(phv[`PHV_CSUM +: 16] ===
              ip_csum(32'h0A000001, 32'h0A000002, 8'd64, 8'd6, 16'h1234, 16'd40),
              "P1 hdrChecksum extracted");
        check(phv[`PHV_DROP] === 1'b0, "P1 not dropped");
        check(phv[`PHV_PTR +: 8] === 8'hA5, "P1 pkt_ptr passthrough");

        // P2: truncated <34B -> safe drop, no hang (next packet must parse)
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 20);
        send1;
        check(phv_valid === 1'b1, "P2 valid (drop reported, no hang)");
        check(phv[`PHV_DROP] === 1'b1, "P2 truncated<34 drop");
        saved = cap_data;

        // P3: truncated TCP 36B (<38) -> drop
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 36);
        send1;
        check(phv[`PHV_DROP] === 1'b1, "P3 truncated<38 TCP drop");

        // recovery: normal packet again parses (proves FSM did not hang)
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000009, 8'd32, `PROTO_UDP,
                    16'd53, 16'd9999, 42);
        send1;
        check(phv[`PHV_DROP] === 1'b0 && phv[`PHV_IPDST +: 32] === 32'h0A000009,
              "P2 recovery after truncate");

        // P4: Non-IPv4 ARP -> cleared IP/L4 (no stale from previous UDP)
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_ARP,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 42);
        send1;
        check(phv[`PHV_ISIPV4] === 1'b0, "P4 ARP not ipv4");
        check(phv[`PHV_DROP] === 1'b1, "P4 ARP drop");
        check(phv[`PHV_IPDST +: 32] === 32'd0, "P4 ip_dst cleared (no stale)");
        check(phv[`PHV_DPORT +: 16] === 16'd0, "P4 dport cleared (no stale)");
        check(phv[`PHV_TTL +: 8] === 8'd0, "P4 ttl cleared");

        // P5: ICMP -> IP parsed, L4 cleared
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_ICMP,
                    16'd1234, 16'd80, 42);
        send1;
        check(phv[`PHV_ISIPV4] === 1'b1 && phv[`PHV_DROP] === 1'b0, "P5 ICMP ipv4 pass");
        check(phv[`PHV_L4VALID] === 1'b0, "P5 ICMP l4_valid=0");
        check(phv[`PHV_SPORT +: 16] === 16'd0 && phv[`PHV_DPORT +: 16] === 16'd0,
              "P5 ICMP ports cleared");

        // P6/P7: back-to-back UDP -> ICMP with NO idle gap
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_UDP,
                    16'd1111, 16'd2222, 42);
        @(negedge clk); s_tvalid=1; s_tdata=cap_data; s_tkeep=cap_keep; s_tlast=1; s_first=1;
        @(posedge clk);
        @(negedge clk); #1;
        check(phv_valid === 1'b1 && phv[`PHV_IPDST +: 32] === 32'h0A000002,
              "P6 first UDP dst correct");
        // next cycle immediately: ICMP frame (no idle)
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000003, 8'd64, `PROTO_ICMP,
                    16'd7777, 16'd8888, 42);
        s_tdata=cap_data; s_tkeep=cap_keep;
        @(posedge clk); #1;
        @(negedge clk); s_tvalid=0; s_tlast=0;
        check(phv_valid === 1'b1, "P7 second (ICMP) parsed back-to-back");
        check(phv[`PHV_IPDST +: 32] === 32'h0A000003, "P7 ICMP dst correct");
        check(phv[`PHV_DPORT +: 16] === 16'd0, "P7 ICMP dport cleared (no x-frame leak)");
        check(phv[`PHV_L4VALID] === 1'b0, "P7 ICMP l4_valid=0");

        if (errors == 0) $display("tb_parser_512b: ALL PASS");
        else $display("tb_parser_512b: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_parser_512b FAILED");
        $finish;
    end
endmodule
