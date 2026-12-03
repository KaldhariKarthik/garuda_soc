# =============================================================================
# margin_sweep.tcl -- hold and setup slack of a routed database against the
# timing margins (hold uncertainty and flat on-chip-variation derate).
#
# env (run_margin_sweep.sh): ODB, SPEF, SDC, LIB_FILES, ADDITIONAL_LIBS,
#      PLATFORM_DIR, CORNER_TAG, SWEEP_UNC (ps, e.g. "0 10 20 30 40 50 60"),
#      SWEEP_OCV (fractions, e.g. "0.00 0.05 0.10").
#
# The database and parasitics are read once. Each setting replaces the SDC's
# hold uncertainty on every clock and its cell and net derates, and prints one
# ROW line. "=== base" is the SDC as written, before any change.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl

pd_read_libs
read_db $::env(ODB)
read_sdc $::env(SDC)
set_propagated_clock [all_clocks]
pd_rc
read_spef $::env(SPEF)

proc sweep_row {tag ocv unc} {
    puts [format "ROW %s ocv %.2f unc %d hold_wns %s hold_tns %s hold_viol %d setup_wns %s setup_viol %d" \
        $tag $ocv $unc \
        [sta::format_time [sta::worst_slack_cmd min] 2] \
        [sta::format_time [sta::total_negative_slack_cmd min] 2] \
        [sta::endpoint_violation_count min] \
        [sta::format_time [sta::worst_slack_cmd max] 2] \
        [sta::endpoint_violation_count max]]
}

puts "=== base hold_wns [sta::format_time [sta::worst_slack_cmd min] 2] hold_viol [sta::endpoint_violation_count min]"
foreach d $::env(SWEEP_OCV) {
    set_timing_derate -early -cell_delay [expr {1.0 - $d}]
    set_timing_derate -late  -cell_delay [expr {1.0 + $d}]
    set_timing_derate -early -net_delay  [expr {1.0 - $d}]
    set_timing_derate -late  -net_delay  [expr {1.0 + $d}]
    foreach u $::env(SWEEP_UNC) {
        set_clock_uncertainty -hold $u [all_clocks]
        sweep_row $::env(CORNER_TAG) $d $u
    }
}
puts "=== DONE"
