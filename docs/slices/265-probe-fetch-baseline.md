# 265 The fetch before every unit probe, the baseline text, the fetch before the baseline (follow-up of slice 264)

Phase: P2. Status: scope, 2026-12-01. No tests, no code. Repro: `research/slice-265/repro.sh <run>`, `cold-check-time.sh <run>` (runs in `.tmp/slice-265/<run>`, debug `tln` of HEAD a855e4c1, no roc on PATH, no token).
Ids: slice 265 (plan row 265 of `docs/slices/PLAN-P2-CLI.md`, now with the scope below), G-C274 (Design Q644), G-C275 (Design Q645, section 7). User decisions of 2026-12-01: do the FULL slice 265 now (parts a and b); Q645 option A.

## 1. Cause

The failing probe is NOT the one that slice 264 fixed. It is the ladder probe, which has no URL and never calls the fetch.

| Evidence | Fact |
| --- | --- |
| E1 `strace -f -e trace=file,execve` of `tln add lukewilliamboswell/roc-parser` (`.tmp/slice-265/b/strace.txt`) | No `execve` of `curl`, `wget` or `roc unbundle` at all. The probe child (`roc`) does `chdir(<pkgs>/AJfF...)` = `ENOENT` (line 1097). The first `open(<pkgs>, O_DIRECTORY)` of tln is line 5292, AFTER the probe. |
| E2 | `PickLoop.probe_round!` (`cli/lib/PickLoop.roc:404-405`) calls `ProbeFetch.fetch!` first, and its entries have `url: p.id`. A run through it would list `<pkgs>` before the probe and run `curl` for an absent node. E1 shows neither. So the probe is not from `PickLoop`. |
| E3 | The other 3 callers of `ProbeFetch.probes!` build entries with `url: ""` and never call `ProbeFetch.fetch!`: `cli/lib/UnitFlow.roc:86-87` (ladder step 1, `UnitFlow.first!`, offline hard-coded `Bool.False`), `cli/lib/ProbeUnit.roc:29-30`, `cli/lib/ProbeSearch.roc:132-133`. |
| E4 | `UnitFlow.first!` (`UnitFlow.roc:78`) probes `Units.missing(ctx.nodes, ctx.facts)`: every node of the closure of the member (`Units.nodes`, here parser AND its dependency roc-lang/unicode) with no fact in the db. With the built-in registry the facts of the closure come from the answer (R-AL8, `Gather.roc:60-66`), so no archive is fetched; unicode has no stored unit fact, so the ladder probes it. `--no-probe` sets `wanted = []` (`UnitFlow.roc:78`): that is why it works. |
| E5 | `ProbeFetch.settle!` (`ProbeFetch.roc:70`): `e.url != ""` is false, so no second fetch. It ends with `Units.did_not_start` (`ProbeFetch.roc:75`), exit 18, `Run the command again`. This is the text seen, and a retry gives the same result: the dir is never made. |
| E6 | No error is swallowed. The text is the Q644 stop of slice 264, as designed. The old text in the slice 264 doc (`not started: NotFound`) is gone; the cause stayed. |
| E7 | The dirs in `packages/` after the run are `6ZUw...` (http) and `7brg...` (basic-cli): both made by `roc check main.roc` of the baseline. Parser (`AQYo...`) is not there either: nothing of Talon fetched any package. (The `.tmp` dir `6ZUw....tmp` of the first smoke run was made by roc, not Talon: see section 6.) |

So the answers to the brief: unicode is in `$entries` of `PickLoop` only if the pick probes it; the failing call is not in `PickLoop`. `Fetch.packages!` is never called for unicode (E1). No curl result, hash check, unbundle or rename exist. This is the slice 264 "KNOWN GAP (a)" (Q-A, slice 265 proposed): it is NOT a transitive-dependency bug of `ProbeFetch`. It hits the main README flow, so it is not a gap to keep.

## 2. Rules broken

| Rule | Break |
| --- | --- |
| CLI R-FE1 | The closure of the chosen result is not fetched before the ladder probes it. |
| Resolution R-AL4, R-PP2 | A unit probe runs on a package that is not in the package cache. |
| CLI R-EC18 / Q644 | Stays correct (the stop is honest), but it is reached on the main path. |
| README quick start | `tln add lukewilliamboswell/roc-parser` on a fresh machine exits 18. |

