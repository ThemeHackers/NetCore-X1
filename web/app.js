const STAGE_W = 1680;
const STAGE_H = 700;
const NODE_W = 178;
const NODE_H = 84;

const MODULES = [
  { name: "netcore_parser_512b", badge: "2-stg · 0 ANT", kind: "ok", desc: "2-stage pipelined 320b parser, 3:2 CSA + 1-fold ==17'h0FFFF, 802.1Q +4B, shared s_keep_cnt. SKY130A .gds 0 DRC/LVS/ANT.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="6" y="14" width="60" height="30" stroke="currentColor" fill="none"/><text x="36" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">HDR 320b</text><path d="M66 29h24" stroke="currentColor"/><rect x="90" y="10" width="94" height="38" stroke="#c026d3" fill="none"/><text x="137" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">2-STG CSA</text><text x="137" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">1-fold · lat=2</text><path d="M184 29h24" stroke="currentColor"/><rect x="208" y="14" width="66" height="30" stroke="currentColor" fill="none"/><text x="241" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">PHV 195b</text></svg>' },
  { name: "tcam_acl_lookup", badge: "4×16 banked", kind: "ok", desc: "64 active rules × 2 shadows, balanced 3-stage priority tree, valid=0 delete, explicit for-loop vld_mem (3 CCU2C).", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="8" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="8" y="32" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="32" width="44" height="18" stroke="currentColor" fill="none"/><path d="M106 17h36M106 41h36M142 17v24M142 29h32" stroke="currentColor"/><rect x="174" y="16" width="42" height="26" stroke="#c026d3" fill="none"/><text x="195" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">L1-L3</text><path d="M216 29h20" stroke="currentColor"/><text x="256" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">idx[5:0]</text></svg>' },
  { name: "lpm_ipv4_lookup", badge: "3-stg · barrel", kind: "ok", desc: "16 unpacked entries, 3-stage pipelined tree, barrel-shift mask (−80 CCU2C, Z3 d=7), 0 DSP. SKY130A .gds 0 DRC/LVS (2 ANT).", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="48" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">16×CIDR</text><text x="48" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">0 DSP</text><path d="M86 29h36" stroke="currentColor"/><rect x="122" y="14" width="74" height="30" stroke="#c026d3" fill="none"/><text x="159" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">3-stg reg</text><path d="M196 29h22" stroke="currentColor"/><text x="246" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">egress[7:0]</text></svg>' },
  { name: "pkt_buffer_ctrl", badge: "16 KB · 15 BRAM", kind: "ok", desc: "Zero-copy 256×512b (16 KB, 9K jumbo) sync-read BRAM, 16 slots, commit_err/head_err, explicit slot loops.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="94" height="38" stroke="#c026d3" fill="none"/><text x="57" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">BRAM 256×512</text><text x="57" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">15 DP16KD</text><path d="M104 29h28" stroke="currentColor"/><rect x="132" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="170" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">16 KB 9K</text><text x="170" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">16 slots</text><path d="M208 29h24" stroke="currentColor"/><text x="255" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">rd_data_q</text></svg>' },
  { name: "rst_sync", badge: "2-FF sync", kind: "ok", desc: "Dual async-assert / sync-deassert reset synchronizers for clk and cfg_clk. Z3 BMC proved at d=12.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="16" y="14" width="60" height="30" stroke="currentColor" fill="none"/><text x="46" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">rst_n</text><path d="M76 29h26" stroke="currentColor"/><rect x="102" y="12" width="46" height="34" stroke="#c026d3" fill="none"/><text x="125" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">FF1</text><path d="M148 29h22" stroke="currentColor"/><rect x="170" y="12" width="46" height="34" stroke="#c026d3" fill="none"/><text x="193" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">FF2</text><path d="M216 29h24" stroke="currentColor"/><text x="258" y="33" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">sync</text></svg>' },
  { name: "netcore_ma_stage2_lpm", badge: "RFC 1624", kind: "ok", desc: "MAC swap, TTL-1, incremental checksum, LPM_LATENCY=3 align, packs DESC_VLAN into 136b descriptor.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="68" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">~(~HC + ~m + m\')</text><path d="M124 29h32" stroke="currentColor"/><rect x="156" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="212" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">DESC 136b + drop</text></svg>' },
  { name: "crypto_policy_exact", badge: "tag · 0 CCU2C", kind: "warn", desc: "16 unpacked exact {dst_ip, dport} entries with parallel |match_vec and 0 CCU2C. Steering tag bit only.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="16" y="12" width="100" height="34" stroke="currentColor" fill="none"/><text x="66" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">{ip, dport} × 16</text><path d="M116 29h38" stroke="currentColor"/><rect x="154" y="12" width="108" height="34" stroke="currentColor" stroke-dasharray="4 2" fill="none"/><text x="208" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">OR flags[0]</text></svg>' },
  { name: "cdc_async_fifo", badge: "32 DPR16X4", kind: "ok", desc: "FWFT sync-read SDP RAM (16+1 × 126b) + Gray 2-FF sync; cfg_clk 150.69 MHz (v8 PASS). Z3 d=20.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="10" width="72" height="38" stroke="currentColor" fill="none"/><text x="48" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">cfg_clk</text><path d="M84 29h18" stroke="currentColor"/><rect x="102" y="8" width="76" height="42" stroke="#c026d3" fill="none"/><text x="140" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">DPR16X4</text><text x="140" y="40" font-size="7.5" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">FWFT+Gray</text><path d="M178 29h18" stroke="currentColor"/><rect x="196" y="10" width="72" height="38" stroke="currentColor" fill="none"/><text x="232" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">clk</text></svg>' },
  { name: "netcore_deparser_512b", badge: "802.1Q +4B", kind: "ok", desc: "Dual wire-concat beat-0 patch (untagged or 802.1Q +4B preserving TCI), silent discard + abort_pulse.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="84" height="34" stroke="currentColor" fill="none"/><text x="54" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">beat0 BRAM</text><path d="M96 29h24" stroke="currentColor"/><rect x="120" y="12" width="66" height="34" stroke="currentColor" fill="none"/><text x="153" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">VLAN mux</text><path d="M186 29h24" stroke="currentColor"/><rect x="210" y="12" width="58" height="34" stroke="currentColor" fill="none"/><text x="239" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">AXI-S</text></svg>' },
  { name: "netcore_x1.p4", badge: "802.1Q · 16/16", kind: "ok", desc: "P4_16 v1model with single-tag 802.1Q parity (0x8100→0x0800, QinQ/VLAN-ARP drop); 16/16 BMv2 PASS via Docker p4lang/p4c:latest (9 byte-exact fwd, 7 drops, errors=0).", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="14" y="12" width="72" height="34" stroke="currentColor" fill="none"/><text x="50" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">p4c 1.2.5</text><path d="M86 29h28" stroke="currentColor"/><rect x="114" y="12" width="76" height="34" stroke="#c026d3" fill="none"/><text x="152" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">BMv2 16/16</text><path d="M190 29h28" stroke="currentColor"/><text x="244" y="33" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">802.1Q</text></svg>' }
];

const FPGA_METRICS = [
  { label: "LUT4", before: 52274, after: 17941, max: 83640, delta: "−65.7%" },
  { label: "TRELLIS_FF", before: 56383, after: 22777, max: 83640, delta: "−59.6%" },
  { label: "Total Cells", before: 113628, after: 44238, max: 120000, delta: "−61.1%" },
  { label: "CCU2C (carry)", before: 1838, after: 487, max: 1900, delta: "−73.5%" },
  { label: "DPR16X4", before: 0, after: 66, max: 208, delta: "+66 blocks (desc FIFO)" },
  { label: "Peak RAM (MB)", before: 4045.76, after: 794.21, max: 4500, delta: "−80.4%" }
];

const ROADMAP = [
  { n: 1, idea: "Flash v8 and soak bitstreams on a real ULX3S-85F", title: "Hardware bring-up (v8 + soak .bit)", phase: "NOW", kind: "ok", feasibility: "High", risk: "Board/USB/flash-tool issues; no automatic capture", verify: "Checklist Sections 1–8: PLL lock LED, heartbeat LED, UART SOAK rx=... line once/s, drop = crc + abort within in-flight tolerance" },
  { n: 2, idea: "CI regression gate", title: "Lint + formal + sim + vectors + P4 on every push", phase: "DONE (local) / RUN PENDING", kind: "ok", feasibility: "High", risk: "Hosted runner tool versions may change synthesis counts; P4 image is ~4.24 GB; P4 job not run locally (no Docker/p4c)", verify: "Workflow .github/workflows/ci.yml: check_no_comments, iverilog/verilator lint, run_formal.py 7/7, make sim 109/109, gen_test_vectors.py 9/9, run_bmv2_check.py; local dry run 2027-01-01 PASS for verify gates; break one check on GitHub to prove failure" },
  { n: 3, idea: "Close SKY130A FR-V5-002 + full-chip GDS", title: "2/2 LPM antenna to 0, DRVs, and 16× 1 KB SRAM macros", phase: "NEXT", kind: "warn", feasibility: "Medium", risk: "Macro wrapper needs 1-cycle SRAM; full-chip needs ≥32 GB RAM host; DRVs still non-zero", verify: "LibreLane metrics: antenna 0, DRC 0, LVS 0, OpenSTA WNS ≥ 0 @50 MHz, 0 DRVs; RTL/formal unchanged on default branch" },
  { n: 4, idea: "ECP5-85F headroom above 55.73 MHz", title: "Register-split u_tcam.l2_bank_hit → offload_o", phase: "NEXT", kind: "warn", feasibility: "Medium", risk: "Routing-dominated path (14.54 ns); +1 cycle T1 17→18, +FFs; gain not guaranteed", verify: "Update TCAM_LATENCY=6 across RTL/TB/formal, run sim + Z3 + synth + nextpnr-ecp5 at seed 1/2/3 and keep only measured PASS" },
  { n: 5, idea: "QinQ (double 802.1Q) forwarding", title: "S-tag + C-tag parse/patch with P4 parity", phase: "NEXT", kind: "warn", feasibility: "Medium", risk: "Wider PHV/DESC (~+34b each) and delay FFs (+238); parser/deparser timing risk", verify: "Parser/top VLAN2 tests at +8 B, drop rules for malformed tags, BMv2 byte-exact cases, parser formal, synth + STA" },
  { n: 6, idea: "L2 FCS-32 check at commit", title: "IEEE 802.3 CRC-32 over every beat before forward", phase: "LATER", kind: "warn", feasibility: "Medium", risk: "FCS is in last beat; new drop source in drop-lock; soak frames need FCS or config gate", verify: "Known CRC vectors (123456789 → 0xCBF43926), Scapy good/bad FCS, tb_top drop-lock, formal_pkt_buffer, synth + STA" },
  { n: 7, idea: "LPM table 16 → 32 entries", title: "Double LPM size and widen CMD index field", phase: "LATER", kind: "warn", feasibility: "Medium", risk: "≈+752 bits + tree; CMD index is 4b so CMD_W/CDC width changes", verify: "Update stage2/top tests, formal_lpm_mask, CMD decode, P4 ipv4_lpm size, Scapy vectors, synth + STA" },
  { n: 8, idea: "Profile 1-beat 64B throughput", title: "Explain 0.2484 pkt/cycle before promising line rate", phase: "LATER", kind: "warn", feasibility: "Unknown", risk: "Single 1W1R BRAM port and per-packet FSM; 50 MHz board clock caps 50 Mpps even with zero stalls", verify: "Add stall-cause counters to a testbench, rerun BENCH1–3, keep 109 checks passing and prove no STA regression" }
];

const SEARCH_INDEX = [
  { title: "Silicon Die X-Ray (Scroll Cutaway)", desc: "Scroll-animated package peel-away, 15 DP16KD BRAM, 2-stg CSA parser, shadow TCAM & GDS", href: "#chip-xray" },
  { title: "Concept & Engineering Philosophy", desc: "100GbE 148.81 Mpps math, split CMD + barrel LPM, design_state.json v1.5", href: "#concept" },
  { title: "Interactive n8n Node Graph", desc: "Draggable 16-node RTL workflow canvas incl. FWFT CDC & CSR bank", href: "#nodes" },
  { title: "Bitfield Layouts (PHV / DESC / CMD)", desc: "Exact offsets: PHV 195b, DESC 136b, CMD 126b from netcore_pkg.vh", href: "#deep-dive", tab: ["deepTabs", "bitfields"] },
  { title: "17-Cycle Pipeline Timing", desc: "Cycle-by-cycle valid alignment (2-stg parser, TCAM_LATENCY=5, 3-stg LPM)", href: "#deep-dive", tab: ["deepTabs", "timing"] },
  { title: "Clock Domains, FWFT CDC & rst_sync", desc: "32 DPR16X4 SDP RAM (cfg_clk 150.69 MHz v8), dual 2-FF rst_sync", href: "#deep-dive", tab: ["deepTabs", "cdc"] },
  { title: "External IP Boundary & Limits", desc: "CMAC/RS-FEC, PCIe DMA, 16 KB/9K jumbo, 55.73 MHz clk (v8 PASS)", href: "#deep-dive", tab: ["deepTabs", "boundary"] },
  { title: "Module Catalog Strip", desc: "10 featured RTL & P4_16 blocks with micro-diagrams", href: "#modules" },
  { title: "Packet Pipeline Simulator", desc: "Interactive sim incl. 802.1Q VLAN +4B, QinQ drop & >16 KB abort", href: "#simDemo" },
  { title: "RFC 1624 Checksum Calculator", desc: "T8 edges 0xFEFF, 0xFFFF, 0x0000 verified vs RFC 791", href: "#csumDemo" },
  { title: "ECP5-85F (.bit) & SKY130A (.gds)", desc: "8-stage evolution, 755 KB .bit, cfg 150.69 MHz, Parser 0 ANT .gds", href: "#fpga" },
  { title: "CDC Command Word Encoder", desc: "126-bit async FIFO format with explicit valid bit [123]", href: "#cdcDemo" },
  { title: "Current Proof Matrix (2026-12-30/31 v8)", desc: "109 sim checks, 7/7 Z3 BMC, .bit + ULX3S board/soak builds, SKY130A .gds", href: "#verification" },
  { title: "Evolution Table", desc: "3c41ec4 vs BRAM v1 through v6c, v7b and Hardened v8", href: "#verification", tab: ["verifyTabs", "old"] },
  { title: "BMv2 Packet-Level Trace", desc: "Docker p4lang/p4c:latest 16/16 PASS incl. 802.1Q VLAN and QinQ drops", href: "#verification", tab: ["verifyTabs", "bmv2"] },
  { title: "Not Implemented / Out of Scope", desc: "No 5 nm / 800G / SerDes / AES-GCM / CMS / full-chip SRAM .gds", href: "#verification", tab: ["verifyTabs", "oos"] },
  { title: "Development Roadmap & Ideas", desc: "Board bring-up, CI gate, SKY130A closure, ECP5 headroom, QinQ, FCS-32, LPM-32, throughput profiling", href: "#roadmap" },
  { title: "Roadmap Feasibility Table", desc: "Priority, feasibility, risks, and verification plan for 8 ideas (docs/roadmap.md)", href: "#roadmap" }
];

const NODE_ICONS = {
  io: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M5 12h14M13 6l6 6-6 6"/></svg>',
  pipe: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="5" width="18" height="14"/><path d="M9 5v14M15 5v14"/></svg>',
  table: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="3" width="18" height="18"/><path d="M3 9h18M3 15h18M10 3v18"/></svg>',
  bram: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><ellipse cx="12" cy="6" rx="8" ry="3"/><path d="M4 6v12c0 1.7 3.6 3 8 3s8-1.3 8-3V6"/><path d="M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3"/></svg>',
  cdc: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 3l4 4-4 4"/><path d="M3 7h18"/><path d="M7 21l-4-4 4-4"/><path d="M21 17H3"/></svg>'
};

const DEFAULT_NODES = [
  {
    id: "cfg_host", name: "Host / cfg_clk", sub: "150.69 MHz · rst_sync", cat: "cdc", icon: "cdc", domain: "cfg_clk", cyc: "async",
    x: 276, y: 60, file: "external → netcore_x1_top.v", storage: "2-FF rst_sync", proof: "150.69 MHz",
    desc: "External control-plane driver on cfg_clk pushes 126-bit install, delete (valid=0), or shadow-bank swap words into cdc_async_fifo. Protected by built-in rst_sync (STAGES=2).",
    ports: [["IN", "cdc_wr_en", "1b"], ["IN", "cdc_wr_data", "126b"], ["OUT", "cdc_wr_full", "1b"], ["IN", "cfg_rst_n", "1b"]],
    invariants: ["Wait while cdc_wr_full == 1", "Dual rst_sync async-assert/sync-deassert built in", "ECP5 post-route cfg_clk = 150.69 MHz (v8 PASS @50 MHz)"]
  },
  {
    id: "cdc_fifo", name: "cdc_async_fifo", sub: "FWFT · 32 DPR16X4", cat: "cdc", icon: "cdc", domain: "cfg_clk → clk", cyc: "FWFT 17×",
    x: 512, y: 60, file: "rtl/cdc_async_fifo.v", storage: "17×126b (LUT-RAM)", proof: "Z3 d=20 PASS",
    desc: "Dual-clock Gray-code FWFT asynchronous FIFO using sync-read SDP RAM (32 TRELLIS_DPR16X4) plus 1-word rd_data_q output register (effective depth 17). Eliminates v2's 2,016-FF .CE fanout.",
    ports: [["IN", "wr_en / wr_data", "126b"], ["OUT", "wr_full", "1b"], ["IN", "rd_en", "1b"], ["OUT", "rd_data / rd_empty", "126b"]],
    invariants: ["Single-bit Gray transition proved by Z3 BMC (d=20)", "tb_cdc C4/C5 verified FWFT depth 17 in order", "PASS @50 MHz on ECP5-85F (150.69 MHz v8)"]
  },
  {
    id: "cmd_dec", name: "CMD Decoder", sub: "kind[125:124] valid", cat: "cdc", icon: "cdc", domain: "clk", cyc: "+1 cyc",
    x: 748, y: 60, file: "rtl/netcore_x1_top.v", storage: "127 b reg", proof: "tb_top PASS",
    desc: "Latches one 126-bit word whenever !fifo_rd_empty && !cmd_pending. Decodes zero-waste union with explicit cmd_valid = cmd_reg[123] and pulses cfg_cmd_pulse into CSR counters.",
    ports: [["IN", "fifo_rd_data", "126b"], ["OUT", "cfg_tcam_we / swap", "1b"], ["OUT", "cfg_lpm_we / cry_we", "1b"], ["OUT", "cfg_cmd_pulse", "1b"]],
    invariants: ["0 unused bits in CMD_W = 126b", "kind: 0=TCAM, 1=SWAP, 2=LPM, 3=CRYPTO", "One-cycle strobe per decoded table command"]
  },
  {
    id: "csr_bank", name: "CSR Telemetry", sub: "8×32b counters", cat: "cdc", icon: "table", domain: "clk", cyc: "sync clr",
    x: 984, y: 60, file: "rtl/netcore_x1_core.v", storage: "224 b FF + status", proof: "CSR1–4 PASS",
    desc: "Read-only 8-register telemetry bank (csr_addr[2:0], csr_clr, csr_rdata[31:0]): RX_PKTS, TX_PKTS, DROP_PKTS, ABORT_PKTS, BP_CYCLES, TCAM_HITS, CDC_CMDS, and live STATUS word.",
    ports: [["IN", "csr_addr", "3b"], ["IN", "csr_clr", "1b"], ["OUT", "csr_rdata", "32b"]],
    invariants: ["csr_clr zeroes all 7 event counters synchronously", "STATUS exposes drain, offload, desc_cnt, shadow, empty/full", "Verified end-to-end by tb_top CSR1–CSR4"]
  },
  {
    id: "axis_in", name: "AXI-S Ingress", sub: "512b · s_tuser", cat: "io", icon: "io", domain: "clk", cyc: "t = 0",
    x: 40, y: 252, file: "rtl/netcore_x1_core.v", storage: "78 b state", proof: "9K/JUMBO",
    desc: "512-bit AXI-Stream boundary with s_tuser MAC error and >16,384 B oversize abort. Balanced 64-bit popcount tree computes in_keep_cnt; in_abort_drain sinks remaining beats with zero deadlock.",
    ports: [["IN", "s_tvalid / s_tlast", "1b"], ["IN", "s_tdata / s_tkeep", "512b / 64b"], ["IN", "s_tuser", "1b"], ["OUT", "s_tready", "1b"]],
    invariants: ["s_tready = drain ? 1 : (~beat_full & (~first | ~alloc_empty))", "Never depends combinationally on m_tready", "JUMBO_9K passes; JUMBO1 (262 beats / 16,768 B) aborts"]
  },
  {
    id: "parser", name: "netcore_parser", sub: "2-stg CSA · .gds", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+2 cyc",
    x: 276, y: 252, file: "rtl/netcore_parser_512b.v", storage: "p0 (238b) + PHV", proof: "29 PASS · Z3 d=4",
    desc: "2-stage pipelined beat-0 parser (320b slice, 802.1Q +4B, shared s_keep_cnt) using 3:2 CSA + single-fold ==17'h0FFFF check. Removed u_parser from ECP5 critical path and taped out to SKY130A .gds (0 DRC/LVS).",
    ports: [["IN", "s_hdr_data", "320b"], ["IN", "s_keep_cnt / tkeep", "7b / 64b"], ["IN", "s_pkt_ptr", "4b"], ["OUT", "phv_valid / phv", "195b"]],
    invariants: ["Single-tag 802.1Q sets PHV_VLAN=1; QinQ/0x88A8 drops", "Shifts len bounds: 18/14 L2, 38/34 IPv4, 42/38 L4", "Eliminated u_parser from ECP5 clk crit path (+42.0%)"]
  },
  {
    id: "tcam", name: "tcam_acl_lookup", sub: "4×16 · s0 dup", cat: "table", icon: "table", domain: "clk", cyc: "+5 cyc",
    x: 512, y: 252, file: "rtl/tcam_acl_lookup.v", storage: "14,976 b + 232 FF", proof: "11 checks PASS",
    desc: "4-bank × 16-entry register TCAM with 2 shadow sets (128 total rules). Per-bank (* keep = 1 *) always s0 key/valid/shadow regs feed a balanced 3-stage priority tree that outputs the lowest global matching index (TCAM_LATENCY = 5, T1 = 17 cycles).",
    ports: [["IN", "lookup_key", "56b"], ["IN", "cfg_we / swap_req", "1b"], ["OUT", "hit_o / valid_o", "1b"], ["OUT", "op / off / idx", "2b/2b/6b"]],
    invariants: ["Key = {dst_ip[31:0], dport[15:0], proto[7:0]}", "Packed valid_mem resets all 128 entries cleanly", "4 × 58 = 232 per-bank s0 FFs cut u_parser.phv fanout to 4"]
  },
  {
    id: "stage1", name: "ma_stage1_acl", sub: "Delay 5 · TTL<=1", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+5 cyc",
    x: 748, y: 252, file: "rtl/netcore_ma_stage1_acl.v", storage: "748 b delay", proof: "Z3 d=10 PASS",
    desc: "Matches TCAM latency (TCAM_LATENCY=5) via 4×187b (PHV_PIPE_W) delay shift registers. Enforces TTL<=1 early drop, drop-lock, and OR-only anomaly tag bit 1.",
    ports: [["IN", "in_phv", "187b"], ["IN", "tcam_hit / op / off", "1/2/2b"], ["OUT", "out_phv", "187b"]],
    invariants: ["TTL<=1 overrides ACL offload with drop=1", "parse_drop locks drop=1 and suppresses flags", "offload_flags uses OR-only accumulation"]
  },
  {
    id: "lpm", name: "lpm_ipv4_lookup", sub: "3-stg reg · lat=3", cat: "table", icon: "table", domain: "clk", cyc: "+3 cyc",
    x: 984, y: 252, file: "rtl/lpm_ipv4_lookup.v", storage: "1,445 b (incl. pipe)", proof: "11 checks PASS",
    desc: "16-entry unpacked register LPM pipelined into 3 registered stages (LPM_LATENCY=3) with atomic Stage-0 snapshot against concurrent cfg_we. Eliminated u_lpm completely from the ECP5 clk critical path.",
    ports: [["IN", "lookup_ip", "32b"], ["IN", "cfg_we / prefix / plen", "32/6b"], ["OUT", "hit_o / egress_o", "1/8b"]],
    invariants: ["0 ROM bits and 0 MULT18X18D on ECP5-85F", "Atomic Stage-0 snapshot isolates mid-flight cfg_we", "Eliminated u_lpm from post-route critical path"]
  },
  {
    id: "stage2", name: "ma_stage2_lpm", sub: "dly=3 · RFC 1624", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+4 cyc",
    x: 1220, y: 252, file: "rtl/netcore_ma_stage2_lpm.v", storage: "561 b delay", proof: "Z3 d=8 PASS",
    desc: "Aligns LPM_LATENCY=3 via 3×187b (PHV_PIPE_W) shift regs + output reg, swaps DMAC/SMAC, decrements TTL-1, updates IPv4 checksum via parallel 8-bit RFC 1624 increments (13 CCU2C), and packs PHV_VLAN into DESC_W=136.",
    ports: [["IN", "in_phv", "187b"], ["IN", "lpm_hit / egress", "1/8b"], ["OUT", "out_desc", "136b"], ["OUT", "out_ip/dport/l4v", "49b"]],
    invariants: ["DESC_VLAN[135] tracks single-tag 802.1Q passthrough", "LPM miss drops packet and zeroes egress", "Z3 BMC proved at depth=8 with LPM_LATENCY=3"]
  },
  {
    id: "crypto", name: "crypto_policy", sub: "16 exact unpacked", cat: "table", icon: "table", domain: "clk", cyc: "+1 cyc",
    x: 1456, y: 252, file: "rtl/crypto_policy_exact.v", storage: "784 b", proof: "tb_top PASS",
    desc: "16-entry unpacked exact {dst_ip, dport} policy table with parallel |match_vec. Gated by lookup_l4_valid so fragments never trigger tagging. Steering bit only — no cipher engine.",
    ports: [["IN", "lookup_ip / dport", "32/16b"], ["IN", "lookup_l4_valid", "1b"], ["OUT", "hit_o / valid_o", "1b"]],
    invariants: ["Sets policy tag bit 0 only (no AES-GCM/ChaCha20)", "Cleared on fragments (l4_valid == 0)", "Resettable vld_mem supports valid=0 delete"]
  },
  {
    id: "stage3", name: "Stage 3 Reg", sub: "OR offload[0]", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+2 cyc",
    x: 1456, y: 408, file: "rtl/netcore_x1_core.v", storage: "274 b reg", proof: "tb_top PASS",
    desc: "1-cycle delay alignment for crypto_policy_exact plus final drop-lock enforcement: zeroes egress_port on drop, otherwise ORs OFFLOAD_CRYPTO (2'b01) on hit.",
    ports: [["IN", "s2_desc", "136b"], ["IN", "cry_valid / cry_hit", "1b"], ["OUT", "s3_desc / s3_valid", "136b"]],
    invariants: ["Preserves anomaly bit 1 and DESC_VLAN[135]", "T11 hits both tables → offload_flags = 2'b11", "Drops never receive offload policy tags"]
  },
  {
    id: "desc_fifo", name: "desc_mem FIFO", sub: "FWFT · 34 DPR16X4", cat: "pipe", icon: "pipe", domain: "clk", cyc: "queue",
    x: 1220, y: 408, file: "rtl/netcore_x1_core.v", storage: "2,312 b (RAM+reg)", proof: "SAT1–SAT4 PASS",
    desc: "16-deep descriptor FIFO (v8): reset-free sync-read distributed RAM desc_mem (34 TRELLIS_DPR16X4) + 136b FWFT output register desc_head_q with empty bypass (T1 stays 17 cycles). Down 83.0% from the old 801b descriptor that duplicated beat 0.",
    ports: [["IN", "s3_desc / s3_valid", "136b"], ["IN", "dep_ready", "1b"], ["OUT", "desc_head_q", "136b"]],
    invariants: ["Cannot overflow: tied 1:1 to 16 buffer slots", "SAT3/SAT4 verified 12×24=288 beats (>256) clean", "No raw 512b payload stored inside"]
  },
  {
    id: "pkt_buf", name: "pkt_buffer_ctrl", sub: "256×512 · 15 DP16KD", cat: "bram", icon: "bram", domain: "clk", cyc: "BRAM 1W1R",
    x: 40, y: 554, file: "rtl/pkt_buffer_ctrl.v", storage: "131,072 b BRAM", proof: "Z3 d=20 · 9K",
    desc: "4× scaled zero-copy 16 KB (256×512b) store-and-forward buffer supporting 9,216 B jumbo frames while still fitting in exactly 15 DP16KD BRAM blocks on ECP5-85F (native 512×36b geometry).",
    ports: [["IN", "wr_en / commit_err", "512b / 1b"], ["OUT", "beat_full / alloc_empty", "1b"], ["OUT", "alloc_ptr / head_err", "4b / 1b"], ["OUT", "rd_data_q / rd_valid", "512b"]],
    invariants: ["Covers 9,216 B jumbo (144 beats) & 16,384 B exact", "commit_err/head_err verified by Z3 BMC d=20", "+0 extra DP16KD vs 4 KB v2 (still 15 blocks)"]
  },
  {
    id: "deparser", name: "deparser_512b", sub: "802.1Q +4B mux", cat: "pipe", icon: "pipe", domain: "clk", cyc: "17 cyc total",
    x: 1220, y: 554, file: "rtl/netcore_deparser_512b.v", storage: "FSM + 512b", proof: "VLAN1–2 PASS",
    desc: "Pops beat 0 in S_WAITBUF, selects patched_beat0_vlan_c (preserving 0x8100+TCI+0x0800, patching TTL/csum at +4B) or untagged wire concat, or silently discards on drop/head_err.",
    ports: [["IN", "in_desc / head_err", "136b / 1b"], ["IN", "buf_rd_data / valid", "512b"], ["OUT", "abort_pulse / free", "1b"], ["OUT", "m_tvalid / m_tdata", "512b"]],
    invariants: ["work_vlan switches TTL/csum offset +4B cleanly", "head_err discards silently & pulses abort_pulse", "S_FREE returns slot strictly once per packet"]
  },
  {
    id: "axis_out", name: "AXI-S Egress", sub: "512b patched out", cat: "io", icon: "io", domain: "clk", cyc: "exit",
    x: 1456, y: 554, file: "rtl/netcore_x1_core.v", storage: "0 b (port)", proof: "beats=748",
    desc: "512-bit AXI-Stream egress port connecting to external MAC/CMAC TX or host DMA. tb_netcore_x1_top verified 41 checks: beats=748, drops=9, aborts=3, tx_pkts=50.",
    ports: [["OUT", "m_tvalid / m_tlast", "1b"], ["OUT", "m_tdata / m_tkeep", "512b / 64b"], ["IN", "m_tready", "1b"]],
    invariants: ["T1 first-beat latency measured = 17 cycles", "JUMBO_9K (9,216 B) & JUMBO2 (16,384 B) byte-exact", "BP2 verified zero data loss when m_tready=0"]
  }
];

const EDGES = [
  { id: "e_cfg_cdc", from: "cfg_host", fp: "r", to: "cdc_fifo", tp: "l", layer: "cdc", label: "126b" },
  { id: "e_cdc_dec", from: "cdc_fifo", fp: "r", to: "cmd_dec", tp: "l", layer: "cdc", label: "FWFT" },
  { id: "e_dec_csr", from: "cmd_dec", fp: "r", to: "csr_bank", tp: "l", layer: "cdc", label: "csr/cnt" },
  { id: "e_dec_tcam", from: "cmd_dec", fp: "b", to: "tcam", tp: "t", layer: "cdc", label: "tcam/swap" },
  { id: "e_dec_lpm", from: "cmd_dec", fp: "b", to: "lpm", tp: "t", layer: "cdc", label: "lpm_we" },
  { id: "e_dec_cry", from: "cmd_dec", fp: "b", to: "crypto", tp: "t", layer: "cdc", label: "cry_we" },

  { id: "e_in_buf", from: "axis_in", fp: "b", to: "pkt_buf", tp: "t", layer: "bram", label: "wr 512b" },
  { id: "e_buf_bp", from: "pkt_buf", fp: "t", to: "axis_in", tp: "b", layer: "bp", label: "full/drain", offset: -36 },
  { id: "e_buf_ptr", from: "pkt_buf", fp: "r", to: "parser", tp: "b", layer: "bram", label: "ptr[3:0]" },
  { id: "e_buf_dep", from: "pkt_buf", fp: "r", to: "deparser", tp: "l", layer: "bram", label: "rd_data_q 512b" },

  { id: "e_in_par", from: "axis_in", fp: "r", to: "parser", tp: "l", layer: "data", label: "hdr 320b" },
  { id: "e_par_tcam", from: "parser", fp: "r", to: "tcam", tp: "l", layer: "meta", label: "key 56b" },
  { id: "e_tcam_s1", from: "tcam", fp: "r", to: "stage1", tp: "l", layer: "meta", label: "op/off" },
  { id: "e_par_s1", from: "parser", fp: "t", to: "stage1", tp: "t", layer: "meta", label: "PHV 195b", arc: -56 },
  { id: "e_s1_lpm", from: "stage1", fp: "r", to: "lpm", tp: "l", layer: "meta", label: "dst_ip" },
  { id: "e_lpm_s2", from: "lpm", fp: "r", to: "stage2", tp: "l", layer: "meta", label: "egress" },
  { id: "e_s2_cry", from: "stage2", fp: "r", to: "crypto", tp: "l", layer: "meta", label: "ip/port/l4v" },
  { id: "e_cry_s3", from: "crypto", fp: "b", to: "stage3", tp: "t", layer: "meta", label: "cry_hit" },
  { id: "e_s2_s3", from: "stage2", fp: "b", to: "stage3", tp: "l", layer: "meta", label: "DESC 136b" },
  { id: "e_s3_fifo", from: "stage3", fp: "l", to: "desc_fifo", tp: "r", layer: "meta", label: "136b" },
  { id: "e_fifo_dep", from: "desc_fifo", fp: "b", to: "deparser", tp: "t", layer: "meta", label: "in_desc" },
  { id: "e_dep_out", from: "deparser", fp: "r", to: "axis_out", tp: "l", layer: "data", label: "512b AXI-S" }
];

let nodeState = DEFAULT_NODES.map(n => ({ ...n }));
let selectedNodeId = "pkt_buf";
let activeLayer = "all";
let graphScale = 0.72;
let graphPanX = 12;
let graphPanY = 12;
let nodeLiveMap = {};
let activeEdgeIds = new Set();
let lastSimSnapshot = null;
let animRafId = null;

function ocAdd(a, b) {
  let s = (a & 0xFFFF) + (b & 0xFFFF);
  s = (s & 0xFFFF) + (s >> 16);
  s = (s & 0xFFFF) + (s >> 16);
  return s & 0xFFFF;
}

function rfc1624(hc, mOld, mNew) {
  let s = ocAdd((~hc) & 0xFFFF, (~mOld) & 0xFFFF);
  s = ocAdd(s, mNew);
  return (~s) & 0xFFFF;
}

function fullIpv4Csum(ipSrc, ipDst, ttl, proto, id, totlen, flagsFrag) {
  const words = [0x4500, totlen, id, flagsFrag, ((ttl & 0xFF) << 8) | (proto & 0xFF), 0, ipSrc >>> 16, ipSrc & 0xFFFF, ipDst >>> 16, ipDst & 0xFFFF];
  let s = 0;
  for (const w of words) s += w;
  while (s >> 16) s = (s & 0xFFFF) + (s >> 16);
  return (~s) & 0xFFFF;
}

function parseIpv4(str) {
  const parts = str.trim().split(".").map(Number);
  if (parts.length !== 4 || parts.some(n => !Number.isInteger(n) || n < 0 || n > 255)) return null;
  return (((parts[0] << 24) | (parts[1] << 16) | (parts[2] << 8) | parts[3]) >>> 0);
}

function hex4(v) {
  return "0x" + (v & 0xFFFF).toString(16).toUpperCase().padStart(4, "0");
}

function renderRoadmap() {
  const panel = document.getElementById("roadmapPanel");
  if (!panel) return;
  panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
    <thead><tr><th>#</th><th>Idea</th><th>Priority</th><th>Feasibility</th><th>Challenges &amp; Risks</th><th>Verification Plan</th></tr></thead>
    <tbody>
      ${ROADMAP.map(r => `<tr>
        <td class="mono">${r.n}</td>
        <td><strong>${r.title}</strong><br><span class="card-desc">${r.idea}</span></td>
        <td><span class="badge badge-${r.kind}">${r.phase}</span></td>
        <td class="mono">${r.feasibility}</td>
        <td>${r.risk}</td>
        <td>${r.verify}</td>
      </tr>`).join("")}
    </tbody></table></div>
    <p class="card-desc" style="margin-top:0.75rem;">Full text with math, file references, and explicit non-goals: <code>docs/roadmap.md</code>. Suggested order: Ideas 1 → 2 → 3a → 3b → 4 → 5 → 8, then 6 / 7 based on measured bottlenecks.</p>`;
}

function initMarquee() {
  const track = document.getElementById("moduleMarquee");
  const renderCard = m => `
    <article class="mod-card">
      <div class="mod-visual">${m.svg}</div>
      <div class="mod-meta">
        <span class="mod-title">${m.name}</span>
        <span class="badge ${m.kind === "ok" ? "badge-ok" : "badge-warn"}">${m.badge}</span>
      </div>
      <p class="mod-desc">${m.desc}</p>
    </article>`;
  track.innerHTML = MODULES.map(renderCard).join("") + MODULES.map(renderCard).join("");
}

function nodePortCoords(node, port) {
  if (port === "l") return { x: node.x, y: node.y + NODE_H / 2 };
  if (port === "r") return { x: node.x + NODE_W, y: node.y + NODE_H / 2 };
  if (port === "t") return { x: node.x + NODE_W / 2, y: node.y };
  return { x: node.x + NODE_W / 2, y: node.y + NODE_H };
}

function buildEdgePath(e) {
  const aNode = nodeState.find(n => n.id === e.from);
  const bNode = nodeState.find(n => n.id === e.to);
  if (!aNode || !bNode) return { d: "", mx: 0, my: 0 };
  const p1 = nodePortCoords(aNode, e.fp);
  const p2 = nodePortCoords(bNode, e.tp);
  const off = e.offset || 0;
  p1.x += off;
  p2.x += off;

  if (e.arc) {
    const cy = Math.min(p1.y, p2.y) + e.arc;
    const d = `M ${p1.x} ${p1.y} C ${p1.x} ${cy}, ${p2.x} ${cy}, ${p2.x} ${p2.y}`;
    return { d, mx: (p1.x + p2.x) / 2, my: cy * 0.75 + ((p1.y + p2.y) / 2) * 0.25 };
  }

  if (e.id === "e_buf_dep") {
    const d = `M ${p1.x} ${p1.y} C ${p1.x + 200} ${p1.y}, ${p2.x - 200} ${p2.y}, ${p2.x} ${p2.y}`;
    return { d, mx: (p1.x + p2.x) / 2, my: (p1.y + p2.y) / 2 };
  }

  if (e.id === "e_buf_ptr") {
    const d = `M ${p1.x} ${p1.y} C ${p1.x + 110} ${p1.y - 20}, ${p2.x} ${p2.y + 110}, ${p2.x} ${p2.y}`;
    return { d, mx: (p1.x + p2.x) / 2 + 12, my: (p1.y + p2.y) / 2 - 4 };
  }

  const dx = Math.abs(p2.x - p1.x);
  const dy = Math.abs(p2.y - p1.y);
  let c1x = p1.x, c1y = p1.y, c2x = p2.x, c2y = p2.y;
  const pull = Math.max(40, Math.min(110, Math.max(dx, dy) * 0.45));

  if (e.fp === "r") c1x += pull;
  else if (e.fp === "l") c1x -= pull;
  else if (e.fp === "b") c1y += pull;
  else if (e.fp === "t") c1y -= pull;

  if (e.tp === "l") c2x -= pull;
  else if (e.tp === "r") c2x += pull;
  else if (e.tp === "t") c2y -= pull;
  else if (e.tp === "b") c2y += pull;

  const d = `M ${p1.x} ${p1.y} C ${c1x} ${c1y}, ${c2x} ${c2y}, ${p2.x} ${p2.y}`;
  const mx = 0.125 * p1.x + 0.375 * c1x + 0.375 * c2x + 0.125 * p2.x;
  const my = 0.125 * p1.y + 0.375 * c1y + 0.375 * c2y + 0.125 * p2.y;
  return { d, mx, my };
}

function applyStageTransform() {
  const stage = document.getElementById("flowStage");
  stage.style.transform = `translate3d(${graphPanX}px, ${graphPanY}px, 0) scale(${graphScale})`;
  document.getElementById("zoomReadout").textContent = Math.round(graphScale * 100) + "%";
}

function fitGraph() {
  const vp = document.getElementById("flowViewport");
  const vw = vp.clientWidth || 800;
  const vh = vp.clientHeight || 500;
  const padX = vw < 768 ? 10 : 20;
  const bottomReserve = vw < 768 ? 72 : 44;
  const topPad = 14;
  const availH = Math.max(160, vh - topPad - bottomReserve);
  const s = Math.max(0.18, Math.min(1.05, Math.min((vw - padX * 2) / STAGE_W, availH / STAGE_H)));
  graphScale = s;
  graphPanX = (vw - STAGE_W * s) / 2;
  graphPanY = topPad + (availH - STAGE_H * s) / 2;
  applyStageTransform();
}

function renderEdges() {
  const svg = document.getElementById("flowEdges");
  svg.innerHTML = EDGES.map(e => {
    const { d, mx, my } = buildEdgePath(e);
    const dim = activeLayer !== "all" && e.layer !== activeLayer;
    const active = activeEdgeIds.has(e.id);
    const cls = `flow-edge-path flow-edge-${e.layer}${dim ? " edge-dim" : ""}${active ? " edge-active" : ""}`;
    const lw = Math.max(36, e.label.length * 6.2 + 12);
    return `<g>
      <path id="edge_${e.id}" class="${cls}" d="${d}"/>
      <rect class="flow-edge-label-bg" x="${mx - lw / 2}" y="${my - 8}" width="${lw}" height="16" opacity="${dim ? 0.15 : 0.92}"/>
      <text class="flow-edge-label" x="${mx}" y="${my}" opacity="${dim ? 0.2 : 1}">${e.label}</text>
    </g>`;
  }).join("");
}

function nodeLayerMatch(id) {
  if (activeLayer === "all") return true;
  if (activeLayer === "cdc") return ["cfg_host", "cdc_fifo", "cmd_dec", "csr_bank", "tcam", "lpm", "crypto"].includes(id);
  if (activeLayer === "bram") return ["axis_in", "pkt_buf", "parser", "deparser", "axis_out"].includes(id);
  if (activeLayer === "data") return ["axis_in", "parser", "deparser", "axis_out", "pkt_buf"].includes(id);
  if (activeLayer === "meta") return ["parser", "tcam", "stage1", "lpm", "stage2", "crypto", "stage3", "desc_fifo", "deparser"].includes(id);
  return true;
}

function renderNodes() {
  const layer = document.getElementById("flowNodesLayer");
  layer.innerHTML = nodeState.map(n => {
    const live = nodeLiveMap[n.id] || { cls: "", badge: n.domain, detail: "idle" };
    const dim = !nodeLayerMatch(n.id);
    const sel = n.id === selectedNodeId;
    const badgeCls = live.cls === "state-pass" ? "st-pass" : live.cls === "state-tag" ? "st-tag" : live.cls === "state-drop" ? "st-drop" : live.cls === "state-bram" ? "st-bram" : "";
    return `<div class="n8n-node cat-${n.cat} ${live.cls}${sel ? " selected" : ""}${dim ? " node-dim" : ""}" data-node-id="${n.id}" style="left:${n.x}px;top:${n.y}px;">
      <span class="port-dot port-in"></span>
      <span class="port-dot port-out"></span>
      <span class="port-dot port-top"></span>
      <span class="port-dot port-bot"></span>
      <div class="node-stripe"></div>
      <div class="node-body">
        <div class="node-head">
          <div class="node-icon">${NODE_ICONS[n.icon]}</div>
          <div class="node-titles">
            <span class="node-name">${n.name}</span>
            <span class="node-sub">${n.sub}</span>
          </div>
        </div>
        <div class="node-foot">
          <span class="node-cyc">${n.cyc}</span>
          <span class="node-state ${badgeCls}">${live.badge}</span>
        </div>
      </div>
    </div>`;
  }).join("");

  const rail = document.getElementById("flowQuickRail");
  rail.innerHTML = nodeState.map(n => `<button type="button" class="rail-chip${n.id === selectedNodeId ? " active" : ""}" data-rail-id="${n.id}">${n.name}</button>`).join("");
}

function renderInspector() {
  const n = nodeState.find(item => item.id === selectedNodeId) || nodeState[0];
  const idx = nodeState.findIndex(item => item.id === n.id);
  const live = nodeLiveMap[n.id] || { cls: "", badge: "READY", detail: "Select a scenario or run a packet." };
  const stCls = live.cls === "state-pass" ? "badge-ok" : live.cls === "state-tag" ? "badge-warn" : live.cls === "state-drop" ? "badge-drop" : "";
  document.getElementById("nodeInspector").innerHTML = `
    <div class="insp-head">
      <div class="insp-top">
        <span class="insp-title">${n.name}</span>
        <span class="badge ${stCls}">${live.badge}</span>
      </div>
      <span class="insp-file">${n.file}</span>
    </div>
    <p class="insp-desc">${n.desc}</p>
    <div class="insp-live">
      <span class="insp-k">LIVE TRACE STATE</span>
      <span>${live.detail}</span>
    </div>
    <div class="insp-kv">
      <div class="insp-stat"><span class="insp-k">Clock Domain</span><span class="insp-v">${n.domain}</span></div>
      <div class="insp-stat"><span class="insp-k">Latency</span><span class="insp-v">${n.cyc}</span></div>
      <div class="insp-stat"><span class="insp-k">Storage</span><span class="insp-v">${n.storage}</span></div>
      <div class="insp-stat"><span class="insp-k">Verification</span><span class="insp-v">${n.proof}</span></div>
    </div>
    <span class="insp-sec-title">Key RTL Ports</span>
    <div class="insp-ports">
      ${n.ports.map(([dir, pname, w]) => `<div class="insp-port"><span><strong class="${dir === "IN" ? "insp-dir-in" : "insp-dir-out"}">${dir}</strong> ${pname}</span><span>${w}</span></div>`).join("")}
    </div>
    <span class="insp-sec-title">Invariants &amp; Notes</span>
    <ul class="insp-list">
      ${n.invariants.map(txt => `<li>${txt}</li>`).join("")}
    </ul>
    <div class="insp-nav">
      <button type="button" class="btn btn-secondary" id="inspPrevBtn">← Prev</button>
      <button type="button" class="btn btn-primary" id="inspNextBtn">Next →</button>
    </div>`;

  document.getElementById("inspPrevBtn").addEventListener("click", () => {
    selectedNodeId = nodeState[(idx - 1 + nodeState.length) % nodeState.length].id;
    renderNodes();
    renderInspector();
  });
  document.getElementById("inspNextBtn").addEventListener("click", () => {
    selectedNodeId = nodeState[(idx + 1) % nodeState.length].id;
    renderNodes();
    renderInspector();
  });
}

function stopPulseAnimation() {
  if (animRafId) {
    cancelAnimationFrame(animRafId);
    animRafId = null;
  }
  const pulses = document.getElementById("flowPulses");
  if (pulses) pulses.innerHTML = "";
}

function animateEdges(edgeList, colorHex) {
  stopPulseAnimation();
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const pulses = document.getElementById("flowPulses");
  const items = edgeList.map((id, i) => {
    const pathEl = document.getElementById("edge_" + id);
    if (!pathEl) return null;
    const len = pathEl.getTotalLength();
    const circle = document.createElementNS("http://www.w3.org/2000/svg", "circle");
    circle.setAttribute("r", "5.5");
    circle.setAttribute("fill", colorHex);
    circle.setAttribute("stroke", "#0c0a09");
    circle.setAttribute("stroke-width", "1.5");
    pulses.appendChild(circle);
    return { pathEl, len, circle, phase: (i * 0.17) % 1 };
  }).filter(Boolean);

  if (!items.length) return;
  let t0 = null;
  const step = ts => {
    if (t0 === null) t0 = ts;
    const elapsed = (ts - t0) / 1400;
    for (const it of items) {
      const p = (elapsed + it.phase) % 1;
      const pt = it.pathEl.getPointAtLength(p * it.len);
      it.circle.setAttribute("cx", pt.x.toFixed(1));
      it.circle.setAttribute("cy", pt.y.toFixed(1));
    }
    if (elapsed < 4.5) {
      animRafId = requestAnimationFrame(step);
    } else {
      stopPulseAnimation();
    }
  };
  animRafId = requestAnimationFrame(step);
}

function syncGraphFromSim(r) {
  lastSimSnapshot = r;
  const isAbort = r.decision === "ABORT";
  const isDrop = r.decision === "DROP" || isAbort;
  nodeLiveMap = {
    cfg_host: { cls: "", badge: "IDLE", detail: "No pending cfg write; active shadow unchanged (rst_sync OK)." },
    cdc_fifo: { cls: "", badge: "EMPTY", detail: "Gray rd/wr pointers aligned; 0 queued commands." },
    cmd_dec: { cls: "", badge: "IDLE", detail: "cmd_pending=0; monitoring fifo_rd_empty." },
    csr_bank: { cls: isAbort ? "state-drop" : (r.tcam_hit ? "state-tag" : "state-pass"), badge: isAbort ? "ABORT+1" : (isDrop ? "DROP+1" : "TX+1"), detail: isAbort ? "Increments RX_PKTS and ABORT_PKTS; STATUS shows drain transition." : (isDrop ? "Increments RX_PKTS and DROP_PKTS." : "Increments RX_PKTS, TX_PKTS" + (r.tcam_hit ? ", and TCAM_HITS." : ".")) },
    axis_in: { cls: isAbort ? "state-drop" : "state-pass", badge: isAbort ? "ABORT" : "ACCEPT", detail: isAbort ? (r.oversize ? "Oversize >16,384 B (beat 255 !tlast) → in_abort_drain=1, s_tready=1." : "s_tuser MAC error asserted → commit_err=1.") : `Beat 0 accepted (${r.etype}, IHL=${r.ihl}, TTL=${r.ttl_in})` },
    pkt_buf: { cls: isAbort ? "state-drop" : "state-bram", badge: isAbort ? "ERR TAG" : "ZERO-COPY", detail: isAbort ? "Slot committed with commit_err=1; deparser sees buf_head_err=1." : "Beat 0..N written to 256×512 BRAM (16 KB, 9K jumbo); ptr allocated to parser." },
    parser: { cls: r.parse_drop ? "state-drop" : "state-pass", badge: r.parse_drop ? "PDROP" : (r.is_vlan ? "802.1Q" : (r.l4_valid ? "L4 OK" : "L4=0")), detail: r.parse_drop ? "Header check failed (trunc / non-IPv4 / QinQ / bad csum)" : `Parsed ${r.is_vlan ? "VLAN+4B " : ""}dst=${r.dst_ip} dport=${r.l4_dport_effective} l4_valid=${r.l4_valid}` },
    tcam: { cls: r.tcam_hit && !r.parse_drop ? "state-tag" : (r.parse_drop ? "state-drop" : "state-pass"), badge: r.tcam_hit && !r.parse_drop ? `HIT #${r.tcam_idx}` : "MISS", detail: r.tcam_hit ? `Balanced 3-stage match idx=${r.tcam_idx} → OFFLOAD 2'b10` : "No active TCAM rule matched 56b key." },
    stage1: { cls: (r.parse_drop || r.ttl_in <= 1) ? "state-drop" : (r.tcam_hit ? "state-tag" : "state-pass"), badge: (r.parse_drop || r.ttl_in <= 1) ? "DROP" : (r.tcam_hit ? "OR 10" : "PASS"), detail: r.s1Reason },
    lpm: { cls: r.lpm_hit ? "state-pass" : "state-drop", badge: r.lpm_hit ? "/24 → p7" : "MISS", detail: r.lpm_hit ? "3-stg pipelined match 10.0.0.0/24 → egress_port = 7 (0 DSP)" : "No prefix matched destination IP." },
    stage2: { cls: isDrop ? "state-drop" : "state-pass", badge: isAbort ? "ABORT" : (isDrop ? "LOCK" : `TTL=${r.ttl_out}`), detail: isAbort ? "Forwarding suppressed by buf_head_err in deparser." : (isDrop ? `drop-lock active (${r.s2Reason})` : `MAC swap, TTL ${r.ttl_in}→${r.ttl_out}, csum ${r.ipv4_csum_out_rfc1624}${r.is_vlan ? ", VLAN=1" : ""}`) },
    crypto: { cls: r.cry_hit && !isDrop ? "state-tag" : (isDrop ? "state-drop" : "state-pass"), badge: r.cry_hit && !isDrop ? "TAG 01" : "MISS", detail: r.cry_hit ? (isDrop ? "Suppressed by drop/abort" : "Exact {dst_ip, dport} hit → OR bit 0") : (r.l4_valid ? "No exact crypto policy hit" : "Gated off (l4_valid=0)") },
    stage3: { cls: isDrop ? "state-drop" : (r.offload !== 0 ? "state-tag" : "state-pass"), badge: isAbort ? "ERR=1" : (isDrop ? "EGR=0" : r.offload_flags), detail: `Final descriptor offload_flags=${r.offload_flags}, egress=${r.egress_port}, vlan=${r.is_vlan ? 1 : 0}` },
    desc_fifo: { cls: isDrop ? "state-drop" : "state-pass", badge: "136b", detail: "1 descriptor queued matching 1 allocated BRAM slot." },
    deparser: { cls: isDrop ? "state-drop" : "state-pass", badge: isAbort ? "ABORT" : (isDrop ? "DISCARD" : (r.is_vlan ? "VLAN+4B" : "PATCH")), detail: isAbort ? "buf_head_err=1: discards all beats silently, pulses abort_pulse, frees slot." : (isDrop ? "Pops and frees all beats without emitting m_tvalid." : (r.is_vlan ? "Preserves 0x8100+TCI+0x0800; patches DMAC/SMAC & TTL/csum at +4B." : "Reads beat 0 from BRAM, wire-concats DMAC/SMAC/TTL/csum.")) },
    axis_out: { cls: isDrop ? "state-drop" : "state-pass", badge: isDrop ? "SUPPRESS" : `FWD p${r.egress_port}`, detail: isAbort ? "Frame aborted cleanly (m_tvalid stays 0; zero deadlock)." : (isDrop ? "Frame dropped silently (m_tvalid stays 0)." : `Emitted patched frame on egress_port=${r.egress_port} (17 cycles).`) }
  };

  activeEdgeIds = new Set(["e_in_buf", "e_buf_ptr", "e_in_par", "e_par_tcam", "e_tcam_s1", "e_par_s1", "e_s1_lpm", "e_lpm_s2", "e_s2_cry", "e_cry_s3", "e_s2_s3", "e_s3_fifo", "e_fifo_dep"]);
  if (isAbort) activeEdgeIds.add("e_buf_bp");
  if (r.decision === "FORWARD") {
    activeEdgeIds.add("e_buf_dep");
    activeEdgeIds.add("e_dep_out");
  }
  renderEdges();
  renderNodes();
  renderInspector();
}

function triggerCdcSwapView() {
  nodeLiveMap = {
    cfg_host: { cls: "state-cdc", badge: "WRITE", detail: "Writes 126'h1000... (kind=2'd1 SWAP) on cfg_clk (150.69 MHz)." },
    cdc_fifo: { cls: "state-cdc", badge: "FWFT RAM", detail: "32 DPR16X4 SDP RAM + 1-word rd_data_q; Gray pointer crosses cfg_clk → clk." },
    cmd_dec: { cls: "state-cdc", badge: "SWAP=1", detail: "Pulses dec_swap and cfg_cmd_pulse for 1 clk cycle." },
    csr_bank: { cls: "state-cdc", badge: "CMD+1", detail: "CSR_CDC_CMDS increments on cfg_cmd_pulse." },
    tcam: { cls: "state-cdc", badge: "FLIP BANK", detail: "active_shadow toggles atomically on single posedge clk." },
    lpm: { cls: "", badge: "UNCHANGED", detail: "Receives cfg_lpm_we on kind=2'd2 with valid[123] (atomic Stage-0 snap)." },
    crypto: { cls: "", badge: "UNCHANGED", detail: "Receives cfg_crypto_we on kind=2'd3 with valid[123]." }
  };
  activeEdgeIds = new Set(["e_cfg_cdc", "e_cdc_dec", "e_dec_csr", "e_dec_tcam", "e_dec_lpm", "e_dec_cry"]);
  selectedNodeId = "cdc_fifo";
  renderEdges();
  renderNodes();
  renderInspector();
  animateEdges(["e_cfg_cdc", "e_cdc_dec", "e_dec_tcam"], "#fbbf24");
}

function initNodeCanvasInteractions() {
  const vp = document.getElementById("flowViewport");
  const nodesLayer = document.getElementById("flowNodesLayer");
  let mode = null;
  let dragId = null;
  let startX = 0, startY = 0, origX = 0, origY = 0;
  let moved = false;

  vp.addEventListener("pointerdown", e => {
    const nodeEl = e.target.closest(".n8n-node");
    if (nodeEl) {
      mode = "node";
      dragId = nodeEl.dataset.nodeId;
      const n = nodeState.find(item => item.id === dragId);
      startX = e.clientX;
      startY = e.clientY;
      origX = n.x;
      origY = n.y;
      moved = false;
      nodeEl.classList.add("dragging");
      nodeEl.setPointerCapture(e.pointerId);
    } else {
      mode = "pan";
      startX = e.clientX;
      startY = e.clientY;
      origX = graphPanX;
      origY = graphPanY;
      vp.classList.add("panning");
      vp.setPointerCapture(e.pointerId);
    }
  });

  vp.addEventListener("pointermove", e => {
    if (!mode) return;
    const dx = e.clientX - startX;
    const dy = e.clientY - startY;
    if (Math.hypot(dx, dy) > 3) moved = true;
    if (mode === "pan") {
      graphPanX = origX + dx;
      graphPanY = origY + dy;
      applyStageTransform();
    } else if (mode === "node") {
      const n = nodeState.find(item => item.id === dragId);
      if (!n) return;
      n.x = Math.max(8, Math.min(STAGE_W - NODE_W - 8, Math.round(origX + dx / graphScale)));
      n.y = Math.max(8, Math.min(STAGE_H - NODE_H - 8, Math.round(origY + dy / graphScale)));
      const el = nodesLayer.querySelector(`[data-node-id="${dragId}"]`);
      if (el) {
        el.style.left = n.x + "px";
        el.style.top = n.y + "px";
      }
      renderEdges();
    }
  });

  const endDrag = e => {
    if (mode === "node") {
      const el = nodesLayer.querySelector(`[data-node-id="${dragId}"]`);
      if (el) el.classList.remove("dragging");
      if (!moved) {
        selectedNodeId = dragId;
        renderNodes();
        renderInspector();
      }
    } else if (mode === "pan") {
      vp.classList.remove("panning");
    }
    mode = null;
    dragId = null;
  };
  vp.addEventListener("pointerup", endDrag);
  vp.addEventListener("pointercancel", endDrag);

  document.getElementById("flowQuickRail").addEventListener("click", e => {
    const chip = e.target.closest("[data-rail-id]");
    if (!chip) return;
    selectedNodeId = chip.dataset.railId;
    const n = nodeState.find(item => item.id === selectedNodeId);
    renderNodes();
    renderInspector();
    const vw = vp.clientWidth;
    const vh = vp.clientHeight;
    if (n && vw < 768) {
      graphScale = Math.max(0.62, graphScale);
      graphPanX = vw / 2 - (n.x + NODE_W / 2) * graphScale;
      graphPanY = vh / 2 - (n.y + NODE_H / 2) * graphScale;
      applyStageTransform();
    }
  });

  document.getElementById("zoomInBtn").addEventListener("click", () => {
    graphScale = Math.min(1.4, graphScale + 0.12);
    applyStageTransform();
  });
  document.getElementById("zoomOutBtn").addEventListener("click", () => {
    graphScale = Math.max(0.18, graphScale - 0.12);
    applyStageTransform();
  });
  document.getElementById("fitGraphBtn").addEventListener("click", fitGraph);
  document.getElementById("resetLayoutBtn").addEventListener("click", () => {
    nodeState = DEFAULT_NODES.map(n => ({ ...n }));
    renderEdges();
    renderNodes();
    fitGraph();
  });

  document.getElementById("flowLayerFilters").addEventListener("click", e => {
    const chip = e.target.closest("[data-layer]");
    if (!chip) return;
    activeLayer = chip.dataset.layer;
    document.querySelectorAll("#flowLayerFilters .flow-chip").forEach(b => b.classList.toggle("active", b === chip));
    renderEdges();
    renderNodes();
  });

  document.querySelectorAll("[data-flow-preset]").forEach(btn => {
    btn.addEventListener("click", () => {
      document.querySelectorAll("[data-flow-preset]").forEach(b => b.classList.toggle("active", b === btn));
      const pKey = btn.dataset.flowPreset;
      if (pKey === "cdc") {
        triggerCdcSwapView();
      } else {
        const simBtn = document.querySelector(`#pktPresetTabs .tab-btn[data-preset="${pKey}"]`);
        if (simBtn) simBtn.click();
        const color = lastSimSnapshot?.decision !== "FORWARD" ? "#f87171" : (lastSimSnapshot?.offload ? "#fbbf24" : "#c026d3");
        animateEdges([...activeEdgeIds], color);
      }
    });
  });

  document.getElementById("flowPlayBtn").addEventListener("click", () => {
    const color = lastSimSnapshot?.decision !== "FORWARD" ? "#f87171" : (activeEdgeIds.has("e_cfg_cdc") ? "#fbbf24" : "#c026d3");
    animateEdges([...activeEdgeIds], color);
  });

  window.addEventListener("resize", fitGraph);
}

const PRESETS = {
  t1: { ip: "10.0.0.5", dport: 1234, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", nestedVlan: false, frag: false, badCsum: false, trunc: false, tuser: false, oversize: false },
  t11: { ip: "10.0.0.7", dport: 8080, proto: "6", ttl: 64, etype: "0x8100", ihl: "5", nestedVlan: false, frag: false, badCsum: false, trunc: false, tuser: false, oversize: false },
  t4: { ip: "10.0.0.1", dport: 80, proto: "6", ttl: 1, etype: "0x0800", ihl: "5", nestedVlan: false, frag: false, badCsum: false, trunc: false, tuser: false, oversize: false },
  frag: { ip: "10.0.0.7", dport: 8080, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", nestedVlan: false, frag: true, badCsum: false, trunc: false, tuser: false, oversize: false },
  abort: { ip: "10.0.0.5", dport: 1234, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", nestedVlan: false, frag: false, badCsum: false, trunc: false, tuser: false, oversize: true }
};

function runPipelineSim() {
  const ipStr = document.getElementById("simDstIp").value;
  const dstIp = parseIpv4(ipStr);
  const dport = Math.max(0, Math.min(65535, Number(document.getElementById("simDport").value) || 0));
  const proto = Number(document.getElementById("simProto").value);
  const ttl = Math.max(0, Math.min(255, Number(document.getElementById("simTtl").value) || 0));
  const etype = document.getElementById("simEtype").value;
  const ihl = Number(document.getElementById("simIhl").value);
  const nestedVlan = document.getElementById("simNestedVlan").checked;
  const frag = document.getElementById("simFrag").checked;
  const badCsum = document.getElementById("simBadCsum").checked;
  const trunc = document.getElementById("simTrunc").checked;
  const tuser = document.getElementById("simTuser").checked;
  const oversize = document.getElementById("simOversize").checked;

  const isAbort = tuser || oversize;
  const isVlan = etype === "0x8100" && !nestedVlan;
  const isIpv4 = (etype === "0x0800" || isVlan) && ihl === 5 && dstIp !== null;
  const flagsFrag = frag ? 0x00B9 : 0x4000;
  const srcIp = parseIpv4("10.0.0.1");
  const csumIn = isIpv4 ? (fullIpv4Csum(srcIp, dstIp, ttl, proto, 0x1234, 40, flagsFrag) ^ (badCsum ? 1 : 0)) : 0;
  const parseDrop = trunc || !isIpv4 || badCsum;
  const isTcpUdp = proto === 6 || proto === 17;
  const l4Valid = !parseDrop && isTcpUdp && !frag;
  const effDport = l4Valid ? dport : 0;

  let tcamHit = false;
  let tcamIdx = null;
  let tcamOff = 0;
  if (!parseDrop && proto === 6 && effDport === 80 && ipStr.trim() === "10.0.0.1") {
    tcamHit = true; tcamIdx = 0; tcamOff = 2;
  } else if (!parseDrop && proto === 6 && effDport === 8080 && ipStr.trim() === "10.0.0.7") {
    tcamHit = true; tcamIdx = 2; tcamOff = 2;
  }

  let drop = parseDrop;
  let offload = 0;
  let s1Reason = "pass";
  if (drop || ttl <= 1) {
    drop = true;
    s1Reason = parseDrop ? (nestedVlan && etype === "0x8100" ? "QinQ 0x8100→0x8100 drop" : (etype === "0x88A8" ? "S-TAG 0x88A8 drop" : "drop-lock")) : "early-drop (TTL<=1)";
  } else if (tcamHit) {
    offload |= tcamOff;
    s1Reason = "OR 0b10 (anomaly tag)";
  }

  const lpmHit = dstIp !== null && ((dstIp & 0xFFFFFF00) >>> 0) === ((parseIpv4("10.0.0.0") & 0xFFFFFF00) >>> 0);
  let egress = 0;
  let ttlOut = ttl;
  let csumOut = csumIn;
  let s2Reason = "drop-lock";
  if (!drop && lpmHit) {
    egress = 7;
    ttlOut = ttl - 1;
    csumOut = rfc1624(csumIn, (ttl << 8) | proto, (ttlOut << 8) | proto);
    s2Reason = "fwd port 7, TTL-1";
  } else {
    drop = true;
    s2Reason = parseDrop ? "drop-lock" : (!lpmHit ? "LPM miss drop" : "drop-lock");
  }

  let cryHit = false;
  if (!drop && l4Valid && ((ipStr.trim() === "10.0.0.1" && effDport === 443) || (ipStr.trim() === "10.0.0.7" && effDport === 8080))) {
    cryHit = true;
    offload |= 1;
  }

  const decision = isAbort ? "ABORT" : (drop ? "DROP" : "FORWARD");
  if (isAbort) {
    egress = 0;
    offload = 0;
  }
  const abortNote = oversize ? ">16,384 B drain" : "s_tuser error";

  const stages = [
    { name: "Ingress / Buf", cyc: "t=0", cls: isAbort ? "state-drop" : "state-pass", note: isAbort ? abortNote : "16 KB BRAM" },
    { name: "Parser 2-stg", cyc: "+2", cls: parseDrop ? "state-drop" : "state-pass", note: parseDrop ? "parse_drop" : (isVlan ? "802.1Q +4B" : (l4Valid ? "L4 valid" : "L4=0")) },
    { name: "TCAM 4×16", cyc: "+3", cls: tcamHit && !drop && !isAbort ? "state-tag" : (drop || isAbort ? "state-drop" : "state-pass"), note: tcamHit ? `idx=${tcamIdx}` : "miss" },
    { name: "Stage1 ACL", cyc: "+4", cls: (parseDrop || ttl <= 1) ? "state-drop" : (tcamHit ? "state-tag" : "state-pass"), note: s1Reason },
    { name: "LPM + S2", cyc: "+4", cls: drop || isAbort ? "state-drop" : "state-pass", note: isAbort ? "suppressed" : s2Reason },
    { name: "Deparser", cyc: "17 cyc", cls: drop || isAbort ? "state-drop" : "state-pass", note: isAbort ? "abort_pulse" : (drop ? "discard slot" : (isVlan ? `VLAN+4B p${egress}` : `emit p${egress}`)) }
  ];

  document.getElementById("pipeStrip").innerHTML = stages.map(s => `
    <div class="pipe-node ${s.cls}">
      <span class="pipe-name">${s.name}</span>
      <span class="pipe-cyc">${s.cyc} · ${s.note}</span>
    </div>`).join("");

  const flagsBin = offload.toString(2).padStart(2, "0");
  document.getElementById("simBadges").innerHTML = `
    <span class="badge ${decision === "FORWARD" ? "badge-ok" : "badge-drop"}">${decision}</span>
    <span class="badge">offload_flags = 2'b${flagsBin}</span>
    <span class="badge">egress_port = ${egress}</span>
    ${isVlan && !parseDrop ? '<span class="badge badge-warn">PHV_VLAN = 1 (+4 B)</span>' : ""}
    <span class="badge">${isAbort ? "CSR_ABORT_PKTS +1" : (drop ? "CSR_DROP_PKTS +1" : "latency = 17 cycles")}</span>`;

  const result = {
    decision,
    is_vlan: isVlan && !parseDrop,
    commit_err: isAbort,
    in_abort_drain: oversize,
    abort_pulse: isAbort,
    parse_drop: parseDrop,
    l4_valid: l4Valid,
    l4_dport_effective: effDport,
    tcam_hit: tcamHit,
    tcam_idx: tcamIdx,
    offload_flags: `2'b${flagsBin}`,
    egress_port: egress,
    ttl_in: ttl,
    ttl_out: isAbort ? ttl : ttlOut,
    ipv4_csum_in: hex4(csumIn),
    ipv4_csum_out_rfc1624: isAbort ? hex4(csumIn) : hex4(csumOut),
    patch_offset_bytes: isVlan ? "+4 (802.1Q TCI preserved)" : "0 (untagged)",
    mac_swapped: decision === "FORWARD"
  };
  document.getElementById("simOutput").textContent = JSON.stringify(result, null, 2);

  syncGraphFromSim({
    ...result,
    dst_ip: ipStr.trim(),
    etype,
    ihl,
    offload,
    lpm_hit: lpmHit,
    cry_hit: cryHit,
    tuser,
    oversize,
    s1Reason,
    s2Reason
  });
}

function renderDeepTab(key) {
  const panel = document.getElementById("deepPanel");
  if (key === "bitfields") {
    panel.innerHTML = `
      <div class="bf-block">
        <div class="bf-head">
          <strong class="card-title">PHV_W = 195 bits (PHV_PIPE_W = 187; was 801b, −75.7%)</strong>
          <span class="badge badge-ok">rtl/netcore_pkg.vh</span>
        </div>
        <div class="bf-bar">
          <div class="bf-seg bf-c5" style="flex:8"><strong>PROTO</strong><span>194:187</span></div>
          <div class="bf-seg bf-c4" style="flex:5"><strong>VLAN</strong><span>186</span></div>
          <div class="bf-seg bf-c1" style="flex:5"><strong>PTR</strong><span>185:182</span></div>
          <div class="bf-seg bf-c3" style="flex:8"><strong>EGR</strong><span>181:174</span></div>
          <div class="bf-seg bf-c4" style="flex:4"><strong>OFF</strong><span>173:172</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>DPORT</strong><span>171:156 (16b)</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>CSUM</strong><span>155:140 (16b)</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>TTL</strong><span>139:132</span></div>
          <div class="bf-seg bf-c1" style="flex:32"><strong>IP_DST</strong><span>131:100 (32b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>DMAC</strong><span>99:52 (48b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>SMAC</strong><span>51:4 (48b)</span></div>
          <div class="bf-seg bf-c4" style="flex:5"><strong>FLAGS</strong><span>3:0</span></div>
        </div>
        <p class="card-desc"><code>PROTO[194:187]</code> and <code>VLAN[186]</code> match v7b/v8 RTL; stage1/stage2 carry only <code>PHV_PIPE_W = 187</code> bits (<code>[186:0]</code>). <code>FLAGS[3:0]</code> = <code>{L4VALID[3], DROP[2], PDROP[1], ISIPV4[0]}</code>. Raw beat 0 and dead fields stay excluded.</p>
      </div>
      <div class="bf-block">
        <div class="bf-head">
          <strong class="card-title">DESC_W = 136 bits (was 801b, −83.0%)</strong>
          <span class="badge badge-ok">16-deep desc_mem</span>
        </div>
        <div class="bf-bar">
          <div class="bf-seg bf-c4" style="flex:5"><strong>VLAN</strong><span>135</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>CSUM</strong><span>134:119 (16b)</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>TTL</strong><span>118:111</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>SMAC</strong><span>110:63 (48b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>DMAC</strong><span>62:15 (48b)</span></div>
          <div class="bf-seg bf-c1" style="flex:5"><strong>PTR</strong><span>14:11</span></div>
          <div class="bf-seg bf-c4" style="flex:8"><strong>EGRESS</strong><span>10:3 (8b)</span></div>
          <div class="bf-seg bf-c1" style="flex:4"><strong>O/D</strong><span>2:0</span></div>
        </div>
        <p class="card-desc"><code>DESC_VLAN[135]</code> switches deparser patching offset by <code>+4 B</code> (preserving <code>0x8100+TCI+0x0800</code>). <code>O/D[2:0]</code> = <code>{OFFLOAD[2:1], DROP[0]}</code>.</p>
      </div>
      <div class="bf-block">
        <div class="bf-head">
          <strong class="card-title">CMD_W = 126 bits (0 unused bits)</strong>
          <span class="badge badge-warn">cfg_clk → clk</span>
        </div>
        <div class="data-table-wrap"><table class="data-table">
          <thead><tr><th>Command Kind</th><th>[125:124]</th><th>[123]</th><th>Payload Union [122:0]</th></tr></thead>
          <tbody>
            <tr><td class="mono">TCAM Write</td><td class="mono">2'd0</td><td class="mono">valid</td><td class="mono">sh[122] bank[121:120] entry[119:116] op[115:114] off[113:112] key[111:56] mask[55:0]</td></tr>
            <tr><td class="mono">Shadow Swap</td><td class="mono">2'd1</td><td class="mono">—</td><td class="mono">Flips active_shadow atomically on single clk edge</td></tr>
            <tr><td class="mono">LPM Write</td><td class="mono">2'd2</td><td class="mono">valid</td><td class="mono">prefix[122:91] plen[90:85] egress[84:77] index[76:73]</td></tr>
            <tr><td class="mono">Crypto Tag</td><td class="mono">2'd3</td><td class="mono">valid</td><td class="mono">dst_ip[122:91] dport[90:75] index[74:71]</td></tr>
          </tbody></table></div>
      </div>`;
  } else if (key === "timing") {
    const rows = [
      { label: "AXI-S Beat-0 accept", start: 0, span: 1, cls: "g-ok" },
      { label: "pkt_buffer_ctrl write", start: 0, span: 2, cls: "g-bram" },
      { label: "netcore_parser_512b (2-stg)", start: 1, span: 2, cls: "" },
      { label: "tcam_acl_lookup (lat=5)", start: 3, span: 5, cls: "g-table" },
      { label: "stage1_acl (delay=5)", start: 3, span: 5, cls: "" },
      { label: "lpm_ipv4_lookup (3-stg)", start: 8, span: 3, cls: "g-table" },
      { label: "stage2_lpm (dly=3 + csum)", start: 8, span: 4, cls: "" },
      { label: "crypto_policy_exact", start: 12, span: 1, cls: "g-table" },
      { label: "stage3 + desc_mem push", start: 12, span: 2, cls: "" },
      { label: "BRAM prefetch + deparser", start: 14, span: 3, cls: "g-bram" },
      { label: "AXI-S m_tvalid (T1)", start: 16, span: 1, cls: "g-ok" }
    ];
    panel.innerHTML = `
      <div class="card-desc">Illustrative valid-pulse schedule aligned to <code>tb_netcore_x1_top</code> measured <strong>T1 first-beat latency = 17 cycles</strong> (2-stage CSA parser, <code>TCAM_LATENCY = 5</code> with s0 bank registers, 3-stage LPM).</div>
      <div class="gantt-wrap"><div class="gantt-grid">
        <div class="gantt-row"><div class="gantt-hdr">Pipeline Stage</div>${Array.from({ length: 17 }, (_, i) => `<div class="gantt-hdr">C${i}</div>`).join("")}</div>
        ${rows.map(r => `<div class="gantt-row"><div class="gantt-label">${r.label}</div>${Array.from({ length: 17 }, (_, c) => `<div class="gantt-cell">${c >= r.start && c < r.start + r.span ? `<div class="gantt-fill ${r.cls}"></div>` : ""}</div>`).join("")}</div>`).join("")}
      </div></div>
      <div class="metric-row">
        <div class="metric-box"><span class="metric-label">Nominal Period</span><span class="metric-val">4.0 ns</span><span class="metric-note">If 250 MHz closed (target only)</span></div>
        <div class="metric-box"><span class="metric-label">Core Cycles (T1)</span><span class="metric-val">17 cyc</span><span class="metric-note">Measured in Icarus Verilog</span></div>
        <div class="metric-box"><span class="metric-label">Pin-to-Pin ns</span><span class="metric-val">Not Claimed</span><span class="metric-note">Requires STA + SerDes/MAC IP</span></div>
        <div class="metric-box"><span class="metric-label">9,216 B Jumbo</span><span class="metric-val">144 beats</span><span class="metric-note">Fits inside 256-beat BRAM (16 KB)</span></div>
      </div>`;
  } else if (key === "cdc") {
    panel.innerHTML = `
      <div class="cdc-cards">
        <div class="cdc-box">
          <h4>FWFT Sync-Read SDP RAM (32 DPR16X4)</h4>
          <p>v3 splits <code>cdc_async_fifo</code> memory into a <code>wr_clk</code> write port and sync-read <code>rd_clk</code> port with 1-word FWFT output register <code>rd_data_q</code> (depth <code>16+1=17</code>). Yosys infers <strong>32 TRELLIS_DPR16X4</strong> LUT-RAMs; post-route <code>cfg_clk = 150.69 MHz</code> in v8 (PASS at 50 MHz).</p>
        </div>
        <div class="cdc-box">
          <h4>Gray-Code Pointers &amp; 2-FF Sync</h4>
          <p>Binary pointers convert via <code>g = b ^ (b &gt;&gt; 1)</code> so only <strong>1 bit flips per increment</strong> across <code>cfg_clk → clk</code>. Z3 BMC proves single-bit Gray steps, no overflow/underflow, and FWFT ordering at <code>depth=20</code>.</p>
          <div class="gray-seq">
            <span class="gray-step">0→<b>0000</b></span>
            <span class="gray-step">1→<b>0001</b></span>
            <span class="gray-step">2→<b>0011</b></span>
            <span class="gray-step">3→<b>0010</b></span>
            <span class="gray-step">4→<b>0110</b></span>
            <span class="gray-step">5→<b>0111</b></span>
          </div>
        </div>
        <div class="cdc-box">
          <h4>Atomic Shadow-Bank &amp; LPM Snapshot</h4>
          <p>TCAM updates target the inactive shadow bank; one <code>CMD_KIND_SWAP</code> flips <code>active_shadow</code> atomically. <code>lpm_ipv4_lookup</code> snapshots Stage 0 on cycle 0 so concurrent <code>cfg_we</code> never corrupts in-flight lookups.</p>
        </div>
        <div class="cdc-box">
          <h4>Dual rst_sync &amp; Honest Caveats</h4>
          <p><code>netcore_x1_top</code> instantiates dual <code>rst_sync</code> (<code>STAGES=2</code>, async-assert/sync-deassert) for <code>clk</code> and <code>cfg_clk</code> (Z3 BMC <code>d=12</code> PASS). Analog metastability MTBF is <strong>not</strong> modeled or silicon-verified.</p>
        </div>
      </div>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Block / Capability</th><th>Boundary Status</th><th>Notes &amp; Trade-Off</th></tr></thead>
      <tbody>
        <tr><td>100GbE MAC / CMAC + RS-FEC</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Typically 322.266 MHz SerDes domain; 512b AXI-Stream + <code>s_tuser</code> is the core boundary.</td></tr>
        <tr><td>PCIe Gen3/4/5 + DMA / RDMA</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Commercial hard IP; no DMA rings or host descriptor engine modeled.</td></tr>
        <tr><td>16 KB Buffer / 9,216 B Jumbo</td><td><span class="badge badge-ok">IMPLEMENTED</span></td><td><code>256×512b</code> in still <code>15 DP16KD</code>; <code>JUMBO_9K</code> (144 beats) &amp; <code>16,384 B</code> pass; <code>&gt;16 KB</code> aborts cleanly.</td></tr>
        <tr><td>Single-Tag 802.1Q VLAN</td><td><span class="badge badge-ok">IMPLEMENTED</span></td><td><code>0x8100→0x0800</code> preserves TCI and patches TTL/csum at <code>+4 B</code>. QinQ (<code>0x88A8</code> / nested <code>0x8100</code>) drops safely.</td></tr>
        <tr><td>P4_16 Twin (<code>netcore_x1.p4</code>)</td><td><span class="badge badge-ok">802.1Q PARITY</span></td><td>Single-tag VLAN parse/emit plus QinQ/VLAN-ARP drops; <strong>16/16</strong> BMv2 PASS via Docker <code>p4lang/p4c:latest</code> (9 fwd, 7 drops, errors=0).</td></tr>
        <tr><td>Inline Crypto (AES-GCM / ChaCha20)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>crypto_policy_exact</code> sets <code>offload_flags[0]</code> steering bit only.</td></tr>
        <tr><td>Anomaly / Telemetry (CMS / INT8)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>tcam_acl_lookup</code> sets <code>offload_flags[1]</code> steering bit only.</td></tr>
        <tr><td>VOQ / WFQ / ECN / PFC TM</td><td><span class="badge badge-drop">OUT OF SCOPE</span></td><td>Single FIFO store-and-forward buffer (16 KB, 16 slots) only.</td></tr>
        <tr><td>65K+ FIB / IPv6 / VXLAN / 250 MHz</td><td><span class="badge badge-warn">SCALED / v8</span></td><td>16-entry LPM; ECP5-85F post-route <code>clk = 55.73 MHz</code> PASS (next path <code>u_tcam</code> <code>17.944 ns</code>, <code>3.404 ns</code> logic); 250 MHz needs UltraScale+/Versal-class silicon.</td></tr>
      </tbody></table></div>`;
  }
}

function updateCsumCalc() {
  const raw = document.getElementById("csumOld").value.replace(/^0x/i, "").trim();
  const hc = parseInt(raw || "0", 16) & 0xFFFF;
  const ttl = Math.max(2, Math.min(255, Number(document.getElementById("csumTtl").value) || 64));
  const proto = Number(document.getElementById("csumProto").value);
  const mOld = ((ttl & 0xFF) << 8) | (proto & 0xFF);
  const mNew = (((ttl - 1) & 0xFF) << 8) | (proto & 0xFF);
  const hcNew = rfc1624(hc, mOld, mNew);
  document.getElementById("csumOutput").textContent =
    `m_old = ${hex4(mOld)}   (ttl=${ttl}, proto=${proto})\n` +
    `m_new = ${hex4(mNew)}   (ttl=${ttl - 1}, proto=${proto})\n` +
    `HC    = ${hex4(hc)}\n` +
    `HC'   = ~(~${hex4(hc)} + ~${hex4(mOld)} + ${hex4(mNew)}) = ${hex4(hcNew)}`;
}

function renderFpgaTab(key) {
  const panel = document.getElementById("fpgaPanel");
  if (key === "bars") {
    panel.innerHTML = `<div class="metric-row">
      <div class="metric-box"><span class="metric-label">LUT4 (v8)</span><span class="metric-val">17,941</span><span class="metric-note">21.5% of 83,640 (−65.7% vs orig)</span></div>
      <div class="metric-box"><span class="metric-label">CCU2C (carry)</span><span class="metric-val">487</span><span class="metric-note">−27.1% vs v4 (−73.5% vs orig)</span></div>
      <div class="metric-box"><span class="metric-label">Peak RAM (Yosys)</span><span class="metric-val">794.21 MB</span><span class="metric-note">−80.4% vs 4,045.8 MB orig</span></div>
      <div class="metric-box"><span class="metric-label">cfg_clk / clk</span><span class="metric-val">150.69 / 55.73</span><span class="metric-note">MHz post-route (cfg +39.5% vs v4, +13.364 ns slack)</span></div>
    </div>
    <div class="bar-group">${FPGA_METRICS.map(m => `
      <div class="bar-item">
        <div class="bar-meta"><span>${m.label}</span><span>${m.before.toLocaleString()} → <strong>${m.after.toLocaleString()}</strong> (${m.delta})</span></div>
        <div class="bar-track">
          <div class="bar-fill-before" style="width:${Math.min(100, (m.before / m.max) * 100)}%"></div>
          <div class="bar-fill-after" style="width:${Math.min(100, (m.after / m.max) * 100)}%"></div>
        </div>
      </div>`).join("")}</div>`;
  } else if (key === "table") {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Cell / Metric</th><th>Baseline</th><th>v1 / v2</th><th>v3 / v4</th><th>v5 / v6c / v7b</th><th>Hardened v8 (FWFT DPRAM)</th></tr></thead>
      <tbody>
        <tr><td>Total cells</td><td class="mono">113,628</td><td class="mono">58,660 / 47,814</td><td class="mono">44,803 / 44,138</td><td class="mono">43,638 / 47,903 / 47,667</td><td class="mono"><strong>44,238 (−61.1%)</strong></td></tr>
        <tr><td>LUT4 (/ 83,640)</td><td class="mono">52,274</td><td class="mono">29,973 / 20,038</td><td class="mono">18,211 / 17,721</td><td class="mono">17,346 / 19,396 / 19,286</td><td class="mono"><strong>17,941 (21.5%)</strong></td></tr>
        <tr><td>TRELLIS_FF (/ 83,640)</td><td class="mono">56,383</td><td class="mono">24,648 / 25,392</td><td class="mono">24,131 / 24,369</td><td class="mono">24,475 / 24,842 / 24,811</td><td class="mono"><strong>22,777 (27.2%)</strong></td></tr>
        <tr><td>TRELLIS_DPR16X4</td><td class="mono">0</td><td class="mono">0 / 0</td><td class="mono">32 / 32</td><td class="mono">32 / 32 / 32</td><td class="mono"><strong>66 (CDC + desc FIFO)</strong></td></tr>
        <tr><td>CCU2C (carry)</td><td class="mono">1,838</td><td class="mono">1,841 / 640</td><td class="mono">649 / 668</td><td class="mono">524 / 524 / 481</td><td class="mono"><strong>487 (−73.5%)</strong></td></tr>
        <tr><td>PFUMX / L6MUX21</td><td class="mono">2,465 / 667</td><td class="mono">1,755 / 427 · 1,421 / 308</td><td class="mono">1,431 / 334 · 1,147 / 186</td><td class="mono">1,081 / 165 · 2,348 / 746 · 2,323 / 719</td><td class="mono"><strong>2,219 / 733</strong></td></tr>
        <tr><td>MULT18X18D (DSP)</td><td class="mono">1</td><td class="mono">1 / 0</td><td class="mono">0 / 0</td><td class="mono">0 / 0 / 0</td><td class="mono"><strong>0 (−100%)</strong></td></tr>
        <tr><td>DP16KD (BRAM / 208)</td><td class="mono">0</td><td class="mono">15 (4 KB)</td><td class="mono">15 / 15 (16 KB)</td><td class="mono">15 (16 KB, 9K jumbo)</td><td class="mono"><strong>15 (16 KB, 9K jumbo)</strong></td></tr>
        <tr><td>LSR merged / Ctrl sets</td><td class="mono">—</td><td class="mono">5,044 / 276 (v2)</td><td class="mono">5,621/263 · 5,859/264</td><td class="mono">5,965/391 · 6,332/392 · 6,301/392</td><td class="mono"><strong>6,307 / 380</strong></td></tr>
        <tr><td>Yosys Peak RAM / CPU</td><td class="mono">4,045.76 MB</td><td class="mono">2,012 / 1,031 MB</td><td class="mono">1,086 / 814.5 MB</td><td class="mono">771.5 / 810.9 / 826.1 MB</td><td class="mono"><strong>794.21 MB · 135.1s</strong></td></tr>
        <tr><td>Post-route clk / cfg</td><td class="mono">—</td><td class="mono">31.40 / 59.69 (v2)</td><td class="mono">30.23/151.2 · 42.94/108.0</td><td class="mono">42.05/133.49 · 49.63/128.70 · 49.06/102.41</td><td class="mono"><strong>55.73 / 150.69 MHz PASS</strong></td></tr>
        <tr><td>ECP5 Bitstream (.bit)</td><td class="mono">—</td><td class="mono">—</td><td class="mono">764 KB / 765 KB</td><td class="mono">762 / 837 / 841 KB</td><td class="mono"><strong>755 KB (772,618 B)</strong></td></tr>
      </tbody></table></div>`;
  } else if (key === "pnr") {
    panel.innerHTML = `    <div class="metric-row" id="pnrMetrics">
      <div class="metric-box"><span class="metric-label">ECP5-85F .bit</span><span class="metric-val">755 KB</span><span class="metric-note">45,267 wrap cells · 0x93446f62</span></div>
      <div class="metric-box"><span class="metric-label">Route (router2, s3 a25)</span><span class="metric-val">69 iters</span><span class="metric-note">543,577 wires · 0 ov · 277.50s</span></div>
      <div class="metric-box"><span class="metric-label">Post-Route cfg / clk</span><span class="metric-val">150.69 / 55.73</span><span class="metric-note">MHz: cfg PASS · clk PASS</span></div>
      <div class="metric-box"><span class="metric-label">ULX3S-85F board .bit</span><span class="metric-val">700 KB</span><span class="metric-note">clk_100 126.10 / clk_50 50.15 MHz PASS</span></div>
    </div>
    <p class="card-desc"><strong>v8 timing closure (<code>FR-V8-001</code> fixed):</strong> FWFT DPRAM <code>desc_mem</code> (<code>34 DPR16X4</code> + <code>136b</code> <code>desc_head_q</code>) cut core cells <code>47,667 → 44,238</code> and wrap cells <code>58,679 → 45,267</code>. <code>nextpnr-ecp5 0.6</code> <code>router2</code> (<code>seed=3, alpha=0.25</code>, <code>0 warn / 0 err</code>) closed <strong><code>clk = 55.73 MHz</code></strong> (<code>+2.056 ns</code> slack) and <strong><code>cfg_clk = 150.69 MHz</code></strong> (<code>+13.364 ns</code> slack). Next path is <code>u_tcam.l2_bank_hit → offload_o</code> (<code>17.944 ns</code>, <code>3.404 ns</code> logic).</p>
    <p class="card-desc"><strong>Board &amp; soak builds (OSS CAD Suite 2026-12-30):</strong> <code>make ulx3s-v8</code> <code>41,427</code> cells, <code>29</code> iters, <code>0</code> ov, <code>700 KB</code> <code>.bit</code>, <code>clk_100 = 126.10</code> / <code>clk_50 = 50.15 MHz</code> PASS. <code>make ulx3s-v8-soak</code> <code>36,536</code> cells, <code>23</code> iters, <code>0</code> ov, <code>642 KB</code> <code>.bit</code>, <code>clk_100 = 118.18</code> / <code>clk_50 = 56.58 MHz</code> PASS, UART status at <code>115200 8N1</code>. Neither <code>.bit</code> is flashed on hardware yet; test steps are in <code>docs/board_test_checklist.md</code>.</p>
    <div class="data-table-wrap" style="margin-top:0.75rem;"><table class="data-table">
      <thead><tr><th>SKY130A Block (v5_sky130)</th><th>.gds Size</th><th>Die (µm) / Cells</th><th>DRC / LVS</th><th>WNS @50 MHz (SS)</th><th>Antenna / Power</th></tr></thead>
      <tbody>
        <tr><td class="mono">netcore_parser_512b</td><td class="mono">11.2 MB</td><td class="mono">560×560 · 9,872</td><td><span class="badge badge-ok">0 / 0</span></td><td class="mono">+0.583 ns (0 vio)</td><td class="mono"><strong>0 nets</strong> · 4.30 mW</td></tr>
        <tr><td class="mono">lpm_ipv4_lookup</td><td class="mono">20.4 MB</td><td class="mono">445×456 · 14,436</td><td><span class="badge badge-ok">0 / 0</span></td><td class="mono">+6.489 ns (0 vio)</td><td class="mono"><strong>2 nets (−90%)</strong> · 11.40 mW</td></tr>
        <tr><td class="mono">netcore_x1_top (full chip)</td><td class="mono">—</td><td class="mono">16 KB beat_mem</td><td><span class="badge badge-warn">MACRO REQ</span></td><td class="mono">—</td><td class="mono">Needs 16× 1 KB SRAM</td></tr>
      </tbody></table></div>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Structure</th><th>Dimensions</th><th>Bits</th></tr></thead>
      <tbody>
        <tr><td class="mono">beat_mem (pkt_buffer_ctrl)</td><td class="mono">256 × 512</td><td class="mono">131,072 (15 DP16KD)</td></tr>
        <tr><td class="mono">tcam_acl_lookup (2 shadows)</td><td class="mono">128 × 117</td><td class="mono">14,976</td></tr>
        <tr><td class="mono">desc_mem (FWFT DPRAM + reg)</td><td class="mono">16 × 136 + 136 reg</td><td class="mono">2,312 (34 DPR16X4 + 136 FF)</td></tr>
        <tr><td class="mono">cdc_async_fifo (FWFT)</td><td class="mono">(16 + 1) × 126</td><td class="mono">2,142 (32 DPR16X4 + reg)</td></tr>
        <tr><td class="mono">lpm_ipv4_lookup (+pipe/out)</td><td class="mono">16×47 + mask + l1/l2/out</td><td class="mono">1,445</td></tr>
        <tr><td class="mono">crypto_policy_exact</td><td class="mono">16 × 49</td><td class="mono">784</td></tr>
        <tr><td class="mono">stage1 delay regs (PHV_PIPE_W)</td><td class="mono">4 × 187</td><td class="mono">748</td></tr>
        <tr><td class="mono">stage2 delay regs (PHV_PIPE_W)</td><td class="mono">3 × 187</td><td class="mono">561</td></tr>
        <tr><td class="mono">CSR telemetry counters</td><td class="mono">7 × 32 (+ status_word)</td><td class="mono">224</td></tr>
      </tbody></table></div>`;
  }
}

let activeCmdKind = 0;

function renderCmdFields() {
  const wrap = document.getElementById("cmdFields");
  if (activeCmdKind === 0) {
    wrap.innerHTML = `
      <div class="field"><label for="cValid">valid</label><select id="cValid"><option value="1" selected>1 (install)</option><option value="0">0 (delete)</option></select></div>
      <div class="field"><label for="cShadow">shadow</label><select id="cShadow"><option value="0">0</option><option value="1">1</option></select></div>
      <div class="field"><label for="cBank">bank (0..3)</label><input id="cBank" type="number" min="0" max="3" value="0"></div>
      <div class="field"><label for="cEntry">entry (0..15)</label><input id="cEntry" type="number" min="0" max="15" value="2"></div>
      <div class="field"><label for="cIp">dst_ip</label><input id="cIp" type="text" value="10.0.0.7"></div>
      <div class="field"><label for="cPort">dport</label><input id="cPort" type="number" min="0" max="65535" value="8080"></div>
      <div class="field"><label for="cOp">op</label><select id="cOp"><option value="2" selected>2 (OFFLOAD)</option><option value="1">1 (DROP)</option><option value="0">0 (PASS)</option></select></div>
      <div class="field"><label for="cOff">off_mask</label><select id="cOff"><option value="2" selected>2 (anomaly)</option><option value="1">1 (crypto)</option><option value="0">0 (none)</option></select></div>`;
  } else if (activeCmdKind === 2) {
    wrap.innerHTML = `
      <div class="field"><label for="cValid">valid</label><select id="cValid"><option value="1" selected>1 (install)</option><option value="0">0 (delete)</option></select></div>
      <div class="field"><label for="cIp">prefix</label><input id="cIp" type="text" value="10.0.0.0"></div>
      <div class="field"><label for="cPlen">plen (0..32)</label><input id="cPlen" type="number" min="0" max="32" value="24"></div>
      <div class="field"><label for="cEgr">egress (0..255)</label><input id="cEgr" type="number" min="0" max="255" value="7"></div>
      <div class="field"><label for="cIdx">index (0..15)</label><input id="cIdx" type="number" min="0" max="15" value="0"></div>`;
  } else if (activeCmdKind === 3) {
    wrap.innerHTML = `
      <div class="field"><label for="cValid">valid</label><select id="cValid"><option value="1" selected>1 (install)</option><option value="0">0 (delete)</option></select></div>
      <div class="field"><label for="cIp">dst_ip</label><input id="cIp" type="text" value="10.0.0.7"></div>
      <div class="field"><label for="cPort">dport</label><input id="cPort" type="number" min="0" max="65535" value="8080"></div>
      <div class="field"><label for="cIdx">index (0..15)</label><input id="cIdx" type="number" min="0" max="15" value="1"></div>`;
  } else {
    wrap.innerHTML = `<div class="card-desc">Atomic shadow-bank swap flips <code>active_shadow</code> on one clock edge without exposing a mixed ruleset. Only <code>cmd[125:124] = 2'd1</code> is set.</div>`;
  }
  wrap.querySelectorAll("input, select").forEach(el => el.addEventListener("input", encodeCmdWord));
  encodeCmdWord();
}

function encodeCmdWord() {
  let w = 0n;
  w |= BigInt(activeCmdKind) << 124n;
  const valEl = document.getElementById("cValid");
  if (valEl) w |= BigInt(Number(valEl.value) & 1) << 123n;
  if (activeCmdKind === 0) {
    const sh = BigInt(Number(document.getElementById("cShadow").value) & 1);
    const bk = BigInt(Math.max(0, Math.min(3, Number(document.getElementById("cBank").value) || 0)));
    const en = BigInt(Math.max(0, Math.min(15, Number(document.getElementById("cEntry").value) || 0)));
    const op = BigInt(Number(document.getElementById("cOp").value) & 3);
    const off = BigInt(Number(document.getElementById("cOff").value) & 3);
    const ip = BigInt(parseIpv4(document.getElementById("cIp").value) || 0);
    const pt = BigInt(Math.max(0, Math.min(65535, Number(document.getElementById("cPort").value) || 0)));
    const key = (ip << 24n) | (pt << 8n) | 6n;
    const mask = (1n << 56n) - 1n;
    w |= (sh << 122n) | (bk << 120n) | (en << 116n) | (op << 114n) | (off << 112n) | (key << 56n) | mask;
  } else if (activeCmdKind === 2) {
    const ip = BigInt(parseIpv4(document.getElementById("cIp").value) || 0);
    const pl = BigInt(Math.max(0, Math.min(32, Number(document.getElementById("cPlen").value) || 0)));
    const eg = BigInt(Math.max(0, Math.min(255, Number(document.getElementById("cEgr").value) || 0)));
    const ix = BigInt(Math.max(0, Math.min(15, Number(document.getElementById("cIdx").value) || 0)));
    w |= (ip << 91n) | (pl << 85n) | (eg << 77n) | (ix << 73n);
  } else if (activeCmdKind === 3) {
    const ip = BigInt(parseIpv4(document.getElementById("cIp").value) || 0);
    const pt = BigInt(Math.max(0, Math.min(65535, Number(document.getElementById("cPort").value) || 0)));
    const ix = BigInt(Math.max(0, Math.min(15, Number(document.getElementById("cIdx").value) || 0)));
    w |= (ip << 91n) | (pt << 75n) | (ix << 71n);
  }
  const hex = "126'h" + w.toString(16).toUpperCase().padStart(32, "0");
  document.getElementById("cmdOutput").textContent = `${hex}\nkind = ${activeCmdKind}  (0=TCAM, 1=SWAP, 2=LPM, 3=CRYPTO)\nvalid = ${valEl ? valEl.value : "n/a"}  (bit 123)`;
}

function renderVerifyTab(key) {
  const panel = document.getElementById("verifyPanel");
  if (key === "current") {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Check / Tool (2026-12-30/31 v8)</th><th>Status</th><th>Measured Result</th></tr></thead>
      <tbody>
        <tr><td>No-comment policy</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">41 code files, 0 violations</td></tr>
        <tr><td>iverilog 12.0 &amp; Verilator 5.020</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">0 warnings, 0 errors, 0 lint_off pragmas</td></tr>
        <tr><td>Yosys 0.33 check -assert</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">3,463 RTL cells, 246.54 MB, hash 0251efbbbb</td></tr>
        <tr><td>Yosys synth_ecp5 + merge_ecp5_lsr</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">17,941 LUT4, 22,777 FF, 487 CCU2C, 794.21 MB</td></tr>
        <tr><td>nextpnr-ecp5 0.6 + ecppack (.bit)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">0 ov / 0 warn (69 iters, s3 a25): cfg 150.69 / clk 55.73 MHz · 755 KB .bit</td></tr>
        <tr><td>ULX3S-85F board v8 (nextpnr 0.11.1)</td><td><span class="badge badge-ok">PASS (build)</span></td><td class="mono">seed 2 / alpha 0.25, 29 iters, 0 ov: clk_100 126.10 / clk_50 50.15 MHz PASS · 700 KB .bit; not flashed on hardware yet</td></tr>
        <tr><td>ULX3S-85F soak wrapper</td><td><span class="badge badge-ok">PASS (build)</span></td><td class="mono">23 iters, 0 ov: clk_100 118.18 / clk_50 56.58 MHz PASS · 642 KB .bit; sanity sim rx=2961 tx=2888 drop=58 abort=12 crc=46</td></tr>
        <tr><td>LibreLane 2.4.2 SKY130A (.gds)</td><td><span class="badge badge-ok">2 BLOCKS</span></td><td class="mono">parser (11.2 MB, 0 ANT) &amp; lpm (20.4 MB, 2 ANT): 0 DRC, 0 LVS</td></tr>
        <tr><td>Formal BMC (Z3 4.8.12 --unroll)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">7/7 (incl. formal_lpm_mask d=7 &amp; parser d=4)</td></tr>
        <tr><td>Simulation (6 suites, 44 in top)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">109 PASS (lat=17, beats=748, drops=9, aborts=3; BENCH 0.7201 beat/cyc, 64B 0.2484 pkt/cyc = 12.421 Mpps @50 MHz, 0 drop under low m_tready)</td></tr>
        <tr><td>Scapy 2.8.0 vector cross-check</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">9/9 exact byte match (incl. 2 VLAN), errors=0</td></tr>
        <tr><td>p4c 1.2.5.20 / BMv2 1.15.9</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">Docker p4lang/p4c:latest: 16/16 PASS (9 fwd, 7 drops, errors=0); native p4c MISSING</td></tr>
      </tbody></table></div>`;
  } else if (key === "old") {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Area</th><th>3c41ec4 / v1</th><th>v2 / v3</th><th>Hardened v4</th><th>v5 (2026-12-30)</th><th>Hardened v8 (2026-12-30)</th></tr></thead>
      <tbody>
        <tr><td>Sim checks</td><td>104 / 88</td><td>96 / 105</td><td>106</td><td>106 (T1=16 cyc)</td><td><strong>109 (T1=17 cyc, 6 suites, BENCH1–3)</strong></td></tr>
        <tr><td>Core ECP5 cells</td><td>bad_alloc / 58,660</td><td>47,814 / 44,803</td><td>44,138 (668 CCU2C)</td><td>43,638 (524 CCU2C, 771 MB)</td><td><strong>44,238 (487 CCU2C, 794 MB)</strong></td></tr>
        <tr><td>nextpnr-ecp5</td><td>Not run / Inc.</td><td>31.4/59.7 · 30.2/151.2</td><td>42.94 / 108.03 (92 it)</td><td>42.05 / 133.49 MHz (71 it)</td><td><strong>55.73 / 150.69 MHz PASS (69 it)</strong></td></tr>
        <tr><td>.bit / .gds</td><td>None</td><td>None / 764 KB</td><td>765 KB + 2 .gds (13/20 ANT)</td><td>762 KB + Parser 0 ANT / LPM 2 ANT</td><td><strong>755 KB + Parser 0 ANT / LPM 2 ANT</strong></td></tr>
        <tr><td>Formal BMC (Z3)</td><td>None / 4/4</td><td>5/5 PASS</td><td>6/6 PASS</td><td>7/7 PASS (+lpm_mask d=7)</td><td><strong>7/7 PASS</strong></td></tr>
        <tr><td>P4 / BMv2</td><td>SKIP / 11/11</td><td>SKIPPED</td><td>SKIPPED</td><td>SKIPPED (native)</td><td><strong>16/16 PASS (Docker, 802.1Q parity)</strong></td></tr>
        <tr><td>Board .bit</td><td>—</td><td>—</td><td>—</td><td>v6b 720 KB (board)</td><td><strong>700 KB self-test + 642 KB soak, <code>clk_50</code> PASS; not flashed yet</strong></td></tr>
      </tbody></table></div>`;
  } else if (key === "bmv2") {
    panel.innerHTML = `<pre class="code-block">2026-12-30 run: Docker p4lang/p4c:latest (p4c 1.2.5.20, simple_switch 1.15.9, scapy 2.5.0)
Native host p4c / simple_switch: MISSING (runner uses Docker automatically)
PASS: simple_switch_CLI loaded p4/rules_bmv2.txt cleanly
PASS: BMv2 16/16 (9 forwarded byte-exact, 7 drops suppressed, errors=0)
Untagged baseline (11 cases):
  T1_plain_tcp     → offload_flags=0x0  FORWARD byte-exact (74 B)
  T2_anomaly       → offload_flags=0x2  FORWARD byte-exact (74 B)
  T2b_crypto       → offload_flags=0x1  FORWARD byte-exact (74 B)
  T11_full_inline  → offload_flags=0x3  FORWARD byte-exact (74 B)
  T4_ttl1_drop     → mark_to_drop
  T10_lpm_miss     → mark_to_drop
  T5_arp_drop      → mark_to_drop
  T_icmp           → offload_flags=0x0  FORWARD byte-exact (62 B)
  T_udp_mtu_1514   → offload_flags=0x0  FORWARD byte-exact (1514 B)
  T_ipv4_frag      → offload_flags=0x0  FORWARD byte-exact (74 B)
  T_bad_csum       → mark_to_drop (checksum_error != 0)
802.1Q VLAN parity (5 cases):
  VLAN1_8021q_tcp   → 78 B (TCI=0x0064) FORWARD byte-exact
  VLAN2_8021q_full  → 78 B (TCI=0x2123, offload_flags=0x3) FORWARD byte-exact
  VLAN3_qinq_8100   → mark_to_drop (nested 0x8100)
  VLAN4_qinq_88a8   → mark_to_drop (QinQ S-TAG 0x88A8)
  VLAN5_arp_drop    → mark_to_drop (VLAN-ARP)</pre>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Item</th><th>Status</th><th>Reason</th></tr></thead>
      <tbody>
        <tr><td>5 nm / 1 GHz / 800 Gbps / 1.6 Tbps</td><td><span class="badge badge-drop">REMOVED</span></td><td>No foundry PDK, EDA license, or STA sign-off</td></tr>
        <tr><td>250 MHz timing closure on ECP5</td><td><span class="badge badge-warn">55.73 MHz</span></td><td>ECP5-85F closes at 55.73 MHz clk / 150.69 MHz cfg (PASS at 50 MHz); cp0 is u_tcam 17.944 ns (3.404 ns logic). 250 MHz needs UltraScale+/Versal-class silicon; full-chip SKY130 .gds needs 16× 1 KB SRAM macros</td></tr>
        <tr><td>112G PAM4 SerDes / PCIe Gen6 PHY</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Commercial hard IP; AXI-Stream 512b + s_tuser is boundary</td></tr>
        <tr><td>AES-GCM-256 / ChaCha20 cipher</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[0] steering bit is modeled</td></tr>
        <tr><td>Count-Min Sketch / INT8 AI anomaly</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[1] steering bit is modeled</td></tr>
        <tr><td>48 MB SRAM VOQ / WFQ / ECN / PFC</td><td><span class="badge badge-drop">REMOVED</span></td><td>Single 16 KB (256×512b) store-and-forward buffer only</td></tr>
        <tr><td>QinQ (0x88A8 / double 802.1Q)</td><td><span class="badge badge-warn">DROPPED</span></td><td>Single-tag 802.1Q passes; QinQ and &gt;16,384 B abort safely</td></tr>
        <tr><td>P4_16 802.1Q sync &amp; BMv2 re-run</td><td><span class="badge badge-ok">DONE</span></td><td>16/16 PASS via Docker p4lang/p4c:latest (9 fwd, 7 drops, errors=0); native p4c absent</td></tr>
        <tr><td>RISC-V / DMA / RDMA / CDC MTBF</td><td><span class="badge badge-drop">OUT OF SCOPE</span></td><td>Logical Gray/FWFT/rst_sync proved only; no CPU/DMA/analog MTBF</td></tr>
      </tbody></table></div>`;
  }
}

function bindTabs(containerId, cb) {
  const box = document.getElementById(containerId);
  box.addEventListener("click", e => {
    const btn = e.target.closest(".tab-btn");
    if (!btn) return;
    box.querySelectorAll(".tab-btn").forEach(b => b.setAttribute("aria-selected", String(b === btn)));
    cb(btn);
  });
}

function initPalette() {
  const modal = document.getElementById("cmdPalette");
  const input = document.getElementById("cmdSearchInput");
  const results = document.getElementById("cmdResults");

  const render = q => {
    const ql = q.toLowerCase();
    const hits = SEARCH_INDEX.filter(i => i.title.toLowerCase().includes(ql) || i.desc.toLowerCase().includes(ql));
    results.innerHTML = hits.length
      ? hits.map((h, idx) => `<button class="cmd-item" type="button" data-idx="${SEARCH_INDEX.indexOf(h)}"><div><div class="cmd-item-title">${h.title}</div><div class="cmd-item-desc">${h.desc}</div></div><span class="badge">→</span></button>`).join("")
      : `<div class="cmd-item-desc" style="padding:1rem;">No matching sections.</div>`;
  };
  const open = () => { modal.classList.add("open"); input.value = ""; render(""); input.focus(); };
  const close = () => modal.classList.remove("open");

  document.getElementById("searchTrigger").addEventListener("click", open);
  document.getElementById("mobileSearchBtn").addEventListener("click", () => { document.getElementById("mobileDrawer").classList.remove("open"); open(); });
  modal.addEventListener("click", e => { if (e.target === modal) close(); });
  input.addEventListener("input", () => render(input.value));
  results.addEventListener("click", e => {
    const item = e.target.closest(".cmd-item");
    if (!item) return;
    close();
    const entry = SEARCH_INDEX[Number(item.dataset.idx)];
    if (!entry) return;
    if (entry.tab) {
      const btn = document.querySelector(`#${entry.tab[0]} .tab-btn[data-deep="${entry.tab[1]}"], #${entry.tab[0]} .tab-btn[data-verify="${entry.tab[1]}"]`);
      if (btn) btn.click();
    }
    const target = document.querySelector(entry.href);
    if (target) target.scrollIntoView({ behavior: "smooth" });
  });
  document.addEventListener("keydown", e => {
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
      e.preventDefault();
      if (modal.classList.contains("open")) close();
      else open();
    } else if (e.key === "Escape" && modal.classList.contains("open")) {
      close();
    }
  });
}

function initTheme() {
  const btn = document.getElementById("themeToggle");
  const sun = document.getElementById("themeIconSun");
  const moon = document.getElementById("themeIconMoon");
  const syncIcons = () => {
    const dark = document.documentElement.classList.contains("dark");
    sun.classList.toggle("hidden", !dark);
    moon.classList.toggle("hidden", dark);
    const meta = document.getElementById("themeColorMeta");
    if (meta) meta.setAttribute("content", dark ? "#0c0a09" : "#ffffff");
  };
  btn.addEventListener("click", () => {
    const toggle = () => { document.documentElement.classList.toggle("dark"); syncIcons(); };
    if (document.startViewTransition) document.startViewTransition(toggle);
    else toggle();
  });
  syncIcons();
}

function initScrollReveal() {
  const stages = document.querySelectorAll(".demo-stage");
  const io = new IntersectionObserver(entries => {
    for (const ent of entries) {
      if (ent.isIntersecting) {
        ent.target.classList.add("visible");
        io.unobserve(ent.target);
      }
    }
  }, { threshold: 0.08 });
  stages.forEach(s => io.observe(s));
}

function copyText(text, btn, idleLabel) {
  navigator.clipboard?.writeText(text).catch(() => {});
  btn.textContent = "Copied";
  setTimeout(() => { btn.textContent = idleLabel; }, 1200);
}

const XRAY_ACTS = [
  {
    id: 0,
    badge: "ACT 01 / 06",
    range: "0% — 16%",
    view: "PACKAGE PEEL-AWAY",
    bus: "512b AXI-S · 126b CMD",
    title: "Sealed Package → Die Reveal",
    desc: "Scroll down (or tap the lid) to lift the machined heatspreader off NetCore-X1 and expose all 12 verified RTL modules inside the CABGA381 / 512b AXI-Stream boundary.",
    reticle: { x: 86, y: 62, w: 788, h: 454, label: "FULL DIE · netcore_x1_top", color: "#e879f9" },
    focus: ["xb-io-rst", "xb-cdc", "xb-csr", "xb-bram", "xb-parser", "xb-tcam", "xb-lpm", "xb-crypto", "xb-dep"],
    buses: ["bus-axis-in", "bus-cdc", "bus-phv", "bus-bram-dep", "bus-bp"],
    signals: [
      ["Datapath Width", "512b AXI-S + s_tuser"],
      ["T1 Latency", "17 clock cycles"],
      ["Verification", "109 sim · 7/7 Z3 BMC"],
      ["Physical Outputs", "ECP5 .bit · SKY130 .gds"]
    ],
    bullets: [
      "12 synthesizable Verilog-2001/2005 modules with zero code comments and zero Verilator lint pragmas.",
      "Single-pipe <code>512b @ 250 MHz</code> nominal target (<code>128 Gbps</code> raw vs <code>148.81 Mpps</code> 100GbE 64B line rate).",
      "Zero-copy architecture keeps raw payload beats inside <code>15 DP16KD</code> BRAM blocks while compact metadata traverses the pipeline."
    ]
  },
  {
    id: 1,
    badge: "ACT 02 / 06",
    range: "16% — 33%",
    view: "I/O RING & RESET SYNC",
    bus: "s_tdata[511:0] · s_tuser · rst_sync",
    title: "AXI-S Ingress, Dual rst_sync & Boundary",
    desc: "Packets enter on a 512-bit AXI-Stream bus with 64-bit byte enables and s_tuser MAC error framing. Both clk and cfg_clk pass through built-in 2-FF async-assert / sync-deassert reset synchronizers.",
    reticle: { x: 94, y: 70, w: 164, h: 120, label: "I/O RING · DUAL rst_sync", color: "#34d399" },
    focus: ["xb-io-rst"],
    buses: ["bus-axis-in", "bus-bp"],
    signals: [
      ["Reset Hardening", "Dual rst_sync (STAGES=2)"],
      ["Keep Popcount", "Shared 64b balanced tree"],
      ["Backpressure", "Registered only (no loop)"],
      ["Oversize Guard", ">16,384 B abort drain"]
    ],
    bullets: [
      "<code>s_tready = in_abort_drain ? 1 : (~beat_full & (~first | ~alloc_empty))</code> never depends combinationally on <code>m_tready</code>.",
      "Balanced 64-bit popcount computes <code>in_keep_cnt[6:0]</code> once and shares it with both <code>u_buf</code> and <code>u_parser</code>.",
      "External boundary explicitly leaves 100GbE CMAC/RS-FEC, SerDes, and PCIe DMA outside the core pins."
    ]
  },
  {
    id: 2,
    badge: "ACT 03 / 06",
    range: "33% — 50%",
    view: "CONTROL PLANE & CDC",
    bus: "cfg_clk → clk · 126b FWFT DPRAM",
    title: "FWFT Async CDC, Split CMD Regs & CSR",
    desc: "The asynchronous control plane crosses from cfg_clk (150.69 MHz ECP5 PASS) into clk through a 32-block TRELLIS_DPR16X4 FWFT FIFO protected by Gray-code 2-FF synchronizers, then splits into dedicated per-table command registers.",
    reticle: { x: 262, y: 70, w: 604, h: 120, label: "CDC FIFO · v8 FWFT DESC · CSR", color: "#e879f9" },
    focus: ["xb-cdc", "xb-csr"],
    buses: ["bus-cdc"],
    signals: [
      ["CDC Storage", "32 DPR16X4 (16+1 × 126b)"],
      ["cfg_clk Fmax", "150.69 MHz (ECP5 PASS)"],
      ["v8 CMD + DESC", "tcam / lpm / cry isolated"],
      ["Telemetry CSR", "8 × 32b + sync csr_clr"]
    ],
    bullets: [
      "Sync-read SDP RAM + 1-word FWFT prefetch (<code>rd_data_q</code>) eliminated 2,016 FF <code>.CE</code> pins and passes 50 MHz on <code>cfg_clk</code>.",
      "Hardened v5 splits shared <code>cmd_reg</code> into <code>tcam_*_r</code> (122b), <code>lpm_*_r</code> (51b), and <code>cry_*_r</code> (53b) with registered write strobes (high-fanout nets 51 → 8).",
      "8-register CSR bank counts <code>RX</code>, <code>TX</code>, <code>DROP</code>, <code>ABORT</code>, <code>BP_CYCLES</code>, <code>TCAM_HITS</code>, <code>CDC_CMDS</code>, and live <code>STATUS</code>."
    ]
  },
  {
    id: 3,
    badge: "ACT 04 / 06",
    range: "50% — 67%",
    view: "ZERO-COPY BRAM & CSA PARSER",
    bus: "256×512b BRAM · 320b Slice → 195b PHV",
    title: "16 KB Zero-Copy BRAM & 2-Stage CSA Parser",
    desc: "Full 512-bit beats stream directly into 15 DP16KD BRAM blocks (16 KB, IEEE 9,216 B jumbo capable) while only a 320-bit header slice enters the 2-stage Carry-Save Adder parser.",
    reticle: { x: 94, y: 198, w: 516, h: 312, label: "16 KB ZERO-COPY BRAM & CSA PARSER", color: "#22d3ee" },
    focus: ["xb-bram", "xb-parser"],
    buses: ["bus-axis-in", "bus-bp", "bus-phv"],
    signals: [
      ["Packet Buffer", "15 DP16KD (256 × 512b)"],
      ["Jumbo / Abort", "9,216 B pass · >16 KB abort"],
      ["Parser Pipeline", "2 stages (p0 238 FFs, CSA)"],
      ["SKY130A Parser", "560×560 µm · 0 DRC/LVS/ANT"]
    ],
    bullets: [
      "<code>pkt_buffer_ctrl</code> uses 16 slots (<code>free_stack</code> + <code>order_q</code>) so beat 0 is never duplicated inside pipeline flip-flops.",
      "Stage 0 handles single-tag <code>802.1Q +4B</code> muxing (QinQ/<code>0x88A8</code> dropped) and partial IPv4 sums; Stage 1 runs <code>3:2 CSA</code> + single-fold <code>== 17'h0FFFF</code>.",
      "Proved mathematically equivalent by Z3 BMC (<code>formal_parser_512b</code> d=4) and closed with 0 DRC / 0 LVS / 0 Antenna in SKY130A GDS."
    ]
  },
  {
    id: 4,
    badge: "ACT 05 / 06",
    range: "67% — 84%",
    view: "MATCH-ACTION PIPELINE",
    bus: "195b PHV → 136b DESC (OR Tags)",
    title: "Shadow TCAM → 3-Stage LPM → Crypto Exact",
    desc: "Compact 195-bit PHV metadata flows through 4×16 dual-shadow ACL TCAM, 3-stage pipelined IPv4 LPM with RFC 1624 checksum update, and 16-entry exact policy tag matching.",
    reticle: { x: 288, y: 198, w: 578, h: 154, label: "MATCH-ACTION · TCAM → LPM → CRYPTO", color: "#fbbf24" },
    focus: ["xb-tcam", "xb-lpm", "xb-crypto"],
    buses: ["bus-phv"],
    signals: [
      ["ACL TCAM", "4×16 × 2 shadows (lat=5)"],
      ["IPv4 LPM", "16 CIDR · 3-stg · 0 DSP"],
      ["Stage2 Arithmetic", "Parallel RFC 1624 (13 CCU2C)"],
      ["SKY130A LPM", "445×456 µm · 0 DRC/LVS · 2 ANT"]
    ],
    bullets: [
      "<code>tcam_acl_lookup</code> flips between Shadow 0 and Shadow 1 atomically on one clock edge via CDC swap command.",
      "<code>lpm_ipv4_lookup</code> snapshots Stage 0 against concurrent writes and uses a barrel-shift mask (proved by Z3 <code>formal_lpm_mask</code>).",
      "<code>crypto_policy_exact</code> sets <code>offload_flags[0]</code> via OR-only steering (0 CCU2C); drop-lock suppresses all tags and zeroes egress."
    ]
  },
  {
    id: 5,
    badge: "ACT 06 / 06",
    range: "84% — 100%",
    view: "DEPARSER & PHYSICAL SILICON",
    bus: "16×136b Desc FIFO + 512b BRAM → AXI-S OUT",
    title: "Wire-Concat Deparser, ECP5 .bit & SKY130 .gds",
    desc: "Final descriptors reunite with buffered beat-0 payload in the deparser for zero-copy MAC/TTL/checksum patching (untagged or 802.1Q +4B) or silent abort discard, before streaming out on 512-bit AXI-S.",
    reticle: { x: 614, y: 356, w: 252, h: 154, label: "DEPARSER · WIRE-CONCAT & OUTPUT", color: "#34d399" },
    focus: ["xb-dep", "xb-bram", "xb-parser", "xb-lpm"],
    buses: ["bus-bram-dep", "bus-phv", "bus-axis-in"],
    signals: [
      ["Desc Queue", "16 × 136b FIFO (−83% width)"],
      ["ECP5-85F .bit", "755 KB · 44,238 core cells"],
      ["ECP5 Fmax", "clk 55.73 · cfg 150.69 MHz PASS"],
      ["SKY130A GDS", "Parser 0 ANT · LPM 2 ANT"]
    ],
    bullets: [
      "Drop or <code>head_err</code> frames free every buffered beat silently and pulse <code>dbg_abort_pulse</code> without leaking partial beats.",
      "ECP5-85F bitstream packs the full <code>ecp5_timing_wrap</code> core via <code>ecppack --compress</code> (board <code>.lpf</code> still needed to flash hardware).",
      "Full-chip SKY130A GDS requires swapping <code>beat_mem</code> for <code>16 × sky130_sram_1kbyte_1rw1r_32x256_8</code> hard SRAM macros."
    ]
  }
];

function buildXraySvg() {
  const svg = document.getElementById("xraySvg");
  if (!svg) return;

  let bgaPads = "";
  for (let i = 0; i < 24; i++) {
    const x = 96 + i * 33.4;
    bgaPads += `<rect x="${x.toFixed(1)}" y="24" width="7" height="10" fill="currentColor" opacity="0.22"/>`;
    bgaPads += `<rect x="${x.toFixed(1)}" y="546" width="7" height="10" fill="currentColor" opacity="0.22"/>`;
  }
  for (let i = 0; i < 14; i++) {
    const y = 70 + i * 33.5;
    bgaPads += `<rect x="22" y="${y.toFixed(1)}" width="10" height="7" fill="currentColor" opacity="0.22"/>`;
    bgaPads += `<rect x="928" y="${y.toFixed(1)}" width="10" height="7" fill="currentColor" opacity="0.22"/>`;
  }

  let metalLines = "";
  for (let x = 96; x <= 864; x += 24) {
    metalLines += `<line x1="${x}" y1="64" x2="${x}" y2="514" stroke="#06b6d4" stroke-width="0.6" opacity="0.45"/>`;
  }
  for (let y = 72; y <= 508; y += 22) {
    metalLines += `<line x1="88" y1="${y}" x2="872" y2="${y}" stroke="#c026d3" stroke-width="0.6" opacity="0.45"/>`;
  }

  let bramTiles = "";
  for (let r = 0; r < 3; r++) {
    for (let c = 0; c < 5; c++) {
      const bx = 114 + c * 62;
      const by = 400 + r * 30;
      const idx = String(r * 5 + c).padStart(2, "0");
      bramTiles += `<rect x="${bx}" y="${by}" width="54" height="23" fill="rgba(6,182,212,0.14)" stroke="#06b6d4" stroke-width="1"/>`;
      bramTiles += `<text x="${bx + 27}" y="${by + 14.5}" font-size="7.5" text-anchor="middle" fill="#67e8f9" font-family="Geist Mono, monospace">DP16_${idx}</text>`;
    }
  }

  let dpramTiles = "";
  for (let r = 0; r < 2; r++) {
    for (let c = 0; c < 8; c++) {
      const dx = 280 + c * 15.5;
      const dy = 118 + r * 18;
      dpramTiles += `<rect x="${dx.toFixed(1)}" y="${dy}" width="12.5" height="13" fill="rgba(192,38,211,0.22)" stroke="#e879f9" stroke-width="0.8"/>`;
    }
  }

  let tcamCells = "";
  for (let b = 0; b < 4; b++) {
    const tx = 306 + b * 43;
    tcamCells += `<rect x="${tx}" y="236" width="37" height="32" fill="rgba(245,158,11,0.15)" stroke="#f59e0b" stroke-width="1"/>`;
    tcamCells += `<text x="${tx + 18.5}" y="250" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">B${b}·S0</text>`;
    tcamCells += `<text x="${tx + 18.5}" y="261" font-size="6.5" text-anchor="middle" fill="#fbbf24" font-family="Geist Mono, monospace">16×56b</text>`;
    tcamCells += `<rect x="${tx}" y="272" width="37" height="22" fill="rgba(245,158,11,0.06)" stroke="#f59e0b" stroke-dasharray="2 2" stroke-width="0.9"/>`;
    tcamCells += `<text x="${tx + 18.5}" y="286" font-size="6.5" text-anchor="middle" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">S1 STBY</text>`;
  }

  const csrNames = ["0 RX", "1 TX", "2 DROP", "3 ABRT", "4 BP", "5 TCAM", "6 CDC", "7 STAT"];
  let csrBars = "";
  csrNames.forEach((lbl, idx) => {
    const col = idx % 2;
    const row = Math.floor(idx / 2);
    const cx = 640 + col * 106;
    const cy = 108 + row * 17;
    csrBars += `<rect x="${cx}" y="${cy}" width="98" height="13" fill="rgba(16,185,129,0.11)" stroke="rgba(16,185,129,0.45)" stroke-width="0.8"/>`;
    csrBars += `<text x="${cx + 6}" y="${cy + 9.5}" font-size="7.2" fill="currentColor" font-family="Geist Mono, monospace">${lbl}</text>`;
    csrBars += `<text x="${cx + 92}" y="${cy + 9.5}" font-size="6.6" text-anchor="end" fill="#34d399" font-family="Geist Mono, monospace">32b</text>`;
  });

  svg.innerHTML = `
    <defs>
      <pattern id="xraySubGrid" width="20" height="20" patternUnits="userSpaceOnUse">
        <path d="M20 0H0V20" fill="none" stroke="currentColor" stroke-opacity="0.06" stroke-width="0.8"/>
      </pattern>
      <marker id="xrayArrMag" viewBox="0 0 10 10" refX="7" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
        <path d="M 0 1 L 10 5 L 0 9 z" fill="#e879f9"/>
      </marker>
      <marker id="xrayArrCyan" viewBox="0 0 10 10" refX="7" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
        <path d="M 0 1 L 10 5 L 0 9 z" fill="#22d3ee"/>
      </marker>
      <marker id="xrayArrOk" viewBox="0 0 10 10" refX="7" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
        <path d="M 0 1 L 10 5 L 0 9 z" fill="#34d399"/>
      </marker>
    </defs>

    <rect x="14" y="14" width="932" height="552" fill="none" stroke="currentColor" stroke-opacity="0.22" stroke-width="1.5"/>
    <rect x="44" y="44" width="872" height="492" fill="url(#xraySubGrid)" stroke="currentColor" stroke-opacity="0.14" stroke-dasharray="4 3"/>
    ${bgaPads}

    <text x="58" y="34" font-size="8.5" fill="currentColor" opacity="0.65" font-family="Geist Mono, monospace">SUBSTRATE RING · CABGA381 / 512b AXI-STREAM PINOUT</text>
    <text x="902" y="34" font-size="8.5" text-anchor="end" fill="#e879f9" font-family="Geist Mono, monospace">DIE CORE: netcore_x1_top (v8)</text>

    <rect x="86" y="62" width="788" height="454" fill="rgba(120,113,108,0.06)" stroke="currentColor" stroke-opacity="0.45" stroke-width="1.6"/>
    <g class="xray-metal-mesh">${metalLines}</g>

    <line x1="88" y1="194" x2="872" y2="194" stroke="#e879f9" stroke-opacity="0.35" stroke-dasharray="6 4" stroke-width="1"/>
    <text x="96" y="191" font-size="7.5" fill="#e879f9" opacity="0.85" font-family="Geist Mono, monospace">CONTROL PLANE (cfg_clk → clk CDC + CSR) ▲   |   512b SINGLE-PIPE DATAPATH (clk) ▼</text>

    <text x="48" y="274" font-size="8.5" fill="#34d399" font-family="Geist Mono, monospace" transform="rotate(-90 48 274)" text-anchor="middle">AXI-S IN 512b + s_tuser</text>
    <text x="914" y="294" font-size="8.5" fill="#34d399" font-family="Geist Mono, monospace" transform="rotate(90 914 294)" text-anchor="middle">AXI-S OUT 512b + dbg_*</text>
    <rect x="86" y="524" width="788" height="22" fill="rgba(245,158,11,0.08)" stroke="rgba(245,158,11,0.45)" stroke-dasharray="5 3"/>
    <text x="480" y="538" font-size="8" text-anchor="middle" fill="#fbbf24" font-family="Geist Mono, monospace">EXTERNAL BOUNDARY (NOT ON DIE): 100GbE CMAC/RS-FEC · 112G SerDes · PCIe DMA · AES-GCM/ChaCha20 · CMS AI · VOQ</text>

    <g class="xray-block" id="xb-io-rst" data-act="1">
      <rect class="xb-frame" x="100" y="76" width="152" height="108" fill="rgba(16,185,129,0.08)" stroke="#10b981" stroke-width="1.4"/>
      <text x="110" y="92" font-size="8.5" font-weight="700" fill="#34d399" font-family="Geist Mono, monospace">DUAL rst_sync + I/O</text>
      <text x="110" y="104" font-size="7.2" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">rst_sync.v · STAGES=2</text>
      <rect x="110" y="112" width="38" height="16" fill="none" stroke="#34d399" stroke-width="0.9"/>
      <text x="129" y="123" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">FF1</text>
      <path d="M148 120h14" stroke="#34d399" stroke-width="1"/>
      <rect x="162" y="112" width="38" height="16" fill="none" stroke="#34d399" stroke-width="0.9"/>
      <text x="181" y="123" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">FF2</text>
      <text x="206" y="123" font-size="6.8" fill="#34d399" font-family="Geist Mono, monospace">clk</text>
      <rect x="110" y="133" width="38" height="16" fill="none" stroke="#e879f9" stroke-width="0.9"/>
      <text x="129" y="144" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">FF1</text>
      <path d="M148 141h14" stroke="#e879f9" stroke-width="1"/>
      <rect x="162" y="133" width="38" height="16" fill="none" stroke="#e879f9" stroke-width="0.9"/>
      <text x="181" y="144" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">FF2</text>
      <text x="206" y="144" font-size="6.8" fill="#e879f9" font-family="Geist Mono, monospace">cfg</text>
      <rect x="110" y="156" width="132" height="20" fill="rgba(16,185,129,0.14)" stroke="rgba(16,185,129,0.5)" stroke-width="0.8"/>
      <text x="176" y="169" font-size="7.2" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">64b popcnt · abort_drain</text>
    </g>

    <g class="xray-block" id="xb-cdc" data-act="2">
      <rect class="xb-frame" x="268" y="76" width="346" height="108" fill="rgba(192,38,211,0.08)" stroke="#c026d3" stroke-width="1.4"/>
      <text x="278" y="92" font-size="8.5" font-weight="700" fill="#e879f9" font-family="Geist Mono, monospace">cdc_async_fifo (FWFT) + v8 PER-TABLE CMD SPLIT</text>
      <text x="278" y="104" font-size="7.2" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">32 TRELLIS_DPR16X4 (16+1×126b) · Gray 2-FF · 150.69 MHz</text>
      ${dpramTiles}
      <line x1="414" y1="110" x2="414" y2="178" stroke="#e879f9" stroke-dasharray="3 2" stroke-width="1.1"/>
      <text x="414" y="168" font-size="6.5" text-anchor="middle" fill="#f0abfc" font-family="Geist Mono, monospace">CDC WALL</text>
      <rect x="424" y="114" width="54" height="58" fill="rgba(192,38,211,0.15)" stroke="#e879f9" stroke-width="1"/>
      <text x="451" y="136" font-size="7.2" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">FWFT</text>
      <text x="451" y="148" font-size="6.8" text-anchor="middle" fill="#f0abfc" font-family="Geist Mono, monospace">rd_data_q</text>
      <text x="451" y="160" font-size="6.5" text-anchor="middle" fill="currentColor" opacity="0.7" font-family="Geist Mono, monospace">126b</text>
      <rect x="488" y="113" width="116" height="17" fill="rgba(245,158,11,0.15)" stroke="#f59e0b" stroke-width="0.9"/>
      <text x="546" y="124.5" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">tcam_*_r (122b · dec_we)</text>
      <rect x="488" y="134" width="116" height="17" fill="rgba(6,182,212,0.15)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="546" y="145.5" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">lpm_*_r (51b · dec_we)</text>
      <rect x="488" y="155" width="116" height="17" fill="rgba(16,185,129,0.15)" stroke="#10b981" stroke-width="0.9"/>
      <text x="546" y="166.5" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">cry_*_r (53b · dec_we)</text>
    </g>

    <g class="xray-block" id="xb-csr" data-act="2">
      <rect class="xb-frame" x="630" y="76" width="230" height="108" fill="rgba(16,185,129,0.06)" stroke="#10b981" stroke-width="1.3"/>
      <text x="640" y="92" font-size="8.5" font-weight="700" fill="#34d399" font-family="Geist Mono, monospace">CSR TELEMETRY BANK</text>
      <text x="640" y="102" font-size="7" fill="currentColor" opacity="0.7" font-family="Geist Mono, monospace">8 × 32-bit read-only + sync csr_clr</text>
      ${csrBars}
    </g>

    <g class="xray-block" id="xb-parser" data-act="3">
      <rect class="xb-frame" x="100" y="204" width="178" height="142" fill="rgba(192,38,211,0.09)" stroke="#c026d3" stroke-width="1.5"/>
      <text x="110" y="220" font-size="8.5" font-weight="700" fill="#e879f9" font-family="Geist Mono, monospace">netcore_parser_512b</text>
      <text x="110" y="231" font-size="7" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">2-stg CSA · 320b → 195b PHV</text>
      <rect x="110" y="239" width="158" height="36" fill="rgba(192,38,211,0.14)" stroke="#e879f9" stroke-width="0.9"/>
      <text x="189" y="253" font-size="7.2" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">STG 0 · p0_*_r (238 FFs)</text>
      <text x="189" y="266" font-size="6.6" text-anchor="middle" fill="#f0abfc" font-family="Geist Mono, monospace">802.1Q +4B mux · s03/s47/s89</text>
      <rect x="110" y="282" width="158" height="36" fill="rgba(6,182,212,0.14)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="189" y="296" font-size="7.2" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">STG 1 · 3:2 CSA + 1-Fold</text>
      <text x="189" y="309" font-size="6.6" text-anchor="middle" fill="#67e8f9" font-family="Geist Mono, monospace">ip_fold1 == 17'h0FFFF · QinQ drop</text>
      <rect x="110" y="324" width="158" height="15" fill="rgba(16,185,129,0.16)" stroke="rgba(16,185,129,0.6)" stroke-width="0.8"/>
      <text x="189" y="334.5" font-size="6.8" text-anchor="middle" fill="#6ee7b7" font-family="Geist Mono, monospace">SKY130 GDS: 560×560 µm · 0 ANT</text>
    </g>

    <g class="xray-block" id="xb-tcam" data-act="4">
      <rect class="xb-frame" x="294" y="204" width="194" height="142" fill="rgba(245,158,11,0.08)" stroke="#f59e0b" stroke-width="1.4"/>
      <text x="304" y="220" font-size="8.5" font-weight="700" fill="#fbbf24" font-family="Geist Mono, monospace">tcam_acl + ma_stage1</text>
      <text x="304" y="231" font-size="7" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">4×16 × 2 shadows · lat=5 · 14,976b</text>
      ${tcamCells}
      <rect x="306" y="300" width="170" height="18" fill="rgba(245,158,11,0.14)" stroke="#f59e0b" stroke-width="0.9"/>
      <text x="391" y="312" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">L1→L2→L3 4-to-1 Priority Tree</text>
      <rect x="306" y="322" width="170" height="17" fill="rgba(239,68,68,0.12)" stroke="rgba(239,68,68,0.55)" stroke-width="0.8"/>
      <text x="391" y="333.5" font-size="6.8" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">4×187b Delay · TTL≤1 Drop-Lock</text>
    </g>

    <g class="xray-block" id="xb-lpm" data-act="4">
      <rect class="xb-frame" x="504" y="204" width="170" height="142" fill="rgba(6,182,212,0.08)" stroke="#06b6d4" stroke-width="1.4"/>
      <text x="514" y="220" font-size="8.5" font-weight="700" fill="#22d3ee" font-family="Geist Mono, monospace">lpm_ipv4 + stage2</text>
      <text x="514" y="231" font-size="7" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">16 CIDR · 3-stg · 0 DSP</text>
      <rect x="514" y="239" width="150" height="24" fill="rgba(6,182,212,0.16)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="589" y="254" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">v5 Barrel-Shift Mask (−80 CCU2C)</text>
      <rect x="514" y="268" width="46" height="24" fill="rgba(6,182,212,0.12)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="537" y="283" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">L1·S0</text>
      <rect x="566" y="268" width="46" height="24" fill="rgba(6,182,212,0.12)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="589" y="283" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">L2 reg</text>
      <rect x="618" y="268" width="46" height="24" fill="rgba(6,182,212,0.12)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="641" y="283" font-size="7" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">L3 out</text>
      <rect x="514" y="297" width="150" height="21" fill="rgba(192,38,211,0.11)" stroke="#e879f9" stroke-width="0.8"/>
      <text x="589" y="310.5" font-size="6.9" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">MAC Swap · TTL−1 · RFC 1624</text>
      <rect x="514" y="324" width="150" height="15" fill="rgba(16,185,129,0.16)" stroke="rgba(16,185,129,0.6)" stroke-width="0.8"/>
      <text x="589" y="334.5" font-size="6.8" text-anchor="middle" fill="#6ee7b7" font-family="Geist Mono, monospace">SKY130 GDS: 445×456 · 2 ANT</text>
    </g>

    <g class="xray-block" id="xb-crypto" data-act="4">
      <rect class="xb-frame" x="690" y="204" width="170" height="142" fill="rgba(192,38,211,0.08)" stroke="#c026d3" stroke-width="1.4"/>
      <text x="700" y="220" font-size="8.5" font-weight="700" fill="#e879f9" font-family="Geist Mono, monospace">crypto_exact + Stg3</text>
      <text x="700" y="231" font-size="7" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">16 × {dst_ip, dport} · 0 CCU2C</text>
      <rect x="700" y="240" width="150" height="32" fill="rgba(192,38,211,0.14)" stroke="#e879f9" stroke-width="0.9"/>
      <text x="775" y="253" font-size="7.1" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">Parallel |match_vec (16)</text>
      <text x="775" y="265" font-size="6.6" text-anchor="middle" fill="#f0abfc" font-family="Geist Mono, monospace">OR offload_flags[0] TAG ONLY</text>
      <rect x="700" y="278" width="150" height="22" fill="rgba(245,158,11,0.12)" stroke="rgba(245,158,11,0.55)" stroke-dasharray="3 2" stroke-width="0.9"/>
      <text x="775" y="292" font-size="6.8" text-anchor="middle" fill="#fbbf24" font-family="Geist Mono, monospace">NO CIPHER ENGINE ON DIE</text>
      <rect x="700" y="306" width="150" height="32" fill="rgba(16,185,129,0.13)" stroke="#10b981" stroke-width="1"/>
      <text x="775" y="320" font-size="7.2" text-anchor="middle" fill="#6ee7b7" font-family="Geist Mono, monospace">DESC FIFO · 16 × 136b</text>
      <text x="775" y="331" font-size="6.6" text-anchor="middle" fill="currentColor" opacity="0.72" font-family="Geist Mono, monospace">34 DPR16X4 + 136b FWFT · VLAN bit</text>
    </g>

    <g class="xray-block" id="xb-bram" data-act="3">
      <rect class="xb-frame" x="100" y="362" width="504" height="142" fill="rgba(6,182,212,0.08)" stroke="#06b6d4" stroke-width="1.5"/>
      <text x="112" y="379" font-size="8.8" font-weight="700" fill="#22d3ee" font-family="Geist Mono, monospace">pkt_buffer_ctrl · 16 KB ZERO-COPY BRAM ARRAY (256 × 512b = 131,072 b)</text>
      <text x="112" y="391" font-size="7.2" fill="currentColor" opacity="0.74" font-family="Geist Mono, monospace">15 × DP16KD hard BRAM blocks · IEEE 9,216 B jumbo (144 beats) · >16 KB zero-deadlock abort</text>
      ${bramTiles}
      <rect x="428" y="400" width="164" height="44" fill="rgba(6,182,212,0.12)" stroke="#06b6d4" stroke-width="0.9"/>
      <text x="510" y="416" font-size="7.3" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">Slot Controller (16)</text>
      <text x="510" y="428" font-size="6.6" text-anchor="middle" fill="#67e8f9" font-family="Geist Mono, monospace">free_stack · order_q</text>
      <text x="510" y="439" font-size="6.5" text-anchor="middle" fill="currentColor" opacity="0.7" font-family="Geist Mono, monospace">wr_ptr / rd_ptr ring</text>
      <rect x="428" y="450" width="164" height="43" fill="rgba(239,68,68,0.1)" stroke="rgba(239,68,68,0.55)" stroke-dasharray="3 2" stroke-width="0.9"/>
      <text x="510" y="466" font-size="7.1" text-anchor="middle" fill="#fca5a5" font-family="Geist Mono, monospace">commit_err / head_err</text>
      <text x="510" y="478" font-size="6.5" text-anchor="middle" fill="currentColor" opacity="0.75" font-family="Geist Mono, monospace">s_tuser · >256b abort drain</text>
      <text x="510" y="488" font-size="6.4" text-anchor="middle" fill="#6ee7b7" font-family="Geist Mono, monospace">Z3 BMC d=20 PASS</text>
    </g>

    <g class="xray-block" id="xb-dep" data-act="5">
      <rect class="xb-frame" x="620" y="362" width="240" height="142" fill="rgba(16,185,129,0.09)" stroke="#10b981" stroke-width="1.5"/>
      <text x="632" y="379" font-size="8.8" font-weight="700" fill="#34d399" font-family="Geist Mono, monospace">netcore_deparser_512b</text>
      <text x="632" y="391" font-size="7.2" fill="currentColor" opacity="0.74" font-family="Geist Mono, monospace">Wire-concat beat-0 patch + silent abort</text>
      <rect x="632" y="400" width="216" height="32" fill="rgba(16,185,129,0.15)" stroke="#10b981" stroke-width="0.9"/>
      <text x="740" y="414" font-size="7.3" text-anchor="middle" fill="currentColor" font-family="Geist Mono, monospace">802.1Q work_vlan +4B Patch Mux</text>
      <text x="740" y="426" font-size="6.6" text-anchor="middle" fill="#6ee7b7" font-family="Geist Mono, monospace">DMAC · SMAC · TTL · CSUM (preserves TCI)</text>
      <rect x="632" y="438" width="216" height="26" fill="rgba(239,68,68,0.1)" stroke="rgba(239,68,68,0.5)" stroke-width="0.9"/>
      <text x="740" y="454" font-size="7" text-anchor="middle" fill="#fca5a5" font-family="Geist Mono, monospace">Silent Discard · S_FREE · abort_pulse</text>
      <rect x="632" y="470" width="216" height="24" fill="rgba(192,38,211,0.12)" stroke="#e879f9" stroke-width="0.9"/>
      <text x="740" y="485" font-size="7.1" text-anchor="middle" fill="#f0abfc" font-family="Geist Mono, monospace">m_tdata[511:0] · m_tkeep · m_tlast</text>
    </g>

    <g id="xrayBuses" fill="none">
      <path id="bus-axis-in" class="xray-bus-flow" d="M 34 275 L 88 275 L 88 430 L 100 430 M 88 275 L 100 275" stroke="#34d399" stroke-width="2.6" marker-end="url(#xrayArrOk)"/>
      <path id="bus-bp" class="xray-bus-flow slow" d="M 100 460 L 66 460 L 66 170 L 100 170" stroke="#fbbf24" stroke-width="1.6" stroke-dasharray="4 4"/>
      <path id="bus-cdc" class="xray-bus-flow" d="M 356 36 L 356 76 M 546 184 L 546 196 L 390 196 L 390 204 M 546 196 L 589 196 L 589 204 M 589 196 L 775 196 L 775 204 M 614 130 L 630 130" stroke="#e879f9" stroke-width="2" marker-end="url(#xrayArrMag)"/>
      <path id="bus-phv" class="xray-bus-flow" d="M 278 275 L 294 275 M 488 275 L 504 275 M 674 275 L 690 275" stroke="#e879f9" stroke-width="2.5" marker-end="url(#xrayArrMag)"/>
      <path id="bus-bram-dep" class="xray-bus-flow" d="M 604 422 L 620 422 M 775 346 L 775 362 M 860 482 L 924 482" stroke="#22d3ee" stroke-width="2.6" marker-end="url(#xrayArrCyan)"/>
    </g>

    <g id="xrayPulsePaths" fill="none" stroke="none" opacity="0">
      <path id="xp-axis-in" data-bus="bus-axis-in" data-color="#34d399" d="M 34 275 L 88 275 L 100 275"/>
      <path id="xp-in-bram" data-bus="bus-axis-in" data-color="#22d3ee" d="M 34 275 L 88 275 L 88 430 L 100 430"/>
      <path id="xp-bp" data-bus="bus-bp" data-color="#fbbf24" d="M 100 460 L 66 460 L 66 170 L 100 170"/>
      <path id="xp-cdc" data-bus="bus-cdc" data-color="#e879f9" d="M 356 36 L 356 130 L 614 130 L 630 130"/>
      <path id="xp-cdc-ma" data-bus="bus-cdc" data-color="#f0abfc" d="M 546 184 L 546 196 L 775 196 L 775 204"/>
      <path id="xp-phv" data-bus="bus-phv" data-color="#e879f9" d="M 278 275 L 488 275 L 690 275"/>
      <path id="xp-bram-out" data-bus="bus-bram-dep" data-color="#22d3ee" d="M 604 422 L 740 422 L 740 482 L 924 482"/>
    </g>
    <g id="xrayPulses"></g>

    <g id="xrayReticle" class="xray-reticle" opacity="0">
      <rect id="xrFill" x="86" y="62" width="788" height="454" fill="rgba(232,121,249,0.06)" stroke="none"/>
      <rect id="xrBox" class="xray-reticle-dash" x="86" y="62" width="788" height="454" fill="none" stroke="#e879f9" stroke-width="1.4" opacity="0.72"/>
      <path id="xrCorners" d="" fill="none" stroke="#e879f9" stroke-width="3" stroke-linecap="square"/>
      <rect id="xrTagBg" x="92" y="48" width="180" height="16" fill="#0c0a09" stroke="#e879f9" stroke-width="1"/>
      <text id="xrTagTxt" x="100" y="59" font-size="7.6" font-weight="700" fill="#f0abfc" font-family="Geist Mono, monospace">FULL DIE</text>
    </g>
  `;
}

function initChipXray() {
  const track = document.getElementById("chip-xray");
  if (!track) return;
  buildXraySvg();

  const stickyCol = track.querySelector(".xray-sticky-col");
  const stepsCol = document.getElementById("xraySteps");
  const lid = document.getElementById("xrayLid");
  const lidBtn = document.getElementById("xrayLidBtn");
  const cam = document.getElementById("xrayCamera");
  const vp = document.getElementById("xrayViewport");
  const fill = document.getElementById("xrayProgressFill");
  const depthTag = document.getElementById("xrayDepthTag");
  const hudView = document.getElementById("xrayHudView");
  const hudZoom = document.getElementById("xrayHudZoom");
  const hudBus = document.getElementById("xrayHudBus");
  const pillsWrap = document.getElementById("xrayPills");
  const pills = [...document.querySelectorAll("#xrayPills .xray-pill")];
  const blocks = [...document.querySelectorAll("#xraySvg .xray-block")];
  const busEls = [...document.querySelectorAll("#xrayBuses .xray-bus-flow")];

  const reticleG = document.getElementById("xrayReticle");
  const xrFill = document.getElementById("xrFill");
  const xrBox = document.getElementById("xrBox");
  const xrCorners = document.getElementById("xrCorners");
  const xrTagBg = document.getElementById("xrTagBg");
  const xrTagTxt = document.getElementById("xrTagTxt");

  if (stepsCol) {
    stepsCol.innerHTML = XRAY_ACTS.map((act, i) => `
      <article class="xray-step-card${i === 0 ? " is-active" : ""}" data-step-act="${i}">
        <div class="xray-panel-head">
          <span class="badge badge-ok">${act.badge}</span>
          <span class="xray-act-range">${act.range}</span>
        </div>
        <h2 class="xray-act-title">${act.title}</h2>
        <p class="xray-act-desc">${act.desc}</p>
        <div class="xray-signal-box">
          <div class="xray-signal-head">INTERNAL HARDWARE TELEMETRY</div>
          <div class="xray-signal-grid">
            ${act.signals.map(([k, v]) => `<div class="xray-sig-cell"><span class="xray-sig-k">${k}</span><span class="xray-sig-v">${v}</span></div>`).join("")}
          </div>
        </div>
        <div class="xray-detail-box">
          <div class="xray-signal-head">MICRO-ARCHITECTURE INSIDE THIS LAYER</div>
          <ul class="xray-bullet-list">
            ${act.bullets.map(b => `<li>${b}</li>`).join("")}
          </ul>
        </div>
      </article>
    `).join("") + `
      <div class="xray-honest-note">
        Only real synthesized RTL blocks are shown on-die. 100GbE CMAC/RS-FEC, SerDes, PCIe DMA, crypto ciphers, and CMS AI remain outside the 512b AXI-S boundary.
      </div>`;
  }
  const stepCards = stepsCol ? [...stepsCol.querySelectorAll(".xray-step-card")] : [];

  const pulseGroup = document.getElementById("xrayPulses");
  const pulseItems = [...document.querySelectorAll("#xrayPulsePaths path")].map((pathEl, i) => {
    const color = pathEl.dataset.color || "#e879f9";
    const busId = pathEl.dataset.bus || "";
    const len = pathEl.getTotalLength();
    const dot = document.createElementNS("http://www.w3.org/2000/svg", "circle");
    dot.setAttribute("r", "4.2");
    dot.setAttribute("fill", color);
    dot.setAttribute("stroke", "#0c0a09");
    dot.setAttribute("stroke-width", "1.2");
    dot.setAttribute("opacity", "0");
    pulseGroup.appendChild(dot);
    return { pathEl, len, dot, busId, phase: (i * 0.19) % 1, speed: busId === "bus-bp" ? 0.34 : 0.56 };
  });

  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  let currentAct = -1;
  let rafPending = false;
  let tourActive = false;
  let tourRaf = 0;
  let pulseRaf = 0;
  let xrayInView = false;
  let lastSeg = 0;
  let forceLidOpen = false;

  const clamp01 = v => Math.max(0, Math.min(1, v));
  const lerp = (a, b, t) => a + (b - a) * t;
  const easeOutCubic = t => 1 - Math.pow(1 - t, 3);

  function setReticle(x, y, w, h, label, color, op) {
    if (!reticleG) return;
    reticleG.setAttribute("opacity", op.toFixed(3));
    if (op <= 0.01) return;
    const c = 14;
    xrFill.setAttribute("x", x.toFixed(1));
    xrFill.setAttribute("y", y.toFixed(1));
    xrFill.setAttribute("width", w.toFixed(1));
    xrFill.setAttribute("height", h.toFixed(1));
    xrFill.setAttribute("fill", color);
    xrFill.setAttribute("fill-opacity", "0.065");
    xrBox.setAttribute("x", x.toFixed(1));
    xrBox.setAttribute("y", y.toFixed(1));
    xrBox.setAttribute("width", w.toFixed(1));
    xrBox.setAttribute("height", h.toFixed(1));
    xrBox.setAttribute("stroke", color);
    const x2 = x + w;
    const y2 = y + h;
    xrCorners.setAttribute("stroke", color);
    xrCorners.setAttribute(
      "d",
      `M ${x.toFixed(1)} ${(y + c).toFixed(1)} L ${x.toFixed(1)} ${y.toFixed(1)} L ${(x + c).toFixed(1)} ${y.toFixed(1)} ` +
      `M ${(x2 - c).toFixed(1)} ${y.toFixed(1)} L ${x2.toFixed(1)} ${y.toFixed(1)} L ${x2.toFixed(1)} ${(y + c).toFixed(1)} ` +
      `M ${x.toFixed(1)} ${(y2 - c).toFixed(1)} L ${x.toFixed(1)} ${y2.toFixed(1)} L ${(x + c).toFixed(1)} ${y2.toFixed(1)} ` +
      `M ${(x2 - c).toFixed(1)} ${y2.toFixed(1)} L ${x2.toFixed(1)} ${y2.toFixed(1)} L ${x2.toFixed(1)} ${(y2 - c).toFixed(1)}`
    );
    const tagW = Math.min(280, Math.max(120, label.length * 5.2 + 16));
    const tagX = Math.max(88, Math.min(870 - tagW, x + 4));
    const tagY = Math.max(46, y - 16);
    xrTagBg.setAttribute("x", tagX.toFixed(1));
    xrTagBg.setAttribute("y", tagY.toFixed(1));
    xrTagBg.setAttribute("width", tagW.toFixed(1));
    xrTagBg.setAttribute("stroke", color);
    xrTagTxt.setAttribute("x", (tagX + 8).toFixed(1));
    xrTagTxt.setAttribute("y", (tagY + 10.8).toFixed(1));
    xrTagTxt.setAttribute("fill", color);
    xrTagTxt.textContent = label;
  }

  function setActiveAct(actIdx) {
    if (actIdx === currentAct) return;
    currentAct = actIdx;
    const act = XRAY_ACTS[actIdx];
    if (hudView) hudView.textContent = act.view;
    if (hudBus) hudBus.textContent = act.bus;
    if (hudZoom) hudZoom.textContent = actIdx === 0 ? "100% FULL DIE" : `100% · ${act.badge}`;
    pills.forEach((p, idx) => p.classList.toggle("active", idx === actIdx));
    stepCards.forEach((card, idx) => card.classList.toggle("is-active", idx === actIdx));
    if (pillsWrap && pills[actIdx]) {
      const target = pills[actIdx];
      const left = Math.max(0, target.offsetLeft - (pillsWrap.clientWidth - target.clientWidth) / 2);
      pillsWrap.scrollTo({ left, behavior: reducedMotion ? "auto" : "smooth" });
    }
    blocks.forEach(el => {
      const focused = act.focus.includes(el.id);
      el.classList.toggle("is-focus", focused && actIdx > 0);
      el.classList.toggle("is-dim", !focused && actIdx > 0);
    });
    busEls.forEach(el => {
      el.classList.toggle("dim-bus", !act.buses.includes(el.id));
    });
  }

  function tickPulses(now) {
    if (!xrayInView || reducedMotion) {
      pulseRaf = 0;
      return;
    }
    const act = XRAY_ACTS[Math.max(0, currentAct)];
    const tSec = now * 0.001;
    const lidOpen = forceLidOpen || lastSeg > 0.28;
    for (const item of pulseItems) {
      const active = lidOpen && act.buses.includes(item.busId);
      if (!active) {
        item.dot.setAttribute("opacity", "0");
        continue;
      }
      const u = (tSec * item.speed + item.phase) % 1;
      const pt = item.pathEl.getPointAtLength(u * item.len);
      item.dot.setAttribute("cx", pt.x.toFixed(1));
      item.dot.setAttribute("cy", pt.y.toFixed(1));
      item.dot.setAttribute("opacity", "0.95");
    }
    pulseRaf = requestAnimationFrame(tickPulses);
  }

  function ensurePulseLoop() {
    if (!reducedMotion && xrayInView && !pulseRaf) {
      pulseRaf = requestAnimationFrame(tickPulses);
    }
  }

  function applySeg(segRaw) {
    const maxSeg = XRAY_ACTS.length - 1;
    const seg = Math.max(0, Math.min(maxSeg, segRaw));
    lastSeg = seg;
    const p = seg / maxSeg;
    const pct = Math.round(p * 100);
    if (fill) fill.style.width = `${pct}%`;
    if (depthTag) depthTag.textContent = `DEPTH ${String(pct).padStart(2, "0")}%`;

    const lidT = forceLidOpen ? 1 : easeOutCubic(clamp01(seg / 0.72));
    if (lid) {
      if (reducedMotion) {
        lid.style.opacity = String(lidT < 0.5 ? 1 : 0);
        lid.style.transform = "none";
      } else {
        const tyPct = -lidT * 112;
        const sc = 1 - lidT * 0.05;
        lid.style.transform = `translate3d(0, ${tyPct.toFixed(1)}%, 0) scale(${sc.toFixed(3)})`;
        lid.style.opacity = String(Math.max(0, 1 - lidT * 1.15).toFixed(3));
      }
      lid.style.pointerEvents = lidT < 0.55 ? "auto" : "none";
      lid.style.visibility = lidT > 0.9 ? "hidden" : "visible";
    }
    if (lidBtn) {
      const isOpen = lidT > 0.65;
      lidBtn.textContent = isOpen ? "Close Lid" : "Open Lid";
      lidBtn.classList.toggle("active", isOpen);
    }
    if (cam) cam.style.transform = "none";

    const actIdx = Math.max(0, Math.min(maxSeg, Math.round(seg)));
    setActiveAct(actIdx);

    const retOp = clamp01((seg - 0.45) / 0.35);
    if (retOp > 0.01) {
      const clampedSeg = Math.max(1, Math.min(maxSeg, seg));
      const r0 = Math.floor(clampedSeg);
      const r1 = Math.min(maxSeg, r0 + 1);
      const u = clampedSeg - r0;
      const rf = r0 < maxSeg ? easeOutCubic(clamp01((u - 0.35) / 0.65)) : 0;
      const a0 = XRAY_ACTS[r0].reticle;
      const a1 = XRAY_ACTS[r1].reticle;
      const rx = lerp(a0.x, a1.x, rf);
      const ry = lerp(a0.y, a1.y, rf);
      const rw = lerp(a0.w, a1.w, rf);
      const rh = lerp(a0.h, a1.h, rf);
      const activeRet = XRAY_ACTS[rf > 0.5 ? r1 : r0].reticle;
      setReticle(rx, ry, rw, rh, activeRet.label, activeRet.color, retOp);
    } else {
      setReticle(86, 62, 788, 454, "", "#e879f9", 0);
    }

    if (!vp.dataset.metalManual) {
      vp.classList.toggle("metal-on", seg >= 4.4);
      document.getElementById("xrayMetalBtn").classList.toggle("active", seg >= 4.4);
    }
  }

  function readScrollSeg() {
    if (!stepCards.length) return 0;
    const isDesktop = window.innerWidth >= 1024;
    const focusY = isDesktop
      ? 145
      : (stickyCol ? stickyCol.getBoundingClientRect().bottom + 14 : 330);
    const tops = stepCards.map(c => c.getBoundingClientRect().top);
    if (focusY <= tops[0]) return 0;
    const last = tops.length - 1;
    if (focusY >= tops[last]) return last;
    for (let i = 0; i < last; i++) {
      if (focusY >= tops[i] && focusY < tops[i + 1]) {
        return i + clamp01((focusY - tops[i]) / Math.max(1, tops[i + 1] - tops[i]));
      }
    }
    return 0;
  }

  function onScrollFrame() {
    rafPending = false;
    if (tourActive) return;
    const s = readScrollSeg();
    if (s > 0.65) forceLidOpen = false;
    applySeg(s);
  }

  function scheduleUpdate() {
    if (rafPending) return;
    rafPending = true;
    requestAnimationFrame(onScrollFrame);
  }

  function jumpToAct(actIdx) {
    stopTour();
    const idx = Math.max(0, Math.min(XRAY_ACTS.length - 1, actIdx));
    forceLidOpen = idx > 0;
    applySeg(idx);
    const card = stepCards[idx];
    if (!card) return;
    const isDesktop = window.innerWidth >= 1024;
    const offset = isDesktop
      ? 96
      : (stickyCol ? stickyCol.offsetHeight + 58 : 340);
    const destY = card.getBoundingClientRect().top + window.scrollY - offset;
    window.scrollTo({ top: Math.max(0, destY), behavior: reducedMotion ? "auto" : "smooth" });
  }

  function stopTour() {
    if (!tourActive) return;
    tourActive = false;
    cancelAnimationFrame(tourRaf);
    document.getElementById("xrayTourBtn").classList.remove("active");
    document.getElementById("xrayTourBtn").textContent = "Auto Tour";
  }

  function startTour() {
    if (tourActive) { stopTour(); return; }
    tourActive = true;
    forceLidOpen = false;
    const btn = document.getElementById("xrayTourBtn");
    btn.classList.add("active");
    btn.textContent = "Stop Tour";
    const maxSeg = XRAY_ACTS.length - 1;
    const startSeg = lastSeg > maxSeg - 0.15 ? 0 : lastSeg;
    const duration = Math.max(3500, ((maxSeg - startSeg) / maxSeg) * 12000);
    const startTime = performance.now();

    const step = now => {
      if (!tourActive) return;
      const t = clamp01((now - startTime) / duration);
      const seg = startSeg + (maxSeg - startSeg) * t;
      applySeg(seg);
      const idx0 = Math.floor(seg);
      const idx1 = Math.min(maxSeg, idx0 + 1);
      const c0 = stepCards[idx0];
      const c1 = stepCards[idx1];
      if (c0 && c1) {
        const isDesktop = window.innerWidth >= 1024;
        const offset = isDesktop ? 96 : (stickyCol ? stickyCol.offsetHeight + 58 : 340);
        const y0 = c0.getBoundingClientRect().top + window.scrollY - offset;
        const y1 = c1.getBoundingClientRect().top + window.scrollY - offset;
        window.scrollTo({ top: Math.max(0, lerp(y0, y1, seg - idx0)), behavior: "instant" });
      }
      if (t < 1) tourRaf = requestAnimationFrame(step);
      else stopTour();
    };
    tourRaf = requestAnimationFrame(step);
  }

  if (lid) {
    lid.addEventListener("click", () => jumpToAct(1));
    lid.addEventListener("keydown", e => {
      if (e.key === "Enter" || e.key === " ") { e.preventDefault(); jumpToAct(1); }
    });
  }
  if (lidBtn) {
    lidBtn.addEventListener("click", () => {
      const currentlyOpen = forceLidOpen || lastSeg > 0.5;
      if (currentlyOpen) {
        forceLidOpen = false;
        jumpToAct(0);
      } else {
        forceLidOpen = true;
        jumpToAct(1);
      }
    });
  }
  pills.forEach(btn => btn.addEventListener("click", () => jumpToAct(Number(btn.dataset.xrayAct))));
  blocks.forEach(el => el.addEventListener("click", () => jumpToAct(Number(el.dataset.act))));
  stepCards.forEach(card => card.addEventListener("click", () => {
    const idx = Number(card.dataset.stepAct);
    forceLidOpen = idx > 0;
    applySeg(idx);
  }));

  document.getElementById("xrayIsoBtn").addEventListener("click", e => {
    const on = vp.classList.toggle("iso-on");
    e.currentTarget.classList.toggle("active", on);
  });
  document.getElementById("xrayMetalBtn").addEventListener("click", e => {
    vp.dataset.metalManual = "1";
    const on = vp.classList.toggle("metal-on");
    e.currentTarget.classList.toggle("active", on);
  });
  document.getElementById("xrayTourBtn").addEventListener("click", startTour);

  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver(entries => {
      xrayInView = entries.some(en => en.isIntersecting);
      ensurePulseLoop();
    }, { threshold: 0.02 });
    io.observe(track);
  } else {
    xrayInView = true;
    ensurePulseLoop();
  }

  ["wheel", "touchstart", "keydown"].forEach(ev => window.addEventListener(ev, stopTour, { passive: true }));
  window.addEventListener("scroll", scheduleUpdate, { passive: true });
  window.addEventListener("resize", scheduleUpdate, { passive: true });
  applySeg(readScrollSeg());
}

initChipXray();
initMarquee();
renderRoadmap();
initTheme();
initPalette();
initScrollReveal();
initNodeCanvasInteractions();

bindTabs("deepTabs", btn => renderDeepTab(btn.dataset.deep));
renderDeepTab("bitfields");

bindTabs("pktPresetTabs", btn => {
  const p = PRESETS[btn.dataset.preset];
  document.getElementById("simDstIp").value = p.ip;
  document.getElementById("simDport").value = p.dport;
  document.getElementById("simProto").value = p.proto;
  document.getElementById("simTtl").value = p.ttl;
  document.getElementById("simEtype").value = p.etype;
  document.getElementById("simIhl").value = p.ihl;
  document.getElementById("simNestedVlan").checked = p.nestedVlan;
  document.getElementById("simFrag").checked = p.frag;
  document.getElementById("simBadCsum").checked = p.badCsum;
  document.getElementById("simTrunc").checked = p.trunc;
  document.getElementById("simTuser").checked = p.tuser;
  document.getElementById("simOversize").checked = p.oversize;
  runPipelineSim();
});
document.getElementById("runSimBtn").addEventListener("click", runPipelineSim);
["simEtype", "simIhl", "simNestedVlan", "simFrag", "simBadCsum", "simTrunc", "simTuser", "simOversize"].forEach(id => {
  document.getElementById(id).addEventListener("change", runPipelineSim);
});
document.getElementById("jumpNodeBtn").addEventListener("click", () => {
  setTimeout(() => animateEdges([...activeEdgeIds], lastSimSnapshot?.decision !== "FORWARD" ? "#f87171" : "#c026d3"), 350);
});
document.getElementById("resetSimBtn").addEventListener("click", () => {
  document.querySelector("#pktPresetTabs .tab-btn[data-preset='t1']").click();
});
document.getElementById("copySimBtn").addEventListener("click", e => {
  copyText(document.getElementById("simOutput").textContent, e.currentTarget, "Copy JSON");
});
runPipelineSim();
fitGraph();

["csumOld", "csumTtl", "csumProto"].forEach(id => document.getElementById(id).addEventListener("input", updateCsumCalc));
document.querySelectorAll("[data-edge]").forEach(btn => {
  btn.addEventListener("click", () => {
    document.getElementById("csumOld").value = btn.dataset.edge;
    document.getElementById("csumTtl").value = 64;
    document.getElementById("csumProto").value = 6;
    updateCsumCalc();
  });
});
updateCsumCalc();

bindTabs("fpgaTabs", btn => renderFpgaTab(btn.dataset.fpga));
renderFpgaTab("bars");

bindTabs("cmdTabs", btn => { activeCmdKind = Number(btn.dataset.kind); renderCmdFields(); });
document.getElementById("copyCmdBtn").addEventListener("click", e => {
  copyText(document.getElementById("cmdOutput").textContent.split("\n")[0], e.currentTarget, "Copy Hex");
});
renderCmdFields();

bindTabs("verifyTabs", btn => renderVerifyTab(btn.dataset.verify));
renderVerifyTab("current");

const mobileBtn = document.getElementById("mobileMenuBtn");
const mobileDrawer = document.getElementById("mobileDrawer");
mobileBtn.addEventListener("click", () => {
  const open = mobileDrawer.classList.toggle("open");
  mobileBtn.setAttribute("aria-expanded", String(open));
});
mobileDrawer.querySelectorAll("a").forEach(link => {
  link.addEventListener("click", () => {
    mobileDrawer.classList.remove("open");
    mobileBtn.setAttribute("aria-expanded", "false");
  });
});
document.addEventListener("keydown", e => {
  if (e.key === "Escape" && mobileDrawer.classList.contains("open")) {
    mobileDrawer.classList.remove("open");
    mobileBtn.setAttribute("aria-expanded", "false");
  }
});
const marqueeShell = document.querySelector(".marquee-shell");
if (marqueeShell) {
  marqueeShell.addEventListener("touchstart", () => marqueeShell.classList.add("paused"), { passive: true });
  marqueeShell.addEventListener("touchend", () => marqueeShell.classList.remove("paused"), { passive: true });
  marqueeShell.addEventListener("touchcancel", () => marqueeShell.classList.remove("paused"), { passive: true });
}
