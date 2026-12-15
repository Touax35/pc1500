#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds and runs the PC-1500 simulation board (pc1500/PC1500.vhd) in an SDL3
# window: the LCD (LF8082GE architecture sdl) above the keyboard
# (KEYBOARD_sdl.vhd), drawn and read by pc1500/sdl/lcd_view.c with the view
# and key code of the Sail emulator. Close the window to stop.
#   tools/pc1500_sdl.sh [GHDL run options, e.g. --stop-time=200ms]
#   CE158=1 tools/pc1500_sdl.sh   the same with a CE-158 (CE158/rtl) on the
#       connector; its RS-232 port is a pseudo-terminal of the host. The run
#       prints its name and links it to $BUILD/ce158.tty (CE158_PTY_LINK).
#       Open it with screen, or lhconf/tools/ce158link.py --port.
# Needs: GHDL with the LLVM or GCC backend (VHPIDIRECT), SDL3 (pkg-config
# sdl3), a C compiler, and the T5801 sources in $T5801_DIR/src.
# Environment: GHDL, T5801_DIR (default ../T5801), BUILD (default
# build/pc1500_sdl), CC; the LCD_VIEW_* and PC1500_TYPE* variables of
# lcd_view.c; CE158, and the CE158_PTY_* variables of ce158_pty.c.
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
C_SRC=(lcd_view pc1500_view pc1500_keys pc1500_font)
[ -n "${CE158:-}" ] && C_SRC+=(ce158_pty)
for c in "${C_SRC[@]}"; do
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
TOP=tb_pc1500_sdl
LIBS=()
if [ -n "${CE158:-}" ]; then
  # The CE-158 RTL in library ce158, in its own folder: it has its own TC40H138
  # and LH5810, and GHDL names the object files by unit.
  C=$ROOT/CE158
  mkdir -p ce158
  (cd ce158 && for f in $ROOT/src/LH5810_pkg.vhd $ROOT/src/LH5810.vhd $P/rtl/TC40H138.vhd \
         $C/src/SC613128A07_pkg.vhd $C/rtl/SC613128A07.vhd $C/rtl/HD14569B.vhd $C/rtl/CE158_clk.vhd \
         $C/rtl/CDP1854A.vhd $C/rtl/CE158.vhd; do
    $GHDL -a --std=08 -frelaxed --work=ce158 --workdir=. "$f"
  done)
  LIBS=(-Pce158)
  for f in $C/host/RS232_PTY.vhd $P/tb/tb_pc1500_ce158_sdl.vhd; do
    $GHDL -a --std=08 -frelaxed --workdir=. "${LIBS[@]}" "$f"
  done
  TOP=tb_pc1500_ce158_sdl
  export CE158_PTY_LINK=${CE158_PTY_LINK-$B/ce158.tty}
fi
LDFLAGS=("${C_OBJS[@]}")
for l in $SDL_LIBS; do LDFLAGS+=("-Wl,$l"); done
rm -f ./$TOP
$GHDL -e --std=08 -frelaxed --workdir=. ${LIBS[@]+"${LIBS[@]}"} "${LDFLAGS[@]}" $TOP 2>&1 | grep -v 'ld: warning' || true
[ -x ./$TOP ] || { echo "elaboration failed"; exit 2; }
exec ./$TOP --ieee-asserts=disable "$@"
