# hclk500 lab checklist (Cadence tools), 2026-12-30

Branch `hclk500`, which since 2026-12-31 also holds everything on `main` (merge `5412c85`: AHB-7, D-44..D-46,
the Xcelium/JasperGold flow), so these checks cover the code that would be merged. Everything that runs on
open-source tools has passed on it (log §5.21 to §5.24, and §5.27 for the merged code). These checks
need the lab's Cadence licences. Run them in this order, from the repository root, and send back what each
step names under **Send back**. Do not change any file; if a step fails, send its output.

## 0. Set up

```
git fetch origin
git checkout hclk500
git pull --ff-only             # a checkout made before 2026-12-31 is behind
git log --oneline -1          # note this commit id in your reply
source scripts/setup_env.sh   # bash; for JasperGold (step 4) use tcsh: source /home/install/cshrc
make -C sw all chip_fast      # firmware images used by steps 5 and 6
```

## 1. Genus: does the SDC load, at all five clock ratios?

```
make sdc_check
```

**Pass:** five lines, `run_sdc_check: garuda_rtl.sdc loads clean at DIV1`, then DIV2, DIV4, DIV8, DIV16; exit 0.
DIV1 is the new 500 MHz mode. This file did not load since 2026-11-16 (TOOL-A41) and was fixed without Genus,
so a failure here is likely and expected to be small (an object name).
**Send back:** the terminal output; on a failure, `sim/sdc_check/div<N>/read_sdc.log` and
`sim/sdc_check/div<N>/intent_findings.txt` of each failing ratio.

## 2. Genus: structural synthesis

```
make synth
```

**Pass:** `run_genus: garuda_chip_top structurally clean`, and `GENUS_LATCHES 2` (the two clock gates,
`core_clk_gate` and the new `pclk_gate`).
**Send back:** the terminal output; on a failure, `sim/genus_garuda_chip_top/latches.rpt` and `check_design.rpt`.
(If the only complaint is the pclk_gate latch under a different name, that is expected: send the name.)

## 3. HAL lint, judged against the waiver list

```
make static_lint
```

**Pass:** the summary line `hal_zero: N findings: ... 0 open (E 0, W 0, N 0), 0 bad rows` and no `hal_zero: STALE` line.
The clock-divider and reset-controller waiver rows were moved to the new RTL lines by hand (HAL could not be
run here), and the new RTL (FAST select, synchronisers, three-cycle multiplier) may add a few findings.
**Send back:** the terminal output and `sim/static/hal.log`.

## 4. JasperGold CDC on the whole chip (tcsh)

```
source /home/install/cshrc
/home/install/JASPER/bin/jg -allow_unsupported_OS -cdc -batch -no_jges -proj sim/cdc_chip flow/2_static/cdc/cdc_chip.tcl
```

**Pass:** `sim/cdc_chip/reports/violations.csv` has the header line only (0 unwaived violations).
New since the last run (2026-11-20): refclk/aon_clk and hclk/pclk are now separate asynchronous groups, so
the tool should report the new 2-flop synchronisers in the clock divider and reset controller (DIVSEL, FAST,
DIVACT/FASTACT, SWRST/watchdog/debugger requests, the reset-event flag) as passing NDFF schemes.
**Send back:** the whole `sim/cdc_chip/reports/` directory (domains, pairs, schemes, violations, waivers CSVs).

## 5. Xcelium: block UVM, chip programs, both speeds

```
make uvm_crg            # clock and reset UVM, the block that changed most
make test_chip          # 13 chip programs at the reset ratio (250 MHz)
make test_chip_fast     # the same 13 programs at 500 MHz (new target)
```

**Pass:** `uvm_crg ... PASS` for each UVM test; every chip line shows `RESULT: PASSED` and no `ASSERTION FAILURE`.
**Send back:** the terminal output; for a failure, `sim/<test>/run.log`.

## 6. Xcelium: full gates (longest; run last, overnight if needed)

```
make gate_a             # core regression on Xcelium
make gate_b             # HAL, block benches, chip programs, all block UVM, whole-chip UVM
```

**Pass:** `gate_a: PASS` and `gate_b: PASS`.
**Send back:** the last 60 lines of each, and the name of every target that failed.

## 7. FPGA (Vivado; whoever has it)

```
git checkout hclk500                      # as in step 0
# build the KV260 bitstream exactly as from main (fpga/kv260/README.md, build.tcl)
```

**Pass:** synthesis, implementation and the bitstream complete with timing met at the board clock.
`rtl/fpga/clk_div_fpga.sv` has the same ports as hclk500's `rtl/clk_div/clk_div.sv` (`fast_i` unused, FASTACT
reads 0), and on the board aon_clk = hclk, so the new synchronisers are only two cycles of delay. Firmware must
not set RSTCTL.FAST on the FPGA: DIVBUSY would stay 1 (no current program does).
**Send back:** pass/fail, and the Vivado error if any.

## Not needed

Superlint, SEC and X-propagation are not part of this check. Nothing here needs a 28 nm library.
