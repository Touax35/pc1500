#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the R65C21 (components/rtl/R65C21.vhd): the testbench in simulation, then GHDL --synth
# and Yosys "check -assert" (no latch, no multiple driver, and no tri-state in R65C21_core).
# usage: tools/r65c21_rtl.sh     environment: GHDL, BUILD (default build/r65c21_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/r65c21_rtl}
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
for f in "$ROOT/components/rtl/R65C21.vhd" "$ROOT/components/tb/tb_r65c21.vhd"; do
  $GHDL -a --std=08 -frelaxed -Wno-hide --workdir="$B" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
fail=0
echo "== simulation"
tb=tb_r65c21
log=$($GHDL --elab-run --std=08 -frelaxed --workdir="$B" $tb --ieee-asserts=disable 2>&1 | grep -v 'ld: warning')
echo "$log" > "$B/$tb.log"
echo "$log" | grep -E 'FAIL|CHECKS FAILED|error'
if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
  echo "$tb: PASS, $(echo "$log" | grep -c 'PASS:') checks"
else echo "$tb: FAIL (log: $B/$tb.log)"; fail=1; fi
echo "== synthesis"
for top in R65C21_core R65C21; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
    echo "$top: GHDL synth FAIL"; head -3 "$B/$top.err"; fail=1; continue
  fi
  if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; fail=1; continue
  fi
  [ $top = R65C21_core ] && grep -q '\$_TBUF_' "$B/$top.stat" && { echo "$top: tri-state buffer found"; fail=1; }
  grep -qi latch "$B/$top.stat" && { echo "$top: latch found"; fail=1; }
  echo "$top: checked, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
