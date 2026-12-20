# Slice 314c: the name of an app with no file prefix

Status: accepted by the user on 2026-12-20 (Design Q724), with the recommendations 1 to 4 of section 13. Question 5 (the `POST` of the Joy app) waits for the user after c1 is live. Next: tests for c1. `R-T29` in this text is replaced by slice 315 (Design Q725): a missing `roc:` pin does not stop the install. It replaces the `app:` label of `314-apps-as-tools.md` section 6.
The user decided (2026-12-20): (1) an author needs no rule about file prefixes; a release with two bundles with no prefix gives both. (2) No `app:` mark. The name of the app comes from the repository name: the app of `niclas-ahden/joy` is `niclas-ahden/joy/joy`.

Words: a **bare** file is `<hash>.tar.zst`. A **pair** is one bare app and one bare package or platform in one release. The **derived** label is the label that this slice makes for a bare app.

## 1. Decision summary

| # | Point | Proposal |
| --- | --- | --- |
| 1 | Does the idea of the user work? | Yes, with one change: use it for EVERY bare app, also for an app that is alone in its release (section 3) |
| 2 | Log group of a bare app | The group that a file with the prefix has: `github.com/o/joy/releases/download/{v}/joy-` |
| 3 | URL in the index row | The real URL of the file, with no prefix |
| 4 | Where a reader sees it | In a new answer member `apps`, never in `releases`. `tln` v0.0.5 ignores `apps` |
| 5 | D1 migration, change of old rows | None. The registry has 308 bare hashes: 192 packages, 116 platforms, 0 apps (read 2026-12-20) |
| 6 | Parts | c1 registry, c2 `tln`, c3 site. c1 first |

## 2. Label forms compared

| Form | Log group of the Joy app | Name | Result |
| --- | --- | --- | --- |
| **A. Derived group, every bare app** | `…/{v}/joy-` | `o/joy/joy` | **Recommended.** One label for a bare app and for a real `joy-` file, so the log itself refuses a second hash for `o/joy/joy@1.0.0`. A later real prefix goes on in the same group |
| B. Internal mark, shown as the derived name | `…/{v}/#app` or similar | `o/joy/joy` | Rejected. A marked app and a real `joy-` file are two labels with one shown name: two hashes for one name and version. A change to a real prefix starts a new group |
| C. Derived group for a pair only, plain group for an app alone | `…/{v}/` or `…/{v}/joy-` | `o/joy` or `o/joy/joy` | Rejected. The label depends on the other file and on the upload order (section 3) |

## 3. Why also an app that is alone

Assets come to GitHub one by one, and anyone can send `POST /v1/releases` with no token.

| Case | Form C | Form A |
| --- | --- | --- |
| The app is uploaded and indexed first, then the platform | The app takes `o/r@1.0.0` for ever. The platform gets 409 `label-conflict`, so the package cannot be used. **This trap exists today** | Two labels. Both are indexed, in any order |
| 1.0.0 has the app alone, 1.1.0 has platform and app | The tool moves from `o/r` to `o/r/r`. Slice 314b K8 (a bare app always wins) keeps `tool install o/r` on 1.0.0 | The tool is `o/r/r` in both. `tool install o/r` finds 1.1.0 |
| The reverse: first a pair, then the app alone | The name moves back | No change |

Cost: an app that is alone is shown as `o/r/r`. The user can still type `o/r` (314b K9). `tln` v0.0.5 with the registry cannot install such an app by `o/r`; no such app is indexed today.

## 4. Rules

The exact text of N5, N6 and N8 is in `314c1-registry.md` (changed on 2026-12-20 after the test step). Where the two files differ, that file holds.

