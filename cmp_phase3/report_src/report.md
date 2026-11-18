# EE577B Project Phase 3 Report: NIC and CMP Testbenches

Daichi Zhang, Parker Chang

This report explains how our two testbenches are built and what they verify. The NIC testbench is `tb/tb_cardinal_nic.v` (R1). The system testbench is `tb/tb_cmp.v` with `cmp_test.asm` and our own program sets in `tests/` (R2). All waveforms are from these testbenches. The numbers on top of each waveform are the cycle count of the testbench, the vertical lines are rising clock edges, and the edges we talk about have a name on top.

How to run (from the project directory, vlab, after `source setup_v1721.csh`):

| Command | What it runs |
|---|---|
| `make nic` | NIC testbench, prints `NIC TEST PASSED` or `NIC TEST FAILED: n error(s)` |
| `make test` | sample program on the 16 node CMP, two times with a reset in between |
| `bash tests/run_r2.sh` | all our program sets of R2 (d)-(i), each one two times with a reset in between |
| `make nicwave` / `make cmpwave` | the same runs with waveform recording |

## 1. R1: NIC testbench (tb/tb_cardinal_nic.v)

### 1.1 How it is built

- One `cardinal_nic` instance. The testbench plays the processor (`addr`, `d_in`, `nicEn`, `nicWrEn`, it reads `d_out`) and the router (`net_si`, `net_di`, `net_ro`, `net_polarity`, it reads `net_ri`, `net_so`, `net_do`).
- Clock is 4 ns. `net_polarity` is made like in our mesh router: 0 during reset, then it toggles at every rising edge.
- All inputs of the NIC change at the falling edge, so they are stable at the rising edge where the NIC samples them. Tasks: `cpu_load`, `cpu_store`, `router_send`, `wait_phase` (wait until the next edge has a given polarity) and `wait_sent`.
- A monitor runs at every rising edge, like the router: when `net_so` = 1 it checks that `net_ro` = 1, that `net_polarity` = ~vc of the packet, and that `net_do` is the packet the testbench expects next (a small scoreboard `sb_pkt`). A packet that is taken two times, or a packet that was never stored, is an error. It also checks that `net_so` and `net_ri` are never X after reset.
- Every check uses the task `check`, which compares and counts errors. Each log line starts with the case name, for example `[c]`, so it is easy to find in the log. At the end the testbench prints `NIC TEST PASSED` or `NIC TEST FAILED`.

| Case | What the testbench does | Checked |
|---|---|---|
| (a) reset | values during reset, status after reset, and a reset in the middle with both buffers full | `net_so` = 0, `net_ri` = 1, `d_out` = 0, both status 0, old packet never sent |
| (b) send, no blocking | store a vc 1 packet, `net_ro` = 1 | sent at the first edge with polarity 0, only once |
| (c) blocking | `net_ro` = 0 for 10 cycles; `net_ro` = 1 only in the wrong phase; random `net_ro` with 5 packets | packet kept, sent once when the router is ready in the right phase |
| (d) store, buffer free | store to addr 10 | output status 1, packet on `net_do` |
| (e) store, buffer full | second store while the first packet waits | second store ignored, only the first packet comes out |
| (f) load, buffer full | router sends a packet, two status reads, load from 00 | status 1, status read does not empty, load returns the packet and empties it |
| (g) load, buffer empty | status read with no packet | status 0, `net_ri` = 1 |
| (h) same cycle | processor store and router packet at one edge; NIC send and router packet at one edge | nothing lost, both buffers correct |
| (i) both vc | vc 0 and vc 1 packets, stored at polarity 0 and at polarity 1 edges | each packet goes at the first edge with polarity = ~vc (1 or 2 cycles) |
| extra | stores to 00, 01, 11; `d_out` timing | nothing changes; `d_out` registered, status on `d_out[63]`, 0 after an edge with `nicEn` = 0 |

Result: 46 checks plus the monitor, `NIC TEST PASSED` (14 packets sent, all checked by the monitor).

### 1.2 Waveforms

![](figs/r1a_reset.png)

**(a) Reset.** During reset `net_so` = 0 and `net_ri` = 1. The two status reads after reset return 0 on `d_out` in the cycle after the read edge.

![](figs/r1a2_reset_full.png)

**(a) Reset with full buffers.** Both buffers hold a packet, then reset. After reset both status bits are 0, `net_ri` = 1, and the old output packet is never sent, although `net_ro` = 1.

