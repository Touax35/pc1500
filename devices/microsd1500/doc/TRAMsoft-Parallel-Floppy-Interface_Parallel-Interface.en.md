# TRAMsoft Parallel/Floppy Interface: Parallel Interface

> English translation of `TRAMsoft-Parallel-Floppy-Interface_Parallel-Interface.pdf` (German original, 16 pages). Page labels are the printed ones. The syntax diagrams of the original are written here as syntax lines. `[x]` marks a parameter. Parts in `{ }` are optional.

---

## General information on operation as a parallel interface (page PI-1, 07/01/85)

### Connection between the PC-1500 and the parallel interface

The connection is made with the 60-pin peripheral connector, directly to the SHARP PC-1500/PC-1500A, to the SHARP CE-150, or to the TRAMsoft Expansion Box.

### Connection between the parallel interface and a peripheral device

The peripheral device is connected through the 25-pin Cannon (D-sub) connector on the back of the interface. The signals on the connector are at TTL level. For the load capacity, see the data sheet in the appendix. To drive relays from the parallel interface, you need an intermediate amplifier. TRAMsoft offers an add-on to the parallel interface that lets you drive relays from an external power supply.

### Other ways to connect

The parallel interface can be used as follows:

- 16-bit port (port A and port B)
- 8-bit port (port A) and CENTRONICS interface
- 8-bit port (port B) and floppy interface (additional software needed)

---

## Pin assignment of the 25-pin Cannon connector (page PI-2)

View of the connector: pins 1 to 13 are in the top row (pin 1 at the left), pins 14 to 25 in the bottom row (pin 14 at the left).

| Pin | Name | Function |
|---|---|---|
| 1 | CB2 | Strobe for port B |
| 2 | PB0 | Data line 0 of port B |
| 3 | PB1 | Data line 1 of port B |
| 4 | PB2 | Data line 2 of port B |
| 5 | PB3 | Data line 3 of port B |
| 6 | PB4 | Data line 4 of port B |
| 7 | PB5 | Data line 5 of port B |
| 8 | PB6 | Data line 6 of port B |
| 9 | PB7 | Data line 7 of port B |
| 10 | CB1 | Interrupt request for port B |
| 11 | RS0 | Reset 0 (inverted) |
| 12 | GND | Ground |
| 13 | CNT | Counter input (counter in) |
| 14 | CA2 | Strobe for port A |
| 15 | PA0 | Data line 0 of port A |
| 16 | PA1 | Data line 1 of port A |
| 17 | PA2 | Data line 2 of port A |
| 18 | PA3 | Data line 3 of port A |
| 19 | PA4 | Data line 4 of port A |
| 20 | PA5 | Data line 5 of port A |
| 21 | PA6 | Data line 6 of port A |
| 22 | PA7 | Data line 7 of port A |
| 23 | CA1 | Interrupt request for port A |
| 24 | RS1 | Reset 1 (inverted) |
| 25 | GND | Ground |

---

## Function of the lines of the parallel interface (page PI-3)

### Data lines

The data lines PA0 ... PA7 and PB0 ... PB7 exchange data from and to the computer.

### Control lines 1 (interrupt request)

The control lines CA1 and CB1 are inputs. They can signal to the computer that a peripheral device wants to exchange data. For this, a flag is set in the port, which the computer can poll. When you configure the ports, you can specify whether the flag is set on a positive edge, on a negative edge, or not at all (see `PCON`, page PI-4). The flag is reset on every write or read operation on the corresponding port.

### Control lines 2 (strobe)

The control lines CA2 and CB2 can be used as inputs or outputs. As inputs they work like the control lines CA1 and CB1. As outputs they can tell the peripheral device that the computer is ready for the data exchange, or that it wants one. You can set them "high" or "low", generate a pulse, or define a handshake controlled by the port (see `PCON`, page PI-5).

### Reset

When the computer is switched on, the reset lines go "high" with a delay of about 10 ms relative to the supply voltage. This can be used to initialize peripheral devices.

### Counter input (counter in)

If an I/O port with a built-in counter is used, this connection is available on the connector (not standard).

### Ground

Ground potential of the computer, without galvanic isolation.

> For detailed information, see the data sheet of the Rockwell R65C21.

---

## PCON (pages PI-4 to PI-6)

Sets the data direction, and the behavior or effect of the control lines, of the given port (port configuration).

### Syntax

```
PCON [port] , {[direction]} {, {[control-line-1]} {, {[control-line-2]}}}
```

Each parameter is a string constant or a string variable.

The diagram of the original always shows the three commas. Examples 2, 3 and 4 below leave out the commas after the last parameter, so the syntax line above does the same.

### Parameters

[port]: the port to be configured.

- `"A"` for port A
- `"B"` for port B

