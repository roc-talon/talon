# Slice 314c1: the registry gives an app with no file prefix its own label

Status: code is written, waits for the review. Source: `docs/slices/314c-app-name.md` (Design Q724, accepted 2026-12-20), rules N1 to N11, the registry rows of its section 5, and the recommended answers of its section 13.

## 1. Scope

| Part | Content |
| --- | --- |
| Ingest, publish, webhook, reconcile | A bare app gets the derived label `github.com/<o>/<r>/releases/download/{v}/<derived>-`. A package or a platform keeps the plain label |
| Read routes | R-AP1, R-AP2, R-AP13, R-AP14 and R-AP17 have the list member `apps` |
| `tln move` (registry side) | `newest_sql` prefers the package of a pair |
| Not in this slice | `tln` (c2: N12 to N18), the site (c3), the deploy, the live `POST` of Joy |

"Bare" = the file name is `<hash>.tar.zst`. "Other" = a package or a platform.

## 2. Rules, in exact form

| Id | Rule |
| --- | --- |
| N1 | `DerivedName.prefix(repo)`: the name in ASCII lower case, then `DerivedName.shown(<name>-)`, then `-`. `shown` is the rule of `Ident.shown`: cut the characters at the end that are no ASCII letter and no digit, then drop `roc-` at the start when text is left. `joy` `joy-`; `roc-x`, `Roc-X`, `ROC-X` `x-`; `roc`, `ROC` `roc-`; `Roc-Roc-X` `roc-x-`; `Joy` `joy-`; `My.App` `my.app-`; `a.b_` `a.b-`; `--` `Err(NoName)` |
| N2 | The kind from the archive header is `app` and the URL is bare: `form` = the plain form + the derived prefix. Nothing else of the target changes: `url` is the real URL. The same for an app that is alone. `NoName`: 422 `no_app_name` |
| N3 | A bare app and one bare other file: both are in `chosen`. The job sends 2 messages |
| N4 | Refused as in 313: 2 bare apps, 2 bare others, 3 or more bare bundles, a pair with an unreadable bundle. A pair with one real prefix gives only the package |
| N5 | A package asset of the release has a prefix whose shown name, in lower case, is the derived name: the bare app is no candidate, 422 `name_occupied` with the name of that file. This 422 comes before the 409 of N6. N5 (and the 422 of N1) is for new rows only: the row of an indexed bare app is judged by its own file (N7), with N3 and N4 |
| N6 | The pre-read reads the rows of both labels (`label_forms`). A row of either label with the hash of the URL decides first (200). One exception: for a bare URL, the row of the derived label counts only when its artifact is an app. So a package that is also indexed as `joy-<hash>` gets its plain label. A 409 for a bare URL comes only after the kind is known, for the settled label only. A URL with a prefix: 409 at once, as today |
| N7 | The recorded file of a row is the last segment of `releases.url` |
| N8 | Reconcile, bare files of a final release with a version tag: one file, or a pair. The release is a candidate when (1) one of these files is the recorded file of no row of the tag, and (2) the tag has no bare app row or no bare other row, and (3) a pair is not known as 2 others. The job reads the kind. The name in the label does not count, so a rename gives no candidate |
| N9 | `apps` has the records of `releases`. A derived row is only in `apps`. The status is 200 when only `apps` has rows. R-AP17: a derived row is in `apps` only when the request names its hash, and never in `releases` |
| N10 | `Reads.is_derived`: the last segment of `group` is not empty (a file prefix), and the last segment of `url` is `<hash>.tar.zst`. The tag and the version do not count |
| N11 | R-AP14: the limit and the order are for both lists together. The next page starts after the largest `log_index` of both lists |

## 3. Tests

