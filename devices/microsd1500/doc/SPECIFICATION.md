# microSD interface for the PC-1500: specification

This document says what the interface must do. The BASIC commands follow the floppy commands of the TRAMsoft Parallel/Floppy Interface, without drives: there is one microSD card, and no command has a drive number. The TRAMsoft manuals in [manual/](manual/) and [TRAMsoft-SPECIFICATION.md](TRAMsoft-SPECIFICATION.md) are the source. A requirement of that document is written `T FW-40`. Section 12 lists all differences.

`microsd1500-documentation.pdf` describes the earlier design, which this one replaces.

## 1. Hardware

The interface has an LH5810 (`LH5810_core`), an SPI byte port (`rtl/sd_spi_port.vhd`), a ROM and a RAM.

| Space | Range | Use |
|---|---|---|
| ME0, PV=0 | 8000H to 9FFFH | ROM, 16 KB in two banks. PU chooses the bank |
| ME1 | 9000H to 97FFH | LH5810, 16 registers, repeated |
| ME1 | 9800H to 9FFFH | RAM, 2 KB |

The interface works with a CE-150 and a CE-158. It does not work with the TRAMsoft module or with the extended RAM option, which use the same addresses.

The LH5810 pins:

| Pins | Use |
|---|---|
| PB0 to PB7 | Byte to send |
| PA0 to PA7 | Byte received |
| PC0 | 1 selects the card |
| PC1 | 1 is high speed (clk/2), 0 is start-up speed (clk/128) |
| PC2 | Each change transfers one byte |
| PC3 | 1 clears the CRC |
| PC4 | 1 turns the disk images off. The ROM sets it. It has no effect without `sd_image_port` |
| IRQ | 1 is ready (bit 4 of MSK) |
| CL1 | 1 is CRC good (bit 7 of MSK) |

## 2. ROM layout

The system ROM can search for keyword tables while PU has any value. Both banks thus hold the same bytes at the same addresses in these places:

- the entry points at 8000H, 4 bytes each (`RPU`, then `JMP`),
- the bank switch routines,
- the keyword table at 9000H,
- the start routine.

A routine in one bank calls a routine in the other bank only through the bank switch routines.

## 3. Card

- SDHC cards and SDSC cards of versions 1 and 2.
- A FAT32 volume, with or without an MBR partition table.
- Root folder only. Names have the form 8.3. The ROM changes letters to upper case.
- Each sector that the ROM writes is read back and compared.

## 4. Keywords

The table has the device name `DISK` and the device number 15, at 9000H (T FW-5, FW-7). The token is E2xxH. A function without an argument has a low byte of 5xH, a function with one argument 6xH, and a statement 8xH.

| Keyword | Token | Short form | Use |
|---|---|---|---|
| `DFRE` | E250H | `DF.` | Function |
| `DSTAT$` | E251H | `DST.` | Function |
| `DIR$` | E260H | `DIR.` | Function |
| `DSHOW$` | E261H | `DS.` | Function |
| `CLOSE` | E280H | `CLO.` | Typed and in a program |
| `DCMD` | E281H | `DC.` | Typed and in a program |
| `DCHAIN` | E282H | `DCH.` | In a program |
| `DIR` | E283H | none | Typed |
| `DLOAD` | E284H | `DL.` | Typed and in a program |
| `DRECPOS` | E285H | `DR.` | Typed and in a program |
| `DSAVE` | E286H | `DSA.` | Typed and in a program |
| `DVERIFY` | E287H | `DV.` | Typed and in a program |
| `OPEN` | E288H | `OPE.` | Typed and in a program |

In the table, `DCMD` comes before `DCHAIN`, `DIR$` before `DIR`, and `DSHOW$` before `DSAVE` and `DSTAT$` (T FW-16).

`PRINT #-15` and `INPUT #-15` are commands of the system ROM. The table header gives their entries.

## 5. Load and save

