# PC1500

VHDL models of the chips and boards of the Sharp PC-1500 pocket computer, and of modules that plug into it.

The repository holds:

- the chips of the machine, as simulation models and as synthesisable versions,
- the PC-1500 board,
- the CE-150 printer and cassette interface, the CE-155 RAM module and the CE-158 RS-232C interface,
- a microSD interface (not a Sharp product) and an extended RAM for development.

The chip with the most complete verification is the **Sharp LH5810** I/O controller, the companion chip of the LH5801 CPU. It has a self-checking [OSVVM](https://github.com/OSVVM/OsvvmLibraries) testbench.

The LH5810 gives the PC-1500 its parallel ports A, B and C, a serial interface with optional cassette modulation, a clock divider, a WAIT controller for slow memory, and an interrupt controller. `components/rtl/LH5810.vhd` models all of it. The file has two entities. `LH5810_core` has all the logic and no tri-state: each bidirectional pin is split into `_I`, `_O` and `_OE`. `LH5810` has the real pins and only tri-state buffers around `LH5810_core`. The tests use `LH5810`; synthesis for an FPGA uses `LH5810_core`. The source of truth is `components/doc/lh5810.pdf`; where other documents disagree, the PDF wins.

## Status of the LH5810

- 130 test cases in 15 sections, each reporting under its own ID (`TC-LH5810-nnn`). 129 pass; TC-1112 is informational and has no verdict.
- The OSVVM coverage models of section 15 reach 100 %.
- A mutation sweep of 84 single-fault copies of the RTL is killed completely, and every normative test case fails on at least one mutant ([report](components/doc/LH5810_mutation_report.md)).
- All 145 normative requirements are linked to passing test cases ([traceability](components/doc/LH5810_traceability.md)).

## Run the regression

This is the regression of the LH5810. [doc/SYNTHESIS.md](doc/SYNTHESIS.md) has the checks of the other parts.

You need [GHDL](https://github.com/ghdl/ghdl) (built and checked with 6.0.0, `--std=08`) and this repository. The regression needs only two parts of OSVVM: its `osvvm` and `Common` libraries. Do not use `--recursive`, which would fetch all twelve OSVVM libraries:

```sh
git clone <url> PC1500
cd PC1500
git submodule update --init vendor/OsvvmLibraries
git -C vendor/OsvvmLibraries submodule update --init osvvm Common
tools/run_tests.sh                       # build once, run everything
tools/run_tests.sh S09                   # run one section
tools/run_tests.sh -s 2                  # random seed variant 2
```

The runner prints one verdict per test case ID and exits 1 if any case fails or gives no verdict. Set `GHDL` if `ghdl` is not on your `PATH`. Build output goes to `build/`, which git ignores.

Other tools:

- `tools/mutation_sweep.py` runs the fault-injection sweep.
- `tools/gen_traceability.py` regenerates `components/doc/LH5810_traceability.md`.

## Layout

The repository has two axes. The **kind** of file: `rtl` (synthesisable), `sim` (simulation model, not synthesisable), `tb` (testbench) and `doc` (specification and notes). The **level**: `components` (one chip each, shared by several devices) and `devices` (a whole machine or module built from components).

```
components/               the chips (README.md is the index)
  rtl/                    synthesisable chips (LH5810, LH5801, RAMs, ROM, decoders, UART, ...)
  sim/                    simulation models of the chips, and the analog RS-232 chips
  tb/                     chip testbenches; LH5810/, TestCtrl/ and VC/ hold the LH5810 OSVVM suite
  doc/                    LH5810 one note and one data sheet per chip, where they exist; the LH5810 documents
devices/                  the machines and modules (README.md is the index)
  pc1500/  rtl/ sim/ tb/ doc/ sdl/   PC-1500 board; sdl/ is the SDL3 window
  ce155/   rtl/ sim/ tb/ doc/    CE-155 RAM module
  ce158/   rtl/ sim/ tb/ doc/ host/   CE-158 RS-232C / parallel interface; host/ is the pseudo-terminal
  ce150/   rtl/ tb/ doc/         CE-150 printer and cassette interface
  microsd1500/ rtl/ tb/ doc/     microSD interface
  pc1500_xram/ rtl/ tb/          extended RAM, a development device
tools/                    regression, synthesis checks, mutation sweep, traceability
doc/                      documents about the whole repository (SYNTHESIS.md)
vendor/OsvvmLibraries     OSVVM, as a submodule
```

| Path | Contents |
|------|----------|
| [components/](components/README.md) | Index of the chips: models, testbenches, notes and data sheets of each one |
| [components/rtl/](components/rtl/README.md) | One synthesisable file per chip, with `clk`, split buses (`DI`/`DO`/`DOE`) and no delays. The LH5810 here is the DUT of the regression |
| `components/sim/` | The datasheet-level models: bidirectional buses, delays, assertions, `'X'` outputs. Includes the `real`-valued SN75188 and SN75189A |
| `components/tb/` | `tb_chips`, `tb_hm6116`, `tb_lh5801`, `tb_rtl` and `tb_upd4990ac`, and the LH5810 verification environment (`LH5810/`, `TestCtrl/`, `VC/`) |
| `components/doc/` | Requirements, specification, test suite, verification plan, traceability, mutation report and datasheet of the LH5810, and one note per chip |
| [devices/](devices/README.md) | Index of the devices: models, testbenches, scripts and documents of each one |
| [devices/pc1500/](devices/pc1500/README.md) | The board: `rtl/` (`PC1500_core`, `PC1500`), `sim/`, `sdl/` (the SDL3 window: LCD, keyboard, CE-158 pseudo-terminal; `tools/pc1500_sdl.sh` runs it), `tb/`, `doc/` |
| [devices/ce155/](devices/ce155/README.md) | The CE-155 RAM module. It uses the TC40H138 and HM6116 of `components/` and has no copy of them |
| [devices/ce158/](devices/ce158/README.md) | The CE-158 interface, with analog parts (`tools/ce158_sim.sh`) and a synthesisable version (`tools/ce158_rtl.sh`). `rtl/RS232_STREAM.vhd` gives its serial port as a byte stream for an FPGA (`tools/ce158_stream.sh`). `CE158=1 tools/pc1500_sdl.sh` runs the PC-1500 with the CE-158 on its connector |
| [devices/ce150/](devices/ce150/README.md) | The CE-150 printer and cassette interface: ROM, LH5811, plotter model, packet link to the host (`tools/ce150_rtl.sh`) |
| [devices/microsd1500/](devices/microsd1500/README.md) | A microSD card with floppy commands in BASIC: ROM, LH5810, RAM, SPI port (`tools/microsd1500_rtl.sh`) |
| [devices/iws/](devices/iws/README.md) | The IWS Video Interface: the card for its original ROM (`tools/iws_rtl.sh`). The picture on HDMI is in `nano1500` |
| [devices/pc1500_xram/](devices/pc1500_xram/README.md) | The extended RAM of `sail5801` (`XRAM=1`) in VHDL (`tools/xram_rtl.sh`) |
| [doc/SYNTHESIS.md](doc/SYNTHESIS.md) | Which parts are synthesisable, how to check them, last results |

## Documents

- [doc/project/](doc/project/README.md): requirements, specification, design, user guide, application manual, test plan and report, maintenance
- [CHANGELOG.md](CHANGELOG.md): changes
- [PLAN.md](PLAN.md): how the suite was built, phase by phase, with the decisions taken
- [doc/SYNTHESIS.md](doc/SYNTHESIS.md): which sources are simulation models, which are synthesisable, how to check them, and the last results
- [BUILD.md](BUILD.md): build details, fault-injection results, known limits
- [VC.md](VC.md): notes on the verification components
- [components/doc/LH5810_Test_Specification_Suite.md](components/doc/LH5810_Test_Specification_Suite.md): the 130 test cases

## Licence

GPL-3.0-or-later ([LICENSE](LICENSE)). The third-party parts and their licences are listed in [NOTICE.md](NOTICE.md).
