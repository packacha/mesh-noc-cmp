"""Generate the Phase 2 test programs.

Each test is written to tests/<name>/ as imem.fill (with mnemonic
comments), dmem.fill and expected_dmem.dump (from the reference model in
cardinal.py). tests/regress.list lists every test for tb_regress.v.

    python tests/gen_tests.py            (run from the Phase 2 directory)
"""

import os
import random
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cardinal import (Program, run, dump_text, rtype, mtype, illegal,
                      FUNC, OP_RTYPE, VNOP_WORD)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
M64 = 2**64 - 1

WWS = "bhwd"
PPPS = "audeo"


# ---------------------------------------------------------------------------
# Hazard-free functional test program
# ---------------------------------------------------------------------------
class FuncTest(Program):
    """Operands are loaded into r1..r9 at the start. Every checked
    instruction writes a rotating destination (r10..r31) that is stored to
    the next output address three instructions later, so no instruction
    depends on one of the three before it: these tests check each
    operation by itself, independent of forwarding."""

    OP_BASE = 128              # operands live above the dumped range

    def __init__(self, name, operands):
        super().__init__(name)
        assert len(operands) <= 9
        self.out = 0
        self.count = 0
        self.pending = []
        for i, v in enumerate(operands):
            self.data(self.OP_BASE + i, v)
            self.vld(i + 1, self.OP_BASE + i)
        self.vnop(3)

    def check(self, name, ra, rb=0, ww="d", ppp="a", word=None, note=""):
        rd = 10 + self.count % 22
        self.count += 1
        if word is None:
            self.r(name, rd, ra, rb, ww, ppp, note)
        else:                                   # raw encoding, rD patched in
            self.raw((word & ~(31 << 21)) | (rd << 21), note)
        self.pending.append(rd)
        if len(self.pending) > 2:
            self._store()

    def _store(self):
        rd = self.pending.pop(0)
        assert self.out < 128, f"{self.name}: too many results"
        self.vsd(rd, self.out)
        self.out += 1

    def end(self):
        self.vnop(2)
        while self.pending:
            self._store()
        super().end()


def rand64(rng):
    return rng.getrandbits(64)


# ---------------------------------------------------------------------------
# Directed functional tests
# ---------------------------------------------------------------------------
def t01_logic():
    rng = random.Random(1)
    ops = [0x0123456789ABCDEF, 0xFEDCBA9876543210, 0x80FF7F01FF018000,
           rand64(rng), rand64(rng), 0xFFFFFFFFFFFFFFFF, 0x00FF00FF0F0F3355]
    p = FuncTest("t01_logic", ops)
    for (a, b) in [(1, 2), (3, 4), (5, 6)]:
        for name in ("vand", "vor", "vxor", "vnot", "vmov"):
            for ww in WWS:                      # WW must not change the result
                p.check(name, a, b, ww)
    for name in ("vand", "vor", "vxor", "vnot", "vmov"):
        for i, ppp in enumerate("udeo"):        # partial write-back
            p.check(name, 4, 7, WWS[i], ppp)
    p.end()
    return p


def t02_addsub():
    rng = random.Random(2)
    ops = [0xFFFFFFFFFFFFFFFF, 0x0000000000000001, 0x0101010101010101,
           0x80FF7F01FF018000, 0x0123456789ABCDEF, 0x7FFF80007FFFFFFF,
           0x00FF00FFFFFF0000, rand64(rng), rand64(rng)]
    p = FuncTest("t02_addsub", ops)
    pairs = [(1, 2), (1, 3), (4, 5), (6, 7), (2, 1), (8, 9), (7, 6), (9, 4)]
    for name in ("vadd", "vsub"):
        for a, b in pairs:
            for ww in WWS:
                p.check(name, a, b, ww)
    for name in ("vadd", "vsub"):
        for i, ppp in enumerate("udeo"):
            p.check(name, 8, 9, WWS[i], ppp)
    p.end()
    return p


