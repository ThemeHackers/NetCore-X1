# ULX3S-85F Hardware Flash Test Checklist — NetCore-X1 v8

Use this checklist on a **real ULX3S-85F board**. A cloud VM cannot run this test: it has no USB/JTAG access to the board.

## 0. Hardware Needed

- [ ] ULX3S-85F board (`LFE5U-85F-6BG381C`). Check the PCB silk/board variant: **must be 85F**, not 12F/25F.
- [ ] USB data cable (not charge-only) connected to the board's USB port.
- [ ] Host PC with `fujprog` (recommended) or `openFPGALoader`, OSS CAD Suite, and the repo checked out.
- [ ] Power source for the board (USB power is enough for this test; no external PHY or network cable is needed).

No additional hardware is required for this `.bit`: the wrapper is a self-test (PRNG stimulus + LEDs), not a live Ethernet port. An Ethernet cable or PHY will not add useful checks. For the **soak `.bit`** (Section 8), a serial terminal on the FTDI USB-UART (`115200 8N1`) is needed to read the status line.

**Current status (2027-01-01):** the v8 self-test `.bit` and the soak `.bit` are both built and timing-closed, but no hardware test has been recorded yet. Fill this checklist on a real board and save the result under `reports/`.

## 1. Pre-Flash Checks (Host PC)

- [ ] Confirm the bitstream exists and matches the measured build:
  ```sh
  sha256sum build/netcore_x1_v8_ulx3s_85f.bit
  stat -c %s build/netcore_x1_v8_ulx3s_85f.bit
  ```
  Expected: size `716516` bytes and SHA-256 `1c3cb65b29f61aa4d47af4f85e265832483a50f2a355db334a0694377bde2fe8`.
  If the file is missing, rebuild with `make ulx3s-v8` (expect `clk_100 = 126.10 MHz`, `clk_50 = 50.15 MHz`, `TIMING PASS`).
- [ ] Record tool versions:
  ```sh
  fujprog --version 2>&1 || true
  openFPGALoader --version 2>&1 || true
  make v6b-env
  ```
- [ ] Plug in the board and confirm JTAG detection:
  ```sh
  fujprog -l
  ```
  Expected: one ULX3S / ECP5 device is listed. If nothing is listed, try another USB cable/port before continuing.

## 2. Flash — Step A: SRAM (volatile, safe first test)

- [ ] Write SRAM:
  ```sh
  fujprog build/netcore_x1_v8_ulx3s_85f.bit
  ```
- [ ] Record the command output (copy/paste), including any "verify" or progress lines and completion status.
- [ ] Do **not** press reset or unplug USB during the transfer.
- [ ] After completion, check LEDs with the board powered (Section 4).
- [ ] Confirm the design is volatile: unplug USB power, plug it back in, and check that the LEDs return to the unprogrammed/blank state (if SPI flash had old firmware, it may boot that instead; record what happened).

## 3. Flash — Step B: SPI Flash (persistent)

Do this only after Section 2 passes.

- [ ] Write SPI flash:
  ```sh
  fujprog -j flash build/netcore_x1_v8_ulx3s_85f.bit
  ```
  (Alternative: `openFPGALoader -b ulx3s -f build/netcore_x1_v8_ulx3s_85f.bit`.)
- [ ] Record the command output and completion status.
- [ ] Unplug USB power, wait 5 seconds, plug it back in.
- [ ] Check LEDs again after cold boot (Section 4).

## 4. LED Checks

Observe the 8 LEDs on the board. Map from `fpga/ulx3s_85f_top.v`:

| LED | Pin | Expected on a working board |
|---|---|---|
| `led[0]` | `B2` | **Blinks** (heartbeat from `hb[24]` at `clk_100` ≈ 100 MHz → about 0.34 s per full on/off cycle) |
| `led[1]` | `C2` | **Steady ON** (`pll_locked`) — this is the main clock/PLL pass indicator |
| `led[2]` | `C1` | ON / mostly ON (`s_tready`; core is draining self-test traffic) |
| `led[3]` | `D2` | ON / mostly ON (`m_tvalid`; deparser emits valid traffic) |
| `led[4]` | `D1` | Mostly OFF, brief blips allowed (`cdc_wr_full` backpressure) |
| `led[5]` | `E2` | ON or changing after TCAM traffic starts (`dbg_active_shadow`) |
| `led[6]` | `E1` | Very brief pulses, appears dim/off (`dbg_done`) |
| `led[7]` | `H3` | Flickering/dim (XOR parity of live outputs) — not stuck in one fixed state |

- [ ] **Pass:** `led[1]` is steady ON and `led[0]` blinks continuously.
- [ ] Record observed state of all 8 LEDs (on/off/blinking/flicker) and, if possible, a photo of the board.
- [ ] Optional timing check: time 10 full blink cycles of `led[0]`. Expected ≈ `3.4 s` (about `0.34 s/cycle`; this is the nominal 100 MHz PLL heartbeat, not a timing measurement).

## 5. Reset Test (`btn_n`, pin `D6`)

- [ ] Press and hold `btn_n` (`D6`) for 1 second while powered.
  - Expected: core and PLL reset; `led[1]` goes OFF; `led[0]` stops blinking.
- [ ] Release `btn_n`.
  - Expected: `led[1]` returns ON within a short time (PLL lock), `led[0]` resumes blinking, and `led[2]`/`led[3]` return to ON.
- [ ] Record whether reset worked and how long re-lock took (roughly, in seconds).
- [ ] Repeat the reset test once more after the SPI flash boot to check repeatability.

