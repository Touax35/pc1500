# Design

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

## Overview

```
                 sail5801 (reference model, .lht cases)
                      |
 cpu5801 core --> LH5801 pin logic --+
                                     |
 components/ (chips) ----------> devices/pc1500 (board) <-- MOD_* --> ce150, ce155, ce158,
     LH5810, RAM, ROM, LCD, ...                                       microsd1500, pc1500_xram
                                     |
                          nano1500 (FPGA project, other repository)
```

## Organization

The repository has two axes: the kind of file (`rtl`, `sim`, `tb`, `doc`) and the level (`components`, `devices`). A device is built from components. It never holds a copy of one. [doc/SYNTHESIS.md](../SYNTHESIS.md) explains both axes.

## Design decisions

| Decision | Reason |
|---|---|
| A simulation model and a separate synthesizable version | The models keep the datasheet behavior (delays, `'X'`, level-sensitive writes). Hardware cannot have it. |
| Synchronous writes on a fast `clk` | No latches in the FPGA. |
| `_core` without tri-state, and a pin wrapper | An FPGA has no internal tri-state buses. |
| The data bus of the board is the OR of the enabled devices | The same reason. Two drivers give the OR, not `'X'`. |
| The LH5810 chip select uses ME1 | A ROM read at F000H-FFFFH in ME0 selected the LH5810 also (decision D9 in [PLAN.md](../../PLAN.md)). |
| The CPU is the `cpu5801` core with pin logic around it | One CPU design in the workspace. |
| ROM contents are in generated VHDL packages | GHDL and synthesis need no file at run time. The images come from `lhconf/rom`. |

## ROM packages

| Package | Generator |
|---|---|
| `components/rtl/SC613128F_pkg.vhd` (system ROM) | `tools/pc1500_rom2vhdl.py` |
| `components/sim/SC613128A07_pkg.vhd` (CE-158) | `tools/ce158_rom2vhdl.py` |
| `devices/ce150/rtl/CE150_rom_pkg.vhd` | `tools/ce150_rom2vhdl.py` |
| `devices/microsd1500/rtl/microsd1500_rom_pkg.vhd` | `tools/microsd1500_rom2vhdl.py` |

Do not edit a generated package. Run the generator again.

## Design of each part

| Part | Document |
|---|---|
| LH5810 | [specification](../../components/doc/LH5810_specification.md) |
| Synthesizable chips | [components/rtl](../../components/rtl/README.md) |
| Board | [devices/pc1500/rtl](../../devices/pc1500/rtl/README.md), [bus timing](../../devices/pc1500/doc/LH5801_bus_timing.md) |
| CE-150 | [devices/ce150](../../devices/ce150/README.md) |
| CE-155 | [devices/ce155](../../devices/ce155/README.md) |
| CE-158 | [devices/ce158](../../devices/ce158/README.md), [synthesizable](../../devices/ce158/rtl/README.md) |
| microSD | [devices/microsd1500](../../devices/microsd1500/README.md) |
| Extended RAM | [devices/pc1500_xram](../../devices/pc1500_xram/README.md) |
