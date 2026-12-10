# 308 Bare `tln upgrade` with a user-channel compiler

Phase: P2. Status: tests (red), reviewed by the user 2026-12-10 (tests, 4 readings and answers accepted). Design: Q718 (readings of TalonRegistry), Q709 (ruling 6). Rules: R-CH15 (changed by Q718), R-PH8, R-RP4, R-CH14, R-CH11, R-SP9, R-UP13.

Reason: with a real reify build (`research/reify-own-pin-e2e/report.md`, bug 1), `tln upgrade`, `tln upgrade semver roc` and `tln upgrade --dry-run` stop with exit 10 `error[no_tuple]: no compiler release is in [toolchain] roc (*)`. Only `tln upgrade roc` takes the user-channel path (`Upgrade.run!`: the user pin is read only when `opts.names == ["roc"]`).

## 1. The rule (Design Q718)

| Item | Rule |
| --- | --- |
| Which runs | Bare `upgrade`, and each name list that contains `roc`, with `--dry-run` or not. The pure test is `NightlyPlan.scope(names).nightly == Free` (it exists, `NightlyplanTest` rows R-SP6, R-SP9, R-UP13) |
| Which compilers | A user-channel build: a fork pin in the app header, `[toolchain] roc = "=<user id>"` in `talon.toml` (a package, or an old app), or no pin and a fork roc on `PATH` (R-PH8) |
| What the compiler part does | Exactly `tln upgrade roc`: the newest build of the same channel, or no change. Same pin writers (header tag, key), same texts |
| Packages | They move as usual, on that build |
| `--dry-run` | The same path, nothing is written |

## 2. Readings of TalonRegistry (confirmed by the user, 2026-12-10, Q718)

Each has a test.

| # | Reading | Test |
| --- | --- | --- |
| 1 | The compiler part runs first. The packages resolve on the build that it selects | `up308-bare-upgrade-pins` (stdout order; the line "jb 1.1.0 was checked on:" names R2, not R1, also in the dry run); `up308-bare-upgrade-path-fork` (only the downloaded R2 logs: jb is checked on R2) |
| 2 | When the newest build is in use, the compiler part prints that nothing changes, and the packages still move | `up308-bare-upgrade-pins` step a2 (`<id> is the newest`, then jb moves); `up308-bare-upgrade-path-newest` (`nothing to change`, no pin, jb moves) |
| 3 | When the compiler part stops (for example exit 19), the run writes nothing | `up308-bare-upgrade-pins` step a6: the table of the channel is only in the project file (R-CH11), exit 19, jb stays 1.0.0, no file changes. Green today (guard), the exit 19 comes before the package part |
| 4 | A name list without `roc` holds the build (R-RP4) | `up308-bare-upgrade-pins` step a3 (`tln upgrade jb`: jb moves, the header pin R1 stays, jb is checked on R1). Green today (guard) |

## 3. The 3 places of the bug

| Place | Case and step | Red today |
| --- | --- | --- |
| 1 App with the fork header pin | `up308-bare-upgrade-pins` a1 (bare), a4 (`upgrade jb roc`), a2 (newest), a8 (dry run) | exit 10 (`... roc (*)`) |
| 2 App or package with no pin and a fork roc on `PATH` | `up308-bare-upgrade-path-fork` (R1 on `PATH`, moves to R2: the header tag, the key); `up308-bare-upgrade-path-newest` (R2 on `PATH`) | exit 10 |
| 3 Package with `[toolchain] roc = "=nightly-reify-..."` | `up308-bare-upgrade-pins` a5 | exit 10 (`... roc (=nightly-reify-2026-11-24-5e1f0a2)`) |

## 4. Tests

All cases are L3 (`tests/scenarios/compilers/`, the real `tln`, fake `roc`, fake GitHub). Reason: the 3 places need the real search for the compiler (`PATH` roc, the store, the download) and the fake HTTP lists. An L2 case would need a `calls.log` of more than 100 lines, which a person cannot write by hand (TW24: the expected files are by hand, never `UPDATE=1`). The fake official list of each case has a newer official nightly (`nightly-2026-12-01-1a1a1a1`): it is no value for a user-channel pin, and it makes the run reach the exit 10 of the real build.

