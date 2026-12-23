# 336 First ingest writes `repo_about` (Design Q740)

Phase: P2. Status: done (code green, 2026-12-21); live since 2026-12-22.

Source: a request from the session "Roc websocket package.toml metadata", 2026-12-21. That session reports a user decision (option A below). The user confirms it at the design review of this slice.

## Problem

Karakatiza666/roc-websocket and Karakatiza666/roc-basic-cli-websocket were indexed by `tln add` (anonymous ingest) at about 16:10 UTC on 2026-12-21. Their releases have no `package.toml`. `GET /v1/repos` has no row for them (`checked_at` null), so the site shows no description for up to 1 h: the first reconcile is due at the first index + 1 h (R-PU26, R-PU22). Slice 312 (the sentence after G10) says "a wait of one pass is no loss", but for a new repository the wait is the full interval.

## Reported decision (option A; option B "a new `repo_checks` row due at once" was not chosen)

| # | Rule |
| --- | --- |
| A1 | The ingest write batch (R-AP68 row 11) also writes `repo_about`, from the repository read of row 6 (`GET /repos/{owner}/{repo}`, after the public check R-PU31). The same pure read as the reconcile: `About.of_repo`, `About.homepage_of` (worker/lib/About.roc), the same columns as `ReconcileCron.about_stmts`. No new GitHub request, no new D1 call. |
| A2 | Only when D1 call 1 (row 4) found no `repos` row for the name (a first-time ingest; row 5 uses the same fact). |
| A3 | `INSERT INTO repo_about ... ON CONFLICT (repo) DO NOTHING`. Changes to an existing row stay reconcile-only (slice 312 G6). |
| A4 | No change for an indexed repository with no `repo_about` row: the reconcile covers it (`repo_etag` and `repo_about` are written in one batch; withdraw R-PU24 clears both; migration 0008 nulled every `repo_etag`). |
| A5 | A body that `About.of_repo` refuses: no statement; the ingest goes on (as G6). |


## Q740-1 (answered by the user, 2026-12-21)

"Publish and webhook ingests should get the same rule". Publish (R-AP8, OIDC) and the index queue job (webhook `Release`, R-PU13) also write `repo_about` on a first-time index. A1 to A5 apply to them. Section 1 shows that the publish has no repository answer, so the publish part is the question Q336-1 (TW17).

## Rules

R-AP68 (rows 4, 6, 11), R-AP75 (rows 9, 12, 15; Q336-1), R-PU13, R-PU26 (Q336-1), R-MD7, R-RE28, R-AP84, R-TP5. Design Q740. Slice 312 (G6, the sentence after G10). Slice 322 (H1, H2: `homepage`).

## 1. The three paths (code facts, worker/)

| Path | Repository read (the body) | "First-time" (no `repos` row for the name) | Write batch that gets the statement | Body and fact with no new call? |
| --- | --- | --- | --- | --- |
| Ingest (R-AP9, R-AP68) | `IngestRoutes.read_repo!` (IngestRoutes.roc:283): `GET Ingest.repo_url(target)` = `GET /repos/{owner}/{repo}` (row 6). The body is `text` at :285; the function keeps only `Ingest.parse_repo` and `Identity.full_name_of` of it, and drops the text. Called at :86 (`AddProvenance`) and :103 (`Index`). | D1 call 1 (:76) has `repo_sql` (:413) as its third statement; `old = old_row(first, 2, repo_id)` (:81) is `Err(None)` for no row. The second statement `owner_stmt` (:143, `has_repo`, row 5) gives the same fact. | `Index`: the identity statements (`identity!` :104) go to `flow.identity` (:111), and `index!` puts them in the batch at :257 (`writes_of(..) ++ flow.identity ++ extra ++ label read`, :259). `AddProvenance`: the batch at :94 (`[provenance] ++ identity ++ [label read]`). | Yes. The body is in hand at :285; `old` is in hand at :81. |
| Index queue job (webhook `Release`, R-PU13; also `Poll` via 2, R-PU21, and the package job of a fan-out, Q668) | `IndexQueue.read_repository!` (IndexQueue.roc:164): `GET /repositories/{repository_id}` (R-PU12, R-PU31). The body is `answer.body` at :140; `public_repo` (:144) parses it and drops it. Each package job of a fan-out reads it again (`run!` calls `release!`). | `index_label!` (:341): D1 call at :348 has `repo_sql`; `old = IngestRoutes.old_row(first, 1, repo_id)` (:354). The same fact gives `Added` at :382 (Q335). | `Index` branch: `identity` (:366) goes to `flow` (:373), then `IngestRoutes.index!` (the batch at IngestRoutes.roc:257 to :259). `AddProvenance` (:358) writes only the provenance row, no identity: no statement there. | Yes. The body must be passed from `release!` (:145) through `release_work!` (:185) to `index_label!` (:208, :218, :341). |
| Publish (R-AP8, R-AP75) | NONE. PublishRoutes.roc:19-20 and R-AP75 row 12: "There is no `GET /repos/{owner}/{repo}`: the visibility is the claim". The publish reads only the release (`GET .../releases/tags/{tag}`), the archive and `.roc-version`. No answer of these has `description`, `topics`, `license` or `homepage`. | D1 call 1 (PublishRoutes.roc:63) has `repo_sql`; `old = IngestRoutes.old_row(first, 1, repo_id)` (:69). | `Write`: :95; `Index`: `flow.identity = done.stmts` (:103), then `index!`. | NO body. A write needs a new GitHub request, or another source. Question Q336-1. |

