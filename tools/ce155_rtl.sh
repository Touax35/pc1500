#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the synthesisable CE-155 in devices/ce155/rtl/.
#   1. simulates devices/ce155/tb/tb_ce155_rtl.vhd: the RTL (library ce155) and the
#      simulation model (devices/ce155/sim, library work) get the same stimuli and are
#      compared
#   2. synthesises CE155_core and CE155: GHDL --synth to Verilog, then Yosys
#      with "check -assert" (fails on a multiple driver, a loop or an undriven
#      wire), a grep for latches, and a check on the tri-state buffers
#      ($_TBUF_): CE155_core has none, the pin wrapper CE155 has the 8 of the
#      bus D.
# The chips TC40H138 and HM6116 are not in ce155/: the RTL uses rtl/, the model
# uses pc1500/.
# usage: tools/ce155_rtl.sh [--wave]   environment: GHDL, BUILD (default build/ce155_rtl)
# Exit status 0 when the simulation prints "ALL CHECKS PASSED" with no "FAIL"
# and every synthesis step passes.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/ce155_rtl}
S=$ROOT/devices/ce155/sim
R=$ROOT/devices/ce155/rtl
L=$B/ce155   # library ce155 in its own directory: GHDL names the object files by unit
rm -rf "$B"; mkdir -p "$L"
RTL_FILES=("$ROOT/components/rtl/TC40H138.vhd" "$ROOT/components/rtl/HM6116.vhd" "$R/CE155_core.vhd" "$R/CE155.vhd")
SIM_FILES=("$ROOT/components/sim/TC40H138.vhd" "$ROOT/components/sim/HM6116.vhd" "$S/CE155.vhd")
# GHDL writes the object files to the current directory
an() { $GHDL -a --std=08 -frelaxed "$@" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: ${*: -1}"; exit 2; }; }
cd "$L" || exit 2
for f in "${RTL_FILES[@]}"; do an --work=ce155 --workdir="$L" "$f"; done
cd "$B" || exit 2
for f in "${SIM_FILES[@]}"; do an --workdir="$B" "$f"; done
an --workdir="$B" -P"$L" "$ROOT/devices/ce155/tb/tb_ce155_rtl.vhd"
fail=0

echo "== simulation"
$GHDL -e --std=08 -frelaxed --workdir="$B" -P"$L" tb_ce155_rtl 2>&1 | grep -v 'ld: warning'
WAVE=(); [ "${1:-}" = "--wave" ] && WAVE=(--wave="$B/tb_ce155_rtl.ghw")
log=$($GHDL -r --std=08 -frelaxed --workdir="$B" -P"$L" tb_ce155_rtl ${WAVE[@]+"${WAVE[@]}"} --stop-time=${STOP:-10ms} 2>&1 | grep -v 'ld: warning')
echo "$log" > "$B/tb_ce155_rtl.log"
echo "$log" | grep -E 'FAIL|ALL CHECKS|CHECKS FAILED|error|failure' | grep -v '^.*PASS'
if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
  echo "tb_ce155_rtl: PASS, $(echo "$log" | grep -c 'PASS:') checks (log: $B/tb_ce155_rtl.log)"
else
  echo "tb_ce155_rtl: FAIL (log: $B/tb_ce155_rtl.log)"; fail=1
fi

echo "== synthesis"
PIN_TOPS=" CE155 "   # pin wrapper: tri-state buffers allowed
for top in CE155_core CE155; do
  if ! $GHDL --synth --std=08 -frelaxed --work=ce155 --workdir="$L" --out=verilog $top > "$B/$top.v" 2> "$B/$top.err"; then
    echo "$top: GHDL synth FAIL"; grep -v 'ld: warning' "$B/$top.err" | head -3; fail=1; continue
  fi
  if ! yosys -q -p "read_verilog $B/$top.v; hierarchy -top $top; proc; tribuf; synth -top $top -flatten; check -assert; tee -o $B/$top.stat stat" > "$B/$top.ys" 2>&1; then
    echo "$top: Yosys check FAIL"; tail -3 "$B/$top.ys"; fail=1; continue
  fi
  if grep -qi latch "$B/$top.stat"; then echo "$top: latch found"; fail=1; continue; fi
  tbuf=$(awk '/\$_TBUF_/ {print $1}' "$B/$top.stat" | head -1); tbuf=${tbuf:-0}
  if [[ "$PIN_TOPS" == *" $top "* ]]; then
    tri=", $tbuf tri-state pin buffers"
  elif [ "$tbuf" -ne 0 ]; then
    echo "$top: $tbuf tri-state buffers found (not allowed outside a pin wrapper)"; fail=1; continue
  else
    tri=", no tri-state"
  fi
  echo "$top: ok, no latch, no multiple driver$tri, $(grep -E '^ +[0-9]+ +cells' "$B/$top.stat" | head -1 | awk '{print $1}') cells"
done
exit $fail
