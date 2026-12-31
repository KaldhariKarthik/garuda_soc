#!/usr/bin/env python3
"""gen_sram_macros_lib.py [out] - placeholder liberty of GARUDA's three memory macros (PD-1).

The Genus runs that define GARUDA_SRAM_MACRO call this and read the result, by default
sim/synth/garuda_sram_macros.lib. It is our own text, not a foundry file, and it is generated so
that no .lib is ever tracked in this public repository (make check_tree refuses them).
"""
import os
import sys

HDR = """/* =============================================================================
 * garuda_sram_macros.lib - pin-direction-only liberty for the named memory macros
 * that rtl/mem/sram_wrapper.sv instantiates under GARUDA_SRAM_MACRO (PD-1, 2026-12-24).
 *
 * Written by tools/gen/gen_sram_macros_lib.py for the GARUDA structural Genus runs (scripts/run_genus.sh,
 * scripts/run_sdc_check.sh, flow/signoff/g1/trial_synth.tcl, flow/signoff/g3/
 * floating_nets.tcl). It has no real timing, power or area. It tells Genus that the
 * macros are hard sequential cells: which pins are inputs and outputs, and that clk
 * clocks them (a setup and hold arc from every input to clk, a clk -> rdata arc).
 * Every arc value is 0: they are placeholders that make the clock structure
 * visible, not timing data, and no timing number from these runs means anything.
 * Without the file, a macro that is never read is a black box of unknown pin
 * directions, and its clk port counts as a second driver of hclk (1967 multidriven
 * clock pins, 2026-12-24); without the arcs, check_timing_intent reports clk as a
 * data pin driven by a clock (6 findings per mode, 2026-12-24).
 * Ports must match sram_wrapper's macro branch and flow/pd/asap7/garuda_sram_stubs.v.
 * The foundry memory compiler's liberty replaces this file. No PDK content.
 * ============================================================================= */
"""
O = []; w = O.append
w("library (garuda_sram_macros) {")
for l in """delay_model : table_lookup ;
time_unit : 1ns ;
voltage_unit : 1V ;
current_unit : 1uA ;
capacitive_load_unit(1, pf);
pulling_resistance_unit : 1kohm ;
leakage_power_unit : 1pW ;
nom_process : 1 ;
nom_temperature : 125 ;
nom_voltage : 1.62 ;""".split("\n"): w("  " + l)
for n in (4, 10, 12, 14, 32):
    w(f"  type (bus{n}) {{"); 
    for l in ("base_type : array ;", "data_type : bit ;", f"bit_width : {n} ;", f"bit_from : {n-1} ;", "bit_to : 0 ;", "downto : true ;"): w("    " + l)
    w("  }")
def zero(kind):  # a scalar placeholder table
    return [f"{kind} (scalar) {{", '  values ("0.0") ;', "}"]
def constr():
    L = []
    for t in ("setup_rising", "hold_rising"):
        L += ["timing () {", f"  timing_type : {t} ;", "  related_pin : \"clk\" ;"]
        L += ["  " + x for x in zero("rise_constraint") + zero("fall_constraint")]
        L += ["}"]
    return L
def arc():
    L = ["timing () {", "  timing_type : rising_edge ;", "  related_pin : \"clk\" ;"]
    for k in ("cell_rise", "cell_fall", "rise_transition", "fall_transition"): L += ["  " + x for x in zero(k)]
    return L + ["}"]
def pin(name, d, width=None, clock=False):
    head = f"bus ({name}) {{" if width else f"pin ({name}) {{"
    L = [head]
    if width: L.append(f"  bus_type : bus{width} ;")
    L.append(f"  direction : {d} ;")
    if d == "input": L.append("  capacitance : 0.01 ;")
    if clock: L.append("  clock : true ;")
    elif d == "input": L += ["  " + x for x in constr()]
    else: L += ["  " + x for x in arc()]
    return L + ["}"]
cells = [("garuda_sram_16384x32", 14, True), ("garuda_sram_4096x32", 12, True), ("garuda_rom_1024x32", 10, False)]
for name, aw, ram in cells:
    w(f"  cell ({name}) {{")
    for l in ("area : 0 ;", "dont_touch : true ;", "dont_use : true ;", "is_macro_cell : true ;"): w("    " + l)
    P = pin("clk", "input", clock=True) + pin("ce", "input")
    if ram: P += pin("we", "input") + pin("be", "input", 4)
    P += pin("addr", "input", aw)
    if ram: P += pin("wdata", "input", 32)
    P += pin("rdata", "output", 32)
    for l in P: w("    " + l)
    w("  }")
w("}")
out = sys.argv[1] if len(sys.argv) > 1 else "sim/synth/garuda_sram_macros.lib"
os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
tmp = f"{out}.{os.getpid()}"   # renamed when complete: several Genus runs may start together
with open(tmp, "w") as f:
    f.write(HDR + "\n".join(O) + "\n")
os.replace(tmp, out)
