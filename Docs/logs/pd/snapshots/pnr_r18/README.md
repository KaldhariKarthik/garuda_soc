# pnr_r18 snapshots (ASAP7, hclk 500 MHz run of record, 2027-01-01)

Layout pictures of run pnr_r18, stage by stage: the merged code (hclk500 + main) closed at hclk 500 MHz,
15 scenes clean at route, DRC 0, antenna 0. EXPLORATORY: ASAP7 with mock memories.
Stage pictures: `make pd_stage_shots V=pnr_r18`. GDS renders: `make pd_shot V=pnr_r18 [PD_VIEW=30,40]`.
The ORFS pictures come from `~/tools/garuda_pd/reports/asap7/garuda/pnr_r18/`. Results:
`Docs/logs/hclk500/HCLK500_LOG_2026-12-15.md` §5.28. The 250 MHz run of record has its own set: `../pnr_r10/`.

| File | Stage | What it shows |
|---|---|---|
| `01_floorplan.png` | Floorplan | Six memory macros along the bottom, standard-cell rows, power-grid straps; die 320 x 300 µm (same floorplan as pnr_r10) |
| `02_placement.png` | Placement | Standard cells placed above the memories; no wires |
| `03_cts_all_clocks.png` | CTS | Every clock net and clock buffer (refclk, hclk, pclk, aon_clk, tck) |
| `04_cts_hclk_tree_layout.png` | CTS | The hclk tree drawn on the die |
| `05_cts_hclk_tree_diagram.png` | CTS | Arrival time per hclk sink: most at 400 to 500 ps, the core behind the clock gate at 690 to 750 ps |
| `06_global_route_demand.png` | Global route | Estimated routing demand; the memories are blockages |
| `07_detailed_route.png` | Detailed route | Every routed signal net |
| `08_final_congestion.png` | After route | Routing congestion |
| `09_resizer_buffers.png` | After route | Cells the repairs inserted (35,404 timing-repair buffers: CTS repair, multi-mode hold repair, hold ECO) |
| `10_worst_path.png` | After route | Worst setup path of the ORFS report (primary scenario DIV2, +70.45 ps); launch cyan, capture green, data red |
| `11_ir_drop.png` | After route | Power-grid IR drop, default activity (optimistic: mock memories) |
| `12_gds_all_layers.png` | GDS | KLayout render, every layer |
| `13_gds_M3_M7.png` | GDS | KLayout render, GDS layers 30 to 40 (M3 to M7) |
| `14_cts_aon_clk_tree_diagram.png` | CTS | Arrival time per aon_clk sink |
| `15_cts_pclk_tree_diagram.png` | CTS | Arrival time per pclk sink (pclk from the clock gate on hclk, change A) |

Routed STA, 15 scenes (setup WNS / hold WNS, ps): WC div1 +52.98 / +46.50, div2..16 +217.67 / +46.50;
TC +419.18 / +26.04; BC +530.05 / +14.81. TNS 0 and 0 violating endpoints in all. hclk fmax 519.1 MHz (ORFS, DIV2).
