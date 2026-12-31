# GARUDA SoC — architecture decision record

**Decisions that resolve a contradiction between two documents, or that close an
open item a specification left for the architecture owner.**

This file exists because the bug registers (`Docs/bugs/`) are the record of defects *found*, and
a defect that spans two released documents needs a recorded *ruling* as well as an
entry. One decision per section. Never renumber — other files reference these by ID.

Related: `Docs/bugs/track_a.md` and `Docs/bugs/track_b.md` (defect registers; `Docs/bugs/archive/BUGS_HISTORY.md` is the old register), `Docs/logs/rtl/SOC_RTL_LOG.md` (interconnect and
SoC reasoning), `Design_Docs/` (the specifications themselves).

Last updated 2026-10-14. D-1 to D-3 refer to the Rev 2.0/3.0 documents, now in
`Design_Docs/archive/`. D-4 made the Rev 4.0 set normative.

---

## D-1 — CPU/DMA access to the Data SRAM is serialised at the interconnect

**Decided 2026-09-16 · Raised by** `GARUDA-MEM-SPEC-001` Rev 2.0 §7.3 (FLAGGED, cross-block)

### The contradiction

The TRM and the DMA specification both state that CPU and DMA accesses to
*different* Data SRAM banks proceed in parallel, with only a same-bank collision
costing a cycle. Under the frozen Block 6 architecture that is not achievable.
The AHB-Lite interconnect grants exactly one master at a time and presents a
single transaction to slave S2 through one shared address/control bundle. The
Data SRAM sees one transaction per cycle and has no signal identifying which
master issued it. Accesses to different banks are serialised exactly as
same-bank accesses are.

### Decision

**Keep the frozen Block 6 topology. The architecture remains serialised at the
interconnect. Do NOT add a second Data SRAM slave port.**

Banking stays, and stays justified — it buys lower access energy and a shorter
array read, which is what keeps the array inside the 5 ns cycle. It does not buy
CPU/DMA concurrency, and the documents must stop implying that it does. The
functional bank map (DMA buffers in Bank 0, EKF in Bank 1, FreeRTOS in Bank 3)
is retained as a locality and ownership convention enforced by the linker script.

Genuine concurrency would require a second slave port on the Data SRAM fed by a
dedicated DMA path bypassing the shared bundle, with the bank arbiter living in
the memory. That changes both Block 4's interface and Block 6's topology. It is
explicitly rejected for this tapeout.

### Actions taken

| Document | Status |
|---|---|
| `GARUDA-MEM-SPEC-001` Rev 2.0 | Already correct — it follows Block 6 and deleted its own draft bank arbiter. No change. |
| `GARUDA-DMA-SPEC-001` Rev 2.0 (`.docx`) | **Patched**, three passages (below). |
| TRM (`GARUDA - Team AeroSoC`) | **Erratum recorded below — not yet applied.** See the note on the TRM source. |

**DMA specification — three passages corrected in the `.docx`:**

- **§8.5 DMA-CPU bus sharing** — the claim that different-bank accesses proceed
  in parallel, and the "less than 5% of cycles" figure that depended on it,
  replaced with the serialisation rule and the one-beat bound on the CPU's cost
  of losing an arbitration turn.
- **§14 verification plan** — the system-contention stimulus read "CPU and DMA
  access same DSRAM bank simultaneously", describing a condition that cannot
  occur. Now "CPU and DMA both request the Data SRAM in the same cycle (any bank
  combination)". The expected result was already correct and is unchanged: the
  CPU stalls one beat, the DMA completes, no corruption.
- **§17 integration table** — "Bank arbiter resolves DMA-CPU conflicts" was
  pointing at hardware that does not exist. Now attributes the resolution to the
  Block 6 arbiter and states the Data SRAM has no bank arbiter.

> Note on the cross-reference: the Memory spec cites this as "DMA §16". The
> claim is actually in **§8.5**, with the two consequential restatements in §14
> and §17. §16 is Design Decisions and contains no bank-parallelism wording.

### TRM erratum — RESOLVED by supersession (2026-10-14)

The Rev 3.0 TRM below is archived (`Design_Docs/archive/GARUDA - Team AeroSoC.docx`/`.pdf`).
Its replacement, `Design_Docs/GARUDA-TRM-001.md` (Rev 4.0), makes none of the three claims.
The text that follows is kept as the record of what was wrong.

The TRM body could not be edited in this repository. `Design_Docs/archive/GARUDA - Team
AeroSoC.docx` contains only the cover page and table of contents; the body exists
only in the exported `.pdf`. Whoever holds the editable source must apply these
three corrections:

| Location | Current text | Should read |
|---|---|---|
| §III.II AHB-Lite Bus | "When CPU and DMA target the same SRAM bank, DMA wins, CPU stalls one cycle. **Different banks -- zero stall.**" | Delete the final sentence. The interconnect serialises masters before either reaches the memory, so bank index has no bearing on stall behaviour. The DMA wins arbitration and the CPU stalls one beat, whatever banks are involved. |
| §VIII.III Data SRAM | "**Banking allows DMA and CPU to access different banks simultaneously with zero stall.**" | Replace: banking reduces access energy and shortens the array read; it does not permit concurrent CPU/DMA access, because the Block 6 interconnect grants one master at a time. |
| §III.III APB Bus | "Peripheral access cost from CPU: **~3-4 cycles** including bridge CDC latency." | Replace with the figure from D-3 below: ≈6 pclk = 12 hclk ≈ 60 ns, plus one pclk per peripheral wait-state. |

Until that is done the PDF remains the one document in the project still
asserting the rejected model. Nothing depends on it in RTL, but it is the
document most likely to be read by someone new.

---

## D-2 — Reset-cause reporting is out of scope for the first tapeout

**Decided 2026-09-16 · Raised by** `GARUDA-CRG-SPEC-001` Rev 2.0 §8.5

The clock/reset specification scoped reset-cause reporting out, conditionally:
"unless the system architect states otherwise before RTL". This is that
statement, and it confirms the scope as written.

**Decision: no firmware-visible reset-cause reporting in Rev 2.0. Block 23
contains no status register. Proceed with the RTL at the current scope.**

The consequence is accepted and should be stated plainly rather than discovered
later: after a reset, firmware cannot distinguish a watchdog reset from a
power-on reset. A watchdog reset in flight is a genuinely different event from a
cold boot and a later revision may well want to log it or enter a degraded mode.

It is deferred because implementing it is not a wording change. A reset-cause
register must survive the reset it records, which needs either a separate
always-on reset domain or a flop set by `wdt_reset_i` and cleared only by
`por_n_i` — and it raises the unanswered question of whether GARUDA has an
always-on domain at all. Building speculative infrastructure for an undecided
requirement is the wrong thing to put in a block this small. If the distinction
is later required it becomes its own design addition with its own reset-domain
specification.

---

## D-3 — Bridge §9.1 is the authoritative peripheral-access latency

**Decided 2026-09-16 · Closes** `AHB-5` in `Docs/bugs/archive/BUGS_HISTORY.md`

`GARUDA-BRG-SPEC-001` Rev 2.0 §9.1 is the single authoritative figure for the
cost of a peripheral access, superseding the TRM's loose "~3-4 cycles":

> **≈6 pclk = 12 hclk ≈ 60 ns** with no wait-states, plus one pclk (2 hclk) per
> PREADY wait-state the addressed peripheral inserts.

This agrees with the 12–13 hclk measured against `tb/ahb/ahb2apb_bridge_model.v`,
which is what raised AHB-5 in the first place. Units are the trap here and the
spec says so explicitly: a pclk cycle is 10 ns and an hclk cycle is 5 ns, so
6 pclk is 12 core cycles, not 3.

**No other block may re-count this latency.** The DMA spec's "config-write
latency ≈ 6 pclk" and its "~5–7 hclk per beat" for a peripheral-mapped source
both describe this same crossing, which is owned by the bridge.

