# Slice 277b2 mutation check

Script: `mutate.sh` (logs: `run1.log` M1 to M11, `gap.log`). Mutants are made in a copy (`.tmp/mut-277b2`, deleted by a trap). The shared `cli/` and `tests/` were not written. Each roc run: 16G cap, no swap, 600 s, first free heavy slot. No cap was hit. ROC and ROC_WORKER as in the brief.
Base (unchanged copy): L0 `l0-14` (SafeAgeTest) and `l0-12` (SafeRocTest) pass. L2 narrow (`verify/sf20 sf21 sf22 sf25 sf26`, `registry/sf23`, `probe/sf24`, `update/sf27`, `add/sf28`): 9 passed. L2 wide (`verify/ update/ add/ registry/ probe/`): 295 passed. L3 `compilers/sf17-safe-setting` was not run (no mutant needed it).
A mutant runs L0, then L2 narrow, then L2 wide only if narrow passes.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Nightlies.gate_time`: a twin uses its own time, not its plain row's | killed by L0 l0-14 |
| M2 | `gate_time`: a twin with no plain row gets time 0 (not its own time) | SURVIVED. Gap test 1 kills it |
| M3 | `gate_time`: plain row found by exact id only (not the other tag form) | SURVIVED. Gap test 2 kills it |
| M4 | `SafeRoc.held`: `mapped` text made from the twin id, not the held id | SURVIVED. EQUIVALENT in production: `Base.rank_text` uses the id only for rank `Argument`, and `safe_held!` never passes `Argument` |
| M5 | `VerifyFlow`: `check_pin` also runs on the mapped twin decision (map before the gate) | SURVIVED. EQUIVALENT: `Pin.gate` returns `Ok` when `Pin.is_id` is false, and a twin id is not an id; a header pin never reaches the gate |
| M6 | `Start.refused`: a refused mapped download gives `download_refused` (no `mapped by safe-roc`) | killed by L2 sf26 (narrow and wide) |
| M7 | `Start.offered!`: the offer is made with `Off`, not `Mapped` (no ask by tag, no exit 10) | killed by L2 sf25 |
| M8 | `InstallFlow.finish!`: the nightly move is not written as the plain id (`SafeRoc.written` dropped) | killed by L2 sf27 |
| M9 | `PickFlow.held_nightly!`: the nightly moves read the twin id, not the plain id | SURVIVED. Not killable today (see below) |
| M10 | `ProbeFlow.started!`: the probe holds the unmapped decision (plain compiler) | killed by L2 sf24 and sf26 |
| M11 | `VerifyFlow`: the Held window of the closure query is the plain held pin | killed by L2 sf23 |

Result: 11 mutants (7 to 9 asked; M4, M5 and M11 are extra cheap ones). Killed 6 (M1 by L0; M6, M7, M8, M10, M11 by L2 only). Survived 5: M2 and M3 (real gaps, gap tests), M4 and M5 (equivalent), M9 (feature gap).

## Gap tests (`gap/`)
`gap/SafeAgeGapTest.roc` (2 `expect`s) and its driver `gap/l0-gap.roc`. `mutate.sh gap` copies both to `tests/unit/` of the copy: base passes (exit 0), M2 fails (1 of 2), M3 fails (1 of 2). To adopt: move the two expects to `tests/unit/SafeAgeTest.roc` (`l0-14`).
1. Twin with no plain row in the list: one second before the age edge it is hidden, at the edge it is shown, and a snapshot 1 s before its own time hides it (kills M2).
2. Plain row in the other tag form (`nightly-2026-October-14-38a3029`) and its twin 10 s younger: the twin is shown at the age edge and hidden one second before (kills M3).

## M9, no gap test
`PickFlow.held_nightly!` and `roc_moves` read the plain id of a held twin, but a held move under `safe-roc` cannot reach a different result today: the oracle domain has no twin rows (slice file 9d "Gaps": 269d1, 278). I tried an L2 case (a copy of `upgrade/ur6-moves` run 2 with `safe-roc = true`, twins of all four compilers installed, unit rows for the twins). Base gives exit 10 (no tuple) and the M9 mutant gives the same output, so the case does not discriminate. I did not keep it. M9 stays a survivor until the held move probes the plain candidate (269d1 or 278); then `ur6-moves` run 2 with the setting on is the case to add.

## Not mutated
`SafeRoc.held` host retry (`Err(_)` then `Toolchain.host`), the `held_from` map in `safe_held!`, `ResolveBase.probe_id` and the `InstallWrite` probe and loop-base ids (no L2 case of `install` or `add` reaches a candidate that differs from the held twin beyond sf28), `Consent.mapped_refused` text itself (sf26 checks the text).
