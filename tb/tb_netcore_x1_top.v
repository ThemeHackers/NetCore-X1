// tb_netcore_x1_top.v - Dual-pipe integration test: T1-T13 end-to-end,
// multi-beat packets, CDC shadow swap, pipe isolation.
`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_netcore_x1_top;
    reg clk = 0, rst_n = 0;
    reg cfg_clk = 0, cfg_rst_n = 0;
    always #5 clk = ~clk;          // data plane (1.0 GHz target, scaled)
    always #10 cfg_clk = ~cfg_clk; // control plane (500 MHz target, scaled)

    // pipe0 / pipe1 AXIS
    reg        s0_valid = 0, s0_last = 0;
    reg [511:0] s0_data = 0; reg [63:0] s0_keep = 0;
    wire       s0_ready, m0_valid, m0_last;
    wire [511:0] m0_data; wire [63:0] m0_keep;
    reg        s1_valid = 0, s1_last = 0;
    reg [511:0] s1_data = 0; reg [63:0] s1_keep = 0;
    wire       s1_ready, m1_valid, m1_last;
    wire [511:0] m1_data; wire [63:0] m1_keep;

    reg        cdc_wr_en = 0;
    reg [`CMD_W-1:0] cdc_wr_data = 0;
    wire       cdc_wr_full;
    wire dbg0_drop, dbg0_done, dbg1_drop, dbg1_done;
    wire [1:0] dbg0_off, dbg1_off;
    wire [7:0] dbg0_egr, dbg1_egr;
    wire sh0, sh1;

    netcore_x1_top dut (
        .clk(clk), .rst_n(rst_n), .cfg_clk(cfg_clk), .cfg_rst_n(cfg_rst_n),
        .cdc_wr_en(cdc_wr_en), .cdc_wr_data(cdc_wr_data), .cdc_wr_full(cdc_wr_full),
        .s0_tvalid(s0_valid), .s0_tready(s0_ready), .s0_tdata(s0_data),
        .s0_tkeep(s0_keep), .s0_tlast(s0_last),
        .m0_tvalid(m0_valid), .m0_tready(1'b1), .m0_tdata(m0_data),
        .m0_tkeep(m0_keep), .m0_tlast(m0_last),
        .dbg0_drop_pulse(dbg0_drop), .dbg0_done_pulse(dbg0_done),
        .dbg0_offload(dbg0_off), .dbg0_egress(dbg0_egr), .dbg0_active_shadow(sh0),
        .s1_tvalid(s1_valid), .s1_tready(s1_ready), .s1_tdata(s1_data),
        .s1_tkeep(s1_keep), .s1_tlast(s1_last),
        .m1_tvalid(m1_valid), .m1_tready(1'b1), .m1_tdata(m1_data),
        .m1_tkeep(m1_keep), .m1_tlast(m1_last),
        .dbg1_drop_pulse(dbg1_drop), .dbg1_done_pulse(dbg1_done),
        .dbg1_offload(dbg1_off), .dbg1_egress(dbg1_egr), .dbg1_active_shadow(sh1));

    integer errors = 0;
    // captured outputs
    reg [511:0] cap0 [0:15]; reg cap0_last [0:15]; integer n0 = 0;
    reg [511:0] cap1 [0:15]; reg cap1_last [0:15]; integer n1 = 0;
    integer drop0_cnt = 0, drop1_cnt = 0;
    integer cyc = 0;
    integer in_cyc0 = -1, in_cyc1 = -1;
    integer lat0_obs = -1, lat1_obs = -1;

    always @(posedge clk) begin
        cyc = cyc + 1;
        if (m0_valid) begin
            cap0[n0] = m0_data; cap0_last[n0] = m0_last; n0 = n0 + 1;
            if (in_cyc0 >= 0 && lat0_obs < 0) lat0_obs = cyc - in_cyc0;
        end
        if (m1_valid) begin
            cap1[n1] = m1_data; cap1_last[n1] = m1_last; n1 = n1 + 1;
            if (in_cyc1 >= 0 && lat1_obs < 0) lat1_obs = cyc - in_cyc1;
        end
        if (dbg0_drop) drop0_cnt = drop0_cnt + 1;
        if (dbg1_drop) drop1_cnt = drop1_cnt + 1;
    end

    task check;
        input cond; input [8*56-1:0] name;
        begin
            if (!cond) begin errors = errors + 1; $display("FAIL: %0s", name); end
            else $display("PASS: %0s", name);
        end
    endtask

    // ---- helpers (frame build) ----
    function [15:0] ip_csum_f;
        input [31:0] src; input [31:0] dst;
        input [7:0] ttl; input [7:0] proto; input [15:0] id; input [15:0] totlen;
        reg [31:0] s;
        begin
            s = 32'h4500 + totlen + id + 16'h4000 + ((ttl << 8) | proto) +
                (src >> 16) + (src & 32'hFFFF) + (dst >> 16) + (dst & 32'hFFFF);
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            ip_csum_f = ~s[15:0];
        end
    endfunction

    reg [511:0] fr; reg [63:0] fr_keep;
    task build_frame;
        input [47:0] dmac; input [47:0] smac; input [15:0] etype;
        input [31:0] ipsrc; input [31:0] ipdst;
        input [7:0] ttl; input [7:0] proto; input [15:0] sport; input [15:0] dport;
        input integer len_bytes;
        reg [15:0] cs; integer i;
        begin
            fr = {512{1'b0}};
            cs = ip_csum_f(ipsrc, ipdst, ttl, proto, 16'h1234, 16'd40);
            fr[511 -: 48] = dmac; fr[463 -: 48] = smac; fr[415 -: 16] = etype;
            fr[399 -: 8] = 8'h45; fr[383 -: 16] = 16'd40;
            fr[367 -: 16] = 16'h1234; fr[351 -: 16] = 16'h4000;
            fr[335 -: 8] = ttl; fr[327 -: 8] = proto; fr[319 -: 16] = cs;
            fr[303 -: 32] = ipsrc; fr[271 -: 32] = ipdst;
            fr[239 -: 16] = sport; fr[223 -: 16] = dport;
            for (i = 38; i < 64; i = i + 1) fr[511-8*i -: 8] = i[7:0];
            fr_keep = 64'd0;
            for (i = 0; i < len_bytes && i < 64; i = i + 1) fr_keep[63-i] = 1'b1;
        end
    endtask

    task send0_1beat;
        begin
            @(negedge clk);
            s0_data = fr; s0_keep = fr_keep; s0_valid = 1; s0_last = 1;
            in_cyc0 = cyc; lat0_obs = -1;
            @(posedge clk); @(negedge clk); s0_valid = 0; s0_last = 0;
        end
    endtask
    task send1_1beat;
        begin
            @(negedge clk);
            s1_data = fr; s1_keep = fr_keep; s1_valid = 1; s1_last = 1;
            in_cyc1 = cyc; lat1_obs = -1;
            @(posedge clk); @(negedge clk); s1_valid = 0; s1_last = 0;
        end
    endtask

    // wait until capture count reaches target (pipe0) or timeout
    task wait_n0; input integer target; integer g;
        begin
            for (g = 0; g < 300 && n0 < target; g = g + 1) @(posedge clk);
        end
    endtask
    task wait_n1; input integer target; integer g;
        begin
            for (g = 0; g < 300 && n1 < target; g = g + 1) @(posedge clk);
        end
    endtask
    task wait_drop0; input integer target; integer g;
        begin
            for (g = 0; g < 300 && drop0_cnt < target; g = g + 1) @(posedge clk);
        end
    endtask

    // ---- CDC config helpers ----
    task cdc_cmd;
        input [`CMD_W-1:0] v;
        begin
            @(negedge cfg_clk);
            while (cdc_wr_full) @(negedge cfg_clk);
            cdc_wr_data = v; cdc_wr_en = 1;
            @(posedge cfg_clk); @(negedge cfg_clk); cdc_wr_en = 0;
        end
    endtask
    task cfg_tcam;
        input shadow; input [2:0] bank; input [8:0] entry;
        input [31:0] ip; input [15:0] port; input [7:0] proto;
        input [1:0] op; input [1:0] off;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[159:158] = `CMD_KIND_TCAM;
            v[157] = shadow; v[156:154] = bank; v[153:145] = entry;
            v[144:143] = op; v[142:141] = off;
            v[140:85] = {ip, port, proto}; v[84:29] = {56{1'b1}};
            cdc_cmd(v);
        end
    endtask
    task cfg_lpm;
        input [31:0] pref; input [5:0] plen; input [7:0] egr; input [7:0] idx;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[159:158] = `CMD_KIND_LPM;
            v[125:94] = pref; v[93:88] = plen; v[87:80] = egr; v[79:74] = idx[5:0];
            cdc_cmd(v);
        end
    endtask
    task cfg_crypto;
        input [31:0] ip; input [15:0] port; input [7:0] idx;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[159:158] = `CMD_KIND_CRYPTO;
            v[125:94] = ip; v[93:78] = port; v[77:72] = idx[5:0];
            cdc_cmd(v);
        end
    endtask
    task cfg_swap;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}}; v[159:158] = `CMD_KIND_SWAP;
            cdc_cmd(v);
        end
    endtask
    task drain_cfg;
        integer g;
        begin
            for (g = 0; g < 60; g = g + 1) @(posedge clk);
        end
    endtask

    // expected patched header fields from a captured beat
    // dstMac bytes0-5 = [511-:48], srcMac [463-:48], ttl [335-:8], csum [319-:16]
    integer base0, base1, based0;
    reg [15:0] exp_cs;
    initial begin
        repeat (4) @(posedge clk);
        rst_n = 1; cfg_rst_n = 1;
        repeat (4) @(posedge clk);

        // ---------------- program tables (shadow0) ----------------
        cfg_tcam(0, 3'd0, 9'd0, 32'h0A000001, 16'd80,   8'd6,  `OP_OFFLOAD, 2'b10); // anomaly
        cfg_tcam(0, 3'd0, 9'd2, 32'h0A000007, 16'd8080, 8'd6,  `OP_OFFLOAD, 2'b10); // full-inline part
        cfg_lpm(32'h0A000000, 6'd24, 8'd7, 8'd0);                                     // 10.0.0.0/24 -> 7
        cfg_crypto(32'h0A000001, 16'd443, 8'd0);                                      // crypto-only
        cfg_crypto(32'h0A000007, 16'd8080, 8'd1);                                     // full-inline part
        drain_cfg;

        // ---------------- T1: plain IPv4/TCP fast path ----------------
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        send0_1beat;
        wait_n0(base0 + 1);
        $display("T1 latency(in->out beat, cycles)=%0d offload=%b egress=%0d", lat0_obs, dbg0_off, dbg0_egr);
        check(n0 == base0 + 1 && cap0_last[base0] === 1'b1, "T1 output beat + tlast");
        check(cap0[base0][511 -: 48] === 48'h66778899AABB, "T1 dst MAC swapped in");
        check(cap0[base0][463 -: 48] === 48'h001122334455, "T1 src MAC swapped in");
        check(cap0[base0][335 -: 8] === 8'd63, "T1 TTL 64->63");
        exp_cs = ip_csum_f(32'h0A000001, 32'h0A000005, 8'd63, 8'd6, 16'h1234, 16'd40);
        check(cap0[base0][319 -: 16] === exp_cs, "T1 checksum == full recompute");
        check(dbg0_off === 2'b00, "T1 offload_flags=00 (fast L3)");
        check(dbg0_egr === 8'd7, "T1 egress=7 from LPM /24");

        // ---------------- T2: ACL anomaly -> flags 10 ----------------
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send0_1beat; wait_n0(base0 + 1);
        $display("T2 offload=%b", dbg0_off);
        check(dbg0_off === 2'b10, "T2 anomaly offload_flags=10");

        // crypto-only: flags 01
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd443, 54);
        send0_1beat; wait_n0(base0 + 1);
        check(dbg0_off === 2'b01, "T2b crypto-only offload_flags=01");

        // ---------------- T11: full inline simultaneous ----------------
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000007, 8'd64, `PROTO_TCP, 16'd2222, 16'd8080, 54);
        send0_1beat; wait_n0(base0 + 1);
        $display("T11 offload=%b", dbg0_off);
        check(dbg0_off === 2'b11, "T11 full-inline offload_flags=11 (no overwrite)");

        // ---------------- T4: TTL=1 early drop (dst also matches anomaly) ----------------
        base0 = n0; based0 = drop0_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000001, 8'd1, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send0_1beat; wait_drop0(based0 + 1);
        repeat (20) @(posedge clk);
        check(drop0_cnt == based0 + 1, "T4 drop pulse (TTL=1)");
        check(n0 == base0, "T4 no output beat leaks from deparser");
        check(dbg0_off !== 2'b10, "T4 anomaly bit not latched as pass (drop wins)");

        // ---------------- T10: LPM miss drop-lock ----------------
        base0 = n0; based0 = drop0_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'hC0A80101, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send0_1beat; wait_drop0(based0 + 1);
        repeat (10) @(posedge clk);
        check(n0 == base0, "T10 LPM-miss packet dropped, no egress output");
        check(dbg0_egr === 8'd0, "T10 egress remains 0 on drop");

        // ---------------- T5: ARP non-IPv4 ----------------
        base0 = n0; based0 = drop0_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_ARP,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP, 16'd1, 16'd2, 42);
        send0_1beat; wait_drop0(based0 + 1);
        repeat (10) @(posedge clk);
        check(n0 == base0, "T5 ARP dropped");

        // ---------------- T9: truncated frame, then recovery ----------------
        base0 = n0; based0 = drop0_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1, 16'd2, 20);
        send0_1beat; wait_drop0(based0 + 1);
        repeat (10) @(posedge clk);
        check(n0 == base0, "T9 truncated<34 dropped safely");
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        send0_1beat; wait_n0(base0 + 1);
        check(n0 == base0 + 1, "T9 recovery: next packet forwards (FSM not hung)");

        // ---------------- T6/T7: back-to-back UDP -> ICMP ----------------
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_UDP, 16'd1111, 16'd9999, 42);
        @(negedge clk); s0_data = fr; s0_keep = fr_keep; s0_valid = 1; s0_last = 1;
        @(posedge clk);
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000006, 8'd64, `PROTO_ICMP, 16'd7777, 16'd8888, 42);
        @(negedge clk); s0_data = fr; s0_keep = fr_keep; // immediate next beat, no idle
        @(posedge clk); @(negedge clk); s0_valid = 0; s0_last = 0;
        wait_n0(base0 + 2);
        check(n0 == base0 + 2, "T6/T7 both B2B packets forwarded");
        check(cap0[base0+1][271 -: 32] === 32'h0A000006, "T7 second packet is ICMP dst (no cross-frame)");
        check(cap0[base0+1][335 -: 8] === 8'd63, "T7 ICMP TTL decremented by LPM stage");

        // ---------------- multi-beat (100B) packet ----------------
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 64);
        @(negedge clk); s0_data = fr; s0_keep = {64{1'b1}}; s0_valid = 1; s0_last = 0;
        @(posedge clk);
        // beat1: payload pattern 0xB0.. with 36 valid bytes
        begin : mb
            integer i;
            reg [511:0] b1;
            b1 = {512{1'b0}};
            for (i = 0; i < 36; i = i + 1) b1[511-8*i -: 8] = 8'hB0 + i[7:0];
            @(negedge clk); s0_data = b1; s0_keep = 64'd0;
            for (i = 0; i < 36; i = i + 1) s0_keep[63-i] = 1'b1;
            s0_last = 1;
            @(posedge clk); @(negedge clk); s0_valid = 0; s0_last = 0;
        end
        wait_n0(base0 + 2);
        check(n0 == base0 + 2, "MB 100B packet -> 2 output beats");
        check(cap0_last[base0] === 1'b0 && cap0_last[base0+1] === 1'b1, "MB tlast only on beat1");
        check(cap0[base0+1][511 -: 8] === 8'hB0 && cap0[base0+1][511-8*35 -: 8] === 8'hB0+8'd35,
              "MB beat1 payload preserved");

        // ---------------- T13: dual-pipe isolation (simultaneous) ----------------
        base0 = n0; base1 = n1;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        @(negedge clk); s0_data = fr; s0_keep = fr_keep; s0_valid = 1; s0_last = 1;
        // pipe1 anomaly packet (different frame) same cycle window
        begin : dp
            reg [511:0] fr1save; reg [63:0] fk1;
            fr1save = fr; fk1 = fr_keep;
            build_frame(48'hAABBCCDDEEFF, 48'h112233445566, `ETHERTYPE_IPV4,
                        32'h0A000009, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd3333, 16'd80, 54);
            s1_data = fr; s1_keep = fr_keep; s1_valid = 1; s1_last = 1;
            fr = fr1save; fr_keep = fk1;
        end
        @(posedge clk); @(negedge clk); s0_valid = 0; s0_last = 0; s1_valid = 0; s1_last = 0;
        wait_n0(base0 + 1); wait_n1(base1 + 1);
        $display("T13 pipe0 off=%b egr=%0d | pipe1 off=%b egr=%0d lat0=%0d lat1=%0d",
                 dbg0_off, dbg0_egr, dbg1_off, dbg1_egr, lat0_obs, lat1_obs);
        check(cap0[base0][271 -: 32] === 32'h0A000005, "T13 pipe0 dst independent");
        check(cap1[base1][271 -: 32] === 32'h0A000001, "T13 pipe1 dst independent");
        check(dbg0_off === 2'b00, "T13 pipe0 flags=00 (isolation)");
        check(dbg1_off === 2'b10, "T13 pipe1 flags=10 anomaly (isolation)");

        // ---------------- T12: CDC shadow swap via 500MHz domain ----------------
        // program shadow1: anomaly key -> PASS; before swap old rules still apply
        cfg_tcam(1, 3'd0, 9'd0, 32'h0A000001, 16'd80, 8'd6, `OP_PASS, 2'b00);
        drain_cfg;
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send0_1beat; wait_n0(base0 + 1);
        check(dbg0_off === 2'b10, "T12 pre-swap (CDC-written shadow1 pending): old anomaly active");
        // atomic swap command through CDC while traffic continues
        cfg_swap;
        drain_cfg;
        check(sh0 === 1'b1, "T12 active_shadow=1 after swap (pipe0)");
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send0_1beat; wait_n0(base0 + 1);
        check(dbg0_off === 2'b00, "T12 post-swap: new PASS ruleset active atomically");
        // full-inline entries existed only in shadow0 -> now miss in TCAM (still forwarded via LPM)
        base0 = n0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4,
                    32'h0A000001, 32'h0A000007, 8'd64, `PROTO_TCP, 16'd2222, 16'd8080, 54);
        send0_1beat; wait_n0(base0 + 1);
        check(dbg0_off === 2'b01, "T12 post-swap: anomaly bit gone, crypto-only remains (no mixed ruleset)");

        $display("SUMMARY pipe0 beats=%0d drops=%0d | pipe1 beats=%0d drops=%0d",
                 n0, drop0_cnt, n1, drop1_cnt);
        if (errors == 0) $display("tb_netcore_x1_top: ALL PASS");
        else $display("tb_netcore_x1_top: %0d FAILURES", errors);
        if (errors != 0) $fatal(1, "tb_netcore_x1_top FAILED");
        $finish;
    end
endmodule
