# NetCore-X1 — Architecture (Realistic 100GbE Packet-Processing Core, v3)

This repository implements a synthesizable, open-source-verifiable **Verilog-2001/2005** RTL packet-processing pipeline and matching **P4_16 (`v1model`)** untagged baseline reference targeting a **single-pipe 100GbE-class FPGA SmartNIC core** (512-bit AXI-Stream @ 250 MHz nominal internal target).

## 1. Realistic Engineering Target & Standard Math

| Parameter | Value | Basis |
|---|---|---|
| Core datapath | Single-pipe, 512-bit AXI-Stream + `s_tuser` | Standard 100G FPGA SmartNIC width (matching Corundum practice) |
| Nominal FPGA core clock | 250 MHz (target; **not STA-closed here**) | `512 * 250e6 = 128 Gbps` raw internal bandwidth |
| 100GbE 64B worst-case line rate | 148.81 Mpps | `100e9 / ((64 + 20) * 8)` (64B frame + 7B preamble + 1B SFD + 12B IFG) |
| Core peak header rate @ 250 MHz | 250 Mpps (1 pkt/cycle beat-0) | `1.68x` headroom over 100GbE 64B line rate |
| Open-source ASIC note | ~50–150 MHz typical (not 250 MHz) | Typical SKY130 (130 nm) / IHP SG13G2 (130 nm BiCMOS) digital speeds; KB-scale SRAM macros |
| ACL TCAM (register-based) | 4 banks × 16 entries = 64 active rules (×2 shadow sets = 128 total) | Synthesizable in Yosys; balanced 3-stage 4-to-1 priority tree (`TCAM_LATENCY = 4`) |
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
       └─ beat-0 (320b) ─► Parser (802.1Q +4B, csum tree) ─► TCAM (4×16) ─► Stg1 ─► LPM (3-stg, 0 DSP) ─► Stg2 ─► Crypto (16) ─► Stg3 ─► Desc FIFO (16×136b) ─► Deparser (802.1Q + abort) ─► AXI-S out (512b)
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
| `desc_mem` (`netcore_x1_core`) | `16 × 136` | `2,176` |
| `cdc_async_fifo` (`mem` + FWFT reg) | `(16 + 1) × 126` | `2,142` (`32 DPR16X4` + `126` FF) |
| `stage1` delay registers | `4 × 195` | `780` |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | `784` |
| `lpm_ipv4_lookup` (+ pipeline regs) | `16 × 47` (+512 mask + `121` L1 + `60` L2) | `1,445` |
| `stage2` delay registers | `3 × 195` | `585` |
| CSR telemetry counters (`netcore_x1_core`) | `7 × 32` (+ combinational `status_word`) | `224` |

Measured Yosys 0.33 & `nextpnr-ecp5` results are recorded in [verification_report.md](../reports/verification_report.md).

## 6. Module & Support File Inventory

