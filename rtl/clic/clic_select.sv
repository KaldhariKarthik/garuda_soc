// =============================================================================
// GARUDA SoC - Block 10 : level selection (combinational)
// clic_select.v
//
// Spec: GARUDA-CLIC-SPEC-001 Rev 2.0 Sec.7.3 [N-7.5]..[N-7.8]
//
// Among IDs with enable & pending, pick the highest level; ties go to the
// LOWEST id ([N-7.6]). valid = OR(enable & pending), independent of level
// ([N-7.8]); a level-0 winner is presented and the core's strict compare never
// takes it. No register stage (R-7).
//
// hclk500 R7 (2026-12-16): found bit by bit. Until then a balanced tree of
// 14-bit compares ({level, ~id}, five in series) found the winner; at hclk
// 500 MHz it took about 2,300 ps at SS (HCLK500_LOG section 5.7). Now, for
// level bit 7 down to 0, a candidate stays if it has the bit set or if no
// remaining candidate has it; the bits that some remaining candidate had are
// the winning level. The candidates left all have that level, and the lowest
// ID among them wins. Eight steps of a 32-input OR, no compare. Proven
// equivalent to the tree (tb/clic/formal/clic_select_equiv.sby).
// =============================================================================

module clic_select
    import garuda_pkg::*;
#(
    parameter int unsigned NUM_SRC = 32'd32  // power of two
)(
    input wire [NUM_SRC - 1:0] cand_i,  // enable & pending
    input wire [NUM_SRC * CLIC_LVL_W - 1:0] level_i,
    output wire valid_o,
    output wire [CLIC_ID_W-1:0] id_o,
    output wire [CLIC_LVL_W-1:0] level_o
);
    timeunit 1ns;
    timeprecision 1ps;
    localparam int unsigned NBIT = CLIC_LVL_W;

    // bit b of every source's level, as one NUM_SRC-wide vector per bit
    wire [NUM_SRC-1:0] lvl_bit [NBIT];
    genvar i, b;
    generate
        for (b = 0; b < NBIT; b = b + 1) begin : g_bit
            for (i = 0; i < NUM_SRC; i = i + 1) begin : g_src
                assign lvl_bit[b][i] = level_i[CLIC_LVL_W * i + b];
            end
        end
    endgenerate

    // alive[k]: the candidates still in after the level bits above bit 8-k
    logic [NUM_SRC-1:0]   alive [NBIT + 1];
    logic [CLIC_LVL_W-1:0] max_lvl;
    always_comb begin : p_level
        alive[0] = cand_i;
        for (int k = 0; k < NBIT; k++) begin
            max_lvl[NBIT - 1 - k] = |(alive[k] & lvl_bit[NBIT - 1 - k]);
            alive[k + 1] = max_lvl[NBIT - 1 - k] ? (alive[k] & lvl_bit[NBIT - 1 - k])
                                                 : alive[k];
        end
    end

    // the lowest ID left
    logic [CLIC_ID_W-1:0] low_id;
    always_comb begin : p_lowest
        low_id = '0;
        for (int n = NUM_SRC - 1; n >= 0; n--) begin
            if (alive[NBIT][n]) low_id = CLIC_ID_W'(n);
        end
    end

    assign valid_o = |cand_i;
    assign level_o = max_lvl;
    assign id_o    = low_id;     // 0 when nothing is pending: alive is all 0

endmodule
