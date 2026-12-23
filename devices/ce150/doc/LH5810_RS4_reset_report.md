# Report: why CLOAD did not finish on the board model

Date: 2026-12-23. This version replaces the first version of the same day. The first version concluded that the RS4 change was wrong and that the missing gaps on the tape were the cause. Both conclusions were wrong. The section "What the first version said" gives the reasons.

Files:

- `pc1500/components/rtl/LH5810.vhd`
- `pc1500/devices/pc1500/rtl/PC1500_core.vhd`
- `nano/rtl/pc1500_emu.vhd`
- Test `TC-LH5810-117` in `pc1500/components/tb/TestCtrl/TC_LH5810_S01.vhd`

## Problem

The cassette read (`CLOAD`) of the PC-1500 did not finish in the simulation of the `nano` board. The tape played to its end, no program came into the memory, and the display stayed on BUSY. The Sail emulator loads the same tape bytes.

## Result

There are three causes. `CLOAD` works only when all three are corrected.

| Cause | Correction |
|---|---|
| PB4 of the LH5810 was 1 on the board | PB4 is 0 in `pc1500_emu.vhd` |
| A divider reset (RS4) did not clear CL0 | RS4 clears `serial_clk` in `LH5810.vhd` |
| The CPU runs the tone loop of the ROM too fast | 16 wait states in each read of F00FH in `PC1500_core.vhd` |

The test loads the program `10 A=123` from a tape of 111 bytes without gaps. These are the results of the full `CLOAD` on the board model:

| PB4 | RS4 clears `serial_clk` | Wait states | CLOAD |
|---|---|---|---|
| 0 | Yes | 16 | Loads, all bytes are correct |
| 0 | Yes | None | Does not load |
| 0 | No | 16 | Does not load |
| 0 | No | None | Does not load |
| 1 | Yes | 16 | Does not load |
| 1 | No | 16 | Does not load |
| 1 | Yes | None | Does not load |
| 1 | No | None | Does not load |

## Cause 1: PB4

The service manual of the PC-1500 gives PB4 as GND, "User area determination". The board pulled PB3 to PB6 to 1. PB3 is 1 on the export model, so only PB4 was wrong. This is a part of finding F6 of `PC1500_coherence_report.md`.

The CE-150 ROM reads PB4 at BBE3H when it makes the header of a tape file. The first byte of the header is 10H when PB4 is 0, and 18H when PB4 is 1. The bus log of the board shows that the ROM read 10H from the tape, compared it with 18H, and went back to look for the start mark.

This also explains a difference that the first version reported. The ROM on the board wrote `F8` to the tape where the Sail run wrote `F0`. Each tape byte holds one half of a data byte, low half first, so 18H starts with `F8` and 10H starts with `F0`.

Tapes that the board recorded with PB4 = 1 have the 18H header. The corrected board does not accept them.

## Cause 2: the divider reset

The ROM writes to F004H (RS=4) many times while it waits for the tape, and it reads CL0 through CL1 (bit 7 of F00AH) as a time limit. In the Sail trace, almost all of these writes come less than 512 clocks after the write before. With G = D7H, CL0 needs 2048 clocks to change. If CL0 is 1 and the reset does not clear it, CL0 stays 1 and the ROM gives up each time.

In the VHDL, `serial_clk` is the last stage of the divider. The old code cleared the counter but not this stage, so the divider was not fully reset. At divide by 128, these are the times after RS4:

| | Old code | New code |
|---|---|---|
| Next rising edge of CL0 | 64 or 128 clocks, from the old CL0 level | 64 clocks |
| Start bit of a byte | 65 or 129 clocks, from the old CL0 level | 65 clocks |

A test in the Sail emulator gave the same answer. A copy of the emulator that kept the CL1 level over RS4 loaded no tape, also when the tape had all its gaps.

`lh5810.pdf` says only that the operation resets the divider. It does not give the CL0 level. No measurement on a real chip exists. The evidence is that the ROM needs a low CL0 after the reset.

## Cause 3: the speed of the CPU

The ROM finds out which tone is on PB2 with a software loop at BE36H and BE53H. It counts the turns of the loop in each half wave. Fewer than 10 turns is the high tone (a 1). 10 turns or more is the low tone (a 0).

| | LH5801 (cycle counts of Sail) | cpu5801 on the board |
|---|---|---|
| One turn of the loop | 38 clocks | 23 clocks |
| Turns in a half wave of the high tone | 6 to 8 | 11 or 12 |
| Turns in a half wave of the low tone | 12 to 14 | 21 to 24 |

