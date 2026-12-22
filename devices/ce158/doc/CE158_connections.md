# CE-158 board connections

This document is the netlist of `devices/ce158/sim/CE158.vhd`. The CE-158 is the Sharp RS-232C and parallel interface for the PC-1500. There are three sources:

- The CE-158 schematic, read from sixteen photographs (`IMG_4651` to `IMG_4666` in `ce158/`, not committed).
- The CE-158 service manual (`Technical_Reference_Manuals/CE158 Service manual.pdf`). Page numbers in this document are the printed page numbers. The circuit diagram is on page 21. Pages 7 and 8 have simplified drawings of the clock, the chip selects, TPB and INT.
- The MC14569B data sheet (`Technical_Reference_Manuals/datasheet/MC14569B-D.pdf`, onsemi, Rev. 9). The HD14569B is the Hitachi part of the same type.

Bundles of wires run side by side over long distances on the drawing, so each net has a status:

- **Manual**: the service manual shows the net. This status replaces a photograph reading when the two disagree.
- **Read**: a label or a short wire on the photographs shows the net.
- **Firmware**: the original ROM code shows the net. The source is the disassembly of Jeff Birt in `lhconf/rom/ce158-patched-birt-bd6a84a`, mainly `CE-158_ROM_HIGH.lh5801.asm` and `lib/CE-158.lib`. Built with no option, it gives the original ROM, the two bank dumps in `lhconf/rom/ce158`.
- **Inferred**: the function needs the net, but no photograph shows it.
- **Open**: the net is not settled.

## Memory map

All I/O is in the ME1 space. The decoder answers for D000-DFFF only.

| Address (ME1) | Device | Select | Status |
|---|---|---|---|
| D000-D00F (mirrors to D1FF) | LH5811 I/O controller | TC40H138 Y0 | Manual (page 8), firmware |
| D200-D203 (mirrors to D3FF) | CDP1854A UART | TC40H138 Y1, CS1 = A9 | Manual (page 7), firmware |
| DE00 (mirrors to DFFF) | Interrupt ID: D7 = not INT | TC40H138 Y7, TC40H368 | Manual (page 21), firmware (`CE158_IR_REG`) |
| 8000-9FFF (ME0, PV = 1) | ROM SC613128A07, 8 KiB bank chosen by PU | NAND(A15, PV, DME0) | Read |

## Address decoder

| Part | Connection | Status |
|---|---|---|
| TC40H010 gate 3 (pins 9, 10, 11 to 8) | NAND(A15, A14, A12), output to TC40H138 G2A and to the UART CS2 | Manual (pages 7, 21) |
| TC40H138 | A = A9, B = A10, C = A11, G1 = ME1, G2A = NAND above, G2B = A13 | Read |
| TC40H138 outputs | Y0 to LH5811 select, Y1 to UART, Y7 to the interrupt ID buffer | Read |
| TC40H027 gate 1 (pins 2, 13, 1 to 12) | NOR(A13, A11, A10). The output wire is not traced. The model leaves it open | Open |

## UART strobe (TPB)

The CDP1854A in Mode 1 latches a write on the trailing edge of a positive pulse on TPB. The board makes that pulse from the CPU clock pOS.

| Part | Connection | Status |
|---|---|---|
| TC40H074 flip-flop 1 | D = Y1, CK = pOS, PR = ME1, CL = VCC | Manual (page 8) |
| TC40H074 flip-flop 2 | All inputs to VCC, not used | Read |
| TC40H027 gate 3 (pins 11, 10, 9 to 8) | TPB = NOR(Y1, pOS, Q) | Manual (pages 8, 21) |
| UART CS3 | Q_n of flip-flop 1 | Manual (page 21) |

ME1 low holds the flip-flop preset, so Q = 1 and TPB = 0. The first rising edge of pOS in a UART cycle clears Q. TPB is then high for the next low half of pOS (385 ns at 1.3 MHz), while the data on the bus is valid. The timing diagram on page 8 of the manual shows the same sequence. The manual gives the reason for the flip-flop: without it, Y1 and pOS together make two pulses in one access.

