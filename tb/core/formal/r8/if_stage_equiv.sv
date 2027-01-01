// if_stage_equiv.sv -- hclk500 R8: if_stage_top with the I-port occupancy projection taken without
// the redirect (rtl/core/if_stage_top.sv) against the version before (if_stage_top_ref.sv). Same
// inputs, every output compared in every cycle from reset (bounded, 15 cycles: the projection
// reaches the outputs in one cycle and the prefetch buffer is 4 deep).
module if_stage_equiv
    import garuda_pkg::*;
(
    input wire        gclk,
    input wire [31:0] i_hrdata_i,
    input wire        i_hready_i, i_hresp_i, stall_i, redirect_i, fetch_stop_i, pf_dis_i,
    input wire [31:0] redirect_pc_i
);
    reg init = 1'b1;
    always @(posedge gclk) init <= 1'b0;
    wire core_rst_n = ~init;
    wire [31:0] ha_n, ha_r, hw_n, hw_r, in_n, in_r, ip_n, ip_r;
    wire [1:0]  ht_n, ht_r;
    wire [2:0]  hs_n, hs_r;
    wire        hwr_n, hwr_r, iv_n, iv_r, if_n, if_r;
    if_stage_top u_new (.gclk(gclk), .core_rst_n(core_rst_n),
        .i_haddr_o(ha_n), .i_htrans_o(ht_n), .i_hsize_o(hs_n), .i_hwrite_o(hwr_n), .i_hwdata_o(hw_n),
        .i_hrdata_i(i_hrdata_i), .i_hready_i(i_hready_i), .i_hresp_i(i_hresp_i),
        .instr_o(in_n), .instr_pc_o(ip_n), .instr_valid_o(iv_n), .instr_fault_o(if_n),
        .stall_i(stall_i), .redirect_i(redirect_i), .redirect_pc_i(redirect_pc_i),
        .fetch_stop_i(fetch_stop_i), .pf_dis_i(pf_dis_i));
    if_stage_top_ref u_ref (.gclk(gclk), .core_rst_n(core_rst_n),
        .i_haddr_o(ha_r), .i_htrans_o(ht_r), .i_hsize_o(hs_r), .i_hwrite_o(hwr_r), .i_hwdata_o(hw_r),
        .i_hrdata_i(i_hrdata_i), .i_hready_i(i_hready_i), .i_hresp_i(i_hresp_i),
        .instr_o(in_r), .instr_pc_o(ip_r), .instr_valid_o(iv_r), .instr_fault_o(if_r),
        .stall_i(stall_i), .redirect_i(redirect_i), .redirect_pc_i(redirect_pc_i),
        .fetch_stop_i(fetch_stop_i), .pf_dis_i(pf_dis_i));
    always @(*) if (!init) begin
        a_bus:   assert (ha_n == ha_r && ht_n == ht_r && hs_n == hs_r && hwr_n == hwr_r && hw_n == hw_r);
        a_instr: assert (in_n == in_r && ip_n == ip_r && iv_n == iv_r && if_n == if_r);
    end
endmodule
