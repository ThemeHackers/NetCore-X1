# NetCore-X1 — Architecture (Realistic 100GbE Packet-Processing Core, v8)

*Documentation sync: 2027-01-01. All numeric results are from executed tools recorded in [verification_report.md](../reports/verification_report.md); the 2027-01-01 host had no HDL tools and added no new hardware number.*

This repository implements a synthesizable, open-source-verifiable **Verilog-2001/2005** RTL packet-processing pipeline and matching **P4_16 (`v1model`)** reference with **802.1Q VLAN parity** targeting a **single-pipe 100GbE-class FPGA SmartNIC core** (512-bit AXI-Stream @ 250 MHz nominal internal target).

## 1. Realistic Engineering Target & Standard Math

| Parameter | Value | Basis |
|---|---|---|
| Core datapath | Single-pipe, 512-bit AXI-Stream + `s_tuser` | Standard 100G FPGA SmartNIC width (matching Corundum practice) |
| Nominal FPGA core clock | 250 MHz (target; **not STA-closed here**) | `512 * 250e6 = 128 Gbps` raw internal bandwidth |
| 100GbE 64B worst-case line rate | 148.81 Mpps | `100e9 / ((64 + 20) * 8)` (64B frame + 7B preamble + 1B SFD + 12B IFG) |
| Core peak header rate @ 250 MHz | 250 Mpps (1 pkt/cycle beat-0) | `1.68x` headroom over 100GbE 64B line rate |
| Open-source ASIC note | ~50–150 MHz typical (not 250 MHz) | Typical SKY130 (130 nm) / IHP SG13G2 (130 nm BiCMOS) digital speeds; KB-scale SRAM macros |
| ACL TCAM (register-based) | 4 banks × 16 entries = 64 active rules (×2 shadow sets = 128 total) | Synthesizable in Yosys; per-bank `s0` key/valid/shadow regs + balanced 3-stage priority tree (`TCAM_LATENCY = 5`) |
| LPM table (3-stage pipelined) | 16 IPv4 prefixes (plen 0–32) | Unpacked registers, precomputed masks, **3 registered stages (`LPM_LATENCY = 3`)** with atomic Stage-0 snapshot |
| Policy-tag exact table | 16 `{dst_ip, dport}` entries | Sets tag bit 0 only; no cipher engine |
| Packet buffer (zero-copy) | `256` beats × `512b` = **`16,384 B` (`16 KB`)**, `16` slots | Store-and-forward (`15 DP16KD`); fits IEEE **`9,000 B / 9,216 B` jumbo (`144` beats)** & exact `16,384 B`; `>16,384 B` aborts cleanly |
| Control-plane CDC (FWFT) | `126b` async FIFO, `16` RAM + `1` output reg (`17` total) | Sync-read SDP RAM (`32 TRELLIS_DPR16X4`), Gray-code pointers, 2-FF sync, `valid[123]` delete bit |
| Reset synchronization | Dual `rst_sync` (`STAGES = 2`) | Async-assert / sync-deassert built into `netcore_x1_top` for both `clk` and `cfg_clk` |
| Telemetry CSR bank | `8 × 32-bit` read-only + `csr_clr` | `RX_PKTS`, `TX_PKTS`, `DROP_PKTS`, `ABORT_PKTS`, `BP_CYCLES`, `TCAM_HITS`, `CDC_CMDS`, live `STATUS` |

> **What was removed / scaled down from earlier conceptual drafts:** Claims of a monolithic 5 nm die, 800 Gbps / 1.6 Tbps aggregate bandwidth, dual 1.0 GHz pipes, 8× 112G PAM4 SerDes, PCIe Gen5/Gen6 PHY, 48 MB/64 MB SRAM VOQ, 4,096-entry 1 GHz hard TCAM, inline AES-GCM-256/ChaCha20 crypto ciphers, Count-Min Sketch / INT8 anomaly engine, 8-core RISC-V CPU, wattage/TDP figures, and 685–1,230 ns pin-to-pin budgets remain **removed from active specifications**.

## 2. External / Out-of-Scope Boundary

