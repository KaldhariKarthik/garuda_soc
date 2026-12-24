// MUTANT prio (bus plan B1 A2 negative control): priority swap: SBA above DMA
// =============================================================================
// GARUDA SoC - Block 6: AHB-Lite Interconnect
// ahb_arbiter.v - fixed-priority master arbiter + address/data phase tracker
//
// Spec reference: GARUDA-AHB-SPEC-001 Rev 2.0, Sec. 3.1, Sec. 7.2, Sec. 7.3,
//                 Sec. 7.4, Sec. 7.5, Sec. 8.5, Sec. 8.6
//
// This module owns every piece of state in the interconnect: which master
// holds the ADDRESS phase (grant_o), which master owns the DATA phase now in
// flight (dph_master_o / dph_valid_o), and whether the address phase currently
// presented has been accepted yet (the grant freeze).
//
// -----------------------------------------------------------------------------
// 1. WHY THE GRANT MUST BE FROZEN WHILE HREADY IS LOW  (Sec. 7.2)
// -----------------------------------------------------------------------------
// The priority pick is combinational, but the winner cannot be allowed to
// change while an address phase is being held. The DMA is the concrete threat:
// dma_ahb_master leaves S_IDLE on its internal beat-start handshake, which is
// NOT qualified with the external HREADY. So the DMA can raise HTRANS from
// IDLE to NONSEQ in the middle of another master's wait state. A combinational
// grant would then swing HADDR/HSIZE/HWRITE under a live address phase that
// the slave has not yet accepted - the exact "two transfers corrupted, no
// error flagged anywhere" failure Sec. 7.2 describes.
//
// hold_r freezes grant_o from the first cycle an address phase is presented
// until the cycle the slave accepts it (HREADY high). Within that window no
// request change, from any master, can move the bus.
//
// -----------------------------------------------------------------------------
// 2. WHY THE GRANT IS *NOT* PINNED TO THE DATA-PHASE OWNER  (ERRATUM AHB-2)
// -----------------------------------------------------------------------------
// Sec. 7.2 says: on each HREADY-high boundary, "if any master still requests,
// re-sample and re-latch". Sec. 7.3 says an ungranted master is held by driving
// its HREADY low. Applied literally, together, they lose read data - because an
// AHB-Lite master has no HGRANT and so cannot tell "your data phase completed"
// apart from "your address phase was accepted". The full argument, and the
// response-capture mechanism that resolves it, are in ahb_master_port.v.
//
// What matters HERE is the rule this arbiter does NOT implement, and why it was
// removed after being written:
//
//     force_owner = dph_valid && req[dph_master]      // <-- DELETED
//
// Keeping the bus pinned to whichever master owns the data phase for as long as
// it is still requesting makes the hand-off trivially safe, and it starves the
// DMA. iport_master sustains one fetch per cycle whenever the
// prefetch buffer is popped every cycle - straight-line code at 1 IPC - so the
// LOWEST-priority master would hold an unbounded lock on the bus and the DMA
// would never get a beat. That defeats the entire rationale for fixed priority
// in Sec. 7.1 ("a stalled DMA can overflow a peripheral RX FIFO and lose sensor
// data"), and it defeats it silently: every transfer still completes correctly,
// just far too late for a 1 kHz sensor loop.
//
// With the response hold in ahb_master_port.v, priority applies at every
// HREADY-high boundary and this arbiter is a plain priority encoder plus the
// freeze above. Do not reintroduce force_owner.
//
// The one exception (ERRATUM AHB-7, 2026-12-24): a master holding a captured
// ERROR asks for the bus (pin_i) and gets it at the next boundary, and keeps
// it for the second replay cycle (r2_i). That is at most two accepted cycles
// per ERROR, one of them an IDLE (cancel_i), so it cannot starve anyone. Why
// the ERROR has to be replayed through the bus at all: ahb_master_port.sv.
//
// -----------------------------------------------------------------------------
// 3. BURST CONTINUITY ACROSS A GRANT CHANGE  (ERRATUM AHB-3, Sec. 8.5)
// -----------------------------------------------------------------------------
// Sec. 8.5 says an interrupted I-Port INCR burst "resumes later with a fresh
// NONSEQ". The frozen I-Port RTL does not do that: iport_master
// only re-arms need_nonseq on paths where it drives IDLE. When it is merely
// held by HREADY=0 it keeps presenting the same SEQ beat, and re-presents it
// unchanged when re-granted. The slave side would then see
//
//     NONSEQ(I) ... NONSEQ(DMA) NONSEQ(DMA) ... SEQ(I)
//
// - a SEQ with no open burst from the slave's point of view, which
// tb/ahb/ahb_lite_checker.v flags as v_seq_no_burst and which a slave doing
// burst-address prediction would mispredict.
//
// Fixed on the interconnect side rather than by touching the frozen core
// boundary: seq_break_o is raised for the first accepted transfer after the
// address-phase owner changes, and the master mux rewrites HTRANS SEQ->NONSEQ
// for that one transfer. The rewrite is one-way and therefore always safe -
// NONSEQ is legal at any address and simply opens a new undefined-length INCR
// burst - whereas the converse (forcing SEQ) never happens.
// =============================================================================