The index queue shares the code of the ingest: `IngestRoutes.pre_read_sql`, `repo_sql`, `old_row`, `identity!`, `index!` and `writes_of` (IndexQueue.roc:345 to :373). The publish shares the same functions (PublishRoutes.roc:59 to :111). So one helper in `IngestRoutes` serves all 3 paths.

Other facts:

| # | Fact | Effect on the design |
| --- | --- | --- |
| F1 | `About.of_repo` refuses only a body that is not a JSON object. `Ingest.parse_repo` (lib/Ingest.roc:381) needs a JSON object with `id`, `owner.id` and `visibility`. The ingest refuses a body that `parse_repo` refuses (502, `read_repo!` :285 to :291), and the job fails (`public_repo` :176). | A5 is a guard only: no W2 case can reach it in the ingest or the job. W0 `AboutTest` covers the refusal. Suggested case (e) changes to "wrong types" (section 3). |
| F2 | `About.of_repo` of `{}` or of a body with `"description": null` is `Ok` with all fields absent. The reconcile then writes a row `(NULL, [], NULL, NULL)` (case reconcile/g2-wrong-types). | A first index of a repository with no description also writes a row with absent fields, and `GET /v1/repos` gives it (as after a reconcile pass). Same rule as G6. |
| F3 | `repo_about` has no foreign key (sql/0008_repo_about.sql). `AboutRoutes` gives only the rows of an `active` `repos` row (AboutRoutes.roc:56). | The statement can go anywhere in the batch. It goes after the identity statements (as `about_stmts` in the reconcile, "the `repos` row of `F` is there"). |
| F4 | `index!` finds the result of the `releases` statement by its place `release_at` (IngestRoutes.roc:258), counted in `writes_of` only. The label read is the last statement. | A statement appended to the identity list moves neither. No change in `index!`. |
| F5 | The name of the new row: the ingest and the job add the `repos` row of `repo_id` = `Reads.repo_id(sent.owner, sent.repo)` (the lower-case name of the URL, U), also when GitHub gives another name F (R-TP18, case identity/tp18-301-no-row: the old name gets an `active` row with the release). | The `repo_about` row is for `repo_id` (U), the name whose `repos` row the batch adds (A2 "for the name"). The reconcile writes F later. |
| F6 | `GET /repos/{owner}/{repo}` (ingest) and `GET /repositories/{id}` (job, reconcile) give the same repository object (R-MD7). | The same pure read for all. |

## 2. Design

### 2.1 The rule (all paths that have the body)

