# PC1500 Build and Simulation

Status (2026-11-18, sign-off): the build works with GHDL 6.0.0 and `--std=08`. The full regression passes: all 129 normative suite test cases in 14 sections, and the five legacy runs, with the default seeds and with seed variants 1 to 3. TC-1112 is informational. Every test case fails on at least one RTL mutant, and every normative requirement is linked to passing test cases; see `PLAN.md` phase 10.

## Tools

| Tool | Location | Notes |
|------|----------|-------|
| GHDL 6.0.0 (LLVM backend) | `/Users/lionel/ghdl/bin/ghdl` | Not on `PATH`. `/opt/homebrew/bin/ghdl` is a dangling symlink, so do not use it. The runner uses `ghdl` on `PATH` if present, otherwise this path. |

## Repository layout (PC1500/)

| Path | Contents |
|------|----------|
| `components/rtl/LH5810_pkg.vhd`, `components/rtl/LH5810.vhd` | Package `LH5810_PKG` and DUT entity `LH5810` (architecture `RTL`). |
| `components/tb/LH5810/tbLH5810.vhd` | Top-level testbench `tbLH5810` (architecture `TestHarness`). Instantiates the DUT, the verification components and `TestCtrl_LH5810`. Connects the DUT serial pins SD0 and CL0 to the test controller's `SD0Obs` and `CL0Obs` ports. |
| `components/tb/LH5810/tb_configs.vhd` | One VHDL configuration per test run (`cfg_S01`, `cfg_S09`, … `cfg_TC_004`). |
| `components/tb/TestCtrl/LH5810_TbPkg.vhd` | Shared constants: RS addresses, test values, `PortPins`. |
| `components/tb/TestCtrl/TestCtrl_LH5810.vhd` | Entity `TestCtrl_LH5810` (the ports every section uses). Its legacy architecture is `UartTest1`. |
| `components/tb/TestCtrl/TC_LH5810_S01.vhd` … `S06.vhd` | Sections 1 to 6 (CPU interface, reset, interrupts, wait, clock source and divider). Test cases 100–117, 200–205, 300–304, 400–402, 500–506, 600–610. |
| `components/tb/TestCtrl/TC_LH5810_S07.vhd` | Section 7 (WAIT controller and slow memory interface), test cases 700–713. |
| `components/tb/TestCtrl/TC_LH5810_S08.vhd` | Section 8 (serial reception), test cases 800–807. |
| `components/tb/TestCtrl/TC_LH5810_S09.vhd` | Section 9 (serial transmission), test cases 900–911. |
| `components/tb/TestCtrl/TC_LH5810_S10.vhd` | Section 10 (serial modulation), test cases 1000–1005. |
| `components/tb/TestCtrl/TC_LH5810_S11.vhd` | Section 11 (CPU bus and register access), test cases 1100–1112. |
| `components/tb/TestCtrl/TC_LH5810_S12.vhd` … `S14.vhd` | Sections 12 to 14 (data bus, register map, operation decode). Test cases 1200–1203, 1300–1307, 1400–1405. |
| `components/tb/TestCtrl/TC_001.vhd` … `TC_004.vhd` | Legacy test architectures. They overlap the suite but have no suite IDs. |
| `components/tb/VC/` | Verification components: `vcPort`, `vcUartTX`, `vcUartRX`, `vcCPUbus`, `vcLH5810Pins`. |
| `components/tb/tb_lh5801_lht.vhd`, `components/tb/lht/` | The Sail model's `.lht` cases for the LH5801 chip, run with `tools/lh5801_lht.sh`. See `components/tb/lht/README.md`. |
| `tools/run_tests.sh` | The regression runner. |
| `tools/mutation_sweep.py` | Fault injection: runs each RTL mutant through the full regression in a private build directory and writes a kill matrix. |
| `tools/gen_traceability.py` | Writes `components/doc/LH5810_traceability.md` from the requirements, the suite and a regression log. |
| `components/doc/LH5810_traceability.md`, `components/doc/LH5810_mutation_report.md` | Sign-off outputs of the two tools. |
| `vendor/OsvvmLibraries/` | OSVVM git submodule. Read-only for the build. Only its `osvvm` and `Common` submodules are checked out (see the README). |

