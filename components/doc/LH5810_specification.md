# 3. LH5810/LH5811 I/O PORT CONTROLLER

## 3-1. Outline

The LH5810/LH5811 is a single chip CMOS static LSI that features the following functions:

1. Two pairs of 8-bit bidirectional ports
2. One 8-bit output port
3. Two interrupt request inputs (one of them port input)
4. One interrupt request output
5. CPU wait control
6. Serial data transfer control

---

## 3-2. Functions

1. Ports PA0–PA7 and PB0–PB7 can be programmed to determine their data-flow direction on a bit-by-bit basis. They can also be accessed as a single memory location by the CPU.

2. Latch clock PΦ can be directly given from the external source through output ports PC0–PC7. It can also be accessed as a single memory location by the CPU.

3. As there are two interrupt request inputs of IRQ and PB7, interrupt request can be issued to the CPU at the rising edge of the input when the corresponding bit of the MSK register is "1". PB7 must be in the input mode before using PB7 for the interrupt input.

4. Since there is the CPU wait control circuit, two memory enable signals can be output to the memory of slow access time. Besides, it has two inputs of wait conditions. Up to 8 varieties of access time can be programmed.

5. It has the following functions to handle serial data transfer.

### A. Serial data transmit

Serial data transfer takes place in a format of a start bit, 8 bits of data, and two stop bits. Transmission clock is selectable by means of internal and external clock select program, as well as the clock rate (1/1, 1/2, 1/128, 1/256, 1/512, 1/1024, 1/2048, and 1/4096 of the basic clock).

### B. Serial data receive

When the start bit is received in an idle state, the serial data following it is received. After receiving the data comprised of 8 bits, it is then stored in the internal register and the interrupt request flag is set active. Receive clock is furnished from the external source which becomes the receiving clock by itself. It must be in synchronization with the serial data input.

### C. Pulse waveform

It is possible to have continuous output of pulse waveform. The frequency can be programmed to one of eight values: 1/1, 1/2, 1/128, 1/256, 1/512, 1/1024, 1/2048, or 1/4096 of the basic clock.

### D. Data transfer to the audio cassette tape

The format of data transferred to the audio cassette tape consists of a start bit, 8 bits of data, and two stop bits, with the modulation signal generated from the SD0 output.

Assume that the normal serial data output is SX0, the modulation clock for data 1 is FX, the modulation clock for data 0 is FY, and the audio cassette tape data output is SD0. Then the following equation applies:

```text
SD0 = SX0 · FX + SX0̅ · FY
```

Here, FX and FY can be set independently to 1/64, 1/128, 1/256, 1/512, or 1/1024 of the basic clock by means of programming.
The serial transmit clock CL0 can be programmed as discussed in item A.

In the PDF (p. 69) the SDO waveform for one frame is shown as: normal serial data SXO = 1 0 0 1 1 0 1 0 0 0 1 1 (start bit, data, stop bits); the cassette output SDO carries the modulation, with a START burst, the DATA section, and a STOP burst; CL0 provides the transmit clock. Data 1 is carried by FX bursts and data 0 by FY bursts.

![Audio cassette data transfer waveform, redrawn from PDF p. 69](./audio_cassette_transfer.png)

*Figure: audio cassette transfer, regenerated from PDF p. 69 (source: `audio_cassette_transfer.drawio`). SXO shows the frame 1 0 0 1 1 0 1 0 0 0 1 1 (idle, start bit, eight data bits, two stop bits). The carrier on SDO is drawn at a single density, as in the PDF. The PDF does not show the FX and FY frequencies, so the figure does not show them.*

---

## 3-3. Internal structure

### 3-3-1. Block diagram

The I/O port controller consists of eleven internal registers, a wait controller, a serial controller, and an interrupt controller. Each internal register can be accessed as one memory location from the CPU.

**I/O port controller system block diagram**
The diagram is in [others/LH5810.drawio](others/LH5810.drawio). Open it with draw.io.


The controller contains the following functional blocks:

- Interrupt controller
- MSK register
- IF register
- G register
- F register
- L register
- U register
- Divider & clock control
- Data bus control
- Serial transmit controller
- Serial receive controller
- Wait controller
- Chip & register select controller
- OPA register
- OPB register
- OPC register
- DDA register
- DDB register
- Output Control (Port A)
- Output Control (Port B)

**External interfaces**

*Inputs*

RESET, IRQ, ΦOS, LC, CL1, SD1, W1, W0, ME1, ME0, R/W, RS0, RS1, RS2, RS3, CS0, CS1, CS2, PΦ

*Outputs*

INT, WAIT, DME0, DME1, PC0–PC7

*Input/Outputs*

CL0, SD0, D0–D7, PA0–PA7, PB0–PB7

*Powers*

VCC, VSS1, VSS2

---

### 3-3-2. Internal registers

#### ① G register (RS3:RS0 = 1001)

The G register controls the serial clock source, clock division ratio and wait-state generation.

**Bit assignments**

| Bit | Function |
|-----|----------|
| G7 | Wait control |
| G6 | Wait control |
| G5 | Wait control |
| G4 | Clock output enable |
| G3 | Clock source selection |
| G2 | Clock divider |
| G1 | Clock divider |
| G0 | Clock divider |

**G3 — Clock source**

| Value | Description |
|-------|-------------|
| 0 | Internal clock (ΦOS) |
| 1 | External clock (CL0) |

Internal clock: Clock derived from ΦOS.
External clock: Clock derived from CL0.
*(Every clock rate is determined by G0–G2)*

**G2:G1:G0 — Clock divider**

| G2 G1 G0 | Clock rate |
|----------|------------|
| 000 | Φ÷1 |
| 001 | Φ÷2 |
| 010 | Φ÷128 |
| 011 | Φ÷256 |
| 100 | Φ÷512 |
| 101 | Φ÷1024 |
| 110 | Φ÷2048 |
| 111 | Φ÷4096 |

