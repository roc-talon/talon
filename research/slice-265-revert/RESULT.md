# Slice 265 mutation check (test agent, 2026-12-02)

Script: `mutate.sh` (mirror under `.tmp/slice-265-mut`, deleted by a trap; the real `cli/` and `tests/` are never written). Each build and run is capped (16G, no swap, 600 s, heavy lock). Tests: L2 `registry/pf`, `ladder/pf`, `probe/pf` (24 cases). No L0 run (no L0 test of the new functions exists).

Base: L2 24 passed, 0 failed. `git diff cli/` before and after: same stat, same sha256 (e4e3d212...).

| Mutant | Change | Result |
| --- | --- | --- |
| M1 | `UnitFlow.first!` does not call `ProbeFetch.fetch!` | killed: pf1, pf2, pf5, pf8, pf13, pf15, pf16, pf17, pf20, pf21 |
| M2 | url of the entries stays `""` | killed: pf13, pf15, pf16 |
| M3 | `offline` fixed to `Bool.False` in the unit fetch (`UnitFlow.first!`) | SURVIVED |
| M4 | the fetch lists all nodes (no `Units.absent` in `fetch_needs!`) | killed: 17 cases (pf1 to pf9, pf11 to pf13, pf15 to pf17, pf20, pf21) |
| M5 | `judge_baseline!` never takes the unstarted branch (old text) | killed: pf20 |
| M6 | no `baseline_fetch!` in `probe_member!` (run!/use! path) | killed: 12 cases (pf1, pf2, pf5, pf6, pf8, pf13, pf15, pf16, pf17, pf20, pf21, pf22) |
| M6b | no `baseline_fetch!` in `verify_member!` | killed: pf25 only |
| M7 | failure of the baseline fetch ignored | killed: pf22 |
| M8 (own) | the walk stops after one level (`$level = []`) | killed: pf25 |
| M9 (own) | `unseen` ignores `seen` (a hash walked again, a cycle never ends) | SURVIVED |
| M10 (own) | `--offline` not passed to the baseline fetch | SURVIVED |
| M11 (own) | `baseline_unstarted` kind Internal (exit 1, not 18) | killed: pf20 |
| M12 (own) | `shown_path` absolute (no relative form) | killed: pf20 |
| M13 (own) | `program_here!`: `[Err(NotFound)]` counts as "here" | SURVIVED |
| M14 (own) | the new dirs of the fetched level are not read | killed: pf21, pf25 |

Result: 15 mutants, 11 killed, 4 survived (M3, M9, M10, M13).

## Survivors and the test that would kill them

| Mutant | Why it lives | Gap test |
| --- | --- | --- |
| M3 | The only cases with `--offline` and an absent package stop earlier (the walk reads the header first, exit 15 as `registry/pf3`), so the unit fetch never sees the flag. | L2 or L0: a ladder run with `--offline` where the closure walk passes (all headers in `packages/`) and one unit-probe node is absent in the round-1 listing: expect exit 15, the R-FE7 text, no `curl`. If L2 cannot reach it, an L0 test of `Ladder.unit_ctx` that `offline` and `downloader` come from `downloads`. |
| M9 | No world has a dependency cycle or a diamond (same hash at two levels). | L2: `tln verify` where the app header names dep A, the `main.roc` of A names dep B, and the `main.roc` of B names A (or a diamond: A and B both name C). Expected: one fetch of each URL, the run ends. Or an L0 test of `ProbeFetch.unseen` with `seen` holding the hash of a row: expect `[]`. |
| M10 | `--offline` with a cold platform stops in the walk before `baseline_fetch!` (pf23 comment says so). | Same limit as M3. L2: `--offline`, header whose platform is in the walk's view but absent at `baseline_fetch!` (a world where the listing the walk reads differs from the listing of the baseline fetch is not possible in one run); so write an L0 test on `baseline_fetch!` with a fake Fx and `downloads.offline = True`: expect exit 15, R-FE7 text, no `curl` call. |
| M13 | In the existing cases the compiler dir exists (listing `Ok`), never `Err(NotFound)` (pf9, pf20 give an Ok listing without the program). | L2: a copy of pf20 where `fx/` answers `list_dirs` of the compiler dir with `NotFound`: expect the same exit 18 text. Or an L0 test of `ProbeFetch.program_here!` with a fake Fx returning `[Err(NotFound)]` (expect False) and another error (expect True). |

