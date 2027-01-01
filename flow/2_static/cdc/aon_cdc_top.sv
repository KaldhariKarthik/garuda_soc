// =============================================================================
// aon_cdc_top.sv -- the clock divider and the reset controller, wired as in
// rtl/soc/garuda_chip_core.sv, for the structural aon_clk CDC check
// (aon_cdc_check.py, hclk500 B). aon_clk reaches no other block, so every
// aon_clk <-> hclk/pclk crossing of the chip is inside this wrapper. The inputs
// come from flops in their domains: wdt_rst_req_i (timers, hclk), ndm_rst_req_i
// and hartreset_req_i (Debug Module, hclk), the APB signals (bridge, pclk).
// Not part of the chip; not simulated.
// =============================================================================
module aon_cdc_top
    import garuda_pkg::*;
(
    input wire refclk,
    input wire ext_rst_n,
    input wire wdt_rst_req_i,
    input wire ndm_rst_req_i,
    input wire hartreset_req_i,
    input wire boot_sel_i,
    input wire psel_i,
    input wire penable_i,
    input wire pwrite_i,
    input wire [PADDR_W-1:0] paddr_i,
    input wire [WORD_W-1:0] pwdata_i,
    output wire [WORD_W-1:0] prdata_o,
    output wire pready_o,
    output wire pslverr_o,
    output wire ilock_o,
    output wire hclk,
    output wire pclk,
    output wire pclk_phase_o,
    output wire hreset_n,
    output wire preset_n,
    output wire core_rst_n,
    output wire dm_rst_n,
    output wire ext_hrst_n
);
    wire aon_clk;
    wire [DIV_SEL_W-1:0] div_sel;
    wire [DIV_SEL_W-1:0] div_act;
    wire fast;
    wire fast_act;

    clk_div u_clk_div (
        .refclk(refclk), .ext_rst_n(ext_rst_n), .div_sel_i(div_sel), .fast_i(fast),
        .aon_clk(aon_clk), .hclk(hclk), .pclk(pclk), .pclk_phase_o(pclk_phase_o),
        .div_act_o(div_act), .fast_act_o(fast_act), .div_busy_o());

    reset_ctrl u_reset_ctrl (
        .aon_clk(aon_clk), .hclk(hclk), .pclk(pclk),
        .ext_rst_n(ext_rst_n), .wdt_rst_req_i(wdt_rst_req_i),
        .ndm_rst_req_i(ndm_rst_req_i), .hartreset_req_i(hartreset_req_i),
        .boot_sel_i(boot_sel_i),
        .psel_i(psel_i), .penable_i(penable_i),
        .pwrite_i(pwrite_i), .paddr_i(paddr_i), .pwdata_i(pwdata_i),
        .prdata_o(prdata_o), .pready_o(pready_o), .pslverr_o(pslverr_o),
        .div_sel_o(div_sel), .div_act_i(div_act),
        .fast_o(fast), .fast_act_i(fast_act),
        .ilock_o(ilock_o),
        .hreset_n(hreset_n), .preset_n(preset_n), .core_rst_n(core_rst_n),
        .dm_rst_n(dm_rst_n), .ext_hrst_n(ext_hrst_n));
endmodule
