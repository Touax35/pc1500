# Components: the chips of the PC-1500 and of its modules

Each chip has the same places for its files:

| Folder | Contents | Name |
|---|---|---|
| `rtl/` | The version for synthesis. See [rtl/README.md](rtl/README.md) | `CHIP.vhd` |
| `sim/` | The simulation model, not for synthesis | `CHIP.vhd` |
| `tb/` | The testbenches | `tb_*.vhd`, and a folder for a larger suite |
| `doc/` | The note on the model, and the data sheet | `CHIP.md` and `CHIP.pdf` |

A machine or a module made of these chips is in `../devices/`. A dash in the tables means that the file does not exist.

## Chips of the PC-1500

| Chip | Function | `rtl/` | `sim/` | Testbench | Note in `doc/` | Data sheet in `doc/` |
|---|---|---|---|---|---|---|
| LH5801 | CPU | `LH5801.vhd`, `LH5801_core.vhd` | `LH5801.vhd` | `tb_lh5801.vhd`, `tb_lh5801_lht.vhd` with `lht/` | `LH5801_bus_timing.md` | `LH5801_Chapter_2.md`, `LH5801_Technical_Reference.md` |
| LH5810 | I/O port. The LH5811 of the CE-150 and of the CE-158 uses it too | `LH5810.vhd`, `LH5810_pkg.vhd` | - | `LH5810/`, `TestCtrl/`, `VC/` | `LH5810_*.md` | `lh5810.pdf` |
| uPD4990AC | Calendar clock | `uPD4990AC.vhd`, `uPD4990AC_core.vhd` | `uPD4990AC.vhd` | `tb_upd4990ac.vhd` | `uPD4990AC.md` | `uPD4990AC.pdf` |
| SC613128F | System ROM, 16 KB | `SC613128F.vhd`, `SC613128F_pkg.vhd` | `SC613128F.vhd` | `tb_rtl.vhd` | - | - |
| HM6116 | RAM, 2 KB | `HM6116.vhd` | `HM6116.vhd` | `tb_hm6116.vhd`, `tb_rtl.vhd` | `HM6116.md` | `HM6116.pdf`, `HM6116_TC5517.pdf` |
| TC5514 | RAM, 1024 x 4 bits | `TC5514.vhd` | `TC5514.vhd` | `tb_chips.vhd`, `tb_rtl.vhd` | `TC5514.md` | `TC5514.pdf` |
| SC882G | LCD driver | `SC882G.vhd` | `SC882G.vhd` | `tb_rtl.vhd` | `LCD.md` | - |
| LF8082GE | LCD glass | `LF8082GE.vhd` (no logic) | `LF8082GE.vhd` | - | `LCD.md` | - |
| TC40H000F | Four NAND gates | `TC40H000F.vhd` | `TC40H000F.vhd` | `tb_chips.vhd`, `tb_rtl.vhd` | `TC40H000F.md` | `TC40H000F.pdf` |
| TC40H138 | 3-to-8 decoder | `TC40H138.vhd` | `TC40H138.vhd` | `tb_chips.vhd`, `tb_rtl.vhd` | `TC40H138.md` | `TC40H138.pdf`, `TC40H138_scan2.pdf` |
| TC40H139 | Two 2-to-4 decoders | `TC40H139.vhd` | `TC40H139.vhd` | `tb_chips.vhd`, `tb_rtl.vhd` | `TC40H139.md` | `TC40H139.pdf` |
| TC50H001F | Six buffers | `TC50H001F.vhd` | `TC50H001F.vhd` | `tb_chips.vhd`, `tb_rtl.vhd` | `TC50H001F.md` | `TC50H001F.pdf` |

The CE-155 uses the HM6116 and the TC40H138.

## Chips of the CE-158

The testbenches of the CE-158 in `../devices/ce158/tb/` test these chips on the board. `tools/ce158_sim.sh` and `tools/ce158_rtl.sh` run them. There is no testbench for one chip alone, and no note. The connections are in `../devices/ce158/doc/CE158_connections.md`.

