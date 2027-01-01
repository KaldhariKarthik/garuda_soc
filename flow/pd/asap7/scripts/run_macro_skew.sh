#!/usr/bin/env bash
# =============================================================================
# run_macro_skew.sh <variant> -- per-macro clock balancing between ORFS CTS and
# the multi-mode hold repair (macro_skew.tcl, hclk500).
#
# ORFS's 4_cts.odb is kept as 4_cts_noskew.odb and the balanced database is
# written as 4_cts.odb. Running it again starts again from 4_cts_noskew.odb, and
# drops any 4_cts_div2only.odb left by an earlier hold repair (that one was made
# from the old database), so the steps can be repeated without stacking.
# Timing: the primary SDC (config.mk SDC_FILE, FAST on hclk500) at the WC corner.
# Log: $PD_LOGS/4_15_macro_skew.log.
# =============================================================================
set -euo pipefail
V=${1:?usage: run_macro_skew.sh <variant>}
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"
cts=$PD_RESULTS/4_cts.odb
orig=$PD_RESULTS/4_cts_noskew.odb
[ -s "$cts" ] || [ -s "$orig" ] || { echo "run_macro_skew: no $cts (run ORFS through cts first)"; exit 1; }
if [ ! -s "$orig" ]; then
    mv "$cts" "$orig"
    echo "run_macro_skew: kept ORFS's CTS database as $(basename "$orig")"
fi
rm -f "$PD_RESULTS/4_cts_div2only.odb" "$PD_RESULTS/4_cts_noaon.odb"
sdc=$(orfs_make print-SDC_FILE 2> /dev/null | tail -1 | sed 's/^SDC_FILE *[:=]* *//')
[ -s "$sdc" ] || { echo "run_macro_skew: no SDC_FILE ($sdc)"; exit 1; }
if [ -n "${PD_LIBS_WC:-}" ]; then libs=$PD_LIBS_WC; else libs="$LIB_FILES $ADDITIONAL_LIBS"; fi
log=$PD_LOGS/4_15_macro_skew.log
rm -f "$cts"
if ! ODB_IN=$orig ODB_OUT=$cts SDC=$sdc LIB_FILES="$libs" ADDITIONAL_LIBS="" PD_CORNERS="" \
        pd_openroad "$log" "$PD_SCRIPTS/macro_skew.tcl" || [ ! -s "$cts" ]; then
    echo "run_macro_skew: FAILED, see $log"
    exit 1
fi
sed -n '/^=== macro_skew/,/^=== MACRO_SKEW DONE/p' "$log" | grep -v "^\["
echo "run_macro_skew: wrote $cts (log $log)"
