# EE577B Project Phase 4: Synthesis, Layout and Verification of the Cardinal CMP

This directory is the framework for Phase 4. You take your Phase 3
16-node chip multiprocessor (`cardinal_cmp`: sixteen processors, sixteen
NICs and your 4x4 mesh) through the ASIC flow of the handout:

1. synthesis with Design Compiler (minimize area x clock period),
2. static timing analysis with PrimeTime (slack histogram),
3. post-synthesis simulation of the netlist with SDF back-annotation,
4. logic equivalence checking with Conformal (and the non-equivalence
   experiment),
5. place and route with Innovus: timing analysis before CTS, after CTS and
   after routing, and a report with layout screenshots of every stage.

The handout (`Project_phase_IV_handout_mesh.pdf`) is the assignment. This
README describes the framework: files, make targets, scripts and the
outputs that you submit. The 2023 handout was written for a 4-node ring and
for older tools; the mesh-edition handout and this README replace it. Where
the two differ, this README applies.

## Contents

| Path | Description |
|---|---|
| `design/` | Empty. Copy your Phase 3 RTL here: `cardinal_cmp.v`, your processor, your NIC and your mesh (every synthesizable file, directly in `design/`: the synthesis and LEC scripts read `design/*.v`, not subdirectories). No testbench, no memory model. |
| `include/imem.v`, `include/dmem.v` | Memory models (unchanged since Phase 2). Part of the testbench, not of the design. Do not modify. |
| `tb/tb_cardinal_cmp.v` | Testbench for the RTL and the synthesized netlist (the Phase 3 `tb_cmp.v` with SDF annotation, a clock-period parameter and a 1 ns input delay, see "Testbench"). |
| `scripts/cardinal_cmp.tcl` | Design Compiler script (constraints of the handout, design rules, bottom-up compile, reports, netlist, SDC). |
| `scripts/sta_cardinal_cmp.tcl` | PrimeTime script (timing report, endpoint slack histogram). |
| `scripts/sdf_from_netlist.tcl` | PrimeTime script that writes the SDF for the gate-level simulation (`make sdf`). |
| `scripts/lec_cardinal_cmp.do` | Conformal LEC dofile (RTL versus netlist). |
| `scripts/cardinal_cmp_pnr.tcl` | Innovus script (the steps of the Innovus tutorial in batch mode, plus power rings and design-rule fixing). |
| `scripts/Default.view` | Innovus MMMC view file (timing library, constraint file). |
| `scripts/runscript*.tcl` | NC-Sim run scripts. |
| `tools/make_pnr_sdc.py` | Writes the Innovus constraint file from the synthesis SDC with the place-and-route clock period (`make pnr` calls it). |
| `tools/make_pnr_report.py` | Collects `pnr/pnrReport.txt` from the Innovus reports (`make pnr_report`). |
| `cmp_test.*`, `expected_dmem.N.dump` | The Phase 3 sample program and its expected dumps. |
| `makefile`, `cds.lib`, `hdl.var` | The flow. |
| `setup_v1721.csh` | Tool environment for every step (NC-Sim, Design Compiler, PrimeTime, Conformal, Innovus). |

Directories created by the flow: `netlist/`, `report/`, `sta/`, `lec/`,
`pnr/`, `timingReports/`, `clock_report/`, `dumps/`, and the simulation
libraries `work_rtl/`, `work_syn/` (removed by `make clean`).

## Environment

Run everything on the vlab servers (viterbi-scf02) from your home
directory. `/tmp` is small (a few GB) and the netlists, SDF files and the
Innovus database of a 16-node design take several GB.

From the C shell:

```csh
source setup_v1721.csh
make test
```

From bash:

```bash
csh -f -c 'source setup_v1721.csh; make test'
```

