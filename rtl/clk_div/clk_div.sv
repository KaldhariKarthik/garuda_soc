// =============================================================================
// GARUDA SoC - Block 21 : clock divider
// clk_div.v
//
// Spec: GARUDA-CLKRST-SPEC-001 Rev 2.0 (Rev 4.0 set), Sec.5.1, Sec.7.1, Sec.7.6
//       Rulings: Docs/DECISIONS.md D-5 (pclk exists), D-14 (always-on clock)
//
//   refclk 500 MHz --> [/2 toggle] - t1 (250 MHz) -> aon_clk, and DIV2 source
//                           |
//                           `-> [3-bit counter clocked by t1] - t2, t3, t4
//
//   hclk_o = one of t1/t2/t3/t4 (DIV 2/4/8/16), switched glitch-free,
//            or refclk itself when FAST is set (DIV1, hclk500 track, R1)
//   pclk_o = hclk through a clock gate, every second pulse (hclk500 A, below)
// pclk_phase_o = 1 on the hclk cycle whose closing edge raises pclk (own flop)
//
// -----------------------------------------------------------------------------
// WHY t2..t4 ARE A COUNTER ON t1 (and not on refclk, and not a ripple chain)
// -----------------------------------------------------------------------------
// [N-7.19]/[R-10]: the refclk net may reach exactly one flop, the pad-adjacent
// toggle `u_t1`. Everything else is clocked by its output or slower. A 4-bit
// counter on refclk would put four flops and an adder on the 500 MHz net.
// R1 (hclk500, 2026-12-15) amends this: refclk also reaches a copy of the
// toggle (`ph_q`, data only), the FAST select flop (falling edge) and the
// output mux. At DIV1 refclk is the hclk tree root in any case.
//
// CHANGE PD-11 (2026-11-12). t2, t3 and t4 were a ripple chain: t3 was clocked
// by t2 and t4 by t3. Each stage added one clock-to-Q and one clock buffer
// stage to the clock it made, so in the ASAP7 run hclk at DIV16 arrived
// ~535 ps after aon_clk (t1) and aon_clk -> hclk/pclk paths failed hold at
// DIV4/8/16 only (PD-9). Now all three are flops on t1, so t2, t3 and t4 come
// out of the same clock edge with the same insertion delay at every DIVSEL.
// The waveforms are the same as the ripple chain's, cycle for cycle: t2
// toggles on every t1 rising edge; t3 toggles on the t1 edge where t2 rises
// (t2 was 0); t4 toggles on the edge where t3 rises (t2 and t3 were 0).
//
// Every flop changes on a RISING edge of t1, so every rising edge of t2/t3/t4
// coincides with a rising edge of t1 (and of refclk). That is what makes
// hclk/pclk a synchronous multi-frequency set at any DIVSEL: every pclk rising
// edge is an hclk rising edge ([N-7.4]).
//
// -----------------------------------------------------------------------------
// GLITCH-FREE RATIO CHANGE ([N-7.5])
// -----------------------------------------------------------------------------
// Once every 16 refclk cycles the chain passes through t4..t1 = 0000, after
// which all four rise on the same edge. Immediately before that common edge
// all four candidates are low for a full refclk period. The active select
// (`sel_act_q`) is updated only on the t1 FALLING edge that enters that
// all-low interval, so the output mux switches between two inputs that are
// both low and both about to rise together. The first pulse at the new ratio
// is a full high phase of the new ratio; no pulse is shorter than half the
// faster ratio's period. `div_busy_o` is high while the request differs from
// the active ratio or still in the synchroniser.
//
// -----------------------------------------------------------------------------
// DIV1: FAST (R1, hclk500 track, 2026-12-15)
// -----------------------------------------------------------------------------
// fast_i (RSTCTL.FAST) selects hclk = refclk (500 MHz), pclk = 250 MHz. DIVSEL
// keeps its value and applies again when FAST is cleared. fast_i is synchronised
// to the t1 rising edge like div_sel_i. The active FAST select moves on the
// refclk FALLING edge in the middle of the all-low interval above: refclk, t1
// and the selected slow ratio are then all low, and all rise on the next
// refclk edge. The switch is glitch-free in both directions, and the first
// pulse at the new ratio is a full high phase. That falling edge is found from
// `ph_q`, a data copy of t1 (a refclk-to-refclk half-cycle path), so no clock
// net is used as data.
//
// SIMULATION: aon_clk is a BLOCKING toggle, for the reason of erratum SIM-1 (2026-10-14: a clock made by a non-blocking flop reaches the simulator after the data it should capture).
// At DIV1 hclk is refclk itself, and aon_clk flops capture from hclk flops on
// every other edge. With a non-blocking toggle aon_clk would rise one step
// after the hclk flops took their new values, and an aon_clk flop would see
// the value launched on the same edge. On silicon it sees the value from
// before the edge. Synthesis builds the same toggle flop.
//
// -----------------------------------------------------------------------------
// RESET ([N-7.16])
// -----------------------------------------------------------------------------
// The divider flops use raw_rst_n_i (ext_rst_n straight from the pad): the
// divider must run during reset, because the reset stretch counter and the
// release synchronisers are clocked from it. The select resets to DIV2.
// pclk_phase_o resets low (Sec.5.1 reset value); pclk has no pulse in reset.
// =============================================================================

