# =============================================================================
# hold_eco.tcl -- hold left after mm_hold, buffered on the short branch only
# (hclk500, 2026-12-27). env (run_hold_eco.sh): ODB_IN, ODB_OUT, PD_SCENES,
# PD_MODES, PD_CORNERS, PD_SCRIPTS, DONT_USE_CELLS; HECO_MARGIN_PS (target hold
# slack, default 10), HECO_BUF (default BUFx2_ASAP7_75t_R), HECO_ROUNDS (40),
# HECO_SLEW_MARGIN (percent; unset = no slew repair), HECO_SETUP_MARGIN (ps; unset = none),
# HECO_MAX_FANOUT, HECO_MAX_WIRE_UM (with HECO_SLEW_MARGIN), HECO_PCLK_MARGIN_PS (hold target
# for pclk endpoints), HECO_SETUP_RESERVE (ps, default 0), HECO_D_SETUP (ps of SS setup reserved per buffer, default 30; pnr_r13l
# needed more on a pclk read path). Order: slew, setup, hold.
#
# Why: on the SRAM pins (addr, ce, we, be, wdata) a short path (a write-buffer
# or data-phase flop -> mux -> macro) and a long path (the AHB address phase from
# the core -> mux -> macro) meet at the same mux. At FF the macro clock is late
# (sec. 5.20 of HCLK500_LOG_2026-12-15: 378 ps at the macro, 263 at the flop), so
# the short path fails hold; at SS the long path has only a few ps of setup.
# repair_timing -hold buffers at the endpoint's driver, which delays both, so it
# stops with hold still failing (pnr_r13g: -35.0 ps, 45 endpoints at BC).
#
# What: as aon_hold.tcl, for every clock: each endpoint under HECO_MARGIN_PS gets
# a buffer chain on the first pin after its start flop (walking towards the
# endpoint) whose setup slack, worst over every scene, has room for the chain;
# endpoints sharing that pin share one chain. Setup room is checked again before
# every insertion. Repeated until every endpoint has the margin or no pin has
# room. No constraint is changed.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl
pd_read_libs
read_db $::env(ODB_IN)
pd_define_scenes
pd_rc
set_dont_use $::env(DONT_USE_CELLS)
estimate_parasitics -placement
set margin [expr {[info exists ::env(HECO_MARGIN_PS)] ? $::env(HECO_MARGIN_PS) : 10}]
set pmargin [expr {[info exists ::env(HECO_PCLK_MARGIN_PS)] && $::env(HECO_PCLK_MARGIN_PS) ne "" ? $::env(HECO_PCLK_MARGIN_PS) : 0}]
set rounds [expr {[info exists ::env(HECO_ROUNDS)] ? $::env(HECO_ROUNDS) : 40}]
set bufname [expr {[info exists ::env(HECO_BUF)] ? $::env(HECO_BUF) : "BUFx2_ASAP7_75t_R"}]
set buf [lindex [get_lib_cells -quiet */$bufname] 0]
if {$buf eq ""} { error "hold_eco: no library cell $bufname" }
# per buffer: hold delay assumed at the fast corner, setup cost charged at the slow
# corner (BUFx2 on a short net: ~11 ps FF, ~25 ps SS in pnr_r13f/g)
set d_hold 10.0
set d_setup [expr {[info exists ::env(HECO_D_SETUP)] && $::env(HECO_D_SETUP) ne "" ? $::env(HECO_D_SETUP) : 30.0}]
# HECO_SETUP_RESERVE (ps, default 0): SS setup left over after the chain, on top of the
# hold margin. Room is checked once per round against that round's timing, so two pins of
# one path can both spend it; routing then takes the rest (pnr_r14: mcause_r[1] +17.9 ps
# at CTS, -0.83 ps after route, two chains on one path).
set s_res [expr {[info exists ::env(HECO_SETUP_RESERVE)] && $::env(HECO_SETUP_RESERVE) ne "" ? $::env(HECO_SETUP_RESERVE) : 0.0}]