def t03_mul():
    rng = random.Random(3)
    ops = [0xFFFFFFFFFFFFFFFF, 0x0123456789ABCDEF, 0xFEDCBA9876543210,
           0x80FF7F01FF018000, 0x0002000300040005, 0x0000000100000000,
           rand64(rng), rand64(rng), rand64(rng)]
    p = FuncTest("t03_mul", ops)
    pairs = [(1, 1), (2, 3), (4, 2), (5, 6), (7, 8), (9, 7), (3, 1)]
    for name in ("vmuleu", "vmulou"):
        for a, b in pairs:
            for ww in "bhw":
                p.check(name, a, b, ww)
    for name in ("vmuleu", "vmulou"):
        for i, ppp in enumerate("udeo"):
            p.check(name, 7, 8, "bhwb"[i], ppp)
        # WW = 11 is undefined for multiply: executes as VNOP, rD unchanged
        p.check(name, 2, 3, "d", note="WW=11 -> nop")
    p.end()
    return p


def t04_shift():
    rng = random.Random(4)
    ops = [0x0123456789ABCDEF, 0x80FF7F01FF018000, 0xF0E1D2C3B4A59687,
           0x0001020304050607,            # amounts 0..7 in every byte
           0x00000001000F0008,            # 16-bit amounts 0,1,15,8
           0x0000001F00000010,            # 32-bit amounts 31,16
           0xFFFFFFFFFFFFFFC1,            # high bits set: low bits select
           0x000000000000003F,            # 64-bit amount 63
           rand64(rng)]
    p = FuncTest("t04_shift", ops)
    amounts = {"b": 4, "h": 5, "w": 6, "d": 8}   # directed amount per width
    for name in ("vsll", "vsrl", "vsra"):
        for a in (1, 2, 3):
            for ww in WWS:
                p.check(name, a, amounts[ww], ww)
                p.check(name, a, 7, ww)            # only the low bits count
        for ww in WWS:
            p.check(name, 3, 9, ww)
        for i, ppp in enumerate("udeo"):
            p.check(name, 2, 9, WWS[i], ppp)
    p.end()
    return p


def t05_rtth():
    rng = random.Random(5)
    ops = [0x0123456789ABCDEF, 0x80FF7F01FF018000, 0x98F00F1234567800,
           rand64(rng), rand64(rng)]
    p = FuncTest("t05_rtth", ops)
    for a in range(1, 6):
        for ww in WWS:
            p.check("vrtth", a, 0, ww)
    for i, ppp in enumerate("udeo"):
        p.check("vrtth", 1, 0, WWS[i], ppp)
    # rB field is specified as 00000: a non-zero value is ignored
    p.check("vrtth", 2, 0, "h", word=rtype("vrtth", 0, 2, 7, "h"), note="rB field = 7 (ignored)")
    p.end()
    return p


def t06_divmod():
    rng = random.Random(6)
    ops = [0x80FF7F0100FF8001,            # README example dividend
           0x0000000300000000,            # README example divisor
           0xFFFFFFFFFFFFFFFF,
           0x0000000000000000,
           0x0101010101010101,            # divide by 1
           0x0700FF0110000203,            # mixed zero / non-zero subfields
           0x0123456789ABCDEF,
           rand64(rng),
           rng.getrandbits(64) & 0x00FF0FFF00000FFF]
    p = FuncTest("t06_divmod", ops)
    for name in ("vdiv", "vmod"):
        for ww in WWS:                    # the README table, row by row
            p.check(name, 1, 2, ww)
    pairs = [(3, 5), (7, 6), (8, 9), (9, 8), (4, 3), (4, 4), (3, 3), (7, 5), (6, 1), (8, 7)]
    for name in ("vdiv", "vmod"):
        for a, b in pairs:
            for ww in WWS:
                p.check(name, a, b, ww)
    for name in ("vdiv", "vmod"):
        for i, ppp in enumerate("udeo"):
            p.check(name, 1, 2, WWS[i], ppp)
    p.end()
    return p


