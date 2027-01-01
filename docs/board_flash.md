# NetCore-X1 — ULX3S-85F Board Build & Flash Guide (Hardened v8)

Build and flash the **NetCore-X1 v8** RTL onto an **ULX3S-85F** (`LFE5U-85F-6BG381C`, `CABGA381`) board.

## 1. Current Board Build (measured 2026-12-30)

| Item | Result |
|---|---|
| Build | `make ulx3s-v8` — OSS CAD Suite `2026-12-30` (`yosys 0.72+157`, `nextpnr-ecp5 0.11.1-257`, `ecppack 1.4-94`) |
| Synthesis | `41,427` cells (`16,268 LUT4`, `23,333 FF`, `322 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `466.59 MB` peak RAM |
| P&R | `seed=2`, `alpha=0.25`, `router2`, `29` iters, `492,013` wires, `0` overused, checksum `0x3d34b0f0`, `1` warning / `0` errors |
| Timing | **`clk_100 = 126.10 MHz` PASS (`@100 MHz`)**, **`clk_50 = 50.15 MHz` PASS (`@50 MHz`, `+0.15 MHz` margin)** |
| Bitstream | `build/netcore_x1_v8_ulx3s_85f.bit` — `716,516 B` (`700 KB`), SHA-256 `1c3cb65b29f61aa4d47af4f85e265832483a50f2a355db334a0694377bde2fe8` |

Full utilization, negative seed runs, and logs are in [reports/verification_report.md](../reports/verification_report.md) Section 14. `seed=1` failed timing (`clk_50 = 44.40 MHz`); `seed=3` diverged in `router2`; `seed=2` closed both clocks.

Hardware test steps and the result record: [board_test_checklist.md](board_test_checklist.md). **Status: both `.bit` files are built and timing-closed, but neither has been flashed or validated on a real board yet.** Snapshot status: [verification_report.md](../reports/verification_report.md) Section 14; next steps: [roadmap.md](roadmap.md) Idea 1.

## 2. Prerequisites

- ULX3S-85F board (ESP32/FTDI USB port) and a data-capable USB cable.
- OSS CAD Suite (`yosys`, `nextpnr-ecp5`, `ecppack`). Default path is `/tmp/oss/oss-cad-suite/bin`; override with `V6B_TOOLS=` to use `PATH`.
- Flash tool on the host PC: `fujprog` (recommended) or `openFPGALoader`.

```sh
make v6b-env
```

## 3. Build the Bitstream

```sh
make ulx3s-v8
```

Steps: `yosys synth_ecp5 -top ulx3s_85f_top` → `scripts/merge_ecp5_lsr.py` → `nextpnr-ecp5 --lpf fpga/ulx3s_85f.lpf --freq 50` → `ecppack --compress` → timing gate. The target fails if the final post-route `Max frequency` lines contain `FAIL` (the `post-place` estimate is ignored).

Override placement or clean:

```sh
make ulx3s-v8 ULX3S_SEED=1 ULX3S_ALPHA=0.25
make ulx3s-v8-clean
```

Expected timing lines in `build/nextpnr_ulx3s_v8.log`:

```
Info: Max frequency for clock '$glbnet$clk_100': 126.10 MHz (PASS at 100.00 MHz)
Info: Max frequency for clock  '$glbnet$clk_50': 50.15 MHz (PASS at 50.00 MHz)
```

## 4. Flash to the Board

Connect the ULX3S through USB and check that the adapter is visible:

```sh
fujprog -l
```

Write to volatile SRAM (lost on power-off, good for testing):

```sh
fujprog build/netcore_x1_v8_ulx3s_85f.bit
```

Write to persistent SPI flash (survives power cycle):

```sh
fujprog -j flash build/netcore_x1_v8_ulx3s_85f.bit
```

Alternative with `openFPGALoader`:

```sh
openFPGALoader -b ulx3s build/netcore_x1_v8_ulx3s_85f.bit
openFPGALoader -b ulx3s -f build/netcore_x1_v8_ulx3s_85f.bit
```

If detection fails, check the USB cable data lines and confirm the board is `85F` (not `12F`/`25F`).

## 5. Verify on the Board

- Press and release `btn_n` (`D6`) to reset the core (`core_rst_n = btn_n & pll_locked`).
- PLL input `clk_25mhz` (`G2`) is multiplied to `clk_100` and divided to `clk_50`.
- LED map in `fpga/ulx3s_85f_top.v`:

| LED | Pin | Meaning |
|---|---|---|
| `led[0]` | `B2` | Heartbeat `hb[24]` from `clk_100` (slow blink = clock running) |
| `led[1]` | `C2` | `pll_locked` |
| `led[2]` | `C1` | `s_tready` |
| `led[3]` | `D2` | `m_tvalid` |
| `led[4]` | `D1` | `cdc_wr_full` |
| `led[5]` | `E2` | `dbg_active_shadow` |
| `led[6]` | `E1` | `dbg_done_pulse` |
| `led[7]` | `H3` | XOR parity of CSR/MAC/drop/abort/offload/egress/TCAM index outputs |

Normal boot: `led[1]` stays on (PLL locked), `led[0]` blinks, and `led[7]` shows live core activity.

## 6. Scope & Timing Notes

- `fpga/ulx3s_85f_top.v` is a **self-test harness**: local PRNG AXI-Stream stimulus (`s_tvalid = 1`, `s_tuser = 0`, `m_tready = 1`), CSR reads, periodic `cfg_clk` writes. It has **no live Ethernet port** (the ULX3S has no RJ45 GbE PHY; `ftdi_rxd` is left idle).
- `clk_50 = 50.15 MHz` closes the board target with `+0.15 MHz` (`~0.06 ns`) margin; `clk_100 = 126.10 MHz` closes `cfg_clk`.
- `250 MHz` SmartNIC line rate still needs UltraScale+/Versal/Agilex-class silicon.

Source files: `fpga/ulx3s_85f_top.v`, `fpga/ulx3s_pll.v` (`EHXPLLL` 25 → 100/50 MHz), `fpga/ulx3s_85f.lpf`, and the `Makefile` targets. The generated `.bit` is not tracked in git.

## 7. Soak Test Wrapper (v8, build 2026-12-31)

Build and flash the soak-test bitstream:

```sh
make ulx3s-v8-soak
fujprog build/netcore_x1_v8_ulx3s_85f_soak.bit
fujprog -j flash build/netcore_x1_v8_ulx3s_85f_soak.bit
```

Result (OSS CAD Suite `2026-12-30`, `seed=2`, `alpha=0.25`, `router2`, `--freq 50`):

| Item | Result |
|---|---|
| Synthesis | `36,536` cells (`15,066 LUT4`, `19,358 FF`, `254 CCU2C`, `66 DPR16X4`, `15 DP16KD`, `1 EHXPLLL`), `460.32 MB` peak RAM |
| P&R | `23` router2 iters, `412,739` wires, `0` overused, checksum `0xa8cbcf1f`, `0` warnings / `0` errors |
| Timing | **`clk_100 = 118.18 MHz` PASS (`@100 MHz`)**, **`clk_50 = 56.58 MHz` PASS (`@50 MHz`)** |
| Bitstream | `build/netcore_x1_v8_ulx3s_85f_soak.bit` — `657,018 B` (`642 KB`), SHA-256 `ee679e14ffaf94f68811970249a7de1bdc6ffc45d8a6bb72b751b8376651e25d` |

The wrapper generates continuous 64B 1-beat IPv4/TCP frames (`10.0.0.1 → 10.0.0.5`, LPM `10.0.0.0/24 → egress 7`), injects a bad IPv4 header checksum every 64th packet and `s_tuser` abort every 128th packet, and sends a status line every 1 s on the FTDI USB-UART (`ftdi_rxd`, pin `L4`) at **115200 8N1**:

```
SOAK rx=00001234 tx=00001200 drop=00000004 abort=00000000 crc=00000004 sig=815e0000
```

Counters are 32-bit hex: `rx` accepted packet starts, `tx` output packets (`tlast`), `drop` / `abort` core debug pulses, `crc` injected bad IPv4-header-checksum frames. `sig` is a 32-bit fold of output data/keep and debug fields. `drop = crc + abort` when the pipeline is drained (15–16 packets may be in flight at a snapshot). `crc_err` is **not** Ethernet FCS — the core has no L2 FCS checker.

LEDs: `led[0]` heartbeat, `led[1]` PLL locked, `led[2]` `s_tready`, `led[3]` `m_tvalid`, `led[4]` UART busy (short flash each second), `led[5]` drop seen, `led[6]` abort seen, `led[7]` CRC-injection seen (last three sticky until reset).

Scope: 1-beat 64B self-load soak harness; no external Ethernet PHY. Not flashed/validated on hardware. Add ``openFPGALoader -b ulx3s build/netcore_x1_v8_ulx3s_85f_soak.bit`` as the alternative flash command. Soak hardware verification steps and expected UART output are in [board_test_checklist.md](board_test_checklist.md) Section 8.
