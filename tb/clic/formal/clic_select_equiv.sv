// clic_select_equiv.sv -- hclk500 R7: the bit-by-bit CLIC selection (rtl/clic/clic_select.sv)
// against the five-level compare tree it replaced (clic_select_tree.sv), for every input.
// Run: sby -f tb/clic/formal/clic_select_equiv.sby (combinational, so depth 1 covers all inputs).
module clic_select_equiv
    import garuda_pkg::*;
(
    input wire [31:0]      cand_i,
    input wire [32*8-1:0]  level_i
);
    wire       v_new, v_ref;
    wire [4:0] id_new, id_ref;
    wire [7:0] lv_new, lv_ref;
    clic_select      #(.NUM_SRC(32)) u_new (.cand_i(cand_i), .level_i(level_i),
                                            .valid_o(v_new), .id_o(id_new), .level_o(lv_new));
    clic_select_tree #(.NUM_SRC(32)) u_ref (.cand_i(cand_i), .level_i(level_i),
                                            .valid_o(v_ref), .id_o(id_ref), .level_o(lv_ref));
    always @(*) begin
        a_valid: assert (v_new == v_ref);
        a_id:    assert (id_new == id_ref);
        a_level: assert (lv_new == lv_ref);
    end
endmodule
