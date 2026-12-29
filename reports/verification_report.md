# NetCore-X1 — Verification Report

All latest results below were produced by commands actually executed on the current Linux host on **2026-12-29** (`/home/antigravity/ThemeHackers/NetCore-X1`). Prior baseline results come from the **2026-12-27** Windows/WSL/Docker run and git commit `3c41ec4:reports/verification_report.md`.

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

## 2. Current Verification Results (2026-12-29, Hardened v2)

| Check | Result | Measured Details |
|---|---|---|
| `scripts/check_no_comments.py .` | **PASS** | `36` code files scanned, `0` violations |
| `iverilog -g2005 -Wall` | **PASS** | `0` warnings, `0` errors across all `12` RTL `.v` files, `fpga/ecp5_timing_wrap.v`, and `6` testbenches |
| `verilator --lint-only -Wall --top-module netcore_x1_top` | **PASS** | `0` warnings, `0` errors, **0 `lint_off` pragmas** |
| `yosys` RTL check (`build/yosys_top.log`) | **PASS** | `3,168` RTL cells (down `−14.1%` from `3,687`), `0` processes, `1` memory (`32,768` bits), `0` problems, `41.82s` user / `2.19s` sys, `243.13 MB` peak, hash `2f206efff4` |
| `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`) | **PASS (5/5)** | `formal_pkt_buffer d=20`, `formal_stage1_acl d=8`, `formal_stage2_lpm d=6`, `formal_cdc_fifo d=20`, `formal_rst_sync d=12` |
| `tb_parser_512b` | **ALL PASS** | `24` checks (`O(1)` contiguous `tkeep`, popcount tree, csum tree, VLAN, `IHL=6`, frag, trunc, bad csum) |
| `tb_cdc_async_fifo` | **ALL PASS** | `7` checks |
| `tb_tcam_banked` (`4×16`, 2 shadows) | **ALL PASS** | `11` checks |
| `tb_stage1_acl` | **ALL PASS** | `7` checks |
| `tb_stage2_lpm_csum` | **ALL PASS** | `10` checks (unpacked LPM, 4-stage binary reduction tree, `TTL=0` guard, T8 edges, `/24` delete) |
| `tb_netcore_x1_top` | **ALL PASS** | `37` checks (`beats=195`, `drops=8`, `aborts=3`, `tx_pkts=39`, T1 latency `13` cyc, `TUSER1/TUSER2`, `JUMBO1` 70-beat/4,480 B abort, `JUMBO2` exact 64-beat/4,096 B pass, `CSR1–CSR4`) |
| `scripts/gen_test_vectors.py` (`Scapy 2.8.0`) | **PASS** | `7/7` exact byte match, `errors=0` |
| `scripts/run_bmv2_check.py` (`p4c` / BMv2) | **SKIPPED** | `p4c` / `simple_switch` / `p4lang/p4c:latest` not installed on 2026-12-29 host (`p4/netcore_x1.p4` unchanged since 2026-12-27 `11/11` PASS) |
| `yosys synth_ecp5` (`netcore_x1_top`) | **PASS** | Raw `52,856` cells (`25,080 LUT4`, `25,392 FF`, `640 CCU2C`, `15 DP16KD`, `0 MULT18X18D`, `1,031.49 MB` peak, `177.03s` user, hash `f9bef15d27`) |
| `scripts/merge_ecp5_lsr.py` (core) | **PASS** | Merged `5,042` duplicate `LSR_LUT4` inverters (`5,044 → 2`); `47,814` cells (`20,038 LUT4`), unique `(CLK,CE,LSR)` control sets **`5,241 → 276`** (`−94.7%`) |
| `nextpnr-ecp5` P&R (`ecp5_timing_wrap`, `router2`) | **PASS (clk < 50 MHz)** | `LFE5U-85F-6CABGA381`, `25/365 TRELLIS_IO`, `2/56 DCCA`, `0` overuse (`iter=38`, `483.67s`); **post-route `clk = 31.40 MHz` (FAIL @ 50 MHz), `cfg_clk = 59.69 MHz` (PASS @ 50 MHz)** |

Total RTL simulation assertions: **`96` `check()` calls (`0` failures on 2026-12-29)**.

## 3. ECP5-85F 3-Stage Synthesis Evolution (`yosys 0.33 synth_ecp5` + `merge_ecp5_lsr.py`)

