# TRAMsoft Parallel/Floppy Interface: Floppy Interface and Standard Command Set

> English translation of `TRAMsoft-Parallel-Floppy-Interface_Floppy-Interface-Standard.pdf` (German original, 29 pages). Page labels are the printed ones. The syntax diagrams of the original are written here as syntax lines. `[x]` marks a parameter. Parts in `{ }` are optional.

---

## General information on operation as a floppy interface (page FI-1, 01/12/84)

### Connecting the interface and the drive

The Parallel/Floppy Interface is connected with the 60-pin peripheral connector directly to the PC-1500, to the CE-150, or to the TRAMsoft Expansion Box.

The cable that connects the floppy drive to the interface comes with the floppy drive. To connect several drives to the computer, connect the second drive to the first one, and so on (see the manual of the floppy drive). The socket on the interface is on the back, next to the 25-pin Cannon connector.

### Other connection options

While the floppy drive is connected, you can also connect a printer with a CENTRONICS interface, or use 8 lines as a parallel input/output interface. This needs the matching software package.

### Comparison of tape and floppy

Saving and loading the RESERVE memory, programs and data works with the floppy basically in the same way as with tape.

With tape, `CLOAD` (or `FLOAD` with TOOL2) without a filename simply loads the next possible file. With the floppy you must always give a filename, or at least a part of it (see "Joker"). The filename is not displayed when a file is loaded from floppy.

### LEDs of the floppy drive

- The green LED lights as soon as the drive is switched on.
- The red LED lights when a channel is opened, and goes off as soon as it is closed again.
- If the red LED blinks, an error has occurred and the drive holds a matching error message, which you can read with `DSTAT$` (see page FS-23). The LED goes off when the error message is read with `DSTAT$`, or when a new instruction is sent to the drive.

For a more detailed description of the LEDs, see the manual of the floppy drive.

## Continued (page FI-2)

### Default drive / default disk

If several disk drives are connected to the same computer, one of them must always be defined as the default drive. All instructions without a drive number refer to this drive. After switch-on, the default drive is the one set to device number 8 (factory setting of the floppy drive). You can redefine the default drive with the `DEFDISK` instruction (see page FS-5).

### Active program module

"Active program module" means the program module that can be edited. If several program modules were loaded into memory with `MERGE` or `DLOAD P`, the module loaded last is always the active one. With TOOL1 of the TRAMsoft Toolkit you can make any program module in memory the active one, and so make it editable.

### Program type

In the directory, every file is marked with a file type. All files saved with `DSAVE` have the file type program (PRG), whatever kind of data they hold. Only with the `OPEN` command of the command set extension can you create other file types (see the description of the `OPEN` statement).

### The "joker"

To address several files with one instruction, or to abbreviate filenames, there is a so-called "joker" (`*`). With it you can, for example, delete several files with one SCRATCH command. For the meaning and use of the "joker", see the manual of the floppy drive.

### Effect of the BREAK key

Saving or loading programs or data cannot be aborted with BREAK. The key press is stored, however, and the program stops after the transfer is complete.

## Error messages (page FI-3)

| Error | Meaning |
|---|---|
| ERROR 128 | The data type parameter does not match the data type of the file, or `DVERIFY` found a difference while checking a file. |
| ERROR 129 | There is not enough memory to load a program (same as ERROR 42). |
| ERROR 130 | Read error. The error message of the floppy drive can be read with `DSTAT$`. |
| ERROR 131 | Write error. The error message of the floppy drive can be read with `DSTAT$`. |
| ERROR 132 | The floppy drive is not ready. |

The actual error messages are created by the drive itself and can be read with `DSTAT$` (see page FS-23).

---

## BASIC instructions: CE-150 and floppy compared (page FS-1)

(Supplement to the chart in the PC-1500 manual, page 127.)

| CE-150 | Floppy | Direction |
|---|---|---|
| `CSAVE` | `DSAVE` | Computer to storage |
| `CLOAD ?` | `DVERIFY` | Compare |
| `CLOAD` | `DLOAD` | Storage to computer |
| `CHAIN` | `DCHAIN` | Storage to computer |
| --- | `DSAVE P` | Computer to storage |
| --- | `DVERIFY P` | Compare |
| `MERGE` | `DLOAD P` | Storage to computer |
| `CSAVE M` | `DSAVE M` | Computer to storage |
| --- | `DVERIFY M` | Compare |
| `CLOAD M` | `DLOAD M` | Storage to computer |
| --- | `DSAVE I` | Computer to storage |
| --- | `DVERIFY I` | Compare |
| --- | `DLOAD I` | Storage to computer |
| `PRINT#` | `DSAVE V` | Computer to storage |
| --- | `DVERIFY V` | Compare |
| `INPUT#` | `DLOAD V` | Storage to computer |

