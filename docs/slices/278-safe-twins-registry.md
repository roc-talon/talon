# 278 The `-safe` twins of Roc compilers, registry Worker

Phase: P2. Status: tests red, waiting for the review, 2026-12-02. No product code (TW18): one stub only (section 4).
Design: Q651 (J), Q657, and Q663 (the answers of the user, 2026-12-02, to Q278-1 to Q278-6). Q663 changes Q657: a twin row from the bot is allowed. Q278-5 and Q278-6 (the PUT of release tags, the twin row and the missing target of its plain tag) go to slice 271, not to this slice. Rules: R-IK9, R-SG3, R-AP6, R-AP10, R-AP39, R-AP60, R-AP66, R-AP70, R-AP71, R-CV2.
Sources: `docs/slices/267-roc-releases-registry.md` section 9 (accepted), `docs/slices/277-safe-twins.md` (the client, Q277-12, Q277-16). Slice 267 is committed: `Id.compiler_id` (`packages/records/Id.roc:38`) and `sql/0005_compiler_lines.sql` (the leaf check) exist.

## 1. What changes in the Worker

| Rule | Today | After this slice |
| --- | --- | --- |
| Id of a compiler tag in a route | `Id.nightly_id` (a twin tag has no id: 400 or 422) | `Id.compiler_id` (a twin tag has the id plain + (2 << 59)) |
| R-AP6 `PUT /v1/toolchains/{tag}` | Twin tag: 422 `not-a-candidate`. A plain tag takes `-safe` assets (R-CV2 suffix check is `.tar.gz`) | Twin tag: rows, leaves, id of code 2. A plain tag never takes an asset that ends with `-safe.tar.gz` or `-safe.zip`. A twin tag takes `-safe` assets only, exactly one for each target |
| R-SG3 leaf of a twin | none | Group `roc-lang/nightlies:<target>`, version the `-safe` tag, hash `sha256:<hex>` (the trigger of `sql/0005_compiler_lines.sql` checks it) |
| R-AP66 bot rows | A twin tag: 400 "not a nightly tag" | A twin row is written as any `bot` row, with the twin id (Q663 (2)). A -safe tag with no id is 400 as any bad tag |
| R-AP39 `GET /v1/sweeps/{tag}` | A twin tag: 404 "no toolchain for the tag" | A twin tag: 404 `no sweep for a twin`, also when the twin has a `toolchains` row. The bot only builds no twin |
| R-AP60 `compilers` of the closure | A twin end is a missing end | A twin end is its id (the window of R-AP83 then holds the twin line) |
| R-AP70 hints | A twin row: 400 for the whole request | A twin row has the twin id. The SQL skips it as `unknown-nightly` when the twin has no `toolchains` row (R-CT14) |
| R-AP71 publish facts | A twin fact: 400 for the whole publish | A twin fact with a `toolchains` row of its own id is an `author` row of its own id. A twin fact with no such row, and a fact with a -safe tag that has no id (`0.1.0-rc1-safe`), are skipped. Plain facts as before. Each publish writes one log line with the count of skipped facts. The answer has no new member (Q663 (1)). Never a 400 for the whole publish |

The callers that move: `worker/ToolchainRoutes.roc:50`, `worker/CompatReadRoutes.roc:39`, `worker/lib/Compat.roc:89`, `:97`, `worker/lib/Hints.roc:82`, `worker/lib/Publish.roc:65`, `worker/lib/ClosureQuery.roc:242`. The text of the doc comments that name `nightly_id` changes with them.

Risk for the code agent: a twin id is above 2^53 (R-IK9, Registry 5.1 note). A bind of it must be text with `CAST(? AS INTEGER)`, and JSON that holds an id must carry it as text, or the id loses digits. The W2 cases use real twin ids, so they find a number bind.

## 2. Tests

Runs: `scripts/test.sh w0` (the new module is `worker/tests/unit/SafeTwinsTest.roc`, imported in `worker/tests/unit/w0.roc`), and `node worker/tests/run.mjs sf-put sf-twin` (W2, `W2_DIR` on a build). Twin ids in the tests were made with python, not with Roc.