## UART CDP1854A

| Pin | Connection | Status |
|---|---|---|
| MODE (pin 2), VDD | VDD, so Mode 1 (CDP1800 bus) | Read |
| CS1 | A9 | Read (label) |
| CS2 (active low) | NAND(A15, A14, A12) | Manual (pages 7, 21). The photograph reading had Y1 |
| CS3 | TC40H074 Q_n | Manual (page 21). The drawing on page 7 is simplified and shows Q |
| RD/WR (MRD on the drawing) | A1 | Read (label) |
| RSEL | A0 | Read (label) |
| TPB | TC40H027 gate 3 output | Read |
| T BUS, R BUS | Data bus D0-D7, joined | Read |
| T CLOCK, R CLOCK | HD14569B PE OUT (pin 1) | Manual (page 7) |
| SDO | TC40H368 buffers 2 and 3 in series, then the SN75188 TD driver | Read |
| SDI | SN75189A RD receiver, through 2.2 ohm | Read |
| DA | TC40H368 buffer 4 (inverting) to the LH5811 IRQ | Read |
| ES, PSI | VDD (not used) | Read |
| CTS | GND | Inferred. The firmware reads CTS on the LH5811, not on the UART |
| CLEAR | Not traced. The model ties it high | Open |
| INT, FE, PE/OE, RTS, THRE | Not connected | Read |

The firmware addresses: D200 writes a character, D201 writes the control register, D202 reads a character, D203 reads the status.

## Baud rate

A 153.6 kHz ceramic resonator (EFM) runs on TC40H010 gate 1 (pins 1, 2, 13 to 12), with 4.7 Mohm, 3.3 kohm and 2 x 37 pF. Pins 2 and 13 come from the power switch (SW2) through 150 kohm. TC40H027 gate 2 (pins 3, 4, 5 to 6, two inputs to GND) buffers it into the HD14569B. The HD14569B is a programmable divide-by-N counter. Its output PE OUT is the UART clock, at 16 times the baud rate (manual page 7).

HD14569B pins (manual page 19, data sheet):

| HD14569B | MC14569B | CE-158 connection |
|---|---|---|
| PE OUT (1) | Zero Detect | UART T CLOCK and R CLOCK |
| CTL A (2), CTL B (10) | CTL1, CTL2 | GND (binary) |
| DP A1-A4 (3-6) | P0-P3 | See the table below |
| CF (7) | Cascade Feedback | VCC (normal use) |
| Clock (9) | Clock | TC40H027 gate 2 |
| DP B1-B4 (11-14) | P4-P7 | See the table below |
| Q (15) | Q | Not connected |

The data sheet gives this behaviour, and the model follows it:

- CTL low selects binary for a stage. CTL high selects BCD.
- PE OUT is high for one clock in every N clocks. The counter loads N again when its count reaches 1.
- N = 0 gives the full count (256 in binary). N = 1 is an illegal state, and PE OUT stays low.
- Q is active only when P7 is high.
- The typical delay at 5 V is 420 ns for the rising edge of PE OUT and 380 ns for the falling edge. The model uses 400 ns.

The manual (page 7) says that PC0-PC4, PA6 and PA7 set the ratio, and that the rate is 300 bd after power-on. The drawing on page 7 shows DP A1 to GND, and 100 kohm x 2 pull-ups to VCC on DP A2 and DP A3. The baud table of the firmware (`TBL_WORDLEN` at 83D0) fixes the order of the other connections. The firmware writes the table byte v as PA7 = bit 0 of v, and PC = (v shifted right) OR 80H. It sets PA6 for 4800 bd in the `CE158_48` build. Only one connection gives a ratio of 16 times the baud rate for all eight table rates:

| DP input | A1 | A2 | A3 | A4 | B1 | B2 | B3 | B4 |
|---|---|---|---|---|---|---|---|---|
| Signal | GND | PA6 | PA7 | PC0 | PC1 | PC2 | PC3 | PC4 |
| Weight | 1 | 2 | 4 | 8 | 16 | 32 | 64 | 128 |