The syntax of the BASIC instructions of the floppy interface is basically the same as that of the CE-150. Only the BASIC keywords and the "data type" parameter differ.

This parameter means:

| Data type | Meaning |
|---|---|
| (none) | The whole BASIC program (in RESERVE mode: the RESERVE memory) |
| P | Only the active program module |
| M | Machine program (memory area) |
| I | Like M, but in the I/O area |
| V | Variables (fixed and DIM variables) |

The exact syntax of each BASIC instruction of the floppy interface is described in detail below.

---

## DCHAIN (page FS-2)

Loads a BASIC program from the default disk during program execution, and continues execution at the given line of the loaded program.

```
DCHAIN [program-name] {, [line-number | label]}
```

- [program name] (string constant or variable): the program to load and run.
- [line number] or [label]: where the loaded program is started. If nothing is given, execution starts at the first line.

Notes:

- `DCHAIN` corresponds to the `CHAIN` instruction of the CE-150.
- `DCHAIN` is a program statement and cannot be executed manually.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

For examples, see the PC-1500 manual, pages 136 to 138.

---

## DCMD (pages FS-3 and FS-4, 11/09/85)

Sends a floppy system command to the given drive.

```
DCMD [floppy-system-command] {, [drive-number]}
```

- [floppy system command] (string constant or variable): the instruction to the floppy drive including parameters, as in the list below or as described in the manual of the floppy drive.
- [drive number]: the drive that receives the system command. If nothing is given, the command goes to the default drive.

Notes:

- Some errors do not lead to an ERROR and can only be detected with `DSTAT$`, for example "FILE NOT FOUND".
- `DCMD` can be executed manually or under program control.

### List of floppy system commands

| Function | Statement |
|---|---|
| NEW | `DCMD "N:diskname,ID"` |
| INITIALIZE | `DCMD "I:"` |
| VALIDATE | `DCMD "V:"` |
| COPY | `DCMD "C:filename=filename1,filename2,etc."` |
| RENAME | `DCMD "R:new-filename=old-filename"` |
| SCRATCH | `DCMD "S:filename1,filename2,etc."` |

`DCMD` is also used to send the direct access commands. These can only be used together with the `OPEN` statement.

For more detail, see the manual of the floppy drive.

> CAUTION: A floppy system command can be at most 40 characters long. The floppy drive rejects longer instructions as a syntax error.

### Examples (page FS-4)

New disks must be formatted with NEW before use:

```basic
DCMD "N:Testdisk,Ts"
```

This statement formats the disk and gives it the name "Testdisk" and the identification "Ts".

> Caution: If possible, do not use the same identification more than once, so that the drive can detect a disk change.

Various files are now saved on the disk, giving this directory:

```
0:  10 "Testdisk        " Ts 2A
1:   3 "Test1"             PRG
2:   9 "Test2"             PRG
3:  38 "Text"              PRG
4:  24 "Testprogramm"      PRG
5:   1 "Testdaten"         PRG
6:  72 "Adressen"          PRG
7: 517 BLOCKS FREE.
```

Now rename the program "Testprogramm" to "Demoprogramm":

```basic
DCMD "R:Demoprogramm=Testprogramm"
```

After the statement

```basic
DCMD "R:Spiel=Game"
```

the red LED starts to blink, and

```basic
DSTAT$ 8
```

returns the error message `"62, FILE NOT FOUND,00,00"`.

Now delete all test files:

```basic
DCMD "S:Test*"
DSTAT$ 8
```

This returns the message `"01, FILES SCRATCHED,03,00"`. The directory now looks like this:

```
0:  10 "Testdisk        " Ts 2A
1:  38 "Text"              PRG
2:  24 "Demoprogramm"      PRG
3:  72 "Adressen"          PRG
4: 530 BLOCKS FREE.
```

---

## DEFDISK (pages FS-5 and FS-6)

