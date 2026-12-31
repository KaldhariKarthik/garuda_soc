// MUTANT A17 (bus plan B1 A9): a presenting data-phase owner sees HREADY: its next address phase is wrongly accepted
// =============================================================================
// GARUDA SoC - Block 6: AHB-Lite Interconnect
// ahb_master_port.v - per-master hold rule + one-deep response hold
//
// Spec reference: GARUDA-AHB-SPEC-001 Rev 2.0, Sec. 7.1, Sec. 7.3, Sec. 8.2
//
// One instance per master. This is the block's slave-facing view of a single
// AHB-Lite master: it decides what HREADY/HRDATA/HRESP that master sees, and
// it is the only place in the interconnect that can make a master wait.
//
// =============================================================================
// WHY THIS MODULE EXISTS AT ALL - ERRATUM AHB-2
// =============================================================================
// AHB-Lite masters have no HGRANT. A full-AHB master knows when it does not
// own the bus and ignores HREADY; an AHB-Lite master has exactly one wire, and
// HREADY=1 means BOTH of these at once:
//
//     "the data phase you are waiting on has completed"
//     "the address phase you are presenting has been accepted"
//
// An interconnect that wants to preempt such a master mid-stream cannot
// separate them. Consider master A with a read data phase in flight, still
// presenting the next transfer, when higher-priority B arrives:
//
//   - drive A's HREADY low (Sec. 7.3, literally): A holds its address phase,
//     correct - but the slave completed A's read data phase THIS cycle and
//     drives HRDATA for one cycle only. A misses it. Silent data loss.
//   - leave A's HREADY high so it can take its data: A also concludes the
//     address phase it is presenting was accepted, and starts a data phase for
//     a transfer that never reached a slave. Silent data corruption.
//
// The first version of this interconnect dodged the choice by refusing to move
// the grant off a master that was still requesting. That is correct, and it
// starves the DMA, which is the one master that must not be starved:
//
//     iport_master sustains one fetch per cycle whenever the
//     prefetch buffer is popped every cycle - i.e. straight-line code at
//     1 IPC. projected_occ settles at 3 and room_for_new_fetch stays true
//     indefinitely, so the I-Port presents HTRANS!=IDLE on every cycle,
//     forever. "Hold the bus while the owner is still asking" then hands the
//     LOWEST-priority master an unbounded lock on the bus, and the DMA - whose
//     whole reason for being top priority is Sec. 7.1's "a stalled DMA can
//     overflow a peripheral RX FIFO and lose sensor data" - never gets a beat.
//
// So the choice has to be faced instead of dodged. This module takes the first
// option, drives A's HREADY low, AND captures the response A would have
// missed, replaying it the cycle A is next granted. From A's point of view its
// transfer simply took extra wait states; from the bus's point of view the
// slave was answered on time and the bus moved on. Fixed priority then holds
// unconditionally, at every beat boundary, exactly as Sec. 7.1 promises.
//
// =============================================================================
// WHY ONE ENTRY IS ENOUGH
// =============================================================================
// A master whose response has been captured is being held with HREADY=0. It
// therefore cannot accept its held address phase, cannot issue a new one, and
// has no further data phase in flight - the interconnect's dph_master moved to
// whoever was granted instead. So no second capture can occur before the first
// is delivered. tb/ahb/tb_ahb_interconnect.sv asserts this directly rather
// than trusting the argument.
//
// =============================================================================
// THE CAPTURED RESPONSE AND THE TWO-CYCLE ERROR  (ERRATUM AHB-7, fixed 2026-12-24)
// =============================================================================
// An ERROR can be captured. The grant can move away from the data-phase owner
// in the first cycle of its data phase (the arbiter re-arbitrates on every
// cycle after an accepted address phase) and is then frozen, so when the
// slave answers ERROR - at once, or after OKAY wait states (the bridge, on
// an APB SLVERR) - the owner is not granted when the response completes. Until
// 2026-12-24 that ERROR was captured like an OKAY and replayed as ONE cycle
// (HREADY=1, ERROR) after the owner had already seen the live first cycle:
// an AHB-Lite ERROR shape that no master is required to accept (AHB-7).
//
// An AHB-Lite master sees an ERROR as two cycles: (ERROR, HREADY=0) and then
// (ERROR, HREADY=1), and the second one also accepts the address phase it is
// presenting. So a master that is not granted cannot be given either cycle
// live. This port therefore:
//   1. hides an ERROR of my data phase while I am not granted: I see OKAY
//      wait states (HREADY=0, OKAY), never the live ERROR;
//   2. captures the ERROR on its completing cycle, whether or not I am
//      presenting (an OKAY is captured only when I am presenting, as before);
//   3. replays it in two cycles once the arbiter hands me the bus (pin_o):
//      r1 - granted, shared HREADY high: my HTRANS goes to the bus as IDLE
//           (kill_o), I see (ERROR, HREADY=0);
//      r2 - the arbiter keeps my grant (r2_o); the bus has no data phase in
//           flight (r1 was an IDLE), so shared HREADY is high and I see
//           (ERROR, HREADY=1); the transfer I present now is accepted for
//           real, exactly as AHB-Lite says the second ERROR cycle does.
// The priority exception is at most the two cycles r1/r2 per ERROR, plus the
// wait for r1's shared HREADY. A held OKAY is replayed as before, in one cycle,
// on the cycle I am next granted.
// =============================================================================

