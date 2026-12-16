# Sharp PC-1500 Service Manual

*Model PC-1500 & Option — Sharp Corporation, Industrial Instruments Group, Reliability & Quality Control Department, Yamatokoriyama, Nara 639-11, Japan. February 1982.*

Transcribed from `Sharp_PC-1500_Service_Manual.pdf` (36 scanned pages). Section numbers and titles follow the manual. Diagrams are redrawn as text; where the scan could not be read with certainty, the text says so. Discrepancies between this manual and other documents in this folder are collected in [Transcription notes](#transcription-notes) at the end.

---

## Table of Contents

| No. | Section | Manual page |
|-----|---------|-------------|
| 1 | General Description | 1 |
| 2 | Block Diagram | 3 |
| 3 | LH5811 I/O Port | 9 |
| 4 | Circuit Description | 14 |
| 5 | Servicing | 19 |
| 6 | PC-1500 Key & Power Supply Circuit | 21 |
| 7 | PC-1500 Key P.W.B. | 22 |
| 8 | PC-1500 Main P.W.B. | 23 |
| 9 | PC-1500 Main Circuit Diagram | 24 |
| 10 | LCD Segment & Back-Plate Signal | 25 |
| 11 | Parts List & Guide | — |

---

## 1. General Description

### (1) Key layout

```
   SOFT KEY              DISPLAY                                     SHIFT KEY
      │                     │                                           │
 ┌────┴─────────────────────┴───────────────────────────────────────────┴──────┐
 │ ┌───────────────────────────────────────────────┐                  SHARP   │
 │ │ DEG        PRO              I                 │                          │
 │ │ 150:C=√(A*A+B*B-2*A*B*COS                     │      [ ][ ]  [OFF][ON]   │
 │ └───────────────────────────────────────────────┘                          │
 │   [ ][ ][ ][ ][ ][ ]   ← soft (reserve) keys            [7][8][9][/][CL]   │
 │  [Q][W][E][R][T][Y][U][I][O][P]                         [4][5][6][*][MODE] │
 │   [A][S][D][F][G][H][J][K][L]                           [1][2][3][-][◄]    │
 │    [Z][X][C][V][B][N][M][(][)]                          [0][.][=][+][►]    │
 │ [SML][↑][RCL][  SPACE  ][↓][↑][ ENTER ]                                    │
 └────────────────────────────────────────────────────────────────────────────┘
      │                    │                      MODE KEY ───┘
   KEYBOARD          ENTER KEY                    CLEAR/CLEAR ALL KEY (CL)
                     (key to start program        POWER ON/BREAK KEY (ON)
                      execution or entry)         POWER OFF KEY (OFF)
```

- **Adaptor jack:** used to supply power from the AC line via the EA-150 AC adaptor that comes with the option unit, CE-150.
- **Kinds of keys:** there are 65 keys in all. Their functions differ depending on whether a key is operated independently or together with the **SHIFT** key.

The exact key positions are given by the key matrix in section 6 and the key-top guide in section 11.

### (2) Power on/off

Pressing the **ON** key at the upper right of the keyboard turns the power on, and one of the following prompts appears:

```
 ①  ┌──────────────────────────────────────────────┐
    │ DEG        PRO                I              │  ← battery indicator
    │ NEW0? :CHECK                                 │
    └──────────────────────────────────────────────┘
      If an option is connected, a number or letter representing
      the option may be indicated on the display.

 ②  ┌──────────────────────────────────────────────┐
    │ DEG        RUN                I              │
    │ >                                            │
    └──────────────────────────────────────────────┘
      │           │                  └─ RESERVE NO. (I, II, III)
      │           └─ MODE SYMBOL (RUN, PRO, RESERVE)
      └─ ANGLE MODE SYMBOL (DEG, RAD, GRAD)
      PROMPT SIGN ">"
```

- Prompt ① appears after an operation such as battery replacement. The computer must then be reset with **CL** `NEW 0` **ENTER**. `NEW 0` resets all conditions of the computer to their initial states. When this is done, prompt ② appears.
- Pressing **ON** after the power was turned off with **OFF** also gives prompt ②.
- If a peripheral is connected and has a failure, a check message such as `CHECK 6` appears instead.

**Auto power off.** The power is shut off automatically if no key is pressed for seven minutes after the last key entry. Pressing **ON** after an automatic power-off restores the machine and the display to their state immediately before the power was shut off.

### (3) Specifications

| Item | Specification |
|------|---------------|
| Capacity | 10 digits (mantissa) + 2 digits (exponent) |
| Operating sequence | Direct formula entry (with priority determining function) |
| Programming language | BASIC |
| Central processing unit | CMOS 8-bit microprocessor |
| Memory configuration | ROM: 16 KB; RAM: 3.5 KB |
| — System area | 0.9 KB |
| — Input buffer area | 80 bytes |
| — Stack area | 196 bytes |
| Power consumption | 0.13 W |
| Physical dimensions | 195 (W) × 86 (D) × 25.5 (H) mm |
| Weight | 375 g, including batteries |
| Accessories | Soft case, two templates, four batteries (type AA), instruction manual, applications manual and name label |

### (4) Options

**CE-150 color graphic printer (built-in cassette interface).** A 4-color graphic printer that incorporates the cassette interface unit. It uses ball-point-pen styluses in four colors (black, blue, green, red), selected by the program, to draw solid or broken lines from any position. It also prints program lists and data. Two tape recorders can be connected at the same time, one for recording and one for data transfer — for example, recording today's summary on one recorder while reading yesterday's data file from the other.

**CE-151 memory module.** A 4 KB RAM module that expands program and data storage. With the CE-151 mounted, the storage for programs and data is 5946 bytes.

**CE-152 cassette tape recorder.** A cassette recorder designed for the pocket computer, used as external memory for programs and data. It requires the CE-150 printer.

---

## 2. Block Diagram

```
                                   ┌──────────────────────────────────────────────┐
                                   │                LCD (LF8082GE)                │
                                   └───▲──────────▲──────────▲──────────▲─────────┘
                                   ┌───┴────┐ ┌───┴────┐ ┌───┴────┐ ┌───┴────┐
                                   │SC-882G │ │SC-882G │ │SC-882G │ │SC-882G │
                                   │Display │ │Display │ │Display │ │Display │
                                   │ Chip 1 │ │ Chip 2 │ │ Chip 3 │ │ Chip 4 │
                                   └───┬────┘ └───┬────┘ └───┬────┘ └───┬────┘
 Chip select decoder                   └──────────┴────┬─────┴──────────┘
 ┌────────────────────┐   ┌──────────────┐             │ (address/data bus, V2, V3)
 │ TC40H139P          │   │ TC40H138P    │             │
 │ AD15,AD14 → 1B,1A  │   │ Y0…Y7 → S0…S7│ ┌──────────────┐ ┌──────────────┐ ┌──────────────┐
 │ 1Y0…1Y3 → Y0…Y3    │   │              │ │ System ROM   │ │ System RAM   │ │ User RAM     │
 │ AD8, DME0 → 2A, 2B │   │              │ │ SC613128F    │ │ TC5514 ×2    │ │ HM6116       │
 │ 2Y2, 2Y3 → V2, V3  │   │              │ │ A0~13 D0~7   │ │ 0.5KB each   │ │ A0~10 D0~7   │
 └─────────┬──────────┘   └──────┬───────┘ └──────┬───────┘ │ A0~9 D0~3 /  │ └──────┬───────┘
           │                     │                │         │      D4~7 CE │        │ CS = S0
           │                     │                │         └──────┬───────┘        │
 ══════════╪═════ ADDRESS BUS (AD0~15) ═══════════╪════════════════╪════════════════╪════════════
 ══════════╪═════ DATA BUS (D0~7) ════════════════╪════════════════╪════════════════╪════════════
           │                                                                          │
 ┌─────────┴────────┐   ┌──────────────────┐   ┌────────────┐   ┌──────────────────────────────┐
 │ CPU LH5801       │   │ I/O PORT LH5810  │   │ Buzzer     │   │ Module connector 40 pin      │
 │ AD0~15 D0~7      │   │ CS0~1 RS0~3      │   │ circuit    │   │ S1~S3 AD0~15 D0~7            │
 │ IN0~IN7  BFI     │   │ A12,13 A0~3 D0~7 │   └────────────┘   └──────────────────────────────┘
 │ 2.6 MHz crystal  │   │ DME1             │   ┌────────────┐   ┌──────────────────────────────┐
 └────┬────────┬────┘   └──────────────────┘   │ Counter    │   │ Connector 60 pin (CE-150)    │
      │        │                               │ Timer      │   │ AD0~15, D0~7, R/W, OD, ME1,  │
  IN0~7│     BFI│── ON/BREAK key ── VGG         │ µPD1990AC  │   │ DME0,1, PU0,1, ΦOS, WEX, W1, │
      │                                        │ 32.768 kHz │   │ INT, INHIBIT, BFO,           │
  Key matrix (PA0~7 strobes, IN0~7 returns)    └────────────┘   │ CMT IN, CMT OUT, PB0, PB1,   │
                                                                │ PC7                          │
                                                                └──────────────────────────────┘
```

### 2-1. RAM Map

| Address | Contents | 138 output | 139 output |
|---------|----------|------------|------------|
| 0000 – 3FFF | User memory (module unit) | — | Y0 |
| 4000 – 47FF | 2 KB user memory, standard | S0 | Y1 |
| 4800 – 4FFF | User memory option (10 KB in total, S1–S5) | S1 | Y1 |
| 5000 – 57FF | User memory option | S2 | Y1 |
| 5800 – 5FFF | User memory option | S3 | Y1 |
| 6000 – 67FF | User memory option | S4 | Y1 |
| 6800 – 6FFF | User memory option | S5 | Y1 |
| 7000 – 75FF | \* Inhibited (redundant decode) | S6 | Y1 |
| 7600 – 76FF | Display chip 1, 3 | S6 | Y1 |
| 7700 – 77FF | Display chip 2, 4 | S6 | Y1 |
| 7800 – 7BFF | System memory | S7 | Y1 |
| 7C00 – 7FFF | \* Inhibited (redundant decode) | S7 | Y1 |
| 8000 – BFFF | Expand ROM: ROM I (PV = 0) / ROM II (PV = 1), 16 KB each | — | Y2 |
| C000 – FFFF | System program, 16 KB | — | Y3 |

\* "Inhibit to use by redundancy": these ranges decode to the same devices as the neighbouring entries and must not be used.

### 2-2. LSI signal description

#### 1. LH5801 (8-bit CMOS MPU)

**1) Outline.** The LH5801 is an 8-bit CMOS static microprocessor with very low power dissipation and large data processing capability. It incorporates an LCD back-plate signal generator, an input port, an external latch clock and a timer, so that a variety of systems can be built with few chips.

