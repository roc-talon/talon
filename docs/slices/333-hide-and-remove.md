# Slices 333 and 334: hide retired groups, and the operator remove (Design Q738, Q739)

Status: slice 333 is live since 2026-12-22 (Q738). Slice 334 is not built (Q739, decided by the user on 2026-12-21): the rows stay in D1.

Context: Design Q734 (2). On 2026-12-21 the operator yanked 4 releases that an asset rename left behind (live D1, `yanks` rows with `by` = operator, seq 1):

| Log index | Group | Version | Yank reason (as stored) |
| --- | --- | --- | --- |
| 48 | `github.com/lukewilliamboswell/roc-graph-layout/releases/download/{v}/` | 0.1.0 | superseded by lukewilliamboswell/roc-graph-layout/layout (asset renamed at 0.3.0) |
| 53 | same | 0.2.0 | same |
| 240 | `github.com/lukewilliamboswell/roc-blueprint/releases/download/core-{v}/` | 0.4.0 | superseded by the roc-blueprint-core- group (asset renamed); duplicate core-{v}/ group |
| 242 | same | 0.4.1 | same |

The user prefers that such entries are deleted from the database, not kept as soft yanks. The user decided: yank now, hide later, design the row delete, and list the exact rows.

## 0. Findings that change the plan

| # | Finding | Effect |
| --- | --- | --- |
| F1 | 240 and 242 are not duplicates of releases in another group. The `core-{v}/` group has 0.4.0 and 0.4.1 only. The `{v}/roc-blueprint-core-` group starts at 0.5.0. So it is a rename (`core-{v}/` to `{v}/roc-blueprint-core-`), as for roc-graph-layout. | The yank is correct. The word "duplicate" in the yank reason is not exact. |
| F2 | The platform releases 241 (roc-blueprint 0.4.0) and 243 (0.4.1) have a `deps` row `core` that points to the artifacts of 240 and 242 (`deps.dep` and `deps.form`). These platforms are not yanked. | A full remove of 240 and 242 is not possible without a change to the artifact facts of 241 and 243 (R-RE6). See Part C. The yank does not hurt 241 and 243: a transitive package is not a variable (Resolution R-AL13, and the "transitive package" row of Resolution 2): Roc sets it from the headers. |
| F3 | On the website, the `core-{v}/` releases are not a Gone package. By S-1 and S-2, a bare asset gets the name `owner/repo` for each tag form. So 240 and 242 show as 2 `Yanked` rows (0.4.0, 0.4.1) in the version list of the platform page `lukewilliamboswell/roc-blueprint`, beside the platform rows 0.4.0 and 0.4.1. The same merge puts `ir-{v}/` 0.2.0 and 0.3.0 into that list (0.2.0 and 0.3.0 show 2 times). | Part A must hide releases inside a live package, not only whole packages. The tag-form merge is a separate site question (Q333-5). |
| F4 | `lukewilliamboswell/roc-graph-layout` (group `{v}/`) is Gone (S-6) today: not in the search, the counts or the sitemap (S-30, S-106). But its page answers 200 with a canonical link (search engines index it), and the pages of `.../layout` and `.../mermaid` list it as a sibling (S-9). | Part A removes these 2 leftovers. |
| F5 | The registry has no route `GET /v1/releases/<log_index>`. The routes with a log index are the yank routes of R-YK1 (`PUT` and `DELETE /v1/releases/{log_index}/yank`). | Part B gives the answers of the yank routes, R-AP2, the closure and the ingest. |
| F6 | The site cron reads all pages of `GET /v1/releases?after=` from 0 at each run (every 5 min, `site/Registry.roc` `releases!`). | A deleted row leaves the site catalogue at the next run. The site needs no KV action. |
| F7 | The reconcile (R-PU23) sends each candidate of the GitHub list that the index does not have to the index job. The assets of 48, 53, 240 and 242 are still on GitHub. A `tln` with one of these hashes in a header sends an ingest for an `unknown` hash (R-AP28 case 2). | After a delete of the `releases` row, the label comes back with a new leaf, unless a tombstone stops it. The leaf guard of R-SG8 row 3 reads `releases`, not `log`. With another hash, the new leaf is a second hash for one label: the attack that the log must show (R-PU19). |