| Layer | Case | Rules | Checks | State |
| --- | --- | --- | --- | --- |
| L3 | `compilers/up308-bare-upgrade-pins` | R-CH15 R-PH8 R-RP4 R-UP13 R-SP9 R-CH14 R-CH11 Q718 | 8 steps. a8 `upgrade --dry-run` (nothing written, packages on R2); a1 `upgrade` (header R1 to R2, jb moves); a4 `upgrade jb roc` (the same); a2 `upgrade` with R2 (`is the newest`, jb moves); a5 `upgrade` on a package with the key `=R1` (key moves to R2, jb moves); a3 `upgrade jb` (R1 stays, jb moves); a6 `upgrade` with a project-only table (exit 19, nothing written); a7 `upgrade` with `>=R1` in talon.toml (exact output: `nothing to change`, then the jb lines; range unchanged, jb moves); a9 `upgrade --json` (one envelope, compiler and packages data); b1 `upgrade roc --json` on a header pin (D4) | red: exit 10 in a8, a1, a4, a2, a5, a7 and a9. a3 and a6 are green (guards) |
| L3 | `compilers/up308-bare-upgrade-pkg-fails` | R-CH15 R-RP4 Q718 D5 | all or nothing: 2 steps (app, package), exit 15 and no write | red: the pin is written, compiler lines printed |
| L3 | `compilers/up308-bare-upgrade-path-fork` | R-PH8 R-CH15 R-CH6 R-CH14 R-DL1 R-RP4 Q718 | PATH roc R1, no pin, store empty: an app (header gets R2, jb moves) and a package (key gets R2, jb moves), jb checked on R2 | red: exit 10 |
| L3 | `compilers/up308-bare-upgrade-path-newest` | R-PH8 R-CH15 R-RP4 Q718 | PATH roc R2 (the newest): `nothing to change`, no pin written (app, package), jb moves | red: exit 10 |
| L0 | none new | R-SP6 R-SP9 R-UP13 | the pure decision is `NightlyPlan.scope(names).nightly == Free`, tested in `NightlyplanTest` (no names, `roc`, `jb roc`, `roc jb parser`, `jb`). The code agent calls it in `Upgrade.run!` in place of `opts.names == ["roc"]`. No new pure function | n/a |

Run: `tests/run.sh up308-` (capped, `TMPDIR` in `.tmp/`). Red output (2026-12-10): 3 of 3 cases fail. Each failing step shows `exit 10` and `tln: error[no_tuple]: no compiler release is in [toolchain] roc (...)` in place of the expected lines. The guards a3 and a6 match.

## 5. Output (proposed, TW24: for the human review)

| # | Text | Where |
| --- | --- | --- |
| O1 | A bare run that moves the compiler and the packages prints the lines of `upgrade roc` (`check: passed`, `build: passed` for an app, the file block, `resolved at ..., <n> probes`), then the lines of the package part (`check: passed`, `build: passed`, the file block with `~ jb: ...`, `resolved at ...`). Each part has its own `resolved at` line. For a package project there is no `build: passed` line. No new text | all 3 cases |
| O2 | `--dry-run`: `dry run: nothing was written` is printed once, at the end (decision D2) | `up308-bare-upgrade-pins` a8 |
| O3 | The newest build: the compiler part prints its line (`<id> is the newest` for a pin, `nothing to change` for a `PATH` roc with no pin) before the package lines | a2, `up308-bare-upgrade-path-newest` |
| O4 | The package part is the existing `upgrade jb` text (the world is the same as the real `upgrade jb` run on the same project) | all |
| O5 | `--json`: one envelope, `data` = `{ "compiler": <data of upgrade roc --json>, "packages": <data of upgrade --json> }` (decision D3). The `compiler` and `packages` objects in the case come from real runs of `upgrade roc --json` and `upgrade jb --json` on the same world. Decision D4: `data.files` lists the file that is written: for a header pin `main.roc` with the old header pin text as `previous`; a key pin lists `talon.toml` with `=<old>`. The real `upgrade roc --json` gives `talon.toml` and `""` for a header pin today, so the `compiler` object of a9 is not a real run of today; it follows D4. The code agent fixes the data of `upgrade roc` too | `up308-bare-upgrade-pins` a9 |