def t07_square():
    rng = random.Random(7)
    ops = [0xFFFFFFFFFFFFFFFF, 0x0123456789ABCDEF, 0x80FF7F01FF018000,
           0x0000000000000000, 0x0001000400090010,
           0x0910192431405164,            # byte perfect squares
           0x00000000FFFE0001,            # (0xFFFF)^2
           rand64(rng), rand64(rng)]
    p = FuncTest("t07_square", ops)
    for name in ("vsqeu", "vsqou"):
        for a in (1, 2, 3, 6, 8, 9):
            for ww in "bhw":
                p.check(name, a, 0, ww)
        for i, ppp in enumerate("udeo"):
            p.check(name, 8, 0, "bhwb"[i], ppp)
        p.check(name, 2, 0, "d", note="WW=11 -> nop")
    for a in range(1, 10):
        for ww in WWS:
            p.check("vsqrt", a, 0, ww)
    for i, ppp in enumerate("udeo"):
        p.check("vsqrt", 8, 0, WWS[i], ppp)
    p.end()
    return p


def t08_ldst():
    """Loads and stores: full address range, register 0, overwrite."""
    rng = random.Random(8)
    p = Program("t08_ldst")
    vals = [rand64(rng) for _ in range(32)]
    for i, v in enumerate(vals):
        p.data(224 + i, v)
    p.data(255, 0xA5A5A5A5DEADBEEF)
    p.data(127, 0x1111111111111111)            # overwritten below
    for r in range(1, 32):
        p.vld(r, 224 + r)
    p.vld(0, 224, note="load into r0: no effect")
    p.vnop(2)
    for r in range(0, 32):
        p.vsd(r, r, note="r0 stores zero" if r == 0 else "")
    p.vld(5, 255, note="highest address")
    p.vnop(3)
    p.vsd(5, 127, note="overwrite location 127")
    p.vld(6, 127)
    p.vnop(3)
    p.vsd(6, 40, note="load back what was just stored")
    # stores to the same location: the last one wins
    p.vsd(1, 41)
    p.vsd(2, 41)
    p.vsd(3, 41)
    # non-zero bits [11:15] in M-type instructions are ignored
    p.raw(mtype(0x20, 7, 230) | (9 << 16), note="vld with ra field = 9")
    p.vnop(3)
    p.raw(mtype(0x21, 7, 42) | (31 << 16), note="vsd with ra field = 31")
    p.end()
    return p