| Block | Status |
|---|---|
| 100GbE MAC/CMAC + RS-FEC + SerDes (e.g., 322.266 MHz domain) | External; AXI-Stream 512-bit + `s_tuser` is the boundary |
| PCIe Gen3/4/5 controller + DMA/RDMA | External; not modeled |
| Inline crypto cipher (AES-GCM / ChaCha20) | Not implemented; `offload_flags[0]` is a steering tag only |
| Anomaly / telemetry engine (CMS / INT8) | Not implemented; `offload_flags[1]` is a steering tag only |
| Multi-queue VOQ / WFQ / ECN / PFC traffic manager | Not implemented; single FIFO store-and-forward buffer only |
| Control-plane CPU firmware / NAT / session tables | Not implemented |
| Reset synchronizers at core/top boundary | **Implemented** inside `netcore_x1_top` via dual `rst_sync` (`STAGES=2`) |

## 3. Hardened v3 Upgrades vs v2

1. **3-Stage Pipelined LPM (`lpm_ipv4_lookup.v`, `LPM_LATENCY = 3`):** Splits the 16-entry match + binary reduction tree into Stage 0 (`match_vec` + `gen_l1`, atomic snapshot against concurrent `cfg_we`), Stage 1 (`gen_l2`), and Stage 2 (`gen_l3` + `sel_top` + output register). Matches `netcore_ma_stage2_lpm.v` delay taps (`dly0..dly2`, `v0..v2`). **Result:** Eliminated `u_lpm` from the ECP5-85F critical path (`T1` latency `13 → 15` cycles).
2. **Sync-Read FWFT Async CDC FIFO (`cdc_async_fifo.v`):** Separated RAM write/sync-read blocks from async reset and added a 1-word FWFT prefetch output register (`rd_data_q`, `rd_valid`, `rd_empty = ~rd_valid`). Capacity while `rd_clk` runs is `DEPTH + 1 = 17` words (`16` RAM + `1` output reg). **Result:** Yosys inferred `32 TRELLIS_DPR16X4`, eliminated `2,016` FF `.CE` pins, dropped core FFs `−1,261`, and boosted post-route `cfg_clk` Fmax **`59.69 MHz → 151.22 MHz` (`2.53×`)**.
3. **16 KB Jumbo-Capable Packet Buffer (`BUF_BEAT_DEPTH = 256`, `BUF_BEAT_ADDR_W = 8`, `BUF_LEN_W = 9`):** Quadrupled `pkt_buffer_ctrl` depth from `4,096 B` (`64` beats) to **`16,384 B` (`256` beats)**, forwarding full IEEE `9,000 B / 9,216 B` jumbo frames (`144` beats) and exact `16,384 B` boundary frames while preserving zero-deadlock abort drain past `256` beats. **Result:** Still uses exactly **`15 DP16KD`** blocks on ECP5-85F (`512 × 36b` native SDP geometry).
4. **Single-Tag 802.1Q VLAN (`0x8100`) Support:** Widened parser slice `s_hdr_data` to `320b` (`{s_tdata[511:208], s_tdata[191:176]}`, trimming unused VLAN `sport` bits to keep zero Verilator warnings with zero pragmas). Muxes IPv4 fields and `dport` by `+4 B` into the shared 10-word checksum adder tree, shifts length bounds (`38 B` min / `42 B` L4), drops QinQ (`0x88A8` or nested `0x8100`), preserves `TCI` verbatim, and carries `PHV_VLAN [194]` → `DESC_VLAN [135]` into the deparser's `+4 B` patch mux. **Trade-off observed in STA:** The added `is_vlan_ipv4_c → ipv4_hdr_c` mux shifted the ECP5-85F `clk` critical path into `u_parser` (`33.1 ns` = `30.23 MHz` vs v2 `31.40 MHz`).

## 4. Pipeline & True Zero-Copy Datapath

