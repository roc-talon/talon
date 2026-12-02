# 268 Release rows: one compiler tag becomes `toolchains` rows (registry Worker)

Phase: P2. Status: tests red, waiting for the review, 2026-12-02 (second pass after Design Q670). No product code (TW18): stubs only (section 5).
Design: Q670 (the answers to the questions of this file), Q647, Q649, Q651 (A) (B) (C), Q657, Q660 (3), Q663 (3); slice 267 sections 2, 5, 7, 8 (D-LEAF, D-ASSET, D-DONE, D-STOP). CLI side: slice 269d, the answers RQ16, RQ18, RQ23, RQ24 (`269a-release-lines-and-ids.md` section 14).
Rules: R-AP5, R-AP6, R-AP47, R-AP57, R-AP80, R-AP49, R-SG3, R-SG8, R-RE4, R-IK9, R-MX16, R-PU8, R-PU9, R-PU10, R-CV2.
Partner slice: 271 (`271-release-cron.md`): the cron, the switches, and the move of the other routes to `Id.compiler_id`.

## 1. Goal

tln 0.0.2 (slice 269d) reads release rows from `GET /v1/toolchains`. This slice makes the steps that turn one tag into rows (R-AP57) work for a release of `roc-lang/roc` and apply D-DONE to both lines. The PUT route and the cron of slice 271 use the same steps.

Split with 271. Q663 (3) names slice 271 for "the PUT of release tags" and "a twin row is not a missing target of its plain tag". At that time 268 and 271 were one plan. This scope puts both in 268, because the cron of 271 calls the same steps. Design Q670 accepts this (it changes Q663 (3)).

```mermaid
flowchart LR
    S1["1 id (R-IK9)<br/>+ release switch (Q268-1)"] --> S2["2 D1 rows of the id"]
    S2 -->|"no row"| S3["3 GitHub: roc-lang/roc or roc-lang/nightlies"]
    S2 -->|"rows, a target missing,<br/>under 7 days (D-DONE)"| S3
    S2 -->|"rows, else"| A200["200 rows, no GitHub"]
    S3 --> S4["4 draft / prerelease: 422"]
    S4 --> S6["6 assets: R-CV2 or D-ASSET"]
    S6 --> AGE["new: age >= 120 min (D-DONE)"]
    AGE --> S7["7 batch: only targets with no row"]
```

## 2. Rules (what the design fixes)

| # | Behaviour | Source | Today |
| --- | --- | --- | --- |
| B1 | Step 1: `0.1.0` (code 1) and `0.1.0-safe` (code 3) have an id, so the next action is the D1 read | R-IK9, Q663 (3) | 422 (the guard of slice 278) |
| B2 | Step 3: a release tag is read from `GET https://api.github.com/repos/roc-lang/roc/releases/tags/<tag>` | Q647, D-LEAF | `roc-lang/nightlies` |
| B3 | The leaf of a release row: group `roc-lang/roc:<target>`, version the tag, hash `sha256:<hex>`. A twin keeps `roc-lang/nightlies:<target>` | R-SG3, Q660 (3), Q267-T5 | always `roc-lang/nightlies` |
| B4 | D-ASSET: the asset of a release target is exactly `roc-<target>-<tag>.tar.gz`, `.zip` for Windows. Equality, not a prefix. Source and wasm are not compilers. The other checks of step 6 (digest, size, safe name, exactly one) stay | Q651 (A), R-AP57 step 6 | the `roc_nightly-` prefix only: no asset of 0.1.0 matches |
| B5 | D-DONE age: a tag is listed only when it was published at least 120 minutes ago, for both lines, else 422 and nothing is written | Q651 (B), slice 267 section 7 | no age check |
| B6 | D-DONE added rows: for 7 days after `published_at`, a later read adds the rows of the targets that have no row. A row never changes | slice 267 section 7, R-PU9, R-PU10 | a tag with rows is never read again |
| B7 | A twin row is not a row of its plain tag (it has another id, so `WHERE nightly = <plain id>` never reads it): it never fills a missing target of the plain tag | Q663 (3), slice 267 section 8 | holds by the id; tested |
| B8 | The wire of a release row is the row of R-AP80 (no new member), in the log index order of R-AP5 with the nightlies | R-AP5, R-AP80, Q670 (Q268-6 (b)) | holds (guard) |
| B9 | Yank (Y2): each page of `GET /v1/toolchains` has a top member `yanked`, a list of tags, never `null`; the D1 table of migration 0007 holds the yanked compilers; an operator runbook adds and removes a tag; `records` has the client form | Q670 (Q268-7) | no member |
| B10 | A row added in the 7 days keeps the stored `published_at` | Q670 (Q268-5 (a)), R-MX16 | not tested before |
| B11 | No release twin (code 3) is listed until roc publishes one: `start_put` refuses code 3 also with the switch on | Q670 (Q268-2 (a)) | |

