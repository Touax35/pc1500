# PC1500 Plan: Build and Pass the LH5810 Test Specification Suite

This plan takes the LH5810 RTL and testbench from today's state to a point where every test case in `components/doc/LH5810_Test_Specification_Suite.md` (version 2.0) is implemented, runs from one command, and passes.

## 1. Goal and done criteria

The suite defines **130 test cases** in 15 sections. The work is done when all of these hold:

1. Each of the 130 test cases exists as testbench code and reports under its own ID (`TC-LH5810-nnn`).
2. One command builds everything and runs the full regression with GHDL.
3. All test cases pass against `components/rtl/LH5810.vhd`. TC-LH5810-1112 is informational and has no pass/fail check.
4. Each test has been shown to fail against at least one deliberately broken copy of the RTL.
5. The coverage models of section 15 (TC-LH5810-1500 to 1508) reach their goals.
6. A traceability table maps every requirement ID to its test cases and their verdicts.

## 2. Rules for the work

- **Source of truth.** Where the suite, the requirements, the specification and `Technical_Reference_Manuals/lh5810.pdf` disagree, the PDF wins. Record each such case in the specification's "Open points" section, then align the test.
- **Test first.** Write the test from the suite and the specification, run it, and only then change the RTL. A test that fails is evidence of a gap; a reading of the RTL is not.
- **No unspecified behaviour in tests.** A test checks only what the PDF or a recorded decision defines.
- **Mutation check.** Before a test is counted as done, run it against a broken RTL copy and confirm it fails.
- **One phase, one or more commits.** Keep RTL changes and test changes in separate commits where practical.

## 3. Starting point

Verified on 2026-11-12 (see `BUILD.md`):

- OSVVM, the DUT and the testbench build with GHDL 6.0.0 and `--std=08`.
- Seven test architectures exist and pass. Only two carry suite IDs: TC-LH5810-100 and TC-LH5810-101.
- The older tests (`UartTest1`, `TC_001`–`TC_004`) overlap suite sections 1, 2, 3, 4, 6, 8 and 9 but do not report under suite IDs.

So 2 of 130 test cases are implemented. No test yet covers interrupts, wait control, reset behaviour, clock division timing, or modulation.

## 4. Decisions needed before the affected tests can be written

Each item blocks the listed test cases. D7, D8, D9 and D11 are decided by the project owner. For D1 to D6, D10 and D12, the recommendation below is what this plan assumes. Items D1 to D6 are already open points in the specification.

| # | Question | Blocks | Recommendation |
|---|---|---|---|
| D1 | Receive stop bits: one (REQ-0709) or two? The PDF gives no count for reception. | 805 | One, as the requirement says. |
| D2 | Transmit ratios Φ/1 and Φ/2 are in the PDF but have no requirement or test. | 905–910 | Add two test cases. Do not change the existing IDs. |
| D3 | Which pin carries the clock output enabled by G4? | 609, 1110 | CL0. |
| D4 | IF0/IF1 clear method: write 0? | 505 | Yes, plain write, as the requirements say. |
| D5 | INT latency has no value. | 500 | Check only that INT is asserted within a fixed bound, for example 2 ΦOS cycles, and record the bound. |
| D6 | RESET shorter than three ΦOS cycles. | 1112 | Informational run only. |
| D7 | **Decided:** INT is low after reset (REQ-1009, TC-1108). The RTL drives INT high when no interrupt is pending, so it must change. | 1108, 500–506 | Fix the RTL in phase 3. See the open question in section 9. |
| D8 | **Decided:** OPC latches on every PΦ falling edge. REQ-1312's "when the corresponding latch operation is selected" is not implemented. | 107, 401, 1404 | Fix the RTL in phase 1. Test 1404 then checks that OPC does not change on a PΦ edge with no latch operation selected, which is no longer a valid test. Mark 1404 as not applicable, or redefine it in phase 1. |
| D9 | **Changed 2026-12-13 (owner): ME1 is part of the chip select**, together with CS and the other select signals. ME0 is not used for chip select. Reason: on the PC-1500 board ROM reads in ME0 at F000-FFFF also match CS0 = AD12, CS1 = AD13, nCS2 = Y3, so with ME0 in the select the LH5810 and the ROM drove the data bus together. Was: ME0 in the select. | all CPU access | RTL changed to `CS0 and CS1 and (not nCS2) and ME1`; `vcCPUbus` now drives ME1 for the CPU register accesses (A16 = 0) and ME0 for A16 = 1; TC-712 and TC-713 watch DME1 and use W1. Before: the RTL decoded `CS0 and CS1 and (not nCS2) and ME0` (line 144). |
| D10 | Wait timing unit "t" (CPU clock period) against ΦOS in the testbench. | 701–713 | **Settled by the PDF (2026-11-18):** the diagram on p.76 marks t as one ΦOS period. |
| D11 | **Decided:** the verification plan's OSVVM package names are replaced by the packages in the vendored OSVVM (`CoveragePkg`, `ScoreboardPkg_slv`, `AlertLogPkg`, `RandomPkg`, `TbUtilPkg`, plus the regression script). Update the verification plan to match. | section 15 | Update `components/doc/LH5810_Verification Plan.md` in phase 10. |
| D12 | Coverage threshold. The verification plan says both "≥98%" and "100%". | 1500–1508 | 100% of the bins defined for section 15. |

