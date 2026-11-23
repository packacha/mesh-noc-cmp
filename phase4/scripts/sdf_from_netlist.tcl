#############################################################################
# EE577B Project Phase 4 - write the SDF for the post-synthesis simulation
# with PrimeTime (make sdf; make test_syn runs it when needed).
#
#   SDF_NETLIST=<netlist> SDF_SDC=<sdc> SDF_OUT=<sdf> pt_shell -f scripts/sdf_from_netlist.tcl
#
# Why not the SDF of Design Compiler: DC writes edge-specific delays for the
# non-unate arcs of XOR2X1, XNOR2X1 and MUX2X1, for example
#     (IOPATH (posedge A) Y ...) (IOPATH (negedge A) Y ...)
# while the Verilog cell models (gscl45nm.v) declare (A *> Y). NC-Sim cannot
# annotate those arcs (*W,SDFNEP) and keeps the default delays of the cell
# models, about 0.37 ns instead of 0.05 ns. Long XOR chains (adders,
# dividers, square root) then take much longer in the simulation than in the
# timing reports, and a netlist that meets timing fails in simulation.
# PrimeTime writes the same cell delays (same library, same loads, no wire
# load model) and can merge the edges (-no_edge). -no_net_delays leaves out
# the interconnect delays, which are all 0 before layout (no wire load
# model), and makes the file about half as large.
#############################################################################
proc env_or {name default} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default
}
set netlist [env_or SDF_NETLIST netlist/cardinal_cmp.syn.v]
set sdc     [env_or SDF_SDC     ""]
set out     [env_or SDF_OUT     netlist/cardinal_cmp.syn.pt.sdf]
set lib_dir [env_or OSU45_LIB_DIR /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files]
set search_path [list . $lib_dir]
set link_path   [list * gscl45nm.db]
read_verilog $netlist
link_design cardinal_cmp
if {$sdc ne "" && [file readable $sdc]} { read_sdc $sdc }
write_sdf -version 2.1 -context verilog -significant_digits 3 -no_edge -no_net_delays \
    -no_negative_values {cell_delays timing_checks} $out
quit
