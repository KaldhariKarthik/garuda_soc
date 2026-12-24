# =============================================================================
# ahb_exclusions.tcl - coverage waivers for the AHB (GENERATED, do not edit:
#     python3 tools/cov/gen_imc_exclusions.py ahb
# from tb/ahb/cov/ahb_waivers.toml, whose entries carry the evidence: PROVEN
# properties, literal RTL lines; see tools/cov/cov_report.py and handbook H5).
#
# Applied in IMC after loading the merged AHB run, e.g.
#     imc -load <cov_work>/scope/all -init flow/cov/ahb_exclusions.tcl
# Instances are written from the DUT top (ahb_interconnect);
# flow/cov/ahb_report.tcl maps that top onto the simulation's instance path.
# Commented lines need IMC's
# block / expression / bin identifiers and are completed in IMC.
# =============================================================================
# CL-DEF-STATE3 (unreachable, line) TO COMPLETE IN IMC: rtl/ahb/ahb_dflt_slave.sv ^line:91 case
#   reason  : The state register is 2 bits with three states (IDLE, ERR1, ERR2); the `default:` arm is the recovery for the unused encoding 2'd3, which no transition produces.
#   evidence: PROVEN fv_ahb ahb_prove a_def_state_legal (rtl/ahb/ahb_ic_props_a.sv, def_state != 2'd3, abc pdr, unbounded), 2026-10-14
# exclude -inst ahb_interconnect.u_def -block <IMC block id of that line> -comment "The state register is 2 bits with three states (IDLE, ERR1, ERR2); the `default:` arm is the recovery for the unused encoding 2'd3, which no transition produces."
# CT-IPORTALIGN-ahb_interconnect (constant): PROVEN fv_cov a_iport_pc_aligned (tb/core/formal/cov_const_sva.sv); literal (fetch_pc_i\[1:0\] == 2'b00) gate in rtl/core/iport_master.sv:204
exclude -inst ahb_interconnect -toggle i_haddr_i\[0\] -comment "Fetch addresses are word-aligned (no C extension; misaligned targets trap and are never fetched since BUS-E): I-port HADDR\[1:0\] = 0."
exclude -inst ahb_interconnect -toggle i_haddr_i\[1\] -comment "Fetch addresses are word-aligned (no C extension; misaligned targets trap and are never fetched since BUS-E): I-port HADDR\[1:0\] = 0."
# CT-IPORTLIT-ahb_interconnect (constant): literal rtl/core/iport_master.sv:90-92
exclude -inst ahb_interconnect -toggle i_hsize_i\[0\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hsize_i\[1\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hsize_i\[2\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[0\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[10\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[11\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[12\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[13\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[14\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[15\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[16\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[17\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[18\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[19\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[1\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[20\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[21\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[22\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[23\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[24\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[25\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[26\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[27\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[28\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[29\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[2\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[30\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[31\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[3\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[4\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[5\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[6\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[7\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[8\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwdata_i\[9\] -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
exclude -inst ahb_interconnect -toggle i_hwrite_i -comment "The I-port is a word-read-only fetch port: HSIZE = 010, HWRITE = 0, HWDATA = 0. (Its HPROT left the fabric in D-38; the HPROT points were removed from this waiver 2026-12-24.)"
# CT-NONSEQONLY-ahb_interconnect (constant): literal rtl/core/dport_master.sv:101,106; rtl/debug/sba_master.sv:58,62; rtl/dma/dma_engine.sv:122,129,146,154
exclude -inst ahb_interconnect -toggle d_htrans_i\[0\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
exclude -inst ahb_interconnect -toggle htrans_bus\[2\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
exclude -inst ahb_interconnect -toggle htrans_bus\[4\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
exclude -inst ahb_interconnect -toggle htrans_bus\[6\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
exclude -inst ahb_interconnect -toggle m_htrans_i\[0\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
exclude -inst ahb_interconnect -toggle s_htrans_i\[0\] -comment "A SINGLE-only master drives HTRANS IDLE (00) or NONSEQ (10), never SEQ/BUSY: bit 0 is 0 on the D-port, SBA and DMA ports (htrans_bus bits 2, 4, 6 are those bits; bit 0 of the I-port toggles with its SEQ beats)."
# CT-SIZE2-ahb_interconnect (constant): literal rtl/core/iport_master.sv:89 (3'b010); rtl/core/load_store_unit.sv:32 {1'b0, size}; rtl/debug/sba_master.sv:42 (3'b010); rtl/dma/dma_engine.sv hsize_o <= {1'b0, size}
exclude -inst ahb_interconnect -toggle d_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect -toggle hsize_o\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect -toggle m_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect -toggle s_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
# CT-SIZE2-ahb_master_mux (constant): literal rtl/core/iport_master.sv:89 (3'b010); rtl/core/load_store_unit.sv:32 {1'b0, size}; rtl/debug/sba_master.sv:42 (3'b010); rtl/dma/dma_engine.sv hsize_o <= {1'b0, size}
exclude -inst ahb_interconnect.u_mmux -toggle d_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect.u_mmux -toggle hsize_o\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect.u_mmux -toggle i_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect.u_mmux -toggle m_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
exclude -inst ahb_interconnect.u_mmux -toggle s_hsize_i\[2\] -comment "The AHB is 32 bits wide: HSIZE <= word (byte/half/word), so HSIZE\[2\] is 0 from every GARUDA master and on the shared bus."
