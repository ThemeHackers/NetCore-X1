<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core (v4)" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-untagged%20baseline-0c0a09?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-37%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-106%20PASS%20(2026--12--29)-047857?style=flat-square)](reports/verification_report.md)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-6%2F6%20PASS%20(2026--12--29)-047857?style=flat-square)](formal/)
[![ECP5 Bit](https://img.shields.io/badge/ECP5--85F%20.bit-765%20KB%20%C2%B7%2042.94%20MHz-b45309?style=flat-square)](reports/verification_report.md)
[![SKY130 GDS](https://img.shields.io/badge/SKY130A%20.gds-2%20blocks%20%C2%B7%200%20DRC%2FLVS-0284c7?style=flat-square)](asic/sky130/)
[![BMv2](https://img.shields.io/badge/BMv2-SKIPPED%20(no%20p4c)-64748b?style=flat-square)](p4/)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#ecp5-85f-bit--sky130a-gds-evolution"><strong>.bit &amp; .gds</strong></a> ·
  <a href="#chip-design-agent-workflow"><strong>Agent Flow</strong></a> ·
  <a href="#interactive-web-showcase"><strong>Web Showcase</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--v5-roadmap"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and **P4_16 (`v1model`)** untagged baseline reference for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (`512b` AXI-Stream @ `250 MHz` nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate). **Hardened v4** pipelines `netcore_parser_512b` into **2 stages with `3:2` CSA + single-fold RFC 1071 checksum**, removes the duplicate 64-bit `s_tkeep` popcount tree, lifts ECP5-85F post-route **`clk` `30.23 → 42.94 MHz` (`+42.0%`)**, packs a real **ECP5-85F `.bit` (`765 KB`)**, produces **2 clean SKY130A `.gds` block layouts (`0` DRC / `0` LVS)** via LibreLane v2.4.2, and adopts the closed-loop **`design_state.json` (v1.5)** workflow adapted from MIT [`hdl-tools/digital-chip-design-agents`](https://github.com/hdl-tools/digital-chip-design-agents).

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims remain removed. Every resource, Fmax, power, `.bit`, and `.gds` figure below comes directly from tools executed on `2026-12-29`. See [docs/architecture.md](docs/architecture.md) and [reports/verification_report.md](reports/verification_report.md).

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 v4 2-Stage CSA Parser, 3-Stage LPM, FWFT CDC, and 802.1Q Pipeline" width="100%"/>
</div>

### What Changed in Hardened v4

- **2-stage CSA parser (`rtl/netcore_parser_512b.v`, `lat=2`):** Registers beat-0 metadata (`p0_*_r`, `238` FFs), reduces `(p0_s03_r, p0_s47_r, p0_s89_r)` via a `3:2` CSA, checks RFC 1071 with single-fold `(ip_fold1_c == 17'h0FFFF)` (eliminating `ip_fold2`), and reuses `in_keep_cnt` from `netcore_x1_core.v` (`s_keep_cnt`). Proved equivalent in [`formal/formal_parser_512b.v`](formal/formal_parser_512b.v) (`Z3 d=4`).
- **ECP5-85F congestion & timing win:** Setting `--placer-heap-alpha 0.25 --seed 3` spread `4,822` tiles (`hot_12x12 = 1,401`), routed cleanly in **`92` iters (`365.82s`, `0` overuse)**, cut logic delay **`10.41 → 4.79 ns` (`−54.0%`)**, and boosted post-route **`clk` `30.23 → 42.94 MHz` (`+42.0%`)** (`cfg_clk = 108.03 MHz`).
- **ECP5 `.bit` bitstream:** `ecppack --compress` packed `build/netcore_x1_v4_ecp5_85f.bit` (`765 KB`, checksum `0x5eb563f1`). *(Generic 25-pin `DCCA` wrapper; board `.lpf` pinout required before flashing.)*
- **SKY130A `.gds` macro-free blocks (`LibreLane v2.4.2`):** Clean `0` DRC / `0` LVS layouts for **`netcore_parser_512b.gds` (`9.8 MB`)** and **`lpm_ipv4_lookup.gds` (`19 MB`)** closing `50 MHz` across all 9 corners. *(Full-chip `16 KB` `beat_mem` requires `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros.)*

---

## ECP5-85F (`.bit`) &amp; SKY130A (`.gds`) Evolution

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F 5-Stage Resource Evolution and Post-Route STA" width="100%"/>
</div>

### FPGA Synthesis &amp; P&amp;R (5 Stages, `LFE5U-85F-6CABGA381`)

| Metric | Baseline (Async FF) | BRAM v1 | Hardened v2 + LSR | Hardened v3 + DPRAM | **Hardened v4 (2-stg CSA)** | Δ vs Baseline |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Peak RAM (Yosys) | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | `1,086.20 MB` | **`814.50 MB`** | **`−79.9%`** |
| Total cells | `113,628` | `58,660` | `47,814` | `44,803` | **`44,138`** | **`−61.2%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | `18,211` (`21.8%`) | **`17,721` (`21.2%`)** | **`−66.1%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | `24,131` (`28.9%`) | **`24,369` (`29.1%`)** | **`−56.8%`** |
| `L6MUX21` / `PFUMX` | `667` / `2,465` | `427` / `1,755` | `308` / `1,421` | `334` / `1,431` | **`186` / `1,147`** | **`−72.1%` / `−53.5%`** |
| `DP16KD` / `DPR16X4` / DSP | `0 / 0 / 1` | `15 / 0 / 1` | `15 / 0 / 0` | `15 / 32 / 0` | **`15 / 32 / 0`** | `16 KB` (`9K` jumbo) |
| Post-route `clk` / `cfg_clk` | — | Incomplete | `31.40 / 59.69 MHz` | `30.23 / 151.22 MHz` | **`42.94 / 108.03 MHz`** | **`clk +42.0%` vs v3** |
| Bitstream (`.bit`) | — | — | — | `764 KB` | **`765 KB`** | `ecppack --compress` |

### ASIC SKY130A Block Layouts (`LibreLane v2.4.2`, `@50 MHz`)

| Block | `.gds` Size | Die (`µm` / `mm²`) | Std Cells | DRC (Route / Magic / KL) | Netgen LVS | Setup WNS (`SS`) | Hold WNS (`FF`) | Power (`TT`) | Antenna (`nets`) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`netcore_parser_512b`** | `9.8 MB` | `560.0 × 560.0` (`0.3136`) | `7,205` | **`0 / 0 / 0`** | **`0`** | **`+1.065 ns`** (`0` vio) | **`+0.102 ns`** | `4.23 mW` | `13` (open) |
| **`lpm_ipv4_lookup`** | `19 MB` | `444.97 × 455.69` (`0.2028`) | `10,422` | **`0 / 0 / 0`** | **`0`** | **`+7.010 ns`** (`0` vio) | **`+0.105 ns`** | `11.01 mW` | `20` (open) |
| `netcore_x1_top` (full chip) | — | `16 KB beat_mem` | Macro req | — | — | — | — | — | Needs `16× 1 KB` SRAM |

---

## Chip Design Agent Workflow

Adapted from MIT [`hdl-tools/digital-chip-design-agents`](https://github.com/hdl-tools/digital-chip-design-agents) for open-source verification and honest reporting:

- [`design_state.json`](design_state.json) (`format_version: "1.5"`) — tracks `architecture.candidates` (`baseline_async_ff` → `hardened_v4_parser2stg_csa`), domain sign-offs (`sta.signoff: false` honestly because `clk < 50 MHz`), `archive_fix_requests`, open `fix_requests` (`FR-V5-001`, `FR-V5-002`), and canonical `history[]` retry strategies.
- [`rtl/filelist.f`](rtl/filelist.f) — relative-path, zero-comment inventory of all `12` RTL modules.
- Custom skill `netcore-x1-chip-flow` — encodes `make env`, `AGENTS.md` no-comment enforcement, `merge_ecp5_lsr.py`, `router2` checkpointing, and `failure_class -> retry_strategy` triage.

---

## Interactive Web Showcase

- **Live Deployment:** https://netcore-x1-chip.vercel.app *(auto-deploys from `main`)*
- Zero-build static app in [`web/`](web/) updated to **Hardened v4**: **16-node graph**, **16-cycle Gantt (`C0..C16`)**, **Packet Simulator**, **RFC 1624 Calculator**, **5-stage ECP5 `.bit` & SKY130A `.gds` tabs**, **CDC Encoder**, and **Verification Proof Matrix**.

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `14` | `filelist.f`, `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`asic/sky130/`](asic/sky130/) | `2` | LibreLane v2.4.2 configs: `netcore_parser_512b/config.json`, `lpm_ipv4_lookup/config.json` |
| [`fpga/`](fpga/) | `1` | `ecp5_timing_wrap.v` (25-pin `DCCA` global-clock wrapper) |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` *(untagged baseline)*, `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `6` | `formal_parser_512b.v`, `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
| [`scripts/`](scripts/) | `8` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `merge_ecp5_lsr.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, icons |
| [`docs/`](docs/) | `2 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), animated SVGs |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |
| [`design_state.json`](design_state.json) | `1` | Closed-loop pipeline state (`format_version: "1.5"`) |

---

## Quick Start

```sh
make env
make clean && make check-comments && make verify-hdl && make synth-ecp5
make bit-ecp5
```

SKY130A block `.gds` (via Docker `ghcr.io/librelane/librelane:2.4.2` with `sky130A` mounted at `/pdk`):

```sh
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v4_sky130 --overwrite asic/sky130/netcore_parser_512b/config.json
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v4_sky130 --overwrite asic/sky130/lpm_ipv4_lookup/config.json
```

---

## Verification Status

### Current Host Run (2026-12-29, Hardened v4, Linux VM)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `37` code files scanned, `0` violations |
| Verilog & Verilator lint | `iverilog 12.0` / `verilator 5.020` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys 0.33` | **PASS** | `3,110` RTL cells, `243.23 MB`, hash `89a1fe4052` |
| ECP5 synth + LSR | `yosys synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `17,721 LUT4`, `24,369 FF`, `186 L6MUX21`, `814.50 MB` peak |
| P&amp;R + Bitstream | `nextpnr-ecp5 0.6` + `ecppack 1.4` | **PASS (clk < 50)** | `92` iters, `0` ov; **`clk 42.94 / cfg 108.03 MHz`**, `765 KB .bit` |
| SKY130A `.gds` | `LibreLane 2.4.2` (`sky130A`) | **PASS (2 blocks)** | `parser` (`9.8 MB`) & `lpm` (`19 MB`): `0` DRC, `0` LVS, `0` setup vio `@50 MHz` |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` | **PASS (6/6)** | `+formal_parser_512b d=4`, `pkt_buffer d=20`, `stage1/2 d=8`, `cdc d=20`, `rst d=12` |
| RTL simulations | `iverilog` + `vvp` (6 testbenches) | **PASS (106/106)** | `tb_parser=29`, `tb_cdc=7`, `tb_tcam=11`, `tb_s1=7`, `tb_s2=11`, `tb_top=41` (`T1=16 cyc`) |
| Vector check | `Python 3.12.16` + `Scapy 2.8.0` | **PASS** | `7/7` exact byte match, `errors=0` |
| P4 BMv2 parity | `p4c` / `simple_switch` | **SKIPPED** | Tool absent on host (`p4/netcore_x1.p4` remains untagged baseline `2026-12-27` `11/11`) |

---

## Limitations &amp; v5 Roadmap

| Item | Current Status |
| :--- | :--- |
| `clk` critical path (`FR-V5-001`) | `u_parser` is gone; `cmd_reg[51] → 10.064 ns → u_crypto.vld_mem` limits ECP5-85F to **`42.94 MHz`**. Duplicate/pipeline `cmd_reg` per table in v5 to clear `50 MHz`; use SmartNIC-class FPGA for `250 MHz`. |
| SKY130A antenna (`FR-V5-002`) | Both `.gds` blocks pass DRC=`0` & LVS=`0`, but have `13` / `20` antenna-violating nets; tune port diodes/repair margin before MPW submission. |
| Full-chip `.gds` & board `.lpf` | `beat_mem` (`16 KB`) needs `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros instead of flat DFFs; `.bit` lacks board-specific `.lpf` pinout. |
| P4_16 VLAN parity & external IP | `p4/netcore_x1.p4` untagged baseline (`p4c` missing). CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20, CMS/INT8, VOQ/WFQ/ECN/PFC, DFT, and analog CDC MTBF remain out of scope. |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — zero comments in code, env checks, realistic hardware standards, feasibility checks, and honest reporting.
- [design_state.json](design_state.json) · [docs/architecture.md](docs/architecture.md) · [docs/spec_matrix.md](docs/spec_matrix.md) · [reports/verification_report.md](reports/verification_report.md)
