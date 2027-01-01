#!/usr/bin/env bash
# =============================================================================
# run_pnr.sh <variant> [--from <variant>] [--cores N] [--fallback-cores M]
#            [--no-mmhold] [--no-macro-skew] [--aon-hold] [--no-hold-eco] [--to-cts]
#            [--route-only] [--dry-run]
#
# One GARUDA ASAP7 run, synthesis to GDS, in the order the B3 runs settled on:
#
#   1. ORFS synth .. cts               (or copy them from --from <variant>)
#   1b. run_macro_skew.sh              per-macro clock balancing (hclk500; --no-macro-skew skips)
#   1c. run_aon_hold.sh                aon_clk -> hclk/pclk hold on the aon branch (--aon-hold; only for RTL
#                                      before hclk500 B: since B those crossings are synchronisers, no hold check)
#   2. run_mm_hold.sh                  multi-mode hold repair (PD-9)
#   2b. run_hold_eco.sh                with PD_CORNERS: hold left after step 2, buffered on the
#                                      short branch only (hclk500 SRAM pins; --no-hold-eco skips)
#      --to-cts stops after step 2 and its STA: no route.
#      --route-only starts at step 3 on the variant's own CTS database (after a --to-cts run).
#   3. ORFS finish                     global route, detailed route, fill, GDS
#      under a memory guard: if available memory falls below GUARD_AVAIL_MIB
#      while swap use is above GUARD_SWAP_MIB, the route is stopped and
#      restarted once with --fallback-cores threads (TOOL-21: pnr_r5 was
#      OOM-killed at 16 threads; pnr_r6/r7 peaked at 8.65 GiB with 8).
#   4. run_sta.sh <variant> route      every DIVSEL scenario on the routed
#      database, then qor.py for the run's one-page summary.
#
# Corners (PD-13, the pnr_r8 flow; on when PD_CORNERS is set, e.g. "WC TC BC"):
#   - before step 2, run_block_libs.sh writes each memory block's model per corner;
#   - step 2 repairs hold over PD_MM_SCENES (default: div1_WC div16_WC div1_BC div2_BC
#     div16_BC), to MMHOLD_MARGIN ps of positive slack (default 10), for at most
#     MMHOLD_MAX_ITER iterations (default 1500); the STA after it checks all 15 scenes;
#   - step 4 runs STA of every mode at every corner, after CTS and after route,
#     then run_validate.sh; with PD_SAIF=<activity.saif>, run_power.sh at TT.
#
# --from copies a finished run's results up to CTS (the pnr_r7 pattern:
# "pnr_r6 up to CTS, then the new hold repair"), dropping every 5_*/6_* file.
#
# Log of the driver: $PD_LOGS/run_pnr.log; memory samples:
# $PD_LOGS/run_pnr_mem.log (time used_MiB avail_MiB swap_MiB). Before a full
# run under WSL, check .wslconfig (flow/pd/TOOLS.md §1, D-30).
# =============================================================================
set -uo pipefail
usage() { sed -n '3,4p' "$0" | sed 's/^# //'; exit 2; }

V=""; FROM=""; CORES=8; FALLBACK=6; MMHOLD=1; MSKEW=1; AONH=0; HECO=1; TOCTS=0; ROUTEONLY=0; DRY=0
while [ $# -gt 0 ]; do
    case $1 in
        --from)            FROM=${2:?}; shift 2 ;;
        --cores)           CORES=${2:?}; shift 2 ;;
        --fallback-cores)  FALLBACK=${2:?}; shift 2 ;;
        --no-mmhold)       MMHOLD=0; shift ;;
        --no-macro-skew)   MSKEW=0; shift ;;
        --aon-hold)        AONH=1; shift ;;
        --no-aon-hold)     AONH=0; shift ;;
        --no-hold-eco)     HECO=0; shift ;;
        --to-cts)          TOCTS=1; shift ;;
        --route-only)      ROUTEONLY=1; shift ;;
        --dry-run)         DRY=1; shift ;;
        -h|--help)         usage ;;
        -*)                echo "run_pnr: unknown option $1"; usage ;;
        *)                 [ -z "$V" ] || usage; V=$1; shift ;;
    esac
