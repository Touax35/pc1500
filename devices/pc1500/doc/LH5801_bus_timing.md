# LH5801 bus cycle on the PC-1500

## Purpose

This document gives the bus cycle of the LH5801 CPU, as the LH5810 timing charts show it. It also tells how `components/rtl/LH5801_core.vhd` makes this cycle in the VHDL model, and where the model differs from the chip.

## Sources

| Source | Content |
|---|---|
| IMG_4667 | LH5810 register access: ΦOS, CS0, CS1, CS2, RS0 to RS3, ME0, WAIT, R/W and D0 to D7 in write mode and in read mode, PA, PB and PC outputs |
| IMG_4668 | LH5810 PΦ input, D0 to D7 latched into OPC, PC outputs, serial lines CL0, SD0, CL1 and SD1 |
| IMG_4669 | Wait control with W0 and W1: ME0, ME1, WAIT, DME0 and DME1, with and without an external wait |
| `Technical_Reference_Manuals/Chapter_2_LH5801_Complete.md` | ΦOS is 1.3 MHz with the 2.6 MHz crystal. A machine cycle is 1536 ns. The WA flip-flop samples WAIT on the falling edge of ΦOS |

The photographs are pages of the LH5810 chapter of the Sharp data book. The charts give the names of the timing parameters (tD, tF, tWS, tZM and others) but no values. This document uses the names only.

## Terms

ΦOS
: The system clock output of the LH5801 (pin 62). In the VHDL model it is the signal `pOS`. One period t is about 769 ns at 1.3 MHz.

Machine cycle
: One bus access of the CPU: one read or one write.

F0, R1, F1, R2
: The ΦOS edges of one machine cycle without a wait, in time order. F is a falling edge and R is a rising edge.

## The bus cycle

A machine cycle without a wait takes two ΦOS periods. This agrees with the 1536 ns of Chapter 2. The table gives the events of one cycle. The delay names are the names on the charts.

| Edge | Event | Chart |
|---|---|---|
| F0 | The address, CS0, CS1, CS2 and RS0 to RS3 change, tD after the edge. ME0 or ME1 goes high, tD after the edge. | IMG_4667, IMG_4669 |
| R1 | In a write cycle R/W goes low, t0 after the edge. The write data is valid before this edge. | IMG_4667 |
| F1 | The CPU samples WAIT (setup tWS, hold tWF). The LH5810 takes the write data: its PA, PB and PC outputs change tDR after this edge. | IMG_4667 |
| R2 | End of the cycle. The CPU takes the read data, which is valid tS before the edge. ME0 or ME1 goes low tF after the edge. R/W goes high tF after the edge. The write data floats tZF after the edge. | IMG_4667 |
| R2 to next F0 | ME0 and ME1 stay low for tWM, which is about half a period. | IMG_4667 |

### Wait

The CPU samples WAIT on each falling edge of ΦOS after F0. When WAIT is high at a falling edge, the cycle gets one more ΦOS period. The cycle ends at the first rising edge after a falling edge with WAIT low.

An access to the LH5810 always has one wait period. The LH5810 sets its own WAIT output high after ME rises, and the CPU samples it high at F1. The LH5810 cycle in IMG_4667 therefore takes three ΦOS periods. ME is high for two and a half periods.

### W0, W1, DME0 and DME1

IMG_4669 shows the wait that the LH5810 makes for slow memory. W0 or W1 and ME0 or ME1 rise tD after a falling edge of ΦOS. The LH5810 then sets WAIT high, tWS before the next falling edge. DME0 or DME1 rises only after some wait periods (the precharge time tP). It falls tF after ME falls. Without a wait, DME follows ME, tD after its rise and tF after its fall.

On the PC-1500, W1 goes to the connector with a 100 ohm pull-down. The schematic photographs do not show where W0 goes. The comparison run drives W0 and W1 low, so it has no W0 or W1 waits. Only the one-period wait of the LH5810 access remains.

### PΦ and port C

