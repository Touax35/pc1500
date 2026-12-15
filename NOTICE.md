# Licences and origins

T5810 is licensed under the **GNU General Public License, version 3 or later** ([LICENSE](LICENSE)), the same licence as the sibling projects T5801 and sail-lh5801. Each source file carries an `SPDX-License-Identifier` line.

| Part | Origin | Licence |
|---|---|---|
| `src/`, `tb/`, `tools/`, `pc1500/*.vhd`, `pc1500/sdl/lcd_view.c` | New for this project. The host key map in `lcd_view.c` is taken from sail-lh5801 `src/c/cpu_main.c` | GPL-3.0-or-later (SPDX line at the top of each file) |
| `pc1500/sdl/pc1500_font.c`, `pc1500/sdl/pc1500_font.h`, `pc1500/sdl/pc1500_view.h` | Copied unchanged from the sibling project sail-lh5801 (`src/c/`) | GPL-3.0-or-later |
| `pc1500/sdl/pc1500_view.c` | Copied from sail-lh5801 (`src/c/`). Changed: it includes `pc1500_keycodes.h` in place of `cpu_main.h` and `cJSON.h` | GPL-3.0-or-later |
| `pc1500/sdl/pc1500_keys.c`, `pc1500/sdl/pc1500_keys.h` | Copied from sail-lh5801 (`src/c/`). Added at the end: `keys_peek` and `keys_tapping`, marked "T5810" | GPL-3.0-or-later |
| `pc1500/sdl/pc1500_keycodes.h` | The `PC1500_*` key codes of sail-lh5801 `src/c/cpu_main.h` | GPL-3.0-or-later |
| `pc1500/sdl/stb_truetype.h` | stb_truetype v1.26 by Sean Barrett, copied unchanged from sail-lh5801 | Public domain or MIT, at your choice (notice at the end of the file) |
| `pc1500/upd1990.sv` | uPD1990AC model by Brent Rector (2026) | MIT. The notice in the file header must stay |
| `*.md`, `doc/*.md`, `doc/others/`, `doc/audio_cassette_transfer.*` | New for this project | GPL-3.0-or-later |
| `doc/lh5810.pdf` | Sharp documentation, reference only | Not covered by the GPL; the rights stay with their owners |
| `vendor/OsvvmLibraries` | OSVVM, a git submodule, not part of this repository | Apache-2.0, as set by the OSVVM project |

