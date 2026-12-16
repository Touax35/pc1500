# LH5810/LH5811 Verification Plan (OSVVM Edition)

| **Document ID** | VP-LH5810-OSVVM-001 |
|-----------------|---------------------|
| **Version**     | 2.0                 |
| **Date**        | 2026-11-18          |
| **Framework**   | OSVVM (Open Source VHDL Verification Methodology), vendored in `vendor/OsvvmLibraries` |
| **Scope**       | RTL functional and timing verification of the LH5810/LH5811 I/O port controller (`components/rtl/LH5810.vhd`) |

**Change from version 1.0 (decision D11, `PLAN.md`).** Version 1.0 named OSVVM packages and classes that do not exist in OSVVM (`osvvm_pkg`, `CovModelPkg`, `CovFsmPkg`, `CovExprPkg`, `CovStatePkg`, `agent_tlm_generic`, `TestRunner`, `SequenceLibrary`, `Mailbox`, `Semaphore`). This version names the packages of the vendored OSVVM and describes the testbench as built. The coverage goal is 100 % of the defined bins (decision D12; version 1.0 said both 98 % and 100 %).

---

## 1. Overview and objectives

This plan defines how the LH5810 RTL is shown to meet the functional requirements (`LH5810_requirements.md`) and the behaviour in the specification (`LH5810_specification.md`). Where documents disagree, `lh5810.pdf` is authoritative.

Objectives:
- CPU register access, operation decode, data bus and flag lifecycle.
- Ports PA and PB (direction, high impedance, input capture into OPA/OPB) and port PC with the PΦ latch.
- Interrupt sources IRQ, PB7, RD and TD, the MSK mask and IF0/IF1 clear by CPU write.
- Clock source (G3), divider ratios (G2:G0), clock output (G4).
- WAIT controller timing (tP, tA), DME0/DME1 and the controller's own wait.
- Serial reception and transmission framing, RD/TD, and the cassette modulation equation.
- Reset pin states, register clearing and divider retention.

The test cases are those of `LH5810_Test_Specification_Suite.md` (130 cases, IDs TC-LH5810-nnn).

---

## 2. Testbench architecture

```
tbLH5810 (architecture TestHarness; generic SEED)
 ├─ DUT        : entity work.LH5810(RTL)
 ├─ vcCPUbus   : CPU bus (CS, RS, R/W, D, ME0/ME1, PΦ) — OSVVM AddressBusRecType
 ├─ vcLH5810Pins : pin observation and drive (IRQ, pull-ups, RESET, external CL0,
 │                 PΦ and CL0 monitors) — OSVVM StreamRecType
 ├─ vcUartTX   : serial frames on SD1/CL1 — StreamRecType
 ├─ vcUartRx, vcPort : legacy VCs
 └─ TestCtrl_LH5810 : one architecture per suite section (TC_LH5810_S01 … S14),
                      selected by a VHDL configuration cfg_Snn
```

- **Transactions.** Register access uses OSVVM `Read`, `Write` and `SetModelOptions` on `AddressBusRecType`. Pins use `Send`/`Get` on `StreamRecType` through helpers in `LH5810_TbPkg` (`PinGet`, `PinCheck`, `PinDrive`, `PinControl`, `QueryCount`).
- **Direct ports.** Checks that need sub-cycle timing read DUT pins through ports of `TestCtrl_LH5810`: `SD0Obs`, `CL0Obs` (serial transmission and modulation), and `PhiObs`, `WaitObs`, `DME0Obs`, `DME1Obs` with the drive port `MemDrv` (wait controller).
- **CPU WAIT.** `vcCPUbus` ignores WAIT by default. The model option `OPT_HONOUR_WAIT` makes it hold an access while WAIT is high, as the LH5801 does.
- **Verdicts.** Each test case reports under its own alert ID (`NewID("TC-LH5810-nnn")`) and checks with `AffirmIf` / `AffirmIfEqual`. The verdict of a test case is the error count of its alert ID in the OSVVM alerts report.
- **Regression.** `tools/run_tests.sh` builds OSVVM, the DUT and the testbench with GHDL (`--std=08`), runs each configuration and prints one verdict per test case. `-s N` selects a random seed variant.

### OSVVM packages used

| Purpose | Package (vendored OSVVM) |
|---|---|
| Alerts, logs, per-test-case verdicts | `AlertLogPkg`, `TranscriptPkg`, `ReportPkg` |
| Randomisation | `RandomPkg` (`RandomPType`, `InitSeed`, `RandSlv`) |
| Functional coverage | `CoveragePkg` (`CoverageIDType`, `NewID`, `AddBins`, `AddCross`, `GenBin`, `ICover`, `RandCovPoint`, `IsCovered`, `GetCov`) |
| Scoreboards (legacy runs) | `ScoreboardPkg_slv` |
| Clock and synchronisation | `ClockResetPkg` (`CreateClock`), `TbUtilPkg` (`BarrierType`, `WaitForBarrier`) |
| Transaction interfaces | `osvvm_common`: `AddressBusTransactionPkg`, `StreamTransactionPkg` (deprecated VHDL-2008 branch) |

---

## 3. Verification method by block