So the ROM took the high tone for the low tone. The loop reads F00FH once in each turn. With 16 wait states in this read, one turn takes 38 clocks. In a test bench with the tape reader of the ROM, 8 to 28 wait states read all 16 test values, and 0 or 4 did not.

The number is the generic `PB_WAITS` of `PC1500_core`. A value of 0 removes the wait states.

This is a correction for one loop only. The cpu5801 core is still not cycle accurate, and other loops of the ROM that measure time are still too fast.

## TC-LH5810-117

The old test measured the time to the first change of CL0. When CL0 was 1, the correct fall to 0 counted as an early change, so the test failed on the correct behavior.

The new test resets the divider from three phases with CL0 low and three phases with CL0 high. It makes these checks:

1. CL0 is low after the reset.
2. CL0 rises after the reset.
3. The first rising edge comes at the same time in all six cases.
4. The first rising edge comes within 64 ΦOS cycles.

The new test passes with the new `LH5810.vhd` (30 of 30 checks). It fails with the old one (6 errors).

## What the first version said

- "The change is wrong": the change is correct. The old test was wrong.
- "The cause is not the CL1 phase": the CL1 level is one of the three causes.
- "The tape that the board recorded has no idle time" is the cause: it is not. The tape that loads has no gaps.
- The recorder and player packets for the gaps (`83` and `C2`) are not in the code. The gaps are still useful for a tape that is the same as a real one, but `CLOAD` does not need them.
- "The suite passes with" the CL1 tie: `tools/run_tests.sh` does not compile `PC1500_core.vhd`, so it does not test the tie.

These parts of the first version stay correct: the tie of CL1 to CL0 agrees with the service manual, and a tape byte has 12 slots.

## Tests

These tests ran with the three corrections:

| Test | Result |
|---|---|
| `pc1500/tools/run_tests.sh` | 134 passed, 0 failed |
| `pc1500/tools/ce150_rtl.sh` | Passed, simulation and synthesis |
| `pc1500/tools/pc1500_rtl.sh` | Passed, simulation and synthesis |
| `pc1500/tools/lh5801_lht.sh` | Passed |
| `pc1500/tools/ce158_stream.sh` | Passed |
| `nano/tools/test_tape.py` | Passed |
| Paper feed on the board model, as in `nano/tools/test_feed.sh`, at 10.4 MHz | The key moved the paper by 450 steps |
| `cpm5801`, `make rtl-sim` | Passed |
| `nano/tools/test_ce158.py` | Passed, both sessions |
| Full `CLOAD` from these source files, with the CE-155 | Loads, all bytes are correct |

The `CLOAD` table in "Result" comes from copies of the source files with the same changes, without the CE-155.

`CSAVE` also works on the board model. The test used the program `10 A=123`, `20 PRINT A`, `30 GOTO 10`, without the CE-155 and at 10.4 MHz:

- The board recorded 141 bytes. They are the same as the 141 bytes that Sail writes for this program, and the header starts with 10H.
- `CLOAD` of these 141 bytes in a second run gave the same program in the memory.

The player of the test sends the bytes without the pauses between the blocks. The ROM wrote pauses of 71 and 68 slots, and Sail has 71 and 71.

## Not tested

- A program of more than three lines.
- `CSAVE` with a file name.
- `CSAVE` and `CLOAD` through a `.wav` file with `nano/tools/ce150tape.py`.
- The FPGA. The simulations of `CSAVE` and `CLOAD` ran at 10.4 MHz, and the board runs at 27 MHz. The wait states count pOS periods, so the clock must not make a difference.
- `pc1500_xram_emu.vhd` still has PB4 = 1. It has no CE-150.

## How to repeat

1. In `pc1500`, run `tools/run_tests.sh`. Expect 134 passed.
2. Remove `serial_clk <= '0';` from the RS=0100 branch of `components/rtl/LH5810.vhd`. Run `tools/run_tests.sh S01`. Expect TC-LH5810-117 to fail. The log is `build/work/cfg_S01.sim.log`.
3. Put the line back.
4. For a `CLOAD` on the board model, run `nano/tools/test.sh` with `TAPE_PRE` set to the tape bytes in hexadecimal and with the keys of `CLOAD`. Set `WRLOG` to the addresses of the program to see the bytes that the ROM writes.
