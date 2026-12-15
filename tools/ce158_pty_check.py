#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""ce158_pty_check.py -- the host end of the simulated CE-158 cable, for a test.

Opens the pseudo-terminal of a CE158=1 tools/pc1500_sdl.sh run, waits until
the PC-1500 has sent EXPECT, then sends REPLY. Run it next to the simulation,
with PC1500_TYPE typing for example
  {ON}{DEL}NEW{ENTER}SETCOM 1200,8,N,1{ENTER}OUTSTAT 0{ENTER}TERMINAL{ENTER}
  {WAIT 1500}{F4}{WAIT 300}HI
so TERMINAL mode sends "HI" and shows the reply on the LCD (LCD_VIEW_TEXT).

  tools/ce158_pty_check.py [--link build/pc1500_sdl/ce158.tty]
                           [--expect HI] [--reply OK] [--timeout 1800]

Exit status 0 when EXPECT arrived (and the reply was sent), 1 on timeout.
The simulation is about 150 times slower than a PC-1500: 1200 baud gives a
few characters a minute of wall-clock time. Needs no pyserial.
"""

import argparse
import os
import sys
import termios
import time
import tty


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--link", default="build/pc1500_sdl/ce158.tty")
    ap.add_argument("--expect", default="HI")
    ap.add_argument("--reply", default="OK")
    ap.add_argument("--timeout", type=float, default=1800.0, help="seconds of wall-clock time")
    a = ap.parse_args()

    end = time.time() + a.timeout
    while not os.path.exists(a.link):
        if time.time() > end:
            print(f"ce158_pty_check: {a.link} did not appear", file=sys.stderr)
            return 1
        time.sleep(0.5)
    fd = os.open(a.link, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    tty.setraw(fd)
    print(f"ce158_pty_check: opened {os.path.realpath(a.link)}; waiting for {a.expect!r}",
          file=sys.stderr)

    got = b""
    want = a.expect.encode()
    while want not in got:
        if time.time() > end:
            print(f"ce158_pty_check: timeout; received {got!r}", file=sys.stderr)
            return 1
        try:
            b = os.read(fd, 256)
        except BlockingIOError:
            b = b""
        if b:
            got += b
            print(f"ce158_pty_check: {time.strftime('%H:%M:%S')} received {b!r}", file=sys.stderr)
        else:
            time.sleep(0.2)
    print(f"ce158_pty_check: got {a.expect!r}; sending {a.reply!r}", file=sys.stderr)
    os.write(fd, a.reply.encode())
    termios.tcdrain(fd)
    # Keep the terminal side open while the characters go out, so they are
    # not lost when this program closes it.
    time.sleep(5.0)
    os.close(fd)
    print("ce158_pty_check: PASS", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
