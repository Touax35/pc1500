#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests of vcsd.py. It uses image files and invented disk descriptions only, never a real disk."""
import os, sys, tempfile, unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vcsd

CARD = {"WholeDisk": True, "VirtualOrPhysical": "Physical", "SystemImage": False, "RemovableMedia": True,
        "TotalSize": 8 * 10**9, "MediaName": "Fake"}


def run(*a):
    with mock.patch.object(sys, "argv", ["vcsd.py", *map(str, a)]):
        vcsd.main()


class T(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.p = lambda n: os.path.join(d.name, n)
        self.d64 = os.urandom(vcsd.D64)
        open(self.p("a.d64"), "wb").write(self.d64)

    def refused(self, *a):
        with self.assertRaises(SystemExit) as e:
            run(*a)
        self.assertTrue(e.exception.code)

    def test_disk_rule(self):
        self.assertTrue(vcsd.removable(CARD))
        for k, v in (("WholeDisk", False), ("VirtualOrPhysical", "Virtual"), ("SystemImage", True), ("RemovableMedia", False)):
            self.assertFalse(vcsd.removable({**CARD, k: v}))
            self.assertFalse(vcsd.removable({x: y for x, y in CARD.items() if x != k}))

    def test_unsafe_disk_is_never_opened(self):
        with mock.patch.object(vcsd, "disk_info", return_value={**CARD, "RemovableMedia": False}), \
             mock.patch("builtins.open", side_effect=AssertionError("opened")), \
             mock.patch.object(vcsd.subprocess, "run", side_effect=AssertionError("ran a command")):
            for c in (("format",), ("list",), ("put", 0, "x"), ("use", 8, 0)):
                self.refused(c[0], "/dev/diskFAKE".replace("FAKE", "999"), *c[1:])
            self.refused("format", "/dev/disk999s1")

    def test_format_needs_the_typed_name(self):
        img = self.p("dev.img")
        open(img, "wb").write(b"\x55" * 1024)
        real = open
        with mock.patch.object(vcsd, "disk_info", return_value=CARD), mock.patch("builtins.input", return_value="yes"), \
             mock.patch("builtins.open", side_effect=lambda p, *a, **k: real(img, *a, **k)), \
             mock.patch.object(vcsd.subprocess, "run", side_effect=AssertionError("ran a command")):
            self.refused("format", "/dev/disk999")
        self.assertEqual(real(img, "rb").read(), b"\x55" * 1024)

    def test_image_file(self):
        c = self.p("c.img")
        run("format", c, "--images", 2)
        run("put", c, 1, self.p("a.d64"), "--protect")
        run("use", c, 9, 1)
        run("get", c, 1, self.p("b.d64"))
        self.assertEqual(open(self.p("b.d64"), "rb").read(), self.d64)
        h = open(c, "rb").read(512)
        self.assertEqual((h[:12], h[256:258]), (b"VC1541SD\x01\x02\xff\x01", b"\0\x03"))
        self.refused("put", c, 2, self.p("a.d64"))        # no such image
        self.refused("get", c, 0, self.p("n.d64"))        # empty image
        self.refused("use", c, 8, 0)
        self.refused("list", self.p("a.d64"))             # no mark
        self.refused("format", self.p("a.d64"))           # other data
        self.assertEqual(open(self.p("a.d64"), "rb").read(), self.d64)


if __name__ == "__main__":
    unittest.main()