State at the end of the test work: W0 18 red and the guards green, W2 5 of 5 red (section 3).

| Test | File | Rules | State | Why it fails now |
| --- | --- | --- | --- | --- |
| A publish fact of a twin has the twin id (plain, twin, twin of another build) | `SafeTwinsTest.roc:50` | R-AP71, R-IK9, Q657 | RED | `Publish.parse_body` uses `nightly_id`: 400 |
| `Publish.parse_body_counted`: twin facts kept, 0 skipped | `SafeTwinsTest.roc:58` | R-AP71, Q663 (1) | RED | stub `crash "todo"` |
| `parse_body_counted`: a -safe tag with no id (rc, bad date, bad sha, `-safe-safe`, `-safe`) is skipped and counted, the rest keeps its order | `SafeTwinsTest.roc:65` | R-AP71, Q663 (1) | RED | stub |
| `parse_body_counted`: a plain tag with no id, a bad target or result is 400, also after a skipped fact | `SafeTwinsTest.roc:79` | R-AP71 | RED | stub |
| `compilers` ends: twin and twin, plain and twin, a twin of a bad tag is a missing end | `SafeTwinsTest.roc:90, 97, 104` | R-AP60, R-AP83, R-IK9 | RED | `ClosureQuery.nightly_of` uses `nightly_id`: a missing end |
| A hint row of a twin has the twin id | `SafeTwinsTest.roc:115` | R-AP70, R-CT14, R-IK9 | RED | `Hints.row_of` uses `nightly_id`: 400 |
| A hint row with a -safe tag that has no id is kept by `parse` (4 rows, the first with its twin id); a plain bad tag is still 400 | `SafeTwinsTest.roc:122, 127` | R-AP70, R-CT14, Q663 (4) | RED (first), GUARD (second) | 400 for the whole request |
| A bot row of a twin has the twin id, after a plain row too | `SafeTwinsTest.roc:136` | R-AP66, Q663 (2) | RED | 400 "not a nightly tag" |
| A twin of a bad tag in a bot row is 400, the first bad row is the answer | `SafeTwinsTest.roc:142` | R-AP66 check 6 | GUARD | Passes now and must still pass |
| A sweep of a twin is 400 `a twin has no sweep` (also after a twin row); a twin of a bad tag stays 400 | `SafeTwinsTest.roc:148` | R-AP66 check 6, R-MX4, Q663 (4) | RED | Text "is not a nightly tag" |
| A plain sweep is accepted with its id | `SafeTwinsTest.roc:156` | R-MX4 | GUARD | Passes now |
| Step 1 of R-AP57 from the tag: twin, plain, bad texts | `SafeTwinsTest.roc:164, 166, 168` | R-AP57, R-IK9 | RED | `Toolchains.start_compiler` is `crash "todo"` |
| `candidates`: twin tag with `-safe` assets (5 rows) | `SafeTwinsTest.roc:199` | R-CV2, Q657 | GUARD | Passes now (the suffix `.tar.gz` also matches) |
| `candidates`: twin tag with plain assets only is `no_candidate` | `SafeTwinsTest.roc:205` | R-CV2, Q657 | RED | Today the plain assets are taken |
| `candidates`: plain tag with `-safe` assets only is `no_candidate` | `SafeTwinsTest.roc:208` | R-CV2, Q657 | RED | Today the `-safe` assets are taken |
| `candidates`: plain tag with both kinds takes the plain ones; twin tag with both takes the `-safe` ones | `SafeTwinsTest.roc:211, 217` | R-CV2, R-AP57 step 6 | RED | Today 2 assets for each target: no row |
| `candidates`: 2 `-safe` assets for one target of a twin: that target has no row | `SafeTwinsTest.roc:223` | R-AP57 step 6, R-CV2 | GUARD | Passes now |
| `leaf_of` of a twin tag, `release_url` of a twin tag | `SafeTwinsTest.roc:230, 233` | R-SG3, R-SG8, R-PU8 | GUARD | The functions have no id |
| W2 `toolchains/sf-put-twin`: PUT twin (201, 5 rows, id code 2, 5 leaves in `roc-lang/nightlies:<target>`), PUT again (200, no GitHub call), PUT plain of the same build (own 5 rows), list with a target has both | `worker/tests/cases/toolchains/sf-put-twin/` | R-AP6, R-AP57, R-SG3, R-SG8, R-IK9 | RED | 422 for the twin tag, no D1 call |
| W2 `toolchains/sf-put-asset-rules`: twin tag with plain assets only 422; plain tag with `-safe` assets only 422; plain tag with both: plain rows; twin tag with both and 2 `-safe` assets for one target: 4 rows | `worker/tests/cases/toolchains/sf-put-asset-rules/` | R-CV2, R-AP57 step 6, Q657 | RED | The plain tag with `-safe` assets only is 201 today (run: it wrote 5 rows of `-safe` assets under the plain id); the twin tags are 422 |
| W2 `compat/sf-twin-bot-rows` (renamed from `sf-twin-bot-refused`): bot rows of a plain nightly and of its twin (with a `toolchains` row) are 201 and written as 2 `bot` rows with their own ids; `GET /v1/sweeps/<twin tag>` is 404 `no sweep for a twin` with a twin row and with none (D1 calls of the 2 reads are not fixed); a `sweep` member with a twin tag is 400 (no D1 call); a bot row of a twin with no `toolchains` row is written, 201 (Q278-8) | `worker/tests/cases/compat/sf-twin-bot-rows/` | R-AP10, R-AP66, R-AP39, R-AP67, Q663 (2), (4) | RED | 400 for both twin rows (text "not a nightly tag"); sweep details differ |
| W2 `hints/sf-twin-hints`: twin row with a `toolchains` row is written as a hint of its own id; twin row with no row (while the plain row exists), `0.1.0-rc1-safe` and a twin of a bad date are skipped `unknown-nightly` with their row index, 201; request 2 with a plain bad tag is 400 | `worker/tests/cases/hints/sf-twin-hints/` | R-AP70, R-CT14, R-RE12, Q657 | RED | 400 for the whole request |
| W2 `publish/sf-twin-facts`: publish with a plain fact (no row), a twin fact with a row, a twin fact with no row, `0.1.0-rc1-safe`: 201, 2 `author` rows (plain id, twin id), 2 skipped, one log line `{"level":"info","msg":"publish facts skipped","count":2}` (the text is a proposal, TW24) | `worker/tests/cases/publish/sf-twin-facts/` | R-AP71, R-AP8, R-RE13, Q663 (1) | RED | 400 for the whole publish; no log line |

