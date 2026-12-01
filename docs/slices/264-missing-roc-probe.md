# 264 A unit check starts in a package dir that was never fetched

Phase: P2. Status: scope, 2026-12-01. No tests, no code.
Design ids (given by TalonRegistry): slice 264, G-C274, Design Q644 (open, section 6).
Scope agent: 2026-12-01. Prototype and repro scripts: `research/slice-264/` (`repro.sh`, `with-roc.sh`).

Source: a README check. With a clean HOME and no `roc` on `PATH`:

```text
$ TALON_AUTO_INSTALL=yes tln add lukewilliamboswell/roc-parser        (built-in registry, CI=1)
downloading nightly-2026-11-27-f79ae91 (92.4 MB)
tln: error[internal]: the unit check of roc-lang/unicode 4.3.3 on nightly-2026-11-27-f79ae91 gave no result: not started: NotFound. Run the command again.
exit 1
```

The second run gives the same text. `--no-probe` works.

## 1. The cause is NOT a missing compiler program (the brief guessed (a) and (b); both are wrong)

Evidence (`research/slice-264/repro.sh`, runs in `.tmp/slice-264/r3` and `c1`, `strace -f -e trace=execve,chdir`):

| # | Fact | Evidence |
| --- | --- | --- |
| E1 | The compiler downloads and installs: `curl`, `tar`, `gzip`, `chmod`, then `toolchains/nightly-2026-11-27-f79ae91/roc` runs `check main.roc` (the baseline) and exits 0. | `.tmp/slice-264/r3/strace.txt` lines 1 to 43 |
| E2 | The program of the unit probe is that same `toolchains/<id>/roc` (`Start.Started.program`). It exists and is executable. No `path-roc.json` row is in play (`PATH` has no `roc`; `OnPath` gives `NoCompiler`). | `r3/cache/roc/toolchains/.../roc` |
| E3 | The child never reaches `execve`. The only failed call is `chdir("<cache>/roc/packages/AJfFMmhv...")` = `ENOENT`, exit 127. The dir `<pkgs>/<hash>` is the working dir of the probe (`Units.specs`, `Units.roc:56`). The spawn call turns the `ENOENT` of `chdir` into `NotStarted("NotFound")`, so the text names no path. | `r3/strace2.txt` line 1 |
| E4 | `packages/` has the 2 dirs that `roc check main.roc` itself fetched (the platform and its dep). It has NOT `AJfF...` (roc-lang/unicode 4.3.3) and not the dir of `lukewilliamboswell/roc-parser` (`AQYo9j...`). Talon ran no `curl` and no `roc unbundle` for a package. | `ls r3/cache/roc/packages` |
| E5 | The same failure with a `roc` on `PATH` and an empty cache (`c1`, `with-roc.sh`, runs `roc version` and `roc check main.roc`, then fails at the same `chdir`). So `no roc on PATH` is not the trigger. The trigger is a package dir that is not in `packages/`. (The brief says that a `roc` on `PATH` works: that was a cache that already had the dir. A control with a warm cache was not run: copying the other session's cache was refused by the sandbox.) | `.tmp/slice-264/c1/` |

```mermaid
flowchart TD
    A["add roc-parser, built-in registry (index = Answer)"] --> B["Walk.level! (Walk.roc:46-66)<br/>Gather.facts!"]
    B --> C["Gather.facts! Answer branch (Gather.roc:60-66):<br/>id has an artifact record -> Record, 'no fetch and no read'"]
    C --> D["closure nodes are known, no archive is in packages/"]
    D --> E["PickLoop.round (PickLoop.roc:384-396):<br/>Units.specs, dir = pkgs/hash (Units.roc:56)"]
    E --> F["fx.probes!: spawn with cwd = missing dir<br/>-> NotStarted(NotFound)"]
    F --> G["Probe.classify: NoFact (Probe.roc:120)<br/>Units.results (Units.roc:96): Internal, exit 1, 'Run the command again.'"]
```

| Where | What is wrong |
| --- | --- |
| `cli/lib/Gather.roc:60-66` (with `Walk.roc:46-66`, `ResolveBase.roc:363`, `PickLoop.roc:256`) | With an `Answer` index the facts of a release come from the record. No archive is fetched. That is right for the facts (R-AL8 source 2, R-DI14). But no later step fetches the archives of the nodes that a unit probe will check. |
| `cli/lib/PickLoop.roc:384-396`, `ProbeSearch.roc:126`, `UnitFlow.roc:77`, `ProbeUnit.roc:26` | Each builds `Units.specs` for nodes with `dir` `<pkgs>/<hash>` and starts the probe. None of them checks or fetches the dir. |
| `cli/lib/Units.roc:96` | A probe that did not start is `Internal` with `Run the command again.` The dir stays missing, so the next run gives the same text. The text names no path. |
| `tests/commands/cases/registry/*` | The L2 fixtures have the package dirs already (no case has a closure that is only in the answer), so no case saw this. To be confirmed by the test agent: it lists which fixtures have `packages/<hash>`. |

## 2. Rules

| Rule | Text (short) | Break |
| --- | --- | --- |
| CLI R-FE1 | "All fetches of the chosen closure start at once." With a registry the facts come up front, the fetch is still done. | The unit probe of a closure member runs with no fetch of that member. |
| CLI R-FE4 | `roc unbundle` runs with the selected compiler, else the newest installed, else `roc` on `PATH`. With none: Resolution 13, R-SO14, R-SO23 (a required download, R-DL2). | New code must use it. Here the compiler is already started by `begin!`, so the fetch uses `Program(started.program)`. |
| Resolution R-AL4, R-PP2 | One unit probe for each (hash, roc) pair with no fact, run on the package in the package cache. | Same as R-FE1. |
| Resolution R-P3 | A probe that did not start gives no fact. | Stays true. The text and the kind are Q644. |
| Resolution R-SO14, R-SO19, R-SO22, R-SO24, R-DL2, CLI R-NI5 | A selected or picked compiler that is not installed is a required download, with consent (`TALON_AUTO_INSTALL`). | Already right: E1 shows the download and the start. No change. |
| CLI R-EC18 | `no roc on PATH` is exit 18 only in P0. | Not broken. The brief's reading of this bug as a P2 `NoCompiler` is wrong. |

## 3. Behaviors (scope for the code agent)

| # | Behavior | Rule |
| --- | --- | --- |
| B1 | Before a round of unit probes starts, the nodes of the round whose `<pkgs>/<hash>` is not in `packages/` are fetched: one `Fetch.packages!` for all of them (R-DA5: up to 8 at once), `unbundler: Program(started.program)` (the compiler that starts the probes, R-FE4 first row of the order), `offline` and `downloader` from the request. Only the nodes that a probe will run (after `Units.budget`) are fetched (R-P5: a download is for a probe that can start). Same step for `ProbeSearch`, `UnitFlow.first!` and `ProbeUnit.node!`. | R-FE1, R-AL4, R-PP2 |
| B2 | `--offline`: a node not in `packages/` is skipped by the pick (slice 263, R-IX6) and fetched by no probe. A probe round never fails on a missing dir when `--offline` is set. Where a node of the closure of the member is missing offline, the failure is `Fetch.offline_missing` (exit 15), never `Internal`. | R-FE7, R-IX6 |
| B3 | A fetch failure (404, hash, network) is the failure of the fetch (`Fetch.download_failed`, exit 15 or 16), as `Gather.get!` gives it. No probe starts for the nodes that failed. | R-FE2, R-FE10 |
| B4 (Q644 C, answered) | A probe that cannot start (`NotStarted`) after B1: find the missing path (one call, only after the failure). A missing PACKAGE dir: fetch it again once (B1 step, same program), start the probe again; a second failure, or a missing compiler program (no retry): `Environment`, exit 18, text `the unit check of <label> on <compiler> did not start: <path> does not exist. <fix>.` (recorded by the design owner, with fix `Run "tln cache clean --toolchains <id>" and the command again` for a program, else `Run the command again`), no R-P3 fact. Applies to `Units.results`, `LadderJudge`, `ProbeUnit`. | R-P3, Q644 |
| B5 | The fetch adds no call to a run that has all dirs (the common run): no `read_dir!` more than one for the listing that `Fetch.packages!` already makes. The L2 fixtures that have all dirs keep their `calls.log` files. | TW21 |

No new output text for B1 to B3 (the texts exist). The `data` fields do not change.

## 4. Tests (the test agent writes them, red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `cli/lib/Units.roc`: `Units.absent({ nodes, listing })` gives the nodes with no dir in the listing of `packages/`, in the order of `nodes` (a new pure function, stub `crash "todo"`) | R-FE1, R-AL4 |
| L2 | `tests/commands/cases/registry/pf1-closure-not-in-cache`: `add` with an `Answer` index, the closure members are not in `packages/`, a compiler is installed. Expected: one `Fetch.packages!` round (the `curl` jobs, then `roc unbundle` with the toolchain program), then the unit probes with a working dir that exists. Exit 0. Red now: the first probe has `NotStarted(NotFound)` and exit 1. | R-FE1, R-FE4, R-PP2 |
| L2 | `pf2-no-compiler-closure-not-in-cache`: the same, with no compiler installed and none on `PATH`, `TALON_AUTO_INSTALL=yes`: the compiler download (R-DL2), then the fetch, then the probes. Exit 0. This is the README case. | R-SO14, R-SO24, R-FE4, R-DL2 |
| L2 | `pf3-offline-closure-not-in-cache`: `--offline`, a node of the closure is not in `packages/`. Expected: exit 15 `is not in the package cache and --offline is set`, no probe starts, no `Internal`. | R-FE7, R-IX6 |
| L2 | `pf4-closure-fetch-404`: a closure member gives 404. Expected: exit 15 with `Fetch.download_failed` (R-FE10), no probe for that member. | R-FE10, R-FE2 |
| L2 | `pf5-closure-in-cache` (guard): all dirs exist. `calls.log` has no `curl`, no `unbundle`. The case may be an old case: the test agent names the one that fits. | B5 |
| L2 | `probe/*` and `ladder/*`: one case for `tln probe` (`ProbeUnit.node!`, no `--range`) and one for `ProbeSearch` with a hash that is not in `packages/`: the fetch happens first. | R-PB2, R-PB3 |
| L3 | `tests/scenarios/add/pf-fresh-home-no-roc`: fresh HOME, no `roc` on `PATH`, fake release server, `TALON_AUTO_INSTALL=yes`. Exit 0, the header has the new entry. (Needs the real-roc nightly run for the real unbundle: the fast set uses the fake compiler.) | R-FE4, R-SO14 |

TW21: the test agent reads each new expected file (`exit`, `stdout`, `calls.log`) before the hand-off. A baked `exit 1` with the text `not started: NotFound` is a wrong case.

## 5. Mutation targets (`scripts/revert-check.sh`, only the tricky ones, about 5)

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | B1 fetch step removed from `PickLoop` (the round starts the probes at once) | pf1, pf2 |
| M2 | The fetch lists all nodes, also those with a dir (no `Units.absent` filter) | pf5, B5 guard |
| M3 | The fetch step runs before `Units.budget` (it fetches nodes that no probe will check) | an L2 case with `probe.max` 1 and 2 nodes (the test agent adds `pf6-budget-cut-no-extra-fetch`) |
| M4 | `unbundler: Choose(...)` with `Stop` instead of `Program(started.program)` | pf2 (no compiler, so exit 18) |
| M5 | `offline` not passed to the fetch (B2) | pf3 |
| M6 | A failed fetch is ignored and the probe starts | pf4 |
| M7 | B4: no re-fetch of a missing package dir | the package re-fetch case (blocked, section 9) |
| M8 | B4: the re-fetch also for a missing compiler program | pf9 (no `curl`, no install after the failed probe) |
| M9 | B4: the package dir is fetched more than once | the package re-fetch case (blocked, section 9) |
| M10 | B4: a missing program gives exit 1 `Internal` or no path | pf9 |

## 6. Questions (stop until answered)

### Design Q644 (ANSWERED by the user, 2026-12-01: option C): a probe that cannot start after the fetch, and the text "Run the command again."

State. After B1 a unit probe or a baseline check can still end `NotStarted(NotFound)`: the package dir was deleted by `tln cache clean` or by another process between the fetch and the start, or the program of the compiler was deleted (a `toolchains/<id>/` dir whose `roc` is gone, an old `link-` target, a `path-roc.json` row that is stale: rank 7 file removed). The design has no rule for a SELECTED compiler whose program does not exist, and no rule for the text. Today (`Units.roc:96`, `LadderJudge.roc:41`, `ProbeUnit.roc:76`) the result is `Internal`, exit 1, with `Run the command again.` That sentence is wrong when nothing changes between runs (E3: the same text after the second run), and the text names no path.

| Option | What | Effect |
| --- | --- | --- |
| A | `NotStarted` with a missing program or dir is kind `Environment` (exit 18). The text names the path: `the unit check of <label> on <compiler> did not start: <path> does not exist. <fix>.` where `<fix>` is `Run "tln cache clean --toolchains <id>" and the command again` for a program, and `Run the command again` (the fetch makes the dir) for a package dir. No R-P3 fact. | One honest text per cause. The code needs a check of which path is missing (one `exists` call after the failure only, never on the normal path). |
| B | Same exit 1 and kind `Internal`, but the text names the path and drops `Run the command again.` | Smallest change. The exit code still says "tln bug" for a broken cache. |
| C | A does a second try: the missing package dir is fetched again once, a missing program is installed again (R-DL2 consent, R-SO22), then A on the second failure. | The most helpful. It re-downloads a compiler that a user deleted on purpose, and it needs a consent rule for that. |

Recommendation: A for the text and the exit code (Environment is the kind of R-EC18 and `cannot make the temp dir`). Take C only for the package dir (it is a fetch of a known hash, R-FE1, no consent needed), not for the compiler. The `Run the command again.` sentence stays only where a second run can change the result (a budget cut, a hang). Until the human answers, B4 does not change the text. Ask the design owner to add Q644 to Design 9.

No other question: the missing fetch of B1 to B3 follows R-FE1, R-FE4 and R-AL4 without a choice. The brief's case (a) (stale `path-roc.json` row, R-SO9) was checked: the repro has no row in play (E2), so it is not this bug.

Answer of the user (option C): a probe that still cannot start after the fetch is kind `Environment`, exit 18, and the text names the missing path (Q644 option A text, a TW24 proposal). For a missing PACKAGE dir only, Talon fetches it again ONCE (a known hash, no consent) before it stops. No retry for a missing compiler program. "Run the command again." stays only where a second run can change the result (a budget cut, a hang).

## 7. Out of scope

| Item | Why |
| --- | --- |
| `Help.version`, `cli/lib/Help.roc` and the test-expect edits of the other agent | Not this slice. |
| `OnPath.roc` and the rank 7 rules | Not involved (E2). |
| The `--no-check`/`--no-probe` paths | They start no unit probe, so they work (as the brief says). |
| A change of the closure answer or of the registry | The answer is right: it gives facts, not archives. |
| KNOWN GAP (a), from the design owner: the fetch of an absent package dir in `UnitFlow.first!`, `ProbeUnit.node!` (`tln probe`) and `ProbeSearch` | The design requires it (R-PB1: the URL of the target comes from the header entry, a `<hash>.tar.zst` file or the project file; the closure from the index or the archives as in R-FE1, R-FE4; with `--offline` nothing is fetched and a missing dir goes to the Q644 stop, exit 18). Until then these paths give the Q644 stop only (Q-A of section 8). Slice 265 (proposed, docs/slices/PLAN-P2-CLI.md, status open). |
| KNOWN GAP (b), from the design owner: `LadderJudge.baseline` keeps its old text | A gap against R-EC18 (Q644 covers baseline checks and builds). No test pins the old baseline text. Slice 265 (proposed, docs/slices/PLAN-P2-CLI.md, status open). |

## 8. Disputes (from the code agent)

Code agent, 2026-12-01. Code: `cli/lib/ProbeFetch.roc` (new), `Units.absent`, `Units.unstarted`, `Units.did_not_start`, `Units.url_of`, `PickLoop.probe_round!`, `UnitFlow.first!`, `ProbeUnit.node!`, `ProbeSearch.round!`. `registry/pf1 pf2 pf4 pf6 pf7 pf8` pass.

| # | Case | Dispute | Reason |
| --- | --- | --- | --- |
| D1 | `registry/pf5-closure-in-cache`, `pf3-offline-closure-not-in-cache`, `pf9-compiler-program-missing` (and every old case with a unit probe in `PickLoop` whose dirs are all there) | The expected `calls.log` has no `random` and no `list_dirs` of `<pkgs>` before the first probe. | pf1 and pf5 have the same calls up to the first probe. The only difference is the given dir, and the only call that can show a dir is `list_dirs!` (or a `read_files!`). So no code can fetch in pf1 and make no call in pf5. The step that gives pf1 is `Fetch.packages!` for the URLs of the round: `random`, then ONE `list_dirs` of `<pkgs>`, a download only for a dir that is missing (that is the one listing of B5). The actual extra lines are `random` and `list_dirs <pkgs>` before `probes 1`. pf3 gets the same two lines. The test agent must bake them in (pf5 keeps its M2 meaning: no `curl`, no `unbundle`, no `programs`). |
| D2 | `registry/pf9-compiler-program-missing` | The expected log has no `list_dirs <pkgs>` after the failed probe. | After a probe that did not start, the code does not know the cause. It lists `<pkgs>` first (pf7 needs exactly this one call, and no list of the toolchain dir). The package dir is there, so it then lists the dir of the program (pf9). pf7 and pf9 cannot both be exact with one fixed order: the extra line is `list_dirs <pkgs>` before `list_dirs <toolchain dir>`. |

Questions (TW17), not decided:

| # | Question |
| --- | --- |
| Q-A | B1 says the same fetch step runs in `UnitFlow.first!`, `ProbeSearch` and `ProbeUnit.node!`. These 3 places have no URL of the node, no `--offline` and no downloader (`UnitFlow.Ctx`, `ProbeUnit.Run`, `ProbeSearch.Run` have none; `tln probe <hash>` has a hash only). Only the Q644 stop (exit 18 with the path, no R-P3 fact) is done there. The fetch before the probe, and the second fetch, are done in `PickLoop` only. Design owner: which field gives the URL and the offline flag for these 3 places (a new field of `UnitFlow.Ctx` / `Run`)? `Units.url_of` (the URL of a node in a closure) is ready. |
| Q-B | `LadderJudge.baseline` with `NoFact("not started: ...")` (a baseline that cannot start) is not changed: Q644 names `LadderJudge`, but no case pins the text, and the label `the baseline check` is not in the recorded text. |

TW24 proposals: (1) after a fetch, one `read_files!` of `<pkgs>/<hash>/main.roc` for each package that was fetched (pf1 pins it; the result is not used); (2) the check order after a failed start: `<pkgs>` first, then the dir of the program; (3) `.last-use` is written before the fetch (pf1 pins it), and the probes of `PickLoop` start with `fx.probes!` (no second `.last-use`).

## 9. Verify results

Test agent, 2026-12-01. Tests (red), no product code. Run: `tests/commands/run.sh registry/pf` (2 pass, 4 fail), `tests/run.sh pf-fresh` (1 skipped).

| Case | Rules | State | Why it fails now (or why it passes) |
| --- | --- | --- | --- |
| `registry/pf1-closure-not-in-cache` | R-FE1 R-FE4 R-PP2 R-AL4 R-FE2 | RED | No fetch round: no `curl`, no `unbundle`. The first probe has `NotStarted(NotFound)`: exit 1, `not started: NotFound. Run the command again.` |
| `registry/pf2-no-compiler-closure-not-in-cache` | R-SO14 R-SO24 R-DL2 R-FE4 R-FE1 | RED | The compiler downloads and starts (as expected), then the same `NotStarted(NotFound)`, exit 1. |
| `registry/pf3-offline-closure-not-in-cache` | R-FE7 R-IX6 | GUARD (passes now) | `--offline` uses no closure answer, so an `Answer` index and `--offline` never meet in L2. The case has a dependency that is not in packages/: exit 15 `is not in the package cache and --offline is set` (read of the header by `Gather.get!`). It pins that the probe step must not turn this stop into `Internal`. Mutant M5 has no case (see section 8 note). |
| `registry/pf4-closure-fetch-404` | R-FE10 R-FE2 | RED | No fetch, so no 404: exit 1 `NotStarted(NotFound)`, not exit 15 `download of acme/known 1.1.0 failed: 404 (...)`. |
| `registry/pf5-closure-in-cache` | B5 R-FE1 | GUARD (passes now) | All dirs are in packages/: no `curl`, no `unbundle`, no `programs`. Fails the mutant M2 only. |
| `registry/pf6-budget-cut-no-extra-fetch` | R-P5 R-FE1 R-UP7 | RED | No fetch of known; first probe `NotStarted(NotFound)`: exit 1, not exit 12. Round 2 has the dep node that the budget cuts: it must not be fetched. |
| `scenarios/add/pf-fresh-home-no-roc` (L3, tags `net real-roc`) | R-FE1 R-FE4 R-SO14 R-DL2 | NOT RUN | Skipped in the fast set (needs `NET=1 REAL_ROC=1`: the real compiler, the real registry). Written, never run. The expected files are by reasoning (copy of `registry/rn2-add-closure` for the header lines). |
| L0 `Units.absent` | R-FE1 R-AL4 | STAGED | `research/slice-264/UnitsAbsent.expect.roc.txt`: the test agent may not edit `cli/`, so the stub and the append to `tests/unit/UnitsTest.roc` are not applied. On a scratch copy with the stub the block compiles and fails (`crash "todo"`). |

TW21 (read): the expected files of pf1, pf2, pf4, pf6 are the files of the green world. The tail of each was made by running the same case with the package dirs given (the code before the slice), then the fetch block was put before the first `probes` line. The fetch block (order: `random`, `list_dirs` packages, `programs`, `make_dirs`, one `curl` job, one `unbundle` job with the program of the toolchain, `rename`, `delete`, `read_files` of the new `main.roc`) is a PROPOSAL of the test agent (TW24): it has no `list_dirs` of toolchains and no `path_roc` call, because the unbundler is `Program(started.program)` (R-FE4). The text of pf4 `download of acme/known 1.1.0 failed: 404 (...)` is `Fetch.download_failed` with the label of the unit text, also a proposal.
| `registry/pf9-compiler-program-missing` | R-P3 R-FE4 Q644 C | RED | Exit 1 `[internal] ... not started: NotFound. Run the command again.`; expected exit 18 with the path of the program, no retry. The text is the recorded one; only the `list_dirs` call is a proposal (TW24). |

| `registry/pf7-package-missing-refetch-fails` | R-P3 R-FE1 R-FE2 Q644 C | RED | No fetch: exit 1 `NotStarted(NotFound)`. Expected: fetch, probe 1 does not start (the dir vanishes), one re-fetch, probe 2 does not start, exit 18 with the path and `Run the command again`. |
| `registry/pf8-package-missing-refetch-ok` | R-P3 R-FE1 R-FE2 Q644 C | RED | Same start; expected: one re-fetch, probe 2 passes, exit 0 as pf1. |

New fixture form (slice 264, `tests/commands/FakeJobs.roc`, `FakeFx.roc`): a first field of `fx/units` can be `<hash>#<n>` or `<hash>:<compiler>#<n>`. The row answers only the n-th unit probe of that hash (n from 1, counted over the `probe` lines with `/packages/<hash> ` and ` check ` in `calls.log`, all runs of the case). It wins over the rows with no `#`. The code `vanish` deletes the package dir from the fake tree and gives `NotStarted("NotFound")` (another process removed the dir). Old rows have no `#`: they are unchanged. In pf7 and pf8 the `list_dirs` of packages/ after a failed probe, and the lack of a second `.last-use` write, are proposals (TW24).

B4 / Q644 (old note, before the answer): no expect pins the text or the exit code of a probe that cannot start after the fetch.

### Manager ruling (2026-12-01) and the change of the code agent

| Item | Ruling |
| --- | --- |
| D1 | Accepted, with a change: the round does ONE `list_dirs <pkgs>` first, `Units.absent`, and `Fetch.packages!` only when a dir is absent (`ProbeFetch.fetch!`). A round with all dirs there adds only that one `list_dirs`, no `random`. Done. |
| D2 | Accepted: after a failed start, `<pkgs>` first, then the dir of the program. The test agent re-bakes pf9. |
| TW24 `read_files` of `main.roc` | Rejected, removed. `Fetch.packages!` does not need it. |
| `.last-use` order | Accepted (before the fetch). |
| Q-A | Accepted for this slice: only the Q644 stop in `UnitFlow`, `ProbeUnit`, `ProbeSearch`. The fetch there is a later slice (design owner asked). |
| Q-B | Out of scope, unchanged. |

Cases whose `calls.log` change, by pattern (l2: 734 pass, 92 fail; `scripts/test.sh l0 l2` with `TEST_TIMEOUT=400`; no other difference exists in any failing case):

| # | Pattern | Cases |
| --- | --- | --- |
| P1 | One line `list_dirs <pkgs>` is added right before `probes N` of the first unit round of `PickLoop` (after `.last-use`). No `random`. The 83 old cases and pf3, pf5 (guard), pf9 | about 85 cases with a unit probe round in the pick (`upgrade/ur8-exclude-nightly`, `channels/ch07-*`, ...). Run `tests/commands/run.sh` and take the FAIL list |
| P2 | Same line, but a fetch follows: the log has `list_dirs <pkgs>`, then `random`, `list_dirs <pkgs>`, `programs`, ... (the fetch block of `Fetch.packages!`: 2 `list_dirs` in all), and no `read_files <pkgs>/<hash>/main.roc` after the `delete` of the temp dir | pf1, pf2, pf4, pf6, pf8 (first round), pf7 (first round) |
| P3 | The re-fetch of pf7 and pf8 after a failed start: `list_dirs <pkgs>` (the check), then `random`, `list_dirs <pkgs>`, `programs`, ... as now (the code lists once for the check and calls `Fetch.packages!` for the absent hash), no `read_files` of `main.roc` | pf7, pf8 |
| P4 | A failed start with a package dir that is there: `list_dirs <pkgs>`, then `list_dirs <toolchain dir>` (D2); pf9 has the first-round `list_dirs <pkgs>` of P1 too | pf9 |
