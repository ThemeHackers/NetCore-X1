# NetCore-X1 — Realistic 100GbE Packet-Processing Core (RTL + P4)

Synthesizable **Verilog-2001/2005** RTL and aligned **P4_16 (`v1model`)** reference model for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (512-bit AXI-Stream @ 250 MHz nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate).

All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims and the unused legacy 128-bit parser have been removed. See [docs/architecture.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/docs/architecture.md) for the exact scope and engineering budget.

## Rules

Project rules are enforced in [AGENTS.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/AGENTS.md):
- Zero comments in all code files (verified by `scripts/check_no_comments.py`).
- Mandatory environment check before running any test.
- Realistic, verifiable hardware design only; feasibility check required before proposing new ideas.

## Layout

- `rtl/` — `netcore_pkg.vh`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v` (4×16 banked, 2 shadows, balanced 3-stage tree), `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v` (16 prefixes), `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v` (16 exact policy-tag entries), `pkt_buffer_ctrl.v` (64×512b = 4 KB zero-copy buffer, 16 slots), `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v`.
- `p4/` — `netcore_x1.p4` (`v1model` golden model, `64/16/16` table sizes), `rules_bmv2.txt`.
- `tb/` — `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v`.
- `web/` — Static showcase website inspired by `guarahooks.com` (`index.html`, `styles.css`, `app.js`, `favicon.ico`, `favicon.svg`, `apple-touch-icon.png`) with mobile optimization, dark/light theme, `⌘ K` search, live pipeline simulator, RFC 1624 calculator, ECP5 synthesis comparison, CDC encoder, and proof matrix.
- `formal/` — `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`.
- `scripts/` — `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `make_icons.py`, `run_all.ps1`.
- `docs/` — [architecture.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/docs/architecture.md), [spec_matrix.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/docs/spec_matrix.md).
- `reports/` — [verification_report.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/reports/verification_report.md).

## Run

Windows PowerShell (auto-detects native tools or delegates HDL steps to WSL Ubuntu):

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_all.ps1 -Clean
```

Linux / macOS / WSL:

```sh
make clean && make verify
```

## Verified Snapshot (2026-12-27)

- No-comment check: **32 files, 0 violations**
- `iverilog -g2005 -Wall` (12.0, WSL Ubuntu): **PASS, 0 warnings**
- `verilator --lint-only -Wall` (5.020, WSL Ubuntu): **PASS, 0 warnings, 0 pragmas**
- `yosys` (0.33, WSL Ubuntu): **PASS** full `netcore_x1_top` (`3,687` RTL cells, `0` ROM bits, `$memrd=1`, `$memwr_v2=1`)
- `yosys synth_ecp5` (`LFE5U-85F`): **PASS** (`24,648` `TRELLIS_FF` = `29.5%`, `29,973` `LUT4` = `35.8%`, `15` `DP16KD` BRAM = `7.2%`, `58,660` total cells)
- `nextpnr-ecp5` OOC P&R: **INCOMPLETE** (placed `117.93s`, routed `67,958` nets before host restart; Fmax not yet measured)
- Formal BMC (`yosys-smtbmc -s z3 --unroll`): **4/4 PASS** (`pkt_buffer d=20`, `stage1 d=8`, `stage2 d=6`, `cdc_fifo d=20`)
- Simulations: **89 `PASS:` checks, 0 failures** (`beats=130`, `drops=5`, T1 latency = `13` cycles, MTU `1,514 B / 24 beats`, `BP1/BP2`, `SAT1–SAT4`, CDC delete & atomic swap, RFC 1812 checksum validation)
- Vector check (`py -3` Python 3.14.10 + Scapy 2.7.0): **7/7 Scapy exact byte match**, `errors=0`
- BMv2 (`p4c 1.2.5.20` / `simple_switch` via Docker `p4lang/p4c:latest`): **ALL PASS (`11/11` cases, `7` byte-exact forwards, `4` drops)**

Full old-vs-new comparison and logs are documented in [reports/verification_report.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/reports/verification_report.md).
