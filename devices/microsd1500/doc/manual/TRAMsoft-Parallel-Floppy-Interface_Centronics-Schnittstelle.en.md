# TRAMsoft Parallel/Floppy Interface: CENTRONICS Interface

> English translation of `TRAMsoft-Parallel-Floppy-Interface_Centronics-Schnittstelle.pdf` (German original, 16 pages). Page labels are the printed ones. The syntax diagrams of the original are written here as syntax lines. `[x]` marks a parameter. Parts in `{ }` are optional.

---

## General information on operation as a CENTRONICS interface (page CS-1, 15/02/85)

### Connection between the PC-1500 and the interface

The connection is made with the 60-pin peripheral connector, directly to the SHARP PC-1500/PC-1500A, to the SHARP CE-150, or to the TRAMsoft Expansion Box.

### Connection between the interface and the printer

The printer is connected through the 25-pin Cannon (D-sub) connector on the back of the interface. Pins 1 ... 10 and 25 follow the CENTRONICS standard. Pin 10 can be used either as the BUSY line or as the ACKNOWLEDGE line (see `CONSOLE`, page CS-2). Pin 11 is a RESET output and can be connected to the matching pin of the printer if needed. Pins 1 ... 11 and 25 match those of the SHARP CE-158.

> If a floppy drive is to be connected at the same time as the printer, pins 13 ... 24 must not be connected to the printer. Do not short-circuit outputs!

For the complete pin assignment and a detailed description of the signals, see pages PI-2 and PI-3.

### Effect of the BREAK key

If no printer is connected to the interface, or the printer is not ready to receive data, the computer stays "BUSY". In this case you can stop the computer with BREAK. You can also abort the data transfer with BREAK at any time.

> Please observe the switch-on and switch-off sequence! (page v)

---

## CONSOLE (pages CS-2 to CS-5)

Sets the line length, the end code and the active edge of the ready signal.

### Syntax

```
CONSOLE [line-length] {, [end-code-1] {, [end-code-2]} {; [edge]}}
```

Each parameter is a numeric expression or numeric variable. In the diagram of the original, `[edge]` is only possible after `[end-code-1]`.

### Parameters

[line length]: the number of characters after which, at the latest, an end code must be output. Line lengths of 16 ... 255 characters are allowed. With line length 0, lines of any length can be output.

[end code 1], [end code 2]: the end code that is output at the end of each line.

- `0` for "Carriage Return" (&0D)
- `1` for "Line Feed" (&0A)

[edge]: adapts the interface to the handshake of the printer.

- `0` for negative edge (BUSY signal)
- `1` for positive edge (ACKNOWLEDGE signal)

### Table of possible end codes (page CS-3)

| End code 1 | End code 2 | Sent at the end of a line |
|---|---|---|
| 0 | - | CR |
| 1 | - | LF |
| 0 | 0 | CR CR |
| 0 | 1 | CR LF |
| 1 | 0 | LF CR |
| 1 | 1 | LF LF |

### The [edge] parameter explained

There are basically two ways to do the handshake between the interface and the printer:

a) The printer uses a BUSY signal to tell the computer whether it is ready to receive data. When the printer is ready, the BUSY line is "low" and the computer can send a character. When the printer has received the character, it sets the BUSY line "high" until it has processed the character. When it is ready to receive again, it sets the BUSY line back to "low". This negative edge tells the computer to output the next character. With edge = 0 the interface is set for this kind of handshake.

b) The printer receives a character from the computer and processes it. When it is ready to receive another character, it emits a short pulse on the ACKNOWLEDGE line. This line is "high" when idle. The positive edge of this signal tells the computer to output the next character. With edge = 1 the interface is set for this kind of handshake.

The manual of the printer tells you which kind of handshake it uses. In both cases pin 10 is used for the handshake signal.

### Important

The interface only reacts to edges. So it assumes that the printer is ready to receive when the data transfer starts. If the printer is not ready, the first character to be transferred can be lost.

### Notes (page CS-4)

- After switch-on the interface is set as follows: line length = 0, end code 1 = 1, end code 2 not set, edge = 0.
- The `CONSOLE` command of the TRAMsoft Parallel/Floppy Interface matches the `CONSOLE` command of the SHARP CE-158, but has the additional parameter [edge].
- `CONSOLE` can be executed manually or under program control.

### Examples (page CS-5)

1. Set the interface to 80 characters per line, with "Carriage Return" "Line Feed" as end code, for a printer with a BUSY signal.

   ```basic
   CONSOLE 80,0,1;0     (ENTER)
   ```

   or, because edge = 0 is set automatically at switch-on:

   ```basic
   CONSOLE 80,0,1       (ENTER)
   ```

