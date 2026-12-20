# Slice 314c2b: `tln publish`, `tln yank` and `tln audit` for an app with no file prefix

Status: red tests approved by the user (2026-12-20), with the answers Q-b1 to Q-b6 (section 6). Tests for Q-b1 and Q-b4 added (test agent), waiting for the human review of those. Source: `docs/slices/314c-app-name.md` (accepted, Design Q724; rules N17, N18, N9), `docs/slices/314c1-registry.md` (done, live; the exact answers of the registry), `docs/slices/314c2-tln.md` (c2a, done). Next: the human reads sections 4 to 7, then the code agent writes the code (section 8).

Words: a **bare** file is `<hash>.tar.zst`. A **pair** is one bare app and one bare package or platform in one release. The **derived** name of `owner/repo` is `owner/repo/<shown>` (`niclas-ahden/joy` gives `niclas-ahden/joy/joy`). A **derived row** is a row of the answer member `apps`: its `group` ends with the derived prefix (`.../{v}/joy-`) and its `url` is the real URL (no prefix).

## 1. Scope

| Part | Content | Rules |
| --- | --- | --- |
| `tln publish` | A pair with no file prefix gives 2 writes: the package or platform first, then the app. The result line, the `--json` object and the error text name the app `owner/repo/<derived>`. An app that is alone in its release is named in the same way. | N17 |
| `tln yank` | `tln yank <tag>` yanks the package, as today. `tln yank --tool <tag>` yanks the app. A release that has only an app needs no flag. `--undo` and `--reason` work for both. | N18 |
| `tln audit` | A project tool (`[tools]`) whose `url` has no prefix is found in `apps` of the closure answer (R-AP17). A yanked or withdrawn app gives its finding. The audit of a package never reads `apps`. | N9, R-AU1, R-PT8 |
| Not in this slice | The site (c3). `direct` (no yank data). The letter case of a name (finding F1 of slice 314c1). A case of `publish` and `yank` against the real Worker (section 6, Q-b5). | - |

`LogProof` is not used by these 3 commands (`grep`: only `AppName`, `InstallFlow`, `LogCheck`). `UnknownValues` is used by the resolve (`PickFlow`) only, never by `audit`: no change there.

## 2. Rules, as `tln` behaviour

| Id | `tln` behaviour | Pure function (the test target) |
| --- | --- | --- |
| N17 (1) | After the bundle reads (J18 to J20, as today), a pair with **no** file prefix gives 2 writes in this order: the package or platform, then the app, whatever the order of the assets. A pair with a **real** prefix (`engine-` two times) gives one write, the package (N4, slice 313): the registry gives that app no label. The failures (2 apps, 2 non-apps, an unreadable bundle, a network fault) are those of today. | `Publish.writes` (new). `Publish.settle` stays |
| N17 (2) | The 2 writes use one OIDC token and the rules of R-PUB2 for several packages: a failure stops after the earlier writes, and the earlier result lines stay. A refusal of the first write means no request for the app. A run again is safe: a write that exists gives 200 and the line `is published already` (R-PU14). | the flow (L2) |
| N17 (3) | The write of the app has no API check (R-PUB4 item 13). The check is for a package: an app has no API, and a second check of the bare group would run `roc bump` on the same file again (a proposal, Q-b2). The facts of the app are read as for any URL (R-PUB3). | the flow (L2) |
| N17 (4) | The name of a written release comes from the answer of the registry, not from a bundle read. A row that is derived (N10: the last segment of `group` is a file prefix, and the file of `url` has none) gives the name of its group (N12). So an app that is alone in its release (one bare asset, no bundle read, J18) is named `owner/repo/<derived>` too. Any other row keeps the name of today. | `Publish.named` (new) |
| N18 (1) | `tln yank <tag>`: the one row of `releases` with the tag that is NOT an app (kind package, platform, or not known). A release with a package and an app that has a real prefix (both in `releases`) yanks the package; today it is an internal error. If `releases` has no non-app row, but one app row (a real-prefix app alone), that row is yanked, as today. If `releases` has no row, the row of `apps` (a release that has only a derived app). | `YankCheck.target` (new) |
| N18 (2) | `tln yank --tool <tag>`: the row of `apps` with the tag. If `apps` has none: the one row of `releases` with the tag and `kind` app (a real prefix; Q-b1). A row with no known kind is never read as an app (beside an app it counts as a non-app: a proposal). A release that has no app: exit 2 with the text P3, after the read of R-AP1 and before the token. The route is by log index: no change. | `YankCheck.target`, `Args` |
| N18 (4) | 2 or more rows on the chosen side (2 apps, or 2 non-apps) are still the internal error `the registry gave 2 releases for the tag <tag> (log indexes <a>, <b>)`. The indexes are those of the rows of the chosen side only. | `YankCheck.target` |
| N18 (3) | `--tool` is a flag of `yank`. It takes no value. The dispatcher of `--tool` (`Run.dispatch!`, `Run.check_refs`) must not send `yank --tool` to `ToolsFlow`. | `Args`, the flow |
| Q-b4 (R-AU9) | An `[audit] ignore` item or `--ignore` item matches the finding of a derived tool by the derived name (`acme/qux/qux@1.0.0:yanked`) and by `owner/repo` (`acme/qux@1.0.0:yanked`, the name of the key `ref`; one tool, N15). The letter case does not count. An item of another repository, another file prefix, another version or another reason does not match. The item is then `unused` (R-AU11). A finding of a package (no `tool`) is matched by its own name only: `acme/qux/qux@...` does not ignore a package `acme/qux`. | `AuditCheck.ignore` |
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