**2) Features of the MPU**

- 8-bit parallel operations
- 128 KB direct addressing
- A 6-byte general purpose register in addition to the accumulator, usable as three data pointers
- 9-bit timer function
- Three kinds of interrupts: non-maskable, maskable, timer
- Instruction set of 80 kinds
- DMA and multiprocessor capabilities
- MPU wait function (memory access control)
- 8-bit input port and clock PΦ for an external latch
- Memory backup function
- LCD back-plate control
- Clock 2.6 MHz (crystal controlled); internal machine cycle 1.3 MHz; minimum instruction execution time 1.3 µs

### 2-3. MPU block diagram

```
                              Address (16 bit)
                                    ▲
                           ┌────────┴────────┐
                           │ Address control │
                           └────────▲────────┘                    ┌───────┐
                           ┌────────┴────────┐                    │ Input │◄── Input port
          ┌─────────────┐  │ Internal register│                   │ port  │    (8 bit)
          │ Instruction │  └────────▲────────┘                    └───┬───┘
 Control ◄┤ decode      │           │                                 │
 signal   │ MPU control │◄═══════ Internal bus ═══════════════════════╪═══►┌─────────┐
          └─────────────┘           │                                 │    │ Bus     │◄═► Data bus
                           ┌────────┴────────┐                        └───►│ control │    (8 bit)
                           │      A L U      │                             └─────────┘
                           └─────────────────┘

          ┌──────────────┐
 Back  ◄──┤ Back plate   │
 plate    │ driver       │                         Φ    VCC   GND
 (8 bit)  └─▲──▲──▲──▲───┘
            VA VB VM VDIS
```

The MPU has 14 internal 8-bit register storages:

| High | Low | Register | Group |
|------|-----|----------|-------|
| PH | PL | Program counter | Exclusive |
| SH | SL | Stack pointer | Exclusive |
| WH | WL | W register | Exclusive |
| A | E | A register, E register | General purpose |
| UH | UL | U register | General purpose |
| YH | YL | Y register | General purpose |
| XH | XL | X register | General purpose |

- **Exclusive registers:** program counter (PH, PL), stack pointer (SH, SL) and W register (WH, WL), 16 bits each.
- **General purpose registers:** eight 8-bit registers. U (UH, UL), X (XH, XL) and Y (YH, YL) can be used in pairs as 16-bit registers.

### 2-4. Pin description

**(1) XL0, XL1** — Crystal oscillator connection (XL0: in, XL1: out).

**(2) AD0 – AD15** — 16-bit address bus (AD0 least significant, AD15 most significant). High impedance while BRQ is granted.

**(3) D0 – D7** — Bidirectional data bus for reading and writing external memory (D0 least significant, D7 most significant).

**(4) ME0, ME1** — Memory enable signals for direct access to external memory, up to 128 KB (64 KB × 2).

**(5) R/W** — Read when R/W = 1, write when R/W = 0.

```
          :          :          :
 ΦOS   ───┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌─
          └──┘  └──┘  └──┘  └──┘  └──┘
 ADI   ───X═════════════X═════════════X──
 ME0   ──┐╱‾‾‾‾‾‾‾‾‾‾‾‾╲╱‾‾‾‾‾‾‾‾‾‾‾‾╲───
 ME1     (asserted for the cycle)
 DI    ─────<    IN    >─<   OUT    >────
          : Data read  : Data write :
          :   cycle    :   cycle    :
```

**(6) RESET** — A high level returns the MPU to its initial state.

**(7) BRQ** — Bus request. When high, the MPU responds with BAK high after completing the current instruction.

**(8) BAK** — Bus acknowledge. High in response to BRQ; the address bus, data bus, R/W, ME0 and ME1 are then in high impedance.

**(9) OPF** — Operation code fetch. Output only while the MPU fetches an instruction code; not output when address data, immediate data, or the second byte of a two-step instruction is fetched.

```
 ΦOS        ─┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌─
             └──┘  └──┘  └──┘  └──┘  └──┘
 AD0~AD15   ──────X═════════════════X─────
 ME0        ──────────────┌─────────┐─────
 OPF        ────────┌─────┐───────────────
                    : Last : Operation   :
                    : cycle: fetch cycle :
```

**(10) IN0 – IN7** — Input port. The MPU reads IN0–IN7 into the accumulator as 8-bit data.

**(11) PU, PV, DIS** — On-chip flip-flops with outputs on LSI pins.
- PU: set with the SPU instruction, reset with RPU.
- PV: set with SPV, reset with RPV.
- DIS: set with SDP, reset with RDP.

**(12) PΦ** — Strobe output during execution of the ATP instruction, normally used to latch the A register contents externally.

**(13) ΦOS** — Clock in phase with the internal basic clock; the basic clock of the whole system. 1.3 MHz when a 2.6 MHz crystal is connected between XL0 and XL1.

**(14) WAIT** — Input that tells the MPU that the addressed memory or I/O device is not ready. The MPU waits while this signal is on.

**(15) H0 – H7** — LCD back-plate signals.

**(16) VA, VB, VM, VDIS** — LCD drive sources.

**(17) HIN** — LCD back-plate counter input that generates H0–H7. Normally connected to HA.

**(18) HA** — MPU divider output.

**(19) BFO, BFI** — Output (BFO) and input (BFI) of the internal BF flip-flop. Reset by an MPU instruction and set by the BFI input. Normally used for the memory backup system.

**(20) NMI** — Non-maskable interrupt. A high NMI requests an interrupt to which the MPU responds unconditionally: the contents of FFFC are loaded into the high byte of the program counter and the contents of FFFD into the low byte, and the interrupt routine starts.

**(21) MI** — Maskable interrupt. A high MI requests an interrupt when interrupt enable is set. The contents of FFF8 are loaded into the high byte of the program counter and FFF9 into the low byte.

**(22) OD** — Output disable. When OD is active the data bus is in output mode. *(Wording as in the manual.)*

#### LH5801 pin assignment (76-pin flat package, top view)

```
                     A A A A A A A   A G A A A A A A A A
                     D D D D D D D   D N D D D D D D D D
                     1 1 1 1 1 1 9   8 D 7 6 5 4 3 2 1 0
                     5 4 3 2 1 0
              ┌──57 56 55 54 53 52 51 50 49 48 47 46 45 44 43 42 41 40 39──┐
        R/W 58│                                                              │38 D7
         PΦ 59│                                                              │37 D6
         PV 60│                                                              │36 D5
         PU 61│                                                              │35 D4
        ΦOS 62│                                                              │34 D3
        XL0 63│                                                              │33 D2
        XL1 64│                                                              │32 D1
       WAIT 65│                                                              │31 D0
        IN7 66│                         LH5801                               │30 ME1
        IN6 67│                                                              │29 ME0
        IN5 68│                                                              │28 OD
        IN4 69│                                                              │27 H0
        IN3 70│                                                              │26 H1
        IN2 71│                                                              │25 H2
        IN1 72│                                                              │24 H3
        IN0 73│                                                              │23 H4
            74│                                                              │22 H5
            75│                                                              │21 H6
            76│ ○                                                            │20 H7
              └──1  2  3  4  5  6  7  8  9  10 11 12 13 14 15 16 17 18 19──┘
                 R     B  B  V  B  O  B  V     V  V  V  V  N  M  H  H  D
                 E     R  F  G  B  P  A  C     M  D  A  B  M  I  I  A  I
                 S     Q  I  G  F  F  K  C        I        I     N     S
                 E                 O                 S                 (HIN active low)
                 T
```

