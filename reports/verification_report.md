# NetCore-X1 — Verification Report (v3)

All latest results below were produced by commands actually executed on the current Linux host on **2026-12-29** (`/home/antigravity/ThemeHackers/NetCore-X1`). Prior baselines come from the **2026-12-29 v2 (`7991be4`)**, **2026-12-27 BRAM v1**, and `3c41ec4`.

## 1. Current Environment Check (2026-12-29, Linux VM)

| Tool | Status | Version / Path |
|---|---|---|
| `iverilog` / `vvp` | **FOUND** | Icarus Verilog `12.0` (stable), `/usr/bin/vvp` |
| `verilator` | **FOUND** | Verilator `5.020` (`2024-01-01 rev Debian 5.020-1`) |
| `yosys` / `yosys-smtbmc` | **FOUND** | Yosys `0.33` (`git sha1 2584903a060`), `/usr/bin/yosys-smtbmc` |
| `z3` | **FOUND** | Z3 `4.8.12` (64-bit) |
| `nextpnr-ecp5` / `ecppack` | **FOUND** | `nextpnr-ecp5 0.6-3build5`, `/usr/bin/ecppack`, `fpga-trellis 1.4-2build4` |
| `python3` / `scapy` | **FOUND** | Python `3.12.16`, Scapy `2.8.0` |
| `make` | **FOUND** | GNU Make |
| `docker` | **FOUND** | `/usr/bin/docker` (no `p4lang/p4c:latest` image cached) |
| `p4c` / `simple_switch` / `simple_switch_CLI` | **MISSING** | BMv2 P4 check **SKIPPED (tool not installed)** on 2026-12-29 host |

## 2. Current Verification Results (2026-12-29, Hardened v3)

| Check | Result | Measured Details |
|---|---|---|
| `scripts/check_no_comments.py .` | **PASS** | `36` code files scanned, `0` violations |
| `iverilog -g2005 -Wall` | **PASS** | `0` warnings, `0` errors across all `12` RTL `.v` files and `6` testbenches |
| `verilator --lint-only -Wall --top-module netcore_x1_top` | **PASS** | `0` warnings, `0` errors, **0 `lint_off` pragmas** (trimmed unused VLAN `sport` bits into `320b` `s_hdr_data`) |
| `yosys` RTL check (`build/yosys_top.log`) | **PASS** | `3,148` RTL cells (`−20` vs v2), `0` processes, `2` memories (`pkt_buffer_ctrl` + `cdc_async_fifo`), `243.51 MB` peak, hash `e959d760ff` |
| `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`) | **PASS (5/5)** | `formal_pkt_buffer d=20`, `formal_stage1_acl d=8`, **`formal_stage2_lpm d=8`** (`LPM_LATENCY=3` + `DESC_VLAN`), **`formal_cdc_fifo d=20`** (FWFT), `formal_rst_sync d=12` |
| `tb_parser_512b` | **ALL PASS** | `28` checks (incl. `P8` single-tag 802.1Q pass, `P15/P15b` QinQ `0x8100→0x8100` & `0x88A8` drop, `P16` VLAN `<42B` TCP drop) |
| `tb_cdc_async_fifo` | **ALL PASS** | `7` checks (`C4` full at FWFT depth `17`, `C5` `17` words drained in order) |
| `tb_tcam_banked` (`4×16`, 2 shadows) | **ALL PASS** | `11` checks |
| `tb_stage1_acl` | **ALL PASS** | `7` checks |
| `tb_stage2_lpm_csum` | **ALL PASS** | `11` checks (`stage2 lat=3`, `L6` `PHV_VLAN → DESC_VLAN` passthrough) |
| `tb_netcore_x1_top` | **ALL PASS** | `41` checks (`T1` latency **`15` cycles**, `VLAN1/2`, `SAT3/4` `288` beats, `JUMBO_9K` `9,216 B`/`144` beats, `JUMBO1` `16,768 B` abort, `JUMBO2` `16,384 B` pass, `CSR1–4`; `beats=748, drops=9, aborts=3, tx_pkts=50`) |
| `scripts/gen_test_vectors.py` (`Scapy 2.8.0`) | **PASS** | `7/7` exact byte match, `errors=0` |
| `scripts/run_bmv2_check.py` (`p4c` / BMv2) | **SKIPPED** | `p4c` / `simple_switch` / `p4lang/p4c:latest` absent on 2026-12-29 host (`p4/netcore_x1.p4` remains **untagged baseline** from 2026-12-27 `11/11` PASS) |
| `yosys synth_ecp5` (`netcore_x1_top`) | **PASS** | Raw `50,424` cells (`23,832 LUT4`, `24,131 FF`, `649 CCU2C`, `15 DP16KD`, `32 TRELLIS_DPR16X4`, `0 DSP`, `1,086.20 MB` peak, `163.12s` user, hash `7e7d92ccef`) |
| `scripts/merge_ecp5_lsr.py` (core) | **PASS** | Merged `5,621` duplicate `LSR_LUT4` inverters (`5,623 → 2`); `44,803` cells (`18,211 LUT4`), control sets **`263`** |
| `nextpnr-ecp5` P&R (`ecp5_timing_wrap`, `router2`) | **PASS (clk < 50 MHz)** | `LFE5U-85F-6CABGA381`, `25/365 TRELLIS_IO`, `2/56 DCCA`, `0` overuse (`iter=126`, `441.18s`); **`cfg_clk = 151.22 MHz` (`2.53×` vs v2), `clk = 30.23 MHz` (`u_parser` crit)** |