Sets the default drive.

```
DEFDISK [drive-number]
```

- [drive number] (numeric expression): the drive to be defined as the default drive.

### Explanation

If several drives are connected to the computer, they must have different drive numbers (also called device numbers). The drive number is set by hardware. It can be changed by cutting connections inside the floppy drive. Device numbers 8 ... 10 are possible. Device number 11 cannot be used, because it is used for switching the default drive. For instructions on changing the device number, see the manual of the floppy drive.

After switch-on, the drive with device number 8 is the default drive. The device number can then be changed by software. `DEFDISK` swaps the device number of the current default drive with that of the given drive.

Notes:

- If you give a drive that does not exist, the default drive can no longer be selected, that is, the drive must be switched off and on again.
- After a drive is switched off, its hardware device number applies again.
- `DEFDISK` can be executed manually or under program control.

### Example (page FS-6)

Configuration: the PC-1500 is connected to drive L1 (device 8). L2 (device 9) is connected to L1, and L3 (device 10) to L2.

```
  PC-1500 ---- L1 (8) ---- L2 (9) ---- L3 (10)
```

After switch-on, the drive with device number 8, that is L1, is the default drive. The statement

```basic
DEFDISK 10
```

defines drive L3 as the default drive, so that this assignment applies:

| Drive | Device number |
|---|---|
| 1 | 10 |
| 2 | 9 |
| 3 | 8 |

After a drive is switched off, its hardware device number applies again.

> Caution: If drive L1 is switched off and on again in the case above, drives L1 and L3 both have device number 8. Avoid this state if at all possible: both drives now write to the data bus at the same time, which can lead to undefined states and can damage the computer or the drives. In the case shown, drive L3 must also be switched off and on again.

---

## DFRE (page FS-7)

Returns the number of free blocks on the given disk.

```
DFRE [drive-number]
```

Result: a numeric value.

- [drive number] (numeric expression): the drive whose number of free blocks is returned.

Note: `DFRE` can be executed manually or under program control.

---

## DIR (pages FS-8 to FS-10)

Lists the directory of the disk in the given drive, either in the display or into program memory.

```
DIR {[drive-number]} {ENTER}
```

- [drive number] (numeric expression): the drive whose disk directory is listed. If nothing is given, the directory of the default disk is listed.

Notes:

- If there is a BASIC program in memory, the directory is listed in the display. Pressing ENTER shows the next entry. The ENTER key auto-repeats here. Pressing any other key ends the directory display.
- To load the directory into program memory, first clear the memory with `NEW`. In this case `CSIZE 1` is set automatically.
- `DIR` can only be executed manually.

### Format of the directory in the display (page FS-9)

The first line (header) has this format:

```
dd nnnnnnnnnnnnnnnn ii
```

where d = drive number, n = disk name (max. 16 characters), i = disk identification.

The last line shows the number of free blocks.

The entries for the files have this format:

```
bbbb nnnnnnnnnnnnnnnn ttt
```

where b = number of blocks used by this file (1 block = 256 bytes), n = filename (max. 16 characters), t = file type (see the floppy disk manual for details).

### Format of the directory in program memory

The first line (header) has this format:

```
0:  ss "nnnnnnnnnnnnnnnn" ii vv
```

where 0 = line number, s = version number of the floppy interface software, n = disk name (max. 16 characters), i = disk identification, v = version number of the disk drive software.

The last line shows the number of free blocks.

The entries for the files have this format:

```
zz:bbbb "nnnnnnnnnnnnnnnn" ttt
```

where z = line number, b = number of blocks used (1 block = 256 bytes), n = filename (max. 16 characters), t = file type.

### Examples (page FS-10)

Directory in the display:

```
  8 Testdisk        Ts
   12 Demo-Programm    PRG
    5 Adressen         PRG
  647 BLOCKS FREE.     PRG
```

The same directory in program memory, listed on the CE-150:

```
0:  10 "Testdisk        " Ts 2A
1:  12 "Demo-Programm"     PRG
2:   5 "Adressen"          PRG
3: 647 BLOCKS FREE.
```

Explanations:

