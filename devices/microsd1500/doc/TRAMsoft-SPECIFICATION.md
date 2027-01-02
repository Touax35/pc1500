# TRAMsoft Parallel/Floppy Interface: specification

This document says what to build to get a working TRAMsoft Parallel/Floppy Interface for the PC-1500: the hardware, the ROM with its BASIC commands, and the tests. It covers a new implementation that behaves as the manuals describe, built like the Sharp CE-158 and CE-150: an LH5811 I/O chip, an 8 KB ROM and a small glue block. Only logic and timing are in scope. Voltages, currents, power and the order of switching on are not. It is not a description of the original circuit or the original ROM, because no schematic and no ROM image of the module is in this workspace.

## 1. How to read this document

Each requirement has a number and a source.

| Source | Meaning |
|---|---|
| M | The TRAMsoft manuals say it. The page label follows, for example `M PI-4`. `UG` is the Users Guide |
| R | The ROM images in `lhconf/rom` show it. The address follows, for example `R E4A8` |
| V | VC1541-SPECIFICATION.md (not part of this repository), the specification of the drive with its own sources. The requirement follows, for example `V VC-31` |
| D | Derived from M, R and V facts. The reason is given |
| X | General knowledge about the R65C21, which the manuals describe. The data sheet is now in `components/doc/R65C21.pdf`, and its rules are in `components/doc/R65C21.md`. The new design copies its control register, see section 4.2 |
| P | A proposal of this document. The original is not known. Section 10 lists these as decisions |

Page labels: `iii` to `vii` and `A-1` are in Allgemeines, `PI` in Parallel-Interface, `CS` in Centronics-Schnittstelle, `FI` and `FS` in Floppy-Interface-Standard, `FE` in Floppy-Interface-Erweiterungssatz, and `PF` in Users-Guide.

In the syntax lines, `{ }` encloses an optional part and `|` separates alternatives. Numbers with `H` are hexadecimal. ME0 and ME1 are the two memory spaces of the LH5801. PV is the CPU flip-flop that selects a ROM bank.

## 2. Result of the source review

### 2.1 Coverage

The six PDF files have 97 pages, and each page has its place in the translations. A second OCR run at 200 dpi compared all numbers. Five pages with diagrams or small print (PI-4, CS-2, CS-12, FS-1, FS-4) were read again at a higher resolution. The sentences were not all read a second time.

| Document | Pages | Result |
|---|---|---|
| Allgemeines | 9 | Complete |
| Parallel-Interface | 16 | Complete after two corrections |
| Centronics-Schnittstelle | 16 | Complete after four corrections. The last 3 pages are loose printouts |
| Floppy-Interface-Standard | 29 | Complete after one correction |
| Floppy-Interface-Erweiterungssatz | 17 | Complete after one correction |
| Users-Guide | 10 | Complete. The original is in English |

These corrections were made in the translations:

- `PCON`: the syntax line did not show which commas are needed.
- `PSET` example 3: a note now says that `PGET` is printed without its parentheses.
- `CONSOLE`: the line length is mandatory, and the edge is only possible after end code 1.
- `LLIST`, `LPRINT` and `PROGRAM`: the syntax lines mixed the marks for parameters and for optional parts.
- `ZONE` example 1: the printout was taken from the loose pages, and the text did not say so.
- FS-1: the column titles of the comparison table were wrong.
- `OPEN`: the text now says "respectively" for channels 0 and 1, as the original does.

### 2.2 Contradictions in the sources

| No. | Contradiction | Resolution in this document |
|---|---|---|
| C1 | UG PF-1 allows 4 drives. FS-5 allows device numbers 8 to 10 and reserves 11 for the swap | At most 3 drives when `DEFDISK` is used |
| C2 | UG PF-5 says that `DLOAD I` and `DSAVE I` use the memory bank with PV=1. FS-14 and FS-19 say I/O area, reached with `PEEK#` and `POKE#` | ME1. The German text is more detailed, and `PEEK#` reads ME1 |
| C3 | UG PF-3 puts a comma before the edge of `CONSOLE`. CS-2 and the CS-5 examples have a semicolon | Semicolon |
| C4 | UG PF-3 says that line length 0 means no end code. CS-2 says that lines can have any length | No automatic line break. The end of an `LPRINT` still sends the end code |
| C5 | UG PF-7 gives channels 2 to 14, and 15 for commands. FE-8 allows 0 to 15 and advises against 0 and 1 | Accept 0 to 15 |
| C6 | The `DSHOW$` result has a comma before the record length on FE-6 and FE-12, but not on PF-8 | With the comma |
| C7 | FS-25 says that `DIR` lists the default drive. FS-8 has a drive number parameter | The parameter exists |
| C8 | PI-11 example 2 reads a port with `PWRITE "*"` | It is an error for `PREAD "*"`. `PWRITE` needs a value |
| C9 | PI-7,1 has `PGET ("A",7)`. PI-8,2 has `PGET "A",7` | Accept the form with parentheses. The other form is decision Q9 |
| C10 | FS-25 abbreviates `DSAVE` as `DS.`. FE-17 changes that to `DSA.` when the extension is installed | `DS.` is `DSHOW$`, because this module includes the extension |
| C11 | PI-3 says that a read or a write clears the port flags. The R65C21 clears them only on a read of the data register (X) | The glue block TRAMCTL clears the flags on a read and on a write of the data register, as PI-3 says. The ROM needs no extra read. See HW-14 |
| C12 | PI-3 and PI-4 say that "D" prevents the flag. The R65C21 sets the flag on each active edge, and the enable bit only gates the interrupt output (X) | TRAMCTL returns 0 for the flag of a disabled line. See HW-14 |
| C13 | FE-8 assigns channel 0 to `DSAVE` and 1 to `DLOAD`. The drive uses 0 for load and 1 for save (V VC-20) | Use the Commodore convention, because the drive needs it |
| C14 | FS-11 says that `DIR$` entries always have 32 characters. The printed entries on FS-12 look like about 29 | 32 characters, padded with spaces at the end |
| C15 | CS-7 refers to `TAB` on CS-8 and `ZONE` on CS-10. They are on CS-9 and CS-11 | Page error only |
| C16 | Page v says that the PC-1500 must be switched on first. The Commodore manual says that the computer must be switched on last | The order of page v, because it protects the PC-1500 (V, S2) |
| C18 | The manuals describe an R65C21 (CA1, CA2, CB1, CB2 with edge flags). The CE-158 style LH5811 has none of these lines | The LH5811 gives the 16 data lines and their direction registers. The glue block TRAMCTL gives the control lines and flags with the R65C21 control register layout. See 4.2 |
| C17 | FS-10 says that `2A` is the software version of the drive. The drive takes this text from the disk (V VC-40) | Print the text that the drive sends |