## Running the tests

```sh
tools/run_tests.sh                    # all section runs and legacy runs
tools/run_tests.sh S09                # one section run: its test case IDs
tools/run_tests.sh TC_002             # one legacy run
tools/run_tests.sh -r                 # also rebuild the OSVVM libraries
tools/run_tests.sh -s 3                # random seed variant 3 (default 0: fixed seeds)
tools/mutation_sweep.py -j 5          # mutation sweep, 5 workers (about 35 minutes)
tools/gen_traceability.py build/regression.log   # traceability table from a saved run
```

The runner compiles OSVVM, the DUT and the testbench into `build/` (ignored by git). It then elaborates and runs one configuration per run.

- **Section runs** (`S01` … `S14`) report one verdict per suite test case ID. The IDs come from the OSVVM alerts file of the run, so a test case is reported as passed only if its own alert ID has no errors.
- **Legacy runs** (`UartTest1`, `TC_001` … `TC_004`) report one verdict per run.
- The summary lists the suite test cases from `components/doc/LH5810_Test_Specification_Suite.md` that were not run in the selection.

Exit status is 0 only when every test case that ran passed.

## Build steps

The runner is the reference for the exact commands. In outline:

1. **OSVVM `osvvm` library:** the files listed in `osvvm/osvvm.pro`, in order. The `deprecated/` variants are used for `--std=08`.
2. **OSVVM `osvvm_common` library:** the files listed in `Common/src/build.pro`, in order, with the same `deprecated/` branches.
3. **DUT:** `components/rtl/LH5810_pkg.vhd` and `components/rtl/LH5810.vhd`, into both `LH5810` and `work`, because the testbench uses `library LH5810;` and `entity work.LH5810(RTL)`.
4. **Testbench:** the package, the verification components, the test architectures, `tbLH5810.vhd` and `tb_configs.vhd`, into `work`.
5. **Run:** `ghdl -e` on `cfg_<run>`, then `ghdl -r --stop-time=500ms`.

All options: `--std=08 -frelaxed`. OSVVM prints many `-Whide` warnings; they are harmless.

## Results

Full regression run on 2026-11-18, GHDL 6.0.0, `--std=08`. Exit status 0. 134 passed, 0 failed (129 suite test cases and 5 legacy runs). The same with `-s 1`, `-s 2` and `-s 3`.

| Run | Test cases | Result |
|---|---|---|
| `S01` | 100–117 (18) | all pass |
| `S02` | 200–205 (6) | all pass |
| `S03` | 300, 301, 304 (3) | all pass |
| `S04` | 400–402 (3) | all pass |
| `S05` | 500–506, 302, 303, 1502 (10) | all pass |
| `S06` | 600–610, 1505 (12) | all pass |
| `S07` | 700–713, 1506 (15) | all pass |
| `S08` | 800–807, 1503 (9) | all pass |
| `S09` | 900–911, 1504 (13) | all pass |
| `S10` | 1000–1005, 1507 (7) | all pass |
| `S11` | 1100–1111, 1508 (13) | all pass |
| `S12` | 1200–1203 (4) | all pass |
| `S13` | 1300–1307, 1501 (9) | all pass |
| `S14` | 1400–1405, 1500 (7) | all pass |
| `UartTest1`, `TC_001` … `TC_004` | legacy | pass |

Not run, as the runner lists it (1 case):

- **Informational:** TC-LH5810-1112 (reset duration) logs only and has no verdict.

### Fault injection (phase 1)

Each intended fault was injected into a copy of the RTL, then the four phase 1 section runs were run. The table lists the test cases that failed.

| Injected fault | Failing test cases |
|---|---|
| PΦ latch on the high level instead of the falling edge | 1404 |
| OPA and OPB write decode swapped | 100, 101, 113, 1305, 1400 |
| Divider reset (RS=0100) does nothing | 117 |
| Read of U also resets the divider | 1405 |
| Read of U does not clear RD | 102, 1400, 1401 |
| IF bit 2 (RD) writable by the CPU | 110 |

The old PΦ latch is caught only by 1404. TC-107 gives the same final OPC value either way. TC-1405 checks that neighbouring operations do not reset the divider; the reset itself is checked by TC-117.