- The floppy interface has software version 1.0 (visible only in memory).
- The directory was made by drive number 8 (visible only in the display).
- The disk has the name "Testdisk" and the identification "Ts".
- The floppy drive has software version 2A (visible only in memory).
- The two files "Demo-Programm" and "Adressen" are stored on the disk. Both are of type program (PRG).
- The file "Demo-Programm" uses 12 blocks, the file "Adressen" 5 blocks.
- 647 free blocks are still available on the disk.

---

## DIR$ (pages FS-11 and FS-12)

Returns the given entry of the directory of the disk in the default drive.

```
DIR$ [entry-number]
```

Result: text.

- [entry number] (numeric expression): the number of the entry to read.

Notes:

- Entry number 0 returns the header line with the disk name.
- Entry number "number of files plus one" returns the number of free blocks.
- Higher entry numbers return empty strings.
- The resulting string has the same format as when the directory is loaded into program memory, where the line number corresponds to the entry number.
- The resulting string is always 32 characters long, except for the free blocks line and empty strings.
- `DIR$` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

### Examples (page FS-12)

Based on the directory shown on page FS-10, these expressions are possible:

```
DIR$0
  10 "Testdisk        " Ts 2A
DIR$1
  12 "Demo-Programm"    PRG
DIR$2
   5 "Adressen"         PRG
DIR$3
 647 BLOCKS FREE.
DIR$4
```

---

## DLOAD (page FS-13)

Loads a BASIC program, or the RESERVE memory, from the default disk.

```
DLOAD [program-name]
```

- [program name] (string constant or variable): the program to load.

Notes:

- `DLOAD` corresponds to the `CLOAD` instruction of the CE-150.
- To load BASIC programs, the computer must be in RUN or PRO mode.
- To load the RESERVE memory, the computer must be in RESERVE mode.
- `DLOAD` can only be executed manually.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DLOAD I (page FS-14)

Loads a given memory area from the default disk into memory in the I/O area (Wagner memory expansion).

```
DLOAD I [program-name] {; [start]}
```

- [program name] (string constant or variable): the name of the memory area to load.
- [start] (numeric expression): the address from which the memory area is loaded. If nothing is given, the area is loaded at the address from which it was saved to disk.

Notes:

- The memory in the I/O area can be accessed with `PEEK#` and `POKE#`.
- `DLOAD I` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DLOAD M (page FS-15)

Loads a given memory area (machine program) from the default disk.

```
DLOAD M [program-name] {; [start]}
```

- [program name]: the name of the memory area to load.
- [start]: the address from which the memory area is loaded. If nothing is given, the area is loaded at the address from which it was saved to disk.

Notes:

- `DLOAD M` corresponds to the `CLOAD M` instruction of the CE-150.
- `DLOAD M` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DLOAD P (page FS-16)

Loads a BASIC program from the default disk and appends it as a further program module to the programs already in memory.

```
DLOAD P [program-name]
```

- [program name]: the program to load.

Notes:

- `DLOAD P` corresponds to the `MERGE` instruction of the CE-150.
- `DLOAD P` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DLOAD V (page FS-17)

Loads variables from the default disk.

```
DLOAD V [file-name] ; variable-name {, variable-name ...}
```

- [file name] (string constant or variable): the file to load.
- [variable name]: the list of variables into which the file is loaded.

Notes:

- `DLOAD V` corresponds to the `INPUT#` instruction of the CE-150.
- Data saved from the fixed string variables `A$` ... `Z$` can only be loaded back into fixed string variables, not into two-character string variables. This is with regard to `REDIM` in TOOL3.
- `DLOAD V` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

---

## DSAVE (page FS-18)

Saves a BASIC program, or the RESERVE memory, to the default disk.

```
DSAVE [program-name]
```

- [program name] (string constant or variable): the name under which the program is saved on the disk.

Notes:

- `DSAVE` corresponds to the `CSAVE` instruction of the CE-150.
- To save BASIC programs, the computer must be in RUN or PRO mode.
- To save the RESERVE memory, the computer must be in RESERVE mode.
- `DSAVE` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DSAVE I (page FS-19)

Saves a given memory area from the I/O area to the default disk (Wagner memory expansion).

```
DSAVE I [program-name] ; [start] , [end]
```

- [program name]: the name under which the memory area is saved.
- [start]: the address from which the memory area is saved.
- [end]: the address up to which the memory area is saved.

Notes:

- The memory in the I/O area can be accessed with `PEEK#` and `POKE#`.
- `DSAVE I` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DSAVE M (page FS-20)

