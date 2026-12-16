#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# LH5810 regression runner.
#
# Compiles OSVVM, the DUT and the testbench once with GHDL, then elaborates and
# runs one configuration per test run. Section runs (S01 to S14) report
# one verdict per suite test case ID, read from the OSVVM report. Legacy runs
# (UartTest1, TC_001 to TC_004) report one verdict per run.
#
# usage: tools/run_tests.sh [-r] [RUN ...]
#   -r     rebuild the OSVVM libraries (cached in build/lib otherwise)
#   -s N   random seed variant N (default 0 = the fixed seeds); passed as
#          generic SEED, so each section seeds its RandomPType with "Snn_N"
#   RUN    run only the named runs (default: all)
#
# environment:
#   GHDL   ghdl executable (default: ghdl on PATH, else /Users/lionel/ghdl/bin/ghdl)
#   STOP   simulation stop time (default: 500ms)
#   BUILD  build directory (default: build, ignored by git)
#   SRC_DIR  directory of LH5810_pkg.vhd and LH5810.vhd (default: rtl);
#          used by tools/mutation_sweep.py to run a mutated copy
#
# exit status: 0 when every suite test case that ran passes and no run fails;
# 1 when a test case or run fails or gives no verdict; 2 when a source file
# does not compile.

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OSVVM=$ROOT/vendor/OsvvmLibraries
TB=$ROOT/components/tb
SRC=${SRC_DIR:-$ROOT/components/rtl}
DOC=$ROOT/components/doc/LH5810_Test_Specification_Suite.md
BUILD=${BUILD:-$ROOT/build}
LIB=$BUILD/lib
WORK=$BUILD/work
LOG=$BUILD/compile.log
STOP=${STOP:-500ms}
STD=08
GFLAGS=(--std=$STD -frelaxed)

GHDL=${GHDL:-$(command -v ghdl || true)}
[ -n "$GHDL" ] || GHDL=/Users/lionel/ghdl/bin/ghdl

SECTION_RUNS=(S01 S02 S03 S04 S05 S06 S07 S08 S09 S10 S11 S12 S13 S14)
LEGACY_RUNS=(UartTest1 TC_001 TC_002 TC_003 TC_004)
ALL_RUNS=("${SECTION_RUNS[@]}" "${LEGACY_RUNS[@]}")

