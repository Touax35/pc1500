#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""vcsd.py: makes and changes the microSD card of the VC 1541 drives. DEV is a disk or an image file.

  vcsd.py format DEV [--images N]     erase the card and write the mark (default 8 images)
  vcsd.py list DEV
  vcsd.py put DEV N FILE.d64 [--protect]
  vcsd.py get DEV N FILE.d64
  vcsd.py use DEV DRIVE N             DRIVE is 8 or 9, N an image or "none"

A disk must be a removable external disk of macOS. Use its whole name, for example /dev/disk4, with
sudo. "format" shows the disk and asks you to type its name. The other commands change only a card
that has the mark. The layout is VC-64 of the VC 1541 specification.
"""
import argparse, os, plistlib, re, subprocess, sys

MARK, BLK, D64, FIRST, STEP = b"VC1541SD", 512, 174848, 2048, 512
SLOT = 342 * BLK


def die(t):
    sys.exit("vcsd.py: " + t)


def disk_info(dev):
    r = subprocess.run(["diskutil", "info", "-plist", dev], capture_output=True)
    if r.returncode:
        die(f"diskutil does not know {dev}")
    return plistlib.loads(r.stdout)


def removable(i):
    """True for a whole physical card or USB disk. A missing key counts as unsafe."""
    return (i.get("WholeDisk") is True and i.get("VirtualOrPhysical") == "Physical"
            and i.get("SystemImage") is False and i.get("RemovableMedia") is True)


class Card:
    def __init__(self, dev, write=False):
        self.disk = dev.startswith("/dev/")
        if self.disk:
            if not re.fullmatch(r"/dev/r?disk\d+", dev):
                die("give the whole disk, for example /dev/disk4")
            i = disk_info(dev.replace("rdisk", "disk"))
            if not removable(i):
                die(f"{dev} is not a removable disk")
            self.info = f"{i.get('MediaName', '?')}, {i.get('TotalSize', 0) / 1e9:.1f} GB"
            self.size = i.get("TotalSize", 0)
            self.name = dev.replace("rdisk", "disk")
            self.path = self.name.replace("/dev/disk", "/dev/rdisk")
            if write:
                subprocess.run(["diskutil", "unmountDisk", self.name], check=True, stdout=subprocess.DEVNULL)
        else:
            self.path = dev
            self.size = None
        try:
            self.f = open(self.path, "r+b" if write else "rb", buffering=0)
        except OSError as e:
            die(str(e))

    def read(self, blk, n):
        self.f.seek(blk * BLK)
        b = b""
        while len(b) < n:
            c = self.f.read(n - len(b))
            if not c:
                break
            b += c
        return b.ljust(n, b"\0")

    def write(self, blk, data):
        assert len(data) % BLK == 0
        self.f.seek(blk * BLK)
        v = memoryview(data)
        while v:
            v = v[self.f.write(v):]
        os.fsync(self.f.fileno())
        if self.read(blk, len(data)) != data:
            die("the card does not give back what was written")

    def head(self):
        h = bytearray(self.read(0, BLK))
        if h[:8] != MARK or h[8] != 1:
            die("the card has no VC1541SD mark. Use format first")
        return h


def slot(h, n):
    if not 0 <= n < h[9]:
        die(f"image {n} is not in 0 to {h[9] - 1}")
    return FIRST + STEP * n


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(dest="cmd", required=True)
    for c in ("format", "list", "put", "get", "use"):
        q = s.add_parser(c)
        q.add_argument("dev")
        if c == "format":
            q.add_argument("--images", type=int, default=8)
        if c in ("put", "get"):
            q.add_argument("n", type=int)
            q.add_argument("file")
        if c == "put":
            q.add_argument("--protect", action="store_true")
        if c == "use":
            q.add_argument("drive", type=int, choices=(8, 9))
            q.add_argument("n")
    a = p.parse_args()

    if a.cmd == "format":
        if not 1 <= a.images <= 255:
            die("--images must be 1 to 255")
        need = (FIRST + STEP * a.images) * BLK
        if not a.dev.startswith("/dev/") and not os.path.exists(a.dev):
            with open(a.dev, "wb") as f:
                f.truncate(need)
        c = Card(a.dev)
        if c.disk:
            if c.size < need:
                die("the card is too small")
            print(f"{c.name}: {c.info}\nAll data on this disk will be lost.")
            if input(f"Type {c.name} to continue: ").strip() != c.name:
                die("stopped, nothing was written")
        elif os.path.getsize(a.dev) and c.read(0, 8) not in (MARK, bytes(8)):
            die(f"{a.dev} has other data")
        c.f.close()
        c = Card(a.dev, True)
        h = bytearray(BLK)
        h[:12] = MARK + bytes((1, a.images, 255, 255))
        c.write(1, bytes(BLK * 2047))
        c.write(0, bytes(h))
        return print(f"{a.images} images, all empty")
    c = Card(a.dev, a.cmd in ("put", "use"))
    h = c.head()
    if a.cmd == "list":
        for n in range(h[9]):
            fl = h[256 + n]
            if fl & 1:
                b = c.read(slot(h, n) + 0x16400 // BLK, 1024)[0x100:]
                name = b[0x90:0xA0].rstrip(b"\xa0").decode("ascii", "replace")
                use = "".join(f" drive {8 + d}" for d in (0, 1) if h[10 + d] == n)
                print(f"{n:3} {name!r:18}{' protected' if fl & 2 else ''}{use}")
    elif a.cmd == "put":
        d = open(a.file, "rb").read()
        if len(d) != D64:
            die(f"{a.file} has {len(d)} bytes, not {D64}")
        k = slot(h, a.n)
        c.write(k, d.ljust(SLOT, b"\0"))
        h[256 + a.n] = 3 if a.protect else 1
        c.write(0, bytes(h))
    elif a.cmd == "get":
        k = slot(h, a.n)
        if not h[256 + a.n] & 1:
            die(f"image {a.n} is empty")
        with open(a.file, "xb") as f:
            f.write(c.read(k, SLOT)[:D64])
    elif a.cmd == "use":
        n = 255
        if a.n != "none":
            n = int(a.n)
            slot(h, n)
            if not h[256 + n] & 1:
                die(f"image {n} is empty")
        h[2 + a.drive] = n
        c.write(0, bytes(h))


if __name__ == "__main__":
    main()