```
cfg_clk ─► rst_sync ─► cdc_async_fifo FWFT (32 DPR16X4, 16+1×126b) ─► Command Decoder ─► cfg bus + CSR Bank (8×32b)
AXI-S in (512b + s_tuser) ─► pkt_buffer_ctrl (256×512b = 16 KB, 15 DP16KD, >16 KB abort)
       │                                                                   │
       └─ beat-0 (320b) ─► Parser (2-stg CSA, 802.1Q +4B) ─► TCAM (4×16, s0 dup) ─► Stg1 ─► LPM (3-stg, 0 DSP) ─► Stg2 ─► Crypto (16) ─► Stg3 ─► Desc FIFO (34 DPR16X4 + 136b FF) ─► Deparser (802.1Q + abort) ─► AXI-S out (512b)
```

Key invariants:
- **Zero-copy beat 0:** Raw 512-bit beat 0 stays strictly inside `pkt_buffer_ctrl` BRAM.
- **Compact metadata:** `PHV_W = 195` (`−75.7%` vs `801b`) and `DESC_W = 136` (`−83.0%` vs `801b`).
- **No-overflow slot accounting:** `pipeline_in_flight + desc_cnt + deparser_active == allocated_slots <= 16`.
- **Loop-free backpressure & abort drain:** `s_tready = in_abort_drain ? 1'b1 : (~buf_beat_full & (~beat_is_first | ~buf_alloc_empty))` never depends combinationally on `m_tready`; frames `> 16,384 B` or with `s_tuser = 1` commit `commit_err = 1` and drain cleanly with `abort_pulse`.
- **Drop-lock & OR-only tags:** `offload_flags[1:0]` accumulates anomaly (`bit 1`) and crypto (`bit 0`) tags via bitwise OR; drops lock `drop = 1`, zero `egress_port`, suppress tags, and free all beats silently.

## 5. Storage Bit Budget (Calculated from RTL Geometry)

| Structure | Dimensions | Bits |
|---|---|---|
| `beat_mem` (`pkt_buffer_ctrl`) | `256 × 512` | `131,072` (`15 DP16KD`) |
| `tcam_acl_lookup` (2 shadow sets) | `128 × (56 key + 56 mask + 1 vld + 2 op + 2 off)` | `14,976` |
| `desc_mem` (`netcore_x1_core`) | `16 × 136` + `136` FWFT reg | `2,312` (`2,176` in `34 DPR16X4` + `136` FF `desc_head_q`) |
| `cdc_async_fifo` (`mem` + FWFT reg) | `(16 + 1) × 126` | `2,142` (`32 DPR16X4` + `126` FF) |
| `stage1` delay registers | `4 × 187` (`PHV_PIPE_W`) | `748` |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | `784` |
| `lpm_ipv4_lookup` (+ pipeline regs) | `16 × 47` (+512 mask + `121` L1 + `60` L2) | `1,445` |
| `stage2` delay registers | `3 × 187` (`PHV_PIPE_W`) | `561` |
| CSR telemetry counters (`netcore_x1_core`) | `7 × 32` (+ combinational `status_word`) | `224` |

> **Current release (Hardened v8):** `TCAM_LATENCY = 5`, `LPM_LATENCY = 3`, `T1 = 17` cycles, `PHV_PIPE_W = 187` (stage1/stage2 carry PHV bits `[186:0]`; `PHV_PROTO` sits at `[194:187]`). Bitfields are defined in `rtl/netcore_pkg.vh`; historical v3–v5 upgrade notes in Sections 3, 8 and 9 are kept for traceability only.

Measured Yosys 0.33 & `nextpnr-ecp5` results are recorded in [verification_report.md](../reports/verification_report.md).

## 6. Module & Support File Inventory

