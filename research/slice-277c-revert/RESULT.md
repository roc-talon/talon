# Slice 277c mutation check

Script: `mutate.sh` (one mutant at a time, on a copy in `.tmp/mut-277c/`, deleted at the end; each roc run capped 16G, no swap, 600 s, lock `.tmp/heavy2.lock`). Logs: `run1.log` (base and M1 to M17), `gap.log`, `gap-m5.log`.
Order: L0 stage 1 (`l0-15`, `l0-19`), stage 2 (the older driver of the module: `l0-5` Matrix/Facts, `l0-7` Gc/ProbeShare, `l0-3`/`l0-1` Manage, `l0-12` SafeRoc, `l0-8` ShareQueue, `l0-6` Publish, `l0-4` Evidence), then one L2 build and the cases `verify/ gc/ publish/ probe/ roc/ evidence/ install/ update/ add/ registry/ /sf2 /sf3` (440 cases; M9, M16, M17 ran a smaller list, see `mutate.sh`).
Base: L0 pass, L2 440 of 440 pass. Whole run 4 min 38 s.

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `Matrix.twin_rows`: fallback per hash only | killed, L0 l0-19 (SafeEvidenceNewTest) |
| M2 | `Facts.twin_local`: fallback per hash only | SURVIVED (L0, L2). Gap G1 |
| M3 | `Facts.twin_local`: a registry row of the twin does not stop the plain local copy | killed, L0 l0-19 (T79) |
| M4 | `Facts.twin_local`: plain build facts do not count | killed, L0 l0-19 (T73) |
| M5 | `Facts.load!`: `own` not passed on | SURVIVED (L0, L2). Gap: L2 case |
| M6 | `Matrix.rank2`: no `twin_rows` for a twin key | SURVIVED (L0, L2). Gap G2 |
| M7 | `Gc.toolchains` `default`: twin of `default-roc` not kept | killed, L0 l0-19 (T64) |
| M8 | `Gc`: twin not kept when its plain id is pinned | killed, L0 l0-15 (T54, T55) |
| M9 | `Manage.kind_of`: a twin is a release | L0 pass; killed by L2 `roc/sf31-list-twin` only |
| M10 | `Manage.row_doc`: no `twin_of` | killed, L0 l0-15 (T57) |
| M11 | `SafeRoc.held` note: no note for a user-channel build | killed, L0 l0-19 (T66) |
| M12 | `ShareQueue.admit`: a recorded twin refused | killed, L0 l0-15 (T58, T59) |
| M13 | `closure_request`: one window for both lines | killed, L0 l0-15 (T60) |
| M14 | `Publish.twin_listed`: the list is not read | killed, L0 l0-15 (T74 area) |
| M15 | `PublishFlow`: the list is read for any stored unit fact | L0 pass; killed by L2 `publish/` (pu1, pu10 to pu12, pu14 to pu21, pf6, pc10*, and more: the extra `GET /v1/toolchains`) |
| M16 | `Evidence.safe_line`: the `Env` text names config.toml | SURVIVED (L0, L2). Gap G3 |
| M17 | `Start.offered!`: the R-SO14 pick is no run install | L0 pass; killed by L2 `install/sf34-pick-twin` only |

M1 to M4 are the 3 behaviours of the task (per (hash, target); the twin's own evidence first at any rank; plain build facts count). M2 and M3 are two mutants of `Facts.twin_local`; M1 is the same rule in `Matrix.twin_rows`.

## Survivors and gap tests (`gap/`)

Check: `mutate.sh gap` (L0) and `mutate.sh gapm5` (L2; `BAKE=1` bakes the expected files on the unchanged copy first). Result in `gap.log` and `gap-m5.log`: each gap test passes on the unchanged copy and fails on its mutant.

| Mutant | Why it lives | Gap test | Unchanged | Mutant |
| --- | --- | --- | --- | --- |
| M2 | The rows of `Matrix.twin_local` use the target `any` for all facts but one build row. A fact of the twin for another target of the same hash hides nothing in the mutant, but also nothing in the tests | `gap/GapTwinTest.roc` expect G1 (local fact of the twin on `linux_x86_64`, plain fact on `any`: the plain fact is copied; registry row of the twin on another target: no stop) | pass | fail |
| M5 | `Ladder.known_facts!` passes `own`, but no test has a registry row of the twin and a plain local fact for the same key in one verify. T79 tests `Matrix.twin_local` with `rows`, not `Facts.load!` | L2 `gap/cases/registry/gap-m5-twin-row-over-plain-local` (copy of `registry/sf23-verify-closure-twin`, plus a compat.tsv with 4 plain unit passes and a bot `fail` run of X-safe for unit `4gAvk...`: that unit is probed on X-safe and written; the mutant skips the probe) | pass | fail (calls.log) |
| M6 | `Matrix.rank2` has no unit test. T62 and T63 test `twin_rows` alone. The deferred case `registry/sf3x` (verify with plain registry rows only) is the missing guard | `gap/GapTwinTest.roc` expect G2 (answer with a plain run only, key on the twin, domain of the twin only as `Ladder.known_facts!` gives it: one rank 2 fact on the twin) | pass | fail |
| M16 | `evidence/sf32-why-twin` runs with the setting in config.toml and `TALON_SAFE_ROC=0` only; no test has `from: Env` for `safe_line` | `gap/GapTwinTest.roc` expect G3 (the 3 sources) | pass | fail |

G1 to G3 go to `SafeEvidenceNewTest` (l0-19) as 3 `expect`s. The L2 gap case goes to `tests/commands/cases/registry/` with the id the human gives (next free `sf` number; ask first).

## Notes

- Equivalent mutants: none.
- M9 and M17 are held by one L2 case each (`roc/sf31-list-twin`, `install/sf34-pick-twin`): `Manage.kind_of` and `Start.offered!` have no L0 row. A `Manage.rows` test with a twin dir would hold M9 at L0.
- M15 is held by every `publish/` case that has a stored unit fact (the extra list call); `sf37` alone does not need it.
- No job died at its cap.
