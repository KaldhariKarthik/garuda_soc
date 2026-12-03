#!/usr/bin/env bash
# =============================================================================
# run_margin_sweep.sh <variant> [mode] [corners]
#
# Hold-margin sweep on the routed database (6_final.odb, 6_final.spef) of one
# DIVSEL mode (default div2) at each corner (default "WC TC BC"): hold
# uncertainty SWEEP_UNC (default "0 10 20 30 40 50 60" ps) times flat OCV
# derate SWEEP_OCV (default "0.00 0.05 0.10"). One openroad run per corner.
#
# Writes $PD_ANALYSIS/<variant>_margin_sweep/sweep_<corner>.log and
# sweep.csv (corner,ocv,unc_ps,hold_wns,hold_tns,hold_viol,setup_wns,setup_viol).
# =============================================================================
set -euo pipefail
V=${1:?usage: run_margin_sweep.sh <variant> [mode] [corners]}
M=${2:-div2}
C=${3:-"WC TC BC"}
export PD_CORNERS="$C"
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"

export ODB=$PD_RESULTS/6_final.odb SPEF=$PD_RESULTS/6_final.spef SDC=$PD_SDC_DIR/garuda_$M.sdc
export SWEEP_UNC=${SWEEP_UNC:-"0 10 20 30 40 50 60"} SWEEP_OCV=${SWEEP_OCV:-"0.00 0.05 0.10"}
[ -s "$ODB" ] && [ -s "$SPEF" ] || { echo "run_margin_sweep: no routed database for $V"; exit 1; }

out=$PD_ANALYSIS/${V}_margin_sweep
mkdir -p "$out"
csv=$out/sweep.csv
echo "corner,ocv,unc_ps,hold_wns,hold_tns,hold_viol,setup_wns,setup_viol" > "$csv"
for c in $C; do
    lv=PD_LIBS_$c
    export LIB_FILES="${!lv}" ADDITIONAL_LIBS="" CORNER_TAG=$c
    log=$out/sweep_$c.log
    PD_CORNERS="" pd_openroad "$log" "$PD_SCRIPTS/margin_sweep.tcl" || true
    grep -q "^=== DONE" "$log" || { echo "run_margin_sweep: $c FAILED, see $log"; exit 1; }
    awk '/^ROW/ { printf "%s,%s,%s,%s,%s,%s,%s,%s\n", $2, $4, $6, $8, $10, $12, $14, $16 }' "$log" >> "$csv"
    grep "^=== base" "$log" | sed "s/^/$c /"
done
echo "run_margin_sweep: $csv"
