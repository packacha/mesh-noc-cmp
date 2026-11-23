// ===========================================================================
// EE577B Project Phase 4 - Conformal LEC: RTL (golden) versus the
// synthesized netlist (revised). Course flow.
//
//   csh -f -c 'source setup_v1721.csh; make lec'        -> lec/lec_report1.txt
//   csh -f -c 'source setup_v1721.csh; make lec_err'    -> lec/lec_report2.txt
//
// The makefile runs
//   lec -L -NOGui -Dofile scripts/lec_cardinal_cmp.do -LOGfile lec/lec_report1.txt
// with the environment variable LEC_REVISED naming the netlist
// (netlist/cardinal_cmp.syn.v, or lec/cardinal_cmp.syn_err.v for lec_err).
// "-L" selects the Conformal_Asic license (plain "lec" asks for an
// unlicensed product on the vlab servers).
// ===========================================================================

// Conformal's built-in DesignWare models for DW_div, DW_sqrt, ...
// (do not read the Synopsys simulation models into Conformal).
set dw definition -builtin_only

// Liberty description of the cells (the Verilog cell model of DFFSR has an
// inverted internal state that Conformal can map with the wrong phase).
read library /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files/gscl45nm.lib -liberty -both

// Golden: every RTL file of the design. Revised: the gate-level netlist.
read design ./design/*.v -verilog -golden -root cardinal_cmp
read design $LEC_REVISED -verilog -revised -root cardinal_cmp

// A blank report means that neither design contains a black box.
report black box -both

// Design Compiler removes registers with a constant value and merges
// equivalent registers; let Conformal model that.
set flatten model -seq_constant
set flatten model -seq_redundant

set system mode lec
report unmapped points -summary

// Two passes (about 40 minutes for the 16-node chip with 8 threads).
//
// Pass 1: the mesh and the NICs with the default effort. They are proven
// in seconds; with light effort most router buffer registers would end as
// Abort. The patterns are instance paths of cardinal_cmp: the mesh instance
// of the template is "mesh"; change "/nic*" if your NIC instances have
// other names (a pattern that matches nothing only gives a warning).
add compared points /mesh/* /nic* -golden
compare -threads 8
//
// Pass 2: everything else (the processors and the primary outputs) with
// light effort; the points of pass 1 keep their result. With the default
// effort Conformal works for hours on the compare points whose logic cones
// contain the 64-bit dividers, square roots and multipliers of the ALU: the
// ALU result register and, through the forwarding and branch logic, the
// instruction and PC registers. With light effort those points end as
// "Abort" (neither proven nor disproven) and every other point is proven.
// Aborted points are not errors: explain them in lec_report1_summary.txt.
// A Non-equivalent point is an error.
add compared points -all
compare -effort light -threads 8
report compare data -summary
report compare data -class nonequivalent
report compare data -class abort -summary
report compare data -class abort
report verification
usage
exit -force
