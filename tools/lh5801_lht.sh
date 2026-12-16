#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the .lht test cases of the Sail model (sail5801/test) on the LH5801 chip,
# LH5801_core with the cpu5801 core inside, through components/tb/tb_lh5801_lht.vhd.
#   strict run: cases/ and cases-strict/            (V_Register = 0)
#   V run:      cases/ and cases-v/                 (V_Register = 1)
# usage: tools/lh5801_lht.sh [-k PATTERN] [FILE ...]
#   FILE    run only these case files, e.g. cases/shift (names relative to components/tb/lht)
#   -k PAT  run only the files whose name contains PAT
# environment: GHDL (default: ghdl on PATH, else /Users/lionel/ghdl/bin/ghdl),
#   CPU5801_DIR (default ../cpu5801), BUILD (default build/lh5801_lht)
# exit status: 0 when every case passes, 1 when a case fails, 2 on a build error.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/lh5801_lht}
CPU5801_DIR=${CPU5801_DIR:-$ROOT/../cpu5801}
LHT=$ROOT/components/tb/lht
PAT=""
if [ "${1:-}" = "-k" ]; then PAT=$2; shift 2; fi
FILES=("$@")

rm -rf "$B"; mkdir -p "$B/cpu5801" "$B/work"
for f in lh5801_Pack lh5801_ISA_pkg lh5801_Reg lh5801_ALU lh5801_MCode lh5801; do
  [ -f "$CPU5801_DIR/src/$f.vhd" ] || { echo "cpu5801 source not found: $CPU5801_DIR/src/$f.vhd (set CPU5801_DIR)"; exit 2; }
  $GHDL -a --std=08 -frelaxed --work=cpu5801 --workdir="$B/cpu5801" "$CPU5801_DIR/src/$f.vhd" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
for f in "$ROOT/components/rtl/LH5801_core.vhd" "$ROOT/components/tb/tb_lh5801_lht.vhd"; do
  $GHDL -a --std=08 -frelaxed --workdir="$B/work" -P"$B/cpu5801" "$f" 2>&1 | grep -v 'ld: warning' && { echo "analyse failed: $f"; exit 2; }
done
$GHDL -e --std=08 -frelaxed --workdir="$B/work" -P"$B/cpu5801" -o "$B/tb_lh5801_lht" tb_lh5801_lht 2>&1 | grep -v 'ld: warning'
[ -x "$B/tb_lh5801_lht" ] || { echo "elaboration failed"; exit 2; }

status=0
run() {  # run FILE VREG
  local f=$1 v=$2 stim="$B/v${2}_$(basename "$1").stim"

  python3 "$ROOT/tools/lht2stim.py" "$LHT/$f.lht" "$stim" --xfail "$LHT/chip-xfail.txt" > /dev/null || exit 2
  local out; out=$("$B/tb_lh5801_lht" -gSTIM="$stim" -gV_REG="$v" 2>&1 | grep -v 'ld: warning'); local rc=$?
  echo "$out" | grep -E "FAIL |XPASS|bad record" | sed -E 's/^.*\(report [a-z]*\): //'
  local sum; sum=$(echo "$out" | sed -n -E 's/^.*stim: ([0-9]+ passed.*)$/\1/p' | head -1)
  printf '%-34s V_REG=%s  %s\n' "$f" "$v" "${sum:-NO RESULT}"
  echo "$out" | grep -q "FAILED\|assertion failure\|assertion error" && status=1
  [ -n "$sum" ] || status=1
}
want() { [ -z "$PAT" ] || [[ $1 == *$PAT* ]]; }
if [ ${#FILES[@]} -gt 0 ]; then
  for f in "${FILES[@]}"; do run "$f" 0; run "$f" 1; done
else
  for p in "$LHT"/cases/*.lht "$LHT"/cases-strict/*.lht; do f=${p#$LHT/}; f=${f%.lht}; want "$f" && run "$f" 0; done
  for p in "$LHT"/cases/*.lht "$LHT"/cases-v/*.lht; do f=${p#$LHT/}; f=${f%.lht}; want "$f" && run "$f" 1; done
fi
exit $status
