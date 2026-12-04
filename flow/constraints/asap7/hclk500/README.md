# hclk500: experiment constraints (not the chip)

The four DIVSEL SDCs generated with `refclk` at 1000 ps, so hclk is 500 MHz at DIV2:

    GEN_REFCLK_PS=1000 GEN_OUTDIR=flow/constraints/asap7/hclk500 python3 flow/constraints/asap7/gen_modes.py

The chip's reference is 500 MHz (ADR-0001), so these files describe no real operating point. They
exist for run pnr_r12, which implements the unchanged RTL against a 2 ns hclk to measure how far
the layout gets and which paths fail (Docs/logs/pd/PD_LOG_2026-12-03.md). Select them with
`PD_SDC_DIR=$PWD/flow/constraints/asap7/hclk500`. Margins are the same as in the parent folder.
