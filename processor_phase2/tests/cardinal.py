"""Cardinal processor assembler and instruction-set reference model.

The reference model executes a program one instruction at a time (no
pipeline) and is written directly from the ISA manual, the Phase 2 slides
(PPP field) and the README clarifications (division by zero, illegal
instructions). Its data memory after the program is the expected dump.

Conventions (big-endian): subfield 0 / byte 0 is the most significant.
"""

import math

# ---------------------------------------------------------------------------
# Encoding
# ---------------------------------------------------------------------------
OP_RTYPE, OP_VLD, OP_VSD, OP_VBEZ, OP_VBNEZ, OP_VNOP = 0x2A, 0x20, 0x21, 0x22, 0x23, 0x3C

FUNC = {
    "vand": 0x01, "vor": 0x02, "vxor": 0x03, "vnot": 0x04, "vmov": 0x05,
    "vadd": 0x06, "vsub": 0x07, "vmuleu": 0x08, "vmulou": 0x09,
    "vsll": 0x0A, "vsrl": 0x0B, "vsra": 0x0C, "vrtth": 0x0D,
    "vdiv": 0x0E, "vmod": 0x0F, "vsqeu": 0x10, "vsqou": 0x11, "vsqrt": 0x12,
}
FUNC_NAME = {v: k for k, v in FUNC.items()}
ONE_SRC = {"vnot", "vmov", "vrtth", "vsqeu", "vsqou", "vsqrt"}
WW_CODE = {"b": 0, "h": 1, "w": 2, "d": 3}
WW_NAME = "bhwd"
PPP_CODE = {"a": 0, "u": 1, "d": 2, "e": 3, "o": 4}
PPP_NAME = "audeo"

VNOP_WORD = 0xF0000000
END_WORD = 0x00000000


def rtype(name, rd, ra, rb=0, ww="d", ppp="a"):
    return (OP_RTYPE << 26) | (rd << 21) | (ra << 16) | (rb << 11) | \
           (PPP_CODE[ppp] << 8) | (WW_CODE[ww] << 6) | FUNC[name]


def mtype(op, rd, imm):
    return (op << 26) | (rd << 21) | (imm & 0xFFFF)


def disasm(word):
    """Assembly text for one instruction word (used for .fill comments)."""
    op = word >> 26
    rd = (word >> 21) & 31
    ra = (word >> 16) & 31
    rb = (word >> 11) & 31
    ppp = (word >> 8) & 7
    ww = (word >> 6) & 3
    func = word & 0x3F
    imm = word & 0xFFFF
    if word == END_WORD:
        return "end"
    if word == VNOP_WORD:
        return "vnop"
    if op == OP_VLD:
        return f"vld r{rd}, {imm}"
    if op == OP_VSD:
        return f"vsd r{rd}, {imm}"
    if op == OP_VBEZ:
        return f"vbez r{rd}, {imm}"
    if op == OP_VBNEZ:
        return f"vbnez r{rd}, {imm}"
    if op == OP_RTYPE and func in FUNC_NAME and ppp < 5:
        name = FUNC_NAME[func]
        suffix = (PPP_NAME[ppp] if ppp else "") + WW_NAME[ww]
        text = f"{name}.{suffix} r{rd}, r{ra}"
        if name not in ONE_SRC:
            text += f", r{rb}"
        if illegal(word):
            text += "  (illegal -> nop)"
        return text
    return "illegal -> nop"


def illegal(word):
    op = word >> 26
    if op in (OP_VLD, OP_VSD, OP_VBEZ, OP_VBNEZ, OP_VNOP):
        return False
    if op != OP_RTYPE:
        return True
    func = word & 0x3F
    ww = (word >> 6) & 3
    ppp = (word >> 8) & 7
    if func not in FUNC_NAME or ppp > 4:
        return True
    if ww == 3 and FUNC_NAME[func] in ("vmuleu", "vmulou", "vsqeu", "vsqou"):
        return True
    return False


# ---------------------------------------------------------------------------
# Program builder
# ---------------------------------------------------------------------------
class Program:
    """Collects instructions and data memory contents for one test."""

    def __init__(self, name):
        self.name = name
        self.words = []          # (word, comment)
        self.labels = {}
        self.fixups = []         # (index, label)
        self.dmem = [0] * 256

    # --- data -------------------------------------------------------------
    def data(self, addr, value):
        self.dmem[addr] = value & (2**64 - 1)

    # --- labels / branches --------------------------------------------------
    @property
    def pc(self):
        return 4 * len(self.words)

    def label(self, name):
        self.labels[name] = self.pc

    def emit(self, word, note=""):
        self.words.append((word & 0xFFFFFFFF, note))

    # --- instructions -------------------------------------------------------
    def r(self, name, rd, ra, rb=0, ww="d", ppp="a", note=""):
        self.emit(rtype(name, rd, ra, rb, ww, ppp), note)

    def vld(self, rd, addr, note=""):
        self.emit(mtype(OP_VLD, rd, addr), note)

    def vsd(self, rd, addr, note=""):
        self.emit(mtype(OP_VSD, rd, addr), note)

    def _branch(self, op, rd, target, note):
        if isinstance(target, str):
            self.fixups.append((len(self.words), target))
            target = 0
        self.emit(mtype(op, rd, target), note)

    def vbez(self, rd, target, note=""):
        self._branch(OP_VBEZ, rd, target, note)

    def vbnez(self, rd, target, note=""):
        self._branch(OP_VBNEZ, rd, target, note)

    def vnop(self, n=1):
        for _ in range(n):
            self.emit(VNOP_WORD)

    def raw(self, word, note=""):
        self.emit(word, note)

    def end(self):
        self.vnop(2)
        self.emit(END_WORD)

    def resolve(self):
        for idx, lab in self.fixups:
            word, note = self.words[idx]
            self.words[idx] = ((word & 0xFFFF0000) | self.labels[lab], note)
        self.fixups = []
        assert len(self.words) <= 256, f"{self.name}: program too long"

    # --- output -------------------------------------------------------------
    def imem_text(self):
        self.resolve()
        lines = []
        for i, (w, note) in enumerate(self.words):
            text = disasm(w)
            if note:
                text += "    ; " + note
            lines.append(f"{w:08X}  // {i:3d} (PC {4*i:3d}): {text}")
        return "\n".join(lines) + "\n"

    def dmem_text(self):
        return "\n".join(f"{v:016X}" for v in self.dmem) + "\n"


