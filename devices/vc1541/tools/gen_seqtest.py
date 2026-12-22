#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Prints a random test program for the sequencer: all operations, modes and branches."""
import random, sys

random.seed(int(sys.argv[1]))
R = random.randrange
o = ["start:"]
alu = "LD ADD ADC SUB SBC CMP AND OR XOR TST".split()
one = "PTQ XPQ LPM ROL ROR SHL SHR SWP SEC CLC TPA TQA PAX QAX".split()
for i in range(900):
    k = R(12)
    mem = random.choice([f"0x{R(256):02X}", f"(P+{R(256)})", f"(Q+{R(256)})", "(P)", "(Q)"])
    if k < 3:
        o.append(f" {random.choice(alu)} #{R(256)}")
    elif k < 5:
        o.append(f" {random.choice(alu)} {mem}")
    elif k < 7:
        o.append(f" {random.choice('ST ST ST STZ INC DEC'.split())} {mem}")
    elif k == 7:
        o.append(f" {random.choice(one)}")
    elif k == 8:
        o.append(random.choice([f" ADDP #{R(-128, 128)}", f" ADDQ #{R(-128, 128)}", f" PHA #{R(32)}", f" QHA #{R(32)}", f" LP #{R(8192)}"]))
    elif k == 9:
        o.append(f" {random.choice('LPD LQD SPD SQD'.split())} 0x{R(128) * 2:02X}")
    elif k == 10:
        o.append(random.choice([f" OUT #{R(16)}", f" IN #{R(16)}", f" CALL sub{R(3)}"]))
    else:
        o.append(f" {random.choice('BEQ BNE BCS BCC BMI BPL'.split())} l{i}\n XOR #{R(256)}\n INC 0x{R(256):02X}\nl{i}:")
o += [" CALL drop", " LD #0", "drop: SP0", " LP #table", " LWP", " JPP", "table: .word start", "sub0: ADD #3", " CALL sub1", " RET",
      "sub1: LP #msg", " LPM", " RET", 'sub2: BCS far', " ROL", " RET", 'msg: .text "Ab;"']
o += [" .word " + ",".join(["0"] * 16)] * 40 + ["far: ROR", " RET"]
print("\n".join(o))