![](figs/r1bd_send.png)

**(b) and (d).** The store at edge "store" writes the output buffer because it is free, so the output status goes to 1. The packet is vc 1 and the router is ready, so `net_so` = 1 before the next edge with polarity 0 and the router takes it at edge "taken". This is the only edge with `net_so` = 1. Our `net_so` is combinational: `status & net_ro & (net_polarity != vc)`.

![](figs/r1c_block.png)

**(c) Blocking.** The router keeps `net_ro` = 0 for 10 cycles. `net_so` stays 0, the packet stays in the buffer, and the processor reads output status 1. When `net_ro` is 1 again, the packet goes at the first edge with the right phase.

![](figs/r1c2_wrong_phase.png)

**(c) Ready only in the wrong phase.** This is what happens in the mesh when only the buffer of the other VC is free: `net_ro` = 1 only at polarity 1 edges, but the vc 1 packet needs polarity 0. The NIC does not send, until `net_ro` = 1 at a polarity 0 edge.

![](figs/r1e_full.png)

**(e) Store to a full buffer.** "store 1" fills the buffer. "store 2" comes while the output status is 1, so the NIC ignores it. `net_do` keeps the first packet and only that one is sent. The monitor would report an error if the second packet came out.

![](figs/r1fg_load.png)

**(g) and (f).** With an empty buffer the status read gives 0. Then the router sends a packet in, `net_ri` drops. The status read gives 1 two times, so a status read does not empty the buffer. The load from 00 returns the packet and `net_ri` goes back to 1.

![](figs/r1h_same.png)

**(h) Same clock cycle.** At "store+recv" a processor store and a router packet arrive at the same edge, both status bits go to 1. At "send+recv" the NIC sends its packet and receives a new one at the same edge. Both packets are checked later.

![](figs/r1i_vc.png)

**(i) Both vc values.** Four stores, vc 0 and vc 1, each one at a polarity 0 edge and at a polarity 1 edge. A vc 0 packet only goes at a polarity 1 edge and a vc 1 packet only at a polarity 0 edge. The wait is 1 cycle when the next phase is right and 2 cycles when it is not.

### 1.3 Does the testbench find bugs?

To check our own testbench, we put one bug at a time into `cardinal_nic.v` and ran it again. Every bug made it fail:

| Bug we put in | Result | Found in case |
|---|---|---|
| send in the wrong phase (the old Part 1 rule) | FAILED, 20 errors | (c), (h), (i) |
| send without checking `net_ro` | FAILED, 21 errors | (a), (c), (e) |
| store to a full output buffer overwrites it | FAILED, 2 errors | (e) |
| store to 00 empties the input buffer | FAILED, 1 error | extra |
| status on `d_out[0]` instead of `d_out[63]` | FAILED, 5 errors | (f), (h), extra |
| reset does not clear the output status | FAILED, 141 errors | all |
| load from 00 does not empty the input buffer | FAILED, 8 errors | (a), (f), (h), extra |

## 2. R2: System testbench (tb/tb_cmp.v)

### 2.1 How it is built

- `tb_cmp` has the `cardinal_cmp` instance and 16 instruction and data memories (the provided models). For node N it reads `<prefix>.imem.N.fill` and `<prefix>.dmem.N.fill` with `$readmemh`. Words that the files do not set are 0.
- Reset is held 5 cycles. The program of a node ends when the node fetches `00000000`; after that the node gets 0 (it does nothing) while the other nodes finish. When all 16 nodes are done, the testbench waits 5 cycles, prints the cycle count of each node and dumps MEM[0]-MEM[127] of every node to `dumps/`.
- With `+EXPECTED` it compares every data memory with the expected dump. An `x` in an expected value is not compared: we use it for the hop field of received packets, because routers change it. With `+UNORDERED=lo:hi` the words lo..hi are compared as a set, because received packets are stored in arrival order and that order depends on the timing.
- Our change for R2 (d): the whole run is in a loop, `+RUNS` times (default 2). Before every run the testbench sets reset, clears and loads all memories again, then runs and compares. The second run starts with whatever the first run left in the pipelines, NICs and routers, so it only passes if reset clears everything. It prints one line per run and at the end `TEST PASSED` only if every run passed.
- `cmp_test.asm` is the sample program with comments; every `.fill` line has the assembly as a comment. Our own program sets are made by `tests/gen_r2.py` (it uses the assembler and the packet format in `tests/cardinal.py`) and listed in `tests/r2_sets.txt`. `tests/run_r2.sh` runs all of them with `make test`.

