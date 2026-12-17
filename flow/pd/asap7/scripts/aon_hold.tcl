# =============================================================================
# aon_hold.tcl -- hold on the aon_clk -> hclk/pclk crossings, before mm_hold
# (hclk500, 2026-12-17). env (run_aon_hold.sh): ODB_IN, ODB_OUT, PD_SCENES,
# PD_MODES, PD_CORNERS, PD_SCRIPTS, DONT_USE_CELLS; AONH_MARGIN_PS (target hold
# slack, default 20), AONH_BUF (default BUFx2_ASAP7_75t_R).
#
# Why: aon_clk is a short tree (sinks ~300 ps after refclk); hclk and pclk are
# built from it (aon flop -> glitch-free mux -> hclk tree -> pclk flop -> pclk
# tree) and reach their sinks ~1,250 ps after refclk in DIV2..16. Data launched
# on aon_clk (reset_ctrl, clk_div status) and caught on hclk/pclk then fails hold
# by up to 1,017 ps (pnr_r13c, div16 SS): the reset synchronisers (prst_q,
# hrst_q, core sync, dm_q) and the APB read data (bridge rdata_o[0..4]).
# rdata_o has 503 ps of setup room at the flop (the FAST pclk read paths), so a
# buffer at the flop cannot take the ~880 ps needed; the delay has to go on the
# aon branch. pnr_r13c's repair reached rdata_o only near the end of its first
# sweep (endpoint ~3,460 of 3,452+) and was stopped there.
#
# What: each failing (aon start flop, endpoint) pair gets a buffer chain on the
# first pin after the start flop that has setup room for it, i.e. the branch that
# carries only the aon data; pairs sharing that pin share one chain. Each chain is
# checked for setup room before every insertion. Repeated until every pair has
# AONH_MARGIN_PS of hold slack in every scene. No constraint is changed.
# pnr_r13c (div1_WC div16_WC div16_BC div1_BC): 457 buffers in 24 rounds; hold
# -1016.8 -> +20 on all 13 endpoints; div1_WC setup -1.7 -> -2.5 ps.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl
pd_read_libs
read_db $::env(ODB_IN)
pd_define_scenes
pd_rc
set_dont_use $::env(DONT_USE_CELLS)
estimate_parasitics -placement
set margin [expr {[info exists ::env(AONH_MARGIN_PS)] ? $::env(AONH_MARGIN_PS) : 20}]
set bufname [expr {[info exists ::env(AONH_BUF)] ? $::env(AONH_BUF) : "BUFx2_ASAP7_75t_R"}]
set buf [lindex [get_lib_cells -quiet */$bufname] 0]
if {$buf eq ""} { error "aon_hold: no library cell $bufname" }
set from [get_clocks aon_clk]; set to [get_clocks {hclk pclk}]
# every failing (start flop, endpoint) pair, worst path of each, keyed "endpoint|start"
proc ah_viol {} {
  global from to margin
  set w [dict create]
  foreach pe [find_timing_paths -path_delay min -from $from -to $to -group_path_count 2000 -endpoint_path_count 50 -unique_paths_to_endpoint -slack_max $margin] {
    set pins {}
    foreach p [[$pe path] pins] { lappend pins [get_full_name $p] }
    set ci [lsearch -glob $pins */CLK]
    set e "[lindex $pins 0]|[lindex $pins $ci]"
    set s [expr {[$pe slack]*1e12}]
    if {![dict exists $w $e] || $s < [lindex [dict get $w $e] 0]} { dict set w $e [list $s $pins] }
  }
  return $w
}
proc ah_setup {pin} {
  set ps [find_timing_paths -path_delay max -through [get_pins $pin] -group_path_count 1]
  if {[llength $ps] == 0} { return 1e9 }
  set w 1e9
  foreach pe $ps { set s [expr {[$pe slack]*1e12}]; if {$s < $w} {set w $s} }
  return $w
}
pd_scene_summary before
set k 0; set chosen [dict create]
for {set r 1} {$r <= 40} {incr r} {
  set v [ah_viol]
  if {[dict size $v] == 0} { puts "aon_hold: round $r, no endpoint under +$margin ps"; break }
  puts "aon_hold: round $r, [dict size $v] endpoints, worst [format %.1f [tcl::mathfunc::min {*}[lmap x [dict values $v] {lindex $x 0}]]] ps"
  # one insertion pin per endpoint, nearest the aon start flop first: that branch
  # carries only the aon-launched data; endpoints sharing a pin get one chain
  set want [dict create]
  dict for {e sv} $v {
    lassign $sv s pins
    set need [expr {$margin - $s}]
    puts [format "aon_hold:   r%d %-55s %8.1f" $r $e $s]
    set pin ""
    if {[dict exists $chosen $e] && [lsearch -exact $pins [dict get $chosen $e]] >= 0} {
      set pin [dict get $chosen $e]
    } else {
      set ci [lsearch -glob $pins */CLK]
      set data [lrange $pins 0 [expr {$ci - 1}]]
      foreach p [lreverse $data] {
        if {[get_property [get_pins $p] direction] ne "input"} continue
        set su [ah_setup $p]
        if {$su >= $need + 3*$margin} { set pin $p; break }
      }
      if {$pin eq ""} { puts "aon_hold: $e needs $need ps, no pin with that setup room"; continue }
      dict set chosen $e $pin
      puts [format "aon_hold: %s hold %.1f -> at %s (setup %.1f)" $e $s $pin $su]
    }
    if {![dict exists $want $pin] || $need > [dict get $want $pin]} { dict set want $pin $need }
  }
  dict for {pin need} $want {
    set su [ah_setup $pin]
    if {$su < $need + $margin} { puts [format "aon_hold: %s setup %.1f too small for %.1f, skipped" $pin $su $need]; continue }
    set n [expr {max(1, int($need / 40))}]
    for {set j 0} {$j < $n} {incr j} {
      set net [get_nets -of_objects [get_pins $pin]]
      set inst [sta::sta_to_db_inst [get_cells -of_objects [get_pins $pin]]]
      set xy [[$inst findITerm [file tail $pin]] getAvgXY]
      insert_buffer -buffer_cell $buf -load_pins [get_pins $pin] \
          -location [list [ord::dbu_to_microns [lindex $xy 1]] [ord::dbu_to_microns [lindex $xy 2]]] -buffer_name aon_hold_$k
      incr k
    }
  }
  estimate_parasitics -placement
}
detailed_placement
check_placement -verbose
estimate_parasitics -placement
pd_scene_summary after
foreach e [dict keys $chosen] { puts [format "aon_hold: after %s setup-through %.1f" $e [ah_setup [dict get $chosen $e]]] }
report_checks -path_delay min -from $from -to $to -group_path_count 3 -format end
write_db $::env(ODB_OUT)
puts "=== AON_HOLD DONE $k buffers"
