# Slice 329: a file prefix that holds the version

Status: 329a and 329b are live. 329c (V8, names of deps on the site) is done on 2026-12-23; it goes live with the next site deploy. Design question: Q735 (accepted).

Parts:

| Part | Owner | What |
| --- | --- | --- |
| 329a | Registry session | The strip rule in `packages/records`, the Worker (ingest, publish, webhook, reconcile, index job), the re-scan and the operator yanks |
| 329b | **CLI design session** (R-DI4, R-DI5, R-DI6, R-LV2 are CLI rules) | `tln`: index group, direct mode, log check, closure key |
| 329c | Site session | Dep names (S-17), the Gone pages of the old groups |

Words used here:

| Word | Meaning |
| --- | --- |
| raw prefix | The file prefix of CLI R-DI4: the text of the asset name before the trailing base58 run |
| version segment | The text at the end of a raw prefix that spells the version of the release with `_` (section 3) |
| stable prefix | The raw prefix with its version segment removed (the strip) |
| Roc group | The group that roc computes (Design 2): URL minus the one dotted `X.Y.Z` run, minus the hash, plus the series |
| index group | The group of Talon (Design R-ID2): the registry form, the log `grp`, the name, the domain of `update` |

## 1. The case

`lukewilliamboswell/roc-native-windows` has 8 releases with packages (0.0.1, 0.1.0, 0.1.1, 0.1.2, 0.2.0, 0.3.0, 0.4.0, 0.5.0; GitHub list read 2026-12-21). Each release has 2 bundles:

| Asset | Kind (0.5.0, D1) | Today: log group | Today: name |
| --- | --- | --- | --- |
| `roc-native-windows-0_5_0-<hash>.tar.zst` | platform (log 883) | `github.com/lukewilliamboswell/roc-native-windows/releases/download/{v}/roc-native-windows-0_5_0-` | `lukewilliamboswell/roc-native-windows/native-windows-0_5_0` |
| `windows-0_5_0-<hash>.tar.zst` | app (log 884) | `.../{v}/windows-0_5_0-` | `lukewilliamboswell/roc-native-windows/windows-0_5_0` |

Why the site shows `native-windows-0_5_0`: Design R-ID3 (site S-2, `DerivedName.shown`) cuts the trailing non-alphanumeric characters of the **file prefix** and then drops a leading `roc-` of the **file prefix** (not of the repository). The prefix `roc-native-windows-0_5_0-` gives `native-windows-0_5_0`. This is correct today. After the strip, the names are `roc-native-windows/native-windows` (platform) and `roc-native-windows/windows` (app).

The author uses `_` on purpose. Their `release.roc` says: "Roc accepts one MAJOR.MINOR.PATCH occurrence before the content hash in a URL". A dotted version in the file name gives 2 runs in the URL, and roc refuses the URL. An upstream PR drops the version from the names. Old releases keep their names for ever, so Talon still needs the rule.

Survey of D1 (read-only, 2026-12-21): of all forms (`names` kind 2), only the 2 forms above have a digit in the file prefix. No other row of the index has a version segment. The repository row of `repo_checks` has `next_check_at` = 1798455892442 (2026-12-28 11:04 UTC). So 0.0.1 to 0.4.0 are not indexed yet.

## 2. What roc does (checked in the roc source)

Source: `src/base/url.zig` (`parseUrlPath`, `findVersionOccurrence`, `matchVersionAt`) and `src/compile/package_resolution.zig` (`urlGroupKey`), roc checkout `roc-inl1217` (commit b5bedf525d, 2026-12-18). This is the code that Design 2 cites.