**G4 — Clock output**

| Value | Description |
|-------|-------------|
| 0 | Clock output disabled |
| 1 | Clock output enabled |

*(Effective only when G3 selects the internal clock.)*

**Wait-state timing**

| G7 G6 G5 | tP (precharge) | tA (access) |
|-----------|----------------|-------------|
| 000 | 2.5t | 11.5t |
| 001 | 2.5t | 6.5t |
| 010 | 2.5t | 3.5t |
| 011 | 2.5t | 2.5t |
| 100 | 1.5t | 12.5t |
| 101 | 1.5t | 7.5t |
| 110 | 1.5t | 4.5t |
| 111 | 1.5t | 3.5t |

*t = CPU operating clock period.*

The G register is readable and writable when register **1001** is selected.

---

#### ② MSK register (RS3:RS0 = 1010)

**MSK**

| 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|
| × | × | × | × | MSK3 | MSK2 | MSK1 | MSK0 |

- Bit 0 → Interrupt mask bit for IRQ
- Bit 1 → Interrupt mask bit for PB7
- Bit 2 → Interrupt mask bit for receiver flag RD
- Bit 3 → Interrupt mask bit for transmitter flag TD

Interrupt enabled when the bit is "1".

The MSK register can read/write data when register **1010** is selected.

**NOTE:** When the contents of the MSK register are read, the contents of CL1, SD1, PB7, and IRQ are stored in the high order digit positions.

*Contents of MSK read:*

| 7 (CL1) | 6 (SD1) | 5 (PB7) | 4 (IRQ) | 3 (MSK3) | 2 (MSK2) | 1 (MSK1) | 0 (MSK0) |
|---|---|---|---|---|---|---|---|

---

#### ③ IF register (RS3:RS0 = 1011)

**IF**

| 7 | 6 | 5 | 4 | 3 (TD) | 2 (RD) | 1 (IF1) | 0 (IF0) |
|---|---|---|---|---|---|---|---|
| × | × | × | × |  |  |  |  |

- Bit 0 (IF0) → Set at the rising edge of IRQ input.
- Bit 1 (IF1) → Set at the rising edge of PB7 input.
- Bit 2 (RD) → Set upon completion of serial input receive. RD is reset when the CPU-received data is read or the contents of the U register are read.
- Bit 3 (TD) → Set upon completion of serial data transmission. TD is reset when the CPU loads the transferring serial data to the L register.

IF0 and IF1 can read/write data when register **1011** is selected.

RD and TD are dedicated to read only.

**NOTE:** During receive of serial data, RD is reset. The term "serial data receive" means the period during which an 8-bit data is in reception, with the start bit excluded.

---

#### ④ DDA register (RS3:RS0 = 1100)

**DDA**

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|-----|---|---|---|---|---|---|---|---|
|     |   |   |   |   |   |   |   |   |

The register used to determine the direction of the port PA.

**i-th bit of the DDA register**

| Value | Meaning |
|---|---|
| 0 | PAi is in the input mode. |
| 1 | PAi is in the output mode and outputs the contents of OPAi. |

DDA can read/write when the register is selected (**1100**).

---

#### ⑤ DDB register (RS3:RS0 = 1101)

The register used to determine the direction of the port PB.
Selection of the input/output port is the same as in the DDA register.

DDB can read/write data when the register is selected (**1101**).

---

#### ⑥ OPA register (RS3:RS0 = 1110)

The OPA register is the buffer for input and output of data to the port PA.

**OPA bit layout**

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|-----|---|---|---|---|---|---|---|---|
|     |   |   |   |   |   |   |   |   |

The OPA register is the buffer for input and output of data to the port PA.
In the case of output, DDAi must be set to "1" (output mode) and the register must be selected (1110), then the data on the bus line is loaded into OPAi, to be output on PAi.
In the case of input, DDAi must be set to "0" (input mode) which prohibits output from OPAi, then the contents of PAi are loaded into OPAi and the data is sent on the bus
line.

---

#### ⑦ OPB register (RS3:RS0 = 1111)

The OPB register is the buffer for input and output of data to the port PB.
It has the same function as the OPA register.

OPB can read/write data when the register is selected (**1111**).

---

#### ⑧ OPC register (RS3:RS0 = 1000)

The OPC register can read/write data when the register is selected (**1000**).

Also, the contents of the data bus can be latched to the OPC register at the falling edge of the external input clock PΦ.

---

#### ⑨ F register (RS3:RS0 = 0111)

The F register can read/write data when the register is selected (**0111**).

F0–2 determines the clock rate of the modulation clock FX and F3–5 determines the modulation clock FY.

**F register bit layout**

| Bit 7 | Bit 6 (F6) | Bit 5 (F5) | Bit 4 (F4) | Bit 3 (F3) | Bit 2 (F2) | Bit 1 (F1) | Bit 0 (F0) |
|---|---|---|---|---|---|---|---|
| X | | | | | | | |

**F6 — SD0 output mode**

| Value | Description |
|---|---|
| 0 | Normal serial data transfer |
| 1 | Modulated serial data transfer |

- **F0–F2:** Determines the modulation clock rate of FX.
- **F3–F5:** Determines the modulation clock rate of FY.

**Clock rate**

| Code | Clock rate |
|---|---|
| 000 | Φ÷64 |
| 001 | Φ÷128 |
| 010 | Φ÷256 |
| 011 | Φ÷512 |
| 100 | Φ÷1024 |

---

### 3-3-3. Pin description
(*): See Pad layout and structure in 3-5-2.


