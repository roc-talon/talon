# Slice 348: each group text once in a closure query (Design Q749)

Phase: P1. Status: tests (red), accepted by the user on 2026-12-26 (Q749-1 decided, TW24 proposals accepted). Test agent: this file, the design text, the tests. Code agent: after the review.

Source: slice 347 section 7.1 (open point: duplicate groups, Registry R-AP63), and the user decisions of 2026-12-26.

## 1. The gap

The registry reads one `group` text that is 2 or more times in `groups` as ONE ask: a release must fit all the filters of that text (Registry R-AP63). Nothing in `tln` merges such items. So a group sent 2 times with different ranges or series loses releases that one item needs: a real registry answers with no release of the group, and the command stops with exit 10, or it chooses an old version.

| Way | Example (body before the slice) | Before slice 347 |
| --- | --- | --- |
| `tln add X` and a free header variable of the group of X | `{known, "~1.1", series "1"}`, `{known, "^3"}` | Yes |
| 2 free variables of one URL form, 2 series (a plain `update`, and the second query of a held move) | `{json, "^2.5", "2"}`, `{json, ">=1.0.0, <2.0.0", "1"}` (registry/of6-online-count-series) | Yes |
| A want (Design R-I8, Q748) and a free header variable of one group | `{known, "~1.1", "1"}`, `{known, "^3"}` | No (slice 347) |
| 2 wants of one package (2 keys, or `[dependencies]` and `[overrides]`) | `{known, "^1"}`, `{known, "^1.1"}` | No (slice 347) |
| 2 equal items | `{g, "^1"}`, `{g, "^1"}` | Yes |

The query of `tln outdated` (`IndexQuery.report_groups`) already sends each URL form once, with no series and no range (L0 `IndexqueryTest`, rule 3). The query of `tln why` and `tln audit` has no `groups`. The query of a successor (`SuccessorFlow`) has the group of one variable.

## 2. User decisions (Design Q749, 2026-12-26)

| # | Point | Decision |
| --- | --- | --- |
| 1 | Where | At one place for each query with `groups`: the first query (the header groups, the new names of `add` and `install <names>`, the wants) and the second query of a held move. `tln outdated` already sends each form once: it stays so |
| 2 | Same | The exact text of `group`. 2 spellings in different letter case stay 2 asks (slice 319) |
| 3 | Equal items | Merged too (one item) |
| 4 | Range | One covering range: from the lowest lower bound to the highest upper bound (`^1` and `^3` give `>=1.0.0, <4.0.0`). One item with no `range`: no range. No covering range can be written: no range |
| 5 | Series | Equal: kept. Different: dropped |
| 6 | Filter again | Each slot filters the candidates again with its own range and its own series: variables, wants, new names of `add` (R-AD35 step 5), `outdated` |
| 7 | R-AP16 | One sentence: the client sends each group text once. R-AP63 does not change (TalonRegistry slice 349, Q750) |
| 8 | Limit | R-AP46 counts the groups after the merge |

## 3. Rules

Registry R-AP16 (changed), R-AP63, R-AP46, R-AP78, R-AP74 row 3; CLI R-DI1 (changed), R-AD35 step 5 (changed), R-AD26; Resolution R-C1, R-SP23, R-SP24, R-OV1; Design R-ID2, R-I3, R-I5, R-I8, Q748, Q749 (new).

### 3.1 Design edits

| File | Rule | Change (quoted, added text) |
| --- | --- | --- |
| DESIGN.md | Q749 | New row after Q748: the question, the decisions (1) to (8) of section 2, the rows, and "Q749-1 (slice 348, Q348-1): what "no covering range can be written" means. Each `VersionReq` is one interval of versions, so one interval always covers the items. Decided by the user, 2026-12-26: only an item range that does not parse gives no range. All other ranges get the cover (`<1.0.0` and `>=2.0.0` give `>=0.0.0`). The TW24 text proposals of slice 348 are accepted." |
| DESIGN-REGISTRY.md | R-AP16 (`groups`) | At the end of the cell: "The client sends each `group` text once: it merges the items of one exact text into one item, with the covering range (none when an item has none or no covering range can be written) and the series only when all items have the same series, and each slot filters the answer again with its own range and series (Design Q749)." R-AP63 is not edited |
| DESIGN-CLI.md | R-DI1 | After "and the groups of the movable variables come in a second query.": "Each query sends each `group` text once: the items of one exact text are one item, with the covering range of their ranges and their series only when it is the same (Design Q749). So the answer can hold releases outside the range or the series of one variable, want or new name: each of them filters the candidates again with its own ranges and its own series (Resolution R-C1, Design R-ID2), also `tln outdated` for its `wanted` column." |
| DESIGN-CLI.md | R-AD35 step 5 | After "For a key of plain `tln install` the range is the range of the key in `talon.toml` (Design 4.3, Q748).": "When a header variable, another new name or another key has the same group text, the query has one merged item (R-DI1, Design Q749), and the candidates of the new name are filtered again with its own range." |