Saves a given memory area (machine program) to the default disk.

```
DSAVE M [program-name] ; [start] , [end] {, [autostart]}
```

- [program name]: the name under which the memory area is saved.
- [start]: the address from which the memory area is saved.
- [end]: the address up to which the memory area is saved.
- [autostart]: the address where execution of the machine program starts after loading.

Notes:

- `DSAVE M` corresponds to the `CSAVE M` instruction of the CE-150.
- `DSAVE M` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DSAVE P (page FS-21)

Saves the active program module to the default disk.

```
DSAVE P [program-name]
```

- [program name]: the name under which the program module is saved.

Notes:

- `DSAVE P` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

## DSAVE V (page FS-22)

Saves variables to the default disk.

```
DSAVE V [file-name] ; variable-name {, variable-name ...}
```

- [file name]: the name of the file in which the variables are saved.
- [variable name]: the list of variables to save.

Notes:

- `DSAVE V` corresponds to the `PRINT#` instruction of the CE-150.
- Data saved from the fixed string variables `A$` ... `Z$` can only be loaded back into fixed string variables, not into two-character string variables. This is with regard to `REDIM` in TOOL3.
- `DSAVE V` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

---

## DSTAT$ (page FS-23)

Returns the status of the given drive and clears any error message.

```
DSTAT$ [drive-number]
```

Result: text.

- [drive number] (numeric expression): the drive whose status is read.

Format of the status messages: `nn,ttt...ttt,xx,yy`

where n = error number, t = error text, x = track, y = sector.

Notes:

- If the status is read immediately after switch-on, `DSTAT$` returns the DOS version in plain text.
- If the status is read while the red LED is not blinking, `DSTAT$` returns `"00, OK,00,00"`, except after SCRATCH.
- After SCRATCH, `DSTAT$` returns the number of deleted files in place of the track.
- For the list of error messages and a detailed description, see the manual of the floppy drive.
- `DSTAT$` can be executed manually or under program control.

---

## DVERIFY (page FS-24)

Compares programs and data on the default disk with those in the computer.

```
DVERIFY { P | M | I | V } ...
```

The syntax of the `DVERIFY` statement is exactly that of the `DLOAD` statement for the same data type.

Notes:

- If a difference is found while comparing programs or data, ERROR 128 occurs.
- `DVERIFY` can be executed manually or under program control.
- If several drives are connected, the default drive can be set with `DEFDISK` (page FS-5).

---

## List of instructions (pages FS-25 and FS-26)

| Command | Abbreviation | Short description | Page |
|---|---|---|---|
| DCHAIN | DCH. | Loads a BASIC program from the default disk during program execution and continues at the given line of the loaded program. | FS-2 |
| DCMD | DC. | Sends a floppy system command to the given drive. | FS-3 |
| DEFDISK | DEF. | Sets the default drive. | FS-5 |
| DFRE | DF. | Returns the number of free blocks on the given disk. | FS-7 |
| DIR | -- | Lists the directory of the disk in the default drive, either in the display or into program memory. | FS-8 |
| DIR$ | DIR. | Returns the given entry of the directory of the disk in the default drive. | FS-11 |
| DLOAD | DL. | Loads a BASIC program, or the RESERVE memory, from the default disk. | FS-13 |
| DLOAD I | DL.I | Loads a given memory area from the default disk into memory in the I/O area. | FS-14 |
| DLOAD M | DL.M | Loads a given memory area from the default disk. | FS-15 |
| DLOAD P | DL.P | Loads a BASIC program from the default disk and appends it as a further program module to the programs already in memory. | FS-16 |
| DLOAD V | DL.V | Loads variables from the default disk. | FS-17 |
| DSAVE | DS. | Saves a BASIC program, or the RESERVE memory, to the default disk. | FS-18 |
| DSAVE I | DS.I | Saves a given memory area from the I/O area to the default disk. | FS-19 |
| DSAVE M | DS.M | Saves a given memory area to the default disk. | FS-20 |
| DSAVE P | DS.P | Saves the active program module to the default disk. | FS-21 |
| DSAVE V | DS.V | Saves variables to the default disk. | FS-22 |
| DSTAT$ | DST. | Returns the status of the given drive and clears any error message. | FS-23 |
| DVERIFY | DV. | Compares the data on the default disk with those in the computer. | FS-24 |