| Case | Rules | Layer | File |
| --- | --- | --- | --- |
| The name table, upper case, the cut at the end only, no name | N1 | W0 | `packages/records/tests/DerivedNameTest.roc` (5) |
| `apps`: place in the 4 texts, round trip, left out when empty, missing, malformed, old reader | N9, R-AP44, R-AP51, P1 | W0 | `packages/records/tests/AppsTest.roc` (8) |
| `label_forms`, `settle`, the 2 problems, `after_read`, `after_kind` | N1, N2, N5, N6 | W0 | `worker/tests/unit/AppNameTest.roc` |
| `resolve_assets`, `release_step_with` for each pair of kinds | N3, N4, N5 | W0 | the same file |
| `recorded_file`, `row_changes`, the reconcile plan, a rename | N7, N8, N10 | W0 | the same file (42 expects in all) |
| `is_derived`, the bodies | N9, N10, N11 | W0 | the same file |
| The closure answer | N9, R-AP17 | W0 | `worker/tests/unit/ClosureQueryTest.roc` (1 new) |
| App first then platform; the reverse; app alone and the same URL again | N2, N3, N6, N9 | W2 | `ingest/a314c1-ingest-{app-then-platform,platform-then-app,app-alone}` |
| The same bytes under both names, both orders | N6 | W2 | `ingest/a314c1-ingest-same-hash-{bare,real}-first` |
| A real `joy-` file after and before the bare app; another app | N6 | W2 | `ingest/a314c1-ingest-{real-after-bare,bare-after-real,another-app}` |
| Occupied name; the same with the `joy-` file indexed (422 before 409) | N5, N6 | W2 | `ingest/a314c1-ingest-{name-occupied,occupied-indexed}` |
| The same package as `joy-<hash>` and `<hash>`: 2 labels (guard) | N2, N6 | W2 | `ingest/a314c1-ingest-package-both-names` |
| Facts and provenance on the row of the app; the cache of the derived group | N2, N6, N9 | W2 | `publish/a314c1-publish-{app-facts,after-ingest}` |
| Jobs: each of a pair, app alone, real file beside a pair, a withdraw and a return, the app replaced, the app in place of the platform, the row of the bare app comes back beside a later `joy-` file | N2, N3, N5, N6, N7 | W2 | `webhook/a314c1-job-*` (7) |
| Two runs of the reconcile with no `asset-replaced`; the app comes back; a rename; an app added beside an indexed platform, then a run with no work; a swapped platform (a job, no second hash), then a 304 | N3, N6, N7, N8 | W2 | `reconcile/a314c1-reconcile-{two-runs,app-comes-back,rename,app-added,package-swapped}` |
| R-AP1, 2, 13, 14 with `apps` and a 200 with only `apps`; a page whose last row is in `apps`; a pair with the tag `01.0.0` | N9, N10, N11 | W2 | `reads/a314c1-{apps-in-answers,page-ends-in-apps,tag-text}` |
| R-AP17 with `apps` | N9 | W2 | `closure/a314c1-closure-apps` |
| Yank of the app row by log index | N9, R-YK1 | W2 | `yank/a314c1-yank-app-of-pair` |
| The newest row of a name with a pair, and inside one version only | design section 5 | W2 | `move/a314c1-move-pair` |

The generator is `worker/tests/tools/mk-app-beside.mjs`. Each expected answer comes from the rules, written by hand in the generator. No case was made with `UPDATE=1`.

### 3.1 Counts

| Layer | New red | New green (guards) | Changed old tests, red | Total | Passed | Failed |
| --- | --- | --- | --- | --- | --- | --- |
| W0 records | 9 | 4 | 0 | 269 | 260 | 9 |
| W0 Worker | 30 | 13 | 10 | 1284 | 1244 | 40 |
| W2 | 29 | 2 (`job-real-file-beside-pair`, `ingest-package-both-names`) | 24 | 453 | 400 | 53 |

## 4. Stubs and signatures