Write posting was considered as the alternative fix and is rejected (BRG §13.3):
it would let a store retire before the APB access completed, which breaks the
in-order two-cycle-ERROR reporting the DMA beat engine depends on to cancel a
pipelined write. The latency is correct as measured; it was the documented
number that was wrong.

---

## D-4 — Rev 4.0 (`GARUDA-SYS-001`, `garuda_system.yaml`) supersedes the Rev 2.0 block specs

**Decided 2026-09-19 · Owner:** Karthik (architecture sign-off)

The RTL landed on 2026-09-16 (D-1..D-3 above, Blocks 3/4/5/6/8/16/22/23) was
written to the Rev 2.0 documents: 200/100 MHz, an asynchronous bridge crossing,
three AHB masters, CLIC at APB window 9, timers at window 8. The Rev 4.0 set
(`Design_Docs/GARUDA-*-SPEC-001.md`, `GARUDA-TRM-001.md`, `GARUDA-ADR-001.md`,
`garuda_system.yaml`, all dated 2026-09-18) is now normative. The RTL is
migrated to it; block numbers in RTL comments follow the yaml (CLIC = 10,
timers = 11, clk_div = 21, reset_ctrl = 22).

Where the Rev 4.0 documents contradict each other, the rulings D-5..D-13 below
apply. The general rule is the yaml's own: **the yaml wins over prose**, except
where the yaml is itself inconsistent with a later ADR, in which case the
ruling says which way and why. Cross-block numbers reach the RTL and firmware
only through `tools/garuda_gen.py` → `rtl/include/garuda_map.vh` /
`sw/common/garuda_map.h`.

D-2 (reset cause out of scope) is **superseded**: Rev 4.0 specifies
`RSTREASON` (CLKRST §6.1) and it is implemented.

## D-5 — pclk exists; APB register interfaces are on pclk; no synchronisers

ADR-0002's title ("There is no pclk") and ADR R1 ("delete pclk") contradict the
yaml (`clocks.pclk.exists: true`, "ADR-0002 rev 2"), the TRM (§2, R1 as
restated in §9.2), CLKRST, AHB2APB, CLIC §9 and DMA §9.
**Ruling:** pclk = hclk ÷ 2 (125 MHz) from a toggle flop, edges a strict subset
of hclk edges. The APB bus and every block's APB register interface run on
pclk; block cores run on hclk. Values cross pclk→hclk on shared edges with no
synchroniser (not a CDC). The DMA's three `dma_cdc_*` modules are deleted. The
yaml keys `apb.clock: hclk` and `dma.cdc: none` are read as "no CDC", not as
"no pclk".

## D-6 — APB window addresses are normative; unmapped = 0x0 and 0xC–0xF

The yaml numbers windows 1–11 and the TRM/AHB2APB 0–10 in places, but every
document agrees on the base addresses. **Ruling:** window n is
`0x4000_0000 + 0x1000·n`; PSEL bit n = `haddr[15:12]`. The AHB2APB [N-7.19] /
`a_unmapped` / `t_apb_unmapped` set "0xB–0xF" is an erratum — 0xB is the
timers window. Unmapped windows are 0x0 and 0xC–0xF. Windows with no RTL yet
(the deferred peripherals 1–4, 6–8) are masked and fault with the two-cycle
ERROR until their IP lands. Aliasing across the 256 MiB region is by design
(yaml: decode on `HADDR[31:28]` plus in-region offset).

## D-7 — Master reachability: decode is the only gate

The yaml `master_reachability` omits Boot ROM for the DMA; DMA R-9 /
`a_no_isram` also forbids ISRAM. ADR-0005 forbids structural restrictions.
**Ruling:** ADR-0005 + yaml for the fabric: no master is structurally blocked
by the interconnect. The DMA's own R-9 restriction is enforced inside the DMA
(see D-16).

## D-8 — Reset reason register layout and domain

yaml (`por_n`=0, `ext`=1, `wdt`=2, `ndm`=3, reset only by POR) vs CLKRST §6.1
(`EXT`=0, `WDT`=1, `NDM`=2, `SW`=3, `BOOTFAIL`=4) vs ADR-0019 (no POR).
**Ruling:** CLKRST §6.1 layout. With no POR cell, `ext_rst_n` is the only
source that clears the register, and it sets `EXT`; every internal source sets
its own bit and leaves the others. W1C.

## D-9 — Every reset source is stretched; the DM and TAP sit outside ndmreset

ADR-0003 says "roughly 10 µs"; CLKRST/TRM say 1024 refclk cycles (≈2.05 µs).
DEBUG [N-7.14] lets `ndmreset` bypass the stretch; CLKRST [N-7.7] stretches
everything. **Ruling:** 1024 refclk cycles for every source including
`ndmreset` — one mechanism, no special case. `reset_ctrl` provides a separate
`dm_rst_n_o` (external and watchdog only) so the Debug Module survives the
`ndmreset` it issues.

## D-10 — Pin list: ADR-0020 supersedes ADR-0013

28 signal pins, `gpio0..1`, no SPI slave, 2 spare. DEBUG R-1's citation of
ADR-0013 is stale.

## D-11 — Boot image header: MEM §8.1 (32 bytes, two CRCs) is normative

The yaml `boot.sequence` 16-byte, single-CRC description is stale.

## D-12 — DSU instruction set: the RTL is normative

yaml `instructions: 9` vs DSU §7.1 (11). Per the project rule "when the RTL and
the document disagree, the RTL wins" for the frozen DSU boundary; the documents
are corrected to the decoder in `rtl/dsu/dsu_decoder.v`.

## D-13 — Documentation-only stale figures

ADR-0002/0004 "100 MHz", CORE [N-7.30] "4 ms loop", DMA [N-7.12] "125 million
beats", TRM "8 peripherals" are stale text with no RTL consequence.

---

## D-14 — Stretch counter clock, BOOTFAIL set path

**Decided 2026-09-19 · Raised by** CLKRST §7.2 [N-7.8] vs CLKRST R-10 / ADR-0018 / PHYS [N-5.6]

CLKRST puts the 1024-cycle stretch counter and `RSTREASON` on `refclk`, while
R-10 / ADR-0018 confine the 500 MHz net to the single pad-adjacent divider
flop, and PHYS declares `refclk` and `hclk` logically exclusive. Both cannot
hold. **Ruling:** the stretch counter, request capture and `RSTREASON` are
clocked by `aon_clk` — the output of the pad-adjacent ÷2 toggle flop (250 MHz),
which is reset only by the raw pin, runs through every reset, and does not
change with `DIVSEL`. 1024 `aon_clk` cycles = 2048 refclk cycles, which meets
R-5 (≥1024 reference cycles). The 500 MHz net reaches one flop, as R-10
requires. The SDC gets `aon_clk` as a generated clock (÷2 of `refclk`), with
`hclk`/`pclk` generated from it.

`RSTREASON` is W1C, so the bootloader cannot set `BOOTFAIL` through it.
**Ruling:** `RSTCTL[4]` (`SETBOOTFAIL`, write-1, self-clearing) sets it. This
uses a bit CLKRST §6.2 marks reserved.

---

## D-15 — Core CLIC surface: one trap vector, mintstatus address, misa

**Decided 2026-09-19 · Raised by** CORE-SPEC Rev 3.0 §6.1 / §15 T-5 vs the ratified CLIC

- `mtvec.MODE` reads 3 (CLIC). Exceptions **and** interrupts vector to
  `{mtvec[31:2], 2'b00}` — CORE erratum T-5's 4-byte alignment, applied to both
  so there is one rule. SHV and `mtvt` are removed (the Rev 4.0 CLIC has no
  per-source vectoring); the handler reads `mcause[4:0]`.
- `mintstatus` is at 0x346 as CORE §6.1 states; the ratified CLIC address
  0xFB1 is kept as a read-only alias so standard tooling still works.
- `misa` = 0x4000_1100 exactly as specified (the X bit is not set).
- `mie` implements MTIE only; `mip` shows MTIP only; `mnxti` reads 0.

## D-16 — DMA: R-9 enforced by the DMA itself; `dma_ack` width