| Id | Rule |
| --- | --- |
| N1 | **Derived prefix.** First the repository name in ASCII lower case, then `shown(<name>-)`, then `-` (correction of 2026-12-20: the text had `shown` first, so `Roc-X` gave `roc-x-` and `roc-x` gave `x-`). `shown` is `Ident.shown`: it cuts trailing characters that are not alphanumeric, then drops `roc-`. `joy` gives `joy-`, `roc-x` and `Roc-X` give `x-`, `My.App` gives `my.app-`. A repository name with no letter and no digit has no derived label: 422 |
| N2 | **When.** The kind from the archive header is `app` and the file has no prefix. Then `form` is the plain form and the derived prefix. The kind never comes from the request. A package or a platform never gets a derived label |
| N3 | **Pair.** One bare app and one bare package or platform: both are candidates. The package keeps the plain label |
| N4 | **Still refused**, as in slice 313: 2 bare apps, 2 bare packages or platforms, 3 or more bare bundles, a pair with one bundle that cannot be read. A pair with a real prefix (`engine-` two times) stays as in 313: only the package |
| N5 | **Occupied name.** The release has a package asset whose prefix gives the same shown name (no letter case): that file is used and the bare app is not a candidate (422 that names the file) |
| N6 | **Same label, other hash:** 409 (R-PU14), whichever file came first. The same hash under both file names is one row; it keeps its first URL |
| N7 | **Recorded file.** The file of a row is the last segment of `releases.url`, not form + hash. Without this, each derived row is set to `asset-replaced` at the next event |
| N8 | **Skip key of the reconcile.** For a bare file: version and (bare, app or not app). A row with a derived label is found by N10. So a repository rename does not index an old app again |
| N9 | **Answers.** R-AP1, R-AP2, R-AP13 and R-AP14 get a list member `apps` with the record of `releases`. A derived row is only in `apps`. The status is 200 when only `apps` has rows. R-AP17 gets `apps` only for asked hashes (for `tln audit`), and its `releases` leaves derived rows out |
| N10 | **How a row is known as derived.** The group ends with a file prefix, and the file in `url` has none (its name is `<hash>.tar.zst`). No new column. (Correction of 2026-12-20. The text was: `url` is not `https://` + form with the version + hash + `.tar.zst`. That is also true for a package with the tag `01.0.0`, because its version is 1.0.0.) |
| N11 | **Page.** R-AP14 pages by `log_index` over both lists together |
| N12 | **Name in `tln`.** The name of an `apps` row comes from `group`, not from `url` |
| N13 | **Log check.** For a tool from `apps`, `tln` accepts the URL with no prefix, only when the group is the derived group of the repository of the URL (N1). `add` and `lock` stay strict |
| N14 | **Choice for a typed `o/r`** (changes 314b K8 to K10): an app whose name is the derived name wins; else one prefix; else the list of names. A bare app row in `releases` (an older registry) still wins first |
| N15 | **One tool.** An installed tool `o/r` from a bare file and `o/r/<derived>` are the same tool for `clash`, `installed_key`, `tool update` and the `[tools]` check of `ref` and `url`. Else the same key with two names stops with exit 2 |
| N16 | **GitHub list.** `tool update`, `[tools]`, `add --tool` and `--registry direct` have no kind. For the name `o/r/<derived>` the 1 or 2 bare files of a release are candidates when no file has the real prefix. `first_app!` reads the header and skips the one that is not an app |
| N17 | **`tln publish`.** A pair gives two writes: the package first, then the app. The output names the app `o/r/<derived>` |
| N18 | **`tln yank <tag>`** yanks the package, as today. `tln yank --tool <tag>` yanks the app. A release that has only an app needs no flag. The route is by log index: no change |

## 5. Every place that turns a group into a URL, or back

| Place | Today | Need |
| --- | --- | --- |
| `worker/lib/Ingest.roc:109-152` `parse_url` | `form` from the URL as sent | Keep. A new pure function gives the final form after the kind is known |
| `worker/IngestRoutes.roc` `index!`, label read, cache keys (`dropping`) | Label read before the archive read | Read both labels for a bare URL. Set the final form after `Archive.read!`. Use it for the write, the read after it and the cache keys |
| `worker/lib/Ingest.roc` `after_read` | Another hash: 409 before any GitHub read | For a bare URL: 200 if a row of either label has the hash. A 409 only after the kind is known |
| `worker/PublishRoutes.roc:74`, `worker/lib/Publish.roc:219-224` | `form` for facts and provenance, before the kind is known | Final form. Else the publish facts go to the package label or nowhere |
| `worker/lib/Webhook.roc:334`, used in `Webhook.roc:358`, `IndexQueue.roc:311`, `Reconcile.roc:160,197,242` | File name from form + hash | N7. The SQL in `IndexQueue.roc:289` and `Reconcile.roc:40` also selects `r.url` |
| `worker/lib/Reconcile.roc:179,219,253` | Skip by tag and file prefix | N8. `reads_needed` and `list_work_kinds` count the recorded file as a package: count a derived row as an app |
| `worker/ReadRoutes.roc:242`, `worker/lib/Reads.roc:262` | `group` from the form | N9, N10 |
| `worker/sql/closure/*.sql` | The CTE `rel` gives all releases of each artifact | N9 |
| `worker/MoveRoutes.roc:186` `newest_sql` (`tln move`) | Takes the newest row of the repository, for one version the largest log index | Prefer a package or a platform. Else the app of a pair can be the "newest release" and its kind and `exposes` are compared with the package of the other repository |
| `cli/lib/ClosureIndex.roc:44-84` | The candidate name comes from `url` | **The reason for `apps`:** a derived row in `releases` is a second bare candidate of the package, and `add` could take the app |
| `cli/lib/LogProof.roc:36-46` | URL must be equal to group + version + hash | **The second reason:** an old `tln` shows the alarm `UrlDiffers` (exit 16). N13 |
| `cli/lib/FullName.roc:337` `decoded` | Filter by the name of the URL | N12 for `apps` |
| `cli/lib/AuditCheck.roc:120-160`, `UnknownValues.roc:277` | Group from the URL, then equal to the row | Tools: also look in `apps`. Else an installed app is always "not indexed" and its yank is not seen |
| `cli/lib/ToolsPlan.roc:245` | Name of `url` = name of `ref` | N15 |
| `cli/lib/Index.roc:21,180-225` | 2 bare files: warning, no candidate | N16 for tools only. `add` in `direct` does not change (R-DI4) |
| `cli/lib/Publish.roc` `settle`, `PublishFlow.roc:273` | One of a pair, form from the URL | N17 |
| `cli/lib/YankCheck.roc:104` | One row for one tag, else an internal error | N18. The error exists today for a tag with several prefixes |
| `site/lib/Catalog.roc:91-166` | Name from the group | Works for `apps` rows with no change |
| `site/Registry.roc:45-62` | Pages by the largest index of `releases` | Read `apps` too, and page by both lists. Else the loop can stop early |
| Compat facts, bot set (`sql/0002_triggers.sql`), dep groups, short names | By hash, kind 1 and 2 only, or by repository | None |

