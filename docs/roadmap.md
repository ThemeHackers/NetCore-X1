# NetCore-X1 — Development Roadmap & Ideas (2027-01-01)

This document lists the next development ideas for NetCore-X1. Each item gives **technical feasibility**, **challenges and risks**, and a **verification plan**, as required by [AGENTS.md](../AGENTS.md). Nothing here is implemented or claimed until the verification plan passes on a real host and the result is added to [reports/verification_report.md](../reports/verification_report.md).

## 0. Current Baseline (v8, measured 2026-12-29 to 2026-12-31)

| Item | Measured value | Source |
| :--- | :--- | :--- |
| RTL simulations | `111/111` PASS (`T1 = 17` cycles, incl. `T13` TCAM atomic snapshot) | `reports/verification_report.md` Sections 15, 20–21 |
| Formal BMC + COVER | `12/12` PASS (`9/9` non-vacuous BMC + `3/3` COVER, `15/15` covers reached, `z3 4.8.12`) | Section 21a |
| P4_16 BMv2 | `16/16` PASS (Docker `p4lang/p4c:latest`) | Section 11 |
| ECP5-85F timing wrapper | Pre-`2b6ff21` v8: `clk = 55.73 MHz`, `cfg_clk = 150.69 MHz`; post-`2b6ff21` (`s2_a025`): **`clk = 41.54 MHz` (FAIL@50, `FR-V9-001`)**, `cfg_clk = 120.02 MHz`, `750 KB` `.bit` | Sections 10, 21b |
| ULX3S-85F board `.bit` | `clk_50 = 50.15 MHz`, `clk_100 = 126.10 MHz`, `716,516 B` *(pre-`2b6ff21`)* | Section 14 |
| ULX3S-85F soak `.bit` | `clk_50 = 56.58 MHz`, `clk_100 = 118.18 MHz`, `657,018 B` *(pre-`2b6ff21`)* | Section 16 |
| Throughput | 8-beat packets `0.7201` beat/cycle; 1-beat 64B packets `0.2484` pkt/cycle (`12.421 Mpps` at `50 MHz`) | Section 15 |
| SKY130A block `.gds` | Parser `0/0` antenna; LPM `2/2` antenna (`FR-V5-002` open) | Section 5 |

On 2027-01-01 the documentation host had **no** HDL tools (`iverilog`, `verilator`, `yosys`, `z3`, `nextpnr-ecp5`, `ecppack`, `p4c`, `simple_switch`, `scapy` all `MISSING`). Therefore no new hardware result is claimed in this roadmap; every number above was measured earlier on the hosts recorded in the report.

## 1. Priority Overview

| # | Idea | Priority | Feasibility | Main Risk |
| ---: | :--- | :--- | :--- | :--- |
| 1 | Flash and validate the two ULX3S-85F `.bit` files on real hardware | Now | High | Board/USB issues; no automatic capture |
| 2 | CI regression gate for lint, formal, simulation, vectors, and P4 | Done | High | P&R too slow for a hosted CI runner |
| 3 | Close SKY130A `FR-V5-002` (antenna + DRVs) and build full-chip GDS with SRAM macros | Next | Medium | Macro wrapper work; host RAM and license-free tool runtime |
| 4 | Push ECP5-85F `clk` past `55.73 MHz` by splitting the `u_tcam` stage | Tried (not adopted) | Medium | Split passed `55.73 MHz` on all 3 seeds but same-toolchain baseline also faster; reverted |
| 5 | QinQ (double 802.1Q) forwarding with P4 parity | Next | Medium | Wider PHV/DESC and parser/deparser timing |
| 6 | L2 FCS-32 check on store-and-forward commit | Later | Medium | Full-frame CRC timing and error semantics |
| 7 | LPM table `16 → 32` entries | Later | Medium | Extra registers and comparator area |
| 8 | Profile and raise 1-beat packet throughput | Later | Unknown | Needs profiling first; single BRAM port may be the limit |

## 2. Detailed Ideas

### Idea 1 — Hardware Bring-Up of v8 and Soak Bitstreams (Now)

- **What:** Flash `build/netcore_x1_v8_ulx3s_85f.bit` and `build/netcore_x1_v8_ulx3s_85f_soak.bit` to a real ULX3S-85F with `fujprog` or `openFPGALoader`. Record LED states, reset behavior, and the 115200 8N1 UART line (`SOAK rx=... tx=... drop=... abort=... crc=...`). Fill the record in [board_test_checklist.md](board_test_checklist.md).
- **Feasibility:** High. Both bitstreams are already built and timing-closed (Sections 14 and 16). The soak wrapper has a commit-time functional simulation sanity result (`rx=2961 tx=2888 drop=58 abort=12 crc=46`), so the logic is expected to run, but no board has been flashed yet.
- **Challenges & risks:** The boards and flash tool are outside the cloud VM. A charge-only USB cable, a 12F/25F board, or an old SPI flash image can confuse the result. `clk_50 = 50.15 MHz` on the self-test `.bit` has only `+0.15 MHz` margin; the soak `.bit` has `+6.58 MHz`.
- **Verification plan:** Follow the checklist sections 1–7 (self-test) and 8 (soak). PASS requires: flash tool success, `led[1]` steady ON (PLL lock), `led[0]` blinking, UART status lines once per second, and `drop = crc + abort` within in-flight tolerance. Save outputs and photos under `reports/`.

