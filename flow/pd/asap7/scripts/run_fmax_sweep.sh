#!/usr/bin/env bash
# =============================================================================
# run_fmax_sweep.sh <variant> [mode] [corners]
#
# Register-to-register setup slack of the routed database (6_final.odb,
# 6_final.spef) of one DIVSEL mode (default div2) at each corner (default
# "WC TC BC") as the refclk period shrinks: SWEEP_PERIODS (default
# "2000 1900 1800 1700 1600 1500 1400" ps; hclk = refclk / 2 at div2).
#
# Writes $PD_ANALYSIS/<variant>_fmax_sweep/sweep_<corner>.log and
# sweep.csv (corner,refclk_ps,hclk_mhz,r2r_wns,from,to).
# =============================================================================
set -euo pipefail
V=${1:?usage: run_fmax_sweep.sh <variant> [mode] [corners]}
M=${2:-div2}
C=${3:-"WC TC BC"}
export PD_CORNERS="$C"
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"

export ODB=$PD_RESULTS/6_final.odb SPEF=$PD_RESULTS/6_final.spef SDC=$PD_SDC_DIR/garuda_$M.sdc
export SWEEP_PERIODS=${SWEEP_PERIODS:-"2000 1900 1800 1700 1600 1500 1400"}
[ -s "$ODB" ] && [ -s "$SPEF" ] || { echo "run_fmax_sweep: no routed database for $V"; exit 1; }

out=$PD_ANALYSIS/${V}_fmax_sweep
mkdir -p "$out"
csv=$out/sweep.csv
echo "corner,refclk_ps,hclk_mhz,r2r_wns,from,to" > "$csv"
for c in $C; do
    lv=PD_LIBS_$c
    export LIB_FILES="${!lv}" ADDITIONAL_LIBS="" CORNER_TAG=$c
    log=$out/sweep_$c.log
    PD_CORNERS="" pd_openroad "$log" "$PD_SCRIPTS/fmax_sweep.tcl" || true
    grep -q "^=== DONE" "$log" || { echo "run_fmax_sweep: $c FAILED, see $log"; exit 1; }
    awk '/^ROW/ { printf "%s,%s,%s,%s,%s,%s\n", $2, $4, $6, $8, $10, $12 }' "$log" >> "$csv"
done
echo "run_fmax_sweep: $csv"
