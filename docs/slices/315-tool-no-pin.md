# Slice 315: a tool whose app header has no `roc:` pin

Status: the design (Design Q725), the tests and the answers of section 10 are approved by the user (2026-12-20). Next: code. `tln` only: the registry does not change.

## 1. Scope

| Part | Content |
| --- | --- |
| Commands | Each command that uses the order of CLI R-T30: `tool install` (also `--git`), `x`, a project tool build (R-PT6), `tool update`. `tool rebuild` keeps its own rule |
| Today | R-T29: exit code 2, `<name> <version> has no roc: pin in its app header, so tln cannot tell which compiler to build with` |
| Not in this slice | An app with a pin (no change at all). The `roc:` entry of the platform (it is never read for a tool) |

## 2. Rules

| Id | Rule |
| --- | --- |
| U1 | No pin is not a failure. The order is U2, U3, U4 |
| U2 | **Known to work.** R-T30 step 2 with no change: an installed release with a local pass, then one with a registry pass (the fail rules of R-T30 hold) |
| U3 | **Try the installed releases** that U2 did not try and that have no local fail: the selected compiler first, then newer before older (R-T17 has no epoch of a pin here). `roc check`, then `roc build` (R-T18, R-T19). No prompt and no flag, also in non-interactive mode, because nothing is downloaded. A local build is never tried (R-T30) |
| U4 | **Download.** No installed release works, or none is installed. The candidate is the newest release that the registry knows to pass for this app hash on the host target, else the newest release of the channel (R-SO23). The consent is as for a pin: the prompt (download, cancel), `--yes`, `TALON_AUTO_INSTALL` (R-DL1 to R-DL6). With no person and no consent: exit code 13, and the text names the flags |
| U5 | A candidate of U4 that already failed for this app on this machine is not offered. No candidate is left: stop, with the first error line of each release that was tried (the list of R-T20) |
| U6 | With nothing installed, the unpack of the bundle already needs a compiler (R-FE4). The release that this consent installed is then an installed release, and U3 tries it. So one install asks one time when that release works |
| U7 | `--roc installed`: U2 and U3 only, then as R-T30 says for that flag. `--roc pinned`: exit code 2, because there is no pin |
| U8 | One line on stderr says which release built the tool and that the author names none |
| U9 | Each pass and fail of the try is a local fact (R-T21), so the next install of this app uses U2 |
| U10 | `tools.json` records the release of the build, as today |
| U11 | `direct`, or a failed compat request: only local facts count, with no stop (R-T30). The candidate of U4 is then the newest of the channel |

## 3. Tests

The expected files of the L2 cases were not written by hand from nothing: each case has a pinned analog (the same world, the apps have a pin that is not installed), baked with the code of today (`research/slice-315-gen/make.sh`: `gen_l2.py`, then the bake, then `derive_l2.py`). `derive_l2.py` changes only the lines that this slice changes (the `built with` line, the question, the stop and cancel texts, the `roc:` line in `tree.diff`, the offer calls of a stop). Each expected file was then read by hand against the rules (TW21).

