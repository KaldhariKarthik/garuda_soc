// filelist_mem_stage.f -- SystemVerilog element TB. Top module is tb_top.
//
// No GARUDA_REAL_RTL define here: unlike the older unit TBs, these carry no
// inlined DUT snapshot, so the real rtl/core source below is the only DUT
// that can ever be compiled. See docs/CORE_ELEMENT_VERIFICATION.md.

-incdir rtl/common
-incdir rtl/core
rtl/core/load_store_unit.v
rtl/core/d_port_ahb_master.v
rtl/core/load_formatter.v
rtl/core/mem_stage.v

-sv
tb/core/garuda_tb_pkg.sv
tb/core/tb_mem_stage.sv
