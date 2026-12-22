# Two VC 1541 disk drives in RTL

This device takes the place of two Commodore VC 1541 drives on the serial bus. It keeps D64 disk images on a microSD card. The TRAMsoft interface will use it, and a test port can use it now.

The device works at command level. It has no 6502 and no Commodore ROM. All code is new. The requirements are in `TRAMsoft/TRAMsoft-Parallel-Floppy-Interface/VC1541-SPECIFICATION.md` of the workspace. The numbers VC-n and V-n below are from that document.

## Files

| Path | Contents |
|---|---|
| `rtl/VC1541.vhd` | The device: bus lines in, card pins out. Its header lists the ports of the sequencer |
| `rtl/vc_iec.vhd` | The drive side of the serial bus, one byte at a time |
| `rtl/vc_seq.vhd` | The sequencer. Its header describes the instructions |
| `rtl/vc_sd.vhd` | The SD card in SPI mode. It checks the CRC of commands and data. It is for version 1, SDSC and SDHC cards |
| `rtl/iec_host.vhd`, `rtl/vc_port.vhd` | A bus controller and the test port for the sideband of the KVM1500 bridge |
| `ucode/dos.uc` | The microprogram: channels, files, directory, block map, commands, status |
| `tools/vcasm.py` | The assembler of the microprogram |
| `tools/vcsd.py` | Makes and changes the card on the Mac |
| `tools/d64.py` | Lists a D64 image and checks its links, block map and block counts |
| `tools/test.sh` | All tests |
| `sim/`, `tb/`, `tools/test_*.py`, `tools/vcsim.py` | Models and tests |

## Prepare a card

`format` erases the whole card. It accepts only a removable disk, shows its name and size, and asks you to type the disk name. Find the name with `diskutil list`. `N` is the disk number.

```sh
sudo python3 tools/vcsd.py format /dev/diskN
sudo python3 tools/vcsd.py put /dev/diskN 0 GAMES.d64
sudo python3 tools/vcsd.py use /dev/diskN 8 0
sudo python3 tools/vcsd.py list /dev/diskN
```

`use` selects the image of drive 8 or 9. `put --protect` sets the write protection of an image. `get` copies an image back to the Mac. All commands also work on a file in place of a disk. The layout of the card is VC-64.

`put` needs a file of 174848 bytes. To make an empty disk, put a file of zeros and send `N:NAME,ID` to the drive.

## What the drives do

- The devices are 8 and 9 after a reset. `M-W` to 77H changes the number.
- Channels 0 to 15 work as on the original. Files can be PRG, SEQ, USR and REL, with the modes R, W, A and M.
- The commands are N, C, R, S, I, V, P, U1, U2, UI, UJ, UI+, UI-, B-R, B-W, B-P, B-A and B-F.
- The choice of the blocks for a new file follows the rules of the original ROM listing. It was not compared with a real drive.
- All changes are on the card before the drive answers after a command or CLOSE.

## Differences from a real drive

- `M-R`, `M-E`, `B-E`, `U3` to `U8`, `&`, and `M-W` to other addresses give status 31 and set a lamp bit of the test port.
- Four channels can have a buffer at the same time. The number for the original is not certain (VC-34).
- A file of one or two bytes reads back with its real length.
- An error during a write to a file closes the channel. The file then stays open in the directory. `V` removes it.
- `N` with an ID fills the blocks with 4BH and then 01H. This first byte is not confirmed for the original.
- After a reset, the image choice of the test port stays. Image number FEH gives the choice back to the card.
- Two drives cannot listen at the same time.

## Tests

```sh
tools/test.sh                # all, about 3 minutes
tools/test.sh dos            # only the microprogram, in the simulator vcsim.py
RTL="files rel" tools/test.sh rtl
```

| Name | What it tests |
|---|---|
| `iec` | The bus and all its time limits (VC-8), at real speed and 9 times faster |
| `sd` | The card controller with three kinds of cards, and `vcsd.py` with image files |
| `seq` | The sequencer against `vcsim.py`, 20000 instructions of four random programs |
| `dos` | The microprogram: V-2 to V-8, all commands, errors, full disk, full directory, failed card writes, and random work on both drives. `d64.py` checks the image after the steps |
| `rtl` | The whole device with the test port, the bus and the card model. The answers and the last contents of the card must be equal to those of `dos` |

A test on the board is `nano/tools/hw_vc1541.py`. V-9 and V-10 need a real drive.

## Size

The microprogram has 3984 of at most 8192 words. More than 4096 words need more block RAMs. The drives and the test port use 9 block RAMs.
