# Operating manual for the VIDEOINTERFACE, SHARP PC-1500 (A)

English translation of `IWS_Manual.pdf` (June 1985) and `IWS_Manual_Correction.pdf`.

How to read this file:

- "Page n" is the PDF page. It is also the printed page number in the manual.
- `[missing]` marks a symbol that the scan does not show (braces, brackets, arrow keys) and that could not be checked.
- `⟨ ⟩` marks text that replaces such a gap. It was rebuilt from tests of the ROM on an emulator (pages 13 and 14). It is not read from the manual.
- `[A1]` and similar marks point to [IWS_Manual_Ambiguities.md](IWS_Manual_Ambiguities.md).
- The translation keeps the statements of the original, also when they are wrong.
- Program listings stay as printed. Only the text in quotes is left in German where a program needs it.

## Page 1: cover

Operating manual for the VIDEOINTERFACE, SHARP PC-1500 (A).

Drawing of the case: `LP` (light pen), `Monitor`, `IWS-Video-Interface`, `Mic`, `Ear`, `9V= DC-Adaptor`, `Ein` (power on).

## Page 2

The author prepared all technical data in this manual with the greatest care. Errors are still possible. The manufacturer therefore gives no guarantee, takes no legal responsibility and accepts no liability for results of wrong data.

The manufacturer can make technical changes for the sake of progress without notice. We are glad to receive reports of errors, so that we can correct them in a new edition.

Edition June 1985

This work is protected by copyright. All rights reserved. Reprinting (also in part), use of figures, storage, translation and copying of any kind need the express permission of the author.

Copyright (C) 1985 by W. Speidel

## Page 3: contents

| Section | Page |
|---|---|
| Foreword | 4 |
| Short description | 5 |
| Technical data | 6 |
| Chapter 1, Video interface | |
| 1.0 Putting into operation | 7 |
| 1.1 Description of the commands | 11 |
| 1.2 Token table | 17 |
| Chapter 2, Cassette interface IWS-TAPE | |
| 2.0 Introduction, foreword, general | 18 |
| 2.1 Description of the commands | 23 |
| 2.2 Error messages | 32 |
| Appendix A: Memory map | 34 |
| Appendix B: Settings of the DIP switches and jumpers | 38 |
| Appendix C: Layout plan, connector assignment | 39/40 |
| Appendix D: Character sets | 41 |
| Appendix E: Warranty conditions | 45 |
| Appendix F: References | 48 |

## Page 4: foreword

Thank you for your trust in our product and in us. We hope that our product is a good tool for you and that it helps you well when you develop your software.

The PC-1500 (A) is flexible (memory for BASIC can grow to 28 KB) and engineers, students and industry use it worldwide. So people soon wanted to see at least the program mode on a monitor with more than 26 characters and with some lines, for a better overview. The demand on us grew strongly, and in December 1983 we decided to design such an interface. We showed a prototype to the relevant people at Hannover 1984. Leading developers then had special wishes about the performance of the interface. They spoke of color and graphics, and of compatibility with all possible and impossible software and hardware then on the market. We tried to meet all the requests in a sensible relation to the price. Please remember that we have limits too. Since Hannover 1985 we feel confirmed in our concept, so we could make a larger production run.

We thank all who helped us during development. Special thanks go to Mr. F. Sigl, whose own ideas and tips gave decisive support to the software development.

## Page 5: short description

Many customers asked for a video interface for the PC-1500(A). We decided to develop one, with its software.

The basic condition was that all functions of the PC-1500(A) must remain:

- Editing with the cursor keys as usual
- Run, Pro, Reserve mode, reserve key assignment

In addition these criteria must be met:

- 80 or 40 characters in 25 lines, programmable
- Connection to a monitor
- Compatible with SHARP options
- Compatible with RVS-Datentechnik
- Compatible with the Tramsoft TOOL-Kits
- Scrolling to all sides with the cursor keys
- Connection of a light pen
- Own power supply
- USER-RAM stays free for any use

Our video interface meets all these requirements. It can also do cassette operations 14 times faster than before [A1]. The commands `SAVE Q`, `LOAD Q`, `VERIFY Q` and `CHAIN` control this [A2].

## Page 6: technical data