| Pin | Name | Pin | Name | Pin | Name | Pin | Name |
|-----|------|-----|------|-----|------|-----|------|
| 1 | RESET | 20 | H7 | 39 | AD0 | 58 | R/W |
| 2 | NC | 21 | H6 | 40 | AD1 | 59 | PΦ |
| 3 | BRQ | 22 | H5 | 41 | AD2 | 60 | PV |
| 4 | BFI | 23 | H4 | 42 | AD3 | 61 | PU |
| 5 | VGG | 24 | H3 | 43 | AD4 | 62 | ΦOS |
| 6 | BFO | 25 | H2 | 44 | AD5 | 63 | XL0 |
| 7 | OPF (active low) | 26 | H1 | 45 | AD6 | 64 | XL1 |
| 8 | BAK | 27 | H0 | 46 | AD7 | 65 | WAIT |
| 9 | VCC | 28 | OD | 47 | GND | 66 | IN7 |
| 10 | VGG | 29 | ME0 | 48 | AD8 | 67 | IN6 |
| 11 | VM | 30 | ME1 | 49 | VGG | 68 | IN5 |
| 12 | VDIS | 31 | D0 | 50 | AD9 | 69 | IN4 |
| 13 | VA | 32 | D1 | 51 | AD10 | 70 | IN3 |
| 14 | VB | 33 | D2 | 52 | AD11 | 71 | IN2 |
| 15 | NMI | 34 | D3 | 53 | AD12 | 72 | IN1 |
| 16 | MI | 35 | D4 | 54 | AD13 | 73 | IN0 |
| 17 | HIN (active low) | 36 | D5 | 55 | AD14 | 74 | NC |
| 18 | HA | 37 | D6 | 56 | AD15 | 75 | NC |
| 19 | DIS | 38 | D7 | 57 | NC | 76 | NC |

Pins 2, 10, 49 and 57 are unlabelled in the pin drawing on manual page 8; the main circuit diagram (section 9) shows them as NC, VGG, VGG and NC. OPF and HIN are drawn with an overbar in the circuit diagram.

---

## 3. LH5811 I/O Port

### (1) Outline

The LH5811 I/O port is a single-chip CMOS static LSI that can be connected to a general purpose 8-bit CPU. Its functions:

1. Two 8-bit bidirectional ports
2. One 8-bit output port
3. Two interrupt request inputs, one of them a port input
4. One interrupt request output
5. CPU wait control
6. Serial control

### (2) Functions

1. **Ports PA0–PA7 and PB0–PB7** can be programmed for I/O direction bit by bit. The CPU accesses each port as one memory location.
2. **PC0–PC7** is an output port, accessed as one memory location. The latch clock PΦ of the PC port can also be supplied directly from an external source.
3. **Interrupts.** The LH5811 has two interrupt request inputs, IRQ and PB7. A rising edge on an input requests an interrupt from the CPU when the corresponding bit of the internal mask register is "1". PB7 is the eighth bit of port B and must be in input mode when used as the interrupt input.
4. **CPU wait control.** The LH5811 has a wait control circuit with two memory enable outputs for memories with slower access times, and two wait condition inputs. Six different access times can be chosen by programming. *(The LH5810 data sheet gives eight combinations of tP and tA.)*
5. **Serial control:**
   - **A. Serial data transmission** — format: start bit, 8 data bits, 2 stop bits. The transmission clock is programmable: internal or external, at 1/1, 1/2, 1/128, 1/256, 1/512, 1/1024, 1/2048 or 1/4096 of the basic clock.
   - **B. Serial data reception** — when a start bit is received in the idle state, 8 data bits are received and stored in the internal register, and the interrupt request flag is set. The reception clock comes from an external source and must be synchronised with the serial data input.
   - **C. LCD driver control** — an LCD driver is connected by three lines (transmission clock, serial data, synchronising signal) for chip select, addressing and data read/write. The clock rate is programmed as for serial transmission (the transmission clock to the LCD driver is 1 MHz).
   - **D. Pulse waveform** — a continuous pulse waveform can be output at eight programmable frequencies: 1/1, 1/2, 1/128, 1/256, 1/512, 1/1024, (1/2048) and 1/4096 of the basic clock. *(The manual lists seven values; 1/2048 is missing from the list.)*
   - **E. Transmission to an audio cassette recorder** — the modulated signal is output on SD0 in the format start bit, 8 data bits, 2 stop bits. The modulation clocks FX and FY can each be set to 1/64, 1/128, 1/256, 1/512 or 1/1024 of the basic clock.

### I/O port controller system block diagram

```
          W1  W0  DME0        ME0  R/W  RS0 RS1 RS2 RS3 CS0 CS1 CS2
           │   │   ▲           │    │    │   │   │   │   │   │   │
  ┌────────▼───▼───┴───────────▼────▼────▼───▼───▼───▼───▼───▼───▼────────────┐
  │  ┌──────────────┐                  ┌──────────────────────┐               │
 ◄┤  │    WAIT      │ DME1             │ Chip register select │               │
  │  │   control    ├──────►           │      control         │               │
 ◄┤  └──────────────┘ WAIT             └──────────────────────┘               │
  │                                                                ┌─────────┐│
 ─┤SD1 ┌───────────────┐   ┌──────┐                                │DATA BUS ├┼◄═► D0~7
 ─┤CL1 │Serial receiver├══►│  U   │                                │ control ││
  │    │   control     │   └──────┘   ═══ internal bus ═══         └─────────┘│
  │    ├───────────────┤   ┌──────┐                                ┌─────────┐│
  │    │Serial transm. │◄══│  L   │                                │   OPC   ├┼──► PC0~7
  │    │   control     │   └──────┘                                │register ├┼◄── PΦ
  │    └───────────────┘                                           └─────────┘│
 ◄┤SD0 ┌───────────────┐   ┌──────┐                    ┌─────────┐ ┌─────────┐│
  │    │  DATA BUS     │   │  F   │                    │   DDB   │ │   OPB   ││
 ─┤LC  │  control      │   │ reg. │                    │register │ │register ││
  │    └───────────────┘   └──────┘                    └─────────┘ │ OUTPUT  ├┼◄─► PB0~7
 ◄┤CL0 ┌───────────────┐   ┌──────┐                                │ control ││
  │    │Divider & clock│   │  G   │                                └─────────┘│
 ─┤ΦOS │   control     │   │ reg. │                    ┌─────────┐ ┌─────────┐│
  │    └───────────────┘   └──────┘     PB7 ──────────►│   DDA   │ │   OPA   ││
 ─┤IRQ ┌───────────────┐   ┌──────┐                    │register │ │register ││
  │    │  Interrupt    │◄──│IF reg│◄── PB7             └─────────┘ │ OUTPUT  ├┼◄─► PA0~7
 ◄┤INT │   control     │◄──│ MSK  │                                │ control ││
  │    └───────────────┘   └──────┘                                └─────────┘│
  └────────────────────────────────────────────────────────────────────────────┘
       VCC  VSS1  VSS2                      VSS1 = VSS2 = GND,  VCC = 4.5 ± 0.5 V
```

The register next to PC0–7 is labelled "DDB register" in the scan, the same label as the block next to PB0–7. It holds the PC port data, so it is the OPC register; the second "DDB" label appears to be a drawing error.

### I/O port (LH5810) pin assignment in the PC-1500