## 4. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| The text of a covering range | `>=<low>, <<high>` (3 parts each), or `>=<low>` when one range has no upper bound. Also when the cover is the set of one item (`^1` and `^1.1` give `>=1.0.0, <2.0.0`, not `^1`) | The example of the user (`>=1.0.0, <4.0.0`); one form, no special case |
| Equal range texts | The text as written (`^1` and `^1` give `^1`). Equal sets in different texts (`^1`, `>=1.0.0, <2.0.0`) are different: the written form | Decision 3 ("equal range") |
| A series and no series | Different: no series. No series means every series of the URL form (R-AP16) | Decision 5, as decision 4 for no range |
| The bounds of a range | Each comparator of `VersionReq` is one interval (`lower` inclusive, `upper` exclusive; `roc-semver` `Internal/Comparator.roc`), and an AND list is the intersection: one interval. `VersionReq.key_bounds` and `Semver.from_key` give its ends | roc-semver 0.2.1 |
| Where in the code | `ClosureRequest.request` merges the `groups` of the first query (and of the successor query); `LogSnapshot.second_request` merges those of the second query. So `ClosureIndex.query!` counts the groups after the merge (R-AP46, R-AP78) with no other change. `IndexQuery.sources` (the privacy guard) may keep the unmerged list: the guard checks each repository once | Decisions 1 and 8; a proposal for the code agent (dispute item) |
| The filter again | It already exists for each slot: Pick rule 2 (each open slot admits only the releases that its ranges admit, `Ranges.admits`), `Index.in_group` (a variable keeps the candidates of its URL form AND its series), `PickIndex.choose!` and `PickIndex.want_checked` (`Index.newest_admitted` with the own range). The candidates of a new name and of a want are the URL form only (R-AD35 step 5, Q748-2), and Pick rule 2 applies their own range. No new pure function. The L2 cases check it in stdout | `ClosureIndex` rule 4: "The solver applies the range" |
| `(n releases, a outside the ranges, ...)` of a no-tuple message | `n` counts the candidates of the slot in the answer. With a wider answer the counts can be larger than before for the same project. No text change | Pick `step` rule table; no case changes (the fake answer is static) |

## 5. Output (TW24 proposals)

None: the slice changes only the request body. The order of the merged list is a proposal: the merged item has the place of the first item of its group text, and the other items of that text are removed (the design gives no order).

## 6. Tests

