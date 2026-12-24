# SPDX-License-Identifier: GPL-3.0-or-later
# Compares the visible bus accesses of the Sail model and of the VHDL board (see run.sh).
import sys
def load(p):
    L=[l.split() for l in open(p)]
    i=next(k for k,x in enumerate(L) if x[2]=="E000"); L=L[i:]
    out=[]
    for x in L:
        d="FF" if x[3] in ("??","<ZZZZZZZZ>") else x[3]
        if x[0]=="W" and x[1]=="0" and 0x7C00<=int(x[2],16)<0x8000: d="--"   # read-only TC5514 half: contention, no effect
        out.append([x[0],x[1],x[2],d])
    return out
def vis(L):  # writes, and reads that are not ROM fetches (ME1, or ME0 below C000)
    return [x for x in L if x[0]=="W" or x[1]=="1" or int(x[2],16)<0xC000]
a=vis(load(sys.argv[1])); b=vis(load(sys.argv[2]))
n=min(len(a),len(b)); print("visible accesses: sail",len(a),"vhdl",len(b))
for i in range(n):
    if a[i]!=b[i]:
        print("first difference at visible access",i)
        for k in range(max(0,i-10),min(n,i+10)): print(k," ".join(a[k]).ljust(14),"|"," ".join(b[k]), "<<" if a[k]!=b[k] else "")
        break
else: print("identical for",n,"visible accesses")
