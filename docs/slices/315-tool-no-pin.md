# Slice 315: a tool whose app header has no `roc:` pin

Status: the design (Design Q725), the tests and the answers of section 10 are approved by the user (2026-12-20). The code is written, waits for the review (section 12.7: `np28` is red until the test agent corrects the lines of bar). `tln` only: the registry does not change.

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
| U5 (test review 2026-12-20): a candidate that failed here before is not offered, also when it is not installed. One facts query for the releases of the list comes after the list is read | U5 | L2 | `np13` and each case that offers or names a candidate: `np3`, `np4a` to `np4d`, `np5`, `np8` run 3, `np14`, `np17` to `np20`, `np24` to `np27` |
| A project tool with no pin, a person cancels: the end of the cancel text names `--allow-downloads` | U4, N5 | L2 | `tool/np24-project-cancel` |
| The registry candidate obeys `min-release-age` (and a yanked compiler: the list has no yanked release, L0 rows of `ToolNoPin.passes`) | U4, N7 | L2, L0 | `tool/np25-registry-min-age`, `ToolnopinTest` |
| A downloaded release fails the build: exit 11. The next install tries it as an installed release, records the fail, and does not offer it again (exit 11, P8) | U4, U5, U9 | L2 | `tool/np26-download-build-fails` |
| `tool update` with 2 tools with no pin and a pinned git tool: the one question is the plan question for the pin of `gm` (R-T25); the try of the 2 apps uses the release that was downloaded for `gm` | U3, N4, R-T25 | L2 | `tool/np27-update-two-one-download` |
| `tool update` of 2 tools with no pin, no pinned tool: the first gets the U4 offer, the download passes, the second builds with that release, no second question | U3, U4, N4 | L2 | `tool/np28-update-two-u4-offer` |
| `tool update` of 2 tools with no pin (different bundle hashes) and a registry: foo's offer downloads A, the registry names B for bar; bar builds with A in its try, no question about B | U3, U4, N7 | L2 | `tool/np31-update-registry-second-tool` |
| `tln run` of a project tool with no pin: no person, no consent: the stop names `--yes` (R-DL7) | U4, N5 | L2 | `tool/np29-run-no-consent` |
| `tln run` of a project tool with no pin: a person cancels: the cancel text names `--yes` | U4, N5 | L2 | `tool/np30-run-cancel` |
| GUARD: apps with a pin have the calls of today (evidence, question with option 2, pin download) | R-T12 to R-T14, R-NI8 | L2 | `tool/np0-guard-pin` (green) |
| `direct` (U11) | U11 | L2 | np1 to np7 and np9 to np12 all run with `TALON_REGISTRY=direct` |

### 3.1 Counts

| Layer | Red now | Green now (guards) | Total new |
| --- | --- | --- | --- |
| L0 | 12 (`ToolnopinTest`, 110 rows in 12 expects: `todo`) | 0 | 12 |
| L2 | 0 with the code of 2026-12-20 (before the code, the 34 cases np1 to np30 with np4a to np4d and np6b were red or waited for the facts query and the flag) | 36 (the 35 and `np0-guard-pin`; `tool/` alone after 12.7: 146 pass, 0 fail) | 36 |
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

Notes for the code agent. `passes` of `candidate` is `ToolNoPin.passes` of `ToolCompiler.known` called with the releases of the registry list, with the registry answer (the same R-AP4 answer as U2; `[]` for `direct`, for `--offline` and for a failed request). `failed` is the releases with a local `fail` or `crash` of the tool (`ToolCompiler.local_fail`) and each release that this command tried. `try_list` is `ToolCompiler.candidates_for` with no pin, `tryable`, then `try_order`, so the rows of U2 that failed in this command must be in `facts`. The test agent had a reference implementation (a proof that the expects can pass). The code agent deleted it, because no test and no generator used it.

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
| l0 | `ToolnopinTest`: 12 red (`todo`). The 12 expects pass against a reference implementation of the test agent (deleted). All other files pass |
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

## 12. Verify results (code agent, green)

| Step | Result |
| --- | --- |
| check, fmt, l0, l1, l3, selftest | pass |
| l2 | 1146 pass, 1 fail: `np28` (12.7). `np0-guard-pin` and each old case pass |
| w0, w1, w2 | not run: no file of the registry changed |

### 12.1 Disputes (TW18: the tests are not changed, a decision is needed)

