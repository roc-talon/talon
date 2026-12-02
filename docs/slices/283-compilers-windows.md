# 283 The closure request: `compilers` as a list of windows

Phase: P2. Status: tests (red), 2026-12-02, second round (the user answered Q283-1 to Q283-7). Stop for the review. Ids: slice 283, Design Q667 (G-C297), rules R-AP16, R-AP83 (existing). The question ids Q283-n below are local: the G-C numbers are for the lead to give (Design 9).
Request: Design Q667. `tln` needs the window of a `-safe` twin and the window of its plain compiler in one request (Q663 part 5). No second request, and no fallback for an older Worker.

## 1. Goal

`POST /v1/closure` takes `compilers` as a single `{from, to}` (as today) or as a list of 1 to 4 windows. The answer holds the facts of each window by R-AP83 (the lines of each window), and a fact that 2 windows share is given once.

## 2. Rules (no new rule text; the rows that this slice makes true)

| Rule | What the slice checks |
| --- | --- |
| R-AP16 | A list of windows, at most 4. A single object stays valid. A list member that is not an object is 400. Each end is as before (missing end, tag that the Worker cannot place). |
| R-AP51 | A wrong JSON type in a window, or a list member that is not an object, is 400 `bad-request`. |
| R-AP60 | Each window of a list has its own missing and unplaceable ends (a `null` end in `windows_json`). |
| R-AP62 | Order of the checks: 413 for the body size, then the decode (400), then the counts (413), then the values. A list of windows does not change it. |
| R-AP83 | Each window of a list is answered by the line rule. A fact that 2 windows share is given once. The facts are in global `ord` order. |
| R-AP44 | A single object stays valid, so a client of today gets the same answer. The `/v1` change is that a new Worker reads both forms. |

## 3. Test seams (stubs, no product code of the Worker)

| Item | Where | Form |
| --- | --- | --- |
| `ClosureQuery.windows_json : List(U8) -> Try(Str, Reject)` | `worker/lib/ClosureQuery.roc` | Stub `crash "todo"`. Same checks and refusals as `parse`. Gives the text of the new parameter ?3: `[{"from":<id\|null>,"to":<id\|null>},...]`, no white space, `from` then `to`, the order of the request, no join of windows (the SQL joins them, Q283-2). No `compilers`, `null` and `{}` give `[{"from":null,"to":null}]`. |
| `ClosureQuery.Query` | `worker/lib/ClosureQuery.roc` | Unchanged in the tests. The record keeps `from` and `to`. The route binds `(groups_json, hashes_json, windows_json)` after the code change. |
| SQL parameters | `worker/sql/closure/*.sql`, `sql/tests/closure.mjs` | 3 parameters for each statement: `?1` groups, `?2` hashes, `?3` the windows text (Q283-4). `closure.mjs` has `windowsJson(pairs)` and `params(groups, hashes, windows)`. The cases c1 to c5 are migrated. |
| `Closure.Request.compilers` | `packages/records/Closure.roc` | End state: `Try(List(Closure.Window), [None])`. The test agent did not change the package (the CLI call sites of slice 277 would stop compiling now). See section 6. |

## 4. Tests

