# Slice 343: `should fit (not probed)`, and the free nightly in a `no_tuple` failure (Design Q744)

Phase: P1. Status: tests approved by the user 2026-12-23; after the review, rows 4 and 5 of section 1 added (tests red, written by the test agent). Code agent: this file.

## 1. User decisions (Design Q744, 2026-12-23)

| # | Decision |
| --- | --- |
| 1 | The line of R-C18 case 1 says `fits` only when the tuple of the rerun has a probe verdict. Else: `  <id> <version> should fit (not probed), but it was released <n> ago, less than min-release-age (<m>) ago. It is old enough at <YYYY-MM-DD HH:MM> UTC.` (the compiler form has no version). `--json`: `fits` stays `true`, and each row of `hidden_by_age` gets `probed` (bool) |
| 2 | A free compiler slot (`tln upgrade`, `tln upgrade roc`, `tln upgrade X roc`) gets the compiler lines of the `[toolchain] roc` path: the R-C18 compiler line, the R-C20 line `tln roc use <id>, then run the command again`, and `or add roc-lang/nightlies to min-release-age-exclude (R-C11)`. Only a compiler that the age alone hid counts (R-C15, R-C19). A nightly that is not installed stays out of the domain of a held or movable nightly (Q733 (15b)). The compiler fits when the rerun with the age off finds a tuple with it |
| 3 | `tln tool install acme/x --dry-run` stops with exit code 2 (CLI R-FL7, `Args.allows`). A guard case only: it passes today |
| 4 | Answer of Q343-1 (2026-12-23): (a) the probe verdict is of the whole tuple: `fits` only when each pair (hash, compiler) of the chosen tuple has a real recorded `pass`; (b) a recorded real `pass` gives `fits` also with `--no-probe` |
| 5 | User decision (2026-12-23): the rerun with the age off uses the recorded probe facts (R-C17). A pair with a real recorded `fail`, `hang` or `crash` on the compiler of the tuple is not fit, so such a tuple is never chosen and never called `fits` or `should fit`. When no other tuple works, the hidden release gets case 2. Only a rank 1 or rank 2 fact stops a tuple; an inferred fact is as no fact (approved 2026-12-23) |
| 6 | User decision (2026-12-23, TW24 accepted): case 2 for a release whose tuples a recorded `fail`, `hang` or `crash` stops: `  <id> <version> was released <n> ago, less than min-release-age (<m>) ago. It does not fit (a probe failed).` (compiler form with no version). `It is not checked.` stays for no tuple and for a missing header fact. `--json`: `"fits":false`, `"probed":true`. Reading (R-C18 case 2f): the rerun with the recorded facts finds no tuple, and the same rerun on the header facts alone finds a tuple T; each hidden release of T gets the line, the other hidden releases keep `It is not checked.` |

## 2. Rules

Resolution R-C17, R-C18, R-C20, R-C21 (changed), R-AL11, R-AL12, R-EF1, R-EP8, R-EP9, R-SP6, R-SP8, R-C15, R-C19; CLI R-EC10, R-FL7, R-J5.

## 3. The probe verdict (Resolution R-C18 case 1, from the design)

| Item | Reading | Source |
| --- | --- | --- |
| The rerun | Runs no probe. It uses the unit facts that Talon has (`compat.db`): a pair with a real recorded `fail`, `hang` or `crash` is not fit (decision 5), and a pair (hash, compiler) with no fact or with only an inferred fact is fit, as in probe mode `Off` | R-C17, R-EP8, R-EP9, R-AL15 |
| The compiler of the tuple | The held nightly; or the compiler of the free compiler slot that the rerun chose; none with `--no-check` | R-EP9, Q744 (2) |
| A verdict | A real `pass` of the pair: rank 1 (`compat.db`) or rank 2 (the registry matrix) of R-EF1. An inferred fact is no verdict | R-EF1, R-EP8 |
| The tuple has a probe verdict | Each pair (hash, the compiler of the tuple) of the releases of the tuple (the packages and the platform) has a verdict. All lines of one tuple have the same form | Q744 (1), (4) (a): the whole tuple |
| No verdict (case 1b) | `--no-check` (no compiler); a pair with no real `pass` (no row, a row of another compiler, `--no-probe` with no row). A recorded real `pass` counts with `--no-probe` | Q744 (1), (4) (b) |
| Case 2 (`It is not checked.`) | The rerun finds no tuple (not case 2f), or it needs a header fact that Talon does not have. A missing probe fact is no longer case 2 (it is case 1b) | R-C17, R-C18 (changed), Q744 (5) |
| Case 2f (`It does not fit (a probe failed).`) | The rerun with the recorded facts finds no tuple, and the same rerun on the header facts alone finds a tuple T: each hidden release of T. `fits` `false`, `probed` `true` | R-C18 case 2f, R-C21, Q744 (6) |

