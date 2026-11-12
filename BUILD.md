# T5810 Build and Simulation

Status (2026-11-12): the build works with GHDL 6.0.0 and `--std=08`. All 34 suite test cases implemented in phase 1 pass, and the five legacy test runs pass. The other 96 suite test cases are not implemented yet; see `PLAN.md`.

## Tools

| Tool | Location | Notes |
|------|----------|-------|
| GHDL 6.0.0 (LLVM backend) | `/Users/lionel/ghdl/bin/ghdl` | Not on `PATH`. `/opt/homebrew/bin/ghdl` is a dangling symlink, so do not use it. The runner uses `ghdl` on `PATH` if present, otherwise this path. |

## Repository layout (T5810/)

| Path | Contents |
|------|----------|
| `src/LH5810_pkg.vhd`, `src/LH5810.vhd` | Package `LH5810_PKG` and DUT entity `LH5810` (architecture `RTL`). |
| `tb/LH5810/tbLH5810.vhd` | Top-level testbench `tbLH5810`. Instantiates the DUT, the verification components and `TestCtrl_LH5810`, and connects the observation and drive ports of the test controller. |
| `tb/LH5810/tb_configs.vhd` | One VHDL configuration per test run (`cfg_S01`, `cfg_S12`, … `cfg_TC_004`). |
| `tb/TestCtrl/LH5810_TbPkg.vhd` | Shared constants: RS addresses, test values, `PortPins`. |
| `tb/TestCtrl/TestCtrl_LH5810.vhd` | Entity `TestCtrl_LH5810` with its legacy architecture `UartTest1`. |
| `tb/TestCtrl/TC_LH5810_S01.vhd` | Section 1 (CPU interface), test cases 100–117. |
| `tb/TestCtrl/TC_LH5810_S12.vhd` | Section 12 (data bus), test cases 1200–1203. |
| `tb/TestCtrl/TC_LH5810_S13.vhd` | Section 13 (register map), test cases 1301–1307. |
| `tb/TestCtrl/TC_LH5810_S14.vhd` | Section 14 (operation decode), test cases 1400–1405. |
| `tb/TestCtrl/TC_001.vhd` … `TC_004.vhd` | Legacy test architectures. They overlap the suite but have no suite IDs. |
| `tb/VC/` | Verification components: `vcPort`, `vcUartTX`, `vcUartRX`, `vcCPUbus`, `vcLH5810Pins`. |
| `tb/TestCtrl%/` | Stale, untracked copy of part of `tb/TestCtrl/`. **Do not compile it.** |
| `tools/run_tests.sh` | The regression runner. |
| `vendor/OsvvmLibraries/` | OSVVM git submodule. Read-only for the build. |

## Running the tests

```sh
tools/run_tests.sh                    # all section runs and legacy runs
tools/run_tests.sh S01                # one section run: its test case IDs
tools/run_tests.sh TC_002             # one legacy run
tools/run_tests.sh -r                 # also rebuild the OSVVM libraries
```

The runner compiles OSVVM, the DUT and the testbench into `build/` (ignored by git). It then elaborates and runs one configuration per run.

- **Section runs** (`S01`, `S12`, `S13`, `S14`) report one verdict per suite test case ID. The IDs come from the OSVVM alerts file of the run, so a test case is reported as passed only if its own alert ID has no errors.
- **Legacy runs** (`UartTest1`, `TC_001` … `TC_004`) report one verdict per run.
- The summary lists the suite test cases from `doc/LH5810_Test_Specification_Suite.md` that were not run in the selection.

Exit status is 0 only when every test case that ran passed.

## Build steps

The runner is the reference for the exact commands. In outline:

1. **OSVVM `osvvm` library:** the files listed in `osvvm/osvvm.pro`, in order. The `deprecated/` variants are used for `--std=08`.
2. **OSVVM `osvvm_common` library:** the files listed in `Common/src/build.pro`, in order, with the same `deprecated/` branches.
3. **DUT:** `src/LH5810_pkg.vhd` and `src/LH5810.vhd`, into both `LH5810` and `work`, because the testbench uses `library LH5810;` and `entity work.LH5810(RTL)`.
4. **Testbench:** the package, the verification components, the test architectures, `tbLH5810.vhd` and `tb_configs.vhd`, into `work`.
5. **Run:** `ghdl -e` on `cfg_<run>`, then `ghdl -r --stop-time=500ms`.

All options: `--std=08 -frelaxed`. OSVVM prints many `-Whide` warnings; they are harmless.

## Results

Run on 2026-11-12, GHDL 6.0.0, `--std=08`.

| Run | Test cases | Result |
|---|---|---|
| `S01` | 100–105, 107–117 (17) | all pass |
| `S12` | 1200–1203 (4) | all pass |
| `S13` | 1301–1307 (7) | all pass |
| `S14` | 1400–1405 (6) | all pass |
| `UartTest1` | legacy, 694 checks | pass |
| `TC_001` … `TC_004` | legacy | pass |

TC-LH5810-106 (F write) and TC-LH5810-1300 (F writable) are deferred to phase 8, because F has no observable effect before the modulation functions are implemented.

### Fault injection

Each intended fault was injected into a copy of the RTL, then the four section runs were run. The table lists the test cases that failed.

| Injected fault | Failing test cases |
|---|---|
| PΦ latch on the high level instead of the falling edge | 1404 |
| OPA and OPB write decode swapped | 100, 101, 113, 1305, 1400 |
| Divider reset (RS=0100) does nothing | 117 |
| Read of U also resets the divider | 1405 |
| Read of U does not clear RD | 102, 1400, 1401 |
| IF bit 2 (RD) writable by the CPU | 110 |

The old PΦ latch is caught only by 1404. TC-107 gives the same final OPC value either way. TC-1405 checks that neighbouring operations do not reset the divider; the reset itself is checked by TC-117.

## Known limits of the phase 1 tests

- **TC-109:** CL1 and SD1 are checked at their idle levels only, because the UART transmitter VC drives those pins.
- **TC-1202:** D0–D7 are checked for high impedance only in idle windows.
- **TC-1400:** the RS=0111 write (F) has no read check.
- **TC-104:** SD0 is sampled mid-cycle with a fixed 10 ns step from the start bit, with G = 00 (one step per ΦOS cycle).

## Testbench notes

- **Observation and drive through ports.** The test controller reads the DUT pins through `Obs_*` ports and drives PA_PULL, PB_PULL and IRQ through `Drv_*` ports. VHDL-2008 external names were tried first, but GHDL 6.0.0 fails on them: a signal assignment to an external name crashes the compiler, and an external read fails at run time with a null access.
- **Procedures inside the test process.** GHDL rejects architecture-level procedures that refer to the entity's ports directly. The section architectures therefore declare their test procedures inside the test process.
- **Pull-ups.** `PA_PULL` and `PB_PULL` default to weak `'H'`, so a port in output mode is not disturbed. Pin reads are converted with `to_x01` before comparison.
- **Settling after writes.** A pin is updated one clock after the write call returns, so each probe after a write waits one clock.
