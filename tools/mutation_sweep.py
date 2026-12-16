#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Mutation sweep for the LH5810 RTL (PLAN.md, done criterion 4).

Each mutant is one small fault: a text replacement in components/rtl/LH5810.vhd. For
each mutant the script writes a mutated copy of LH5810.vhd and LH5810_pkg.vhd
into its own directory, runs the full regression on it with tools/run_tests.sh
(SRC_DIR and BUILD point at private directories, so rtl/ and build/
are never touched), and
records which suite test cases fail.

A mutant is "killed" when at least one suite test case fails or the run
gives no verdict. The report lists, for each suite test case, the mutants
that kill it, and the test cases that no mutant kills.

usage: tools/mutation_sweep.py [-j JOBS] [-o OUTDIR] [NAME ...]
  -j JOBS   parallel workers (default 4)
  -o OUTDIR output directory (default build/mutation)
  NAME      run only these mutants (default: all)

Writes OUTDIR/report.md and OUTDIR/results.json.
"""
import argparse
import concurrent.futures as cf
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "components" / "rtl"
RTL_FILES = ("LH5810.vhd", "LH5810_pkg.vhd")
RUNNER = ROOT / "tools" / "run_tests.sh"
SUITE = ROOT / "components" / "doc" / "LH5810_Test_Specification_Suite.md"

# (name, description, old text, new text). The old text must occur in
# components/rtl/LH5810.vhd; only its first occurrence is replaced.
MUTANTS = [
    # --- CPU interface and decode ---
    ("cs_no_me1", "chip select ignores ME1",
     "chip_select <= CS0 and CS1 and (not nCS2) and ME1;",
     "chip_select <= CS0 and CS1 and (not nCS2);"),
    ("cs_no_cs2", "chip select ignores /CS2",
     "chip_select <= CS0 and CS1 and (not nCS2) and ME1;",
     "chip_select <= CS0 and CS1 and ME1;"),
    ("d_drive_on_write", "D driven during writes too",
     "D_OE <= chip_select and RW;",
     "D_OE <= chip_select;"),
    ("d_never_hiz", "D never high impedance",
     "D_OE <= chip_select and RW;",
     "D_OE <= '1';"),
    ("g_write_rotated", "G write stores D rotated",
     "                            G_REG   <= D_I;",
     "                            G_REG   <= D_I(6 downto 0) & D_I(7);"),
    ("g_read_opc", "G read returns OPC",
     "                            d_out <= G_REG;",
     "                            d_out <= OPC_REG;"),
    ("msk_status_swapped", "MSK read: CL1 and SD1 swapped in the status nibble",
     "d_out <= CL1 & SD1 & PB_I(7) & IRQ & MSK_REG;",
     "d_out <= SD1 & CL1 & PB_I(7) & IRQ & MSK_REG;"),
    ("msk_write_bit3_lost", "MSK3 not stored",
     "MSK_REG <= D_I(3 downto 0);",
     "MSK_REG <= '0' & D_I(2 downto 0);"),
    ("if_rd_writable", "IF write also writes RD",
     "                            IF_REG(1) <= D_I(1);\n",
     "                            IF_REG(1) <= D_I(1);\n                            IF_REG(2) <= D_I(2);\n"),
    ("if_read_no_td", "IF read hides TD",
     "d_out <= \"0000\" & IF_REG;",
     "d_out <= \"00000\" & IF_REG(2 downto 0);"),
    ("dda_read_ddb", "DDA read returns DDB",
     "                            d_out <= DDA_REG;",
     "                            d_out <= DDB_REG;"),
    ("ddb_write_lost", "DDB write ignored",
     "                            DDB_REG <= D_I;",
     "                            null;"),
    ("opa_write_to_opb", "OPA write goes to OPB",
     "                            OPA_REG <= D_I;",
     "                            OPB_REG <= D_I;"),
    ("f_bit3_lost", "F3 not stored",
     "F_REG   <= D_I(6 downto 0);",
     "F_REG   <= D_I(6 downto 4) & '0' & D_I(2 downto 0);"),
    ("f_read_zero", "F read returns 0",
     "d_out <= '0' & F_REG;",
     "d_out <= (others => '0');"),
    ("u_read_keeps_rd", "U read does not clear RD",
     "                            IF_REG(2) <= '0';   -- reset RD",
     "                            null;"),
    ("u_read_wrong_data", "U read returns L",
     "                            d_out     <= U_REG;",
     "                            d_out     <= L_REG;"),
    # --- Ports ---
    ("pa_dir_inverted", "PA drives when DDA=0",
     "PA(i) <= pa_o(i) when pa_oe(i) = '1' else 'Z';",
     "PA(i) <= pa_o(i) when pa_oe(i) = '0' else 'Z';"),
    ("pb_dir_inverted", "PB drives when DDB=0",
     "PB(i) <= pb_o(i) when pb_oe(i) = '1' else 'Z';",
     "PB(i) <= pb_o(i) when pb_oe(i) = '0' else 'Z';"),
    ("pa_read_no_load", "PA read does not load OPA",
     "OPA_REG(i) <= to_x01(PA_I(i));",
     "null;"),
    ("pb_read_no_load", "PB read does not load OPB",
     "OPB_REG(i) <= to_x01(PB_I(i));",
     "null;"),
    ("pa_read_latch", "PA read returns OPA, not the pins",
     "                            d_out <= PA_I;",
     "                            d_out <= OPA_REG;"),
    ("pb_read_latch", "PB read returns OPB, not the pins",
     "                            d_out <= PB_I;",
     "                            d_out <= OPB_REG;"),
    # --- Port C and PΦ ---
    ("pc_bit0_stuck", "PC0 stuck low",
     "PC <= OPC_REG;",
     "PC <= OPC_REG(7 downto 1) & '0';"),
    ("opc_write_lost", "OPC write ignored",
     "                            OPC_REG <= D_I;\n                        when \"1001\"",
     "                            null;\n                        when \"1001\""),
    ("pphi_rising", "PΦ latch on the rising edge",
     "if (p_phi_r = '1') and (P_PHI = '0') then",
     "if (p_phi_r = '0') and (P_PHI = '1') then"),
    ("pphi_level", "PΦ latch while PΦ is high (level)",
     "if (p_phi_r = '1') and (P_PHI = '0') then",
     "if P_PHI = '1' then"),
    # --- Interrupts ---
    ("int_irq_unmasked", "IRQ interrupt not gated by MSK0",
     "(IF_REG(0) = '1' and MSK_REG(0) = '1') or",
     "(IF_REG(0) = '1') or"),
    ("int_pb7_unmasked", "PB7 interrupt not gated by MSK1",
     "(IF_REG(1) = '1' and MSK_REG(1) = '1') or",
     "(IF_REG(1) = '1') or"),
    ("int_rd_msk3", "RD interrupt gated by MSK3",
     "(IF_REG(2) = '1' and MSK_REG(2) = '1') or",
     "(IF_REG(2) = '1' and MSK_REG(3) = '1') or"),
    ("int_td_msk2", "TD interrupt gated by MSK2",
     "(IF_REG(3) = '1' and MSK_REG(3) = '1')      -- TD",
     "(IF_REG(3) = '1' and MSK_REG(2) = '1')      -- TD"),
    ("int_high_in_reset", "INT not low during reset",
     "RESET = '1' or                              -- low during reset",
     "false or"),
    ("if0_never", "IF0 never set",
     "IF_REG(0) <= '1';    -- IF0: IRQ rising edge",
     "null;"),
    ("if0_level", "IF0 set on the IRQ level",
     "if (IRQ = '1') and (irq_r = '0') then",
     "if IRQ = '1' then"),
    ("if0_needs_mask", "IF0 set only with MSK0=1",
     "if (IRQ = '1') and (irq_r = '0') then",
     "if (IRQ = '1') and (irq_r = '0') and (MSK_REG(0) = '1') then"),
    ("if1_any_dir", "IF1 set with PB7 as output",
     "if (PB_I(7) = '1') and (pb7_r = '0') and (DDB_REG(7) = '0') then",
     "if (PB_I(7) = '1') and (pb7_r = '0') then"),
    ("if1_never", "IF1 never set",
     "IF_REG(1) <= '1';    -- IF1: PB7 rising edge, input mode only",
     "null;"),
    ("if_clear_lost", "IF0/IF1 not writable",
     "                            IF_REG(0) <= D_I(0);\n                            IF_REG(1) <= D_I(1);",
     "                            null;"),
    ("edge_reset_false_edge", "IRQ sample forced low during reset (false edge)",
     "            irq_r <= IRQ;",
     "            irq_r <= IRQ and not RESET;"),
    # --- Clock source and divider ---
    ("div2_is_div4", "Φ/2 gives Φ/4",
     "                    serial_clk <= not serial_clk;\n                when \"010\"",
     "                    if clk_div_cnt(0) = '1' then serial_clk <= not serial_clk; end if;\n                when \"010\""),
    ("div128_is_256", "Φ/128 gives Φ/256",
     "if clk_div_cnt(5 downto 0) = \"111111\" then",
     "if clk_div_cnt(6 downto 0) = \"1111111\" then"),
    ("div4096_is_2048", "Φ/4096 gives Φ/2048",
     "if clk_div_cnt(10 downto 0) = \"11111111111\" then",
     "if clk_div_cnt(9 downto 0) = \"1111111111\" then"),
    ("div_reset_noop", "RS=0100 does not reset the divider",
     "                            clk_div_cnt <= (others => '0');\n                            ext_cnt",
     "                            null;\n                            ext_cnt"),
    ("div_reset_by_reset", "RESET clears the divider",
     "            -- The divider is not reset (lh5810.pdf p.77, REQ-LH5810-1012)",
     "            clk_div_cnt <= (others => '0');"),
    ("cl0_ignores_g4", "CL0 output not gated by G4",
     "else '0'        when G_REG(3) = '1' or G_REG(4) = '0'",
     "else '0'        when G_REG(3) = '1'"),
    ("cl0_hiz_in_reset", "CL0 not low during reset",
     "CL0_OE <=   '1'        when RESET = '1'",
     "CL0_OE <=   '0'        when RESET = '1'"),
    ("cl0_ignores_g3", "CL0 driven with G3=1",
     "else '0'        when G_REG(3) = '1' or G_REG(4) = '0'",
     "else '0'        when G_REG(4) = '0'"),
    ("ext_clock_ignored", "G3=1 does not use CL0",
     "               or ext_tick = '1' then",
     "               or false then"),
    ("ext_div2_is_div4", "external Φ/2 gives Φ/4",
     "when \"001\"  => mask := to_unsigned(1, 12);",
     "when \"001\"  => mask := to_unsigned(3, 12);"),
    # --- Serial transmission ---
    ("tx_data_inverted", "transmitted data inverted",
     "                        SX0 <= tx_shift(0);",
     "                        SX0 <= not tx_shift(0);"),
    ("tx_one_stop", "one stop bit",
     "                        SX0 <= '1';\n                        tx_state <= TX_STOP2;",
     "                        SX0 <= '1';\n                        tx_state <= TX_DONE;"),
    ("tx_start_high", "start bit high",
     "                        SX0 <= '0';\n                        tx_state  <= TX_DATA;",
     "                        SX0 <= '1';\n                        tx_state  <= TX_DATA;"),
    ("tx_seven_bits", "seven data bits",
     "                        if tx_bitcnt = 7 then",
     "                        if tx_bitcnt = 6 then"),
    ("td_not_cleared", "L write does not clear TD",
     "                            IF_REG(3) <= '0';   -- reset TD",
     "                            null;"),
    ("td_never", "TD never set",
     "                        IF_REG(3) <= '1';   -- set TD flag",
     "                        null;"),
    # --- Serial reception ---
    ("rx_msb_first", "received byte stored MSB first",
     "U_REG     <= SD1 & rx_shift(7 downto 1);",
     "U_REG     <= rx_shift(7 downto 1) & SD1;"),
    ("rx_falling", "SD1 sampled on the CL1 falling edge",
     "elsif (CL1 = '1') and (cl1_r = '0') then",
     "elsif (CL1 = '0') and (cl1_r = '1') then"),
    ("rx_start_level", "reception starts on the SD1 level",
     "if (SD1 = '0') and (sd1_r = '1') then",
     "if SD1 = '0' then"),
    ("rx_rd_not_reset", "RD not reset on entering reception",
     "                        rx_bitcnt <= 0;\n                        IF_REG(2) <= '0';",
     "                        rx_bitcnt <= 0;"),
    ("rx_rd_never", "RD never set",
     "                            IF_REG(2) <= '1';\n                            rx_state  <= RX_IDLE;",
     "                            rx_state  <= RX_IDLE;"),
    # --- Modulation ---
    ("mod_fx_fy_swapped", "FX and FY swapped in the SD0 equation",
     "else (SX0 and FX) or ((not SX0) and FY);",
     "else (SX0 and FY) or ((not SX0) and FX);"),
    ("mod_never", "F6 ignored, never modulated",
     "SD0 <= SX0 when F_REG(6) = '0'",
     "SD0 <= SX0 when true"),
    ("mod_always", "F6 ignored, always modulated",
     "SD0 <= SX0 when F_REG(6) = '0'",
     "SD0 <= SX0 when false"),
    ("mod_1024_is_2048", "FX/FY code 100 gives Φ/2048",
     "when \"100\"  => return cnt(9);",
     "when \"100\"  => return cnt(10);"),
    ("mod_fy_antiphase", "FY in antiphase",
     "FY <= mod_clock(F_REG(5 downto 3), clk_div_cnt);",
     "FY <= not mod_clock(F_REG(5 downto 3), clk_div_cnt);"),
    # --- Wait controller ---
    ("wait_active_low", "WAIT active low",
     "WAIT_OUT <= '1' when wait_trig = '1' and wait_state /= W_DONE else '0';",
     "WAIT_OUT <= '0' when wait_trig = '1' and wait_state /= W_DONE else '1';"),
    ("wait_tp_swapped", "tP for G7=0 and G7=1 swapped",
     "tp_whole <= 2 when G_REG(7) = '0' else 1;",
     "tp_whole <= 1 when G_REG(7) = '0' else 2;"),
    ("wait_n_001_10", "tP + tA for 001 is 10t",
     "9 when \"001\" | \"101\",",
     "9 when \"101\", 10 when \"001\","),
    ("wait_no_self", "no one-cycle wait for an access to the chip",
     "                target := 1;            -- one machine cycle for this chip",
     "                target := wait_n;"),
    ("wait_no_release", "WAIT never released",
     "WAIT_OUT <= '1' when wait_trig = '1' and wait_state /= W_DONE else '0';",
     "WAIT_OUT <= wait_trig;"),
    ("wait_no_w1", "W1·ME1 term missing",
     "wait_trig <= (W0 and ME0) or (W1 and ME1) or chip_select;",
     "wait_trig <= (W0 and ME0) or chip_select;"),
    ("wait_late", "count one cycle late",
     "elsif wait_k + 1 >= target then",
     "elsif wait_k >= target then"),
    ("dme_no_precharge", "no DME0 precharge",
     "    DME0 <= ME0 and not (W0 and precharge);",
     "    DME0 <= ME0;"),
    ("dme1_by_w0", "DME1 precharge gated by W0",
     "    DME1 <= ME1 and not (W1 and precharge);",
     "    DME1 <= ME1 and not (W0 and precharge);"),
    ("dme_precharge_on_self", "DME0 precharge during an access to the chip",
     "and chip_select = '0' else '0';",
     "else '0';"),
    # --- Reset ---
    ("rst_sd0_low", "SD0 low during reset",
     "            SX0         <= '1';          -- SD0 high during reset",
     "            SX0         <= '0';"),
    ("rst_dda_kept", "DDA not cleared by reset",
     "            DDA_REG <= (others => '0');   -- PA → input mode",
     "            null;"),
    ("rst_ddb_kept", "DDB not cleared by reset",
     "            DDB_REG <= (others => '0');   -- PB → input mode",
     "            null;"),
    ("rst_opc_kept", "OPC not cleared by reset",
     "            OPC_REG <= (others => '0');   -- PC → low level after reset",
     "            null;"),
    ("rst_g_kept", "G not cleared by reset",
     "            G_REG   <= (others => '0');",
     "            null;"),
    ("rst_msk_kept", "MSK not cleared by reset",
     "            MSK_REG <= (others => '0');",
     "            null;"),
    ("rst_if_kept", "IF not cleared by reset",
     "            IF_REG  <= (others => '0');",
     "            null;"),
    ("rst_f_kept", "F not cleared by reset",
     "            F_REG   <= (others => '0');",
     "            null;"),
    ("rst_opa_kept", "OPA not cleared by reset",
     "            OPA_REG <= (others => '0');",
     "            null;"),
]


def suite_ids():
    ids = re.findall(r"^### (TC-LH5810-\d+)", SUITE.read_text(), re.M)
    return [i for i in ids if i != "TC-LH5810-1112"]   # informational


def run_mutant(m, outdir, libdir):
    name, desc, old, new = m
    work = outdir / "work" / name
    if work.exists():
        shutil.rmtree(work)
    (work / "src").mkdir(parents=True)
    for name_ in RTL_FILES:
        shutil.copy(SRC / name_, work / "src" / name_)
    rtl = work / "src" / "LH5810.vhd"
    text = rtl.read_text()
    if old not in text:
        return {"name": name, "desc": desc, "status": "NOT-APPLIED", "failed": []}
    rtl.write_text(text.replace(old, new, 1))
    build = work / "build"
    build.mkdir()
    shutil.copytree(libdir, build / "lib")
    env = dict(os.environ, SRC_DIR=str(work / "src"), BUILD=str(build))
    p = subprocess.run([str(RUNNER)], env=env, capture_output=True, text=True)
    out = p.stdout + p.stderr
    (work / "run.log").write_text(out)
    if "COMPILE FAILED" in out:
        return {"name": name, "desc": desc, "status": "COMPILE-ERROR", "failed": []}
    failed = sorted(set(re.findall(r"^(TC-LH5810-\d+)\s+(?:FAIL|RUN-ERROR)", out, re.M)))
    runerr = re.findall(r"^(\S+)\s+RUN-ERROR", out, re.M)
    status = "KILLED" if failed or runerr else "SURVIVED"
    shutil.rmtree(build, ignore_errors=True)
    return {"name": name, "desc": desc, "status": status, "failed": failed, "run_errors": runerr}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("-j", type=int, default=4)
    ap.add_argument("-o", default=str(ROOT / "build" / "mutation"))
    ap.add_argument("names", nargs="*")
    a = ap.parse_args()
    outdir = Path(a.o)
    outdir.mkdir(parents=True, exist_ok=True)
    libdir = ROOT / "build" / "lib"
    if not (libdir / ".complete").exists():
        sys.exit("build/lib is missing: run tools/run_tests.sh once first")

    sel = [m for m in MUTANTS if not a.names or m[0] in a.names]
    results = []
    with cf.ThreadPoolExecutor(max_workers=a.j) as ex:
        futs = {ex.submit(run_mutant, m, outdir, libdir): m for m in sel}
        for f in cf.as_completed(futs):
            r = f.result()
            results.append(r)
            print(f"{r['status']:13s} {r['name']:24s} {' '.join(x[10:] for x in r['failed'])}", flush=True)
    results.sort(key=lambda r: [m[0] for m in MUTANTS].index(r["name"]))
    (outdir / "results.json").write_text(json.dumps(results, indent=1))

    ids = suite_ids()
    killers = {i: [r["name"] for r in results if i in r["failed"]] for i in ids}
    lines = ["# LH5810 mutation sweep", "",
             f"{len(results)} mutants: "
             f"{sum(r['status'] == 'KILLED' for r in results)} killed, "
             f"{sum(r['status'] == 'SURVIVED' for r in results)} survived, "
             f"{sum(r['status'] not in ('KILLED', 'SURVIVED') for r in results)} not run.", "",
             "## Mutants", "", "| Mutant | Fault | Result | Failing test cases |", "|---|---|---|---|"]
    for r in results:
        lines.append(f"| `{r['name']}` | {r['desc']} | {r['status']} | "
                     f"{', '.join(x[10:] for x in r['failed']) or '—'} |")
    unk = [i for i in ids if not killers[i]]
    lines += ["", "## Test cases", "",
              f"{len(ids) - len(unk)} of {len(ids)} normative suite test cases fail on at least one mutant "
              f"(TC-LH5810-1112 is informational and excluded).", ""]
    if unk:
        lines += ["Not killed by any mutant: " + ", ".join(unk), ""]
    lines += ["| Test case | Killed by |", "|---|---|"]
    for i in ids:
        lines.append(f"| {i} | {', '.join('`' + k + '`' for k in killers[i]) or '**none**'} |")
    (outdir / "report.md").write_text("\n".join(lines) + "\n")
    print(f"\nreport: {outdir / 'report.md'}")
    print(f"not killed: {' '.join(unk) if unk else 'none'}")


if __name__ == "__main__":
    main()
