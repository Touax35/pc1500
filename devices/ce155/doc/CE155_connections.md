# CE-155: netlist

This is the netlist of `devices/ce155/sim/CE155.vhd` (the model) and of `devices/ce155/rtl/CE155_core.vhd` (the RTL). The two have the same nets. The CE-155 is not on the PC-1500 board: it plugs into the connector.

## Ports

| Port | Direction | Meaning |
|---|---|---|
| `Y0` | in | Enable of the decoder, active low (`nG2A` of the TC40H138) |
| `DME0` | in | Enable of the decoder, active high (`G1`) |
| `S(2:0)` | in | Chip selects of bank 0 to 2, active low. `S(3)` is not used. |
| `ODn` | in | Output enable of the RAM, active low |
| `RWn` | in | Write enable of the RAM, active low (low = write) |
| `AD(15:0)` | in | Address bus |
| `D(7:0)` | inout | Data bus (the model, and `CE155`) |
| `DI`, `DO`, `DOE` | in, out, out | The data bus split (`CE155_core`) |
| `clk` | in | RAM write clock (RTL only) |

## Parts

| Part | Pin | Net |
|---|---|---|
| TC40H138 (`DECODER_INST`) | A2, A1, A0 | AD11, AD13, AD12 |
| | G1 | `DME0` |
| | nG2A | `Y0` |
| | nG2B | tied to `'0'` (always enabled, see below) |
| | Y7 | `CSn` of the HM6116 of bank 3 |
| HM6116, bank 0 to 2 | `CSn` | `S(0)` to `S(2)` |
| HM6116, bank 3 | `CSn` | Y7 of the TC40H138 |
| All four HM6116 | A(10:0) | AD(10:0) |
| | OEn | `ODn` |
| | WEn | `RWn` |
| | I/O | `D` (model), or `DI` and `DO` (RTL) |

The model calls the bank of Y7 "bank 7". The RTL calls it bank 3, as it is the fourth RAM.

## Source of the `nG2B` net

`nG2B` was tied to `'1'` in the first version of this netlist, and the bank at 3800H to 3FFFH never answered (finding F10). It is now tied to `'0'`. The evidence is the memory map: the CE-155 has 8 KB, and the Sail emulator (`sail5801/src/sail/pc1500_bus.sail`) has its RAM at 3800H to 3FFFH and 4800H to 5FFFH. No schematic of the CE-155 was read for this net or for the order of the decoder inputs. Y7 needs AD13, AD12 and AD11 all high, so the order does not change the result.
