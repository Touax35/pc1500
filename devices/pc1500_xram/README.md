# pc1500_xram: extended RAM of the Sail emulator

This is the VHDL equivalent of `XRAM=1` in `sail5801` (`make run XRAM=1`, `--xram`). It is a development device and not a real Sharp module. It plugs into the module connector of the board, like the CE-155 in `../ce155`.

`forth5801/forthsh` needs it. The forthsh image is about 18 KB, more than a CE-155 holds.

## Memory map

The map is the one of `sail5801/src/sail/pc1500_bus.sail` with `lh5801_xram() = 1`. The RAM is in the ME0 space only.

| Area | Size | Select |
|---|---|---|
| 0000H-3FFFH | 16 KB | Y0 low |
| 4800H-6FFFH | 10 KB | S1 to S5: AD15 = 0, AD14 = 1, AD13 to AD11 = 001 to 101 |
| 8000H-BFFFH | 16 KB | Y2 low |

The total is 42 KB. These areas stay on the board: the user RAM at 4000H-47FFH (S0, but see `S0_SHADOW`), the display and the I/O at 7000H-7FFFH, and the ROM and the LH5810 at C000H-FFFFH. In ME1 (`DME0` low) the device does not answer.

## Layout

| Path | Contents |
|---|---|
| `rtl/pc1500_xram.vhd` | The device. No tri-state: the data bus is split into `DI`, `DO` and `DOE`. |
| `tb/tb_pc1500_xram.vhd` | Testbench. Both read modes. It checks every area, the edges, the gaps, ME1 and `ODn`. |
| `../../tools/xram_rtl.sh` | Runs the testbench (without and with a preload file), then GHDL `--synth` and `synth_gowin`. |
| `../../tools/xram_img.py` | Writes the preload file from binary images. |

## Ports and connection

| Port | Board signal (`PC1500_core`) |
|---|---|
| `Y0`, `Y2` | `MOD_Y0`, `MOD_Y2` |
| `DME0` | `MOD_DME0` |
| `ODn` | `MOD_OD` |
| `RWn` | `MOD_RW` (`'1'` = read) |
| `AD` | `MOD_AD` |
| `DI` | `MOD_DO` (the board data bus) |
| `DO`, `DOE` | `MOD_DI`, `MOD_DIE` |

The connector of the board has no S1 to S5 lines, so the device decodes 4800H-6FFFH from `AD`. `nano1500/rtl/pc1500_xram_emu.vhd` shows the connection.

## S0_SHADOW

The user RAM of the board at 4000H-47FFH is not part of this device, so a preload cannot reach it. A program that spans 4000H, such as forthsh, would have a hole. With `S0_SHADOW => true` the device holds a copy of that 2 KB, loaded from the file, and answers in parallel with the board RAM. Both get every write, so they agree after the first write of a byte. Before that, the bus is the OR of the preload byte and the 00 of the board RAM. `pc1500_xram_emu` sets it when `XRAM_INIT` is not empty.

## Generic

`REG_READ` is the same as for `HM6116` in `components/rtl`. When it is true, the read is registered, one clock after the address, and the arrays map to block RAM. Use it in an FPGA. When it is false, the read is asynchronous. This is for simulation: 42 KB of distributed RAM is too large to synthesize.

## Preload

The RAM can start with a program in it. The generic `INIT_FILE` names a file. The file is read when the design is elaborated, so a synthesis puts the bytes in the block RAM and the board starts with them. A simulation reads the same file.

### Process

1. Build the binary images. For forthsh, `make sail` in `forth5801/forthsh` writes `forthsh.img` (for 0000H) and `forthsh.boot` (for 8000H).
2. Convert them to the preload file:

   ```sh
   pc1500/tools/xram_img.py /abs/path/forthsh.hex 0000:forth5801/forthsh/forthsh.img 8000:forth5801/forthsh/forthsh.boot
   ```

3. Give the file to the tool that elaborates the design, with an absolute path:

   | Tool | How |
   |---|---|
   | `nano1500/tools/synth.sh` | `XRAM=1 XRAM_INIT=/abs/path/forthsh.hex tools/synth.sh` |
   | `nano1500/tools/test.sh` | `XRAM=1 XRAM_INIT=/abs/path/forthsh.hex tools/test.sh 1500` |
   | GHDL by hand | `-gINIT_FILE=/abs/path/forthsh.hex` (testbench), `-gXRAM_INIT=...` (`nano_top`) |

4. Load the bitstream. The file is not needed at run time: the bytes are in the bitstream.

A relative path is read from the directory where GHDL runs, so use an absolute path. A file that GHDL cannot open stops the elaboration with `pc1500_xram: cannot open`.

### Accepted file format

There is one format: a text file of hex bytes.

- One byte on each line, as two hex digits. Upper and lower case are the same.
- Line n, counted from 0, is the byte at address n of the ME0 space. The first line is address 0000H.
- The lines for 0000H-3FFFH, 4800H-6FFFH and 8000H-BFFFH are used, and those for 4000H-47FFH when `S0_SHADOW` is true. The other lines are read and ignored. They must still be there, so that the later lines are at the right address. `xram_img.py` writes them as 00.
- A file that ends early leaves the rest of the RAM at zero. An empty `INIT_FILE` (the default) gives zeros.
- CRLF line ends, spaces before or after the digits, extra columns after the first byte, and a missing final newline are all accepted. Only the first byte of a line is read.

These are not accepted. The reader does not report them, and the contents are wrong:

- Blank lines and comment lines. They take a line number, so all later bytes move to a wrong address.
- A `0x` prefix.
- Several bytes on a line. Only the first is used.
- Intel HEX, Motorola S-record, `.mem` files with `@address` lines, and binary files. Convert them first.

### The converter

`tools/xram_img.py OUT.hex ADDR:FILE [ADDR:FILE ...]` takes raw binary images, not Intel HEX. `ADDR` is the load address in hex (`0000`, `8000` or `0x8000`). The images can be in any order. It writes lines from 0000H to the end of the last image and fills the gaps with 00. It stops with an error when an image goes past BFFFH. Bytes placed at 7000H-7FFFH land in a skipped area and are lost without a message. Bytes at 4000H-47FFH are lost unless `S0_SHADOW` is true.

RAM that no image covers starts at 00. The Sail emulator starts it at FF. forthsh works with both. Remember this difference when you compare a memory dump or a trace with Sail.

To convert from Intel HEX, use `objcopy -I ihex -O binary`, or the `ihx2bin.py` tool of `forth5801/cam5801/tools`, and then `xram_img.py`.

## Verify

```sh
tools/xram_rtl.sh
```

The testbench prints `ALL CHECKS PASSED`. The synthesis step fails on a latch, a tri-state buffer or a multiple driver.