| Fact | Effect |
| --- | --- |
| roc finds the version as 3 all-digit runs joined by `.`, with no digit and no `.` on each side. `0_5_0` is no version for roc. | In `.../download/0.5.0/windows-0_5_0-<h>.tar.zst` the one version is the tag `0.5.0`. |
| The url id is the URL between the scheme and the hash, with the version removed (a prefix part and a suffix part). The group key is `v0.<minor>@<prefix>\0<suffix>` (major 0) or `v<major>@...`. | The suffix of the url id is `/windows-0_5_0-`. So roc sees `windows-0_1_1-` and `windows-0_1_2-` as **2 different packages**, also in one series. |
| 2 or more dotted runs: `AmbiguousVersion`. | `.../download/0.5.0/windows-0.5.0-<h>.tar.zst` is refused by roc. A dotted version segment can never be in a usable URL under a version tag. |

So the statement of Q734 is correct: R-DI5 reads only the dotted run, roc does the same, and `0_5_0` is part of the roc group. It is not a Talon bug. The strip of this slice makes the **index group** of Talon wider than the **Roc group**. That is the same split as for a pre-release (Design Q662, Q665): Talon puts `0.26.0-rc1` in the group of `0.26.0`, and roc sees 2 groups.

What depends on "index group = Roc group" in Talon, and what this slice does with it:

| Place | Which group it must use | Change |
| --- | --- | --- |
| Closure walk, `Mvs`, R-C2, R-C3 (Resolution; `Closure.key_of`) | Roc group (Q665 (1)) | None. A test only: `windows-0_1_1-` and `windows-0_1_2-` are 2 closure rows, no R-C2 raise |
| Platform rule of Design 2 (one group, version, hash for each platform declaration) | Roc group | None. The URL is never changed, so roc sees the same text |
| One label, one hash (R-DI15, Registry R-PU14, R-PU19, trigger `label-conflict`) | Index label | None. In one release, the version gives one segment, and the collision rule (V6) allows one stable prefix per release, so (index group, version) maps to one roc label. A re-release of 0.5.0 with another spelling (`windows-v0_5_0-<new>`) is a label conflict in Talon (stricter than roc; wanted) |
| `tln update`, `upgrade`, `outdated`, `tln add owner/repo/<shown>` (R-DI6, Resolution R-UP*) | Index group | Yes: the domain now holds all releases. The written URL is always the real URL of the row or the asset, never built from group + version + hash |
| Log check R-LV2 (`LogProof.check_release`) | Index group (leaf `grp`) | Yes: today it rebuilds the URL from `grp`. It needs an exception (V9) |
| `direct` mode (GitHub list, R-DI4, R-DI5) | Index group | Yes: the same strip, or the 2 modes differ (R-PU6 says they must not) |
| `deps.form` (Registry R-RE19, written from `PackageUrl.url_form`) | Roc group | None (rows never change, R-RE6). Readers that show a name strip it (V8) |

Risk that this adds (the same as Q665): when `tln update` moves an app header from `X 0.1.1` to `X 0.1.2` and a dep `Y` still names `X 0.1.1`, roc builds 2 copies of `X` (2 Roc groups) and does not take the higher version. With a dotted name, roc would take 0.1.2 for both. The closure walk of Talon keeps the roc key, so Talon sees the same 2 rows, and a probe finds a type mismatch. For a platform this cannot happen (a package names no platform version that an app must share).

## 3. The rule (V1 to V9)

V1, the match. A raw prefix `P` of an asset of a release with version `X.Y.Z` (or `X.Y.Z-<pre>`, Design Q662) has a version segment when `P` is exactly:

```
P = H S E
H = "" | text whose last character is not an ASCII letter and not an ASCII digit
S = ["v"] X "_" Y "_" Z [ "-" PRE ]
E = one character of "-" "_" "."
```

