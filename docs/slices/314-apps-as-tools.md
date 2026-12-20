# Slice 314: the app of a release as a tool

Status: accepted by the user on 2026-12-19 (Design Q723, answers in section 10). 314a and 314b: tests next. 314c: later. It follows slice 313 (the platform is the candidate, the app beside it is left out). "App" here is always an app bundle that is an asset of a release. An app that is only in source (examples, tests) is never indexed and never offered.

## 1. Recommendation

1. **Do not add a second label now.** Joy 0.35.0 cannot be installed even when the registry indexes its app: the header has no `roc:` pin, and `tln` stops on that (R-T29). So Joy needs a new release in each design.
2. In that release the author gives the app a file prefix, `joy-<hash>.tar.zst`, and adds the pin. Then the app has its own label by the rules of today, and `tln` v0.0.5 can install it as `niclas-ahden/joy/joy`. The command is `joy`.
3. **Slice 314a** (registry only): accept a path entry that stays in the bundle and hides nothing. Without it the registry refuses the Joy app in each design. It also removes this reason to refuse the kai packages `std` and `machine`.
4. **Slice 314b** (registry, then `tln`): the release list gives the kind of each release. Then `tln tool install niclas-ahden/joy` takes the one app of the repo, also when it has a prefix.
5. **Slice 314c** (a marked label for an app with no prefix) is designed in section 6. Build it only when an author wants to keep two bundles with no prefix.

With 1 to 4 there is no new kind of log entry, no D1 migration, and no new risk for an old `tln`.

## 2. Facts

| # | Fact | Source |
| --- | --- | --- |
| 1 | The Joy 0.35.0 app header has `http`, `joy_runtime: "runtime/main.roc"`, `pf`, `weaver`. It has no `roc:` entry. The tag has no `.roc-version` file. `runtime/main.roc` is `package [JoyRuntime] {}` | The bundle `4ZWtVnGU…` |
| 2 | No pin: exit code 2 before any try or prompt. `--roc installed` does not help | R-T29, `cli/lib/ToolCompilerFlow.roc:51` |
| 3 | A prefixed app is its own package in the log, D1 and `tln`. `tool install` and `x` take `owner/repo/<shown>` | Slice 279c, `docs/slices/279-hash-text-prefixes.md:527`, `cli/lib/ToolFlow.roc:280` |
| 4 | The published registry has 14 apps, all with a prefix (roc-boink `boink-`: 4, roc-blueprint `roc-blueprint-sbom-`: 10). None has the bare form | Read of `/v1/releases?after=` on 2026-12-19 |
| 5 | The command name is the last segment of the tool name. So the prefix gives the name: `joy-` gives `joy`, and `cli-` gives `cli` | `cli/lib/ToolInstall.roc:121-125` |
| 6 | With no selector, `pick` takes the URL form of the newest release. Two forms of one release: the bare one wins. So `tool install owner/repo` sees only the platform and never the prefixed app | `cli/lib/Index.roc:79-102` |
| 7 | The R-AP1 answer has no kind. `tln` downloads each candidate, newest first, until one is an app | `packages/records/Release.roc:9`, `cli/lib/ToolFlow.roc:378-406` |
| 8 | A reader ignores an unknown JSON member (R-AP44). So a new member is safe for an old `tln` | `packages/records/tests/WireTest.roc:88` |
| 9 | `tool update` and the `[tools]` step read the GitHub list only. They do not use the registry and have no log check | `cli/lib/ToolUpdateFlow.roc:244`, `cli/lib/ToolsStep.roc:305` |
| 10 | `tln` skips a path entry in the header of a release, with no message. A URL that is only in the nested header is invisible to its closure | `cli/lib/Closure.roc:199-204` |
| 11 | `roc bundle` (0.1.0) packs the files of a path entry, and refuses a path that leaves the directory of `main.roc`. A package with a path entry works when it is used by URL: `roc check` and `roc test` pass | Tried on 2026-12-19 with two small packages and a local server |

Fact 11 corrects `docs/slices/272-274-index-fixes.md:66` ("can not be used by a URL user").

## 3. What the user sees (314a and 314b)

`tln tool install owner/repo` and `tln x owner/repo`, with the registry. Only app rows that are not yanked and not withdrawn count. `tln add --tool`, the `[tools]` step and `tool update` read the GitHub list only (fact 9): they have no kind and do not change in 314b (Q314b-K2, K3).

