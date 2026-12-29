# NetCore-X1 — Verification Report (v4)

All latest results below were produced by commands actually executed on the current Linux host on **2026-12-29** (`/home/antigravity/ThemeHackers/NetCore-X1`). Prior baselines come from **Hardened v3 (`5ca43e8`)**, **Hardened v2 (`7991be4`)**, **BRAM v1 (`2026-12-27`)**, and `3c41ec4`. Machine-readable closed-loop state is tracked in [design_state.json](../design_state.json) (`format_version: "1.5"`, adapted from MIT `hdl-tools/digital-chip-design-agents`).

## 1. Current Environment Check (2026-12-29, Linux VM)

| Tool | Status | Version / Path |
|---|---|---|
| `iverilog` / `vvp` | **FOUND** | Icarus Verilog `12.0` (stable), `/usr/bin/vvp` |
| `verilator` | **FOUND** | Verilator `5.020` (`2024-01-01 rev Debian 5.020-1`) |
| `yosys` / `yosys-smtbmc` | **FOUND** | Yosys `0.33` (`git sha1 2584903a060`), `/usr/bin/yosys-smtbmc` |
| `z3` | **FOUND** | Z3 `4.8.12` (64-bit) |
| `nextpnr-ecp5` / `ecppack` | **FOUND** | `nextpnr-ecp5 0.6-3build5`, `/usr/bin/ecppack` (`Project Trellis 1.4-2build4`) |
| `docker` / LibreLane | **FOUND** | Docker `29.10.0`, `ghcr.io/librelane/librelane:2.4.2` (`OpenROAD edf00dff`, `Yosys 0.46`, `Magic`, `KLayout`, `Netgen`, `OpenSTA`, `ciel 2.0.3`) |
| `sky130A` PDK | **FOUND** | `0fe599b2afb6708d281543108caf8310912f54af` (`sky130_fd_sc_hd`, `sky130_fd_pr`, `sky130_fd_io`, `sky130_fd_sc_hvl`, `sky130_ml_xx_hd`, `sky130_sram_macros`) |
| `python3` / `scapy` | **FOUND** | Python `3.12.16`, Scapy `2.8.0` |
| `make` | **FOUND** | GNU Make |
| `p4c` / `simple_switch` / `simple_switch_CLI` | **MISSING** | BMv2 P4 check **SKIPPED (tool not installed)** on 2026-12-29 host |

## 2. Current Verification Results (2026-12-29, Hardened v4)

