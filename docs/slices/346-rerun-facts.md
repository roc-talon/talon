# Slice 346: the facts of the `no_tuple` rerun, the installed movable nightly, and the 2f line after the cut (Design Q747)

Phase: P1. Status: tests (red), for the human review. Test agent: this file, the design text, the tests. Code agent: after the review.

Source: the limits of slice 343 (`docs/slices/343-not-probed.md`), the analysis of 2026-12-25, and the user decisions of 2026-12-25.

## 1. User decisions (Design Q747, 2026-12-25)

| # | Limit | Decision |
| --- | --- | --- |
| 1a | The rerun of R-C17 sees a rank 1 (`compat.db`) or rank 2 (registry matrix) fact only when an earlier step loaded it | Fix it. The rerun loads the rank 1 facts of `compat.db` and the rank 2 rows of the closure answers in memory for its pairs: each release of its slots (the hidden releases too, the current and held values) on each compiler of the rerun. No network read, no probe, no download. A young compiler outside the window of the closure request has no rank 2 row (that would need a network read): no fact |
| 1b | A rank 2 `fail` in the rerun | It stops the tuple: case 2f (`It does not fit (a probe failed).`). R-EF3 gets the exception "except in the rerun of R-C17". Q744 (5) is the later, specific decision |
| 2 | The movable nightly of `tln upgrade X` | A nightly that is installed and hidden only by `min-release-age` is a hidden release of R-C17: the R-C18 compiler line, and `tln roc use <id>, then run the command again` (R-C20) when it fits. A nightly that is not installed stays out (Q733 (15b)); upgrade/ur6-moves run 9 stays as it is |
| 3 | The cut to the 3 newest hidden releases of a slot | Show the 3 newest, then each 2f release that the cut hid. The newest-first order stays. `and <N> more` counts only the releases with no line. The same rule for the compilers |

## 2. Rules

Resolution R-C17, R-C18, R-EF3 (changed), R-C15, R-C19, R-C20, R-C21, R-EF1, R-EP8, R-EP9, R-SP23, R-SP24, R-RP4, R-VA6; CLI R-EC10 (changed: names Q747); Registry R-AP16.

### 2.1 Design edits

| File | Rule | Change |
| --- | --- | --- |
| DESIGN.md | Q747 | New row after Q746 |
| DESIGN-RESOLUTION.md | R-C17 | (a) An installed nightly that the age alone hides from the movable nightly of `tln upgrade X` is a hidden release (Q747 (2)). (b) The rerun loads the rank 1 and in-memory rank 2 facts of its pairs itself; a rank 2 `fail` stops a tuple there (Q747 (1)) |
| DESIGN-RESOLUTION.md | R-C18 | A 2f release that is not one of the 3 newest also gets its line; `<N>` counts the hidden releases with no line (Q747 (3)) |
| DESIGN-RESOLUTION.md | R-EF3 | The exception: in the rerun of R-C17 a rank 2 `fail` stops a tuple (Q747 (1)) |
| DESIGN-CLI.md | R-EC10 | Names Q747 |

## 3. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| The pairs that the rerun loads | Each release of each slot of the rerun step (the candidates in the ranges, the hidden ones too, and the current and held values) on each compiler of the rerun (the held nightly; for a free or movable compiler slot, each compiler of its domain with the age off), less the pairs that the search loaded already. At most one `Facts.load!` call for each rerun (one `db_query ... facts=<N>` line in `calls.log`), and none when no key is new (every pair is loaded already, or `--no-check`: no compiler). User decision 2026-12-25 | Q747 (1) (a), R-C17 |
| The rank 2 rows | The `runs` of the closure answers that the command has (the first answer and the answer of the second search of R-SP24). No new closure query | Q747 (1) (a), R-AP16, R-SP24 |
| A rank 2 `fail` | Stops the tuple in the rerun only. It must not go into the facts of the main search (there it stays as an inferred fact, Q393, and the main search probes the pair) | Q747 (1) (b), R-EF3 |
| The hidden compilers of a movable nightly | The compilers that `NightlyPlan.movable` gives with the age off and not with the age: installed (or on `PATH`), not older than H, in the range, the `nightly` switch, after `min-release-age-exclude` and the snapshot. H is never one (R-C9) | Q747 (2), R-C15, R-C19, R-SP23, R-RP4 |
| The header loop of the rerun | When a recorded fail stops a release, the rerun can need the header of the next release. The rerun asks for the missing headers (`NoTupleAge.needs`) and reads them from the local package cache (`PickLoop.known_facts!`), at most 8 rounds. Local reads only: no network read, no probe, no download (R-C17). Its `read_files` lines are accepted (user decision 2026-12-25) | R-C17, R-AL15 |
| The list of installed compilers | The list that the second search read (`list_dirs <home>/.cache/roc/toolchains`). No second read | Q747 (2) |
| The lines after the cut | The 3 newest, then the 2f lines that the cut hid, all in the newest-first order. T has at most one release in each slot, so a slot has at most 4 lines and the `and` line | Q747 (3), R-C18 |
| `--json` | No change: `hidden_by_age` lists all hidden releases, newest first | R-C21 |