## 5. Suspected RTL gaps

These came from reading `components/rtl/LH5810.vhd`. Each became real only when its test failed. Status at sign-off (2026-11-18) is in the table; the last four rows were found by the phase 10 coverage tests and the mutation sweep.

| Area | What the RTL does today | Requirement | Phase |
|---|---|---|---|
| PΦ latch | Samples `P_PHI` level on each ΦOS edge (line 317), not on the falling edge. Decided: latch on the PΦ falling edge (D8). | REQ-0303, 1312 | 1 |
| F register | Has a read path. lh5810.pdf p.72 says F is read/write at RS=0111, so the read is kept and TC-106/1300 use it. | REQ-0007, 1201 | 1 |
| Reset: divider | Clears the divider on RESET. | REQ-1012 | 3 |
| Reset: SD0, CL0 | SD0 is not driven until the first clock after reset. CL0 is high-Z when G4 = 0. | REQ-1010, 1011 | 3 |
| Reset: duration | Asynchronous, takes effect at once. No three-cycle condition. REQ-1001 is obsolete (2026-11-18), so this is not a gap. | REQ-1001 (obsolete) | — |
| IF0/IF1 set | Was set only when the matching MSK bit is 1. lh5810.pdf p.71 sets the flag on the edge; the mask gates only INT. Fixed in phase 10 (TC-1502 failed). | REQ-0402, 0403 | 10 |
| PB7 interrupt | Not limited to PB7 in input mode. | REQ-0405 | 4 |
| INT level | Idles high. Decided: INT is low after reset (D7). | REQ-1009 | 3 |
| Clock source | G3 = 1 only released CL0; the transmitter still ran from ΦOS. Fixed in phase 10: a second divider counts CL0 rising edges (TC-1505 failed). | REQ-0504 | 10 |
| Serial receive | Sampled SD1 on the CL1 **falling** edge, seen through ΦOS. U loaded one CL1 edge after the eighth bit. Both fixed in phase 7. | REQ-0704, 0707 | 7 |
| Modulation | F6, FX and FY were stored but unused. Fixed in phase 8. | REQ-0901–0906 | 8 |
| Wait control | One counter for tP and tA. WAIT was registered and active low, not `W0·ME0 + W1·ME1`. No self-access wait. Fixed in phase 9. | REQ-0601–0614 | 9 |
| DME0/DME1 | A two-cycle delayed copy of ME, with no precharge shaping. Fixed in phase 9. | REQ-0611–0613 | 9 |
| OPB input capture | A PB read did not load the input pins into OPB (OPA did). lh5810.pdf p.72: OPB "has the same function as the OPA register". Fixed in phase 10 (TC-300 failed). | REQ-0203 | 10 |
| IRQ/PB7 edge after reset | The edge samples were reset to 0, so IRQ held high across a reset set IF0 after it. The samples now follow the pins during reset. Fixed in phase 10 (TC-1508 failed). | REQ-0402, 1002 | 10 |

## 6. Testbench infrastructure (phase 0)

Needed before the test count can grow.

**Regression script.** Add `tools/run_tests.sh`, built from the scratch scripts used for `BUILD.md`:

- Build `osvvm` and `osvvm_common` once into a `build/` directory that git ignores.
- Build and run each test in its own directory.
- Read the OSVVM `DONE` line and the `*_alerts.yml` report. GHDL exits 0 even when a test reports errors.
- Print one line per test case ID and exit non-zero if any fails.
- Accept a test name to run a single test.

**Test selection.** Today `tbLH5810` binds to the last analysed architecture, and three files share the architecture name `TC_001`.

- Give every architecture a unique name that matches its file.
- Add one VHDL configuration per test and elaborate the configuration.
- Set a unique `SetTestName` in every test.

**Test organisation.** One file and one architecture per suite section, named `TC_LH5810_S01` to `S15`. Inside, one procedure per test case. Each procedure reports through its own alert ID, created with `NewID("TC-LH5810-nnn")`, so the report gives a verdict per test case.

**Shared package.** Add `components/tb/TestCtrl/LH5810_TbPkg.vhd` for the RS address constants (now copied into every test file), the `PortPins` function, and common helpers.

**Verification components.** Current limits and what each phase needs:

| Component | Limit today | Needed for |
|---|---|---|
| `vcPort` | Reads PA/PB/PC only. The drive (`SEND`) branch is commented out. | Driving PA/PB as inputs: 114, 116, 203, 302, 501 |
| Reset | Resolved in phase 2: `nResetCtl` from the pin VC (`CTRL_RESET`) is ANDed with the power-on reset. | 1100–1112 (duration checks, phase 3) |
| IRQ, INT | `IRQ` is a constant. `INT_OUT` is not observed. | 500–506 |
| `vcCPUbus` | Drives ME0 from the address. Never drives W0/W1. Ignores WAIT and DME. PΦ pulses only on a write to RS = 0000. | 107, 401, 700–713 |
| Clock monitor | None. | 600–610, 905–910, 1002–1004 |
| Serial frame decoder | `vcUartRX` returns bytes. It does not check start, stop-bit count, or bit timing. | 900–911 |
| CL0 driver | None, so no external clock. | 600 |
| High-Z checks | None on D, PA, PB. | 201, 204, 304, 1104–1106, 1202 |

**Housekeeping.**

- Delete or archive `components/tb/TestCtrl%/`.
- Retire `TC_001`–`TC_004` once TC-LH5810-100 to 103 replace them.
- Move the content of `UartTest1` into the suite sections it belongs to, then retire it.

## 7. Phases

Phases are ordered so that each one builds on verification components the earlier ones added. Each phase ends when its test cases pass, are mutation-checked, and are in the regression.

### Phase 0 — Decisions and infrastructure

**Status: done (2026-11-12), with the parts below deferred.**

Done:
- `tools/run_tests.sh` builds once, runs each test case, and prints one verdict per test case ID. It exits 1 on any failure. All seven existing test cases pass with the same counts as before.
- One VHDL configuration per test case in `components/tb/LH5810/tb_configs.vhd`, replacing reliance on the binding order.
- Unique architecture names: `TC_LH5810_100` and `TC_LH5810_101` replace the duplicate `TC_001`.
- Shared package `components/tb/TestCtrl/LH5810_TbPkg.vhd` with the RS addresses, test values and `PortPins`. The entity context makes it visible to every architecture.
- Distinct report names for `TC_001` to `TC_004`.
- `build/` is git-ignored by the root `.gitignore`.

Deferred, because the exit criterion does not need them:
- The one-file-per-section layout (`TC_LH5810_S01` to `S15`) and per-procedure alert IDs. These come with the phases that add the tests.
- Retiring `TC_001` to `TC_004`. They overlap the suite but have no full replacement yet.
- Deleting or archiving `components/tb/TestCtrl%/`. It is untracked and stale, and it is your call.

- Settle D7, D8 and D9 from the PDF. They affect every later phase.
- Build the regression script, configurations, shared package and per-section layout.
- Move TC-LH5810-100 and 101 into the new layout.
- **Exit:** `tools/run_tests.sh` runs the existing tests and reports per test case ID.

### Phase 1 — CPU interface, data bus, register map and decode

**Status: done (2026-11-12). 34 of 36 test cases implemented and passing at first; TC-106 and TC-1300 were added on 2026-11-18, so all 36 now pass.**

Implemented and passing (section runs `S01`, `S12`, `S13`, `S14`):
- 100–117 (18 of 18)
- 1200–1203 (4 of 4)
- 1300–1307 (8 of 8)
- 1400–1405 (6 of 6)

TC-LH5810-106 and TC-LH5810-1300 (F register) were first deferred to phase 8, on the grounds that F had no observable effect before modulation. They were added on 2026-11-18 using F readback: lh5810.pdf p.72 says F "can read/write data when the register is selected (0111)", although the operation table on p.74 lists only the write. Bit 7 is "X" in the PDF and is not checked. Mutation-checked: dropping F3 on write fails 106 and 1300; a G write that also loads F fails 106.

Decisions applied:
- **D8 (PΦ latch):** OPC is latched on the PΦ falling edge. The RTL samples PΦ on each ΦOS rising edge and latches D when PΦ has just fallen. The VC holds D for one more clock after PΦ falls.
- **TC-LH5810-1404 redefined:** OPC does not change while PΦ is high. A monitor process counts PC changes during PΦ high. The original requirement (latch only when a latch operation is selected) has no operation in the table.
- **D9 (chip select):** unchanged. ME0 stays in the chip select.

Changes to the testbench, from GHDL limits found on the way:
- Pin access moves into a dedicated VC, `components/tb/VC/vcLH5810Pins.vhd`, instead of ports on the test controller. The VC connects to the DUT pins and to IRQ and the pull-ups. The test controller reaches them only through transactions: `GET` and `CHECK` read a pin (`ParamToModel` selects it), and `SEND` drives IRQ, PA_PULL or PB_PULL. This replaces the `Obs_*` and `Drv_*` ports, because VHDL-2008 external names fail under GHDL 6.0.0. The VC also runs the pin monitors: PC changes while PΦ is high (TC-1404), and CL0 transitions with the time of the last one (TC-117, TC-1405). A sample offset sets how long after the clock edge the pins are read (TC-104, TC-1202). Status: `tbLH5810` and all test architectures use the VC. All 39 phase 1 test cases pass, and phase 2 adds 12 more (51 in total). TC-1404 was mutation-checked against the VC monitor. See `VC.md` for the OSVVM `Send` pitfall found during the change.
- Test procedures are declared inside each test process. GHDL rejects architecture-level procedures that refer to entity ports.
- The per-test-case verdicts come from the OSVVM alerts file, one alert ID per test case, created with `NewID`.
- TC-LH5810-100 and TC-LH5810-101 moved into `TC_LH5810_S01`. Their old architectures were removed.