# ---------------------------------------------------------------------------
# Data hazards (forwarding)
# ---------------------------------------------------------------------------
def t09_hazard():
    p = Program("t09_hazard")
    base = [0x0123456789ABCDEF, 0x1111111111111111, 0x0F0F0F0F0F0F0F0F,
            0x8000000000000001, 0x00000000FFFFFFFF, 0x0000000300000005]
    for i, v in enumerate(base):
        p.data(200 + i, v)
    out = iter(range(128))

    p.vld(1, 200)
    p.vld(2, 201, note="load-use below")
    p.r("vadd", 3, 1, 2, "b", note="RAW distance 2 (r1) and 1 (r2, load data)")
    p.r("vadd", 4, 3, 3, "h", note="both operands from the previous result")
    p.r("vxor", 5, 4, 3, "d", note="rA distance 1, rB distance 2")
    p.r("vsub", 6, 5, 4, "w", note="rA dist 1, rB dist 2")
    p.r("vor", 7, 3, 6, "d", note="rA dist 4, rB dist 1")
    p.vsd(7, next(out), note="store data forwarded (distance 1)")
    p.vsd(6, next(out), note="distance 3")
    p.vsd(5, next(out))
    p.vsd(4, next(out))
    p.vsd(3, next(out))

    # load -> store of the same register, back to back
    p.vld(8, 202)
    p.vsd(8, next(out), note="load -> store, distance 1")
    p.vld(9, 203)
    p.vnop()
    p.vsd(9, next(out), note="load -> store, distance 2")

    # load-use on rB and on both operands of SFU operations
    p.vld(10, 205)
    p.r("vdiv", 11, 1, 10, "w", note="load-use into the divider")
    p.r("vmod", 12, 11, 10, "h", note="divider result used at once")
    p.r("vsqrt", 13, 12, 0, "b")
    p.r("vmuleu", 14, 13, 11, "b")
    p.vsd(14, next(out))
    p.vsd(13, next(out))
    p.vsd(12, next(out))
    p.vsd(11, next(out))

    # write-after-write: the newest value must win
    p.r("vadd", 15, 1, 1, "d")
    p.r("vsub", 15, 1, 2, "d")
    p.r("vmov", 16, 15, 0, "d", note="reads the second write")
    p.vsd(16, next(out))
    p.r("vadd", 15, 1, 1, "d")
    p.r("vsub", 15, 1, 2, "d")
    p.vnop()
    p.r("vmov", 16, 15, 0, "d", note="WAW, distance 2 / 3")
    p.vsd(16, next(out))

    # partial (PPP) writes: consumers must see the merged value
    p.vld(17, 200)
    p.r("vnot", 17, 2, 0, "d", "u", note="r17 bytes 0-3 (distance 1 after load)")
    p.r("vmov", 18, 17, 0, "d", note="merged value, distance 1")
    p.vsd(18, next(out))
    p.vld(19, 200)
    p.r("vnot", 19, 2, 0, "d", "e", note="r19 even bytes")
    p.r("vxor", 19, 3, 3, "d", "d", note="r19 lower 32 bits := 0")
    p.r("vadd", 19, 2, 2, "b", "o", note="r19 odd bytes")
    p.r("vmov", 20, 19, 0, "d", note="merge of three partial writes + load")
    p.vsd(20, next(out))
    p.vsd(19, next(out), note="store of a partially written register")
    # partial write -> partial write -> store, no gap
    p.vld(21, 201)
    p.r("vnot", 21, 1, 0, "d", "o")
    p.r("vmov", 21, 4, 0, "d", "d")
    p.vsd(21, next(out), note="store data merged from WB and EX")
    p.r("vnot", 21, 2, 0, "d", "e")
    p.r("vadd", 27, 1, 1, "b")
    p.vsd(21, next(out), note="partial write -> store, distance 2")
    # partial write at distance 2 and 1 from different producers
    p.r("vmov", 22, 1, 0, "d", "a")
    p.r("vmov", 22, 2, 0, "d", "u")
    p.r("vmov", 22, 3, 0, "d", "e")
    p.r("vadd", 23, 22, 22, "b", note="r22: full write d3, upper d2, even d1")
    p.vsd(23, next(out))

    # register 0 is never written, even when forwarding is possible
    p.r("vnot", 0, 1, 0, "d", note="write r0: ignored")
    p.r("vmov", 24, 0, 0, "d", note="must read 0")
    p.vld(0, 200, note="load r0: ignored")
    p.r("vor", 25, 0, 2, "d", note="must read r2")
    p.vsd(24, next(out))
    p.vsd(25, next(out))
    p.vsd(0, next(out), note="stores 0")

    # a chain through every ALU operation, each using the previous result
    p.vld(26, 200)
    chain = [("vadd", "b"), ("vsll", "h"), ("vsrl", "w"), ("vsra", "b"),
             ("vrtth", "h"), ("vmulou", "b"), ("vsqeu", "h"), ("vsub", "d"),
             ("vdiv", "b"), ("vmod", "h"), ("vsqrt", "w"), ("vxor", "d"),
             ("vand", "d"), ("vor", "d"), ("vmov", "d"), ("vmuleu", "w")]
    for name, ww in chain:
        p.r(name, 26, 26, 1, ww)
        p.vsd(26, next(out))
    p.end()
    return p


