# 271 The listing cron and release ids in every route (registry Worker)

Phase: P2. Status: tests red, waiting for the review, 2026-12-02 (second pass after Design Q670). No product code (TW18): stubs only (section 5).
Design: Q670 (the answers to the questions of this file), Q651 (H) (I), Q657, Q663 (1) (3) (4); slice 267 section 7 (the switches and their order); CLI answer RQ16 (b) (`269a-release-lines-and-ids.md` section 14).
Rules: R-IK9, R-AP10, R-AP39, R-AP60, R-AP66, R-AP70, R-AP71, R-AP83, R-CT14, R-PU7, R-PU35, R-PU36, R-PU37.
Partner slice: 268 (`268-release-rows.md`): the steps that turn one tag into rows. The cron of this slice calls them.

## 1. Goal

| Part | What | Source |
| --- | --- | --- |
| 271a | Every route takes the ids of R-IK9 codes 1 and 3: `ClosureQuery.nightly_compiler_id` (the guard "until 271") goes, and each caller uses `Id.compiler_id` | R-IK9, Q663 (3), RQ16 (b) |
| 271b | A cron of the Worker lists the compilers by itself, each line behind its own switch | Q651 (H), slice 267 section 7 |
| 271c | The PUT right of the bot can be turned off (step 3 of the switch order) | slice 267 section 7 |

The order of the live steps (slice 267 section 7; each step only with the OK of the user):

```mermaid
flowchart LR
    D["deploy: both switches off"] --> N["nightly listing on;<br/>watch one nightly"]
    N --> B["bot PUT right off:<br/>BOT_PUT=off (Q271-2 (a))"]
    B --> R["release listing on"]
```

## 2. Rules (what the design fixes)

| # | Behaviour | Source | Today |
| --- | --- | --- | --- |
| C1 | A bot row, a hint row and a publish fact with `0.1.0` or `0.1.0-safe` have their ids (codes 1 and 3) | R-IK9, Q663 (3), RQ16 (b) | 400 `not a nightly tag` (bot row, hint, publish `0.1.0`); skipped (publish `0.1.0-safe`) |
| C2 | A `compilers` end `0.1.0` or `0.1.0-safe` is an end with its id (the window then follows R-AP83) | R-AP60, R-AP83 | a missing end |
| C3 | A sweep member with a release twin is 400 (a twin has no sweep) | Q663 (4) | 400 with the text `not a nightly tag` |
| C4 | The Worker never answers 400 to a whole publish for a release fact that tln sends (tln sends `X.Y.Z` facts with no list check) | RQ16 (b), the condition of Q657 | 400 |
| C5 | The cron lists nightlies when the nightly switch is on, and releases when the release switch is on. Both are off after the deploy | Q651 (H), slice 267 section 7 | no cron |
| C6 | The cron uses the steps of slice 268: D-DONE (120 minutes; added rows for 7 days), D-ASSET, D-LEAF | Q651 (B), slice 267 section 7 | |
| C7 | A third setting `BOT_PUT`: `off` makes the PUT of the bot 403; the other rights of the bot stay | Q670 (Q271-2 (a)) | no setting |
| C8 | A failed list read of one line: one log line, the other line goes on, the run is ok | Q670 (Q271-4 (a)) | no cron |
| C9 | A release fact with no row, and an `X.Y.Z` text with no id, are skipped and counted in a publish (a hint row of such a text is skipped by the SQL), never a 400 | Q670 (Q271-5 (a), Q271-6 (a)) | 400 |
| C10 | `GET /v1/sweeps/0.1.0` as for a nightly | Q670 (Q271-7 (a)) | 404 |
| C11 | The cron lists no release twin (code 3) | Q670 (Q268-2 (a)) | |

## 3. Decisions and proposals in the tests

The questions of the first pass are answered by Design Q670 (section 6). What is still a proposal of the test agent (TW24 or a detail that Q670 does not give) is marked "proposal".

