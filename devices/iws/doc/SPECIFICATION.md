# IWS Video Interface: hardware specification

The IWS Video Interface (Ing. Büro W. Speidel, Göppingen, 1985) shows a text screen of 80 x 25 or 40 x 25 characters for the PC-1500. This document says what the hardware must do so that the ROM of the card runs without a change.

## Sources

| Short name | Source |
|---|---|
| ROM | `IWS-Video_H16_V1.0`, 8 KB, and its disassembly (repository `Jeff-Birt/Sharp_PC-1500_IWS_Videointerface_Disassembly`, commit f93d28d). The addresses in the tables are ROM addresses. |
| font | `IWS-Video_EPROM_FONT_V1.0_785`, 8 KB, same repository |
| manual | IWS manual and its correction sheet (archive.org items `iws-manual` and `iws-manual-correction`). The page numbers are PDF pages. |
| PockEmul | PockEmul 2.11.0 (`pockemul.com`), device `iwsvideo`, read from the compiled program. It has the same ROM and font. |

The ROM and the font are in `lhconf/rom/iws/`. The manual, its correction sheet and an English translation are in [manual/](manual/). They are copyrighted and not covered by the GPL (see `NOTICE.md`).

## Memory map

| Space | Address | Content | Evidence |
|---|---|---|---|
| ME0 | 8000H-9FFFH | ROM, 8 KB, visible while PV = 0 | BASIC table at 8000H. Manual pages 34 and 37 |
| ME1 | 5000H-5FFFH | User character RAM, 256 characters of 16 bytes | Manual pages 35 and 37 |
| ME1 | 6000H-67FFH | Color RAM, one byte a cell | ROM 906AH. Manual page 37 |
| ME1 | 6800H-6FFFH | Graphics RAM, one user character code a cell | ROM 911AH. Manual page 37 |
| ME1 | 7000H-77FFH | Video RAM, one character code a cell | ROM 8E5FH. Manual pages 35 to 37 |
| ME1 | 7800H-7FFFH | CRT controller, 6845 style. A0 = 0 selects a register, A0 = 1 is its data | ROM 8DA8H. Manual page 37 |
| ME1 | D400H | Mode register | ROM 89B5H (`CONSOLE`) and 8A38H |
| ME1 | D800H | Select of the module box (`MODE`). Not video, not built | ROM table entry `MODULSW` |

The video RAM is linear. A row starts at row x 80, or at row x 40 (manual pages 35 and 36). The ROM keeps its variables at 77D0H-77FFH, behind the last cell of the screen.

The graphics RAM is also cleared through ME1 3000H by the ROM. The card does not decode that address.

## Mode register, D400H

The ROM keeps a copy at 77F4H and writes the copy to D400H.

| Bit | 1 means | Set by | Cleared by |
|---|---|---|---|
| 0 | 40 columns | `CONSOLE 40` | `CONSOLE 80`, `CONSOLE 0` |
| 1 | Inverse picture | `CONSOLE I` | `CONSOLE N`, `CONSOLE 0` |
| 2 | Character set 2 | `CONSOLE 2` | `CONSOLE 1`, `CONSOLE 0` |

The real card also has DIP switches for these three settings (manual page 38), and the PC7 line of the PC-1500 can invert its picture (manual pages 38 and 39). The FPGA card has the register only.

## CRT controller

The card uses `components/rtl/MC6845.vhd`. Its header lists what it does as the Motorola chip (data sheet: `components/doc/6845.pdf`), and what it does differently because the screen is on HDMI. New register values take effect together, at the next vertical blanking.

The ROM loads R0 to R13 from a table at 8E8FH (40 columns) or at 8EA1H (80 columns). The values that matter are these.

| Register | 80 columns | 40 columns | Use in the FPGA card |
|---|---|---|---|
| R1 columns shown | 80 | 40 | used |
| R6 rows shown | 25 | 25 | used |
| R9 scan lines a row, less 1 | 10 | 10 | used |
| R10 cursor mode and first line | 68H | 68H | used |
| R11 cursor last line | set by the ROM later | | used |
| R12, R13 display start | 7000H | 7000H | used |
| R14, R15 cursor address | set by the ROM later | | used, can be read |
| R0, R2 to R5, R7, R8 sync timing | | | ignored: the HDMI mode fixes the timing |
| R16, R17 light pen | | | read 0 |

R10 bits 6 and 5 select the cursor: 00 steady, 01 off, 10 and 11 blink at 1/16 and 1/32 of the frame rate.

## Characters

