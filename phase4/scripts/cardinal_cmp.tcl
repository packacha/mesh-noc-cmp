######################################################################
# EE577B Project Phase 4 - Design Compiler synthesis of cardinal_cmp
# (course flow, the same in the student and the TA package)
#
#   csh -f -c 'source setup_v1721.csh; make syn'
#   csh -f -c 'source setup_v1721.csh; make syn CLOCK_PERIOD=12'
#
# Environment variables (set by the makefile):
#   CLOCK_PERIOD   clock period in ns (default 15.0)
#   SYN_STRATEGY   bottomup (default) or flat
#   SYN_COMPILE    compile (default) or compile_ultra
#   SYN_MAX_TRAN   max_transition design rule in ns (default 0.5, 0 = none)
#   SYN_MAX_FANOUT max_fanout design rule (default 16, 0 = none)
#
# Constraints required by the handout:
#   input delay = output delay = 1 ns, clock latency = 0.5 ns.
# Design rules added by this script: max_transition 0.5 ns, max_fanout 16.
# The library has no transition limits and Design Compiler sees no wire
# load, so without them the netlist keeps nets with hundreds of loads (up
# to 31 pF after placement), and the placed design is several times slower
# than the synthesis report. With them, synthesis is also faster.
#
# Strategy "bottomup" (compile-once-don't-touch, Design Compiler User
# Guide, "Compile Strategies"): cardinal_cpu and cardinal_nic are mapped
# once each, marked dont_touch, and shared by the sixteen instances; the
# top-level compile then maps the mesh and the glue logic. The netlist is
# uniquified before it is written, so Innovus and Conformal see sixteen
# separate copies. Strategy "flat" uniquifies first and compiles the whole
# chip top-down (about 16 times longer).
#
# Outputs:
#   netlist/cardinal_cmp.syn.v    gate-level netlist
#   netlist/cardinal_cmp.syn.sdc  constraints for PrimeTime and Innovus
#   report/cardinal_cmp.area, .timing, .power, .check_design, .qor, ...
######################################################################
set design_name cardinal_cmp

proc env_or {name default} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default
}
set clock_period [env_or CLOCK_PERIOD 15.0]
set strategy     [env_or SYN_STRATEGY bottomup]
set compile_cmd  [env_or SYN_COMPILE compile]
set io_delay     1.0
set clk_latency  0.5
set max_transition [env_or SYN_MAX_TRAN 0.5]
set max_fanout     [env_or SYN_MAX_FANOUT 16]

if {[info exists env(OSU45_LIB_DIR)]} {
    set osu45_lib_dir $env(OSU45_LIB_DIR)
} else {
    set osu45_lib_dir /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files
}
if {![info exists env(SYNOPSYS_DC)]} {
    error "SYNOPSYS_DC is not set. Source setup_v1721.csh first."
}
if {![file readable [file join $osu45_lib_dir gscl45nm.db]]} {
    error "Cannot read gscl45nm.db from $osu45_lib_dir"
}

set search_path       [list . $osu45_lib_dir $env(SYNOPSYS_DC)/libraries/syn]
set target_library    [list gscl45nm.db]
set synthetic_library [list dw_foundation.sldb standard.sldb]
set link_library      [list * gscl45nm.db dw_foundation.sldb standard.sldb]

# The OSU library has no tie cells: let DC drive constants from logic.
set_app_var compile_seqmap_propagate_constants false
set verilogout_no_tri true

file mkdir report netlist
file delete -force ./.dc_work
file mkdir ./.dc_work
define_design_lib WORK -path ./.dc_work

echo "PHASE4 SYN: period=$clock_period strategy=$strategy compile=$compile_cmd"

