# TRAMsoft Parallel/Floppy Interface

RTL of the module for the 60-pin connector of the PC-1500. The plan is in `tram5801/` and `TRAMsoft/TRAMsoft-Parallel-Floppy-Interface/SPECIFICATION.md` (HW-5 to HW-17). The module follows the CE-158 and CE-150: an LH5811, an 8 KB ROM and a glue block.

| File | Status |
|---|---|
| `rtl/TRAMCTL.vhd` | Done (P2.2). The control lines CA1, CA2, CB1, CB2 with edge flags, strobe, handshake, reset delay and printer reset |
| `tb/tb_tramctl.vhd` | Done. 48 checks. The cases are the same as in test T-1 of the emulator (`tram5801/tests/gen_t1.py`) |
| `rtl/TRAM.vhd` | Done (P2.3). ROM (8000H-9FFFH, ME0, PV=0), LH5811 at 9000H, TRAMCTL at 9010H, 2 KB RAM at 9800H, address decode. Split data bus like `CE158.vhd` |
| `rtl/TRAM_rom.vhd`, `rtl/TRAM_rom_pkg.vhd` | The ROM. The package is generated: `tools/tram_rom2vhdl.py ../tram5801/build/tram.rom devices/tram/rtl/TRAM_rom_pkg.vhd`. Run it again after each change of the ROM |
| `tb/tb_tram_bus.vhd` | Done. ROM, PV and window checks, then a replay of 304 accesses that the emulator recorded (`tb/bus_trace.txt`). Make the trace again with `tram5801/tests/record_bus.sh` |

Run `tools/tram_rtl.sh`. It simulates the testbenches, then runs GHDL `--synth` and the Yosys `check -assert`.

## How TRAMCTL differs from an R65C21

- The flags clear on a read or a write of the data register (PI-3, contradiction C11).
- Bit 0 of the control register for line 1 and bit 3 for line 2 (input) show the flag. They enable no interrupt, because INT is not connected. A flag that is not shown reads 0 but is still set by the edge (contradiction C12).
- An access counts once, on the pOS edge where its strobe rises. The board must leave one cycle between two accesses of the same kind. The CPU does that, because it fetches an opcode between them.