| The releases of the repo have | Today | New `tln` |
| --- | --- | --- |
| An app with no prefix | Takes it | The same. The bare app always wins for the name `owner/repo` |
| No bare app, apps of one prefix | `has no release with an app bundle` | Takes it, as if the user typed `owner/repo/<shown>`. One line first: `niclas-ahden/joy: the app is niclas-ahden/joy/joy` |
| No bare app, apps of 2 or more prefixes | As above | Exit code 2. The message lists the full names |
| No app | As above, after a download of each platform | The same message, with no download |
| A name with a prefix, `owner/repo/<shown>` | Takes it | The same |

| Place | What it shows for Joy |
| --- | --- |
| `tln tool list`, `tools.json` | The full name `niclas-ahden/joy/joy`, key `joy`. A `[tools]` entry has its full name only when the user types it (`add --tool niclas-ahden/joy/joy`) |
| `tln tool update joy` | The releases of `niclas-ahden/joy/joy`. This works today |
| Search and website | Two entries, as for roc-boink today: the platform `niclas-ahden/joy`, the tool `niclas-ahden/joy/joy` |
| `tln add niclas-ahden/joy` | The platform, as today |

**The group must not jump (a later slice, not in 314b).** The text below is the wish. It needs `tool update` and the `[tools]` step to read the registry (fact 9), with the yank check and the log check, so it is its own slice. A repo can ship a bare app alone, and later a bare platform with a prefixed app. The installed tool keeps its name `owner/repo`. `tool update` does not move it to another name by itself. When no newer bare app exists and an app with a prefix is newer, `tln` prints the `tool install` command for the new name. No repo in the registry has this case.

**`tln` v0.0.5 and before.** `tool install niclas-ahden/joy/joy` works as soon as the app is indexed. `tool install niclas-ahden/joy` prints, as today, after it downloads the platforms: `niclas-ahden/joy has no release with an app bundle. tln does not build from source by itself. Run: tln tool install --git niclas-ahden/joy@<newest tag>` (exit code 2, `ToolInstall.roc:376`). It can never take the app as a package by mistake, because nothing changes for `add`.

```mermaid
flowchart TD
  A[tool install owner/repo] --> B[R-AP1 rows with kind app]
  B -->|a bare app| C[use owner/repo]
  B -->|one prefix| D[use owner/repo/shown]
  B -->|more prefixes| E[exit 2, list the names]
  B -->|none| F[exit 2, text of today]
```

## 4. Slice 314a: path entries in a header

The rule replaces "a path entry is refused" in R-PU38 row 14. It holds for apps, packages and platforms.

| # | Condition for a path entry of `main.roc` | Why |
| --- | --- | --- |
| 1 | The path is relative. After `.` and `..` are resolved from the directory of the header, it stays in the bundle | A path that leaves the bundle reads a file of the user. `roc bundle` refuses it, but a bundle can be made by another program. The resolver of roc has no such check that we found (`roc:src/compile/package_resolution.zig:1349`) |
| 2 | It names a file member of the archive (R-PU38 rows 1 to 12 already refuse links) | Else the build fails for each user |
| 3 | The header of that file is `package`, and the entry has no `platform` word | roc refuses an app as a dependency. A local platform has host files that the registry does not check |
| 4 | Each URL in the nested header is also in the header of `main.roc`, as the same text | **Nothing is hidden.** An old `tln` skips the path, but it has all URLs from `main.roc`. So the closure, the age check, the yank check and the compat digest stay correct with no change in `tln` or D1 |
| 5 | Each path in the nested header follows rows 1 to 5. Each file is read once | kai `std` has `../../model/main.roc` in a nested header. "Once" stops a cycle |
| 6 | At most 32 nested headers, each in the size limit of the main header | A limit for the work of one job |

Else: 422 `not-a-candidate`, as today. The `detail` names the file, the alias and the failed condition.

| Bundle | Result by this rule |
| --- | --- |
| Joy 0.35.0 app | Accepted: `package [JoyRuntime] {}` |
| kai `machine` 0.0.13 | Accepted: `services` is `package [Caddy] {}` |
| kai `std` 0.0.13 | Accepted: the nested headers have only the platform URL, and `main.roc` has it too |

`ArchiveRead` keeps only `main.roc` today, so it must also keep the nested headers. It does not know their names before `main.roc` is read. Because `main.roc` can come after them in the archive, the simple form is two passes over the bytes that the job has in memory. A hidden URL (condition 4 fails) could later become a `deps` row, but then each `tln` in use has a wrong closure. Do not do this before `tln` walks nested headers.

This slice can go alone, before or after 313. A `package` with a path entry is a permanent log entry, as each package is.

## 5. Slice 314b: the kind in the release list

