# Plan: the CE-150 inside the FPGA of `nano1500`

## Context

The `nano1500` board runs a PC-1500 in the Tang Nano 20K, with a CE-158 (serial) and a CE-155 (RAM) on its 60-pin connector. The CE-150 is missing. It is the color graphic printer with the built-in cassette interface, the most common PC-1500 peripheral. Without it, `LPRINT`, `LLIST`, `GRAPH`, `LINE`, `COLOR`, `CSAVE`, `CLOAD` and `PRINT#` do not work.

Decisions made with the user:
- Printer output: a live paper window on the host, plus SVG and PNG files.
- Cassette: a byte stream to the host, and a host tool that converts it to and from `.wav` and tape files.
- Build: `CE150_ON` generic, next to the CE-158 and CE-155 (like `CE158_ON`).

## What the CE-150 is (facts found, with their source)

Source: Technical Reference page 155 (schematic, PDF page 162), the CE-150 pin table (text near line 8118 of the extracted text), section 5-4-6 and 5-4-7, and a disassembly of `lhconf/rom/ce150/CE-150.ROM` with `lhTools/lhdump` (fragment file, `-O A000`).

| Part | Fact |
|---|---|
| ROM | 8 KB at A000H-BFFFH in ME0. Visible when PV is low. Version byte BEH at A800H. Without a CE-150 the bus reads 7FH there. With one, A000H reads C0H. |
| I/O chip | Its own LH5810/LH5811 at B000H-B00FH in ME1 (the ROM uses `STA#`, `BIT#`, `AND#`, `OR#` with B008H to B00FH). Registers: B008 OPC, B009 G, B00A MSK, B00B IF, B00C DDA, B00D DDB, B00E OPA, B00F OPB. CS0 = AD13, CS1 = AD12, nCS2 decodes AD15 = 1 and AD14 = 0, RS3:0 = AD3:0, ME1 pin tied low. `LH5810_core` in `pc1500/components/rtl/LH5810.vhd` is this chip. |
| Printer port C | PC0-PC3 X motor phases, PC4-PC7 Y motor phases (Tech Ref pin table, confirm in the ROM). RAM byte 79EDH holds the current phase. |
| Printer port B | PB0 and PB1 pen mechanism signals (ascending, descending), PB2 color detection, PB6 low battery, PB7 paper feed key. |
| Printer port A | PA1-PA2 remote 0, PA3-PA4 remote 1 (two relays), PA5 manual print mode. |
| Cassette | Not in the CE-150 chip. The ROM drives the PC-1500 LH5810 (F006H-F00FH): serial transmit (SD0, modulated by the F register, FX and FY), and it times CMT IN on PB2 with pulse-width loops (VMJ A4H). The CE-150 only adds the audio filter, the two remote relays and the jacks. Format: start bit, 8 data bits, 2 stop bits. |
| Interrupt | The CE-150 LH5811 INT output joins the INT line (CPU MI input), like the CE-158. |
| Other | Battery, charger, adapter and the 64-pin pass-through to the CE-158 are electrical only. They need no logic except `LOWBAT` and the shared bus. |

Entry points of the ROM that the tests use: color A519H, motor off A769H, print A781H, motor drive A8DDH, pen up/down AAE3H, remote on BF11H, remote off BF43H, save one byte BDCCH.

## Facts in the workspace that this design must respect