## Part A: slice 333, hide retired groups (Design Q738)

### A.1 The condition

A group is **retired** when each of its releases is yanked and the last yank of each release is by the operator. An author yank never retires a group: an author who yanks all versions keeps the Gone page (S-6), so that users can read the reason.

Today the wire has `yanked` and `yank_reason` (R-AP49), and not who yanked. So the registry adds one optional member. This is the only registry change of slice 333.

| Item | Change |
| --- | --- |
| R-AP49, Release | New member `yanked_by`: text or null. `author` or `operator`: the `by` of the last `yanks` row (R-RE10). `null` when the release is not yanked. Read in the same query as `yank_reason` (no new D1 call, R-AP41). Optional for a reader: a missing member is "not known", and the site then treats the release as not retired. |
| R-AP1, R-AP2, R-AP13, R-AP14, R-AP17, R-YK1 answers | They have the member through R-AP49. No other change: the lists still give the yanked rows, because `tln` needs them (R-C9, R-YK5, `tln audit`). |

### A.2 What each part does

| Part | Today | After slice 333 |
| --- | --- | --- |
| Site catalogue | A yanked release is a version with state `Yanked` (S-10). A package with only yanked or withdrawn versions is Gone (S-6). | The releases of a retired group are not in the catalogue. They are no version of any package (S-10), they do not count for S-3 to S-8, and they are not in the KV text `urls`. |
| Site package with only retired groups (roc-graph-layout bare) | Gone page, 200, canonical link | No package. A direct link (`/packages/lukewilliamboswell/roc-graph-layout`, also `/api/...`) answers 404 "There is no such package or route." with `noindex` and `no-store` (the present 404 path of `site/server.roc`). |
| Site package with also other groups (roc-blueprint) | The 2 `Yanked` rows of `core-{v}/` in the version list | The version list has no rows of `core-{v}/`. |
| Siblings (S-9), used by (S-19), deps (S-18) | Any state | A package that does not exist is not a sibling and not a user. A dep that points to it shows the name with no link (S-18 `Err(NoPage)`). |
| Search, counts, sitemap | Gone and moved packages are out (S-30, S-106) | No change (a package that does not exist is out too). |
| Registry search `GET /v1/packages?q=`, `?short=` (R-SN2, R-SN10) | By `owner/repo` | No change. The repository has other groups. |
| `tln` | A header value that pins a yanked release stays (R-C9, R-YK5). The closure gives the release with `yanked` true. `tln audit` prints the reason. A new resolve never picks it (R-C6). | No change. `tln` ignores `yanked_by`. |

Why 404 and not 301: the registry has no successor of a group. The yank reason is free text (R-YK6), and it does not always name a package (240, 242: "the roc-blueprint-core- group"). roc-graph-layout has 2 possible targets (`layout`, `mermaid`). A 404 is also what a removed release gives (Part B), so the site does not change when slice 334 runs.

### A.3 Rule ids

| Id | Change |
| --- | --- |
| R-AP49 | Add the member `yanked_by` (table row "Release") |
| R-RE10 | One sentence: the wire member `yanked_by` is the `by` of the last row |
| S-6 | Add: "A package whose groups are all retired (S-111) is no package. Gone is for the other cases." |
| S-9, S-18, S-19 | Add: "A package that S-112 drops is not here" (S-9, S-19). S-18: its dep link is `Err(NoPage)` |
| S-111 (new, id not confirmed) | The retired group: each release yanked, the last yank of each by the operator (`yanked_by` = `operator`). A missing `yanked_by` is not `operator`. |
| S-112 (new, id not confirmed) | The releases of a retired group are dropped before S-1 to S-11. A name with no release left is no package: `find` gives `NotFound`, the page and the API path answer 404. |
| Site test case | C3c: a package with operator yanks only: 404. C3d: an author yank of all versions: still Gone (C3). C3e: a retired tag-form group inside a live package: no rows in `versions`. |

Effect on the 4 releases: `/packages/lukewilliamboswell/roc-graph-layout` gives 404; the sibling lists of `.../layout` and `.../mermaid` lose it; the roc-blueprint version list loses the 2 `Yanked` rows.

