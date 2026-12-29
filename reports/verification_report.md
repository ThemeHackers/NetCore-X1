# NetCore-X1 — Verification Report

All current results below were produced by commands actually executed on the current host on **2026-12-27** (`C:\Users\1com310568\Downloads\NetCore-X1`). Historical baseline results come from git commit `3c41ec4:reports/verification_report.md`.

## 1. What the Old Verification (`3c41ec4`) Proved vs Did Not Prove

The original report (`3c41ec4`, executed on an earlier Windows host `C:\Users\SDU-MSI\Downloads\NetCore-X1`) tested a conceptual **dual-pipe 2×512-bit @ 1.0 GHz** behavioral model with **104 `PASS:` checks, 0 failures**:

- **Proved in `3c41ec4`:**
  - `tb_parser_512b`: P1 normal TCP (fields, hdrChecksum, ptr), P2/P3 truncated `<34B`/`<38B` + recovery, P4 ARP clear, P5 ICMP clear, P6/P7 back-to-back UDP → ICMP.
  - `tb_cdc_async_fifo`: C1 empty, C2 order across clocks, C3 drain, C4 full @16, C5 post-full drain, C6a/C6b wrap-around bursts.
  - `tb_tcam_banked` (`8×512` behavioral array): T3a cross-bank priority, T3b cross-group priority, T3c miss, T12 shadow-bank atomic swap.
  - `tb_stage1_acl`: delay-match alignment, offload OR bitmask (`01|10=11`), `TTL=1` early drop, drop-lock, ACL DROP, `parse_drop`.
  - `tb_stage2_lpm_csum`: L1 `/24` > `/8`, MAC swap, `TTL-1`, RFC 1624 vs full recompute, L2 miss drop, L3 drop-lock, T8 carry edges (`FEFF→0000`, `FFFF→0100`, `0000→0100`).
  - `tb_netcore_x1_top` (dual-pipe): T1–T13, 100 B (2-beat) packet, dual-pipe isolation (`pipe0` 13 beats / 4 drops, `pipe1` 1 beat / 0 drops), CDC live shadow swap.
  - `iverilog -g2005 -Wall`: 0 warnings; `verilator_bin --lint-only -Wall` (5.055): 0 warnings **with `lint_off` pragmas** (`DECLFILENAME`, `MULTITOP`, `PINCONNECTEMPTY`, `UNUSEDSIGNAL`, `BLKSEQ`).
  - `yosys` (0.72+34): per-module `hierarchy/proc/opt/check` passed on **8 modules only** (excluding TCAM and full top).
- **NOT proved (or hidden bugs) in `3c41ec4`:**
  - `p4c` / BMv2 `simple_switch`: **SKIPPED** — actually hid multiple real P4_16 compile/semantic bugs (`NetCoreVerifyChecksum` missing, `if` in parser state, Verilog `{a,b}` tuple syntax instead of `++`, missing `in` directions on `rfc1624_update`, `mark_to_drop` overwritten by `egress_spec = 0`, `acl_filter` default drop, and BMv2 CLI `/` instead of `&&&`).
  - `yosys` on `tcam_acl_lookup` / full top: **FAILED (`std::bad_alloc`)** even at `2×64`.
  - `gen_test_vectors.py`: only checked `import scapy` (never compared frame bytes).
  - No formal verification (`yosys-smtbmc` / `z3`).
  - No FPGA technology mapping (`synth_ecp5`) or P&R (`nextpnr-ecp5`).
  - No tests for VLAN `0x8100`, `IHL=6`, non-initial IPv4 fragment, non-contiguous `tkeep`, `totalLen<20`, short non-last beat0, RFC 1812 IPv4 checksum check, rule deletion (`valid=0`), full `1,514 B` MTU (24 beats), `m_tready=0` backpressure, or buffer/slot saturation (`alloc_empty`, `beat_full`).
  - Retained unused broken legacy `rtl/netcore_parser_128b.v` (deleted in this session).

## 2. Current Environment Check (2026-12-27)

