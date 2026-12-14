# CE-158 simulation model

This folder holds a VHDL simulation model of the Sharp CE-158, the RS-232C and parallel interface for the PC-1500. The model is a reconstruction from the schematic photographs, the CE-158 service manual (`Technical_Reference_Manuals/CE158 Service manual.pdf`) and the MC14569B data sheet. The netlist, the status of each net and the open points are in [doc/CE158_connections.md](doc/CE158_connections.md).

The model has digital parts and analog parts. The analog parts use VHDL `real` signals in volts: the battery and charger, the DC-DC converter, the 5 V regulator, the low-battery detector, the power-on reset, the RS-232 line drivers and receivers, and the STROBE one-shot.

## Run the testbench

You need GHDL 6.0 (`--std=08`). Run this command from the `T5810` folder:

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
| `src/CE158.vhd` | The board: netlist of all parts |
| `src/CDP1854A.vhd` | UART, Mode 1, from `Technical_Reference_Manuals/datasheet/CDP1854A.PDF` |
| `src/HD14569B.vhd` | Programmable divide-by-N counter (baud rate), from `Technical_Reference_Manuals/datasheet/MC14569B-D.pdf` |
| `src/TC40H010.vhd`, `TC40H027.vhd`, `TC40H074.vhd`, `TC40H368.vhd`, `SN74LS04.vhd` | Logic chips |
| `src/SN75188.vhd`, `src/SN75189A.vhd` | RS-232 driver and receiver (analog) |
| `src/CE158_analog.vhd` | Power supply, power-on reset, oscillator, STROBE one-shot (analog) |
| `src/SC613128A07.vhd`, `src/SC613128A07_pkg.vhd` | ROM and its contents |
| `tb/tb_ce158.vhd` | Self-checking testbench |

The board also uses `../src/LH5810.vhd` for the LH5811 and `../pc1500/TC40H138.vhd`.

`src/SC613128A07_pkg.vhd` is generated. To make it again from the ROM dump, run this command from the `T5810` folder:

```sh
tools/ce158_rom2vhdl.py ../vendor/Sharp_CE-158/CE-158_ROM_ORIG.bin CE158/src/SC613128A07_pkg.vhd
```

## Limits

- These are simulation models, not synthesizable RTL.
- The analog models are first order. They give levels and time constants, not waveform detail.
- The board connects the LH5811 pin 34 (Y0 inverted) to the ME1 port of the LH5810 RTL. The document explains why (generic `SELECT_ON_PIN34`).
- The photographs `IMG_4651.jpeg` to `IMG_4666.jpeg` in this folder are not committed.
