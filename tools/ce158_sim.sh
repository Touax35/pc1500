#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds and runs the CE-158 board testbench (devices/ce158/tb/tb_ce158.vhd) with GHDL.
# usage: tools/ce158_sim.sh [--wave]      environment: GHDL, BUILD (default build/ce158)
#   --wave  also writes $BUILD/tb_ce158.ghw (GHDL waveform, open with GTKWave)
# Exit status 0 when the run prints "ALL CHECKS PASSED" and no "FAIL".
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/ce158}
S=$ROOT/devices/ce158/sim     # CE158, CE158_analog
CS=$ROOT/components/sim      # the chip models
RT=$ROOT/components/rtl
rm -rf "$B"; mkdir -p "$B"
FILES=("$ROOT/components/rtl/LH5810_pkg.vhd" "$ROOT/components/rtl/LH5810.vhd" "$ROOT/components/sim/TC40H138.vhd"
  "$CS"/{SC613128A07_pkg,SC613128A07}.vhd "$RT"/{TC40H010,TC40H027,TC40H074,TC40H368,SN74LS04}.vhd "$CS"/{SN75188,SN75189A,HD14569B,CDP1854A}.vhd "$S"/{CE158_analog,CE158}.vhd
  "$ROOT/devices/ce158/tb/tb_ce158.vhd")
cd "$B" || exit 2
for f in "${FILES[@]}"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
$GHDL -e --std=08 -frelaxed --workdir="$B" tb_ce158 2>&1 | grep -v 'ld: warning'
WAVE=(); [ "${1:-}" = "--wave" ] && WAVE=(--wave="$B/tb_ce158.ghw")
log=$($GHDL -r --std=08 -frelaxed --workdir="$B" tb_ce158 ${WAVE[@]+"${WAVE[@]}"} --stop-time=${STOP:-200ms} 2>&1 | grep -v 'ld: warning')
echo "$log" | grep -vE 'assertion note' | grep -E 'PASS|FAIL|ALL CHECKS|INFO|error|failure'
echo "$log" > "$B/tb_ce158.log"
if echo "$log" | grep -q 'ALL CHECKS PASSED' && ! echo "$log" | grep -q 'FAIL'; then
  echo "tb_ce158: PASS (log: $B/tb_ce158.log)"; exit 0
else
  echo "tb_ce158: FAIL (log: $B/tb_ce158.log)"; exit 1
fi
