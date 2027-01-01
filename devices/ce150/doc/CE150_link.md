# CE-150 link: the aux stream

The CE-150 in the FPGA talks to the host on the aux channel of the KVM1500 bridge. On the host it is the file `<dir>/aux` of `kvm1500d.py`. The bridge moves 32 bytes each way in each 50 ms cycle (640 B/s). The link is `rtl/CE150_link.vhd`. The host end is `nano1500/host/nano_paper.c`.

## FPGA to host: plotter packet, 3 bytes

| Byte | Bits | Meaning |
|---|---|---|
| 0 | `1 c c p r r r r` | Bit 7 is 1: start of a packet. `cc` is the pen color (0 black, 1 blue, 2 green, 3 red). `p` is 1 when the pen is down. `rrrr` is 0 (reserved). |
| 1 | `0 x x x x x x x` | dx: sum of X steps, 7 bit two's complement (-64 to 63). Plus is to the right. |
| 2 | `0 y y y y y y y` | dy: the same for the steps of motor B. Plus is a count up of the ring, which moves the paper back. The ROM feeds the paper forward with minus. The host draws with the sign changed. |

The deltas draw with the pen state of byte 0. Bytes 1 and 2 never have bit 7 set, so a reader that loses a byte finds the next start byte. A start byte inside a packet cancels the packet.

The host draws one straight line for a packet. So a packet holds a run of equal steps. A run ends (the first condition that holds):

- A step goes in another direction.
- 10 ms (`FLUSH_CLKS`) have passed since the first step of the run.
- A sum reached 60 steps.
- The pen or the color changes. The packet then holds the steps made before the change.

The FPGA does not wait for the host. Runs wait in a queue of 1023 packets (one block RAM). The stream moves about 200 packets each second. A long drawing with many corners can fill the queue. Then the run goes on over the corners: the picture loses corners, and it keeps the position until a sum saturates at 63.

## Tape packets, FPGA to host: 3 bytes

The first byte is 81 or 82. Its low nibble is not 0, so a reader of plot packets skips them.

| Packet | Meaning |
|---|---|
| `81 lo hi` | A byte that the PC-1500 recorded (CSAVE). `lo` is bits 6:0, `hi` is bit 7. |
| `82 r f` | State. `r` is bit 1 = relay 1 on, bit 0 = relay 0 on. `f` is the number of bytes waiting in the play queue (0 to 16). It is sent when one of them changes. |

## Host to FPGA: bit 7 starts a packet

| Packet | Meaning |
|---|---|
| `C1 lo hi` | A byte for the tape player (CLOAD), 3 bytes. The board holds 16. The host should keep the queue under 10, and it must not send more when the queue is full (the byte is lost). |

Single bytes:

| Byte | Meaning |
|---|---|
| A1, A0 | Paper feed key pressed, released. On the real printer PB7 of the LH5811 is 1 while the key is pressed (Sharp service manual, circuit diagram). The RTL has this polarity. |
| B1, B0 | Battery low, good (PB6 of the LH5811 is high when low) |
| A2, A3 | PRINT switch on the dot side (PA5 = 0), on the P side (PA5 = 1, the default). |

Other bytes are ignored. Test: `nano_paper --send A1`. The window of `nano_paper` sends A1 and A0 while the mouse is on FEED, and A2 or A3 when the PRINT switch is clicked. With the hub (`ce150tape.py`), the hub forwards those bytes from its paper PTY to the aux PTY.

With the tape, one process must own the aux PTY, because two readers would split the stream. `nano1500/tools/ce150tape.py` reads it, passes the plot packets on to `nano_paper` through a second PTY (`<dir>/paper`), and does the tape.

## How the pen and the color are known

| Item | Source |
|---|---|
| Pen down | The ROM pulses PB1 of the LH5811 (B00FH bit 1) to lower the pen, PB0 to raise it (routine AB14H). The model keeps the last pulse. |
| Color | The pen revolver in `CE150_plotter`: a ratchet that advances by half a step for each round trip of 25 to 35 steps out of the home zone. The first one after a reset (the homing wiggle) does not count. Color = half steps / 2, modulo 4. The ROM does not read the color back. It adds 1 to its own byte 79F3H after two wiggles (routine A629H). So the model must count the wiggles. |
| Steps | `CE150_plotter`: one valid step of the 4-phase ring of PC0-PC3 (X) or PC4-PC7 (Y) |

## Tests

- `tb/tb_ce150_link.vhd`: checks of the packet bytes, the saturation, the flush on a pen change, the corners, the queue and the host bytes.
- `tb/tb_ce150_cmt.vhd`: 11 checks of the relays, the demodulator against the real `LH5810_core` (F = 63H, G = 17H), and the encoder through a second demodulator.
- `nano1500/tools/test_tape.py`: bytes to `.wav` and back, the packets, the play feed.
- `nano1500/tools/test_paper.py`: packets to `nano_paper`, the paths of the SVG and the PNG.
