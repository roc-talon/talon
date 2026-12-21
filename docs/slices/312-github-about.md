# Slice 312: description, tags and licence from GitHub

Design Q721, Registry 7.4 (R-MD1, R-MD4, R-MD5, R-MD7, R-MD8), R-AP84, R-RE28. Registry side: 312a. Website side: 312b. `package.toml` and icons are later slices.

## 1. Scope

| Part | In | Out |
| --- | --- | --- |
| 312a | Migration 0008, the pure read of the fields, the write in the reconcile, the delete of a withdrawn repository, the route `GET /v1/repos` | `package.toml`, icons, a change of a row in ingest, publish or webhook (the first row of a new repository: slice 336), `tln` |
| 312b | The catalogue reads `GET /v1/repos`; cards, package page and page description show the text and the tags; search ranks them (R-MD8) | Filter by tag, README |

## 2. Data flow

```mermaid
flowchart LR
  G["GET /repositories/{id}<br/>(the reconcile already sends it)"] -->|200, public| A["About.of_repo (pure)"]
  A --> B["pass batch: upsert repo_about"]
  W["404, private, internal"] -->|withdraw_stmts| D["delete repo_about"]
  B --> R["GET /v1/repos"] --> S["website cron: catalogue in KV"]
```

## 3. Rules

| # | Rule |
| --- | --- |
| G1 | Table `repo_about` (R-RE28): `repo` INTEGER PRIMARY KEY (the id of the lower-case name, as `repos`), `description` TEXT or NULL, `tags` TEXT NOT NULL (a JSON array), `license` TEXT or NULL, `time` INTEGER NOT NULL. `STRICT`. Migration `sql/0008_repo_about.sql`, which also sets every `repo_checks.repo_etag` to NULL one time (R-MD7). |
| G2 | `worker/lib/About.roc`, pure: `of_repo : Str -> Try(About, [BadRepo])` reads the body of the repository answer. A member that is missing, `null` or of another type makes only that field absent. `BadRepo` only when the body is not a JSON object. |
| G3 | `description`: control characters (R-YK6) become spaces, runs of spaces become one, the ends are trimmed. Empty: absent. More than 200 code points: the first 199 and `…`. Emoji and other letters stay. Never cut inside a code point. |
| G4 | `tags` from `topics`: lower case; only the form of 7.4; at most 30 bytes; the dropped words of 7.4; no duplicate; the first 8 that are left, in the order of GitHub. |
| G5 | `license` from `license.spdx_id`. `NOASSERTION`, `null` or empty: absent. |
| G6 | The reconcile writes the row for the name `F` of the answer (R-TP18) in the batch of its pass, after a 200 of a public repository. A 304 writes nothing. An equal row is not written again (no D1 write for no change; `time` is the time of the last change). A fault in G2 never fails the pass: the row stays as it is. |
| G7 | `withdraw_stmts` (R-PU33, R-PU24) also deletes the `repo_about` rows of the repository id. Reason: the text of a repository that is now private must go. |
| G8 | `GET /v1/repos`, optional `?after=<name>` (R-AP84): `{repos, more}`. Each item `{name, description, tags, license}`; `description` and `license` can be `null`. Only a `repos` row with state `active` and a `repo_about` row. Order: `name` in byte order. At most 1000 (first guess); `more` is true when there are more. `after` is compared in lower case. No rows: 200 with an empty list. `max-age=300`, ETag (R-AP24, R-AP54), HEAD and the method checks as the other `GET` routes. |
| G9 | The wire types and the JSON decode and encode are in `packages/records/About.roc`, so the website uses the same reader. An unknown member is ignored. |
| G10 | `GET /v1/releases` and `POST /v1/closure` do not change: `tln` reads them, and needs no texts. |

A new repository gets its texts with its first index (slice 336, Design Q740): the ingest and the index job add the `repo_about` row from the repository read that they make already, in the batch that adds the `repos` row, with `ON CONFLICT (repo) DO NOTHING`. Each later change comes from the reconcile only (G6). Reason: the first pass is due 1 h after the first index (R-PU26), and the website showed no text for that time. A first publish has no repository answer: its new `repo_checks` row is due at once (R-PU26), so the first pass, at most 5 min later (R-PU23), writes the texts.

## 4. Deploy order

