# User guide

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

This guide is for a person who wants to run the simulated PC-1500 and to check the sources. The names of the folders are relative to the repository.

## Install

Read [BUILD.md](../../BUILD.md). You need GHDL 6.0 (`--std=08`), Yosys for the synthesis checks, and SDL3 for the window. Put `cpu5801` next to this repository. For the LH5810 regression, fetch the OSVVM submodule as [README.md](../../README.md) says.

## Run the simulated PC-1500

```sh
tools/pc1500_sdl.sh                # the board
CE158=1 tools/pc1500_sdl.sh        # with a CE-158
```

Close the window to stop. You need GHDL with the LLVM or GCC back end.

After a start the machine shows `NEW0?:CHECK`. Press ON, then DEL, then type `NEW0`.

The simulation is much slower than the real machine. For daily work use the emulator of `sail5801`, or the FPGA board of `nano1500`.

The keys and the display are described in [LCD.md](../../devices/pc1500/doc/LCD.md). The serial line of the CE-158 is described in [devices/ce158](../../devices/ce158/README.md).

## Run the checks

```sh
tools/run_tests.sh                 # LH5810 regression
tools/pc1500_rtl.sh                # chips, LH5801, board
tools/ce150_rtl.sh                 # one script for each module
```

[test-plan.md](test-plan.md) lists all of them. Each script exits with 0 when all passes.

## Problems

| Symptom | Cause and remedy |
|---|---|
| `ghdl: command not found` | Set `GHDL` to the program. |
| The board and the LH5801 are skipped | `cpu5801` is missing. Set `CPU5801_DIR`. |
| Yosys reports logic loops in `PC1500_core` | This is known. See [doc/SYNTHESIS.md](../SYNTHESIS.md). |
| `pc1500_xram: cannot open` | Give `INIT_FILE` as an absolute path. |
| `TERMINAL` gives ERROR 51 | Type `NEW` first. It needs more than 570 free bytes. |
