const STAGE_W = 1680;
const STAGE_H = 700;
const NODE_W = 178;
const NODE_H = 84;

const MODULES = [
  { name: "netcore_parser_512b", badge: "2-stg CSA · .gds", kind: "ok", desc: "2-stage pipelined 320b parser, 3:2 CSA + 1-fold ==17'h0FFFF, 802.1Q +4B, shared s_keep_cnt. SKY130A .gds 0 DRC/LVS.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="6" y="14" width="60" height="30" stroke="currentColor" fill="none"/><text x="36" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">HDR 320b</text><path d="M66 29h24" stroke="currentColor"/><rect x="90" y="10" width="94" height="38" stroke="#c026d3" fill="none"/><text x="137" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">2-STG CSA</text><text x="137" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">1-fold · lat=2</text><path d="M184 29h24" stroke="currentColor"/><rect x="208" y="14" width="66" height="30" stroke="currentColor" fill="none"/><text x="241" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">PHV 195b</text></svg>' },
  { name: "tcam_acl_lookup", badge: "4×16 banked", kind: "ok", desc: "64 active rules × 2 shadows, balanced 3-stage priority tree, valid=0 delete, packed reset.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="8" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="8" y="32" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="32" width="44" height="18" stroke="currentColor" fill="none"/><path d="M106 17h36M106 41h36M142 17v24M142 29h32" stroke="currentColor"/><rect x="174" y="16" width="42" height="26" stroke="#c026d3" fill="none"/><text x="195" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">L1-L3</text><path d="M216 29h20" stroke="currentColor"/><text x="256" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">idx[5:0]</text></svg>' },
  { name: "lpm_ipv4_lookup", badge: "3-stg · .gds", kind: "ok", desc: "16 unpacked entries, 3-stage pipelined tree (atomic Stage-0 snap), 0 DSP. SKY130A .gds 0 DRC/LVS.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="48" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">16×CIDR</text><text x="48" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">0 DSP</text><path d="M86 29h36" stroke="currentColor"/><rect x="122" y="14" width="74" height="30" stroke="#c026d3" fill="none"/><text x="159" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">3-stg reg</text><path d="M196 29h22" stroke="currentColor"/><text x="246" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">egress[7:0]</text></svg>' },
  { name: "pkt_buffer_ctrl", badge: "16 KB · 15 BRAM", kind: "ok", desc: "Zero-copy 256×512b (16 KB, 9K jumbo) sync-read BRAM, 16 slots, commit_err/head_err, 0 extra DP16KD.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="94" height="38" stroke="#c026d3" fill="none"/><text x="57" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">BRAM 256×512</text><text x="57" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">15 DP16KD</text><path d="M104 29h28" stroke="currentColor"/><rect x="132" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="170" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">16 KB 9K</text><text x="170" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">16 slots</text><path d="M208 29h24" stroke="currentColor"/><text x="255" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">rd_data_q</text></svg>' },
  { name: "rst_sync", badge: "2-FF sync", kind: "ok", desc: "Dual async-assert / sync-deassert reset synchronizers for clk and cfg_clk. Z3 BMC proved at d=12.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="16" y="14" width="60" height="30" stroke="currentColor" fill="none"/><text x="46" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">rst_n</text><path d="M76 29h26" stroke="currentColor"/><rect x="102" y="12" width="46" height="34" stroke="#c026d3" fill="none"/><text x="125" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">FF1</text><path d="M148 29h22" stroke="currentColor"/><rect x="170" y="12" width="46" height="34" stroke="#c026d3" fill="none"/><text x="193" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">FF2</text><path d="M216 29h24" stroke="currentColor"/><text x="258" y="33" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">sync</text></svg>' },
  { name: "netcore_ma_stage2_lpm", badge: "RFC 1624", kind: "ok", desc: "MAC swap, TTL-1, incremental checksum, LPM_LATENCY=3 align, packs DESC_VLAN into 136b descriptor.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="68" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">~(~HC + ~m + m\')</text><path d="M124 29h32" stroke="currentColor"/><rect x="156" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="212" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">DESC 136b + drop</text></svg>' },
  { name: "crypto_policy_exact", badge: "tag bit 0", kind: "warn", desc: "16 unpacked exact {dst_ip, dport} entries with parallel |match_vec. Steering tag bit only.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="16" y="12" width="100" height="34" stroke="currentColor" fill="none"/><text x="66" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">{ip, dport} × 16</text><path d="M116 29h38" stroke="currentColor"/><rect x="154" y="12" width="108" height="34" stroke="currentColor" stroke-dasharray="4 2" fill="none"/><text x="208" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">OR flags[0]</text></svg>' },
  { name: "cdc_async_fifo", badge: "32 DPR16X4", kind: "ok", desc: "FWFT sync-read SDP RAM (16+1 × 126b) + Gray 2-FF sync; cfg_clk 108.03 MHz (v4) / 151.22 MHz (v3). Z3 d=20.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="10" width="72" height="38" stroke="currentColor" fill="none"/><text x="48" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">cfg_clk</text><path d="M84 29h18" stroke="currentColor"/><rect x="102" y="8" width="76" height="42" stroke="#c026d3" fill="none"/><text x="140" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">DPR16X4</text><text x="140" y="40" font-size="7.5" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">FWFT+Gray</text><path d="M178 29h18" stroke="currentColor"/><rect x="196" y="10" width="72" height="38" stroke="currentColor" fill="none"/><text x="232" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">clk</text></svg>' },
  { name: "netcore_deparser_512b", badge: "802.1Q +4B", kind: "ok", desc: "Dual wire-concat beat-0 patch (untagged or 802.1Q +4B preserving TCI), silent discard + abort_pulse.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="84" height="34" stroke="currentColor" fill="none"/><text x="54" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">beat0 BRAM</text><path d="M96 29h24" stroke="currentColor"/><rect x="120" y="12" width="66" height="34" stroke="currentColor" fill="none"/><text x="153" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">VLAN mux</text><path d="M186 29h24" stroke="currentColor"/><rect x="210" y="12" width="58" height="34" stroke="currentColor" fill="none"/><text x="239" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">AXI-S</text></svg>' },
  { name: "netcore_x1.p4", badge: "untagged v1", kind: "warn", desc: "Untagged P4_16 baseline (p4c 1.2.5.20, 11/11 on 2026-12-27); SKIPPED on 2026-12-29 host (no p4c).", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="14" y="12" width="72" height="34" stroke="currentColor" fill="none"/><text x="50" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">p4c 1.2.5</text><path d="M86 29h28" stroke="currentColor"/><rect x="114" y="12" width="76" height="34" stroke="#c026d3" fill="none"/><text x="152" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">BMv2 7/4</text><path d="M190 29h28" stroke="currentColor"/><text x="244" y="33" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">untagged</text></svg>' }
];

const FPGA_METRICS = [
  { label: "LUT4", before: 52274, after: 17721, max: 83640, delta: "−66.1%" },
  { label: "TRELLIS_FF", before: 56383, after: 24369, max: 83640, delta: "−56.8%" },
  { label: "Total Cells", before: 113628, after: 44138, max: 120000, delta: "−61.2%" },
  { label: "L6MUX21", before: 667, after: 186, max: 700, delta: "−72.1%" },
  { label: "DP16KD BRAM", before: 0, after: 15, max: 208, delta: "+15 blocks (16 KB)" },
  { label: "Peak RAM (MB)", before: 4045.76, after: 814.50, max: 4500, delta: "−79.9%" }
];

const SEARCH_INDEX = [
  { title: "Concept & Engineering Philosophy", desc: "100GbE 148.81 Mpps math, v4 CSA parser, design_state.json v1.5", href: "#concept" },
  { title: "Interactive n8n Node Graph", desc: "Draggable 16-node RTL workflow canvas incl. FWFT CDC & CSR bank", href: "#nodes" },
  { title: "Bitfield Layouts (PHV / DESC / CMD)", desc: "Exact offsets: PHV 195b, DESC 136b, CMD 126b from netcore_pkg.vh", href: "#deep-dive", tab: ["deepTabs", "bitfields"] },
  { title: "16-Cycle Pipeline Timing", desc: "Cycle-by-cycle valid alignment (2-stg parser + 3-stg LPM)", href: "#deep-dive", tab: ["deepTabs", "timing"] },
  { title: "Clock Domains, FWFT CDC & rst_sync", desc: "32 DPR16X4 SDP RAM (cfg_clk 108.03 MHz v4), dual 2-FF rst_sync", href: "#deep-dive", tab: ["deepTabs", "cdc"] },
  { title: "External IP Boundary & Limits", desc: "CMAC/RS-FEC, PCIe DMA, 16 KB/9K jumbo, 42.94 MHz cmd_reg→crypto", href: "#deep-dive", tab: ["deepTabs", "boundary"] },
  { title: "Module Catalog Strip", desc: "10 featured RTL & P4_16 blocks with micro-diagrams", href: "#modules" },
  { title: "Packet Pipeline Simulator", desc: "Interactive sim incl. 802.1Q VLAN +4B, QinQ drop & >16 KB abort", href: "#simDemo" },
  { title: "RFC 1624 Checksum Calculator", desc: "T8 edges 0xFEFF, 0xFFFF, 0x0000 verified vs RFC 791", href: "#csumDemo" },
  { title: "ECP5-85F (.bit) & SKY130A (.gds)", desc: "5-stage evolution, 765 KB .bit, clk 42.94 MHz, 2 macro-free .gds", href: "#fpga" },
  { title: "CDC Command Word Encoder", desc: "126-bit async FIFO format with explicit valid bit [123]", href: "#cdcDemo" },
  { title: "Current Proof Matrix (2026-12-29 v4)", desc: "106 sim checks, 6/6 Z3 BMC, .bit + SKY130A .gds (0 DRC/LVS)", href: "#verification" },
  { title: "5-Stage Evolution Table", desc: "3c41ec4 vs BRAM v1 vs v2 vs v3 vs Hardened v4", href: "#verification", tab: ["verifyTabs", "old"] },
  { title: "BMv2 Packet-Level Trace", desc: "Untagged baseline 2026-12-27 pass; SKIPPED on 2026-12-29 host", href: "#verification", tab: ["verifyTabs", "bmv2"] },
  { title: "Not Implemented / Out of Scope", desc: "No 5 nm / 800G / SerDes / AES-GCM / CMS / full-chip SRAM .gds", href: "#verification", tab: ["verifyTabs", "oos"] }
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
    id: "cfg_host", name: "Host / cfg_clk", sub: "108.03 MHz · rst_sync", cat: "cdc", icon: "cdc", domain: "cfg_clk", cyc: "async",
    x: 276, y: 60, file: "external → netcore_x1_top.v", storage: "2-FF rst_sync", proof: "108.03 MHz",
    desc: "External control-plane driver on cfg_clk pushes 126-bit install, delete (valid=0), or shadow-bank swap words into cdc_async_fifo. Protected by built-in rst_sync (STAGES=2).",
    ports: [["IN", "cdc_wr_en", "1b"], ["IN", "cdc_wr_data", "126b"], ["OUT", "cdc_wr_full", "1b"], ["IN", "cfg_rst_n", "1b"]],
    invariants: ["Wait while cdc_wr_full == 1", "Dual rst_sync async-assert/sync-deassert built in", "ECP5 post-route cfg_clk = 108.03 MHz (v4) / 151.22 (v3)"]
  },
  {
    id: "cdc_fifo", name: "cdc_async_fifo", sub: "FWFT · 32 DPR16X4", cat: "cdc", icon: "cdc", domain: "cfg_clk → clk", cyc: "FWFT 17×",
    x: 512, y: 60, file: "rtl/cdc_async_fifo.v", storage: "17×126b (LUT-RAM)", proof: "Z3 d=20 PASS",
    desc: "Dual-clock Gray-code FWFT asynchronous FIFO using sync-read SDP RAM (32 TRELLIS_DPR16X4) plus 1-word rd_data_q output register (effective depth 17). Eliminates v2's 2,016-FF .CE fanout.",
    ports: [["IN", "wr_en / wr_data", "126b"], ["OUT", "wr_full", "1b"], ["IN", "rd_en", "1b"], ["OUT", "rd_data / rd_empty", "126b"]],
    invariants: ["Single-bit Gray transition proved by Z3 BMC (d=20)", "tb_cdc C4/C5 verified FWFT depth 17 in order", "PASS @50 MHz on ECP5-85F (108.03 MHz v4)"]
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
    id: "tcam", name: "tcam_acl_lookup", sub: "4×16 · 2 shadows", cat: "table", icon: "table", domain: "clk", cyc: "+3 cyc*",
    x: 512, y: 252, file: "rtl/tcam_acl_lookup.v", storage: "14,976 b", proof: "11 checks PASS",
    desc: "4-bank × 16-entry register TCAM with 2 shadow sets (128 total rules). Balanced 3-stage priority tree outputs lowest global matching index; valid_o arrives 2 edges post-sample (+3 visible).",
    ports: [["IN", "lookup_key", "56b"], ["IN", "cfg_we / swap_req", "1b"], ["OUT", "hit_o / valid_o", "1b"], ["OUT", "op / off / idx", "2b/2b/6b"]],
    invariants: ["Key = {dst_ip[31:0], dport[15:0], proto[7:0]}", "Packed valid_mem resets all 128 entries cleanly", "No Yosys std::bad_alloc (rescoped from 8×512)"]
  },
  {
    id: "stage1", name: "ma_stage1_acl", sub: "Delay 4 · TTL<=1", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+4 cyc",
    x: 748, y: 252, file: "rtl/netcore_ma_stage1_acl.v", storage: "780 b delay", proof: "Z3 d=8 PASS",
    desc: "Matches TCAM latency (TCAM_LATENCY=4) via 4×195b delay shift registers. Enforces TTL<=1 early drop, drop-lock, and OR-only anomaly tag bit 1.",
    ports: [["IN", "in_phv", "195b"], ["IN", "tcam_hit / op / off", "1/2/2b"], ["OUT", "out_phv", "195b"]],
    invariants: ["TTL<=1 overrides ACL offload with drop=1", "parse_drop locks drop=1 and suppresses flags", "offload_flags uses OR-only accumulation"]
  },
  {
    id: "lpm", name: "lpm_ipv4_lookup", sub: "3-stg reg · lat=3", cat: "table", icon: "table", domain: "clk", cyc: "+3 cyc",
    x: 984, y: 252, file: "rtl/lpm_ipv4_lookup.v", storage: "1,456 b (incl. pipe)", proof: "11 checks PASS",
    desc: "16-entry unpacked register LPM pipelined into 3 registered stages (LPM_LATENCY=3) with atomic Stage-0 snapshot against concurrent cfg_we. Eliminated u_lpm completely from the ECP5 clk critical path.",
    ports: [["IN", "lookup_ip", "32b"], ["IN", "cfg_we / prefix / plen", "32/6b"], ["OUT", "hit_o / egress_o", "1/8b"]],
    invariants: ["0 ROM bits and 0 MULT18X18D on ECP5-85F", "Atomic Stage-0 snapshot isolates mid-flight cfg_we", "Eliminated u_lpm from post-route critical path"]
  },
  {
    id: "stage2", name: "ma_stage2_lpm", sub: "dly=3 · RFC 1624", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+4 cyc",
    x: 1220, y: 252, file: "rtl/netcore_ma_stage2_lpm.v", storage: "585 b delay", proof: "Z3 d=8 PASS",
    desc: "Aligns LPM_LATENCY=3 via 3×195b shift regs + output reg, swaps DMAC/SMAC, decrements TTL-1, updates IPv4 checksum via RFC 1624, and packs PHV_VLAN into DESC_W=136.",
    ports: [["IN", "in_phv", "195b"], ["IN", "lpm_hit / egress", "1/8b"], ["OUT", "out_desc", "136b"], ["OUT", "out_ip/dport/l4v", "49b"]],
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
    id: "desc_fifo", name: "desc_mem FIFO", sub: "16 × 136b queue", cat: "pipe", icon: "pipe", domain: "clk", cyc: "queue",
    x: 1220, y: 408, file: "rtl/netcore_x1_core.v", storage: "2,176 b", proof: "SAT1–SAT4 PASS",
    desc: "16-deep descriptor FIFO decoupling Stage 3 output from deparser drain. Down 83.0% from the old 801b descriptor that duplicated beat 0.",
    ports: [["IN", "s3_desc / s3_valid", "136b"], ["IN", "dep_ready", "1b"], ["OUT", "desc_mem[rptr]", "136b"]],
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
    id: "deparser", name: "deparser_512b", sub: "802.1Q +4B mux", cat: "pipe", icon: "pipe", domain: "clk", cyc: "16 cyc total",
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
    invariants: ["T1 first-beat latency measured = 16 cycles", "JUMBO_9K (9,216 B) & JUMBO2 (16,384 B) byte-exact", "BP2 verified zero data loss when m_tready=0"]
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
    axis_out: { cls: isDrop ? "state-drop" : "state-pass", badge: isDrop ? "SUPPRESS" : `FWD p${r.egress_port}`, detail: isAbort ? "Frame aborted cleanly (m_tvalid stays 0; zero deadlock)." : (isDrop ? "Frame dropped silently (m_tvalid stays 0)." : `Emitted patched frame on egress_port=${r.egress_port} (16 cycles).`) }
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
    cfg_host: { cls: "state-cdc", badge: "WRITE", detail: "Writes 126'h1000... (kind=2'd1 SWAP) on cfg_clk (108.03 MHz)." },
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
    { name: "Deparser", cyc: "16 cyc", cls: drop || isAbort ? "state-drop" : "state-pass", note: isAbort ? "abort_pulse" : (drop ? "discard slot" : (isVlan ? `VLAN+4B p${egress}` : `emit p${egress}`)) }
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
    <span class="badge">${isAbort ? "CSR_ABORT_PKTS +1" : (drop ? "CSR_DROP_PKTS +1" : "latency = 16 cycles")}</span>`;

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
          <strong class="card-title">PHV_W = 195 bits (was 801b, −75.7%)</strong>
          <span class="badge badge-ok">rtl/netcore_pkg.vh</span>
        </div>
        <div class="bf-bar">
          <div class="bf-seg bf-c4" style="flex:5"><strong>VLAN</strong><span>194</span></div>
          <div class="bf-seg bf-c1" style="flex:5"><strong>PTR</strong><span>193:190</span></div>
          <div class="bf-seg bf-c3" style="flex:8"><strong>EGR</strong><span>189:182</span></div>
          <div class="bf-seg bf-c4" style="flex:4"><strong>OFF</strong><span>181:180</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>DPORT</strong><span>179:164 (16b)</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>CSUM</strong><span>163:148 (16b)</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>PROTO</strong><span>147:140</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>TTL</strong><span>139:132</span></div>
          <div class="bf-seg bf-c1" style="flex:32"><strong>IP_DST</strong><span>131:100 (32b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>DMAC</strong><span>99:52 (48b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>SMAC</strong><span>51:4 (48b)</span></div>
          <div class="bf-seg bf-c4" style="flex:5"><strong>FLAGS</strong><span>3:0</span></div>
        </div>
        <p class="card-desc"><code>VLAN[194]</code> marks single-tag 802.1Q (<code>0x8100→0x0800</code>); <code>FLAGS[3:0]</code> = <code>{L4VALID[3], DROP[2], PDROP[1], ISIPV4[0]}</code>. Raw beat 0 and dead fields stay excluded.</p>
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
      { label: "tcam_acl_lookup (tree)", start: 3, span: 3, cls: "g-table" },
      { label: "stage1_acl (delay=4)", start: 3, span: 4, cls: "" },
      { label: "lpm_ipv4_lookup (3-stg)", start: 7, span: 3, cls: "g-table" },
      { label: "stage2_lpm (dly=3 + csum)", start: 7, span: 4, cls: "" },
      { label: "crypto_policy_exact", start: 11, span: 1, cls: "g-table" },
      { label: "stage3 + desc_mem push", start: 11, span: 2, cls: "" },
      { label: "BRAM prefetch + deparser", start: 13, span: 3, cls: "g-bram" },
      { label: "AXI-S m_tvalid (T1)", start: 16, span: 1, cls: "g-ok" }
    ];
    panel.innerHTML = `
      <div class="card-desc">Illustrative valid-pulse schedule aligned to <code>tb_netcore_x1_top</code> measured <strong>T1 first-beat latency = 16 cycles</strong> (+1 vs v3 from 2-stage CSA parser; +3 vs v2 incl. 3-stage LPM).</div>
      <div class="gantt-wrap"><div class="gantt-grid">
        <div class="gantt-row"><div class="gantt-hdr">Pipeline Stage</div>${Array.from({ length: 17 }, (_, i) => `<div class="gantt-hdr">C${i}</div>`).join("")}</div>
        ${rows.map(r => `<div class="gantt-row"><div class="gantt-label">${r.label}</div>${Array.from({ length: 17 }, (_, c) => `<div class="gantt-cell">${c >= r.start && c < r.start + r.span ? `<div class="gantt-fill ${r.cls}"></div>` : ""}</div>`).join("")}</div>`).join("")}
      </div></div>
      <div class="metric-row">
        <div class="metric-box"><span class="metric-label">Nominal Period</span><span class="metric-val">4.0 ns</span><span class="metric-note">If 250 MHz closed (target only)</span></div>
        <div class="metric-box"><span class="metric-label">Core Cycles (T1)</span><span class="metric-val">16 cyc</span><span class="metric-note">Measured in Icarus Verilog</span></div>
        <div class="metric-box"><span class="metric-label">Pin-to-Pin ns</span><span class="metric-val">Not Claimed</span><span class="metric-note">Requires STA + SerDes/MAC IP</span></div>
        <div class="metric-box"><span class="metric-label">9,216 B Jumbo</span><span class="metric-val">144 beats</span><span class="metric-note">Fits inside 256-beat BRAM (16 KB)</span></div>
      </div>`;
  } else if (key === "cdc") {
    panel.innerHTML = `
      <div class="cdc-cards">
        <div class="cdc-box">
          <h4>FWFT Sync-Read SDP RAM (32 DPR16X4)</h4>
          <p>v3 splits <code>cdc_async_fifo</code> memory into a <code>wr_clk</code> write port and sync-read <code>rd_clk</code> port with 1-word FWFT output register <code>rd_data_q</code> (depth <code>16+1=17</code>). Yosys infers <strong>32 TRELLIS_DPR16X4</strong> LUT-RAMs, raising <code>cfg_clk</code> <strong>59.69 → 151.22 MHz (2.53×)</strong>.</p>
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
        <tr><td>P4_16 Twin (<code>netcore_x1.p4</code>)</td><td><span class="badge badge-warn">UNTAGGED V1</span></td><td>Untagged baseline only (2026-12-27 <code>11/11</code>); VLAN sync + BMv2 re-run pending <code>p4c</code> host.</td></tr>
        <tr><td>Inline Crypto (AES-GCM / ChaCha20)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>crypto_policy_exact</code> sets <code>offload_flags[0]</code> steering bit only.</td></tr>
        <tr><td>Anomaly / Telemetry (CMS / INT8)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>tcam_acl_lookup</code> sets <code>offload_flags[1]</code> steering bit only.</td></tr>
        <tr><td>VOQ / WFQ / ECN / PFC TM</td><td><span class="badge badge-drop">OUT OF SCOPE</span></td><td>Single FIFO store-and-forward buffer (16 KB, 16 slots) only.</td></tr>
        <tr><td>65K+ FIB / IPv6 / VXLAN / 250 MHz</td><td><span class="badge badge-warn">SCALED / v4+</span></td><td>16-entry LPM; ECP5-85F post-route <code>clk = 42.94 MHz</code> (<code>cmd_reg→u_crypto</code> crit — dup reg in v5).</td></tr>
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
      <div class="metric-box"><span class="metric-label">LUT4 (v4 CSA)</span><span class="metric-val">17,721</span><span class="metric-note">21.2% of 83,640 (−66.1% vs orig)</span></div>
      <div class="metric-box"><span class="metric-label">TRELLIS_FF</span><span class="metric-val">24,369</span><span class="metric-note">29.1% of 83,640 (−56.8% vs orig)</span></div>
      <div class="metric-box"><span class="metric-label">Peak RAM (Yosys)</span><span class="metric-val">814.5 MB</span><span class="metric-note">−79.9% vs 4,045.8 MB orig</span></div>
      <div class="metric-box"><span class="metric-label">clk / cfg_clk</span><span class="metric-val">42.9 / 108.0</span><span class="metric-note">MHz post-route (clk +42.0% vs v3)</span></div>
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
      <thead><tr><th>Cell / Metric</th><th>Baseline</th><th>v1 / v2</th><th>v3 + DPRAM</th><th>Hardened v4 (CSA)</th></tr></thead>
      <tbody>
        <tr><td>Total cells</td><td class="mono">113,628</td><td class="mono">58,660 / 47,814</td><td class="mono">44,803</td><td class="mono"><strong>44,138 (−61.2%)</strong></td></tr>
        <tr><td>LUT4 (/ 83,640)</td><td class="mono">52,274</td><td class="mono">29,973 / 20,038</td><td class="mono">18,211</td><td class="mono"><strong>17,721 (−66.1%)</strong></td></tr>
        <tr><td>TRELLIS_FF (/ 83,640)</td><td class="mono">56,383</td><td class="mono">24,648 / 25,392</td><td class="mono">24,131</td><td class="mono"><strong>24,369 (−56.8%)</strong></td></tr>
        <tr><td>TRELLIS_DPR16X4</td><td class="mono">0</td><td class="mono">0 / 0</td><td class="mono">32</td><td class="mono"><strong>32 (FWFT CDC)</strong></td></tr>
        <tr><td>CCU2C (carry)</td><td class="mono">1,838</td><td class="mono">1,841 / 640</td><td class="mono">649</td><td class="mono"><strong>668 (−63.7%)</strong></td></tr>
        <tr><td>PFUMX / L6MUX21</td><td class="mono">2,465 / 667</td><td class="mono">1,755 / 427 · 1,421 / 308</td><td class="mono">1,431 / 334</td><td class="mono"><strong>1,147 / 186 (−72.1%)</strong></td></tr>
        <tr><td>MULT18X18D (DSP)</td><td class="mono">1</td><td class="mono">1 / 0</td><td class="mono">0</td><td class="mono"><strong>0 (−100%)</strong></td></tr>
        <tr><td>DP16KD (BRAM / 208)</td><td class="mono">0</td><td class="mono">15 (4 KB)</td><td class="mono">15 (16 KB)</td><td class="mono"><strong>15 (16 KB, 9K jumbo)</strong></td></tr>
        <tr><td>LSR merged / Ctrl sets</td><td class="mono">—</td><td class="mono">5,044 / 276 (v2)</td><td class="mono">5,621 / 263</td><td class="mono"><strong>5,859 / 264</strong></td></tr>
        <tr><td>Yosys Peak RAM / CPU</td><td class="mono">4,045.76 MB</td><td class="mono">2,012 / 1,031 MB</td><td class="mono">1,086.20 MB</td><td class="mono"><strong>814.50 MB · 154.1s</strong></td></tr>
        <tr><td>Post-route clk / cfg</td><td class="mono">—</td><td class="mono">31.40 / 59.69 (v2)</td><td class="mono">30.23 / 151.22</td><td class="mono"><strong>42.94 / 108.03 MHz</strong></td></tr>
        <tr><td>ECP5 Bitstream (.bit)</td><td class="mono">—</td><td class="mono">—</td><td class="mono">764 KB</td><td class="mono"><strong>765 KB (ecppack)</strong></td></tr>
      </tbody></table></div>`;
  } else if (key === "pnr") {
    panel.innerHTML = `<div class="metric-row" id="pnrMetrics">
      <div class="metric-box"><span class="metric-label">ECP5-85F .bit</span><span class="metric-val">765 KB</span><span class="metric-note">45,058 wrap cells · 0x5eb563f1</span></div>
      <div class="metric-box"><span class="metric-label">Route (router2, a=0.25)</span><span class="metric-val">92 iters</span><span class="metric-note">568,183 wires · 0 ov · 365.82s</span></div>
      <div class="metric-box"><span class="metric-label">Post-Route clk / cfg</span><span class="metric-val">42.94 / 108.03</span><span class="metric-note">MHz: clk +42.0% · cfg PASS @50</span></div>
      <div class="metric-box"><span class="metric-label">SKY130A Block .gds</span><span class="metric-val">2 Blocks</span><span class="metric-note">0 DRC · 0 LVS · 0 setup vio @50</span></div>
    </div>
    <p class="card-desc"><strong>Parser bottleneck eliminated:</strong> 2-stage 3:2 CSA + single-fold RFC1071 lifted <code>clk</code> from <code>30.23 → 42.94 MHz</code> (<code>23.29 ns</code>: <code>4.79 ns</code> logic, <code>17.98 ns</code> routing, <code>81</code> hops vs <code>127</code>). <strong>Next v5 path:</strong> <code>cmd_reg[51] → 10.06 ns single wire → u_crypto.vld_mem</code> (duplicate/register <code>cmd_reg</code> per table). Full-chip <code>.bit</code> is ready (<code>25-pin DCCA</code> wrapper, no devboard <code>.lpf</code>).</p>
    <div class="data-table-wrap" style="margin-top:0.75rem;"><table class="data-table">
      <thead><tr><th>SKY130A Block (LibreLane 2.4.2)</th><th>.gds Size</th><th>Die (µm) / Cells</th><th>DRC / LVS</th><th>WNS @50 MHz (SS)</th><th>Antenna / Power</th></tr></thead>
      <tbody>
        <tr><td class="mono">netcore_parser_512b</td><td class="mono">9.8 MB</td><td class="mono">560×560 · 7,205</td><td><span class="badge badge-ok">0 / 0</span></td><td class="mono">+1.065 ns (0 vio)</td><td class="mono">13 nets · 4.23 mW</td></tr>
        <tr><td class="mono">lpm_ipv4_lookup</td><td class="mono">19 MB</td><td class="mono">445×456 · 10,422</td><td><span class="badge badge-ok">0 / 0</span></td><td class="mono">+7.010 ns (0 vio)</td><td class="mono">20 nets · 11.01 mW</td></tr>
        <tr><td class="mono">netcore_x1_top (full chip)</td><td class="mono">—</td><td class="mono">16 KB beat_mem</td><td><span class="badge badge-warn">MACRO REQ</span></td><td class="mono">—</td><td class="mono">Needs 16× 1 KB SRAM</td></tr>
      </tbody></table></div>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Structure</th><th>Dimensions</th><th>Bits</th></tr></thead>
      <tbody>
        <tr><td class="mono">beat_mem (pkt_buffer_ctrl)</td><td class="mono">256 × 512</td><td class="mono">131,072 (15 DP16KD)</td></tr>
        <tr><td class="mono">tcam_acl_lookup (2 shadows)</td><td class="mono">128 × 117</td><td class="mono">14,976</td></tr>
        <tr><td class="mono">desc_mem</td><td class="mono">16 × 136</td><td class="mono">2,176</td></tr>
        <tr><td class="mono">cdc_async_fifo (FWFT)</td><td class="mono">(16 + 1) × 126</td><td class="mono">2,142 (32 DPR16X4 + reg)</td></tr>
        <tr><td class="mono">lpm_ipv4_lookup (+pipe/out)</td><td class="mono">16×47 + mask + l1/l2/out</td><td class="mono">1,456</td></tr>
        <tr><td class="mono">crypto_policy_exact</td><td class="mono">16 × 49</td><td class="mono">784</td></tr>
        <tr><td class="mono">stage1 delay regs</td><td class="mono">4 × 195</td><td class="mono">780</td></tr>
        <tr><td class="mono">stage2 delay regs</td><td class="mono">3 × 195</td><td class="mono">585</td></tr>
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
      <thead><tr><th>Check / Tool (2026-12-29 v4)</th><th>Status</th><th>Measured Result</th></tr></thead>
      <tbody>
        <tr><td>No-comment policy</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">37 code files, 0 violations</td></tr>
        <tr><td>iverilog 12.0 &amp; Verilator 5.020</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">0 warnings, 0 errors, 0 lint_off pragmas</td></tr>
        <tr><td>Yosys 0.33 check -assert</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">3,110 RTL cells, 243.23 MB, hash 89a1fe4052</td></tr>
        <tr><td>Yosys synth_ecp5 + merge_ecp5_lsr</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">17,721 LUT4, 24,369 FF, 186 L6MUX21, 814.5 MB</td></tr>
        <tr><td>nextpnr-ecp5 0.6 + ecppack (.bit)</td><td><span class="badge badge-warn">CLK &lt; 50</span></td><td class="mono">0 ov (92 iters): clk 42.94 / cfg 108.03 MHz · 765 KB .bit</td></tr>
        <tr><td>LibreLane 2.4.2 SKY130A (.gds)</td><td><span class="badge badge-ok">2 BLOCKS</span></td><td class="mono">parser (9.8 MB) &amp; lpm (19 MB): 0 DRC, 0 LVS, 0 setup vio</td></tr>
        <tr><td>Formal BMC (Z3 4.8.12 --unroll)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">6/6 (incl. formal_parser_512b d=4)</td></tr>
        <tr><td>Simulation (6 suites, 41 in top)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">106 PASS (lat=16, beats=748, drops=9, aborts=3)</td></tr>
        <tr><td>Scapy 2.8.0 vector cross-check</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">7/7 exact byte match, errors=0</td></tr>
        <tr><td>p4c / BMv2 simple_switch</td><td><span class="badge badge-warn">SKIPPED</span></td><td class="mono">No p4c image on host (untagged v1 11/11 on 2026-12-27)</td></tr>
      </tbody></table></div>`;
  } else if (key === "old") {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Area</th><th>3c41ec4 / v1</th><th>Hardened v2</th><th>Hardened v3</th><th>Hardened v4 (2026-12-29)</th></tr></thead>
      <tbody>
        <tr><td>Sim checks</td><td>104 / 88</td><td>96 (top=37)</td><td>105 (top=41)</td><td><strong>106</strong> (T1=16 cyc, B2B)</td></tr>
        <tr><td>RTL / ECP5 cells</td><td>bad_alloc / 58,660</td><td>3,168 / 47,814</td><td>3,148 / 44,803</td><td><strong>3,110 / 44,138 (814.5 MB)</strong></td></tr>
        <tr><td>nextpnr-ecp5</td><td>Not run / Inc.</td><td>31.40 / 59.69</td><td>30.23 / 151.22</td><td><strong>42.94 / 108.03 MHz (92 it)</strong></td></tr>
        <tr><td>.bit / .gds</td><td>None</td><td>None</td><td>764 KB .bit</td><td><strong>765 KB .bit + 2 SKY130 .gds</strong></td></tr>
        <tr><td>Formal BMC (Z3)</td><td>None / 4/4</td><td>5/5 PASS</td><td>5/5 PASS</td><td><strong>6/6 PASS (+parser d=4)</strong></td></tr>
        <tr><td>P4 / BMv2</td><td>SKIP / 11/11</td><td>SKIPPED</td><td>SKIPPED</td><td>SKIPPED (untagged baseline)</td></tr>
      </tbody></table></div>`;
  } else if (key === "bmv2") {
    panel.innerHTML = `<pre class="code-block">2026-12-29 host: SKIPPED (p4c / simple_switch / p4lang/p4c:latest absent)
Note: p4/netcore_x1.p4 remains the untagged baseline (802.1Q sync pending p4c host).
Last full run (2026-12-27, p4c 1.2.5.20):
PASS: simple_switch_CLI loaded p4/rules_bmv2.txt cleanly
PASS: BMv2 forwarded exact count 7 (all 4 drop cases suppressed)
[0.0] T1_plain_tcp     → offload_flags=0x0  FORWARD byte-exact (74 B)
[1.0] T2_anomaly       → offload_flags=0x2  FORWARD byte-exact (74 B)
[2.0] T2b_crypto       → offload_flags=0x1  FORWARD byte-exact (74 B)
[3.0] T11_full_inline  → offload_flags=0x3  FORWARD byte-exact (74 B)
[4.0] T4_ttl1_drop     → mark_to_drop
[5.0] T10_lpm_miss     → mark_to_drop
[6.0] T5_arp_drop      → mark_to_drop
[7.0] T_icmp           → offload_flags=0x0  FORWARD byte-exact (62 B)
[8.0] T_udp_mtu_1514   → offload_flags=0x0  FORWARD byte-exact (1514 B)
[9.0] T_ipv4_frag      → offload_flags=0x0  FORWARD byte-exact (74 B)
[10.0] T_bad_csum      → mark_to_drop (checksum_error != 0)</pre>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Item</th><th>Status</th><th>Reason</th></tr></thead>
      <tbody>
        <tr><td>5 nm / 1 GHz / 800 Gbps / 1.6 Tbps</td><td><span class="badge badge-drop">REMOVED</span></td><td>No foundry PDK, EDA license, or STA sign-off</td></tr>
        <tr><td>250 MHz timing closure on ECP5</td><td><span class="badge badge-warn">42.94 MHz</span></td><td>cmd_reg[51]→u_crypto crit (dup reg in v5); full-chip SKY130 .gds needs 16× 1 KB SRAM macros + antenna diodes</td></tr>
        <tr><td>112G PAM4 SerDes / PCIe Gen6 PHY</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Commercial hard IP; AXI-Stream 512b + s_tuser is boundary</td></tr>
        <tr><td>AES-GCM-256 / ChaCha20 cipher</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[0] steering bit is modeled</td></tr>
        <tr><td>Count-Min Sketch / INT8 AI anomaly</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[1] steering bit is modeled</td></tr>
        <tr><td>48 MB SRAM VOQ / WFQ / ECN / PFC</td><td><span class="badge badge-drop">REMOVED</span></td><td>Single 16 KB (256×512b) store-and-forward buffer only</td></tr>
        <tr><td>QinQ (0x88A8 / double 802.1Q)</td><td><span class="badge badge-warn">DROPPED</span></td><td>Single-tag 802.1Q passes; QinQ and &gt;16,384 B abort safely</td></tr>
        <tr><td>P4_16 802.1Q sync &amp; BMv2 re-run</td><td><span class="badge badge-warn">PENDING</span></td><td>p4c / simple_switch absent on 2026-12-29 host</td></tr>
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

initMarquee();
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