## 3. Why the tests missed it

| Case | Why it did not see it |
| --- | --- |
| `registry/pf1`, `pf2` (`--dry-run`, closure of 1 node, the fake registry answer) | The probe of the one node runs in `PickLoop`, which fetches. The ladder then finds the fact (the round wrote it) and probes nothing. No case has a closure where the ladder has a node that `PickLoop` did not probe: a dependency of the picked package. |
| `probe/pf10` | Pins the no-URL stop of `ProbeUnit` as the wanted result (comment: "known gap (a)"). It documents the gap, it does not fail on it. |
| `tests/scenarios/add/pf-fresh-home-no-roc` (L3) | Uses `Karakatiza666/roc-semver@0.2.0`: a package with NO dependency, so the transitive case is not there. (Its nightly failure on a855e4c1, run 46690992322, is another thing: exit 0, but `package dirs in the cache` is 2 not 1, and the tree has `default-roc` in `config.toml` and `roc: "nightly-..."` in `main.roc`. It is an expect file to review, not this bug.) |
| L2 fixtures in general | The fake `Fx` gives `NotStarted(NotFound)` for a dir that is not in the tree, but each fixture has the dirs of the ladder nodes. |

## 4. Fix scope (full slice 265, for the code agent after the test review)

| # | Behavior | Rule |
| --- | --- | --- |
| B1 (a) | `UnitFlow.first!` calls `ProbeFetch.fetch!` for its entries before the probes, after `Units.budget` and before the baseline starts. Entries get `url: Units.url_of({ walked, node })` (exists, `Units.roc:71`; use the closure of the member). `offline` and `downloader` come from the request into `UnitFlow.Ctx` (new fields; `Ladder.unit_ctx`, `Ladder.roc:293`). | R-FE1, R-AL4, R-PP2 |
| B2 (a) | `ProbeUnit.node!` (`tln probe`): the URL of the target from the header entry, a `<hash>.tar.zst` file or the project file (R-PB1); the closure from the index or the archives (R-FE1, R-FE4); `ProbeSearch.round!` the same. New URL, `offline` and `downloader` fields in `ProbeUnit.Run` and `ProbeSearch.Run`. | R-PB1, R-FE1, R-FE4 |
| B3 | `--offline`, dir absent BEFORE the round: nothing is fetched, `Fetch.offline_missing`, exit 15 (R-FE7, R-DI12, as `registry/pf3`). A dir that VANISHES after the check of the round (a second listing): the Q644 stop, exit 18 (as `pf12`, `probe/pf10`). Design Q644 now says the fetch of absent dirs is required in every probe path (R-PB1), and R-PB8 says a probe that cannot start exits 18. | R-FE7, R-PB8, R-EC18, Q644 |
| B4 (b) | `LadderJudge.baseline` (and the check and build of the ladder): a baseline that cannot start (`NoFact("not started: ...")`) gets the Q644 text and exit 18 (R-EC18): `the baseline check on <compiler> did not start: <path> does not exist. <fix>.` (the label is a TW24 proposal; the recorded text names a unit check). Same `check_program!` step as `ProbeFetch.settle!`. | R-EC18, R-P3, Q644 |
| B5 (Q645 A, R-BL7) | Before the baseline check, Talon fetches the closure of the CURRENT HEADER that is not in the package cache (the platform and the packages) with its own `Fetch.packages!` (CLI 7.5, R-FE1, R-FE4: `Program(started.program)`), so `roc check` downloads nothing. A download error is a network error, exit 15 (R-EC15), never a hang. `--offline`: no request; a node not in the cache stops the command, exit 15, R-FE7 offline text (R-DI12). `--no-check` skips the fetch with the baseline (R-BL6). `probe.timeout` (R-P5) does not change. Applies wherever the ladder runs a baseline (`init`, `add`, `update`, `verify`). | R-BL7, R-FE1, R-FE4, R-EC15, R-DI12 |
| B6 | A run that has all dirs adds one `list_dirs` of `<pkgs>` only per round (as `PickLoop`). | TW21 |

## 5. Tests (test agent, red first; read each baked `expect` before the hand-off, TW21)