######################################################################
# Read the RTL. The DesignWare components (DW_div, DW_sqrt, ...) are
# resolved from dw_foundation.sldb; do not read the simulation models.
######################################################################
analyze -format verilog [lsort [glob ./design/*.v]]
elaborate $design_name
current_design $design_name
link

# Library bug: gscl45nm.db gives the outputs of AOI21X1, AOI22X1, DFFSR,
# NAND2X1, NAND3X1, NOR2X1 and TBUFX1 a max_capacitance of 0, so every net
# they drive "violates" max_capacitance. Design Compiler then spends a long
# time on design-rule fixing that cannot succeed and report_constraint
# lists most nets of the chip. Remove these zero limits from the library in
# memory (the files are not changed). Innovus reports the same nets as
# max_cap DRVs (the TLF has Load_Limit 0) and leaves them alone.
set zero_cap_pins 0
foreach_in_collection p [get_lib_pins -quiet gscl45nm/*/*] {
    set mc [get_attribute -quiet $p max_capacitance]
    if {$mc ne "" && $mc == 0.0} {
        remove_attribute $p max_capacitance
        incr zero_cap_pins
    }
}
echo "PHASE4 SYN: removed max_capacitance 0 from $zero_cap_pins library pins"

# Constraint procedure, applied to every design that is compiled.
proc apply_constraints {period io_delay latency} {
    set clk_port [get_ports -quiet clk]
    if {[sizeof_collection $clk_port] == 0} {
        error "current design has no port clk"
    }
    create_clock -name clk -period $period -waveform [list 0 [expr {$period / 2.0}]] $clk_port
    set_clock_latency $latency [get_clocks clk]
    set_input_delay  $io_delay -clock clk [remove_from_collection [all_inputs] $clk_port]
    set_output_delay $io_delay -clock clk [all_outputs]
    # Design rules (the library defines no max_transition): without them
    # the netlist keeps nets with hundreds of loads, which become very slow
    # once Innovus adds the wires.
    if {$::max_transition > 0} { set_max_transition $::max_transition [current_design] }
    if {$::max_fanout > 0}     { set_max_fanout     $::max_fanout     [current_design] }
}

redirect -file report/${design_name}.check_design {check_design}
redirect -file report/${design_name}.latches {
    echo "Level-sensitive (latch) cells after elaboration:"
    echo [sizeof_collection [all_registers -level_sensitive]]
    echo "Edge-triggered cells after elaboration:"
    echo [sizeof_collection [all_registers -edge_triggered]]
}

set t0 [clock seconds]
if {$strategy eq "bottomup"} {
    # 1. Processor: mapped once, shared by the sixteen instances.
    current_design cardinal_cpu
    link
    apply_constraints $clock_period $io_delay $clk_latency
    eval $compile_cmd
    redirect -file report/cardinal_cpu.timing {report_timing -max_paths 5}
    redirect -file report/cardinal_cpu.area   {report_area}
    set_dont_touch [get_designs cardinal_cpu] true
    echo "PHASE4 SYN: cardinal_cpu done after [expr {[clock seconds] - $t0}] s"

    # 2. NIC: mapped once.
    current_design cardinal_nic
    link
    apply_constraints $clock_period $io_delay $clk_latency
    eval $compile_cmd
    set_dont_touch [get_designs cardinal_nic] true
    echo "PHASE4 SYN: cardinal_nic done after [expr {[clock seconds] - $t0}] s"

    # 3. Top level: maps the mesh (sixteen routers) and the glue.
    current_design $design_name
    link
    apply_constraints $clock_period $io_delay $clk_latency
    eval $compile_cmd
} else {
    current_design $design_name
    uniquify
    link
    apply_constraints $clock_period $io_delay $clk_latency
    eval $compile_cmd
}
echo "PHASE4 SYN: compile done after [expr {[clock seconds] - $t0}] s"

current_design $design_name
# Reports on the complete chip (cpu/nic are still shared here).
redirect -file report/${design_name}.timing {report_timing -max_paths 10 -nworst 1}
redirect -file report/${design_name}.area   {report_area}
redirect -file report/${design_name}.area_hier {report_area -hierarchy}
redirect -file report/${design_name}.power  {report_power}
redirect -file report/${design_name}.qor    {report_qor}
redirect -file report/${design_name}.constraints {report_constraint -all_violators}
redirect -file report/${design_name}.latches_mapped {
    echo "Level-sensitive (latch) cells after compile:"
    echo [sizeof_collection [all_registers -level_sensitive]]
    echo "Edge-triggered cells after compile:"
    echo [sizeof_collection [all_registers -edge_triggered]]
}

# Uniquify the shared processors and NICs (no re-optimization) so that the
# netlist holds sixteen separate copies.
if {$strategy eq "bottomup"} {
    set_dont_touch [get_designs cardinal_cpu*] false
    set_dont_touch [get_designs cardinal_nic*] false
    uniquify -force
    link
}

change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output netlist/${design_name}.syn.v
# The SDF for the post-synthesis simulation is written by PrimeTime
# (make sdf, scripts/sdf_from_netlist.tcl): the SDF of write_sdf here has
# edge-specific XOR/MUX arcs that NC-Sim cannot annotate to gscl45nm.v.
write_sdc netlist/${design_name}.syn.sdc
write -format ddc -hierarchy -output netlist/${design_name}.syn.ddc

# Area-delay product summary (um^2 * ns), used by the grading script.
redirect -variable area_rpt {report_area}
set total_area 0.0
regexp {Total cell area:\s+([0-9.]+)} $area_rpt -> total_area
set wns 0.0
set worst [get_timing_paths -max_paths 1]
if {[sizeof_collection $worst] > 0} { set wns [get_attribute $worst slack] }
set achieved [expr {$clock_period - ($wns < 0 ? $wns : 0.0)}]
redirect -file report/${design_name}.summary {
    echo "clock_period_ns      $clock_period"
    echo "worst_slack_ns       $wns"
    echo "achieved_period_ns   $achieved"
    echo "total_cell_area_um2  $total_area"
    echo "area_delay_product   [expr {$total_area * $achieved}]"
    echo "strategy             $strategy"
    echo "compile_command      $compile_cmd"
    echo "runtime_s            [expr {[clock seconds] - $t0}]"
}
echo "PHASE4 SYN: finished after [expr {[clock seconds] - $t0}] s"
quit
