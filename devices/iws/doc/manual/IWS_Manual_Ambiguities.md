# IWS manual compared with the ROM and PockEmul

## Sources and method

- ROM: `IWS-Video_H16_V1.0`, read from the disassembly in `../Sharp_PC-1500_IWS_Videointerface_Disassembly`. Addresses below are ROM addresses.
- PockEmul: version 2.11.0 for macOS, from `https://pockemul.com/update/pockemul_2_11_0.dmg` (SHA-256 `d24fb35719ca5a5efcbbc16caf3fa3390351c441d740bd33817a2eefaea1b005`). Its ROM and font are byte for byte the same as `lhconf/rom/iws`. Its `CIWSVideo` code was read in disassembled form.

The findings on `HPCURSOR` (A7), `GCLS` (A6), `BACKGR` (B4, B5, A20), `INPUT` (A8), `LIST` (A11) and the `Q` commands (A2) were also tested by running the ROM. See "Test results". All other results come from reading code. No test ran on PockEmul. PockEmul 2.11.0 started with a PC-1500, but it did not load the model "IWS Video" (reason "not_owned"). A ROM routine that calls the PC-1500 or CE-150 ROM was not followed into that ROM.

## Most important points

1. The color and graphics commands of the correction sheet do not work with this ROM, except `BACKGR` [A6] [A19].
2. The whole IWS-TAPE chapter needs code that this ROM does not have [A2].
3. `HPCURSOR` is broken in the ROM dump [A7].
4. The card needs a PC-1500 ROM of version A03 or later. The manual does not say this [B1].

## Points marked in the translation

| Mark | Manual says | ROM or PockEmul shows | Conclusion |
|---|---|---|---|
| A1 | Cassette is 14 times faster (page 5) | Page 19 says up to 15 times | The manual contradicts itself |
| A2 | `SAVE Q`, `LOAD Q`, `VERIFY Q`, `CHAIN Q` work (pages 5, 16, 18 to 32) | All four give ERROR 27 (9297H, 9274H, 92D9H, 9305H). Tested. `CHAIN Q` typed directly gives ERROR 1, and ERROR 27 in a program | IWS-TAPE is an option that is not in this ROM |
| A3 | Character RAM at &5000-&6000 (page 6) | Pages 35 and 37 give 5000H-5FFFH | Typing error. 6000H is color RAM |
| A4 | Factory setting is a small drawing | The drawing is hard to read | Do not rely on the reading "as example 1" |
| A5 | `CONSOLE 40` and `80` come with DIP switch settings | The ROM sets the CRT controller and bit 0 of D400H (89B5H). It cannot read the switches. In PockEmul you select 40 or 80 columns in a menu | Open: it is not known if the switches must also be set on the real card |
| A6 | `GCLS n` fills the graphics page with user character n | The ROM ignores n: both paths load 0 (911AH to 912EH). It writes 0 from ME1 3000H to 6E80H | `GCLS` also erases the user characters (5000H) and the color RAM (6000H). It does not clear graphics cells 1665 to 1999 (the lower lines) |
| A7 | `HPCURSOR` and `VPCURSOR` give the light pen position | `VPCURSOR` selects CRT register 16 (`B5 10`, 8EEBH). `HPCURSOR` has `00 11` at 8F04H where `B5 11` is expected. Both return a raw register byte less 1, not a column or a line | Confirmed by test: `HPCURSOR` reads a wrong register. It is not known if this is a bug of the original or a bad EPROM read |
| A8 | `INPUT` shows `?` | The `?` appears only without a prompt text (8CFBH). Outside a program, ERROR 26 | Incomplete |
| A9 | `KEY ON` gives ERROR 27 without an external keyboard | `KEY ON` only sets a flag (77E2H). No check for a keyboard was found. The flag makes a beep for each key | The manual appears to be wrong |
| A10 | `KEY BEEP ON/OFF` | The ROM jumps into the CE-150 ROM. Without the expected CE-150 ROM: ERROR 27 | The manual does not say that a CE-150 is necessary |
| A11 | A key, missing in the scan, aborts `LIST` | The ROM tests key code 0BH (8FB0H) | Tested: it is the up arrow |
| A12 | With merged programs, `LIST` shows the first one | True without a program ROM module. With one, the ROM uses the edit pointer &7869 (8F46H) | Incomplete |
| A13 | Token table, page 17 | See the table below | Several errors |
| A14 | `LOAD Q` loads a machine program or a RESERVE assignment (page 24) | The text below it describes BASIC programs | Wrong summary line. `LOAD Q M` is on page 25 |
| A15 | "Only two new error numbers" | Three follow: 45, 46, 177 | The manual contradicts itself. The ROM has no tape code to decide |
| A16 | PC-1500 system ROM starts at CFFFH (page 34) | The PC-1500 ROM starts at C000H | Typing error |
| A17 | "Only the lines with PU apply" (page 37) | The sentence before says PU is at 0 V | It must mean the lines with PU=0 |
| A18 | Graphics from &6800 (top left) to &6FFF (bottom right) | A screen has 2000 cells with 80 columns (ends at 6FCFH) and 1000 with 40 (ends at 6BE7H) | 6FFFH is the end of the RAM, not the last cell |
| A19 | `GVPRINT` and `COLOUR` work | `GVPRINT`, `GVCURSOR` and `COLORV` do nothing (914FH). The ROM has no word `COLOUR` | The sheet describes a ROM that is not this one. Use `POKE#` |
| A20 | With `BACKGR 1,4` the character color is the OR of 1 and 4 | The ROM writes the byte 14H: background 1, character 4. The "OR" only joins the two halves (9055H) | Confirmed by test: the color byte is 14H. The real color hardware was not examined |