| Case | The expected file | The result of the code | Proposal |
| --- | --- | --- | --- |
| `np13-u5-registry-failed` | Offers 91fa0c2, because 2664a27 failed here before. Its one facts query has only the keys of the 2 installed releases (`facts=12`), so no call can read the fail of 2664a27 | Offers 2664a27. **U5 is not met for a release that failed before and is not installed now** | Add one facts query for the candidates after the compiler list is read. It adds one line to `calls.log` of each case that offers a release (`np3`, `np4a` to `np4d`, `np5`, `np8` run 3, `np13`, `np17` to `np20`). The code agent stopped this part |
| `np4c-u7-installed-person` | The list in the prompt says `expected list separator` for 4 releases | `fx/units` gives `app-errors.stderr` for 2664a27 and bbbbbbb, so their line is `type mismatch` | Correct the 2 lines |
| `np15-u6-one-fails` | Has no `tty` and no `read_files config.toml` after `env_all` (made from a run with `TALON_INTERACTIVE=0`) | The run has a person, so the 2 calls are there, as in `np7` | Add the 2 lines |
| `np16-update-untested`, `np18-update-u3-fails-no-person` | Read the compiler list from GitHub and send no compat request | `fx/env` does not set `TALON_REGISTRY=direct`, so the default registry is used. With that line in a copy, both cases pass | Add `TALON_REGISTRY=direct` to `fx/env` |
| `np17-update-u3-fails-person` | The same. Also no `tty` and no config read at the start, and no default line in the prompt | With `TALON_REGISTRY=direct` in a copy, 3 differences stay: `tty` and the config read at the start; the config read before the prompt; the line `It becomes the default compiler.` (the world has no `default-roc`) | Add the env line and the 4 lines |

Decisions (test agent, 2026-12-20, each claim checked against the fixture and the rule). Decision: accepted, corrected by the test agent, for each row:

| Case | Check | Change |
| --- | --- | --- |
| `np13` and the facts query | The fixture has a local `check` fail row of 2664a27 and 2664a27 is not installed, so only a query for the releases of the list can read it. The claim is right | The expected `calls.log` of `np3`, `np4a` to `np4d`, `np5`, `np8` (run 3), `np13`, `np14`, `np17` to `np20` has one line after the `db_write ... pinned=K` of the offer (after the `db_query` when no write follows): `db_query $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts=<6 * N>`. `N` is the number of releases in the list that was read (the `pinned=K` of the offer) that are not installed. 6 keys for each release: 5 build keys and 1 check key. Values: `np3`, `np4a` to `np4d`, `np5`: 48; `np14`: 42; `np8` run 3 and `np13`: 18; `np17`, `np18`, `np19`, `np20`: 54. The same line is in the new cases `np24` (54), `np25` (18), `np26` (48 in run 1, 42 in run 2: the second offer reads the list and finds no candidate) and `np27` (54). No query when the list has no release that is not installed |
| `np4c` | `fx/units` gives `app-errors.stderr` for 2664a27 and bbbbbbb of the app hash of `acme/again`; that file says `type mismatch`. The claim is right | 2 lines of the prompt in `calls.log` |
| `np15` | The run has a person: `tty` and the config read follow `env_all`. Right | 2 lines in `calls.log` |
| `np16`, `np17`, `np18` | `fx/env` had no `TALON_REGISTRY=direct`. Right | The line is in `fx/env`. `np17`: also `tty` and the config read at the start, the config read before the prompt, and `It becomes the default compiler.` in the prompt |

### 12.2 Weak test

`np8-registry` run 3 says that the candidate is the registry pass 2664a27 and not the newest of the channel 91fa0c2. At its `TALON_NOW` (2026-10-15T12:00) `min-release-age` hides 91fa0c2, so 2664a27 is also the newest of the channel, and a mutant that ignores the registry candidate survives. With `TALON_NOW=2026-10-16T12:00:00Z` in a copy the code offers 2664a27 and the mutant offers 91fa0c2.

Decision: accepted, corrected by the test agent. `np8-registry` has `TALON_NOW=2026-10-16T12:00:00Z` (the dates of `tree.diff` changed). Mutant: `ToolNoPin.candidate` ignores `passes` (`open = facts.passes.keep_if(|_id| Bool.False)`). `np8` run 3 fails on the stop text and on the prompt (91fa0c2 instead of 2664a27). The code is restored (checked with `cmp`).

### 12.3 Mutants

| # | Mutant | Cases | Result |
| --- | --- | --- | --- |
| 1 | A prompt before the try | `np2`, `np4a` | killed |
| 2 | A release that failed in U2 is tried again in U3 | `np8` | killed |
| 3 | The registry candidate is ignored | `np8` | **survives** (12.2) |
| 4 | `--roc pinned` builds | `np6`, `np6b` | killed |
| 5 | An app with a pin that is not installed takes the new path | `np0` | killed |
| 6 | A release that failed in this command is offered again | `np14` | killed |
| 7 | The check of `--git` runs in `packages/` | `np12` | killed |
| 8 | The plan of `tool update` counts a download | `np16`, `np18` (copies with the env line) | killed |
| 9 | A failed update deletes the tool | `np18` (the copy) | killed, by the calls |
| 10 | The line P1 is missing after a download | `np3`, `np5` | killed |

