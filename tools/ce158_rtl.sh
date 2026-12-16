#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the synthesisable CE-158 in devices/ce158/rtl/.
#   1. simulates devices/ce158/tb/tb_ce158_rtl.vhd: the RTL (library ce158) and the
#      simulation model (devices/ce158/sim, library work) get the same stimuli and are
#      compared
#   2. synthesises LH5810_core, CDP1854A, HD14569B, SC613128A07 and CE158:
#      GHDL --synth to Verilog, then Yosys with "check -assert" (fails on a
#      multiple driver, a loop or an undriven wire), a grep for latches, and a
#      check that no tri-state buffer ($_TBUF_) is left.
# usage: tools/ce158_rtl.sh [--wave]   environment: GHDL, BUILD (default build/ce158_rtl)
# Exit status 0 when the simulation prints "ALL CHECKS PASSED" with no "FAIL"
# and every synthesis step passes.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/ce158_rtl}
S=$ROOT/devices/ce158/sim     # CE158, CE158_analog
CS=$ROOT/components/sim      # the chip models
RT=$ROOT/components/rtl
R=$ROOT/devices/ce158/rtl
L=$B/ce158   # library ce158 in its own directory: GHDL names the object files by unit
rm -rf "$B"; mkdir -p "$L"
RTL_FILES=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd" "$ROOT/components/rtl/TC40H138.vhd"
  "$CS/SC613128A07_pkg.vhd" "$ROOT/components/rtl/HD14569B.vhd" "$ROOT/components/rtl/CDP1854A.vhd"
  "$RT/SC613128A07.vhd" "$R"/{CE158_clk,CE158}.vhd)
SIM_FILES=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd" "$ROOT/components/sim/TC40H138.vhd"
  "$CS"/{SC613128A07_pkg,SC613128A07}.vhd "$RT"/{TC40H010,TC40H027,TC40H074,TC40H368,SN74LS04}.vhd "$CS"/{SN75188,SN75189A,HD14569B,CDP1854A}.vhd "$S"/{CE158_analog,CE158}.vhd)
# GHDL writes the object files to the current directory
an() { $GHDL -a --std=08 -frelaxed "$@" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: ${*: -1}"; exit 2; }; }
cd "$L" || exit 2
for f in "${RTL_FILES[@]}"; do an --work=ce158 --workdir="$L" "$f"; done
cd "$B" || exit 2
for f in "${SIM_FILES[@]}"; do an --workdir="$B" "$f"; done
an --workdir="$B" -P"$L" "$ROOT/devices/ce158/tb/tb_ce158_rtl.vhd"
fail=0

echo "== simulation"
$GHDL -e --std=08 -frelaxed --workdir="$B" -P"$L" tb_ce158_rtl 2>&1 | grep -v 'ld: warning'
WAVE=(); [ "${1:-}" = "--wave" ] && WAVE=(--wave="$B/tb_ce158_rtl.ghw")
log=$($GHDL -r --std=08 -frelaxed --workdir="$B" -P"$L" tb_ce158_rtl ${WAVE[@]+"${WAVE[@]}"} --stop-time=${STOP:-300ms} 2>&1 | grep -v 'ld: warning')
echo "$log" > "$B/tb_ce158_rtl.log"
echo "$log" | grep -E 'FAIL|ALL CHECKS|CHECKS FAILED|error|failure' | grep -v '^.*PASS'
if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
  echo "tb_ce158_rtl: PASS, $(echo "$log" | grep -c 'PASS:') checks (log: $B/tb_ce158_rtl.log)"
else
  echo "tb_ce158_rtl: FAIL (log: $B/tb_ce158_rtl.log)"; fail=1
fi

echo "== synthesis"
for top in LH5810_core CDP1854A HD14569B SC613128A07 CE158; do
  if ! $GHDL --synth --std=08 -frelaxed --work=ce158 --workdir="$L" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
    echo "$top: GHDL synth FAIL"; grep -v 'ld: warning' "$B/$top.err" | head -3; fail=1; continue
  fi
  if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; fail=1; continue
  fi
  if grep -q '\$_TBUF_' "$B/$top.stat"; then echo "$top: tri-state buffer found"; fail=1; continue; fi
  if grep -qi latch "$B/$top.stat"; then echo "$top: latch found"; fail=1; continue; fi
  echo "$top: ok, no latch, no multiple driver, no tri-state, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
