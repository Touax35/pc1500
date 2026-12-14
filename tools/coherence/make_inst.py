#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Make the instrumented copies of the PC-1500 simulation board in OUTDIR.

The copies add debug output ports (DBG_*) so that tb_coh.vhd can log every CPU
bus access. With --fix NAME (repeatable) they also apply the candidate fixes
that the coherence report describes:

  sc882g   SC882G display RAM indexed by the full 8-bit B address (0 to 255)
  rwstrobe LH5801 R/W held high in the last clock of each machine cycle
  posphase pOS high in the second half of each machine cycle
  pphi     LH5810 P-PHI tied to GND, as on the schematic
  pullup   weak pull-ups on the data bus (open bus reads FF)
"""
import argparse, os, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("repo"); ap.add_argument("outdir")
ap.add_argument("--fix", action="append", default=[])
a = ap.parse_args()
P = os.path.join(a.repo, "pc1500"); O = a.outdir
os.makedirs(O, exist_ok=True)

def rd(p): return open(p).read()
def must(s, old, new, what):
    if old not in s: sys.exit("make_inst: cannot apply " + what)
    return s.replace(old, new, 1)

s = rd(os.path.join(P, "rtl", "LH5801_core.vhd"))
i = s.index("    port (", s.index("entity LH5801_core")) + len("    port (")
s = s[:i] + "\n        DBG_CEN : out std_logic; DBG_WA : out std_logic;" + s[i:]
s = must(s, "    mem  <= me0_s or me1_s;", "    DBG_CEN <= cen; DBG_WA <= wa;\n    mem  <= me0_s or me1_s;", "debug ports")
if "rwstrobe" in a.fix:
    s = must(s, "    RWn  <= rw_s;", "    RWn  <= '1' when cen = '1' else rw_s;", "rwstrobe")
if "posphase" in a.fix:
    s = must(s, "if cnt = CLK_PER_POS - 1 then pos_r <= '1'; elsif cnt = HALF - 1 then pos_r <= '0'; end if;",
             "if cnt = HALF - 1 then pos_r <= '1'; elsif cnt = CLK_PER_POS - 1 then pos_r <= '0'; end if;", "posphase")
open(os.path.join(O, "LH5801_core.vhd"), "w").write(s)

s = rd(os.path.join(P, "LH5801.vhd"))
i = s.index("    port (") + len("    port (")
s = s[:i] + "\n        DBG_CEN : out std_logic; DBG_WA : out std_logic;" + s[i:]
s = must(s, "Pphi => Pphi);", "Pphi => Pphi, DBG_CEN => DBG_CEN, DBG_WA => DBG_WA);", "LH5801 ports")
open(os.path.join(O, "LH5801.vhd"), "w").write(s)

s = rd(os.path.join(P, "PC1500.vhd"))
i = s.index("    port (", s.index("entity PC1500")) + len("    port (")
s = s[:i] + "\n        DBG_CEN, DBG_WA, DBG_ME0, DBG_ME1, DBG_RWN : out std_logic;\n        DBG_AD : out std_logic_vector(15 downto 0); DBG_D : out std_logic_vector(7 downto 0);" + s[i:]
extra = "    DBG_ME0 <= me0; DBG_ME1 <= me1; DBG_RWN <= rwn; DBG_AD <= ad; DBG_D <= dbus;"
if "pullup" in a.fix:
    extra = "    dbus <= (others => 'H');\n" + extra
s = must(s, "            BFI    => bfi_in\n        );", "            BFI    => bfi_in,\n            DBG_CEN => DBG_CEN, DBG_WA => DBG_WA\n        );\n" + extra, "board ports")
if "pphi" in a.fix:
    s = re.sub(r"P_PHI    => pos,[^\n]*", "P_PHI    => '0',", s)
open(os.path.join(O, "PC1500.vhd"), "w").write(s)

s = rd(os.path.join(P, "SC882G.vhd"))
if "sc882g" in a.fix:
    s = must(s, "array (0 to 39)", "array (0 to 255)", "sc882g")
open(os.path.join(O, "SC882G.vhd"), "w").write(s)
