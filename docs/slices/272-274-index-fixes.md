# Slices 272 to 274 (scope draft): faults of the live index

Phase: P2. Status: DRAFT, 2026-12-02. In 0.0.2 (the user, relayed by talon-bf). Ids: 272 / Q652 / G-C282, 273 / Q653 / G-C283, 274 / Q654 / G-C284. No code, deploy or live write.

## 272: a release list over 1 MiB stops the reconcile

| Item | Text |
| --- | --- |
| Seen | `lukewilliamboswell/roc-blueprint`: `fail_count` 297, last pass 2026-11-19 02:25 UTC. Its list at `per_page=100` is 1,426,684 bytes. |
| Cause (from the code, the log line was not seen) | `ReconcileCron.roc` reads the list with `res.text!()`. `Body.default_max` is 1 MiB. To be shown red by a W2 case first. |
| Effect | No new release, and no withdrawal or flip, is seen for that repository |
| Proposal | Page 1 at `per_page=100` with the `ETag`, as today, and a text limit of 8 MiB (blueprint: 1.4 MB). Only when a page is over the limit (`TooLarge`), the row is read again from page 1 at `per_page=10`, with a page cap of 100, so the most releases stay 1000. A page over the limit there fails the row. Why not 30 a page for all (found by talon-bf in the code): the cap of 10 pages would be 300 releases, and a list of 2 pages or more stores no ETag, so each repository over 30 releases would be read in full in each round. |
| Other reads | The other `res.text!()` of GitHub answers (the repository, one release by id or tag) are checked in the same slice: one release of roc-blueprint has 71 assets. |
| Paging | The code reads all pages and then writes one batch. The test agent pins it: page 2 that fails (a status, `TooLarge`, a bad body) fails the row with NO change, because a tag with no item in the list is `deleted` (`list_work` rule 1). Also pinned: a fallback read never mixes pages of two sizes. |
| Visible | A row that fails 12 times (first guess) writes `Log.error!` with the `repository_id`. A log line alone reaches nobody today (no alert): the alert is a question. |

### Tests (red) of 272 (test agent, 2026-12-02)

Finding that changes the cause: the 1 MiB limit is in `Http.send!`, not in `res.text!()`. `Http.send!` reads the body to `Body.default_max` in the same crossing (`cloudflare-workers/platform/Http.roc:15`, `:17`). The `Http` error `TooLarge` is mapped to `NoAnswer` by `GithubRead.send!` (`worker/GithubRead.roc:22`). So the live log line is `reconcile row failed` with `the release list read failed: NoAnswer` (seen in the W2 run, not "has no text"). The fix needs `Http.send_with!({ max_bytes })` in `GithubRead` and a `TooLarge` error that stays apart from `NoAnswer` (test (d)). Every GitHub read of the Worker goes through `GithubRead.send!`, so each one has the 1 MiB limit today.

Stubs and constants (no product logic): `Reconcile.list_limit` (8,388,608), `fallback_per_page` (10), `fallback_max_pages` (100) are given as constants. `Reconcile.fallback_page_url` and `Reconcile.failure_level` are `crash "todo"`.

Run on 2026-12-02 on an OLD build (`.work/worker/2358345888-708439`, 2026-11-24; no new build, `wbuild` is an `--opt=speed` build): the cases show the red state of the code before the change. W0: `roc test worker/tests/unit/w0.roc` (nightly 2026-11-27): 874 tests, 8 fail, all intended.