| File | Change |
| --- | --- |
| `packages/records/DerivedName.roc` (new) | `shown : Str -> Str`, `prefix : Str -> Try(Str, [NoName])`: `crash "todo"` |
| `packages/records/Index.roc`, `Closure.roc` | `apps : List(Release.Row)` in the 4 answers, `Try(List(Release.Wire), [Missing])` in the wires. Stub: the decoders give `[]`, the encoders write nothing |
| `worker/lib/Ingest.roc` | `label_forms`, `settle`, `after_kind`, `no_app_name`, `name_occupied`: `crash "todo"`. `resolve_assets` has the new argument `repo` |
| `worker/lib/Ingest.roc`, `worker/IngestRoutes.roc` | `LabelRow.is_app` (Q-C3): the artifact of the row is an app. The label SQL and its row type have the new column. It is not in an answer |
| `worker/lib/Webhook.roc` | `Indexed.url`; `recorded_file`: `crash "todo"`. `recorded_asset` goes away with the code |
| `worker/lib/Reconcile.roc`, `worker/IndexQueue.roc` | `url` in the rows and in the 2 SQL texts; the repository name goes to `resolve_assets` |
| `worker/lib/Reads.roc`, `ClosureQuery.roc` | `is_derived`: `crash "todo"`. The bodies give `apps: []`. They get ALL rows in `releases` and split them |
| `cli/lib/AuditFlow.roc`, `SuccessorFlow.roc` | Only `apps: []` in a literal |

Not changed, for the code agent: the flows of `IngestRoutes.roc` and `PublishRoutes.roc`, `MoveRoutes.roc` (`newest_sql`).

| For the code agent | Detail |
| --- | --- |
| The conflict line of the job | The log line `index label conflict` has the SETTLED group, for example `.../{v}/joy-` for an app and `.../{v}/` for a package, also when the conflict is known only after the bundle read. Today `index!` returns only a problem, and a 409 there goes to `refused!` (another line, and an alert). The job needs the settled group from `index!`. Tests: `webhook/a314c1-job-app-replaced` (the group of the app), `reconcile/a314c1-reconcile-package-swapped` (the plain group) |
| The judge of an existing row | `Ingest.resolve_assets(...).chosen` leaves a bare app out for N1 and N5. `Reconcile.list_work_kinds` and `IndexQueue.write_changes!` must not use it as it is for the row of an indexed bare app (Q-C5) |
| Order of `newest_sql` | Version, then other before app, then `log_index`. Only inside one version (Q-C8) |

## 5. Old tests that change

| Test | Old | New | Why |
| --- | --- | --- | --- |
| `AppBesideTest` J4 (2), J6/J7, J9, J10 (2), J11, J14 | A bare app beside another file is no candidate or 422 | Both are candidates | N3 |
| `IngestTest`, `PublishTest` (1 each) | `after_read`: another hash for a bare URL is `Conflict` | `Index` | N6 |
| `ingest/a313-ingest-app-url-beside-{package,platform}`, `publish/a313-publish-app-url` | 422 | 201 in `joy-` | N3 |
| `webhook/a313-job-{platform-beside-app,app-beside-platform-swapped,platform-beside-app-path-entry,row-keeps-state,withdrawn-row-comes-back,recorded-asset-gone}` | No message for the app | 2 messages | N3 |
| `webhook/a313-job-pair-beside-third-prefix` | 2 messages | 3 | N3 |
| `reconcile/a313-reconcile-{row-keeps-state,withdrawn-row-comes-back,fault-then-comes-back}` | Nothing is sent | The release is sent: its app has no row yet | N8 |
| `reconcile/pu23-list`, `logafter/pu23-reconcile-no-step` | One message, for the new release 8.0.0 | 2 messages: also for 5.0.0, whose file was swapped. The writes do not change | N8 (Q-C4) |
| `ingest/pu4-index-kinds`, `logafter/pu1-ingest-steps`, `logafter/sg7-after-fault-{read,key}` | The bare app `acme/app` has the plain group | The group ends with `app-` (so another leaf) | N2 |
| `ingest/pu14-pu19-labels`, `publish/pu16-after-ingest`, `webhook/pu14-labels`, `logafter/{pu14-queue-no-leaf,pu1-refusals-no-step}` | 409 for a bare URL with no GitHub read | 409 after the repository, the release and the bundle reads | N6 |

Literals only (the new member, no other change): `AnswerTest`, `OwnerChangedTest`, `WireTest` (records); `ClosureQueryTest`, `ReconcileTest`, `WebhookTest`, `PrefixTest`, `AppBesideTest` (Worker); `{Indexnotes,SafeEvidence,SafeEvidenceNew,Probeshare,Sharequeue,Smoke,Closureindex,Auditcheck,Logsnapshot}Test` (`tests/unit`).