| File | Module / Tool | Domain | Notes |
|---|---|---|---|
| `rtl/netcore_pkg.vh` | macros | shared | `BUF_BEAT_DEPTH=256`, `BUF_BEAT_ADDR_W=8`, `BUF_LEN_W=9`, `PHV_VLAN=194`, `PHV_W=195`, `DESC_VLAN=135`, `DESC_W=136`, `CMD_W=126`, `CSR_*` |
| `rtl/rst_sync.v` | `rst_sync` | per-domain | Async-assert / sync-deassert 2-FF reset synchronizer |
| `rtl/cdc_async_fifo.v` | `cdc_async_fifo` | `cfg_clk` → `clk` | Sync-read SDP RAM (`32 DPR16X4`) + 1-word FWFT output reg (`17` total), Gray-code 2-FF sync |
| `rtl/netcore_parser_512b.v` | `netcore_parser_512b` | `clk` | `320b` slice, single-tag 802.1Q (`0x8100 → 0x0800`), QinQ drop, `O(1)` `tkeep`, popcount + csum trees |
| `rtl/tcam_acl_lookup.v` | `tcam_acl_lookup` | `clk` | `4×16` banked TCAM, 2 shadows, balanced 3-stage priority tree (`TCAM_LATENCY = 4`) |
| `rtl/netcore_ma_stage1_acl.v` | `netcore_ma_stage1_acl` | `clk` | Delay-match (`4`), TTL <= 1 early drop, drop-lock, ACL OR-mask |
| `rtl/lpm_ipv4_lookup.v` | `lpm_ipv4_lookup` | `clk` | `16` unpacked prefixes, precomputed masks, **3 registered stages (`LPM_LATENCY = 3`)**, atomic Stage-0 snapshot |
| `rtl/netcore_ma_stage2_lpm.v` | `netcore_ma_stage2_lpm` | `clk` | Delay-match (`dly0..dly2`, `LPM_LATENCY = 3`), MAC swap, TTL-1, RFC 1624 csum, `DESC_VLAN` passthrough |
| `rtl/crypto_policy_exact.v` | `crypto_policy_exact` | `clk` | `16` unpacked exact `{dst_ip, dport}` entries, parallel `|match_vec`, gated by `lookup_l4_valid` |
| `rtl/pkt_buffer_ctrl.v` | `pkt_buffer_ctrl` | `clk` | Zero-copy `256×512b` (`16 KB`) sync-read BRAM (`15 DP16KD`), `commit_err`/`head_err`, unpacked `free_stack` |
| `rtl/netcore_deparser_512b.v` | `netcore_deparser_512b` | `clk` | Wire-concat beat-0 patch with `work_vlan` `+4 B` mux, silent discard + `abort_pulse` |
| `rtl/netcore_x1_core.v` | `netcore_x1_core` | `clk` | Single-pipe datapath, `320b` parser slice, `LPM_LATENCY=3`, `>16 KB` abort drain, 16-deep desc FIFO, `8×32b` CSR |
| `rtl/netcore_x1_top.v` | `netcore_x1_top` | both | Dual `rst_sync`, FWFT `cdc_async_fifo`, `126b` command decoder, `netcore_x1_core`, CSR/abort outputs |
| `fpga/ecp5_timing_wrap.v` | `ecp5_timing_wrap` | ECP5 P&R | `25`-pin `DCCA` global-clock wrapper for `nextpnr-ecp5` |
| `scripts/merge_ecp5_lsr.py` | utility | ECP5 P&R | Deduplicates Yosys 0.33 `LSR_LUT4` inverters without touching `PFUMX`/`CCU2C` |

## 7. Known Limitations & v4 Roadmap

1. **Parser single-cycle timing (`u_parser`):** With v3 pipelining `u_lpm`, `nextpnr-ecp5` `clk` Fmax sits at **`30.23 MHz`** (`33.1 ns`: `10.4 ns` logic / `22.7 ns` routing through `is_vlan_ipv4_c → ipv4_hdr_c → ip_sum20 → phv.DI`). Next RTL step (v4): pipeline `netcore_parser_512b` into 2 stages (Stage 0: `tkeep`/VLAN extract/partial sums; Stage 1: fold/compare/`phv`), plus target SmartNIC-class silicon (UltraScale+/Versal/Agilex) for `250 MHz` closure.
2. **P4_16 VLAN parity caveat:** `p4/netcore_x1.p4` remains the **untagged** baseline (`11/11` BMv2 PASS on 2026-12-27; `SKIPPED` on 2026-12-29 host due to missing `p4c` / `simple_switch`). Updating P4 with `vlan_t` and re-running BMv2 parity is pending a host with `p4c` installed.
3. **Protocol scope:** Supports Ethernet + untagged/single-tag `802.1Q` (`0x8100`) IPv4 (`IHL = 5`, no IPv4 options). QinQ (`0x88A8` / nested `0x8100`), VLAN strip/push/rewrite, IPv6, and VXLAN are out of scope (dropped safely).
4. **Buffer & external IP:** `16,384 B` buffer forwards full `9,216 B` jumbo frames (`144` beats) and aborts `> 16,384 B` cleanly. 100GbE MAC/CMAC/RS-FEC/SerDes, PCIe DMA/RDMA, AES-GCM/ChaCha20 ciphers, CMS/INT8 anomaly engines, VOQ/WFQ/ECN/PFC, and analog CDC metastability MTBF remain external/out of scope.
