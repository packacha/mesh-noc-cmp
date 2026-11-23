"""Make the program sets for report item R2 (d)-(i).

   python tests/gen_r2.py        (from the project directory)

Every set goes to tests/<set>/ as <set>.imem.N.fill (with assembly
comments), <set>.dmem.N.fill and <set>_exp.N.dump for N = 0..15.
tests/r2_sets.txt lists every set with the UNORDERED range to use.

Received packets are stored in arrival order, which depends on the
timing, so the receive area of a node is compared as a set (UNORDERED).
The hop field (bits 8-15) of a received packet is written as xx in the
expected dump (routers change it, it is not graded).

Sets
  e_hazard, e_divmod   Part 2 programs t09_hazard and t06_divmod on all
                       16 nodes, expected = the Part 2 expected dump (A2)
  f_all2all            every node sends one packet to every other node
                       (15 rounds, round r: n -> n+r mod 16), a send and a
                       receive in every round. covers all routes 1-6 hops (A3)
  f_all2all_vc         same, but with the opposite vc values
  f_samedst            every node sends 2 packets to the same node, and
                       nodes n and n+8 hit the same destination in a round
  f_reserved           reserved bits 1, 6, 7 set, random source field and
                       payload, random vc: must arrive unchanged
  g_addrmap            NIC address map (A4)
  h_blockstart         senders burst 10 packets, receivers first spin a
                       long delay loop (A5)
  h_blockeach          same, with a delay before every receive
  h_hotspot            nodes 0, 3, 12 each send 10 packets to node 5
  i_irregular          tight polling loops, no VNOP, sends and receives in a
                       different random order on every node (A6)
"""
import os
import random
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cardinal import Program  # noqa: E402

PHASE2_TESTS = os.path.join(HERE, "phase2")      # copies of Part 2 tests
NIC_IN, NIC_IN_ST, NIC_OUT, NIC_OUT_ST = 0xC000, 0xC001, 0xC002, 0xC003
RX = 32                                          # receive area starts here


def packet(vc, src, dst, payload, reserved=0, src_field=None):
    """64-bit packet, bit 0 = MSB. reserved = 3 bits for bits 1, 6, 7."""
    sx, sy, dx, dy = src % 4, src // 4, dst % 4, dst // 4
    hops = abs(sx - dx) + abs(sy - dy)
    r1, r6, r7 = (reserved >> 2) & 1, (reserved >> 1) & 1, reserved & 1
    sf = src if src_field is None else src_field
    return ((vc << 63) | (r1 << 62) | (dx << 60) | (dy << 58) | (r6 << 57) | (r7 << 56)
            | (((1 << hops) - 1) << 48) | ((sf & 0xFFFF) << 32) | (payload & 0xFFFFFFFF))


def vc_of(node):
    return 1 if node % 4 < 2 else 0              # sample program rule


def send(p, reg, tag, status=NIC_OUT_ST, buf=NIC_OUT):
    p.label(tag)
    p.vld(1, status, "output status")
    p.vbnez(1, tag, "wait while the output buffer is full")
    p.vsd(reg, buf, "send")


def recv(p, reg, tag, status=NIC_IN_ST, buf=NIC_IN):
    p.label(tag)
    p.vld(2, status, "input status")
    p.vbez(2, tag, "wait for a packet")
    p.vld(reg, buf, "read packet (empties the input buffer)")


def delay(p, cnt_reg, one_reg, tag):
    """busy loop, cnt_reg must hold the count, one_reg = 1"""
    p.r("vmov", 5, cnt_reg, note="r5 = delay count")
    p.label(tag)
    p.r("vsub", 5, 5, one_reg, note="r5 = r5 - 1")
    p.vbnez(5, tag, "busy wait")


class SetWriter:
    def __init__(self, name, unordered):
        self.name, self.unordered = name, unordered
        self.progs, self.exp, self.rx = [None] * 16, [None] * 16, [set() for _ in range(16)]

    def write(self):
        d = os.path.join(HERE, self.name)
        if os.path.isdir(d):
            shutil.rmtree(d)
        os.makedirs(d)
        for n in range(16):
            p = self.progs[n]
            open(os.path.join(d, f"{self.name}.imem.{n}.fill"), "w", newline="\n").write(p.imem_text())
            open(os.path.join(d, f"{self.name}.dmem.{n}.fill"), "w", newline="\n").write(p.dmem_text())
            lines = []
            for i in range(128):
                s = f"{self.exp[n][i]:016x}"
                if i in self.rx[n]:
                    s = s[:2] + "xx" + s[4:]
                lines.append(f"Memory location # {i:10d} : {s} \n")
            open(os.path.join(d, f"{self.name}_exp.{n}.dump"), "w", newline="\n").write("".join(lines))
        return f"{self.name} {self.unordered}"