| Block | Method | Run |
|---|---|---|
| CPU interface and decode | Directed access to every operation-table entry; reference-model random sequence for coverage | S01, S12, S13, S14 |
| Ports A, B, C and PΦ | Direction, latch and external pin patterns; input capture into OPA/OPB; PΦ falling-edge latch with a PC monitor | S02, S03, S04, S13 |
| Interrupt controller | IRQ and PB7 edges, RD from received frames, TD from transmitted frames; every source with its mask 0 and 1 | S05 |
| Clock source and divider | CL0 transition counts per ratio; frames timed from ΦOS (G3 = 0) and from an external CL0 source (G3 = 1) | S06 |
| WAIT controller | W/ME driven directly; tP and tA measured to half a ΦOS period; WAIT sampled on ΦOS falling edges as the LH5801 does | S07 |
| Serial reception | Frames from vcUartTX at controlled offsets; RD read during and after the frame | S08 |
| Serial transmission | Frames decoded from SD0 at CL0 falling edges; bit timing checked | S09 |
| Cassette modulation | Carrier period measured in each bit cell; FX = FY checked as one unbroken carrier | S10 |
| Reset and initial states | RESET applied from the pin VC; pins checked while RESET is held and registers after it | S11 |

---

## 4. Coverage models (suite section 15)

Each coverage test case owns one or more `CoveragePkg` models. A bin is sampled only when the check of that stimulus passed, so a covered bin means a verified behaviour. Each test case ends with an `AffirmIf(IsCovered(...))`. Where the order matters little, OSVVM intelligent coverage (`RandCovPoint`) chooses the next point.

| Test case | Run | Model | Bins |
|---|---|---|---|
| TC-LH5810-1500 | S14 | Operation table of lh5810.pdf p.74 | 20 entries × 4 hits, random order, checked against a register reference model |
| TC-LH5810-1501 | S13 | Port × bit × direction; port × pattern | 32; 40 (00, FF, AA, 55, walking one, walking zero) |
| TC-LH5810-1502 | S05 | Interrupt source × mask bit | 8 × 2 hits |
| TC-LH5810-1503 | S08 | Receive pattern; data bit × value | 20; 16 |
| TC-LH5810-1504 | S09 | Transmit pattern; data bit × value | 20; 16 |
| TC-LH5810-1505 | S06 | G3 × G2:G0 | 16 |
| TC-LH5810-1506 | S07 | G7:G5 × ME channel | 16 |
| TC-LH5810-1507 | S10 | FX × FY | 25 |
| TC-LH5810-1508 | S11 | Reset configuration × pin; divider retained | 49; 1 |

TC-LH5810-700 (W/ME inputs, 16 bins) and TC-LH5810-1004 (FX × FY) also carry coverage models.

**Closure:** 100 % of the bins of every model (D12). Random choices use `RandomPkg` seeded per section (`seed_name` in `LH5810_TbPkg`); the regression is repeated with several seed variants (`tools/run_tests.sh -s N`).

---

## 5. Sign-off criteria

Sign-off holds when all of these are met (they are the done criteria of `PLAN.md`):

1. Every test case of the suite exists and reports under its own ID. TC-LH5810-1112 is informational and has no verdict.
2. `tools/run_tests.sh` builds and runs the full regression from one command.
3. All test cases pass, with the default seeds and with the seed variants.
4. Each test case fails against at least one deliberately broken copy of the RTL (`tools/mutation_sweep.py`).
5. Every coverage model of section 15 reaches 100 %.
6. The traceability table (`LH5810_traceability.md`, from `tools/gen_traceability.py`) shows every normative requirement linked to passing test cases.

A run fails when any test case reports an error or gives no verdict, or when a coverage model is below 100 %.

---

## 6. Tools and environment

| Category | Tool |
|---|---|
| Simulator | GHDL 6.0.0 (LLVM back end), `--std=08 -frelaxed` |
| OSVVM | vendored in `vendor/OsvvmLibraries`, VHDL-2008 (`deprecated/`) variants |
| Regression | `tools/run_tests.sh` |
| Fault injection | `tools/mutation_sweep.py` |
| Traceability | `tools/gen_traceability.py` |

---

## 7. Risks and mitigation

| Risk | Mitigation |
|---|---|
| Timing defined only by PDF diagrams (wait control, reception) | The readings are written out in the specification (§3-4-2) and the open points; tests check only what the PDF or a recorded decision defines |
| A check that cannot fail | Mutation sweep over the RTL; every test case must be killed by at least one mutant |
| Random sequences that miss a rare case | Directed checks for each requirement; coverage bins counted only on passing checks; seed variants |
| Long serial and modulation simulations | Bit cells sized to the slowest checked rate; full regression under two minutes |

---

## Appendix A: requirement blocks

Counts are from `LH5810_requirements.md` (147 IDs; REQ-LH5810-1207 and 1209 do not exist). Per-requirement links and verdicts are in `LH5810_traceability.md`.

| Block | IDs | Count |
|---|---|---|
| CPU interface and register access | 0001–0015 | 15 |
| Port A | 0101–0108 | 8 |
| Port B | 0201–0209 | 9 |
| Port C / PΦ | 0301–0304 | 4 |
| Interrupt controller | 0401–0409 | 9 |
| Clock source / divider | 0501–0514 | 14 |
| WAIT controller | 0601–0614 | 14 |
| Serial reception | 0701–0710 | 10 |
| Serial transmission | 0801–0811 | 11 |
| Serial modulation / cassette | 0901–0906 | 6 |
| Reset and initial states | 1001–1013 | 13 (1001 obsolete, 1013 informational) |
| Data bus | 1101–1102 | 2 |
| Functional register map | 1201–1213 | 11 |
| I/O operation decode | 1301–1321 | 21 |
| **Total** | | **147** |

*End of Verification Plan*
