#!/usr/bin/env python3
"""run_bmv2_check.py - Compare P4/BMv2 golden model against RTL test vectors.

Honesty rule: if p4c or simple_switch is not installed, this script prints
"SKIPPED (tool not installed)" and exits 0 WITHOUT claiming any PASS.
It never fabricates BMv2 output.
"""
import os
import shutil
import subprocess
import sys


def find(tool):
    return shutil.which(tool)


def main():
    p4c = find("p4c")
    sw = find("simple_switch")
    print("p4c:            %s" % (p4c or "NOT FOUND"))
    print("simple_switch:  %s" % (sw or "NOT FOUND"))
    if not p4c or not sw:
        print("BMv2 CHECK: SKIPPED (tool not installed)")
        print("P4 golden model (p4/netcore_x1.p4) is provided for review;")
        print("compile/run steps when tools exist:")
        print("  p4c --target bmv2 --arch v1model p4/netcore_x1.p4 -o build/netcore_x1.json")
        print("  simple_switch build/netcore_x1.json ... < p4/rules_bmv2.txt")
        return 0

    os.makedirs("build", exist_ok=True)
    print("compiling P4 ...")
    r = subprocess.run([p4c, "--target", "bmv2", "--arch", "v1model",
                        "p4/netcore_x1.p4", "-o", "build/netcore_x1.json"],
                       capture_output=True, text=True)
    print(r.stdout)
    print(r.stderr, file=sys.stderr)
    if r.returncode != 0:
        print("BMv2 CHECK: FAIL (p4c compilation failed)")
        return 1
    print("BMv2 CHECK: FAIL (packet-level comparison not implemented in this environment)")
    print("Next step: replay scenarios from build/test_vectors.json through")
    print("simple_switch and diff egress bytes against RTL captures.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
