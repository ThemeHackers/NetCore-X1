const STAGE_W = 1680;
const STAGE_H = 700;
const NODE_W = 178;
const NODE_H = 84;

const MODULES = [
  { name: "netcore_parser_512b", badge: "288b slice", kind: "ok", desc: "Contiguous tkeep, RFC 1812 IPv4 checksum check, IHL=5, fragment offset guard, zero stale PHV.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="6" y="14" width="60" height="30" stroke="currentColor" fill="none"/><text x="36" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">HDR 288b</text><path d="M66 29h24" stroke="currentColor"/><rect x="90" y="10" width="94" height="38" stroke="#c026d3" fill="none"/><text x="137" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">RFC1812</text><text x="137" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">1-cyc check</text><path d="M184 29h24" stroke="currentColor"/><rect x="208" y="14" width="66" height="30" stroke="currentColor" fill="none"/><text x="241" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">PHV 194b</text></svg>' },
  { name: "tcam_acl_lookup", badge: "4×16 banked", kind: "ok", desc: "64 active rules × 2 shadows, balanced 3-stage priority tree, valid=0 delete, packed reset.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="8" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="8" y="32" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="8" width="44" height="18" stroke="currentColor" fill="none"/><rect x="62" y="32" width="44" height="18" stroke="currentColor" fill="none"/><path d="M106 17h36M106 41h36M142 17v24M142 29h32" stroke="currentColor"/><rect x="174" y="16" width="42" height="26" stroke="#c026d3" fill="none"/><text x="195" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">L1-L3</text><path d="M216 29h20" stroke="currentColor"/><text x="256" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">idx[5:0]</text></svg>' },
  { name: "lpm_ipv4_lookup", badge: "0 ROM bits", kind: "ok", desc: "16 prefixes with parallel CIDR mask comparators (plen > b); eliminates Yosys share blowup.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="48" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">16×CIDR</text><text x="48" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">plen &gt; mb</text><path d="M86 29h40" stroke="currentColor"/><rect x="126" y="14" width="66" height="30" stroke="currentColor" fill="none"/><text x="159" y="33" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">max plen</text><path d="M192 29h26" stroke="currentColor"/><text x="246" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">egress[7:0]</text></svg>' },
  { name: "pkt_buffer_ctrl", badge: "15 DP16KD", kind: "ok", desc: "Zero-copy 64×512b (4 KB) sync-read BRAM, 16 slots, rd_wr_hazard guard, beat_full backpressure.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="10" y="10" width="90" height="38" stroke="#c026d3" fill="none"/><text x="55" y="27" font-size="9" text-anchor="middle" fill="currentColor" font-family="monospace">BRAM 64×512</text><text x="55" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">15 DP16KD</text><path d="M100 29h32" stroke="currentColor"/><rect x="132" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="170" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">free-list</text><text x="170" y="40" font-size="8" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">16 slots</text><path d="M208 29h24" stroke="currentColor"/><text x="255" y="32" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">rd_data_q</text></svg>' },
  { name: "netcore_ma_stage2_lpm", badge: "RFC 1624", kind: "ok", desc: "MAC swap, TTL-1, incremental checksum, standalone TTL<=1 guard, emits compact 135b descriptor.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="68" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">~(~HC + ~m + m\')</text><path d="M124 29h32" stroke="currentColor"/><rect x="156" y="12" width="112" height="34" stroke="currentColor" fill="none"/><text x="212" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">DESC 135b + drop</text></svg>' },
  { name: "crypto_policy_exact", badge: "tag bit 0", kind: "warn", desc: "16-entry exact {dst_ip, dport} steering table. Sets policy tag only; no cipher engine inside.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="16" y="12" width="100" height="34" stroke="currentColor" fill="none"/><text x="66" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">{ip, dport} × 16</text><path d="M116 29h38" stroke="currentColor"/><rect x="154" y="12" width="108" height="34" stroke="currentColor" stroke-dasharray="4 2" fill="none"/><text x="208" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">OR flags[0]</text></svg>' },
  { name: "cdc_async_fifo", badge: "126b × 16", kind: "ok", desc: "Gray-code pointers + 2-FF sync across cfg_clk → clk. Z3 BMC proved single-bit transitions.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="50" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">cfg_clk</text><path d="M88 29h20" stroke="currentColor"/><rect x="108" y="8" width="64" height="42" stroke="#c026d3" fill="none"/><text x="140" y="27" font-size="8" text-anchor="middle" fill="currentColor" font-family="monospace">Gray</text><text x="140" y="40" font-size="7.5" text-anchor="middle" fill="currentColor" opacity=".7" font-family="monospace">2-FF sync</text><path d="M172 29h20" stroke="currentColor"/><rect x="192" y="10" width="76" height="38" stroke="currentColor" fill="none"/><text x="230" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">clk</text></svg>' },
  { name: "netcore_deparser_512b", badge: "zero-copy", kind: "ok", desc: "Patches DMAC/SMAC/TTL/csum via wire concat on beat 0 from BRAM; discards dropped slots.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="12" y="12" width="84" height="34" stroke="currentColor" fill="none"/><text x="54" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">beat0 BRAM</text><path d="M96 29h24" stroke="currentColor"/><rect x="120" y="12" width="66" height="34" stroke="currentColor" fill="none"/><text x="153" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">patch</text><path d="M186 29h24" stroke="currentColor"/><rect x="210" y="12" width="58" height="34" stroke="currentColor" fill="none"/><text x="239" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">AXI-S</text></svg>' },
  { name: "netcore_x1.p4", badge: "BMv2 PASS", kind: "ok", desc: "Compiled by p4c 1.2.5.20; 11/11 packets diffed cleanly via simple_switch + rules_bmv2.txt.", svg: '<svg width="100%" height="58" viewBox="0 0 280 58"><rect x="14" y="12" width="72" height="34" stroke="currentColor" fill="none"/><text x="50" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">p4c 1.2.5</text><path d="M86 29h28" stroke="currentColor"/><rect x="114" y="12" width="76" height="34" stroke="#c026d3" fill="none"/><text x="152" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">BMv2 7/4</text><path d="M190 29h28" stroke="currentColor"/><text x="244" y="33" font-size="8.5" text-anchor="middle" fill="currentColor" font-family="monospace">0 errs</text></svg>' }
];

const FPGA_METRICS = [
  { label: "TRELLIS_FF", before: 56383, after: 24648, max: 83640, delta: "-56.3%" },
  { label: "LUT4", before: 52274, after: 29973, max: 83640, delta: "-42.7%" },
  { label: "Total Cells", before: 113628, after: 58660, max: 120000, delta: "-48.4%" },
  { label: "DP16KD BRAM", before: 0, after: 15, max: 208, delta: "+15 blocks" },
  { label: "Peak RAM (MB)", before: 4045.76, after: 2012.45, max: 4500, delta: "-50.3%" }
];

const SEARCH_INDEX = [
  { title: "Concept & Engineering Philosophy", desc: "100GbE 148.81 Mpps line-rate math, evolution, 6 invariants", href: "#concept" },
  { title: "Interactive n8n Node Graph", desc: "Draggable 15-node RTL workflow canvas with animated packet flow", href: "#nodes" },
  { title: "Bitfield Layouts (PHV / DESC / CMD)", desc: "Exact offsets: PHV 194b, DESC 135b, CMD 126b from netcore_pkg.vh", href: "#deep-dive", tab: ["deepTabs", "bitfields"] },
  { title: "13-Cycle Pipeline Timing", desc: "Cycle-by-cycle valid pulse alignment from beat-0 to egress", href: "#deep-dive", tab: ["deepTabs", "timing"] },
  { title: "Clock Domains & CDC Protocol", desc: "cfg_clk → clk Gray-code FIFO, 2-FF sync, shadow-bank swap", href: "#deep-dive", tab: ["deepTabs", "cdc"] },
  { title: "External IP Boundary & Limits", desc: "CMAC/RS-FEC, PCIe DMA, MTU > 4,096 B, unverified MTBF", href: "#deep-dive", tab: ["deepTabs", "boundary"] },
  { title: "Module Catalog Strip", desc: "9 key RTL & P4_16 blocks with micro-diagrams", href: "#modules" },
  { title: "Packet Pipeline Simulator", desc: "Interactive 13-cycle simulator synced with Node Graph", href: "#simDemo" },
  { title: "RFC 1624 Checksum Calculator", desc: "T8 edges 0xFEFF, 0xFFFF, 0x0000 verified vs RFC 791", href: "#csumDemo" },
  { title: "ECP5-85F Synthesis Report", desc: "Yosys 0.33 BRAM refactor: 56,383 → 24,648 FFs, 15 DP16KD", href: "#fpga" },
  { title: "CDC Command Word Encoder", desc: "126-bit async FIFO format with explicit valid bit [123]", href: "#cdcDemo" },
  { title: "Current Proof Matrix", desc: "89 sim checks, 4/4 Z3 BMC, BMv2 11/11, Verilator 0 warn", href: "#verification" },
  { title: "Old vs New Proof Comparison", desc: "Commit 3c41ec4 vs current verified session", href: "#verification", tab: ["verifyTabs", "old"] },
  { title: "BMv2 Packet-Level Trace", desc: "p4c 1.2.5.20 + simple_switch offload_flags log", href: "#verification", tab: ["verifyTabs", "bmv2"] },
  { title: "Not Implemented / Out of Scope", desc: "No 5 nm / 800G / SerDes / AES-GCM / CMS / RISC-V claims", href: "#verification", tab: ["verifyTabs", "oos"] }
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
    id: "cfg_host", name: "Host / cfg_clk", sub: "126b cmd write", cat: "cdc", icon: "cdc", domain: "cfg_clk", cyc: "async",
    x: 276, y: 60, file: "external → netcore_x1_top.v", storage: "0 b (port)", proof: "Boundary",
    desc: "External control-plane driver on cfg_clk pushes 126-bit install, delete (valid=0), or shadow-bank swap words into cdc_async_fifo.",
    ports: [["IN", "cdc_wr_en", "1b"], ["IN", "cdc_wr_data", "126b"], ["OUT", "cdc_wr_full", "1b"]],
    invariants: ["Wait while cdc_wr_full == 1", "No CPU / PCIe DMA controller inside RTL", "External reset sync required for cfg_rst_n"]
  },
  {
    id: "cdc_fifo", name: "cdc_async_fifo", sub: "126b × 16 Gray", cat: "cdc", icon: "cdc", domain: "cfg_clk → clk", cyc: "2-FF sync",
    x: 512, y: 60, file: "rtl/cdc_async_fifo.v", storage: "2,016 b (FF)", proof: "Z3 d=20 PASS",
    desc: "Dual-clock Gray-code asynchronous FIFO bridging cfg_clk to clk. Uses 2-FF synchronizers for read/write pointers; async-read register array synthesizes to FFs.",
    ports: [["IN", "wr_en / wr_data", "126b"], ["OUT", "wr_full", "1b"], ["IN", "rd_en", "1b"], ["OUT", "rd_data / rd_empty", "126b"]],
    invariants: ["Single-bit Gray transition proved by Z3 BMC (d=20)", "No overflow/underflow under tb_cdc C1–C6b", "Analog metastability MTBF is unverified"]
  },
  {
    id: "cmd_dec", name: "CMD Decoder", sub: "kind[125:124] valid", cat: "cdc", icon: "cdc", domain: "clk", cyc: "+1 cyc",
    x: 748, y: 60, file: "rtl/netcore_x1_top.v", storage: "127 b reg", proof: "tb_top PASS",
    desc: "Latches one 126-bit word whenever !fifo_rd_empty && !cmd_pending. Decodes zero-waste union with explicit cmd_valid = cmd_reg[123] for install and delete.",
    ports: [["IN", "fifo_rd_data", "126b"], ["OUT", "cfg_tcam_we / swap", "1b"], ["OUT", "cfg_lpm_we / cry_we", "1b"], ["OUT", "cmd_valid", "1b"]],
    invariants: ["0 unused bits in CMD_W = 126b", "kind: 0=TCAM, 1=SWAP, 2=LPM, 3=CRYPTO", "One-cycle strobe per decoded table command"]
  },
  {
    id: "axis_in", name: "AXI-S Ingress", sub: "512b @ 250 MHz", cat: "io", icon: "io", domain: "clk", cyc: "t = 0",
    x: 40, y: 252, file: "rtl/netcore_x1_core.v", storage: "75 b state", proof: "BP1/BP2 PASS",
    desc: "512-bit AXI-Stream boundary from external 100GbE MAC/CMAC. Computes in_keep_cnt, tracks beat_is_first, and enforces registered no-loop backpressure.",
    ports: [["IN", "s_tvalid / s_tlast", "1b"], ["IN", "s_tdata / s_tkeep", "512b / 64b"], ["OUT", "s_tready", "1b"]],
    invariants: ["s_tready = ~beat_full & (~first | ~alloc_empty)", "Never depends combinationally on m_tready", "512b × 250 MHz = 128 Gbps raw target"]
  },
  {
    id: "parser", name: "netcore_parser", sub: "288b slice · RFC1812", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+1 cyc",
    x: 276, y: 252, file: "rtl/netcore_parser_512b.v", storage: "195 b PHV reg", proof: "24 checks PASS",
    desc: "Single-cycle beat-0 parser reading only the 288-bit live header slice. Checks contiguous tkeep, totalLen>=20, ver==4 & ihl==5, non-initial fragments, and RFC 1812 checksum.",
    ports: [["IN", "s_hdr_data", "288b"], ["IN", "s_tkeep / s_tlast", "64b / 1b"], ["IN", "s_pkt_ptr", "4b"], ["OUT", "phv_valid / phv", "194b"]],
    invariants: ["Non-IPv4 / VLAN 0x8100 / IHL!=5 sets parse_drop", "fragOffset!=0 clears l4_valid and dport", "Zero stale metadata across back-to-back frames"]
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
    x: 748, y: 252, file: "rtl/netcore_ma_stage1_acl.v", storage: "776 b delay", proof: "Z3 d=8 PASS",
    desc: "Matches TCAM latency (TCAM_LATENCY=4) via 4×194b delay shift registers. Enforces TTL<=1 early drop, drop-lock, and OR-only anomaly tag bit 1.",
    ports: [["IN", "in_phv", "194b"], ["IN", "tcam_hit / op / off", "1/2/2b"], ["OUT", "out_phv", "194b"]],
    invariants: ["TTL<=1 overrides ACL offload with drop=1", "parse_drop locks drop=1 and suppresses flags", "offload_flags uses OR-only accumulation"]
  },
  {
    id: "lpm", name: "lpm_ipv4_lookup", sub: "16 CIDR · 0 ROM", cat: "table", icon: "table", domain: "clk", cyc: "+1 cyc",
    x: 984, y: 252, file: "rtl/lpm_ipv4_lookup.v", storage: "752 b", proof: "tb_stage2 PASS",
    desc: "16-entry flat-packed register LPM (plen 0–32). Parallel mask comparator e_mask[31-mb] = (e_plen > mb) eliminates 16 ROM cells that blew up Yosys share pass.",
    ports: [["IN", "lookup_ip", "32b"], ["IN", "cfg_we / prefix / plen", "32/6b"], ["OUT", "hit_o / egress_o", "1/8b"]],
    invariants: ["0 ROM bits in Yosys RTL check", "Longest prefix wins; lowest index breaks ties", "vld_mem resets cleanly; valid=0 deletes prefix"]
  },
  {
    id: "stage2", name: "ma_stage2_lpm", sub: "MAC · RFC 1624", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+2 cyc",
    x: 1220, y: 252, file: "rtl/netcore_ma_stage2_lpm.v", storage: "388 b delay", proof: "Z3 d=6 PASS",
    desc: "Swaps DMAC/SMAC, decrements TTL-1, updates IPv4 header checksum via RFC 1624 end-around carry, and packs the compact 135b deparser descriptor.",
    ports: [["IN", "in_phv", "194b"], ["IN", "lpm_hit / egress", "1/8b"], ["OUT", "out_desc", "135b"], ["OUT", "out_ip/dport/l4v", "49b"]],
    invariants: ["Standalone TTL<=1 guard prevents underflow", "LPM miss drops packet and zeroes egress", "T8 carry edges FEFF/FFFF/0000 match RFC 791"]
  },
  {
    id: "crypto", name: "crypto_policy", sub: "16 exact · tag[0]", cat: "table", icon: "table", domain: "clk", cyc: "+1 cyc",
    x: 1456, y: 252, file: "rtl/crypto_policy_exact.v", storage: "784 b", proof: "tb_top PASS",
    desc: "16-entry flat-packed exact {dst_ip, dport} policy table. Gated by lookup_l4_valid so non-initial IPv4 fragments never trigger crypto tagging. Steering bit only — no cipher engine.",
    ports: [["IN", "lookup_ip / dport", "32/16b"], ["IN", "lookup_l4_valid", "1b"], ["OUT", "hit_o / valid_o", "1b"]],
    invariants: ["Sets policy tag bit 0 only (no AES-GCM/ChaCha20)", "Cleared on fragments (l4_valid == 0)", "Resettable vld_mem supports valid=0 delete"]
  },
  {
    id: "stage3", name: "Stage 3 Reg", sub: "OR offload[0]", cat: "pipe", icon: "pipe", domain: "clk", cyc: "+2 cyc",
    x: 1456, y: 408, file: "rtl/netcore_x1_core.v", storage: "272 b reg", proof: "tb_top PASS",
    desc: "1-cycle delay alignment for crypto_policy_exact plus final drop-lock enforcement: zeroes egress_port on drop, otherwise ORs OFFLOAD_CRYPTO (2'b01) on hit.",
    ports: [["IN", "s2_desc", "135b"], ["IN", "cry_valid / cry_hit", "1b"], ["OUT", "s3_desc / s3_valid", "135b"]],
    invariants: ["Preserves anomaly bit 1 from Stage 1", "T11 hits both tables → offload_flags = 2'b11", "Drops never receive offload policy tags"]
  },
  {
    id: "desc_fifo", name: "desc_mem FIFO", sub: "16 × 135b queue", cat: "pipe", icon: "pipe", domain: "clk", cyc: "queue",
    x: 1220, y: 408, file: "rtl/netcore_x1_core.v", storage: "2,160 b", proof: "SAT1–SAT2 PASS",
    desc: "16-deep descriptor FIFO decoupling Stage 3 output from deparser drain. Down 83.1% from the old 801b descriptor that duplicated beat 0.",
    ports: [["IN", "s3_desc / s3_valid", "135b"], ["IN", "dep_ready", "1b"], ["OUT", "desc_mem[rptr]", "135b"]],
    invariants: ["Cannot overflow: tied 1:1 to 16 buffer slots", "Simultaneous push+pop handled cleanly", "No raw 512b payload stored inside"]
  },
  {
    id: "pkt_buf", name: "pkt_buffer_ctrl", sub: "64×512 · 15 DP16KD", cat: "bram", icon: "bram", domain: "clk", cyc: "BRAM 1W1R",
    x: 40, y: 554, file: "rtl/pkt_buffer_ctrl.v", storage: "32,768 b BRAM", proof: "Z3 d=20 · ECP5",
    desc: "True zero-copy 4 KB store-and-forward buffer inferred as 15 DP16KD BRAM blocks on ECP5-85F (down from 56,383 FFs to 24,648 FFs). Uses rd_data_q, rd_prefetched, and rd_wr_hazard protection.",
    ports: [["IN", "wr_en / wr_data", "512b"], ["OUT", "beat_full / alloc_empty", "1b"], ["OUT", "alloc_ptr / head_ptr", "4b"], ["OUT", "rd_data_q / rd_valid", "512b"]],
    invariants: ["Covers full 1,514 B / 1,522 B MTU (24 beats)", "Frames > 4,096 B exceed default depth", "Z3 BMC proved slot/beat bounds at d=20"]
  },
  {
    id: "deparser", name: "deparser_512b", sub: "Patch beat0 + emit", cat: "pipe", icon: "pipe", domain: "clk", cyc: "13 cyc total",
    x: 1220, y: 554, file: "rtl/netcore_deparser_512b.v", storage: "FSM + 512b", proof: "tb_top PASS",
    desc: "Waits for committed BRAM head, pops beat 0 in S_WAITBUF, patches DMAC/SMAC/TTL/csum via pure wire concat, streams payload beats, or silently discards and frees dropped slots.",
    ports: [["IN", "in_desc", "135b"], ["IN", "buf_rd_data / valid", "512b"], ["OUT", "buf_pop / buf_free", "1b"], ["OUT", "m_tvalid / m_tdata", "512b"]],
    invariants: ["Pure wire concat patched_beat0_c (no BLKSEQ)", "Drops free every beat without asserting m_tvalid", "S_FREE returns slot strictly once per packet"]
  },
  {
    id: "axis_out", name: "AXI-S Egress", sub: "512b patched out", cat: "io", icon: "io", domain: "clk", cyc: "exit",
    x: 1456, y: 554, file: "rtl/netcore_x1_core.v", storage: "0 b (port)", proof: "beats=130",
    desc: "512-bit AXI-Stream egress port connecting to external MAC/CMAC TX or host DMA. tb_netcore_x1_top verified exact beats=130 and drops=5 across all 29 checks.",
    ports: [["OUT", "m_tvalid / m_tlast", "1b"], ["OUT", "m_tdata / m_tkeep", "512b / 64b"], ["IN", "m_tready", "1b"]],
    invariants: ["T1 first-beat latency measured = 13 cycles", "Matches BMv2 simple_switch byte-for-byte (7/7)", "BP2 verified zero data loss when m_tready=0"]
  }
];

const EDGES = [
  { id: "e_cfg_cdc", from: "cfg_host", fp: "r", to: "cdc_fifo", tp: "l", layer: "cdc", label: "126b" },
  { id: "e_cdc_dec", from: "cdc_fifo", fp: "r", to: "cmd_dec", tp: "l", layer: "cdc", label: "rd_data" },
  { id: "e_dec_tcam", from: "cmd_dec", fp: "b", to: "tcam", tp: "t", layer: "cdc", label: "tcam/swap" },
  { id: "e_dec_lpm", from: "cmd_dec", fp: "b", to: "lpm", tp: "t", layer: "cdc", label: "lpm_we" },
  { id: "e_dec_cry", from: "cmd_dec", fp: "b", to: "crypto", tp: "t", layer: "cdc", label: "cry_we" },

  { id: "e_in_buf", from: "axis_in", fp: "b", to: "pkt_buf", tp: "t", layer: "bram", label: "wr 512b" },
  { id: "e_buf_bp", from: "pkt_buf", fp: "t", to: "axis_in", tp: "b", layer: "bp", label: "full/empty", offset: -36 },
  { id: "e_buf_ptr", from: "pkt_buf", fp: "r", to: "parser", tp: "b", layer: "bram", label: "ptr[3:0]" },
  { id: "e_buf_dep", from: "pkt_buf", fp: "r", to: "deparser", tp: "l", layer: "bram", label: "rd_data_q 512b" },

  { id: "e_in_par", from: "axis_in", fp: "r", to: "parser", tp: "l", layer: "data", label: "hdr 288b" },
  { id: "e_par_tcam", from: "parser", fp: "r", to: "tcam", tp: "l", layer: "meta", label: "key 56b" },
  { id: "e_tcam_s1", from: "tcam", fp: "r", to: "stage1", tp: "l", layer: "meta", label: "op/off" },
  { id: "e_par_s1", from: "parser", fp: "t", to: "stage1", tp: "t", layer: "meta", label: "PHV 194b", arc: -56 },
  { id: "e_s1_lpm", from: "stage1", fp: "r", to: "lpm", tp: "l", layer: "meta", label: "dst_ip" },
  { id: "e_lpm_s2", from: "lpm", fp: "r", to: "stage2", tp: "l", layer: "meta", label: "egress" },
  { id: "e_s2_cry", from: "stage2", fp: "r", to: "crypto", tp: "l", layer: "meta", label: "ip/port/l4v" },
  { id: "e_cry_s3", from: "crypto", fp: "b", to: "stage3", tp: "t", layer: "meta", label: "cry_hit" },
  { id: "e_s2_s3", from: "stage2", fp: "b", to: "stage3", tp: "l", layer: "meta", label: "DESC 135b" },
  { id: "e_s3_fifo", from: "stage3", fp: "l", to: "desc_fifo", tp: "r", layer: "meta", label: "135b" },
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
  if (activeLayer === "cdc") return ["cfg_host", "cdc_fifo", "cmd_dec", "tcam", "lpm", "crypto"].includes(id);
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
  nodeLiveMap = {
    cfg_host: { cls: "", badge: "IDLE", detail: "No pending cfg write; active shadow unchanged." },
    cdc_fifo: { cls: "", badge: "EMPTY", detail: "Gray rd/wr pointers aligned; 0 queued commands." },
    cmd_dec: { cls: "", badge: "IDLE", detail: "cmd_pending=0; monitoring fifo_rd_empty." },
    axis_in: { cls: "state-pass", badge: "ACCEPT", detail: `Beat 0 accepted (${r.etype}, IHL=${r.ihl}, TTL=${r.ttl_in})` },
    pkt_buf: { cls: "state-bram", badge: "ZERO-COPY", detail: "Beat 0..N written to 64×512 BRAM; ptr allocated to parser." },
    parser: { cls: r.parse_drop ? "state-drop" : "state-pass", badge: r.parse_drop ? "PDROP" : (r.l4_valid ? "L4 OK" : "L4=0"), detail: r.parse_drop ? "Header check failed (trunc / non-IPv4 / bad csum)" : `Parsed dst=${r.dst_ip} dport=${r.l4_dport_effective} l4_valid=${r.l4_valid}` },
    tcam: { cls: r.tcam_hit && !r.parse_drop ? "state-tag" : (r.parse_drop ? "state-drop" : "state-pass"), badge: r.tcam_hit && !r.parse_drop ? `HIT #${r.tcam_idx}` : "MISS", detail: r.tcam_hit ? `Balanced 3-stage match idx=${r.tcam_idx} → OFFLOAD 2'b10` : "No active TCAM rule matched 56b key." },
    stage1: { cls: (r.parse_drop || r.ttl_in <= 1) ? "state-drop" : (r.tcam_hit ? "state-tag" : "state-pass"), badge: (r.parse_drop || r.ttl_in <= 1) ? "DROP" : (r.tcam_hit ? "OR 10" : "PASS"), detail: r.s1Reason },
    lpm: { cls: r.lpm_hit ? "state-pass" : "state-drop", badge: r.lpm_hit ? "/24 → p7" : "MISS", detail: r.lpm_hit ? "Matched 10.0.0.0/24 → egress_port = 7" : "No prefix matched destination IP." },
    stage2: { cls: r.decision === "DROP" ? "state-drop" : "state-pass", badge: r.decision === "DROP" ? "LOCK" : `TTL=${r.ttl_out}`, detail: r.decision === "DROP" ? `drop-lock active (${r.s2Reason})` : `MAC swap, TTL ${r.ttl_in}→${r.ttl_out}, csum ${r.ipv4_csum_out_rfc1624}` },
    crypto: { cls: r.cry_hit && r.decision !== "DROP" ? "state-tag" : (r.decision === "DROP" ? "state-drop" : "state-pass"), badge: r.cry_hit && r.decision !== "DROP" ? "TAG 01" : "MISS", detail: r.cry_hit ? (r.decision === "DROP" ? "Suppressed by drop-lock" : "Exact {dst_ip, dport} hit → OR bit 0") : (r.l4_valid ? "No exact crypto policy hit" : "Gated off (l4_valid=0)") },
    stage3: { cls: r.decision === "DROP" ? "state-drop" : (r.offload !== 0 ? "state-tag" : "state-pass"), badge: r.decision === "DROP" ? "EGR=0" : r.offload_flags, detail: `Final descriptor offload_flags=${r.offload_flags}, egress=${r.egress_port}` },
    desc_fifo: { cls: r.decision === "DROP" ? "state-drop" : "state-pass", badge: "135b", detail: "1 descriptor queued matching 1 allocated BRAM slot." },
    deparser: { cls: r.decision === "DROP" ? "state-drop" : "state-pass", badge: r.decision === "DROP" ? "DISCARD" : "PATCH", detail: r.decision === "DROP" ? "Pops and frees all beats without emitting m_tvalid." : "Reads beat 0 from BRAM, wire-concats DMAC/SMAC/TTL/csum." },
    axis_out: { cls: r.decision === "DROP" ? "state-drop" : "state-pass", badge: r.decision === "DROP" ? "SUPPRESS" : `FWD p${r.egress_port}`, detail: r.decision === "DROP" ? "Frame dropped silently (m_tvalid stays 0)." : `Emitted patched frame on egress_port=${r.egress_port} (~13 cycles).` }
  };

  activeEdgeIds = new Set(["e_in_buf", "e_buf_ptr", "e_in_par", "e_par_tcam", "e_tcam_s1", "e_par_s1", "e_s1_lpm", "e_lpm_s2", "e_s2_cry", "e_cry_s3", "e_s2_s3", "e_s3_fifo", "e_fifo_dep"]);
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
    cfg_host: { cls: "state-cdc", badge: "WRITE", detail: "Writes 126'h1000... (kind=2'd1 SWAP) on cfg_clk." },
    cdc_fifo: { cls: "state-cdc", badge: "2-FF SYNC", detail: "Gray pointer crosses cfg_clk → clk safely." },
    cmd_dec: { cls: "state-cdc", badge: "SWAP=1", detail: "Pulses dec_swap for 1 clk cycle on valid word." },
    tcam: { cls: "state-cdc", badge: "FLIP BANK", detail: "active_shadow toggles atomically on single posedge clk." },
    lpm: { cls: "", badge: "UNCHANGED", detail: "Receives cfg_lpm_we on kind=2'd2 with valid[123]." },
    crypto: { cls: "", badge: "UNCHANGED", detail: "Receives cfg_crypto_we on kind=2'd3 with valid[123]." }
  };
  activeEdgeIds = new Set(["e_cfg_cdc", "e_cdc_dec", "e_dec_tcam", "e_dec_lpm", "e_dec_cry"]);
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
        const color = lastSimSnapshot?.decision === "DROP" ? "#f87171" : (lastSimSnapshot?.offload ? "#fbbf24" : "#c026d3");
        animateEdges([...activeEdgeIds], color);
      }
    });
  });

  document.getElementById("flowPlayBtn").addEventListener("click", () => {
    const color = lastSimSnapshot?.decision === "DROP" ? "#f87171" : (activeEdgeIds.has("e_cfg_cdc") ? "#fbbf24" : "#c026d3");
    animateEdges([...activeEdgeIds], color);
  });

  window.addEventListener("resize", fitGraph);
}

const PRESETS = {
  t1: { ip: "10.0.0.5", dport: 1234, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", frag: false, badCsum: false, trunc: false },
  t11: { ip: "10.0.0.7", dport: 8080, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", frag: false, badCsum: false, trunc: false },
  t4: { ip: "10.0.0.1", dport: 80, proto: "6", ttl: 1, etype: "0x0800", ihl: "5", frag: false, badCsum: false, trunc: false },
  frag: { ip: "10.0.0.7", dport: 8080, proto: "6", ttl: 64, etype: "0x0800", ihl: "5", frag: true, badCsum: false, trunc: false }
};

function runPipelineSim() {
  const ipStr = document.getElementById("simDstIp").value;
  const dstIp = parseIpv4(ipStr);
  const dport = Math.max(0, Math.min(65535, Number(document.getElementById("simDport").value) || 0));
  const proto = Number(document.getElementById("simProto").value);
  const ttl = Math.max(0, Math.min(255, Number(document.getElementById("simTtl").value) || 0));
  const etype = document.getElementById("simEtype").value;
  const ihl = Number(document.getElementById("simIhl").value);
  const frag = document.getElementById("simFrag").checked;
  const badCsum = document.getElementById("simBadCsum").checked;
  const trunc = document.getElementById("simTrunc").checked;

  const isIpv4 = etype === "0x0800" && ihl === 5 && dstIp !== null;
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
    s1Reason = parseDrop ? "drop-lock" : "early-drop (TTL<=1)";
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
    s2Reason = s1Reason !== "pass" && parseDrop ? "drop-lock" : (!lpmHit ? "LPM miss drop" : "drop-lock");
  }

  let cryHit = false;
  if (!drop && l4Valid && ((ipStr.trim() === "10.0.0.1" && effDport === 443) || (ipStr.trim() === "10.0.0.7" && effDport === 8080))) {
    cryHit = true;
    offload |= 1;
  }

  const stages = [
    { name: "Parser", cyc: "+1", cls: parseDrop ? "state-drop" : "state-pass", note: parseDrop ? "parse_drop" : (l4Valid ? "L4 valid" : "L4=0") },
    { name: "TCAM 4×16", cyc: "+3", cls: tcamHit && !drop ? "state-tag" : (drop ? "state-drop" : "state-pass"), note: tcamHit ? `idx=${tcamIdx}` : "miss" },
    { name: "Stage1 ACL", cyc: "+4", cls: (parseDrop || ttl <= 1) ? "state-drop" : (tcamHit ? "state-tag" : "state-pass"), note: s1Reason },
    { name: "LPM + S2", cyc: "+2", cls: drop ? "state-drop" : "state-pass", note: s2Reason },
    { name: "Crypto Tag", cyc: "+2", cls: drop ? "state-drop" : (cryHit ? "state-tag" : "state-pass"), note: cryHit && !drop ? "OR 0b01" : "none" },
    { name: "Deparser", cyc: "13 cyc", cls: drop ? "state-drop" : "state-pass", note: drop ? "discard slot" : `emit p${egress}` }
  ];

  document.getElementById("pipeStrip").innerHTML = stages.map(s => `
    <div class="pipe-node ${s.cls}">
      <span class="pipe-name">${s.name}</span>
      <span class="pipe-cyc">${s.cyc} · ${s.note}</span>
    </div>`).join("");

  const flagsBin = offload.toString(2).padStart(2, "0");
  document.getElementById("simBadges").innerHTML = `
    <span class="badge ${drop ? "badge-drop" : "badge-ok"}">${drop ? "DROP" : "FORWARD"}</span>
    <span class="badge">offload_flags = 2'b${flagsBin}</span>
    <span class="badge">egress_port = ${egress}</span>
    <span class="badge">latency = 13 cycles</span>`;

  const result = {
    decision: drop ? "DROP" : "FORWARD",
    parse_drop: parseDrop,
    l4_valid: l4Valid,
    l4_dport_effective: effDport,
    tcam_hit: tcamHit,
    tcam_idx: tcamIdx,
    offload_flags: `2'b${flagsBin}`,
    egress_port: egress,
    ttl_in: ttl,
    ttl_out: ttlOut,
    ipv4_csum_in: hex4(csumIn),
    ipv4_csum_out_rfc1624: hex4(csumOut),
    mac_swapped: !drop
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
          <strong class="card-title">PHV_W = 194 bits (was 801b, −75.8%)</strong>
          <span class="badge badge-ok">rtl/netcore_pkg.vh</span>
        </div>
        <div class="bf-bar">
          <div class="bf-seg bf-c1" style="flex:4"><strong>PTR</strong><span>193:190 (4b)</span></div>
          <div class="bf-seg bf-c3" style="flex:8"><strong>EGR</strong><span>189:182 (8b)</span></div>
          <div class="bf-seg bf-c4" style="flex:4"><strong>OFF</strong><span>181:180</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>DPORT</strong><span>179:164 (16b)</span></div>
          <div class="bf-seg bf-c2" style="flex:16"><strong>CSUM</strong><span>163:148 (16b)</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>PROTO</strong><span>147:140</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>TTL</strong><span>139:132</span></div>
          <div class="bf-seg bf-c1" style="flex:32"><strong>IP_DST</strong><span>131:100 (32b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>DMAC</strong><span>99:52 (48b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>SMAC</strong><span>51:4 (48b)</span></div>
          <div class="bf-seg bf-c4" style="flex:4"><strong>FLAGS</strong><span>3:0</span></div>
        </div>
        <p class="card-desc"><code>FLAGS[3:0]</code> = <code>{L4VALID[3], DROP[2], PDROP[1], ISIPV4[0]}</code>. Dead fields (<code>valid</code>, <code>ethertype</code>, <code>ip_src</code>, <code>ip_id</code>, <code>l4_sport</code>) and raw beat 0 were removed.</p>
      </div>
      <div class="bf-block">
        <div class="bf-head">
          <strong class="card-title">DESC_W = 135 bits (was 801b, −83.1%)</strong>
          <span class="badge badge-ok">16-deep desc_mem</span>
        </div>
        <div class="bf-bar">
          <div class="bf-seg bf-c2" style="flex:16"><strong>CSUM</strong><span>134:119 (16b)</span></div>
          <div class="bf-seg bf-c5" style="flex:8"><strong>TTL</strong><span>118:111</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>SMAC</strong><span>110:63 (48b)</span></div>
          <div class="bf-seg bf-c3" style="flex:48"><strong>DMAC</strong><span>62:15 (48b)</span></div>
          <div class="bf-seg bf-c1" style="flex:4"><strong>PTR</strong><span>14:11 (4b)</span></div>
          <div class="bf-seg bf-c4" style="flex:8"><strong>EGRESS</strong><span>10:3 (8b)</span></div>
          <div class="bf-seg bf-c1" style="flex:3"><strong>O/D</strong><span>2:0</span></div>
        </div>
        <p class="card-desc"><code>O/D[2:0]</code> = <code>{OFFLOAD[2:1], DROP[0]}</code>. Deparser fetches original beat 0 directly from <code>pkt_buffer_ctrl</code> BRAM via <code>pkt_ptr[3:0]</code>.</p>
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
      { label: "netcore_parser_512b", start: 1, span: 1, cls: "" },
      { label: "tcam_acl_lookup (tree)", start: 2, span: 3, cls: "g-table" },
      { label: "stage1_acl (delay=4)", start: 2, span: 4, cls: "" },
      { label: "lpm_ipv4_lookup", start: 6, span: 1, cls: "g-table" },
      { label: "stage2_lpm (RFC 1624)", start: 6, span: 2, cls: "" },
      { label: "crypto_policy_exact", start: 8, span: 1, cls: "g-table" },
      { label: "stage3 + desc_mem push", start: 8, span: 2, cls: "" },
      { label: "BRAM prefetch + deparser", start: 10, span: 3, cls: "g-bram" },
      { label: "AXI-S m_tvalid (T1)", start: 13, span: 1, cls: "g-ok" }
    ];
    panel.innerHTML = `
      <div class="card-desc">Illustrative valid-pulse schedule aligned to <code>tb_netcore_x1_top</code> measured <strong>T1 first-beat latency = 13 cycles</strong> (single-beat 64B frame, <code>m_tready=1</code>). TCAM <code>valid_o</code> rises 2 edges post-sample (visible cycle +3).</div>
      <div class="gantt-wrap"><div class="gantt-grid">
        <div class="gantt-row"><div class="gantt-hdr">Pipeline Stage</div>${Array.from({ length: 14 }, (_, i) => `<div class="gantt-hdr">C${i}</div>`).join("")}</div>
        ${rows.map(r => `<div class="gantt-row"><div class="gantt-label">${r.label}</div>${Array.from({ length: 14 }, (_, c) => `<div class="gantt-cell">${c >= r.start && c < r.start + r.span ? `<div class="gantt-fill ${r.cls}"></div>` : ""}</div>`).join("")}</div>`).join("")}
      </div></div>
      <div class="metric-row">
        <div class="metric-box"><span class="metric-label">Nominal Period</span><span class="metric-val">4.0 ns</span><span class="metric-note">If 250 MHz closed (target only)</span></div>
        <div class="metric-box"><span class="metric-label">Core Cycles (T1)</span><span class="metric-val">13 cyc</span><span class="metric-note">Measured in Icarus Verilog</span></div>
        <div class="metric-box"><span class="metric-label">Pin-to-Pin ns</span><span class="metric-val">Not Claimed</span><span class="metric-note">Requires STA + SerDes/MAC IP</span></div>
        <div class="metric-box"><span class="metric-label">MTU 1,514 B</span><span class="metric-val">24 beats</span><span class="metric-note">Fits inside 64-beat BRAM</span></div>
      </div>`;
  } else if (key === "cdc") {
    panel.innerHTML = `
      <div class="cdc-cards">
        <div class="cdc-box">
          <h4>Gray-Code Pointer Encoding</h4>
          <p><code>cdc_async_fifo</code> (depth 16, <code>ADDR_W=4</code>) converts binary pointers using <code>g = b ^ (b &gt;&gt; 1)</code> so only <strong>1 bit flips per increment</strong> when crossing between <code>cfg_clk</code> and <code>clk</code>.</p>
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
          <h4>2-FF Synchronizers &amp; Full/Empty</h4>
          <p><code>wr_full</code> compares local Gray write pointer against 2-FF synced read pointer with top two MSBs inverted. <code>rd_empty</code> compares equal pointers. Z3 BMC checked single-bit Gray steps and flag bounds at <code>depth=20</code>.</p>
        </div>
        <div class="cdc-box">
          <h4>Atomic Shadow-Bank Swap</h4>
          <p>Control software writes rules into the inactive TCAM shadow bank via <code>CMD_KIND_TCAM</code>, then issues one <code>CMD_KIND_SWAP</code> word. <code>active_shadow</code> flips on a single <code>clk</code> edge so packets never observe a half-updated ACL.</p>
        </div>
        <div class="cdc-box">
          <h4>Honest CDC Caveats</h4>
          <p>Reset synchronizers for <code>cfg_rst_n</code> / <code>rst_n</code> are <strong>external requirements</strong>. <code>cdc_async_fifo</code> uses async-read FFs (<code>2,016 b</code>) rather than BRAM, and physical analog metastability MTBF is <strong>not</strong> modeled by formal BMC.</p>
        </div>
      </div>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>External / Future Block</th><th>Boundary Status</th><th>Notes &amp; Trade-Off</th></tr></thead>
      <tbody>
        <tr><td>100GbE MAC / CMAC + RS-FEC</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Typically 322.266 MHz SerDes domain; 512b AXI-Stream is the core boundary.</td></tr>
        <tr><td>PCIe Gen3/4/5 + DMA / RDMA</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Commercial hard IP; no DMA rings or host descriptor engine modeled.</td></tr>
        <tr><td>Inline Crypto (AES-GCM / ChaCha20)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>crypto_policy_exact</code> sets <code>offload_flags[0]</code> steering bit only.</td></tr>
        <tr><td>Anomaly / Telemetry (CMS / INT8)</td><td><span class="badge badge-warn">TAG ONLY</span></td><td><code>tcam_acl_lookup</code> sets <code>offload_flags[1]</code> steering bit only.</td></tr>
        <tr><td>VOQ / WFQ / ECN / PFC TM</td><td><span class="badge badge-drop">OUT OF SCOPE</span></td><td>Single FIFO store-and-forward buffer (4 KB, 16 slots) only.</td></tr>
        <tr><td>Jumbo Frames &gt; 4,096 B</td><td><span class="badge badge-warn">CAVEAT</span></td><td>Exceeds <code>64×512b</code> depth; requires larger <code>BEAT_ADDR_W</code> or cut-through abort logic.</td></tr>
        <tr><td>65K+ FIB / Full L3 Router</td><td><span class="badge badge-warn">SCALED DOWN</span></td><td>16-entry register LPM here; production FIB needs SRAM trie / DIR-24-8.</td></tr>
        <tr><td>VLAN / IPv6 / VXLAN Parsing</td><td><span class="badge badge-warn">NOT PARSED</span></td><td>Parser accepts Eth + IPv4 (<code>IHL=5</code>) cleanly; safely drops unsupported headers.</td></tr>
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
      <div class="metric-box"><span class="metric-label">TRELLIS_FF</span><span class="metric-val">24,648</span><span class="metric-note">29.5% of 83,640 (-56.3%)</span></div>
      <div class="metric-box"><span class="metric-label">LUT4</span><span class="metric-val">29,973</span><span class="metric-note">35.8% of 83,640 (-42.7%)</span></div>
      <div class="metric-box"><span class="metric-label">DP16KD BRAM</span><span class="metric-val">15 / 208</span><span class="metric-note">7.2% (was 0)</span></div>
      <div class="metric-box"><span class="metric-label">Yosys Runtime</span><span class="metric-val">3m00s</span><span class="metric-note">was 10m55s (3.6× faster)</span></div>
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
      <thead><tr><th>Cell / Metric</th><th>Before (FF beat_mem)</th><th>After (BRAM beat_mem)</th><th>Change</th></tr></thead>
      <tbody>
        <tr><td>Total cells</td><td class="mono">113,628</td><td class="mono">58,660</td><td class="mono">-48.4%</td></tr>
        <tr><td>TRELLIS_FF</td><td class="mono">56,383</td><td class="mono">24,648</td><td class="mono">-56.3%</td></tr>
        <tr><td>LUT4</td><td class="mono">52,274</td><td class="mono">29,973</td><td class="mono">-42.7%</td></tr>
        <tr><td>DP16KD (BRAM)</td><td class="mono">0</td><td class="mono">15</td><td class="mono">+15</td></tr>
        <tr><td>PFUMX</td><td class="mono">2,465</td><td class="mono">1,755</td><td class="mono">-28.8%</td></tr>
        <tr><td>L6MUX21</td><td class="mono">667</td><td class="mono">427</td><td class="mono">-36.0%</td></tr>
        <tr><td>CCU2C</td><td class="mono">1,838</td><td class="mono">1,841</td><td class="mono">+0.2%</td></tr>
        <tr><td>MULT18X18D</td><td class="mono">1</td><td class="mono">1</td><td class="mono">0</td></tr>
        <tr><td>Peak RAM</td><td class="mono">4,045.76 MB</td><td class="mono">2,012.45 MB</td><td class="mono">-50.3%</td></tr>
        <tr><td>Logfile hash</td><td class="mono">3c70224340</td><td class="mono">e77d1cdabd</td><td class="mono">0 problems</td></tr>
      </tbody></table></div>`;
  } else if (key === "pnr") {
    panel.innerHTML = `<div class="metric-row" id="pnrMetrics">
      <div class="metric-box"><span class="metric-label">Target Device</span><span class="metric-val">ECP5-85F</span><span class="metric-note">LFE5U-85F-CABGA381 (OOC)</span></div>
      <div class="metric-box"><span class="metric-label">HeAP Placement</span><span class="metric-val">117.93s</span><span class="metric-note">SA iter #40 wirelen 228,353</span></div>
      <div class="metric-box"><span class="metric-label">Router Progress</span><span class="metric-val">INCOMPLETE</span><span class="metric-note">Stopped at 278k iter by host restart</span></div>
      <div class="metric-box"><span class="metric-label">Measured Fmax</span><span class="metric-val">N/A</span><span class="metric-note">Not yet completed — not claimed</span></div>
    </div>
    <p class="card-desc">Out-of-context mode is used because <code>netcore_x1_top</code> is an internal AXI-Stream core (1,300+ internal signals), meant to connect to on-chip MAC/DMA fabric rather than package pins.</p>`;
  } else {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Structure</th><th>Dimensions</th><th>Bits</th></tr></thead>
      <tbody>
        <tr><td class="mono">beat_mem</td><td class="mono">64 × 512</td><td class="mono">32,768 (15 DP16KD)</td></tr>
        <tr><td class="mono">tcam_acl_lookup (2 shadows)</td><td class="mono">128 × 117</td><td class="mono">14,976</td></tr>
        <tr><td class="mono">desc_mem</td><td class="mono">16 × 135</td><td class="mono">2,160</td></tr>
        <tr><td class="mono">cdc_async_fifo</td><td class="mono">16 × 126</td><td class="mono">2,016</td></tr>
        <tr><td class="mono">crypto_policy_exact</td><td class="mono">16 × 49</td><td class="mono">784</td></tr>
        <tr><td class="mono">stage1 delay regs</td><td class="mono">4 × 194</td><td class="mono">776</td></tr>
        <tr><td class="mono">lpm_ipv4_lookup</td><td class="mono">16 × 47</td><td class="mono">752</td></tr>
        <tr><td class="mono">stage2 delay regs</td><td class="mono">2 × 194</td><td class="mono">388</td></tr>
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
      <thead><tr><th>Check / Tool</th><th>Status</th><th>Measured Result</th></tr></thead>
      <tbody>
        <tr><td>No-comment policy</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">32 code files, 0 violations</td></tr>
        <tr><td>iverilog 12.0 (-g2005 -Wall)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">0 warnings, 0 errors</td></tr>
        <tr><td>Verilator 5.020 (-Wall)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">0 warnings, 0 lint_off pragmas</td></tr>
        <tr><td>Yosys 0.33 check -assert</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">3,687 RTL cells, $memrd=1, $memwr_v2=1</td></tr>
        <tr><td>Yosys synth_ecp5 (LFE5U-85F)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">24,648 FF, 29,973 LUT4, 15 DP16KD</td></tr>
        <tr><td>Formal BMC (Z3 4.8.12 --unroll)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">4/4 modules (pkt_buf d=20, s1 d=8, s2 d=6, cdc d=20)</td></tr>
        <tr><td>Simulation (6 suites incl. SAT1–SAT4)</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">89 PASS, 0 FAIL (beats=130, drops=5, 13 cyc)</td></tr>
        <tr><td>Scapy 2.7.0 vector cross-check</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">7/7 exact byte match, errors=0</td></tr>
        <tr><td>p4c 1.2.5.20 + BMv2 simple_switch</td><td><span class="badge badge-ok">PASS</span></td><td class="mono">11/11 cases (7 byte-exact fwd, 4 drop)</td></tr>
      </tbody></table></div>`;
  } else if (key === "old") {
    panel.innerHTML = `<div class="data-table-wrap"><table class="data-table">
      <thead><tr><th>Area</th><th>Old Commit (3c41ec4)</th><th>Current Session</th></tr></thead>
      <tbody>
        <tr><td>Simulation checks</td><td>104 PASS (dual-pipe 1 GHz concept; no VLAN/IHL/frag/csum/SAT/delete)</td><td>89 PASS (realistic 100GbE core + MTU 1514B, BP, SAT1–SAT4, RFC 1812 csum, delete)</td></tr>
        <tr><td>Yosys TCAM + Top</td><td>FAIL (std::bad_alloc even at 2×64)</td><td>PASS full chip (3,687 RTL cells + synth_ecp5 58,660 cells, 15 DP16KD)</td></tr>
        <tr><td>Verilator lint</td><td>PASS with lint_off pragmas</td><td>PASS with 0 pragmas and 0 comments</td></tr>
        <tr><td>P4 / BMv2</td><td>SKIPPED (5+ hidden P4_16 &amp; CLI bugs)</td><td>PASS (p4c 1.2.5.20 + simple_switch 11/11)</td></tr>
        <tr><td>Scapy check</td><td>import check only (no byte compare)</td><td>7/7 byte-for-byte match vs Scapy 2.7.0</td></tr>
        <tr><td>Formal BMC</td><td>Not run</td><td>4/4 PASS with yosys-smtbmc + Z3 --unroll</td></tr>
        <tr><td>Legacy 128b parser</td><td>Kept (broken partial dst IP)</td><td>Deleted</td></tr>
      </tbody></table></div>`;
  } else if (key === "bmv2") {
    panel.innerHTML = `<pre class="code-block">PASS: simple_switch_CLI loaded p4/rules_bmv2.txt cleanly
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
        <tr><td>112G PAM4 SerDes / PCIe Gen6 PHY</td><td><span class="badge badge-drop">EXTERNAL</span></td><td>Commercial hard IP; AXI-Stream 512b is boundary</td></tr>
        <tr><td>AES-GCM-256 / ChaCha20 cipher</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[0] steering bit is modeled</td></tr>
        <tr><td>Count-Min Sketch / INT8 AI anomaly</td><td><span class="badge badge-warn">TAG ONLY</span></td><td>Only offload_flags[1] steering bit is modeled</td></tr>
        <tr><td>48 MB SRAM VOQ / WFQ / ECN / PFC</td><td><span class="badge badge-drop">REMOVED</span></td><td>Single 4 KB (64×512b) store-and-forward buffer only</td></tr>
        <tr><td>RISC-V cores / DMA / RDMA</td><td><span class="badge badge-drop">OUT OF SCOPE</span></td><td>CDC FIFO transport only, no CPU/DMA</td></tr>
        <tr><td>Analog CDC metastability MTBF</td><td><span class="badge badge-warn">UNVERIFIED</span></td><td>Formal BMC checks logical Gray/flag invariants only</td></tr>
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
  document.getElementById("simFrag").checked = p.frag;
  document.getElementById("simBadCsum").checked = p.badCsum;
  document.getElementById("simTrunc").checked = p.trunc;
  runPipelineSim();
});
document.getElementById("runSimBtn").addEventListener("click", runPipelineSim);
document.getElementById("jumpNodeBtn").addEventListener("click", () => {
  setTimeout(() => animateEdges([...activeEdgeIds], lastSimSnapshot?.decision === "DROP" ? "#f87171" : "#c026d3"), 350);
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
