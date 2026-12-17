# =============================================================================
# macro_skew.tcl -- per-macro clock balancing after CTS (hclk500, 2026-12-16).
# env (run_macro_skew.sh): ODB_IN, ODB_OUT, SDC (the primary mode), LIB_FILES /
# PD_LIBS_<corner> through pd_read_libs (the setup corner), PD_SCRIPTS,
# MACRO_SKEW_MAX_PS (largest delay added to one macro clock, default 350),
# MACRO_SKEW_MARGIN_PS (address-side slack aimed for, default 60),
# MACRO_SKEW_BUF (default BUFx4_ASAP7_75t_R).
#
# Why: the memory macros sit near the root of the hclk tree and get their clock
# 270 to 300 ps before the core flops behind the core clock gate (cts_lvt17: BROM
# 481 ps, EX/MEM 755 ps at SS). The address and write data are launched late and
# captured early, the read data the other way round. TritonCTS cannot balance
# them here: -balance_levels is obsolete (PD-15) and the insertion-delay balancer
# is off on purpose (-no_insertion_delay, PD-7).
#
# What: for each macro, in = worst setup slack of the paths into its data pins,
# out = worst setup slack of the paths it launches. Delaying its clock by d adds
# d to in and takes d from out; d = (out - in) / 2 makes them equal. d is the
# smaller of that and what brings in to +MACRO_SKEW_MARGIN_PS (default 60), since
# every ps of clock delay is a ps of hold to repair; limited to [0, MACRO_SKEW_MAX_PS]; is made of a chain of buffers on the macro's own
# clock pin, placed at the pin, then legalised. No constraint is changed; STA
# with propagated clocks sees the new arrival, and hold is repaired afterwards
# by mm_hold.tcl. Scratch runs cts_skw16/17/17p (HCLK500 log section 5.13).
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl
pd_read_libs
read_db $::env(ODB_IN)
read_sdc $::env(SDC)
set_propagated_clock [all_clocks]
pd_rc
set_dont_use $::env(DONT_USE_CELLS)
estimate_parasitics -placement

set max_ps [expr {[info exists ::env(MACRO_SKEW_MAX_PS)] ? $::env(MACRO_SKEW_MAX_PS) : 350}]
set margin [expr {[info exists ::env(MACRO_SKEW_MARGIN_PS)] ? $::env(MACRO_SKEW_MARGIN_PS) : 60}]
set bufname [expr {[info exists ::env(MACRO_SKEW_BUF)] ? $::env(MACRO_SKEW_BUF) : "BUFx4_ASAP7_75t_R"}]
set buf [lindex [get_lib_cells -quiet */$bufname] 0]
if {$buf eq ""} { error "macro_skew: no library cell $bufname" }

proc ms_arr {p} { return [get_property [get_pins $p] arrival_max_rise] }
# path-end slack from find_timing_paths is in seconds; this returns ps
proc ms_worst {paths} {
    set w 1e9
    foreach pe $paths { set s [expr {[$pe slack] * 1e12}]; if {$s < $w} { set w $s } }
    return $w
}
proc ms_in {m}  { return [ms_worst [find_timing_paths -path_delay max -to [get_pins -quiet $m/*] -group_path_count 1 -endpoint_path_count 1]] }
proc ms_out {m} { return [ms_worst [find_timing_paths -path_delay max -from [get_pins $m/clk] -group_path_count 1]] }

set macros {}
foreach i [[ord::get_db_block] getInsts] {
    if {[[$i getMaster] isBlock]} { lappend macros $i }
}
puts "=== macro_skew: [llength $macros] macros, margin $margin ps, at most $max_ps ps each, buffer $bufname"
puts [format "%-50s %9s %9s %9s %8s" macro in_ps out_ps clk_ps delay_ps]
set k 0
set plan {}
foreach i $macros {
    set m [string map [list \\ {}] [$i getName]]
    set in [ms_in $m]; set out [ms_out $m]; set a0 [ms_arr $m/clk]
    # just enough to bring the address side to +margin, never past the point
    # where both sides are equal: every ps of clock delay is a ps of hold to repair
    set d [expr {min(($out - $in) / 2.0, $margin - $in)}]
    if {$d < 0} { set d 0 }
    if {$d > $max_ps} { set d $max_ps }
    puts [format "%-50s %9.1f %9.1f %9.1f %8.1f" $m $in $out $a0 $d]
    lappend plan [list $i $m $a0 $d]
}
# Macros that differ only in a bank index (g_bank[0..3] of the DSRAM) share their
# address, write-data and byte-enable nets, so they get one clock arrival: the
# latest any of them needs. pnr_r13c gave them 656/662/706/563 ps; the bus then had
# to meet hold at the latest bank and setup at the earliest, and the hold repair
# put BUFx2 cells on 110-160 um of bus wire (div1_WC setup -18 -> -154 ps).
set grp_t [dict create]
foreach p $plan {
    lassign $p i m a0 d
    regsub -all {\[[0-9]+\]} $m {[*]} g
    set t [expr {$a0 + $d}]
    if {![dict exists $grp_t $g] || $t > [dict get $grp_t $g]} { dict set grp_t $g $t }
}
set plan2 {}
foreach p $plan {
    lassign $p i m a0 d
    regsub -all {\[[0-9]+\]} $m {[*]} g
    set d2 [expr {min([dict get $grp_t $g] - $a0, $max_ps)}]
    if {abs($d2 - $d) > 0.5} { puts [format "macro_skew: %s shares a bus: %.1f -> %.1f ps (target %.1f)" $m $d $d2 [dict get $grp_t $g]] }
    lappend plan2 [list $i $m $a0 $d2]
}
set plan $plan2
foreach p $plan {
    lassign $p i m a0 d
    set n 0
    # one buffer is about 30 to 60 ps at SS: stop within 15 ps of the target
    while {$d > 15 && [ms_arr $m/clk] < $a0 + $d - 15 && $n < 20} {
        set net [get_nets -of_objects [get_pins $m/clk]]
        # at the net's driver (the clock leaf, outside the macro), not at the clk pin:
        # a buffer at the pin is inside the macro's blockage and the legaliser moved
        # it up to 80 um away (pnr_r13d: bank 2 aimed at 675 ps, got 739 ps)
        set drv [[sta::sta_to_db_net $net] getFirstOutput]
        if {$drv eq "NULL"} { set drv [$i findITerm clk] }
        set xy [$drv getAvgXY]
        set x [ord::dbu_to_microns [lindex $xy 1]]; set y [ord::dbu_to_microns [lindex $xy 2]]
        insert_buffer -buffer_cell $buf -net $net -load_pins [get_pins $m/clk] \
            -location [list $x $y] -buffer_name macro_skew_$k
        incr k; incr n
        estimate_parasitics -placement
    }
    puts [format "macro_skew: %s +%d buffers, clock %.1f -> %.1f ps" $m $n $a0 [ms_arr $m/clk]]
}
detailed_placement
check_placement -verbose
estimate_parasitics -placement
puts "=== after"
puts [format "%-50s %9s %9s %9s" macro in_ps out_ps clk_ps]
foreach p $plan {
    set m [lindex $p 1]
    puts [format "%-50s %9.1f %9.1f %9.1f" $m [ms_in $m] [ms_out $m] [ms_arr $m/clk]]
}
write_db $::env(ODB_OUT)
puts "=== MACRO_SKEW DONE $k buffers"
