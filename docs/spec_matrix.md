# NetCore-X1 — Traceability Matrix

| ID | Requirement | P4 (`p4/netcore_x1.p4`) | RTL Module | Test Case(s) |
|---|---|---|---|---|
| R-PARSE-1 | Single-cycle Eth + IPv4 (`IHL=5`) + L4 dst port parse | `NetCoreParser` | `netcore_parser_512b.v` | `tb_parser` P1 |
| R-PARSE-2 | Truncated (`<34B`, `<14+totalLen`, `<38B` TCP/UDP) safe drop | Parser/ingress bounds | `netcore_parser_512b.v` | `tb_parser` P2/P3, `tb_top` T9 |
| R-PARSE-3 | Non-IPv4, VLAN `0x8100`, `IHL!=5`, `totalLen<20`, short non-last beat0, non-contiguous `tkeep` safe drop | `parse_unsupported`, `totalLen` check | `netcore_parser_512b.v` | `tb_parser` P4/P8/P9/P11/P12/P13, `tb_top` T5 |
| R-PARSE-4 | RFC 1812 IPv4 header checksum validation + extraction | `NetCoreVerifyChecksum` | `netcore_parser_512b.v` | `tb_parser` P1/P14, `tb_top` CSUM, BMv2 `T_bad_csum` |
| R-PARSE-5 | Non-initial IPv4 fragment (`fragOffset != 0`) clears L4 port | `parse_ipv4_l4` `select(fragOffset, protocol)` | `netcore_parser_512b.v` | `tb_parser` P10, `tb_top` FRAG |
| R-PARSE-6 | ICMP / back-to-back frames with zero stale metadata | `parse_icmp` leaves ports 0 | `netcore_parser_512b.v` | `tb_parser` P5/P6/P7, `tb_top` T6/T7 |
| R-ACL-1 | Banked TCAM 4×16, balanced 3-stage priority tree, lowest global index wins | `acl_filter` (`size = 64`) | `tcam_acl_lookup.v` | `tb_tcam` T3a/T3b/T3c/T3d, `tb_top` T11 |
| R-ACL-2 | Rule invalidation/deletion (`valid=0`) promotes lower priority | Control-plane table delete | `tcam_acl_lookup.v`, `lpm_ipv4_lookup.v`, `crypto_policy_exact.v` | `tb_tcam` T3e, `tb_stage2` L5, `tb_top` CDC1 |
| R-ACL-3 | ACL offload tag bitmask OR (`bit 1`) | `acl_offload(mask)` | `netcore_ma_stage1_acl.v` | `tb_stage1` S1/S1b, `tb_top` T2/T11 |
| R-ACL-4 | Early drop (`TTL <= 1`) beats ACL offload | Ingress TTL check | `netcore_ma_stage1_acl.v` | `tb_stage1` T4, `tb_top` T4 |
| R-LPM-1 | 16-entry longest-prefix match, lowest-index tie break | `ipv4_lpm` (`size = 16`) | `lpm_ipv4_lookup.v` | `tb_stage2` L1/L2/L5 |
| R-LPM-2 | MAC swap, `TTL-1`, RFC 1624 incremental checksum, standalone `TTL=0` guard | `ipv4_forward` / `rfc1624_update` | `netcore_ma_stage2_lpm.v` | `tb_stage2` L1/L4/T8, `tb_top` T1 |
| R-CRYPTO-1 | 16-entry exact `{dst_ip, dport}` policy tag (`bit 0`), gated by `l4_valid` | `inline_crypto_policy` (`size = 16`) | `crypto_policy_exact.v`, `netcore_x1_core.v` | `tb_top` T2b/T11/FRAG |
| R-DROP-1 | End-to-end drop-lock invariant | `drop_packet` + explicit `mark_to_drop` | stage1, stage2, stage3, deparser | `tb_stage1` S3/S4/S5, `tb_stage2` L3, `tb_top` T4/T5/T9/T10/CSUM |
| R-BUF-1 | True zero-copy sync-read BRAM buffer (64×512b = 4 KB, 15 `DP16KD`) + `beat_full` / `alloc_empty` backpressure | Deparser model | `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v` | `tb_top` T1/MTU/BP1/BP2/SAT1–SAT4, `formal_pkt_buffer` `d=20` |
| R-CDC-1 | 126-bit async FIFO (`cfg_clk` → `clk`), full/empty, wrap-around, Gray single-bit steps | Control-plane transport | `cdc_async_fifo.v` | `tb_cdc` C1–C6b, `formal_cdc_fifo` `d=20` |
| R-CDC-2 | Atomic shadow-bank swap via CDC | Rule versioning | `tcam_acl_lookup.v`, `netcore_x1_top.v` | `tb_tcam` T12, `tb_top` T12 |
| R-P4-1 | `p4c 1.2.5.20` compile + BMv2 `simple_switch` packet diff (`7` fwd, `4` drop) | `p4/netcore_x1.p4`, `p4/rules_bmv2.txt` | RTL parity | `scripts/run_bmv2_check.py` `11/11` PASS |
| R-FORMAL-1 | Bounded Model Checking (`yosys-smtbmc -s z3 --unroll`) | N/A | `pkt_buffer_ctrl`, `stage1`, `stage2`, `cdc_async_fifo` | `scripts/run_formal.py` `4/4` PASS |
| R-SYNTH-1 | Full ECP5-85F technology mapping (`24,648` FF, `29,973` LUT4, `15` `DP16KD`) | N/A | `netcore_x1_top` | `yosys synth_ecp5` PASS (`nextpnr` incomplete) |
| R-CODE-1 | Zero comments / docstrings / lint-off pragmas across all code files | Enforced | `scripts/check_no_comments.py` | 32 code files, 0 violations |

## Unimplemented / Removed Items (Not Claimed)

- Legacy broken `rtl/netcore_parser_128b.v` (deleted).
- Monolithic 5 nm die, 800 Gbps / 1.6 Tbps, dual 1.0 GHz pipes, 112G PAM4 SerDes, PCIe Gen5/Gen6 PHY, 48 MB/64 MB SRAM VOQ, 4K-entry 1 GHz hard TCAM, TDP/wattage, and ns pin-to-pin claims (removed).
- AES-GCM-256 / ChaCha20 cipher engines, Count-Min Sketch / INT8 anomaly engine, RISC-V cores, DMA/RDMA, WFQ/ECN/PFC, NAT/session tables, IPv6/VXLAN/VLAN parsing, completed `nextpnr-ecp5` routing / measured Fmax, analog CDC MTBF, and ASIC PDK flow (out of scope or incomplete).
