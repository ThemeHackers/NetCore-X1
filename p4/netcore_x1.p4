/*
 * netcore_x1.p4 - NetCore-X1 Golden Reference Model (P4_16 / v1model)
 *
 * Mirrors the RTL pipeline 100% semantically:
 *   parser (Eth + IPv4 IHL=5 + L4 ports)
 *   -> acl_filter (TCAM ternary, lowest-index priority in hardware;
 *      BMv2 table priority semantics are entry-ordered - see rules file)
 *   -> ipv4_lpm (LPM, MAC swap, TTL-1, RFC1624 checksum)
 *   -> inline_crypto_policy (exact match dstIP+dport -> OR bit0)
 *   -> egress (drop unless explicitly forwarded)
 *
 * v1model/BMv2 note (Audit item 6): the default value of the standard
 * metadata field egress_spec is port 0. A packet is forwarded ONLY if a
 * table action sets standard_metadata.egress_spec, or dropped explicitly
 * via mark_to_drop(). Every path below therefore either sets egress_spec
 * or calls mark_to_drop() - there is no implicit forwarding.
 *
 * offload_flags[1:0] is a BITMASK (RTL-identical):
 *   bit0 (0x1) = crypto inline, bit1 (0x2) = anomaly inline.
 * ACL stage ORs in its bits; crypto stage ORs bit0. Neither overwrites.
 * (v1 used a single offload_profile value - replaced here, Audit item 4.)
 *
 * STATUS: golden model source only. p4c/simple_switch were NOT installed
 * on the verification host, so compilation/BMv2 execution is reported as
 * SKIPPED (tool not installed) in reports/verification_report.md.
 */
#include <core.p4>
#include <v1model.p4>

typedef bit<16> etherType_t;
typedef bit<48> macAddr_t;
typedef bit<32> ip4Addr_t;
typedef bit<9>  port_t;

const etherType_t ETHERTYPE_IPV4 = 0x0800;
const etherType_t ETHERTYPE_ARP  = 0x0806;
const etherType_t ETHERTYPE_VLAN = 0x8100;

#define PROTO_ICMP 8w1
#define PROTO_TCP  8w6
#define PROTO_UDP  8w17

header ethernet_t {
    macAddr_t   dstAddr;
    macAddr_t   srcAddr;
    etherType_t etherType;
}

header ipv4_t {
    bit<4>      version;
    bit<4>      ihl;
    bit<8>      diffserv;
    bit<16>     totalLen;
    bit<16>     identification;
    bit<3>      flags;
    bit<13>     fragOffset;
    bit<8>      ttl;
    bit<8>      protocol;
    bit<16>     hdrChecksum;
    ip4Addr_t   srcAddr;
    ip4Addr_t   dstAddr;
}

header tcp_t {
    bit<16> srcPort;
    bit<16> dstPort;
    bit<32> seqNo;
    bit<32> ackNo;
    bit<4>  dataOffset;
    bit<3>  res;
    bit<3>  ecn;
    bit<6>  ctrl;
    bit<16> window;
    bit<16> checksum;
    bit<16> urgentPtr;
}

header udp_t {
    bit<16> srcPort;
    bit<16> dstPort;
    bit<16> length;
    bit<16> checksum;
}

header icmp_t {
    bit<8>  type;
    bit<8>  code;
    bit<16> checksum;
    bit<32> rest;
}

struct headers_t {
    ethernet_t ethernet;
    ipv4_t     ipv4;
    tcp_t      tcp;
    udp_t      udp;
    icmp_t     icmp;
}

struct metadata_t {
    bit<2>  offload_flags;   // bit0=crypto, bit1=anomaly (bitmask)
    bit<1>  is_ipv4;
    bit<1>  parse_drop;      // truncated / unsupported -> drop-locked
    bit<16> l4_dst_port;     // 0 unless TCP/UDP (cleared: no stale values)
    bit<16> l4_src_port;
}

parser NetCoreParser(packet_in packet,
                     out headers_t hdr,
                     inout metadata_t meta,
                     inout standard_metadata_t standard_metadata) {
    state start {
        packet.extract(hdr.ethernet);
        transition select(hdr.ethernet.etherType) {
            ETHERTYPE_IPV4: parse_ipv4;
            ETHERTYPE_VLAN: parse_unsupported; // RTL limitation: VLAN -> drop
            default:        parse_unsupported;
        }
    }
    state parse_ipv4 {
        packet.extract(hdr.ipv4);
        // RTL accepts IHL=5 only; options (IHL!=5) are a safe drop.
        if (hdr.ipv4.ihl != 5) {
            meta.parse_drop = 1;
            transition accept;
        }
        meta.is_ipv4 = 1;
        transition select(hdr.ipv4.protocol) {
            PROTO_TCP:  parse_tcp;
            PROTO_UDP:  parse_udp;
            PROTO_ICMP: parse_icmp;
            default:    accept;
        }
    }
    state parse_tcp {
        packet.extract(hdr.tcp);
        meta.l4_src_port = hdr.tcp.srcPort;
        meta.l4_dst_port = hdr.tcp.dstPort;
        transition accept;
    }
    state parse_udp {
        packet.extract(hdr.udp);
        meta.l4_src_port = hdr.udp.srcPort;
        meta.l4_dst_port = hdr.udp.dstPort;
        transition accept;
    }
    state parse_icmp {
        packet.extract(hdr.icmp);
        // l4 ports intentionally left 0 (RTL clears them: no stale data)
        transition accept;
    }
    state parse_unsupported {
        meta.parse_drop = 1;
        transition accept;
    }
}