| Step | Tool (version) | Command used by the makefile |
|---|---|---|
| Simulation | Cadence NC-Sim (Incisive 15.20) | `ncvlog`, `ncelab`, `ncsim` |
| Synthesis | Synopsys Design Compiler Y-2026.03 | `dc_shell` |
| Static timing | Synopsys PrimeTime Y-2026.03-SP2 | `pt_shell` |
| Equivalence | Cadence Conformal 25.2 | `lec -L` (plain `lec` asks for a product the course license does not have) |
| Place and route | Cadence Innovus 25.1 | `innovus -no_gui` |

Standard-cell library (NCSU FreePDK 45 nm, OSU cells), the same files as in
Homework 4 and prelab 4:

```
/tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files/
    gscl45nm.db     Design Compiler, PrimeTime
    gscl45nm.lib    Conformal
    gscl45nm.v      gate-level simulation
    gscl45nm.lef    Innovus (LEF Files)
    gscl45nm.tlf    Innovus (Common Timing Libraries)
    gds2_encounter.map   GDSII layer map (gscl45nm.map in prelab 4)
```

Old paths that no longer exist: `/home/scf-22/ee577/NCSU45PDK/...`,
`/usr/local/synopsys/...`, `/usr/local/cadence/...`, `setup_v1908.csh`.

## Getting started

1. Copy your Phase 3 design files into `design/`, all in that directory
   (no subdirectories), and keep the fixed `cardinal_cmp` header. Fix
   everything the Phase 3 grading reported.
2. `make test` runs the RTL with the sample program and must print
   `TEST PASSED`. The default clock is 15 ns; `make test CLOCK_PERIOD=4`
   repeats the Phase 3 run.
3. Make sure the RTL is synthesizable before you start Design Compiler: no
   `initial` blocks or delays in `design/`, no latches, every register
   cleared by `reset` (a gate-level netlist starts with every flip-flop at
   `x`; a register without reset can keep `x` values in the netlist
   simulation even if the RTL simulation works), no `include` of
   DesignWare simulation models (Design Compiler takes `DW_div` and the
   other components from its own library).

## Make targets

| Command | What it does | Main outputs |
|---|---|---|
| `make test` | RTL simulation of the sample program | `report/rtl_sim.log`, `dumps/` |
| `make syn CLOCK_PERIOD=<ns>` | Design Compiler | `netlist/cardinal_cmp.syn.v`, `.syn.sdc`, `.syn.ddc`, `report/cardinal_cmp.*`, `report/dc.log` |
| `make sta` | PrimeTime on the netlist and the SDC | `sta/cardinal_cmp_syn.timing`, `.histogram`, `.summary` |
| `make sdf` | PrimeTime writes the SDF of the netlist (see Step 3) | `netlist/cardinal_cmp.syn.sdf` |
| `make test_syn CLOCK_PERIOD=<ns>` | Netlist + SDF simulation of the sample program (runs `make sdf` first if needed) | `report/syn_sim.log`, `report/syn_sdf.log` |
| `make lec` | Conformal, RTL versus `netlist/cardinal_cmp.syn.v` | `lec/lec_report1.txt` |
| `make lec_err` | Conformal, RTL versus `lec/cardinal_cmp.syn_err.v` (you create that file) | `lec/lec_report2.txt` |
| `make pnr [PNR_PERIOD=<ns>] [PNR_UTIL=0.6] [PNR_STOP=<stage>] [PNR_START=<stage>]` | Innovus; saves the database after every stage | `pnr/`, `timingReports/`, `clock_report/`, `summaryReport.rpt` |
| `make pnr_report` | Collects the Innovus reports | `pnr/pnrReport.txt` |
| `make pnr_gui` | Opens a saved stage in the Innovus GUI (`PNR_STAGE=floorplan`, `place`, `cts`, `route`, `final`; default `final`) | |
| `make clean` | Removes the simulation libraries and tool scratch files | keeps `netlist/`, `report/`, `sta/`, `lec/`, `pnr/` |

Use the same `CLOCK_PERIOD` for `make syn` and `make test_syn`. Other
program sets run as in Phase 3:

```bash
make test_syn CLOCK_PERIOD=12 PREFIX=tests/my_test EXPECTED=tests/my_expected UNORDERED=5:7
```

## Step 1: synthesis (`make syn`)

`scripts/cardinal_cmp.tcl` applies the constraints of the handout:

```tcl
create_clock -name clk -period $clock_period [get_ports clk]
set_clock_latency 0.5 [get_clocks clk]
set_input_delay  1.0 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay 1.0 -clock clk [all_outputs]
```

The script also sets two design rules, `set_max_transition 0.5` and
`set_max_fanout 16` (`SYN_MAX_TRAN`, `SYN_MAX_FANOUT`): the library has no
transition limits and Design Compiler sees no wire load, so without them
the netlist keeps nets with hundreds of loads that become very slow after
placement. And it works around a library bug: `gscl45nm.db` gives the
outputs of AOI21X1, AOI22X1, DFFSR, NAND2X1, NAND3X1, NOR2X1 and TBUFX1 a
`max_capacitance` of 0, so every net they drive "violates"; the script
removes these zero limits in memory (the dc.log prints
`removed max_capacitance 0 from 7 library pins`). Innovus reads the same
limits from the TLF and reports those nets as `max_cap` violations, which
you can ignore.

The objective is the minimum **area-delay product**: total cell area
(combinational + noncombinational, `report/cardinal_cmp.area`) times the
delay. The delay is the clock period if the timing is met, otherwise the
clock period minus the (negative) worst slack. `report/cardinal_cmp.summary`
prints both numbers and their product.

Compile strategy. The script compiles `cardinal_cpu` and `cardinal_nic`
once each, marks them `dont_touch` and lets the sixteen instances share
them; the top-level compile then maps the mesh and the glue logic; before
writing, it uniquifies the design so that the netlist has sixteen separate
copies. This is the "compile-once-don't-touch" method of the Design
Compiler User Guide (Chapter "Compile Strategies"). It needs the module
names `cardinal_cpu` and `cardinal_nic` (the fixed Phase 3 headers).
`make syn SYN_STRATEGY=flat` compiles the whole chip top-down (more
optimization across module boundaries, about 16 times longer). You may
change the script (for example `SYN_COMPILE=compile_ultra`, other compile
options, a pipelined divider in your RTL); submit the version that produced
your results.

The processor dominates the area and the critical path. With the
combinational 64-bit `DW_div` of a typical Phase 2 design, one processor is
about 140,000 cells (about 0.37 mm^2), and the clock period is limited to
roughly 15-20 ns; the whole chip is about 2.4 million cells and takes about
one hour to synthesize with the bottom-up script. Pipelined or sequential
dividers (`DW_div_pipe`, `DW_div_seq`) shorten the path; it is your choice
whether the area they add pays off in the product.

Reports: `report/cardinal_cmp.area`, `.timing` (10 worst paths),
`.power`, `.qor`, `.constraints`, `.check_design`, `.latches_mapped` (must
show 0 level-sensitive cells), `cardinal_cpu.timing` and `cardinal_cpu.area`
(the processor alone), `dc.log`.

## Step 2: static timing analysis (`make sta`)

`scripts/sta_cardinal_cmp.tcl` reads the netlist and the SDC written by
Design Compiler (the same constraints), and writes

- `sta/cardinal_cmp_syn.timing`: `report_global_timing`, clock report, the
  worst setup paths and the worst hold paths,
- `sta/cardinal_cmp_syn.histogram`: the endpoint slack histogram (one path
  per endpoint, ten bins between the worst and the best slack) followed by
  the paths of the worst-slack bin,
- `sta/cardinal_cmp_syn.check_timing`: unconstrained paths and other
  constraint problems.

