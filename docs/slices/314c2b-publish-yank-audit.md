# Slice 314c2b: `tln publish`, `tln yank` and `tln audit` for an app with no file prefix

Status: red tests written (test agent), waiting for the human review. Source: `docs/slices/314c-app-name.md` (accepted, Design Q724; rules N17, N18, N9), `docs/slices/314c1-registry.md` (done, live; the exact answers of the registry), `docs/slices/314c2-tln.md` (c2a, done). Next: the human reads sections 4 to 7, then the code agent writes the code (section 8).

Words: a **bare** file is `<hash>.tar.zst`. A **pair** is one bare app and one bare package or platform in one release. The **derived** name of `owner/repo` is `owner/repo/<shown>` (`niclas-ahden/joy` gives `niclas-ahden/joy/joy`). A **derived row** is a row of the answer member `apps`: its `group` ends with the derived prefix (`.../{v}/joy-`) and its `url` is the real URL (no prefix).

## 1. Scope

| Part | Content | Rules |
| --- | --- | --- |
| `tln publish` | A pair with no file prefix gives 2 writes: the package or platform first, then the app. The result line, the `--json` object and the error text name the app `owner/repo/<derived>`. An app that is alone in its release is named in the same way. | N17 |
| `tln yank` | `tln yank <tag>` yanks the package, as today. `tln yank --tool <tag>` yanks the app. A release that has only an app needs no flag. `--undo` and `--reason` work for both. | N18 |
| `tln audit` | A project tool (`[tools]`) whose `url` has no prefix is found in `apps` of the closure answer (R-AP17). A yanked or withdrawn app gives its finding. The audit of a package never reads `apps`. | N9, R-AU1, R-PT8 |
| Not in this slice | The site (c3). `direct` (no yank data). The letter case of a name (finding F1 of slice 314c1). The yank of an app that has a REAL file prefix (question Q-b1). A case of `publish` and `yank` against the real Worker (section 6, Q-b5). | - |

`LogProof` is not used by these 3 commands (`grep`: only `AppName`, `InstallFlow`, `LogCheck`). `UnknownValues` is used by the resolve (`PickFlow`) only, never by `audit`: no change there.

## 2. Rules, as `tln` behaviour

| Id | `tln` behaviour | Pure function (the test target) |
| --- | --- | --- |
| N17 (1) | After the bundle reads (J18 to J20, as today), a pair with **no** file prefix gives 2 writes in this order: the package or platform, then the app, whatever the order of the assets. A pair with a **real** prefix (`engine-` two times) gives one write, the package (N4, slice 313): the registry gives that app no label. The failures (2 apps, 2 non-apps, an unreadable bundle, a network fault) are those of today. | `Publish.writes` (new). `Publish.settle` stays |
| N17 (2) | The 2 writes use one OIDC token and the rules of R-PUB2 for several packages: a failure stops after the earlier writes, and the earlier result lines stay. A refusal of the first write means no request for the app. A run again is safe: a write that exists gives 200 and the line `is published already` (R-PU14). | the flow (L2) |
| N17 (3) | The write of the app has no API check (R-PUB4 item 13). The check is for a package: an app has no API, and a second check of the bare group would run `roc bump` on the same file again (a proposal, Q-b2). The facts of the app are read as for any URL (R-PUB3). | the flow (L2) |
| N17 (4) | The name of a written release comes from the answer of the registry, not from a bundle read. A row that is derived (N10: the last segment of `group` is a file prefix, and the file of `url` has none) gives the name of its group (N12). So an app that is alone in its release (one bare asset, no bundle read, J18) is named `owner/repo/<derived>` too. Any other row keeps the name of today. | `Publish.named` (new) |
| N18 (1) | `tln yank <tag>`: the row of `releases` with the tag. If `releases` has none, the row of `apps` with the tag (a release that has only an app). | `YankCheck.target` (new) |
| N18 (2) | `tln yank --tool <tag>`: the row of `apps` with the tag. A release that has only a package: exit 2 with the text P3, after the read of R-AP1 and before the token. The route is by log index: no change. | `YankCheck.target`, `Args` |
| N18 (3) | `--tool` is a flag of `yank`. It takes no value. The dispatcher of `--tool` (`Run.dispatch!`, `Run.check_refs`) must not send `yank --tool` to `ToolsFlow`. | `Args`, the flow |
| R-AU1, N9 | For an entry with a `tool` key (a project tool), when no row of `releases` has its hash, group and version: the row of `apps` with the same hash, the same version and the derived group of the repository of its URL (N13). The finding has the derived name and the derived group. Any other entry (a package) never reads `apps`. | `AuditCheck.state_of`, `AuditCheck.of_answer` |