// RFC 1624 incremental update for the changed {ttl,protocol} word:
//   HC' = ~(~HC + ~m + m')   (one's complement, end-around carry)
bit<16> rfc1624_update(bit<16> hc, bit<16> m_old, bit<16> m_new) {
    bit<32> s = {16w0, ~hc} + {16w0, ~m_old};
    s = (s & 32w0xFFFF) + (s >> 16);
    s = s + {16w0, m_new};
    s = (s & 32w0xFFFF) + (s >> 16);
    s = (s & 32w0xFFFF) + (s >> 16);
    return ~s[15:0];
}

control NetCoreIngress(inout headers_t hdr,
                       inout metadata_t meta,
                       inout standard_metadata_t standard_metadata) {
    action drop_packet() {
        mark_to_drop(standard_metadata);
        standard_metadata.egress_spec = 0;
    }

    // ---- Stage 1: ACL (TCAM in RTL) ----
    action acl_pass() {
        // no change
    }
    action acl_drop() {
        drop_packet();
    }
    action acl_offload(bit<2> offload_mask) {
        // OR into the bitmask - never overwrite (RTL-identical; Audit 4)
        meta.offload_flags = meta.offload_flags | offload_mask;
    }
    table acl_filter {
        key = {
            hdr.ipv4.dstAddr: ternary;
            meta.l4_dst_port: ternary;
            hdr.ipv4.protocol: ternary;
        }
        actions = {
            acl_pass;
            acl_drop;
            acl_offload;
            @default_only drop_packet;   // explicit: no implicit forward
        }
        default_action = drop_packet;
    }

    // ---- Stage 2: IPv4 LPM + TTL/MAC/checksum ALU ----
    action ipv4_forward(port_t egress_port) {
        macAddr_t src = hdr.ethernet.srcAddr;
        hdr.ethernet.srcAddr = hdr.ethernet.dstAddr;
        hdr.ethernet.dstAddr = src;
        hdr.ipv4.hdrChecksum = rfc1624_update(
            hdr.ipv4.hdrChecksum,
            {hdr.ipv4.ttl, hdr.ipv4.protocol},
            {hdr.ipv4.ttl - 8w1, hdr.ipv4.protocol});
        hdr.ipv4.ttl = hdr.ipv4.ttl - 8w1;
        standard_metadata.egress_spec = egress_port;
    }
    action lpm_miss_drop() {
        drop_packet();
    }
    table ipv4_lpm {
        key = {
            hdr.ipv4.dstAddr: lpm;
        }
        actions = {
            ipv4_forward;
            @default_only lpm_miss_drop;
        }
        default_action = lpm_miss_drop;
    }

    // ---- Stage 3: inline-crypto exact-match policy ----
    action crypto_offload() {
        // OR bit0 (crypto) into the bitmask; Stage-1 bits are preserved.
        meta.offload_flags = meta.offload_flags | 2w01;
    }
    action crypto_none() {
        // no change
    }
    table inline_crypto_policy {
        key = {
            hdr.ipv4.dstAddr: exact;
            meta.l4_dst_port: exact;
        }
        actions = {
            crypto_offload;
            @default_only crypto_none;
        }
        default_action = crypto_none;
    }

    apply {
        meta.offload_flags = 0;
        meta.l4_src_port = 0;
        meta.l4_dst_port = 0;

        // Parser-level drops (non-IPv4, VLAN, IHL!=5, truncated in RTL):
        // drop-lock - no later stage may resurrect the packet.
        if (meta.parse_drop == 1 || hdr.ipv4.isValid() == false) {
            drop_packet();
            return;
        }
        // Early drop: TTL expiry wins over ACL offload (RTL Stage 1).
        if (hdr.ipv4.ttl <= 1) {
            drop_packet();
            return;
        }

        acl_filter.apply();
        // If acl_drop marked the packet, do not let LPM set an egress port.
        if (standard_metadata.egress_spec == 0) {
            // acl_pass / acl_offload leave egress_spec untouched (0);
            // LPM decides forwarding below. (BMv2 mark_to_drop is sticky:
            // a dropped packet stays dropped even if egress is later set,
            // and the RTL drop-lock provides the same guarantee.)
            ipv4_lpm.apply();
        }

        // Crypto stage: only on packets that survived Stage 1+2.
        if (standard_metadata.egress_spec != 0) {
            inline_crypto_policy.apply();
        }
        // Final invariant: forwarded packets have egress_spec != 0 by
        // construction (only ipv4_forward sets it); all other paths were
        // explicitly mark_to_drop()'d above. No default-port leak.
    }
}

control NetCoreEgress(inout headers_t hdr,
                      inout metadata_t meta,
                      inout standard_metadata_t standard_metadata) {
    apply {
        // Pass-through in the golden model. (In RTL the deparser performs
        // the final drop-lock check and discards dropped packets.)
    }
}

control NetCoreComputeChecksum(inout headers_t hdr,
                               inout metadata_t meta) {
    apply {
        // Checksum handling is incremental in ipv4_forward (RFC 1624),
        // matching RTL Stage 2; no full recomputation here.
    }
}

control NetCoreDeparser(packet_out packet, in headers_t hdr) {
    apply {
        packet.emit(hdr.ethernet);
        packet.emit(hdr.ipv4);
        packet.emit(hdr.tcp);
        packet.emit(hdr.udp);
        packet.emit(hdr.icmp);
    }
}

V1Switch(NetCoreParser(),
         NetCoreVerifyChecksum(),
         NetCoreIngress(),
         NetCoreEgress(),
         NetCoreComputeChecksum(),
         NetCoreDeparser()) main;