| File | Module / Tool | Domain | Notes |
|---|---|---|---|
| `rtl/netcore_pkg.vh` | macros | shared | `BUF_BEAT_DEPTH=256`, `BUF_BEAT_ADDR_W=8`, `BUF_LEN_W=9`, `PHV_VLAN=186`, `PHV_PIPE_W=187`, `PHV_PROTO=187`, `PHV_W=195`, `DESC_VLAN=135`, `DESC_W=136`, `CMD_W=126`, `CSR_*` |
| `rtl/rst_sync.v` | `rst_sync` | per-domain | Async-assert / sync-deassert 2-FF reset synchronizer |
| `rtl/cdc_async_fifo.v` | `cdc_async_fifo` | `cfg_clk` → `clk` | Sync-read SDP RAM (`32 DPR16X4`) + 1-word FWFT output reg (`17` total), Gray-code 2-FF sync |
| `rtl/netcore_parser_512b.v` | `netcore_parser_512b` | `clk` | **2-stage (`lat=2`)**, `p0_*_r` (incl. `p0_keep_cnt_r`, `p0_tlast_r`, `p0_frame_min_len_r`), `3:2` CSA, single-fold `==17'h0FFFF`, shared `s_keep_cnt`, 802.1Q +4B, QinQ drop |
| `rtl/tcam_acl_lookup.v` | `tcam_acl_lookup` | `clk` | `4×16` banked TCAM, 2 shadows, per-bank `s0` key/valid/shadow regs (`(* keep = 1 *) always`) + 3-stage priority tree (`TCAM_LATENCY = 5`) |
| `rtl/netcore_ma_stage1_acl.v` | `netcore_ma_stage1_acl` | `clk` | `PHV_PIPE_W=187`, delay-match (`5`), TTL <= 1 early drop, drop-lock, ACL OR-mask |
| `rtl/lpm_ipv4_lookup.v` | `lpm_ipv4_lookup` | `clk` | `16` unpacked prefixes, precomputed masks, **3 registered stages (`LPM_LATENCY = 3`)**, atomic Stage-0 snapshot |
| `rtl/netcore_ma_stage2_lpm.v` | `netcore_ma_stage2_lpm` | `clk` | `PHV_PIPE_W=187`, delay-match (`dly0..dly2`, `LPM_LATENCY = 3`), MAC swap, TTL-1, parallel 8-bit RFC 1624 csum (`13 CCU2C`), `DESC_VLAN` passthrough |
| `rtl/crypto_policy_exact.v` | `crypto_policy_exact` | `clk` | `16` unpacked exact `{dst_ip, dport}` entries, parallel `|match_vec`, gated by `lookup_l4_valid` |
| `rtl/pkt_buffer_ctrl.v` | `pkt_buffer_ctrl` | `clk` | Zero-copy `256×512b` (`16 KB`) sync-read BRAM (`15 DP16KD`), `commit_err`/`head_err`, unpacked `free_stack` |
| `rtl/netcore_deparser_512b.v` | `netcore_deparser_512b` | `clk` | Wire-concat beat-0 patch with `work_vlan` `+4 B` mux, silent discard + `abort_pulse` |
| `rtl/netcore_x1_core.v` | `netcore_x1_core` | `clk` | Single-pipe datapath, `320b` parser slice, shared `in_keep_cnt → u_parser.s_keep_cnt`, `LPM_LATENCY=3`, `>16 KB` abort drain, FWFT DPRAM `desc_mem` (`34 DPR16X4`) + `desc_head_q` (`136 FF`), `8×32b` CSR |
| `rtl/netcore_x1_top.v` | `netcore_x1_top` | both | Dual `rst_sync`, FWFT `cdc_async_fifo`, `126b` command decoder, `netcore_x1_core`, CSR/abort outputs |
| `fpga/ecp5_timing_wrap.v` | `ecp5_timing_wrap` | ECP5 P&R | `25`-pin `DCCA` global-clock wrapper for `nextpnr-ecp5` |
| `fpga/ulx3s_85f_top.v` | `ulx3s_85f_top` | board `clk_100`/`clk_50` | ULX3S-85F self-test harness: PRNG AXI-Stream stimulus, CSR reads, periodic CDC writes, 8 LEDs; no live Ethernet port |
| `fpga/ulx3s_pll.v` | `ulx3s_pll` | board clocks | `EHXPLLL` `25 MHz → 100 MHz / 50 MHz` with internal feedback |
| `fpga/ulx3s_85f.lpf` | constraints | board pins | ULX3S-85F pin map (`G2` clock, `D6` reset, LEDs, `L4` UART) |
| `fpga/ulx3s_85f_soak_top.v` | `ulx3s_85f_soak_top` | board `clk_100`/`clk_50` | Soak harness: internal 64B IPv4/TCP traffic, LPM config over CDC, bad-csum/`s_tuser` injection, `rx/tx/drop/abort/crc` counters, 32-bit signature, 115200 8N1 UART status every 1 s, 8 LEDs |
| `scripts/merge_ecp5_lsr.py` | utility | ECP5 P&R | Deduplicates Yosys 0.33 `LSR_LUT4` inverters without touching `PFUMX`/`CCU2C` |