| No. | Signal name | Function | | No. | Signal name | Function |
|-----|-------------|----------|-|-----|-------------|----------|
1 | PA1 | Port input/output || 31 | RS2 | Register select input
2 | PA2 | Port input/output || 32 | RS3 | Register select input
3 | PA3 | Port input/output || 33 | R/W | Read/write input
4 | PA4 | Port input/output || 34 | ME0 | Memory enable input
5 | PA5 | Port input/output || 35 | ME1 | Memory enable input
6 | PA6 | Port input/output || 36 | W0 | Wait condition input
7 | PA7 | Port input/output || 37 | W1 | Wait condition input
8 | GND | Power source || 38 | GND | Power source
9 | PB0 | Port input/output || 39 | VCC | Power source
10 | PB1 | Port input/output || 40 | DME0 | Memory enable output
11 | PB2 | Port input/output || 41 | DME1 | Memory enable output
12 | PB3 | Port input/output || 42 | WAIT | Wait output
13 | PB4 | Port input/output || 43 | INT | Interrupt output
14 | PB5 | Port input/output || 44 | RESET | Reset input
15 | PB6 | Port input/output || 45 | IRQ | Interrupt input
16 | PB7 | Port input/output, Interrupt input || 46 | ΦOS | Basic clock input
17 | PΦ | Port PC latch clock || 47 | CL1 | Serial receive clock input
18 | PC0 | Port output || 48 | SD1 | Serial receive input
19 | PC1 | Port output || 49 | LC | Not used
20 | PC2 | Port output || 50 | CL0 | Serial rec/trn clock input/output
21 | PC3 | Port output || 51 | SD0 | Serial rec/trn input/output
22 | PC4 | Port output || 52 | D0 | Data bus input/output
23 | PC5 | Port output || 53 | D1 | Data bus input/output
24 | PC6 | Port output || 54 | D2 | Data bus input/output
25 | PC7 | Port output || 55 | D3 | Data bus input/output
26 | CS0 | Chip select input || 56 | D4 | Data bus input/output
27 | CS1 | Chip select input || 57 | D5 | Data bus input/output
28 | CS2 | Chip select input || 58 | D6 | Data bus input/output
29 | RS0 | Register select input || 59 | D7 | Data bus input/output
30 | RS1 | Register select input || 60 | PA0 | Port input/output

---

## 3-4. Functions

### 3-4-1. Operation

## I/O port controller operation

| CS2 | CS1 | CS0 | RS3 | RS2 | RS1 | RS0 | R/W | Operation |
|-----|-----|-----|-----|-----|-----|-----|-----|-----------|
| 0 | 1 | 1 | 0 | 1 | 0 | 0 | 0 | Resets the divider internally contained in the I/O port chip. |
| 0 | 1 | 1 | 0 | 1 | 0 | 1 | 1 | Reads the contents of the U register and sends them on the data bus. At the same time, the receive flag RD is reset. |
| 0 | 1 | 1 | 0 | 1 | 1 | 0 | 0 | The contents of the data bus are converted into a serial data signal of start/data/stop structure. At the same time, the transmit flag TD is reset. |
| 0 | 1 | 1 | 0 | 1 | 1 | 1 | 0 | The contents of the data bus are stored in the F register. |
| 0 | 1 | 1 | 1 | 0 | 0 | 0 | 0 | The contents of the data bus are stored in the OPC register. |
| 0 | 1 | 1 | 1 | 0 | 0 | 0 | 1 | The contents of the OPC register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 0 | 0 | 1 | 0 | The contents of the data bus are stored in the G register. |
| 0 | 1 | 1 | 1 | 0 | 0 | 1 | 1 | The contents of the G register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 0 | 1 | 0 | 0 | The contents of the data bus are stored in the MSK register. |
| 0 | 1 | 1 | 1 | 0 | 1 | 0 | 1 | The contents of the MSK register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 0 | 1 | 1 | 0 | The contents of the data bus are stored in the IF register. |
| 0 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | The contents of the IF register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 1 | 0 | 0 | 0 | The contents of the data bus are stored in the DDA register. |
| 0 | 1 | 1 | 1 | 1 | 0 | 0 | 1 | The contents of the DDA register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 1 | 0 | 1 | 0 | The contents of the data bus are stored in the DDB register. |
| 0 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | The contents of the DDB register are sent on the data bus. |
| 0 | 1 | 1 | 1 | 1 | 1 | 0 | 0 | The contents of the data bus are stored in the OPA register. |
| 0 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | The contents of the PAi are sent on the data bus. |
| 0 | 1 | 1 | 1 | 1 | 1 | 1 | 0 | The contents of the data bus are stored in the OPB register. |
| 0 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | The contents of the PBi are sent on the data bus. |

---

### 3-4-2. Wait control

#### ① Function

Wait is a function applied in accessing a slow-access memory. It makes the CPU operation temporarily halted until a complete access is done to the slow-access memory. When the CPU makes access to the address where slow-access memory is assigned, the condition "1" is entered to the wait condition inputs W0 and W1. W0 is the wait condition input which is applied to place wait to the memory area controlled by ME0, while W1 is the wait condition for the memory area controlled by ME1.

When the wait condition is established, that is, when "W0·ME0 + W1·ME1 = 1" is met, the WAIT signal is issued to the CPU. As the wait control counter is provided internally, it releases WAIT to the CPU when it is counted to the value set by the program, then the CPU proceeds to execute the next machine cycle.

```wavedrom
{
 "signal": [
   {"name": "AD",   "wave": "==.....=." },
   {"name": "ME0",  "wave": "01.....0.", "node": "."},
   {"name": "W0",   "wave": "01.....0." },
   {"name": "WAIT", "wave": "0.1....0." },
   {"name": "DME0", "wave": "0..1...0.", "node": ".A.B...C" },
 ],
 "edge": [
    'A<~>B tP',
    'B<~>C tA'
 ],
 "head": {
   "text": "Wait control"
 },
 "config": {
   "hscale": 1
 }
}
```

