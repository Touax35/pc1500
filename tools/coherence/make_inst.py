#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Make the instrumented copies of the PC-1500 simulation board in OUTDIR.

The copies add debug output ports (DBG_*) so that tb_coh.vhd can log every CPU
bus access. With --fix NAME (repeatable) they also apply the candidate fixes
that the coherence report describes. The bus fixes rwstrobe and posphase
are gone: components/rtl/LH5801_core.vhd now makes the bus cycle of the LH5810 data
sheet (doc LH5801_bus_timing.md), which removes both problems.

  sc882g   no effect now: SC882G.vhd has the 80-word RAM and the B map (F1)
  pphi     LH5810 P-PHI tied to GND, as on the schematic
  pullup   weak pull-ups on the data bus (open bus reads FF)
"""
import argparse, os, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("repo"); ap.add_argument("outdir")
ap.add_argument("--fix", action="append", default=[])
a = ap.parse_args()
CS = os.path.join(a.repo, "components", "sim"); DP = os.path.join(a.repo, "devices", "pc1500", "sim"); O = a.outdir
os.makedirs(O, exist_ok=True)

def rd(p): return open(p).read()
def must(s, old, new, what):
    if old not in s: sys.exit("make_inst: cannot apply " + what)
    return s.replace(old, new, 1)

s = rd(os.path.join(a.repo, "components", "rtl", "LH5801_core.vhd"))
i = s.index("    port (", s.index("entity LH5801_core")) + len("    port (")
s = s[:i] + "\n        DBG_CEN : out std_logic; DBG_WA : out std_logic;" + s[i:]
s = must(s, "    mem  <=", "    DBG_CEN <= cen; DBG_WA <= wa;\n    mem  <=", "debug ports")
open(os.path.join(O, "LH5801_core.vhd"), "w").write(s)

s = rd(os.path.join(CS, "LH5801.vhd"))
i = s.index("    port (") + len("    port (")
s = s[:i] + "\n        DBG_CEN : out std_logic; DBG_WA : out std_logic;" + s[i:]
s = must(s, "Pphi => Pphi);", "Pphi => Pphi, DBG_CEN => DBG_CEN, DBG_WA => DBG_WA);", "LH5801 ports")
open(os.path.join(O, "LH5801.vhd"), "w").write(s)

s = rd(os.path.join(DP, "PC1500.vhd"))
i = s.index("    port (", s.index("entity PC1500")) + len("    port (")
s = s[:i] + "\n        DBG_CEN, DBG_WA, DBG_ME0, DBG_ME1, DBG_RWN : out std_logic;\n        DBG_AD : out std_logic_vector(15 downto 0); DBG_D : out std_logic_vector(7 downto 0);" + s[i:]
extra = "    DBG_ME0 <= me0; DBG_ME1 <= me1; DBG_RWN <= rwn; DBG_AD <= ad; DBG_D <= dbus;"
if "pullup" in a.fix:
    extra = "    dbus <= (others => 'H');\n" + extra
s = must(s, "            BFI    => bfi_in\n        );", "            BFI    => bfi_in,\n            DBG_CEN => DBG_CEN, DBG_WA => DBG_WA\n        );\n" + extra, "board ports")
if "pphi" in a.fix:
    s = re.sub(r"P_PHI    => pos,[^\n]*", "P_PHI    => '0',", s)
open(os.path.join(O, "PC1500.vhd"), "w").write(s)

# F1 (sc882g) is in SC882G.vhd now; the copy is unchanged.
open(os.path.join(O, "SC882G.vhd"), "w").write(rd(os.path.join(CS, "SC882G.vhd")))