How the pieces fit:

```mermaid
flowchart LR
    A["release read + bundle reads"] --> B["Publish.writes (N17)"]
    B -->|"package, then app"| C["one!: facts, API check (package only), POST"]
    C --> D["Publish.named: name from the answer row (N10, N12)"]
    E["R-AP1 answer: releases + apps"] --> F["YankCheck.target (N18)"] --> G["PUT / DELETE by log index"]
    H["R-AP17 answer: releases + apps"] --> I["AuditCheck.state_of (tool entries only)"] --> J["finding with the derived name"]
```

## 3. Cases

### 3.1 L0 (pure): `tests/unit/AppPubTest.roc`, driver `tests/unit/l0-37.roc`. 20 expects

| # | Line | What it shows | Rules | Now |
| --- | --- | --- | --- | --- |
| 1 | 48 | `Publish.writes`: a bare pair gives `[package, app]` for the 3 orders and kinds (app first, platform first, package) | N17 | red: todo |
| 2 | 57 | `Publish.writes`: a pair with prefix `engine-` gives the package only, for both orders | N4, N17 | red: todo |
| 3 | 64 | `Publish.writes`: the failures equal those of `Publish.settle` (kind and text) for 6 pairs of reads | N17, J20 | red: todo |
| 4 | 90 | `Publish.named`: derived row gives `joy/joy`; `roc-x` gives `roc-x/x`; the case of the group stays | N17, N10, N12 | red: todo |
| 5 | 100 | `Publish.named` guard: plain row, real prefix `engine-`, `{}` and `nope` give the fallback | N10 | red: todo |
| 6 | 141 | `YankCheck.target`, no flag: the package of a pair, with and without `apps` | N18 (1) | red: todo |
| 7 | 149 | `target`: `--tool` gives the app of a pair; an app-only release needs no flag | N18 (1), (2) | red: todo |
| 8 | 158 | `target`: no row of the tag (another version, 404): the text of `release`, with and without `--tool` | N18 | red: todo |
| 9 | 168 | `target`: `--tool` and a package only (also a real-prefix app in `releases`): the text P3, kind `Usage` | N18 (2) | red: todo |
| 10 | 175 | `target`: 2 rows in the chosen list is `Internal`; the other list does not count | N18 | red: todo |
| 11 | 184 | `target` guard: a body that is no list gives the failure of `release` | N18 | red: todo |
| 12 | 191 | `Args`: `yank --tool <tag>` parses (tag stays the operand, any order); `publish`, `audit`, `move` still refuse it; `update --tool` still parses | N18 (3), R-FL12 | red by value: `flag '--tool' is not for 'yank'` |
| 13 | 261 | `of_answer`: a yanked derived app of a tool is a finding `acme/qux/qux`, derived group, `why`, yank reason, key `qux`; the fix is `tln update --tool qux` | R-AU1, R-AU8, N9 | red by value: unindexed |
| 14 | 270 | a live derived app is counted, no finding, not unindexed | R-AU1, N9 | red by value |
| 15 | 276 | `asset-replaced` and `deleted` of a derived app; a yank wins (R-AU13) | R-AU2, R-AU13 | red by value |
| 16 | 285 | guard: other hash, other version, other repository, other prefix, plain group: not a row of the entry | N13 | green |
| 17 | 296 | guard: the audit of a package never reads `apps` | R-AU1, R-AP17 | green |
| 18 | 315 | guard: an older registry (`apps` empty, row in `releases`): as today, name `acme/qux` | R-AU1 | green |
| 19 | 322 | guard: a tool with a package URL keeps its row of `releases` | R-AU1 | green |
| 20 | 330 | `state_of` of a tool entry gives the row of `apps` and its `repos` item | R-AU1, N9 | red by value |

Result: 4 passed (16 to 19), 16 failed (11 by `todo`: 1 to 11; 5 by value: 12 to 15, 20), 0 compile errors. All other L0 files pass (35 old drivers).

### 3.2 L2 (`tests/commands/cases/`): 16 new cases, 13 red, 3 green guards

