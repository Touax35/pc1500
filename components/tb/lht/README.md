# LH5801 chip tests from the Sail model

SPDX-License-Identifier: GPL-3.0-or-later

The `.lht` cases of the Sail model of the LH5801 (`sail5801/test`), run on the LH5801 chip (`components/rtl/LH5801_core.vhd`, the cpu5801 core inside) with `components/tb/tb_lh5801_lht.vhd`. The case format is in [README-sail-test-format.md](README-sail-test-format.md), copied from the Sail repository.

| Path | Contents |
|---|---|
| `cases/` | Instructions of the manual. Run with `V_Register` 0 and 1. |
| `cases-strict/` | V register opcodes must be illegal. Run with `V_Register` 0. |
| `cases-v/` | The V register instructions. Run with `V_Register` 1. |
| `chip-xfail.txt` | Cases that the chip fails for a known reason (below). |

The files in `cases*/` are copies of `sail5801/test/cases*/`. Do not change them here: change them in the Sail repository and copy them again.

## Run

```sh
tools/lh5801_lht.sh                 # all files, V_Register 0 and 1
tools/lh5801_lht.sh -k shift        # the files with "shift" in the name
tools/lh5801_lht.sh cases/adc       # one file, both settings
```

Needs the cpu5801 sources (`CPU5801_DIR`, default `../cpu5801`), GHDL and Python 3. The exit status is 0 when every case passes (or is an expected failure).

Result of 2026-12-16: 20 files with `V_Register` 0 and 21 with `V_Register` 1, no failure. `cases/timer` has 3 passes and 6 expected failures.

## How a case runs

For each case the testbench resets the chip, so the pOS phase, the bus phase and the timer divider start the same way. It then loads the registers through the debug port `DIR` and lets the chip run `step N` instructions through its pins, on a 64 KB memory for ME0 and one for ME1. A step ends with the machine cycle in which `InstEnd` is high. The testbench then compares the complete register state (`REG`) and both memories with the expected state, as the Sail runner does.

The debug ports `InstEnd`, `CycEnd`, `HALT`, `REG`, `DIRSet` and `DIR` of `LH5801_core` are not pins. `LH5801.vhd` leaves them open.

## What the cases do not test

- Cycle counts (`expect cycles=N` is ignored). The chip has no instruction timing of the real CPU: each microstep of the core is one machine cycle (2 pOS periods).
- Interrupts from the NMI and MI pins: the cases set `IR` directly.
- WAIT, BRQ and the LCD timing: `components/tb/tb_lh5801.vhd` checks them.

## Expected failures

The 6 expected failures of `cases/timer` count CPU cycles of the real LH5801 (a halted step is 1 cycle, a NOP is 5). On the chip a halted step is 2 pOS periods and a NOP is 2, so the timer, which follows pOS / 64 as the manual says, steps at a different step count. Reasons are in `chip-xfail.txt`. If the timing of the core changes and a case passes, the run reports `XPASS` and fails: remove its line.