| Item | Value |
|---|---|
| Characters per line | 80 or 40, programmable |
| Number of lines | 25 |
| Video RAM | 2 KB CMOS, &7000-&77FF, ME1 |
| Graphics RAM | 2 KB CMOS, &6800-&6FFF (option), ME1 |
| Light pen connection | yes, light pen and software optional |
| Monitor connection | yes, composite (BAS), option RGB, 1.5 Vpp |
| Operating temperature | 0 to 40 °C |
| Power supply | mains adapter EA-150 (not included) |
| Current | 350 mA at 9 V (500 mA with all options) |
| Technology | HC-MOS, N-MOS, LS |
| Case | ABS plastic, brown, printed. L 164 mm, W 110 mm, H 40 mm |

Software: all programs were written with the RVS assembler.

| Item | Value |
|---|---|
| Video characters | 2 x 4 KB EPROM (character sets can be switched) |
| Graphics characters | 2 x 4 KB (same), &5000-&6000, ME1 [A3] |
| Operating system | about 8 KB basic equipment, &8000-&9FFF, PV=0, ME0 |
| Option | &A000-&BFFF, PV=1, ME0 |

## Page 7: putting the video interface into operation

Unpacking: make sure that the accessories are complete: 1 monitor cable, 1 operating manual (German).

The device needs a supply of 9 V DC from a plug-in mains adapter (for example Sharp EA-150, 500 mA). If you use a different adapter, make sure that its voltage agrees with the voltage printed on the lid of the case (9 V DC). Observe the polarity.

1. Check the DIP switches and jumpers. The figure shows the factory setting of switches 1 to 8. It appears to agree with example 1 on page 38 [A4].
2. Switch off the PC-1500 (A). This is essential.
3. Plug the video interface into the PC-1500 (A).
4. Plug the monitor cable into the monitor with the RCA (cinch) plug, and into the video interface ("Monitor") with the jack plug.
5. Connect a suitable 9 V DC adapter to the socket "9V=DC-Adaptor".
6. Check steps 1 to 4 again. Also check that the monitor and the adapter are connected to a live mains socket.
7. Switch on the PC-1500 (A) and the monitor. The LED on the video interface lights. Observe the power indicator of the monitor, if it has one.

## Page 8: connections

| Label | Meaning |
|---|---|
| LP | Light pen connection |
| Mic | Output (cassette) |
| Ear | Input (cassette) |
| Monitor | Monitor connection |
| 9V= DC-Adaptor | Mains adapter connection 9 V DC |
| Ein | LED, mains power indicator |

The drawings also show the DIP switches 1 to 8 and the positions of the jumpers.

## Page 9: caution

When you use the video interface on the CE-150, you must plug the transfer (cassette) cable into the CE-150 only. Only then is correct operation of the device guaranteed.

The figure shows the video interface, the PC-1500 (A) on the CE-150, and the cables "to the cassette recorder" on the CE-150.

## Page 10

After correct start, the PC-1500 (A) can show these modes on the monitor:

1. `>PRO`
2. `>RUN`
3. `>RESERVE EBENE :1` (level 1)
4. `>RESERVE EBENE :2`
5. `>RESERVE EBENE :3`

The display on the monitor is one of these, according to the mode of the PC-1500 (A) when it was last switched off. If the computer shows none of these modes, switch off the PC-1500 (A) at once and unplug it. Then press the ALL RESET switch on the back of the PC-1500 (A). Then enter `NEW0`, and `NEW` on the RESERVE level. Do steps 1 to 7 again. If this second try also fails, check the settings of your monitor with its manual.

## Page 11: description of the new commands

`ARUN` starts the program automatically when you switch on the computer in RUN mode.

`CHAIN` lets a program run that cannot be loaded into program memory in one piece.

`CLS` clears the screen (text page).

`CONSOLE 40` sets the screen to 40 characters per line. DIP switch 7 = On, DIP switch 8 = Off.

`CONSOLE 80` sets the screen to 80 characters per line. DIP switch 7 = Off, DIP switch 8 = On.

Note: plug jumper (1) accordingly, or set the DIP switch accordingly [A5].

`CURSOR num. expression 1, num. expression 2` positions the cursor.

- Expression 1 is the horizontal position (0 to 79, with 40 characters 0 to 39).
- Expression 2 is the vertical position (0 to 24).
- Note: expression 2 is optional.

Example:

```basic
05 CLS
10 FOR X=0 TO 79 STEP 5
20 FOR Y=0 TO 20
25 CURSOR X,Y
30 PRINT"SHARP PC-1500 (A) VIDEO-INTERFACE"
40 NEXT Y
45 CLS
50 NEXT X
60 END
```