# ---------------------------------------------------------------------------
# Reference model
# ---------------------------------------------------------------------------
MASK64 = 2**64 - 1


def fields(x, width):
    """Split a 64-bit value into subfields, index 0 = most significant."""
    n = 64 // width
    m = (1 << width) - 1
    return [(x >> (64 - width * (i + 1))) & m for i in range(n)]


def join(parts, width):
    x = 0
    m = (1 << width) - 1
    for p in parts:
        x = (x << width) | (p & m)
    return x


def alu(name, ww, a, b):
    w = 8 << ww
    fa, fb = fields(a, w), fields(b, w)
    m = (1 << w) - 1
    if name == "vand":
        return a & b
    if name == "vor":
        return a | b
    if name == "vxor":
        return a ^ b
    if name == "vnot":
        return ~a & MASK64
    if name == "vmov":
        return a
    if name == "vadd":
        return join([x + y for x, y in zip(fa, fb)], w)
    if name == "vsub":
        return join([x - y for x, y in zip(fa, fb)], w)
    if name in ("vmuleu", "vmulou", "vsqeu", "vsqou"):
        if name in ("vsqeu", "vsqou"):
            fb = fa
        start = 0 if name in ("vmuleu", "vsqeu") else 1
        return join([fa[i] * fb[i] for i in range(start, len(fa), 2)], 2 * w)
    if name in ("vsll", "vsrl", "vsra"):
        bits = {8: 3, 16: 4, 32: 5, 64: 6}[w]
        out = []
        for x, y in zip(fa, fb):
            s = y & ((1 << bits) - 1)
            if name == "vsll":
                out.append((x << s) & m)
            elif name == "vsrl":
                out.append(x >> s)
            else:
                sx = x - (1 << w) if x >> (w - 1) else x
                out.append((sx >> s) & m)
        return join(out, w)
    if name == "vrtth":
        h = w // 2
        hm = (1 << h) - 1
        return join([((x & hm) << h) | (x >> h) for x in fa], w)
    if name == "vdiv":
        return join([m if y == 0 else x // y for x, y in zip(fa, fb)], w)
    if name == "vmod":
        return join([x if y == 0 else x % y for x, y in zip(fa, fb)], w)
    if name == "vsqrt":
        return join([math.isqrt(x) for x in fa], w)
    raise ValueError(name)


PPP_BYTES = {0: range(8), 1: range(0, 4), 2: range(4, 8), 3: (0, 2, 4, 6), 4: (1, 3, 5, 7)}


def merge(old, new, ppp):
    out = old
    for byte in PPP_BYTES[ppp]:
        shift = 56 - 8 * byte
        out = (out & ~(0xFF << shift)) | (new & (0xFF << shift))
    return out & MASK64


def run(prog, max_steps=100000, trace=None):
    """Execute the program; returns (data memory, registers, steps).
    trace(pc, word, regs) is called before each executed instruction."""
    prog.resolve()
    imem = [w for w, _ in prog.words] + [0] * (256 - len(prog.words))
    dmem = list(prog.dmem)
    regs = [0] * 32
    pc = 0
    steps = 0
    while True:
        word = imem[(pc >> 2) & 0xFF]
        if word == END_WORD:
            break
        steps += 1
        if trace:
            trace(pc, word, regs)
        assert steps < max_steps, f"{prog.name}: no end of program"
        op = word >> 26
        rd = (word >> 21) & 31
        ra = (word >> 16) & 31
        rb = (word >> 11) & 31
        ppp = (word >> 8) & 7
        ww = (word >> 6) & 3
        func = word & 0x3F
        imm = word & 0xFFFF
        next_pc = pc + 4
        if op == OP_VLD:
            if rd:
                regs[rd] = dmem[imm & 0xFF]
        elif op == OP_VSD:
            dmem[imm & 0xFF] = regs[rd]
        elif op == OP_VBEZ:
            if regs[rd] == 0:
                next_pc = imm
        elif op == OP_VBNEZ:
            if regs[rd] != 0:
                next_pc = imm
        elif op == OP_RTYPE and not illegal(word):     # R-type ALU / SFU
            result = alu(FUNC_NAME[func], ww, regs[ra], regs[rb])
            if rd:
                regs[rd] = merge(regs[rd], result, ppp)
        pc = next_pc & 0xFFFFFFFF
    return dmem, regs, steps


def dump_text(dmem):
    return "".join(f"Memory location # {i:10d} : {dmem[i]:016x} \n" for i in range(128))
