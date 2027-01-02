import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import time

TARGETS = [
    ("formal_parser_512b", ["rtl/netcore_parser_512b.v", "formal/formal_parser_512b.v"], 4, False, 4),
    ("formal_lpm_mask", ["rtl/lpm_ipv4_lookup.v", "formal/formal_lpm_mask.v"], 7, False, 0),
    ("formal_pkt_buffer", ["rtl/pkt_buffer_ctrl.v", "formal/formal_pkt_buffer.v"], 8, False, 12),
    ("formal_stage1_acl", ["rtl/netcore_ma_stage1_acl.v", "formal/formal_stage1_acl.v"], 10, False, 0),
    ("formal_stage2_lpm", ["rtl/netcore_ma_stage2_lpm.v", "formal/formal_stage2_lpm.v"], 8, False, 0),
    ("formal_tcam_acl", ["rtl/tcam_acl_lookup.v", "formal/formal_tcam_acl.v"], 6, False, 6),
    ("formal_deparser", ["rtl/netcore_deparser_512b.v", "formal/formal_deparser.v"], 6, False, 0),
    ("formal_cdc_fifo", ["rtl/cdc_async_fifo.v", "formal/formal_cdc_fifo.v"], 12, True, 0),
    ("formal_rst_sync", ["rtl/rst_sync.v", "formal/formal_rst_sync.v"], 12, False, 0),
]


def pick_solver(requested):
    if requested == "bitwuzla":
        return "bitwuzla" if shutil.which("bitwuzla") else None
    if requested == "z3":
        return "z3" if shutil.which("z3") else None
    if shutil.which("bitwuzla"):
        return "bitwuzla"
    if shutil.which("z3"):
        return "z3"
    return None


def prep_smt2(yosys, top, files, multiclock):
    ys_path = os.path.join("build", "formal", "%s.ys" % top)
    smt_path = os.path.join("build", "formal", "%s.smt2" % top)
    with open(ys_path, "w", encoding="ascii") as f:
        f.write("read_verilog -formal -Irtl %s\n" % " ".join(files))
        f.write("prep -top %s\n" % top)
        if multiclock:
            f.write("clk2fflogic\n")
        else:
            f.write("async2sync\n")
        f.write("flatten\n")
        f.write("opt -fast\n")
        f.write("dffunmap\n")
        f.write("write_smt2 -wires %s\n" % smt_path)
    r1 = subprocess.run([yosys, "-q", "-s", ys_path], capture_output=True, text=True)
    return smt_path, r1


def run_smtbmc(smtbmc, solver, mode, depth, smt_path, timeout_s):
    cmd = [smtbmc, "-s", solver]
    if mode == "cover":
        cmd.append("-c")
    cmd.extend(["--unroll", "-t", str(depth), smt_path])
    t0 = time.monotonic()
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True)
    try:
        out, err = proc.communicate(timeout=timeout_s)
        res = subprocess.CompletedProcess(cmd, proc.returncode, out, err)
        return res, time.monotonic() - t0, False
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        proc.communicate()
        return None, time.monotonic() - t0, True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=["bmc", "cover", "all"], default="bmc")
    parser.add_argument("--solver", choices=["auto", "z3", "bitwuzla"], default="auto")
    parser.add_argument("--timeout", type=int, default=90)
    parser.add_argument("--json", dest="json_path", default="build/formal/formal_summary.json")
    parser.add_argument("--target", action="append", default=[])
    args = parser.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(repo_root)
    yosys = shutil.which("yosys")
    smtbmc = shutil.which("yosys-smtbmc")
    solver = pick_solver(args.solver)
    solver_path = shutil.which(solver) if solver else None
    print("yosys:        %s" % (yosys or "MISSING"))
    print("yosys-smtbmc: %s" % (smtbmc or "MISSING"))
    print("solver:       %s (%s)" % (solver or "MISSING", solver_path or "MISSING"))
    if not yosys or not smtbmc or not solver:
        print("FORMAL CHECK: SKIPPED (tool not installed)")
        return 0

    os.makedirs("build/formal", exist_ok=True)
    want = set(args.target)
    results = []
    failures = 0

    for top, files, bmc_depth, multiclock, cover_depth in TARGETS:
        if want and top not in want:
            continue
        run_modes = []
        if args.mode in ("bmc", "all"):
            run_modes.append(("bmc", bmc_depth))
        if args.mode in ("cover", "all") and cover_depth > 0:
            run_modes.append(("cover", cover_depth))
        if not run_modes:
            continue

        mode_name = "multiclock" if multiclock else "single-clock"
        smt_path, r1 = prep_smt2(yosys, top, files, multiclock)
        if r1.returncode != 0:
            print("FAIL: yosys prep %s" % top)
            print(r1.stdout)
            print(r1.stderr)
            for run_mode, depth in run_modes:
                results.append({
                    "target": top,
                    "mode": run_mode,
                    "depth": depth,
                    "multiclock": multiclock,
                    "solver": solver,
                    "status": "fail_prep",
                    "elapsed_s": 0.0,
                    "covers_reached": 0,
                })
                failures += 1
            continue

        for run_mode, depth in run_modes:
            label = "COVER" if run_mode == "cover" else "BMC"
            print("== formal %s (%s depth=%d, %s, %s) ==" % (top, label, depth, mode_name, solver))
            r2, elapsed, timed_out = run_smtbmc(smtbmc, solver, run_mode, depth, smt_path, args.timeout)
            if timed_out:
                print("FAIL: smtbmc timeout %s (%s)" % (top, label))
                results.append({
                    "target": top,
                    "mode": run_mode,
                    "depth": depth,
                    "multiclock": multiclock,
                    "solver": solver,
                    "status": "timeout",
                    "elapsed_s": round(elapsed, 3),
                    "covers_reached": 0,
                })
                failures += 1
                continue

            text = (r2.stdout or "") + "\n" + (r2.stderr or "")
            lines = [
                ln for ln in text.splitlines()
                if "Status:" in ln or "Assert" in ln or "Checking" in ln or "Reached cover" in ln
            ]
            for ln in lines[-8:]:
                print(" ", ln)
            covers_reached = sum(1 for ln in text.splitlines() if "Reached cover" in ln)
            if r2.returncode != 0:
                print("FAIL: smtbmc %s (%s)" % (top, label))
                print((r2.stdout or "")[-1500:])
                print((r2.stderr or "")[-1000:])
                status = "fail"
                failures += 1
            else:
                if run_mode == "cover":
                    print("PASS: %s (COVER depth=%d, reached=%d, %.2fs)" % (top, depth, covers_reached, elapsed))
                else:
                    print("PASS: %s (BMC depth=%d, %s, %.2fs)" % (top, depth, mode_name, elapsed))
                status = "pass"
            results.append({
                "target": top,
                "mode": run_mode,
                "depth": depth,
                "multiclock": multiclock,
                "solver": solver,
                "status": status,
                "elapsed_s": round(elapsed, 3),
                "covers_reached": covers_reached,
            })

    summary = {
        "mode": args.mode,
        "solver": solver,
        "timeout_s": args.timeout,
        "total": len(results),
        "passed": sum(1 for r in results if r["status"] == "pass"),
        "failed": failures,
        "results": results,
    }
    out_dir = os.path.dirname(args.json_path)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    with open(args.json_path, "w", encoding="ascii") as f:
        json.dump(summary, f, indent=2)
    print("wrote %s (%d/%d PASS)" % (args.json_path, summary["passed"], summary["total"]))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
