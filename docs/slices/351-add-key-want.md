# 351 `tln add X` when `talon.toml` has the key X and no header has it

Phase: P1. Status: tests (red), for review. Base: 8b0f5172c (slice 350 with R-OV3). Test agent: this file, the design text, the tests. Code agent: after the review.

Source: the analysis of 2026-12-26 (`.tmp/slice-351/analysis.md`), the user decisions of 2026-12-26 (Design Q752). Found by the test agent of slice 350 (350, 12.7).

## 1. The gap

Since the first CLI commit (38a44ce19, `Vars.wants_of`, `PickFlow.live_wants!`, `PickIndex.slots_of`), in `direct` and with a registry. `Vars.wants_of` makes the key a want, `PickAsk.fresh_of` makes the name of `add` a new entry with the same key, and nothing compares them.

| Case (no header has `known`) | Before the slice |
| --- | --- |
| `[dependencies] known = "acme/known@^1.1"` or the same in `[overrides]`, `add acme/known@^1.1` | 2 `+ known:` lines in a dry run (2 items in `data.added`); a real write: `error[internal]: known is already in the header`, exit 1 |
| The same with no selector, and `install acme/known@^1.1` | The same |
| Ranges that do not meet (`add acme/known@=1.0.0` with `^1.1`, or `~1.0` in `[overrides]` with `@^1.1`) | exit 10, `the releases of dep, pf, known, known` |
| `known = "^1.1"` (no name) | exit 2, the short-name text, also for `add acme/known` |
| `add acme/known@^1.1 --as other` | 2 header entries of one group (`known`, `other`), exit 0 |
| Workspace, root key `util`, 2 members | The `tln add --file <member file> acme/util` that the R-WS6 text names stops with the same text |

## 2. User decisions (Design Q752, 2026-12-26)

| # | Decision |
| --- | --- |
| (1) Main case | One entry. The key gets the selector range (R-AD25, R-AD26). An `[overrides]` key moves to `[dependencies]` (R-OV3). Also `install X@sel` and `--json` |
| (2) Q351-1, no selector | The key is the range of the new entry. `talon.toml` is not changed. An `[overrides]` key stays |
| (3) Q351-2, the key names another package | Exit 2, ask for `--as` (as R-AD18) |
| (4) Q351-3, another key names the same group | Exit 2, nothing written (R-I9) |
| (5) Q351-4, workspace | The add that R-WS6 names passes for that member. Any other add still stops |
| Out | The registry search of a short key (R-I8, Registry R-SN4): a separate slice |

## 3. Rules and design edits

CLI R-AD39 (new), R-AD18, R-AD24, R-AD1, R-AD23, R-AD25, R-AD26, R-AD28, R-AD19, R-ID2, R-SC15, R-EC2, R-J3; Design R-I3, R-I5, R-I8, R-I9, R-WS6, R-PD5; Resolution R-OV1, R-OV3; Design Q752.

| File | Rule | Change |
| --- | --- | --- |
| DESIGN.md | Q752 | New row after Q751 |
| DESIGN.md | R-I9 | One sentence: the rule also holds in one write (R-AD39 row 3) |
| DESIGN.md | R-WS6 | The key of a new name of `add` in the member of the command does not count; another `add` still stops |
| DESIGN.md | 5 (table of rule groups) | `R-AD1 to R-AD39` |
| DESIGN-CLI.md | R-AD39 | New: the table of the 3 cases, before `tln add --platform` |
| DESIGN-CLI.md | R-AD18, R-AD24 | One sentence each that points to R-AD39 |

## 4. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| Where the check is | One pure function, `Vars.wants_of_add : List(Want), List({ name : Str, key : Str, range : Str }), Str -> Try(List(Want), Fail)` (the wants, the new names with key and range, the member file). The L0 rows fix this signature | TW1 |
| When | After the load of the files and before any registry or GitHub request (the L2 cases have no `http_get` before the exit 2) | R-AD39 |
| A key with a short name in the value (`known = "parser@^1"`) | Row 1 ("has no full name"): the key is the new name. Only a full name can name another package before the registry search of a short key (separate slice) | Q752 (1), (3) |
| Same package | The full name with no ASCII letter case (`Acme/Known` is `acme/known`) | R-ID2, slice 317 |
| Same group in row 3 | The 2 ranges can be in one series: each range with one series (`^1`, `=1.0.0`, `^0.25.1`) gives it; `*` or another form has no single series and can be any. `^1` and `^2` are 2 groups, so `http1` and `http2` stay possible | R-SC15, Design 4.1 |
| A stale key (the header has its group) | Not a case of R-AD39: the stale-key path of R-I8 stays | R-I8 |
| A want of another member | Not a case: only the member of the command | R-WS6 |
| `--as <key>` given, the key names another package | Row 2 too: the text still asks for `--as <alias>` | Q752 (3) |
| No selector, the key in `[overrides]` | The key is the R-I3 range (`Vars.range_of` reads `[overrides]` after `[dependencies]`); no write, no R-OV3 note | Q752 (2), R-OV3 ("a write that puts a key in `[dependencies]`") |
| Workspace | Only a full name in `tln add` gives a key that does not count for R-WS6; the alias is `--as`, else the default alias (R-AD8). The R-WS6 stop keeps its place (before any request) | Q752 (5) |

## 5. Output (TW24 proposal)

stderr, exit 2 (`usage`), nothing written. `<from>` is `<path of talon.toml>:<line of the key>`.