| Syntax | Use |
|---|---|
| `DSAVE name` | The program, or the reserve memory in RESERVE mode |
| `DSAVE M name ; start , end {, autostart}` | Memory in ME0 |
| `DSAVE I name ; start , end` | Memory in ME1 |
| `DSAVE P name` | The active program module |
| `DSAVE V name ; variable {, variable ...}` | Variables |
| `DLOAD name` | A program or the reserve memory. Typed only |
| `DLOAD M name {; start}` | Memory in ME0. Without `start`, a file with an autostart address runs |
| `DLOAD I name {; start}` | Memory in ME1 |
| `DLOAD P name` | Adds the program as a new module, which becomes active |
| `DLOAD V name ; variable {, variable ...}` | Variables |
| `DVERIFY` with the syntax of each `DLOAD` form | Compares the file with the memory |
| `DCHAIN name {, line \| label}` | In a program: loads a program and runs it, and keeps the variables |

- `name` is a string. `DLOAD`, `DVERIFY` and `DCHAIN` accept `*` and `?` and take the first match. `DLOAD` without a name is an error (T FW-39).
- A save does not overwrite. If the name is in use, the command gives ERROR 131.
- `DLOAD V` must not load data of the fixed variables `A$` to `Z$` into two-character variables (T FW-43).
- BREAK does not stop a transfer. The program stops after the transfer (T FW-37).

### 5.1 File format

A saved file starts with the 27-byte header of the CE-158, so CE-158 tools can exchange files.

| Offset | Size | Content |
|---|---|---|
| 0 | 1 | 01H |
| 1 | 1 | Type: 40H program, 41H reserve memory, 42H memory (ME0), 43H memory (ME1), 44H variables, 45H relative file |
| 2 | 3 | `COM` |
| 5 | 16 | Name, filled with 00H |
| 21 | 2 | Start address, high byte first |
| 23 | 2 | Number of data bytes minus 1, high byte first. For a relative file: the record length |
| 25 | 2 | Autostart address, high byte first. FFFFH is none |

A file of the wrong type gives ERROR 128.

## 6. Card commands

| Syntax | Use |
|---|---|
| `DCMD "S:name"` | Deletes files. `*` and `?` are allowed. Read-only files stay |
| `DCMD "R:new=old"` | Renames a file |
| `DCMD "C:new=old"` | Copies a file |
| `DCMD "I"` | Closes all files and starts the card again |

Other command letters give status 33. The ROM does not format a card.

`DCMD` gives no ERROR when the card reports a fault of the command, for example a file that is not found. Read the result with `DSTAT$` (T FW-44).

`DSTAT$` returns the result of the last command as `nn,text,xx,00`. `xx` is the number of deleted files after `S`, else 00.

| Status | Text |
|---|---|
| 00 | `OK` |
| 01 | `FILES SCRATCHED` |
| 20 | `READ ERROR` |
| 25 | `WRITE ERROR` |
| 26 | `WRITE PROTECT ON` (the two FATs differ) |
| 28 | `VERIFY ERROR` |
| 33 | `SYNTAX ERROR` |
| 50 | `RECORD NOT PRESENT` |
| 51 | `OVERFLOW IN RECORD` |
| 62 | `FILE NOT FOUND` |
| 63 | `FILE EXISTS` |
| 64 | `FILE TYPE MISMATCH` |
| 71 | `DIR ERROR` (damaged cluster chain) |
| 72 | `DISK FULL` |
| 74 | `DRIVE NOT READY` (no usable card) |

## 7. Directory

A block is 256 bytes. A file has its size in blocks, rounded up.

| Syntax | Result |
|---|---|
| `DIR` | If a program is in memory: shows the label, then one file for each ENTER, then the free blocks. Any other key stops. If no program is in memory: stores these lines as a program and sets `CSIZE 1` (T FW-48) |
| `DIR$ n` | Line `n`. 0 is the volume label, then one file each, then the free blocks. A higher number gives an empty string |
| `DFRE` | The number of free blocks, or -1 if the card does not say |

