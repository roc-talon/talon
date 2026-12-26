# 352 A short key of `talon.toml` with a registry

Phase: P1. Status: tests (red), approved by the user on 2026-12-26 with 2 gaps to fill (L0 rows, a guard case): filled. Base: ca7eb4bb9 (slice 351 merged; the work was rebased from 8b0f5172c). Test agent: this file, the design text, the L2 cases `registry/q753-*`, the generator `research/slice-352-short-keys/gen.py`.

Source: the analysis of 2026-12-26 (`.tmp/slice-352/analysis.md`) and the user decisions of 2026-12-26 (Design Q753).

## 1. The gap

With a registry, a short key of `talon.toml` that no header has (`known = "^1.1"`, or `foo = "known@^1.1"`, also in `[overrides]`) stops every `tln add` and `tln install`. Design R-I8 and Registry R-SN4 say that the key is a registry search.

| Case | Before the slice |
| --- | --- |
| Registry, 1 short key | exit 2 `'known' is a short name, and GitHub has no index of short names` (the `direct` text, CLI R-AD6), no `?short=` request |
| `--offline` with a kept `?short=` copy | the same exit 2, no copy read |
| `--registry direct`, 2 short keys | only the first key is named |
| `install known@^1.1` and the short key `pars` | `?short=known` only, then the R-AD6 text for `pars` |

Cause (code of 8b0f5172c): `PickAsk.asked!` sends only `request.names` to `ShortNames.lookup_via!`. Then `PickFlow.live_wants!` returns `short_failure` for each short want (`Vars.want_of` gives `Err(Short(...))`) in every index mode, and only for the first key. The want path of slice 347 (`fresh_of_want`, `fresh_items!`, `PickIndex.want_checked`) takes only full-name wants.

## 2. User decisions (Design Q753, 2026-12-26)

| # | Decision |
| --- | --- |
| Q352-1 | After one match, when the command writes, the key gets the full name: `known = "acme/known@^1.1"`, `foo = "acme/known@^1.1"` |
| Q352-2 | One request: command names first, then short keys. The 50 limit counts both; its text names `talon.toml` too |
| Q352-3 | `direct` (or after a fall back): one stop that lists every short key |
| Q352-4 | Privacy: allowed, no guard for `?short=`; one sentence in CLI R-RG4 |
| Q352-5 | A match with only prefixed packages: the CLI R-DI6 key stop |
| Q352-6 | A match that the header has under another alias: the R-I8 group table (report, prompt, exit 13) |
| Q352-7 | A repeated short name (2 keys, or a name and a key, no letter case) is sent once, in the place of the first, and counts once for the limit; each uses that answer |

## 3. Rules

| File | Rule | Change |
| --- | --- | --- |
| DESIGN.md | Q753 | New row (after Q751) |
| DESIGN.md | R-I8 | The short keys go in the one `?short=` request after the command names; the stop lists each key with its line (also `direct`); `--offline` copy or exit 15; one match goes on as a full-name key; the write of the full name (R-AD40) |
| DESIGN.md | rule index | `R-AD1 to R-AD40` |
| DESIGN-CLI.md | R-AD6 | 2 or more short keys: one stop lists each key with its line |
| DESIGN-CLI.md | R-AD34 | The order of the values (command names, then keys in the order of the wants); a repeat is sent once (Q352-7); the limit counts the values sent and names both places |
| DESIGN-CLI.md | R-AD40 | New: the write of the full name; line form, `[overrides] ` prefix, `--json` `table`, R-CC7 guard, `--dry-run`, rename |
| DESIGN-CLI.md | R-IX6 | A short key: the kept copy, else exit 15; then the offline path of a full-name key (Q748-2) |
| DESIGN-CLI.md | R-RG4 | One sentence: a short key needs no check; the matched name passes the guard |
| DESIGN-REGISTRY.md | R-SN4 | Only the reference `Q753` |

Slice 351 (R-AD39, Q752) is merged before these edits. R-I8 holds the text of both slices; it was read again after the rebase and is coherent.

## 4. Readings of the test agent

