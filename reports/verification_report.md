# NetCore-X1 — Verification Report

All results below come from tools actually executed on this host
(Windows, `C:\Users\SDU-MSI\Downloads\NetCore-X1`). Items whose tools are
absent are marked **SKIPPED (tool not installed)** — never inferred as PASS.

## 1. Environment (Phase 0 audit, real output)

| Tool | Status on this host |
|---|---|
| Icarus Verilog `iverilog`/`vvp` | **Installed in Phase 0** (initially NOT FOUND): Icarus Verilog 12.0 (devel) x64 at `C:\iverilog\bin`, added to user PATH |
| Python | present — 3.14.6 (`python`); `python3` resolves to the Windows Store stub |
| git | present |
| Verilator | **Installed** — 5.055 devel, OSS CAD Suite at `D:\tools\oss-cad-suite` (570 MB download, extracted on D: because C: had only ~4 GB free). Invoke via `verilator_bin.exe` with `VERILATOR_ROOT=D:\tools\oss-cad-suite\share\verilator` |
| Yosys | **Installed** — 0.72+34, same OSS CAD Suite |
| GTKWave | **Installed** — same suite (`bin\gtkwave.exe`); not invoked headlessly in verify (GUI tool) |
| p4c / simple_switch / simple_switch_CLI | SKIPPED (tool not installed) — **no Windows build exists** (verified: no winget/MSYS2 package); requires WSL2 or Docker, which need an elevated shell + C: space for the distro image. Exact commands are printed by `scripts/run_bmv2_check.py` |
| Scapy | **Installed** — 2.8.0 via pip into the main Python 3.14 (`python -m ensurepip` + `pip install scapy`) |
| GNU make | **Installed** — GnuWin32 Make 3.81 via winget, added to user PATH. Note: the `Makefile` recipes use POSIX shell idioms (`command -v`, `head`); under Windows `cmd.exe` the `env`/`lint` detection misreports tools as absent. The verified Windows entry point remains `scripts/run_all.ps1`; use the `Makefile` on Linux/macOS (or MSYS2 shell) |

Source baseline `NetCore-X1_Chip_Design_Summary_Final.docx` was read as a
read-only v1 reference during development; audited and removed at the
owner's request after traceability was recorded — see §8.

## 2. Commands executed (final clean run)

```powershell
& .\scripts\run_all.ps1 -Clean # exit code 0
```

which runs, in order:

```powershell
iverilog -g2005 -Wall -I rtl -o build\lint.vvp rtl\*.v # lint: 0 warnings
iverilog -g2005 -Wall -I rtl -s tb_parser_512b -o build\tb_parser.vvp rtl\netcore_parser_512b.v tb\tb_parser_512b.v ; vvp build\tb_parser.vvp
iverilog -g2005 -Wall -I rtl -s tb_cdc_async_fifo -o build\tb_cdc.vvp rtl\cdc_async_fifo.v tb\tb_cdc_async_fifo.v ; vvp build\tb_cdc.vvp
iverilog -g2005 -Wall -I rtl -s tb_tcam_banked -o build\tb_tcam.vvp rtl\tcam_acl_lookup.v tb\tb_tcam_banked.v ; vvp build\tb_tcam.vvp
iverilog -g2005 -Wall -I rtl -s tb_stage1_acl -o build\tb_stage1.vvp rtl\netcore_ma_stage1_acl.v tb\tb_stage1_acl.v ; vvp build\tb_stage1.vvp
iverilog -g2005 -Wall -I rtl -s tb_stage2_lpm_csum -o build\tb_stage2.vvp rtl\lpm_ipv4_lookup.v rtl\netcore_ma_stage2_lpm.v tb\tb_stage2_lpm_csum.v ; vvp build\tb_stage2.vvp
iverilog -g2005 -Wall -I rtl -s tb_netcore_x1_top -o build\tb_top.vvp rtl\*.v tb\tb_netcore_x1_top.v ; vvp build\tb_top.vvp
python scripts\gen_test_vectors.py
python scripts\run_bmv2_check.py # -> SKIPPED (tool not installed), exit 0 by design
```