### 2.3 What the sources do not give

| No. | Missing fact | Effect |
|---|---|---|
| G1 | The ROM image, its size and its address | The ROM must be written. Its address is decision Q1 |
| G2 | The address of the I/O chip of the original | Not needed. The new design uses ME1 9000H to 9013H (HW-12) |
| G3 | Which port A lines carry ATN, CLK, DATA and RESET of the drive, and their polarity | Decision Q3 |
| G4 | The pins of the round drive socket | V VC-1 gives the pins of the drive |
| G5 | If the interrupt output of the original chip is connected | Not needed. INT of the LH5811 is not connected (HW-15) |
| G6 | How a file on disk stores its data type, address and autostart | Decision Q5. Disks from an original module cannot be read until this is known |
| G7 | The tokens of the new keywords | Section 5.2 gives the high byte. The low byte is decision Q6 |
| G8 | The RAM that the ROM uses for its own state | Decision Q7 |
| G9 | The token of `PROGRAM`, which CS-8 calls identical to the TRAMsoft Toolkit | Programs from the Toolkit can list wrongly |
| G10 | The names of all tables. The manuals name only `PAR` and `DISK` | Decision Q1 |

## 3. Overview

The module has one LH5811 (as in the CE-150 and the CE-158) with two 8-bit ports, a glue block TRAMCTL that gives the control lines CA1, CA2, CB1 and CB2 of the manuals (M PI-3), a ROM with BASIC commands, a 25-pin connector and a round socket for the drive.

| Port | 16-bit use | Other use |
|---|---|---|
| A | High byte | Floppy drives |
| B | Low byte | CENTRONICS printer |

SYS-1. These combinations must work at the same time (M iii): floppy with printer, floppy with 8-bit port B, printer with 8-bit port A.

SYS-2. The module must work directly on the PC-1500 or PC-1500A, and behind a CE-150 (M v). The TRAMsoft Expansion Box is out of scope.

SYS-3. A peripheral that is on can feed current into a PC-1500 that is off (M v). This is an electrical effect and it is out of scope here (logic and emulation only). A real board must state the order: switch on the PC-1500 first and the peripherals second, and switch off in the opposite order. An input must see at most 0.3 V while the PC-1500 is off (M A-1).

## 4. Hardware

### 4.1 25-pin connector

HW-1. The connector must have these signals (M PI-2):

| Pin | Signal | Pin | Signal |
|---|---|---|---|
| 1 | CB2 | 14 | CA2 |
| 2 to 9 | PB0 to PB7 | 15 to 22 | PA0 to PA7 |
| 10 | CB1 | 23 | CA1 |
| 11 | RS0, active low | 24 | RS1, active low |
| 12 | GND | 25 | GND |
| 13 | CNT, not connected | | |

HW-2. RS0 and RS1 must go high about 10 ms after the supply (M PI-3).

HW-3. For a printer, pins 1 to 11 and 25 are used. Pin 1 is STROBE, pins 2 to 9 are data, pin 10 is BUSY or ACKNOWLEDGE, and pin 11 is the printer reset (M CS-1). The BUSY output of the printer goes to pin 10, not to pin 11.

HW-4. If a drive and a printer are connected, pins 13 to 24 must not go to the printer (M CS-1). The reason is that port A carries the drive signals.

### 4.2 LH5811 and the glue block TRAMCTL

The manuals describe the chip of the original, an R65C21. The new design gets the same behavior from an LH5811 and a glue block. The LH5811 (`LH5810_core` in `pc1500/components/rtl/LH5810.vhd`) has two 8-bit ports with a direction register each. It has no control lines and no edge flags. TRAMCTL adds them.

HW-5. The LH5811 registers are these (P, with the CE-150 at B008H to B00FH as the pattern). The base is 9000H in ME1 (HW-12). RS3 to RS0 are AD3 to AD0.

| Address | Register | Use |
|---|---|---|
| 9008H | OPC | Port C output. Spare, not used by the ROM |
| 9009H | G | Clock and wait control. The ROM writes a fixed value |
| 900AH | MSK | Interrupt mask. The ROM writes 0 |
| 900BH | IF | Interrupt flags. Not used |
| 900CH | DDA | Direction of port A. A bit of 1 is an output (as FW-18) |
| 900DH | DDB | Direction of port B |
| 900EH | OPA | Data of port A |
| 900FH | OPB | Data of port B |

HW-6. TRAMCTL has these registers (P). The control register has the layout of the R65C21 (X), so the values in the tests (for example 2CH in T-4a) stay valid.

| Address | Register | Read | Write |
|---|---|---|---|
| 9010H | CRA | Bit 7 flag of CA1, bit 6 flag of CA2, bits 5 to 0 as written | Bit 5 CA2 is an output. If bit 5 is 0 (input): bit 4 is the active edge of CA2 (1 is positive) and bit 3 shows the CA2 flag. If bit 5 is 1 (output): bits 4 and 3 give the mode (see HW-7). Bit 2 is stored only. Bit 1 is the active edge of CA1 (1 is positive). Bit 0 shows the CA1 flag |
| 9011H | CRB | The same for port B | The same for port B |
| 9012H | LVL | Bits 0 to 3: levels of CA1, CA2, CB1, CB2 | None |
| 9013H | RST | Bit 0: the reset delay of HW-2 has ended | Bit 0: a 1 pulls RS0 low for 1 ms (printer reset) |

Bit 2 has no function, because the LH5811 has separate registers for data and direction. TRAMCTL stores it so that a read gives back what was written. Bits 0 and 3 do not enable an interrupt, because INT is not connected (Q4). They only decide whether the flag shows. This is the same as the enable bits of the R65C21 for the ROM, which polls. The emulator (`sail5801/src/c/tram.c`) and test T-1 follow this table.

HW-7. TRAMCTL must work like this (P, the rules of the R65C21 from X and the rules of PI-3 and PI-4):

