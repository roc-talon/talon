# 306 No R-C8 warning for 2 direct series of one package

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-09. Design: Q713 (6), Q714 (the 4 rulings of the questions Q1 to Q4 of this slice), Resolution R-C8. Rules: R-C8, R-CM9, R-H4, R-AD19, R-AD23, R-AD26, R-I9, Q11 (Add).

Reason: a user can add a second series of one package on purpose (for example `json` 2.0.0 and `json1` 1.1.0), to move in steps. Q713 (6): Talon prints no warning when both series are direct entries of the app header. The warning stays when a series comes only through a dependency.

## 1. The rule

| Series of one form in the closure | Warning R-C8 |
|---|---|
| Each series has a direct row (a header entry of the app) | none (changes in 306) |
| 1 series or more have no direct row (they come only through a dependency) | yes (no change) |
| A path entry or a foreign entry | never a clash (no change) |

Code (read, not edited): `Closure.clashes` and `Closure.notes` in `cli/lib/Closure.roc` (line 127, 147). `Row.direct` says whether a row is a header entry. The notes go to stderr in `Ls.roc`, `Why.roc` and the closure walk of `install`, `update`, `upgrade` and `verify` (`ResolveBase.roc` line 620).

## 2. The check "tln add <pkg>@<other series> --as <alias>" (Q713 (6), "not checked in the code")

| Layer | Result today (the real code, 2026-12-09) |
|---|---|
| L0 `AddTest.roc` line 126 (Q11, `--as`) | `add roc-lang/http@2 --as http2` with `http` in the header: `Insert` of `http2` (guard, already green) |
| L2 `add/ad306-add-second-series-as` | `tln add acme/json@1 --as json1 --no-check`: the header gets `json1: ...acme/json/releases/download/1.1.0/...`, `talon.toml` gets `json1 = "^1"`, exit 0. It works today. The only red part is the stderr warning (2 lines, one for `add` and one for `list`). |

Result: the second entry can be added. R-I9 refuses a second entry for the same group only. Without `--as`, Q11 moves the one entry of the repo to the new series (`Update`, AddTest line 124): that is the design and it stays.

## 3. Tests

| Layer | Case | Rules | Checks | State |
|---|---|---|---|---|
| L0 | `tests/unit/ClosureTest.roc`, expect "no clash when every series of the form is a direct entry" | R-C8 R-CM9 Q713 (6) | `clashes` and `notes` of 2 direct series and of 3 direct series are `[]`. Rows: 2 forms, `xml` with 2 direct series and `json` with a dependency-only series: only `json` is a clash. | red (failed, 1 expect) |
| L0 | `tests/unit/ClosureTest.roc`, expect "guard (green before 306)" | R-C8 Q713 (6) | 2 direct + 1 dependency-only series, 1 direct + 1 dependency series, 2 dependency series: one clash of `acme/json`, one note | green now, must stay green |
| L2 | `closure/c306-two-direct-series` | R-C8 R-CM9 R-H4 Q713 (6) | `tln list`: `json` 2.0.0 and `json1` 1.0.0 are direct entries. stdout is the list, stderr is empty. | red |
| L2 | `closure/c306-two-direct-one-dep-series` | R-C8 R-CM9 Q713 (6) | `json`, `json1` direct; `parser` 1.0.0 names `json3` (3.0.0). The warning stays: `warning: acme/json has 3 series in the closure: 2 via json, 1 via json1, 3 via parser. ...` | green now (guard) |
| L2 | `add/ad306-add-second-series-as` | R-AD19 R-AD23 R-AD26 R-I9 R-C8 Q713 (6) | `add acme/json@1 --as json1 --no-check`, then `list`: the entry is added (header, `talon.toml`), the list has 2 direct series, stderr is empty | red on stderr only |
| L2 | `closure/c306-direct-and-dep-series` | R-C8 Q714 (Q1) | `json` 2.0.0 and `json1` 1.0.0 are direct, and `parser` 1.0.0 also names json 1.0.0. The row of that release is direct (the list shows `json1 ... direct`), so no warning. | red (the warning is printed) |
| L2 | `closure/c306-json-two-direct-series` | R-C8 R-CM9 R-J2 R-J3 Q714 (Q3) | `list --json`: `data.series` is `[]`, `data.packages` has `json` 2.0.0 and `json1` 1.0.0 (both `direct`), stderr empty. Then `why json1` and `why json`: they show no clash today (only the entry and its alias) and none after. | red on stderr and on `data.series`; the 2 `why` runs are guards |
| L2 | `workspace/ws306-member-direct-series` | R-C8 R-WS1 Q714 (Q4) | Workspace with members a and b. a has `json` and `json1` in its own header: no warning. b has `json` direct and json 1.0.0 only through `parser`: the warning stays (`2 via json, 1 via parser`). | red (a warns too) |
| L0 | `tests/unit/ListingTest.roc`, last expect | R-C8 R-CM9 Q714 (Q3) | `Listing.data` of 2 direct rows: `series` is `[]`, both packages are in `packages` | red |

