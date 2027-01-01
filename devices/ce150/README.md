# CE-150

The Sharp CE-150 is the color graphic printer with the built-in cassette interface of the PC-1500. This directory holds its digital part for the FPGA. The plan is in [PLAN.md](PLAN.md). The facts and their status are in [doc/CE150_connections.md](doc/CE150_connections.md).

## Status

| Part | State |
|---|---|
| ROM at A000H-BFFFH (ME0, PV low) | done |
| LH5811 at B000H (ME1) | done |
| Plugged into `nano1500/rtl/pc1500_emu.vhd` (generic `CE150_ON`) | done |
| Plotter model (steppers, home sensor on PB2) | done, unit tested |
| Pen tracking, color revolver in `CE150_plotter` (no snoop), packet link `CE150_link`, paper window `nano1500/host/nano_paper` | done. Verified in GHDL: `COLOR 1`, `2`, `3` each with `LPRINT "A"` draw an upright blue, green and red A (`doc/example_colors.svg`) |
| Paper feed and pen-change answers of the mechanics | not modeled (the ROM did not need them for `LPRINT "A"`) |
| Cassette: relays, demodulator, encoder (`CE150_cmt`), host tool `nano1500/tools/ce150tape.py` | RTL and host tests pass. ROM round trip in GHDL: see the doc |
| Sail reference | done: `sail5801 --ce150` (`src/c/ce150.c`): printer and cassette (`CSAVE`, `CLOAD`, tape file and WAV file). The CE-150 ROM times the cassette with PB2 and with the CL1 clock input (the serial clock looped back, MSK bit 7), see `sail5801/README.md` |

With the stub, `LPRINT` still waits for a printer that never answers. The plotter model is the next step.

## Files

| File | Content |
|---|---|
| `rtl/CE150.vhd` | The board: ROM decode, LH5810_core with its chip select, split data bus, INT |
| `rtl/CE150_plotter.vhd` | Two stepper rings from OPC, position counters, home sensor on PB2 |
| `rtl/CE150_link.vhd` | Packs step sums into 3 byte packets on the aux stream, takes the feed key and battery bytes |
| `rtl/CE150_cmt.vhd` | Relays, tape output demodulator, tape input encoder with a 16 byte queue |
| `rtl/CE150_rom.vhd` | 8 KB ROM, synchronous read (block RAM) |
| `rtl/CE150_rom_pkg.vhd` | ROM contents of `CE-150_1.ROM`. Generated, do not edit |
| `tb/tb_ce150_rtl.vhd` | Bus test |
| `tb/tb_ce150_plotter.vhd` | Plotter unit test |
| `tb/tb_ce150_link.vhd` | Link test (packet bytes, flush rules, host bytes) |
| `tb/tb_ce150_cmt.vhd` | Cassette test (against `LH5810_core`) |
| `doc/manual/` | The service manuals, and the manuals of the TRS-80 version |
| `doc/CE150_top.jpeg` | Photograph of the printer from above |
| `doc/CE150_link.md` | The packet format |
| `doc/CE150_connections.md` | What the RTL assumes, with a status for each fact |

## ROM image

The package holds `lhconf/rom/ce150/CE-150_1.ROM`. It is `CE-150.ROM` with two delay loops shortened, so a simulation finishes sooner. To build with the original image:

```sh
tools/ce150_rom2vhdl.py ../lhconf/rom/ce150/CE-150.ROM devices/ce150/rtl/CE150_rom_pkg.vhd
```

Run the command from the `pc1500` directory.

## How to verify

```sh
tools/ce150_rtl.sh
```

It runs the bus test, then GHDL `--synth` and Yosys `check -assert` (no latch, no multiple driver, no tri-state).

## Port use seen in a run

The ROM sets DDA = DFH and DDB = 3BH after a reset. So PB2, PB6 and PB7 are inputs, and PB0, PB1, PB3, PB4 and PB5 are outputs. This comes from a GHDL run of the board, not from the schematic.

## Limits

- Chip select of the LH5811 mirrors over B000H-BFFFH. This is inferred.
- The ROM answers in ME0 only. The LH5811 answers in ME1 only.
- Not modeled: battery charge, adapter, motor torque, paper.
