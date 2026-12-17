`timescale 1ns/1ps
// =============================================================================
// tb_crg.sv -- Blocks 21/22 (clk_div + reset_ctrl), Rev 4.0 smoke
//
// Spec: GARUDA-CLKRST-SPEC-001 §11 verification plan. Directed, self-checking.
// Covers: t_clk_div2, t_pclk_div2, t_no_cdc_proof (edge subset + pclk_phase),
// t_div_sel, t_div_switch_glitch (all 12 ordered transitions), t_reset_stretch,
// t_wdt_self_cancel, t_reset_domains (DM outside ndmreset), t_rst_reason,
// t_hartreset scope, t_reset_release_order, MEMCTL.ILOCK, PSLVERR.
// =============================================================================
module tb_crg;

    localparam real TREF = 2.0;              // 500 MHz

    reg        refclk = 0;
    reg        ext_rst_n = 1;

    // ---- reset must arrive as an EDGE, not merely be low at time 0 (TB-22) ---
    // A Verilog async reset is edge-sensitive in simulation: `always @(... or
    // negedge rst_n)` is not evaluated just because rst_n is already low when
    // the run starts. A reset declared `= 0` therefore produces no negedge
    // ever, and every flop whose only reset is that signal stays X for the
    // whole simulation -- and `q <= ~q` on a clock divider keeps X forever, so
    // the derived clock and its reset never resolve. Real silicon resets on a
    // LEVEL and cannot behave this way; it is a simulation artefact, so the fix
    // belongs here. Declare the reset de-asserted and assert it at time 0.
    initial #0 ext_rst_n = 1'b0;

    reg        wdt_req = 0, ndm_req = 0, hart_req = 0;

    reg        psel = 0, penable = 0, pwrite = 0;
    reg [11:0] paddr = 0;
    reg [31:0] pwdata = 0;
    wire [31:0] prdata;
    wire       pready, pslverr;

    wire aon, hclk, pclk, pclk_phase, div_busy;
    wire [1:0] div_act, div_sel;
    wire hreset_n, preset_n, core_rst_n, dm_rst_n, ext_hrst_n, ilock;

    always #(TREF/2) refclk = ~refclk;

    wire fast, fast_act;   // RSTCTL.FAST, CLKSTAT.FASTACT (R1)
    clk_div u_clkdiv (
        .refclk(refclk), .ext_rst_n(ext_rst_n), .div_sel_i(div_sel), .fast_i(fast),
        .aon_clk(aon), .hclk(hclk), .pclk(pclk), .pclk_phase_o(pclk_phase),
        .div_act_o(div_act), .fast_act_o(fast_act), .div_busy_o(div_busy));

    reset_ctrl u_rst (
        .aon_clk(aon), .hclk(hclk), .pclk(pclk),
        .ext_rst_n(ext_rst_n), .wdt_rst_req_i(wdt_req),
        .ndm_rst_req_i(ndm_req), .hartreset_req_i(hart_req), .boot_sel_i(1'b1),
        .psel_i(psel), .penable_i(penable), .pwrite_i(pwrite), .paddr_i(paddr),
        .pwdata_i(pwdata), .prdata_o(prdata), .pready_o(pready), .pslverr_o(pslverr),
        .div_sel_o(div_sel), .div_act_i(div_act), .fast_o(fast), .fast_act_i(fast_act),
        .ilock_o(ilock),
        .hreset_n(hreset_n), .preset_n(preset_n), .core_rst_n(core_rst_n),
        .dm_rst_n(dm_rst_n), .ext_hrst_n(ext_hrst_n));

    // ---------------------------------------------------------------- scoreboard
    integer checks = 0, fails = 0;
    task automatic check(input bit cond, input string what);
        checks++;
        if (!cond) begin fails++; $display("[FAIL] %s  (t=%0t)", what, $time); end
        else             $display("[PASS] %s", what);
    endtask

    // ---------------------------------------------------------------- monitors
    // pclk rising edges must coincide with hclk rising edges (no-CDC argument)
    realtime t_hrise = 0, t_prise = 0;
    integer  subset_viol = 0, phase_viol = 0;
    always @(posedge hclk) t_hrise = $realtime;
    always @(posedge pclk) begin
        t_prise = $realtime;
        #0.001;
        if (t_hrise != t_prise) subset_viol++;
    end
    // pclk_phase sampled at an hclk edge => pclk rises on that edge. Both are
    // looked at a little after the edge, when neither can still move: the phase
    // seen now is the one of the cycle that just began, so its complement is
    // the phase the closing edge had, and pclk must be high exactly then.
    // (The first version compared a non-blocking copy with pclk 0.01 ns later
    // and depended on pclk arriving one simulation step after hclk: SIM-1.)
    always @(posedge hclk) begin
        #0.01;
        if (hreset_n && (pclk !== ~pclk_phase)) phase_viol++;
    end
    // shortest hclk high/low phase seen (glitch detector)
    realtime t_hedge = 0, min_phase = 1e9;
    always @(hclk) begin
        if (t_hedge > 0 && ($realtime - t_hedge) < min_phase) min_phase = $realtime - t_hedge;
        t_hedge = $realtime;
    end

    // ---------------------------------------------------------------- APB
    task automatic apb_wr(input [11:0] a, input [31:0] d, output bit err);
        @(posedge pclk); #0.1;
        psel = 1; pwrite = 1; paddr = a; pwdata = d; penable = 0;
        @(posedge pclk); #0.1; penable = 1;
        @(posedge pclk); err = pslverr; #0.1;
        psel = 0; penable = 0; pwrite = 0;
    endtask
    task automatic apb_rd(input [11:0] a, output [31:0] d, output bit err);
        @(posedge pclk); #0.1;
        psel = 1; pwrite = 0; paddr = a; penable = 0;
        @(posedge pclk); #0.1; penable = 1;
        #0.5; d = prdata; err = pslverr;
        @(posedge pclk); #0.1;
        psel = 0; penable = 0;
    endtask

    task automatic measure(output realtime ph, output realtime pp);
        realtime a, b;
        @(posedge hclk); a = $realtime; @(posedge hclk); b = $realtime; ph = b - a;
        @(posedge pclk); a = $realtime; @(posedge pclk); b = $realtime; pp = b - a;
    endtask

    // hclk500 A: pclk is whole hclk pulses; pw = pclk high time, hw = hclk high time
    task automatic measure_pulse(output realtime pw, output realtime hw);
        realtime a;
        @(posedge pclk); a = $realtime; @(negedge pclk); pw = $realtime - a;
        @(posedge hclk); a = $realtime; @(negedge hclk); hw = $realtime - a;
    endtask
    realtime pw, hw;

    // wait for a reset to assert then measure how long hreset_n stays low
    // hclk500 B: the divider's own busy (div_busy) first, then CLKSTAT.DIVBUSY as
    // software sees it: it stays 1 for the synchroniser round trip after a write
    task automatic wait_idle();
        reg [31:0] r; bit e;
        int n;
        wait (!div_busy);
        n = 0;
        do begin
            apb_rd(12'h008, r, e);
            n++;
        end while (r[2] && n < 200);
        check(!r[2], $sformatf("CLKSTAT.DIVBUSY falls after a ratio change (%0d reads)", n));
    endtask
    task automatic reset_width(output realtime w);
        realtime a;
        if (hreset_n) @(negedge hreset_n);
        a = $realtime;
        @(posedge hreset_n);
        w = $realtime - a;
    endtask

    realtime ph, pp, w, t_rel_ext, t_hrel, t_prel;
    reg [31:0] rd; bit err;
    int i, j;

    initial begin
        $display("=== tb_crg: Blocks 21/22 Rev 4.0 ===");
        // ---- power-on --------------------------------------------------------
        #100 ext_rst_n = 1; t_rel_ext = $realtime;
        @(posedge hreset_n); t_hrel = $realtime;
        @(posedge preset_n); t_prel = $realtime;
        check((t_hrel - t_rel_ext) >= 1024*TREF, "t_reset_stretch: power-on hreset_n held >= 1024 refclk");
        check(t_prel >= t_hrel, "t_reset_release_order: preset_n after hreset_n");
        check(core_rst_n && dm_rst_n && ext_hrst_n, "all functional resets released after power-on");

        // ---- clocks at DIV2 ---------------------------------------------------
        measure(ph, pp);
        check(ph == 2*TREF, "t_clk_div2: hclk = refclk/2 (4 ns)");
        check(pp == 4*TREF, "t_pclk_div2: pclk = hclk/2 (8 ns)");
        measure_pulse(pw, hw);
        check(pw == hw && pw == TREF, $sformatf("t_pclk_pulse: DIV2 pclk high %0.1f ns = hclk high %0.1f ns", pw, hw));

        apb_rd(12'h000, rd, err);
        check(rd == 32'h1 && !err, "t_rst_reason: EXT after power-on");
        apb_rd(12'h008, rd, err);
        check(rd[2:0] == 3'b000, "CLKSTAT: DIVACT=DIV2, not busy");
        check(rd[8] == 1'b1, "CLKSTAT[8] reflects the boot_sel pin (D-19)");

        // ---- every ratio, and all 12 ordered transitions -----------------------
        min_phase = 1e9;
        for (i = 0; i < 4; i++) for (j = 0; j < 4; j++) if (i != j) begin
            apb_wr(12'h004, i << 8, err);
            repeat (40) @(posedge refclk);
            apb_wr(12'h004, j << 8, err);
            repeat (40) @(posedge refclk);
            wait_idle();
            measure(ph, pp);
            check(ph == (2.0*TREF)*(1 << j) && pp == 2*ph,
                  $sformatf("t_div_sel: %0d -> %0d gives DIV%0d (hclk %0.0f ns, pclk %0.0f ns)",
                            i, j, 2 << j, ph, pp));
            measure_pulse(pw, hw);
            check(pw == hw && pw == TREF * (1 << j),
                  $sformatf("t_pclk_pulse: DIV%0d pclk high %0.1f ns = hclk high %0.1f ns", 2 << j, pw, hw));
        end
        check(min_phase >= TREF, $sformatf("t_div_switch_glitch: shortest hclk phase %0.1f ns >= 2 ns", min_phase));
        apb_rd(12'h008, rd, err);
        check(rd[1:0] == div_sel && !rd[2], "CLKSTAT.DIVACT tracks DIVSEL");

        // ---- R1 (hclk500): FAST = DIV1, entered from and left to every DIVSEL ---
        min_phase = 1e9;
        for (j = 0; j < 4; j++) begin
            apb_wr(12'h004, j << 8, err);
            repeat (40) @(posedge refclk);
            wait_idle();
            apb_wr(12'h004, (1 << 10) | (j << 8), err);
            repeat (40) @(posedge refclk);
            wait_idle();
            measure(ph, pp);
            apb_rd(12'h008, rd, err);
            check(ph == TREF && pp == 2*TREF && rd[3] && !rd[2] && rd[1:0] == j,
                  $sformatf("t_fast: DIV%0d -> FAST gives hclk %0.0f ns, pclk %0.0f ns, FASTACT %0d",
                            2 << j, ph, pp, rd[3]));
            measure_pulse(pw, hw);
            check(pw == hw && pw == TREF / 2.0,
                  $sformatf("t_pclk_pulse: FAST pclk high %0.2f ns = hclk high %0.2f ns", pw, hw));
            apb_wr(12'h004, j << 8, err);
            repeat (40) @(posedge refclk);
            wait_idle();
            measure(ph, pp);
            apb_rd(12'h008, rd, err);
            check(ph == (2.0*TREF)*(1 << j) && pp == 2*ph && !rd[3] && rd[1:0] == j,
                  $sformatf("t_fast: FAST -> DIVSEL %0d gives DIV%0d (hclk %0.0f ns)", j, 2 << j, ph));
        end
        // DIVSEL written while FAST is set: hclk stays refclk, DIVACT follows DIVSEL
        apb_wr(12'h004, (1 << 10) | (2 << 8), err);
        repeat (40) @(posedge refclk);
        wait_idle();
        apb_wr(12'h004, (1 << 10) | (3 << 8), err);
        repeat (40) @(posedge refclk);
        wait_idle();
        measure(ph, pp);
        apb_rd(12'h008, rd, err);
        check(ph == TREF && rd[3] && rd[1:0] == 2'd3, "t_fast: DIVSEL change under FAST keeps hclk = refclk");
        check(min_phase >= TREF / 2.0,
              $sformatf("t_fast_glitch: shortest hclk phase %0.2f ns >= 1 ns", min_phase));
        apb_wr(12'h004, 0, err);
        repeat (40) @(posedge refclk);
        wait_idle();

        // leave the chip at DIV4 to prove DIVSEL survives SWRST ([N-6.5])
        apb_wr(12'h004, 1 << 8, err);
        wait_idle();

        // ---- hclk500 B: DIVSEL / FAST rewritten before the divider has taken the first
        // write (A -> B -> A), and random rewrites. reset_ctrl_sva a_divbusy_truth checks on
        // every pclk edge that CLKSTAT.DIVBUSY = 0 only with the divider at the RSTCTL ratio.
        for (i = 0; i < 8; i++) for (j = 0; j < 8; j++) if (i != j) begin
            apb_wr(12'h004, i << 8, err);
            wait_idle();
            apb_wr(12'h004, j << 8, err);
            repeat (j % 4) @(posedge pclk);
            apb_wr(12'h004, i << 8, err);
            wait_idle();
            measure(ph, pp);
            apb_rd(12'h008, rd, err);
            check(rd[3:0] == {i[2], 1'b0, i[1:0]} && ph == ((i & 4) ? TREF : (2.0*TREF)*(1 << (i & 3))),
                  $sformatf("t_divsel_rewrite: %0d -> %0d -> %0d settles at %0d (CLKSTAT %03b, hclk %0.0f ns)",
                            i, j, i, i, rd[3:0], ph));
        end
        for (int k = 0; k < 200; k++) begin
            apb_wr(12'h004, ($urandom % 8) << 8, err);
            repeat ($urandom % 24) @(posedge pclk);
        end
        apb_wr(12'h004, 1 << 8, err);
        wait_idle();
        measure(ph, pp);
        check(ph == 4*TREF, $sformatf("t_divsel_random: 200 random RSTCTL writes, then DIV4 (hclk %0.0f ns)", ph));

        // ---- MEMCTL.ILOCK RW1S sticky -----------------------------------------
        apb_wr(12'h020, 32'h1, err);
        check(ilock, "MEMCTL.ILOCK set by writing 1");
        apb_wr(12'h020, 32'h0, err);
        check(ilock, "MEMCTL.ILOCK not cleared by writing 0");

        // ---- SWRST -------------------------------------------------------------
        fork apb_wr(12'h004, (1 << 8) | 1, err); reset_width(w); join
        check(w >= 1024*TREF, $sformatf("t_reset_stretch: SWRST reset %0.0f ns >= 1024 refclk", w));
        @(posedge preset_n);
        apb_rd(12'h000, rd, err);
        check(rd == 32'h8, "t_rst_reason: SW after SWRST (EXT replaced)");
        apb_rd(12'h004, rd, err);
        check(rd[9:8] == 2'b01, "DIVSEL survives SWRST");
        check(!ilock, "ILOCK cleared by SWRST");
        // hclk500 B: a write that sets SWRST does not change DIVSEL or FAST (CRG-3 (2), now a
        // rule): RSTCTL = 1 from DIV4 leaves DIV4, and FAST written with SWRST is not taken
        fork apb_wr(12'h004, 32'h1, err); reset_width(w); join
        @(posedge preset_n);
        apb_rd(12'h004, rd, err);
        check(rd[10:8] == 3'b001, $sformatf("t_swrst_keeps_ratio: RSTCTL = 1 at DIV4 leaves DIV4, no FAST (RSTCTL %03b)", rd[10:8]));
        fork apb_wr(12'h004, (1 << 10) | (1 << 8) | 1, err); reset_width(w); join
        @(posedge preset_n);
        apb_rd(12'h004, rd, err);
        check(rd[10:8] == 3'b001, $sformatf("t_swrst_keeps_ratio: FAST written with SWRST is not taken (RSTCTL %03b)", rd[10:8]));
        // R1: FAST has the reset of DIVSEL (the pin only)
        apb_wr(12'h004, (1 << 10) | (1 << 8), err);
        wait_idle();
        fork apb_wr(12'h004, (1 << 10) | (1 << 8) | 1, err); reset_width(w); join
        @(posedge preset_n);
        apb_rd(12'h004, rd, err);
        check(rd[10:8] == 3'b101, "FAST and DIVSEL survive SWRST");
        apb_rd(12'h008, rd, err);
        check(rd[3], "FASTACT after SWRST with FAST set");
        // hclk500 B: software reset while FAST is active (the pclk -> aon_clk request crossing
        // at the fastest pclk)
        fork apb_wr(12'h004, (1 << 10) | (1 << 8) | 1, err); reset_width(w); join
        @(posedge preset_n);
        apb_rd(12'h000, rd, err);
        check(rd == 32'h8 && w >= 1024*TREF, $sformatf("t_swrst_fast: SWRST under FAST, RSTREASON %0h, reset %0.0f ns", rd, w));
        apb_wr(12'h004, 1 << 8, err);
        repeat (40) @(posedge refclk);
        wait_idle();

        // ---- watchdog: one-hclk pulse -> full-length reset ------------------------
        @(posedge hclk); #0.1 wdt_req = 1;
        @(posedge hclk); #0.1 wdt_req = 0;
        // hclk500 B: the request passes a 2-flop synchroniser on aon_clk first
        repeat (4) @(posedge aon);
        #1 check(!dm_rst_n || !hreset_n, "watchdog request asserts reset");
        reset_width(w);
        check(w >= 1024*TREF, $sformatf("t_wdt_self_cancel: 1-cycle WDT pulse -> %0.0f ns reset", w));
        check(ext_hrst_n, "t_reset_domains: watchdog request domain (ext-only) not reset by WDT");
        @(posedge preset_n);
        apb_rd(12'h000, rd, err);
        check(rd == 32'h2, "t_rst_reason: WDT");

        // ---- ndmreset: DM stays alive ----------------------------------------------
        @(posedge hclk); #0.1 ndm_req = 1;
        repeat (20) @(posedge hclk);
        check(!hreset_n && !core_rst_n && dm_rst_n, "t_ndmreset_dm_alive: system reset, DM not reset");
        #0.1 ndm_req = 0;
        @(posedge preset_n);
        check(dm_rst_n, "DM never reset across ndmreset");
        apb_rd(12'h000, rd, err);
        check(rd == 32'h4, "t_rst_reason: NDM");

        // ---- W1C and SETBOOTFAIL -----------------------------------------------------
        apb_wr(12'h004, (1 << 8) | (1 << 4), err);
        apb_rd(12'h000, rd, err);
        check(rd == 32'h14, "RSTCTL.SETBOOTFAIL sets RSTREASON.BOOTFAIL");
        apb_wr(12'h000, 32'h1F, err);
        apb_rd(12'h000, rd, err);
        check(rd == 32'h0, "RSTREASON W1C clears all bits");

        // ---- hartreset: core only ---------------------------------------------------------
        @(posedge hclk); #0.1 hart_req = 1;
        repeat (4) @(posedge hclk);
        check(!core_rst_n && hreset_n && preset_n && dm_rst_n, "t_hartreset: core reset, fabric alive");
        #0.1 hart_req = 0;
        repeat (4) @(posedge hclk);
        check(core_rst_n, "hartreset release is immediate (not stretched)");

        // ---- V1 (hclk500): the reset pin while FAST is active ---------------------------
        // t_chip_cov's FAST build fired a_pclk_ratio just after an ext_rst_n pulse taken with
        // FAST on. FAST has the reset of the pin only, so the pin is the one reset that moves
        // the clock from refclk back to the slow leg, and DIVSEL back to /2 at the same time.
        // Each DIVSEL under FAST (t_chip_cov run 3 had /16), at eight phases of refclk.
        for (int k = 0; k < 32; k++) begin
            apb_wr(12'h004, (1 << 10) | ((k / 8) << 8), err);
            wait (fast_act);
            repeat (10) @(posedge refclk);
            #((k % 8) * TREF / 8.0) ext_rst_n = 1'b0;
            #200 ext_rst_n = 1'b1;
            @(posedge preset_n);
            measure(ph, pp);
            apb_rd(12'h004, rd, err);
            check(!fast_act && rd[10] == 1'b0 && ph == 2 * TREF,
                  $sformatf("t_fast_extrst: pin at refclk phase %0d/8 under FAST, DIVSEL %0d -> DIV2 (hclk %0.0f ns, FASTACT %0d)",
                            k % 8, k / 8, ph, fast_act));
        end

        // ---- unmapped offset ------------------------------------------------------------
        apb_rd(12'h00C, rd, err);
        check(err, "PSLVERR on unmapped offset 0x00C");
        apb_rd(12'h004, rd, err);
        check(!err, "no PSLVERR on RSTCTL");

        // ---- global monitors ----------------------------------------------------------
        check(subset_viol == 0, $sformatf("t_no_cdc_proof: every pclk rise is an hclk rise (%0d viol)", subset_viol));
        check(phase_viol == 0, $sformatf("a_pclk_phase: pclk rises after every pclk_phase (%0d viol)", phase_viol));

        $display("tb_crg: checks=%0d  FAIL=%0d", checks, fails);
        $display("RESULT: %s", fails ? "FAILED" : "PASSED");
        $finish;
    end

    initial begin #2_000_000; $display("TIMEOUT"); $display("RESULT: FAILED"); $finish; end
endmodule
