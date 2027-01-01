`timescale 1ns/1ps
// =============================================================================
// GARUDA SoC - Block 23 : properties for the reset controller
// reset_ctrl_sva.sv
//
// Spec: GARUDA-CLKRST-SPEC-001 sections 6 and 7.2 to 7.4. Plan:
// tb/clk_div/GARUDA_CLKRST_vplan.csv; each property names its feature. Bound to
// reset_ctrl, so the properties run in the block bench, in the UVM environment
// and in every chip simulation. Not compiled for synthesis or lint.
// =============================================================================
`ifndef SYNTHESIS
`ifndef __ICARUS__
// Icarus Verilog does not parse concurrent assertions; under it this file is
// empty and the block is simulated without its properties (TOOL-B2).
module reset_ctrl_sva #(
    parameter integer STRETCH = 1024
)(
    input wire       aon_clk, hclk, pclk,
    input wire       ext_rst_n,
    input wire       wdt_rst_req_i, ndm_rst_req_i, hartreset_req_i,
    input wire       psel_i, penable_i, pwrite_i,
    input wire [11:0] paddr_i,
    input wire [31:0] pwdata_i,
    input wire       pready_o,
    input wire [1:0] div_sel_o,
    input wire       fast_o,               // RSTCTL.FAST (R1, hclk500)
    input wire       ilock_o,
    input wire       hreset_n, preset_n, core_rst_n, dm_rst_n, ext_hrst_n,
    // hclk500 B (2026-12-17): the requests as aon_clk sees them (synchronised),
    // the cause (aon) and RSTREASON / CLKSTAT (pclk, reset_ctrl_apb)
    input wire       wdt_req, ndm_req, swr_req,   // aon_clk, after the synchronisers
    input wire       swrst_req,                   // pclk level from reset_ctrl_apb
    input wire [3:0] cause_q,                     // aon_clk
    input wire [3:0] reason_q,                    // pclk
    input wire [4:0] reason_w1c,                  // pclk
    input wire       sys_req_s,                   // pclk, synchronised sys_req_q
    input wire [1:0] div_act_i,                   // the divider's active select (aon)
    input wire       fast_act_i,                  // (refclk falling edge)
    input wire       clkstat_busy,                // CLKSTAT.DIVBUSY as read (pclk)
    input wire       ext_held,
    input wire       sys_req_q
);
    wire sys_req = ext_held | wdt_req | swr_req | ndm_req;
    wire dm_req  = ext_held | wdt_req | swr_req;

    // ---- bookkeeping on the always-on clock ---------------------------------
    integer low_h = 0, low_p = 0, since_req = 0;
    reg     sys_cause = 1'b1, dm_cause = 1'b1;     // a request that explains the reset in force
    always @(posedge aon_clk or negedge ext_rst_n)
        if (!ext_rst_n) begin low_h <= 0; low_p <= 0; since_req <= 0; sys_cause <= 1'b1; dm_cause <= 1'b1; end
        else begin
            // saturate just above STRETCH (2026-11-20): the properties only ask whether the
            // count reached STRETCH; an unbounded counter left the two proofs undetermined
            low_h     <= hreset_n ? 0 : (low_h > STRETCH) ? low_h : low_h + 1;
            low_p     <= preset_n ? 0 : (low_p > STRETCH) ? low_p : low_p + 1;
            // since_req saturates the same way (2026-12-24): unbounded, it left a_reset_ends
            // undetermined at STRETCH 1024; above STRETCH + 80 the property fails either way
            since_req <= sys_req ? 0 : (since_req > STRETCH + 80) ? since_req : since_req + 1;
            sys_cause <= sys_req | (sys_cause & ~(hreset_n & preset_n));   // preset_n is released after hreset_n
            dm_cause  <= dm_req  | (dm_cause  & ~dm_rst_n);
        end

    // ---- F17: no reset of the system is shorter than the stretch -------------------
    a_reset_min_duration: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        $rose(hreset_n) |-> (low_h >= STRETCH))
        else $error("[SVA-FAIL] a_reset_min_duration: hreset_n was low for %0d always-on cycles", low_h);
    a_preset_min_duration: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        $rose(preset_n) |-> (low_p >= STRETCH))
        else $error("[SVA-FAIL] a_preset_min_duration: preset_n was low for %0d always-on cycles", low_p);
    // ---- F18: and it ends: the counter runs on the always-on clock whatever hclk does
    a_reset_ends: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (!hreset_n) |-> (since_req <= STRETCH + 80))
        else $error("[SVA-FAIL] a_reset_ends: hreset_n still low %0d cycles after the last request", since_req);
    // ---- F21, F25: scope. hreset falls only for a system request; the Debug Module is
    //      reset only by the pin, the watchdog or software; hartreset touches the core alone
    a_hartreset_scope: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (!hreset_n || !preset_n) |-> sys_cause)
        else $error("[SVA-FAIL] a_hartreset_scope: the system reset is low with no system request");
    // D-36: the Debug Module's hartreset grant (hclk) resets the core one hclk later
    a_hartreset_core: assert property (@(posedge hclk) disable iff (!ext_rst_n)
        hartreset_req_i |=> !core_rst_n)
        else $error("[SVA-FAIL] a_hartreset_core: core_rst_n still high one hclk after hartreset");
    a_reset_scope: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        !dm_rst_n |-> dm_cause)
        else $error("[SVA-FAIL] a_reset_scope: the Debug Module is in reset with no pin, watchdog or software request");
    // (the pin is asynchronous and may pulse between two clock edges, so this one is
    //  checked at the instant the output falls)
    always @(negedge ext_hrst_n) a_ext_only: assert (ext_rst_n === 1'b0)
        else $error("[SVA-FAIL] a_ext_only: ext_hrst_n fell with the pin high");
    a_core_follows_system: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        !hreset_n |-> !core_rst_n)
        else $error("[SVA-FAIL] a_core_follows_system: the core is out of reset while the bus is in reset");
    // ---- F24: preset_n never high while hreset_n is low ---------------------------------
    a_release_order: assert property (@(posedge aon_clk) !hreset_n |-> !preset_n)
        else $error("[SVA-FAIL] a_release_order");
    // ---- F22: the pin asserts every reset at once, with no clock --------------------------
    always @(negedge ext_rst_n) begin
        #0.001;
        a_async_assert: assert (!hreset_n && !preset_n && !core_rst_n && !dm_rst_n && !ext_hrst_n)
            else $error("[SVA-FAIL] a_async_assert: h=%b p=%b core=%b dm=%b ext_h=%b", hreset_n, preset_n, core_rst_n, dm_rst_n, ext_hrst_n);
    end
    // ---- F23: release is on a clock edge of the domain -------------------------------------
`ifndef FORMAL
    // release on a clock edge, measured in time: simulation only (a proof engine has no real time)
    realtime t_h = 0, t_p = 0;
    always @(posedge hclk) t_h = $realtime;
    always @(posedge pclk) t_p = $realtime;
    always @(posedge hreset_n)   a_sync_release_hclk: assert ($realtime == t_h)
        else $error("[SVA-FAIL] a_sync_release_hclk: hreset_n rose at %0t, last hclk rise %0t", $realtime, t_h);
    always @(posedge core_rst_n) a_sync_release_core: assert ($realtime == t_h)
        else $error("[SVA-FAIL] a_sync_release_core: core_rst_n rose at %0t, last hclk rise %0t", $realtime, t_h);
    always @(posedge dm_rst_n)   a_sync_release_dm: assert ($realtime == t_h)
        else $error("[SVA-FAIL] a_sync_release_dm");
    always @(posedge preset_n)   a_sync_release_pclk: assert ($realtime == t_p)
        else $error("[SVA-FAIL] a_sync_release_pclk: preset_n rose at %0t, last pclk rise %0t", $realtime, t_p);
