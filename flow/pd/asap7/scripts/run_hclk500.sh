#!/usr/bin/env bash
# =============================================================================
# run_hclk500.sh <variant> [run_pnr options] -- the hclk500 (500 MHz FAST) ASAP7 recipe in one
# command, synthesis to GDS (2026-12-30). It is run_pnr.sh with every corner and the hold ECO
# settings that closed pnr_r15 (HCLK500_LOG_2026-12-15 sec. 5.26), in one ECO pass:
#   slew repair: margin 20 %, max fanout 24, max wire 120 um (the SRAM rdata wire and two
#                47/49-load buffers went over 320 ps at SS after route otherwise)
#   setup pass:  +40 ps over every scene, upsizing and Vt swap only (pnr_r15; +20 left
#                too little room for the reserve below)
#   hold ECO:    +25 ps, +45 ps for pclk endpoints (they lose ~27 ps of FF hold in routing),
#                40 ps of SS setup reserved per buffer (pnr_r13l: 30 was too little on a pclk
#                read path; pnr_r13m removed two buffers there by hand), and 25 ps of SS setup
#                left after every chain (pnr_r14: two chains on one path, -0.83 ps after route)
#   mm hold:     buffers a path only while 40 ps of setup is left (-setup_margin; pnr_r17:
#                the default 0 put ~500 ps of hold buffers on the DSRAM -> u_memwb read path,
#                -5.8 ps at div1_WC after CTS, PD-23); what it leaves goes to the hold ECO
#   ORFS CTS and global-route repair: SETUP_SLACK_MARGIN 40 ps (ORFS_SETUP_MARGIN; pnr_r17:
#                ORFS's CTS hold repair put 7 of those buffers there, ~2,800 in all, at 0)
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
export HECO_SETUP_MARGIN=${HECO_SETUP_MARGIN:-40}
export HECO_SETUP_RESERVE=${HECO_SETUP_RESERVE:-25}
export HECO_D_SETUP=${HECO_D_SETUP:-40}
export MMHOLD_SETUP_MARGIN=${MMHOLD_SETUP_MARGIN:-40}
export ORFS_SETUP_MARGIN=${ORFS_SETUP_MARGIN:-40}
exec "$here/run_pnr.sh" "$@"