| # | Rule |
| --- | --- |
| B1 | The write batch that has the identity statements of a name with no `repos` row (D1 call 1 found none: `old = Err(None)`) also has one `repo_about` statement for that name (`repo_id`), after the identity statements. |
| B2 | The statement: `INSERT INTO repo_about (repo, description, tags, license, homepage, time) VALUES (?1, ?2, ?3, ?4, ?5, ?6) ON CONFLICT (repo) DO NOTHING`, with the values of `ReconcileCron.about_stmts`: `About.of_repo(body)` fields, `Json.to_str(tags)`, `About.homepage_of(body)`, and `time` = the clock of the request (`now`, R-RE26: the time of the last change). |
| B3 | `About.of_repo` refuses the body: no statement, the index goes on (A5). |
| B4 | A row that exists (a race with another request, or an older row) stays: `DO NOTHING`. Only the reconcile changes a row (G6). |
| B5 | No new GitHub request, no new D1 call, no new D1 row field. `d1-calls` and `github.log` of every case stay the same. |
| B6 | A batch that fails (409 `label-conflict`, `id-collision`, a fault) writes no `repo_about` row: D1 rolls back the batch. A refusal before the batch (422 private, 403 `repository-changed`, 502) writes nothing. |
| B7 | Paths: the ingest (`Index` and `AddProvenance`, R-AP68 rows 7 and 11) and the index queue job (`Index`; `Release`, `Poll` and the package job). The job `AddProvenance` has no identity statements, so no statement. The publish: Q336-1. |
| B8 | `repo_ratings` (stars, R-MD9) is not written by B1: Q336-2. |

### 2.2 Design text (old and new)

Slice 312 (docs/slices/312-github-about.md):

| Where | Old | New |
| --- | --- | --- |
| Line 9, 312a "Out" | `` `package.toml`, icons, a write in ingest, publish or webhook, `tln` `` | `` `package.toml`, icons, a change of a row in ingest, publish or webhook (the first row of a new repository: slice 336), `tln` `` |
| Line 37 (after G10) | A new repository gets its texts with its first reconcile pass, not with the ingest. The read of the ingest has them too, but the ingest batch is guarded by label rules, and a wait of one pass is no loss. | A new repository gets its texts with its first index (slice 336, Design Q740): the ingest and the index job add the `repo_about` row from the repository read that they make already, in the batch that adds the `repos` row, with `ON CONFLICT (repo) DO NOTHING`. Each later change comes from the reconcile only (G6). Reason: the first pass is due 1 h after the first index (R-PU26), and the website showed no text for that time. `<Q336-1: the publish sentence>` |

DESIGN-REGISTRY.md:

| Rule | Old | New |
| --- | --- | --- |
| R-AP68 row 4 (end of the "Check" cell) | ... From slice 112b, also the statement of the item "Owner count". | ... From slice 112b, also the statement of the item "Owner count". The same call reads the `repos` row of the name (row 6 compares the ids, row 11 uses the fact that there is none). |
| R-AP68 row 11 ("Check" cell) | D1 call 2, the write batch (R-SG8, R-IK3, R-PU15, R-PU26, R-TP5), last the read of row 4 | D1 call 2, the write batch (R-SG8, R-IK3, R-PU15, R-PU26, R-TP5), last the read of row 4. When call 1 found no `repos` row for the name, the batch also adds the `repo_about` row of the name from the answer of row 6 (R-MD7, R-RE28, Design Q740). |
| R-AP68, new "details" row | (none) | `\| First index of a name (Design Q740) \| The batch that adds the `repos` row of the name (R-TP5) also adds its `repo_about` row (R-RE28): the fields of `About.of_repo` and `About.homepage_of` of the answer of row 6, `time` now, `ON CONFLICT (repo) DO NOTHING`. An answer that the read refuses adds no row. No more GitHub request and no more D1 call. A failed batch adds nothing. Reason: the first reconcile pass is 1 h later (R-PU26), and `GET /v1/repos` (R-AP84) gives no item before it. \|` |
| R-MD7 (sentence) | Only the reconcile writes the GitHub fields (`repo_about`, R-RE28), so a new repository gets them with its first pass. | The batch that adds the `repos` row of a name (R-TP5: R-AP68 row 11, R-PU13) also adds its `repo_about` row from the same answer, with `ON CONFLICT (repo) DO NOTHING` (Design Q740). An answer that the read refuses adds no row, and the index goes on. `<Q336-1: the publish sentence>` Only the reconcile changes a row, so a later change on GitHub comes with the next pass. |
| R-RE28 (end) | ... A row changes when GitHub has another text, and the withdraw of the repository deletes it. Slice 312a. | ... The first index of a name adds the row (R-MD7, Design Q740). After that a row changes only when the reconcile sees another text, and the withdraw of the repository deletes it. Slices 312a, 336. |
| R-PU13 (after the first sentence) | (none) | When the job adds the `repos` row of the name (no row before, R-PU26), its write batch also adds the `repo_about` row from the answer of `GET /repositories/{repository_id}` (R-PU12, R-MD7, Design Q740). |
| R-AP75 row 12, row 15; R-PU26 | (no change for Q336-1 option P-A) | Option P-B: R-PU26 "with `next_check_at` = now plus the interval" becomes "with `next_check_at` = now plus the interval; for a publish (R-AP8), now (Design Q740: a publish has no repository answer, so the first pass, at most 5 min later (R-PU23), writes the texts)". R-AP75 row 15 adds "(R-PU26: the new `repo_checks` row is due at once)". Option P-C: R-AP75 row 12 "There is no `GET /repos/{owner}/{repo}`" becomes "Only for a name with no `repos` row (row 9): `GET /repos/{owner}/{repo}` for the texts (R-MD7). Any fault: no row, no change of the answer." Its "D1 calls" cell stays 1. |