2. Connect the interface to a printer with 36 characters per line, with "Line Feed" as end code. The printer has an ACKNOWLEDGE line for the handshake.

   ```basic
   CONSOLE 36,1;1       (ENTER)
   ```

3. Change the setting of example 2 so that only 20 characters per line are printed.

   ```basic
   CONSOLE 20           (ENTER)
   ```

---

## LLIST (page CS-6)

Lists the active program module through the CENTRONICS interface.

### Syntax

```
LLIST { [first-line] | [first-label] } { , { [last-line] | [last-label] } }
```

Line numbers are numeric expressions. Label names are string expressions.

### Parameters

- [first line] or [first label]: the line from which the program is listed. If nothing is given, listing starts at the first line.
- [last line] or [last label]: the line up to which the program is listed. If nothing is given, listing runs to the last line.

### Notes

- The `LLIST` statement of the TRAMsoft Parallel/Floppy Interface basically works like that of the SHARP CE-150 or CE-158. Unlike those two SHARP devices, line numbers and label names on the Parallel/Floppy Interface always refer to the active program module (see `PROGRAM`, page CS-8).
- The special characters "square root", "Pi" and "Yen" are printed as `SQR`, `PI` and `YEN`.
- BASIC keywords are not split at the end of a line. They are moved as a whole to the next line.
- See also the descriptions of the `CONSOLE` statement (page CS-2) and the `OPN` statement (page vi).
- `LLIST` can be executed manually or under program control.

---

## LPRINT (page CS-7)

Outputs data through the CENTRONICS interface.

### Syntax

```
LPRINT { item } { , | ; { item } ... }

item = TAB | USING | numeric-expression | string-expression
```

The items can be repeated, separated by `,` or `;`.

### Notes

- The `LPRINT` statement of the TRAMsoft Parallel/Floppy Interface works like that of the SHARP CE-150 or CE-158.
- See also the descriptions of the statements `CONSOLE` (page CS-2), `TAB` (page CS-9), `ZONE` (page CS-11) and `OPN` (page vi). (The original gives CS-8 for `TAB` and CS-10 for `ZONE`.)
- `LPRINT` can be executed manually or under program control.

---

## PROGRAM (page CS-8)

Makes the given program module active.

### Syntax

```
PROGRAM [module-number] | [label]
```

- [module number] (numeric expression): the number of the program module to activate.
- [label] (string expression): a label inside the program module to activate. The label can be anywhere in the module.

### Explanation

The active program module is the one that can be edited, that is, in which lines can be changed, added and deleted. If several programs are loaded with `MERGE` (SHARP CE-150), `FLOAD P` (TRAMsoft Toolkit) or `DLOAD P` (TRAMsoft Parallel/Floppy Interface), the program loaded last is always the active program module. With `PROGRAM` you can make any program module the active one.

### Notes

- The `PROGRAM` statement of the TRAMsoft Parallel/Floppy Interface is identical to that of the TRAMsoft Toolkit.
- At most 255 program modules can be managed.
- `PROGRAM` can be executed manually or under program control.

### Special error message

- ERROR 11: The given module number is too high, or no module with the given label exists.

---

## TAB (pages CS-9 and CS-10)

Sets the position of the next character to be printed.

### Syntax

```
TAB [position]
```

[position] (numeric expression or variable): the column where the next character is printed. Values from 1 to the line length are allowed.

### Notes

- `TAB` can be used as a statement of its own or inside an `LPRINT` statement.
- `TAB` can only move the print head to the right. If the given position is smaller than the current position of the print head, `TAB` has no effect.
- The `TAB` statement of the TRAMsoft Parallel/Floppy Interface matches the `TAB` statement of both the SHARP CE-150 and the SHARP CE-158.
- `TAB` can be executed manually or under program control.

### Special error message

- ERROR 53: The numeric expression [position] is larger than the line length set with `CONSOLE`.

### Examples

1. `TAB` as a statement of its own:

   ```basic
   10 "A"OPN "PAR"
   20 CONSOLE 80,0;0
   30 LPRINT STR$ 0;
   40 FOR I=1TO 7
   50 TAB 10*I
   60 LPRINT STR$ I;
   70 NEXT I
   80 LPRINT
   90 LPRINT
   ```

2. `TAB` inside an `LPRINT` statement:

   ```basic
   100 LPRINT TAB 10;"SHARP";TAB 30;"TRAMsoft"
   110 END
   ```

