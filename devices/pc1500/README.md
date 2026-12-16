# PC-1500 board: simulation models and RTL

This folder holds the board of the Sharp PC-1500: a simulation model of the board and a synthesisable version of the board. The chips are in `../../components/`. The folder is laid out like `../ce158/`.

## Layout

| Path | Contents |
|---|---|
| `sim/` | The simulation board `PC1500.vhd`. |
| `sdl/` | The SDL3 window, the keyboard and the LCD picture, with the C code ([sdl/README.md](sdl/README.md)). `tools/pc1500_sdl.sh` builds and runs it. |
| `rtl/` | The synthesisable board: `PC1500_core.vhd` (no tri-state) and `PC1500.vhd` (the pins). See [rtl/README.md](rtl/README.md). |
| `tb/` | The boot harness of the board (`tb_pc1500.vhd`). The chip testbenches are in `../../components/tb/`. |
| `doc/` | The netlist of the board, the LCD and keyboard, the LH5801 bus cycle and the coherence report. Start with [doc/README.md](doc/README.md). The notes on each chip are in `../../components/doc/`. |

## Other folders that the board uses

- `../../components/rtl/` has the synthesisable chips, and `../../components/sim/` the simulation models. The board uses them and `LH5810_core`. It has no copy of them here.
- `../ce155/` and `../ce158/` are the two modules that plug into the connector.

## Commands

Run these from the project root:

```sh
tools/pc1500_rtl.sh          # RTL: simulation of the chips, then synthesis
tools/pc1500_sdl.sh          # the board in an SDL3 window
tools/coherence/run.sh       # the board against the Sail LH5801 model
```

`tools/pc1500_rtl.sh` and `tools/pc1500_sdl.sh` need the cpu5801 sources (`CPU5801_DIR`). Without them, `tools/pc1500_rtl.sh` skips the LH5801 and the board.
