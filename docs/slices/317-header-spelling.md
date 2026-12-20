# Slice 317: `tln` compares `owner/repo` with no letter case (Design Q726, Q-C and Q-D of slice 316)

Status: red tests, for the review of the human. Every rule here (HS1 to HS6) is a **proposal**. No production code: stubs with `crash "todo"` only. Source: `docs/slices/316-github-spelling.md` (3.1, 8.2), `docs/slices/314c-app-name.md` section 4, `DESIGN-CLI.md` R-AD19, R-AU1, R-UP1, R-C9, R-LV2, R-T28.

## 1. Problem and scope

| Item | Content |
| --- | --- |
| Case | The header has `acme/json`, the registry has `Acme/json` (GitHub spelling, slice 316 G1, G2). `tln` compares the group (URL form) by exact text. |
| Today | `tln audit`: `note: not checked: acme/json 2.1.0: the registry has no release of it`, so a yank is not found (exit 0). `tln update` and `tln outdated`: the dependency does not move and has no line. (L2 case `registry/gs9-header-other-case`.) |
| Wanted | Owner and repository are compared with no ASCII letter case. The tag, the file prefix, the file name and the hash keep their case. `update` writes the spelling of the registry. |
| Not in scope | The Worker (question Q-317-1). A project that mixes 2 spellings of one repository in its own header or in the headers of its dependencies (Q-317-3). The site. |

## 2. Rules (proposals)

| Id | Rule | Pure function |
| --- | --- | --- |
| HS1 | Two group forms are the same group when they are equal with no ASCII letter case in the owner and the repository, and equal as text in all the rest (host, `releases/download`, the tag text around `{v}`, the file prefix). The series is compared as text. This is the compare of the Worker (`Ingest.same_group`, slice 316). | `Ident.same_form` |
| HS2 | `update`, `outdated` and the pick use HS1 for the candidates of the group of a header value (`Index.in_group`, the `latest` and the new-series test of `Outdated.versions`). | `Index.in_group`, `Outdated.versions` |
| HS3 | `audit` finds the release row of an entry by the hash, the version and the group (HS1). A yank is found. | `AuditCheck.state_of` |
| HS4 | `update` writes the URL of the row of the registry, so the new line has the spelling of the registry. A tool name that differs only in the letter case of `owner/repo` is the same tool (`same_tool`, `clash`, `[tools]` check). | the chosen candidate; `AppName.same_tool`, `ToolsJson.clash`, `ToolsPlan.frozen_check` |
| HS5 | A letter case alone is no change: a header value that is the same release (same hash, version and group by HS1) is kept as it is. `update` writes nothing and prints `nothing to change` for it. | `Ident.same_release` |
| HS6 | Security: HS1 is never true for another repository, another owner, another host, another tag form, another file prefix, another version, another hash or a letter that is not ASCII. The log check stays exact. | all the tests marked HS6 |

## 3. Every place with the same compare

"Header" is a value that a person or an author wrote. "Row" is a value that the registry gave (stored spelling).