N = 2 PA6 + 4 PA7 + 8 x PC(4:0), in binary mode (CTL A = CTL B = 0). The DP weights come from the data sheet: P0 = 1 up to P7 = 128. The table gives N = 192, 96, 88, 48, 32, 16, 8 and 4 for 50, 100, 110, 200, 300, 600, 1200 and 2400 bd. 153.6 kHz / (16 N) gives these rates exactly, except 110 bd (109.1 bd). The status of the DP connections is manual for A1, A2 and A3 (page 7) and firmware for the others. With DP A1 at GND, N is always even, so the illegal N = 1 cannot occur.

The divider takes a new N only when its count ends. After a change from 50 bd, the first UART clock period is therefore up to 1.25 ms long. The testbench waits 2 ms after a rate change.

## LH5811 I/O controller

The LH5811 is the LH5810 in a different package. The model uses `components/rtl/LH5810.vhd`.

| Pin | Connection | Status |
|---|---|---|
| CS0, CS1 | VCC | Manual (page 21). The photograph reading had Y0 inverted |
| CS2 (active low) | GND | Manual (page 21) |
| RS3-RS0 | A3-A0 | Read (labels A0, A1, A2, A3) |
| pin 34 (ME0 in the data sheet list) | TC40H368 buffer 1 (pin 3), that is Y0 inverted | Manual (pages 8, 21). The photograph reading had the bus ME1 |
| pin 35 (ME1), W0, W1 | GND | Manual (page 21), read |
| R/W, D0-D7, pOS | Bus | Read |
| RESET | Power-on reset node (see below) | Read |
| IRQ | UART DA, inverted (TC40H368 buffer 4) | Read |
| INT | Connector INT and TC40H368 buffer 6 (D7 of DE00) | Read |
| WAIT, DME0, DME1 | Not connected | Read |
| PΦ, CL1, SD1 | GND | Manual (page 21) |
| LC | Not connected. The model ties it low | Manual (page 21) |

### LH5811 chip select (pin 34)

The circuit diagram (manual page 21) ties pin 35 (ME1) to GND with W0 and W1, and CS0 and CS1 to VCC. Pin 34 (ME0) gets Y0 inverted. Y0 already includes the bus ME1, because ME1 drives the G1 input of the TC40H138. The drawing on page 8 shows the same thing: "G1 · G2a · G2b · A · B · C = ME0". So pin 34 is the only chip select of the LH5811 on this board. The LH5810 RTL selects the chip with its ME1 port (decision D9 in `PLAN.md`). With the pins connected by name, the LH5811 never answers. The firmware addresses it in ME1 at D000-D00F, so it must answer.

The generic `SELECT_ON_PIN34` of `CE158` handles this. TRUE (the default) connects the pin 34 net to the ME1 port of the RTL, and the chip answers. FALSE connects the pins by name. This board is evidence on D9: on the CE-158, the select comes in on pin 34. The project owner decides whether D9 changes.

### Ports

| Bit | PA (D00E) | PB (D00F) | PC (D008) |
|---|---|---|---|
| 0 | DTR out | DATA2 out | Baud |
| 1 | RTS out | DATA3 out | Baud |
| 2 | CTS in | DATA4 out | Baud |
| 3 | CD in | DATA5 out | Baud |
| 4 | DSR in | DATA6 out | Baud |
| 5 | Low battery in | DATA7 out | DATA1 out |
| 6 | Baud (4800) | DATA8 out | STROBE out (one-shot) |
| 7 | Baud (2400) | BUSY in | INIT out |

Status: firmware (`SET_DTR_RTS`, `RXCOM`, `HB_CFG_URT_BD`, the LPT output routine) and read (the SN74LS04 gates). The firmware sets DDA = C3 and DDB = 7F. All PA and PB lines have 150 kohm pull-ups (BLOCKR 150 kohm x 10).