| Item | Reading | Source |
| --- | --- | --- |
| The `matched "known": acme/known` line of a key | The R-AD3 line, unchanged | R-AD3, R-AD34 |
| Calls of a key with one match | The calls of the full-name key, with the `?short=` lines after the load of `talon.toml` | R-I8 "goes on as a key with that full name" |
| Offline key with a copy | The offline path of a full-name want (`Index.new_entry`, Q748-2) | R-IX6 |
| The short key of a stale group, `--rename-keys` | The rename also writes the full name (value line, then the rename line) | Q352-1 applied to Q352-6 |
| No match, more than one match | The key text names the file and the line, and says what to write | TW24 |
| The order of the keys in the request | The order of the wants: each `talon.toml`, `[dependencies]` then `[overrides]` | R-AD34 |
| A command that stops | Writes nothing (also no full name for the keys that matched) | R-I8 "it writes nothing" |

## 5. Output (TW24 proposal)

| Case | Text |
| --- | --- |
| Write line | `$PROJECT/p1/talon.toml: known = "acme/known@^1.1" (was "^1.1")` |
| Write line, `[overrides]` | `$PROJECT/p1/talon.toml: [overrides] known = "acme/known@^1.1" (was "^1.1")` |
| `--json` | `data.toml` item `{"path":...,"key":"known","value":"acme/known@^1.1"}`; for `[overrides]` also `"table":"overrides"` (after `path`) |
| More than one match | block `$PROJECT/p1/talon.toml:2: "known" matches 2 packages:` with the list; message `$PROJECT/p1/talon.toml:2: "known" matches 2 packages. Write the full name of one of them in talon.toml: known = "<owner>/<repo>@^1.1".` |
| No match | `$PROJECT/p1/talon.toml:2: "pars" matches no indexed package. Write the full name in talon.toml: pars = "<owner>/<repo>@^1".` (the `Similar names:` block stays) |
| 2 or more fail | `2 short names are not identified: "pars" ($PROJECT/p1/talon.toml:2), "known" ($PROJECT/p1/talon.toml:3). Use the full name (owner/repo) of each.` (a command name has no `(...)`) |
| Limit | `51 short names are over the limit of 50: use full names (owner/repo) in the command or in talon.toml, or run 2 commands` |
| `direct`, 2 or more keys | `$PROJECT/p1/talon.toml:2: 'known' is a short name` (one line per key), then `tln: error[usage]: 2 keys of talon.toml are short names, and GitHub has no index of short names. Use the full name (owner/repo) of each.` 1 key: the old text |
| Offline, no copy | The existing text of `ShortNames.lookup_via!` (exit 15) |
| Prefixed only | The existing R-DI6 key text (Q748-3) |
| Stale | The existing R-I8 report and exit 13 |
| A repeated short name | One `matched` line for each value sent (not one for each key) |

## 6. Tests

All L2 cases are in `tests/commands/cases/registry/`. The expected files come from `research/slice-352-short-keys/gen.py`: each case has a base input that the code of 8b0f5172c runs correctly (a command name, or a full-name key), and the generator applies the measured differences (see the `rules` file of each case).