A cell is 8 dots wide and 11 scan lines high. Bit 7 of a byte is the left dot.

The font holds 2 sets of 256 characters of 16 bytes. Set 1 is the chart G of the manual (box drawing and block graphics, pages 41 and 42). Set 2 is the chart G1 (Greek letters and small digits, pages 43 and 44). Codes 00H-1FH are blank in both sets.

The graphics layer works as follows. The graphics RAM gives one code for each cell. The card draws the character of that code from the user character RAM, scan lines 0 to 9, on top of the text.

## Color

A color byte has the background in the high nibble and the foreground in the low nibble. Each nibble is IRGB: 1 blue, 2 green, 4 red, 8 intensity (manual correction sheet, `BACKGR`).

The FPGA card shows a color byte of 00H as white on black. This is a choice of this project. The reason: the ROM fills the color RAM with a value and then clears it at its start, so a strict color output is black on black until the first `BACKGR`. The real card has a monochrome output that does not use the color RAM.

## Reset

A reset clears the mode register and turns the cursor off. An MC6845 alone keeps all its registers at a reset. The card sets the generic `RESET_CURSOR_OFF` of `MC6845`, so that no cursor shows before the ROM has set it. The memories keep their content. The other CRT registers start with the values of 80 x 25.

## Not built

| Part | Effect |
|---|---|
| Light pen | `HPCURSOR` and `VPCURSOR` give 0 |
| Cassette sockets and `LOAD Q`, `SAVE Q` | Need IWS-TAPE, which is not part of this ROM |
| Module box | `MODE` has no effect |
| Keyboard connector | `KEY ON` needs an external keyboard |
| Composite video, sound, grey levels | The output is HDMI, video only |

## Use in another machine

The CP/M computer of `nano1500` (`nano1500/rtl/cpm`) has this card on its bus. Two generics of `iws_video` are for it. `ROM_ON => false` leaves the ROM out. `ASCII => true` puts ASCII shapes in the font at 27H, 5BH, 5CH, 5DH and 60H. The defaults give the card of the PC-1500.

## Limits of the ROM

The ROM is not changed, so these stay.

- `GVPRINT`, `GVCURSOR` and `COLORV` do nothing (ROM 914FH). Use `POKE#` for graphics and for color of single cells.
- `GCLS n` ignores `n`. It clears ME1 3000H-6E80H: the user characters, the color RAM and part of the graphics RAM.
- At its start the ROM copies the message `NEW0? :CHECK` to the screen and then writes `HECK ` again at the start of row 1. The CPU does these writes. It is not a fault of the card.

## Comparison with PockEmul

PockEmul 2.11.0 agrees on the ROM window, on the memory 5000H-77FFH in ME1, on the CRT controller at 7800H and 7801H (an HD6845), and on a linear video RAM at 7000H.

It emulates less than this card. It is monochrome, it has no graphics layer, no user characters and no character set 2, and it ignores writes to D400H. The user chooses 40 columns and the inverse picture from a menu. It draws 8 scan lines a row. The font uses lines 8 and 9, so those parts are cut off. A read of ME1 3000H gives 40H there. This has no effect, because both results of the ROM test at 911AH lead to the same code.

## Parts in this directory

| File | Content |
|---|---|
| `rtl/iws_video.vhd` | Address decode, ROM, RAMs, mode register, CRT controller. Second port of the memories for the picture |
| `rtl/iws_rom_pkg.vhd` | ROM and font. Generated by `pc1500/tools/iws_rom2vhdl.py`, do not edit |
| `rtl/iws_display.vhd` | Character generator: the pixels, from the addresses of the CRT controller |
| `tb/tb_iws_video.vhd` | Bus test |
| `tb/tb_iws_display.vhd` | Two frames of the picture |
| `tb/tb_iws_crtc.vhd` | Frames for the register values of a script |
| `doc/CRTC.md`, `doc/crtc_demo.bas` | How a program uses the CRT controller, with a demo |
| `doc/iws_demo.bas` | BASIC demo program. A copy from `nano1500` |
| `../../components/rtl/MC6845.vhd` | CRT controller: registers, cell addresses, cursor, HDMI sync |
| `../../components/tb/tb_mc6845.vhd` | Test of the CRT controller: registers, whole frames, cursor modes |

`nano1500/rtl/video/iws/` has the HDMI output of the Tang Nano 20K. `nano1500/tools/test_iws_display.py` and `test_iws_crtc.py` check the pixels. `pc1500/tools/iws_rtl.sh` runs the two tests. The test with the ROM on the CPU is `nano1500/tools/test_iws.py`.