Release tags are slice 271 (Q663 (3)). Until then a release tag (`0.1.0`) and a release twin (`0.1.0-safe`) behave as today. Today (git HEAD) every route used `Id.nightly_id`, so both were "not a nightly tag"; Q663 (1) and (4) change only the -safe text in a publish and a hint (skipped, not 400).

| Test | File | Rules | State | Why it fails now |
| --- | --- | --- | --- | --- |
| Bot rows with `0.1.0` and `0.1.0-safe`: 400 "not a nightly tag" | `SafeTwinsTest.roc:244` | R-AP66 check 6, Q663 (3) | RED | `Id.compiler_id` gives them ids |
| Sweep with `0.1.0` or `0.1.0-safe`: 400 | `SafeTwinsTest.roc:254` | R-AP66, R-MX4 | GUARD | Passes |
| Publish: `0.1.0` is 400, `0.1.0-safe` is skipped and counted | `SafeTwinsTest.roc:260` | R-AP71, Q663 (1), (3) | RED | Both get ids |
| Hint: `0.1.0` is 400, `0.1.0-safe` is kept for the SQL skip | `SafeTwinsTest.roc:267` | R-AP70, Q663 (3), (4) | RED | `0.1.0` gets an id |
| `compilers` ends `0.1.0`, `0.1.0-safe` are missing ends | `SafeTwinsTest.roc:273` | R-AP60, Q663 (3) | RED | Both get ids |
| `start_compiler("0.1.0")` and `("0.1.0-safe")` are `Refuse(not_nightly)` | `SafeTwinsTest.roc:279, 281` | R-AP57 step 1, Q663 (3) | RED | Both get ids |