## Page 12

`ERL` is a function. It gives the number of the line in which the last error occurred.

`ERN` is a function. It gives the number of the last error.

```basic
05 WAIT 20
10 ON ERROR GOTO 50
20 INPUT"Test ";A
30 PRINT"Ergeb.:";20/A
40 GOTO 20
50 IF ERN=38 THEN PRINT"Division durch 0":GOTO 10
60 END
```

`GCLS (num. expression)` clears the GRAPHICS PAGE, if the graphics option is present. If you give a numeric expression, the screen is filled with the graphics character that the expression selects (graphics layer) [A6].

Example: `GCLS 1` ENTER

`HCURSOR` is a function. It gives the current horizontal cursor position.

Example, relative cursor positioning:

```basic
05 CURSOR 0,0
10 PRINT"Test";
20 CURSOR HCURSOR+10,0
25 IF HCURSOR>40 THEN END
30 GOTO 10
```

`HPCURSOR` gives the horizontal light pen cursor position [A7].

## Page 13

`HEX$ (num. expression)` gives the hexadecimal string.

Example: `HEX$ 255` gives `FF`.

```
⟨INPUT ["Textkonstante" {; | ,}] Variable [, ["Textkonstante" {; | ,}] Variable ...]⟩
```

`⟨[ ]⟩` is an optional part, `⟨{ | }⟩` is a choice. The variable is numeric or a string variable.

("numerische Variable" = numeric variable, "Textkonstante" = text constant, "Textvariable" = string variable.)

The program run stops and the computer shows a `?` [A8]. After you enter the text constant, numeric variable or string variable, the program continues. You can control the format with `,` and `;`. See also the SHARP manual, page 77.

Example, repeated printing of a string variable:

```basic
10 CLS
20 INPUT"Name=";N$
30 FOR I=1 to 10
40 PRINT N$;
50 NEXT I
60 END
```

`KEY ON` / `KEY OFF` switches on a keyboard, for example the CE-153 or the large keyboard that is available as an option.

Note: it also permits the entry into your own keyboard routine (see also system variables). If no external keyboard is connected, ERROR 27 results [A9].

`KEY BEEP ON`: each key press makes a beep as a check. `KEY BEEP OFF`: the beep is switched off [A10].

## Page 14

```
LIST ⟨[ P | num. expression ]⟩
```

The computer changes to PRO mode automatically if you call `LIST` in RUN mode or from a program.

`LIST` without a parameter lists the program with scrolling. You can stop the scrolling with the SPACE key. When you release the key, the scrolling continues. The ON key aborts the listing. Pressing the `⟨↑⟩` key also aborts, and the cursor is then ready for editing [A11]. If programs that were loaded with `MERGE` are in the computer, the first program is listed [A12].

`LIST P` lists the program that you can edit at the moment, that is, the one that was added with `MERGE`.

Note: the cursor arrows `⟨↑⟩` and `⟨↓⟩` scroll the program on the screen. The scroll speed depends on the `WAIT` statement.

```basic
WAIT 200
LIST
```

```
LOAD (C)   (string expression)
     (CM)  (string expression), (num. expression)
     (Q)   (string expression)
     (QM)  (string expression), (num. expression)
     #     (num. expression)
```

## Page 15

| Command | Meaning |
|---|---|
| `LOAD (CM)` | See Sharp reference manual, page 118, saving machine programs = `CLOAD M` |
| `LOAD C` | See Sharp manual, page 132, saving BASIC programs = `CLOAD` |
| `LOAD Q` | See IWS-TAPE |
| `LOAD Q M` | See IWS-TAPE |

`MODE (param.), (param.) M1, M2, Mn` supports the module boxes MB4 and MB8. It switches the matching module on or off.

`PRINT`: Sharp syntax. `# (num. expression)` is provided for a floppy connection.

`REPKEY (ON)` / `(OFF)` switches the key autorepeat on or off.

```
SAVE (C)   (string expression)
     (CM)  (string expression);(num. expr.),(num. expr.),(num. expr.)
     (Q)   (string expression)
     (QM)  as for CM
```

| Command | Meaning |
|---|---|
| `SAVE CM` | See Sharp reference manual, page 118, saving machine programs = `CSAVE M` |
| `SAVE C` | See Sharp manual, page 130, saving BASIC programs = `CSAVE` |
| `SAVE Q` | See IWS-TAPE |
| `SAVE Q M` | See IWS-TAPE |