1. A flip-flop for each of CA1, CA2, CB1 and CB2 is set by the active edge. The edge of CA2 and CB2 as inputs follows bit 4 of the control register (1 is positive), and an output mode has bit 5 set.
2. A read or a write of OPA clears both flags of port A. A read or a write of OPB clears both flags of port B (M PI-3, contradiction C11).
3. A line in mode `D` shows 0 for its flag. The flip-flop still follows the edge (M PI-3, contradiction C12).
4. CA2 as an output: mode 111 is high and mode 110 is low. Mode 101 gives a low pulse of one pOS cycle after a read of OPA. Mode 100 sets CA2 low after a read of OPA and high again on the active edge of CA1.
5. CB2 as an output: the same, after a write of OPB, with CB1.
6. The strobe on CA2 follows a read of port A, and the strobe on CB2 follows a write of port B. This agrees with PI-5, which limits "P" and "S" to an input port A and an output port B.

HW-8. TRAMCTL runs on the pOS clock of 1.3 MHz. A pulse of one cycle then takes 769 ns, which meets the minimum of 700 ns on A-1 (D). This is a timing value of the logic, and it stays in scope.

HW-9. After reset all lines are inputs and all control lines are disabled (M PI-5). All registers of the LH5811 and of TRAMCTL are 0 (P).

### 4.3 Electrical limits (out of scope)

HW-10. These values are for a physical board. They are kept as information. No design step and no test uses them, except the two strobe widths, which HW-8 covers (M A-1):

Values at 5 V and 25 °C (M A-1):

| Value | Minimum | Maximum |
|---|---|---|
| Supply, recommended | 4.5 V | 5.5 V |
| Input high | 2.0 V | Vcc + 0.3 V |
| Input low | -0.3 V | 0.8 V |
| Port B input current | | ±10 µA |
| Port A pull-up current at 0.4 V | | -3.2 mA |
| Output high current at 2.4 V | -200 µA | |
| Output low current at 0.4 V | 3.2 mA | |
| Total output current | | 20 mA |
| Total switched current | | 5 mA |
| Output strobe width, CA2 and CB2 | 700 ns | |
| Input strobe width, CA1 and CB1 | 500 ns | |
| Data setup time | 150 ns | |
| Rise and fall time of CA and CB inputs | | 1 µs |

Allgemeines page A-1 has the full table with the absolute limits.

### 4.4 Addresses

HW-11. The ROM must be 8 KB at 8000H to 9FFFH in ME0, and it must answer only when PV is 0 (P, decision Q1). The CE-150 uses A000H to BFFFH. The CE-158 uses 8000H to 9FFFH with PV at 1 (R, and `pc1500/devices/ce158/doc/CE158_connections.md`). So all three can be connected at the same time.

| Space | Range | Owner |
|---|---|---|
| ME0, PV=0 | 8000H to 9FFFH | This module (ROM) |
| ME0, PV=1 | 8000H to 9FFFH | CE-158 (ROM) |
| ME0, PV=0 | A000H to BFFFH | CE-150 (ROM) |
| ME1 | 9000H to 97FFH | This module (LH5811 and TRAMCTL) |
| ME1 | 9800H to 9FFFH | This module (RAM of 2 KB) |
| ME1 | B000H to BFFFH | CE-150 (LH5811) |
| ME1 | D000H to DFFFH | CE-158 (LH5811, UART, interrupt ID) |
| ME1 | F000H to FFFFH | PC-1500 chips |

HW-12. The LH5811 must be at 9000H to 900FH in ME1 and TRAMCTL at 9010H to 9013H, both repeated through 97FFH (P, decision Q2). The decoder is the one of the CE-150 (AD15 high, AD14 low, one inverter for AD13), so it needs no new part. The range 8000H to 8FFFH stays free, because the place of the Wagner memory expansion in ME1 is not known and it can overlap there. The address is one constant in the ROM, in the RTL and in the emulator, so it can change.

HW-13. The module cannot be used with the `--xram` option of the emulator or `XRAM=1` of `nano1500`, because both put RAM at 8000H (D).

HW-14. The ROM start routine must write fixed safe values to G (the fastest access, as in the CE-150) and 0 to MSK, so that PB7 gives no interrupt (P).

HW-15. The LH5811 INT output is not connected. The ROM polls the flags (P, decision Q4).

HW-16. RS0 and RS1 go high about 10 ms after RESET ends (M PI-3). TRAMCTL makes this delay with a counter of pOS cycles. RS1 is the RESET of the drive, and RS0 is the RESET of the printer on pin 11 (P).

HW-17. If a read of OPA or OPB returns the pin and not the output latch for an output line, the ROM must keep a shadow byte for each port and build the value as `(pin and not direction) or (shadow and direction)` (D from FW-24). Phase 0 checks the model in `LH5810.vhd`.

## 5. Interface to the system ROM

The PC-1500 finds a peripheral by its keyword table in ROM. This section comes from `PC-1500.ROM`, and from the tables of the CE-150 and CE-158.

### 5.1 Keyword table

FW-1. Each table must start at a multiple of 800H and have this layout (R B000, B800, 8000, 8800). The table of the system ROM at C000H has the same letter addresses and keywords:

| Offset | Size | Contents |
|---|---|---|
| 00H | 1 | 55H, the mark of a table |
| 01H | 1 | Device number |
| 02H | 8 | Device name, filled with 0DH |
| 0AH | 3 | Jump to the start routine of the peripheral |
| 0DH | 3 | Jump to `INPUT #-n` |
| 10H | 3 | Jump to `PRINT #-n` |
| 13H | 10 | Interrupt entry, else 9AH (`RTN`) |
| 1DH | 3 | Trace entry. Copy it from the CE-158 |
| 20H | 52 | One address for each letter A to Z, high byte first. 0000H if no keyword has this first letter |
| 54H | | The keywords, grouped by first letter |

FW-2. A keyword entry must be: control byte, name, token (2 bytes), address of the routine (2 bytes). The letter address points to the second character of the first keyword with that letter (R, all five tables).

FW-3. The low half of the control byte is the length of the name that follows. The high half belongs to the keyword before it (R). After the last keyword, one more control byte with length 0 holds the high half of the last keyword.

FW-4. The high half must be 8 for manual use only, AH for program use only, and CH for both. Add 1 for the last keyword with its first letter (D). The reason is that `NEW`, `RUN`, `LIST`, `CONT` and `MERGE` have 8, and `CHAIN`, `FOR`, `GOSUB` and `AREAD` have AH. The added 1 fits all keywords in the five tables except `OUTSTAT`. The CE-150 printer table uses EH, and its meaning is not known.

