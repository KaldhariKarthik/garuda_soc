# =============================================================================
# fmax_sweep.tcl -- register-to-register setup slack of a routed database as
# the refclk period shrinks.
#
# env (run_fmax_sweep.sh): ODB, SPEF, SDC, LIB_FILES, ADDITIONAL_LIBS,
#      PLATFORM_DIR, CORNER_TAG, SWEEP_PERIODS (refclk periods in ps,
#      e.g. "2000 1900 1800").
#
# The database and parasitics are read once. Each step redefines refclk with
# the new period; every derived clock (aon_clk, hclk, pclk, ...) is a generated
# clock with -edges from refclk, so it scales with it. The uncertainty and
# derates of the SDC stay. Only register-to-register paths count: the I/O
# budgets are fixed values in ps and would not scale. Placement and routing are
# those of the run: this measures the layout, it does not re-optimise it.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl

pd_read_libs
read_db $::env(ODB)
read_sdc $::env(SDC)
set_propagated_clock [all_clocks]
pd_rc
read_spef $::env(SPEF)

set regs [all_registers]
foreach p $::env(SWEEP_PERIODS) {
    create_clock -name refclk -period $p [get_ports refclk]
    set_propagated_clock [get_clocks refclk]
    set_clock_uncertainty -setup 150 [get_clocks refclk]
    set_clock_uncertainty -hold 30 [get_clocks refclk]
    set worst ""
    foreach pe [find_timing_paths -path_delay max -from $regs -to $regs -sort_by_slack -group_path_count 1] {
        set s [get_property $pe slack]
        if {$worst eq "" || $s < [lindex $worst 0]} {
            set worst [list $s [get_full_name [get_property $pe startpoint]] [get_full_name [get_property $pe endpoint]]]
        }
    }
    puts [format "ROW %s refclk_ps %s hclk_mhz %.1f r2r_wns %.2f from %s to %s" $::env(CORNER_TAG) $p \
        [expr {1.0e6 / (2.0 * $p)}] [lindex $worst 0] [lindex $worst 1] [lindex $worst 2]]
}
puts "=== DONE"
