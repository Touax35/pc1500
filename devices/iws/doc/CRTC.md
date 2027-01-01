# Programming the CRT controller of the IWS card

A program can change the picture of the card through the registers of its CRT controller, a Motorola MC6845. This page lists what works on the FPGA card, what does not, and the values to write. The source is the Motorola data sheet (`components/doc/6845.pdf`) and the RTL (`components/rtl/MC6845.vhd`).

## Write a register from BASIC

The card selects a register at 7800H and takes its value at 7801H, both in ME1. `POKE#` writes its values to consecutive addresses, and the pair repeats up to 7FFFH. So one statement can set several registers.

```
POKE# &7800,6,12
POKE# &7800,12,112,13,80
```

The first line sets R6 to 12. The second line sets R12 to 112 and R13 to 80.

`CONSOLE 80` loads the registers of the 80 column screen again.

## What works

| Effect | Registers | Value for 80 columns |
|---|---|---|
| Scroll by n rows | R12, R13 | 7000H + 80 x n |
| Move by n characters | R12, R13 | 7000H + n. The start of each row comes in at the right end of the row above |
| Show fewer rows | R6 | Number of rows |
| Show fewer columns | R1 | Number of columns. A row in the memory then has this length too |
| Change the row height | R9 | Scan lines, less 1. With 7 the rows touch. From 16 on, the lines under the character are empty |
| Cursor shape | R10, R11 | First and last scan line. Add 32 to R10 for no cursor, 64 or 96 to blink |
| Cursor place | R14, R15 | 7000H + cell |

Keep these points in mind.

- The cursor belongs to an address, so it moves with the text when you scroll.
- The memories have 2048 cells and the screen has 2000. After the last cell, the picture goes on with the first one.
- The ROM keeps its variables in the last 48 cells (77D0H-77FFH). A full screen that scrolls shows them as characters. Do not write there. Show fewer rows to keep them off the screen, as the demo does.
- New values take effect at the next vertical blanking. If the blanking comes between the write of R12 and the write of R13, one frame has a mixed address. BASIC needs about 6 ms between the two writes, and a frame on the Tang Nano takes 33 ms. So about one in five changes of both registers shows such a frame. Machine code can make the gap much shorter.
- The ROM does not know the new start address. Its `CURSOR x,y` and `PRINT` count from 7000H.

## What does not work

The output is HDMI, and a monitor needs a standard mode. So the tricks that change the timing of a CRT have no effect.

| Trick | Registers | Why |
|---|---|---|
| Split screen, more than one start address in a frame | R4, R7, R12, R13 | The start address is taken once a frame |
| Smooth scroll by scan lines | R5 | The HDMI mode fixes the lines. Scrolling goes by rows |
| Move the picture on the screen | R2, R7 | The HDMI mode fixes the sync |
| Larger border or more cells than 1280 x 720 pixels | R0, R1, R4, R6 | The picture is cut off at the edge |
| Interlace and skew | R8 | Not built |
| Light pen | R16, R17 | Not built, they read 0 |

## Demo and test

[crtc_demo.bas](crtc_demo.bas) fills the screen, then shows a window of 12 rows, scrolls it down, up and to the side, changes the row height, and shows two cursors.

`nano1500/tools/test_iws_crtc.py` sets the registers for each effect and compares every pixel with a model. It also checks that the sync registers change nothing, and that a change in the middle of a frame waits for the next one. `--list` names its scenarios. A name runs only that one.
