# AGENTS.md

Mandatory rules for AI agents and contributors working on **NetCore-X1**.

## 1. No-Comment Code Policy

- **Never write comments of any kind** in code files that you create or modify:
  - Verilog / SystemVerilog (`.v`, `.vh`, `.sv`): no `//` and no `/* ... */`, including comment-based tool pragmas such as `/* verilator lint_off ... */`. Fix warnings at their root cause instead of suppressing them.
  - P4 (`.p4`): no `//` and no `/* ... */`.
  - Python (`.py`): no `#` comments and no docstrings used as comments.
  - PowerShell (`.ps1`), Shell (`.sh`), `Makefile`, and CLI rule files (`p4/rules_bmv2.txt`): no `#` comments.
- Only language preprocessor directives required for compilation are allowed (for example, `` `timescale ``, `` `include ``, `` `define ``, `` `ifndef ``, `` `endif ``, and `#include` / `#define` in P4).
- Put architectural rationale, engineering trade-offs, verification notes, and limitations in Markdown documentation (`docs/*.md`, `README.md`, `reports/*.md`) only.

## 2. Mandatory Environment Check Before Any Test

- **Before running any simulation, lint, synthesis, vector generation, or P4 compile**, explicitly check tool installation and versions on the current host:
  - Check `iverilog`, `vvp`, `verilator` / `verilator_bin`, `yosys`, `make`, `python3` / `python` / `py -3`, `scapy`, `p4c`, `simple_switch`, and `simple_switch_CLI` (plus WSL/Docker availability where relevant).
  - Watch out for Windows Store execution aliases (`WindowsApps\python.exe` / `python3.exe`) that are stubs rather than real Python installations.
  - Report actual detected tool versions (`FOUND`) or `MISSING / SKIPPED (tool not installed)`. Never guess tool availability or reuse stale results from another host.

## 3. Realistic Hardware Engineering Standards

- Base every chip, RTL, FPGA, ASIC, and networking design decision on real, verifiable engineering knowledge. **Do not hallucinate, speculate, or invent numbers.**
- **Do not claim capabilities that are not implemented or cannot be verified in this repository:**
  - Do not claim advanced process nodes (for example, 5 nm monolithic dies), 112G PAM4 SerDes, PCIe Gen6 PHY, megabyte-scale hard SRAM/TCAM macros, wattage/TDP figures, or pin-to-pin nanosecond budgets without an actual PDK, licensed IP, and STA sign-off.
  - Do not claim inline crypto ciphers (AES-GCM/ChaCha20), AI/Count-Min Sketch anomaly engines, RISC-V cores, DMA/RDMA engines, or VOQ traffic managers when the RTL only stores policy tag bits or omits those blocks.
- **Remove or scale down unrealistic concepts** so that the design can actually be synthesized and verified with available open-source tools (`iverilog`, `verilator`, `yosys`) and aligns with realistic FPGA or open-source ASIC constraints.
- Report only numbers computed from standard formulas or directly measured by executed tools (for example, 100GbE 64B line rate = `100e9 / (84 * 8) ~= 148.81 Mpps`, 512-bit @ 250 MHz = 128 Gbps raw internal bandwidth, Yosys `stat` cell/FF counts, and simulation cycle counts).

## 4. Feasibility Check Before Proposing Ideas

- Before proposing any new idea, feature, or architectural expansion, evaluate and state explicitly:
  1. **Technical Feasibility:** Whether it is genuinely achievable with real hardware constraints and available tooling (memory footprint, logic depth, timing, routing, I/O bandwidth, line-rate math).
  2. **Challenges & Risks:** Trade-offs, FF/LUT/SRAM cost, CDC and reset hazards, backpressure/deadlock conditions, missing hard IP, and explicit non-goals.
  3. **Verification Plan:** Exact tools and test cases required to prove the change works.

## 5. Honest Reporting & Pre-Completion Gate

- Every `PASS`, `FAIL`, cycle latency, and resource count must come from commands actually executed in the current session on the current host.
- If a required tool is absent, report `SKIPPED (tool not installed)` explicitly and never imply a pass.
- After any code change, run: (1) a no-comment check across all code files, (2) the environment check, and (3) every applicable simulation, lint, synthesis, and script test before summarizing results.
