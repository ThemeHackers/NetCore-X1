# NetCore-X1 — Architecture (Realistic 100GbE Packet-Processing Core)

This repository implements a synthesizable, open-source-verifiable **Verilog-2001/2005** RTL packet-processing pipeline and matching **P4_16 (`v1model`)** reference model targeting a **single-pipe 100GbE-class FPGA SmartNIC core** (512-bit AXI-Stream @ 250 MHz nominal internal target).

## 1. Realistic Engineering Target & Standard Math

| Parameter | Value | Basis |
|---|---|---|
| Core datapath | Single-pipe, 512-bit AXI-Stream | Standard 100G FPGA SmartNIC width (matching Corundum practice) |
| Nominal FPGA core clock | 250 MHz (target; **not STA-closed here**) | `512 * 250e6 = 128 Gbps` raw internal bandwidth |
| 100GbE 64B worst-case line rate | 148.81 Mpps | `100e9 / ((64 + 20) * 8)` (64B frame + 7B preamble + 1B SFD + 12B IFG) |
| Core peak header rate @ 250 MHz | 250 Mpps (1 pkt/cycle beat-0) | `1.68x` headroom over 100GbE 64B line rate |
| Open-source ASIC note | ~50–150 MHz typical (not 250 MHz) | Typical SKY130 (130 nm) / IHP SG13G2 (130 nm BiCMOS) digital speeds; KB-scale SRAM macros |
| ACL TCAM (register-based) | 4 banks × 16 entries = 64 active rules (×2 shadow sets = 128 total) | Synthesizable in Yosys; balanced 3-stage 4-to-1 priority tree |
| LPM table (register-based) | 16 IPv4 prefixes (plen 0–32) | Behavioral/register lookup; real 65K+ FIB requires SRAM trie/DIR-24-8 |
| Policy-tag exact table | 16 `{dst_ip, dport}` entries | Sets tag bit 0 only; no cipher engine |
| Packet buffer (zero-copy) | 64 beats × 512-bit = 4,096 B, 16 slots | Store-and-forward (`15 DP16KD`); fits `1,518 B / 1,522 B` MTU (`24` beats) and `4,096 B` exact; `>4,096 B` aborts cleanly |
| Control-plane CDC | 126-bit async FIFO, depth 16 | Gray-code pointers + 2-FF synchronizers; explicit `valid` bit supports install and delete |
| Reset synchronization | Dual `rst_sync` (`STAGES = 2`) | Async-assert / sync-deassert built into `netcore_x1_top` for both `clk` and `cfg_clk` |
| Telemetry CSR bank | `8 × 32-bit` read-only + `csr_clr` | `RX_PKTS`, `TX_PKTS`, `DROP_PKTS`, `ABORT_PKTS`, `BP_CYCLES`, `TCAM_HITS`, `CDC_CMDS`, live `STATUS` |

> **What was removed / scaled down from earlier conceptual drafts:** Claims of a monolithic 5 nm die, 800 Gbps / 1.6 Tbps aggregate bandwidth, dual 1.0 GHz pipes, 8× 112G PAM4 SerDes, PCIe Gen5/Gen6 PHY, 48 MB/64 MB SRAM VOQ, 4,096-entry 1 GHz hard TCAM, inline AES-GCM-256/ChaCha20 crypto ciphers, Count-Min Sketch / INT8 anomaly engine, 8-core RISC-V CPU, wattage/TDP figures, and 685–1,230 ns pin-to-pin budgets have been **removed from active specifications** because they cannot be implemented, synthesized, or verified without foundry PDKs, commercial IP, and STA sign-off. The broken legacy 128-bit parser (`netcore_parser_128b.v`) was also deleted.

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

## 3. Pipeline & True Zero-Copy Datapath

```
cfg_clk ─► rst_sync ─► cdc_async_fifo (16×126b) ─► Command Decoder ─► cfg bus + CSR Bank (8×32b)
AXI-S in (512b + s_tuser) ─► pkt_buffer_ctrl (64×512b, 15 DP16KD, commit_err/head_err, >4 KB abort)
       │                                                                   │
       └─ beat-0 (288b) ─► Parser (O(1) tkeep, trees) ─► TCAM (4×16) ─► Stg1 ─► LPM (4-stg tree, 0 DSP) ─► Stg2 ─► Crypto (16 unpacked) ─► Stg3 ─► Desc FIFO (16×135b) ─► Deparser (abort_pulse) ─► AXI-S out (512b)
```