What we changed in the processor for the NIC:

- Address decoding in EX/MEM: a load or store with immediate bits 0:1 = 11 (that is `addr_out[16:17]` = 11) goes to the NIC: `nicEn` = 1, `nicWrEn` = 1 for a store, `addr_nic` = `addr_out[30:31]`, `din_nic` = the store data (with forwarding). For these accesses `memEn` = `memWrEn` = 0. All other loads and stores go to the data memory as in Part 2.
- Load data: the NIC gives `dout_nic` in the cycle after the request, the same as `d_in`. A flag `is_nic` goes with the instruction to WB, and WB selects `dout_nic` or `d_in`. Because the timing is the same, the Part 2 forwarding and the branch stall also work for the polling loops.
- Branch after a stall (IF stage): when a branch waits one cycle for its register (the polling loops do this every time), IF now fetches the branch target during that stall cycle and keeps the fall-through word in a spare register. One cycle later the right one goes to ID, so a taken branch after a stall needs no flush. This makes one polling loop turn 3 cycles instead of 4. It does not change any result, only the cycle count (sample program 47 to 43 cycles).

### 2.2 (a) One node sends a packet

![](figs/r2a_send.png)

Node 5 sends its first packet of the sample program. The polling loop `vld r1, OUT_ST` / `vbnez r1` reads the output status (edge "poll 11", `nicEn` = 1, `addr_nic` = 11). `dout_nic` is 0 in the next cycle, so the branch is not taken and `vsd r10, NIC_OUT` stores the packet (edge "store 10", `nicWrEn` = 1). The packet goes to node 6 on vc 1. The next edge has polarity 0 and router 5 is ready, so `net_so` = 1 and the router takes the packet at "router takes it".

### 2.3 (b) One node receives a packet

![](figs/r2b_recv.png)

The packet from node 5 arrives at node 6: router 5 takes it at "sent by 5", and one hop later router 6 puts it on its PE port (`net_si` = 1). The NIC takes it at "into NIC 6" and `net_ri` drops, so router 6 can not deliver another packet until it is read. Node 6 is still busy with its own sends. When it polls the input status ("poll 01") it reads 1, `vbez` falls through and `vld r5, NIC_IN` gets the packet on `dout_nic` ("load 00"). That empties the buffer and `net_ri` goes back to 1. (`net_di` shows the router output buffer of the current phase all the time; it is only taken when `net_si` = 1.)

![](figs/r2b_store.png)

At the end node 6 stores the three received packets with `vsd` to MEM[5], MEM[6] and MEM[7] (`memWrEn` = 1, `addr_out` = 5, 6, 7). The packet from node 5 is the first one, in MEM[5].

### 2.4 (c) Dumps of the sample program

Every node N sends MEM[0] to its right neighbour, MEM[1] to its lower neighbour and MEM[2] to the opposite node. Columns 0 and 1 send on vc 1, columns 2 and 3 on vc 0. The hop field is the Manhattan distance in unary. The source field is the node number, the payload is `0000SSDD` (source, destination). The table shows the decoded packets of every node and the sources of the three packets in its dump (MEM[5]-MEM[7]):

SAMPLE_TABLE

All 16 dumps match the expected dumps (`TEST PASSED: all 2048 memory locations match`). Every node received exactly the three packets of the pattern (node 5 from 4, 1 and 15; node 3 from 2, 15 and 9, as in the handout figure). The hop field is masked in the compare.

### 2.5 (d) Reset between two runs

`make test` runs the sample program two times with a reset and a reload in between. Both runs pass with 43 cycles on every node:

```
All nodes completed; node cycle counts: 43 43 43 43 43 43 43 43 43 43 43 43 43 43 43 43
run 1 of 2: passed, 2048 memory locations match expected_dmem.N.dump
All nodes completed; node cycle counts: 43 43 43 43 43 43 43 43 43 43 43 43 43 43 43 43
run 2 of 2: passed, 2048 memory locations match expected_dmem.N.dump
TEST PASSED: all 2048 memory locations match expected_dmem.N.dump (2 run(s), reset before each run)
```