## Test results

Setup: a temporary copy of the `sail5801` emulator with the PC-1500 ROM, the unchanged IWS ROM at 8000H, RAM at ME1 4000H-7FFFH and a minimal CRT controller that reports each register read. The commands were typed in BASIC. This is not a model of the whole card: it has no picture.

`BACKGR`, color RAM after each command:

| Command | 6000H | Remark |
|---|---|---|
| (after start) | 00H | 67CFH is also 00H |
| `BACKGR 1,6` | 16H | 67CFH is 16H, 67D0H is not changed |
| `BACKGR 1,4` | 14H | Character color 4, not 5 |
| `BACKGR 2` | 2FH | |
| `BACKGR 9,12` | 9CH | |
| `BACKGR 16,0` | not changed | `ERN` is 19 |

`GCLS 1`, with marker bytes written first:

| ME1 address | Without `GCLS` | After `GCLS 1` |
|---|---|---|
| 5010H (user character 1) | FFH | 00H |
| 6010H (color) | 55H | 00H |
| 6800H, 6801H (graphics) | 01H | 00H |
| 6E7FH, 6E80H | 01H | 00H |
| 6E81H, 6E82H, 6FCFH | 01H | 01H |

`HPCURSOR` and `VPCURSOR`, with register 16 set to 34 and register 17 set to 51:

| ROM | `VPCURSOR` | `HPCURSOR` |
|---|---|---|
| Original (`00 11` at 8F04H) | 33, reads register 16 | 255, reads register FBH |
| Copy with `B5 11` at 8F04H | 33, reads register 16 | 50, reads register 17 |

So the two bytes at 8F04H are the cause of the `HPCURSOR` fault. The register number that the original ROM selects comes from what is left in the CPU, so it can be different in another program.

## Token table (A13)

| Manual | ROM |
|---|---|
| `GVCURSOR` F093H | F0E8H |
| `GVPRINT` F09FH | F0E9H |
| `DEZ` F070H | The word is `DEC`, token F070H |
| `COLOR` F0B5H | Not in this ROM. This is the CE-150 word. The IWS word is `COLORV` F0EBH |
| `TEST` F0BCH | Not in this ROM (CE-150). The IWS ROM has `TESTV` F0EAH |
| `CHAIN Q`, `LOAD Q`, `SAVE Q` without token | `CHAIN` F0B2H, `LOAD` F080H, `SAVE` F081H. `Q` is a letter that follows |
| Not listed | `BACKGR` F0DEH, `MONITOR` F0E4H, `EDIT` F0C7H, `REPROG` F0C5H |

All other tokens agree.

## Behavior that the manual does not mention

