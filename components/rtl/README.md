# rtl: synthesisable chip versions

The index of all chips, with their models, testbenches and documents, is [../README.md](../README.md).

One synthesisable file for each simulation model in `../sim/`. The analog RS-232 chips `SN75188` and `SN75189A` are not here: they are simulation-only and are in `../sim/`. The status of every design and how to check it are in [../../doc/SYNTHESIS.md](../../doc/SYNTHESIS.md). The board (`PC1500_core.vhd` and `PC1500.vhd`) is in `devices/pc1500/rtl/`. The folder also holds the LH5810, the ROM package, and two chips of the CE-158 (`CDP1854A` and `HD14569B`), whose models are in `../sim/`. The entities keep their names and, where possible, their ports, so a design can take either set. Compile one set into a library, not both into the same one.

Verify `CDP1854A` and `HD14569B` with `tools/ce158_rtl.sh`: they need the CE-158 testbench. Verify the other files with `tools/pc1500_rtl.sh`: it simulates `components/tb/tb_rtl.vhd` and `components/tb/tb_upd4990ac.vhd` against these files, then runs GHDL `--synth` and Yosys (`check -assert`, no latch) on every entity. An entity that is not a pin wrapper (see below) must have no tri-state buffer.

## Conventions

- **Clock.** Memories and the calendar chip take a `clk` (`sysclk` for the uPD4990AC), much faster than the bus cycle. Writes are synchronous on `clk`; there are no level-sensitive latches.
- **Data buses.** A bidirectional bus is split into `DI`, `DO` and `DOE`. The board drives its shared bus with `DO` when `DOE = '1'`.
- **Tri-state pins.** A design with tri-state pins is in two parts. `X_core` has no tri-state: a bidirectional pin is split into `_I` (the pin value), `_O` (the value to drive) and `_OE` (`'1'` = drive), and an open-drain pin is one `_OE` (`'1'` = pull the pin low). `X` is the pin wrapper: it has the real pins, uses `X_core` inside, and has only tri-state buffers and pull-ups. Use `X_core` inside an FPGA and `X` at a real pin or in a simulation board. The pin wrappers are `LH5810` (in `LH5810.vhd`), `uPD4990AC` and `PC1500`.
- **No checks and no X.** The assertions (undefined address, tAW) and the 'X' outputs of the models are gone: hardware has neither.

## Files

