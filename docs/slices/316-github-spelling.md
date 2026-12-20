# Slice 316: the registry stores GitHub's spelling of a repository name

Status: the tests and the rules G1 to G5, with G2 (the spelling of the index stays), are approved by the user (2026-12-20). The code is written, on top of slice 314c1, and waits for the review. The tests T1 and T2 are corrected and the combined cases are added (12.2, 12.3). W0, W2 and the contract cases pass on a `--opt=dev` build. Open: the w1 step in one run, and the optimized Worker build (12.1).

## 1. Scope

| Part | Content |
| --- | --- |
| Registry | The write side only: ingest, publish, webhook and poll. No change of a read route, of the wire format or of old rows |
| `tln` | No code change. Guards only. Two changes of `tln` are a proposal for a later slice (8.2) |
| Not in this slice | `tln update` and `tln audit` of a header in another spelling (8.2). An index on `releases.repo` and a migration (8.2). A change of the spelling of a name that the user types in the output |

## 2. Rules

| Id | Rule |
| --- | --- |
| G1 | A repository that the index does not have: the stored `url` and the group have the owner and the repository as GitHub spells them, for each way in (ingest, publish, webhook, reconcile). The text of the request never decides it |
| G2 | **Proposal, the user confirms it with the tests.** A repository that the index has: each new release gets the spelling of the OLDEST release of that repository (the smallest `log_index`), for each way in. So one repository has one spelling in the log, also after a rename that changes only the letter case |
| G3 | A name that a person types, and a name in a read route, stays case-insensitive: `tln add`, `tln tool install`, `tln x`, `tln yank`, `?q=`, `?short=`, the site |
| G4 | The tag, the file prefix and the hash keep their case. Other hosts do not change |
| G5 | An ingest in another spelling of an indexed release is 200 with the indexed release, and writes nothing |

How the rules become exact:

| Part | Exact |
| --- | --- |
| The source of the spelling | Ingest: `full_name` of the repository answer. Publish: the claim `repository` (no GitHub read, R-PU31). Webhook and poll: `full_name`, as today |
| `Ingest.respelled(target, full_name)` | When `full_name` is the same `owner/repo` without ASCII letter case, `owner`, `repo`, and these parts of `url` and `form` change. All other members stay. For another name, or a text that is no name, the target stays: a moved repository gets no new spelling, as today |
| `Ingest.same_group(a, b)` | Two groups are equal: the host, the tag form and the file prefix by exact text, the owner and the repository without ASCII letter case |
| The pre-read (D1 call 1) | One statement in the place of the label statement. It selects the rows of the lower-case repository name (`releases.repo`) that have the version and the version text, OR that have the smallest `log_index` of this name. A separate statement for the oldest release is not necessary |
| `Ingest.placed(target, rows)` | (1) A row of the label (`same_group`, the same version and version text): its spelling, and only this row for the 200 and 409 decision. (2) No row of the label: the spelling of the oldest row, and no rows. (3) No row: the target stays, and `known` is false |
| The yank reason (the same call) | Its statement selects by repository, version and version text. If it selects by the form of the request, a yanked release in another spelling gives 500 |
| A row of the label is found | The same hash: 200 with the stored row. Another hash: 409. A URL with a file prefix: no GitHub read. A URL with no file prefix: first the reads of the repository (ingest only), the release and the bundle, because the kind decides the label (slice 314c1, N6) |
| `known` is false | `respelled` with the spelling of GitHub |
| The new target | Used for the later reads of GitHub, the plan, the write, the last label read and the cache drop. GitHub answers for each letter case |
| Cost | The same number of D1 calls and of GitHub reads as today |

## 3. Design check

### 3.1 A project header in another spelling than the index

The header has `github.com/acme/json/...`, the index has `github.com/Acme/Json/...`. The code of the header, the closure and the log check is the same in v0.0.5 and in master (`git diff v0.0.5`). The results below are from an L2 run on master.

