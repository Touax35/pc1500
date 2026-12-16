# devices/pc1500/rtl: synthesisable PC-1500 board

This folder has the synthesisable version of the PC-1500 board netlist, `../sim/PC1500.vhd`. The board uses the chips in `../../../components/rtl/` (memories, decoders, calendar clock, LCD parts, the LH5801 and the LH5810). The files follow the rules of `../../../components/rtl/README.md`: a `clk` port, a split data bus, no 'X', no assertion and no latch.

`PC1500_core` has no tri-state. `PC1500` has the real pins and only tri-state buffers and pull-ups around `PC1500_core`. Use `PC1500_core` inside an FPGA and `PC1500` at a real pin or in a simulation board.

## Verify

Run `tools/pc1500_rtl.sh`. It needs the cpu5801 sources (`CPU5801_DIR`, default `../cpu5801`). Without them, it skips the LH5801 and the board. It runs GHDL `--synth` and Yosys on `PC1500_core` and `PC1500`. Yosys reports logic loops in the cpu5801 core (see the open points). The script allows these loops in these two entities and fails on any other warning.

## Files

| File | Simulation model | Differences |
|---|---|---|
| `PC1500_core.vhd`, `PC1500.vhd` | `../sim/PC1500.vhd` | Built from the entities in `../../../components/rtl/` and `LH5810_core` in `../../../components/rtl/LH5810.vhd`. `MODEL_CLK` is now `SYSCLK`. HA is wired to HIN. The data bus is a multiplexer: the OR of the data of the enabled devices, 00 when no device is enabled. The CPU reads the bus without its own drive. The connector data bus is split: `MOD_DO`, `MOD_DI` and `MOD_DIE` (see `../doc/PC1500_connections.md`). `PC1500_core` has `KEY_IN` as an input and PA and PB split. `PC1500` has the ports of the model: PA and PB are bidirectional, and PB5 and PB6 have the pull-ups of the uPD4990AC outputs. **Does not boot yet**, see the open points. |

## Open points

- **The board boots.** With the schematic read at 300 dpi and from photographs (see `../doc/PC1500_connections.md`), the CPU reads the reset vector, jumps to `E000` and runs the system ROM into a loop at `E00A-E00C` (`../tb/tb_pc1500.vhd`, a harness without checks: read the buses from its VCD). How far the ROM goes after that, and the display RAM writes, were not followed.
- **INT and MI.** INT is the CPU's MI input (D7). INT is active low and MI is active high; the schematic does not show an inversion, so `PC1500.vhd` inverts it (assumption). Before this the board drove NMI from INT, which took an NMI at reset release.
- **Unread from the schematic.** `RS3` and `RS2`, the RTC connections, the buzzer gate's second input.
- **Logic loops in the board.** In the M1 cycle the cpu5801 microcode decodes `D_In` without a register, and its bus controls (`write`, `mem_access`, `me1_space`) go back to the memory enables. So Yosys reports logic loops in `PC1500_core` and `PC1500`. The loops were there before; the old tri-state bus hid them from Yosys. `tools/pc1500_rtl.sh` runs `check` (not `check -assert`) on these two entities and fails on any other warning. A fix belongs in the cpu5801 core.
