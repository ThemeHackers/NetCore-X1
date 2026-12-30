<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core (v5)" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-untagged%20baseline-0c0a09?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-38%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-106%20PASS%20(2026--12--30)-047857?style=flat-square)](reports/verification_report.md)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-7%2F7%20PASS%20(2026--12--30)-047857?style=flat-square)](formal/)
[![ECP5 Bit](https://img.shields.io/badge/ECP5--85F%20.bit-762%20KB%20%C2%B7%20133.5%20cfg%20%2F%2042.1%20clk-b45309?style=flat-square)](reports/verification_report.md)
[![SKY130 GDS](https://img.shields.io/badge/SKY130A%20.gds-Parser%200%20ANT%20%C2%B7%200%20DRC%2FLVS-0284c7?style=flat-square)](asic/sky130/)
[![BMv2](https://img.shields.io/badge/BMv2-SKIPPED%20(no%20p4c)-64748b?style=flat-square)](p4/)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#ecp5-85f-bit--sky130a-gds-evolution"><strong>.bit &amp; .gds</strong></a> ·
  <a href="#chip-design-agent-workflow"><strong>Agent Flow</strong></a> ·
  <a href="#interactive-web-showcase"><strong>Web Showcase</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--v6-roadmap"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and **P4_16 (`v1model`)** untagged baseline reference for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (`512b` AXI-Stream @ `250 MHz` nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate). **Hardened v5** splits shared `cmd_reg` into predicate-gated per-table registers, replaces dynamic bit-select carry chains and the 32-step LPM mask loop with barrel-shift logic (**`−144` `CCU2C`**, **`43,638` core cells**, **`771.45 MB`** Yosys RAM, **`7/7` Z3 BMC**), lifts ECP5-85F **`cfg_clk` to `133.49 MHz` (`+23.6%`)** while cutting `cp0` logic **`4.79 → 1.35 ns` (`81 → 13` hops)** and `router2` time **`−24.1%` (`71` iters, `762 KB` `.bit`)**, closes **SKY130A `netcore_parser_512b.gds` to `0/0` antenna** (and cuts `lpm_ipv4_lookup.gds` antenna **`−90%`** to `2/2`), and adds a **scroll-driven Silicon Die X-Ray cutaway** to the web showcase.

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims remain removed. Every resource, Fmax, power, `.bit`, and `.gds` figure below comes directly from tools executed on `2026-12-29 / 2026-12-30`. See [docs/architecture.md](docs/architecture.md) and [reports/verification_report.md](reports/verification_report.md).

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 v5 Split-CMD, Barrel-Shift LPM, 2-Stage CSA Parser, FWFT CDC, and 802.1Q Pipeline" width="100%"/>
</div>

### What Changed in Hardened v5

- **Per-table split command registers (`rtl/netcore_x1_top.v`):** Replaced shared `cmd_reg` with predicate-gated `tcam_*_r` (`122b`), `lpm_*_r` (`51b`), and `cry_*_r` (`53b`) registers + registered write strobes, cutting high-fanout nets (`>= 140` loads) across the wrapped design **`51 → 8`**.
- **Carry-chain elimination & barrel-shift LPM mask (`crypto_policy_exact.v`, `lpm_ipv4_lookup.v`, `tcam_acl_lookup.v`, `pkt_buffer_ctrl.v`):** Replaced dynamic bit-selects with explicit `for` loops and replaced the 32-iteration LPM mask comparator loop with `cfg_mask_c = cfg_plen[5] ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> cfg_plen[4:0])` (proved by Z3 BMC [`formal/formal_lpm_mask.v`](formal/formal_lpm_mask.v) `d=7`). Cut **`CCU2C` `668 → 524` (`−21.6%`, `u_crypto` `16 → 0`)**, `LUT4` `17,721 → 17,346`, and Yosys Peak RAM **`814.50 → 771.45 MB`**.
- **ECP5-85F P&R & `.bit` (`seed=1, alpha=0.25`, no `--parallel-refine`):** `router2` converged in **`71` iters (`277.48s`, `−24.1%` vs v4, `0` overuse)**, boosted **`cfg_clk` `108.03 → 133.49 MHz` (`PASS`)**, cut `cp0` logic **`4.79 → 1.35 ns` (`81 → 13` hops)**, eliminated `cmd_reg → u_crypto` completely (`clk = 42.05 MHz` now bound by `13.91 ns` `u_parser.phv → 64× u_tcam` net), and packed **`780,578 B` (`762 KB`) `.bit`**.
- **SKY130A `.gds` antenna repair (`LibreLane v2.4.2`, `v5_sky130`):** Heuristic diodes + `DIODE_ON_PORTS="in"` + `GRT_ANTENNA_MARGIN=25` closed **`netcore_parser_512b.gds` (`11.2 MB`) to `0/0` antenna** (down from `13/15`) and cut **`lpm_ipv4_lookup.gds` (`20.4 MB`) antenna `20/29 → 2/2` (`−90%`)**, both **`0` DRC / `0` LVS / `0` setup-hold vio `@50 MHz`**.
- **Scroll-driven Silicon Die Cutaway (`web/`):** Added `#chip-xray` scrollytelling section lifting the machined heatspreader lid to reveal all 12 RTL modules, 15 `DP16KD` BRAM tiles, 32 `DPR16X4` CDC blocks, 4×16 dual-shadow TCAM, live glowing bus pulses, and an animated SVG scanner reticle (unclipped across mobile & desktop).

---

## ECP5-85F (`.bit`) &amp; SKY130A (`.gds`) Evolution

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F Resource Evolution and Post-Route STA" width="100%"/>
</div>

### FPGA Synthesis &amp; P&amp;R (6 Stages, `LFE5U-85F-6CABGA381`)

| Metric | Baseline (Async FF) | BRAM v1 | Hardened v2 + LSR | Hardened v3 + DPRAM | Hardened v4 (CSA) | **Hardened v5 (Split CMD + Barrel)** | Δ vs Baseline |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Peak RAM (Yosys) | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | `1,086.20 MB` | `814.50 MB` | **`771.45 MB`** | **`−80.9%`** |
| Total cells | `113,628` | `58,660` | `47,814` | `44,803` | `44,138` | **`43,638`** | **`−61.6%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | `18,211` (`21.8%`) | `17,721` (`21.2%`) | **`17,346` (`20.7%`)** | **`−66.8%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | `24,131` (`28.9%`) | `24,369` (`29.1%`) | **`24,475` (`29.3%`)** | **`−56.6%`** |
| `CCU2C` (carry) | `1,838` | `1,841` | `640` | `649` | `668` | **`524`** | **`−71.5%`** |
| `L6MUX21` / `PFUMX` | `667` / `2,465` | `427` / `1,755` | `308` / `1,421` | `334` / `1,431` | `186` / `1,147` | **`165` / `1,081`** | **`−75.3%` / `−56.1%`** |
| `DP16KD` / `DPR16X4` / DSP | `0 / 0 / 1` | `15 / 0 / 1` | `15 / 0 / 0` | `15 / 32 / 0` | `15 / 32 / 0` | **`15 / 32 / 0`** | `16 KB` (`9K` jumbo) |
| Post-route `clk` / `cfg_clk` | — | Incomplete | `31.40 / 59.69 MHz` | `30.23 / 151.22 MHz` | `42.94 / 108.03 MHz` | **`42.05 / 133.49 MHz`** | `cfg +23.6%` vs v4 |
| Router2 / Bitstream (`.bit`) | — | — | — | `96 it / 764 KB` | `92 it / 765 KB` | **`71 it / 762 KB`** | `277.48s` (`−24.1%`) |

### ASIC SKY130A Block Layouts (`LibreLane v2.4.2`, `v5_sky130`, `@50 MHz`)

| Block | `.gds` Size | Die (`µm` / `mm²`) | Std Cells (`diodes`) | DRC (Route / Magic / KL) | Netgen LVS | Setup WNS (`SS`) | Hold WNS (`FF`) | Power (`TT`) | Antenna (`nets / pins`) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`netcore_parser_512b`** | `11.2 MB` | `560.0 × 560.0` (`0.3136`) | `9,872` (`2,732`) | **`0 / 0 / 0`** | **`0`** | **`+0.583 ns`** (`0` vio) | **`+0.105 ns`** | `4.30 mW` | **`0 / 0` (CLOSED)** |
| **`lpm_ipv4_lookup`** | `20.4 MB` | `445.17 × 455.89` (`0.2029`) | `14,436` (`4,281`) | **`0 / 0 / 0`** | **`0`** | **`+6.489 ns`** (`0` vio) | **`+0.108 ns`** | `11.40 mW` | **`2 / 2` (`−90%`)** |
| `netcore_x1_top` (full chip) | — | `16 KB beat_mem` | Macro req | — | — | — | — | — | Needs `16× 1 KB` SRAM |

---

## Chip Design Agent Workflow

Adapted from MIT [`hdl-tools/digital-chip-design-agents`](https://github.com/hdl-tools/digital-chip-design-agents) for open-source verification and honest reporting:

- [`design_state.json`](design_state.json) (`format_version: "1.5"`) — tracks `architecture.candidates` (`baseline_async_ff` → `hardened_v5_split_cmd_barrel_lpm`), domain sign-offs (`sta.signoff: false` and `pd.signoff: false` honestly tracked), archived `FR-V5-001`, open `FR-V6-001` & `FR-V5-002`, and canonical `history[]` retry strategies.
- [`rtl/filelist.f`](rtl/filelist.f) — relative-path, zero-comment inventory of all `12` RTL modules.
- Custom skill `netcore-x1-chip-flow` — encodes `make env`, `AGENTS.md` no-comment enforcement, `merge_ecp5_lsr.py`, `router2` checkpointing, and `failure_class -> retry_strategy` triage.

---

## Interactive Web Showcase

- **Live Deployment:** https://netcore-x1-chip.vercel.app *(auto-deploys from `main`)*
- Zero-build static app in [`web/`](web/) updated to **Hardened v5**: **Scroll-driven Silicon Die X-Ray Cutaway (`#chip-xray`)** with heatspreader lift, gliding SVG reticle & live bus pulses, **16-node graph**, **16-cycle Gantt (`C0..C16`)**, **Packet Simulator**, **RFC 1624 Calculator**, **6-stage ECP5 `.bit` & SKY130A `.gds` tabs**, **CDC Encoder**, and **Verification Proof Matrix**.

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `14` | `filelist.f`, `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`asic/sky130/`](asic/sky130/) | `2` | LibreLane v2.4.2 configs: `netcore_parser_512b/config.json`, `lpm_ipv4_lookup/config.json` |
| [`fpga/`](fpga/) | `1` | `ecp5_timing_wrap.v` (25-pin `DCCA` global-clock wrapper) |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` *(untagged baseline)*, `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `7` | `formal_lpm_mask.v`, `formal_parser_512b.v`, `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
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

v6b ECP5-85F builds (default toolchain is the OSS CAD Suite at `/tmp/oss/oss-cad-suite/bin`; override with `V6B_TOOLS=<bin dir>`, or set `V6B_TOOLS=` to use `PATH`):

```sh
make v6b-env
make v6b-wrap
make v6b-ulx3s
make v6b
make v6b-clean
```

Outputs: `build/netcore_x1_v6b_ecp5_85f.bit` (`ecp5_timing_wrap`) and `build/netcore_x1_v6b_ulx3s_85f.bit` (`ulx3s_85f_top` + `fpga/ulx3s_85f.lpf`). Logs: `build/yosys_v6b_wrap.log`, `build/yosys_ulx3s_v6b.log`, `build/nextpnr_ecp5_v6b.log`, `build/nextpnr_ulx3s_v6b.log`; reports: `build/pnr_ecp5_report_v6b_s1_a25.json`, `build/pnr_ulx3s_report_v6b.json`.

SKY130A block `.gds` (via Docker `ghcr.io/librelane/librelane:2.4.2` with `sky130A` mounted at `/pdk`):

```sh
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v5_sky130 --overwrite asic/sky130/netcore_parser_512b/config.json
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v5_sky130 --overwrite asic/sky130/lpm_ipv4_lookup/config.json
```

---

## Verification Status

### Current Host Run (2026-12-30, Hardened v5, Linux VM)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `38` code files scanned, `0` violations |
| Verilog & Verilator lint | `iverilog 12.0` / `verilator 5.020` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys 0.33` | **PASS** | `3,475` RTL cells, `248.61 MB`, hash `d9bf5f8c6b` |
| ECP5 synth + LSR | `yosys synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `17,346 LUT4`, `24,475 FF`, `524 CCU2C`, `771.45 MB` peak |
| P&amp;R + Bitstream | `nextpnr-ecp5 0.6` + `ecppack 1.4` | **PASS (clk < 50)** | `71` iters (`277.48s`), `0` ov; **`cfg 133.49 / clk 42.05 MHz`**, `762 KB .bit` |
| SKY130A `.gds` | `LibreLane 2.4.2` (`sky130A`) | **PASS (2 blocks)** | `parser` (`11.2 MB`, **`0/0` ant**) & `lpm` (`20.4 MB`, **`2/2` ant**): `0` DRC, `0` LVS, `0` setup vio |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` | **PASS (7/7)** | `+formal_lpm_mask d=7`, `parser d=4`, `pkt_buffer d=20`, `stage1/2 d=8`, `cdc d=20`, `rst d=12` |
| RTL simulations | `iverilog` + `vvp` (6 testbenches) | **PASS (106/106)** | `tb_parser=29`, `tb_cdc=7`, `tb_tcam=11`, `tb_s1=7`, `tb_s2=11`, `tb_top=41` (`T1=16 cyc`) |
| Vector check | `Python 3.12.16` + `Scapy 2.8.0` | **PASS** | `7/7` exact byte match, `errors=0` |
| P4 BMv2 parity | `p4c` / `simple_switch` | **SKIPPED** | Tool absent on host (`p4/netcore_x1.p4` remains untagged baseline `2026-12-27` `11/11`) |

---

## Limitations &amp; v6 Roadmap

| Item | Current Status |
| :--- | :--- |
| `clk` critical path (`FR-V6-001`) | `u_parser` and `cmd_reg → u_crypto` are both eliminated (`cp0` logic down to **`1.35 ns`**, `13` hops); a single **`13.91 ns`** net (`u_parser.phv → 64× u_tcam`) limits ECP5-85F to **`42.05 MHz`**. Duplicate the 56-bit key register per TCAM bank (`4 × 16`) in v6 to clear `50 MHz`; use SmartNIC-class FPGA for `250 MHz`. |
| SKY130A antenna & DRVs (`FR-V5-002`) | `netcore_parser_512b` closed **`0/0` antenna**; `lpm_ipv4_lookup` dropped **`20/29 → 2/2` (`−90%`)**. Clear remaining `2` LPM antenna nets and slew/fanout/cap DRVs (`22/144/2` & `90/467/8`) before MPW submission. |
| Full-chip `.gds` & board `.lpf` | `beat_mem` (`16 KB`) needs `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros instead of flat DFFs; `.bit` lacks board-specific `.lpf` pinout. |
| P4_16 VLAN parity & external IP | `p4/netcore_x1.p4` untagged baseline (`p4c` missing). CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20, CMS/INT8, VOQ/WFQ/ECN/PFC, DFT, and analog CDC MTBF remain out of scope. |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — zero comments in code, env checks, realistic hardware standards, feasibility checks, and honest reporting.
- [design_state.json](design_state.json) · [docs/architecture.md](docs/architecture.md) · [docs/spec_matrix.md](docs/spec_matrix.md) · [reports/verification_report.md](reports/verification_report.md)
