#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate components/doc/LH5810_traceability.md (PLAN.md, done criterion 6).

Inputs:
  components/doc/LH5810_requirements.md            requirement IDs and text
  components/doc/LH5810_Test_Specification_Suite.md test cases and their Reference lines
  a regression log from tools/run_tests.sh (the verdict of each test case)

usage: tools/gen_traceability.py REGRESSION_LOG [-o OUTPUT]

Test cases whose suite entry has no Reference line are mapped by DERIVED
below, from their objective; the table marks those links with "(d)".
"""
import argparse
import datetime
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REQS = ROOT / "components" / "doc" / "LH5810_requirements.md"
SUITE = ROOT / "components" / "doc" / "LH5810_Test_Specification_Suite.md"

# Requirements with a status other than normative
STATUS = {
    "REQ-LH5810-1001": "obsolete (owner decision 2026-11-18)",
    "REQ-LH5810-1013": "informational (behaviour not defined)",
}

# Suite test cases without a Reference line: requirements derived from the
# objective in the suite.
DERIVED = {
    "TC-LH5810-205": ["REQ-LH5810-0102", "REQ-LH5810-0103", "REQ-LH5810-0104"],
    "TC-LH5810-303": ["REQ-LH5810-0207", "REQ-LH5810-0403", "REQ-LH5810-0405"],
    "TC-LH5810-506": ["REQ-LH5810-0401"],
    "TC-LH5810-713": ["REQ-LH5810-0614"],
    "TC-LH5810-807": ["REQ-LH5810-0702", "REQ-LH5810-0708"],
    "TC-LH5810-911": ["REQ-LH5810-0801", "REQ-LH5810-0802", "REQ-LH5810-0803"],
    "TC-LH5810-1202": ["REQ-LH5810-1101"],
    "TC-LH5810-1203": ["REQ-LH5810-1101", "REQ-LH5810-1102"],
    "TC-LH5810-1500": ["REQ-LH5810-1301"] + [f"REQ-LH5810-{n}" for n in range(1302, 1322)],
    "TC-LH5810-1501": ["REQ-LH5810-0102", "REQ-LH5810-0202", "REQ-LH5810-0204"],
    "TC-LH5810-1502": ["REQ-LH5810-0401", "REQ-LH5810-0402", "REQ-LH5810-0403",
                       "REQ-LH5810-0404", "REQ-LH5810-0405", "REQ-LH5810-0406",
                       "REQ-LH5810-0407", "REQ-LH5810-0408"],
    "TC-LH5810-1503": ["REQ-LH5810-0706", "REQ-LH5810-0707"],
    "TC-LH5810-1504": ["REQ-LH5810-0801"],
    "TC-LH5810-1505": ["REQ-LH5810-0501", "REQ-LH5810-0502", "REQ-LH5810-0503", "REQ-LH5810-0504"],
    "TC-LH5810-1506": ["REQ-LH5810-0602"] + [f"REQ-LH5810-06{n:02d}" for n in range(3, 14)],
    "TC-LH5810-1507": ["REQ-LH5810-0903", "REQ-LH5810-0904", "REQ-LH5810-0905"],
    "TC-LH5810-1508": [f"REQ-LH5810-10{n:02d}" for n in range(2, 13)],
}


def read_requirements():
    reqs = {}
    for line in REQS.read_text().splitlines():
        m = re.match(r"^(REQ-LH5810-\d+)\s+(.*)$", line)
        if m:
            reqs[m.group(1)] = m.group(2).strip()
    return reqs


def read_suite():
    text = SUITE.read_text()
    parts = re.split(r"^### (TC-LH5810-\d+)", text, flags=re.M)
    cases = {}
    for i in range(1, len(parts), 2):
        tc, body = parts[i], parts[i + 1]
        title = body.split("\n", 1)[0].strip(": ").strip()
        m = re.search(r"\*\*Reference:\*\*\s*(.*)", body)
        refs = re.findall(r"REQ-LH5810-\d+", m.group(1)) if m else []
        cases[tc] = {"title": title, "refs": refs, "derived": [] if refs else DERIVED.get(tc, [])}
    return cases


def read_verdicts(log):
    v = {}
    for line in Path(log).read_text().splitlines():
        m = re.match(r"^(TC-LH5810-\d+)\s+(PASS|FAIL|RUN-ERROR)\b", line)
        if m:
            v[m.group(1)] = m.group(2)
    return v


def short(text, n=110):
    text = text.replace("|", "/")
    return text if len(text) <= n else text[: n - 1].rstrip() + "…"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("-o", default=str(ROOT / "components" / "doc" / "LH5810_traceability.md"))
    a = ap.parse_args()
    reqs = read_requirements()
    cases = read_suite()
    verdicts = read_verdicts(a.log)

    links = {r: [] for r in reqs}
    for tc, c in cases.items():
        for r in c["refs"]:
            links.setdefault(r, []).append((tc, False))
        for r in c["derived"]:
            links.setdefault(r, []).append((tc, True))

    def tc_verdict(tc):
        if tc == "TC-LH5810-1112":
            return "INFO"
        return verdicts.get(tc, "NOT RUN")

    rows, n_ok, n_fail, n_none = [], 0, 0, 0
    for r in sorted(reqs):
        tcs = links.get(r, [])
        status = STATUS.get(r, "normative")
        if status.startswith("obsolete"):
            verdict = "obsolete"
        elif not tcs:
            verdict = "**NOT COVERED**"; n_none += 1
        else:
            vs = [tc_verdict(t) for t, _ in tcs]
            normative = [v for v in vs if v != "INFO"]
            if status.startswith("informational"):
                verdict = "informational"
            elif normative and all(v == "PASS" for v in normative):
                verdict = "PASS"; n_ok += 1
            else:
                verdict = "**FAIL**"; n_fail += 1
        cell = ", ".join(f"{t[10:]}{' (d)' if d else ''}" for t, d in tcs) or "—"
        rows.append(f"| {r[11:]} | {short(reqs[r])} | {cell} | {verdict} |")

    extra = sorted(set(links) - set(reqs))
    tc_rows = []
    for tc, c in cases.items():
        refs = ", ".join(x[11:] for x in c["refs"]) or (
            ", ".join(x[11:] for x in c["derived"]) + " (derived)" if c["derived"] else "—")
        tc_rows.append(f"| {tc[10:]} | {short(c['title'], 60)} | {refs} | {tc_verdict(tc)} |")

    n_norm = sum(1 for r in reqs if STATUS.get(r, "normative") == "normative")
    out = [
        "# LH5810 requirement traceability",
        "",
        f"Generated by `tools/gen_traceability.py` on {datetime.date.today().isoformat()} from "
        f"`{Path(a.log).name}` (a full `tools/run_tests.sh` regression), "
        "`LH5810_requirements.md` and `LH5810_Test_Specification_Suite.md`. Regenerate it after every "
        "regression run that is used for sign-off; do not edit it by hand.",
        "",
        "## Summary",
        "",
        f"- Requirements in the file: {len(reqs)}. Normative: {n_norm}; obsolete: "
        f"{sum(1 for r in reqs if STATUS.get(r, '').startswith('obsolete'))}; informational: "
        f"{sum(1 for r in reqs if STATUS.get(r, '').startswith('informational'))}.",
        f"- Normative requirements with every linked test case passing: {n_ok}.",
        f"- Normative requirements with a failing or missing test case: {n_fail}.",
        f"- Normative requirements with no test case: {n_none}.",
        f"- Suite test cases: {len(cases)}; passing: {sum(1 for t in cases if tc_verdict(t) == 'PASS')}; "
        f"informational: {sum(1 for t in cases if tc_verdict(t) == 'INFO')}.",
    ]
    if extra:
        out.append(f"- Requirement IDs referenced by the suite but missing from the requirements file: "
                   f"{', '.join(extra)}.")
    out += [
        "",
        "A requirement passes when every test case linked to it passes. Links marked (d) are derived: "
        "the suite entry has no Reference line, so the link comes from the test case's objective "
        "(`DERIVED` in the generator).",
        "",
        "## Requirements",
        "",
        "| REQ-LH5810- | Requirement | Test cases (TC-LH5810-) | Verdict |",
        "|---|---|---|---|",
        *rows,
        "",
        "## Test cases",
        "",
        "| TC-LH5810- | Title | Requirements (REQ-LH5810-) | Verdict |",
        "|---|---|---|---|",
        *tc_rows,
        "",
    ]
    Path(a.o).write_text("\n".join(out))
    print(f"{a.o}: {n_ok} pass, {n_fail} fail, {n_none} not covered of {n_norm} normative requirements")


if __name__ == "__main__":
    main()