| Id | Test | File | Rules | Red reason today (command, failing line) |
| --- | --- | --- | --- | --- |
| (a) | A list of 1,426,684 bytes (the live size) at per_page=100 passes: 3.0.0 deleted, 4.0.0 one message, etag `W/"big"` stored, fail_count 0 | `worker/tests/cases/reconcile/r272a-over-1mib` (W2) | R-PU23, R-PU37, R-PU17, R-PU21 | `node worker/tests/run.mjs r272a`: queue_sent `[]` not 9004, row 3 not deleted, etag `W/"old"` and fail_count 1. Log `the release list read failed: NoAnswer` |
| (b) | Page 1 at 100 is 8 MiB + 1: read again at per_page=10 (2 pages), no page of size 100 after page 1, 9001 on both pages kept once, etag NULL, 2 messages | `.../reconcile/r272b-fallback` (W2) | R-PU23, R-PU37, R-PU17, R-PU21 | `run.mjs r272b`: github.log has 2 lines, not 4. Row failed (NoAnswer) |
| (b) | Page 1 at 100 and page 1 at 10 are both over 8 MiB: the row fails, fail_count 1, no change, no message | `.../reconcile/r272c-fallback-too-large` (W2) | R-PU23, R-PU37 | `run.mjs r272c`: github.log has no `per_page=10` line |
| (c) | PAGING SAFETY: page 2 at 100 answers status 502: no change (3.0.0 not deleted), no message, etag stays | `.../reconcile/r272d-page2-status` (W2) | R-PU23, R-PU37, R-PU17 | GREEN today (the code writes one batch after all pages). A guard for the new loop. Not mutated: no product change to revert |
| (c) | PAGING SAFETY: page 2 answers 200 with a body that is not a list: no change, no message | `.../reconcile/r272e-page2-bad-body` (W2) | R-PU23, R-PU37, R-PU17 | GREEN today, a guard as above |
| (c) | PAGING SAFETY: in the fallback, page 2 at 10 is over 8 MiB: the row fails, no change, no message, no second fallback | `.../reconcile/r272f-fallback-page2-too-large` (W2) | R-PU23, R-PU37 | `run.mjs r272f`: github.log has 2 lines, not 4 |
| (c) | A fallback never mixes sizes: the github.log of r272b, r272c, r272f has only the page 1 at 100, then pages at 10 | the 3 cases above | R-PU23 | as above |
| (d) | `TooLarge` is told apart from a read fault: only `TooLarge` starts the fallback, a status 502 (r272d) or a bad body (r272e) does not | r272b against r272d, r272e | R-PU23 | r272b red today. No W0 test: `GithubRead` has effects |
| (e) | A release read by id and by tag of 1,300,000 bytes passes in the index job (indexed, acked) | `worker/tests/cases/webhook/r272h-release-1mib` (W2) | R-PU12, R-PU13, R-PU15, R-PU31 | `run.mjs r272h`: acked `[]`, retried m1 (60 s). Log `the release read failed: NoAnswer` |
| (e) | The same size for the release by tag in an ingest: 201 | `worker/tests/cases/ingest/r272i-release-1mib` (W2) | R-AP68, R-PU6, R-PU31 | `run.mjs r272i`: status 502, not 201 |
| (f) | The 12th failure of a row logs at `error` with `job`, `repository_id`, `fail_count` 12 | `.../reconcile/r272g-visible-12th` (W2) | R-PU37 row 4 | `run.mjs r272g`: no log line with level `error` (the line is `warn`) |
| TT-272-1 | `fallback_page_url`: `?per_page=10`, `&page=2`, `&page=100`, the name as given | `worker/tests/unit/ReconcileTest.roc` (W0) | R-PU23 | `roc test worker/tests/unit/w0.roc`: `ReconcileTest.roc:259` crashes with `todo` |
| TT-272-2 | The numbers: limit over 1,426,684 and 8,388,608; 10 x 100 = 1000 = `max_pages` x 100 | `ReconcileTest.roc` (W0) | R-PU23 | GREEN (constants are given). A pin of the numbers |
| TT-272-3 | `failure_level`: 1 to 11 `Warn`, 12 `Error` | `ReconcileTest.roc` (W0) | R-PU37 row 4 | `ReconcileTest.roc:275` crashes with `todo` |

The harness got 2 small changes (test side): the made body kind `text-pad` (`worker/tests/tools/mk-bundle.mjs`, exactly N bytes with a prefix and a suffix, so no 1 MiB file is in git) and the meta `headers` (`etag`, `link`) for a made body (`worker/tests/fakegithub.mjs`).

Fetch budget of a fallback run (R-PU23, "about 2R `fetch()`"): a normal row costs 1 (visibility) + 1 to 10 (pages at 100). A fallback row costs 1 (visibility) + 1 (the page at 100 that is too large) + 1 to 100 (pages at 10) = at most 102 subrequests, and 4 for a list of 20 to 30 releases. D1 calls: the same (1 batch for the row). 500 rows that all fall back are at most 51,000 fetches, over the 10,000 of a cron (Registry "Cron runs"), but the run stops with the rate reserve first (R-PU25) and a repository with a list over 8 MiB is a rare row (one is known). Rule to keep: no row can start after the subrequest limit (R-PU23, Q47). TW17 question Q-272-5 below.

Answers of the user (2026-12-02, relayed by the coordinator) and the tests that pin them:

| Id | Answer | Test (red today unless noted) |
| --- | --- | --- |
| Q-272-1 | A page 2 or later at per_page=100 that is `TooLarge` starts the fallback from page 1 at per_page=10, as page 1 does. | `worker/tests/cases/reconcile/r272j-page2-too-large-fallback` (W2): github.log is the visibility read, page 1 and page 2 at 100, then pages 1 and 2 at 10. Red: the row fails at page 2 (NoAnswer). |
| Q-272-2 | A fallback read of any page count stores `etag` NULL. Fallback page 1 sends no `if-none-match`. | `.../reconcile/r272k-fallback-one-page` (W2, one page with an etag, NULL stored, `require` null on page 1 at 10). `r272b`, `r272j` also require null on page 1 at 10. Red: the row fails at page 1 at 100. |
| Q-272-3 | Every failure from the 12th logs one `error` line in place of the `warn` line. | `r272g-visible-12th` (12th) and `r272l-visible-13th` (W2): the `error` line is there and `expect/logs-not` has `"level":"warn"`. W0 TT-272-3 now has 12, 13, 20, 100 and 4,000,000,000 as `Error`. Red: only a `warn` line. |
| Q-272-4 | One constant of 8 MiB for all GitHub reads of the Worker (`GithubRead`). `TooLarge` stays apart from `NoAnswer`. | `.../reconcile/r272m-repo-read-1mib` (W2): the repository read by id is 1.3 MB and the row passes. With `r272h` (release by id and tag), `r272i` (release by tag) it covers 3 other reads. Red: NoAnswer. The error text is a proposal and is not pinned. |
| Q-272-5 | The code agent measures memory and CPU of an 8 MiB list. | No test. |

