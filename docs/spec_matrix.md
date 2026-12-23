# NetCore-X1 — Traceability Matrix (Requirement ↔ P4 ↔ RTL ↔ Test)

## Functional requirements

| ID | Requirement | P4 (`netcore_x1.p4`) | RTL module | Test case(s) |
|---|---|---|---|---|
| R-PARSE-1 | 512-bit 1-cycle Eth+IPv4+L4 parse | `NetCoreParser` | `netcore_parser_512b.v` | tb_parser P1 |
| R-PARSE-2 | Truncated (<34B, <38B TCP/UDP) → safe drop, no hang | parser (BMv2 truncates similarly; RTL behavior is normative here) | `netcore_parser_512b.v` (parse_drop) | tb_parser P2/P3, top T9 |
| R-PARSE-3 | Non-IPv4/ICMP → cleared PHV, no stale | `parse_unsupported`, ICMP branch ports left 0 | `netcore_parser_512b.v` | tb_parser P4/P5, top T5 |
| R-PARSE-4 | Extract IPv4 hdrChecksum (bytes 24–25) | `hdr.ipv4.hdrChecksum` | parser → `PHV_CSUM` | tb_parser P1 |
| R-ACL-1 | Banked TCAM 8×512, lowest global index wins | `acl_filter` (ternary; RTL priority) | `tcam_acl_lookup.v` (3-level tree) | tb_tcam T3a/T3b |
| R-ACL-2 | ACL offload bitmask OR (anomaly bit1) | `acl_offload(mask)` | `netcore_ma_stage1_acl.v` | tb_stage1 S1, top T2 |
| R-ACL-3 | Early drop TTL≤1 beats ACL offload | ingress TTL check before `acl_filter` | stage1 | tb_stage1 S2, top T4 |
| R-LPM-1 | Longest-prefix match, egress select | `ipv4_lpm` | `lpm_ipv4_lookup.v` | tb_stage2 L1/L2 |
| R-LPM-2 | MAC swap, TTL-1, egress = LPM result | `ipv4_forward` | `netcore_ma_stage2_lpm.v` | tb_stage2 L1, top T1 |
| R-CSUM-1 | RFC 1624 incremental checksum | `rfc1624_update()` | stage2 `rfc1624()` | tb_stage2 L1/T8, top T1 |
| R-CRYPTO-1 | Exact-match dstIP+dport → OR bit0 | `inline_crypto_policy` / `crypto_offload` | `crypto_policy_exact.v` + top stage-3 apply | top T2b |
| R-FULL-1 | Full Inline: flags 11, stages independent | OR semantics in both actions | stage1 + top stage3 | top T11, tb_stage1 S1b |
| R-DROP-1 | Drop-lock invariant end-to-end | ingress drop paths + `mark_to_drop` | stage1/stage2/stage3/deparser | tb_stage1 S3, tb_stage2 L3, top T4/T10 |
| R-BUF-1 | Payload buffer + slot free-list reclaim on drop/pass | deparser (implicit) | `pkt_buffer_ctrl.v`, `netcore_deparser_512b.v` | top T4/T10/MB, (unit: FIFO behavior via top) |
| R-DEP-1 | Header patch (MAC/TTL/csum) + payload emit 512b | `NetCoreDeparser` | `netcore_deparser_512b.v` | top T1/MB |
| R-CDC-1 | Async FIFO 500 MHz ↔ 1 GHz, full/empty | — (control-plane transport) | `cdc_async_fifo.v` | tb_cdc C1–C6 |
| R-CDC-2 | Shadow-bank atomic swap, no mixed ruleset | — (rule versioning) | `tcam_acl_lookup.v` + top CDC decoder | tb_tcam T12, top T12 |
| R-DUAL-1 | Dual-pipe isolation | single P4 program ×2 ports (logical) | `netcore_x1_top.v` (2× single-pipe) | top T13 |
| R-B2B-1 | Back-to-back frames, no idle, no cross-frame leak | parser (stateless per packet) | parser + pipeline registers | tb_parser P6/P7, top T6/T7 |
| R-EGRESS-1 | No default forwarding (v1model egress_spec=0 trap) | `@default_only drop_packet`, explicit `mark_to_drop` | drop-lock + egress=0 defaults | top T5/T9/T10 (no leak beats) |

## v1 audit items → disposition

| # | v1 defect | fix | Verified by |
|---|---|---|---|
| 1 | Truncated frames could hang FSM | `parse_drop` on tlast beat-0 <34B / <38B; FSM stateless per beat-0 | tb_parser P2/P3 + recovery |
| 2 | Stale `phv_ip_*`/`phv_l4_*` on non-IPv4/ICMP | PHV built from all-zero each packet | tb_parser P4/P5/P7 |
| 3 | hdrChecksum not extracted | `PHV_CSUM` from wire bytes 24–25 | tb_parser P1 |
| 4 | Single `offload_profile` overwrites between stages | `offload_flags[1:0]` bitmask, OR-only | tb_stage1 S1b, top T11 |
| 5 | Downstream stages could resurrect dropped packets | Drop-lock in stage1/2/3 + deparser discard | tb_stage1 S3, tb_stage2 L3, top T4 |
| 6 | Implicit egress port 0 forwarding (BMv2) | Explicit `mark_to_drop()` default actions; RTL egress=0 on any drop | P4 review, top T5/T9/T10 |