| Command | Result | Exit |
| --- | --- | --- |
| `tln add owner/repo` (any case) | `tln` sends the typed spelling in the ingest (`Index.roc` makes the URL from the typed name). It then reads the release again and writes the `url` of the row: the stored spelling | 0 |
| `tln update`, `tln update json` | The dep does not move: `nothing to change`. The other deps move | 0 |
| `tln install`, `tln list` | As today | 0 |
| `tln outdated` | No line for the dep | 0 |
| `tln audit` | `note: not checked: ...: the registry has no release of it`. A yank is not found (Q-C) | 0 |
| `tln lock`, `tln upgrade` | Not run with a good result. They use the same group compare | |
| The closure query | The asked group has no rows. The artifact of the header hash is in the answer. The Worker returns its rows with the stored spelling | |
| The log check | It checks only a newly written URL that is equal to the `url` of a row, and it compares that row with the leaf. Both have the stored spelling: no exit 16 | |

No command fails and no wrong bundle is chosen. The limit is not new: the webhook and the reconcile store the spelling of GitHub today. But there is one new case. Today a first ingest in the typed spelling can make a group that agrees with a header in that spelling. After G1 it does not, and `update` then does not move this dep. The live index has no such group (3.3).

| Solution | Old `tln` | Result |
| --- | --- | --- |
| A. The Worker matches the asked groups with no case and answers with the stored spelling | No help: `tln` compares the group by exact text | Cost with no gain alone |
| A2. As A, but it answers with the asked spelling | The row and the leaf differ: false exit 16 | Never do this |
| B. `tln` compares the owner and the repository with no case, and writes the stored spelling | Helps only new versions. `update` also needs A | A later slice (Q-D) |
| C. The write side of the Worker only | No failure, no false alarm | **Recommended for this slice** |

### 3.2 A rename that changes only the letter case

| Choice | Result |
| --- | --- |
| The spelling that the index has stays for new releases of the repository | The group does not split, `update` continues, the log does not change. The stored spelling can be older than the spelling of GitHub. **Rule G2** |
| The new spelling starts a new group | The group splits. Old headers do not see new releases. A webhook after such a rename does this today |

### 3.3 Other checks

| Check | Answer |
| --- | --- |
| The label in D1 | The id of a name and its `UNIQUE` are by exact text. So two spellings are two labels today, with two leaves. The database does not stop it: the pre-read must |
| `full_name` in an ingest | It is known before the first write, but not before the 200 and 409 answers: these have no GitHub read. So the pre-read with no case is necessary |
| Cache keys | The drop uses the stored group and the lower-case name. `?group=` is by exact text, and the dropped key must have the stored group |
| `asset-replaced` | It compares the file prefix and the hash of a repository id. Not changed |
| A moved repository (redirect) | `full_name` is another name, not another case. No respelling, as today |
| The live index (read on 2026-12-20) | 487 releases, 91 groups, 54 repositories. No two groups and no two repositories differ only in case. 53 names are exactly the spelling of GitHub, 1 is a real rename (`lukewilliamboswell/roc-fuzz`, now `roc-star`). No migration of rows |

### 3.4 Two ingests at the same time, with two spellings of a new repository

| Step | Why there is one leaf |
| --- | --- |
| 1 | The two pre-reads find no row. The two requests then use `full_name`, so they have the same group and the same label |
| 2 | The write batch is one D1 transaction. It writes the leaf and the release only if the label does not exist |
| 3 | The same hash: the second write changes nothing, the answer is 200 (`gs14`). Another hash: the trigger `label-conflict` stops the batch, the answer is 409 (`gs15`) |

W0 shows that the two targets are equal. `gs14` and `gs15` write the release of the other request between the pre-read and the write. One gap stays: a rename on GitHub between the two reads of the repository.

## 4. Tests