| Item | Rule |
| --- | --- |
| X, Y, Z | The decimal numbers of the release version, as `Semver.to_str` writes them (no leading zero, no `+`). `00_5_0` and `0_5_00` do not match 0.5.0 |
| Separator inside S | `_` only (section 11, Q735-2). `.` cannot occur (roc refuses 2 runs, section 2) |
| `v` | Optional, lower case only |
| PRE | Only for a pre-release (Q662): `-PRE` is optional; when it is there it must be equal to the pre-release text of the tag (`0_6_0-rc1-` for tag `0.6.0-rc1`). For a final release, S has no `-PRE` |
| E | Exactly one character at the end of `P`. R-DI4 already says the last character of a prefix is not base58, so E is never part of the hash |
| H boundary | `H` is empty or ends with a non-alphanumeric character. So `foo10_5_0-` keeps its prefix for 0.5.0 (no strip of the `0_5_0` inside `10_5_0`), and `windowsv0_5_0-` keeps its prefix |
| Where | Only at the end of `P`. `windows-0_5_0-x64-` keeps its prefix (section 11, Q735-3) |
| Equality | S must spell the version of **this** release. `windows-0_4_0-` in release 0.5.0 keeps its prefix |

V2, the strip. When V1 matches, the stable prefix is `H` (with its own last separator: `windows-0_5_0-` gives `windows-`, `windows_0_5_0_` gives `windows_`, `0_5_0-` gives the empty prefix). Else the stable prefix is `P`.

Examples (all for release 0.5.0 unless the row says another tag):

| Raw prefix | Stable prefix | Shown (R-ID3) |
| --- | --- | --- |
| `roc-native-windows-0_5_0-` | `roc-native-windows-` | `native-windows` |
| `windows-0_5_0-` | `windows-` | `windows` |
| `windows-v0_5_0-` | `windows-` | `windows` |
| `windows_0_5_0_` | `windows_` | `windows` |
| `0_5_0-` | `` (bare) | V5 |
| `windows-0_4_0-` | `windows-0_4_0-` | `windows-0_4_0` |
| `foo10_5_0-` | `foo10_5_0-` | `foo10_5_0` |
| `windows-0_5_0-x64-` | `windows-0_5_0-x64-` | `windows-0_5_0-x64` |
| `windows-0-5-0-` | `windows-0-5-0-` | `windows-0-5-0` (Q735-2) |
| `windows-0_6_0-rc1-`, tag `0.6.0-rc1` | `windows-` | `windows` |
| `windows-0_6_0-`, tag `0.6.0-rc1` | `windows-` | `windows` |
| `windows-0_6_0-rc2-`, tag `0.6.0-rc1` | `windows-0_6_0-rc2-` | `windows-0_6_0-rc2` |
| `windows-0.5.0-` | not a candidate: roc refuses 2 runs (R-DI5, unchanged) | |

V3, where the stable prefix is used. Everywhere that the design says "the file prefix" for the identity, the count or the name: the form (R-AP15, R-ID2), the shown name (R-ID3), the derived-name refusal (R-PU6 (b)), "at most one asset for each prefix" (R-DI4), the reconcile label (R-PU23 `new_label`), the bare-file rules of Q724. The **hash** (R-ID5) and the **recorded asset** (R-PU20) keep the raw file name. The `url` of a row is always the real URL (R-AP15 already says so for a derived row).

V4, the version. The version still comes only from the dotted run of the URL (R-DI5). The segment is never read as a version. A release with a segment and no version tag is not a candidate (as today).

V5, an empty stable prefix (Q724 interplay). A file whose stable prefix is empty is a **bare** file for all rules of Q724: an app gets the derived group (`DerivedName.prefix(repo)`), a package or a platform gets the plain group. The test "a row is derived" of R-AP15 reads: "its group ends with a file prefix and the file in its `url` has **no stable prefix**".

V6, a collision in one release. When 2 or more package assets of one release have the same stable prefix (`windows-0_5_0-` and `windows-`, or `0_5_0-` and a real bare file), R-DI4 applies as written to the stable prefix: that prefix has no candidate, and Talon (and the job) prints the R-DI4 warning. No fallback to the raw prefix (Q735-4). The bare pair exception of Q722/Q724 (one app plus one package or platform) applies to a stable bare pair as to a real one. Today no release of the index has such a collision (survey).

V7, where the rule lives. One pure function in `packages/records` (a new module `VersionPrefix`, or a function in `DerivedName`), as slice 314c3 did for `DerivedName.shown`: one rule for the registry, `tln` and the site.