## Source-document traceability (v1 `.docx`, 6 chapters → this repo)

Audit of `NetCore-X1_Chip_Design_Summary_Final.docx` performed before its
removal (owner request, 23 Dec 2026). Status codes: **IMP** = implemented &
verified here, **SUP** = superseded by the updated specification (delta in
`docs/architecture.md` §6), **OOS** = out of scope for the Phase 0–4
deliverables (future work, explicitly not claimed), **BG** = background /
educational content with no code deliverable.

### Document structure

| Docx part | Content | disposition |
|---|---|---|
| Cover / overview | v1 headline specs (1.6 Tbps, 810 ns, 1,230 ns, 5 nm+6 nm chiplet/UCIe, ≤75 W, PCIe Gen5 ×16), scope note that numbers are conceptual | **SUP** — all headline numbers replaced by targets (`architecture.md` §1/§6); "conceptual" caveat retained and strengthened |
| Ch. 1 | IC/ASIC design flow (6 steps), PPA, 3 starting paths (FPGA / open-source ASIC / commercial ASIC) | **BG** — process background; this repo executes step 2 (design entry + functional verification) only. Steps 3–6 SKIPPED (no EDA/PDK), see §Non-functional below |
| Ch. 2 | Chiplet architecture: 8 blocks, 3 bottleneck problems, 3 operating modes, PPA balance | Per-block table below |
| Ch. 3 | `netcore_x1.p4` (v1model): parser, `acl_filter` 4,096 ternary, `ipv4_lpm` 65,536, `inline_crypto_policy` 16,384 exact, control-plane rule examples, BMv2 run commands | **IMP (superseded semantics)** — `p4/netcore_x1.p4` keeps the 3-table structure but fixes the audited v1 defects (bitmask offload, explicit default drop, drop-lock). BMv2 compile/run **SKIPPED** (tools absent); rule examples remapped in `p4/rules_bmv2.txt` |
| Ch. 4 | P4→RTL mapping, 128b parser FSM, parallel-compare TCAM, Stage-1 delay-match, synthesis/STA advice (§4.4: tree encoder, CDC FIFO + shadow bank, RFC 1624, payload bypass with `pkt_ptr`) | **IMP** — §4.4 advice fully adopted: 3-level tree encoder, async FIFO + shadow swap, RFC 1624 stage 2, zero-copy buffer + `pkt_ptr` (beat 0 rides in PHV instead of the buffer — functionally equivalent, documented in `architecture.md` §3). 128b parser kept as reference file |
| Ch. 5 | `tb_netcore_x1.v` self-checking TB, scoreboard, cases T1–T7, Icarus/Verilator/GTKWave commands | **IMP (expanded)** — has 6 suites / 104 checks covering every v1 case plus T8–T13; mapping table below. Verilator/GTKWave runs SKIPPED (absent) |
| Ch. 6 | Roadmap: (1) Stage 2 LPM + RFC 1624, (2) packet buffer + deparser, (3) Count-Min Sketch in P4, (4) PCAP-to-RTL, (5) FPGA prototype | (1) **IMP**, (2) **IMP**, (3) **OOS**, (4) **OOS** (synthetic vectors instead), (5) **OOS** |

### Ch. 2 hardware blocks (8) →

| Docx block | status |
|---|---|
| `io_in` 112G PAM4 SerDes / ingress MAC, RS-FEC | **OOS** — Hard IP boundary; 512b AXI-Stream is the model interface (`architecture.md` §2) |
| `parser` P4 parser (IPv6/VXLAN/SRv6/QUIC/RoCEv2 → PHV), 2.4 Bpps | **IMP (subset)** — Eth/IPv4/L4 at 512b, 1 pkt/cycle beat-0 parse; extended protocols/VLAN/options are documented safe-drops, not parses |
| `pipeline` PISA match-action hybrid TCAM + SRAM hash, 1 pkt/clk | **IMP (TCAM part)** — banked TCAM + exact/LPM SRAM-behavioral tables; NAT/session hash tables **OOS** |
| `crypto` inline AES-GCM-256/ChaCha20 @ 800 Gbps | **OOS datapath / IMP policy** — exact-match policy sets offload bit0; cipher engine is Hard IP stub |
| `anomaly` Count-Min Sketch + INT8 micro-engine | **OOS datapath / IMP policy** — ACL offload bit1 only |
| `tm_buf` 64 MB VOQ + WFQ/ECN/PFC traffic manager | **IMP (buffer) / OOS (TM)** — payload buffer + free-list implemented at sim scale (48 MB is the target); WFQ/ECN/PFC not modeled |
| `deparser` reassembly + checksum + egress MAC | **IMP** — header patch + payload emit; checksum is RFC 1624 incremental (Ch. 4 §4.4 advice), egress MAC/SerDes is boundary |
| `control` RISC-V 8-core + PCIe DMA/RDMA | **IMP (transport) / OOS (compute)** — 500 MHz→1 GHz async FIFO + broadcast config decode + shadow swap implemented; CPU firmware, DMA/RDMA engines not modeled |