### 3.1 L0 (pure): `tests/unit/AppPubTest.roc`, driver `tests/unit/l0-37.roc`. 29 expects (the numbers 21 to 29 are the expects of Q-b1 and Q-b4; the lines are after the new expects were added)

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
| 9 | 168 | `target`: `--tool` and a package only (also a row of `releases` with no known kind): the text P3, kind `Usage` (comment corrected: the row `r_engine` has no kind) | N18 (2), Q-b1 | red: todo |
| 10 | 175 | `target`: 2 rows on the chosen side is `Internal`; the other side does not count; a row with no known kind counts as a non-app (comment corrected, same values) | N18 (4), Q-b1 | red: todo |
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
| 21 | 200 | Q-b1: no flag, a package (or a platform) and a real-prefix app (kind app) in `releases`: the non-app row is yanked, in both orders; the name is `niclas-ahden/joy` | N18 (1), Q-b1 | red: todo |
| 22 | 207 | Q-b1: no flag, only a real-prefix app: it is yanked as today; a row of `releases` wins over a derived row of `apps` | N18 (1), Q-b1 | red: todo |
| 23 | 213 | Q-b1: `--tool`: no row in `apps` gives the one app row of `releases`, name `niclas-ahden/joy/engine` (the name of its group); a row of `apps` wins | N18 (2), Q-b1 | red: todo |
| 24 | 220 | Q-b1: a row with no known kind is never an app: no flag yanks it (not the app beside it); `--tool` yanks the app beside it; `--tool` with it alone is P3 | N18, Q-b1 | red: todo |
| 25 | 227 | Q-b1: 2 non-apps (the package and the row with no kind), or 2 apps: the internal error, with the indexes of the chosen side only | N18 (4), Q-b1 | red: todo |
| 26 | 412 | Q-b4: an item `owner/repo` and the derived name ignore the finding of a derived tool; the letter case does not count | R-AU9, Q-b4, N15 | red by value |
| 27 | 419 | Q-b4 guard: another repository, prefix, version or reason does not match; the item is `unused` | R-AU9, R-AU11 | green |
| 28 | 430 | Q-b4: a matching item next to a non-matching one: only the second is `unused` | R-AU11, Q-b4 | red by value |
| 29 | 436 | Q-b4 guard: a package entry (and a plain-group tool) is matched by its own name only | R-AU9, N15 | green |

Result: 6 passed (16 to 19, 27, 29), 23 failed (16 by `todo`: 1 to 11 and 21 to 25; 7 by value: 12 to 15, 20, 26, 28), 0 compile errors. All other L0 files pass (35 old drivers).

