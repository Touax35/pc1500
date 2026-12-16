/* SPDX-License-Identifier: GPL-3.0-or-later */
/* Reference PC-1500 board around the Sail strict LH5801 model.
   The memory map follows the VHDL netlist devices/pc1500/sim/PC1500.vhd (not the Sail
   pc1500_bus.sail), so that a difference in the bus log points at the CPU
   models or at the board. Log: one line per bus access, "W|R me addr data". */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "lh5801_model.h"

static uint8_t rom[0x4000], uram[0x800], sram[0x400], disp[0x200], io[16];
static FILE *lg;
static unsigned long nacc, maxacc = 2000000, openbus, b40;

static int dispB(unsigned a) { /* B8..B1 = AD7 AD6 AD5 AD0 AD4 AD3 AD2 AD1 */
  return (((a>>7)&1)<<7)|(((a>>6)&1)<<6)|(((a>>5)&1)<<5)|((a&1)<<4)|(((a>>4)&1)<<3)|(((a>>3)&1)<<2)|(((a>>2)&1)<<1)|((a>>1)&1);
}
static uint64_t rd(uint64_t me, uint64_t addr) {
  unsigned a = addr & 0xFFFF; int v = 0xFF; me &= 1;
  if (!me) {
    if (a >= 0xC000) v = rom[a - 0xC000];
    else if (a >= 0x4000 && a < 0x4800) v = uram[a & 0x7FF];
    else if (a >= 0x7800 && a < 0x8000) v = sram[a & 0x3FF];
    else if (a >= 0x7000 && a < 0x7800) { v = disp[a & 0x1FF]; if (dispB(a & 0xFF) >= 40) b40++; }
    else openbus++;
  } else {
    if (a >= 0xF000) { v = io[a & 15]; if ((a & 15) == 0xA) v = 0x40 | (v & 0x0F); if ((a & 15) == 0xB) v &= 0x0F; }
    else openbus++;
  }
  if (lg && nacc++ < maxacc) fprintf(lg, "R %d %04X %02X\n", (int)me, a, v);
  return (uint64_t)v;
}
static void wr(uint64_t me, uint64_t addr, uint64_t byte) {
  unsigned a = addr & 0xFFFF; me &= 1;
  if (lg && nacc++ < maxacc) fprintf(lg, "W %d %04X %02X\n", (int)me, a, (int)byte);
  if (!me) {
    if (a >= 0x4000 && a < 0x4800) uram[a & 0x7FF] = byte;
    else if (a >= 0x7800 && a < 0x7C00) sram[a & 0x3FF] = byte;
    else if (a >= 0x7000 && a < 0x7800) { disp[a & 0x1FF] = byte; if (dispB(a & 0xFF) >= 40) b40++; }
  } else if (a >= 0xF000) io[a & 15] = byte;
}
static uint64_t in_port(uint64_t pa) { (void)pa; return 0xFF; }

int main(int argc, char **argv) {
  const char *romf = argv[1]; unsigned long maxsteps = argc > 3 ? strtoul(argv[3], 0, 0) : 100000;
  FILE *f = fopen(romf, "rb"); if (!f || fread(rom, 1, 0x4000, f) != 0x4000) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
  lg = fopen(argv[2], "w");
  lh5801_model_init();               /* writes the start image through no hook yet */
  lh5801_set_mem_hooks(rd, wr);
  lh5801_set_in_hook(in_port);
  unsigned vec = (rom[0x3FFE] << 8) | rom[0x3FFF];
  lh5801_reset((uint16_t)vec);
  nacc = 0;
  unsigned long steps = 0, cycles = 0; struct lh5801_regs r;
  while (steps < maxsteps && nacc < maxacc) {
    lh5801_get_regs(&r);
    int n = lh5801_step();
    if (n <= 0) { fprintf(stderr, "stop n=%d at P=%04X\n", n, r.pc); break; }
    steps++; cycles += n;
  }
  lh5801_get_regs(&r);
  fprintf(stderr, "steps %lu cycles %lu accesses %lu P=%04X openbus %lu dispB>=40 %lu\n", steps, cycles, nacc, r.pc, openbus, b40);
  fclose(lg); return 0;
}