## 7. Known Limitations & v8 Status

1. **ECP5-85F `clk` timing closed (`FR-V8-001` fixed):** Under `yosys 0.33` / `nextpnr-ecp5 0.6` (`router2`, `seed=3, alpha=0.25`, `0 warn / 0 err`), `ecp5_timing_wrap` closed **`clk = 55.73 MHz` (`PASS`, `+2.056 ns` slack)** and **`cfg_clk = 150.69 MHz` (`PASS`, `+13.364 ns` slack)** in `772,618 B` (`755 KB`). Next critical path is `u_tcam.l2_bank_hit → u_tcam.offload_o` (`17.944 ns`, `3.404 ns` logic, `14.540 ns` routing). SmartNIC-class silicon (UltraScale+/Versal/Agilex) is still required for `250 MHz`.
2. **SKY130A `.gds` antenna & DRV closure (`FR-V5-002`, open):** Not re-run in `v6c–v8` (last run was `v5_sky130` via Docker LibreLane). `v5_sky130` results remain: `netcore_parser_512b.gds` (`11.2 MB`, `0/0` antenna, `0` DRC/LVS) and `lpm_ipv4_lookup.gds` (`20.4 MB`, `2/2` antenna, `0` DRC/LVS, residual slew/fanout/cap DRVs). Full-chip `netcore_x1_top` flat std-cell GDS requires `16 × sky130_sram_1kbyte_1rw1r_32x256_8` macros.
3. **`ULX3S-85F` board `.bit` (closed):** `build/netcore_x1_v8_s3_ecp5_85f.bit` (`755 KB`) packs `fpga/ecp5_timing_wrap.v` (`25-pin DCCA`, no board `.lpf`). The board build `make ulx3s-v8` with `fpga/ulx3s_85f_top.v` + `fpga/ulx3s_85f.lpf` closed timing under OSS CAD Suite `2026-12-30` (`yosys 0.72+157`, `nextpnr-ecp5 0.11.1-257`, `seed=2, alpha=0.25`): **`clk_50 = 50.15 MHz` PASS** and **`clk_100 = 126.10 MHz` PASS**, `29` router2 iters, `716,516 B` (`700 KB`) `.bit` (`41,427` cells, `466.59 MB` RAM). Flash steps: [board_flash.md](board_flash.md).
4. **P4_16 VLAN parity (closed):** `p4/netcore_x1.p4` now parses single-tag `802.1Q` (`0x8100 → 0x0800`), drops QinQ (`0x8100 → 0x8100`, `0x88A8`) and VLAN-ARP, and emits `hdr.vlan` verbatim (`16/16` BMv2 PASS in Docker `p4lang/p4c:latest`, `errors=0`; native host `p4c` / `simple_switch` remain `MISSING`).
5. **External hard IP & protocol scope:** Ethernet + untagged/single-tag `802.1Q` (`0x8100`) IPv4 (`IHL = 5`); QinQ, IPv6, VXLAN dropped safely; `>16,384 B` aborted cleanly. CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20 ciphers, CMS/INT8 anomaly engines, VOQ/WFQ/ECN/PFC, DFT scan/BIST, and analog CDC MTBF remain out of scope.

## 8. Hardened v4 Upgrades vs v3

