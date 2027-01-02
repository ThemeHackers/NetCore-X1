# NetCore-X1 — Verification Report (v8)

**Current release: Hardened v8 (`FR-V8-001` closed) + ULX3S-85F board/soak builds (`2026-12-31`).** All RTL/synthesis/timing results below were produced by commands actually executed on the respective hosts on **2026-12-29 to 2026-12-31**. Current v8 numbers are in Section 2 and Sections 10–12, 14–16; Sections 3–6 are retained as **historical v5** records. Prior baselines come from **Hardened v7b (`9f85a07`)**, **v6c (`64f32fa`)**, **v6b (`617137a`)**, **Hardened v5**, **Hardened v4 (`b51d1a5`)**, **Hardened v3 (`5ca43e8`)**, **Hardened v2 (`7991be4`)**, **BRAM v1 (`2026-12-27`)**, and `3c41ec4`. Machine-readable closed-loop state is tracked in [design_state.json](../design_state.json) (`format_version: "1.5"`, adapted from MIT `hdl-tools/digital-chip-design-agents`). Documentation and web were synced on **2027-01-01** (Section 17), and a CI regression workflow with a local dry run was added on **2027-01-01** (Section 18); next ideas are in [docs/roadmap.md](../docs/roadmap.md).

## 1. Current Environment Check (2026-12-30, Linux VM)

| Tool | Status | Version / Path |
|---|---|---|
| `iverilog` / `vvp` | **FOUND** | Icarus Verilog `12.0` (stable), `/usr/bin/vvp` |
| `verilator` | **FOUND** | Verilator `5.020` (`2024-01-01 rev Debian 5.020-1`) |
| `yosys` / `yosys-smtbmc` | **FOUND** | Yosys `0.33` (`git sha1 2584903a060`), `/usr/bin/yosys-smtbmc` |
| `z3` | **FOUND** | Z3 `4.8.12` (64-bit) |
| `nextpnr-ecp5` / `ecppack` | **FOUND** | `nextpnr-ecp5 0.6-3build5`, `/usr/bin/ecppack` (`Project Trellis 1.4-2build4`) |
| `docker` / LibreLane | **FOUND** | Docker `29.10.0`, `ghcr.io/librelane/librelane:2.4.2` (`OpenROAD edf00dff`, `Yosys 0.46`, `Magic`, `KLayout`, `Netgen`, `OpenSTA`, `ciel 2.0.3`) |
| `sky130A` PDK | **FOUND** | `0fe599b2afb6708d281543108caf8310912f54af` (`sky130_fd_sc_hd`, `sky130_fd_pr`, `sky130_fd_io`, `sky130_fd_sc_hvl`, `sky130_ml_xx_hd`, `sky130_sram_macros`) |
| `python3` / `scapy` | **FOUND** | Python `3.12.16`; default `python3` Scapy `2.8.0` (v5 host run), `/usr/bin/python3` Scapy `2.5.0` (v8 vector run) |
| `make` | **FOUND** | GNU Make |
| `p4c` / `simple_switch` / `simple_switch_CLI` (native) | **MISSING** | Not installed natively; BMv2 runs via Docker `p4lang/p4c:latest` (Section 11) |
| `p4lang/p4c:latest` (Docker) | **FOUND** | `p4c 1.2.5.20`, `simple_switch 1.15.9`, `simple_switch_CLI`, `scapy 2.5.0` |

## 2. Current Verification Results (2026-12-30, Hardened v8)

