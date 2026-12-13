# pc1500/rtl: synthesisable chip versions

One synthesisable file for each simulation model in `pc1500/*.vhd`. The entities keep their names and, where possible, their ports, so a design can take either set. Compile one set into a library, not both into the same one.

Verify with `tools/pc1500_rtl.sh`: it simulates `tb/tb_rtl.vhd` and `tb/tb_upd4990ac.vhd` against these files, then runs GHDL `--synth` and Yosys (`check -assert`, no latch) on every entity.

## Conventions

- **Clock.** Memories and the calendar chip take a `clk` (`sysclk` for the uPD4990AC), much faster than the bus cycle. Writes are synchronous on `clk`; there are no level-sensitive latches.
- **Data buses.** A bidirectional bus is split into `DI`, `DO` and `DOE`. The board drives its shared bus with `DO` when `DOE = '1'`.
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
| `uPD4990AC.vhd` | same name | Same ports. All inputs go through two-stage synchronisers. `DOUT` and `TP` stay open drain (`'0'` or `'Z'`): use them at a pin. |
| `LF8082GE.vhd` | same name | None. It has inputs only and synthesises to nothing. |
| `LH5801.vhd`, `LH5801_core.vhd` | `LH5801.vhd` | The T5801 core with the LH5801 pin logic: `pOS` from `clk` (`CLK_PER_POS` cycles per period), WA flip-flop for WAIT, timer tick (phiF = pOS / 64), BF flip-flop, BRQ/BAK, OD and `D_oe`, HA and an 8-phase H counter. `clk` is a new port; D is split. **Needs the T5801 sources** (`T5801_DIR`, default `../T5801`). `tb/tb_lh5801.vhd` runs a program on it. |
| `PC1500.vhd` | same name | Built from these entities and `../../src/LH5810.vhd`. `MODEL_CLK` is now `SYSCLK`. HA is wired to HIN. The data bus is a resolved tri-state signal. **Does not boot yet**, see the open points. |

## Open points

- **The board boots as far as the I/O chip.** Read from the schematic at 300 dpi (`Schematics.pdf` page 2) and fixed in both `PC1500.vhd` files: the ROM's second enable is active high from `DME0` (`nOE1 = not DME0`), the TC40H139 second half has `2B = DME0`, and display chips 1 and 3 share V2 while 2 and 4 share V3. With these the CPU reads the reset vector from the ROM and runs the code (`tb/tb_pc1500.vhd`, a harness without checks: read the buses from its VCD).
- **The LH5810 collides with the ROM (needs an owner decision).** `chip_select = CS0 and CS1 and not nCS2 and ME0` (decision D9, `src/LH5810.vhd` line 175). On the board `CS0 = AD12`, `CS1 = AD13` and `nCS2 = Y3` (through a diode and a pull-down, read from the schematic), so every ME0 read in `F000-FFFF`, including the reset vector at `FFFE/FFFF`, selects the LH5810 as well as the ROM. The boot trace shows two data drivers on the bus (X values) and a wait cycle on each such access. If the chip select used ME1 instead of ME0, ROM reads (ME0) would not select it and I/O accesses (ME1) would. This conflicts with D9.
- **Unread from the schematic.** `RS3` and `RS2`, the data nibble of each display chip (chips 3 and 4 are on D4-D7 here), the buzzer gate's second input, the RTC connections.
- **BF.** On the PC-1500 `BFO` enables the address decoder (TC40H139 1G, active low), so nothing is decoded until `BFI` has been high once. The OFF instruction (which resets BF) is not given out by the T5801 core.
- **LCD timing.** The manual gives no HA frequency (`HA_DIV` is a generic) and the H lines are multi-level in the chip; the core gives one-hot digital phases.
- **LCD chain not written.** `SC882G` still holds `S` at 0 and `LF8082GE` is empty. Neither the datasheet of the SC882G nor the segment map of the LCD (service manual p. 25, a drawing) is in text form in the repository. The pairing of the chip selects is now fixed (see above).
- **CE155 decoder.** `nG2B` is tied to `'1'`, so the TC40H138 is never enabled and bank 3 never answers. The simulation model does the same; `tb_rtl.vhd` records it.
- **Board bus.** The tri-state `dbus` in `PC1500.vhd` makes Yosys report conflicting drivers on the `$tribuf` cells (the LH5810 RTL has an inout D). `tools/pc1500_rtl.sh` accepts those and fails on anything else.