```
VersionPrefix.strip : { prefix : Str, version : Str } -> Str
  # version: the version text of the release, "0.5.0" or "0.6.0-rc1"
```

`PackageUrl` (roc-app-header) does not change: it keeps the roc rule.

V8, names of deps. `deps.form` stays the roc form (R-RE19, R-RE6). A reader that makes a name from a dep group (site S-17, `tln` output of deps) applies V2 with the dep version. So a dep on `.../{v}/roc-native-windows-0_5_0-` with version 0.5.0 shows as `lukewilliamboswell/roc-native-windows/native-windows`. Measured on 2026-12-23 (live D1, 581 `deps` rows): no dep has a version segment in its file prefix, and no dep names `roc-native-windows` (the `windows` app has the deps `http`, `weaver` and `zip`). So 329c changes no page today. The site keeps the dep names of old facts (S-16); no stored name has a segment, so 329c needs no rebuild of the catalogue.

V9, the log check (CLI R-LV2, **CLI part**). Today the row `url` must be `https://` + `grp`(`{v}` := version) + `hash` + `.tar.zst`. New exception, for packages and tools: the url can also have, in place of the file prefix `F` of `grp`, a raw prefix `P` with `VersionPrefix.strip({ prefix: P, version }) == F` and `P != F`. Nothing else may differ (host, owner, repo, tag, hash). Reason that this is safe: the leaf fixes (group, version, hash); the URL differs only in a version spelling that V1 allows, and the download checks the hash. The Q724 derived exception stays for tools; a derived tool URL can also have a stable-bare raw prefix (`0_5_0-<h>`).

## 4. Rule text changes (proposals for Q735)

| Rule | File | Change | Owner |
| --- | --- | --- | --- |
| R-ID2 | Design 4.1 | Add: "A version segment at the end of the file prefix (Q735, CLI R-DI4) is not part of the group. The closure walk keeps the roc rule (as Q665)." | Design |
| R-ID3 | Design 4.1 | `<shown>` is made from the stable prefix | Design |
| R-ID5 | Design 4.1 | No change (the hash). Add: the prefix of R-ID5 is the raw prefix | Design |
| R-DI4 | CLI 7.3 | Define raw prefix, version segment, stable prefix (V1, V2). "At most one asset for each prefix" counts stable prefixes (V6). A bare file is a file with an empty stable prefix (V5) | **CLI session** |
| R-DI5 | CLI 7.3 | "The prefix of the file name before the hash stays in the group" becomes "the stable prefix". Keep: the version is only the dotted run (V4) | **CLI session** |
| R-DI6 | CLI 7.3 | "group key is equal": the index group. A header URL with a raw prefix gives the stable group. A registry row whose group is the old raw form (log 883, 884) is in the group of its stable form for the match of `same_form` (V10 below) | **CLI session** |
| R-LV2 | CLI | The exception of V9 | **CLI session** |
| New R-DI16 | CLI 7.3 | The closure walk, `Mvs`, R-C2 and R-C3 use the roc group (the raw prefix), as Q665 (1) | **CLI session** |
| R-AP15 | Registry 4 | The form ends with the stable prefix. The derived test uses "no stable prefix" (V5) | Registry |
| R-PU6 | Registry 7 | The group uses the stable prefix (V1, V2). Refusal (b) compares the shown name of the stable prefix | Registry |
| R-PU23 | Registry 7 | A label is new when no row of the tag has its **stable** prefix. A row of a raw form does not block the label of the stable form (this is the re-scan of section 6) | Registry |
| R-RE19 | Registry 5 | Add: `form` is the roc form; a reader applies V8 for a name | Registry |
| S-2, S-17 | Site | S-2: the shown name of a group form is unchanged (the form already has the stable prefix). S-17: V8 | Site |