## 4. Output

No new text: each line is a line of Q744 (R-C18 case 1a, 1b, 2, 2f; R-C20). The only new form is the place of a 2f line after the 3 newest (Q747 (3)).

Example (L2 `registry/q747-2f-cut`, `tln add acme/known` with `strategy = "lowest"`):

```text
tln: error[no_tuple]: no tuple works: known has no release that satisfies * (5 releases, 0 outside the ranges, 5 too new (5 hidden by min-release-age, 0 after the snapshot))
  known 1.5.0 was released 11h ago, less than min-release-age (2d) ago. It is not checked.
  known 1.4.0 was released 12h ago, less than min-release-age (2d) ago. It is not checked.
  known 1.3.0 was released 13h ago, less than min-release-age (2d) ago. It is not checked.
  known 1.1.0 was released 15h ago, less than min-release-age (2d) ago. It does not fit (a probe failed).
  and 1 more hidden by min-release-age
  fix: set min-release-age in [resolution] of talon.toml, or in config.toml (R-C7)
       or add acme/known to min-release-age-exclude (R-C11)
```

Example (L2 `upgrade/q747-movable-installed`, `tln upgrade jb`, n14 installed):

```text
tln: error[no_tuple]: no tuple works: the releases of libd, cored, jb, pf do not fit together (R-C2, R-C3)
  nightly-2026-10-14-4c4c4c4 should fit (not probed), but it was released 21h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 15:00 UTC.
  fix: tln roc use nightly-2026-10-14-4c4c4c4, then run the command again
       or set min-release-age in [resolution] of talon.toml, or in config.toml (R-C7)
       or add roc-lang/nightlies to min-release-age-exclude (R-C11)
```

## 5. Tests

| Layer | Case | Checks | Rules | State |
| --- | --- | --- | --- | --- |
| L0 | `tests/unit/NotupleageTest.roc`, new row 1: 5 hidden json releases, the oldest (2.3.0, its own hash `h_b`) has a recorded `fail` on the held nightly, the 4 newer ones conflict by their headers: the 3 newest `It is not checked.`, then `json 2.3.0 ... It does not fit (a probe failed).`, then `and 1 more`; `hidden_by_age` has all 5 | R-C17, R-C18, R-C21, Q744 (6), Q747 (3) | red (wrong value) |
| L0 | Same file, new row 2: the 2f release is one of the 3 newest: no extra line, `and 2 more` | R-C18, Q747 (3) | guard, green |
| L0 | Same file, new row 3: `explain_compilers` with 5 hidden compilers, none fits, the oldest `probed: True`: 3 newest, the 2f line, `and 1 more`; with 4 compilers: 4 lines, no `and` line | R-C18, R-C20, Q733 (15) (d), Q747 (3) | red (wrong value) |
| L0 | `tests/unit/HiddenmovableTest.roc` (new, driver `l0-44.roc`): `NightlyPlan.hidden_movable` (a proposal of the test agent): an installed n6 (1 day old) is hidden; not installed, `min_age` 0, `min-release-age-exclude = ["roc-lang/nightlies"]`, a snapshot, the range `=n4`, the switch off, H itself: not hidden; with `min_age` 6 days: n5 and n4, not n2 (older than H); the other tag form of n5 | R-C17, R-C15, R-C19, R-C9, R-SP23, R-RP4, R-CV1, Q733 (15b), Q747 (2) | red (compile: the name does not exist) |
| L2 | `registry/q747-held-recorded` (new, 3 runs): the world of q733-add-young-only with the check on. Run 1: `compat.tsv` `pass` of known 1.1.0 and of pfx on H: `known 1.1.0 fits, but ...`. Run 2: `fail` of known 1.1.0 on H: `known 1.1.0 ... It does not fit (a probe failed).`, settings lines only. Run 3: run 2 with `--json`: `"fits":false,"probed":true` | R-C17, R-C18, R-C20, R-C21, R-EF1, R-EP9, Q747 (1) (a) | red |
| L2 | `registry/q747-rank2-pass` (new): no `compat.tsv`, a `bot` `pass` of known 1.1.0 and pfx on H in the closure answer: `fits` | R-C17, R-C18, R-EF1, R-AP16, Q747 (1) (a) | red |
| L2 | `registry/q747-rank2-fail` (new): a `bot` `fail` of known 1.1.0 on H in the closure answer: case 2f | R-C17, R-C18, R-EF3, R-EP8, Q747 (1) (b) | red |
| L2 | `registry/q747-2f-cut` (new): 5 hidden releases of known, `strategy = "lowest"`, a `fail` of each on H: the 3 newest, the 2f line of 1.1.0, `and 1 more` | R-C17, R-C18, R-C20, R-VA6, Q747 (1) (a), (3) | red |
| L2 | `upgrade/q747-movable-installed` (new): the world of ur6-moves run 9 with n14 installed: case 1b compiler line, `fix: tln roc use nightly-2026-10-14-4c4c4c4, then run the command again`, the settings and exclude lines | R-C17, R-C18, R-C20, R-C15, R-SP23, R-SP24, R-RP4, R-EP9, Q747 (2) | red |
| L2 | `upgrade/ur6-moves` run 9: n14 not installed: no compiler line | R-C17, Q733 (15b) | guard, green (no edit) |

