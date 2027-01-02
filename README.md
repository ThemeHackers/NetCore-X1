<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core (v8)" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-802.1Q%20VLAN%20parity-047857?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-41%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-109%20PASS%20(T1%3D17%20cyc)-047857?style=flat-square)](reports/verification_report.md)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-7%2F7%20PASS-047857?style=flat-square)](formal/)
[![BMv2](https://img.shields.io/badge/BMv2-16%2F16%20PASS%20(Docker)-047857?style=flat-square)](p4/)
[![ECP5 Bit](https://img.shields.io/badge/ECP5--85F%20.bit-755%20KB%20%C2%B7%2055.73%20clk%20%2F%20150.69%20cfg-047857?style=flat-square)](reports/verification_report.md)
[![ULX3S](https://img.shields.io/badge/ULX3S--85F%20board%20.bit-700%20KB%20%C2%B7%2050.15%20clk__50%20%2F%20126.10%20clk__100-047857?style=flat-square)](docs/board_flash.md)
[![SKY130 GDS](https://img.shields.io/badge/SKY130A%20.gds-Parser%200%20ANT%20%C2%B7%20LPM%202%20ANT-0284c7?style=flat-square)](asic/sky130/)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#ecp5-85f-bit--sky130a-gds-evolution"><strong>.bit &amp; .gds</strong></a> ·
  <a href="#chip-design-agent-workflow"><strong>Agent Flow</strong></a> ·
  <a href="#interactive-web-showcase"><strong>Web Showcase</strong></a> ·
  <a href="#roadmap"><strong>Roadmap</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--next-steps"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and **P4_16 (`v1model`)** reference with **802.1Q VLAN parity** for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (`512b` AXI-Stream @ `250 MHz` nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate). **Hardened v8** closes **ECP5-85F timing above `50.00 MHz` (`sta.signoff = true`)** under Ubuntu 24.04 apt `yosys 0.33` / `nextpnr-ecp5 0.6` (`router2`, `0 warnings, 0 errors`): **`clk = 55.73 MHz` (`+2.056 ns` slack)** and **`cfg_clk = 150.69 MHz` (`+13.364 ns` slack)** in a **`755 KB`** compressed `.bit` (`45,267` wrapped cells, `66 TRELLIS_DPR16X4`, `15 DP16KD`, `0 DSP`, **`T1 = 17` cycles**). **BMv2 P4 (`p4lang/p4c:latest` Docker)** passes **`16/16`** including single-tag `802.1Q` (`0x8100`) and QinQ drop parity. The **`ULX3S-85F` board build** closes at **`clk_50 = 50.15 MHz` / `clk_100 = 126.10 MHz`** (`700 KB` `.bit`), and a **soak wrapper** (`make ulx3s-v8-soak`, `642 KB` `.bit`, `clk_50 = 56.58 MHz` / `clk_100 = 118.18 MHz`) adds internal 64B traffic, counters, and 115200 8N1 UART status. Simulation benchmarks measure `0.7201` beat/cycle (8-beat packets) and `0.2484` pkt/cycle (1-beat 64B packets). Board flashing and hardware validation are still pending on a real board.

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims remain removed. Every resource, Fmax, power, `.bit`, and `.gds` figure below comes directly from executed tools on `2026-12-29` to `2026-12-31` (see [reports/verification_report.md](reports/verification_report.md)). The 2027-01-01 documentation and web update ran on a host without HDL tools; it added no new hardware number (report Section 17, `41` code files scanned with `0` violations). See [docs/architecture.md](docs/architecture.md), [docs/roadmap.md](docs/roadmap.md), and the report.

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 Architecture Pipeline (v8)" width="100%"/>
</div>

### Key Upgrades from v5 through Hardened v8

- **v6b (`617137a`):** Registered `order_q[ord_head]` into `ord_head_slot_q` in `rtl/pkt_buffer_ctrl.v` and added `ULX3S-85F` board wrapper (`fpga/ulx3s_85f_top.v`, `fpga/ulx3s_pll.v`, `fpga/ulx3s_85f.lpf`).
- **v6c / `FR-V6-001` (`64f32fa`):** Added per-bank `(* keep = 1 *) always` lookup-key, valid, and shadow registers (`4 × 58 = 232` FFs, `TCAM_LATENCY 4 → 5`, `T1 16 → 17` cycles) in `rtl/tcam_acl_lookup.v`, cutting `u_parser.phv` max fanout to `4` and lifting ECP5-85F `clk` **`42.05 → 49.63 MHz` (`+18.0%`)**.
- **v7b / `FR-V7-001` (`9f85a07`):** Replaced serial RFC 1624/TTL-1 carry chains in `rtl/netcore_ma_stage2_lpm.v` with parallel 8-bit increments (`u_stage2 CCU2C 56 → 13`, Z3 proved in `formal_stage2_lpm d=8`), added `PHV_PIPE_W = 187` (`-56` FFs), and moved parser length checks into stage 1 (`+25` FFs, `0` extra cycles), eliminating both `u_stage2` and `u_parser` from `cp0`.
- **v8 / `FR-V8-001` (`b02b7ab`):** Converted async-read FF `desc_mem` (`16 × 136b = 2,176` FFs + 16:1 read mux) in `rtl/netcore_x1_core.v` into a **reset-free sync-read distributed RAM (`34 TRELLIS_DPR16X4`) + 1-word FWFT output register `desc_head_q` (`136b`)** with empty bypass (`T1 = 17` unchanged) and decoupled `mem_wr_en` from `u_dep.state`/`dep_ready`. Cut core cells **`47,667 → 44,238` (`−7.2%`)**, wrap cells **`58,679 → 45,267` (`−22.9%`)**, and closed ECP5-85F at **`clk = 55.73 MHz` / `cfg_clk = 150.69 MHz` (`PASS`, `0 warn / 0 err`)**.
- **P4_16 `802.1Q` VLAN parity (`Docker p4lang/p4c:latest`):** Added `vlan_t` (`0x8100 → 0x0800`), `parse_vlan`, and `packet.emit(hdr.vlan)` in [p4/netcore_x1.p4](p4/netcore_x1.p4) plus 5 VLAN/QinQ/VLAN-ARP test cases in [scripts/bmv2_packet_diff.py](scripts/bmv2_packet_diff.py) — **`16/16` BMv2 PASS (`9` byte-exact fwd, `7` drops suppressed, `errors=0`)**.
- **ULX3S-85F board & soak builds (`2026-12-30 / 2026-12-31`, OSS CAD Suite):** `fpga/ulx3s_85f_top.v` + `fpga/ulx3s_pll.v` + `fpga/ulx3s_85f.lpf` closed **`clk_100 = 126.10 MHz` / `clk_50 = 50.15 MHz`** (`41,427` cells, `29` router2 iters, `716,516 B` `.bit`). Added `fpga/ulx3s_85f_soak_top.v` + `make ulx3s-v8-soak` (internal 64B traffic, LPM config over CDC, bad-csum/`s_tuser` injection, `rx/tx/drop/abort/crc`, UART status at `115200 8N1`): **`clk_100 = 118.18 MHz` / `clk_50 = 56.58 MHz`** (`36,536` cells, `23` iters, `657,018 B` `.bit`). Board flashing is not yet done on hardware.
- **Throughput benchmarks (Icarus Verilog 14.0, `2026-12-31`):** `BENCH1` 8-beat packets `0.7201` beat/cycle (`1,422` cycles for `1,024` beats); `BENCH2` 1-beat 64B packets `0.2484` pkt/cycle (`12.421 Mpps` / `8.347 Gbps` line-equivalent at `50 MHz`); `BENCH3` low `m_tready` (`1` of `8` cycles): `142` accepted, `142` outputs, `0` drops, `0` aborts.

---

## ECP5-85F (`.bit`) &amp; SKY130A (`.gds`) Evolution

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F Resource Evolution through v8" width="100%"/>
</div>

### FPGA Synthesis &amp; P&amp;R (`LFE5U-85F-6CABGA381`, `yosys 0.33` + `nextpnr-ecp5 0.6` unless noted)

| Metric | Baseline | v4 (CSA) | v5 (Split CMD) | v6c (TCAM Dup) | v7b (Fast Csum) | **v8 (FWFT DPRAM)** |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Core Peak RAM (Yosys) | `4,045.76 MB` | `814.50 MB` | `771.45 MB` | `810.86 MB` | `826.08 MB` | **`794.21 MB`** |
| Core total cells | `113,628` | `44,138` | `43,638` | `47,903` | `47,667` | **`44,238`** |
| Core `LUT4` (`/ 83,640`) | `52,274` | `17,721` | `17,346` | `19,396` | `19,286` | **`17,941` (`21.5%`)** |
| Core `TRELLIS_FF` (`/ 83,640`) | `56,383` | `24,369` | `24,475` | `24,842` | `24,811` | **`22,777` (`27.2%`)** |
| Core `CCU2C` (carry) | `1,838` | `668` | `524` | `524` | `481` | **`487`** |
| `DP16KD` / `DPR16X4` / DSP | `0 / 0 / 1` | `15 / 32 / 0` | `15 / 32 / 0` | `15 / 32 / 0` | `15 / 32 / 0` | **`15 / 66 / 0`** |
| Wrap total cells | — | — | `44,586` | `58,945` | `58,679` | **`45,267`** |
| Post-route `clk` (`@50 MHz`) | — | `42.94 MHz` | `42.05 MHz` | `49.63 MHz` | `49.06 MHz` | **`55.73 MHz` (PASS)** |
| Post-route `cfg_clk` (`@50 MHz`) | — | `108.03 MHz` | `133.49 MHz` | `128.70 MHz` | `102.41 MHz` | **`150.69 MHz` (PASS)** |
| Router2 / Bitstream (`.bit`) | — | `92 it / 765 KB` | `71 it / 762 KB` | `171 it / 837 KB` | `58 it / 841 KB` | **`69 it / 755 KB`** |

*Note: the `ULX3S-85F` v8 board `.bit` uses a separate OSS CAD Suite `2026-12-30` build (`make ulx3s-v8`); see [docs/board_flash.md](docs/board_flash.md) and report Section 14.*

### ASIC SKY130A Block Layouts (`LibreLane v2.4.2`, `v5_sky130`, `@50 MHz`, not re-run in `v6c–v8`)

| Block | `.gds` Size | Die (`µm` / `mm²`) | Std Cells (`diodes`) | DRC (Route / Magic / KL) | Netgen LVS | Setup WNS (`SS`) | Hold WNS (`FF`) | Power (`TT`) | Antenna (`nets / pins`) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`netcore_parser_512b`** | `11.2 MB` | `560.0 × 560.0` (`0.3136`) | `9,872` (`2,732`) | **`0 / 0 / 0`** | **`0`** | **`+0.583 ns`** (`0` vio) | **`+0.105 ns`** | `4.30 mW` | **`0 / 0` (CLOSED)** |
| **`lpm_ipv4_lookup`** | `20.4 MB` | `445.17 × 455.89` (`0.2029`) | `14,436` (`4,281`) | **`0 / 0 / 0`** | **`0`** | **`+6.489 ns`** (`0` vio) | **`+0.108 ns`** | `11.40 mW` | **`2 / 2` (`−90%`)** |
| `netcore_x1_top` (full chip) | — | `16 KB beat_mem` | Macro req | — | — | — | — | — | Needs `16× 1 KB` SRAM |

---

## Chip Design Agent Workflow

Adapted from MIT [`hdl-tools/digital-chip-design-agents`](https://github.com/hdl-tools/digital-chip-design-agents) for open-source verification and honest reporting:

- [`design_state.json`](design_state.json) (`format_version: "1.5"`) — tracks `architecture.candidates` (`baseline_async_ff` → `hardened_v8_fwft_dpram_desc_fifo`), domain sign-offs (`rtl`, `verification_status`, `synthesis`, and **`sta.signoff: true`**; `pd.signoff: false` and `dft.signoff: false`), archived `FR-V2-001` through `FR-V8-001`, open `FR-V5-002`, and canonical `history[]` retry strategies.
- [`rtl/filelist.f`](rtl/filelist.f) — relative-path, zero-comment inventory of all `12` RTL modules.
- Custom skill `netcore-x1-chip-flow` — encodes `make env`, `AGENTS.md` no-comment enforcement, `merge_ecp5_lsr.py`, `router2` checkpointing, and `failure_class -> retry_strategy` triage.

---

## Interactive Web Showcase

- **Live Deployment:** https://netcore-x1-chip.vercel.app *(auto-deploys from `main`)*
- Zero-build static app in [`web/`](web/) (visual showcase synced to `v8` metrics: T1 = 17 cycles, clk 55.73 / cfg 150.69 MHz, 755 KB `.bit`, ULX3S board + soak builds, throughput benchmarks, P4 16/16, and a new **Roadmap** section).

---

## Roadmap

Development ideas with feasibility, risks, and verification plans live in [docs/roadmap.md](docs/roadmap.md). Current priorities: (1) flash and validate the two ULX3S-85F `.bit` files on a real board, (2) CI regression gate is active on GitHub (PR #5 runs passed), (3) Deep Verification Phase 2 (`--cover`/induction, fuzz/scoreboard, RTL-vs-P4 differential) and `nextpnr-ecp5` STA re-run after the `2b6ff21` TCAM atomic-read fix, (4) close SKY130A `FR-V5-002` and attempt full-chip GDS with `16 × 1 KB` SRAM macros, (5) add QinQ forwarding with P4 parity, then (6) L2 FCS-32, `32`-entry LPM, and 1-beat throughput profiling. Idea 4 (`u_tcam` `l2→l3` split) was tried and reverted (report Section 19). Explicit non-goals (`250 MHz` on ECP5, SerDes, PCIe, cipher/AI engines, VOQ/WFQ, IPv6/VXLAN) stay out of scope.

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `14` | `filelist.f`, `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`asic/sky130/`](asic/sky130/) | `2` | LibreLane v2.4.2 configs: `netcore_parser_512b/config.json`, `lpm_ipv4_lookup/config.json` |
| [`fpga/`](fpga/) | `5` | `ecp5_timing_wrap.v` (25-pin `DCCA`), `ulx3s_85f_top.v`, `ulx3s_85f_soak_top.v`, `ulx3s_pll.v`, `ulx3s_85f.lpf` |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` (`802.1Q` VLAN parity), `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `9` | `formal_lpm_mask.v`, `formal_parser_512b.v`, `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_tcam_acl.v`, `formal_deparser.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
| [`scripts/`](scripts/) | `8` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `merge_ecp5_lsr.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, icons (static showcase, includes Roadmap section) |
| [`docs/`](docs/) | `5 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), [board_flash.md](docs/board_flash.md), [board_test_checklist.md](docs/board_test_checklist.md), [roadmap.md](docs/roadmap.md), animated SVGs |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |
| [`.github/workflows/`](.github/workflows/) | `1` | `ci.yml` — `verify` job (no-comment, lint, formal, sim, vectors) and `p4` job (Docker `p4lang/p4c:latest` BMv2 diff) |
| [`design_state.json`](design_state.json) | `1` | Closed-loop pipeline state (`format_version: "1.5"`) |

---

## Quick Start

```sh
make env
make clean && make check-comments && make verify-hdl && make synth-ecp5
/usr/bin/python3 scripts/gen_test_vectors.py
python3 scripts/run_bmv2_check.py
```

`run_bmv2_check.py` automatically runs `p4lang/p4c:latest` via Docker when native `p4c`/`simple_switch` are absent on the host.

CI regression gate: `.github/workflows/ci.yml` runs the same checks on push, pull request, and manual dispatch (`make env`, `check_no_comments.py`, `make lint`, `make formal`, `make sim`, `gen_test_vectors.py`, then `run_bmv2_check.py` in a `p4` job). Run the equivalent locally with `make verify` (HDL checks only; P4 is separate).

v8 ULX3S-85F board build (default `V6B_TOOLS=/tmp/oss/oss-cad-suite/bin`; override with `V6B_TOOLS=` to use `PATH`):

```sh
make v6b-env
make ulx3s-v8
make ulx3s-v8-soak
```

Legacy wrapper target remains available (`make v6b-wrap`). Board build, soak test (UART counters), and flash steps: [docs/board_flash.md](docs/board_flash.md).

SKY130A block `.gds` (via Docker `ghcr.io/librelane/librelane:2.4.2` with `sky130A` mounted at `/pdk`; not installed natively on this VM):

```sh
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v5_sky130 --overwrite asic/sky130/netcore_parser_512b/config.json
librelane --manual-pdk --pdk-root /pdk --pdk sky130A --run-tag v5_sky130 --overwrite asic/sky130/lpm_ipv4_lookup/config.json
```

---

## Verification Status

### Current Host Run (2026-12-30, Hardened v8, Ubuntu 24.04 Apt + Docker; Phase 1 audit 2027-01-01)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `43` code files scanned, `0` violations (re-run 2027-01-01) |
| Verilog &amp; Verilator lint | `iverilog 12.0` / `verilator 5.020` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** (re-run 2027-01-01) |
| RTL elaboration | `yosys 0.33` | **PASS** | `3,540` RTL cells, `$memrd=3`, `$memwr_v2=3`, `248.53 MB`, hash `259f0bb412` (re-run 2027-01-01) |
| ECP5 core synth + LSR | `yosys 0.33 synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `43,627` cells (`−611` vs v8; `17,722 LUT4`, `22,855 FF`, `487 CCU2C`, `623 L6MUX21`, `1,859 PFUMX`, `66 DPR16X4`, `15 DP16KD`), `770.88 MB` (re-run 2027-01-01) |
| Wrap P&amp;R + Bitstream | `nextpnr-ecp5 0.6` (`s2_a025`) + `ecppack 1.4` | **FAIL clk@50 (`FR-V9-001`)** | `44,647` wrap cells (`−620` vs v8), `90` iters (`365.61s`), `545,244` wires, `0` ov, `0` err; **`clk 41.54` (FAIL, `−4.072 ns`) / `cfg 120.02 MHz` (PASS)**, `750 KB .bit` (pre-`2b6ff21` v8 was `55.73 / 150.69 MHz`; report Section 21b) |
| ULX3S-85F board (`v8`) | OSS CAD Suite `2026-12-30`: `yosys 0.72+157` / `nextpnr-ecp5 0.11.1-257` / `ecppack 1.4-94` | **PASS (pre-`2b6ff21`)** | `41,427` cells (`16,268 LUT4`, `23,333 FF`, `322 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `466.59 MB`; `seed=2, alpha=0.25`, `29` iters, `492,013` wires, `0` ov, `130.07s`; **`clk_100 126.10` / `clk_50 50.15 MHz` PASS**; `716,516 B` (`700 KB`) board `.bit` |
| Formal BMC + COVER | `yosys-smtbmc -s z3 --unroll` (`yosys 0.33`, `z3 4.8.12`) | **PASS (12/12)** | `9/9` non-vacuous BMC + `3/3` COVER (`15/15` covers reached: `parser 3/3 d=4`, `pkt_buffer 8/8 d=12`, `tcam_acl 4/4 d=6`); `lpm_mask d=7`, `stage1 d=10`, `stage2 d=8`, `deparser d=6`, `cdc_fifo d=12` (multiclock), `rst_sync d=12` (report Section 21a) |
| RTL simulations | `iverilog 12.0` + `vvp` (6 testbenches, 2027-01-02) | **PASS (111/111)** | `T1 = 17` cycles, `T13` TCAM atomic snapshot PASS (failed on pre-fix `main`), `beats=748 drops=9 aborts=3 tx_pkts=50` |
| Throughput benchmarks (`tb_netcore_x1_top`) | `iverilog 12.0` + `vvp` (re-run 2027-01-02) | **MEASURED** | 8-beat `0.7201` beat/cycle; 1-beat 64B `0.2484` pkt/cycle (`12.421 Mpps` / `8.347 Gbps` line-equiv @ `50 MHz`); low `m_tready`: `142` in/out, `0` drops |
| ULX3S-85F board (`.bit`) | OSS CAD Suite `2026-12-30` | **PASS (build)** | `41,427` cells, `seed=2, alpha=0.25`, `29` iters, `0` ov; `clk_100 126.10` / `clk_50 50.15 MHz` PASS; `716,516 B` (`.bit`) |
| ULX3S-85F soak (`.bit`) | OSS CAD Suite `2026-12-30` | **PASS (build)** | `36,536` cells, `23` iters, `0` ov; `clk_100 118.18` / `clk_50 56.58 MHz` PASS; `657,018 B` (`.bit`); functional sanity sim `rx=2961 tx=2888 drop=58 abort=12 crc=46`; not flashed on hardware |
| Vector check | `/usr/bin/python3` + `Scapy 2.5.0` (re-run 2027-01-01) | **PASS** | `9/9` exact byte match (incl. `VLAN_TCP` and `VLAN_anomaly`), `errors=0` |
| P4 BMv2 (`802.1Q` parity) | Docker `p4lang/p4c:latest` (`p4c 1.2.5.20`, `simple_switch 1.15.9`) | **PASS (16/16)** | `9/9` fwd byte-exact (incl. `VLAN1/VLAN2`), `7/7` drops suppressed (incl. QinQ `0x8100`/`0x88A8`, VLAN-ARP), `errors=0`; native host `p4c` `MISSING` |
| SKY130A `.gds` | `LibreLane 2.4.2` (`sky130A`) | **NOT RE-RUN** | Not re-run in `v6c–v8`; `v5_sky130` results retained (`FR-V5-002` open) |
| Docs & web sync (2027-01-01) | `check_no_comments.py` | **PASS** | `41` files, `0` violations; HDL tools `MISSING` on that host, so no new hardware run (report Section 17) |
| CI regression gate (`.github/workflows/ci.yml`, 2027-01-01) | GitHub Actions `ubuntu-24.04` + `p4lang/p4c:latest` | **PASS** | PR #5 runs `53075926749` (`push`), `53075934789` (`pull_request`), and `53076181391` (`main` merge), plus `2b6ff21` push `53113445217` and PR #6 (`merged`): both `verify` and `p4` jobs green (report Sections 18, 20–21) |

---

## Limitations &amp; Next Steps

| Item | Current Status |
| :--- | :--- |
| ECP5-85F timing (`FR-V9-001` open) | **OPEN (`FAIL clk@50`).** Post-`2b6ff21` `tcam_acl_lookup.v` fixed the torn-read bug and cut wrap cells `45,267 → 44,647`, but chaining the 8:1 `op_mem`/`off_mem` mux after the 56-bit compare in `gen_l1_grp` dropped `clk` from v8's `55.73 MHz` to **`41.54 MHz`** (`−4.072 ns` slack, `cfg_clk = 120.02 MHz` PASS; `s2_a025`, `750 KB` `.bit`). Next: move `op_mem`/`off_mem` select into `l2` (report Section 21b). Nominal `250 MHz` still requires UltraScale+/Versal/Agilex-class silicon. |
| SKY130A antenna &amp; DRVs (`FR-V5-002`) | Open from `v5_sky130`: `netcore_parser_512b` closed `0/0` antenna; `lpm_ipv4_lookup` has `2/2` residual antenna nets plus slew/fanout/cap DRVs. Full-chip flat GDS requires `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros. |
| `ULX3S-85F` `v8` board build | **CLOSED (`PASS`).** `make ulx3s-v8` routes in `nextpnr-ecp5 0.11.1` with `clk_50 = 50.15 MHz` and `clk_100 = 126.10 MHz` (`seed=2, alpha=0.25`). The board wrapper is a self-test harness (PRNG stimulus + LEDs), not a live Ethernet port; see [docs/board_flash.md](docs/board_flash.md). Both board `.bit` files are built but **not yet flashed/validated on real hardware**; use [docs/board_test_checklist.md](docs/board_test_checklist.md). |
| Throughput & soak wrapper | **MEASURED (sim) / BUILT (bitstream).** `BENCH1–3` measured `0.7201` beat/cycle (8-beat) and `0.2484` pkt/cycle (1-beat 64B, `12.421 Mpps` @ `50 MHz`). `make ulx3s-v8-soak` builds a `642 KB` `.bit` with `clk_50 = 56.58 MHz`; a temporary simulation sanity-check matched `drop = crc + abort`. Not replaced by live traffic tests. |
| Next steps | See [docs/roadmap.md](docs/roadmap.md): hardware bring-up, CI gate, SKY130A closure, ECP5 `u_tcam` stage split, QinQ, L2 FCS-32, LPM-32, 1-beat throughput profiling. |
| External IP &amp; out-of-scope | CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20, CMS/INT8, VOQ/WFQ/ECN/PFC, QinQ forwarding, IPv6/VXLAN, DFT scan/BIST, and analog CDC MTBF remain out of scope. |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — zero comments in code, env checks, realistic hardware standards, feasibility checks, and honest reporting.
- [design_state.json](design_state.json) · [docs/architecture.md](docs/architecture.md) · [docs/spec_matrix.md](docs/spec_matrix.md) · [docs/board_flash.md](docs/board_flash.md) · [docs/board_test_checklist.md](docs/board_test_checklist.md) · [docs/roadmap.md](docs/roadmap.md) · [reports/verification_report.md](reports/verification_report.md)