| Pin | Signal | In/out | Connection | Functional description |
|-----|--------|--------|------------|------------------------|
| 1 – 7 | PA1 – PA7 | In/out | Key | Port A input/output. Key strobe. |
| 8 | GND | In | Power | 0 V |
| 9 | PB0 | In/out | Option | Port B input/output |
| 10 | PB1 | In/out | Option | Port B input/output |
| 11 | PB2 | In | CMT IN | Port B input/output. Cassette tape data input. |
| 12 | PB3 | In | GND (domestic) / VCC (export) | Domestic/export specification select |
| 13 | PB4 | In | GND | User area determination |
| 14 | PB5 | In | µPD1990C | Clock input from the TP terminal of the timer IC |
| 15 | PB6 | In | µPD1990C | Data input from the DATA OUT terminal of the timer IC |
| 16 | PB7 | In | Key | BREAK key input (interrupt input) |
| 17 | PΦ | In | GND | PC port latch clock input |
| 18 | PC0 | Out | µPD1990C | Data output to the DATA IN terminal of the timer IC |
| 19 | PC1 | Out | µPD1990C | Strobe output to the STB terminal of the timer IC |
| 20 | PC2 | Out | µPD1990C | Clock output to the CLK terminal of the timer IC |
| 21 | PC3 | Out | µPD1990C | Timer IC control signal output |
| 22 | PC4 | Out | µPD1990C | Timer IC control signal output |
| 23 | PC5 | Out | µPD1990C | Timer IC control signal output |
| 24 | PC6 | Out | Buzzer | — |
| 25 | PC7 | — | — | (to the 60-pin connector, see section 9) |
| 26 | CS0 | In | CPU | Chip select input, connected to AD12 |
| 27 | CS1 | In | CPU | Chip select input, connected to AD13 |
| 28 | /CS2 | In | Decoder IC | Chip select input, connected to Y3 of the chip select decoder |
| 29 – 32 | RS0 – RS3 | In | CPU | Internal register and operation select |
| 33 | R/W | In | CPU | Read/write input |
| 34 | ME0 | In | CPU | Memory enable and I/O port controller enable |
| 35 | ME1 | In | CPU | Memory enable |
| 36 | W0 | In | Option | Wait condition input |
| 37 | W1 | In | Option | Wait condition input |
| 38 | GND | In | Power | 0 V |
| 39 | VCC | In | Power | +5 V |
| 40 | DME0 | Out | ROM, option | ROM enable |
| 41 | DME1 | Out | Decoder | ROM enable |
| 42 | WAIT | Out | CPU | Wait signal to the CPU |
| 43 | INT | Out | CPU | Interrupt request to the CPU |
| 44 | RESET | In | Reset circuit | Initial reset signal |
| 45 | IRQ | In | Option | Interrupt request input |
| 46 | ΦOS | In | CPU | Basic clock input |
| 47 | CL1 | — | CL0 | Not used. Serial data reception clock input |
| 48 | SD1 | — | (VCC) | Not used. Serial data reception input |
| 49 | LC | — | NC | Not used. LCD driver synchronising signal |
| 50 | CL0 | In | CL1 | Serial data transmission/reception clock |
| 51 | SD0 | In | CMT | Serial transmission/reception data. Used for the cassette tape data output. |
| 52 – 59 | D0 – D7 | In/out | CPU | Data bus |
| 60 | PA0 | Out | Key | Port A input/output. Used as the key strobe. |

The manual writes "OB1" for pin 10 (a misprint for PB1) and "µPD1990C" for the timer IC (µPD1990AC elsewhere).

### Read/write timings for the I/O port

The manual illustrates the bus interface with a Z-80 host. *Note in the manual:* clock Φ is furnished to the ΦOS input of the I/O port. MREQ\* is the inversion of the Z-80's /MREQ and goes to ME0 of the I/O port. WAIT\* is the inversion of the I/O port's WAIT and goes to the Z-80's /WAIT input.

```
 (a) Data read from I/O port

 Φ        ─┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐
           └──┘  └──┘  └──┘  └──┘  └──┘  └──┘
 A0-15    ──X══════════════════════════════X──
 MREQ*    ────┌───────────────────────────┐───
 R/W      ─────────────────────────────────── (high: read)
 WAIT*    ────────┐   ┌───────────────────────
                  └───┘   (one wait cycle)
 D0-7     ───────────────────<═════════>──────

 (b) Data write to I/O port

 Φ        ─┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐  ┌──┐
           └──┘  └──┘  └──┘  └──┘  └──┘  └──┘
 A0-15    ──X══════════════════════════════X──
 MREQ*    ────┌───────────────────────────┐───
 R/W      ───────────┐             ┌──────────
                     └─────────────┘
 WAIT*    ────────┐   ┌───────────────────────
                  └───┘
 D0-7     ──────────<═════════════════>───────
```

---

## 4. Circuit Description

### 4-1. Chip Select Circuit

```
                 ┌──────────────┐                    ┌──────────────┐
                 │  TC40H139F   │                    │  TC40H138F   │
  BFO ──────────►│1G       VDD  │◄─ VGG    AD11 ────►│A        VDD  │◄─ VGG
  AD14 ─────────►│1A       2G   │◄─ S6     AD12 ────►│B        Y0   ├──► S0 → RAM3 (TC5517AF)
  AD15 ─────────►│1B       2A   │◄─ AD8    AD13 ────►│C        Y1   ├──► S1 ┐
  Y0 ◄───────────┤1Y0      2B   │◄─ DME0   Y1  ────►│G2A      Y2   ├──► S2 ├ to module unit
  Y1 ◄───────────┤1Y1      2Y0  │          RESET*──►│G2B      Y3   ├──► S3 ┘
  Y2 ◄───────────┤1Y2      2Y1  │          ME0 ────►│G1       Y4   │
  Y3 ◄───────────┤1Y3      2Y2  ├──┐       S7  ◄────┤Y7       Y5   │
                 │VSS      2Y3  ├─┐│                │VSS      Y6   ├──┬──► S6 → 139 2G
                 └──────────────┘ ││                └──────────────┘  │
                                  ││           WEX ──┐                 │
                                  ││                 NAND ◄────────────┘
                                  ││                  └──► to I/O port
                                  │└──► NAND (as inverter) ── V2 ──► display chip 1, 3
                                  └───► NAND (as inverter) ── V3 ──► display chip 2, 4
  S7 ──────────────────────────────────────────────────────────────► RAM1, 2 (TC5514P)
  Y3 ──────────────────────────────────────────────────────┬───────► I/O port (LH5810) /CS2
                                                           └───────► ROM (SC613128F)
  Y0, Y2 ──────────────────────────────────────────────────────────► module unit
  I/O port DME1, ME1 / DME0, ME0 ──► CPU side (see note below)

  * G2B of the TC40H138F is driven from the reset network (RC output after
    the 33 kΩ resistor, see section 9), so the 138 is disabled during reset.
```

