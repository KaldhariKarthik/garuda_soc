#!/usr/bin/env bash
# aon_cdc_check.sh - structural aon_clk <-> hclk/pclk CDC check (hclk500 B).
# Elaborates clk_div + reset_ctrl as the chip wires them (aon_cdc_top.sv) with
# yosys-slang and checks every crossing (aon_cdc_check.py). Exit 1 on a crossing
# that does not end in a synchroniser. Output: sim/cdc_aon/.
set -euo pipefail
cd "$(dirname "$0")/../../.."
OUT=sim/cdc_aon
mkdir -p "$OUT"
SRCS="rtl/common/garuda_pkg.sv $(python3 scripts/expand_filelist.py rtl/clk_div/filelist.f | tr '\n' ' ') \
$(python3 scripts/expand_filelist.py rtl/reset_ctrl/filelist.f | tr '\n' ' ') flow/2_static/cdc/aon_cdc_top.sv"
yosys -q -l "$OUT/yosys.log" -p "plugin -i slang; read_slang -DSYNTHESIS $SRCS --top aon_cdc_top; \
hierarchy -top aon_cdc_top; proc; flatten; opt_clean; write_json $OUT/aon_cdc_top.json"
python3 flow/2_static/cdc/aon_cdc_check.py "$OUT/aon_cdc_top.json" | tee "$OUT/aon_cdc_check.txt"
exit "${PIPESTATUS[0]}"
