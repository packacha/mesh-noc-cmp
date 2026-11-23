#############################################################################
# EE577B Project Phase 4 - Innovus place and route of cardinal_cmp
# (course flow; legacy Innovus commands, as in the course
# Innovus tutorial)
#
#   csh -f -c 'source setup_v1721.csh; make pnr'
#
# Inputs (set by the makefile through environment variables):
#   PNR_NETLIST  synthesized netlist      (netlist/cardinal_cmp.syn.v)
#   PNR_TOP      top module               (cardinal_cmp)
#   PNR_VIEW     MMMC view file           (pnr/Default.view, written by make)
#   PNR_UTIL     core utilization         (0.60)
#   PNR_CPUS     CPUs for Innovus         (8, the license limit)
#   PNR_DIR      output directory         (pnr)
#   PNR_OPT_PRECTS  after placement: drv (default) = design-rule fixing only,
#                1 = full timing optimization (many hours on the full chip),
#                0 = nothing (the tutorial flow)
#   PNR_POSTROUTE_HOLD  1: also report post-route hold timing (one more RC
#                extraction, about an hour on the chip)
#   PNR_STOP     stop after a stage: floorplan, place (= preCTS: after
#                the design-rule fixing and the pre-CTS report), cts, route
#   PNR_START    start at a stage (place, cts, route, final) from the
#                database saved at the end of the previous stage; the
#                constraints (clock period) are those of the saved run
#   PNR_SAVE_STAGES  1 (default): save the database after every stage
#   PNR_WRITE_SDF  1: also write the layout SDF pnr/<top>_pnr.sdf (about
#                1 GB; the project has no back-annotated layout simulation,
#                so the default is 0)
#
# Stages and the databases saved in pnr/ (restoreDesign <dir> <top>):
#   1 floorplan  import, floorplan, power        pnr/<top>_1_floorplan.enc.dat
#   2 place      placement, design-rule fixing,  pnr/<top>_2_place.enc.dat
#                pre-CTS timing
#   3 cts        clock tree, post-CTS timing,     pnr/<top>_3_cts.enc.dat
#                hold fixing
#   4 route      routing, post-route timing       pnr/<top>_4_route.enc.dat
#   5 final      reports, power, fillers,         pnr/<top>.enc.dat
#                verification, netlist, GDSII
#
# Steps: import, floorplan, power rings/stripes, placement, pre-CTS timing,
# clock tree synthesis (CCOpt), post-CTS setup/hold timing and hold fixing,
# routing (NanoRoute), post-route timing, verification, reports, power,
# netlist (cardinal_cmp.vo.v) and GDSII.
# Timing reports go to timingReports/, the clock tree report to
# clock_report/, the design summary to summaryReport.rpt.
#############################################################################
proc env_or {name default} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default
}
set top      [env_or PNR_TOP     cardinal_cmp]
set netlist  [env_or PNR_NETLIST netlist/${top}.syn.v]
set view     [env_or PNR_VIEW    pnr/Default.view]
set util     [env_or PNR_UTIL    0.60]
set cpus     [env_or PNR_CPUS    8]
set out      [env_or PNR_DIR     pnr]
set lib_dir  [env_or OSU45_LIB_DIR /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files]
set prefix   $top

file mkdir $out timingReports clock_report
set t0 [clock seconds]
proc stamp {msg} {
    global t0
    puts "PHASE4 PNR: $msg ([expr {[clock seconds] - $t0}] s)"
}

setMultiCpuUsage -localCpu $cpus

#----------------------------------------------------------------------------
# Stages: where to start, where to stop, saving the database after each one
#----------------------------------------------------------------------------
set stages {floorplan place cts route final}
proc stage_index {name} {
    global stages
    if {$name in {preCTS preCTSopt}} { set name place }
    set i [lsearch -exact $stages $name]
    if {$i < 0} { error "unknown stage '$name' (use one of: $stages)" }
    return $i
}
set start_i [stage_index [env_or PNR_START floorplan]]
set stop_i  [stage_index [env_or PNR_STOP  final]]
# Database saved at the end of stage i (0-based): pnr/<top>_<i+1>_<name>.enc
proc stage_db {i} {
    global out top stages
    return $out/${top}_[expr {$i + 1}]_[lindex $stages $i].enc
}
# End of stage i: save the database, stop here if PNR_STOP asks for it
proc end_stage {i} {
    global stages stop_i
    set name [lindex $stages $i]
    if {[env_or PNR_SAVE_STAGES 1]} {
        saveDesign [stage_db $i]
        stamp "stage $name saved in [stage_db $i].dat"
    }
    if {$i == $stop_i} {
        summaryReport -noHtml -outfile summaryReport.rpt
        stamp "stopped after stage $name (PNR_STOP)"
        exit
    }
}

if {$start_i > 0} {
    # PNR_START: continue from the database of the previous stage
    set db [stage_db [expr {$start_i - 1}]]
    if {![file isdirectory $db.dat]} {
        error "PNR_START=[lindex $stages $start_i] needs $db.dat (run the earlier stages first)"
    }
    restoreDesign $db.dat $top
    setDesignMode -process 45
    stamp "restored $db.dat, starting at stage [lindex $stages $start_i]"
}