1. **2-Stage Pipelined CSA Parser (`rtl/netcore_parser_512b.v`, `lat=2`):** Splits beat-0 parsing across `p0_*_r` (`238` FFs), replaces the extra carry chain with a `3:2` CSA reduction on `(p0_s03_r, p0_s47_r, p0_s89_r)`, checks RFC 1071 via single-fold `(ip_fold1_c == 17'h0FFFF)` (eliminating `ip_fold2`), pre-registers `p0_err_no_csum_r`, and reuses `in_keep_cnt` from `netcore_x1_core.v` (`s_keep_cnt`). Proved equivalent in `formal/formal_parser_512b.v` (`Z3 d=4`). **Result:** `T1` latency `15 → 16` cycles, `LUT4` `18,211 → 17,721`, `L6MUX21` `334 → 186` (`−44.3%`), Yosys Peak RAM `1,086 → 814.5 MB` (`−25.0%`), ECP5 post-route `clk` **`30.23 → 42.94 MHz` (`+42.0%`)**.
2. **Closed-Loop Chip Flow (`hdl-tools/digital-chip-design-agents` MIT):** Added `rtl/filelist.f` (`12` relative paths), `design_state.json` (`format_version: "1.5"`), and custom skill `netcore-x1-chip-flow`.
3. **ECP5 `.bit` & SKY130A `.gds` Flows:** Added `bit-ecp5` (`ecppack`) in `Makefile` and LibreLane v2.4.2 configs under `asic/sky130/`.

## 9. Hardened v5 Upgrades vs v4

1. **Per-Table Predicate-Gated Command Registers (`rtl/netcore_x1_top.v`):** Replaced shared `cmd_reg` with dedicated `tcam_*_r` (`122b`), `lpm_*_r` (`51b`), and `cry_*_r` (`53b`) registers plus registered write strobes (`dec_tcam_we`, `dec_swap`, `dec_lpm_we`, `dec_cry_we`), cutting high-fanout nets (`>= 140` loads) across the wrapped design from **`51 → 8`**.
2. **Carry-Chain Elimination & Barrel-Shift LPM Mask (`crypto_policy_exact.v`, `lpm_ipv4_lookup.v`, `tcam_acl_lookup.v`, `pkt_buffer_ctrl.v`):** Replaced dynamic packed-vector bit-selects with explicit `for` loops and replaced the 32-step LPM mask comparator loop with `cfg_mask_c = cfg_plen[5] ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> cfg_plen[4:0])` (proved by Z3 BMC `formal/formal_lpm_mask.v` `d=7`). **Result:** `CCU2C` **`668 → 524` (`−21.6%`, `u_crypto` `16 → 0`)**, `LUT4` `17,721 → 17,346`, core cells `44,138 → 43,638`, Yosys RAM `814.50 → 771.45 MB`, `router2` `92 → 71` iters (`277.48s`), `cfg_clk` **`108.03 → 133.49 MHz` (`+23.6%`)**, `cp0` logic **`4.79 → 1.35 ns` (`81 → 13` hops)**.
3. **SKY130A Antenna Repair (`asic/sky130/*/config.json`):** Enabled heuristic diode insertion, `DIODE_ON_PORTS="in"`, `GRT_ANTENNA_MARGIN=25`, `GRT_ANTENNA_ITERS=10`, and post-GRT repair, closing `netcore_parser_512b` to **`0/0` antenna** and cutting `lpm_ipv4_lookup` antenna **`20/29 → 2/2` (`−90%`)**.

## 10. Hardened v6c–v8 Upgrades & P4 VLAN Parity