The cases already in the tree for the warning through a dependency stay as they are, and they are guards: `upgrade/ug1-flow`, `upgrade/ug5-exclude`, `closure/cl1-flow` (`2 via text, 1 via web`), `verify/au7-direct` (series 1 is not in the header `u1`), and L3 `list/ls1-list` (`1 via web, 2 via util`).

### 3.1 Red output (the real `tln` of this tree, 2026-12-09)

| Case | Actual output (pre-fix) | Why it is the right red |
|---|---|---|
| L0 first expect | `[dbg] [("2 direct", ["warning: acme/json has 2 series in the closure: 2 via json, 1 via json1. ..."]), ("3 direct", ["warning: acme/json has 3 series ..."])]` | `clashes` has no `direct` test |
| `c306-two-direct-series` | stderr: `warning: acme/json has 2 series in the closure: 2 via json, 1 via json1. The types of the 2 series are different types.` (expected: empty). stdout, calls.log and tree equal. | the warning is printed today |
| `ad306-add-second-series-as` | the same line twice on stderr (expected: empty). stdout (the add result and the list), calls.log and tree equal. | same cause |
| `c306-two-direct-one-dep-series` | all equal | guard |

## 4. Existing cases that change (stderr only, the warning lines are removed)

The design is clear for these 3: every series of the form is a direct entry (`json`, `json1`, `json3` in the header of `u1`). I changed the expected `stderr` of each. All 3 are red now for this reason only (the warning line is the only difference). For the human review.

| Case | Change | Reason |
|---|---|---|
| `update/au7-direct-series` | 1 line removed (`3 series: 2 via json, 1 via json1, 3 via json3`) | 3 direct series |
| `update/au7-direct-held-move` | 1 line removed (`2 series: 2 via json, 1 via json1`) | 2 direct series |
| `update/au7-direct-offline` | 2 lines removed (the same 3-series line, 2 runs) | 3 direct series |

No change (checked): `verify/au7-direct`, `upgrade/ug1-flow`, `upgrade/ug5-exclude`, `closure/cl1-flow`, `list/ls1-list` (L3). The mutation list `tests/tools/mk-audit.py` has the warning text too: not edited (tools are out of my scope); the code agent reads it.

## 5. Output (proposed, TW24)

| Item | Proposal |
|---|---|
| Text of the warning that stays | The text of today, unchanged. It lists all series of the form (also the direct ones), for example `3 series ...: 2 via json, 1 via json1, 3 via parser`. See Q2. |
| `expect/` files of the 3 new cases | stdout, calls.log and tree.diff were made from a run (UPDATE=1 on the 3 new cases only) and read; the stderr files were set by hand. `c306-two-direct-one-dep-series`: the line text is a proposal. |
| Design needs no output change | The 2 direct series have no note and no replacement line. |

## 6. Questions (TW17) and the rulings

Q1 to Q4 are answered by the human, 2026-12-09. They are in Design Q714 and in Resolution R-C8: cite those, not this file.

