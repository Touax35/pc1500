# TRAMsoft Parallel/Floppy Interface: Floppy Command Set Extension

> English translation of `TRAMsoft-Parallel-Floppy-Interface_Floppy-Interface-Erweiterungssatz.pdf` (German original, 17 pages). Page labels are the printed ones. The syntax diagrams of the original are written here as syntax lines. `[x]` marks a parameter. Parts in `{ }` are optional.

---

## Contents (page FE-1, 03/06/85)

| Section | Page |
|---|---|
| General information on the floppy command set extension | FE-2 |
| BACKUP | FE-3 |
| CLOSE | FE-4 |
| DRECPOS | FE-5 |
| DSHOW$ | FE-6 |
| INPUT # | FE-7 |
| OPEN | FE-8 |
| PRINT # | FE-11 |
| Explanations and examples for sequential files | FE-12 |
| Explanations and examples for relative files | FE-15 |
| List of instructions | FE-17 |

---

## General information on the floppy command set extension (page FE-2)

### The OPEN variable

To store the details that must be given when a channel is opened, each `OPEN` statement creates a so-called OPEN variable. It is created like a two-character variable and needs 32 bytes of memory. The function `DSHOW$` returns the contents of the OPEN variables.

The OPEN variable is also created if an error occurs while the `OPEN` statement is executed (red LED blinks) but the computer reports no ERROR. In this case the OPEN variable can be removed from memory again with `CLOSE`, although the channel was never opened. To make sure during program execution that the `OPEN` statement ran without error, read the status of the drive with `DSTAT$` immediately after the `OPEN` statement.

> CAUTION: The statements `CLEAR` and `NEW` also delete the OPEN variables. Therefore do not use these two statements while channels to the floppy are open. If a channel is not closed with `CLOSE`, data can be lost.

### Notes for TOOL3 users

The statements `CLR DIM` and `PURGE DIM` also destroy the OPEN variables. Therefore do not use them while channels to the floppy are open.

`VLIST` and `VKEEP` show the OPEN variables as `on$*25`, where n = logical file number.

OPEN variables, and all variables created after them, can be rescued with `VKEEP` only from TOOL3 V1.6 on (delivered after 1 June 1985).

### How data is stored on disk

String expressions are recorded as text. Numeric expressions are also converted to text when they are output with `PRINT #`. So data can always be read into string variables with `INPUT #`. If a numeric variable is given, the data read is converted into a numeric expression, following the rules of the function `VAL`. So the conversion never causes an error message.

Data sent to the drive is at first only stored in a buffer of the floppy drive. The data is transferred to the disk only when this buffer is full, or when the channel to the file is closed with `CLOSE`.

---

## BACKUP (page FE-3)

Copies the whole contents of a disk from one drive to another.

```
BACKUP [drive-number-1] TO [drive-number-2]
```

- [drive number 1] (numeric expression): the drive from which the data is copied. An expression in the range 8 ... 11 is allowed.
- [drive number 2] (numeric expression): the drive to which the data is copied. An expression in the range 8 ... 11 is allowed.

Notes:

- The disk in drive 2 is formatted again automatically before copying. After copying it has the same name and the same ID as the original disk in drive 1.
- A backup with a COMMODORE VC-1541 takes about 28 minutes.
- If an error occurs during a `BACKUP`, both drives must be switched off and on again.
- See also the explanations for `DEFDISK`.
- `BACKUP` can be executed manually or under program control.

---

## CLOSE (page FE-4)

Closes the given channel.

```
CLOSE [logical-file-number]
```

- [logical file number] (numeric expression): the logical file number of the file whose channel is to be closed. A numeric expression in the range 0 ... 9 is allowed.

Special error message:

- ERROR 6: No OPEN variable exists for the given logical file number.

Notes:

- When the channel is closed, the matching OPEN variable is deleted from memory.
- When the last open channel is closed, the red LED on the drive goes off.
- OPEN variables can also be deleted from memory with `CLOSE` when the channel is no longer open (for example because the drive was switched off).
- `CLOSE` can be executed manually or under program control.

---

## DRECPOS (page FE-5)

Positions to the given record in a relative file.

```
DRECPOS [logical-file-number] , [record-number] , [byte-number]
```

All parameters are numeric expressions.