Since a slow access memory usually consists of dynamic logic, it needs a precharge time (tP). Thus, the I/O port controller issues the memory enable signals DME0 and DME1 to the dynamic memory, including the precharge time. DME0 is for ME0 and DME1 is for ME1.

When the CPU accesses the I/O port controller, the signal WAIT is issued without the wait condition in W0 and W1.

#### ② Wait time


Wait time can be programmed by means of bit positions of G5, G6 and G7 of the G register. Relation of G5, G6, G7 with tA and tP is given in the "Wait-state timing" table above (section ① G register).

#### ③ Wait time of the I/O port controller itself

When the CPU accesses the I/O port controller, wait of a single CPU machine cycle is automatically applied.

If W0 and W1 are in the wait state when the CPU accessed the I/O port controller, wait ends in one cycle.

*(Timing figure: PDF p. 76, "Wait time of I/O port controller itself"; the wait figure with tP/tA is on p. 75.)*

**NOTE:** When there is no wait condition in W0 and W1, the same waveforms as ME0 and ME1 are sent on DME0 and DME1.

#### Timing derived from the diagrams (pp. 75, 76, 84)

The PDF gives the timing only as waveforms. The RTL and TC-LH5810-700 to 713 use these readings of them:

- **Unit t.** t is one ΦOS period: the diagram on p.76 marks t across one ΦOS cycle (decision D10).
- **WAIT** is active high (pp. 75 and 84). It rises as soon as W0·ME0 + W1·ME1 = 1.
- **Count start.** The count starts at the first ΦOS rising edge after the condition (R1).
- **tP** runs from R1 to a ΦOS falling edge (1.5t or 2.5t later). DME0 or DME1 is held low during tP (precharge) and rises at its end.
- **tA** runs from the end of tP to a ΦOS rising edge, where WAIT is released: at R1 + tP + tA, which is a whole number of t (5t, 6t, 9t or 14t).
- **After the release,** WAIT stays low and DME stays high until ME falls. DME falls with ME.
- **CPU sampling.** The CPU samples WAIT on ΦOS falling edges: p.84 gives the WAIT setup time tWS against the falling edge. A wait of tP + tA therefore holds the CPU for tP + tA cycles.
- **Access to the controller itself** (chip select, which includes ME1; decision D9 changed on 2026-12-13, see PLAN.md) gives a wait of one machine cycle, taken as one t: the CPU sees one WAIT sample. This applies even when W0 or W1 is active, and then W0/W1 have no effect: there is no precharge and DME0/DME1 follow ME0/ME1.
- **Reset.** WAIT, DME0 and DME1 are not affected by RESET (p.77 note).

tP' and tA' for actual ROM are as follows:

```text
tP' = tAP + tP + tD
tA' = tA - tD - tS
tS = 200 ns
```

Since tAP and tD differ depending on the peripheral circuit configuration, they should be computed on the basis of load capacitance.

---

### 3-4-3. Serial data input

SD1 is a serial data transfer input and CL1 is the serial data transfer clock.

The I/O port controller reads the input data at the rising edge of CL1.

Serial data goes into the receiving mode when it changes from an idle state (SD1 = 1) to a low state, and reads data from the next clock.
```wavedrom
{
 "signal": [
   {"name": "CL1",   "wave": "0.1.0.1.0.1.0.1."},
   {"name": "SD1",   "wave": "=..=...=...=...="},
 ],
 "config": {
   "hscale": 1
 }
}
```

When the 8-bit data is received, it sets the receive flag RD active. If the corresponding mask bit is set at this point, an interrupt request is issued to the CPU. RD will be reset upon reading the 8-bit data.

RD will be reset in the course of serial data receiving, which is the period that the 8-bit data is being received, without including the start bit.

The 8-bit received data is stored in register U (REQ-LH5810-0707, TC-LH5810-803). Reading U clears RD (§3-4-1). The number of stop bits on reception is not stated in the PDF; see Open points, item 1.

Notes on the PDF figures:

- The timing chart on PDF p.83 gives the SD1 setup and hold times relative to the **rising** edge of CL1. This agrees with the text above.
- In the diagram below (PDF p.77), RD is drawn as undefined during the start bit and is low from data bit 0. The RTL resets RD on the CL1 rising edge that falls in the start bit, and sets U and RD on the rising edge that samples the eighth data bit (TC-LH5810-804, 807).

```wavedrom
{
 "signal": [
   {"name": "CL1", "wave": "lhlhlhlhlhlhlhlhlhlhlhlhlhlh"},
   {"name": "SD1", "wave": "1.0.2.2.2.2.2.2.2.2.1.......", node: "....A", data: ["0", "1", "2", "3", "4", "5", "6", "7",] },
   {},
   {"name": "RD",  "wave": "x...0...............1....0..", node: "....B....................D"},
   {node: "......................C"},
 ],
 edge: [
   'A~>B Reset as it went into serial data receive.',
   'C~>D Reset as the CPU read the serial data.'
  ],
 "config": {
   "hscale": 1
 }
}
```
---

### 3-4-4. Reset

When the RESET line is kept at "1" for at least three ΦOS clock cycles, it causes an internal reset, by which all internal registers are cleared to "0" and ports PA and PB go into the input mode. The divider, however, will not be reset.

Terminal states after the reset are as shown in the table below.

| Pin name | In/Out | State after reset |
|---|---|---|
| D0–D7 | In/Out | High impedance |
| PA0–PA7 | In/Out | High impedance |
| PB0–PB7 | In/Out | High impedance |
| PC0–PC7 | Out | Low level |
| WAIT | Out | (NOTE) |
| DME0 | Out | (NOTE) |
| DME1 | Out | (NOTE) |
| INT | Out | Low level |
| SD0 | In/Out | High level |
| CL0 | In/Out | Low level |