## 3. Decisions and proposals in the tests

The questions of the first pass are answered by Design Q670 (section 7). What is still a proposal of the test agent (TW24 or a detail that Q670 does not give) is marked "proposal".

| Item | Rule in the tests | Tests |
| --- | --- | --- |
| Q268-1 (a) release switch at PUT | `Toolchains.start_put(tag, releases)`: with the release switch off, a code 1 or code 3 tag gets the answer of today (422 `the tag <tag> is not a nightly tag`), no D1 call, no GitHub call. The setting is `RELEASE_LISTING` = `on` (Q271-1 (a)) | `ReleaseRowsTest.roc:49` to `:61`, W2 `rl-put-release-off` |
| Q268-2 (a) release twins | `start_put` of a code 3 tag is `Refuse(not_nightly(tag))` also with the switch on (the text of today: proposal) | `ReleaseRowsTest.roc:61` |
| Q268-3 (a) place of the age check | After step 6 (assets), so a draft, a prerelease, or a release with no asset keeps its answer of today (`pu-not-candidates` does not change) | `rl-young` |
| Boundary of the age (proposal) | "at least 120 minutes": `now - published_at >= 7,200,000` is old enough; a clock before `published_at` is too young | `ReleaseRowsTest.roc:164` to `:173`, `rl-young` requests 1, 2, 4 |
| The 7 days (proposal) | `now` in `[published_at, published_at + 7 days)`. A clock before `published_at` is not in the 7 days (no read). "Missing target": a target of `host_targets` (6 targets) with no row. So a tag with 5 targets (each nightly of today, 0.1.0) is read again by each PUT for 7 days | `ReleaseRowsTest.roc:189` to `:209` |
| Q268-4 (a) a failed re-read | 200 with the rows that the tag has. Nothing is written | `rl-missing-targets` request 3 |
| Q268-5 (a) | An added row has the `published_at` of the rows of the tag, not the new value of GitHub | `rl-missing-targets` request 2 (GitHub shows 13:00, the row keeps 12:00); `ReleaseRowsTest.roc:239` (guard of `writes_of`) |
| Q268-6 (b) | No Worker change: tln reads the leaf time from the log | none in the Worker |
| Q268-7 Y2 yank | `{"toolchains":[..],"more":<bool>,"yanked":[..]}` on each page, also a page with no rows. Proposals: `yanked` after `more`; the tags sorted in the byte order of the text, each once; the table `compiler_yanks (nightly INTEGER PRIMARY KEY, tag TEXT NOT NULL, reason TEXT NOT NULL, at INTEGER NOT NULL) STRICT` (the reason is for the runbook, not on the wire); one D1 call for a page (the yank read in the same batch). `records`: `Toolchain.encode_yank_page`, `decode_yank_page`; a page with no member decodes to `yanked: Err(Missing)` (an older Worker: the client keeps its kept set); `null` or an item that is not text is `BadJson` | `YankPageTest.roc` (records), `ReleaseRowsTest.roc:226` to `:232`, W1 `schema/s8-compiler-yanks`, W2 `yk-yanked-page`, and the changed `get-query`, `get-etag-304` |
| Q268-8 (a) | `windows_arm64` of a release is `.zip` | `ReleaseRowsTest.roc:151` |
| Text (TW24, proposal) | 422 `not-a-candidate`, `the release <tag> was published less than 120 minutes ago` (the word "release" as in the texts of today, also for a nightly) | `ReleaseRowsTest.roc:176`, `rl-young` |
| D1 calls (proposal) | A new tag: 2 (as today). A too-young tag: 1. A re-read that adds rows: 2. A failed re-read: 1. A re-read that adds nothing: not checked (`-`). A page with the yank set: 1 | `expect/d1-calls` |