| Part | Change | Size |
| --- | --- | --- |
| `packages/records/Release.roc` | An optional member `kind`: `package`, `platform` or `app`. A missing member is "not known" | Small |
| Worker, R-AP1, R-AP2, R-AP13, R-AP14 | `ReadRoutes.releases_sql` (one SQL text for these 4 routes) joins `artifacts` for the kind. The closure answer R-AP17 (`closure/releases.sql`) does not change (Q-K1). No migration | Small |
| `tln` | The table of section 3 for `tool install` and `x`, as one pure function over the rows (`ToolKind.choose`), before `pick`. `kind` not known (an older or other registry): the flow of today | Medium |
| `direct` mode | No change. It has no kind, and `owner/repo/<shown>` works | None |
| Compat facts | No change. They are by hash. The bot builds no apps (`sql/0002_triggers.sql`, `sweeps_guard_*`), so tool facts come from `tln publish` and user hints | None |

The kind is a hint to select with. `tln` still reads the header of the bundle before it builds (R-T10), so a wrong `kind` cannot make a package run as a tool.

The webhook, reconcile, ingest, publish, yank and withdraw need no change: a prefixed app is a separate package there today. `tln publish` already sends one request for each package of a release with one token (`cli/lib/PublishFlow.roc:120-157`).

## 6. Slice 314c: an app with no prefix beside a package (not now)

### 6.1 Identity: the ways compared

| Way | Log entry | Old entries, tiles, proofs | Old `tln` | Result |
| --- | --- | --- | --- | --- |
| **A. A mark at the front of the group**: `app:github.com/o/r/releases/download/{v}/` | Same 4 fields | No change. A monitor sees a new group, as `roc-lang/roc:<target>` is today | Refuses such a row (exit 16), if it ever gets one | **Best of these** |
| B. A mark at the end of the group | Same | No change | The same | Lost: the text after the last `/` is the file prefix (`worker/lib/Webhook.roc:306`, `Reconcile.roc:152`). A false `asset-replaced` follows |
| C. The file name or hash in the group | Same | No change | The same | Lost: each file has its own label, so a swapped file is not visible |
| D. A kind field in the entry and the key | A 5th field | Old entries stay, new ones differ | Cannot read the entry (`packages/records/Tlog.roc:292-307`) | Lost: breaks old clients and monitors, and needs a rebuild of the D1 table |
| E. A second hash for one label | Same | No change | Two releases of one version | Lost: it looks the same as a swapped file (R-PU19) |
| F. An `apps` list with no log entry | None | No change | Ignores it | Lost: the log does not protect the tool |
| G. `tln` reads the second bundle from GitHub | None | No change | No change | Lost: no log proof, and not in search |

### 6.2 The label rule

The registry writes `app:` + group only when the plain label of the same version exists already, its artifact is a package or a platform, and its file is in the same release. The condition is in the `INSERT` itself, so two jobs cannot break it.

| Sequence | Result |
| --- | --- |
| Platform and app together | The platform gets the plain label, then the app gets the `app:` label |
| The app alone (first or always) | The plain label, as today. Existing labels do not move |
| App A alone, then the author deletes it and uploads platform P and app B to the same tag | P gets 409 (the plain label has A). So B gets no `app:` label. **Without this rule B would be a second app for one version** |
| The app is replaced by another app | 409 for the second (R-PU19), as for a package |
| App alone in 1.0.0, app and platform in 1.1.0 | Tool `o/r` sees 1.0.0 (plain) and 1.1.0 (`app:`). `tln` makes its group from the URL and not from the row, so both are one series and the update works |

Labels are never deleted, so the rule stays true. A monitor can check it: before each `app:` entry there is a plain entry of the same group and version.

### 6.3 The registry

| Path | Change |
| --- | --- |
| Webhook, reconcile | For a pair (313), index the package, then the app, in one job. A retry finds the first label and goes on with the second |
| Ingest, publish of the app URL | Read both labels first. Today a plain label with another hash is an immediate 409 (`worker/lib/Ingest.roc:215`). If the package is not indexed, index it first |
| `tln publish` | Two requests with one token, the package first |
| Reconcile skip list | It compares the tag and the prefix (`worker/lib/Reconcile.roc:152-185`). It must also compare the mark, or it never sees the missing app |
| Withdraw, `asset-replaced` | The front mark keeps the file name correct. A pair counts as a candidate (313 section 4) |
| Yank | Each row has its own log index, so the route does not change. `tln yank` of a version with both must name one: section 6.4 |
| R-AP1 | `app:` rows go in a new member `apps`, **never in `releases`**. `tln` v0.0.5 ignores it. A new `tln` needs no second request |
| R-AP13, R-AP14, closure | `app:` rows are left out of closure answers. The feed R-AP14 must show them to the site but not as a second version of the platform: check each reader first |
| D1 | No migration. The group is a text in `names` |
| Compat facts | No change: by hash |