Old open questions are closed by this table. The 12 and the cap are still first guesses.

## 273: one bad dep refuses a release for ever, and a short hash is refused

Cause of the missing releases (subagent, `research/index-missing/RESULT.md`: the archive read was run on the real archives, 3 refused, the control accepted; the queue step after it is read, not run). `ArchiveRead.dep_of`: each header dep must be `.../<hash>.tar.zst`, with a hash that `Base58.decode` gives as 32 bytes. Else `BadDep`, 422, and the queue job writes one `warn` line and acks: no retry, no `fail_count`.

| Case | Releases | Fault |
| --- | --- | --- |
| 273a: a hash with a leading zero byte | roc-star 0.8.0, 0.9.0 (dep `rocsat` 0.0.2) | OURS. Checked by the lead: BLAKE3 of the rocsat archive is `00bf46...`, and its name is the base58 of the number, 43 characters, with no leading `1`. roc-base58 gives `13vAUW...` and decodes the 43 characters to 31 bytes. About 1 of 256 packages. Such a package can not be indexed itself, can not be a dep, and `tln` in `direct` drops it (`cli/lib/Index.roc:231`). |
| 273b: a file name `<word>-<hash>.tar.zst` in a dep | roc-signals 0.8.0, roc-blueprint 11 releases (0.5.0 to 0.14.1) | By R-DI4, R-DI5 the name is not a package name. A product question (also joy, roc-graph-layout, roc-ray as releases). |
| 273c: a path dep in a release | roc-hmac (1), kai (2) | The release can not be used by a URL user. Correct to refuse. |
| 273d: no `main.roc` | roc-ascii (1) | Correct to refuse |

Places that make or check the text of a hash: worker `Ingest.roc:135`, `:377`, `Reads.roc:34`, `:376`, `ArchiveRead.roc:232`, `:417`, `LogStep.roc:71`; CLI `Index.roc:231`, and each use of the cache dir `packages/<hash>/` (not checked). Rule to decide: ONE text for a hash, the text of `roc`. Both `3vAU...` and `13vAU...` must not be two names of one hash. First show what `roc bundle` writes and what `roc` accepts in a header and in the cache (nightly 11-13 and 11-27), also for 2 leading zero bytes. The leaf text of such a hash is permanent; no live leaf has one.

Result of the roc run (talon-bf, `research/zero-hash/RESULT.md`, nightlies 03dce41, f79ae91 and 0.1.0): `roc bundle` writes the base58 of the number with no leading `1`. A 43-character name does NOT mean a zero byte (5.8 % of names have 43 characters, 0.39 % of hashes have a zero byte): decode the number and pad it to 32 bytes. roc takes each padded form, and keys its cache, nodes and conflict check by the TEXT, so Talon holds one text: the form of `roc bundle`. A prefix ends with a character that is not base58; roc keys the cache dir by the hash without the prefix. Each prefixed asset is its own package (53 of 446 assets). OPEN for the user: (1) the shared rule, in `records` or a release of roc-base58; (2) a release with several package assets: which group each one is in. Today the group is the URL with `{v}` and no file name (R-AP15), so two packages of one release would have one label (form, version) and conflict (R-PU19). The file prefix must then be part of the group (for example `.../download/{v}/engine-`), which changes R-DI4, R-DI5, R-AP15 and the leaf text of such a package. CLI half: slice 279, Q658 / G-C288.

A second point: a refused job is silent. An operator must be able to see refused releases (with 272, "Visible").

### Tests (red, 273a) (test agent, 2026-12-02)

Scope: Design Q658 part 1, R-PK3. Not 273b (prefixed file names). Vectors and ids: `research/slice-273a/gen_vectors.py` (python, no value from the Roc code). A sketch of a fix that makes all these tests pass: `research/slice-273a/fix-sketch.patch` (a check that the tests can be met; it is not the product code, and its texts are the proposals below).

Bump: `base58` 0.1.0 to 0.2.0 in `worker/main.roc`, `worker/lib/main.roc`, `worker/archive-test.roc`, `worker/tests/unit/w0.roc`. `packages/records` does not import base58 (only comments name it), so it has no pin to change.

Command for all W0 tests: `roc test worker/tests/unit/w0.roc --no-cache` with the worker compiler (`scripts/test.sh w0`). Vectors: z0 (no zero byte, 44 chars), z0_43 (first byte 3, 43 chars), z1 and z2 (1 and 2 zero bytes, 42 and 41 chars), sat (the rocsat 0.0.2 hash, `3vAU...`, 43 chars, 1 zero byte). A padded text is `1` for each zero byte before the roc text, and one `1` before z0_43.

