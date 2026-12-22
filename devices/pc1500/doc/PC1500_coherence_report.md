# PC-1500 board models: coherence report

Date: 2026-12-14. Scope: the simulation models in `components/sim/*.vhd` and the board netlist `devices/pc1500/sim/PC1500.vhd`. The synthesizable copies in `components/rtl/` share the netlist and the CPU core, so most findings apply to them too.

## Purpose

This report compares the VHDL models of the PC-1500 board with every other description of the machine that is available. A model is coherent when it agrees with the documents and with the other simulators, or when the difference has a known cause. The report lists each difference, the evidence for it, its effect, and the change that removes it.

The comparison has two parts. The static part reads each VHDL file against the data sheets, the manuals and the schematic. The dynamic part runs the real PC-1500 ROM on the VHDL board and on a reference board. The reference board uses the Sail model of the LH5801. Then the two bus logs are compared.

## Sources

| Source | Location | Use |
|---|---|---|
| PC-1500 Technical Reference Manual (OCR) | `Technical_Reference_Manuals/Sharp_PC-1500_Tech_Ref_Manual_ocred.pdf` | Memory map, I/O port address range (p.97), pin tables (p.114) |
| PC-1500 Service Manual | `Technical_Reference_Manuals/Sharp_PC-1500_Service_Manual.md` and `.pdf` | Chip select circuit, display chip pairs, Schmitt circuit on PB7 |
| Schematic, page 154 | `Technical_Reference_Manuals/Schematics.pdf` and photographs `IMG_4636` to `IMG_4649` (superproject, not committed) | Netlist |
| Data sheets | `Technical_Reference_Manuals/datasheet/` (HM6116, TC5514P, TC40H000P, TC40H138P, TC40H139, TC50H001F, uPD4990A) and `lh5810.pdf` | Chip behavior and pin order |
| LH5801 manual chapter | `Technical_Reference_Manuals/Chapter_2_LH5801_Complete.md` | CPU pins, NMI and MI behavior |
| PC-1500 ROM image | `lhconf/rom/pc1500/PC-1500.ROM` (16 KB) | Program for the dynamic comparison |
| Sail LH5801 model | `sail5801/src/sail/` and the strict C build `build/strict/model/cpu_sail.c` | Reference CPU, and its own board model `pc1500_bus.sail`, `pc1500_lh5810.sail` |
| PockEmul | `vendor/PockEmul/src/machine/sharp/pc1500.cpp` | Independent emulator: LH5810 port wiring, memory mirrors |
| pc1500emu notes | `vendor/pc1500emu/docs/pc1500_hardware_reference.md` | Independent notes from ROM disassembly and real hardware tests |

## Method

### Static review

Each VHDL file was read against the data sheet of its part. The board netlist was read against the schematic photographs, the two manuals, the Sail board model and PockEmul. A connection is settled when two independent sources agree. The section "Cross-check tables" lists the result for each net.

### Dynamic comparison

The dynamic comparison runs the same ROM on two boards and logs each bus access. A bus access is one memory read or write of the CPU, with its memory enable (ME0 or ME1), its address and its data.

The reference board is `tools/coherence/pc1500_ref.c`. It drives the strict Sail model of the LH5801 through the memory hooks of `sail5801/src/ucsim/lh5801_model.c`. Its memory map follows the VHDL netlist, not the Sail board, so that a difference points at the VHDL and not at the map. Its RAM starts at zero, as the VHDL RAM models do.

The VHDL board is `devices/pc1500/sim/PC1500.vhd` with the cpu5801 core, the LH5810 and the chip models. GHDL 6.0.0 in this setup cannot read signals through VHDL-2008 external names: a read gives "NULL access dereferenced". So `tools/coherence/make_inst.py` makes copies of the CPU wrapper and of the board with extra debug output ports. It changes no logic unless a fix is requested. The test bench `tools/coherence/tb_coh.vhd` writes one line for each machine cycle that has ME0 or ME1 active. A machine cycle is two periods of the CPU clock pOS, plus one period for each wait (see `LH5801_bus_timing.md`).

The two CPU models do not make the same raw sequence of accesses. The cpu5801 core reads the next instruction byte again in some cycles, and the Sail model does not. So `tools/coherence/compare.py` compares only the visible accesses. A visible access is a write, an ME1 access, or an ME0 read below C000H. A read in the ROM area is an instruction fetch, and software cannot see it.

The compare script also applies three rules:

1. An undefined read value (`??` or all `Z`) counts as FF, because the reference board returns FF on the open bus.
2. A write to 7C00H-7FFFH accepts any data. That area is read-only and the write has no effect (finding F8).
3. The logs start at the first fetch from E000H, the reset vector of the ROM.

## Summary of the result

With three candidate fixes applied to the instrumented copies, the two boards agree on all 38 083 visible accesses of the run. The first runs needed two more fixes in the CPU bus timing (F2 and F3). The CPU wrapper now makes the bus cycle of the LH5810 data sheet, and these two fixes are no longer necessary. The run covers about 1 s of machine time. In that time the ROM runs its cold start and probes the module areas. It clears and fills the system RAM and writes the display RAM. Then it waits in `HLT`, wakes on the CPU timer, and scans the keyboard while it waits at `NEW0?:CHECK`.

| Region | Reads | Writes |
|---|---|---|
| TC5514 system RAM 7800H-7BFFH | 18 383 | 13 201 |
| SC882G display RAM 7000H-77FFH | 625 | 628 |
| LH5810 registers F000H-F00FH (ME1) | 2 450 | 2 466 |
| HM6116 user RAM 4000H-47FFH | 24 | 24 |
| Open bus (module areas, ME0 and ME1) | 212 | 69 |
| TC5514 read-only half 7C00H-7FFFH | 0 | 1 |

Without the fixes, the VHDL board does not get past the display initialization. Each fix was removed in turn to measure its effect. The `rwstrobe` and `posphase` rows were measured with the old CPU wrapper, which had one pOS period for each machine cycle:

| Fix removed | First effect in the run |
|---|---|
| None | All 38 083 visible accesses agree |
| `sc882g` | The simulation stops: "index (71) out of bounds (0 to 39)" in `SC882G.vhd`, at the first display write to 764EH |
| `rwstrobe` | Visible access 640: the RAM byte at 7A20H reads F6 instead of 02 |
| `posphase` | Visible access 666: the LH5810 OPC register reads 00 instead of C0 |
| `pphi` | No difference in the run. The `posphase` fix hides it (finding F4) |
| `pullup` | Visible access 706: an undefined value (`XXXXXXX1`) goes into the CPU and out on a write |

## Findings

Severity has three levels. Blocking means the ROM cannot run on the board. Wrong means the model differs from the hardware in a way that the ROM can see. Minor means a difference that the ROM does not see in this run, or a missing feature.

| ID | Finding | Severity | Files | Status |
|---|---|---|---|---|
| F1 | SC882G display RAM has 40 words, the ROM uses 80 | Blocking | `SC882G.vhd`, `components/rtl/SC882G.vhd` | Corrected (80 words, B map) |
| F2 | A write lands on the next address (zero-delay write race) | Blocking | `components/rtl/LH5801_core.vhd`, RAM models | Corrected (new bus cycle) |
| F3 | pOS rises at the cycle boundary, the LH5810 samples a mixed cycle | Blocking | `components/rtl/LH5801_core.vhd` | Corrected (new bus cycle) |
| F4 | LH5810 PΦ is connected to pOS, the schematic ties it to GND | Wrong | `PC1500.vhd`, `devices/pc1500/rtl/PC1500.vhd` | Corrected |
| F5 | The open bus floats and puts X values into the CPU | Wrong | `PC1500.vhd` | Open, fix tested |
| F6 | LH5810 inputs SD1, CL1, PB2, PB3, PB4 and PB7 are not wired as on the board | Wrong | `PC1500.vhd`, `devices/pc1500/rtl/PC1500.vhd`, `tb/tb_pc1500.vhd` | Open |
| F7 | RTC DATA OUT and TP were on the wrong PB pins | Wrong | `PC1500.vhd`, `devices/pc1500/rtl/PC1500.vhd` | Corrected |
| F8 | A write to 7C00H-7FFFH makes bus contention | Minor (also on the real board) | `PC1500.vhd` | Accepted |
| F9 | The HM6116 reports 24 tAW violations | Minor | `HM6116.vhd`, `components/rtl/LH5801_core.vhd` | Corrected (new bus cycle) |
| F10 | The CE-155 model never selects its 3800H-3FFFH bank | Wrong | `devices/ce155/sim/CE155.vhd` | Corrected (from the Sail map, no schematic) |
| F11 | SC882G has no segment outputs, LF8082GE is empty | Minor (missing feature) | `SC882G.vhd`, `LF8082GE.vhd` | Corrected (`LCD.md`) |
| F12 | The cpu5801 makes extra instruction reads that the Sail model does not make | Minor | cpu5801 core | Accepted |
| F13 | The Sail board model differs from the hardware in three places | Minor (Sail) | `sail5801/src/sail/pc1500_*.sail` | Open (outside PC1500) |
| F14 | The RTC model is a uPD4990AC, the board has a uPD1990AC | Minor | `uPD4990AC.vhd` | Accepted |
| F15 | The LH5810 takes a write on each rising edge of ΦOS while it is selected, the chip takes it once at F1 | Minor | `components/rtl/LH5810.vhd` | Open |

