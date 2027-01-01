// =============================================================================
// GARUDA SoC - Block 22: Clock Divider
// filelist.f - synthesizable clock divider source
//
// Top module: clk_div
//
// Two files (the divider and its pclk gate), no dependencies, no include directory. Blocks 22 and 23 share a
// specification (GARUDA-CRG-SPEC-001 Rev 2.0) but NOT an implementation: the
// spec is explicit that they have no common bus interface, no common register
// model and no common access semantics, and that an engineer implementing one
// should not need to read the other. Two independent filelists is that
// structure carried into the build.
// =============================================================================

rtl/clk_div/clk_div.sv
// hclk500 A: the pclk clock gate (the PD flow uses flow/pd/asap7/pclk_gate_icg.sv)
rtl/clk_div/pclk_gate.sv
// properties, bound to the module (empty under SYNTHESIS)
rtl/clk_div/clk_div_sva.sv
