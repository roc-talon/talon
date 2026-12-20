# Slice 321: ratings of packages

Status: design and red tests (2026-12-20), for the human review. No code. Not deployed. All new design text in this file is a proposal: DESIGN*.md does not change until the review. Next free ids when this was written: Design Q729, site rules S-67 and S-78 and on.

Problem: the user asked (2026-12-20) for "a system of user rating which affects 2 orders: relevance and name", and "later we will add more providers than github, so structure the implementation accordingly". The answers of the user:

| Question | Answer |
| --- | --- |
| What is a rating? | One like for each user |
| Name sort? | The rating decides only between packages with the same repo name ("Same repo name only") |
| Providers? | Outside sources of ratings: the count of likes that a provider has for the repository. Now GitHub (`stargazers_count`); GitLab stars and others later. Users do not sign in and do not rate on the Talon website |
| Newest? | It does not change |

## 1. Scope

| Slice | In scope | Out of scope |
| --- | --- | --- |
| 321a (registry Worker) | The pure provider part (`worker/lib/Rating.roc`), the table `repo_ratings` (migration 0010), the write in the reconcile, the delete in the withdraw, the member `ratings` of `GET /v1/repos`, the reader of `packages/records/About.roc` | A second provider, a rating route, a history of counts |
| 321b (website) | `Meta.ratings`, the one number (S-78), Relevance and Name (S-25, S-27), the rating text on the card and the package page (S-79) | Newest (no change), a sort "most stars", a filter |

321b can deploy only after 321a (it reads `ratings`). The reader takes a missing `ratings` as `[]` (A6), so the order of deploys cannot break the website.

## 2. Rules

The ids A1 to A8 are local to this slice. The site rules S-67, S-78 and S-79 go into the rule tables of `site/lib/Catalog.roc` and `site/lib/Words.roc` (done, as proposals); S-25 and S-27 change in `site/lib/Search.roc` (done, as proposals).

| Id | Rule | Design |
| --- | --- | --- |
| A1 | A provider is a tag of `Rating.Provider` (`[GitHub]` now). Its name in D1 and in the API is lower-case text: `github`. The provider set is open, so the name is text, not an integer code (a deviation from R-IK7, which is for closed sets) | R-IK7 |
| A2 | `Rating.count_of(GitHub, body)`: the top-level member `stargazers_count` of the body of `GET /repositories/{id}` (the answer that the reconcile reads already; no more GitHub requests). A whole number from 0 to 4,294,967,295 (U32). No JSON object, no member, `null`, another type, negative, a fraction, a larger number: no count (`Err(None)`). 0 is a count | R-MD7 |
| A3 | The table `repo_ratings (repo, provider, count, time)`: one row for each repository and provider. `count` is 0 or more. A second provider is a row: no schema change | R-RE28 |
| A4 | The reconcile (public 200 answer, `Stale`): one upsert for the name `F` of the answer, after the identity statements, beside `about_stmts`. An equal count writes nothing; `time` is the time of the last change. No count: no statement, the row stays (a fault of the member never fails the pass). A 304: no write. Rename: the row of `F` is written; the row of the old name stays (as Q312-5), is not served and goes with the withdraw. Withdraw (404, private, internal, the job `privatized`): `withdraw_stmts` deletes all rows of the repository id, all providers, all names | R-MD7, R-PU24, R-PU33, R-TP18 |
| A5 | Each item of `GET /v1/repos` has the last member `ratings`: `[{"provider":"github","count":12}]`. Sorted by provider in byte order, `[]` for none, never left out. The route still makes ONE D1 call. A provider that this Worker does not write is given as it is | R-AP84, R-AP41 |
| A6 | The reader (`About.decode_page`): `ratings` is the one member that can be missing (then `[]`): a Worker of before 321a, or an old answer in a cache, does not send it. A wrong `ratings` (`null`, not a list, no `provider`, no `count`, a count that is text, negative or a fraction) is `BadJson` (R-AP51). An unknown provider is kept. Old readers ignore the new member (R-AP44) | R-AP51, R-AP44 |
| A7 | An item exists only for an active repository with a `repo_about` row (no change). A rating with no `repo_about` row is not served | R-AP84 |
| A8 | Migration 0010 makes the table and sets every `repo_checks.repo_etag` to NULL one time (as 0008), so that the next pass of each repository is a 200 that has the count | R-MD7 |
| S-67 | `Meta.ratings` of a package: the ratings of its repository (also for a prefixed package). `apply_about` fills it as the texts: `Ok(items)` is the truth (no item: `[]`), `Err(Failed)` changes nothing. The catalogue JSON keeps it; an old catalogue text with no `ratings` is read with `[]` | (new) |
| S-78 | The one number for the orders: the sum of the counts of all providers. No rating is 0 | (new) |
| S-25 | Relevance: rank; main package before its prefixed packages; **rating high to low**; newest; key | (changed) |
| S-27 | Newest: no change. Name: the name with no owner, in lower case, as the 3 parts (repo with no leading `roc-`, repo, shown part; main package first), then the rating high to low, then key | (changed) |
| S-79 | `Words.rating_text`: `12 GitHub stars`, `1 GitHub star`. 0, no rating, and a provider that the site has no words for: no text. The card (`Api.Card.rating`) shows it; the package page shows it as a fact only when there is a text | (new) |

