#include <core.p4>
#include <v1model.p4>

typedef bit<16> etherType_t;
typedef bit<48> macAddr_t;
typedef bit<32> ip4Addr_t;
typedef bit<9>  port_t;

const etherType_t ETHERTYPE_IPV4 = 0x0800;
const etherType_t ETHERTYPE_VLAN = 0x8100;

#define PROTO_ICMP 8w1
#define PROTO_TCP  8w6
#define PROTO_UDP  8w17

header ethernet_t {
    macAddr_t   dstAddr;
    macAddr_t   srcAddr;
    etherType_t etherType;
}

header vlan_t {
    bit<3>      pcp;
    bit<1>      dei;
    bit<12>     vid;
    etherType_t etherType;
}

header ipv4_t {
    bit<4>    version;
    bit<4>    ihl;
    bit<8>    diffserv;
    bit<16>   totalLen;
    bit<16>   identification;
    bit<3>    flags;
    bit<13>   fragOffset;
    bit<8>    ttl;
    bit<8>    protocol;
    bit<16>   hdrChecksum;
    ip4Addr_t srcAddr;
    ip4Addr_t dstAddr;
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
    vlan_t     vlan;
    ipv4_t     ipv4;
    tcp_t      tcp;
    udp_t      udp;
    icmp_t     icmp;
}

struct metadata_t {
    bit<2>  offload_flags;
    bit<1>  parse_drop;
    bit<1>  dropped;
    bit<1>  l4_valid;
    bit<16> l4_dst_port;
    bit<16> l4_src_port;
}

parser NetCoreParser(packet_in packet,
                     out headers_t hdr,
                     inout metadata_t meta,
                     inout standard_metadata_t standard_metadata) {
    state start {
        meta.offload_flags = 2w0;
        meta.parse_drop = 1w0;
        meta.dropped = 1w0;
        meta.l4_valid = 1w0;
        meta.l4_src_port = 16w0;
        meta.l4_dst_port = 16w0;
        packet.extract(hdr.ethernet);
        transition select(hdr.ethernet.etherType) {
            ETHERTYPE_IPV4: parse_ipv4;
            ETHERTYPE_VLAN: parse_vlan;
            default:        parse_unsupported;
        }
    }
    state parse_vlan {
        packet.extract(hdr.vlan);
        transition select(hdr.vlan.etherType) {
            ETHERTYPE_IPV4: parse_ipv4;
            default:        parse_unsupported;
        }
    }
    state parse_ipv4 {
        packet.extract(hdr.ipv4);
        transition select(hdr.ipv4.version, hdr.ipv4.ihl) {
            (4w4, 4w5): parse_ipv4_l4;
            default:    parse_unsupported;
        }
    }
    state parse_ipv4_l4 {
        transition select(hdr.ipv4.fragOffset, hdr.ipv4.protocol) {
            (13w0, PROTO_TCP):  parse_tcp;
            (13w0, PROTO_UDP):  parse_udp;
            (13w0, PROTO_ICMP): parse_icmp;
            default:            accept;
        }
    }
    state parse_tcp {
        packet.extract(hdr.tcp);
        meta.l4_valid = 1w1;
        meta.l4_src_port = hdr.tcp.srcPort;
        meta.l4_dst_port = hdr.tcp.dstPort;
        transition accept;
    }
    state parse_udp {
        packet.extract(hdr.udp);
        meta.l4_valid = 1w1;
        meta.l4_src_port = hdr.udp.srcPort;
        meta.l4_dst_port = hdr.udp.dstPort;
        transition accept;
    }
    state parse_icmp {
        packet.extract(hdr.icmp);
        transition accept;
    }
    state parse_unsupported {
        meta.parse_drop = 1w1;
        transition accept;
    }
}

control NetCoreVerifyChecksum(inout headers_t hdr,
                              inout metadata_t meta) {
    apply {
        verify_checksum(
            hdr.ipv4.isValid(),
            {
                hdr.ipv4.version,
                hdr.ipv4.ihl,
                hdr.ipv4.diffserv,
                hdr.ipv4.totalLen,
                hdr.ipv4.identification,
                hdr.ipv4.flags,
                hdr.ipv4.fragOffset,
                hdr.ipv4.ttl,
                hdr.ipv4.protocol,
                hdr.ipv4.srcAddr,
                hdr.ipv4.dstAddr
            },
            hdr.ipv4.hdrChecksum,
            HashAlgorithm.csum16
        );
    }
}

bit<16> rfc1624_update(in bit<16> hc, in bit<16> m_old, in bit<16> m_new) {
    bit<32> s = (bit<32>)(~hc) + (bit<32>)(~m_old);
    s = (s & 32w0xFFFF) + (s >> 16);
    s = s + (bit<32>)m_new;
    s = (s & 32w0xFFFF) + (s >> 16);
    s = (s & 32w0xFFFF) + (s >> 16);
    return ~s[15:0];
}

control NetCoreIngress(inout headers_t hdr,
                       inout metadata_t meta,
                       inout standard_metadata_t standard_metadata) {
    action drop_packet() {
        mark_to_drop(standard_metadata);
        meta.dropped = 1w1;
    }

    action acl_pass() {
    }

    action acl_drop() {
        drop_packet();
    }

    action acl_offload(bit<2> offload_mask) {
        meta.offload_flags = meta.offload_flags | offload_mask;
    }

    table acl_filter {
        key = {
            hdr.ipv4.dstAddr:  ternary;
            meta.l4_dst_port:  ternary;
            hdr.ipv4.protocol: ternary;
        }
        actions = {
            acl_pass;
            acl_drop;
            acl_offload;
        }
        size = 64;
        default_action = acl_pass;
    }

    action ipv4_forward(port_t egress_port) {
        macAddr_t src = hdr.ethernet.srcAddr;
        hdr.ethernet.srcAddr = hdr.ethernet.dstAddr;
        hdr.ethernet.dstAddr = src;
        hdr.ipv4.hdrChecksum = rfc1624_update(
            hdr.ipv4.hdrChecksum,
            hdr.ipv4.ttl ++ hdr.ipv4.protocol,
            (hdr.ipv4.ttl - 8w1) ++ hdr.ipv4.protocol);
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
        size = 16;
        default_action = lpm_miss_drop;
    }

    action crypto_offload() {
        meta.offload_flags = meta.offload_flags | 2w1;
    }

    action crypto_none() {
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
        size = 16;
        default_action = crypto_none;
    }

    apply {
        if (meta.parse_drop == 1w1 || !hdr.ipv4.isValid() || standard_metadata.checksum_error != 1w0 || hdr.ipv4.totalLen < 16w20 || hdr.ipv4.ttl <= 8w1) {
            drop_packet();
        } else {
            acl_filter.apply();
            if (meta.dropped == 1w0) {
                ipv4_lpm.apply();
            }
            if (meta.dropped == 1w0 && meta.l4_valid == 1w1) {
                inline_crypto_policy.apply();
            }
        }
    }
}

control NetCoreEgress(inout headers_t hdr,
                      inout metadata_t meta,
                      inout standard_metadata_t standard_metadata) {
    apply {
    }
}

control NetCoreComputeChecksum(inout headers_t hdr,
                               inout metadata_t meta) {
    apply {
    }
}

control NetCoreDeparser(packet_out packet, in headers_t hdr) {
    apply {
        packet.emit(hdr.ethernet);
        packet.emit(hdr.vlan);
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