| Check | Result | Measured Details |
|---|---|---|
| `scripts/check_no_comments.py .` | **PASS** | `37` code files scanned, `0` violations |
| `iverilog -g2005 -Wall` | **PASS** | `0` warnings, `0` errors across `12` RTL `.v` files (`rtl/filelist.f`) and `6` testbenches |
| `verilator --lint-only -Wall --top-module netcore_x1_top` | **PASS** | `0` warnings, `0` errors, **`0` `lint_off` pragmas** |
| `yosys` RTL check (`build/yosys_top.log`) | **PASS** | `3,110` RTL cells (`−38` vs v3), `0` processes, `243.23 MB` peak, hash `89a1fe4052` |
| `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`) | **PASS (6/6)** | **`formal_parser_512b d=4`** (new: unconstrained `s_keep_cnt`, `3:2` CSA + single-fold ≡ `r_fold2`), `formal_pkt_buffer d=20`, `formal_stage1_acl d=8`, `formal_stage2_lpm d=8`, `formal_cdc_fifo d=20`, `formal_rst_sync d=12` |
| `tb_parser_512b` | **ALL PASS** | `29` checks (2-cycle latency, B2B `P6/P7`, `s_keep_cnt` port, VLAN/QinQ/checksum) |
| `tb_cdc_async_fifo` | **ALL PASS** | `7` checks (FWFT depth `17`) |
| `tb_tcam_banked` (`4×16`, 2 shadows) | **ALL PASS** | `11` checks |
| `tb_stage1_acl` | **ALL PASS** | `7` checks |
| `tb_stage2_lpm_csum` | **ALL PASS** | `11` checks (`LPM_LATENCY=3`, `DESC_VLAN`) |
| `tb_netcore_x1_top` | **ALL PASS** | `41` checks (`T1` latency **`16` cycles**, `VLAN1/2`, `JUMBO_9K`, `JUMBO1/2`, `CSR1–4`; `beats=748, drops=9, aborts=3, tx_pkts=50`) |
| `scripts/gen_test_vectors.py` (`Scapy 2.8.0`) | **PASS** | `7/7` exact byte match, `errors=0` |
| `scripts/run_bmv2_check.py` (`p4c` / BMv2) | **SKIPPED** | `p4c` / `simple_switch` / `p4lang/p4c:latest` absent (`p4/netcore_x1.p4` remains untagged baseline from 2026-12-27 `11/11` PASS) |
| `yosys synth_ecp5` (`netcore_x1_top`) | **PASS** | Raw `49,997` cells (`23,580 LUT4`, `24,369 FF`, `668 CCU2C`, `186 L6MUX21`, `1,147 PFUMX`, `15 DP16KD`, `32 DPR16X4`, `0 DSP`, **`814.50 MB` peak `−25.0%` vs v3**, `154.08s` user, hash `93198d3d07`) |
| `scripts/merge_ecp5_lsr.py` (core) | **PASS** | Merged `5,859` dup `LSR_LUT4`; **`44,138` cells (`17,721 LUT4`)**, control sets **`264`** |
| `nextpnr-ecp5` P&R (`router2`, `seed=3`, `alpha=0.25`) | **PASS (clk < 50 MHz)** | `LFE5U-85F-6CABGA381`, `92` iters (`365.82s`), `568,183` wires, `0` overuse; **`clk = 42.94 MHz` (`+42.0%` vs v3)**, **`cfg_clk = 108.03 MHz`** |
| `ecppack` (`.bit` bitstream) | **PASS** | `build/netcore_x1_v4_ecp5_85f.bit` (`765 KB` compressed, checksum `0x5eb563f1`; `v3` `764 KB` also verified). *Generic 25-pin `DCCA` timing wrapper; no devboard `.lpf`.* |
| LibreLane v2.4.2 SKY130A (`.gds`) | **PASS (2 blocks)** | **`netcore_parser_512b.gds`** (`9.8 MB`) & **`lpm_ipv4_lookup.gds`** (`19 MB`): `0` Route/Magic/KLayout DRC, `0` LVS, `0` setup/hold violations `@50 MHz` *(antenna repair open)* |

Total RTL simulation assertions: **`106` `check()` calls (`0` failures)** + **`6/6` Z3 BMC proofs**.

## 3. ECP5-85F 5-Stage Synthesis & STA Evolution (`yosys 0.33` + `merge_ecp5_lsr.py`)

| Metric | Baseline (Async FF) | BRAM v1 | Hardened v2 + LSR | Hardened v3 + DPRAM | **Hardened v4 (2-stg CSA)** | Δ vs Baseline |
|---|---:|---:|---:|---:|---:|---:|
| Runtime (Yosys CPU user) | `547.18s` | `153.28s` | `177.03s` | `163.12s` | **`154.08s`** | `3.55×` faster |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | `1,031.49 MB` | `1,086.20 MB` | **`814.50 MB`** | **`−79.9%`** |
| Total cells | `113,628` | `58,660` | `47,814` | `44,803` | **`44,138`** | **`−61.2%`** |
| `LUT4` (`/ 83,640`) | `52,274` (`62.5%`) | `29,973` (`35.8%`) | `20,038` (`24.0%`) | `18,211` (`21.8%`) | **`17,721` (`21.2%`)** | **`−66.1%`** |
| `TRELLIS_FF` (`/ 83,640`) | `56,383` (`67.4%`) | `24,648` (`29.5%`) | `25,392` (`30.4%`) | `24,131` (`28.9%`) | **`24,369` (`29.1%`)** | **`−56.8%`** |
| `TRELLIS_DPR16X4` | `0` | `0` | `0` | `32` | **`32`** | FWFT CDC RAM |
| `CCU2C` | `1,838` | `1,841` | `640` | `649` | **`668`** | **`−63.7%`** |
| `PFUMX` / `L6MUX21` | `2,465` / `667` | `1,755` / `427` | `1,421` / `308` | `1,431` / `334` | **`1,147` / `186`** | **`−53.5%` / `−72.1%`** |
| `MULT18X18D` (DSP) | `1` | `1` | `0` | `0` | **`0`** | **`−100%`** |
| `DP16KD` (`/ 208`) | `0` (`0%`) | `15` (`4 KB`) | `15` (`4 KB`) | `15` (`16 KB`) | **`15` (`16 KB`)** | `9,216 B` jumbo |
| Control sets | — | — | `5,241 → 276` | `263` | **`264`** | `5,859` LSR merged |
| Post-route `cfg_clk` | — | — | `59.69 MHz` | `151.22 MHz` | **`108.03 MHz`** | `PASS` @ `50 MHz` |
| Post-route `clk` | — | Incomplete | `31.40 MHz` | `30.23 MHz` | **`42.94 MHz`** | **`+42.0%` vs v3** |
| ECP5 Bitstream (`.bit`) | — | — | — | `764 KB` | **`765 KB`** | `ecppack --compress` |
| Logfile hash | `3c70224340` | `e77d1cdabd` | `f9bef15d27` | `7e7d92ccef` | **`93198d3d07`** | `0` check problems |