V10, a group form of an old row (**CLI part**, in `Ident.same_form`): 2 forms are the same index group when they are equal after V2 is applied to the file prefix of each with the version of the row. Only rows of the log before 329a can have a raw form (log 883, 884); they are yanked by the operator (section 6). The rule keeps a new `tln` correct with an old Worker during the deploy.

## 5. Behaviour list

| # | Behaviour | Part |
| --- | --- | --- |
| B1 | `VersionPrefix.strip` (V1, V2) | 329a (records, shared) |
| B2 | `Ingest.parse_url`: the form has the stable prefix; pre-release forms too | 329a |
| B3 | `Ingest.package_assets` / `resolve_assets`: groups by stable prefix; a collision is `many` (V6) | 329a |
| B4 | Q724 code (`label_forms`, `settle`, `occupant`, the derived test of rows): "no prefix" is "no stable prefix" (V5) | 329a |
| B5 | `Reconcile.list_work*`: `new_label` and `file_prefix` compare stable prefixes; a row with a raw form does not block the stable label | 329a |
| B6 | `Ident.of_url`, `Ident.same_form`: index group with the stable prefix (V10) | 329b |
| B7 | `Index.candidates` (direct): grouping and R-DI4 warning with stable prefixes | 329b |
| B8 | `LogProof.check_release` / `check_leaf`: V9 | 329b |
| B9 | `Closure.key_of`: roc key (test only) | 329b |
| B10 | Site: S-17 dep name with V8; Catalog of the old groups = Gone (S-6, no code) | 329c |

## 6. Migration of the 2 rows, and the re-scan

The log is append-only, and release rows change only in `yanked` and `withdrawn` (R-RE6). Options:

| Option | What | Result |
| --- | --- | --- |
| **A. New rows + operator yank (recommended)** | The re-scan indexes 0.5.0 again in the stable group (2 new leaves, the same 2 artifacts). The operator yanks log 883 and 884 with a reason (R-YK2, R-YK4) | No schema change, no new code for old rows. The same tool as Q734 (2) for a renamed prefix. A yank never hides a header value (R-C9). The old groups show as Gone on the site (S-6) |
| B. New `withdrawn` value `regrouped` | As A, but the Worker sets `withdrawn` | `withdrawn` has a `CHECK` list in `sql/0001_init.sql`. SQLite cannot change a `CHECK`: a rebuild of `releases`, and a rebuild breaks the triggers of `sweeps` that name `releases`. Old `tln` shows an unknown value (Q-244-3). Too much for 2 rows |
| C. Alias table (old form to new form) | Reads map the old form | Each read query and the sweep triggers must join it. The old rows stay live, so the bot set and R-AP1 show 2 rows for one release |
| D. No migration | Leave the 2 rows | The listing keeps `windows-0_5_0` beside `windows` for ever |

Why the re-scan finds 0.5.0 again: `Reconcile.list_work` makes a label new when no row of the tag has the same file prefix (`file_prefix(r.form) == file_prefix(t.form)`). After B2 and B5, `t.form` ends with `windows-` and the old row ends with `windows-0_5_0-`, so the label is new and the index job runs. The job finds no row of the label (stable form, 0.5.0), downloads the asset, checks the hash, and writes a new leaf and a new row with the existing artifact (artifacts are by hash; R-RE13 row 2 already allows 2 releases with one hash). The old row stays as it is (its recorded asset is still there, R-PU20).

Deploy order (each step waits for the step before):

