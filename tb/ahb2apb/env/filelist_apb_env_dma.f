// tb_apb_env with `define APB_ENV_REAL_DMA: the bridge environment plus the real dma_top on window 5.
// The plain list (filelist_apb_env.f) leaves the DMA out: its bound properties name dma_top,
// and Cadence elaboration stops (NOBNDT) when the bind target is not in the design.
-f rtl/clk_div/filelist.f
-f rtl/ahb2apb/filelist.f
-f rtl/dma/filelist.f
tb/common/garuda_map_pkg.sv
tb/ahb/agent/ahb_agent_pkg.sv
tb/ahb/agent/ahb_master_agent.sv
tb/common/apb_checker.v
tb/ahb2apb/env/apb_target.sv
tb/ahb2apb/env/ahb2apb_cov.sv
tb/ahb2apb/env/tb_apb_env.sv
