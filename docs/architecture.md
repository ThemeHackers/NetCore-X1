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
| Packet buffer (zero-copy) | 64 beats × 512-bit = 4,096 B, 16 slots | Store-and-forward; covers full 1,518 B / 1,522 B Ethernet MTU (24 beats) |
| Control-plane CDC | 126-bit async FIFO, depth 16 | Gray-code pointers + 2-FF synchronizers; explicit `valid` bit supports install and delete |

> **What was removed / scaled down from earlier conceptual drafts:** Claims of a monolithic 5 nm die, 800 Gbps / 1.6 Tbps aggregate bandwidth, dual 1.0 GHz pipes, 8× 112G PAM4 SerDes, PCIe Gen5/Gen6 PHY, 48 MB/64 MB SRAM VOQ, 4,096-entry 1 GHz hard TCAM, inline AES-GCM-256/ChaCha20 crypto ciphers, Count-Min Sketch / INT8 anomaly engine, 8-core RISC-V CPU, wattage/TDP figures, and 685–1,230 ns pin-to-pin budgets have been **removed from active specifications** because they cannot be implemented, synthesized, or verified without foundry PDKs, commercial IP, and STA sign-off. The broken legacy 128-bit parser (`netcore_parser_128b.v`) was also deleted.

## 2. External / Out-of-Scope Boundary

| Block | Status |
|---|---|
| 100GbE MAC/CMAC + RS-FEC + SerDes (e.g., 322.266 MHz domain) | External; AXI-Stream 512-bit is the boundary |
| PCIe Gen3/4/5 controller + DMA/RDMA | External; not modeled |
| Inline crypto cipher (AES-GCM / ChaCha20) | Not implemented; `offload_flags[0]` is a steering tag only |
| Anomaly / telemetry engine (CMS / INT8) | Not implemented; `offload_flags[1]` is a steering tag only |
| Multi-queue VOQ / WFQ / ECN / PFC traffic manager | Not implemented; single FIFO store-and-forward buffer only |
| Control-plane CPU firmware / NAT / session tables | Not implemented |
| Reset synchronizers at SoC/FPGA boundary | External requirement for `wr_rst_n` and `rd_rst_n` feeding `cdc_async_fifo` |

## 3. Pipeline & True Zero-Copy Datapath

```
AXI-S in (512b) ─► pkt_buffer_ctrl (all beats 0..N, 64×512b = 4 KB, beat_full + alloc_empty backpressure)
       │                                                                   │
       └─ beat-0 header slice (288b) ─► Parser ─► TCAM (4×16, 3-cyc tree) ─► Stage1 ACL ─► LPM (16) ─► Stage2 (MAC/TTL/RFC1624) ─► Crypto tag (16) ─► Stage3 ─► Desc FIFO (16×135b) ─► Deparser ─► AXI-S out (512b)
```

Key architectural properties:

- **Zero-copy beat 0:** All beats (`0..N`) are stored in `pkt_buffer_ctrl`. Raw 512-bit beat 0 is **never** replicated inside pipeline registers or the descriptor FIFO.
- **Compact PHV (`PHV_W = 194` bits, down from 801 bits — 75.8% reduction):** Dead fields (`valid`, `ethertype`, `ip_src`, `ip_id`, `l4_sport`) were removed so pipeline stages carry only live fields.
- **Compact deparser descriptor (`DESC_W = 135` bits, down from 801 bits — 83.1% reduction):** `drop`, `offload[1:0]`, `egress[7:0]`, `pkt_ptr[3:0]`, `dmac[47:0]`, `smac[47:0]`, `ttl[7:0]`, `csum[15:0]`.
- **No-overflow invariant:** Every accepted beat 0 allocates 1 of 16 slots in `pkt_buffer_ctrl` and emits 1 descriptor into the 16-deep `desc_mem`, which frees its slot only in `S_FREE`. Thus `pipeline_in_flight + desc_cnt + deparser_active == allocated_slots <= 16`, so `desc_mem` cannot overflow.
- **No-loop backpressure:** `s_tready = ~buf_beat_full & (~beat_is_first | ~buf_alloc_empty)` uses registered occupancy only and never depends combinationally on `m_tready`.
- **Drop-lock invariant:** Once `drop = 1` (parse error, bad IPv4 header checksum, TTL <= 1, ACL drop, or LPM miss), every downstream stage keeps `drop = 1`, forces `egress_port = 0`, suppresses offload tag bits, and the deparser pops/discards all beats from the buffer without emitting any beat.
- **Offload bitmask:** `offload_flags[1:0]` uses OR-only semantics (`bit 0` = crypto policy tag, `bit 1` = anomaly policy tag, `2'b11` = both).

## 4. Storage Bit Budget (Calculated from RTL Geometry)

| Structure | Dimensions | Bits |
|---|---|---|
| `beat_mem` (`pkt_buffer_ctrl`) | `64 × 512` | 32,768 |
| `tcam_acl_lookup` (2 shadow sets) | `128 × (56 key + 56 mask + 1 vld + 2 op + 2 off)` | 14,976 |
| `desc_mem` (`netcore_x1_core`) | `16 × 135` | 2,160 |
| `cdc_async_fifo` | `16 × 126` | 2,016 |
| `crypto_policy_exact` | `16 × (32 + 16 + 1)` | 784 |
| `stage1` delay registers | `4 × 194` | 776 |
| `lpm_ipv4_lookup` | `16 × (32 + 6 + 8 + 1)` | 752 |
| `stage2` delay registers | `2 × 194` | 388 |