| # | Test (file:line) | Rules | What it checks | Red reason now |
| --- | --- | --- | --- | --- |
| 1 | `ZeroHashTest.roc:82` | R-PK3, R-DI5, R-PU34 | `Ingest.parse_url` takes the roc text of all 5 vectors, `Target.hash` is that text | z1, z2, sat: `Base58.decode` gives 31 or 30 bytes, `not-a-candidate` |
| 2 | `ZeroHashTest.roc:87` | R-PK3, R-PU6 | `Ingest.is_package_asset` is true for the roc text | same |
| 3 | `ZeroHashTest.roc:90` | R-PK3, R-PU6 | `is_package_asset` is false for each padded text | padded decodes to 32 bytes: true |
| 4 | `ZeroHashTest.roc:94` | R-PK3, R-PU34 row 4, TW24 | `parse_url` of a padded text gives the 422 text of proposal P1 | the URL is accepted |
| 5 | `ZeroHashTest.roc:112` | R-IK1, R-IK3, R-PK3 | leaf text (`Target.hash`) is the same text as `Ingest.name_text(1, bytes)` | `name_text` gives the padded text, the leaf is refused |
| 6 | `ZeroHashTest.roc:119` | R-AP2, R-AP56, R-IK2 | `Reads.artifact_id` gives the id of the roc text (ids from python) | z1, z2, sat give `BadHash` |
| 7 | `ZeroHashTest.roc:122` | R-AP56, R-PK3 | `Reads.artifact_id` of a padded text is `BadHash` | padded gives an id |
| 8 | `ZeroHashTest.roc:125` | R-IK1, R-PK3 | `Reads.base58_of_bytes` gives the roc text (the wire text) | gives the padded text |
| 9 | `ZeroHashTest.roc:132` | R-AP49, R-IK1 | `release_of_row` hash, `artifact_of_rows` hash and `platform_hash` are the roc text | padded text |
| 10 | `ZeroHashTest.roc:174` | R-AP66, R-AP70, R-PK3 | bot row (`Compat.parse_post`) and hint row (`Hints.parse`) accept the roc text and keep it, with the id | 400 for z1, z2, sat |
| 11 | `ZeroHashTest.roc:184` | R-AP66, R-AP70, R-PK3, TW24 | a padded row is 400 with the text of proposal P2 | accepted |
| 12 | `ZeroHashTest.roc:196` | R-AP59, R-PK3 | `ClosureQuery.unknown_of`: a padded text is in `unknown`, the roc text is not | both wrong |
| 13 | `ZeroHashTest.roc:205` | R-PU38 row 14, R-AP49 | `ArchiveRead.header_fields` of the real roc-star 0.9.0 `main.roc` (`research/index-missing/fixtures`, copied to `worker/tests/unit/fixtures/star-0.9.0-main.roc`): dep `sat` accepted, hash `3vAU...` | `BadDep` (the live fault, `dep_of`) |
| 14 | `ZeroHashTest.roc:214` | R-PU38 row 14, R-PK3 | both branches of `dep_of` (URL with a version, URL with no version) take the roc text of all 5 vectors | z1, z2, sat: `BadDep` |
| 15 | `ZeroHashTest.roc:222` | R-PU38 row 14, R-PK3 | both branches refuse a padded dep with `BadDep` | accepted |
| 16 | `ArchiveReadTest.roc:647` | R-PU38 row 1, R-AP49, R-PK3 | `finish` with a digest of z1 or z2 and the roc text of the URL is `Ok`, the row keeps the text | `HashMismatch` (`Base58.encode` writes the padded text) |
| 17 | `ArchiveReadTest.roc:653` | R-PU38 row 1, R-PK3 | `finish` with the padded URL text is `HashMismatch({ expected: padded, actual: roc text })` | `Ok` |
| 18 | `ZeroHashTest.roc:157` (guard, green before and after) | R-AP2, Q658 | hashes that live Workers hold (no zero byte, also 43 chars): same id, same text from the bytes, `decode_hash` then `base58_of_bytes` gives back the same text. This is the D1 read-back test: the stored text of a leaf or a name never changes | green now. It fails for a length rule or a rule that pads |
| 19 | `ZeroHashTest.roc:104` and `:128` (guards, green) | R-PK3, R-IK1 | a `0` or a number over 256 bits stays `not-a-candidate`; `base58_of_bytes` of 31 or 33 bytes is still `BadRow` | green now |
| 20 | Fixture `thX6...` (the hash of the bytes 0 to 31): `ReadsTest`, `ClosureQueryTest`, `CompatTest`, `CompatReadsTest`, `HintsTest` (ReadsTest.roc:172, :381, :418, :475; ClosureQueryTest.roc:156, :255, :301; CompatTest.roc:115, :137, :258; CompatReadsTest.roc:86, :98; HintsTest.roc:138, :212, :229; CompatTest.roc:225, :244) | R-AP2, R-AP49, R-PK3 | These tests used the padded text `1thX6...` as the wire text of a hash with a zero byte. They now use the roc text `thX6...` (same bytes, same id) | padded text from `Base58.encode`; `artifact_id` gives `BadHash` |
| 21 | `IngestTest.roc:416` | R-IK3, Q658 | the collision text names the hash of 32 zero bytes as `1` (roc writes hash 0 as `1`), not 32 times `1` | `name_text` gives 32 `1` |

