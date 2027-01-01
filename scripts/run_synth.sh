#!/usr/bin/env bash
# =============================================================================
# run_synth.sh -- generic-gate synthesis of the GARUDA SoC with Yosys
#
# WHAT THIS IS FOR
# ----------------
# This is a STRUCTURAL synthesis check, not the signoff flow. Signoff is Cadence
# Genus against the 28 nm library, and nothing here replaces it. What this does
# give you, on any machine with yosys and no licence at all, is the answer to
# the questions that actually stop a tapeout schedule:
#
#   - does every block synthesise, or is there RTL that only a simulator likes?
#   - how many cells and flops, and does that number move when it should not?
#   - ARE THERE ANY LATCHES?  This is the big one. A latch inferred from an
#     incomplete case or a missing else is invisible in simulation, survives
#     every functional test, and is found at STA or, worse, at silicon.
#   - does the hierarchy actually elaborate with the real leaf cells wired up?
#
# CORE-1 in Docs/bugs/archive/BUGS_HISTORY.md is exactly the class of defect this catches: RTL that
# means one thing to a simulator and something else to a synthesiser, which had
# been in the tree for the life of the project.
#
# USAGE
#     ./scripts/run_synth.sh                  # whole chip (default)
#     ./scripts/run_synth.sh garuda_soc_top   # SoC without clocks/resets
#     ./scripts/run_synth.sh clic_top         # one block
#
# Output lands in sim/synth/<top>/.
# =============================================================================
set -u

TOP=${1:-garuda_chip_top}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || exit 1

case "$TOP" in
    garuda_chip_top) FLIST=rtl/soc/filelist_chip.f ;;
    garuda_soc_top)  FLIST=rtl/soc/filelist_soc.f  ;;
    clic_top)        FLIST=rtl/clic/filelist.f     ;;
    ahb2apb_bridge)  FLIST=rtl/ahb2apb/filelist.f  ;;
    isram_top|dsram_top|bootrom_top) FLIST=rtl/mem/filelist.f ;;
    clk_div)         FLIST=rtl/clk_div/filelist.f  ;;
    reset_ctrl)      FLIST=rtl/reset_ctrl/filelist.f ;;
    ahb_interconnect) FLIST=rtl/ahb/filelist.f     ;;
    dma_top)         FLIST=rtl/dma/filelist.f      ;;
    *) echo "unknown top '$TOP'"; exit 1 ;;
esac

OUT=sim/synth/$TOP
mkdir -p "$OUT"

if ! command -v yosys > /dev/null 2>&1; then
    echo "ERROR: yosys is not on PATH."
    echo "  This machine has no simulator or synthesis tool installed; see"
    echo "  Docs/logs/rtl/RTL_LOG_2026-09-16.md for what has and has not been run."
    echo "  Install with:  choco install yosys   (or use the oss-cad-suite build)"
    exit 127
fi

echo "=== expanding $FLIST ==="
# yosys-slang reads the design (TOOL-A23, 2026-11-18): yosys's own Verilog
# parser stops at `module m import pkg::*;`, which every own module uses since
# the packages came in (0e5e464). The SymbiYosys runs read it the same way
# (tools/run/garuda_fv.py).
SRCS=$(python3 scripts/expand_filelist.py "$FLIST" | tr '\n' ' ') || exit 1
INCS=$(python3 scripts/expand_filelist.py "$FLIST" --incdirs) || exit 1
DEFS=$(python3 scripts/expand_filelist.py "$FLIST" --defines) || exit 1
{ echo "plugin -i slang"
  echo "read_slang -DSYNTHESIS $INCS $DEFS $SRCS --top $TOP"; } > "$OUT/read.ys"
echo "    $(echo $SRCS | wc -w) source files"

cat > "$OUT/synth.ys" <<EOF
# ---- read -------------------------------------------------------------------
$(cat "$OUT/read.ys")

# ---- elaborate --------------------------------------------------------------
hierarchy -check -top $TOP

# ---- generic synthesis ------------------------------------------------------
# proc/opt/fsm/memory/techmap is the standard generic flow. No target library is
# mapped: the point is structural validity and a stable cell/flop/latch count,
# not timing. Genus does the real mapping.
proc
opt -full
fsm
opt -full
memory -nomap
opt -full
techmap
opt -full

# ---- the checks that matter -------------------------------------------------
# -assert makes 'check' FAIL the run on a real problem rather than printing it
# and exiting 0, which is the difference between a gate and a report nobody
# reads.
check -assert