### Idea 2 — CI Regression Gate (Done 2027-01-01)

- **What:** A hosted CI workflow (`.github/workflows/ci.yml`) runs on `push`, `pull_request`, and `workflow_dispatch`. The `verify` job runs `make env` (with `V6B_TOOLS=""`), `scripts/check_no_comments.py .`, `make lint` (`iverilog -g2005 -Wall` and `verilator --lint-only`), `make formal` (`7` Z3 proofs), `make sim` (`109` checks), `scripts/gen_test_vectors.py`, and uploads `build/test_vectors.json`. The `p4` job pulls `p4lang/p4c:latest` and runs `scripts/run_bmv2_check.py`, then uploads `build/bmv2/bmv2_summary.json`. Full `nextpnr-ecp5` P&R stays out of hosted CI because one run takes about `278 s` and routing seeds are fragile.
- **Feasibility:** High. All tools are open source. Ubuntu apt provides `iverilog`, `verilator`, `yosys`, `z3`, `python3-scapy`; the P4 container is public. Full P&R can run on a self-hosted runner or a release job.
- **Challenges & risks:** Tool versions on the runner must match the expected behavior (for example `yosys 0.33` `LSR_LUT4` merging); Verilator `5.055` adds a `SYNCASYNCNET` warning on `rtl/rst_sync.v` that Ubuntu 24.04 apt `5.020` does not emit. A cached P4 image is about `4.24 GB` on disk.
- **Local dry-run evidence (2027-01-01, report Section 18):** `gen_test_vectors.py` bug fixed (`Dot1Q(vlan=vlan_tci)` in Scapy cross-check); `check_no_comments.py .` `41/0`; `make lint` exit `0` (`iverilog 14.0` + `verilator 5.020`); `make formal` `7/7`; `make sim` `109/109`; vectors `9/9` `errors=0`. The `p4` job could not run locally because `p4c`, `simple_switch`, and `docker` are absent on this host (`udocker` pull worked but `run` timed out and `create` hit a cloud resource limit).
- **Hosted verification:** PR #5 (`92525fc`) push run `53075926749`, pull-request run `53075934789`, `main` merge push run `53076181391` (`23b7ba0`), and `2b6ff21` push run `53113445217` all completed with the `verify` and `p4` jobs green. Not yet done: an intentional break test to confirm a failing job blocks the PR.

### Idea 3 — SKY130A Closure (`FR-V5-002`) and Full-Chip GDS (Next)

- **What:** (a) Re-run `lpm_ipv4_lookup` in LibreLane `v2.4.2` to remove the `2/2` residual antenna nets and reduce post-GRT slew/fanout/cap DRVs (`90 / 467 / 8`) on both blocks. (b) Integrate `16 × sky130_sram_1kbyte_1rw1r_32x256_8` macros (`16 × 8,192 = 131,072 bits`) for `beat_mem` in `pkt_buffer_ctrl.v` behind an ASIC-only generate branch, then run full-chip `netcore_x1_top` LibreLane.
- **Feasibility:** (a) Medium: the antenna repair settings already closed the parser to `0/0`; the remaining LPM nets may need a smaller table split (for example two 8-entry banks to cut fanout) or a different `GRT_ANTENNA_MARGIN`. (b) Medium: the macro count matches the `256 × 512b` buffer exactly, but the code needs a synchronous SRAM macro wrapper with the same 1-cycle read latency as the inferred ECP5 BRAM.
- **Challenges & risks:** Flat std-cell mapping of `131,072` bits exceeded the `15 GB` RAM host earlier; the full-chip run needs a host with `>= 32 GB` RAM and a long LibreLane runtime. A macro wrapper changes the buffer read path, so RTL simulation and formal proofs must be re-run on the FPGA branch and a macro-aware testbench is needed for the ASIC branch. `max_slew`/`max_fanout`/`max_cap` DRVs are still non-zero.
- **Verification plan:** LibreLane metrics must show `antenna__violating__nets = 0`, Route/Magic/KLayout DRC = `0`, Netgen LVS = `0`, OpenSTA setup/hold WNS `>= 0` at `50 MHz`, and `0` DRVs. RTL side: `make sim`, `make formal`, `make verify-hdl` unchanged on the default branch.