Answers of the user (relayed by the coordinator, 2026-12-02): Q-273a-1 is a rule (Design Q658 part 3, CLI R-DI4): a hash text has at least 32 characters, and the Worker checks it before `decode_hash`. Q-273a-2: plain 404. Q-273a-3: `BadDep` with a text that names the roc form as in P1 (proposal P3). Q-273a-4: silent, in `unknown`. Q-273a-5: yes. P1 and P2 are accepted.

Floor tests (`ZeroHashTest.roc`, after line 230). Edges: t32 = 32 times `2` (32 characters, a valid hash, id from python), t31 = 31 times `2` (decodes, is not a hash). Short texts: t31, `docs`, `x`, `abc`.

| # | Test (line) | Rules | What it checks | Red reason now |
| --- | --- | --- | --- | --- |
| F1 | 243 | R-PK3, R-DI5, R-PU6, R-PU34 | `parse_url` takes t32, refuses each short text with the plain `not-a-candidate` text; `is_package_asset` true for t32, false for `docs.tar.zst` and the others | short texts are accepted |
| F2 | 251 | R-AP2, R-AP56 | `artifact_id`: t32 gives the id, each short text `BadHash` | short texts give an id |
| F3 | 254 | R-AP66, R-AP70 | bot row and hint row: t32 accepted with its id, each short text is 400 | short texts accepted |
| F4 | 267 | R-AP59 | `unknown_of`: t31 and `docs` are in `unknown`, t32 is not | short texts are hashes |
| F5 | 273 | R-PU38 row 14 | `dep_of`, both branches: t32 accepted, each short text `BadDep` | short texts accepted |
| F6 | 284 | R-PU38 row 14, TW24 | proposal P3: `ArchiveRead.problem(BadDep)` of a padded dep says `main.roc has a header entry <alias> whose hash has leading 1 characters that roc does not write; the text of this hash is <roc text>: <url>`; a short dep keeps the old text | old text for the padded dep |

The edges t32 (accepted) are green now and guard against a floor that is too high. The fix sketch (`research/slice-273a/fix-sketch.patch`) now has the floor in `Reads.artifact_id`, `Ingest.hash_bytes` and `dep_of`, and P3 in `ArchiveRead.detail`: all tests pass with it (only the 8 tests of slice 274 fail). The old short-text replacements (`z...`, `0x`, `ab0c`) stay: they are valid under every reading.

Neutral edits of old tests (Q658 has no length rule, so these texts stopped being "no hash"; each edit keeps the test valid for both readings of P-Q1): `ReadsTest.roc:179` (the list of bad hashes: `b1.drop_suffix("E")` is now a hash; replaced by `z${b2}`, over 256 bits), `ArchiveReadTest.roc:227`, `:243` (the 31-byte `G6Sha...` is now a hash; replaced by 44 times `z`), `IngestTest.roc` (`h31` is now `z${h2}`; `x.tar.zst` is `0x.tar.zst`), `WebhookTest.roc:327` (`0x.tar.zst`), `ClosureQueryTest.roc` (`x` is `0x`, `bad` is `b0d`), `CompatTest.roc` and `HintsTest.roc` (`abc` is `ab0c`, `short` is `over`).

W2 cases (not run, see "Unrun"): the fixture hash of the 11 `worker/tests/cases/reads/*` cases changed from `1thX6...` to `thX6...` (seed.sql `log.hash`, requests, expected bodies). The ETag of each changed body is `sha256(body)[:32]` (`Reads.etag_of`); `research/slice-273a/migrate_h1.py` made them again (check: all 41 ETags of the `reads` cases equal sha256 of their body). A W2 archive case for a zero-byte dep is NOT written: it needs a new archive-test wasm (`--opt=speed`, CI only).

Proposals (TW24, the human accepts or changes them):

| Id | Where | Text |
| --- | --- | --- |
| P1 | `Ingest.parse_url`, 422 `not-a-candidate` | `the hash <padded> in the url has leading 1 characters that roc does not write; the text of this hash is <roc text>: <url>` |
| P2 | `Compat.parse_post`, `Hints.parse`, 400 `bad-request` | `the hash <padded> of a row has leading 1 characters that roc does not write; the text of this hash is <roc text>` |

Questions (TW17). The labels are mine; the lead gives the Q numbers.