## 6. Output (proposed, TW24)

| # | Item | Proposal |
| --- | --- | --- |
| P1 | An empty `apps` | The member is left out. So each answer with no bare app keeps its bytes, its ETag and its cache entry |
| P2 | The place of `apps` | After `releases` in R-AP1, 2, 13 and 14. First in R-AP17 (the members there are in alphabetical order) |
| P3 | 422 `/errors/not-a-candidate` of N1 | `the app has no name: its file has no prefix, and the repository name -- has no letter and no digit. Give the file a prefix that is the command name, for example mytool-<hash>.tar.zst` |
| P4 | 422 `/errors/not-a-candidate` of N5 | `the release 0.35.0 has <other file>, which has the name that the app <file> gets from its repository: only <other file> is a candidate for that name. To publish the other app too, give its file another prefix, for example mytool-<hash>.tar.zst` |

## 7. Questions and answers

Answers (TalonRegistry, 2026-12-20; confirmed by the user, 2026-12-20)

| # | Question | Answer | Tests |
| --- | --- | --- | --- |
| Q-C1 | N10 as written was also true for a package with the tag `01.0.0` (version 1.0.0). It would leave `releases` | Derived = the group ends with a file prefix and the file in `url` has none. N10 of 314c is corrected | `AppNameTest`, `reads/a314c1-tag-text` |
| Q-C2 | `Roc-X`: `x-` or `roc-x-`? | Lower case first, then `shown`: `x-`. N1 of 314c is corrected | `DerivedNameTest`, `AppNameTest` |
| Q-C3 | The same package is indexed as `joy-<h>`, and the bare URL is posted: 200 with that row? | No. A derived row answers a bare URL only when its artifact is an app. The package gets its plain label | `AppNameTest`, `ingest/a314c1-ingest-package-both-names` |
| Q-C4 | One bare file that no row recorded, and the tag has a bare row with another hash | A candidate: the job reads the kind. A swapped package gives no second hash for the label | `AppNameTest`, `reconcile/a314c1-reconcile-{app-added,package-swapped}` |
| Q-C5 | Does N5 stop the return of a row that is there? | No. N5 is for new rows only | `AppNameTest`, `webhook/a314c1-job-occupied-later-comes-back` |
| Q-C6 | 422 (N5) or 409 (N6) first? | 422 | `ingest/a314c1-ingest-occupied-indexed` |
| Q-C7 | The letter case of `owner/repo` in a URL | Its own slice, proposed to the human. Not fixed here. The proof is below | None |
| Q-C8 | Does the preference of `newest_sql` go across versions? | No, only inside one version | `move/a314c1-move-pair` |
| P1, P2 | The place of `apps`, and no member when it is empty | Accepted | `AppsTest` |

Open:

| # | Question | Recommendation |
| --- | --- | --- |
| Q-C9 | A swapped package (Q-C4) is never recorded, so N8 sends its release again at each run whose list is new (200), also when only another release of the repository changed. A 304 sends nothing. Is this cost accepted? No stored fact says "this file was refused" | Yes, accept. One job for each such release and each change of the list: the pre-read, 4 GitHub reads, one of them a bundle, and one warn line. Do not use `withdrawn` = `asset-replaced` as the mark: an app that is added later would be missed. One W0 expect of `AppNameTest` (N8, `again`) has this recommendation: the row is already `asset-replaced` and the release is still a candidate. W2 tests the first run and the 304 **Answer (TalonRegistry, 2026-12-20; confirmed by the user, 2026-12-20): yes, accepted.** |

Proof of Q-C7, with the Worker of `3e5f4441` in Miniflare (a temporary W2 case, removed):

| Step | Result |
| --- | --- |
| 1. GitHub fixtures for `acme/joy` and for `Acme/JOY`: the same repository ids (500, 50), the same release `1.0.0`, the same bundle | - |
| 2. `POST /v1/releases` `{"url":"https://github.com/acme/joy/releases/download/1.0.0/<h>.tar.zst"}`, no token | 201, group `github.com/acme/joy/releases/download/{v}/`, leaf 1 |
| 3. `POST /v1/releases` `{"url":"https://github.com/Acme/JOY/releases/download/1.0.0/<h>.tar.zst"}`, no token | 201, group `github.com/Acme/JOY/releases/download/{v}/`, leaf 2 |
| 4. Read the tables | 2 groups and 2 permanent leaves for one release, and one repository name `acme/joy` |

