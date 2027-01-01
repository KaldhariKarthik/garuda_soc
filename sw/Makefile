# =============================================================================
# GARUDA SoC -- bare-metal software build
#
# Produces, for each test, a .elf (for spike / objdump) and a .hex (for
# tb_boot's $readmemh). Both come from the SAME link, so the image the RTL
# runs and the image the golden model runs cannot drift apart -- which is the
# whole precondition for lockstep comparison being meaningful.
# =============================================================================

# Toolchain (CC/OBJCOPY/OBJDUMP): Vitis on the lab machines, xPack for Track A,
# or RISCV_BIN/RISCV_PREFIX as given -- see toolchain.mk
include toolchain.mk

# zicsr/zifencei: newer assemblers need them named explicitly for csrr/csrw and fence.i
ARCH    = rv32im_zicsr_zifencei
ABI     = ilp32

# -mno-relax: no __global_pointer$ is set up by crt0, so gp-relative
# relaxation would address small data off a zero gp. See crt0.S.
CFLAGS  = -march=$(ARCH) -mabi=$(ABI) -mno-relax -fno-pic -Os -g \
          -ffreestanding -fno-builtin -nostdlib -nostartfiles \
          -Wall -Wextra
LDFLAGS = -T common/link.ld -no-pie -static -Wl,--no-warn-rwx-segments

BUILD   = build

.SECONDARY:
.PRECIOUS: $(BUILD)/%.elf $(BUILD)/%.bin
COMMON  = common/crt0.S

CTESTS  = ctest1
ATESTS  = boot6 dsu_flag2 t_loadbranch t_mem t_clic t_cov \
          t_buserr t_irq t_wfi t_flush t_dsu t_mtip \
          t_hold_flush_matrix t_dsu_b2b \
          t_lead1_mret_buserr t_lead2_wfi_buserr t_hazard t_cov_fault t_cov_csr
# the rest of the core programs of tb/core/run/*.toml, so the Cadence coverage
# session (flow/regress/garuda.vsif, prog_* tests) finds every image (G5 5.8, 5.9)
ATESTS += t_core_mret_buserr t_core_wfi_buserr t_core_trap_wfi t_core_wfi_mret t_core_ctl t_core_ctl_arch t_core_irq_nest \
          t_core_preempt t_perf_mix t_cov_illegal t_cov_dsu t_cov_rereset t_cov_irq \
          t_cov_misfetch t_exc_priority t_dsu_macsat_rd t_dsu_gate t_cov_vplan t_cov_wfi_mti t_dsu_ovf_raw \
          t_cov_csr_ro t_cov_irq_ids

ALL     = $(addprefix $(BUILD)/,$(addsuffix .hex,$(CTESTS) $(ATESTS)))

# ---- Rev 4.0 chip: Boot ROM image and ISRAM-resident chip-level tests -------
CHIPTESTS = t_chip_basic t_chip_irq t_chip_wdt t_chip_jtag t_chip_flash t_chip_uart t_chip_periph \
            t_chip_integ t_chip_swirq t_chip_cov t_chip_stress t_chip_irqprio t_chip_regs t_chip_mem
CHIPFLAGS = -Icommon -Ichip
CHIP_ALL  = $(BUILD)/bootrom.hex $(BUILD)/flash.hex \
            $(addprefix $(BUILD)/,$(addsuffix .hex,$(CHIPTESTS)))

.PHONY: all chip clean dump
all: $(ALL) $(CHIP_ALL)
chip: $(CHIP_ALL)

# GARUDA_HAVE_SPIM swaps boot.c's stub for the real block 13 driver; without it
# the flash reads as erased and boot always takes the recovery path.
$(BUILD)/bootrom.elf: bootrom/rom_start.S bootrom/boot.c bootrom/spim.c \
                      bootrom/link_rom.ld common/garuda_map.h | $(BUILD)
	$(CC) $(CFLAGS) $(CHIPFLAGS) -DGARUDA_HAVE_SPIM \
	    -T bootrom/link_rom.ld -no-pie -static \
	    bootrom/rom_start.S bootrom/boot.c bootrom/spim.c -o $@

# 1024 words: unused ROM is 0x0000_0000, an illegal instruction (rom_fill)
$(BUILD)/bootrom.hex: $(BUILD)/bootrom.bin
	python3 ../tools/elf2hex.py $< $@ --base 0x10000000 --words 1024

