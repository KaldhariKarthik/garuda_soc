# H4. Coding standards

## RTL fixes
- Verilog-2001 house style of the block being changed; no new language features in RTL.
- Every fix carries `// ERRATUM <ID>: <one line>` at the changed lines (checked by `bugs check`).
- New debug or verification-only ports sit under a define (e.g. `GARUDA_RVFI`) and
  must not change the netlist when the define is off.

## Verification code
- SystemVerilog. C++ only for the Spike glue in `tools/cosim/`; Python/bash only
  for flow glue (runners, generators, report scripts).
- Plain SV with UVM-shaped layering (agent, driver, monitor, scoreboard, coverage,
  config object); no UVM library, so it runs on Verilator and Xcelium alike.
- No pasted copies of the DUT inside a testbench: benches compile the real RTL.
- Every `randomize()` result is checked; a failed randomize is an error.
- A bench prints exactly one verdict line and decides it by control flow, never by
  an earlier `$finish` (H2).
- Seeds come from the runner (`+verilator+seed+N`, `+SEED=N`); nothing is seeded by wall-clock time.

## Assertions
- **Standard SVA, for JasperGold and Xcelium (D-45, Karthik, 2026-12-24).** `|->`, `|=>`,
  `##n` / `##[m:n]`, `throughout`, `intersect`, sequences and local variables are all
  allowed; write the property the way it reads clearest. Every property is proven in
  JasperGold (or, where it is a simulation-only check, runs live under Xcelium).
- The old free-tool rule is retired. From 2026-10-12 to 2026-12-24 every property had to be
  read by SBY (yosys-slang) and Verilator 5.052 as well, which forced `!(A) || (B)` for
  `A |-> B`, helper flops instead of `##n`, and wire work-arounds such as TOOL-24 (an
  indexed value put in a wire before `$past`). That was track A's free-tools-only period.
  Properties already written that way stay as they are: they mean the same thing and are
  proven. One is rewritten only where plain SVA reads clearer, and each rewrite is re-proven
  in JasperGold.
- The open-tool suites (SBY, Verilator) remain as extra regression for what they can read.
  A property they cannot read is kept out of their runs (`ifdef`), never weakened to fit.
- Every important assert has a `cover` on its antecedent, so a property that never
  triggers is visible (VACUOUS is a finding, H6).
- `disable iff` must not be relied on asynchronously (Verilator deviation, H2).
- Properties live in `rtl/<blk>/<blk>_sva.sv` (bound) or `tb/<blk>/formal/`; each names its vPlan row.