### 6.4 `tln`

| Part | Change |
| --- | --- |
| Tool commands | The app rows of `releases` and `apps` together. `tool install niclas-ahden/joy` takes the bare app, command `joy` |
| `tool update`, `[tools]` | They must read the registry as `tool install` does (fact 9). Else they never see the pair, because the GitHub list warns and skips it |
| Log check (R-LV2) | Remove `app:` before the URL is made, and only for a tool check. A package check that gets an `app:` group fails |
| `direct` mode | Tool commands may read both bundles of a pair. They already read a bundle to learn its kind |
| `tln yank owner/repo@v` | The package, as today. The app needs a flag, `--tool` |
| Site | One page for the repo, with the line `tln tool install niclas-ahden/joy` beside the platform |

## 7. Security

| Question | 314a and 314b | 314c |
| --- | --- | --- |
| Can an owner hide a swapped package behind an app label? | No app label exists | No. The `app:` label takes only the kind `app`, and the plain label keeps its first hash |
| Can an owner swap the app? | No: one hash for each label | No: section 6.2 |
| Can an app be offered where a package is expected? | No change from today | No: `apps` is a separate member, and the log check refuses an `app:` group for a package |
| Can a package run as a tool? | No: `tln` reads the header before the build | The same |
| Can `owner/repo` give an app that the user did not mean? | It is from the same owner and repo, and `tln` prints its full name. See Q314-2 | The same |
| Can a path entry read a file of the user? | No: condition 1. `tln` in `direct` mode has no such check, as today | The same |

## 8. Order of work

| # | Slice | Content | Deploy | Size |
| --- | --- | --- | --- | --- |
| 1 | 313 | As accepted, with one change of text: the advice to the author is a prefix **that is the command name** (`joy-`), not `cli-` | Registry, then `tln publish` in a `tln` release | Medium |
| 2 | 314a | Section 4 | Registry only | Medium |
| 3 | 314b | Section 5 | Registry first, then a `tln` release. The other order is also safe | Small, then medium |
| 4 | Joy | The author releases with `joy-` and a pin. The webhook or the reconcile indexes it. A test before that: `tln tool install` of a bundle with a path entry | None | Not our code |
| 5 | 314c | Section 6, only after Q314-1 | Registry first, then `tln` | Large |

## 9. Rule changes

| Rule | Change | Slice |
| --- | --- | --- |
| R-PU38 row 14, R-RE19 | Path entries by section 4 | 314a |
| R-PU38 rows 1, 5, 7 | Which files the reader keeps: also the nested headers | 314a |
| R-H7 (and the note in `Closure.roc:198`) | A published package can name a file of its own bundle | 314a |
| R-AP1, R-AP2, R-AP13, R-AP14 | The member `kind` | 314b |
| R-T10, R-X1, R-PT4 | How `owner/repo` selects an app (section 3) | 314b |
| R-T24 | The message when the app moved to a prefixed name | A later slice (with the registry read of `tool update`), proposed to the human |
| R-DI4, R-PU6, R-PU13, R-PU14, R-PU17, R-PU19, R-PU20, R-SG2 | The app of a pair and its `app:` label | 314c |
| R-AP1, R-AP13, R-AP14, R-LV1, R-LV2, R-YK1, R-CM21 | `apps`, the log check of a tool, yank of the app | 314c |

## 10. Questions

Answers of the user, 2026-12-19: Q314-1 later, Q314-2 install it and print the full name, Q314-3 for all kinds. Q314-4 and Q314-5 follow the recommendation: no change to `--roc installed`, and the user sends the message to the author of Joy.

| # | Question | Recommendation |
| --- | --- | --- |
| Q314-1 | Build the `app:` label (314c) now, or only when an author wants two bundles with no prefix? | Later. It is the largest part and adds a permanent form to the log. Joy needs a new release in each case, and a prefix in that release gives the same command. Choose "now" if authors must not need to know about prefixes |
| Q314-2 | `tool install owner/repo` with no bare app and one prefixed app: install it, or stop and print the full name? | Install it, and print the full name. Effect to know: `tool install lukewilliamboswell/roc-blueprint` then installs `roc-blueprint-sbom` |
| Q314-3 | Accept path entries for packages and platforms too, or only for apps? | For all kinds. Condition 4 makes it safe for each `tln` in use, and kai needs it |
| Q314-4 | Let `--roc installed` build a tool with no pin (R-T29)? | No change now. The fix for the author is one line. If yes, it is a small separate slice, and it makes 314c more useful for releases that exist |
| Q314-5 | Write to the author of Joy: add a `roc:` pin, and name the app `joy-<hash>.tar.zst`? | Yes, after 314a is deployed. The user sends it |
