// UART UVM environment (blocks 16, 17, 18). Top: tb_uart_uvm
-incdir rtl/include
-incdir tb/uart/uvm
// the vendored UART files have no timescale; Xcelium needs one (2026-12-24)
-f rtl/third_party/timescale.f
-f rtl/uart/filelist.f
tb/common/apb_checker.v
tb/common/dma_req_checker.sv
tb/uvm/apb/garuda_apb_if.sv
tb/uvm/apb/garuda_apb_pkg.sv
tb/uart/uvm/uart_reg_pkg.sv
tb/uart/uvm/uart_if.sv
tb/uart/uvm/uart_env_pkg.sv
tb/uart/uvm/tb_uart_uvm.sv
