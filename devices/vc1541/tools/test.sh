#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Tests of the VC 1541 drives in GHDL.
# usage: tools/test.sh [iec|sd|seq|dos|rtl ...]   default: all    environment: GHDL, BUILD, SPEED,
#        RTL (names of the rtl tests: status new files misc rel nomark)
# dos is the microprogram in the simulator vcsim.py, rtl is the whole device
set -u
D=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
export GHDL
B=${BUILD:-$D/../../build/vc1541}
mkdir -p "$B" && cd "$B" || exit 2
G=(--std=08 -frelaxed)
fail=0
run() {   # log name, simulated time limit, entity, generics...
    local n=$1 lim=$2 e=$3; shift 3
    ./"$e" "$@" --ieee-asserts=disable --stop-time=$lim --stop-delta=10000 > "$n.log" 2>&1
    grep -o 'FAIL:.*\|bound check.*\|error:.*' "$n.log" && touch "$n.bad"
    if grep -q 'END:' "$n.log"; then echo "$n: $(grep -c PASS: "$n.log") checks passed"
    else echo "$n: did not end (log: $B/$n.log)"; touch "$n.bad"; fi
}
elab() { "$GHDL" -e "${G[@]}" "$1" 2>&1 | grep -v 'ld: warning'; return 0; }
rm -f ./*.bad
[ $# -gt 0 ] || set -- iec sd seq dos rtl
for t in "$@"; do case $t in
    iec) "$GHDL" -a "${G[@]}" "$D"/rtl/{vc_iec,iec_host}.vhd "$D/sim/iec_check.vhd" "$D/tb/tb_vc_iec.vhd" || exit 2
         elab tb_vc_iec
         run iec_x1 200ms tb_vc_iec &
         run iec_x9 40ms tb_vc_iec -gSPEED=9 & ;;
    sd) python3 "$D/tools/test_vcsd.py" 2>&1 >/dev/null | tail -1 | sed "s/^/vcsd.py: /" | tee vcsd.log; grep -q "OK$" vcsd.log || touch vcsd.bad
        "$GHDL" -a "${G[@]}" "$D/rtl/vc_sd.vhd" "$D/sim/sd_card.vhd" "$D/tb/tb_vc_sd.vhd" || exit 2
        elab tb_vc_sd
        rm -f sd.img in.d64 sd_out*.img sd_back*.d64
        python3 -c 'import random; random.seed(1541); open("in.d64","wb").write(random.randbytes(174848))'
        V="python3 $D/tools/vcsd.py"
        $V format sd.img --images 2 && $V put sd.img 0 in.d64 && $V put sd.img 1 in.d64 && $V use sd.img 8 0 || touch sd.bad
        for k in 0 1 2; do
            (run sd_kind$k 2sec tb_vc_sd -gKIND=$k -gIMG=sd.img -gOUTF=sd_out$k.img
             $V get sd_out$k.img 1 sd_back$k.d64 && python3 -c '
import sys
a = open("in.d64", "rb").read(); b = open(sys.argv[1], "rb").read()
w = bytearray(a); w[512:1024] = bytes((x + 1) & 255 for x in a[:512])
sys.exit(0 if bytes(w) == b else "FAIL: the image read back is different")' sd_back$k.d64 || touch sd_kind$k.bad) &
        done ;;
    seq) for i in 1 2 3 4; do
            (mkdir -p seq$i && cd seq$i || exit
             python3 "$D/tools/gen_seqtest.py" $i > t.uc && python3 "$D/tools/vcasm.py" t.uc --vhdl u.vhd --list t.lst 2> asm.log &&
             "$GHDL" -a "${G[@]}" u.vhd "$D/rtl/vc_seq.vhd" "$D/tb/tb_vc_seq.vhd" && elab tb_vc_seq &&
             ./tb_vc_seq -gN=20000 --ieee-asserts=disable > rtl.log 2>&1
             python3 "$D/tools/vcsim.py" t.uc 20000 > py.log
             if [ $(wc -l < rtl.log) -eq 20000 ] && cmp rtl.log py.log; then echo "seq$i: RTL and vcsim.py agree for 20000 instructions"
             else echo "seq$i: FAIL"; touch ../seq$i.bad; fi) &
         done ;;
    dos) for n in status new files dir cmds rel block errors random; do
             (python3 "$D/tools/test_dos.py" $n > py_$n.log 2>&1 || touch py_$n.bad; cat py_$n.log) &
         done; wait ;;
    rtl) mkdir -p rtl && python3 "$D/tools/test_dos.py" --rtl rtl || { fail=1; continue; }
         python3 "$D/tools/vcasm.py" "$D/ucode/dos.uc" --vhdl vc_ucode_pkg.vhd &&
         "$GHDL" -a "${G[@]}" vc_ucode_pkg.vhd "$D"/rtl/{vc_iec,iec_host,vc_sd,vc_seq,VC1541,vc_port}.vhd \
             "$D"/sim/{iec_check,sd_card}.vhd "$D/tb/tb_vc1541.vhd" || exit 2
         elab tb_vc1541
         for n in ${RTL:-new files status misc rel nomark}; do
            (l=100; [ $n = new ] && l=1000                  # formatting takes 0.4 s
             run rtl_$n 20sec tb_vc1541 -gLIMIT=$l -gSPEED=${SPEED:-9} -gSCRIPT=rtl/$n.txt -gOUTF=rtl/$n.out -gIMG=rtl/$n.in -gIMG_OUT=rtl/$n.card
             cmp rtl/$n.out rtl/$n.exp && cmp rtl/$n.card rtl/$n.end && echo "rtl_$n: answers and card are equal to the simulator" || touch rtl_$n.bad) &
         done ;;
    *) echo "$t: no such test"; fail=1 ;;
esac; done
wait
ls ./*.bad >/dev/null 2>&1 && fail=1
exit $fail
