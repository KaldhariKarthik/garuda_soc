#!/usr/bin/env python3
"""aon_cdc_check.py - structural check of the aon_clk <-> hclk/pclk crossings.

hclk500 B (2026-12-17). aon_clk (and refclk, which clocks the divider's own
flops) is treated as ASYNCHRONOUS to hclk/pclk. This script proves on the
netlist, not by name or by waiver, that every path between the two groups ends
in one of:

  SYNC     the first flop of a synchroniser, fed DIRECTLY by a flop (or by an
           input that a flop drives) of the other group: no gate in between
  QUAL     a multi-bit value held stable by its source and loaded under a
           qualifier that is itself the output of a SYNC chain (RSTREASON)
  RESET    an asynchronous clear (ALOAD) of a release synchroniser

Any other crossing is reported and the script exits 1. Run:
  flow/2_static/cdc/aon_cdc_check.sh      (yosys + slang, then this script)

Netlist: yosys-slang, proc, flatten (no techmap). Async-reset flops are $aldff
(ALOAD = the reset); the pclk gate's latch is a $dlatch on the clock path.
"""
import json
import sys
from collections import deque

GROUP = {"REF": "A", "AON": "A", "HCLK": "B", "PCLK": "B"}

# wrapper inputs: the domain of the flop that drives each one in the chip
PORT_DOMAIN = {
    "wdt_rst_req_i": "HCLK", "ndm_rst_req_i": "HCLK", "hartreset_req_i": "HCLK",
    "psel_i": "PCLK", "penable_i": "PCLK", "pwrite_i": "PCLK",
    "paddr_i": "PCLK", "pwdata_i": "PCLK",
    "ext_rst_n": "ASYNC", "boot_sel_i": "ASYNC", "refclk": "CLOCK",
}

# first flops of the synchronisers (each followed by a second flop; the multi-bit
# ones by a stability stage, see the RTL)
SYNC_FIRST = {
    "u_clk_div.sel_s1": "DIVSEL pclk -> aon (2 flops + stability stage)",
    "u_clk_div.fast_s1": "FAST pclk -> aon (2 flops)",
    "u_reset_ctrl.wdt_s[0]": "watchdog request hclk -> aon (2 flops)",
    "u_reset_ctrl.ndm_s[0]": "ndmreset hclk -> aon (2 flops)",
    "u_reset_ctrl.swr_s[0]": "SWRST request pclk -> aon (2 flops)",
    "u_reset_ctrl.u_apb.sys_req_s[0]": "reset event flag aon -> pclk (2 flops)",
    "u_reset_ctrl.u_apb.act_s1": "DIVACT/FASTACT aon -> pclk (2 flops + stability stage)",
}
# multi-bit loads under a synchronised qualifier: flop -> (allowed sources, qualifier)
QUAL = {
    "u_reset_ctrl.u_apb.reason_q": ({"u_reset_ctrl.cause_q"}, "u_reset_ctrl.u_apb.sys_req_s[1]"),
}
# release synchronisers: asynchronous clear from the other group
RESET_SYNC = {
    "u_reset_ctrl.hrst_q", "u_reset_ctrl.prst_q", "u_reset_ctrl.dm_q",
    "u_reset_ctrl.u_core_rst_sync.sync_q",
    "u_reset_ctrl.core_rst_n",   # = u_core_rst_sync.sync_q[1] (the netlist names the bit by the port)
}
# wrapper outputs captured by flops outside it (the bridge reads prdata_o on pclk);
# their cones must hold no source of the other group
OUTPUT_DOMAIN = {
    "prdata_o": "PCLK", "pready_o": "PCLK", "pslverr_o": "PCLK", "ilock_o": "PCLK",
    "pclk_phase_o": "HCLK",
}
FLOP_TYPES = {"$dff", "$adff", "$aldff", "$dffe", "$adffe", "$aldffe", "$sdff", "$sdffe", "$dffsr"}


def base(name):
    return name.split("[")[0]