| Id | Question | Why the design is silent | What the tests do |
| --- | --- | --- | --- |
| Q-273a-1 (answered: floor of 32 characters) | Does a short text (for example `abc`, `x`, `docs`, or the 41 characters of a 31-byte number) count as a hash? | Q658 says "no length rule" and `decode_hash` gives `Ok` for each base58 text up to 44 characters. R-AP66 (Q141) says "base58 of exactly 32 bytes", R-PU6 counts each `<hash>.tar.zst`. With no floor, an asset `docs.tar.zst` is a package asset (R-PU6: `many_package_assets`, `NoAsset` change), `https://.../x.tar.zst` is a candidate, and `abc` is a valid row hash. `roc unbundle` refuses names under 32 characters (Q658 note). A floor of 32 characters on the file name only would keep Q658 (1 hash in 2^74 is lost) | The old tests with such texts were changed to texts that are invalid in both readings. No test says either way. The fix sketch (plain `decode_hash`, no floor) passes all tests |
| Q-273a-2 | Read path: what does `GET /v1/artifacts/<padded>` (and `/compat`) answer? Plain 404 `no artifact <text>` (R-AP56), or a text that names the roc text? | R-AP56 says a text that is no hash is 404 `not-found`. Q658 says only "a clear text" | `artifact_id` gives `BadHash` (test 7). The 404 text is not tested |
| Q-273a-3 | Archive path: a padded dep in a header. `BadDep` with the old text (`... is not a package URL with a hash`), or a new refusal with a clear text? | R-PU38 row 14 has one refusal for each bad dep | Tests 15 expect the tag `BadDep`. The detail is not tested |
| Q-273a-4 | Is P1 and P2 right, and must a padded text in a `hashes` list of the closure query (R-AP59) stay silent (`unknown`, as sent)? | R-AP59 says no error for a text that is no hash | Test 12 expects `unknown` |
| Q-273a-5 | Hash 0 (32 zero bytes): roc writes `1`. Is `1` the text (and 32 times `1` a padded text, refused)? | Q658 says the number is encoded; hash 0 is the number 0 | Test 21 expects `1` in the collision text (`encode_hash` of 32 zero bytes). Only an id collision can show it |

Unrun, and why:

| Item | Why |
| --- | --- |
| W2 `scripts/test.sh w2`: the 11 migrated `reads` cases, and a new archive case for a zero-byte dep | A Worker or archive-test build is `--opt=speed` (CI only). The ETags were made with python, not seen in a run |
| `scripts/test.sh step_records` on both pins | `packages/records` has no import of base58: nothing changed there |
| L2 or CLI tests | Not in scope (slice 279) |

Roc finding (nightly 2026-11-27 worker compiler, seen in `.tmp/probe273/q.roc`): a top-level constant list of records with Str fields from other constants gave a wrong `map(|v| v.t)` result in `roc test`, and a lambda pattern `|(_, text, _)|` on a list of tuples gave a wrong member. `ZeroHashTest.roc` uses plain calls (`each`, `each_zero`, `each_live`) for this reason.

## 274: a version with a suffix is not a candidate

| Layer | Rule |
| --- | --- |
| Ingest, publish, webhook, reconcile | R-DI5 (shared with `direct`), R-PU6: in the tag, the text after the `X.Y.Z` run must be empty. Else not a candidate (422 `not-a-candidate`), whatever the GitHub flag says. A prefix stays (`v`, `core-`, `types-`). |
| Reader, client | A row or a header entry with such a form is never chosen by Talon itself. A header entry on it stays as it is (R-C9). Owner: talon-bf. |
| Leaf 170 | Stays. A live write of `withdrawn = 'prereleased'` alone does NOT last: the next reconcile finds a final release with the recorded asset and clears it (`Reconcile.list_work`, `Webhook.row_changes`). `state_of` and the webhook must first treat a suffix tag as `Withdrawn("prereleased")`. Then the reconcile writes it by itself, at the next list with a change (the kept ETag gives 304 until then, so the ETag of that row must be cleared). |

Live groups that are not `{v}` or `v{v}` (D1, 2026-12-02): `core-{v}` (2 releases), `ir-{v}` (2), `types-{v}` (11), and `{v}-rc1` (1: roc-lang/path, leaf 170). So the rule hits leaf 170 and nothing else. A plus-build suffix (`1.2.0+x`) and a suffix such as `1.2.0-linux` are refused too: a question for the user if a real repository needs one.

### Tests (red) of 274 (test agent, reworked 2026-12-02 for Design Q662, second version)

New rule (user decision, relayed by the coordinator): a tag `<prefix>X.Y.Z-<pre>` with a semver pre-release is a candidate. The group is the group of `<prefix>X.Y.Z`, the version is `X.Y.Z-<pre>` with the R-IK5 pre-release key and `version_text`. Any other text after `X.Y.Z` (`+meta`, `.4`, `_x`, `1.2.3.4`, `-` alone, `-rc1+build`) is refused (422 at add and publish, never indexed, a final release with no row writes and logs nothing). A release that GitHub marks prerelease stays skipped. An OLD row (a pre-release tag indexed as the final version in a suffix group, empty `version_text`, as leaf 170) is set to `prereleased`, and in the same run the release is a candidate again (a new index job), also for `edited`. The first rule of this section (suffix = refused, Q-274-1 to Q-274-3) is replaced.

