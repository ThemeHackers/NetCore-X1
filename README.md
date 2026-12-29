<div align="center">

<img src="docs/assets/hero.svg" alt="NetCore-X1 — Realistic 100GbE Packet-Processing Core" width="100%"/>

<br/>

[![RTL](https://img.shields.io/badge/RTL-Verilog--2001%2F2005-0c0a09?style=flat-square&logo=verilator&logoColor=e879f9)](rtl/)
[![P4_16](https://img.shields.io/badge/P4__16-v1model-0c0a09?style=flat-square&logo=buffer&logoColor=38bdf8)](p4/netcore_x1.p4)
[![No-Comment](https://img.shields.io/badge/no--comment-32%20files%20%C2%B7%200%20violations-047857?style=flat-square)](scripts/check_no_comments.py)
[![Z3 BMC](https://img.shields.io/badge/Z3%20BMC-4%2F4%20PASS%20(2026--12--27)-047857?style=flat-square)](formal/)
[![BMv2](https://img.shields.io/badge/BMv2-11%2F11%20PASS%20(2026--12--27)-047857?style=flat-square)](p4/)
[![ECP5 Synth](https://img.shields.io/badge/ECP5--85F-15%20DP16KD%20(2026--12--27)-047857?style=flat-square)](reports/verification_report.md)
[![nextpnr](https://img.shields.io/badge/nextpnr--ecp5-incomplete%20(no%20Fmax)-b45309?style=flat-square)](reports/verification_report.md)

<p>
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#key-metrics"><strong>Metrics</strong></a> ·
  <a href="#ecp5-85f-bram-refactor"><strong>ECP5 Impact</strong></a> ·
  <a href="#repository-layout"><strong>Layout</strong></a> ·
  <a href="#quick-start"><strong>Quick Start</strong></a> ·
  <a href="#verification-status"><strong>Verification</strong></a> ·
  <a href="#limitations--scope"><strong>Limitations</strong></a>
</p>

</div>

Synthesizable **Verilog-2001/2005** RTL and aligned **P4_16 (`v1model`)** reference model for a single-pipe **100GbE-class FPGA SmartNIC packet-processing core** (512-bit AXI-Stream @ 250 MHz nominal internal target: `128 Gbps` raw vs `148.81 Mpps` 100GbE 64B line rate).

> [!NOTE]
> **Realistic Scope Only:** All speculative 5 nm / 1 GHz / 800 Gbps / 112G PAM4 SerDes / PCIe Gen6 / 48 MB SRAM / inline cipher / AI anomaly claims and the unused legacy 128-bit parser (`netcore_parser_128b.v`) have been removed. See [docs/architecture.md](docs/architecture.md) for the exact scope, external boundary, and engineering budget.

---

## Architecture

<div align="center">
  <img src="docs/assets/pipeline.svg" alt="NetCore-X1 Zero-Copy Pipeline and Clock-Domain Boundary" width="100%"/>
</div>

### Key Hardware Invariants

- **True zero-copy beat 0:** All frame beats (`0..N`) are stored in `pkt_buffer_ctrl` (`64 × 512b = 4,096 B`). Raw 512-bit beat 0 is never replicated inside pipeline registers or the descriptor FIFO.
- **Compact metadata widths:** `PHV_W = 194b` (`−75.8%` vs `801b`) carries only live fields across Stages 1–2; `DESC_W = 135b` (`−83.1%` vs `801b`) feeds the deparser.
- **No-overflow guarantee:** Each accepted beat 0 allocates 1 of 16 slots in `pkt_buffer_ctrl` and emits 1 descriptor into the 16-deep `desc_mem`, freeing its slot only in `S_FREE` (`in_flight + desc_cnt + deparser_active == allocated_slots <= 16`).
- **Loop-free registered backpressure:** `s_tready = ~buf_beat_full & (~beat_is_first | ~buf_alloc_empty)` depends strictly on registered occupancy and never combinationally on `m_tready`.
- **End-to-end drop-lock:** Any drop (parse error, bad RFC 1812 checksum, `TTL <= 1`, ACL drop, or LPM miss) locks `drop = 1`, zeroes `egress_port`, clears offload tags, and discards all beats through `S_DISCARD → S_FREE`.
- **Offload tag bitmask:** `offload_flags[1:0]` uses OR-only semantics (`bit 0` = crypto policy tag, `bit 1` = anomaly policy tag, `2'b11` = both).

---

## Key Metrics

| Parameter | Value | Basis / Notes |
| :--- | :--- | :--- |
| **Core datapath** | Single-pipe, `512b` AXI-Stream | Standard 100G FPGA SmartNIC width |
| **Nominal core clock** | `250 MHz` target *(not STA-closed)* | `512 × 250e6 = 128.0 Gbps` raw internal bandwidth |
| **100GbE 64B line rate** | `148.81 Mpps` | `100e9 / ((64 + 20) × 8)` (64B + 7B pre + 1B SFD + 12B IFG) |
| **Peak header rate @ 250 MHz** | `250 Mpps` (1 pkt/cycle beat-0) | `1.68×` headroom over 100GbE 64B line rate |
| **ACL TCAM** | `4 × 16` = 64 active (`×2` shadows = 128) | Register-based, balanced 3-stage priority tree (`TCAM_LATENCY = 4`) |
| **IPv4 LPM table** | `16` prefixes (`plen 0..32`) | Parallel CIDR mask, `0` ROM bits (`LPM_LATENCY = 1`) |
| **Policy-tag exact table** | `16` `{dst_ip, dport}` entries | Sets tag `bit 0` only; no inline cipher engine |
| **Packet buffer** | `64 × 512b` (`4,096 B`), `16` slots | Store-and-forward; fits `1,518 B / 1,522 B` MTU (`24` beats) |
| **Control-plane CDC** | `16 × 126b` async FIFO (`cfg_clk → clk`) | Gray-code pointers, 2-FF sync, explicit `valid[123]` delete bit |
| **Open-source ASIC note** | `~50–150 MHz` typical *(not 250 MHz)* | SKY130 / IHP SG13G2 reference expectation |

<details>
<summary><strong>Storage Bit Budget &amp; CDC Command Word Layout</strong></summary>

<br/>

| Structure | Dimensions | Bits |
| :--- | :--- | ---: |
| `beat_mem` (`pkt_buffer_ctrl`) | `64 × 512` | `32,768` |
| `tcam_acl_lookup` (2 shadow sets) | `128 × (56 key + 56 mask + 1 vld + 2 op + 2 off)` | `14,976` |
| `desc_mem` (`netcore_x1_core`) | `16 × 135` | `2,160` |
| `cdc_async_fifo` | `16 × 126` | `2,016` |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | `784` |
| `stage1` delay registers | `4 × 194` | `776` |
| `lpm_ipv4_lookup` | `16 × (32 + 6 + 8 + 1)` | `752` |
| `stage2` delay registers | `2 × 194` | `388` |

**CDC Command Word (`CMD_W = 126b`):**
- `[125:124]` `kind`: `0` = TCAM write, `1` = shadow swap, `2` = LPM write, `3` = crypto write
- `[123]` `valid`: `1` = install/enable, `0` = delete/invalidate
- **TCAM:** `[122]` shadow, `[121:120]` bank, `[119:116]` entry, `[115:114]` op, `[113:112]` offload mask, `[111:56]` key, `[55:0]` mask
- **LPM:** `[122:91]` prefix, `[90:85]` plen, `[84:77]` egress, `[76:73]` index
- **Crypto:** `[122:91]` `dst_ip`, `[90:75]` `dport`, `[74:71]` index

</details>

---

## ECP5-85F BRAM Refactor

Converting `beat_mem` inside `pkt_buffer_ctrl.v` from asynchronous-read flip-flops to synchronous-read 1W1R simple-dual-port BRAM (`15 DP16KD` with `rd_prefetched` and `rd_wr_hazard` protection) cut register/LUT usage and Yosys synthesis cost dramatically in the **2026-12-27** `yosys 0.33 synth_ecp5` run (`LFE5U-85F`, `0` check problems):

<div align="center">
  <img src="docs/assets/ecp5-bram-impact.svg" alt="ECP5-85F Synthesis Impact Before vs After BRAM Refactor" width="100%"/>
</div>

| Metric | Before (async-read FF) | After (sync-read BRAM) | Change |
| :--- | ---: | ---: | ---: |
| Runtime / CPU | `10m55s` (`547.18s` user) | `3m00s` (`153.28s` user) | **`3.6×` faster** |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | **`−50.3%`** |
| Total cells | `113,628` | `58,660` | **`−48.4%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | **`−56.3%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | **`−42.7%`** |
| `DP16KD` BRAM (`/ 208`) | `0` (`0.0%`) | `15` (`7.2%`) | **BRAM inferred** |

Full raw counts (`PFUMX`, `L6MUX21`, `CCU2C`, `MULT18X18D`, logfile hashes) are in [reports/verification_report.md](reports/verification_report.md).

---

## Interactive Web Showcase

The repository includes a static, zero-build showcase in [`web/`](web/) (`index.html`, `styles.css`, `app.js`, icons) featuring:

- **Concept & Philosophy** — realistic scope breakdown and hardware invariants
- **Interactive n8n-style Node Graph** — draggable clock-domain and zero-copy bus canvas with live packet trace
- **Architecture Deep Dive** — bitfield offsets from `rtl/netcore_pkg.vh`, 13-cycle timing breakdown, CDC Gray-code protocol, and external boundaries
- **Module Strip & `⌘ K` Search** — quick filter across concepts, nodes, bitfields, modules, and proofs with dark/light theme and mobile layout
- **Live Demos** — Packet Pipeline Simulator, RFC 1624 Checksum Calculator, ECP5-85F Synthesis Comparison, CDC Command Word Encoder, and Verification Proof Matrix

Preview locally with Python:

```sh
python3 -m http.server -d web 8080
```

Then open `http://localhost:8080`.

---

## Repository Layout

| Path | Count | Contents |
| :--- | :---: | :--- |
| [`rtl/`](rtl/) | `12` | `netcore_pkg.vh`, `cdc_async_fifo.v`, `netcore_parser_512b.v`, `tcam_acl_lookup.v`, `netcore_ma_stage1_acl.v`, `lpm_ipv4_lookup.v`, `netcore_ma_stage2_lpm.v`, `crypto_policy_exact.v`, `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v`, `netcore_x1_top.v` |
| [`p4/`](p4/) | `2` | `netcore_x1.p4` (`v1model` golden model, `64/16/16` table sizes), `rules_bmv2.txt` |
| [`tb/`](tb/) | `6` | `tb_parser_512b.v`, `tb_cdc_async_fifo.v`, `tb_tcam_banked.v`, `tb_stage1_acl.v`, `tb_stage2_lpm_csum.v`, `tb_netcore_x1_top.v` |
| [`formal/`](formal/) | `4` | `formal_pkt_buffer.v`, `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `formal_cdc_fifo.v` |
| [`scripts/`](scripts/) | `7` | `check_no_comments.py`, `gen_test_vectors.py`, `bmv2_packet_diff.py`, `run_bmv2_check.py`, `run_formal.py`, `make_icons.py`, `run_all.ps1` |
| [`web/`](web/) | `6` | `index.html`, `styles.css`, `app.js`, `favicon.ico`, `favicon.svg`, `apple-touch-icon.png` |
| [`docs/`](docs/) | `2 + assets` | [architecture.md](docs/architecture.md), [spec_matrix.md](docs/spec_matrix.md), and `assets/` animated SVGs (`hero.svg`, `pipeline.svg`, `ecp5-bram-impact.svg`) |
| [`reports/`](reports/) | `1` | [verification_report.md](reports/verification_report.md) |
| Root files | `4` | [AGENTS.md](AGENTS.md), [Makefile](Makefile), `README.md`, `.gitignore` |

---

## Quick Start

### Linux / macOS / WSL

```sh
make env
make clean && make verify
```

Additional `Makefile` targets (note that `make verify` runs `env`, `check-comments`, `lint`, `yosys`, `sim`, `gen_test_vectors.py`, and `run_bmv2_check.py`; run `formal` and `synth-ecp5` explicitly):

| Command | Action |
| :--- | :--- |
| `make env` | Check installed HDL, formal, P4, Python, and Scapy versions |
| `make check-comments` | Enforce zero-comment policy across `32` code files |
| `make lint` | `iverilog -g2005 -Wall` + `verilator --lint-only -Wall` |
| `make yosys` | Full `netcore_x1_top` elaboration, `proc`, `opt`, `check -assert`, `stat` |
| `make formal` | Z3 Bounded Model Checking (`scripts/run_formal.py`) |
| `make sim` | Compile and execute all 6 RTL testbenches |
| `make p4` | Compile `p4/netcore_x1.p4` and run BMv2 `simple_switch` packet diff |
| `make synth-ecp5` | Technology mapping with `yosys synth_ecp5` (`LFE5U-85F`) |
| `make verify-hdl` | Run `env`, `lint`, `yosys`, `formal`, and `sim` |
| `make clean` | Remove `build/` artifacts |

### Windows PowerShell

Auto-detects native tools or delegates HDL steps (`make verify-hdl`) to WSL Ubuntu:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_all.ps1 -Clean
```

---

## Verification Status

### Current Host Check (2026-12-29, Linux Dev Container)

| Tool / Check | Status | Details |
| :--- | :--- | :--- |
| `python3` / `make` / `docker` | **FOUND** | Python `3.12.16`, `/usr/bin/make`, `/usr/bin/docker` |
| `iverilog`, `vvp`, `verilator`, `yosys`, `yosys-smtbmc`, `z3`, `nextpnr-ecp5`, `p4c`, `simple_switch`, `simple_switch_CLI`, `scapy` | **MISSING** | HDL lint, sim, formal, synthesis, P4, and Scapy checks are **SKIPPED (tool not installed)** on this host |
| `python3 scripts/check_no_comments.py .` | **PASS** | `32` code files scanned, `0` violations |

### Recorded Full-Toolchain Snapshot (2026-12-27)

Results below are sourced from the full-toolchain run recorded in [reports/verification_report.md](reports/verification_report.md) (not re-executed on the 2026-12-29 host above):

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py` | **PASS** | `32` files, `0` violations |
| Verilog lint | `iverilog -g2005 -Wall` (`12.0`, WSL) | **PASS** | `0` warnings, `0` errors across all RTL & 6 testbenches |
| Verilator lint | `verilator --lint-only -Wall` (`5.020`, WSL) | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| RTL elaboration | `yosys` (`0.33`, WSL) | **PASS** | Full `netcore_x1_top` (`3,687` RTL cells, `0` ROM bits, `$memrd=1`, `$memwr_v2=1`) |
| FPGA synthesis | `yosys synth_ecp5` (`LFE5U-85F`) | **PASS** | `24,648` `TRELLIS_FF` (`29.5%`), `29,973` `LUT4` (`35.8%`), `15` `DP16KD` (`7.2%`), `58,660` total cells |
| Place & Route | `nextpnr-ecp5` (`0.6`, OOC) | **INCOMPLETE** | Placed `117.93s`, routed `67,958` nets (`278k` iter) before host restart; **Fmax not yet measured** |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` (`z3 4.8.12`) | **PASS (4/4)** | `pkt_buffer d=20`, `stage1 d=8`, `stage2 d=6`, `cdc_fifo d=20` |
| RTL simulations | `iverilog` + `vvp` (6 testbenches) | **PASS** | `beats=130`, `drops=5`, T1 latency `13` cycles, MTU `1,514 B / 24 beats`, `BP1/BP2`, `SAT1–SAT4`, CDC delete & atomic swap, RFC 1812 csum |
| Vector check | `py -3` (`3.14.10`) + Scapy (`2.7.0`) | **PASS** | `7/7` exact byte match vs Scapy, `6/6` RFC 1624 == RFC 791, `errors=0` |
| P4 BMv2 parity | `p4c 1.2.5.20` + `simple_switch` (Docker) | **PASS (11/11)** | `7` byte-exact forwards, `4` drops suppressed |

> [!NOTE]
> **Audit note on testbench assertion count:** Corrected from the earlier `89` / `tb_stage2_lpm_csum=11` off-by-one tally to **`88` `check()` calls** across `tb/*.v` (`tb_parser_512b`: `24`, `tb_cdc_async_fifo`: `7`, `tb_tcam_banked`: `11`, `tb_stage1_acl`: `7`, `tb_stage2_lpm_csum`: `10`, `tb_netcore_x1_top`: `29`), now aligned across `reports/verification_report.md` and `web/`. Re-run `make sim` on a host with `iverilog`/`vvp` to confirm exact runtime output.

---

## Limitations & Scope

| Item | Current Status |
| :--- | :--- |
| Frames `> 4,096 B` | Exceed default `64 × 512b` store-and-forward buffer depth (standard `1,518 B / 1,522 B` frames fit in 24 beats) |
| Protocol coverage | Ethernet + IPv4 (`IHL = 5`, no options, no VLAN `0x8100`); non-initial fragments clear `l4_valid` and `dport` |
| Timing closure / Fmax | `nextpnr-ecp5 --out-of-context` did not finish routing; `250 MHz` remains a design target, not a measured Fmax |
| `cdc_async_fifo` storage | Uses async read (`mem[rd_bin]`), inferring FFs rather than BRAM; analog metastability MTBF is not formally modeled |
| Out-of-scope external IP | 100GbE MAC/RS-FEC/SerDes, PCIe/DMA/RDMA, AES-GCM/ChaCha20 ciphers, CMS/INT8 anomaly engine, multi-queue VOQ/WFQ/ECN/PFC, NAT/session tables, and reset synchronizers |

---

## Project Rules & Documentation

- [AGENTS.md](AGENTS.md) — mandatory rules: zero comments in all code files, environment check before tests, realistic hardware engineering standards, feasibility checks, and honest reporting.
- [docs/architecture.md](docs/architecture.md) — full architecture, module inventory, bit budget, CDC command format, and limitations.
- [docs/spec_matrix.md](docs/spec_matrix.md) — requirement-to-P4-to-RTL-to-test traceability matrix.
- [reports/verification_report.md](reports/verification_report.md) — baseline vs current verification logs, bug fixes, and ECP5-85F comparison.
