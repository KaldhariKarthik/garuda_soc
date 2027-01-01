// ============================================================================
// GARUDA SoC - Block I: Processor Core
// Module      : if_stage_top
// Description : Top-level Instruction Fetch stage. Instantiates and wires
//               together the three IF sub-blocks:
//                 1. garuda_pc_gen            - PC / fetch_pc generator
//                 2. iport_master  - I-port AHB-Lite master
//                 3. prefetch_buf   - depth-4 FIFO
// Spec Ref    : AERO-GARUDA-DS-001 Rev 1.0, Sec.5, Sec.6, Sec.16
// ============================================================================

module if_stage_top
    import garuda_pkg::*;
#(
    parameter [31:0] RESET_VECTOR = 32'h1000_0000
) (
    // ----------------------------------------------------------------
    // Infrastructure
    // ----------------------------------------------------------------
    input wire gclk,
    input wire core_rst_n,
    // ----------------------------------------------------------------
    // I-port AHB-Lite master (to interconnect)
    // ----------------------------------------------------------------
    output wire [WORD_W-1:0] i_haddr_o,
    output wire [HTRANS_W-1:0] i_htrans_o,
    output wire [HSIZE_W-1:0] i_hsize_o,
    output wire i_hwrite_o,
    output wire [WORD_W-1:0] i_hwdata_o,
    input wire [WORD_W-1:0] i_hrdata_i,
    input wire i_hready_i,
    input wire i_hresp_i,
    // ----------------------------------------------------------------
    // Pipeline interface (to IF/ID register)
    // ----------------------------------------------------------------
    output wire [WORD_W-1:0] instr_o,
    output wire [WORD_W-1:0] instr_pc_o,
    output wire instr_valid_o,
    output wire instr_fault_o,
    // ----------------------------------------------------------------
    // Pipeline control (from hazard unit / redirect mux)
    // ----------------------------------------------------------------
    input wire stall_i,
    input wire redirect_i,
    input wire [WORD_W-1:0] redirect_pc_i,
    // RDC-1: start no new fetch (debugger halt requested)
    input wire fetch_stop_i,
    // CORE-4: mgarudactl.PF_DIS (prefetch depth 1)
    input wire pf_dis_i
);
    timeunit 1ns;
    timeprecision 1ps;

    // Inter-block wiring
    wire [WORD_W-1:0] fetch_pc;
    wire        fetch_issue;

    wire        data_valid;
    wire [WORD_W-1:0] data_instr;
    wire [WORD_W-1:0] data_pc;
    wire        data_fault;

    wire        fifo_empty;
    wire [PFB_OCC_W-1:0] fifo_occupancy;
    wire        fifo_rd_en = ~fifo_empty & ~stall_i & ~redirect_i;
    // hclk500 R8 (2026-12-16): the I-port master uses the pop only to project
    // the buffer occupancy for its next fetch decision (iport_master
    // occ_after_pop -> room_for_new_fetch -> fetch_issue_o). fetch_issue_o is
    // already 0 under a redirect (its own ~redirect_i term), so the projection
    // need not wait for the redirect. Without the term, a branch resolving in
    // EX no longer runs through the occupancy add and compare into fetch_pc
    // (-81.6 ps at SS on synth_r14). fetch_issue_o is unchanged in every cycle.
    wire        fifo_pop_est = ~fifo_empty & ~stall_i;

    // ------------------------------------------------------------------
    // 1. PC Generator
    // ------------------------------------------------------------------
    garuda_pc_gen #(.RESET_VECTOR(RESET_VECTOR)) u_pc_gen (
        .gclk         (gclk),
        .core_rst_n       (core_rst_n),
        .redirect_i    (redirect_i),
        .redirect_pc_i (redirect_pc_i),
        .fetch_issue_i (fetch_issue),
        .fetch_pc_o    (fetch_pc)
    );

    // ------------------------------------------------------------------
    // 2. I-port AHB-Lite Master
    // ------------------------------------------------------------------
    iport_master u_iport_master (
        .gclk         (gclk),
        .core_rst_n       (core_rst_n),
        .redirect_i    (redirect_i),
        .fetch_pc_i    (fetch_pc),
        .fifo_occupancy_i (fifo_occupancy),
        .fifo_rd_en_i  (fifo_pop_est),  // R8: occupancy projection only
        .stop_i        (fetch_stop_i),  // RDC-1: halt requested
        .pf_dis_i      (pf_dis_i),  // CORE-4: mgarudactl.PF_DIS

        .i_haddr_o     (i_haddr_o),
        .i_htrans_o    (i_htrans_o),
        .i_hsize_o     (i_hsize_o),
        
        .i_hwrite_o    (i_hwrite_o),
        .i_hwdata_o    (i_hwdata_o),

        .i_hrdata_i    (i_hrdata_i),
        .i_hready_i    (i_hready_i),
        .i_hresp_i     (i_hresp_i),

        .fetch_issue_o (fetch_issue),
        .data_valid_o  (data_valid),
        .data_instr_o  (data_instr),
        .data_pc_o     (data_pc),
        .data_fault_o  (data_fault)
    );

    // ------------------------------------------------------------------
    // 3. Prefetch Buffer
    // ------------------------------------------------------------------
    prefetch_buf u_prefetch (
        .gclk         (gclk),
        .core_rst_n       (core_rst_n),
        .redirect_i    (redirect_i),

        .wr_en_i       (data_valid),
        .wr_instr_i    (data_instr),
        .wr_pc_i       (data_pc),
        .wr_fault_i    (data_fault),

        .rd_en_i       (fifo_rd_en),
        .instr_o       (instr_o),
        .instr_pc_o    (instr_pc_o),
        .instr_fault_o (instr_fault_o),
        .instr_valid_o (instr_valid_o),

        .empty_o       (fifo_empty),
        .occupancy_o   (fifo_occupancy)
    );

endmodule