The migration first (it only adds), then the Worker, then the website. The token needs `D1: Edit`. Each step needs the OK of the user.

**Re-scan after the deploy (the user's order, 2026-12-19).** The migration runs before the new Worker has traffic. A cron run of the old Worker in that gap stores a `repo_etag` again, and then each later read is a 304 and the texts never come. So when the new version has all traffic:

| Step | Do |
| --- | --- |
| 1 | `UPDATE repo_checks SET repo_etag = NULL, next_check_at = <now>` for the rows that are not `moved`. The list `etag` stays |
| 2 | Let the cron work through the rows. Watch the GitHub reserve (R-PU25) |
| 3 | Compare: each `active` repository has a `repo_about` row, and the texts are equal to GitHub for a sample. On 2026-12-19, 51 of 53 repositories had a description and 21 had topics |

## 5. Questions (stop until answered)

The test agent of 312a left out the part of a test that each question names.

| # | Question | Left out |
| --- | --- | --- |
| Q312-1 | G8 says "HEAD ... as the other `GET` routes". The other `/v1` read routes (`decide_get`) answer `HEAD` with 405 and `Allow: GET`. Only `/log/...` serves `HEAD`. Does `/v1/repos` answer `HEAD` with 405 (the test says so), or serve it? | Nothing: the test `RouteTest` pins 405 until you answer. |
| Q312-2 | G3: a text of 201 code points whose code point 199 is a space. The first 199 end with a space, then `…`. Is the space trimmed before `…`? | This input has no test. |
| Q312-3 | G4: a `topics` list with an item that is not text (`[1, "sql"]`). Is the whole field absent (G2: "another type"), or is only that item dropped (R-MD5: "a bad tag: that one tag")? | This input has no test. A `topics` that is not a list gives `[]` (tested). |
| Q312-4 | G2 and G6: `BadRepo` (the body is not a JSON object) cannot reach `of_repo` in the reconcile: the repository read already fails the row first (R-PU37 row 2, `Ingest.parse_repo`). So "the row stays as it is" has no W2 case. A member with the wrong type is not a fault: the field is absent, so the row is written with `NULL` (the old text is replaced). Is that the meaning? | W2 case `g2-wrong-types` pins "field absent, row written, pass is a pass". No W2 case for `BadRepo`. |
| Q312-5 | G6, R-TP18: a rename. The row of the new name gets the texts. The `repo_about` row of the old name (if it had one) stays, and the route does not show it (the old name is `moved`). Should the old row be deleted? | The case `g6-rename` has no `repo_about` row for the old name. |
| Q312-6 | G8: `?after=` with an empty value, or a value that is not a name (a space, too long). Is it the first page, or 400 `bad-request` (R-AP84 lists 400)? | No test sends an empty or bad `after`. Tested: a name, a name in capital letters, a text that is no name but has the form (`acme/ne`, `zzz`). |
| Q312-7 | G1: the text of `tags` in the table. The tests expect the compact JSON array, as `Json.to_str` writes it: `["sql","database"]`, `[]`. | Proposal, not a question for the rules: say if you want another form. |
| Q312-8 | G8: does the route use the Cache API as `GET /v1/toolchains` does (R-AP43, R-AP55), and how many D1 calls does a miss use? | The cases have no `expect/d1-calls`, so the code agent can choose. |

## 6. Answers (lead, 2026-12-19)

| # | Answer |
| --- | --- |
| Q312-1 | As the other `GET` routes: `HEAD` is 405 with `Allow: GET`. The word HEAD in G8 means only "the same as they do" |
| Q312-2 | No trim. A long text is exactly the first 199 code points of the cleaned text and `…` |
| Q312-3 | Only the item that is not text is dropped. The other topics stay |
| Q312-4 | Yes. A public 200 with a field of the wrong type is an absent field, and the row says so |
| Q312-5 | The row of the old name stays. It is not served (its state is `moved`), and G7 deletes it with the repository id |
| Q312-6 | `after` is only a value to compare: empty is the first page, and no text is a 400 of its own. The general checks of a query (R-AP56) stay |
| Q312-7 | Compact JSON, `["sql","database"]`, `[]` for none |
| Q312-8 | The Cache API as `GET /v1/toolchains`. A miss uses one D1 call |