## 4. Tests

Runs: `roc test worker/tests/unit/w0.roc` (worker compiler, capped); `roc test packages/records/tests/w0.roc` (both pins); `node sql/tests/run.mjs s8-compiler-yanks` (W1); `W2_DIR=<build> node worker/tests/run.mjs rl- yk-yanked get-query get-etag` (W2). The W2 fixtures are made by `research/slice-268-271/gen.py` (run from the repo root).

| Test | File | Rules | State | Why it fails now |
| --- | --- | --- | --- | --- |
| `start_compiler` of `0.1.0` and `0.1.0-safe` is `ReadRows(id)` | `ReleaseRowsTest.roc:38, 40` | R-AP57 step 1, R-IK9, Q663 (3) | RED | `nightly_compiler_id` refuses codes 1 and 3 |
| `0.1.0-rc1`, `v0.1.0`, `4096.0.0`, `0.1` are 422 | `ReleaseRowsTest.roc:43` | R-IK9, Q650 D3 | GUARD | passes |
| `start_put`: switch off refuses codes 1 and 3; nightlies and twins pass; switch on passes code 1, refuses code 3 | `ReleaseRowsTest.roc:49` to `:61` | Q268-1 (a), Q268-2 (a) | RED | stub `crash "todo"` |
| `release_url` of a release: `roc-lang/roc` | `ReleaseRowsTest.roc:66, 68` | R-PU8, Q647, D-LEAF | RED | gives `roc-lang/nightlies` |
| `release_url` of a nightly twin | `ReleaseRowsTest.roc:71` | R-PU8 | GUARD | passes |
| `leaf_of` of a release: `roc-lang/roc:<target>` | `ReleaseRowsTest.roc:76, 78` | R-SG3, R-SG8 | RED | gives `roc-lang/nightlies` |
| `leaf_of` of a release twin and a nightly: `roc-lang/nightlies` | `ReleaseRowsTest.roc:81, 83` | R-SG3, Q267-T5 | GUARD | passes |
| `candidates` of the 10 real assets of 0.1.0: the 5 compilers in target order | `ReleaseRowsTest.roc:106` | D-ASSET, R-AP57 step 6 | RED | `no_candidate` (prefix `roc_nightly-`) |
| 10 near names are not assets; beside the exact name they are not a second asset | `ReleaseRowsTest.roc:132, 135` | D-ASSET | RED | the prefix rule takes the decoy `roc_nightly-linux_x86_64-0.1.0.tar.gz` (`:132`) and does not take the exact name (`:135`) |
| Missing digest, size 0: that target only is dropped | `ReleaseRowsTest.roc:141` | R-AP57 step 6, R-AP80 | RED | `no_candidate` |
| `windows_arm64` of a release is `.zip` | `ReleaseRowsTest.roc:151` | Q268-8 (a) | RED | `no_candidate` |
| A prerelease is 422 `not_final`; a nightly never takes a `roc-<target>-` asset | `ReleaseRowsTest.roc:157, 160` | R-AP57 step 4, R-CV2 | GUARD | passes |
| `old_enough`: 120 min yes, 1 ms less no, same time no, clock before no, 30 days yes | `ReleaseRowsTest.roc:164` to `:173` | D-DONE (Q651 (B)) | RED | stub |
| `too_young` text and status 422 | `ReleaseRowsTest.roc:176, 178` | D-DONE, TW24 | RED | stub |
| `after_rows_at`: no row, 5 of 6 targets on day 1 and at 7 days - 1 ms (`AddMissing`), at 7 days (`Answer`), 6 targets (`Answer`), clock before publish (`Answer`), the nightly line, another tag text (422) | `ReleaseRowsTest.roc:189` to `:209` | D-DONE, R-AP57 step 2, R-IK4 | RED | stub |
| `missing_only`: only targets with no row; a changed digest is dropped | `ReleaseRowsTest.roc:214` to `:221` | R-PU9, R-PU10 | RED | stub |
| `page_body_yanked`: `[]` with none; sorted, each once; rows, then `more`, then `yanked` | `ReleaseRowsTest.roc:226, 229, 232` | Q670 Y2, R-AP5 | RED | stub |
| `writes_of` keeps the `published_at` it gets | `ReleaseRowsTest.roc:239` | Q268-5 (a) | GUARD | passes (the W2 case is the red test) |
| `encode_yank_page` (empty, with rows and tags); `decode_yank_page` (set, empty set, no member is `Err(Missing)`, unknown member ignored, `null` and bad items are `BadJson`); round trip | `packages/records/tests/YankPageTest.roc:16` to `:44` | Q670 Y2, R-AP51, R-AP44 | RED (8 of 8, both pins) | stubs |
| W1 `schema/s8-compiler-yanks`: yanks of codes 1, 3, 0 (64-bit ids kept), one row for each id, STRICT, NOT NULL, unyank by DELETE | `sql/tests/cases/schema/s8-compiler-yanks/` | Q670 Y2, R-IK2, R-IK8 | RED (sqlite and d1) | `no such table: compiler_yanks` (no `sql/0007`). Checked with a reference table (`research/slice-268-271/0007_compiler_yanks.ref.sql`): passes on both backends |
| W2 `toolchains/rl-put-release`: switch on; PUT `0.1.0` 3 h after its publish: one read of `roc-lang/roc`, 201, 5 rows of id 576460769483293183, 5 leaves `roc-lang/roc:<target>`; PUT again: GitHub read again (7 days, `windows_arm64` missing), 200, nothing new; `GET ?target=linux_x86_64`: the R-AP80 row | `worker/tests/cases/toolchains/rl-put-release/` | R-AP6, R-AP57, R-SG3, R-SG8, R-IK9, R-AP80, D-ASSET, D-DONE | RED | 422 `the tag 0.1.0 is not a nightly tag` |
| W2 `toolchains/rl-put-release-off`: no switch: `0.1.0` and `0.1.0-safe` are 422 with the text of today, 0 D1 calls | `.../rl-put-release-off/` | Q268-1 (a) | GUARD | passes now; must still pass |
| W2 `toolchains/rl-young`: nightly 119 min 59 s: 422; nightly 120 min: 201; release 60 min: 422; the first nightly 1 s later: 201 with log index 2 | `.../rl-young/` | D-DONE, R-AP57, Q268-3 (a) | RED | 201 for the young nightly; 422 `not a nightly tag` for 0.1.1 |
| W2 `toolchains/rl-missing-targets`: day 1.5: 2 plain rows (the `-safe` windows asset is not taken); again: GitHub read again, only the plain windows row is added (index 4) with the stored `published_at` (GitHub shows 1 h later), the `linux_arm64` row keeps its digest; the seeded twin row of `windows_x86_64` did not fill the target; then a 502 of GitHub: 200 with the 3 rows | `.../rl-missing-targets/` | D-DONE, R-PU9, R-PU10, R-MX16, Q663 (3), Q268-4 (a), Q268-5 (a) | RED | request 2: 200 with 2 rows and no GitHub read |
| W2 `toolchains/rl-list-lines`: `GET` of a nightly, a release, a twin and a release in log index order; `after=2` | `.../rl-list-lines/` | R-AP5, R-AP47, R-AP80, R-IK9 | GUARD | passes (it checks members, not the whole body) |
| W2 `toolchains/yk-yanked-page`: 2 yanks (seeded out of order): each page has `yanked` sorted, also a page with no rows; after an unyank (runbook DELETE) a GET with `no-cache` and the old ETag is 200 with the new set and another ETag; with none: `"yanked":[]` and another ETag; the new ETag gives 304. Exact bodies and ETags | `.../yk-yanked-page/` | Q670 Y2, R-AP5, R-AP24, R-AP54, R-AP55 | RED | the seed fails: `no such table: compiler_yanks`. With the reference table in place of `sql/0007` the case fails only by the missing member (checked) |

