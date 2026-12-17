`timescale 1ns/1ps
// =============================================================================
// GARUDA SoC - Block 22 : properties for the clock divider
// clk_div_sva.sv
//
// Spec: GARUDA-CLKRST-SPEC-001 section 7.1 to 7.3. Plan:
// tb/clk_div/GARUDA_CLKRST_vplan.csv; each property names its feature. Bound to
// clk_div, so the properties run in the block bench, in the UVM environment and
// in every chip simulation. Several of them are about time, not cycles (a
// clock's width, two edges at the same instant), and are written with
// $realtime. Not compiled for synthesis or lint.
// =============================================================================
`ifndef SYNTHESIS
`ifndef __ICARUS__
// Icarus Verilog does not parse concurrent assertions; under it this file is
// empty and the block is simulated without its properties (TOOL-B2).
module clk_div_sva (
    input wire       refclk,
    input wire       ext_rst_n,
    input wire [1:0] div_sel_i,
    input wire       fast_i,           // R1 (hclk500): RSTCTL.FAST, hclk = refclk
    input wire       hclk, pclk, pclk_phase_o,
    input wire [1:0] div_act_o,
    input wire       fast_act_o,
    input wire       div_busy_o
);
    // ---- the reference period, measured -----------------------------------
    realtime t_ref_rise = 0, t_ref = 0;
    always @(posedge refclk) begin
        if (t_ref_rise != 0) t_ref = $realtime - t_ref_rise;
        t_ref_rise = $realtime;
    end

    // ---- F09, F13, F14: every half period of hclk is the selected ratio; never shorter
    //      than the fastest ratio's, whatever is being changed ---------------
    // R1 (hclk500): the fastest ratio is now DIV1 (FASTACT), whose half period is half
    // the reference period. {FASTACT, DIVACT} is the active ratio.
    realtime t_hclk = 0, t_hclk_rise = 0, w, w_exp;
    integer  settled = 0;                       // hclk half periods since the ratio last changed
    reg [2:0] act_prev = 3'b000;
    always @(hclk) if (ext_rst_n === 1'b1) begin
        w_exp = fast_act_o ? t_ref / 2 : t_ref * (1 << div_act_o);
        if (t_hclk != 0 && t_ref != 0) begin
            w = $realtime - t_hclk;
            a_div_no_glitch: assert (w >= t_ref * 0.5 * 0.999)
                else $error("[SVA-FAIL] a_div_no_glitch: an hclk %s time of %0t, the reference period is %0t", hclk ? "low" : "high", w, t_ref);
            if ({fast_act_o, div_act_o} == act_prev && !div_busy_o && settled >= 2)
                a_hclk_ratio: assert (w >= w_exp * 0.999 && w <= w_exp * 1.001)
                    else $error("[SVA-FAIL] a_hclk_ratio: hclk half period %0t with FASTACT %0d DIVACT %0d, expected %0t", w, fast_act_o, div_act_o, w_exp);
        end
        settled  = ({fast_act_o, div_act_o} == act_prev && !div_busy_o) ? settled + 1 : 0;
        act_prev = {fast_act_o, div_act_o};
        t_hclk   = $realtime;
        if (hclk) t_hclk_rise = $realtime;
    end
    always @(negedge ext_rst_n) begin t_hclk = 0; settled = 0; end

    // ---- F11: pclk is whole hclk pulses (hclk500 A, 2026-12-17) ----------------
    // pclk is hclk through a latch clock gate. Gating safety: pclk rises only with an
    // hclk rise and falls only with an hclk fall, and is never high while hclk is low;
    // so every pclk pulse is one whole hclk high phase (the minimum pulse width).
    // TB-34: not at time 0 (a two-state simulator's initial value is not an edge).
    // pclk changes in the same simulation step as hclk; the edge times are compared
    // one picosecond later, when both have been recorded.
    realtime t_hclk_fall = 0, t_pchg = 0, t_prise = 0;
    always @(negedge hclk) t_hclk_fall = $realtime;
    always @(pclk) if (ext_rst_n === 1'b1 && $realtime != 0) begin
        t_pchg = $realtime;
        #0.001;
        // (not when the reset pin fell in that picosecond: the dividers are then cleared)
        if (ext_rst_n === 1'b1) begin
            if (pclk === 1'b1) begin
                a_pclk_whole_pulse: assert (t_pchg == t_hclk_rise && hclk === 1'b1)
                    else $error("[SVA-FAIL] a_pclk_whole_pulse: pclk rose at %0t, the last hclk rise was at %0t", t_pchg, t_hclk_rise);
                t_prise = t_pchg;
            end else begin
                a_pclk_whole_pulse_fall: assert (t_pchg == t_hclk_fall && hclk === 1'b0)
                    else $error("[SVA-FAIL] a_pclk_whole_pulse_fall: pclk fell at %0t, the last hclk fall was at %0t", t_pchg, t_hclk_fall);
                if (t_prise != 0 && t_ref != 0)
                    a_pclk_width: assert (t_pchg - t_prise >= t_ref * 0.5 * 0.999 && t_pchg - t_prise == t_hclk_fall - t_hclk_rise)
                        else $error("[SVA-FAIL] a_pclk_width: a pclk pulse of %0t, hclk high phase %0t", t_pchg - t_prise, t_hclk_fall - t_hclk_rise);
            end
        end
    end
    always @(negedge ext_rst_n) begin t_prise = 0; end
    // never high while hclk is low (a glitch the edge checks above could miss)
    always @(negedge hclk) if (ext_rst_n === 1'b1) begin
        #0.001;
        if (ext_rst_n === 1'b1)
            a_pclk_low_when_hclk_low: assert (pclk === 1'b0)
                else $error("[SVA-FAIL] a_pclk_low_when_hclk_low at %0t", $realtime);
    end

    // TB-A5 (ruling D-32, 2026-11-04): hclk stops while the raw reset is low, and a
    // simulator that tests disable iff only on a clock tick (Verilator) judged an attempt
    // begun before a warm reset after it. hclk_seen counts the rises since the reset;
    // the two properties below skip the first one.
    reg [1:0] hclk_seen;
    always @(posedge hclk or negedge ext_rst_n)
        if (!ext_rst_n)            hclk_seen <= 2'd0;
        else if (hclk_seen != 2'd2)  hclk_seen <= hclk_seen + 2'd1;

    // ---- F10: pclk pulses on every second hclk cycle ------------------------------
    // Sampled at the hclk FALLING edge, where the sampled pclk is 1 in a cycle with a
    // pulse and 0 in one without; it alternates. Same-edge form (TB-A25): from the
    // second hclk cycle after the pin reset, so no attempt spans a reset.
    a_pclk_ratio: assert property (@(negedge hclk) disable iff (!ext_rst_n)
        (hclk_seen == 2'd2) |-> (pclk != $past(pclk)))
        else $error("[SVA-FAIL] a_pclk_ratio");
    // ---- F12: pclk_phase is 1 exactly in the hclk cycle that ends with a pclk rise --
    // At the hclk falling edge: pclk_phase moved on the rise that started this cycle,
    // so it is 0 in the cycle with a pclk pulse and 1 in the cycle before the next
    // one: pclk_phase == !pclk at every hclk fall. (Same statement as before hclk500
    // A, when pclk was a 50 % toggle and pclk_phase its complement.)
    a_pclk_phase: assert property (@(negedge hclk) disable iff (!ext_rst_n)
        (hclk_seen == 2'd0) || (pclk_phase_o == !pclk))
        else $error("[SVA-FAIL] a_pclk_phase");
    // ---- F14: a requested ratio is in effect within one full count of the dividers,
    //      and DIVBUSY is up until then ---------------------------------------------
    a_div_takes_effect: assert property (@(posedge refclk) disable iff (!ext_rst_n)
        (ext_rst_n && div_act_o != div_sel_i) |-> ##[1:40] (div_act_o == div_sel_i || $changed(div_sel_i)))
        else $error("[SVA-FAIL] a_div_takes_effect: DIVSEL %0d not in effect after 40 reference cycles", div_sel_i);
    a_div_busy: assert property (@(posedge refclk) disable iff (!ext_rst_n)
        (div_act_o != div_sel_i || fast_act_o != fast_i) |-> div_busy_o)
        else $error("[SVA-FAIL] a_div_busy: a change is pending and DIVBUSY is 0");
    // ---- R1: a FAST request is in effect within one full count of the dividers ------
    a_fast_takes_effect: assert property (@(posedge refclk) disable iff (!ext_rst_n)
        (ext_rst_n && fast_act_o != fast_i) |-> ##[1:40] (fast_act_o == fast_i || $changed(fast_i)))
        else $error("[SVA-FAIL] a_fast_takes_effect: FAST %0d not in effect after 40 reference cycles", fast_i);
    // ---- F16: the divider runs as soon as the raw reset is released --------------------
    a_div_runs_in_reset: assert property (@(posedge refclk)
        $rose(ext_rst_n) |-> ##[1:10] $changed(hclk))
        else $error("[SVA-FAIL] a_div_runs_in_reset");

    c_ratio_2:  cover property (@(posedge refclk) ext_rst_n && div_act_o == 2'd0);
    c_ratio_4:  cover property (@(posedge refclk) ext_rst_n && div_act_o == 2'd1);
    c_ratio_8:  cover property (@(posedge refclk) ext_rst_n && div_act_o == 2'd2);
    c_ratio_16: cover property (@(posedge refclk) ext_rst_n && div_act_o == 2'd3);
    c_busy:     cover property (@(posedge refclk) ext_rst_n && div_busy_o);
    c_ratio_1:  cover property (@(posedge refclk) ext_rst_n && fast_act_o);
endmodule

bind clk_div clk_div_sva u_clk_div_sva (.*);
`endif
`endif