- The CE-158 ROM is at 8000H-9FFFH (PV high), its LH5811 at D000H. The CE-150 uses A000H-BFFFH (PV low) and B000H. No overlap. With `XRAM=1` both the CE-158 and the CE-150 are unusable (8000H-BFFFH is RAM), so `CE150_ON` is false there.
- `pc1500_emu.vhd` has `CMT_IN => '1'` and `CMT_OUT => open`. `PC1500_core.vhd` line 522 sends `CMT_IN` to LH5810 SD1. The service manual says CMT IN is PB2 and SD1 is "VCC level". So `pc1500_emu` must put the cassette input on bit 2 of `pb_i` (the PB pin values), and tie SD1 high. Check this against `devices/pc1500/doc/PC1500_connections.md` first and fix the core if the doc agrees.
- The bridge moves at most 576 bytes per 50 ms cycle. The aux channel (`c2_*`) is a loopback today and unpaced. It carries 32 bytes per cycle (640 B/s), more with `--aux-chunk`.
- Simulation speed: about 50 s of host time per 1.5 s of PC-1500 time. The CE-150 ROM has long delays. `CE-150_1.ROM` (2 delay loops shortened) is the ROM for simulation tests.
- Resources now: 78% LUT4, 26 of 46 BSRAM with the CE-158. The CE-150 needs about 4 BSRAM for the ROM and an estimated 1000 to 1500 LUT4. This must be measured early (phase 0).
- The LH5810 serial block exists in VHDL (verified) but not in the Sail emulator. So VHDL is first, and Sail is a late optional phase.

## Architecture

```
PC-1500 core (PC1500_core)            nano1500/rtl/pc1500_emu.vhd
  60-pin bus  ----------------------+---------------+---------------+
  CMT_OUT (SD0, FX/FY) ----+        |               |               |
  PB2 (CMT IN) <---+       |      CE-158           CE-155          CE-150  (new, CE150_ON)
  MI (INT) <-- wired-OR ---+--------+---------------+---------------+
                           |                                          |
                           |                           +--------------+------------------+
                           |                           | ROM A000-BFFF (PV low)          |
                           |                           | LH5810_core at B000 (ME1)       |
                           |                           | plotter model (PC0-7, PB0-2)    |
                           |                           | cassette: demodulator, encoder, |
                           |                           |           2 remote relays       |
                           |                           | event packer / unpacker         |
                           |                           +--------------+------------------+
                           |                                          | aux channel (c2), tagged packets
host:   nano_paper (SDL window, SVG/PNG)    ce150tape.py (wav <-> bytes)    both read the aux PTY of kvm1500d.py
```

### New VHDL, in `pc1500/devices/ce150/` (same layout as `devices/ce158`)

| File | Content |
|---|---|
| `rtl/CE150.vhd` | The board: ROM decode (ME0, PV low, AD15:13 = 101), LH5810_core with the decode above, split data bus (`DI`, `DO`, `DOE`), `INT_I`/`INT_O` like `CE158.vhd`. Ports for the plotter events and for the tape. Reuse the ME0/ME1 pin trick of `CE158.vhd` (generic `SELECT_ON_PIN34` of the LH5810). |
| `rtl/CE150_plotter.vhd` | Mechanical model. Decodes PC0-3 and PC4-7 as two 4-phase steppers into signed X and Y step counters (direction from the phase order, ignores illegal jumps). Produces the pen, color and paper sensors on PB0-PB2 from the positions. Holds the 4-color pen state. Emits events. |
| `rtl/CE150_cmt.vhd` | Cassette. Demodulator: measures the FX and FY pulse widths on CMT_OUT and returns bytes (start, 8 bits, 2 stop). Encoder: turns bytes into the pulse train that the ROM measures on PB2, at real-time pace. Remote relay state from PA1-PA4, so the host knows when a motor runs. |
| `rtl/CE150_link.vhd` | Packs events and tape bytes into tagged packets on the aux stream, and unpacks host packets (tape bytes, paper feed key, low battery flag, tape start/stop). |
| `rtl/CE150_rom.vhd`, `CE150_rom_pkg.vhd` | ROM entity with the contents of `CE-150_1.ROM` (and a generic for `CE-150.ROM`). Generated by the existing `tools/ce158_rom2vhdl.py` (extend it for one 8 KB bank). `REG_READ` for block RAM, like `SC613128A07`. |
| `tb/tb_ce150_rtl.vhd` | Bus tests of the RTL. |
| `tb/tb_ce150_plotter.vhd`, `tb/tb_ce150_cmt.vhd` | Unit tests. |
| `doc/CE150_connections.md` | Netlist read from the schematic, with a status column (read, inferred, open) like `CE158_connections.md`. |
| `README.md` | Overview, files, how to verify, limits. |