Key architectural properties:

- **Zero-copy beat 0:** All beats (`0..N`) are stored in `pkt_buffer_ctrl`. Raw 512-bit beat 0 is **never** replicated inside pipeline registers or the descriptor FIFO.
- **Compact PHV (`PHV_W = 194` bits, down from 801 bits — 75.8% reduction):** Dead fields (`valid`, `ethertype`, `ip_src`, `ip_id`, `l4_sport`) were removed so pipeline stages carry only live fields.
- **Compact deparser descriptor (`DESC_W = 135` bits, down from 801 bits — 83.1% reduction):** `drop`, `offload[1:0]`, `egress[7:0]`, `pkt_ptr[3:0]`, `dmac[47:0]`, `smac[47:0]`, `ttl[7:0]`, `csum[15:0]`.
- **No-overflow invariant:** Every accepted beat 0 allocates 1 of 16 slots in `pkt_buffer_ctrl` and emits 1 descriptor into the 16-deep `desc_mem`, which frees its slot only in `S_FREE`. Thus `pipeline_in_flight + desc_cnt + deparser_active == allocated_slots <= 16`, so `desc_mem` cannot overflow.
- **No-loop backpressure & zero-deadlock abort drain:** `s_tready = in_abort_drain ? 1'b1 : (~buf_beat_full & (~beat_is_first | ~buf_alloc_empty))` uses registered state only and never depends combinationally on `m_tready`. When a frame exceeds `64` beats (`4,096 B`) without `s_tlast`, `oversize_hit` commits the slot with `commit_err = 1` and enters `in_abort_drain` (sinking remaining beats with `s_tready = 1` until `s_tlast`). `s_tuser` similarly latches `in_err_seen` and marks `commit_err = 1`.
- **Drop-lock & error-abort invariant:** Once `drop = 1` (parse error, bad IPv4 header checksum, TTL <= 1, ACL drop, or LPM miss) every downstream stage keeps `drop = 1`, forces `egress_port = 0`, suppresses offload tags, and discards all beats silently. When `buf_head_err = 1` arrives at the deparser, it likewise discards all beats without asserting `m_tvalid`, emits `abort_pulse`, and frees the slot cleanly in `S_FREE`.
- **Offload bitmask:** `offload_flags[1:0]` uses OR-only semantics (`bit 0` = crypto policy tag, `bit 1` = anomaly policy tag, `2'b11` = both).
- **Balanced combinational trees (0 DSP):** `netcore_parser_512b.v` uses `O(1)` contiguous `tkeep` detection (`((~s_tkeep[63:1]) & s_tkeep[62:0]) == 63'd0`), a balanced 64-bit popcount tree (`gen_pc1..5`), and a balanced 10-word IPv4 checksum adder tree. `netcore_x1_core.v` mirrors the balanced popcount tree for `in_keep_cnt`. `lpm_ipv4_lookup.v` precomputes `cfg_mask_c` and `cfg_prefix & cfg_mask_c` on write into unpacked arrays and reduces matches through a 4-stage binary tree, eliminating `1 MULT18X18D` DSP and cutting `CCU2C` carry cells from `1,841` to `640` (`−65.2%` vs baseline).

## 4. Storage Bit Budget (Calculated from RTL Geometry)

| Structure | Dimensions | Bits |
|---|---|---|
| `beat_mem` (`pkt_buffer_ctrl`) | `64 × 512` | 32,768 |
| `tcam_acl_lookup` (2 shadow sets) | `128 × (56 key + 56 mask + 1 vld + 2 op + 2 off)` | 14,976 |
| `desc_mem` (`netcore_x1_core`) | `16 × 135` | 2,160 |
| `cdc_async_fifo` | `16 × 126` | 2,016 |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | 784 |
| `stage1` delay registers | `4 × 194` | 776 |
| `lpm_ipv4_lookup` | `16 × (32 + 6 + 8 + 1)` (unpacked + precomputed mask) | 752 (+512 mask bits) |
| `stage2` delay registers | `2 × 194` | 388 |
| CSR telemetry counters (`netcore_x1_core`) | `7 × 32` (+ combinational `status_word`) | 224 |

