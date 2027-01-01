// tb_dsu_mult_cs_exhaustive.sv -- hclk500 R6: mult_16x16_cs against a*b for all 2^32 operand pairs.
// Run 2026-12-16 (Verilator 5.053-devel, -O3): 4294967296 vectors, 0 wrong, 12 min 43 s.
// Build: verilator --binary -O3 --top-module tb_ex rtl/common/garuda_pkg.sv rtl/dsu/mult_16x16_cs.sv <this file>
module tb_ex;
    import garuda_pkg::*;
    logic signed [15:0] a, b;
    wire [48:0] s, c;
    mult_16x16_cs u (.a(a), .b(b), .sum_o(s), .carry_o(c));
    initial begin
        longint bad = 0, n = 0;
        for (int i = 0; i < 65536; i++) for (int j = 0; j < 65536; j++) begin
            a = i[15:0]; b = j[15:0]; #1;
            if ((s + c) !== $unsigned(49'(32'(a) * 32'(b)))) bad++;
            n++;
        end
        $display("mult_16x16_cs exhaustive: %0d vectors, %0d wrong", n, bad);
        if (bad == 0) $display("ALL CHECKS PASSED");
        $finish;
    end
endmodule