Actual Yosys 0.33 RTL check (`3,687` cells, `0` ROM bits, `$memrd=1`, `$memwr_v2=1`) and `synth_ecp5` (`LFE5U-85F`: `58,660` total cells, `24,648` `TRELLIS_FF`, `29,973` `LUT4`, `15` `DP16KD`) counts are recorded in [verification_report.md](file:///c:/Users/1com310568/Downloads/NetCore-X1/reports/verification_report.md).

## 5. Module Inventory

| File | Module | Domain | Notes |
|---|---|---|---|
| `rtl/netcore_pkg.vh` | macros | shared | `TCAM_*`, `LPM_*`, `CRYPTO_*`, `BUF_*`, `PHV_*` (194b), `DESC_*` (135b), `CMD_*` (126b) |
| `rtl/cdc_async_fifo.v` | `cdc_async_fifo` | `cfg_clk` → `clk` | 126-bit, depth 16, Gray-code pointers, 2-FF sync, async-read register array |
| `rtl/netcore_parser_512b.v` | `netcore_parser_512b` | `clk` | 288-bit header slice, contiguous `tkeep`, RFC 1812 IPv4 header checksum check, `IHL=5`, `totalLen>=20`, fragment offset check, VLAN/non-IPv4 drop |
| `rtl/tcam_acl_lookup.v` | `tcam_acl_lookup` | `clk` | 4×16 banked TCAM, 2 shadows, packed `valid_mem` reset, explicit balanced 3-stage tree priority encoder (`valid_o` 2 edges after sample edge) |
| `rtl/netcore_ma_stage1_acl.v` | `netcore_ma_stage1_acl` | `clk` | Delay-match (`TCAM_LATENCY = 4`), TTL <= 1 early drop, drop-lock, ACL OR-mask |
| `rtl/lpm_ipv4_lookup.v` | `lpm_ipv4_lookup` | `clk` | 16-entry flat-packed register LPM (parallel CIDR `e_mask[31-mb] = (e_plen > mb)`, 0 ROM bits), resettable `vld_mem`, lowest-index tie break |
| `rtl/netcore_ma_stage2_lpm.v` | `netcore_ma_stage2_lpm` | `clk` | Delay-match (`LPM_LATENCY = 1`), MAC swap, TTL-1, RFC 1624 incremental checksum, standalone `TTL <= 1` underflow guard, outputs compact `DESC_W` + Stage-3 key |
| `rtl/crypto_policy_exact.v` | `crypto_policy_exact` | `clk` | 16-entry flat-packed exact `{dst_ip, dport}` policy tag table, resettable `vld_mem`, gated by `lookup_l4_valid` |
| `rtl/pkt_buffer_ctrl.v` | `pkt_buffer_ctrl` | `clk` | Parameterized zero-copy synchronous-read 1W1R BRAM beat FIFO (`BEAT_ADDR_W=6`, `PTR_W=4`, `15 DP16KD` on ECP5-85F), `rd_data_q`, `rd_prefetched`, `rd_wr_hazard` protection, `beat_full` backpressure |
| `rtl/netcore_deparser_512b.v` | `netcore_deparser_512b` | `clk` | Reads beat 0 from buffer, patches DMAC/SMAC/TTL/csum via wire concat, emits payload beats or discards+frees on drop |
| `rtl/netcore_x1_core.v` | `netcore_x1_core` | `clk` | Single-pipe datapath, Stage-3 register, 16-deep descriptor FIFO |
| `rtl/netcore_x1_top.v` | `netcore_x1_top` | both | Wraps `cdc_async_fifo` + 126-bit command decoder (zero unused bits, explicit `valid` bit) + `netcore_x1_core` |

## 6. CDC Command Word (`CMD_W = 126` bits)

- `[125:124]` `kind`: `0` = TCAM write, `1` = shadow swap, `2` = LPM write, `3` = crypto write
- `[123]` `valid`: `1` = install/enable entry, `0` = delete/invalidate entry
- TCAM: `[122]` shadow, `[121:120]` bank, `[119:116]` entry, `[115:114]` op, `[113:112]` offload mask, `[111:56]` key, `[55:0]` mask
- LPM: `[122:91]` prefix, `[90:85]` plen, `[84:77]` egress, `[76:73]` index
- Crypto: `[122:91]` dst_ip, `[90:75]` dport, `[74:71]` index

## 7. Known Limitations

1. Store-and-forward buffer depth is `64` beats (`4,096 B`); a single frame exceeding `4,096 B` would stall `s_tready` waiting for commit (deadlock on jumbo frames > 4 KB without increasing `BEAT_ADDR_W` or adding cut-through/abort logic). Standard Ethernet frames up to 1,522 B (24 beats) fit comfortably.
2. Parser supports Ethernet + IPv4 (`IHL = 5`, no options, no VLAN). Non-initial IPv4 fragments (`fragOffset != 0`) clear `l4_valid` and `dport` so payload bytes are never misread as L4 ports.
3. `yosys synth_ecp5` (`LFE5U-85F`) passed (`24,648` FFs, `29,973` LUT4, `15 DP16KD`), but `nextpnr-ecp5 --out-of-context` routing stopped at `278k` iterations during a host restart; 250 MHz remains a design target, not a measured Fmax.
4. `p4/netcore_x1.p4` compiles cleanly with `p4c 1.2.5.20` (Docker `p4lang/p4c:latest`) and passes `11/11` BMv2 `simple_switch` packet-diff checks (`7` byte-exact forwards, `4` drops suppressed).
5. `cdc_async_fifo` uses asynchronous read (`mem[rd_bin]`), which synthesizes to flip-flops rather than Block RAM. For larger FIFO depths on FPGA, convert to synchronous read with registered output / FWFT skid logic. Analog CDC metastability MTBF is not formally modeled.
6. Interactive concept, n8n-style node graph, bitfield layouts, and verification demos are hosted locally in `web/` (`index.html`, `styles.css`, `app.js`).
