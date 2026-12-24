#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the microSD RTL in devices/microsd1500/rtl/: address decode in
# simulation, then GHDL --synth and Yosys "check -assert" (no latch, no multiple
# driver, no tri-state). The ROM routines on the CPU with a card model are
# tested by ../microsd1500/tools/test_fat32.py (a long run).
# usage: tools/microsd1500_rtl.sh     environment: GHDL, BUILD (default build/microsd1500_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/microsd1500_rtl}
R=$ROOT/devices/microsd1500/rtl
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
FILES=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd"
       "$R/microsd1500_rom_pkg.vhd" "$R/microsd1500_rom.vhd" "$R/sd_spi_port.vhd" "$R/microsd1500.vhd")
for f in "${FILES[@]}" "$ROOT"/devices/microsd1500/tb/tb_microsd1500.vhd; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
fail=0
echo "== simulation"
log=$($GHDL --elab-run --std=08 -frelaxed --workdir="$B" tb_microsd1500 --ieee-asserts=disable 2>&1 | grep -v 'ld: warning')
echo "$log" > "$B/tb_microsd1500.log"
echo "$log" | grep -E 'FAIL|CHECKS FAILED|error'
if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
  echo "tb_microsd1500: PASS, $(echo "$log" | grep -c 'PASS:') checks"
else echo "tb_microsd1500: FAIL (log: $B/tb_microsd1500.log)"; fail=1; fi
echo "== synthesis"
top=microsd1500
if ! $GHDL --synth --std=08 -frelaxed --workdir="$B" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
  echo "$top: GHDL synth FAIL"; head -3 "$B/$top.err"; exit 1
fi
if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
  echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; exit 1
fi
grep -q '\$_TBUF_' "$B/$top.stat" && { echo "$top: tri-state buffer found"; fail=1; }
grep -qi latch "$B/$top.stat" && { echo "$top: latch found"; fail=1; }
echo "$top: checked, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
exit $fail