stat
# Write the latch list to a FILE rather than leaving it in the log for grep
# to find. The previous gate grepped the log and printed "No latches
# inferred" while the netlist contained one: the pattern never matched the
# text yosys actually writes. A gate that cannot fail is not a gate -- see
# TOOL-4, TOOL-5 and TB-11 in Docs/bugs/archive/BUGS_HISTORY.md for the same defect three times.
tee -q -o __LATCHFILE__ select -list t:\$dlatch t:\$_DLATCH_* %u
# each latch's source location: yosys-slang flattens the design, so a latch
# is known by the file it comes from, not by its hierarchical name
tee -q -o __LATCHSRC__ printattrs t:\$dlatch t:\$_DLATCH_* %u
EOF
sed -i "s|__LATCHFILE__|$OUT/latches.txt|; s|__LATCHSRC__|$OUT/latch_src.txt|" "$OUT/synth.ys"

echo "=== running yosys ==="
yosys -q -l "$OUT/yosys.log" "$OUT/synth.ys"
RC=$?

echo
echo "=== result ==="
if [ $RC -ne 0 ]; then
    echo "SYNTHESIS FAILED (rc=$RC) -- see $OUT/yosys.log"
    grep -iE "^ERROR|Warning: Wire .* is used but has no driver" "$OUT/yosys.log" | head -20
    exit $RC
fi

# The hierarchy table. Yosys before 0.4x ended its header at the first blank
# line; 0.68 puts a blank line straight after the header and prints the table
# below it, so skip blank lines until the table starts, then stop at the
# first blank line after it.
awk '/=== design hierarchy ===/ { on = 1; print; next }
     on && /^[[:space:]]*$/ { if (seen) exit; next }
     on { seen = 1; print }' "$OUT/yosys.log" | head -40
# The whole-design totals are the last of each count in the log:
# "Number of cells: N" in the old format, "N cells" in 0.68.
for k in wires cells; do
    grep -E "Number of $k|^ +[0-9]+ +$k$" "$OUT/yosys.log" | tail -1
done

# ---- the latch gate ---------------------------------------------------------
# Read the count from the object list yosys wrote, never from the log text.
#
# EXPECTED LATCHES. core_clk_gate is an integrated clock gate: its enable latch
# IS the cell, not a mistake, and both yosys and Genus report it (HANDOFF's
# Genus figure also says 1 latch -- this is that latch). It is allowed BY NAME
# so that any other latch still fails the run. Do not widen this into "ignore
# latches": ERR-U3 once put 24 latches in this netlist, and synthesis was the
# only thing in the whole flow that caught it.
# hclk500 A (2026-12-17) added the second ICG, pclk_gate (pclk = hclk gated every
# other cycle), allowed the same way by its source file (TB-A35: this gate was not
# updated with A and failed every local_synth on hclk500 until 2026-12-30).
ICG_SRC='rtl/core/core_clk_gate.sv|rtl/clk_div/pclk_gate.sv'
LATCHFILE="$OUT/latches.txt"
echo
if [ ! -f "$LATCHFILE" ]; then
    echo "*** LATCH GATE DID NOT RUN -- no $LATCHFILE was produced ***"
    echo "    Refusing to report a latch result that was never measured."
    exit 1
fi
LATCH_ALL=$(grep -c . "$LATCHFILE")
# one src line per latch; the clock gates' latches are the only ones allowed
LATCH_SRC=$(grep -c "src=\"" "$OUT/latch_src.txt")
LATCH_BAD=$(( LATCH_ALL - $(grep "src=\"" "$OUT/latch_src.txt" | grep -cE "$ICG_SRC") ))
[ "$LATCH_SRC" -eq "$LATCH_ALL" ] || { echo "*** LATCH GATE: $LATCH_ALL latches but $LATCH_SRC source locations ***"; exit 1; }
echo "Latches: $LATCH_ALL total, $LATCH_BAD unexpected"
echo "  (the ICG enable latches of core_clk_gate and pclk_gate are expected and allowed by name)"
if [ "$LATCH_BAD" -gt 0 ]; then
    echo "*** UNEXPECTED LATCHES INFERRED -- investigate before anything else ***"
    grep -B1 "src=" "$OUT/latch_src.txt" | grep -vE "$ICG_SRC" | head -20
    exit 1
fi

# ---- the warning gate (plan task 3.1) -----------------------------------------
# Every warning line of the log must match a pattern of
# flow/2_static/yosys_waivers.txt, where each pattern has its reason. A warning
# nobody has looked at fails the run.
WAIVERS=${YOSYS_WAIVERS:-flow/2_static/yosys_waivers.txt}
PATS=$(grep -vE '^#|^[[:space:]]*$' "$WAIVERS" | cut -f1 | paste -sd'|')
NEWW=$(grep -E "Warning: " "$OUT/yosys.log" | grep -vE "$PATS" | sort -u)
echo "Warnings: $(grep -cE 'Warning: ' "$OUT/yosys.log") lines, $(printf '%s' "$NEWW" | grep -c .) not accepted in $WAIVERS"
if [ -n "$NEWW" ]; then
    echo "*** WARNINGS NOT ACCEPTED ***"
    printf '%s\n' "$NEWW" | head -20
    exit 1
fi

echo "Full log: $OUT/yosys.log"