Each new L2 case: `expect/calls.log`, `expect/tree.diff` and `expect/exit` were made with UPDATE=1 before the code of the slice (read: no `/home/` path, exit 0 of the harness, each run `exit 10`). One line was added by hand at the end of each run: `db_query <home>/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts=<N>` (the load of section 3). After the code (2026-12-25) the counts were checked against the actual calls: the registry cases keep their line; `upgrade/q747-movable-installed` has no line (no key is new, user decision 2026-12-25). expect/stderr and the JSON of expect/stdout were written by hand.

### 5.1 Existing cases that changed (calls.log only, edited by hand after the code, 2026-12-25)

The design allows the reads: R-C17 forbids a network read, a probe and a download, not a local read (Q747 (1) (a)). The text, the exit code and the file tree of each case do not change. The places and counts are those of the actual output of the code.

| Case | Added line(s) | Why |
| --- | --- | --- |
| `resolve/q733-install-young-key` | `db_query $HOME/.cache/roc/talon/compat.db busy_ms=5000 format=1 facts=3` at the end of the run | A held compiler, a failure of the header facts alone: no pair was loaded |
| `resolve/rs-failures` run 4 | `db_query ... facts=5` at the end of run 4 | The same |
| `moves/hm1-noninteractive` (the run with `json 2.2.0 ... It is not checked.`) | `db_query ... facts=11` at the end of that run | A held compiler; the pairs of the rerun were not loaded |
| `upgrade/q744-free-nightly-hidden` runs 1, 2, 5, 6 | `db_query $HOMEn/... facts=1` at the end of each run | The wide load did not load every pair of the rerun: the pair (lib, hash 37yc..., n14) was not loaded, so one key is new |
| `upgrade/q744-free-nightly-hidden` run 4 | `read_files $HOME4/.cache/roc/packages/7nSfgZRxD962BZE1AZZuYbyCJD5SgeG4HtEDLe355p8A/main.roc` | The header loop of the rerun (section 3) |
| `upgrade/ur9-no-tuple-run` runs 1, 2 | `db_query $HOMEn/... facts=1` at the end of each run | As q744 runs 1, 2 |
| `registry/q733-add-young-only`, `-json`, `q733-compiler-hidden`, `q733-dry-ingest-fail` | No change | `--no-check`: no compiler, no key |

## 6. Red output (2026-12-25)

| Run | Result |
| --- | --- |
| L0 `tests/unit/l0-8.roc` (NotupleageTest and the other modules of the driver) | 234 tests: 232 passed, 2 failed: new rows 1 and 3 (the text has the 3 newest and `and 2 more`, no 2f line). New row 2 (guard) passes. The JSON part of row 1 already matches |
| L0 `tests/unit/l0-44.roc` | Compile error: `lib.NightlyPlan.hidden_movable does not exist` |
| L2 `q747- ur6-moves q744- q733- ur9-no-tuple` | 12 passed, 5 failed: the 5 new q747 cases. Each fails on the text (`should fit (not probed)` in place of `fits` or of the 2f line; no compiler line in q747-movable-installed; no 2f line after the cut) and on the missing `db_query` line. All guards pass |

## 7. Out of scope

| Item | Note |
| --- | --- |
| A rank 2 row of a young compiler outside the window of the closure request | Needs a network read: no fact (R-EP9), as before |
| A pure function for the list of pairs (for example `PickLoop.rerun_keys`) | The code agent may make one; then an L0 test for it is a later addition |
| The movable nightly of a user-channel build (R-RP4, Design Q709) | `movable!` adds newer installed builds of the channel with no age check, so none is hidden |

## 8. Questions

| # | Question | Proposal |
| --- | --- | --- |
| Q346-1 (TW17) | The analysis questions Q-1 to Q-3 | Closed 2026-12-25 by the user decisions (section 1). No open question |

## 9. Disputes (from the code agent)

## 10. Verify results
