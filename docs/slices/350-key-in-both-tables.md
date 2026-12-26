# 350 A key in both `[dependencies]` and `[overrides]`

Phase: P1. Status: part 1 (sections 1 to 7) code done, accepted by the user on 2026-12-26. Part 2 (section 12, the writes) tests (red), for review. Base: 9b91b5b9d. Test agent: this file, the design text, the tests. Code agent: after the review.

Source: the analysis of 2026-12-26 (`.tmp/slice-350/analysis.md`) and the user decisions of 2026-12-26.

## 1. The gap

A key that is in both tables of one `talon.toml`. Since the first CLI commit (38a44ce19).

| Case | Before the slice |
| --- | --- |
| The header does not have the key, `install --dry-run` | 2 `+ <key>:` lines, exit 0 |
| The same, a real write | `error[internal]: <key> is already in the header`, exit 1 |
| 2 ranges that do not meet | exit 10 (`no_tuple`) |
| The header has the key | The `[overrides]` range has no effect, no message |

## 2. User decisions (Design Q751, 2026-12-26)

| # | Decision |
| --- | --- |
| Q350-1 | An input error: exit 19, the message names both lines |
| Q350-3 | Checked at the load of `talon.toml`, for every command that reads it |
| Not an error | The same key in 2 different files (R-WS5). A key only in `[overrides]` |

## 3. Rules

Resolution R-OV3 (new), R-OV1; CLI R-TF4 (changed), R-TF8, R-EC19; Design R-I2, R-I3, R-I9, R-WS5; Design Q751.

| File | Rule | Change |
| --- | --- | --- |
| DESIGN.md | Q751 | New row |
| DESIGN-RESOLUTION.md | R-OV3 | New: a key is in at most one of the 2 tables of one file |
| DESIGN-CLI.md | R-TF4 | One sentence that points to R-OV3 |

## 4. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| Equal values, or 2 names for one key | The same error | Q350-1 ("a key in both") |
| 2 keys or more | `Intent.read` gives one failure, the first by line, as for each fault of R-TF4. After a mend, the next one | R-TF4, `Intent.read` |
| The line at the start of the message | The line of the `[overrides]` key, also when `[overrides]` is first in the file | TW24 (section 5) |
| The hint line of R-TF8 | None: the fault is not the value of a key, as for a table that a role does not allow | R-TF8 ("for the value of a known key"), TW24 |
| `tln remove <key>` on such a file | Stops with exit 19, writes nothing | Q350-3 ("every command") |
| `tln roc update` | It already ignores a `talon.toml` that does not read, in its project hint. No change, no case | `RocManage.roc` |
| `tln init` | It has no `--file` and was not probed with a file that does not load. No case | - |

## 5. Output (TW24 proposal)

stderr, exit 19 (`input`), no hint line:

`tln: error[input]: <path>:<line of the [overrides] key>: overrides.<key>: the key is also in [dependencies] (line <n>). Keep it in one table.`

## 6. Tests

| Layer | Path | Rules | Scenario | Red reason |
| --- | --- | --- | --- | --- |
| L0 | `tests/unit/IntentTest.roc` (new `expect`, driver `l0-3.roc`) | R-OV3, R-TF4, R-EC19, R-OV1, R-I2, R-WS5 | Key in both; equal values; 2 names; table order; 2 keys; member file; root file; order with other faults. Guards: only `[overrides]`, `[patch]`, 2 files | `read` gives no failure |
| L2 | `registry/q751-key-both-tables` | R-OV3, R-TF4, R-EC19, R-I2, R-I9 | No header entry: `install --dry-run` (registry), `install`, `--registry direct` | 2 `+ known:` lines; `error[internal]`, exit 1 |
| L2 | `registry/q751-key-both-header` | R-OV3, R-TF4, R-EC19, R-I3 | Header entry: `install --dry-run`, `update --dry-run` | `nothing to change`; the update moves the entry |
| L2 | `registry/q751-key-both-commands` | R-OV3, R-TF4, R-EC19 | `outdated`, `list`, `why`, `verify`, `remove` | Each command goes on; `remove` takes out both keys |
| L2 | Guards: `registry/q748-*`, `q746-*`, `of4-*`, `of5-*`, `of6-*`, `al2-install-query`, `op3-install-skipped`, the R-TF4 cases | (their own) | No change | Green |

The expected `calls.log` and `tree.diff` come from the same commands on a `talon.toml` with another R-TF4 fault (a range that does not parse) with the code of 9b91b5b9d. The stderr lines were written by hand.

## 7. Existing tests that change (the code step makes them fail)

Each had a key in both tables. The user approved the edits below on 2026-12-26, and the test agent made them by hand. It did not run these cases: they need the check of the code step. Found by a full run of L0, L2 and L3 on a throwaway copy of the tree with the check in it (4 cases and 1 `expect`, no other fail), and the diffs below passed there.

| Test | Change |
| --- | --- |
| `tests/unit/VarsTest.roc:246` (R-H9, slice 015) | In `toml_text`: replace `odd = \"roc-lang/http@^2\"` of `[dependencies]` with a blank line, and take `util = \"=1.0.0\"` out of `[overrides]`. The line of `json` stays 4 |
| `commands/cases/remove/rm1-flow` | `given/project/r1/talon.toml`: take out `json = "^2"   # the 2 series`. `expect/stdout`: take out `$PROJECT/r1/talon.toml: - [dependencies] json`. `expect/tree.diff`: the hunk of `project/r1/talon.toml` becomes `@@ -2,4 +2,3 @@` with no `[dependencies]` and `json` lines. `rules`: "(the key of `[overrides]`)" |
| `commands/cases/remove/sy6-drop` | The same 3 edits as `rm1-flow` |
| `commands/cases/resolve/rs-unmanaged` | `given/project/unm/talon.toml`: take out `other = "roc-lang/http@^9"`. Expected files: no change. `rules`: `other` has only an `[overrides]` key |
| `scenarios/remove/rm1-remove-entries` | `given/project/talon.toml`: take out `parser = "^1"   # the parser range`. `expect/stdout` and `expect/stderr`: take out `$PROJECT/talon.toml: - [dependencies] parser`; in the `--json` line take out the `toml` item of table `dependencies`, key `parser`. `expect/tree.diff`: `@@ -1,10 +1,6 @@` with no `parser` line in `[dependencies]`. Comments of `cmd`: "3 keys" and "3 tables" become 2 |