module ahb_master_port
    import garuda_pkg::*;
    import ahb_pkg::*;
(
    input wire hclk,
    input wire hreset_n,
    // ---- this master's address phase ----
    input wire req_i,  // HTRANS[1]: the master presents a transfer
    // ---- arbitration context ----
    input wire granted_i,  // the arbiter's grant points at me
    input wire dph_own_i,  // the data phase in flight is mine
    // ---- shared slave-side return ----
    input wire hready_shared_i,
    input wire [WORD_W-1:0] hrdata_shared_i,
    input wire hresp_shared_i,
    // ---- what this master actually sees ----
    output wire hready_o,
    output wire [WORD_W-1:0] hrdata_o,
    output wire hresp_o,
    // ---- ERROR replay (AHB-7) ----
    output wire pin_o,   // a held ERROR waits: give me the bus
    output wire r2_o,    // second replay cycle: keep my grant
    output wire kill_o   // my HTRANS goes to the bus as IDLE this cycle
);
    timeunit 1ns;
    timeprecision 1ps;

    // An address phase is on the bus from this master.
    wire presenting = req_i;

    // Entitled to see the shared HREADY:
    //   - because I am granted, so accepting my address phase is legitimate;
    //   - or because the data phase is mine AND I am presenting nothing, so
    //     HREADY=1 can only mean "your data phase completed" and there is no
    //     address phase for me to mis-accept. This second term is what lets a
    //     master finish its transfer on the very cycle the bus is handed to
    //     somebody else, with no bubble - the common case for the D-Port,
    //     which drives HTRANS=IDLE throughout its data phase, and for the DMA
    //     in S_WDATA.
    wire entitled = granted_i || dph_own_i;

    // Nothing presented and nothing owed -> HREADY=1 unconditionally.
    //
    // This is the deadlock fix. Sec. 7.3 says an ungranted master sees HREADY
    // low; applied to an idle master it means iport_master, whose
    // fetch_issue_o is gated on i_hready_i, can never present the HTRANS the
    // arbiter needs in order to grant it - and the reset-vector fetch never
    // happens. A master with nothing in flight has nothing that HREADY=1 could
    // wrongly complete, so gating it buys nothing and costs the bus its
    // ability to start.
    wire pending = presenting || dph_own_i;

    // -----------------------------------------------------------------------
    // Response hold (ERRATUM AHB-2, see header)
    // -----------------------------------------------------------------------
    reg        hold_valid;
    reg [WORD_W-1:0] hold_data;
    reg        hold_resp;

    // An ERROR cycle of my data phase while I am not granted: hidden from me
    // (header, step 1). The grant is frozen while the shared HREADY is low, so
    // "not granted" is the same in both ERROR cycles.
    wire err_hidden = dph_own_i && !granted_i && (hresp_shared_i == AHB_RESP_ERROR);

    // The data phase is mine, it completes this cycle, and the bus has been
    // handed to someone else: either I am still presenting a transfer (an OKAY
    // or an ERROR), or the response is an ERROR (header, step 2). I will not
    // see this response now, so keep it.
    wire capture = dph_own_i && !granted_i && hready_shared_i && (presenting || err_hidden);

    // A held ERROR and where its replay stands (header, step 3).
    reg  err_r2;
    wire hold_err = hold_valid && (hold_resp == AHB_RESP_ERROR);
    wire err_r1   = hold_err && !err_r2 && granted_i && hready_shared_i;

    assign pin_o  = hold_err;
    assign r2_o   = err_r2;
    assign kill_o = hold_err && !err_r2 && granted_i;

    assign hready_o = hold_err   ? (err_r2 && granted_i && hready_shared_i) :
                      err_hidden ? 1'b0 :
                      pending    ? (hready_shared_i && entitled) : 1'b1;

    always_ff @(posedge hclk or negedge hreset_n) begin : p_hold_valid
        if (!hreset_n) begin
            hold_valid <= 1'b0;
            hold_data <= 32'h0000_0000;
            hold_resp <= AHB_RESP_OKAY;
        end else if (capture) begin
            hold_valid <= 1'b1;
            hold_data <= hrdata_shared_i;
            hold_resp <= hresp_shared_i;
        end else if (hold_valid && hready_o) begin
            // Delivered: the master has taken it in this cycle.
            hold_valid <= 1'b0;
        end
    end

    always_ff @(posedge hclk or negedge hreset_n) begin : p_err_r2
        if (!hreset_n) begin
            err_r2 <= 1'b0;
        end else begin
            err_r2 <= err_r1;
        end
    end

    // -----------------------------------------------------------------------
    // Returns (Sec. 8.2: read data goes only to the master that owned the
    // transfer). A held response outranks the live bus, because the live bus
    // now belongs to a different master's data phase. A held ERROR shows only
    // in its two replay cycles; a live response only when I am granted or it
    // is an OKAY (header, step 1).
    // -----------------------------------------------------------------------
    assign hrdata_o = hold_valid ? hold_data :
                      dph_own_i  ? hrdata_shared_i : 32'h0000_0000;

    assign hresp_o  = hold_err   ? (err_r1 || err_r2) :
                      hold_valid ? hold_resp :
                      (dph_own_i && !err_hidden) ? hresp_shared_i : AHB_RESP_OKAY;

endmodule