## Part B: slice 334, operator remove (Design Q739)

### B.1 What "remove" can mean

The log cannot lose a leaf. Each `tln` keeps the largest checkpoint that passed (R-IX8) and checks each new one for consistency (R-LV10). A changed history is exit 16 (T4) for every client. So "delete completely" is not possible. A remove deletes the D1 rows that the API reads, and keeps:

| Kept | Why |
| --- | --- |
| The `log` row (leaf) and all tiles in R2 | R-LV10, R-SE2. The tiles are a function of the leaves (R-RE6, row 3 of the tile rules). |
| A tombstone row (new table `removals`) | F7: without it the reconcile or an ingest indexes the label again with a new leaf. It also gives the reason to an auditor. |
| Rows that other releases need | Shared artifacts (one hash in 2 labels, for example roc-blueprint-core 0.9.0, 0.10.0, 0.11.0 share one artifact), the repo rows, and an artifact that a `deps` row of a kept release points to (F2). |

### B.2 The tombstone

| Item | Rule (draft) |
| --- | --- |
| R-RE31 (new) `removals` | Key `log_index` (`INTEGER PRIMARY KEY`). Fields `reason` (TEXT NOT NULL, the rules of R-YK6), `time` (R-RE26). `STRICT`. Migration `sql/0012_removals.sql`. The label and the hash are in the `log` row of the same index, so the table does not copy them. Rows are only added (or deleted by the undo of B.7). 3 fields: in the limit of the Worker build. |
| Ingest, publish, index job (R-PU4, R-PU2, R-PU13) | The first D1 batch (the read batch) also reads `SELECT m.log_index FROM removals m JOIN log l ON l.idx = m.log_index WHERE l.grp = ? AND l.version = ?` for the label. A row: 410 `/errors/removed`, no write, no GitHub read after it. The `detail` names the log index and the reason. The index job of the reconcile and of the webhook writes nothing and logs one line. This is before the `label-conflict` check: a removed label with another hash is also 410. |
| R-SG8 row 3 (defence) | The leaf statement adds `AND NOT EXISTS (SELECT 1 FROM removals m JOIN log l ON l.idx = m.log_index WHERE l.grp = ? AND l.version = ?)`. If a remove comes between the read batch and the write batch, the leaf is not written, the release statement then fails the trigger `leaf-missing`, and the answer is 500 `internal`. That is an operator race, and it writes nothing. |

### B.3 The procedure

| # | Step |
| --- | --- |
| 1 | Pre-checks (SELECT only). The release exists. `yanked` = 1 and the last `yanks` row has `by` = operator. That yank is at least 7 days old (Q334-5). No `deps` row of an artifact of a release that is not removed (and not in this remove) has `dep` = the artifact of the release. Else stop: "has dependents", with their log indexes. |
| 2 | Backup. Save each row that step 3 deletes as JSON in `docs/registry/removals/<log_index>.json` (public data only: the same rows the API gives). This is the undo record (B.7). |
| 3 | One D1 batch, in this order: `INSERT INTO removals`; DELETE `yanks`, `provenance` of the log index; DELETE `releases` row; then, only when no other `releases` row has the same `artifact`: DELETE `compat`, `compat_hints`, `artifact_targets`, `artifact_about`, `deps` (the deps of the artifact itself), `artifacts`, and the `names` row of kind 1 (the hash); then, only when no other `releases` row and no `deps.form` has the group: DELETE the `names` row of kind 2 (the group). Never: `log`, `names` kind 3, `repos`, `repo_events`, `repo_checks`, `repo_about`, `repo_ratings`, `contributions`, `contributor_totals`, `sweeps`, `transitions`. Each DELETE has the guards of step 1 in its `WHERE`, because a batch cannot branch (`cloudflare-workers/API.md` RF4). |
| 4 | Cache: drop the keys of R-AP69 for the release, as a yank does (R-YK7): R-AP1 of the repository, R-AP2 of the hash, R-AP13 of the group. With an SQL procedure the Worker cannot drop them; the `max-age` of these routes is 60 s (R-AP24), so they go out by themselves after at most 60 s plus the age of a client copy. |
| 5 | Site: nothing. The next cron run (at most 5 min, F6) builds the catalogue with no row of the release. Page caches: `max-age=60, stale-while-revalidate=600`, so at most about 16 min in all. |

