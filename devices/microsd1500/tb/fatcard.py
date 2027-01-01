#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""fatcard.py OUT FILE...: make the image of a FAT32 card for the tests, as a sparse file.

  --mb N      size of the card (default 4096)
  --spc N     sectors per cluster (default 8)
  --no-mbr    no partition table: the volume starts at sector 0
  --frag N    put the files in pieces of N clusters, mixed with each other and partly in reverse order
  --hex       write the sectors that are not zero as text, for nano1500/sim/tb_cpm.vhd
  --list OUT2 write the card sectors of each file to OUT2: "NAME first count", one line for each piece

Each file gets its long name in lower case and its short name, as on macOS. The root folder also has a
label, a deleted entry, a folder and some other files, and takes more than one cluster.
For a real card, format it on your computer and copy the files. This program is only for tests.
"""
import argparse
import os
import struct

SEC = 512


class Card:
    def __init__(self, a):
        self.spc = a.spc
        self.base = 0 if a.no_mbr else 8192
        self.total = a.mb * 2048 - self.base
        self.rsvd = 32
        clusters = self.total // a.spc
        self.fatsz = (clusters * 4 + 8 + SEC - 1) // SEC
        self.data = self.base + self.rsvd + 2 * self.fatsz
        self.nclus = (self.total - self.rsvd - 2 * self.fatsz) // a.spc
        self.fat = {0: 0x0FFFFFF8, 1: 0x0FFFFFFF}
        self.sec = {}                           # sector -> 512 bytes
        self.mbr = not a.no_mbr

    def lba(self, c):
        return self.data + (c - 2) * self.spc

    def put(self, chain, data):
        step = self.spc * SEC
        for i, c in enumerate(chain):
            self.fat[c] = chain[i + 1] if i + 1 < len(chain) else 0x0FFFFFFF
            part = data[i * step:(i + 1) * step]
            for k in range(0, len(part), SEC):
                self.sec[self.lba(c) + k // SEC] = part[k:k + SEC].ljust(SEC, b"\0")

    def finish(self):
        used = len(self.fat) - 2
        b = bytearray(SEC)
        b[0:11] = b"\xeb\x58\x90BSD  4.4"
        struct.pack_into("<HBHBHHBHHHII", b, 11, SEC, self.spc, self.rsvd, 2, 0, 0, 0xF8, 0, 32, 64,
                         self.base, self.total)
        struct.pack_into("<IHHIHH", b, 36, self.fatsz, 0, 0, 2, 1, 6)
        b[64], b[66] = 0x80, 0x29
        b[67:90] = b"\x12\x34\x56\x78CPM        FAT32   "
        b[510:512] = b"\x55\xaa"
        i = bytearray(SEC)
        i[0:4], i[484:488], i[508:512] = b"RRaA", b"rrAa", b"\0\0\x55\xaa"
        struct.pack_into("<II", i, 488, self.nclus - used, max(self.fat) + 1)
        for o in (0, 6):
            self.sec[self.base + o] = bytes(b)
            self.sec[self.base + o + 1] = bytes(i)
        fs = {}
        for c, v in self.fat.items():
            struct.pack_into("<I", fs.setdefault(c // 128, bytearray(SEC)), c % 128 * 4, v)
        for n, s in fs.items():
            for k in range(2):
                self.sec[self.base + self.rsvd + k * self.fatsz + n] = bytes(s)
        if self.mbr:
            m = bytearray(SEC)
            struct.pack_into("<B3sB3sII", m, 446, 0, b"\xfe\xff\xff", 0x0C, b"\xfe\xff\xff", self.base, self.total)
            m[510:512] = b"\x55\xaa"
            self.sec[0] = bytes(m)


def short(name):
    n, _, e = name.upper().partition(".")
    return n.ljust(8).encode() + e.ljust(3).encode()


def entry(sfn, attr, clus=0, size=0):
    return struct.pack("<11sBBBHHHHHHHI", sfn, attr, 0, 0, 0, 0x5A21, 0x5A21, clus >> 16, 0, 0x5A21,
                       clus & 0xFFFF, size)


def long_entries(name, sfn):
    s = 0
    for b in sfn:
        s = ((s & 1) << 7) + (s >> 1) + b & 0xFF
    u = name.encode("utf-16-le")
    u += b"\0\0" if len(u) % 26 else b""
    u += b"\xff" * (-len(u) % 26)
    out = []
    for i in range(0, len(u), 26):
        p, n = u[i:i + 26], i // 26 + 1
        out.append(struct.pack("<B10sBBB12sH4s", n | (0x40 if i + 26 == len(u) else 0), p[:10], 15, 0, s,
                               p[10:22], 0, p[22:]))
    return b"".join(reversed(out))


def main():
    p = argparse.ArgumentParser(usage=__doc__)
    p.add_argument("out")
    p.add_argument("files", nargs="+")
    p.add_argument("--mb", type=int, default=4096)
    p.add_argument("--spc", type=int, default=8)
    p.add_argument("--no-mbr", action="store_true")
    p.add_argument("--frag", type=int, default=0)
    p.add_argument("--hex", action="store_true")
    p.add_argument("--list")
    a = p.parse_args()
    card = Card(a)
    step = a.spc * SEC

    items = []                                  # long name, short name, data
    for i in range(3):
        items.append(("._%s.img" % "abc"[i], b"_%c~1    IMG" % b"ABC"[i], b"Mac" * 1365))
    for f in a.files:
        with open(f, "rb") as h:
            name = os.path.basename(f).lower()
            items.append((name, short(name), h.read()))
    items.append(("note.txt", short("note.txt"), b"another file\r\n" * 1000))

    # Cut the files in pieces, then place the pieces
    pieces = []
    for i, (_, _, data) in enumerate(items):
        n = -(-len(data) // step)
        size = a.frag or n
        pieces += [(k // size, i, k, min(size, n - k)) for k in range(0, n, size)]
    if a.frag:
        pieces.sort(key=lambda q: (-q[0] if q[0] & 1 else q[0], q[1]))
    chains = [{} for _ in items]
    nxt = 20                                    # the root folder is before
    for _, i, k, n in pieces:
        for j in range(n):
            chains[i][k + j] = nxt + j
        nxt += n + (1 if a.frag else 0)

    # The root folder: label, deleted entry, folder, 2 clusters of other entries, then the files
    root = entry(b"CPM        ", 8) + entry(b"\xe5      IMG  ", 0x20)
    root += long_entries(".Trashes", b"TRASHE~1   ") + entry(b"TRASHE~1   ", 0x12, 19)
    while len(root) < 2 * step - 64:
        root += entry(b"X%07dDAT" % (len(root) // 32), 0x20)
    lines = []
    for (name, sfn, data), ch in zip(items, chains):
        chain = [ch[k] for k in range(len(ch))]
        root += long_entries(name, sfn) + entry(sfn, 0x20, chain[0], len(data))
        card.put(chain, data)
        for k, c in enumerate(chain):
            if k and c == chain[k - 1] + 1:
                lines[-1][2] += a.spc
            else:
                lines.append([name, card.lba(c), a.spc])
    nroot = -(-len(root) // step)
    assert nroot < 9, "too many entries"
    card.put([2] + [4 + 2 * k for k in range(nroot - 1)], root.ljust(nroot * step, b"\0"))
    dot = entry(b".          ", 0x10, 19) + entry(b"..         ", 0x10, 0)
    card.put([19], dot.ljust(step, b"\0"))
    card.finish()

    if a.list:
        with open(a.list, "w") as f:
            f.writelines("%s %d %d\n" % tuple(ln) for ln in lines)
    if a.hex:
        with open(a.out, "w") as f:
            for n in sorted(card.sec):
                if any(card.sec[n]):
                    f.write("%d %s\n" % (n, card.sec[n].hex().upper()))
    else:
        with open(a.out, "wb") as f:
            f.truncate(a.mb * 2048 * SEC)
            for n, s in card.sec.items():
                f.seek(n * SEC)
                f.write(s)


main()
