<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core (v8)" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-802.1Q%20VLAN%20parity-047857?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-42%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-119%20PASS%20(T1%3D17%20cyc)-047857?style=flat-square)](reports/verification_report.md)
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
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--next-steps"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and **P4_16 (`v1model`)** reference with **802.1Q VLAN parity** for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (`512b` AXI-Stream @ `250 MHz` nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate). **Hardened v8** closes **ECP5-85F timing above `50.00 MHz` (`sta.signoff = true`)** under Ubuntu 24.04 apt `yosys 0.33` / `nextpnr-ecp5 0.6` (`router2`, `0 warnings, 0 errors`): **`clk = 55.73 MHz` (`+2.056 ns` slack)** and **`cfg_clk = 150.69 MHz` (`+13.364 ns` slack)** in a **`755 KB`** compressed `.bit` (`45,267` wrapped cells, `66 TRELLIS_DPR16X4`, `15 DP16KD`, `0 DSP`, **`T1 = 17` cycles**). **BMv2 P4 (`p4lang/p4c:latest` Docker)** passes **`16/16`** including single-tag `802.1Q` (`0x8100`) and QinQ drop parity.

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims remain removed. Every resource, Fmax, power, `.bit`, and `.gds` figure below comes directly from executed tools (`2026-12-29 / 2026-12-30`). See [docs/architecture.md](docs/architecture.md) and [reports/verification_report.md](reports/verification_report.md).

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
- Zero-build static app in [`web/`](web/) (visual showcase updated to `v8` metrics: T1 = 17 cycles, clk 55.73 / cfg 150.69 MHz, 755 KB .bit, P4 16/16).

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `14` | `filelist.f`, `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`asic/sky130/`](asic/sky130/) | `2` | LibreLane v2.4.2 configs: `netcore_parser_512b/config.json`, `lpm_ipv4_lookup/config.json` |
| [`fpga/`](fpga/) | `4` | `ecp5_timing_wrap.v` (25-pin `DCCA`), `ulx3s_85f_top.v`, `ulx3s_pll.v`, `ulx3s_85f.lpf` |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` (`802.1Q` VLAN parity), `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `7` | `formal_lpm_mask.v`, `formal_parser_512b.v`, `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
| [`scripts/`](scripts/) | `8` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `merge_ecp5_lsr.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, icons |
| [`docs/`](docs/) | `4 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), [board_flash.md](docs/board_flash.md), [board_test_checklist.md](docs/board_test_checklist.md), animated SVGs |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |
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

### Current Host Run (2026-12-30, Hardened v8, Ubuntu 24.04 Apt + Docker)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `42` code files scanned, `0` violations |
| Verilog &amp; Verilator lint | `iverilog 12.0` / `verilator 5.020` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys 0.33` | **PASS** | `3,463` RTL cells, `$memrd=3`, `$memwr_v2=3`, `246.54 MB`, hash `0251efbbbb` |
| ECP5 core synth + LSR | `yosys synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `44,238` cells (`17,941 LUT4`, `22,777 FF`, `487 CCU2C`, `66 DPR16X4`, `15 DP16KD`), `794.21 MB` |
| Wrap P&amp;R + Bitstream | `nextpnr-ecp5 0.6` (`s3_a25`) + `ecppack 1.4` | **PASS** | `69` iters (`277.50s`), `543,577` wires, `0` ov, `0 warn/0 err`; **`clk 55.73 / cfg 150.69 MHz`**, `755 KB .bit` |
| ULX3S-85F board (`v8`) | OSS CAD Suite `2026-12-30`: `yosys 0.72+157` / `nextpnr-ecp5 0.11.1-257` / `ecppack 1.4-94` | **PASS** | `41,427` cells (`16,268 LUT4`, `23,333 FF`, `322 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `466.59 MB`; `seed=2, alpha=0.25`, `29` iters, `492,013` wires, `0` ov, `130.07s`; **`clk_100 126.10` / `clk_50 50.15 MHz` PASS**; `716,516 B` (`700 KB`) board `.bit` |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` | **PASS (7/7)** | `parser d=4`, `lpm_mask d=7`, `pkt_buffer d=20`, `stage1 d=10`, `stage2 d=8`, `cdc d=20`, `rst d=12` |
| RTL simulations | `iverilog` + `vvp` (7 testbenches) | **PASS (119/119)** | `T1 = 17` cycles, `beats=748 drops=9 aborts=3 tx_pkts=50`; soak tb `10/10` (UART snapshot, counters, sig, LEDs) |
| Vector check | `/usr/bin/python3` + `Scapy 2.5.0` | **PASS** | `7/7` exact byte match, `errors=0` |
| P4 BMv2 (`802.1Q` parity) | Docker `p4lang/p4c:latest` (`p4c 1.2.5.20`, `simple_switch 1.15.9`) | **PASS (16/16)** | `9/9` fwd byte-exact (incl. `VLAN1/VLAN2`), `7/7` drops suppressed (incl. QinQ `0x8100`/`0x88A8`, VLAN-ARP), `errors=0`; native host `p4c` `MISSING` |
| SKY130A `.gds` | `LibreLane 2.4.2` (`sky130A`) | **NOT RE-RUN** | Not re-run in `v6c–v8`; `v5_sky130` results retained (`FR-V5-002` open) |

---

## Limitations &amp; Next Steps

| Item | Current Status |
| :--- | :--- |
| ECP5-85F timing (`FR-V8-001`) | **CLOSED (`PASS`).** `clk = 55.73 MHz` (`+2.056 ns` slack; next path is `u_tcam` Stage-3 mux `17.944 ns`), `cfg_clk = 150.69 MHz` (`+13.364 ns` slack). Nominal `250 MHz` SmartNIC target still requires UltraScale+/Versal/Agilex-class silicon. |
| SKY130A antenna &amp; DRVs (`FR-V5-002`) | Open from `v5_sky130`: `netcore_parser_512b` closed `0/0` antenna; `lpm_ipv4_lookup` has `2/2` residual antenna nets plus slew/fanout/cap DRVs. Full-chip flat GDS requires `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros. |
| `ULX3S-85F` `v8` board build | **CLOSED (`PASS`).** `make ulx3s-v8` routes in `nextpnr-ecp5 0.11.1` with `clk_50 = 50.15 MHz` and `clk_100 = 126.10 MHz` (`seed=2, alpha=0.25`). The board wrapper is a self-test harness (PRNG stimulus + LEDs), not a live Ethernet port; see [docs/board_flash.md](docs/board_flash.md). |
| External IP &amp; out-of-scope | CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20, CMS/INT8, VOQ/WFQ/ECN/PFC, QinQ forwarding, IPv6/VXLAN, DFT scan/BIST, and analog CDC MTBF remain out of scope. |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — zero comments in code, env checks, realistic hardware standards, feasibility checks, and honest reporting.
- [design_state.json](design_state.json) · [docs/architecture.md](docs/architecture.md) · [docs/spec_matrix.md](docs/spec_matrix.md) · [docs/board_flash.md](docs/board_flash.md) · [reports/verification_report.md](reports/verification_report.md)