**NOTE:** WAIT, DME0, and DME1 are outputs dependent on W0, ME0, W1, and ME1, and do not have any connection with reset.

- The clock divider is not reset by RESET. It can be reset only by the divider-reset operation (CS2:CS0=011, RS3:RS0=0100, R/W=0; §3-4-1) (REQ-LH5810-1012, REQ-LH5810-1313; TC-LH5810-1111).
- REQ-LH5810-1001 (internal reset after at least three ΦOS cycles) is obsolete (owner decision, 2026-11-18). The three-cycle minimum is a condition on the RESET input, not a behaviour the controller implements: the RTL resets asynchronously. The reset effects are required by REQ-LH5810-1002 to 1004 and 1012.
- RESET held high for fewer than three ΦOS cycles: behaviour is undefined (REQ-LH5810-1013). The PDF does not state this; the test suite treats it as informational only (TC-LH5810-1112).

### 3-4-5. Interrupt operation

The controller has four interrupt sources. Each has a flag (IF0, IF1, RD, TD) and a mask bit in the MSK register. The sources and mask bits are from PDF §3-2 item 3 and §3-3-2. Items marked "derived" come from the requirements or test suite, not the PDF.

| Source | Flag | Set when | Mask bit | Requirements |
|---|---|---|---|---|
| IRQ input | IF0 | Rising edge of IRQ | MSK0 | REQ-LH5810-0402, 0404 |
| PB7 input | IF1 | Rising edge of PB7, with PB7 in input mode | MSK1 | REQ-LH5810-0403, 0405, 0207 |
| Serial receive | RD | Eighth data bit received | MSK2 | REQ-LH5810-0702, 0406 |
| Serial transmit | TD | Transmission complete (after both stop bits) | MSK3 | REQ-LH5810-0804, 0407 |

Rules:

1. A source requests an interrupt on INT when its flag is 1 and its mask bit is 1 (MSK note: "Interrupt enabled when the bit is 1") (REQ-LH5810-0401, 0404–0407).
2. A source whose mask bit is 0 does not request an interrupt on INT (REQ-LH5810-0408). The PDF implies this but does not state it.
3. PB7 is an interrupt source only when it is in input mode (PDF §3-2 item 3; TC-LH5810-303). *Derived: the test suite requires that an output-mode PB7 generates no PB7 interrupt.*
4. INT is asserted while at least one enabled source is pending (*derived*, TC-LH5810-506).
5. IF0 and IF1 are cleared by a CPU write to the IF register (REQ-LH5810-0409; TC-LH5810-505 writes 0 to the bit). *Derived: the PDF only states that IF0 and IF1 are read/write; it does not define the clear method.*
6. RD and TD are read-only and are not cleared through the IF register. They clear as described in §3-3-2 ③ (REQ-LH5810-0015; TC-LH5810-110).
7. INT is low after reset (§3-4-4).

## Source errata (lh5810.pdf)

The following points in the printed manual are inconsistent. This specification follows the value noted.

- **Register count:** p. 70 says "nine internal registers", but the register list on the same page has eleven (G, MSK, IF, DDA, DDB, OPA, OPB, OPC, F, L, U). This specification uses eleven.
- **RESET pin (pin 44):** p. 73 says "Initialize output". The reset text (p. 77) and circuit ① (p. 78) treat RESET as an input. This specification uses input.
- **Output port:** p. 68 says "one pair of 8-bit output port". Only one 8-bit output port exists (PC0–PC7). This specification uses one port.
- **Supply voltage:** the block diagram (p. 70) gives VCC 4.5–5.0 V; the operating condition (p. 79) gives 4.0–5.0 V. This specification uses 4.0–5.0 V.
- **Wording:** p. 75 says "slow action memory"; the context means "slow access memory".

## 3-5. Specification
### 3-5-1. I/O port controller input/output circuits

Applicable terminals per circuit type (PDF p. 78):

| Circuit | Type | Applicable terminals |
|---|---|---|
| ① | Input | RESET, PΦ, R/W, RS0–RS3, CS0, CS1, CS2̅, ME0, ME1, W0, W1, CL1, SD1, ΦOS, IRQ |
| ② | Input/output (with output high-impedance control) | PA0–PA7, PB0–PB7, D0–D7, SD0, CL0 |
| ③ | Output | WAIT, DME0, DME1 |
| ④ | Output (with pull-up) | INT |

### 3-5-2. Pad layout and structure

The 60-pad layout (PDF p. 79, top view of LH5810 or LH5811) follows the pin numbers in §3-3-3. Going round the die:

- **Left side, top to bottom:** ΦOS (46), CL1 (47), SD1 (48), LC (49), CL0 (50), SD0 (51), D0–D7 (52–59), PA0 (60).
- **Bottom, left to right:** PA1–PA7 (1–7), GND (8), PB0–PB6 (9–15).
- **Right side, bottom to top:** PB7 (16), PΦ (17), PC0–PC7 (18–25), CS0 (26), CS1 (27), CS2 (28), RS0 (29), RS1 (30).
- **Top, right to left:** RS2 (31), RS3 (32), R/W (33), ME0 (34), ME1 (35), W0 (36), W1 (37), GND (38), VCC (39), DME0 (40), DME1 (41), WAIT (42), INT (43), RESET (44), IRQ (45).

### 3-5-3. Electrical characteristics
#### ① Absolute maximum ratings

| Parameter | Symbol | Limits | Unit |
|---|---|---|---|
| Input apply voltage (*1) | VIN1 | −0.3 to 6.5 | V |
| Input apply voltage (*2) | VIN2 | −0.3 to VCC + 0.3 | V |
| Operating temperature | Topr | −5 to +55 | °C |
| Storage temperature | Tstg | −55 to +150 | °C |