## RS-232C connector DB-25 (A)

| Pin | Signal | Path | Status |
|---|---|---|---|
| 2 | TD | UART SDO, two TC40H368 inversions, SN75188 gate (pins 9, 10 to 8) | Read |
| 3 | RD | SN75189A (pins 13 to 11, 220 pF), 2.2 ohm, UART SDI | Read |
| 4 | RTS | PA1, SN75188 gate (pins 4, 5 to 6) | Read (PA bit from firmware) |
| 5 | CTS | SN75189A (pins 10 to 8, 220 pF), 2.2 ohm, PA2 | Read |
| 6 | DSR | SN75189A (pins 1 to 3, 220 pF, 4.7 kohm), 2.2 ohm, PA4 | Read |
| 8 | DCD | SN75189A (pins 4 to 6, 220 pF, 4.7 kohm), 2.2 ohm, PA3 | Read |
| 20 | DTR | PA0, SN75188 gate (pins 11, 12, 13) | Read (PA bit from firmware) |
| 1, 7 | GND | GND | Read |

The SN75188 gates invert. PA0 = 0 drives DTR positive (on). The SN75189A gates also invert. A positive line (on) reads as 0 on the port. An open line reads as 1 ("not ready"). The firmware fails a transfer when CTS, CD or DSR read 1 (`lhconf/doc/ce158.md`).

## Parallel connector DB-25 (B)

Two SN74LS04 packages invert all the lines.

| Pin | Signal | Path | Status |
|---|---|---|---|
| 2-9 | DATA1-DATA8 | PC5, PB0-PB6, one inversion each | Read, firmware (the firmware sends the complement of the byte) |
| 10 | BUSY | 10 kohm pull-up to VDD, one inversion, PB7 | Read |
| 11 | INIT (active low) | PC7, two inversions | Read |
| 1 | STROBE (active low) | PC6, diode L1, 0.01 uF, one inversion (one-shot, see below) | Read |
| 14-25, 13 | GND | GND | Read |

An open BUSY line reads as busy (PB7 = 0). The firmware then does not send.

## Analog part

The simulation models the analog circuits with VHDL `real` signals in volts (`devices/ce158/sim/CE158_analog.vhd`, `../../rtl/SN75188.vhd`, `../../rtl/SN75189A.vhd`). Each model is first order. A value that the schematic does not print is a generic, and the table gives the reason for its default.

### Power supply

| Block | Schematic | Model |
|---|---|---|
| Battery | Ni-Cd AA x 4, 4.8 V | Open-circuit voltage from the state of charge: 1.00 V, 1.18 V, 1.30 V and 1.40 V per cell at 0 %, 10 %, 90 % and 100 %. Capacity 500 mAh, internal resistance 0.2 ohm (generics) |
| Load | Manual page 1: 4.8 V, 0.80 W, about 3 hours of operation, 15 hours to charge | 165 mA with the switch on (generic `I_RUN_MA`). 500 mAh / 165 mA = 3.0 h, which agrees with the manual. A 15-hour charge suggests about 50 mA (C/10). The model gives 27 mA from a 7.5 V adapter. The EA-21A output voltage is not in the manual |
| Adapter | EA-21A jack, data line filter ESD-H-14B, 1 W 100 ohm, 2 x 10D-1 | Charge current = (V_ADAPTER - 0.6 V - pack voltage) / 100 ohm. The adapter also feeds the load |
| Main node | Diode 1588L1, 220 uF, 1 uF | Rail minus 0.6 V |
| Low-battery detector | 2SA937R, HZ3B LL01 zener, RV, 560 kohm, 3.3 kohm, 50 V 1 uF, 2SC2021RS with 100 kohm to VCC (manual page 4) | LOWBAT = 1 below 3.2 V on the main node, which is about 4.4 V (1.1 V per cell) at the pack. RV sets the real threshold. The parts list and the text on page 4 give RV = 22 kohm, and the drawing on page 21 gives 220 kohm. The output needs VCC. The manual says that SW6 turns on the 2SA937R while the power is on, and that the CPU reads PA5 at each receive and transmit step |
| Power switch | Switch pins 4, 5, 6 and 1, 2, 3, B822 x 2 with 0.56 ohm, C2021 | On when the switch is ON and VCC is present. The C2021 base takes its current from VCC through 15 kohm |
| Converter | H1750, C945, D794A, 1588L2 x 2, 10 uF, 12 kohm | Vc+ and Vc- go to +/-(2.8 x input - 0.6 V) with a 3 ms time constant. The manual (page 4) gives VC+ = +9.0 V and VC- = -9.0 V. The gain 2.8 gives +/-8.9 V from a 4.8 V pack and +/-9.8 V from a pack at 80 % |
| Regulator | TA78L005AP from Vc+ | VDD = min(5.0 V, Vc+ - 1.7 V) |

