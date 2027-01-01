# Test report

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

## Run of 2026-12-24

The commands of `pc1500` use the sources of commit bd114b2, on macOS (Apple silicon), GHDL 6.0.

| Command | Result | Detail |
|---|---|---|
| `tools/run_tests.sh` | pass | LH5810 suite and legacy runs |
| `tools/lh5801_lht.sh` | pass | with the expected failures of `chip-xfail.txt` |
| `tools/pc1500_rtl.sh` | pass | |
| `tools/ce150_rtl.sh` | pass | |
| `tools/ce155_rtl.sh` | pass | |
| `tools/ce158_sim.sh` | pass | 74 checks |
| `tools/ce158_rtl.sh` | pass | |
| `tools/ce158_stream.sh` | pass | |
| `tools/microsd1500_rtl.sh` | pass | |
| `tools/xram_rtl.sh` | pass | |
| `tb_chips`, `tb_hm6116` (by hand) | pass | |

The commands of `nano1500` ran before commit bd114b2. That commit changes only comments in the VHDL files that `nano1500` uses.

| Command | Result | Detail |
|---|---|---|
| `nano1500/tools/test.sh 1500` | pass | The picture shows `NEW0?:CHECK` |
| `nano1500/tools/test_ce158.py` | pass | about 18 minutes |
| `nano1500/tools/synth.sh` | pass | |
| `make -C nano1500/board` | pass | Timing passes at 27 MHz. LUT4 87 %, BSRAM 44 of 46 |

Not run: `tools/mutation_sweep.py` (the LH5810 RTL did not change since its last sweep), `tools/coherence/run.sh`, `microsd1500/tools/test_fat32.py` (long), and any test on a board.

## Traceability

[requirements.md](requirements.md) names the evidence for each requirement. The LH5810 has its own [traceability table](../../components/doc/LH5810_traceability.md). These requirements have no automatic test in this repository:

| Requirements | How they can be verified |
|---|---|
| SRC-03, SRC-04 | By hand, or with the script of the `release` skill |
| BRD-01, BRD-02, SIM-01 | By hand |
| SD-02 | `microsd1500/tools/test_fat32.py` |
| CHP-03, CHP-04 | Partly. Add testbenches for the other chips |

## Limits of the evidence

- A simulation shows the behavior of the sources, not of a real PC-1500.
- The synthesis checks use generic logic. Only `nano1500` shows the result on an FPGA.
