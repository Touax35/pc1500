#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the synthesisable PC-1500 chip versions in pc1500/rtl/.
#   1. simulates tb_rtl and tb_upd4990ac against them (GHDL, VHDL-2008)
#   2. synthesises every entity: GHDL --synth to Verilog, then Yosys with
#      "check -assert" (fails on a multiple driver, a loop or an undriven wire)
#      and a grep for latches
#   The LH5801 chip and the board (rtl/LH5801*.vhd, rtl/PC1500.vhd) need the
#   T5801 core. They are checked only when T5801_DIR/src has T5801_Pack.vhd,
#   T5801_ISA_pkg.vhd, T5801_Reg.vhd, T5801_ALU.vhd, T5801_MCode.vhd and T5801.vhd.
# usage: tools/pc1500_rtl.sh        environment: GHDL (default: ghdl on PATH,
#        else /Users/lionel/ghdl/bin/ghdl), BUILD (default: build/pc1500_rtl),
#        T5801_DIR (default: ../T5801, the sibling project)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
P=$ROOT/pc1500
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/pc1500_rtl}
rm -rf "$B"; mkdir -p "$B/sim" "$B/syn"
T5801_DIR=${T5801_DIR:-$ROOT/../T5801}
T5801_FILES=()
for f in T5801_Pack T5801_ISA_pkg T5801_Reg T5801_ALU T5801_MCode T5801; do T5801_FILES+=("$T5801_DIR/src/$f.vhd"); done
HAVE_T5801=1; for f in "${T5801_FILES[@]}"; do [ -f "$f" ] || HAVE_T5801=0; done
FILES=("$P/SC618128F_pkg.vhd" "$ROOT/src/LH5810_pkg.vhd" "$ROOT/src/LH5810.vhd"
  "$P"/rtl/{TC40H000F,TC50H001F,TC40H138,TC40H139,HM6116,TC5514,SC882G,SC618128F,LF8082GE,CE155,uPD4990AC}.vhd)
SIM_TBS=(tb_rtl tb_upd4990ac)
SYN_TOPS=(TC40H000F TC50H001F TC40H138 TC40H139 HM6116 TC5514 SC882G SC618128F LF8082GE CE155 uPD4990AC)
if [ $HAVE_T5801 = 1 ]; then
  FILES=("${T5801_FILES[@]}" "${FILES[@]}" "$P/rtl/LH5801_core.vhd" "$P/rtl/LH5801.vhd" "$P/rtl/PC1500.vhd")
  SIM_TBS+=(tb_lh5801); SYN_TOPS+=(LH5801 PC1500)
else
  echo "T5801 sources not found in $T5801_DIR/src: LH5801 and PC1500 are skipped (set T5801_DIR)"
fi
fail=0

cd "$B/sim" || exit 2   # GHDL writes e~*.o and the executable to the current directory
echo "== simulation"
for d in sim syn; do
  for f in "${FILES[@]}"; do
    $GHDL -a --std=08 -frelaxed --workdir="$B/$d" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
  done
done
for t in "${SIM_TBS[@]}"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B/sim" "$P/tb/$t.vhd" 2>&1 | grep -v 'ld: warning'
  $GHDL -e --std=08 -frelaxed --workdir="$B/sim" $t 2>&1 | grep -v 'ld: warning'
  log=$($GHDL -r --std=08 -frelaxed --workdir="$B/sim" $t --stop-time=${STOP:-50ms} 2>&1 | grep -v 'ld: warning')
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then echo "$t: PASS"; else echo "$t: FAIL"; echo "$log" | grep -E 'FAIL|failure' | head; fail=1; fi
done

echo "== synthesis"
for top in "${SYN_TOPS[@]}"; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B/syn" --out=verilog $top > "$B/syn/$top.v" 2> "$B/syn/$top.err"; then
    echo "$top: GHDL synth FAIL"; grep -v 'ld: warning' "$B/syn/$top.err" | head -3; fail=1; continue
  fi
  # The board has a shared tri-state data bus because the LH5810 RTL has a bidirectional
  # D port, so "multiple conflicting drivers" on tri-state buffers is expected there.
  # PC1500 runs "check" and fails on any other problem; every other entity runs "check -assert".
  chk=" check -assert;"; [ $top = PC1500 ] && chk=" check;"
  if ! yosys -q -p "read_verilog $B/syn/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten;$chk tee -o $B/syn/$top.stat stat" > "$B/syn/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/syn/$top.ys"; fail=1; continue
  fi
  if [ $top = PC1500 ]; then
    other=$(grep -E '^Warning' "$B/syn/$top.ys" | grep -vE 'multiple conflicting drivers|limited support for tri-state' | wc -l)
    tri=$(grep -c 'multiple conflicting drivers' "$B/syn/$top.ys")
    if [ "$other" -ne 0 ]; then echo "$top: Yosys problems other than the tri-state bus"; grep -E '^Warning' "$B/syn/$top.ys" | grep -vE 'multiple conflicting|limited support' | head -3; fail=1; continue; fi
    echo "$top: tri-state bus: $tri conflicting-driver notes (expected, LH5810 has an inout D)"
  fi
  if grep -qi latch "$B/syn/$top.stat"; then echo "$top: latch found"; fail=1; continue; fi
  nodrv=", no multiple driver"; [ $top = PC1500 ] && nodrv=" (tri-state bus aside)"
  echo "$top: ok, no latch$nodrv, $(grep -E '^ +[0-9]+ +cells' "$B/syn/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
