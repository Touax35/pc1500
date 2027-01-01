# LCD and keyboard: SC882G, LF8082GE and the SDL3 window

Sources: `components/sim/SC882G.vhd`, `components/sim/LF8082GE.vhd`, `devices/pc1500/sdl/LF8082GE_sdl.vhd`, `devices/pc1500/sdl/KEYBOARD_sdl.vhd`, `devices/pc1500/sdl/lcd_view.c`, the Sail files in `devices/pc1500/sdl/`, and `components/rtl/SC882G.vhd`.
Testbenches: `components/tb/tb_rtl.vhd` (SC882G section) and `devices/pc1500/sdl/tb_pc1500_sdl.vhd` (the board with its LCD and keyboard).

> These are simulation models, not RTL. The LCD drive is digital: the multi-level voltages VA, VB, VM and VDIS are not modelled.

## The parts

The PC-1500 LCD has three parts:

- The LH5801 CPU drives the eight back-plates H0 to H7. A back-plate is a common electrode across one row of dots. The CPU counts the edges on its HIN input and drives one back-plate at a time while its DISP flip-flop is set. On the board HIN and HA are connected (Service Manual, CPU pin table).
- Four SC882G chips each hold 80 words of 4 bits and drive 40 segment outputs, S1 to S40. A segment is an electrode that crosses all eight back-plates.
- The LF8082GE glass shows a dot where a segment and a back-plate cross. In a phase, a dot is dark when its segment is on while its back-plate is driven.

No document in the repository gives the internal scan of the SC882G or the electrode map of the glass. The Service Manual (page 25) draws the electrode map, but it is not transcribed. These models take the map from the Sail emulator (`sail5801/src/c/pc1500_view.c`), which agrees with PockEmul.

## SC882G display RAM

The 80 words are 40 segments of two halves each. The address B8..B1 gives the word:

| Bits | Meaning |
|---|---|
| B8 B7 B6 B4 B3 B2 B1 | Segment k, 0 to 39 |
| B5 | Half: 0 holds phases 0 to 3, 1 holds phases 4 to 7 |

Bit n of a word is phase 4 × half + n. The board wires B8..B1 to AD7, AD6, AD5, AD0, AD4, AD3, AD2, AD1. So the byte at offset o of a display page is segment o / 2, half o mod 2. The ROM uses offsets 00H to 4FH in each page, which are exactly the 80 words. This corrects finding F1 of the coherence report: the old model had 40 words indexed by B, and the first ROM write at 764EH stopped the simulation.

A word with segment 40 or more does not exist. The simulation model ignores a write to it with a warning and does not drive DIO on a read. The synthesisable model ignores the write and reads 0.

| Page | Chips | Data bits |
|---|---|---|
| 7600H-764FH | 1 (low nibble) and 3 (high nibble) | D0-D3 and D4-D7 |
| 7700H-774FH | 2 (low nibble) and 4 (high nibble) | D0-D3 and D4-D7 |

## SC882G segment outputs

The chip counts the rising edges of HA. The CPU counts the same edges on HIN, so the two counters stay in step. Both start at 0 at power-up. The chip has no reset pin, so a CPU reset clears the CPU counter and not the chip counter.

While DIS is '1', S(k + 1) is the RAM bit of segment k for the current phase. While DIS is '0', every S output is '0'. On the board DIS is the CPU DISP output.

## LF8082GE glass

The glass keeps its picture in 160 bytes, in the layout of the display RAM. Bytes 0 to 79 are page 7600H and bytes 80 to 159 are page 7700H. Chips 1 and 2 give the low nibbles, chips 3 and 4 give the high nibbles. This is also the layout of the display buffer of the Sail emulator.

When H selects phase p, the glass waits for the time SETTLE (generic, 1 µs). If H did not change in that time, it stores the four chips' S outputs as the dots of phase p. The wait makes the result independent of the small delay between the change of S and the change of H. When no back-plate is driven (DISP is off), the glass is clear.

The glass has two architectures:

| Architecture | File | What it does | Needs |
|---|---|---|---|
| `glass` | `LF8082GE.vhd` | Keeps the picture in the signal `image`, for a waveform viewer | VHDL only |
| `sdl` | `LF8082GE_sdl.vhd` | Also draws the picture in an SDL3 window | `devices/pc1500/sdl/lcd_view.c`, SDL3, GHDL with the LLVM or GCC back end |

GHDL takes the architecture that it analysed last. Analyse `LF8082GE_sdl.vhd` after `LF8082GE.vhd` to get the window. The coherence tools analyse only `LF8082GE.vhd`, so they need no SDL3.

## The SDL3 window

The window is the window of the Sail emulator: the case, the LCD and the keyboard, with the host key of each PC-1500 key in a blue badge. `devices/pc1500/sdl/pc1500_view.c` draws it. It is a copy of the Sail file, so the look is the same. The annunciators BUSY to III are bits of 764EH and 764FH. The text uses the system's Arial Bold through `devices/pc1500/sdl/pc1500_font.c`, also a copy of the Sail file.

`devices/pc1500/sdl/lcd_view.c` opens the window, takes the host events and calls the Sail drawing. The ON key is drawn down while it is down.

The VHDL side calls `lcd_view_update` through GHDL VHPIDIRECT (a call from VHDL to a C function). It calls it on each change of the picture and at least once per REFRESH (generic, 1 ms of simulated time). The window shows at most 60 pictures a second. Its title shows the simulated time. If you close the window, the simulation stops.

The environment variables of `lcd_view.c` are:

| Variable | Effect |
|---|---|
| `LCD_VIEW_SCALE` | Window size as a part of the drawing, default 0.7 (1400 × 616 pixels) |
| `LCD_VIEW_BMP` | File: save the picture as a BMP, at most once a second and at exit |
| `LCD_VIEW_TEXT` | File: write the LCD dots as text, at most once a second and at exit |
| `LCD_VIEW_HEADLESS` | If set, open no window and draw into memory. Use it with `LCD_VIEW_BMP` or `LCD_VIEW_TEXT` on a machine without a display |
| `PC1500_TYPE` | Keys that the simulation types itself. See "Typed keys" below |
| `PC1500_TYPE_AT` | Simulated time in ms when the typing starts, default 400 |
| `PC1500_TYPE_LOG` | If set, print each typed step and its time |

If SDL3 cannot open a window, the simulation reports a warning and continues without the window.

## The keyboard

`KEYBOARD_sdl.vhd` is the keyboard of the board testbench. It has the behaviour of the Sail keyboard (`pc1500_keys.c`, `cpu_rts.c`, `pc1500_main.sail`):

- The key matrix has 8 columns on LH5810 PA0 to PA7 and 8 returns on the CPU IN port. A PA line that the LH5810 drives selects its column. The key codes and the matrix are in `devices/pc1500/sdl/pc1500_keys.h`.
- A pressed key in a selected column pulls its IN line to '0'. The pull-ups of the testbench give 'H' on the other lines.
- ON/BREAK is not in the matrix. Its level goes to LH5810 PB7: '1' while the key is down.
- ALL RESET drives the board reset low for 10 µs (generic RESET_PULSE). This resets the CPU and the LH5810.

The model reads the host keys at each change of PA and at least every 100 µs of simulated time (generic POLL). It calls `kbd_poll` and `kbd_scan` of `lcd_view.c` through VHPIDIRECT.

The host keys are the keys of the Sail emulator:

| Host key | PC-1500 key |
|---|---|
| Letters, keypad digits, arrows, Enter, Space | The same key |
| F1 to F6 | F1 to F6 |
| F7, F8, F9, F10, F11 | CL, MODE, DEF, SML, RCL |
| Shift+F10 | ↕ |
| Backspace | ◀ |
| Tab | SHIFT |
| Delete, Insert | DEL, INS (SHIFT then ◀ or ▶) |
| F12 | ON/BREAK |
| Shift+F12 | OFF |
| Ctrl+F12 | ALL RESET |
| Other characters (digits, `+`, `?`, `"`...) | The key, with SHIFT first if the PC-1500 needs it |

A mouse click on a key of the picture presses the key.

One thing is different from Sail. In Sail, many keys are held: the PC-1500 key is down while the host key is down. The simulation runs about 100 times slower than a real PC-1500. A host key held for 0.1 s would be down for only 1 ms of simulated time, which is too short for the ROM. So in the VHDL window every matrix key is a tap, and ON/BREAK is down for at least 20 ms of simulated time.

A tap is a key press from a queue. Sail counts a tap in IN port reads: down for 24 reads, then up for 24 reads. The pins do not show the IN reads, and while the ROM waits for a key it drives all PA lines without change. So the VHDL model counts one read per millisecond of simulated time (generic TAP_TICK) while the key's column is driven. A tap is down for 24 ms and up for 24 ms. When the ROM does not select the column, the tap waits.

### Typed keys

`PC1500_TYPE` gives keys to type, as text. Each character is typed as the host character would be. `{NAME}` is a PC-1500 key: `{ON}`, `{OFF}`, `{DEL}`, `{INS}`, `{ENTER}`, `{CL}`, `{MODE}`, `{DEF}`, `{SML}`, `{RCL}`, `{SHIFT}`, `{UP}`, `{DOWN}`, `{LEFT}`, `{RIGHT}`, `{F1}` to `{F6}`, and `{RESET}` for the ALL RESET switch. `{ON}` is down for 20 ms, then up for 20 ms. Each key waits for the end of the key before it.

## Run the board with its LCD

You need GHDL with the LLVM or GCC back end, SDL3 (`brew install sdl3`, found through `pkg-config sdl3`), a C compiler, and the six cpu5801 source files in `$CPU5801_DIR/src`.

1. From the project root, run `tools/pc1500_sdl.sh`. The script compiles the C files, analyses the board, links SDL3 and starts the simulation.
2. Close the window to stop. To stop at a time, give a GHDL run option: `tools/pc1500_sdl.sh --stop-time=500ms`.

After about 0.3 s of simulated time, the ROM shows `NEW0?:CHECK` with DEG, PRO and I. On an Apple M-series machine this takes about 30 s. Press ON (F12), then DEL (Delete) to clear the message. The ROM then shows the prompt `>`. One second of simulated time takes about 100 s, so the keys answer slowly.

For a run without a display:

```sh
LCD_VIEW_HEADLESS=1 LCD_VIEW_TEXT=lcd.txt LCD_VIEW_BMP=lcd.bmp tools/pc1500_sdl.sh --stop-time=300ms
```

To type keys in this run:

```sh
LCD_VIEW_HEADLESS=1 LCD_VIEW_TEXT=lcd.txt PC1500_TYPE='{ON}{DEL}AB' PC1500_TYPE_AT=350 \
  tools/pc1500_sdl.sh --stop-time=700ms
```

At 700 ms, `lcd.txt` shows `AB` and the cursor.

## Known limits

- The SC882G phase counter has no reset. A CPU reset after power-up puts the SC882G phase and the CPU phase out of step.
- The segment order on S1 to S40 and the back-plate order on H0 to H7 come from the Sail map, not from the Service Manual drawing.
- The glass has no persistence or contrast model. A dot is on or off.
- A tap counts simulated time, not IN reads as in Sail.
- No key can be held down, so the ROM does not repeat a key. Press the host key again.
- The picture shows a matrix key up, also during its tap.
