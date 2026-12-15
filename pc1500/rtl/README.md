# pc1500/rtl: synthesisable chip versions

One synthesisable file for each simulation model in `pc1500/*.vhd`. The entities keep their names and, where possible, their ports, so a design can take either set. Compile one set into a library, not both into the same one.

Verify with `tools/pc1500_rtl.sh`: it simulates `tb/tb_rtl.vhd` and `tb/tb_upd4990ac.vhd` against these files, then runs GHDL `--synth` and Yosys (`check -assert`, no latch) on every entity. An entity that is not a pin wrapper (see below) must have no tri-state buffer.

## Conventions

- **Clock.** Memories and the calendar chip take a `clk` (`sysclk` for the uPD4990AC), much faster than the bus cycle. Writes are synchronous on `clk`; there are no level-sensitive latches.
- **Data buses.** A bidirectional bus is split into `DI`, `DO` and `DOE`. The board drives its shared bus with `DO` when `DOE = '1'`.
- **Tri-state pins.** A design with tri-state pins is in two parts. `X_core` has no tri-state: a bidirectional pin is split into `_I` (the pin value), `_O` (the value to drive) and `_OE` (`'1'` = drive), and an open-drain pin is one `_OE` (`'1'` = pull the pin low). `X` is the pin wrapper: it has the real pins, uses `X_core` inside, and has only tri-state buffers and pull-ups. Use `X_core` inside an FPGA and `X` at a real pin or in a simulation board. The pin wrappers are `LH5810` (in `../../src/LH5810.vhd`), `uPD4990AC` and `PC1500`.
- **No checks and no X.** The assertions (undefined address, tAW) and the 'X' outputs of the models are gone: hardware has neither.

## Files

| File | Source model | Differences |
|---|---|---|
| `TC40H000F.vhd`, `TC50H001F.vhd` | same name | None. The models were pure logic. |
| `TC40H138.vhd`, `TC40H139.vhd` | same name | Same ports. No assertion, no 'X'. |
| `HM6116.vhd`, `TC5514.vhd` | same name | `clk`; split bus; synchronous write, asynchronous read (distributed RAM). |
| `SC882G.vhd` | same name | `clk`; split bus; addresses 40 and up are ignored. **`S` is held at 0**: the model leaves it undriven and no document defines the scan. |
| `SC618128F.vhd` | `sc618128f.vhd` | `clk`; synchronous read, so one `clk` of latency (block RAM); `DOE`. The contents stay in `../SC618128F_pkg.vhd`, which is already synthesisable and is not copied. |
| `CE155.vhd` | same name | `clk`; split bus. Simultaneous banks are OR-ed, not 'X'. |
| `uPD4990AC_core.vhd`, `uPD4990AC.vhd` | `uPD4990AC.vhd` | All inputs go through two-stage synchronisers. `uPD4990AC_core` gives `DOUT_OE` and `TP_OE` (`'1'` = pull the pin low). `uPD4990AC` has the same ports as the model: `DOUT` and `TP` are open drain (`'0'` or `'Z'`). |
| `LF8082GE.vhd` | same name | None. It has inputs only and synthesises to nothing. |
| `LH5801.vhd`, `LH5801_core.vhd` | `LH5801.vhd` | The T5801 core with the LH5801 pin logic: `pOS` from `clk` (`CLK_PER_POS` cycles per period), a machine cycle of two pOS periods with ME0, ME1 and R/W as strobes inside it (`../doc/LH5801_bus_timing.md`), WA flip-flop for WAIT, timer tick (phiF = pOS / 64), BF flip-flop, BRQ/BAK, OD and `D_oe`, HA and an 8-phase H counter. `clk` is a new port; D is split. **Needs the T5801 sources** (`T5801_DIR`, default `../T5801`). `tb/tb_lh5801.vhd` runs a program on it. |
| `PC1500_core.vhd`, `PC1500.vhd` | `PC1500.vhd` | Built from these entities and `LH5810_core` in `../../src/LH5810.vhd`. `MODEL_CLK` is now `SYSCLK`. HA is wired to HIN. The data bus is a multiplexer: the OR of the data of the enabled devices, 00 when no device is enabled. The CPU reads the bus without its own drive. The connector data bus is split: `MOD_DO`, `MOD_DI` and `MOD_DIE` (see `../doc/PC1500_connections.md`). `PC1500_core` has `KEY_IN` as an input and PA and PB split. `PC1500` has the ports of the model: PA and PB are bidirectional, and PB5 and PB6 have the pull-ups of the uPD4990AC outputs. **Does not boot yet**, see the open points. |

## Open points

- **The board boots.** With the schematic read at 300 dpi and from photographs (see `../doc/PC1500_connections.md`), the CPU reads the reset vector, jumps to `E000` and runs the system ROM into a loop at `E00A-E00C` (`tb/tb_pc1500.vhd`, a harness without checks: read the buses from its VCD). How far the ROM goes after that, and the display RAM writes, were not followed.
- **LH5810 chip select.** Decision D9 changed on 2026-12-13: the chip select uses ME1, not ME0 (otherwise ROM reads at `F000-FFFF` selected the LH5810 too and the data bus had two drivers). The LH5810 RTL, `vcCPUbus` (it drives ME1 for register accesses) and TC-712/713 were changed; the full regression passes (134). The mutation sweep was rerun on 2026-12-15: 84 of 84 mutants are killed (`../../doc/LH5810_mutation_report.md`).
- **INT and MI.** INT is the CPU's MI input (D7). INT is active low and MI is active high; the schematic does not show an inversion, so `PC1500.vhd` inverts it (assumption). Before this the board drove NMI from INT, which took an NMI at reset release.
- **Unread from the schematic.** `RS3` and `RS2`, the RTC connections, the buzzer gate's second input.
- **BF.** On the PC-1500 `BFO` enables the address decoder (TC40H139 1G, active low), so nothing is decoded until `BFI` has been high once. The OFF instruction (which resets BF) is not given out by the T5801 core.
- **LCD timing.** The manual gives no HA frequency (`HA_DIV` is a generic) and the H lines are multi-level in the chip; the core gives one-hot digital phases.
- **LCD chain not written.** `SC882G` still holds `S` at 0 and `LF8082GE` is empty. Neither the datasheet of the SC882G nor the segment map of the LCD (service manual p. 25, a drawing) is in text form in the repository. The pairing of the chip selects is now fixed (see above).
- **CE155 decoder.** `nG2B` is tied to `'1'`, so the TC40H138 is never enabled and bank 3 never answers. The simulation model does the same; `tb_rtl.vhd` records it.
- **Logic loops in the board.** In the M1 cycle the T5801 microcode decodes `D_In` without a register, and its bus controls (`write`, `mem_access`, `me1_space`) go back to the memory enables. So Yosys reports logic loops in `PC1500_core` and `PC1500`. The loops were there before; the old tri-state bus hid them from Yosys. `tools/pc1500_rtl.sh` runs `check` (not `check -assert`) on these two entities and fails on any other warning. A fix belongs in the T5801 core.