| # | Place | Compare today | Decision | Why / test |
| --- | --- | --- | --- | --- |
| 1 | `Index.in_group` (`PickIndex` line 126, any series: `group.form ==`) | header group = candidate group, exact | **In scope** (HS2) | The cause of "update does not move". L0 case 3, L2 hs1 |
| 2 | `Outdated.versions` (`latest` and `new_series`) | exact | **In scope** (HS2) | L0 case 4, 5; L2 hs1 (`outdated`) |
| 3 | `ResolveBase.new_series`, `ResolveBase.set_edits` (`u.url != c.url`), `Pick` lines 226, 348, 450 (`slot.current == Ok(c.url)`) | the URL text as the identity of a release | **In scope** (HS5) | Without it a spelling-only move is written (found by the throwaway: `~ json: acme/json 2.1.1 -> 2.1.1`). L0 case 6 (`Ident.same_release`); L2 hs3 |
| 4 | `AuditCheck.state_of` | `r.group == e.group` | **In scope** (HS3) | The audit. L0 cases 7 to 9; L2 hs4 |
| 5 | `ClosureIndex.live` (held yanked row), `ClosureIndex.drop_labels` (header label with another hash) | `group.form ==` | **In scope** (HS1) | A held yanked value must stay a candidate (R-C9); a header label must win (R-AP28 case 1). L0 cases 12, 13 |
| 6 | `UnknownValues.anchor_note`, `UnknownValues.case_of` (private: `r.group == ...`) | exact | **In scope** (HS1) | Wrong note `fixed: not in the registry index`; a label conflict that is missed. L0 case 14. `case_of` has no test: it is not exposed (gap, see 9) |
| 7 | `Alias.in_header` (`tln add` of a name that the header has) | exact group | **In scope** (HS1) | `add acme/json` with `Acme/Json` in the header must be `Existing`. L0 case 11 |
| 8 | `AppName.same_tool`, `ToolsJson.clash`, `ToolsJson.of_app`, `ToolInstall.installed_key`, `ToolsPlan.is_app_of` (`[tools]`, `install --frozen`) | exact text of the name | **In scope** (HS4) | `tools.json` keeps the name as typed (slice 316 `gs8`: `ACME/foo`), so a second install `acme/foo` is a false clash of the binary name. L0 cases 15 to 17. The part after `owner/repo` stays exact |
| 9 | `LogProof.check_leaf`, `check_release`, `check_derived`, `to_check` | exact: the leaf, the row and the URL all have the stored spelling | **Not in scope: must stay exact** (HS6) | The log proves a label. Slice 316: both are the stored spelling, no false exit 16. L0 case 10 (guard) |
| 10 | `Age.matches` (`min-release-age-exclude`) | `caseless_ascii_equals` | Already relaxed | R-C12 |
| 11 | `ClosureIndex.candidates` (`row.repo` lower case), `AuditCheck.state_of` for `repos` (lower case), `Outdated` (`repos`, `successor_of`), `SuccessorFlow`, `AuditResolve`, `PickIndex` (named lower case) | lower case | Already relaxed | No change |
| 12 | `tln yank` (name from `GITHUB_REPOSITORY`) | the Worker finds the release by the tag | Not in scope | slice 316 `yank/gs17` is green: the name is not compared in `tln` |
| 13 | `tln add`, `tool install`, `tln x` with a typed name | lower case in the request; the stored name is written | Already right | slice 316 `gs7`, `gs8`, `gs16` (green) |
| 14 | `Pick.conflicts`, `Pick.needs_newer`, `Lags.dep_reason`, `Pick.why_of`, `Vars` (the variable of a group), `Matrix`, `Patched.in_group` | group of a header value against group of another header value (a dependency of another author) | **Not in scope** (Q-317-3) | Two author-written spellings. Needs its own rule: Design R-WS1, R-WS8. Pre-existing |
| 15 | `UnknownValues` second query, `closure` request `groups` | the group of the header is asked as written | See Q-317-1 | The Worker decides |

## 4. Cases

L0: `tests/unit/HeaderspellingTest.roc` (17 expects), driver `tests/unit/l0-39.roc`. L2: 5 cases of `tests/commands/cases/registry/`. The generator is `research/slice-317-gen/gen.py` (analog method of slice 314c2a). The world is that of `gs9` (slice 316): the answer of the closure query has the rows of json as `Acme/Json`.

### 4.1 L0