`contributions` rows stay: they are user evidence, and the trim of their nightly (R-CT15) removes them. `transitions` rows stay: their `changed` count can be 1 larger than a recount without the deleted `compat` rows (artifacts of 53 and 242 change from pass to fail once). A larger `changed` only splits an epoch (R-AP17 `epochs`), so the client infers less, never a wrong result. No recount.

Route or SQL: Q334-2. The recommendation is an SQL procedure in `docs/registry/remove-release.md`, as the compiler yanks (R-RE27, Design Q670), and no route. The Worker part of slice 334 is then only B.2 (the 410 checks) and B.5 (the reads).

### B.4 R-RE6 change (draft text)

Add at the end of R-RE6: "Exception: the operator remove (R-YK9) deletes the rows of a removed release: its `releases`, `yanks` and `provenance` rows. When no other release has its artifact, it also deletes the `artifacts`, `compat`, `compat_hints`, `artifact_targets`, `artifact_about` and `deps` rows of the artifact and its `names` row of kind 1. When no release and no `deps` row has its group, it deletes the `names` row of kind 2. A name id is a function of its value (R-IK2), so a later insert of the same name gets the same id. The `log` row is never deleted. A `removals` row (R-RE31) is only added."

Also change: R-YK4 (rows of `yanks` are only added, except R-YK9), R-PU15 (the same for `provenance`), R-SG8 row 3 (B.2), R-PU19 (a removed label is 410, not 409).

### B.5 What each reader sees for a removed release

| Reader | Answer |
| --- | --- |
| Tiles, checkpoint (R-AP11) | No change. The leaf `<grp> <version> <hash> <time>` stays public at tlog index `log_index - 1`. |
| An auditor of the log | Sees the leaf. The hash stays verifiable: the asset URL is made from the leaf (`https://` + `grp` with `{v}` = `version`, + `hash` + `.tar.zst`, R-LV2), and the BLAKE3 of the asset must be the hash, while GitHub keeps the asset. The registry API has no release for the leaf; `removals` (R-RE31) explains it (Q334-4: a public list). A compiler leaf also has no release row, so "each leaf has a release" was never a rule. |
| `tln` with the hash in a header | The closure gives the hash in `unknown` (R-AP17). `tln` sends one ingest (R-AP28 case 2). The ingest answers 410. That is case 3 ("an ingest that gave 4xx"): `tln` reads the facts from the archive, as `direct` mode (R-DI7). The header value stays (R-C9). No log check: a value that the header has now is not checked (R-LV1). So the build still works. Loss: `tln audit` no longer prints the yank reason for it. |
| `tln add`, `update` with no pin | The release is not in R-AP1 or R-AP13, so it is no candidate. As with a yank. |
| A kept release whose `deps` row points to the removed artifact | Not possible: step 1 refuses the remove (F2). |
| `PUT` or `DELETE /v1/releases/{log_index}/yank` | 410 `/errors/removed` (proposal), with the reason in `detail`. R-YK1 keeps 404 for an index that never was a release (a compiler leaf). |
| `GET /v1/artifacts/{hash}` (R-AP2), `.../compat` (R-AP4) | 404 `not-found`, as any hash that the registry does not index (when the artifact rows were deleted). |
| `POST /v1/releases` (ingest, publish) for the label | 410 `/errors/removed` (B.2) |
| `GET /v1/releases?after=` (R-AP14), `?group=` (R-AP13) | No row. Log indexes have a gap. The site and the clients do not need contiguous indexes (S-75 takes the largest index). |
| Site | 404 for a package with no release left; no row in the version list otherwise (the same as Part A). |

### B.6 Must a yank come first?

Yes (recommended). Reasons: (1) users with a pin get the yank reason from `tln audit` for some days before the release goes; (2) the cache copies of the lists already show the release as yanked, so a stale copy never offers a release that the registry then refuses; (3) Part A already hides it, so the remove changes nothing a site visitor sees. The pre-check of step 1 asks for an operator yank at least 7 days old (Q334-5).

### B.7 Undo