REBUILD=0
if [ "${1:-}" = "-r" ]; then REBUILD=1; shift; fi
SEED=0
if [ "${1:-}" = "-s" ]; then SEED=$2; shift 2; fi
if [ $# -gt 0 ]; then RUNS=("$@"); else RUNS=("${ALL_RUNS[@]}"); fi

# compile <library> <output directory> <file>
compile() {
  local lib=$1 out=$2 file=$3
  if ! "$GHDL" -a "${GFLAGS[@]}" --work="$lib" --workdir="$out" "$file" >>"$LOG" 2>&1; then
    echo "COMPILE FAILED: ${file#"$ROOT"/} (full log: $LOG)" >&2
    grep -m 5 'error' "$LOG" >&2
    exit 2
  fi
}

build_libs() {
  mkdir -p "$LIB"
  : >"$LOG"
  cd "$LIB" || exit 2
  echo "building OSVVM libraries into ${LIB#"$ROOT"/}"

  local O=$OSVVM/osvvm f
  for f in IfElsePkg OsvvmTypesPkg SetGetBoundedGenericPkg SetGetBoundedPkg_Instances \
           OsvvmScriptSettingsPkg OsvvmScriptSettingsPkg_default OsvvmSettingsPkg OsvvmSettingsPkg_default \
           TextUtilPkg FileUtilPkg ResolutionPkg NamePkg OsvvmGlobalPkg CoverageVendorApiPkg_default \
           NameStorePkg TranscriptBasePkg \
           deprecated/LanguageSupport2019Pkg_c deprecated/FileLinePathPkg_c deprecated/AssertApiPkg_c \
           AlertLogPkg IdFifoPtPkg TbUtilPkg MessageListPkg SortListPkg_int RandomBasePkg RandomPkg \
           RandomProcedurePkg CoveragePkg CoveragePtPkg DelayCoveragePkg ResizePkg \
           deprecated/DynamicVectorPkg_IntV_c deprecated/DynamicVectorPkg_slv_c \
           ScoreboardGenericPkg ScoreboardPkg_IntV ScoreboardPkg_slv ScoreboardPkg_int \
           ScoreboardPkg_signed ScoreboardPkg_unsigned MemorySupportPkg MemoryGenericPkg MemoryPkg \
           TranscriptPkg ReportPkg deprecated/RandomPkg2019_c ClockResetPkg OsvvmContext; do
    compile osvvm "$LIB" "$O/$f.vhd"
  done

  O=$OSVVM/Common/src
  for f in ModelParametersPtPkg ModelParametersSingletonPkg FifoFillPkg_slv \
           deprecated/StreamTransactionPkg deprecated/StreamTransactionArrayPkg \
           deprecated/AddressBusTransactionPkg deprecated/AddressBusTransactionArrayPkg \
           deprecated/AddressBusResponderTransactionPkg deprecated/AddressBusResponderTransactionArrayPkg \
           AddressBusVersionCompatibilityPkg InterruptGlobalSignalPkg \
           deprecated/InterruptHandler_c deprecated/InterruptHandlerComponentPkg_c \
           InterruptGeneratorBit InterruptGeneratorBitVti InterruptGeneratorComponentPkg \
           OsvvmCommonContext; do
    compile osvvm_common "$LIB" "$O/$f.vhd"
  done
  touch "$LIB/.complete"
}

build_work() {
  mkdir -p "$WORK"
  : >"$LOG"
  cd "$WORK" || exit 2
  # Libraries referenced by the testbench and the DUT
  cp "$LIB"/*.cf "$LIB"/*.o "$WORK"/

  local f
  compile work "$WORK" "$TB/TestCtrl/LH5810_TbPkg.vhd"
  for f in vcPort vcUartTX vcUartRX vcCPUbus vcLH5810Pins; do compile work "$WORK" "$TB/VC/$f.vhd"; done

  # Entity first; its architecture UartTest1 is in the same file
  compile work "$WORK" "$TB/TestCtrl/TestCtrl_LH5810.vhd"
  for f in TC_001 TC_002 TC_003 TC_004 TC_LH5810_S01 TC_LH5810_S02 TC_LH5810_S03 TC_LH5810_S04 TC_LH5810_S05 TC_LH5810_S06 TC_LH5810_S07 TC_LH5810_S08 TC_LH5810_S09 TC_LH5810_S10 TC_LH5810_S11 TC_LH5810_S12 TC_LH5810_S13 TC_LH5810_S14; do
    compile work "$WORK" "$TB/TestCtrl/$f.vhd"
  done

  compile LH5810 "$WORK" "$SRC/LH5810_pkg.vhd"
  compile LH5810 "$WORK" "$SRC/LH5810.vhd"
  compile work "$WORK" "$SRC/LH5810_pkg.vhd"
  compile work "$WORK" "$SRC/LH5810.vhd"

  compile work "$WORK" "$TB/LH5810/tbLH5810.vhd"
  compile work "$WORK" "$TB/LH5810/tb_configs.vhd"
}

# Parse the OSVVM alerts file of a section run for suite test case IDs.
# usage: parse_suite_report <run name>
# Prints: ID PASS|FAIL PASSED AFFIRMS ERRORS
parse_suite_report() {
  # The per-run alerts file holds one child per test case ID
  local f
  f=$(ls "$WORK"/OsvvmTemp${1}_*_alerts.yml 2>/dev/null | head -1)
  [ -n "$f" ] || return 0
  python3 - "$f" <<'PY'
import re, sys
try:
    lines = open(sys.argv[1]).read().splitlines()
except OSError:
    sys.exit(0)
for i, line in enumerate(lines):
    m = re.match(r'\s*- Name: "(TC-LH5810-\d+)"', line)
    if not m:
        continue
    status, results = '', ''
    for j in range(i + 1, min(i + 4, len(lines))):
        s = re.match(r'\s*Status: "(\w+)"', lines[j])
        if s:
            status = s.group(1)
        if 'Results:' in lines[j]:
            results = lines[j]
            break
    def count(key):
        g = re.search(key + r': (\d+)', results)
        return g.group(1) if g else '0'
    res = 'PASS' if status == 'PASSED' else 'FAIL'
    print(m.group(1), res, count('PassedCount'), count('AffirmCount'), count('TotalErrors'))
PY
}

# run_run <run name> : prints one line per test case: ID RESULT PASSED AFFIRMS ERRORS LOG
run_run() {
  local name=$1 cfg=cfg_${1//-/_}
  local elog=$WORK/$cfg.elab.log slog=$WORK/$cfg.sim.log
  cd "$WORK" || return
  rm -f OsvvmTemp*_alerts.yml OsvvmRun.yml

  if ! "$GHDL" -e "${GFLAGS[@]}" --work=work --workdir=. "$cfg" >"$elog" 2>&1; then
    echo "$name RUN-ERROR - - - ${elog#"$ROOT"/}"
    return
  fi

  "$GHDL" -r "${GFLAGS[@]}" --work=work --workdir=. "$cfg" --stop-time="$STOP" -gSEED="$SEED" >"$slog" 2>&1
  local rc=$?

  local is_section=0
  for s in "${SECTION_RUNS[@]}"; do [ "$s" = "$name" ] && is_section=1; done

  if [ $is_section -eq 1 ]; then
    local out
    out=$(parse_suite_report "$name")
    if [ -z "$out" ]; then
      echo "$name RUN-ERROR - - - ${slog#"$ROOT"/} (no suite results, exit $rc)"
      return
    fi
    while read -r id res passed affirms errors; do
      echo "$id $res $passed $affirms $errors ${slog#"$ROOT"/}"
    done <<<"$out"
  else
    local done_line
    done_line=$(grep ' DONE ' "$slog" | tail -1)
    if [ -z "$done_line" ]; then
      echo "$name RUN-ERROR - - - ${slog#"$ROOT"/} (no DONE line, exit $rc)"
      return
    fi
    local res=FAIL
    grep -q 'PASSED' <<<"$done_line" && res=PASS
    local passed affirms errors
    passed=$(sed -n 's/.*Passed: \([0-9]*\).*/\1/p' <<<"$done_line")
    affirms=$(sed -n 's/.*Affirmations Checked: \([0-9]*\).*/\1/p' <<<"$done_line")
    errors=$(sed -n 's/.*Total Error(s) = \([0-9]*\).*/\1/p' <<<"$done_line")
    echo "$name $res ${passed:-0} ${affirms:-0} ${errors:-0} ${slog#"$ROOT"/}"
  fi
}

# ---- main ----
if [ $REBUILD -eq 1 ] || [ ! -f "$LIB/.complete" ]; then
  build_libs
fi
build_work

rows=()
for run in "${RUNS[@]}"; do
  while IFS= read -r line; do
    rows+=("$line")
  done < <(run_run "$run")
done

printf "\n%-18s %-10s %9s %9s %7s\n" "TEST CASE" "RESULT" "PASSED" "CHECKED" "ERRORS"
npass=0; nbad=0
for line in "${rows[@]}"; do
  read -r id res passed affirms errors logf <<<"$line"
  printf "%-18s %-10s %9s %9s %7s\n" "$id" "$res" "$passed" "$affirms" "$errors"
  if [ "$res" = PASS ]; then
    npass=$((npass+1))
  else
    nbad=$((nbad+1))
    echo "    log: $logf"
  fi
done

# Suite test cases with no run in this selection
expected=$(grep -o '^### TC-LH5810-[0-9]*' "$DOC" | sed 's/### //')
notrun=()
for id in $expected; do
  found=0
  for line in "${rows[@]}"; do
    [ "${line%% *}" = "$id" ] && found=1 && break
  done
  [ $found -eq 0 ] && notrun+=("$id")
done
echo
echo "$npass passed, $nbad failed or no verdict"
echo "$(echo $expected | wc -w | tr -d ' ') suite test cases in the specification; ${#notrun[@]} not run here"
[ ${#notrun[@]} -gt 0 ] && echo "not run: ${notrun[*]}"
[ $nbad -eq 0 ]