### F1. SC882G display RAM size

The model `SC882G.vhd` has a RAM of 40 words of 4 bits, indexed directly by the 8-bit address B. The board connects B8 to B1 to AD7, AD6, AD5, AD0, AD4, AD3, AD2 and AD1. The ROM writes offsets 00H to 4FH in each display page (7400H to 774DH), which is 80 nibbles per chip. These offsets give the B values 0 to 71 and 80 to 87.

The first write with B of 40 or more stops the simulation with an index error. The synthesizable model `components/rtl/SC882G.vhd` does not stop, but it drops the write and reads 0. So the display buffer and the system variables in it are lost. PockEmul and Sail both keep 7600H-77FFH as plain memory.

The fix in the coherence run indexed the RAM with the full B value (256 words). The real part has 80 words. A model with 80 words needs a map from B to the word index. The B values that the ROM uses are listed above.

Correction: both SC882G models now have 80 words. The segment is B8 B7 B6 B4 B3 B2 B1 and the half is B5, so the ROM offsets 00H to 4FH are the 80 words. The `sc882g` option of `make_inst.py` now has no effect. See `LCD.md`.

### F2. Write race at the cycle boundary

The cpu5801 core changes the address, R/W and the data at the same clock edge. In VHDL these signals change in the same delta cycle. A delta cycle is one zero-time step of the simulator. The board decodes the chip selects through gates, and the TC5514 R/W input is `rwn or ad(10)`. These nets settle one or more delta cycles later.

For one delta cycle a RAM sees the new address with the old chip select and the old write strobe. It then stores the old data at the new address. In the run, the write `W 784C F6` is followed by a fetch at F620H, and the TC5514 stores F6 at 7A20H. In the first 400 000 accesses, 2 925 TC5514 writes are followed by an access to a different RAM address.

On the real LH5801, R/W is low only inside the cycle, so the address does not change while R/W is low. The fix `rwstrobe` holds R/W high in the last clock of each machine cycle: `RWn <= '1' when cen = '1' else rw_s`. With the fix, the TC5514 reports no tAW violation and the run agrees.

Correction: `components/rtl/LH5801_core.vhd` now makes R/W a strobe inside the cycle, as the LH5810 timing chart shows. RWn goes low one clock after R1 and goes high one clock after the end edge R2. The address changes one clock after that. The `rwstrobe` fix is removed from `make_inst.py`. See `LH5801_bus_timing.md`.

### F3. pOS phase and LH5810 sampling

The LH5810 takes a register write and puts out read data on the rising edge of its clock input ΦOS. The LH5810 test bench `components/tb/VC/vcCPUbus.vhd` sets the address first, then R/W and the data, and the LH5810 samples them at a later rising edge. In `components/rtl/LH5801_core.vhd`, pOS rises at the edge where the machine cycle ends. At that edge the address, R/W and the data of the next cycle also change, in different delta cycles. The LH5810 then samples a mix of two cycles.

In the run, the LH5810 OPC register does not keep the value C0 that the ROM writes. The fix `posphase` makes pOS high in the second half of each machine cycle. The LH5810 then samples in the middle of the cycle, when the bus is stable. With this fix, all LH5810 register reads in the run agree. The WAIT sampling point (`wa`) did not change and the ROM programs no wait states, so the WAIT timing is not tested by this run.

Correction: the new CPU wrapper makes a machine cycle of two pOS periods: F0, R1, F1, R2. The address and ME change one clock after F0. The cycle ends one or two clocks after R2. No bus signal changes on a pOS edge, so the LH5810 always samples a stable bus. The LH5810 access now also has its one-period wait: the CPU samples the LH5810 WAIT output at F1. The `posphase` fix is removed from `make_inst.py`.

### F4. LH5810 PΦ input