### 12.5a Decisions on 12.5 (test agent, 2026-12-20)

Decision: accepted, corrected by the test agent, for both disputes.

| Case | Check | Change |
| --- | --- | --- |
| `np15` | Nothing is installed at the start. After the unpack download of 2664a27 the second offer reads the list (10 releases) with 1 installed, so by the rule of 12.1 the query is `facts=54` | The line is at the end of `calls.log` |
| `np27` | `fx/src/gm.src` has `roc: "nightly-2026-10-12-2664a27"` and `tools.json` has `gm`. The question is the plan question for the pin of `gm` (R-T25). The apps with no pin count no download (N4). The claim is right | The facts line is removed. `rules` says what the case shows. The case of U4 for 2 tools is `np28` |

### 12.6 What the test agent read line by line (`np25` to `np28`, `np29`, `np30`)

| Case | What was read in `calls.log` and `tree.diff` |
| --- | --- |
| `np25` | The list is read (`pinned=3`), the facts query is `facts=18`, then the `ask` with 1a2b3c4 as the channel newest. No download call, no `tools.json`, no bin: nothing installed. `tree.diff`: the 2 `.last-use` files of the 2 installed releases, the registry cache, `compat.tsv` with the pinned and check rows. No toolchain of 1a2b3c4 |
| `np26` | Run 1: the 4 checks, the `pinned=10` write, `facts=48`, the `ask`, the download of 1df370f (curl, tar, `roc check` of an empty file, rename), one build probe that fails, no `db_write` after it, no `tools.json`. Run 2: `facts=30` at the start, one check probe of 1df370f (the 4 others have a local fail), `db_write facts=1`, `pinned=10`, `facts=42`, no `ask`, no download. `tree.diff`: 1df370f is installed, the 4 old fails and the new fail are in `compat.tsv`, no tool and no bin |
| `np27` | One `ask` (the plan question), one download of 2664a27, no facts query for U4. 3 `draw` lines (foo, bar, gm builds with 2664a27). `tree.diff`: `default-roc` in `config.toml`, the bins and `tools.json` of foo, bar and gm with `nightly-2026-10-12-2664a27` |
| `np28` | foo: 1 check probe of 38a3029 (fail, one fact), `pinned=10`, `facts=54`, the `ask`, the download of 2664a27, 1 build probe, `tools.json` write. bar: **see the finding below**. `tree.diff`: `default-roc = "nightly-2026-10-12-2664a27"` (the prompt says that it becomes the default), foo and bar in `tools.json` with `nightly-2026-10-12-2664a27` (U10), 2664a27 installed |
| `np29`, `np30` | `stdout`, `stderr` and exit were written from the rule (`--yes` for `tln run`), then the run passed. In `np30` the `ask` is the same as `np24`. `facts=54` stands after the `pinned=10` write |

Finding (for the review, not a dispute: the case is green because the run is the same as the expected file): in `np28` the second tool, bar, runs the check of 38a3029 again (the same bundle hash `AuoSBc...` already has a local fail from foo in this command, one `db_write` before) and reaches 2664a27 not through its try but through the `Present` result of the offer (`pinned=10`, `facts=54`, then the build). By U3 a release with a local fail is not tried again and 2664a27 is an installed release, so the try of bar would be 1 release (2664a27), with no second check and no offer. The expected `stderr` (`trying 1 installed compiler release`) holds for both. The code reads its facts once at the start of the command. The `calls.log` of `np28` keeps the calls of today for bar. If the code agent changes this, only the lines of bar change.

### 12.8 Test pass after 12.7 (test agent, 2026-12-20)

Decision: accepted, corrected by the test agent. `np28` is written from U3 and U9 (not baked): `stderr` has `trying 2 installed compiler releases` for bar; `calls.log` of bar has the 2 `.last-use` writes, one check round with 2 probes (38a3029, 2664a27), `db_write facts=2`, no call of the offer (`clock` to `facts=54`), and `db_write facts=1` after the build; `tree.diff` has 2 more rows in `compat.tsv`: the check pass of 2664a27 (bundle hash AuoSBc) and the build pass (platform hash, the digest was copied from the run, a hash that the test agent cannot derive). `np28` passes.

New case `np31-update-registry-second-tool`: 2 tools with no pin and different bundle hashes (foo AuoSBc..., bar 3woEsJ...), a registry set. The registry has no pass for foo and names 2664a27 (B) as a pass for bar. foo: one question for the channel newest 91fa0c2 (A), one download. bar: its try has A (check and build with A), no question about B. Read in `calls.log`: one `ask`, 2 `compat` requests, one `pinned=3` and `facts=18`, bar's round of 2 probes. Mutant: the line of `ToolUpdateFlow.build_all!` that adds the id (`$installed = ... append(chosen.id)`) is replaced by `$installed = $installed`: `np31` fails (bar asks about 2664a27: exit 13 `needs consent`) and `np28` fails (bar tries 1 release and goes to the offer). The code is restored (`cmp`). L2 `tool/`: 146 pass, 0 fail.