| No. | ROM behavior |
|---|---|
| B1 | At start the card reads E2B7H of the PC-1500 ROM. If the value is not CCH (ROM A01), it shows `TEL. 07161/79021 anrufen !HO V.1.0 859` ("call telephone ..."), beeps, waits for a key and gives ERROR 27 (8DC1H) |
| B2 | `CONSOLE I` and `N` select inverse and normal. `CONSOLE 1` and `2` select the character set. `CONSOLE 0` resets all. Other values give ERROR 19 |
| B3 | `CURSOR` outside 0 to 79 (0 to 39) or 0 to 24 gives ERROR 19 |
| B4 | `BACKGR b` with one value is possible: background b, character color 15. Values up to 15 pass the check, not only 0 to 7 |
| B5 | The color RAM holds 0 after the start (black on black on a color monitor) until the first `BACKGR` |
| B6 | `SAVE C`, `SAVE CM`, `LOAD C`, `LOAD CM`, `CHAIN` and `CHAIN C` jump into the CE-150 ROM. Without it: ERROR 27 |
| B7 | `SAVE` and `LOAD` also accept `F`, `D` and `R` after the word. These paths need the CE-150 ROM |
| B8 | `PRINT #-1` goes to the normal tape routine. `PRINT #n` (floppy) gives ERROR 27 without other software |
| B9 | `LIST V` gives ERROR 27 |
| B10 | `MODE` takes `M1` to `M8`. `M9` gives ERROR 19. Numbers above 9 are not rejected |
| B11 | `MONITOR` and `DEC` give ERROR 27. `EDIT`, `REPROG`, `TESTV` do nothing. `DIR` jumps into the CE-150 ROM |
| B12 | `ARUN` and `TEST` (pages 11 and 16) are not words of this ROM |
| B13 | `REPKEY` needs `ON` or `OFF`, else ERROR 1. Key repeat is on after the start |

## What PockEmul can and cannot decide

PockEmul 2.11.0 agrees with the manual on the ROM at 8000H (PV=0), the memory 5000H to 77FFH in ME1, the CRT controller at 7800H and 7801H, and a linear video RAM from 7000H.

It cannot decide the questions about color, graphics, user characters or character sets:

- The picture is monochrome. It has no graphics layer and no user characters.
- It does not act on writes to D400H, so `CONSOLE I`, `N`, `1` and `2` have no effect.
- You select 40 columns and the inverse picture in a menu.
- It draws 8 scan lines for each character. The ROM sets 11, so parts of some characters are cut off.
- A read of ME1 3000H gives 40H.

## Gaps of the scan

The scan does not show the braces and brackets of most syntax lines (pages 13, 14, 23 to 29, 31) and some key symbols (page 14). The gaps of pages 13 and 14 were rebuilt from the tests below. The original symbols are not known.

The gaps of pages 23 to 29 and 31 stay. The ROM has no code for the `Q` commands, so no test can show their syntax. A scan of another copy of the manual is necessary.

### `INPUT` (page 13)

Each line was a program line, run with the card.

| Program line | Result |
|---|---|
| `INPUT A` | `?`, then the value is stored |
| `INPUT "N";A` and `INPUT "N",A` | works |
| `INPUT A$` and `INPUT "N";A$` | works |
| `INPUT A,B` | `?` two times, both values stored |
| `INPUT "X";A,"Y";B` | works, the second prompt is shown |
| `INPUT A;B` | takes A, then ERROR 1 |
| `INPUT "N" A` | ERROR 1 |

### `LIST` and its keys (page 14)

The program had 20 lines.

| Command or key | Result |
|---|---|
| `LIST`, `LIST P` (no merged program) | all lines, then `>PRO` |
| `LIST` in RUN mode | the same, so the change to PRO mode is automatic |
| `LIST 100` | line 100 only |
| `LIST "AB"` | the line with the label |
| `↑` after `LIST 100` | shows line 90 above line 100 |
| `↓` two times, after that | line 110 is added below |
| SPACE held during the listing | stops after line 120. It continues when the key is released |
| `↑` held during the listing | aborts after line 100 |
| BREAK held during the listing | aborts after line 100 |
| `↓`, `←` or CL held during the listing | no effect |

### `Q` commands (pages 23 to 31)

These forms all gave ERROR 27, with and without a CE-150: `SAVE Q`, `SAVE Q P`, `SAVE Q R`, `SAVE Q "X"`, `SAVE Q S"X"`, `SAVE Q V A,B`, `SAVE Q VDIM`, `SAVE Q M &3000,&3010,&3000`, `SAVE Q B`, `LOAD Q`, `LOAD Q P`, `LOAD Q R`, `LOAD Q M`, `LOAD Q M &3000`, `LOAD Q V A`, `LOAD Q VDIM`, `LOAD Q B`, `VERIFY Q`, `VERIFY Q "X"`. `CHAIN Q` and `CHAIN Q "X",10` gave ERROR 27 in a program.

`SAVE Q )))` also gave ERROR 27. So the ROM does not check what follows the `Q`.