[direction]: the data direction of the 8 data lines of a port. Give one letter per line. The leftmost letter is the most significant line (PA7, PB7) and the rightmost letter is the least significant line (PA0, PB0).

- `"I"` for input
- `"O"` for output

[control line 1]: the effect of the control line CA1 or CB1.

- `"+"` for positive edge
- `"-"` for negative edge
- `"D"` for disable

[control line 2]: the behavior or effect of the control line CA2 or CB2.

As an output:

- `"H"` for state "high" (min. 2.4 V)
- `"L"` for state "low" (max. 0.4 V)
- `"P"` for a pulse when data is ready (high - low - high)
- `"S"` for handshake

As an input:

- `"+"` for positive edge
- `"-"` for negative edge
- `"D"` for disable

`"P"` and `"S"` work on port A only when it is used as an input, and on port B only when it is used as an output.

### Notes

- After switch-on, all lines are defined as inputs and all control lines are set to "disable".
- Parameters that are not to be changed need not be given.
- The parameter "port" and at least one more parameter must be given.
- `PCON` can be executed manually or under program control.

### Examples

1. The 3 least significant lines of port B are inputs, the others outputs. Control line CB1 is disabled. Control line CB2 emits a pulse when the data is applied.

   ```basic
   PCON "B","OOOOOIII","D","P"     (ENTER)
   ```

2. Change the configuration of example 1 so that the flag of control line CB1 is set on a falling edge.

   ```basic
   PCON "B",,"-"     (ENTER)
   ```

3. All lines of port A are outputs. The control lines are not changed.

   ```basic
   PCON "A","OOOOOOOO"     (ENTER)
   ```

4. The lines PB0, PB2, PB3 and PB6 are inputs, the others outputs.

   ```basic
   PCON "B","OIOOIIOI"     (ENTER)
   ```

---

## PFLAG (page PI-7)

Returns the state of the flags of the given port.

### Syntax

```
PFLAG [port]
```

`[port]` is a string constant or string variable: `"A"` for port A, `"B"` for port B. It names the port whose flags are read.

Result: a numeric value.

### Explanation

The result is a number from 0 to 3. The two least significant bits show the state of the flags. Bit 0 is the flag of control line CA2 or CB2, and bit 1 is the flag of control line CA1 or CB1. 0 means flag cleared, 1 means flag set.

| PFLAG | Flag for CA1, CB1 | Flag for CA2, CB2 |
|---|---|---|
| 0 | cleared | cleared |
| 1 | cleared | set |
| 2 | set | cleared |
| 3 | set | set |

Note: `PFLAG` can be executed manually or under program control.

---

## PGET (page PI-7,1, 11/02/85)

Returns a numeric value according to the state of the given line.

### Syntax

```
PGET ( [port] , [line] )
```

Result: a numeric value.

- [port] (string constant or variable): the port whose line is read. `"A"` for port A, `"B"` for port B.
- [line] (numeric expression or variable): the line whose state is read, a number from 0 to 7, for the lines PA0 ... PA7 or PB0 ... PB7.

### Notes

- If the line is "low", `PGET` returns 0.
- If the line is "high", `PGET` returns 1.
- `PGET` can be executed manually or under program control.
- See also "Assignment of the lines", pages PI-10 and PI-11.

## PGET$ (page PI-7,2)

Returns a text according to the state of the given line.

### Syntax

```
PGET$ ( [port] , [line] )
```

Result: text. The parameters are the same as for `PGET`.

### Notes

- If the line is "low", `PGET$` returns `"L"`.
- If the line is "high", `PGET$` returns `"H"`.
- `PGET$` can be executed manually or under program control.
- See also "Assignment of the lines", pages PI-10 and PI-11.

---

## PREAD (page PI-8, 07/01/85)

Returns a numeric value according to the signals at the given port.

### Syntax

```
PREAD [port]
```

Result: a numeric value.

[port] (string constant or variable): the port to be read.

- `"A"` for port A
- `"B"` for port B
- `"*"` for ports A and B as a 16-bit input. Port A is read as the high byte and port B as the low byte.

### Notes

- For port `"A"` or `"B"` the result is a number from 0 to 255 decimal.
- For port `"*"` the result is a number from 0 to 65535 decimal.
- Lines set as outputs are read with the value they were last set to.
- `PREAD` can be executed manually or under program control.
- See also "Assignment of the lines", pages PI-10 and PI-11.

---

## PSET (pages PI-8,1 and PI-8,2, 11/02/85)

Puts the given line into the given state.

### Syntax

```
PSET [port] , [line] , [state]
```

- [port] (string constant or variable): the port of the line. `"A"` for port A, `"B"` for port B.
- [line] (numeric expression or variable): the line to address, 0 to 7, for PA0 ... PA7 or PB0 ... PB7.
- [state] (numeric expression or variable): 0 for "low", 1 for "high".