## Round 2: gap tests (test agent, 2026-12-02)

Only M3, M9, M10, M13 were run again (`mutate.sh M3 M9 M10 M13`, same caps). New L2 cases: `ladder/pf28-baseline-compiler-dir-gone`, `ladder/pf29-baseline-hash-read-once`. New rule of the fake Fx (`tests/commands/FakeJobs.roc`, `FakeFx.roc`, backward compatible): `fx/hooks` row `after-probes <n> delete <path>`.

| Mutant | Result | Gap test |
| --- | --- | --- |
| M9 | KILLED: pf29 | header with platform, known and dep as direct entries (all present); known also names dep. One `read_files` of the 3 headers, no second read. With `seen` ignored dep is read twice. |
| M13 | KILLED: pf28 | copy of pf20 where the toolchain dir is deleted after the first `probes` call (hook), so `list_dirs` of the compiler dir is NotFound: exit 18, same text. With M13 the stop is another one. |
| M3 | SURVIVED (L2 cannot reach it) | A world where the walk passes and a unit node is absent only at `UnitFlow.first!` does not exist: the pick and the walk read every closure header before the ladder (`registry/pf3`), and a hook cannot run between the walk and the ladder round (no `probes` call in between). |
| M10 | SURVIVED (L2 cannot reach it) | `verify --offline` with an absent dep of a present package also stops in the walk (Gather reads known, finds dep absent, exit 15) before `baseline_fetch!`. A try (`ladder/pf26`) was removed: it pinned the walk stop, not the baseline fetch. |

Needed for an L0 kill of M3 and M10 (cli/ is not edited by the test agent): a pure function that builds the `ProbeFetch.Run` record, used by both `UnitFlow.first!` and `Ladder.baseline_fetch!`, for example `ProbeFetch.run_of({ roots, downloads, program }) -> ProbeFetch.Run` (offline and downloader from `downloads`), and `ProbeFetch` listed in the exposes of `cli/lib/main.roc` (it is not, so no L0 test can import it). The test then checks `run_of` with `downloads.offline = True` gives `offline = True`. Both mutants change a field of that record in one of the two callers, so both callers must use the function.

## Round 3: L0 test of `ProbeFetch.run_of` (test agent, 2026-12-02)

New L0 test: `tests/unit/ProbefetchTest.roc` (in driver `l0-2`): `offline` true and false pass through, `downloader` passes through (Curl, Wget, Bad) and defaults to `Auto`, `program` is kept, `offline` and `downloader` are independent. `mutate.sh` now runs L0 driver 2 after the L2 cases. Mutants M3 and M10 are changed to the new code shape (the caller bypasses `run_of` with a literal record, `offline: Bool.False`); M15 is new. Rerun: `mutate.sh M3 M10 M15` only.

| Mutant | Change | Result |
| --- | --- | --- |
| M15 | `run_of` itself sets `offline: Bool.False` | KILLED by L0 (`ProbefetchTest`, 1 failed). L2 does not see it. |
| M3 | `UnitFlow.first!` builds the record by hand with `offline: Bool.False` (bypasses `run_of`) | SURVIVED (L0 and L2) |
| M10 | `Ladder.baseline_fetch!` builds the record by hand with `offline: Bool.False` | SURVIVED (L0 and L2) |

Plain statement on M3 and M10: they are equivalent in practice for the tests. A test of `run_of` cannot see a caller that does not call it, and L2 cannot reach a unit fetch or a baseline fetch with `--offline` and an absent dir, because the walk (Gather) stops first with exit 15 (`registry/pf3`, `ladder/pf25` with `--offline`). The code shape (both callers go only through `run_of`, one function) is the guard; a reviewer of `UnitFlow.roc` and `Ladder.roc` must check that no caller builds the fetch record by hand. A grep gate is possible: `grep -n "offline:" cli/lib/UnitFlow.roc cli/lib/Ladder.roc` must show no record field `offline:` that sets a fetch record.