| Layer | Path | Rules | Scenario | Red reason (code of 8b0f5172c) |
| --- | --- | --- | --- | --- |
| L2 | q753-key-one | R-AD40 R-I8 R-AD34 R-AD35 R-J3 | `known = "^1.1"`: dry, write, second load, `--json` | exit 2, R-AD6 text, no request |
| L2 | q753-override-one | R-AD40 R-I8 R-OV1 R-OV3 R-J3 | the key in `[overrides]`; stays there; `table` in JSON | exit 2 (runs 1, 2, 4) |
| L2 | q753-value-one | R-AD40 R-I8 R-I2 | `foo = "known@^1.1"`: alias `foo` | exit 2 |
| L2 | q753-key-many | R-I8 R-AD4 R-SN2 | 2 matches: one stop, the list | exit 2, wrong text, no request |
| L2 | q753-key-none | R-I8 R-AD5 R-SN5 | no match, `?q=` suggestions | exit 2, wrong text, no request |
| L2 | q753-keys-two | R-I8 R-AD34 R-AD4 R-AD5 | 2 keys fail, `?short=pars&short=known`, one stop | only `pars`, no request |
| L2 | q753-name-and-key | R-AD34 R-I8 R-AD5 | `install known@^1.1` and key `pars`: `?short=known&short=pars` | `?short=known` only, `matched` line |
| L2 | q753-key-offline | R-AD40 R-IX6 R-AD37 R-DI12 | `--offline`, kept copies | exit 2, no copy read |
| L2 | q753-key-offline-none | R-IX6 R-AD37 | `--offline`, no copy: exit 15 | exit 2 |
| L2 | q753-key-snapshot | R-SN4 R-I8 R-AD5 | `log:30` hides the match | exit 2, no request |
| L2 | q753-limit | R-AD34 R-SN1 Q204 | 49 names and 2 keys: limit text, no request | the request for 49 names is sent (exit 15) |
| L2 | q753-direct-keys | R-AD6 R-I8 | `direct`, 2 keys: one stop lists both | only the first key |
| L2 | q753-key-prefixed | R-DI6 R-I8 Q748 | match acme/both, only prefixed packages | exit 2, R-AD6 text, no request |
| L2 | q753-key-stale | R-AD40 R-I8 R-NI1 R-EC13 | `kn = "known@^1.0"`, header has `known`: exit 13, then `--rename-keys` | exit 2 |
| L2 | q753-key-repeat | R-AD34 R-SN1 R-I9 R-AD39 | command `known@^1.1` and key `Known = "^1"`: one `?short=known`, one `matched` line, then the R-AD39 row 3 stop | the R-AD6 text for `Known` |
| L2 | q753-key-guard | R-AD40 R-CC7 R-EC17 | another process changes the short key during the run: exit 17, nothing written | exit 2 before any probe |
| L0 | ShortkeysTest (l0-48) | R-AD34 R-AD40 R-I8 R-OV1 R-OV3 R-CC7 | the 4 pure functions above | does not compile: the functions do not exist |

L0 (5 functions, `request_shorts` added for Q352-7): `tests/unit/ShortkeysTest.roc`, with its own driver `tests/unit/l0-48.roc` (the form of slice 351, WantsaddTest and l0-47). Red: the driver does not compile, because the 4 functions do not exist (`roc test`: `lib.Vars.short_keys does not exist`, and the same for `with_matches`, `full_name_writes`, `IntentEdit.set_values`; no other error).

| Expect | Function | Rows |
| --- | --- | --- |
| 1 | `Vars.short_keys : List(Vars.Want) -> List({ key, short, from })` | key with a range only sends the key; `foo = "pars@^1"` sends `pars`; a key of `[overrides]` comes after `[dependencies]`; a full-name key and a stale full-name key are not short keys; no short key gives `[]` |
| 1b | `Vars.request_shorts : List(Str), List(Str) -> List(Str)` | names first, then keys; a key with the short name of a command name (`Known`, `known`) is there once, in the first form; 2 keys with one short name; a repeated command name; nothing gives `[]` |
| 2 | `Vars.with_matches : List(Vars.Member), List(Vars.Want), List({ short, name }) -> List(Vars.Want)` | one match gives `name: Ok(full)`, range, table and `from` stay; the match of a stale group gives `stale: Ok("known")` (R-I8); a short want with no match stays `Err(Short)`; a full-name want stays; a key of `[overrides]` gets the name |
| 3 | `Vars.full_name_writes : List(Vars.Want), List({ short, name }) -> List({ path, table, key, value })` | `known = "^1.1"` gives `acme/known@^1.1`; `foo = "known@^1.1"` gives `foo = acme/known@^1.1`; `[overrides]` keeps `table: Overrides`; no match and a full-name want give no edit; no match at all gives `[]` |
| 4 | `IntentEdit.set_values : { path, text, writes : List({ table, key, value }) } -> Try(Str, Fail)` | a key of `[dependencies]` (the comment on the line stays); a key of `[overrides]` stays in `[overrides]`; 2 keys in one edit; no edit gives the text; a key not in its table is `error[internal]: <path>: the key '<key>' is not there`; not TOML is `error[input]: <path>:1: not valid TOML`; `IntentEdit.table_spans` of the keys are the guard spans |

