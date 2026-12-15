//=============================================================================
// GARUDA SoC -- Block I: Processor Core
// mul_pipe.sv -- three-cycle 32x32 multiplier (MUL / MULH / MULHSU / MULHU)
//
// hclk500 R4 (2026-12-16). At hclk 500 MHz the single-cycle mul32 took
// 1647 ps of the 2000 ps period at SS (pnr_r12, HCLK500_LOG section 5.4).
// The multiply now takes three EX cycles; the core holds the pipeline on the
// DSU hold path (PC, IF/ID, ID/EX held, a bubble into EX/MEM) until the
// last one.
//
//   cycle 0  ld_op_i:  the forwarded operands and funct3 are registered.
//   cycle 1  ld_pp_i:  four 17x17 signed partial products of the registered
//                      operands are registered.
//   cycle 2  result_o: the sum of the partial products, through the EX
//                      result mux into EX/MEM.
//
// Arithmetic: both operands are sign- or zero-extended to 33 bits as in mul32
// (funct3 selects the signedness), then split into a 17-bit signed high part
// and a 16-bit unsigned low part, which is taken as a 17-bit signed value
// with a 0 sign bit: x = xh * 2^16 + xl exactly. Then
//   a * b = ah*bh * 2^32 + (ah*bl + al*bh) * 2^16 + al*bl
// with every product 17x17 signed (34 bits). The low 64 bits of the sum are
// the 64-bit product mul32 forms.
//
// The sequencing (when ld_op_i and ld_pp_i rise) is the core's
// (garuda_core_top, p_mul_cnt). Simulation: result_o is checked against mul32
// on the operands registered in cycle 0 (a_mul_pipe_equiv).
//=============================================================================
module mul_pipe
    import garuda_pkg::*;
    import core_ex_pkg::*;
(
    input wire gclk,
    input wire core_rst_n,
    input wire ld_op_i,                     // cycle 0: register the operands
    input wire ld_pp_i,                     // cycle 1: register the partial products
    input wire [WORD_W-1:0] rs1_val,
    input wire [WORD_W-1:0] rs2_val,
    input wire [FUNCT3_W-1:0] funct3_fld,
    output wire [WORD_W-1:0] result
);
    timeunit 1ns;
    timeprecision 1ps;

    localparam int unsigned PART_W = 32'd17;   // signed part width
    localparam int unsigned PP_W   = 32'd34;   // 17x17 signed product

    // ---- cycle 0: operands --------------------------------------------------
    reg [WORD_W-1:0]   a_q, b_q;
    reg [FUNCT3_W-1:0] f3_q;
    always_ff @(posedge gclk or negedge core_rst_n) begin : p_op
        if (!core_rst_n) begin
            a_q <= '0; b_q <= '0; f3_q <= '0;
        end else if (ld_op_i) begin
            a_q <= rs1_val; b_q <= rs2_val; f3_q <= funct3_fld;
        end
    end

    // ---- cycle 1: partial products --------------------------------------------
    wire a_signed = (f3_q == MUL_MUL) | (f3_q == MUL_MULH) | (f3_q == MUL_MULHSU);
    wire b_signed = (f3_q == MUL_MUL) | (f3_q == MUL_MULH);
    wire signed [PART_W-1:0] ah = $signed({a_signed & a_q[31], a_q[31:16]});
    wire signed [PART_W-1:0] bh = $signed({b_signed & b_q[31], b_q[31:16]});
    wire signed [PART_W-1:0] al = $signed({1'b0, a_q[15:0]});
    wire signed [PART_W-1:0] bl = $signed({1'b0, b_q[15:0]});

    reg signed [PP_W-1:0] hh_q, hl_q, lh_q, ll_q;
    reg                   hi_q;            // the result is the high word
    always_ff @(posedge gclk or negedge core_rst_n) begin : p_pp
        if (!core_rst_n) begin
            hh_q <= '0; hl_q <= '0; lh_q <= '0; ll_q <= '0; hi_q <= 1'b0;
        end else if (ld_pp_i) begin
            hh_q <= ah * bh;
            hl_q <= ah * bl;
            lh_q <= al * bh;
            ll_q <= al * bl;
            hi_q <= (f3_q != MUL_MUL);
        end
    end

    // ---- cycle 2: sum ---------------------------------------------------------
    wire signed [DWORD_W-1:0] product = (DWORD_W'(hh_q) <<< 32)
                                      + (DWORD_W'(hl_q) <<< 16)
                                      + (DWORD_W'(lh_q) <<< 16)
                                      +  DWORD_W'(ll_q);
    assign result = hi_q ? product[63:32] : product[31:0];

`ifndef SYNTHESIS
    // Reference: the single-cycle multiplier on the operands of cycle 0. The
    // check runs in the cycle after ld_pp_i (the result cycle).
    wire [WORD_W-1:0] ref_result;
    mul32 u_ref (.rs1_val(a_q), .rs2_val(b_q), .funct3_fld(f3_q), .result(ref_result));
    reg chk_q;
    always_ff @(posedge gclk or negedge core_rst_n) begin : p_chk
        if (!core_rst_n) chk_q <= 1'b0;
        else             chk_q <= ld_pp_i;
    end
`ifndef __ICARUS__
    a_mul_pipe_equiv: assert property (@(posedge gclk) disable iff (!core_rst_n)
        (chk_q && !ld_op_i) |-> (result == ref_result))
        else $error("[SVA-FAIL] mul_pipe result %08h, mul32 %08h", result, ref_result);
`endif
`endif
endmodule
