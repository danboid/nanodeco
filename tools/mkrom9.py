#!/usr/bin/env python3
"""Split the 8051 microcode index (gen/jt8051_pidx.hex, 4096x8) into the two
2048x9 hex files used by gen/jt8051_dict.vh.  Usage: mkrom9.py pidx.hex outdir"""
import sys, os
pidxf, out = sys.argv[1:3]
def readb(f): return [int(l.strip(),2) for l in open(f) if l.strip()]
def readh(f): return [int(l.strip(),16) for l in open(f) if l.strip()]
def write(name, regions, rsize):
    mem = [0]*2048
    for r, words in enumerate(regions):
        for i, w in enumerate(words): mem[r*rsize+i] = w & 0x1ff
    open(os.path.join(out, name), 'w').write(''.join('%03x\n' % w for w in mem))
def sl(words, k): return [(w >> (9*k)) & 0x1ff for w in words]
p = readh(pidxf)                             # 4096 x 8
write('pidx9_0.hex', [p[:2048]], 2048)
write('pidx9_1.hex', [p[2048:]], 2048)
