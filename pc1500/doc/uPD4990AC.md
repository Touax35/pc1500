# uPD4990A / uPD4990AC — simulation model

**Source:** `T5810/pc1500/uPD4990AC.vhd` (entity `uPD4990AC`, architecture `rtl`)
**Datasheet:** NEC µPD4990A, document IC-1755 (1st edition, March 1997). Two copies in the repository, same text: `Technical_Reference_Manuals/datasheet/NEC-uPD4990A-timer.pdf` (text layer, 20 pages) and `Technical_Reference_Manuals/datasheet/upd4990ac.pdf` (text layer, 20 pages).
**Testbench:** `T5810/pc1500/tb/tb_upd4990ac.vhd`
**Previous version:** replaced in this change; still in git history.

> **This is a simulation model, not RTL.** It is written to be synthesisable, but its purpose is to reproduce the chip's behaviour in simulation. Timing parameters (set-up, hold, delays) are not modelled.

## Scope

The uPD4990A is a serial calendar clock with a 32.768 kHz crystal, a 15-stage binary divider, BCD time and date counters (with year and leap years), serial data in and out, three-bit parallel or four-bit serial commands, timing-pulse output (TP), a 1 / 10 / 30 / 60 s interval timer, and test modes.

The uPD1990AC SystemVerilog model (`upd1990.sv`) was used only as a starting point. Where the uPD4990A datasheet says something different, this model follows the datasheet. The differences are listed under *Differences from `upd1990.sv`*.

## Pins

| Pin     | Direction | Meaning |
|---------|-----------|---------|
| `sysclk` | in | **Model clock, not a chip pin.** All logic runs on it. It must be faster than CLK (up to 500 kHz on the chip) and XTAL (32.768 kHz). |
| `C(2:0)` | in | Command pins. `C(0)` = C0, `C(1)` = C1, `C(2)` = C2. `"111"` selects serial command transfer mode. |
| `STB`   | in | Strobe. The rising edge latches the command. Ignored while CS = '0'. |
| `CS`    | in | Chip select, `'1'` = enabled. `'0'` inhibits CLK and STB (datasheet p.4). |
| `DIN`   | in | Serial data input. Sampled on the trailing (falling) edge of CLK. |
| `CLK`   | in | Serial shift clock. Data shifts on its trailing (falling) edge. |
| `DOUT`  | out | Serial data output, N-channel open drain. Drives `'0'` or releases (`'Z'`). |
| `TP`    | out | Timing pulse output, N-channel open drain. Same convention as DOUT. |
| `OE`    | in | Output enable. `'1'` = DOUT enabled. `'0'` releases DOUT. Test mode drives DOUT regardless. |
| `XTAL`  | in | 32.768 kHz oscillator input (the divider clock). |

There is **no reset pin**, as in the datasheet. Power-on values are the signal initial values (see *Power-on state*).

## Datasheet references (printed page numbers)

- p.1 — features, ordering, connection diagram (14-pin DIP and 16-pin SOP)
- p.2 — absolute maximum ratings, electrical and AC characteristics
- p.3 — block diagram
- p.4 — function specifications, Figure 1 (52-bit shift register layout)
- p.5 — terminals
- p.6 — command specifications: 3-bit table (C2 C1 C0) and serial table (C3' C2' C1' C0')
- p.7 — register control modes, time set and counter hold, release sequence, time read
- p.8 — TP selection and control, serial command transfer mode, test mode setting
- p.9 — interval output function, waveforms
- p.10 — test mode 1 and 2, output table by mode
- p.11–13 — command timing diagrams, data input/output timing (Figures 2–5)
- p.14 — power supply circuit, application

## Interface values

**Command, 3-bit parallel (p.6).** `C2 C1 C0`:

| Code | Function | Behaviour in the model |
|------|----------|------------------------|
| 000 | Register Hold | DATA OUT = 1 Hz |
| 001 | Register Shift | 40-bit shift; DATA OUT = shift LSB |
| 010 | Time Set & Counter Hold | 40-bit shift register → counter; counter held |
| 011 | Time Read | counter → 40-bit shift register; DATA OUT = 1 Hz |
| 100 | TP = 64 Hz | 50 % square wave on TP |
| 101 | TP = 256 Hz | 50 % square wave on TP |
| 110 | TP = 2048 Hz | 50 % square wave on TP |
| 111 | Serial command transfer mode | the next STB latches a serial command from the shift register |

**Command, serial 4-bit (p.6–8).** `C3' C2' C1' C0'`, effective only while `C = 111`:

