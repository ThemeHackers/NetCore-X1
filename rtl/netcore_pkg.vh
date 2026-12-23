// netcore_pkg.vh - NetCore-X1 shared constants (Verilog-2001/2005)
// Include once per file: `include "netcore_pkg.vh"
// PHV is a packed bus (see offsets below). Byte 0 of a wire frame is the
// MOST significant byte of a 512-bit AXI-Stream beat: byte i = data[511-8*i -: 8],
// and tkeep bit for byte i is tkeep[63-i].

`ifndef NETCORE_PKG_VH
`define NETCORE_PKG_VH

// ---------------- TCAM action opcodes ----------------
`define OP_PASS    2'd0
`define OP_DROP    2'd1
`define OP_OFFLOAD 2'd2
// 2'd3 reserved

// ---------------- Offload flag bits (offload_flags[1:0]) ----------------
`define OFFLOAD_BIT_CRYPTO  0
`define OFFLOAD_BIT_ANOMALY 1
`define OFFLOAD_NONE        2'b00
`define OFFLOAD_CRYPTO      2'b01
`define OFFLOAD_ANOMALY     2'b10
`define OFFLOAD_FULL        2'b11

// ---------------- IP protocol numbers ----------------
`define PROTO_OTHER 8'd0
`define PROTO_ICMP  8'd1
`define PROTO_TCP   8'd6
`define PROTO_UDP   8'd17

`define ETHERTYPE_IPV4 16'h0800
`define ETHERTYPE_ARP  16'h0806
`define ETHERTYPE_VLAN 16'h8100

// ---------------- TCAM geometry (Architectural Target) ----------------
// 8 banks x 512 entries = 4096 rules per shadow set. Global index (12b)
// = {bank[2:0], entry[8:0]}; entry = {group[2:0] (64 entries), offset[5:0]}.
`define TCAM_BANKS        8
`define TCAM_DEPTH        512
`define TCAM_GRP_SIZE     64
`define TCAM_GROUPS       8
`define TCAM_KEY_W        56   // {dst_ip[31:0], l4_dport[15:0], proto[7:0]}
`define TCAM_LATENCY      4    // Stage1 input cycle -> Stage1 output cycle (consumes
                               // TCAM result registered at +3; Stage1 registers apply at +4)

// ---------------- PHV packed-bus layout ----------------
// Field:            offset  width
// valid             0       1
// is_ipv4           1       1
// parse_drop        2       1
// drop              3       1     (accumulated; drop-lock source downstream)
// l4_valid          4       1
// rsvd              5       3
// ethertype         8       16
// src_mac           24      48
// dst_mac           72      48
// ip_src            120     32
// ip_dst            152     32
// ip_id             184     16
// ip_ttl            200     8
// ip_proto          208     8
// ip_csum           216     16    (extracted hdrChecksum bytes 24-25)
// l4_sport          232     16
// l4_dport          248     16
// offload_flags     264     2
// egress_port       266     8
// pkt_ptr           274     8     (packet-buffer slot index)
// rsvd2             282     7
// first_beat        289     512   (raw beat 0, AXI-Stream big-endian)
`define PHV_VALID    0
`define PHV_ISIPV4   1
`define PHV_PDROP    2
`define PHV_DROP     3
`define PHV_L4VALID  4
`define PHV_ETYPE    8
`define PHV_SMAC     24
`define PHV_DMAC    72
`define PHV_IPSRC   120
`define PHV_IPDST   152
`define PHV_IPID    184
`define PHV_TTL     200
`define PHV_PROTO   208
`define PHV_CSUM    216
`define PHV_SPORT   232
`define PHV_DPORT   248
`define PHV_OFFLOAD 264
`define PHV_EGRESS  266
`define PHV_PTR     274
`define PHV_BEAT0   289
`define PHV_W       801

// ---------------- CDC config-command payload (async FIFO word) ----------------
// kind[1:0]: 0=TCAM write  1=SHADOW SWAP  2=LPM write  3=CRYPTO write
// TCAM  : [159:158]kind [157]shadow [156:154]bank [153:145]entry[8:0]
//         [144:143]op [142:141]offload_mask [140:85]key[55:0] [84:29]mask[55:0]
// LPM   : [125:94]prefix[31:0] [93:88]plen[5:0] [87:80]egress[7:0] [79:74]index[5:0]
// Crypto: [125:94]dst_ip[31:0] [93:78]dport[15:0] [77:72]index[5:0]
// Remaining bits zero. (Overlapping fields are intentional: one kind is
// interpreted at a time.)
`define CMD_W        160
`define CMD_KIND_W   158
`define CMD_KIND_TCAM  2'd0
`define CMD_KIND_SWAP  2'd1
`define CMD_KIND_LPM   2'd2
`define CMD_KIND_CRYPTO 2'd3

`endif // NETCORE_PKG_VH
