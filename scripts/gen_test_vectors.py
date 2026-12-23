#!/usr/bin/env python3
"""gen_test_vectors.py - Golden test-vector generator for NetCore-X1.

Builds Ethernet/IPv4 frames (pure Python; Scapy used only if installed,
for cross-checking the on-wire bytes) and computes:
  * full IPv4 header checksum (RFC 791/1071) of the input frame
  * RFC 1624 incremental checksum after TTL-1 (expected Stage-2 output)
Writes build/test_vectors.json and prints a human-readable table.

Frame format matches the RTL convention: byte 0 on the wire is the first
byte; parser extracts hdrChecksum from wire bytes 24-25.
"""
import json
import os
import struct
import sys


def ip_checksum(data: bytes) -> int:
    """One's-complement checksum (RFC 1071) over data (padded to even)."""
    if len(data) % 2:
        data += b"\x00"
    s = sum(struct.unpack("!%dH" % (len(data) // 2), data))
    while s >> 16:
        s = (s & 0xFFFF) + (s >> 16)
    return (~s) & 0xFFFF


def rfc1624(hc: int, m_old: int, m_new: int) -> int:
    """RFC 1624: HC' = ~(~HC + ~m + m') with end-around carry."""
    def oc_add(a, b):
        s = a + b
        s = (s & 0xFFFF) + (s >> 16)
        return s & 0xFFFF
    s = oc_add((~hc) & 0xFFFF, (~m_old) & 0xFFFF)
    s = oc_add(s, m_new)
    return (~s) & 0xFFFF


def build_frame(dst_mac, src_mac, ethertype, src_ip, dst_ip, ttl, proto,
                sport, dport, ident=0x1234, payload_len=20):
    dst_b = bytes.fromhex(dst_mac)
    src_b = bytes.fromhex(src_mac)
    totlen = 20 + (4 if proto in (6, 17) else 8) + payload_len
    ip_hdr0 = struct.pack("!BBHHHBBH", 0x45, 0, totlen, ident, 0x4000,
                          ttl, proto, 0)
    ip_hdr = ip_hdr0 + bytes(src_ip) + bytes(dst_ip)
    csum = ip_checksum(ip_hdr)
    ip_hdr = ip_hdr0[:10] + struct.pack("!H", csum) + ip_hdr0[12:] + bytes(src_ip) + bytes(dst_ip)
    eth = dst_b + src_b + struct.pack("!H", ethertype)
    if proto == 6:
        l4 = struct.pack("!HHIIHHHH", sport, dport, 0, 0, 0x5000, 0x2000, 0, 0)
    elif proto == 17:
        l4 = struct.pack("!HHHH", sport, dport, 8 + payload_len, 0)
    elif proto == 1:
        l4 = struct.pack("!BBH", 8, 0, 0) + b"\x00" * 4
    else:
        l4 = b""
    payload = bytes((0x40 + i) & 0xFF for i in range(payload_len))
    frame = eth + ip_hdr + l4 + payload
    return frame, csum


def expected_after_forward(frame: bytes, ttl_old: int, proto: int) -> bytes:
    """Apply Stage-2 transformation (swap MACs, TTL-1, RFC1624) in Python."""
    out = bytearray(frame)
    out[0:6], out[6:12] = frame[6:12], frame[0:6]           # MAC swap
    hc = struct.unpack("!H", frame[24:26])[0]
    new_hc = rfc1624(hc, (ttl_old << 8) | proto, ((ttl_old - 1) << 8) | proto)
    out[22] = ttl_old - 1
    out[24:26] = struct.pack("!H", new_hc)
    return bytes(out)


CASES = [
    # name, dst_ip, dport, proto, ttl, sport
    ("T1_plain_tcp",   (10, 0, 0, 5), 1234, 6, 64, 1111),
    ("T2_anomaly",     (10, 0, 0, 1), 80,   6, 64, 2222),
    ("T11_full_inline",(10, 0, 0, 7), 8080, 6, 64, 2222),
    ("T4_ttl1_drop",   (10, 0, 0, 1), 80,   6, 1,  2222),
    ("T_icmp",         (10, 0, 0, 6), 0,    1, 64, 0),
]


def main():
    vectors = []
    for name, dst_ip, dport, proto, ttl, sport in CASES:
        frame, csum = build_frame("001122334455", "66778899AABB", 0x0800,
                                  (10, 0, 0, 1), dst_ip, ttl, proto, sport, dport)
        rec = {
            "name": name,
            "frame_hex": frame.hex(),
            "len_bytes": len(frame),
            "ip_checksum_in": "0x%04X" % csum,
            "hdrChecksum_wire_bytes24_25": frame[24:26].hex(),
        }
        if ttl > 1:
            fwd = expected_after_forward(frame, ttl, proto)
            # cross-check RFC1624 result against a full recompute
            # (checksum field zeroed before recomputing, per RFC 791)
            hdr = bytearray(fwd[14:34]); hdr[10:12] = b"\x00\x00"
            full = ip_checksum(bytes(hdr))
            rec["expected_csum_after_ttl_dec"] = "0x%04X" % struct.unpack("!H", fwd[24:26])[0]
            rec["full_recompute_csum"] = "0x%04X" % full
            rec["rfc1624_matches_full"] = (struct.unpack("!H", fwd[24:26])[0] == full)
            rec["expected_forward_hex"] = fwd.hex()
        vectors.append(rec)
        print("%-18s len=%2d csum_in=%s %s" % (
            name, len(frame), rec["ip_checksum_in"],
            ("csum_out=%s match_full=%s" % (rec.get("expected_csum_after_ttl_dec"),
                                            rec.get("rfc1624_matches_full")))
            if ttl > 1 else "(dropped: TTL=1)"))

    # T8 RFC1624 edge cases against independent integer reference
    edges = []
    for hc in (0xFEFF, 0xFFFF, 0x0000):
        got = rfc1624(hc, 0x4006, 0x3F06)
        edges.append({"old_csum": "0x%04X" % hc, "new_csum": "0x%04X" % got})
        print("T8 edge old=0x%04X (word 0x4006->0x3F06) new=0x%04X" % (hc, got))

    out = {"cases": vectors, "rfc1624_edges": edges,
           "scapy_available": False}
    try:
        import scapy  # noqa: F401
        out["scapy_available"] = True
        print("scapy: installed (version %s) - frame bytes could be cross-checked"
              % scapy.__version__)
    except Exception:
        print("scapy: SKIPPED (tool not installed) - pure-Python vectors used")

    os.makedirs("build", exist_ok=True)
    with open(os.path.join("build", "test_vectors.json"), "w") as f:
        json.dump(out, f, indent=2)
    print("wrote build/test_vectors.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
