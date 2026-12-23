`timescale 1ns/1ps
// netcore_parser_512b.v - 512-bit parser: Eth + IPv4 (IHL=5) + L4 ports from beat 0,
// PHV registered 1 cycle after beat 0. Byte 0 = MSB, tkeep bit for byte i is tkeep[63-i].
// Truncated (<34B, or <38B for TCP/UDP), non-IPv4, VLAN, IHL!=5 -> parse_drop.
// Beats >=1 are handled by the top-level buffer; this module consumes beat 0 only.
`include "netcore_pkg.vh"
module netcore_parser_512b (
    input  wire         clk,
    input  wire         rst_n,

    // AXI-Stream input (512-bit)
    input  wire         s_tvalid,
    output wire         s_tready,
    input  wire [511:0] s_tdata,
    input  wire [63:0]  s_tkeep,
    input  wire         s_tlast,
    input  wire [7:0]   s_pkt_ptr,       // buffer slot allocated for this packet
    input  wire         s_beat_is_first, // top-level beat counter == 0

    // PHV output (registered, 1-cycle pulse)
    output reg          phv_valid,
    output reg  [`PHV_W-1:0] phv
);
    assign s_tready = s_beat_is_first; // only beat 0 is consumed here

    // keep count of beat 0 (bytes with tkeep bit set, byte0 at bit63)
    integer k;
    reg [6:0] keep_cnt;
    always @* begin
        keep_cnt = 7'd0;
        for (k = 0; k < 64; k = k + 1)
            if (s_tkeep[63-k]) keep_cnt = keep_cnt + 7'd1;
    end

    // Wire-byte slices of beat 0 (byte i = data[511-8*i -: 8]):
    wire [15:0] ethertype_c = s_tdata[415 -: 16];  // bytes 12-13
    wire [7:0]  ihl_byte_c  = s_tdata[399 -: 8];   // byte 14
    wire [7:0]  proto_c     = s_tdata[327 -: 8];   // byte 23

    reg [15:0] ethertype;
    reg [7:0]  ip_proto_d;
    reg        is_ipv4_d, truncated_d, parse_drop_d, l4_valid_d;

    always @* begin
        ethertype   = ethertype_c;
        is_ipv4_d   = (ethertype == `ETHERTYPE_IPV4);
        ip_proto_d  = proto_c;
        // truncated: single-beat frame shorter than Eth+IPv4 (34B),
        // or shorter than +L4 ports (38B) when protocol is TCP/UDP.
        truncated_d = s_tlast && ((keep_cnt < 7'd34) ||
                        (((ip_proto_d == `PROTO_TCP) || (ip_proto_d == `PROTO_UDP)) &&
                         (keep_cnt < 7'd38) && is_ipv4_d));
        // unsupported encodings are safe drops (documented limitations):
        // VLAN, IPv4 IHL != 5 (byte14[3:0] != 0101)
        parse_drop_d = truncated_d || !is_ipv4_d || (ihl_byte_c[7:4] != 4'd4) ||
                       (ethertype == `ETHERTYPE_VLAN) ||
                       (is_ipv4_d && (ihl_byte_c[3:0] != 4'd5));
        l4_valid_d = is_ipv4_d && !truncated_d &&
                     ((ip_proto_d == `PROTO_TCP) || (ip_proto_d == `PROTO_UDP));
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phv_valid <= 1'b0;
            phv       <= {`PHV_W{1'b0}};
        end else if (s_tvalid && s_beat_is_first) begin
            // Build PHV: start from all-zero (stale-metadata fix), then fill.
            phv_valid <= 1'b1;
            phv <= {`PHV_W{1'b0}};
            phv[`PHV_VALID]    <= 1'b1;
            phv[`PHV_ISIPV4]   <= is_ipv4_d;
            phv[`PHV_PDROP]    <= parse_drop_d;
            phv[`PHV_DROP]     <= parse_drop_d;
            phv[`PHV_L4VALID]  <= l4_valid_d;
            phv[`PHV_ETYPE +: 16] <= ethertype;
            phv[`PHV_BEAT0 +: 512] <= s_tdata;
            phv[`PHV_PTR +: 8] <= s_pkt_ptr;
            if (is_ipv4_d && !truncated_d) begin
                phv[`PHV_IPSRC +: 32] <= s_tdata[303 -: 32]; // bytes 26-29
                phv[`PHV_IPDST +: 32] <= s_tdata[271 -: 32]; // bytes 30-33
                phv[`PHV_IPID +: 16]  <= s_tdata[367 -: 16]; // bytes 18-19
                phv[`PHV_TTL +: 8]    <= s_tdata[335 -: 8];  // byte 22
                phv[`PHV_PROTO +: 8]  <= s_tdata[327 -: 8];  // byte 23
                phv[`PHV_CSUM +: 16]  <= s_tdata[319 -: 16]; // bytes 24-25 hdrChecksum
                if (l4_valid_d) begin
                    phv[`PHV_SPORT +: 16] <= s_tdata[239 -: 16]; // bytes 34-35
                    phv[`PHV_DPORT +: 16] <= s_tdata[223 -: 16]; // bytes 36-37
                end
                // ICMP (proto 1) and other protocols: l4_* stay 0 (cleared).
            end
            // MACs recorded in all cases (observability); IP/L4 fields stay
            // 0 for non-IPv4/truncated (stale-metadata fix).
            phv[`PHV_DMAC +: 48] <= s_tdata[511 -: 48]; // bytes 0-5
            phv[`PHV_SMAC +: 48] <= s_tdata[463 -: 48]; // bytes 6-11
            // offload_flags / egress_port remain 0 (default drop in top/P4).
        end else begin
            phv_valid <= 1'b0;
        end
    end
endmodule