module ahb_arbiter
    import garuda_pkg::*;
    import ahb_pkg::*;
(
    input wire hclk,
    input wire hreset_n,
    // Per-master HTRANS, flattened: htrans_i[2*m +: 2] is master m.
    input wire [AHB_NMASTERS * HTRANS_W - 1:0] htrans_i,
    // Shared HREADY from the data-phase slave (ahb_slave_mux).
    input wire hready_i,
    // ERROR replay (AHB-7, ahb_master_port.sv), one bit per master
    input wire [AHB_NMASTERS-1:0] pin_i,     // a held ERROR waits for the bus
    input wire [AHB_NMASTERS-1:0] r2_i,      // second replay cycle: keep the grant
    input wire cancel_i,                     // the granted master's HTRANS is shown as IDLE
    // ---- address phase ----
    output wire [AHB_MID_W-1:0] grant_o,  // master owning the address phase
    output wire seq_break_o,  // rewrite this transfer's SEQ to NONSEQ
    // ---- data phase ----
    output reg dph_valid_o,  // a data phase is in flight
    // ... and this master owns it
    output reg [AHB_MID_W-1:0] dph_master_o
);
    timeunit 1ns;
    timeprecision 1ps;
    localparam int unsigned WINNER_W = 32'd2;
    localparam int unsigned LAST_OWNER_W = 32'd2;

    // -----------------------------------------------------------------------
    // Requests. HTRANS[1] is set for NONSEQ and SEQ, clear for IDLE and BUSY.
    // BUSY counts as "not requesting": none of the three GARUDA masters ever
    // emits it, and treating it as a request would hand the bus to a master
    // that has explicitly said it has nothing to transfer this cycle.
    // -----------------------------------------------------------------------
    wire [AHB_NMASTERS-1:0] req;
    genvar g;
    generate
        for (g = 0; g < AHB_NMASTERS; g = g + 1) begin : g_req
            assign req[g] = htrans_i[2*g + 1];
        end
    endgenerate
    // (the I-Port's request picks nothing: it wins by default; it is read
    // below, where the granted master's request starts a data phase)

    // -----------------------------------------------------------------------
    // Fixed priority: DMA > SBA > D-Port > I-Port (Rev 4.0 Sec. 7.1, ADR-0004).
    // Written as a plain descending cascade rather than a loop so the priority
    // order is legible in the source and cannot be inverted by an off-by-one in
    // a scan. With no requester the winner is the I-Port, whose HTRANS is IDLE
    // in that case, so the slave side sees an idle bus.
    // -----------------------------------------------------------------------
    wire [WINNER_W-1:0] winner = req[AHB_M_SBA]   ? AHB_M_SBA   :  // MUTANT: priority swap
                        req[AHB_M_DMA]   ? AHB_M_DMA   :
                        req[AHB_M_DPORT] ? AHB_M_DPORT :
                                            AHB_M_IPORT ;

    // -----------------------------------------------------------------------
    // Grant freeze (see header Sec. 1). hold_r is set for every cycle that
    // follows an unaccepted address phase, and cleared by acceptance.
    // -----------------------------------------------------------------------
    reg [AHB_MID_W-1:0] grant_r;
    reg       hold_r;

    // ERROR replay (AHB-7): the second replay cycle first, then the held
    // ERRORs in the same fixed priority as the requests.
    wire [WINNER_W-1:0] pinned = (|r2_i) ? (r2_i[AHB_M_DMA]   ? AHB_M_DMA   :
                                            r2_i[AHB_M_SBA]   ? AHB_M_SBA   :
                                            r2_i[AHB_M_DPORT] ? AHB_M_DPORT : AHB_M_IPORT) :
                                           (pin_i[AHB_M_DMA]   ? AHB_M_DMA   :
                                            pin_i[AHB_M_SBA]   ? AHB_M_SBA   :
                                            pin_i[AHB_M_DPORT] ? AHB_M_DPORT : AHB_M_IPORT);

    assign grant_o = hold_r ? grant_r : (|pin_i) ? pinned : winner;

    always_ff @(posedge hclk or negedge hreset_n) begin : p_grant
        if (!hreset_n) begin
            grant_r <= AHB_M_IPORT;
            hold_r <= 1'b0;
        end else begin
            grant_r <= grant_o;
            hold_r <= ~hready_i;  // not accepted this cycle -> freeze it
        end
    end

    // -----------------------------------------------------------------------
    // Data-phase tracking (Sec. 7.4, Sec. 7.5).
    //
    // An address phase is accepted on a cycle where HREADY is high. What is
    // captured is the transfer that was on the bus in THAT cycle: its owner
    // and whether it was a real transfer at all. Everything downstream that
    // has to answer "whose data phase is this?" - the HWDATA mux, the HRDATA
    // return, the HRESP return, the per-master HREADY gate - reads these two
    // registers and nothing else.
    //
    // The HWDATA mux in particular MUST use dph_master_o, not grant_o. See
    // ERRATUM AHB-1 in ahb_master_mux.v.
    // -----------------------------------------------------------------------
    // the granted master presents a transfer (HTRANS[1], F4: no product index)
    // (a transfer shown as IDLE for the ERROR replay is no transfer, AHB-7)
    wire granted_act = req[grant_o] && !cancel_i;

    always_ff @(posedge hclk or negedge hreset_n) begin : p_dph_valid
        if (!hreset_n) begin
            dph_valid_o <= 1'b0;
            dph_master_o <= AHB_M_IPORT;
        end else if (hready_i) begin
            dph_valid_o <= granted_act;
            dph_master_o <= grant_o;
        end
    end

    // -----------------------------------------------------------------------
    // ERRATUM AHB-3 (see header Sec. 3): flag the first accepted transfer
    // after the address-phase owner changes, so the master mux can turn a
    // stale SEQ into a fresh NONSEQ.
    //
    // last_owner_r tracks the master of the last ACCEPTED transfer (HTRANS[1]
    // high on an HREADY-high cycle). Idle cycles do not update it, because an
    // idle cycle does not interrupt a burst on the slave side - only another
    // master's transfer does.
    // -----------------------------------------------------------------------
    reg [LAST_OWNER_W-1:0] last_owner_r;
    reg       last_owner_v;

    assign seq_break_o = ~last_owner_v || (last_owner_r != grant_o);

    always_ff @(posedge hclk or negedge hreset_n) begin : p_last_owner
        if (!hreset_n) begin
            last_owner_r <= AHB_M_IPORT;
            last_owner_v <= 1'b0;
        end else if (hready_i && granted_act) begin
            last_owner_r <= grant_o;
            last_owner_v <= 1'b1;
        end else if (hready_i && cancel_i) begin
            // AHB-7: the IDLE of an ERROR replay ends any burst on the slave
            // side, so the master's next transfer goes out as NONSEQ
            last_owner_v <= 1'b0;
        end
    end

endmodule