| Check | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| No-comment policy | `check_no_comments.py .` | **PASS** | `41` code files scanned, `0` violations |
| Verilog &amp; Verilator lint | `iverilog 12.0` / `verilator 5.020` | **PASS** | `0` warnings, `0` errors, `0` `lint_off` pragmas |
| RTL check | `yosys 0.33` | **PASS** | `3,463` RTL cells, `$memrd=3`, `$memwr_v2=3`, `246.54 MB`, hash `0251efbbbb` |
| ECP5 core synth + LSR | `yosys 0.33 synth_ecp5` + `merge_ecp5_lsr.py` | **PASS** | `44,238` cells (`17,941 LUT4`, `22,777 FF`, `487 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `0 DSP`), `794.21 MB` |
| Wrap P&amp;R + bitstream | `nextpnr-ecp5 0.6` (`s3_a25`) + `ecppack 1.4` | **PASS** | `45,267` wrap cells, `69` iters (`277.50s`), `543,577` wires, `0` ov, `0 warn / 0 err`; **`clk 55.73 / cfg 150.69 MHz`**, `755 KB .bit` (`772,618 B`, checksum `0x93446f62`) |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` | **PASS (7/7)** | `lpm_mask d=7`, `parser d=4`, `pkt_buffer d=20`, `stage1 d=10`, `stage2 d=8`, `cdc d=20`, `rst d=12` |
| RTL simulations | `iverilog 14.0` + `vvp` (6 testbenches) | **PASS (109/109)** | `T1 = 17` cycles, `beats=748 drops=9 aborts=3 tx_pkts=50` |
| Vector check | `python3` (Python 3.12.3) + Scapy `2.8.0` (re-run 2027-01-01, Section 18) | **PASS** | `9/9` exact byte match (incl. `VLAN_TCP`, `VLAN_anomaly`), `errors=0` |
| P4 BMv2 (`802.1Q` parity) | Docker `p4lang/p4c:latest` | **PASS (16/16)** | `9/9` fwd byte-exact (incl. `VLAN1/VLAN2`), `7/7` drops suppressed (incl. QinQ `0x8100`/`0x88A8`, VLAN-ARP), `errors=0` |
| ULX3S-85F board (`v8`) | OSS CAD Suite `2026-12-30`: `yosys 0.72+157` / `nextpnr-ecp5 0.11.1-257` / `ecppack 1.4-94` | **PASS** | `41,427` cells (`16,268 LUT4`, `23,333 FF`, `322 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `466.59 MB`; `seed=2, alpha=0.25`, `29` iters, `492,013` wires, `0` ov, `Router2 130.07s`; **`clk_100 126.10 MHz` / `clk_50 50.15 MHz` PASS**; `716,516 B` (`700 KB`) board `.bit` (Section 14) |
| SKY130A `.gds` | `LibreLane 2.4.2` (`v5_sky130`) | **NOT RE-RUN** | `v5_sky130` results retained (`FR-V5-002` open) |

## 2a. Hardened v5 Verification Results (2026-12-30, historical)

| Check | Result | Measured Details |
|---|---|---|
| `scripts/check_no_comments.py .` | **PASS** | `38` code files scanned, `0` violations |
| `iverilog -g2005 -Wall` | **PASS** | `0` warnings, `0` errors across `12` RTL `.v` files (`rtl/filelist.f`) and `6` testbenches |
| `verilator --lint-only -Wall --top-module netcore_x1_top` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| `yosys` RTL check (`build/yosys_top.log`) | **PASS** | `3,475` RTL cells, `0` processes, `248.61 MB` peak, hash `d9bf5f8c6b`, `0` problems |
| `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`) | **PASS (7/7)** | **`formal_lpm_mask d=7`** (new: proves barrel-shift `cfg_mask_c` and explicit `vld_mem` writes across all `cfg_plen[5:0]`), `formal_parser_512b d=4`, `formal_pkt_buffer d=20`, `formal_stage1_acl d=8`, `formal_stage2_lpm d=8`, `formal_cdc_fifo d=20`, `formal_rst_sync d=12` |
| `tb_parser_512b` | **ALL PASS** | `29` checks (2-cycle latency, B2B `P6/P7`, `s_keep_cnt` port, VLAN/QinQ/checksum) |
| `tb_cdc_async_fifo` | **ALL PASS** | `7` checks (FWFT depth `17`) |
| `tb_tcam_banked` (`4×16`, 2 shadows) | **ALL PASS** | `11` checks |
| `tb_stage1_acl` | **ALL PASS** | `7` checks |
| `tb_stage2_lpm_csum` | **ALL PASS** | `11` checks (`LPM_LATENCY=3`, `DESC_VLAN`, barrel-shift mask) |
| `tb_netcore_x1_top` | **ALL PASS** | `41` checks (`T1` latency **`16` cycles**, `VLAN1/2`, `JUMBO_9K`, `JUMBO1/2`, `CSR1–4`; `beats=748, drops=9, aborts=3, tx_pkts=50`) |
| `scripts/gen_test_vectors.py` (`Scapy 2.8.0`) | **PASS** | `7/7` exact byte match, `errors=0` |
| `scripts/run_bmv2_check.py` (`p4c` / BMv2) | **SKIPPED (v5 host)** | Native `p4c` / `simple_switch` absent during v5; `p4/netcore_x1.p4` was the untagged baseline then. Verified later via Docker `p4lang/p4c:latest` (`16/16` incl. `802.1Q`, Section 11) |
| `yosys synth_ecp5` (`netcore_x1_top`) | **PASS** | Raw `49,603` cells (`23,311 LUT4`, `24,475 FF`, **`524 CCU2C` `−21.6%` vs v4**, `165 L6MUX21`, `1,081 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, **`771.45 MB` peak `−5.3%` vs v4**, `136.23s` user, hash `c118e4824b`) |
| `scripts/merge_ecp5_lsr.py` (core) | **PASS** | Merged `5,965` dup `LSR_LUT4`; **`43,638` cells (`−500` vs v4)**, **`17,346 LUT4` (`−375` vs v4)**, control sets `391` |
| `nextpnr-ecp5` P&R (`router2`, `seed=1`, `alpha=0.25`) | **PASS (clk < 50 MHz)** | `LFE5U-85F-6CABGA381`, **`71` iters (`277.48s`, `−24.1%` vs v4)**, `565,327` wires (`−2,856`), `0` overuse; **`cfg_clk = 133.49 MHz` (`+23.6%` PASS)**, **`clk = 42.05 MHz`** (`cp0` logic `1.345 ns`, `13` hops) |
| `ecppack` (`.bit` bitstream) | **PASS** | `build/netcore_x1_v5_ecp5_85f.bit` (**`780,578` B / `762 KB` compressed**, checksum `0x098d1502`). *Generic 25-pin `DCCA` timing wrapper; no devboard `.lpf`.* |
| LibreLane v2.4.2 SKY130A (`.gds`) | **PASS (2 blocks)** | **`netcore_parser_512b.gds`** (`11.2 MB`, **`0/0` antenna!**) & **`lpm_ipv4_lookup.gds`** (`20.4 MB`, **`2/2` antenna `−90%`**): `0` Route/Magic/KLayout DRC, `0` LVS, `0` setup/hold vio `@50 MHz` |

Total RTL simulation assertions: **`109` `check()` calls (`0` failures)** + **`7/7` Z3 BMC proofs**.

## 3. ECP5-85F Synthesis & STA Evolution Through v5 (historical; v6c–v8 in Sections 8–10)

| Metric | Baseline (Async FF) | BRAM v1 | Hardened v2 + LSR | Hardened v3 + DPRAM | Hardened v4 (2-stg CSA) | **Hardened v5 (Split CMD + Barrel LPM)** | Δ vs Baseline |
|---|---:|---:|---:|---:|---:|---:|---:|
| Runtime (Yosys CPU user) | `547.18s` | `153.28s` | `177.03s` | `163.12s` | `154.08s` | **`136.23s`** | **`4.02×` faster** |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | `1,086.20 MB` | `814.50 MB` | **`771.45 MB`** | **`−80.9%`** |
| Total cells | `113,628` | `58,660` | `47,814` | `44,803` | `44,138` | **`43,638`** | **`−61.6%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | `18,211` (`21.8%`) | `17,721` (`21.2%`) | **`17,346` (`20.7%`)** | **`−66.8%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | `24,131` (`28.9%`) | `24,369` (`29.1%`) | **`24,475` (`29.3%`)** | **`−56.6%`** |
| `TRELLIS_DPR16X4` | `0` | `0` | `0` | `32` | `32` | **`32`** | FWFT CDC RAM |
| `CCU2C` | `1,838` | `1,841` | `640` | `649` | `668` | **`524`** | **`−71.5%`** |
| `PFUMX` / `L6MUX21` | `2,465` / `667` | `1,755` / `427` | `1,421` / `308` | `1,431` / `334` | `1,147` / `186` | **`1,081` / `165`** | **`−56.1%` / `−75.3%`** |
| `MULT18X18D` (DSP) | `1` | `1` | `0` | `0` | `0` | **`0`** | **`−100%`** |
| `DP16KD` (`/ 208`) | `0` (`0%`) | `15` (`4 KB`) | `15` (`4 KB`) | `15` (`16 KB`) | `15` (`16 KB`) | **`15` (`16 KB`)** | `9,216 B` jumbo |
| Control sets / LSR merged | — | — | `276` / `5,044` | `263` / `5,621` | `264` / `5,859` | **`391` / `5,965`** | Split cmd regs |
| Post-route `cfg_clk` | — | — | `59.69 MHz` | `151.22 MHz` | `108.03 MHz` | **`133.49 MHz`** | **`+23.6%` vs v4** |
| Post-route `clk` | — | Incomplete | `31.40 MHz` | `30.23 MHz` | `42.94 MHz` | **`42.05 MHz`** | `1.35 ns` logic |
| Router2 iters / time | — | — | — | `96` / `367s` | `92` / `365.82s` | **`71` / `277.48s`** | **`−24.1%` faster** |
| ECP5 Bitstream (`.bit`) | — | — | — | `764 KB` | `765 KB` | **`762 KB` (`780,578 B`)** | `ecppack --compress` |
| Logfile hash | `3c70224340` | `e77d1cdabd` | `f9bef15d27` | `7e7d92ccef` | `93198d3d07` | **`c118e4824b`** | `0` check problems |

## 4. `nextpnr-ecp5` v5 Root-Cause Analysis & Post-Route STA

- **What v5 eliminated (`FR-V5-001`):**
  1. Splitting `cmd_reg` in `rtl/netcore_x1_top.v` into predicate-gated per-table registers (`tcam_*_r` `122b`, `lpm_*_r` `51b`, `cry_*_r` `53b`) with registered write strobes reduced high-fanout nets (`>= 140` loads) across the wrapped netlist from **`51 → 8`**.
  2. Replacing Verilog dynamic packed-vector bit-selects (`vld_mem[cfg_index] <= ...`) with explicit `for` loops in `crypto_policy_exact.v`, `lpm_ipv4_lookup.v`, `tcam_acl_lookup.v`, and `pkt_buffer_ctrl.v`, plus replacing the 32-step comparator loop in `lpm_ipv4_lookup.v` with barrel-shift `cfg_mask_c = cfg_plen[5] ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> cfg_plen[4:0])`, eliminated **`144 CCU2C`** carry cells (`668 → 524`; `u_crypto` `CCU2C: 16 → 0`, `u_lpm` `CCU2C: 128 → 48`).
- **Wrapper Netlist (`build/ecp5_timing_wrap_v5_lsr.json`):** Raw `51,365` (`131.60s`, `702.16 MB`, hash `a923b541e2`) → merged **`44,586` cells** (`LUT4: 17,351`, `TRELLIS_FF: 25,287`, `CCU2C: 524`, `L6MUX21: 169`, `PFUMX: 1,208`, `DP16KD: 15`, `DPR16X4: 32`).
- **P&R Seed / Flag Findings (`nextpnr-ecp5 0.6`):**
  - `--parallel-refine` degraded SA timing cost (`6,296`) and diverged in `router2` — removed from `Makefile`.
  - `seed=3` (`alpha=0.25`/`0.35`) packed into `4,677`/`4,681` tiles and oscillated in `router2`.
  - **`seed=1, alpha=0.25` (final):** `4,762` tiles (`hot>=12 = 1,296`, `105` fewer hot tiles than v4), **`router2` `71` iters (`277.48s`), `565,327` wires (`−2,856` vs v4), `overused=0`, `archfail=0`**, checksum `0x098d1502`, `1 warning, 0 errors`.
- **Post-Route Timing (`build/pnr_ecp5_report_v5_s1_a25.json`):**
  - **`cfg_clk = 133.49 MHz` (`PASS` at `50.00 MHz`, `+23.6%` vs v4 `108.03 MHz`)** — `cp1 = 7.491 ns` (`0.964 ns` logic, `5.610 ns` routing, `11` hops inside `u_cdc`).
  - **`clk = 42.05 MHz` (`FAIL` at `50.00 MHz`)** — `cp0 = 23.783 ns` (**`logic = 1.345 ns` `−71.9%` vs v4 `4.786 ns`**, `routing = 21.913 ns`, **`13` hops vs v4 `81` hops**). **`cmd_reg → u_crypto.vld_mem` is completely gone.** New bottleneck (`FR-V6-001`): a single **`13.909 ns` high-fanout net** from `u_parser.phv_TRELLIS_FF_Q_5` `(71,27)` to `u_tcam` `(38,51) → gen_l2_bank[0].g3`.
  - Cross-domain delays: `cfg_clk → clk: 1.34 ns`, `clk → cfg_clk: 1.52 ns`.
- **ECP5 Bitstream (`ecppack --compress`):** `build/netcore_x1_v5_ecp5_85f.bit` (**`780,578` bytes / `762 KB`**). Generic 25-pin `DCCA` timing wrapper; board `.lpf` required before flashing hardware.

## 5. LibreLane v2.4.2 SKY130A ASIC RTL→GDSII Results (`v5_sky130`)

Macro-free core blocks signed off via `ghcr.io/librelane/librelane:2.4.2` (`sky130A`, `sky130_fd_sc_hd`, `CLOCK_PERIOD = 20.0 ns = 50 MHz`, `RT_MAX_LAYER = met4`, `RUN_HEURISTIC_DIODE_INSERTION: true`, `DIODE_ON_PORTS: "in"`, `GRT_ANTENNA_ITERS: 10`, `GRT_ANTENNA_MARGIN: 25`, `RUN_POST_GRT_DESIGN_REPAIR: true`):

| Block | `.gds` Size | Die (`µm` / `mm²`) | Std Cells (`diodes`) | Cell Area (`µm²`) / Util | Route / Magic / KL DRC | Netgen LVS | Setup WNS (`SS / TT / FF`) | Hold WNS (`FF`) | Power (`TT`) | Antenna (`nets / pins`) | DRVs (`slew / fan / cap`) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **`netcore_parser_512b`** | `11.2 MB` | `560.0 × 560.0` (`0.3136`) | `9,872` (`2,732`) | `45,822.7` / `17.07%` | **`0 / 0 / 0`** | **`0`** | **`+0.583 / +8.308 / +11.130 ns`** (`0` vio) | **`+0.105 ns`** | `4.30 mW` | **`0 / 0` (was `13 / 15`)** | `22 / 144 / 2` |
| **`lpm_ipv4_lookup`** | `20.4 MB` | `445.17 × 455.89` (`0.2029`) | `14,436` (`4,281`) | `102,548.0` / `54.66%` | **`0 / 0 / 0`** | **`0`** | **`+6.489 / +11.252 / +12.799 ns`** (`0` vio) | **`+0.108 ns`** | `11.40 mW` | **`2 / 2` (was `20 / 29`, `−90%`)** | `90 / 467 / 8` |

- **Negative experiments documented honestly:**
  - `v5b_parser` (`RUN_HEURISTIC_DIODE_INSERTION: false`, `GRT_ANTENNA_MARGIN: 50`) regressed antenna `0/0 → 10/11` — rejected.
  - `v5c_lpm` (`HEURISTIC_ANTENNA_THRESHOLD: 50`, `GRT_ANTENNA_MARGIN: 40`, `GRT_ANTENNA_ITERS: 15`) bloated stdcells to `18,879` (`60.59%` util) and regressed antenna `2/2 → 3/3` (`154/766/10` DRVs) — rejected; tracked [`asic/sky130/lpm_ipv4_lookup/config.json`](../asic/sky130/lpm_ipv4_lookup/config.json) matches winning `v5_sky130`.
- **Full-chip `netcore_x1_top` `.gds` feasibility note:** Converting `16 KB` `beat_mem` (`256 × 512b = 131,072` bits) into flat `sky130_fd_sc_hd` DFFs exceeds the `15 GB` RAM host budget. Verified `sky130_sram_1kbyte_1rw1r_32x256_8.gds` exists in `sky130A/libs.ref/sky130_sram_macros/gds/` — **16 instances** match `256 × 512b` exactly.

## 6. Hardened v5 Open Items (superseded; current status in Section 13)

1. **`FR-V6-001` (`u_parser.phv → 64× u_tcam`, `13.909 ns` single net):** Fixed in v6c (Section 8).
2. **`FR-V5-002` (SKY130A residual antenna & DRVs):** Still open (Section 13).
3. **Full-chip SKY130A `.gds`:** Still deferred; wrap `pkt_buffer_ctrl.v` `beat_mem` with `16 × sky130_sram_1kbyte_1rw1r_32x256_8` macros on a `>= 32 GB` RAM host.
4. **Board `.lpf` & P4_16 VLAN parity:** P4 VLAN parity closed via Docker `p4lang/p4c:latest` (Section 11); board `.lpf` `fpga/ulx3s_85f.lpf` is in place and the v8 board build closed in Section 14.

## 7. v6b Rebuild (2026-12-30, OSS CAD Suite 2026-12-29)

- **RTL change:** `rtl/pkt_buffer_ctrl.v` now registers the `order_q[ord_head]` read into `ord_head_slot_q` with bypass on empty alloc and on free-with-alloc; `tb_netcore_x1_top` passes all checks (`SUMMARY beats=748 drops=9 aborts=3`).
- **New board files:** `fpga/ulx3s_85f_top.v`, `fpga/ulx3s_pll.v` (`EHXPLLL` `25 -> 100/50 MHz`, internal feedback), and `fpga/ulx3s_85f.lpf` (sites copied from `emard/ulx3s` `ulx3s_v20.lpf`: `G2`, `D6`, `B2/C2/C1/D2/D1/E2/E1/H3`, `L4`). The top drives the core with local shift-register stimulus so synthesis keeps the full datapath.
- **Tool versions on this host:** Yosys `0.72+148`, nextpnr-ecp5 `0.11.1-254`, Project Trellis ecppack `1.4-94`, Icarus Verilog `14.0`.
- **`ecp5_timing_wrap` (`build/netcore_x1_v6b_ecp5_85f.bit`, `726 KB`):** `LUT4 17,732`, `TRELLIS_FF 25,294`, `CCU2C 363`, `DP16KD 15`. Post-route `clk = 58.46 MHz` (`PASS` at `50 MHz`, `cp0 = 17.107 ns`, `1.908 ns` logic, `14.674 ns` routing, `19` hops) and `cfg_clk = 126.23 MHz` (`PASS`). `0` errors.
- **`ULX3S-85F` (`build/netcore_x1_v6b_ulx3s_85f.bit`, `720 KB`):** `LUT4 17,753`, `TRELLIS_FF 25,041`, `CCU2C 341`, `DP16KD 15`, `EHXPLLL 1`, `TRELLIS_IO 11`. Post-route `clk_100 = 114.98 MHz` (`PASS` at `100 MHz`, `cp0 = 8.697 ns`) and `clk_50 = 60.26 MHz` (`PASS` at `50 MHz`, `cp1 = 16.595 ns` from `u_buf.len_beats_mem` to `u_buf.beat_mem`, `0.236 ns` logic, `15.410 ns` routing, `5` hops). `0` errors.
- **Note:** these Fmax numbers come from the newer OSS CAD Suite above, not from the Yosys `0.33` runs in Sections 3-4; `FR-V6-001` (TCAM key duplication) was not changed in this rebuild.

## 8. v6c / FR-V6-001 Rebuild (2026-12-30, Ubuntu 24.04 Apt Toolchain)

Implemented `FR-V6-001` on top of `v6b` (`617137a`) using the exact same toolchain generation as Sections 1–6: `iverilog 12.0`, `verilator 5.020`, `yosys 0.33-5build2`, `z3 4.8.12`, `nextpnr-ecp5 0.6-3build5`, `ecppack 1.4-2build4`, and `/usr/bin/python3` `Scapy 2.5.0` (`p4c` / `simple_switch` still `MISSING`, BMv2 `SKIPPED`).

- **RTL & testbench changes:**
  - `rtl/tcam_acl_lookup.v`: Added per-bank `s0_key_r` (`56b`), `s0_valid_r` (`1b`), and `s0_shadow_r` (`1b`) inside `gen_l1_bank` (`4 × 58 = 232` FFs) driven by `(* keep = 1 *) always @(posedge clk or negedge rst_n)`. Aligned `l1_valid` / `l1_shadow` to `s0_valid_0` / `s0_shadow_0` via `if (gb == 0)`.
  - `rtl/netcore_pkg.vh`: Bumped `TCAM_LATENCY` `4 → 5` (`netcore_ma_stage1_acl.v` already supports `5` via `dly3`/`w3`).
  - Updated expected latency in `tb/tb_tcam_banked.v` (`lat = 3`), `tb/tb_stage1_acl.v` (`lat = 4`), `tb/tb_netcore_x1_top.v` (`T1 = 17` cycles), `formal/formal_stage1_acl.v` (`TCAM_LATENCY(5)`), and `scripts/run_formal.py` (`formal_stage1_acl` depth `8 → 10`).
- **Yosys `0.33` anti-merge discovery:** Placing `(* keep = 1 *)` on the `reg` declarations did not stop `opt_merge`, which collapsed 3 of 4 banks into `gen_l1_bank[3]` (`55` FFs in wrap, `0` in core after merging with `u_stage1.dly0`). Moving `(* keep = 1 *)` onto the `always` block preserved all 4 banks cleanly in both core and wrapper netlists:
  - `s0_key_r`: `{0: 56, 1: 56, 2: 56, 3: 56}` (`224` FFs; wrapper `avg = 45.4` loads, `max = 85` vs `183.7` / `334` collapsed)
  - `s0_valid_r`: `{0: 1, 1: 1, 2: 1, 3: 1}` (`4` FFs)
  - `s0_shadow_r`: `{0: 1, 1: 1, 2: 1, 3: 1}` (`4` FFs; `112–113` loads each vs `449` collapsed)
  - `u_parser.phv` max fanout: **`4`** (high-fanout nets `>= 140` loads in wrapper dropped `55 → 17` vs the collapsed build).
- **Functional & formal verification:**
  - `check_no_comments.py .`: **PASS** (`40` files scanned, `0` violations).
  - `iverilog -g2005 -Wall` & `verilator --lint-only -Wall --top-module netcore_x1_top`: **PASS** (`0` warnings, `0` errors, `0` `lint_off` pragmas).
  - `yosys` RTL check (`build/yosys_top.log`): **PASS** (`3,502` RTL cells, `0` processes, `247.10 MB` peak, `36.15s` user, hash `be8693799a`).
  - `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`): **PASS (7/7)** including `formal_stage1_acl` (`depth=10`).
  - `make sim` (6 testbenches): **ALL PASS** (`106/106` checks; `T1 = 17` cycles, `beats=748 drops=9 aborts=3 tx_pkts=50`).
  - `/usr/bin/python3 scripts/gen_test_vectors.py` (`Scapy 2.5.0`): **PASS** (`7/7` exact byte match, `errors=0`).
