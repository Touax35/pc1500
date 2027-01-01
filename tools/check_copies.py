#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compare the copies with their originals: the tables "Copies" of components/README.md and
devices/README.md. Exit status 1 when a copy is missing or different. An original in another
repository that is not there is only reported."""
import filecmp, os, re, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
bad = count = 0
for readme, base in (("components/README.md", "components/doc"), ("devices/README.md", "devices")):
    table = open(os.path.join(ROOT, readme), encoding="utf-8").read().split("\n## Copies\n")[1].split("\n## ")[0]
    for copy, original in re.findall(r"^\| `([^`]+)` \| `([^`]+)`", table, re.M):
        a, b = os.path.join(ROOT, base, copy), os.path.join(ROOT, original)
        count += 1
        if not os.path.exists(b) and original.startswith("../"):
            print("no original: %s" % original)
        elif not (os.path.exists(a) and os.path.exists(b) and filecmp.cmp(a, b, shallow=False)):
            bad += 1
            print("FAIL: %s/%s is not the same as %s" % (base, copy, original))
print("%s: %d copies, %d different" % ("FAIL" if bad else "PASS", count, bad))
sys.exit(1 if bad or not count else 0)
