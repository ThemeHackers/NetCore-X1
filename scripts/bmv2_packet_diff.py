import json
import os
import struct
import subprocess
import sys
import time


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
                sport, dport, ident=0x1234, flags_frag=0x4000, payload_len=20,
                corrupt_csum=False, vlan_tci=None, qinq_outer=None):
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
    if corrupt_csum:
        csum ^= 0x0001
    ip_hdr = ip_hdr0[:10] + struct.pack("!H", csum) + ip_hdr0[12:] + bytes(src_ip) + bytes(dst_ip)
    if qinq_outer == 0x8100:
        tci = vlan_tci if vlan_tci is not None else 0x0064
        eth = dst_b + src_b + struct.pack("!HHHHH", 0x8100, tci, 0x8100, 0x0001, ethertype)
    elif qinq_outer is not None:
        tci = vlan_tci if vlan_tci is not None else 0x0064
        eth = dst_b + src_b + struct.pack("!HHH", qinq_outer, tci, ethertype)
    elif vlan_tci is not None:
        eth = dst_b + src_b + struct.pack("!HHH", 0x8100, vlan_tci, ethertype)
    else:
        eth = dst_b + src_b + struct.pack("!H", ethertype)
    payload = bytes((0x40 + i) & 0xFF for i in range(payload_len))
    return eth + ip_hdr + l4 + payload


def expected_after_forward(frame, ttl_old, proto, has_vlan=False):
    out = bytearray(frame)
    out[0:6], out[6:12] = frame[6:12], frame[0:6]
    ip_off = 18 if has_vlan else 14
    ttl_off = ip_off + 8
    csum_off = ip_off + 10
    hc = struct.unpack("!H", frame[csum_off:csum_off + 2])[0]
    new_hc = rfc1624(hc, (ttl_old << 8) | proto, ((ttl_old - 1) << 8) | proto)
    out[ttl_off] = ttl_old - 1
    out[csum_off:csum_off + 2] = struct.pack("!H", new_hc)
    return bytes(out)