# ---------------------------------------------------------------------------
# Branches
# ---------------------------------------------------------------------------
def t10_branch():
    p = Program("t10_branch")
    p.data(200, 0)
    p.data(201, 0x0000000000000001)
    p.data(202, 0x0000000000000005)       # loop count
    p.data(203, 0x00000000000000FF)
    p.data(204, 0xDEAD0000DEAD0000)
    out = iter(range(128))

    p.vld(1, 201)                          # r1 = 1
    p.vld(2, 202)                          # r2 = 5
    p.vld(3, 204)                          # r3 = marker value
    p.vnop(3)

    # --- not taken: both fall-through instructions execute
    p.vbez(1, "bad", note="not taken (r1 != 0)")
    p.vsd(1, next(out), note="executes")
    p.vbnez(0, "bad", note="r0 is zero: never taken")
    p.vsd(2, next(out), note="executes")

    # --- taken: the instruction behind the branch is flushed
    o = next(out)
    p.vbez(0, "t1", note="r0 == 0: taken")
    p.vsd(3, o, note="FLUSHED: must not store")
    p.label("t1")
    p.vbnez(1, "t2", note="taken")
    p.r("vmov", 4, 3, 0, "d", note="FLUSHED: must not write r4")
    p.label("t2")
    p.vsd(4, next(out), note="r4 still 0")

    # --- branch on a register written just before (stall), distance 1..3
    p.r("vsub", 5, 1, 1, "d", note="r5 = 0")
    p.vbez(5, "t3", note="distance 1: waits for r5")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t3")
    p.r("vadd", 6, 1, 1, "d", note="r6 = 2")
    p.vnop()
    p.vbnez(6, "t4", note="distance 2")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t4")
    p.r("vsub", 7, 1, 1, "d")
    p.vnop(2)
    p.vbnez(7, "bad", note="distance 3, not taken")
    p.vsd(1, next(out), note="executes")

    # --- branch on loaded data (load-use)
    p.vld(8, 200, note="r8 = 0")
    p.vbez(8, "t5", note="load-use, taken")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t5")
    p.vld(9, 203)
    p.vnop()
    p.vbez(9, "bad", note="load distance 2, not taken")
    p.vsd(9, next(out), note="executes")

    # --- branch on a partially written register
    p.vld(10, 201, note="r10 = 1 (only byte 7 non-zero)")
    p.r("vxor", 10, 3, 3, "d", "u", note="clears bytes 0-3 only; r10 stays 1")
    p.vbez(10, "bad", note="merged value non-zero: not taken")
    p.r("vxor", 10, 3, 3, "d", "o", note="clears odd bytes: r10 = 0")
    p.vbez(10, "t6", note="merged value zero: taken")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t6")
    p.vsd(10, next(out))

    # --- back-to-back branches, branch to a branch
    p.vbez(1, "bad", note="not taken")
    p.vbnez(1, "t7", note="taken, directly after another branch")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t7")
    p.vbnez(2, "t8", note="branch target is a branch")
    p.vsd(3, next(out), note="FLUSHED")
    p.label("t8")

    # --- counted loop (backward branch)
    p.r("vxor", 11, 11, 11, "d", note="r11 = 0 (sum)")
    p.label("loop")
    p.r("vadd", 11, 11, 2, "d", note="sum += counter")
    p.r("vsub", 2, 2, 1, "d", note="counter -= 1")
    p.vbnez(2, "loop", note="loop 5 times, branch right after the update")
    p.vsd(11, next(out), note="5+4+3+2+1 = 15")
    p.vsd(2, next(out))

    p.vbez(0, "done", note="skip the error block")
    p.label("bad")
    p.vsd(3, 127, note="reached only on a wrong branch")
    p.label("done")
    p.end()
    return p