| Item | Rule in the tests | Tests |
| --- | --- | --- |
| Q271-1 (a) the switches | `NIGHTLY_LISTING`, `RELEASE_LISTING` (vars). On only for the exact text `on`; missing or another text is off (`ReleaseCron.switch_on`) | `ReleaseCronTest.roc:59, 61`, the cron cases |
| Q271-2 (a) `BOT_PUT` | The bot loses its PUT right only for the exact text `off` (proposal: `OFF`, `no`, a missing setting keep the right, `Toolchains.bot_put_on`). The 403 comes after the token check (a request with no token is still 401), with no D1 call and no GitHub read. Text (TW24, proposal): `the PUT of toolchains is turned off: the registry lists the compilers by itself` | `ReleaseCronTest.roc:129, 131`, W2 `toolchains/bp-bot-put-off` |
| Q271-3 (a) the cron | Its own cron expression `1-59/5 * * * *`. One run: for each line that is on, ONE read of `GET https://api.github.com/repos/<repo>/releases?per_page=30` with the App token; the assets come from the list body (no read for each tag: proposal); the tags of the line (`ReleaseCron.due_tags`: an id of the line, code 0 or 2 for nightlies, code 1 only for releases, not a draft, not a prerelease) oldest first (proposal); for each: the steps 2, 6, the age and 7 of slice 268 | `ReleaseCronTest.roc:65` to `:100`, `cron/rc1` to `rc4` |
| Q271-4 (a) | A list read that fails: one log line (proposal: `{"level":"warn","msg":"listing read failed","repo":<repo>,"status":<status>}`), the other line goes on, the run is `ok`. The nightlies are read first (proposal) | W2 `cron/rc4-list-fails` |
| Q271-5 (a) | A release fact (code 1) or a release twin fact (code 3) whose id has no `toolchains` row is skipped and counted, as a twin fact (Q663 (1)). A nightly fact (code 0) stays as before (written with no row, slice 115a). `Publish.keep_known` and `Publish.twin_ids_json` take codes 1, 2 and 3 | `ReleaseCronTest.roc:30` to `:39`, W2 `publish/rl-release-facts` |
| Q271-6 (a) | A text of 3 groups of decimal digits with no id (`4096.0.0`, `0.8192.0`, `0.0.33554432`, `01.1.0`: the form is a proposal) is skipped and counted in a publish; a hint row with it is kept by the parse and skipped by the SQL as `unknown-nightly`. `v0.1.0`, `0.1`, `0.1.0-rc1` stay 400 | `ReleaseCronTest.roc:109, 115, 124`, W2 `publish/rl-release-facts` (count 3) |
| Q271-7 (a) | `GET /v1/sweeps/0.1.0` gives the answer of a nightly with the same data; `0.1.0-safe` is 404 `no sweep for a twin` | W2 `compat/rl-release-sweep` |
| Sweep member of a release | `0.1.0` in the `sweep` member is accepted with its id (Q271-7) | `SafeTwinsTest.roc:256` |
| Run result | A cron run with both switches off is `ok` with no GitHub read | `cron/rc1-switches-off` |

## 4. Tests

Runs: `roc test worker/tests/unit/w0.roc` (capped), and `W2_DIR=<build> node worker/tests/run.mjs rc1- rc2- rc3- rc4- rl-release bp-bot` (W2). The W2 fixtures are made by `research/slice-268-271/gen.py`.

