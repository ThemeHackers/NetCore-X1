# NetCore-X1 — 800 Gbps Programmable NPU / SmartNIC (RTL + P4 golden model)

Behavioral, synthesizable-clock-domain **Verilog-2001** model of the
datapath: dual-pipe 512-bit parser → banked TCAM ACL (8×512, 3-level tree
encoder) → LPM + RFC 1624 → crypto policy → deparser, with a 500 MHz ↔
1 GHz async-FIFO CDC and shadow-bank atomic rule swaps.

This repository supersedes the v1 design summary
(`NetCore-X1_Chip_Design_Summary_Final.docx`, 6 chapters). The source
document was audited chapter-by-chapter against this repo — every item is
marked *implemented*, *superseded by*, *background*, or *explicitly out
of scope* in `docs/spec_matrix.md` § Source-document traceability — and
then removed from the workspace at the owner's request (23 Dec 2026). The
v1→current specification delta (chiplet→monolithic, 1.6 Tbps→800 Gbps,
Gen5→Gen6, 128-bit→dual 512-bit, ≤75 W→≤165 W card) is tabulated in
`docs/architecture.md` §6, so no specification content is lost.

> Honesty policy: every PASS/FAIL in `reports/verification_report.md` comes
> from a tool actually executed on the verification host. Anything whose
> tool is missing is marked **SKIPPED (tool not installed)** — never guessed.

## Layout

```
docs/ architecture.md (current budget, Hard-IP boundary) · spec_matrix.md (traceability)
p4/ netcore_x1.p4 (v1model golden model) · rules_bmv2.txt
rtl/ netcore_pkg.vh · cdc_async_fifo · netcore_parser_512b (+ legacy 128b ref)
 tcam_acl_lookup · netcore_ma_stage1_acl · lpm_ipv4_lookup
 netcore_ma_stage2_lpm · crypto_policy_exact · pkt_buffer_ctrl
 netcore_deparser_512b · netcore_x1_top (single-pipe + dual-pipe wrapper)
tb/ self-checking testbenches (parser, CDC, TCAM, stage1, stage2, top)
scripts/ gen_test_vectors.py · run_bmv2_check.py · run_all.ps1 (Windows make-equivalent)
reports/ verification_report.md (real run results)
build/ generated artifacts (git-ignored)
Makefile env | lint | p4 | sim | verify | clean
```

## Prerequisites

Installed and verified on this host (Windows):

* **Icarus Verilog** (`iverilog`/`vvp`) — required for all simulation.
 Windows: installer from <https://bleyer.org/icarus/> (`C:\iverilog\bin`),
 and also bundled in the OSS CAD Suite below.
* **OSS CAD Suite** (Yosys 0.72, Verilator 5.055, GTKWave, Icarus 14) —
 portable zip/tgz from YosysHQ, extracted at `D:\tools\oss-cad-suite`;
 add its `bin` and `lib` to PATH. Verilator on Windows must be invoked
 as `verilator_bin.exe` with `VERILATOR_ROOT=<suite>\share\verilator`
 (the extensionless `verilator` launcher is a Perl script).
* **GNU Make** 3.81 (winget `GnuWin32.Make`) — installed, but the
 `Makefile` recipes are POSIX-shell oriented; on Windows use
 `scripts\run_all.ps1` (verified), on Linux/macOS use `make verify`.
* **Python 3.14 + Scapy 2.8.0** (`python -m ensurepip`, then
 `python -m pip install scapy`).
* **Not installable on Windows:** `p4c` / BMv2 `simple_switch` ship Linux
 builds only (no winget/MSYS2 package). Use WSL2 or Docker from an
 elevated shell; `scripts/run_bmv2_check.py` prints the exact commands
 and reports SKIPPED honestly until then.

## Run

Linux/macOS:

```sh
make env && make verify # lint + unit TBs + integration TB + vector check
make clean
```

Windows (PowerShell, no make needed):

```powershell
pwsh -File scripts\run_all.ps1
```

Individual suites (Windows example):

```powershell
iverilog -g2005 -Wall -I rtl -s tb_netcore_x1_top -o build\tb_top.vvp rtl\*.v tb\tb_netcore_x1_top.v
vvp build\tb_top.vvp
```

## Verification snapshot (detail in reports/verification_report.md)

| Suite | Covers | Result on this host |
|---|---|---|
| `tb_parser_512b` | 1-cycle parse, truncated, non-IPv4/ICMP clearing, back-to-back | ALL PASS |
| `tb_cdc_async_fifo` | CDC order, full/empty, pointer wrap | ALL PASS |
| `tb_tcam_banked` | Full-scale 8×512 priority (cross-bank/group), shadow swap | ALL PASS |
| `tb_stage1_acl` | Delay-match, TTL early drop, offload OR, drop-lock | ALL PASS |
| `tb_stage2_lpm_csum` | Longest prefix, MAC swap, RFC 1624 incl. carry edges | ALL PASS |
| `tb_netcore_x1_top` | T1–T13 dual-pipe end-to-end, multi-beat, CDC swap live | ALL PASS (13 cycles measured) |
| `scripts/gen_test_vectors.py` | Golden vectors + independent checksum reference | PASS (Scapy 2.8.0 installed) |
| Verilator lint | `verilator_bin --lint-only -Wall` (5.055) | PASS, 0 warnings |
| Yosys check | `hierarchy/proc/opt/check` per module | PASS (8 modules; TCAM array model excluded — Hard macro) |
| BMv2 (`p4c`/`simple_switch`) | P4 compile + packet diff | SKIPPED — no Windows build; needs WSL2/Docker + admin |

Total: 104 self-checks, 0 failures, `iverilog -Wall` lint clean.
Run everything with one command (`make verify` or `scripts\run_all.ps1 -Clean`).

## Documents

| File | Contents |
|---|---|
| `docs/architecture.md` | target budget, Hard-IP boundary, pipeline/clock design, module interface table, v1→current delta, assumptions & limitations |
| `docs/spec_matrix.md` | Requirement ↔ P4 ↔ RTL ↔ test traceability, v1 audit dispositions, full source-document (docx) traceability, unverified-items list |
| `reports/verification_report.md` | Exact commands/tool versions, per-suite results, measured latencies, bugs found & fixed, docx audit & removal record, what is NOT verified |

## Status

See `reports/verification_report.md` for the exact commands run, tool
versions present on the host, per-suite PASS/FAIL, measured cycle
latencies, bugs found during audit/bring-up and their fixes, and the list
of unverified items (ASIC timing, Hard IP, full-size memories, BMv2/Yosys,
Count-Min Sketch datapath, PCAP replay, FPGA prototype).