- **ECP5-85F synthesis (`yosys 0.33` + `merge_ecp5_lsr.py`):**
  - Core (`netcore_x1_top`, `build/yosys_ecp5.log`, hash `94edf5faad`, `141.04s` user, `810.86 MB` peak): raw `54,235` cells → merged **`47,903` cells** (`6,332` dup `LSR_LUT4` → `2` unique; `19,396 LUT4`, `24,842 TRELLIS_FF`, `524 CCU2C`, `746 L6MUX21`, `2,348 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, `CTRL_SETS=392`).
  - Wrapper (`ecp5_timing_wrap`, `build/yosys_v6c_wrap.log`, hash `585ecd7c6c`, `142.88s` user, `867.38 MB` peak): raw `66,091` cells → merged **`58,945` cells** (`7,146` dup `LSR_LUT4` → `4` unique; `23,933 LUT4`, `25,654 TRELLIS_FF`, `524 CCU2C`, `2,835 L6MUX21`, `5,952 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, `CTRL_SETS=392`). *Note:* Yosys `0.33` ABC mapped `HEAD` standalone `tcam_acl_lookup` identically (`15,554 LUT4`, `4,318 PFUMX`, `2,288 L6MUX21`).
- **Post-route STA & bitstream (`nextpnr-ecp5 0.6`, `router2`, `seed=1`, `alpha=0.25`, `--threads 4`, `--freq 50`):**
  - `TRELLIS_COMB: 25,635 / 83,640 (30%)`, `TRELLIS_FF: 25,654 / 83,640 (30%)`, `DP16KD: 15 / 208 (7%)`; HeAP `97.01s`; `router2` `171` iters (`265.67s`), `628,990` wires, `overused=0`, `archfail=0`, checksum `0xfacdccc8`, `1 warning, 0 errors`.
  - **`clk = 49.63 MHz` (`FAIL` at `50.00 MHz` by `0.151 ns` slack; `+18.0%` vs v5 `42.05 MHz`)** — **`u_parser.phv → u_tcam` is completely eliminated from `cp0`.** New `cp0` (`FR-V7-001`): `20.151 ns` (`7.748 ns` logic, `12.403 ns` routing, `121` hops) from `u_stage2.dly2_TRELLIS_FF_Q_50` through `new_ttl_CCU2C` carry chains into `u_stage2.out_desc_TRELLIS_FF_Q_1.DI`.
  - **`cfg_clk = 128.70 MHz` (`PASS` at `50.00 MHz`)** — `cp1 = 7.8 ns` (`1.6 ns` logic, `6.1 ns` routing, `0.4 ns` setup at `u_cdc.mem.0.25$DPRAM_COMB0.WRE`).
  - Cross-domain delays: `<async> -> cfg_clk: 7.06 ns`, `<async> -> clk: 13.78 ns`, `cfg_clk -> <async>: 2.87 ns`, `cfg_clk -> clk: 1.24 ns`, `clk -> <async>: 6.44 ns`, `clk -> cfg_clk: 1.50 ns`.
  - Bitstream: `build/netcore_x1_v6c_ecp5_85f.bit` (**`857,039` bytes / `837 KB`** compressed). `ULX3S-85F` and SKY130A blocks were not rebuilt in this Yosys `0.33` pass (see Sections 5 and 7).
- **Subtle semantic trade-off:** Adding `s0` shifts `cfg_we` visibility by 1 cycle relative to the `lookup_valid` sampling edge (`cfg_we` on the same edge as `lookup_valid` is now seen by `l1` on the following cycle); active-shadow swaps remain atomic because `s0_shadow_r` is sampled alongside `s0_key_r`.

## 9. v7 / v7b / FR-V7-001 Rebuild (2026-12-30, Ubuntu 24.04 Apt Toolchain)

Implemented `FR-V7-001` on top of `v6c` (`64f32fa`) using the same Ubuntu 24.04 apt toolchain (`iverilog 12.0`, `verilator 5.020`, `yosys 0.33-5build2`, `z3 4.8.12`, `nextpnr-ecp5 0.6-3build5`, `ecppack 1.4-2build4`, `/usr/bin/python3` `Scapy 2.5.0`; `p4c` / `simple_switch` still `MISSING`).

