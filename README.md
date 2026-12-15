# T5810

VHDL model of the **Sharp LH5810** I/O controller, the companion chip of the LH5801 CPU in the Sharp PC-1500, with a self-checking [OSVVM](https://github.com/OSVVM/OsvvmLibraries) testbench.

The LH5810 gives the PC-1500 its parallel ports A, B and C, a serial interface with optional cassette modulation, a clock divider, a WAIT controller for slow memory, and an interrupt controller. `src/LH5810.vhd` models all of it. The file has two entities. `LH5810_core` has all the logic and no tri-state: each bidirectional pin is split into `_I`, `_O` and `_OE`. `LH5810` has the real pins and only tri-state buffers around `LH5810_core`. The tests use `LH5810`; synthesis for an FPGA uses `LH5810_core`. The source of truth is `doc/lh5810.pdf`; where other documents disagree, the PDF wins.

## Status

- 130 test cases in 15 sections, each reporting under its own ID (`TC-LH5810-nnn`). 129 pass; TC-1112 is informational and has no verdict.
- The OSVVM coverage models of section 15 reach 100 %.
- A mutation sweep of 84 single-fault copies of the RTL is killed completely, and every normative test case fails on at least one mutant ([report](doc/LH5810_mutation_report.md)).
- All 145 normative requirements are linked to passing test cases ([traceability](doc/LH5810_traceability.md)).

## Run the regression

You need [GHDL](https://github.com/ghdl/ghdl) (built and checked with 6.0.0, `--std=08`) and this repository with its submodules:

```sh
git clone --recursive <url> T5810        # or: git submodule update --init --recursive
cd T5810
tools/run_tests.sh                       # build once, run everything
tools/run_tests.sh S09                   # run one section
tools/run_tests.sh -s 2                  # random seed variant 2
```

The runner prints one verdict per test case ID and exits 1 if any case fails or gives no verdict. Set `GHDL` if `ghdl` is not on your `PATH`. Build output goes to `build/`, which git ignores.

Other tools:

- `tools/mutation_sweep.py` runs the fault-injection sweep.
- `tools/gen_traceability.py` regenerates `doc/LH5810_traceability.md`.

## Layout

| Path | Contents |
|------|----------|
| `src/` | The DUT: `LH5810.vhd` and `LH5810_pkg.vhd` |
| `tb/LH5810/` | Top-level testbench and one configuration per test run |
| `tb/TestCtrl/` | One test architecture per suite section (`TC_LH5810_S01` to `S14`) and the shared package |
| `tb/VC/` | Verification components: CPU bus, pins, ports, UART transmitter and receiver |
| `doc/` | Requirements, specification, test suite, verification plan, traceability, mutation report, datasheet |
| `pc1500/` | Simulation models of other PC-1500 chips (SRAM, decoders, calendar clock, LCD, board). `tools/pc1500_sdl.sh` runs the board with its LCD and keyboard in an SDL3 window ([pc1500/doc/LCD.md](pc1500/doc/LCD.md)) |
| `CE158/` | Simulation model of the CE-158 RS-232C and parallel interface, with analog parts (`tools/ce158_sim.sh`), and its synthesizable version in `CE158/rtl/` (`tools/ce158_rtl.sh`). `CE158=1 tools/pc1500_sdl.sh` runs the PC-1500 with the CE-158 on its connector; the RS-232 port is a pseudo-terminal of the Mac ([CE158/README.md](CE158/README.md)) |
| `tools/` | Regression runner, mutation sweep, traceability generator |
| `vendor/OsvvmLibraries` | OSVVM, as a submodule |

## Documents

- [PLAN.md](PLAN.md): how the suite was built, phase by phase, with the decisions taken
- [BUILD.md](BUILD.md): build details, fault-injection results, known limits
- [VC.md](VC.md): notes on the verification components
- [doc/LH5810_Test_Specification_Suite.md](doc/LH5810_Test_Specification_Suite.md): the 130 test cases

## Licence

GPL-3.0-or-later ([LICENSE](LICENSE)). The third-party parts and their licences are listed in [NOTICE.md](NOTICE.md).