All our program sets below also run two times. When we removed the reset of the router input buffers (a bug on purpose), 9 of our 11 sets failed (section 2.8).

### 2.6 (e)-(i) Our program sets

| Set | Item | What it does | Receive area | Result | Max cycles |
|---|---|---|---|---|---|
| `e_hazard` | (e) A2 | Part 2 test t09_hazard (RAW at distance 1-3, load-use, partial PPP writes) on all 16 nodes, compared with the Part 2 expected dump | - | PASSED | 100 |
| `e_divmod` | (e) A2 | Part 2 test t06_divmod (DesignWare divider, divide by 0) on all 16 nodes | - | PASSED | 208 |
| `f_all2all` | (f) A3 | 15 rounds, in round r node n sends to n+r mod 16 and then receives one packet. Every node sends to every other node, all routes from 1 to 6 hops | MEM[32-46] | PASSED | 314 |
| `f_all2all_vc` | (f) A3 | the same with the opposite vc values (columns 0, 1 on vc 0) | MEM[32-46] | PASSED | 317 |
| `f_samedst` | (f) A3 | every node sends 2 packets to the same node (n+5), and two nodes send to the same destination at the same time | MEM[32-35] | PASSED | 61 |
| `f_reserved` | (f) A3 | reserved bits 1, 6, 7 set, random source field, random payload, random vc, three destinations per node; must arrive unchanged | MEM[32-34] | PASSED | 71 |
| `g_addrmap` | (g) A4 | NIC address map, see below | MEM[44] | PASSED | 50 |
| `h_blockstart` | (h) A5 | nodes in columns 0, 2 burst 10 packets to the right neighbour, the receivers first spin a delay loop of 300 turns | MEM[32-41] | PASSED | 983 |
| `h_blockeach` | (h) A5 | the same, the receiver waits 20 loop turns before every receive | MEM[32-41] | PASSED | 665 |
| `h_hotspot` | (h) A5 | nodes 0, 3 and 12 each send 10 packets to node 5, node 5 waits before every third receive | MEM[32-61] | PASSED | 1094 |
| `i_irregular` | (i) A6 | 6 sends and 6 receives per node in a different random order on every node (like SSRRSR...), polling with no VNOP between load and branch | MEM[32-37] | PASSED | 107 |

Notes on the sets:

- (e) The Part 2 programs only use data memory addresses below 256, so they never touch the NIC. They give the same results and the same cycle counts as in Part 2 on every node.
- (f) The receive order changes from node to node, so the receive area is compared as a set. Packets have unique payloads (round, source, destination), so a lost or duplicated packet is always found.
- (g) MEM[0]-MEM[3] hold special values. The program: reads both status registers right after reset (MEM[40], MEM[41] = 0); stores all ones to 0xC000, 0xC001 and 0xC003 (read only, must change nothing; if the decoder sent them to memory, MEM[0], MEM[1] or MEM[3] would change); reads 0xC7F3 (another address with bits 16:17 = 11) as the output status; stores to 0x402F and 0x4010 and loads 0x8001 (bits 16:17 = 01 and 10 go to data memory MEM[47], MEM[16] and MEM[1]); sends a packet with the addresses 0xFFF3 / 0xFFF2 and receives with 0xC0F1 / 0xFF00; and stores to 0xC000 while a packet waits in the input buffer: the input status must still be 1 after it (MEM[48]).
- (h) The senders can only put 5 packets into the network before it is full, so they really block. A waveform is below.
- (i) Every node keeps 0 to 2 more sends than receives at any time, so the program can not deadlock even with single-slot NIC buffers. Every polling loop is `vld` followed directly by `vbez` or `vbnez`.

![](figs/r2h_blocked.png)

**(h) Blocked sender.** Node 0 bursts packets to node 1, which is still in its delay loop. After the 5th packet the buffers on the way are full. The packets of node 0 are vc 1, they can only go at a polarity 0 edge, and router 0 shows `net_ro` = 1 only in the polarity 1 cycles. So `net_so` stays 0, the 6th packet waits in the NIC, and the polling loop reads output status 1 every 3 cycles. When node 1 starts to read (cycle 914), the sends go on, and all 10 packets arrive.

### 2.7 Results

NCSIM_RESULTS

### 2.8 Do the program sets find bugs?

As for the NIC, we put one bug at a time into the design and ran all program sets (ModelSim):

MUTATION_TABLE