Linux equivalent: `make clean && make verify`.

## 3. Results per suite (final clean run, exit 0)

104 individual `PASS:` checks, 0 `FAIL` lines, 0 compiler warnings.

| Suite | Result | Coverage |
|---|---|---|
| `tb_parser_512b` | **ALL PASS** | P1 normal TCP (fields, hdrChecksum, ptr), P2/P3 truncated <34B/<38B + FSM recovery, P4 ARP cleared/no-stale, P5 ICMP cleared, P6/P7 back-to-back UDP→ICMP |
| `tb_cdc_async_fifo` | **ALL PASS** | C1 empty, C2 order across domains, C3 drain, C4 full@16, C5 drain-after-full, C6a/C6b pointer wrap-around bursts |
| `tb_tcam_banked` (**full scale 8×512**, 2 shadow sets) | **ALL PASS** | T3a cross-bank conflict (bank0/entry5 beats bank5/entry3), T3b cross-group (entry130 beats entry200), T3c miss, T12 pre/post atomic swap + shadow0-only rule gone after swap |
| `tb_stage1_acl` | **ALL PASS** | Delay-match alignment, offload OR + prior-bit preservation (01\|10=11), T4 TTL=1 early-drop wins, drop-lock, ACL DROP, parse_drop propagation |
| `tb_stage2_lpm_csum` | **ALL PASS** | L1 longest-prefix (/24 beats /8) + MAC swap + TTL−1 + RFC1624 ≡ full recompute, L2 miss drop, L3/T10 drop-lock, T8 edges: `FEFF→0000`, `FFFF→0100`, `0000→0100` (word `4006→3F06`) |
| `tb_netcore_x1_top` (dual-pipe integration) | **ALL PASS** | T1 fast-L3 end-to-end (MAC swap/TTL/csum/egress7/flags00), T2 anomaly `10`, T2b crypto-only `01`, T11 full-inline `11`, T4 TTL=1 drop, T10 LPM-miss drop-lock, T5 ARP drop, T9 truncated+recovery, T6/T7 B2B UDP→ICMP, 100 B multi-beat (2 beats, payload preserved), T13 dual-pipe isolation, T12 CDC shadow swap live-traffic. Summary: pipe0 13 beats / 4 drops, pipe1 1 beat / 0 drops |
| `scripts/gen_test_vectors.py` | **PASS** (pure Python + Scapy present) | RFC1624 output matches full RFC791 recompute for all forwardable cases (`match_full=True`); T8 edges identical to RTL stage2 results; Scapy 2.8.0 installed and importable |
| Verilator lint (`verilator_bin --lint-only -Wall`) | **PASS (0 warnings)** | Required root-cause fixes: use-before-decl wires in top, explicit width extensions/slices, version-nibble check in parser, removed unused signals; targeted `lint_off` pragmas only for documented intentional cases (two-module file, reserved bits, blocking temporaries). No blanket `-Wno-*` |
| Yosys structural check | **PASS per-module** (8 modules) | `hierarchy/proc/opt/check` clean for parser512, stage1, stage2, LPM, crypto, deparser, buffer, CDC FIFO. `tcam_acl_lookup` at any scale exhausts Yosys memory in `proc` (`std::bad_alloc`, reproduced at full scale and at 2×64 reduced params) — behavioral compare-array model; the real block is a Hard TCAM macro. Simulation-only `initial` blocks are now under `` `ifndef SYNTHESIS `` |
| `scripts/run_bmv2_check.py` | **SKIPPED (tool not installed)** | p4c/simple_switch absent and not installable natively on Windows (see §1); script prints the exact commands to run under WSL2/Docker when present |

## 4. Measured cycle latency (simulation, TB edge-count definition)

| Mode | Measured (input beat → first output beat) | Notes |
|---|---|---|
| Fast L3 (T1, flags `00`) | **13 cycles** | parser + stage1 + stage2 + stage3 + desc-FIFO/deparser |
| Anomaly (T2, flags `10`) | 13 cycles (same pipeline) | Policy bit path only; anomaly engine is outside this model |
| Crypto-only (T2b, flags `01`) | 13 cycles (same pipeline) | Crypto datapath is Hard-IP stub (policy only) |
| Full Inline (T11, flags `11`) | 13 cycles (same pipeline) | Both bits set by independent stages, no extra cycles in behavioral model |

Stage-level measured alignment: TCAM result valid 3 edges after its input
sample edge (L1+L2+L3 registers); Stage-1 output 3 edges after its input
sample edge (visible cycle +4); Stage-2 output aligns to the registered
LPM result.

**Relation to the silicon budget:** the 685–1,125 ns pin-to-pin figures in
`docs/architecture.md` are *conceptual system targets* (SerDes, CDC FIFOs,
crypto engine, etc.) and are **not** claimed as measured here. At the
1.0 GHz target, 13 cycles ≈ 13 ns of *logic pipeline* only — the rest of
the budget lives in blocks that are Hard-IP boundaries in this repo.

## 5. Bugs found during audit/bring-up and their fixes

| # | Where | Defect | Fix | Caught by |
|---|---|---|---|---|
| B1 | `cdc_async_fifo` | `wr_full` computed from a next-pointer gated by `~wr_full` itself → combinational loop; `vvp` spun 474 s CPU with no output | Full flag from ungated current Gray pointer vs synchronized read pointer; enables gated separately | tb_cdc hang (killed, diagnosed) |
| B2 | `pkt_buffer_ctrl` | Simultaneous alloc+free in one cycle: two NBA `free_cnt` assignments, later wins → count drifts, index → X, PHV ptr = X, deparser wedges in WAITBUF | Single combined case update for `free_cnt`; simultaneous alloc/free replaces stack top | Top TB from T11 onward (monitored internal ptrs) |
| B3 | top single-pipe | Back-to-back descriptors: second packet arrives while deparser busy → 1-cycle pulse lost, its buffer slot wedges the order queue head, all later packets blocked | 16-deep descriptor skid FIFO between Stage 3 and deparser with `in_ready` handshake | Top T6/T7 (+cascade MB/T13/T12) |
| B4 | `tcam_acl_lookup` | Full-scale compare (4,096 entries × 2 pipes) evaluated every clock → integration sim prohibitively slow | Compare array exercised only on `lookup_valid` cycles; bubbles propagate via valid bits (outputs identical) | Top TB runtime |
| B5 | `netcore_parser_512b` | `iverilog -Wall` sensitivity warnings on byte array `b` | Replaced array decode with fixed part-select slices | Lint |
| B6 | TBs/scripts (not RTL) | Stage-1 TB drove TCAM result outside its +3 window; CDC TB wrote 20 words into a 16-deep FIFO; Python `%`-format arg bug + checksum recompute without zeroing csum field | Corrected TB stimulus alignment/cycle counting, burst sizing, and both Python bugs | tb_stage1, tb_cdc C6, gen_test_vectors |

## 6. What is NOT verified (explicit limitations)

- **Verilator lint** — DONE, clean (see §3). No `-Wno-*` blanket
 suppressions are used anywhere; warnings were fixed at the root, with
 targeted pragmas only where the waiver is the design intent
 (two-module top file, reserved bits, blocking-assign temporaries).
- **P4 compile + BMv2 packet diff** (`p4c --target bmv2 --arch v1model`,
 `simple_switch`) — SKIPPED: neither tool ships a Windows build (no
 winget/MSYS2 package); installation requires WSL2/Docker from an
 elevated shell. `p4/netcore_x1.p4` + `rules_bmv2.txt` mirror the RTL
 rules/offload bitmask/default-drop semantics by construction and
 review, but have not been compiled.
- **Yosys on the full dual-pipe top / TCAM module** — `proc` exhausts
 Yosys memory (`std::bad_alloc`, reproduced at full scale and at
 2 banks × 64 entries). All other modules pass per-module
 hierarchy/proc/opt/check. The TCAM is a behavioral model of a Hard
 macro; this limits Yosys sign-off for that block only.
- **ASIC/FPGA physical timing, power, area** — SKIPPED. No PDK, no STA;
 1 GHz / 5 nm / 114 W / 165 W TDP and 685–1,125 ns are conceptual budgets.
- **Hard IP** (112G PAM4 SerDes, PCIe Gen6 PHY, SRAM compilers, TCAM macro,
 AES-GCM/ChaCha20 datapath) — behavioral/policy stubs only.
- **Full-size memories** — TCAM runs at full 8×512 in simulation; the
 48 MB packet buffer and 65,536-entry LPM are scaled behavioral models.
- **Parser scope** — IHL=5 only, no VLAN, no IPv4 options, no dynamic
 barrel shifter (safe-drop paths instead); header assumed in beat 0.
- **Legacy 128-bit parser** (`netcore_parser_128b.v`) — compile-checked
 reference only, not instantiated and not packet-tested end-to-end; its
 dst-IP field is documented as partial (v1 limitation artifact).
- Descriptor FIFO depth (16) bounds burst absorption between the 1-cycle
 pipeline producer and the multi-cycle deparser consumer; sustained
 line-rate backpressure into Stage 3 is not propagated in this model.

## 8. Source-document (`.docx`) audit and removal record

On 23 Dec 2026 the v1 source document was audited in full (6 chapters,
1,361 paragraphs: cover/overview, ASIC-flow background, chiplet
architecture with 8 hardware blocks and 3 operating modes, v1 P4 code +
BMv2 rules, v1 128-bit RTL + Stage-1 + T1–T7 testbench, and a 5-item
roadmap). Disposition of every item is recorded in
`docs/spec_matrix.md` § Source-document traceability; headline
v1→current specification deltas are in `docs/architecture.md` §6.

Audit conclusion:

- **Implemented (superseding v1 code):** parser (512-bit), TCAM + Stage 1,
 P4 golden model with corrected offload/default-drop semantics, and —
 completing docx roadmap items 1–2 — Stage-2 LPM + RFC 1624 and the
 packet buffer + deparser. All v1 §4.4 synthesis mitigations (tree
 priority encoder, CDC FIFO + shadow bank, incremental checksum,
 payload bypass/`pkt_ptr`) are adopted.
- **Superseded by the updated specification:** packaging (chiplet/UCIe →
 monolithic), bandwidth (1.6 Tbps → 800 Gbps), host interface
 (Gen5 → Gen6), TDP (≤75 W → ≤165 W card), latency budget numbers,
 buffer size (64 MB → 48 MB target).
- **Background only:** Ch. 1 ASIC-flow/PPA educational content.
- **Explicitly out of scope (future work, not claimed):** Count-Min
 Sketch / INT8 anomaly datapath and crypto cipher datapath (policy bits
 only), TM WFQ/ECN/PFC, NAT/session hash tables, RISC-V firmware,
 DMA/RDMA engines, PCAP-to-RTL replay, FPGA prototype, IPv6/VXLAN-class
 parser breadth. These were never deliverables of the Phase 0–4
 scope; they remain roadmap items.

With traceability recorded, the owner instructed removal of
`NetCore-X1_Chip_Design_Summary_Final.docx`. It was deleted from the
workspace root after this audit. Caveat: the file was **untracked by
git**, so the deletion is not recoverable from version control; its
specification content survives in the delta/traceability tables cited
above. If the original binary is needed again it must come from the
owner's own copies/backups.

Documentation pass (same date): `README.md`, `docs/architecture.md`,
`docs/spec_matrix.md`, and this report were expanded with the
module-interface inventory, per-suite verification snapshot, v1→current
delta table, and the full docx traceability tables. No RTL/P4/TB code
was changed by the documentation pass; the verification suite was
re-run clean afterwards (exit 0, all suites ALL PASS — see §3; the
`run_all.ps1 -Clean` execution remains the reproducibility anchor).

## 9. Reproduce

```powershell
& .\scripts\run_all.ps1 -Clean # Windows (verified on this host)
make clean && make verify # Linux/macOS (Makefile provided, same commands)
```