| # | Line | What it shows | Rules | Now |
| --- | --- | --- | --- | --- |
| 1 | 32 | `Ident.same_form`: 7 pairs that are the same group in other letter case | HS1 | red: todo |
| 2 | 49 | `Ident.same_form` refuses 18 pairs: repository (longer, shorter, dash), owner, swapped, host, host case, tag form, tag case, tag text after the version, file prefix, prefix case, prefix and none, path case, non-ASCII letter, extra path, text that is no form, empty | HS6 | red: todo |
| 3 | 84 | `Index.in_group`: the candidates `Acme/Json` of the group `acme/json`; not `Jsonx`, `v{v}`, `Engine-`, `Evil/Json` | HS2 HS6 | red by value |
| 4 | 100 | `Outdated.versions`: wanted and latest 2.1.1, no new series; the 4 other groups are never wanted or latest | HS2 HS6 | red by value |
| 5 | 120 | The header value is the newest in another spelling: `wanted` is its own version, no new series | HS5 | green (guard) |
| 6 | 134 | `Ident.same_release`: 3 same pairs, 9 other (hash, version, repository, owner, host, tag form, prefix, path and URL, 2 paths in another case) | HS5 HS6 | red: todo |
| 7 | 208 | `AuditCheck.state_of`: the entry `acme/json` finds the row `Acme/Json`; the row is yanked | HS3 | red by value (`NotIndexed`) |
| 8 | 218 | `state_of` is `NotIndexed` for: another hash, version, repository, owner, host, tag form, file prefix | HS6 | green (guard) |
| 9 | 241 | `state_of` with a decoy row before the right row | HS3 HS6 | red by value |
| 10 | 253 | The log check stays exact: a leaf in another case is `EntryDiffers`, a URL in another case is `UrlDiffers` | HS6 | green (guard) |
| 11 | 267 | `Alias.choose`: `Existing` for `Acme/Json` against `acme/json` (both ways); a new alias for `jsonx` and `Evil/Json` | HS1 HS6 | red by value |
| 12 | 279 | `ClosureIndex.live`: the held yanked row of another spelling stays; `Jsonx` and the tag form `v{v}` do not | HS1 HS6 | red by value |
| 13 | 287 | `ClosureIndex.drop_labels`: the row with another hash is dropped for the header label; same hash, `Jsonx`, `Evil/Json` stay | HS1 HS6 | red by value |
| 14 | 295 | `UnknownValues.anchor_note`: no note for the group `Acme/Json`; the note for `Jsonx` | HS1 HS6 | red by value |
| 15 | 303 | `AppName.same_tool`: 5 same pairs (`ACME/foo`, derived names), 7 other pairs (the part after `owner/repo` keeps its case) | HS4 HS6 | red by value |
| 16 | 328 | `ToolsJson.clash`: `ACME/foo` installed, `acme/foo` is `Same`; `acme2/foo` is `Taken` | HS4 | red by value |
| 17 | 341 | `ToolsPlan.frozen_check`: ref `acme/foo/prefix` and URL `Acme/foo` are the same app; `foo2` and `acme2` are findings | HS4 HS6 | red by value |

### 4.2 L2

| Case | What it shows | Rules | Now |
| --- | --- | --- | --- |
| `registry/hs1-update-other-case` | The commands of `gs9` and the same answer: `update`, `update json`, `outdated`, `install`. json 2.1.0 (yanked) moves to 2.1.1; `outdated` has the line; the yank warning on stderr | HS1 HS2 | red: `nothing to change`, no line |
| `registry/hs2-update-writes-stored-spelling` | `update json` with no dry run: the file gets `https://github.com/Acme/Json/releases/download/2.1.1/<hash>.tar.zst` | HS4 | red: `nothing to change`, no write |
| `registry/hs3-up-to-date-no-rewrite` | json 2.1.1 (the newest) in the header as `acme/json`: `nothing to change`, the file is not touched, `outdated` has no line | HS5 | green (guard) |
| `registry/hs4-audit-other-case` | `audit`: the finding `yanked json 2.1.0 acme/json "parse bug"`, exit 21 (`error[findings]`) | HS3 | red: `not checked`, exit 0 |
| `registry/hs5-refuses-other-groups` | The answer has rows with `repo: acme/json` but another group (`Acme/Jsonx` 9.0.0, tag form `v{v}` 9.1.0, `Engine-` 9.2.0, `Evil/Json` 9.3.0, `gitlab.com` 9.4.0). `update`, `outdated`: nothing. 3 audits of headers whose hash is only in such a row: `not checked` | HS6 | green (guard) |

### 4.3 What each expected file shows (read by hand)