Actual Yosys 0.33 RTL check (`3,168` cells, `0` processes, `1` memory / `32,768` bits), `synth_ecp5` + `scripts/merge_ecp5_lsr.py` (`47,814` cells, `20,038` `LUT4`, `25,392` `TRELLIS_FF`, `640` `CCU2C`, `0` `MULT18X18D`, `15` `DP16KD`), and completed `nextpnr-ecp5` post-route STA (`clk = 31.40 MHz`, `cfg_clk = 59.69 MHz`) are recorded in [verification_report.md](../reports/verification_report.md).

## 5. Module & Support File Inventory

| File | Module / Tool | Domain | Notes |
|---|---|---|---|
| `rtl/netcore_pkg.vh` | macros | shared | `TCAM_*`, `LPM_*`, `CRYPTO_*`, `BUF_*`, `PHV_*` (194b), `DESC_*` (135b), `CMD_*` (126b), `CSR_*` (3b) |
| `rtl/rst_sync.v` | `rst_sync` | per-domain | Parameterized async-assert / sync-deassert reset synchronizer (`STAGES = 2`) |
| `rtl/cdc_async_fifo.v` | `cdc_async_fifo` | `cfg_clk` → `clk` | 126-bit, depth 16, Gray-code pointers, 2-FF sync, async-read register array |
| `rtl/netcore_parser_512b.v` | `netcore_parser_512b` | `clk` | 288-bit header slice, `O(1)` contiguous `tkeep`, balanced popcount + RFC 1812 checksum adder trees, `IHL=5`, `totalLen>=20`, fragment guard |
| `rtl/tcam_acl_lookup.v` | `tcam_acl_lookup` | `clk` | 4×16 banked TCAM, 2 shadows, packed `valid_mem` reset, balanced 3-stage priority tree (`valid_o` 2 edges after sample edge) |
| `rtl/netcore_ma_stage1_acl.v` | `netcore_ma_stage1_acl` | `clk` | Delay-match (`TCAM_LATENCY = 4`), TTL <= 1 early drop, drop-lock, ACL OR-mask |
| `rtl/lpm_ipv4_lookup.v` | `lpm_ipv4_lookup` | `clk` | 16-entry unpacked register LPM, precomputed `cfg_mask_c` on write, 4-stage binary reduction tree (`0` ROM, `0` DSP) |
| `rtl/netcore_ma_stage2_lpm.v` | `netcore_ma_stage2_lpm` | `clk` | Delay-match (`LPM_LATENCY = 1`), MAC swap, TTL-1, RFC 1624 incremental checksum, standalone `TTL <= 1` guard, outputs `DESC_W` + Stage-3 key |
| `rtl/crypto_policy_exact.v` | `crypto_policy_exact` | `clk` | 16-entry unpacked exact `{dst_ip, dport}` policy tag table, parallel `|match_vec`, gated by `lookup_l4_valid` |
| `rtl/pkt_buffer_ctrl.v` | `pkt_buffer_ctrl` | `clk` | Zero-copy sync-read 1W1R BRAM (`15 DP16KD`), `commit_err`/`head_err`/`slot_err`, unpacked `free_stack`, `rd_wr_hazard` protection |
| `rtl/netcore_deparser_512b.v` | `netcore_deparser_512b` | `clk` | Wire-concat beat-0 patch, parallel `gen_keep_mask`, silent discard on `is_drop \|\| buf_head_err` with `abort_pulse` |
| `rtl/netcore_x1_core.v` | `netcore_x1_core` | `clk` | Single-pipe datapath, `s_tuser` + oversize `>4 KB` abort drain, balanced `in_keep_cnt`, Stage-3 reg, 16-deep desc FIFO, 8×32b CSR bank |
| `rtl/netcore_x1_top.v` | `netcore_x1_top` | both | Dual `rst_sync`, `cdc_async_fifo`, 126-bit command decoder (`cfg_cmd_pulse`), `netcore_x1_core`, CSR/abort outputs |
| `fpga/ecp5_timing_wrap.v` | `ecp5_timing_wrap` | ECP5 P&R | 25-pin shift-in/XOR-reduced wrapper enabling real `DCCA` global clock promotion in `nextpnr-ecp5` |
| `scripts/merge_ecp5_lsr.py` | utility | ECP5 P&R | Deduplicates Yosys 0.33 `LSR_LUT4` (`INIT == "0000000011111111"`) inverters without touching `PFUMX`/`CCU2C` |