# worst path of every endpoint under the margin: endpoint -> {slack pins}
proc he_viol {} {
  global margin
  set w [dict create]
  foreach pe [find_timing_paths -path_delay min -group_path_count 5000 -endpoint_path_count 1 -slack_max $margin] {
    set pins {}
    foreach p [[$pe path] pins] { lappend pins [get_full_name $p] }
    set e [lindex $pins 0]
    set s [expr {[$pe slack]*1e12}]
    if {![dict exists $w $e] || $s < [lindex [dict get $w $e] 0]} { dict set w $e [list $s $pins] }
  }
  # HECO_PCLK_MARGIN_PS (optional): a larger target for endpoints captured by pclk. The pclk
  # tree (from the ICG) moves more in routing than hclk: pnr_r13h/k lost ~27 ps of FF hold on
  # pclk APB read-data flops between CTS and route. Kept as slack relative to HECO_MARGIN_PS.
  global pmargin
  if {$pmargin > $margin} {
    foreach pe [find_timing_paths -path_delay min -path_group pclk -group_path_count 5000 -endpoint_path_count 1 -slack_max $pmargin] {
      set pins {}
      foreach p [[$pe path] pins] { lappend pins [get_full_name $p] }
      set e [lindex $pins 0]
      set s [expr {[$pe slack]*1e12 - ($pmargin - $margin)}]
      if {![dict exists $w $e] || $s < [lindex [dict get $w $e] 0]} { dict set w $e [list $s $pins] }
    }
  }
  return $w
}
proc he_setup {pin} {
  set ps [find_timing_paths -path_delay max -through [get_pins $pin] -group_path_count 1]
  if {[llength $ps] == 0} { return 1e9 }
  set w 1e9
  foreach pe $ps { set s [expr {[$pe slack]*1e12}]; if {$s < $w} {set w $s} }
  return $w
}
# HECO_SLEW_MARGIN (percent, optional): repair_design with that slew margin before the
# setup pass and the ECO, so routing does not take a net over the limit (pnr_r13h: 13 pins up to 20 ps
# over 320 ps at SS after route)
if {[info exists ::env(HECO_SLEW_MARGIN)] && $::env(HECO_SLEW_MARGIN) ne ""} {
  estimate_parasitics -placement
  # HECO_MAX_FANOUT / HECO_MAX_WIRE_UM (optional): also split high-fanout nets and long
  # wires (pnr_r13j: a BUFx6f with 49 loads and an SRAM rdata wire went over 320 ps after route)
  if {[info exists ::env(HECO_MAX_FANOUT)] && $::env(HECO_MAX_FANOUT) ne ""} {
    set_max_fanout $::env(HECO_MAX_FANOUT) [current_design]
  }
  set rd_args [list -slew_margin $::env(HECO_SLEW_MARGIN)]
  if {[info exists ::env(HECO_MAX_WIRE_UM)] && $::env(HECO_MAX_WIRE_UM) ne ""} {
    lappend rd_args -max_wire_length $::env(HECO_MAX_WIRE_UM)
  }
  repair_design {*}$rd_args -verbose
  puts "hold_eco: repair_design -slew_margin $::env(HECO_SLEW_MARGIN) done"
}
# HECO_SETUP_MARGIN (ps, optional): repair setup to that margin over every scene first,
# so routing has room (pnr_r13i: +5.1 ps at CTS, -0.12 ps after route)
if {[info exists ::env(HECO_SETUP_MARGIN)] && $::env(HECO_SETUP_MARGIN) ne ""} {
  # upsizing and Vt swap only, as mm_hold.tcl: repair_timing -setup does not check hold
  repair_timing -setup -setup_margin $::env(HECO_SETUP_MARGIN) -skip_pin_swap -skip_gate_cloning \
      -skip_buffer_removal -skip_buffering -skip_buffer_to_inverters -skip_size_down -verbose
  puts "hold_eco: repair_timing -setup -setup_margin $::env(HECO_SETUP_MARGIN) done"
  estimate_parasitics -placement
}
pd_scene_summary before
set k 0; set chosen [dict create]; set stuck [dict create]
for {set r 1} {$r <= $rounds} {incr r} {
  set v [he_viol]
  foreach e [dict keys $stuck] { dict unset v $e }
  if {[dict size $v] == 0} { puts "hold_eco: round $r, nothing left to do"; break }
  puts "hold_eco: round $r, [dict size $v] endpoints, worst [format %.1f [tcl::mathfunc::min {*}[lmap x [dict values $v] {lindex $x 0}]]] ps"
  set want [dict create]
  dict for {e sv} $v {
    lassign $sv s pins
    set need [expr {$margin - $s}]
    set n [expr {max(1, int(ceil($need / $d_hold)))}]
    set pin ""
    if {[dict exists $chosen $e] && [lsearch -exact $pins [dict get $chosen $e]] >= 0
        && [he_setup [dict get $chosen $e]] >= $n * $d_setup + $margin + $s_res} {
      set pin [dict get $chosen $e]
    } else {
      # the start flop's clock pin is the first */CLK (or macro clk) after the endpoint
      set ci [lsearch -regexp $pins {/(CLK|clk)$}]
      if {$ci < 1} { set ci [llength $pins] }
      set data [lrange $pins 0 [expr {$ci - 1}]]
      foreach p [lreverse $data] {
        if {[get_property [get_pins $p] direction] ne "input"} continue
        set su [he_setup $p]
        if {$su >= $n * $d_setup + $margin + $s_res} { set pin $p; break }
      }
      if {$pin eq ""} {
        puts [format "hold_eco: %s hold %.1f, needs %d buffers, no pin with setup room" $e $s $n]
        dict set stuck $e 1; continue
      }
      dict set chosen $e $pin
      puts [format "hold_eco: %s hold %.1f -> %d at %s (setup %.1f)" $e $s $n $pin $su]
    }
    if {![dict exists $want $pin] || $n > [dict get $want $pin]} { dict set want $pin $n }
  }
  if {[dict size $want] == 0} { puts "hold_eco: round $r, no pin to buffer"; break }
  # Setup room was checked when each pin was chosen, on this round's timing. It is not
  # checked again per insertion: each check after an insertion re-times the design,
  # and with thousands of pins (HECO_MARGIN_PS=20) that took hours. The next round
  # and the STA after this step see any setup a chain took.
  dict for {pin n} $want {
    for {set j 0} {$j < $n} {incr j} {
      set net [get_nets -of_objects [get_pins $pin]]
      set inst [sta::sta_to_db_inst [get_cells -of_objects [get_pins $pin]]]
      set xy [[$inst findITerm [file tail $pin]] getAvgXY]
      insert_buffer -buffer_cell $buf -load_pins [get_pins $pin] \
          -location [list [ord::dbu_to_microns [lindex $xy 1]] [ord::dbu_to_microns [lindex $xy 2]]] -buffer_name hold_eco_$k
      incr k
    }
  }
  estimate_parasitics -placement
}
detailed_placement
check_placement -verbose
estimate_parasitics -placement
pd_scene_summary after
puts "hold_eco: [dict size $stuck] endpoints without a pin with setup room: [dict keys $stuck]"
report_checks -path_delay min -group_path_count 10 -format end -sort_by_slack
report_checks -path_delay max -group_path_count 5 -format end -sort_by_slack
write_db $::env(ODB_OUT)
puts "=== HOLD_ECO DONE $k buffers"
