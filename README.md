# 16-Node Mesh NoC Chip Multiprocessor
4×4 mesh network-on-chip with XY routing connecting 16 pipelined CPU nodes, in Verilog.
*USC EE577B, Fall 2026 · 2-person team*
Parker Chang and Daichi Zhang


![Top NoC Block diagram](noc_top_level.png)
![CPU Block diagram](noc_cpu.png)
![Router Block diagram](noc_router.png)


## Results
| Metric | Value |
|---|---|
| Nodes | 16 (4×4 mesh) |
| Routing | XY, dimension-ordered |
| Fmax / area / tests passed | ... |

## My contribution
- Designed X, Y, Z modules (`rtl/router.v`, ...)
- Partner: [Daichi Zhang] — handled ...

## Architecture
2–4 short paragraphs: router pipeline, flow control, CPU node pipeline, hazard handling.

## Verification
How you tested it: testbenches, test programs, what passed. Add a waveform screenshot.

## Repo layout
rtl/  tb/  scripts/  docs/

## Running it
Tool + command, e.g. `vsim -do run.do`

## What I'd improve
1–3 bullets.