The program above prints:

```
0         1         2         3         4         5         6         7

          SHARP               TRAMsoft
```

---

## ZONE (pages CS-11 and CS-12)

Sets the block length for data output through the interface that is separated by commas (,) in an `LPRINT` statement.

### Syntax

```
ZONE [block-length]
```

[block length] (numeric expression or variable): the block length in characters. Values from 1 to 31 are allowed.

### Explanation

When data in a `PRINT` statement is separated by commas on the PC-1500, the 26-character LCD is divided into two blocks of 13 characters. When data is output with `LPRINT` through the TRAMsoft Parallel/Floppy Interface, the block length can be set with `ZONE`. This makes it easier to produce tables, for example.

### Notes

- After switch-on the block length is 13 characters.
- Numeric values and string expressions are printed left-aligned in the block. With the `USING` statement, numeric expressions can be right-aligned.
- If an expression is longer than the block length, the following data is printed without a gap.
- The `ZONE` statement of the TRAMsoft Parallel/Floppy Interface matches that of the SHARP CE-158.
- `ZONE` can be executed manually or under program control.

### Examples

The printouts in the original contain sample data (names and addresses), which is left as it is.

1. Print an address list with 16 characters for each entry.

   ```basic
   10 OPN "PAR"
   20 CONSOLE 80,0
   30 ZONE 16
   40 FOR I=0TO 2
   50 LPRINT VN$(I),NA$(I),ST$(I),OT$(I),TE$(I)
   60 NEXT I
   70 END
   ```

   Program printout:

   ```
   I---+---I---+---I---+---I---+---I---+---I---+---I---+---I---+---I---+---I---+---
   Albert          Arnold          Bergstrasse 10  8400 Winterthur 052/41.42.43
   Christine       Vogel           Solistrasse 60  8180 Buelach    01/832.32.32
   Hansjuergen     Gottet          Im Sack 15a     8152 Glattbrugg 01/124.55.99
   ```

   > Translator's note: this printout is from the loose pages at the end of the PDF. On page CS-12 the town names and telephone numbers are cut short (`8400 Winter`, `8180 Buel`, `8152 Glatt`, `052/41.42`, `01/832.32`, `01/124.55`).

2. Make a table of powers of x.

   ```basic
   10 OPN "PAR"
   20 CONSOLE 80,0
   30 ZONE 7
   40 USING "#######"
   50 FOR X=1TO 10
   60 LPRINT "    X =",X,"  X^2 =",X^2,"  X^3 =",X^3,"  X^4 =",X^4
   70 NEXT X
   80 END
   ```

   Program printout:

   ```
   I------I------I------I------I------I------I------I------
       X =      1  X^2 =      1  X^3 =      1  X^4 =      1
       X =      2  X^2 =      4  X^3 =      8  X^4 =     16
       X =      3  X^2 =      9  X^3 =     27  X^4 =     81
       X =      4  X^2 =     16  X^3 =     64  X^4 =    256
       X =      5  X^2 =     25  X^3 =    125  X^4 =    625
       X =      6  X^2 =     36  X^3 =    216  X^4 =   1296
       X =      7  X^2 =     49  X^3 =    343  X^4 =   2401
       X =      8  X^2 =     64  X^3 =    512  X^4 =   4096
       X =      9  X^2 =     81  X^3 =    729  X^4 =   6561
       X =     10  X^2 =    100  X^3 =   1000  X^4 =  10000
   ```

---

## List of instructions (page CS-13)

| Command | Abbreviation | Short description | Page |
|---|---|---|---|
| CONSOLE | CONS. | Sets the line length, the end code and the active edge of the ready signal. | CS-2 |
| LLIST | LL. | Lists the active program module through the CENTRONICS interface. | CS-6 |
| LPRINT | LP. | Outputs data through the CENTRONICS interface. | CS-7 |
| PROGRAM | PRO. | Makes the given program module active. | CS-8 |
| TAB | -- | Sets the position of the next character to be printed. | CS-9 |
| ZONE | Z. | Sets the block length for data output through the interface that is separated by commas in an `LPRINT` statement. | CS-11 |

---

## Unnumbered printout pages (PDF pages 14 to 16)

The last three pages of the PDF are loose printouts with no text to translate. They show trial prints of the `TAB` and `ZONE` example programs and their output, which are already given above. Page 14 shows only the power table. Page 15 is a three-color version, in which the `USING` mask of the last program has 6 `#` characters instead of 7. Page 16 shows a run that stops after X = 2.
