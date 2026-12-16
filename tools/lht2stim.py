#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky mailto:lionel@tchernatins.ky
"""
lht2stim.py - convert an .lht test file into stimulus for components/tb/tb_lh5801_lht.vhd

The .lht rules are those of sail5801/test/runner/lh5801_test.c:
  - every register, flag and memory byte starts at 0;
  - 'reg', 'mem', 'mem1' set the initial state; 'step [N]' runs N instructions;
  - 'expect' lists what changes; everything not listed must keep its initial value;
  - 'expect cycles=N' is ignored here (no timing fidelity);
  - 'xfail REASON' marks a case that is known to fail;
  - with --xfail LIST, the cases named in LIST (lines 'FILE TEST REASON', FILE
    like cases/timer) are marked xfail too: failures of the chip, not of the
    Sail model.

The core's state is compared through its 128-bit REG port, so this script computes
the complete initial and expected vectors (layout: lh5801_Pack, section 7).
A case that uses a register the core does not expose yet is written as skipped.

Output, one record per line, every number in hexadecimal except the step count:

  T <name>                 start of a case
  K <reason>               skip this case
  F                        expected to fail (xfail)
  I <32 hex digits>        initial REG / DIR vector
  E <32 hex digits>        expected REG vector
  S <decimal>              number of instructions to run
  N <2 hex digits>         value of the IN port for this case
  M <0|1> <addr> <byte>    initial byte in ME0 or ME1 (also expected, unless an X line follows)
  X <0|1> <addr> <byte>    expected byte
  Z                        end of the case
"""

import os
import sys

# Bit position and width of each register in the REG / DIR vector.
REGISTERS = {
    'A': (0, 8), 'T': (8, 5), 'S': (16, 16), 'PC': (32, 16),
    'X': (48, 16), 'Y': (64, 16), 'U': (80, 16), 'V': (96, 16),
    'TM': (112, 9), 'PU': (121, 1), 'PV': (122, 1), 'DISP': (123, 1),
    'HALT': (124, 1), 'IR': (13, 3),
}
FLAGS = {'T.C': 0, 'T.IE': 1, 'T.Z': 2, 'T.V': 3, 'T.H': 4}
# Registers the core does not expose yet. IN is an input port: it is not part
# of the state vector and is set per case with an 'N' record instead.
NOT_IN_CORE = set()


class LhtError(Exception):
    pass


def parse_hex(text, bits, what):
    try:
        value = int(text, 16)
    except ValueError:
        raise LhtError(f"bad hexadecimal value '{text}' for {what}")
    if value >> bits:
        raise LhtError(f"value {text} does not fit in {what}")
    return value


class Case:
    def __init__(self, name):
        self.name = name
        self.xfail = False
        self.skip = None
        self.steps = 1
        self.stepped = False
        self.state = 0
        self.expected = None
        self.mem = [{}, {}]
        self.expected_mem = [{}, {}]
        self.inport = 0xFF  # the model reads FF when nothing drives the IN port
        self.cycles = 0

    def assign(self, vector, name, text):
        if name == 'IN':
            self.inport = parse_hex(text, 8, name)
            return vector
        if name in REGISTERS:
            pos, width = REGISTERS[name]
            value = parse_hex(text, width, name)
            mask = ((1 << width) - 1) << pos
            return (vector & ~mask) | (value << pos)
        if name in FLAGS:
            bit = REGISTERS['T'][0] + FLAGS[name]
            return (vector & ~(1 << bit)) | (parse_hex(text, 1, name) << bit)
        if name in NOT_IN_CORE:
            self.skip = self.skip or f"register {name} is not in the core yet"
            return vector
        raise LhtError(f"unknown register or flag '{name}'")


def parse_mem(args, image):
    if ':' not in args:
        raise LhtError("expected 'ADDR: BYTE ...'")
    addr_text, data = args.split(':', 1)
    addr = parse_hex(addr_text.strip(), 16, 'address')
    data = data.split()
    if not data:
        raise LhtError("no bytes after the address")
    for byte in data:
        if addr > 0xFFFF:
            raise LhtError("memory data runs past FFFF")
        image[addr] = parse_hex(byte, 8, 'byte')
        addr += 1


def parse_assignments(case, vector, args, allow_cycles):
    if not args:
        raise LhtError("nothing to assign")
    for token in args.split():
        if '=' not in token:
            raise LhtError(f"expected NAME=VALUE, got '{token}'")
        name, value = token.split('=', 1)
        if allow_cycles and name == 'cycles':
            if value.isdigit():
                case.cycles = int(value)
            continue
        if allow_cycles and name == 'IN':
            raise LhtError("IN is an input port and cannot be an expected value")
        vector = case.assign(vector, name, value)
    return vector