**Decided 2026-09-19 · Raised by** DMA-SPEC R-9 / [N-7.20] vs ADR-0005 (and D-7)

- ADR-0005 forbids *structural* reachability restrictions in the fabric; DMA
  R-9 requires that the DMA never touch ISRAM or Boot ROM. Both hold: the
  interconnect stays universal, and the DMA engine checks its own SAR/DAR and
  refuses an ISRAM/Boot ROM address with ERROR/ERRPHASE and no bus transfer.
  D-7's first sentence stands for the fabric; this refines it for the DMA.
- `dma_ack` is held for 2 hclk cycles (one pclk period, parameter
  `ACK_CYCLES`) instead of one: a pclk-domain peripheral is guaranteed exactly
  one pclk edge on which to see it. A single-hclk pulse could fall between
  pclk edges and be missed.

## D-17 — Watchdog early warning is held, not a one-cycle level

**Decided 2026-09-19 · Raised by** TIMERS [N-6.6]/[N-6.8]

The spec asserts the warning only while `WDTVAL == WDTWARN` — one hclk cycle.
A level-triggered CLIC source that short is lost if the core is not taking
interrupts in that exact cycle (MIE briefly clear, another handler at a higher
level). **Ruling:** `warn = EN & WARNEN & (WDTVAL <= WDTWARN)`, held until a
kick (which reloads the counter above the threshold) or until firmware clears
`WARNEN`. The handler's contract is unchanged: record diagnostics, then either
kick or clear `WARNEN`.

## D-18 — Debug implementation details

**Decided 2026-09-19 · Raised by** DEBUG-SPEC §5, §6.8, §9

- The DM registers, including `dmactive`, are in hclk on `dm_rst_n`
  (external, watchdog, SWRST — not `ndmreset`, not `hartreset`), which meets
  R-8's intent: a debug-initiated reset never ends the session.
- The TAP additionally takes a power-on reset from the `ext_rst_n` pin. There
  is no TRST, and IEEE 1149.1 needs a defined TAP state at power-up; the
  5×TMS-high reset still works at any time.
- The core exposes one sticky DSU overflow flag (the three MAC flags are ORed
  inside the DSU); `dsuovf` reports it in bit 0.
- `dmi_cdc` re-arms after an hclk-only reset by adopting the tck-side request
  toggle, so a watchdog reset during a session cannot replay the last DMI
  request (possibly an `ndmreset` write).

---

## D-19 — How firmware reads `boot_sel`

**Decided 2026-09-19 · Raised by** MEM-SPEC §8.2 step 2 ("Sample boot_sel") — no
register is specified anywhere in the Rev 4.0 set.
**Ruling:** the pin is two-flop synchronised in `reset_ctrl` and read at
`CLKSTAT[8]` (`0x4000_9008`), next to the other boot/reset status the
bootloader already reads.

## D-20 — JTAG recovery hand-over: the DSRAM mailbox

**Decided 2026-09-19 · Raised by** MEM §8.2 step 12 / DEBUG [N-7.8], [N-7.18]

With `boot_sel = 1` the ROM "spins with ISRAM unlocked", and the debugger
"releases hartreset to start" the loaded image — but releasing `hartreset`
restarts the core at the reset vector ([N-7.9]), the ROM samples `boot_sel`
again and spins again. Nothing in the documents hands control to the image.
**Ruling:** the recovery loop polls a mailbox in the last 16 bytes of DSRAM
(`0x2000_FFF0`): word 0 = `0x4A54_4147` ("JTAG"), word 1 = entry. On a match
the ROM clears word 0 and jumps. The debugger's flow is: halt, load ISRAM over
SBA, write entry then magic, resume. Words 2/3 receive `mcause`/`mepc` if the
ROM itself traps, so a boot fault is readable over JTAG. The ROM stack sits
just below the mailbox (`0x2000_FF00`). Firmware must not use the top 256
bytes of DSRAM before its own init. Proven end to end by `make test_chip_jtag`.

---

## D-21 — The peripheral contract: held interrupts, and DMA requests that drop

**Decided 2026-09-22 · Raised by** adapting third-party IP to GARUDA's fabric

Every peripheral window presents the same front end, `rtl/common/garuda_apb_shim.v`,
whatever the IP behind it does natively. Four rules, implemented once:

1. **PREADY is driven high, always.** The bridge abandons a transfer after 16
   pclk (AHB2APB [N-7.15]), so an IP that stalls the bus while a wire
   transaction completes would turn a register access into a bus fault. All four
   vendored IPs tie PREADY high; a simulation assertion in the shim fires if a
   re-vendor ever changes that.
2. **Interrupts are captured sticky.** Upstream sources are a mix of pulses
   (SPI `events_o`), read-to-clear levels (GPIO) and state bits (16550 IIR). The
   shim captures each into `IRQSTAT`, so the line the CLIC sees is a held level
   cleared only by firmware — the D-17 rule applied uniformly. A source still
   asserted cannot be cleared by W1C (set beats clear), so an interrupt cannot be
   lost in the act of acknowledging it.
3. **DMA requests must drop after every beat.** `rtl/dma/dma_chan.v` takes
   exactly one beat per request assertion: its `taken_q` sets on `beat_done` and
   clears only when `req_i` drops. A FIFO-level request that stays high would
   therefore move one beat and then stall the channel **silently**. The shim
   drops `dma_req` on `dma_ack` and holds it off for one pclk.
   `tb/common/dma_req_checker.sv` enforces this and is bound in every block TB.
4. **Peripheral DMA beats are word-sized.** The bridge is word-only, so a DMA
   beat to an APB address must be a word. UART and I²C therefore expose their
   byte data register as one byte in bits [7:0] of a word; SPI keeps native
   32-bit words.

Common register tail in every window: `0xFE0 IRQSTAT` (W1C), `0xFE4 IRQEN`,
`0xFE8 DMACTL`, `0xFEC ID`. (D-39: DMACTL reads 0 in PWM and GPIO, which have
no DMA channel.)

## D-22 — Third-party RTL is vendored, never edited

**Decided 2026-09-22 · Raised by** sourcing the seven peripherals

The sourced peripheral IP never arrived, so the five peripheral functions are
adapted from open-source IP: PULP (`apb_spi_master` + `axi_spi_master`,
`apb_uart_sv`, `apb_gpio`, Solderpad 0.51) and the OpenCores I²C master
(Richard Herveille, notice-preserving licence). PWM is written in-house — the
only PULP option is the much larger `apb_adv_timer`, and an ESC output's
safe-idle requirement is cheaper to prove on a counter-compare.

**PULP's `apb_i2c.sv` register front end is deliberately not vendored**: it
carries no licence header and its repository has no LICENSE file. Only the
OpenCores bit/byte controllers underneath it are taken, and our own register
layer sits on top. Provenance a tapeout can stand behind matters more than the
~200 lines saved.

Policy: upstream files live under `rtl/third_party/` and are **never edited** —
every delta belongs in the GARUDA wrapper. An unavoidable change goes in
`<ip>/patches/*.patch` with a `Docs/bugs/archive/BUGS_HISTORY.md` entry; an empty `patches/` is the
preferred state, but **not at the cost of a requirement** — see D-24, which
governs when to reach for it and what it costs. `rtl/third_party/MANIFEST.yaml` records url, commit and licence;
`HASHES.txt` records what was vendored; `tools/vendor_sync.py --check` fails if
anything drifts. Each IP compiles into its own Xcelium library (`-makelib`),
because PULP's generic module names (`clk_div`, FIFOs, clock gates) collide with
GARUDA's own. Licences are reproduced in `Docs/THIRD_PARTY_NOTICES.md` and ship
with the design.

---

## D-23 — Adapted IP is integrated against its source, not its port names

**Decided 2026-09-22 · Raised by** the first vendored block, SPI master