| Environment | Tool | Status |
|---|---|---|
| Windows native | `py -3` | **FOUND** — Python `3.14.10` (`python`/`python3` in PATH are Windows Store stubs) |
| Windows native | `scapy` / `PIL` | **FOUND** — Scapy `2.7.0`, Pillow `12.2.0` |
| Windows native | `docker` / `wsl` | **FOUND** — Docker `29.10.2` (`p4lang/p4c:latest`), WSL (`Ubuntu`, `docker-desktop`, `kali-linux`, `Fedora`) |
| WSL Ubuntu 24.04 | `iverilog` / `vvp` | **FOUND** — Icarus Verilog `12.0` (stable) |
| WSL Ubuntu 24.04 | `verilator` | **FOUND** — Verilator `5.020` |
| WSL Ubuntu 24.04 | `yosys` / `yosys-smtbmc` | **FOUND** — Yosys `0.33` |
| WSL Ubuntu 24.04 | `z3` | **FOUND** — Z3 `4.8.12` (64-bit) |
| WSL Ubuntu 24.04 | `nextpnr-ecp5` / `fpga-trellis` | **FOUND** — `nextpnr-ecp5 0.6`, `fpga-trellis 1.4` |
| WSL Ubuntu 24.04 | `make` | **FOUND** — GNU Make `4.3` |
| Docker `p4lang/p4c:latest` | `p4c` / `simple_switch` / `simple_switch_CLI` | **FOUND** — `p4c 1.2.5.20`, BMv2 `simple_switch`, Scapy `2.5.0` |

## 3. Current Verification Results

| Check | Result | Measured Details |
|---|---|---|
| `scripts/check_no_comments.py .` | **PASS** | `32` code files scanned, `0` violations (incl. `rtl/`, `tb/`, `p4/`, `formal/`, `scripts/`, `Makefile`) |
| `iverilog -g2005 -Wall` | **PASS** | `0` warnings, `0` errors across all RTL & 6 testbenches |
| `verilator --lint-only -Wall --top-module netcore_x1_top` | **PASS** | `0` warnings, `0` errors, **0 `lint_off` pragmas** |
| `yosys` (`hierarchy -check -top netcore_x1_top; proc; opt; check -assert; stat`) | **PASS** | Full design incl. `tcam_acl_lookup` (`3,687` RTL cells, `0` processes, `0` ROM bits, `$memrd=1`, `$memwr_v2=1`, `22.80s` CPU, `247.91 MB` peak RAM, log hash `c5ef1b94f6`) |
| `scripts/run_formal.py` (`yosys-smtbmc -s z3 --unroll`) | **PASS (4/4)** | `formal_pkt_buffer` `d=20` (`<1s`), `formal_stage1_acl` `d=8` (`<1s`), `formal_stage2_lpm` `d=6` (`<1s`), `formal_cdc_fifo` `d=20` (`11s`) |
| `tb_parser_512b` | **ALL PASS** | `24` checks (incl. VLAN, `IHL=6`, fragment, non-contiguous `tkeep`, `totalLen<20`, short beat0, bad IPv4 csum) |
| `tb_cdc_async_fifo` | **ALL PASS** | `7` checks |
| `tb_tcam_banked` (`4×16`, 2 shadows) | **ALL PASS** | `11` checks (3-stage tree `lat=2` edges post-sample, cross-bank/group/intra-group, `valid=0` delete, swap) |
| `tb_stage1_acl` | **ALL PASS** | `7` checks |
| `tb_stage2_lpm_csum` | **ALL PASS** | `10` checks (incl. `TTL=0` guard, T8 edges, `/24` delete fallback to `/8`) |
| `tb_netcore_x1_top` | **ALL PASS** | `29` checks (`beats=130`, `drops=5`, T1 latency `13` cycles, MTU `1,514 B / 24 beats`, `BP1/BP2`, `SAT1/SAT2` 16-slot `alloc_empty` + 18-pkt drain, `SAT3/SAT4` 64-beat `beat_full` + 72-beat drain, CDC delete, atomic swap, fragment, bad IPv4 csum) |
| `scripts/gen_test_vectors.py` (`py -3`, Scapy `2.7.0`) | **PASS** | `7/7` exact byte-for-byte match vs Scapy, `6/6` RFC 1624 == full RFC 791 recompute, `errors=0` |
| `scripts/run_bmv2_check.py` (Docker `p4lang/p4c:latest`) | **ALL PASS** | `p4c 1.2.5.20` compiled cleanly; `simple_switch_CLI` loaded `p4/rules_bmv2.txt`; `11/11` cases (`7` byte-exact forwards, `4` drops suppressed; `sw.log.txt` confirms `offload_flags` `0x0`/`0x2`/`0x1`/`0x3` and fragment skips crypto) |
| `yosys synth_ecp5` (`LFE5U-85F`) | **PASS** | See §4 below (`0` problems, `15 DP16KD` inferred) |
| `nextpnr-ecp5 --85k --package CABGA381 --out-of-context --freq 50` | **INCOMPLETE** | Placed (`HeAP 117.93s`, SA `iter #40 wirelen = 228,353`) and routed `67,958` nets (`278k` iter, `479.06s`) before stopped by host server restart; **Fmax not yet measured** |

Total RTL simulation assertions: **88 `check()` calls (`0` failures in the 2026-12-27 run)** *(corrected on 2026-12-29 from the prior `89` / `tb_stage2=11` off-by-one tally via static scan of `tb/*.v`; not re-simulated on the 2026-12-29 host because `iverilog`/`vvp` are not installed)*.

