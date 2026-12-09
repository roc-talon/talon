# 303 An installed user-channel build in the lookups of 3 commands

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-09. Type: bug fix. Rules: R-FE4, R-CH5, R-CH13, R-SO14, R-SO22, R-CH7, R-PB3.

Reason: slice 300 fixed `Proxy.roc` (`Launch.toolchains_all!`). The follow-up of slice 300 named more files that use `Launch.toolchains!` (official builds only). A user-channel build (id like `reify-nightly-2026-11-30-dcc7c46`, a build of a table `[channels.<name>]`) must be found by each lookup that selects or names an installed compiler (R-CH5, R-CH13).

## 1. Scope

The test agent read each site and ran it. Result:

| Site | Command | Result of the run (the real `tln`, dev build, 2026-12-09) | Test |
| --- | --- | --- | --- |
| `Fetch.roc` `program_of!` (about line 345) | `install`, `add`, `update`, `init`, `patch`, `path`, tool flows | WRONG. `default-roc` is an installed user build U and an official build O is installed: `roc unbundle` runs with O (row 2), not with U (row 1 of R-FE4). With U only, and no `roc` on `PATH`: `Fetch.unbundler` gives `Err(NoCompiler)`, and `none: Download` asks for the official list (a needless download request). `--frozen` shows it as exit 2 in the case (no list route), a real run would download. | `compilers/px11-fetch-user-unbundler` |
| `ProbeFlow.roc` `ranged!` (about line 336) | `tln probe <name> --range`, the unbundle part | WRONG. Same fault: O unbundles, not U. | `compilers/px12-probe-range-user-unbundler` |
| `ProbeFlow.roc` `ranged!` | the range candidates (`ProbeSearch.run!`) | CORRECT today. They must stay official only (R-PB3, R-CH7). The fix must not pass the user builds to `ProbeSearch`. | `compilers/px13-probe-range-user-not-candidate` (control, green) |
| `PublishFlow.roc` `bump!` (about line 329) | `tln publish`, no `--yes`, no `--probe-downloads` | WRONG. `default-roc` = installed user build: the note says "the compiler <id> is not installed (pass --probe-downloads to install it)", and no `roc bump` runs. | L2 `publish/pu31-default-roc-user-installed` |
| `RocManage.roc` `default_flow!` (about line 180) | `tln roc default <unique prefix of a user id>` | A unique prefix is CORRECT: `RocInstall.offer_noted!` finds the installed build (`Present`), the default is written, the output is the output of an official id. An ambiguous prefix of 2 user builds is a FAULT (part 303b, section 8). | none |
| `NightlyFlow.roc` `known!` (about line 125), `tln upgrade roc` | user pin R1, R2 and R3 of the channel installed (R3 fails the check) | CORRECT. The pin moves to R2, with no download and no size line, with and without `--probe-downloads`. Dropped. | none |
| `NightlyFlow.roc` `movable!` (about line 66), `tln upgrade <name>` | a held move of the nightly with a user pin | WRONG (part 303b, section 8): the user ruling of Design Q709 says a newer installed build of the same channel is a value. | `compilers/px15-upgrade-user-movable` (red), `compilers/px16-upgrade-other-channel-not-movable` (guard, green) |

The user decision of slice 300 stays: ranks 4 and 6 and ranks of the range search cannot pick a user build (`Pin.admits`, `Pin.selectable`). Only a build that is already selected by id (rank 6 `default-roc`, `ROC_TOOLCHAIN`, `+<id>`, a pin) counts as installed.

## 2. Rules

| Rule | Text (short) | Used by |
| --- | --- | --- |
| R-FE4 | The program of `roc unbundle`: 1. the selected compiler (when it is installed, any kind of id), 2. the newest installed, 3. `roc` on `PATH`, 4. R-SO14 | px11, px12 |
| R-CH5, R-CH13 | The id of a user build is the dir name of `toolchains/` and the value of `default-roc`, `ROC_TOOLCHAIN`, `+<id>`; an installed user build is found by id | px11, px12, pu31 |
| R-SO14 | A compiler to download is picked only when no rank selects one | px11 (run 2) |
| R-SO22 | A held or run compiler that is not installed is a required download at the first probe | pu31 |
| R-CH7, R-PB3 | The range search probes official candidates only | px13 |
| R-PU39, R-PUB4 | The API check of `publish` never stops the publish; the bump check runs on the selected compiler | pu31 |

## 3. Tests