def end_with_expected(sw, n, p, received):
    """received: list of packets node n gets, stored at RX.. in any order"""
    p.end()
    e = list(p.dmem)
    for i, v in enumerate(received):
        e[RX + i] = v
    sw.progs[n], sw.exp[n] = p, e
    sw.rx[n] = set(range(RX, RX + len(received)))


# --------------------------------------------------------------------- (e)
def gen_e(name, part2):
    src = os.path.join(PHASE2_TESTS, part2)
    d = os.path.join(HERE, name)
    if os.path.isdir(d):
        shutil.rmtree(d)
    os.makedirs(d)
    for n in range(16):
        shutil.copy(os.path.join(src, "imem.fill"), os.path.join(d, f"{name}.imem.{n}.fill"))
        shutil.copy(os.path.join(src, "dmem.fill"), os.path.join(d, f"{name}.dmem.{n}.fill"))
        shutil.copy(os.path.join(src, "expected_dmem.dump"), os.path.join(d, f"{name}_exp.{n}.dump"))
    return f"{name} -"


# --------------------------------------------------------------------- (f)
def gen_all2all(name, flip_vc=False):
    sw = SetWriter(name, f"{RX}:{RX + 14}")
    got = [[] for _ in range(16)]
    progs = [Program(f"{name}{n}") for n in range(16)]
    for n in range(16):
        for r in range(1, 16):
            dst = (n + r) % 16
            vc = vc_of(n) ^ (1 if flip_vc else 0)
            pk = packet(vc, n, dst, (r << 16) | (n << 8) | dst)
            progs[n].data(r - 1, pk)
            got[dst].append(pk)
    for n in range(16):
        p = progs[n]
        for r in range(1, 16):
            p.vld(10, r - 1, f"packet to node {(n + r) % 16}")
            send(p, 10, f"tx{r}")
            recv(p, 11, f"rx{r}")
            p.vsd(11, RX + r - 1, "store received packet")
        end_with_expected(sw, n, p, got[n])
    return sw.write()


def gen_samedst():
    # each node: 2 packets to node n+5, then 1 packet to node (n & ~8) ^ 1 + 8k
    # second part: nodes n and n+8 both send to the same node d = n ^ 2 (mod 8 group)
    name = "f_samedst"
    sw = SetWriter(name, f"{RX}:{RX + 3}")
    got = [[] for _ in range(16)]
    progs = [Program(f"{name}{n}") for n in range(16)]
    for n in range(16):
        d1 = (n + 5) % 16
        a = packet(vc_of(n), n, d1, 0xA000 | (n << 4))
        b = packet(vc_of(n), n, d1, 0xB000 | (n << 4))
        # pairs (n, n+8) -> same destination: low 3 bits xor 3, so the two
        # senders are on different rows/columns and meet in the mesh
        d2 = ((n % 8) ^ 3) + (8 if (n % 8) < 4 else 0)
        c = packet(vc_of(n) ^ 1, n, d2, 0xC000 | (n << 4))
        progs[n].data(0, a); progs[n].data(1, b); progs[n].data(2, c)
        got[d1] += [a, b]
        got[d2].append(c)
    # every node first gets exactly 2 packets (A, B from node n-5), so:
    # send A, send B, receive 2, send C, receive the rest (0 or 2 C packets).
    # at most 2 packets per node are unread at any time -> no deadlock
    for n in range(16):
        p = progs[n]
        for i, tag in enumerate(("A", "B")):
            p.vld(10, i, f"packet {tag} to node {(n + 5) % 16}")
            send(p, 10, f"tx{tag}")
        for i in range(2):
            recv(p, 11, f"rx{i}")
            p.vsd(11, RX + i, "store received packet")
        p.vld(10, 2, "packet C (same destination as one other node)")
        send(p, 10, "txC")
        for i in range(2, len(got[n])):
            recv(p, 11, f"rx{i}")
            p.vsd(11, RX + i, "store received packet")
        end_with_expected(sw, n, p, got[n])
    return sw.write()


def gen_reserved(rng):
    name = "f_reserved"
    sw = SetWriter(name, f"{RX}:{RX + 2}")
    got = [[] for _ in range(16)]
    progs = [Program(f"{name}{n}") for n in range(16)]
    for n in range(16):
        for i, k in enumerate((1, 6, 11)):          # three permutations
            dst = (n + k) % 16
            pk = packet(rng.getrandbits(1), n, dst, rng.getrandbits(32),
                        reserved=rng.choice((0b111, 0b100, 0b011, 0b101)),
                        src_field=rng.getrandbits(16))
            progs[n].data(i, pk)
            got[dst].append(pk)
    for n in range(16):
        p = progs[n]
        for i in range(3):
            p.vld(10, i, "packet with reserved bits and random fields")
            send(p, 10, f"tx{i}")
            recv(p, 11, f"rx{i}")
            p.vsd(11, RX + i, "store received packet")
        end_with_expected(sw, n, p, got[n])
    return sw.write()


