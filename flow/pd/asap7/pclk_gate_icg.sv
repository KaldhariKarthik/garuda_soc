// =============================================================================
// pclk_gate_icg.sv -- PD build of rtl/clk_div/pclk_gate.sv (hclk500 A).
// The pclk clock gate as the platform ICG, as core_clk_gate_icg.sv does for the
// core clock gate (config.mk: file selection, no `ifdef in the RTL).
// =============================================================================
module pclk_gate (
    input wire hclk,
    input wire en_i,
    output wire gclk_o
);
`ifndef OPENROAD_CLKGATE
    pclk_gate_icg_requires_OPENROAD_CLKGATE_define u_missing_define ();
`endif
    OPENROAD_CLKGATE u_icg (.CK(hclk), .E(en_i), .GCK(gclk_o));
endmodule