### 3.2 L2 (`tests/commands/cases/`): 19 new cases, 16 red, 3 green guards (the cases of Q-b1 and Q-b4 are the last 3 rows of this table above `audit/n9-yanked-app`)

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
| `yank/n18-real-prefix-app` | Q-b1. A package (41, kind package) and an app with the real prefix `engine-` (43, kind app), both in `releases`. Run 1 `yank 0.35.0` yanks the package (41). Run 2 `yank --tool 0.35.0 --reason bad-build` yanks the app (43), name `acme/joy/engine` | N18, Q-b1 | red: run 1 is the internal error (log indexes 41, 43), run 2 stops at the flag |
| `yank/n18-real-prefix-app-alone` | Q-b1. Only the app `engine-` (43). Run 1 `yank 0.35.0 --reason old` yanks it with no flag (a guard: as today, name `acme/joy`). Run 2 `yank --tool 0.35.0 --undo` removes the yank (DELETE 43), name `acme/joy/engine` | N18, Q-b1 | red: run 2 stops at the flag; run 1 passes |
| `audit/n9-ignore-derived` | Q-b4. The derived tool `fmt` is yanked (as `n9-yanked-app`). Run 1 `--ignore acme/fmt@1.0.0:yanked` ignores it (exit 0). Run 2 `--ignore acme/fmt/fmt@1.0.0:yanked` the same. Run 3 `--ignore acme/fmt/other@1.0.0:yanked` does not: the finding stays (exit 21) and `unused ignore: ...` | R-AU9 to R-AU11, N9, Q-b4 | red: `not checked` in all runs (N9 is not built); after N9 only run 1 needs Q-b4 (L0 26 shows that alone) |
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

## 4. Old tests that change

| Test | Old | New | Reason |
| --- | --- | --- | --- |
| `publish/a313-app-beside-platform` (L2, slice 313) | Published only the platform: `published acme/joy 0.35.0: AEVC...` | **Deleted** (the lead, 2026-12-20). `publish/n17-pair` has the same world and the new expectation: also `published acme/joy/joy 0.35.0: G8My..., no facts sent`, the warning of the facts of the app, and the second POST | N17 |
| `tests/tools/mk-a313-publish.py` | Made the deleted case | The call is removed and a comment says why. It makes only `a313-two-packages-stop` now. `docs/slices/313-app-beside-platform.md` line 170 names the deleted case | the same |
| `research/slice-314c2b-gen/gen_publish_yank.py`, `gen_audit.py` | Wrote the cases of this slice (and `gen_publish_yank.py` copied the deleted case) | They stop with a message at the start, so that they never write over a committed case. They stay as the record of the method. The new generator `gen_q.py` writes new dirs only and stops when a dir is there | rule of the lead |

Tests of this slice that were changed after the review (all by the test agent; the values do not change, the new rules only change what they mean):

| Place | Before | After | Reason |
| --- | --- | --- | --- |
| `AppPubTest.roc`, comment of the expect of row 5 (line 168) | `A real-prefix app in releases is not read as an app.` | `A row of releases with no known kind (r_engine) is not read as an app (Q-b1): the text is the same.` The values are the same (the row has no `kind` member) | Q-b1: a real-prefix app that HAS kind app is now yanked |
| `AppPubTest.roc`, comment of the expect of row 7 (line 175) | `A row of the other list does not count.` | adds: a row with no known kind counts as a non-app. The values are the same | Q-b1 |
| `AppPubTest.roc`, comment of `r_engine` | `A real prefix: an app with the file engine- is in releases, not in apps.` | `A row of releases with a real prefix and NO known kind ... never read as an app` | Q-b1 |
| `YankCheck.roc`, doc of the stub `target` | the table of 8 rows | the table of 10 rows (rows 1, 2, 6, 7, 9 are new or changed) | Q-b1 |
| `yank/n18-pair`, `n18-tool-no-app` | not changed | not changed: no expected file of an approved L2 case changes | - |

All 1177 old L2 cases (less the deleted one: 1176) and all old L0 files pass today (section 7). `publish/a313-two-packages-stop` (2 non-apps) and `pf6`, `pc10*` are not changed by the rules. `Publish.settle` keeps its old tests.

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
| P8 | `yank --tool` of an app that has a real prefix | The line has the name of its group: `yanked acme/joy/engine 0.35.0 (tag 0.35.0): bad-build`, `unyanked acme/joy/engine ...` (N12). `yank` with no flag of a package or of a real-prefix app alone keeps the name `acme/joy` (as today) |
| P9 | `audit` ignore line | The line `ignored: <item>` has the item as written (`ignored: acme/fmt@1.0.0:yanked`), the finding keeps the derived name (`acme/fmt/fmt`). An item that does not match is `unused ignore: <item>` |
| P7 | Help of `yank` | `--tool  Yank the app of the release, not its package` (the code agent adds it to `Help.roc`; no test reads it today) |

## 6. Questions (TW17) and the answers of the user (2026-12-20)

