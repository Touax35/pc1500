# TRAMsoft Parallel/Floppy Interface: Users Guide

> Markdown version of `TRAMsoft-Parallel-Floppy-Interface_Users-Guide.pdf` (10 pages). The original is already in English. Its spelling and grammar mistakes are corrected here. Page labels are the printed ones.

---

## Title page (page i)

TRAMsoft, Ambühler & Müller

Parallel/Floppy Interface, Users Guide

16/09/85. Copyright by TRAMsoft Ambühler & Müller.

---

## TRAMsoft Parallel/Floppy Interface (page PF-1 e)

### Introduction

The TRAMsoft Parallel/Floppy Interface can be used as:

- a 16-bit parallel input/output interface (using ports A and B)
- an interface to any printer with a CENTRONICS standard interface (port B)
- an interface to up to 4 COMMODORE VC 1541 floppy drives (port A)

You can connect the printer and the floppy drives at the same time.

### Power-up sequence

To prevent hardware destruction or data loss, always follow this power-up sequence:

1. Make sure that no peripheral device is switched on.
2. Switch on the SHARP PC-1500/PC-1500A.
3. Switch on all peripheral devices in any order.

### Power-off sequence

For the same reason, follow this power-off sequence:

1. Switch off all peripheral devices in any order.
2. Switch off the SHARP PC-1500/PC-1500A.

### Anti Auto Power Off feature (AAPO)

If the SHARP PC-1500/PC-1500A is switched off by its auto power off feature, all its peripheral devices must be switched off before the PC-1500/A is switched on again. To prevent this uncomfortable situation, the TRAMsoft Parallel/Floppy Interface has an anti auto power off feature, which prevents the PC-1500/A from switching off by issuing interrupts.

This feature is disabled after a `CLOAD` or `CSAVE` operation. To start it again, perform `CALL &E107`. The following message `NEW 0 ...` or `CHECK: ..` can be ignored.

`POKE &79DA,0` disables the AAPO feature.

---

## How to use the TRAMsoft Parallel Interface software (page PF-2 e)

### `PCON port, direction, control-signal-1, control-signal-2`

Controls the direction of the data signals and the functions of the control signals.

- Port: `"A"` or `"B"`
- Direction: `"I"` for input, `"O"` for output
- Control signal 1: `"+"`, `"-"` or `"D"`: set flag on a positive pulse, on a negative pulse, or disable the flag
- Control signal 2: used differently for ports A and B

### `PFLAG port`

Represents the status of the control signals (0 .. 3).

- Port: `"A"` or `"B"`

### `PGET(port, line)` or `PGET$(port, line)`

Represents the status of a certain line (0, 1 or `"L"`, `"H"`).

- Port: `"A"` or `"B"`
- Line: 0 .. 7

### `PREAD port`

Represents the status of the lines of one port or of both ports together (0 .. 255 or 0 .. 65535).

- Port: `"A"`, `"B"` or `"*"`

### `PSET port, line, value`

Sets a certain line to the specified status.

- Port: `"A"` or `"B"`
- Line: 0 .. 7
- Value: 0 or 1

### `PWRITE port, value`

Sets the lines of one port or of both ports together to the status specified by the value.

- Port: `"A"`, `"B"` or `"*"`
- Value: 0 .. 255 or 0 .. 65535

---

## How to use the TRAMsoft Printer software (page PF-3 e)

### `OPN device-name`

Specifies the device for the `LLIST` and `LPRINT` commands. This is only necessary if more than one printer is connected, for example a SHARP CE-150 and a printer on the TRAMsoft Parallel/Floppy Interface.

- Device name: `"MGP"` for the CE-150, `"PAR"` for the TRAMsoft Parallel/Floppy Interface

### `CONSOLE length, endcode-1, endcode-2, edge`

Specifies the number of characters per line, the end codes and the edge of the printer signal.

- Length: 16 .. 255, 0 for no end code
- End code 1, end code 2: characters sent to the printer at the end of the line. 0 for "Carriage Return" (&0D), 1 for "Line Feed" (&0A).
- Edge: 0 if the printer has a BUSY signal, 1 if it has an ACKNOWLEDGE signal. Always use pin 10 at the interface.