Abuse: GitHub stars can be bought. We accept it: the rating only breaks ties inside one rank of the text match (and inside the same name), so bought stars cannot lift a package above a better match.

## 3. Data flow

```mermaid
flowchart LR
  G["GET /repositories/{id}<br/>(reconcile, one read)"] -->|"200 body"| R["Rating.count_of (pure)<br/>stargazers_count"]
  R -->|"count differs"| T["repo_ratings<br/>(repo, provider)"]
  W["withdraw_stmts"] -->|"DELETE by repository id"| T
  T --> A["GET /v1/repos<br/>member ratings, 1 D1 call"]
  A --> C["site cron: apply_about<br/>Meta.ratings (S-67)"]
  C --> S["Search: S-78 sum<br/>Relevance, Name"]
  C --> K["card and page text (S-79)"]
```

A second provider later: a new tag in `Rating.Provider`, its name, the read of its answer, and the call that gets that answer. The table, the API and the website do not change (the website needs only a word for its label, S-79).

## 4. Storage

| Option | What | Verdict |
| --- | --- | --- |
| T1 | `CREATE TABLE repo_ratings (repo INTEGER NOT NULL, provider TEXT NOT NULL, count INTEGER NOT NULL CHECK (count >= 0), time INTEGER NOT NULL, PRIMARY KEY (repo, provider)) STRICT, WITHOUT ROWID` | **Proposed.** A new provider is a row. 4 columns (far under the limit of 10 fields of a row record). `repo` is the id of the lower-case name, as `repo_about` |
| T2 | A column `stars` on `repo_about` | Not proposed: a second provider needs a migration, and the texts and the count change at other times |
| T3 | Provider as an integer code with a code table | Not proposed: an open set; the text is the same in D1 and on the wire |

`time` is the time of the last change, as `repo_about.time`. It is not served now.

## 5. Cost and the ETag

| Item | Effect |
| --- | --- |
| GitHub requests | None more: the count is in the answer that the reconcile reads. But a star changes the body, so the ETag changes and the next pass is a 200 (counted) in place of a 304 (not counted). At most 1 counted request for each repository and pass: 53 active repositories, 1 h interval (24 h with the App), limit 5000 an hour |
| D1 | One row write for each changed count. An equal count writes nothing |
| Website | A changed count changes the answer of `GET /v1/repos`, so the cron writes the catalogue to KV more often (at most one time for each run, as now) |
| First values | Migration 0010 sets `repo_etag` to NULL. ~53 more 200 answers in the first passes |

Evidence (not complete): a poll of a public repository every 30 s for 9 minutes (`If-None-Match`) gave 200, then 304 only, and the 304 answers did not use the rate limit. No star changed in that time, so "a star changes the ETag" was not seen live. It follows from the GitHub ETag, which covers the body.

## 6. Deploy order (each step needs the user's OK)

1. Migration 0010 (before the Worker: the new withdraw and reconcile batches refer to the table; a batch with an unknown table fails).
2. The 321a Worker.
3. A re-scan, only for active repositories that have no rating yet (the old Worker can set `repo_etag` again between steps 1 and 2): `UPDATE repo_checks SET repo_etag = NULL, next_check_at = <now> WHERE repo IN (SELECT repo FROM repos WHERE state = 0) AND repo NOT IN (SELECT repo FROM repo_ratings)`. As the re-scan of slice 312 section 4. About 100 GitHub requests.
4. The 321b website.

## 7. Effect on live data (2026-12-20)