$(BUILD)/t_chip_%.elf: chip/t_chip_%.c chip/crt0_chip.S $(wildcard chip/*.h) chip/link_chip.ld common/garuda_map.h | $(BUILD)
	$(CC) $(CFLAGS) $(CHIPFLAGS) -T chip/link_chip.ld -no-pie -static \
	    chip/crt0_chip.S $< -o $@

$(BUILD)/t_chip_%.hex: $(BUILD)/t_chip_%.bin
	python3 ../tools/elf2hex.py $< $@ --base 0x00000000

# V1 (hclk500): the same chip programs built with -DCHIP_FAST into build/fast/.
# crt0_chip.S then sets RSTCTL.FAST and waits for CLKSTAT.FASTACT before main,
# so each program runs at hclk 500 MHz / pclk 250 MHz. The DIV2 images above are
# unchanged. Suite: tb/soc/run/chip_fast.toml.
FAST     = $(BUILD)/fast
CHIP_FAST_ALL = $(FAST)/flash.hex $(addprefix $(FAST)/,$(addsuffix .hex,$(CHIPTESTS)))
.PHONY: chip_fast
chip_fast: $(BUILD)/bootrom.hex $(CHIP_FAST_ALL)
.PRECIOUS: $(FAST)/%.elf $(FAST)/%.bin
$(FAST):
	mkdir -p $@
$(FAST)/t_chip_%.elf: chip/t_chip_%.c chip/crt0_chip.S $(wildcard chip/*.h) chip/link_chip.ld common/garuda_map.h | $(FAST)
	$(CC) $(CFLAGS) $(CHIPFLAGS) -DCHIP_FAST -T chip/link_chip.ld -no-pie -static \
	    chip/crt0_chip.S $< -o $@
$(FAST)/t_chip_%.hex: $(FAST)/t_chip_%.bin
	python3 ../tools/elf2hex.py $< $@ --base 0x00000000
$(FAST)/flash.hex: $(FAST)/t_chip_flash.bin | $(FAST)
	python3 ../tools/mkbootimg.py $< $@ --entry 0x0 --size 69632 \
	    --bin $(FAST)/flash.bin

# The SPI flash image: a boot header plus t_chip_flash, byte per line for the
# flash model's backing store. This is the only image the chip loads itself.
# --entry 0 because link_chip.ld places .text.init (_start) first in ISRAM.
$(BUILD)/flash.hex: $(BUILD)/t_chip_flash.bin | $(BUILD)
	python3 ../tools/mkbootimg.py $< $@ --entry 0x0 --size 69632 \
	    --bin $(BUILD)/flash.bin

# ---- KV260 FPGA bring-up programs (fpga/kv260/README.md) --------------------
# Same crt0/link/tohost contract as the chip tests, so the host runner loads
# them the same way. PCLK_HZ is the FPGA build's pclk (hclk/2 = 25 MHz).
FPGATESTS = t_fpga_hello
PCLK_HZ  ?= 25000000
.PHONY: fpga
fpga: $(BUILD)/bootrom.hex $(addprefix $(BUILD)/,$(addsuffix .hex,$(CHIPTESTS) $(FPGATESTS)))

$(BUILD)/t_fpga_%.elf: fpga/t_fpga_%.c chip/crt0_chip.S chip/chip.h chip/link_chip.ld common/garuda_map.h | $(BUILD)
	$(CC) $(CFLAGS) $(CHIPFLAGS) -DPCLK_HZ=$(PCLK_HZ)u -T chip/link_chip.ld -no-pie -static \
	    chip/crt0_chip.S $< -o $@

$(BUILD)/t_fpga_%.hex: $(BUILD)/t_fpga_%.bin
	python3 ../tools/elf2hex.py $< $@ --base 0x00000000

$(BUILD):
	@mkdir -p $(BUILD)

# C tests link against crt0
$(BUILD)/%.elf: tests/%.c $(COMMON) common/link.ld | $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) $(COMMON) $< -o $@

# Assembly tests are their own reset vector -- no crt0. One pattern rule, so
# adding a test means adding its name to ATESTS and nothing else.
$(BUILD)/%.elf: tests/%.S common/link.ld | $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) $< -o $@

$(BUILD)/%.bin: $(BUILD)/%.elf
	$(OBJCOPY) -O binary $< $@

$(BUILD)/%.hex: $(BUILD)/%.bin
	python3 ../tools/elf2hex.py $< $@

dump:
	@for t in $(CTESTS) $(ATESTS); do \
	  echo "=== $$t ==="; $(OBJDUMP) -d $(BUILD)/$$t.elf | head -40; \
	done

clean:
	rm -rf $(BUILD)