## 8. Findings

| # | Finding |
| --- | --- |
| F1 | The letter case of `owner/repo` makes a second group and a second permanent leaf today (the proof is in section 7, Q-C7). Both labels of one URL use the spelling of that URL, so a pair sent with one spelling is consistent |
| F2 | Work for a pair. The job of the release reads 2 bundles for the kinds and sends 2 messages. Each of these 2 jobs reads the 2 kinds and then its own bundle. Total: about 8 downloads. An `edited` event sends the messages again, and each ends at the pre-read |
| F3 | D1: the second label is in the same statement, so the count does not change: 2 calls for a 201, 1 for a 200. The job of a release does not change |
| F4 | Memory: the bundles are read one after the other, so the peak is the larger one, not the sum. From the code, not measured. CPU: not measured |
| F5 | The reads of a 409 for a bare URL (N6): 1 D1 call, `GET /repos/{o}/{r}`, the release by tag, and one bundle. No `.roc-version`, no write. Before: 1 D1 call only. Bound: `IngestRoutes.post!` asks `RL_INGEST` before the D1 call, with the rate key of the client (the IPv4 address or the IPv6 /64, `R-PU34` row 1): at most 60 a minute, so at most 60 bundle reads a minute for each key (checked in the code and `wrangler.toml`; the 429 is the old case `ingest-limits/pu34-ip`). It does not bound two other paths: a `POST` with a token goes to `PublishRoutes.post!`, which has no limit, but only a valid OIDC token of that repository gets to the pre-read; and the queue jobs |
| F6 | Cache: the drop after a write must use the settled group. `publish-after-ingest` fails when it uses the plain group |
| F7 | After a repository rename, an event of an old release with a bare app writes a new leaf under the new name. This is the behaviour of today for a package too. N8 stops only the reconcile |
| F8 | N6 and N7: a bare file is deleted and `joy-<same hash>` stays. The row gets `asset-replaced`, but the same bytes are still in the release |
| F9 | `refused!` raises an alert. A release with an occupied name can raise it again at each event, and with Q-C4 also at each new list |
| F10 | R-AP17 for the group `.../joy-` with no hash: the artifact of the app is in `artifacts`, but its row is in no list (N9 as written) |
| F12 | `worker/tests/tools/mk-reconcile.mjs` does not make the committed `reconcile/pu23-list` again: `expect/d1-calls` and one fixture were changed by hand after it. Only the message and the note changed here, in the generator and in the case |
| F11 | Live registry, read only, 2026-12-20: 487 rows, 339 bare, no row is derived by N10, no 2 groups differ only in letter case. 105 groups have an upper-case letter |

## 9. Verify results (test agent, red)

| Step | Result |
| --- | --- |
| check, fmt, l0 | pass |
| w0 | The counts of 3.1. 0 compile errors. Each red expect is a wrong value or `todo` |
| w1 | pass, 79. Two runs before it failed under a high machine load: one with `fetch failed` in `selftest/wrong-row`, one with no summary line. No file of W1 changed |
| W2 on the Worker of HEAD (`3e5f4441`) | 400 pass, 53 fail: the 24 cases of section 5 and 29 new cases. All fail by value (status, group, missing `apps`, messages). No `no fake route` |
| Worker build of the stub tree | Compiles for wasm32 with `--opt=dev` |
| Throwaway reference (removed) | w0 Worker 1284 of 1284, w0 records 269 of 269, W2 453 of 453 (a `--opt=dev` build). So the tests can all pass together |
| Mutants of the reference, only the `a314c1-*` cases | 6 of 6 killed: the file from the form (N7), facts on the first form, no kind in `newest_sql`, the cache drop on the plain group, no conflict after the kind, the name in the skip key (N8). A 7th (no N5 in the ingest) had a compile error, so its result does not count. For the answers of section 7: 5 of 5 killed, each by its own case: a derived row with no `is_app`, N5 for an existing row, the kind before the version in `newest_sql`, the old text of N10, no candidate for a swapped file |

