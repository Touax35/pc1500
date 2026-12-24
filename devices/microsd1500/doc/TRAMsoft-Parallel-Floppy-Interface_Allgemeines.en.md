# TRAMsoft Parallel/Floppy Interface: General Information

> English translation of `TRAMsoft-Parallel-Floppy-Interface_Allgemeines.pdf` (German original, 9 pages). Page labels are the printed ones.

---

## Title page (page i)

TRAMsoft, Ambühler & Müller

Manual for the Parallel/Floppy Interface

11/09/85. Copyright by TRAMsoft Ambühler & Müller. Reproduction, even in part, is prohibited.

---

## Contents (page ii)

| Section | Page |
|---|---|
| General | iii |
| Warranty terms | iv |
| Connection | v |
| Switch-on and switch-off sequence | v |
| Operation as a parallel input/output interface | PI-1 |
| Operation as a CENTRONICS interface | CS-1 |
| Operation as a floppy interface | FI-1 |
| Standard floppy command set | FS-1 |
| Floppy command set extension | FE-1 |
| Technical data | A-1 |

---

## General (page iii, 14/01/85)

The TRAMsoft Parallel/Floppy Interface can do three different jobs:

- It can be used as a 16-bit parallel input/output interface. Each line can be configured as an input or an output.
- It can be used as a CENTRONICS interface, to send data to a printer with a matching interface.
- It can be used as a floppy interface, to connect one or more COMMODORE VC 1541 disk drives (or compatible devices).

The interface has two 8-bit ports, which are used for these functions. Therefore not all functions can be used at the same time. Ports A and B are assigned as follows:

| Port | Uses |
|---|---|
| A | High byte of the 16-bit parallel interface. Floppy connection. |
| B | Low byte of the 16-bit parallel interface. CENTRONICS interface. |

So these combinations are possible:

- Floppy interface and CENTRONICS interface
- Floppy interface and 8-bit parallel interface (port B)
- CENTRONICS interface and 8-bit parallel interface (port A)

> In every mode of operation, please follow the switch-on and switch-off sequence. Otherwise the computer and the peripheral devices can be damaged.

---

## Warranty terms (page iv, 11/09/85)

Warranty coverage: The warranty covers the repair or replacement of defective components, and the correction of the software within the specifications described in this manual.

Warranty period: 6 months from the invoice date.

Restrictions: Warranty claims are rejected in case of:

- tampering with the Parallel/Floppy Interface
- improper operation of the Parallel/Floppy Interface, in particular failure to follow the switch-on and switch-off sequence

> All liability for consequential damage caused by the Parallel/Floppy Interface itself or by its use is expressly excluded.

---

## Connecting the Parallel/Floppy Interface (page v, 11/09/85)

### Connection between the PC-1500 and the interface

The connection is made with the 60-pin peripheral connector, directly to the SHARP PC-1500/PC-1500A, to the SHARP CE-150, or to the TRAMsoft Expansion Box.

The computer and all peripheral devices must be switched off when you plug or unplug.

### Connection between the interface and a peripheral device

The connections to the peripheral devices and the connector pin assignments are described in the corresponding sections of this manual.

## Switch-on and switch-off sequence

> When a peripheral device is connected to the SHARP PC-1500 through the Parallel/Floppy Interface, a switched-off computer can be back-powered through the data or address lines. To avoid loss of data or programs, and damage to the computer, the interface or the peripheral devices, you must strictly follow the sequences below.

- Switching on: first the computer, then the peripheral devices.
- Switching off: first the peripheral devices, then the computer.

If the computer switches itself off through Auto Power Off, you must first switch off all connected peripheral devices before you switch the computer on again.

### Note

If the computer is switched on after the peripheral device by mistake, press the ALL RESET switch on the back of the computer, even if the computer seems to work normally. Errors can arise in system memory that only show their effect later during operation, and `NEW 0` cannot fix them.

---

## Anti Auto Power Off routine (AAPO) (page v.i, 11/09/85)

This software add-on prevents the automatic switch-off of the PC-1500/PC-1500A. It uses the serial output to generate periodic interrupts, which reset the Auto Power Off counter. Note these points:

- a) `CSAVE` or `CLOAD` switches the AAPO routine off. Switch it on again with `CALL &E107`. Ignore the system message `NEW 0 ...` or `:CHECK ...` that then appears. You can clear it with the CL key.
- b) If the Parallel/Floppy Interface is operated on the TRAMsoft E-Box, the slot it is plugged into must be in Direct Access Mode (see the E-Box manual).
- c) You can switch the AAPO routine off with `POKE &79DA,0`.

