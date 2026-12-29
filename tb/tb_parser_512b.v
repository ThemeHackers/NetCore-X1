`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_parser_512b;
    reg clk = 0;
    reg rst_n = 0;
    always #2 clk = ~clk;

    reg                   s_tvalid = 0;
    reg                   s_tlast = 0;
    reg                   s_first = 1;
    reg [511:0]           s_tdata = 0;
    reg [63:0]            s_tkeep = 0;
    wire                  phv_valid;
    wire [`PHV_W-1:0]     phv;

    function [6:0] pop64;
        input [63:0] v;
        integer k;
        begin
            pop64 = 7'd0;
            for (k = 0; k < 64; k = k + 1)
                pop64 = pop64 + {6'd0, v[k]};
        end
    endfunction

    wire [6:0] tb_keep_cnt = pop64(s_tkeep);

    netcore_parser_512b dut (
        .clk(clk),
        .rst_n(rst_n),
        .s_tvalid(s_tvalid),
        .s_hdr_data({s_tdata[511:208], s_tdata[191:176]}),
        .s_tkeep(s_tkeep),
        .s_keep_cnt(tb_keep_cnt),
        .s_tlast(s_tlast),
        .s_pkt_ptr(4'hA),
        .s_beat_is_first(s_first),
        .phv_valid(phv_valid),
        .phv(phv)
    );

    integer errors = 0;
    reg [511:0] cap_data;
    reg [63:0]  cap_keep;

    function [15:0] ip_csum;
        input [31:0] src;
        input [31:0] dst;
        input [7:0]  ttl;
        input [7:0]  proto;
        input [15:0] id;
        input [15:0] totlen;
        input [15:0] flags_frag;
        input [7:0]  ver_ihl;
        reg [31:0] s;
        begin
            s = ({ver_ihl, 8'h00}) + totlen + id + flags_frag +
                ((ttl << 8) | proto) + (src >> 16) + (src & 32'hFFFF) +
                (dst >> 16) + (dst & 32'hFFFF);
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            ip_csum = ~s[15:0];
        end
    endfunction

    task build_frame;
        input [47:0] dmac;
        input [47:0] smac;
        input [15:0] etype;
        input [7:0]  ver_ihl;
        input [15:0] totlen;
        input [15:0] flags_frag;
        input [31:0] ipsrc;
        input [31:0] ipdst;
        input [7:0]  ttl;
        input [7:0]  proto;
        input [15:0] sport;
        input [15:0] dport;
        input integer len_bytes;
        reg [15:0] cs;
        integer i;
        begin
            cap_data = {512{1'b0}};
            cs = ip_csum(ipsrc, ipdst, ttl, proto, 16'h1234, totlen, flags_frag, ver_ihl);
            cap_data[511 -: 48] = dmac;
            cap_data[463 -: 48] = smac;
            cap_data[415 -: 16] = etype;
            cap_data[399 -: 8]  = ver_ihl;
            cap_data[383 -: 16] = totlen;
            cap_data[367 -: 16] = 16'h1234;
            cap_data[351 -: 16] = flags_frag;
            cap_data[335 -: 8]  = ttl;
            cap_data[327 -: 8]  = proto;
            cap_data[319 -: 16] = cs;
            cap_data[303 -: 32] = ipsrc;
            cap_data[271 -: 32] = ipdst;
            cap_data[239 -: 16] = sport;
            cap_data[223 -: 16] = dport;
            for (i = 38; i < 64; i = i + 1)
                cap_data[511-8*i -: 8] = i[7:0];
            cap_keep = 64'd0;
            for (i = 0; i < len_bytes && i < 64; i = i + 1)
                cap_keep[63-i] = 1'b1;
        end
    endtask

    task build_vlan_frame;
        input [47:0] dmac;
        input [47:0] smac;
        input [15:0] outer_etype;
        input [15:0] tci;
        input [15:0] inner_etype;
        input [7:0]  ver_ihl;
        input [15:0] totlen;
        input [15:0] flags_frag;
        input [31:0] ipsrc;
        input [31:0] ipdst;
        input [7:0]  ttl;
        input [7:0]  proto;
        input [15:0] sport;
        input [15:0] dport;
        input integer len_bytes;
        reg [15:0] cs;
        integer i;
        begin
            cap_data = {512{1'b0}};
            cs = ip_csum(ipsrc, ipdst, ttl, proto, 16'h1234, totlen, flags_frag, ver_ihl);
            cap_data[511 -: 48] = dmac;
            cap_data[463 -: 48] = smac;
            cap_data[415 -: 16] = outer_etype;
            cap_data[399 -: 16] = tci;
            cap_data[383 -: 16] = inner_etype;
            cap_data[367 -: 8]  = ver_ihl;
            cap_data[351 -: 16] = totlen;
            cap_data[335 -: 16] = 16'h1234;
            cap_data[319 -: 16] = flags_frag;
            cap_data[303 -: 8]  = ttl;
            cap_data[295 -: 8]  = proto;
            cap_data[287 -: 16] = cs;
            cap_data[271 -: 32] = ipsrc;
            cap_data[239 -: 32] = ipdst;
            cap_data[207 -: 16] = sport;
            cap_data[191 -: 16] = dport;
            for (i = 42; i < 64; i = i + 1)
                cap_data[511-8*i -: 8] = i[7:0];
            cap_keep = 64'd0;
            for (i = 0; i < len_bytes && i < 64; i = i + 1)
                cap_keep[63-i] = 1'b1;
        end
    endtask

    task send1;
        input last_i;
        begin
            @(negedge clk);
            s_tvalid = 1'b1;
            s_tdata  = cap_data;
            s_tkeep  = cap_keep;
            s_tlast  = last_i;
            s_first  = 1'b1;
            @(posedge clk);
            @(negedge clk);
            s_tvalid = 1'b0;
            s_tlast  = 1'b0;
            @(posedge clk);
            #1;
        end
    endtask

    task check;
        input cond;
        input [8*48-1:0] name;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FAIL: %0s", name);
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1(1'b1);
        check(phv_valid === 1'b1, "P1 phv_valid pulse");
        check(phv[`PHV_ISIPV4] === 1'b1, "P1 is_ipv4");
        check(phv[`PHV_IPDST +: 32] === 32'h0A000002, "P1 ip_dst");
        check(phv[`PHV_TTL +: 8] === 8'd64, "P1 ttl");
        check(phv[`PHV_DPORT +: 16] === 16'd80, "P1 dport");
        check(phv[`PHV_CSUM +: 16] === ip_csum(32'h0A000001, 32'h0A000002, 8'd64, 8'd6, 16'h1234, 16'd40, 16'h4000, 8'h45),
              "P1 hdrChecksum extracted and verified");
        check(phv[`PHV_DROP] === 1'b0, "P1 not dropped");
        check(phv[`PHV_PTR +: `BUF_PTR_W] === 4'hA, "P1 pkt_ptr passthrough");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 20);
        send1(1'b1);
        check(phv_valid === 1'b1 && phv[`PHV_DROP] === 1'b1, "P2 truncated<34 drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd22, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 36);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1, "P3 truncated<38 TCP drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000009, 8'd32, `PROTO_UDP,
                    16'd53, 16'd9999, 42);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b0 && phv[`PHV_IPDST +: 32] === 32'h0A000009,
              "P2 recovery after truncate");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_ARP,
                    8'h45, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 42);
        send1(1'b1);
        check(phv[`PHV_ISIPV4] === 1'b0 && phv[`PHV_DROP] === 1'b1, "P4 ARP drop");
        check(phv[`PHV_IPDST +: 32] === 32'd0 && phv[`PHV_DPORT +: 16] === 16'd0 && phv[`PHV_TTL +: 8] === 8'd0,
              "P4 ARP metadata cleared");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_ICMP,
                    16'd1234, 16'd80, 42);
        send1(1'b1);
        check(phv[`PHV_ISIPV4] === 1'b1 && phv[`PHV_DROP] === 1'b0 && phv[`PHV_L4VALID] === 1'b0,
              "P5 ICMP ipv4 pass l4_valid=0");
        check(phv[`PHV_DPORT +: 16] === 16'd0, "P5 ICMP dport cleared");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_UDP,
                    16'd1111, 16'd2222, 42);
        @(negedge clk);
        s_tvalid = 1'b1;
        s_tdata  = cap_data;
        s_tkeep  = cap_keep;
        s_tlast  = 1'b1;
        s_first  = 1'b1;
        @(posedge clk);
        @(negedge clk);
        #1;
        check(phv_valid === 1'b0, "P6 latency is 2 cycles");
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000003, 8'd64, `PROTO_ICMP,
                    16'd7777, 16'd8888, 42);
        s_tdata = cap_data;
        s_tkeep = cap_keep;
        @(posedge clk);
        #1;
        check(phv_valid === 1'b1 && phv[`PHV_IPDST +: 32] === 32'h0A000002, "P6 first UDP dst correct");
        @(negedge clk);
        s_tvalid = 1'b0;
        s_tlast  = 1'b0;
        @(posedge clk);
        #1;
        check(phv_valid === 1'b1 && phv[`PHV_IPDST +: 32] === 32'h0A000003 && phv[`PHV_DPORT +: 16] === 16'd0 && phv[`PHV_L4VALID] === 1'b0,
              "P7 B2B ICMP no cross-frame leak");

        build_vlan_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_VLAN,
                         16'h2064, `ETHERTYPE_IPV4, 8'h45, 16'd40, 16'h4000,
                         32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                         16'd1234, 16'd80, 58);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b0 && phv[`PHV_ISIPV4] === 1'b1 && phv[`PHV_VLAN] === 1'b1,
              "P8 single-tag 802.1Q VLAN IPv4 pass");
        check(phv[`PHV_IPDST +: 32] === 32'h0A000002 && phv[`PHV_TTL +: 8] === 8'd64 && phv[`PHV_DPORT +: 16] === 16'd80,
              "P8 VLAN +4B ip_dst ttl dport extracted");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h46, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1 && phv[`PHV_ISIPV4] === 1'b0, "P9 IPv4 IHL=6 options safe drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd40, 16'h00B9,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b0 && phv[`PHV_L4VALID] === 1'b0 && phv[`PHV_DPORT +: 16] === 16'd0,
              "P10 non-initial fragment clears L4 port");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        cap_keep[0] = 1'b1;
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1, "P11 non-contiguous tkeep drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd16, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1, "P12 totalLen<20 drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd100, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        send1(1'b0);
        check(phv[`PHV_DROP] === 1'b1, "P13 short non-last beat0 drop");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    8'h45, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                    16'd1234, 16'd80, 54);
        cap_data[319 -: 16] = cap_data[319 -: 16] ^ 16'h0001;
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1 && phv[`PHV_ISIPV4] === 1'b0, "P14 bad IPv4 header checksum drop");

        build_vlan_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_VLAN,
                         16'h2064, `ETHERTYPE_VLAN, 8'h45, 16'd40, 16'h4000,
                         32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                         16'd1234, 16'd80, 62);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1 && phv[`PHV_VLAN] === 1'b0, "P15 nested QinQ 0x8100->0x8100 safe drop");

        build_vlan_frame(48'h001122334455, 48'h66778899AABB, 16'h88A8,
                         16'h2064, `ETHERTYPE_IPV4, 8'h45, 16'd40, 16'h4000,
                         32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                         16'd1234, 16'd80, 58);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1 && phv[`PHV_VLAN] === 1'b0, "P15b QinQ 0x88A8 S-tag safe drop");

        build_vlan_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_VLAN,
                         16'h2064, `ETHERTYPE_IPV4, 8'h45, 16'd22, 16'h4000,
                         32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP,
                         16'd1234, 16'd80, 40);
        send1(1'b1);
        check(phv[`PHV_DROP] === 1'b1 && phv[`PHV_VLAN] === 1'b0, "P16 VLAN truncated<42 TCP drop");

        if (errors == 0)
            $display("tb_parser_512b: ALL PASS");
        else begin
            $display("tb_parser_512b: %0d FAILURES", errors);
            $fatal(1, "tb_parser_512b FAILED");
        end
        $finish;
    end
endmodule