- [logical file number]: the logical file number of the relative file. Range 0 ... 9.
- [record number]: the record to position to. Range 1 ... 65535.
- [byte number]: the byte to position to. Range 1 ... 254.

Special error message:

- ERROR 6: No OPEN variable exists for the given logical file number.

Notes:

- See also "Explanations and examples for relative files", page FE-15.
- `DRECPOS` can be executed manually or under program control.

---

## DSHOW$ (page FE-6)

Returns the contents of the given OPEN variable.

```
DSHOW$ [logical-file-number]
```

Result: text.

- [logical file number] (numeric expression): the logical file number of the OPEN variable whose contents are output. Range 0 ... 9.

If an OPEN variable exists for the given logical file number, the resulting string has this format:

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

Numeric values are padded with spaces on the left, the filename on the right, so that the format stays the same whatever the parameters are. Missing parameters are replaced completely by spaces.

If no OPEN variable exists for the given logical file number, `DSHOW$` returns an empty string (`""`).

Note: `DSHOW$` can be executed manually or under program control.

---

## INPUT # (page FE-7)

Reads data through the given channel from its buffer into the listed variables.

```
INPUT #-[device-number] , [logical-file-number] , variable-name {, variable-name ...}
```

- [device number]: the number of the peripheral device from which the data is read. The device number of the floppy interface is 15. See also the explanations on pages vi and vii.
- [logical file number]: the logical file number of the file from which the data is read. Range 0 ... 9.
- Variable name: the variables into which the data is read.

Notes:

- If a numeric variable is given, the data read is converted into a numeric expression. The conversion follows the same rules as the function `VAL`.
- `INPUT #` can be executed manually or under program control.

Special error messages:

- ERROR 6: No OPEN variable exists for the given logical file number.
- ERROR 130: There is no data that can be read.

---

## OPEN (pages FE-8 to FE-10)

Opens the given channel.

```
OPEN [logical-file-number] , [primary-address] , [secondary-address] {, [file-descriptor]}
```

- [logical file number] (numeric expression): gives the name of the OPEN variable. All other instructions use it to refer to the file. Range 0 ... 9.
- [primary address] (numeric expression): the drive to which the channel is opened. Range 8 ... 11.
- [secondary address] (numeric expression): the number of the channel to open. Range 0 ... 15. Channels 0 and 1 are used by `DSAVE` and `DLOAD` respectively, so do not use them. Channel 15 is the command channel. No data can be sent through this channel, only commands to the drive.
- [file descriptor] (string expression), with this format:
  - sequential files: `"filename,filetype,filemode"`
  - relative files: `"filename,filetype,recordlength"`

The parts of the file descriptor:

- Filename: the name of the file to open.
- Filetype: these file types can be created:
  - `"L"` for relative files
  - `"P"` for program files
  - `"S"` for sequential files
  - `"U"` for user files
- Filemode: sets how the file can be accessed.
  - `"A"` append: the data is added at the end of the file.
  - `"R"` read: the data is read from the file.
  - `"W"` write: the data is written to the file.
- Record length: sets the length of a record. A numeric expression in the range 1 ... 254 is allowed.

If no file descriptor is given, the channel is opened to the next free buffer of the drive. To open the channel to a particular buffer, give the character string `"#n"` in place of the file descriptor, where n = number of the buffer. See also the manual of the floppy drive.

### Explanations (page FE-9)

Basically two kinds of files can be created: sequential files and relative files.

Sequential files: files of the types "Program", "Sequential" and "User" are sequential files. When a channel to a sequential file is opened, the access type, that is the filemode, must always be given too. With filemode "Append" or "Read", the file must already exist. With access type "Write", no file with that name may exist yet. See also "Explanations and examples for sequential files", page FE-12.

Relative files: relative files have the file type "Relative". When a channel to a relative file is opened, the file type and record length need only be given if the file does not exist yet. Relative files are always opened for both reading and writing. See also "Explanations and examples for relative files", page FE-15.

### Special error messages (page FE-10)

- ERROR 5: An OPEN variable already exists for the given logical file number.
- ERROR 10: There is not enough memory to create the OPEN variable.

### Notes

- The red LED stays lit as long as one or more channels are open.
- `OPEN` can be executed manually or under program control.

---

## PRINT # (page FE-11)

Writes data through the given channel into its buffer.

