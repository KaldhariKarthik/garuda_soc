// mul_pipe_altops.v -- FORMAL ONLY: mul_pipe (hclk500 R4, three cycles) with the
// RISCV_FORMAL_ALTOPS functions in place of the product, as mul32_altops.v does
// for mul32. The registers and their loads are those of rtl/core/mul_pipe.sv, so
// the core's three-cycle sequencing (garuda_core_top p_mul_cnt) is what is checked;
// the arithmetic is checked by tb_mul32 and the mul_pipe equivalence assertion.
`timescale 1ns/1ps
module mul_pipe (
    input  wire        gclk,
    input  wire        core_rst_n,
    input  wire        ld_op_i,
    input  wire        ld_pp_i,
    input  wire [31:0] rs1_val,
    input  wire [31:0] rs2_val,
    input  wire [2:0]  funct3_fld,
    output wire [31:0] result
);
    reg [31:0] a_q, b_q, r_q;
    reg [2:0]  f3_q;
    always @(posedge gclk or negedge core_rst_n)
        if (!core_rst_n) begin a_q <= 0; b_q <= 0; f3_q <= 0; end
        else if (ld_op_i) begin a_q <= rs1_val; b_q <= rs2_val; f3_q <= funct3_fld; end
    wire [31:0] alt = (f3_q[1:0] == 2'd0) ? ((a_q + b_q) ^ 32'h5876063e) :   // MUL
                      (f3_q[1:0] == 2'd1) ? ((a_q + b_q) ^ 32'hf6583fb7) :   // MULH
                      (f3_q[1:0] == 2'd2) ? ((a_q - b_q) ^ 32'hecfbe137) :   // MULHSU
                                            ((a_q + b_q) ^ 32'h949ce5e8);    // MULHU
    always @(posedge gclk or negedge core_rst_n)
        if (!core_rst_n) r_q <= 0;
        else if (ld_pp_i) r_q <= alt;
    assign result = r_q;
endmodule