def main(path):
    mod = json.load(open(path))["modules"]["aon_cdc_top"]
    cells, nets, ports = mod["cells"], mod["netnames"], mod["ports"]

    # names of each bit: prefer a hierarchical (u_...) name
    bitname = {}
    for n, v in sorted(nets.items(), key=lambda kv: (not kv[0].startswith("u_"), len(kv[0]))):
        if "$" in n:
            continue
        for i, b in enumerate(v["bits"]):
            if isinstance(b, int) and b not in bitname:
                bitname[b] = n if len(v["bits"]) == 1 else f"{n}[{i}]"
    nm = lambda b: bitname.get(b, f"bit{b}")

    driver = {}
    for p, v in ports.items():
        if v["direction"] == "input":
            for i, b in enumerate(v["bits"]):
                driver[b] = ("PORT", p, i)
    for cn, c in cells.items():
        for p, d in c["port_directions"].items():
            if d == "output":
                for i, b in enumerate(c["connections"][p]):
                    if isinstance(b, int):
                        driver[b] = ("CELL", cn, i)

    aon_bits = set()
    for c in cells.values():
        if c["type"] in FLOP_TYPES and any(nm(b) in ("u_clk_div.aon_clk", "aon_clk") for b in c["connections"]["Q"]):
            aon_bits.update(c["connections"]["Q"])

    def clock_domain(b):
        d = driver.get(b)
        if d and d[0] == "PORT" and d[1] == "refclk":
            return "REF"
        if b in aon_bits:
            return "AON"
        n = nm(b)
        leaf = n.split(".")[-1]
        if leaf in ("hclk", "hclk_mux"):
            return "HCLK"
        if leaf in ("pclk", "pclk_g", "gclk_o"):
            return "PCLK"
        return "UNKNOWN(" + n + ")"

    # every flop bit: name, domain
    flop = {}   # Q bit -> (cell, index, domain)
    for cn, c in cells.items():
        if c["type"] in FLOP_TYPES:
            dom = clock_domain(c["connections"]["CLK"][0])
            for i, b in enumerate(c["connections"]["Q"]):
                flop[b] = (cn, i, dom)

    def cone(bits):
        """sources (flop Q bits / port bits) of a set of bits, and whether a gate was crossed"""
        src, gate, seen = set(), False, set()
        todo = deque((b, 0) for b in bits if isinstance(b, int))
        while todo:
            b, depth = todo.popleft()
            if b in seen:
                continue
            seen.add(b)
            d = driver.get(b)
            if d is None:
                continue
            if d[0] == "PORT":
                src.add(("PORT", d[1], d[2], depth))
                continue
            c = cells[d[1]]
            if c["type"] in FLOP_TYPES:
                src.add(("FLOP", b, 0, depth))
                continue
            if c["type"] == "$dlatch":
                src.add(("LATCH", b, 0, depth))
                continue
            gate = True
            for p, dirn in c["port_directions"].items():
                if dirn == "input":
                    for x in c["connections"][p]:
                        if isinstance(x, int):
                            todo.append((x, depth + 1))
        return src, gate

    def src_domain(s):
        if s[0] == "PORT":
            return PORT_DOMAIN.get(s[1], "UNKNOWN")
        if s[0] == "FLOP":
            return flop[s[1]][2]
        return "LATCH"

    def src_name(s):
        return f"{s[1]}[{s[2]}]" if s[0] == "PORT" else nm(s[1])

    rows, bad = [], 0
    for qb, (cn, i, dom) in sorted(flop.items(), key=lambda kv: nm(kv[0])):
        c = cells[cn]
        dname = nm(qb)
        if dom.startswith("UNKNOWN"):
            rows.append(("FAIL", dname, dom, "-", "clock domain not identified"))
            bad += 1
            continue
        g = GROUP[dom]
        # data side: D (and AD, the async load value) of this bit
        dbits = [c["connections"]["D"][i]]
        srcs, _ = cone(dbits)
        cross = [s for s in srcs if GROUP.get(src_domain(s)) and GROUP[src_domain(s)] != g]
        if cross:
            direct = len(srcs) == 1 and next(iter(srcs))[3] == 0
            if dname in SYNC_FIRST or base(dname) in SYNC_FIRST:
                why = SYNC_FIRST.get(dname) or SYNC_FIRST.get(base(dname))
                if direct:
                    rows.append(("SYNC", dname, dom, src_name(cross[0]), why))
                else:
                    rows.append(("FAIL", dname, dom, ", ".join(sorted(src_name(s) for s in srcs)),
                                 "synchroniser input is not a direct flop output"))
                    bad += 1
            elif base(dname) in QUAL:
                allowed, qual = QUAL[base(dname)]
                ok_src = all(base(src_name(s)) in allowed for s in cross)
                has_q = any(src_name(s) == qual for s in srcs)
                if ok_src and has_q:
                    rows.append(("QUAL", dname, dom, ", ".join(sorted({base(src_name(s)) for s in cross})),
                                 f"held for the event, loaded while {qual}"))
                else:
                    rows.append(("FAIL", dname, dom, ", ".join(sorted(src_name(s) for s in cross)),
                                 "qualified load without its qualifier or from another source"))
                    bad += 1
            else:
                rows.append(("FAIL", dname, dom, ", ".join(sorted(src_name(s) for s in cross)),
                             "crossing into a flop that is not a synchroniser"))
                bad += 1
        # asynchronous clear
        if "ALOAD" in c["connections"]:
            asrc, _ = cone(c["connections"]["ALOAD"])
            across = [s for s in asrc if GROUP.get(src_domain(s)) and GROUP[src_domain(s)] != g]
            if across:
                if base(dname) in RESET_SYNC:
                    rows.append(("RESET", dname, dom, ", ".join(sorted(src_name(s) for s in across)),
                                 "asynchronous clear of a release synchroniser"))
                else:
                    rows.append(("FAIL", dname, dom, ", ".join(sorted(src_name(s) for s in across)),
                                 "asynchronous clear from the other group"))
                    bad += 1

    for p, dom in OUTPUT_DOMAIN.items():
        g = GROUP[dom]
        for i, b in enumerate(ports[p]["bits"]):
            srcs, _ = cone([b])
            cross = [s for s in srcs if GROUP.get(src_domain(s)) and GROUP[src_domain(s)] != g]
            if cross:
                rows.append(("FAIL", f"output {p}[{i}]", dom, ", ".join(sorted(src_name(s) for s in cross)),
                             "output read in another domain carries a source of the other group"))
                bad += 1

    print(f"aon_cdc_check: {len(flop)} flop bits; group A = refclk/aon_clk, group B = hclk/pclk")
    print(f"{'class':6} {'destination':40} {'clk':5} {'source':38} note")
    for r in rows:
        print(f"{r[0]:6} {r[1]:40} {r[2]:5} {r[3][:38]:38} {r[4]}")
    n = {k: sum(1 for r in rows if r[0] == k) for k in ("SYNC", "QUAL", "RESET", "FAIL")}
    print(f"aon_cdc_check: SYNC {n['SYNC']}, QUAL {n['QUAL']}, RESET {n['RESET']}, FAIL {n['FAIL']}")
    # every listed synchroniser must exist (a renamed flop must not pass silently)
    names = {nm(b) for b in flop} | {base(nm(b)) for b in flop}
    missing = [s for s in list(SYNC_FIRST) + list(QUAL) + list(RESET_SYNC) if s not in names]
    for s in missing:
        print(f"MISSING {s}: listed but not in the netlist")
    return 1 if bad or missing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
