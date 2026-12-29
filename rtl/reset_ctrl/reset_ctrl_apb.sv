// =============================================================================
// GARUDA SoC - Block 22 : reset controller APB registers (window 9,
// 0x4000_9000) reset_ctrl_apb.v
//
// Spec: GARUDA-CLKRST-SPEC-001 Sec.6, GARUDA-MEM-SPEC-001 Sec.6 (MEMCTL)
//
// 0x00 RSTREASON R/W1C {BOOTFAIL, SW, NDM, WDT, EXT} (cause picked in reset_ctrl)
//   0x04 RSTCTL     RW     [0] SWRST (W, self-clearing)
//                          [4] SETBOOTFAIL (W, self-clearing)      - D-14
//                          [9:8] DIVSEL (RW, ext-only reset, [N-6.5])
//                          [10] FAST (RW, ext-only reset): hclk = refclk
//                               (DIV1, 500 MHz), over DIVSEL (R1, hclk500)
//   0x08 CLKSTAT    RO     [1:0] DIVACT, [2] DIVBUSY, [3] FASTACT,
//                          [8] BOOTSEL (pin, 2-flop
//                          synchronised - D-19: the bootloader reads it here)
//   0x20 MEMCTL     RW1S   [0] ILOCK, sticky, cleared only by reset ([N-6.1])
//   other offsets   PSLVERR
//
// RSTREASON is W1C and must be settable by the bootloader (CLKRST [N-6.2] "bit
// 4 is set by software"). A W1C bit cannot also be set by the same write, so
// the set path is RSTCTL[4] (D-14).
//
// APB3, zero wait states: PREADY is tied high. The bridge enforces word-only
// access, so PSTRB is not needed here.
//
// CLOCK DOMAINS (hclk500 B, 2026-12-17). Everything in this file is on pclk. The
// reset controller's stretch counter and cause flops are on aon_clk, which is
// treated as ASYNCHRONOUS to pclk (sec. CDC in reset_ctrl.sv). What crosses here:
//   cause_i    (aon, 4 bits)  held stable for the whole reset event; loaded into
//                             RSTREASON while sys_req_s (2-flop synchronised
//                             sys_req_i) is high: a qualifier-gated multi-bit
//                             crossing. RSTREASON and BOOTFAIL live here, so a
//                             W1C or SETBOOTFAIL is visible on the next read.
//   div_act_i, fast_act_i (aon / refclk, 3 bits) -> act_s1..act_s3, 2-flop
//                             synchroniser plus a stability stage: act_q takes a
//                             value only when two successive synchronised samples
//                             agree, so a half-changed DIVACT is never read.
//   swrst_o    (to aon)       a LEVEL, not a strobe: set by the write, cleared by
//                             preset_n, which the reset it requests pulls low.
// DIVBUSY is made here: busy while act_q differs from the request, and for
// BUSY_HOLD pclk cycles after a write that changes DIVSEL or FAST, the longest
// time the request takes to reach the divider plus the time DIVACT takes to come
// back. DIVBUSY = 0 therefore means the divider runs at the ratio in RSTCTL.
// =============================================================================

module reset_ctrl_apb
    import garuda_pkg::*;
