# PC-1500 chip models — documentation index

Documentation for the simulation board in `../sim/` and the notes on the chip models in `../../../components/doc/`. Each model's source file has a short header that points here. The models are **simulation models, not RTL**.

The manuals and the schematic of the PC-1500 are in [manual/](manual/). The photographs of the schematic are in `manuals/pc1500/`.

## Models

| Document | Source | Chip | Datasheet in `components/doc/` |
|----------|--------|------|-------------------------------------------------------|
| [HM6116.md](../../../components/doc/HM6116.md) | `HM6116.vhd` | Hitachi HM6116, 2K × 8 SRAM | `HM6116.pdf` |
| [TC5514.md](../../../components/doc/TC5514.md) | `TC5514.vhd` | Toshiba TC5514, 1K × 4 SRAM | `TC5514.pdf` |
| [TC40H000F.md](../../../components/doc/TC40H000F.md) | `TC40H000F.vhd` | Toshiba TC40H000, quad 2-input NAND | `TC40H000F.pdf` |
| [TC40H138.md](../../../components/doc/TC40H138.md) | `TC40H138.vhd` | Toshiba TC40H138, 3-to-8 decoder | `TC40H138.pdf` |
| [TC40H139.md](../../../components/doc/TC40H139.md) | `TC40H139.vhd` | Toshiba TC40H139, dual 2-to-4 decoder | `TC40H139.pdf` |
| [TC50H001F.md](../../../components/doc/TC50H001F.md) | `TC50H001F.vhd` | Toshiba TC50H001, hex buffer (noninverting) | `TC50H001F.pdf` |
| [uPD4990AC.md](../../../components/doc/uPD4990AC.md) | `uPD4990AC.vhd` | NEC uPD4990A / uPD4990AC serial calendar clock | `uPD4990AC.pdf` |
| [LCD.md](LCD.md) | `SC882G.vhd`, `LF8082GE.vhd`, `LF8082GE_sdl.vhd`, `KEYBOARD_sdl.vhd`, `devices/pc1500/sdl/` | Sharp SC882G LCD driver and LF8082GE glass, the keyboard, and the SDL3 window | none in repo; map from the Sail emulator |

## Models without documentation yet

These files are in `../../../components/sim/` and `../sim/` but have no document here:

- `PC1500.vhd` — top-level. It has no `library`/`use` clauses, so it does not analyse on its own (this was already the case in the committed version).
- `LH5801.vhd`, `SC613128F.vhd`, `SC613128F_pkg.vhd` — no datasheet in the repository was checked against these.

## Testbenches

The testbenches are in [`../tb/`](../tb/) (the board) and [`../../../components/tb/`](../../../components/tb/) (the chips). They are self-checking and print `FAIL:` lines when a check fails.

| Testbench | Covers | Simulator | Run |
|-----------|--------|-----------|-----|
| `components/tb/tb_hm6116.vhd` | HM6116 write, read, undefined-address write | GHDL, VHDL-2008 | analyse `HM6116.vhd`, then `tb_hm6116.vhd`; `ghdl -e tb_hm6116`; `ghdl -r tb_hm6116 --stop-time=1us` |
| `components/tb/tb_chips.vhd` | TC40H000F, TC50H001F, TC40H138, TC40H139, TC5514 | GHDL, VHDL-2008 | analyse the five models and `tb_chips.vhd`; `ghdl -e tb_chips`; `ghdl -r tb_chips --stop-time=1us` |
| `devices/pc1500/sdl/tb_pc1500_sdl.vhd` | The board runs the ROM in an SDL3 window, with its LCD and keyboard. Checks nothing | GHDL, VHDL-2008, SDL3 | `tools/pc1500_sdl.sh` (see [LCD.md](LCD.md)) |
| `devices/pc1500/sdl/tb_pc1500_ce158_sdl.vhd` | The same, with the CE-158 RTL on the connector. Its RS-232 port is a pseudo-terminal of the host. Checks nothing | GHDL, VHDL-2008, SDL3 | `CE158=1 tools/pc1500_sdl.sh` (see [../../ce158/README.md](../../ce158/README.md)) |
| `components/tb/tb_upd4990ac.vhd` | uPD4990AC power-on time, 1 Hz output, time set, counter hold and release, TP 4096 Hz, interval | GHDL, VHDL-2008 | analyse `uPD4990AC.vhd`, then `tb_upd4990ac.vhd`; `ghdl -e tb_upd4990ac`; `ghdl -r tb_upd4990ac --stop-time=50ms` |

Expected output: no `FAIL:` lines. The uPD4990AC run ends with `ALL CHECKS PASSED`. The HM6116 and TC5514 runs print `assertion error` lines on purpose: they check that undefined-address writes and tAW violations are reported.

## Conventions used in these models

- Control inputs are active low, as in the datasheets, unless the datasheet pin is R/W (see TC5514).
- Undefined inputs (`U`, `X`, `Z`, `W`, `-`) are reported with an assertion, and the outputs go to `X`. The datasheets do not define these cases, so this is a model choice.
- Write processes read the address port directly, not a derived signal, to avoid a delta-cycle race (see HM6116.md).
- Every deviation from a datasheet is listed in the model's document under "Deviations".

## Synthesisable versions

`rtl/` holds a synthesisable version of every model (see [components/rtl/README.md](../../../components/rtl/README.md) and [rtl/README.md](../rtl/README.md)). Check them with `tools/pc1500_rtl.sh`.

## Coherence report

`PC1500_coherence_report.md` compares the board models with the manuals, the schematic, the data sheets, the Sail LH5801 model and PockEmul. It runs the PC-1500 ROM on the VHDL board and on a Sail reference board and compares the bus logs. `PC1500_connections.md` lists the board nets.

## LH5801 bus cycle

`LH5801_bus_timing.md` gives the LH5801 bus cycle from the LH5810 timing charts (IMG_4667 to IMG_4669), and tells how `components/rtl/LH5801_core.vhd` makes it.
