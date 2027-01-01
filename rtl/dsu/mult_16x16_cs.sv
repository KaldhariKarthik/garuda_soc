//=============================================================================
// GARUDA SoC -- DSU
// mult_16x16_cs.sv -- 16x16 signed multiply, product in carry-save form
//
// hclk500 R6 (2026-12-16). mult_16x16 (p = a*b) ended in a carry-propagate add
// of about 730 ps at SS (pnr_r12, HCLK500_LOG section 5.4), whose result the MAC
// then split again into a carry-save pair (csa1). This multiplier stops at the
// pair: sum_o + carry_o == sign-extended a*b, modulo 2^WIDTH. The MAC's
// carry-save path is modulo 2^49 already (ERRATUM OVF-1), so the pair goes
// straight into it; no adder is left in MAC stage 1.
//
// Partial products: row i (0..14) = b[i] ? a << i : 0, a sign-extended to WIDTH.
// b is signed, so bit 15 weighs -2^15: row 15 = b[15] ? ~(a << 15) : 0 and a
// sixteenth row carries the +1 of that two's-complement negation. The 17 rows
// are reduced to 2 by six levels of 3:2 carry-save adders (17-12-8-6-4-3-2).
//=============================================================================
module mult_16x16_cs
    import garuda_pkg::*;
#(
    parameter int unsigned WIDTH = 32'd49
)(
    input  wire signed [HALF_W-1:0] a,
    input  wire signed [HALF_W-1:0] b,
    output wire        [WIDTH-1:0]  sum_o,
    output wire        [WIDTH-1:0]  carry_o
);
    timeunit 1ns;
    timeprecision 1ps;

    localparam int unsigned NROW = 32'd17;
    wire [WIDTH-1:0] a_ext = $unsigned(WIDTH'(a));

    // levels: 17 -> 12 -> 8 -> 6 -> 4 -> 3 -> 2
    logic [WIDTH-1:0] l0 [NROW];
    logic [WIDTH-1:0] l1 [12];
    logic [WIDTH-1:0] l2 [8];
    logic [WIDTH-1:0] l3 [6];
    logic [WIDTH-1:0] l4 [4];
    logic [WIDTH-1:0] l5 [3];
    logic [WIDTH-1:0] l6 [2];

    function automatic logic [WIDTH-1:0] fa_s(input logic [WIDTH-1:0] x, y, z);
        return x ^ y ^ z;
    endfunction
    function automatic logic [WIDTH-1:0] fa_c(input logic [WIDTH-1:0] x, y, z);
        return ((x & y) | (y & z) | (x & z)) << 1;
    endfunction

    always_comb begin : p_tree
        for (int i = 0; i < 15; i++) begin
            l0[i] = b[i] ? (a_ext << i) : '0;
        end
        l0[15] = b[15] ? ~(a_ext << 15) : '0;
        l0[16] = WIDTH'(b[15]);
        // 17 -> 12: five 3:2 groups, two rows passed through
        for (int g = 0; g < 5; g++) begin
            l1[2*g]   = fa_s(l0[3*g], l0[3*g+1], l0[3*g+2]);
            l1[2*g+1] = fa_c(l0[3*g], l0[3*g+1], l0[3*g+2]);
        end
        l1[10] = l0[15]; l1[11] = l0[16];
        // 12 -> 8
        for (int g = 0; g < 4; g++) begin
            l2[2*g]   = fa_s(l1[3*g], l1[3*g+1], l1[3*g+2]);
            l2[2*g+1] = fa_c(l1[3*g], l1[3*g+1], l1[3*g+2]);
        end
        // 8 -> 6
        for (int g = 0; g < 2; g++) begin
            l3[2*g]   = fa_s(l2[3*g], l2[3*g+1], l2[3*g+2]);
            l3[2*g+1] = fa_c(l2[3*g], l2[3*g+1], l2[3*g+2]);
        end
        l3[4] = l2[6]; l3[5] = l2[7];
        // 6 -> 4
        for (int g = 0; g < 2; g++) begin
            l4[2*g]   = fa_s(l3[3*g], l3[3*g+1], l3[3*g+2]);
            l4[2*g+1] = fa_c(l3[3*g], l3[3*g+1], l3[3*g+2]);
        end
        // 4 -> 3
        l5[0] = fa_s(l4[0], l4[1], l4[2]);
        l5[1] = fa_c(l4[0], l4[1], l4[2]);
        l5[2] = l4[3];
        // 3 -> 2
        l6[0] = fa_s(l5[0], l5[1], l5[2]);
        l6[1] = fa_c(l5[0], l5[1], l5[2]);
    end
    assign sum_o   = l6[0];
    assign carry_o = l6[1];
endmodule
