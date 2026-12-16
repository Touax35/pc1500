#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the synthesisable PC-1500 chip versions in rtl/ and the board in devices/pc1500/rtl/.
#   1. simulates tb_rtl and tb_upd4990ac against them (GHDL, VHDL-2008)
#   2. synthesises every entity: GHDL --synth to Verilog, then Yosys with
#      "check -assert" (fails on a multiple driver, a loop or an undriven wire)
#      and a grep for latches. A design with tri-state pins is split in two:
#      X_core has no tri-state, and X has only the pin buffers around X_core.
#      Every entity except the pin wrappers (PIN_TOPS) must have no tri-state
#      buffer ($_TBUF_) after synthesis.
#      The board (LOOP_TOPS) runs "check" instead of "check -assert": the cpu5801
#      microcode decodes D_In without a register in the M1 cycle, and its bus
#      controls go back to the memory enables, so Yosys reports logic loops.
#      Those are the only warnings it may give.
#   The LH5801 chip and the board (rtl/LH5801*.vhd, devices/pc1500/rtl/PC1500*.vhd) need the
#   cpu5801 core. They are checked only when CPU5801_DIR/src has lh5801_Pack.vhd,
#   lh5801_ISA_pkg.vhd, lh5801_Reg.vhd, lh5801_ALU.vhd, lh5801_MCode.vhd and lh5801.vhd.
# usage: tools/pc1500_rtl.sh        environment: GHDL (default: ghdl on PATH,
#        else /Users/lionel/ghdl/bin/ghdl), BUILD (default: build/pc1500_rtl),
#        CPU5801_DIR (default: ../cpu5801, the sibling project)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
P=$ROOT/devices/pc1500
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/pc1500_rtl}
rm -rf "$B"; mkdir -p "$B/sim" "$B/syn"
CPU5801_DIR=${CPU5801_DIR:-$ROOT/../cpu5801}
CPU5801_FILES=()
for f in lh5801_Pack lh5801_ISA_pkg lh5801_Reg lh5801_ALU lh5801_MCode lh5801; do CPU5801_FILES+=("$CPU5801_DIR/src/$f.vhd"); done
HAVE_CPU5801=1; for f in "${CPU5801_FILES[@]}"; do [ -f "$f" ] || HAVE_CPU5801=0; done
FILES=("$ROOT/components/rtl/SC618128F_pkg.vhd" "$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd"
  "$ROOT"/components/rtl/{TC40H000F,TC50H001F,TC40H138,TC40H139,HM6116,TC5514,SC882G,SC618128F,LF8082GE,uPD4990AC_core,uPD4990AC}.vhd)
SIM_TBS=(tb_rtl tb_upd4990ac)
SYN_TOPS=(TC40H000F TC50H001F TC40H138 TC40H139 HM6116 TC5514 SC882G SC618128F LF8082GE
  LH5810_core LH5810 uPD4990AC_core uPD4990AC)
PIN_TOPS=" LH5810 uPD4990AC PC1500 "   # pin wrappers: tri-state buffers allowed
LOOP_TOPS=" PC1500_core PC1500 "       # cpu5801 M1 decode loops allowed (see above)
if [ $HAVE_CPU5801 = 1 ]; then
  FILES=("${FILES[@]}" "$ROOT/components/rtl/LH5801_core.vhd" "$ROOT/components/rtl/LH5801.vhd" "$P/rtl/PC1500_core.vhd" "$P/rtl/PC1500.vhd")
  SIM_TBS+=(tb_lh5801); SYN_TOPS+=(LH5801 PC1500_core PC1500)
else
  echo "cpu5801 sources not found in $CPU5801_DIR/src: LH5801 and PC1500 are skipped (set CPU5801_DIR)"
fi
fail=0

cd "$B/sim" || exit 2   # GHDL writes e~*.o and the executable to the current directory
echo "== simulation"
for d in sim syn; do
  # The cpu5801 core in library cpu5801, in its own folder: its entity lh5801 has the
  # same name as the chip entity LH5801 (VHDL names ignore the case)
  mkdir -p "$B/$d/cpu5801"
  if [ $HAVE_CPU5801 = 1 ]; then
    for f in "${CPU5801_FILES[@]}"; do
      $GHDL -a --std=08 -frelaxed --work=cpu5801 --workdir="$B/$d/cpu5801" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
    done
  fi
  for f in "${FILES[@]}"; do
    $GHDL -a --std=08 -frelaxed --workdir="$B/$d" -P"$B/$d/cpu5801" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
  done
done
for t in "${SIM_TBS[@]}"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B/sim" -P"$B/sim/cpu5801" "$ROOT/components/tb/$t.vhd" 2>&1 | grep -v 'ld: warning'
  $GHDL -e --std=08 -frelaxed --workdir="$B/sim" -P"$B/sim/cpu5801" $t 2>&1 | grep -v 'ld: warning'
  log=$($GHDL -r --std=08 -frelaxed --workdir="$B/sim" -P"$B/sim/cpu5801" $t --stop-time=${STOP:-50ms} 2>&1 | grep -v 'ld: warning')
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then echo "$t: PASS"; else echo "$t: FAIL"; echo "$log" | grep -E 'FAIL|failure' | head; fail=1; fi
done

echo "== synthesis"
for top in "${SYN_TOPS[@]}"; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B/syn" -P"$B/syn/cpu5801" --out=verilog $top > "$B/syn/$top.v" 2> "$B/syn/$top.err"; then
    echo "$top: GHDL synth FAIL"; grep -v 'ld: warning' "$B/syn/$top.err" | head -3; fail=1; continue
  fi
  chk="check -assert"; [[ "$LOOP_TOPS" == *" $top "* ]] && chk="check"
  if ! yosys -q -p "read_verilog $B/syn/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; $chk; tee -o $B/syn/$top.stat stat" > "$B/syn/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/syn/$top.ys"; fail=1; continue
  fi
  loops=""
  if [ "$chk" = check ]; then
    other=$(grep -E '^Warning' "$B/syn/$top.ys" | grep -vc 'found logic loop')
    if [ "$other" -ne 0 ]; then echo "$top: Yosys problems other than the cpu5801 M1 loops"; grep -E '^Warning' "$B/syn/$top.ys" | grep -v 'found logic loop' | sort | uniq -c | head -3; fail=1; continue; fi
    loops=", $(grep -c 'found logic loop' "$B/syn/$top.ys") cpu5801 M1 loop notes"
  fi
  if grep -qi latch "$B/syn/$top.stat"; then echo "$top: latch found"; fail=1; continue; fi
  tbuf=$(awk '/\$_TBUF_/ {print $1}' "$B/syn/$top.stat" | head -1); tbuf=${tbuf:-0}
  if [[ "$PIN_TOPS" == *" $top "* ]]; then
    tri=", $tbuf tri-state pin buffers"
  elif [ "$tbuf" -ne 0 ]; then
    echo "$top: $tbuf tri-state buffers found (not allowed outside a pin wrapper)"; fail=1; continue
  else
    tri=", no tri-state"
  fi
  echo "$top: ok, no latch, no multiple driver$tri$loops, $(grep -E '^ +[0-9]+ +cells' "$B/syn/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