| 5 | `Report.Outcome.toml` item `{ path : Str, table ?: [Dependencies, Overrides], key : Str, value : Str }`, also the argument of `Report.anchor_notes` | `data` gives an `Overrides` item the member `"table":"overrides"` after `path`; no field and `Dependencies` give no member; the key is plain; a pin of `[overrides]` gets its note. Replaces the `[overrides] <key>` text prefix of the first code |

Row 1 was fixed after the code step: its key `known` was a header alias of `known_header` (now `new`), and it checks `range` too (the code added it for the key texts; accepted). ReportTest and LogsnapshotTest annotate their outcomes as `Report.Outcome` (and `Report.RemoveOutcome`), and the `anchor_notes` items are literals in the call, so the optional field compiles there with no change in what they check.

The `(was "<old>")` text of the write line is not in these functions: the code reads it from the file (as for the other key writes).

Guard: `q753-key-guard` (the form of q751-move-guard). An editor changes `known = "^1.1"` to `"^1.2"` during the first probe (`fx/hooks`); `install` writes no project file and stops with exit 17. Its expected files come from `install known@^1.1` with the key `known = "^1.0"` and the same hook (slice 351 rewrites that key: the same calls, exit 17), on the code of ca7eb4bb9.

## 7. Existing tests that change (edited by the test agent, red until the code step)

| Test | Change |
| --- | --- |
| tests/unit/ClosurerequestTest.roc:182 | the limit text (below) |
| tests/commands/cases/registry/sn6-short-names/expect/stderr:19 | the limit text (below) |

```diff
-51 short names are over the limit of 50: use full names (owner/repo) or run 2 commands
+51 short names are over the limit of 50: use full names (owner/repo) in the command or in talon.toml, or run 2 commands
```

Not changed: resolve/rs-failures (1 short key in `direct`: the old text), tests/unit/LookupTest.roc (the text of a command name), tests/scenarios/add/ad1-add-entries (`tln add parser` in `direct`, a command name), rs-install-names, rg9-short-down, sn6-*, sn7*, q748-*, q751-*.

## 8. Out of scope

| Item | Why |
| --- | --- |
| A short key in a workspace with more than one member under the file (R-WS6) | The R-WS6 stop comes first, as for a full-name key |
| The registry | No change (`?short=` is live) |
| Slice 351 behavior (a key with the same alias as a name of `tln add`) | Slice 351 drops that want first; the cases here have no add name with the same key |

## 9. Questions

| # | Question | Proposal |
| --- | --- | --- |
| Q352-7 | 2 keys with the same short name, or a command name and a key: one `short=` value or 2, and 1 or 2 for the limit? | Decided by the user 2026-12-26: once, count once (Q753 (7)). Tests: q753-key-repeat, ShortkeysTest `request_shorts` |

## 10. Disputes (from the code agent)

None yet.

## 11. Red run (2026-12-26, L2 app built from ca7eb4bb9, capped)

| Run | Result |
| --- | --- |
| `tests/commands/run.sh q753 q752 sn6 sn7 rs-failures rs-install-names rg9-short-down q748 q751 n1-short-name rg2-example-add-short` | 32 passed, 16 failed: the 15 q753-* cases and sn6-short-names (only its edited limit line) |
| q753 red reasons | 14 cases: exit 2 with the R-AD6 text, no `?short=` request; q753-limit: the request for 49 names, exit 15 |
| `roc test tests/unit/l0-48.roc` | does not compile: only the 4 missing functions |
| `roc test tests/unit/l0-8.roc` | 233 passed, 1 failed: ClosurerequestTest (the limit text) |
| `scripts/test.sh selftest` | pass (37.3 s, over the TW20 budget of 20 s) |
| The base runs again on ca7eb4bb9 | the same expected files: no q753 expected file changed after the rebase |