Stubs (proposal, names are free for the code agent): `Ingest.tag_kind : Str -> [Final, PreRelease(Str), Refused]` (replaces `tag_suffixed`; `PreRelease` holds the text after the `-`). `Webhook.stale_changes : { tag, rows : List(Webhook.Stale) } -> List(Webhook.Change)` with `Webhook.Stale : { log_index, version_text, withdrawn }`: the old rows of a pre-release tag (empty `version_text`) get `Ok("prereleased")`. No existing type changed: `Reconcile.Indexed` and `Webhook.Indexed` are NOT touched in the stubs (the 272 code agent edits `Reconcile.roc` and `ReconcileCron.roc`). The code agent must add `version_text` to the claim JSON and to `Reconcile.Indexed`, and call `stale_changes` from `list_work` and from `IndexQueue.write_changes!`; `list_work` must not count an old row as the row of the tag (so the release is a candidate again). That part is tested by W2 only (the W0 `list_work` has no `version_text`).

W0: `roc test worker/tests/unit/w0.roc` (nightly 2026-11-27, capped): the 274 reds are `IngestTest.roc:462,472,496,507`, `ReconcileTest.roc:283`, `WebhookTest.roc:381,398`. W2 ran on the old build `.work/worker/2358345888-708439` (no new build: `wbuild` is `--opt=speed`).

| Id | Test | File | Rules | Red reason today |
| --- | --- | --- | --- | --- |
| TT-274-1 | `tag_kind`: `Final` for `1.2.0`, `v1.2.0`, `core-0.4.0`, `types-0.7.0`, `ir-1.0.0`, `01.2.3`, `v10.20.30`. `PreRelease` for `3.0.0-rc1` (rc1), `v3.0.0-beta.2` (beta.2), `3.0.0-rc.1`, `core-0.4.0-alpha4`, `1.2.3-alpha4`. `Refused` for `1.2.0+build`, `1.2.3.4`, `1.2.3_x`, `v1.2.3.beta`, `1.2.0-`, `3.0.0-rc1+build`, `3.0.0-rc_1` | `worker/tests/unit/IngestTest.roc:462` (W0) | R-DI5, R-PU6 | crashes with `todo` |
| TT-274-2 | `parse_url` refuses `1.2.0+build`, `1.2.3.4`, `1.2.3_x`, `v1.2.3.beta`, `1.2.0-`, `3.0.0-rc1+build` | `IngestTest.roc:472` (W0) | R-DI5, R-PU6, R-PU34 row 4 | `parse_url` gives `Ok` for at least `1.2.0+build` (the W2 run shows `1.2.3.4` is refused already) |
| TT-274-3 | `parse_url` keeps the forms `v{v}`, `core-{v}`, `types-{v}`, `ir-{v}`, `{v}` | `IngestTest.roc` (W0) | R-DI5, R-PU6 | GREEN today (a guard) |
| TT-274-8 | `parse_url` accepts a pre-release tag: form of `<prefix>{v}` (no pre-release in it), `version` is `X.Y.Z-<pre>`, tag as given; `column` of `1.2.3-alpha4` is `-9223090553287927337` / `1.2.3-alpha4` | `IngestTest.roc:496`, `:507` (W0) | R-DI5, R-PU6, R-IK5 | form is `{v}-rc1` and the version is `3.0.0` |
| TT-274-5 | `list_work` candidates: ids 1, 2, 3, 4, 7, 8, 9 (prefix tags and pre-release tags `3.0.0-rc1`, `v3.0.0-beta.2`); not `1.2.0+build`, `1.2.3.4`, `1.2.3_x`; GitHub `prerelease` items stay out | `worker/tests/unit/ReconcileTest.roc:283` (W0) | R-DI5, R-PU6, R-PU23 | candidates include the refused tags |
| TT-274-6 | `state_of`: final item with a pre-release tag is `Final` and a candidate; the GitHub flag gives `prereleased`; draft `deleted`; none `deleted` | `ReconcileTest.roc` (W0) | R-DI5, R-PU17, R-PU23 | GREEN today (a guard) |
| TT-274-7 | `release_step`: final with a pre-release tag is `Index(url)` for each action; final with `+build`, `1.2.3.4`, `1.2.3_x` is `Skip` for each action (also with 2 assets or none); a prefix tag is `Index`; the GitHub prerelease flag is as before | `worker/tests/unit/WebhookTest.roc:381` (W0) | R-DI5, R-PU6, R-PU12, R-PU13 | `release_step` gives `Index`, `NoAsset` or `TooMany` for the refused tags |
| TT-274-9 | `stale_changes`: for `3.0.0-rc1` and `v3.0.0-beta.2`, a row with empty `version_text` gets `prereleased`; a row with a value keeps it; a row with a `version_text` gets none; for `v1.2.0` and `core-0.4.0` none | `WebhookTest.roc:398` (W0) | R-DI5, R-PU17, Q339 | crashes with `todo` |
| W2-274-a | Reconcile: old row 1 (tag `1.0.0-rc1`, empty `version_text`), list has it final with the recorded asset: row 1 `prereleased`, messages in list order 9001 (candidate again), 9005 (`5.0.0-rc2`), 9006 (`core-6.0.0`); `7.0.0_x`, `8.0.0+meta` get none | `worker/tests/cases/reconcile/r274-suffix-row` | R-DI5, R-PU6, R-PU17, R-PU23, R-PU37 | row 1 not withdrawn; 9001 not sent |
| W2-274-b | Reconcile: the old row has `prereleased` from a manual write (time 1767000001000): it stays with its time and the release is a candidate again (9001) | `.../reconcile/r274-suffix-keeps` | R-DI5, R-PU17, R-PU23 | today the value is cleared (`\N`) and nothing is sent |
| W2-274-c | Reconcile: a current pre-release row (tag and version_text `1.2.3-alpha4`, the right key) is not changed and not sent again | `.../reconcile/r274-pre-current` | R-DI5, R-PU17, R-PU23 | GREEN today (a guard) |
| W2-274-d | Webhook `published` and `edited`: final release 9001 with the old row 1: row 1 `prereleased`, and the job goes on to index (the release by tag is read; the fake answers 404, so the job ends with a refusal and acks) | `worker/tests/cases/webhook/r274-suffix-release`, `.../r274-suffix-edited` | R-DI5, R-PU6, R-PU12, R-PU13, R-PU17 | row 1 has no value (the refusal log line is there) |
| W2-274-e | Webhook: final release with the tag `7.0.0_x` and no row: nothing written, no read by tag, no `index job` log line, acked | `.../webhook/r274-suffix-no-row` | R-DI5, R-PU6, R-PU12, R-PU13 | the job reads the release by tag (status 599), logs `index job failed`, is retried |
| W2-274-f | Webhook full flow of the tag `1.2.3-alpha4` (pu13-index-new): group `{v}`, version `1.2.3-alpha4`, release row key `-9223090553287927337` and `version_text` | `.../webhook/r274-pre-new` | R-DI5, R-PU6, R-PU13, R-IK5 | group `{v}-alpha4`, version `1.2.3` |
| W2-274-g | Ingest of the same tag (request 1 of pu4-index-kinds): 201 with group `{v}`, version `1.2.3-alpha4` | `worker/tests/cases/ingest/r274-pre-ingest` | R-AP68, R-PU6, R-DI5, R-IK5 | group `{v}-alpha4`, version `1.2.3` |
| W2-274-h | Ingest and publish of `1.2.0+build`, `1.2.3.4`, `1.2.3_x`, `v1.2.3.beta`, `1.2.0-`, `3.0.0-rc1+build`: 422 at the URL rules, no D1 call, no GitHub call (publish: before the token check) | `.../ingest/r274-suffix-url`, `.../publish/r274-suffix-url` | R-DI5, R-PU6, R-PU34, R-AP75 | ingest 502 (the URL passes, the repository read runs), publish 401. `1.2.3.4` is refused today already |