```
PRINT #-[device-number] , [logical-file-number] , item {, | ; item ...} {;}
```

An item is a numeric expression, a string expression or a variable name.

- [device number]: the number of the peripheral device to which the data is output. The device number of the floppy interface is 15. See also the explanations on pages vi and vii.
- [logical file number]: the logical file number of the file in which the data is stored. Range 0 ... 9.
- [numeric expression] or [string expression]: data to write into the given file.
- Variable name: the variable from which the data is saved. DIM variables cannot be saved as a whole, only single elements of them.

Special error message:

- ERROR 6: No OPEN variable exists for the given logical file number.

Notes:

- Numeric expressions are converted to string expressions before they are saved.
- `PRINT #` can be executed manually or under program control.

---

## Explanations and examples for sequential files (pages FE-12 to FE-14)

Sequential files have the file type "P" (or "PRG"), "S" (or "SEQ") or "U" (or "USR"). Because these file types behave exactly alike, the following explanations deal only with file type "S" (or "SEQ").

Data that has once been written to a sequential file can be read as often as you like, but can no longer be changed. You can, however, add more data to an existing file with the access type "Append". To change existing data, you must transfer it into a new file.

When a new file is opened (`OPEN` with filemode "Write"), a pointer that the user cannot see is set to the start of the file. The drive moves this pointer forward with every entry into the file (`PRINT #`). The data items are separated by the ASCII code "Carriage Return" (0D hex). This separator is always output unless an expression or variable name is separated, or ended, by a semicolon (`;`).

When an existing file is opened with the access type "Append", the pointer is placed after the last entry. Otherwise the same rules apply as for "Write".

When an existing file is opened with the access type "Read", the pointer is set to the start of the file. Each read of data (`INPUT #`) moves the pointer behind the next "Carriage Return".

### Examples

1) Create a new sequential file named "Test1.DAT". The primary address (drive number) is 8, the secondary address (channel number) is 5, and the logical file number is 2:

```basic
OPEN 2,8,5,"Test1.DAT,S,W"
```

If the `OPEN` statement ran without error, the red LED of the floppy drive now lights.

`DSHOW$` returns the contents of the matching OPEN variable:

```
DSHOW$ 2   returns the string  " 8, 5,Test1.DAT       ,S,W,  0"
```

2) Now the data can be transferred into the file (page FE-13):

```basic
T$="SHARP PC-1500":DIM N(5):N(3)=1/7
PRINT #-15,2,"TRAMsoft",12345,T$,N(3)
```

(The original prints `T$ "SHARP PC-1500"` without the `=`.)

After these statements the file holds 4 entries.

3) Now close the channel to the file "Test1.DAT":

```basic
CLOSE 2
```

The data is written to the disk and the channel is closed. The red LED goes off.

4) Open the file "Test1.DAT" for reading. The primary address is again 8, the secondary address is 12, and the logical file number is 0:

```basic
OPEN 0,8,12,"Test1.DAT,S,R"
```

If the `OPEN` statement succeeded, the red LED lights again.

5) The data can now be read. Because all data is recorded on disk as text (see page FE-2), all 4 entries of the file can be read into string variables:

```basic
INPUT #-15,0,A$,B$,C$,D$
```

Afterwards `A$` contains "TRAMsoft", `B$` "12345", `C$` "SHARP PC-1500" and `D$` "1.428571429E-01".

6) The data can also be read into numeric variables (page FE-14). Because the `INPUT` statement in example 5 left the pointer at the end of the file, the channel must first be closed and then opened again:

```basic
CLOSE 0
OPEN 0,8,12,"Test1.DAT,S,R"
INPUT #-15,0,A,B,C,D
```

Afterwards A contains 0, B 12345, C 0 and D 1.428571429E-01.

If another `INPUT` statement is executed, an error message appears, because there is no more data in the file:

```basic
INPUT #-15,0,E$
```

leads to ERROR 130.

7) To save more data in this file, first close the channel to the file and then open it again with the access type "Append":

```basic
CLOSE 0
A$="Dies ergibt ", B$="einen einzigen ", C$="Eintrag"
XY$="test-string", AZ=7
OPEN 4,8,3,"Test1.DAT,S,A"
PRINT #-15,4,A$;B$;C$,XY$,AZ
CLOSE 4
```

