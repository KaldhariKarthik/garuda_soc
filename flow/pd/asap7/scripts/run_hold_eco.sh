#!/usr/bin/env bash
# =============================================================================
# run_hold_eco.sh <variant> -- hold_eco.tcl on <variant>'s 4_cts.odb, after mm_hold
# (hclk500, 2026-12-27). Keeps the incoming database as 4_cts_noeco.odb.
#   HECO_SCENES  scenes to analyse (default: div1_WC div1_TC div1_BC div2_BC; the hold
#                failures are the same in every DIVSEL mode, and div1 has the least setup)
#   HECO_MARGIN_PS, HECO_BUF, HECO_ROUNDS, HECO_SLEW_MARGIN, HECO_SETUP_MARGIN: see hold_eco.tcl
# Log: $PD_LOGS/4_3_hold_eco.log
# =============================================================================
set -euo pipefail
V=${1:?usage: run_hold_eco.sh <variant>}
SCENES=${HECO_SCENES:-"div1_WC div1_TC div1_BC div2_BC"}
export PD_CORNERS
PD_CORNERS=$(echo $SCENES | tr ' ' '\n' | sed 's/.*_//' | sort -u | tr '\n' ' ')
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"
cts=$PD_RESULTS/4_cts.odb
orig=$PD_RESULTS/4_cts_noeco.odb
[ -s "$cts" ] || [ -s "$orig" ] || { echo "run_hold_eco: no $cts"; exit 1; }
if [ ! -s "$orig" ]; then
    mv "$cts" "$orig"
    echo "run_hold_eco: kept the incoming CTS database as $(basename "$orig")"
fi
rm -f "$cts"
modes=$(echo $SCENES | tr ' ' '\n' | sed 's/_.*//' | sort -u | tr '\n' ' ')
log=$PD_LOGS/4_3_hold_eco.log
echo "run_hold_eco: $V, scenes: $SCENES"
if ! ODB_IN=$orig ODB_OUT=$cts PD_SCENES="$SCENES" PD_MODES="$modes" \
        pd_openroad "$log" "$PD_SCRIPTS/hold_eco.tcl" || [ ! -s "$cts" ]; then
    echo "run_hold_eco: FAILED, see $log"
    exit 1
fi
grep -E "^hold_eco: round|skipped|no pin|without|^=== HOLD" "$log" || true
sed -n '/^=== after/,/^tns min/p' "$log"
echo "run_hold_eco: wrote $cts (log $log)"