Fix of 2 test defects (TW18): `compat/sf-twin-bot-rows` has `expect/github.log` with the JWKS line; `hints/sf-twin-hints` has the line `GET https://api.github.com/repos/roc-talon/talon/tags?per_page=100`.

The fixtures of the W2 cases are made by `research/slice-278-fixtures/gen.py` (run from the repo root). The log line of a publish is a proposal for the review (TW24): level `info`, message `publish facts skipped`, member `count` (a number, 0 when none is skipped).

## 3. Red results

| Command | Result |
| --- | --- |
| `roc test worker/tests/unit/w0.roc` (nightly-2026-11-27-f79ae91, capped) | 941 tests, 909 passed, 32 failed: 18 in `SafeTwinsTest.roc` (all red for the reasons of the table), the rest in `AlertTest.roc` (slice 280) |
| `W2_DIR=.work/worker/4007408760-723928 node worker/tests/run.mjs sf-put sf-twin` (capped) | 0 passed, 5 failed, for the reasons of the table |

## 4. Stub

| File | Stub | Note |
| --- | --- | --- |
| `worker/lib/Publish.roc` | `parse_body_counted : List(U8) -> Try({ url : Str, facts : List(Publish.Fact), skipped : U64 }, ClosureQuery.Reject)`, `crash "todo"` | Q663 (1): a fact with a -safe tag that has no id is dropped and counted. The code agent replaces `parse_body` with it. The skip of a twin with no `toolchains` row needs D1, so it is in the route and the SQL (W2 only) |
| `worker/lib/Toolchains.roc` | `start_compiler : Str -> [Refuse(Problem), ReadRows(I64)]`, `crash "todo"` | The code agent replaces `start` with it (the route calls it with the tag). `not_nightly` keeps its text for a tag with no compiler id (existing W2 cases `pu-not-candidates`) |

## 5. Questions (TW17) and answers

| Id | Question | Answer (Q663, the user, 2026-12-02) | Tests |
| --- | --- | --- | --- |
| Q278-1, Q278-2 | What is "a Worker that does not know a twin id", and where is the count? | Skip both: a twin fact whose twin has no `toolchains` row, and a fact with a -safe tag that has no id. Plain facts as before. One log line per publish with the count. No new member in the answer | `publish/sf-twin-facts`, `SafeTwinsTest.roc:58, 65, 79` |
| Q278-3 | The bot refusal on codes 2 and 3 | Changed: a twin row from the bot is allowed and written as any `bot` row | `compat/sf-twin-bot-rows`, `SafeTwinsTest.roc:136` |
| Q278-4 | `GET /v1/sweeps/<twin tag>` | 404 `no sweep for a twin`, also with a `toolchains` row | `compat/sf-twin-bot-rows` |
| Q278-5, Q278-6 | `PUT` of release tags (`0.1.0`, `0.1.0-safe`); the twin row is not a missing target of its plain tag | Out of 278, in slice 271 | none |

Answered later (Q663 part 4, the user, 2026-12-02):

| Id | Answer | Tests |
| --- | --- | --- |
| Q278-7 | A twin tag in the `sweep` member of `POST /v1/compat` is 400 (a twin has no sweep) | `SafeTwinsTest.roc:148`, `compat/sf-twin-bot-rows` request 4 |
| Q278-8 | Corrected: a twin bot row is accepted as a plain row is, also with no `toolchains` row of the twin. The bot builds no twin, and the registry accepts twin rows so that people can contribute them | `compat/sf-twin-bot-rows` request 5 |
| Q278-9 | A hint with a -safe tag that has no id is skipped and counted, as in a publish | `SafeTwinsTest.roc:122`, `hints/sf-twin-hints` request 1 |

Proposals for the review (TW24 or open details that Q663 does not give):

| Item | Proposal in the tests |
| --- | --- |
| The `detail` of the twin sweep 400 | `the nightly <tag> of the sweep is a -safe twin: a twin has no sweep` |
| Q278-9 skip of a hint | `unknown-nightly` with the index of the row in the body. `Hints.parse` keeps the row, so the index is right; the code agent chooses how the row has no `toolchains` row |