There is no undo route. An ingest cannot restore: the label is 410, and a new ingest would write a new leaf. The undo is a manual SQL procedure: insert the rows of the backup of step 2 again (the `releases` row with its old `log_index`; the trigger `leaf-missing` passes, because the leaf is in `log` with the same group), then delete the `removals` row. The undo also needs the R-AP69 cache drop or 60 s.

### B.8 Yank plus hide, or remove

| Item | Yank and hide (slice 333) | Remove (slice 334) |
| --- | --- | --- |
| What a site visitor sees | Nothing | Nothing |
| What the API lists give | The rows, with `yanked` true | No rows |
| Rule changes | R-AP49 member, S-6, S-111, S-112 | R-RE6 exception, R-RE31, R-YK4, R-PU15, R-PU19, R-SG8 row 3, R-YK9 to R-YK11, a new error type, a migration |
| Rows left in D1 | All (for 48 and 53: 75 rows, about 20 KB) | The `log` row, one `removals` row each (and for 240, 242 the rows that 241, 243 need) |
| Re-ingest of the label | Not possible: the `releases` row is the label | Not possible only because of `removals` |
| `tln audit` for a pinned user | Prints the reason | Prints nothing for that value |
| Undo | `DELETE .../yank` (R-YK1) | Manual SQL from a backup |
| Risk | None new | A wrong guard can delete a shared artifact; a wrong leaf guard can write a second leaf for a label |

Recommendation: build slice 333 now. It gives the result that the user sees. Build slice 334 only if the user still wants the rows out of D1 after slice 333; then remove 48 and 53 only, and keep 240 and 242 as yank and hide (F2).

### B.9 Rule ids (draft)

| Id | Text (draft) |
| --- | --- |
| R-YK9 (new) | Remove. The operator can remove a release that has an operator yank at least 7 days old and no dependent (no `deps` row of a kept artifact points to its artifact). The procedure (`docs/registry/remove-release.md`) deletes the rows of R-RE6 (exception), keeps the leaf, and adds a `removals` row (R-RE31). An author cannot remove. |
| R-YK10 (new) | A removed label is never indexed again: an ingest, a publish and the index job answer 410 `/errors/removed`, and the leaf statement (R-SG8 row 3) writes no leaf for it. |
| R-YK11 (new) | The answers for a removed release (the table of B.5). |
| R-RE31 (new) | `removals` (B.2). |
| Error type | `/errors/removed`, 410: "The operator removed this release from the index. Its log leaf stays." Add to the error table of section 4.2. |

## Part C: the rows of the 4 releases (live D1, read 2026-12-21, SELECT only)

Ids are the exact 64-bit values (read with `CAST(... AS TEXT)`).

### C.1 roc-graph-layout `{v}/` 0.1.0 (log 48) and 0.2.0 (log 53)

| Table | Key of each row | Rows | Action |
| --- | --- | --- | --- |
| `releases` | log_index 48; 53 | 2 | delete |
| `yanks` | (48, 1); (53, 1) | 2 | delete |
| `provenance` | (48, via 3 `ingest`); (53, via 3) | 2 | delete |
| `artifacts` | -4672241957463955339 (48); 5775306740095961170 (53). No other release has them. | 2 | delete |
| `names` kind 1 (hash) | -4672241957463955339; 5775306740095961170. No `deps.dep` points to them. | 2 | delete |
| `names` kind 2 (group) | 438746884910536800 = `github.com/lukewilliamboswell/roc-graph-layout/releases/download/{v}/`. No other release, no `deps.form`. | 1 | delete |
| `compat` | artifact -4672241957463955339: 31 rows (bot, target 0, all `fail`); artifact 5775306740095961170: 31 rows (bot, target 0; 17 `pass`, 14 `fail`) | 62 | delete |
| `compat` with `log_index` 48 or 53 (author rows) | none | 0 | - |
| `compat_hints`, `contributions` | none for these artifacts | 0 | - |
| `deps` (rows of these artifacts; rows that point to them) | none; none | 0 | - |
| `artifact_targets`, `artifact_about` (also `module_docs`) | none | 0 | - |
| `log` | idx 48; 53 | 2 | **keep** (leaves) |
| `names` kind 3 (repo) | -6127256005687065969 `lukewilliamboswell/roc-graph-layout` | 1 | keep (shared with releases 456, 465, 475, 874 `layout-` and 460, 472, 480, 875 `mermaid-`) |
| `repos`, `repo_checks`, `repo_about`, `repo_ratings` (github) | repo -6127256005687065969 | 1 each | keep (shared, the repository stays) |
| `repo_events` | repo -6127256005687065969 | any | keep (R-RE6) |
| `transitions`, `sweeps` | not keyed by release | - | keep (B.3) |
| `faults` | none for these keys | 0 | - |
| New `removals` | 48; 53 | 2 | add |