| Metric | Baseline (Async FF) | BRAM v1 (2026-12-27) | Hardened v2 + LSR Dedup (2026-12-29) | Δ vs Baseline |
|---|---:|---:|---:|---:|
| Runtime (Yosys CPU user) | `547.18s` (`10m55s` wall) | `153.28s` (`3m00s` wall) | `177.03s` (`+merge <2s`) | `3.1×` faster |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | **`1,031.49 MB`** | **`−74.5%`** |
| Total cells | `113,628` | `58,660` | **`47,814`** | **`−57.9%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | **`20,038` (`24.0%`)** | **`−61.7%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | **`25,392` (`30.4%`)** | **`−55.0%`** |
| `CCU2C` (carry chains) | `1,838` | `1,841` | **`640`** | **`−65.2%`** |
| `PFUMX` / `L6MUX21` | `2,465` / `667` | `1,755` / `427` | **`1,421` / `308`** | **`−42.4%` / `−53.8%`** |
| `MULT18X18D` (DSP) | `1` | `1` | **`0`** | **−100%** |
| `DP16KD` (BRAM `/ 208`) | `0` (`0%`) | `15` (`7.2%`) | **`15` (`7.2%`)** | BRAM inferred |
| `LSR_LUT4` inverters | — | — | `5,044 → 2` | `−5,042` cells |
| Control sets `(CLK,CE,LSR)` | — | — | `5,241 → 276` | **`−94.7%`** |
| Logfile hash | `3c70224340` | `e77d1cdabd` | `f9bef15d27` | `0` check problems |

*Note on `TRELLIS_FF` delta (`24,648 → 25,392`, `+3.0%` vs BRAM v1):* Added dual `rst_sync` FFs, `in_abort_drain`/`in_err_seen`/`commit_err` tracking, precomputed 512-bit LPM mask registers, and `7×32 = 224`-bit CSR telemetry counters.

## 4. `nextpnr-ecp5` Full Place & Route Breakdown (`fpga/ecp5_timing_wrap.v`)

To ensure real global clock buffer (`DCCA`) promotion rather than out-of-context local clock routing, `fpga/ecp5_timing_wrap.v` wraps `netcore_x1_top` into `25` package pins (`TRELLIS_IO: 25/365`, `DCCA: 2/56`).

- **Netlist (`build/ecp5_timing_wrap_lsr.json`):** `48,410` total cells (`LUT4: 19,885`, `TRELLIS_FF: 26,204`, `CCU2C: 640`, `DP16KD: 15`, `PFUMX: 1,426`, `L6MUX21: 240`, `MULT18X18D: 0`, `276` control sets). Wrapper synthesis log `build/yosys_ecp5_wrap.log` hash `3626ef46a3` (`244.47s` user, `1,096.46 MB` peak).
- **Packing & Placement (`LFE5U-85F-6CABGA381`, `--freq 50`, `build/nextpnr_lsr_final.log`):**
  - `TRELLIS_COMB`: `21,735 / 83,640` (`25%`), `TRELLIS_FF`: `26,204 / 83,640` (`31%`), `DP16KD`: `15 / 208` (`7%`), `MULT18X18D`: `0 / 156` (`0%`), `DCCA`: `2 / 56` (`3%`), `TRELLIS_IO`: `25 / 365` (`6%`).
  - HeAP placer: `194.94s` (`solving: 117.77s`, `spreading: 44.25s`, `strict legalisation: 25.54s` — down from `>10m` timeout prior to LSR dedup).
  - SA refinement: `227.73s` (`wirelen = 110,801`).
  - Pre-route estimated Fmax: `clk = 26.11 MHz`, `cfg_clk = 93.02 MHz`.
- **Routing (`router2` + `router1` check):**
  - Globals routed: `cfg_clk` on global 0, `clk` on global 1.
  - `router2`: **`iter=38`, `wires=614,489`, `overused=0`, `overuse=0`, `archfail=0`, `483.67s`**.
  - `router1` legality verification: `0` remaining arcs, `18.30s`.
  - Earlier single-threaded `router1`-only attempt hit a 10-minute command timeout on `119,356` arcs before switching to `router2`.
  - Output bitstream config: `build/ecp5_timing_wrap.config` (`18 MB`, `Program finished normally.`, `1 warning, 0 errors`; `ecppack` present).