Script: `research/search-rank/ratings.py` (read only; one `gh api` read for each repository, only when the stars file is missing). 88 packages, 53 active repositories, 70 packages whose repo starts with `roc-`. Most stars: basic-cli 128, joy 122, basic-webserver 114, roc-ray 87, roc-wasm4 70, roc-parser 36. 18 repositories have 0.

Two orders were compared: A (rank, rating, main, newest) and B (rank, main, rating, newest, proposed).

| Word | Change with B |
| --- | --- |
| sql, json, random, parser, sqlite | No change |
| http | In rank 7: basic-cli, joy, basic-webserver, roc-parser, cloudflare-workers (now: cloudflare-workers, basic-cli, roc-parser, joy, basic-webserver). A also puts 2 prefixed roc-ray packages above roc-parser |
| html | basic-webserver (114) goes up, before roc-parser (36), roc-signals (12), basic-ssg (11) |
| cli | roc-pg (13) before roc-sendgrid (0); joy (122) before roc-signals (12) |

Over 413 words (168 with 2 or more results): A changes 59 orders (27 first places), B changes 42 (17). Different repositories in the top 5 (46 words): now 150, A 141, B 149. With A, in 10 words a prefixed package of a popular repository (kai/std, roc-ray/default) goes above a main package to the first place (config, text, tree, assets, sprite). So B is proposed: it keeps the variety of the results.

Name sort: today no name is shared by two owners, so the rating decides nothing yet. The visible change is that the list is not grouped by owner: it starts roc-ansi, roc-ascii, roc-base64, basic-cli, basic-ssg, basic-webserver (Q-321-2).

No search text, page 1 (24 items): now 6 repositories (17 items are boink packages of one repository). With Q-321-1 as recommended: 24 repositories.

## 8. Questions

| Id | Question | Recommendation |
| --- | --- | --- |
| Q-321-1 | Relevance with no search text (S-26) is Newest now. Must the rating change it? | Yes: the same order as with text when all ranks are equal (main, rating, newest, key). No special case. Page 1 shows 24 repositories in place of 6. The tests of a rated empty query are not written; the old S-26 tests stay until the answer |
| Q-321-2 | Name sort: is the name the literal repo (`roc-json` under "r") or the repo with no leading `roc-`? | With no leading `roc-` (then the full repo, then the shown part). 70 of 88 packages start with `roc-`; with the literal name most of the list is under "r". `json` and `roc-json` are side by side, but they are not the same name, so the rating does not decide between them. The tests carry this proposal |
| Q-321-3 | The one number with more providers: the sum, or the largest? | The sum (simplest; one person can count on two providers, accepted). Needed by the tests (S-78) |
| Q-321-4 | The text: `128 GitHub stars` on the card and as the fact "GitHub stars" on the package page; nothing for 0 | As written (proposal for the review; S-79). The template places are not tested by unit tests |
| Q-321-5 | The re-scan of step 3 (section 6): run it, or wait for the passes (up to 24 h with the App)? | Run it, after the user's OK |

## 8.1 Answers (the user, 2026-12-20 and 2026-12-21, Design Q729)

Accepted: the plan of sections 1 to 7, Q-321-2 (no leading `roc-` in the name order), Q-321-3 (the sum), Q-321-4 (the text), Q-321-5 (the re-scan after the deploy). Changed by the user: the website orders (S-25 to S-27). The order of section 2 (rank, main, rating) is replaced by this table:

| Choice | URL value | Order |
| --- | --- | --- |
| Popular (the default) | `popular` | Three groups by the rank of S-66: group 1 = ranks 1 to 5 (name, a module equal to the word with a tag or the description, tag), group 2 = ranks 6 and 7 (description, a module equal to the word only), group 3 = rank 8 (a module name starts with the word). Group 1 before group 2 before group 3. In each group: the rating high to low, then the rank, then the main package before its prefixed packages, then the name order (below). No search text: the rating high to low, then the name order (Q-321-1). |
| Relevance | `relevance` | The rank, then the main package before its prefixed packages, then the name order. The rating is not used. No search text: the name order. |
| Newest | `newest` | `published_at` high to low, then `key` (S-27, no change). |

The name order: the repository name with no leading `roc-` (ASCII lower case), then the full repository name, then `shown`, then `key`. The owner is not part of it.
The choices are shown in the order Popular, Relevance, Newest. `sort=name` (an old link) is Relevance. A missing or unknown value is Popular. The rating is the sum of the counts of all providers, 0 for none.
Reason (the user): Popular is the default and counts the popularity, but a package with a weak text match must not go up only for its rating; Relevance finds a package by its text, whatever its popularity. Group 3 is separate because a package that only has a module that starts with the word (`roc-ray` for `sql`) must not go above a package whose description has the word.