if {$start_i <= 0} {
#----------------------------------------------------------------------------
# 1. Import (File > Import Design)
#----------------------------------------------------------------------------
set init_verilog   $netlist
set init_top_cell  $top
set init_lef_file  $lib_dir/gscl45nm.lef
set init_mmmc_file $view
set init_pwr_net   vdd
set init_gnd_net   gnd
init_design
setDesignMode -process 45
# Note: optDesign/clock_opt_design print "**ERROR: (IMPOPT-801) Genus
# executable not found" after "unsupported library format for CRR". Critical
# Region Resynthesis (CRR) needs Genus and a Liberty library; with the TLF
# library Innovus skips it and continues. The message is harmless.
stamp "init_design done"

globalNetConnect vdd -type pgpin -pin vdd -inst * -override
globalNetConnect gnd -type pgpin -pin gnd -inst * -override
globalNetConnect vdd -type tiehi -inst * -override
globalNetConnect gnd -type tielo -inst * -override

#----------------------------------------------------------------------------
# 2. Floorplan (Floorplan > Specify Floorplan): square core, utilization
#    $util, 20 um between the core and the die boundary for the rings.
#----------------------------------------------------------------------------
floorPlan -site CoreSite -r 1.0 $util 20 20 20 20
set core_w [dbGet top.fPlan.coreBox_sizex]
set core_h [dbGet top.fPlan.coreBox_sizey]
puts "PHASE4 PNR: core [format %.1f $core_w] x [format %.1f $core_h] um"

#----------------------------------------------------------------------------
# 3. Power: core rings on metal9/metal10, vertical metal8 stripes, and the
#    standard-cell rails (follow pins) connected by sroute.
#----------------------------------------------------------------------------
addRing -nets {gnd vdd} -type core_rings -follow core \
    -layer {top metal9 bottom metal9 left metal10 right metal10} \
    -width {top 3 bottom 3 left 3 right 3} \
    -spacing {top 1.5 bottom 1.5 left 1.5 right 1.5} \
    -offset {top 2 bottom 2 left 2 right 2}
set stripe_pitch [expr {$core_w > 400 ? 150.0 : 40.0}]
addStripe -nets {gnd vdd} -layer metal8 -direction vertical -width 1.6 -spacing 1.6 \
    -set_to_set_distance $stripe_pitch -start_from left -start_offset [expr {$stripe_pitch / 2.0}]
sroute -connect {corePin} -nets {gnd vdd} -layerChangeRange {metal1 metal8} \
    -corePinTarget {ring stripe} -allowJogging 1 -allowLayerChange 1
stamp "power done"
end_stage 0
}

if {$start_i <= 1} {
#----------------------------------------------------------------------------
# 4. Placement (Place > Place Standard Cell). The I/O pins are placed by
#    the global placer next to the cells they connect to.
#----------------------------------------------------------------------------
setPlaceMode -place_global_place_io_pins true
placeDesign
stamp "placeDesign done"

#----------------------------------------------------------------------------
# 5. Pre-CTS timing (Timing > Report Timing, Pre-CTS, Setup)
#    -> timingReports/cardinal_cmp_preCTS.summary(.gz): copy into pnrReport.txt
#----------------------------------------------------------------------------
timeDesign -preCTS -idealClock -pathReports -drvReports -slackReports \
    -numPaths 50 -prefix ${prefix}_preCTS -outDir timingReports
stamp "preCTS timing done"
set opt_mode [env_or PNR_OPT_PRECTS drv]
if {$opt_mode eq "drv"} {
    # Design-rule fixing only (buffer trees for overloaded nets, upsizing):
    # minutes instead of hours, and most of the timing gain.
    optDesign -preCTS -drv -prefix ${prefix}_preCTS_drv -outDir timingReports
    timeDesign -preCTS -idealClock -pathReports -drvReports -slackReports \
        -numPaths 50 -prefix ${prefix}_preCTS -outDir timingReports
    stamp "preCTS DRV fixing done"
} elseif {$opt_mode} {
    optDesign -preCTS -prefix ${prefix}_preCTS_opt -outDir timingReports
    timeDesign -preCTS -idealClock -pathReports -drvReports -slackReports \
        -numPaths 50 -prefix ${prefix}_preCTS -outDir timingReports
    stamp "preCTS optimization done"
}
# make pnr PNR_STOP=place (or preCTS) stops here: placement, design-rule
# fixing and the pre-CTS report only, for quick trials of the clock period
# and the utilization
end_stage 1
}