The board connects the LH5810 input PΦ to pOS, with the comment "TODO: confirm P_PHI source". On photograph IMG_4649 the PΦ pin goes to the ground line. The LH5810 latches the data bus into OPC on a falling edge of PΦ. With PΦ on pOS, OPC follows the bus, not the program.

The fix `pphi` ties PΦ to '0'. In the first runs the fix had no visible effect when `posphase` was applied. The LH5810 samples PΦ on the rising edges of ΦOS. With pOS on both pins, that sample is always '1', so the LH5810 never detects a falling edge. The fix is still necessary, because the hardware has PΦ at GND.

The FPGA build of `nano` showed the fault. There the LH5810 samples pOS as data on an edge of pOS, which is a race. Some samples are '0', so OPC takes the bus value at random. The RTC lines on PC0-PC5 then get random values, and `TIME` prints wrong digits and does not count. Both board files now tie PΦ to '0'.

### F5. Open bus

The ROM probes the module areas for RAM. It writes 5AH and reads it back at 0000H, 0100H, 3800H to 3F00H, 4800H, 8000H to 9000H, and at B00AH, B00BH and DC00H in ME1. No chip drives the data bus at these addresses. The VHDL bus then floats to 'Z', and the cpu5801 reads it as undefined. The undefined value goes into the CPU registers: in the run the ROM writes `XXXXXXX1` to B00AH.

Sail and the reference board read FF on the open bus. The real bus is not pulled up on the schematic, but the 47 ohm series resistors and the bus capacitance keep a defined level. The fix `pullup` adds weak 'H' drivers to the data bus. With the fix, all open-bus reads give FF and the ROM finds no module, as on Sail.

### F6. LH5810 input pins

The schematic, PockEmul and the pc1500emu notes agree on the wiring of these LH5810 inputs:

| Pin | Board | VHDL board now |
|---|---|---|
| SD1 | Pulled up to Vcc through 100 ohm (IMG_4641) | `CMT_IN` |
| CL1 | Connected to CL0 (IMG_4641, PockEmul `CLI = CLO`) | `'0'` |
| PB2 | Cassette input CMT IN (connector, PockEmul) | Not driven |
| PB3 | Jumper: Vcc on the export model, GND on the Japanese model | Not driven |
| PB4 | GND | Not driven |
| PB7 | ON key through the Schmitt circuit (service manual, IMG_4649) | Not driven |

The MSK register reads CL1, SD1, PB7 and IRQ in its high nibble. In the first runs PB7 floated, so the ROM read `01Z00000` from MSK. The test bench `tb_coh.vhd` now drives PB7 low (key released) and the other PB pins with weak 'H'. The netlist is not changed yet. The export ROM tests PB3 in its keyboard code (pc1500emu notes), so PB3 must read 1 for the export ROM.

### F7. RTC DATA OUT and TP

The netlist had DATA OUT on PB5 and TP on PB6. PockEmul (`pc1500.cpp`: "PB5 = TP, PB6 = DATA") and the pc1500emu notes both give the opposite. Both netlists now have TP on PB5 and DATA OUT on PB6.

The other RTC lines agree in all three sources. DATA IN is PC0, STB is PC1 and CLK is PC2. C0, C1 and C2 are PC3, PC4 and PC5, and OUT ENBL is on the C0 net. The run agrees with this map. At cold start the ROM writes OPC as C0, C0, C2, C2, C0, C0. That pulses STB (PC1) with the command 000 (register hold) and with CLK and DATA IN low.

### F8. Writes to the read-only half of the system RAM

The TC5514 pair is selected at 7800H-7FFFH, and AD10 holds its R/W input high above 7C00H. A write there makes the TC5514 drive the bus while the CPU drives it too. The VHDL bus becomes undefined for that cycle. The real board has the same contention, which the 47 ohm series resistors limit. The write has no effect in either case. The ROM makes one such write, at the end of a fill loop.

### F9. HM6116 tAW violations

With the fixes, the HM6116 model still reports 24 violations of "address changed during write cycle". Each one is on a write that follows an access to another chip. This is the start of the cycle version of F2: the address changes in an earlier delta cycle than the chip select. No visible access differs, so no wrong data was read back in this run. One fix writes the RAM models on the rising edge of the write strobe. Another fix holds R/W high in the first clock of the cycle. The second option needs F3 to be fixed first, because the LH5810 then samples in the middle of the cycle.

Correction: with the new CPU wrapper, R/W is low only from one clock after R1 to one clock after R2, and the address changes one clock after R/W goes high. The run with the new wrapper reports no assertion of any model.