- **RTL, formal & testbench changes:**
  - `rtl/netcore_ma_stage2_lpm.v`: Replaced serial `oc_add` / `rfc1624` (7 serial `CCU2C` chains) with parallel 8-bit TTL-1 RFC 1624 increments (`hi_inc = csum_hi + 8'd1`, `lo_inc = {1'b0, csum_lo} + 9'd1`, explicit `0xFEFF -> 0x0000` and `0xFFxx -> {7'd0, lo_inc}` handling), independent of `new_ttl` and `proto`. Exhaustively checked against full RFC 1624 across all `65,536` 16-bit checksums in Python and symbolically proved in `formal/formal_stage2_lpm.v` (`f_rfc1624` assertion, Z3 BMC `d=8`).
  - `rtl/netcore_pkg.vh`: Moved `PHV_PROTO` to `[194:187]` and added `PHV_PIPE_W = 187`, narrowing `netcore_ma_stage1_acl.v` (`-32` FFs), `netcore_ma_stage2_lpm.v` (`-24` FFs), and `s1_phv` in `netcore_x1_core.v` (`-56` FFs total, `0` Verilator warnings, `0` `lint_off` pragmas). Updated port widths/slices in `formal_stage1_acl.v`, `formal_stage2_lpm.v`, `tb_stage1_acl.v`, and `tb_stage2_lpm_csum.v`.
  - `rtl/netcore_parser_512b.v` (`v7b`): Moved `beat0_short_c` and `last_len_bad_c` from stage 0 (`p0_err_no_csum_r`) into stage 1 (`p1_drop_c`) by registering `p0_keep_cnt_r` (`7b`), `p0_tlast_r` (`1b`), and `p0_frame_min_len_r` (`17b`) (`+25` FFs, `0` added latency cycles).
- **Functional & formal verification (`v7b`):**
  - `check_no_comments.py .`: **PASS** (`40` files scanned, `0` violations).
  - `iverilog -g2005 -Wall` & `verilator --lint-only -Wall --top-module netcore_x1_top`: **PASS** (`0` warnings, `0` errors, `0` `lint_off` pragmas).
  - `yosys` RTL check (`build/yosys_top.log`): **PASS** (`3,501` RTL cells, `246.75 MB` peak, `36.10s` user, hash `4f38e2a277`).
  - `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`): **PASS (7/7)** including symbolic `formal_stage2_lpm` RFC 1624 equivalence (`depth=8`).
  - `make sim` (6 testbenches): **ALL PASS (`106/106` checks; `T1 = 17` cycles, `beats=748 drops=9 aborts=3 tx_pkts=50`)**.
  - `/usr/bin/python3 scripts/gen_test_vectors.py` (`Scapy 2.5.0`): **PASS (`7/7` exact byte match, `errors=0`)**.
- **ECP5-85F synthesis (`yosys 0.33` + `merge_ecp5_lsr.py`):**
  - `u_stage2` `CCU2C` dropped **`56 → 13` (`−76.8%`; total chip `CCU2C: 524 → 481`)**.
  - `v7b` Core (`build/yosys_ecp5.log`, hash `cb1a1c2fc4`, `138.73s` user, `826.08 MB` peak): merged **`47,667` cells** (`6,301` LSR merged; `19,286 LUT4`, `24,811 FF`, `481 CCU2C`, `719 L6MUX21`, `2,323 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, `CTRL_SETS=392`).
  - `v7b` Wrapper (`build/yosys_v7b_wrap.log`, hash `6219981d6a`, `161.36s` user, `1,065.43 MB` peak): merged **`58,679` cells** (`7,115` LSR merged; `23,850 LUT4`, `25,623 FF`, `481 CCU2C`, `2,783 L6MUX21`, `5,895 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, `CTRL_SETS=392`).
- **Post-route STA & negative P&R sweep findings (`nextpnr-ecp5 0.6`, `router2`, `--threads 4`, `--freq 50`):**
  - `v7` (pre-parser cut) `seed=1, alpha=0.25`: hit 10-min timeout at `iter=48` (`overused=324`). `seed=2, alpha=0.25`: routed cleanly (`120` iters, `393.19s`, `overused=0`, `853,035 B` `.bit`), **`u_stage2` gone**, `cfg_clk = 120.77 MHz` (`PASS`), `clk = 42.15 MHz` (1 single outlier endpoint: `s_tkeep_r[31] → in_keep_cnt → 6.054 ns route → u_parser.last_len_bad_c → p0_err_no_csum_r`, `23.727 ns`).
  - `v7b` `alpha=0.25` (`seed=1`/`seed=2`) and `alpha=0.4` (`seed=1`): HeAP stopped early (`6–10` iters, `wirelen 175K–199K`) and congested in `router2` (`overused 3,953–10,096` after 10 min).
  - **`v7b` `seed=1, alpha=0.1` (default, final):** HeAP ran `21` iters (`wirelen = 150,029`, `−24.6%` vs `alpha=0.4`), `router2` converged in **`58` iters (`287.01s`, `637,391` wires, `overused=0`, `archfail=0`, checksum `0x9d077e58`, `1 warning, 0 errors`)**.
    - **`clk = 49.06 MHz` (`FAIL` at `50.00 MHz` by `0.382 ns` slack)** — **`u_stage2` (`new_ttl_CCU2C`) and `u_parser` (`last_len_bad_c`) are both eliminated from `cp0`!** Logic delay dropped **`7.748 → 1.705 ns` (`−78.0%`, `121 → 13` hops)**; routing is `18.677 ns` (`20.382 ns` total). New `cp0` (`FR-V8-001`): `u_dep.state[1] → desc_push → desc_wptr decoder → 10.5 ns route → desc_mem[4]_TRELLIS_FF_Q_127.CE`.
    - **`cfg_clk = 102.41 MHz` (`PASS` at `50.00 MHz`)** (`cp1 = 9.8 ns`: `1.8 ns` logic, `8.0 ns` routing).
    - Cross-domain delays: `<async> -> cfg_clk: 7.99 ns`, `<async> -> clk: 12.76 ns`, `cfg_clk -> <async>: 4.89 ns`, `cfg_clk -> clk: 1.52 ns`, `clk -> <async>: 6.39 ns`, `clk -> cfg_clk: 1.49 ns`.
    - Bitstream: `build/netcore_x1_v7b_ecp5_85f.bit` (**`860,363` bytes / `841 KB`** compressed).

## 10. v8 / FR-V8-001 Timing Closure (2026-12-30, Ubuntu 24.04 Apt Toolchain)

Implemented `FR-V8-001` on top of `v7b` (`9f85a07`) using the same Ubuntu 24.04 apt toolchain (`iverilog 12.0`, `verilator 5.020`, `yosys 0.33-5build2`, `z3 4.8.12`, `nextpnr-ecp5 0.6-3build5`, `ecppack 1.4-2build4`, `/usr/bin/python3`; native `p4c` / `simple_switch` / `simple_switch_CLI` remained `MISSING` during this stage, and BMv2 P4 was verified afterwards via Docker in Section 11).

- **RTL change (`rtl/netcore_x1_core.v`):**
  - Converted async-read FF array `desc_mem` (`16 × 136b = 2,176 TRELLIS_FF` + 16:1 read mux) into a reset-free synchronous-read distributed RAM (`desc_mem`) + reset-free 1-word FWFT output register `desc_head_q` (`136b`), with `desc_valid_q` and `mem_cnt` under async `rst_n`.
  - Decoupled `mem_wr_en = s3_valid && !load_from_push && !mem_full` from `u_dep.state` / `dep_ready` completely, eliminating the `10.5 ns` routing hop into `desc_mem[4].CE`.
  - Bypass on empty (`load_from_push = s3_valid && !desc_valid_q && mem_empty`) preserves exact `T1 = 17` cycle latency (`0` added cycles). Same-cycle read/write collisions cannot occur because `desc_rptr == desc_wptr` only when `mem_empty` or `mem_full`.
- **Functional & formal verification (`v8`):**
  - `check_no_comments.py .`: **PASS** (`40` files scanned, `0` violations).
  - `iverilog -g2005 -Wall` & `verilator --lint-only -Wall --top-module netcore_x1_top`: **PASS** (`0` warnings, `0` errors, `0` `lint_off` pragmas).
  - `yosys` RTL check (`build/yosys_top.log`): **PASS** (`3,463` RTL cells, `$memrd = 3`, `$memwr_v2 = 3`, `0` processes, `246.54 MB` peak, `37.28s` user, hash `0251efbbbb`).
  - `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`): **PASS (7/7)**.
  - `make sim` (6 testbenches): **ALL PASS (`106/106` checks; `T1 = 17` cycles, `beats=748 drops=9 aborts=3 tx_pkts=50`)**.
  - `/usr/bin/python3 scripts/gen_test_vectors.py` (`Scapy 2.5.0`): **PASS (`7/7` exact byte match, `errors=0`)**.
- **ECP5-85F synthesis (`yosys 0.33` + `merge_ecp5_lsr.py`):**
  - `desc_mem` mapped cleanly to **`34 TRELLIS_DPR16X4`** (`0` `desc_mem` FFs) + **`136` `desc_head_q` FFs**; total chip `TRELLIS_DPR16X4` rose `32 → 66`. All 4 duplicated TCAM bank registers remained intact (`s0_key_r: {0:56,1:56,2:56,3:56}`, `s0_valid_r: {0:1,1:1,2:1,3:1}`, `s0_shadow_r: {0:1,1:1,2:1,3:1}`).
  - Removing the 16:1×136b async read mux also enabled cleaner Yosys ABC mapping in `ecp5_timing_wrap` (`u_tcam`: `37,148 → 29,309`, `u_dep`: `3,367 → 1,817`, `u_stage2`: `2,808 → 1,917`, `u_buf`: `2,875 → 2,314`, `u_lpm`: `4,044 → 3,471`).
  - Core (`netcore_x1_top`, `build/yosys_ecp5.log`, hash `f39bcba7ac`, `135.09s` user, `794.21 MB` peak): merged **`44,238` cells** (`−3,429` / `−7.2%` vs `v7b`; `6,307` dup `LSR_LUT4` → `2` unique; `17,941 LUT4`, `22,777 TRELLIS_FF`, `487 CCU2C`, `733 L6MUX21`, `2,219 PFUMX`, `15 DP16KD`, `66 TRELLIS_DPR16X4`, `0 DSP`, `CTRL_SETS=380`).
  - Wrapper (`ecp5_timing_wrap`, `build/yosys_v8_wrap.log`, hash `a7f7043f67`, `140.59s` user, `762.15 MB` peak, `−303.28 MB` vs `v7b`): merged **`45,267` cells** (`−13,412` / `−22.9%` vs `v7b`; `7,121` dup `LSR_LUT4` → `4` unique; `17,991 LUT4`, `23,589 TRELLIS_FF`, `487 CCU2C`, `737 L6MUX21`, `2,382 PFUMX`, `15 DP16KD`, `66 TRELLIS_DPR16X4`, `0 DSP`, `CTRL_SETS=380`).
