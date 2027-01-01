# sd_image_port: disk images on a FAT32 card, in hardware

`rtl/sd_image_port.vhd` is a state machine between the LH5810 and `sd_spi_port`. The program sees a card without a file system, as before. On the card, each disk is a file in the root folder.

```
LH5810 -- sd_image_port -- sd_spi_port -- microSD card
```

It has the ports of `sd_spi_port`, and the input `plain`. The generic `IMAGES` of `microsd1500` puts it in. The default is `false`, and then nothing changes.

## Disk selection

The block number of CMD17 and CMD24 chooses the file. These are the areas that the CP/M BIOS of the nano board already uses, so the software does not change.

| Blocks | File | Size for CP/M |
|---|---|---|
| 0 to 1023 | `A.IMG` | 256,256 bytes |
| 1024 to 2047 | `B.IMG` | 256,256 bytes |
| 2048 to 4095 | `D.IMG` | 256,256 bytes |
| 4096 and up | `C.IMG` | 8,388,608 bytes |

The table is the constant `WINDOWS`. To add a disk, add a line there, make the tables of files larger, and give the disk to the BIOS.

## The switch for the ROM

PC4 of the LH5810 is the input `plain`. A reset clears it.

| PC4 | Commands | Used by |
|---|---|---|
| 0 | CMD17 and CMD24 go to the image files | CP/M, which does not know the switch |
| 1 | All commands go to the card unchanged | The ROM of `microsd1500`, which reads and writes FAT32 itself |

So the PC-1500 and the CP/M computer of `nano1500` have the same hardware, and can use the same card. BASIC programs are files next to `a.img`.

The ROM sets PC4 each time it starts the card. A ROM without this change cannot mount a card on a board with `IMAGES`. The new ROM also works on a board without `IMAGES`.

A program that changes PC4 must start the card again with CMD0. With PC4 = 1, writes can reach every block of the card.

## How it works

1. All bytes pass to the card, except the commands CMD17 and CMD24. The state machine keeps their six bytes.
2. After the last byte it holds `ready` low, finds the block in the file, and sends the command with the new address. The program waits for `ready` without a time limit.
3. The answer and the data pass directly. There is no sector buffer and no block RAM.

The first CMD17 or CMD24 after a CMD0 reads the partition table, the boot sector and the root folder. For each file, the state machine keeps one run of consecutive clusters. For a file in one piece, it reads each FAT sector once.

## Safety

With PC4 = 0:

- It sends no write command of its own. The FAT and the folders do not change.
- A write goes to the card only when its block is in the file and its cluster number is valid.
- Commands that could reach other parts of the card (CMD18, CMD25, CMD32, CMD38...) get the answer 04H and do not go to the card.
- No file, a block after the end of the file, a damaged chain or a card that is not FAT32 gives the answer 40H. CP/M prints its usual disk error.

## Limits

- The partition table must be MBR, with a partition of type 0BH or 0CH, or there is no table at all. GPT and exFAT are refused.
- SDHC cards only, as before.
- The names are `A.IMG` to `D.IMG` in the root folder, in the first 65,536 entries.
- A disk has at most 512 MB.
- A change of the card needs a reset, as before.
- A file in many pieces is slow: each step between two distant FAT sectors reads one sector, about 0.5 ms. Copy the files to an empty card to have them in one piece.
- A card whose block 0 has no 55AAH signature has no file system. It works as an old card, without translation. The generic `RAW` turns this off.

## Tests

`tb/test_image.py` needs GHDL, `dosfstools` and `mtools`. It makes 13 cards (clusters of 1 to 128 sectors, with and without MBR, one or two FATs, files in pieces, missing and short files, an old card, a damaged chain, a read error). It reads and writes through the port, then checks that only the blocks of the files changed. `nano1500/tools/test_cpm.sh` boots CP/M from such a card. The cases `images_on` and `images_on_files` of `microsd1500/tools/test_fat32.py` run the ROM on a board with `IMAGES`.

It was not tested on a real card.