Code comments to correct in the code step (not design text): `worker/lib/About.roc:3-4` ("The effects are in the reconcile"), the header of `IngestRoutes.roc` (step 6), the header of `IndexQueue.roc`. `sql/0008_repo_about.sql:3` says "Only the reconcile writes it": an applied migration; do not edit it (the design text is the source).

### 2.3 Q740 row for DESIGN.md (draft, for the close step)

`| Q740 | Slice 336: a repository that an ingest indexes first has no `repo_about` row until the first reconcile pass, 1 h later (R-PU26), so the website shows no description. Can the first index write it? | Decided by the user, 2026-12-21: option A (docs/slices/336-ingest-repo-about.md, A1 to A5). The write batch that adds the `repos` row of a name also adds its `repo_about` row from the repository answer that the path read already (`About.of_repo`, `About.homepage_of`), `INSERT ... ON CONFLICT (repo) DO NOTHING`, no new GitHub request and no new D1 call; a refused body adds no row. The ingest (R-AP68 row 11) and the index job (R-PU13) (Q740-1: "Publish and webhook ingests should get the same rule"). The publish has no repository answer: <Q336-1>. Only the reconcile changes a row (R-MD7, R-RE28). Option B (a `repo_checks` row due at once for every path) was not chosen. |`

## 3. Tests

### W0

No new W0 case: B1 to B3 add no new pure decision. `About.of_repo` and `About.homepage_of` have their W0 cases (`worker/tests/unit/AboutTest.roc`); the first-time fact is `old == Err(None)`, which the identity cases test. The helper returns `Sql.Stmt` (platform type), so it is tested in W2.

### W2, new cases

Fixtures to reuse: the repository bodies of `reconcile/g6-write-200/github/api.github.com/repositories/500` (description, topics, licence), `reconcile/a322-homepage-write` (homepage), `reconcile/g2-wrong-types` (wrong types); the ingest frame of `ingest/a320d-ingest-old-hash-gets-row` (the repository answer is `github/api.github.com/repos/acme/joy/%2F`); the job frame of `webhook/pu13-index-new`; `GET /v1/repos` as in `about/g8-*`. Seeds are `{"sql":[...]}` lines of `requests.jsonl`.

