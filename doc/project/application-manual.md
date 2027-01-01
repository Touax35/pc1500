# Application manual

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

This manual is for a person who uses a chip or a module of this repository in another design. The repository `nano1500` does this.

## Rules

- Take the files from `rtl/`. The files in `sim/` cannot be synthesized.
- Use `X_core` inside an FPGA. Use the pin wrapper `X` at a real pin only.
- Give `clk` a frequency much higher than the bus cycle.
- Compile a module and its simulation model into different libraries, because the entity names are the same.

## Use a chip

Add the file of the chip and its packages to your project. The header of each file gives its ports, and the files that it needs. For example, `LH5810_core` needs `components/rtl/LH5810_pkg.vhd` and `components/rtl/LH5810.vhd`.

## Use the board

`devices/pc1500/rtl/PC1500_core.vhd` is the PC-1500 without pins. It needs the chips of `components/rtl/` and the CPU from `../cpu5801`, in library `cpu5801`. `tools/pc1500_rtl.sh` has the compile order.

Give it `clk`, `SYSCLK`, a 32768 Hz clock for the calendar chip, a reset and the key inputs `KEY_IN`. Take the key strobes from `PA` and `PB`.

## Add a module to the board

Connect the module to the `MOD_*` ports:

| Module port | Board port |
|---|---|
| `AD` | `MOD_AD` |
| `DI` | `MOD_DO` |
| `DO`, `DOE` | `MOD_DI`, `MOD_DIE` |
| `RW` | `MOD_RW` |
| `ME1`, `DME0` | `MOD_ME1`, `MOD_DME0` |
| `PV`, `PU` | `MOD_PV`, `MOD_PU` |
| `PHI_OS` | `MOD_POS` |

With more than one module, give `MOD_DI` the OR of the data of the modules that drive, and `MOD_DIE` the OR of their `DOE`. Do not connect two modules that use the same addresses. [specification.md](specification.md) has the address maps.

`nano1500/rtl/pc1500_emu.vhd` is a complete example with all the modules.

## Write a new module

Follow `devices/ce150/` or `devices/microsd1500/`:

1. Make `devices/NAME/` with `rtl/`, `tb/`, `doc/` and a `README.md`.
2. Use the chips of `components/`. Do not copy them.
3. Write `tools/NAME_rtl.sh`: a simulation that checks itself, then GHDL `--synth` and Yosys `check -assert`.
4. Add the addresses to [specification.md](specification.md) and the script to [test-plan.md](test-plan.md).