## 4. ECP5-85F BRAM Refactor Impact (`yosys synth_ecp5`)

| Metric | Before (`beat_mem` async-read FF) | After (`beat_mem` sync-read BRAM) | Change |
|---|---|---|---|
| Runtime / CPU | `10m55s` (`547.18s` user) | `3m00s` (`153.28s` user) | `3.6×` faster |
| Peak RAM | `4,045.76 MB` | `2,012.45 MB` | `-50.3%` |
| Total cells | `113,628` | `58,660` | `-48.4%` |
| `TRELLIS_FF` | `56,383` (`67.4%` of `83,640`) | `24,648` (`29.5%` of `83,640`) | **`-56.3%`** |
| `LUT4` | `52,274` (`62.5%` of `83,640`) | `29,973` (`35.8%` of `83,640`) | **`-42.7%`** |
| `DP16KD` (BRAM) | `0` (`0%`) | **`15`** (`7.2%` of `208`) | BRAM inferred |
| `PFUMX` / `L6MUX21` | `2,465` / `667` | `1,755` / `427` | `-28.8%` / `-36.0%` |
| `CCU2C` / `MULT18X18D` | `1,838` / `1` | `1,841` / `1` | `~0%` |
| Logfile hash | `3c70224340` | `e77d1cdabd` | `0` check problems |

## 5. Issues Discovered & Fixed Across All Runs

- **RTL / synthesis bottlenecks:**
  - `tcam_acl_lookup` crashed Yosys (`std::bad_alloc`) → rescoped to `4×16` banked, 2 shadows, packed `valid_mem` reset, balanced 3-stage tree.
  - `lpm_ipv4_lookup` `case` `plen_to_mask` generated 16 `$memrd_v2` ROM cells causing exponential `~3^i` activation-pattern blowup in Yosys `share` pass → replaced with parallel `e_mask[31-mb] = (e_plen > mb[5:0])` (`0` memories).
  - `pkt_buffer_ctrl` async-read `beat_mem` consumed `32,768` FFs and `0` BRAM → converted to synchronous-read 1W1R simple-dual-port BRAM (`15 DP16KD`) with `rd_wr_hazard` protection and `rd_prefetched` flag.
  - `PHV_W = 801b` duplicated beat 0 → true zero-copy buffer, `PHV_W = 194b`, `DESC_W = 135b`.
  - Missing `beat_full` backpressure, hardcoded `[3:0]`/`[5:0]` slices, missing `vld_mem` resets, hardcoded `cfg_*_valid = 1'b1` (cannot delete rules) → all fixed and `CMD_W = 126b` includes explicit `valid` bit `[123]`.
  - Parser lacked RFC 1812 IPv4 checksum check, fragment offset guard, `totalLen >= 20`, contiguous `tkeep`, and short non-last beat0 check → all added.
- **P4 / BMv2 bugs uncovered by `p4c 1.2.5.20` and `simple_switch_CLI`:**
  - Missing `NetCoreVerifyChecksum` control, illegal `if` inside parser state, Verilog `{a, b}` tuple syntax instead of `++`, missing `in` directions on `rfc1624_update`, `mark_to_drop` cancelled by `egress_spec = 0`, `acl_filter` `default_action = drop_packet` dropping valid unmatched traffic, and `rules_bmv2.txt` using `/` instead of `&&&` and missing `=>` on empty action params.
- **Formal / TB fixes:**
  - Added `dffunmap` after `opt -fast`, moved internal invariants into `` `ifdef FORMAL `` inside `pkt_buffer_ctrl.v` and `cdc_async_fifo.v`, enabled `yosys-smtbmc -s z3 --unroll` (dropping Z3 runtime from timeout to `<1s`–`11s`).
  - Fixed `gen_test_vectors.py` Scapy TCP default `flags='S'` mismatch (`flags=0`).
  - Fixed TB timing (`P11` bit index, `dbg_tcam_idx` pulse latch, `BP2` `m_ready` on `negedge clk`, `tb_tcam` `lat=2` edges post-sample).

## 6. Remaining Unverified Items

- **`nextpnr-ecp5` full routing & Fmax:** Router was stopped by a host server restart at `278k` iterations; no Fmax is claimed yet.
- **ASIC PDK / STA / power / hard IP:** Out of scope (no PDK, commercial SerDes/PCIe/crypto IP).
- **Analog CDC metastability MTBF:** Formal BMC verifies logical Gray-code single-bit transitions and full/empty bounds under synchronous tick only.
- **Frames > 4,096 B:** Exceed default `64×512b` store-and-forward buffer depth.