| # | Case dir | From | Checks | Rules |
| --- | --- | --- | --- | --- |
| 1 | `ingest/r336-ingest-first-writes-about` | (a) | First ingest of a new repository whose answer has description, topics, licence and homepage: 201; `repo_about` has the row (cleaned texts, tags, `time` = the clock of the request); then `GET /v1/repos` gives the item. `d1-calls` 2 for the ingest, `github.log` has no new request. | R-AP68, R-MD7, R-RE28, R-AP84 |
| 2 | `ingest/r336-ingest-indexed-no-write` | (b), A4 | Seed: `repos` row of the name and a `repo_about` row "old text"; a second repository with a `repos` row and NO `repo_about` row. An ingest of a new release of each (answers with "new text"): 201 each; the first row stays "old text" (same `time`); the second repository still has no row. | R-AP68, R-MD7, R-RE28 |
| 3 | `ingest/r336-ingest-same-label-no-write` | (c) | First ingest (row written), then `{"sql":["DELETE FROM repo_about"]}`, then the same URL again: 200 at row 4, no GitHub read, no row. | R-AP68, R-MD7 |
| 4 | `ingest/r336-ingest-private-no-write` | (d) | The repository answer is private: 422 `not-a-candidate`; no `repos` row, no `repo_about` row. | R-AP68, R-PU31, R-PU32 |
| 5 | `ingest/r336-ingest-wrong-types` | (e), F1 | The answer has `description` 5, `topics` "sql", `license` "MIT" (body of `reconcile/g2-wrong-types`): 201 and the row `(NULL, [], NULL, NULL)`. (A body that `About.of_repo` refuses cannot pass `Ingest.parse_repo`: F1.) | R-AP68, R-MD7, R-RE28 |
| 6 | `ingest/r336-ingest-row-exists-kept` | (f) | Seed: a `repo_about` row "reconcile text" for the name and no `repos` row (as after a race). First ingest: 201, the `repos` row is added, the `repo_about` row stays as it was (`DO NOTHING`). | R-AP68, R-RE28 |
| 7 | `ingest/r336-ingest-old-name` | F5 | The URL has an old name, GitHub answers with another `full_name` (frame of `identity/tp18-301-no-row`, with no row of either name): the row is for the name of the URL, the name whose `repos` row the batch adds. | R-AP68, R-TP18, R-RE28 |
| 8 | `webhook/r336-job-first-writes-about` | Q740-1 | Job `Release` of a new repository (frame `pu13-index-new`, answer of `GET /repositories/500` with texts): acked; the row is written; `GET /v1/repos` gives it. `github.log` has no new request. | R-PU13, R-MD7, R-RE28, R-AP84 |
| 9 | `webhook/r336-job-indexed-no-write` | Q740-1, A4 | Seed: the `repos` row, no `repo_about` row. Job of a new release: indexed, no row. | R-PU13, R-MD7 |
| 10 | `webhook/r336-job-fanout-one-row` | Q740-1, B4 | Frame `r273b-fanout`: a release with 2 packages of a new repository, 2 package jobs. The first adds the `repos` and `repo_about` rows, the second finds the `repos` row and writes no `repo_about` statement: one row. | R-PU13, R-MD7 |
| 11 | publish: see Q336-1 | Q740-1 | P-B: `publish/r336-publish-first-due-now`: a first publish: the new `repo_checks` row has `next_check_at` = the clock of the request, no `repo_about` row; then the reconcile cron (clock + 5 min) writes the row, and `GET /v1/repos` gives it. `publish/r336-publish-indexed-keeps-due`: a publish of an indexed name does not change `next_check_at`. P-C: `publish/r336-publish-first-reads-repo` (one more GitHub read, the row), `publish/r336-publish-repo-read-fault` (the read gives 500: 201, no row), `publish/r336-publish-indexed-no-read` (a name with a row: no repository read). | R-AP75, R-PU26 or R-MD7 |

### W2, existing expected files that change (TW21)

| Case | Now | After |
| --- | --- | --- |
| `ingest/a320-ingest-two-packages`, `a320-ingest-meta-order`, `a320-ingest-field-faults`, `a320-ingest-file-faults`, `a320d-ingest-dotted-key-3000`, `a320d-ingest-old-hash-gets-row`, `a320d-ingest-same-url-again-no-row`, `a320d-ingest-both-letter-cases`, `a320d-ingest-second-label-keeps-row`; `webhook/a320d-job-writes-row`, `webhook/a320d-poll-job-writes-row` (no `repos` seed, so the poll job is a first index too) | `@ SELECT count(*) FROM repo_about` gives `0` (slice 320: `package.toml` text never goes to `repo_about`). | Proposal: keep the meaning of slice 320 with a query that shows the GitHub values: `@ SELECT n.value, a.description, a.tags, a.license, a.homepage FROM repo_about a JOIN names n ON n.id = a.repo ORDER BY n.value`. Each repository of the case that is indexed first gets one row with the values of its GitHub answer (mostly `\N [] \N \N`), never the `package.toml` text. The test agent reads each file. |
| `ingest/ik3-id-collision` | no `repo_about` line | Add `@ SELECT count(*) FROM repo_about` = `0` (B6: the failed batch adds no row). |
| `publish/a320d-publish-writes-row` | count 0 | P-A, P-B: no change. P-C: one row. |
| `publish/pu1-publish-package`, `publish/tp9-claim-ids`, `publish/pu16-after-ingest` | `repo_checks.next_check_at` = now + 1 h for a first publish | P-B only: = now for a first publish (pu16: the ingest was first, so no change). |