| # | Question | Answer (Design Q714, R-C8) | Tests |
|---|---|---|---|
| Q1 | A series that is a direct entry and also comes through a dependency | It is direct: no warning | `c306-direct-and-dep-series` |
| Q2 | When the warning stays, which series does the line list | All series (the text of today) | the 2 guards (`c306-two-direct-one-dep-series`, L0) |
| Q3 | `list --json` `data.series` and `tln why` | They stop reporting a clash of 2 direct series. `data.packages` still lists both series. `why` prints no clash today | `c306-json-two-direct-series`, the L0 Listing expect |
| Q4 | A workspace | An entry in the app header of a member is direct for that member | `ws306-member-direct-series` |
| Q5 | Which commands print the notes | No answer needed: the fix is in `Closure.clashes` and `Closure.notes` (the notes of each member closure, deduplicated by `ResolveBase`) | see below |

Reading of Q3 (my interpretation, for the review): "data.series still lists both series, with no clash mark" is read as: `data.series` (the list of clashes) is `[]`, and both series stay in `data.packages`. If `data.series` must hold the 2 series with a flag, the L0 expect and the L2 stdout change.

Commands that print the R-C8 notes (from the code and from the cases): `list`, `ls` (Ls.roc, each member), and the closure walk of `install`, `update`, `upgrade`, `verify` and `add` (`ResolveBase.roc` line 620; `add` shows it in `ad306`). `why` does not print them (`Ls` is called with `notes` false). All use `Closure.notes`.

## 7. Other CLI points that follow from Q705, Q706, Q713 (no test: the design is not clear or not designed)

| Point | Source | Status |
|---|---|---|
| `tln audit`, `tln update`, `tln upgrade`: a warning from a broken-version report of the package owner, through the channel of R-AU7 | Q705 | Not designed: route, table, signature and texts need a registry slice and a CLI slice. No test. |
| The report does not remove a version from selection (that is yank, Registry 7.2) | Q705 | Nothing to test now. |
| `direct` adapter stays replaceable (R-DI14) so that an official Roc index can be read later | Q713 (5) | No behavior now. |
| Install and build work with no index call (R-DI1) | Q713 | Existing rule, existing tests. |
| The `previous` header field is ignored | Q713 (3) | Not tested: no case with a `previous` field exists. A guard case is possible (TW17: what does the reader do with an unknown field, drop it on write or keep it? The design says "ignores"). |
| No key that excludes versions of a dependency from `update` and `upgrade` | Q713 (2) | Nothing to build now. |
| A bundle file name that starts with the version is legal. R-DI5 takes the one `X.Y.Z` run anywhere in the URL. A version in both the tag and the file name is refused. | Q713 (7) | "No design change". Not part of 306. Check that a case with this name form exists (`grep` in the code agent step). |
| Another host than `github.com`, own distribution, mirror, private packages | Q706 | Open, not designed. No test. |

## 8. Verify (code agent)

| Step | Check |
|---|---|
| 1 | `scripts/test.sh l0 l2 l3` pass: the L0 expect, `c306-two-direct-series`, `ad306-add-second-series-as` and the 3 changed `au7-*` cases turn green. The guards stay green. |
| 2 | `MISSING=1 scripts/rules.sh R-C8` lists no gap for Q713 (6) |
| 3 | The code agent answers (no open question) and reads `tests/tools/mk-audit.py` for the old text. |

## 9. Code (code agent)

| File | Change |
|---|---|
| `cli/lib/Closure.roc` | `clashes`: a form is no clash when every series of the form has a direct row (a series that is direct and also comes through a dependency is direct). `notes` and `Listing.data` use `clashes`, so all commands follow it. |

Not done: no other code. Two red-test defects are reported to the human: `tests/unit/ListingTest.roc` line 160 redeclares `walked` (duplicate definition, the file does not compile), and the guard expect of `tests/unit/ClosureTest.roc` (~line 490) has unused variables (a warning that fails the l0 file).