| Code | Function | Behaviour in the model |
|------|----------|------------------------|
| 0000 | Register Hold | as 000; also releases test mode, TP = 64 Hz |
| 0001 | Register Shift | 52-bit shift (year included) |
| 0010 | Time Set & Counter Hold | 52-bit shift register → counter (year included) |
| 0011 | Time Read | counter → 52-bit shift register |
| 0100 | TP = 64 Hz | |
| 0101 | TP = 256 Hz | |
| 0110 | TP = 2048 Hz | |
| 0111 | TP = 4096 Hz | |
| 1000 | TP = 1 s interval (counter reset & start) | interval output, period 1 s |
| 1001 | TP = 10 s interval | period 10 s |
| 1010 | TP = 30 s interval | period 30 s |
| 1011 | TP = 60 s interval | period 60 s |
| 1100 | Interval Output Flag Reset | interval output forced to `'0'`; timer continues |
| 1101 | Interval Timer Clock Run | timer reset to zero, then started |
| 1110 | Interval Timer Clock Stop | timer stopped; output unchanged |
| 1111 | Test Mode Set | test mode on (see *Test mode*) |

## Shift register and time counter layout

The 52-bit shift register (Figure 1, p.4) is shown MSB first:

```
bit   51..48   47..40   39..36   35..32    31..24   23..16   15..8    7..0
     command    year     month    week      day       hour    minute   second
     (4 bit)   (BCD)    (binary) (binary)  (BCD)     (BCD)    (BCD)    (BCD)
```

- **Shift direction:** DATA OUT is the LSB (`sr(0)`), so the seconds units go out first. DATA IN enters at bit 51 (52-bit mode) or bit 39 (40-bit mode).
- **40-bit mode** (commands 001, 010, 011 with `C = 000..011` and the serial equivalents, see p.6): bits 51..40 (command and year) are not shifted, loaded or read.
- **52-bit mode** (serial command transfer, `C = 111`): year is included.
- The command nibble is the top four bits of the same register. In serial command transfer mode the command nibble is always shifted, even outside SHIFT mode, so a command can be sent at any time (p.7).

**Time counter:** seconds 00–59 BCD, minutes 00–59 BCD, hours 00–23 BCD, day 01–31 BCD, day of week 0–6 binary, month 1–12 binary, year 00–99 BCD.

**Calendar:** leap years are years divisible by 4 on the two-digit year (so 00 is a leap year). February has 28 days, or 29 in a leap year. Months with 30 or less days are handled automatically.

## Behaviour

### Time base

- XTAL rising edges drive a 15-stage binary divider (`div`). Bit *k* is a square wave at 32768 / 2^(k+1) Hz.
- **1 s tick:** falling edge of bit 14 (the divider wrap). The time counter advances on it.
- **0.5 s tick:** rising edge of bit 13. It drives the interval timer.
- **DATA OUT at 1 Hz:** bit 14 directly, so the square wave has exactly 1 s period.
- **TP taps:** bit 8 = 64 Hz, bit 6 = 256 Hz, bit 3 = 2048 Hz, bit 2 = 4096 Hz. Each is a 50 % square wave.
- **Test mode 2 tick:** rising edge of bit 1 = 8192 Hz.

### Serial shift

- DIN is sampled on the falling edge of CLK, and the shift register shifts on that edge (datasheet Figure 4 note: "trailing edge of CLK").
- Edges are detected in `sysclk` domain. CLK must be slower than `sysclk`, so the model's `sysclk` must be fast (the testbench uses 4 × XTAL).

### Command latch

- The rising edge of STB latches the command, provided CS = '1'.
- Parallel commands use `C`. Serial commands use the nibble in `sr(51:48)` when `C = "111"`.
- The decoder shares one code space: parallel `C` value `"0"&C` equals the serial code for 0000–0110.

### TIME SET and the counter hold (p.7)

- TIME SET loads the counter from the shift register and holds it.
- The hold lasts until the **release sequence** completes: commands 000, 001, 011 (serial 0000, 0001, 0011) in order, with no other command in between.
- On completion the counter is released and divider stages 14..9 are cleared. The datasheet says the set time then has ±15.625 ms accuracy, which matches keeping the 9 lower divider bits (2^9 / 32768 s).
- While held, the counter does not advance. Other commands (for example a time read) do not release the hold.

### TP output

- Commands 100–110 (and serial 0100–0111) select a divider tap and turn interval mode off.
- Serial 1000–1011 select the interval timer output, which replaces the tap.
- TP is not changed by register commands (000–011), except that serial 0000 releases test mode and sets TP to 64 Hz (p.8).
- Power-on TP is 64 Hz (see *Power-on state*).

### Interval timer (p.9)

- The timer counts 0.5 s ticks. The output toggles every N ticks, where N = 1, 10, 30 or 60 for a period of N seconds, so the output is a 50 % square wave of period N s.
- Interval set (1000–1011) resets the count and starts the timer.
- The timer runs independently of the time counter (p.9).

### Test mode (p.8, p.10)

