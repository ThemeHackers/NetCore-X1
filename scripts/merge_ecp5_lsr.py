import json
import sys
from collections import Counter


def main():
    if len(sys.argv) != 4:
        print("usage: merge_ecp5_lsr.py <in.json> <out.json> <top_module>", file=sys.stderr)
        return 2
    in_path, out_path, top = sys.argv[1], sys.argv[2], sys.argv[3]
    with open(in_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    cells = data["modules"][top]["cells"]
    net_remap = {}
    kept = {}
    to_del = set()
    for name, cell in sorted(cells.items()):
        if (cell.get("type") == "LUT4" and
                "LSR_LUT4" in name and
                cell.get("parameters", {}).get("INIT") == "0000000011111111"):
            conns = cell["connections"]
            key = (
                tuple(conns.get("A", [])),
                tuple(conns.get("B", [])),
                tuple(conns.get("C", [])),
                tuple(conns.get("D", [])),
            )
            z = conns["Z"][0]
            if key in kept:
                net_remap[z] = kept[key]
                to_del.add(name)
            else:
                kept[key] = z
    for name in to_del:
        del cells[name]
    for cell in cells.values():
        conns = cell["connections"]
        for port, bits in conns.items():
            conns[port] = [net_remap.get(b, b) for b in bits]
    ctrl = set()
    for cell in cells.values():
        if cell.get("type") == "TRELLIS_FF":
            cn = cell["connections"]
            ctrl.add((tuple(cn.get("CLK", [])), tuple(cn.get("CE", [])), tuple(cn.get("LSR", []))))
    counts = Counter(c["type"] for c in cells.values())
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(data, f)
    print("MERGED: %d duplicate LSR_LUT4 -> %d unique" % (len(to_del), len(kept)))
    print("CELLS: %s TOTAL=%d CTRL_SETS=%d" % (dict(sorted(counts.items())), sum(counts.values()), len(ctrl)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