## Page 16

`SLEEP` switches the computer off without initializing the printer when it is switched on again. It is a switch-off under program control. Press the ON key and the PC-1500 is ready again.

`TEST`: see CE-150.

`VERIFY Q (expression)` compares the cassette with the memory [A2].

`VCURSOR` is a function. It gives the current vertical cursor position.

```basic
01 CLS
05 CURSOR 5,1
10 PRINT"TEST VCURSOR"
20 CURSOR 5,VCURSOR+2
25 IF VCURSOR>=20 THEN END
30 GOTO 10
```

`VPCURSOR` gives the vertical light pen cursor position [A7].

## Page 17: token table [A13]

| No. | Word | Token | No. | Word | Token |
|---|---|---|---|---|---|
| 1 | free | &F0DD | 16 | HEX$ | &F071 |
| 2 | MODE | &F0DF | 17 | INPUT | &F091 |
| 3 | CLS | &F088 | 18 | KEY | &F0E2 |
| 4 | COLOR | &F0B5 | 19 | CHAIN Q | & (none printed) |
| 5 | CONSOLE | &F0B1 | 20 | LIST | &F090 |
| 6 | CURSOR(VCURSOR) | &F084 | 21 | LOAD Q | & (none printed) |
| 7 | DIR | &F0E0 | 22 | PRINT | &F097 |
| 8 | DEZ | &F070 | 23 | REPKEY | &F0C3 |
| 9 | ERL | &F053 | 24 | SAVE Q | & (none printed) |
| 10 | ERN | &F052 | 25 | SLEEP | &F0E7 |
| 11 | GCLS | &F0E1 | 26 | TEST | &F0BC |
| 12 | GVCURSOR | &F093 | 27 | VCURSOR | &F056 |
| 13 | GVPRINT | &F09F | 28 | VPCURSOR | &F050 |
| 14 | HCURSOR | &F054 | 29 | VERIFY Q | &F083 |
| 15 | HPCURSOR | &F055 | | | |

## Page 18: IWS-TAPE (option), foreword

Thank you for your trust in our product. We hope that IWS-TAPE helps you effectively and makes it easier to save your programs on magnetic tape.

The very large expandability of the PC-1500 permits memory of up to 28 KB in the first and second memory areas (ME0 and ME1). To use this memory fully, you must also be able to save its contents on cassette. With the CE-150 interface this takes up to 30 minutes, and you cannot record the second memory area (ME1). For this reason the company Eckstein developed IWS-TAPE on our behalf for our video interface. With IWS-TAPE these tasks take a few minutes. IWS-TAPE is largely equal to the RWE-TAPE. It needs no special hardware. Some functions were also added that are not possible, or only with much effort, with the CE-150 interface.

Another basic condition was high data safety, and that a programmer who knows BASIC only can use the cassette interface without difficulty.

## Page 19: general information about IWS-TAPE

IWS-TAPE records and loads data up to 15 times faster [A1]. As with the CE-150, you can record BASIC and machine programs, variables and the RESERVE assignment. You can also record and load BASIC program modules and parts of the second memory area, and of the PV=1 and PU=1 areas. IWS-TAPE uses the same recording method as the CE-150 interface, frequency shift keying, so it needs no special hardware. Only a CE-150 is necessary.

In general the same operating conditions apply as for the CE-150 interface (see page 124 of the PC-1500 manual). Because of the high recording speed, some values change:

- Frequency response: 2.5 to 5 kHz
- Speed variation: at most 8 %
- Speed difference between recording and playback: at most 9.5 %
- Set the tone control, if present, to "High"

Use only brand cassettes without dropouts. IWS-TAPE needs 15 times less tape, so better material is worth the cost.

"Program module": if you load several programs into the PC-1500 with `MERGE` or `LOAD Q P`, this manual calls them "program modules". Only the program loaded last can be edited. It is the "active module". To "activate" the other modules, you must change the MERGE pointer &7869 and &786A accordingly.

## Page 20: commands compared with the CE-150