**TC40H138 truth table** (H = high, L = low, \* = don't care)

| G1 | G2A | G2B | C | B | A | Y0 | Y1 | Y2 | Y3 | Y4 | Y5 | Y6 | Y7 |
|----|-----|-----|---|---|---|----|----|----|----|----|----|----|----|
| L | \* | \* | \* | \* | \* | H | H | H | H | H | H | H | H |
| \* | H | \* | \* | \* | \* | H | H | H | H | H | H | H | H |
| \* | \* | H | \* | \* | \* | H | H | H | H | H | H | H | H |
| H | L | L | L | L | L | **L** | H | H | H | H | H | H | H |
| H | L | L | L | L | H | H | **L** | H | H | H | H | H | H |
| H | L | L | L | H | L | H | H | **L** | H | H | H | H | H |
| H | L | L | L | H | H | H | H | H | **L** | H | H | H | H |
| H | L | L | H | L | L | H | H | H | H | **L** | H | H | H |
| H | L | L | H | L | H | H | H | H | H | H | **L** | H | H |
| H | L | L | H | H | L | H | H | H | H | H | H | **L** | H |
| H | L | L | H | H | H | H | H | H | H | H | H | H | **L** |

**TC40H139 truth table** (each half)

| G | B | A | Y0 | Y1 | Y2 | Y3 |
|---|---|---|----|----|----|----|
| H | \* | \* | H | H | H | H |
| L | L | L | **L** | H | H | H |
| L | L | H | H | **L** | H | H |
| L | H | L | H | H | **L** | H |
| L | H | H | H | H | H | **L** |

**Selection of 1Y0–1Y3 (TC40H139, first half).** Enabled when the gate input 1G (BFO) is low.

| Output | Condition | Selects | Addresses |
|--------|-----------|---------|-----------|
| Y0 (1Y0) | AD15 = L, AD14 = L | System ROM area of the module unit | 0000 – 3FFF |
| Y1 (1Y1) | AD15 = L, AD14 = H | Gate G2A of the TC40H138F | 4000 – 7FFF |
| Y2 (1Y2) | AD15 = H, AD14 = L | Expansion ROM area of the module unit | 8000 – BFFF |
| Y3 (1Y3) | AD15 = H, AD14 = H | System program ROM (SC613128F) and the I/O port (LH5811) | C000 – FFFF |

**Selection of S0–S7 (TC40H138F).** Enabled when G1 (ME0) is high, G2A (Y1) is low and G2B is low (normally low).

| Output | AD13 AD12 AD11 | Selects | Addresses (manual text) |
|--------|----------------|---------|--------------------------|
| S0 (Y0) | L L L | RAM3 (TC5517AF) | 4000 – 47FF |
| S1 (Y1) | L L H | Option user RAM area | 4800 – 49FF |
| S2 (Y2) | L H L | Option RAM area | 5000 – 57FF |
| S3 (Y3) | L H H | Option user RAM area | 6000 – 67FF |
| S6 (Y6) | H H L | Interrupt input from an option into the I/O port | 7000 – 77FF |
| S7 (Y7) | H H H | System memory RAM1 and RAM2 (TC5514P) | 7800 – 7FFF |

The decode gives 2 KB per output (S1 = 4800–4FFF, S3 = 5800–5FFF), as in the RAM map of section 2-1; the S1 and S3 ranges in the manual's text do not match it. S4 and S5 are not described in the text.

RAM1 and RAM2 are 4-bit RAMs used together: one holds the low-order 4 bits and the other the high-order 4 bits of each byte.

**Selection of 2Y2 and 2Y3 (TC40H139, second half).** Enabled when 2G is active, that is when the TC40H138F output S6 (Y6) is selected.

| Output | Condition | Result |
|--------|-----------|--------|
| 2Y2 (V2) | AD8 = L, DME0 = H | 2Y2 low, so the NAND output V2 goes high and selects display chips 1 and 3 |
| 2Y3 (V3) | AD8 = H, DME0 = H | 2Y3 low, so V3 goes high and selects display chips 2 and 4 |

The display chip (SC882G) is a 4-bit RAM; one byte is made of 4 low-order and 4 high-order bits, so the chip selects are used in pairs: chip 1 with chip 3, chip 2 with chip 4.

### 2) Buzzer circuit

```
              I/O PORT
            ┌──────────┐   CMT OUT
            │      SD0 ├51──────────────────────────────┐ 10
            │      PC6 ├24──────────◄|──┐                ├──┐
            │      PB2 ├11──┬───────◄|──┴────────────────┤9 │ NAND ─8─(BUZZER)─┐
            └──────────┘    │                            │  │                  │
                         CMT IN                          └──┘                 VGG
                            │
                           VCC (pull-up)
```

The CMT OUT signal from SD0 of the I/O port sounds the buzzer when combined with a low level of either the programmed output of the I/O port (PC6) or CMT IN from the cassette tape deck (PB2). The two diodes form a wired-AND of PC6 and PB2/CMT IN into the second input of the NAND gate.

### 3) RAM R/W signal circuit

```
         ┌─────┐   R/W        ┌──────────┐
         │     ├────►|───┬───►│R/W  RAM1 │
         │ CPU │           │  │          │  TC5514P × 2
         │     ├────►|───┤  │R/W  RAM2 │
         │     │   AD10    │  └──────────┘
         └─────┘          5.6 kΩ
                           │
                          GND
```

This circuit prevents writing when AD10 is high during a write (R/W low). It prevents wrong operation when a key such as ↓ or ↑ is pressed without performing `NEW 0 ENTER` after battery replacement. (The diodes are a DAN202 pair; R/W to the RAMs is the OR of CPU R/W and AD10.)

### 4) ON key double action preventive circuit

```
               VCC
                │
             DAP202 ┬ 560 kΩ
                ▼   │
  BF1 ──56 kΩ───┴───┤5 ▷ 4├────────► I/O PORT PB7
                      TC50H001
                    ┬
                    36 pF ~ 39 pF
                    │
                   GND

  BF1  ──────┐ ┌~~~~~~~~┐ ┌──────   (contact bounce)
  PB7  ──────┘ └─────────┘ └──────   (clean Schmitt output)
```

A Schmitt circuit that prevents the LH5811's input flag from being set depending on how the ON key is pushed (contact bounce on BFI).

### 5) Timer/counter circuit

```
   I/O PORT (LH5811)              µPD1990AC
  ┌───────────┐            ┌─────────────────────┐
  │        PC5├───────────►│C2              VDD  │◄── VGG
  │        PC4├───────────►│C1             XTAL  ├──┐
  │        PC3├───────────►│C0             XTAL  ├──┤ 32.768 kHz
  │        PC1├───────────►│STB              OE  │  │ (crystal with
  │           │     ┌─────►│CS               TP  ├──┼─► PB5     capacitors)
  │        PC0├─────┼─────►│DATA IN    DATA OUT  ├──┼─► PB6
  │        PC2├─────┼─────►│GND             CLK  │◄─┘ (from PC2)
  │        PB6│◄────┘      └─────────────────────┘
  │        PB5│
  └───────────┘
       CS ◄── transistor (collector pulled up to VCC), driven from the
              I/O/CPU reset network: CS is held low during reset.
```

Connections as drawn: PC0 → DATA IN, PC1 → STB, PC2 → CLK, PC3 → C0, PC4 → C1, PC5 → C2, DATA OUT → PB6, TP → PB5. CS is driven by the reset transistor. The OE line runs to the same transistor network in the drawing; this could not be confirmed from the scan.

**1. Outline.** The µPD1990AC is the time-keeping IC that counts hour/minute/second/month/day.

**2. Main function of the µPD1990AC.** Time data is in BCD form. The day of the week is not used, and hours use the 24-hour system.

**40-bit time register** (shifted LSB first on DATA OUT, loaded MSB last from DATA IN). The example in the manual holds 21:23:49, day 25, month B (November):

```
            [LSB]                                                          [MSB]
 D OUT ◄─┬──────┬──────┬──────┬──────┬──────┬──────┬──────┬──────┬──────┬──────┬─◄ D IN
         │  9   │  4   │  3   │  2   │  1   │  2   │  5   │  2   │  ╳   │  B   │
         ├──────┴──────┼──────┴──────┼──────┴──────┼──────┴──────┼──────┼──────┤
         │   Seconds   │   Minutes   │    Hours    │     Day     │ Week │Month │
         ├──────┬──────┼──────┬──────┼──────┬──────┼──────┬──────┼──────┼──────┤
         │4 bits│4 bits│4 bits│4 bits│4 bits│4 bits│4 bits│4 bits│4 bits│4 bits│
         └──────┴──────┴──────┴──────┴──────┴──────┴──────┴──────┴──────┴──────┘
```

**µPD1990AC pins**

| Pin | Signal | In/out | Description |
|-----|--------|--------|-------------|
| 1 | C2 | In | Mode select signal |
| 2 | C1 | In | Mode select signal |
| 3 | C0 | In | Mode select signal |
| 4 | STB | In | Strobe. The command is latched by STB. |
| 5 | CS | In | Chip select: disables the CLK and STB inputs and the DATA OUT output. All inputs and outputs are invalid unless CS is high. |
| 6 | DATA IN | In | Data input (40-bit serial data) |
| 7 | GND | In | 0 V |
| 8 | CLK | In | 40-bit shift register clock (data input/output is synchronised with CLK) |
| 9 | DATA OUT | Out | Data output (40-bit serial data) |
| 10 | TP | Out | Timer pulse output, selected through C0, C1, C2 at command assignment |
| 11 | OUT ENABLE | In | Output enable: controls the DATA OUT output |
| 12 | XTAL | In | Basic clock, 32.768 kHz |
| 13 | XTAL | In | Same as above |
| 14 | VDD | In | Power input, connected to VGG (4.7 V) |

**Commands** (with C2 = 0)

| C1 | C0 | Mode | Data in/out mode |
|----|----|------|------------------|
| 0 | 0 | 0 | Register hold |
| 0 | 1 | 1 | Register shift |
| 1 | 0 | 2 | Time set |
| 1 | 1 | 3 | Time read |

**Internal gating by CS:**

```
 STB ──┐                          CLK ──┐                          OE ──┐
       AND ──► internal STB             AND ──► internal CLK            AND ──► internal OE
 CS  ──┘       (command latch clock)  CS ──┘    (40-bit serial clock)  CS ──┘  (gate of DATA OUT)
```

### 6) Power supply circuit

The power supply is a single resin-molded IC ("Hi-MIC") containing the stabilizer, temperature compensation and bleeder circuits.

```
 VBAT ○──┬──►|►|── 1S1588L1 × 2 ──┬──────────── VGG (Hi-MIC pin 13)
         │                        │ 14
 ADAPTER ┤  UM-3 × 4              │    ┌─ 2SB710 ──┬── 2SB779 ──┬────────────○ VCC  (8)
 Jack    │  (+)                   │    │ 2SC1623   │            │  thermistor
         │                        │    │  12  VR ──┘  9 ── BFO  │  1M, 82, 82,
         └──────┬─────────────────┘    │  11  10                │  VR 250 kΩ      ○ VA   (3)
                │  1SS98               │                        │  22, 13, 13      ○ VM   (2)
                │                      │                        │                  ○ VB   (1)
               GND ────────────────────┴──────── 2SJ84 (5) ─────┴────────────────○ VDISP (4)
```

| Rail | Value |
|------|-------|
| Supply voltage | 1.5 V × 4 = 7 V ± 0.05 V (*as printed; four AA cells give 6 V nominal*) |
| VGG | 4.7 V |
| VCC | 4.7 V ± 0.02 V |
| VDISP | 3.7 V ± 0.01 V |

(Values at 25 °C.) BFO from the CPU controls the regulator through pin 9 of the Hi-MIC; VA, VM, VB and VDISP are the LCD drive voltages.

---

## 5. Servicing

### 1) Measures against irregular condition

In rare cases all keys, including **ON/BREAK**, may become inoperative after strong external noise or a strong impact on the machine. In that case keep the **ALL RESET** switch pushed for about 15 seconds while holding the **ON/BREAK** key down.

- Use the tip of a ball-point pen to push the ALL RESET switch. Do not use a pencil, whose tip can break, or anything sharp such as a needle.
- Wait for the prompt `NEW 0?: CHECK`, then press **CL** `NEW 0` **ENTER**.
- If `NEW 0?: CHECK` does not appear, repeat the operation.
- Do not use the ALL RESET switch for anything else: it destroys the program, data and reserve contents.

### 2) How to replace the FPC (Flexible Printed Cable)

The FPC connects the Key PWB to the Operation (machine) PWB.

**2-1. Removal**

1. The Operation PWB is connected to the FPC with a crimp metal. Remove the crimp metal to disconnect the Key PWB from the Operation PWB.
2. The Key PWB is connected to the FPC by soldering. Peel away the double-tack tape that fastens the FPC to the PWB, then apply the tip of the soldering iron to the soldered side to free the FPC while lifting its end lightly.

**2-2. Replacing**

1. Coat the FPC and the PWB with solder, taking care not to make it uneven.
2. Temporarily secure the FPC with double-tack tape.
3. Align the printed pattern of the PWB with the FPC and secure them temporarily, sliding the FPC about 1 mm backward.

---

## 6. PC-1500 Key & Power Supply Circuit

### Key matrix

The keyboard is a matrix of eight strobe columns driven by the LH5811 port A (PA0–PA7) and eight return rows read by the CPU input port (IN0–IN7). The **BREAK/ON** key is outside the matrix: it connects VGG to the CPU's BFI input (and, through the Schmitt circuit of section 4, to PB7 of the I/O port).

| Row \ Column | PA0 | PA1 | PA2 | PA3 | PA4 | PA5 | PA6 | PA7 |
|---|---|---|---|---|---|---|---|---|
| **IN0** | 2 | . | 1 | > ) | + | = | INS ▶ | 3 |
| **IN1** | 5 | − | 4 | L | \* | DEL ◀ | MODE | 6 |
| **IN2** | 8 | OFF | 7 | O | / | P | CA CL | 9 |
| **IN3** | H | S | J | K | D | F | A | G |
| **IN4** | SHIFT | ! | % | & | " | # | DEF | $ |
| **IN5** | Y | W | U | I | E | R | Q | T |
| **IN6** | N | X | M | < ( | C | V | Z | B |
| **IN7** | √ ↑ | ↕ | 0 | ENTER | RCL | ^ | SML | π ↓ |

Where a cell shows two symbols, the first is printed above the second on the key cap in the circuit drawing (shifted function first). The IN7/PA0 and IN7/PA1 symbols are transcribed as drawn ("√ over ↑" and a vertical double arrow); they correspond to the arrow keys of the keyboard. The space bar shown in the key layout does not appear in this matrix drawing.

### Power supply and ALL RESET

The power circuit of this page is the same as section 4 6), with these additional details:
- Two 0.1 µF capacitors from the battery minus (F-GND) to frame ground.
- The thermistor in the Hi-MIC feedback is a 154KD (150 kΩ, see parts list); the variable resistors are 220 kΩ (VCC adjust, between 2SK160 and MA151K) and 250 kΩ (VDISP adjust).
- Decoupling: 10 V 220 µF × 2 on VGG; 0.1 µF on VA and VM.
- **ALL RESET** connects Hi-MIC pin 12 (P IN) to GND.