| Case | Rules | Layer | File |
| --- | --- | --- | --- |
| `candidate`: the newest registry pass wins, in any list order; else the newest of the channel | U4 | L0 | `tests/unit/ToolnopinTest.roc` (expect 1, 5 rows) |
| `candidate`: a failed release is skipped; no candidate left is `Err(None)` | U5 | L0 | the same file (expect 2, 7 rows) |
| `candidate`: no registry release (`direct`, a failed request) gives the newest of the channel | U11 | L0 | the same file (expect 3, 2 rows) |
| `try_list`: newer before older, selected first, local build dropped, selected not installed | U3 | L0 | the same file (expect 4, 10 rows) |
| `try_list`: a local fail or crash (build of the closure, check of the bundle) drops the release, a hang stays, other digest, bundle and target rules, no platform hash | U3, U9 | L0 | the same file (expect 5, 13 rows) |
| `decide`: `--roc pinned` is exit 2; `--roc installed` is the try only; `--yes` and `TALON_AUTO_INSTALL=yes` are the consent; a person is asked; no person is exit 13; `TALON_AUTO_INSTALL=no` refuses | U4, U7 | L0 | the same file (expect 6, 21 rows) |
| `stop` (P3) with 0, 1 and 2 tried releases, `pinned_failure` (P4), kinds | U4, U7 | L0 | the same file (expect 7, 8 rows) |
| `built_line` (P1) | U8 | L0 | the same file (expect 8, 2 rows) |
| `prompt` (P2): both sources, default line, tried list, `Prompt.text`, kind, shape, default, answer lines, `Prompt.decide` | U4 | L0 | the same file (expect 9, 17 rows) |
| `declined` (P5) | U4, U7 | L0 | the same file (expect 10, 4 rows) |
| `try_list`: releases first, then nightlies, selected first (the answer N1) | U3, N1 | L0 | the same file (expect 4, 8 more rows) |
| `passes`: the registry candidate must be in the registry list; an installed release is no download; tag forms | U4, N7 | L0 | the same file (expect 11, 9 rows) |
| `no_candidate` (P8): with and without tried releases, kind `AppError` | U5, N3 | L0 | the same file (expect 12, 4 rows) |
| An installed release with a local pass (B first, A has a fail); `--json` with the local pass of D (`data.nightly`, line P1 on stderr) | U2, U8, U10 | L2 | `tool/np1-u2-local` |
| Interactive run: the first release fails, the second works, no question; the same bundle under another name uses the recorded pass (U9); non-interactive: the first fails, the second works | U3, U8, U9 | L2 | `tool/np2-u3-try` |
| Nothing works: the prompt with the newest of the channel, answer 1, download and build | U3, U4, U8 | L2 | `tool/np3-u4-download` |
| Nothing works: the person answers 3: exit 13 | U4 | L2 | `tool/np4a-u4-cancel` |
| Nothing works, no person, no flag: exit 13, text names the flags that work | U4, U7 | L2 | `tool/np4b-u4-no-consent` |
| `--roc installed` with a person: the try, then the prompt, answer 3 | U7 | L2 | `tool/np4c-u7-installed-person` |
| `--roc installed`, no person: the try, exit 13 with the list | U7 | L2 | `tool/np4d-u7-installed-no-person` |
| `--yes` is the consent: no prompt, download, build | U4, U8 | L2 | `tool/np5-u4-yes` |
| `--roc pinned`: exit 2 | U7 | L2 | `tool/np6-u7-pinned` |
| Nothing installed: the unpack compiler is installed with one consent and U3 tries it | U6 | L2 | `tool/np7-u6-nothing-installed` |
| Registry: a registry pass (U2); a registry pass that fails is not tried again in U3; the candidate of U4 is the registry pass, not the newest of the channel | U2, U3, U4 | L2 | `tool/np8-registry` |
| `tln x` | U1, U3 | L2 | `tool/np9-x` |
| A project tool (`install --frozen`) | U1, U3 | L2 | `tool/np10-project-tool` |
| `tool update` with a known release (U2) | U2 | L2 | `tool/np11-update-known` |
| `tool install --git` | U1, U3 | L2 | `tool/np12-git` |
| Order of the try with a release installed: B (selected), 0.1.0, A | U3, N1 | L2 | `tool/np23-n1-order` |
| `--roc pinned` with a registry: exit 2 at once, no compat request | U7, N2 | L2 | `tool/np6b-u7-pinned-registry` |
| U5: the registry candidate failed here, so the candidate is the newest of the channel | U5, N7 | L2 | `tool/np13-u5-registry-failed` |
| U5: every release including the channel newest fails: exit 11, P8 | U5, N3 | L2 | `tool/np14-u5-none-left` |
| U6: the one release (the unpack compiler) fails: exit 11, no second download | U6, N3 | L2 | `tool/np15-u6-one-fails` |
| `tool update` of an app with no pin and an untested installed release: no download in the plan, U3 in the build | U3, N4 | L2 | `tool/np16-update-untested` |
| `tool update`, U3 fails, a person answers 3: exit 13, foo stays 1.1.0 | U4, N4 | L2 | `tool/np17-update-u3-fails-person` |
| `tool update`, U3 fails, no person: exit 13 (P3), foo stays 1.1.0 | U4, N4 | L2 | `tool/np18-update-u3-fails-no-person` |
| `tln x` with no person and no consent: exit 13 (P3) | U4, N5 | L2 | `tool/np19-x-no-consent` |
| Project tool with no person and no consent: exit 13, the end of the message for `--allow-downloads` (P3') | U4, N5 | L2 | `tool/np20-project-no-consent` |
| `--offline`: an untested installed release is tried and builds, no request | U3, N6 | L2 | `tool/np21-offline-works` |
| `--offline`: nothing works, the download cannot be offered: exit 15 | U4, N6 | L2 | `tool/np22-offline-stop` |
| GUARD: apps with a pin have the calls of today (evidence, question with option 2, pin download) | R-T12 to R-T14, R-NI8 | L2 | `tool/np0-guard-pin` (green) |
| `direct` (U11) | U11 | L2 | np1 to np7 and np9 to np12 all run with `TALON_REGISTRY=direct` |

### 3.1 Counts

| Layer | Red now | Green now (guards) | Total new |
| --- | --- | --- | --- |
| L0 | 12 (`ToolnopinTest`, 110 rows in 12 expects: `todo`) | 0 | 12 |
| L2 | 27 (np1 to np23 with np4a to np4d and np6b) | 1 (`np0-guard-pin`) | 28 |
| L3, W0, W1, W2 | 0 | 0 (L3 passes: 22 s. The W layers are not touched) | 0 |

The 27 red L2 cases are red for one reason: today's code stops with exit 2 and the text of R-T29 (`... has no roc: pin in its app header ...`). `np6` and the changed run of `ti2-refusals` are red for the text only (the calls are those of today).

## 4. Stubs and signatures (the test agent wrote them, `crash "todo"`)

| File | Change |
| --- | --- |
| `cli/lib/ToolNoPin.roc` (new), `cli/lib/main.roc` | `ToolNoPin.candidate`, `try_list`, `decide`, `built_line`, `prompt`, `stop`, `pinned_failure`, `declined`, `passes`, `no_candidate`: `crash "todo"`. The module is in the `package` list |
| `tests/unit/l0-34.roc` (new) | The driver of `ToolnopinTest` |

| Function | Signature |
| --- | --- |
| `ToolNoPin.candidate` | `{ passes : List(Str), channel : Try(Str, [None]), failed : List(Str) } -> Try({ id : Str, why : [Registry, Channel] }, [None])` |
| `ToolNoPin.try_list` | `{ installed : List(Str), selected : Str, pf : Try(Str, [None]), digest : Str, facts : List(Db.Fact), bundle : Str } -> List(Str)` |
| `ToolNoPin.decide` | `{ id : Str, name : Str, version : Str, roc : [Auto, Pinned, Installed], auto : [Ask, Yes, No], yes : Bool, mode : Mode, tried : List(ToolCompiler.Tried) } -> ToolCompiler.Want` |
| `ToolNoPin.built_line` | `{ id : Str } -> Str` |
| `ToolNoPin.prompt` | `{ name : Str, version : Str, id : Str, why : [Registry, Channel], size : U64, tried : List(ToolCompiler.Tried), becomes_default : Bool } -> Prompt` |
| `ToolNoPin.stop` | `{ name : Str, version : Str, id : Str, tried : List(ToolCompiler.Tried) } -> Fail` |
| `ToolNoPin.pinned_failure` | `{ name : Str, version : Str } -> Fail` |
| `ToolNoPin.declined` | `{ id : Str, built : Bool } -> Fail` |
| `ToolNoPin.passes` | `{ known : List(Str), list : List(Str), installed : List(Str) } -> List(Str)` |
| `ToolNoPin.no_candidate` | `{ name : Str, version : Str, tried : List(ToolCompiler.Tried) } -> Fail` |

Notes for the code agent. `passes` of `candidate` is `ToolNoPin.passes` of `ToolCompiler.known` called with the releases of the registry list, with the registry answer (the same R-AP4 answer as U2; `[]` for `direct`, for `--offline` and for a failed request). `failed` is the releases with a local `fail` or `crash` of the tool (`ToolCompiler.local_fail`) and each release that this command tried. `try_list` is `ToolCompiler.candidates_for` with no pin, `tryable`, then `try_order`, so the rows of U2 that failed in this command must be in `facts`. A reference implementation that passes the 12 expects is in `research/slice-315-gen/ToolNoPin.reference.roc` (not part of the build, a proof that the expects can pass).

## 5. Old tests that change

| Test | Old | New | Why |
| --- | --- | --- | --- |
| `tests/commands/cases/tool/ti2-refusals`, run 5 (`fx/commands`, `rules`, `expect/stdout`, `expect/stderr`) | `tool install acme/nopin`: exit 2, `acme/nopin 1.0.0 has no roc: pin in its app header, so tln cannot tell which compiler to build with` | `tool install acme/nopin --roc pinned`: exit 2, P4. The calls are the same | Q725 replaces R-T29. The run keeps its place (the numbers of the hooks and of the probe rows do not change). Red now: the text |
| `tests/commands/cases/tool/tu2-updatestops` (run 1 removed: `fx/commands`, `rules`, all `expect/` files) | run 1: `tool update np`, exit 2 R-T29 | the run is gone. Runs 2 and 3 are runs 1 and 2. Re-baked with the code of today: only the lines of run 1 left | A new header with no pin is no stop (U1). What `tool update` does with no known release is the open point N4, so no run can give the new result now. Green now |
| `tests/unit/ToolTest.roc` (the row of `ToolInstall.no_pin`) | `no_pin(...).line() == usage("... has no roc: pin in its app header, so tln cannot tell which compiler to build with")` | the row is gone | The text of R-T29 has no user. The code agent can delete `ToolInstall.no_pin` and the `NoPin` result of `ToolInstall.compiler` stays (its row is kept). Green now |

Answer N4 asked for a run of the `np` tool back in `tu2-updatestops` only if it fits. It does not fit: the case is about stops before the build (`--offline`, a pin that is the other tag form of an installed one), and the new `tool update` flows need a world with no recorded fact and an offer of the compiler list. `np16`, `np17` and `np18` have them.

No other old test changed: after the change the L2 run has 1112 passed and 16 failed (the 15 new red cases and `ti2-refusals`); the other 1111 old cases pass (the L2 run has 1128 cases: 1112 old and 16 new).

## 6. Output (proposed, TW24, for the review)

| # | Item | Proposal |
| --- | --- | --- |
| P1 | U8: the line after the build (stderr, also with `--json` and `--quiet` as the line of today) | `built with <id> (the app has no roc: pin)`. It is printed after the `building` line, also for a release that was downloaded for this build. The shape of `built with <id> (pin: <pin>)` |
| P2 | U4: the prompt of the download (options 1 and 3, the default 1, kind `Required(["--roc installed", "TALON_AUTO_INSTALL=yes"])`) | `<name> <version> has no roc: pin. <source> It is not installed.`, then `It becomes the default compiler.` when `becomes_default`, then `No installed compiler release built it:` and the list of R-T20 (when a release was tried), then the menu `1) Download <id> (<size>)    [default]` and `3) Cancel`, then `Select an option`. `<source>` is `<id> is the newest release.` (the channel) or `The registry says that <id> builds it.` (a registry pass) |
| P3 | U4, U7: exit 13 with no person and no consent, also after `--roc installed` (kind `Consent`) | with tried releases: `no installed compiler release built <name> <version> (<tried_text>; <tried_text>). It has no roc: pin. To download <id>, pass --yes or set TALON_AUTO_INSTALL=yes.` With none tried: `no installed compiler release can build <name> <version>. It has no roc: pin. To download <id>, pass --yes or set TALON_AUTO_INSTALL=yes.` It does not name `--roc pinned` (exit 2 here) |
| P4 | U7: `--roc pinned` (kind `usage`, exit 2) | `--roc pinned needs a roc: pin, and <name> <version> has none. Leave out --roc, or pass --roc installed.` |
| P5 | U4 option 3: the cancel (kind `Consent`, exit 13) | `the compiler <id> is not installed. Nothing was downloaded and nothing was built. Run: tln roc install <id>, pass --yes, or set TALON_AUTO_INSTALL=yes.` After a build in this command: `... Nothing was downloaded. Run: ...` |
| P3' | N5: the stop P3 of a project tool (the end of the message is rewritten as `ToolsPlan.compiler_stop` does today) | `... It has no roc: pin. To download <id>, pass --allow-downloads or set TALON_AUTO_INSTALL=yes.` (`--allow-downloads` answers the unpack and the pin download of a project tool: R-DL5, Q719). For `x` and `tool update` the text P3 stays: `--yes` and `TALON_AUTO_INSTALL=yes` work there |
| P8 | N3, U5: no candidate is left (kind `AppError`, exit 11) | with releases tried now: `no compiler release built <name> <version> (<tried_text>; <tried_text>). The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again.` With none tried now (they failed for this app before): `no compiler release can build <name> <version>: the ones that tln can use failed for it before. The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again.` |
| P6 | The line of a try, a failed build and the others | no change: `trying <n> installed compiler release(s)`, `<id>: build failed: <title>`, `downloading <id> (<size>)` |
| P7 | `--json` | no new field. `data.nightly` is the release of the build (U10). The line P1 is on stderr |

## 7. Open points (the test agent stopped on these; no Design Q id is assigned)

| # | Question | Why the test agent stopped | Recommendation |
| --- | --- | --- | --- |
| N1 | U3 says "newer before older". With a release (`0.1.0`) and a nightly installed, `ToolCompiler.candidates_for` with no pin puts the releases first (slice 269c2, RQ1 (a)), whatever the date | No L0 row has a release and a nightly together | Keep the rule of today: releases first (the user tests with releases), then nightlies, each newest first |
| N2 | U7 `--roc pinned`: exit 2 at once (after the unpack, before U2) or only when no release is known to work? | The text of U7 says exit 2 with no condition. `np6` and `ti2-refusals` run 5 assume "at once" (the place of the stop of R-T29 today) | At once: the flag asks for the pin, and the app names none |
| N3 | U5: which kind and exit code when no candidate is left (every release failed, no download can be offered)? And the case of U6 (the unpack compiler is the only release and it fails) | The design gives no code. No L0 row and no L2 case | Kind `AppError`, exit 11 (as a build that fails, R-EC11), text: `<name> <version> has no roc: pin, and no compiler release builds it (<tried_text>; ...)` |
| N4 | `tool update` (R-T25: the plan builds nothing, so it cannot run U3). What does the plan do for a tool whose new header has no pin and no known release? | U1 names `tool update`; R-T30 says step 3 is not in the plan | The plan counts no download when an installed release has no local fail (U3 runs in the build, as the failed step 2 build of R-NI17 does). When U3 fails in the build, U4 asks (a person) or stops with exit 13 (no person), as R-NI17 says for a failed step 2 build. The run 1 of `tu2-updatestops` came back with this answer |
| N5 | The stop text P3 for the commands that are not `tool install` (`x`, project tools, `tool update`): their flags are `--allow-downloads` (project tools, `x` unpack only), `--yes`, `TALON_AUTO_INSTALL=yes`. Today `ToolsPlan.compiler_stop` and `RunTools.stop` rewrite the end of the message of a consent stop (they must match the end) | No L2 case for the stop of these commands | Keep the rewrite: P3 ends with `pass --yes or set TALON_AUTO_INSTALL=yes.`, and the rewrite replaces that end. For project tools Q719 says `--allow-downloads` answers the pin download |
| N6 | `--offline` with no known release and nothing that U3 can use: the download cannot happen | No case | As the pinned flow does today: the offer (`RocInstall.offer!` with `offline`) stops the command |
| N7 | The registry candidate of U4: `passes` come from the compat answer expanded over the registry list of the compilers. A release that is in no registry list is never a candidate | `np8` run 3 assumes it | Yes |

## 8. Findings

| # | Finding |
| --- | --- |
| F1 | `DESIGN-CLI.md` still has the row R-T29 (`The command stops with exit code 2`), R-T14 and R-T15 (the prompt text says `was tested with compiler release <pin>`), R-T16 and R-NI8 (the flags list `--roc pinned`) and the step (4) text of R-T30 ("download the pin"). Q725 says it replaces R-T29, but the CLI file is not changed yet. The design must say that for an app with no pin `--roc pinned` is exit 2 and the prompt has no pin text |
| F2 | The check of the try (`ToolTry.check!`) runs in `Package(<bundle>)`. For `tool install --git` the bundle is the commit, and that dir does not exist (the source is in `<temp>/src`): the check gives `not started: NotFound`. Today this is hidden because a `--git` app with a pin that is not installed is rare. With U3 every `--git` app with no pin hits it. `np12-git` expects the check in the dir of the build. The case was made with a dir that exists in the analog and moved to the dir of the build by `derive_l2.py` (`git_check_dir`) |
| F3 | `Consent.download_refused` (`TALON_AUTO_INSTALL=no`) names `--allow-downloads`, which in `tool install` and `x` answers only the unpack download (R-DL5, Q719). The text is wrong for the pin download today, and for U4. The L0 row keeps the text of today (`decide` row 4) |
| F8 | The `tool update` cases `np16` to `np18` have no pinned analog (the plan of today counts the download of the pin first). Their `calls.log` and `tree.diff` were made from `tu3-evidence` with the calls of the try inserted where `tool install` has them (`research/slice-315-gen/gen_update.py`). The place of the facts write after the build (before `lock`) and of the offer calls is the reading of the test agent |
| F4 | The stop with no consent names the candidate, so the compiler list is read before the stop (the calls of the offer, with no `ask`). The design says nothing about this read. `np4b` and `np4d` have these calls (the order is the reading of the test agent: if the code agent needs another order, it writes a dispute, TW18). The same holds for the order of the calls of each new case (they are the calls of the pinned analog) |
| F5 | In interactive mode the old flow asks the question R-NI8 before any check (Q696). U3 and U4 say the opposite for no pin: the try first, then one prompt. The two flows meet in `ToolCompilerFlow.choose!` (`Ask => question!`): for no pin `question!` must not run |

## 9. Verify results (test agent, red)

| Step | Result |
| --- | --- |
| check, fmt | pass |
| l0 | `ToolnopinTest`: 12 red (`todo`). The 12 expects pass against `research/slice-315-gen/ToolNoPin.reference.roc` (a throwaway implementation, removed from `cli/lib` again). All other files pass |
| l2 | 1112 pass, 28 fail: np1 to np23 (27 cases) and `ti2-refusals`. Each fails on the stop of R-T29 (exit 2) or, for np6, np6b and `ti2-refusals`, on the text. No case fails for a broken fixture (no `the test app wrote no exit file`). The 1111 other old cases and `np0-guard-pin` pass |
| l3, selftest | pass |
| w0, w1, w2 | not run: no file of the registry changed |

## 10. Answers (TalonRegistry, 2026-12-20; confirmed by the user, 2026-12-20)

| # | Answer | Tests |
| --- | --- | --- |
| N1 | Releases first, then nightlies, newer before older in each group, the selected compiler before all (as `candidates_for` with no pin does today) | L0 `try_list` (8 rows), L2 `np23-n1-order` |
| N2 | `--roc pinned` stops at once, after the unpack and before U2, with no build and no compat request | L2 `np6-u7-pinned`, `np6b-u7-pinned-registry` (with a registry: no request of `/compat`) |
| N3 | No candidate left: kind `AppError`, exit 11, with the tried list (text P8). A registry candidate that failed here falls back to the newest of the channel when that one did not fail | L0 `no_candidate`; L2 `np13-u5-registry-failed`, `np14-u5-none-left`, `np15-u6-one-fails` |
| N4 | `tool update`: the plan counts no download when an installed release has no local fail; U3 runs in the build; U4 asks, or exits 13, after U3 fails. The old tool stays installed and unchanged | L2 `np16`, `np17`, `np18` (`tools.json`, the bin file and the link are not in their `tree.diff`) |
| N5 | Keep the rewrite of the end of the message for `x`, project tools and `tool update` | L2 `np19-x-no-consent` (`--yes`), `np20-project-no-consent` (`--allow-downloads`), `np18` (`tool update`: `--yes`). Each named flag works for its command (R-DL5, Q719) |
| N6 | `--offline`: the same stop as the pinned flow. An untested installed release is tried and works when the bundles are in the cache | L2 `np21-offline-works`, `np22-offline-stop` |
| N7 | The registry candidate must be in the compiler list of the registry, else the channel newest | L0 `passes` (9 rows) |
| N8 | Exit 15, `no cached list of compilers and --offline is set`, also with no person | No case: the same function as `np22` |
| `--git` | `ToolTry.check!` for `--git`: `np12` stays as it is, the code agent fixes it (F2) | L2 `np12-git` |

## 11. New open points after the answers

| # | Question | Why | Recommendation |
| --- | --- | --- | --- |
| N8 | `--offline` with no person and nothing known: the stop P3 names the candidate, so it needs the compiler list. With no cached list, is the stop exit 15 (as `np22`, with a person) or exit 13 with a text that names no candidate? | `np22` has only the person case. The pinned flow with no person gives exit 13 (it needs no list) | Exit 15 `no cached list of compilers and --offline is set`: the same stop as the pinned flow when it needs the list. Not tested |