- Serial 1111 sets test mode. Test mode is cancelled by parallel 000–110, by serial 0000, and by serial 0100–1110. Serial 0001–0011 do not cancel it.
- **Test mode 2** (`OE = '1'`): an 8192 Hz tick replaces the 1 Hz tick for the seconds counter, with carry into the higher counters.
- **Test mode 1** (`OE = '0'`, all counters receive 8192 Hz with no carry) is **not modelled**.
- In test mode DOUT is driven regardless of OE (p.10).

### Output pins

- **DOUT** is `'0'` when the selected bit is 0 and (OE = '1' or test mode). Otherwise it is `'Z'`. The bit is the 1 Hz square wave in REGISTER HOLD and TIME READ, and the shift register LSB otherwise (p.10).
- **TP** is `'0'` when the TP bit is 0, otherwise `'Z'`.
- Both pins need an external pull-up, as in the datasheet's application circuit (p.14). The testbench models it with `'H'`.

## Power-on state

The datasheet gives no power-on values. The model uses:

- time: year 00, month 1, week 0, day 01, 00:00:00 (`ct = x"001001000000"`);
- mode: REGISTER HOLD; no hold, no test mode, no interval;
- TP: divider tap 64 Hz (the test-mode release state on p.10);
- shift register: all zeros.

## Deviations from the datasheet

1. **No timing.** The AC characteristics (t_SU, t_STB, t_HLD, t_d1, t_d(c-o), t_DSU, t_DHLD) are not applied. All changes propagate in delta cycles.
2. **Test mode 1 is not modelled** (see above).
3. **Serial command 0111 and serial command transfer** are implemented. The register behaviour of command nibble shifting is the model's reading of p.7 ("data can be always shifted using the serial command transfer mode").
4. **Register count inconsistency in the datasheet:** p.6 says "48-bit" for some serial modes, while Figure 1 and the command text say 52 bits. The model uses 52 bits.
5. **Interval flag reset (1100)** forces the output to `'0'`. The datasheet says only that "the interval signal output to the TP pin is reset". The meaning is unverified.
6. **Interval output phase:** the datasheet does not say where the output starts after a set. The model starts it low and toggles on each N-tick boundary.
7. **Divider clear on release** clears bits 14..9. This is my reading of "reset the last 10–15 of 15 stage binary divider", and it matches the ±15.625 ms accuracy.
8. **Day-of-week** starts at 0 and increments each day. The datasheet does not define the mapping from numbers to weekdays.
9. **Open drain** is modelled as `'0'`/`'Z'`. A pull-up is needed to read a high level.
10. **Undefined inputs** (`U`, `X`, `Z`, `W`, `-`) are not specifically handled. They propagate through the logic.

## Differences from `upd1990.sv`

The uPD1990AC SystemVerilog model was used as a starting point, but this model follows the uPD4990A datasheet in these places. The uPD1990AC datasheet is not in the repository, so these are unresolved for the 1990AC itself:

| Topic | `upd1990.sv` | `uPD4990AC.vhd` | Source of this model |
|-------|--------------|-----------------|----------------------|
| Serial data sampling | rising edge of CLK | falling (trailing) edge of CLK | p.4 Figure 4 note |
| Counter hold release | when the mode changes away from TIME SET | after the 000, 001, 011 release sequence, which also clears divider bits | p.7 |
| TP after register commands | turned off | unchanged | p.8 wording (the 1990 choice is not confirmed) |
| Command 111 | TP = 4096 Hz | serial command transfer mode | p.6 table |
| Year | not present | present in the 52-bit mode | p.4, p.6 |
| 1 Hz output | square wave with period 1 s | square wave with period 1 s | both |
| DATA OUT / TP | push-pull | open drain | p.2 footnote |

The uPD1990AC SystemVerilog file should be aligned with these points once the 1990AC datasheet is found. Until then, the two models disagree on the first three rows.

## Tests

`tb/tb_upd4990ac.vhd` checks, by reading the chip's own serial output:

1. Power-on time.
2. DATA OUT in REGISTER HOLD toggles every 0.5 s (1 Hz).
3. Seconds advance once per second.
4. 40-bit TIME SET loads the time, with the year unchanged.
5. The counter is held after TIME SET.
6. The release sequence restarts the counter; one tick occurs within 1.1 s.
7. Serial 0111 gives TP 4096 Hz (a toggle every 160 ns).
8. Serial 1000 gives a 1 s interval output (toggle every 0.5 s).

Not covered: year readback (the test reads only the 40-bit form), year rollover, leap years, day and month rollover, test mode, CS inhibit, OE, interval 10/30/60 s, flag reset, and the stop and run commands. Add these before relying on the model for those features.

## Known testbench notes

- GHDL external names (`<<signal ...>>`) fail at run time in this installation, even in a minimal example. The testbench therefore reads time through the serial interface.
- String literals passed to unconstrained parameters are indexed from 0 with the leftmost character first. The testbench uses typed constants for serial nibbles so that bit order is correct.
