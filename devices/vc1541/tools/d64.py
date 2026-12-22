#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""d64.py: reads and checks a D64 image. Written from section 7 of the VC 1541 specification, not from
the microprogram.   d64.py FILE.d64   prints the directory and all errors."""
import sys

SIZE = 174848
TYPES = "DEL SEQ PRG USR REL".split()


def blocks(t):
    return 21 if t < 18 else 19 if t < 25 else 18 if t < 31 else 17


def offset(t, s):
    if not (1 <= t <= 35 and 0 <= s < blocks(t)):
        raise ValueError(f"no block {t},{s}")
    return 256 * (sum(blocks(i) for i in range(1, t)) + s)


class File:
    pass


class D64:
    def __init__(self, data):
        assert len(data) == SIZE
        self.d = bytes(data)
        self.errors = []
        self.files = {}
        self.open = []                   # names of files that were not closed
        self.check()

    def block(self, t, s):
        o = offset(t, s)
        return self.d[o:o + 256]

    def err(self, x):
        self.errors.append(x)

    def chain(self, t, s, who):
        """All blocks of a chain. Marks them as used."""
        out = []
        while t:
            try:
                b = self.block(t, s)
            except ValueError as e:
                self.err(f"{who}: {e}")
                break
            if (t, s) in self.used:
                self.err(f"{who}: block {t},{s} is also in {self.used[t, s]}")
                break
            self.used[t, s] = who
            out.append((t, s, b))
            t, s = b[0], b[1]
        return out

    def check(self):
        bam = self.block(18, 0)
        self.name = bam[0x90:0xA0].rstrip(b"\xa0")
        self.id = bam[0xA2:0xA4]
        self.used = {(18, 0): "map"}
        self.free = sum(bam[4 * t] for t in range(1, 36) if t != 18)
        if bam[:4] != b"\x12\x01A\0":
            self.err(f"start of 18,0: {bam[:4].hex()}")
        for t, s, b in self.chain(18, 1, "directory"):
            if t != 18:
                self.err("the directory leaves track 18")
            for i in range(0, 256, 32):
                e = b[i:i + 32]
                if e[2]:
                    self.entry(e)
        for t in range(1, 36):
            m = int.from_bytes(bam[4 * t + 1:4 * t + 4], "little")
            if bin(m).count("1") != bam[4 * t]:
                self.err(f"track {t}: count {bam[4 * t]}, bits {m:06X}")
            for s in range(24):
                want = s < blocks(t) and (t, s) not in self.used
                if want and self.open and not m >> s & 1:
                    continue                     # it can belong to the open file
                if (m >> s & 1) != want:
                    self.err(f"block {t},{s} is {'free' if m >> s & 1 else 'used'} in the map, "
                             f"but {self.used.get((t, s), 'no file has it')}")

    def entry(self, e):
        name = e[5:21].split(b"\xa0")[0]
        if not e[2] & 0x80:
            self.open.append(name)
            return
        f = File()
        f.type, f.locked, f.count = e[2] & 7, bool(e[2] & 0x40), e[30] | e[31] << 8
        if name in self.files:
            self.err(f"{name}: two entries")
        c = self.chain(e[3], e[4], name)
        f.places = [(t, s) for t, s, _ in c]
        f.data = b"".join(b[2:256 if b[0] else b[1] + 1] for _, _, b in c)
        if c and c[-1][2][0] == 0 and c[-1][2][1] < 1:
            self.err(f"{name}: last block has length {c[-1][2][1]}")
        n = len(c)
        if f.type == 4:
            f.rec = e[23]
            sd = self.chain(e[21], e[22], name + b" side")
            table = b"".join(bytes((t, s)) for t, s, _ in sd).ljust(12, b"\0")
            ptr = []
            for i, (t, s, b) in enumerate(sd):
                if b[2] != i or b[3] != f.rec or b[4:16] != table:
                    self.err(f"{name}: side block {i}: {b[:16].hex()}, table {table.hex()}")
                last = b[1] if not b[0] else 255
                ptr += [(b[j], b[j + 1]) for j in range(16, last, 2)]
                if any(b[last + 1:]):
                    self.err(f"{name}: side block {i} has data after its end")
            if ptr != f.places:
                self.err(f"{name}: side blocks give {ptr[:9]}, the chain is {f.places[:9]}")
            n += len(sd)
            if len(f.data) % f.rec:
                self.err(f"{name}: {len(f.data)} bytes are not whole records of {f.rec}")
        elif any(e[21:30]):
            self.err(f"{name}: bytes 15H to 1DH: {e[21:30].hex()}")
        if n != f.count:
            self.err(f"{name}: {n} blocks, the directory says {f.count}")
        self.files[name] = f


if __name__ == "__main__":
    x = D64(open(sys.argv[1], "rb").read())
    print(f"{x.name.decode('ascii', 'replace')!r} {x.id!r} {x.free} blocks free")
    for n, f in x.files.items():
        print(f"{f.count:4} {n.decode('ascii', 'replace')!r:20} {TYPES[f.type] if f.type < 5 else '???'}"
              f"{'<' if f.locked else ''} {len(f.data)} bytes")
    for n in x.open:
        print(f"     {n!r} was not closed")
    for e in x.errors:
        print("ERROR:", e)
    sys.exit(bool(x.errors))