### Idea 4 — ECP5-85F Headroom Above `55.73 MHz` (Tried 2027-01-01; not adopted)

- **What:** Register-split the `u_tcam` stage `l2 → l3` by adding `l3_hit/l3_phys/l3_valid` registers, raising `TCAM_LATENCY` from `5` to `6` and `T1` from `17` to `18` cycles.
- **Result (2027-01-01, report Section 19):** Sim `109/109`, formal `7/7`, lint exit `0`; synthesis `42,591` cells vs baseline `43,872` with the same toolchain. With `nextpnr-ecp5 0.11.1` (`alpha=0.25`), split seeds `1/2/3` gave `clk = 59.56 / 60.00 / 67.28 MHz` (all PASS), while same-toolchain v8 baseline gave `65.35 / 55.36 / 59.49 MHz`; `cfg_clk` regressed to `80.39–125.14 MHz` and seed 1 was slower. The RTL change was reverted; v8 stays the checked-in design.
- **Lesson:** The old `55.73 MHz` baseline was measured with `yosys 0.33` + `nextpnr 0.6`. With `yosys 0.72+162` + `nextpnr-ecp5 0.11.1`, the baseline already reaches `65.35 MHz` on seed 1 and `u_tcam` is no longer the critical path, so future Fmax work must first fix the toolchain and target the new `u_buf`/`m_tready → desc_mem` paths.

### Idea 5 — QinQ (Double 802.1Q) Forwarding with P4 Parity (Next)

- **What:** Parse and forward frames with an outer `0x88A8` (or `0x8100`) S-tag plus an inner `0x8100` C-tag: `+8 B` header parse, TCI preservation for both tags, and `+8 B` TTL/checksum patch in the deparser. Update `p4/netcore_x1.p4` (`parse_vlan` emits two `vlan_t` headers) and add BMv2 cases.
- **Feasibility:** Medium. Beat 0 already slices `320 b`; two extra tags need 32 more TCI bits plus 2 flag bits. Estimate: `PHV_W 195 → 229`, `DESC_W 136 → 170`, `PHV_PIPE_W 187 → 221` (`+34 × 7 = +238` delay FFs in stage1/stage2). ECP5-85F has headroom (`21.5%` LUT4, `27.2%` FF), but the parser and deparser are timing-sensitive.
- **Challenges & risks:** Wider muxes in the parser can re-introduce a `u_parser` critical path (v3 regression history). The P4/RTL parity test count grows. Reverse tag order and malformed tags (`0x88A8` with no inner tag) need explicit drop rules. `rules_bmv2.txt` and the CMD/CSR layouts are unaffected.
- **Verification plan:** Add parser tests for `0x88A8 + 0x8100` and `0x8100 + 0x8100`, drop tests for single `0x88A8` and triple tags, `tb_top` forwarding + TTL/checksum checks at `+8 B`, `formal_parser_512b`, BMv2 byte-exact diffs, then `make synth-ecp5` + `nextpnr-ecp5` STA and a latency update (`T1` unchanged if parsing stays 2-stage).

### Idea 6 — L2 FCS-32 Check at Commit (Later)

- **What:** Compute IEEE 802.3 CRC-32 over every incoming beat and drop frames with a bad FCS before forwarding. Store-and-forward already holds the whole frame in BRAM, so the check can be applied when `s_tlast` commits the frame.
- **Feasibility:** Medium. A `512-bit/cycle` CRC-32 update is a fixed XOR matrix (about 6–8 XOR levels for a parallel 64-byte step), which is small next to the current `55.73 MHz` budget. The wrapper and the soak test already count `crc_err` as *injected IPv4 header checksum* errors; the new block is a true Ethernet FCS checker and needs a separate CSR/drop counter or status bit.
- **Challenges & risks:** Adds a new drop source to the drop-lock invariant and the commit/abort path; the last 4 bytes of a frame may be in the final beat, so the CRC result is ready only at `s_tlast`. Single-beat 64B frames carry the FCS inside beat 0. Back-to-back frames and aborted oversize frames (`> 16,384 B`) must not corrupt the running CRC. The current soak wrapper does not generate an L2 FCS, so its frames would drop unless the wrapper adds FCS or the check is gated by a config bit.
- **Verification plan:** Known CRC-32 test vectors (for example `"123456789"` → `0xCBF43926`) in a unit testbench, Scapy-generated frames with good and bad FCS, `tb_top` drop-lock checks, `formal_pkt_buffer` re-run, and `make synth-ecp5` + `nextpnr-ecp5` to confirm the parser/commit path is still not `cp0`.

### Idea 7 — LPM Table `16 → 32` Entries (Later)