## 6. CDC Command Word (`CMD_W = 126` bits)

- `[125:124]` `kind`: `0` = TCAM write, `1` = shadow swap, `2` = LPM write, `3` = crypto write
- `[123]` `valid`: `1` = install/enable entry, `0` = delete/invalidate entry
- TCAM: `[122]` shadow, `[121:120]` bank, `[119:116]` entry, `[115:114]` op, `[113:112]` offload mask, `[111:56]` key, `[55:0]` mask
- LPM: `[122:91]` prefix, `[90:85]` plen, `[84:77]` egress, `[76:73]` index
- Crypto: `[122:91]` `dst_ip`, `[90:75]` `dport`, `[74:71]` index

## 7. Telemetry CSR Register Map (`csr_addr[2:0]`, `clk` domain)

| Address | Macro | Width | Meaning |
|---|---|---|---|
| `3'd0` | `CSR_RX_PKTS` | 32b | Accepted beat-0 allocations (`do_buf_alloc`) |
| `3'd1` | `CSR_TX_PKTS` | 32b | Completed forwarded frames (`dbg_done_pulse && !dbg_drop_pulse`) |
| `3'd2` | `CSR_DROP_PKTS` | 32b | Policy/parse drops (`dbg_drop_pulse`) |
| `3'd3` | `CSR_ABORT_PKTS` | 32b | `s_tuser` / oversize `>4 KB` aborted frames (`dbg_abort_pulse`) |
| `3'd4` | `CSR_BP_CYCLES` | 32b | Cycles with `s_tvalid && !s_tready` |
| `3'd5` | `CSR_TCAM_HITS` | 32b | Cycles with `tcam_valid && tcam_hit` |
| `3'd6` | `CSR_CDC_CMDS` | 32b | Control-plane commands decoded on `clk` (`cfg_cmd_pulse`) |
| `3'd7` | `CSR_STATUS` | 32b | `{20'd0, in_abort_drain, dbg_offload[1:0], desc_cnt[4:0], dbg_active_shadow, cdc_rd_empty_i, buf_beat_full, buf_alloc_empty}` |

Asserting `csr_clr` clears all seven event counters synchronously without affecting `CSR_STATUS`.

## 8. Known Limitations

1. Store-and-forward buffer depth is `64` beats (`4,096 B`). Frames `<= 4,096 B` (including standard `1,518 B / 1,522 B` Ethernet frames and exact `4,096 B` `JUMBO2`) pass normally; oversize frames `> 4,096 B` now **abort cleanly with zero deadlock** (`in_abort_drain` sinks trailing beats and `buf_head_err` discards the slot without asserting `m_tvalid`). Forwarding true 9 KB jumbo frames requires increasing `BEAT_ADDR_W`.
2. Parser supports Ethernet + IPv4 (`IHL = 5`, no options, no VLAN). Non-initial IPv4 fragments (`fragOffset != 0`) clear `l4_valid` and `dport` so payload bytes are never misread as L4 ports.
3. Full `nextpnr-ecp5` P&R (`router2`, `LFE5U-85F-6CABGA381`, `fpga/ecp5_timing_wrap.v`) **completed** with `0` overuse: **`clk = 31.40 MHz`** (FAIL @ 50 MHz; critical path `31.8 ns`, `7.6 ns` logic / `24.2 ns` routing through `u_lpm` + `u_stage1`) and **`cfg_clk = 59.69 MHz`** (PASS @ 50 MHz). Achieving `250 MHz` requires a SmartNIC-class FPGA (e.g., UltraScale+/Versal/Agilex) and further pipelining of the register-based TCAM/LPM stages rather than a low-cost `-6` ECP5-85F.
4. `p4/netcore_x1.p4` compiled cleanly with `p4c 1.2.5.20` and passed `11/11` BMv2 checks on **2026-12-27** (unchanged since); BMv2 is `SKIPPED` on the **2026-12-29** host because `p4c` / `p4lang/p4c:latest` are not installed.
5. `cdc_async_fifo` uses asynchronous read (`mem[rd_bin]`), which synthesizes to flip-flops rather than Block RAM. Analog CDC metastability MTBF is not formally modeled.
6. Interactive concept, n8n-style node graph, bitfield layouts, and verification demos are hosted in `web/` (`index.html`, `styles.css`, `app.js`).