| Layer | Path | Rules | Scenario | Key expected line | Red reason |
| --- | --- | --- | --- | --- | --- |
| L0 | `tests/unit/GroupmergeTest.roc` (new, driver `tests/unit/l0-46.roc`), expect 1: `ClosureRequest.merge_groups` (proposal) | R-AP16, R-AP63, Q749-3, Q749-4, Q749-5 | 15 rows of 2 items: equal items, `^1`+`^3`, `~1.2`+`^1.5`, `^0.2`+`^0.4`, `>=1.0.0, <1.5.0`+`^1.4`, `^1`+`^1.1`, `=1.2.3`+`^1.4`, `^1`+`>=2.0.0`, one with no range, different series, a series and none | `^1`+`^3` give `{g, no series, ">=1.0.0, <4.0.0"}` | Compile: `lib.ClosureRequest.merge_groups does not exist` |
| L0 | Same file, expect 2 | R-AP16, Q749-2, slice 319 | No duplicate, empty, 2 letter cases stay 2, the place of the merged item, 3 items, 3 items with one with no range | `[h, g, h, g]` gives `[h, g merged]` | Compile, as above |
| L0 | Same file, expect 3 (Q348-1 rows) | Q749-4, Q749-1 | `<1.0.0`+`>=2.0.0`, `<1.5.0`+`^1.4`, a text that does not parse | `>=0.0.0`; `>=0.0.0, <2.0.0`; no range | Compile, as above |
| L0 | Same file, expect 4 | R-AP16, R-AP46, R-AP78, R-SP24, Q749-1, Q749-8 | `ClosureRequest.request` with 299 groups and 2 items of one text: 300 groups, and `ClosureRequest.check` lets it go. `LogSnapshot.second_request` with 2 items of one text | `first.len() == 300`; second groups `[{g, ">=1.0.0, <3.0.0"}, h]` | Wrong value: 301 groups, the second list unmerged (seen with the compile errors) |
| L2 | `registry/q749-add-free-var` (new) | R-AP16, R-AP63, R-AD35, R-AD26, R-C1, R-ID2, R-I3, Q749 | p1: `known` 1.0.0 with `~1.1` (free), `add acme/known@^3 --as k3`. p2: `known` 3.0.0 with `^3.1`, `add acme/known@~1.1 --as k1`. The static answer holds 1.0.0, 1.1.0, 1.5.0, 3.0.0, 3.2.0 | Body `"groups":[{"group":"github.com/acme/known/releases/download/{v}/","range":">=1.1.0, <4.0.0"}]`; p1 `~ known: acme/known 1.0.0 -> 1.1.0`, `+ k3: acme/known 3.2.0`; p2 `~ known: acme/known 3.0.0 -> 3.2.0`, `+ k1: acme/known 1.1.0` | calls.log: 2 items of the group in each body. stdout is green (the filter again, a guard) |
| L2 | `registry/q749-want-free-var` (new) | R-AP16, R-AP63, R-I5, R-I8, R-AD35, R-C1, R-ID2, Q748, Q749 | The same with wants: p1 `k3 = "acme/known@^3"`, p2 `k1 = "acme/known@~1.1"` (plain `install`) | The same body and lines (no `talon.toml` line: the key is there) | calls.log, as above |
| L2 | `registry/q749-two-wants` (new) | R-AP16, R-AP63, R-I5, R-I8, R-OV1, R-AD35, Q748, Q749 | p1: 2 keys `^1`, `^1.1`. p2: `[dependencies] known ^1` and `[overrides] other ^1.1` | Body `"groups":[{"group":"github.com/acme/known/releases/download/{v}/","range":">=1.0.0, <2.0.0"}]`; `+ known: acme/known 1.5.0`, `+ known11` / `+ other: acme/known 1.5.0` | calls.log: `"range":"^1"},{...,"range":"^1.1"}` |
| L2 | `registry/q749-held-move-second` (new) | R-AP16, R-AP63, R-SP23, R-SP24, R-AP74, R-ID2, Q749 | The world of `au7-held-move` with one more entry `json1` = acme/json 1.0.0 (series 1); `update yaml@1.1.0`: the second query has json (2), json1 (1), pfx | Second body `"groups":[{"group":"github.com/acme/json/releases/download/{v}/","range":">=1.0.0, <3.0.0"},{"group":"github.com/acme/pfx/releases/download/{v}/","range":">=0.1.0, <0.2.0","series":"0.1"}]` | calls.log: 2 items of acme/json with series 2 and 1 |
| L2 | Guards: `q748*`, `q746*`, `q747*`, `al2-install-query`, `of4*`, `of5*`, `of6*` (see 6.1), `op3-install-skipped`, the `outdated` cases, `sp24*`, `ap16*`, `ap30*`, `au7*`, `yf10*` | (their own) | No change, except `of6-online-count-series` | (their own) | Green |
| L0 | Guard: `IndexqueryTest` (`report_groups`: 2 series of one form give one group) | R-AP16, R-CM6 | No change | | Green |

How the expected files were made (read, each one):

