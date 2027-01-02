# Synthesis status of the PC-1500 models and modules

Status of 2026-12-24. It says which source is a simulation model, which is
synthesisable, how to check it and what the last check gave.

## Two axes: kind and level

The repository is organised on two axes.

**Kind of file** (a folder with this name in every place below):

| Folder | What it is | Synthesisable |
|---|---|---|
| `rtl/` | **Synthesisable versions**, with the same entity names as the models and the same ports where hardware allows. | Yes |
| `sim/` | **Simulation models.** They follow the datasheet pin by pin: bidirectional buses, `after` delays, assertions, `'X'` outputs, level-sensitive writes, `real` signals for analog parts. | No |
| `tb/` | **Testbenches.** Entities without ports; they drive stimuli and check results. | No |
| `doc/` | Specification, requirements, netlists, notes on each model. | |

**Level**:

| Folder | Contents |
|---|---|
| `components/` | The chips. One file per chip and kind. Several devices use the same chip, and it exists once. `components/tb/` also holds the LH5810 verification environment (OSVVM, `TestCtrl/`, `VC/`). |
| `devices/*/` | The machine and the modules: their netlists (`CE158.vhd`, `PC1500.vhd`, ...), the board-level analog parts, their own testbenches and netlist documents. A device uses the chips of `components/` and never has a copy of one. `devices/ce150/`, `devices/microsd1500/` and `devices/pc1500_xram/` have RTL and testbenches, and no simulation model. `devices/pc1500/sdl/` is the SDL3 window, `devices/ce158/host/` the pseudo-terminal bridge. |

Two sets of entities share names (the model and its RTL), so compile the
simulation set and the RTL set into different libraries. The CE-155 and CE-158
scripts use library `ce155` and `ce158` for the RTL.

### What changes between a simulation model and its RTL

- A new `clk` port (`sysclk` for the uPD4990AC). Writes are synchronous on
  `clk`, which must be much faster than the bus cycle.
- A bidirectional bus is split into `DI`, `DO` and `DOE` (`'1'` = the chip
  drives the bus). Inputs `_I`, outputs `_O`, enables `_OE` for the chips with
  bit-programmable pins.
- No delays, no assertions, no `'X'` outputs: an undefined value cannot exist
  in hardware.
- A design with tri-state pins is in two entities. `X_core` has none, and `X`
  is a pin wrapper with only the buffers. Use `X_core` inside an FPGA. The
  wrappers are `LH5810`, `uPD4990AC`, `PC1500` and `CE155`.

Per-chip differences are in the header of each file and in
[components/rtl/README.md](../components/rtl/README.md).

## Which parts are synthesisable

Every entity in the table below passes the checks (no latch, no multiple
driver, no undriven wire, no tri-state buffer outside a pin wrapper).

| Design | Entities | Cells (Yosys, generic logic) |
|---|---|---|
| Glue logic | `TC40H000F`, `TC40H138`, `TC40H139`, `TC50H001F` | 4 to 16 |
| Memories | `HM6116` (about 35,000), `TC5514` (about 9,400), `SC613128F` (about 24,000) | see note |
| LCD | `SC882G` (about 1,700), `LF8082GE` (empty placeholder) | |
| I/O, clock | `LH5810_core`, `uPD4990AC_core` | about 1,000 and 1,400 |
| PIA | `R65C21_core`, `R65C21` | about 350 and 380 |
| CPU | `LH5801` (needs the cpu5801 core) | about 4,100 |
| Board | `PC1500_core`, `PC1500` | about 101,700 and 99,600 |
| CE-155 | `CE155_core`, `CE155` | about 141,500 and 178,300 |
| CE-158 | `CE158` with `CDP1854A`, `HD14569B`, `SC613128A07`, `CE158_clk` | about 22,700 |
| CE-158 serial stream | `RS232_STREAM` | not counted |
| CE-150 | `CE150`, `CE150_link`, `CE150_cmt` | about 14,300, 55,600 and 1,100 |
| microSD | `microsd1500` with its ROM and SPI port | about 56,300 |
| IWS Video Interface | `iws_video` with its ROM, font and RAMs, and `MC6845` | about 367,100 and 1,000 |
| Extended RAM | `pc1500_xram` | see `tools/xram_rtl.sh` |

Cell counts come from Yosys without a memory target, so memories and ROMs
count as plain logic. On an FPGA, `HM6116`, `TC5514` and `SC613128F` should map
to RAM blocks; the first two have an asynchronous read and map to distributed
RAM, `SC613128F` has a registered read for block RAM.

### Not synthesisable