| Case | Rules | Layer | Now |
| --- | --- | --- | --- |
| `worker/tests/unit/SpellingTest.roc` (23 expects): `respelled`, `same_group`, `placed`, a moved repository, two spellings at the same time | G1 G2 G4 G5 | W0 | red |
| `ingest/gs1-other-case-first`: `acme/...` 201, `Acme/...` 200, a third case 200, another hash 409, one group and one leaf | G1 G5 | W2 | red |
| `ingest/gs2-github-case-first`: the reverse order, and a yanked release with its reason | G1 G5 | W2 | red |
| `ingest/gs3-tag-prefix-case`: the tag `V1.2.0` and the prefix `Engine-` keep their case. Another hash with the prefix, in another case of `owner/repo`: 409 with no GitHub read | G4 | W2 | red |
| `ingest/gs4-index-other-case`: the index has an old spelling: 200 with no GitHub read, and 409 after the release and the bundle reads | G5 | W2 | red |
| `webhook/gs5-job-after-ingest`: ingest, webhook, poll: one group with 3 provenance rows | G1 G2 | W2 | red |
| `publish/gs6-publish-other-case`: the claim has the spelling of GitHub, the `url` has not: 201, 200, 409 | G1 G5 | W2 | red |
| `ingest/gs11-rename-new-version`: the index has `acme/roc-thing`, GitHub has `Acme/Roc-Thing`, a new version: the old spelling, one group | G2 | W2 | red |
| `publish/gs12-rename-publish`: the same for a publish, then a second publish (200) | G2 G5 | W2 | red |
| `webhook/gs13-rename-job`: the same for a webhook job and a poll job | G2 | W2 | red |
| `ingest/gs14-race-same-hash`, `ingest/gs15-race-other-hash`: section 3.4 | G1 G2 G5 | W2 | red |
| `ingest/gs18-app-other-case`, `ingest/gs19-app-roc-prefix-name` (`Acme/Roc-Joy`, prefix `joy-`): an app with no file prefix: 201, 200, 409 with the stored group | G1 G5, N1 N2 N6 | W2 | added after the code |
| `publish/gs20-app-facts-other-case`, `publish/gs21-app-new-row-other-case`: the fact, the provenance and the cache key use the stored group | G2 G5, N6 N9 | W2 | added after the code |
| `webhook/gs22-job-app-after-rename`: the conflict line has the stored group, no second leaf | G2, N6 N7 | W2 | added after the code |
| `reconcile/gs23-reconcile-rename`, `reconcile/gs24-reconcile-rename-roc-name`: 2 runs, a package and an app: no message, no write | G2, N7 N8 | W2 | added after the code |
| `ingest/gs25-yanked-app-other-case`: 200 with the reason of the app, and 200 with no reason for the package | G5, N6 | W2 | added after the code |
| `ingest/gs26-app-rename-new-version`, `ingest/gs27-app-rename-roc-name`: the derived group has the old spelling | G2, N2 | W2 | added after the code |
| `reads/gs10-read-any-case`: R-AP1 in 3 spellings, `?short=`, `?q=`, with a stored `Acme/Roc-Thing` | G3 | W2 | green |
| `registry/cw11-add-other-case`: `tln add acme/roc-thing`, then `ACME/ROC-THING`, with the real Worker. The project gets `Acme/Roc-Thing` | G1 G3 | contract | red |
| `registry/gs7-add-other-case`: `add` of `known`, `acme/known`, `ACME/KNOWN`; the log check passes | G3 | L2 | green |
| `registry/gs8-tool-install-other-case`: `tool install ACME/foo` | G3 | L2 | green |
| `registry/gs9-header-other-case`: `update`, `install`, `outdated` with a header in another spelling | 3.1 | L2 | green |
| `registry/gs16-x-other-case`: `tln x ACME/foo` | G3 | L2 | green |
| `yank/gs17-yank-other-case`: `tln yank` and `--undo` with `GITHUB_REPOSITORY` `acme/json` and `ACME/Json` | G3 | L2 | green |