"Error: Library Compiler executable path is not set. (PT-063)" at the start
of the PrimeTime log is harmless. PrimeTime has no text command for the
histogram; the script computes it from `get_timing_paths`. The PrimeTime GUI draws the same histogram:
`pt_shell -gui`, `source scripts/sta_cardinal_cmp.tcl` without the final
`quit`, then Timing > Endpoint Slack (click the leftmost bin to list its
paths). Either form is accepted in the synthesis report.

## Step 3: post-synthesis simulation (`make test_syn`)

`make test_syn CLOCK_PERIOD=<ns>` compiles the cell models
(`gscl45nm.v`), the netlist and `tb/tb_cardinal_cmp.v` with
`SDF_FILE="./netlist/cardinal_cmp.syn.sdf"`, annotates the SDF (messages in
`report/syn_sdf.log`) and runs the sample program. It must print
`TEST PASSED`. Then run at least one more of your Phase 3 program sets.

The SDF is written by PrimeTime (`make sdf`, `scripts/sdf_from_netlist.tcl`),
not by Design Compiler. The cell delays are the same (same library, same
loads, no wire load model), but Design Compiler writes edge-specific delays
for XOR2X1, XNOR2X1 and MUX2X1 (`(IOPATH (posedge A) Y ...)`), which NC-Sim
cannot annotate to the cell models of `gscl45nm.v` (`*W,SDFNEP` in the
elaboration log). Those cells then keep the default delays of the models
(0.37 ns instead of about 0.05 ns), long XOR chains such as dividers and
square roots become several times slower than in the timing report, and a
netlist that meets timing fails in simulation. PrimeTime merges the edges
(`write_sdf -no_edge`) and leaves out the interconnect delays, which are 0
before layout. The file is still about 0.5 GB; do not submit it.

### Testbench

`tb/tb_cardinal_cmp.v` is the Phase 3 basic testbench with four changes:

- `CYCLE_TIME` (ns) is a macro set by the makefile from `CLOCK_PERIOD`.
- With `SDF_FILE` defined, `$sdf_annotate` back-annotates the CMP
  instance.
- The instruction and data words reach the `cardinal_cmp` inputs
  `IN_DELAY` ns (default 1.0, the input delay constraint) after they leave
  the memory models. The data memory is synchronous to the testbench
  clock; a netlist with a clock tree (after place and route) clocks its
  flip-flops later than the testbench clock, and without this delay it
  would see `d_in` change before its clock edge (a hold violation, `x` in
  the simulation). `make test_syn IN_DELAY=...` changes it.
- The module name is the macro `TB_NAME` (default `tb_cardinal_cmp`).

Common problems: `x` values after reset (a register without reset), setup
violations reported by the cell models (`CYCLE_TIME` shorter than the
delay of the design), a design that works in RTL only because of a
simulation race (blocking assignments in clocked blocks).

## Step 4: logic equivalence (`make lec`, `make lec_err`)

`scripts/lec_cardinal_cmp.do` reads the Liberty file of the cells, your
RTL (`design/*.v`, golden) and the netlist (revised), uses Conformal's
built-in DesignWare models (`set dw definition -builtin_only`; do not read
the Synopsys simulation models), maps the key points, compares and reports.
`make lec` writes the complete log to `lec/lec_report1.txt`. Design Compiler removes constant registers and
merges equivalent ones; the dofile tells Conformal to model that
(`set flatten model -seq_constant -seq_redundant`).

The dofile compares in two passes. Pass 1 compares the mesh and the NICs
(instance paths `/mesh/*` and `/nic*`; change the second pattern if your NIC
instances have other names) with the default effort: they are proven in
seconds. Pass 2 compares everything else, the processors and the primary
outputs, with light effort (`compare -effort light -threads 8`). The 64-bit
dividers, square roots and multipliers of the processors are hard for any
equivalence checker: with the default effort Conformal works for many hours
on the compare points whose logic cones contain them. With light effort
those points end as **Abort** (neither proven nor disproven); every other
point is proven. For the TA design the result is about 61,000 equivalent
points, about 1,250 aborted points (the ALU result register of every
processor, and through the forwarding and branch logic some bits of the
instruction and PC registers) and no non-equivalent point, in about 40
minutes. Aborted points are not errors: say in
`lec/lec_report1_summary.txt` which registers they are and why (the log
lists them after `report compare data -class abort`). **Non-equivalent**
points are errors: debug them (`report compare data -class nonequivalent`,
`diagnose`, `report unmapped points`; often the RTL in `design/` is not the
one that was synthesized) and describe what you did in the same file.

