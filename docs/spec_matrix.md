# NetCore-X1 — Traceability Matrix (v8)

| ID | Requirement | P4 (`p4/netcore_x1.p4`) | RTL Module | Test Case(s) |
|---|---|---|---|---|
| R-PARSE-1 | 2-stage CSA beat-0 Eth + IPv4 (`IHL=5`) + L4 dst port parse (`lat=2`, shared `s_keep_cnt`, stage-1 length checks) | `NetCoreParser` | `netcore_parser_512b.v` | `tb_parser` P1/P6/P7, `formal_parser_512b` `d=4` |
| R-PARSE-2 | Truncated (`<34B`, `<14+totalLen`, `<38B` TCP/UDP; `+4B` VLAN) safe drop | Parser/ingress bounds | `netcore_parser_512b.v` | `tb_parser` P2/P3/P16, `tb_top` T9 |
| R-PARSE-3 | Non-IPv4, QinQ (`0x88A8`/nested `0x8100`), `IHL!=5`, `totalLen<20`, short non-last beat0, non-contiguous `tkeep` safe drop | `parse_unsupported`, `parse_vlan`, `totalLen` check | `netcore_parser_512b.v` | `tb_parser` P4/P9/P11/P12/P13/P15/P15b, `tb_top` T5/VLAN2, BMv2 `VLAN3/VLAN4/VLAN5` |
| R-VLAN-1 | Single-tag 802.1Q (`0x8100 → 0x0800`) `+4 B` parse, `TCI` preserved, `PHV_VLAN → DESC_VLAN`, `+4 B` TTL/csum patch | `vlan_t`, `parse_vlan`, `packet.emit(hdr.vlan)` | `netcore_parser_512b.v`, `netcore_ma_stage2_lpm.v`, `netcore_deparser_512b.v` | `tb_parser` P8, `tb_stage2` L6, `tb_top` VLAN1, BMv2 **`VLAN1/VLAN2`**, `formal_stage2_lpm` |
| R-PARSE-4 | RFC 1812 IPv4 checksum (`3:2` CSA + single-fold `== 17'h0FFFF` ≡ `fold2`) | `NetCoreVerifyChecksum` | `netcore_parser_512b.v` | `tb_parser` P1/P14, `formal_parser_512b` `d=4`, `tb_top` CSUM, BMv2 `T_bad_csum` |
| R-PARSE-5 | Non-initial IPv4 fragment (`fragOffset != 0`) clears L4 port | `parse_ipv4_l4` `select(fragOffset, protocol)` | `netcore_parser_512b.v` | `tb_parser` P10, `tb_top` FRAG, BMv2 `T_ipv4_frag` |
| R-PARSE-6 | ICMP / back-to-back frames with zero stale metadata | `parse_icmp` leaves ports 0 | `netcore_parser_512b.v` | `tb_parser` P5/P6/P7, `tb_top` T6/T7, BMv2 `T_icmp` |
| R-ACL-1 | Banked TCAM `4×16`, per-bank `(* keep = 1 *) always` `s0` key/valid/shadow regs + balanced 3-stage priority tree (`TCAM_LATENCY=5`), lowest global index wins | `acl_filter` (`size = 64`) | `tcam_acl_lookup.v` | `tb_tcam` T3a/T3b/T3c/T3d, `tb_top` T11 |
| R-ACL-2 | Rule invalidation/deletion (`valid=0`) promotes lower priority | Control-plane table delete | `tcam_acl_lookup.v`, `lpm_ipv4_lookup.v`, `crypto_policy_exact.v` | `tb_tcam` T3e, `tb_stage2` L5, `tb_top` CDC1 |
| R-ACL-3 | ACL offload tag bitmask OR (`bit 1`) | `acl_offload(mask)` | `netcore_ma_stage1_acl.v` | `tb_stage1` S1/S1b, `tb_top` T2/T11, BMv2 `T2/T11/VLAN2` |
| R-ACL-4 | Early drop (`TTL <= 1`) beats ACL offload | Ingress TTL check | `netcore_ma_stage1_acl.v` | `tb_stage1` T4, `tb_top` T4, BMv2 `T4_ttl1_drop` |
| R-LPM-1 | 16-entry 3-stage pipelined LPM (`LPM_LATENCY=3`), barrel-shift mask, atomic Stage-0 snapshot, `PHV_PIPE_W=187` | `ipv4_lpm` (`size = 16`) | `lpm_ipv4_lookup.v`, `netcore_ma_stage1_acl.v` | `tb_stage2` L1/L2/L5/L6, `formal_lpm_mask` `d=7`, `tb_top` T1 (`17` cyc) |
| R-LPM-2 | MAC swap, `TTL-1`, parallel 8-bit RFC 1624 incremental checksum (`13 CCU2C`), standalone `TTL=0` guard | `ipv4_forward` / `rfc1624_update` | `netcore_ma_stage2_lpm.v` | `tb_stage2` L1/L4/T8, `formal_stage2_lpm` `d=8`, `tb_top` T1/VLAN1 |
| R-CRYPTO-1 | 16-entry exact `{dst_ip, dport}` policy tag (`bit 0`), gated by `l4_valid`, `0` CCU2C | `inline_crypto_policy` (`size = 16`) | `crypto_policy_exact.v`, `netcore_x1_core.v` | `tb_top` T2b/T11/FRAG, BMv2 `T2b/T11/VLAN2` |
| R-DROP-1 | End-to-end drop-lock invariant | `drop_packet` + explicit `mark_to_drop` | stage1, stage2, stage3, deparser | `tb_stage1` S3/S4/S5, `tb_stage2` L3, `tb_top` T4/T5/T9/T10/CSUM/VLAN2 |
| R-BUF-1 | Zero-copy sync-read BRAM buffer (`256×512b = 16 KB`, `15 DP16KD`) + FWFT DPRAM `desc_mem` (`34 DPR16X4` + `136b` `desc_head_q`) | Deparser model | `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v` | `tb_top` T1/MTU/BP1/BP2/SAT1–SAT4/JUMBO_9K, `formal_pkt_buffer` `d=20` |
| R-ABORT-1 | `s_tuser` MAC error & oversize `>16,384 B` zero-deadlock abort drain + `16,384 B` exact boundary pass | N/A | `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v`, `netcore_x1_core.v` | `tb_top` TUSER1/TUSER2/JUMBO1/JUMBO2, `formal_pkt_buffer` `d=20` |
| R-CSR-1 | `8×32b` telemetry CSR bank (`RX`, `TX`, `DROP`, `ABORT`, `BP`, `TCAM_HITS`, `CDC_CMDS`, `STATUS`) + `csr_clr` | N/A | `netcore_pkg.vh`, `netcore_x1_core.v`, `netcore_x1_top.v` | `tb_top` CSR1–CSR4 |
| R-RST-1 | Dual 2-FF async-assert / sync-deassert reset synchronizers (`clk` & `cfg_clk`) | N/A | `rst_sync.v`, `netcore_x1_top.v` | `formal_rst_sync` `d=12`, `tb_top` |
| R-CDC-1 | Sync-read SDP RAM (`32 DPR16X4`) + FWFT `126b` async FIFO (`16+1=17` depth) + split per-table cmd regs | Control-plane transport | `cdc_async_fifo.v`, `netcore_x1_top.v` | `tb_cdc` C1–C6b, `formal_cdc_fifo` `d=20` |
| R-CDC-2 | Atomic shadow-bank swap via CDC | Rule versioning | `tcam_acl_lookup.v`, `netcore_x1_top.v` | `tb_tcam` T12, `tb_top` T12 |
| R-P4-1 | `p4c 1.2.5.20` compile + BMv2 `simple_switch 1.15.9` packet diff (`9` fwd, `7` drop incl. `802.1Q`/QinQ) | `p4/netcore_x1.p4`, `p4/rules_bmv2.txt` | RTL parity | Docker `p4lang/p4c:latest`: **`16/16` PASS (`errors=0`)** |
| R-FORMAL-1 | Bounded Model Checking (`yosys-smtbmc -s z3 --unroll`) | N/A | `lpm_mask`, `parser_512b`, `pkt_buffer_ctrl`, `stage1`, `stage2`, `cdc_async_fifo`, `rst_sync` | `scripts/run_formal.py` **`7/7` PASS** |
| R-SYNTH-1 | ECP5-85F tech map + LSR dedup + `nextpnr-ecp5 0.6` (`router2`, `seed=3`, `alpha=0.25`) + `ecppack` `.bit` | N/A | `netcore_x1_top`, `fpga/ecp5_timing_wrap.v` | `17,941` LUT4, `22,777` FF, `487` CCU2C, `66` DPR16X4, **`clk 55.73` / `cfg 150.69 MHz` (PASS)**, `755 KB .bit` |
| R-ASIC-1 | LibreLane v2.4.2 SKY130A RTL→GDSII (macro-free blocks, `v5_sky130`) | N/A | `asic/sky130/netcore_parser_512b/`, `asic/sky130/lpm_ipv4_lookup/` | `11.2 MB` (`0/0` ant) & `20.4 MB` (`2/2` ant) `.gds`, `0` DRC, `0` LVS, `0` setup/hold vio `@50 MHz` |
| R-FLOW-1 | Closed-loop state tracking (`format_version: "1.5"`) + relative RTL filelist | N/A | `design_state.json`, `rtl/filelist.f` | Adapted from MIT `hdl-tools/digital-chip-design-agents` |
| R-CODE-1 | Zero comments / docstrings / lint-off pragmas across all code files | Enforced | `scripts/check_no_comments.py` | `40` code files, `0` violations |

