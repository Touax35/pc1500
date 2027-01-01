# Devices: the PC-1500 and the modules that plug into it

Each device has the same places for its files:

| Folder | Contents |
|---|---|
| `README.md` | What the device is, its files and how to test it |
| `rtl/` | The version for synthesis |
| `sim/` | The simulation model, not for synthesis |
| `tb/` | The testbenches |
| `doc/` | Our documents: specification, connections, notes |
| `doc/manual/` | Manuals and schematics of the maker, and their translations |

The chips are in `../components/`. A device has no copy of a chip. A dash in the table means that the folder does not exist.

## Devices

| Device | What it is | `rtl/` | `sim/` | `tb/` | `doc/` | `doc/manual/` | Test, in `../tools/` |
|---|---|---|---|---|---|---|---|
| [pc1500](pc1500/README.md) | The PC-1500 board. `sdl/` is its window | yes | yes | yes | yes | yes | `pc1500_rtl.sh`, `pc1500_sdl.sh`, `coherence/run.sh` |
| [ce150](ce150/README.md) | Printer and cassette interface | yes | - | yes | yes | yes | `ce150_rtl.sh` |
| [ce155](ce155/README.md) | RAM module, 8 KB | yes | yes | yes | yes | - | `ce155_rtl.sh` |
| [ce158](ce158/README.md) | RS-232C and parallel interface. `host/` joins it to a pseudo-terminal | yes | yes | yes | yes | yes | `ce158_sim.sh`, `ce158_rtl.sh`, `ce158_stream.sh` |
| [iws](iws/README.md) | IWS Video Interface | yes | - | yes | yes | yes | `iws_rtl.sh` |
| [microsd1500](microsd1500/README.md) | microSD interface. Not a Sharp product | yes | - | yes | yes | yes (TRAMsoft) | `microsd1500_rtl.sh` |
| [pc1500_xram](pc1500_xram/README.md) | Extended RAM for development. Not a Sharp product | yes | - | yes | - (see its README) | - | `xram_rtl.sh` |

There is no manual of the CE-155 in the workspace.

## Copies

The contents of these files are the same as the originals, byte for byte. Change the original first, then copy it again. `tools/check_copies.py` compares them. The paths start at `devices/` for the copy and at the root of the repository for the original.

| Copy | Original |
|---|---|
| `ce150/doc/manual/CE150_Service_Manual.pdf` | `manuals/ce150/SHARP Service Manual CE-150 Color Graphic Printer.pdf` |
| `ce150/doc/manual/CE150_Service_Manual_2.pdf` | `manuals/ce150/SHARP Service Manual CE-150 Color Graphic Printer - 2.pdf` |
| `ce150/doc/manual/CE150_TRS80_Owners_Manual.pdf` | `manuals/ce150/TRS-80 Pocket Computer Printer-Cassette Interface Owner's Manual.pdf` |
| `ce150/doc/manual/CE150_TRS80_Service_Manual.pdf` | `manuals/ce150/TRS-80 Service Manual Pocket Computer Printer and Cassette Interface - 1.pdf` |
| `ce158/doc/manual/CE158_Service_Manual.pdf` | `manuals/ce158/CE158 Service manual.pdf` |
| `ce158/doc/manual/CE158_Schematic.pdf` | `manuals/ce158/Sharp-CE-158-Schematic.pdf` |
| `ce158/doc/manual/CE158_TRS80_Owners_Manual.pdf` | `../www.pc1500.com/docs/PC2_RS-232C.pdf` |
| `pc1500/doc/manual/PC1500_Technical_Reference_Manual.pdf` | `manuals/pc1500/PC1500_Technical_reference_manual.pdf` |
| `pc1500/doc/manual/PC1500_Technical_Reference_Manual_2.pdf` | `manuals/pc1500/PC-1500_Technical_Reference_Manual_3_182.pdf` |
| `pc1500/doc/manual/PC1500_Schematics.pdf` | `manuals/pc1500/Schematics.pdf` |
| `pc1500/doc/manual/PC1500_Service_Manual.pdf` | `manuals/pc1500/Sharp_PC-1500_Service_Manual.pdf` |
| `pc1500/doc/manual/PC1500_Service_Manual.md` | `manuals/pc1500/Sharp_PC-1500_Service_Manual.md` |
| `iws/rtl/iws_display.vhd` | `../nano/rtl/video/iws/iws_display.vhd` |
| `iws/tb/tb_iws_display.vhd` | `../nano/sim/tb_iws_display.vhd` |
| `iws/doc/iws_demo.bas` | `../nano/doc/iws_demo.bas` |

## Files that stay elsewhere

- The photographs of the schematics are in `../manuals/`.
- The ROM images are in `lhconf/rom/`, and the source of the microSD ROM is in the repository `microsd1500`.
- The host programs and the FPGA build are in `nano`. The models of the Sail emulator are in `sail5801/src/c/`.
- The user manuals of the PC-1500, PC-1500A and PC-2 are in `www.pc1500.com/docs/`. They are large and do not describe the hardware.
- The TRAMsoft 32 KB RAM/ROM module has a manual in `TRAMsoft/`, but no model.