(
    input wire pclk,
    input wire preset_n,
    input wire ext_prst_n,
    input wire psel_i,
    input wire penable_i,
    input wire pwrite_i,
    input wire [PADDR_W-1:0] paddr_i,
    input wire [WORD_W-1:0] pwdata_i,
    output reg [WORD_W-1:0] prdata_o,
    output wire pready_o,
    output wire pslverr_o,
    input wire [RST_CAUSE_W-2:0] cause_i,  // aon: {SW, NDM, WDT, EXT}, stable in an event
    input wire sys_req_i,  // aon: a reset event is in progress
    output wire swrst_o,  // level, to the aon synchroniser
    output wire [DIV_SEL_W-1:0] div_sel_o,
    input wire [DIV_SEL_W-1:0] div_act_i,  // aon (sel_act_q)
    output wire fast_o,
    input wire fast_act_i,  // refclk falling edge (fast_act_q)
    input wire boot_sel_i,
    output wire ilock_o
);
    timeunit 1ns;
    timeprecision 1ps;
    localparam int unsigned BSEL_W = 32'd2;
    localparam int unsigned SYNC_W = 32'd2;
    localparam int unsigned ACT_W = 32'd3;  // {FASTACT, DIVACT}
    localparam int unsigned HOLD_W = 32'd4;
    // DIVBUSY is also 1 while act_q differs from the written ratio, so after one write
    // it stays up until the new ratio is reported; the hold only matters when a second
    // write returns the ratio to the value act_q still shows. The round trip is the
    // forward synchroniser (4 aon_clk edges), the wait for the t2..t4 all-low point
    // (up to 8 aon_clk cycles) and the return synchroniser (4 pclk edges). Outside
    // FAST, pclk is at most aon_clk / 2, so 15 pclk cycles are 30 or more aon_clk
    // cycles. (Comment corrected 2026-12-30: it gave the forward trip as 5 aon edges,
    // without the all-low wait.)
    localparam [HOLD_W-1:0] BUSY_HOLD = 4'd15;

    localparam [11:0] A_RSTREASON = 12'h000,
                      A_RSTCTL    = 12'h004,
                      A_CLKSTAT   = 12'h008,
                      A_MEMCTL    = 12'h020;

    wire apb_access = psel_i & penable_i;
    wire wr     = apb_access &  pwrite_i;

    wire hit = at12(paddr_i, A_RSTREASON) | at12(paddr_i, A_RSTCTL) |
               at12(paddr_i, A_CLKSTAT)   | at12(paddr_i, A_MEMCTL);

    // ---- write strobes (pclk, one cycle) ------------------------------------
    wire [RST_CAUSE_W-1:0] reason_w1c = (wr && at12(paddr_i, A_RSTREASON)) ? pwdata_i[4:0]
        : 5'b00000;
    wire swrst_stb    = wr && at12(paddr_i, A_RSTCTL) && pwdata_i[0];
    wire bootfail_set = wr && at12(paddr_i, A_RSTCTL) && pwdata_i[4];

    // ---- SWRST request: a level until the reset it asks for arrives ----------
    reg swrst_q;
    always_ff @(posedge pclk or negedge preset_n) begin : p_swrst
        if (!preset_n) begin
            swrst_q <= 1'b0;
        end else if (swrst_stb) begin
            swrst_q <= 1'b1;
        end
    end
    assign swrst_o = swrst_q;

    // ---- RSTREASON (D-8, CRG-3): cleared only by the pin --------------------
    // reset_ctrl picks the cause of a reset event on aon_clk (its first request)
    // and holds it in cause_i for the whole event; it is loaded here while the
    // synchronised event flag is high. Outside an event the bits clear by W1C.
    reg [SYNC_W-1:0] sys_req_s;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_sys_req_sync
        if (!ext_prst_n) begin
            sys_req_s <= 2'b11;
        end else begin
            sys_req_s <= {sys_req_s[0], sys_req_i};
        end
    end
    reg [RST_CAUSE_W-2:0] reason_q;  // {SW, NDM, WDT, EXT}
    reg bootfail_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_reason
        if (!ext_prst_n) begin
            reason_q <= 4'b0001;
            bootfail_q <= 1'b0;
        end else begin
            if (sys_req_s[1]) begin
                reason_q <= cause_i;
            end else begin
                reason_q <= reason_q & ~reason_w1c[3:0];
            end
            if (bootfail_set) begin
                bootfail_q <= 1'b1;
            end else if (reason_w1c[4]) begin
                bootfail_q <= 1'b0;
            end
        end
    end

    // ---- a write that sets SWRST does not change DIVSEL or FAST (hclk500 B) ----
    // CRG-3 (2): in the chip the reset a SWRST write causes used to reach the bridge
    // before the end of the access, so `RSTCTL = 1` left DIVSEL and FAST alone and
    // firmware relies on it (t_chip_cov: `RSTCTL = (1 << 8) | 1` in the FAST build).
    // With the request synchroniser the reset starts two or three aon_clk cycles
    // later and the write would complete; this rule keeps the old result, now
    // independent of timing. SETBOOTFAIL in the same write is still taken.
    wire ratio_wr = wr && at12(paddr_i, A_RSTCTL) && !pwdata_i[0];

    // ---- DIVSEL: survives every reset but the pin ---------------------------
    reg [DIV_SEL_W-1:0] div_sel_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_div_sel
        if (!ext_prst_n) begin
            div_sel_q <= 2'b00;
        end else if (ratio_wr) begin
            div_sel_q <= pwdata_i[9:8];
        end
    end
    assign div_sel_o = div_sel_q;

    // ---- FAST (R1): same reset and write as DIVSEL ---------------------------
    reg fast_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_fast
        if (!ext_prst_n) begin
            fast_q <= 1'b0;
        end else if (ratio_wr) begin
            fast_q <= pwdata_i[10];
        end
    end
    assign fast_o = fast_q;
    // ---- CLKSTAT.DIVACT / FASTACT / DIVBUSY (hclk500 B) ------------------------
    reg [ACT_W-1:0] act_s1;
    reg [ACT_W-1:0] act_s2;
    reg [ACT_W-1:0] act_s3;
    reg [ACT_W-1:0] act_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_act_sync
        if (!ext_prst_n) begin
            act_s1 <= 3'b000;
            act_s2 <= 3'b000;
            act_s3 <= 3'b000;
            act_q  <= 3'b000;
        end else begin
            act_s1 <= {fast_act_i, div_act_i};
            act_s2 <= act_s1;
            act_s3 <= act_s2;
            if (act_s2 == act_s3) begin
                act_q <= act_s3;
            end
        end
    end
    wire req_change = ratio_wr && (pwdata_i[10:8] != {fast_q, div_sel_q});
    reg [HOLD_W-1:0] hold_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_busy_hold
        if (!ext_prst_n) begin
            hold_q <= 4'd0;
        end else if (req_change) begin
            hold_q <= BUSY_HOLD;
        end else if (|hold_q) begin
            hold_q <= hold_q - 4'd1;
        end
    end
    wire div_busy = (|hold_q) || (act_q != {fast_q, div_sel_q});

    // ---- MEMCTL.ILOCK: RW1S, sticky -----------------------------------------
    reg ilock_q;
    always_ff @(posedge pclk or negedge preset_n) begin : p_ilock
        if (!preset_n) begin
            ilock_q <= 1'b0;
        end else if (wr && at12(paddr_i, A_MEMCTL) && pwdata_i[0]) begin
            ilock_q <= 1'b1;
        end
    end
    assign ilock_o = ilock_q;

    // ---- boot_sel pin: asynchronous input, two-flop synchroniser ------------
    reg [BSEL_W-1:0] bsel_q;
    always_ff @(posedge pclk or negedge ext_prst_n) begin : p_bsel
        if (!ext_prst_n) begin
            bsel_q <= 2'b00;
        end else begin
            bsel_q <= {bsel_q[0], boot_sel_i};
        end
    end

    // ---- read mux ----------------------------------------------------------
    always_comb begin : c_prdata
        case (paddr_i)
            A_RSTREASON: prdata_o = {27'b000000000000000000000000000, bootfail_q, reason_q};
            A_RSTCTL : prdata_o
                = {21'b000000000000000000000, fast_q, div_sel_q, 8'b00000000};
            A_CLKSTAT : prdata_o = {23'b00000000000000000000000, bsel_q[1],
                4'b0000, act_q[2], div_busy, act_q[1:0]};
            A_MEMCTL: prdata_o = {31'b0000000000000000000000000000000, ilock_q};
            default: prdata_o = 32'b00000000000000000000000000000000;
        endcase
    end

    assign pready_o  = 1'b1;
    assign pslverr_o = apb_access & ~hit;

endmodule