| Test | File | Rules | State | Why it fails now |
| --- | --- | --- | --- | --- |
| A bot row with `0.1.0`, and with `0.1.0-safe` after a plain row: their ids | `SafeTwinsTest.roc:249` | R-AP66 check 6, R-IK9, Q663 (3) | RED | 400 `not a nightly tag` |
| Sweep `0.1.0` accepted with its id; sweep `0.1.0-safe` is 400 `a twin has no sweep` | `SafeTwinsTest.roc:256` | R-AP66, R-MX4, Q663 (4), Q271-7 | RED | 400 `not a nightly tag` for both |
| Publish: `0.1.0` and `0.1.0-safe` are facts with their ids, 0 skipped by the parse | `SafeTwinsTest.roc:264` | R-AP71, RQ16 (b) | RED | 400 for `0.1.0`; `0.1.0-safe` skipped |
| Hint: `0.1.0-safe` and `0.1.0` have their ids | `SafeTwinsTest.roc:272` | R-AP70, R-CT14, RQ16 (b) | RED | 400 |
| `compilers` ends `0.1.0` and `0.1.0-safe`: their ids | `SafeTwinsTest.roc:278` | R-AP60, R-AP83 | RED | missing ends |
| `keep_known`: release and release twin facts with no row are skipped and counted; nightly facts stay | `ReleaseCronTest.roc:30, 36` | Q271-5 (a), Q663 (1) | RED | a code 1 fact is kept (only codes 2 and 3 count as twins) |
| `twin_ids_json`: codes 1, 2, 3, each once | `ReleaseCronTest.roc:39` | Q271-5 (a) | RED | code 1 is left out |
| Hint `0.1.0-rc1` and `v0.1.0` are 400 | `ReleaseCronTest.roc:46` | R-AP70 | GUARD | passes |
| Hint `0.1.1` (a release with no row) is kept with its id for the SQL skip | `ReleaseCronTest.roc:55` | R-AP70, R-CT14 | RED | 400 |
| `switch_on` | `ReleaseCronTest.roc:59, 61` | Q271-1 (a) | RED | stub |
| `list_url` of both lines | `ReleaseCronTest.roc:65, 67` | Q271-3 (a) | RED | stub |
| `due_tags` of both lines: the line, no code 3, drafts, prereleases, no id, oldest first; empty | `ReleaseCronTest.roc:73, 88, 100` | Q271-3 (a), Q268-2 (a), R-IK9, R-AP57 step 4, Q650 D3 | RED | stub |
| Publish: `4096.0.0`, `0.8192.0`, `0.0.33554432`, `01.1.0` skipped and counted (4), the nightly and `0.1.0` stay | `ReleaseCronTest.roc:109` | Q271-6 (a), R-AP71 | RED | 400 for the whole publish |
| Publish: `v0.1.0`, `0.1`, `0.1.0-rc1` stay 400 | `ReleaseCronTest.roc:115` | R-AP71 | GUARD | passes |
| Hint `4096.0.0` is not a 400 (1 row kept) | `ReleaseCronTest.roc:124` | Q271-6 (a), R-AP70 | RED | 400 |
| `bot_put_on`: off only for `off` | `ReleaseCronTest.roc:129, 131` | Q271-2 (a) | RED | stub |
| W2 `publish/rl-release-facts`: a nightly fact (no row), `0.1.0` (row), `0.1.1` and `0.1.0-safe` (no row), `4096.0.0` (no id): 201, 2 `author` rows (nightly id, release id), 3 skipped, one log line `count` 3 | `worker/tests/cases/publish/rl-release-facts/` | R-AP71, R-AP8, R-RE13, R-IK9, RQ16 (b), Q271-5 (a), Q271-6 (a) | RED | 400 for the whole publish |
| W2 `toolchains/bp-bot-put-off`: `BOT_PUT=off`: the bot PUT is 403 `forbidden` with 0 D1 calls; PUT with no token 401; `GET /v1/toolchains` 200; the bot POST of `/v1/compat` still 201 | `worker/tests/cases/toolchains/bp-bot-put-off/` | R-AP6, R-PU7, R-TP7, R-AP66, Q271-2 (a) | RED | 200 for the bot PUT (the tag has rows), 1 D1 call |
| W2 `compat/rl-release-sweep`: `GET /v1/sweeps/0.1.0` gives the body of `compat/ap39-sweeps` request 1 (the same data, the nightly made `0.1.0`); `0.1.1` with no row: 404 `no toolchain for the tag 0.1.1`; `0.1.0-safe`: 404 `no sweep for a twin` | `worker/tests/cases/compat/rl-release-sweep/` | R-AP39, R-MX4, R-MX11, R-IK9, Q271-7 (a) | RED | 404 for `0.1.0`; the twin gets `no toolchain for the tag 0.1.0-safe` |
| W2 `cron/rc1-switches-off`: the cron `1-59/5 * * * *` with no switch: `ok`, no GitHub read, no row | `worker/tests/cases/cron/rc1-switches-off/` | R-PU35, Q271-1 (a), Q271-3 (a) | RED | no such cron |
| W2 `cron/rc2-nightly-listing`: `NIGHTLY_LISTING=on`: one list read of `roc-lang/nightlies`; rows and leaves for the nightly, then its twin; none for a young nightly (30 min), a prerelease, `0.1.0`; no read of `roc-lang/roc`. A second run 5 min later: one list read, nothing new | `.../cron/rc2-nightly-listing/` | R-AP57, R-SG3, R-SG8, R-IK9, D-DONE, Q271-1, Q271-3 | RED | no such cron |
| W2 `cron/rc3-release-listing`: `RELEASE_LISTING=on`: one list read of `roc-lang/roc`; 5 rows of `0.1.0` with leaves `roc-lang/roc:<target>`; none for `0.1.0-RC2` (prerelease) and `0.1.0_RC1` (no id); `GET /v1/toolchains` has the 5 rows | `.../cron/rc3-release-listing/` | R-AP57, R-SG3, D-ASSET, R-AP5, Q271-1, Q271-3 | RED | no such cron |
| W2 `cron/rc4-list-fails`: both switches on; the nightlies list is 502: one log line, the release line still lists 0.1.0 (5 rows), the run is `ok` | `.../cron/rc4-list-fails/` | R-PU35, R-PU37, Q271-4 (a) | RED | no such cron |