In all other cases the AAPO routine is switched on automatically when the Parallel/Floppy Interface is used, and switched off again when the interface is not used. You can test whether the AAPO routine is running with `PEEK &7B0A`. If it reads 0, the routine is active. If it reads a value other than zero, it is not.

Because the serial output is used to generate the interrupts, the BEEPs sound slightly distorted. This is probably only a problem if you use the PC-1500 as a musical instrument.

You must still follow the switch-on and switch-off sequence.

---

## OPN (pages vi and vii, 15/02/85)

Sets the preferred peripheral device.

### Syntax

```
OPN { "device-name" | device-name-variable }
```

The original shows a syntax diagram: `OPN`, then nothing, a string constant holding the device name, or a string variable holding the device name.

### Parameter description

- `device-name`: the name of the peripheral device to be preferred. If nothing is given, the last setting is canceled, so that no device is preferred any more.

### Explanation

The SHARP PC-1500 and its peripheral devices have a fixed set of BASIC keywords. Some keywords are recognized by several peripheral devices, for example `LLIST`, `LPRINT` and `TAB`. In these cases the address ranges of the peripheral devices decide which device responds to the command.

The `OPN` command lets you choose which device is addressed. It gives one device preference: the operating system always searches for a BASIC keyword in that device first. If the keyword is found in the table of that device, the matching routine is executed. If it is not found there, it is searched for in the rest of the system.

For example, if a SHARP CE-150 and a TRAMsoft Parallel/Floppy Interface are connected to the PC-1500, `OPN` can set whether `LLIST` sends a program to the CE-150 or to the CENTRONICS interface. The same applies to `LPRINT` and `TAB`.

### OPN (continued)

With `INPUT` and `PRINT` there is another way to select the device. The statement

```
PRINT #-device-number, expression ...
```

acts on the peripheral device with that device number and can be used instead of `LPRINT`.

Peripheral devices concerned, with their device names and device numbers:

| Peripheral device | Device name | Device number |
|---|---|---|
| SHARP CE-150, cassette interface | CMT | 1 |
| SHARP CE-150, printer | MGP | 2 |
| SHARP CE-158, RS-232 | COM | 8 |
| SHARP CE-158, CENTRONICS | LPRT | 9 |
| TRAMsoft Parallel/Floppy Interface, parallel/CENTRONICS | PAR | 12 |
| TRAMsoft Parallel/Floppy Interface, floppy extension | DISK | 15 |

Note: `OPN` can be executed manually or under program control.

### Important

`OPN` is a statement of the operating system of the SHARP PC-1500/PC-1500A.

> All warranty claims in connection with the `OPN` statement are therefore rejected.

### Error messages

- ERROR 34: No peripheral device with the given device name is connected (`OPN`).
- ERROR 35: No peripheral device with the given device number is connected (`PRINT #` and `INPUT #`).

---

## Technical data (page A-1, 01/12/84)

### Absolute maximum operating conditions

| Parameter | Value |
|---|---|
| Supply voltage | -0.3 V ... +6 V |
| Input level | -0.3 V ... supply + 0.3 V |
| Temperature | 0 ... 70 °C |

### Recommended operating conditions

| Parameter | Value |
|---|---|
| Supply voltage | 5 V ±10% |
| Input level | 0 V / supply |
| Temperature | 0 ... 40 °C |

### Specifications (5 V, 25 °C unless stated otherwise)

| Parameter | min. | max. |
|---|---|---|
| Input voltage high | 2.0 V | Vcc + 0.3 V |
| Input voltage low | -0.3 V | 0.8 V |
| Input current (CENTRONICS, port B), Vin = 0.4 V .. 2.4 V | | ±10 µA |
| Pull-up current (floppy, port A), Vin = 2.4 V | -100 µA | |
| Pull-up current (floppy, port A), Vin = 0.4 V | | -3.2 mA |
| Output high current (ports A, B), Vout = 2.4 V | -200 µA | |
| Output low current (ports A, B), Vout = 0.4 V | 3.2 mA | |
| Input voltage, PC-1500 off (ports A, B) | -0.3 V | 0.3 V |
| Total output current | | 20 mA |
| Total switched current | | 5 mA |
| Output strobe pulse width (CA2, CB2) | 700 ns | |
| Input strobe pulse width (CA1, CB1) | 500 ns | |
| Data setup time | 150 ns | |
| Input rise and fall times (CA, CB) | | 1 µs |
