#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the CE-150 RTL in devices/ce150/rtl/: bus test in simulation, then GHDL --synth and
# Yosys "check -assert" (no latch, no multiple driver, no tri-state).
# usage: tools/ce150_rtl.sh     environment: GHDL, BUILD (default build/ce150_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/ce150_rtl}
R=$ROOT/devices/ce150/rtl
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
FILES=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd"
       "$R/CE150_rom_pkg.vhd" "$R/CE150_rom.vhd" "$R/CE150_plotter.vhd" "$R/CE150_link.vhd" "$R/CE150_cmt.vhd" "$R/CE150.vhd")
for f in "${FILES[@]}" "$ROOT"/devices/ce150/tb/tb_ce150_{rtl,plotter,link,cmt}.vhd; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
fail=0
echo "== simulation"
for tb in tb_ce150_rtl tb_ce150_plotter tb_ce150_link tb_ce150_cmt; do
  log=$($GHDL --elab-run --std=08 -frelaxed --workdir="$B" $tb 2>&1 | grep -v 'ld: warning')
  echo "$log" > "$B/$tb.log"
  echo "$log" | grep -E 'FAIL|CHECKS FAILED|error'
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
    echo "$tb: PASS, $(echo "$log" | grep -c 'PASS:') checks"
  else echo "$tb: FAIL (log: $B/$tb.log)"; fail=1; fi
done
echo "== synthesis"
for top in CE150 CE150_link CE150_cmt; do
if ! $GHDL --synth --std=08 -frelaxed --workdir="$B" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
  echo "$top: GHDL synth FAIL"; head -3 "$B/$top.err"; exit 1
fi
if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
  echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; exit 1
fi
grep -q '\$_TBUF_' "$B/$top.stat" && { echo "$top: tri-state buffer found"; fail=1; }
grep -qi latch "$B/$top.stat" && { echo "$top: latch found"; fail=1; }
echo "$top: checked, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