### 4.1 Old tests that change (the guards of slice 278, `SafeTwinsTest.roc` from line 235)

Slice 278 had 7 guards that keep release tags out of each route until this slice (Q663 (3)). Each one is changed in place, not deleted; the comment above each one says what it was.

| Line (now) | Was (slice 278) | Now |
| --- | --- | --- |
| 249 | bot rows `0.1.0`, `0.1.0-safe`: 400 `not a nightly tag` | their ids |
| 256 | sweep `0.1.0`, `0.1.0-safe`: 400 (guard) | `0.1.0` accepted with its id; `0.1.0-safe` 400 `a twin has no sweep` |
| 264 | publish `0.1.0` 400; `0.1.0-safe` skipped and counted | both facts with their ids, 0 skipped by the parse (the row check is after the parse) |
| 272 | hint `0.1.0` 400; `0.1.0-safe` kept | both kept with their ids |
| 278 | `compilers` ends `0.1.0`, `0.1.0-safe`: missing ends | their ids |
| 284, 286 | `start_compiler` of `0.1.0`, `0.1.0-safe`: 422 | `ReadRows(<id>)` (slice 268; the switch is `start_put`) |

In the first pass `ReleaseCronTest.roc` expected `0.1.1-safe` in `due_tags(Releases, ..)`; Q268-2 (a) removes it (the test now expects `["0.1.0", "0.1.1"]`).

## 5. Stubs

| File | Stub |
| --- | --- |
| `worker/lib/ReleaseCron.roc` (new, in `worker/lib/main.roc`) | `Line : [Nightlies, Releases]`, `Listed : { tag, draft, prerelease }`, `switch_on`, `list_url`, `due_tags`, each `crash "todo"` |
| `worker/lib/Toolchains.roc` | `bot_put_on : Try(Str, [NotFound]) -> Bool`, `crash "todo"` |

The route changes of 271a need no stub: the functions exist (`Publish.parse_body_counted`, `keep_known`, `twin_ids_json`, `Hints.parse`, `Compat.parse_post`, `ClosureQuery.parse`, `CompatReadRoutes.sweep!`).

## 6. Questions and answers

All answered by the user, 2026-12-02 (Design Q670): each recommendation.

| Id | Question | Answer (Q670) | Tests |
| --- | --- | --- | --- |
| Q271-1 | The switches as settings | (a) `NIGHTLY_LISTING`, `RELEASE_LISTING`, on for `on` | `ReleaseCronTest.roc:59, 61`, cron cases |
| Q271-2 | "The PUT right of the bot off": how? | (a) a third setting `BOT_PUT`; `off` makes the bot PUT 403 | `ReleaseCronTest.roc:129, 131`, `bp-bot-put-off` |
| Q271-3 | The cron | (a) its own expression every 5 min, one list read (`per_page=30`) for each line that is on. The 4th cron expression must fit the cron limit of the account (to check before the deploy) | `ReleaseCronTest.roc:65` to `:100`, `rc1` to `rc4` |
| Q271-4 | A list read that fails | (a) one log line, the other line goes on, the run is `ok` | `rc4-list-fails` |
| Q271-5 | A release fact with no `toolchains` row | (a) skipped and counted | `ReleaseCronTest.roc:30` to `:39`, `rl-release-facts` |
| Q271-6 | An `X.Y.Z` text with no id | (a) skipped and counted | `ReleaseCronTest.roc:109` to `:124`, `rl-release-facts` |
| Q271-7 | `GET /v1/sweeps/0.1.0` | (a) as a nightly | `rl-release-sweep`, `SafeTwinsTest.roc:256` |

Slice 270 (the bot) must read `GET /v1/toolchains` in place of the PUT once `BOT_PUT` is `off`.

Design text to change at the close: R-AP66 check 6, R-AP70, R-AP71 (release ids, Q271-5, Q271-6), R-AP39, R-AP6 (the 403 of `BOT_PUT`), R-PU35 (the new job in the table of scheduled jobs), R-PU7 (the bot PUT), R-WH14 (the settings `NIGHTLY_LISTING`, `RELEASE_LISTING`, `BOT_PUT`).

## 7. Red results

See section 8 of `268-release-rows.md`: the same runs cover both slices.