def main():
    from scapy.utils import RawPcapReader, RawPcapWriter

    repo_root = os.path.abspath(".")
    bmv2_dir = os.path.join(repo_root, "build", "bmv2")
    os.makedirs(bmv2_dir, exist_ok=True)
    for name in os.listdir(bmv2_dir):
        if name.endswith(".pcap") or name.endswith(".log") or name.endswith(".log.txt"):
            os.remove(os.path.join(bmv2_dir, name))

    cases = [
        ("T1_plain_tcp", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 6, 1111, 1234), True, 64, 6, "0x0", False),
        ("T2_anomaly", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 1), 64, 6, 2222, 80), True, 64, 6, "0x2", False),
        ("T2b_crypto", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 1), 64, 6, 2222, 443), True, 64, 6, "0x1", False),
        ("T11_full_inline", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 7), 64, 6, 2222, 8080), True, 64, 6, "0x3", False),
        ("T4_ttl1_drop", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 1), 1, 6, 2222, 80), False, 1, 6, None, False),
        ("T10_lpm_miss", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (192, 168, 1, 1), 64, 6, 2222, 80), False, 64, 6, None, False),
        ("T5_arp_drop", build_frame("001122334455", "66778899AABB", 0x0806, (10, 0, 0, 1), (10, 0, 0, 2), 64, 6, 1, 2), False, 64, 6, None, False),
        ("T_icmp", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 6), 64, 1, 0, 0), True, 64, 1, "0x0", False),
        ("T_udp_mtu_1514", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 17, 5300, 53, payload_len=1472), True, 64, 17, "0x0", False),
        ("T_ipv4_frag", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 7), 64, 6, 2222, 8080, flags_frag=0x00B9), True, 64, 6, "0x0", False),
        ("T_bad_csum", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 6, 1111, 1234, corrupt_csum=True), False, 64, 6, None, False),
        ("VLAN1_8021q_tcp", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 6, 1111, 1234, vlan_tci=0x0064), True, 64, 6, "0x0", True),
        ("VLAN2_8021q_full", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 7), 64, 6, 2222, 8080, vlan_tci=0x2123), True, 64, 6, "0x3", True),
        ("VLAN3_qinq_8100", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 6, 1111, 1234, vlan_tci=0x0064, qinq_outer=0x8100), False, 64, 6, None, False),
        ("VLAN4_qinq_88a8", build_frame("001122334455", "66778899AABB", 0x0800, (10, 0, 0, 1), (10, 0, 0, 5), 64, 6, 1111, 1234, vlan_tci=0x0064, qinq_outer=0x88A8), False, 64, 6, None, False),
        ("VLAN5_arp_drop", build_frame("001122334455", "66778899AABB", 0x0806, (10, 0, 0, 1), (10, 0, 0, 2), 64, 6, 1, 2, vlan_tci=0x0064), False, 64, 6, None, False),
    ]

    in_pcap = os.path.join(bmv2_dir, "0_in.pcap")
    out_pcap = os.path.join(bmv2_dir, "7_out.pcap")
    writer = RawPcapWriter(in_pcap, linktype=1)
    writer._write_header(None)
    for _, raw, _, _, _, _, _ in cases:
        writer._write_packet(raw)
    writer.close()

    in7_pcap = os.path.join(bmv2_dir, "7_in.pcap")
    w7 = RawPcapWriter(in7_pcap, linktype=1)
    w7._write_header(None)
    w7.close()

    json_path = os.path.join(repo_root, "build", "p4", "netcore_x1.json")
    rules_path = os.path.join(repo_root, "p4", "rules_bmv2.txt")
    log_path = os.path.join(bmv2_dir, "sw.log")
    log_file_actual = log_path + ".txt"

    proc = subprocess.Popen(
        [
            "simple_switch",
            "--use-files", "2",
            "--thrift-port", "9090",
            "--log-file", log_path,
            "--log-flush",
            "-i", "0@0",
            "-i", "7@7",
            json_path,
        ],
        cwd=bmv2_dir,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    try:
        import socket
        ready = False
        for _ in range(40):
            if proc.poll() is not None:
                break
            try:
                with socket.create_connection(("127.0.0.1", 9090), timeout=0.2):
                    ready = True
                    break
            except OSError:
                time.sleep(0.1)
        cli_ok = False
        cli_out = ""
        if ready:
            with open(rules_path, "r", encoding="utf-8") as rf:
                rules_text = rf.read()
            r_cli = subprocess.run(
                ["simple_switch_CLI", "--thrift-port", "9090"],
                input=rules_text,
                capture_output=True,
                text=True,
            )
            cli_out = (r_cli.stdout or "") + (r_cli.stderr or "")
            cli_ok = (r_cli.returncode == 0 and "Invalid" not in cli_out and "Error" not in cli_out and "Could not connect" not in cli_out)
        if not cli_ok:
            print("FAIL: simple_switch_CLI rule load failed")
            print("CLI:", cli_out)
            if proc.poll() is not None:
                so, se = proc.communicate()
                print("SW_RC:", proc.returncode)
                print("SW_OUT:", so)
                print("SW_ERR:", se)
            return 1
        print("PASS: simple_switch_CLI loaded p4/rules_bmv2.txt cleanly")
        time.sleep(3.5)
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()

    if not os.path.exists(out_pcap):
        print("FAIL: BMv2 did not produce 7_out.pcap")
        if os.path.exists(log_file_actual):
            with open(log_file_actual, "r", encoding="utf-8") as lf:
                print(lf.read()[-2000:])
        return 1

    got_frames = [bytes(pkt_data) for pkt_data, _ in RawPcapReader(out_pcap)]
    expected_cases = [c for c in cases if c[2]]
    errors = 0
    if len(got_frames) != len(expected_cases):
        print("FAIL: expected %d forwarded packets, got %d" % (len(expected_cases), len(got_frames)))
        errors += 1
    else:
        print("PASS: BMv2 forwarded exact count %d (all %d drop cases suppressed)" % (
            len(got_frames), len(cases) - len(expected_cases)))
        for (name, raw, _, ttl_old, proto, _, has_vlan), got in zip(expected_cases, got_frames):
            exp = expected_after_forward(raw, ttl_old, proto, has_vlan=has_vlan)
            if got == exp:
                print("PASS: BMv2 byte-exact %s (len=%d)" % (name, len(got)))
            else:
                print("FAIL: BMv2 mismatch %s (exp_len=%d got_len=%d)" % (name, len(exp), len(got)))
                errors += 1

    log_txt = ""
    if os.path.exists(log_file_actual):
        with open(log_file_actual, "r", encoding="utf-8") as lf:
            log_txt = lf.read()
    with open(os.path.join(bmv2_dir, "bmv2_summary.json"), "w", encoding="utf-8") as sf:
        json.dump({
            "cases_total": len(cases),
            "expected_forwarded": len(expected_cases),
            "got_forwarded": len(got_frames),
            "errors": errors,
        }, sf, indent=2)
    if "offload_flags = 0x2" in log_txt or "0x02" in log_txt or "meta.offload_flags" in log_txt:
        print("INFO:BMv2 log recorded offload_flags transitions")
    for line in log_txt.splitlines():
        if "offload_flags" in line and ("=" in line or "0x" in line):
            print("  LOG:", line.strip()[:120])
    print("BMv2 DIFF: %s (errors=%d)" % ("ALL PASS" if errors == 0 else "FAIL", errors))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