| Step | Who | What | Check |
| --- | --- | --- | --- |
| 0 | Operator | If 329a is not live before 2026-12-28 11:04 UTC, move `next_check_at` of the repository again (+7 days), or the old rule logs 0.0.1 to 0.4.0 as 14 more raw groups | `SELECT next_check_at FROM repo_checks ...` |
| 1 | CLI session | Release `tln` with 329b (V6, V9, V10 accept both old and new rows) | L3 registry contract `cw*` |
| 2 | Registry session | Deploy the Worker with 329a. No D1 migration | W2, contract |
| 3 | Operator (user approval: one live D1 write) | `UPDATE repo_checks SET next_check_at = <now> WHERE repo = <id of roc-native-windows>` | next cron run (5 min) |
| 4 | Watch | 16 new rows: 8 releases x 2 assets, in `.../{v}/roc-native-windows-` and `.../{v}/windows-`; 0.5.0 reuses artifacts | `SELECT` of `releases` by repo |
| 5 | Operator | `PUT /v1/releases/883/yank` and `/884/yank` with the operator key, reason (proposal, TW24): `regrouped: the file prefix holds the version; the release is now in github.com/lukewilliamboswell/roc-native-windows/releases/download/{v}/<stable prefix> (Design Q735)` | R-AP1 of the repository: old rows `yanked`, new rows live |
| 6 | Site session | Site build (production waits for the user) | Names `native-windows`, `windows`; old names Gone |

Old `tln` (0.0.6 and before) after step 2: for the new rows, the log check R-LV2 fails (the URL is not `grp` + version + hash), so `tln add`, `update` and `install` of these 2 packages stop with exit code 16. A header that holds a 0.5.0 URL still works (R-LV1: a value that the header has now is not checked), and `tln audit` reports the yank with its reason. Only this one repository is affected (survey). Release notes of step 1 say so (Q735-6).

## 7. Tests (red)