FW-5. The two TRAMsoft device numbers must be 12 (0CH) with the name `PAR`, and 15 (0FH) with the name `DISK` (M vii). The CE-150 and CE-158 tables hold exactly the numbers of the list on page vii: `CMT` 1, `MGP` 2, `COM` 8 and `LPRT` 9 (R). This shows that byte 01H is the device number of the manual.

### 5.2 Tokens

FW-6. The high byte of a private token gives the place of the table (R FAA4 to FAB0). E0H to E7H mean PV=0, and E8H to EFH mean PV=1. The low 3 bits select the page: 0 is 8000H, 1 is 8800H, and so on to 7 for B800H. The CE-150 at B000H has E6H, its cassette table at B800H has E7H, and the CE-158 at 8000H has E8H.

FW-7. With the addresses of HW-11, the private tokens must be E1xxH for the table `PAR` at 8800H and E2xxH for the table `DISK` at 9000H (D). A table at 8000H is not possible. Its tokens would be E0xxH, and the search routine of the system ROM skips an entry up to the first byte above E0H. With a token E0xxH it does not stop at the token, so only the first keyword of each letter can be found (test T-3, decision Q1). If the ROM moves, the tokens change.

FW-8. The low byte must be below 80H for a function and 80H or more for a statement (R, all tables, and a comment in the CE-158 disassembly).

FW-9. Commands that also exist on the Sharp peripherals must use the same token, because `OPN` chooses the device for them (R):

| Keyword | Token |
|---|---|
| `CONSOLE` | F0B1H |
| `ZONE` | F0B4H |
| `LLIST` | F0B8H |
| `LPRINT` | F0B9H |
| `TAB` | F0BBH |

### 5.3 Search order and `OPN`

FW-10. The system ROM looks for tables at B800H, B000H, and down to 8000H, first with PV=0 and then with PV=1 (R E4A8). So the TRAMsoft module comes after the CE-150 and before the CE-158. This order decides the device for a shared token when no `OPN` is active.

FW-11. `OPN` is a command of the system ROM. The module only needs correct tables. `OPN` stores the table page divided by 2 at 79D1H, with bit 7 set for PV=1. `OPN` with no name stores 60H, which selects no peripheral. An unknown name gives ERROR 34 (R E457). An unknown device number in `PRINT #` or `INPUT #` gives ERROR 35 (R E4F0). The manual gives the same two errors (M vii).

FW-12. The system ROM calls the start routine of each table at power-on, and again on `CALL &E107` (R E107). The start routine must be safe to run again.

FW-13. The start routine must set the state of section 5.4 and install the routine of section 9.

### 5.4 State

FW-14. The ROM must keep this state in RAM (P for the place, decision Q7):

| Value | Start value | Source |
|---|---|---|
| Line length | 0 | M CS-4 |
| End code 1 | 1 (line feed) | M CS-4 |
| End code 2 | none | M CS-4 |
| Edge | 0 (BUSY) | M CS-4 |
| Block length of `ZONE` | 13 | M CS-11 |
| Print position | 0 | D, needed by `TAB` and the line break |
| Control line modes of ports A and B | "D" | M PI-5, needed by FW-22 |

### 5.5 Abbreviations

FW-15. The keywords must accept these abbreviations (M PI-12, CS-13, FS-25, FS-26, FE-17):

| Keyword | Short | Keyword | Short | Keyword | Short |
|---|---|---|---|---|---|
| `PCON` | `PC.` | `TAB` | none | `DLOAD` | `DL.` |
| `PFLAG` | `PF.` | `ZONE` | `Z.` | `DSAVE` | `DSA.` |
| `PGET` | none | `DCHAIN` | `DCH.` | `DSTAT$` | `DST.` |
| `PGET$` | `PG.` | `DCMD` | `DC.` | `DVERIFY` | `DV.` |
| `PREAD` | `PRE.` | `DEFDISK` | `DEF.` | `BACKUP` | `BA.` |
| `PSET` | `PS.` | `DFRE` | `DF.` | `CLOSE` | `CLO.` |
| `PWRITE` | `PW.` | `DIR` | none | `DRECPOS` | `DR.` |
| `CONSOLE` | `CONS.` | `DIR$` | `DIR.` | `DSHOW$` | `DS.` |
| `LLIST` | `LL.` | `PROGRAM` | `PRO.` | `OPEN` | `OPE.` |
| `LPRINT` | `LP.` | `INPUT #` | `I.#` | `PRINT #` | `P.#` |

FW-16. In the table, `PGET$` must come before `PGET`, `DIR$` before `DIR`, `DCMD` before `DCHAIN`, and `DSHOW$` before `DSAVE` and `DSTAT$` (D). The reason is that an abbreviation seems to take the first keyword that fits. The search routine for abbreviations was not read, so test T-3 must confirm this. `CLO.` can also mean `CLOAD` when a CE-150 is connected, and the manuals do not say which one wins.

## 6. Parallel port commands

These belong to the table `PAR`. All of them work manually and in a program.

| Syntax | Result | Page |
|---|---|---|
| `PCON port , {direction} {, {control1} {, {control2}}}` | | PI-4 |
| `PFLAG port` | 0 to 3 | PI-7 |
| `PGET (port , line)` | 0 or 1 | PI-7,1 |
| `PGET$ (port , line)` | `"L"` or `"H"` | PI-7,2 |
| `PREAD port` | 0 to 255, or 0 to 65535 for `"*"` | PI-8 |
| `PSET port , line , state` | | PI-8,1 |
| `PWRITE port , value` | | PI-9 |

FW-17. `port` is `"A"` or `"B"`, as a string constant or a string variable. `PREAD` and `PWRITE` also accept `"*"`, with port A as the high byte (M PI-8, PI-9). `line` is 0 to 7, and `state` is 0 or 1.

FW-18. `direction` has 8 letters, `I` or the letter `O`. The left letter is line 7 (M PI-4). A direction bit of 1 is an output (X).

FW-19. `PCON` needs the port and at least one more parameter. A parameter that is left out does not change (M PI-5).

FW-20. `PCON` must write the R65C21 control byte to `CRA` or `CRB` as follows (X for the bits, M PI-4 and PI-5 for the letters). Bits 0 and 3 are the show bits of TRAMCTL (HW-6). They are 1 for `+` and `-`, and 0 for `D`. The ROM polls and does not use an interrupt.

