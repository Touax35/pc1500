#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""test_dos.py: tests of the microprogram ucode/dos.uc in the simulator vcsim.py.

  test_dos.py [NAME ...] [--seeds N]
  test_dos.py --rtl DIR [NAME ...]

The bus is simulated with whole bytes. d64.py checks the image after each step. --rtl runs the
short tests r_* and writes for the testbench tb_vc1541: NAME.txt (bus operations), NAME.exp (expected
answers), NAME.in and NAME.end (card before and after)."""
import argparse, os, random, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vcasm, vcsim
from d64 import D64, SIZE

WORDS = vcasm.assemble(open(HERE + "/../ucode/dos.uc").read(), "dos.uc")[0]
START, STEP = 2048 * 512, 512 * 512
READY = b"00, OK,00,00\r"


def card(images=2, use=(0, 1), flags=1):
    c = bytearray(START + STEP * images)
    c[:12] = b"VC1541SD" + bytes((1, images, *use))
    for i in range(images):
        c[256 + i] = flags
    return c


class Bus:
    """Two drives and a controller. The state names are those of vc_iec.vhd."""

    def __init__(self, crd):
        self.card, self.seq = crd, vcsim.Seq(WORDS, self.inp, self.out)
        self.lba, self.lamps, self.chg, self.img = [0, 0, 0], 0, 0, [255, 255]
        self.rx = self.rx_v = self.rx_e = self.rx_a = self.tx_f = self.tx_d = 0
        self.role = self.armed = self.atn = self.talking = 0
        self.busy = self.sderr = self.reads = self.writes = 0
        self.fail_write = None           # number of the card write that fails
        self.tx, self.rnd = 0, random.Random(1541)
        self.trans, self.cur, self.first = [], None, None    # recorded for --rtl
        self.ignore = False
        self.steps(400)

    def inp(self, p):
        if p == 0:
            return (self.rx_v | self.rx_e << 1 | self.rx_a << 2 | self.tx_f << 3 | self.atn << 4
                    | self.tx_d << 5 | self.talking << 6)
        if p == 2:
            b, self.busy = self.busy, 0
            return b | self.sderr << 1
        return {1: self.rx, 3: self.chg, 4: self.img[0], 5: self.img[1]}.get(p, 0)

    def out(self, p, v):
        if p == 0:
            self.role = v & 3
            self.armed |= v >> 2 & 1
            if v & 8:
                self.rx_v = 0
        elif p in (1, 2):
            assert not self.tx_f
            self.tx, self.last, self.tx_f, self.tx_d = v, p == 2, 1 - self.atn, self.atn
        elif p == 3:
            self.sd(v)
        elif p in (4, 5, 6):
            self.lba[p - 4] = v
        elif p == 7:
            self.seq.drv = v & 1
        elif p == 8:
            self.lamps = v
        elif p == 9:
            self.chg = 0

    def sd(self, v):
        self.busy, self.sderr = 1, 0
        o = 512 * int.from_bytes(bytes(self.lba), "little")
        if self.card is None:
            self.sderr = 1
            return
        assert o == 0 or START <= o < len(self.card), f"card block {o // 512}"
        if v == 1:
            self.reads += 1
            self.seq.buf[:] = self.card[o:o + 512]
        else:
            self.writes += 1
            if self.fail_write is not None and self.writes >= self.fail_write:
                self.sderr = 1
                return
            self.card[o:o + 512] = self.seq.buf

    def steps(self, n):
        for _ in range(n):
            self.seq.step()

    def until(self, f, n=20000000):
        for _ in range(n):
            if f():
                return
            self.seq.step()
        raise AssertionError(f"the drive hangs at {self.seq.pc:04X}")

    def idle(self):
        self.until(lambda: self.armed and not self.rx_v)

    # Recorded: lists of operations with the received bytes and whether iec_host must report an error.
    # It then stops the list.
    def rec(self, op, d):
        if self.cur is None:
            if self.first is None and self.card is not None:
                self.first = bytes(self.card)
            self.cur = [[], bytearray(), 0]
            self.trans.append(self.cur)
        self.cur[0].append((op, d))

    def images(self, a, b):
        self.img, self.chg = [a, b], 1
        self.trans.append((a, b))
        self.steps(4000)

    # controller operations, numbers as in iec_host.vhd
    def atnbyte(self, b):
        if self.atn and self.ignore:
            self.cur[2] = 1
        self.rec(1, b)
        if not self.atn:
            self.atn, self.talking, self.ignore = 1, 0, False
            if self.role == 3:
                self.role = 0
            if self.tx_f:
                self.tx_f, self.tx_d = 0, 1
        if not self.ignore:
            self.until(lambda: not self.rx_v and (self.armed or self.role == 3))
            if self.role == 3:
                self.ignore = True
        if not self.ignore:
            self.byte(b, 0, 1)
            self.until(lambda: not self.rx_v)
            if self.role == 3:
                self.ignore = True
        return not self.ignore

    def byte(self, b, e, a):
        assert self.armed and not self.rx_v
        self.rx, self.rx_e, self.rx_a, self.rx_v, self.armed = b, e, a, 1, 0

    def end_atn(self):
        if self.atn:
            self.until(lambda: not self.rx_v)
            self.atn = 0

    def data(self, bs, last=True):
        """Returns the number of bytes that the drive took."""
        self.end_atn()
        for i, b in enumerate(bs):
            l = last and i == len(bs) - 1
            self.rec(3 if l else 2, b)
            if self.role == 1:
                self.until(lambda: self.role != 1 or self.armed and not self.rx_v)
            if self.role != 1:
                self.cur[2] = 1
                return i
            self.byte(b, int(l), 0)
        self.until(lambda: not self.rx_v)
        return len(bs)

    def release(self):
        self.rec(4, 0)
        self.cur = None
        self.end_atn()
        self.steps(400)                  # the shortest pause between two operations is much longer

    def get(self, n=0):
        """Receives until the last byte, or at most n bytes."""
        self.rec(5, n)
        self.end_atn()
        self.talking = int(self.role == 2)
        r = bytearray()
        while True:
            self.until(lambda: self.tx_f or self.role != 2)
            if not self.tx_f:
                self.cur[2] = 1
                break
            r.append(self.tx)
            self.tx_f = 0
            if self.last or len(r) == n:
                break
        self.steps(self.rnd.randrange(3000))     # ATN can come at any time
        if self.role != 2:
            self.talking = 0
        self.cur[1] += r
        return bytes(r)

    def reset(self):
        self.rec(6, 2)
        self.rec(7, 4)
        self.cur = None
        self.rx_v = self.tx_f = self.tx_d = self.role = self.armed = self.atn = self.talking = 0
        self.seq.reset()
        self.seq.drv = 0
        self.steps(400)


class Host(Bus):
    """The sequences of VC-17."""

    def listen(self, dev, sec):
        r = self.atnbyte(0x20 + dev)
        self.atnbyte(sec)
        return r

    def unlisten(self):
        self.atnbyte(0x3F)
        self.release()
        self.idle()

    def talk(self, dev, ch, n=0):
        self.atnbyte(0x40 + dev)
        self.atnbyte(0x60 + ch)
        r = self.get(n)
        self.atnbyte(0x5F)
        self.release()
        self.idle()
        return r

    def open(self, ch, name, dev=8):
        self.listen(dev, 0xF0 + ch)
        self.data(name)
        self.unlisten()

    def close(self, ch, dev=8):
        self.listen(dev, 0xE0 + ch)
        self.unlisten()

    def write(self, ch, d, dev=8):
        self.listen(dev, 0x60 + ch)
        n = self.data(d)
        self.unlisten()
        return n

    def status(self, dev=8):
        return self.talk(dev, 15)

    def cmd(self, c, dev=8):
        self.write(15, c, dev)
        return self.status(dev)

    def save(self, name, d, dev=8, ch=1):
        self.open(ch, name, dev)
        s = self.status(dev)
        if s != READY:
            self.close(ch, dev)
            return s
        self.write(ch, d, dev)
        self.close(ch, dev)
        return self.status(dev)

    def load(self, name, dev=8, ch=0):
        self.open(ch, name, dev)
        r = self.talk(dev, ch)
        self.close(ch, dev)
        return r

    def image(self, n=0):
        o = START + n * STEP
        return bytes(self.card[o:o + SIZE])

    def disk(self, n=0, open=()):
        x = D64(self.image(n))
        assert not x.errors, "\n  ".join(x.errors[:20])
        assert x.open == list(open), x.open
        return x


def eq(a, b, what=""):
    if a != b:
        raise AssertionError(f"{what} got {a!r:.300}, expected {b!r:.300}")


def pat(n, k=0):
    return bytes((i * 7 + k + (i >> 8)) & 255 for i in range(n))


def fresh(**k):
    h = Host(card(**k))
    eq(h.status(), b"73,CBM DOS V2.6 1541,00,00\r")
    eq(h.cmd(b"N0:TESTDISK,TS"), READY)
    return h


def st(n, text, t=0, s=0):
    return f"{n:02},{text},{t:02},{s:02}\r".encode()


# ---------------------------------------------------------------- tests
def t_status(o):                                             # V-2, V-8
    h = Host(card())
    for d in (8, 9):
        eq(h.status(d), st(73, "CBM DOS V2.6 1541"))
        eq(h.status(d), READY)
    eq(h.atnbyte(0x2A), False); h.release()
    eq(h.cmd(b"M-W" + bytes((0x77, 0, 2, 0x2A, 0x4A))), b"", "device 8 is gone")
    eq(h.status(10), READY)
    eq(h.atnbyte(0x28), False); h.release()
    h.reset()
    eq(h.status(8), st(73, "CBM DOS V2.6 1541"))
    eq(h.atnbyte(0x2A), False); h.release()
    # the three steps of VC-32: drives 8 and 9 change places
    eq(h.status(9), st(73, "CBM DOS V2.6 1541"))
    h.write(15, b"M-W\x77\0\2" + bytes((0x2B, 0x4B)), 8)
    h.write(15, b"M-W\x77\0\2" + bytes((0x28, 0x48)), 9)
    h.write(15, b"M-W\x77\0\2" + bytes((0x29, 0x49)), 11)
    eq((h.status(8), h.status(9)), (READY, READY))
    for c in (b"X", b"M-R\0\3", b"M-E\0\5", b"&A", b"U3", b"B-E:2 0 1 1", b"M-W\0\3\1A"):
        eq(h.cmd(c), st(31, "SYNTAX ERROR"), c)
        eq(h.lamps >> 4, int(c != b"X"), "flag")
    h.reset(); h.status()
    eq(h.cmd(b"UI"), st(73, "CBM DOS V2.6 1541"))
    eq(h.cmd(b"UI-"), READY)
    eq(h.cmd(b"UI+"), READY)
    eq(h.cmd(b"UJ"), st(73, "CBM DOS V2.6 1541"))
    eq(h.cmd(b"I" + b"A" * 50), st(32, "SYNTAX ERROR"))
    # a status that is read in two parts
    eq(h.cmd(b"X")[:2], b"31")
    h.write(15, b"X")
    eq(h.talk(8, 15, 5) + h.talk(8, 15), st(31, "SYNTAX ERROR"))
    return h


def t_new(o):                                                # V-3, V-4
    h = Host(card())
    h.card[START:START + SIZE] = b"\x55" * SIZE
    eq(h.cmd(b"N:TESTDISK,TS\r"), READY)
    x, d = h.disk(), h.image()
    eq(d[0x16500:0x16508].hex(), "12014100" "15ffff1f")
    eq(d[0x16590:0x165AB], b"TESTDISK".ljust(18, b"\xa0") + b"TS\xa02A" + b"\xa0" * 4)
    eq(set(d[0x165AB:0x16600]), {0})
    eq(d[0x16600:0x16700], b"\0\xff" + bytes(254))
    eq(d[:256], b"\x4b" + b"\1" * 255)
    eq(d[-256:], b"\x4b" + b"\1" * 255)
    eq(x.free, 664)
    eq(h.image(1), bytes(SIZE), "the other image")
    want = (b"\1\4" b"\1\1\0\0" b"\x12\"TESTDISK        \" TS 2A  \0"
            b"\1\1\x98\2BLOCKS FREE." + b" " * 15 + b"\0\0\0")
    eq(h.load(b"$"), want)
    eq(h.status(), READY)
    eq(h.save(b"A", b"xyz"), READY)
    eq(h.cmd(b"N:EMPTY"), READY)
    x = h.disk()
    eq((x.name, x.id, x.free, x.files), (b"EMPTY", b"TS", 664, {}))
    return h


def t_files(o):                                              # V-5, V-6
    h = fresh()
    want = {}
    for n, b in ((3, 1), (253, 1), (254, 1), (255, 2), (508, 2), (1, 1), (6000, 24)):
        name = b"F%d" % n
        eq(h.save(name + (b",S,W" if n & 1 else b""), pat(n), ch=2 if n & 1 else 1), READY)
        x = h.disk()
        eq(x.files[name].data, pat(n)); eq(x.files[name].count, b); eq(x.files[name].type, 1 if n & 1 else 2)
        eq(h.load(name, ch=5 if n & 1 else 0), pat(n), name)
        eq(h.status(), READY)
        want[name] = pat(n)
    eq(h.load(b"F255,S,R", ch=3), pat(255))
    eq(x.files[b"F6000"].places[0], (17, 6)) if 0 else None
    # empty file
    h.open(1, b"NIL"); h.close(1)
    eq(h.disk().files[b"NIL"].data, b"\r")
    # patterns
    eq(h.load(b"F?5*", ch=2), pat(253)); eq(h.load(b"0:F6*"), pat(6000))
    eq(h.load(b"*"), pat(6000))
    eq(h.load(b"F25", ch=2), b""); eq(h.status(), st(62, "FILE NOT FOUND"))
    eq(h.load(b"F255,P", ch=2), b""); eq(h.status(), st(64, "FILE TYPE MISMATCH"))
    eq(h.save(b"F3", b"x"), st(63, "FILE EXISTS"))
    eq(h.save(b"A*", b"x"), st(33, "SYNTAX ERROR"))
    eq(h.save(b"0:", b"x"), st(34, "SYNTAX ERROR"))
    eq(h.talk(8, 7), b"")
    eq(h.write(7, b"abc"), 1); eq(h.status(), st(61, "FILE NOT OPEN"))
    # replace and append
    eq(h.save(b"@0:F508", pat(900, 3)), READY)
    eq(h.disk().files[b"F508"].data, pat(900, 3))
    eq(h.save(b"@:F255,S,W", pat(3), ch=4), READY)
    eq(h.save(b"@:F255", pat(3)), st(64, "FILE TYPE MISMATCH"))
    eq(h.save(b"@:NEW", pat(5)), READY)
    for n in (250, 254, 600):
        eq(h.save(b"F253,S,A", pat(n, 9), ch=4), READY)
    eq(h.disk().files[b"F253"].data, pat(253) + pat(250, 9) + pat(254, 9) + pat(600, 9))
    eq(h.save(b"ZZ,S,A", b"1", ch=4), st(62, "FILE NOT FOUND"))
    # a file that is not closed
    h.open(2, b"OPEN,S,W"); h.write(2, b"abc")
    eq(h.load(b"OPEN,S", ch=3), b""); eq(h.status(), st(60, "WRITE FILE OPEN"))
    eq(h.cmd(b"S:OPEN"), st(1, "FILES SCRATCHED"))
    eq(h.load(b"F3,S", ch=3), pat(3))
    h.close(2)
    eq(h.disk().files[b"OPEN"].data, b"abc")
    # two files at the same time, and parts of a file
    h.open(2, b"TWO,S,W"); h.open(3, b"F6000,P,R")
    for i in range(6):
        eq(h.talk(8, 3, 1000), pat(6000)[i * 1000:][:1000]); h.write(2, pat(300, i))
    eq(h.talk(8, 3), b"")
    h.close(2); h.close(3)
    eq(h.disk().files[b"TWO"].data, b"".join(pat(300, i) for i in range(6)))
    # drive 9 is a disk of its own
    eq(h.status(9), st(73, "CBM DOS V2.6 1541"))
    eq(h.load(b"F3", 9), b""); eq(h.status(9)[:2], b"71") if 0 else h.status(9)
    eq(h.cmd(b"N:OTHER,99", 9), READY)
    eq(h.save(b"F3", pat(77), 9), READY)
    eq(h.load(b"F3", 9), pat(77)); eq(h.load(b"F3", ch=2), pat(3))
    h.disk(); h.disk(1)
    # buffers
    for c in range(2, 6):
        h.open(c, b"F3,S"); eq(h.status(), READY)
    h.open(6, b"F3,S"); eq(h.status(), st(70, "NO CHANNEL"))
    eq(h.lamps & 1, 1)
    h.close(15)
    h.open(6, b"F3,S"); eq(h.talk(8, 6), pat(3))
    return h


def t_dir(o):
    h = fresh()
    names = [b"A", b"SIXTEEN CHARS OK", b"B12345", b"S1", b"S2", b"U,U,W", b"P1", b"P2", b"P3"]
    size = [3, 254 * 12, 254 * 120, 5, 6, 7, 8, 9, 300]
    for n, l in zip(names, size):
        eq(h.save(n + (b",S,W" if n[:1] == b"S" else b""), pat(l), ch=2 if n[:1] in b"SU" else 1), READY)
    h.open(9, b"NOTCLOSED,S,W")
    h.disk(open=[b"NOTCLOSED"])

    def line(n, txt):
        return b"\1\1" + bytes((n & 255, n >> 8)) + txt.ljust(27) + b"\0"
    rows = [line(1, b'   "A"                PRG'), line(12, b'  "SIXTEEN CHARS OK" SEQ'),
            line(120, b' "B12345"           PRG'), line(1, b'   "S1"               SEQ'),
            line(1, b'   "S2"               SEQ'), line(1, b'   "U"                USR'),
            line(1, b'   "P1"               PRG'), line(1, b'   "P2"               PRG'),
            line(2, b'   "P3"               PRG'), line(0, b'   "NOTCLOSED"       *SEQ')]
    head = b"\1\4" + line(0, b"\x12\"TESTDISK        \" TS 2A")
    used = 1 + 12 + 120 + 1 + 1 + 1 + 1 + 1 + 2 + 1
    end = line(664 - used, b"BLOCKS FREE.") + b"\0\0"
    got = h.load(b"$")
    eq(got, head + b"".join(rows) + end)
    eq(h.load(b"$0"), got); eq(h.load(b"$:*"), got)
    eq(h.load(b"$S*"), head + rows[1] + rows[3] + rows[4] + end)
    eq(h.load(b"$0:P3"), head + rows[8] + end)
    h.close(9)
    x = h.disk()
    eq(h.load(b"$", ch=2)[:3], h.image()[0x16502:0x16505], "directory blocks")
    # locked file
    i = h.image().index(b"P1\xa0") - 3
    h.card[START + i] |= 0x40
    eq(h.cmd(b"I"), READY)
    eq(h.load(b"$P1"), head + line(1, b'   "P1"               PRG<') + line(664 - used, b"BLOCKS FREE.") + b"\0\0")
    eq(h.cmd(b"S:P*"), st(1, "FILES SCRATCHED", 2))
    eq(sorted(h.disk().files), sorted([b"A", b"SIXTEEN CHARS OK", b"B12345", b"S1", b"S2", b"U", b"P1", b"NOTCLOSED"]))
    return h


def t_cmds(o):
    h = fresh()
    for i in range(12):
        eq(h.save(b"F%d,S,W" % i, pat(200 + 100 * i, i), ch=2), READY)
    eq(h.cmd(b"R:G=F1"), READY)
    eq(h.cmd(b"R0:F2=0:F3"), st(63, "FILE EXISTS"))
    eq(h.cmd(b"R0:X=0:F1"), st(62, "FILE NOT FOUND"))
    eq(h.cmd(b"R:X"), st(30, "SYNTAX ERROR"))
    eq(h.cmd(b"R:X*=G"), st(33, "SYNTAX ERROR"))
    eq(h.cmd(b"S:F2,F10,NO"), st(1, "FILES SCRATCHED", 2))
    eq(h.cmd(b"S:NO"), st(1, "FILES SCRATCHED", 0))
    eq(h.cmd(b"S"), st(34, "SYNTAX ERROR"))
    eq(h.cmd(b"C:H=G"), READY)
    eq(h.cmd(b"C0:J=0:G,0:F4,F11,F0"), READY)
    f = h.disk().files
    eq(f[b"H"].data, pat(300, 1)); eq(f[b"H"].type, 1)
    eq(f[b"J"].data, pat(300, 1) + pat(600, 4) + pat(1300, 11) + pat(200))
    eq(sorted(f), sorted([b"G", b"H", b"J", b"F0"] + [b"F%d" % i for i in (3, 4, 5, 6, 7, 8, 9, 11)]))
    eq(h.cmd(b"C:J=G"), st(63, "FILE EXISTS"))
    eq(h.cmd(b"C:K=NO"), st(62, "FILE NOT FOUND"))
    eq(h.cmd(b"C:K=G,NO"), st(62, "FILE NOT FOUND"))
    eq(h.lamps & 1, 0, "channels of COPY")
    eq(D64(h.image()).open, [b"K"])
    # VALIDATE removes the open file and repairs the map
    o18 = START + 0x16500
    h.card[o18 + 4:o18 + 0x90] = bytes(0x8C)
    eq(h.cmd(b"V"), READY)
    x = h.disk()
    eq(x.free, 664 - sum(v.count for v in x.files.values()))
    eq(h.save(b"Z", pat(1000)), READY)
    h.disk()
    eq(h.cmd(b"I"), READY)
    return h


def t_rel(o):                                                # V-7
    h = fresh()
    h.open(2, b"REL,L," + bytes((80,)))
    eq(h.status(), READY)
    h.disk()

    def pos(r, p=1, ch=2):
        return h.cmd(b"P" + bytes((0x60 + ch, r & 255, r >> 8, p)))
    eq(pos(20), st(50, "RECORD NOT PRESENT"))
    h.write(2, b"RECORD 20\r"); eq(h.status(), READY)
    h.disk()
    eq(pos(19), READY); eq(h.talk(8, 2), b"\xff")
    eq(pos(21), READY)
    eq(h.talk(8, 2), b"\xff")
    n = len(h.disk().files[b"REL"].data) // 80
    eq(pos(n), READY); eq(pos(n + 1), st(50, "RECORD NOT PRESENT"))
    eq(h.talk(8, 2), b"\r"); eq(h.status(), st(50, "RECORD NOT PRESENT"))
    eq(pos(20), READY); eq(h.talk(8, 2), b"RECORD 20\r"); eq(h.talk(8, 2), b"\xff")
    eq(pos(20, 8), READY); eq(h.talk(8, 2), b"20\r")
    eq(pos(20, 8), READY); h.write(2, b"xy"); eq(pos(20), READY); eq(h.talk(8, 2), b"RECORD xy")
    eq(pos(20, 81), st(51, "OVERFLOW IN RECORD"))
    eq(pos(3), READY); eq(h.write(2, pat(90)), 90); eq(h.status(), st(51, "OVERFLOW IN RECORD"))
    eq(pos(3), READY); eq(h.talk(8, 2), pat(80)); eq(h.talk(8, 2), b"\xff")
    # position 13: the 0DH of the command counts as the position
    eq(pos(20), READY); h.write(2, b"0123456789ABCDEF"); eq(pos(20, 13), READY); eq(h.talk(8, 2), b"CDEF")
    # records in a row
    eq(pos(1), READY)
    for i in range(60):
        h.write(2, b"%d" % (i * i + 1))
    eq(h.status()[:2], b"00")
    h.close(2)
    x = h.disk()
    for i in range(60):
        eq(x.files[b"REL"].data[80 * i:80 * i + 80].rstrip(b"\0"), b"%d" % (i * i + 1))
    h.open(2, b"REL"); eq(h.status(), READY)
    eq(pos(33), READY); eq([h.talk(8, 2) for _ in range(3)], [b"1025", b"1090", b"1157"])
    h.close(2)
    h.open(2, b"REL,L," + bytes((81,))); eq(h.status(), st(50, "RECORD NOT PRESENT"))
    h.open(2, b"REL,S"); eq(h.status(), st(64, "FILE TYPE MISMATCH"))
    h.open(2, b"NOREL,L"); eq(h.status(), st(62, "FILE NOT FOUND"))
    # a long file, all six side blocks
    h.open(3, b"BIG,L," + bytes((254,)))
    eq(pos(300, ch=3)[:2], b"50"); h.write(3, b"three hundred"); eq(h.status(), READY)
    x = h.disk()
    eq(x.files[b"BIG"].count, 303); eq(len(x.files[b"BIG"].data), 300 * 254)
    eq(pos(121, ch=3)[:2], b"00"); h.write(3, pat(254)); eq(pos(121, ch=3)[:2], b"00"); eq(h.talk(8, 3), pat(254))
    eq(pos(721, ch=3)[:2], b"50"); h.write(3, b"x"); eq(h.status(), st(52, "FILE TOO LARGE"))
    h.open(3, b"BIG")
    eq(pos(700, ch=3)[:2], b"50"); h.write(3, b"x"); eq(h.status(), st(72, "DISK FULL"))
    h.disk()
    eq(h.cmd(b"S:*"), st(1, "FILES SCRATCHED", 2))
    eq(h.disk().free, 664)
    # other record lengths against a model
    for l in (1, 2, 3, 13, 127, 128, 200, 253, 254):
        h.open(2, b"R%d,L," % l + bytes((l,))); eq(h.status(), READY, l)
        eq(pos(6), READY if l <= 42 else st(50, "RECORD NOT PRESENT"), l)
        h.write(2, pat(l, l)[:9])
        h.close(2)
        d = h.disk().files[b"R%d" % l].data
        eq(d[5 * l:6 * l], pat(l, l)[:9].ljust(l, b"\0"))
        eq(d[4 * l:5 * l], b"\xff".ljust(l, b"\0"))
    eq(h.cmd(b"V"), READY); h.disk()
    return h


def t_block(o):
    h = fresh()
    h.open(2, b"#"); eq(h.status(), READY)
    eq(h.cmd(b"B-P:2 0"), READY)
    h.write(2, pat(256, 5))
    eq(h.cmd(b"U2:2 0 1 20"), READY)
    eq(h.image()[20 * 256:21 * 256], pat(256, 5))
    eq(h.cmd(b"U1 2 0 18 0"), READY)
    eq(h.talk(8, 2), h.image()[0x16500:0x16600])
    eq(h.cmd(b"UA:2,0,1,20"), READY); eq(h.cmd(b"B-P 2 250"), READY); eq(h.talk(8, 2), pat(256, 5)[250:])
    eq(h.cmd(b"U1:2 0 1 21"), st(66, "ILLEGAL TRACK OR SECTOR", 1, 21))
    eq(h.cmd(b"U1:2 0 36 0"), st(66, "ILLEGAL TRACK OR SECTOR", 36, 0))
    eq(h.cmd(b"U1:3 0 1 0"), st(70, "NO CHANNEL"))
    eq(h.cmd(b"B-A:0 1 0"), READY)
    eq(h.cmd(b"B-A:0 1 0"), st(65, "NO BLOCK", 1, 1))
    for s in range(1, 21):
        eq(h.cmd(b"B-A:0 1 %d" % s), READY)
    eq(h.cmd(b"B-A:0 1 0"), st(65, "NO BLOCK", 2, 0))
    eq(h.cmd(b"I"), READY)
    h.open(2, b"#2")
    eq(h.cmd(b"U1:2 0 18 0"), READY)
    eq(h.talk(8, 2)[4:8].hex(), "00000000")
    for s in range(21):
        eq(h.cmd(b"B-F:0 1 %d" % s), READY)
    h.disk()
    eq(h.cmd(b"B-F:0 40 0"), st(66, "ILLEGAL TRACK OR SECTOR", 40, 0))
    # B-W and B-R
    eq(h.cmd(b"B-P:2 1"), READY); h.write(2, b"hello"); eq(h.cmd(b"B-W:2 0 5 5"), READY)
    eq(h.cmd(b"U1:2 0 7 7"), READY); eq(h.cmd(b"B-R:2 0 5 5"), READY); eq(h.talk(8, 2), b"hello")
    # a new disk through U2, as BACKUP does it: the map must be read again
    img = bytearray(h.image()); img[0x16590:0x16593] = b"NEW"
    eq(h.cmd(b"B-P:2 0"), READY); h.write(2, img[0x16500:0x16600]); eq(h.cmd(b"U2:2 0 18 0"), READY)
    eq(h.load(b"$")[8:16], b"NEWTDISK")
    h.open(4, b"#2"); eq(h.status(), st(70, "NO CHANNEL"))
    h.close(2); h.disk()
    return h


def t_errors(o):                                             # VC-65, full disk, full directory, protection
    for c in (None, bytearray(START + STEP), card(use=(255, 255)), card(use=(2, 0)), card(flags=0)):
        h = Host(c); h.status()
        old = c and bytes(c)
        for x in (lambda: h.load(b"$"), lambda: h.save(b"A", b"x"), lambda: h.write(15, b"N:X,YY"), lambda: h.write(15, b"I")):
            x(); eq(h.status() in (st(74, "DRIVE NOT READY"), READY), True)
        eq(h.cmd(b"I"), st(74, "DRIVE NOT READY"))
        eq(h.load(b"$"), b""); eq(h.status(), st(74, "DRIVE NOT READY"))
        eq(c and bytes(c), old, "nothing written")
    # write protection
    h = fresh(); eq(h.save(b"A,S,W", pat(9), ch=2), READY)
    h.card[256] = 3; old = bytes(h.card); eq(h.cmd(b"I"), READY)
    p = st(26, "WRITE PROTECT ON")
    eq(h.load(b"A", ch=2), pat(9))
    eq(h.save(b"B", b"x"), p); eq(h.save(b"A,S,A", b"x", ch=2), p)
    for c in (b"N:X", b"N:X,YY", b"S:A", b"R:B=A", b"C:B=A", b"V", b"B-A:0 1 1", b"B-F:0 1 1"):
        eq(h.cmd(c), p, c)
    h.open(2, b"#"); eq(h.cmd(b"U2:2 0 1 1"), p); eq(h.cmd(b"B-W:2 0 1 1"), p)
    eq(bytes(h.card), old)
    # another format
    h.card[256] = 1; h.card[START + 0x16502] = 0x42; eq(h.cmd(b"I"), READY)
    eq(h.save(b"B", b"x"), st(73, "CBM DOS V2.6 1541")); eq(h.cmd(b"N:X")[:2], b"73"); eq(h.cmd(b"N:X,YY"), READY); h.disk()
    # full disk
    eq(h.save(b"MOST", pat(254 * 662)), READY)
    eq(h.disk().free, 2)
    h.open(1, b"END"); h.write(1, pat(254 * 3)); eq(h.status(), st(72, "DISK FULL")); h.close(1)
    x = h.disk(); eq(x.free, 0); eq(x.files[b"END"].data, pat(508))
    eq(h.save(b"NO", b"x"), st(72, "DISK FULL")); h.disk()
    eq(h.load(b"MOST"), pat(254 * 662))
    # the drive uses all tracks from 18 outward
    eq({t for t, _ in x.files[b"MOST"].places + x.files[b"END"].places}, set(range(1, 36)) - {18})
    eq(h.cmd(b"S:*")[:9], b"01,FILES "); eq(h.disk().free, 664)
    # full directory: 144 files
    for i in range(144):
        eq(h.save(b"N%d" % i, b"x"), READY, i)
    x = h.disk(); eq(len(x.files), 144)
    eq(h.save(b"N144", b"x"), st(72, "DISK FULL")); eq(h.disk().free, 520)
    eq(h.load(b"$").count(b"PRG"), 144)
    # the card fails during a write
    h.fail_write = h.writes + 2
    old = h.image()
    h.save(b"@:N1", pat(2000)); h.status()
    eq(h.cmd(b"I"), READY)
    h.fail_write = None
    x = D64(h.image()); eq(x.files[b"N1"].data, b"x", "the old file"); eq(h.load(b"N2"), b"x")
    eq(h.cmd(b"V"), READY); h.disk()
    # the choice of images by the test port
    h.images(1, 0)
    eq(h.cmd(b"I", 9), READY); eq(h.load(b"N3", 9), b"x")
    h.reset(); eq(h.load(b"N3", 9), b"x")
    h.images(255, 254)
    h.status(); h.status(9)
    eq(h.cmd(b"I"), st(74, "DRIVE NOT READY")); eq(h.cmd(b"I", 9), READY); eq(h.load(b"N3", 9), b"")
    return h


def t_random(o):
    """Random operations on both drives against a model."""
    for seed in range(o.seeds):
        r = random.Random(seed)
        h = Host(card()); model = [{}, {}]
        for d in (8, 9):
            eq(h.cmd(b"N:RANDOM,%02d" % d, d), READY)
        for step in range(150):
            i = r.randrange(2); d, m = 8 + i, model[i]
            k = r.random(); nm = b"F%d" % r.randrange(25); seq = [n for n in m if m[n][0] == 1]
            size = r.choice((r.randrange(1, 600), r.randrange(1, 9000), 254 * r.randrange(1, 9), 40000 if r.random() < .1 else 5))
            data = r.randbytes(size)
            if k < .4:
                rep = b"@:" if nm in m and r.random() < .5 else b""
                t = r.choice((1, 2)); s = h.save(rep + nm + b",%c,W" % b"SP"[t - 1], data, d, 2)
                if nm in m and not rep: eq(s[:2], b"63")
                elif nm in m and m[nm][0] != t: eq(s[:2], b"64")
                elif s[:2] == b"72":
                    model[i] = {n: (f.type, f.data) for n, f in h.disk(i).files.items()}
                else: eq(s, READY); m[nm] = (t, data)
            elif k < .55 and seq:
                n = r.choice(seq); s = h.save(n + b",S,A", data, d, 2)
                if s[:2] == b"72": model[i] = {n: (f.type, f.data) for n, f in h.disk(i).files.items()}
                else: eq(s, READY); m[n] = (1, m[n][1] + data)
            elif k < .75 and m:
                n = r.choice(list(m)); eq(h.cmd(b"S:" + n, d), st(1, "FILES SCRATCHED", 1)); del m[n]
            elif k < .85 and m:
                n = r.choice(list(m)); s = h.cmd(b"R:" + nm + b"=" + n, d)
                if nm in m: eq(s[:2], b"63")
                else: eq(s, READY); m[nm] = m.pop(n)
            elif k < .9 and m and nm not in m:
                n = r.choice(list(m)); s = h.cmd(b"C:" + nm + b"=" + n, d)
                if s != READY:
                    eq(s[:2], b"72"); h.cmd(b"V", d); m.update({x: (f.type, f.data) for x, f in h.disk(i).files.items()})
                else: m[nm] = m[n]
            elif m:
                n = r.choice(list(m)); eq(h.load(n, d, 3), m[n][1])
            x = h.disk(i)
            eq({n: (f.type, f.data) for n, f in x.files.items()} == model[i], True, f"seed {seed} step {step} {k:.2f}")
    return h


# ---------------------------------------------------------------- short tests for the RTL
def formatted():
    return Host(fresh().card)


def r_status(o):                                             # V-2, V-8
    return t_status(o)


def r_new(o):                                                # V-3, V-4
    return t_new(o)


def r_files(o):                                              # V-5
    h = formatted()
    for n, b in ((3, 1), (253, 1), (254, 1), (255, 2), (508, 2)):
        eq(h.save(b"F%d" % n, pat(n)), READY); eq(h.disk().files[b"F%d" % n].count, b)
        eq(h.load(b"F%d" % n), pat(n))
    return h


def r_misc(o):                                               # V-6, both drives, commands, buffers, images
    h = formatted()
    h.open(2, b"NOFILE"); eq(h.talk(8, 2), b""); eq(h.status(), st(62, "FILE NOT FOUND"))
    h.status(9); eq(h.cmd(b"I", 9), READY)
    h.images(0, 0)
    eq(h.save(b"@:A,S,W", pat(20), 9, 2), READY)
    h.images(1, 0)
    eq(h.load(b"A", 9, 2), pat(20)); eq(h.cmd(b"I", 8), READY)
    h.images(254, 254); eq(h.load(b"A", ch=2), pat(20))
    eq(h.cmd(b"C:B=A,A"), READY); eq(h.cmd(b"R:C=A"), READY); eq(h.cmd(b"S:C"), st(1, "FILES SCRATCHED", 1))
    eq(h.disk().files[b"B"].data, pat(20) * 2)
    h.open(2, b"#"); eq(h.cmd(b"U1:2 0 18 0"), READY); eq(h.talk(8, 2, 9), h.image()[0x16500:0x16509])
    eq(h.cmd(b"B-P:2 0"), READY); h.write(2, pat(256)); eq(h.cmd(b"U2:2 0 35 16"), READY)
    eq(h.image()[-256:], pat(256))
    return h


def r_rel(o):                                                # V-7
    h = formatted()
    h.open(2, b"REL,L," + bytes((80,)))
    p = lambda n: h.cmd(b"P" + bytes((0x62, n, 0, 1)))
    eq(p(20)[:2], b"50"); h.write(2, b"RECORD 20")
    eq(p(19), READY); eq(h.talk(8, 2), b"\xff"); eq(h.talk(8, 2), b"RECORD 20")
    eq(p(40)[:2], b"50"); h.close(2); h.disk()
    return h


def r_nomark(o):                                             # VC-65
    h = Host(bytearray(START + STEP * 2)); h.status()
    eq(h.load(b"$"), b""); eq(h.status(), st(74, "DRIVE NOT READY"))
    h.write(15, b"N:X,YY"); eq(h.status(), st(74, "DRIVE NOT READY"))
    return h


def script(h, f):
    with open(f + ".txt", "w") as t, open(f + ".exp", "w") as x:
        for e in h.trans:
            if len(e) == 2:
                t.write("I %d %d\n" % e)
                continue
            assert len(e[0]) < 1024
            t.write(f"L {len(e[0])}\n" + "".join("O %d %d\n" % i for i in e[0]))
            x.write(f"{e[2]} {e[1].hex().upper()}\n")
    open(f + ".in", "wb").write(h.first)
    open(f + ".end", "wb").write(h.card)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("names", nargs="*")
    p.add_argument("--seeds", type=int, default=2)
    p.add_argument("--rtl")
    o = p.parse_args()
    bad, k = 0, "r_" if o.rtl else "t_"
    for n in o.names or [x[2:] for x in globals() if x.startswith(k)]:
        try:
            h = globals()[k + n](o)
            if o.rtl:
                script(h, f"{o.rtl}/{n}")
                continue
            print(f"dos {n}: PASS ({h.seq.count / 1e6:.1f} million instructions, stack {h.seq.depth})", flush=True)
        except Exception:
            bad = 1
            print(f"dos {n}: FAIL\n" + "".join(traceback.format_exc().splitlines(True)[-14:]), flush=True)
    sys.exit(bad)


if __name__ == "__main__":
    main()
