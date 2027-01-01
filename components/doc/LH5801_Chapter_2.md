# Chapter 2: LH5801 Microprocessor

## 2-1. Outline of LH5801

The LH5801 Microprocessor is a CMOS static 8-bit microprocessor that features low power dissipation performance inherent to CMOS LSI and large capacity data processing. Not only that, it enables to configure a variety of systems with a few additional chips because such as the LCD backplate signal generator, input port, external latch clock, and timer are built in the LH5801.

### Features of the LH5801

- **8-bit parallel data processing**
- **Direct accessing of 128K bytes**
- **6-byte general purpose register** in addition to the accumulator, allows to comprise three pairs of 2-byte data pointers
- **9-bit timer capability**
- **Three kinds of interrupts:**
  - Non-maskable interrupt
  - Maskable interrupt
  - Timer interrupt
- **82 instruction set**
- **WAIT function** (memory access control possible)
- **Input port** (8-bit) with external latch clock
- **Memory backup function** (BFI, BFO)
- **LCD backplate signal control**
- **External crystal connection** for clock generation
- **28-kind single-step vector subroutine jumps** reducing program steps

---

## 2-2. Internal Structure

### 2-2-1. Block Diagram

```
                        LH5801 Microprocessor Block Diagram

    ┌────────────────────────────────────────────────────────────────────┐
    │                                                                    │
    │  Crystal Input                                                    │
    │  (XL0, XL1)                                                      │
    │      │                                                            │
    │      └──→ ┌──────────────────┐                                   │
    │           │   Oscillator     │                                   │
    │           └────────┬─────────┘                                   │
    │                    │                                              │
    │                    ├──→ @OS (Clock Output)                       │
    │                    │                                              │
    │           ┌────────┴─────────┐                                   │
    │           │  Clock Divider   │  (÷2)                             │
    │           │     φH, φ2       │                                   │
    │           └────────┬─────────┘                                   │
    │                    │                                              │
    │    ┌───────────────┴───────────────┐                             │
    │    │                               │                             │
    │    ▼                               ▼                             │
    │ ┌────────────────┐         ┌──────────────────┐                 │
    │ │ Address Buffer │         │ Instruction      │                 │
    │ │ (16-bit)       │         │ Decoder & Control│                 │
    │ └────────────────┘         └──────────────────┘                 │
    │    │                               │                             │
    │    ├─→ ADO~AD15 (Address Bus)     │                             │
    │    │                               │                             │
    │    │                 ┌─────────────┘                             │
    │    │                 │                                           │
    │    │    ┌────────────┴──────────┐                               │
    │    │    │   Internal Data Bus   │                               │
    │    │    └────────────┬──────────┘                               │
    │    │                 │                                           │
    │    │    ┌────────────┴──────────────┐                           │
    │    │    ▼                           ▼                           │
    │    │ ┌──────────────────┐    ┌──────────────────┐              │
    │    │ │      ALU         │    │   Registers      │              │
    │    │ │                  │    │ (P, S, A, X, Y, U│              │
    │    │ └──────────────────┘    │ T, TM, PU, PV)   │              │
    │    │          │               └──────────────────┘              │
    │    │          └──────────────────────┬──────────┐               │
    │    │                                 │          │               │
    │    └─────────────────────────────────┴──────────┼──→ DO~D7     │
    │                                                  │   (Data Bus) │
    │                                                  │              │
    │    Interrupt Control ────────→ ┌─────────────┐  │              │
    │    (NMI, MI, Timer)            │   Status Reg│  │              │
    │                                │   (Flags)   │  │              │
    │                                └─────────────┘  │              │
    │                                                  │              │
    │    ┌──────────────────────────────────────┐    │              │
    │    │  9-bit Timer                         │    │              │
    │    │  LCD Backplate Signal Generator      │──┐ │              │
    │    │  (HO~H7 outputs)                     │  │ │              │
    │    └──────────────────────────────────────┘  │ │              │
    │                                               │ │              │
    │                                               └─┼──→ HO~H7     │
    │                                                 │   (LCD sigs)  │
    │                                                 │              │
    │    Interrupt Inputs: ─→ NMI, MI                │              │
    │    Control Inputs: ──→ RESET, WAIT             │              │
    │    General Purpose: ──→ PU, PV (flipflops)     │              │
    │    Port Control: ────→ P@, INO~IN7, OPF       │              │
    │                        BAK, BRQ, ME0/ME1, R/W, OD            │
    │                                                │              │
    └────────────────────────────────────────────────┴──────────────┘
```

### 2-2-2. Internal Registers

| Symbol | Name | Bit Size | Description |
|--------|------|----------|-------------|
| **P** | Program Counter | 16 | Indicates the address next to the address the CPU is now executing. Incremented by 1 when the next instruction is fetched. |
| **PH** | Program Counter High | 8 | High byte of P (bits 15-8) |
| **PL** | Program Counter Low | 8 | Low byte of P (bits 7-0) |
| **S** | Stack Pointer | 16 | Points to the next free stack location. The stack grows downward: a push writes at S then decrements S; a pop increments S then reads at S. Used for PSH/POP, subroutine calls and interrupt handling. |
| **SH** | Stack Pointer High | 8 | High byte of S (bits 15-8) |
| **SL** | Stack Pointer Low | 8 | Low byte of S (bits 7-0) |
| **A** | Accumulator | 8 | Used for retention of operational results or for data transfer with external memory. Primary working register. |
| **X** | Data Pointer Register 1 | 16 | General purpose data pointer or register. Can be split into XH (high) and XL (low). |
| **XH** | X Register High | 8 | High byte of X (bits 15-8) |
| **XL** | X Register Low | 8 | Low byte of X (bits 7-0) |
| **Y** | Data Pointer Register 2 | 16 | General purpose data pointer or register. Can be split into YH (high) and YL (low). |
| **YH** | Y Register High | 8 | High byte of Y (bits 15-8) |
| **YL** | Y Register Low | 8 | Low byte of Y (bits 7-0) |
| **U** | Data Pointer Register 3 | 16 | General purpose data pointer or register. Can be split into UH (high) and UL (low). |
| **UH** | U Register High | 8 | High byte of U (bits 15-8) |
| **UL** | U Register Low | 8 | Low byte of U (bits 7-0) |
| **T** | Status Register | 8 | Contains status flags: C (bit 0), IE (bit 1), Z (bit 2), V (bit 3), H (bit 4). Bits 7-5 hardwired to 0. |
| **TM** | Timer Counter | 9 | 9-bit polynomial counter, loaded by AM0/AM1. When 000H is set, the counter stops. When anything else is set, it counts. When TM reaches 1FFH (all ones) with IE set, the CPU executes the timer interrupt. See 2-3-1. |
| **PU** | General Purpose Flipflop U | 1 | Can be set/reset via CPU instructions for program control. |
| **PV** | General Purpose Flipflop V | 1 | Can be set/reset via CPU instructions for program control. |
| **DISP** | LCD On/Off Control | 1 | Controls LCD display backplate signal on/off. |

**Internal Register Structure Diagram:**

```
                    LH5801 Register File

16-bit Registers (with 8-bit high/low access):

Program Counter (P):        Stack Pointer (S):
┌──────────────┬──────────┐ ┌──────────────┬──────────┐
│ PH (15-8)    │ PL (7-0) │ │ SH (15-8)    │ SL (7-0) │
└──────────────┴──────────┘ └──────────────┴──────────┘
   "upper"        "lower"      "upper"        "lower"

Data Pointer X:             Data Pointer Y:
┌──────────────┬──────────┐ ┌──────────────┬──────────┐
│ XH (15-8)    │ XL (7-0) │ │ YH (15-8)    │ YL (7-0) │
└──────────────┴──────────┘ └──────────────┴──────────┘
   General Purpose Register    General Purpose Register

Data Pointer U:             Status Register (T):
┌──────────────┬──────────┐ ┌─────────────────────────┐
│ UH (15-8)    │ UL (7-0) │ │ 0|0|0|H|V|Z|IE|C (7-0)  │
└──────────────┴──────────┘ │ 7|6|5|4|3|2| 1| 0        │
   General Purpose Register  └─────────────────────────┘
                               Flags & Control

8-bit Registers:

Accumulator (A):            Timer Counter (TM):
┌─────────────────────┐    ┌──────────────────┐
│ A (7-0) 8-bit       │    │ TM (8-0) 9-bit   │
└─────────────────────┘    │ loaded by AM0/AM1│
   ALU Results & I/O       └──────────────────┘
   Primary Working Reg      Polynomial Counter

Control Flipflops (1-bit each):

PU Flipflop                 PV Flipflop
┌─────┐                    ┌─────┐
│  0  │ or 1              │  0  │ or 1
└─────┘                    └─────┘
Set/Reset via SPU/RPU       Set/Reset via SPV/RPV

DISP Control
┌─────┐
│  0  │ LCD off (via RDP)
│  1  │ LCD on (via SDP)
└─────┘
```

### 2-2-3. Status Flags

The status register (T) is an 8-bit register containing five operational status flags that reflect the results of arithmetic and logical operations. Five flags are active, three bits are hardwired to 0:

```
Status Register T Layout (Bits 7-0):

   Bit Position: 7   6   5   4   3   2   1   0
   Flag Name:   0   0   0   H   V   Z  IE   C
   
   ┌───────┬───────┬───────┬───────┬───────┬───────┬───────┬───────┐
   │   7   │   6   │   5   │   4   │   3   │   2   │   1   │   0   │
   ├───────┼───────┼───────┼───────┼───────┼───────┼───────┼───────┤
   │   0   │   0   │   0   │   H   │   V   │   Z   │  IE   │   C   │
   │(hard) │(hard) │(hard) │(H-Cy) │(Ovflow│(Zero) │(IntEn)│(Carry)│
   └───────┴───────┴───────┴───────┴───────┴───────┴───────┴───────┘
   
   Hardwired: Bits 7-5 are always 0
   Active Flags: C, IE, Z, V, H (bits 0-4)
```

**Flag Descriptions:**

#### Carry Flag (C) - Bit 0
- **ADD/ADC**: SET if carry from bit 7; RESET if no carry
- **SUBTRACT/SBC**: SET if no borrow from bit 7; RESET if borrow
- **Rotate/Shift**: Holds output bit from rotation/shift operations
- Used for multi-byte arithmetic and carry propagation

#### Half-Carry Flag (H) - Bit 4  
- **SET**: When carry generated from bit 3 (digit-to-digit carry)
- **RESET**: When no carry from bit 3
- **Used for**: BCD (Binary Coded Decimal) arithmetic
- Reflects carry between lower and upper nibbles

#### Zero Flag (Z) - Bit 2
- **SET**: When operation result is 00H
- **RESET**: When operation result is non-zero
- Reflects the state of arithmetic results
- Used for conditional branching

#### Overflow Flag (V) - Bit 3
- **Formula**: V = C6 ⊕ C7
  - C6 = carry from bit 6 into bit 7 (result of operations on bits 0-6)
  - C7 = carry from bit 7 (result of operations on bit 7, same as C flag)
  - ⊕ = XOR operation
- **Single-byte data representation**: B7 B6 B5 B4 B3 B2 B1 B0
  - When C6 and C7 differ, overflow occurred in signed arithmetic
  - When C6 = C7, result is valid for signed numbers
