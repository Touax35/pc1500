#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Write the preload file of pc1500_xram from binary images.

usage: xram_img.py OUT.hex ADDR:FILE [ADDR:FILE ...]

ADDR is the load address in hex (0000, 8000, or 0x8000). The output has one byte as two hex digits
on each line, from address 0000H to the last byte loaded (at most BFFFH). Bytes that no file gives
are 00, as the rest of the RAM. Example for forthsh (see forth5801/forthsh):

    xram_img.py forthsh.hex 0000:forthsh.img 8000:forthsh.boot
"""
import sys

def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    mem = bytearray()
    for a in argv[2:]:
        addr_s, _, path = a.partition(":")
        if not path:
            sys.exit("bad argument %r, expected ADDR:FILE" % a)
        addr = int(addr_s, 16)
        data = open(path, "rb").read()
        if addr + len(data) > 0xC000:
            sys.exit("%s: %d bytes at %04X go past BFFFH" % (path, len(data), addr))
        if len(mem) < addr + len(data):
            mem.extend(bytes(addr + len(data) - len(mem)))
        mem[addr:addr + len(data)] = data
    with open(argv[1], "w") as f:
        f.write("".join("%02X\n" % b for b in mem))
    print("%s: %d lines" % (argv[1], len(mem)))

main(sys.argv)