Total: 73 rows to delete, 2 rows to add.

### C.2 roc-blueprint `core-{v}/` 0.4.0 (log 240) and 0.4.1 (log 242)

| Table | Key of each row | Rows | Action |
| --- | --- | --- | --- |
| `releases` | log_index 240; 242 | 2 | delete (only if Q334-3 allows) |
| `yanks` | (240, 1); (242, 1) | 2 | delete (same) |
| `provenance` | (240, via 3); (242, via 3) | 2 | delete (same) |
| `artifacts` | 1974295390298654774 (240); 657369470291302901 (242) | 2 | **keep (shared with release 241 and 243: `deps` rows (-5776121291084096139, `core`) and (5914804847231346661, `core`) point to them)** |
| `names` kind 1 (hash) | 1974295390298654774; 657369470291302901 | 2 | keep (same reason: `deps.dep`) |
| `names` kind 2 (group) | -4024597281186086393 = `.../roc-blueprint/releases/download/core-{v}/` | 1 | keep (`deps.form` of the 2 rows above) |
| `compat` | artifact 657369470291302901: 31 rows (bot, target 0; 11 `pass`, 20 `fail`); artifact 1974295390298654774: none | 31 | keep (facts of an artifact that stays) |
| `compat_hints`, `contributions`, `artifact_targets`, `artifact_about`, `deps` of these artifacts | none | 0 | - |
| `deps` that point to these artifacts | (-5776121291084096139, `core`) of release 241; (5914804847231346661, `core`) of release 243 | 2 | keep (facts of live platform releases, R-RE6) |
| `log` | idx 240; 242 | 2 | **keep** (leaves) |
| `names` kind 3, `repos`, `repo_checks`, `repo_about`, `repo_ratings`, `repo_events` | repo -8181808790442323608 `lukewilliamboswell/roc-blueprint` | 1 each | keep (shared with 30 other releases) |

So for 240 and 242 the procedure of B.3 can delete only 6 rows (`releases`, `yanks`, `provenance`), and step 1 refuses even that, because 241 and 243 depend on them. The recommendation is: keep 240 and 242 as yank and hide.

### C.3 Row counts

| Table | 48, 53 delete | 240, 242 delete (if allowed) | Keep |
| --- | --- | --- | --- |
| releases | 2 | 2 | 0 |
| yanks | 2 | 2 | 0 |
| provenance | 2 | 2 | 0 |
| artifacts | 2 | 0 | 2 |
| names | 3 (2 hash, 1 group) | 0 | 3 (2 hash, 1 group) + 2 repo names |
| compat | 62 | 0 | 31 |
| deps | 0 | 0 | 2 (point to 240, 242) |
| compat_hints, contributions, artifact_targets, artifact_about | 0 | 0 | 0 |
| log | 0 | 0 | 4 |
| Total | 73 | 6 | - |

### C.4 Other rename leftovers in the index

Method: for each repository with 2 or more groups, a pair of groups of one kind where each version of the old group is below the first version of the new group, and at least half of the module names are shared (525 releases, live D1).