# ---------------------------------------------------------------------------
# Illegal instructions
# ---------------------------------------------------------------------------
def t11_illegal():
    rng = random.Random(11)
    ops = [0x0123456789ABCDEF, 0xFEDCBA9876543210, 0x80FF7F01FF018000]
    p = FuncTest("t11_illegal", ops)
    # Each check writes the destination with a legal result first (the
    # FuncTest rotation gives a fresh rD), so a NOP leaves that value.
    illegal_words = [
        (0x00 << 26) | 0x1234,                  # opcode 000000 (not the end word)
        (0x01 << 26) | (5 << 16),
        (0x3F << 26) | 0x3FFFFFF,
        (0x24 << 26) | 0x11,                    # 100100
        (0x2B << 26),                           # 101011
        (0x3D << 26),                           # 111101
        (0x3C << 26) | 0x3FFFFFF,               # VNOP opcode, non-zero fields
        rtype("vadd", 0, 1, 2) & ~0x3F,         # function 000000
        (rtype("vadd", 0, 1, 2) & ~0x3F) | 0x13,
        (rtype("vadd", 0, 1, 2) & ~0x3F) | 0x3F,
        rtype("vmuleu", 0, 1, 2, "d"),          # WW = 11 multiply / square
        rtype("vmulou", 0, 1, 2, "d"),
        rtype("vsqeu", 0, 1, 0, "d"),
        rtype("vsqou", 0, 1, 0, "d"),
        rtype("vadd", 0, 1, 2) | (5 << 8),      # reserved PPP values
        rtype("vadd", 0, 1, 2) | (6 << 8),
        rtype("vadd", 0, 1, 2) | (7 << 8),
    ]
    for w in illegal_words:
        assert w != 0     # (the VNOP opcode with non-zero fields is a NOP anyway)
    for w in illegal_words:
        # first a legal write so the destination holds a known value ...
        p.check("vadd", 1, 2, "b")
        # ... then the illegal word aimed at the same register
        rd = 10 + (p.count - 1) % 22
        p.raw((w & ~(31 << 21)) | (rd << 21), note="illegal -> nop")
    # non-zero "00000" fields of single-source instructions are ignored
    for name in ("vnot", "vmov", "vsqrt", "vsqeu", "vsqou"):
        p.check(name, 3, 0, "b", word=rtype(name, 0, 3, 31, "b"), note="rB field = 31 (ignored)")
    p.end()
    return p


# ---------------------------------------------------------------------------
# Constrained-random programs
# ---------------------------------------------------------------------------
def special64(rng):
    k = rng.randrange(10)
    if k == 0:
        return 0
    if k == 1:
        return M64
    if k == 2:                 # zero subfields
        v = rand64(rng)
        for byte in range(8):
            if rng.random() < 0.4:
                v &= ~(0xFF << (8 * byte))
        return v & M64
    if k == 3:                 # small values
        return rng.getrandbits(rng.choice((4, 8, 12)))
    return rand64(rng)