### `LLIST first-line, last-line`

Same function as `LLIST` of the CE-158, but always relative to the "current module".

### `LPRINT expression`

Same function as on the CE-158.

### `PROGRAM module-number` or `PROGRAM label`

Sets the specified program module as the "current module". The label can be any label in the program module.

### `TAB` / `ZONE`

Same function as on the CE-158.

---

## How to use the TRAMsoft Floppy Standard software (pages PF-4 e, PF-5 e)

### `DCHAIN program-name, start`

Loads a program from the floppy into memory and starts execution (same as the `CHAIN` operation of the CE-150).

### `DCMD floppy-command, drive-number`

Executes a floppy command (see the VC 1541 manual).

- Floppy command: `NEW`, `INITIALIZE`, `VALIDATE`, `COPY`, `RENAME`, `SCRATCH`
- Drive number: 8 .. 11 (default 8)

### `DEFDISK drive-number`

Makes the specified floppy drive the default drive (drive number 8). Applies only if more than one floppy drive is connected.

- Drive number: 8 .. 10 (11 is used to swap the drive numbers)

### `DFRE drive-number`

Represents the number of free blocks.

- Drive number: 8 .. 11

### `DIR drive-number`

Lists the files on the disk. If there is no program in memory, the full directory is stored as a program in memory. Otherwise each entry is shown in the display. ENTER goes to the next entry (ENTER auto-repeats).

- Drive number: 8 .. 11 (default 8)

### `DIR$ entry-number`

Represents the specified directory entry as a character string.

- Entry number: 0 .. number of files plus 1

### `DLOAD` / `DLOAD I` / `DLOAD M` / `DLOAD P` / `DLOAD V`

Performs a load operation.

| Command | Equivalent |
|---|---|
| `DLOAD` | `CLOAD` of the CE-150 |
| `DLOAD I` | `CLOAD M` of the CE-150, but for the memory bank with PV=1 |
| `DLOAD M` | `CLOAD M` of the CE-150 |
| `DLOAD P` | `MERGE` of the CE-150 |
| `DLOAD V` | `INPUT #` of the CE-150 |

### `DSAVE` / `DSAVE I` / `DSAVE M` / `DSAVE P` / `DSAVE V`

Performs a save operation.

| Command | Equivalent |
|---|---|
| `DSAVE` | `CSAVE` of the CE-150 |
| `DSAVE I` | `CSAVE M` of the CE-150, but for the memory bank with PV=1 |
| `DSAVE M` | `CSAVE M` of the CE-150 |
| `DSAVE P` | Saves only the "current module". The CE-150 has no equivalent. |
| `DSAVE V` | `PRINT #` of the CE-150 |

### `DSTAT$ drive-number`

Represents the status of the specified floppy drive as a string.

- Drive number: 8 .. 11

### `DVERIFY` / `DVERIFY I` / `DVERIFY M` / `DVERIFY P` / `DVERIFY V`

Compares data on disk with data in memory (same syntax as `DLOAD`).

---

## How to use the TRAMsoft Floppy Extension software (pages PF-6 e, PF-7 e)

### `BACKUP drive-number-1 TO drive-number-2`

Copies the contents of the disk in drive 1 to drive 2 (takes about 28 minutes).

- Drive number 1, drive number 2: 8 .. 11

### `CLOSE file-number`

Closes an open channel.

- Logical file number: 0 .. 9

### `DRECPOS file-number, record-number, byte-number`

Sets the read/write pointer to the specified byte in the specified record of a relative file.

- Logical file number: 0 .. 9
- Record number: 1 .. 65535
- Byte number: 1 .. 254

### `DSHOW$ file-number`

Represents the contents of an OPEN variable.

- Logical file number: 0 .. 9

### `INPUT #-device-number, file-number, variable-list`

Loads data from disk into variables.

- Device number: 15 for the floppy interface
- Logical file number: 0 .. 9
- Variable list: variables that receive the data

### `OPEN file-number, primary-address, secondary-address, file-descriptor`

Opens a channel.