No `d1-calls` file and no `github.log` file changes (B5), except P-C publish cases.

## 4. Code outline (for the code agent; about 40 lines)

| File:line | Change |
| --- | --- |
| IngestRoutes.roc, near `identity!` (:445) | New `first_about : Try(Identity.Row, [None]), I64, Str, U64 -> List(Sql.Stmt)` (old row, `repo_id`, body, now): `Ok(_)` gives `[]`; `Err(None)` gives `[]` when `About.of_repo(body)` is `Err(BadRepo)`, else the one statement of B2. Import `lib.About`. Optional: one shared values helper for B2 and `ReconcileCron.about_stmts` (ReconcileCron imports IngestRoutes, never the other way). |
| IngestRoutes.roc:283 `read_repo!` | Also return the body: `{ repo, full_name, body }`, or `{ found : { repo, full_name }, body }`. `identity!` keeps its type `{ repo, full_name }` (closed record), so the callers pass `{ repo: g.repo, full_name: g.full_name }`. |
| IngestRoutes.roc:88-92 (`AddProvenance`) and :104-108 (`Index`) | `identity = done.stmts.concat(first_about(old, repo_id, body, now))`. |
| IndexQueue.roc:140-145, :185, :208, :218, :341 | Pass `answer.body` (a `Str` argument) from `release!` through `release_work!` to `index_label!`. |
| IndexQueue.roc:366-372 (`Index`) | `identity = done.stmts.concat(IngestRoutes.first_about(old, repo_id, body, now))`. |
| PublishRoutes.roc | Q336-1. P-A: none. P-B: the `checks` statement of `IngestRoutes.new_name_stmts` (:499) gets its `next_check_at` from the caller (now for the publish, now + interval else): one new field of `IdentityInput` (not a D1 row) or a parameter of `identity!`. P-C: a `GET Ingest.repo_url(target)` only when `old` is `Err(None)`, before D1 call 2, any fault is `[]`, then `first_about`. |