- **Post-route STA closure & negative P&R sweep findings (`nextpnr-ecp5 0.6`, `--freq 50`):**
  - Negative runs recorded honestly: `s1_a10` (`wirelen=119,997`, post-place `35.89 MHz`) diverged (`iter=55: 569 → iter=63: 1,008`); `s1_a25` (`wirelen=145,107`, post-place `32.76 MHz`) hit a 1-wire cycle in `router2` (`iter=53..531`, `overused=1`) and `router2 --tmg-ripup` (`iter=17..712`, `overused=1`, `tmgfail=0`), while `router1` (`71,391` arcs left at `352.8s`) and `--disable-router-lutperm` (`iter=14: overused=5,523`) were slower; `s2_a25` (`wirelen=135,876`, post-place `45.95 MHz`) lingered at `overused=5,886` (`iter=23`); `s1_a30` (`wirelen=147,477`, post-place `33.41 MHz`) lingered at `overused=6,797` (`iter=16`).
  - **`s3_a25` (`seed=3, alpha=0.25`, final — PASS):** `TRELLIS_COMB: 19,815 / 83,640 (23%)`, `TRELLIS_FF: 23,589 / 83,640 (28%)`, `TRELLIS_RAMW: 66 / 10,455 (0%)`, `DP16KD: 15 / 208 (7%)`; HeAP `107.65s` + SA `167.38s` (`wirelen=140,334`, post-place `42.69 / 116.27 MHz`); `router2` converged in **`69` iters (`277.50s`), `543,577` wires (`−93,814` / `−14.7%` vs `v7b`), `overused=0`, `archfail=0`, checksum `0x93446f62`, `0 warnings, 0 errors`**.
    - **`clk = 55.73 MHz` (`PASS` at `50.00 MHz`, `+2.056 ns` slack, `+13.6%` vs `v7b` `49.06 MHz`, `+32.5%` vs `v5` `42.05 MHz`, `+84.4%` vs `v3` `30.23 MHz`)** — `cp0 = 17.944 ns` (`3.404 ns` logic, `14.540 ns` routing; `1 clk-to-q + 12 logic + 13 routing + 1 setup = 27` path entries) from `u_dut.u_core.u_tcam.l2_bank_hit_TRELLIS_FF_Q_1` to `u_dut.u_core.u_tcam.offload_o_TRELLIS_FF_Q`. **`desc_mem[4].CE`, `u_dep`, `u_stage2`, and `u_parser` are all gone from `cp0`.**
    - **`cfg_clk = 150.69 MHz` (`PASS` at `50.00 MHz`, `+13.364 ns` slack, `+47.1%` vs `v7b` `102.41 MHz`)** — `cp1 = 6.636 ns` (`0.525 ns` logic, `6.111 ns` routing; `5` path entries) from `u_dut.u_cdc.wr_bin_TRELLIS_FF_Q_2` to `u_dut.u_cdc.mem.0.28$DPRAM_COMB0`.
    - Cross-domain delays: `<async> -> cfg_clk: 13.51 ns`, `<async> -> clk: 16.76 ns`, `cfg_clk -> <async>: 3.43 ns`, `cfg_clk -> clk: 1.45 ns`, `clk -> <async>: 4.55 ns`, `clk -> cfg_clk: 1.48 ns`.
    - Bitstream: `build/netcore_x1_v8_s3_ecp5_85f.bit` (**`772,618` bytes / `755 KB`** compressed, smallest wrapper `.bit` produced to date).
- **Honest scope caveat:** `250 MHz` remains a nominal SmartNIC target (**not closed on ECP5-85F**, which closes at `55.73 MHz`). `ULX3S-85F` under Yosys `0.33` / nextpnr `0.6` and SKY130A blocks (`FR-V5-002`) were not completed in this pass; BMv2 P4 (incl. `802.1Q` parity) was verified via Docker in Section 11, and the ULX3S-85F v8 board build was closed separately in Section 14.

## 11. BMv2 P4 Verification via Docker `p4lang/p4c:latest` (2026-12-30)

Native `p4c` / `simple_switch` / `simple_switch_CLI` remain `MISSING` on the host; pulled official **`p4lang/p4c:latest`** (`e4c25555e21e`, `sha256:e4c25555e21ec709412cc5b549f9efae59ec941cb6855b2346c7da92559ad3b8`, `930 MB` compressed / `4.24 GB` disk) under `Docker 29.10.0`, which [run_bmv2_check.py](../scripts/run_bmv2_check.py) invokes automatically without modifying any runner code.

- **Container tool versions (`FOUND` inside `p4lang/p4c:latest`):**
  - `p4c 1.2.5.20` (`BUILD: Release`)
  - `/usr/local/bin/simple_switch` `1.15.9`
  - `/usr/local/bin/simple_switch_CLI`
  - `/root/p4-python-venv/bin/python3` `scapy 2.5.0`
- **Baseline run (`11/11` untagged):** `python3 scripts/run_bmv2_check.py` (exit `0`) passed `7/7` byte-exact forwarded and `4/4` drops suppressed (`errors=0`).
- **802.1Q VLAN parity update (`p4/netcore_x1.p4` + `scripts/bmv2_packet_diff.py`):**
  - Added `ETHERTYPE_VLAN = 0x8100`, `header vlan_t { pcp, dei, vid, etherType }`, `state parse_vlan` (single-tag `0x8100 → 0x0800` only; nested `0x8100`, `0x88A8`, and VLAN-ARP fall through to `parse_unsupported`), and `packet.emit(hdr.vlan)`.
  - Added 5 test cases: `VLAN1_8021q_tcp` (`78 B`, `TCI=0x0064`), `VLAN2_8021q_full` (`78 B`, `TCI=0x2123`, combined `offload_flags=0x3`), `VLAN3_qinq_8100` (drop), `VLAN4_qinq_88a8` (drop), and `VLAN5_arp_drop` (drop).
  - `check_no_comments.py .`: **PASS** (`40` files, `0` violations).
  - `python3 scripts/run_bmv2_check.py` (exit `0`): **`9/9` forwarded byte-exact**, **`7/7` drops suppressed**, BMv2 trace confirmed `meta.offload_flags` transitions on `VLAN2_8021q_full` (lines `203` & `250`), `build/bmv2/bmv2_summary.json`: `cases_total: 16, expected_forwarded: 9, got_forwarded: 9, errors: 0` (**`BMv2 DIFF: ALL PASS`**).

## 12. ULX3S-85F v8 Rebuild Attempt (2026-12-30, Ubuntu 24.04 Apt Toolchain — superseded by Section 14)

Attempt with `yosys 0.33` + `nextpnr-ecp5 0.6` (`timeout 540s`): synthesis passed (`40,619` cells, `15,603 LUT4`, `23,330 FF`, `565.22 MB`, hash `bef73969e9`), but `router2` timed out on `s1_a25` (`iter=31, overused=2,141`) and `s3_a25` (`iter=26, overused=2,850`); `s2_a25` was canceled at `iter=8`. The 11 IO pins and derived `100 MHz` constraint made `router2` slow (`~17–20s/iter`). Superseded by Section 14 (`nextpnr-ecp5 0.11.1`), which closed timing at `clk_50 = 50.15 MHz`.

## 13. Current Status & Open Items (Hardened v8)

- **Closed:** ECP5-85F timing (`clk = 55.73 MHz`, `cfg_clk = 150.69 MHz`, both `PASS` at `50.00 MHz`, `0 warn / 0 err`); `FR-V8-001`; ULX3S-85F board build (`clk_100 = 126.10 MHz`, `clk_50 = 50.15 MHz`, `716,516 B` `.bit`, Section 14); P4_16 `802.1Q` parity (`16/16` BMv2 PASS via Docker, `errors=0`); RTL simulations (`109/109`), formal BMC (`7/7`), and vector check (`9/9` in the 2027-01-01 re-run, Section 18).
- **Open (`FR-V5-002`):** `2` residual antenna nets on `lpm_ipv4_lookup` plus non-zero post-GRT slew/fanout/cap DRVs on both SKY130A blocks (`v5_sky130`, not re-run in `v6c–v8`).
- **Deferred:** full-chip `netcore_x1_top` SKY130A `.gds` (needs `16 × sky130_sram_1kbyte_1rw1r_32x256_8` macros) and DFT scan/BIST (`dft.signoff = false`).
- **Not claimed:** `250 MHz` timing closure on ECP5-85F, CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, inline AES-GCM/ChaCha20, CMS/INT8 anomaly engines, VOQ/WFQ/ECN/PFC, QinQ forwarding, IPv6/VXLAN, and analog CDC MTBF.

## 14. ULX3S-85F v8 Board Timing Closure (2026-12-30, OSS CAD Suite 2026-12-30)

Built `fpga/ulx3s_85f_top.v` + `fpga/ulx3s_pll.v` + `fpga/ulx3s_85f.lpf` on the v8 RTL with OSS CAD Suite `2026-12-30`: `yosys 0.72+157` (git `fab4e8ecc`), `nextpnr-ecp5 0.11.1-257-gad890a9a`, `ecppack 1.4-94-g8e1feb3`, Python `3.12.3`.

- **Build command:** `make ulx3s-v8` (equivalent to `PATH="$OSS/bin:$PATH" nextpnr-ecp5 --85k --package CABGA381 --threads 2 --seed 2 --placer-heap-alpha 0.25 --router router2 --freq 50 --timing-allow-fail --lpf fpga/ulx3s_85f.lpf ...`).
- **Synthesis (`build/yosys_ulx3s_v8.log`, hash `1fcc8fa511`, `73.77s` total / `49.68s` user, `466.59 MB` peak):** merged `41,427` cells (`16,268 LUT4`, `23,333 TRELLIS_FF`, `322 CCU2C`, `284 L6MUX21`, `1,124 PFUMX`, `66 TRELLIS_DPR16X4`, `15 DP16KD`, `1 EHXPLLL`).
- **Place & route (`build/nextpnr_ulx3s_v8.log`, `build/pnr_ulx3s_report_v8.json`):** `TRELLIS_COMB: 17,520 / 83,640 (21%)`, `TRELLIS_FF: 23,333 / 83,640 (28%)`, `DP16KD: 15 / 208 (7%)`, `EHXPLLL: 1 / 4 (25%)`, `TRELLIS_IO: 11 / 205 (5%)`, `TRELLIS_RAMW: 66 / 10,455 (0%)`. `HeAP 31.37s` + `SA 125.32s`, `router2` converged in **`29` iters (`130.07s`), `492,013` wires, `overused=0`, `archfail=0`, checksum `0x3d34b0f0`, `1` warning / `0` errors**.
  - **`clk_100 = 126.10 MHz` (`PASS` at `100.00 MHz`)**
  - **`clk_50 = 50.15 MHz` (`PASS` at `50.00 MHz`)** — critical path is the core `u_tcam.off_mem` chain (same `u_tcam` Stage-3 structure as the wrapper build); cross-domain delays `cfg_clk→clk: 1.46 ns`, `clk→cfg_clk: 1.28 ns`.
  - Negative runs: `seed=1, alpha=0.25` routed (`35` iters, `490,800` wires, `0` ov) but missed timing at `clk_50 = 44.40 MHz` (FAIL) and `clk_100 = 117.62 MHz` (PASS); `seed=3, alpha=0.25` oscillated in `router2` (`iter=82, overused=438`) and was stopped.
