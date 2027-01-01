# CE-155 simulation model and RTL

The CE-155 is the Sharp RAM module for the PC-1500. The model has one TC40H138 decoder and four HM6116 RAM chips (2 K x 8 each). This folder holds a simulation model and a synthesisable version (the RTL). The netlist is in [doc/CE155_connections.md](doc/CE155_connections.md).

## Layout

| Path | Contents |
|---|---|
| `sim/CE155.vhd` | The simulation model. The bus `D` is bidirectional. It has no clock. |
| `rtl/CE155_core.vhd` | The RTL. It has no tri-state: the bus is split into `DI`, `DO` and `DOE`. Use it inside an FPGA. |
| `rtl/CE155.vhd` | The pin wrapper: the ports of the model, plus `clk`. It has only the tri-state buffers of `D` around `CE155_core`. Use it at a real pin or on a simulation board. |
| `tb/tb_ce155_rtl.vhd` | Gives the same writes and reads to the model and to the RTL and compares the two buses. |
| `doc/CE155_connections.md` | The netlist. |

## The chips are not copied here

The decoder `TC40H138` and the RAM `HM6116` are shared parts. This folder has no copy of them:

- The RTL uses `../../components/rtl/TC40H138.vhd` and `../../components/rtl/HM6116.vhd`.
- The model uses `../../components/sim/TC40H138.vhd` and `../../components/sim/HM6116.vhd`.

The entity names are the same in both sets, so compile the RTL into its own library, `ce155`. Do not compile the two sets into the same library.

## Verify

Run this command from the project root:

```sh
tools/ce155_rtl.sh           # simulation, then synthesis
tools/ce155_rtl.sh --wave    # also write build/ce155_rtl/tb_ce155_rtl.ghw
```

1. `tb/tb_ce155_rtl.vhd` writes and reads banks 0 to 3 at several addresses, and reads with no bank selected. On each read the model and the RTL must give the same bus value, and the value that the test expects. The run has 16 checks and prints `ALL CHECKS PASSED`.
2. GHDL `--synth` and Yosys (`check -assert`) check `CE155_core` and `CE155`. The script fails on a latch. `CE155_core` must have no tri-state buffer. `CE155` has the 8 buffers of `D`.

## Differences between the model and the RTL

- **Clock.** The RTL has a new port `clk`. The write of the RAM is synchronous (see `../../components/rtl/HM6116.vhd`).
- **Data bus.** `CE155_core` splits `D` into `DI` (write data), `DO` (read data) and `DOE` (`'1'` means that a bank drives the bus). `CE155` puts the real bidirectional pin `D` around it.
- **Block RAM.** `CE155_core` has the generic `REG_READ`. When it is true, the read is registered and the RAM maps to block RAM. `nano1500` uses it.
- **Two banks at the same time.** The model gives `'X'` on the bus. The RTL gives the OR of the data of the two banks. The testbench does not test this case.

## Memory map

| Bank | Select | Address on the PC-1500 |
|---|---|---|
| 0 to 2 | `S(0)` to `S(2)` (S1 to S3 of the PC-1500 decoder) | 4800H to 5FFFH |
| 3 | The decoder of the module | 3800H to 3FFFH |

## Open point

The nets of the decoder inputs have no schematic as a source. `nG2B` was tied to `'1'` before, and bank 3 never answered (finding F10 in `../pc1500/doc/PC1500_coherence_report.md`). It is now `'0'`, from the memory map of the Sail emulator. See [doc/CE155_connections.md](doc/CE155_connections.md).