Old guards that stay: `reads/ap56-case-fold` (R-AP1 in another case), `shorts/sn1-table` (`?short=Parser`), `shorts/sn5-search` (`?q=RANKED`), the `parse_url` tests (another host is refused), and for a moved repository `identity/tp10-301-followed` and `identity/tp18-301-no-row` (the group stays as requested, so no new W2 case).

The expected files of `gs7` to `gs9`, `gs16`, `gs17` and `cw11` were read line by line against the rules:

| Case | What the files show |
| --- | --- |
| `gs7` | The read routes have the lower-case name. The closure query, the leaf in the log tile and the written header have `Acme/Known`. The log check passes |
| `gs8`, `gs16` | The same as `sc3` and `sc4`, but the bundle URL has `Acme/Foo`, and the output and the receipt have the typed name `ACME/foo` |
| `gs9` | The closure query asks for `github.com/acme/json/...`, the rows have `Acme/Json`. No header line changes |
| `gs17` | The same requests as `yk1`. Only `name` in `--json` is as `GITHUB_REPOSITORY` |
| `cw11` | One `POST /v1/releases` (201). The Worker reads the repository as typed, then all in `Acme/Roc-Thing`. The written header has `Acme/Roc-Thing` |

### 4.1 Counts

| Layer | Red before the code | Green before the code (guards) | Added after the code (12.3) | Total new |
| --- | --- | --- | --- | --- |
| W0 | 22 | 0 | 1 | 23 |
| W2 | 11 | 1 | 10 | 22 |
| Contract | 1 | 0 | 0 | 1 |
| L2 | 0 | 5 | 0 | 5 |
| Total | 34 | 6 | 11 | 51 |

## 5. Stubs

`worker/lib/Ingest.roc`: `respelled : Ingest.Target, Str -> Ingest.Target`, `same_group : Str, Str -> Bool` and `placed : Ingest.Target, List(Ingest.LabelRow) -> { target : Ingest.Target, rows : List(Ingest.LabelRow), known : Bool }`. Each has `crash "todo"`, and no code calls them.

Rebase on slice 314c: its choice for an app with no prefix needs the rows of the other forms of the same version. Then `placed` must give these rows too, not only the row of the label.

## 6. Old tests that change

Only the claim in `tokens.json` changes. No expected answer changes.

| Tests | Old | New | Why |
| --- | --- | --- | --- |
| `publish/pu1-publish-package`, `rl-release-facts`, `sf-twin-facts`, `logafter/pu1-publish-step`, `sg7-after-fault-repair` | claim `Acme/Roc-Json` | `acme/roc-json` | With G1 the claim decides the stored spelling. These tests are about other rules |
| `publish/a313-publish-app-url`, `a313-publish-platform-beside-app`, `p314-publish-path-entry-missing-file`, `p314-publish-path-entry-package` | claim `Acme/Joy` | `acme/joy` | The same |

`gs6` has the check of R-TP3 row 4 (the claim is compared with no case) that `pu1` had. The generators `mk-publish.mjs`, `mk-path-entries.mjs` and `mk-app-beside.mjs` have the same change. They were not run.

## 7. Output (proposed, TW24)

| # | Output | Text |
| --- | --- | --- |
| P1 | The 409 of an ingest or a publish in another spelling | The text of today, with the stored group (tests: `gs1`, `gs4`): `the label github.com/Acme/Roc-Thing/releases/download/{v}/ 1.2.0 has the hash ... in the index, not ...: release a new version`. In a race (`gs15`) it is the other text of today: `... has another hash in the index, not ...` |
| P2 | `tln add` and `tln tool install` | No change: they show the name as the user typed it |

## 8. Decisions and later items

### 8.1 In this slice