| Repository | Old group | New group | Verdict |
| --- | --- | --- | --- |
| lukewilliamboswell/roc-graph-layout | `{v}/` 0.1.0 to 0.2.0 | `{v}/layout-` 0.3.0 to 0.5.0, all modules shared | Yanked today (48, 53) |
| lukewilliamboswell/roc-blueprint | `core-{v}/` 0.4.0 to 0.4.1 | `{v}/roc-blueprint-core-` 0.5.0 to 0.15.0, all modules shared | Yanked today (240, 242) |
| lukewilliamboswell/roc-blueprint | `ir-{v}/` 0.2.0 (log 236), 0.3.0 (log 239). Modules `Ir`, `Sexpr`, `Value`; 0.3.0 adds `Project`, `Request`, `Plan`, `Layout` | `core-{v}/` 0.4.0 shares 5 of 7 modules (`Layout`, `Project`, `Request`, `Sexpr`, `Value`); `Ir` and `Plan` are gone | **New candidate**: the first name of the same line (ir, then core, then roc-blueprint-core). Not yanked. Platforms 237 (0.2.0) and 238 (0.3.0) depend on `ir-0.2.0` (log 236). 239 has no dependent. Q334-6. |
| Karakatiza666/roc-boink | `{v}/roc-boink-web-check-`, `{v}/roc-boink-web-templates-`, `{v}/roc-boink-web-templates-check-`, each 0.0.1 only, platforms with modules `Task`, `WebSocket` | `{v}/roc-boink-web-` 0.0.1 to 0.0.6 has the same modules and also 0.0.1 | Not a rename: platform variants beside the main group (Q734 (1)). They stopped at 0.0.1. Keep. |

No other pair matched.

## Part D: questions for the user (TW17)

| # | Question | Options | Recommended |
| --- | --- | --- | --- |
| Q333-1 | Which groups does the site hide? | (a) a group with only operator yanks (needs the wire member `yanked_by`); (b) a group with only yanks of any kind (no registry change; an author who yanks all versions loses the Gone page) | (a). The author yank keeps its reason page. The registry change is one optional member. |
| Q333-2 | What does a direct link to a hidden package give? | (a) 404 and `noindex`; (b) 410; (c) 301 to a successor | (a). The registry has no successor (the reason is free text; roc-graph-layout has 2 sibling packages). 404 is also the result after a remove, so the URL answer does not change again. |
| Q333-3 | The site rule ids S-111 and S-112 (and Q738, Q739, slices 333, 334): are they free? These ids are shared with the TalonRegistry session. | - | Confirm before the rules go into the code. |
| Q333-4 | Fix the yank reason of 240 and 242 ("duplicate core-{v}/ group" is not exact, F1)? A new yank of a yanked release changes nothing (R-YK1 is idempotent), so a new reason needs an unyank and a yank (2 more `yanks` rows). | (a) leave it; (b) unyank and yank with "superseded by lukewilliamboswell/roc-blueprint/blueprint-core (renamed after 0.4.1)" | (a). Part A hides the text from the site; `tln audit` shows it only to a user who pinned 0.4.x. |
| Q333-5 | The site puts the bare asset of each tag form (`ir-{v}/`, `core-{v}/`) under `owner/repo`, beside the platform (F3). Should a tag prefix give a shown name, as a file prefix does (S-2, CLI R-ID3)? | (a) a separate question for the site and CLI design session; (b) in slice 333 | (a). It changes the name rule of the CLI too (R-ID3). Slice 333 hides only retired groups. |
| Q334-1 | Build the remove (slice 334) at all, after slice 333 hides the releases? | (a) yes, for 48 and 53; (b) not now, yank and hide only | (b), because a remove keeps the leaf and needs a tombstone anyway, and it removes the `tln audit` note. If the user still prefers the delete: (a), with the rest of these answers. |
| Q334-2 | Route or SQL procedure? | (a) `DELETE /v1/releases/{log_index}` with the operator key, which also drops the caches; (b) a documented SQL procedure, as the compiler yanks (R-RE27) | (b). Few removes, operator only. The Worker part is only the 410 checks. Caches expire in 60 s. |
| Q334-3 | 240 and 242 have dependents (platforms 241, 243, F2). What to do? | (a) keep them as yank and hide; (b) delete only `releases`, `yanks`, `provenance` (6 rows) and keep the artifact facts; (c) also yank or remove 241 and 243 | (a). (b) leaves artifacts with no release, a state that no rule has. (c) hides good platform releases. |
| Q334-4 | Is the list of removals public? | (a) a small read `GET /v1/removals`: `{removals: [{log_index, group, version, hash, reason, time}]}`; (b) only in `docs/registry/removals/` | (a). A log monitor can then explain each leaf with no release row. |
| Q334-5 | How old must the operator yank be before a remove? | 0 days, 7 days, 30 days | 7 days. 48, 53 could then be removed from 2026-12-28. |
| Q334-6 | Retire `ir-{v}/` 0.2.0 and 0.3.0 (log 236, 239) of roc-blueprint as the same rename (C.4)? | (a) yank both by the operator (reason "superseded by lukewilliamboswell/roc-blueprint/blueprint-core (renamed ir, then core)"), hide by slice 333, remove none (236 has dependents 237, 238); (b) leave them | (a), after the user confirms that ir is the first name of core. Ask the owner if not sure. |
| Q334-7 | The answer code for a removed label and for the yank routes | 410 `/errors/removed`; 404 `not-found`; 409 | 410. `tln` already treats a 4xx ingest as "read the archive" (R-AP28 case 3), so no client change. |
| Q334-8 | The `transitions` counts after a delete of `compat` rows (B.3) | (a) keep (a larger `changed` only splits an epoch); (b) recount the pairs of each deleted row | (a). |