- Logical file number: 0 .. 9
- Primary address: drive number 8 .. 11
- Secondary address: channel number 2 .. 14, 15 for commands
- File descriptor:
  - for sequential files: `filename,filetype,filemode`
  - for relative files: `filename,filetype,recordlength`
  - Filename: up to 16 characters
  - Filetype: `"L"` relative files, `"P"` program files, `"S"` sequential files, `"U"` user files
  - Filemode: `"A"` append (add data at the end of the file), `"R"` open for read, `"W"` open for write
  - Record length: number of bytes per record

See also the VC 1541 manual.

### `PRINT #-device-number, file-number, variable-list`

Writes data from variables to the floppy.

- Device number: 15 for the floppy interface
- Logical file number: 0 .. 9
- Variable list: list of variables or expressions

### The OPEN variable

The OPEN variable holds all information about an open channel. Each `OPEN` instruction creates an OPEN variable (maybe even if an ERROR occurs). A `CLOSE` command deletes the corresponding OPEN variable.

OPEN variables are named `o0` .. `o9`. BASIC cannot access them, except with `DSHOW$`. Never use `NEW 0` or `CLEAR` while files are open. If a file is not closed properly, data may be lost!

Contents of an OPEN variable:

```
pp,ss,nnnnnnnnnnnnnnnn,t,m,lll
```

| Field | Meaning | Length (characters) |
|---|---|---|
| p | Primary address | 2 |
| s | Secondary address | 2 |
| n | Filename | 16 |
| t | Filetype | 1 |
| m | Filemode | 1 |
| l | Record length | 3 |

---

## Example with a sequential file (page PF-8 e)

a) Open a new sequential file

```basic
OPEN 2,8,5,"Test1.DAT,S,W"
```

If the `OPEN` succeeds, the red LED stays on.

b) Print the OPEN variable

```
PRINT DSHOW$ 2
" 8, 5,Test1.DAT       ,S,W  0"
```

c) Write data to Test1.DAT

```basic
T$="SHARP PC-1500":DIM N(5):N(3)=1/7
PRINT #-15,2,"TRAMsoft",12345,T$,N(3)
```

d) Close the file Test1.DAT

```basic
CLOSE 2
```

The data held temporarily in the memory of the floppy drive is now written to the disk, and the red LED goes off.

e) Open the file Test1.DAT for reading

```basic
OPEN 0,8,12,"Test1.DAT,S,R"
```

The red LED comes on again.

f) Read data from Test1.DAT into variables

```basic
INPUT #-15,0,A$,B$,C$,D$
```

or

```basic
INPUT #-15,0,A,B,C,D
```

On disk, data is stored as strings, so it can always be read into string variables. If data is read into numeric variables, a `VAL` operation is performed. If the data cannot be converted into a numeric value, the result is zero. No ERROR ever occurs.

---

## Example with a relative file (page PF-9 e)

a) Open a new relative file

```basic
OPEN 9,8,10,"Test2.DAT,L,80"
```

If the `OPEN` succeeds, the red LED stays on.

b) Print the OPEN variable

```
PRINT DSHOW$ 9
" 8,10,Test2.DAT       ,L, , 80"
```

c) Write data into record 20 of Test2.DAT

```basic
VN$="Peter", NA$="Sample", ST$="Longstreet", PZ$="1234"
OT$="Ruemlang", TN$="123.45.67"

DRECPOS 9,20,1 :PRINT #-15,9,VN$
DRECPOS 9,20,16:PRINT #-15,9,NA$
DRECPOS 9,20,30:PRINT #-15,9,ST$
DRECPOS 9,20,50:PRINT #-15,9,PZ$
DRECPOS 9,20,55:PRINT #-15,9,OT$
DRECPOS 9,20,70:PRINT #-15,9,TN$
```

d) Read the saved data into the variables A$ .. F$

```basic
DRECPOS 9,20,1 :INPUT #-15,9,A$
DRECPOS 9,20,16:INPUT #-15,9,B$
DRECPOS 9,20,30:INPUT #-15,9,C$
DRECPOS 9,20,50:INPUT #-15,9,D$
DRECPOS 9,20,55:INPUT #-15,9,E$
DRECPOS 9,20,70:INPUT #-15,9,F$
```

e) Close the file Test2.DAT

```basic
CLOSE 9
```

The data is now stored on disk, and the red LED goes off.
