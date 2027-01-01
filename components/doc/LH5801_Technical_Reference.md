# LH5801 Microprocessor Technical Reference Manual

**Sharp PC-1500 Original Design CPU**

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Internal Registers](#internal-registers)
4. [Status Flags](#status-flags)
5. [Pin Configuration](#pin-configuration)
6. [CPU Features](#cpu-features)
7. [Instructions](#instructions)
8. [Timing & Signals](#timing--signals)
9. [Interrupt System](#interrupt-system)
10. [Electrical Characteristics](#electrical-characteristics)

---

## Overview

The LH5801 Microprocessor is a CMOS static 8-bit microprocessor that features:

- **Low power dissipation** inherent to CMOS LSI technology
- **Large capacity data processing** with 128K bytes direct addressing
- **Integrated peripherals**: LCD backplate signal generator, input port, timer, external latch clock
- **82-instruction set** for flexible programming
- **Nine-bit timer capability** with three interrupt types

### Key Specifications

| Parameter | Value |
|-----------|-------|
| Architecture | 8-bit CMOS Microprocessor |
| Addressable Memory | 128K bytes (with ME0/ME1) |
| Internal Registers | 6-byte general purpose (+ 1 accumulator) |
| Instruction Set | 82 instructions |
| Timer | 9-bit with interrupt capability |
| Interrupt Types | 3 (NMI, MI, Timer) |
| Operating Frequency | 1.3 MHz (with 2.6 MHz crystal) |
| Package | 40-pin DIP |

---

## Architecture

### Block Diagram

The LH5801 contains the following main functional units:

```
┌─────────────────────────────────────────────────────────────┐
│                      LH5801 Block Diagram                   │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  XLO, XL1 ──→ [Oscillator] ──→ [Clock Divider] ──→ φH, φ2  │
│                                                               │
│  ADO~AD15 ←── [Address Buffer] ←── [Program Counter P]      │
│                        ↓                                      │
│  DO~D7 ←→ [Data Bus] ←→ [ALU] ←→ [Accumulator A]           │
│                        ↑                                      │
│              [Instruction Decoder] ──→ [Control Logic]      │
│                        ↑                                      │
│              [Internal Registers]: X, Y, U, S               │
│                        ↓                                      │
│              [Timer] [Interrupt Control]                    │
│              [LCD Backplate] [BF Flipflop]                  │
│                                                               │
│  NMI, MI ───→ [Interrupt Control]                           │
│  RESET ────→ [Control]                                       │
│  WAIT ─────→ [Wait Control]                                 │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

---

## Internal Registers

### Register Set

```
┌─────────────────────────────────────────────────────────┐
│         LH5801 Internal Registers (16-bit view)         │
├─────────────────────────────────────────────────────────┤
│                                                           │
│  P  (Program Counter)          Bits 15-0                │
│  ├─ PH (high byte)    ─┬─ Bits 15-8                     │
│  └─ PL (low byte)     └─ Bits 7-0                       │
│                                                           │
│  S  (Stack Pointer)            Bits 15-0                │
│  ├─ SH (high byte)    ─┬─ Bits 15-8                     │
│  └─ SL (low byte)     └─ Bits 7-0                       │
│                                                           │
│  X  (Data Pointer 1)           Bits 15-0                │
│  ├─ XH (high byte)    ─┬─ Bits 15-8                     │
│  └─ XL (low byte)     └─ Bits 7-0                       │
│                                                           │
│  Y  (Data Pointer 2)           Bits 15-0                │
│  ├─ YH (high byte)    ─┬─ Bits 15-8                     │
│  └─ YL (low byte)     └─ Bits 7-0                       │
│                                                           │
│  U  (Data Pointer 3)           Bits 15-0                │
│  ├─ UH (high byte)    ─┬─ Bits 15-8                     │
│  └─ UL (low byte)     └─ Bits 7-0                       │
│                                                           │
│  A  (Accumulator)              Bits 7-0                 │
│  T  (Status Register)          Bits 7-0                 │
│                                                           │
│  TM (Timer Counter)            Bits 8-0 (9-bit)         │
│  PU, PV (General Purpose Flipflops)  1-bit each         │
│  DISP (LCD On/Off Control)           1-bit              │
│                                                           │
└─────────────────────────────────────────────────────────┘
```

### Register Descriptions

| Register | Size | Description |
|----------|------|-------------|
| **P** | 16 bits | Program Counter - Points to next instruction |
| **S** | 16 bits | Stack Pointer - For subroutine calls and interrupts |
| **A** | 8 bits | Accumulator - Primary data register |
| **X, Y, U** | 16 bits each | General purpose data pointers/registers |
| **XL, YL, UL** | 8 bits each | Low bytes of X, Y, U registers |
| **XH, YH, UH** | 8 bits each | High bytes of X, Y, U registers |
| **T** | 8 bits | Status register containing flags (C, H, Z, V, IE) |
| **TM** | 9 bits | Timer counter (0 = stopped, non-zero = running) |
| **PU, PV** | 1 bit each | General purpose flipflops for program control |
| **DISP** | 1 bit | LCD backplate on/off control |

---

## Status Flags

### Status Register (T Register) Layout

```
┌─────────────────────────────────────────────┐
│    Bit 7   │ Bit 6  │ Bit 5 │ Bit 4-2 │ B0 │
├─────────────────────────────────────────────┤
│   IE       │   V    │   H   │  (res)  │ C  │
│            │        │       │         │    │
│ Interrupt  │Overflow│ Half- │Reserved │Carry
│ Enable     │ Flag   │ Carry │         │Flag
│            │        │ Flag  │         │
└─────────────────────────────────────────────┘

   Bit 7 (MSB) ← [Status Register T] → Bit 0 (LSB)

Additional Flags:
  Z = Zero Flag (derived from last operation result)
```

### Flag Descriptions

#### Carry Flag (C) - Bit 0
- **SET**: When there is a carry from MSB in ADD/ADC operations
- **SET**: When there is NO borrow from MSB in SUBTRACT operations
- **RESET**: When there is no carry in ADD/ADC operations
- **RESET**: When there is a borrow in SUBTRACT operations

#### Half-Carry Flag (H) - Bit 5
- **SET**: When there is a carry from bit 3 (digit-to-digit carry)
- **RESET**: When there is no carry from bit 3
- Used for BCD (Binary Coded Decimal) operations

#### Zero Flag (Z)
- **SET**: When operation result is zero (00H)
- **RESET**: When operation result is non-zero
- Reflects the state of arithmetic results

#### Overflow Flag (V) - Bit 6
- **SET/RESET**: Based on V = C6 ⊕ C7 (XOR of bit 6 and bit 7 carries)
- Used for signed arithmetic detection

#### Interrupt Enable Flag (IE) - Bit 7
- **SET (1)**: Maskable interrupts enabled (MI, Timer)
- **RESET (0)**: Maskable interrupts disabled
- NMI always causes interrupt regardless of IE state

---

## Pin Configuration

### 40-Pin DIP Package

```
                   ┌─────────────┐
                   │   LH5801    │
    XLO (Pin 63)   │             │
    XL1 (Pin 64)   │             │
    WAIT (Pin 65)  │ (TOP VIEW)  │
    IN7 (Pin 66)   │   40-PIN    │
    IN6 (Pin 67)   │    DIP      │
    IN5 (Pin 68)   │             │
    IN4 (Pin 69)   │             │
    IN3 (Pin 70)   │             │
    IN2 (Pin 71)   │             │
    IN1 (Pin 72)   │             │
    IN0 (Pin 73)   │             │
                   └─────────────┘

    ST  PRS  SAW ... etc.
    ├───────────────────┤
   57  56  55  54  53 ... 40  39
┌─────────────────────────────────────────┐
│  R/W (58)            D7 (38) │
│  P@ (59)             D6 (37) │
│  PV (60)             D5 (36) │
│  PU (61)             D4 (35) │
│  @OS (62)            D3 (34) │
│  XL0 (63)            D2 (33) │
│  XL1 (64)            D1 (32) │
│  WAIT (65)           D0 (31) │
│  IN7 (66)            ME0 (30)│
│  IN6 (67)            ME1 (29)│
│  IN5 (68)            OD (28) │
│  IN4 (69)            H0 (27) │
│  IN3 (70)            H1 (26) │
│  IN2 (71)            H2 (25) │
│  IN1 (72)            H3 (24) │
│  IN0 (73)            H4 (23) │
│  NC (74)             H5 (22) │
│  NC (75)             H6 (21) │
│  NC (76)             H7 (20) │
│                               │
│        Pin 1: VSS (GND)       │
│        Pin 2: VSS (GND)       │
│        Pin 8: VCC (+5V)       │
│        Pin 9: VDD (unused)    │
│       Pin 10-20: Address Bus  │
│       Pin 31-38: Data Bus     │
└─────────────────────────────────────────┘
```

### Pin Descriptions

| Pin | Name | I/O | Description |
|-----|------|-----|-------------|
| 1, 2 | VSS | - | Ground |
| 8 | VCC | - | +5V Power Supply |
| 9 | VDD | - | LCD Backplate (unused in PC-1500) |
| 10-27 | H0-H7 | O | LCD Backplate Signals (8 lines) |
| 28 | OD | I | Output Disable (high = no data output) |
| 29 | ME1 | O | Memory Enable 1 (64K-128K address space) |
| 30 | ME0 | O | Memory Enable 0 (0-64K address space) |
| 31-38 | D0-D7 | I/O | Data Bus (8 lines, bidirectional) |
| 39 | R/W | O | Read/Write (high = read, low = write) |
| 40 | @OS | O | Clock Output (system clock) |
| 45 | OPF | O | Operation Code Fetch signal |
| 46 | BAK | O | Bus Acknowledge |
| 47 | BRQ | I | Bus Request |
| 48-63 | AD0-AD15 | O | Address Bus (16 lines) |
| 64 | XL1 | I | Crystal oscillator output |
| 65 | XL0 | I | Crystal oscillator input |
| 61 | PU | O | General Purpose Output flipflop U |
| 60 | PV | O | General Purpose Output flipflop V |
| 59 | P@ | I | External Latch Clock (for output port) |
| 62 | RESET | I | System Reset input |
| 66-73 | IN0-IN7 | I | Input Port (8 bits with pullup) |
| 65 | WAIT | I | Memory Wait signal (for slow memory) |
| 68 | NMI | I | Non-Maskable Interrupt |
| 69 | MI | I | Maskable Interrupt |

---

## CPU Features

### Timer (9-bit)

The LH5801 contains a programmable 9-bit timer that can:
- **Generate periodic interrupts** when the timer overflows
- **Be controlled** by writing to the TM register (0 = stopped, non-zero = running)
- **Interrupt the CPU** when it overflows and IE flag is set

**Timer Operation:**
- When TM ≠ 0: Counter increments each clock cycle
- When TM overflows from 1FFH → 0: Timer interrupt is triggered
- When IE = 0: Timer interrupt is delayed until IE is set

### Interrupts (Three Types)

#### 1. Non-Maskable Interrupt (NMI)
- **Input Pin**: NMI
- **Priority**: Highest (always responds)
- **Vector Address**: FFFCH (high byte), FFFDH (low byte)
- **Behavior**: Responds immediately regardless of IE flag or current CPU state
- **Can interrupt**: Other interrupt routines

#### 2. Maskable Interrupt (MI)
- **Input Pin**: MI
- **Priority**: Medium
- **Vector Address**: FFF8H (high byte), FFF9H (low byte)
- **Behavior**: Only responds if IE flag is set
- **Can be masked**: By clearing IE flag

#### 3. Timer Interrupt
- **Source**: Internal 9-bit timer overflow
- **Priority**: Medium (same as MI)
- **Vector Address**: FFFAH (high byte), FFFBH (low byte)
- **Behavior**: Only responds if IE flag is set
- **Can be masked**: By clearing IE flag

**Interrupt Processing Sequence:**
```
Instruction Execution
        ↓
  Check for pending interrupts
        ↓
  ├─ NMI pending? → Execute NMI routine (highest priority)
  ├─ IE=1 AND MI pending? → Execute MI routine
  └─ IE=1 AND Timer interrupt? → Execute Timer routine
        ↓
Return to main program (RTI instruction)
```

### Reset Function

When RESET goes HIGH then LOW:
1. CPU resets all internal flags
2. Program Counter (P) is loaded from:
   - PH ← (FFFEH)
   - PL ← (FFFFH)
3. Instruction execution begins at the address in P

### Memory Access Control

The LH5801 supports:

**64K bytes with MEO:**
- Addresses 0000H-FFFFH
- Instruction fetch and stack operations always use MEO
- Default for P and S register operations

**128K bytes with MEO and MEI:**
- MEO accesses: 0000H-FFFFH
- MEI accesses: 10000H-1FFFFH
- Data operations can access both regions
- Instructions must remain in MEO region

**Wait States (WAIT Pin):**
- Pull WAIT low to insert wait cycles
- Allows interfacing with slow memory
- Controlled by external circuit or I/O port controller

---

## Instructions

### Instruction Set Summary (82 Instructions)

The LH5801 instruction set is organized into 9 categories:

#### 1. Arithmetic & Logical Operations (14 instructions)
```
ADC, ADI, DCA    - Add with/without carry, Decimal add
SBC, SBI, DCS    - Subtract with/without carry, Decimal subtract
ADR              - Add register
AND, ANI         - Logical AND
ORA              - Logical OR
ORI              - OR with Immediate
EOR, EAI         - Exclusive OR
INC, DEC         - Increment/Decrement
```

#### 2. Compare & Bit Test (4 instructions)
```
CPA, CPI         - Compare Accumulator
BIT, BII         - Bit test
```

#### 3. Data Transfer (9 instructions)
```
LDA              - Load Accumulator
LDE, LIN         - Load and modify pointer
LDI              - Load Immediate
LDX              - Load X register
STA              - Store Accumulator
SDE, SIN         - Store and modify pointer
STX              - Store X register
PSH, POP         - Stack push/pop
```

#### 4. Block Operations (2 instructions)
```
TIN              - Transfer and Increment
CIN              - Compare and Increment
```

#### 5. Rotate & Shift (8 instructions)
```
ROL, ROR         - Rotate through Carry
SHL, SHR         - Shift left/right
DRL, DRR         - Digit (4-bit) rotate
AEX              - Exchange nibbles in Accumulator
```

#### 6. CPU Control (7 instructions)
```
SEC, REC         - Set/Reset Carry
CDV              - Clear Divider
ATP              - Accumulator to Port
OFF              - Power Off
ATT, TTA         - Accumulator ↔ T register transfer
```

#### 7. Jump Instructions (9 instructions)
```
JPA, JPZ, JPC, JPV, JPH - Conditional jumps
JNZ, JNC, JNV, JNH       - Conditional jumps (negated)
JP               - Unconditional jump
```

#### 8. Subroutine Jump (28 vector jumps)
```
VJ00-VJ27        - Vector jumps (28 single-byte jump instructions)
```

#### 9. Return Instructions (2 instructions)
```
RTS              - Return from Subroutine
RTI              - Return from Interrupt
```

### Memory Addressing Modes

The LH5801 supports several addressing modes:

| Mode | Syntax | Description |
|------|--------|-------------|
| Implicit | ADC XL | Operand is implied (register) |
| Register | LDA (Rreg) | Operand is in memory at (Rreg) address |
| Immediate | LDI A, 2AH | Operand is immediate data in instruction |
| Extended | LDA (ab) | Operand is in memory at address (ab) |
| Indexed | LDA (Xreg) | Address in X/Y/U register |

---

## Timing & Signals

### Clock Specification

```
        External Crystal             Internal Timing
        
        2.6 MHz ──┐
                  ├─→ [÷2 Divider] ──→ 1.3 MHz Φ
                  
        ┌──────────────────────────────────┐
        │  Machine Cycle (2 Clock Periods) │
        │                                  │
        │  ┌─────────┬─────────┐          │
        │  │   Φ1   │   Φ2   │          │
        │  ├─────────┼─────────┤          │
        │  │ 768 ns  │ 768 ns  │ = 1536 ns
        │  └─────────┴─────────┘          │
        └──────────────────────────────────┘
```

### Instruction Execution Timing

Execution times are specified in machine cycles:

| Instruction Group | Cycles | Example |
|-------------------|--------|---------|
| Arithmetic (8-bit) | 1-2 | ADC XL = 1 cycle |
| Register Transfer | 1 | LDA XL = 1 cycle |
| Memory Read (MEO) | 2-3 | LDA (Xreg) = 2-3 cycles |
| Memory Write | 2-3 | STA (Xreg) = 2-3 cycles |
| Block Transfer | 2-3 per byte | TIN = 2 cycles |
| Rotate/Shift | 1 | ROL = 1 cycle |
| Jump (if taken) | 2 | JPA addr = 2 cycles |
| Jump (if not taken) | 1 | JPA addr = 1 cycle |
| Subroutine Jump | 1-2 | VJ00 = 1 cycle |

### Memory Read/Write Cycle Waveforms

```
              Clock @OS
                │
                ├─┐   ┌─┐   ┌─┐   ┌─┐
                │ │   │ │   │ │   │ │
           ─────┘ └───┘ └───┘ └───┘ └─
           
           Memory Read Cycle:
           ┌─────────────────────────────┐
           │  Cycle 1  │  Cycle 2       │
           ├───────────┼─────────────────┤
         ┌─────────────────┐
    ADR  │      Valid      │  ─────────
         └─────────────────┘
         
         ┌──────────────────────────┐
    MEO  │       Valid              │  ────
         └──────────────────────────┘
         
    R/W  │  HIGH (Read) ────────────────
         │
         ┌────────────────────────┐
    DO   │  High-Z     Data Valid │
    ~D7  └────────────────────────┘
           └─────────────────────┘
             Setup time

           Memory Write Cycle:
           ┌─────────────────────────────┐
           │  Cycle 1  │  Cycle 2       │
           ├───────────┼─────────────────┤
         ┌─────────────────┐
    ADR  │      Valid      │  ─────────
         └─────────────────┘
         
         ┌──────────────────────────┐
    MEO  │       Valid              │  ────
         └──────────────────────────┘
         
    R/W  │  LOW (Write) ──────────────
         │
         ┌────────────────────────┐
    DO   │  Data Valid            │
    ~D7  └────────────────────────┘
           └─────────────────────┘
             Hold time
```

### Interrupt Timing

```
                    NMI Request
                         │
    Instruction       Instruction
    Execution      Recognition
         │               │
    ─────────────────────┬────────────────────
         │        ┌──────┤
         │        │ Synchronizing
         │        │ Pulse (1-2 cycles)
         │        │
         ▼        ▼
    ┌──────────────────────────────────┐
    │  Interrupt Handler Execution     │
    │  (2-3 cycles for NMI setup)      │
    └──────────────────────────────────┘
         │
         ▼
    (FFF C/D)→P → Start interrupt routine
```

---

## Interrupt System

### Interrupt Vector Addresses

| Interrupt Type | Vector Address | Start Address |
|---|---|---|
| Non-Maskable (NMI) | FFFCH, FFFDH | (FFFCH), (FFFDH) |
| Maskable (MI) | FFF8H, FFF9H | (FFF8H), (FFF9H) |
| Timer | FFFAH, FFFBH | (FFFAH), (FFFBH) |
| Reset | FFFEH, FFFFH | (FFFEH), (FFFFH) |

### Stack Frame During Interrupt

```
Before Interrupt:      After Interrupt:
                       
S = 1005H              S = 1002H
                       
1005H: [?]             1005H: [PH] (old)
1004H: [?]             1004H: [PL] (old)
1003H: [?]   ──────→   1003H: [PV] (old S high)
1002H: [?]             1002H: [IE|IRx|reserved|C]
                       
                       Interrupt handler gets:
                       Stack ready for nested calls
                       Status flags preserved
                       Return via RTI restores both P and T
```

---

## Electrical Characteristics

### Absolute Maximum Ratings

| Parameter | Min | Max | Unit |
|-----------|-----|-----|------|
| Supply Voltage (VCC) | -0.3 | +7.0 | V |
| Input Voltage | -0.3 | VCC+0.3 | V |
| Output Voltage | -0.3 | VCC+0.3 | V |
| Operating Temperature | 0 | 70 | °C |
| Storage Temperature | -20 | +85 | °C |
| Power Dissipation | - | 500 | mW |

### DC Electrical Characteristics (VCC = 5V, VSS = 0V, T = 25°C)

| Parameter | Symbol | Min | Typ | Max | Unit |
|-----------|--------|-----|-----|-----|------|
| Input High Voltage | VIH | 3.5 | - | VCC | V |
| Input Low Voltage | VIL | -0.3 | - | 1.5 | V |
| Output High Voltage | VOH | 2.4 | - | VCC | V |
| Output Low Voltage | VOL | 0 | - | 0.4 | V |
| Input Current | IIN | -1 | - | +1 | µA |
| Output Current | IOUT | - | - | ±5 | mA |
| Standby Current | IBB | - | 1 | 10 | µA |
| Quiescent Current | IQ | - | 2 | 20 | mA |
| Operating Current | IOp | - | 30 | 50 | mA |

### Clock Specifications

| Parameter | Value | Unit |
|-----------|-------|------|
| Crystal Frequency | 2.6 | MHz |
| Internal Clock Frequency (÷2) | 1.3 | MHz |
| Machine Cycle Period | 1536 | ns |
| Clock Rise/Fall Time | < 20 | ns |
| Clock Duty Cycle | 50 | % |

### Memory Access Timing

| Parameter | Value | Unit |
|-----------|-------|------|
| Address Setup Time | 200 | ns |
| Address Hold Time | 100 | ns |
| Data Setup Time (read) | 200 | ns |
| Data Hold Time (read) | 100 | ns |
| Write Pulse Width | 768 | ns |
| Data Hold Time (write) | 100 | ns |

---

## Memory Configuration

### Address Space Mapping

```
ME0 Region (0000H - FFFFH):
┌────────────────────────────┐
│  64K Bytes                 │
│  Program Code              │
│  Data (ROM/RAM)            │
│  Stack (LIFO)              │
│  Vector Table (top)        │
│  ├─ Reset: FFFEH, FFFFH   │
│  ├─ NMI:   FFFCH, FFFDH   │
│  ├─ MI:    FFF8H, FFF9H   │
│  └─ Timer: FFFAH, FFFBH   │
└────────────────────────────┘

ME1 Region (10000H - 1FFFFH):  [Optional with MEI]
┌────────────────────────────┐
│  64K Bytes                 │
│  Extended Data/Code        │
│  (Accessed via X/Y/U regs) │
└────────────────────────────┘
```

---

## Instruction Mnemonics Reference

### Category Index

**Arithmetic & Logic:**
- ADC, ADI, AEX, AND, ANI, DCA, DCS, DEC, EAI, EOR, INC, ORA, ORI, SBC, SBI

**Data Transfer:**
- ATT, LDA, LDE, LDI, LDX, LIN, POP, PSH, SDE, SIN, STA, STX, TTA

**Block Operations:**
- CIN, TIN

**Rotation & Shift:**
- DRL, DRR, ROL, ROR, SHL, SHR

**CPU Control:**
- ATP, CDV, OFF, REC, SEC

**Conditional Jumps:**
- JNC, JNH, JNV, JNZ, JPA, JPC, JPH, JPV, JPZ

**Subroutine Jumps:**
- VJ00 through VJ27 (28 vector jumps)

**Unconditioned Jumps & Returns:**
- JP, RTS, RTI

---

## PC-1500 System Integration

### Typical System Configuration

The LH5801 is used in the Sharp PC-1500 pocket computer with:

- **LH5811 I/O Port Controller**: Handles serial communication, parallel ports, and wait state generation
- **RAM**: 8K bytes typical
- **ROM**: 32K bytes typical
- **LCD Controller**: Integrated into main board
- **Peripheral ICs**: CE-150 (cartridge), CE-158/159 (expansion)

### Key System Signals

```
LH5801 CPU
    ├─ ADO~AD15  ──→ Address Bus (to memory/peripherals)
    ├─ DO~D7     ←→ Data Bus (to memory/peripherals)
    ├─ R/W       ──→ Read/Write control
    ├─ ME0, ME1  ──→ Memory Enable (chip selects)
    ├─ @OS       ──→ Clock output
    ├─ WAIT      ←── Wait signal (from peripherals)
    ├─ NMI       ←── Non-maskable interrupt
    ├─ MI        ←── Maskable interrupt
    └─ RESET     ←── System reset
```

---

## Notes

1. **All timings are approximate** and subject to process variations
2. **Memory access patterns** depend on external circuitry design
3. **Interrupt vectors** point to ROM locations in the PC-1500
4. **Power-down via OFF instruction** retains BF flipflop state for memory backup
5. **WAIT function** enables use of slow (> 1.3 MHz) memory

---

**Document Version:** 1.0  
**Based on:** Sharp PC-1500 Technical Reference Manual  
**CPU:** LH5801 Microprocessor  
**Last Updated:** 2026-11-10