| IWS-TAPE | CE-150 | Function |
|---|---|---|
| `SAVE Q` | `CSAVE` | Record a BASIC program |
| `SAVE Q B` | none | Record the complete screen memory |
| `SAVE Q P` | none | Record the active program module |
| `SAVE Q R` | `CSAVE` (in RESERVE mode) | Record the RESERVE assignment |
| `SAVE Q M` | `CSAVE M` | Record a memory area |
| `SAVE Q V` | `PRINT #` | Record variables |
| `VERIFY Q` (all data types) | `CLOAD?` (BASIC only) | Check recordings |
| `LOAD Q` | `CLOAD` | Load BASIC programs |
| `LOAD Q B` | none | Load the complete screen memory |
| `LOAD Q P` | `MERGE` | Add BASIC programs |
| `LOAD Q R` | `CLOAD` (in RESERVE mode) | Load a RESERVE assignment |
| `LOAD Q M` | `CLOAD M` | Load a memory area |
| `LOAD Q V` | `INPUT #` | Load variables |

Remote control 1 can be addressed with the addition "-1".

Recording data: IWS-TAPE always stores data in blocks of 80 bytes. A 2 byte checksum is recorded for each block, so that the loaded data can be checked exactly. A short pause is added before the recording, so that the recorder has time to start when the remote control is used. The same happens after the end of the recording, so that the capstan does not crease the tape at the place of a new recording and destroy it. After the end or abort of a recording there is a short beep, also with `BEEP OFF`.

## Page 21: loading data

After the header is loaded, the file name and the file type are shown. This also happens when the data on tape cannot be loaded with the command that you typed. In that case, or if the data on tape does not have the file name you look for, a dash is shown after the file type. This means that the present data is not loaded and the computer waits for matching data.

File types: `B` BASIC program, `R` RESERVE assignment, `V` variables, `D` variable set recorded with `SAVEQV DIM`, `M` machine program (memory area).

Display after `LOAD Q` and ENTER: `-`

Display when variables with the name "Var 2" are found on tape: `V- Var 2`

Display when a BASIC program with the name "Text" is found on tape: `B Text`

After loading, the ready symbol appears. You can abort loading with the BREAK key only while the tape recorder runs. After an abort or the end of loading there is a short beep, also with `BEEP OFF`.

## Page 22: copy protection

All data types that IWS-TAPE can record can have an effective copy protection. If you add `S` (for "secret") after `SAVEQ`, the data can be loaded only if you give the correct file name. With `VERIFY`, `LOADQ` and `CHAINQ` the file name is not shown. The capital letters of the file mode (see above) become small letters. A person without permission who does not know the file name can see that data is protected, but cannot use it.

Caution: if you give no file name or an empty string to `SAVEQS`, IWS-TAPE cannot load this data again.

## Page 23: CHAIN Q

Loads a BASIC program under program control and starts it at the given line.

Syntax: `CHAIN Q [missing]`

`CHAIN Q` can be executed only in a program. For a detailed description, read pages 136 to 138 of the PC-1500 operating manual.

## Page 24: LOAD Q

Loads a machine program or a RESERVE assignment from tape [A14].

Syntax: `LOAD Q [missing] P [missing] R [missing]`

- `LOAD Q` loads a BASIC program from cassette. The memory is cleared first.
- `LOAD Q P` adds a BASIC program to those in memory. It is equal to the `MERGE` command.
- `LOAD Q R` loads the RESERVE assignment from cassette. This command was added so that a program can load RESERVE assignments.

## Page 25: LOAD Q M

Loads a machine program (memory area) from cassette.

Syntax: `LOAD Q M [missing] address [missing]`

`LOAD Q M` loads the machine program to the place where it was recorded from. If an autostart vector was given at recording, the machine program is started at that place.

For experienced users, the CPU registers after the jump to the autostart program:

- X: address of the autostart program
- Y: points to the next character after the `LOAD Q M` command
- U: as X
- A: contains &5E
- In the PV=1 area the Z bit is 0, in the PV=0 area it is 1

`LOAD Q M (address)` loads the machine program into memory from (address). You can select the ME, PV and PU bits. An autostart vector given at recording is then ignored.

## Page 26: LOAD Q V

Loads single variables or a variable set from tape.

Syntax: `LOAD Q V [missing] variable 1, variable 2 [missing] DIM [missing]`

- `LOAD Q VDIM` loads a variable set that was recorded with `SAVE Q VDIM`. The variable memory is cleared first.
- `LOAD Q V (variable 1),(variable 2)`, and so on, deletes existing variables of the same name and assigns the data to the given names.
  - DIM arrays then have the size of the arrays stored on tape.
  - You must not create the DIM arrays beforehand.
  - Each variable can be loaded into any other variable, and each array into any other array, if the types agree.
  - Exception: DIM arrays cannot be loaded into the standard arrays `(*)` or `$(*)`.