Not code, for the live fix of leaf 170: after the deploy, the `etag` of the row of `roc-lang/path` must be NULL once, so the next reconcile reads a 200 list. The client side is talon-bf's.

Answers (Design Q662, pushed b9dd8df5) and the tests that pin them:

| Id | Answer | Test |
| --- | --- | --- |
| Q-274-4 | `1.2.0-linux` is a semver pre-release, so a candidate. | TT-274-1: `tag_kind("1.2.0-linux") == PreRelease("linux")` |
| Q-274-5 | An old row of a refused tag with any suffix in its group is withdrawn as `prereleased`. | TT-274-9: `stale_changes` for `1.2.0+build` and `1.2.3_x` gives `prereleased` for a row with empty `version_text`, and nothing for a row with `version_text` or a row that has a value |
| Q-274-6 | `+meta` and `3.0.0-rc1+build` are refused. | TT-274-1, TT-274-2 (already pinned) |
| Q-274-7 | A tag with no `X.Y.Z` run is refused as today. | TT-274-1: `tag_kind` is `Refused` for `latest`, `nightly`, `v1`, `1.2` |

No open question is left for 274.

Fixture fix (272): `ingest/r272i-release-1mib` had a `text-pad` prefix with `body` before `assets`, so the made body had no `assets`. `mk272b.mjs` now puts the members after `body` in the suffix: the body is a real release with its package asset. Only `releases/tags/1.2.0.gen.json` changed. The case is still red on the old build (status 502 from the 1 MiB limit, not from the fixture).

Case generators (they write the W2 case dirs of 272 and 274): `research/slice-272-274/mk272.mjs`, `mk272b.mjs`, `mk274.mjs` (run in this order with `node`; `mk274.mjs` copies from the output of `mk272.mjs`).
