import os
import shutil
import subprocess
import sys

TARGETS = [
    ("formal_parser_512b", ["rtl/netcore_parser_512b.v", "formal/formal_parser_512b.v"], 4),
    ("formal_lpm_mask", ["rtl/lpm_ipv4_lookup.v", "formal/formal_lpm_mask.v"], 7),
    ("formal_pkt_buffer", ["rtl/pkt_buffer_ctrl.v", "formal/formal_pkt_buffer.v"], 20),
    ("formal_stage1_acl", ["rtl/netcore_ma_stage1_acl.v", "formal/formal_stage1_acl.v"], 10),
    ("formal_stage2_lpm", ["rtl/netcore_ma_stage2_lpm.v", "formal/formal_stage2_lpm.v"], 8),
    ("formal_cdc_fifo", ["rtl/cdc_async_fifo.v", "formal/formal_cdc_fifo.v"], 20),
    ("formal_rst_sync", ["rtl/rst_sync.v", "formal/formal_rst_sync.v"], 12),
]


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(repo_root)
    yosys = shutil.which("yosys")
    smtbmc = shutil.which("yosys-smtbmc")
    z3 = shutil.which("z3")
    print("yosys:        %s" % (yosys or "MISSING"))
    print("yosys-smtbmc: %s" % (smtbmc or "MISSING"))
    print("z3:           %s" % (z3 or "MISSING"))
    if not yosys or not smtbmc or not z3:
        print("FORMAL CHECK: SKIPPED (tool not installed)")
        return 0

    os.makedirs("build/formal", exist_ok=True)
    failures = 0
    for top, files, depth in TARGETS:
        print("== formal %s (depth=%d) ==" % (top, depth))
        ys_path = os.path.join("build", "formal", "%s.ys" % top)
        smt_path = os.path.join("build", "formal", "%s.smt2" % top)
        with open(ys_path, "w", encoding="ascii") as f:
            f.write("read_verilog -formal -Irtl %s\n" % " ".join(files))
            f.write("prep -top %s\n" % top)
            f.write("async2sync\n")
            f.write("flatten\n")
            f.write("opt -fast\n")
            f.write("dffunmap\n")
            f.write("write_smt2 -wires %s\n" % smt_path)
        r1 = subprocess.run([yosys, "-q", "-s", ys_path], capture_output=True, text=True)
        if r1.returncode != 0:
            print("FAIL: yosys prep %s" % top)
            print(r1.stdout)
            print(r1.stderr)
            failures += 1
            continue
        try:
            r2 = subprocess.run([smtbmc, "-s", "z3", "--unroll", "-t", str(depth), smt_path],
                                capture_output=True, text=True, timeout=90)
        except subprocess.TimeoutExpired:
            print("FAIL: smtbmc timeout %s" % top)
            failures += 1
            continue
        lines = [ln for ln in (r2.stdout or "").splitlines() if "Status:" in ln or "Assert" in ln or "Checking" in ln]
        for ln in lines[-6:]:
            print(" ", ln)
        if r2.returncode != 0:
            print("FAIL: smtbmc %s" % top)
            print(r2.stdout[-1500:])
            print(r2.stderr[-1000:])
            failures += 1
        else:
            print("PASS: %s (BMC depth=%d)" % (top, depth))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