Verified against faults: six injected faults each fail the intended test case (see `BUILD.md`). The old PΦ latch is caught only by 1404.

Known limits: TC-109 checks CL1 and SD1 at idle only; TC-1202 checks D0–D7 in idle windows only; TC-1400 does not check the F write.

| Suite section | Test cases |
|---|---|
| 1. CPU Interface & Register Access | 100–117 (18) |
| 12. Data Bus & External Interface | 1200–1203 (4) |
| 13. Functional Register Map | 1300–1307 (8) |
| 14. I/O Controller Operation Decode | 1400–1405 (6) |

- **Testbench:** PΦ control independent of the bus cycle; high-Z check on D; bus access with CS combinations other than 011 to prove non-selection.
- **RTL (expected):** chip select, PΦ falling-edge latch.
- Tests 102, 105, 117 and 1405 need serial reception, transmission and the divider. Write them here with the simplest stimulus and extend them in phases 5 to 7.
- **Exit:** 36 test cases pass.

### Phase 2 — Ports A, B and C

**Status: done (2026-11-12). All 12 test cases pass.** The reset tests use `CTRL_RESET` on the pin VC. Porting TC-203 found a real RTL gap: a port-A read did not load the input pins into OPA, which `lh5810.pdf` p.72 requires. Fixed in `components/rtl/LH5810.vhd`. Files: `TC_LH5810_S02.vhd`, `S03`, `S04`.

| Suite section | Test cases |
|---|---|
| 2. Port A | 200–205 (6) |
| 3. Port B | 300, 301, 304 (3) |
| 4. Port C & PΦ | 400–402 (3) |

- **Testbench:** `vcPort` drives PA/PB per bit; high-Z checks on PA/PB; reset under test control.
- 302 and 303 move to phase 4 with the other interrupt tests.
- **Exit:** 12 test cases pass.

### Phase 3 — Reset and initial states

**Status: done (2026-11-12). 12 test cases pass; TC-1112 is informational (logs only, no verdict).** RTL changes in `components/rtl/LH5810.vhd`: the divider is not reset (REQ-1012); SD0, INT and CL0 take their reset levels (high, low, low) while RESET is held (lh5810.pdf p.77). Mutation-checked: restoring the divider reset fails TC-1111, and removing the INT rule fails TC-1108. REQ-1001 (three-cycle reset condition) was made obsolete by the owner on 2026-11-18: the minimum is a condition on the RESET input, not a behaviour to implement. Reset stays asynchronous. TC-1100 now references REQ-1002 to 1004, and TC-1112 has no normative check.

| Suite section | Test cases |
|---|---|
| 11. Reset and Initial States | 1100–1112 (13) |

- **Testbench:** reset pulses of 1, 2, 3, 4 and more ΦOS cycles; pin-level checks during and after reset.
- **RTL (expected):** divider keeps its state; SD0 and CL0 reset levels; INT driven low after reset (D7); three-cycle reset condition.
- **Exit:** 12 test cases pass and 1112 runs without a verdict.

### Phase 4 — Interrupt controller

**Status: done. All 9 test cases pass. 500, 501 and 504–506 were done on 2026-11-13. TC-LH5810-502 (RD) was added in phase 7 (2026-11-15). TC-LH5810-503 (TD) was added on 2026-11-18. RD and TD are set only by hardware (REQ-0409), so 502 and 503 waited for a verified serial RX/TX path.** TC-503 sends a frame at Φ/128 with MSK3=1. It checks four things: INT asserts exactly 11 bit cells after the start bit appears on SD0, the mask gates INT but not TD, and a write to L clears TD and releases INT. Mutation-checked against three faults, which all fail 503: INT gated by MSK2 instead of MSK3, TD never set, and TD set one cell early (at the start of the second stop bit). TC-LH5810-302 and 303 moved here from section 3 (Port B interrupt part).

Files: `TC_LH5810_S05.vhd` (new), `cfg_S05` in `components/tb/LH5810/tb_configs.vhd`, `S05` added to `SECTION_RUNS` in `tools/run_tests.sh`.

RTL change in `components/rtl/LH5810.vhd`: PB7 rising edge sets IF1 only when PB7 is configured as input (`DDB_REG(7) = '0'`), per REQ-0403. Without this, TC-LH5810-303 fails (PB7 output toggling spuriously sets IF1/INT). The suspected gap that IF0/IF1 setting is gated on the mask bit (lines 264-269) remains open — REQ-0402/0403 say the flag is set on the edge, mask gates INT — but no phase-4 test fails because of it (TC-504 checks INT, not IF).

