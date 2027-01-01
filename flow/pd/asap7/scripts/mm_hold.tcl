# =============================================================================
# mm_hold.tcl -- multi-mode hold repair after CTS (BUGS PD-9).
#
# env (pd_env.sh, run_mm_hold.sh): ODB_IN, ODB_OUT, PD_MODES, PD_SDC_DIR,
#      LIB_FILES, ADDITIONAL_LIBS, PLATFORM_DIR, DONT_USE_CELLS.
#
# ORFS repairs hold in the primary scenario only (SDC_FILE = DIV2). The
# ripple-divider latency differs per DIVSEL mode (PD-9), so a design clean at
# DIV2 holds can still miss at DIV4..16. This step defines one STA mode and
# scene per DIVSEL scenario, runs repair_timing -hold across all of them, and
# checks setup across all of them too. 4_cts.sdc (DIV2) is left as ORFS
# wrote it; the next ORFS stage reads the repaired database.
#
# pnr_r7: 15 hold endpoints across the four scenes, 175 buffers inserted,
# worst hold -261.88 -> +0.07 ps, setup unchanged (Docs/logs/pd/PD_LOG_2026-10-14.md).
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl

pd_read_libs
read_db $::env(ODB_IN)
pd_define_scenes
pd_rc
set_dont_use $::env(DONT_USE_CELLS)
estimate_parasitics -placement

pd_scene_summary before
report_checks -path_delay min -group_path_count 3 -format end -sort_by_slack

# MMHOLD_MARGIN (ps, optional): repair to this much positive hold slack, so routing and
# extraction cannot take a scene below 0 (pnr_r8: -2.52 ps after CTS became -3.67 ps after route).
# MMHOLD_MAX_ITER (optional): -max_iterations. OpenROAD 26Q4 (RepairHold.cc) counts
# one iteration per endpoint visited but checks the limit only between passes, and a
# pass visits every violating endpoint; so this bounds the passes after the first,
# not the first. pnr_r13c: 3,452 endpoints, TNS flat after ~800 because the later
# endpoints were already fixed by earlier buffers.
set mmh_args {}
if {[info exists ::env(MMHOLD_MARGIN)] && $::env(MMHOLD_MARGIN) ne ""} {
    lappend mmh_args -hold_margin $::env(MMHOLD_MARGIN)
}
# MMHOLD_SETUP_MARGIN (ps, optional): -setup_margin. repair_timing -hold buffers a path
# only while its setup slack stays above this (RepairHold.cc); OpenROAD's default is 0.
# pnr_r17 (PD-23): with 0 it put 17 buffers (~500 ps) on the DSRAM rdata -> u_memwb
# read path, left at ~0 on the placement estimate and -5.8 ps after CTS at div1_WC.
# Hold it leaves goes to the hold ECO, which buffers the short leg instead.
if {[info exists ::env(MMHOLD_SETUP_MARGIN)] && $::env(MMHOLD_SETUP_MARGIN) ne ""} {
    lappend mmh_args -setup_margin $::env(MMHOLD_SETUP_MARGIN)
}
if {[info exists ::env(MMHOLD_MAX_ITER)] && $::env(MMHOLD_MAX_ITER) ne ""} {
    lappend mmh_args -max_iterations $::env(MMHOLD_MAX_ITER)
}
repair_timing -hold {*}$mmh_args -verbose
# Setup after the hold buffers, by upsizing and Vt swap only (MMHOLD_SETUP_FIX,
# default 1). No buffering, no buffer removal, pin swap, cloning or downsizing:
# repair_timing -setup does not check hold (OpenROAD 26Q4); these moves keep every
# hold buffer, and the hold they cost is in the summary below. pnr_r13c: the hold
# repair left div1_WC setup at -153.9 ps (BUFx2 hold buffers on the 110-160 um
# DSRAM write bus); 31 resizes gave +5.4 ps with hold unchanged.
if {![info exists ::env(MMHOLD_SETUP_FIX)] || $::env(MMHOLD_SETUP_FIX) ne "0"} {
    repair_timing -setup -setup_margin 5 -skip_pin_swap -skip_gate_cloning \
        -skip_buffer_removal -skip_buffering -skip_buffer_to_inverters -skip_size_down -verbose
}
detailed_placement
check_placement -verbose
estimate_parasitics -placement

pd_scene_summary after
report_checks -path_delay min -group_path_count 3 -format end -sort_by_slack
report_checks -path_delay max -group_path_count 3 -format end -sort_by_slack

write_db $::env(ODB_OUT)
puts "=== MMHOLD DONE"