### Operating modes (docx Ch. 2) →

| Docx mode (latency) | equivalent |
|---|---|
| L3 Fast Forwarding — 810 ns | Fast L3, `offload_flags=00` (T1) |
| Encrypted IPsec/TLS tunnel — 1,230 ns | Crypto policy `01` (T2b); cipher datapath OOS |
| Inline DDoS & telemetry filter — 920 ns | Anomaly policy `10` (T2); CMS/INT8 engine OOS |
| (Full crypto + anomaly simultaneously — implied by separate blocks) | **New in:** Full Inline `11` (T11), impossible to express with v1 single `offload_profile` |

### Test-case mapping (docx Ch. 5 T1–T7 → suites driven)

Note: test IDs were redefined by the updated prompt; the mapping is by
*intent*, not by number.

| Docx case | Intent | coverage |
|---|---|---|
| T1 IPv4/TCP normal, TCAM miss → pass | Fast path | tb_parser P1; top T1 |
| T2 rule hit dport 80 → anomaly profile 2 | ACL offload | top T2 (flags `10`) |
| T3 UDP/53 priority conflict Rule0 wins → drop | TCAM priority + drop | tb_tcam T3a/T3b (priority); ACL DROP op in tb_stage1 S4 |
| T4 TTL=1 beats offload rule → drop | Early drop | tb_stage1 S2; top T4 |
| T5 ARP non-IPv4 → drop | Non-IP drop/clear | tb_parser P4; top T5 |
| T6 UDP 9999, 3-beat frame ending tlast → crypto profile 1 | Multi-beat + crypto bit | top MB (multi-beat) + T2b (crypto bit) |
| T7 ICMP back-to-back, dport cleared → pass | B2B + no stale | tb_parser P6/P7; top T6/T7 |
| — (not in docx) | RFC 1624 edges, truncated frames, LPM miss/drop-lock, CDC + shadow swap, dual-pipe isolation, backend/CRC edges | tb_stage2 T8, tb_parser P2/P3, top T9/T10, tb_cdc + top T12, top T13 (all additions) |

### Roadmap (docx Ch. 6) →

| # | Docx roadmap item | Status |
|---|---|---|
| 1 | Stage 2 `ipv4_lpm` + RFC 1624 (`+16'h0100` one's complement) | **Done** — `lpm_ipv4_lookup.v` + `netcore_ma_stage2_lpm.v`, verified vs full recompute incl. carry edges |
| 2 | Packet buffer controller + deparser (`pkt_ptr`, free-list SRAM, zero-copy) | **Done** — `pkt_buffer_ctrl.v` + `netcore_deparser_512b.v` |
| 3 | Count-Min Sketch in P4 data plane | **Not done (OOS)** — future work; anomaly is policy-bit only |
| 4 | PCAP-to-RTL verification (Scapy/Wireshark → TB vectors) | **Not done (OOS)** — synthetic frames via `scripts/gen_test_vectors.py`; Scapy absent on host |
| 5 | FPGA prototype (scaled 10/25 GbE, LUTRAM TCAM) | **Not done (OOS)** — no FPGA toolchain/board in scope |

Conclusion of audit: every docx item is accounted for as IMP, SUP, BG, or
explicitly-OOS future work. The two implemented roadmap items and all
§4.4 synthesis mitigations are in. Nothing in the document required a
deliverable that this repo silently dropped.

## Non-functional (conceptual targets — NOT verified in this repo)

| Item | Target (docs/architecture.md §1) | Verification status |
|---|---|---|
| 800 Gbps / SerDes / PCIe Gen6 | Silicon specs | SKIPPED — Hard IP, not modeled |
| 1.0 GHz timing closure | 5 nm STA | SKIPPED — no PDK/STA in environment |
| 48 MB SRAM synth | Power/area | SKIPPED — scaled behavioral memory only |
| 685–1,125 ns pin-to-pin | System budget | SKIPPED — RTL cycle counts reported instead |
| yosys latch/floating-port check | `hierarchy/proc/opt/check` | **PASS per-module** (8 modules; TCAM behavioral array exhausts Yosys `proc` memory at any scale — Hard macro, see report §3) |
| p4c + BMv2 packet diff | `p4c --target bmv2 --arch v1model` | SKIPPED — no Windows build exists; needs WSL2/Docker + admin. `scripts/run_bmv2_check.py` prints exact commands |
| verilator lint | `verilator --lint-only -Wall` | **PASS, 0 warnings** (Verilator 5.055 via OSS CAD Suite; root-cause fixes, targeted pragmas only) |