## 4. `nextpnr-ecp5` v4 Congestion Tuning & Post-Route STA

- **Wrapper Netlist (`build/ecp5_timing_wrap_v4_lsr.json`):** Raw `51,731` (`160.72s`, `844.57 MB`, hash `a5fc6c77cc`); merged `6,673` dup `LSR_LUT4 -> 4` → **`45,058` cells** (`LUT4: 17,697`, `TRELLIS_FF: 25,181`, `L6MUX21: 180`, `PFUMX: 1,285`, `CCU2C: 668`, `DP16KD: 15`, `DPR16X4: 32`, `264` control sets).
- **Placement Spread Experiment (root cause of v4 `alpha=0.1` congestion):** Removing the duplicate 64-bit `s_tkeep` popcount tree let HeAP (`alpha=0.10`) over-pack `u_tcam` into `4,372` tiles (`6.09–6.56` cells/tile vs v3 `4,619` / `5.55`). Increasing `--placer-heap-alpha` to **`0.25`** (`seed=3`) spread the layout to **`4,822` tiles** (`hot_12x12 = 1,401`), cut SA timing cost to **`1,851`** (`−36%` vs v3 `2,909`), and enabled clean routing:
  - `alpha=0.10, seed=1`: `4,372` tiles (`clk_pre=40.84 MHz`) — congested (`2,333` overused @ iter 27).
  - `alpha=0.15, seed=1`: `4,506` tiles (`clk_pre=41.53 MHz`) — oscillated (`273 → 723` @ iter 104–118).
  - `alpha=0.20, seed=1/2`: `4,609` / `5,050` tiles — hit `nextpnr-ecp5 0.6` `router2` 1-wire deadlock (`overused=1`).
  - **`alpha=0.25, seed=3` (final):** **`4,822` tiles**, `HeAP 85.39s` + `SA 373.73s` (`wirelen=129,483`), **`router2` `92` iters (`365.82s`), `568,183` wires (`−5,049` vs v3), `overused=0`, `archfail=0`**, checksum `0x5eb563f1`, `1 warning, 0 errors`.
- **Post-Route Timing (`build/pnr_ecp5_report_v4_s3_a25.json`):**
  - **`clk = 42.94 MHz` (`FAIL` at `50.00 MHz`, `+42.0%` vs v3 `30.23 MHz`)** — `cp0 = 23.288 ns` (**`logic = 4.786 ns` `−54.0%`**, `routing = 17.977 ns`, `81` hops vs `127`). **`u_parser` is completely eliminated.** New critical path: **`u_dut.cmd_reg[51]` → `10.064 ns` single wire → `u_dut.u_core.u_crypto.vld_mem`**.
  - **`cfg_clk = 108.03 MHz` (`PASS` at `50.00 MHz`)** — `cp1 = 9.257 ns` (`logic = 0.964 ns`, `routing = 7.768 ns`, `11` hops inside `u_cdc`).
  - Cross-domain delays: `cfg_clk → clk: 1.34 ns`, `clk → cfg_clk: 1.23 ns`.
