#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""vcasm.py: assembler for the sequencer vc_seq.vhd.

  vcasm.py FILE.uc --vhdl OUT.vhd [--list OUT.lst]

Line:  label:  OP operand   ; comment       .label is local to the last normal label.
                                          Other places call it label.label
Data:  NAME = expression    .word e,e       .text "..." (one character for each word)
Operands of LD ADD ADC SUB SBC CMP AND OR XOR TST ST STZ INC DEC:
  #e constant    e direct address    (P+e) (Q+e) (P) (Q) memory at a pointer
Direct addresses 00H to 7FH are common, 80H to FFH belong to the selected drive.
Expressions are Python: 0x10, 'A', lo(x), hi(x), labels.
"""
import argparse, re, sys

FN = {n: i for i, n in enumerate("LD ADD ADC SUB SBC CMP AND OR XOR TST ST STZ INC DEC".split())}
MISC = {n: i for i, n in enumerate(("RET ADDP ADDQ LPD LQD SPD SQD PHA QHA PTQ XPQ LPM JPP LWP ROL ROR SHL SHR SWP IN OUT "
                                    "SEC CLC TPA TQA PAX QAX SP0").split())}
NOARG = set("RET PTQ XPQ LPM JPP LWP ROL ROR SHL SHR SWP SEC CLC TPA TQA PAX QAX SP0".split())
LONG = {"LP": 3, "JMP": 4, "CALL": 5}
CC = {n: i for i, n in enumerate("BEQ BNE BCS BCC BMI BPL".split())}
SIZE = 8192


class Err(Exception):
    pass


def split(t):
    """Removes the comment and splits off the label."""
    out, q = "", None
    for ch in t:
        if q:
            q = None if ch == q else q
        elif ch in "\"'":
            q = ch
        elif ch == ";":
            break
        out += ch
    m = re.match(r"\s*([.A-Za-z_][\w.]*):(?!=)\s*(.*)$", out)
    return (m[1], m[2].strip()) if m else (None, out.strip())


def assemble(text, name="?"):
    """Returns (words, symbols, listing lines, address -> source line number)."""
    src, scope = [], ""
    for no, l in enumerate(text.split("\n"), 1):
        lab, body = split(l)
        if lab and lab[0] == ".":
            lab = scope + lab
        elif lab and "." not in lab:
            scope = lab
        src.append((no, scope, lab, body, l))
    sym, far = {}, set()
    env = {"lo": lambda x: x & 255, "hi": lambda x: x >> 8, "__builtins__": {}}

    def ev(e, sc, last):
        e = re.sub(r"'(.)'", lambda m: str(ord(m[1])), e.strip())
        def rep(m):
            k = sc + m[0] if m[0][0] == "." else m[0]
            if k in ("lo", "hi"):
                return k
            if k not in sym:
                if last:
                    raise Err(f"unknown name {k}")
                return "0"
            return str(sym[k])
        try:
            return int(eval(re.sub(r"(?<![\w.])\.?[A-Za-z_][\w.]*", rep, e), env))
        except (SyntaxError, TypeError, ValueError, ZeroDivisionError) as x:
            raise Err(f"bad expression {e!r}: {x}")

    for turn in range(40):
        old, words, lst, lines = dict(sym), [], [], {}
        last = turn > 0 and old == prev and not grown
        grown = False
        for no, sc, lab, body, raw in src:
            try:
                pc = len(words)
                m = re.match(r"([A-Za-z_]\w*)\s*=\s*(.+)$", body)
                if m:
                    sym[m[1]] = ev(m[2], sc, last)
                    lst.append(f"{'':11}{raw}")
                    continue
                if lab:
                    if last and sym.get(lab) != pc:
                        raise Err(f"label {lab} is defined twice")
                    sym[lab] = pc
                if body:
                    op, _, arg = body.partition(" ")
                    op, arg = op.upper(), arg.strip()
                    lines[pc] = no
                    if op == ".WORD":
                        words += [ev(x, sc, last) & 0xFFFF for x in arg.split(",")]
                    elif op == ".TEXT":
                        words += [ord(c) for c in arg[1:-1]]
                    elif op in FN:
                        m = re.fullmatch(r"\(([PQ])(?:\+(.+))?\)", arg)
                        if arg[:1] == "#":
                            mode, v = 0, ev(arg[1:], sc, last)
                            if not -128 <= v <= 255 or FN[op] >= 10:
                                raise Err("constant")
                        elif m:
                            mode, v = 2 + (m[1] == "Q"), ev(m[2] or "0", sc, last)
                        else:
                            mode, v = 1, ev(arg, sc, last)
                        if mode and not 0 <= v <= 255:
                            raise Err(f"address {v} is not 0 to 255")
                        words.append(FN[op] << 10 | mode << 8 | v & 255)
                    elif op in MISC:
                        if (op in NOARG) != (arg == ""):
                            raise Err("operand")
                        v = ev(arg.lstrip("#"), sc, last) if arg else 0
                        if not -128 <= v <= 255 or (op in ("ADDP", "ADDQ") and v > 127):
                            raise Err(f"operand {v}")
                        words.append(2 << 13 | MISC[op] << 8 | v & 255)
                    elif op in LONG:
                        v = ev(arg.lstrip("#"), sc, last)
                        if not 0 <= v < SIZE:
                            raise Err(f"address {v}")
                        words.append(LONG[op] << 13 | v)
                    elif op in CC:
                        v = ev(arg, sc, last)
                        d = v - (pc + 1)
                        if turn and no not in far and not -512 <= d <= 511:
                            far.add(no)                  # too far: the opposite branch over a JMP
                            grown = True
                        if no in far:
                            words += [6 << 13 | (CC[op] ^ 1) << 10 | 1, 4 << 13 | v]
                        else:
                            words.append(6 << 13 | CC[op] << 10 | d & 1023)
                    else:
                        raise Err(f"unknown operation {op}")
                w = " ".join(f"{x:04X}" for x in words[pc:pc + 1])
                lst.append(f"{pc:04X} {w:4}  {raw}" if len(words) > pc else f"{'':11}{raw}")
            except Err as e:
                raise SystemExit(f"{name}:{no}: {e}: {raw.strip()}")
        prev = old
        if last:
            break
    else:
        raise SystemExit(f"{name}: the labels do not settle")
    if len(words) > SIZE:
        raise SystemExit(f"{name}: {len(words)} words, the limit is {SIZE}")
    return words, sym, lst, lines


def vhdl(words, src):
    n = 1024
    while n < len(words):
        n += 1024
    o = [f"-- Made by tools/vcasm.py from {src}: {len(words)} words. Do not change or commit this file.",
         "library ieee; use ieee.std_logic_1164.all;", "package vc_ucode_pkg is",
         "    type ucode_t is array (natural range <>) of std_logic_vector(15 downto 0);",
         f"    constant UCODE : ucode_t(0 to {n - 1}) := ("]
    for i in range(0, len(words), 12):
        o.append("        " + " ".join(f'x"{w:04X}",' for w in words[i:i + 12]))
    return "\n".join(o + ['        others => x"4000");', "end package;", ""])


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("src")
    p.add_argument("--vhdl")
    p.add_argument("--list")
    a = p.parse_args()
    w, s, l, _ = assemble(open(a.src).read(), a.src)
    if a.vhdl:
        open(a.vhdl, "w").write(vhdl(w, a.src.split("/")[-1]))
    if a.list:
        open(a.list, "w").write("\n".join(l) + "\n")
    print(f"{a.src.split('/')[-1]}: {len(w)} words", file=sys.stderr)