### 4.1 Old tests that change

| Test | Change | Why |
| --- | --- | --- |
| `SafeTwinsTest.roc` `start_compiler("0.1.0")`, `("0.1.0-safe")` (slice 278: `Refuse`) | Now `ReadRows(<id>)` (end of the file) | B1 |
| 22 W2 cases that PUT a tag: `toolchains/pu-asset-rules`, `pu-digest-kept`, `pu-digest-rules`, `pu-github-answers`, `pu-new-tag`, `pu-not-candidates`, `pu-odd-sha-names`, `pu-size-rules`, `sf-put-asset-rules`, `sf-put-twin`; `githubtoken/pu25-missing-key`, `pu25-three-routes`, `pu25-token-faults`, `pu25-token-kept`; `logafter/pu1-toolchains-step`; `oidc/tp3-jwks-max-age`, `tp3-jwks-upstream`, `tp3-jwt-strict`, `tp3-key-rotation`, `tp3-signature-and-kid`, `tp3-tp7-claims`, `tp7-bot-token-pass` | Each `published_at` of a `roc-lang/*` GitHub release and of a seeded `toolchains` row that was after the clock (2026-01-01) moved 365 days back, in the GitHub files and the expected files (`research/slice-268-271/shift_published.py`). Nothing else. They pass now (section 8) | With D-DONE a release published after the clock is too young (422), and a second PUT inside the 7 days reads GitHub again |
| W2 `toolchains/get-query`, `get-etag-304` | Each exact page body has `,"yanked":[]` after `more`; the ETag of the empty page is `"5f175b13cd58e0a58dbdb673efeff806"` (was `"9a42bf4afe998ce8b77b0fd583d9fc72"`), also in the `if-none-match` of the requests | Q670 Y2: each page has the member. Now RED (the body has no member) |