## 4. Output (proposed, R-OUT2, TW24)

| Item | Proposal |
| --- | --- |
| Case 1b, package | `  json 2.3.0 should fit (not probed), but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC.` |
| Case 1b, compiler | `  nightly-2026-10-14-4c4c4c4 should fit (not probed), but it was released 21h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 15:00 UTC.` |
| Fix block of case 1b | The same as case 1a (the version line or the compiler line, then the settings lines) |
| Place of the lines | After the first line and after the cause lines of R-AL11 |
| One fix block | When the failure has an R-AL12 block: (1) the R-C20 command lines (version line, compiler line), (2) the R-AL12 options, with option 1 (`tln roc use <id>`, also `(the oldest nightly that works)`) left out when (1) has a compiler line, (3) the R-C20 settings line and exclude lines |
| `--json` | `{"id":...,"version":...,"published_at":...,"old_enough_at":...,"fits":true,"probed":false}`. `probed` comes after `fits`. `probed` is `false` in each `"fits":"not checked"` row. `error.details` keeps the fields of R-AL17 (`compiler`, `causes`, `hint`), then `hidden_by_age`, `min_release_age`, `fix`. `fix` has the R-C20 lines only |

Example (L2 `upgrade/q744-free-nightly-hidden` run 4, `tln upgrade`):

```text
tln: error[no_tuple]: no tuple works: the unit check on nightly-2026-10-09-9d9d9d9 fails for acme/lib 1.1.0 (no module is named); acme/lib 1.0.0 (no module is named); the platform acme/pfx 0.1.0 (no module is named)
  acme/lib 1.1.0 fails on nightly-2026-10-09-9d9d9d9 .. nightly-2026-10-12-2a2a2a2
  acme/lib 1.0.0 fails on nightly-2026-10-09-9d9d9d9 .. nightly-2026-10-11-1f1f1f1
  the platform acme/pfx 0.1.0 fails on nightly-2026-10-12-2a2a2a2
  nightly-2026-10-14-4c4c4c4 should fit (not probed), but it was released 21h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 15:00 UTC.
  fix: tln roc use nightly-2026-10-14-4c4c4c4, then run the command again
       or tln upgrade roc
       or set min-release-age in [resolution] of talon.toml, or in config.toml (R-C7)
       or add roc-lang/nightlies to min-release-age-exclude (R-C11)
```

## 5. Tests

| Layer | Case | Checks | State |
| --- | --- | --- | --- |
| L0 | `tests/unit/NotupleageTest.roc`, 4 new rows: `--no-check` (`compiler` `Err(None)`) gives case 1b for a package; the verdict table (both pass: `fits`; no row of the hidden release, rows of another nightly, no row: `should fit (not probed)`); a compiler with `probed: False`; `explain_compilers` with `probed` | R-C18, R-C20, R-C21, R-EF1, R-EP8 | red |
| L0 | Same file, 16 rows of slice 328: they pass `verdicts: all_pass` (each hash has a `pass` on the held nightly), so the texts stay `fits`; the JSON rows get `"probed":true` or `"probed":false` | R-C21 | red (5 rows), compile |
| L2 | `upgrade/q744-free-nightly-hidden` (new, 4 runs): `upgrade roc` with passes on n14 (case 1a), the same with `--json`, the same with a snapshot before n14 (no line, R-C19), `tln upgrade` with no lib row on n14 (case 1b) | R-C17, R-C18, R-C19, R-C20, R-C21, R-SP6, R-SP8, R-AL12 | red |
| L0 | Same file, 2 rows after the review (a json 2.3.0 with its own hash `h_b`): (1) a recorded `fail` of json 2.3.0 on the held nightly, a `hang` of it, a `fail` of the held platform: case 2f, `It does not fit (a probe failed).`, the fix block with the settings lines only, `"fits":false,"probed":true`; a `fail` on another nightly only: case 1b; both `pass`: case 1a. (2) Whole tuple: json 2.3.0 has a `pass`, the held platform has no row: case 1b | R-C17, R-C18, R-C21, R-EF1, R-EP8, R-EP9, Q744 (4) (a), (5), (6) | red |
| L2 | `upgrade/q744-free-nightly-hidden` runs 5 and 6 (added after the review): `upgrade roc --no-probe` with the passes of run 1 (case 1a, the text of run 1, Q744 (4) (b)); `upgrade roc` with a recorded `fail` of the platform pfx 0.1.0 on n14, the only tuple with n14 (the packages are held): case 2f `It does not fit (a probe failed).`, then `fix: tln roc use <id>` (R-AL12 option 1 stays: case 2f has no R-C20 command line), the settings line and the exclude line | R-C17, R-C18, R-C20, R-AL12, R-EP9, Q744 (4) (b), (5), (6) | red |
| L2 | `upgrade/ur9-no-tuple-run` (edited by hand): no row on n14, so case 1b, and the R-C20 compiler line replaces `tln roc use <id>` | R-C17, R-C18, R-C20, R-AL12 | red |
| L2 | `registry/q733-add-young-only`, `-json`, `q733-compiler-hidden`, `q733-dry-ingest-fail` (`--no-check`); `resolve/q733-install-young-key`, `resolve/rs-failures` run 4 (no `compat.db`): `fits` becomes `should fit (not probed)`, `"probed":false` (edited by hand) | R-C18, R-C21 | red |
| L2 | `upgrade/ur6-moves` run 9: a movable nightly, n14 not installed: no compiler line (rules note only) | R-C17, Q733 (15b) | guard, green |
| L2 | `tool/q744-install-dry-run` (new): `tool install acme/x --dry-run` and with `--json`: exit 2, `tln: error[usage]: flag '--dry-run' is not for 'tool install'` | R-FL7, R-EC2, R-J1 | guard, green |
| L3 | No L3 file has the text | | |