- **ECP5 Bitstream (`ecppack --compress`):** `build/netcore_x1_v4_ecp5_85f.bit` (`765K` via `ls -lh`, `782,649` bytes on disk). Verified valid ECP5-85F packed bitstream for `fpga/ecp5_timing_wrap.v` (no board `.lpf` constraint).

## 5. LibreLane v2.4.2 SKY130A ASIC RTL→GDSII Results (`.gds`)

Macro-free core blocks synthesized and signed off via `ghcr.io/librelane/librelane:2.4.2` (`sky130A`, `sky130_fd_sc_hd`, `CLOCK_PERIOD = 20.0 ns = 50 MHz`, `RT_MAX_LAYER = met4`):

| Block | `.gds` Output | Die (`µm` / `mm²`) | Core (`µm²`) | Std Cells | Cell Area (`µm²`) | Route / Magic / KLayout DRC | Netgen LVS | Setup WNS (`SS / TT / FF`) | Hold WNS (`FF`) | Power (`TT`, def) | Antenna (`nets / pins`) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **`netcore_parser_512b`** | `9.8 MB` | `560.0 × 560.0` (`0.3136`) | `268,395` | `7,205` | `39,148.8` | **`0 / 0 / 0`** | **`0`** | **`+1.065 / +8.536 / +11.259 ns`** (`0` vio) | **`+0.102 ns`** | `4.23 mW` | `13 / 15` |
| **`lpm_ipv4_lookup`** | `19 MB` | `444.97 × 455.69` (`0.2028`) | `187,601` | `10,422` | `92,089.6` | **`0 / 0 / 0`** | **`0`** | **`+7.010 / +12.058 / +13.560 ns`** (`0` vio) | **`+0.105 ns`** | `11.01 mW` | `20 / 29` |

- Configs tracked in [`asic/sky130/netcore_parser_512b/config.json`](../asic/sky130/netcore_parser_512b/config.json) and [`asic/sky130/lpm_ipv4_lookup/config.json`](../asic/sky130/lpm_ipv4_lookup/config.json) (heavy `runs/` dirs and binary `.bit`/`.gds` are gitignored).
- **Full-chip `netcore_x1_top` `.gds` feasibility note:** Converting `16 KB` `beat_mem` (`256 × 512b = 131,072` bits) into flat `sky130_fd_sc_hd` DFFs (`~200k–300k` total instances) exceeds the `15 GB` RAM host budget. Verified `sky130_sram_1kbyte_1rw1r_32x256_8.gds` exists in `sky130A/libs.ref/sky130_sram_macros/gds/` — **16 instances** match `256 × 512b` exactly (`16 × 32b = 512b`, depth `256`) for a future macro-hardened full-chip floorplan.

## 6. Open Items & v5 Next Steps

1. **`FR-V5-001` (`cmd_reg[51] → u_crypto.vld_mem`, `10.064 ns` single wire):** Duplicate/pipeline `cmd_reg` per table in `netcore_x1_top.v` to break `50 MHz` on ECP5-85F.
2. **`FR-V5-002` (SKY130A antenna repair):** Tune `DIODE_ON_PORTS` / `GRT_ANTENNA_MARGIN` in LibreLane configs to drive antenna violations to `0` on both blocks.
3. **Full-chip SKY130A `.gds`:** Wrap `pkt_buffer_ctrl.v` `beat_mem` with `16 × sky130_sram_1kbyte_1rw1r_32x256_8` macros and run on a `>= 32 GB` RAM host.
4. **Board `.lpf` & SmartNIC target:** Add devboard `.lpf` constraints before flashing `.bit`, and synthesize on UltraScale+/Versal/Agilex for `250 MHz` closure.
5. **P4_16 VLAN parity:** Sync `p4/netcore_x1.p4` with `802.1Q` and re-run BMv2 on a host with `p4c` / `simple_switch`.