---

## 7. PC-1500 Key P.W.B.

Pages 22 of the manual show the key printed wiring board (component side and pattern side) as photographic layout drawings. They show the key contact pads in the layout of section 1 (1), the FPC connection to the main board, the adaptor jack and the battery terminals (Battery ⊕, Battery ⊖). The board-level traces are not transcribed; see the PDF.

## 8. PC-1500 Main P.W.B.

Page 23 shows the main (calculation) PWB, board code F2026, both sides. Recognisable parts: the LH5801 CPU and LH5811 I/O port in flat packages, the 60-pin connector (to the CE-150), the 40-pin module connector, the Hi-MIC power IC, the 220 kΩ and 250 kΩ variable resistors, the buzzer, a TC50H001F, the 2.6 MHz and 32.768 kHz crystals, and the RESET terminal. The traces are not transcribed; see the PDF.

---

## 9. PC-1500 Main Circuit Diagram

The main circuit diagram covers two pages (manual page 24). The connections below are read from it; together with sections 2–4 they give the complete netlist at block level.

### CPU (LH5801)

| CPU pin | Connection |
|---------|------------|
| XL0, XL1 | 2.6 MHz ceramic resonator, 100 pF × 2 to GND |
| ΦOS | LH5811 ΦOS; buffered (TC50H001F) through 1 Ω to the 60-pin connector |
| PV, PU | Out to the module/expand ROM selection (PV selects ROM I/ROM II, see RAM map) and the 60-pin connector |
| R/W | Memory, LH5811, RAM R/W circuit; buffered to the connectors |
| WAIT | From the LH5811 WAIT output |
| IN0–IN7 | Key matrix return rows |
| AD0–AD15 | Address bus |
| D0–D7 | Data bus; 47 Ω × 8 series resistors to the memory side |
| ME0, ME1 | Memory enables; to the decoder (ME0 → 138 G1), LH5811 and connectors |
| OD | 560 Ω to GND; buffered to the connectors |
| H0–H7 | LCD back-plates (drawn in the order H0, H4, H2, H6, H1, H5, H3, H7 on the symbol) |
| RESET | I/O–CPU reset network |
| BFI, BFO | ON/BREAK key (BFI); BFO to the 139 gate 1G, the power IC and the 60-pin connector |
| HIN, HA | Connected together |
| DIS | 560 Ω to GND |
| VM, VDISP, VA, VB | LCD drive voltages from the power IC |
| NMI, MI | Interrupt inputs (the LH5811 INT and the option interrupt path) |

### Reset network

```
 VCC ──┬── 1 µF/50 V ──┬──────────────┬─────┐
       │               │              │     │ 9      10
       │              33 Ω          DAP202  ┊ ──▷── TC50H001F ──10 Ω──┬── 33 kΩ ──┬──► TC40H138F G2B
       │               │              │     ┊                          │            │
       │              GND            GND   GND                         │       1 µF/50 V
       │                                                               │            │
       │                                                               ├──► I/O CPU RESET
       │                                                               └──► µPD1990AC (via diode)
```

### I/O port (LH5810/LH5811)

| I/O pin | Connection |
|---------|------------|
| ΦOS | CPU ΦOS |
| CL1, CL0 | Connected together |
| SD1 | 100 Ω to VCC |
| LC | Not connected |
| SD0 | CMT OUT (to the buzzer gate and the 60-pin connector) |
| D0–D7 | Data bus |
| PA0–PA7 | Key matrix strobes |
| PB0, PB1 | 60-pin connector |
| PB2 | CMT IN |
| PB5, PB6 | µPD1990AC TP, DATA OUT |
| PB7 | ON key Schmitt circuit (TC50H001F, 560 Ω, 26 pF, DAP202, 56 Ω) |
| PC0–PC5 | µPD1990AC |
| PC6 | Buzzer gate (through DAP202) |
| PC7 | 60-pin connector |
| PΦ | Drawn without connection on the diagram; the pin table gives GND |
| CS0, CS1 | AD12, AD13 |
| /CS2 | Y3 through a DAP202 diode, with 3.3 Ω to VCC and 100 Ω to GND |
| RS0, RS1 | Labelled "AD2" and "AD1" on the wires as drawn (see transcription notes) |
| RS2, RS3 | Address bus |
| IRQ | NAND (TC40H000F pins 12, 13 → 11) of S6 and /WEX, with 100 Ω to VGG |
| RESET | I/O–CPU reset network |
| W0, W1, ME0, ME1, R/W, DME0, DME1, WAIT, INT | CPU, decoder and connectors (see section 4-1) |

### System ROM (SC613128F, 16 KB)

| ROM pin | Connection |
|---------|------------|
| OE0 (active low, pin 20) | /INHIBIT from the 60-pin connector, 100 Ω pull-up to VCC |
| OE1 (active high) | DME0 (560 Ω to GND) |
| VCC (pin 27) | VGG |
| Chip select | Y3 |
| A0–A13 | Address bus (pin order scrambled on the drawing) |
| D0–D7 | Data bus |

### System RAM (TC5514P × 2, 1 K × 4 each) and user RAM (HM6116, 2 K × 8)

Address and data pins are wired in scrambled order, as is usual for SRAM board layout (the order is transparent to the CPU). As drawn:

| Chip | Address pins (chip pin ← bus) | Data pins | Other |
|------|-------------------------------|-----------|-------|
| RAM1 TC5514P | A0←AD5, A1←AD3, A2←AD1, A3←AD8, A4←AD9, A5←AD6, A6←AD7, A7←AD4, A8←AD2, A9←AD0 | I/O1–I/O4 ← D3, D2, D1, D0 | /CE ← S7; R/W ← RAM R/W circuit |
| RAM2 TC5514P | A0←AD5, A1←AD4, A2←AD3, A3←AD6, A4←AD0, A5←AD2, A6←AD8, A7←AD9, A8←AD1, A9←AD7 | I/O1–I/O4 ← D4, D5, D6, D7 | /CE ← S7; R/W ← RAM R/W circuit |
| RAM3 HM6116 | A0←AD10, A1←AD8, A2←AD9, A3←AD1, A4←AD2, A5←AD5, A6←AD4, A7←AD3, A8←AD6, A9←AD7, A10←AD0 | I/O1–I/O8 ← D6, D5, D4, D7, D3, D2, D1, D0 | /CS ← S0; /OE ← OD; R/W ← R/W |

Section 4-1 calls RAM3 a TC5517AF; the circuit diagram and parts list give HM6116 (both are 2 K × 8 CMOS SRAMs).

### Display chips (SC-882G × 4) and LCD (LF8082GE)

The four SC-882G display chips drive the LF8082GE LCD. Chips 1 and 3 are selected by V2 and chips 2 and 4 by V3 (section 4-1). Each chip connects to AD0–AD7, a 4-bit data nibble (D0–3 or D4–7), the H back-plate lines, R/W and the drive voltages. Segment outputs map to the LCD as described in section 10.

### 60-pin connector (to the CE-150)

Signals are buffered by TC50H001F non-inverting buffers where shown (▷).

| Direction | Signals |
|-----------|---------|
| Out | Address bus AD0–15, R/W (▷), OD (▷), ME1 (▷), DME0 (▷), DME1, PU, PV, ΦOS (▷, through 1 Ω), BFO, CMT OUT (SD0), PC7 |
| In/out | Data bus D0–7 |
| In | /WEX, W1, INT (IRQ), /INHIBIT, CMT IN (PB2), (PB0), (PB1) |
| Power | GND × 4, VBAT × 4, VCC × 4, F-GND × 2 |

### 40-pin connector (module)

| Signals |
|---------|
| Y0, Y2, S1, S2, S3, DME0, PU0, PU1, /INHIBIT, R/W, OD, D0–7, AD0–15, VCC, VGG, GND |

### Logic packages

```
           TC40H000F (quad 2-input NAND)                 TC50H001F (hex buffer)
     14 13 12 11 10  9  8                           16 15 14 13 12 11 10  9
     ┌──┬──┬──┬──┬──┬──┬──┐                        ┌──┬──┬──┬──┬──┬──┬──┬──┐
     │VDD                  │                        │  NC    NC              │
     │   [&]      [&]      │                        │   ◁     ◁     ◁        │
     │   [&]      [&]      │                        │   ▷     ▷     ▷        │
     │                  VSS│                        │VDD                  VSS│
     └──┴──┴──┴──┴──┴──┴──┘                        └──┴──┴──┴──┴──┴──┴──┴──┘
      1  2  3  4  5  6  7                            1  2  3  4  5  6  7  8
```

---

## 10. LCD Segment & Back-Plate Signal

The LF8082GE is a dot-matrix LCD with status annunciators, driven by eight back-plate lines from the CPU (H0–H7) and the segment outputs of the four SC-882G display chips. Manual page 25 (two pages in the PDF) draws every segment electrode with the display chip pin (numbers 1–29) and segment letter (a–f) that drives it, and the back-plates H0–H7 that cross them.

**Annunciators** (left to right across the top of the display):

| Group | Annunciators |
|-------|--------------|
| Left | BUSY, SHIFT, カナ (kana), SMALL |
| Angle mode | DE, G, RAD (lit as DEG, GRAD, RAD) |
| Mode | RUN, PRO, RESERVE |
| Other | DEF, I, II, III (reserve group), battery indicator |

The annunciators are driven on back-plates H0, H1, H2 (with segment S1) and H3–H6, as drawn at the left and right ends of the diagram.

The full electrode map (several hundred segment labels) is not transcribed here; it is legible in the PDF at 200 dpi or more.

---

## 11. Parts List & Guide

Columns: **NO.** (exploded-view index), **PARTS CODE**, **DESCRIPTION**, **NEW MARK** (N = new part), **PARTS RANK**, **PRICE RANK**.

### PC-1500-1 (cabinet, keyboard and boards)

| No. | Parts code | Description | New | Parts rank | Price rank |
|-----|------------|-------------|-----|------------|------------|
| 1 | LX-BZ1123CCZZ | Screw | N | C | AA |
| 2 | QUNTG6449CCZZ | Cabinet top unit | N | D | AS |
| 3 | GFTAA1267CCZZ | Connector lid | N | D | AC |
| 4 | PFiLW1391CCZZ | Display filter | N | C | AD |
| 5 | PSLDP1322CCZZ | Display mask | N | C | AC |
| 6 | PFiLW1354CCZZ | Polarization filter | N | C | AE |
| 7 | LANGK1437CCZZ | Angle for LCD | N | C | AC |
| 8 | PTPEH1033CCZZ | LCD fixing tape | | C | AA |
| 9 | VVLLF8082GE-1 | LCD | N | B | BA |
| 10 | PGUMS1190CCZZ | Rubber connector | | B | AF |
| 11-1 | JKNBZ1731CC01 | Key top 1 set/each 1 PC | N | C | AG |
| 11-2 | JKNBZ1733CC01 | Key top 1 set/10 PCS | N | C | AF |
| 11-3 | JKNBZ1705CC05 | Key top 1 set/each 1 PC | N | C | AF |
| 11-4 | JKNBZ1705CC10 | Key top 1 set/20 PCS | N | C | AF |
| 11-5 | JKNBZ1705CC06 | Key top 1 set/20 PCS | N | C | AF |
| 11-6 | JKNBZ1705CC07 | Key top 1 set/20 PCS | N | C | AF |
| 11-7 | JKNBZ1705CC08 | Key top 1 set/10 PCS | N | C | AF |
| 11-8 | JKNBZ1732CC01 | Key top 1 set/10 PCS | N | C | AF |
| 11-9 | JKNBZ1622CC01 | Key top 1 set/20 PCS | N | C | AE |
| 11-10 | JKNBZ1515CC10 | Key top 1 set/20 PCS | N | C | AF |
| 11-11 | JKNBZ1495CCZZ | Key top 1 set/30 PCS | N | C | AD |
| 11-12 | JKNBZ1515CC11 | Key top 1 set/20 PCS | N | C | AF |
| 11-13 | JKNBZ1515CC12 | Key top 1 set/20 PCS | N | C | AF |
| 11-14 | JKNBZ1493CC03 | Key top 1 set/30 PCS | N | C | AE |
| 12 | PGUMM1389CCZZ | Key rubber | N | C | AL |
| 13 | DUNTK6381CCZZ | Key PWB unit | N | E | CA |
| 14 | LX-BZ1060CCZZ | Screw | N | C | AA |
| 15 | QJAKC1003CCZZ | Jack socket | | C | AD |
| 16 | PZETL1427CCZZ | Insulator | N | C | AA |
| 17 | LANGT1439CCZZ | Angle B | N | C | AC |
| 18 | QPWBM2027CCZZ | FPC | N | C | AL |
| 19 | LANGT1438CCZZ | Angle A | N | C | AD |
| 20 | XNESD20-16000 | Nut | | C | AA |
| 21 | QCNCW1293CCZZ | Connector 60 pin | N | C | AY |
| 22 | XBBSD20P06000 | Screw | | C | AA |
| 23 | LFiX-1116CCZZ | Fixing cushion | N | C | AB |
| 24 | XUBSD20P05000 | Screw | | C | AA |
| 25 | LANGK1221CCZZ | Fixing angle | | C | AD |
| 26 | DUNTK6382CCZZ | Calculation PWB | N | E | BX |
| 27 | CCABA2595CC01 | Bottom cabinet (with battery terminal) | N | D | AN |
| 28 | RALMB1006CCZZ | Buzzer | | B | AH |
| 29 | QCNCW1294CCZZ | Connector 40 pin | N | C | AX |
| 30 | PSLDC1321CCZZ | Shield plate | N | C | AF |
| 31 | XBBSD20P08000 | Screw | | C | AA |
| 32 | XUBSD20P05000 | Screw | | C | AA |
| 33 | GWAKP1041CCZZ | Connector angle | N | C | AF |
| 34 | LX-BZ1115CCZZ | Screw | N | C | AA |
| 35 | GFTAU1268CCZZ | Lid for module | N | D | AC |
| 36 | LX-BZ1124CCZZ | Screw | N | C | AB |
| 37 | GFTAB1266CCZZ | Lid for battery | N | D | AC |
| 38 | PSPAP1207CCZZ | Connector spacer | N | C | AA |
| 39 | LX-BZ1114CCZZ | Screw | N | C | AA |
| 40 | LFiX-1126CCZZ | Fixing plate | N | C | AA |
| 41 | LX-NZ1012CCZZ | Nut | | C | AA |
| 42 | LX-BZ1113CCZZ | Screw | N | C | AA |
| 43 | PSLDP1334CCZZ | Mask | N | C | AA |
| 44 | LX-BZ1116CCZZ | Screw | | C | AA |