*1: applicable to VCC and with respect to GND. *2: applicable to other than VCC, GND, and with respect to GND.

#### ② Operating condition

| Parameter | Symbol | Limits | Unit |
|---|---|---|---|
| Supply voltage | VCC | 4.0 to 5.0 | V |

#### ③ Electrical characteristics
##### ① DC characteristics

Conditions: Ta = −5 to 55 °C, VCC = 4.0 to 5.0 V.

| Parameter | Symbol | Min | Typ | Max | Unit | Test condition | Note |
|---|---|---|---|---|---|---|---|
| Input voltage | VIL | 0 | | 0.8 | V | | 1 |
| Input voltage | VIH | 2.4 | | VCC | V | | 1 |
| Output voltage 1 | VOL1 | | | 0.4 | V | IOL = 1.6 mA | 2 |
| Output voltage 1 | VOH1 | 2.4 | | | V | IOH = 0.4 mA | 2 |
| Output voltage 2 | VOH2 | 1.5 | | | V | IOH = 1.5 mA | 3 |
| Output leakage current | \|ILO\| | | | 1.0 | µA | | 4 |
| Input current | \|ILI\| | | | 1.0 | µA | VIN = 0 V or VCC | 5 |
| Normal power dissipation | ICCA | | 0.4 | 0.9 | mA | ΦOS = 2 MHz | 6 |
| Normal power dissipation | ICCB | | 5 | | µA | ΦOS = 0 V | 7 |

Notes (PDF p. 80):

1. PA0–7, PB0–7, D0–7, R/W, RS0–3, CS0, CS1, CS2̅, ME0, ME1, W0, W1, CL1, SD1, ΦOS, SD0, CL0, IRQ, RESET.
2. PA0–7, PB0–7, PC0–7, D0–7, DME0, DME1, WAIT, CL0, INT.
3. PA0–7, CL0, SD0.
4. All input terminals.
5. All output terminals.
6. "Normal" means the I/O port controller is not selected and the 2 MHz clock is supplied on the ΦOS pin. The following inputs must be connected to 0 V, except CS2̅: PA0–7, PB0–7, D0–7, CS0, CS1, CS2̅ = VCC, R/W, RS0–3, PΦ, ME0, ME1, W0, W1, CL1, SD1, IRQ.
7. Applies when no clock is supplied to the ΦOS terminal in the normal condition.

##### ② AC characteristics

Conditions: Ta = −5 to 55 °C, VCC = 4.0 to 5.0 V. Unless otherwise specified, the criterion is VOH = 2.0 V, VOL = 0.4 V.

| Parameter | Symbol | Min | Typ | Max | Unit | Test condition |
|---|---|---|---|---|---|---|
| CS0, CS1, CS2̅, RS0–3 | tD | | | 230 | ns | |
| CS0, CS1, CS2̅, RS0–3 | tF | 80 | | | ns | |
| ME0, ME1 | tD | | | 240 | ns | |
| ME0, ME1 | tF | 80 | | 175 | ns | |
| ME0, ME1 | tWM | 250 | | | ns | |
| WAIT | tWS | 150 | | | ns | CL = 50 pF |
| WAIT | tWF | 50 | | 200 | ns | CL = 50 pF |
| D0–7 (input mode) | tD | | | 500 | ns | VOH = 0.8 VCC |
| D0–7 (input mode) | tF | 130 | | | ns | VOH = 0.8 VCC |
| D0–7 (input mode) | tZD | 100 | | | ns | VOH = 0.8 VCC |
| D0–7 (input mode) | tZF | | | 300 | ns | VOH = 0.8 VCC |
| D0–7 (output mode) | tS | 200 | | | ns | |
| D0–7 (output mode) | tF | 50 | | | ns | |
| D0–7 (output mode) | tZW | 150 | | | ns | |
| D0–7 (output mode) | tZF | | | 100 | ns | |
| R/W | tD | −30 | | 50 | ns | VOH = 0.8 VCC |
| R/W | tF | | | 150 | ns | VOH = 0.8 VCC |
| ΦOS | tRC | 500 | | | ns | |
| ΦOS | tr | | | 150 | ns | 0.1 → 0.9 VCC |
| ΦOS | tF | | | 40 | ns | 0.9 → 0.1 VCC |
| PA0–7, PB0–7 (output mode) | tDR | | | 1 | µs | CL = 100 pF |
| PC0–7 (register select) | tDR | | | 1 | µs | CL = 100 pF |
| PΦ | tD | | | 350 | ns | VOH = 0.8 VCC |
| PΦ | tF | | | 100 | ns | VOH = 0.8 VCC |
| PC0–7 (PΦ latch) | tDP | | | 1 | µs | CL = 100 pF |
| SD0 (input mode), SD1 | tS | 100 | | | ns | |
| SD0 (input mode), SD1 | tH | 50 | | | ns | |
| SD0 (output mode) | tD | | | 100 | ns | CL = 100 pF |
| DME0, DME1 | tD | | | 120 | ns | CL = 50 pF |
| DME0, DME1 | tF | | | 120 | ns | CL = 50 pF |
| SD0 | tZ | | | 200 | ns | CL = 100 pF |
| CL0 | tr | | | 100 | ns | 0.1 → 0.9 VCC, CL = 50 pF |
| CL0 | tF | | | 100 | ns | 0.9 → 0.1 VCC, CL = 50 pF |

##### ③ Timings

