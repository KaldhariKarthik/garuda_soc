# =============================================================================
# pnr_r13m_unbuffer.tcl -- manual ECO that made pnr_r13m from pnr_r13l (hclk500, 2026-12-30).
# env: ODB_IN (pnr_r13l 4_cts.odb, after hold_eco), ODB_OUT, PD_SCRIPTS, LIB_FILES.
# pnr_r13l routed: div1 SS setup -7.84 ps on u_dma.u_apb.prdata_o[24] (pclk read data), whose
# path ends in four hold buffers shared with its hold path (FF hold +58 ps). Two of them are
# removed here (each ~25 ps SS, ~11 ps FF). remove_buffers removes neither (RSZ-0026: 0), so
# the loads are moved to the input net and the buffer and its output net are deleted.
# Result (pnr_r13m, routed): setup +15.8, hold +18.7, all 15 scenes.
# =============================================================================
source $::env(PD_SCRIPTS)/pd_common.tcl
pd_read_libs
read_db $::env(ODB_IN)
set blk [ord::get_db_block]
foreach b {hold24163 hold23027} {
  set inst [$blk findInst $b]
  if {$inst eq "NULL"} { puts "MISSING $b"; exit 1 }
  set in [$inst findITerm A]; set out [$inst findITerm Y]
  set nin [$in getNet]; set nout [$out getNet]
  set moved 0
  foreach it [$nout getITerms] {
    if {[$it getInst] eq $inst} continue
    $it disconnect; $it connect $nin; incr moved
  }
  if {[llength [$nout getBTerms]] > 0} { puts "BTERM on $b output, abort"; exit 1 }
  $in disconnect; $out disconnect
  odb::dbInst_destroy $inst
  odb::dbNet_destroy $nout
  puts "removed $b: moved $moved loads to [$nin getName]"
}
puts "insts [llength [$blk getInsts]]"
write_db $::env(ODB_OUT)
puts "=== WROTE"
