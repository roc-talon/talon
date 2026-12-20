# Slice 319: the closure query finds a group in another letter case

Status: done (tests and the answers of section 6 approved by the user, 2026-12-20). Design Q726 (slice 316: the registry stores GitHub's spelling). The `tln` side is slice 317.

## 1. Scope

A header has `github.com/acme/json/...`, the index has `github.com/Acme/Json/...`. The Worker finds a group by the id of the exact text (`Reads.form_id`), so `POST /v1/closure` gives no row, and `tln update` and `tln outdated` find nothing.

| In scope | Not in scope |
| --- | --- |
| The `groups` of `POST /v1/closure`: `worker/lib/ClosureQuery.roc`, `worker/sql/closure/prefix.sql` | The other read routes (section 5), the write side (slice 316), `tln` (slice 317), a migration |

## 2. Rules (proposals)

| Id | Rule |
| --- | --- |
| RC1 | A group of the request that has no release in the index names the stored group that is equal without ASCII letter case in the owner and the repository |
| RC2 | The answer has the stored spelling, never the asked one. The answer to another spelling has the same bytes as the answer to the stored spelling. The `series` and `range` of the ask filter the releases of the stored group |
| RC3 | Two spellings of one group in one request are two asks: a release stays when it fits all the filters of at least one spelling. The same text two times: a release must fit both, as today. A release is in the answer one time |
| RC4 | Security: only the owner and the repository, only ASCII letters, only the host `github.com` (exact text). The path, the tag form and the file prefix are exact. A group on another host is exact (R-AP56) |
| RC5 | A derived app (Design Q724) is never in `releases`. It is in `apps` only when the request has its hash, for each spelling |
| RC6 | A group text that has a release is found as today: the same answer, one D1 call, 13 statements. When the index has two spellings of one group and the request has a third one, the spelling of the oldest release wins (the smallest `log_index`, as slice 316 G2) |

## 3. How the asked group finds the stored group

### 3.1 Options

| | Option | Migration | D1 calls (exact / other case / not indexed) | Verdict |
| --- | --- | --- | --- | --- |
| S | One batch. The CTE `grp` adds the stored group for an asked form with no release | no | 1 / 1 / 1 | **Recommended** |
| T | A second read in the Worker, only when an asked form has no release | no | 1 / 3 / 2 | Breaks R-AP41 (budget: 1 call) and R-AP18 (one state of the index), 70 to 98 ms for each call |
| H | Use the rows of the header hash to learn the spelling | no | 1 / 2 / 1 | Works only when the hash of the header is indexed |
| C | A column or index with the lower-case form | yes, with a backfill | 1 / 1 / 1 | The fewest rows read. A migration only goes forward. Not necessary at this size |

### 3.2 D1 rows read (local D1, `research/slice-319/measure.mjs`)

"Today" and S: the whole batch of 13 statements. T: only its added resolve statement. "Another tag form": the repository is indexed, the asked tag form is not.

| Data | Ask | Today | S | T (added) |
| --- | --- | --- | --- | --- |
| 500 releases, 10 groups asked | exact | 72,877 | 73,140 (+0.4 %) | 23 |
| | other case | 10,222 (finds nothing) | 80,537 | 650 |
| | another tag form | 10,222 | 17,184 | 632 |
| | not indexed | 10,222 | 10,485 | 23 |
| 5000 releases, 10 groups | exact | 72,877 | 73,140 (+0.4 %) | 23 |
| | other case | 10,222 (finds nothing) | 130,037 | 5,150 |
| | another tag form | 10,222 | 66,684 | 5,132 |
| | not indexed | 10,222 | 10,485 | 23 |
| 2000 releases, 300 groups | exact | 256,084 | 262,727 (+2.6 %) | 603 |
| | other case | 16,602 (finds nothing) | 429,884 | 6,500 |
| | another tag form | 16,602 | 81,534 | 5,902 |
| | not indexed | 16,602 | 23,245 | 603 |

The SQL time of the exact request does not change visibly (10 to 14 ms for 10 groups). The exact request pays one index lookup for each asked group in each statement that uses `grp`. `releases.repo` has no index, so a request with a miss in an indexed repository scans `releases` one time in each of these statements. The live index has 487 releases. When `releases` grows, an index `releases(repo, version)` (slice 316, Q-E) removes the scan; this needs a migration, not a change of this slice.

### 3.3 Exact

| Part | Exact |
| --- | --- |
| `groups_json` (?1) | A group with the host `github.com`, an owner, a repository and a path gets 3 more members after `hi`: `repo` (`Reads.repo_id`), `head` (`github.com/<owner>/<repo>` in ASCII lower case) and `tail` (the rest, from the `/`, as sent). `head` and `tail` are written with `Json.to_str`: the text comes from the request. Each other group: the item of today |
| `prefix.sql` | `g0`: the items. `miss`: the items with a `repo`, no release of the form, and a row in `names` for `repo`. `rf`: the forms of these repositories with the first `log_index` (one scan, only when `miss` has a row). `sp`: for each missed form, the oldest form with the exact `tail` and the lower-case `head`. `grp`: `g0` and the found forms with `lo` and `hi` of the ask. A working text is `research/slice-319/prefix.sql` |
| `ClosureQuery.names_group(asked, stored)` | The same text, or both start with `github.com/` and `Ingest.same_group` |
| `ClosureQuery.keep_release` | The filters whose group names the group of the release (`names_group`). None: the release stays. Else it stays when, for at least one asked text, it fits all the filters with that text. A named hash always stays (R-AP63) |
| `head` is necessary | The SQL cuts the stored text at the length of `head`, and compares both parts. So the cut alone refuses the tag form `x/releases/download/{v}/` of the same repository (W2 `rc3` request 9). `head` refuses a release whose column `repo` is the asked repository, but whose group has another name of the same length (W2 `rc7`) |
| Can such a release exist? | Not from the Worker. Each way in uses the one `INSERT INTO releases` (`IngestRoutes.writes_of`), and `Ingest.plan` makes `repo` and the group from the same URL. `respelled` changes only the letter case. No statement changes `releases.repo`: a rename on GitHub changes `repos.state` and `successor` (slice 316, Q-B). So `head` is a second lock, for a row that was written by hand or by a later fault |

## 4. The answer, the limits and the caches

| Point | Result |
| --- | --- |
| `releases`, `artifacts`, `runs`, `nearest`, `epochs`, `hints`, `repos` | They come from the closure, so they follow with no code change |
| `unknown` | Only hashes (R-AP17). An asked group is never in it. No change |
| `checked` | It reads `grp`, so it has the repository, with its lower-case name |
| Limits (R-AP46) | 300 counts the groups of the request, before the D1 call. Each asked group adds at most one stored group |
| Size of ?1 | It now has the group text. The body has at most 256 KB, so ?1 stays below the 2 MB limit of D1 for a value |
| Cache of the Worker | None: the route is a POST with `no-store`, no ETag and no Cache API. So two spellings cannot share an entry, and no wrong answer can come from a cache |
| Cache of `tln` | Its key is the request, so two spellings stay apart. Both answers have the same bytes |
| Old `tln`, new Worker | The added rows are ignored (it compares by exact text): L2 `registry/gs9-header-other-case` shows it. No false exit 16, because the rows have the stored spelling |
| New `tln`, old Worker | As today: no rows |
| Rollback | The Worker alone. No state |
| Two stored spellings (the live index has none) | An exact ask gives only its own group. One corner changes: a release of the other spelling that comes only as a dependency is now filtered by the series of the ask |

## 5. Other read paths

| Path | Compare | In scope | Why |
| --- | --- | --- | --- |
| `GET /v1/releases?group=` (R-AP13) | exact text | no (Q-319-2) | R-AP56 says exact bytes. The cache key is the URL and R-AP69 drops only the key in the stored spelling, so another spelling could stay old after a publish. `tln` uses it for the previous release of a publish (GitHub's spelling) and for the offline copies |
| R-AP1 (releases of a repository), `?short=`, `?q=`, `/v1/repos?after` | lower case | no | Already right |
| Yank | tag and lower-case name | no | Already right (slice 316 `gs17`) |
| `hashes` of `/v1/closure`, R-AP2, R-AP4 | hash | no | base58 has letter case: it must stay exact |
| Log tiles, the leaf | stored text | no | The log proves a label: it must stay exact |
| A static or published index | | does not apply | There is none. The tiles have only leaves. If one comes, its key must be the lower-case `owner/repo`, or the client must ask with the stored spelling |

## 6. Questions for the user

| # | Question | Recommendation |
| --- | --- | --- |
| Q-319-1 | The cost: a request with a group that the index does not have, in a repository that it has, scans `releases` in each statement that uses the groups (table 3.2). Is this right, with no migration now? | Yes, option S. Add the index of Q-E when `releases` has some thousand rows |
| Q-319-2 | Must `?group=` accept another spelling too? It changes R-AP56 and R-AP69 | Not now. A later slice if a person or a tool needs it |
| Q-319-3 | RC3: two spellings with two filters in one request: the releases of both, or only those that fit both? | Both asks (union). Another spelling must not remove a row |
| Q-319-4 | RC6: two stored spellings and a third one in the request: the oldest, or both groups? | The oldest, as slice 316 G2. The live index has no such group |

The tests use the recommendations.

## 7. Tests

### 7.1 W0: `worker/tests/unit/ClosureSpellingTest.roc` (14 `expect`s, 11 red)

| Line | What it shows | Rule | Now |
| --- | --- | --- | --- |
| 18, 21 | `names_group`: 4 spellings, both ways; the tag form and the prefix | RC1 | red: todo |
| 24, 47, 48 | `names_group` refuses 16 texts (owner, repository, swapped, `%`, a letter that is not ASCII, tag form, prefix, path, host, no path, empty), the case of the tag form and of the prefix | RC4 | red: todo |
| 51 | Another host: only the exact text | RC4 | red: todo |
| 73, 76 | `groups_json`: `repo`, `head`, `tail`; two spellings are two items | RC1 | red by value |
| 79 | A quote and a backslash in the group stay text | RC4 | red by value |
| 85 | Another host, or no owner, repository or path: the item of today | RC4 | green (guard) |
| 126 | `keep_release`: series and range in another spelling; a named hash stays | RC2 | red by value |
| 137 | Two spellings with two series: both, not the third | RC3 | red by value |
| 144 | The same text two times: both filters | RC3 | green (guard) |
| 150 | Filters of other groups do not touch the release | RC4 | green (guard) |

### 7.2 W2: `worker/tests/cases/closure/`

Made by `research/slice-319/gen_w2.py`. The expected bodies are exact and are made from the rules and the rows, not read from a run. `notes.txt` of each case names each request. Each request has 1 D1 call (`expect/d1-calls`), the 413 has 0.

| Case | Requests | Red | Green guards |
| --- | --- | --- | --- |
| `rc1-other-case-same-answer` | 7 | 2, 3, 4, 6, 7: `acme/json`, `ACME/JSON`, with hashes, `Old/Lib` against lower case, two repositories | 1, 5: the stored spelling, byte-equal to today |
| `rc2-filters` | 8 | 1 to 6, 8: series, range, a range that nothing fits, a named hash, two spellings, the same text two times in another case | 7: the same stored text two times |
| `rc3-refuses-other-groups` | 22 | none | all: other owner, repository, tag form, prefix, path, host, wildcards, letters that are not ASCII, quotes |
| `rc4-other-parts-exact` | 6 | 1, 2, 4, 5, 6: tag form, prefix, derived app with and without its hash | 3 |
| `rc5-two-stored-spellings` | 4 | 3: a third spelling | 1, 2, 4 |
| `rc6-limits` | 2 | 1: 255 other spellings and 45 unknown groups | 2: 301 groups, 413 |
| `rc7-form-of-another-name` | 4 | none (made after the code) | all: the group decides, not the column `repo`: `new/lib` and `NEW/LIB` get nothing of `Old/Lib`; `OLD/lib` and `Old/Lib` get both releases of the group |

The runner counts D1 calls, not statements. The 13 statements are the list in `ClosureRoute.roc`, which this slice does not change.

### 7.3 Contract case, after the merge of slices 317 and 319

`tln` filters by exact group today, so a case shows nothing before slice 317. Proposal `tests/scenarios/registry/cw13-update-other-case`: the real Worker with `Acme/Json` 2.1.0 and 2.1.1, a header with `github.com/acme/json/...2.1.0`. `tln outdated` has the line of json, `tln update` writes the URL with `Acme/Json` and 2.1.1, a second `tln update` gives `nothing to change`. Also a guard: `Evil/Json` 9.0.0 is never chosen.

## 8. Stub and places to change

| File | Change |
| --- | --- |
| `worker/lib/ClosureQuery.roc` | The stub `names_group` (`crash "todo"`); `keep_release`; `group_item`; the doc text of `parse` |
| `worker/sql/closure/prefix.sql` | 3.3, and its header comment |
| DESIGN-REGISTRY.md | R-AP16 (the groups), R-AP41 row 4, R-AP63, R-AP64; a note in DESIGN.md Q726 |

## 9. An old expectation that must change

One: `worker/tests/unit/ClosureQueryTest.roc` line 159 compares the full `groups_json`. Its 3 groups on `github.com` get `repo`, `head` and `tail`. The new text is `research/slice-319/closure-query-test.patch`. It is not applied, because the test is green now. Apply it with the approval of the tests, before the code.

## 10. Output texts

None. No new text, no new member, no new problem type.

## 11. Results

The Worker builds are `--opt=dev`, made by hand as in slices 314c1 and 316 (the step `wbuild` uses `--opt=speed`). The throwaway implementation was in a copy and is removed.

| Step | Stubs | Throwaway implementation |
| --- | --- | --- |
| check, fmt, l0 | pass | |
| w0 | 1310 passed, 11 failed (all in `ClosureSpellingTest.roc`) | 1320 passed, 1 failed (section 9), 0 failed with the patch |
| w1 | 79 passed | 79 passed |
| w2 | 476 passed, 5 failed (`rc1`, `rc2`, `rc4`, `rc5`, `rc6`) | 481 passed |
| registry-contract | 12 passed | 12 passed |

Mutants of the throwaway implementation, each run on w0 and the W2 closure cases. All 9 fail at least one test:

| Mutant | Found by |
| --- | --- |
| `names_group` for each host | w0 51 |
| `keep_release` compares exact text | w0 126, 137; `rc2` 2, 5, 8 |
| Two spellings must both fit | w0 137; `rc2` 5, 6 |
| `tail` not compared; `tail` with no case | `rc3` 5, 6 and the tag form with slashes |
| `head` not compared | `rc3` 9 in the throwaway SQL. In the SQL of the slice: `rc7` 1, 2 |
| The exact text does not win | `rc5` 2 |
| The newest spelling, not the oldest | `rc5` 3 |
| `tail` not escaped | w0 79; `rc3` (a quote and a JSON member) |

## 12. Not verified

- D1 on Cloudflare: the rows and times are from the local D1. The size of ?1 was not tested there.
- A `--opt=speed` build of the Worker, and the step `wtrap`.
- An end-to-end run with the `tln` of slice 317 (section 7.3).