def t_random(seed):
    rng = random.Random(1000 + seed)
    p = Program(f"t{20 + seed}_random")
    for a in range(256):
        p.data(a, special64(rng))
    p.data(250, 3)             # loop counter start
    p.data(251, 1)

    funcs = list(FUNC)
    n_body = 150
    loop_at = rng.randrange(20, n_body - 30) if seed % 2 == 0 else None

    # every register starts with a value (r12, r13 stay 0 until written)
    for r in range(1, 12):
        p.vld(r, rng.randrange(128, 250))

    body_start = len(p.words)
    # Build the body as a list of instruction descriptions first so that
    # forward branch targets can be chosen among later positions.
    body = []
    i = 0
    while i < n_body:
        if loop_at is not None and i == loop_at:
            body.append(("loop_init",))
            inner = rng.randint(3, 6)
            body.append(("loop_label",))
            for _ in range(inner):
                body.append(("op", False))
            body.append(("loop_tail",))
            i += inner + 3
            continue
        k = rng.random()
        if k < 0.10:
            body.append(("branch",))
        elif k < 0.13:
            body.append(("zero",))     # make a register zero (feeds branches)
        else:
            body.append(("op", True))
        i += 1

    in_loop = set()
    pos = 0
    loop_region = None
    for j, item in enumerate(body):
        if item[0] == "loop_init":
            loop_region = [j]
        if item[0] == "loop_tail":
            loop_region.append(j)
    if loop_region:
        in_loop = set(range(loop_region[0] + 1, loop_region[1] + 1))

    dest_regs = list(range(0, 14))     # r14 / r15 are the loop counter and 1
    src_regs = list(range(0, 16))

    for j, item in enumerate(body):
        p.label(f"L{j}")
        kind = item[0]
        if kind == "loop_init":
            p.vld(14, 250, note="loop counter")
            p.vld(15, 251)
        elif kind == "loop_label":
            p.label("loop")
        elif kind == "loop_tail":
            p.r("vsub", 14, 14, 15, "d")
            p.vbnez(14, "loop", note="loop")
        elif kind == "zero":
            rd = rng.choice(dest_regs[1:])
            ra = rng.choice(src_regs)
            p.r(rng.choice(("vxor", "vsub")), rd, ra, ra, rng.choice(WWS), rng.choice("aaaude"))
        elif kind == "branch":
            # forward target, never inside the loop body, never past the end
            choices = [t for t in range(j + 1, len(body) + 1) if t not in in_loop]
            choices = [t for t in choices if t - j <= 12] or choices
            t = rng.choice(choices)
            rd = rng.choice(src_regs)
            (p.vbez if rng.random() < 0.5 else p.vbnez)(rd, f"L{t}")
        else:
            allow_mem = item[1]
            k = rng.random()
            if allow_mem and k < 0.12:
                p.vld(rng.choice(dest_regs), rng.randrange(256))
            elif allow_mem and k < 0.24:
                p.vsd(rng.choice(src_regs), rng.randrange(96))
            elif k < 0.27:
                # random illegal word (never 00000000, opcode 000000 included)
                while True:
                    w = rng.getrandbits(32)
                    if rng.random() < 0.5:
                        w = (w & 0x03FFFFFF) | (OP_RTYPE << 26)
                    if w and illegal(w):
                        break
                if (w >> 21) & 31 in (14, 15):
                    w &= ~(31 << 21)
                p.raw(w, note="illegal -> nop")
            elif k < 0.30:
                p.vnop()
            else:
                name = rng.choice(funcs)
                ww = rng.choice("bhw" if name in ("vmuleu", "vmulou", "vsqeu", "vsqou") else WWS)
                ppp = rng.choice("aaaaudeo")
                p.r(name, rng.choice(dest_regs), rng.choice(src_regs),
                    rng.choice(src_regs), ww, ppp)
    p.label(f"L{len(body)}")
    # register dump: r1..r31 -> locations 97..127
    for r in range(1, 32):
        p.vsd(r, 96 + r)
    p.end()
    assert len(p.words) <= 256, len(p.words)
    return p


# ---------------------------------------------------------------------------
def write_test(p):
    d = os.path.join(HERE, p.name)
    os.makedirs(d, exist_ok=True)
    imem = p.imem_text()
    dmem_after, _, steps = run(p)
    with open(os.path.join(d, "imem.fill"), "w", newline="\n") as f:
        f.write(imem)
    with open(os.path.join(d, "dmem.fill"), "w", newline="\n") as f:
        f.write(p.dmem_text())
    with open(os.path.join(d, "expected_dmem.dump"), "w", newline="\n") as f:
        f.write(dump_text(dmem_after))
    return p.name, len(p.words), steps


def main():
    tests = []
    # the provided sample program
    sample = os.path.join(HERE, "t00_sample")
    os.makedirs(sample, exist_ok=True)
    for f in ("imem.fill", "dmem.fill", "expected_dmem.dump"):
        shutil.copy(os.path.join(ROOT, f), os.path.join(sample, f))
    tests.append("t00_sample")

    gens = [t01_logic, t02_addsub, t03_mul, t04_shift, t05_rtth, t06_divmod,
            t07_square, t08_ldst, t09_hazard, t10_branch, t11_illegal]
    gens += [lambda s=s: t_random(s) for s in range(16)]
    for g in gens:
        name, n, steps = write_test(g())
        print(f"{name:16s} {n:4d} instructions, {steps:5d} executed")
        tests.append(name)

    with open(os.path.join(HERE, "regress.list"), "w", newline="\n") as f:
        for t in tests:
            f.write(f"tests/{t}/imem.fill tests/{t}/dmem.fill tests/{t}/expected_dmem.dump\n")


if __name__ == "__main__":
    main()