Total RTL simulation assertions: **`105` `check()` calls (`0` failures on 2026-12-29)** + **`5/5` Z3 BMC proofs**.

## 3. ECP5-85F 4-Stage Synthesis Evolution (`yosys 0.33 synth_ecp5` + `merge_ecp5_lsr.py`)

| Metric | Baseline (Async FF) | BRAM v1 (2026-12-27) | Hardened v2 + LSR | **Hardened v3 + LSR + DPRAM** | Δ vs Baseline (v3 vs v2) |
|---|---:|---:|---:|---:|---:|
| Runtime (Yosys CPU user) | `547.18s` | `153.28s` | `177.03s` | **`163.12s`** | `3.4×` faster (`−7.9%`) |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | **`1,086.20 MB`** | **`−73.2%`** (`+5.3%`) |
| Total cells | `113,628` | `58,660` | `47,814` | **`44,803`** | **`−60.6%`** (`−6.3%`) |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | **`18,211` (`21.8%`)** | **`−65.2%`** (`−9.1%`) |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | **`24,131` (`28.9%`)** | **`−57.2%`** (`−5.0%`) |
| `TRELLIS_DPR16X4` (LUT-RAM) | `0` | `0` | `0` | **`32`** | `cdc_async_fifo` SDP RAM |
| `CCU2C` (carry chains) | `1,838` | `1,841` | `640` | **`649`** | **`−64.7%`** (`+9`) |
| `PFUMX` / `L6MUX21` | `2,465` / `667` | `1,755` / `427` | `1,421` / `308` | **`1,431` / `334`** | `−41.9%` / `−49.9%` |
| `MULT18X18D` (DSP) | `1` | `1` | `0` | **`0`** | **−100%** |
| `DP16KD` (BRAM `/ 208`) | `0` (`0%`) | `15` (`7.2%`) | `15` (`7.2%`) | **`15` (`7.2%`)** | **`4×` buffer (`16 KB`), `+0` BRAM** |
| `LSR_LUT4` inverters | — | — | `5,044 → 2` | **`5,623 → 2`** | `−5,621` cells |
| Control sets `(CLK,CE,LSR)` | — | — | `5,241 → 276` | **`263`** | **`−13` vs v2** |
| Post-route `cfg_clk` Fmax | — | — | `59.69 MHz` | **`151.22 MHz`** | **`+153.3%` (`2.53×`)** |
| Post-route `clk` Fmax | — | — | `31.40 MHz` | **`30.23 MHz`** | `−1.17 MHz` (crit → `u_parser`) |
| Logfile hash | `3c70224340` | `e77d1cdabd` | `f9bef15d27` | **`7e7d92ccef`** | `0` check problems |

## 4. `nextpnr-ecp5` v3 Full Place & Route Breakdown (`fpga/ecp5_timing_wrap.v`)