For the experiment, copy `netlist/cardinal_cmp.syn.v` to
`lec/cardinal_cmp.syn_err.v` and edit the copy by hand (handout Figure 2):
in module `cardinal_cmp`, declare a new wire (for example `wire n240;`,
any name not yet used in the module), replace `node0_memEn` by the new wire
everywhere it is driven or used inside the module (not in the port list
and not in the `output` declaration), and add

```verilog
INVX1 U_LEC_ERR ( .A(n240), .Y(node0_memEn) );
```

`make lec_err` compares the RTL with this netlist and writes
`lec/lec_report2.txt`; exactly one compare point (the primary output
`node0_memEn`) must be non-equivalent.

## Step 5: place and route (`make pnr`)

`make pnr` writes `pnr/cardinal_cmp_pnr.sdc` (the synthesis SDC with the
clock period `PNR_PERIOD`, default `CLOCK_PERIOD`), copies
`scripts/Default.view` to `pnr/Default.view` and runs
`innovus -no_gui -files scripts/cardinal_cmp_pnr.tcl`. The script follows
the Innovus tutorial of prelab 4:

| Step | Command (GUI menu) | Output |
|---|---|---|
| Import | `init_design` (File > Import Design; LEF `gscl45nm.lef`, MMMC `Default.view` with `gscl45nm.tlf`) | |
| Floorplan | `floorPlan -site CoreSite -r 1.0 $PNR_UTIL 20 20 20 20` (Floorplan > Specify Floorplan) | |
| Power | `addRing`, `addStripe`, `sroute` (not in the tutorial) | |
| Placement | `placeDesign` (Place > Place Standard Cell) | |
| Design rules | `optDesign -preCTS -drv` (buffers overloaded nets) | `timingReports/cardinal_cmp_preCTS_drv*` |
| Pre-CTS timing | `timeDesign -preCTS` (Timing > Report Timing) | `timingReports/cardinal_cmp_preCTS.summary.gz` |
| Clock tree | `ccopt_design` (`clock_opt_design` after full optimization) | `clock_report/clock.report`, `skew_groups.report` |
| Post-CTS timing | `timeDesign -postCTS [-hold]`, `optDesign -postCTS -hold` | `timingReports/cardinal_cmp_postCTS_hold.summary.gz` |
| Routing | `routeDesign` (Route > NanoRoute) | |
| Post-route timing | `timeDesign -postRoute [-hold]` | `timingReports/cardinal_cmp_postRoute*.summary.gz` |
| Reports | `summaryReport` (Design > Report > Summary), `verifyConnectivity`, `verify_drc` | `summaryReport.rpt`, `pnr/*.rpt` |
| Power | `report_power` (Power > Report > Power) | `pnr/cardinal_cmp_pnr.power` |
| Outputs | `saveNetlist`, `streamOut`, `saveDesign` | `pnr/cardinal_cmp.vo.v`, `pnr/cardinal_cmp.gds`, `pnr/cardinal_cmp.enc*` |

The script saves the Innovus database after every stage in `pnr/`
(`PNR_SAVE_STAGES=0` turns this off; about 0.4-0.6 GB per stage for the
16-node chip):