**D7 resolution (per owner):** INT is the MI input to the LH5801 and must be inactive until the first true interrupt request. INT is active-low (`INT_OUT='0'` = asserted). During reset `INT_OUT='0'` (REQ-LH5810-1009); after reset release with nothing pending, `INT_OUT='1'` (inactive, no spurious request to the CPU). No RTL idle-level change needed. The open question in section 9 is resolved.

**D5 latency bound:** INT asserts within 2 PHI_OS cycles of the source edge (recorded; tests measure with `wait_INT_assert(2, ...)`).

| Suite section | Test cases |
|---|---|
| 5. Interrupt Controller | 500–506 (7; 502/503 deferred) |
| 3. Port B (interrupt part) | 302, 303 (2) |

- **Testbench:** `PinDrive(PinsRec, DRV_IRQ, ...)` for controlled IRQ edges; `PinDrive(PinsRec, DRV_PB_PULL, ...)` for PB7 edges (strong '1' via x"FF", not 'H' — the RTL edge detector compares `PB(7) = '1'`); `Write/Read(CPURec, RS_MSK_REG/RS_IF_REG, ...)`; `PinGet(PinsRec, PIN_INT, ...)`; INT latency measured in PHI_OS cycles against the D5 bound.
- **RTL (expected):** PB7 source only in input mode (DDB direction check added); INT polarity per D7 (inactive after reset, low on interrupt).
- **Mutation checks:** INT stuck high fails 500/501/504/505/506/302; PB7 direction check removed fails 303; IF clear by write disabled fails 505/506. See `BUILD.md` for fault-injection details.
- **Exit:** 7 test cases pass (502/503 enabled in phases 7/6, bringing phase-4 total to 9).

### Phase 5 — Clock source and divider

| Suite section | Test cases |
|---|---|
| 6. Clock Source & Divider | 600–610 (11) |

**Status: done (2026-11-13). All 11 test cases implemented and passing.**

Files: `TC_LH5810_S06.vhd` (new), `cfg_S06` in `components/tb/LH5810/tb_configs.vhd`, `S06` added to `SECTION_RUNS` and the compile list in `tools/run_tests.sh`.

- **Testbench:** the tests count CL0 transitions over a window of ΦOS cycles (`Q_CL0_TOGGLES`). A window of W = 8d cycles gives 16 transitions for divide-by-d, accepted within ±1. TC-610 times the first transition after the divider reset (64 ±2 cycles).
- **External CL0 source:** `vcLH5810Pins` gains `CL0Src`, a free-running generator enabled by `SEND_CL0_EN` with its half-period set by `SEND_CL0_HALF` (`CTRL_CL0_EN` and `CTRL_CL0_HALF` in `LH5810_TbPkg`). TC-600 uses it.
- **Limit of TC-600:** it shows that G3=1 selects the external source at the pin, but not that the controller clock follows CL0 internally. That is visible only through serial frames, so the controller-follows-source part is checked in phase 6. The current RTL divider always uses ΦOS, so that part is likely to fail when phase 6 runs.
- **RTL:** no RTL change for this phase yet.
- **Run time:** the Φ/4096 test (608) runs 32768 cycles, about 0.33 ms of simulation time. The whole section is under 1 ms, well inside the 500 ms default stop time.
- **Exit:** 11 test cases pass.

### Phase 6 — Serial transmission

| Suite section | Test cases |
|---|---|
| 9. Serial Data Transmission | 900–911 (12) |

- **Testbench:** frame decoder that checks one start bit, eight data bits, two stop bits, and bit timing against the selected ratio.
- Add the two test cases from D2 if accepted.
- **Exit:** 12 test cases pass.

**Status: completed (2026-11-13). All 12 spec cases (TC-LH5810-900 to 911) pass.**

Files created/modified:
- `TC_LH5810_S09.vhd` - architecture only. Frame decoder samples SD0 on each CL0 falling edge and checks start, eight data bits, two stop bits, TD and bit timing (d × 10 ns).
- `TestCtrl_LH5810.vhd`, `tbLH5810.vhd` - new `SD0Obs` and `CL0Obs` ports on the test controller, wired to the DUT pins. Other sections ignore them. This is an exception to the pin-VC rule in Phase 2. See `BUILD.md`, "Pin access" and "Deviations".
- `tb_configs.vhd` - Configuration `cfg_S09` referencing `TC_LH5810_S09`
- `tools/run_tests.sh` - S09 added to SECTION_RUNS and to the compile list

Divisors: 900 to 904 run at Φ/1. 905 to 910 run at Φ/128, Φ/256, Φ/512, Φ/1024, Φ/2048 and Φ/4096, the RTL's G2:G0 codes. There is no Φ/4, Φ/8 or Φ/16 in the hardware.

Extension: 900 to 904 repeated at Φ/2 as `EXT-LH5810-900 Φ/2` and so on. The runner does not count these. Their affirmations are included in the sim total, and the sim passes.