| Letter | Control line 1, bit 1 | Control line 2, bits 5 to 3 |
|---|---|---|
| `+` | 11 (bit 1 positive, bit 0 shows) | 011 (bit 4 positive, bit 3 shows, bit 5 input) |
| `-` | 01 (negative, shows) | 001 (negative, shows) |
| `D` | 00 (TRAMCTL hides the flag) | 000 (TRAMCTL hides the flag) |
| `H` | not allowed | 111 |
| `L` | not allowed | 110 |
| `P` | not allowed | 101 |
| `S` | not allowed | 100 |

FW-21. `PFLAG` must return bits 7 and 6 of `CRA` or `CRB`, moved to bits 1 and 0 (D). Then bit 1 is CA1 or CB1, and bit 0 is CA2 or CB2, as on PI-7. The flags are real flip-flops of TRAMCTL, so no pulse is lost.

FW-22. If a control line is set to `D`, `PFLAG` returns 0 for its flag. TRAMCTL does this (M PI-3, contradiction C12, HW-7). The ROM needs no mask.

FW-23. After `PREAD`, `PGET`, `PWRITE` or `PSET` on a port, both flags of that port must be 0 (M PI-3). TRAMCTL clears them on each read or write of OPA or OPB (HW-7). So the ROM must not read OPA only to clear the flags, because a read of OPA makes a strobe on CA2 in the modes `P` and `S`. This closes decision Q8.

FW-24. `PWRITE` and `PSET` must not change lines that are inputs (M PI-8,1, PI-9). `PREAD` must return the last written value for output lines (M PI-8). HW-17 gives the way if the LH5811 returns the pin.

## 7. Printer commands

`CONSOLE`, `LLIST`, `LPRINT`, `PROGRAM`, `TAB` and `ZONE` belong to the table `PAR`. All of them work manually and in a program.

| Syntax | Limits | Page |
|---|---|---|
| `CONSOLE length {, code1 {, code2} {; edge}}` | length 0 or 16 to 255, codes 0 or 1, edge 0 or 1 | CS-2 |
| `LLIST {first} {, {last}}` | line numbers or labels | CS-6 |
| `LPRINT {item} {, \| ; {item} ...}` | item is `TAB`, `USING`, a number or a string | CS-7 |
| `PROGRAM number \| label` | at most 255 modules | CS-8 |
| `TAB position` | 1 to the line length | CS-9 |
| `ZONE length` | 1 to 31 | CS-11 |

FW-25. To print a byte, the ROM must write it to port B with CB2 in mode `P`, then wait for the active edge on CB1 (D from CS-3). Edge 0 is the falling edge of BUSY. Edge 1 is the rising edge of ACKNOWLEDGE.

FW-26. The ROM must not wait for the printer before the first byte. CS-3 says that this byte can be lost if the printer is not ready.

FW-27. BREAK must stop a wait and a transfer at any time (M CS-1).

FW-28. End code 0 is 0DH and 1 is 0AH. Code 1 goes out first, then code 2 if it is set (M CS-3). `CONSOLE` with only a length keeps the other values (M CS-5, example 3).

FW-29. If the line length is not 0 and a line reaches it, the ROM must send the end code (M CS-2).

FW-30. `LLIST` must list only the active program module. It must print the square root, pi and yen characters as `SQR`, `PI` and `YEN`, and it must move a keyword that does not fit to the next line (M CS-6).

FW-31. `PROGRAM` makes a module active, so that it can be edited. ERROR 11 means that the number or label does not exist (M CS-8).

FW-32. `TAB n` prints spaces until n characters are on the line, so the next character is number n+1 (D from the printout on CS-10). `TAB` never moves left. ERROR 53 means that the position is larger than the line length (M CS-9). The manual does not say what `TAB` does when the length is 0.

FW-33. A comma in `LPRINT` moves to the next block of the `ZONE` length. Text and numbers are at the left of the block. If an item is longer than the block, the next item follows without a space (M CS-11).

## 8. Floppy commands

These belong to the table `DISK`. The drive is a COMMODORE VC 1541 or a compatible one.

### 8.1 Commands

| Syntax | Use | Page |
|---|---|---|
| `DCHAIN name {, line \| label}` | Program only | FS-2 |
| `DCMD command {, drive}` | Both | FS-3 |
| `DEFDISK drive` | Both | FS-5 |
| `DFRE drive` | Function | FS-7 |
| `DIR {drive}` | Manual only | FS-8 |
| `DIR$ entry` | Function | FS-11 |
| `DLOAD name` | Manual only | FS-13 |
| `DLOAD I name {; start}`, `DLOAD M name {; start}` | Both | FS-14, FS-15 |
| `DLOAD P name` | Both | FS-16 |
| `DLOAD V name ; variable {, variable ...}` | Both | FS-17 |
| `DSAVE name` | Both | FS-18 |
| `DSAVE I name ; start , end` | Both | FS-19 |
| `DSAVE M name ; start , end {, autostart}` | Both | FS-20 |
| `DSAVE P name` | Both | FS-21 |
| `DSAVE V name ; variable {, variable ...}` | Both | FS-22 |
| `DSTAT$ drive` | Function | FS-23 |
| `DVERIFY` with the syntax of each `DLOAD` form | Both | FS-24 |
| `BACKUP drive1 TO drive2` | Both | FE-3 |
| `CLOSE file` | Both | FE-4 |
| `DRECPOS file , record , byte` | Both | FE-5 |
| `DSHOW$ file` | Function | FE-6 |
| `INPUT #-15 , file , variable {, variable ...}` | Both | FE-7 |
| `OPEN file , drive , channel {, descriptor}` | Both | FE-8 |
| `PRINT #-15 , file , item {, \| ; item ...} {;}` | Both | FE-11 |

`DLOAD` must have the control value for both uses, and the ROM must refuse the form without a letter in a program (D). The other forms of `DLOAD` are allowed there, and all forms share one keyword.

FW-34. A command without a drive number must use device 8 (M FI-2).

FW-35. Limits: drive 8 to 11, file 0 to 9, channel 0 to 15, record 1 to 65535, byte 1 to 254, record length 1 to 254, file name at most 16 characters, floppy command at most 40 characters (M FS-3, FS-9, FE-3 to FE-9).

### 8.2 Transfer

FW-36. The ROM must talk to the drive with the Commodore serial bus protocol in software: ATN, CLK and DATA with the steps and times of V VC-6 to VC-19. The outputs need open-collector buffers, because the pull-ups of one drive already need 4.6 mA and a port line can take 3.2 mA (V VC-4). The names of the lines and their port A bits are decision Q3.

