#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks devices/pc1500_xram: simulation of tb_pc1500_xram (both read modes), then GHDL --synth
# and Yosys synth_gowin (check -assert, no latch, no tri-state, block RAM count).
# usage: tools/xram_rtl.sh      environment: GHDL, BUILD (default build/xram_rtl)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/xram_rtl}
D=$ROOT/devices/pc1500_xram
rm -rf "$B"; mkdir -p "$B"; cd "$B" || exit 2
fail=0
$GHDL -a --std=08 -frelaxed --workdir="$B" "$D/rtl/pc1500_xram.vhd" "$D/tb/tb_pc1500_xram.vhd" 2>&1 | grep -v 'ld: warning'
$GHDL -e --std=08 -frelaxed --workdir="$B" tb_pc1500_xram 2>&1 | grep -v 'ld: warning'
# a preload file: the byte at address A is (7 * A + 3) mod 256, from 0000H to BFFFH
python3 -c "
open('$B/preload.hex','w').write(''.join('%02X\\n' % ((7*a+3) & 255) for a in range(0xC000)))"
for cfg in "|false" "$B/preload.hex|false" "$B/preload.hex|true"; do
  init=${cfg%|*}; shadow=${cfg#*|}
  G=(-gS0_SHADOW=$shadow); [ -n "$init" ] && G+=(-gINIT_FILE="$init")
  log=$($GHDL -r --std=08 -frelaxed --workdir="$B" tb_pc1500_xram ${G[@]+"${G[@]}"} --stop-time=1ms 2>&1 | grep -v 'ld: warning')
  echo "$log" > "$B/tb.log"
  if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
    echo "tb_pc1500_xram${init:+ (preload)}$([ $shadow = true ] && echo " (S0 shadow)"): PASS ($(echo "$log" | grep -o 'PASSED ([0-9]*)'))"
  else
    echo "tb_pc1500_xram${init:+ (preload)}$([ $shadow = true ] && echo " (S0 shadow)"): FAIL"; echo "$log" | head; fail=1
  fi
done
echo "== synthesis"
for rr in true; do   # REG_READ=false is a 42 KB LUT RAM: for simulation, not for synthesis
  $GHDL --synth --std=08 -frelaxed --workdir="$B" -gREG_READ=$rr -gINIT_FILE="$B/preload.hex" -gS0_SHADOW=true --out=verilog pc1500_xram > "$B/x_$rr.v" 2> "$B/x_$rr.err" \
    || { echo "REG_READ=$rr: GHDL synth FAIL"; head -3 "$B/x_$rr.err"; fail=1; continue; }
  yosys -q -p "read_verilog $B/x_$rr.v; hierarchy -top pc1500_xram; synth_gowin -top pc1500_xram; check -assert; tee -o $B/x_$rr.stat stat" > "$B/x_$rr.ys" 2>&1 \
    || { echo "REG_READ=$rr: Yosys check FAIL"; tail -3 "$B/x_$rr.ys"; fail=1; continue; }
  grep -qi latch "$B/x_$rr.stat" && { echo "REG_READ=$rr: latch found"; fail=1; continue; }
  grep -q 'TBUF' "$B/x_$rr.stat" && { echo "REG_READ=$rr: tri-state found"; fail=1; continue; }
  echo "REG_READ=$rr: ok, no latch, no tri-state, $(awk '$2=="SP" || $2=="SPX9" {n+=$1} END {print n+0}' "$B/x_$rr.stat") block RAMs (SP, SPX9)"
done
exit $fail
