# sdl: the SDL3 window for the simulated PC-1500

This folder has the code that shows the simulated PC-1500 in a window: the case, the LCD and the keyboard. GHDL calls the C functions with VHPIDIRECT.

## Files

| File | Contents |
|---|---|
| `lcd_view.c` | Opens the window, takes the host events and calls the drawing code. |
| `pc1500_view.c`, `pc1500_view.h`, `pc1500_font.c`, `pc1500_font.h`, `stb_truetype.h` | The drawing code. Copied from the Sail emulator. |
| `pc1500_keys.c`, `pc1500_keys.h`, `pc1500_keycodes.h` | The key matrix and the key codes. Copied from the Sail emulator. |
| `ce158_pty.c` | The pseudo-terminal of the CE-158 RS-232 port. Used only with `CE158=1`. |
| `LF8082GE_sdl.vhd` | A second architecture of the LCD glass, `sdl`, that draws the picture. |
| `KEYBOARD_sdl.vhd` | The keyboard of the board. It reads the key matrix from the window. |
| `tb_pc1500_sdl.vhd` | The top level: the board with its LCD and keyboard. |
| `tb_pc1500_ce158_sdl.vhd` | The same, with a CE-158 on the connector. |

The origin and the licence of each file are in `../../../NOTICE.md`.

## Run

Run this command from the repository folder:

```sh
tools/pc1500_sdl.sh                # the board; close the window to stop
CE158=1 tools/pc1500_sdl.sh        # with a CE-158; its RS-232 port is a pseudo-terminal
```

You need GHDL with the LLVM or GCC back end, SDL3 (`pkg-config sdl3`), a C compiler and the cpu5801 sources (`CPU5801_DIR`). The chips and the board come from `../../../components/sim/`, `../sim/PC1500.vhd` and `../../../components/rtl/`. The window is described in `../doc/LCD.md`.