- **Bitstream:** `build/netcore_x1_v8_ulx3s_85f.bit` (**`716,516 B` / `700 KB`** compressed, SHA-256 `1c3cb65b29f61aa4d47af4f85e265832483a50f2a355db334a0694377bde2fe8`). The `make ulx3s-v8` target checks the final post-route `Max frequency` lines for `FAIL` and aborts if timing does not pass (`post-place` estimate lines are ignored).
- **Board scope:** wrapper is a self-test harness (PRNG AXI-Stream stimulus, CSR reads, periodic CDC writes, 8 LEDs); it has no live Ethernet port because the ULX3S board has no RJ45 GbE PHY. Flash and LED verification steps are in [docs/board_flash.md](../docs/board_flash.md).

## 15. Simulation Throughput Benchmarks (Icarus Verilog 14.0, 2026-12-31)

`tb/tb_netcore_x1_top.v` adds three benchmark blocks after the functional checks (`make sim` with OSS CAD Suite `2026-12-30`, `iverilog 14.0 devel`, `vvp`); all six testbenches pass with **`109/109` checks**. Simulation clock is `4 ns` (`250 MHz` abstract), so results are reported first in cycles; Gbps/Mpps figures are calculated at the nominal `50 MHz` board clock.

- **BENCH1 sustained 8-beat packets:** `128` packets × `8` beats = `1024` beats, `1024` input beats, **`1422` cycles** (includes pipeline fill/drain), **`0.7201` beat/cycle**, `230` input stall cycles.
- **BENCH2 worst-case 64B (1 beat/packet):** `512` packets, `512` input/output beats, **`2061` cycles**, **`0.2484` packet/cycle** (`0.2484` beat/cycle), `1487` input stall cycles. Calculated at `50 MHz`: **`12.421 Mpps`**, **`6.360 Gbps` raw** (`512b`), **`8.347 Gbps` line-equivalent** (`(64+20) × 8` bytes/frame).
- **BENCH3 low `m_tready`:** `1024`-cycle window with `m_tready` high `1` of every `8` cycles, continuous valid 64B packets offered: **`142` accepted**, **`142` outputs**, **`0` drops**, **`0` aborts**, `882` input stall cycles; input `0.1387` packet/cycle, drain completed in `1086` cycles total.
- **Observation:** for this traffic mix, small 1-beat packets are limited to about `0.25` packet/cycle and 8-beat packets reach `0.72` beat/cycle; low `m_tready` causes backpressure stalls (`s_tready` low), not packets dropped. No RTL change was made for this benchmark.

## 16. ULX3S-85F Soak Test Wrapper (2026-12-31, OSS CAD Suite 2026-12-30)

Added `fpga/ulx3s_85f_soak_top.v` and `make ulx3s-v8-soak` (same `seed=2`, `alpha=0.25`, `router2`, `--freq 50`, `fpga/ulx3s_85f.lpf` as `ulx3s-v8`). The wrapper generates continuous 1-beat 64B IPv4/TCP frames (src `10.0.0.1`, dst `10.0.0.5`, dport `0x4321`) after writing an LPM rule (`10.0.0.0/24 → egress 7`) over CDC; every 64th packet has a deliberately bad IPv4 header checksum and every 128th packet asserts `s_tuser`. `crc_err` counts injected bad IPv4 header checksum frames (the core has no L2 FCS checker); `rx/tx/drop/abort` count packet starts/output `tlast`/`dbg_drop_pulse`/`dbg_abort_pulse`. A 32-bit signature (`sig`) folds output `m_tdata/m_tkeep` and debug fields so synthesis does not prune the datapath. Status is sent every 1 s on `ftdi_rxd` (`L4`, `115200 8N1`): `SOAK rx=........ tx=........ drop=........ abort=........ crc=........ sig=........` (hex, CRLF).

