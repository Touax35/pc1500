# Changelog

SPDX-License-Identifier: GPL-3.0-or-later

No version was released yet. Dates are the dates of the commits.

## Not released

### 2027-01-02

- The ROM of the microSD interface has the data files (`OPEN`, `CLOSE`, `PRINT #-15`, `INPUT #-15`, `DRECPOS`, `DSHOW$`) and the `P` and `V` forms of `DSAVE`, `DLOAD` and `DVERIFY`, in its second bank.
- Added the R65C21 (PIA): RTL, testbench, note and data sheet in `components/`.

### 2026-12-24

- Added the microSD interface (specification, RTL, testbenches).
- Added the project documents in `doc/project/` and `tools/pc1500_rom2vhdl.py`.
- Removed the TRAMsoft module and the VC 1541 drives.

### 2026-12-21 to 2026-12-23

- Added the CE-150 printer and cassette interface (RTL).
- Added `pc1500_xram`, `RS232_STREAM`, registered reads and the display read port of the board.
- Changed: the system ROM model is now `SC613128F`. The CE-155 answers at 3800H.

### 2026-12-15 and 2026-12-16

- Reorganized into `components/` and `devices/`.
- Added the CE-158 on the simulated board, and the Sail instruction cases on the LH5801 chip.

### Before

- The LH5810 and its OSVVM suite, the chip models and the PC-1500 board.
