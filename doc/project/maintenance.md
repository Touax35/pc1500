# Maintenance

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

## After a change

| Changed | Run |
|---|---|
| `components/rtl/LH5810*` | `tools/run_tests.sh`, `tools/mutation_sweep.py`, `tools/gen_traceability.py`, then the module scripts that use `LH5810_core` |
| Another file in `components/` | `tools/pc1500_rtl.sh` and the scripts of the modules that use it |
| `devices/NAME/` | `tools/NAME_rtl.sh` |
| The board | `tools/pc1500_rtl.sh`, `nano1500/tools/test.sh 1500` |
| A ROM image in `lhconf/rom` | The generator of its package (see [design.md](design.md)), then the module script |
| `sail5801/test/cases*` | Copy them into `components/tb/lht/`, then `tools/lh5801_lht.sh` |

`nano1500` builds with these sources. A change of a port needs a change there.

## Release

Use the `release` skill of the workspace. It runs every command of [test-plan.md](test-plan.md). Write the results in [test-report.md](test-report.md).

## Third-party code

| Part | Origin | Update |
|---|---|---|
| `vendor/OsvvmLibraries` | OSVVM, submodule | Change the submodule commit, run `tools/run_tests.sh -r` |
| `devices/pc1500/sdl/stb_truetype.h`, the view and key code | Copied from `sail5801` | Copy again, keep the marked changes |

[NOTICE.md](../../NOTICE.md) has the origins and the licences. The ROM packages hold ROMs of Sharp, which the GPL does not cover.

## Known problems and limits

| Problem | Where it is described |
|---|---|
| The cpu5801 core gives logic loops in the board | [doc/SYNTHESIS.md](../SYNTHESIS.md) |
| The INT to MI inversion of the board is an assumption. Some nets were not read from the schematic | [devices/pc1500/rtl](../../devices/pc1500/rtl/README.md) |
| Coherence fixes F1, F4, F5, F6 and F15 are not in the models | [coherence report](../../devices/pc1500/doc/PC1500_coherence_report.md) |
| `LF8082GE` is an empty placeholder | [components/rtl](../../components/rtl/README.md) |
| CE-155 bank 3 select comes from the Sail memory map, not from a schematic | [devices/ce155](../../devices/ce155/README.md) |
| The microSD ROM does not have the `P` and `V` forms or the data files | [devices/microsd1500](../../devices/microsd1500/README.md) |

## Glossary

| Term | Meaning |
|---|---|
| ME0, ME1 | The two 64 KB memory spaces of the LH5801 |
| PU, PV | Bank flip-flops of the LH5801 |
| pOS | The clock phase of the CPU bus |
| LH5810, LH5811 | I/O controller with three ports, a serial interface and interrupts |
| Module | A device on the 60-pin connector |
| DUT | Design under test |