## Page 27: SAVE

Stores the whole BASIC program, the active program module or the RESERVE assignment on tape.

Syntax: `SAVE Q [missing] P [missing] R [missing]`

- `SAVE Q` stores the whole BASIC program on tape.
- `SAVE Q P` stores the active program module on tape.
- `SAVE Q R` stores the RESERVE assignment on tape.

## Page 28: SAVE Q V

Stores single variables or the whole memory area on tape.

Syntax: `SAVE Q V [missing] variable 1, variable 2 [missing] DIM [missing]`

`SAVE Q VDIM` stores the whole variable memory on cassette. So you can store the complete data set of a program without naming each variable.

Note: the standard variables A-Z and A$-Z$ are not recorded.

`SAVE Q V (variable 1),(variable 2)`, and so on, stores the given variables on tape (see also page 139 of the PC-1500 operating manual).

## Page 29: SAVE Q M

Records a memory area that you select on tape.

Syntax: `SAVE Q M [missing] address 1, address 2, address 3 [missing]`

Give the absolute system addresses for (begin), (end) and (autostart).

Characters placed before (begin) mean:

| Character | Meaning |
|---|---|
| `#` | second memory area (ME1) |
| `%` | PV=1 |
| `!` | PU=1 |

You must give them in this order. They apply also to (autostart) and (end).

If you give (autostart), the program is executed from this address after loading, if no load address was given.

If parts of the second memory area (ME1) are recorded, an autostart vector is not permitted.

## Page 30: SAVE Q B

The second memory area (ME1) from &5000 to &77FF is written to magnetic tape.

Syntax: `SAVE Q B`

`SAVE Q B` records the second memory area (ME1) when you use the video interface (color, graphics, screen addresses).

Note: data recorded with `SAVE Q B` gets the file type "M" and can be loaded back to the original area with `LOAD Q M`. With `LOAD Q M (address)` you can load this data to any area.

## Page 31: VERIFY Q

Compares the recorded data with the data held in the computer.

Syntax: `VERIFY Q [missing]`

Unlike `CLOAD?`, `VERIFY` can compare all data types. The data must be in the same memory area as at recording. So it is a good idea to run `VERIFY Q` directly after `SAVE Q`.

## Page 32: error messages

Where possible, the known error numbers are used. Only two new numbers were introduced [A15]:

| Error | Meaning |
|---|---|
| ERROR 45 | At LOAD the information about the ME, PV and PU bits cannot be read correctly. The machine program can be loaded only with `LOAD Q M (address)`. |
| ERROR 46 | The memory does not accept the data loaded with `LOAD Q` (ROM area, memory not installed). |
| ERROR 177 | At `SAVE Q P` the active program module is not in order. |

These error numbers were extended:

| Error | Meaning |
|---|---|
| ERROR 40 | The data memory is empty at `SAVE Q VDIM`. At `SAVE Q M` the start address is larger than the end address. |
| ERROR 44 | The data on tape cannot be read correctly. This message can also occur at `VERIFY` (unlike `CLOAD?`). |

## Page 33

Title page "APPENDIX".

## Page 34: A. memory map

ME0, PV=0 (printed as "PY"):

| From | Content |
|---|---|
| 8000H | System EPROM, 8 KB |
| A000H | CE-150 ROM, 8 KB |
| CFFFH [A16] | PC-1500 system ROM, 16 KB, to FFFFH |

ME0, PV=1: CE-158 ROM, 16 KB (with PU and not-PU). The other part is "not used".

ME1:

| Range | Content |
|---|---|
| 6000H-67FFH | Color |
| 6800H-6FFFH | Graphics |
| 7000H-77FFH | Video RAM |
| 7800H-7801H | CRT controller |
| 7802H-7FFFH | Do not use |

## Page 35: screen addresses for 25 x 80 characters

Offset of a cell = (line - 1) x 80 + column, column 0 to 79. The page lists line 1 (0D to 79D, 0H to 4FH) to line 25 (1920D to 1999D, 780H to 7CFH). The heading of the right column says "column 80" but its values are those of column 79.

Physical memory address:

- IC 5/9: video, 7000H-77FFH
- IC5/10: graphics, 6800H-6FFFH
- IC5/11: color, 6000H-67FFH
- IC5/12-13: CH-RAM (character RAM), 5000H-5FFFH
- IC5/7: CRT, 7800H-7FFFH

Offset between screen address and memory address: video 7000H = 28672D, graphics 6800H = 26624D, color 6000H = 24576D.

## Page 36: screen addresses for 25 x 40 characters

Offset of a cell = (line - 1) x 40 + column, column 0 to 39. The page lists line 1 (0D to 39D, 0H to 27H) to line 25 (960D to 999D, 3C0H to 3E7H). The offsets to the memory addresses are the same as on page 35. In line 19 the scan reads "200H" for 720D. The correct value is 2D0H.

## Page 37: decoding

IC 8, VDU operating system EPROM, ME0:

| Pin | A15 | A14 | A13 | PU | PV | Start address |
|---|---|---|---|---|---|---|
| 15 | 1 | 0 | 0 | 0 | 0 | 8000 |
| 14 | 1 | 0 | 0 | 0 | 1 | 8000 |
| 13 | 1 | 0 | 0 | 1 | 0 | 8000 |
| 12 | 1 | 0 | 0 | 1 | 1 | 8000 |
| 11 | 1 | 0 | 1 | 0 | 0 | A000 |
| 10 | 1 | 0 | 1 | 0 | 1 | A000 |
| 9 | 1 | 0 | 1 | 1 | 0 | A000 |
| 7 | 1 | 0 | 1 | 1 | 1 | A000 |

Normally PU is fixed to 0 V, so that only the lines with PU apply [A17].

IC 5, screen memory, ME1 area (A15 = 0, A14 = 1):

| Pin | A13 | A12 | A11 | Address | Function |
|---|---|---|---|---|---|
| 15 | 0 | 0 | 0 | 4000 | free |
| 14 | 0 | 0 | 1 | 4800 | free |
| 13 | 0 | 1 | 0 | 5000 | CH-RAM low |
| 12 | 0 | 1 | 1 | 5800 | CH-RAM high |
| 11 | 1 | 0 | 0 | 6000 | Color |
| 10 | 1 | 0 | 1 | 6800 | Graphics |
| 9 | 1 | 1 | 0 | 7000 | Video |
| 7 | 1 | 1 | 1 | 7800 | CRT |

## Page 38: B. settings of the DIP switches

Example 1: 80 characters, character set 1, not inverse (normal), no grey levels.

| Switch | Setting |
|---|---|
| 1 | Off = character set 1 |
| 2 | Off |
| 3 | On = no grey levels |
| 4 | Off = normal setting |
| 5 | Off |
| 6 | On = normal display |
| 7 | Off |
| 8 | On = 80 character display |

Example 2: 40 characters, character set 2, inverse display, grey levels.

| Switch | Setting |
|---|---|
| 1 | On = character set 2 |
| 2 | Off |
| 3 | Off = grey levels |
| 4 | Off = normal setting |
| 5 | On = inverse display |
| 6 | Off |
| 7 | On = 40 character display |
| 8 | Off |

The figure labels the switches: 1 character sets, 3 grey, 4 PC7, 5 and 6 Inv and Norm, 7 and 8 40/80 characters.

You can control inverse and normal display with PC 7. Set the switches "Inv" and "Norm" to Off. PC 7 = 0 gives the normal display. PC 7 = 1 gives the inverse display.

## Page 39: connector assignment (schematic)

Labels: Video-Grau (video grey), Video-Normal, HSYNC xor VSYNC, CMTOUT, PC7, Video invers, CMTIN, supply plug (0 V, 9 VDC), VBatt, BFO, +5 V, LED "Ein" (on), switch SF2, potentiometers P1, P2, P3.

Sockets: video output (3.5 mm stereo jack: sound, video, 0 V), to microphone (3.5 mm mono jack), from loudspeaker (3.5 mm mono jack, "Ear"), from light pen (3.5 mm stereo jack: signal, +5 V, 0 V). Socket seen from above with 0 V marked.

Title block: Ing. Büro W. Speidel, 7320 Göppingen. Video-Interface, plate VDU1. All rights reserved. Connector assignment PC 1500(A) Video-Interface. Drawn 12.8.85, SG.

## Page 40

Component layout of the board SPVDU1 (CAD drawing of 31 October 1984), 180.6 x 108.2.

## Pages 41 to 44: D. character sets