## 6. `tln` v0.0.5 and before

Read in the code: `FullName`, `ClosureIndex`, `LogProof`, `ToolInstall`, `Index`, `Ident`, `AuditCheck` and `YankCheck` are the same in tag `v0.0.5` and in master. Not run.

| Command | Result after c1 |
| --- | --- |
| `tool install o/r/r` | No candidate, exit 2. The app is not visible |
| `tool install o/r`, pair | As today: downloads the platform, then "no release with an app bundle", exit 2 |
| `tool install o/r`, app alone | No candidate, exit 2. With `--registry direct`: works as today |
| `add o/r`, `lock`, closure | Only the package. Never the app |
| Search | By repository, as today |
| `tln publish` of a pair | Writes only the package. The webhook or the reconcile brings the app |

A wrong bundle is not possible: the old `tln` does not read `apps`.

## 7. Hard names

| Case | Result |
| --- | --- |
| `roc-x` | `x-`, name `o/roc-x/x`, command `x`. A real file `x-` goes on in the same series. A real file `roc-x-` has the same shown name in another group. The only repository with this shape today, `roc-boink`, uses `boink-` for its app |
| `.`, `_`, upper case | Allowed. Trailing ones are cut by `shown`. Lower case, so `Joy` and `joy` give one label name |
| Name ends with base58 characters | No risk: `-` is not base58, so the hash is always cut at `-` |
| Name with `X.Y.Z` in it | Refused today (two version runs). No change |
| Repository rename `a` to `b` | The groups change today too (the repository is in the group). The app name also changes its last part: `o/a/a` to `o/b/b`. The follow of a successor for a tool must map derived to derived. Open question 4 |
| Transfer to another owner | The last part stays |

## 8. Conflicts and security

| Case | Result | Who can cause it |
| --- | --- | --- |
| A bare app is indexed, then a real `joy-<other hash>` is uploaded in the same release | 409 for the second file. The author makes a new version | The owner. Anyone can make the first index happen earlier, but only with files of the owner |
| Both files are there at the first index | N5: the real prefix wins | Owner |
| The app is deleted and another bare app is uploaded | 409 for the new one, the old row becomes `asset-replaced` | Owner. As today for packages |
| The package is deleted and an app takes its place | Today 409. New: the app gets its own label, the package row becomes `asset-replaced` | Owner. Not hidden: the package label never gets a second hash |
| Two hashes for one label | Not possible: `UNIQUE (form, version, version_text)` and the trigger `releases_label_conflict` | Nobody |
| Two hashes for one shown name and version | Possible only with two groups, for example `x-` and later `roc-x-` in one release. **This limit exists today** for real prefixes. N5 stops it when both files are there | Owner |
| A third party gives a package the app label | Not possible: the kind comes from the archive whose hash is checked | Nobody |
| The registry puts a platform in `apps` | `tln` reads the header before the build and refuses it (R-T10) | Registry |
| A log monitor builds the URL from the leaf | 404: no file has that name. It must use the index row. Write this in R-SG2 | - |

## 9. Releases that are already indexed, and rollout