- **Synthesis (`build/yosys_ulx3s_soak_v8.log`, hash `64b427a220`, `66.18s` total / `48.66s` user, `460.32 MB` peak):** `36,536` cells (`15,066 LUT4`, `19,358 TRELLIS_FF`, `254 CCU2C`, `532 L6MUX21`, `1,229 PFUMX`, `66 TRELLIS_DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `14` unique warnings / `24` total (same Yosys memory-replacement notices), `0` errors.
- **Place & route (`build/nextpnr_ulx3s_soak_v8.log`, `build/pnr_ulx3s_soak_report_v8.json`):** `TRELLIS_COMB 16,166 / 83,640 (19%)`, `TRELLIS_FF 19,358 / 83,640 (23%)`, `DP16KD 15 / 208 (7%)`, `TRELLIS_RAMW 66 / 10,455 (0%)`, `EHXPLLL 1 / 4 (25%)`, `TRELLIS_IO 11 / 205 (5%)`, `DCCA 2 / 56 (3%)`. `HeAP 27.85s`, `SA 111.87s`; `router2` converged in **`23` iters (`81.38s`), `412,739` wires, `overused=0`, `archfail=0`, checksum `0xa8cbcf1f`, `0` warnings / `0` errors**.
  - **`clk_100 = 118.18 MHz` (`PASS` at `100.00 MHz`)** — critical path `8.45 ns` (`1.23 ns` logic, `7.23 ns` routing).
  - **`clk_50 = 56.58 MHz` (`PASS` at `50.00 MHz`)** — critical path `17.67 ns` (`2.46 ns` logic, `15.22 ns` routing) through `u_top.u_core.u_buf.order_q`.
- **Bitstream:** `build/netcore_x1_v8_ulx3s_85f_soak.bit` — **`657,018 B` (`642 KB`)**, SHA-256 `ee679e14ffaf94f68811970249a7de1bdc6ffc45d8a6bb72b751b8376651e25d`.
- **Functional sanity simulation (temporary testbench with stub PLL, not committed):** after `12,000` `clk_50` cycles: `rx=2961 tx=2888 drop=58 abort=12 crc=46` (`drop = crc + abort`; 15 packets in flight), `sig=815e0000`; UART decoded `SOAK rx=0000` at `115200 8N1`.
- **LED map:** `led[0]` heartbeat, `led[1]` `pll_locked`, `led[2]` `s_tready`, `led[3]` `m_tvalid`, `led[4]` UART busy, `led[5]` drop seen, `led[6]` abort seen, `led[7]` crc-seen (last three sticky until reset).
- **Scope:** wrapper is a 1-beat 64B self-load soak harness without external Ethernet; not a replacement for real traffic testing. Board flash was not run on hardware.

## 17. Documentation & Web Sync (2027-01-01)

This pass updated [README.md](../README.md), [docs/architecture.md](../docs/architecture.md), [docs/spec_matrix.md](../docs/spec_matrix.md), [docs/board_flash.md](../docs/board_flash.md), [docs/board_test_checklist.md](../docs/board_test_checklist.md), [web/](../web/), [design_state.json](../design_state.json), and added [docs/roadmap.md](../docs/roadmap.md). No RTL, testbench, formal, P4, or FPGA source changed.

- **Environment check on the 2027-01-01 host (`make env`, Python 3.12.3):** `iverilog` `MISSING`, `vvp` `MISSING`, `verilator` `MISSING`, `yosys` `MISSING`, `yosys-smtbmc` `MISSING`, `z3` `MISSING`, `nextpnr-ecp5` `MISSING`, `ecppack` `MISSING`, `p4c` `MISSING`, `simple_switch` `MISSING`, `scapy` `MISSING`; `python` `FOUND`.
- **Checks executed in this session:** `python3 scripts/check_no_comments.py .` -> **PASS** (`41` files scanned, `0` violations). Web static files were served locally and `web/app.js` passed `node --check` (Node `v24.22.1`).
- **Not re-run in this session:** lint, simulations, formal BMC, vector check, BMv2, Yosys, nextpnr-ecp5, ecppack, LibreLane, and board flash. All rows in Sections 2, 10–16 keep the tool versions and measurement dates recorded there; no `PASS` in those sections was re-measured on 2027-01-01.
- **Remaining hardware gap:** both ULX3S-85F `.bit` files are built and timing-closed, but no real-board flash/UART test has been recorded. Checklist: [docs/board_test_checklist.md](../docs/board_test_checklist.md) Sections 1–8.

## 18. CI Regression Gate and Local Dry Run (2027-01-01)

Added [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) with two jobs on `ubuntu-24.04`:

- **`verify`:** `make env` (with `V6B_TOOLS=""` so apt tools on `PATH` are used), `python3 scripts/check_no_comments.py .`, `make lint`, `make formal`, `make sim`, `python3 scripts/gen_test_vectors.py`, then upload `build/test_vectors.json`.
- **`p4`:** `docker pull p4lang/p4c:latest`, `python3 scripts/run_bmv2_check.py`, then upload `build/bmv2/bmv2_summary.json`.
- Triggers: `push`, `pull_request`, `workflow_dispatch`; concurrency group cancels superseded runs; `contents: read` only.

Fixed a real vector-check bug while preparing the gate: `scripts/gen_test_vectors.py` ignored `vlan_tci` in `scapy_cross_check`, so the two VLAN cases failed under Scapy `2.8.0`. The cross-check now inserts `Dot1Q(vlan=vlan_tci, type=0x0800)` after `Ether` and passes `vlan_tci` through; all `9/9` cases match byte-for-byte.

Local dry run on the 2027-01-01 host (no root and no Docker; tools from downloaded OSS CAD Suite `2026-12-31` plus Ubuntu 24.04 `verilator 5.020` package extracted to `/tmp`):

| Gate | Tool / Version | Result | Measured Details |
| :--- | :--- | :--- | :--- |
| Environment check | `make env` / direct checks | **FOUND / MISSING** | `iverilog 14.0 devel`, `vvp`, `verilator 5.020`, `yosys 0.72+162`, `yosys-smtbmc`, `z3 4.15.5`, `python3 3.12.3`, `scapy 2.8.0`; `p4c`, `simple_switch`, `simple_switch_CLI`, `docker` `MISSING` |
| No-comment policy | `scripts/check_no_comments.py .` | **PASS** | `41` files scanned, `0` violations, exit `0` |
| Lint | `iverilog 14.0` + `verilator 5.020` | **PASS** | exit `0`, `0` warnings, `0` lint_off pragmas. Note: Verilator `5.055` from OSS CAD Suite emits `Warning-SYNCASYNCNET` on `rtl/rst_sync.v`, so the lint dry run used `verilator 5.020` (same as Ubuntu 24.04 apt and CI) |
| Formal BMC | `yosys-smtbmc -s z3 --unroll` | **PASS (7/7)** | `parser d=4`, `lpm_mask d=7`, `pkt_buffer d=20`, `stage1 d=10`, `stage2 d=8`, `cdc d=20`, `rst d=12`, exit `0` |
| RTL simulations | `iverilog 14.0` + `vvp` | **PASS (109/109)** | `0` failures; `T1=17`, `beats=748 drops=9 aborts=3 tx_pkts=50`; benchmarks unchanged (`0.7201` beat/cycle, `0.2484` pkt/cycle, `142` in/out `0` drops), exit `0` |
| Test vectors | `python3` + Scapy `2.8.0` | **PASS** | `9/9` cases `scapy=True`, `errors=0`, `build/test_vectors.json` written, exit `0` |
| P4 BMv2 | Docker `p4lang/p4c:latest` (CI only) | **NOT RUN LOCALLY** | `p4c`, `simple_switch`, `docker` are `MISSING` on this host; `udocker` pull succeeded but container run timed out and `udocker create` hit a cloud resource limit. The `p4` job stays defined for GitHub Actions; no local P4 result is claimed |

- **Hosted workflow:** passed on PR #5 (`92525fc`): push run `53075926749` and pull-request run `53075934789`, plus `main` merge push run `53076181391` (`23b7ba0`), all completed with `verify` and `p4` jobs green.
- **Verilator 5.055 note:** `SYNCASYNCNET` on `sync_q` in `rtl/rst_sync.v` is a new warning in newer Verilator; no `lint_off` pragma was added. CI pins the Ubuntu 24.04 apt package (`5.020`), which passes with `0` warnings.

## 19. `u_tcam` Stage-Split Experiment (2027-01-01, not adopted)

Tried the Idea 4 split: registered `l3_hit`/`l3_phys`/`l3_valid` inside `tcam_acl_lookup.v`, raised `TCAM_LATENCY` `5 → 6`, added `dly4`/`w4` to `netcore_ma_stage1_acl.v`, and updated the TB/formal latency expectations (`T1 17 → 18`). Tools: `iverilog 14.0`, `verilator 5.020`, `yosys 0.72+162`, `nextpnr-ecp5 0.11.1-263`, `ecppack 1.4-94`, `z3 4.15.5` (the old v8 `55.73 MHz` baseline used `yosys 0.33` + `nextpnr-ecp5 0.6`, so both branches were also rebuilt with the new toolchain for a fair comparison).

- **Simulation:** `109/109` PASS, `T1 = 18` cycles, `beats=748 drops=9 aborts=3`; BENCH1 `0.7196` beat/cycle (`1423` cycles), BENCH2 `0.2483` pkt/cycle (`12.415 Mpps` @ 50 MHz), BENCH3 `141` in/out `0` drops.
- **Formal:** `7/7` PASS (`formal_stage1_acl` depth updated to `TCAM_LATENCY=6`). **Lint:** exit `0` (`0` warnings). **No-comment:** `41` files, `0` violations.
- **Synthesis (`ecp5_timing_wrap`, Yosys `0.72+162`):** split wrapper `42,591` cells (`16,862 LUT4`, `23,778 TRELLIS_FF`, `345 CCU2C`, `245 L6MUX21`, `1,267 PFUMX`, `66 DPR16X4`, `15 DP16KD`, `498.07 MB` peak, hash `cb7e7b1da0`); v8 baseline with the same toolchain `43,872` cells (`17,538 LUT4`, `23,592 TRELLIS_FF`, `333 CCU2C`, `573 L6MUX21`, `1,742 PFUMX`, `66 DPR16X4`, `15 DP16KD`, `513.32 MB` peak, hash `254058d908`).
- **Place and route (`nextpnr-ecp5 0.11.1-263`, `router2`, `alpha=0.25`, `--freq 50 --timing-allow-fail`):**

| Seed | v8 baseline `clk` / `cfg_clk` (MHz) | Split `clk` / `cfg_clk` (MHz) | Split router2 | Split result |
| ---: | :--- | :--- | :--- | :--- |
| 1 | `65.35` / `134.12` | `59.56` / `80.39` | `18` iters, `493,398` wires, `101.64 s`, checksum `0x525c7302` | PASS |
| 2 | `55.36` / `155.84` | `60.00` / `87.34` | `19` iters, `491,967` wires, `83.07 s`, checksum `0x8ab5cf08` | PASS |
| 3 | `59.49` / `132.91` | `67.28` / `125.14` | `21` iters, `486,222` wires, `80.92 s`, checksum `0xd8a85309` | PASS |

- **Bitstream:** `build/netcore_x1_v9_split_s3_ecp5_85f.bit` (`715,198 B`, `ecppack` exit `0`, seed `3`).
- **Critical path:** under the new toolchain, neither baseline nor split has `u_tcam` in `cp0`; baseline paths are `u_buf.len_keep_mem` / `u_buf.beat_mem`, and split paths are `u_buf.beat_mem` / `len_keep_mem` / `m_tready_i → desc_mem`. All three split seeds pass `50 MHz` and exceed `55.73 MHz`, but the same-toolchain baseline reaches `65.35 MHz` on seed 1 and has higher `cfg_clk` on every seed.
- **Decision:** clk median improves slightly (`60.00` vs `59.49 MHz`), mean `62.28` vs `60.07 MHz`, max `67.28` vs `65.35 MHz`; however seed 1 regresses (`59.56` vs `65.35`), `cfg_clk` drops to `80.39–125.14 MHz` (still PASS at 50 MHz), and latency increases by one cycle (`T1 17 → 18`). The gain is not consistent enough to attribute to the split (toolchain change alone lifts the old `55.73 MHz` baseline). The RTL/TB/formal changes were **reverted**; v8 remains the checked-in design.

## 20. Deep Verification Phase 1 & Audit of `2b6ff21` (2027-01-01)

Started Phase 1 of the deep test plan (commit `2b6ff21`, CI push run `53113445217` green on both jobs). **Correction from initial Section 20 note:** commit `2b6ff21` *did* modify synthesizable RTL in `rtl/tcam_acl_lookup.v` to fix a real torn-read bug where `op_mem`/`off_mem` were previously read at `l3` (2 cycles after `l1` matched `key_mem`/`mask_mem`/`valid_mem`), allowing mid-pipeline `cfg_we` writes to tear `(op, off)` from the matched entry. Moving the `op_mem[l1_phys]`/`off_mem[l1_phys]` read into `gen_l1_grp` and pipelining `l1_grp_op`/`l1_grp_off` and `l2_bank_op`/`l2_bank_off` captures the rule atomically and removes `l1_shadow`/`l2_shadow`. The `ifdef FORMAL` property blocks in `rtl/pkt_buffer_ctrl.v` and `rtl/cdc_async_fifo.v` were also extended. Also note that `2b6ff21`'s commit message mentioned `bitwuzla` depths (`8`/`16`) and `run_formal.py` solver fallback/cover mode that were **not** present in the committed `scripts/run_formal.py` (which uses `z3` only, BMC depths `5`/`8`, no `--cover` runner yet).

- **Formal harnesses:** rewrote `formal_pkt_buffer.v` (allocation/free shadow tracking, FIFO head order, commit/err metadata, full/write block), `formal_cdc_fifo.v` (two independent clocks via `clk2fflogic`, golden data scoreboard, occupancy <= `8`, no read when empty), `formal_lpm_mask.v` (all `16` entries, longest-prefix tie-break, config write versus lookup snapshot), `formal_parser_512b.v` (full accepted/drop field checks), and `formal_stage1_acl.v` (full reference PHV for drop, egress, forward and offload masks). Added `formal_tcam_acl.v` (priority tree, mask match, shadow selection, atomic `op`/`off` check) and `formal_deparser.v` (header patch, VLAN `+4 B` offset, keep/last, pop count, drop/abort/done pulses). `cover(...)` assertions exist in `formal_tcam_acl.v` and `formal_pkt_buffer.v` but are not yet executed by `scripts/run_formal.py`.
- **Audit regression test (`tb/tb_tcam_banked.v` `T13`):** added mid-pipeline `cfg_we` overwrite of `op_mem`/`off_mem` while a lookup is in flight. **Negative check** against `main`'s `tcam_acl_lookup.v` failed (`FAIL: T13 mid-pipeline cfg_we does not tear op/off`), confirming the pre-fix torn-read bug; on `2b6ff21`'s `tcam_acl_lookup.v` both `T13` assertions pass.
- **Audit environment check (Ubuntu 24.04 apt, 2027-01-01):** `iverilog 12.0`, `vvp`, `verilator 5.020`, `yosys 0.33`, `yosys-smtbmc`, `z3 4.8.12`, `/usr/bin/python3` (`Python 3.12.3`, `Scapy 2.5.0`), `docker 29.10.0`; `nextpnr-ecp5`, `ecppack`, `p4c`, `simple_switch` `MISSING` on this host.
- **Audit checks executed (2027-01-01):**
  - `check_no_comments.py .`: **PASS** (`43` files, `0` violations).
  - `make lint` (`iverilog -g2005 -Wall`) + `verilator --lint-only -Wall -Irtl --top-module netcore_x1_top`: **PASS** (exit `0`, `0` warnings, `0` `lint_off` pragmas).
  - `make formal` (`yosys 0.33` + `z3 4.8.12`): **PASS (9/9)** BMC (`parser d=4`, `lpm_mask d=6` `1s`, `pkt_buffer d=8` `4s`, `stage1 d=10`, `stage2 d=8`, `tcam_acl d=5` `49s`, `deparser d=6` `14s`, `cdc_fifo d=12` multiclock `4s`, `rst_sync d=12`).
  - `make sim` (`iverilog 12.0` + `vvp`, 6 testbenches): **PASS (111/111)** (`T1 = 17`, `beats=748 drops=9 aborts=3 tx_pkts=50`; `BENCH1 0.7201` beat/cycle, `BENCH2 0.2484` pkt/cycle / `12.421 Mpps` @ 50 MHz, `BENCH3 142` in/out `0` drops).
  - `/usr/bin/python3 scripts/gen_test_vectors.py` (`Scapy 2.5.0`): **PASS (9/9)**, `errors=0`.
  - `make yosys` (`netcore_x1_top`): **PASS** (`3,540` RTL cells, `$memrd=3`, `$memwr_v2=3`, `248.53 MB` peak, hash `259f0bb412`).
  - Standalone `tcam_acl_lookup` `yosys 0.33 synth_ecp5` (`main` vs `2b6ff21`): cells `37,685 → 29,140` (`−8,545` / `−22.7%`), `LUT4` `15,786 → 12,065` (`−23.6%`), `TRELLIS_FF` `15,293 → 15,371` (`+78`), `L6MUX21` `2,288 → 524` (`−77.1%`), `PFUMX` `4,318 → 1,180` (`−72.7%`), peak RAM `403.09 → 380.36 MB`.
  - Core `netcore_x1_top` `synth_ecp5` + `merge_ecp5_lsr.py` (`yosys 0.33`): raw `50,012` → merged **`43,627` cells (`−611` vs v8 `44,238`)**, `17,722 LUT4` (`−219`), `22,855 TRELLIS_FF` (`+78`), `487 CCU2C`, `623 L6MUX21` (`−110`), `1,859 PFUMX` (`−360`), `15 DP16KD`, `66 TRELLIS_DPR16X4`, `0 DSP`, `CTRL_SETS=380`, `6,385` LSR merged → `2` unique, `770.88 MB` peak (`−23.33 MB`), `61.50s` user, hash `4ffad1a8a6`, `0` problems.
  - `nextpnr-ecp5` / `ecppack` / local `p4c` & `simple_switch`: **SKIPPED (tool not installed)**; post-route STA (`55.73 / 150.69 MHz`) remains the prior v8 measurement and must be re-run after this RTL change (`sta.signoff` marked `false` in `design_state.json`). The `p4` job runs in GitHub Actions on the PR.
- **Not done yet in this phase:** induction mode and fuzz generator / scoreboard (L3), coverage/mutation (L4), RTL-versus-P4 differential (L5), post-synthesis/netlist simulation and multi-seed STA on `nextpnr-ecp5 0.11.1` (L6), long soak (L7), `formal_core_slots` harness, D1–D7, and ULX3S-85F rebuild/flash.

## 21. Deep Verification Phase 2: Formal Cover, Non-Vacuous Depths & Post-`2b6ff21` ECP5 STA (2027-01-02)

PR #6 (`audit/formal-phase1-tcam-fix`) passed all checks (including GitHub Actions `verify` + `p4`) and merged into `main` on `2027-01-01T08:57:35Z`. Installed `nextpnr-ecp5 0.6-3build5` and `fpga-trellis` (`ecppack 1.4-2build4`) from Ubuntu 24.04 apt so synthesis/P&R matches the exact v8 toolchain (`yosys 0.33`, `nextpnr-ecp5 0.6`, `ecppack 1.4`).

### 21a. Formal Cover Mode, Non-Vacuous Depth Fixes & Symbolic TCAM Proof

- **`scripts/run_formal.py` & `Makefile` (`formal-cover`):** added `--mode bmc|cover|all`, `--solver auto|z3|bitwuzla`, `--timeout`, `--target`, and `--json` summary output (`build/formal/formal_summary.json`). Fixed timeout cleanup to launch `yosys-smtbmc` with `start_new_session=True` and terminate via `os.killpg` so timed-out runs leave zero orphan `z3` processes.
- **Hidden 1-cycle reset/check lag discovered via `--mode cover`:** inspecting Yosys `0.33` SMT2 showed that placing `assume(!rst_n) / assume(rst_n)`, `assert(...)`, and `cover(...)` inside `always @(posedge clk)` creates registered `$formal$..._CHECK` / `_EN` flip-flops, delaying checks by 1 step and allowing `rst_n` to drop on the final step under `async2sync`. Previously `formal_parser_512b` (`d=4`) and `formal_tcam_acl` (`d=5`) were vacuous for `phv_valid=1` and `valid_o=1`, respectively.
  - **`formal/formal_parser_512b.v`:** moved `rst_n` assumes, assertions, and 3 new `cover(...)` properties (accepted, dropped, VLAN) into `always @*` gated by `f_past_valid`, and balanced the 10-word reference `r_sum20` tree (`r_s03/r_s47/r_s89`, identical arithmetic) so `z3 4.8.12` solves non-vacuous step-3 CSA checksum equivalence in `15.45s` (down from `>90s` timeout).
  - **`formal/formal_lpm_mask.v`:** bumped BMC depth `6 → 7` (`16.44s`) to cover write-before-lookup across all `16` entries.
  - **`formal/formal_tcam_acl.v`:** replaced the duplicate 128-entry reference array (which timed out at `depth=6` on `z3 4.8.12`) with 3 unconstrained symbolic addresses (`c_a`, `c_b`, `c_c` ranging over all `0..127`), moved `rst_n` assumes/asserts/covers into `always @*` gated by `f_past_valid`, and bumped BMC depth `5 → 6` (`14.51s`, `COVER` `4/4` in `17.17s`). **Negative check** against pre-fix `main:rtl/tcam_acl_lookup.v` failed on `op_o`/`offload_o` in `8s` (confirming the torn-read bug).
- **Full `python3 -u scripts/run_formal.py --mode all --timeout 90` (`yosys 0.33`, `z3 4.8.12`):** **`12/12 PASS`** (`9/9` non-vacuous BMC + `3/3` COVER suites = `15/15` covers reached; `95.80s` total solve time):
  - `formal_parser_512b`: BMC `d=4` (`15.45s`), COVER `d=4` `3/3` (`0.42s`)
  - `formal_lpm_mask`: BMC `d=7` (`16.44s`)
  - `formal_pkt_buffer`: BMC `d=8` (`5.11s`), COVER `d=12` `8/8` (`2.12s`)
  - `formal_stage1_acl`: BMC `d=10` (`0.80s`)
  - `formal_stage2_lpm`: BMC `d=8` (`1.16s`)
  - `formal_tcam_acl`: BMC `d=6` (`14.51s`), COVER `d=6` `4/4` (`17.17s`)
  - `formal_deparser`: BMC `d=6` (`16.48s`)
  - `formal_cdc_fifo`: BMC `d=12` multiclock (`6.01s`)
  - `formal_rst_sync`: BMC `d=12` (`0.14s`)

### 21b. Post-`2b6ff21` ECP5-85F Wrapper Synthesis, P&R & STA (`yosys 0.33` / `nextpnr-ecp5 0.6`)

- **Synthesis (`ecp5_timing_wrap`, `yosys 0.33` + `merge_ecp5_lsr.py`):** raw `51,846` cells → merged **`44,647` cells (`−620` vs v8 `45,267`)**, `17,774 LUT4` (`−217`), `23,667 TRELLIS_FF` (`+78`), `487 CCU2C`, `639 L6MUX21` (`−98`), `1,999 PFUMX` (`−383`), `66 TRELLIS_DPR16X4`, `15 DP16KD`, `0 DSP`, `700.98 MB` peak (`−61.17 MB`), `63.18s` user, hash `28c98df3c1`.
- **Placement screening (`alpha=0.25`, `--no-route`):** `s3` (`wirelen=152,608`, post-place `32.69 MHz`), `s4` (`144,199`, `31.64 MHz`), `s1` (`143,175`, `35.81 MHz`), `s2` (`129,568`, `34.62 MHz`), `s5` (`127,050`, `36.43 MHz`).
- **Routing negative runs (`router2`):** `s3_a025` diverged (`iter=59: overused=13,223`), `s1_a025` congested (`iter=20: overused=7,826`), `s5_a025` hit `timeout 360` while descending (`iter=25: overused=2,221`).
- **Winning route (`s2_a025`, `seed=2, alpha=0.25, router2, --freq 50`, no contention):** converged in **`90` iters (`365.61s`), `545,244` wires, `overused=0`, `archfail=0`, checksum `0xb12aad72`, `1 warning, 0 errors`**.
  - **`clk = 41.54 MHz` (`FAIL` at `50.00 MHz`, `−4.072 ns` slack — tracked as open `FR-V9-001`)** — `cp0 = 24.072 ns` (`3.1 ns` logic, `21.0 ns` routing): `u_tcam.gen_l1_bank[2].s0_key_r_TRELLIS_FF_Q_37.Q` → `10.6 ns` net `(26,63)→(31,40)` → `off_mem[106]` → `l1_off_c[20]` → `u_tcam.l1_grp_off_TRELLIS_FF_Q_11.M`.
  - **`cfg_clk = 120.02 MHz` (`PASS` at `50.00 MHz`)** — `cp1 = 8.332 ns` (`1.9 ns` logic, `6.5 ns` routing): `u_cdc.wr_gray_TRELLIS_FF_Q.Q` → `u_cdc.mem.0.29$DPRAM_COMB0.WRE`.
  - Cross-domain delays: `<async> → cfg_clk: 10.02 ns`, `<async> → clk: 14.38 ns`, `cfg_clk → <async>: 2.92 ns`, `cfg_clk → clk: 1.48 ns`, `clk → <async>: 6.50 ns`, `clk → cfg_clk: 1.48 ns`.
  - Bitstream (`ecppack 1.4 --compress`): `build/netcore_x1_p2_s2_a025_ecp5_85f.bit` (**`767,060 B` / `750 KB`**, SHA-256 `0750fd1dd5f9cfcb17925259d9b856d4e51448853884ebfd6e8ee7b57d9c598d`).
- **Root cause & next step (`FR-V9-001`):** `2b6ff21` chained the 56-bit TCAM compare serially with the 8:1 `op_mem`/`off_mem` mux inside `gen_l1_grp`, lowering `clk` from v8's `55.73 MHz` to `41.54 MHz` under the same `yosys 0.33 / nextpnr 0.6` toolchain. Pipeline `op_mem`/`off_mem` capture into `l2` (or register the per-group match/shadow index before the `op`/`off` select) to recover `>= 50 MHz` while keeping atomic snapshot correctness.

### 21c. Final Pre-Completion Checks (2027-01-02)

- `check_no_comments.py .`: **PASS** (`43` files, `0` violations).
- `make lint` (`iverilog 12.0` + `verilator 5.020`): **PASS** (`0` warnings, `0` `lint_off`).
- `make sim` (`iverilog 12.0` + `vvp`): **PASS** (`111/111`, `T1 = 17`, `beats=748 drops=9 aborts=3 tx_pkts=50`; `BENCH1 0.7201`, `BENCH2 0.2484` / `12.421 Mpps`, `BENCH3 142` in/out `0` drops).
- `p4` / BMv2: **SKIPPED locally (tool not installed)**; runs in GitHub Actions CI (`p4lang/p4c:latest`).
- **Not run in Phase 2:** ULX3S-85F rebuild on OSS CAD Suite (`nextpnr-ecp5 0.11.1`) and SKY130A LibreLane (`FR-V5-002`).