- Pages 41 and 42: graphic characters "G" (lines, blocks, patterns, arrows, curves).
- Pages 43 and 44: graphic characters "G1" (small digits, blocks, Greek and other letters, symbols). Page 44 is titled "VIDEO INTERFACE: graphic characters G1". MSD is the high hexadecimal digit of the code, LSD the low digit.

The figures have no other text. See the scan.

## Page 45: warranty conditions

1. The warranty covers assembly and component faults. It ends immediately when the device has been opened. We keep the right to repair or replace at our fair discretion. Replaced parts remain our property. Excessive wear is not covered. We expressly reject all liability for consequential damage.
2. The warranty lasts 6 months from the invoice date.
3. The warranty covers free repair of hardware or software, or replacement of the device, if you send it to the manufacturer free of charge with the original invoice (insured or registered mail).

Ing. Büro Walter Speidel, Geislingerstr. 5, 7320 Göppingen, West Germany

The warranty does not cover faults connected with:

1. All faults caused by the original SHARP system.
2. All effects that are caused by programs that are not BASIC programs, or that occur with BASIC programs that cannot run or are not compatible with the system.
3. Faults that cannot be reproduced.
4. Faults with products other than IWS or SHARP.
5. A device that has been opened.

## Pages 46 and 47

"Space for notes".

## Page 48: references

- CRT-Controller Handbuch, Osborne/McGraw-Hill, Gerry Kahe [sic]
- SHARP Pocket Computer PC-1500 system manual
- SHARP PC-1500 system manual (hex monitor), RVS-Datentechnik
- SHARP PC-1500 system manual (macro assembler), RVS-Datentechnik
- SHARP PC-1500 ROM subroutines, Schlieker
- SHARP PC-1500 ROM listing, Schlieker

# Correction sheet: color and graphics option of the IWS video interface

## Sheet 1: graphics

The graphics memory is at &6800-&6FFF. Top left corner of the screen = &6800. Bottom right corner = &6FFF [A18].

From address &5000 you can define your own characters. A character is a dot matrix of 10 x 8 dots.

Example, a square bracket `[`:

| Address | Value |
|---|---|
| &5010 | 255 |
| &5011 to &5018 | 128 |
| &5019 | 255 |

The command `GCLS1` now fills the screen with the character defined from address &5010. In the same way: `GCLS0` = &5000, `GCLS2` = &5020, `GCLS3` = &5030, `GCLS10` = &50A0 [A6].

Important: `GCLS` or `GCLS0` must be able to clear the graphics on the screen. So you must not use &5000-&500F for your own characters. Write 0 there.

Command `GVPRINT`: you can print your defined characters at any place on the screen [A19].

Format: `GVPRINT address, number of characters, number of the character (GCLS value)`

`GVPRINT&6A00,4,1`: from address &6A00, 4 characters are written that were defined at &5010.

## Sheet 2: color

Color parameters: 0 black, 1 blue, 2 green, 3 light blue, 4 red, 5 violet, 6 yellow, 7 white.

Command `BACKGR`: changes the background color and/or the character color. The parameters above apply.

Format: `BACKGR background color, character color`

| Command | Effect |
|---|---|
| `BACKGR 1,7` | changes the background to blue |
| `BACKGR 4,7` | changes the background to red |
| `BACKGR 0,1` | changes the character color to blue |
| `BACKGR 0,4` | changes the character color to red |
| `BACKGR 1,4` | the background becomes blue. The character color is the logical OR of the background and the color (here color 4) [A20] |

The color memory is at &6000-&67FF.

`COLOUR` command: it colors any characters on the screen [A19].

Format: `COLOUR address, number of characters, color parameter`

`COLOUR&6020,10,4` colors 10 characters (also graphics) red from address &6020.

Important: if the CE-150 is also connected, you cannot shorten `COLOUR` to `COL.`, because the PC-1500 then finds the `COLOR` command of the CE-150. In this case type `COLOUR` in full, or type `COLOU.`.

Error messages: ERROR 19 occurs when a value is above or below its range. This applies to the commands `BACKGR`, `COLOUR` and `GVPRINT`.

## Sheet 3: RGB output socket (color and graphics option)

| Pin | Signal |
|---|---|
| 1 | SYNC (printed "SINC") |
| 2 | I (intensity) |
| 3 | R (red) |
| 4 | G (green) |
| 5 | B (blue) |
| 9 and 10 | GND (ground) |