module clk_div
    import garuda_pkg::*;
(
    input wire refclk,  // 500 MHz, pad
    input wire ext_rst_n,  // ext_rst_n, unstretched, unsynchronised
    // 00=DIV2 01=DIV4 10=DIV8 11=DIV16 (RSTCTL.DIVSEL)
    input wire [DIV_SEL_W-1:0] div_sel_i,
    input wire fast_i,  // RSTCTL.FAST: hclk = refclk (DIV1), over DIVSEL
    output reg aon_clk,  // refclk/2, always on, ratio-independent (D-14)
    output wire hclk,  // 250 MHz at DIV2, 500 MHz with FAST
    output wire pclk,  // hclk/2
    output wire pclk_phase_o,  // hclk domain
    output wire [DIV_SEL_W-1:0] div_act_o,  // CLKSTAT.DIVACT
    output wire fast_act_o,  // CLKSTAT.FASTACT
    // CLKSTAT.DIVBUSY
    output wire div_busy_o
);
    timeunit 1ns;
    timeprecision 1ps;
    localparam int unsigned SEL_REQ_W = 32'd2;
    localparam int unsigned SEL_ACT_W = 32'd2;

    // ---- the only 500 MHz flop in the chip ([N-7.1]) ------------------------
    // Blocking: see SIMULATION above.
    always_ff @(posedge refclk or negedge ext_rst_n) begin : p_aon_clk
        if (!ext_rst_n) begin
            aon_clk = 1'b0;
        end else begin
            aon_clk = ~aon_clk;
        end
    end

    // Data copy of t1 for the FAST select (R1). Same waveform as aon_clk.
    reg ph_q;
    always_ff @(posedge refclk or negedge ext_rst_n) begin : p_ph
        if (!ext_rst_n) begin
            ph_q <= 1'b0;
        end else begin
            ph_q <= ~ph_q;
        end
    end

    // ---- programmable further division, all three flops clocked by t1 -------
    // (PD-11: was a ripple chain t1 -> t2 -> t3 -> t4; same waveforms.)
    reg t2_q;
    reg t3_q;
    reg t4_q;
    always_ff @(posedge aon_clk or negedge ext_rst_n) begin : p_tx
        if (!ext_rst_n) begin
            t2_q <= 1'b0;
            t3_q <= 1'b0;
            t4_q <= 1'b0;
        end else begin
            t2_q <= ~t2_q;
            t3_q <= t3_q ^ ~t2_q;  // toggles where t2 rises
            t4_q <= t4_q ^ (~t2_q & ~t3_q);  // toggles where t3 rises
        end
    end

    // ---- ratio select -------------------------------------------------------
    // div_sel_i comes from a pclk-domain register (RSTCTL.DIVSEL). hclk500 B
    // (2026-12-17): pclk is treated as asynchronous to aon_clk (reset_ctrl.sv,
    // CDC), so div_sel_i goes through a 2-flop synchroniser (sel_s1, sel_s2) and
    // a stability stage: sel_req_q takes a value only when two successive
    // synchronised samples agree. The two bits of a DIVSEL write can resolve one
    // aon_clk cycle apart; a mixed value then lasts one sample and is never
    // taken. (Until B: one flop, timed as a synchronous path.) The request then
    // moves into the active select on the t1 falling edge at the all-low point.
    reg [SEL_REQ_W-1:0] sel_s1;
    reg [SEL_REQ_W-1:0] sel_s2;
    reg [SEL_REQ_W-1:0] sel_s3;
    reg [SEL_REQ_W-1:0] sel_req_q;
    always_ff @(posedge aon_clk or negedge ext_rst_n) begin : p_sel_req
        if (!ext_rst_n) begin
            sel_s1 <= 2'b00;
            sel_s2 <= 2'b00;
            sel_s3 <= 2'b00;
            sel_req_q <= 2'b00;
        end else begin
            sel_s1 <= div_sel_i;
            sel_s2 <= sel_s1;
            sel_s3 <= sel_s2;
            if (sel_s2 == sel_s3) begin
                sel_req_q <= sel_s3;
            end
        end
    end

    // At a t1 falling edge t2..t4 are stable (they only move on t1 rising
    // edges); if all are low they will all rise on the next t1 rising edge.
    wire all_low_next = ~t2_q & ~t3_q & ~t4_q;

    reg [SEL_ACT_W-1:0] sel_act_q;
    always_ff @(negedge aon_clk or negedge ext_rst_n) begin : p_sel_act
        if (!ext_rst_n) begin
            sel_act_q <= 2'b00;
        end else if (all_low_next) begin
            sel_act_q <= sel_req_q;
        end
    end

    // Slow clock mux. Select only changes while every input is low.
    wire hclk_slow = (sel_act_q == 2'b00) ? aon_clk :
                     (sel_act_q == 2'b01) ? t2_q    :
                     (sel_act_q == 2'b10) ? t3_q    : t4_q;

    // ---- FAST select (R1) ---------------------------------------------------
    // fast_i (pclk): 2-flop synchroniser, then fast_req_q (hclk500 B).
    reg fast_s1;
    reg fast_s2;
    reg fast_req_q;
    always_ff @(posedge aon_clk or negedge ext_rst_n) begin : p_fast_req
        if (!ext_rst_n) begin
            fast_s1 <= 1'b0;
            fast_s2 <= 1'b0;
            fast_req_q <= 1'b0;
        end else begin
            fast_s1 <= fast_i;
            fast_s2 <= fast_s1;
            fast_req_q <= fast_s2;
        end
    end

    // At this refclk falling edge t1 (ph_q) is low and t2..t4 are low: every
    // input of both muxes is low and rises on the next refclk edge.
    reg fast_act_q;
    always_ff @(negedge refclk or negedge ext_rst_n) begin : p_fast_act
        if (!ext_rst_n) begin
            fast_act_q <= 1'b0;
        end else if (!ph_q && all_low_next) begin
            fast_act_q <= fast_req_q;
        end
    end

    // Output clock mux.
    wire hclk_mux = fast_act_q ? refclk : hclk_slow;

    // ---- pclk = hclk with every other pulse ([N-7.3]) -------------------------
    // hclk500 A (2026-12-17). pclk was a toggle flop on hclk (50 % duty), made
    // with a BLOCKING assignment for erratum SIM-1 (the flop's output reached the
    // simulator one step after the hclk flops' non-blocking updates). As a clock
    // made by a flop, pclk also started its own tree after that flop: in ASAP7
    // (pnr_r13c) pclk sinks were ~440 ps after hclk sinks and ~950 ps after
    // aon_clk sinks, which put the CLIC enable -> clic_id_q path at +5 ps at
    // 500 MHz SS and gave the hclk -> pclk hold repair hundreds of endpoints.
    //
    // Now pclk is hclk through a latch-based clock gate (pclk_gate), enabled by
    // phase_q. The gate passes the hclk pulse whose rising edge is the old pclk
    // rising edge, so pclk rises on the same hclk edges as before (every second
    // one, the first on the second hclk rise after reset); it is high for one
    // hclk high phase (25 % duty). pclk is a branch of the hclk tree, and in
    // simulation its edge is in the same step as the hclk edge, before any
    // non-blocking update, so SIM-1 no longer applies. No logic uses the pclk
    // falling edge.
    //
    // phase_q is DATA in the hclk domain: 1 in the hclk cycle whose closing edge
    // raises pclk. Reset 0: no pclk pulse while ext_rst_n is low (hclk is then
    // held low as well).
    reg phase_q;
    always_ff @(posedge hclk_mux or negedge ext_rst_n) begin : p_phase
        if (!ext_rst_n) begin
            phase_q <= 1'b0;
        end else begin
            phase_q <= ~phase_q;
        end
    end

    wire pclk_g;
    pclk_gate u_pclk_gate (.hclk(hclk_mux), .en_i(phase_q), .gclk_o(pclk_g));

    assign hclk       = hclk_mux;
    assign pclk       = pclk_g;
    assign pclk_phase_o = phase_q;
    assign div_act_o    = sel_act_q;
    assign fast_act_o   = fast_act_q;
    // div_busy_o: a change is anywhere between the request register and the
    // active select. For benches and assertions; it mixes pclk and aon signals,
    // so the chip does not use it (CLKSTAT.DIVBUSY is made in reset_ctrl_apb).
    assign div_busy_o   = (sel_act_q != sel_req_q) || (sel_req_q != sel_s3) ||
                          (sel_s3 != sel_s2) || (sel_s2 != sel_s1) || (sel_s1 != div_sel_i) ||
                          (fast_act_q != fast_req_q) || (fast_req_q != fast_s2) ||
                          (fast_s2 != fast_s1) || (fast_s1 != fast_i);

endmodule
