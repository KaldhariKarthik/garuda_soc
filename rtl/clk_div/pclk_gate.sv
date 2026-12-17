// =============================================================================
// GARUDA SoC - Block 22 : pclk gate
// pclk_gate.sv
//
// hclk500 A (2026-12-17). pclk is hclk with every other pulse removed: a
// standard latch-based integrated clock gate, the same structure as the core
// clock gate (rtl/core/core_clk_gate.sv). The enable is captured while hclk is
// LOW, so the gated clock can only ever produce whole hclk pulses.
//
// The physical flow reads flow/pd/asap7/pclk_gate_icg.sv in place of this file
// (the library ICG, as for core_clk_gate). The FPGA build does not use it
// (rtl/fpga/clk_div_fpga.sv).
// =============================================================================
module pclk_gate (
    input wire hclk,
    input wire en_i,
    output wire gclk_o
);
    timeunit 1ns;
    timeprecision 1ps;
    // the latch is open while the clock is low
    wire hclk_low = ~hclk;
    reg  en_l;
    always_latch begin : l_en
        if (hclk_low) begin
            en_l = en_i;  // a latch: blocking, as Verilator COMBDLY asks
        end
    end
    assign gclk_o = hclk & en_l;
endmodule
