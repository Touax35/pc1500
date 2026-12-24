# Specification

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

This page gives the external behavior that another design can use. The detail of each part is in the document of the part.

## Kinds of source

| Folder | Content | Synthesizable |
|---|---|---|
| `rtl/` | Designs with a `clk` port, split buses, no delays | yes |
| `sim/` | Datasheet models: bidirectional buses, delays, assertions, `'X'` | no |
| `tb/` | Testbenches | no |

The conventions of the synthesizable files (clock, `DI`/`DO`/`DOE`, `_core` and pin wrapper) are in [components/rtl/README.md](../../components/rtl/README.md). They are part of this specification.

A simulation model and its synthesizable version have the same entity name. Compile them into different libraries.

## Address maps

| Design | Space | Addresses | Condition | Content |
|---|---|---|---|---|
| Board | ME0 | 4000H-47FFH | | user RAM |
| Board | ME0 | 7000H-7FFFH | | display and system RAM |
| Board | ME0 | C000H-FFFFH | | system ROM |
| Board | ME1 | F000H-FFFFH | | LH5810 |
| `CE155` | ME0 | 3800H-3FFFH, 4800H-5FFFH | | RAM, 8 KB |
| `CE158` | ME0 | 8000H-9FFFH | PV = 1, bank by PU | ROM |
| `CE158` | ME1 | D000H-D3FFH | | LH5811 and UART |
| `CE150` | ME0 | A000H-BFFFH | PV = 0 | ROM |
| `CE150` | ME1 | B000H-BFFFH | | LH5811 (mirrored, inferred) |
| `microsd1500` | ME0 | 8000H-9FFFH | PV = 0, bank by PU | ROM |
| `microsd1500` | ME1 | 9000H-97FFH | | LH5810 |
| `microsd1500` | ME1 | 9800H-9FFFH | | RAM, 2 KB |
| `pc1500_xram` | ME0 | 0000H-3FFFH, 4800H-6FFFH, 8000H-BFFFH | | RAM, 42 KB |

The netlist of the board, with the sources of each fact, is in [PC1500_connections.md](../../devices/pc1500/doc/PC1500_connections.md).

`pc1500_xram` cannot work with a module that uses the same ME0 addresses: the CE-150, the CE-155, the CE-158 or the microSD interface. The CE-150, the CE-158 and the microSD interface can work together.

## Module interface

A module plugs into the `MOD_*` ports of `PC1500_core`. A module entity has these ports:

| Port | Meaning |
|---|---|
| `clk` | Clock, much faster than the bus cycle |
| `RESET` | 1 is power-on reset |
| `PHI_OS` | pOS |
| `AD(15 downto 0)` | Address |
| `DI`, `DO`, `DOE` | Write data, read data, 1 when the module drives the bus |
| `ME1`, `RW`, `DME0` | ME1 strobe, 1 is a read, ME0 disable from the LH5810 |
| `PU`, `PV` | Bank flip-flops of the CPU |
| `INT_O` | 1 pulls the INT line up |

The CE-155 is older than this list and has the ports of its netlist (`Y0`, `S`, `ODn`, `RWn`). `pc1500_xram` follows the CE-155. See each entity for the exact ports.

## Host interfaces of the simulation

| Interface | Description |
|---|---|
| SDL3 window | LCD and keyboard ([LCD.md](../../devices/pc1500/doc/LCD.md)) |
| CE-158 pseudo-terminal | RS-232 port of the CE-158 RTL ([devices/ce158](../../devices/ce158/README.md)) |
| `RS232_STREAM` | The same port as two byte streams, for an FPGA |
| CE-150 aux stream | Plotter and cassette packets ([CE150_link.md](../../devices/ce150/doc/CE150_link.md)) |
| `pc1500_xram` preload | Text file of hex bytes ([format](../../devices/pc1500_xram/README.md)) |

## Environment variables of the scripts

| Variable | Meaning |
|---|---|
| `GHDL` | GHDL program |
| `BUILD` | Output folder (default under `build/`) |
| `CPU5801_DIR` | The `cpu5801` repository (default `../cpu5801`) |
| `CE158` | 1 adds the CE-158 to `pc1500_sdl.sh` |