1. **v6c / `FR-V6-001` (`rtl/tcam_acl_lookup.v`, `rtl/netcore_pkg.vh`):** Added per-bank `(* keep = 1 *) always` `s0_key_r` (`56b`), `s0_valid_r`, and `s0_shadow_r` (`4 × 58 = 232` FFs; `TCAM_LATENCY 4 → 5`, `T1 16 → 17` cyc). `u_parser.phv` max fanout dropped to `4` and `clk` jumped **`42.05 → 49.63 MHz`**.
2. **v7b / `FR-V7-001` (`rtl/netcore_ma_stage2_lpm.v`, `rtl/netcore_parser_512b.v`, `rtl/netcore_pkg.vh`):** Replaced serial RFC 1624/TTL-1 carry chains with parallel 8-bit increments (`u_stage2 CCU2C 56 → 13`, Z3 proved `formal_stage2_lpm d=8`), added `PHV_PIPE_W=187` (`−56` FFs), and moved parser length checks into stage 1 (`+25` FFs, `0` extra cyc). Both `u_stage2` and `u_parser` left `cp0` (`logic 7.748 → 1.705 ns`).
3. **v8 / `FR-V8-001` (`rtl/netcore_x1_core.v`):** Replaced async-read FF `desc_mem` (`2,176` FFs + 16:1 mux) with reset-free sync-read distributed RAM (`34 TRELLIS_DPR16X4`) + `136b` FWFT `desc_head_q` (`T1 = 17` preserved via empty bypass; `mem_wr_en` decoupled from `u_dep.state`/`dep_ready`). Core cells dropped `47,667 → 44,238` (`−7.2%`), wrap cells `58,679 → 45,267` (`−22.9%`), **`clk = 55.73 MHz` PASS (`+2.056 ns`)**, **`cfg_clk = 150.69 MHz` PASS (`+13.364 ns`)**, `755 KB .bit`.
4. **P4_16 `802.1Q` parity (`p4/netcore_x1.p4`, `scripts/bmv2_packet_diff.py`):** Verified **`16/16` BMv2 PASS** (`9` byte-exact fwd, `7` drops suppressed, `errors=0`) via Docker `p4lang/p4c:latest`.

## 11. Board Harnesses, Throughput & Roadmap (2026-12-31 / 2027-01-01)

- **ULX3S-85F self-test board `.bit`:** `make ulx3s-v8` builds `fpga/ulx3s_85f_top.v` with OSS CAD Suite `2026-12-30` (`yosys 0.72+157`, `nextpnr-ecp5 0.11.1-257`): `41,427` cells, `seed=2, alpha=0.25`, `29` router2 iters, `0` overused, `clk_100 = 126.10 MHz` and `clk_50 = 50.15 MHz` (`PASS` at `50 MHz`), `716,516 B` (`700 KB`) `.bit`. It is a self-test harness with PRNG stimulus and LEDs; it has no live Ethernet port because the ULX3S board has no RJ45 GbE PHY.
- **ULX3S-85F soak wrapper:** `make ulx3s-v8-soak` builds `fpga/ulx3s_85f_soak_top.v`: `36,536` cells, `23` iters, `clk_100 = 118.18 MHz` / `clk_50 = 56.58 MHz`, `657,018 B` (`642 KB`) `.bit`. It sends continuous 1-beat 64B IPv4/TCP frames, injects a bad IPv4 header checksum every 64th packet and `s_tuser` every 128th packet, and prints one status line per second on the FTDI USB-UART (`115200 8N1`). A temporary simulation sanity check (stub PLL, not committed) produced `rx=2961 tx=2888 drop=58 abort=12 crc=46` after `12,000` `clk_50` cycles. Neither `.bit` has been flashed on real hardware yet.
- **Measured throughput (Icarus Verilog 14.0, `2026-12-31`):** `BENCH1` 8-beat packets: `1,024` beats in `1,422` cycles = `0.7201` beat/cycle; `BENCH2` worst-case 64B (1 beat/packet): `512` packets in `2,061` cycles = `0.2484` packet/cycle (`12.421 Mpps`, `8.347 Gbps` line-equivalent at the nominal `50 MHz` board clock); `BENCH3` low `m_tready` (high `1` of `8` cycles): `142` accepted, `142` outputs, `0` drops, `0` aborts (backpressure stalls `s_tready`, no packet loss).
- **Development direction:** [docs/roadmap.md](roadmap.md) lists the next ideas with feasibility, risks, and verification plans (hardware bring-up, CI gate, SKY130A closure, ECP5 `u_tcam` stage split, QinQ, L2 FCS-32, `32`-entry LPM, 1-beat throughput profiling). No roadmap item is claimed until its verification plan passes on a real host.