The L0 API is a proposal of the test agent (the code agent may dispute the names): `NoTupleAge.explain` takes one more field `verdicts : { compiler : Try(Str, [None]), checks : List(Db.Fact) }`, and each hidden compiler of the caller (`explain`, `explain_compilers`) has one more field `probed : Bool`. After the review, `verdicts.checks` also decides the rerun (decision 5): the code today reruns `Oracle.step` on the header facts only, so a recorded `fail` must now stop a tuple of the rerun (for example a rerun through `Oracle.step_probed` with probes `Off` and the checks of the compiler of the tuple; the choice is the code agent's). The same holds for the rerun of the free compiler slot in `PickFlow` (L2 q744 run 6).

## 6. Red output (2026-12-23)

| Run | Result |
| --- | --- |
| L0 `NotupleageTest` in the real tree | Compile error: `type mismatch` at the new `verdicts` field and the `probed` field of the compilers (the signature has no such field yet) |
| L0 against a local copy of `cli/lib` with the new signature and the old behavior (in `.tmp/`, not kept) | 9 of 20 fail with a wrong value (no `probed` field, `fits` in place of `should fit (not probed)`), 11 pass. With a quick prototype of the rule: 20 of 20 pass |
| L2 full run | 1230 passed, 8 failed: the 8 cases above, each in stderr or stdout only |
| After the review: L0 `NotupleageTest` in the real tree | The same compile error (the new rows use the same `verdicts` field) |
| After the review: L0 against a local copy of `cli/lib` with a quick prototype (the new signature, `probed`, a rerun that drops a tuple with a recorded non-`pass` row on the compiler; in `.tmp/`, not kept) | 22 of 22 pass. With the first prototype (a rerun through `Oracle.step_probed`, probes `Off`) 2 of 22 failed: it made a pair with no fact not fit, so it is no model for R-EP9 |
| After the review: L2 full run (6 runs in `upgrade/q744-free-nightly-hidden`) | 1230 passed, 8 failed: the same 8 cases. In q744, run 5 gives the R-AL12 line `fix: tln roc use nightly-2026-10-14-4c4c4c4 (the oldest nightly that works)` and no n14 line; run 6 gives `fix: tln roc use <id>` with no n14 line and no settings lines. calls.log and tree.diff match |
| Round 3 (text `It does not fit (a probe failed).`, `"fits":false,"probed":true`): L0 against a prototype copy in `.tmp/` (not kept) | 22 of 22 pass; the real tree: the same compile error |
| Round 3: L2 full run | 1230 passed, 8 failed: the same 8 cases; q744 run 6 expects the new line |

## 7. Out of scope

| Item | Note |
| --- | --- |
| `update` and `install` with a free compiler slot | The rule covers them (R-C17 changed). No L2 case: no world of the tests has one |
| `min-release-age-exclude = ["roc-lang/nightlies"]` with `upgrade roc` | upgrade/ur8-exclude-nightly: the nightly is not hidden, so no line |
| The R-AL12 hint names a nightly after the snapshot (q744 run 3) | Behavior of before the slice, not changed |

## 8. Questions

| # | Question | Proposal |
| --- | --- | --- |
| Q343-1 (TW17) | (a) Is the verdict of the whole tuple, or only of the pairs that hold the hidden release? (b) With `--no-probe`, does a recorded real `pass` give `fits`? | Closed 2026-12-23: (a) the whole tuple, (b) yes (Design Q744 (4)). No open question |

## 9. Disputes (from the code agent)

## 10. Verify results