### Phase 7 — Serial reception

**Status: done (2026-11-15). 9 of 9 test cases pass: TC-LH5810-800 to 807, and TC-LH5810-502 (RD interrupt source, deferred from phase 4). Full regression: 97 suite test cases and the five legacy runs pass.**

| Suite section | Test cases |
|---|---|
| 8. Serial Data Reception | 800–807 (8) |
| 5. Interrupt Controller | 502 (1) |

Files:
- `components/tb/TestCtrl/TC_LH5810_S08.vhd` - new, architecture only. A second process sends the frames, so the test process can read IF and U while a frame is on the wire.
- `components/tb/TestCtrl/TC_LH5810_S05.vhd` - TC-LH5810-502 added.
- `components/tb/VC/vcUartTX.vhd` - two modes selected by the `Param` of `Send`: glitch frame and idle clocks. A `Send` without `Param` is unchanged.
- `components/tb/LH5810/tbLH5810.vhd` - `StreamTxRec.ParamToModel` widened to two bits.
- `components/tb/LH5810/tb_configs.vhd`, `tools/run_tests.sh` - `cfg_S08`; S08 in `SECTION_RUNS` and in the compile list.

RTL change in `components/rtl/LH5810.vhd` (receive block), per `lh5810.pdf` p.76–77 and the SD1 setup and hold timing on p.83:
- SD1 is sampled on the CL1 **rising** edge (was the falling edge).
- Start is an SD1 1→0 change while idle (was SD1 low on a CL1 falling edge). The first CL1 rising edge after it falls in the start bit and is not shifted in.
- RD is reset on that start-bit clock, so it is low for the eight data bits. The PDF p.77 diagram shows RD undefined during the start bit.
- U and RD are set on the eighth data sample (was one CL1 edge later).

- **Testbench:** glitch frames invert SD1 from 5 ns before to 15 ns after each data-bit CL1 falling edge. A falling-edge receiver reads the inverted byte (TC-801). Idle clocks (ten CL1 cycles with SD1 = 1) show that clocks alone do not start a reception (TC-800). IF and U are read at fixed offsets inside the frame for 803, 804 and 807.
- **Mutation checks:** ten faults in the receive block and one in the INT equation, each caught. The RTL before this phase failed 801, 803, 804 and 807, and passed 800, 802, 805 and 806. See `BUILD.md`.
- **Regression baseline:** before this phase was finished, every run failed at elaboration. The cause was a `cfg_S08` whose architecture was not in the compile list; see `BUILD.md`, "Configurations". With that fixed, the 93 cases of 2026-11-13 passed again before the RTL was changed.

| Case | What it checks |
|---|---|
| 800 | CL1 clocks with SD1 = 1 do not start a reception (RD and U unchanged). After SD1 1→0 the receiver leaves idle: RD goes from 1 to 0 and the byte is received. |
| 801 | Glitch frames: the byte is still correct. |
| 802 | 00, FF, AA, 55, random bytes, and one bit set or clear in each position. |
| 803 | U keeps the previous byte after seven data bits and holds the new byte after the eighth. |
| 804 | RD is 0 after seven data bits and 1 after the eighth. |
| 805 | Two frames back to back (one stop bit) are both received. A frame after a longer idle time is received. |
| 806 | Reading IF does not clear RD. Reading U does. |
| 807 | With RD = 1, a new frame gives RD = 0 in each of the eight data bits and RD = 1 at completion. |
| 502 | With MSK2 = 1, a completed reception asserts INT. MSK2 = 0 releases it while RD stays 1. Reading U releases it. |

- **Receive stop bits (specification open point 1): still open.** The PDF gives no count and the RTL does not check the stop bit. TC-805 shows that one stop bit is enough (two frames back to back) and that a longer idle time is accepted. It does not show that a missing stop bit is rejected, because no requirement or PDF text defines that.
- TC-LH5810-503 (TD interrupt source), left over from phase 6, was added on 2026-11-18 (see phase 4).
- **Exit:** 9 test cases pass.

### Phase 8 — Serial modulation

| Suite section | Test cases |
|---|---|
| 10. Serial Modulation / Cassette Interface | 1000–1005 (6) |

**Status: done (2026-11-18). All 6 test cases pass.** Full regression: 106 suite test cases and the five legacy runs pass.

- **Testbench:** `TC_LH5810_S10.vhd`, run `S10`.
  - The transmit clock is Φ/4096, so each bit cell holds at least three periods of the slowest carrier.
  - A cell monitor splits SD0 at the CL0 rising edges. It ignores 4 ΦOS cycles at each cell boundary and measures the SD0 rising-edge period inside each cell. An FX period decodes as 1, FY as 0, anything else as X.
  - The decoded frame must be start, 8 data bits LSB first, then 2 stop bits.
  - With FX = FY the equation reduces to SD0 = FX, so SD0 must be one unbroken carrier across the frame, cell boundaries included.
  - TC-1004 has a 5×5 `CoveragePkg` cross; a bin is covered only when its pair passed.
  - TC-1001 uses the frame drawn on lh5810.pdf p.69, data 0x16.