Do not copy chips. Use `components/rtl/LH5810.vhd` and the shared ROM style.

### Packet format on the aux channel (design, to fix in phase 3)

One byte tag with the length, then the payload. FPGA to host: `P` plot event (pen, color, delta or absolute X and Y), `T` tape-out bytes, `R` relay and sensor state change. Host to FPGA: `t` tape-in bytes, `k` paper feed key, `b` battery flag. Plot events are sent only when the direction, the pen or the color changes, or after a step limit, so a worst case stays under 400 B/s. The tape rate is about 100 to 130 B/s (measure it in phase 4).

### Host side, in `nano1500/host/` and `nano1500/tools/`

- `nano_paper` (C, SDL3, like `nano_view.c`): reads the aux PTY, draws the paper (scrolling, 4 pen colors, text and graphics), saves SVG and PNG on a key.
- `ce150tape.py`: aux stream to and from `.wav` (FSK at the audio rate of the CE-152) and raw tape files. It can play a `.wav` into the PC-1500 and record `CSAVE` to a `.wav`. It starts and stops with the relay state.
- Keep the rule of `CLAUDE.md`: `nano1500` copies `kvm1500_top.vhd`. If the aux framing needs a bridge change, change `kvm1500` and then the copy `nano1500/rtl/nano_top.vhd`.

### Changes to `nano1500`

- `nano1500/rtl/pc1500_emu.vhd`: generic `CE150_ON`. Add `d150`/`oe150` to the `mod_di` OR. Make `ce_int` a wired-OR of the CE-158 and CE-150 INT outputs, and feed the line back to both `INT_I`. Connect `CMT_OUT`, drive `pb_i(2)` from the tape encoder, tie SD1 high. Connect the aux channel `c2_*` to `CE150_link` (loopback stays when `CE150_ON` is false).
- `nano1500/rtl/nano_top.vhd`: generic `CE150_ON`.
- `nano1500/tools/synth.sh`: variable `CE150=1` (default 1), like `CE158` and `CE155`. Not with `XRAM=1`.
- `nano1500/tools/test.sh`: pass the ROM and the generic.
- `nano.sh`: start `nano_paper` and `ce150tape.py` as options (`--paper`, `--tape FILE`).
- Update `CLAUDE.md` (new row in the facts section, the CE-150 ROM and entry points), `nano1500/README.md`, `pc1500/README.md`, `docs/features.md`, `docs/reference.md`, `lhconf/rom/README.md` (who reads the CE-150 ROM now). Follow `SimpleEnglish`.

## Phases

0. Budget and ROM facts (no RTL yet).
   - Run `tools/synth.sh` with a stub CE-150 (ROM and LH5810 only) and read the LUT4 and BSRAM counts. If it does not fit, decide what to drop in the CE-150 build (CE-155, the SC882G read port is needed, so not that).
   - Disassemble the whole ROM with a proper fragment file. Write the printer protocol into `devices/ce150/doc/CE150_connections.md`: phase order of the motors, which nibble is X, how PB0, PB1 and PB2 must answer during pen change, color change and paper feed, the timeouts the ROM waits for, the use of PA5 and PB7. Compare with PockEmul 1.4.3 `ce150` model if its source is at hand.
   - Confirm the PB2 versus SD1 question for the cassette input.
1. ROM and I/O chip.
   - `CE150.vhd` with ROM and LH5810_core only. Test: A000H reads C0H, A800H reads BEH, PV high hides it, B008H-B00FH read and write like the LH5810 spec, an ME0 read of B00xH does nothing.
   - Plug it into `pc1500_emu`. In GHDL, `NEW0` then `LPRINT "A"` no longer says ERROR (the ROM waits for the printer, so the plotter model is needed to finish it, see phase 2).
