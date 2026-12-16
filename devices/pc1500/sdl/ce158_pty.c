/*
SPDX-License-Identifier: GPL-3.0-or-later

The far end of the CE-158 RS-232 cable: a pseudo-terminal on the host.
GHDL calls it through VHPIDIRECT from devices/ce158/host/RS232_PTY.vhd.

The simulation opens a pseudo-terminal and prints the name of its
terminal side, for example /dev/ttys012. A host program (screen, minicom,
lhconf/tools/ce158link.py --port ...) opens that name as if it were a
serial port. The VHDL side sends each character of the CE-158 to it, and
takes the characters the host program writes.

There is no baud rate on a pseudo-terminal: the VHDL side times the bits
in simulated time. The simulation is about 100 times slower than a real
PC-1500, so 1200 baud gives about 12 characters per second of wall-clock
time.

The simulation keeps the terminal side open itself. So the pseudo-terminal
stays valid while no host program has it open, and a host program can
close it and open it again.

Environment:
  CE158_PTY_LINK  file name: make a symbolic link to the terminal side
                  (tools/pc1500_sdl.sh sets build/pc1500_sdl/ce158.tty)
  CE158_PTY_LOG   set: print each character, both ways, on stderr
*/

#define _DARWIN_C_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <unistd.h>

static int master = -1, slave = -1;
static int opened;               /* 1: open, -1: failed, 0: not tried */
static int dropped;
static int logging;

static void log_char(const char *dir, int c)
{
    if (c >= 0x20 && c < 0x7f)
        fprintf(stderr, "CE158_PTY %s %02X '%c'\n", dir, c, c);
    else
        fprintf(stderr, "CE158_PTY %s %02X\n", dir, c);
}

/* Open the pseudo-terminal once. Returns 0 when it is open, -1 if not. */
int ce158_pty_open(void)
{
    if (opened)
        return opened > 0 ? 0 : -1;
    opened = -1;
    logging = getenv("CE158_PTY_LOG") != NULL;

    master = posix_openpt(O_RDWR | O_NOCTTY);
    if (master < 0 || grantpt(master) < 0 || unlockpt(master) < 0) {
        perror("CE158_PTY: posix_openpt");
        return -1;
    }
    const char *name = ptsname(master);
    if (!name) {
        perror("CE158_PTY: ptsname");
        return -1;
    }
    slave = open(name, O_RDWR | O_NOCTTY);
    if (slave < 0) {
        perror("CE158_PTY: open terminal side");
        return -1;
    }
    struct termios t;
    if (tcgetattr(slave, &t) == 0) {
        cfmakeraw(&t);
        tcsetattr(slave, TCSANOW, &t);
    }
    fcntl(master, F_SETFL, fcntl(master, F_GETFL) | O_NONBLOCK);

    const char *link = getenv("CE158_PTY_LINK");
    if (link && *link) {
        unlink(link);
        if (symlink(name, link) < 0)
            fprintf(stderr, "CE158_PTY: cannot make the link %s: %s\n", link, strerror(errno));
    }
    if (link && *link)
        fprintf(stderr, "CE-158 serial port: %s  (link: %s)\n", name, link);
    else
        fprintf(stderr, "CE-158 serial port: %s\n", name);
    fflush(stderr);
    opened = 1;
    return 0;
}

/* A character from the host program, or -1 if there is none. */
int ce158_pty_getc(void)
{
    unsigned char c;
    if (opened <= 0)
        return -1;
    ssize_t n = read(master, &c, 1);
    if (n != 1)
        return -1;
    if (logging)
        log_char("host->PC", c);
    return c;
}

/* Send a character to the host program. Returns 0, or -1 if it was lost
   (nobody reads the terminal side and its buffer is full). */
int ce158_pty_putc(int32_t c)
{
    unsigned char b = (unsigned char)c;
    if (opened <= 0)
        return -1;
    if (logging)
        log_char("PC->host", b);
    if (write(master, &b, 1) == 1)
        return 0;
    if (dropped++ == 0)
        fprintf(stderr, "CE158_PTY: the host does not read; characters are lost\n");
    return -1;
}
