#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the synthesisable PC-1500 chip versions in pc1500/rtl/.
#   1. simulates tb_rtl and tb_upd4990ac against them (GHDL, VHDL-2008)
#   2. synthesises every entity: GHDL --synth to Verilog, then Yosys with
#      "check -assert" (fails on a multiple driver, a loop or an undriven wire)
#      and a grep for latches
# usage: tools/pc1500_rtl.sh        environment: GHDL (default: ghdl on PATH,
#        else /Users/lionel/ghdl/bin/ghdl), BUILD (default: build/pc1500_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
P=$ROOT/pc1500
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/pc1500_rtl}
rm -rf "$B"; mkdir -p "$B/sim" "$B/syn"
FILES=("$P/SC618128F_pkg.vhd" "$ROOT/src/LH5810_pkg.vhd" "$ROOT/src/LH5810.vhd"
  "$P"/rtl/{TC40H000F,TC50H001F,TC40H138,TC40H139,HM6116,TC5514,SC882G,SC618128F,LF8082GE,CE155,LH5801,uPD4990AC,PC1500}.vhd)
fail=0

cd "$B/sim" || exit 2   # GHDL writes e~*.o and the executable to the current directory
echo "== simulation"
for d in sim syn; do
  for f in "${FILES[@]}"; do
    $GHDL -a --std=08 -frelaxed --workdir="$B/$d" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
  done
done
for t in tb_rtl tb_upd4990ac; do
  $GHDL -a --std=08 -frelaxed --workdir="$B/sim" "$P/tb/$t.vhd" 2>&1 | grep -v 'ld: warning'
  $GHDL -e --std=08 -frelaxed --workdir="$B/sim" $t 2>&1 | grep -v 'ld: warning'
  log=$($GHDL -r --std=08 -frelaxed --workdir="$B/sim" $t --stop-time=50ms 2>&1 | grep -v 'ld: warning')
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then echo "$t: PASS"; else echo "$t: FAIL"; echo "$log" | grep -E 'FAIL|failure' | head; fail=1; fi
done

echo "== synthesis"
for top in TC40H000F TC50H001F TC40H138 TC40H139 HM6116 TC5514 SC882G SC618128F LF8082GE CE155 LH5801 uPD4990AC PC1500; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B/syn" --out=verilog $top > "$B/syn/$top.v" 2> "$B/syn/$top.err"; then
    echo "$top: GHDL synth FAIL"; grep -v 'ld: warning' "$B/syn/$top.err" | head -3; fail=1; continue
  fi
  if ! yosys -q -p "read_verilog $B/syn/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/syn/$top.stat stat" > "$B/syn/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/syn/$top.ys"; fail=1; continue
  fi
  if grep -qi latch "$B/syn/$top.stat"; then echo "$top: latch found"; fail=1; continue; fi
  echo "$top: ok, no latch, no multiple driver, $(grep -E '^ +[0-9]+ +cells' "$B/syn/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