## Unimplemented / Removed Items (Not Claimed)

- Monolithic 5 nm die, 800 Gbps / 1.6 Tbps, dual 1.0 GHz pipes, 112G PAM4 SerDes, PCIe Gen5/Gen6 PHY, 48 MB/64 MB SRAM VOQ, 4K-entry 1 GHz hard TCAM, TDP/wattage, and ns pin-to-pin claims (removed).
- AES-GCM-256 / ChaCha20 cipher engines, Count-Min Sketch / INT8 anomaly engine, RISC-V cores, DMA/RDMA, WFQ/ECN/PFC, NAT/session tables, QinQ forwarding (`0x88A8` / nested `0x8100` are dropped safely), VLAN push/strip/rewrite, IPv6/VXLAN, `>16,384 B` forwarding (aborted cleanly), `250 MHz` timing closure (`55.73 MHz` post-route on ECP5-85F), `ULX3S-85F v8` routed `.bit` (`nextpnr-ecp5 0.6` hit `540s` timeout; `v6b` `.bit` remains last routed board build), full-chip `netcore_x1_top` flat SKY130A `.gds` (requires `16× sky130_sram_1kbyte_1rw1r_32x256_8` macros), `2` residual LPM antenna nets + post-GRT DRVs (`FR-V5-002`), analog CDC MTBF, and DFT scan/BIST.
