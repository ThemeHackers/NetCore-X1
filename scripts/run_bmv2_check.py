import os
import shutil
import subprocess
import sys


def main():
    p4c = shutil.which("p4c")
    sw = shutil.which("simple_switch")
    print("p4c (native):           %s" % (p4c or "MISSING"))
    print("simple_switch (native): %s" % (sw or "MISSING"))
    if p4c and sw:
        os.makedirs("build/p4", exist_ok=True)
        r = subprocess.run([p4c, "--target", "bmv2", "--arch", "v1model",
                            "p4/netcore_x1.p4", "-o", "build/p4"],
                           capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stderr, file=sys.stderr)
            print("BMv2 CHECK: FAIL (p4c compilation failed)")
            return 1
        print("p4c compile (native): PASS")
        r2 = subprocess.run([sys.executable, "scripts/bmv2_packet_diff.py"])
        return r2.returncode

    docker = shutil.which("docker")
    if docker:
        chk = subprocess.run([docker, "image", "inspect", "p4lang/p4c:latest"],
                             capture_output=True, text=True)
        if chk.returncode == 0:
            print("p4lang/p4c:latest (docker): FOUND")
            repo = os.path.abspath(".")
            cmd = [
                docker, "run", "--rm",
                "-v", "%s:/work" % repo,
                "-w", "/work",
                "p4lang/p4c:latest",
                "sh", "-c",
                "rm -rf build/p4 && mkdir -p build/p4 && p4c --target bmv2 --arch v1model p4/netcore_x1.p4 -o build/p4 && /root/p4-python-venv/bin/python3 scripts/bmv2_packet_diff.py",
            ]
            r = subprocess.run(cmd)
            if r.returncode != 0:
                print("BMv2 CHECK: FAIL")
                return 1
            return 0
        print("p4lang/p4c:latest (docker): MISSING")
    else:
        print("docker: MISSING")

    print("BMv2 CHECK: SKIPPED (tool not installed)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