Bringing up `apb_spi_master` cost an afternoon to a two-character mistake. The
wrapper connected MISO to `spi_sdi0`, which is what the name suggests for a
single-bit SPI master. The upstream lanes are **quad-SPI pads**, and single-bit
mode uses a different lane in each direction: `spi_master_tx` drives IO0
(`sdo0` → MOSI) and `spi_master_rx` shifts in IO1 —
`data_int_next = {data_int[30:0], sdi1}` — because that is where MISO sits on a
quad-capable flash.

The failure mode is the reason this is a ruling. Nothing complained. The
transfer ran, the chip select and SCLK were perfect, the flash model decoded
the command and the address and returned the right bytes, the RX FIFO reported
a word — and every word read back as zero. On a board this looks like a dead
flash, and the scope agrees with you.

**Rule: for every vendored module, the integration is written from the RTL that
*uses* a port, not from the port's name or the datasheet.** In practice, for
each wrapper: find the assignment or shift expression each connected signal
actually reaches, and put the line of upstream that decides it in a comment next
to the connection. `garuda_spim_top.v` and [N-7.6] are the worked example.

Corollary for verification: a block TB must move **real data end to end through
the pins**, not just prove the registers read back. `tb_spim` passed eleven
contract checks — PREADY, PSLVERR, IRQ, DMA hold-off, chip-select exclusivity,
SCLK rate — with MISO connected to the wrong pin. Only `t_spim_flash_read`,
which compares bytes against a flash model that was programmed with a known
pattern, caught it.

---

## D-24 — A stated requirement outranks an untouched vendored file

**Decided 2026-09-23 · Raised by** UART parity/framing reporting (ERR-U2) ·
**Owner's call (Karthik), overruling the recommendation on this page's author**

D-22 says vendored RTL is never edited and every delta lives in a wrapper, with
`patches/` as an escape hatch whose goal state is empty. Faced with the first
real test of that — the vendored UART cannot report parity or framing errors,
two independent upstream defects — the proposal was to accept the gap, record
R-7 as not met, and rely on the checksums that MAVLink, UBX and the console
already carry.

**That was the wrong trade and it was rejected.** Two reasons, and both
generalise:

1. **"Empty `patches/`" is a preference; R-7 is a requirement.** D-22 provided
   the mechanism precisely for the unavoidable case, and this is unavoidable in
   the strict sense: the wrapper sees only the APB side and the raw `rx` pin, so
   detecting a parity error there would mean reimplementing the receiver. When
   the wrapper genuinely cannot do it, the escape hatch is the intended path,
   not a failure of discipline.
2. **A protocol checksum is not an error report.** It tells firmware to drop a
   packet; it does not say why. Error counters are how a flaky connector, EMI,
   or a baud mismatch get told apart on a GNSS or telemetry link in the field.
   Trading that away rests on an assumption about what firmware will always do,
   and that is not hardware's assumption to make.

**Rule: when a written requirement can only be met inside vendored RTL, patch
it — and pay the full price of doing so properly.** The price is not the diff.
It is:

- the pristine file snapshotted under `<ip>/patches/orig/`, so the delta stays
  auditable offline and forever;
- a patch file that states the defect, the fix, and *why the wrapper could not
  do it*;
- `tools/vendor_sync.py --check` extended to verify that the working files are
  still exactly `orig/` + the recorded patch, so an unrecorded edit fails CI —
  the mechanism existed only as a comment before this;
- a `Docs/bugs/archive/BUGS_HISTORY.md` entry and a `THIRD_PARTY_NOTICES.md` modification notice,
  which Solderpad 0.51 requires of a modified file, plus a marker on every
  changed line;
- **tests for what the patch changes, not just for what it fixes.** Moving the
  UART's FIFO push changed when the receiver returns to `IDLE` relative to the
  next start bit, and `s_rx_fall` is true for exactly one clock. That is a
  behaviour no upstream user has ever exercised, because no upstream user has
  this patch. `t_uart_b2b` — sixteen frames with no inter-frame gap — exists for
  that reason and for no other.

The last point is the one that makes this affordable. Patching third-party RTL
is acceptable *because* we can state exactly what we changed and show it works;
it would not be acceptable on the strength of the diff looking small.

---

## D-25 — PWM is written, not adapted; I²C's register layer likewise

**Decided 2026-09-23 · Raised by** completing the seven peripherals

D-22 makes adaptation the default. Two blocks are exceptions, for two different
reasons, and both are worth stating so the next engineer does not "fix" them by
replacing them with something off the shelf.

**PWM is in-house because of the verification cost, not the design cost.** The
only PULP option is `apb_adv_timer`: four timers with four channels each, an
event unit and a capture/trigger matrix. Adapting it is a day. *Proving* that
no reachable combination of its mode, trigger and channel registers can glitch
an output is not, and the thing on the other end of these four wires is a
propeller. `garuda_pwm_core.v` is one counter and four comparators, so the
argument is exhaustive: the output is high only when the global enable, the
channel enable and the comparator all say so, and every other combination is
low by construction. That is a page of reasoning instead of a campaign.

**I²C's register layer is in-house because of provenance.** PULP's `apb_i2c.sv`
carries no licence header and its repository has no LICENSE file. The bit and
byte controllers underneath it are Richard Herveille's OpenCores code with a
proper notice, so those are vendored and the ~200-line register file above them
is ours. Two hundred lines is a cheap price for being able to state where every
line in the chip came from.

**The rule this leaves:** adapt by default; write it yourself when the
verification argument is the deliverable, or when the provenance cannot be
stated. Do not write it yourself merely because the upstream code is unfamiliar
or unattractive — that is how a schedule disappears.

---

## D-26 — Physical design: ASAP7 is exploratory, TSMC 28 nm is the target

**Decided 2026-10-13 (owner) · Raised by** B2, no 28 nm library available

The open-source flow (OpenROAD-flow-scripts `3451ca1`) is exercised on ASAP7, a predictive 7 nm
teaching PDK, to prove constraints, clocking, macro handling and RTL hooks end to end. **No
timing, area or power figure from ASAP7 is carried to 28 nm**, and no ASAP7 result is a
timing-closure claim. DFT/scan scope is pending the mentors and is not designed for; it affects
the ICG `test_en_i` (tied 0), clk_div's raw reset and reset_ctrl's flop-driven async sets.

## D-27 — Timing scenarios and provisional constraints

**Decided 2026-10-13 (owner) · Raised by** B2 SDC review

