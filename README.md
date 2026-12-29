<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-v1model-0c0a09?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-36%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Sim](https://img.shields.io/badge/Icarus%20Sim-96%20PASS%20(2026--12--29)-047857?style=flat-square)](reports/verification_report.md)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-5%2F5%20PASS%20(2026--12--29)-047857?style=flat-square)](formal/)
[![ECP5 Synth](https://img.shields.io/badge/ECP5--85F-20%2C038%20LUT4%20%C2%B7%200%20DSP-047857?style=flat-square)](reports/verification_report.md)
[![nextpnr](https://img.shields.io/badge/nextpnr--ecp5-31.40%20%2F%2059.69%20MHz-b45309?style=flat-square)](reports/verification_report.md)
[![BMv2](https://img.shields.io/badge/BMv2-11%2F11%20(2026--12--27)-0284c7?style=flat-square)](p4/)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#key-metrics"><strong>Metrics</strong></a> ·
  <a href="#ecp5-85f-synthesis--pr-evolution"><strong>ECP5 P&amp;R</strong></a> ·
  <a href="#interactive-web-showcase"><strong>Web Showcase</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--scope"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and aligned **P4_16 (`v1model`)** reference model for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (512-bit AXI-Stream @ 250 MHz nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate), hardened with dual `rst_sync` reset synchronizers, `s_tuser` / oversize `>4,096 B` zero-deadlock abort drain, an `8×32b` telemetry CSR bank, balanced `0-DSP` combinational trees, and completed `nextpnr-ecp5` place-and-route STA.

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims and the unused legacy 128-bit parser (`netcore_parser_128b.v`) have been removed. See [docs/architecture.md](docs/architecture.md) for the exact scope, external boundary, and engineering budget.

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 Zero-Copy Pipeline, Dual rst_sync, Abort Path, and CSR Telemetry" width="100%"/>
</div>

### Key Hardware Invariants

- **True zero-copy beat 0:** All frame beats (`0..N`) are stored in `pkt_buffer_ctrl` (`64 × 512b = 4,096 B`, `15 DP16KD`). Raw 512-bit beat 0 is never replicated inside pipeline registers or the descriptor FIFO.
- **Compact metadata widths:** `PHV_W = 194b` (`−75.8%` vs `801b`) carries only live fields across Stages 1–2; `DESC_W = 135b` (`−83.1%` vs `801b`) feeds the deparser.
- **No-overflow guarantee:** Each accepted beat 0 allocates 1 of 16 slots in `pkt_buffer_ctrl` and emits 1 descriptor into the 16-deep `desc_mem`, freeing its slot only in `S_FREE` (`in_flight + desc_cnt + deparser_active == allocated_slots <= 16`).
- **Loop-free backpressure & zero-deadlock abort drain:** `s_tready = in_abort_drain ? 1'b1 : (~buf_beat_full & (~beat_is_first | ~buf_alloc_empty))` never depends combinationally on `m_tready`. Oversize frames (`> 4,096 B` / past beat 63) and `s_tuser` MAC errors commit with `commit_err = 1`, sink trailing beats cleanly, discard silently with `abort_pulse`, and free the slot.
- **Dual `rst_sync` reset domain isolation:** Async-assert / sync-deassert 2-FF synchronizers (`rtl/rst_sync.v`) sit inside `netcore_x1_top` for both `clk` and `cfg_clk` (Z3 BMC `d=12` PASS).
- **8×32b CSR telemetry bank:** Read-only counters (`RX_PKTS`, `TX_PKTS`, `DROP_PKTS`, `ABORT_PKTS`, `BP_CYCLES`, `TCAM_HITS`, `CDC_CMDS`) plus live `STATUS` with synchronous `csr_clr`.
- **End-to-end drop-lock & OR-only tags:** Drops lock `drop = 1`, zero `egress_port`, suppress offload tags, and free all beats. `offload_flags[1:0]` uses OR-only semantics (`bit 0` = crypto tag, `bit 1` = anomaly tag).

---

## Key Metrics

| Parameter | Value | Basis / Notes |
| :--- | :--- | :--- |
| **Core datapath** | Single-pipe, `512b` AXI-Stream + `s_tuser` | Standard 100G FPGA SmartNIC width |
| **Nominal core clock** | `250 MHz` target *(SmartNIC FPGA class)* | `512 × 250e6 = 128.0 Gbps` raw internal bandwidth |
| **ECP5-85F post-route Fmax** | `clk: 31.40 MHz` · `cfg_clk: 59.69 MHz` | Measured via `nextpnr-ecp5` `router2` (`LFE5U-85F-6CABGA381`, `0` overuse) |
| **100GbE 64B line rate** | `148.81 Mpps` | `100e9 / ((64 + 20) × 8)` (64B + 7B pre + 1B SFD + 12B IFG) |
| **Peak header rate @ 250 MHz** | `250 Mpps` (1 pkt/cycle beat-0) | `1.68×` headroom over 100GbE 64B line rate |
| **ACL TCAM** | `4 × 16` = 64 active (`×2` shadows = 128) | Register-based, balanced 3-stage priority tree (`TCAM_LATENCY = 4`) |
| **IPv4 LPM table** | `16` unpacked prefixes (`plen 0..32`) | Precomputed write masks, 4-stage binary tree (`0` ROM, `0` DSP) |
| **Policy-tag exact table** | `16` unpacked `{dst_ip, dport}` entries | Parallel `\|match_vec`; sets tag `bit 0` only |
| **Packet buffer** | `64 × 512b` (`4,096 B`), `16` slots | `15 DP16KD`; fits `1,518 B / 1,522 B` MTU & `4,096 B` exact; `>4 KB` aborts cleanly |
| **Control-plane CDC** | `16 × 126b` async FIFO (`cfg_clk → clk`) | Gray-code pointers, 2-FF sync, explicit `valid[123]` delete bit |
| **CSR telemetry** | `8 × 32b` read-only + `csr_clr` | `RX`, `TX`, `DROP`, `ABORT`, `BP`, `TCAM_HITS`, `CDC_CMDS`, `STATUS` |

<details>
<summary><strong>Storage Bit Budget, CDC Command Word &amp; CSR Register Map</strong></summary>

<br/>

| Structure | Dimensions | Bits |
| :--- | :--- | ---: |
| `beat_mem` (`pkt_buffer_ctrl`) | `64 × 512` | `32,768` |
| `tcam_acl_lookup` (2 shadow sets) | `128 × (56 key + 56 mask + 1 vld + 2 op + 2 off)` | `14,976` |
| `desc_mem` (`netcore_x1_core`) | `16 × 135` | `2,160` |
| `cdc_async_fifo` | `16 × 126` | `2,016` |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | `784` |
| `stage1` delay registers | `4 × 194` | `776` |
| `lpm_ipv4_lookup` | `16 × (32 + 6 + 8 + 1)` (+512 precomputed mask) | `752 (+512)` |
| `stage2` delay registers | `2 × 194` | `388` |
| CSR telemetry counters | `7 × 32` (+ combinational `status_word`) | `224` |

**CDC Command Word (`CMD_W = 126b`):** `[125:124]` `kind` (`0`=TCAM, `1`=SWAP, `2`=LPM, `3`=CRYPTO), `[123]` `valid` (`1`=install, `0`=delete).

**CSR Map (`csr_addr[2:0]`):** `0` `RX_PKTS`, `1` `TX_PKTS`, `2` `DROP_PKTS`, `3` `ABORT_PKTS`, `4` `BP_CYCLES`, `5` `TCAM_HITS`, `6` `CDC_CMDS`, `7` `STATUS` (`{20'd0, in_abort_drain, dbg_offload, desc_cnt, dbg_active_shadow, cdc_rd_empty_i, buf_beat_full, buf_alloc_empty}`).

</details>

---

## ECP5-85F Synthesis &amp; P&amp;R Evolution

Across three stages on `yosys 0.33 synth_ecp5` (`LFE5U-85F-6CABGA381`) plus `scripts/merge_ecp5_lsr.py` (deduplicating `5,042` redundant `LSR_LUT4` inverters without touching `PFUMX`/`CCU2C`), LUT4 count dropped **`−61.7%`**, `MULT18X18D` dropped to **`0`**, control sets collapsed **`5,241 → 276` (`−94.7%`)**, HeAP legalisation fell from **`>10m` timeout to `25.54s`**, and **`nextpnr-ecp5 router2` completed full routing with `0` overuse**:

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F 3-Stage Resource Evolution and Post-Route STA" width="100%"/>
</div>

| Metric | Baseline (Async FF) | BRAM v1 (2026-12-27) | Hardened v2 + LSR Dedup | Δ vs Baseline |
| :--- | ---: | ---: | ---: | ---: |
| Peak RAM (Yosys) | `4,045.76 MB` | `2,012.45 MB` | **`1,031.49 MB`** | **`−74.5%`** |
| Total cells | `113,628` | `58,660` | **`47,814`** | **`−57.9%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | **`20,038` (`24.0%`)** | **`−61.7%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | **`25,392` (`30.4%`)** | **`−55.0%`** |
| `CCU2C` carry chains | `1,838` | `1,841` | **`640`** | **`−65.2%`** |
| `MULT18X18D` (DSP) | `1` | `1` | **`0`** | **`−100%`** |
| `DP16KD` BRAM (`/ 208`) | `0` (`0.0%`) | `15` (`7.2%`) | **`15` (`7.2%`)** | **BRAM inferred** |
| Control sets `(CLK,CE,LSR)` | — | — | **`5,241 → 276`** | **`−94.7%`** |
| Post-route Fmax (`nextpnr`) | — | Incomplete | **`clk 31.40 / cfg 59.69 MHz`** | `0` overuse (`38` iters) |

Full P&amp;R breakdown (critical paths, wrapper utilization, logfile hashes) is in [reports/verification_report.md](reports/verification_report.md).

---

## Interactive Web Showcase

- **Live Deployment:** https://netcore-x1-chip.vercel.app *(auto-deploys from `main`; note that the GitHub repo `homepage` field still references `netcore-x1.vercel.app` which returns `404`)*
- Zero-build static app in [`web/`](web/) (`index.html`, `styles.css`, `app.js`, icons) featuring the **16-node interactive graph** (incl. `CSR Telemetry` &amp; `Jumbo Abort` trace), **Packet Simulator** (`s_tuser` + `>4,096 B` abort checkboxes), **RFC 1624 Checksum Calculator**, **3-Stage ECP5-85F Synthesis &amp; Post-Route STA**, **CDC Command Encoder**, and **Verification Proof Matrix**.

Preview locally:

```sh
python3 -m http.server -d web 8080
```

Then open `http://localhost:8080`.

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `13` | `netcore_pkg.vh`, `rst_sync.v`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`fpga/`](fpga/) | `1` | `ecp5_timing_wrap.v` (25-pin `DCCA` global-clock wrapper for `nextpnr-ecp5`) |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` (`v1model` golden model, `64/16/16` table sizes), `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `5` | `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v`, `formal_rst_sync.v` |
| [`scripts/`](scripts/) | `8` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `merge_ecp5_lsr.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, `favicon.ico`, `favicon.svg`, `apple-touch-icon.png` |
| [`docs/`](docs/) | `2 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), and `assets/` animated SVGs (`hero.svg`, `pipeline.svg`, `ecp5-bram-impact.svg`) |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |
| Root files | `4` | [AGENTS.md](AGENTS.md), [Makefile](Makefile), `README.md`, `.gitignore` |

---

## Quick Start

### Linux / macOS / WSL

```sh
make env
make clean && make check-comments && make verify-hdl && make synth-ecp5
make pnr-ecp5
```

| Command | Action |
| :--- | :--- |
| `make env` | Check installed HDL, formal, `nextpnr-ecp5`, P4, Python, and Scapy versions |
| `make check-comments` | Enforce zero-comment policy across `36` code files |
| `make lint` | `iverilog -g2005 -Wall` + `verilator --lint-only -Wall` |
| `make yosys` | Full `netcore_x1_top` elaboration, `proc`, `opt`, `check -assert`, `stat` |
| `make formal` | Z3 Bounded Model Checking (`5` harnesses via `scripts/run_formal.py`) |
| `make sim` | Compile and execute all `6` RTL testbenches (`96` checks) |
| `make p4` | Compile `p4/netcore_x1.p4` and run BMv2 `simple_switch` packet diff |
| `make synth-ecp5` | Technology mapping with `yosys synth_ecp5` (`LFE5U-85F`) |
| `make pnr-ecp5` | Synthesize `ecp5_timing_wrap`, run `merge_ecp5_lsr.py`, and route with `nextpnr-ecp5 --router router2` |
| `make verify-hdl` | Run `env`, `lint`, `yosys`, `formal`, and `sim` |
| `make clean` | Remove `build/` artifacts |

### Windows PowerShell

Auto-detects native tools or delegates HDL steps (`make verify-hdl`) to WSL Ubuntu:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_all.ps1 -Clean
```

---

## Verification Status

### Current Host Run (2026-12-29, Linux VM)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `36` code files scanned, `0` violations |
| Verilog lint | `iverilog -g2005 -Wall` (`12.0`) | **PASS** | `0` warnings, `0` errors across all RTL, wrapper & 6 TBs |
| Verilator lint | `verilator --lint-only -Wall` (`5.020`) | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys` (`0.33`) | **PASS** | `3,168` RTL cells (`−14.1%`), `0` processes, `32,768` mem bits, hash `2f206efff4` |
| ECP5 synthesis + LSR | `yosys synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `20,038` `LUT4`, `25,392` `FF`, `640` `CCU2C`, `0` `DSP`, `15` `DP16KD`, hash `f9bef15d27` |
| Place &amp; Route | `nextpnr-ecp5` (`0.6`, `router2`, `DCCA`) | **PASS (clk < 50)** | `0` overuse (`38` iters, `483.67s`); **post-route `clk 31.40 MHz`, `cfg_clk 59.69 MHz`** |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` (`z3 4.8.12`) | **PASS (5/5)** | `pkt_buffer d=20`, `stage1 d=8`, `stage2 d=6`, `cdc_fifo d=20`, `rst_sync d=12` |
| RTL simulations | `iverilog` + `vvp` (6 testbenches) | **PASS (96/96)** | `tb_parser=24`, `tb_cdc=7`, `tb_tcam=11`, `tb_s1=7`, `tb_s2=10`, `tb_top=37` (`beats=195, drops=8, aborts=3, tx_pkts=39`) |
| Vector check | `Python 3.12.16` + `Scapy 2.8.0` | **PASS** | `7/7` exact byte match, `errors=0` |
| P4 BMv2 parity | `p4c` / `simple_switch` | **SKIPPED** | Tool / `p4lang/p4c:latest` absent on 2026-12-29 host (`p4/netcore_x1.p4` unchanged since 2026-12-27 `11/11` PASS) |

---

## Limitations &amp; Scope

| Item | Current Status |
| :--- | :--- |
| Frames `> 4,096 B` | **Zero-deadlock abort drain** (`in_abort_drain` + `buf_head_err` + `abort_pulse`); exact `4,096 B` passes. Forwarding 9 KB requires increasing `BEAT_ADDR_W`. |
| Protocol coverage | Ethernet + IPv4 (`IHL = 5`, no options, no VLAN `0x8100`); non-initial fragments clear `l4_valid` and `dport` |
| Timing closure / Fmax | `nextpnr-ecp5` achieved **`31.40 MHz clk` / `59.69 MHz cfg_clk`** post-route on `LFE5U-85F-6CABGA381`. Closing `250 MHz` requires SmartNIC-class FPGA silicon (UltraScale+/Versal/Agilex) and further pipelining. |
| `cdc_async_fifo` storage | Uses async read (`mem[rd_bin]`), inferring FFs rather than BRAM; analog metastability MTBF is not formally modeled |
| Out-of-scope external IP | 100GbE MAC/RS-FEC/SerDes, PCIe/DMA/RDMA, AES-GCM/ChaCha20 ciphers, CMS/INT8 anomaly engine, multi-queue VOQ/WFQ/ECN/PFC, and NAT/session tables |

---

## Project Rules &amp; Documentation

- [AGENTS.md](AGENTS.md) — mandatory rules: zero comments in all code files, environment check before tests, realistic hardware engineering standards, feasibility checks, and honest reporting.
- [docs/architecture.md](docs/architecture.md) — full architecture, module inventory, bit budget, CDC command format, CSR map, and limitations.
- [docs/spec_matrix.md](docs/spec_matrix.md) — requirement-to-P4-to-RTL-to-test traceability matrix.
- [reports/verification_report.md](reports/verification_report.md) — 2026-12-29 verified run logs, 3-stage ECP5 evolution, `nextpnr-ecp5` post-route breakdown, and baseline history.
