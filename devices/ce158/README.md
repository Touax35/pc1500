# CE-158 simulation model and RTL

This folder holds a VHDL simulation model of the Sharp CE-158, the RS-232C and parallel interface for the PC-1500. The model is a reconstruction from the schematic photographs, the CE-158 service manual (`doc/manual/CE158_Service_Manual.pdf`) and the MC14569B data sheet. The netlist, the status of each net and the open points are in [doc/CE158_connections.md](doc/CE158_connections.md).

The model has digital parts and analog parts. The analog parts use VHDL `real` signals in volts: the battery and charger, the DC-DC converter, the 5 V regulator, the low-battery detector, the power-on reset, the RS-232 line drivers and receivers, and the STROBE one-shot.

The folder also holds a synthesisable version (the RTL) in `rtl/`; see [rtl/README.md](rtl/README.md). The RTL is the CE-158 that the PC-1500 simulation uses on its connector.

## Run the testbench

You need GHDL 6.0 (`--std=08`). Run this command from the project root:

```sh
tools/ce158_sim.sh           # build and run, one PASS or FAIL line per check
tools/ce158_sim.sh --wave    # also write build/ce158/tb_ce158.ghw for GTKWave
```

The script exits with 0 when the run prints `ALL CHECKS PASSED` and no `FAIL`. The run takes about 3 seconds and simulates about 145 ms. The testbench plays the PC-1500, the RS-232 host and the printer. It has 74 checks in twelve groups:

- T0: power-up, reset time, Vc+, Vc-, VDD, idle line levels
- T1: ROM banks (PV, PU), ROM off the bus outside 8000-9FFF
- T2, T3, T4: LH5811 registers, DTR and RTS levels, CTS, CD and DSR with hysteresis
- T5: the baud rate divider for 50, 110, 1200, 2400 and 4800 bd
- T6: UART transmit, 8N1 and 7E1 with parity, decoded from the TD voltage
- T7: UART receive, interrupt through the LH5811, interrupt ID at DE00, framing and overrun errors
- T8: Centronics data, STROBE pulse width, BUSY, INIT
- T9: low battery, adapter charge current
- T10: power switch off
- T11: a second HD14569B against the data sheet: N = 2, N = 192, N = 0 (256), BCD, CF low, N = 1 (no output), Q only with P7

## Files

| Path | Contents |
|---|---|
| `sim/CE158.vhd` | The board: netlist of all parts |
| `../../components/sim/CDP1854A.vhd` | UART, Mode 1, from `components/doc/CDP1854A.pdf` |
| `../../components/sim/HD14569B.vhd` | Programmable divide-by-N counter (baud rate), from `components/doc/HD14569B.pdf` |
| `../../components/rtl/TC40H010.vhd`, `TC40H027.vhd`, `TC40H074.vhd`, `TC40H368.vhd`, `SN74LS04.vhd` | Logic chips (plain RTL, used by the model as well) |
| `../../components/sim/SN75188.vhd`, `SN75189A.vhd` | RS-232 driver and receiver (analog simulation models) |
| `sim/CE158_analog.vhd` | Power supply, power-on reset, oscillator, STROBE one-shot (analog) |
| `../../components/sim/SC613128A07.vhd`, `SC613128A07_pkg.vhd` | ROM and its contents |
| `doc/manual/` | The service manual, the schematic and the owner's manual of the TRS-80 version. The photographs of the schematic are in `manuals/ce158/` |
| `tb/tb_ce158.vhd` | Self-checking testbench |
| `rtl/` | The synthesizable CE-158, see [rtl/README.md](rtl/README.md) |
| `tb/tb_ce158_stream.vhd` | The RTL with `rtl/RS232_STREAM.vhd`, at 27 MHz (`tools/ce158_stream.sh`) |
| `tb/tb_ce158_rtl.vhd` | The RTL against the simulation model (`tools/ce158_rtl.sh`) |
| `host/RS232_PTY.vhd` | The far end of the RS-232 cable, joined to a pseudo-terminal of the host |

The board also uses `../../components/rtl/LH5810.vhd` for the LH5811 and `../../components/sim/TC40H138.vhd`.

`components/sim/SC613128A07_pkg.vhd` is generated. To make it again from the dumps of the two ROM banks, run this command from the project root:

```sh
tools/ce158_rom2vhdl.py ../lhconf/rom/ce158/CE-158_ROM_SPV_RPU_LOW.bin ../lhconf/rom/ce158/CE-158_ROM_SPV_SPU_HIGH.bin components/sim/SC613128A07_pkg.vhd
```

## Serial port on macOS

The PC-1500 simulation can run with the CE-158 RTL on its 60-pin connector. The RS-232 port of the CE-158 is then a pseudo-terminal of the Mac. A host program opens it as if it were a serial port. Run this command from the project root:

```sh
CE158=1 tools/pc1500_sdl.sh
```

The run prints the name of the pseudo-terminal, for example `CE-158 serial port: /dev/ttys012`, and makes the link `build/pc1500_sdl/ce158.tty` to it. Open it with one of these:

```sh
screen build/pc1500_sdl/ce158.tty
../lhconf/tools/ce158link.py --port build/pc1500_sdl/ce158.tty --no-modem linktest
```

On the PC-1500, use the CE-158 commands as on the real machine. This example is a terminal session: what you type on the PC-1500 goes to the Mac, and what the Mac sends is shown on the LCD.

```
NEW
SETCOM 1200,8,N,1
OUTSTAT 0
TERMINAL
```

TERMINAL first shows `-----ENTER MENU SELECTION` for about one second of simulated time (several minutes of wall-clock time), then the menu `Terminal:  Ent Aut Quit`. Wait for the menu, then press F4 (the fourth key under the LCD, "Ent"): the display clears, BUSY goes off, and the terminal sends XON (11H). A key pressed before the menu is ignored.

TERMINAL needs more than 570 bytes of free memory. After a cold start (`NEW0?:CHECK`), type `NEW` first, or TERMINAL stops with ERROR 51 (CE-158 manual, pages 38 and 63).

How it works:

- `host/RS232_PTY.vhd` is the far end of the cable. It decodes the characters of the CE-158 and writes them to the pseudo-terminal. It sends the characters of the host program to the CE-158. `../pc1500/sdl/ce158_pty.c` opens the pseudo-terminal.
- The bridge runs on the baud rate clock of the CE-158 and reads the frame format (data bits, parity, stop bits) from the UART control register. So it follows `SETCOM` with no set-up on the Mac.
- CTS, DSR and CD are on, as on the cable of `lhconf` (`lhconf/doc/ce158.md`). There is no flow control. A pseudo-terminal has no modem lines, so give `ce158link.py` the `--no-modem` option.
- Host characters wait in a buffer until the PC-1500 program has set up the UART.

**The line is very slow.** The bit times are correct in simulated time, but the simulation runs about 150 times slower than a real PC-1500. At 1200 baud, about 7 characters arrive per minute of wall-clock time. A host program must not time out. A pseudo-terminal has no baud rate, so the setting of the host program does not matter.

Environment variables: `CE158_PTY_LINK` (the link name; empty for no link) and `CE158_PTY_LOG` (print each character on stderr).

To test both directions without a window, run the simulation without a display and let `tools/ce158_pty_check.py` play the host. In a second terminal, start the check script first. The second command types the session and sends `HI` from the PC-1500; the script answers `OK`, which TERMINAL mode shows on the LCD (`lcd.txt`):

```sh
tools/ce158_pty_check.py --link build/pc1500_sdl/ce158.tty --expect HI --reply OK
CE158=1 LCD_VIEW_HEADLESS=1 LCD_VIEW_TEXT=lcd.txt \
  PC1500_TYPE='{ON}{DEL}NEW{ENTER}SETCOM 1200,8,N,1{ENTER}OUTSTAT 0{ENTER}TERMINAL{ENTER}{WAIT 1500}{F4}{WAIT 300}HI' \
  tools/pc1500_sdl.sh --stop-time=9000ms
```

## Limits

- The files in `sim/` are simulation models. The synthesizable version is in `rtl/`.
- The analog models are first order. They give levels and time constants, not waveform detail.
- The board connects the LH5811 pin 34 (Y0 inverted) to the ME1 port of the LH5810 RTL. The document explains why (generic `SELECT_ON_PIN34`).
- The photographs `IMG_4651.jpeg` to `IMG_4666.jpeg` in this folder are not committed.