| Stage | Steps | Saved database |
|---|---|---|
| 1 `floorplan` | import, floorplan, power | `pnr/cardinal_cmp_1_floorplan.enc.dat` |
| 2 `place` | placement, design-rule fixing, pre-CTS timing | `pnr/cardinal_cmp_2_place.enc.dat` |
| 3 `cts` | clock tree, post-CTS timing, hold fixing | `pnr/cardinal_cmp_3_cts.enc.dat` |
| 4 `route` | routing, post-route timing | `pnr/cardinal_cmp_4_route.enc.dat` |
| 5 `final` | summary report, power report, fillers, verification, netlist, SDF, GDSII | `pnr/cardinal_cmp.enc.dat` |

`make pnr PNR_STOP=<stage>` stops after a stage (`PNR_STOP=place` gives the
pre-CTS report in about 1.5 hours). `make pnr PNR_START=<stage>` starts at
a stage from the database of the previous stage, for example
`make pnr PNR_START=route` after a failed routing run, without placement
and CTS again. A restarted run keeps the constraints (clock period) of the
saved database; to change `PNR_PERIOD`, start again from the beginning.
Any saved stage can be opened in the GUI: start `innovus` and type
`restoreDesign pnr/cardinal_cmp_3_cts.enc.dat cardinal_cmp`.

Notes:

- Innovus 25.1 has two databases. After full timing optimization
  (`PNR_OPT_PRECTS=1`) only `clock_opt_design` works (`ccopt_design` stops
  with "The input db is PODv2"); after design-rule fixing only, only
  `ccopt_design` works ("current DB is not PODV2 DB"). The script tries one
  and falls back to the other. `clockDesign` of older versions no longer
  exists. Post-route timing needs on-chip-variation analysis
  (`setAnalysisMode -analysisType onChipVariation`, set in the script).
- Innovus removes the buffer trees of the netlist before placement, so the
  timing right after placement (the first `timeDesign`) is very bad; the
  script reports again after design-rule fixing, and that report is the
  one in `cardinal_cmp_preCTS.summary.gz`.
- `**ERROR: (IMPOPT-801) Genus executable not found in PATH` after
  "unsupported library format for CRR" is harmless: an optional
  optimization (critical region resynthesis) needs Genus and a Liberty
  library and is skipped with the TLF library.
- Place and route of 2.4 million cells takes about 6 hours and 31 GB of
  memory with 8 CPUs (the license limit). For the TA design: floorplan 1
  minute, place 89 minutes (placement 62, design-rule fixing 24), cts 108
  minutes, route 145 minutes (routing 55, post-route extraction and timing
  89), final 8 minutes. Run one job at a time, start early, and keep the
  logs (`pnr/innovus.log`, `pnr/innovus.stdout`, whose `PHASE4 PNR` lines
  give the time of every step). If a stage fails, fix the cause and
  restart there with `PNR_START`.
- Expect a much slower clock than in synthesis. Design Compiler sees no
  wires (the library has no wire load model); after placement every net has
  one, and the long arithmetic paths of the processor become several times
  slower (the TA design: 15 ns in synthesis, a critical path of about
  50 ns after placement). After placement the script fixes design rules
  only (`optDesign -preCTS -drv`: buffer trees for overloaded nets, about 25
  minutes for the chip). `make pnr PNR_OPT_PRECTS=1` runs full timing optimization
  instead, which gets close to the synthesis clock but takes many hours on
  the full chip; `PNR_OPT_PRECTS=0` is the plain tutorial flow.
- If the pre-CTS summary shows violating paths, rerun with a slower clock
  (`make pnr PNR_PERIOD=<ns>`). `make pnr PNR_STOP=place` stops after the
  pre-CTS report (placement and design-rule fixing only), to find the period
  quickly. The handout asks for zero violating paths before CTS.
- The summaries list many `max_cap` violations with a limit of 0 (the
  library bug described under Step 1); they are expected.
- The final stage writes the power of the routed design to
  `pnr/cardinal_cmp_pnr.power` (`report_power`, vectorless: activity 0.2 on
  the inputs and the flip-flops; units mW). `report/cardinal_cmp.power` is
  the synthesis power report.