## Draft Design rows (not in DESIGN.md yet)

| Q | Question | Answer (draft) |
| --- | --- | --- |
| Q738 | Slice 333: after the operator yanks of Q734 (2), does the website still show a group that an asset rename retired? | Draft, not decided (docs/slices/333-hide-and-remove.md, Q333-1 to Q333-5). A group is retired when each release is yanked and the last yank of each is by the operator. The wire gives the new optional member `yanked_by` (`author`, `operator` or null) in each release record (Registry R-AP49, R-RE10). The site drops the releases of a retired group before it builds the packages (S-111, S-112): no version row, no sibling, no user, no dep link; a name with no release left has no page, and a direct link answers 404 with `noindex` (no 301: the registry has no successor of a group). An author yank of all versions stays Gone (S-6). The registry lists and `tln` do not change: a header that pins a retired release still resolves (Resolution R-C9, Registry R-YK5), and `tln audit` prints the reason. Effect today: `lukewilliamboswell/roc-graph-layout` gives 404; the version list of `lukewilliamboswell/roc-blueprint` loses `core-{v}/` 0.4.0 and 0.4.1. |
| Q739 | Slice 334: can the operator delete the D1 rows of a retired release, as the user prefers, when the log keeps its leaves? | Draft, not decided (docs/slices/333-hide-and-remove.md, Part B, Q334-1 to Q334-8). The leaf and the tiles stay (CLI R-LV10: a changed history is T4 for every client). A remove is an SQL procedure of the operator (as R-RE27): an operator yank at least 7 days old and no dependent are required; it saves a JSON backup, adds a `removals` row (new R-RE31: log_index, reason, time), and deletes the `releases`, `yanks` and `provenance` rows, and the artifact, fact and name rows that no other release or `deps` row uses (exception added to Registry R-RE6). A removed label is never indexed again: ingest, publish and the index job answer 410 `/errors/removed` (R-YK10), and the leaf statement (R-SG8 row 3) writes no leaf for it. A pinned header still builds: the closure gives the hash in `unknown`, the ingest gives 410, and `tln` reads the archive (R-AP28 case 3). The site drops the package at its next cron run. Undo: manual SQL from the backup. Recommended: yank and hide (Q738) first; remove only 48 and 53 (73 rows); 240 and 242 stay, because platforms 241 and 243 depend on their artifacts. |

## Test review answers (user, 2026-12-21)

The user approved the slice 333 red tests with these answers:

| # | Question | Answer |
|---|---|---|
| T1 | Write `"yanked_by": null` for a release that is not yanked? | No. Leave the member out when it is null, as for `kind`. |
| T2 | `Release.Row.yanked_by`: optional field or required? | Optional field `?: Str`. |
| T3 | D1 stores the yanker as 0 or 1 (R-IK7). Who maps it to text? | The code maps it (`author`, `operator`). The W2 case `reads/q738-yanked-by` checks the text. |
| T4 | Case labels C3c, C3d, C3e | Correct: they continue the C3 site cases of slice 314c3. |
| T5 | A group is one URL form: one retired form does not retire the other forms of the name | Yes. |
| T6 | The sitemap exclusion is checked only in e2e | Accepted: the sitemap follows from the package list. |
