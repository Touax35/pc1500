#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds and runs the PC-1500 simulation board (pc1500/PC1500.vhd) in an SDL3
# window: the LCD (LF8082GE architecture sdl) above the keyboard
# (KEYBOARD_sdl.vhd), drawn and read by pc1500/sdl/lcd_view.c with the view
# and key code of the Sail emulator. Close the window to stop.
#   tools/pc1500_sdl.sh [GHDL run options, e.g. --stop-time=200ms]
# Needs: GHDL with the LLVM or GCC backend (VHPIDIRECT), SDL3 (pkg-config
# sdl3), a C compiler, and the T5801 sources in $T5801_DIR/src.
# Environment: GHDL, T5801_DIR (default ../T5801), BUILD (default
# build/pc1500_sdl), CC; and the LCD_VIEW_* and PC1500_TYPE* variables of
# lcd_view.c.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
P=$ROOT/pc1500
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/pc1500_sdl}
T5801_DIR=${T5801_DIR:-$ROOT/../T5801}
CC=${CC:-cc}
T=$T5801_DIR/src
for f in T5801_Pack T5801_ISA_pkg T5801_Reg T5801_ALU T5801_MCode T5801; do
  [ -f "$T/$f.vhd" ] || { echo "T5801 source $T/$f.vhd not found (set T5801_DIR)"; exit 2; }
done
SDL_CFLAGS=$(pkg-config --cflags sdl3) || { echo "SDL3 not found (pkg-config sdl3)"; exit 2; }
SDL_LIBS=$(pkg-config --libs sdl3)

mkdir -p "$B"; cd "$B"   # GHDL writes e~*.o and the executable to the current directory

# The C side: the window and host keys, and Sail's view, keys and TrueType text
C_OBJS=()
for c in lcd_view pc1500_view pc1500_keys pc1500_font; do
  w=; [ $c = pc1500_font ] && w=-w
  $CC -O2 $w -c $SDL_CFLAGS -I"$P/sdl" "$P/sdl/$c.c" -o $c.o
  C_OBJS+=("-Wl,$c.o")
done

# The board. LF8082GE_sdl.vhd after LF8082GE.vhd: sdl is then the default architecture.
for f in $T/T5801_Pack.vhd $T/T5801_ISA_pkg.vhd $T/T5801_Reg.vhd $T/T5801_ALU.vhd $T/T5801_MCode.vhd $T/T5801.vhd \
         $P/SC618128F_pkg.vhd $ROOT/src/LH5810_pkg.vhd $ROOT/src/LH5810.vhd \
         $P/TC40H000F.vhd $P/TC50H001F.vhd $P/TC40H138.vhd $P/TC40H139.vhd $P/HM6116.vhd $P/TC5514.vhd \
         $P/SC882G.vhd $P/sc618128f.vhd $P/LF8082GE.vhd $P/LF8082GE_sdl.vhd $P/KEYBOARD_sdl.vhd $P/uPD4990AC.vhd \
         $P/rtl/LH5801_core.vhd $P/LH5801.vhd $P/PC1500.vhd $P/tb/tb_pc1500_sdl.vhd; do
  $GHDL -a --std=08 -frelaxed --workdir=. "$f"
done
LDFLAGS=("${C_OBJS[@]}")
for l in $SDL_LIBS; do LDFLAGS+=("-Wl,$l"); done
$GHDL -e --std=08 -frelaxed --workdir=. "${LDFLAGS[@]}" tb_pc1500_sdl 2>&1 | grep -v 'ld: warning' || true
[ -x ./tb_pc1500_sdl ] || { echo "elaboration failed"; exit 2; }
exec ./tb_pc1500_sdl --ieee-asserts=disable "$@"