| Layer | Case | Checks | Part |
| --- | --- | --- | --- |
| W0 | `packages/records/tests/VersionPrefixTest.roc`: each row of the example table of V2 (13 rows), and `0_0_1-` for 0.0.1, `v0_5_0-`, `V0_5_0-` (no strip), `windows--0_5_0-` (gives `windows--`), empty prefix (no change) | V1, V2, R-DI4 | 329a |
| W0 | `worker/tests/unit/IngestTest.roc`: `parse_url` of the 2 real 0.5.0 URLs gives forms `.../{v}/roc-native-windows-` and `.../{v}/windows-`, hash and version as before; `windows-0.5.0-<h>` under tag `0.5.0` is `not_release_url`; tag `0.6.0-rc1` with `windows-0_6_0-rc1-` gives `.../{v}/windows-`, version `0.6.0-rc1` | V1, V2, V4, R-PU6, Q662 | 329a |
| W0 | `IngestTest.roc`: `package_assets` of `[windows-0_5_0-<a>, windows-<b>]` (release 0.5.0) puts `windows-` in `many`; `[roc-native-windows-0_5_0-<a>, windows-0_5_0-<b>]` gives both in `chosen` | V6, R-DI4 | 329a |
| W0 | `worker/tests/unit/AppNameTest.roc` (or `IdentityTest.roc`): an app `0_5_0-<h>` of repo `joy` gets the derived form `.../{v}/joy-`; a package `0_5_0-<h>` gets `.../{v}/`; refusal (b) with a platform `joy-0_5_0-<h>` beside a bare app | V5, R-PU6 (b), Q724 | 329a |
| W0 | `worker/tests/unit/ReconcileTest.roc`: rows = log 883 and 884 (raw forms, tag `0.5.0`), list = the 8 real releases: `candidates` has all 8 ids; `changes` is empty (the old rows stay) | V3, R-PU23, B5 | 329a |
| W0 | `ReconcileTest.roc`: rows = new rows of the stable forms for all 8 tags: no candidate (no loop) | R-PU23, R-PU14 | 329a |
| W2 | `worker/tests/cases/ingest/q735-version-prefix`: seed log 883/884 as raw rows; `POST /v1/releases` with the 0.5.0 app URL: 201, row group `.../{v}/windows-`, `url` the real URL, a new leaf with `grp` `.../{v}/windows-`, the artifact id of the old row; a second POST: 200, no new leaf | R-PU6, R-PU14, R-SG2, V3 | 329a |
| W2 | `worker/tests/cases/reconcile/q735-rescan`: fake GitHub list of 2 releases (0.4.0, 0.5.0) and the seeded raw 0.5.0 rows: the cron sends 2 index messages; after the queue, 4 new rows in the 2 stable forms | R-PU23, R-PU13 | 329a |
| W2 | `worker/tests/cases/read/q735-ap1-after-yank`: R-AP1 of the repository with raw rows yanked and stable rows live: both listed, yanked flags as set | R-AP1, R-YK7 | 329a |
| L0 | `tests/unit/IdentTest.roc`: `of_url` of the 0.1.1 and 0.1.2 app URLs gives one group form `.../{v}/windows-`, versions 0.1.1 and 0.1.2, the label name `lukewilliamboswell/roc-native-windows/windows` | R-DI5, R-ID2, R-ID3, V2 | 329b |
| L0 | `IdentTest.roc`: `same_form` of `.../{v}/windows-0_5_0-` (version 0.5.0) and `.../{v}/windows-` is true; with version 0.4.0 it is false | V10, R-DI6 | 329b |
| L0 | `tests/unit/IndexTest.roc`: `candidates` of the GitHub list (direct) gives one group per asset kind for all 8 releases; a release with `windows-0_5_0-` and `windows-` gives no candidate of `windows-` and the R-DI4 warning | R-DI4, R-DI5, V6 | 329b |
| L0 | `tests/unit/ClosureTest.roc`: an app header with platform `roc-native-windows-0_1_2-` and a dep header that names `roc-native-windows-0_1_1-`: 2 closure rows (2 roc groups), no R-C2 raise | R-DI16, Q665 | 329b |
| L0 | `tests/unit/LogProofTest.roc`: row url `.../0.5.0/windows-0_5_0-<h>`, leaf `grp` `.../{v}/windows-`, version 0.5.0: `Ok`; the same with leaf version 0.4.0: `UrlDiffers`; url `windows-x-<h>`: `UrlDiffers`; url `windows-0_5_0-<other h>`: `UrlDiffers`; a raw leaf (`grp` ends with `windows-0_5_0-`) and the same url: `Ok` | R-LV2, V9 | 329b |
| L2 | `tests/commands/cases/add/q735-add-version-prefix` (registry) and `q735-add-version-prefix-direct`: `tln add lukewilliamboswell/roc-native-windows/native-windows` in a new app writes the real 0.5.0 platform URL | R-DI6, R-AD35, V3 | 329b |
| L2 | `tests/commands/cases/update/q735-update-across-spellings`: header platform 0.1.0 (`...-0_1_0-<h>`), releases 0.1.1, 0.1.2 in the stable group: `tln update` writes the real 0.1.2 URL (`...-0_1_2-<h>`) | R-DI6, R-UP*, V3 | 329b |
| L2 | `tests/commands/cases/audit/q735-old-group-yanked`: header 0.5.0 URL, answer with the raw row yanked (operator reason) and the stable row live: no finding (the new `tln` matches the stable row) | R-AU2, V10 | 329b |
| L3 | `tests/scenarios/registry/cw<next>-version-prefix`: `tln add` of the `windows` app against the real Worker in Miniflare passes the log check | R-LV2, R-AP1 | 329b |
| site | `site/tests/unit`: S-17 dep name of `.../{v}/roc-native-windows-0_5_0-` version 0.5.0 is `lukewilliamboswell/roc-native-windows/native-windows` | S-17, V8 | 329c |

## 8. Mutants (revert-check, the tricky ones only)

| # | Mutant | The test that must fail |
| --- | --- | --- |
| M1 | Strip any `N_N_N` segment, with no equality to the version | VersionPrefixTest `windows-0_4_0-` in 0.5.0 |
| M2 | No H boundary check | VersionPrefixTest `foo10_5_0-` |
| M3 | Strip also in the middle of the prefix | VersionPrefixTest `windows-0_5_0-x64-` |
| M4 | Accept `.` inside S (strip before the roc run count) | IngestTest `windows-0.5.0-` is `not_release_url` |
| M5 | Collision falls back to the raw prefix, or keeps both | IngestTest / IndexTest collision |
| M6 | `Reconcile.new_label` compares raw prefixes | ReconcileTest 8 candidates |
| M7 | `Closure.key_of` takes the index group | ClosureTest 2 rows |
| M8 | V9 accepts any extra text before the hash (not only the version segment of the leaf version) | LogProofTest `windows-x-`, version 0.4.0 |
| M9 | An empty stable prefix of an app keeps the plain group (no derived group) | AppNameTest |
| M10 | Pre-release: `-PRE` ignored or not compared | VersionPrefixTest `0_6_0-rc2-` for tag `0.6.0-rc1` |