| Layer | Case | Checks |
| --- | --- | --- |
| L2 | `registry/pf13-dependency-not-in-cache` (the README case): `tln add acme/with-dep@^1`. The picked package `with-dep` has a dependency `dep` that `PickLoop` did not probe (no fact for `dep`, no dir in `packages/`). Expected: `curl` and `roc unbundle` for `dep` before the ladder probe; exit 0. Red now: exit 18. | R-FE1, R-AL4 |
| L2 | `ladder/pf14-ladder-dep-offline`: same with `--offline`: exit 15, `is not in the package cache and --offline is set`, no probe. | R-FE7 |
| L2 | `ladder/pf15-ladder-dep-404`: the archive of `dep` gives 404: exit 15, no probe of `dep`. | R-FE10 |
| L2 | `ladder/pf16-ladder-dep-vanishes`: the dir of `dep` is there at the listing and gone at the probe: the Q644 stop, exit 18 (B3 distinction). | Q644 |
| L2 | `ladder/pf17-ladder-all-dirs`: guard, all dirs there: one `list_dirs <pkgs>`, no `curl`. | B6 |
| L2 | `probe/pf18-probe-hash-fetch`: `tln probe <alias>` and `tln probe <file>.tar.zst`, dir absent: fetch first, then the probe. `probe/pf19-probe-offline-absent`: exit 15. `probe/pf10` changes (its comment says so): a vanished dir after a fetch gives one re-fetch, then exit 18. | R-PB1, R-PB2 |
| L2 | `ladder/pf20-baseline-not-started`: the compiler program is gone (baseline cannot start): exit 18, the B4 text, no fact. Old text pinned by no case. | R-EC18, R-P3 |
| L2 | `init/pf23-baseline-offline-cold`: `--offline`, platform not in `packages/`: no request, exit 15, R-FE7 text, no baseline probe. `init/pf24-no-check-no-fetch`: `--no-check`: no fetch, no baseline (R-BL6). | R-BL7, R-DI12 |
| L2 | `init/pf21-baseline-cold-cache`: an app whose platform is not in `packages/`: `Fetch.packages!` (`curl`, `roc unbundle`) for the platform BEFORE the baseline `roc check`; the baseline probe gets no timeout. `pf22`: the platform URL gives 404: exit 15, no baseline probe, no `hangs` text. | R-RC3, Q645 |
| L3 (nightly, NET=1 REAL_ROC=1) | `add/pf-fresh-home-transitive`: fresh home, no roc, `lukewilliamboswell/roc-parser@7.0.0` (has a dependency, roc-lang/unicode): exit 0, the header has `parser`. | R-FE1, R-FE4 |
| L3 | FIX `add/pf-fresh-home-no-roc` expect: the nightly run 46690992322 on a855e4c1 shows `package dirs in the cache: 2` (expect has 1), `default-roc = "nightly-2026-11-03-34bd006"` in `home/.config/talon/config.toml` and `roc: "nightly-2026-11-03-34bd006"` in `project/main.roc` (not in the expect). The expect is wrong. The test agent must bake it from a real `NET=1 REAL_ROC=1` run and read it (TW21): the default-roc and the `roc:` pin are right by R-SO24 and the init rules if a compiler was just installed; confirm against the design, and if unclear it is a question. | TW21 |

## 6. Mutation targets (about 7)

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | `UnitFlow.first!` does not call `ProbeFetch.fetch!` | pf13 |
| M2 | url of the entries stays `""` | pf13, pf15 |
| M3 | `offline` fixed to `Bool.False` | pf14, pf19 |
| M4 | the fetch lists all nodes (no `Units.absent`) | pf17 |
| M5 | `LadderJudge.baseline` keeps the old text | pf20 |
| M6 | B5 fetch after the baseline | pf21 |
| M7 | B5 failure ignored (baseline starts) | pf22 |

## 7. Second finding: `error[internal]: the baseline check hangs ... (no result in 30 s)` on a cold cache

