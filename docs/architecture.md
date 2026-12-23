# NetCore-X1 — Architecture (Architectural Target / Conceptual Budget)

> **Scope honesty:** Everything in §1 is the *conceptual engineering budget*
> for the silicon target. It is recorded here as design intent only.
> Nothing in this repository claims silicon timing closure, foundry sign-off,
> or that the behavioral RTL below would close timing at 1.0 GHz in a real
> 5 nm flow. Simulation in this repo proves *functional* behavior at code
> level only (see `reports/verification_report.md` for what was actually run).

## 1. Target specification (conceptual)

| Item | target |
|---|---|
| Process / packaging | Monolithic die, 5 nm (Chiplet/UCIe from v1 removed) |
| Network ports | 800 Gbps aggregate: 2× 400GbE or 1× 800GbE, via 8× 112G PAM4 SerDes |
| Host interface | PCIe Gen6 ×16 (~944 Gbps TLP, ~875–909 Gbps usable/direction); fallback Gen5 ×16 → single 400GbE |
| Internal data plane | **Dual-pipe: 2× 512-bit @ 1.0 GHz** = 1,024 Gbps raw, 2.00 Bpps |
| TCAM | 8 banks × 512 entries = 4,096 rules (416 Kbit), 3-level pipelined tree priority encoder |
| Packet buffer | 48 MB banked SRAM, VOQ. **Simulation models use scaled-down parameters** (`BEAT_DEPTH`, `PKT_SLOTS` in `pkt_buffer_ctrl`) |
| Inline crypto | 800 Gbps line rate (AES-GCM-256 / ChaCha20), clock/power gated when unused |
| Control plane | RISC-V 8-core @ 500 MHz → async-FIFO CDC → data plane @ 1.0 GHz; shadow-bank atomic rule swap |
| Power (conceptual) | ASIC ≈114 W worst-case, ≈75–95 W typical; card TDP ≤165 W (slot 75 W + 1× 8-pin AUX 150 W) |
| Pin-to-pin latency budget (conceptual) | Fast L3 ≈685 ns (700–850 ns range) · +Anomaly ≈745 ns · +Crypto ≈1,065 ns · Full Inline ≈1,125 ns |

The RTL pipeline latency (in clock cycles, measured in simulation) is a
**different quantity** from the pin-to-pin budget above: the budget includes
SerDes PCS/PMA, ingress/egress FIFOs, clock-domain crossings and the crypto
engine pipeline, none of which are modeled in this behavioral repo. Both
numbers are reported separately in the verification report.

## 2. Hard-IP boundary (licensed / foundry IP — behavioral stubs only here)

| Block | Status in this repo |
|---|---|
| 112G PAM4 SerDes (×8) | Not modeled. AXI-Stream 512-bit is the boundary. |
| PCIe Gen6 ×16 PHY + controller | Not modeled. |
| SRAM compiler macros (48 MB buffer, tables) | Behavioral memories with scaled parameters. |
| Hard TCAM macro (4,096 entries) | Behavioral compare arrays + pipelined priority tree (`tcam_acl_lookup.v`). |
| AES-GCM / ChaCha20 crypto engine | **Not implemented**: only the *policy* lookup that sets `offload_flags` bit 0 is modeled (`crypto_policy_exact.v`). |

## 3. Data-plane pipeline (per pipe, 512-bit @ 1 GHz target)

```
AXI-S in ─► Parser ─► TCAM ACL ─► Stage1 ACL ─► LPM ─► Stage2 LPM/CSUM ─► Crypto policy ─► Deparser ─► AXI-S out
 │ (3-cyc tree) │ (delay-match) │ (delay-match) (delay+OR apply) │
 └─ beat0+PHV ──────────────────────────────────────────────────────────────────────────────┘
 └─ beats 1..N ─► pkt_buffer_ctrl (beat FIFO + slot free-list) ─► deparser payload path
```

Cycle accounting (valid-pulse to valid-pulse, as implemented and measured):

| Stage | Cycles | Notes |
|---|---|---|
| Parser | +1 | Beat 0 registered → PHV. Eth+IPv4(IHL=5)+L4 ports in one cycle for frames ≤64 B beat 0. |
| TCAM tree | result at +3 | L1 group winners (+1) → L2 bank winners (+2) → L3 cross-bank + action read (+3). |
| Stage 1 | output at +4 | Delay-match tap aligns PHV with TCAM result; output register applies overlap. `TCAM_LATENCY=4`. |
| Stage 2 | output at +2 (from stage-1 out) | LPM result at +1, delay tap + output register. |
| Stage 3 | output at +2 (from stage-2 out) | Crypto exact-match result at +1; top-level delay/OR register. Sets bit 0 only if not dropped. |
| Deparser | accept +1 | Waits for buffer commit of the packet slot, then emits patched beat 0 + payload beats. |