### PC-1500-2 (electrical parts, accessories, packing)

| Parts code | Description | New | Parts rank | Price rank |
|------------|-------------|-----|------------|------------|
| RC-CZ1021CCN1 | Capacitor 0.1 µF | N | C | AB |
| RC-CZ1023CCN1 | Capacitor 100 pF | | C | AB |
| RC-CZ1041CCN1 | Capacitor 15 pF | N | C | AB |
| RC-CZ1042CCN1 | Capacitor 30 pF | N | C | AB |
| RC-EZ105ACC1H | Capacitor 50 V/1 µF | | C | AB |
| RC-EZ227ACC1A | Capacitor 10 V/220 µF | | C | AC |
| RCRSP1036CCZZ | Crystal 32.768 kHz | | B | AH |
| RCRSZ1038CCZZ | Crystal 2.6 MHz | N | B | AE |
| RH-DZ1005CCN1 | Diode DAP202 | N | B | AC |
| RH-DZ1008CCN1 | Diode DAN202 | N | B | AC |
| RVR-MB510QCZZ | Variable resistor 250 kΩ | | C | AE |
| RVR-M13SB50QC | Variable resistor 220 kΩ | N | C | AD |
| SPAKA6760CCZZ | Packing cushion | N | D | AD |
| SPAKA6881CCZZ | Packing cushion | N | D | AH |
| SPAKC6642CCZZ | Packing case (U.S.A.) | N | D | AK |
| SPAKC6761CCZZ | Packing case | N | D | AF |
| TCAUH1181CCZZ | Caution label for module | | D | AA |
| TiNSE3434CCZZ | Instruction book (U.S.A.) | N | D | AX |
| TiNSE3483CCZZ | Instruction book (others, English) | N | D | AX |
| TiNSG3517CCZZ | Instruction book (Germany) | N | D | |
| TiNSM3481CCZZ | Instruction book (E, F, G, S) | N | D | |
| TMANE1022CCZZ | Program library (English) | N | D | AZ |
| TMANG1023CCZZ | Program library (Germany) | N | D | |
| UBAGC1290CCZZ | Soft case | N | D | AR |
| VHDDS1588L1-1 | Diode 1S1588L1 | | B | AD |
| VHD1SS98///-1 | Diode (1SS98) | N | B | AD |
| VHH154KD-5/-1 | Thermistor 150 kΩ | | B | AC |
| VHiEHM718L70N | I.C. (power regulator) | N | B | AT |
| VHiHM6116//-C | I.C. (HM6116) | N | B | BH |
| VHiLH5801//-1 | L.S.I. (LH5801) | N | B | BK |
| VHiLH5811//-1 | L.S.I. (LH5811 or 5810) | N | B | AZ |
| VHiSC613128FN | L.S.I. (SC613128) | N | B | BH |
| VHiSC882G//-1 | L.S.I. (SC882G) | | B | AW |
| VHiTC40H000FN | I.C. (TC40H000) | N | B | AG |
| VHiTC40H138FN | I.C. (TC40H138) | N | B | AQ |
| VHiTC40H139FN | I.C. (TC40H139) | N | B | AQ |
| VHiTC50H001FN | I.C. (TC50H001) | N | B | AH |
| VHiTC5514P/-C | I.C. (TC5514P) | N | B | AU |
| VHiUPD1990ACC | I.C. (µPD1990A) | | B | AT |
| VRS-TP2BD100J | Resistor 1/8 W 100 Ω | | C | AA |
| VRS-TP2BD102J | Resistor 1/8 W 1 kΩ | | C | AA |
| VRS-TP2BD103J | Resistor 1/8 W 10 kΩ | | C | AA |
| VRS-TP2BD104J | Resistor 1/8 W 100 kΩ | | C | AA |
| VRS-TP2BD333J | Resistor 1/8 W 33 kΩ | | C | AA |
| VRS-TP2BD473J | Resistor 1/8 W 47 kΩ | | C | AA |
| VRS-TP2BD562J | Resistor 1/8 W 5.6 kΩ | | C | AA |
| VRS-TP2BD563J | Resistor 1/8 W 56 kΩ | | C | AA |
| VRS-TP2BD564J | Resistor 1/8 W 560 kΩ | | C | AA |
| VS2SC2412-/-1 | Transistor 2SC2412 | | C | AC |
| LPLTP1090CCZZ | Template | N | D | AD |

### Exploded view and key-top guide

The exploded view (PDF page 34) numbers the parts 1–44 of list PC-1500-1, from the top cabinet (2) with its screws (1), through the display filter, mask and polarization filter (4–6), LCD angle and tape (7, 8), LCD (9) and rubber connector (10), key tops (11), key rubber (12), key PWB (13), FPC and angles (16–19), connectors (21, 29), calculation PWB (26), buzzer (28), shield plate (30), to the bottom cabinet (27) with the module and battery lids (35, 37).

The key-top guide (PDF page 35) assigns the key-top sets 11-1 to 11-14 to key groups (circled numbers ① to ⑭), for example ① the alphabetic keys, ③ the numeric keypad, ⑦ the arrow keys, ⑧ ENTER, ⑨ CL, ⑫ ON, ⑬ OFF, ⑭ SHIFT, ⑩ DEF, ④ SML, ⑥ RCL, ② SPACE and ⑪ the soft (reserve) keys.

---

## Transcription notes

These points come from comparing the scan with itself and with other documents in this repository. None is resolved by this manual alone.

1. **LH5801 ME0/ME1 pins.** This manual (pin drawing on page 8 and the circuit diagram) gives **ME0 = pin 29, ME1 = pin 30**. `Chapter_2_LH5801_Complete.md` gives ME1 = 29, ME0 = 30.
2. **LH5801 pins 10 and 49.** Unlabelled in the pin drawing; shown as VGG in the circuit diagram. Chapter 2 lists 10 = VGG, 49 = VGG (and 5 = VGG described as ground).
3. **H0–H7 order.** The pin drawing gives H0 = 27 … H7 = 20 in order. The circuit diagram draws the back-plate pins in the order H0, H4, H2, H6, H1, H5, H3, H7 next to pins 27…20; this may be a drawing convention for the LCD wiring rather than a different pinout.
4. **RAM map against the decode text.** The RAM map (section 2-1) and the TC40H138F decode (AD13:AD11) give 2 KB per S output (S1 = 4800–4FFF, S2 = 5000–57FF, S3 = 5800–5FFF). The text of section 4-1 gives S1 = 4800–49FF and S3 = 6000–67FF, which do not match.
5. **RS0/RS1 wiring of the LH5811.** On the circuit diagram the wires leaving RS1 and RS0 carry the labels "AD1" and "AD2". The pin table only says "CPU". For the LH5810 register codes (RS3:RS0) to map to consecutive addresses, RS3:RS0 would be AD3:AD0; the drawing could not be read with enough certainty to confirm or deny this.
6. **Which CPU memory enable reaches the LH5811's ME0, and the ROM/LH5811 overlap.** The pin table connects the LH5811's ME0 to "CPU" (memory enable and I/O port enable) and its CS inputs to AD12, AD13 and Y3 (C000–FFFF). The system ROM is also selected by Y3, with its OE1 driven by the LH5811's **DME0**. In the chip-select drawing the I/O-port box shows the pins "DME1" and "ME1" next to wires labelled "DME0" and "ME0". Whether the LH5811 sits in the ME0 or the ME1 space, and how the ROM is kept off the bus during an LH5811 access, depends on these nets; they should be traced on the original schematic.
7. **RAM3 part number.** Section 4-1 says TC5517AF; the circuit diagram and parts list say HM6116.
8. **OPC block label.** The LH5811 block diagram labels the PC0–7 register "DDB register"; it is the OPC register.
9. **Counts in the LH5811 outline.** "Six different access times" (the LH5810 data sheet has eight tP/tA combinations); the pulse-waveform list omits 1/2048. "Instruction set of 80 kinds" for the LH5801 (Chapter 2: 82 mnemonics).
10. **Battery voltage.** "1.5 V × 4 = 7 V ± 0.05 V" as printed.
11. **Key matrix glyphs.** Two keys in row IN7 are drawn with unusual symbols (see section 6); the space bar is not in the matrix drawing.