| Fact | Evidence |
| --- | --- |
| The limit is `probe.timeout`, default 30 s: Resolution R-P5 (the budget), R-RC3 ("hang: no result in 30 s. A normal check takes under 2 s"), `cli/lib/Probe.roc:68`. A hang of the baseline is R-P7 (stop, "a compiler fault"), kind `Internal`, exit 1 (`LadderJudge.roc:39`). `tln init` has no `--timeout` flag; the key `probe.timeout` can raise it. | `DESIGN-RESOLUTION.md:292,303,305` |
| A cold first `roc check main.roc` (an empty package cache: roc downloads basic-cli, 89 MB, and its dep http) took 26.1 s here, 0.5 s warm. `research/slice-264b/cold-check-time.sh`. The limit is 30 s, so a slower link crosses it. The smoke test saw it once; the next run passed. | `cold-check-time.sh b` |
| After such a kill, roc leaves `<hash>.<hex>.tmp` in `packages/` (the stray `6ZUw....tmp` of the first smoke run). The retry passed anyway. | `.tmp/smoke-0.0.2/run2/cache/roc/packages` |

The design says "normal check under 2 s" (R-RC3); that was measured with a warm cache (Design Q526 says "1 s with a package that has one dependency and an empty cache", which is for a small package, not for a 89 MB platform).

## 8. Questions (TW17: not decided)

| # | Question |
| --- | --- |
| Q-A (answered, see section 9) | B3: the design owner said a missing dir with `--offline` in `tln probe`, `UnitFlow.first!` and `ProbeSearch` is the Q644 stop (exit 18). `pf3` (PickLoop) and R-BL7/R-DI12 say: absent before the round with `--offline` is R-FE7, exit 15. The doc keeps the split: absent before the round gives 15, vanished after gives 18. R-PB8 says "a probe that cannot start exits 18" without that split. Please confirm the split, or say 18 for `tln probe --offline` (R-PB8 reading). |
| Q-B (answered, see section 9) | B4: the label in the text of a baseline that cannot start (`the baseline check` is not in the recorded Q644 text). |


Q-1 (earlier) is answered: Design Q645, option A (G-C275). Q-2 is answered: the full slice 265. Q-3: kept.


Q-B (old Q-C, the label of a baseline text): answered, see section 9. The old Q-B (which closure rows) and Q-D (texts) are answered by R-BL7: the current header, no new text.

## 9. Answers of the design owner (2026-12-01)

| Q | Answer | Source |
| --- | --- | --- |
| Q-A | `add` ladder unit probe and `tln probe <alias> --offline`: a package ABSENT before the round with `--offline` is exit 15, kind `network`, the R-FE7 text `<name> <version> is not in the package cache and --offline is set (<url>)`. A dir GONE after the fetch (Q644) is exit 18. The split of this doc is right. | CLI R-FE7, R-EC18, Resolution R-PB8 |
| Q-B | Baseline text: `the baseline check of <app path> on <compiler> did not start: <path> does not exist. <fix>.` `<app path>` is the project file as the user gave it. `<fix>` as for the unit check. | CLI R-EC18 |
| Q645 error | A download error of the R-BL7 fetch uses the existing texts (R-FE10 for a 404), exit 15. | R-BL7 |

## 10. Verify results (test agent, 2026-12-01; tests only, no product code)

Run: `tests/commands/run.sh registry/pf13 ladder/pf1 ladder/pf2 probe/pf1` (4 pass, 8 fail), L3 `NET=1 REAL_ROC=1 tests/run.sh add/pf-fresh-home` (1 pass, 1 fail). Every red case was read before the hand-off (TW21): the failing diff is the missing fetch or the old text, not a baked failure.