- **What:** Double the LPM table from `16` to `32` prefixes. Store: `16 → 32` entries × `47 b` ≈ `+752` bits plus pipeline registers; the compare tree gains one more level.
- **Feasibility:** Medium. `u_lpm` is currently not on the critical path, Yosys RAM is `794.21 MB` on a typical builder host, and LUT/FF utilization has room. The 3-stage pipeline (`LPM_LATENCY = 3`) needs rebalancing (for example one extra compare stage or balanced tree) to keep `lpm_ipv4_lookup` off `cp0`.
- **Challenges & risks:** The CMD LPM write word has a `4`-bit index field (`index[76:73]`), so `32` entries need a new command field layout (`CMD_W` widening or re-packing), which changes the CDC FIFO width (`126 b`) and the encoder in `web/app.js`. Formal `formal_lpm_mask` and the stage2 delay taps must be updated if latency changes.
- **Verification plan:** Update `tb_stage2_lpm_csum` for `32` entries and latency, `formal_lpm_mask`, CMD decode tests in `tb_cdc_async_fifo`/`tb_netcore_x1_top`, P4 `ipv4_lpm` size, Scapy vectors, then synthesis and `nextpnr-ecp5` STA.

### Idea 8 — 1-Beat (64B) Throughput Profiling (Later)

- **What:** The benchmark in Section 15 shows `0.2484` packet/cycle for 1-beat 64B packets (`12.421 Mpps`, `8.347 Gbps` line-equivalent at `50 MHz`) versus `0.7201` beat/cycle for 8-beat packets. Find and remove the per-packet stall before promising any line-rate number.
- **Feasibility:** Unknown until profiled. The design uses one `1W1R` `256 × 512b` BRAM: for a 1-beat packet the same beat must be written and then read, and the deparser/descriptor path may add per-packet cycles. A wider or dual-port buffer, a second buffer bank, or a store-and-forward bypass could help, but each option costs BRAM (`15 / 208` blocks used) or timing margin.
- **Challenges & risks:** Do not change line-rate claims before a measured improvement. ECP5-85F already closes at only `55.73 MHz`, and a faster internal pipeline does not fix `250 MHz` requirement (needs UltraScale+/Versal/Agilex-class silicon). `100GbE 64B` line rate is `148.81 Mpps` (`100e9 / ((64 + 20) * 8)`), so `50 MHz` × `1` beat/cycle is `50 Mpps` peak even with zero stalls; the board clock, not only the FSM, limits throughput.
- **Verification plan:** Add a cycle-accurate profiler/counter for stall causes (BRAM write/read conflict, descriptor full, deparser state) in a testbench, run `BENCH1–BENCH3` before and after, confirm all `109` checks still pass, and re-run synthesis/STA to prove no timing regression.

## 3. Explicit Non-Goals (Not Planned or Claimed)

- `250 MHz` timing closure on ECP5-85F; `112G PAM4` SerDes; `PCIe Gen5/Gen6` PHY; `112G`-class MAC/RS-FEC hard IP.
- Inline AES-GCM-256 / ChaCha20 cipher engines (only policy tag bits exist).
- Count-Min Sketch / INT8 anomaly engines (only policy tag bits exist).
- VOQ / WFQ / ECN / PFC traffic managers; 48 MB SRAM buffers.
- IPv6, VXLAN, NAT/session tables, RISC-V CPU, DMA/RDMA engines.
- Full-chip SKY130A `.gds` without SRAM macros, and DFT scan/BIST (`dft.signoff = false`).
- Any wattage/TDP or pin-to-pin nanosecond claim without a PDK, licensed IP, and STA sign-off.

## 4. Suggested Order of Work

1. Flash both ULX3S-85F bitstreams and fill the board test record (Idea 1).
2. CI regression gate (Idea 2) is active and green on PR #5 and PR #6; optionally run an intentional break test once.
3. Fix open `FR-V9-001` in `tcam_acl_lookup.v` (move `op_mem`/`off_mem` select off the `l1` compare critical path while keeping atomic snapshot semantics) and re-run `nextpnr-ecp5` STA to recover `>= 50 MHz`.
4. Continue Deep Verification Phase 2–3 (`formal` BMC+COVER is now `12/12 PASS`, `15/15` covers; next: induction, fuzz/scoreboard, RTL-vs-P4 differential).
5. Close `FR-V5-002` on the two SKY130A blocks (Idea 3a), then attempt full-chip GDS with SRAM macros (Idea 3b).
6. Add QinQ forwarding with P4 parity (Idea 5), profile 1-beat throughput (Idea 8), then decide between FCS-32 (Idea 6) and LPM-32 (Idea 7). Idea 4 (`u_tcam` `l2→l3` split) was tried and reverted.