# --------------------------------------------------------------------- (g)
def gen_addrmap():
    """NIC address map. MEM[0..3] hold distinctive values. Results:
       MEM[40] input status after reset (0)       MEM[41] output status after reset (0)
       MEM[42] vld 0x8001 -> data memory MEM[1]    MEM[16] written by vsd 0x4010
       MEM[44] packet received with the 11xx alias addresses
       MEM[45] input status after reading it (0)   MEM[46] output status at the end (0)
       MEM[47] output status read with alias 0xC7F3 (0)  MEM[48] input status after a store to 00 (1)
       MEM[0..3] must keep their values (NIC accesses use addr bits 24:31 = 0..3)"""
    name = "g_addrmap"
    sw = SetWriter(name, f"{44}:{44}")
    got = [[] for _ in range(16)]
    progs = [Program(f"{name}{n}") for n in range(16)]
    for n in range(16):
        p = progs[n]
        dst = (n + 1) % 16
        pk = packet(vc_of(n), n, dst, 0x6000 | (n << 4))
        for i in range(4):
            p.data(i, 0x1111_0000_0000_0000 * (i + 1) + n)   # distinctive MEM[0..3]
        p.data(8, pk)
        p.data(9, 0xFFFF_FFFF_FFFF_FFFF)
        got[dst].append(pk)
    for n in range(16):
        p = progs[n]
        p.vld(3, NIC_IN_ST, "input status right after reset")
        p.vsd(3, 40, "MEM[40] = 0")
        p.vld(4, NIC_OUT_ST, "output status right after reset")
        p.vsd(4, 41, "MEM[41] = 0")
        p.vld(9, 9, "r9 = all ones")
        p.vsd(9, NIC_IN, "store to input buffer (read only): ignored")
        p.vsd(9, NIC_IN_ST, "store to input status (read only): ignored")
        p.vsd(9, NIC_OUT_ST, "store to output status (read only): ignored")
        p.vld(4, 0xC7F3, "alias 0xC7F3 (bits 16:17 = 11) = output status")
        p.vsd(4, 0x402F, "bits 16:17 = 01 -> data memory MEM[0x2F = 47]")
        p.vld(5, 0x8001, "bits 16:17 = 10 -> data memory MEM[1]")
        p.vsd(5, 42, "MEM[42] = MEM[1]")
        p.vld(6, 0, "r6 = MEM[0]")
        p.vsd(6, 0x4010, "bits 16:17 = 01 -> MEM[16] = MEM[0]")
        p.vld(10, 8, "packet")
        send(p, 10, "tx", status=0xFFF3, buf=0xFFF2)
        p.label("rxw")
        p.vld(2, 0xC0F1, "alias 0xC0F1 = input status")
        p.vbez(2, "rxw", "wait for the packet")
        p.vsd(9, NIC_IN, "store to the FULL input buffer (read only): ignored")
        p.vld(7, NIC_IN_ST, "input status: must still be 1")
        p.vsd(7, 48, "MEM[48] = 1")
        p.vld(11, 0xFF00, "alias 0xFF00 = input buffer, read the packet")
        p.vsd(11, 44, "MEM[44] = received packet")
        p.vld(7, 0xC001, "input status after the read")
        p.vsd(7, 45, "MEM[45] = 0")
        p.label("wo")
        p.vld(8, NIC_OUT_ST, "wait until the packet left")
        p.vbnez(8, "wo", "")
        p.vsd(8, 46, "MEM[46] = 0")
        p.end()
        e = list(p.dmem)
        e[40] = e[41] = 0
        e[47] = 0                     # output status read at that time: 0 (nothing sent yet)
        e[42] = e[1]
        e[16] = e[0]
        e[44] = got[n][0]
        e[45] = e[46] = 0
        e[48] = 1                     # input status after the store to 00
        sw.progs[n], sw.exp[n] = p, e
        sw.rx[n] = {44}
    return sw.write()


