#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Coherence check of the PC-1500 simulation board against the Sail LH5801 model.
#   tools/coherence/run.sh [MAXACC] [--fix NAME ...]
# Needs: GHDL, the Sail strict model built in $SAIL_LH5801 (make test there),
# the cpu5801 sources in $CPU5801_DIR/src, and the PC-1500 ROM in ../lhconf/rom/pc1500 (or ROM_FILE).
set -e
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
MAXACC=${1:-800000}; shift || true
SAIL_LH5801=${SAIL_LH5801:-$REPO/../sail5801}
CPU5801_DIR=${CPU5801_DIR:-$REPO/../cpu5801}
SAIL_DIR=${SAIL_DIR:-$(opam var sail:share 2>/dev/null)}
ROM=${ROM_FILE:-$REPO/../lhconf/rom/pc1500/PC-1500.ROM}
B=${B:-$REPO/build/coherence}; rm -rf "$B"; mkdir -p "$B/work" "$B/inst"
BREW=$(brew --prefix 2>/dev/null || echo /usr/local)
cc -O1 -w -I$BREW/include -I$SAIL_DIR/lib -I$SAIL_LH5801/src/c -I$SAIL_LH5801/src/ucsim -I$SAIL_LH5801/build/strict/model \
   $SAIL_LH5801/build/strict/model/cpu_sail.c "$HERE/pc1500_ref.c" $SAIL_LH5801/src/ucsim/lh5801_model.c \
   $SAIL_LH5801/src/ucsim/rts_stub.c $SAIL_LH5801/src/c/cpu_mem.c $SAIL_DIR/lib/*.c -lz -L$BREW/lib -lgmp -o "$B/pc1500_ref"
"$B/pc1500_ref" "$ROM" "$B/sail.log" 5000000
python3 -I "$HERE/make_inst.py" "$REPO" "$B/inst" "$@"
T=$CPU5801_DIR/src; CS=$REPO/components/sim; cd "$B/work"
# The cpu5801 core in library cpu5801, in its own folder (its entity lh5801 has the
# name of the chip entity LH5801, see tools/pc1500_sdl.sh)
mkdir -p cpu5801
for f in $T/lh5801_Pack.vhd $T/lh5801_ISA_pkg.vhd $T/lh5801_Reg.vhd $T/lh5801_ALU.vhd $T/lh5801_MCode.vhd $T/lh5801.vhd; do
  ghdl -a --std=08 -frelaxed --work=cpu5801 --workdir=cpu5801 "$f"
done
for f in $REPO/components/rtl/SC613128F_pkg.vhd $REPO/components/rtl/LH5810_pkg.vhd $REPO/components/rtl/LH5810.vhd \
         $CS/TC40H000F.vhd $CS/TC50H001F.vhd $CS/TC40H138.vhd $CS/TC40H139.vhd $CS/HM6116.vhd $CS/TC5514.vhd \
         $B/inst/SC882G.vhd $CS/sc613128f.vhd $CS/LF8082GE.vhd $CS/uPD4990AC.vhd \
         $B/inst/LH5801_core.vhd $B/inst/LH5801.vhd $B/inst/PC1500.vhd "$HERE/tb_coh.vhd"; do
  ghdl -a --std=08 -frelaxed --workdir=. -Pcpu5801 "$f"
done
ghdl -e --std=08 -frelaxed --workdir=. -Pcpu5801 tb_coh 2>&1 | grep -v 'ld: warning' || true
ghdl -r --std=08 -frelaxed --workdir=. -Pcpu5801 tb_coh -gMAXACC=$MAXACC --ieee-asserts=disable 2>&1 | grep -v 'ld: warning' | tail -5 || true
python3 -I "$HERE/compare.py" "$B/sail.log" "$B/work/vhdl.log"
