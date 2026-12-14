#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Coherence check of the PC-1500 simulation board against the Sail LH5801 model.
#   tools/coherence/run.sh [MAXACC] [--fix NAME ...]
# Needs: GHDL, the Sail strict model built in $SAIL_LH5801 (make test there),
# the T5801 sources in $T5801_DIR/src, and the PC-1500 ROM in $SAIL_LH5801/etc.
set -e
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
MAXACC=${1:-800000}; shift || true
SAIL_LH5801=${SAIL_LH5801:-$REPO/../sail-lh5801}
T5801_DIR=${T5801_DIR:-$REPO/../T5801}
SAIL_DIR=${SAIL_DIR:-$(opam var sail:share 2>/dev/null)}
ROM=$SAIL_LH5801/etc/PC-1500.ROM
B=${B:-$REPO/build/coherence}; rm -rf "$B"; mkdir -p "$B/work" "$B/inst"
BREW=$(brew --prefix 2>/dev/null || echo /usr/local)
cc -O1 -w -I$BREW/include -I$SAIL_DIR/lib -I$SAIL_LH5801/src/c -I$SAIL_LH5801/src/ucsim -I$SAIL_LH5801/build/strict/model \
   $SAIL_LH5801/build/strict/model/cpu_sail.c "$HERE/pc1500_ref.c" $SAIL_LH5801/src/ucsim/lh5801_model.c \
   $SAIL_LH5801/src/ucsim/rts_stub.c $SAIL_LH5801/src/c/cpu_mem.c $SAIL_DIR/lib/*.c -lz -L$BREW/lib -lgmp -o "$B/pc1500_ref"
"$B/pc1500_ref" "$ROM" "$B/sail.log" 5000000
python3 -I "$HERE/make_inst.py" "$REPO" "$B/inst" "$@"
T=$T5801_DIR/src; P=$REPO/pc1500; cd "$B/work"
for f in $T/T5801_Pack.vhd $T/T5801_ISA_pkg.vhd $T/T5801_Reg.vhd $T/T5801_ALU.vhd $T/T5801_MCode.vhd $T/T5801.vhd \
         $P/SC618128F_pkg.vhd $REPO/src/LH5810_pkg.vhd $REPO/src/LH5810.vhd \
         $P/TC40H000F.vhd $P/TC50H001F.vhd $P/TC40H138.vhd $P/TC40H139.vhd $P/HM6116.vhd $P/TC5514.vhd \
         $B/inst/SC882G.vhd $P/sc618128f.vhd $P/LF8082GE.vhd $P/uPD4990AC.vhd \
         $B/inst/LH5801_core.vhd $B/inst/LH5801.vhd $B/inst/PC1500.vhd "$HERE/tb_coh.vhd"; do
  ghdl -a --std=08 -frelaxed --workdir=. "$f"
done
ghdl -e --std=08 -frelaxed --workdir=. tb_coh 2>&1 | grep -v 'ld: warning' || true
ghdl -r --std=08 -frelaxed --workdir=. tb_coh -gMAXACC=$MAXACC --ieee-asserts=disable 2>&1 | grep -v 'ld: warning' | tail -5 || true
python3 -I "$HERE/compare.py" "$B/sail.log" "$B/work/vhdl.log"