The timing diagrams are on PDF pp. 82–84: the CPU bus cycle (ΦOS, CS/RS, ME0, WAIT, R/W, D0–7, PA/PB/PC output), the port/serial cycle (ΦOS, PΦ, D0–7 input, PC0–7 latch, CL0, SD0, CL1, SD1), and the wait cycle with and without external weight (W0/W1, ME0/ME1, WAIT, DME0/DME1). The diagrams below are approximate sketches of those figures; the figures and the AC table above are authoritative.
```wavedrom
{
signal: [
  { name: "ΦOS",                    wave: "l.h.l.h.l.h.l.h.l.h.l", node: "....a.........g.c" },
  {},
  { name: "CS0,CS1,CS2̄\nRS0~3",     wave: "x....=...........x...", data: ["Addr"], node: ".....b...........d"  },
  { name: "ME0",                    wave: "1.0..1.........0.1...", node: ".....e.........f" },
  { name: "WAIT",                   wave: "0......1.0.............", node: ".............." },
  {},
  { name: "R/W (Write mode)",       wave: "=.1...0........1.....", node: "..............." },
  { name: "D0~7 (Write mode)",      wave: "z..x.=........xxz....", data: ["Data"], node: "..............." },
  {},
  { name: "R/W (Read mode)",        wave: "=.1.................." },
  { name: "D0~7 (Read mode)",       wave: "x...z.....x=..xz.....", data: ["Data"], node: ".........j..." },
  {},
  { name: "PA0~7,PB0~7,PC0~7 (Output mode)", wave: "=......=.............", data: ["Data"], node: "..............k." }
],
edge: [
  "a~>b tD",
  "a~>e tD",
  "c~>d tF",
  "f~>g tWF",
  "g~>f tF",
  "h~>j tZF",
  "h~>k tDR",
  "m~>e tZD"
],
config: { hscale: 1 }
}
```


```wavedrom
{
 "signal": [
   {"name": "ΦOS",   "wave": "0.1...0...1...0...1...0...1...0"},
   {"name": "PΦ",    "wave": "0......1...........0..........."},
   {"name": "D",     "wave": "z...x...=............xz........"},
   {"name": "PC0~7", "wave": "=........=....................."},
   {},
   {},
   {"name": "CL0",   "wave": "0....1..|..0..|..1..|..0......."},
   {"name": "SD0 (input mode)",   "wave": "=...........=.|.....|...x.z...."},
   {"name": "SD0 (output mode)",   "wave": "=...........=.|...=.|...=.|...."},
   {},
   {"name": "CL1",   "wave": "0..........1..|..0..|..1..|...."},
   {"name": "SD1",   "wave": "=...........=.|.....|...=.|...."},
 ],
 "config": {
   "hscale": 1
 }
}
```

```wavedrom
{
 "signal": [
   { "name": "ΦOS",       "wave": "0..1..0..1..0.|1..0.|1..0..1..0..", "node": "...A........B"},
   { "name": "W0/W1",     "wave": "0.......1.....|.....|..........0.", "node": "........C"},
   { "name": "ME0/ME1",   "wave": "0.......1.....|.....|.......0....", "node": "........D...................E"},
   { "name": "WAIT",      "wave": "0..........1..|.....|.0..........", "node": "...........F"},
   { "name": "DME0/DME1", "wave": "0.............|.1...|.........0..", "node": "..............................G"},
 ],
 edge: [
   'A~>D tD',
   'A~>C tD',
   'F~>B tWS',
   'E~>G tF',
  ],
 "head": {
   "text": "With external weight"
 },
 "config": {
   "hscale": 1
 }
}
```


```wavedrom
{
 "signal": [
   { "name": "W0/W1",     "wave": "0................................"},
   { "name": "ME0/ME1",   "wave": "0...1......0.....................", "node": "....A......B"},
   { "name": "WAIT",      "wave": "0................................"},
   { "name": "DME0/DME1", "wave": "0....1......0....................", "node": ".....C......D"},
 ],
 edge: [
   'A~>C tD',
   'B~>D tF',
  ],
 "head": {
   "text": "Without external weight"
 },
 "config": {
   "hscale": 1
 }
}
```

## Open points

**Source of trust:** where this specification, the requirements, the verification plan, the test suite or the audit workbook conflict with `lh5810.pdf`, the PDF is authoritative.

These are points the PDF does not settle, or where the other documents disagree with the PDF or with each other. Each needs a decision before RTL sign-off.