FW-37. BREAK must not stop a load or a save. The ROM must remember the key and stop the program after the transfer (M FI-2). The ROM must also disable interrupts while it receives a byte, because the drive does not wait inside a byte (V VC-10). The routine of section 9 is one of these interrupts.

FW-38. If no drive answers, the ROM must give ERROR 132 (M FI-3). No answer means that DATA is not low 1000 µs after ATN goes low (V VC-14).

FW-39. If `DLOAD` has no name, it is an error, because there is no "next file" on a disk (M FI-1). The drive handles the `*` joker in names.

FW-40. All files of `DSAVE` must have the type PRG (M FI-2). The first bytes of the file must hold the data type, so that `DLOAD` and `DVERIFY` can give ERROR 128 for the wrong type (D). Decision Q5 gives a format.

FW-41. `DLOAD` and `DSAVE` without a letter must work on the RESERVE memory in RESERVE mode, and on the program in RUN and PRO mode (M FS-13, FS-18). `DLOAD P` adds the program as a new module, and this module becomes active (M FS-16, FI-2).

FW-42. The letter `I` must use ME1, and `M` must use ME0 (M FS-14, contradiction C2). If `start` is missing, the data goes to the address from which it was saved. If a file has an autostart address, `DLOAD M` must start the program there (M FS-20).

FW-43. `DLOAD V` and `DSAVE V` must refuse to load data of the fixed variables `A$` to `Z$` into two-character variables (M FS-17).

### 8.3 Drive control

FW-44. `DCMD` must send its text to channel 15 without a change. An error of the drive gives no ERROR in some cases, and the user reads it with `DSTAT$` (M FS-3).

FW-45. `DSTAT$` must read channel 15 and return `nn,text,xx,yy`. This also clears the error in the drive (M FS-23).

FW-46. `DEFDISK n` must swap the device numbers of drive 8 and drive n, with device 11 as the temporary number (M FS-5). On a VC 1541 the command is `"M-W"` with address 77H, length 2, and the bytes n+20H and n+40H (V VC-31). Three such commands do the swap (V VC-32). If drive n does not exist, the old default drive stays on number 11 until it is switched off and on (D from FS-5).

FW-47. `BACKUP` must format the target disk with the name and the ID of the source disk, then copy all blocks (M FE-3). The original needs about 28 minutes. It must copy the blocks with `U1` and `U2` (V VC-26, VC-27).

### 8.4 Directory

FW-48. `DIR` must show the directory on the display when a program is in memory. ENTER shows the next line and repeats, and any other key stops (M FS-8). If no program is in memory, `DIR` must store the directory as program lines and set `CSIZE 1`.

FW-49. The formats are (M FS-9):

| Place | First line | File line |
|---|---|---|
| Display | `dd nnnnnnnnnnnnnnnn ii` | `bbbb nnnnnnnnnnnnnnnn ttt` |
| Program memory | `0: ss "nnnnnnnnnnnnnnnn" ii vv` | `zz:bbbb "nnnnnnnnnnnnnnnn" ttt` |

`d` is the drive, `n` the name, `i` the disk ID, `s` the version of the interface ROM (10 for 1.0), `v` the version of the drive, `b` the number of blocks, `t` the type and `z` the line number. The last line shows the free blocks.

FW-50. `DIR$ 0` must return the first line and `DIR$ n` line n, in the format for program memory without the line number. The entry after the last file gives the free blocks. A higher number gives an empty string (M FS-11).

### 8.5 Data files

FW-51. `OPEN` must create an OPEN variable, even if the drive reports an error (M FE-2). The variable has the name `on$` with n as the file number, and a length of 25 characters: drive 2, channel 2, name 16, type 1, mode 1, record length 3 (D from FE-2 and FE-6). It uses 32 bytes.

FW-52. `DSHOW$` must return these fields with commas, 30 characters in total. Numbers have spaces at the left, and the name has spaces at the right. If the variable does not exist, the result is an empty string (M FE-6).

FW-53. The descriptor is `"name,type,mode"` for sequential files and `"name,type,length"` for relative files. Types are `L`, `P`, `S` and `U`. Modes are `A`, `R` and `W`. For a relative file that exists, type and length can be missing. Without a descriptor, the drive gives a free buffer, and `"#n"` asks for buffer n (M FE-8, FE-9).

FW-54. `PRINT #` must convert numbers to text and send 0DH after each item, except when a semicolon follows the item (M FE-11, FE-12). A DIM variable can only be written one element at a time.

FW-55. `INPUT #` must read up to the next 0DH for each variable. For a numeric variable it must convert the text with the rules of `VAL`, so text that is not a number gives 0 and no error (M FE-2). If there is no more data, it gives ERROR 130 (M FE-7).

FW-56. `DRECPOS` must send the position command to channel 15: `"P"`, channel + 60H, record low byte, record high byte, byte number (V VC-29).

FW-57. `CLOSE` must close the channel and delete the OPEN variable. It must also delete the variable when the channel is no longer open (M FE-4).

## 9. Prevention of the automatic power-off

The manual calls this routine AAPO.

FW-58. The start routine must write 55H at 79DAH, and the address of an interrupt routine at 79DBH (high byte) and 79DCH (low byte). The system ROM calls that address from its interrupt handler when 79DAH holds 55H (R E1EA to E211). Bit 0 of the low byte is copied to PV, so with a ROM at PV=0 the routine must start at an even address (D).

FW-59. The interrupt comes from the serial output of the LH5810 of the PC-1500 (at F000H), not from the LH5811 of the module. The end of a transmission sets bit 3 of its interrupt register, and the hook runs only when one of the bits 1 to 3 is set and enabled (R E1F1, and `pc1500/components/rtl/LH5810.vhd`).

FW-60. The routine must set the power-off counter at 7B0AH to 0 and start the next transmission (D from page v.i, and `PC-1500.lib`). `PEEK &7B0A` then returns 0 while the routine works.

FW-61. `POKE &79DA,0` must stop the routine. `CSAVE` and `CLOAD` stop it too, and `CALL &E107` starts it again (M v.i).

FW-62. The tone of `BEEP` can change slightly (M v.i). This is not an error.

## 10. Decisions

The work can start with the proposals. A decision against a proposal changes the listed sections only.