## 9. Output (proposals, TW24)

| Case | Text |
| --- | --- |
| R-DI4 warning for a collision (V6) | The existing text of `tln` (slice 279b), with the stable prefix (decided by the user, 2026-12-21): `<owner>/<repo> <tag>: the release has <n> package assets with the prefix <stable prefix> (<hash>, <hash>). They are not candidates.` Example: `lukewilliamboswell/roc-native-windows 0.5.0: the release has 2 package assets with the prefix windows- (<a>, <b>). They are not candidates.` For an empty stable prefix: `... with no prefix (...)` |
| Ingest 422 `detail` for the same | The existing Worker text, with the stable prefix (user answer T2 of the 329a test review, 2026-12-21): `the release <tag> of <owner>/<repo> has <n> package assets with the prefix <stable prefix> (...). A release has one for each prefix.` |
| Operator yank reason | Section 6, step 5 |
| `--json` | No new field |

## 10. What does not change

- The hash text and the hash check (R-ID5, Q658).
- The version (R-DI5): only the dotted run.
- `PackageUrl` (roc-app-header): the roc rule.
- `deps` rows, leaves, artifact rows (R-RE6).
- No D1 migration, no new table, no new `withdrawn` value.

## 11. Open questions (each with a recommendation)

| # | Question | Recommendation |
| --- | --- | --- |
| Q735-1 | Migration of log 883 and 884: A (re-index + operator yank), B (new `withdrawn` value, table rebuild), C (alias table), D (none)? | **A.** No schema change; the same tool as Q734 (2); the new rows come from the normal re-scan |
| Q735-2 | Separators inside the segment: `_` only, or also `-` (`windows-0-5-0-`)? | **`_` only.** It covers the only case in the index and on GitHub that we know. `-` is common in names, and a wrong strip joins 2 packages. Add `-` later when a real case needs it |
| Q735-3 | Only at the end of the prefix, or also in the middle (`windows-0_5_0-x64-`)? | **End only**, as the user asked. A middle segment can be a variant name; no case is known |
| Q735-4 | A collision in one release (V6): no candidate for that stable prefix (as R-DI4), or fall back to the raw prefix? | **No candidate**, the R-DI4 rule as written. One rule, no special case, and 0 collisions in the index today. A fallback would put one release in a raw group again |
| Q735-5 | Pre-release: allow `X_Y_Z` alone and `X_Y_Z-PRE` (must equal the tag)? | **Yes, both.** The rc and the final then share the stable group, as Q662 wants |
| Q735-6 | Old `tln` (0.0.6 and before) stops with exit 16 on the new rows of this one repository (R-LV2). Accept, with a note in the release notes of the next `tln`? | **Accept.** One repository; a header value still works; the fix is to update `tln` |
| Q735-7 | The old groups `native-windows-0_5_0` and `windows-0_5_0` on the site: Gone pages (S-6, as roc-graph-layout), or hidden? | **Gone pages**, the Q734 (2) rule. No site code |
| Q735-8 | Should the Worker write new `deps.form` rows with the stable prefix? | **No.** `deps.form` describes the header text and the roc group; rows never change, so old and new rows would differ. Readers strip for names (V8) |
| Q735-9 | `tln update` can now move a header across raw spellings (0.1.0 to 0.1.2), and roc then sees a new package (section 2, risk). Accept as for pre-releases (Q665)? | **Accept.** The closure walk keeps the roc key and the probe finds a mismatch; this is the reason for the strip |