def parse_file(path):
    cases = []
    case = None
    with open(path) as f:
        for number, line in enumerate(f, 1):
            line = line.split('#', 1)[0].strip()
            if not line:
                continue
            word, _, args = line.partition(' ')
            args = args.strip()
            try:
                if word == 'test':
                    if case:
                        raise LhtError(f"'test' inside test '{case.name}': missing 'end'")
                    if not args:
                        raise LhtError("missing test name")
                    case = Case(args)
                    continue
                if case is None:
                    raise LhtError(f"'{word}' outside a test")
                if word == 'end':
                    if not case.stepped:
                        raise LhtError(f"test '{case.name}' has no 'step' line")
                    cases.append(case)
                    case = None
                elif word == 'xfail':
                    if not args:
                        raise LhtError("'xfail' needs a reason")
                    case.xfail = True
                elif word == 'step':
                    if case.stepped:
                        raise LhtError("only one 'step' line per test")
                    if args:
                        if not args.isdigit() or int(args) < 1:
                            raise LhtError(f"bad step count '{args}'")
                        case.steps = int(args)
                    case.stepped = True
                    case.expected = case.state
                elif word in ('reg', 'mem', 'mem1'):
                    if case.stepped:
                        raise LhtError(f"'{word}' after 'step': use 'expect {word} ...'")
                    if word == 'reg':
                        case.state = parse_assignments(case, case.state, args, False)
                    else:
                        parse_mem(args, case.mem[word == 'mem1'])
                elif word == 'expect':
                    if not case.stepped:
                        raise LhtError("'expect' before 'step'")
                    what, _, rest = args.partition(' ')
                    if what in ('mem', 'mem1'):
                        parse_mem(rest, case.expected_mem[what == 'mem1'])
                    else:
                        case.expected = parse_assignments(case, case.expected, args, True)
                else:
                    raise LhtError(f"unknown directive '{word}'")
            except LhtError as e:
                sys.exit(f"{path}:{number}: error: {e}")
    if case:
        sys.exit(f"{path}: error: test '{case.name}' has no 'end'")
    return cases


def write_stim(cases, out):
    for c in cases:
        out.write(f"T {c.name}\n")
        if c.skip:
            out.write(f"K {c.skip}\n")
        if c.xfail:
            out.write("F\n")
        out.write(f"I {c.state:032X}\n")
        out.write(f"E {c.expected:032X}\n")
        out.write(f"S {c.steps}\n")
        out.write(f"N {c.inport:02X}\n")
        for me in (0, 1):
            for addr, byte in sorted(c.mem[me].items()):
                out.write(f"M {me} {addr:04X} {byte:02X}\n")
            for addr, byte in sorted(c.expected_mem[me].items()):
                out.write(f"X {me} {addr:04X} {byte:02X}\n")
        out.write("Z\n")


def load_xfail(path, key):
    """Reasons for the cases of the file KEY ('cases/timer') that fail on the chip."""
    reasons = {}
    with open(path) as f:
        for number, line in enumerate(f, 1):
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            parts = line.split(None, 2)
            if len(parts) != 3:
                sys.exit(f"{path}:{number}: error: expected 'FILE TEST REASON'")
            if parts[0] == key:
                reasons[parts[1]] = parts[2]
    return reasons


def main():
    args = sys.argv[1:]
    xfail_list = None
    if len(args) == 4 and args[2] == '--xfail':
        xfail_list = args[3]
        args = args[:2]
    if len(args) != 2:
        sys.exit("usage: lht2stim.py <input.lht> <output.stim> [--xfail LIST]")
    cases = parse_file(args[0])
    if xfail_list:
        # key: the last directory and the file name, e.g. cases/timer
        parts = os.path.normpath(args[0]).split(os.sep)
        key = parts[-2] + '/' + os.path.splitext(parts[-1])[0]
        reasons = load_xfail(xfail_list, key)
        known = {c.name for c in cases}
        for name in reasons:
            if name not in known:
                sys.exit(f"{xfail_list}: error: no test '{name}' in {key}")
        for c in cases:
            if c.name in reasons and not c.xfail:
                c.xfail = True
    with open(args[1], 'w') as out:
        write_stim(cases, out)
    print(f"{args[0]}: {len(cases)} cases -> {args[1]}")


if __name__ == '__main__':
    main()