| Case | What it shows | Rules | Now |
| --- | --- | --- | --- |
| `publish/n17-pair` | The pair of `a313-app-beside-platform` (assets app, platform). 2 writes, 1 token: the platform, then the app. The app has its facts read and its warning, and no API check. Lines `published acme/joy ...` and `published acme/joy/joy ...` | N17 | red: only the platform is written |
| `publish/n17-pair-json` | The same with `--json`: `data.publish` has 2 objects, the second has `repository` `acme/joy/joy` | N17, R-OUT4 | red: one object, not a list |
| `publish/n17-app-alone` | One bare asset (an app). No bundle read. The answer has the derived group: the line names `acme/joy/joy` | N17 (4), N10 | red: the line has `acme/joy` (the only difference) |
| `publish/n17-app-409` | The platform gives 201, the app gives 409 `label-conflict`. The platform line stays, the error follows, exit 20 | N17 (2), R-E6 | red: exit 0, no app write |
| `publish/n17-app-409-json` | The same with `--json`: `error.details.published` has the platform | N17 (2), R-J5 | red: exit 0 |
| `publish/n17-rerun` | A run again: the platform gives 200 (`is published already`), the app gives 201. Safe, no flag | N17 (2), R-PU14 | red: only one line |
| `publish/n17-app-exists` | The app is there before (200, `acme/joy/joy 0.35.0 is published already`), the platform is new (201) | N17, R-PU14 | red: one line |
| `publish/n17-package-409` | **Guard.** The first write gives 409: exit 20, no facts read and no request for the app | N17 (2) | green (baked with today's code) |
| `publish/n17-prefixed-pair` | **Guard.** A pair with the real prefix `engine-`: one write, `published acme/joy/engine ...` | N4 | green (baked with today's code) |
| `yank/n18-pair` | Run 1 `yank 0.35.0`: the package (41), name `acme/joy` (guard inside). Run 2 `yank --tool 0.35.0 --reason bad-build`: the app (42), name `acme/joy/joy`. Run 3 the same with `--json` | N18 | red: runs 2 and 3 exit 2 (`flag '--tool' is not for 'yank'`); run 1 passes |
| `yank/n18-app-only` | `releases` is `[]`, `apps` has the app. Run 1 `yank 0.35.0` needs no flag. Run 2 `yank --tool 0.35.0 --undo` does DELETE | N18, N9 | red: `no indexed release`; then the flag |
| `yank/n18-tool-no-app` | Run 1 `yank --tool 0.35.0` on a package-only release: exit 2, text P3, no token, no PUT. Run 2 `--tool` with another tag: the `no indexed release` text. Run 3 (guard) `yank 0.35.0` works | N18 (2) | red: runs 1, 2 stop at the flag |
| `audit/n9-yanked-app` | `[tools]` URL with no prefix; the row (yanked, "bad build") is only in `apps`. Finding `yanked fmt 1.0.0 acme/fmt/fmt`, exit 21, fix `tln update --tool fmt`. Run 2 `--json` | R-AU1, R-AU8, N9 | red: `not checked`, exit 0 |
| `audit/n9-live-app` | The row is live: `3 packages checked`, no finding, no note, exit 0 | R-AU1, N9 | red: `2 packages`, the note |
| `audit/n9-withdrawn-app` | The row is withdrawn `asset-replaced`: finding, exit 21 | R-AU2, R-AU3, N9 | red: `not checked`, exit 0 |
| `audit/n9-package-ignores-apps` | **Guard.** A header package (bare URL) has no row in `releases` but one in `apps`: `not checked`, the package is never read from `apps` | R-AU1, R-AP17 | green (baked with today's code) |

An older registry (an answer with no `apps`) is the existing cases: `audit/au1-tool` (row in `releases`, plain group), `yank/yk1-yank-undo`, `publish/pu1-publish-ok`. They pass today and must pass after.

### 3.3 L3 against the real Worker: `registry/cw12-audit-derived-app` (tag `worker`, group `registry-contract`)

| Item | Content |
| --- | --- |
| What | `tln audit` of a project with the tool `qux` (URL with no prefix) against the real Worker of slice 314c1. The seed is one derived app of `acme/qux` 1.1.0 (`mk-l3w-seed.mjs` with `bare_url`, `prefix`: no new tool member). The closure query names the hash, so the Worker gives the row in `apps` (R-AP17, N9). Expected: `audit: 1 packages checked (registry)`, no finding, exit 0 |
| Red now | `audit: 0 packages checked (registry)` and `note: not checked: acme/qux 1.1.0: the registry has no release of it`. The other 12 cases of the group pass. Only `stdout` differs: `worker.log`, `http.log` and `tree.diff` are the same today and after |
| Why no `publish` or `yank` here | The Worker checks an OIDC token against a JWKS. The test keys are made new for each run (`worker/tests/oidc.mjs`), and `tln` gets its token from `ACTIONS_ID_TOKEN_REQUEST_URL`. The fake server of an L3 case serves static files, so it cannot sign a token with the key of that run. It needs a new route in `serve.mjs` that signs a token (test infrastructure, no secret from outside). The 2 halves are shown by W2 (`publish/a314c1-publish-app-facts`, `yank/a314c1-yank-app-of-pair`, in slice 314c1) and L2 (above). See Q-b5 |
| Why no yank in the audit case | The seed tool has no `yanked` member. The yanked app is shown by L2 `audit/n9-yanked-app` and W2 `closure/a314c1-closure-apps` |

## 4. Old tests that change (not changed here)

| Test | Old | New | Reason |
| --- | --- | --- | --- |
| `publish/a313-app-beside-platform` `expect/stdout` | `published acme/joy 0.35.0: AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU, no facts sent` only | the same line, then `published acme/joy/joy 0.35.0: G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA, no facts sent` | N17: the app is written |
| the same, `expect/stderr` | the warning and the note | at the end also `warning: no probe facts for G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA: run tln probe --range <bundle file> before tln publish` | N17 (3): facts of the app |
| the same, `expect/calls.log` | ends with the one POST of the platform | after it: `db_query ... facts_of=G8My...` and a second `http_send POST` with `{"url":".../G8My....tar.zst"}` (same token, no `http_get` of a group) | N17 |
| the same, `fx/http/127.0.0.1%3A9/v1/releases.POST.2` and `.meta` | do not exist | a 201 answer with the derived row (the fake has no route for the second POST) | N17 |
| the same, `rules` | `The app is not published.` | the text of `n17-pair` | N17 |

Recommendation: replace `a313-app-beside-platform` by `publish/n17-pair`. They have the same world and the same inputs. `n17-pair` is the new expectation. Nothing else changes in an old test: all 1177 old L2 cases and all old L0 files pass today (section 7). `publish/a313-two-packages-stop` (2 non-apps) and `pf6`, `pc10*` are not changed by the rules. `Publish.settle` keeps its old tests.

After the code, 2 old places can need a change that no test shows today: the help text of `yank` (`Help.roc` has the flag list per command, and the new flag needs a line), and `HelpTest`. The code agent tells the test agent (it does not edit tests, TW18).

## 5. Proposed output texts and `--json` (TW24, for the review)

| # | Item | Proposal |
| --- | --- | --- |
| P1 | Result line of `publish` for an app | The line of today with the name of the app: `published <owner>/<repo>/<derived> <tag>: <hash>, <n> facts sent`, or `<owner>/<repo>/<derived> <tag> is published already: <hash>, <n> facts sent`. The name comes from the answer (N17 (4)) |
| P2 | `publish --json` | `data.publish` is a list when there are 2 writes (as for 2 packages, slice 279b). `repository` of the app object is `owner/repo/<derived>`. No new member. In a failure, `error.details.published` has the objects of the writes that are done (P11 of slice 279c) |
| P3 | `yank --tool` on a release with only a package | Kind `Usage`, exit 2: `<owner>/<repo> has no app for the tag <tag>: the release has only a package. Run tln yank <tag> with no --tool to yank the package.` |
| P4 | `yank` line and `--json` for an app | The same lines as for a package, with the name of the app: `yanked acme/joy/joy 0.35.0 (tag 0.35.0): bad-build`, `unyanked acme/joy/joy ...`; `data.name` is `acme/joy/joy`. No new member (a consumer reads the name) |
| P5 | `audit` finding of a derived app | `name`, `group` and `why` are the derived ones (`acme/fmt/fmt`, `.../{v}/fmt-`), as for an app with a real prefix. The text line, the `--json` member and the ignore item use them. The key `tool` and the fix `tln update --tool <key>` do not change |
| P6 | No new note | The app write has no API check, so it has no `note: no earlier release ...`. The `warning: no probe facts` of the app is the text of R-PUB3 |
| P7 | Help of `yank` | `--tool  Yank the app of the release, not its package` (the code agent adds it to `Help.roc`; no test reads it today) |

## 6. Questions (TW17): each case that depends on an answer is left out of the tests

| # | Question | Recommendation | Left out |
| --- | --- | --- | --- |
| Q-b1 | `--tool` for an app with a REAL prefix (`engine-`): its row is in `releases`, not in `apps`. Today `tln yank <tag>` for a release with a real-prefix app and a package has 2 rows and gives an internal error. Does `--tool` also yank an app of `releases` (by the `kind` of the row)? | Yes: `--tool` takes `apps`; when `apps` has no row of the tag, it takes the one row of `releases` with `kind` app. The flag then means the app in every case. No change for a release with no app | The case (L0 and L2). `YankCheck.target` row 5 keeps this case an error until the answer |
| Q-b2 | The write of the app has no API check (R-PUB4 item 13, N17 (3)). Is this right? | Yes: an app has no API. A check with the bare URL would read the group of the package again and run `roc bump` a second time | The tests use the proposal. If the answer is different, `n17-pair*`, `n17-app-409*`, `n17-rerun`, `n17-app-exists` change (the calls and the notes) |
| Q-b3 | An app alone in its release (one bare asset): `tln publish` reads no bundle (J18), so it cannot know the kind. It runs the API check as for a package, and names the app from the answer. Should it read the bundle (one more download for each publish of a package) to skip the check? | No. The name from the answer is exact, and the check never stops the publish | - |
| Q-b4 | The name of an ignore item for a derived tool: `acme/fmt/fmt@1.0.0:yanked` (the name of the finding, P5). Does `acme/fmt@1.0.0:yanked` (the `ref` name of the key) also match, as N15 says that the two names are one tool? | Yes, both: `AppName.same_tool` in `AuditCheck.ignore` (R-AU9 `unused ignore` shows a stale item) | The ignore case. Only the derived name is tested |
| Q-b5 | A real-Worker case for `publish` and `yank` needs a route in `serve.mjs` that signs a token with the key of the run. Build it? | Not in this slice. W2 and L2 show each half. One slice for the route, then `cw13-publish-pair` and `cw14-yank-tool` | `cw*` of publish and yank |
| Q-b6 | The seed tool has no `yanked`. Add a `yanked` member for a yanked audit case (`cw12`) | Yes, 3 lines, in the slice that builds the route of Q-b5 | A yanked app in `cw12` |
| Q-b7 | `tln audit` with `direct` and a derived tool: `direct` has no yank data (R-AU4), but the release list must find the row of a bare URL by hash. Today the list sees 2 bare files as no candidate (R-DI4) | Not in this slice; `direct` shows only the note and the replaced asset. A check in slice c3 or a later slice | `direct` |

## 7. Run results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt` (after `roc fmt` of the new test file) | pass |
| `scripts/test.sh l0` | 35 old drivers pass. `l0-37` (new): 20 expects, 4 passed, 16 failed (11 `todo`, 5 by value), 0 compile errors |
| `scripts/test.sh l2` (full, 1193 cases) | 1180 passed, 13 failed: the 13 new red cases of 3.2. All 1177 old cases pass. The 3 guards pass. Time 31.2 s (budget 30 s; WARN only) |
| `scripts/test.sh registry-contract` (with `ROC_WORKER`, wbuild 138.8 s, `--opt=dev`) | 12 passed, 1 failed: `cw12-audit-derived-app`, by value (see 3.3) |
| Reason of each red | Read from the diff of each case, not baked. L2 `n17-app-alone` and `audit/n9-*`: only the lines that the rule changes differ (the name, the count, the note); calls, tree and stderr of the rest are equal to the hand-written expectation, so the expected files are consistent with the flow of today |

How the expected files were made:

| Group | Method |
| --- | --- |
| `publish/n17-*` (red) | Copies of `a313-app-beside-platform`. The expected files are written by hand from N17: the calls of `pc10-second-fails` are the model of 2 writes. `research/slice-314c2b-gen/gen_publish_yank.py` writes them. Not baked |
| `yank/n18-*` (red) | Copies of the fixtures of `yk1-yank-undo` with the release `acme/joy` 0.35.0, the package 41 and the app 42. Written by hand by the same script |
| `audit/n9-*` (red) | An ANALOG world (the tool URL has a real prefix `fmt-<hash>`, the row is in `releases`) was baked with today's code and read by hand; the final case has the bare URL and the row in `apps` (`gen_audit.py analog`, then `final`). The request and the other files are the same |
| Guards `n17-package-409`, `n17-prefixed-pair`, `n9-package-ignores-apps` | Baked with today's code (`UPDATE=1`, one case each) and read by hand: exit, stdout and stderr have no `/home/` path and no failure that is not the case |
| `cw12` | The fixtures are from `cw11-tool-derived`. `stdout` is hand-written; `worker.log`, `http.log` and `tree.diff` equal the actual files of today (the run showed no difference) |

No `tests/tools/mk-*.sh` ran. `worker/tests/tools/mk-l3w-seed.mjs` ran once, to a new file (`cw12/worker/seed.sql`).

## 8. Stubs and what the code agent builds

| File | Stub or change |
| --- | --- |
| `cli/lib/Publish.roc` | `Publish.Write : { url : Str, is_app : Bool }`; `writes : { tag, owner, repo, pair, first, second } -> Try(List(Publish.Write), Fail)` and `named : { owner, fallback, body } -> Str`: `crash "todo"`. (The field is `is_app`: `app` is a reserved word.) |
| `cli/lib/YankCheck.roc` | `target : { origin, owner, repo, tag, tool, status, body, source ?: Str } -> Try({ row : Release.Row, name : Str }, Fail)`: `crash "todo"`. `release` and `Done` do not change |

| Place | Change | Case |
| --- | --- | --- |
| `PublishFlow.release!` | Use `Publish.writes` for a `Pair`. The result is a list of `Publish.Write`. `One(url)` is `is_app: False` | n17-pair |
| `PublishFlow.flow!`, `one!` | Skip `check!` when `is_app`. `post!` keeps the body of the answer. The name is `Publish.named({ owner, fallback, body })` in place of the `repo` of `Ident.of_url` | n17-* |
| `Args.roc:527` | `--tool` for `yank` too. A `--tool` flag has no value | L0 12 |
| `Run.roc:132` `dispatch!`, `Run.roc:254` `check_refs` | `yank --tool` goes to `YankFlow`, not to `ToolsFlow` (a trap: the first line takes any command with `--tool`) | n18-pair |
| `YankFlow.flow!` | `tool` from `--tool`; `YankCheck.target` in place of `YankCheck.release`; the name for `YankCheck.answer` comes from `target`. P3 stops before the token | n18-* |
| `AuditCheck.state_of`, `of_answer`, `of_guarded` | For an entry with `tool` set and no row of `releases`: the row of `apps` (hash, version, `AppName.ident_of(url)` group). The finding gets the derived `name`, `group` and `why` | n9-*, L0 13 to 20 |
| `AuditFlow` | The same answer is used (it has `apps` already); no change to the query | cw12 |
| `Help.roc` | The line P7 for `--tool` of `yank` | - |
| Design | R-FL12 row `--tool`: add `yank`. R-CM21, R-PUB2 (a bare pair gives 2 writes), R-PUB4, R-CM14/R-AU1 (a tool in `apps`), the catalog rows `publish`, `yank`, `audit` | - |

## 9. Not verified

| What | Why |
| --- | --- |
| The L2 and L3 cases against green code | The code does not exist. The order of the calls of `n17-*` (no group read for the app, the facts before the POST) is the proposal of the test agent. The code agent tells the test agent about a different order |
| The text of the 409 of the app in a real registry | The fixture uses the detail of `Ingest.label_conflict` (`the label <group> <version> has the hash ... in the index, not ...`). The CLI prints the detail as it is |
| `publish`, `yank` and the audit of a YANKED app against the real Worker | Section 3.3 and Q-b5, Q-b6 |
| `scripts/test.sh l3` and the other L3 groups, W0 to W2, L1 | Nothing of them is changed. Not run |
| `direct` (Q-b7), `--offline` of the 3 commands | The rules do not change; the old cases for them pass |
| Mutants (revert check) | There is no code. The code agent and the test agent do the 5 to 10 mutants after the code (the most tricky: the app first in the write order; the API check for the app; `yank` of the package when `--tool` is set; `apps` read for a package in audit; the derived name for a plain row) |
