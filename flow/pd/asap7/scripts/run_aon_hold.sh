#!/usr/bin/env bash
# =============================================================================
# run_aon_hold.sh <variant> -- hold on the aon_clk -> hclk/pclk crossings
# (aon_hold.tcl, hclk500), between run_macro_skew.sh and run_mm_hold.sh.
#
# The incoming 4_cts.odb is kept as 4_cts_noaon.odb and the result is written as
# 4_cts.odb. Running it again starts again from 4_cts_noaon.odb; run_macro_skew.sh
# removes 4_cts_noaon.odb when it writes a new 4_cts.odb, so the steps do not stack.
#
# Scenes: AONH_PASSES, passes separated by ';', each run on the result of the one
# before. Every mode is needed (the CLKSTAT read legs from clk_div are sensitised
# differently per DIVSEL: pnr_r13c with div1/div16 only left rdata_o[2] at -642 ps
# in div4_WC), but 8 scenes in one session took 11 GB plus 3 GB of swap, so the
# default is three passes of four, each with div1_WC for setup. Adding delay only
# raises hold, so a later pass cannot undo an earlier one.
# Logs: $PD_LOGS/4_16_aon_hold_<n>.log.
# =============================================================================
set -euo pipefail
V=${1:?usage: run_aon_hold.sh <variant>}
PASSES=${AONH_PASSES:-"div1_WC div16_WC div16_BC div1_BC;div1_WC div2_WC div4_WC div8_WC;div1_WC div2_BC div4_BC div8_BC"}
# the per-corner libraries (PD_LIBS_<corner>) come from pd_env.sh for PD_CORNERS
export PD_CORNERS=${PD_CORNERS:-"WC BC"}
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"
cts=$PD_RESULTS/4_cts.odb
orig=$PD_RESULTS/4_cts_noaon.odb
[ -s "$cts" ] || [ -s "$orig" ] || { echo "run_aon_hold: no $cts"; exit 1; }
if [ ! -s "$orig" ]; then
    mv "$cts" "$orig"
    echo "run_aon_hold: kept the incoming CTS database as $(basename "$orig")"
fi
rm -f "$cts"
in=$orig; n=0
IFS=';' read -ra plist <<< "$PASSES"
for scenes in "${plist[@]}"; do
    n=$((n + 1))
    out=$PD_RESULTS/4_cts_aonh$n.odb
    log=$PD_LOGS/4_16_aon_hold_$n.log
    modes=$(echo $scenes | tr ' ' '\n' | sed 's/_.*//' | sort -u | tr '\n' ' ')
    corners=$(echo $scenes | tr ' ' '\n' | sed 's/.*_//' | sort -u | tr '\n' ' ')
    echo "run_aon_hold: pass $n: $scenes"
    if ! ODB_IN=$in ODB_OUT=$out PD_SCENES="$scenes" PD_MODES="$modes" PD_CORNERS="$corners" \
            pd_openroad "$log" "$PD_SCRIPTS/aon_hold.tcl" || [ ! -s "$out" ]; then
        echo "run_aon_hold: FAILED in pass $n, see $log"
        exit 1
    fi
    grep -E "^aon_hold: round|skipped|no pin|^=== AON" "$log" || true
    sed -n '/^=== after/,/^tns min/p' "$log"
    [ "$in" = "$orig" ] || rm -f "$in"
    in=$out
done
mv "$in" "$cts"
echo "run_aon_hold: wrote $cts"