- The three timing analyses and their summaries in `timingReports/`:
  pre-CTS setup (`cardinal_cmp_preCTS.summary.gz`), post-CTS setup and hold
  (`cardinal_cmp_postCTS.summary.gz`, `cardinal_cmp_postCTS_hold.summary.gz`,
  after hold fixing) and post-route setup, the final design
  (`cardinal_cmp_postRoute.summary.gz`). All three must show zero
  violating paths.
- `make pnr_report` collects `pnr/pnrReport.txt` (the four timing
  summaries, clock tree sections, floorplan/placement and wire length of
  `summaryReport.rpt`, total power). Write `pnr/pnrReport_summary.txt`
  yourself.
- `make pnr_gui PNR_STAGE=<stage>` opens the database saved after a stage
  (`floorplan`, `place`, `cts`, `route`, `final`) in the Innovus GUI, for the
  screenshots of the place-and-route report.

### Place-and-route report (`pnr_report.pdf`)

Write `pnr_report.pdf` (the submission guide lists the contents):

- Screenshots of the placement and of the routing for every stage:
  floorplan, place, cts, route and the final design, each with a caption.
  For how to take them, see the TA session recording.
- A timing table, one row per analysis (pre-CTS, post-CTS, post-route),
  with the numbers of the summaries above: setup WNS, TNS, violating paths
  and all paths; hold WNS, TNS and violating paths (post-CTS); DRV counts
  (max_tran, max_cap, max_fanout); density. Below it the P&R clock period
  and the clock insertion delay and skew (`clock_report/skew_groups.report`).
- Power: total, internal, switching and leakage power
  (`pnr/cardinal_cmp_pnr.power`), compared with the synthesis power.
- Area: die and core area, standard-cell area, utilization and density,
  wire length (`summaryReport.rpt`), compared with the synthesis area.
- DRC and connectivity results, what you changed, anomalies.

## Submission

One zip file per team, `FirstName1_LastName1_FirstName2_LastName2.zip`,
made from inside this directory:

```bash
make clean
zip -r FirstName1_LastName1_FirstName2_LastName2.zip . \
    -x "pnr/*.enc*" "pnr/*.gds" "pnr/*.sdf" "netlist/*.sdf" "netlist/*.ddc" "work*"
```

It must contain (handout, Submission lists):

| Part | Files |
|---|---|
| Synthesis | `syn_summary.pdf`; `design/` (final RTL); `tb/tb_cardinal_cmp.v`; `netlist/cardinal_cmp.syn.v`, `netlist/cardinal_cmp.syn.sdc`; `scripts/cardinal_cmp.tcl`, `scripts/sta_cardinal_cmp.tcl`; `report/` (area, timing, power, qor, summary, dc.log, syn_sim.log); `sta/` |
| Equivalence | `lec/lec_report1.txt`, `lec/lec_report2.txt`, `lec/lec_report1_summary.txt`, `lec/cardinal_cmp.syn_err.v` |
| Place and route | `pnr_report.pdf`; `pnr/pnrReport.txt`, `pnr/pnrReport_summary.txt`, `pnr/cardinal_cmp_pnr.power`, `pnr/cardinal_cmp.vo.v`, `pnr/cardinal_cmp_pnr.sdc`, `pnr/Default.view`, `pnr/innovus.log`, `pnr/innovus.stdout`, `scripts/cardinal_cmp_pnr.tcl`, `timingReports/`, `clock_report/`, `summaryReport.rpt` |
| Framework | `makefile` (with your `DW_COMPONENTS`), `include/`, the `cmp_test.*` files |

Do not submit the Innovus databases (`pnr/*.enc*`, every stage), the
GDSII file, the synthesis SDF (`netlist/cardinal_cmp.syn.sdf`, about 1 GB; the TA writes the
SDF of your netlist again with PrimeTime) or the DDC file. The netlist alone
is about 170 MB (40 MB in the zip file). Before you submit, extract the zip file into an empty directory and check that
`make test` and `make test_syn CLOCK_PERIOD=<your period>` work there.
