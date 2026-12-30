`ifndef NETCORE_PKG_VH
`define NETCORE_PKG_VH

`define OP_PASS         2'd0
`define OP_DROP         2'd1
`define OP_OFFLOAD      2'd2

`define OFFLOAD_BIT_CRYPTO  0
`define OFFLOAD_BIT_ANOMALY 1
`define OFFLOAD_NONE        2'b00
`define OFFLOAD_CRYPTO      2'b01
`define OFFLOAD_ANOMALY     2'b10
`define OFFLOAD_FULL        2'b11

`define PROTO_OTHER     8'd0
`define PROTO_ICMP      8'd1
`define PROTO_TCP       8'd6
`define PROTO_UDP       8'd17

`define ETHERTYPE_IPV4  16'h0800
`define ETHERTYPE_ARP   16'h0806
`define ETHERTYPE_VLAN  16'h8100

`define TCAM_BANKS      4
`define TCAM_DEPTH      16
`define TCAM_GROUPS     4
`define TCAM_BANK_W     2
`define TCAM_ENTRY_W    4
`define TCAM_IDX_W      6
`define TCAM_KEY_W      56
`define TCAM_LATENCY    5

`define LPM_DEPTH       16
`define LPM_IDX_W       4
`define CRYPTO_DEPTH    16
`define CRYPTO_IDX_W    4

`define BUF_BEAT_DEPTH  256
`define BUF_BEAT_ADDR_W 8
`define BUF_PKT_SLOTS   16
`define BUF_PTR_W       4
`define BUF_LEN_W       9

`define PHV_ISIPV4      0
`define PHV_PDROP       1
`define PHV_DROP        2
`define PHV_L4VALID     3
`define PHV_SMAC        4
`define PHV_DMAC        52
`define PHV_IPDST       100
`define PHV_TTL         132
`define PHV_CSUM        140
`define PHV_DPORT       156
`define PHV_OFFLOAD     172
`define PHV_EGRESS      174
`define PHV_PTR         182
`define PHV_VLAN        186
`define PHV_PIPE_W      187
`define PHV_PROTO       187
`define PHV_W           195

`define DESC_DROP       0
`define DESC_OFFLOAD    1
`define DESC_EGRESS     3
`define DESC_PTR        11
`define DESC_DMAC       15
`define DESC_SMAC       63
`define DESC_TTL        111
`define DESC_CSUM       119
`define DESC_VLAN       135
`define DESC_W          136

`define CMD_W           126
`define CMD_KIND_TCAM   2'd0
`define CMD_KIND_SWAP   2'd1
`define CMD_KIND_LPM    2'd2
`define CMD_KIND_CRYPTO 2'd3

`define CSR_RX_PKTS     3'd0
`define CSR_TX_PKTS     3'd1
`define CSR_DROP_PKTS   3'd2
`define CSR_ABORT_PKTS  3'd3
`define CSR_BP_CYCLES   3'd4
`define CSR_TCAM_HITS   3'd5
`define CSR_CDC_CMDS    3'd6
`define CSR_STATUS      3'd7

`endif
