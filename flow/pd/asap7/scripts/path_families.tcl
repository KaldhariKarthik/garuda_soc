# =============================================================================
# path_families.tcl -- the worst register-to-register setup paths of a routed
# database, grouped by source and destination block.
#
# env (run_path_families.sh): ODB, SPEF, SDC, LIB_FILES, ADDITIONAL_LIBS,
#      PLATFORM_DIR, CORNER_TAG, PF_PATHS (paths to examine, e.g. 5000),
#      PF_DEPTH (hierarchy levels that name a block, e.g. 3),
#      PF_EXCLUDE (optional: cell name patterns, e.g. "*u_shim.*"; paths that
#      start at these cells are not counted, to see what limits the clock
#      behind them).
#
# A block is the first PF_DEPTH levels of the instance name, so
# u_soc.u_core.u_if.u_pc_gen.fetch_pc_o[21] is u_soc.u_core.u_if at depth 3.
# One FAM line per source -> destination pair: worst slack, path count and
# the worst path's end points. It shows which logic limits the clock after
# the worst path.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl

pd_read_libs
read_db $::env(ODB)
read_sdc $::env(SDC)
set_propagated_clock [all_clocks]
pd_rc
read_spef $::env(SPEF)

proc pf_block {pin depth} {
    set n [get_full_name $pin]
    set inst [string range $n 0 [expr {[string last / $n] - 1}]]
    return [join [lrange [split $inst .] 0 [expr {$depth - 1}]] .]
}
set regs [all_registers]
if {[info exists ::env(PF_EXCLUDE)] && $::env(PF_EXCLUDE) ne ""} {
    foreach pat $::env(PF_EXCLUDE) {
        set cells [get_cells -quiet $pat]
        puts "=== exclude $pat: [llength $cells] cells"
        if {[llength $cells]} { set_false_path -from $cells }
    }
}
set depth $::env(PF_DEPTH)
array set worst {}
array set count {}
array set ends {}
foreach pe [find_timing_paths -path_delay max -from $regs -to $regs -sort_by_slack \
                -group_path_count $::env(PF_PATHS) -endpoint_path_count 1] {
    set sp [get_property $pe startpoint]
    set ep [get_property $pe endpoint]
    set k "[pf_block $sp $depth] -> [pf_block $ep $depth]"
    set s [get_property $pe slack]
    if {![info exists worst($k)] || $s < $worst($k)} {
        set worst($k) $s
        set ends($k) "[get_full_name $sp] -> [get_full_name $ep]"
    }
    incr count($k)
}
set rows {}
foreach k [array names worst] { lappend rows [list $worst($k) $k $count($k) $ends($k)] }
foreach r [lsort -real -index 0 $rows] {
    puts [format "FAM %s slack %.2f paths %d family %s worst %s" $::env(CORNER_TAG) \
        [lindex $r 0] [lindex $r 2] [lindex $r 1] [lindex $r 3]]
}
puts "=== DONE"
