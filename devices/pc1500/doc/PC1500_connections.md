# PC-1500 board connections

The netlist of `PC1500.vhd` and `devices/pc1500/rtl/PC1500_core.vhd`, as read from page 154 of the schematic: `manuals/pc1500/Schematics.pdf` (page 2) and thirteen photographs of the same page (`IMG_4636` to `IMG_4648`, in the repository root of the superproject, not committed here). The photographs are sharper than the PDF, but the address and data bundles still run side by side over long distances, so a net is marked **read** only where a label or a short wire shows it. **Inferred** means from the service manual text or from the behaviour of the chips, **open** means not settled.

## Chip select and decode

| Net | Connection | Status |
|---|---|---|
| TC40H139 section 1 | 1G = BFO, 1A = AD14, 1B = AD15; 1Y0 = Y0 (module), 1Y1 = Y1 (to TC40H138 G2A), 1Y2 = Y2 (module), 1Y3 = Y3 (ROM and I/O) | read |
| TC40H138 | A = AD11, B = AD12, C = AD13, G1 = ME0, G2A = Y1, G2B = low; Y0 = S0 (HM6116 CS), Y1 to Y3 = S1 to S3 (module), Y6 = S6, Y7 = S7 (TC5514 pair) | read (G2B inferred, "normally low") |
| TC40H139 section 2 | 2G = S6, 2A = AD8, 2B = DME0; 2Y2 and 2Y3 each into a NAND with VGG: V2 = not 2Y2, V3 = not 2Y3 | read |
| LH5810 chip select | CS0 = AD12, CS1 = AD13, nCS2 = Y3 (a diode and a 100 ohm pull-down, so nCS2 follows Y3) | read |
| LH5810 register select | RS3:RS0 = AD3:AD0 (RS0 = AD0 ... RS3 = AD3). Tech Ref p.97: "AD0~3, AD12~13, DME1 ... address of I/O port is set within F000H to F00FH of the ME1 area"; p.114 pin table lists RS0 to RS3 as AD0 to AD3. Register codes of the LH5810 data sheet therefore give the address directly: OPC 1000 = F008, G = F009, MSK = F00A, IF = F00B, DDA = F00C, DDB = F00D, OPA = F00E, OPB = F00F, F = F007. This matches the ROM use of F00B (IF) in `lhconf/src/boot.asm`. The labels "AD1" and "AD2" read on the RS1/RS0 wires of the drawing are therefore a drawing artefact (crossing wires) | **read** (Tech Ref text) |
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
| DME0, DME1, W1, INT | LH5810 outputs and W1 to the connector. The CPU MI input is pulled down to GND (100 ohm) and is also driven by the LH5810 INT output, which is the same net as the connector INT(IRQ). The pin therefore idles low and goes high on an interrupt (P-channel open drain pulling up). NMI is tied to GND. The simulation board models the net as a weak pull-down plus INT driving '1' or 'Z'; the synthesisable board uses the equivalent logic | read (owner and IMG_4641/4649); the LH5810 RTL `INT_OUT` is the inverse of the pin (see PLAN D7) |
| Buzzer | TC40H000F gate: one input tied to VGG, the other pulled up by 100 ohm to Vcc and pulled low by two DAP202 diodes, one from LH5810 PC6 (read, IMG_4641/4648); the second diode source is not traced (service manual: CMT OUT). PC7 goes to the connector only. Output drives the piezo against VGG | PC6 read; second input open |
| RTC uPD1990AC | DATA IN = PC0, STB = PC1, CLK = PC2, C0 = PC3 (OUT ENBL is on the same net), C1 = PC4, C2 = PC5; CS pulled up by 100 ohm and pulled down by the reset transistor 2SC2412 (so CS is 1 in normal operation); TP goes to PB5 and DATA OUT to PB6, each with a 56 ohm pull-up (PockEmul `pc1500.cpp` uses the same assignment); 32.768 kHz crystal DT-38 with 30 pF and 15 pF | read (IMG_4649), confirmed by PockEmul |
| Key matrix | PA0-PA7 strobes, IN0-IN7 returns; BREAK to BFI and, through the Schmitt circuit, to PB7 | service manual |

## Changes made to the models from this

`PC1500.vhd` and `devices/pc1500/rtl/PC1500.vhd`: ROM OE1 polarity, TC40H139 section 2 (2B = DME0), display chip pairing, nibble assignment and address scramble, NMI no longer driven by INT, INT wired to MI through an assumed inversion. The LH5810 chip select moved from ME0 to ME1.

## Added from IMG_4641 to IMG_4648

- LH5810 pin ring confirmed: IRQ, RESET, INT, WAIT, DME1, DME0, W1, W0, ME1, ME0, R/W, RS3, RS2 on top; RS1 = AD1, RS0 = AD2, CS2 (through diode from Y3), CS1 = AD13, CS0 = AD12 on the right. RS3:RS0 settled by the Tech Ref text (see above).
- Power-on reset: Vcc through a TC50H001F buffer, 10 ohm and 33 kohm into 1 uF with a diode across it; the tap between the 10 ohm and the 33 kohm is "I/O CPU RESET", shared by the LH5801 RESET and the LH5810 RESET pins.
- PB7: the ON key reaches PB7 through a Schmitt circuit (a TC50H001F buffer with 560 ohm positive feedback, 26 pF, 56 ohm, 0.1 uF and a diode to Vcc), as the service manual describes. The external RESET of the connector drives a 2SC2412 transistor through 5.6 ohm, which pulls the RTC CS low.
- LH5810 PΦ is tied to GND (IMG_4649). SD1 is pulled up to Vcc through 100 ohm, CL1 is looped back to CL0, LC is not connected (IMG_4641). PB2 is CMT IN, PB3 is the Japan/export jumper, PB4 is tied to GND (PockEmul agrees).
- Connector: INT(IRQ) and W1 each have a 100 ohm pull-down; R/W, OD, ME1 and DME0 go out through TC50H001F buffers, DME1 directly, pOS through a buffer and 10 ohm.
- Connector ports of the board models. `PC1500.vhd` has `MOD_AD` (AD0-AD15), `MOD_D` (D0-D7) and `MOD_RW` (R/W, `'1'` = read), as well as `MOD_ME1`, `MOD_DME0`, `MOD_DME1`, `MOD_OD`, `MOD_PU`, `MOD_PV`, `MOD_POS`, `MOD_Y0` and `MOD_Y2`. `MOD_D` is the board data bus itself, so a module drives and reads the same net. The connector INT(IRQ) line is the `MI` port: it is ORed into the CPU MI net. `devices/pc1500/rtl/PC1500.vhd` (and `devices/pc1500/rtl/PC1500_core.vhd`, the same board with no tri-state) has the same ports, but its data bus is split: `MOD_DO` (the bus), `MOD_DI` and `MOD_DIE` (`'1'` = the module drives `MOD_DI` onto the bus; the default is `'0'`). `devices/pc1500/sdl/tb_pc1500_ce158_sdl.vhd` connects the CE-158 RTL to these ports.
- HM6116 address pins are scrambled (A10 = AD0, A0 = AD10, ...), which does not change behaviour, only the stored order.
- TC5514 R/W through two DAN202 diodes (R/W, AD10) and 560 ohm to ground: confirmed.
- Not yet found anywhere on these photographs: the SC882G internal scan and the LF8082GE segment map (the panel is drawn only as pin rows S1 to S40, H0 to H7).
