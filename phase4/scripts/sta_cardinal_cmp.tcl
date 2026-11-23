#############################################################################
# EE577B Project Phase 4 - PrimeTime static timing analysis of the
# synthesized cardinal_cmp (course flow)
#
#   csh -f -c 'source setup_v1721.csh; make sta'
#
# Reads netlist/cardinal_cmp.syn.v, applies the synthesis constraints
# (the SDC written by Design Compiler: same clock, clock latency 0.5 ns,
# input and output delays 1 ns), and writes
#   sta/cardinal_cmp_syn.timing      report_timing (worst paths) and
#                                    report_global_timing
#   sta/cardinal_cmp_syn.histogram   endpoint slack histogram (text) and
#                                    the paths of the worst-slack bin
#
# PrimeTime has no text histogram command; the GUI draws the same
# histogram (pt_shell -gui, then Timing > Endpoint Slack histogram, click
# the leftmost bin to list its paths). slack_histogram below produces it in
# text form from get_timing_paths.
#
# "Error: Library Compiler executable path is not set. (PT-063)" at the
# start of the log is harmless (PrimeTime looks for lc_shell, which is not
# needed for .db libraries).
#############################################################################
set design_name cardinal_cmp

proc env_or {name default} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default
}
if {[info exists env(OSU45_LIB_DIR)]} {
    set osu45_lib_dir $env(OSU45_LIB_DIR)
} else {
    set osu45_lib_dir /tools/PDK/NCSU45PDK/FreePDK45/osu_soc/lib/files
}
set netlist   [env_or STA_NETLIST netlist/${design_name}.syn.v]
set sdc_file  [env_or STA_SDC     netlist/${design_name}.syn.sdc]
set out_dir   [env_or STA_DIR     sta]
set nbins     [env_or STA_BINS    10]

set search_path [list . $osu45_lib_dir]
set link_path   [list * gscl45nm.db]
file mkdir $out_dir

read_verilog $netlist
current_design $design_name
link_design $design_name

# Same timing constraints as synthesis. The SDC written by Design Compiler
# holds create_clock, set_clock_latency, set_input_delay and
# set_output_delay. Without an SDC the constraints are set here.
if {[file readable $sdc_file]} {
    read_sdc $sdc_file
} else {
    set period [env_or CLOCK_PERIOD 15.0]
    create_clock -period $period -name clk [get_ports clk]
    set_clock_latency 0.5 [get_clocks clk]
    set_input_delay  1.0 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
    set_output_delay 1.0 -clock clk [all_outputs]
}

redirect -file $out_dir/${design_name}_syn.check_timing {check_timing -verbose}
redirect -file $out_dir/${design_name}_syn.timing {
    report_global_timing
    report_clock -skew
    # With -max_paths > 1 PrimeTime reports only violating paths unless
    # -slack_lesser_than is given.
    report_timing -delay_type max -max_paths 10 -nworst 1 -input_pins -nets -slack_lesser_than 1e30
    report_timing -delay_type min -max_paths 3 -nworst 1 -slack_lesser_than 1e30
}

#############################################################################
# Endpoint slack histogram.
#   One path per endpoint (the worst), all endpoints of clock clk, setup.
#   Bins of equal width between the worst and the best slack.
#############################################################################
proc slack_histogram {nbins out_file {max_paths 500000} {detail 10}} {
    set paths [get_timing_paths -delay_type max -max_paths $max_paths -nworst 1 \
                   -slack_lesser_than 1e30]
    set slacks {}
    foreach_in_collection p $paths {
        set s [get_attribute -quiet $p slack]
        if {$s ne "" && $s ne "INFINITY"} { lappend slacks $s }
    }
    set n [llength $slacks]
    set fd [open $out_file w]
    puts $fd "Endpoint slack histogram (setup, one path per endpoint)"
    puts $fd "Design: [get_object_name [current_design]]   endpoints: $n"
    if {$n == 0} { puts $fd "no constrained endpoints"; close $fd; return }
    set slacks [lsort -real $slacks]
    set lo [lindex $slacks 0]
    set hi [lindex $slacks end]
    set width [expr {($hi - $lo) / double($nbins)}]
    if {$width <= 0} { set width 1.0 }
    for {set i 0} {$i < $nbins} {incr i} { set count($i) 0 }
    foreach s $slacks {
        set i [expr {int(($s - $lo) / $width)}]
        if {$i >= $nbins} { set i [expr {$nbins - 1}] }
        incr count($i)
    }
    set peak 0
    for {set i 0} {$i < $nbins} {incr i} { if {$count($i) > $peak} { set peak $count($i) } }
    puts $fd [format "worst slack %.3f ns, best slack %.3f ns, bin width %.3f ns" $lo $hi $width]
    puts $fd [format "%-24s %8s  %s" "slack range (ns)" "count" ""]
    for {set i 0} {$i < $nbins} {incr i} {
        set a [expr {$lo + $i * $width}]
        set b [expr {$a + $width}]
        set bar [string repeat "#" [expr {int(50.0 * $count($i) / $peak + 0.5)}]]
        puts $fd [format "\[%8.3f, %8.3f) %8d  %s" $a $b $count($i) $bar]
    }
    set neg 0
    foreach s $slacks { if {$s < 0} { incr neg } }
    puts $fd "violating endpoints (slack < 0): $neg"
    puts $fd ""
    puts $fd "Worst-slack bin \[[format %.3f $lo], [format %.3f [expr {$lo + $width}]]): $count(0) endpoints; the $detail worst paths follow."
    close $fd
    # Details of the worst bin (the paths in the leftmost bin)
    redirect -append -file $out_file {
        report_timing -delay_type max -max_paths $detail -nworst 1 \
            -slack_lesser_than [expr {$lo + $width}]
    }
}

slack_histogram $nbins $out_dir/${design_name}_syn.histogram

# One-line summary for the grading script
set worst [get_timing_paths -delay_type max -max_paths 1]
set wns [get_attribute $worst slack]
set clk_period [get_attribute [get_clocks clk] period]
redirect -file $out_dir/${design_name}_syn.summary {
    echo "clock_period_ns  $clk_period"
    echo "worst_slack_ns   $wns"
    echo "startpoint       [get_object_name [get_attribute $worst startpoint]]"
    echo "endpoint         [get_object_name [get_attribute $worst endpoint]]"
}
quit
