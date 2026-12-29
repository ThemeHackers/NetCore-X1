<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core (v3)" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-untagged%20baseline-0c0a09?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-36%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-105%20PASS%20(2026--12--29)-047857?style=flat-square)](reports/verification_report.md)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-5%2F5%20PASS%20(2026--12--29)-047857?style=flat-square)](formal/)
[![ECP5 Synth](https://img.shields.io/badge/ECP5--85F-18%2C211%20LUT4%20%C2%B7%2032%20DPRAM%20%C2%B7%200%20DSP-047857?style=flat-square)](reports/verification_report.md)
[![nextpnr](https://img.shields.io/badge/nextpnr--ecp5-cfg%20151.22%20%2F%20clk%2030.23%20MHz-b45309?style=flat-square)](reports/verification_report.md)
[![BMv2](https://img.shields.io/badge/BMv2-SKIPPED%20(no%20p4c)-64748b?style=flat-square)](p4/)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#key-metrics"><strong>Metrics</strong></a> ·
  <a href="#ecp5-85f-4-stage-synthesis--pr-evolution"><strong>ECP5 P&amp;R</strong></a> ·
  <a href="#interactive-web-showcase"><strong>Web Showcase</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--v4-roadmap"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and **P4_16 (`v1model`)** untagged baseline reference for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (`512b` AXI-Stream @ `250 MHz` nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate). **Hardened v3** adds a **3-stage pipelined LPM (`LPM_LATENCY = 3`)**, a **sync-read FWFT `DPR16X4` async CDC FIFO (`cfg_clk` `2.53×` faster → `151.22 MHz`)**, a **`16 KB` (`256`-beat) packet buffer fitting full `9,216 B` jumbo frames at `0` extra BRAM**, and **single-tag `802.1Q` (`0x8100`) VLAN parsing/patching** with QinQ safe drop.

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims remain removed. Every resource and Fmax figure below comes directly from tools executed on `2026-12-29`. See [docs/architecture.md](docs/architecture.md).

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 v3 Zero-Copy Pipeline, 3-Stage LPM, FWFT DPRAM CDC, 16 KB Buffer, and 802.1Q VLAN" width="100%"/>
</div>

### What Changed in Hardened v3

- **3-stage pipelined LPM (`rtl/lpm_ipv4_lookup.v`, `LPM_LATENCY = 3`):** Atomic Stage-0 snapshot (`match_vec` + `gen_l1`) → Stage 1 (`gen_l2`) → Stage 2 (`gen_l3` + `sel_top` + output register). Eliminated `u_lpm` from the ECP5-85F critical path (`T1` latency `13 → 15` cycles).
- **Sync-read FWFT CDC FIFO (`rtl/cdc_async_fifo.v`):** Separated SDP memory from async reset with a 1-word FWFT prefetch output register (`16` RAM + `1` reg = `17` total). Yosys inferred `32 TRELLIS_DPR16X4`, eliminated `2,016` FF `.CE` fanout pins, and boosted post-route **`cfg_clk` `59.69 → 151.22 MHz` (`2.53×`)**.
- **16 KB Jumbo-Ready Packet Buffer (`BUF_BEAT_DEPTH = 256`, `BUF_LEN_W = 9`):** Quadrupled buffer capacity (`4 KB → 16 KB`) while staying at **`15 DP16KD`** blocks. Forwards full IEEE `9,216 B` jumbo (`144` beats) and exact `16,384 B` frames while preserving zero-deadlock abort drain past `256` beats.
- **Single-tag 802.1Q VLAN (`0x8100 → 0x0800`):** Parser `s_hdr_data` (`320b`, unused VLAN `sport` sliced out for `0` Verilator warnings) muxes `+4 B` IPv4/L4 fields into the shared checksum tree, drops QinQ (`0x88A8` / nested `0x8100`), preserves `TCI`, and propagates `PHV_VLAN [194]` → `DESC_VLAN [135]` into the deparser's `+4 B` patch mux. *(Honest STA finding: adding the `+4 B` mux moved the single-cycle `clk` critical path into `u_parser` at `30.23 MHz`.)*

---

## Key Metrics

| Parameter | Value | Basis / Notes |
| :--- | :--- | :--- |
| **Core datapath** | Single-pipe, `512b` AXI-Stream + `s_tuser` | Standard 100G FPGA SmartNIC width |
| **Nominal core clock** | `250 MHz` target *(SmartNIC FPGA class)* | `512 × 250e6 = 128.0 Gbps` raw internal bandwidth |
| **ECP5-85F post-route Fmax** | **`cfg_clk: 151.22 MHz`** · **`clk: 30.23 MHz`** | Measured via `nextpnr-ecp5` `router2` (`LFE5U-85F-6CABGA381`, `0` overuse) |
| **100GbE 64B line rate** | `148.81 Mpps` | `100e9 / ((64 + 20) × 8)` (64B + 7B pre + 1B SFD + 12B IFG) |
| **Metadata widths** | `PHV_W = 195b` · `DESC_W = 136b` | Includes `PHV_VLAN [194]` → `DESC_VLAN [135]` |
| **ACL TCAM** | `4 × 16` = `64` active (`×2` shadows = `128`) | Register-based, balanced 3-stage priority tree (`TCAM_LATENCY = 4`) |
| **IPv4 LPM table** | `16` unpacked prefixes (`LPM_LATENCY = 3`) | Atomic Stage-0 snapshot, `0` ROM, `0` DSP |
| **Packet buffer** | **`256 × 512b` (`16,384 B`)**, `16` slots | **`15 DP16KD`**; forwards `9,216 B` jumbo & exact `16 KB`; `>16 KB` aborts cleanly |
| **Control-plane CDC** | **`32 TRELLIS_DPR16X4`** FWFT (`16+1 × 126b`) | Gray-code pointers, 2-FF sync, explicit `valid[123]` delete bit |
| **CSR telemetry** | `8 × 32b` read-only + `csr_clr` | `RX`, `TX`, `DROP`, `ABORT`, `BP`, `TCAM_HITS`, `CDC_CMDS`, `STATUS` |

---

## ECP5-85F 4-Stage Synthesis &amp; P&amp;R Evolution

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F 4-Stage Resource Evolution and Post-Route STA" width="100%"/>
</div>

| Metric | Baseline (Async FF) | BRAM v1 | Hardened v2 + LSR | **Hardened v3 + DPRAM** | Δ vs Baseline |
| :--- | ---: | ---: | ---: | ---: | ---: |
| Peak RAM (Yosys) | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | **`1,086.20 MB`** | **`−73.2%`** |
| Total cells | `113,628` | `58,660` | `47,814` | **`44,803`** | **`−60.6%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | **`18,211` (`21.8%`)** | **`−65.2%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | **`24,131` (`28.9%`)** | **`−57.2%`** |
| `TRELLIS_DPR16X4` | `0` | `0` | `0` | **`32`** | FWFT CDC RAM |
| `CCU2C` carry chains | `1,838` | `1,841` | `640` | **`649`** | **`−64.7%`** |
| `MULT18X18D` (DSP) | `1` | `1` | `0` | **`0`** | **`−100%`** |
| `DP16KD` BRAM (`/ 208`) | `0` (`0.0%`) | `15` (`7.2%`) | `15` (`7.2%`) | **`15` (`7.2%`)** | **`4×` buffer (`16 KB`)** |
| Control sets | — | — | `5,241 → 276` | **`263`** | `LSR_LUT4: 5,623 → 2` |
| `nextpnr cfg_clk` | — | — | `59.69 MHz` | **`151.22 MHz`** | **`2.53×` faster** |
| `nextpnr clk` | — | Incomplete | `31.40 MHz` | **`30.23 MHz`** | crit → `u_parser` |

Full P&amp;R breakdown (checkpointed place/route, critical paths, wrapper utilization, logfile hashes) is in [reports/verification_report.md](reports/verification_report.md).

---

## Interactive Web Showcase

- **Live Deployment:** https://netcore-x1-chip.vercel.app *(auto-deploys from `main`)*
- Zero-build static app in [`web/`](web/) featuring the **16-node interactive graph**, **Packet Simulator** (`802.1Q VLAN`, `s_tuser`, `>16 KB` abort), **RFC 1624 Calculator**, **4-Stage ECP5-85F Synthesis &amp; STA**, **CDC Command Encoder**, and **Verification Proof Matrix**.

Preview locally:

```sh
python3 -m http.server -d web 8080
```

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `13` | `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`fpga/`](fpga/) | `1` | `ecp5_timing_wrap.v` (25-pin `DCCA` global-clock wrapper) |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` *(untagged baseline)*, `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `5` | `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
| [`scripts/`](scripts/) | `8` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `merge_ecp5_lsr.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, `favicon.ico`, `favicon.svg`, `apple-touch-icon.png` |
| [`docs/`](docs/) | `2 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), animated SVGs (`hero.svg`, `pipeline.svg`, `ecp5-bram-impact.svg`) |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |

---

## Quick Start

```sh
make env
make clean && make check-comments && make verify-hdl && make synth-ecp5
make pnr-ecp5
```

---

## Verification Status

### Current Host Run (2026-12-29, Hardened v3, Linux VM)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `36` code files scanned, `0` violations |
| Verilog lint | `iverilog -g2005 -Wall` (`12.0`) | **PASS** | `0` warnings, `0` errors |
| Verilator lint | `verilator --lint-only -Wall` (`5.020`) | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys` (`0.33`) | **PASS** | `3,148` RTL cells, `0` processes, `2` memories, hash `e959d760ff` |
| ECP5 synthesis + LSR | `yosys synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `18,211 LUT4`, `24,131 FF`, `32 DPR16X4`, `15 DP16KD`, `0 DSP`, hash `7e7d92ccef` |
| Place &amp; Route | `nextpnr-ecp5` (`0.6`, `router2`, `DCCA`) | **PASS (clk < 50)** | `0` overuse (`126` iters, `441.18s`); **`cfg_clk 151.22 MHz`, `clk 30.23 MHz`** |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` (`z3 4.8.12`) | **PASS (5/5)** | `pkt_buffer d=20`, `stage1 d=8`, `stage2 d=8`, `cdc_fifo d=20` (FWFT), `rst_sync d=12` |
| RTL simulations | `iverilog` + `vvp` (6 testbenches) | **PASS (105/105)** | `tb_parser=28`, `tb_cdc=7`, `tb_tcam=11`, `tb_s1=7`, `tb_s2=11`, `tb_top=41` (`beats=748, drops=9, aborts=3, tx_pkts=50`, `T1=15 cyc`) |
| Vector check | `Python 3.12.16` + `Scapy 2.8.0` | **PASS** | `7/7` exact byte match, `errors=0` |
| P4 BMv2 parity | `p4c` / `simple_switch` | **SKIPPED** | Tool absent on 2026-12-29 host (`p4/netcore_x1.p4` remains untagged baseline from 2026-12-27 `11/11` PASS) |

---

## Limitations &amp; v4 Roadmap

| Item | Current Status |
| :--- | :--- |
| `clk` critical path (`u_parser`) | `u_lpm` is no longer critical; `33.1 ns` (`30.23 MHz`) sits inside the single-cycle `802.1Q` mux + IPv4 checksum tree in `netcore_parser_512b.v`. **v4 target:** split parser into 2 pipeline stages; target UltraScale+/Versal/Agilex for `250 MHz`. |
| P4_16 VLAN parity | `p4/netcore_x1.p4` was left at the **untagged baseline** because `p4c` / `simple_switch` are absent on this host. |
| Jumbo &amp; QinQ scope | Forwards IEEE `9,216 B` jumbo (`144` beats) and exact `16,384 B`; aborts `>16,384 B` cleanly. Supports single-tag `802.1Q` (`0x8100 → 0x0800`); drops QinQ (`0x88A8`/nested `0x8100`), IPv6, and IPv4 options safely. |
| Out-of-scope external IP | 100GbE MAC/RS-FEC/SerDes, PCIe/DMA/RDMA, AES-GCM/ChaCha20 ciphers, CMS/INT8 anomaly engine, multi-queue VOQ/WFQ/ECN/PFC, analog CDC MTBF, and ASIC PDK sign-off. |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — zero comments in code, env checks, realistic hardware standards, feasibility checks, and honest reporting.
- [docs/architecture.md](docs/architecture.md) · [docs/spec_matrix.md](docs/spec_matrix.md) · [reports/verification_report.md](reports/verification_report.md)