- **Wrapper Netlist (`build/ecp5_timing_wrap_lsr.json`):** Raw `52,046` (`157.23s` user, `1,028.84 MB` peak, hash `f42f65dad1`); after `merge_ecp5_lsr.py` (`6,435` duplicate `LSR_LUT4` merged → `4` unique): **`45,611` cells** (`LUT4: 18,111`, `TRELLIS_FF: 24,943`, `CCU2C: 649`, `DP16KD: 15`, `TRELLIS_DPR16X4: 32`, `PFUMX: 1,554`, `L6MUX21: 307`, `MULT18X18D: 0`, `263` control sets).
- **Checkpointed Place & Route Workflow (`LFE5U-85F-6CABGA381`, `--freq 50`, `--threads 4`):**
  1. Combined single-call run hit the `600s` command timeout at `iter=67` (`overused=19`).
  2. Split into checkpointed Place (`--no-route --write build/ecp5_v3_placed.json`): `HeAP` **`90.22s`** (`solving: 50.72s`, `spreading: 14.40s`, `legalisation: 12.08s` — **`2.2×` faster** than v2 `194.94s`), `SA` **`164.77s`** (`wirelen = 110,004` vs v2 `110,801`). Pre-route Fmax: `clk = 28.13 MHz`, `cfg_clk = 131.42 MHz`.
  3. Set `modules.top.settings.router = "router2"` (workaround for `nextpnr-ecp5 0.6` saving `"router1"` when `--no-route` is invoked without `--router router2`) and ran `--no-pack --no-place --router router2`: **`iter=126`, `wires=573,232` (`−6.7%` vs v2 `614,489`), `overused=0`, `archfail=0`, `441.18s`** + `router1` legality check **`8.99s`** (`0` remaining arcs), checksum `0x7f4bfd4a`, `build/ecp5_timing_wrap_v3.config` (`17 MB`, `1 warning, 0 errors`, `Program finished normally.`).
- **Post-Route Timing (`build/nextpnr_v3_r2.log` & `build/pnr_ecp5_report_v3.json` agree identically):**
  - **`$glbnet$cfg_clk$TRELLIS_IO_IN`: `151.22 MHz` (`PASS` at `50.00 MHz`, `2.53×` vs v2 `59.69 MHz`)** — critical path: **`6.6 ns`** (`1.5 ns` logic, `5.1 ns` routing) from `u_cdc.wr_gray` through `wr_full` / `wr_en_gated` to `u_cdc.wr_gray.CE`. The `2,016`-FF `.CE` fanout bottleneck is completely gone.
  - **`$glbnet$clk$TRELLIS_IO_IN`: `30.23 MHz` (`FAIL` at `50.00 MHz`, `−1.17 MHz` vs v2 `31.40 MHz`)** — critical path: **`33.1 ns`** (`10.4 ns` logic, `22.7 ns` routing) from `s_tdata_r[379]` through **`u_parser.is_vlan_ipv4_c` → `ipv4_hdr_c` mux → `ip_sum20` carry chain → `u_parser.phv_TRELLIS_FF_Q_22.DI`**. **`u_lpm` is completely eliminated from the critical path.**
  - Cross-domain delays: `cfg_clk → clk: 1.34 ns`, `clk → cfg_clk: 1.77 ns` (protected by 2-FF Gray synchronizers).

## 5. Technical Feasibility, Risks & Remaining Production-Readiness Work (v4+)

- **Feasibility proven in v3:** 3-stage LPM pipelining, FWFT `DPR16X4` async FIFO, `16 KB` (`9,216 B` jumbo) BRAM buffer at `0` extra `DP16KD`, and single-tag `802.1Q` parsing/patching all synthesize, pass Z3 BMC `5/5`, pass `105/105` RTL checks, and route legally with `0` overuse on ECP5-85F.
- **Observed trade-off / bottleneck (`clk`):** Adding `802.1Q` `+4 B` muxing onto the single-cycle parser moved the critical path from `u_lpm` into `u_parser` (`33.1 ns`). **Next step (v4):** split `netcore_parser_512b.v` into a 2-stage pipeline (register extracted `ipv4_hdr_c` + partial checksum sums before folding `ip_sum20` and evaluating `parse_drop_c`).
- **Remaining items before real hardware deployment:**
  - `250 MHz` STA closure on a SmartNIC-class FPGA (UltraScale+ / Versal / Agilex) rather than `-6` ECP5-85F.
  - Sync `p4/netcore_x1.p4` with single-tag `802.1Q` header support and re-run BMv2 `p4c` / `simple_switch` parity on a host with `p4c` installed.
  - External hard IP integration: 100GbE MAC/CMAC + RS-FEC + SerDes, PCIe DMA/RDMA, hardware crypto ciphers, CMS/INT8 anomaly engine, and multi-queue VOQ/WFQ/ECN/PFC.
  - Analog CDC metastability MTBF analysis and ASIC PDK/STA/power sign-off (out of scope here).
