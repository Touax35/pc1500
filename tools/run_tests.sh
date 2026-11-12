#!/bin/bash
# LH5810 regression runner.
#
# Compiles OSVVM, the DUT and the testbench once with GHDL, then elaborates
# and runs one configuration per test case. Prints one verdict per test case.
#
# usage: tools/run_tests.sh [-r] [TEST-ID ...]
#   -r        rebuild the OSVVM libraries (cached in build/lib otherwise)
#   TEST-ID   run only the named test cases (default: all of them)
#
# environment:
#   GHDL      ghdl executable (default: ghdl on PATH, else /Users/lionel/ghdl/bin/ghdl)
#   STOP      simulation stop time (default: 500ms)
#   BUILD     build directory (default: T5810/build, ignored by git)
#
# exit status: 0 when every selected test passes; 1 when a test fails or gives
# no verdict; 2 when a source file does not compile.

set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OSVVM=$ROOT/vendor/OsvvmLibraries
TB=$ROOT/tb
SRC=$ROOT/src
BUILD=${BUILD:-$ROOT/build}
LIB=$BUILD/lib
WORK=$BUILD/work
LOG=$BUILD/compile.log
STOP=${STOP:-500ms}
STD=08
GFLAGS=(--std=$STD -frelaxed)

GHDL=${GHDL:-$(command -v ghdl || true)}
[ -n "$GHDL" ] || GHDL=/Users/lionel/ghdl/bin/ghdl

# Test case IDs. Each has a configuration cfg_<ID with - replaced by _>
# in tb/LH5810/tb_configs.vhd.
ALL_TESTS=(UartTest1 TC_001 TC_002 TC_003 TC_004 TC-LH5810-100 TC-LH5810-101)

REBUILD=0
if [ "${1:-}" = "-r" ]; then REBUILD=1; shift; fi
if [ $# -gt 0 ]; then TESTS=("$@"); else TESTS=("${ALL_TESTS[@]}"); fi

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
  for f in vcPort vcUartTX vcUartRX vcCPUbus; do compile work "$WORK" "$TB/VC/$f.vhd"; done

  # Entity first; its architecture UartTest1 is in the same file
  compile work "$WORK" "$TB/TestCtrl/TestCtrl_LH5810.vhd"
  for f in TC_001 TC_002 TC_003 TC_004 TC-LH5810-100 TC-LH5810-101; do
    compile work "$WORK" "$TB/TestCtrl/$f.vhd"
  done

  compile LH5810 "$WORK" "$SRC/LH5810_pkg.vhd"
  compile LH5810 "$WORK" "$SRC/LH5810.vhd"
  compile work "$WORK" "$SRC/LH5810_pkg.vhd"
  compile work "$WORK" "$SRC/LH5810.vhd"

  compile work "$WORK" "$TB/LH5810/tbLH5810.vhd"
  compile work "$WORK" "$TB/LH5810/tb_configs.vhd"
}

# run_test <test ID> : prints "ID RESULT PASSED CHECKED ERRORS LOG"
run_test() {
  local id=$1 cfg=cfg_${1//-/_}
  local elog=$WORK/$cfg.elab.log slog=$WORK/$cfg.sim.log
  cd "$WORK" || return

  if ! "$GHDL" -e "${GFLAGS[@]}" --work=work --workdir=. "$cfg" >"$elog" 2>&1; then
    echo "$id ERROR - - elaboration failed: $elog"
    return
  fi

  "$GHDL" -r "${GFLAGS[@]}" --work=work --workdir=. "$cfg" --stop-time="$STOP" >"$slog" 2>&1
  local rc=$?
  local done_line
  done_line=$(grep ' DONE ' "$slog" | tail -1)

  if [ -z "$done_line" ]; then
    echo "$id ERROR - - no DONE line (exit $rc): $slog"
    return
  fi

  local res=FAIL
  grep -q 'PASSED' <<<"$done_line" && res=PASS
  local passed checked errors
  passed=$(sed -n 's/.*Passed: \([0-9]*\).*/\1/p' <<<"$done_line")
  checked=$(sed -n 's/.*Affirmations Checked: \([0-9]*\).*/\1/p' <<<"$done_line")
  errors=$(sed -n 's/.*Total Error(s) = \([0-9]*\).*/\1/p' <<<"$done_line")
  echo "$id $res ${passed:-0} ${checked:-0} ${errors:-0} $slog"
}

# ---- main ----
if [ $REBUILD -eq 1 ] || [ ! -f "$LIB/.complete" ]; then
  build_libs
fi
build_work

results=()
for id in "${TESTS[@]}"; do
  results+=("$(run_test "$id")")
done

printf "\n%-18s %-7s %9s %9s %7s\n" "TEST CASE" "RESULT" "PASSED" "CHECKED" "ERRORS"
npass=0; nfail=0
for line in "${results[@]}"; do
  read -r id res passed checked errors logf <<<"$line"
  printf "%-18s %-7s %9s %9s %7s\n" "$id" "$res" "$passed" "$checked" "$errors"
  if [ "$res" = PASS ]; then npass=$((npass+1)); else nfail=$((nfail+1)); echo "    log: ${logf#"$ROOT"/}" 2>/dev/null; fi
done
echo
echo "$npass of $((npass+nfail)) test cases passed"
[ $nfail -eq 0 ]