| Step | What |
| --- | --- |
| 1 | Deploy 314b, then c1. No migration, no change of rows or leaves |
| 2 | Joy 0.35.0: the platform row stays. The app comes with one `POST /v1/releases` of its URL. The reconcile does not find it alone: GitHub answers 304 to the kept etag. The other way is to clear `repo_checks.etag` for the row, as after slice 273b (`docs/registry/deploy.md:183`) |
| 3 | The install of Joy 0.35.0 then stops on the missing `roc:` pin (R-T29, exit 2). Joy needs a new release with a pin, so step 2 is only a live test |
| 4 | Release `tln` with c2. Order c2 before c1 is also safe: with no `apps` member it works as 314b |
| 5 | c3: the site shows the platform and the app |
| Undo | Safe for readers. Leaves stay for ever: old Worker code after c1 sets derived rows to `asset-replaced` (N7), so roll back only with the cron stopped |

## 10. Parts and size (rough)

| Part | Files | Size |
| --- | --- | --- |
| c1 registry | `Ingest`, `IngestRoutes`, `MoveRoutes`, `PublishRoutes`, `Publish`, `Webhook`, `IndexQueue`, `Reconcile`, `Reads`, `ReadRoutes`, `ClosureQuery`, closure SQL, `packages/records/Index` and `Closure` | Large: about 400 lines of code, 30 W0 and 15 W2 cases |
| c2 `tln` | `ToolKind`, `FullName`, `LogProof`, `Index`, `ToolsJson`, `ToolsPlan`, `ToolUpdateFlow`, `ToolsStep`, `Publish`, `PublishFlow`, `YankCheck`, `AuditCheck`, `UnknownValues` | Large: about 350 lines, 30 L0 and 15 L2 cases. Can be cut: c2a install, update and log check; c2b publish, yank and audit |
| c3 site | `Registry`, the author text in `site/routes/about/Page.boink:24` | Small |

## 11. Rule rows that change

| Document | Rows |
| --- | --- |
| DESIGN.md | Q722 and Q723 (the app of a pair is also a candidate; no prefix rule), 4.1 R-ID2 and R-ID3 (derived name) |
| DESIGN-REGISTRY.md | R-PU6, R-PU13, R-PU14, R-PU17, R-PU20, R-PU21, R-PU23 (N1 to N8); R-AP1, R-AP2, R-AP13, R-AP14, R-AP17 (N9 to N11); R-AP15 and R-SG2 (a group can have a derived prefix) |
| DESIGN-CLI.md | R-DI4, R-T10, R-T24, R-T26, R-T28, R-LV2, R-PUB2, R-CM21 (`tln yank`), R-CM14 and R-AU1 (`tln audit`) |
| Slices | 313 (text J7, pair outcome J3 to J6, J10 to J12), 314 section 6, 314b K8 to K10 |

## 12. Tests by layer

| Layer | Cases |
| --- | --- |
| W0 | N1 table (`joy`, `roc-x`, `roc`, `Joy`, `a.b_`, `--`); N2 to N5 for each pair of kinds; N7 with a derived row; N8 after a rename; N10 |
| W2 | App first then platform, and the reverse (both indexed); real `joy-` before and after the bare app; same hash under both names; webhook, reconcile, publish with facts on the right label; reconcile two times gives no `asset-replaced`; R-AP1, R-AP2, R-AP13, R-AP14 and R-AP17 with `apps`; a page where the last row is in `apps` |
| L0 | N12 to N16, N18; `LogProof`: a derived URL is accepted for a tool and refused for a package; guard: `ClosureIndex.candidates` never sees `apps` |
| L2 | Install `o/r` and `o/r/r`, update, `[tools]` frozen check, `x`, publish of a pair, yank with and without `--tool`, audit of a yanked app, `direct` |
| L3 | Old `tln` v0.0.5 against an answer with `apps`: `add`, `tool install`, `audit` |

## 13. Open questions

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | Does an app that is alone in its release also get the name `o/r/r`? | Yes (section 3). Typing `o/r` works |
| 2 | Repository `roc-x`: is the group prefix `x-` or `roc-x-`? Both show `o/roc-x/x` | `x-`: it is the command name, and authors use it (`boink-`). After the first such leaf this cannot change |
| 3 | `tln yank <tag>` for a pair: the package only, the app with `--tool`? | Yes. A yank of both at once is a surprise for users of the package |
| 4 | Repository rename: does an installed tool follow from `o/a/a` to `o/b/b`? | Not in this slice. Print the new name, and the user installs it |
| 5 | Index the app of Joy 0.35.0 now? | Yes, one `POST` after c1 as the live test |

## 14. Checked and assumed

| Fact | State |
| --- | --- |
| Places of section 5 | Read in the code |
| 0 bare apps in 487 releases of 54 repositories | Read from the public API, 2026-12-20 |
| Behaviour of v0.0.5 | Read in the code, not run |
| `cli/lib/MoveCheck.roc:171-186` reads only `repos` of R-AP1 | Read: no change |
| A `POST` whose URL has another letter case in `o/r` makes another group (`parse_url` keeps the case as sent) | Possible finding outside this slice, not tested. c1 must use one spelling for both labels of a pair |
