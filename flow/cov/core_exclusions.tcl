# =============================================================================
# core_exclusions.tcl - coverage waivers for the CORE (GENERATED, do not edit:
#     python3 tools/cov/gen_imc_exclusions.py core
# from tb/core/cov/core_waivers.toml, whose entries carry the evidence: PROVEN
# properties, literal RTL lines; see tools/cov/cov_report.py and handbook H5).
#
# Applied in IMC after loading the merged CORE run, e.g.
#     imc -load <cov_work>/scope/all -init flow/cov/core_exclusions.tcl
# Instances are written from the DUT top (garuda_core_top);
# flow/cov/core_report.tcl maps that top onto the simulation's instance path.
# Commented lines need IMC's
# block / expression / bin identifiers and are completed in IMC.
# =============================================================================
# CW-001 (not-connected, expr) TO COMPLETE IN IMC: rtl/core/garuda_core_top.sv ^line:309 \(scan_en==1\) => 1
#   reason  : scan_en is the scan-mode clock-gate bypass, tied to 1'b0 until scan is wired in G7 (stated open item, DFT test_en). The term cannot be 1 before then.
#   evidence: literal rtl/core/garuda_core_top.sv:308 wire scan_en = 1'b0; D-40 open item (DFT test_en). Remove this waiver when scan lands.
# exclude -inst garuda_core_top -expression <IMC id> -comment "scan_en is the scan-mode clock-gate bypass, tied to 1'b0 until scan is wired in G7 (stated open item, DFT test_en). The term cannot be 1 before then."
# CW-002 (not-connected): literal rtl/core/garuda_core_top.sv:308.
exclude -inst garuda_core_top -toggle scan_en -comment "Same tie-off as CW-001: scan_en is constant 0 until scan is wired."
# CW-003 (constant, expr) TO COMPLETE IN IMC: rtl/core/garuda_core_top.sv ^line:309 \(\(CLK_GATE == 32'sh0\)==1\) => 1
#   reason  : CLK_GATE is a parameter, 1 in the chip (the clock gate is in use); the term that ties the gate open for CLK_GATE = 0 is constant false in this build.
#   evidence: rtl/soc/garuda_chip_top.sv:45 CORE_CLK_GATE = 32'd1, passed through garuda_chip_core to garuda_core_top.
# exclude -inst garuda_core_top -expression <IMC id> -comment "CLK_GATE is a parameter, 1 in the chip (the clock gate is in use); the term that ties the gate open for CLK_GATE = 0 is constant false in this build."
# CW-004 (unreachable, expr) TO COMPLETE IN IMC: rtl/core/dport_master.sv ^line:166 \(\(state == S_ADDR\)==0 && \(state == S_DATA\)==0\) => 0
#   reason  : state is one bit (S_ADDR 0, S_DATA 1): it always equals one of the two, so both compares false cannot occur.
#   evidence: literal rtl/core/dport_master.sv:86-89 (localparam logic S_ADDR = 1'b0, S_DATA = 1'b1; reg state).
# exclude -inst garuda_core_top.u_mem.u_dport_master -expression <IMC id> -comment "state is one bit (S_ADDR 0, S_DATA 1): it always equals one of the two, so both compares false cannot occur."
# CW-005 (constant): literal rtl/core/iport_master.sv:191-192 (pf_dis_i ? 1 : FIFO_DEPTH); FIFO_DEPTH = 4 (iport_master.sv:33).
exclude -inst garuda_core_top.u_if.u_iport_master -toggle room_limit\[1\] -comment "room_limit is 1 (PF_DIS) or FIFO_DEPTH (4): bits 1 and 3 are 0 in both values."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle room_limit\[3\] -comment "room_limit is 1 (PF_DIS) or FIFO_DEPTH (4): bits 1 and 3 are 0 in both values."
# CF-002 (unreachable, covergroup) TO COMPLETE IN IMC: tb/cov/garuda_cov.sv cg_hazard\.x_fwd_under_stall\.exmem_x_auto_1$
#   reason  : An EX/MEM forward is never selected while a D-port transfer waits (the instruction held in EX/MEM is the waiting load or store; a load result is not forwarded from EX/MEM).
#   evidence: PROVEN: a_no_fwd_exmem_stall (fv_cov cov_prove).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "An EX/MEM forward is never selected while a D-port transfer waits (the instruction held in EX/MEM is the waiting load or store; a load result is not forwarded from EX/MEM)."
# CF-101 (ignore, covergroup) TO COMPLETE IN IMC: tb/cov/garuda_cov.sv cg_decode\.x_op_f3\.(lui|auipc|jal)_x_
#   reason  : LUI, AUIPC and JAL have no funct3 field (bits 14:12 are immediate bits).
#   evidence: tb/cov/garuda_cov.sv:78 ignore_bins non_f3; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "LUI, AUIPC and JAL have no funct3 field (bits 14:12 are immediate bits)."
# CF-102 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_decode_control.sv cross_op_illegal\.op_(lui|auipc|jal|jalr|branch|load|store|imm|system|custom|reserved|misc_mem)_x_(bad_reg_funct7|div_family)$
#   reason  : bad_reg_funct7 and div_family are OP (register-register) classifications only.
#   evidence: tb/core/tb_decode_control.sv:567 ignore_bins non_reg_causes; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "bad_reg_funct7 and div_family are OP (register-register) classifications only."
# CF-103 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_decode_control.sv cross_op_illegal\.op_(lui|auipc|jal|jalr|branch|load|store|imm|reg|system|custom|misc_mem)_x_reserved_opcode$
#   reason  : reserved_opcode is classified only for a reserved major opcode.
#   evidence: tb/core/tb_decode_control.sv:575 ignore_bins reserved_cause_needs_reserved_opcode; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "reserved_opcode is classified only for a reserved major opcode."
# CF-104 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_decode_control.sv cross_op_illegal\.op_reserved_x_legal$
#   reason  : A reserved major opcode is never legal.
#   evidence: tb/core/tb_decode_control.sv:580 ignore_bins reserved_opcode_is_never_legal; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "A reserved major opcode is never legal."
# CF-105 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_branch_unit.sv cg_branch\.__cross\d+\.none__x_auto_1$
#   reason  : A non-transfer (no branch/jump) cannot have a misaligned target (SVA A5).
#   evidence: tb/core/tb_branch_unit.sv:333 ignore_bins no_transfer_cannot_misalign; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "A non-transfer (no branch/jump) cannot have a misaligned target (SVA A5)."
# CF-106 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_load_formatter.sv cg_fmt\.__cross\d+\.(lbu|lhu)_x_auto_1$
#   reason  : LBU/LHU zero-extend: the result's bit 31 is never 1.
#   evidence: tb/core/tb_load_formatter.sv:281 ignore_bins unsigned_forms_never_negative; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "LBU/LHU zero-extend: the result's bit 31 is never 1."
# CF-107 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_hazard_forward_unit.sv cg_hazard\.__cross\d+\.auto_1_x_auto_0$
#   reason  : load_use_stall_o is defined as ex_mem_read_i && ...: a stall without mem_read is impossible.
#   evidence: tb/core/tb_hazard_forward_unit.sv:335 ignore_bins stall_without_mem_read_unreachable; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "load_use_stall_o is defined as ex_mem_read_i && ...: a stall without mem_read is impossible."
# CF-108 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_imm_gen.sv cg_imm_gen\.__cross\d+\.(csr_type|none_type|unassigned_encoding)_x_auto_[01]$
#   reason  : cp_sign is not sampled for the CSR, NONE and unassigned immediate selects (no sign extension).
#   evidence: tb/core/tb_imm_gen.sv:406 ignore_bins sign_meaningless_for_non_sign_extending_types; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "cp_sign is not sampled for the CSR, NONE and unassigned immediate selects (no sign extension)."
# CF-109 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_garuda_iport_ahb_master.sv cg_iport\.__cross\d+\.auto_1_x_auto_1$
#   reason  : Nothing is delivered in a redirect cycle (SVA A4).
#   evidence: tb/core/tb_garuda_iport_ahb_master.sv:276 ignore_bins no_delivery_during_redirect; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "Nothing is delivered in a redirect cycle (SVA A4)."
# CF-110 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_load_store_unit.sv cg_lsu\.(__cross\d+|x_size_store_mis)\.byte__x_auto_1$
#   reason  : A byte access is never misaligned (SVA A2).
#   evidence: tb/core/tb_load_store_unit.sv:294 ignore_bins byte_cannot_misalign; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "A byte access is never misaligned (SVA A2)."
# CF-111 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_garuda_prefetch_buffer.sv cg_pfb\.__cross\d+\.(empty__x_read_only|empty__x_simultaneous|full__x_write_only|full__x_simultaneous)$
#   reason  : Read at empty, write at full and write+read at full never occur in the core (outside the buffer's operating envelope).
#   evidence: tb/core/tb_garuda_prefetch_buffer.sv ignore_bins out_of_envelope, backed by PROVEN a_pfb_no_underflow / a_pfb_no_overflow / a_pfb_no_full_rw (fv_cov cov_prove); Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "Read at empty, write at full and write+read at full never occur in the core (outside the buffer's operating envelope)."
# CF-112 (ignore, covergroup) TO COMPLETE IN IMC: tb/core/tb_load_store_unit.sv cg_lsu\.x_size_off_sign\.word_x_off[0-3]_x_auto_1$
#   reason  : RV32I has no unsigned word load (LWU is RV64): a word access is never unsigned.
#   evidence: tb/core/tb_load_store_unit.sv ignore_bins no_lwu (reason in the source); Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "RV32I has no unsigned word load (LWU is RV64): a word access is never unsigned."
# CF-113 (ignore, covergroup) TO COMPLETE IN IMC: tb/cov/garuda_cov.sv cg_decode\.x_op_f3\.misc_mem_x_auto_[2-7]$
#   reason  : MISC-MEM defines funct3 000 (FENCE) and 001 (FENCE.I) only; 010-111 are reserved encodings, which decode raises as illegal (counted in cp_illegal).
#   evidence: tb/cov/garuda_cov.sv ignore_bins rsv_fence (reason in the source); RISC-V unprivileged spec, MISC-MEM; Verilator COVERIGN (build log).
# exclude -inst <covergroup scope> <covergroup bin exclusion> -comment "MISC-MEM defines funct3 000 (FENCE) and 001 (FENCE.I) only; 010-111 are reserved encodings, which decode raises as illegal (counted in cp_illegal)."
# CT-CSRLAYOUT-csr_file (constant): literal rtl/core/csr_file.sv:144-156
exclude -inst garuda_core_top.u_csr -toggle mip_val\[0\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[10\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[11\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[12\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[13\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[14\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[15\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[16\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[17\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[18\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[19\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[1\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[20\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[21\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[22\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[23\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[24\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[25\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[26\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[27\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[28\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[29\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[2\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[30\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[31\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[3\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[4\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[5\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[6\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[8\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle mip_val\[9\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[0\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[10\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[11\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[12\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[13\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[14\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[15\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[16\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[17\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[18\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[19\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[1\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[20\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[21\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[22\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[23\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[24\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[25\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[26\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[27\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[28\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[29\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[2\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[30\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[31\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[3\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[4\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[5\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[6\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[7\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[8\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
exclude -inst garuda_core_top.u_csr -toggle misa_val\[9\] -comment "Read-value layouts with fixed fields: mstatus (only MIE, MPIE stored; MPP = 11), misa constant, mintstatus {24'b0, mil}, mintstatus_std {mil, 24'b0}, mip {24'b0, MTIP, 7'b0}."
# CT-DBUS-dport_master (constant): literal rtl/core/mem_stage.sv:140-141; rtl/core/load_store_unit.sv:32 hsize_o = {1'b0, size}; dport_master.v:101,106 HTRANS_NONSEQ / HTRANS_IDLE
exclude -inst garuda_core_top.u_mem.u_dport_master -toggle d_hsize_o\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
exclude -inst garuda_core_top.u_mem.u_dport_master -toggle d_htrans_o\[0\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
exclude -inst garuda_core_top.u_mem.u_dport_master -toggle hsize_i\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
# CT-DBUS-garuda_core_top (constant): literal rtl/core/mem_stage.sv:140-141; rtl/core/load_store_unit.sv:32 hsize_o = {1'b0, size}; dport_master.v:101,106 HTRANS_NONSEQ / HTRANS_IDLE
exclude -inst garuda_core_top -toggle d_hsize_o\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
exclude -inst garuda_core_top -toggle d_htrans_o\[0\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
# CT-DBUS-load_store_unit (constant): literal rtl/core/mem_stage.sv:140-141; rtl/core/load_store_unit.sv:32 hsize_o = {1'b0, size}; dport_master.v:101,106 HTRANS_NONSEQ / HTRANS_IDLE
exclude -inst garuda_core_top.u_mem.u_lsu -toggle hsize_o\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
# CT-DBUS-mem_stage (constant): literal rtl/core/mem_stage.sv:140-141; rtl/core/load_store_unit.sv:32 hsize_o = {1'b0, size}; dport_master.v:101,106 HTRANS_NONSEQ / HTRANS_IDLE
exclude -inst garuda_core_top.u_mem -toggle d_hsize_o\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
exclude -inst garuda_core_top.u_mem -toggle d_htrans_o\[0\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
exclude -inst garuda_core_top.u_mem -toggle hsize_w\[2\] -comment "D-port attributes: SINGLE transfers (hburst 0), data-access HPROT, size <= word (hsize\[2\] = 0), HTRANS only IDLE / NONSEQ (bit 0 = 0)."
# CT-FENCEI-branch_predict (constant): rtl/core/branch_predict.sv:54 + PROVEN a_pc_aligned
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle fencei_target\[0\] -comment "fencei_target = pc + 4 of a word-aligned PC."
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle fencei_target\[1\] -comment "fencei_target = pc + 4 of a word-aligned PC."
# CT-IBUS-garuda_core_top (constant): literal rtl/core/iport_master.sv:89-92 (hsize 3'b010, hprot 4'b0010, hwrite 0, hwdata 0), :109 (hburst 3'b001)
exclude -inst garuda_core_top -toggle i_hsize_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hsize_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hsize_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[10\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[11\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[12\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[13\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[14\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[15\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[16\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[17\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[18\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[19\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[20\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[21\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[22\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[23\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[24\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[25\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[26\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[27\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[28\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[29\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[30\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[31\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[3\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[4\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[5\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[6\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[7\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[8\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwdata_o\[9\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top -toggle i_hwrite_o -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
# CT-IBUS-if_stage_top (constant): literal rtl/core/iport_master.sv:89-92 (hsize 3'b010, hprot 4'b0010, hwrite 0, hwdata 0), :109 (hburst 3'b001)
exclude -inst garuda_core_top.u_if -toggle i_hsize_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hsize_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hsize_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[10\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[11\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[12\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[13\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[14\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[15\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[16\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[17\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[18\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[19\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[20\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[21\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[22\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[23\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[24\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[25\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[26\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[27\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[28\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[29\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[30\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[31\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[3\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[4\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[5\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[6\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[7\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[8\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwdata_o\[9\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if -toggle i_hwrite_o -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
# CT-IBUS-iport_master (constant): literal rtl/core/iport_master.sv:89-92 (hsize 3'b010, hprot 4'b0010, hwrite 0, hwdata 0), :109 (hburst 3'b001)
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hsize_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hsize_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hsize_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[0\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[10\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[11\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[12\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[13\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[14\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[15\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[16\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[17\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[18\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[19\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[1\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[20\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[21\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[22\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[23\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[24\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[25\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[26\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[27\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[28\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[29\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[2\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[30\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[31\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[3\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[4\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[5\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[6\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[7\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[8\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwdata_o\[9\] -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_hwrite_o -comment "I-port attributes are literals: INCR bursts of words, opcode-fetch HPROT, read only."
# CT-IMMENC-imm_gen (constant): literal rtl/core/imm_gen.sv:35 {.., 12'b0}, :38 {27'b0, ..}
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[10\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[11\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[12\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[13\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[14\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[15\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[16\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[17\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[18\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[19\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[20\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[21\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[22\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[23\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[24\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[25\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[26\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[27\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[28\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[29\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[30\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[31\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[5\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[6\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[7\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[8\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_csr_f\[9\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[0\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[10\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[11\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[1\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[2\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[3\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[4\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[5\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[6\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[7\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[8\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_u_f\[9\] -comment "U-immediate bits 11:0 and the zero-extended CSR immediate bits 31:5 are literal 0."
# CT-IPCOUNT-iport_master (constant): PROVEN a_inflight_le2, a_occ_pop_lt8, a_occ_land_lt8, a_proj_occ_lt8 (fv_cov)
exclude -inst garuda_core_top.u_if.u_iport_master -toggle inflight\[2\] -comment "At most 2 transfers are in flight and occupancy + in flight <= 6: the top bits of these 4-bit sums never set."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle inflight\[3\] -comment "At most 2 transfers are in flight and occupancy + in flight <= 6: the top bits of these 4-bit sums never set."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle occ_after_pop\[3\] -comment "At most 2 transfers are in flight and occupancy + in flight <= 6: the top bits of these 4-bit sums never set."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle occ_plus_landing\[3\] -comment "At most 2 transfers are in flight and occupancy + in flight <= 6: the top bits of these 4-bit sums never set."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle projected_occ\[3\] -comment "At most 2 transfers are in flight and occupancy + in flight <= 6: the top bits of these 4-bit sums never set."
# CT-MEMCAUSE-garuda_core_top (constant): literal rtl/core/mem_stage.sv:184 (4'd5 / 4'd7 / 0); PROVEN a_mexc_cause_bit3
exclude -inst garuda_core_top -toggle mem_exc_cause\[3\] -comment "MEM-stage causes are 5 and 7 only (4-bit field, bit 3 = 0)."
# CT-MEMCAUSE-mem_stage (constant): literal rtl/core/mem_stage.sv:184 (4'd5 / 4'd7 / 0); PROVEN a_mexc_cause_bit3
exclude -inst garuda_core_top.u_mem -toggle mem_exception_cause_o\[3\] -comment "MEM-stage causes are 5 and 7 only (4-bit field, bit 3 = 0)."
# CT-MEMCAUSE-trap_ctrl (constant): literal rtl/core/mem_stage.sv:184 (4'd5 / 4'd7 / 0); PROVEN a_mexc_cause_bit3
exclude -inst garuda_core_top.u_trap -toggle mem_exc_cause_i\[3\] -comment "MEM-stage causes are 5 and 7 only (4-bit field, bit 3 = 0)."
# CT-MIEWARL-csr_file (constant): PROVEN a_mie_only_mtie (fv_cov); csr_file.v:303 & 32'h0000_0080
exclude -inst garuda_core_top.u_csr -toggle mie_r\[0\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[10\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[11\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[12\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[13\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[14\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[15\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[16\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[17\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[18\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[19\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[1\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[20\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[21\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[22\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[23\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[24\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[25\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[26\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[27\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[28\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[29\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[2\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[30\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[31\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[3\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[4\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[5\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[6\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[8\] -comment "mie is WARL: only MTIE (bit 7) is stored."
exclude -inst garuda_core_top.u_csr -toggle mie_r\[9\] -comment "mie is WARL: only MTIE (bit 7) is stored."
# CT-MTVECBASE-clic_ctrl (constant): literal rtl/core/csr_file.sv mtvec_o = {mtvec_r\[31:2\], 2'b00}; PROVEN a_trap_redir_aligned (fv_cov)
exclude -inst garuda_core_top.u_clic -toggle mtvec_i\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_clic -toggle mtvec_i\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_clic -toggle vector_target_o\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_clic -toggle vector_target_o\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
# CT-MTVECBASE-csr_file (constant): literal rtl/core/csr_file.sv mtvec_o = {mtvec_r\[31:2\], 2'b00}; PROVEN a_trap_redir_aligned (fv_cov)
exclude -inst garuda_core_top.u_csr -toggle mtvec_o\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_csr -toggle mtvec_o\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
# CT-MTVECBASE-garuda_core_top (constant): literal rtl/core/csr_file.sv mtvec_o = {mtvec_r\[31:2\], 2'b00}; PROVEN a_trap_redir_aligned (fv_cov)
exclude -inst garuda_core_top -toggle clic_vec_target\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top -toggle clic_vec_target\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top -toggle csr_mtvec\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top -toggle csr_mtvec\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top -toggle tr_redir_t\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top -toggle tr_redir_t\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
# CT-MTVECBASE-pipe_ctrl (constant): literal rtl/core/csr_file.sv mtvec_o = {mtvec_r\[31:2\], 2'b00}; PROVEN a_trap_redir_aligned (fv_cov)
exclude -inst garuda_core_top.u_pipe -toggle trap_redirect_target_i\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_pipe -toggle trap_redirect_target_i\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
# CT-MTVECBASE-trap_ctrl (constant): literal rtl/core/csr_file.sv mtvec_o = {mtvec_r\[31:2\], 2'b00}; PROVEN a_trap_redir_aligned (fv_cov)
exclude -inst garuda_core_top.u_trap -toggle clic_vector_target_i\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle clic_vector_target_i\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle mtvec_base\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle mtvec_base\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle mtvec_i\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle mtvec_i\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle trap_redirect_target_o\[0\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
exclude -inst garuda_core_top.u_trap -toggle trap_redirect_target_o\[1\] -comment "The trap vector is mtvec BASE = {mtvec\[31:2\], 2'b00} (mode bits read as 3 but are not part of the target); the trap redirect target (BASE or mepc) is word-aligned."
# CT-PCALIGN-branch_predict (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-branch_unit (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_ex.u_branch -toggle fallthrough\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex.u_branch -toggle fallthrough\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex.u_branch -toggle pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex.u_branch -toggle pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-csr_file (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_csr -toggle mepc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_csr -toggle mepc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_csr -toggle mepc_r\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_csr -toggle mepc_r\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_csr -toggle trap_pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_csr -toggle trap_pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-ex_mem (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_exmem -toggle pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_exmem -toggle pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_exmem -toggle pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_exmem -toggle pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-ex_stage (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_ex -toggle link\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex -toggle link\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex -toggle pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ex -toggle pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-garuda_core_top (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top -toggle csr_mepc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle csr_mepc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle em_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle em_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle fd_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle fd_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle i_haddr_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle i_haddr_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle id_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle id_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle if_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle if_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle mem_exc_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle mem_exc_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle tr_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle tr_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle xe_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top -toggle xe_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-id_ex (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_idex -toggle pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_idex -toggle pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_idex -toggle pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-id_stage (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_id -toggle if_id_pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_id -toggle if_id_pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_id -toggle pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_id -toggle pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-if_id (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_ifid -toggle pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ifid -toggle pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ifid -toggle pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_ifid -toggle pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-if_stage_top (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_if -toggle data_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if -toggle data_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if -toggle i_haddr_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if -toggle i_haddr_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if -toggle instr_pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if -toggle instr_pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-iport_master (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_if.u_iport_master -toggle addr_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle addr_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle data_pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle data_pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_haddr_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle i_haddr_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle outstanding_pc\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_iport_master -toggle outstanding_pc\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-mem_stage (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_mem -toggle mem_exception_pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_mem -toggle mem_exception_pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_mem -toggle pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_mem -toggle pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-prefetch_buf (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[0\]\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[0\]\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[1\]\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[1\]\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[2\]\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[2\]\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[3\]\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle fifo_pcf\[3\]\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle instr_pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle instr_pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle wr_pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_if.u_prefetch -toggle wr_pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCALIGN-trap_ctrl (constant): PROVEN fv_cov cov_prove: a_pc_aligned / a_iport_pc_aligned / a_mepc_aligned (tb/core/formal/cov_const_sva.sv), after the BUS-E fix
exclude -inst garuda_core_top.u_trap -toggle idex_pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle idex_pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle mem_exc_pc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle mem_exc_pc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle mepc_i\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle mepc_i\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle trap_pc_o\[0\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
exclude -inst garuda_core_top.u_trap -toggle trap_pc_o\[1\] -comment "Word-aligned PC: no C extension (IALIGN 32), every redirect source clears bit 0, misaligned targets trap in EX (T-1) and, since BUS-E, are never fetched; mepc is WARL-aligned. Bits \[1:0\] of this PC copy are constant 0."
# CT-PCBIT0-branch_predict (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle branch_target\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle id_redirect_target_o\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle imm_b_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle imm_j_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_branch_predict -toggle jal_target\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-branch_unit (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_ex.u_branch -toggle jalr_target\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-garuda_core_top (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top -toggle id_redir_t\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top -toggle pc_if_redir_pc\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-garuda_pc_gen (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_if.u_pc_gen -toggle fetch_pc_o\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_if.u_pc_gen -toggle redirect_pc_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-id_stage (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_id -toggle id_redirect_target_o\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id -toggle imm_b_w\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id -toggle imm_j_w\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-if_stage_top (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_if -toggle fetch_pc\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_if -toggle redirect_pc_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-imm_gen (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_b_f\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_b_o\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_j_f\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
exclude -inst garuda_core_top.u_id.u_imm_gen -toggle imm_j_o\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-iport_master (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_if.u_iport_master -toggle fetch_pc_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
# CT-PCBIT0-pipe_ctrl (constant): PROVEN a_redir_pc_bit0 / a_pc_aligned (fv_cov); literal 1'b0 in rtl/core/imm_gen.sv:34,37
exclude -inst garuda_core_top.u_pipe -toggle id_redirect_target_i\[0\] -comment "Bit 0 of every fetch / redirect address is 0: JAL / branch immediates have bit 0 = 0 by encoding (imm_gen.v:33-37 ... 1'b0}), JALR clears it, mtvec / mepc are aligned. (Bit 1 of these DOES toggle: misaligned targets reach pc_gen and are trapped.)"
