#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds and runs the PC-1500 simulation board (devices/pc1500/sim/PC1500.vhd) in an SDL3
# window: the LCD (LF8082GE architecture sdl) above the keyboard
# (KEYBOARD_sdl.vhd), drawn and read by devices/pc1500/sdl/lcd_view.c with the view
# and key code of the Sail emulator. Close the window to stop.
#   tools/pc1500_sdl.sh [GHDL run options, e.g. --stop-time=200ms]
#   CE158=1 tools/pc1500_sdl.sh   the same with a CE-158 (devices/ce158/rtl) on the
#       connector; its RS-232 port is a pseudo-terminal of the host. The run
#       prints its name and links it to $BUILD/ce158.tty (CE158_PTY_LINK).
#       Open it with screen, or lhconf/tools/ce158link.py --port.
# Needs: GHDL with the LLVM or GCC backend (VHPIDIRECT), SDL3 (pkg-config
# sdl3), a C compiler, and the cpu5801 sources in $CPU5801_DIR/src.
# Environment: GHDL, CPU5801_DIR (default ../cpu5801), BUILD (default
# build/pc1500_sdl), CC; the LCD_VIEW_* and PC1500_TYPE* variables of
# lcd_view.c; CE158, and the CE158_PTY_* variables of ce158_pty.c.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
P=$ROOT/devices/pc1500
CS=$ROOT/components/sim
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/pc1500_sdl}
CPU5801_DIR=${CPU5801_DIR:-$ROOT/../cpu5801}
CC=${CC:-cc}
T=$CPU5801_DIR/src
for f in lh5801_Pack lh5801_ISA_pkg lh5801_Reg lh5801_ALU lh5801_MCode lh5801; do
  [ -f "$T/$f.vhd" ] || { echo "cpu5801 source $T/$f.vhd not found (set CPU5801_DIR)"; exit 2; }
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
  $CC -O2 $w -c $SDL_CFLAGS -I"$ROOT/devices/pc1500/sdl" "$ROOT/devices/pc1500/sdl/$c.c" -o $c.o
  C_OBJS+=("-Wl,$c.o")
done

# The cpu5801 core in library cpu5801, in its own folder: its entity lh5801 has the
# same name as the chip entity LH5801 (VHDL names ignore the case), and GHDL names
# the object files by unit.
mkdir -p cpu5801
for f in $T/lh5801_Pack.vhd $T/lh5801_ISA_pkg.vhd $T/lh5801_Reg.vhd $T/lh5801_ALU.vhd $T/lh5801_MCode.vhd $T/lh5801.vhd; do
  $GHDL -a --std=08 -frelaxed --work=cpu5801 --workdir=cpu5801 "$f"
done

# The board. LF8082GE_sdl.vhd after LF8082GE.vhd: sdl is then the default architecture.
for f in $ROOT/components/rtl/SC613128F_pkg.vhd $ROOT/components/rtl/LH5810_pkg.vhd $ROOT/components/rtl/LH5810.vhd \
         $CS/TC40H000F.vhd $CS/TC50H001F.vhd $CS/TC40H138.vhd $CS/TC40H139.vhd $CS/HM6116.vhd $CS/TC5514.vhd \
         $CS/SC882G.vhd $CS/sc613128f.vhd $CS/LF8082GE.vhd $ROOT/devices/pc1500/sdl/LF8082GE_sdl.vhd $ROOT/devices/pc1500/sdl/KEYBOARD_sdl.vhd $CS/uPD4990AC.vhd \
         $ROOT/components/rtl/LH5801_core.vhd $CS/LH5801.vhd $P/sim/PC1500.vhd $ROOT/devices/pc1500/sdl/tb_pc1500_sdl.vhd; do
  $GHDL -a --std=08 -frelaxed --workdir=. -Pcpu5801 "$f"
done
TOP=tb_pc1500_sdl
LIBS=(-Pcpu5801)
if [ -n "${CE158:-}" ]; then
  # The CE-158 RTL in library ce158, in its own folder: it has its own TC40H138
  # and LH5810, and GHDL names the object files by unit.
  C=$ROOT/devices/ce158
  mkdir -p ce158
  (cd ce158 && for f in $ROOT/components/rtl/LH5810_pkg.vhd $ROOT/components/rtl/LH5810.vhd $ROOT/components/rtl/TC40H138.vhd \
         $CS/SC613128A07_pkg.vhd $ROOT/components/rtl/SC613128A07.vhd $ROOT/components/rtl/HD14569B.vhd $C/rtl/CE158_clk.vhd \
         $ROOT/components/rtl/CDP1854A.vhd $C/rtl/CE158.vhd; do
    $GHDL -a --std=08 -frelaxed --work=ce158 --workdir=. "$f"
  done)
  LIBS+=(-Pce158)
  for f in $C/host/RS232_PTY.vhd $ROOT/devices/pc1500/sdl/tb_pc1500_ce158_sdl.vhd; do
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
