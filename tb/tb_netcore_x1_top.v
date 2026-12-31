`include "netcore_pkg.vh"
`timescale 1ns/1ps
module tb_netcore_x1_top;
    reg clk = 0;
    reg rst_n = 0;
    reg cfg_clk = 0;
    reg cfg_rst_n = 0;
    always #2 clk = ~clk;
    always #4 cfg_clk = ~cfg_clk;

    reg                 s_valid = 0;
    reg                 s_last = 0;
    reg                 s_user = 0;
    reg [511:0]         s_data = 0;
    reg [63:0]          s_keep = 0;
    wire                s_ready;
    wire                m_valid;
    reg                 m_ready = 1;
    wire                m_last;
    wire [511:0]        m_data;
    wire [63:0]         m_keep;

    reg                 cdc_wr_en = 0;
    reg [`CMD_W-1:0]    cdc_wr_data = 0;
    wire                cdc_wr_full;
    reg  [2:0]          csr_addr = 0;
    reg                 csr_clr = 0;
    wire [31:0]         csr_rdata;
    wire                dbg_drop;
    wire                dbg_abort;
    wire                dbg_done;
    wire [1:0]          dbg_off;
    wire [7:0]          dbg_egr;
    wire                active_shadow;
    wire [`TCAM_IDX_W-1:0] dbg_tcam_idx;

    netcore_x1_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .cfg_clk(cfg_clk),
        .cfg_rst_n(cfg_rst_n),
        .cdc_wr_en(cdc_wr_en),
        .cdc_wr_data(cdc_wr_data),
        .cdc_wr_full(cdc_wr_full),
        .s_tvalid(s_valid),
        .s_tready(s_ready),
        .s_tdata(s_data),
        .s_tkeep(s_keep),
        .s_tlast(s_last),
        .s_tuser(s_user),
        .m_tvalid(m_valid),
        .m_tready(m_ready),
        .m_tdata(m_data),
        .m_tkeep(m_keep),
        .m_tlast(m_last),
        .csr_addr(csr_addr),
        .csr_clr(csr_clr),
        .csr_rdata(csr_rdata),
        .dbg_drop_pulse(dbg_drop),
        .dbg_abort_pulse(dbg_abort),
        .dbg_done_pulse(dbg_done),
        .dbg_offload(dbg_off),
        .dbg_egress(dbg_egr),
        .dbg_active_shadow(active_shadow),
        .dbg_tcam_idx(dbg_tcam_idx)
    );

    integer errors = 0;
    reg [511:0] cap [0:511];
    reg [63:0]  cap_keep [0:511];
    reg         cap_last [0:511];
    integer n_cap = 0;
    integer drop_cnt = 0;
    integer abort_cnt = 0;
    integer tx_pkt_cnt = 0;
    integer cyc = 0;
    integer in_cyc = -1;
    integer lat_obs = -1;
    integer in_beat_cnt = 0;
    integer s_stall_cnt = 0;

    integer last_tcam_idx = -1;

    always @(posedge clk) begin
        cyc = cyc + 1;
        if (dut.u_core.tcam_valid && dut.u_core.tcam_hit)
            last_tcam_idx = dbg_tcam_idx;
        if (m_valid && m_ready) begin
            cap[n_cap & 511]      = m_data;
            cap_keep[n_cap & 511] = m_keep;
            cap_last[n_cap & 511] = m_last;
            n_cap                 = n_cap + 1;
            if (in_cyc >= 0 && lat_obs < 0)
                lat_obs = cyc - in_cyc;
        end
        if (dbg_drop)
            drop_cnt = drop_cnt + 1;
        if (dbg_abort)
            abort_cnt = abort_cnt + 1;
        if (dbg_done && !dbg_drop)
            tx_pkt_cnt = tx_pkt_cnt + 1;
        if (s_valid && s_ready)
            in_beat_cnt = in_beat_cnt + 1;
        if (s_valid && !s_ready)
            s_stall_cnt = s_stall_cnt + 1;
    end

    task check;
        input cond;
        input [8*64-1:0] name;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("FAIL: %0s", name);
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    function [15:0] ip_csum_f;
        input [31:0] src;
        input [31:0] dst;
        input [7:0]  ttl;
        input [7:0]  proto;
        input [15:0] id;
        input [15:0] totlen;
        input [15:0] flags_frag;
        reg [31:0] s;
        begin
            s = 32'h4500 + totlen + id + flags_frag + ((ttl << 8) | proto) +
                (src >> 16) + (src & 32'hFFFF) + (dst >> 16) + (dst & 32'hFFFF);
            s = (s & 32'hFFFF) + (s >> 16);
            s = (s & 32'hFFFF) + (s >> 16);
            ip_csum_f = ~s[15:0];
        end
    endfunction

    reg [511:0] fr;
    reg [63:0]  fr_keep;

    task build_frame;
        input [47:0] dmac;
        input [47:0] smac;
        input [15:0] etype;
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
            fr = {512{1'b0}};
            cs = ip_csum_f(ipsrc, ipdst, ttl, proto, 16'h1234, totlen, flags_frag);
            fr[511 -: 48] = dmac;
            fr[463 -: 48] = smac;
            fr[415 -: 16] = etype;
            fr[399 -: 8]  = 8'h45;
            fr[383 -: 16] = totlen;
            fr[367 -: 16] = 16'h1234;
            fr[351 -: 16] = flags_frag;
            fr[335 -: 8]  = ttl;
            fr[327 -: 8]  = proto;
            fr[319 -: 16] = cs;
            fr[303 -: 32] = ipsrc;
            fr[271 -: 32] = ipdst;
            fr[239 -: 16] = sport;
            fr[223 -: 16] = dport;
            for (i = 38; i < 64; i = i + 1)
                fr[511-8*i -: 8] = i[7:0];
            fr_keep = 64'd0;
            for (i = 0; i < len_bytes && i < 64; i = i + 1)
                fr_keep[63-i] = 1'b1;
        end
    endtask

    task build_vlan_frame;
        input [47:0] dmac;
        input [47:0] smac;
        input [15:0] outer_etype;
        input [15:0] tci;
        input [15:0] inner_etype;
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
            fr = {512{1'b0}};
            cs = ip_csum_f(ipsrc, ipdst, ttl, proto, 16'h1234, totlen, flags_frag);
            fr[511 -: 48] = dmac;
            fr[463 -: 48] = smac;
            fr[415 -: 16] = outer_etype;
            fr[399 -: 16] = tci;
            fr[383 -: 16] = inner_etype;
            fr[367 -: 8]  = 8'h45;
            fr[351 -: 16] = totlen;
            fr[335 -: 16] = 16'h1234;
            fr[319 -: 16] = flags_frag;
            fr[303 -: 8]  = ttl;
            fr[295 -: 8]  = proto;
            fr[287 -: 16] = cs;
            fr[271 -: 32] = ipsrc;
            fr[239 -: 32] = ipdst;
            fr[207 -: 16] = sport;
            fr[191 -: 16] = dport;
            for (i = 42; i < 64; i = i + 1)
                fr[511-8*i -: 8] = i[7:0];
            fr_keep = 64'd0;
            for (i = 0; i < len_bytes && i < 64; i = i + 1)
                fr_keep[63-i] = 1'b1;
        end
    endtask

    task send_beat_u;
        input [511:0] data_i;
        input [63:0]  keep_i;
        input         last_i;
        input         user_i;
        input         mark_lat;
        begin
            @(negedge clk);
            while (!s_ready) @(negedge clk);
            s_data  = data_i;
            s_keep  = keep_i;
            s_valid = 1'b1;
            s_last  = last_i;
            s_user  = user_i;
            if (mark_lat) begin
                in_cyc  = cyc;
                lat_obs = -1;
            end
            @(posedge clk);
            @(negedge clk);
            s_valid = 1'b0;
            s_last  = 1'b0;
            s_user  = 1'b0;
        end
    endtask

    task send_beat;
        input [511:0] data_i;
        input [63:0]  keep_i;
        input         last_i;
        input         mark_lat;
        begin
            send_beat_u(data_i, keep_i, last_i, 1'b0, mark_lat);
        end
    endtask

    task read_csr;
        input  [2:0]  addr;
        output [31:0] val;
        begin
            @(negedge clk);
            csr_addr = addr;
            #1;
            val = csr_rdata;
        end
    endtask

    task wait_cap;
        input integer target;
        integer g;
        begin
            for (g = 0; g < 1500 && n_cap < target; g = g + 1)
                @(posedge clk);
        end
    endtask

    task wait_drop;
        input integer target;
        integer g;
        begin
            for (g = 0; g < 300 && drop_cnt < target; g = g + 1)
                @(posedge clk);
        end
    endtask

    integer cdc_sent_cnt = 0;

    task cdc_cmd;
        input [`CMD_W-1:0] v;
        begin
            @(negedge cfg_clk);
            while (cdc_wr_full) @(negedge cfg_clk);
            cdc_wr_data = v;
            cdc_wr_en   = 1'b1;
            @(posedge cfg_clk);
            @(negedge cfg_clk);
            cdc_wr_en   = 1'b0;
            cdc_sent_cnt = cdc_sent_cnt + 1;
        end
    endtask

    task cfg_tcam;
        input                     shadow;
        input [`TCAM_BANK_W-1:0]  bank;
        input [`TCAM_ENTRY_W-1:0] entry;
        input [31:0]              ip;
        input [15:0]              port;
        input [7:0]               proto;
        input                     vld;
        input [1:0]               op;
        input [1:0]               off;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[125:124] = `CMD_KIND_TCAM;
            v[123]     = vld;
            v[122]     = shadow;
            v[121:120] = bank;
            v[119:116] = entry;
            v[115:114] = op;
            v[113:112] = off;
            v[111:56]  = {ip, port, proto};
            v[55:0]    = {`TCAM_KEY_W{1'b1}};
            cdc_cmd(v);
        end
    endtask

    task cfg_lpm;
        input [31:0]           pref;
        input [5:0]            plen;
        input [7:0]            egr;
        input [`LPM_IDX_W-1:0] idx;
        input                  vld;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[125:124] = `CMD_KIND_LPM;
            v[123]     = vld;
            v[122:91]  = pref;
            v[90:85]   = plen;
            v[84:77]   = egr;
            v[76:73]   = idx;
            cdc_cmd(v);
        end
    endtask

    task cfg_crypto;
        input [31:0]              ip;
        input [15:0]              port;
        input [`CRYPTO_IDX_W-1:0] idx;
        input                     vld;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[125:124] = `CMD_KIND_CRYPTO;
            v[123]     = vld;
            v[122:91]  = ip;
            v[90:75]   = port;
            v[74:71]   = idx;
            cdc_cmd(v);
        end
    endtask

    task cfg_swap;
        reg [`CMD_W-1:0] v;
        begin
            v = {`CMD_W{1'b0}};
            v[125:124] = `CMD_KIND_SWAP;
            cdc_cmd(v);
        end
    endtask

    task drain_cfg;
        integer g;
        begin
            for (g = 0; g < 60; g = g + 1)
                @(posedge clk);
        end
    endtask

    integer base_c;
    integer base_d;
    integer base_a;
    integer bi;
    integer byte_i;
    integer mtu_ok;
    reg [15:0] exp_cs;
    reg [511:0] b_tmp;
    reg [63:0]  k_tmp;
    integer expected_tcam_idx;
    reg [31:0] csr_v0;
    reg [31:0] csr_v1;
    reg [31:0] csr_v2;
    reg [31:0] csr_v3;
    reg [31:0] csr_v4;
    reg [31:0] csr_v5;
    reg [31:0] csr_v6;
    reg [31:0] csr_v7;

    initial begin
        repeat (4) @(posedge cfg_clk);
        rst_n     = 1'b1;
        cfg_rst_n = 1'b1;
        repeat (4) @(posedge cfg_clk);
        repeat (4) @(posedge clk);

        cfg_tcam(1'b0, 2'd0, 4'd0, 32'h0A000001, 16'd80,   8'd6, 1'b1, `OP_OFFLOAD, 2'b10);
        cfg_tcam(1'b0, 2'd0, 4'd2, 32'h0A000007, 16'd8080, 8'd6, 1'b1, `OP_OFFLOAD, 2'b10);
        cfg_lpm(32'h0A000000, 6'd24, 8'd7, 4'd0, 1'b1);
        cfg_crypto(32'h0A000001, 16'd443,  4'd0, 1'b1);
        cfg_crypto(32'h0A000007, 16'd8080, 4'd1, 1'b1);
        drain_cfg;

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b1);
        wait_cap(base_c + 1);
        $display("T1 latency(cycles)=%0d offload=%b egress=%0d", lat_obs, dbg_off, dbg_egr);
        exp_cs = ip_csum_f(32'h0A000001, 32'h0A000005, 8'd63, 8'd6, 16'h1234, 16'd40, 16'h4000);
        check(lat_obs == 17, "T1 latency is 17 cycles (2-stg parser, 4-stg TCAM, 3-stg LPM)");
        check(n_cap == base_c + 1 && cap_last[base_c & 511] === 1'b1, "T1 output beat + tlast");
        check(cap[base_c & 511][511 -: 48] === 48'h66778899AABB && cap[base_c & 511][463 -: 48] === 48'h001122334455,
              "T1 zero-copy MAC swap on beat0");
        check(cap[base_c & 511][335 -: 8] === 8'd63 && cap[base_c & 511][319 -: 16] === exp_cs,
              "T1 TTL-1 and RFC1624 match full recompute");
        check(dbg_off === 2'b00 && dbg_egr === 8'd7, "T1 fast L3 flags=00 egress=7");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b10, "T2 anomaly tag flags=10");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd443, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b01, "T2b crypto-tag only flags=01");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000007, 8'd64, `PROTO_TCP, 16'd2222, 16'd8080, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b11, "T11 combined tags flags=11");

        expected_tcam_idx = last_tcam_idx;
        check(expected_tcam_idx == 2, "T11 dbg_tcam_idx reports entry 2");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd1, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (16) @(posedge clk);
        check(drop_cnt == base_d + 1 && n_cap == base_c && dbg_off !== 2'b10,
              "T4 TTL=1 early drop beats anomaly tag with no leak");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'hC0A80101, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (12) @(posedge clk);
        check(n_cap == base_c && dbg_egr === 8'd0, "T10 LPM miss drop-lock");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_ARP, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000002, 8'd64, `PROTO_TCP, 16'd1, 16'd2, 42);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(n_cap == base_c, "T5 ARP dropped");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1, 16'd2, 20);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(n_cap == base_c, "T9 truncated<34 dropped");

        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(n_cap == base_c + 1, "T9 recovery after truncate");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_UDP, 16'd1111, 16'd9999, 42);
        @(negedge clk);
        s_data  = fr;
        s_keep  = fr_keep;
        s_valid = 1'b1;
        s_last  = 1'b1;
        @(posedge clk);
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd28, 16'h4000,
                    32'h0A000001, 32'h0A000006, 8'd64, `PROTO_ICMP, 16'd7777, 16'd8888, 42);
        @(negedge clk);
        s_data  = fr;
        s_keep  = fr_keep;
        @(posedge clk);
        @(negedge clk);
        s_valid = 1'b0;
        s_last  = 1'b0;
        wait_cap(base_c + 2);
        check(n_cap == base_c + 2 && cap[(base_c+1) & 511][271 -: 32] === 32'h0A000006 && cap[(base_c+1) & 511][335 -: 8] === 8'd63,
              "T6/T7 B2B UDP->ICMP forwarded cleanly");

        base_c = n_cap;
        build_vlan_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_VLAN,
                         16'h2064, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                         32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 58);
        exp_cs = ip_csum_f(32'h0A000001, 32'h0A000005, 8'd63, 8'd6, 16'h1234, 16'd40, 16'h4000);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(n_cap == base_c + 1 &&
              cap[base_c & 511][511 -: 48] === 48'h66778899AABB &&
              cap[base_c & 511][463 -: 48] === 48'h001122334455 &&
              cap[base_c & 511][415 -: 16] === `ETHERTYPE_VLAN &&
              cap[base_c & 511][399 -: 16] === 16'h2064 &&
              cap[base_c & 511][383 -: 16] === `ETHERTYPE_IPV4 &&
              cap[base_c & 511][303 -: 8]  === 8'd63 &&
              cap[base_c & 511][287 -: 16] === exp_cs &&
              dbg_egr === 8'd7,
              "VLAN1 802.1Q preserves TCI and patches +4B TTL/csum");

        base_c = n_cap;
        base_d = drop_cnt;
        build_vlan_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_VLAN,
                         16'h2064, `ETHERTYPE_VLAN, 16'd40, 16'h4000,
                         32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 62);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(drop_cnt == base_d + 1 && n_cap == base_c,
              "VLAN2 nested QinQ 0x8100->0x8100 dropped safely");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd1500, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 64);
        send_beat(fr, {64{1'b1}}, 1'b0, 1'b0);
        for (bi = 1; bi < 24; bi = bi + 1) begin
            b_tmp = 512'd0;
            k_tmp = (bi == 23) ? 64'd0 : {64{1'b1}};
            for (byte_i = 0; byte_i < ((bi == 23) ? 42 : 64); byte_i = byte_i + 1) begin
                b_tmp[511-8*byte_i -: 8] = (bi[7:0] ^ byte_i[7:0]);
                if (bi == 23)
                    k_tmp[63-byte_i] = 1'b1;
            end
            send_beat(b_tmp, k_tmp, (bi == 23), 1'b0);
        end
        wait_cap(base_c + 24);
        mtu_ok = (n_cap == base_c + 24);
        if (mtu_ok) begin
            for (bi = 0; bi < 24; bi = bi + 1) begin
                if (cap_last[(base_c + bi) & 511] !== (bi == 23))
                    mtu_ok = 0;
                if (bi >= 1) begin
                    if (cap[(base_c + bi) & 511][511 -: 8] !== bi[7:0])
                        mtu_ok = 0;
                end
            end
            if (cap_keep[(base_c + 23) & 511] !== {{42{1'b1}}, {22{1'b0}}})
                mtu_ok = 0;
        end
        check(mtu_ok, "MTU 1514B 24-beat store-and-forward preserves payload");

        base_c = n_cap;
        @(negedge clk);
        m_ready = 1'b0;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1001, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1002, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        repeat (20) @(posedge clk);
        check(n_cap == base_c, "BP1 egress held while m_tready=0");
        @(negedge clk);
        m_ready = 1'b1;
        wait_cap(base_c + 2);
        check(n_cap == base_c + 2 && cap[base_c & 511][223 -: 16] === 16'd1001 && cap[(base_c+1) & 511][223 -: 16] === 16'd1002,
              "BP2 stalled packets drain in order when m_tready=1");

        cfg_crypto(32'h0A000001, 16'd443, 4'd0, 1'b0);
        drain_cfg;
        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd443, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b00, "CDC1 crypto rule deleted via valid=0");

        cfg_tcam(1'b1, 2'd0, 4'd0, 32'h0A000001, 16'd80, 8'd6, 1'b1, `OP_PASS, 2'b00);
        drain_cfg;
        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b10, "T12 pre-swap old anomaly rule still active");

        cfg_swap;
        drain_cfg;
        check(active_shadow === 1'b1, "T12 active_shadow=1 after CDC swap");
        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000001, 8'd64, `PROTO_TCP, 16'd2222, 16'd80, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b00, "T12 post-swap new PASS rule active atomically");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000007, 8'd64, `PROTO_TCP, 16'd2222, 16'd8080, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(dbg_off === 2'b01, "T12 post-swap shadow0 anomaly cleared, crypto tag");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd86, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 64);
        send_beat(fr, {64{1'b1}}, 1'b0, 1'b0);
        b_tmp = 512'd0;
        send_beat(b_tmp, {{36{1'b1}}, {28{1'b0}}}, 1'b1, 1'b0);
        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h00B9,
                    32'h0A000001, 32'h0A000007, 8'd64, `PROTO_TCP, 16'd2222, 16'd8080, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 3);
        check(dbg_off === 2'b00, "FRAG non-initial fragment skips crypto port match");

        base_c = n_cap;
        base_d = drop_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        fr[319 -: 16] = fr[319 -: 16] ^ 16'h0001;
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(drop_cnt == base_d + 1 && n_cap == base_c, "CSUM bad IPv4 header checksum dropped");

        begin : sat_slots
            integer si;
            integer saw_not_ready;
            integer sent_s;
            integer drain_ok;
            integer g_s;
            integer base_s;
            integer base_sd;
            base_s        = n_cap;
            base_sd       = drop_cnt;
            saw_not_ready = 0;
            sent_s        = 0;
            @(negedge clk);
            m_ready = 1'b0;
            for (si = 0; si < 18; si = si + 1) begin
                build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                            32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd2000 + si[15:0], 54);
                @(negedge clk);
                if (!s_ready)
                    saw_not_ready = 1;
                s_data  = fr;
                s_keep  = fr_keep;
                s_valid = 1'b1;
                s_last  = 1'b1;
                for (g_s = 0; g_s < 40 && !s_ready; g_s = g_s + 1) begin
                    saw_not_ready = 1;
                    @(negedge clk);
                end
                if (s_ready) begin
                    sent_s = sent_s + 1;
                    @(posedge clk);
                end else begin
                    @(negedge clk);
                    s_valid = 1'b0;
                    s_last  = 1'b0;
                    @(negedge clk);
                    m_ready = 1'b1;
                    wait_cap(base_s + sent_s);
                    @(negedge clk);
                    s_data  = fr;
                    s_keep  = fr_keep;
                    s_valid = 1'b1;
                    s_last  = 1'b1;
                    while (!s_ready) @(negedge clk);
                    sent_s = sent_s + 1;
                    @(posedge clk);
                end
                @(negedge clk);
                s_valid = 1'b0;
                s_last  = 1'b0;
            end
            @(negedge clk);
            m_ready = 1'b1;
            wait_cap(base_s + 18);
            drain_ok = (n_cap == base_s + 18) && (drop_cnt == base_sd);
            if (drain_ok) begin
                for (si = 0; si < 18; si = si + 1) begin
                    if (cap[(base_s + si) & 511][223 -: 16] !== (16'd2000 + si[15:0]))
                        drain_ok = 0;
                end
            end
            check(saw_not_ready == 1, "SAT1 alloc_empty deasserts s_tready at 16 slots");
            check(drain_ok == 1, "SAT2 all 18 packets drain in exact order without loss");
        end

        begin : sat_beats
            integer pkt_i;
            integer beat_j;
            integer by_k;
            integer saw_bp_beat;
            integer b_base;
            integer b_ok;
            integer sent_b;
            b_base      = n_cap;
            saw_bp_beat = 0;
            sent_b      = 0;
            @(negedge clk);
            m_ready = 1'b0;
            for (pkt_i = 0; pkt_i < 12; pkt_i = pkt_i + 1) begin
                build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd1500, 16'h4000,
                            32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd3000 + pkt_i[15:0], 64);
                for (beat_j = 0; beat_j < 24; beat_j = beat_j + 1) begin
                    if (beat_j == 0) begin
                        b_tmp = fr;
                        k_tmp = {64{1'b1}};
                    end else begin
                        b_tmp = 512'd0;
                        k_tmp = (beat_j == 23) ? {{42{1'b1}}, {22{1'b0}}} : {64{1'b1}};
                        for (by_k = 0; by_k < ((beat_j == 23) ? 42 : 64); by_k = by_k + 1)
                            b_tmp[511-8*by_k -: 8] = (pkt_i[7:0] ^ beat_j[7:0] ^ by_k[7:0]);
                    end
                    @(negedge clk);
                    if (!s_ready) begin
                        saw_bp_beat = 1;
                        m_ready = 1'b1;
                        while (!s_ready) @(negedge clk);
                    end
                    s_data  = b_tmp;
                    s_keep  = k_tmp;
                    s_valid = 1'b1;
                    s_last  = (beat_j == 23);
                    @(posedge clk);
                    sent_b = sent_b + 1;
                    @(negedge clk);
                    s_valid = 1'b0;
                    s_last  = 1'b0;
                end
            end
            @(negedge clk);
            m_ready = 1'b1;
            for (pkt_i = 0; pkt_i < 4000 && n_cap < (b_base + 288); pkt_i = pkt_i + 1)
                @(posedge clk);
            b_ok = (sent_b == 288) && (n_cap == b_base + 288);
            check(saw_bp_beat == 1, "SAT3 beat_full deasserts s_tready past 256 beats");
            check(b_ok == 1, "SAT4 all 12x1514B packets (288 beats) drain intact");
        end

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd9202, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4003, 64);
        send_beat(fr, {64{1'b1}}, 1'b0, 1'b0);
        for (bi = 1; bi < 144; bi = bi + 1) begin
            b_tmp = 512'd0;
            for (byte_i = 0; byte_i < 64; byte_i = byte_i + 1)
                b_tmp[511-8*byte_i -: 8] = (bi[7:0] ^ byte_i[7:0] ^ 8'h5A);
            send_beat(b_tmp, {64{1'b1}}, (bi == 143), 1'b0);
        end
        wait_cap(base_c + 144);
        exp_cs = ip_csum_f(32'h0A000001, 32'h0A000005, 8'd63, 8'd6, 16'h1234, 16'd9202, 16'h4000);
        mtu_ok = (n_cap == base_c + 144) &&
                 (cap[base_c & 511][223 -: 16] === 16'd4003) &&
                 (cap[base_c & 511][335 -: 8] === 8'd63) &&
                 (cap[base_c & 511][319 -: 16] === exp_cs);
        if (mtu_ok) begin
            for (bi = 0; bi < 144; bi = bi + 1) begin
                if (cap_last[(base_c + bi) & 511] !== (bi == 143))
                    mtu_ok = 0;
                if (cap_keep[(base_c + bi) & 511] !== {64{1'b1}})
                    mtu_ok = 0;
                if (bi > 0) begin
                    b_tmp = 512'd0;
                    for (byte_i = 0; byte_i < 64; byte_i = byte_i + 1)
                        b_tmp[511-8*byte_i -: 8] = (bi[7:0] ^ byte_i[7:0] ^ 8'h5A);
                    if (cap[(base_c + bi) & 511] !== b_tmp)
                        mtu_ok = 0;
                end
            end
        end
        check(mtu_ok == 1, "JUMBO_9K 144-beat 9216B jumbo forwards intact");

        base_c = n_cap;
        base_d = drop_cnt;
        base_a = abort_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 54);
        send_beat_u(fr, fr_keep, 1'b1, 1'b1, 1'b0);
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(drop_cnt == base_d + 1 && abort_cnt == base_a + 1 && n_cap == base_c,
              "TUSER1 single-beat MAC s_tuser error aborted cleanly");

        base_c = n_cap;
        base_d = drop_cnt;
        base_a = abort_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd240, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd1234, 64);
        send_beat_u(fr, {64{1'b1}}, 1'b0, 1'b0, 1'b0);
        send_beat_u(512'hAAAA, {64{1'b1}}, 1'b0, 1'b0, 1'b0);
        send_beat_u(512'hBBBB, {64{1'b1}}, 1'b0, 1'b1, 1'b0);
        send_beat_u(512'hCCCC, {{62{1'b1}}, {2{1'b0}}}, 1'b1, 1'b0, 1'b0);
        wait_drop(base_d + 1);
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd40, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4001, 54);
        send_beat(fr, fr_keep, 1'b1, 1'b0);
        wait_cap(base_c + 1);
        check(drop_cnt == base_d + 1 && abort_cnt == base_a + 1 &&
              n_cap == base_c + 1 && cap[base_c & 511][223 -: 16] === 16'd4001,
              "TUSER2 multi-beat late s_tuser drops and recovers");

        base_c = n_cap;
        base_d = drop_cnt;
        base_a = abort_cnt;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd16754, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd9000, 64);
        send_beat(fr, {64{1'b1}}, 1'b0, 1'b0);
        for (bi = 1; bi < 262; bi = bi + 1) begin
            b_tmp = {64{bi[7:0]}};
            send_beat(b_tmp, {64{1'b1}}, (bi == 261), 1'b0);
        end
        wait_drop(base_d + 1);
        repeat (10) @(posedge clk);
        check(drop_cnt == base_d + 1 && abort_cnt == base_a + 1 && n_cap == base_c,
              "JUMBO1 oversize 262-beat 16768B aborts zero-deadlock");

        base_c = n_cap;
        build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd16370, 16'h4000,
                    32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4002, 64);
        send_beat(fr, {64{1'b1}}, 1'b0, 1'b0);
        for (bi = 1; bi < 256; bi = bi + 1) begin
            b_tmp = 512'd0;
            for (byte_i = 0; byte_i < 64; byte_i = byte_i + 1)
                b_tmp[511-8*byte_i -: 8] = (bi[7:0] ^ byte_i[7:0]);
            send_beat(b_tmp, {64{1'b1}}, (bi == 255), 1'b0);
        end
        wait_cap(base_c + 256);
        mtu_ok = (n_cap == base_c + 256) && (cap[base_c & 511][223 -: 16] === 16'd4002);
        if (mtu_ok) begin
            for (bi = 0; bi < 256; bi = bi + 1) begin
                if (cap_last[(base_c + bi) & 511] !== (bi == 255))
                    mtu_ok = 0;
                if (cap_keep[(base_c + bi) & 511] !== {64{1'b1}})
                    mtu_ok = 0;
                if (bi > 0) begin
                    b_tmp = 512'd0;
                    for (byte_i = 0; byte_i < 64; byte_i = byte_i + 1)
                        b_tmp[511-8*byte_i -: 8] = (bi[7:0] ^ byte_i[7:0]);
                    if (cap[(base_c + bi) & 511] !== b_tmp)
                        mtu_ok = 0;
                end
            end
        end
        check(mtu_ok == 1, "JUMBO2 exact 256-beat 16384B forwards after abort");

        repeat (10) @(posedge clk);
        read_csr(`CSR_RX_PKTS,    csr_v0);
        read_csr(`CSR_TX_PKTS,    csr_v1);
        read_csr(`CSR_DROP_PKTS,  csr_v2);
        read_csr(`CSR_ABORT_PKTS, csr_v3);
        read_csr(`CSR_BP_CYCLES,  csr_v4);
        read_csr(`CSR_TCAM_HITS,  csr_v5);
        read_csr(`CSR_CDC_CMDS,   csr_v6);
        read_csr(`CSR_STATUS,     csr_v7);
        check(csr_v0 == (tx_pkt_cnt + drop_cnt) && csr_v1 == tx_pkt_cnt &&
              csr_v2 == drop_cnt && csr_v3 == abort_cnt,
              "CSR1 RX/TX/DROP/ABORT counters match packet totals");
        check(csr_v4 > 0 && csr_v5 > 0 && csr_v6 == cdc_sent_cnt,
              "CSR2 BP_CYCLES, TCAM_HITS, CDC_CMDS track events");
        check(csr_v7[11] === 1'b0 && csr_v7[8:4] === 5'd0 &&
              csr_v7[3] === 1'b1 && csr_v7[2] === 1'b1 &&
              csr_v7[1] === 1'b0 && csr_v7[0] === 1'b0,
              "CSR3 STATUS reflects clean idle core and shadow1");

        @(negedge clk);
        csr_clr = 1'b1;
        @(posedge clk);
        @(negedge clk);
        csr_clr = 1'b0;
        read_csr(`CSR_RX_PKTS,    csr_v0);
        read_csr(`CSR_DROP_PKTS,  csr_v2);
        read_csr(`CSR_ABORT_PKTS, csr_v3);
        read_csr(`CSR_CDC_CMDS,   csr_v6);
        check(csr_v0 == 0 && csr_v2 == 0 && csr_v3 == 0 && csr_v6 == 0,
              "CSR4 synchronous csr_clr zeros all telemetry");

        check(n_cap == 748 && drop_cnt == 9 && abort_cnt == 3,
              "SUMMARY exact total beats=748 drops=9 aborts=3");
        $display("SUMMARY beats=%0d drops=%0d aborts=%0d tx_pkts=%0d", n_cap, drop_cnt, abort_cnt, tx_pkt_cnt);

        begin : bench_sustained_beats
            integer bp;
            integer bb;
            integer bbase;
            integer bstart;
            integer bcycles;
            integer gb;
            integer b_in;
            integer b_st;
            integer pkt_n;
            integer beat_n;
            real bpc;
            pkt_n  = 128;
            beat_n = pkt_n * 8;
            bbase  = n_cap;
            b_in   = in_beat_cnt;
            b_st   = s_stall_cnt;
            @(negedge clk);
            m_ready = 1'b1;
            build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd498, 16'h4000,
                        32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4321, 64);
            s_valid = 1'b1;
            bstart  = cyc;
            for (bp = 0; bp < pkt_n; bp = bp + 1) begin
                for (bb = 0; bb < 8; bb = bb + 1) begin
                    if (bb == 0) begin
                        s_data = fr;
                        s_keep = fr_keep;
                    end else begin
                        s_data = {8{bp[7:0], bb[7:0], 48'h5A5A5A5A5A5A}};
                        s_keep = {64{1'b1}};
                    end
                    s_last = (bb == 7);
                    while (!s_ready) @(negedge clk);
                    @(posedge clk);
                    @(negedge clk);
                end
            end
            s_valid = 1'b0;
            s_last  = 1'b0;
            for (gb = 0; gb < 6000 && n_cap < bbase + beat_n; gb = gb + 1)
                @(posedge clk);
            bcycles = cyc - bstart;
            bpc = beat_n * 1.0 / bcycles;
            $display("BENCH1 sustained_beats pkts=%0d beats=%0d in_beats=%0d cycles=%0d beat_per_cycle=%0.4f stalls=%0d",
                     pkt_n, n_cap - bbase, in_beat_cnt - b_in, bcycles, bpc, s_stall_cnt - b_st);
            check((n_cap - bbase) == beat_n && (in_beat_cnt - b_in) == beat_n,
                  "BENCH1 sustained 8-beat packets conserve all beats");
        end

        begin : bench_worst_64b
            integer bp;
            integer bbase;
            integer bstart;
            integer bcycles;
            integer gb;
            integer b_in;
            integer b_st;
            integer pkt_n;
            real bpc;
            real pps;
            real raw_gbps;
            real line_gbps;
            pkt_n = 512;
            bbase = n_cap;
            b_in  = in_beat_cnt;
            b_st  = s_stall_cnt;
            @(negedge clk);
            m_ready = 1'b1;
            build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd50, 16'h4000,
                        32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4321, 64);
            s_valid = 1'b1;
            s_last  = 1'b1;
            s_data  = fr;
            s_keep  = fr_keep;
            bstart  = cyc;
            for (bp = 0; bp < pkt_n; bp = bp + 1) begin
                while (!s_ready) @(negedge clk);
                @(posedge clk);
                @(negedge clk);
            end
            s_valid = 1'b0;
            s_last  = 1'b0;
            for (gb = 0; gb < 6000 && n_cap < bbase + pkt_n; gb = gb + 1)
                @(posedge clk);
            bcycles = cyc - bstart;
            bpc = pkt_n * 1.0 / bcycles;
            pps = bpc * 50.0;
            raw_gbps = bpc * 512.0 * 50.0 / 1000.0;
            line_gbps = pps * 84.0 * 8.0 / 1000.0;
            $display("BENCH2 worst_64B pkts=%0d beats=%0d in_beats=%0d cycles=%0d pkt_per_cycle=%0.4f beat_per_cycle=%0.4f",
                     pkt_n, n_cap - bbase, in_beat_cnt - b_in, bcycles, bpc, bpc);
            $display("BENCH2 at_50MHz pkt_Mpps=%0.3f raw_Gbps=%0.3f line64B_Gbps=%0.3f stalls=%0d",
                     pps, raw_gbps, line_gbps, s_stall_cnt - b_st);
            check((n_cap - bbase) == pkt_n && (in_beat_cnt - b_in) == pkt_n,
                  "BENCH2 64B 1-beat packets conserve all beats");
        end

        begin : bench_low_mready
            integer bc;
            integer bbase;
            integer bstart;
            integer bcycles;
            integer gb;
            integer b_in;
            integer b_out;
            integer b_drop;
            integer b_abort;
            integer b_st;
            integer win_cycles;
            real in_rate;
            real out_rate;
            win_cycles = 1024;
            bbase   = n_cap;
            b_in    = in_beat_cnt;
            b_drop  = drop_cnt;
            b_abort = abort_cnt;
            b_st    = s_stall_cnt;
            @(negedge clk);
            build_frame(48'h001122334455, 48'h66778899AABB, `ETHERTYPE_IPV4, 16'd50, 16'h4000,
                        32'h0A000001, 32'h0A000005, 8'd64, `PROTO_TCP, 16'd1111, 16'd4321, 64);
            s_valid = 1'b1;
            s_last  = 1'b1;
            s_data  = fr;
            s_keep  = fr_keep;
            bstart  = cyc;
            for (bc = 0; bc < win_cycles; bc = bc + 1) begin
                m_ready = (bc[2:0] == 3'd0);
                @(posedge clk);
                @(negedge clk);
            end
            s_valid = 1'b0;
            s_last  = 1'b0;
            m_ready = 1'b1;
            b_in = in_beat_cnt - b_in;
            for (gb = 0; gb < 8000 && n_cap < bbase + b_in; gb = gb + 1)
                @(posedge clk);
            bcycles = cyc - bstart;
            b_out = n_cap - bbase;
            b_drop = drop_cnt - b_drop;
            b_abort = abort_cnt - b_abort;
            in_rate = b_in * 1.0 / win_cycles;
            out_rate = b_in * 1.0 / bcycles;
            $display("BENCH3 low_mready window_cycles=%0d mready_duty=1of8 accepted=%0d outputs=%0d drops=%0d aborts=%0d in_stall_cycles=%0d in_pkt_per_cycle=%0.4f out_pkt_per_cycle=%0.4f drain_cycles=%0d",
                     win_cycles, b_in, b_out, b_drop, b_abort, s_stall_cnt - b_st, in_rate, out_rate, bcycles);
            check(b_drop == 0 && b_abort == 0 && b_out == b_in && b_in > 0,
                  "BENCH3 low m_tready drops zero and drains all accepted packets");
        end

        if (errors == 0)
            $display("tb_netcore_x1_top: ALL PASS");
        else begin
            $display("tb_netcore_x1_top: %0d FAILURES", errors);
            $fatal(1, "tb_netcore_x1_top FAILED");
        end
        $finish;
    end
endmodule