## 9. Tests

| Layer | Case | Checks |
| --- | --- | --- |
| W0 | `worker/tests/unit/RatingTest.roc` (new; in `w0.roc`): name; 0, 12, U32 max and max + 1; missing, null, text, bool, list, negative, fraction; a nested `parent` count; not JSON | A1, A2 |
| W0 | `packages/records/tests/AboutTest.roc`: encode with `ratings` (0, 2 providers), decode with an unknown provider, missing member (`[]`), 8 wrong forms (`BadJson`) | A5, A6 |
| W1 | `sql/tests/cases/schema/s12-repo-ratings` (new): 2 providers, a 64-bit id, the key, CHECK, STRICT, NOT NULL, the Worker upsert (equal, changed, new) | A3, A4 |
| W1 | `s13-repo-ratings-migration` (new): 0001 to 0009, rows, then the file 0010: only `repo_etag` NULL; `repos`, `repo_about` same; empty table | A8 |
| W2 | `reconcile/r321-write-200`: 12, 0, no member | A2, A4 |
| W2 | `reconcile/r321-changed-and-equal`: up, down, equal (time stays, though the texts change), 0 to 1, a gitlab row stays; a new count does not write `repo_about` | A3, A4 |
| W2 | `reconcile/r321-bad-count-keeps-row`: null, text, -1, 12.5, > 64 bits, missing: rows stay, the pass is a pass | A2, A4 |
| W2 | `reconcile/r321-304-no-write` | A4, A8 |
| W2 | `reconcile/r321-rename`: the row of the new name, the old row stays | A4 |
| W2 | `reconcile/r321-withdrawn-deleted`: 404, private, internal: all providers and the moved name go; a public one stays | A4 |
| W2 | `about/r321-ratings`: 2 providers sorted, `[]`, 0, missing and moved not shown, the ETag and 304, `after`, 1 D1 call | A5, A7 |
| Site | `SearchTest.roc` (slice 321 section): rating inside a rank, same rating, rank first, main first, sum, Newest same, Name with 3 owners, same name and rating, `json`/`roc-json`, prefixed names | S-25, S-27, S-78 |
| Site | `CatalogTest.roc` (S-67, S-78 section): apply, truth, failure, JSON, old text, sum | S-67, S-78 |
| Site | `WordsTest.roc`, `AboutChecks.roc` (card, home, search, page) | S-79 |

The W2 cases were made by `research/slice-321/gen321.py`, which copies the helpers of the slice 312 generator. Each expectation was proven with a throwaway implementation (all W0, W1, W2 and site tests passed), then the implementation was removed. 3 mutants of the throwaway were killed (upsert with no `WHERE`, withdraw with no delete, providers in reverse order). Not tested: the order of providers with no `ORDER BY` (the key of the table gives that order by chance); the card and page templates (e2e).

Stubs (the code agent replaces them): `Rating.name`, `Rating.count_of`, `Catalog.rating_of`, `Words.rating_text` are `crash "todo"`. These fields are not written or read yet: `About.encode_item`, `About.item_of`, `AboutRoutes.item_of`, `Catalog.package_from_wire`, `Make.card`. The file `sql/0010_repo_ratings.sql` is not written (W1 and W2 fail with "no such table").

### 9.1 Old tests that change

| Test | Change | Reason |
| --- | --- | --- |
| `packages/records/tests/AboutTest.roc` (`lib`, `lib_text`, `bare`, `bare_text`, `odd`, the unknown-member test) | The items have `ratings` | A5, A6 |
| W2 `about/g8-order-etag`, `about/g8-after` | The bodies have `"ratings":[]`, so the ETags change | A5 |
| W1 `s1-tables` (`expect.tsv`, `rules`) | The table `repo_ratings` | A3 |
| `SearchTest.roc` S-27 Name (q `json`, empty query) | Name order of S-27 | S-27, Q-321-2 |
| Type only: Meta literals (`site/Make.roc`, `site/AboutChecks.roc`, `site/tests/unit/CatalogTest.roc`, `site/tests/unit/Fx.roc`, `site/lib/Catalog.roc`), Card literals (`site/Api.roc`, `site/Head.roc`) | The new fields `ratings` and `rating` | S-67, S-79 |