| File | Source model | Differences |
|---|---|---|
| `TC40H000F.vhd`, `TC50H001F.vhd` | same name | None. The models were pure logic. |
| `TC40H138.vhd`, `TC40H139.vhd` | same name | Same ports. No assertion, no 'X'. |
| `HM6116.vhd`, `TC5514.vhd` | same name | `clk`; split bus; synchronous write, asynchronous read (distributed RAM). |
| `SC882G.vhd` | same name | `clk`; split bus; addresses 40 and up are ignored on write and read as 0. `S` shows the RAM bit selected by the HA scan phase (see the file header). With `SEG_OUT = false` there is no `S`, and the RAM maps to LUT RAM and not to flip-flops. `PC1500_core` sets it with its generic `LCD_SEG`. |
| `SC613128F.vhd` | `SC613128F.vhd` | `clk`; synchronous read, so one `clk` of latency (block RAM); `DOE`. The contents are in `SC613128F_pkg.vhd` (below), which is already synthesisable. |
| `uPD4990AC_core.vhd`, `uPD4990AC.vhd` | `uPD4990AC.vhd` | All inputs go through two-stage synchronisers. `uPD4990AC_core` gives `DOUT_OE` and `TP_OE` (`'1'` = pull the pin low). `uPD4990AC` has the same ports as the model: `DOUT` and `TP` are open drain (`'0'` or `'Z'`). |
| `CDP1854A.vhd` | `components/sim/CDP1854A.vhd` | `clk`. TPB, TCLOCK, RCLOCK, PSI and CTS are sampled on `clk`, so an edge is seen one or two `clk` late. A write takes the data bus as it was one `clk` before the TPB trailing edge. CLEAR is synchronous. `RBUS_OE` is a new port. `MON_CR` gives the control register. |
| `SC613128A07.vhd` | `../sim/SC613128A07.vhd` | `clk`. A synchronous read, one `clk` of latency, as `SC613128F.vhd`. `DOE` is a new port. The contents are `../sim/SC613128A07_pkg.vhd`. Verify with `tools/ce158_rtl.sh`. |
| `HD14569B.vhd` | `components/sim/HD14569B.vhd` | `clk`. The pin clock is the enable `CLK_EN`. No delay. |
| `MC6845.vhd` | none | The Motorola CRT controller of the IWS Video Interface, for an HDMI screen: the registers, refresh addresses and cursor of the chip, with the sync of an HDMI mode. R0, R2 to R5, R7 and R8 have no effect, and there is no light pen. The file header lists the differences. Verify with `tools/iws_rtl.sh`. |
| `R65C21.vhd` | none | The Rockwell R65C21 (PIA), also an R6520 or an MC6821. Two entities: `R65C21_core` (all the logic, no tri-state) and `R65C21` (the pins). `clk` is not a pin. See `../doc/R65C21.md`. Verify with `tools/r65c21_rtl.sh`. |
| `SN74LS04.vhd`, `TC40H010.vhd`, `TC40H027.vhd`, `TC40H074.vhd`, `TC40H368.vhd` | none | The logic chips of the CE-158, written as plain RTL: no delay, no `'X'` handling. `SN74LS04` has no supply input, `TC40H368` has 3-state outputs (`'Z'`). `tools/ce158_sim.sh` uses them in the simulation model. |
| `LH5810.vhd`, `LH5810_pkg.vhd` | none in `../sim/` | The LH5810 itself, the DUT of the regression in `../tb/`. `LH5810.vhd` has two entities: `LH5810_core` (all the logic, no tri-state) and `LH5810` (the pin wrapper). `LH5810_pkg.vhd` is its package. |
| `SC613128F_pkg.vhd` | none | The ROM contents, generated by `tools/pc1500_rom2vhdl.py` from the system ROM. Already synthesisable. `SC613128F.vhd` and the simulation model `components/sim/SC613128F.vhd` use it. |
| `LF8082GE.vhd` | same name | A placeholder with inputs only. It synthesises to nothing; the display model is `components/sim/LF8082GE.vhd`. |
| `LH5801.vhd`, `LH5801_core.vhd` | `LH5801.vhd` | The cpu5801 core with the LH5801 pin logic: `pOS` from `clk` (`CLK_PER_POS` cycles per period), a machine cycle of two pOS periods with ME0, ME1 and R/W as strobes inside it (`../pc1500/doc/LH5801_bus_timing.md`), WA flip-flop for WAIT, timer tick (phiF = pOS / 64), BF flip-flop, BRQ/BAK, OD and `D_oe`, HA and an 8-phase H counter. `clk` is a new port; D is split. **Needs the cpu5801 sources** (`CPU5801_DIR`, default `../cpu5801`). `components/tb/tb_lh5801.vhd` runs a program on it. `LH5801_core` also has the generic `V_Register` and the debug ports `InstEnd`, `CycEnd`, `HALT`, `REG`, `DIRSet`, `DIR` (not pins, left open by `LH5801.vhd`) for the `.lht` tests of `components/tb/lht/`. |

## Open points

- **LH5810 chip select.** Decision D9 changed on 2026-12-13: the chip select uses ME1, not ME0 (otherwise ROM reads at `F000-FFFF` selected the LH5810 too and the data bus had two drivers). The LH5810 RTL, `vcCPUbus` (it drives ME1 for register accesses) and TC-712/713 were changed; the full regression passes (134). The mutation sweep was rerun on 2026-12-15: 84 of 84 mutants are killed (`../doc/LH5810_mutation_report.md`).
- **BF.** On the PC-1500 `BFO` enables the address decoder (TC40H139 1G, active low), so nothing is decoded until `BFI` has been high once. The OFF instruction (which resets BF) is not given out by the cpu5801 core.
- **LCD timing.** The manual gives no HA frequency (`HA_DIV` is a generic) and the H lines are multi-level in the chip; the core gives one-hot digital phases.
- **LCD chain.** `SC882G` scans its RAM onto `S`, but the datasheet of the SC882G and the segment map of the LCD (service manual p. 25, a drawing) are not in text form in the repository, so the segment map of `LF8082GE` (an empty placeholder) is not written.
- **PC-1500 board.** Its open points are in `../../devices/pc1500/rtl/README.md`.
- **CE-155.** It is in `../../devices/ce155/`. It uses the `TC40H138` and `HM6116` of this folder. Its open point (bank 3 is never selected) is in `../../devices/ce155/README.md`.