## 5. Stubs

| File | Stub |
| --- | --- |
| `worker/lib/Toolchains.roc` | `start_put : Str, Bool -> [Refuse(Problem), ReadRows(I64)]`, `old_enough : U64, U64 -> Bool`, `too_young : Str -> Problem`, `after_rows_at : Str, List(Row), U64 -> [Answer(List(Row)), Refuse(Problem), ReadGithub, AddMissing(List(Row))]`, `missing_only : List(Row), List(Picked) -> List(Picked)`, `page_body_yanked : { rows, more }, List(Str) -> Str`, each `crash "todo"`. The code agent replaces `after_rows` with `after_rows_at` and `page_body` with `page_body_yanked`. `release_url`, `leaf_of` and `candidates` keep their types and change their results |
| `packages/records/Toolchain.roc` | `YankPage`, `encode_yank_page`, `ReadPage`, `decode_yank_page`, each function `crash "todo"`. The old `Page`, `encode_page` and `decode_page` stay (the CLI reads them today; slice 269d moves the client to the new decoder) |

Migration: `sql/0007_*.sql` (the code agent writes it) with the table of the yanked compilers that the W1 and W2 cases use. The rows and the leaves of releases need no schema change (the leaf check of `sql/0005_compiler_lines.sql` has the release group already). The operator runbook (an INSERT and a DELETE on D1, `docs/registry/`) is the code agent's, with the deploy.

## 6. Out of scope

The cron and the switches as settings (271), the other routes (publish, hints, bot rows, sweeps, closure ends: 271), the bot (270), the client (269d: it reads `yanked` with `decode_yank_page`, stores the set, and a yanked id counts as listed).

## 7. Questions and answers

All answered by the user, 2026-12-02 (Design Q670): each recommendation.