| Layer | Case | Checks | State |
| --- | --- | --- | --- |
| L3 | `tests/scenarios/compilers/px11-fetch-user-unbundler` | R-FE4 R-CH5 R-CH13 R-SO14. Run 1: U and O installed, `default-roc` = U, `tln install --frozen` fetches the package `greet` (loopback URL): U unbundles. Run 2: U only, `PATH` has no `roc`: U unbundles, no request for the official list, exit 0 | red |
| L3 | `tests/scenarios/compilers/px12-probe-range-user-unbundler` | R-FE4 R-CH7 R-CH13 R-PB3. `tln probe greet --range`, U and O installed, `default-roc` = U: U unbundles, O runs the one unit check | red |
| L3 | `tests/scenarios/compilers/px13-probe-range-user-not-candidate` | R-PB3 R-CH7 R-CH13 (control). The package is in the cache, U and O installed: only O runs a check, U gets no call | green now, must stay green |
| L2 | `tests/commands/cases/publish/pu31-default-roc-user-installed` | R-PU39 R-PUB4 R-CH5 R-CH13 R-SO22. `default-roc` = installed U: the `roc bump` probe runs with U, no note | red |

### 3.1 Red output (the real `tln` of this tree, capped, 2026-12-09)

| Case | Actual output (pre-fix) | Why it is the right red |
| --- | --- | --- |
| px11 run 1 | `nightly-2026-10-09-258ab27 unbundle` (expected `reify-nightly-2026-11-30-dcc7c46 unbundle`) | row 2 picks O, because `toolchains!` has no U |
| px11 run 2 | `exit 2`, stderr `tln: error[usage]: no GitHub repository roc-lang/nightlies (a private repository needs a token)`, http.log has `GET /api/repos/roc-lang/nightlies/releases?per_page=100 404` | no compiler found, so `none: Download` asks for the official list (the case has no route: 404) |
| px12 | `nightly-2026-10-09-258ab27 unbundle` (expected `reify-nightly-2026-11-30-dcc7c46 unbundle`), all else equal | same cause; the rest of the run (range, check on O) is correct |
| pu31 | stderr `note: no API check: the compiler reify-nightly-2026-11-30-dcc7c46 is not installed (pass --probe-downloads to install it)`; no `canonical`, `write_atomic .last-use`, `probes 1` calls | the bump check does not see U |

## 4. Output (proposed, TW24, R-OUT2)

| Item | Proposal |
| --- | --- |
| No new text | Each fix gives the output that the same command gives for an official build. The expected files copy it: the `install --frozen` line `the header satisfies talon.toml`, the `probe --range` lines of `px13`, the silent bump check of `pu20-bump-pass`. |
| px11, px12 | The expected `tree.diff` has no `.last-use` file for U: `Launch.program!` does not touch it (a proposal: the run is only an unbundle). The expected `http.log` of px11 has the 2 fetches of `greet` and no list request. |
| pu31 | The expected `calls.log` is the log of `pu20-bump-pass` with the id of U, and `.last-use` of U written, with 3 `list_dirs <cache>/toolchains` calls (`ResolveSelect.listed!`, the bump check, `Start.run!`), not 2: `default-roc` is set, so the bump check runs its own list (rank 6 is not the newest-installed case, as in `pu20`). |

## 5. Questions (TW17)

| # | Question | Effect |
| --- | --- | --- |
| Q1 | ANSWERED (coordinator, 2026-12-09): R-SC10 already says it. It is a fault, tested by px14 (section 8). | none |
| Q2 | ANSWERED (user ruling, Design Q709 is coming from TalonRegistry): a newer installed build of the same channel is a movable value, a build of another channel never. Tested by px15 and px16 (section 8). | none |
| Q3 | Known open question (not tested): a fork tag in the app header of a tool (`tool install`, `tool update`, `x`). | No test. |

## 6. Other sites (not checked)

Same follow-up of slice 300, and found by `grep`: `ToolBuild.roc:223`, `HeldRoc.roc:19, 32`, `ProbeFlow.roc:79` (`bare!`, no project), `Fetch.roc` row doc, `RocLink.roc:73` (R-LK2 compares names, own rule), `GitDefault.roc:36` (git ids only, correct). The code agent reads each and reports; `ToolBuild` is the likely next fault (the tool build selects its compiler as `tln x`).

## 7. Verify

To do by the code agent: the 4 cases pass, `scripts/test.sh l0 l2 l3` pass, `scripts/rules.sh` shows the ids.

## 8. Part 303b (user ruling, 2026-12-09)