### F10. CE-155 bank select

`devices/ce155/sim/CE155.vhd` ties the G2B enable of its TC40H138 to '1'. That input is active low, so the decoder is always disabled and the bank at 3800H-3FFFH is never selected. Sail models the CE-155 RAM at 3800H-3FFFH and 4800H-5FFFH. The decoder inputs are also in the order AD11, AD13, AD12, which needs a source. The board does not use the CE-155 model, so the run does not test it.

Correction: G2B is now tied to '0' in the model and in the RTL, and `tb_ce155_rtl.vhd` writes and reads the bank. The source is the Sail memory map, not a schematic.

### F11. Display outputs

`SC882G.vhd` stores the display RAM but does not drive its segment outputs S1 to S40 or use HA, DIS, VA and VB. `LF8082GE.vhd` has ports and no behavior. So the board has no display image. The segment map is in PockEmul (`Lcdc_pc1500`) and in the Sail viewer (`sail5801/src/c/pc1500_view.c`). These are the sources for this work.

Correction: the SC882G drives S1 to S40 for the back-plate phase that HA steps, while DIS is set. The LF8082GE glass stores the dots of each phase that H0 to H7 select. Its `sdl` architecture draws them in an SDL3 window with the look of the Sail LCD. The board now connects HIN to HA, as the Service Manual gives. `tools/pc1500_sdl.sh` runs the board to `NEW0?:CHECK`. See `LCD.md`.

### F12. Extra instruction reads of the cpu5801

In some cycles the cpu5801 core reads the next instruction byte again. The Sail model does not. For example, in the `LOP` loop at E00AH the cpu5801 also reads E00CH twice in each turn. These reads are in the ROM area, so software cannot see them. A device that changes state on a read sees them. The LH5810 U register is one: a read of it clears the RD flag. No code runs from the I/O area, so this does not happen on the PC-1500.

### F13. Differences in the Sail board model

The comparison also found three places where the Sail board model `sail5801/src/sail/pc1500_bus.sail` and `pc1500_lh5810.sail` differ from the hardware:

1. Reads at 7C00H-7FFFH return FF. The hardware and PockEmul read the mirror of 7800H-7BFFH.
2. The MSK register reads SD1 as 0. On the board SD1 is pulled up, so bit 6 reads 1.
3. BFO is held at 0, so the decoder is always enabled. On the board, the BF flip-flop must be set by the ON key first.

None of these changes the run, because the ROM does not depend on them during the cold start. The reference board of this report uses the VHDL map, not the Sail map.

### F14. RTC part

The board has a uPD1990AC. The model is a uPD4990AC, which has the same 14-pin order (uPD4990A data sheet, page 1) and a larger command set. The uPD4990AC accepts the uPD1990AC commands that the ROM uses, so the model is coherent for the ROM.

### F15. LH5810 write sampling

The LH5810 RTL takes a register write on each rising edge of ΦOS while it is selected and R/W is low. The timing chart IMG_4667 shows that the chip takes the write at F1: its port outputs change tDR after that falling edge. With the new CPU wrapper, an LH5810 write cycle is three pOS periods long, and the RTL writes the register at R2 and again at R3, with the same data. For most registers the second write has no effect. A write to the L register (RS = 0110) starts the transmitter twice. The ROM does not transmit in the run, so the run does not test this case. `LH5801_bus_timing.md` lists this and the other bus differences.

## Per-file verdict

| File | Part | Verdict |
|---|---|---|
| `TC40H000F.vhd` | Quad NAND | Agrees with the data sheet |
| `TC50H001F.vhd` | Hex non-inverting buffer | Agrees with the data sheet (TC50H001 is the non-inverting type) |
| `TC40H138.vhd` | 3-to-8 decoder | Agrees with the data sheet. Undefined select gives 'X' and an error report |
| `TC40H139.vhd` | Dual 2-to-4 decoder | Agrees with the data sheet |
| `HM6116.vhd` | 2K x 8 static RAM | Agrees with the data sheet. Level-sensitive write, see F2 and F9 |
| `TC5514.vhd` | 1K x 4 static RAM | Agrees with the data sheet. Level-sensitive write, see F2 |
| `sc613128f.vhd`, `SC613128F_pkg.vhd` | 16K x 8 ROM | The contents are byte-identical to `PC-1500.ROM`. Reset vector E000H |
| `SC882G.vhd` | LCD driver | 80-word RAM and segment outputs (F1, F11 corrected) |
| `LF8082GE.vhd` | LCD panel | Glass model, SDL3 window in `LF8082GE_sdl.vhd` (F11 corrected) |
| `uPD4990AC.vhd` | Calendar clock | Coherent for the ROM (F14). Wiring corrected (F7) |
| `LH5801.vhd` | CPU pins | Wraps `components/rtl/LH5801_core.vhd`. Bus cycle as in the LH5810 timing charts (`LH5801_bus_timing.md`) |
| `devices/ce155/sim/CE155.vhd` | 8 KB RAM module | F10 corrected. Not on the board |
| `PC1500.vhd` | Board | Decode and memory map agree with all sources. Open bus, PΦ and LH5810 inputs need F4, F5 and F6 |