With the switch off, Vc+ decays with 10 ms (regulator load) and Vc- with 120 ms (12 kohm x 10 uF).

### Power-on reset

A 1 uF capacitor goes from VCC to the RESET node, 10 kohm and diode L1 go from the node to GND. The node follows VCC at power-on and then decays with 10 ms. RESET is high while the node is above VCC / 2. The simulation releases RESET 7.3 ms after VCC starts to rise.

### RS-232 driver and receiver

| Part | Model |
|---|---|
| SN75188 | Output high = Vc+ - 1.5 V, low = Vc- + 1.5 V. 300 ohm output resistance into a 5 kohm line load (generic `RS232_LOAD`). Slew time constant 300 ns. 0 V without a supply |
| SN75189A | First-order input filter, 1 us (the 220 pF response-control capacitor). Thresholds 2.0 V up and 1.0 V down (data sheet ranges 1.75-2.25 V and 0.75-1.25 V). Output low without VDD |

With a pack at 80 %, the TD, DTR and RTS lines swing between about +8 V and -8 V into 5 kohm. The manual (page 1) gives +5 V to +10 V and -5 V to -10 V into 3 to 7 kohm.

### STROBE one-shot

PC6 drives diode L1 into a node with 100 kohm to GND. A 0.01 uF capacitor couples that node to the input of an SN74LS04, which has 1.5 kohm to GND. A rising PC6 gives a pulse that decays with 15 us. A falling PC6 gives no pulse. The model adds the TTL input current (0.36 mA x 1.5 kohm) and uses a 1.3 V threshold. The simulation gives a STROBE pulse of 21 us. The firmware holds PC6 high for a delay loop, so the pulse width does not depend on the firmware.

## Open points

- The output of TC40H027 gate 1, NOR(A13, A11, A10), is not traced.
- The UART CLEAR pin is not traced. The model starts the UART cleared and ties CLEAR high.
- The UART CTS = GND is inferred. The tests pass with this choice.
- The DP connections A4 and B1-B4 of the HD14569B come from the firmware baud table.
- The H1750 turns ratio, the battery capacity and the low-battery threshold are not in the manual. They are generics. The value of RV is 22 kohm in the parts list and 220 kohm on the drawing.
- The drawing on page 8 shows the INT buffer on D4. The circuit diagram on page 21 and the firmware library show D7. The model uses D7.
- The UART receiver checks the start bit 8 clocks after the falling edge. The data sheet in the manual (page 13) gives 7.5 clocks.
- LH5811 chip select: see "LH5811 chip select (pin 34)". This is a question for decision D9.

### Corrections from the service manual

The manual changed these nets of the photograph reading:

- UART CS2: NAND(A15, A14, A12), not Y1.
- LH5811 pin 34: Y0 inverted, not the bus ME1. CS0 and CS1: VCC, not Y0 inverted.
- HD14569B: CTL low selects binary. The UART clock is PE OUT (pin 1), not Q (pin 15).

The manual confirmed these nets: the TPB flip-flop (D = Y1, CK = pOS), CS3 = Q_n, the DE00 buffer on D7, and DP A1 = GND.