| Case | Rules | State | Why it fails now (or why it passes) |
| --- | --- | --- | --- |
| `registry/pf13-dependency-not-in-cache` | R-FE1 R-AL4 R-PP2 R-FE4 R-BL7 | RED | The README case: no fetch for dep; exit 18 (Q644 text) in place of exit 0. |
| `ladder/pf14-ladder-dep-offline` | R-FE7 | NOT WRITTEN | Offline, L2 cannot reach a ladder probe of an absent dep: the walk reads the dep header first (`Gather.get!`) and stops with exit 15 and the R-FE7 text. `registry/pf3` pins that result. |
| `ladder/pf15-ladder-dep-404` | R-FE10 R-FE2 R-FE1 | RED | Exit 18 in place of exit 15 `download of acme/dep 1.0.0 failed: 404`. |
| `ladder/pf16-ladder-dep-vanishes` | R-EC18 R-P3 Q644 | RED | No re-fetch after a failed start (exit 18 at once). The stop text is the same. |
| `ladder/pf17-ladder-all-dirs` | R-FE1 R-AL4 R-BL7 | RED (guard after the code) | Only the 2 `list_dirs <pkgs>` lines (unit round, baseline fetch) are missing. After the code it guards M4. |
| `probe/pf18-probe-alias-fetch` | R-PB1 R-PB2 R-FE1 R-FE4 | GUARD (passes) | `tln probe <alias>` already fetches its target. The gap in `tln probe` is pf10 and pf19. |
| `probe/pf19-probe-offline-absent` | R-PB8 R-FE7 R-PB1 | GUARD (passes) | Exit 15 with the R-FE7 text, no fetch, no probe (Q-A answer). |
| `probe/pf10-probe-alias-dir-vanishes` (CHANGED by hand, not UPDATE) | R-PB8 R-EC18 Q644 | RED | The vanished dir needs ONE re-fetch before exit 18. |
| `ladder/pf20-baseline-not-started` | R-EC18 R-P3 R-BL7 | RED | Exit 1 `the baseline check on <id> gave no result: not started: NotFound. Run the command again.` in place of exit 18 and the Q-B text. |
| `ladder/pf21-baseline-cold-cache` | R-BL7 R-FE1 R-FE4 R-RC3 Q645 | RED | No fetch of the platform before the baseline (uses `add`: the L2 `init` world has no small cold-cache run). |
| `ladder/pf22-baseline-fetch-404` | R-BL7 R-EC15 R-FE10 | RED | The baseline runs and passes (exit 0) in place of exit 15 `download of acme/pfx 0.1.0 failed: 404`. |
| `ladder/pf23-baseline-offline-cold` | R-BL7 R-DI12 R-FE7 | GUARD (passes) | `verify --offline`, cold platform: the walk stops first with exit 15 and the R-FE7 text. L2 cannot reach the baseline fetch offline. |
| `ladder/pf24-no-check-no-fetch` | R-BL7 R-BL6 | GUARD (passes) | `--no-check`: 0 probes, no `list_dirs` of `packages/`, no `curl`. |
| `scenarios/add/pf-fresh-home-transitive` (L3) | R-FE1 R-FE4 R-AL4 | RED (nightly, NET=1 REAL_ROC=1) | `tln init`, then `tln add lukewilliamboswell/roc-parser@7.0.0`: exit 18 on roc-lang/unicode 4.3.3. `TALON_NOW=2026-11-29` fixes the compiler to nightly-2026-11-26-890d6c8. With `TALON_NOW=2026-11-06` (older nightly) the registry has the fact and the case passes at HEAD, so the date matters. The expect is the green world (exit 0, header with `parser`, `talon.toml`), composed from the real red run. |
| `scenarios/add/pf-fresh-home-no-roc` (L3 FIX) | R-SO14 | GREEN | Re-baked from a real run: `default-roc` in `config.toml`, `roc:` pin in `main.roc`, `package dirs in the cache: 2` (the dir and the `<hash>.deps` file that roc writes: the count is of `ls` lines, not of dirs). First bake gave exit 124 (case timeout 120 s, baked a failure); reverted with git, re-run with `CASE_TIMEOUT=400` (21 s). |

Proposals for the human review (TW24), all in `rules` of the cases:

| # | Proposal | Cases |
| --- | --- | --- |
| P1 | The baseline fetch of R-BL7 is the first step of the ladder baseline: a `list_dirs <pkgs>` (or the fetch block) before `random` and `copy_tree`. This line is in every ladder case that has a baseline; the old L2 cases will change by it (the code agent re-bakes them by pattern, as in slice 264). | pf13 pf15 to pf17 pf20 to pf22 |
| P2 | The fetch of the ladder dep comes after the baseline prep and before the `.last-use` write. | pf13 pf15 pf16 |
| P3 | The ladder re-fetch after a failed start writes `.last-use` again (same probe step); a `list_dirs <pkgs>` is the check. | pf16 |
| P4 | A baseline that cannot start: one `list_dirs` of the toolchain dir after the unit facts are saved. | pf20 |
| P5 | The doc table says "the baseline probe gets no timeout" (pf21). R-BL7 says the limit does not change. The case keeps `timeout=30`. | pf21 |
| P6 | Label of the platform download error: `acme/pfx 0.1.0`. | pf22 |