### Fault injection (phase 6)

Two checks were made on the S09 frame decoder:

- A Φ/128 frame checked with the Φ/256 divisor: TC-LH5810-905 fails (timing check, 1 error).
- Not done: a fault injected into the RTL serial transmitter. The S09 checks have not been run against a broken RTL copy.

### Fault injection (phase 7)

Each fault was injected into a copy of the RTL receive block, then S08 was run. TC-502 was checked with S05.

| Injected fault | Failing test cases |
|---|---|
| SD1 sampled on the CL1 falling edge | 801, 803, 804 |
| No start detection (any state starts a reception) | 800–807 |
| Start on the SD1 level instead of the 1→0 change | 800–807 |
| RD not reset on entering reception | 800, 807 |
| U not stored | 800–803, 805–807 |
| RD not set | 800, 802, 804–807 |
| Seven data bits instead of eight | 800–807 |
| MSB first | 800–803, 805–807 |
| Start-bit clock shifted in as data | 800–807 |
| Read of U does not clear RD | 804, 806 |
| RD removed from the INT equation | 502 |

The RTL before phase 7 (falling-edge sampling, U and RD one CL1 edge late) failed 801, 803, 804 and 807.

### Fault injection (2026-11-18: TC-503, 106, 1300)

Each fault was injected into a copy of `components/rtl/LH5810.vhd`, then S01, S05 and S13 were run.

| Injected fault | Failing test cases |
|---|---|
| INT gated by MSK2 instead of MSK3 for TD | 503 |
| TD never set | 105, 110, 503 |
| TD set one bit cell early (start of the second stop bit) | 503 |
| F3 not stored on an F write | 106, 1300 |
| A G write also loads F | 106 |

TC-106 and TC-1300 check F by readback (lh5810.pdf p.72). Bit 7 is "X" in the PDF and is not checked.

### Fault injection (phase 8)

Each fault was injected into a copy of `components/rtl/LH5810.vhd`, then S10 was run.

| Injected fault | Failing test cases |
|---|---|
| FX and FY swapped in the SD0 equation | 1001–1005 |
| F6 ignored, always modulated | 1000, 1001 |
| F6 ignored, never modulated | 1001–1005 |
| FX/FY code 000 gives Φ/32 instead of Φ/64 | 1001–1005 |
| FX/FY code 100 gives Φ/2048 instead of Φ/1024 | 1002–1005 |
| FY decoded from F4:F2 instead of F5:F3 | 1001–1005 |
| FY in antiphase to FX (same rate) | 1004, 1005 |

The antiphase fault is caught only by the FX = FY checks, which require SD0 to stay one clean carrier across the cell boundaries.

### Fault injection (phase 9)

Each fault was injected into a copy of `components/rtl/LH5810.vhd`, then S07 was run.

| Injected fault | Failing test cases |
|---|---|
| WAIT active low | 700–713 |
| tP for G7=0 and G7=1 swapped | 701–708, 710, 711 |
| tP + tA for G7:G5=001 is 10t instead of 9t | 702, 710, 711 |
| No one-cycle rule for an access to the controller | 712, 713 |
| One-cycle rule only when W0 = W1 = 0 | 713 |
| No DME0 precharge | 701–708, 710 |
| DME1 precharge gated by W0 | 711 |
| WAIT never released while the condition holds | 701–708, 710, 711 |
| W1·ME1 term missing | 700, 711 |
| Count one cycle late | 701–708, 710, 711 |
| DME0 precharge applied during an access to the controller with W0 = 1 (the behaviour before open point 15 was decided) | 713 |

The two self-access faults were missed until the CPU bus VC held its access while WAIT is high (`OPT_HONOUR_WAIT`). Before that, the end of the access cut the wait short.

### Mutation sweep (phase 10, sign-off)

`tools/mutation_sweep.py` applies 84 single faults to `components/rtl/LH5810.vhd`, one at a time, covering every block. It runs the full regression on each, and writes the kill matrix to `components/doc/LH5810_mutation_report.md`. Result: **84 of 84 mutants killed; each of the 129 normative test cases fails on at least one mutant.**

The first sweep found four weak tests. All were fixed before the final sweep:

| Finding | Fix |
|---|---|
| `cs_no_me0`, `cs_no_cs2` survived: no test ever deselected the chip | `vcCPUbus` option `OPT_SELECT`; TC-101 checks the 15 non-selecting CS0/CS1/CS2/ME0 combinations (no write, D undriven) |
| `div_reset_by_reset` survived: TC-1111 and TC-1508 measured dt = 0, because the pin-VC counter counted the CL0 output being enabled | S11 times real 0↔1 transitions on `CL0Obs`; TC-1508 measures straight after a short reset |
| TC-900 was killed by no mutant: the decoder takes the first 0 as the start bit | TC-900 also sends FF, where the start bit is the only 0 |

## Known limits

- **TC-109:** CL1 and SD1 are checked at their idle levels only, because the UART transmitter VC drives those pins.
- **TC-1202:** D0–D7 are checked for high impedance only in idle windows.
- **TC-1400:** the RS=0111 write (F) has no read check.
- **TC-104:** SD0 is sampled mid-cycle with a fixed 10 ns step from the start bit, with G = 00 (one step per ΦOS cycle).
- **S08 (phase 7):** IF and U are read at fixed offsets from the time the frame is requested, at least a quarter bit cell (about 1 µs at the VC's 8.68 µs cell) from any SD1 or CL1 edge. RD is not checked during the start bit, where the PDF p.77 diagram shows it undefined. One bit rate only.
- **TC-805:** the PDF gives no receive stop-bit count and the RTL does not check the stop bit. The test shows that one stop bit is enough and that more are accepted. Specification open point 1 is still open.
- **S09 (phase 6):** frames are decoded from the DUT pins, not checked against the RTL's internal state. Bit timing is checked as d × 10 ns between CL0 falling edges; SD0 is sampled 2 ns after each falling edge. The Φ/2 extension (`EXT-LH5810-900 Φ/2` … `904 Φ/2`) is not counted by the runner. Its affirmations are included in the sim total only.
- **S09 divisors:** the RTL's G2:G0 codes are Φ/1, Φ/2, then Φ/128 to Φ/4096. Φ/4, Φ/8 and Φ/16 do not exist in the hardware and are not tested.

## Testbench notes

### Pin access

- **Pins through the pin VC.** The test controller reaches the DUT pins only through `vcLH5810Pins` transactions: `GET` and `CHECK` read a pin, `SEND` drives IRQ, PA_PULL or PB_PULL. The VC also runs the pin monitors (PΦ edges for TC-1404, CL0 transitions for TC-117 and TC-1405). See `VC.md`.
- **Exception: SD0 and CL0 ports on the test controller (phase 6).** The S09 frame decoder samples SD0 once per CL0 falling edge. At Φ/1 a bit cell is one PΦ, so polled transactions cannot follow it. `TestCtrl_LH5810` therefore has input ports `SD0Obs` and `CL0Obs`, wired in `tbLH5810.vhd`. Only S09 reads them. The other sections ignore them.
- **External names are not used.** VHDL-2008 external names fail under GHDL 6.0.0. A signal assignment to an external name crashes the compiler. An external read fails at run time with a null access, even with a legal path. The architecture-qualified form `.tbLH5810(TestHarness).SD0` is rejected at compile time.

### Other

- **Procedures inside the test process.** GHDL rejects architecture-level procedures that refer to the entity's ports directly. The section architectures therefore declare their test procedures inside the test process.
- **Serial stimulus (phase 7).** `vcUartTX` takes a mode in the `Param` of `Send`: `"01"` glitch frame (each data bit inverted from 5 ns before to 15 ns after its CL1 falling edge), `"10"` idle clocks (ten CL1 cycles with SD1 = 1). A `Send` without `Param` gives the normal frame. `Send` returns at the end of the frame, so S08 sends from a second process (`SerialProc`) and reads IF and U from the test process during the frame.
- **Configurations.** Every configuration in `tb_configs.vhd` must name a compiled architecture. One that does not makes `ghdl -e` fail for every run, not only its own (`could not find design unit aspect`). A new section must be added to the compile list in `tools/run_tests.sh` together with its configuration.
- **Random seed.** S09 calls `RV.InitSeed("S09")` at the start of its process, as the other sections do. A run that exits with status 255 and no message was traced to an unresolved external name, not to the random seed.
- **Edge detection.** S09 detects a CL0 falling edge as `wait until CL0Obs = '1'` followed by `wait until CL0Obs = '0'`. This is equivalent to `'event`, and it is the form used since the ports replaced the external names. The `'event` form was not separately tested.
- **Pull-ups.** `PA_PULL` and `PB_PULL` default to weak `'H'`, so a port in output mode is not disturbed. Pin reads are converted with `to_x01` before comparison.
- **Wait controller ports (S07).** `TestCtrl_LH5810` has `PhiObs`, `WaitObs`, `DME0Obs`, `DME1Obs` (in) and `MemDrv` (out, W1 W0 ME1 ME0, default 0). `tbLH5810` drives the DUT's ME0, ME1, W0 and W1 as the OR of the CPU bus VC outputs and `MemDrv`. Sections other than S07 leave `MemDrv` at 0.
- **CPU bus VC and WAIT.** By default `vcCPUbus` ignores WAIT, so every register access has a fixed length. `SetModelOptions(CPURec, OPT_HONOUR_WAIT, true)` makes it sample WAIT on each ΦOS falling edge and add a cycle per high sample, as the LH5801 does. S07 turns it on only for TC-712 and 713.
- **Settling after writes.** A pin is updated one clock after the write call returns, so each probe after a write waits one clock.

## Deviations from the verification plan architecture

`components/doc/LH5810_Verification Plan.md` section 2 describes the target testbench: entity `tb_lh5810`, OSVVM TLM agents for driver and monitor, a `Scoreboard`, `CovFsmCovModel` and `CovExprCovModel` coverage, a sequence library, and a `new_test_runner`. Those names are not OSVVM packages; version 2.0 of the plan (2026-11-18, D11) describes the testbench as built. This table records how the as-built testbench differs from version 1.0.

| Plan | Implemented | Why |
|---|---|---|
| Top entity `tb_lh5810`, `dut_inst`, `tb_top` process | Top entity `tbLH5810`, architecture `TestHarness`. Each run is a configuration `cfg_<run>`. | The suite is split by section, one test architecture per file, so the top is shared and the architecture is chosen by configuration. |
| OSVVM TLM agents (`agent_tlm_generic`) for the bus and pins | OSVVM stream and address-bus records with the project VCs `vcCPUbus`, `vcLH5810Pins`, `vcUartTX`, `vcUartRX`, `vcPort`. | The existing VCs were already in place, and they give per-transaction logging. |
| `Scoreboard` for register and serial checks | Each check is an `AffirmIf` on a per-ID alert (`NewID("TC-LH5810-nnn")`). The S09 frame decoder compares the sampled frame against the expected byte, stop bits and timing in the test process. | The suite asks for a verdict per test case ID. A scoreboard would give one verdict for the whole run. |
| `CovFsmCovModel`, `CovExprCovModel` coverage (section 15) | `CoveragePkg` models in the sections that own the stimulus (TC-1500 to 1508); a bin is sampled only when its check passed. | `CoveragePkg` is the OSVVM coverage package; one model per test case keeps the verdict per ID. |
| Sequence library and `new_test_runner` | Each section's test process runs its procedures in order. No sequence library, no test runner. | Same as above. The runner is `tools/run_tests.sh`, outside the simulation. |
| Test-only signals observed via TLM | Pins through the pin VC, except SD0 and CL0 for S09 and S10, and ΦOS, WAIT, DME0, DME1 and the W/ME drive (`MemDrv`) for S07, which are ports. | The checks need sub-cycle timing that polled VC transactions cannot give. |
| Serial frame check by a monitor or independent decoder (TX-EDGE-001) | The S09 decoder runs in the test process and reads SD0 and CL0. There is no separate decoder component. | Keeps the frame check next to the test that needs it. |
| Cycle-accurate modulation reference model (TC-1005) | S10 checks the equation without modelling the divider phase: each bit cell must carry the FX period for a 1 and the FY period for a 0, and with FX = FY SD0 must be one unbroken carrier across the frame. | The phase of FX and FY against CL0 is internal to the divider and not defined by the PDF. |