IMG_4668 shows that the LH5810 takes the data bus into OPC on the falling edge of PΦ. The PC outputs change tDP after the rising edge of PΦ. On the PC-1500, PΦ is tied to GND (IMG_4649), so OPC changes only by register writes.

## The VHDL model

`components/rtl/LH5801_core.vhd` makes this cycle from the fast clock `clk`. One ΦOS period is `CLK_PER_POS` clocks. `pOS` falls when the counter `cnt` goes to 0, and rises when `cnt` goes to `CLK_PER_POS / 2`.

The cpu5801 core makes one machine cycle for each clock enable `cen`. The wrapper gives one enable per machine cycle. It also makes ME0, ME1 and R/W into strobes inside the cycle.

| Edge | VHDL action, for `CLK_PER_POS = 8` |
|---|---|
| F0 | One clock after the edge, `gap` goes to 0. ME0 and ME1 come out. |
| R1 | One clock after the edge, `rw_en` goes to 1. In a write cycle RWn goes low. |
| F1 and later falling edges | WA (`wa`) samples `wWAIT` on the edge. One clock after it, `f1` goes to 1. |
| Rising edge after F1 | When `wa` is 0, `ending` goes to 1. Otherwise the cycle waits one more period. |
| One clock later | `rw_en` goes to 0, and RWn goes high (tF). |
| Two clocks later | `cen` is 1. The cpu5801 takes the read data and puts out the next address. `gap` goes to 1, so ME0 and ME1 go low. |

Each change happens one or two clocks after a ΦOS edge, never on the edge itself. The LH5810 runs on the edges of `pOS`. So it never sees a bus signal change at the instant it samples.

RWn rises one clock before the address changes. So a RAM never sees a new address while its write strobe is still low.

The timer tick `TM_CEN` stays at one tick every 64 ΦOS periods. That is one tick every 32 machine cycles without waits.

## Check

The coherence comparison (see `PC1500_coherence_report.md`) runs the PC-1500 ROM on this model and on the Sail LH5801 model.

| Run | Result |
|---|---|
| Old core, one ΦOS period per cycle, no bus fix | First difference at visible access 640 (finding F2) |
| Old core with the `rwstrobe` and `posphase` patches | All 38 083 visible accesses agree. The HM6116 model reports 24 tAW violations. |
| New core, two ΦOS periods per cycle | All 38 083 visible accesses agree. No model reports a violation. |

The first try of the new core changed R/W on the same clock as the rising edge of pOS. The LH5810 then saw a read at the end of its own write cycle. The read loaded undefined port pins into OPA, and OPA read back as X at visible access 3560. The one-clock delay (tF) in the table above removes this.

`tools/pc1500_rtl.sh` passes with the new core: `tb_rtl`, `tb_upd4990ac` and `tb_lh5801` pass, and all synthesis checks are OK.

## Differences from the chip

1. The LH5810 RTL (`components/rtl/LH5810.vhd`) takes a register write on each rising edge of ΦOS while it is selected and R/W is low. The chart shows that the chip takes the write at F1. In the model, an LH5810 write cycle is written at R2 and again at the end edge R3, with the same data. For most registers the second write has no effect. A write to the L register (RS = 0110) starts the transmitter twice. The ROM does not transmit in the comparison run, so this case is not tested.
2. The LH5810 RTL also sees R1 of a write cycle as a read, because R/W is still high at R1. A read of OPA or OPB at R1 loads the input pins into the register. The write at R2 then replaces the whole register, so no value is lost.
3. In a write cycle, the LH5810 drives the data bus from F0 to R1 of its own write cycle, because R/W is still high. The CPU drives the write data in the same time. The bus is undefined until R/W goes low. The LH5810 takes the data later, at R2, when the bus is stable.
4. The model has no delay values. tD and tF are one clock of `clk`. tWM is the rest of the half period after the enable.
5. While BRQ is high, the cycle does not end and ME0 or ME1 stays high. The chip releases the bus. The PC-1500 has no second bus master, so this has no effect.