### Notes

- `PSET` does not change lines that are set as inputs.
- `PSET` can be executed manually or under program control.
- See also "Assignment of the lines", pages PI-10 and PI-11.

### Examples

1. Set line PA3 (line 3 of port "A") "high".

   ```basic
   PSET "A",3,1     (ENTER)
   ```

2. Set line PB5 (line 5 of port "B") "low".

   ```basic
   PSET "B",5,0     (ENTER)
   ```

3. Toggle line PA7 from its current state to the opposite state.

   ```basic
   PSET "A",7,(ABS ((PGET "A",7)-1))     (ENTER)
   ```

   > Translator's note: this example is printed as in the original. The syntax on page PI-7,1 has the parameters of `PGET` in parentheses, `PGET ("A",7)`. The original does not say if both forms work.

---

## PWRITE (page PI-9, 07/01/85)

Sets the outputs of the given port according to the given numeric value.

### Syntax

```
PWRITE [port] , [value]
```

[port] (string constant or variable): the port to which the value is output.

- `"A"` for port A
- `"B"` for port B
- `"*"` for ports A and B as a 16-bit output. The high byte is output on port A and the low byte on port B.

[value] (numeric expression or variable): the wanted states of the outputs.

### Notes

- For port `"A"` or `"B"` the value must be in the range 0 to 255 decimal.
- For port `"*"` the value must be in the range 0 to 65535 decimal.
- `PWRITE` does not change lines that are set as inputs.
- `PWRITE` can be executed manually or under program control.
- See also "Assignment of the lines", pages PI-10 and PI-11.

---

## Assignment of the lines (page PI-10)

If one of the ports is used as an 8-bit port, the lines have these numeric values:

| Line | Value (decimal) |
|---|---|
| PA0, PB0 | 1 |
| PA1, PB1 | 2 |
| PA2, PB2 | 4 |
| PA3, PB3 | 8 |
| PA4, PB4 | 16 |
| PA5, PB5 | 32 |
| PA6, PB6 | 64 |
| PA7, PB7 | 128 |

If both ports are used together as a 16-bit port:

| Line | Value (decimal) | Line | Value (decimal) |
|---|---|---|---|
| PB0 | 1 | PA0 | 256 |
| PB1 | 2 | PA1 | 512 |
| PB2 | 4 | PA2 | 1024 |
| PB3 | 8 | PA3 | 2048 |
| PB4 | 16 | PA4 | 4096 |
| PB5 | 32 | PA5 | 8192 |
| PB6 | 64 | PA6 | 16384 |
| PB7 | 128 | PA7 | 32768 |

To set a line "high" (at least 2.4 V), output the matching value from the table above. To set a line "low" (max. 0.4 V), output zero. To set several lines of a port "high", add the matching values. When a port is read, each line that is set gives its value, and each line that is not set gives zero.

## Assignment of the lines: examples (page PI-11)

1. On port A, set the lines PA0, PA1, PA5 and PA7 to high and the others to low. The value is found as follows:

   ```
       PA0 has the weight    1
     + PA1 has the weight    2
     + PA5 has the weight   32
     + PA7 has the weight  128
       Value for PWRITE = 163
   ```

   So the statement is `PWRITE "A",163`.

2. Both ports are configured as inputs and are to be used as a 16-bit port. Assume that the lines PB0, PB2, PB3, PB7, PA1, PA5, PA6 and PA7 are at high potential and the others at low potential. Then `PWRITE "*"` returns the value 57997, namely 1+4+8+128+512+8192+16384+32768 = 57997.

   > Translator's note: the original says `PWRITE "*"` here. A port is read with `PREAD`, so this is probably an error in the original.

3. On port B, set line PB5 to high potential and leave all other lines unchanged:

   ```basic
   PWRITE "B",(PREAD "B"OR 32)
   ```

4. Reset the line set in example 3:

   ```basic
   PWRITE "B",(PREAD "B"AND 223)
   ```

---

## List of instructions (page PI-12, 11/02/85)

| Command | Abbreviation | Short description | Page |
|---|---|---|---|
| PCON | PC. | Sets the data direction, and the behavior or effect of the control lines, of the given port. | PI-4 |
| PFLAG | PF. | Returns the state of the flags of the given port. | PI-7 |
| PGET | -- | Returns the state of the given line as a numeric value. | PI-7,1 |
| PGET$ | PG. | Returns the state of the given line as text. | PI-7,2 |
| PREAD | PRE. | Returns a numeric value according to the signals at the given port. | PI-8 |
| PSET | PS. | Puts the given line into the given state. | PI-8,1 |
| PWRITE | PW. | Sets the outputs of the given port according to the given numeric value. | PI-9 |