| Case | Text |
| --- | --- |
| R-AD39 row 2 | `tln: error[usage]: <from>: the key '<key>' names <name of the key>, not <name of add>. Use --as <alias>.` |
| R-AD39 row 3 | `tln: error[usage]: <from>: the key '<key>' already names <name of the key>, and a header has one entry for each group. Use --as <key>, or take the key out.` |

`<name of the key>` is the name as the key writes it (`Acme/Known`). Row 1 prints the lines of `add` (one `+ <key>:` line, the `talon.toml` line of R-AD25/R-AD26 with `(was ...)`, the R-OV3 note), no new text. `--json`: one item in `data.added`, no new field.

## 6. Tests

| Layer | Path | Rules | Scenario | Red reason |
| --- | --- | --- | --- | --- |
| L0 | `tests/unit/WantsaddTest.roc` (driver `l0-47.roc`, its own) | R-AD39, R-AD23, R-I5, R-I8, R-I9, R-AD18, R-AD19, R-ID2, R-SC15, R-WS6 | 16 rows: same key and name; letter case; no name; no selector; order; another name; another key (`^1.1`, `*`, `=1.0.0`); another series (`^1`/`^2`, `^0.25.1`/`^0.26`); stale; another member; 2 members; no new name; no want | `Vars.wants_of_add does not exist` (only this driver does not compile) |
| L2 | `registry/q752-add-key-deps` | R-AD39, R-AD1, R-AD2, R-AD23, R-AD26, R-I5, R-I8, R-I9, R-AD35, R-J3 | `[dependencies]` key: dry run direct and registry; write, then `install --dry-run`; `--json`; `install acme/known@^1.1` write, then `install --dry-run` | 2 `+ known:` lines; exit 1 internal; 2 items in `data.added` |
| L2 | `registry/q752-add-key-short` | R-AD39, R-AD2, R-AD23, R-AD26, R-I8 | `known = "^1.1"`: dry run direct; write; `install --dry-run` | exit 2 short-name text |
| L2 | `registry/q752-add-key-overrides` | R-AD39, R-OV1, R-OV3, R-AD26, R-AD23, R-I9 | `[overrides] known = "acme/known@~1.0"`: dry run, write (R-OV3 note, `dep` stays), `install --dry-run` loads the file | exit 10 |
| L2 | `registry/q752-add-key-nosel` | R-AD39, R-AD24, R-I3, R-AD38, R-OV1, R-OV3 | `known = "acme/known@=1.0.0"`: no selector gives 1.0.0, not 1.1.0, no `talon.toml` line; `[overrides] ~1.0`: 1.0.0, the key stays | 2 lines; exit 1 internal |
| L2 | `registry/q752-add-key-exact` | R-AD39, R-AD25, R-AD28, R-I3, R-AD23 | Key `^1.1`, `add acme/known@=1.0.0`: 1.0.0, `known = "=1.0.0" (was ...)`, the pin note | exit 10 |
| L2 | `registry/q752-add-key-other-name` | R-AD39, R-AD18, R-AD19, R-AD23, R-EC2 | `known = "other/known@^1"`: 4 runs, exit 2, no request | The guard reads `other/known`: exit 2 with the GitHub text |
| L2 | `registry/q752-add-as-same-group` | R-AD39, R-I9, R-AD19, R-AD23, R-ID2, R-EC2 | `--as other` (3 runs); `[overrides] kn = "Acme/Known@^1"` with the default alias | `+ known:` and `+ other:`; the write puts both, exit 0 |
| L2 | `workspace/q752-ws-add-key` | R-AD39, R-WS6, R-PD5, R-AD1, R-AD23, R-I5 | `add acme/core` still stops; `add acme/util --file b` dry run passes; write in a (root key `"^1"`); `install --dry-run` for b: `nothing to change` | Runs 2 to 4 stop with the R-WS6 text |
| L2 | Guards: all other L2 cases (`q748-*`, `q751-*`, `ws1-closure-keys`, `add/*`, `rs-install-names`, ...) | (their own) | No change | Green |

The expected files of the 8 L2 cases were made with `UPDATE=1` on a throwaway prototype of the change (`research/slice-351-proto/`: `proto.diff`, `mkcases.sh`), and then read: each `stdout`, `stderr`, `tree.diff`, and the `calls.log` of `q752-add-key-other-name` (no `http_get` before the exit 2). The 32 `<tln-version>` tokens are all `User-Agent: tln/<tln-version>`. No `/home/` path.

## 7. Existing tests that change

None. With the prototype, `scripts/test.sh check fmt l0 l2 l3` passes (L2: 1293 cases; L3 fast set), apart from the new cases that it made.

## 8. Out of scope

| Item | Note |
| --- | --- |
| The registry search of a short key | Separate slice (user, 2026-12-26). `q752-add-key-short` covers only a short key that is the alias of the new name |
| A dry run prints `talon.toml: known = "^1.1"` for a key whose value does not change; the write prints no line (the file is not written) | Behavior of the code before this slice (`q752-add-key-short` runs 1 and 2). Not changed |
| `data.header_added` is `false` in a dry run of `add` | Not changed |

## 9. Questions

None open.

## 10. Disputes (from the code agent)

## 11. Verify results

Red run (2026-12-26, base 8b0f5172c, L2 app and `roc` 0.1.0 capped):

| Run | Result |
| --- | --- |
| `scripts/test.sh check fmt l0` | check pass, fmt pass, l0: only `tests/unit/l0-47.roc` fails (`lib.Vars.wants_of_add does not exist`) |
| L2, all cases | 1285 passed, 8 failed (the 8 `q752-*` cases, for the red reasons of section 6) |