| # | Question | Decision of the lead, for the user to confirm |
| --- | --- | --- |
| Q-A | The index has an old spelling, GitHub has a new letter case. Which spelling does a new release get? | Rule G2: the spelling of the oldest release |
| Q-B | The repository moved. Does the stored name follow? | No, as today |

### 8.2 Later

| # | Item | Reason |
| --- | --- | --- |
| Q-C | `tln audit` compares the owner and the repository with no case. Today it says "not checked" for a header in another spelling, also when the release is yanked | A change of `tln`: proposal for a later slice |
| Q-D | `tln update` moves a dep whose header has another spelling: the Worker finds the asked group with no case, `tln` compares with no case and writes the stored spelling | The same |
| Q-E | An index `releases (repo, version)`. The pre-read and the reason statement have no index and scan `releases`. The label statement of today uses the unique index. R-AP1, `?short=` and `?q=` select by the repository with no index today | No migration now: the table has 487 rows. The measure is the rows read for each ingest: about 1,000 to 1,500 now (2 scans, and a walk to the oldest release), from the query plan of SQLite, not measured in D1. It grows with the table |

## 9. Design text to change (done with the code)

| Place | Change |
| --- | --- |
| DESIGN-REGISTRY.md R-AP68, the row "The stored URL (Design Q159)" | The spelling of GitHub, not the text of the request |
| DESIGN-REGISTRY.md R-AP49, the row `url` ("the `url` of the request as sent") | The same |
| DESIGN.md Q159 | A note: changed by Q726 |

## 10. Findings

| # | Finding |
| --- | --- |
| F1 | `tln add ACME/KNOWN` with no `--as` is exit 2: the default alias `KNOWN` is not a valid name. It is so today and does not depend on this slice. A lower-case default alias is a possible later change |
| F3 | Before this slice, two ingests at the same time with two spellings make two leaves (the red run of `gs14` and `gs15`) |
| F2 | The cases `gs1`, `gs3` and `gs6` also show a missing fake route in the red run for a third spelling. After the slice these requests do not read GitHub |

## 11. Verify results of the tests

| Run (Worker with `--opt=dev`) | With the stubs | With a throwaway implementation (removed) |
| --- | --- | --- |
| W0 | 1241 passed, 22 failed (`todo`) | 1263 passed |
| W2 | 423 passed, 11 failed (`gs1` to `gs6`, `gs11` to `gs15`) | 434 passed |
| Contract | 10 passed, 1 failed (`cw11`) | 11 passed |
| L2 `registry/` and `yank/` | 286 passed | not applicable (no `tln` change) |
| `check`, `fmt` | pass | |

The generators of the new cases are in `research/slice-316-gen/`.

## 12. Verify results (code agent)

### 12.1 Code and runs

| Part | Content |
| --- | --- |
| `Ingest.placed` | After the rebase on 314c1 it gives the rows of both labels of a URL with no file prefix: the plain label first, then the derived label |
| `Ingest.spelled(place, full_name)` (new) | The one place of G1 and G2. The index decides when it has the repository, else GitHub |
| Order | `placed`, `spelled`, then `index!` with `settle`. So the derived prefix goes on a group that has its final spelling |
| The pre-read | One statement: the rows of the version of the lower-case repository name, and its oldest release |
| The yank reason statement | It selects by the repository and the version, not by the form |
| Reconcile and webhook choice | No change. They select by the repository id, and compare the tag and the file prefix, not `owner/repo` |

| Step | Result |
| --- | --- |
| check, fmt, l0, l2 | pass |
| w0 | pass: records 269 of 269, Worker 1307 of 1307 (T1 corrected, 1 new expect) |
| w1 | **The step is red**: 4 runs stopped at its limit of 45 s (load of the machine: 22 to 32). Each of the 6 case areas in its own run: all pass. This slice does not change `sql/` |
| wbuild | Only `--opt=dev`. The optimized build is not done |
| w2 | pass on a `--opt=dev` build: 475 of 475 (T2 corrected, 10 new cases) |
| wtrap, registry-contract | pass on the `--opt=dev` build: 9 causes, 11 of 11 scenarios |