2. Plotter.
   - Phase decoder, counters, sensor answers. Unit test with the motor sequences from the ROM (capture them in a simulation run of `LPRINT`, `COLOR`, `LINE`).
   - Make a text-mode and a graph-mode run end without ERROR and produce the expected events.
3. Link and paper window.
   - Packet format, `CE150_link`, `nano_paper`. First test against `fake` data, then against the GHDL run through a pseudo-terminal.
4. Cassette.
   - Demodulator and encoder in a loop in the testbench: `CSAVE "X"` then `CLOAD "X"` must give the same program. Check the header, the 2 stop bits and the checksum bytes. Then the tape tool with `.wav` files, remote relay start and stop.
5. Integration and hardware.
   - Build the bitstream, with seeds if place and route fails (the notes in `nano1500/README.md` apply: seed 1 failed before). Run `hw_ce150.py` on the board. Check the CE-158 `TERMINAL` and `LPRINT` still work with both modules in.
6. Optional: Sail reference.
   - Add the LH5810 serial block, the CE-150 ROM, B000H registers and a plot and tape log to `sail5801` (`--ce150`). Then compare VHDL and Sail in lockstep sessions like `nano1500/tools/test_ce158.py`. Only after phases 1 to 5 work. Sail is the source of truth for the CPU only, so this is a cross-check.

## Verification

- `pc1500/tools/ce150_rtl.sh` (new, modeled on `ce158_rtl.sh`): bus tests, unit tests, then GHDL `--synth` and Yosys `check -assert` (no latch, no tri-state).
- `nano1500/tools/test_ce150.py` (new, modeled on `test_ce158.py`), with `CE-150_1.ROM`: `LPRINT "HELLO"`, `LLIST`, `GRAPH`, `LINE`, `COLOR 1` to `COLOR 3`, `CSAVE` then `CLOAD`. Compare the plot events with a rendering of the expected text and lines.
- Regression: `nano1500/tools/test.sh 1500` still shows `NEW0?:CHECK`. `tools/test_ce158.py` still passes with the CE-150 in. `pc1500/tools/run_tests.sh` and `pc1500_rtl.sh` still pass.
- Board: `hw_ce150.py` prints on the paper window and round-trips a tape file. Record the LUT4 and BSRAM use and the seed in `nano1500/README.md`.

## Risks and open points

- The mechanical protocol of the pen (PB0 to PB2) is not in the manual text. Phase 0 must derive it from the ROM. If a case stays unclear, the plan is to answer like the real sensors with a timing model and check against PockEmul behavior.
- Resource budget: 78% LUT4 now. A second seed or dropping the CE-155 in a CE-150 build are the fallbacks.
- Simulation is slow. Use `CE-150_1.ROM` in tests and accept several minutes per session, as for the CE-158.
- The part name of the CE-150 ROM on the schematic scan is hard to read. Confirm it before naming the VHDL entity.
- The decode of B000H-BFFFH: the LH5811 may mirror over the whole 4 KB. The ROM uses B008H-B00FH only, so mirror it and note it as "inferred".
- Not modeled: battery charge, adapter, motor torque, paper. `LOWBAT` is a port with a host flag.

## Later (much later)

- The REMOTE switch is not in the RTL. The Sail model has it (`sail5801/src/c/ce150.c`, option `--ce150-remote-off`). When it is OFF, the PC-1500 does not control the remote 0 relay (PA1 and PA2), so the tape runs for the data as if you played it by hand. The RTL always lets the PC-1500 control the relay. To do it: add an input `REMOTE_SW` to `CE150.vhd` and `CE150_cmt.vhd`, a host byte in `CE150_link.vhd` (A4 and A5 are free), and a test. Do not do it now.
