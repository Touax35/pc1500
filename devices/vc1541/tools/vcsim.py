#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""vcsim.py: the sequencer vc_seq.vhd in Python, for tests of the microprogram.

Seq runs the instructions. The caller gives the ports: inp(port) and out(port, value).
As a program:  vcsim.py FILE.uc N    prints pc A P Q C Z N for the first N instructions (for the
comparison with the RTL, tools/test.sh seq)."""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vcasm


class Seq:
    def __init__(self, words, inp=lambda p: 0, out=lambda p, v: None):
        self.rom = words + [0x4000] * (-len(words) % 1024)
        self.ram, self.buf = bytearray(4096), bytearray(512)
        self.inp, self.out = inp, out
        self.drv = 0
        self.reset()

    def reset(self):
        self.pc = self.a = self.p = self.q = self.c = self.z = self.n = 0
        self.stack, self.depth, self.count = [], 0, 0

    def loc(self, x):
        x &= 0x1FFF
        if x & 0x1000:
            return self.buf, x & 511
        return self.ram, x & 0x7FF | (0 if x & 0x800 else self.drv << 11)

    def direct(self, d):
        return self.loc(0xF00 + d if d < 128 else 0x600 + d - 128)

    def step(self):
        ir = self.rom[self.pc % len(self.rom)]
        self.pc = self.pc + 1 & 0x1FFF
        self.count += 1
        t, d = ir >> 13, ir & 255
        if t < 2:
            f, m = ir >> 10 & 15, ir >> 8 & 3
            if m:
                mem, i = self.direct(d) if m == 1 else self.loc((self.p if m == 2 else self.q) + d)
                v = mem[i]
            else:
                v = d
            a = self.a
            if f == 0:
                a = v
            elif f == 1 or f == 2:
                a += v + (self.c if f == 2 else 0)
                self.c, a = a >> 8, a & 255
            elif f in (3, 4, 5):
                a += (v ^ 255) + (self.c if f == 4 else 1)
                self.c, a = a >> 8, a & 255
            elif f == 6 or f == 9:
                a &= v
            elif f == 7:
                a |= v
            elif f == 8:
                a ^= v
            elif f < 14:
                if f == 10:
                    mem[i] = a
                elif f == 11:
                    mem[i] = 0
                else:
                    v = v + (1 if f == 12 else 255) & 255
                    mem[i] = v
                    self.z, self.n = int(v == 0), v >> 7
                return
            else:
                raise RuntimeError(f"operation {ir:04X} at {self.pc - 1:04X}")
            self.z, self.n = int(a == 0), a >> 7
            if f != 5 and f != 9:
                self.a = a
        elif t == 6:
            k = ir >> 11 & 3
            if (self.z, self.c, self.n, self.n)[k] != (ir >> 10 & 1):
                self.pc = self.pc + (ir & 1023 ^ 512) - 512 & 0x1FFF
        elif t == 3:
            self.p = ir & 0x1FFF
        elif t == 4:
            self.pc = ir & 0x1FFF
        elif t == 5:
            self.stack.append(self.pc)
            self.depth = max(self.depth, len(self.stack))
            if len(self.stack) > 16:
                raise RuntimeError(f"stack at {self.pc - 1:04X}")
            self.pc = ir & 0x1FFF
        else:
            self.misc(ir >> 8 & 31, d)

    def misc(self, s, d):
        a = None
        sd = d - 256 if d > 127 else d
        if s == 0:
            self.pc = self.stack.pop()
        elif s == 1:
            self.p = self.p + sd & 0x1FFF
        elif s == 2:
            self.q = self.q + sd & 0x1FFF
        elif s <= 6:
            m, i = self.direct(d)
            j = i | 1
            if s == 3:
                self.p = m[i] | (m[j] & 31) << 8
            elif s == 4:
                self.q = m[i] | (m[j] & 31) << 8
            else:
                v = self.p if s == 5 else self.q
                m[i], m[j] = v & 255, v >> 8
        elif s == 7:
            self.p = (d & 31) << 8 | self.a
        elif s == 8:
            self.q = (d & 31) << 8 | self.a
        elif s == 9:
            self.q = self.p
        elif s == 10:
            self.p, self.q = self.q, self.p
        elif s == 11:
            a = self.rom[self.p % len(self.rom)] & 255
            self.p = self.p + 1 & 0x1FFF
        elif s == 12:
            self.pc = self.p
        elif s == 13:
            self.p = self.rom[self.p % len(self.rom)] & 0x1FFF
        elif s == 14:
            a = self.a << 1 | self.c
            self.c, a = a >> 8, a & 255
        elif s == 15:
            a, self.c = self.a >> 1 | self.c << 7, self.a & 1
        elif s == 16:
            self.c, a = self.a >> 7, self.a << 1 & 255
        elif s == 17:
            a, self.c = self.a >> 1, self.a & 1
        elif s == 18:
            a = self.a << 4 & 255 | self.a >> 4
        elif s == 19:
            a = self.inp(d & 15)
        elif s == 20:
            self.out(d & 15, self.a)
        elif s == 21 or s == 22:
            self.c = 22 - s
        elif s == 23:
            a = self.p & 255
        elif s == 24:
            a = self.q & 255
        elif s == 25:
            self.p = self.p + self.a & 0x1FFF
        elif s == 26:
            self.q = self.q + self.a & 0x1FFF
        elif s == 27:
            self.stack.clear()
        else:
            raise RuntimeError(f"operation {s} at {self.pc - 1:04X}")
        if a is not None:
            self.a, self.z, self.n = a, int(a == 0), a >> 7


if __name__ == "__main__":
    words, *_ = vcasm.assemble(open(sys.argv[1]).read(), sys.argv[1])
    s = Seq(words)
    regs = [0] * 16

    def out(p, v):
        regs[p] = v
        if p == 7:
            s.drv = v & 1
    s.inp, s.out = lambda p: regs[p] ^ 0x5A, out
    for _ in range(int(sys.argv[2])):
        print(f"{s.pc} {s.a} {s.p} {s.q} {s.c}{s.z}{s.n}")
        s.step()
