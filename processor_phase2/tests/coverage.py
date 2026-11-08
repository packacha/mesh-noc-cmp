"""Functional coverage of the test programs.

Executes every tests/t*/ program on the reference model and counts what
the executed instruction stream exercises: each function at each WW, the
PPP values, branch outcomes, data dependencies by distance and kind,
division by zero and illegal instructions.

    python tests/coverage.py            (run from the Phase 2 directory)
"""

import glob
import os
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cardinal import (Program, run, illegal, fields, FUNC, FUNC_NAME, ONE_SRC,
                      OP_RTYPE, OP_VLD, OP_VSD, OP_VBEZ, OP_VBNEZ)

HERE = os.path.dirname(os.path.abspath(__file__))


def load(d):
    p = Program(os.path.basename(d))
    for line in open(os.path.join(d, "imem.fill")):
        text = line.split("//")[0].strip()
        if text:
            p.emit(int(text, 16))
    data = [int(l, 16) for l in open(os.path.join(d, "dmem.fill")) if l.strip()]
    p.dmem = (data + [0] * 256)[:256]
    return p


def kind(word):
    op = word >> 26
    if op == OP_VLD:
        return "load"
    if op == OP_VSD:
        return "store"
    if op in (OP_VBEZ, OP_VBNEZ):
        return "branch"
    if op == OP_RTYPE and not illegal(word):
        return "alu"
    return "nop"


def reads(word):
    """Registers an instruction reads."""
    op = word >> 26
    rd, ra, rb = (word >> 21) & 31, (word >> 16) & 31, word & 0xFFFF
    rb = (word >> 11) & 31
    k = kind(word)
    if k in ("store", "branch"):
        return {rd}
    if k == "alu":
        return {ra} if FUNC_NAME[word & 0x3F] in ONE_SRC else {ra, rb}
    return set()


def writes(word):
    k = kind(word)
    rd = (word >> 21) & 31
    return rd if k in ("alu", "load") else None


def main():
    func_ww = Counter()
    ppp = Counter()
    branch = Counter()
    dep = Counter()
    misc = Counter()
    pending = {}

    for d in sorted(glob.glob(os.path.join(HERE, "t*/"))):
        p = load(d.rstrip("/\\"))
        window = []           # recent pipeline slots: (write reg, kind, partial)
        last = {"pc": None, "word": None, "regs": None}

        def trace(pc, word, regs):
            # a taken branch flushes one slot behind it
            if last["word"] is not None and kind(last["word"]) == "branch" and pc != last["pc"] + 4:
                window.append((None, "bubble", False))
                branch[("taken", last["word"] >> 26)] += 1
            elif last["word"] is not None and kind(last["word"]) == "branch":
                branch[("not taken", last["word"] >> 26)] += 1
            k = kind(word)
            for r in reads(word):
                for dist in (1, 2, 3):
                    if len(window) >= dist:
                        w, pk, partial = window[-dist]
                        if w == r and r != 0:
                            dep[(dist, pk, k)] += 1
                            if partial:
                                dep[(dist, "partial " + pk, k)] += 1
                            break
            if k == "alu":
                f = FUNC_NAME[word & 0x3F]
                ww = (word >> 6) & 3
                func_ww[(f, ww)] += 1
                ppp[(word >> 8) & 7] += 1
                if f in ("vdiv", "vmod"):
                    width = 8 << ww
                    misc["zero divisor subfields"] += sum(
                        1 for x in fields(regs[(word >> 11) & 31], width) if x == 0)
                if (word >> 21) & 31 == 0:
                    misc["ALU writes to r0"] += 1
            if k == "load" and (word >> 21) & 31 == 0:
                misc["loads into r0"] += 1
            if k == "nop" and word != 0xF0000000:
                misc["illegal instructions"] += 1
            w = writes(word)
            window.append((w, k, k == "alu" and (word >> 8) & 7 != 0))
            last.update(pc=pc, word=word, regs=regs)

        run(p, trace=trace)
        # a branch as the last executed instruction is not counted

    names = list(FUNC)
    print("Executed R-type instructions per WW")
    print(f"{'':8s} {'b':>5s} {'h':>5s} {'w':>5s} {'d':>5s}")
    for n in names:
        row = [func_ww[(n, ww)] for ww in range(4)]
        print(f"{n:8s} " + " ".join(f"{c:5d}" for c in row))
    print("\nPPP values:", {"audeo"[k]: v for k, v in sorted(ppp.items())})
    print("\nBranches:")
    for (o, op), c in sorted(branch.items()):
        print(f"  {'vbez' if op == OP_VBEZ else 'vbnez':6s} {o:10s} {c}")
    print("\nRead-after-write dependencies (distance in pipeline slots):")
    for (dist, pk, ck), c in sorted(dep.items()):
        print(f"  distance {dist}: {pk:14s} -> {ck:7s} {c}")
    print()
    for k, v in misc.items():
        print(f"{k}: {v}")


if __name__ == "__main__":
    main()