Pending: none of the two points. The mutants M1 to M7 of section 6 map to: M1 pf13; M2 pf13 pf15; M3 pf19 has no L2 case (the offline probe stops before the ladder, see pf14); M4 pf17; M5 pf20; M6 pf21; M7 pf22.

## 11. Code agent: result, re-bake patterns, disputes (2026-12-01)

Code: `cli/lib/UnitFlow.roc` (fetch before the unit probes, `Ctx.offline`, `Ctx.downloader`), `Ladder.roc` (`baseline_fetch!`, `judge_baseline!`, `shown_path`), `LadderJudge.roc` (`baseline_unstarted`), `ProbeFetch.roc` (`fetch_needs!`, `program_here!`), `ProbeUnit.roc`, `ProbeSearch.roc`, `ProbeFlow.roc` (URL, offline, downloader), `Start.roc`, `ResolveBase.roc`, `Install.roc`, `InstallWrite.roc` (`cwd`).

| Layer | Result |
| --- | --- |
| check, l0, w0, selftest | pass |
| l2 | 708 pass, 132 fail. All 8 red cases and the 4 guards pass. The 132 are old cases (below) |
| l3 | 99 pass, 1 fail (`compilers/us1-use`, dispute D2) |
| l3 live `NET=1 REAL_ROC=1 add/pf-fresh-home-transitive`, `add/pf-fresh-home-no-roc` | pass, pass |
| fmt | FAIL only on the test fixture `tests/commands/cases/ladder/pf21-baseline-cold-cache/fx/pkgs/pfx_0.1.0.roc` (D3). The code files are formatted |

### Re-bake patterns (old cases, `calls.log` only, 120 cases)

| Pattern | Change | Where |
| --- | --- | --- |
| RB1 | `+list_dirs <pkgs>` before the `random` of a member (the baseline fetch of R-BL7: the header closure is all in cache, so no download). One line for each member that the ladder runs (`run!`, `verify!`, `use!`) | 120 cases (all of the list below) |
| RB2 | `+list_dirs <pkgs>` before the first `.last-use` write or the `probes` of round 1 (the fetch of `UnitFlow.first!`, all dirs there, no download). Only when round 1 has at least one unit probe | 82 of the 120 (the others have no unit probe in round 1) |

The 120: all 132 failing cases of the l2 run, except the 12 of D1. A re-bake with `UPDATE=1` gives RB1 and RB2 only, and every one of the 120 diffs holds only `+list_dirs <pkgs>` lines (checked by script on `.work/logs/l2.log`).

### Manager ruling and final state (2026-12-01)

| Item | Ruling / state |
| --- | --- |
| RB1, RB2 | Accepted. Final run: 132 old L2 cases differ, every diff is only `+list_dirs <pkgs>` lines. RB1 (before `random`, the baseline fetch) in all 132. RB2 (before `.last-use` or `probes` of round 1) in 83 of them. The test agent re-bakes after the final change |
| D1, D2, D3 | Accepted as test-side (fixtures: add the platform or package dirs, or fetch rules; the pf21 fixture header). No code change. The final l2 and l3 runs show no D1 or D2 failure (the test agent had already fixed them); l3 passes |
| D4 | Done. `cwd` (the one `cwd!` of the project search, already in `Install.begin_loose!`) is now in the `start` of `Install.begin!`, `Update.begin!`, and in `ResolveBase.Request` for `add`, `install`, `update`, `upgrade`, `init`, `remove`, `verify`, `roc use`, `roc upgrade`. `Ladder.run!`, `verify!` and `use!` get it, and `shown_path` makes the path relative to it. No new `Fx` call |
| Scope note (closure of the current header) | OPEN QUESTION (TW17), code unchanged: the baseline fetch covers the direct entries of the current header only. See Q-C below |

### Q-C (question, not decided)

R-BL7 says the closure of the current header. At the point of the baseline fetch no command has that closure in memory without a new call:

| Command | What `Ladder` has | Why it is not the current closure |
| --- | --- | --- |
| `add`, `install`, `update`, `upgrade`, `init` | `closures`: the walk of the CANDIDATE header | It has the new or moved packages, not the current ones |
| `remove` | the walk of the header without the removed entries | Misses the entries that go |
| `verify` | the walk with the `replace` pairs | The replaced packages, not the current ones |
| `roc use` | none (`use!` gets no `closures`) | |