if {$start_i <= 2} {
#----------------------------------------------------------------------------
# 6. Clock tree synthesis (CCOpt). The OSU library has three clock buffers
#    and four inverters.
#----------------------------------------------------------------------------
set_ccopt_property buffer_cells   {CLKBUF1 CLKBUF2 CLKBUF3 BUFX2 BUFX4}
set_ccopt_property inverter_cells {INVX1 INVX2 INVX4 INVX8}
create_ccopt_clock_tree_spec -file $out/ccopt.spec
# Innovus 25.1 has two databases. After full timing optimization
# (optDesign -preCTS, PNR_OPT_PRECTS=1) the design is in the new PODv2
# database, where ccopt_design stops with "The input db is PODv2. Please try
# clock_opt_design". After placement and design-rule fixing only (the
# default) it is not, and clock_opt_design stops with "current DB is not
# PODV2 DB". Use whichever the database accepts.
if {[catch {clock_opt_design} msg]} {
    puts "PHASE4 PNR: clock_opt_design not available ($msg); using ccopt_design"
    ccopt_design
}
stamp "clock tree synthesis done"
report_ccopt_clock_trees -file clock_report/clock.report
report_ccopt_skew_groups -file clock_report/skew_groups.report
# Post-CTS hold summary -> timingReports/cardinal_cmp_postCTS_hold.summary(.gz)
timeDesign -postCTS -pathReports -drvReports -slackReports -numPaths 50 \
    -prefix ${prefix}_postCTS -outDir timingReports
timeDesign -postCTS -hold -pathReports -slackReports -numPaths 50 \
    -prefix ${prefix}_postCTS -outDir timingReports
if {[env_or PNR_FIX_HOLD 1]} {
    optDesign -postCTS -hold -prefix ${prefix}_postCTS_hold_opt -outDir timingReports
    timeDesign -postCTS -hold -pathReports -slackReports -numPaths 50 \
        -prefix ${prefix}_postCTS -outDir timingReports
}
stamp "postCTS timing done"
end_stage 2
}

if {$start_i <= 3} {
#----------------------------------------------------------------------------
# 7. Routing (Route > NanoRoute)
#----------------------------------------------------------------------------
setNanoRouteMode -routeWithTimingDriven true -routeWithSiDriven false
routeDesign -globalDetail
stamp "routeDesign done"
# Post-route timing and optimization require on-chip-variation analysis
# (IMPOPT-7027 otherwise).
setAnalysisMode -analysisType onChipVariation -cppr both
setExtractRCMode -engine postRoute
# (timeDesign -postRoute runs the RC extraction itself; a separate extractRC
# would extract the 2.5 million nets twice, about one hour each.)
timeDesign -postRoute -pathReports -drvReports -slackReports -numPaths 50 \
    -prefix ${prefix}_postRoute -outDir timingReports
# Every post-route timeDesign extracts the RC of all nets again (about one
# hour for the 16-node chip). The handout does not ask for post-route hold
# timing (hold is checked after CTS), so it is off by default.
if {[env_or PNR_POSTROUTE_HOLD 0]} {
    timeDesign -postRoute -hold -pathReports -slackReports -numPaths 50 \
        -prefix ${prefix}_postRoute -outDir timingReports
}
stamp "postRoute timing done"
end_stage 3
}

#----------------------------------------------------------------------------
# Final stage (always runs)
#----------------------------------------------------------------------------
setAnalysisMode -analysisType onChipVariation -cppr both
#----------------------------------------------------------------------------
# 8. Verification and reports (Design > Report > Summary)
#----------------------------------------------------------------------------
# Design > Report > Summary -> summaryReport.rpt (before the filler cells,
# so that the density figures count only the logic cells)
summaryReport -noHtml -outfile summaryReport.rpt
reportGateCount -level 0 -outfile $out/${top}.gatecount
# Power of the routed design (vectorless: activity 0.2 on the inputs and
# the flip-flops, the Innovus default; units mW) -> pnr/<top>_pnr.power
# (report/<top>.power is the synthesis power report)
report_power -outfile $out/${top}_pnr.power
stamp "power report done"
addFiller -cell {FILL} -prefix FILLER
verifyConnectivity -type all -error 1000 -warning 100 -report $out/${top}.conn.rpt
verify_drc -limit 1000 -report $out/${top}.drc.rpt
stamp "verification done"

#----------------------------------------------------------------------------
# 9. Outputs: netlist, GDSII, database (SDF only with PNR_WRITE_SDF=1)
#----------------------------------------------------------------------------
saveNetlist $out/${top}.vo.v
# -edges noedge: the Verilog cell models declare (A *> Y) for XOR2X1,
# XNOR2X1 and MUX2X1; edge-specific IOPATHs would not be annotated by NC-Sim
# and those cells would keep the default delays of the models (0.37 ns).
if {[env_or PNR_WRITE_SDF 0]} {
    write_sdf -version 2.1 -edges noedge -target_application verilog -precision 3 $out/${top}_pnr.sdf
}
streamOut $out/${top}.gds -mapFile $lib_dir/gds2_encounter.map \
    -libName DesignLib -structureName $top -units 2000 -mode ALL
if {[env_or PNR_SAVE_DB 1]} {
    saveDesign $out/${top}.enc
}
stamp "finished"
exit