| No. | Question | Proposal | Affects |
|---|---|---|---|
| Q1 | ROM address and tables | 8 KB at 8000H, PV=0. `PAR` at 8800H, `DISK` at 9000H with the standard and the extension commands. Code at 8000H to 87FFH and from 9800H. The first 2 KB cannot hold a table (FW-7) | 4.4, 5.2 |
| Q2 | Address of the LH5811 and TRAMCTL | Closed: ME1 9000H to 900FH and 9010H to 9013H (HW-5, HW-6, HW-12) | 4.4 |
| Q3 | Port A bits for the drive | PA0 ATN out, PA1 CLK out, PA2 DATA out, PA6 CLK in, PA7 DATA in. A 1 means the line is low, for outputs and for inputs. The bus is the wired AND of all pulls. RS1 drives RESET | 8.2 |
| Q4 | Interrupt output of the LH5811 | Closed: not connected. The ROM polls (HW-15) | 6, 7 |
| Q5 | Header of a disk file | 8 bytes: type letter, version 1, start address, length, autostart address, all high byte first. Type `B` for a program (also from `DSAVE P`), `R` for RESERVE, `M`, `I` and `V` | 8.2 |
| Q6 | Low byte of the tokens | Functions from 50H, statements from 80H, in table order | 5.2 |
| Q7 | RAM for the state | Closed by Q12: the module has its own RAM. A scan of the four ROM images found only 9 candidate bytes in the system RAM (`tram5801/docs/memory.md`). Taken by other peripherals: The CE-158 uses 7850H to 785AH, 79DDH to 79DFH and 79FAH to 79FEH, and the CE-150 uses 79E0H to 79F9H, so the module must not use them. The AAPO hook uses 79DAH to 79DCH. Find free bytes in the system RAM first | 5.4 |
| Q8 | Clear the flags of port A after a write when CA2 is in mode `P` or `S` | Closed: TRAMCTL clears the flags on a write (FW-23) | FW-23 |
| Q9 | `PGET` without parentheses | Accept it if the parser of the system ROM allows it | 6 |
| Q10 | Where the source lives | Closed: a new repository `tram5801` for the ROM, tests and documents. The RTL is in `pc1500/devices/tram`. The emulator code is in `sail5801` | 11 |
| Q11 | Code above 8 KB | A 16 KB ROM with two banks chosen by PU, as in the CE-158. Tokens and table addresses do not change | 4.4 |
| Q12 | RAM of the module | Taken: 2 KB of RAM in ME1 at 9800H to 9FFFH, for the state, the shadow bytes of the ports, the OPEN variables and a block buffer. The only system RAM that the ROM uses is the AAPO hook (79DAH to 79DCH) | 5.4 |

If an original module, a ROM dump or a TRAMsoft disk can be found, dump it before work on Q1, Q3, Q5 and Q6 starts. It answers all four, and it is the only way to read original disks.

## 11. Work packages

Each package can be tested alone. They are in the order of their dependencies.

| No. | Work | Files | Done when |
|---|---|---|---|
| W1 | Decide Q1 to Q10 | This document | Section 10 has no open entry |
| W2 | LH5811, TRAMCTL and the module in the emulator (P2.1): option `--tram`, ROM, registers, port B to a file, port A pins by script. A C model of the VC 1541 bus on D64 files (`tram_iec.c`) | `sail5801/src/c/tram.c`, `tram_iec.c`, `cpu_main.c`, `src/sail/pc1500_bus.sail`. Use `ce158.c` as the pattern | T-1 and T-11 pass, and `make test` still passes |
| W3 | ROM with the two tables, the start routine and an error for each command that does not exist yet | ROM source, built with `as5801` or `sdcc-pc1500` | T-2 and T-3 pass |
| W4 | Commands of section 6 | ROM source | T-4 passes |
| W5 | Commands of section 7 | ROM source | T-5 passes |
| W6 | Two VC 1541 drives in RTL on the serial bus lines, with D64 images on the microSD card of the Tang Nano 20K (V section 9) | `pc1500/devices/vc1541/`, `nano1500/` | V-1 to V-8 of the drive specification pass in GHDL and on the board |
| W7 | Serial bus routines and the commands of 8.1 to 8.4 | ROM source | T-6 and T-7 pass in GHDL or on the board, with W6 and W10 |
| W8 | Commands of 8.5 and `BACKUP` | ROM source | T-8 and T-9 pass on the board, with W6 and W10 |
| W9 | Section 9 | ROM source | T-10 passes |
| W10 | LH5811, TRAMCTL and the module in VHDL, on the 60-pin connector (P2.2, P2.3) | `pc1500/devices/tram/rtl/TRAM.vhd`, `TRAMCTL.vhd`. Use `devices/ce158/` and `devices/ce150/` as the pattern | The register test T-1 and the glue test T-11 give the same result in GHDL and in the emulator |
| W11 | Module in the FPGA of `nano1500` with the `VC1541` drives (P6). A real printer and a real drive are out of scope | `nano1500/rtl/` | T-5 and T-7 pass in the BASIC sessions through the bridge |

W4, W5 and W9 need only W3, so they can run at the same time. W10 needs only W1. The detailed packages P0 to P7 are in the plan of this work. W7 and W8 first run against the C drive of W2, and then against W6 and W10 in GHDL.

`sail5801` had uncommitted changes in `README.md` and `src/c/cpu_main.c` when this document was written. W2 changes the second file, so commit those changes first.

## 12. Acceptance tests

The expected values come from the examples of the manuals, except where the table says otherwise.

