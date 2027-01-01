# Test plan

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

## Levels

| Level | What it shows |
|---|---|
| Testbench with checks | A design gives the expected results |
| Comparison | The RTL gives the same results as the model, or the chip the same as Sail |
| Synthesis check | GHDL `--synth` and Yosys accept the design: no latch, no multiple driver |
| Mutation | The LH5810 tests find deliberate faults |
| Manual | A person looks at the result |

## Commands

| Command | Covers | Needs |
|---|---|---|
| `tools/run_tests.sh` | LH5810, 130 test cases | OSVVM |
| `tools/lh5801_lht.sh` | LH5801 chip against the Sail cases | `cpu5801` |
| `tools/pc1500_rtl.sh` | RTL chips, LH5801, board synthesis | `cpu5801`, Yosys |
| `tools/ce150_rtl.sh` | CE-150 | Yosys |
| `tools/ce155_rtl.sh` | CE-155 RTL against its model | Yosys |
| `tools/ce158_sim.sh` | CE-158 simulation model | |
| `tools/ce158_rtl.sh` | CE-158 RTL against its model | Yosys |
| `tools/ce158_stream.sh` | CE-158 with its byte stream end | Yosys |
| `tools/microsd1500_rtl.sh` | microSD address decode | Yosys |
| `tools/xram_rtl.sh` | Extended RAM | Yosys |

In other repositories, which use this one:

| Command | Covers |
|---|---|
| `microsd1500/tools/test_fat32.py` | microSD ROM on the CPU with a card model (long) |
| `nano1500/tools/test.sh 1500` | The board boots to `NEW0?:CHECK` |
| `nano1500/tools/test_ce158.py` | BASIC sessions with the CE-158, compared with Sail |
| `nano1500/tools/synth.sh`, `make -C nano1500/board` | The FPGA build and its timing |

## Run by hand

`components/tb/tb_chips.vhd` and `components/tb/tb_hm6116.vhd` test simulation models. No script runs them. From the repository folder:

```sh
for f in TC40H000F TC40H138 TC40H139 TC50H001F HM6116 TC5514; do
  ghdl -a --std=08 -frelaxed --workdir=build components/sim/$f.vhd
done
ghdl -a --std=08 -frelaxed --workdir=build components/tb/tb_chips.vhd
ghdl --elab-run --std=08 -frelaxed --workdir=build tb_chips --stop-time=10ms
```

Each prints `ALL CHECKS PASSED`. The assertion errors before that line are faults that the testbench causes on purpose.

`tools/coherence/run.sh` compares the board with the Sail model. It needs the `sail5801` build. Its open points are in the [report](../../devices/pc1500/doc/PC1500_coherence_report.md).

## Not tested

- The board testbench `devices/pc1500/tb/tb_pc1500.vhd` has no checks.
- No test compares a module with a real module.
- The microSD interface was not tried with a real card on a board.
- The SDL window has no automatic test.
- The calendar chip is tested by `tb_upd4990ac` only for its RTL.
