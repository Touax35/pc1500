# T5810 Build and Simulation

Status: **the build works with GHDL 6.0.0 and `--std=08`, and all seven test architectures pass.** See [Results](#results).

## Tools

| Tool | Location | Notes |
|------|----------|-------|
| GHDL 6.0.0 (LLVM backend) | `/Users/lionel/ghdl/bin/ghdl` | Not on `PATH`. `/opt/homebrew/bin/ghdl` is a dangling symlink, so do not use it. |

## Repository layout (T5810/)

| Path | Contents |
|------|----------|
| `src/LH5810_pkg.vhd` | Package `LH5810_PKG`. |
| `src/LH5810.vhd` | DUT entity `LH5810`, architecture `RTL`. |
| `tb/LH5810/tbLH5810.vhd` | Top-level testbench `tbLH5810`. Instantiates the DUT, the VC models and `TestCtrl_LH5810`. |
| `tb/TestCtrl/TestCtrl_LH5810.vhd` | Entity `TestCtrl_LH5810` and its architecture `UartTest1`. |
| `tb/TestCtrl/TC*.vhd` | Six more architectures of `TestCtrl_LH5810`, one test each. |
| `tb/VC/` | Verification components: `vcPort`, `vcUartTX`, `vcUartRX`, `vcCPUbus`. |
| `tb/TestCtrl%/` | Stale, untracked copy of part of `tb/TestCtrl/`. **Do not compile it.** |
| `vendor/OsvvmLibraries/` | OSVVM git submodule. Read-only for the build. |

## Running the tests

```sh
tools/run_tests.sh                    # all seven test cases
tools/run_tests.sh TC-LH5810-101      # one test case
tools/run_tests.sh -r                 # also rebuild the OSVVM libraries
```

The script builds OSVVM, the DUT and the testbench into `build/` (ignored by git), then elaborates and runs one VHDL configuration per test case. It prints one verdict per test case and exits 1 if any test fails. Each configuration is in `tb/LH5810/tb_configs.vhd` and is named `cfg_<test ID with - replaced by _>`.

The rest of this file describes the same steps by hand.

## Build

Run from a scratch directory outside the repository. Nothing is written into the submodule.

```sh
GHDL=/Users/lionel/ghdl/bin/ghdl
R=/Users/lionel/Projects/CCLH5801/T5810
O=$R/vendor/OsvvmLibraries/osvvm
C=$R/vendor/OsvvmLibraries/Common/src
A="$GHDL -a --std=08 -frelaxed"
mkdir -p build && cd build
```

### 1. `osvvm` library

Order follows `osvvm/osvvm.pro`. For `--std=08` the VHDL-2019 packages are replaced by the stubs in `deprecated/`.

```sh
for f in IfElsePkg OsvvmTypesPkg SetGetBoundedGenericPkg SetGetBoundedPkg_Instances \
  OsvvmScriptSettingsPkg OsvvmScriptSettingsPkg_default OsvvmSettingsPkg OsvvmSettingsPkg_default \
  TextUtilPkg FileUtilPkg ResolutionPkg NamePkg OsvvmGlobalPkg CoverageVendorApiPkg_default \
  NameStorePkg TranscriptBasePkg \
  deprecated/LanguageSupport2019Pkg_c deprecated/FileLinePathPkg_c deprecated/AssertApiPkg_c \
  AlertLogPkg IdFifoPtPkg TbUtilPkg MessageListPkg SortListPkg_int RandomBasePkg RandomPkg \
  RandomProcedurePkg CoveragePkg CoveragePtPkg DelayCoveragePkg ResizePkg \
  deprecated/DynamicVectorPkg_IntV_c deprecated/DynamicVectorPkg_slv_c \
  ScoreboardGenericPkg ScoreboardPkg_IntV ScoreboardPkg_slv ScoreboardPkg_int \
  ScoreboardPkg_signed ScoreboardPkg_unsigned MemorySupportPkg MemoryGenericPkg MemoryPkg \
  TranscriptPkg ReportPkg deprecated/RandomPkg2019_c ClockResetPkg OsvvmContext
do $A --work=osvvm $O/$f.vhd || break; done
```

### 2. `osvvm_common` library

Order follows `Common/src/build.pro`, again taking the `deprecated/` branch.

```sh
for f in ModelParametersPtPkg ModelParametersSingletonPkg FifoFillPkg_slv \
  deprecated/StreamTransactionPkg deprecated/StreamTransactionArrayPkg \
  deprecated/AddressBusTransactionPkg deprecated/AddressBusTransactionArrayPkg \
  deprecated/AddressBusResponderTransactionPkg deprecated/AddressBusResponderTransactionArrayPkg \
  AddressBusVersionCompatibilityPkg InterruptGlobalSignalPkg \
  deprecated/InterruptHandler_c deprecated/InterruptHandlerComponentPkg_c \
  InterruptGeneratorBit InterruptGeneratorBitVti InterruptGeneratorComponentPkg OsvvmCommonContext
do $A --work=osvvm_common $C/$f.vhd || break; done
```

### 3. DUT

The testbench has `library LH5810;` and also instantiates `entity work.LH5810(RTL)`, so the DUT goes into both libraries.

```sh
for lib in LH5810 work; do
  $A --work=$lib $R/src/LH5810_pkg.vhd
  $A --work=$lib $R/src/LH5810.vhd
done
```

### 4. Testbench, one test

```sh
for f in vcPort vcUartTX vcUartRX vcCPUbus; do $A --work=work $R/tb/VC/$f.vhd; done
$A --work=work $R/tb/TestCtrl/TestCtrl_LH5810.vhd
$A --work=work $R/tb/TestCtrl/TC-LH5810-100.vhd     # omit this line to run UartTest1
$A --work=work $R/tb/LH5810/tbLH5810.vhd
$GHDL -e --std=08 -frelaxed --work=work tbLH5810
$GHDL -r --std=08 -frelaxed --work=work tbLH5810 --stop-time=500ms
```

OSVVM prints the verdict on the `DONE` line and writes `OsvvmRun.yml` plus `OsvvmTemp*_alerts.yml` in the run directory. GHDL's exit code is 0 even when the test reports errors, so read the `DONE` line.

The OSVVM sources produce many `-Whide` warnings. They are harmless.

## Results

Run on 2026-11-12 with GHDL 6.0.0, `--std=08`.

| Architecture | File | Verdict | Passed / checked |
|---|---|---|---|
| `UartTest1` | `TestCtrl_LH5810.vhd` | PASSED | 694 / 694 |
| `TC_001` | `TC-LH5810-100.vhd` | PASSED | 115 / 115 |
| `TC_001` | `TC-LH5810-101.vhd` | PASSED | 500 / 500 |
| `TC_001` | `TC_001.vhd` | PASSED | 101 / 101 |
| `TC_002` | `TC_002.vhd` | PASSED | 808 / 808 |
| `TC_003` | `TC_003.vhd` | PASSED | 3 / 3 |
| `TC_004` | `TC_004.vhd` | PASSED | 3 / 3 |

Before the test fixes listed below, six of the seven reported errors. None of those errors came from the RTL.

The fixed tests were checked against two deliberately broken copies of the DUT:

| Injected fault | Tests that fail | Tests that still pass |
|---|---|---|
| OPA and OPB write decode swapped | `TC_001.vhd`, `TC_002.vhd`, `TC-LH5810-100.vhd`, `TC-LH5810-101.vhd` | `TC_003.vhd` |
| Read of U does not clear RD | `TC_003.vhd`, `TC_004.vhd` | `TC_001.vhd` |

Notes:

- **`UartTest1`** runs all its stimulus and the scoreboard checks 8 transmitted bytes. The run ends on the 100 ms barrier timeout because `ReceiverProc` waits for 100 bytes and `LH5810Proc` never joins the barrier.
- **`TC_004.vhd`** is a copy of `TC_003.vhd` with a different architecture name.
- `TC_001.vhd` to `TC_004.vhd` all call `SetTestName("Uart_Transmitter_Test_1")`, so their `DONE` lines and report files carry that name.

## Coverage limits

- `doc/LH5810_Test_Specification_Suite.md` defines test cases up to TC-LH5810-1400. Only 100 and 101 exist as testbench code, plus the older `UartTest1` and `TC_001`–`TC_004`.
- Interrupts, wait control, the F register, serial receive beyond one byte and modulated serial mode are not checked by any test.

## Testbench changes

Compile fixes:

- `tb/VC/vcPort.vhd`: `TransRec.Ack <= '0'` changed to `<= 0`. `Ack` is an integer in this OSVVM version.
- `tb/VC/vcUartRX.vhd`: generics renamed to `MODEL_ID_NAME`, `BAUD_PERIOD`, `SAMPLE_POINT` to match the component declaration in `tbLH5810.vhd` and the other VCs.

Test fixes. A read at `RS=1110` / `RS=1111` returns the PA / PB pins, not the OPA / OPB latch (`doc/LH5810_specification.md`, section 3-4-1). The testbench pulls input pins high.

- `TC_001.vhd`, `TC-LH5810-100.vhd`: set DDA / DDB to `FF` before reading OPA / OPB back.
- `TC-LH5810-101.vhd`: keeps arbitrary data in DDA / DDB. The expected port read is now `(latch and dir) or (not dir)`.
- `TC_002.vhd`: performs only the operations in the section 3-4-1 table. It checks OPC, G, DDA, DDB on 8 bits, MSK on bits 3:0, IF on bits 1:0, and OPA / OPB as pin reads. `RS=0100`, L and F are written without a read check, and U is read without a value check.
- `TC_003.vhd`, `TC_004.vhd`: the RD mask is now the constant `x"04"`. The test waits for RD to be set, reads U, then reads IF again to check that RD is cleared.