- **Purpose**: Indicates signed arithmetic overflow (for 2's complement operations)
- **Set when**: Carry into bit 7 differs from carry out of bit 7
  - Means: sign bit was affected by arithmetic overflow
  - Indicates: signed result exceeds range (−128 to +127 for 8-bit)
- **Used for**: Signed arithmetic operations to detect overflow in 2's complement calculations

#### Interrupt Enable Flag (IE) - Bit 1
- **SET (1)**: Maskable interrupts enabled (MI, Timer)
- **RESET (0)**: Maskable interrupts disabled (masked)
- **NMI**: Always responds regardless of IE state
- Set by `SIE`, reset by `RIE` and by the interrupt entry; also written by `ATT` and restored by `RTI`

### 2-2-4. CPU Pin Description

#### 76-Pin DIP Package

The LH5801 is a 76-pin DIP package. Pin layout (top view):

```
                         LH5801 (76-pin DIP)

Top (39-57, right to left): AD0 AD1 AD2 AD3 AD4 AD5 AD6 AD7 GND AD8 AD9 AD10 AD11 AD12 AD13 AD14 AD15 NC  NC
Pin#:                      39  40  41  42  43  44  45  46  47  48  49   50   51   52   53   54   55   56  57
                         ┌─────────────────────────────────────────────────────────────────────────┐
                         │                                                                         │
Left (58-76, T→B):       │  58-R/W        58                                                  38  │ Right (20-38, B→T):
 58: R/W                 │  59-P@         59                                                  37  │  20: H7
 59: P@                  │  60-PV         60                                                  36  │  21: H6
 60: PV                  │  61-PU         61                                                  35  │  22: H5
 61: PU                  │  62-@OS        62                                                  34  │  23: H4
 62: @OS                 │  63-XL0        63                                                  33  │  24: H3
 63: XL0                 │  64-XL1        64                                                  32  │  25: H2
 64: XL1                 │  65-WAIT       65                                                  31  │  26: H1
 65: WAIT                │  66-IN7        66                                                  30  │  27: H0
 66: IN7                 │  67-IN6        67                                                  29  │  28: OD
 67: IN6                 │  68-IN5        68                                                  28  │  29: ME1
 68: IN5                 │  69-IN4        69                                                  27  │  30: ME0
 69: IN4                 │  70-IN3        70                                                  26  │  31: D0
 70: IN3                 │  71-IN2        71                                                  25  │  32: D1
 71: IN2                 │  72-IN1        72                                                  24  │  33: D2
 72: IN1                 │  73-IN0        73                                                  23  │  34: D3
 73: IN0                 │  74-NC         74                                                  22  │  35: D4
 74: NC                  │  75-NC         75                                                  21  │  36: D5
 75: NC                  │  76-NC         76                                                  20  │  37: D6
 76: NC                  │                                                                         │  38: D7
                         │  1-RESET       1   2   3   4   5   6   7   8   9  10  11  12  13  14  15  16  17  18  19 │
                         └─────────────────────────────────────────────────────────────────────────┘
Bottom (1-19, left to right): RESET NC  BRQ BFI VGG BFO OPF BAK VCC VGG VM VDIS VA  VB  NMI MI HIN HA  DIS
```

| Pin | Name | I/O | Type | Description |
|-----|------|-----|------|-------------|
| 1 | RESET | In | TTL | Reset Signal: HIGH resets the CPU (IE, IR0-IR2, PU, PV reset; PH ← (FFFEH), PL ← (FFFFH)); program execution starts when it returns from HIGH to LOW |
| 2 | NC | — | — | No Connection |
| 3 | BRQ | In | TTL | Bus Request: HIGH signal from external device requests control of address/data bus; CPU responds with BAK signal |
| 4 | BFI | I/O | Analog | Battery Backup Input: HIGH sets BF flipflop; triggers backup power control for memory retention during power loss |
| 5 | VGG | — | Power | Ground (0V) |
| 6 | BFO | I/O | Analog | Battery Backup Output: LOW when BF flipflop SET (backup active); HIGH when RESET; controlled by OFF instruction or BFI input |
| 7 | OPF | Out | TTL | Operation Code Fetch: Asserts (LOW) only when CPU fetches operation code (instruction); does NOT assert during address/immediate data fetch |
| 8 | BAK | Out | TTL | Bus Acknowledge: HIGH in response to BRQ; when HIGH, CPU releases address bus (AD0~AD15), data bus (D0~D7), and control lines (ME0, ME1, R/W, OD) to high-impedance |
| 9 | VCC | — | Power | Supply (+5V) |
| 10 | VGG | — | Power | Ground (0V) |
| 11 | VM | — | Power | Memory Supply Voltage |
| 12 | VDIS | — | Power | Display Supply Voltage |
| 13 | VA | — | Power | Supply A |
| 14 | VB | — | Power | Supply B |
| 15 | NMI | In | TTL | Non-Maskable Interrupt: a low → high transition sets flipflop IR0 and requests the interrupt; CPU unconditionally responds and executes handler at addresses FFFCH (high) / FFFDH (low) |
| 16 | MI | In | TTL | Maskable Interrupt: HIGH requests interrupt when IE=1; CPU executes handler at addresses FFF8H (high) / FFF9H (low) |
| 17 | HIN | In | TTL | LCD Drive Input |
| 18 | HA | Out | TTL | LCD Header A |
| 19 | DIS | Out | TTL | Display/Disable Signal |
| 20 | H7 | Out | TTL | LCD Backplate Drive Signal 7 |
| 21 | H6 | Out | TTL | LCD Backplate Drive Signal 6 |
| 22 | H5 | Out | TTL | LCD Backplate Drive Signal 5 |
| 23 | H4 | Out | TTL | LCD Backplate Drive Signal 4 |
| 24 | H3 | Out | TTL | LCD Backplate Drive Signal 3 |
| 25 | H2 | Out | TTL | LCD Backplate Drive Signal 2 |
| 26 | H1 | Out | TTL | LCD Backplate Drive Signal 1 |
| 27 | H0 | Out | TTL | LCD Backplate Drive Signal 0 |
| 28 | OD | In | TTL | Output Disable: HIGH prohibits CPU data output to external devices; used during memory write cycles |
| 29 | ME1 | Out | TTL | Memory Enable 1: Controls 64K memory area (10000H–1FFFFH); for data access only (not instruction/stack) |
| 30 | ME0 | Out | TTL | Memory Enable 0: Controls 64K memory area (0000H–FFFFH); used for instruction fetch and stack operations |
| 31 | D0 | I/O | 3-State | Bidirectional Data Bus Bit 0: Transfers data to/from external memory; goes high-impedance with BRQ |
| 32 | D1 | I/O | 3-State | Bidirectional Data Bus Bit 1: Transfers data to/from external memory; goes high-impedance with BRQ |
| 33 | D2 | I/O | 3-State | Bidirectional Data Bus Bit 2: Transfers data to/from external memory; goes high-impedance with BRQ |
| 34 | D3 | I/O | 3-State | Bidirectional Data Bus Bit 3: Transfers data to/from external memory; goes high-impedance with BRQ |
| 35 | D4 | I/O | 3-State | Bidirectional Data Bus Bit 4: Transfers data to/from external memory; goes high-impedance with BRQ |
| 36 | D5 | I/O | 3-State | Bidirectional Data Bus Bit 5: Transfers data to/from external memory; goes high-impedance with BRQ |
| 37 | D6 | I/O | 3-State | Bidirectional Data Bus Bit 6: Transfers data to/from external memory; goes high-impedance with BRQ |
| 38 | D7 | I/O | 3-State | Bidirectional Data Bus Bit 7: Transfers data to/from external memory; goes high-impedance with BRQ |
| 39 | AD0 | Out | 3-State | Address Bus Bit 0: 3-state output; goes high-impedance when BRQ asserted or OD=HIGH |
| 40 | AD1 | Out | 3-State | Address Bus Bit 1: 3-state output; supports 16-bit addressing (64K base + 64K extended with ME1) |
| 41 | AD2 | Out | 3-State | Address Bus Bit 2: 3-state output; goes high-impedance on BRQ or OD=HIGH |
| 42 | AD3 | Out | 3-State | Address Bus Bit 3 |
| 43 | AD4 | Out | 3-State | Address Bus Bit 4 |
| 44 | AD5 | Out | 3-State | Address Bus Bit 5 |
| 45 | AD6 | Out | 3-State | Address Bus Bit 6 |
| 46 | AD7 | Out | 3-State | Address Bus Bit 7 |
| 47 | GND | — | Power | Ground (0V) |
| 48 | AD8 | Out | 3-State | Address Bus Bit 8: Extends addressing to 128K bytes (64K from MEO + 64K from ME1) |
| 49 | VGG | — | Power | Ground (0V) |
| 50 | AD9 | Out | 3-State | Address Bus Bit 9 |
| 51 | AD10 | Out | 3-State | Address Bus Bit 10 |
| 52 | AD11 | Out | 3-State | Address Bus Bit 11 |
| 53 | AD12 | Out | 3-State | Address Bus Bit 12 |
| 54 | AD13 | Out | 3-State | Address Bus Bit 13 |
| 55 | AD14 | Out | 3-State | Address Bus Bit 14 |
| 56 | AD15 | Out | 3-State | Address Bus Bit 15: High bit of address; all address pins go high-impedance with BRQ |
| 57 | NC | — | — | No Connection |
| 58 | R/W | Out | TTL | Read/Write Control: HIGH=Read (address valid, data input on D0~D7); LOW=Write (address valid, data output on D0~D7) |
| 59 | P@ | In | TTL | External Latch Clock: HIGH level latches accumulator contents to data bus (D0~D7) for external output port capture |
| 60 | PV | Out | TTL | General Purpose Flipflop V: Set/reset via CPU instructions SPV/RPV; used for program control logic |
| 61 | PU | Out | TTL | General Purpose Flipflop U: Set/reset via CPU instructions SPU/RPU; used for program control logic |
| 62 | @OS | Out | TTL | Clock Output: System clock phase output (1.3 MHz when 2.6 MHz crystal connected); can drive external circuits |
| 63 | XL0 | In | Crystal | External Crystal Input: Connect 2.6 MHz crystal oscillator here; clock divided by 2 inside CPU for 1.3 MHz operation |
| 64 | XL1 | Out | Crystal | External Crystal Output: Connects to crystal oscillator feedback; with XL0 forms oscillator circuit for 2.6 MHz clock |
| 65 | WAIT | In | TTL | Wait Control: HIGH halts CPU clock (WA flipflop samples at falling edge of @OS); LOW resumes operation; for slow memory interface |
| 66 | IN7 | In | TTL | Input Port Bit 7: 8-bit input port with internal pullup resistors; read via ITA instruction into accumulator |
| 67 | IN6 | In | TTL | Input Port Bit 6: 8-bit input port with internal pullup resistors; pulled HIGH when not connected |
| 68 | IN5 | In | TTL | Input Port Bit 5: 8-bit input port with internal pullup resistors |
| 69 | IN4 | In | TTL | Input Port Bit 4: 8-bit input port with internal pullup resistors |
| 70 | IN3 | In | TTL | Input Port Bit 3: 8-bit input port with internal pullup resistors |
| 71 | IN2 | In | TTL | Input Port Bit 2: 8-bit input port with internal pullup resistors |
| 72 | IN1 | In | TTL | Input Port Bit 1: 8-bit input port with internal pullup resistors |
| 73 | IN0 | In | TTL | Input Port Bit 0: 8-bit input port with internal pullup resistors; accumulator loaded via ITA instruction |
| 74 | NC | — | — | No Connection |
| 75 | NC | — | — | No Connection |
| 76 | NC | — | — | No Connection |

---

## 2-3. FUNCTIONS

### 2-3-1. Timer

The timer is a 9-bit polynomial counter (register TM). It does not count in binary:
each step moves it to the next value of a fixed 511-state sequence, listed in the
"Polynomial Counter" table below.

**Timer Control:**
- **Loading**: the counter value is set by the `AM0` or `AM1` instruction. Both copy A into
  TM bits 7-0; `AM0` sets bit 8 to 0 and `AM1` sets bit 8 to 1. There is no instruction that reads TM.
- **Running**: the timer operates continuously at all times.
- **Interrupt request**: when the counter value reaches 1FFH, the timer issues an interrupt
  request to the CPU. If the IE flag is active at that point, the CPU jumps to the timer
  interrupt routine, whose address is held at FFFAH (high byte) and FFFBH (low byte).
- **Not used**: the timer has to be set to 000H when it is not used. 000H is the one value
  outside the 511-state sequence; the counter stays there and never reaches 1FFH.

**Timer Clock:**

The timer counts in synchronization with the clock φF: each cycle of φF advances the
counter one step.

```
Crystal ──→ Oscillator ──→ 1/2 ──→ Divider ──→ φF ──→ Timer (TM)
```

| Crystal | φF | One timer step | Longest interval (511 steps) |
|---------|----|----------------|------------------------------|
| 4 MHz (manual's example) | 31.25 kHz | 32 µs | 16.352 ms |
| 2.6 MHz (PC-1500, calculated) | 20.3125 kHz | ≈ 49.23 µs | ≈ 25.16 ms |

The manual gives only the 4 MHz figures. They correspond to φF = crystal frequency / 128;
the 2.6 MHz row is calculated with the same ratio.

**Setting a Delay:**

The count number in the table is the number of φF cycles left before the counter reaches
1FFH. To get an interrupt request after N cycles, load the counter data listed for count
number N: put its low 8 bits in A and use `AM0` if its bit 8 is 0, `AM1` if it is 1.

```
Example: interrupt request after 100 cycles of φF
  Count number 100 → counter data 1DDH
  LDI A, DDH
  AM1              (TM ← 1DDH)

Example: stop the timer
  LDI A, 00H
  AM0              (TM ← 000H)
```

Count numbers 511 and 0 are both 1FFH: left running, the counter comes back to 1FFH
every 511 cycles of φF.

**Timer Operation Sequence:**

```
AM0 / AM1: load TM with the data for count number N
         │
         ▼
Each cycle of φF: TM steps to the next
value of the polynomial sequence
         │
         ├─→ TM ≠ 1FFH ──→ continue
         │
         └─→ TM = 1FFH ──→ interrupt request to the CPU
                             │
                    ┌────────┴────────┐
                  IE=1               IE=0
                    │                 │
                    ▼                 ▼
            Push T, PL, PH        Ignored while IE = 0
                                  (IR1 stays set, see 2-3-2)
            Load P from FFFAH, FFFBH
```

**"Polynomial Counter" Table:**

Each entry is `count number:counter data` (hexadecimal). The sequence runs from count
number 511 down to 0. Each step shifts TM one bit to the right and puts
(bit 0 XOR bit 4) into bit 8; this rule is deduced from the manual's table, which gives
only the values.

```
511:1FF  510:0FF  509:07F  508:03F  507:01F  506:00F  505:107  504:183
503:1C1  502:1E0  501:0F0  500:178  499:1BC  498:1DE  497:1EF  496:1F7
495:0FB  494:07D  493:03E  492:11F  491:08F  490:147  489:1A3  488:1D1
487:0E8  486:074  485:13A  484:19D  483:0CE  482:067  481:133  480:099
479:04C  478:026  477:013  476:009  475:104  474:082  473:041  472:120
471:090  470:148  469:0A4  468:052  467:129  466:194  465:1CA  464:0E5
463:172  462:1B9  461:0DC  460:16E  459:0B7  458:05B  457:02D  456:116
455:18B  454:1C5  453:1E2  452:0F1  451:078  450:13C  449:19E  448:1CF
447:1E7  446:1F3  445:0F9  444:07C  443:13E  442:19F  441:0CF  440:167
439:1B3  438:0D9  437:06C  436:036  435:11B  434:08D  433:146  432:0A3
431:151  430:0A8  429:054  428:12A  427:095  426:04A  425:025  424:112
423:189  422:1C4  421:0E2  420:071  419:038  418:11C  417:18E  416:0C7
415:163  414:1B1  413:0D8  412:16C  411:0B6  410:15B  409:0AD  408:156
407:1AB  406:1D5  405:0EA  404:075  403:03A  402:11D  401:08E  400:047
399:123  398:191  397:0C8  396:064  395:032  394:119  393:08C  392:046
391:023  390:111  389:088  388:044  387:022  386:011  385:008  384:004
383:002  382:001  381:100  380:080  379:040  378:020  377:010  376:108
375:084  374:042  373:021  372:110  371:188  370:0C4  369:062  368:031
367:018  366:10C  365:086  364:043  363:121  362:190  361:1C8  360:0E4
359:072  358:139  357:09C  356:14E  355:0A7  354:153  353:0A9  352:154
351:1AA  350:0D5  349:06A  348:035  347:01A  346:10D  345:186  344:0C3
343:161  342:1B0  341:1D8  340:1EC  339:0F6  338:17B  337:0BD  336:05E
335:12F  334:197  333:0CB  332:165  331:1B2  330:1D9  329:0EC  328:076
327:13B  326:09D  325:04E  324:027  323:113  322:089  321:144  320:0A2
319:051  318:028  317:014  316:10A  315:085  314:142  313:0A1  312:150
311:1A8  310:0D4  309:16A  308:0B5  307:05A  306:12D  305:196  304:1CB
303:1E5  302:1F2  301:1F9  300:0FC  299:17E  298:1BF  297:0DF  296:06F
295:137  294:09B  293:04D  292:126  291:093  290:049  289:124  288:092
287:149  286:1A4  285:0D2  284:169  283:1B4  282:1DA  281:1ED  280:1F6
279:1FB  278:0FD  277:07E  276:13F  275:09F  274:04F  273:127  272:193
271:0C9  270:164  269:0B2  268:159  267:0AC  266:056  265:12B  264:195
263:0CA  262:065  261:132  260:199  259:0CC  258:066  257:033  256:019
255:00C  254:006  253:003  252:101  251:180  250:0C0  249:060  248:030
247:118  246:18C  245:0C6  244:063  243:131  242:098  241:14C  240:0A6
239:053  238:029  237:114  236:18A  235:0C5  234:162  233:0B1  232:058
231:12C  230:096  229:14B  228:1A5  227:1D2  226:1E9  225:1F4  224:1FA
223:1FD  222:0FE  221:17F  220:0BF  219:05F  218:02F  217:117  216:08B
215:145  214:1A2  213:0D1  212:068  211:034  210:11A  209:18D  208:1C6
207:0E3  206:171  205:0B8  204:15C  203:1AE  202:0D7  201:06B  200:135
199:09A  198:14D  197:1A6  196:0D3  195:069  194:134  193:19A  192:1CD
191:1E6  190:0F3  189:079  188:03C  187:11E  186:18F  185:1C7  184:1E3
183:1F1  182:0F8  181:17C  180:1BE  179:1DF  178:0EF  177:177  176:0BB
175:05D  174:02E  173:017  172:00B  171:105  170:182  169:0C1  168:160
167:0B0  166:158  165:1AC  164:0D6  163:16B  162:1B5  161:0DA  160:16D
159:1B6  158:1DB  157:0ED  156:176  155:1BB  154:0DD  153:06E  152:037
151:01B  150:00D  149:106  148:083  147:141  146:1A0  145:0D0  144:168
143:0B4  142:15A  141:1AD  140:1D6  139:1EB  138:1F5  137:0FA  136:17D
135:0BE  134:15F  133:0AF  132:157  131:0AB  130:155  129:0AA  128:055
127:02A  126:015  125:00A  124:005  123:102  122:081  121:140  120:0A0
119:050  118:128  117:094  116:14A  115:0A5  114:152  113:1A9  112:1D4
111:1EA  110:0F5  109:07A  108:13D  107:09E  106:14F  105:1A7  104:1D3
103:0E9  102:174  101:1BA  100:1DD   99:0EE   98:077   97:03B   96:01D
 95:00E   94:007   93:103   92:181   91:1C0   90:0E0   89:070   88:138
 87:19C   86:1CE   85:0E7   84:173   83:0B9   82:05C   81:12E   80:097
 79:04B   78:125   77:192   76:1C9   75:1E4   74:0F2   73:179   72:0BC
 71:15E   70:1AF   69:1D7   68:0EB   67:175   66:0BA   65:15D   64:0AE
 63:057   62:02B   61:115   60:08A   59:045   58:122   57:091   56:048
 55:024   54:012   53:109   52:184   51:0C2   50:061   49:130   48:198
 47:1CC   46:0E6   45:073   44:039   43:01C   42:10E   41:087   40:143
 39:1A1   38:1D0   37:1E8   36:0F4   35:17A   34:1BD   33:0DE   32:16F
 31:1B7   30:0DB   29:06D   28:136   27:19B   26:0CD   25:166   24:0B3
 23:059   22:02C   21:016   20:10B   19:185   18:1C2   17:0E1   16:170
 15:1B8   14:1DC   13:1EE   12:0F7   11:07B   10:03D    9:01E    8:10F
  7:187    6:1C3    5:1E1    4:1F0    3:1F8    2:1FC    1:1FE    0:1FF
```

### 2-3-2. Interrupts

The LH5801 supports three types of interrupts with different priorities:

#### Interrupt Types and Priorities

| Type | Pin | Priority | Vector Address | Maskable | Response |
|------|-----|----------|----------------|----------|----------|
| **Non-Maskable (NMI)** | NMI | 1 (Highest) | FFFCH, FFFDH | No | After the current instruction, on a low → high transition of NMI |
| **Timer** | Internal | 2 | FFFAH, FFFBH | Yes (IE) | When IE=1 & TM reaches 1FFH |
| **Maskable (MI)** | MI | 3 (Lowest) | FFF8H, FFF9H | Yes (IE) | When IE=1 |

Each interrupt has its own request flipflop: IR0 (non-maskable), IR1 (timer) and
IR2 (maskable). The flipflop is set by the request and reset in the course of the
interrupt processing.

**Non-Maskable Interrupt (NMI):**
- **Request**: when NMI is turned from low to high level, the CPU creates a synchronizing
  pulse at the rising edge of the clock φH, which sets the flipflop IR0 active.
- **Start**: if IR0 is active when the CPU acknowledges the interrupt, after completion of
  the current instruction, it goes into the interrupt routine.
- **Priority**: the non-maskable interrupt has the highest priority. It is acknowledged
  at once, regardless of the internal state of the CPU (IE has no effect).
- **Clearing**: IR0 is reset in the course of the interrupt processing.
- **IE**: the interrupt processing resets IE (0 → IE), after T has been pushed.
- **Sampling**: the NMI input is sampled by the clock φH, which is 250 kHz when the
  4 MHz crystal oscillator is connected (crystal / 16; calculated with the same ratio,
  162.5 kHz with the 2.6 MHz crystal of the PC-1500).
- **Vector**: FFFCH (high byte) and FFFDH (low byte).

**Timer Interrupt:**
- **Request**: when the timer requests an interrupt (TM reaches 1FFH, see 2-3-1), it sets
  the flipflop IR1 active.
- **Start**: if the interrupt enable IE is active at this point, the CPU starts the
  interrupt processing after completion of the current instruction.
- **IE inactive**: the interrupt is ignored even though IR1 is set.
- **Clearing**: IR1 is reset in the course of the interrupt processing.
- **Vector**: FFFAH (high byte) and FFFBH (low byte).

**Maskable Interrupt (MI):**
- **Request**: when MI is turned from low to high level, it sets the flipflop IR2 active.
  The MI input is sampled in the same manner as NMI.
- **Start**: if the interrupt enable IE is active at this point, the interrupt is requested
  to the CPU, which starts the interrupt processing after completion of the current
  instruction.
- **IE inactive**: the interrupt is ignored even though IR2 is set.
- **Clearing**: IR2 is reset in the course of the interrupt processing.
- **Vector**: FFF8H (high byte) and FFF9H (low byte).

**Interrupt Processing Sequences:**

The three sequences are the same except for the flipflop tested, the IE condition and
the vector.

```
              Instruction fetch
                     │
              Instruction execution, P + 1 → P
                     │
          ┌──────────┴───────────┐
          │ request acknowledged? │── No ──→ next instruction fetch
          └──────────┬───────────┘
                     │ Yes
                     ▼
               T  → (S)
               S - 1 → S
               0  → IE
               0  → IRn (IR0 for NMI, IR1 for timer, IR2 for maskable)
               PL → (S)
               S - 1 → S
               PH → (S)
               S - 1 → S
               (vector)     → PH
               (vector + 1) → PL
                     │
                     ▼
              Interrupt processing routine
```

| | Non-maskable | Timer | Maskable |
|---|---|---|---|
| Flipflop (IRn) | IR0 | IR1 | IR2 |
| Acknowledged when | IR0 = 1 | IR1 = 1 and IE = 1 | IR2 = 1 and IE = 1 |
| 0 → IRn | IR0 cleared | IR1 cleared | IR2 cleared |
| 0 → IE | yes | yes | yes |
| Vector → PH, PL | (FFFCH), (FFFDH) | (FFFAH), (FFFBH) | (FFF8H), (FFF9H) |

The three sequences reset IE, the non-maskable sequence included. IE has no effect on
the acknowledgement of the non-maskable interrupt, but its entry sequence resets IE as
the two others do: the maskable and timer interrupts are disabled in the non-maskable
routine until `SIE` or `RTI`.

**Stack Frame During Interrupt:**

If S = 1005H before going into the interrupt processing, the contents of T and P are
stacked and S = 1002H after the processing.

```
Before Interrupt:        After Interrupt Entry:

S = 1005H               S = 1002H

Memory:                 Memory:
1005H: [free]      →    1005H: [T]  - status register, pushed first (IE as before the interrupt)
1004H: [free]      →    1004H: [PL] - low byte of P, pushed second
1003H: [free]      →    1003H: [PH] - high byte of P, pushed third
1002H: [free]      →    1002H: [free] - S points here

Each push writes at S, then decrements S: S goes down by 3.
IE is reset after T has been pushed.
The same rule gives the subroutine frame (SJP, VEJ, VMJ, VCS to VVS): PL at S,
PH at S-1, S decremented by 2; RTN pops PH then PL.
```

**Return to Main Routine:**

The `RTI` instruction returns from the interrupt processing routine to the main routine.

- The contents of the T register and of the program counter were stored in the stack at
  the beginning of the interrupt processing; `RTI` restores them (PH, PL, then T).
- Since the interrupt enable flag IE is contained in the T register, `RTI` restores IE
  as it was immediately before the interrupt.
- To have the maskable and timer interrupts disabled in the main routine after the
  return, the bit of the stacked T that corresponds to IE (bit 1) must be reset before `RTI`.

**Priority Order of Interrupts:**

1. The non-maskable interrupt responds to the request whatever the internal state of the
   CPU may be. It also responds in first priority during the execution of the interrupt
   routine of another interrupt.
2. When a maskable or timer interrupt request is met during the execution of an interrupt
   processing routine, it is acknowledged upon returning to the main routine, because IE
   was reset during the execution of the interrupt processing routine.
3. To acknowledge a maskable or timer interrupt during the execution of an interrupt
   processing routine, the flag IE must be set active at the top of that routine (`SIE`).

```
(2) Request during an interrupt routine          (3) IE set at the top of the routine

Main routine     Interrupt routine               Main routine   Routine A     Routine B
     │                                                │
     ├──────────────→ 0 → IE                          ├──────────→ 0 → IE
     │                   │                            │            SIE (1 → IE)
     │                   │ ← MI or timer request      │              │ ← MI or timer request
     │                   │   (IE = 0: waits)          │              ├──────────→ │
     │                  RTI (IE restored)             │              │ ←──────── RTI
     │ ←─────────────────┘                            │ ←────────── RTI
     ├──────────────→ waiting request acknowledged
```

### 2-3-3. Reset

When RESET is turned from low to high and low again, it resets the CPU in the sequence
below: the contents of the external memory address FFFEH are sent to the register PH and
the contents of the address FFFFH to the register PL, then the instruction is executed.

**Reset Sequence:**

```
RESET:  LOW ────┐              ┌──── LOW
                └── HIGH ──────┘

                     │
                     ▼
                0 → IE
                0 → IR0
                0 → IR1
                0 → IR2
                0 → PU
                0 → PV
                (FFFEH) → PH
                (FFFFH) → PL
                     │
                     ▼
              Instruction fetch
```

| Symbol | Meaning |
|--------|---------|
| IE | Interrupt enable flag |
| IR0 | Non-maskable interrupt request flipflop |
| IR1 | Timer interrupt request flipflop |
| IR2 | Maskable interrupt request flipflop |
| PU | General purpose flipflop |
| PV | General purpose flipflop |

**What Reset Does Not Initialize:**

The sequence resets only IE, the interrupt request flipflops, PU and PV, and loads P.
It does not mention A, X, Y, U, S, the flags C, H, Z, V, the timer TM or DISP: a program
must set the stack pointer and anything else it relies on (the timer has to be set to
000H when it is not used, see 2-3-1).

**Reset Vector Setup:**

```
ROM Setup for Reset:
FFFEH: [High Byte of Start Address]
FFFFH: [Low Byte of Start Address]

Example: Start at E000H
FFFEH: E0H (high byte)
FFFFH: 00H (low byte)

After RESET:
PH = E0H
PL = 00H
P = E000H ← first instruction fetch
```

### 2-3-4. CPU System Sequence

The CPU executes a repeating cycle of fetch-decode-execute:

**Machine Cycle Structure (2 clock periods φH, φ2):**

```
                    Machine Cycle (1536 ns total)

                    ┌─────────────┬─────────────┐
                    │     φH      │     φ2      │
                    ├─────────────┼─────────────┤
                    │   768 ns    │   768 ns    │
                    └─────────────┴─────────────┘
                    
   Clock Output:
   ────┐       ┌───┐       ┌───┐       ┌───
       └───────┘   └───────┘   └───────┘

   Address Valid:
   Address Setup and Hold times
   relative to clock edges
```

**Instruction Fetch-Decode-Execute Cycle:**

```
        Fetch Phase               Decode Phase           Execute Phase
    ┌─────────────────────┐   ┌──────────────┐   ┌──────────────────┐
    │ 1-3 Machine Cycles  │   │ 0 Cycles     │   │ 1-2 Machine Cycles
    │                     │   │ (Overlap)    │   │                   │
    │ 1. Address PC       │   │              │   │ 1. Perform ALU    │
    │ 2. Memory Read      │   │ Decode Instr │   │ 2. Update Flags   │
    │ 3. Latch Data       │   │ Generate     │   │ 3. Write Results  │
    │                     │   │ Control      │   │ 4. Update PC      │
    │ Result: Opcode     │   │ Signals      │   │                   │
    └─────────────────────┘   └──────────────┘   └──────────────────┘
             │                        │                    │
             └────────────────────────┴────────────────────┘
                    (Typical 2-3 Cycles per Instruction)
```

### 2-3-5. BF Flipflop (Battery Backup Flipflop)

The BF (Battery Flipflop) is an independent hardware flipflop powered by backup battery (VGG) for memory backup systems:

**BF Flipflop Characteristics:**
- **Power Supply**: VGG (backup power supply) retains flipflop state as long as VGG is supplied
- **Reset**: Can be reset by the OFF instruction from the CPU
- **Set**: Flipflop is set when input BFI is turned to HIGH level
- **Output Logic**: 
  - BFO (output) is LOW when flipflop is SET
  - BFO is HIGH when flipflop is RESET
- **Purpose**: Used for memory backup system control during power loss

**BFI (BF Input) and BFO (BF Output) Pins:**
- **BFI (Pin 4)**: Input to set the BF flipflop (HIGH sets, LOW has no effect)
- **BFO (Pin 6)**: Output reflects flipflop state (LOW=set, HIGH=reset)

**BF Flipflop Operation:**

```
Power Supply State          BFI Input       Flipflop Action
─────────────────────────────────────────────────────────
Main power OK              LOW (inactive)   Flipflop retains state
(VGG supplied)             HIGH (active)    Flipflop SET → BFO goes LOW

Main power lost            (not sampled)    Flipflop state retained by VGG
(VGG on backup)                            (BFO output unchanged)

OFF instruction            (any level)     Flipflop RESET → BFO goes HIGH
(if VGG supplied)
```

**Typical Memory Backup System Usage:**

1. External circuit monitors main power
2. When main power drops, external circuit pulls BFI HIGH
3. BF flipflop sets, BFO output goes LOW
4. Low BFO signal can control memory backup circuitry
5. Memory remains powered from backup supply (VGG)
6. CPU can use OFF instruction to reset BF flipflop when needed

### 2-3-6. WAIT Function

The WAIT pin provides memory access control for interfacing with slow memory devices:

**WAIT Pin Operation:**
- **WAIT = LOW (inactive)**: CPU operates at normal speed (1 machine cycle = 1536 ns)
- **WAIT = HIGH (active)**: CPU clock stops, halting all operation
- External circuit pulls WAIT high when memory not ready
- CPU resumes operation immediately when WAIT goes low

**WA Flipflop (WAIT Control):**
- Dedicated flipflop samples WAIT input at the falling edge of clock @OS
- When WA flipflop is HIGH: CPU operating clock stops
- This causes CPU to halt until WAIT returns to LOW
- Synchronizes external memory timing with CPU clock

**Wait Cycle Insertion Timing:**

```
                    Normal vs. Wait Cycle

Normal Memory Access (WAIT inactive, LOW):
┌───────────────────────────────────┐
│  Cycle 1  │  Cycle 2  │  Cycle 3  │
├───────────┼───────────┼───────────┤
│ Address   │ Read Data │ Next Cycle│
│ Setup     │ Valid     │           │
└───────────┴───────────┴───────────┘

With WAIT Inserted (WAIT active, HIGH):
┌───────────────────────────────────────────────┐
│  Cycle 1  │Wait Cy│  Cycle 2  │  Cycle 3  │
├───────────┼───────┼───────────┼───────────┤
│ Address   │ Hold  │ Read Data │ Next Cycle│
│ Setup     │ (CLK  │ Valid     │           │
│           │ stops)│           │           │
└───────────┴───────┴───────────┴───────────┘

Clock @OS and WAIT Timing:
Normal:     ┌──┐  ┌──┐  ┌──┐  ┌──┐
@OS Clock:  │  │  │  │  │  │  │  │
            └──┘  └──┘  └──┘  └──┘

WAIT Low:   ──────────────────────────
            (CPU running)

With WAIT:  ─────────────┐      ┌─────
            (WA sampled) └──────┘
                         (Clock halted)
```

**WAIT Pin Logic:**
- HIGH on WAIT line halts CPU (clock stops)
- LOW on WAIT line allows CPU to resume
- WA flipflop ensures WAIT is sampled synchronously at clock falling edge

### 2-3-7. LCD (Liquid Crystal Display) Control

The LH5801 includes integrated LCD controller circuitry for driving liquid crystal displays commonly used in pocket computers and portable devices:

**LCD Backplate Drive Signals (H0~H7):**
- **H0 through H7 (8 outputs)**: LCD backplate drive signals
- Used to control LCD backplate voltage for contrast and display activation
- Generated from internal counter driven by HA clock signal
- Provides 8-phase timing for LCD multiplex control

**LCD Power Supplies:**
- **VA (Pin 13)**: LCD power supply A
- **VB (Pin 14)**: LCD power supply B
- **VM (Pin 11)**: Memory supply voltage (for LCD buffer supply)
- **VDIS (Pin 12)**: Display supply voltage (dedicated LCD power)
- These supplies support the LCD controller and backplate drive circuitry

**LCD Timing Clock Signals:**
- **HA (Pin 18)**: CPU internal divider output
  - Provides basic clock for LCD backplate timing
  - Normally connected to HIN input for clock feedback
  - Used to generate segment signal timing
  
- **HIN (Pin 17)**: Input signal to LCD counter
  - Receives timing reference (normally connected to HA output)
  - Synchronizes LCD backplate counter operation
  - Drives generation of H0~H7 backplate signals

**LCD Display Control (DISP):**
- **DISP (Pin 60)**: LCD on/off control signal output
- Controlled via CPU instructions: SDP (Set Display) and RDP (Reset Display)
- **SDP**: Sets DISP to 1, enables LCD backplate signal output
- **RDP**: Resets DISP to 0, disables LCD backplate signal output
- Allows software control of display power and refresh

**LCD System Configuration:**

```
CPU Clock @OS
      │
      ├──→ Internal Divider (HA output)
      │         │
      │         ├──→ H0~H7 Backplate Counter
      │         │         │
      │         │         ├→ H0 (backplate signal 0)
      │         │         ├→ H1 (backplate signal 1)
      │         │         ├→ ... 
      │         │         └→ H7 (backplate signal 7)
      │         │
      │         └──→ HIN input (feedback timing)
      │
      └──→ DISP control (on/off via SDP/RDP instructions)

LCD Contrast/Power:
VA, VB, VM, VDIS ──→ LCD Backplate Voltage Supply
                     (drives H0~H7 signals)
```

**LCD Operating Sequence:**
1. CPU sets up VA, VB, VM, VDIS power supplies
2. HA internal divider generates timing at HIN input
3. H0~H7 backplate signals drive LCD contrast cycling
4. CPU executes SDP to enable display output
5. LCD backplate signals drive liquid crystal segments
6. CPU executes RDP to disable display (low power mode)

---

## 2-4. LH5801 Instructions

### 2-4-1. Outline

This section deals with the function of each instruction.

**How an Instruction Is Described:**

```
ADC                         ← 1. Instruction name
Add with carry              ← Functional description

Format:     ADC RL          ← mnemonic and operand
Operation:  A + RL + C → A  ← A + [operand] + C → A, written with the symbols below
(EX)                        ← Example
```

**Symbols Used for Operands, Functions and Operations:**

| Symbol | Meaning |
|--------|---------|
| A | Contents of the accumulator (8 bits) |
| XL, YL, UL | Contents of the low order 8 bits of Xreg, Yreg, Ureg. **RL** represents either of XL, YL or UL. |
| XH, YH, UH | Contents of the high order 8 bits of Xreg, Yreg, Ureg. **RH** represents either of XH, YH or UH. |
| Xreg, Yreg, Ureg | Contents of the X, Y, U register (16 bits). **Rreg** represents either of Xreg, Yreg or Ureg. |
| P | Contents of the program counter (16 bits) |
| PL, PH | Contents of the low order / high order 8 bits of the program counter |
| S | Contents of the stack pointer (16 bits) |
| SL, SH | Contents of the low order / high order 8 bits of the stack pointer |
| (Rreg) | Contents of the memory represented by Rreg (accessed with ME0) |
| #(Rreg) | Contents of the memory represented by Rreg (accessed with ME1) |
| (ab) | Contents of the memory represented by the 16 bits of ab (accessed with ME0); a is the high order 8 bits of the address and b the low order 8 bits |
| #(ab) | Contents of the memory represented by the 16 bits of ab (accessed with ME1); a is the high order 8 bits of the address and b the low order 8 bits |
| i | 8-bit immediate data |
| i, j | 16-bit immediate data; i is the high order 8 bits and j the low order 8 bits |
| C | Carry flag |
| IE | Interrupt enable flag |
| Z | Zero flag |
| V | Overflow flag |
| H | Half carry flag |
| → | Data flow direction |
| ∧ | AND |
| ∨ | OR |
| ⊕ | Exclusive OR |
| + | ADD |
| − | SUBTRACT |

**Instruction Set Summary:**

| Section | Count | Instructions (manual numbers) |
|---------|-------|-------------------------------|
| 2-4-2 Add, subtract and logical | 15 | 1-15: ADC, ADI, DCA, ADR, SBC, SBI, DCS, AND, ANI, ORA, ORI, EOR, EAI, INC, DEC |
| 2-4-3 Compare and bit test | 4 | 16-19: CPA, CPI, BIT, BII |
| 2-4-4 Transfer and search | 13 | 20-32: LDA, LDE, LIN, LDI, LDX, STA, SDE, SIN, STX, PSH, POP, ATT, TTA |
| 2-4-5 Block transfer and search | 2 | 33-34: TIN, CIN |
| 2-4-6 Rotate and shift | 7 | 35-41: ROL, ROR, SHL, SHR, DRL, DRR, AEX |
| 2-4-7 CPU control | 18 | 42-59: SEC, REC, CDV, ATP, SPU, RPU, SPV, RPV, SDP, RDP, ITA, SIE, RIE, AM0, AM1, NOP, HLT, OFF |
| 2-4-8 Jump | 11 | 60-70: JMP, BCH, BCS, BCR, BHS, BHR, BZS, BZR, BVS, BVR, LOP |
| 2-4-9 Subroutine jump | 10 | 71-80: SJP, VEJ, VMJ, VCS, VCR, VHS, VHR, VZS, VZR, VVS |
| 2-4-10 Return | 2 | 81-82: RTN, RTI |
| **Total** | **82** | **The manual numbers its instructions 1 to 82** |

### 2-4-2. Add, Subtract, and Logical Instructions

Conventions for 2-4-2 to 2-4-10:

- The instruction numbers (1 to 82), names, formats, operations, flag statements and
  examples are the manual's. `NOT [operand]` stands for the complement of the operand.
- The cycle counts are not in this part of the manual; they are those of the sail model.
  A form marked `#` (memory accessed with ME1) takes 4 cycles more than the same form without `#`.
- Example values: where the bit patterns of the scanned manual were not fully legible,
  they were completed so that the arithmetic is consistent with the operation.

**1. ADC (ADd with Carry)**

Either the contents of the internal register or of the external memory are 8-bit added
with the accumulator including carry, and the result is stored in the accumulator.
```
Format:     ADC RL        ADC RH
            ADC (Rreg)    ADC #(Rreg)
            ADC (ab)      ADC #(ab)
Operation:  A + [operand] + C → A
Flags:      C, H, Z and V may change
Cycles:     6 (RL, RH), 7 ((Rreg)), 13 ((ab))
Example:    ADC XL
            A = 00000010, XL = 00110011, C = 0
            → A = 00110101; C=0, H=0, Z=0, V=0
```

**2. ADI (ADd Immediate)**

The immediate data is added to either the accumulator or the external memory. In the
case of ADI to the accumulator, carry is included in the operation.
```
Format:     ADI A,i
Operation:  A + i + C → A

Format:     ADI (Rreg),i    ADI #(Rreg),i
            ADI (ab),i      ADI #(ab),i
Operation:  [operand] + i → [operand]
Flags:      C, H, Z and V may change
Cycles:     7 (A,i), 13 ((Rreg),i), 19 ((ab),i)
Example:    ADI (Xreg),20H
            Xreg = 4F00H, contents of 4F00H = 00110011
            → contents of 4F00H = 01010011; C=0, H=0, Z=0, V=0
```

**3. DCA (DeCimal Add)**

Decimal addition is carried out between the external memory and the accumulator
including carry, and the result is stored in the accumulator.
```
Format:     DCA (Rreg)    DCA #(Rreg)
Operation:  1) A + 66H → A
            2) A + [operand] + C → A      (C, H, Z and V may change)
            3) A + DA → A
            DA compensates the decimal number; it depends on the flags
            C and H produced by step 2):

              C  H   DA
              0  0   9AH
              0  1   A0H
              1  0   FAH
              1  1   00H
Flags:      C, H, Z and V may change
Cycles:     13
Example:    DCA (Yreg), Yreg = 4700H
            A    (4700H)  C     A after   Decimal addition
            35H  27H      0     62H       35 + 27 + 0 = 62
            35H  27H      1     63H       35 + 27 + 1 = 63
            35H  67H      0     02H, C=1  35 + 67 + 0 = 102
            35H  67H      1     03H, C=1  35 + 67 + 1 = 103
```

**4. ADR (ADd Rreg)**

The contents of the accumulator are added to the R register.
```
Format:     ADR Rreg
Operation:  1) RL + A → RL
            2) RH + C → RH
Flags:      No flags are changed (T is saved and restored).
Cycles:     11
Example:    ADR Xreg
            The carry of XL + A goes into XH: XH = 00001010 → 00001011
```

**Implementation Note**: The manual's original text stated "C, H, Z and V may change" and the example showed
C=1, H=0, Z=0, V=1. However, cross-verification with the sail formal specification and the PockEmul emulator
reveals that this is incorrect. Both the sail model and PockEmul explicitly save the T register (all flags) before
the operation and restore it afterwards, ensuring no flags are modified. The PockEmul source code even includes
the comment: `// Restore Flags: OFFICIAL DOCUMENTATION IS WRONG Flags are not impacted`.

The discrepancy likely arose from misreading the example or confusing ADR with a similar instruction. The sail
model is the authoritative specification; the manual text has been corrected to match the sail behavior.

**5. SBC (SuBtract with Carry)**

The contents of the internal register or of the external memory are subtracted from the
accumulator including C, and the result is stored in the accumulator. Said otherwise:
the complement of the register or memory is taken, the addition is carried out
including carry, and the result is stored in the accumulator.
```
Format:     SBC RL        SBC RH
            SBC (Rreg)    SBC #(Rreg)
            SBC (ab)      SBC #(ab)
Operation:  A − [operand] − NOT C → A
            or  A + NOT [operand] + C → A
Flags:      C, H, Z and V may change (C = 1 means no borrow)
Cycles:     6 (RL, RH), 7 ((Rreg)), 13 ((ab))
Example:    SBC XL
            A = 00111000, XL = 00100001 (complement 11011110), C = 1
            → A = 00010111; C=1, H=1, Z=0, V=0
```

**6. SBI (SuBtract Immediate)**

The immediate data is subtracted from the accumulator including C.
```
Format:     SBI A,i
Operation:  A − i − NOT C → A
            or  A + NOT i + C → A
Flags:      C, H, Z and V may change
Cycles:     7
Example:    SBI A,07H with A = 00100100
            C = 1 → A = 00011101; C=1, H=0, Z=0, V=0
            C = 0 → A = 00011100; C=1, H=0, Z=0, V=0
```

**7. DCS (DeCimal Subtract)**

The external memory is decimal subtracted from the accumulator including C, and the
result is stored in the accumulator.
```
Format:     DCS (Rreg)    DCS #(Rreg)
Operation:  1) A + NOT [operand] + C → A      (C, H, Z and V may change)
            2) A + DA → A
            DA depends on the flags C and H produced by step 1),
            with the same table as DCA (9AH, A0H, FAH, 00H).
Flags:      C, H, Z and V may change
Cycles:     13
Example:    DCS (Xreg), Xreg = 4700H
            A    (4700H)  C     A after   Decimal subtraction
            42H  31H      1     11H       42 − 31 − 0 = 11
            42H  31H      0     10H       42 − 31 − 1 = 10
            23H  54H      1     69H       23 − 54 − 0 = 69 − 100
            23H  54H      0     68H       23 − 54 − 1 = 68 − 100
```

**8. AND**

The contents of the accumulator are ANDed with the value of the external memory, and
the result is stored in the accumulator.
```
Format:     AND (Rreg)    AND #(Rreg)
            AND (ab)      AND #(ab)
Operation:  A ∧ [operand] → A
Flags:      only Z changes
Cycles:     7 ((Rreg)), 13 ((ab))
Example:    AND (Ureg), Ureg = 4700H
            A = 01010100, contents of 4700H = 01101100
            → A = 01000100; Z=0
```

**9. ANI (ANd Immediate)**

The contents of the accumulator or of the external memory are ANDed with the immediate
data, and the result is stored in the accumulator or the external memory.
```
Format:     ANI A,i
            ANI (Rreg),i    ANI #(Rreg),i
            ANI (ab),i      ANI #(ab),i
Operation:  [operand] ∧ i → [operand]
Flags:      only Z changes
Cycles:     7 (A,i), 13 ((Rreg),i), 19 ((ab),i)
```

**10. ORA (OR Acc)**

The contents of the accumulator are ORed with the value of the external memory, and
the result is stored in the accumulator.
```
Format:     ORA (Rreg)    ORA #(Rreg)
            ORA (ab)      ORA #(ab)
Operation:  A ∨ [operand] → A
Flags:      only Z changes
Cycles:     7 ((Rreg)), 13 ((ab))
Example:    ORA (Ureg), Ureg = 4700H
            A = 01011000, contents of 4700H = 00100111
            → A = 01111111; Z=0
```

**11. ORI (OR Immediate)**

The contents of the accumulator or of the external memory are ORed with the immediate
data, and the result is stored in the accumulator or the external memory.
```
Format:     ORI A,i
            ORI (Rreg),i    ORI #(Rreg),i
            ORI (ab),i      ORI #(ab),i
Operation:  [operand] ∨ i → [operand]
Flags:      only Z changes
Cycles:     7 (A,i), 13 ((Rreg),i), 19 ((ab),i)
```

**12. EOR (Exclusive OR)**

The contents of the accumulator are exclusively ORed with the value of the external
memory, and the result is stored in the accumulator.
```
Format:     EOR (Rreg)    EOR #(Rreg)
            EOR (ab)      EOR #(ab)
Operation:  A ⊕ [operand] → A
Flags:      only Z changes
Cycles:     7 ((Rreg)), 13 ((ab))
Example:    EOR (Xreg), Xreg = 4700H
            A = 00110110, contents of 4700H = 01101101
            → A = 01011011; Z=0
```

**13. EAI (Exclusive or Acc and Immediate)**

The contents of the accumulator are exclusively ORed with the immediate data, and the
result is stored in the accumulator.
```
Format:     EAI i
Operation:  A ⊕ i → A
Flags:      only Z changes
Cycles:     7
```

**14. INC (INCrement)**

The value of the accumulator or of the register is incremented by one. With an 8-bit
register (A, RL, RH) the flags C, V, H and Z change. With the 16-bit register Rreg no
flag change takes place.
```
Format:     INC A    INC RL    INC RH
Operation:  [operand] + 1 → [operand]      (C, V, H and Z change)

Format:     INC Rreg
Operation:  [operand] + 1 → [operand]      (no flag change)
Cycles:     5 (A, RL, Rreg), 9 (RH)
Example:    INC XL
            XL = 00110111 → XL = 00111000; C=0, H=0, Z=0, V=0
```

**15. DEC (DECrement)**

The value of the accumulator or of the register is decremented by one. With an 8-bit
register (A, RL, RH) the flags C, V, H and Z change. With the 16-bit register Rreg no
flag change takes place.
```
Format:     DEC A    DEC RL    DEC RH
Operation:  [operand] − 1 → [operand]      (C, V, H and Z change)

Format:     DEC Rreg
Operation:  [operand] − 1 → [operand]      (no flag change)
Cycles:     5 (A, RL, Rreg), 9 (RH)
Example:    DEC Xreg
            XH = 00010001, XL = 00000000 → XH = 00010000, XL = 11111111
```

### 2-4-3. Compare and Bit Test

**16. CPA (ComPare Acc)**

The contents of the accumulator are compared with a register or the external memory,
and the result is represented by the flags C, V, H and Z.
```
Format:     CPA RL        CPA RH
            CPA (Rreg)    CPA #(Rreg)
            CPA (ab)      CPA #(ab)
Operation:  A − [operand] → change in C, V, H and Z
            or  A + NOT [operand] + 1 → change in C, V, H and Z

            Comparison        C  Z  V  H
            A > [operand]     1  0  *  *
            A = [operand]     1  1  *  *
            A < [operand]     0  0  *  *
            *: V and H may change as described in "Status flags", but
               they have no meaning with the CPA instruction.
Cycles:     6 (RL, RH), 7 ((Rreg)), 13 ((ab))
Example:    CPA XL
            A = 01010100, XL = 01010000 → C=1, Z=0
```

**17. CPI (ComPare Immediate)**

The contents of the accumulator or of a register are compared with the immediate data,
and the result is represented by the flags C, V, H and Z.
```
Format:     CPI RL,i    CPI RH,i    CPI A,i
Operation:  [operand] − i → change in C, V, H and Z

            Comparison        C  Z  V  H
            [operand] > i     1  0  *  *
            [operand] = i     1  1  *  *
            [operand] < i     0  0  *  *
            *: refer to the CPA instruction.
Cycles:     7
```

**18. BIT (test BIT)**

The accumulator is ANDed with the external memory, and the result is represented by
the flag Z. The accumulator is not changed.
```
Format:     BIT (Rreg)    BIT #(Rreg)
            BIT (ab)      BIT #(ab)
Operation:  A ∧ [operand] → Z flag change
Cycles:     7 ((Rreg)), 13 ((ab))
Example:    BIT (Xreg), Xreg = 4F00H
            A and the contents of 4F00H have no 1 bit in common → Z=1
```

**19. BII (test BIt Immediate)**

The contents of the accumulator or of the external memory are ANDed with the immediate
data, and the result is represented by the state of the flag Z. The operand is not changed.
```
Format:     BII A,i
            BII (Rreg),i    BII #(Rreg),i
            BII (ab),i      BII #(ab),i
Operation:  [operand] ∧ i → Z flag change
Cycles:     7 (A,i), 10 ((Rreg),i), 16 ((ab),i)
```

### 2-4-4. Transfer and Search Instructions

**20. LDA (LoaD Acc)**

The contents of the RL register, of the RH register or of the external memory are
transferred to the accumulator.
```
Format:     LDA RL        LDA RH
            LDA (Rreg)    LDA #(Rreg)
            LDA (ab)      LDA #(ab)
Operation:  [operand] → A
Flags:      only Z changes: 1 when [operand] = 00H, 0 when [operand] ≠ 00H
Cycles:     5 (RL, RH), 6 ((Rreg)), 12 ((ab))
Example:    LDA XL
            XL = 00010000 → A = 00010000; Z=0
```

**21. LDE (Load and DEcrement)**

The contents of the external memory addressed by the R register are transferred to the
accumulator, then the R register is decremented by one.
```
Format:     LDE Rreg
Operation:  (Rreg) → A
            Rreg − 1 → Rreg
Flags:      only Z changes: 1 when (Rreg) = 00H, 0 when (Rreg) ≠ 00H
Cycles:     6
Example:    LDE Yreg
            Yreg = 202AH, contents of 202AH = 01011000
            → A = 01011000, Yreg = 2029H; Z=0
```

**22. LIN (Load and INcrement)**

The contents of the external memory addressed by the R register are transferred to the
accumulator, then the R register is incremented by one.
```
Format:     LIN Rreg
Operation:  (Rreg) → A
            Rreg + 1 → Rreg
Flags:      only Z changes: 1 when (Rreg) = 00H, 0 when (Rreg) ≠ 00H
Cycles:     6
Example:    LIN Ureg
            Ureg = 0055H → A = contents of 0055H, Ureg = 0056H; Z=0
```

**23. LDI (LoaD Immediate)**

The immediate data is loaded in the accumulator, the RL register, the RH register or
the stack pointer S. The flag Z changes when the transfer is made to the accumulator;
no flag changes otherwise. Two bytes of immediate data are transferred in the case of
the stack pointer.
```
Format:     LDI A,i
Operation:  i → A                  (Z: 1 when i = 00H, 0 when i ≠ 00H)

Format:     LDI RL,i    LDI RH,i
Operation:  i → RL      i → RH     (no flag change)

Format:     LDI S,i,j
Operation:  i → SH
            j → SL                 (no flag change)
Cycles:     6 (A,i), 5 (RL,i and RH,i), 12 (S,i,j)
Example:    LDI XH,5AH
            → XH = 01011010
```

**24. LDX (LoaD Xreg)**

The contents of the R register, of the stack pointer or of the program counter are
transferred to the X register.
```
Format:     LDX Rreg    LDX S    LDX P
Operation:  [operand] → Xreg
Flags:      no change
Cycles:     11
Example:    LDX S
            S = 4700H → Xreg = 4700H
```

**25. STA (STore Acc)**

The contents of the accumulator are transferred to the RL register, the RH register or
the external memory.
```
Format:     STA RL        STA RH
            STA (Rreg)    STA #(Rreg)
            STA (ab)      STA #(ab)
Operation:  A → [operand]
Flags:      no change
Cycles:     5 (RL, RH), 6 ((Rreg)), 12 ((ab))
Example:    STA XL
            A = 00110011 → XL = 00110011
```

**26. SDE (Store and DEcrement)**

The contents of the accumulator are transferred to the external memory addressed by
Rreg, then Rreg is decremented by one.
```
Format:     SDE Rreg
Operation:  A → (Rreg)
            Rreg − 1 → Rreg
Flags:      no change
Cycles:     6
Example:    SDE Yreg
            Yreg = 4700H → contents of 4700H = A, Yreg = 46FFH
```

**27. SIN (Store and INcrement)**

The contents of the accumulator are transferred to the external memory addressed by
Rreg, then Rreg is incremented by one.
```
Format:     SIN Rreg
Operation:  A → (Rreg)
            Rreg + 1 → Rreg
Flags:      no change
Cycles:     6
Example:    SIN Yreg
            A = 00111111, Yreg = 4700H
            → contents of 4700H = 00111111, Yreg = 4701H
```

**28. STX (STore Xreg)**

The contents of Xreg are transferred to the R register, the stack pointer or the
program counter. `STX P` is therefore a jump to the address held in Xreg.
```
Format:     STX Rreg    STX S    STX P
Operation:  Xreg → [operand]
Flags:      no change
Cycles:     11
```

**29. PSH (PuSH)**

The contents of the accumulator or of the R register are stacked in the memory
specified by the stack pointer. With the accumulator the stack pointer is decremented
by one; with the R register it is decremented by two.
```
Format:     PSH A
Opcode:     FD C8
Operation:  A → (S)
            S − 1 → S

Format:     PSH Rreg
Opcode:     FD 88 (Xreg)  FD 98 (Yreg)  FD A8 (Ureg)
Operation:  RL → (S)
            S − 1 → S
            RH → (S)
            S − 1 → S
Flags:      no change
Cycles:     11 (A), 14 (Rreg)
Example:    1) PSH A        S = 4700H → S = 46FFH
            2) PSH Xreg     Xreg = 2030H, S = 46FFH → S = 46FDH

            46FDH   (free, S points here)
            46FEH   XH contents (20H)
            46FFH   XL contents (30H)
            4700H   A contents
```

**30. POP (POP)**

The contents stacked by the PSH instruction are returned to the accumulator or the
R register. With the accumulator the stack pointer is incremented by one; with the
R register it is incremented by two.
```
Format:     POP A
Opcode:     FD 8A
Operation:  S + 1 → S
            (S) → A                (Z: 1 when (S) = 00H, 0 when (S) ≠ 00H)

Format:     POP Rreg
Opcode:     FD 0A (Xreg)  FD 1A (Yreg)  FD 2A (Ureg)
Operation:  S + 1 → S
            (S) → RH
            S + 1 → S
            (S) → RL               (no flag change)
Cycles:     12 (A), 15 (Rreg)
Example:    with the stack left by the PSH example
            1) POP Xreg     S = 46FDH → S = 46FFH, Xreg = 2030H
            2) POP A        S = 46FFH → S = 4700H, A = contents of 4700H
```

**31. ATT (Acc To T)**

The contents of the accumulator are transferred to the T register.
```
Format:     ATT
Operation:  A → T
Flags:      C, IE, Z, V and H take bits 0 to 4 of A
Cycles:     9
```

**32. TTA (T To Acc)**

The contents of the T register are transferred to the accumulator.
```
Format:     TTA
Operation:  T → A
Flags:      Z changes: 1 when T = 00H, 0 when T ≠ 00H
Cycles:     9
```

### 2-4-5. Block Transfer and Search Instructions

**33. TIN (Transfer and INcrement)**

The contents of the external memory addressed by Xreg are transferred to the external
memory addressed by Yreg, then both Xreg and Yreg are incremented by one.
```
Format:     TIN
Operation:  (Xreg) → (Yreg)
            Xreg + 1 → Xreg
            Yreg + 1 → Yreg
Flags:      no change
Cycles:     7
Example:    TIN
            Xreg = 4700H, Yreg = 4800H
            → contents of 4800H = contents of 4700H, Xreg = 4701H, Yreg = 4801H
```

**34. CIN (Compare and INcrement)**

The contents of the accumulator are compared with the external memory addressed by
Xreg, the result is represented by the flags, then Xreg is incremented by one.
```
Format:     CIN
Operation:  A − (Xreg) → change in C, H, Z and V
            Xreg + 1 → Xreg
Flags:      same relation between the comparison and the flags as CPA (16)
Cycles:     7
```

### 2-4-6. Rotate and Shift Instructions

The manual gives the operation of the four rotate and shift instructions as a figure
and does not list their flags in the text. The flag lines below are those of the sail model.

**35. ROL (ROtate Left)**

The accumulator contents are rotated left through the flag C.
```
Format:     ROL
Operation:  C ← A7 ← A6 ... A1 ← A0 ← C (old)
Flags:      C, Z, H, V (sail model)
Cycles:     8
```

**36. ROR (ROtate Right)**

The accumulator contents are rotated right through the flag C.
```
Format:     ROR
Operation:  C (old) → A7 → A6 ... A1 → A0 → C
Flags:      C, Z, H, V (sail model)
Cycles:     9
```

**37. SHL (SHift Left)**

The contents of the accumulator are shifted left.
```
Format:     SHL
Operation:  C ← A7 ← A6 ... A1 ← A0 ← "0"
Flags:      C, Z, H, V (sail model)
Cycles:     6
```

**38. SHR (SHift Right)**

The contents of the accumulator are shifted right.
```
Format:     SHR
Operation:  "0" → A7 → A6 ... A1 → A0 → C
Flags:      C, Z, H, V (sail model)
Cycles:     9
```

**39. DRL (Digit Rotate Left)**

Left rotation between the accumulator and the external memory (Xreg) or #(Xreg), in
units of one digit (4 bits): the low order digit of the memory moves to its high order
digit, the high order digit of the accumulator moves to the low order digit of the
memory, and the previous contents of the memory go to the accumulator.
```
Format:     DRL (Xreg)    DRL #(Xreg)
Operation:  memory low digit  → memory high digit
            A high digit      → memory low digit
            memory (previous) → A
Flags:      no change
Cycles:     12
Example:    DRL (Xreg), Xreg = 4700H
            A = 01101111, contents of 4700H = 10110011
            → A = 10110011, contents of 4700H = 00110110
```

**40. DRR (Digit Rotate Right)**

Right rotation between the accumulator and the external memory (Xreg) or #(Xreg), in
units of one digit (4 bits): the high order digit of the memory moves to its low order
digit, the low order digit of the accumulator moves to the high order digit of the
memory, and the previous contents of the memory go to the accumulator.
```
Format:     DRR (Xreg)    DRR #(Xreg)
Operation:  memory high digit → memory low digit
            A low digit       → memory high digit
            memory (previous) → A
Flags:      no change
Cycles:     12
Example:    DRR (Xreg), Xreg = 4700H
            A = 11000010, contents of 4700H = 01000010
            → A = 01000010, contents of 4700H = 00100100
```

**41. AEX (EXchange Acc)**

The high order 4 bits of the accumulator are swapped with the low order 4 bits.
```
Format:     AEX
Operation:  A7-A4 ↔ A3-A0
Flags:      no change
Cycles:     6
```

### 2-4-7. CPU Control Instructions

**42. SEC (SEt Carry)**

Sets the carry flag. No other flag changes.
```
Format:     SEC
Operation:  1 → C
Cycles:     4
```

**43. REC (REset Carry)**

Resets the carry flag. No other flag changes.
```
Format:     REC
Operation:  0 → C
Cycles:     4
```

**44. CDV (Clear DiVider)**

Clears the internal divider. Since the CPU clock is supplied through the divider, the
CDV instruction resets the clock.
```
Format:     CDV
Operation:  0 → divider
Cycles:     8
```

**45. ATP (Acc To Port)**

The contents of the accumulator are sent on the data bus. As the clock Pφ is sent out
from the CPU at this moment, it may be used as the clock of a latch IC to make an
output port (for example two TC4042 latches for an 8-bit port).
```
Format:     ATP
Operation:  Data bus:    contents of the accumulator are sent out
            Address bus: contents of the X register are sent out
            Clock Pφ is sent out
Flags:      no change
Cycles:     9
Note:       though data is output with OD (output disable) in high state during
            a memory write, OD is in low state in the case of the ATP instruction.
```

**46. SPU (Set PU)**

Sets the general purpose flipflop PU.
```
Format:     SPU
Operation:  1 → PU
Flags:      no change
Cycles:     4
```

**47. RPU (Reset PU)**

Resets the general purpose flipflop PU.
```
Format:     RPU
Operation:  0 → PU
Flags:      no change
Cycles:     4
```

**48. SPV (Set PV)**

Sets the general purpose flipflop PV.
```
Format:     SPV
Operation:  1 → PV
Flags:      no change
Cycles:     4
```

**49. RPV (Reset PV)**

Resets the general purpose flipflop PV.
```
Format:     RPV
Operation:  0 → PV
Flags:      no change
Cycles:     4
```

**50. SDP (Set DisP)**

Sets the LCD on/off control flipflop DISP.
```
Format:     SDP
Operation:  1 → DISP
            The "on" pattern signal is generated on the LCD backplate
            signal lines (H0~H7).
Cycles:     8
```

**51. RDP (Reset DisP)**

Resets the LCD on/off control flipflop DISP.
```
Format:     RDP
Operation:  0 → DISP
            The "off" pattern signal is generated on the LCD backplate
            signal lines (H0~H7).
Cycles:     8
```

**52. ITA (In To Acc)**

The contents of the input port (IN0~IN7) are transferred to the accumulator.
```
Format:     ITA
Operation:  IN0~7 → A
Flags:      only Z changes
Cycles:     9
```

**53. SIE (Set IE)**

Sets the interrupt enable flag IE. After this, the CPU is ready to acknowledge the
maskable interrupt and the timer interrupt. No other flag changes.
```
Format:     SIE
Operation:  1 → IE
Cycles:     8
```

**54. RIE (Reset IE)**

Resets the interrupt enable flag IE. After this, the maskable interrupt and the timer
interrupt are disabled. No other flag changes.
```
Format:     RIE
Operation:  0 → IE
Cycles:     8
```

**55. AM0 (Acc to tM and 0)**

The contents of the accumulator are transferred to the timer register TM. Since the
timer register consists of 9 bits, the accumulator contents go to its low order 8 bits
and "0" is entered in the highest order bit. The value to load for a given delay is in
the polynomial counter table (2-3-1).
```
Format:     AM0
Operation:  A → TM (TM0~TM7)
            0 → TM8
Flags:      no change
Cycles:     9
```

**56. AM1 (Acc to tM and 1)**

Same as AM0, but "1" is entered in the highest order bit.
```
Format:     AM1
Operation:  A → TM (TM0~TM7)
            1 → TM8
Flags:      no change
Cycles:     9
Example:    LDI A,DDH
            AM1          (TM = 1DDH: interrupt request after 100 cycles of φF)
```

**57. NOP (No OPeration)**
```
Format:     NOP
Flags:      no change
Cycles:     5
```

**58. HLT (HaLT)**

Stops the CPU operation (only the divider remains in operation). The CPU is released
from the stop by an interrupt.
```
Format:     HLT
Flags:      no change
Cycles:     9
```

**59. OFF**

BF flipflop reset instruction (see 2-3-5).
```
Format:     OFF
Operation:  0 → BF
Flags:      no change
Cycles:     8
```

### 2-4-8. Jump Instructions

Only `JMP` takes a 16-bit absolute address. The branches and `LOP` are relative: the
second byte `i` is an unsigned displacement (0 to 255) added to (`+i`) or subtracted
from (`−i`) the program counter, bit 4 of the opcode selecting the direction. The
displacement applies to the value of P once the instruction has been read, that is the
address of the instruction that follows.

**60. JMP (JuMP)**

Jumps to the program step given by the second and third bytes, the immediate data i, j.
```
Format:     JMP i,j
Opcode:     BA i j
Operation:  i → PH
            j → PL
Flags:      no change
Cycles:     12
Example:    JMP 41H,00H  at 4000H (3 bytes: 4000H-4002H)
            P = 4003H → P = 4100H
```

**61. BCH (BranCH)**

Jumps to the program step given by the program counter plus or minus the immediate
data i. The jump can reach 255 bytes forward or backward.
```
Format:     BCH+i        BCH−i
Opcode:     8E i         9E i
Operation:  P + i → P    P − i → P
Flags:      no change
Cycles:     8 (+i), 9 (−i)
Example:    BCH+5  at 4000H (2 bytes)
            As soon as the BCH instruction is read, P = 4002H;
            after its execution, the program continues at 4007H.
```

**62. BCS (Branch if C Set)**

Conditional relative jump. When C=1, it jumps to the program step given by the program
counter plus or minus the immediate data. When C=0, control proceeds directly to the
next program step.
```
Format:     BCS+i                    BCS−i
Opcode:     83 i                     93 i
Operation:  C=1: P + i → P           C=1: P − i → P
            C=0: P not changed       C=0: P not changed
Flags:      no change
Cycles:     8 not taken, 10 taken (+i), 11 taken (−i)
Example:    BCS+5  at 4000H
            As soon as the BCS instruction is read, P = 4002H.
            If C=1 the program continues at 4007H; if C=0, at 4002H.
```

**63 to 69. BCR, BHS, BHR, BZS, BZR, BVS, BVR**

Same as BCS with another condition: if the condition is true it jumps by relative
address, otherwise it executes the next program step. No change takes place in flags.
Cycles as BCS.
```
No.  Format             Name                  Jumps if   Opcode +i  Opcode −i
63   BCR+i   BCR−i      Branch if C Reset     C=0        81 i       91 i
64   BHS+i   BHS−i      Branch if H Set       H=1        87 i       97 i
65   BHR+i   BHR−i      Branch if H Reset     H=0        85 i       95 i
66   BZS+i   BZS−i      Branch if Z Set       Z=1        8B i       9B i
67   BZR+i   BZR−i      Branch if Z Reset     Z=0        89 i       99 i
68   BVS+i   BVS−i      Branch if V Set       V=1        8F i       9F i
69   BVR+i   BVR−i      Branch if V Reset     V=0        8D i       9D i
```

**70. LOP (LOoP)**

"1" is subtracted from the UL register. If no borrow is produced, the immediate data
is subtracted from the program counter and the program continues at that relative
address. If there is a borrow (UL < 0), it proceeds to the succeeding program step.
```
Format:     LOP i
Opcode:     88 i
Operation:  UL − 1 → UL
            no borrow: P − i → P
            borrow:    to the succeeding step
Flags:      no change
Cycles:     8 not taken, 11 taken
Example:    LOP 5  at 4003H (2 bytes)
            P = 4005H, UL = 05H → P = 4000H, UL = 04H
Note:       a borrow occurs only when UL was 00H, so a loop entered with
            UL = n is executed n + 1 times and leaves UL = FFH.
            The sail and uCsim disassemblers print it "LOP i", as here, and
            sdaslh5801 assembles "LOP i" (write LOP .+2-label).
```

### 2-4-9. Subroutine Jump Instructions

All subroutine jumps stack the program counter, which holds the address of the next
instruction: `PL → (S); S − 1 → S; PH → (S); S − 1 → S`.

**71. SJP (Subroutine JumP)**

The contents of the program counter, which show the next program address, are stacked,
then control jumps to the subroutine address given by i and j of the 16-bit immediate data.
```
Format:     SJP i,j
Opcode:     BE i j
Operation:  PL → (S)
            S − 1 → S
            PH → (S)
            S − 1 → S
            i → PH
            j → PL
Flags:      no change
Cycles:     19
Example:    SJP E0H,00H  at 4000H (3 bytes)
            4003H is stacked and control jumps to the subroutine at E000H.
            With the RTN instruction of the subroutine, control returns to 4003H.
```

**72. VEJ (VEctor subroutine Jump)**

One-byte subroutine jump to the address held in a two-byte vector. The high order byte
of the vector address is FFH and its low order byte is the operand of the instruction,
which is the instruction code itself. There are 28 VEJ operands, the even values from
11000000 (C0H) to 11110110 (F6H), so the vector address table covers the address area FFC0H to FFF6H.
```
Format:     VEJ i          i = C0H, C2H, C4H ... F6H (28 values)
Opcode:     i
Operation:  PL → (S)
            S − 1 → S
            PH → (S)
            S − 1 → S
            (FF00H + i)     → PH
            (FF00H + i + 1) → PL
Flags:      Z is reset
Cycles:     17
Example:    VEJ C4H  at 4000H (1 byte), with (FFC4H) = 45H, (FFC5H) = 00H
            The contents of FFC4H and FFC5H are read and control jumps to the
            subroutine at 4500H. With the RTN instruction of the subroutine,
            execution resumes at 4001H.
Note:       because it calls a subroutine with a single byte, it reduces the
            program size when used for frequently called subroutines.
```

**73. VMJ (Vector 2 byte subroutine Jump)**

Jumps to the address held in a two-byte vector whose address has FFH as high order byte
and the immediate data as low order byte. The vector address table contains FF00H through
FFF6H: the immediate value i may take the even numbers from 00H to F6H.
```
Format:     VMJ i
Opcode:     CD i
Operation:  PL → (S)
            S − 1 → S
            PH → (S)
            S − 1 → S
            (FF00H + i)     → PH
            (FF00H + i + 1) → PL
Flags:      Z is reset
Cycles:     20
Example:    VMJ C0H  at 4000H (2 bytes), with (FFC0H) = E0H, (FFC1H) = C0H
            Control jumps to the subroutine at E0C0H. With the RTN instruction
            of the subroutine, execution resumes at 4002H.
Note:       two bytes instead of the three of SJP.
```

**74. VCS (Vector subroutine jump if C Set)**

Conditional vector subroutine jump. If C=1, it performs the vector subroutine jump, the
same as the VMJ instruction. If C=0, control proceeds to the succeeding program step.
```
Format:     VCS i
Opcode:     C3 i
Flags:      Z is reset, whether the jump is made or not (sail model; the manual
            text only says "the same as the VMJ instruction")
Cycles:     21 taken, 8 not taken
Example:    VCS C0H  at 4000H
            If C=1, vector subroutine jump through FFC0H, FFC1H.
            If C=0, the program continues at 4002H.
```

**75 to 80. VCR, VHS, VHR, VZS, VZR, VVS**

Same as VCS with another condition. Flags and cycles as VCS.
```
No.  Format   Name                                      Jumps if   Opcode
75   VCR i    Vector subroutine jump if C Reset         C=0        C1 i
76   VHS i    Vector subroutine jump if H Set           H=1        C7 i
77   VHR i    Vector subroutine jump if H Reset         H=0        C5 i
78   VZS i    Vector subroutine jump if Z Set           Z=1        CB i
79   VZR i    Vector subroutine jump if Z Reset         Z=0        C9 i
80   VVS i    Vector subroutine jump if V Set           V=1        CF i

There is no "VVR": its opcode would be CD, which is VMJ.
```

### 2-4-10. Return Instructions

**81. RTN (ReTurN from subroutine)**

Returns from the subroutine to the main routine. The previous program address is taken
from the stack in the external memory and transferred to the program counter; the next
instruction is fetched from the address indicated by the program counter.
```
Format:     RTN
Opcode:     9A
Operation:  S + 1 → S
            (S) → PH
            S + 1 → S
            (S) → PL
Flags:      no change
Cycles:     11
```

**82. RTI (ReTurn from Interrupt)**

Returns from the interrupt service routine to the main routine. After the same
procedure as the RTN instruction, the contents of the T register at the time of the
interrupt are taken from the stack and transferred to the T register: the flags,
including IE, are set to their previous states (see 2-3-2).
```
Format:     RTI
Opcode:     8A
Operation:  S + 1 → S
            (S) → PH
            S + 1 → S
            (S) → PL
            S + 1 → S
            (S) → T
Flags:      C, IE, Z, V, H restored from the stack
Cycles:     14
```

---

## 2-5. Command List (Instruction Summary)

### Complete Instruction Set (82 Mnemonics)

```
Add, Subtract and Logical (15):
ADC, ADI, DCA, ADR, SBC, SBI, DCS, AND, ANI, ORA, ORI, EOR, EAI, INC, DEC

Compare and Bit Test (4):
CPA, CPI, BIT, BII

Transfer and Search (13):
LDA, LDE, LIN, LDI, LDX, STA, SDE, SIN, STX, PSH, POP, ATT, TTA

Block Transfer and Search (2):
TIN, CIN

Rotate and Shift (7):
ROL, ROR, SHL, SHR, DRL, DRR, AEX

CPU Control (18):
SEC, REC, CDV, ATP, SPU, RPU, SPV, RPV, SDP, RDP, ITA, SIE, RIE, AM0, AM1, NOP, HLT, OFF

Jump (11):
JMP, BCH, BCS, BCR, BHS, BHR, BZS, BZR, BVS, BVR, LOP

Subroutine Jump (10, VEJ having 28 one-byte vectors C0H-F6H):
SJP, VEJ, VMJ, VCS, VCR, VHS, VHR, VZS, VZR, VVS

Return (2):
RTN, RTI
```

---

## 2-6. Electrical Characteristics and Timings

### Absolute Maximum Ratings

| Parameter | Symbol | Min | Max | Unit |
|-----------|--------|-----|-----|------|
| Supply Voltage | VCC | -0.3 | +7.0 | V |
| Input Voltage | VIN | -0.3 | VCC+0.3 | V |
| Output Voltage | VOUT | -0.3 | VCC+0.3 | V |
| Operating Temperature | TA | 0 | 70 | °C |
| Storage Temperature | TS | -20 | +85 | °C |
| Power Dissipation | PD | - | 500 | mW |

### DC Electrical Characteristics (VCC = +5V, VSS = 0V, TA = 25°C)

| Parameter | Symbol | Min | Typ | Max | Unit |
|-----------|--------|-----|-----|-----|------|
| Input High Voltage | VIH | 3.5 | - | VCC | V |
| Input Low Voltage | VIL | -0.3 | - | 1.5 | V |
| Output High Voltage | VOH | 2.4 | - | VCC | V |
| Output Low Voltage | VOL | 0 | - | 0.4 | V |
| Input Current | IIN | -1 | - | +1 | µA |
| Output Current (high) | IOH | - | - | 5 | mA |
| Output Current (low) | IOL | - | - | 5 | mA |
| Standby Current | IBB | - | 1 | 10 | µA |
| Quiescent Current | IQ | - | 2 | 20 | mA |
| Operating Current | IOp | - | 30 | 50 | mA |

### Clock Specifications

| Parameter | Min | Typ | Max | Unit |
|-----------|-----|-----|-----|------|
| External Crystal Frequency | 2.6 | 2.6 | 2.6 | MHz |
| Internal Clock Frequency (÷2) | 1.3 | 1.3 | 1.3 | MHz |
| Machine Cycle Period | 1536 | 1536 | 1536 | ns |
| Clock Rise Time | - | - | 20 | ns |
| Clock Fall Time | - | - | 20 | ns |
| Clock Duty Cycle | 45 | 50 | 55 | % |

### Memory Access Timing

| Parameter | Min | Typ | Max | Unit |
|-----------|-----|-----|-----|------|
| Address Setup Time (before MEO) | 200 | - | - | ns |
| Address Hold Time (after MEO) | 100 | - | - | ns |
| Data Setup Time (read) | 200 | - | - | ns |
| Data Hold Time (read) | 100 | - | - | ns |
| Write Pulse Width (R/W low) | 768 | - | - | ns |
| Data Hold Time (write) | 100 | - | - | ns |
| Read Access Time (from MEO) | - | 768 | - | ns |

### Memory Read Cycle Timing Diagram

```
    Memory Read Cycle Timing (2 Machine Cycles)

    Clock @OS:
    ─────┐   ┌─────┐   ┌─────┐
          └───┘     └───┘     └──
          Cy1       Cy2       Cy3

    Address:
    ────────┐─────────────────┐────
            │  Address Valid  │
            └─────────────────┘
            │←─ Setup: 200ns
                       Hold: 100ns ─→│

    MEO (Memory Enable):
    ────────┐─────────────────┐────
            │   MEO Active    │
            └─────────────────┘

    R/W (Read):
    ──────────────────────────────
            (stays HIGH for read)

    Data Bus DO~D7:
    High-Z  ┌─────────────────┐
            │   Data Valid    │
    ────────┤                 ├────
            └─────────────────┘
            │←─ Setup: 200ns
                       Hold: 100ns ─→│
```

### Memory Write Cycle Timing Diagram

```
    Memory Write Cycle Timing (2 Machine Cycles)

    Clock @OS:
    ─────┐   ┌─────┐   ┌─────┐
          └───┘     └───┘     └──
          Cy1       Cy2       Cy3

    Address:
    ────────┐─────────────────┐────
            │  Address Valid  │
            └─────────────────┘
            │←─ Setup: 200ns
                       Hold: 100ns ─→│

    MEO (Memory Enable):
    ────────┐─────────────────┐────
            │   MEO Active    │
            └─────────────────┘

    R/W (Write):
    ──────────┐─────────────────────
              │  R/W LOW (768ns)
              └─ Write Pulse

    Data Bus DO~D7:
    ────────┌─────────────────┐────
            │   Data Valid    │
            └─────────────────┘
                    │←─ Hold: 100ns ─→│
```

### Interrupt Timing Diagram

```
    Non-Maskable Interrupt (NMI) Timing

    NMI Input:
    ──────────────────┐
                      └──────── (goes HIGH)

    CPU Recognition:
                 ┌──────────┐  1-2 synchronizing
                 │          │  cycles
                 └──────────┘

    Stack Push:     ┌──────────────────┐
                    │ 2-3 cycles       │
                    │ Push T, PL, PH   │
                    └──────────────────┘

    Vector Load:                ┌─────────┐
                                │ 1 cycle │
                                │ Load P  │
                                └─────────┘

    Handler Start:                       ▼
                          (Handler executing)


    Maskable Interrupt (MI) Timing
    (same timing but requires IE=1)

    MI Input:
    ──────────────────┐
                      └──────── (goes HIGH)

    IE Flag Check:
    ┌────────────────┐
    │ If IE=0: wait  │ If IE=1: process
    │ until IE=1     │ immediately
    └────────────────┘
```

### Reset Timing Diagram

```
    Reset Signal Timing

    RESET Pin:
    LOW ─────┐
             │ (HIGH for setup)
             ├───────────────────────┐
             │    Setup period       │
             │   (min 10 cycles)     │
             └───────────────────────┤
                                     │ (LOW to start)
                                     ├─ CPU starts
                                        Vector Load

    Vector Address Load:
                                     ┌────────────┐
                                     │ 1-2 cycles │
                                     │ Load FFFEH │
                                     │ Load FFFFH │
                                     │ to P        │
                                     └────────────┘

    Program Execution:
                                               ┌─────→ First instruction
                                               │       from reset vector
```

### Instruction Timing Summary

Cycle counts of the sail model. A `#` form (memory accessed with ME1, `FD` prefix)
takes 4 cycles more than the same form without `#`.

| Instruction | Cycles | Notes |
|-------------|--------|-------|
| ADC / SBC RL, RH | 6 |  |
| ADC / SBC (Rreg) | 7 |  |
| ADC / SBC (ab) | 13 |  |
| ADI A,i / SBI A,i | 7 | with carry |
| ADI (Rreg),i | 13 | without carry |
| ADI (ab),i | 19 |  |
| DCA / DCS (Rreg) | 13 |  |
| ADR Rreg | 11 |  |
| AND / ORA / EOR (Rreg) | 7 |  |
| AND / ORA / EOR (ab) | 13 |  |
| ANI A,i / ORI A,i / EAI i | 7 |  |
| ANI / ORI (Rreg),i | 13 |  |
| ANI / ORI (ab),i | 19 |  |
| INC / DEC A, RL, Rreg | 5 |  |
| INC / DEC RH | 9 |  |
| CPA RL, RH | 6 |  |
| CPA (Rreg) | 7 |  |
| CPA (ab) | 13 |  |
| CPI A,i / RL,i / RH,i | 7 |  |
| BIT (Rreg) | 7 |  |
| BIT (ab) | 13 |  |
| BII A,i | 7 |  |
| BII (Rreg),i | 10 |  |
| BII (ab),i | 16 |  |
| LDA / STA RL, RH | 5 |  |
| LDA / STA (Rreg) | 6 |  |
| LDA / STA (ab) | 12 |  |
| LDE / LIN / SDE / SIN Rreg | 6 |  |
| LDI A,i | 6 |  |
| LDI RL,i / RH,i | 5 |  |
| LDI S,i,j | 12 |  |
| LDX / STX Rreg, S, P | 11 |  |
| PSH A / PSH Rreg | 11 / 14 |  |
| POP A / POP Rreg | 12 / 15 |  |
| ATT / TTA | 9 |  |
| TIN / CIN | 7 |  |
| ROL | 8 |  |
| ROR | 9 |  |
| SHL | 6 |  |
| SHR | 9 |  |
| DRL / DRR (Xreg) | 12 |  |
| AEX | 6 |  |
| SEC / REC | 4 |  |
| CDV | 8 |  |
| ATP | 9 |  |
| SPU / RPU / SPV / RPV | 4 |  |
| SDP / RDP | 8 |  |
| ITA | 9 |  |
| SIE / RIE | 8 |  |
| AM0 / AM1 | 9 |  |
| NOP | 5 |  |
| HLT | 9 |  |
| OFF | 8 |  |
| JMP i,j | 12 |  |
| BCH+i / BCH−i | 8 / 9 |  |
| BCS, BCR, BHS, BHR, BZS, BZR, BVS, BVR | 8 / 10 / 11 | not taken / taken +i / taken −i |
| LOP i | 8 / 11 | not taken / taken |
| SJP i,j | 19 |  |
| VEJ i | 17 |  |
| VMJ i | 20 |  |
| VCS, VCR, VHS, VHR, VZS, VZR, VVS | 8 / 21 | not taken / taken |
| RTN | 11 |  |
| RTI | 14 |  |

---

## Summary

The LH5801 is a sophisticated 8-bit CMOS microprocessor designed for low-power applications with integrated peripherals. Its 82-instruction set, combined with flexible addressing modes and built-in timer/interrupt capabilities, makes it suitable for embedded control applications like the Sharp PC-1500 pocket computer.

Key strengths:
- Low power consumption (CMOS technology)
- 128K addressable memory space
- Multiple data pointer registers for flexible programming
- Integrated LCD controller and I/O ports
- Three interrupt types with different priorities
- Programmable timer for real-time operations
- Single-byte vector jump instructions for compact code

---

**Document Generated:** Chapter 2 - LH5801 Microprocessor Technical Reference
**Based on:** Sharp PC-1500 Technical Reference Manual
**Last Updated:** 2026-11-10
**Status:** Complete with diagrams and timing specifications