| Case | stdout | stderr | exit |
| --- | --- | --- | --- |
| hs1 | run 1: `~ json: acme/json 2.1.0 -> 2.1.1`, `~ parser: ... 1.0.0 -> 1.1.0`, `~ pf: ... 0.1.0 -> 0.1.1`; run 2: only json; run 3: `outdated` with json, parser, pf; run 4: `nothing to change` | `warning: json: acme/json 2.1.0 is yanked ("parse bug"). Fix: tln update json.` | 0 |
| hs2 | `~ json: acme/json 2.1.0 -> 2.1.1`; the tree diff changes only the json line, to the URL with `Acme/Json` and the hash `9LY5pV...` | none | 0 |
| hs3 | `nothing to change`; `all packages are up to date` | none | 0 |
| hs4 | `audit: 3 packages checked (registry)`, the line `yanked  json 2.1.0  acme/json  "parse bug"  header: json`, `1 finding`, `fix: json: tln update json.` | `tln: error[findings]: findings that fail: acme/json@2.1.0:yanked. ...` | 21 |
| hs5 | `nothing to change`; `all packages are up to date`; 3 times `0 findings` and `note: not checked: acme/json <version>: the registry has no release of it` | none | 0 |

No expected file has a `/home/` path. The 3 red cases were baked from the analog world (the rows have the spelling `acme/json`, today's code) and changed only in the spelling of the rows and of the new URL. The guards `hs3` and `hs5` were baked with today's code.

## 5. Proposed texts

No new text. The audit, update and outdated texts are those of today. The URL that `update` writes has the spelling of the registry (HS4); the name in the line `~ json: acme/json ...` is the name of the header, as today (`ResolveBase.set_edits` compares the names with no case).

## 6. Questions (stop until answered) and recommendations

| # | Question | Recommendation |
| --- | --- | --- |
| Q-317-1 | `update` and `outdated` need the closure answer to have the rows of the group that the header asks. The Worker finds a group by the exact text of its form (`sql/closure/*.sql`, `names.value`), so for `github.com/acme/json/...` it gives no row of `Acme/Json`. The `tln` tests use an answer as the Worker would give it after a change (slice 316 solution A). Without the Worker change, only `audit` (the rows of a header hash come in the answer) and the `add` flows work in production. | A separate Worker slice (the read side): find the asked group with no letter case, answer with the stored spelling (never the asked one: slice 316 solution A2). One more slice for the cache key and the `?group=` compare. Then slice 317 is complete. A `tln`-only way (a second query with the spelling of the row of the header hash) costs one round trip each time the spelling differs, and is not recommended. |
| Q-317-2 | HS5: no write for a spelling-only difference. The other choice is to rewrite the spelling of every header value that `update` touches. | HS5. It is the smallest change of the file, and `hs3` shows it. |
| Q-317-3 | Mixed spellings in one header, or in the headers of the dependencies (items 14 of section 3): one package in 2 variables. | A later slice with the same helper `Ident.same_form` (R-WS1, R-WS8 change). Pre-existing, not new. |
| Q-317-4 | `tools.json` keeps the name as typed (`ACME/foo`, slice 316 P2). Should a later `tln tool install acme/foo` rewrite the name to the typed spelling, or keep the first? | Keep the installed name (HS4 only makes them the same tool). No output change. |
| Q-317-5 | `Ident.same_form` has the same rule as the Worker `Ingest.same_group`. The host is compared as text (`GitHub.com` is not `github.com`). `Ident.of_url` accepts only `github.com` today. Is this right? | Yes. |

## 7. Stubs and places to change

| File | Stub / change |
| --- | --- |
| `cli/lib/Ident.roc` | `same_form : Str, Str -> Bool` and `same_release : Str, Str -> Bool`, both `crash "todo"`, rules in the doc text. |
| `cli/lib/Index.roc` | `in_group`: series by text, form by `Ident.same_form` |
| `cli/lib/Outdated.roc` | `versions`: the `latest` filter and `new_series` |
| `cli/lib/AuditCheck.roc` | `state_of` (line 154) |
| `cli/lib/ClosureIndex.roc` | `live`, `drop_labels` |
| `cli/lib/UnknownValues.roc` | `anchor_note`, `case_of` |
| `cli/lib/Alias.roc` | `same_group` (private) |
| `cli/lib/AppName.roc` | `same_tool`: `owner` and `repo` with no case, the rest exact (a throwaway body is in the results) |
| `cli/lib/ToolsPlan.roc` | `is_app_of` uses `same_tool` for the name |
| `cli/lib/Pick.roc` (226, 348, 450), `cli/lib/ResolveBase.roc` (`set_edits`) | `Ident.same_release` in place of the URL text compare (HS5) |
| `cli/lib/PickIndex.roc` line 126 | the `any_series` filter |
| DESIGN-CLI.md | R-ID2 (the group key), R-AU1; DESIGN.md Q726 (a note). |

Not changed: `LogProof` (HS6), the Worker (Q-317-1).

## 8. Old expectations that change

One old L2 case changes (with a throwaway implementation, below). `registry/gs9-header-other-case` (slice 316, a guard "of today's limit"). I did not change it.

| Run | Old | New |
| --- | --- | --- |
| `update --file u2/main.roc --no-check --dry-run` (stdout) | lines `~ parser`, `~ pf` | one more line first: `  ~ json: acme/json 2.1.0 -> 2.1.1` |
| `update json --file u2/main.roc --no-check --dry-run` (stdout) | `nothing to change`, `dry run: nothing was written` | `check: skipped`, `$PROJECT/u2/main.roc`, `  ~ json: acme/json 2.1.0 -> 2.1.1`, `resolved at log:50, 0 probes`, `dry run: nothing was written` |
| `install --no-check --dry-run --file u2/main.roc` | `nothing to change` | unchanged, and the new stderr (below) |
| `outdated --file u2/main.roc` | rows parser, pf | one more row: `json     2.1.0    2.1.1   2.1.1   -` first |
| stderr (no file today) | none | `warning: json: acme/json 2.1.0 is yanked ("parse bug"). Fix: tln update json.` |
| `rules` text of the case | "the groups are compared by exact text (the open question...)" | The case documents the limit. Its new text should say that slice 317 gives the output above |

`hs1` is the same world with these new files, so `gs9` can be deleted when the code is green. No other old L0 or L2 test changes (full run with the throwaway: l0 all pass except the new `l0-38`; l2 only `gs9`).

## 9. Results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| `scripts/test.sh l0 l2`, stubs only | l0: 41 drivers, 39 pass; `l0-39`: 17 expects, 3 passed (guards 5, 8, 10), 14 failed (2 `todo` of `same_form`, 1 `todo` of `same_release`, 11 by value); `l0-38` is slice 318. l2: 1190 cases, 1182 passed, 8 failed (`hs1`, `hs2`, `hs4`; 5 of slice 318). All 1177 old cases pass, `gs9` too. |
| Throwaway implementation (all places of section 7, removed; script `.tmp/throwaway317.py`) | `l0-39`: 17 of 17 pass. L2 `hs1` to `hs5`: pass. Full l0: all pass (except `l0-38`). Full l2: only `gs9` fails, as listed. |
| What the throwaway found | A compare that is relaxed in the pick only writes `~ json: acme/json 2.1.1 -> 2.1.1` for a value that does not change (the guard `hs3` was red until HS5 was done in `Pick` and `ResolveBase.set_edits`). So HS5 is a rule, not a detail. |

## 10. Not verified

| What | Why |
| --- | --- |
| A real Worker answer for a header in another spelling | Q-317-1: the Worker does not give rows for the asked group. The fake answer is the one of slice 316 (`gs9`). |
| `UnknownValues.case_of`, `ResolveBase.new_series`, `Pick.conflicts` | Private or deep; covered only through L2 (`hs1`, `hs2`), not by a direct L0 test. |
| `tln lock`, `tln upgrade`, `tln install <name>` | They use the same functions; no separate case. |
| L3, W-layers, `OPT=speed` | Not run. |