# --------------------------------------------------------------------- (h)
def gen_block(name, delay_first, delay_each, count=10):
    sw = SetWriter(name, f"{RX}:{RX + count - 1}")
    for n in range(16):
        x = n % 4
        p = Program(f"{name}{n}")
        if x % 2 == 0:                               # sender
            dst = n + 1
            for i in range(count):
                p.data(i, packet(vc_of(n), n, dst, (n << 8) | i))
            for i in range(count):
                p.vld(10, i, f"packet {i}")
                send(p, 10, f"tx{i}")
            p.end()
            sw.progs[n], sw.exp[n] = p, list(p.dmem)
        else:                                        # receiver
            src = n - 1
            p.data(0, delay_first)
            p.data(1, 1)
            p.data(2, delay_each)
            p.vld(3, 0, "r3 = first delay")
            p.vld(4, 1, "r4 = 1")
            p.vld(6, 2, "r6 = delay before each receive")
            if delay_first:
                delay(p, 3, 4, "dfirst")
            for i in range(count):
                if delay_each:
                    delay(p, 6, 4, f"d{i}")
                recv(p, 11, f"rx{i}")
                p.vsd(11, RX + i, "store packet")
            end_with_expected(sw, n, p, [packet(vc_of(src), src, n, (src << 8) | i)
                                         for i in range(count)])
    return sw.write()


def gen_hotspot(count=10):
    name = "h_hotspot"
    senders, dst = (0, 3, 12), 5
    sw = SetWriter(name, f"{RX}:{RX + 3 * count - 1}")
    got = []
    for n in range(16):
        p = Program(f"{name}{n}")
        if n in senders:
            for i in range(count):
                pk = packet(vc_of(n), n, dst, (n << 8) | i)
                p.data(i, pk)
                got.append(pk)
            for i in range(count):
                p.vld(10, i, f"packet {i} to node 5")
                send(p, 10, f"tx{i}")
            p.end()
            sw.progs[n], sw.exp[n] = p, list(p.dmem)
        elif n != dst:
            p.vnop()
            p.end()
            sw.progs[n], sw.exp[n] = p, list(p.dmem)
    p = Program(f"{name}{dst}")
    p.data(0, 30)
    p.data(1, 1)
    p.vld(3, 0, "r3 = delay")
    p.vld(4, 1, "r4 = 1")
    for i in range(3 * count):
        if i % 3 == 0:
            delay(p, 3, 4, f"d{i}")
        recv(p, 11, f"rx{i}")
        p.vsd(11, RX + i, "store packet")
    end_with_expected(sw, dst, p, got)
    return sw.write()


# --------------------------------------------------------------------- (i)
def gen_irregular(rng, rounds=6):
    """send j of every node goes to n + k_j (k_j different), so every node
    receives `rounds` packets. per node a random order of S and R with
    0 <= sends - receives <= 2 at every point: no deadlock."""
    name = "i_irregular"
    sw = SetWriter(name, f"{RX}:{RX + rounds - 1}")
    ks = rng.sample(range(1, 16), rounds)
    got = [[] for _ in range(16)]
    progs = [Program(f"{name}{n}") for n in range(16)]
    for n in range(16):
        for j, k in enumerate(ks):
            dst = (n + k) % 16
            pk = packet(rng.getrandbits(1), n, dst, 0x9000 | (j << 8) | n)
            progs[n].data(j, pk)
            got[dst].append(pk)
    orders = []
    for n in range(16):
        while True:
            seq, s, r = [], 0, 0
            while s < rounds or r < rounds:
                can_s = s < rounds and s - r < 2
                can_r = r < s
                if can_s and (not can_r or rng.random() < 0.5):
                    seq.append("S"); s += 1
                else:
                    seq.append("R"); r += 1
            if seq != ["S", "R"] * rounds:
                break
        orders.append("".join(seq))
        p = progs[n]
        s = r = 0
        for op in seq:
            if op == "S":
                p.vld(10, s, f"packet {s}")
                send(p, 10, f"tx{s}")
                s += 1
            else:
                recv(p, 11, f"rx{r}")
                p.vsd(11, RX + r, "store packet")
                r += 1
        end_with_expected(sw, n, p, got[n])
    return sw.write(), orders


if __name__ == "__main__":
    rng = random.Random(577)
    lines = [
        gen_e("e_hazard", "t09_hazard"),
        gen_e("e_divmod", "t06_divmod"),
        gen_all2all("f_all2all"),
        gen_all2all("f_all2all_vc", flip_vc=True),
        gen_samedst(),
        gen_reserved(rng),
        gen_addrmap(),
        gen_block("h_blockstart", delay_first=300, delay_each=0),
        gen_block("h_blockeach", delay_first=0, delay_each=20),
        gen_hotspot(),
    ]
    line, orders = gen_irregular(rng)
    lines.append(line)
    open(os.path.join(HERE, "r2_sets.txt"), "w", newline="\n").write("\n".join(lines) + "\n")
    print("\n".join(lines))
    print("i_irregular orders:", " ".join(orders))
