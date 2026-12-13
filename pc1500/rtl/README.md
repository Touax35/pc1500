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
| `LH5801.vhd` | same name | **Placeholder, like the stub.** Outputs sit at their inactive levels. Replace it with a wrapper around the T5801 core. |
| `PC1500.vhd` | same name | Built from these entities and `../../src/LH5810.vhd`. `MODEL_CLK` is now `SYSCLK`. The data bus is a resolved tri-state signal. The board does nothing until the CPU is real. |

## Open points

- **CE155 decoder.** `nG2B` is tied to `'1'`, so the TC40H138 is never enabled and bank 3 never answers. The simulation model does the same; `tb_rtl.vhd` records it. Check it against the module schematic.
- **SC882G scan.** How the 40 x 4 RAM maps onto the segment outputs `S`.
- **LH5801 shell.** No CPU, no `pOS` clock.
- **Board bus.** The tri-state `dbus` in `PC1500.vhd` passes Yosys (`tribuf`), but with the placeholder CPU the logic folds away, so it has not been synthesised with real traffic.