| Test | File | Rule ids | What it checks | Red reason | Questions |
| --- | --- | --- | --- | --- | --- |
| W0-1 | `worker/tests/unit/ClosureQueryTest.roc` | R-AP16, R-AP60 | `windows_json` of no `compilers`, `null`, `{}`, a single object, one end, an end with no id | `crash "todo"` | |
| W0-2 | same | R-AP16, R-IK9 | A list of 1 equals the single object. Twin window and plain window give 2 windows, in the order of the request | `crash "todo"` | |
| W0-3 | same | R-AP16, R-AP60 | A list of 4 with missing and unplaceable ends. 1 and 4 windows are valid | `crash "todo"` | |
| W0-4 | same | R-AP16 | 5 windows and 40 windows: 400 `bad-request`, the detail has `at most 4 windows` | `crash "todo"` | Q283-6 |
| W0-5 | same | R-AP16, R-AP51 | `[]` (Q283-1), a member that is not an object, a wrong type in a window: 400 | `crash "todo"` | |
| W0-6 | same | R-AP62 | 413 body before the decode. A bad member, 5 windows or `[]` with 301 groups is 400 (check 2, Q283-5). Good windows with 301 groups are 413 `groups` | `crash "todo"` | |
| W0-7 (edited) | same, the list `bad` of R-AP51 | R-AP51 | `"compilers":[]` is 400 (Q283-1), also `"x"` and `5` | green now (guard, the old decode refuses every list) | |
| W1-1 | `sql/tests/cases/closure/c6-windows-two-lines` | R-AP83, R-AP16, R-IK9 | A twin window (line 2) and a plain window (line 0): the facts of each line part, no run across the 2 lines, line 1 (no window) gives nothing, global `ord` order. The windows in the other order give the same answer. A list of 1 twin window | The SQL reads `?3` as one id and `?4` as `NULL` | Q283-8 |
| W1-2 | `sql/tests/cases/closure/c7-windows-one-line` | R-AP83, R-AP16 | One window as the base. The same window 2 times gives the answer of one window. 2 overlapping windows and a window inside a window give the answer of the joined window (runs, nearest, hints, Q283-2). 2 windows of one line that touch (no compiler between them), in both orders: the answer of the joined window (Q283-9). 2 separate windows: the runs and hints, no run across them, and their `nearest` rows, each fact once, in R-MX16 order, in both orders of the windows (Q283-8) | Same | |
| W1-3 | `sql/tests/cases/closure/c1` to `c5` (migrated) | R-AP16, R-AP60, R-AP83, R-MX12, R-MX16 | The same cases with `?3` as one window text (Q283-4). The expected rows are not changed | Same (these were green before the migration) | |
| W2-1 | `worker/tests/cases/closure/ap83-compilers-list` | R-AP16, R-AP17, R-AP18, R-AP83, R-AP62, R-AP51, R-AP60 | Request 1 and 2: twin window and plain window (both orders): `epochs`, `runs`, `nearest`, `hints`. Request 3 and 4: a list of 1 and the single object give the same facts. Request 5, 6 and 7: 5 windows, a member that is not an object and `[]` are 400 with 0 D1 calls | The Worker answers 400 to a list, and binds the old parameters | |
| R-1 | `packages/records/tests/WindowsTest.roc` | R-AP16, R-AP44, R-AP51 | `decode_request`: a single object reads as a list of 1, a list keeps its order (5 windows decode: the limit is the Worker's), a bad member is `BadJson`. `encode_request`: a list of 1 is written as the single object, 2 or more as a list, `Err(None)` leaves the member out. Round trips | Compile error: `compilers` is `Try(Window, [None])` today | |

The expected answer of W1-1, W1-2 and W2-1 is by hand from R-AP83 and the setup, not from the SQL. A window gives only the line parts of its own ends: a line between 2 windows that is in no window gives no fact.

## 5. Answers of the user (Design Q667, 2026-12-02)

| # | Question | Answer | Where it is pinned |
| --- | --- | --- | --- |
| Q283-1 | `compilers: []` | 400 | W0-5, W0-6, W0-7, W2-1 request 7 |
| Q283-2 | Overlapping windows in one line | Join into disjoint windows first, then R-AP83 for each | W1-2 |
| Q283-3 | Shape of the answer | One merged answer | W1-1, W1-2, W2-1 |
| Q283-4 | Parameters of the SQL | `?3` is the windows JSON, 3 parameters | `closure.mjs`, c1 to c7, W2-1 |
| Q283-5 | Limit of 4 windows in R-AP62 | Check 2 (the decode) | W0-6 |
| Q283-6 | Text of the 400 detail | `at most 4 windows` | W0-4 |
| Q283-8 | Separate windows in one line | The `nearest` facts of each window, each fact once, in R-MX16 order | W1-2 (c7) |
| Q283-9 | Windows that touch | Joined, as overlapping windows (the answer of the joined window) | W1-2 (c7) |
| Q283-7 | The records package | Slice 283 owns `Closure.roc`: `compilers` is a list of windows, a single window stays valid on the wire. `talon-bf` adapts the CLI call sites of slice 277 after the commit | R-1 |

## 6. Open (TW17)

No open question is left for the Worker and the SQL. One reading to check at the review: the `nearest` rows of a window can name a fact that lies inside another window of the list (c7: B `before` 0.1.0 for the window [0.1.5], and 0.1.0 is in the window [0.1.0]). The test follows the answer of the user (the nearest facts of each window). A fact is a row with its `side`, so B 0.1.0 is a `before` row here and a run in the other window.

Switch of the records type (for the code agent): the tests of R-1 do not compile until `Closure.Request.compilers` has the new type. At that step `packages/records/tests/WireTest.roc` lines 78, 81, 84 and 89 (`compilers: Ok({ from, to })`) need the list form, and the lead adds `import WindowsTest` to `packages/records/tests/w0.roc` (the test agent did not do both, so that `scripts/test.sh w0` of the other slices stays green). The call sites in `cli/lib/ClosureRequest.roc`, `LogSnapshot.roc`, `PickFlow.roc` and the CLI tests (`ClosurerequestTest`, `LogsnapshotTest`, `ProbeshareTest`) use `Wire.Window` and are adapted by slice 277.

## 7. Red runs (2026-12-02, all capped, one job at a time)

| Layer | Command | Result |
| --- | --- | --- |
| W0 | `roc test` of a driver that imports only `ClosureQueryTest` (worker compiler `nightly-2026-11-27-f79ae91`) | 15 tests: 9 pass, 6 fail with `todo` (W0-1 to W0-6), 0 compiler errors |
| Records, worker compiler | `roc test` of a driver that imports only `WindowsTest` | Compile error `type mismatch` at `WindowsTest.roc:24` (`Closure.Request.compilers` is not a list of windows). Intended. |
| Records, CLI compiler `nightly-2026-11-13-03dce41` | same | Same compile error |
| W1 | `node sql/tests/run.mjs closure/` | c1, c3, c4, c5, c6, c7 fail on sqlite and on D1. c2 passes on sqlite only because its one request has 2 `null` ends, which the old SQL reads as the open window from the text; it fails on D1 (`Wrong number of parameter bindings`). The old SQL reads `?3` as one id. |
| W2 | `W2_DIR=.work/worker/4155676345-747822 node worker/tests/run.mjs ap83` | Fails: the old Worker answers 400 to a list (requests 1 to 3). Requests 4 to 7 are not listed as failing (the single object, the 5 windows, the non-object member and `[]` are 400 now, and the single object still gets its old answer). |
| W1 (second round) | `node sql/tests/run.mjs closure/c7` | Fails on sqlite for each request (the old SQL reads `?3` as one id) and on D1 (`Wrong number of parameter bindings`). This includes the 4 new requests (touching windows in both orders, separate windows in both orders). |
