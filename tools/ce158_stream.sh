#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks the CE-158 RTL with RS232_STREAM (the byte stream end of its cable) at 27 MHz:
# devices/ce158/tb/tb_ce158_stream.vhd. Then synthesises RS232_STREAM and checks it with Yosys.
# usage: tools/ce158_stream.sh      environment: GHDL, BUILD (default build/ce158_stream)
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GHDL=${GHDL:-$(command -v ghdl || echo /Users/lionel/ghdl/bin/ghdl)}
B=${BUILD:-$ROOT/build/ce158_stream}
C=$ROOT/components
D=$ROOT/devices/ce158
mkdir -p "$B"; cd "$B" || exit 2
"$GHDL" -a --std=08 -frelaxed "$C"/rtl/{LH5810_pkg,LH5810,TC40H138}.vhd "$C/sim/SC613128A07_pkg.vhd" \
    "$C"/rtl/{SC613128A07,HD14569B,CDP1854A}.vhd "$D"/rtl/{CE158_clk,CE158,RS232_STREAM}.vhd "$D/tb/tb_ce158_stream.vhd" || exit 2
"$GHDL" -e --std=08 -frelaxed tb_ce158_stream 2>&1 | grep -v 'ld: warning'
./tb_ce158_stream --ieee-asserts=disable > sim.log 2>&1
fail=0
grep -o 'FAIL:.*' sim.log && fail=1
if grep -q 'ALL CHECKS PASSED' sim.log; then echo "tb_ce158_stream: PASS, $(grep -c PASS: sim.log) checks"
else echo "tb_ce158_stream: FAIL (log: $B/sim.log)"; fail=1; fi
"$GHDL" --synth --std=08 -frelaxed --out=verilog RS232_STREAM > syn.v 2> syn.err || { echo "RS232_STREAM: synth FAIL"; exit 1; }
if yosys -q -p "read_verilog syn.v; synth -top RS232_STREAM -flatten; check -assert; tee -o syn.stat stat" > yosys.log 2>&1 \
   && ! grep -qi 'latch\|_TBUF_' syn.stat; then echo "RS232_STREAM: synth ok"
else echo "RS232_STREAM: synth FAIL (log: $B/yosys.log)"; fail=1; fi
exit $fail