| No. | Test | Expected result | Covers |
|---|---|---|---|
| T-1 | Write and read all LH5811 registers and the TRAMCTL registers. Make both edges on the CA1, CA2, CB1 and CB2 inputs in each mode, in the emulator and in GHDL | The behavior of HW-5 to HW-9 and HW-14 to HW-17 | HW-5 to HW-9 |
| T-2 | `OPN "PAR"`, `OPN "DISK"`, `OPN "XYZ"`, `OPN`, `PRINT #-5,1` | 79D1H holds 44H, then 48H. ERROR 34. 60H. ERROR 35. The values 44H and 48H are for proposal Q1 | FW-1, FW-5, FW-11 |
| T-3 | Type each abbreviation of FW-15 in a program line and list it, with and without a CE-150 | The full keyword | FW-15, FW-16 |
| T-4a | `PCON "B","OOOOOIII","D","P"` | Direction B is F8H, control B is 2CH (with bit 2 set) | FW-18 to FW-20 |
| T-4b | `PCON "B","OIOOIIOI"` | Direction B is B2H | FW-18 |
| T-4c | Port A all outputs, `PWRITE "A",163` | PA0, PA1, PA5 and PA7 are high, the others low | FW-24 |
| T-4d | All lines inputs. PB0, PB2, PB3, PB7, PA1, PA5, PA6 and PA7 high, then `PREAD "*"` | 57997 | FW-17 |
| T-4e | `PWRITE "B",(PREAD "B"OR 32)`, then `PWRITE "B",(PREAD "B"AND 223)` | PB5 goes high, then low. The other lines do not change | FW-24 |
| T-4f | One active edge on CB1, then `PFLAG "B"` twice, `PREAD "B"`, `PFLAG "B"` | 2, 2, then 0 | FW-21, FW-23 |
| T-4g | The same with control line 1 at `D` | 0 | FW-22 |
| T-5a | The program of CS-10 | `0` to `7` in columns 1, 11, 21 and so on to 71, then an empty line, then `SHARP` in column 11 and `TRAMsoft` in column 31. Each line ends with 0DH | FW-25 to FW-32 |
| T-5b | The two programs of CS-12 | The two printouts in the translation | FW-33 |
| T-5c | `CONSOLE 80,0,1` and `CONSOLE 36,1;1`, then one `LPRINT` each | End code 0DH 0AH with the falling edge, then 0AH with the rising edge | FW-28 |
| T-5d | `LPRINT` with no printer, then BREAK | The PC-1500 stops the command | FW-27 |
| T-5e | `CONSOLE 20`, then `LLIST` of a program with a long line, a root, a pi and a yen character | No line is longer than 20 characters, no keyword is split, and the text has `SQR`, `PI` and `YEN`. This test is not in the manuals | FW-29, FW-30 |
| T-5f | Two programs loaded with `DLOAD P`, `PROGRAM 1`, `LLIST`, `PROGRAM 9` | The first program, then ERROR 11. This test is not in the manuals | FW-30, FW-31 |
| T-6a | `DCMD "N:Testdisk,Ts"`, then `DFRE 8` | 664. FS-4 and FS-10 do not print this number, but their blocks add up to it | FW-44 |
| T-6b | Save the files of FS-4, `DCMD "R:Spiel=Game"`, `DSTAT$ 8` | `62, FILE NOT FOUND,00,00` | FW-44, FW-45 |
| T-6c | `DCMD "S:Test*"`, `DSTAT$ 8` after the rename of FS-4 | `01, FILES SCRATCHED,03,00` | FW-45 |
| T-6d | `DIR` and `DIR$ 0` to `DIR$ 4` with the disk of FS-10 | The lists of FS-10 and FS-12 | FW-48 to FW-50 |
| T-6e | Drives 8, 9 and 10, `DEFDISK 10` | The first drive answers on 10, the third on 8 | FW-46 |
| T-7a | Save and load each data type, then `DVERIFY` | The same data, no error | FW-40 to FW-43 |
| T-7b | `DLOAD M` on a file of `DSAVE V`, and `DVERIFY` after one byte changed | ERROR 128 both times | FW-40 |
| T-7c | Any command with the drive off | ERROR 132 | FW-38 |
| T-7d | BREAK during a `DLOAD M` in a program. `DLOAD` with no name | The load ends, then the program stops. An error | FW-37, FW-39 |
| T-8a | Examples 1 to 5 of FE-12 and FE-13 | `TRAMsoft`, `12345`, `SHARP PC-1500`, `1.428571429E-01`. `DSHOW$ 2` is `" 8, 5,Test1.DAT       ,S,W,  0"` | FW-51 to FW-55 |
| T-8b | Example 6 of FE-14 | 0, 12345, 0, 1.428571429E-01, then ERROR 130 | FW-55 |
| T-8c | Example 7 of FE-14, then read all entries | 7 entries. Number 5 is `Dies ergibt einen einzigen Eintrag`. It has 34 characters, so read it into a string variable that `DIM` made long enough | FW-54 |
| T-8d | Examples 1 to 4 of FE-15 and FE-16 | The six fields come back from record 20 | FW-56 |
| T-8e | `OPEN` with a file number in use, `CLOSE` with an unknown one | ERROR 5, ERROR 6 | FW-51, FW-57 |
| T-9 | `BACKUP 8 TO 9` | The two D64 images have the same files, name and ID | FW-47 |
| T-10 | Wait longer than the power-off time. Do it again after `POKE &79DA,0`, and after `CALL &E107` | On, off, on | FW-58 to FW-61 |
| T-11 | The truth table of TRAMCTL: all modes, both edges, clear on a read and on a write, hide in mode `D`, the strobe width, the handshake. Same trace in C and in VHDL | Every row passes | HW-7, C11, C12 |
| T-12 | The module with a CE-150 and a CE-158 in the emulator: `OPN "PAR"`, `LPRINT`, `OPN "MGP"`, `LPRINT`, a CE-158 command | Each goes to its own device. No address clash | HW-11, FW-10 |
| T-13 | `--tram` with `--xram` | A clear error message | HW-13 |
| T-14 | The timing table of the ROM against VC-8, and 100000 random bus transfers against the C drive | No time violation | FW-36, FW-37 |
| T-15 | `PCON "A"` with the drive idle, then `DIR`, then `PREAD "A"` | The direction of port A is back as the user set it | FW-36 |
| T-16 | The shared tokens F0B1H, F0B4H, F0B8H, F0B9H and F0BBH with only the module, then with a CE-158 and `OPN` | The right device runs | FW-9, FW-10 |
| T-17 | A cold start with the module and a CE-158: `NEW0`, `CALL &E107` | No error. The message `NEW 0 ...` can show | FW-61 |

## 13. Error numbers

| Error | Meaning | Source |
|---|---|---|
| 5 | The file number already has an OPEN variable | M FE-10 |
| 6 | The file number has no OPEN variable | M FE-4, FE-5, FE-7, FE-11 |
| 10 | Not enough memory for the OPEN variable | M FE-10 |
| 11 | The program module or label does not exist | M CS-8 |
| 34 | The device name does not exist. From the system ROM | M vii, R E497 |
| 35 | The device number does not exist. From the system ROM | M vii, R E527 |
| 53 | `TAB` is larger than the line length | M CS-9 |
| 128 | Wrong data type, or `DVERIFY` found a difference | M FI-3 |
| 129 | Not enough memory to load a program | M FI-3 |
| 130 | Read error, or no more data for `INPUT #` | M FI-3, FE-7 |
| 131 | Write error | M FI-3 |
| 132 | The drive is not ready | M FI-3 |

The manuals do not give an error number for a parameter outside its limits. Use the number that the system ROM gives for the same mistake.