`tests/unit/RemovalTest.roc` has such a text too. It stays green (`Removal.plan` does not use `Intent.read`), but that state cannot reach it after this slice.

`tln remove <key>` on a `talon.toml` with the key in both tables stops with exit 19 and writes nothing. The user takes one line out by hand. Accepted by the user on 2026-12-26.

## 8. Out of scope

| Item | Note |
| --- | --- |
| Words of R-RV1, R-RV5 and R-CM3 ("its key and its `[overrides]` entry") | A file now has at most one of them. Not changed |

## 9. Questions

None open.

## 10. Disputes (from the code agent)

## 11. Verify results

Red run (2026-12-26, base 9b91b5b9d):

| Run | Result |
| --- | --- |
| `roc test tests/unit/l0-3.roc` | 146 passed, 1 failed (the new `expect`) |
| L2 `q751 q748 op3-install-skipped al2-install-query of4 of5 of6 q746 th2-talon pd-search rs-exclude-bad pb3-bundle-no-project` | 41 passed, 3 failed (the 3 new cases) |

## 12. Part 2: the writes of Talon

Found by the code agent of part 1: Talon could write a file that it then refuses. `IntentEdit.apply` writes `[dependencies] <key>`, and `rename` gives a stale key its new name, and neither looks at `[overrides]`.

### 12.1 Decision (the user, 2026-12-26, Design Q751 (3))

Move to `[dependencies]`: each write that puts a key in `[dependencies]` of a file whose `[overrides]` has the same key takes that entry out in the same write, and prints a note.

### 12.2 Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| Where the edit is | `IntentEdit.apply` and `IntentEdit.rename`, with the same signatures (the L0 rows fix this) | TW1 |
| The guard | The `[overrides]` key is a span that Talon changes: a change of its value by another process stops with exit 17. `InstallWrite.changed_files!` compares the `[dependencies]` spans and the `[patch]` spans today, so it needs the `[overrides]` spans too | R-CC7 |
| The line that goes | With the comment on it (`Toml.remove`, as `tln remove`). The header `[overrides]` stays when the table is empty | R-CM3 |
| `--json` | The note is in `data.notes`, and on stderr as the other `note:` lines. No new field. `data.toml` has the written key only | R-J3, TW24 |
| A write that writes no key | `add` with no selector (R-AD24), `--no-pin` (R-AD27), `update X@latest` (`Lags.rewrites` adds no key): the override stays, no note | R-OV3 |

### 12.3 Output (TW24 proposal)

`note: talon.toml: removed [overrides] <key>: [dependencies] now holds it`

One line for each key, with the other `note:` lines, before the check lines. The user proposed `note: removed [overrides] <key>: ...`; `talon.toml: ` is added, the style of the other note about a key (`Lags.stuck`).

### 12.4 Tests

| Layer | Path | Rules | Scenario | Red reason |
| --- | --- | --- | --- | --- |
| L0 | `tests/unit/IntentTest.roc` (new `expect`) | R-OV3, R-OV1, R-NI1, R-H1 | `apply` and `rename` take the `[overrides]` key out | The key stays |
| L2 | `registry/q751-move-add` | R-OV3, R-AD26, R-J3 | `add known@^1.1` with `known` only in `[overrides]`: `--dry-run`, real, second load, `--json`, second load | No note; the second load exits 19 |
| L2 | `registry/q751-move-update` | R-OV3, R-UP11 | `update known@^1.1`: `--dry-run`, real, second load | The same |
| L2 | `registry/q751-move-rename` | R-OV3, R-NI1, R-I8 | `install --rename-keys`, stale `kn`, override `known`: `--dry-run`, real, second load | The same |
| L2 | `registry/q751-move-guard` | R-OV3, R-CC7 | The override changes during the first probe | Exit 0, the key is written |

`add` and `update` use `@^1.1` (the world has no `known` 2.x). The override `~1.0` does not admit 1.1.0, so the case also shows that the selector wins, as for a `[dependencies]` key.

The expected files of the 4 cases were made with `UPDATE=1` on a throwaway prototype of the change, and then read.

### 12.5 Existing tests that change

None. L0, L2 and L3 pass on the prototype with the change.

### 12.6 Red run (2026-12-26, code of part 1)

| Run | Result |
| --- | --- |
| `roc test tests/unit/l0-3.roc` | 147 passed, 1 failed (the new `expect`) |
| L2 `q751 q748` | 12 passed, 4 failed (the 4 `q751-move-*` cases) |

### 12.7 Found, not in this slice

`tln add acme/known@<sel>` when `talon.toml` has a key `known` that no header has (in `[dependencies]` or in `[overrides]`): the key is taken as a want and the name of `add` too. 2 `+ known:` lines in a dry run, and `error[internal]: known is already in the header`, exit 1, on a write (ranges that do not meet: exit 10). This is not from this slice. So the move of section 12 has no case for a new header entry.