`offload_flags[1:0]` is a **bitmask**: bit0 = Crypto (`2'b01`), bit1 = Anomaly
(`2'b10`), both = Full Inline (`2'b11`). Stage 1 ORs the TCAM action mask;
Stage 3 ORs bit 0. Neither stage ever overwrites the other's bits
(v1's single `offload_profile` could not express Full Inline).

**Drop-lock invariant:** once `drop=1` (parse error, TTL≤1, ACL DROP, LPM miss,
non-IPv4), every downstream stage preserves `drop=1`, forces `egress_port=0`,
does not set offload bits, and the deparser discards the packet (popping and
freeing its buffer slot) without emitting a single beat.

## 4. Clock domains & CDC

* Control plane 500 MHz writes 160-bit config commands into
 `cdc_async_fifo` (Gray-code pointers, 2-FF synchronizers both directions).
* Data plane 1.0 GHz reads commands, decodes them (TCAM write / shadow swap /
 LPM write / crypto write) and broadcasts to both pipes.
* TCAM rule updates target an explicit shadow set; `swap_req` flips
 `active_shadow` on one clock edge. In-flight lookups keep the shadow they
 captured at sampling, so a swap is atomic: no packet ever sees a
 half-old/half-new ruleset.

## 5. Assumptions & known limitations (explicit)

1. Frames: Ethernet + IPv4 with **IHL=5 only** (no options), **no VLAN**
 (0x8100 → safe drop). Multi-beat frames: header is taken from beat 0
 (64 B ≥ 38 B needed), payload beats pass through the buffer.
2. Parser does not implement a dynamic barrel shifter; beat-0 alignment is
 fixed. A frame whose header straddled a beat boundary (impossible for
 beat 0) is out of scope.
3. TCAM key = {dstIP, L4 dst port, IP proto} (56 b). Src-IP/flags/length
 matching would widen the key in a production macro.
4. LPM and crypto tables are behavioral (linear/exact arrays), sized for
 simulation (16 entries). The 65,536-entry LPM / larger crypto table of
 the silicon target is a trie/hash design not modeled here.
5. Buffer: 64 payload beats / 16 packet slots in simulation (48 MB in the
 silicon budget). Input backpressure: `s_tready` deasserts only when the
 slot free-list is empty.
6. Deparser AXI-Stream output is combinational from state registers;
 the sink must eventually assert `tready` (testbeds tie it high).
7. Crypto data-path transformation is out of scope (policy bit only, §2).
8. `netcore_parser_128b.v` is a legacy v1 reference (not instantiated);
 its dst-IP capture is partial by design — compare-only artifact.
9. All clocks in testbenches are scaled equivalents; only cycle counts and
 CDC behavior (not absolute ns) transfer to the silicon budget.
10. Out of scope (future roadmap inherited from the v1 document, not
 implemented here): Count-Min Sketch / INT8 anomaly micro-engine datapath
 (only its policy bit is modeled), traffic-manager WFQ/ECN/PFC, NAT/session
 hash tables, RISC-V CPU firmware, DMA/RDMA engine, PCAP-to-RTL replay,
 and FPGA prototype. See the traceability table in
 `docs/spec_matrix.md` (§ Source-document traceability) for the full
 disposition of every v1-document item.

## 6. v1 → current delta (source document vs. this repository)

The v1 design summary (`NetCore-X1_Chip_Design_Summary_Final.docx`, 6 chapters)
specified a chiplet part. The updated prompt superseded its headline numbers;
the table below is the authoritative delta. Numbers in the right column are
the targets used throughout this repo.

| Dimension | v1 (source document) | current (this repo) | Nature |
|---|---|---|---|
| Packaging | Compute die 5 nm + I/O chiplets 6 nm via UCIe | Monolithic 5 nm, no UCIe | Superseded |
| Aggregate bandwidth | 1.6 Tbps (2× 800GbE / 4× 400GbE) | 800 Gbps (2× 400GbE / 1× 800GbE) | Superseded |
| Host interface | PCIe Gen5 ×16, 512 Gbps host | PCIe Gen6 ×16 (~875–909 Gbps usable/dir.), Gen5 fallback | Superseded |
| Datapath width | AXI-Stream 128-bit, ~2.4 Bpps parser claim | Dual-pipe 2× 512-bit @ 1.0 GHz (1,024 Gbps, 2.00 Bpps) | Superseded + implemented at that width |
| Latency budget | 810 ns fast / 920 ns anomaly / 1,230 ns crypto (≤1.45 µs full) | ≈685 ns fast / ≈745 ns anomaly / ≈1,065 ns crypto / ≈1,125 ns full-inline | Superseded (conceptual) |
| TDP | ≤ 75 W | ASIC ~114 W worst / 75–95 W typical, card ≤165 W | Superseded (conceptual) |
| Packet buffer | 64 MB SRAM VOQ | 48 MB banked SRAM VOQ (scaled behavioral model) | Superseded size; function implemented |
| ACL TCAM | 4,096 rows, parallel compare in 1 cycle (v1 RTL) | 8×512 banked, 3-level pipelined tree encoder, shadow swap | Implemented beyond v1 (v1 §4.4 advice adopted) |
| Offload signaling | `offload_profile` single value (2 = anomaly, 1 = crypto) | `offload_flags[1:0]` bitmask, OR-only (Full Inline = `11`) | Corrected (audit item 4) |
| Stage 2 / buffer / deparser | Roadmap items (document Ch. 6, items 1–2) | Implemented: LPM + RFC 1624, pkt buffer + free-list, deparser | Roadmap completed |
| CMS anomaly datapath | Ch. 2 block + Ch. 6 roadmap item 3 | Policy bit only; engine out of scope | Future work |
| PCAP-to-RTL, FPGA prototype | Ch. 6 roadmap items 4–5 | Not implemented (synthetic Python vectors instead) | Future work |

## 7. Module inventory (interface, clock domain, latency)

| Module | Domain | Latency | Key interface notes |
|---|---|---|---|
| `netcore_parser_512b` | data | PHV at +1 cycle | 512b AXI-S in (byte0=MSB, `tkeep[63-i]`), beat-0 only; outputs packed PHV bus (`netcore_pkg.vh`) |
| `netcore_parser_128b` | data (reference) | multi-beat FSM | Legacy v1 artifact, not instantiated; compile-checked only |
| `tcam_acl_lookup` | data | result at +3 cycles | 56b key in; hit/op/offload/index (12b global) out; cfg write + `swap_req`; compare gated by `lookup_valid` |
| `netcore_ma_stage1_acl` | data | output at +4 cycles | Delay-match tap + early-drop/drop-lock + ACL OR-apply |
| `lpm_ipv4_lookup` | data | result at +1 cycle | IPv4 in → hit/egress; plen 0–32, longest wins |
| `netcore_ma_stage2_lpm` | data | output at +2 cycles from stage-1 out | MAC swap, TTL−1, RFC 1624, egress; drop-lock |
| `crypto_policy_exact` | data | result at +1 cycle | Exact {dstIP, dport} table (sim depth 16) |
| (Stage 3 apply) | data | output at +2 cycles from stage-2 out | Register in `netcore_x1_single_pipe`: ORs crypto bit0 if not dropped; descriptor skid FIFO feeds deparser |
| `pkt_buffer_ctrl` | data | combinational alloc/head | Beat FIFO (64 beats) + 16 slots, order queue, free-list stack, per-slot {beats, last_keep} |
| `netcore_deparser_512b` | data | accept +1, then per-beat | Patches beat 0 from PHV, streams payload beats or discards+frees on drop; `in_ready` handshake |
| `cdc_async_fifo` | 500 MHz → 1 GHz | sync lag only | 160-bit config words, depth 16, Gray pointers + 2-FF sync, full/empty |
| `netcore_x1_top` | both | 13 cycles measured end-to-end | One CDC FIFO decoded and broadcast to 2× single-pipe instances |

PHV packed-bus layout (offsets/widths) is defined once in
`rtl/netcore_pkg.vh` (`PHV_*` macros, total 801 bits including the raw
512-bit beat 0) and shared by P4-equivalent semantics, all stages and both
testbenches — there is no second, divergent PHV definition to drift.

## 8. Source document

`NetCore-X1_Chip_Design_Summary_Final.docx` (v1, 23 Dec 2026, 6 chapters)
was the read-only baseline for this work. After the completeness audit
recorded in `docs/spec_matrix.md` (§ Source-document traceability) and
`reports/verification_report.md` (§8), the file was removed from the
workspace at the owner's request: every chapter/block/test/roadmap item
is accounted for there as *implemented*, *superseded by*, or
*explicitly out of scope / future work*. The v1 headline numbers and
chapter structure are preserved in the §6 delta table above, so no
specification content is lost with the file. Note: the `.docx` was never
tracked by git, so its removal is not recoverable from version control.