- **Post-Route Timing (`build/pnr_ecp5_report.json`):**
  - **`$glbnet$clk$TRELLIS_IO_IN`: `31.40 MHz` (`FAIL` at `50.00 MHz`)** — worst slack bucket `[-11.845, -10.299) ns`. Critical path: `31.8 ns` (`7.6 ns` logic, `24.2 ns` routing) from `u_stage1.out_phv[107]` through `u_lpm` combinational comparison/reduction tree to `u_lpm.egress_o[7]`.
  - **`$glbnet$cfg_clk$TRELLIS_IO_IN`: `59.69 MHz` (`PASS` at `50.00 MHz`)** — critical path: `16.8 ns` from `u_cdc.wr_gray` through `wr_en_gated` to `u_cdc.mem[8].CE`.
  - Cross-domain path delays (for reference): `cfg_clk → clk: 5.54 ns`, `clk → cfg_clk: 1.45 ns` (protected by 2-FF Gray synchronizers).

## 5. Historical Baseline Comparison (`3c41ec4` → `2026-12-27` → `2026-12-29`)

- **`3c41ec4` (Conceptual dual-pipe 1.0 GHz):** `104` assertions (no VLAN/IHL/frag/csum/SAT/delete/abort/CSR), `yosys` failed with `std::bad_alloc` even at `2×64` TCAM, `verilator` required `lint_off` pragmas, `p4c`/BMv2 skipped (hiding 5+ bugs), no formal BMC, no FPGA tech map.
- **`2026-12-27` (BRAM v1, Windows/WSL/Docker):** `88` assertions (`tb_top=29`), `3,687` Yosys RTL cells, `4/4` Z3 BMC, `p4c 1.2.5.20` + BMv2 `11/11` PASS, `Scapy 2.7.0` `7/7`, ECP5 `24,648 FF` / `29,973 LUT4` / `1,841 CCU2C` / `1 DSP` / `15 DP16KD`, `nextpnr-ecp5` incomplete (stopped at `278k` iter).
- **`2026-12-29` (Hardened v2, Linux VM):** `96` assertions (`tb_top=37`), `3,168` Yosys RTL cells, `5/5` Z3 BMC, `Scapy 2.8.0` `7/7`, BMv2 `SKIPPED` (no `p4c` image), ECP5 **`20,038 LUT4` / `25,392 FF` / `640 CCU2C` / `0 DSP` / `15 DP16KD`**, **`nextpnr-ecp5 router2` complete (`clk 31.40 MHz`, `cfg_clk 59.69 MHz`)**.

## 6. Issues Discovered & Fixed Across Runs

- **RTL / synthesis bottlenecks (2026-12-27 + 2026-12-29):**
  - `tcam_acl_lookup` crashed Yosys → rescoped to `4×16` banked, 2 shadows, balanced 3-stage tree.
  - `lpm_ipv4_lookup` ROM blowup → parallel CIDR → **unpacked arrays, precomputed `cfg_mask_c`, 4-stage binary tree** (`0 DSP`, `−65.2% CCU2C`).
  - `pkt_buffer_ctrl` async-read FF `beat_mem` → sync-read 1W1R BRAM (`15 DP16KD`), unpacked `free_stack`, `commit_err`/`head_err`/`slot_err`.
  - `netcore_parser_512b` & `netcore_x1_core` → `O(1)` contiguous `tkeep`, balanced popcount trees, balanced 10-word IPv4 checksum adder tree.
  - Yosys 0.33 emitted `5,042` duplicate `LSR_LUT4` inverters causing `5,241` control sets and HeAP legalisation timeouts → `scripts/merge_ecp5_lsr.py` collapses them to `2` inverters / `276` control sets (`−94.7%`) without breaking `PFUMX`/`CCU2C` packing.
  - Missing `rst_sync`, `s_tuser` error path, oversize `>4,096 B` deadlock, and telemetry counters → all added and formally/simulation verified.
- **P4 / BMv2 fixes (2026-12-27):** Fixed `NetCoreVerifyChecksum`, parser state `if`, tuple `++`, `in` directions, `mark_to_drop`, `acl_filter` default action, and `rules_bmv2.txt` syntax (`&&&` / `=>`).

## 7. Remaining Unverified / Out-of-Scope Items

- **BMv2 P4 check on 2026-12-29 host:** `SKIPPED` (`p4c` / `p4lang/p4c:latest` not installed). `p4/netcore_x1.p4` was not modified since the 2026-12-27 `11/11` PASS.
- **`250 MHz` timing closure:** Not achieved on low-cost ECP5-85F `-6` (`31.40 MHz` post-route). Closing `250 MHz` requires pipelining the register-based TCAM/LPM path and targeting a SmartNIC-class FPGA (UltraScale+/Versal/Agilex).
- **Forwarding jumbo frames `> 4,096 B`:** Oversize frames abort cleanly with zero deadlock rather than being forwarded.
- **ASIC PDK / STA / power / hard IP & analog CDC MTBF:** Out of scope.
