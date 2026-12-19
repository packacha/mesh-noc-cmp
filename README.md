# 16-Node Mesh NoC Chip Multiprocessor
4×4 mesh network-on-chip with XY routing connecting 16 pipelined CPU nodes, in Verilog.
*USC EE577B, Fall 2026 · 2-person team*
Parker Chang and Daichi Zhang


![Top NoC Block diagram](noc_top_level.png)
![CPU Block diagram](noc_cpu.png)
![Router Block diagram](noc_router.png)

## Results

Post-route, 45 nm FreePDK45 (OSU standard cells), Synopsys Design Compiler + Cadence Innovus.

| Metric | Result |
|---|---|
| Nodes | 16 (4×4 mesh), each with a processor, NIC, and IMEM/DMEM |
| Clock period (post-route) | 53 ns, timing met |
| Worst setup / hold slack | +0.065 ns / +0.107 ns, 0 violations |
| Cell area / chip area | 5.50 mm² / 9.83 mm² (57.4% core density) |
| Total power | 259.8 mW (internal 121.2, switching 115.5, leakage 23.1) |
| Clock tree | 12,149 buffers, 0.077 ns skew |
| DRC | Clean |
| Router latency | 2 cycles per hop without contention |

**Verification**

| Check | Test | Result |
|---|---|---|
| Processor | 28 test programs on all 16 nodes | All pass |
| NIC | NIC testbench, 46 checks | All pass |
| Full CMP | Sample program + 11 custom program sets, each run twice with a reset between runs | All pass |
| Test quality | 14 bugs deliberately injected into the RTL | 13 caught |
| Gate-level sim | Netlist with SDF back-annotation at 15 ns: sample program + divide/modulo test | Pass, all 2,048 memory words match |
| Equivalence (Conformal LEC) | RTL vs. synthesized netlist | 0 non-equivalent points; 2,005 aborted (see notes) |

## Architecture

### Mesh router (`gold_router`)
![Router block diagram](docs/noc_router.drawio.svg)

- 5 ports (N, E, S, W, PE), 64-bit packets, `si`/`ri` send/ready handshake on every link
- **XY routing**: the router compares the destination x first (east/west), then y (south/north), and delivers locally when both match
- **Two virtual channels**, time-multiplexed by a global `polarity` bit that toggles every cycle: one VC moves through the crossbar while the other uses the link
- Input and output buffering per VC; one **rotating-priority arbiter per output per VC**, which only grants into an empty buffer
- One parameterized input-port and output-port module, reused for all 5 directions

### Processor (`cardinal_cpu`)
![CPU pipeline diagram](docs/noc_cpu.drawio.svg)

- 4-stage in-order pipeline: IF → ID → EX/MEM → WB
- 32-bit instructions, 32 × 64-bit registers, **SIMD ALU with 8/16/32/64-bit lanes** (logic, add/sub, multiply, shifts, divide/mod, square, square root); DesignWare units for divide and square root
- Branches resolve in ID; per-byte forwarding from WB to both ID and EX handles partial-register writes
- **Branch-target fetch during the stall:** when a branch waits one cycle for a loaded value, IF fetches the branch target and saves the fall-through instruction, so the branch resolves without a flush. This cut the NIC polling loop from 4 to 3 cycles, the sample program from 47 to 43 cycles, and long-wait tests by about 20%, for 65 flip-flops and one mux.

### Network interface (`cardinal_nic`)
- Memory-mapped into the processor's address space: loads and stores with `addr[16:17] = 11` go to the NIC
- Input buffer, output buffer and two status registers; the processor polls status before sending or receiving

## Hotspot experiment

We tested whether moving a heavily targeted ("hotspot") node from the middle of the mesh to its edge or corner changes performance. The table gives the cycle count of the slowest node in each test.

| Test | Node 5 (middle) | Node 1 (edge) | Node 10 (middle) | Node 15 (corner) | Node 0 (corner) |
|---|---|---|---|---|---|
| 3 senders, receiver waits | 1094 | 1094 | 1094 | 1094 | – |
| 3 senders, no wait | 190 | 190 | 196 | 196 | – |
| 15 senders × 4 packets, no wait | 319 | 319 | – | – | 325 |

Location mattered by at most 6 cycles (~3%). How fast the receiver read packets mattered far more. Our next step would be a larger NIC input buffer or a faster receive path, rather than a change of topology.

## Notes and limitations

- **Timing:** the critical path runs from a forwarded value into the 64-bit divider. Synthesis met 15 ns but didn't model wire delay, so the routed design closed at 53 ns.
- **LEC:** the 2,005 aborted points are all registers after the 64-bit divider, square root and multiplier. LEC didn't finish them at light effort, so they are unproven, though no mismatch was found and the gate-level simulations pass.
- **Area:** the 16 processors take about 92% of the cell area, and the EX/MEM stage (ALU, multiply, divide, square root) is 86% of each processor. The mesh is 7.1%.

## What I'd improve

- **Multi-cycle, shared divide and square-root units.** Each processor has 15 of each (one per lane width), while an instruction uses only one width. Sharing them should cut area and take the divider off the critical path.
- **Power:** hold unused arithmetic-unit inputs steady and clock-gate idle blocks. Switching power rose from 4.4 mW in synthesis to 115.5 mW after routing.
- **Wire-load models in synthesis**, so timing targets match what place-and-route can actually reach.

## My contribution
- Designed X, Y, Z modules (`rtl/router.v`, ...)
- Partner: [Daichi Zhang] — handled ...

## My contribution

<!-- TODO: fill in exactly what you built. Example structure: -->
- **Parker Chang:** [e.g. NIC, processor pipeline, hazard/forwarding logic]
- **Daichi Zhang:** [e.g. Routing logic, branch-target-fetch change]

## Repository layout

| Folder | Contents |
|---|---|
| `router_phase1/` | Mesh router and 4×4 mesh RTL + testbenches |
| `processor_phase2/` | Cardinal processor RTL + regression testbench |
| `cmp_phase3/` | NIC and full 16-node CMP integration + tests |
| `phase4/` | Final RTL, synthesis/STA/LEC/P&R scripts, and test programs |
| `docs/` | Block diagrams |

## Running it

Requires Cadence NC-Sim, Synopsys Design Compiler/PrimeTime, Cadence Conformal and Innovus (originally run on USC servers).

```bash
cd phase4
make test      # RTL simulation of the sample program
make syn       # synthesis (Design Compiler)
make sta       # static timing (PrimeTime)
make test_syn  # gate-level simulation with SDF
make lec       # equivalence check (Conformal)
make pnr       # place and route (Innovus)
```