## 6. What to Record After Flashing

Copy this table into the test record (or a new report file):

| Field | Record |
|---|---|
| Date / time | |
| Tester | |
| Board model / PCB revision / serial | |
| USB port and cable used | |
| Host OS | |
| `fujprog` or `openFPGALoader` version | |
| Bitstream size (`stat -c %s`) | |
| Bitstream SHA-256 (`sha256sum`) | |
| `fujprog -l` output | |
| SRAM flash command result | PASS / FAIL + output |
| SPI flash command result | PASS / FAIL + output |
| LED states after SRAM boot: `led[7:0]` | |
| `led[0]` blink period (10 cycles / seconds) | |
| `led[1]` PLL locked | ON / OFF |
| `led[2]` / `led[3]` | |
| `led[7]` behavior | |
| Reset test: `led[1]` off while held / back on after release | |
| Reset test: `led[0]` stops / resumes blinking | |
| Cold-boot test after SPI flash | PASS / FAIL |
| Cold-boot LED states | |
| Any unexpected LED, heat, or USB disconnect | |
| Photos / video filenames (optional) | |

## 7. Pass / Fail Criteria

**PASS (SRAM and SPI flash both):**
- Flash tool reports success with the v8 `.bit`.
- `led[1]` is steady ON after boot and after every reset.
- `led[0]` blinks continuously (≈ 0.34 s/cycle) after boot and after every reset.
- `led[2]` and `led[3]` are ON/mostly ON; `led[7]` is not stuck fixed.
- Reset via `btn_n` (`D6`) stops and restarts `led[0]`/`led[1]` as expected.
- Board stays powered and does not disconnect from USB.

**FAIL / investigate:**
- `fujprog -l` shows no device, or flash command errors (check cable, USB port, board variant).
- `led[1]` never turns on: PLL did not lock; check `clk_25mhz` (`G2`) and board power.
- `led[1]` is on but `led[0]` does not blink: core reset/heartbeat issue.
- `led[0]`/`led[1]` work but `led[2]`/`led[3]` stay off: core traffic is stalled.
- Any LED behavior differs between SRAM and SPI boot: re-check SPI flash write/verify and cold boot.

## 8. Soak Bitstream Test (`build/netcore_x1_v8_ulx3s_85f_soak.bit`)

Run this after Section 2–5 pass. This bitstream uses `fpga/ulx3s_85f_soak_top.v` and prints a UART status line instead of only driving LEDs.

- [ ] Confirm the bitstream exists and matches the measured build:
  ```sh
  sha256sum build/netcore_x1_v8_ulx3s_85f_soak.bit
  stat -c %s build/netcore_x1_v8_ulx3s_85f_soak.bit
  ```
  Expected: size `657018` bytes and SHA-256 `ee679e14ffaf94f68811970249a7de1bdc6ffc45d8a6bb72b751b8376651e25d`. Rebuild with `make ulx3s-v8-soak` if missing (expect `clk_100 = 118.18 MHz`, `clk_50 = 56.58 MHz`, `TIMING PASS`).
- [ ] Open the board's FTDI USB-UART at **115200 8N1** (the ULX3S has two USB ports; use the one that exposes the FTDI interface; the core sends on `ftdi_rxd`, pin `L4`).
- [ ] Flash SRAM: `fujprog build/netcore_x1_v8_ulx3s_85f_soak.bit` (or `openFPGALoader -b ulx3s build/netcore_x1_v8_ulx3s_85f_soak.bit`).
- [ ] Observe one status line per second of this form (counters are 32-bit hex):
  ```
  SOAK rx=00001234 tx=00001200 drop=00000004 abort=00000000 crc=00000004 sig=815e0000
  ```
- [ ] Check `rx` and `tx` increase every second; `drop` and `abort` increase slowly (one injected bad IPv4 header checksum every 64th packet, one `s_tuser` abort every 128th packet); `crc > 0`; `sig` changes. In a drained pipeline, `drop = crc + abort` within about `15–16` in-flight packets.
- [ ] Expected LEDs: `led[0]` heartbeat, `led[1]` PLL locked (steady ON), `led[2]` `s_tready`, `led[3]` `m_tvalid`, `led[4]` UART busy (short flash each second), `led[5]` drop seen, `led[6]` abort seen, `led[7]` CRC-injection seen (last three sticky until reset).
- [ ] Press `btn_n` (`D6`) and release: counters and sticky LEDs restart from zero/off, then traffic resumes.
- [ ] Optional: flash to SPI (`fujprog -j flash ...`), power-cycle, and confirm the soak status resumes after cold boot.
- [ ] Record: the first three UART lines (copy/paste), observed LED states, reset behavior, and whether `drop ≈ crc + abort`.

**Soak PASS:** bitstream flashes, `led[1]` is ON, UART prints `SOAK rx=...` once per second with `tx` close to `rx`, `crc` and `abort` grow at the expected 1/64 and 1/128 rates, `drop` tracks `crc + abort`, and the board does not disconnect or overheat. **Note:** `crc` counts injected bad IPv4 *header checksum* frames; the core has no Ethernet FCS checker.

## 9. After the Test

- [ ] Save the filled record, flash tool outputs, UART log, and optional photo under `reports/` or attach to the test issue.
- [ ] Report the result honestly: what was seen, not just "flashed OK".
- [ ] Do **not** claim the board test passed until the real board shows the LED/reset/UART behavior above.
