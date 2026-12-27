import json
import os
import struct
import sys


def ip_checksum(data):
    if len(data) % 2:
        data += b"\x00"
    s = sum(struct.unpack("!%dH" % (len(data) // 2), data))
    while s >> 16:
        s = (s & 0xFFFF) + (s >> 16)
    return (~s) & 0xFFFF


def rfc1624(hc, m_old, m_new):
    def oc_add(a, b):
        s = a + b
        s = (s & 0xFFFF) + (s >> 16)
        s = (s & 0xFFFF) + (s >> 16)
        return s & 0xFFFF

    s = oc_add((~hc) & 0xFFFF, (~m_old) & 0xFFFF)
    s = oc_add(s, m_new)
    return (~s) & 0xFFFF


def build_frame(dst_mac, src_mac, ethertype, src_ip, dst_ip, ttl, proto,
                sport, dport, ident=0x1234, flags_frag=0x4000, payload_len=20):
    dst_b = bytes.fromhex(dst_mac)
    src_b = bytes.fromhex(src_mac)
    if proto == 6:
        l4_hdr_len = 20
        l4 = struct.pack("!HHIIHHHH", sport, dport, 0, 0, 0x5000, 0x2000, 0, 0)
    elif proto == 17:
        l4_hdr_len = 8
        l4 = struct.pack("!HHHH", sport, dport, 8 + payload_len, 0)
    elif proto == 1:
        l4_hdr_len = 8
        l4 = struct.pack("!BBH", 8, 0, 0) + b"\x00" * 4
    else:
        l4_hdr_len = 0
        l4 = b""
    totlen = 20 + l4_hdr_len + payload_len
    ip_hdr0 = struct.pack("!BBHHHBBH", 0x45, 0, totlen, ident, flags_frag, ttl, proto, 0)
    ip_hdr = ip_hdr0 + bytes(src_ip) + bytes(dst_ip)
    csum = ip_checksum(ip_hdr)
    ip_hdr = ip_hdr0[:10] + struct.pack("!H", csum) + ip_hdr0[12:] + bytes(src_ip) + bytes(dst_ip)
    eth = dst_b + src_b + struct.pack("!H", ethertype)
    payload = bytes((0x40 + i) & 0xFF for i in range(payload_len))
    return eth + ip_hdr + l4 + payload, csum


def expected_after_forward(frame, ttl_old, proto):
    out = bytearray(frame)
    out[0:6], out[6:12] = frame[6:12], frame[0:6]
    hc = struct.unpack("!H", frame[24:26])[0]
    new_hc = rfc1624(hc, (ttl_old << 8) | proto, ((ttl_old - 1) << 8) | proto)
    out[22] = ttl_old - 1
    out[24:26] = struct.pack("!H", new_hc)
    return bytes(out)


def scapy_cross_check(dst_mac, src_mac, src_ip, dst_ip, ttl, proto, sport, dport,
                      ident, flags_frag, payload_len, expected_frame):
    from scapy.layers.inet import ICMP, IP, TCP, UDP
    from scapy.layers.l2 import Ether
    from scapy.packet import Raw

    sip = ".".join(str(x) for x in src_ip)
    dip = ".".join(str(x) for x in dst_ip)
    dm = ":".join(dst_mac[i:i + 2] for i in range(0, 12, 2))
    sm = ":".join(src_mac[i:i + 2] for i in range(0, 12, 2))
    flags_val = (flags_frag >> 13) & 0x7
    frag_val = flags_frag & 0x1FFF
    payload = bytes((0x40 + i) & 0xFF for i in range(payload_len))
    pkt = Ether(dst=dm, src=sm) / IP(src=sip, dst=dip, ttl=ttl, proto=proto,
                                      id=ident, flags=flags_val, frag=frag_val)
    if proto == 6:
        pkt = pkt / TCP(sport=sport, dport=dport, seq=0, ack=0, dataofs=5, flags=0, window=0x2000, chksum=0) / Raw(load=payload)
    elif proto == 17:
        pkt = pkt / UDP(sport=sport, dport=dport, chksum=0) / Raw(load=payload)
    elif proto == 1:
        pkt = pkt / ICMP(type=8, code=0, chksum=0, id=0, seq=0) / Raw(load=payload)
    else:
        pkt = pkt / Raw(load=payload)
    scapy_bytes = bytes(pkt)
    return scapy_bytes == expected_frame


CASES = [
    ("T1_plain_tcp", (10, 0, 0, 5), 1234, 6, 64, 1111, 0x4000, 20),
    ("T2_anomaly", (10, 0, 0, 1), 80, 6, 64, 2222, 0x4000, 20),
    ("T11_full_inline", (10, 0, 0, 7), 8080, 6, 64, 2222, 0x4000, 20),
    ("T4_ttl1_drop", (10, 0, 0, 1), 80, 6, 1, 2222, 0x4000, 20),
    ("T_icmp", (10, 0, 0, 6), 0, 1, 64, 0, 0x4000, 20),
    ("T_udp_mtu_1514", (10, 0, 0, 5), 53, 17, 64, 5300, 0x4000, 1472),
    ("T_ipv4_frag", (10, 0, 0, 7), 8080, 6, 64, 2222, 0x00B9, 20),
]


def main():
    scapy_ok = False
    scapy_ver = None
    try:
        import scapy

        scapy_ok = True
        scapy_ver = scapy.__version__
    except Exception:
        scapy_ok = False

    vectors = []
    errors = 0
    for name, dst_ip, dport, proto, ttl, sport, flags_frag, plen in CASES:
        frame, csum = build_frame("001122334455", "66778899AABB", 0x0800,
                                  (10, 0, 0, 1), dst_ip, ttl, proto, sport, dport,
                                  ident=0x1234, flags_frag=flags_frag, payload_len=plen)
        rec = {
            "name": name,
            "frame_hex": frame.hex(),
            "len_bytes": len(frame),
            "ip_checksum_in": "0x%04X" % csum,
            "hdrChecksum_wire_bytes24_25": frame[24:26].hex(),
        }
        if scapy_ok:
            match_scapy = scapy_cross_check("001122334455", "66778899AABB",
                                            (10, 0, 0, 1), dst_ip, ttl, proto,
                                            sport, dport, 0x1234, flags_frag, plen, frame)
            rec["scapy_exact_match"] = match_scapy
            if not match_scapy:
                errors += 1
        if ttl > 1:
            fwd = expected_after_forward(frame, ttl, proto)
            hdr = bytearray(fwd[14:34])
            hdr[10:12] = b"\x00\x00"
            full = ip_checksum(bytes(hdr))
            out_cs = struct.unpack("!H", fwd[24:26])[0]
            match_full = (out_cs == full)
            rec["expected_csum_after_ttl_dec"] = "0x%04X" % out_cs
            rec["full_recompute_csum"] = "0x%04X" % full
            rec["rfc1624_matches_full"] = match_full
            rec["expected_forward_hex"] = fwd.hex()
            if not match_full:
                errors += 1
        vectors.append(rec)
        print("%-18s len=%4d csum_in=%s %s scapy=%s" % (
            name, len(frame), rec["ip_checksum_in"],
            ("csum_out=%s match_full=%s" % (rec.get("expected_csum_after_ttl_dec"),
                                            rec.get("rfc1624_matches_full")))
            if ttl > 1 else "(dropped: TTL=1)",
            rec.get("scapy_exact_match", "SKIPPED")))

    edges = []
    for hc in (0xFEFF, 0xFFFF, 0x0000):
        got = rfc1624(hc, 0x4006, 0x3F06)
        edges.append({"old_csum": "0x%04X" % hc, "new_csum": "0x%04X" % got})
        print("T8 edge old=0x%04X new=0x%04X" % (hc, got))

    out = {
        "cases": vectors,
        "rfc1624_edges": edges,
        "scapy_available": scapy_ok,
        "scapy_version": scapy_ver,
        "errors": errors,
    }
    if scapy_ok:
        print("scapy: installed (%s)" % scapy_ver)
    else:
        print("scapy: SKIPPED (tool not installed)")
    os.makedirs("build", exist_ok=True)
    with open(os.path.join("build", "test_vectors.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
    print("wrote build/test_vectors.json (errors=%d)" % errors)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
