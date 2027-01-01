# CE-150 connections

This page lists what the RTL of the CE-150 (`devices/ce150/rtl`) assumes, and how sure each fact is. Status: read (from the schematic or a manual page), inferred (from the ROM or from the CE-158), open (not known).

## Bus decode

| Item | Value | Status |
|---|---|---|
| ROM | 8 KB at A000H-BFFFH in ME0, only when PV is low | read (Technical Reference, section 5-4) |
| ROM version byte | BEH at A800H (version 1). A000H reads C0H | read, checked on `CE-150.ROM` |
| LH5811 | CS0 = AD13, CS1 = AD12, nCS2 = not (AD15 and not AD14), RS3:0 = AD3:0, ME1 | read (schematic, page 155) |
| LH5811 registers | B008H OPC, B009H G, B00AH MSK, B00BH IF, B00CH DDA, B00DH DDB, B00EH OPA, B00FH OPB. The chip mirrors over B000H-BFFFH | inferred (the ROM uses B008H-B00FH only) |
| ROM and LH5811 overlap | The ROM answers in ME0 only. The LH5811 answers in ME1 only. B00xH is in both ranges, so the ME1 line separates them | inferred |
| Interrupt | LH5811 INT output joins the INT line, as on the CE-158 | read |
| ROM chip name | Hard to read on the scan. The entity is named `CE150_rom` | open |

## Ports

| Pin | Use | Status |
|---|---|---|
| PC0-PC3 | Motor A (carriage, X). Ring 3, 9, C, 6. Right turn of the ring counts the position up | inferred from the ROM (A316H) |
| PC4-PC7 | Motor B (paper and pen, Y). Same ring (A33CH) | inferred from the ROM |
| PB0, PB1 | Pen mechanism signals | read, protocol open |
| PB2 | Sensor read only by the homing test at A66FH. Modeled as the home sensor of motor A: 1 when X < 4 | inferred. The real meaning (color detection in the pin table) may differ |
| PB6 | Low battery. The ROM test at A600H reads it 4 times. 3 or more reads of 1 mean low battery (sets 79F1H, error 80). So 0 = battery good | observed in a GHDL run |
| PB7 | Paper feed key. 10K pull-down to ground, the key connects the pin to the supply: 0 when released, 1 when pressed. A rising edge sets IF1 of the LH5811. The INT output goes to the IRQ input of the LH5810 of the PC-1500 | read (Sharp service manual CE-150, circuit diagram, page 11). `CE150.vhd` has this polarity (input `FEED_KEY`, pressed = 1). `LH5810_core` sets IF1 on the rising edge. In `nano1500`, `INT_O` goes to the IRQ pin of the LH5810 of the PC-1500, as on the schematic. The ROM reads PB7 only through bit 5 of MSK (A734H). A test with the opposite polarity in the Sail model made the ROM feed paper without a key |
| PA1-PA2 | Remote 0 relay | read |
| PA3-PA4 | Remote 1 relay | read |
| PA5 | PRINT switch. 10K pull-down to ground, the switch connects it to the supply through 10K in position P: 1 in position P, 0 on the dot side. On the dot side the manual calculation is not printed. LPRINT, LLIST and LINE print in both positions | read (same page). The Sail model and the RTL (input `PRINT_SW`, host byte A2 or A3) have it |

## Cassette

The cassette is not in the CE-150 chip. The ROM drives the LH5810 of the PC-1500. CMT IN is PB2 of that chip, and its SD1 is pulled up to VCC (`devices/pc1500/doc/PC1500_connections.md`). So the host side must drive bit 2 of the PB pin values, and `PC1500_core` needs no change for SD1. This is read.

## Color change

Observed in a GHDL run (`COLOR 1`, `2`, `3`, each with `LPRINT`, `PLTLOG=1`): the ROM never reads the color from the hardware. The routine at A519H calls A629H until its own byte 79F3H equals the wanted color. A629H does this: back 45 steps to the stop (A28BH, C = 2DH), two round trips of 30 steps (A665H), add 1 to 79F3H, then the homing test (A66FH). So the revolver must be modeled by the carriage moves. The model counts a round trip with a peak of 25 to 35 steps as half a step, ignores the first one after a reset, and gives color = half steps / 2 modulo 4. What is inferred: that the real ratchet works per half step, and that trips of other lengths do not move it. Nothing is known about the real mechanics.

## Pins as logic

No pull-up and no tri-state is modeled. The pin value of PA and PB is `OPx` when the direction bit is 1, else the input port of `CE150` (PA_EXT, PB_EXT, LOWBAT, the plotter sensor). The data bus is split (DI, DO, DOE) and the INT line is an OR of the INT outputs in `pc1500_emu`.