| Id | Question | Answer (Q670) | Tests |
| --- | --- | --- | --- |
| Q268-1 | Is the PUT of a release tag behind the release switch? | (a) yes: off gives the answer of today | `ReleaseRowsTest.roc:49` to `:58`, `rl-put-release-off` |
| Q268-2 | A release twin (`X.Y.Z-safe`): which release and asset? | (a) not listed until roc publishes one; a design change gives the rule | `ReleaseRowsTest.roc:61` |
| Q268-3 | Where is the age check? | (a) after step 6 | `rl-young`, `pu-not-candidates` unchanged |
| Q268-4 | A re-read for missing targets fails | (a) 200 with the rows, nothing written | `rl-missing-targets` request 3 |
| Q268-5 | `published_at` of an added row | (a) the stored value | `rl-missing-targets` request 2 |
| Q268-6 (RQ24) | Where does the client read the leaf time? | (b) from the signed log; no Worker change | none in the Worker |
| Q268-7 (RQ23) | Yank | Y2, member `yanked` (a list of tags, never null, on each page), migration 0007, an operator runbook, the records change for the client | `YankPageTest.roc`, `s8-compiler-yanks`, `yk-yanked-page`, `ReleaseRowsTest.roc:226` to `:232` |
| Q268-8 | `windows_arm64` of a release | (a) `.zip` | `ReleaseRowsTest.roc:151` |

Design text to change at the close (not by the test agent): R-AP57 steps 1, 2, 3, 6 and the new age step; R-AP74 row 6 ("the registry lists nightlies only"); R-PU8 (the repo of a release); R-AP5 and R-AP80 (the member `yanked` of a page); R-RE (the new table).

## 8. Red results

The runs of both slices (the same in `271-release-cron.md` section 7):

| Command | Result |
| --- | --- |
| `roc test worker/tests/unit/w0.roc` (nightly-2026-11-27-f79ae91, capped 16G / 600 s) | 1062 tests, 1002 passed, 60 failed. The 60 are all new or changed tests of slices 268 and 271: `ReleaseRowsTest.roc` 38, `ReleaseCronTest.roc` 15, `SafeTwinsTest.roc` 7 (lines 249 to 286). Every other test passes. The guards pass (`ReleaseRowsTest.roc:43, 71, 81, 83, 157, 160, 239`, `ReleaseCronTest.roc:46, 115`). In the output of `roc test` a `todo` crash can show under the wrong test; `ReleaseCronTest.roc:55` was run alone (`research/slice-268-271/probe/`) and fails by value, not by a crash |
| `roc test packages/records/tests/w0.roc` with `nightly-2026-11-27-f79ae91` and with `nightly-2026-11-13-03dce41` (capped) | 237 tests each, 229 passed, 8 failed: the 8 of `YankPageTest.roc` (stubs) |
| `node sql/tests/run.mjs s8-compiler-yanks` (capped) | 0 passed, 2 failed (sqlite, d1): `no such table: compiler_yanks`. With `research/slice-268-271/0007_compiler_yanks.ref.sql` copied in as a migration for one run (then removed): 2 passed |
| `scripts/test.sh wbuild` (capped) | build `.work/worker/2310417387-764106`, 505 s (the LLVM build; over the TW26 budget, a warning). The stubs of the second pass are not called by the routes, so this build is the code of today for W2 |
| `W2_DIR=$PWD/.work/worker/2310417387-764106 node worker/tests/run.mjs pu- sf-put tp3- tp7- pu25- pu1-toolchains` | 27 passed, 0 failed: the 22 cases with the moved `published_at` (section 4.1) pass on the code of today |
| `W2_DIR=... node worker/tests/run.mjs rl- rc1- rc2- rc3- rc4- yk-yanked bp-bot get-query get-etag` | 2 passed (`rl-list-lines`, `rl-put-release-off`: guards), 13 failed, each for the reason of the tables: `rl-put-release` 422 `not a nightly tag`; `rl-young` 201 for the young nightly; `rl-missing-targets` no second GitHub read; `yk-yanked-page` no table; `get-query`, `get-etag-304` no member `yanked` (and the old ETag); `rl-release-facts` 400; `rl-release-sweep` 404 for `0.1.0`; `bp-bot-put-off` 200 for the bot PUT; `rc1` to `rc4` `scheduled: trap: todo` |
