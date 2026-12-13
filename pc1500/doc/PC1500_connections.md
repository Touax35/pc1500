# PC-1500 board connections

The netlist of `PC1500.vhd` and `rtl/PC1500.vhd`, as read from page 154 of the schematic: `Technical_Reference_Manuals/Schematics.pdf` (page 2) and thirteen photographs of the same page (`IMG_4636` to `IMG_4648`, in the repository root of the superproject, not committed here). The photographs are sharper than the PDF, but the address and data bundles still run side by side over long distances, so a net is marked **read** only where a label or a short wire shows it. **Inferred** means from the service manual text or from the behaviour of the chips, **open** means not settled.

## Chip select and decode

| Net | Connection | Status |
|---|---|---|
| TC40H139 section 1 | 1G = BFO, 1A = AD14, 1B = AD15; 1Y0 = Y0 (module), 1Y1 = Y1 (to TC40H138 G2A), 1Y2 = Y2 (module), 1Y3 = Y3 (ROM and I/O) | read |
| TC40H138 | A = AD11, B = AD12, C = AD13, G1 = ME0, G2A = Y1, G2B = low; Y0 = S0 (HM6116 CS), Y1 to Y3 = S1 to S3 (module), Y6 = S6, Y7 = S7 (TC5514 pair) | read (G2B inferred, "normally low") |
| TC40H139 section 2 | 2G = S6, 2A = AD8, 2B = DME0; 2Y2 and 2Y3 each into a NAND with VGG: V2 = not 2Y2, V3 = not 2Y3 | read |
| LH5810 chip select | CS0 = AD12, CS1 = AD13, nCS2 = Y3 (a diode and a 100 ohm pull-down, so nCS2 follows Y3) | read |
| LH5810 register select | RS1 = AD1, RS0 = AD2 as labelled; RS3 and RS2 not traced | **open** (the model keeps RS = AD3:AD0) |
| LH5810 memory enables | ME0 and ME1 pins both connected to the CPU outputs; the chip select uses ME1 (decision D9, changed 2026-12-13) | inferred |

## Memory

| Part | Connection | Status |
|---|---|---|
| ROM SC-613128F | OE1 = DME0 with a 560 ohm pull-down (active high); the other enable = Y3 (active low); A0-A13 = AD0-AD13 scrambled; D0-D7 straight | read |
| HM6116 (user RAM) | CS = S0, OE = OD, R/W = CPU R/W, A and D scrambled | read (service manual 4-1 table) |
| TC5514 x 2 | CE = S7; R/W = CPU R/W OR AD10 (two diodes and 5.6 k to ground); RAM1 on D0-D3, RAM2 on D4-D7 | read |
| Display chips SC-882G | V2 selects chips 1 and 3, V3 selects chips 2 and 4; chips 1 and 2 use D0-D3 (DIO1 = D0), chips 3 and 4 use D4-D7 (DIO1 = D4); address B1..B8 = AD1, AD2, AD3, AD4, AD0, AD5, AD6, AD7; HA from the CPU, DIS = DISP, VA, VB from the supply | read (photographs) |
| Memory map | 0000-3FFF Y0, 4000-47FF HM6116, 7000-75FF unused, 7600-76FF chips 1 and 3, 7700-77FF chips 2 and 4, 7800-7BFF TC5514 (7C00-7FFF read only), 8000-BFFF Y2, C000-FFFF ROM; the LH5810 shares C000-FFFF (ME1) | service manual |

## CPU and I/O

| Net | Connection | Status |
|---|---|---|
| CPU clock | 2.6 MHz ceramic resonator on XL0 and XL1; pOS to the LH5810 PHI_OS and, through a buffer and 10 ohm, to the connector | read |
| LH5810 reset | "I/O CPU RESET" line shared with the CPU RESET, through the TC50H001F buffer | read |
| WAIT | LH5810 WAIT output to the CPU WAIT | inferred |
| DME0, DME1, W1, INT | LH5810 outputs and W1 to the connector; INT is the MI input of the CPU (decision D7), with the polarity left open | open |
| Buzzer | TC40H000F gate: one input tied to VGG, the other pulled up by 100 ohm to Vcc and pulled low by two DAP202 diodes, one from LH5810 PC6 (read, IMG_4641/4648); the second diode source is not traced (service manual: CMT OUT). PC7 goes to the connector only. Output drives the piezo against VGG | PC6 read; second input open |
| RTC uPD1990AC | pins as drawn: C2, C1, C0, STB, CS, DATA IN, GND on one side; CLK, DATA OUT, TP, OUT ENBL, XTAL, XTAL, Vdd on the other; 32.768 kHz crystal DT-38 with 15 pF and 30 pF, two 56 ohm pull-ups. Six lines run from the LH5810 PC port, but PC6 also feeds the buzzer diode and PC7 goes to the connector, so the model's CLK = PC6 is probably wrong. CLK and DATA OUT loop towards the PB port | open (which PC or PB pin drives which RTC pin) |
| Key matrix | PA0-PA7 strobes, IN0-IN7 returns; BREAK to BFI and, through the Schmitt circuit, to PB7 | service manual |

## Changes made to the models from this

`PC1500.vhd` and `rtl/PC1500.vhd`: ROM OE1 polarity, TC40H139 section 2 (2B = DME0), display chip pairing, nibble assignment and address scramble, NMI no longer driven by INT, INT wired to MI through an assumed inversion. The LH5810 chip select moved from ME0 to ME1.

## Added from IMG_4641 to IMG_4648

- LH5810 pin ring confirmed: IRQ, RESET, INT, WAIT, DME1, DME0, W1, W0, ME1, ME0, R/W, RS3, RS2 on top; RS1 = AD1, RS0 = AD2, CS2 (through diode from Y3), CS1 = AD13, CS0 = AD12 on the right. RS3 and RS2 still not traced.
- Power-on reset: Vcc through a TC50H001F buffer, 10 ohm and 33 kohm into 1 uF with a diode across it; the tap between the 10 ohm and the 33 kohm is "I/O CPU RESET", shared by the LH5801 RESET and the LH5810 RESET pins.
- External RESET (connector): LH5810 PB7 through a TC50H001F buffer, a diode to Vcc, 560 ohm / 26 pF / 56 ohm / 0.1 uF filter, then a 2SC2412 transistor and 5.6 ohm. Modelled as not connected.
- Connector: INT(IRQ) and W1 each have a 100 ohm pull-down; R/W, OD, ME1 and DME0 go out through TC50H001F buffers, DME1 directly, pOS through a buffer and 10 ohm.
- HM6116 address pins are scrambled (A10 = AD0, A0 = AD10, ...), which does not change behaviour, only the stored order.
- TC5514 R/W through two DAN202 diodes (R/W, AD10) and 560 ohm to ground: confirmed.
- Not yet found anywhere on these photographs: the SC882G internal scan and the LF8082GE segment map (the panel is drawn only as pin rows S1 to S40, H0 to H7).