## Seen in a GHDL run

Board with this CE-150 (ROM and LH5811 only), `CE-150_1.ROM`, 10.4 MHz, `NEW0` then `LPRINT "A"`:

- About 300 ms after reset the ROM writes the LH5811: OPC = 00H, DDA = DFH, OPA = 05H, 01H, 11H, 01H, OPB = 00H, then DDB = 3BH, MSK = 01H and 03H, G = 00H, OPC = 03H, 33H, 00H. So PA5 and PB2, PB6, PB7 are inputs. PB0, PB1, PB3, PB4, PB5 are outputs. This is observed.
- `LPRINT "A"` ended with ERROR 78 (found, fixed). The error code is raised at B0F6H when the RAM byte 79F1H is not 0. The startup routine at A54BH clears 79F1H, then the battery test at A600H reads PB6 four times. Three or more reads of 1 mean low battery, so it sets 79F1H to FFH. The stub left PB6 on its pull-up, so every read gave C4H. The fix is the `LOWBAT` port of `CE150`, default 0, on PB6. With it, 79F1H stays 0 after startup (checked with `WRLOG=79F1-79F1`). A full `LPRINT` run after the fix is not done yet.
- Homing at A66FH: the ROM steps motor A by +30 and -30 (A665H), switches the motors off (A773H), waits, and reads PB2 three times. It repeats up to 14 times until PB2 reads 1 at least two times (the ROM counts the reads of 0 and repeats while that count is 2 or more). `CE150_plotter` gives PB2 = 1 when X < 4. A first try with the opposite polarity failed 14 times, then the ROM set 79F1H and `LPRINT` gave ERROR 78 again. The `lhdump` listing names the branch codes 89 and 8B the wrong way round: 89 branches on a zero result. X starts at 0 and cannot go below 0. Unit test: `tb/tb_ce150_plotter.vhd`.

## Cassette (RTL: `CE150_cmt.vhd`)

| Item | Value | Status |
|---|---|---|
| Byte on the tape | start bit 0, 8 data bits LSB first, 2 stop bits 1 | read (Technical Reference page 68) |
| Bit time | 4096 pOS periods (3.15 ms). The ROM sets G = 17H (internal clock, divide by 4096) and F = 63H | observed in the ROM (BCF9H, BC2AH) |
| Tones | 1 = FX, divider bit 8, period 512 pOS (2.54 kHz). 0 = FY, divider bit 9, period 1024 pOS (1.27 kHz) | from the LH5810 model and a GHDL run (200 us half periods in the leader) |
| Relay 0 | A pulse on PA1 turns it on, PA2 turns it off. Relay 1: PA3 on, PA4 off | observed in BF11H and BF43H. The pulse is about 2 ms |
| CMT IN | PB2 of the PC-1500 LH5810. The ROM times the edges (BE02H). `pc1500_emu` drives it from the encoder. SD1 stays 1 | read, and from the ROM |
| Leader | The encoder sends the 1 tone for 3000000 pOS (2.3 s) after the relay comes on, then the first byte. The real leader is about 3 s | inferred |

## Phase status

| Phase | Status |
|---|---|
| 0 budget | done: `nano_top` with the stub needs 4303 LUT4, 1672 ALU and 28 of 46 BSRAM (Yosys `synth_gowin`, CE-158, CE-155 and CE-150 in). The baseline without the CE-150 was not measured again |
| 0 protocol of the pen | open. The `lhdump` listing is hard to follow. ERROR 78 comes first |
| 0 CMT IN | done: PB2 of the PC-1500 LH5810, SD1 high. `PC1500_core` needs no change, and `pc1500_emu` already ties `CMT_IN` high |
| 1 ROM and I/O chip | done: `tools/ce150_rtl.sh` (10 checks, synthesis clean). `nano1500/tools/test.sh 1500` still shows `NEW0?:CHECK` |
| 2 plotter | `CE150_plotter` done and unit tested (8 checks). Step events are ports of `CE150` (X_POS, Y_POS, X_STEP, X_DIR, Y_STEP, Y_DIR). Pen up and down, color and paper feed answers are not modeled yet |
| 3 link and paper | done: `CE150_link`, `nano_paper`, format in `CE150_link.md`. Pen from the PB0 and PB1 pulses, color from the revolver model of `CE150_plotter` (the first version snooped the write to 79F3H, removed). GHDL `LPRINT "A"` gives 23 packets and an upright A |
| 4 cassette | RTL, link packets and `ce150tape.py` done and unit tested. ROM round trip: see below |
| 5 to 6 | not started |
