#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the TRAMsoft module RTL in devices/tram/rtl/: simulation of the testbenches, then
# GHDL --synth and Yosys "check -assert" (no latch, no multiple driver, no tri-state).
# usage: tools/tram_rtl.sh     environment: GHDL, BUILD (default build/tram_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/tram_rtl}
R=$ROOT/devices/tram/rtl
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
LH=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd")
RTL=(TRAMCTL TRAM_rom_pkg TRAM_rom TRAM)
TBS=(tb_tramctl tb_tram_bus)
for f in "${LH[@]}" "${RTL[@]/#/$R/}"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "${f%.vhd}.vhd" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
for t in "${TBS[@]}"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "$ROOT/devices/tram/tb/$t.vhd" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $t"; exit 2; }
done
fail=0
echo "== simulation"
for tb in "${TBS[@]}"; do
  log=$(cd "$ROOT" && $GHDL --elab-run --std=08 -frelaxed --workdir="$B" $tb 2>&1 | grep -v 'ld: warning')
  echo "$log" > "$B/$tb.log"
  echo "$log" | grep -E 'FAIL|CHECKS FAILED|error'
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
    echo "$tb: PASS, $(echo "$log" | grep -c 'PASS:') checks"
  else echo "$tb: FAIL (log: $B/$tb.log)"; fail=1; fi
done
echo "== synthesis"
YOSYS=${YOSYS:-$(command -v yosys || true)}
for top in TRAMCTL TRAM; do
  if ! $GHDL --synth --std=08 -frelaxed --workdir="$B" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
    echo "$top: GHDL synth FAIL"; head -3 "$B/$top.err"; exit 1
  fi
  if [ -n "$YOSYS" ]; then
    if $YOSYS -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; check -assert" > "$B/$top.yosys" 2>&1; then
      echo "$top: synth OK, yosys check OK"
    else echo "$top: yosys check FAIL"; tail -5 "$B/$top.yosys"; fail=1; fi
  else echo "$top: synth OK (yosys not found)"; fi
done
exit $fail