### 12.4 For the review

| # | Point |
| --- | --- |
| 1 | The registry candidate obeys the rules of an automatic choice: `min-release-age`, not yanked, the `nightly` switch. U4 does not say it. Case `np25-registry-min-age` (min-release-age); the yanked case is in the L0 rows of `passes` (a release not in the list) |
| 2 | When the build with the downloaded release fails, the command ends as a failed build with a pin does (exit 11). No second release is offered, and no fact is recorded in that run. Case `np26-download-build-fails`: the next install tries the release as an installed one, records the fail, and ends with exit 11 and P8 with no offer |
| 3 | `tool update` of more than one tool: a release that was downloaded for one tool is used for the next tool with no second question. No case |
| 4 | The cancel text P5 of a project tool names `--yes`, as with a pin today. Test review: N5 says that the flag must work for the command, and `--yes` is not a flag of `install`. `np24-project-cancel` expects `--allow-downloads`; it is red until the code agent changes `ToolNoPin.declined` (the flag as for `stop`, P3') |
| 5 | `ToolInstall.no_pin` stays: `tln talon update --from-source` uses it (not in this slice) |

### 12.5 Second pass of the code agent (2026-12-20)

| Part | Result |
| --- | --- |
| U5 | One `Facts.load!` after the list read, for the releases of the list that are not installed (`ToolNoPin.not_installed`, `ToolCompiler.known_keys`, `ToolCompiler.tryable`). No query when there is none. `np13` passes |
| The flag (N5, 12.4 point 4) | `ToolCompiler.Run.flag` goes into `ToolNoPin.stop` and `declined`. `stop_flag` is removed. `np20` and `np24` pass. `tln run` names `--yes`: checked with copies of `np20` and `np24` that use `run`. No case in the repository |

| Mutant | Cases | Result |
| --- | --- | --- |
| The rows of the new facts query are ignored | `np13` | killed |
| The registry candidate is ignored (the survivor of 12.3) | `np8` | killed |

New disputes (TW18). In both cases all other lines are equal:

| Case | The expected file | The result of the code | Proposal |
| --- | --- | --- | --- |
| `np15-u6-one-fails` | No facts query after the second read of the list | `db_query ... facts=54` at the end (10 releases in the list, 1 installed). `np26` run 2 has the same form and expects its query (`facts=42`) | Add the line at the end of `calls.log` |
| `np27-update-two-one-download` | `db_query ... facts=54` before `ask "Download 1 compiler ..."` | No query. This question is for the pin of the git tool `gm` (`gm.src`: `roc: "nightly-2026-10-12-2664a27"`), in the plan (R-T25). The apps with no pin count no download (N4), and their try then works with 2664a27, so no offer of U4 runs | Remove the line. Correct `rules`: the question is for the pin of `gm`. The case does not show that a download of U4 serves the next tool (12.4 point 3) |

For the review: the rows of the new query can hold a local pass of a release that is no longer installed. The code gives it no meaning: the candidate stays the registry pass or the newest of the channel.

### 12.7 Third pass of the code agent (2026-12-20)

`ToolUpdateFlow.build_all!` adds the compiler of each finished tool to `installed` for the tools after it. So the try (U3) of the next tool has the release that the offer of an earlier tool downloaded, and no second question can come before that try. The facts are not read again.

`np28` is red until the test agent corrects it. Only the part of bar changes (and the 2 new facts in `tree.diff`):

| File | Change | Why |
| --- | --- | --- |
| `stderr` | The second `trying 1 installed compiler release` is `trying 2 installed compiler releases` | U3: 38a3029 and 2664a27 are installed. The facts are read once, so the fail of foo is not known for bar (the same bundle hash is an artefact of the fixture) |
| `calls.log` | The check round has 2 probes (38a3029, then 2664a27), 2 `.last-use` writes and `facts=2` | U3: newer before older. One check round for all releases of the try |
| `calls.log` | The calls of the offer are gone (`clock` to `facts=54`) | U4 runs only when the try finds no release |
| `calls.log` | `db_write ... facts=1` after the build and before `lock` | U9: a build of the try is a local fact |
| `tree.diff` | 2 new `pass` rows of 2664a27 (the check and the build) | U9 |

For the review: the selected compiler and the facts are read once, before the first build. So a download that becomes the default does not change the order of the try for the next tool, and a release that this command downloaded and that failed for the next tool in an older command is tried one more time.