done
[ -n "$V" ] || usage
GUARD_AVAIL_MIB=${GUARD_AVAIL_MIB:-700}
GUARD_SWAP_MIB=${GUARD_SWAP_MIB:-4000}
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck disable=SC1091
source "$here/pd_env.sh" "$V" || exit 1

mkdir -p "$PD_LOGS"
LOG=$PD_LOGS/run_pnr.log
say() { echo "$(date +%T) $*" | tee -a "$LOG"; }
step() {   # step <description> <command...>: print it; run it unless --dry-run
    local what=$1; shift
    say "STEP $what: $*"
    [ $DRY -eq 1 ] && return 0
    "$@"
}

# ---- 1. results up to CTS -----------------------------------------------------
copy_from() {   # every garuda* design (the core and its hardened memories)
    local k d n stamp
    # One common, current date on every copied file. cp -a keeps the old dates,
    # and ORFS rebuilds a stage whose inputs (the SDC, for example) are newer, so
    # a constraint edit since the earlier run made the finish step redo synth..cts
    # and drop the hold repair (PD-18).
    stamp=$(date +%s)
    for k in results logs reports objects; do
        for d in "$PD_WORK/$k/asap7"/garuda*/"$FROM"; do
            [ -d "$d" ] || continue
            n=${d%/"$FROM"}/$V
            if [ -e "$n" ]; then
                # this script writes run_pnr.log into the new logs directory before
                # the copy starts; anything else there means the variant is in use
                if [ -n "$(ls -A "$n" | grep -v '^run_pnr')" ]; then
                    say "exists: $n (pick a new variant name)"; return 1
                fi
                cp -a "$d/." "$n/"
            else
                cp -a "$d" "$n"
            fi
            # only the core's route results are redone; a hardened memory block
            # keeps its 6_final (its LEF, liberty and corner models come from it)
            case $d in */asap7/garuda/*) rm -f "$n"/5_* "$n"/6_* "$n"/route.guide ;; esac
            find "$n" -type f -exec touch -h -d "@$stamp" {} +
        done
    done
}
if [ $ROUTEONLY -eq 1 ]; then
    [ -s "$PD_RESULTS/4_cts.odb" ] || { say "--route-only: no $PD_RESULTS/4_cts.odb"; exit 1; }
    say "--route-only: steps 1-2 skipped, routing $PD_RESULTS/4_cts.odb"
elif [ -n "$FROM" ]; then
    [ -d "$PD_WORK/results/asap7/garuda/$FROM" ] || { say "no run $FROM"; exit 1; }
    step "copy $FROM up to CTS" copy_from || exit 1
    # A copied CTS result that went through mm_hold keeps the DIV2-only
    # original next to it; start from that, so the repair is not stacked.
    # (the hold ECO's input is dropped: it is redone from the new mm_hold result)
    [ $DRY -eq 0 ] && rm -f "$PD_RESULTS/4_cts_noeco.odb"
    if [ $DRY -eq 0 ] && [ -s "$PD_RESULTS/4_cts_div2only.odb" ]; then
        mv -f "$PD_RESULTS/4_cts_div2only.odb" "$PD_RESULTS/4_cts.odb"
    fi
    # likewise before the macro clock balancing
    if [ $DRY -eq 0 ] && [ -s "$PD_RESULTS/4_cts_noaon.odb" ]; then
        mv -f "$PD_RESULTS/4_cts_noaon.odb" "$PD_RESULTS/4_cts.odb"
    fi
    if [ $DRY -eq 0 ] && [ -s "$PD_RESULTS/4_cts_noskew.odb" ]; then
        mv -f "$PD_RESULTS/4_cts_noskew.odb" "$PD_RESULTS/4_cts.odb"
    fi
else
    # the hardened memory blocks first (BLOCKS), then the core up to CTS
    # ORFS_SETUP_MARGIN (ps, optional, PD-23): SETUP_SLACK_MARGIN for ORFS's own CTS and
    # global-route repair_timing only, so their hold buffers keep that much setup (ORFS
    # default 0). Placement first without it, so floorplan/resize repair is unchanged.
    to_cts() { orfs_make NUM_CORES="$CORES" build_macros > "$PD_LOGS/run_pnr_cts.log" 2>&1 \
               && { [ -z "${ORFS_SETUP_MARGIN:-}" ] \
                    || orfs_make NUM_CORES="$CORES" place >> "$PD_LOGS/run_pnr_cts.log" 2>&1; } \
               && orfs_make NUM_CORES="$CORES" ${ORFS_SETUP_MARGIN:+SETUP_SLACK_MARGIN=$ORFS_SETUP_MARGIN} cts \
                    >> "$PD_LOGS/run_pnr_cts.log" 2>&1; }
    step "ORFS synth..cts (log run_pnr_cts.log)" to_cts \
        || { say "ORFS failed before CTS: $PD_LOGS/run_pnr_cts.log"; exit 1; }
fi

# ---- 2. multi-mode (and multi-corner) hold repair ------------------------------
PD_CORNERS=${PD_CORNERS:-}
[ $ROUTEONLY -eq 1 ] && { MMHOLD=0; MSKEW=0; AONH=0; }
PD_MM_SCENES=${PD_MM_SCENES:-"div1_WC div16_WC div1_BC div2_BC div16_BC"}   # div1 = FAST (hclk500); 5 scenes fit in 12 GB
MMHOLD_MAX_ITER=${MMHOLD_MAX_ITER:-1500}
export MMHOLD_MAX_ITER
MMHOLD_MARGIN=${MMHOLD_MARGIN:-10}
export MMHOLD_MARGIN
if [ -n "$PD_CORNERS" ] && [ $ROUTEONLY -eq 0 ]; then
    step "memory block models per corner ($PD_CORNERS)" "$here/run_block_libs.sh" "$V" "$PD_CORNERS" \
        || { say "run_block_libs failed"; exit 1; }
fi
# ---- 1b. per-macro clock balancing (hclk500) -------------------------------------
if [ $MSKEW -eq 1 ]; then
    step "per-macro clock balancing" "$here/run_macro_skew.sh" "$V" || { say "macro_skew failed"; exit 1; }
fi
# ---- 1c. aon_clk -> hclk/pclk hold, on the aon branch only (hclk500) ------------
if [ $AONH -eq 1 ] && [ -n "$PD_CORNERS" ]; then
    step "aon_clk crossing hold" "$here/run_aon_hold.sh" "$V" || { say "aon_hold failed"; exit 1; }
fi
if [ $MMHOLD -eq 1 ]; then
    if [ -n "$PD_CORNERS" ]; then
        mmc=$(echo $PD_MM_SCENES | tr ' ' '\n' | sed 's/.*_//' | sort -u | tr '\n' ' ')
        step "hold repair over $PD_MM_SCENES (margin $MMHOLD_MARGIN ps)" \
            env PD_CORNERS="$mmc" PD_SCENES="$PD_MM_SCENES" "$here/run_mm_hold.sh" "$V" \
            || { say "mm_hold failed"; exit 1; }
        if [ $HECO -eq 1 ]; then
            step "hold ECO on the short branches" "$here/run_hold_eco.sh" "$V" \
                || { say "hold_eco failed"; exit 1; }
        fi
        step "STA after CTS, every mode and corner" env PD_CORNERS="$PD_CORNERS" "$here/run_sta.sh" "$V" cts \
            || say "STA after CTS reported a failed scene"
    else
        step "multi-mode hold repair" "$here/run_mm_hold.sh" "$V" || { say "mm_hold failed"; exit 1; }
    fi
fi

if [ $TOCTS -eq 1 ]; then
    say "--to-cts: stopping before route"
    exit 0
fi

# ---- 3. route .. GDS under the memory guard --------------------------------
MEMLOG=$PD_LOGS/run_pnr_mem.log
finish() {   # finish <cores>: 0 = done, 1 = failed, 3 = stopped by the guard
    local nc=$1 p u a s rc
    say "ORFS finish, NUM_CORES=$nc"
    # setsid: its own process group, so the guard can stop make and every
    # openroad under it with one signal. A shell function cannot be exec'd,
    # hence bash -c with orfs_make exported.
    export -f orfs_make
    # make -o on every result up to CTS: never remade, whatever make thinks of its
    # prerequisites' dates (pnr_r15: finish redid 2_floorplan..4_cts after the hold ECO)
    local keep=() f
    for f in "$PD_RESULTS"/[1-4]_*; do [ -f "$f" ] && keep+=(-o "$f"); done
    setsid bash -c 'orfs_make "$@"' _ "${keep[@]}" NUM_CORES="$nc" ${ORFS_SETUP_MARGIN:+SETUP_SLACK_MARGIN=$ORFS_SETUP_MARGIN} finish \
        > "$PD_LOGS/run_pnr_finish_nc$nc.log" 2>&1 &
    p=$!
    while kill -0 "$p" 2> /dev/null; do
        read -r u a < <(free -m | awk '/^Mem:/{print $3, $7}')
        s=$(free -m | awk '/^Swap:/{print $3}')
        echo "$(date +%T) $u $a $s" >> "$MEMLOG"
        if [ "$a" -lt "$GUARD_AVAIL_MIB" ] && [ "$s" -gt "$GUARD_SWAP_MIB" ]; then
            say "GUARD: available ${a} MiB, swap ${s} MiB: stopping NUM_CORES=$nc"
            kill -TERM -- "-$p" 2> /dev/null; sleep 5; kill -KILL -- "-$p" 2> /dev/null
            wait "$p" 2> /dev/null
            return 3
        fi
        sleep 15
    done
    wait "$p"; rc=$?
    say "NUM_CORES=$nc exit=$rc"
    awk 'BEGIN{a=1e9} $2~/^[0-9]+$/{if($2>u)u=$2; if($3<a)a=$3; if($4>s)s=$4}
         END{print "peak used " u+0 " MiB, min available " a " MiB, peak swap " s+0 " MiB"}' \
        "$MEMLOG" | tee -a "$LOG"
    return $rc
}
if [ $DRY -eq 1 ]; then
    say "STEP ORFS finish: NUM_CORES=$CORES (fallback $FALLBACK under the memory guard)"
else
    touch "$PD_RESULTS/.before_finish"
    finish "$CORES"; rc=$?
    if [ $rc -ne 0 ]; then
        if [ $rc -eq 3 ] || dmesg 2> /dev/null | tail -20 | grep -q "Killed process.*openroad"; then
            rm -f "$PD_RESULTS/5_2_route.odb"
            finish "$FALLBACK" || { say "finish failed at NUM_CORES=$FALLBACK"; exit 1; }
        else
            say "finish failed: $PD_LOGS/run_pnr_finish_nc$CORES.log"; exit 1
        fi
    fi
fi
# The finish step must only add route stages. A rebuilt synth..cts result
# means the hold repair above is gone (PD-18): stop instead of reporting it.
if [ $DRY -eq 0 ]; then
    rebuilt=$(find "$PD_RESULTS" -maxdepth 1 -name '[1-4]_*' -newer "$PD_RESULTS/.before_finish" | head -3)
    if [ -n "$rebuilt" ]; then
        say "ERROR: ORFS finish rebuilt stages up to CTS ($(echo $rebuilt | xargs -n1 basename | tr '\n' ' ')); the hold repair is lost"
        exit 1
    fi
fi

# ---- 4. sign-off style checks of the exploratory run ---------------------------
step "STA, every DIVSEL scenario${PD_CORNERS:+ and corner}" env PD_CORNERS="$PD_CORNERS" "$here/run_sta.sh" "$V" route \
    || say "STA reported a failed scenario"
if [ -n "$PD_CORNERS" ]; then
    step "validation (clock tree, limits, DRC, congestion)" "$here/run_validate.sh" "$V" "$PD_CORNERS" \
        || say "validation failed"
    if [ -n "${PD_SAIF:-}" ]; then
        step "power at TT from $PD_SAIF" "$here/run_power.sh" "$V" TC "$PD_SAIF" || say "power failed"
    fi
fi
if [ -f "$here/qor.py" ]; then
    step "QoR summary" python3 "$here/qor.py" "$V" || true
fi
say "run_pnr: $V done"
