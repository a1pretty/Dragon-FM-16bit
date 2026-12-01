#!/usr/bin/env python3
"""Rewrite out-of-range short conditional jumps (the 286 has no near Jcc).
Run repeatedly by the build until NASM reports no 'short jump' errors."""
import re, subprocess, sys, os
INV = {"je":"jne","jne":"je","jz":"jnz","jnz":"jz","jb":"jae","jae":"jb","jnb":"jb",
       "jc":"jnc","jnc":"jc","ja":"jbe","jbe":"ja","jl":"jge","jge":"jl","jg":"jle",
       "jle":"jg","js":"jns","jns":"js","jo":"jno","jno":"jo","jnae":"jae","jna":"ja"}
src = sys.argv[1]
os.chdir(os.path.dirname(os.path.abspath(src)))
n = 0
for it in range(200):
    r = subprocess.run(["nasm","-f","bin","-o","/dev/null",os.path.basename(src)],capture_output=True,text=True)
    errs = re.findall(r"^(\S+?):(\d+): error: short jump is out of range", r.stderr, re.M)
    if not errs:
        other = [l for l in r.stderr.splitlines() if "error" in l]
        print(f"fixed {n} jumps", *other[:20], sep="\n")
        break
    byfile = {}
    for f, ln in errs:
        byfile.setdefault(f, set()).add(int(ln))
    for f, lines in byfile.items():
        L = open(f).read().split("\n")
        for ln in sorted(lines, reverse=True):
            line = L[ln-1]
            m = re.match(r"^(\s*(?:[.\w]+:)?\s*)(j\w+)\s+([.\w]+)\s*(;.*)?$", line)
            if not m:
                print("cannot fix", f, ln, line); sys.exit(1)
            pre, op, tgt = m.group(1), m.group(2).lower(), m.group(3)
            n += 1
            lab = f".fx{n}"
            if op == "jcxz":
                new = [f"{pre}jcxz {lab}t", f"    jmp short {lab}s", f"{lab}t: jmp {tgt}", f"{lab}s:"]
            else:
                new = [f"{pre}{INV[op]} {lab}s", f"    jmp {tgt}", f"{lab}s:"]
            L[ln-1:ln] = new
        open(f, "w").write("\n".join(L))