| File | Made by |
| --- | --- |
| given/, fx/, entry, rules | `research/slice-348/mk-cases.py` (from `registry/q748-want-not-in-answer`, `registry/au7-held-move` and the json 1.0.0 row of `registry/of6-online-count-series`) |
| stdout, stderr, exit, tree.diff, calls.log | `UPDATE=1` on the code of 9b91b5b9d (new cases only). The fake closure answer is the same for each body, so these are the outputs after the slice too, except the bodies |
| The bodies in calls.log | `research/slice-348/merge-bodies.py` (a reference of the merge rule in Python) rewrote each closure body |
| Checks | No `/home/` path; each run has exit 0; the only token is the fake `tok1` of `fx/env` (as in q748) |

### 6.1 Existing cases that change

The scan `research/slice-348/dup-scan.py tests/commands/cases` (each closure body in each expected calls.log, 237 files) finds one body with a repeated group text. The L3 bodies (`tests/scenarios/**/expect/http-bodies`) have none.

| Case | Line | Diff (edited by hand at the close, no `UPDATE=1`; the line was copied from the actual output of the green code) |
| --- | --- | --- |
| `registry/of6-online-count-series` | `expect/calls.log:32` | `"groups":[{"group":"github.com/acme/json/releases/download/{v}/","range":"^2.5","series":"2"},{"group":"github.com/acme/json/releases/download/{v}/","range":">=1.0.0, <2.0.0","series":"1"},{"group":"github.com/acme/parser/...` becomes `"groups":[{"group":"github.com/acme/json/releases/download/{v}/","range":">=1.0.0, <3.0.0"},{"group":"github.com/acme/parser/...` (the parser and pfx items and `hashes` do not change). stdout and stderr do not change: `(6 releases, 4 outside the ranges, 0 too new, 2 yanked)` comes from the static answer and the slot of json keeps its series (`Index.in_group`) |

No other expected file changes. The rules text of `of6-online-count-series` says "the first closure query has two groups of acme/json (series 2 and series 1, see the body in calls.log)": the test agent changed it at the close (2026-12-26): it now names R-AP16 and Q749 and says that the two items become one merged item. The test agent also edited `expect/calls.log:32` by hand (no `UPDATE=1`, because it is an existing case), with the line copied from the diff of `tests/commands/run.sh of6-online-count-series` on the green code. The actual line is the same as the expected diff above.

## 7. Red output (2026-12-26, base 9b91b5b9d)

| Run | Result |
| --- | --- |
| L0 `tests/unit/l0-46.roc` | 7 compile errors `lib.ClosureRequest.merge_groups does not exist`; expect 4 fails with 301 groups and the second list unmerged (`[dbg] (301, False, False, ...)`). 0 passed |
| L0 prototype (`research/slice-348/MergeProto.roc`, `GroupmergeProto.roc`, `proto-driver.roc`: expects 1 to 3 on a prototype of `merge_groups`) | 3 passed: the rows can all pass together |
| L2 `q748 q746 q747 q749 al2-install-query of4 of5 of6 op3-install-skipped outdated sp24 ap16 ap30 au7 yf10` | 83 passed, 4 failed: the 4 new q749 cases, each in `Fx calls` only (the closure bodies). Each guard passed |

## 8. Out of scope

| Item | Note |
| --- | --- |
| Registry R-AP63 and the 400 for a repeated group text | TalonRegistry slice 349 (Q750) |
| A key in both `[dependencies]` and `[overrides]` (the same key 2 times) | Finding: on 9b91b5b9d plain `tln install` prints `+ known: acme/known 1.5.0` 2 times for such a key (2 wants of one key; seen in a draft of `q749-two-wants`). The design does not say what one key in both tables means. Not in this slice; `q749-two-wants` uses 2 keys |
| `tln outdated` | Already one item for each URL form (no change) |

## 9. Questions

| # | Question | Proposal |
| --- | --- | --- |
| Q348-1 (TW17, Design Q749-1) | What is "no covering range can be written"? Each range is one interval (section 4), so one interval always covers the items | Decided by the user, 2026-12-26: only an item range that does not parse (a guard: R-TF4 checks each range at load) gives no range. All other ranges get the cover: `<1.0.0` and `>=2.0.0` give `>=0.0.0` (every release, no pre-release). The rows are expect 3 of `GroupmergeTest` |
| Q348-2 (TW24) | The place of the merged item in `groups` | Accepted by the user, 2026-12-26: the place of the first item of its group text (expect 2) |

## 10. Disputes (from the code agent)

## 11. Verify results