These statements write three more entries into the file "Test1.DAT". Because the variables `A$`, `B$` and `C$` are separated by semicolons, no separator is transferred between them. When reading, the contents of `A$`, `B$` and `C$` are read into a single variable. (The sample strings mean "This gives ", "one single " and "entry".)

---

## Explanations and examples for relative files (pages FE-15 and FE-16)

Relative files have the file type "L".

Relative files consist of a number of records, which all have the same length, that is the same number of bytes. Note that each "Carriage Return" separator (0D hex) also occupies one byte in the record. This separator is output every time a `PRINT` statement is not separated, or ended, by a semicolon (`;`).

The data in a relative file is addressed by a record number. The position within the record can also be given by a byte number, so that every single byte in a relative file can be addressed directly.

When a channel to a relative file is opened, the position is set to the first byte of the first record. If no position is given, the position advances by one record with each data transfer. The `DRECPOS` statement positions to any byte in any record.

When you position to a record that does not exist yet, the drive reports an error if the record lies outside the area held in the buffer (red LED blinks). In this case `DSTAT$` returns the error message "50,RECORD NOT PRESENT". If you positioned to the record in order to write data into it, you can ignore the error message. If data is sent to the drive after such an error message, the red LED does not blink, but `DSTAT$` returns an error message in the range 40 ... 49, which is not documented in the manual of the floppy drive. These error messages can also be ignored.

### Examples

1) Create a new relative file named "Test2.DAT". The record length is 80 bytes. The primary address (drive number) is 8, the secondary address (channel number) is 10, and the logical file number is 9:

```basic
OPEN 9,8,10,"Test2.DAT,L,80"
```

If the `OPEN` statement ran without error, the red LED of the floppy drive lights.

`DSHOW$` returns the contents of the matching OPEN variable:

```
DSHOW$ 9   returns the string  " 8,10,Test2.DAT       ,L, , 80"
```

2) Use the file from example 1 for an address list (page FE-16). A record is divided as follows:

| Position | Content |
|---|---|
| 1 ... 15 | First name |
| 16 ... 29 | Surname |
| 30 ... 49 | Street |
| 50 ... 54 | Postal code |
| 55 ... 69 | Town |
| 70 ... 80 | Telephone number |

Assume the data is as follows:

```basic
VN$="Peter", NA$="Muster", ST$="Langstrasse 15", PZ$="8899"
OT$="Aster", TN$="123.45.67"
```

Enter the data into record 20:

```basic
DRECPOS 9,20,1 :PRINT #-15,9,VN$
DRECPOS 9,20,16:PRINT #-15,9,NA$
DRECPOS 9,20,30:PRINT #-15,9,ST$
DRECPOS 9,20,50:PRINT #-15,9,PZ$
DRECPOS 9,20,55:PRINT #-15,9,OT$
DRECPOS 9,20,70:PRINT #-15,9,TN$
```

3) Now read the record into the variables `A$` ... `F$`:

```basic
DRECPOS 9,20,1 :INPUT #-15,9,A$
DRECPOS 9,20,16:INPUT #-15,9,B$
DRECPOS 9,20,30:INPUT #-15,9,C$
DRECPOS 9,20,50:INPUT #-15,9,D$
DRECPOS 9,20,55:INPUT #-15,9,E$
DRECPOS 9,20,70:INPUT #-15,9,F$
```

4) Close the channel to the file "Test2.DAT":

```basic
CLOSE 9
```

The data is now saved from the buffer to the disk, and the red LED of the floppy drive goes off.

---

## List of instructions (page FE-17)

| Command | Abbreviation | Short description | Page |
|---|---|---|---|
| BACKUP | BA. | Copies the whole contents of a disk from one drive to another. | FE-3 |
| CLOSE | CLO. | Closes the given channel. | FE-4 |
| DRECPOS | DR. | Positions to the given record in a relative file. | FE-5 |
| DSHOW$ | DS. | Returns the contents of the given OPEN variable. | FE-6 |
| INPUT # | I.# | Reads data through the given channel from its buffer into the listed variables. | FE-7 |
| OPEN | OPE. | Opens the given channel. | FE-8 |
| PRINT # | P.# | Writes data through the given channel into its buffer. | FE-11 |

Note: with the floppy command set extension, the statement `DSAVE` can no longer be abbreviated as `DS.`. The abbreviation `DSA.` is needed.