Not tested:

| What | Why |
| --- | --- |
| `scripts/test.sh wbuild` on this tree | It builds with `--opt=speed`. The reference and the mutants ran on `--opt=dev` builds. The code agent runs the real step |
| CPU and memory of 2 large bundles | The fixtures are small. Needs a measurement on a deployed Worker |
| L2, L3, the contract cases `cw*` | No flow of `tln` changes. Not run |
| W2: a second run with a new list after a swap | Q-C9 is accepted. W0 has the recommendation |

## 10. Verify results (code agent)

| Step | Result |
| --- | --- |
| check, fmt, l0 | pass |
| w0 | pass: 269 of 269 (records), 1284 of 1284 (Worker) |
| w1 | pass |
| wbuild | **Not done: 2 attempts, each stopped at the limit of 600 s** (`--opt=speed`, with other heavy work on the machine). No third attempt (the rule of this slice). The same sources build with `--opt=dev` in 2 s, with 0 warnings. CI must do this build before a deploy |
| w2 | 453 of 453 on the `--opt=dev` build, by `worker/tests/run.mjs`. Not run on a `--opt=speed` build |
| wtrap, registry-contract | pass on the `--opt=dev` build, started by hand because the steps need wbuild: 9 causes; 10 of 10 scenarios |
| l2 | pass |

Mutants (a `--opt=dev` build of a copy, W0 and only the `a314c1-*` cases of W2): 10 of 10 killed.

| Mutant | Killed by |
| --- | --- |
| A package gets the derived label | W0, 1 |
| The kind is not the one of the archive (always `App`) | W2, 18 |
| N5 for an old row in the webhook job | W2, 1: `webhook/a314c1-job-occupied-later-comes-back` |
| N5 and N1 for an old row in the reconcile | W0, 2 (no W2 case) |
| The recorded file from the group and the hash (`asset-replaced` for a derived row) | W0, 10. W2, 6 |
| A derived row in `releases` | W0, 9. W2, 8 |
| The facts of a new release on the plain label | W2, 1: `publish/a314c1-publish-app-facts` |
| An app after the platform is refused | W0, 1. W2, 12 |
| The write for a row that was found uses the form of the URL | W2, 1: `publish/a314c1-publish-after-ingest` |
| The conflict line has the group of the URL | W2, 1: `webhook/a314c1-job-app-replaced` |

### 10.1 Reads of each path, for a URL with no file prefix

From the code and the `expect/d1-calls` and `github.log` files. "Bundle" is one archive read.

| Path | D1 before | D1 now | GitHub before | GitHub now |
| --- | --- | --- | --- | --- |
| New label, ingest, one file | 2 | 2 | Repository, release, 1 bundle, `.roc-version` | The same |
| New label, ingest, a pair, the package | 2 | 2 | The same with 2 bundles | The same |
| New label, ingest, a pair, the app | 1 (422) | 2 (201) | Repository, release, 2 bundles | The same and `.roc-version` |
| Same hash and provenance (200) | 1 | 1 | None | None |
| Another hash (409), ingest | 1 | 1 | None | Repository, release, 1 bundle (2 for a pair) |
| Another hash (409), publish | 1 | 1 | None | Release, 1 bundle (2 for a pair) |
| Another hash, job of a label | 1 pre-read | 1 pre-read | As the job of the release | Also the release and 1 bundle |
| A URL with a prefix, each path | No change | No change | No change | No change |

### 10.2 Remarks

| # | Remark |
| --- | --- |
| V1 | The job writes the line `index label conflict` (no alert) also when the conflict is found only by the trigger in the write batch (a race). Before, this case gave `index job refused` and an alert. No test has this case |
| V2 | A 409 of a bare URL now comes after the owner limit (429) and after the identity check (403), because the label is not known before |
| V3 | An app that is in the index with the plain label (before this slice) keeps it. The reconcile counts its row as a row of a package, because its group has no file prefix (N10). So a platform that is added to that release is a candidate at each new list, and its job ends with the conflict line (the cost of Q-C9) |