| Case | Layer | Rules | Checks | Pre-fix output | State |
|---|---|---|---|---|---|
| `compilers/px14-default-user-ambiguous` | L3 | R-SC10 R-SC5 R-CH5 R-CH13 | `tln roc default reify-nightly-2026-11`: 2 installed user builds match. Expected: exit 2 and stderr `tln: error[usage]: reify-nightly-2026-11 matches 2 compilers: reify-nightly-2026-11-24-5e1f0a2, reify-nightly-2026-11-30-dcc7c46. Use a longer prefix or the full id.` (the text and the exit of the official case `mg1-manage`). The config is not changed. | stderr `tln: error[usage]: unknown compiler channel reify-nightly-2026-11. Add it: tln roc channel add reify-nightly-2026-11 <URL>`. The exit (2) and the stdout agree. | red |
| `compilers/px15-upgrade-user-movable` | L3 | R-RP4 R-SP16 R-SP23 R-SP24 R-CH5 R-CH13 R-CH15 R-UP13, Design Q709 | `tln upgrade jb --allow-moves`, pin R1 = `nightly-reify-2026-10-09-9d9d9d9`, R2 (`reify-nightly-2026-10-10-0e0e0e0`, same channel, newer) installed. The nightly is a movable value: core 1.2.0, jb 1.1.0, pin R2, 9 probes, exit 0. | exit 10, stderr `tln: error[no_tuple]: no tuple works: the releases of lib, core, jb, pf do not fit together (R-C2, R-C3)`, nothing written, no run on R2 | red |
| `compilers/px16-upgrade-other-channel-not-movable` | L3 | R-RP4 R-CH9 R-CH13 | The same world, but the newer installed build is `other-nightly-2026-10-10-0e0e0e0` (another channel, its table is in `config.toml`). It is never a value: exit 10, same stderr, nothing written, no run on it. | the same as the expected output | green now, stays green |

Why the right red for px15: the held move needs the nightly to move (core 1.2.0 fails on R1 only), and `NightlyFlow.movable!` lists the official builds only, so R2 is no value and no tuple exists. The pre-fix run does not touch the store of R2.

How the expected files of px15 were made (no hand guess of the counts): the same world was built with official ids (an L3 twin outside the repo, `.tmp/s303/compilers/px15-twin`, built from the L2 world of `commands/upgrade/ur6-moves` run 2). It passes today: exit 0, 9 probes. Its `expect/` files were copied and the ids written as in the case `ch15-header-pin-upgrade`.

TW24 proposals of 303b:

| Item | Proposal |
|---|---|
| The `~ roc:` line, the `(held)` line and the header | The tag text (`nightly-reify-2026-10-10-0e0e0e0`), as in the case `ch15-header-pin-upgrade`. The compiler runs and the store use the id (`reify-nightly-...`). |
| `expect/facts.tsv`, `expect/http.log` of px15 | Not given. Whether a user build has rows in `compat.db`, and which list the held move reads (the channel list, or also the official list), is left to the code agent: the case checks the output, the header and the tree only. |
| px16 | The output is the output of today: `no_tuple`, exit 10. |


## 8. Code

| File | Change |
| --- | --- |
| `cli/lib/Fetch.roc` `program_of!` | `Launch.toolchains_all!` in place of `Launch.toolchains!`. |
| `cli/lib/ProbeFlow.roc` `ranged!` | One `list_dirs!` call. The unbundle step gets the list with user builds. `ProbeSearch.run!` keeps the official list (R-CH7, R-PB3, px13). |
| `cli/lib/PublishFlow.roc` bump check | `Launch.toolchains_all!` in place of `Launch.toolchains!`. |

Open: `pu31` is red on `calls.log` only. The run has 3 `list_dirs` of `toolchains/` (`ResolveSelect.listed!`, the bump check, `Start.run!`). The expected log has 2.

## 9. Code of 303b

| File | Change |
| --- | --- |
| `cli/lib/RocManage.roc` `default_flow!` | `Launch.toolchains_all!`: a prefix of 2 user builds gives the official ambiguous text (px14). |
| `cli/lib/NightlyFlow.roc` `movable!` | One `list_dirs!` call. A user build of the channel of H that is newer than H is a value (`Channel.user_order`). Another channel is never a value (px16). |
| `cli/lib/PickLoop.roc` `wide!` | H is a user build and not in the official list: D is the installed builds of its channel, oldest first. |
| `cli/lib/InstallFlow.roc` `finish!` | The ladder and the log check use the id. The written pin, its report line and the move text use the header tag text (`header_text`, `Channel.header_tag`, R-CH15). |

Open: the L2 case `channels/ch13-default-by-id` has a `calls.log` of the old behavior (a full user id was a download attempt, with a second `list_dirs`). Now the build is found in the installed list (R-SC5), so the calls `clock`, `platform`, `read_files`, `list_dirs` after the first `list_dirs` are gone.

## 9. Re-bake of an existing L2 case (part 303b)

| Case | Change | Reason |
|---|---|---|
| `tests/commands/cases/channels/ch13-default-by-id` | `expect/calls.log` only: the 3 runs lose the calls `clock`, `platform`, `read_files config.toml`, `list_dirs toolchains` after the first `list_dirs` | `RocManage.default_flow!` lists with `Launch.toolchains_all!`, so a full installed user id is found in the list (R-SC5, R-CH13) and the old probe of the download path (`RocInstall.offer_noted!`) does not run. stdout, stderr, exit and tree are unchanged. |

