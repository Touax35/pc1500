# T5810 Build and Simulation

Status: **the build is not yet passing.** The testbench has not been compiled or run to completion. This file records the setup and the steps so far.

## Tools

| Tool | Location | Notes |
|------|----------|-------|
| GHDL 6.0.0 (LLVM backend) | `/Users/lionel/ghdl/bin/ghdl` | Not on `PATH`. `/opt/homebrew/bin/ghdl` is a dangling symlink into a missing Caskroom path, so do not use it. |

Either add `/Users/lionel/ghdl/bin` to `PATH` or call the binary by its full path.

## Repository layout (T5810/)

| Path | Contents |
|------|----------|
| `src/LH5810_pkg.vhd` | Package `LH5810_PKG` (DUT types and constants). |
| `src/LH5810.vhd` | DUT entity `LH5810`, architecture `RTL`. |
| `tb/LH5810/tbLH5810.vhd` | Top-level testbench `tbLH5810`, architecture `TestHarness`. Instantiates the DUT, the VC models and `TestCtrl_LH5810`. |
| `tb/TestCtrl/` | Test controller `TestCtrl_LH5810` (`TestCtrl_LH5810.vhd`) and test-case sources `TC_001.vhd` to `TC_004.vhd`, `TC-LH5810-100.vhd`, `TC-LH5810-101.vhd`. |
| `tb/VC/` | Verification components: `vcPort.vhd`, `vcUartTX.vhd`, `vcUartRX.vhd`, `vcCPUbus.vhd`. |
| `tb/TestCtrl%/` | Stale copy of part of `tb/TestCtrl/` (duplicate entity `TestCtrl_LH5810`). **Do not compile it.** |
| `vendor/OsvvmLibraries/` | OSVVM git submodule. Read-only for the build. |

## OSVVM dependencies

The testbench uses the `osvvm` and `osvvm_common` libraries from `vendor/OsvvmLibraries/`:

- `osvvm/osvvm.pro` gives the compile order for the `osvvm` library.
- `Common/src/build.pro` gives the compile order for `osvvm_common`.

Those `.pro` files are Tcl-based and select between generated and `deprecated/` variants depending on the VHDL standard and tool. The manual build below follows the same order and takes the same branches. It writes only into a scratch directory, so the submodule is not modified.

For a standard other than 2019, OSVVM's `deprecated/` branch is used for:
- the `StreamTransaction*`, `AddressBus*` and `InterruptHandler*` packages in `osvvm_common`;
- the `LanguageSupport2019`, `FileLinePath`, `AssertApi`, `DynamicVector` and `RandomPkg2019` stubs in `osvvm`.

The `*_default.vhd` files stand in for the settings packages that OSVVM normally generates.

## Manual build (GHDL)

Run from a scratch directory, not from the repository. `$R` is the repository root and `$O` is `$R/vendor/OsvvmLibraries`.

```sh
GHDL=/Users/lionel/ghdl/bin/ghdl
R=/Users/lionel/Projects/CCLH5801/T5810
O=$R/vendor/OsvvmLibraries
mkdir -p build && cd build

# 1. osvvm library: compile in the order of osvvm/osvvm.pro
#    (IfElsePkg ... OsvvmContext.vhd)
$GHDL -a --std=08 --work=osvvm $O/osvvm/IfElsePkg.vhd
# ... remaining files in osvvm.pro order, default/deprecated branches as above

# 2. osvvm_common library: compile in the order of Common/src/build.pro
$GHDL -a --std=08 --work=osvvm_common $O/Common/src/ModelParametersPtPkg.vhd
# ... remaining files in build.pro order

# 3. DUT, compiled into both LH5810 and work (tb uses `library LH5810` and `entity work.LH5810`)
for lib in LH5810 work; do
  $GHDL -a --std=08 --work=$lib $R/src/LH5810_pkg.vhd
  $GHDL -a --std=08 --work=$lib $R/src/LH5810.vhd
done

# 4. Testbench
for f in vcPort vcUartTX vcUartRX vcCPUbus; do $GHDL -a --std=08 --work=work $R/tb/VC/$f.vhd; done
$GHDL -a --std=08 --work=work $R/tb/TestCtrl/TestCtrl_LH5810.vhd
$GHDL -a --std=08 --work=work $R/tb/LH5810/tbLH5810.vhd

# 5. Elaborate and run
$GHDL -e --std=08 --work=work tbLH5810
$GHDL -r --std=08 --work=work tbLH5810
```

Step 1 and step 2 use `--std=08`, which selects the deprecated branches. A VHDL-2019 build would need GHDL support for those features, which has not been checked.

## Known issues

- **Common library order.** The first attempt skipped the `StreamTransaction*`, `AddressBus*` and `InterruptHandler*` packages. `AddressBusVersionCompatibilityPkg.vhd` then failed to analyse with "no declaration for readpoll / getwrite / sendread" and similar errors. Those packages must be compiled before it, from `deprecated/` for non-2019 builds. A fix for this was being applied to the scratch build script when this file was written. Whether it was applied is not confirmed.
- **Test-case files.** `TC_001`–`TC_004` and `TC-LH5810-100/101` are not yet compiled. Their entity and architecture relationship to `TestCtrl_LH5810.vhd` is not yet checked.
- **Duplicate `TestCtrl%` directory.** It holds a second `TestCtrl_LH5810` entity. Keep it out of any file list.

## Not yet done

- The full build has not been verified end to end.
- No simulation has been run, so there are no pass/fail results.
- No automation script lives in the repository. The `tools/` directory is empty.