`endif

    // ---- F01, F02: the cause register --------------------------------------------------------
    // hclk500 B: the cause is picked on aon_clk (cause_q) and RSTREASON (reason_q) is a
    // pclk register that loads it while the synchronised event flag is high.
    a_reason_ext: assert property (@(posedge aon_clk) !ext_rst_n |-> (cause_q == 4'b0001))
        else $error("[SVA-FAIL] a_reason_ext");
    a_reason_onehot: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (ext_rst_n && (wdt_req || swr_req || ndm_req)) |=> $onehot(cause_q))
        else $error("[SVA-FAIL] a_reason_onehot: %04b", cause_q);
    // CRG-3: the cause of a reset event is its first request. While an event is in
    // progress (sys_req_q, from the first request until the stretch has run out) the
    // cause does not move; a request that starts an event sets it, watchdog first,
    // then software, then the debugger.
    a_reason_first_cause: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (ext_rst_n && sys_req_q) |=> $stable(cause_q))
        else $error("[SVA-FAIL] a_reason_first_cause: the cause changed during a reset event, now %04b", cause_q);
    a_reason_capture: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (ext_rst_n && !sys_req_q && (wdt_req || swr_req || ndm_req))
        |=> (cause_q == $past(wdt_req ? 4'b0010 : swr_req ? 4'b1000 : 4'b0100)))
        else $error("[SVA-FAIL] a_reason_capture: %04b", cause_q);
    c_reason_kept_wdt: cover property (@(posedge aon_clk) ext_rst_n && sys_req_q && ndm_req && cause_q == 4'b0010);
    c_reason_kept_ndm: cover property (@(posedge aon_clk) ext_rst_n && sys_req_q && wdt_req && cause_q == 4'b0100);

    // TB-A23: aon_clk stops while the pin is low, so the attempt that starts at
    // the last edge before a pin reset ends at the first edge after it. The pin
    // reset sets reason_q to EXT in between. disable iff should cancel that
    // attempt; Verilator did not (t_chip_cov). ext_rst_seen marks such an edge.
    reg ext_rst_seen;
    always @(posedge aon_clk or negedge ext_rst_n)
        if (!ext_rst_n) ext_rst_seen <= 1'b1; else ext_rst_seen <= 1'b0;
    a_cause_survives: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        (!ext_rst_seen && $past(ext_rst_n && !wdt_req && !swr_req && !ndm_req))
        |-> $stable(cause_q))
        else $error("[SVA-FAIL] a_cause_survives: the cause changed with no request");
    // ---- F05: DIVSEL is not touched by a reset other than the pin ---------------------------
    reg [1:0] ext_ok_p;                            // the pin has been high for two pclk edges
    always @(posedge pclk or negedge ext_rst_n)
        if (!ext_rst_n) ext_ok_p <= 2'b00; else ext_ok_p <= {ext_ok_p[0], 1'b1};
    // ---- RSTREASON on pclk (hclk500 B) -------------------------------------------------------
    // during an event it is the event's cause; outside one it changes only by W1C, and a
    // W1C is visible on the next read
    // The value RSTREASON must take at the next pclk edge, kept in flops rather than
    // written with $past: Verilator 5.053 did not fail the |=> / $past form of this check
    // with a planted defect (W1C ignored), 2026-12-17. exp_ok: two pin-high pclk edges at the
    // previous edge and at this one, so a pin reset in between (TB-A23) is not checked.
    reg [3:0] exp_reason;
    reg       exp_load, exp_ok;
    always @(posedge pclk or negedge ext_rst_n)
        if (!ext_rst_n) begin exp_ok <= 1'b0; exp_load <= 1'b0; exp_reason <= 4'b0001; end
        else begin
            exp_ok     <= (ext_ok_p == 2'b11);
            exp_load   <= sys_req_s;
            exp_reason <= sys_req_s ? cause_q : (reason_q & ~reason_w1c[3:0]);
        end
    a_reason_load: assert property (@(posedge pclk) disable iff (!ext_rst_n)
        (exp_ok && ext_ok_p == 2'b11 && exp_load) |-> (reason_q == exp_reason))
        else $error("[SVA-FAIL] a_reason_load: RSTREASON %04b, cause %04b", reason_q, exp_reason);
    a_reason_survives: assert property (@(posedge pclk) disable iff (!ext_rst_n)
        (exp_ok && ext_ok_p == 2'b11 && !exp_load) |-> (reason_q == exp_reason))
        else $error("[SVA-FAIL] a_reason_survives: RSTREASON %04b, expected %04b (changed outside a reset event other than by W1C)",
                    reason_q, exp_reason);
    // ---- CLKSTAT (hclk500 B): DIVBUSY = 0 means the divider runs at the ratio in RSTCTL -----
    a_divbusy_truth: assert property (@(posedge pclk) disable iff (!ext_rst_n)
        (ext_ok_p == 2'b11 && !clkstat_busy) |-> (div_act_i == div_sel_o && fast_act_i == fast_o))
        else $error("[SVA-FAIL] a_divbusy_truth: DIVBUSY 0 with RSTCTL {FAST,DIVSEL} = %b%02b, divider at %b%02b",
                    fast_o, div_sel_o, fast_act_i, div_act_i);
    // hclk500 B: a write that sets SWRST leaves DIVSEL and FAST as they were (CRG-3 (2))
    a_swrst_keeps_ratio: assert property (@(posedge pclk) disable iff (!ext_rst_n)
        (psel_i && penable_i && pwrite_i && paddr_i == 12'h004 && pwdata_i[0]) |=> $stable({fast_o, div_sel_o}))
        else $error("[SVA-FAIL] a_swrst_keeps_ratio: a SWRST write changed DIVSEL or FAST");
    c_busy_hold: cover property (@(posedge pclk) ext_rst_n && clkstat_busy && div_act_i == div_sel_o && fast_act_i == fast_o);
    a_divsel_survives_swrst: assert property (@(posedge pclk) disable iff (!ext_rst_n)
        (ext_ok_p == 2'b11 && ($changed(div_sel_o) || $changed(fast_o))) |-> $past(psel_i && penable_i && pwrite_i && paddr_i == 12'h004))
        else $error("[SVA-FAIL] a_divsel_survives_swrst: DIVSEL or FAST changed with no write to RSTCTL");
    // ---- a software reset request starts a reset at every ratio. hclk500 B: the request is
    //      a pclk level held until preset_n falls, synchronised into aon_clk -----------------
    a_swrst_taken: assert property (@(posedge aon_clk) disable iff (!ext_rst_n)
        swrst_req |-> ##[0:3] sys_req_q)
        else $error("[SVA-FAIL] a_swrst_taken: a software reset request did not start a reset");
    // ---- F07: the lock is sticky until a reset ----------------------------------------------------
    a_ilock_sticky: assert property (@(posedge pclk) disable iff (!preset_n)
        (preset_n && ilock_o) |=> ilock_o)
        else $error("[SVA-FAIL] a_ilock_sticky");
    // ---- F08 ---------------------------------------------------------------------------------------
    a_pready: assert property (@(posedge pclk) disable iff (preset_n !== 1'b1) pready_o)
        else $error("[SVA-FAIL] a_pready");

    c_wdt:   cover property (@(posedge aon_clk) ext_rst_n && wdt_req);
    c_sw:    cover property (@(posedge aon_clk) ext_rst_n && swr_req);
    c_ndm:   cover property (@(posedge aon_clk) ext_rst_n && ndm_req && dm_rst_n);
    c_hart:  cover property (@(posedge aon_clk) ext_rst_n && hartreset_req_i && hreset_n && !core_rst_n);
    c_again: cover property (@(posedge aon_clk) ext_rst_n && !hreset_n && $rose(wdt_req | ndm_req));
endmodule

bind reset_ctrl reset_ctrl_sva #(.STRETCH(STRETCH)) u_reset_ctrl_sva (
    .aon_clk(aon_clk), .hclk(hclk), .pclk(pclk), .ext_rst_n(ext_rst_n),
    .wdt_rst_req_i(wdt_rst_req_i), .ndm_rst_req_i(ndm_rst_req_i), .hartreset_req_i(hartreset_req_i),
    .psel_i(psel_i), .penable_i(penable_i), .pwrite_i(pwrite_i), .paddr_i(paddr_i), .pwdata_i(pwdata_i), .pready_o(pready_o),
    .div_sel_o(div_sel_o), .fast_o(fast_o), .ilock_o(ilock_o),
    .hreset_n(hreset_n), .preset_n(preset_n), .core_rst_n(core_rst_n),
    .dm_rst_n(dm_rst_n), .ext_hrst_n(ext_hrst_n),
    .wdt_req(wdt_req), .ndm_req(ndm_req), .swr_req(swr_req), .swrst_req(swrst_req),
    .cause_q(cause_q), .reason_q(u_apb.reason_q), .reason_w1c(u_apb.reason_w1c),
    .sys_req_s(u_apb.sys_req_s[1]), .div_act_i(div_act_i), .fast_act_i(fast_act_i),
    .clkstat_busy(u_apb.div_busy), .ext_held(ext_held), .sys_req_q(sys_req_q));
`endif
`endif