Four scenarios, one per DIVSEL (÷2 primary, ÷4/÷8/÷16), from one generator
(`flow/constraints/asap7/gen_modes.py`; target draft `flow/constraints/garuda.sdc`).
aon_clk/hclk/pclk are one synchronous family: no clock groups among them. Exceptions name
specific paths only: ext_rst_n → its async reset/set pins; each async input → its first
synchroniser; tck↔core bounded at one hclk period (not grouped). **Provisional, labelled:**
derived-clock setup uncertainty 150 ps (refclk's PHYS 5.2 value reused); I/O budgets 30 % of the
relevant clock period (SPI flash/IMU parts unknown).

## D-28 — RTL hooks for physical design (P1, P2, P3)

**Decided 2026-10-13 (owner) · Raised by** BUGS PD-2, PD-3, PD-4

Applied exactly as reviewed (diffs in `flow/pd/proposals/`): P1 `core_clk_gate` library-ICG
branch, P2 `garuda_chip_core` + pin-level `garuda_chip_top` wrapper, P3 named memory macros in
`sram_wrapper`. Each is behind a define or keeps the existing top interface, so **simulation
behaviour is unchanged**. Chip-level simulation of P2 at the lab (`make test_chip`) is still
required.

## D-29 — Exploratory memory models and die

**Decided 2026-10-13 (owner) · Raised by** BUGS PD-4, ASAP7 has no matching fake RAM

Memories are ORFS mock blocks (`flow/pd/asap7/mock/`): 4 rows, address XOR-folded, byte writes,
read-registered; forced to 133.488 × 166.6 (ISRAM), 33.372 × 166.6 (DSRAM ×4), 16.686 × 83.3 µm
(BROM), from 0.0424 µm²/bit (ASAP7 `fakeram7_2048x39`). Die 320 × 300 µm, enlargeable to
380 × 340 µm with a recorded reason. **Exploratory assumptions, not SRAM estimates.** The ROM mock
has no contents: the real boot ROM must be generated with the boot image at the foundry stage.

---

## D-30 — WSL resized for detailed routing; pnr_r6 resumes from pnr_r5

**Decided 2026-10-14 (owner) · Raised by** BUGS TOOL-21 (pnr_r5 detailed route OOM-killed)

The owner resized WSL to 12 GB RAM + 8 GB swap; `nproc` is now 8 (verified: `free -g` total 11 / swap 8).
pnr_r6 resumes from pnr_r5's global-route database with the detailed router at `NUM_CORES=8`,
falling back to 6 if memory gets tight. It goes through finish and GDS.

*Follow-up, 2026-10-14 (owner):* after pnr_r7 the owner deleted the `.wslconfig`; WSL is back
on its defaults (16 CPUs, 7.4 GiB, 2 GiB swap). Create the file again (`memory=12GB`,
`swap=8GB`, `processors=8`) before the next full place-and-route run (`Docs/handoff/CLAUDE_HANDOFF.md` §2).

---

## D-31 — A software interrupt, as CLIC ID 23

**Decided 2026-11-03 (owner) · Raised by** the 1-TOPS signoff checklist, item 3.6 ("timer and software interrupts reach the core")

GARUDA had no way for firmware to raise an interrupt. The core has no `msip`, and the CLIC's
pending bits are read-only by design (CLIC [N-6.4], [N-6.5]). Three options were weighed:

1. A register inside the CLIC.
2. A CLINT-style `msip` in the timers block, wired to `mip.MSIP`.
3. A written deviation.

The owner chose option 1. `CLICSWI` (window 10, offset 0x00C) bit 0 is the source of ID 23.
It is a level source with its own enable and level, so a software interrupt can be ordered
against the hardware ones, and the change stays inside block 10. The yaml gives ID 23 the
source `software`; the enable mask, the headers and the testbench map package are
generated from it.

Evidence:
- CLIC spec Rev 2.1 §6.6;
- `rtl/clic/clic_apb.v`, `clic_top.v`, and properties `a_swi_*` in `clic_sva.sv`;
- `tb_clic`, the UVM environment (model and `cg_clic_swi`) and `sw/chip/t_chip_swirq.c`;
- with the source planted out, `t_chip_swirq` fails (91 assertion and program failures).

---

## D-32 — Rulings on the open entries of tracks A and B

**Decided 2026-11-03 (owner)** from the ruling sheet of that day. Each entry's register line says which ruling closed it and in which commit.

| Entry | Ruling | Kind of change |
|---|---|---|
| DMA-9 | A beat that completes after its channel's EN was cleared updates nothing (no REMAINING, SAR, DAR or COMPLETE) | RTL, `dma_chan.v` |
| DMA-10 | An SAR or DAR not aligned to SIZE is refused like a forbidden region (error, source or destination phase) | RTL, `dma_engine.v` |
| DMA-11 | EN = 1 always starts a new transfer from the current SAR, DAR and CNT; after a stop firmware writes all three again (TRM firmware rule F-13) | spec and TRM |
| DMA-12 | A forbidden source or destination is refused in the read-address step, before any bus access | RTL, `dma_engine.v` |
| DMA-13 | `ACK_CYCLES` outside 1..4 stops elaboration | RTL, `dma_top.v` |
| DMA-14 | The engine takes SIZE once, when a beat starts | RTL, `dma_engine.v` |
| DMA-15 | No acknowledge in memory-to-memory mode | RTL, `dma_engine.v` |
| DMA-16, DMA-18, DMA-19 | Written into the DMA spec as stated in the sheet | spec |
| DMA-17 | R-9 and the RTL stand: the DMA never reaches ISRAM; the yaml and TRM §3.4 are corrected | yaml, TRM |
| DBG-4 | A hardware-set `sberror` wins over a debugger's write-1-to-clear in the same cycle | RTL, `debug_module.v` |
| DBG-5, AHB-7, APB-1, SPIM-5, I2C-10 | Spec text as stated in the sheet (AHB-7 superseded 2026-12-24: fixed in the RTL, D-44) | spec |
| DSU-14 | A `csrr dsu_ovf` is held until a pending overflow has folded in | RTL |
| DSU-15, DSU-16, DSU-17 | The DSU spec follows the RTL; TB-43's six sub-block benches are updated to it | spec, benches |
| DSU-18 | The sticky overflow is set by the overflow whatever the next instruction does to the accumulator | RTL |
| C-17 | A read of `minstret` counts the instructions already in MEM and WB | RTL, `csr_file.v` |
| T-16 | An exception of the instruction after a WFI is not taken while the core sleeps | RTL, `pipe_ctrl.v` / `trap_ctrl.v` |
| TB-A5 | The proposed Verilator bench fix is applied | bench |

---

## D-33 — Rulings of 2026-11-10: the flow, I2C PRESCALE, X-propagation, Superlint

**Decided 2026-11-10 (owner)**, in the working session of that day.

| Subject | Ruling | Kind of change |
|---|---|---|
| The flow | The industry RTL-to-GDS flow is kept under the 1-TOPS workbook: work goes gate by gate, each gate in flow-stage order, with the flow's extra outputs added. Front-end only, stopping at RTL freeze (F9) until the PDK arrives. Claude runs; Karthik reviews and replays a short command list per gate. | `flow/FLOW.md`, `flow/COMMANDS.md` |
| I2C-11 | The smallest supported PRESCALE is 61 (I2C spec [N-6.1a]). Below it the OpenCores controller can repeat a command, because its SCL filter delay is longer than a bit phase. | spec, chip programs |
| X-propagation | The two tasks that kept X-propagation out of design logic (`set_bubble` in `id_ex.v`, `kick` in `debug_module.v`) are written inline. Proven equivalent by Conformal LEC. | RTL, no change of behaviour |
| Superlint, undetermined checks | The 14 overflow checks and 609 dead-code statements left undetermined after one hour per check group are accepted at F4; dead code is decided at F8, by code coverage and JasperGold UNR, before any waiver. | none |

---

## D-34 — Clock divider: t2, t3 and t4 clocked by t1 (PD-11)

**Decided 2026-11-12 (owner) · Raised by** PD-9 and the mentor's hold-robustness task

The owner approved the change of the divider from a ripple chain to three flops on t1 and its
commit to `main`; another team member verifies it on xrun. Options considered: (1) all divider
flops on refclk: rejected, it breaks [N-7.19]/[R-10] (refclk reaches one flop only); (2) a
single clock with clock enables for every block: rejected for now, it changes most blocks and
removes the clock-power saving of DIVSEL; (3) keep the ripple chain and repair hold in every mode:
works (pnr_r7) but costs buffers and leaves the mode-dependent latency. Chosen: t2..t4 on t1,
cycle-identical waveforms.

**Verified on Xcelium 2026-11-15** (rebased tree `b45fae7` on `aa103a0`): `tb_crg` 43 of 43 checks,
`uvm_crg` 5 of 5 runs, all nine chip programs with X-propagation, `gate_a` PASS. HAL lint
(`gate_b` `static_lint`) reports two more CDFDAT findings (1 to 3: `t3_q`, `t4_q`, `sel_act_q`,
a clock used as data), the expected effect of t2..t4 being both divided clocks and counter
state; accepted in `flow/2_static/hal_baseline.txt` and `hal_waivers.txt`.

---

## D-35 — ASAP7 run pnr_r8: corner, margins, memories (decisions taken for the mentor's tasks)

**Decided 2026-11-12 (by Claude under the owner's standing instruction to decide minor points; the
owner reviews) · Raised by** the mentor's five tasks after pnr_r7

| Decision | Chosen | Not chosen, and why |
|---|---|---|
| Hold margin | 30 ps hold uncertainty on every clock | 0 (no robustness); 50 ps and more (too pessimistic for ASAP7's fast cells before a PDK) |
| On-chip variation | flat ±5 %, cell and net delays | none; 10 % (the upper end; would add setup pressure at SS with no PDK data to justify it); AOCV/POCV (no tables in ASAP7) |
| Implementation corner | SS (`CORNER=WC`), hold repaired at FF afterwards | FF as in pnr_r7 (SS setup was -898 ps); TT (neither worst case) |
| Repair scenes | 6: div2_WC, div16_WC, div2/4/8/16_BC | all 12 (two-corner scenes took 4.5 to 8 GiB and grew); FF only (no setup protection at SS) |
| Memories | keep the hardened mock macros | FakeRAM2.0 (no write mask, placeholder timing, 1,327 µm tall for our shapes); ASAP7 `fakeram7_*` (largest 2048x39, no write mask: about 68 macros and an `sram_wrapper` change) |
| Power workload | `t_chip_integ`, RTL simulation, SAIF | default activity only (not realistic); gate-level simulation (the mock macros hold no data, so firmware cannot run) |
| Residual FF hold (-3.67 ps, 12 endpoints) | reported, not repaired after route | a post-route ECO (inside the 30 ps margin; real margin about +26 ps) |
| RISC-V compiler | installed xPack 15.2.0-1 in `~/tools` (user space) | hand-written machine code (the boot ROM is C) |

---

## D-36 — One core reset: hartreset combined in reset_ctrl (2026-11-16)

**Context.** Karthik's ruling of 2026-11-16: no lint finding is carried, every HAL rule on
(`flow/ZERO_WAIVER.md`). HAL's one error in our own RTL was GLTASR at
`garuda_core_top.v:124`: the core ANDed `core_rst_n_i` with `hartreset_n_i` in front of the
asynchronous reset of every core flop, so a glitch on either input could reset the core.
CORE [N-5.3], [N-7.33] required that AND inside the core; it had been waived.

**Decision.**
- The core has one reset input, `core_rst_n_i`. Its `hartreset_n_i` input is removed.
- `reset_ctrl` makes the core reset in a module of its own, `core_rst_sync.v`: cleared at once
  by every system reset, and falling one `hclk` after the Debug Module's hartreset grant,
  which it samples (the grant is a register on `hclk`). Release is synchronous, two `hclk`.
  The grant no longer goes through the aon-clocked request register (one clock crossing less).
- The Debug Module keeps `halt_req_o` high through the grant (it used to drop when the grant
  rose), so the core starts no bus transfer in the clock before its reset (RDC-1).
- Specs: CORE [N-5.3], [N-7.33], [N-9.2]; CLKRST `core_rst_n_o` and its assertions
  (`a_hartreset_core`, now also bound in `reset_ctrl_sva.sv`).

**Consequences.** A debugger halt resets the core one `hclk` later than before; no program
can see it (the core is held by `halt_req` in that clock). The HAL waiver, the CDC waiver of
the reset convergence inside the core and the AND gate are gone. Benches that drove
`hartreset_n_i` use `core_rst_sync` itself (`tb_core_halt.sv`, `rdc1_top.sv`).

---

## D-37 — Core logic nothing reads is removed (F4 lint, 2026-11-17)

**Context.** The zero-waiver ruling (D-36) runs HAL with every rule on. In the core it reported
logic whose value no part of the chip reads: registers and ports that duplicate another signal
bit for bit, outputs read only by a bench, and port bits that are constant.

**Decision.** Such logic is removed, not excepted. Benches, SVA and coverage that read it
compute it themselves or read the signal it duplicated. In the core:
- `garuda_pc_gen` keeps the fetch pointer only; its "architectural PC" register and the commit
  inputs that advanced it are gone (nothing read it: the PC of the instruction in ID is the
  prefetch buffer's tag).
- `mem_to_reg` is gone from decode through MEM: it equalled `mem_read` at every stage (two
  duplicate flops); MEM selects the load data on `mem_read`.
- Duplicate outputs go: `pipe_ctrl.if_id_stall_o` (= `if_stall_o`), `if_id_flush_o`
  (= `if_redirect_o`), `trap_ctrl.trap_squash_id_ex_o` (= `trap_enter_o`); `ex_squash_o`,
  `clic_take_o` and the D-port `ok_done_o`, prefetch `full_o` and branch `mispredict` ports
  that only benches read.
- The trap cause is the 5-bit code: `trap_ctrl` sent a 32-bit mcause whose bits 30:5 were
  always 0 (three coverage waivers covered them). `csr_file` forms mcause from
  `is_interrupt`, mil (mpil) and the code.
- `csr_rw` is the CSR write-data mux only; address, op and enable go from ID/EX to `csr_file`.
- The register file and `id_stage` lose the reset port neither used.

**Consequences.** Each module is proven equal to the committed RTL by JasperGold SEC, the core
top 20/20 from reset; changed ports are proven at the level that contains them. Specs: CORE
[Sec. 6.2] fetch PC only. The scan enable of the core clock gate is a tied wire in the core
top until scan insertion (G7).

---

## D-38 — HBURST and HPROT leave the bus (Karthik, 2026-11-18)

**Context.** F4 HAL with every rule on found HBURST and HPROT read by no slave: the memories,
the APB bridge and the default slave all ignored them (their `_unused` wires hid it). The
masters drove constants (I-Port INCR and `0010`, D-Port SINGLE and `0011`, SBA and DMA
SINGLE), and the interconnect muxed them and substituted HPROT for SBA and DMA, although the
AHB spec ([N-5.2]) already said HPROT was not routed.

**Decision (Karthik: "Remove from fabric").** HBURST and HPROT are gone from the masters, the
interconnect and the slaves, with the HPROT substitution and the properties, coverage and
bench checks of it. `HTRANS` keeps SEQ, which is all the burst information any slave or
checker uses. Bench AHB checkers that take HBURST get the constant each master drove (INCR
for the I-Port, SINGLE for the rest); a shared-bus checker gets the granted master's.

**Consequences.** Less logic, no exception for unread protocol fields. AHB spec [N-5.2],
[N-5.4] and the port tables updated. The master-mux HPROT formal property (`a_hprot_const`)
and bench checks T10 are removed with the feature.

---

## D-39 — DMACTL only where there is a DMA channel (Karthik, 2026-11-19)

**Context.** F4 HAL with every rule on flagged the generic APB shim: PWM and GPIO
tied its DMA inputs to 0 and left its request output and pad synchroniser ports open.
A HAL probe showed that default-valued ports do not help (UNCONN, INPASN, UNCONO
still fire). The PWM and GPIO specs had DMACTL "RW 0, present for uniformity; no
DMA channel": a register that held two bits and did nothing.

**Decision (Karthik: "Read-as-zero").** The shim keeps what every window has: the
decode, IRQSTAT, IRQEN and ID. DMACTL and the request with its one-pclk hold-off
become `garuda_apb_dma`, instantiated only by UART, I2C, SPI master and SPI slave,
which OR its read data into the shim's. In PWM and GPIO DMACTL answers OKAY, reads 0
and ignores writes; the window tail and PSLVERR map are unchanged. The pad
synchronisers become `garuda_sync_bit` / `garuda_pad_sync`, instantiated by the
wrappers with pads.

**Consequences.** PWM/GPIO specs, register descriptions (`Design_Docs/regs`), UVM
register models and predictors updated; PWM R-4 and the PWM/GPIO "no DMA request"
properties (F06, F09) become "DMACTL reads 0" (`a_dmactl_zero`). The shim's DMA
assertions and coverage move to `garuda_apb_dma_sva` / `garuda_apb_dma_cov`. The
synchroniser flops are renamed in the trial-synthesis constraints.

## D-40 — Zero unjustified waivers (Karthik, 2026-11-20)

**Context.** The ruling of 2026-11-16 (`flow/ZERO_WAIVER.md`) asked for zero waivers of any
kind. Four days of F4 work showed what it was for: every exception looked at found real
defects behind "waived" or "passed" (TB-A9, TB-A10, TB-A11, TOOL-A24). It also showed
what it cannot mean. HAL with every rule on flags correct design on every line of a kind:
FFASRT on every flop with an asynchronous reset (the chip's reset style), CBPAHI and
SYNPRT on every combinational path across a module boundary (timed by STA after
synthesis), PRTCNT and STYVAL on port counts and literals. Half the findings are in
vendored IP, which no team rewrites to its own lint. A per-line exception list for those
is a waiver file by another name.

**Decision (Karthik: "the new rule is zero unjustified waivers").** A waiver is allowed
only when it is specific, reasoned, backed by evidence and checked for staleness:

- **Functional results: zero, no waivers.** Simulation failures, assertion failures,
  formal counterexamples, X issues, unkilled mutants.
- **Lint rule set (HAL, Verilator, Yosys, Superlint).** A rule may be off for the whole
  chip only when it judges style or structure rather than correctness. It is listed with
  its reason and the check that covers it instead (e.g. CBPAHI: STA at G7), and
  Karthik approves the list. Correctness rules stay on: latches, multiple drivers,
  dead flops, unconnected or undriven ports, width and sign. Each of their findings is
  fixed or waived on its own line with a reason. **No count baseline.**
- **Vendored IP (`rtl/third_party`).** Style findings are waived per IP with one reason:
  vendored, verified by its own tests, every edit recorded as a patch (D-22, TOOL-A25).
  Findings of correctness rules are reviewed one by one, and fixed as recorded patches.
- **CDC/RDC.** Every crossing goes through a named synchroniser; each waiver names it.
  No auto-waived row stands without a reviewed reason.
- **Coverage.** An exclusion needs evidence: a PROVEN unreachability property (formal
  UNR), or a tie-off or spec line. A reachable hole gets a test. Each `ignore_bins` and
  `illegal_bins` carries its reason in the source.
- Every waiver file is checked by a tool that fails on a stale entry (one that matches
  nothing) and on an entry without a reason.

**Unchanged.** Mutants and negative controls stay; the two open items (DFT `test_en`,
SRAM macros) stay; G0–G5 and F0–F8 are rerun on the final tree. The RTL work done under
the old rule stands (dead logic removed, decode as two fields, state machines in their own
modules, the shim split), each change proven by JasperGold SEC or a miter.

---

## D-41 — An MRET behind a sleeping WFI waits for the wake (Karthik, 2026-11-21)

**Context.** Closing the core coverage under D-40 needed a run that reaches the pipeline
cell "WFI hold against a trap redirect" (`c_h5_vs_trap`). JasperGold's witness, and the
directed test `t_core_wfi_mret` written from it, is a WFI with an MRET directly behind
it. The MRET entered EX on the edge the sleep started and was taken at once: mstatus
popped and the fetch redirected to mepc while the core slept. An EX exception in the
same place already waits (T-16, D-32), and so does a JALR (P-3). The program result was
right; a debugger halting during the sleep would see the MRET done before the wake.

**Decision (Karthik: "Hold it off like P-3").** `mret_take` waits while the WFI hold is up
and is taken in the wake cycle (erratum T-19, `rtl/core/trap_ctrl.sv`). Nothing redirects
the pipeline during the sleep any more.

**Consequences.** `a_t19_no_mret_while_held` (trap_ctrl_props_a) and
`a_h5_no_trap_redirect` (pipe_ctrl_sva, replacing the cover `c_h5_vs_trap`, which is now
unreachable on the whole core) are added; core vPlan CORE.F29.CHK7. Negative control
`t19_no_fix` (fv_trap). The T-13 negative control is rewritten from the new line.

## D-42 — G6 6.1 "UVM SoC testbench" is the whole chip with the core (Karthik, 2026-11-21)

**Context.** Workbook row 6.1 asks for a UVM SoC testbench. Two readings were possible:
the SoC without the core (AHB master agents in place of the core's ports), or the whole
chip with the core running C programs.

**Decision (Karthik: "Whole chip with the core").** 6.1 is a UVM environment around
`tb_chip`: the core runs the C programs in `sw/chip`, and UVM agents on the pins (UART,
SPI, I2C, GPIO) drive and check them. Rows 6.8 and 6.14 (traffic and random stress) are
judged within what the firmware drives.

## D-43 — ASAP7 run pnr_r10: final settings and what is left as it is

**Decided 2026-11-22 (by Claude under the owner's instruction to finish the ASAP7 fixes; the owner
reviews) · Raised by** PD-12, PD-15, PD-16

| Decision | Chosen | Not chosen, and why |
|---|---|---|
| Read the SystemVerilog RTL | Yosys's built-in slang front end in ORFS | ORFS's default reader (stops at the packages); a plug-in install (slang is built into Yosys 0.68) |
| CTS for the hclk spread | keep `-no_insertion_delay`; the run checks the spread and falls back | latency balancer on (pnr_r10a: spread unchanged at 300 ps, 73 delay buffers); `-balance_levels` (obsolete, CTS-0132) |
| Hold-repair target | 20 ps (0 violations after route; 8,038 buffers) | 10 ps (pnr_r9: one FF endpoint -2.92 ps after route); a post-route ECO |
| Repair scenes | div2_WC, div2_BC, div16_BC | 6 scenes (with the synchronous divider the DIV4..16 FF scenes behave alike; memory) |
| hclk spread (283.9 ps) and the last slew net | left as they are on ASAP7 | a manual clock-tree change (large; timing already met; Innovus balances clock gates on the real flow) |



---

## D-44 — AHB-7 fixed in the RTL: a held ERROR is replayed in two cycles (Karthik, 2026-12-24)

**Context.** AHB-7 (found in formal 2026-10-14): when the grant moves away from the master
that owns the data phase, the AHB-2 response hold could capture an `ERROR` and replay it as
one cycle (`HREADY` high), after the master had already seen the live first cycle. D-32
(2026-11-04) ruled it harmless, because none of GARUDA's masters presents a transfer in that
cycle; the proofs ran under FA-4, the assumption that makes it impossible, and two tests
were declared expected failures. Under D-40 that is a waiver of a functional finding.

**Decision (Karthik: "fix the rtl").** Fixed in `ahb_master_port.sv`, `ahb_arbiter.sv` and
`ahb_interconnect.sv` (spec AHB [N-7.18a]):

| Choice | Chosen | Not chosen, and why |
|---|---|---|
| Where | Replay the held `ERROR` through the bus | Pin the grant to the owner during an `ERROR`: covers only an `ERROR` with no `OKAY` wait states before it; after wait states the grant is frozen on another master and moving it breaks [N-7.5] and [N-7.20] (the bridge's APB `SLVERR` is that case) |
| What the owner sees while not granted | `OKAY` wait states; the `ERROR` is captured whether or not it presents | The live first cycle: once seen it cannot be completed in time |
| Replay | r1: its `HTRANS` reaches the slaves as `IDLE`, it sees (`ERROR`, `HREADY` low); r2: the arbiter keeps its grant, the bus is free, it sees (`ERROR`, `HREADY` high) and its next transfer is accepted | One cycle (the defect); r1 without the `IDLE` (its transfer would be accepted twice: mutant ahb7k) |
| Priority | A held `ERROR` gets the next boundary, even over the DMA: at most two accepted cycles per `ERROR`, one an `IDLE` | Waiting for the normal grant: a master that presents nothing would never be granted |
| Burst | The next transfer after an r1 `IDLE` goes out as `NONSEQ` | `SEQ` after an `IDLE` |

**Evidence (2026-12-24, on the fixed RTL).**
- JasperGold `flow/formal/ahb/ahb_fpv.tcl` with FA-4 retired (masters free to keep presenting
  through their own `ERROR`): 83/83 proven, 0 cex, 0 undetermined; 119 covers covered, among
  them a held `ERROR` replayed to a presenting master and a replay delaying the DMA; the 6
  unreachable covers are the environment's reset preconditions, as on 2026-11-21.
- JasperGold mutants: ahb1, ahb2, ahb3, ahb4, prio, decode, nofreeze and the two of the fix,
  ahb7k (no `IDLE` in r1, 19 cex) and ahb7h (live `ERROR` shown, `a_master_err_shape` x4),
  each fails its named property.
- Xcelium 22.09: `tb_ahb_interconnect` 799 checks, 0 failures; the AHB environment 15/15
  with the I-port model never cancelling in every test (it was cancelling everywhere but
  `ahb7`), 47 I-port `ERROR`s, 0 checker violations, 160 assertions live, 0 failing;
  `env_ahb7` passes (was an expected failure); unit benches 6/6 with the models updated to
  [N-7.18a], 9/9 planted unit mutants fail; the 4 scoreboard negative controls fail.
- Verilator 5.052: the 19 AHB simulation mutants fail.
- HAL, whole chip (Xcelium 22.09 HAL): 0 open findings, 0 stale rows.

**Superseded.** D-32's line on AHB-7 and FA-4 (`tb/ahb/formal/ASSUMPTIONS.md`). The two
expected-failure rows (`ahb7_find`, `env_ahb7`) are removed. The chip-level reruns of step
8 cover every simulation through the interconnect.
---

## D-45 — Properties in standard SVA; the free-tool rule retired (Karthik, 2026-12-24)

**Context.** From 2026-10-12 every property had to be read by SBY (yosys-slang) and
Verilator 5.052 as well as by JasperGold and Xcelium (`Docs/handbook/H4_coding.md`): no
`|->`/`|=>`, no `##n`, `throughout` or `intersect`, and work-arounds such as TOOL-24 (an
indexed value moved into a wire before `$past`). The reason was track A's free-tools-only
period. That period is over: the flow runs on Cadence (Xcelium and JasperGold licensed
through C2S since 2026-12-19).

**Decision (Karthik: "cadence is back, retire the free tool rule").** New properties are
written in standard SVA for JasperGold and Xcelium. Existing properties stay as written
(they mean the same and are proven); one is rewritten only where plain SVA reads clearer,
and each rewrite is re-proven in JasperGold. The SBY and Verilator suites remain extra
regression for what they can read; a property they cannot read is kept out of their runs,
never weakened. H4 updated.

---

## D-46 — 30 signal pins: the SPI slave is bonded (Karthik, 2026-12-24)

**Context.** The 1-TOPS audit of 2026-12-11 (row 1.11) found `garuda_chip_top` with 30
signal ports (`WITH_SPI_SLAVE = 1`) against a 28-pin budget (PHYS §3.1, ADR-0020). ADR-0020
Rev 2 made ESP-NOW required and left the bonding to OPEN-2: with supply pads outside the 40
the four SPI-slave pins are additive (30 used); inside, four pins are reclaimed (the two
spares and UART2).

**Decision (Karthik: "keep it 30 signal pins").** The chip has 30 signal pins: the 26 of
PHYS §3.1 and `spis_sclk`, `spis_mosi`, `spis_miso`, `spis_cs_n`; no spare; UART2 stays.
The RTL is unchanged (it is already this build). PHYS [N-2.5], the system YAML (`signal_budget:
30`), the TRM (§3.9, OPEN-2, L-6) and the README say so.

**What it leaves open.** If the programme's pad frame counts supply pads in the 40, 30
signal pins leave 10 supply pads, not the 12 PHYS §4 assumes. That is the PD mentor's
pad-frame check (PHYS [N-2.4]); it is recorded, not assumed away.

---

## D-47 — hclk500 on ASAP7: what closed 500 MHz (pnr_r13m, then pnr_r16) and what was left out

(Numbered D-44 on `hclk500` until the 2026-12-31 sync with `main`, which had taken D-44 for AHB-7.)

**Decided 2026-12-27..30 (by Claude under the owner's instruction "just fix it ... get it working";
the owner reviews; branch `hclk500` only, `main` is unchanged) · Raised by** PD-20, hclk500 log §5.20 to §5.23

| Decision | Chosen | Not chosen, and why |
|---|---|---|
| SRAM `be`/`wdata` select | change D: select by the write-buffer valid `wb_v` (a flop), not `commit_wb` (late core logic) | the old select: put the core's address/commit path in series with the write-data mux, the worst SS family after A+B (§5.20). Proven by `a_write_value` and two planted defects (§5.21) |
| Hold repair where the short and long legs meet at an SRAM pin | `hold_eco.tcl`: delay the short leg at the first pin after its start flop that has the SS setup room, ceil(need / 10 ps) buffers | `repair_timing -hold` at the endpoint (it delays both legs, so the long leg fails setup and the repair stops); a wait state or registered SRAM address (one cycle on every access) |
| Hold targets | +25 ps, +45 ps on pclk endpoints | one target for all: pclk endpoints lose about 27 ps of FF hold between CTS and route (the ICG output tree moves more than hclk), so 25 left one at -2 ps (pnr_r13k) |
| Slew and setup before hold | slew repair at 20 % margin, max fanout 24, max wire 120 um, then a +20 ps setup pass by upsizing and Vt swap only, then hold | slew after setup (pnr_r13j: undid the setup pass); no wire limit (an SRAM read-data wire and two 47/49-load buffers went over the slew limit after route) |
| The last SS setup endpoint (pnr_r13l, -7.84 ps, `u_dma.u_apb.prdata_o[24]`) | two hold buffers removed by an ODB edit (`eco/pnr_r13m_unbuffer.tcl`); hold stays clean (FF worst +18.7 ps) | `remove_buffers` (refused them, RSZ-0026, 0 removed); a full rerun. `run_hclk500.sh` reserves 40 ps of setup per buffer instead of 30 so the ECO should not choose such pins; that recipe has not yet been run end to end |
| Setup room of the hold ECO (pnr_r14, PD-21) | 25 ps of SS setup left after every chain (`HECO_SETUP_RESERVE`) and a +40 ps setup pass; pnr_r16 closes in one `run_hclk500.sh` command, so the manual edit of pnr_r13m above is no longer needed | removing buffers by hand on each run (not reproducible) |
| CLIC register stage (candidate C) | not done | adds a cycle of interrupt latency, and interrupts are level-triggered with no acknowledge, so a handler could be entered twice; `clic_select` is already bit-serial (R7) and was not on the failing paths |
| Scope of the result | ASAP7 with mock SRAMs, 150 ps uncertainty, no SI/OCV | a claim for 28 nm: the 28 nm library and SRAM compiler timing decide that; D and the ECO method carry over, the margins do not |

---

## Open — carried forward, not decided

These are recorded so they are not mistaken for settled. None blocks RTL.

- **Memory §13.6 — pre-PDK array budgets.** The ≈2.8 ns array read inside a 5 ns
  cycle is analytic, derived from TRM targets, not compiler output. When the
  foundry memory compiler lands, three things get revisited: whether
  single-cycle access at 200 MHz survives (if not, the memories gain a
  wait-state, which changes the **core's** timing model; at 250 MHz the cycle is 4 ns,
  MEM [N-7.7]), the per-bank aspect
  ratio and therefore the bank count, and whether byte-write-enable is native or
  must be built around a word-write macro. Until then, RTL uses behavioural array
  models behind the specified interfaces so only the array instantiation changes.
  *2026-10-13:* none of ASAP7's 17 fake RAMs has a write mask either (BUGS 1l, D-29),
  so the byte-write question is live for any macro source, not only the foundry's.
- **CLIC §11.1 — genuinely asynchronous interrupt sources.** *Answered by the
  Rev 4.0 GPIO design (2026-10-14 review):* every pad input passes a two-flop
  synchroniser in the shared shim before the vendored block detects edges
  (GARUDA-GPIO-SPEC-001 R-7, §4), so the CLIC sees only synchronous sources.
  No longer open.
- **Duplicate bridge specification.** *Resolved:* the older APB3 document
  (`AS-GRD-08_...`) is no longer in the repository; the newer one is in
  `Design_Docs/archive/ahb2apb/`, and `GARUDA-AHB2APB-SPEC-001.md` supersedes it.