D1 row records (build time doubles per field, max 10): no row record changes. `RepoSqlRow` (6 fields), `OwnerSqlRow` (2), `Ingest.LabelRow` and the label read stay as they are. The new values are statement parameters, not a decoded row. The new record fields (`body` in the result of `read_repo!`, the `Str` argument in IndexQueue, P-B's due time) are not D1 rows.

## 5. Deploy

| Item | Value |
| --- | --- |
| Migration | None. `repo_about` has every column since 0008 and 0011 (homepage). No foreign key. |
| Backfill | None. A repository that is indexed with no `repo_about` row gets it from its next reconcile pass (A4). |
| Order | Worker deploy only. The website reads `GET /v1/repos` as before (the item can come earlier; `max-age=300` stays). |
| Effect on the reported repositories | None now: roc-websocket and roc-basic-cli-websocket had their first pass 1 h after 16:10 UTC. |

## User answers (2026-12-21)

Q336-1: P-B (a first publish makes its new `repo_checks` row due at once). Q336-2: No (no `repo_ratings` write on the first index). Apply the P-B text of section 2 and the P-B tests of section 3 row 11; ignore P-A and P-C.

## Questions for the user

| # | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q336-1 | The publish has no repository answer (R-AP75 row 12: the visibility is the claim). A1 ("from the repository read, no new GitHub request") cannot apply. What does a first publish do? | P-A: nothing; the publish waits for the first pass (1 h), as today. P-B: the new `repo_checks` row of a first publish is due at once (`next_check_at` = now); the reconcile cron (every 5 min, R-PU23) then reads `GET /repositories/{id}` and writes the row with the normal G6 write (and the stars). No new request in the publish (the same pass only comes earlier), no new D1 call, one value changes. P-C: a first publish (no `repos` row) makes one more `GET /repos/{owner}/{repo}`, best effort (a fault adds no row and does not change the answer), then B1 to B4. | P-B. It keeps the publish path free of a new GitHub read and failure path (R-AP75 row 12), it reuses the reconcile write, and the wait is at most about 5 min. P-C gives the row at once, but it is a new GitHub request in the request path, against A1. |
| Q336-2 | B1 writes `repo_about` only. The same body has `stargazers_count` (R-MD9 row 2). Does the first index also add the `repo_ratings` row (`ON CONFLICT (repo, provider) DO NOTHING`)? | Yes: one more statement, same rule. No: the stars come with the first pass. | No: the decision names `repo_about` only, and the website shows no star text for an empty `ratings` (`Words.rating_text`), so nothing looks wrong for the hour. With P-B the publish gets the stars at the pass anyway. |

## Disputes (from the code agent)

| # | Case | Problem | Proposed fix (test agent) |
| --- | --- | --- | --- |
| D1 | `publish/r336-publish-first-due-now` | The answer of `GET /repositories/5001` has `"topics":["roc"]`. G4 drops the tag `roc` (`About.dropped`, `About.good_tag`), so the reconcile writes `tags` `[]`, not `["roc"]`. The code of the reconcile write did not change in this slice. | Use another topic (for example `json`) in the fixture, or expect `[]` in `db.tsv` and in response 4. |
| D2 | `publish/r336-publish-first-due-now` | Request 2 (`GET /v1/repos`) puts its answer `{"repos":[],"more":false}` in the Cache API (`max-age=300`). The Miniflare cache uses the wall clock, not the `now` of the case, so request 4 is a cache hit and gives the empty list again. The D1 row is there (the `db.tsv` row has the right `time`). | Send request 4 with `"headers":{"cache-control":"no-cache"}` (R-AP43 bypass, `Reads.bypass_cache`), or remove request 2. |
| D3 | `logafter/pu1-publish-step`, `logafter/sg7-after-fault-repair` | Both are a first publish of `acme/roc-json` and expect `repo_checks.next_check_at` = 1767229230000 (now + 1 h). P-B makes it now (1767225630000), as `publish/pu1-publish-package` now expects. Section 3 (TW21) does not list these 2 cases. | Change the `repo_checks` line of `expect/db.tsv` of both to `1767225630000`. |

## Verify results

Code agent, 2026-12-21. Files: `worker/IngestRoutes.roc` (`first_about`, `about_stmts_with`, `read_repo!` returns the body, `identity!` gets `due`), `worker/IndexQueue.roc` (the body goes from `release!` to `index_label!`), `worker/PublishRoutes.roc` (`due` = now), `worker/ReconcileCron.roc` (`about_stmts` uses `about_stmts_with`), `worker/lib/About.roc` (comment). No new D1 call, no new GitHub request, no new D1 row field.

| Step | Result |
| --- | --- |
| check, fmt | pass |
| w0 | 1626 + 392 + 392 pass |
| w1 | 87 pass |
| wbuild | pass (74 s) |
| w2 | 515 pass, 3 fail: the cases of D1 to D3 only |

Revert checks (each a full w2 run, then the file restored):

| # | Mutant | Cases that fail (other than D1 to D3) |
| --- | --- | --- |
| 1 | `repo_about` on every index (no first-time gate) | `ingest/r336-ingest-indexed-no-write`, `webhook/r336-job-indexed-no-write` |
| 2 | `DO UPDATE` (overwrite) in place of `DO NOTHING` | `ingest/r336-ingest-row-exists-kept` |
| 3 | publish `next_check_at` = now + interval | `publish/pu1-publish-package`, `publish/tp9-claim-ids`, `publish/r336-publish-first-due-now` (and D3 cases then pass) |
| 4 | no statement in the index queue path | `webhook/a320d-job-writes-row`, `webhook/a320d-poll-job-writes-row`, `webhook/r336-job-fanout-one-row`, `webhook/r336-job-first-writes-about` |