- **RTL changes** (`components/rtl/LH5810.vhd`):
  - The internal transmit data is now `SX0` (the PDF's SXO). The pin is `SD0 = SX0` when F6 = 0, and `SX0·FX + /SX0·FY` when F6 = 1.
  - FX and FY are taps of the internal divider: bits 5 to 9 for Φ/64 to Φ/1024.
  - The divider now counts on every ΦOS cycle. Before, it stopped when G selected Φ/1 or Φ/2.
- **Choices the PDF does not settle.** These are recorded in the specification's open points, items 10 to 13, and were approved by the owner on 2026-11-18:
  - F codes 101–111 give a steady 0.
  - FX and FY are 50 % duty square waves; the tests check only the period.
  - FX, FY and the transmit clock share one divider, so the RS=0100 operation also restarts FX and FY.
  - In modulated mode the idle line carries FX, as the equation gives for SX0 = 1.
- **Mutation-checked:** seven faults, each failing at least one case. See `BUILD.md`, fault injection (phase 8).
- **Exit:** 6 test cases pass.

### Phase 9 — WAIT controller and slow memory interface

| Suite section | Test cases |
|---|---|
| 7. WAIT Controller & Slow Memory Interface | 700–713 (14) |

**Status: done (2026-11-18). All 14 test cases pass.** Full regression: 120 suite test cases and the five legacy runs pass.

- **Timing source.** The timing was read from the diagrams on pp. 75, 76 and 84, and is written out in the specification (§3-4-2, "Timing derived from the diagrams").
  - t is one ΦOS period, so D10 is settled by the PDF.
  - WAIT is active high and rises with W0·ME0 + W1·ME1.
  - tP runs from the first ΦOS rising edge (R1) to a falling edge; DME rises there.
  - WAIT is released at R1 + tP + tA, on a rising edge.
  - The CPU samples WAIT on falling edges, so it sees tP + tA wait cycles, or one for an access to the controller itself.
- **Testbench:** `TC_LH5810_S07.vhd`, run `S07`.
  - `TestCtrl_LH5810` has new ports: `PhiObs`, `WaitObs`, `DME0Obs` and `DME1Obs` to observe, and `MemDrv` to drive W1 W0 ME1 ME0. `tbLH5810` ORs `MemDrv` with the CPU bus VC's ME and W outputs.
  - A monitor counts the ΦOS falling edges with WAIT high.
  - tP and tA are measured to the half cycle.
  - TC-700 has a 16-bin `CoveragePkg` model of the W/ME inputs.
  - For TC-712 and 713, the CPU bus VC holds each access while WAIT is high (new model option `OPT_HONOUR_WAIT`, off by default). Without it, the end of the access cut the wait short, and a self-access with the wrong length went unnoticed.
- **RTL changes** (`components/rtl/LH5810.vhd`):
  - A new wait controller: rising-edge count, tP end on the falling edge, a self-access target of one cycle, and no reset.
  - WAIT is now active high.
  - DME0/DME1 follow ME directly, except for the precharge hold during tP.
  - The old registered DME copy and the `in_wait` counter are removed.
- **Open points** 14 to 16 were added to the specification:
  - the length of the controller's own wait: one t, decided by the owner;
  - DME0 during a self-access with W0 active: it follows ME0, decided by the owner and checked by TC-713;
  - the WAIT polarity change.
- **Mutation-checked:** ten faults, each failing at least one case. See `BUILD.md`, fault injection (phase 9).
- **Exit:** 14 test cases pass.

### Phase 10 — Coverage and sign-off

| Suite section | Test cases |
|---|---|
| 15. Cross-Functional OSVVM Coverage | 1500–1508 (9) |

**Status: done (2026-11-18). All 9 test cases pass; all done criteria in section 1 hold.** Full regression: 129 suite test cases and the five legacy runs pass; TC-1112 is informational.

- **Coverage cases.** Each one runs in the section that already has its stimulus, so no machinery is duplicated:
  - 1500 in S14: the 20 operation-table entries, 4 hits each, drawn by OSVVM intelligent coverage and checked against a register reference model.
  - 1501 in S13: port × bit × direction, and port × representative pattern.
  - 1502 in S05: interrupt source × mask.
  - 1503 in S08 and 1504 in S09: receive and transmit patterns, plus data bit × value.
  - 1505 in S06: G3 × G2:G0, checked through transmitted frames.
  - 1506 in S07: G7:G5 × ME channel.
  - 1507 in S10: FX × FY.
  - 1508 in S11: seven reset configurations × seven pins, plus divider retention.

  A bin is sampled only when its check passed, and every model must reach 100 % (D12).
- **RTL gaps found and fixed (test first).** See section 5 for the details of each:
  - OPB input capture (TC-300);
  - IF0/IF1 set regardless of the mask (TC-1502);
  - the external CL0 transmit clock for G3 = 1 (TC-1505);
  - the IRQ/PB7 edge seen after a reset (TC-1508).
- **Random seeds.** `tools/run_tests.sh -s N` passes the generic `SEED` to every section, which seeds with `"Snn_N"`; each section logs its seed name. The full regression passes with seed variants 1, 2 and 3 as well as the default.
- **Mutation sweep** (done criterion 4). `tools/mutation_sweep.py` runs 84 single-fault mutants of `components/rtl/LH5810.vhd` through the full regression in private build directories. The first sweep left three mutants alive and one test case (TC-900) killed by none. Each finding was a weak test, not an RTL bug:
  - **TC-101** never deselected the chip. The CPU bus VC gains `OPT_SELECT`, and TC-101 now checks all 15 non-selecting CS0/CS1/CS2/ME0 combinations.
  - **TC-1111 and TC-1508** timed the divider through a pin-VC counter that counted the CL0 output being enabled, so dt was always 0 and the check could not fail. They now time real 0↔1 transitions on `CL0Obs`.
  - **TC-900** defined the start bit as the first 0, which made its check true by construction. It now also sends FF, where the start bit is the only 0.

  The final sweep kills all 84 mutants, and every normative test case fails on at least one of them (`components/doc/LH5810_mutation_report.md`).
- **Traceability** (done criterion 6). `tools/gen_traceability.py` writes `components/doc/LH5810_traceability.md` from the requirements, the suite and a regression log. All 145 normative requirements are linked to passing test cases. Seventeen suite cases have no Reference line; their links are derived from the objective and marked (d).
- **Verification plan** (D11). `components/doc/LH5810_Verification Plan.md` version 2.0 names the vendored OSVVM packages, describes the testbench as built, uses the 100 % goal (D12) and gives the per-block counts from the requirements file, which closes specification open point 9.
- **Exit:** all done criteria in section 1 hold.

## 8. Test case count by phase

| Phase | Test cases | Running total |
|---|---|---|
| 1 | 36 | 36 |
| 2 | 12 | 48 |
| 3 | 13 | 61 |
| 4 | 7 | 68 |
| 5 | 11 | 79 |
| 6 | 13 | 92 |
| 7 | 9 | 101 |
| 8 | 6 | 107 |
| 9 | 14 | 121 |
| 10 | 9 | 130 |

## 9. Risks

- **Open timing questions.** Wait control and INT latency depend on PDF diagrams that the specification has not fully transcribed. Phase 9 may need the timing settled before any test can be written.
- **Document conflicts.** The requirement counts in the verification plan and the audit workbook do not match the requirements file (specification, open points 8 and 9). Traceability in phase 10 uses the requirements file.
- **Simulation time.** Divider, serial and modulation tests at Φ/4096 are long. If the regression becomes slow, split it into a quick set and a full set.
- **RTL rework size.** Phases 8 and 9 add or replace substantial logic. Earlier tests guard against regressions, which is why the regression script comes first.
- **Tool limits.** The build uses OSVVM's `deprecated/` VHDL-2008 branch with GHDL 6.0.0. A coverage or report feature that needs VHDL-2019 may not be available.

## 10. Owner decisions (2026-11-12)

- **D7 (INT):** INT is low after reset. The RTL must change.
- **D8 (PΦ latch):** OPC latches on every PΦ falling edge.
- **D9 (chip select):** changed on 2026-12-13: ME1 is in the chip select, ME0 is not (see section 4). The earlier decision (ME0) is superseded. The mutation sweep, `components/doc/LH5810_mutation_report.md` and `BUILD.md` were not rerun and still refer to `cs_no_me0`.
- **D11 (packages):** use the packages in the vendored OSVVM, and update the verification plan to match.
- **Wait choices (2026-11-18):** specification open point 14: the controller's own wait is one t. Open point 15: during an access to the controller, W0/W1 have no effect and DME0/DME1 follow ME0/ME1.
- **Modulation choices (2026-11-18):** specification open points 10 to 13 are approved as implemented. Undefined F codes 101–111 give 0. FX and FY are 50 % square waves. FX, FY and the transmit clock share one divider, so RS=0100 also restarts FX and FY. In modulated mode the idle line carries FX.
- **REQ-1001 (2026-11-18):** obsolete. The three-cycle minimum on RESET is an input condition, not a behaviour to implement.
- **D1–D6, D12:** not yet confirmed by the owner. D10 is settled by the PDF (t is one ΦOS period, p.76). The recommendations in section 4 apply.

## 9. Open questions

1. **INT polarity.** The specification (line 492) calls INT active-low and open-drain. Under that reading, "INT low after reset" would mean an interrupt is asserted at reset. Confirm whether INT should be low at reset, or whether the requirement means something else.
2. **INT wording.** The owner wrote "the logical value is 0 at reset", which this plan reads as INT_OUT = '0' after reset, the same as "INT is low". The RTL drives INT_OUT = '1' when nothing is pending (line 495), so this is still a change to make.
