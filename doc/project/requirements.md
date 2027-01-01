# Requirements

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky

These requirements were written in December 2026 from the code and the tests, after the code. They describe what `pc1500` does and must continue to do. The project owner has not yet approved them.

The LH5810 is the exception. It has 145 normative requirements of its own, in [LH5810_requirements.md](../../components/doc/LH5810_requirements.md), with a [traceability table](../../components/doc/LH5810_traceability.md). The microSD interface has its own [specification](../../devices/microsd1500/doc/SPECIFICATION.md). This page does not repeat them.

The column "Verified by" names the evidence. "none" means that no test in this repository covers the requirement. "manual" means that a person checks it by hand. [test-report.md](test-report.md) has the results.

## Scope

`pc1500` holds VHDL models of the chips of the Sharp PC-1500, of its board and of modules that plug into it. It does not hold the CPU core (repository `cpu5801`), the CPU reference model (`sail5801`), the ROM of the microSD interface (`microsd1500`) or an FPGA project (`nano1500`).

## Sources

| ID | Requirement | Verified by |
|---|---|---|
| SRC-01 | Each synthesizable design must pass GHDL `--synth` and Yosys `check` with no latch and no multiple driver. | `tools/*_rtl.sh` |
| SRC-02 | A synthesizable design must have no tri-state buffer, except a pin wrapper. | `tools/*_rtl.sh` |
| SRC-03 | A chip must exist once in each kind (`rtl`, `sim`). A device must use it and must not copy it. | manual |
| SRC-04 | Each source file must have an SPDX line. [NOTICE.md](../../NOTICE.md) must give the origin of each third-party file. | manual |

## Chips

| ID | Requirement | Verified by |
|---|---|---|
| CHP-01 | `LH5810` must meet the LH5810 requirements. | `tools/run_tests.sh` |
| CHP-02 | `LH5801` must execute the instructions as the Sail model does, through its pins. | `tools/lh5801_lht.sh`, except the cases in `chip-xfail.txt` |
| CHP-03 | A synthesizable chip must give the logic function of its simulation model. | part: `tb_rtl`, `tb_upd4990ac` (in `tools/pc1500_rtl.sh`) |
| CHP-04 | The simulation models of the glue logic and of the RAM chips must follow their datasheets. | part: `tb_chips`, `tb_hm6116`, run by hand |

## Board and modules

| ID | Requirement | Verified by |
|---|---|---|
| BRD-01 | The PC-1500 board must run the system ROM from reset to the message `NEW0?:CHECK`. | manual: `nano1500/tools/test.sh 1500` |
| BRD-02 | The bus accesses of the simulation board must agree with the Sail model. | manual: `tools/coherence/run.sh`, with fixes that are not all in the repository |
| XRM-01 | `pc1500_xram` must answer in 0000H-3FFFH, 4800H-6FFFH and 8000H-BFFFH of ME0, and nowhere else. | `tools/xram_rtl.sh` |
| E155-01 | The CE-155 RTL must give the same bus values as its model, for banks 0 to 3. | `tools/ce155_rtl.sh` |
| E158-01 | The CE-158 model must do the UART, baud rate, port and ROM functions of its netlist. | `tools/ce158_sim.sh` |
| E158-02 | The CE-158 RTL must give the same results as the model. | `tools/ce158_rtl.sh` |
| E158-03 | The CE-158 RTL with `RS232_STREAM` must carry bytes in both directions in the formats and rates of the test. | `tools/ce158_stream.sh` |
| E150-01 | The CE-150 RTL must answer at its ROM and port addresses, move the plotter model, send its packets and record and play cassette bytes. | `tools/ce150_rtl.sh` |
| SD-01 | The microSD RTL must decode its ROM, port and RAM addresses. | `tools/microsd1500_rtl.sh` |
| SD-02 | The microSD RTL with its ROM must read and write FAT32 volumes. | `microsd1500/tools/test_fat32.py` |
| SIM-01 | `tools/pc1500_sdl.sh` must show the LCD and take the keys of the host. | manual |
