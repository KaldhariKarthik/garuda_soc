# =============================================================================
# ahb2apb_exclusions.tcl - coverage waivers for the AHB2APB (GENERATED, do not edit:
#     python3 tools/cov/gen_imc_exclusions.py ahb2apb
# from tb/ahb2apb/cov/ahb2apb_waivers.toml, whose entries carry the evidence: PROVEN
# properties, literal RTL lines; see tools/cov/cov_report.py and handbook H5).
#
# Applied in IMC after loading the merged AHB2APB run, e.g.
#     imc -load <cov_work>/scope/all -init flow/cov/ahb2apb_exclusions.tcl
# Instances are written from the DUT top (ahb2apb_bridge);
# flow/cov/ahb2apb_report.tcl maps that top onto the simulation's instance path.
# Commented lines need IMC's
# block / expression / bin identifiers and are completed in IMC.
# =============================================================================
# CL-HSTATE (unreachable, line) TO COMPLETE IN IMC: rtl/ahb2apb/brg_ahb_fsm.sv ^line:92 case
#   reason  : The hclk FSM's 3-bit state uses six codes (H_IDLE..H_ERR2); the `default:` arm recovers the two unused codes, which no transition produces.
#   evidence: PROVEN fv_apb apb_prove + fv_apb_div div_prove a_hstate_legal (hstate <= 5), abc pdr, 2026-10-14
# exclude -inst ahb2apb_bridge.u_ahb -block <IMC block id of that line> -comment "The hclk FSM's 3-bit state uses six codes (H_IDLE..H_ERR2); the `default:` arm recovers the two unused codes, which no transition produces."
# CL-ERR2HOLD (unreachable, line) TO COMPLETE IN IMC: rtl/ahb2apb/brg_ahb_fsm.sv ^line:58 elsif
#   reason  : Since BRG-3 the bridge enters H_ERR2 only with the APB side out of reset (H_ERR1 waits for prst_ok). prst_ok can then fall only if PRESET asserts while HRESET does not, and reset_ctrl asserts both from the same request flop (and releases PRESET after HRESET); an HRESET resets the bridge itself. The hold of the second ERROR cycle is kept as a safeguard.
#   evidence: literal rtl/ahb2apb/brg_ahb_fsm.sv H_ERR1 (hstate_next = H_ERR2 only if prst_ok_i); rtl/reset_ctrl/reset_ctrl.sv p_hrst and p_prst both set by sys_req_q, prst_q follows hrst_q\[1\]
# exclude -inst ahb2apb_bridge.u_ahb -block <IMC block id of that line> -comment "Since BRG-3 the bridge enters H_ERR2 only with the APB side out of reset (H_ERR1 waits for prst_ok). prst_ok can then fall only if PRESET asserts while HRESET does not, and reset_ctrl asserts both from the same request flop (and releases PRESET after HRESET); an HRESET resets the bridge itself. The hold of the second ERROR cycle is kept as a safeguard."
# CE-ERR2HOLD (unreachable, expr) TO COMPLETE IN IMC: rtl/ahb2apb/brg_ahb_fsm.sv ^line:58 \(prst_ok_i==0 && \(hstate == H_ERR2\)==1\) => 1
#   reason  : Same condition as CL-ERR2HOLD: H_ERR2 with the APB side in reset cannot occur.
#   evidence: as CL-ERR2HOLD
# exclude -inst ahb2apb_bridge.u_ahb -expression <IMC id> -comment "Same condition as CL-ERR2HOLD: H_ERR2 with the APB side in reset cannot occur."
# CT-DIVSLOT-ahb2apb_apb_fsm (constant): literal rtl/ahb2apb/ahb2apb_apb_fsm.sv:54-57 assign div_a\[k\] = APB_DIV\[2*k +: 2\] / 2'b00
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[0\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[0\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[10\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[10\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[11\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[11\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[12\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[12\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[13\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[13\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[14\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[14\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[15\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[15\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[1\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[1\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[2\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[2\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[3\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[3\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[4\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[4\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[5\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[5\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[6\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[6\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[7\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[7\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[8\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[8\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[9\]\[0\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
exclude -inst ahb2apb_bridge.u_fsm -toggle div_a\[9\]\[1\] -comment "div_a\[k\] is the window's divider from the parameter APB_DIV (2 bits per window): constant in every build, and slots 12 to 15 are tied 0; it never changes during a run."
# CT-SIZE2-ahb2apb_bridge (constant): literal rtl/core/iport_master.sv:89, rtl/core/load_store_unit.sv:32, rtl/debug/sba_master.sv:42, rtl/dma/dma_engine.sv {1'b0, size}
exclude -inst ahb2apb_bridge -toggle hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word, so HSIZE\[2\] is 0 on the shared bus."
# CT-TOCNT-ahb2apb_apb_fsm (constant): PROVEN fv_apb / fv_apb_div a_to_cnt_max (rtl/ahb2apb/ahb2apb_sva.sv)
exclude -inst ahb2apb_bridge.u_fsm -toggle to_cnt\[4\] -comment "The 5-bit timeout counter stops at TIMEOUT-1 = 15, so bit 4 is never set."
# CT-WORDALIGN-ahb2apb_bridge (constant): PROVEN fv_apb a_subword_no_apb; AHB-Lite alignment rule checked by ahb_lite_checker on every master port; GARUDA masters: BUS-E (a_iport_pc_aligned PROVEN), the LSU traps misaligned accesses
exclude -inst ahb2apb_bridge -toggle addr_cap\[0\] -comment "Only word transfers reach APB (sub-word is rejected, a_subword_no_apb PROVEN) and an AHB-Lite word transfer is word-aligned, so the captured address and PADDR bits \[1:0\] are 0."
exclude -inst ahb2apb_bridge -toggle addr_cap\[1\] -comment "Only word transfers reach APB (sub-word is rejected, a_subword_no_apb PROVEN) and an AHB-Lite word transfer is word-aligned, so the captured address and PADDR bits \[1:0\] are 0."
exclude -inst ahb2apb_bridge -toggle paddr_o\[0\] -comment "Only word transfers reach APB (sub-word is rejected, a_subword_no_apb PROVEN) and an AHB-Lite word transfer is word-aligned, so the captured address and PADDR bits \[1:0\] are 0."
exclude -inst ahb2apb_bridge -toggle paddr_o\[1\] -comment "Only word transfers reach APB (sub-word is rejected, a_subword_no_apb PROVEN) and an AHB-Lite word transfer is word-aligned, so the captured address and PADDR bits \[1:0\] are 0."
