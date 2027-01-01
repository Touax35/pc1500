#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests of rtl/sd_image_port.vhd in GHDL: test_image.py [CASE...]

Each case makes a card, reads and writes blocks through the port, and compares with the image files.
After the writes it checks that no sector of the card changed outside the image files.
Cards come from mkfs.fat and mcopy, or from tb/fatcard.py for the fragmented ones. One case is a card
without a file system. Needs GHDL (GHDL=), dosfstools 4.2, mtools. BUILD= sets the directory.
"""
import concurrent.futures
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.environ.get("BUILD", os.path.join(HERE, "../../../build/sd_image"))
GHDL = os.environ.get("GHDL", "ghdl")
SEC = 512
FLOPPY, HARD = 256256, 8388608
WINDOW = {"a": 0, "b": 1024, "d": 2048, "c": 4096}
OFFSET = 2048                                   # start of the partition


def run(cmd, **kw):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, **kw)
    if r.returncode:
        sys.exit("%s\n%s" % (" ".join(cmd), r.stdout.decode(errors="replace")))
    return r.stdout.decode(errors="replace")


def pattern(seed):
    return bytes((seed * 37 + i * 5 + i // 256 * 11 + 3) % 256 for i in range(SEC))


def image(rnd, size):
    """Random data. The hard disk is mostly zero, to keep the card model small."""
    if size <= FLOPPY:
        return bytearray(rnd.randbytes(size))
    d = bytearray(size)
    for n in list(range(0, size // SEC, 61)) + [size // SEC - 1]:
        d[n * SEC:n * SEC + SEC] = rnd.randbytes(SEC)
    return d


def sectors(path):
    """The sectors of a sparse file that are not zero."""
    out = {}
    with open(path, "rb") as f:
        pos, end = 0, os.fstat(f.fileno()).st_size
        while pos < end:
            try:
                pos = os.lseek(f.fileno(), pos, os.SEEK_DATA) // SEC * SEC
            except OSError:
                break
            stop = os.lseek(f.fileno(), pos, os.SEEK_HOLE)
            f.seek(pos)
            data = f.read(stop - pos)
            for o in range(0, len(data), SEC):
                if any(data[o:o + SEC]):
                    out[(pos + o) // SEC] = data[o:o + SEC]
            pos = stop
    return out


def mkfs(d, img, mb, spc, mbr=True, fats=2, ptype=0x0C):
    """A card made by mkfs.fat and mcopy."""
    card = os.path.join(d, "card.img")
    if os.path.exists(card):
        os.remove(card)
    off = OFFSET if mbr else 0
    with open(card, "wb") as f:
        f.truncate(mb << 20)
        if mbr:
            f.seek(446)
            f.write(bytes([0, 1, 1, 0, ptype, 1, 1, 0]) + off.to_bytes(4, "little")
                    + ((mb << 11) - off).to_bytes(4, "little"))
            f.seek(510)
            f.write(b"\x55\xaa")
    run(["mkfs.fat", "-F", "32", "-s", str(spc), "-f", str(fats), "-n", "CPM", "--offset", str(off), card,
         str((mb << 10) - off // 2)])
    at = "%s@@%d" % (card, off * SEC)
    env = dict(os.environ, MTOOLS_SKIP_CHECK="1")
    with open(os.path.join(d, "other.txt"), "wb") as f:
        f.write(b"another file\r\n" * 3000)
    run(["mcopy", "-i", at, os.path.join(d, "other.txt"), "::a longer name.txt"], env=env)
    for n in img:
        run(["mcopy", "-i", at, os.path.join(d, n + ".img"), "::"], env=env)
    return card


def fatcard(d, img, *opt):
    card = os.path.join(d, "card.img")
    run([sys.executable, os.path.join(HERE, "fatcard.py"), card] + [os.path.join(d, n + ".img") for n in img]
        + list(opt))
    return card


def raw(d, img):
    card = os.path.join(d, "card.img")
    with open(card, "wb") as f:
        for n in img:
            f.seek(WINDOW[n] * SEC)
            f.write(img[n])
        f.truncate((WINDOW["c"] + 16384) * SEC)
    return card


ALL = {"a": FLOPPY, "b": FLOPPY, "c": HARD, "d": FLOPPY}
SMALL_C = dict(ALL, c=300000)                   # one-cluster pieces are slow to follow, see doc/sd_image_port.md
CASES = {
    # name: files, card, extra
    "spc1": (ALL, lambda d, i: mkfs(d, i, 64, 1), {}),
    "spc8_nombr_1fat": (ALL, lambda d, i: mkfs(d, i, 600, 8, mbr=False, fats=1), {}),
    "spc64": (ALL, lambda d, i: mkfs(d, i, 4096, 64, ptype=0x0B), {}),
    "spc128": (ALL, lambda d, i: mkfs(d, i, 8192, 128), {}),
    "frag1_spc8": (SMALL_C, lambda d, i: fatcard(d, i, "--frag", "1"), {}),
    "frag3_spc4": (SMALL_C, lambda d, i: fatcard(d, i, "--frag", "3", "--spc", "4", "--mb", "2048"), {}),
    "frag64_spc8": (ALL, lambda d, i: fatcard(d, i, "--frag", "64"), {}),
    "frag7_spc64": (ALL, lambda d, i: fatcard(d, i, "--frag", "7", "--spc", "64", "--no-mbr"), {}),
    "missing_short": ({"a": 70000, "c": 1 << 20}, lambda d, i: mkfs(d, i, 600, 8), {}),
    "raw": (ALL, raw, {"raw": True}),
    "bad_crc_mount": (ALL, lambda d, i: mkfs(d, i, 600, 8), {"fault": (1, 2), "first_fails": 1}),
    "not_fat32": ({}, lambda d, i: mkfs(d, i, 600, 8, ptype=0x07), {}),
    "loop_chain": ({"a": FLOPPY, "b": FLOPPY}, lambda d, i: mkfs(d, i, 600, 8), {"corrupt": True}),
}


def test(name):
    files, make, x = CASES[name]
    rnd = random.Random(name)
    d = os.path.join(BUILD, name)
    os.makedirs(d, exist_ok=True)
    img = {n: image(rnd, s) for n, s in files.items()}
    for n in img:
        with open(os.path.join(d, n + ".img"), "wb") as f:
            f.write(img[n])
    card = make(d, img)
    before = sectors(card)
    bad = set()
    if x.get("corrupt"):                        # the chain of a.img goes to a free cluster, number 70000
        first = next(n for n, s in before.items() if s == bytes(img["a"][:SEC]))
        fat = OFFSET + 32
        size = int.from_bytes(before[OFFSET][36:40], "little")
        c = (first - fat - 2 * size) // 8 + 2
        s = bytearray(before[fat + (c + 9) // 128])
        s[(c + 9) % 128 * 4:(c + 9) % 128 * 4 + 4] = (0).to_bytes(4, "little")
        before[fat + (c + 9) // 128] = bytes(s)
        bad = set(range(80, 501))
    with open(os.path.join(d, "card.hex"), "w") as f:
        for n in sorted(before):
            f.write("%d %s\n" % (n, before[n].hex().upper()))

    # The operations
    def blocks(n):
        return -(-len(img[n]) // SEC) if n in img else 0
    ops = [("I", 0)]
    ops += [("R", 0)] * x.get("first_fails", 0)
    ops += [("R", n) for n in range(20)]        # the boot
    lim = {"a": 1024, "b": 1024, "d": 2048, "c": 16384}
    for n in "abdc":
        k = blocks(n)
        for e in {0, 1, k // 2, k - 2, k - 1, k, lim[n] - 1}:
            if 0 <= e:
                ops.append(("R", WINDOW[n] + e))
    for _ in range(50):
        n = rnd.choice("abcd")
        k = rnd.randrange(max(blocks(n), 1))
        b = WINDOW[n] + k
        op = rnd.choice("RRW")
        ops.append((op, b, rnd.randrange(1000)) if op == "W" else (op, b))
        if op == "W":
            ops += [("R", b), ("R", b + 1)]
    for c in (18, 25, 32, 33, 38, 42, 27):
        ops.append(("X", c, 5))
    ops += [("X", 13, 0), ("R", 3), ("I", 0), ("R", WINDOW["c"] + 9), ("R", (1 << 20) + 5), ("R", 0x7FFFFFF0)]
    with open(os.path.join(d, "ops.txt"), "w") as f:
        for o in ops:
            f.write(" ".join(map(str, o)) + "\n")

    fault, skip = x.get("fault", (0, 0))
    log = run([os.path.join(BUILD, "run.sh"), "-gSECTORS=%d" % (len(before) + 200), "-gFAULT=%d" % fault,
               "-gSKIP=%d" % skip], cwd=d)
    err = []
    if "END" not in log or "MODEL:" in log or "FAILED" in log:
        err.append("simulation: " + log[-600:])
    res = [ln.split() for ln in open(os.path.join(d, "result.txt"))]
    if len(res) != len(ops):
        err.append("%d results for %d operations" % (len(res), len(ops)))
    want = {n: bytearray(v) + bytes(-len(v) % SEC) for n, v in img.items()}
    times = {"R": [], "W": []}
    changed = 0
    first = x.get("first_fails", 0)
    for o, r in zip(ops, res):
        what = " ".join(map(str, o))
        if o[0] == "I":
            continue
        if o[0] == "X":
            good = (r[2], r[3]) == (("00", "0") if o[1] == 13 else ("04", "1"))
            if not good:
                err.append("%s: R1 %s" % (what, r[2]))
            continue
        if first:
            first -= 1
            if r[2] != "40":
                err.append(what + ": the first read must fail")
            continue
        n = max((w, k) for k, w in WINDOW.items() if w <= o[1])[1]
        k = o[1] - WINDOW[n]
        there = k < blocks(n) and not (n == "a" and k in bad)
        if x.get("raw") and not there:
            continue                            # no limits on an old card
        if not there:
            if (r[2], r[3]) != ("40", "1"):
                err.append("%s: must be refused, R1 %s" % (what, r[2]))
            continue
        if r[3] != "0":
            err.append("%s: error, R1 %s" % (what, r[2]))
            continue
        times[o[0]].append(int(r[4]))
        if o[0] == "W":
            want[n][k * SEC:k * SEC + SEC] = pattern(o[2])
            changed += 1
        else:
            if bytes.fromhex(r[5]) != want[n][k * SEC:k * SEC + SEC]:
                err.append(what + ": wrong data")

    # The card after the writes: the files have the new data and nothing else changed
    after = {}
    for ln in open(os.path.join(d, "dump.hex")):
        n, h = ln.split()
        after[int(n)] = bytes.fromhex(h)
    data_sectors = {n for n in set(before) | set(after) if before.get(n, bytes(SEC)) != after.get(n, bytes(SEC))}
    wrote = {o[1] for o, r in zip(ops, res) if o[0] == "W" and r[3] == "0"}
    if len(data_sectors) != len(wrote):
        err.append("%d sectors changed, %d blocks written" % (len(data_sectors), len(wrote)))
    with open(card, "r+b") as f:
        for n in data_sectors:
            f.seek(n * SEC)
            f.write(after[n])
    if not x.get("raw") and img and not bad:
        b0 = before[0]
        off = int.from_bytes(b0[454:458], "little") if b0[11:13] != b"\0\2" else 0
        at = "%s@@%d" % (card, off * SEC)
        env = dict(os.environ, MTOOLS_SKIP_CHECK="1")
        for n in img:                           # mtools, not this block, reads the files
            got = subprocess.run(["mtype", "-i", at, "::%s.img" % n], stdout=subprocess.PIPE, env=env).stdout
            if got != bytes(want[n][:len(img[n])]):
                err.append("%s.img is wrong after the writes" % n)
        if not off:
            r = subprocess.run(["fsck.fat", "-n", card], stdout=subprocess.PIPE)
            if r.returncode:
                err.append("fsck.fat: " + r.stdout.decode())
    t = times["R"]
    info = "%d reads, %d writes" % (len(t), changed)
    if t:
        info += ", mount and first read %.1f ms, then median %.2f ms, longest %.1f ms" % (
            t[0] / 1000, sorted(t[1:])[len(t) // 2] / 1000, max(t[1:]) / 1000)
    return name, err, info


def main():
    os.makedirs(BUILD, exist_ok=True)
    w = ["--std=08", "--workdir=" + BUILD]
    run([GHDL, "-a"] + w + [os.path.join(HERE, p) for p in (
        "../rtl/sd_pkg.vhd", "../rtl/sd_spi_port.vhd", "../rtl/sd_image_port.vhd", "sd_card_model.vhd",
        "tb_sd_image_port.vhd")])
    with open(os.path.join(BUILD, "run.sh"), "w") as f:
        f.write("#!/bin/sh\nexec %s --elab-run --std=08 --workdir=%s tb_sd_image_port \"$@\"\n" % (GHDL, BUILD))
    os.chmod(os.path.join(BUILD, "run.sh"), 0o755)
    names = sys.argv[1:] or list(CASES)
    fails = 0
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        for job in concurrent.futures.as_completed([pool.submit(test, n) for n in names]):
            name, err, info = job.result()
            print("%s: %s (%s)" % ("FAIL" if err else "PASS", name, info))
            for e in err[:5]:
                print("    " + e)
            fails += bool(err)
    sys.exit(1 if fails else 0)


main()