1. **Receive stop bits.** PDF §3-2 item A gives two stop bits for transmission. REQ-LH5810-0709 and TC-LH5810-805 require one stop bit (logic 1) after the eighth data bit on reception. The PDF gives no receive stop-bit count. Decide whether reception expects one or two stop bits, and align REQ-0709 and TC-805 with the decision. Status (2026-11-15): still open. The RTL does not check the stop bit. TC-LH5810-805 shows that one stop bit is enough and that a longer idle time is accepted; no test covers a missing stop bit, because no behaviour is defined for it.
2. **Transmit ratios Φ/1 and Φ/2.** PDF §3-2 item A lists 1/1 and 1/2 among the transmit clock rates, but REQ-LH5810-0806–0811 and TC-LH5810-905–910 cover only Φ/128 to Φ/4096. Add requirements and tests for Φ/1 and Φ/2, or record why they are excluded.
3. **Clock output pin.** PDF G4 enables "clock output" when G3 selects the internal clock. The PDF does not say which pin carries it. CL0 is the only clock pin that is an output, so it is the likely candidate. Confirm.
4. **IF0/IF1 clear method.** The requirements and TC-LH5810-505 define clearing by writing 0. The PDF defines only read/write access.
5. **INT latency.** Neither the PDF nor the requirements give an interrupt latency. TC-LH5810-500 asks for a "latency assertion" without a value.
6. **RESET shorter than three ΦOS cycles.** Behaviour is undefined (REQ-LH5810-1013). TC-LH5810-1112 is informational only.
7. **Requirement numbering.** REQ-LH5810-1207 and REQ-LH5810-1209 do not exist in the requirements file.
8. **Audit coverage.** The audit workbook analyses 142 requirements. The requirements file has 147. The workbook omits REQ-LH5810-1313 and REQ-LH5810-1318 to 1321.
9. **Verification plan counts.** The per-block counts in Appendix A of the verification plan do not match the requirements file. Port A/B/C is listed as 29 but has 21 IDs; Serial RX is listed as 20 but has 10; Serial TX is listed as 20 but has 11; Register Map/Decode is listed as 20 but has 32. The total is given as "~142" but the file has 147. **Resolved (2026-11-18):** the verification plan version 2.0 gives the counts from the requirements file.
10. **Undefined F codes.** lh5810.pdf p.72 defines FX and FY codes 000 to 100 only. The RTL gives a steady 0 for codes 101 to 111. No test uses them. **Decided (owner, 2026-11-18): keep this behaviour.**
11. **FX and FY waveform.** The PDF gives the rates of FX and FY, not their duty cycle or their phase relative to CL0. The RTL uses 50 % square waves from the internal divider. The tests check only the rising-edge to rising-edge period, and that SD0 is one unbroken carrier when FX = FY. **Decided (owner, 2026-11-18): keep this behaviour.**
12. **Shared divider.** FX, FY and the transmit clock come from one divider in the RTL, so the RS=0100 operation ("resets the divider") also restarts FX and FY. The PDF does not say whether the modulation clocks use the same divider. **Decided (owner, 2026-11-18): keep this behaviour.**
13. **Modulated idle line.** With F6 = 1 and no transmission, SX0 = 1, so the equation gives SD0 = FX. The RTL follows the equation. The PDF waveform on p.69 does not show the idle line clearly, and no test checks it. **Decided (owner, 2026-11-18): keep this behaviour.**
14. **Machine cycle of the controller's own wait.** p.76 says one CPU machine cycle; the RTL uses one t (one ΦOS period, one WAIT sample at a falling edge). The PDF does not define a machine cycle in units of t. **Decided (owner, 2026-11-18): one t.** Revisit only if an original Sharp LH5801 or PC-1500 timing diagram of an LH5810 access shows otherwise. (`Chapter_2_LH5801_Complete.md` describes a machine cycle of two 768 ns phases, which would give 2t, but that summary is not confirmed against the Sharp PDF.)
15. **DME0 during an access to the controller with W0 active.** The PDF does not say how DME0 behaves when the controller's own wait overrides a W0 wait. **Decided (owner, 2026-11-18): the controller's own wait replaces the W0/W1 wait completely, so there is no precharge hold and DME0/DME1 follow ME0/ME1, exactly as with W0 = W1 = 0.** This matches the p.75 note (no wait condition: DME has the same waveform as ME) and p.76 (the wait is issued without the W0/W1 condition). TC-LH5810-713 checks that DME0 has the same waveform as in TC-LH5810-712.
16. **WAIT polarity.** The earlier RTL drove WAIT active low. The diagrams on pp. 75 and 84 show WAIT going high for a wait, so the RTL now drives it active high. The PC-1500 top level (`devices/pc1500/sim/PC1500.vhd`) connects it to the LH5801 stub, which does not use it yet.
17. **External transmit clock (G3 = 1).** lh5810.pdf p.70 says the clock is derived from CL0 with the rate set by G2:G0, but gives no limit on the CL0 frequency. The RTL samples CL0 on ΦOS and counts its rising edges, so CL0 must be slower than ΦOS / 2. TC-LH5810-1505 uses a CL0 period of 4 ΦOS cycles.

## Requirement traceability

Requirement and test-case IDs are from `LH5810_requirements.md` and `LH5810_Test_Specification_Suite.md`.

| Specification section | Requirements | Test cases |
|---|---|---|
| §3-3-2 ① G register; §3-4-2 wait | REQ-LH5810-0010–0011, 0501–0514, 0601–0614, 1204–1205, 1306–1307 | TC-LH5810-108, 600–610, 700–713, 1302, 1505–1506 |
| §3-3-2 ② MSK; §3-4-5 interrupts | REQ-LH5810-0012–0013, 0401–0408, 1206, 1308–1309 | TC-LH5810-109, 500–506, 1303, 1502 |
| §3-3-2 ③ IF | REQ-LH5810-0014–0015, 0409, 1208, 1310–1311 | TC-LH5810-110, 505, 1304 |
| §3-3-2 ④–⑦ DDA, DDB, OPA, OPB; ports PA and PB | REQ-LH5810-0101–0108, 0201–0209, 1210–1212, 1314–1321 | TC-LH5810-111–116, 200–205, 300–304, 1305–1307, 1402 |
| §3-3-2 ⑧ OPC; port PC and PΦ | REQ-LH5810-0008–0009, 0301–0304, 1202–1203, 1213, 1304–1305, 1312 | TC-LH5810-107, 400–402, 1301, 1404 |
| §3-3-2 ⑨ F; §3-2 item 5D cassette | REQ-LH5810-0007, 0901–0906, 1201, 1303 | TC-LH5810-106, 1000–1005, 1300 |
| L and U registers; §3-4-3 serial receive | REQ-LH5810-0003–0006, 0701–0710, 1302 | TC-LH5810-102–104, 800–807, 1401 |
| §3-4-1 transmit; TD | REQ-LH5810-0801–0811 | TC-LH5810-105, 900–911, 904 |
| §3-4-4 reset | REQ-LH5810-0107–0108, 0208–0209, 0304, 1002–1013 (1001 obsolete) | TC-LH5810-204, 304, 402, 1100–1112, 1508 |
| §3-3-3 pins and §3-4-1 CPU bus | REQ-LH5810-0001–0002, 1101–1102, 1301 | TC-LH5810-100–101, 1200–1203, 1400 |
| §3-4-1 operation decode | REQ-LH5810-1301–1321 | TC-LH5810-1400–1405 |
