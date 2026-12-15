# CE158/rtl: synthesisable CE-158

This folder has one synthesisable file for each digital part of the CE-158 simulation model in `../src/`. The netlist is the same; it is in [../doc/CE158_connections.md](../doc/CE158_connections.md). The files follow the rules of `../../pc1500/rtl/README.md`: a `clk` port, a split data bus, no 'X', no assertion and no latch.

Compile these files into their own library, for example `ce158`. Do not compile them into the same library as the simulation model or the PC-1500 chips: the entity names are the same.

## Verify

Run this command from the `T5810` folder:

```sh
tools/ce158_rtl.sh           # lockstep simulation, then synthesis
tools/ce158_rtl.sh --wave    # also write build/ce158_rtl/tb_ce158_rtl.ghw
```

1. `tb/tb_ce158_rtl.vhd` gives the same bus cycles, RS-232 input and printer signals to the RTL and to the simulation model. Each read compares the two data buses. Two decoders read the serial output of both boards and compare the characters. The other outputs are compared at each step. The steps are the digital groups of `tb_ce158` (T1 to T9, T11). The run has 79 checks and prints `ALL CHECKS PASSED`.
2. GHDL `--synth` and Yosys check `CDP1854A`, `HD14569B`, `SC613128A07` and `CE158`, and the script looks for latches.

Three changed copies of the RTL were run to show that the testbench finds faults: a wrong parity sense, a wrong DTR polarity and a receiver that samples one clock early. Each run failed.

## Files

| File | Simulation model | Differences |
|---|---|---|
| `CE158.vhd` | `../src/CE158.vhd` | See below. |
| `CDP1854A.vhd` | `../src/CDP1854A.vhd` | `clk`. TPB, TCLOCK, RCLOCK, PSI and CTS are sampled on `clk`, so an edge is seen one or two `clk` late. A write takes the data bus as it was one `clk` before the TPB trailing edge. CLEAR is synchronous. `RBUS_OE` is a new port. `MON_CR` gives the control register. |
| `HD14569B.vhd` | `../src/HD14569B.vhd` | `clk`. The pin clock is the enable `CLK_EN`. No delay. |
| `CE158_clk.vhd` | `CE158_osc`, `CE158_strobe` in `../src/CE158_analog.vhd` | The 153.6 kHz oscillator is an accumulator on `clk`: the mean frequency is exact. The STROBE one-shot is a counter of `STROBE_NS` (21 us, the result of the RC model). |
| `SC613128A07.vhd` | `../src/SC613128A07.vhd` | `clk`. A synchronous read, one `clk` of latency, as `../../pc1500/rtl/SC618128F.vhd`. `DOE` is a new port. The contents are `../src/SC613128A07_pkg.vhd`. |

`CE158.vhd` also uses `../../pc1500/rtl/TC40H138.vhd` and `../../src/LH5810.vhd` (the LH5811). The other logic chips are written as gates in `CE158.vhd`.

## The board, `CE158.vhd`

The differences from the simulation model are these:

- **Digital only.** There is no battery, converter, regulator, power switch or RC power-on reset. The `RESET` port does the work of the power-on reset: it resets the LH5811 and clears the UART.
- **Low battery.** `LOWBAT` is a port with the default `'0'` (battery good). It goes to PA5. A constant in its place does not pass Yosys, because PA is an inout port of the LH5811.
- **Data bus.** It is split into `DI`, `DO` and `DOE`. `DOE` is `'1'` when the ROM, the UART, the interrupt ID buffer or the LH5811 drives the bus. A read of DE00 drives only D7 on the real board; here `DO(6:0)` is `'1'`.
- **INT.** The open-drain INT pin is split. `INT_O` is `'1'` when the LH5811 asks for an interrupt. `INT_I` is the level of the connector line; DE00 reads it back.
- **RS-232.** The lines are logic levels on the TTL side of the SN75188 and SN75189A. For `TXD` and `RXD`, `'1'` is mark (idle). For `DTR_O`, `RTS_O`, `CTS_I`, `DSR_I` and `DCD_I`, `'1'` means that the line is on (positive).
- **Monitors.** `MON_UARTCLK` (the HD14569B output, 16 times the baud rate) and `MON_UART_CR` (the UART control register) are not pins. The pseudo-terminal bridge of the simulation reads them (`../host/RS232_PTY.vhd`).
- **LH5811 port pull-ups.** The BLOCKR pull-ups are weak `'H'` drivers between `pragma translate_off` and `translate_on`. Synthesis does not see them. In hardware, an FPGA pin needs its own pull-up.

The LH5811 data pins and the connector meet on a tri-state net inside the board, because the LH5810 RTL has an inout `D`. Yosys reports "multiple conflicting drivers" on it, as for `../../pc1500/rtl/PC1500.vhd`. `tools/ce158_rtl.sh` accepts those reports for `CE158` and fails on any other warning.
