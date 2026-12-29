#!/usr/bin/env bash
# =============================================================================
# run_hclk500.sh <variant> [run_pnr options] -- the hclk500 (500 MHz FAST) ASAP7 recipe in one
# command, synthesis to GDS (2026-12-30). It is run_pnr.sh with every corner and the hold ECO
# settings that closed pnr_r13m (HCLK500_LOG_2026-12-15 sec. 5.21-5.22), in one ECO pass:
#   slew repair: margin 20 %, max fanout 24, max wire 120 um (the SRAM rdata wire and two
#                47/49-load buffers went over 320 ps at SS after route otherwise)
#   setup pass:  +20 ps over every scene, upsizing and Vt swap only
#   hold ECO:    +25 ps, +45 ps for pclk endpoints (they lose ~27 ps of FF hold in routing),
#                40 ps of SS setup reserved per buffer (pnr_r13l: 30 was too little on a pclk
#                read path; pnr_r13m removed two buffers there by hand)
# Any variable can be overridden from the environment.
# =============================================================================
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
export PD_CORNERS=${PD_CORNERS:-"WC TC BC"}
export HECO_MARGIN_PS=${HECO_MARGIN_PS:-25}
export HECO_PCLK_MARGIN_PS=${HECO_PCLK_MARGIN_PS:-45}
export HECO_SLEW_MARGIN=${HECO_SLEW_MARGIN:-20}
export HECO_MAX_FANOUT=${HECO_MAX_FANOUT:-24}
export HECO_MAX_WIRE_UM=${HECO_MAX_WIRE_UM:-120}
export HECO_SETUP_MARGIN=${HECO_SETUP_MARGIN:-20}
export HECO_D_SETUP=${HECO_D_SETUP:-40}
exec "$here/run_pnr.sh" "$@"
