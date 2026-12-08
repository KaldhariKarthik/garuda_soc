#!/usr/bin/env bash
# =============================================================================
# run_path_families.sh <variant> [mode] [corners]
#
# The worst register-to-register setup paths of the routed database of one
# DIVSEL mode (default div2) at each corner (default "WC TC BC"), grouped by
# source and destination block: PF_PATHS paths (default 5000), blocks named
# by PF_DEPTH hierarchy levels (default 3). PF_EXCLUDE (cell patterns) drops
# the paths that start at those cells; PF_TAG names the output directory
# (default path_families).
#
# Writes $PD_ANALYSIS/<variant>_<PF_TAG>/families_<corner>.log and
# families.csv (corner,slack,paths,family,worst).
# =============================================================================
set -euo pipefail
V=${1:?usage: run_path_families.sh <variant> [mode] [corners]}
M=${2:-div2}
C=${3:-"WC TC BC"}
export PD_CORNERS="$C"
# shellcheck disable=SC1091
source "$(dirname "$0")/pd_env.sh" "$V"

export ODB=$PD_RESULTS/6_final.odb SPEF=$PD_RESULTS/6_final.spef SDC=$PD_SDC_DIR/garuda_$M.sdc
export PF_PATHS=${PF_PATHS:-5000} PF_DEPTH=${PF_DEPTH:-3} PF_EXCLUDE=${PF_EXCLUDE:-}
[ -s "$ODB" ] && [ -s "$SPEF" ] || { echo "run_path_families: no routed database for $V"; exit 1; }

out=$PD_ANALYSIS/${V}_${PF_TAG:-path_families}
mkdir -p "$out"
csv=$out/families.csv
echo "corner,slack,paths,family,worst" > "$csv"
for c in $C; do
    lv=PD_LIBS_$c
    export LIB_FILES="${!lv}" ADDITIONAL_LIBS="" CORNER_TAG=$c
    log=$out/families_$c.log
    PD_CORNERS="" pd_openroad "$log" "$PD_SCRIPTS/path_families.tcl" || true
    grep "^=== exclude" "$log" || true
    grep -q "^=== DONE" "$log" || { echo "run_path_families: $c FAILED, see $log"; exit 1; }
    sed -n 's/^FAM \([A-Z]*\) slack \([^ ]*\) paths \([0-9]*\) family \(.*\) worst \(.*\)$/\1,\2,\3,\4,\5/p' "$log" >> "$csv"
done
echo "run_path_families: $csv"