Options (the design owner decides): (a) read the headers of the cached direct entries with `read_files!` and walk (new calls: `read_files` lines in every old ladder case, more than `list_dirs`); (b) walk the current header with `ResolveBase.closure!` before the ladder (it reads and fetches archives itself, new calls); (c) keep the direct entries and say so in R-BL7 (a package of the header that has a dependency not in cache is then downloaded by `roc check`).


### Q-C answer and final state (user answer (a), after the manager ruling)

Q-C: the user chose option (a). Before the baseline check: fetch the absent direct entries of the current header, read the `main.roc` of the header packages from the package cache (`read_files!`), fetch each absent dependency, recursively. Each hash once. `--offline` and absent: exit 15 (R-FE7). A 404: exit 15 (R-FE10). Local only, no closure query.

Code: `Ladder.baseline_fetch!` and `Ladder.header_rows!`; pure walk steps `ProbeFetch.unseen` (entries of a parsed header not yet seen) and `ProbeFetch.split_level` (present or gone, by one listing). Calls of one walk: one `list_dirs <pkgs>` (only when the header has a release entry); for each level one `read_files` of the present dirs, then `Fetch.packages!` for the absent ones, then one `read_files` of the new dirs. The listing is not repeated for later levels (a fetched hash counts as seen).

| Layer | Result |
| --- | --- |
| check, l0 | pass |
| l2 | 703 pass, 138 fail. `ladder/pf25-baseline-transitive` passes. All 138 diffs are only `+list_dirs <pkgs>` or `+read_files <pkgs>/<hash>/main.roc ...` lines (script check); no other kind of change |
| l3 | pass |
| l3 live `NET=1 REAL_ROC=1 add/pf-fresh-home-transitive` | pass |

Final re-bake patterns (old L2 cases, 138, `calls.log` only):

| Pattern | Added lines | Cases |
| --- | --- | --- |
| RB1 | `list_dirs <pkgs>` before the `random` of each member | all 138 |
| RB3 | right after RB1: ONE `read_files <pkgs>/<hash1>/main.roc <pkgs>/<hash2>/main.roc ...` for the present release entries of the member header, in header order (platform first). Per extra level of dependencies, a further `read_files` of its present dirs. Absent entries: no read before the fetch; after the fetch block one `read_files` of the new dirs | all 138 |
| RB2 | `list_dirs <pkgs>` before `.last-use` or `probes` of round 1 (unit round) | the cases with a unit probe in round 1 |

pf13, pf15, pf16, pf17, pf20, pf21 (written before RB3) gain RB3 lines too. Dispute: none new. The calls of `ladder/pf25` match the walk as it is.

## 12. Final verify results (test agent, 2026-12-02)

| Item | Result |
| --- | --- |
| `ladder/pf25-baseline-transitive` (Q-C option a, user answer) | Written, red before the code. World: `tln verify`, app header with the platform and known 1.1.0 (both in `packages/`), the `main.roc` of known names dep 1.0.0 that is absent. Expected: listing, one `read_files` of the present entries, the fetch block of dep, one `read_files` of the new dir, then the baseline probe. The `read_files` lines are a TW24 proposal (in `rules`). Green after the code. |
| D1 (12 L2 cases), D2 (L3 `compilers/us1-use`) | Fixed in the fixtures: `packages/895y...` (platform acme/pf 0.1.0) and `7vqc...` (json 2.0.0) added to each given home. The cases keep their meaning (no fetch). |
| D3 | Fixture renamed to `pfx_0.1.0.platform`, references fixed. |
| Re-bake | 138 old L2 cases plus the slice cases with RB3 lines (pf13, pf15, pf16, pf17, pf20, pf21). Before the bake each diff was checked by script: only added `list_dirs <pkgs>` and `read_files <pkgs>/<hash>/main.roc` lines (4 cases use `$WORK/hN` homes: same patterns). After the bake: the raw ancestor-dir lines (`list_dirs /home/...`) were put back to `/tmp/talon-l2`, `/tmp`, `/` in 14 files; no `/home/george` is left in `tests/`; no line was dropped except the 2 lines of the fixed L3 `pf-fresh-home-no-roc` expect. |