| # | Question | Answer | Tests |
| --- | --- | --- | --- |
| Q-b1 | `--tool` for an app with a REAL prefix (`engine-`): its row is in `releases`, not in `apps` | Accepted as recommended: `--tool` takes `apps`; with no row of the tag there, the one row of `releases` with `kind` app. With no flag, a release with a package and a real-prefix app yanks the one row that is not an app (today an internal error). A real-prefix app alone is yanked as today. A row with no known kind is never read as an app. 2 apps or 2 non-apps: the internal error stays, with the indexes of the chosen side only. **Proposal of the test agent (not in the answer):** a row with no kind beside an app counts as NOT an app, so with no flag it is yanked and the app is not | L0 21 to 25, 9, 10; L2 `yank/n18-real-prefix-app`, `n18-real-prefix-app-alone` |
| Q-b2 | No API check for the write of the app | Accepted | `n17-pair*`, `n17-app-409*`, `n17-rerun`, `n17-app-exists` |
| Q-b3 | An app alone is named from the answer, with no bundle read | Accepted | `n17-app-alone` |
| Q-b4 | An ignore item for a derived tool: both `acme/fmt/fmt@...` and `acme/fmt@...` | Accepted: both names, the letter case does not count. Only for the finding of a derived tool: an item of another repository or another file prefix does not match, and a package entry is not changed | L0 26 to 29; L2 `audit/n9-ignore-derived` |
| Q-b5 | A real-Worker case for `publish` and `yank` needs a token route in `serve.mjs` | Accepted: not in this slice | - |
| Q-b6 | A `yanked` member in the seed tool | Accepted: in the slice of Q-b5 | - |
| Q-b7 | `direct` with a derived tool | Not asked. Not in this slice | - |

New questions of the test agent:

| # | Question | Recommendation |
| --- | --- | --- |
| Q-b8 | Q-b4: the item `acme/fmt@1.0.0:yanked` and a PLAIN-group tool (an older registry: a bare app row in `releases`, entry name `acme/fmt`) are the same name, so it matches today. What about the derived item `acme/fmt/fmt@...` for such a tool (N15: one tool)? | Yes, it matches too (`AppName.same_tool`), but only for an entry that has a `tool` key. The test (L0 29) shows only the guards that do not change: a package is matched by its own name; the tool with a plain group by its own name. The case "derived item, plain-group tool" is left out |
| Q-b9 | Q-b1 and the name in the result line of `yank` for a real-prefix app: `acme/joy/engine` with `--tool`, `acme/joy` with no flag (as today, also for a prefixed package). Is the difference right? | Yes for now (no flag does not change). A later slice can give a prefixed package its full name too |

## 7. Run results

| Step | Result |
| --- | --- |
| `scripts/test.sh check fmt` (after `roc fmt` of the new test file) | pass |
| `scripts/test.sh l0` | 35 old drivers pass. `l0-37` (new): 29 expects, 6 passed, 23 failed (16 `todo`, 7 by value), 0 compile errors |
| `scripts/test.sh l2` (full, 1195 cases, after the deletion of `a313-app-beside-platform`) | 1179 passed, 16 failed: the 16 new red cases of 3.2. All 1176 old cases pass. The 3 guards pass. Time 41.1 s under load (budget 30 s; WARN only) |
| `scripts/test.sh registry-contract` (with `ROC_WORKER`, wbuild 138.8 s, `--opt=dev`) | 12 passed, 1 failed: `cw12-audit-derived-app`, by value (see 3.3) |
| Reason of each red | Read from the diff of each case, not baked. L2 `n17-app-alone` and `audit/n9-*`: only the lines that the rule changes differ (the name, the count, the note); calls, tree and stderr of the rest are equal to the hand-written expectation, so the expected files are consistent with the flow of today |

How the expected files were made:

| Group | Method |
| --- | --- |
| `publish/n17-*` (red) | Copies of `a313-app-beside-platform`. The expected files are written by hand from N17: the calls of `pc10-second-fails` are the model of 2 writes. `research/slice-314c2b-gen/gen_publish_yank.py` writes them. Not baked |
| `yank/n18-*` (red) | Copies of the fixtures of `yk1-yank-undo` with the release `acme/joy` 0.35.0, the package 41 and the app 42. Written by hand by the same script |
| `yank/n18-real-prefix-*`, `audit/n9-ignore-derived` | `gen_q.py`: the yank cases are written by hand (fixtures of `yk1`). The audit case has an analog baked with today's code in `.tmp/analog2` (read by hand), then the final case: the first item is `acme/fmt@...` in place of `acme/fmt/fmt@...` in the text |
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