## 6. Decisions of the user (2026-12-10, Design Q718)

| # | Decision | Test |
| --- | --- | --- |
| D1 (was Q308-1) | Bare `upgrade` with `>=<user id>` acts as `upgrade roc`: the compiler part does not move the range (Q619 U2). The packages move as usual | a7. Fact: a real `upgrade roc` on this project gives exit 10 today (the same fault, in the `upgrade roc` path of a `>=<user id>` range). So the text of a7, `nothing to change`, is a TW24 proposal (the text of a held `upgrade roc` with no change). The fix must also make `tln upgrade roc` with `>=<user id>` work |
| D2 | The text is the `upgrade roc` lines, then the package lines. `--dry-run` prints `dry run: nothing was written` once, at the end | a8 |
| D3 (was Q308-2) | `--json`: one envelope, `data = { compiler, packages }` | a9 |

| D4 | `data.files` of `upgrade roc --json` lists the file really written. A header pin: `main.roc` with `previous` = the old header pin text (finding 2) | a9, b1 (red today: `talon.toml` and `""`) |

| D5 | All or nothing (user, 2026-12-10, Q718): when the compiler part succeeds and the package part then fails, the run writes nothing: no header pin, no `talon.toml` key, no lock change. The run gives the failure of the package part | `compilers/up308-bare-upgrade-pkg-fails` (c1 an app, c2 a package; jb 1.1.0 is not in the cache and the download fails, exit 15). Expected: exit 15, the network line, the lines of the compiler part on stdout (the output is printed as the run goes, no hold, user 2026-12-10) and one closing line on stderr, `nothing was written` (TW24 proposal; the network error text does not say it), `tree.diff` with only `projects.json` and the 2 `.last-use` files, no change of c1/main.roc, c2/main.roc, c2/talon.toml. Red today: the pin is written first, and there is no closing line. Texts: no line of `upgrade roc` states a done change (the file block and `~ roc: a -> b` are the plan form, the same as in `--dry-run`; `<id> is the newest` and `resolved at` are facts of the check), so no intent form is needed and `upgrade roc` alone is unchanged. Only the closing line is new |
| D6 | A header pin and a `>=<user id>` range in `[toolchain] roc` together (user, 2026-12-10, Q718): the header pin wins. The header moves, the range stays | `up308-bare-upgrade-pins` step d1 (no change of d1/talon.toml) |

No open question stays. D4: no existing case expects `talon.toml` for a header pin of `upgrade roc --json` (the L3 case `ph8-path-fork-upgrade-roc-json` checks `id` only; `channels/ch15-upgrade` is a key pin, correct).

## 7. For the code agent

1. `Upgrade.run!`: replace `opts.names == ["roc"]` (2 places: `held_user` and `path_held`) by `NightlyPlan.scope(opts.names).nightly == Free`.
2. After the compiler part (`RocUse.upgrade_user!`): do not `return 0`. Print its lines, then go on to the package part (`Update.resolve_with!`) on the build that the compiler part selected (reading 1). With `--dry-run` the build is selected but no pin is written.
3. `tln upgrade roc` with `>=<user id>` gives exit 10 today (D1): fix it in the same path.
3b. When `upgrade_user!` gives `Err`, return its failure and write nothing (reading 3). `Ok(NotPath)` goes on as today.
4. A name list with no `roc` takes the old path (reading 4).
5. Do not edit the tests. Run `tests/run.sh up308-` and `scripts/test.sh l0 l2 l3`.