| Line | On the display and from `DIR$` | As a program line |
|---|---|---|
| First | `LABEL` | `0: "LABEL"` |
| File | `bbbbb NAME.EXT` | `n: bbbbb "NAME.EXT"` |
| Last | `bbbbbbbbb BLOCKS FREE` | `n: bbbbbbbbb "BLOCKS FREE"` |

`DIR` leaves out folders, the volume label entry, deleted entries, and hidden and system files.

## 8. Data files

| Syntax | Use |
|---|---|
| `OPEN file , channel {, descriptor}` | Opens a file |
| `CLOSE file` | Closes a file |
| `PRINT #-15 , file , item {, \| ; item ...} {;}` | Writes |
| `INPUT #-15 , file , variable {, variable ...}` | Reads |
| `DRECPOS file , record , byte` | Sets the position in a relative file |
| `DSHOW$ file` | Returns `channel,name,type,mode,length` |

Limits: file 0 to 9, channel 0 to 15, record 1 to 65535, byte 1 to 254, record length 1 to 254.

- The channel has no effect on files. It is there for programs of the floppy interface. Channel 15 is the command channel: `PRINT #` sends the text as a `DCMD` command, and `INPUT #` reads the status.
- A sequential descriptor is `"name,type,mode"`. Types are `P`, `S` and `U`, and all three are the same here. Modes are `R`, `W` and `A`. `W` on a file that exists gives status 63.
- A relative descriptor is `"name,L,length"`. For a file that exists, the type and the length can be missing.
- A sequential file is a plain byte file without a header. Each item ends with 0DH, except when a semicolon follows it (T FW-54).
- A relative file has the header of section 5.1, type 45H, then records of equal length. A record that was never written holds 00H bytes. The text of a record ends at its first 00H byte.
- `INPUT #` reads up to the next 0DH for each variable. A numeric variable takes the value as `VAL` gives it. At the end of the data it gives ERROR 130 (T FW-55).
- Ten files can be open. They share one sector buffer.
- The state of open files is in the RAM of the interface. `DSHOW$` of a file that is not open gives an empty string.

`DSHOW$` pads the name to 12 characters and gives numbers 3 characters.

## 9. Errors

| Error | Meaning |
|---|---|
| 5 | The file number is already open |
| 6 | The file number is not open |
| 128 | Wrong file type, or `DVERIFY` found a difference |
| 129 | Not enough memory |
| 130 | Read error, file not found, or no more data for `INPUT #` |
| 131 | Write error, file exists, or card full |
| 132 | No usable card |

A parameter outside its limits gives the error that the system ROM gives for the same mistake.

## 10. Start routine

The system ROM calls the start routine of the table at power-on, on ALL RESET and on `CALL &E107`. The routine sets the LH5810, closes all files and clears the state. It is safe to run again (T FW-12).

## 11. RAM

The ROM keeps its data in the 2 KB RAM at 9800H in ME1: two sector buffers of 512 bytes, the variables, and the state of the open files. It reserves no system RAM. `DIR` uses the output buffer of the system ROM while it shows a line, and `DIR$` and `DSTAT$` return their text in the string buffer, as other functions do.

## 12. Differences from the TRAMsoft specification

| TRAMsoft | Here |
|---|---|
| Drives 8 to 11 | One card. No drive numbers |
| `DCMD command {, drive}` | `DCMD command` |
| `DFRE drive` | `DFRE` |
| `DIR {drive}` | `DIR` |
| `DSTAT$ drive` | `DSTAT$` |
| `DEFDISK`, `BACKUP` | Not there |
| `OPEN file , drive , channel {, descriptor}` | `OPEN file , channel {, descriptor}` |
| `DSHOW$` with a drive field | Without it |
| Names of 16 characters | 8.3 names |
| Disk ID and versions in `DIR` | Not there |
| `DCMD "N:..."` and `"V"` | Not there |
| `OPEN` makes a BASIC variable | The state is in the RAM of the interface |
| `"#n"` buffers | Not there |
| Power-off prevention (section 9), port and printer commands (sections 6 and 7) | Not part of this interface |