`SN75188` and `SN75189A` (RS-232 driver and receiver, in `components/sim/`)
are analog models with `real` signals and `after` delays. They exist only for
the CE-158 simulation (`tools/ce158_sim.sh`). `devices/ce158/sim/CE158_analog.vhd` and
`devices/ce158/host/RS232_PTY.vhd` (host pseudo-terminal) are also simulation-only.

The logic chips of the CE-158 (`SN74LS04`, `TC40H010`, `TC40H027`, `TC40H074`,
`TC40H368`) are plain RTL without delays. The CE-158 simulation model uses
them as they are.

## How to check

```sh
tools/pc1500_rtl.sh     # PC-1500: chips, LH5801, board
tools/ce155_rtl.sh      # CE-155
tools/ce158_rtl.sh      # CE-158
tools/ce158_stream.sh   # CE-158 with its byte stream end
tools/ce150_rtl.sh      # CE-150
tools/microsd1500_rtl.sh  # microSD interface
tools/xram_rtl.sh       # extended RAM
```

Each script does two things (some have more testbenches than listed here):

1. **Simulation.** It runs a testbench against the RTL (`tb_rtl`,
   `tb_upd4990ac`, `tb_lh5801`, `tb_ce155_rtl`, `tb_ce158_rtl`). The CE-155 and
   CE-158 testbenches give the RTL and the simulation model the same stimuli
   and compare them.
2. **Synthesis.** GHDL `--synth` writes Verilog, then Yosys runs `check
   -assert`, a search for latches, and a count of `$_TBUF_` tri-state buffers.
   Only the pin wrappers may have tri-state buffers.

The scripts need GHDL 6.0 (`--std=08`) and Yosys. Set `GHDL` if `ghdl` is not
on the `PATH`, and `BUILD` to choose the output folder (default `build/`).
They exit 1 on any failure.

### Dependency outside this repository

`LH5801_core` instantiates the CPU from library `cpu5801`, the sibling project
`../cpu5801` (files `lh5801_Pack`, `lh5801_ISA_pkg`, `lh5801_Reg`,
`lh5801_ALU`, `lh5801_MCode`, `lh5801` in `src/`). Set `CPU5801_DIR` if it is
elsewhere. Without it, `pc1500_rtl.sh` skips `LH5801` and the whole board. All
the other sources of `PC1500_core` are in `components/rtl/` and `devices/pc1500/rtl/`. The ROM contents are in `components/rtl/SC613128F_pkg.vhd`
(generated by `tools/pc1500_rom2vhdl.py`).

## Result of 2026-12-24

| Script | Simulation | Synthesis |
|---|---|---|
| `pc1500_rtl.sh` | pass | All entities pass |
| `ce155_rtl.sh` | `tb_ce155_rtl`: PASS, 26 checks | `CE155_core`, `CE155`: pass |
| `ce158_rtl.sh` | `tb_ce158_rtl`: PASS, 79 checks | `LH5810_core`, `CDP1854A`, `HD14569B`, `SC613128A07`, `CE158`: pass |
| `ce158_stream.sh` | `tb_ce158_stream`: PASS, 25 checks | `RS232_STREAM`: pass |
| `ce150_rtl.sh` | `tb_ce150_rtl` 19, `tb_ce150_plotter` 15, `tb_ce150_link` 24, `tb_ce150_cmt` 11 checks: PASS | `CE150`, `CE150_link`, `CE150_cmt`: pass |
| `microsd1500_rtl.sh` | `tb_microsd1500`: PASS, 21 checks | `microsd1500`: pass |
| `xram_rtl.sh` | `tb_pc1500_xram`: PASS, 41, 57 and 59 checks in three modes | `pc1500_xram`: no latch, no tri-state, 22 block RAMs |

### Known warnings

- `PC1500_core` and `PC1500` give about 15,700 and 20,100 Yosys "logic loop"
  notes. The cpu5801 microcode decodes `D_In` without a register in the M1
  cycle and its bus controls feed back to the memory enables. The script
  accepts these notes and fails on any other warning, and runs `check`
  instead of `check -assert` for these two entities.
- The reset value of every memory is zero. This is a simulation and FPGA
  convention; a real SRAM is undefined at power-up.
- The LCD chain is a digital stand-in: the manual gives no HA frequency
  (`HA_DIV` is a generic) and the real H lines are multi-level.

## Conventions for the source files

Every file in `components/rtl/` starts with the same header: entity and architecture,
file path, purpose, reference model, documentation, behaviour or truth table,
differences from the simulation model. Ports carry a comment with polarity,
width and role (and the package pin where the source gave one). Paths in
headers are relative to the project root.