### 12.2 Corrected tests (test agent)

| # | Test | Fault | Decision |
| --- | --- | --- | --- |
| T1 | `SpellingTest.roc`, the function `row` | The `LabelRow` has no member `is_app` (new in 314c1) | Agreed: the test was old, the code is right. `is_app: Bool.False` is added |
| T2 | `gs1` (request 4), `gs2` (request 3), `gs4` (request 2), `gs6` (request 3) | They expected the 409 of a URL with no file prefix before a GitHub read | Agreed: 314c1 N6 needs the kind before this 409. The release of that request now has another real package, `expect/github.log` has the reads in the stored spelling, and the 409 has the stored group as before. The number of D1 calls stays 1 |
| T2 | `gs3` (new request 3) | No case showed a 409 with no GitHub read | A URL with the prefix `Engine-` and another hash, in another case: 409, no GitHub read |

### 12.3 Combined cases (test agent)

The expected answers are written by hand from the rules, in `research/slice-316-gen/gen_w2.py`. No case was made with `UPDATE=1`. All pass with the code.

| # | Case | Test |
| --- | --- | --- |
| 1 | Ingest of an app with no prefix in 3 spellings: 201, 200, and 409 for another app | `ingest/gs18-app-other-case`, `ingest/gs19-app-roc-prefix-name` |
| 2 | Publish of such an app with a fact, in another case than the index | `publish/gs20-app-facts-other-case` (the row is there, with the cache), `publish/gs21-app-new-row-other-case` (a new row) |
| 3 | Webhook job after a rename of the letter case, the app is replaced | `webhook/gs22-job-app-after-rename` |
| 4 | Two reconcile runs for a package and an app after such a rename | `reconcile/gs23-reconcile-rename`, `reconcile/gs24-reconcile-rename-roc-name` |
| 5 | A yanked app, in another case | `ingest/gs25-yanked-app-other-case` |
| 6 | A new version of an app after such a rename | `ingest/gs26-app-rename-new-version`, `ingest/gs27-app-rename-roc-name` |

`gs19`, `gs24` and `gs27` have the repository name `Roc-Joy`: the group keeps the stored spelling, and the prefix is `joy-`.

### 12.4 Mutants

8 of 8 killed. The code agent ran them on a `--opt=dev` build of a copy, before T1 and T2 were corrected. The test agent ran the 2 marked mutants again with all the W2 cases, after the corrections.

| Mutant | Killed by |
| --- | --- |
| The request decides the spelling | W2: `gs3`, `gs5`, `gs14`, `gs15` |
| GitHub wins over the index | W2: `gs11`, `gs12`, `gs13` |
| The file prefix is compared with no case | W0, 3 |
| The yank reason selects by the form of the request | W2, 2 (test agent): `gs2`, `gs25` |
| `placed` gives only the plain label | W2: 6 cases of `a314c1` |
| A moved repository gets the new name | W0, 2. W2: `tp10-301-followed`, `tp18-301-no-row` |
| The newest release gives the spelling | W0, 1 |
| The derived group loses the stored spelling | W2, 5 (test agent): `gs18`, `gs19`, `gs24`, `gs25`, `gs27` |

### 12.5 Reads of each path

| Path | D1 calls | GitHub reads |
| --- | --- | --- |
| A new label (201) | 2, as before | The same count. In a first ingest the repository read has the text of the request, and the later reads have the stored spelling |
| The same hash and provenance (200), any letter case | 1, as before | None |
| Another hash (409) | 1, as before | As in 314c1 (10.1): none with a file prefix, else the release and the bundle reads |
| The same file in another letter case | 1 (before: 2, and a second group) | None (before: all reads) |

`releases.repo` has no index (8.2), so the pre-read and the yank reason statement read all rows of `releases`.