| Chip | Function | `rtl/` | `sim/` | Data sheet in `doc/` |
|---|---|---|---|---|
| CDP1854A | UART | `CDP1854A.vhd` | `CDP1854A.vhd` | `CDP1854A.pdf` |
| HD14569B | Divider for the baud rate | `HD14569B.vhd` | `HD14569B.vhd` | `HD14569B.pdf` |
| SC613128A07 | ROM, 16 KB | `SC613128A07.vhd` | `SC613128A07.vhd`, `SC613128A07_pkg.vhd` (also for `rtl/`) | - |
| SN75188 | RS-232 driver | - (analog) | `SN75188.vhd` | - |
| SN75189A | RS-232 receiver | - (analog) | `SN75189A.vhd` | - |
| SN74LS04, TC40H010, TC40H027, TC40H074, TC40H368 | Logic | One file for each chip | - (the files of `rtl/`) | - |

## Chip of the IWS Video Interface

| Chip | Function | `rtl/` | `sim/` | Testbench | Data sheet in `doc/` |
|---|---|---|---|---|---|
| MC6845 | CRT controller, with HDMI timing | `MC6845.vhd` | - | `tb_mc6845.vhd` (`tools/iws_rtl.sh`) | `6845.pdf` |

## Chip of the TRAMsoft floppy interface

| Chip | Function | `rtl/` | `sim/` | Testbench | Note in `doc/` | Data sheet in `doc/` |
|---|---|---|---|---|---|---|
| R65C21 | I/O port with handshake lines (PIA), also for an R6520 or an MC6821 | `R65C21.vhd` | - | `tb_r65c21.vhd` (`tools/r65c21_rtl.sh`) | `R65C21.md` | `R65C21.pdf` |

The TRAMsoft manuals, which describe the use of this chip, are in `../devices/microsd1500/doc/manual/`. The microSD interface does not use the chip.

## Copies

These files of `doc/` are copies with the name of the chip. The contents are the same, byte for byte. Change the original first, then copy it again. `tools/check_copies.py` compares them.

| File in `doc/` | Original |
|---|---|
| `CDP1854A.pdf` | `datasheets/CDP1854A.PDF` |
| `HD14569B.pdf` | `datasheets/MC14569B-D.pdf` (onsemi MC14569B, the same type) |
| `HM6116.pdf` | `datasheets/HM6116.PDF` |
| `HM6116_TC5517.pdf` | `datasheets/TC5517CP-15.PDF` (Toshiba TC5517. The service manual names a TC5517AF for RAM3 in one place) |
| `LH5801_Chapter_2.md` | `datasheets/Chapter_2_LH5801_Complete.md` |
| `LH5801_Technical_Reference.md` | `datasheets/LH5801_Technical_Reference.md` |
| `LH5801_bus_timing.md` | `devices/pc1500/doc/LH5801_bus_timing.md` |
| `LCD.md` | `devices/pc1500/doc/LCD.md` |
| `R65C21.pdf` | `datasheets/R65C21.pdf` |
| `TC40H000F.pdf` | `datasheets/TC40H000P.PDF` |
| `TC40H138.pdf` | `datasheets/TC40H138P.pdf` |
| `TC40H138_scan2.pdf` | `datasheets/DSAP002952.pdf` (also the Toshiba TC40H138, another scan) |
| `TC40H139.pdf` | `datasheets/TC40H139.PDF` |
| `TC50H001F.pdf` | `datasheets/TC50H001F.pdf` |
| `TC5514.pdf` | `datasheets/TC5514P.pdf` |
| `uPD4990AC.pdf` | `datasheets/upd4990ac.pdf` |

`lh5810.pdf` is also in `datasheets/`.

## Files that stay elsewhere

- The logic of the CPU, which `LH5801_core.vhd` uses, is the repository `cpu5801`. Every script takes it from there (`CPU5801_DIR`).
- `LF8082GE_sdl.vhd` and `KEYBOARD_sdl.vhd` are in `../devices/pc1500/sdl/`, because they need the C code of the window.
