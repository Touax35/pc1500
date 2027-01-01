#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the MC6845 (components/rtl/) and the IWS Video Interface RTL in
# devices/iws/rtl/, which uses it: both testbenches in simulation, then GHDL --synth and Yosys
# "check -assert" (no latch, no multiple driver, no tri-state). The ROM on the
# CPU is tested by ../nano1500/tools/test_iws.py (a long run), and the pixels by
# ../nano1500/tools/test_iws_display.py.
# usage: tools/iws_rtl.sh     environment: GHDL, BUILD (default build/iws_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/iws_rtl}
R=$ROOT/devices/iws/rtl
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
FILES=("$ROOT/components/rtl/MC6845.vhd" "$R/iws_rom_pkg.vhd" "$R/iws_video.vhd" "$R/iws_display.vhd")
for f in "${FILES[@]}" "$ROOT"/components/tb/tb_mc6845.vhd "$ROOT"/devices/iws/tb/tb_iws_video.vhd; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
fail=0
echo "== simulation"
for tb in tb_mc6845 tb_iws_video; do
  log=$($GHDL --elab-run --std=08 -frelaxed --workdir="$B" $tb --ieee-asserts=disable 2>&1 | grep -v 'ld: warning')
  echo "$log" > "$B/$tb.log"
  echo "$log" | grep -E 'FAIL|CHECKS FAILED|error'
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
    echo "$tb: PASS, $(echo "$log" | grep -c 'PASS:') checks"
  else echo "$tb: FAIL (log: $B/$tb.log)"; fail=1; fi
done
echo "== synthesis"
for top in MC6845 iws_video iws_display; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
    echo "$top: GHDL synth FAIL"; head -3 "$B/$top.err"; fail=1; continue
  fi
  if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; fail=1; continue
  fi
  grep -q '\$_TBUF_' "$B/$top.stat" && { echo "$top: tri-state buffer found"; fail=1; }
  grep -qi latch "$B/$top.stat" && { echo "$top: latch found"; fail=1; }
  echo "$top: checked, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
