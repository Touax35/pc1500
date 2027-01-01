# Licences and origins

PC1500 is licensed under the **GNU General Public License, version 3 or later** ([LICENSE](LICENSE)), the same licence as the sibling projects cpu5801 and sail5801. Each source file carries an `SPDX-License-Identifier` line.

| Part | Origin | Licence |
|---|---|---|
| `components/tb/`, `devices/*/tb/`, `tools/`, `components/sim/*.vhd`, `components/rtl/*.vhd`, `devices/*/rtl/`, `devices/*/sim/`, `devices/ce158/host/`, `devices/pc1500/sdl/*.vhd`, `devices/pc1500/sdl/lcd_view.c` | New for this project. The host key map in `lcd_view.c` is taken from sail5801 `src/c/cpu_main.c` | GPL-3.0-or-later (SPDX line at the top of each file) |
| `devices/pc1500/sdl/pc1500_font.c`, `devices/pc1500/sdl/pc1500_font.h`, `devices/pc1500/sdl/pc1500_view.h` | Copied unchanged from the sibling project sail5801 (`src/c/`) | GPL-3.0-or-later |
| `devices/pc1500/sdl/pc1500_view.c` | Copied from sail5801 (`src/c/`). Changed: it includes `pc1500_keycodes.h` in place of `cpu_main.h` and `cJSON.h` | GPL-3.0-or-later |
| `devices/pc1500/sdl/pc1500_keys.c`, `devices/pc1500/sdl/pc1500_keys.h` | Copied from sail5801 (`src/c/`). Added at the end: `keys_peek` and `keys_tapping`, marked "PC1500" | GPL-3.0-or-later |
| `devices/pc1500/sdl/pc1500_keycodes.h` | The `PC1500_*` key codes of sail5801 `src/c/cpu_main.h` | GPL-3.0-or-later |
| `devices/pc1500/sdl/stb_truetype.h` | stb_truetype v1.26 by Sean Barrett, copied unchanged from sail5801 | Public domain or MIT, at your choice (notice at the end of the file) |
| `*.md` (except the files of the rows below), `components/doc/others/`, `components/doc/audio_cassette_transfer.*` | New for this project | GPL-3.0-or-later |
| `components/doc/lh5810.pdf` | Sharp documentation, reference only | Not covered by the GPL; the rights stay with their owners |
| `components/doc/6845.pdf` | Motorola MC6845 data sheet, reference only | Not covered by the GPL; the rights stay with their owners |
| The other `components/doc/*.pdf`, `components/doc/LH5801_Chapter_2.md` and `components/doc/LH5801_Technical_Reference.md` | Copies of files in `datasheets/`, under the name of the chip (see `components/README.md`), reference only | Not covered by the GPL; the rights stay with their owners |
| `datasheets/` | Data sheets of the chip makers, and transcriptions of Sharp manuals (`*.md`) | Not covered by the GPL; the rights stay with their owners |
| `manuals/` | Sharp and Tandy (TRS-80) manuals, schematics and photographs | Not covered by the GPL; the rights stay with their owners |
| `devices/iws/doc/manual/` | Manual of the IWS Video Interface (1985, W. Speidel), its correction sheet, an English translation and notes on it | Not covered by the GPL; the rights stay with their owners |
| `devices/pc1500/doc/manual/`, `devices/ce150/doc/manual/` and `devices/ce158/doc/manual/` | Sharp and Tandy (TRS-80) manuals and schematics, and a transcription (`*.md`). Most are copies of files in `manuals/` (see `devices/README.md`) | Not covered by the GPL; the rights stay with their owners |
| `devices/microsd1500/doc/manual/` | TRAMsoft manuals, and their English translations (`*.en.md`) | Not covered by the GPL; the rights stay with their owners |
| ROM contents in `components/rtl/SC613128F_pkg.vhd` (PC-1500), `components/sim/SC613128A07_pkg.vhd` (CE-158) and `devices/ce150/rtl/CE150_rom_pkg.vhd` (CE-150) | ROMs of Sharp, converted to VHDL by the scripts in `tools/`. The CE-150 image has two delay loops shortened | The GPL covers the VHDL text around the bytes, not the ROM contents. The rights stay with their owner |
| ROM contents in `devices/iws/rtl/iws_rom_pkg.vhd` (IWS Video Interface) | The two EPROMs of the card (1985, W. Speidel), converted to VHDL by `tools/iws_rom2vhdl.py` | The GPL covers the VHDL text around the bytes, not the ROM contents. The rights stay with their owner |
| `vendor/OsvvmLibraries` | OSVVM, a git submodule, not part of this repository | Apache-2.0, as set by the OSVVM project |