## Cross-check tables

### Memory map

| Area | VHDL netlist | Sail `pc1500_bus.sail` | PockEmul | Technical Reference |
|---|---|---|---|---|
| 0000H-3FFFH (Y0) | Open bus | Open bus (RAM with options) | Module | Module area |
| 4000H-47FFH (S0) | HM6116 | RAM | RAM | User RAM |
| 4800H-6FFFH (S1-S5) | Open bus | Open bus (RAM with options) | Option RAM | Option RAM |
| 7000H-77FFH (S6) | SC882G, mirrored every 200H | Display, mirrored to 7600H | Display, mirrored to 7600H | 7600H-77FFH display |
| 7800H-7BFFH (S7) | TC5514 pair | RAM | RAM | System RAM |
| 7C00H-7FFFH (S7) | Mirror, read only | FF (F13) | Mirror, write inhibited | Not stated |
| 8000H-BFFFH (Y2) | Open bus | Open bus | Module | Module ROM |
| C000H-FFFFH (Y3, ME0) | ROM | ROM | ROM | System ROM |
| F000H-F00FH (ME1) | LH5810, mirrored where AD13 = AD12 = 1 | LH5810, same mirror | LH5810 | F000H-F00FH of ME1 (p.97) |

### LH5810 connections

| Pin | VHDL netlist | Schematic | PockEmul and pc1500emu |
|---|---|---|---|
| RS3-RS0 | AD3-AD0 | Labels unclear | AD3-AD0 (Technical Reference p.97 and p.114 agree) |
| CS0, CS1, CS2 | AD12, AD13, Y3 | AD12, AD13, Y3 through a diode | Mirror on AD13 = AD12 = 1 |
| ME0, ME1 | CPU, chip select on ME1 | CPU | ME1 |
| INT | CPU MI, 100 ohm pull-down, NMI at GND | Same | INT to the CPU interrupt |
| PΦ | GND (F4) | GND | Not used |
| PA0-PA7 | Key strobes | Key strobes | Key strobes |
| PB7 | Not driven (F6) | ON key through the Schmitt circuit | ON key |
| PC0-PC5 | RTC | RTC | RTC, same order |
| PC6 | Buzzer gate | Buzzer gate | Buzzer |
| PC7 | Connector | Connector | Not used |

## How to run the comparison again

The scripts are in `tools/coherence/`. They need GHDL, the strict Sail model built in `sail5801` (`make test` there builds it), the cpu5801 sources, and the PC-1500 ROM.

1. Set the locations: `SAIL_LH5801` (the `sail5801` directory), `CPU5801_DIR` (it must contain `src/lh5801.vhd` and the other cpu5801 sources), and `SAIL_DIR` (the default is `opam var sail:share`).
2. Run `tools/coherence/run.sh 2000000 --fix sc882g --fix pphi --fix pullup` from the repository root. The first argument is the number of VHDL accesses to log.
3. Read the last line. "identical for N visible accesses" means that the two boards agree. Otherwise the script prints the first difference with ten accesses before it.

The run takes about 5 minutes. The work files go to `build/coherence/`. To see the effect of one fix, leave out its `--fix` option.

## Open points

1. Apply F1, F4, F5 and F6 to the models in the repository, then run `tools/pc1500_rtl.sh` and the full LH5810 regression. F2 and F3 are in the repository now.
2. Done: the SC882G model has the real 80-word RAM and the map from B to the word index.
3. Make the LH5810 take a write once, at F1 (F15).
4. Done: the SC882G segment outputs and the LF8082GE panel follow the Sail segment map (`LCD.md`).
5. Run the comparison past `NEW0?:CHECK` with key presses, to test the keyboard path and the RTC commands of `TIME`.
