# Slice 313 (proposal): a release with an app bundle beside its package

Status: step 1 (tests, red, stubs) is written and waits for the human review. Sections 3 to 6 are accepted (2026-12-19); the app as a tool (section 8) is not in this step. Design Q722 is reserved. Sections 9 to 13 are new.

## 1. The problem

joy 0.35.0 has two bundles with no file prefix:

| Asset | Header |
| --- | --- |
| `FtRCTy7C….tar.zst` | `platform` (what a Joy app uses) |
| `4ZWtVnGU….tar.zst` | `app` (the `joy` command line tool) |

CLI R-DI4 allows one bundle for each prefix, so the release has no candidate. The registry stays at joy 0.34.0, and nobody sees why: the author gets no message.

## 2. Why R-DI4 refuses it, and why this case is safe

Two bundles with one prefix have one label (group and version) and two hashes. roc rejects a build that has both ("Conflicting Package Contents", Design 2). But an **app is never a dependency**: no header can name it as a package or as a platform. So the app can never be in a build beside the platform, and roc can never see the conflict. Two packages, or a package and a platform, can be: that stays refused.

## 3. The rule

For one prefix (or no prefix), with exactly 2 bundles:

| Kinds | Today | Proposal |
| --- | --- | --- |
| 1 package or platform + 1 app | No candidate | **The package or platform is the candidate.** The app is not indexed |
| 2 packages or platforms, in any mix | No candidate | No change |
| 2 apps | No candidate | No change |
| One of the two cannot be read (bad archive, wrong hash, too large) | No candidate | No change: its kind is not known |
| 3 or more bundles | No candidate | No change (a limit for the work of one job) |

The kind is the first keyword of `main.roc` (R-DI7). File names and sizes are never used to guess it.

## 4. What changes in the registry

| Part | Change |
| --- | --- |
| Webhook, reconcile, ingest, publish | For a prefix with 2 bundles, read both archives, then apply section 3. One more download for such a release only. An ingest or publish of the app URL: 422 `not-a-candidate`, and the `detail` says that the release also has a package and names the fix (a prefix that is its command name, `cli/lib/ToolInstall.roc`) |
| Recorded asset check (R-PU17, R-PU20) | A row is fine when its recorded asset is still in the release, also when an app is beside it. Today such a row counts as no candidate, so a withdrawn row could never come back |
| Label rule (R-PU19) | No change. The label has one hash: the one of the package |
| Log, D1 tables, API | No change, no migration |

Known limit: when an author publishes the release with only the app, and adds the platform later, the app takes the label first (R-PU19). This is so today too. `gh release create` with all files has no such gap.

## 5. `tln`

| Mode | Proposal |
| --- | --- |
| With the registry (normal) | Nothing to change: it gets the answer of the registry |
| `direct` | No change now. The kind is only in the archive, so `tln` would download both bundles to list versions. It keeps the warning of R-DI4. This is one more known difference between the modes, as R-DI15 |
| `tln publish` | It stops on 2 bundles of one prefix today, before the token request. **A CLI part of this slice changes this**: it downloads both, applies section 3 and sends the URL of the package. The registry checks it again. Until a `tln` release has it, the webhook, the reconcile and `tln add` index such a release without `tln publish` |
| `tln tool install niclas-ahden/joy` | Does not find the app: the registry does not index it. The author can give it a prefix that is the command name (`joy-<hash>.tar.zst`), then it is its own package `niclas-ahden/joy/joy` (slice 314 says what else it needs) |

## 6. Joy 0.35.0 itself

After the deploy the reconcile does not look at this release again by itself: the release list gives 304. One ingest of the platform URL indexes it. It is a permanent registry entry, so it needs the OK of the user. The other indexed repositories have no such release in their newest 5 (checked 2026-12-19).

## 7. Questions

| # | Question | Recommendation |
| --- | --- | --- |
| Q313-1 | Accept the rule of section 3? | Yes |
| Q313-2 | Index the app too, so that `tln tool install` finds it? | Yes, as a second step: section 8. The first answer ("no") was too strong |
| Q313-3 | Change `direct` mode too? | No, see section 5 |
| Q313-4 | Tell authors? | One line on the About page: give each extra bundle a prefix |

## 8. The app as a tool (open)

Nothing in roc prevents it: a tool is built alone, so its bundle is never in a build beside the platform. Three rules of Talon prevent it:

| # | Rule | Why it stops the app | Proposal |
| --- | --- | --- | --- |
| 1 | One hash for each label: `UNIQUE (form, version, version_text)` in D1, and the log (R-PU19, R-SE2) | The app and the platform have the same group and version. A log entry has no kind, so a second hash looks the same as a swapped file | The app that is beside a package gets its own name in the log and the index: the group with a mark for an app. Then each label still has one hash |
| 2 | `tln` versions in use | R-AP1 would give two releases of one version, and an old `tln` does not expect that. Its log check also computes the URL from the group (R-LV2), so it refuses a marked group | The answers of today do not have such apps. A new `tln` asks for them, only for `tool install`, `x` and `tool update` |
| 3 | No path entry in a header (R-PU38 row 14) | The Joy app has `joy_runtime: "runtime/main.roc"`. The file is in the bundle | Accept a path that stays in the bundle and whose file is there. A path that leaves the bundle stays refused |

Not decided: the form of the mark, and the way a new `tln` asks. Row 3 is a rule of its own and needs its own check of the closure walk.

## 9. Steps (rules J1 to J20)

Parts: **313a** the registry (`worker/`), **313b** `tln publish` (`cli/`). Each decision is a pure function. A stub says `crash "todo"` until the code agent writes it (TW18). `KindRead` is the result of the read of one bundle, in both parts.

| Name (313a) | Type |
| --- | --- |
| `Ingest.KindRead` | `[Read(Code.Kind), Unreadable(Str), Fault(Str)]`. `Unreadable(why)`: bad archive, hash that does not match, too large, a header that roc refuses (an `ArchiveRead` refusal; `why` is its `detail`). `Fault(why)`: GitHub gave no answer or a 5xx (`Archive.Error` `Upstream`) or the Worker failed |
| `Ingest.KindEntry` | `{ name : Str, read : Ingest.KindRead }`. `name` is the asset file name |
| `Ingest.PairPick` | `[Pick([First, Second]), Neither, Retry(Str)]` |

### 9.1 Pure decisions

| Id | Rule | Function (313a) | Rules of the design |
| --- | --- | --- | --- |
| J1 | The package assets of a release by prefix. `chosen`: the assets that are alone in their prefix, in asset order. `ask`: the assets of each prefix with exactly 2, in asset order (they need a read). `many`: the prefixes with 3 or more, in order of first sight. A name that is not a package asset is ignored. 2 assets of 2 prefixes (`engine-` and bare) are 2 labels: each prefix is decided alone | `Ingest.asset_plan : List(Str) -> { chosen, ask, many }` | R-DI4, R-PU6 |
| J2 | `needs_second(first)` is true only for `Read(_)`. It is about the 2 bundles of ONE pair: after `Unreadable` or `Fault` of the first bundle of a pair, the second bundle of THAT pair is not read. Each prefix is decided alone (J1): the other pairs of the release are read as usual. A `Fault` of any read ends all reads of the release (the job retries, J16) | `Ingest.needs_second : Ingest.KindRead -> Bool` | CLI R-DI4 |
| J2b | The next read, one pair after the other, in the order of the first asset of each prefix. `names` are all asset names, `kinds` the reads so far. The result is the name of the next bundle to read, or `Err(Done)`: the first bundle of the first pair that has no read; else the second bundle of a pair whose first read is `Read(_)` and whose second has no read; else the next pair. A `Fault` entry anywhere gives `Err(Done)`. No pair (1 bundle, 3 or more of each prefix): `Err(Done)` at once. The flow is a loop: `next_read`, read, append, until `Done` | `Ingest.next_read : List(Str), List(Ingest.KindEntry) -> Try(Str, [Done])` | J1, J2 |
| J3 | The 2 reads give the pick. `first` and `second` are in the order of the call (the flow gives the order). Table: one `App` and one non-app (`Package`, `Platform`): `Pick` of the non-app. 2 apps, or 2 non-apps (package or platform, any mix): `Neither`. `first` is `Unreadable`: `Neither` (also when `second` is anything). `first` is `Fault`: `Retry`. `first` is `Read(_)` and `second` is `Unreadable`: `Neither`; `Fault`: `Retry` | `Ingest.pair_outcome : Ingest.KindRead, Ingest.KindRead -> Ingest.PairPick` | Section 3 |
| J4 | The names with the reads. `names` are all asset names, `kinds` the reads. `chosen` has the alone assets and each `Pick` of a pair, in asset order. `many` has the prefixes of 3 or more and the pairs with `Neither`, in order of first sight. A pair with no entry in `kinds` is `many` (this is the view of `package_assets`). A `Retry` of any pair gives `Err(Retry(why))` for the release | `Ingest.resolve_assets : { names : List(Str), kinds : List(Ingest.KindEntry) } -> Try({ chosen, many }, [Retry(Str)])` | Section 3 |
| J5 | The check of the release for the ingest and the publish. The rules of `Ingest.candidate` (draft, prerelease, no asset of the prefix, the URL is another asset of the prefix) stay. Difference: a prefix with exactly 2 package assets, one of them the URL, is `Ok({ published_at, other: Ok(name of the other) })`. One asset: `other` is `Err(None)`. 3 or more: `many_package_assets(tag, prefix, n)` as today. 2 assets, none of them the URL: `other_asset` as today | `Ingest.release_check : Ingest.Target, Ingest.GithubRelease -> Try({ published_at : U64, other : Try(Str, [None]) }, Problem)` | R-PU6 |
| J6 | The verdict of the ingest and the publish for a pair. `mine` is the kind of the URL asset (read at its own step), `other` the read of the other asset. `mine` non-app and `other` `Read(App)`: `Ok`. `mine` `App` and `other` `Read(non-app)`: `app_beside_package` (J7). The other 2 kind pairs: `many_package_assets(tag, prefix, 2)`. `other` `Unreadable(why)`: `pair_unreadable` (J7). `other` `Fault(why)`: `pair_fault` (J7, 502) | `Ingest.pair_verdict : { tag, prefix, mine_name, other_name, mine : Code.Kind, other : Ingest.KindRead } -> Try({}, Problem)` | Section 3, 4 |
| J7 | The problems (texts are proposals, TW24). All 422 `not-a-candidate`, except `pair_fault` (502 `upstream`). `app_beside_package(tag, mine_name, other_name)`: `the release <tag> has the app <mine_name> beside the package <other_name>: only the package is a candidate. To publish the app as its own package, give its file a prefix that is its command name, for example mytool-<hash>.tar.zst`. `pair_unreadable(tag, other_name, why)`: `the release <tag> has 2 package assets, and <other_name> cannot be read: <why>. A release has one package asset for each prefix`. `pair_fault(tag, other_name, why)`: `the release <tag> has 2 package assets, and the read of <other_name> failed: <why>` | `Ingest.app_beside_package`, `Ingest.pair_unreadable`, `Ingest.pair_fault` | Section 4 |
| J8 | The names that the webhook job may read: `[]` for a draft, a prerelease, a tag that `Ingest.tag_kind` refuses and a release with no pair. Else the `ask` of J1. The job does not read them all: it reads them with `Ingest.next_read` (J2b), so an unreadable first bundle of one pair does not stop the reads of the other pairs | `Webhook.pair_reads : Webhook.ReleaseRead -> List(Str)` | R-PU13 |
| J9 | The step of the job with the reads. As `Webhook.release_step`, but with `chosen` and `many` of J4: one chosen is `Index(url)`, 2 or more `IndexMany(urls)`, none and no `many` is `NoAsset`, none and some `many` is `TooMany`. A `Retry` of J4 is `Err(Retry(why))` (the job fails and the queue retries it, R-PU45). `release_step` stays as it is (it has no reads, so a pair is `TooMany`) | `Webhook.release_step_with : { action, full_name, read, kinds } -> Try(Webhook.Step, [Retry(Str)])` | R-PU13, R-PU45 |
| J10 | The rows of the release in the job. The recorded asset of a row is a candidate when it is in `chosen` of J4. So a row of a platform whose release has an app beside it is a candidate: a `withdrawn` value (not `repo-missing`) is cleared (`row_changes`, R-PU17), a row with no value stays as it is, and a recorded asset that is gone is `asset-replaced` (R-PU20). The code of `IndexQueue.write_changes!` uses `resolve_assets` in place of `package_assets` | `Ingest.resolve_assets`, `Webhook.row_changes` | R-PU17, R-PU20 |
| J11 | The reconcile with no read. A release with no row of its label and a pair is a candidate (its id goes to the queue: the job reads, J9). A release with 3 or more of a prefix is not. A row is a candidate when its recorded asset is in `chosen` of J4. The recorded asset of a row has no entry in `kinds`: it counts as a non-app (the index has it as a package or a platform), so only the entry of the other asset is needed (J12). A pair whose other asset has no entry in `kinds` keeps the row as it is | `Reconcile.list_work_kinds : { full_name, rows, old, list, kinds } -> Reconcile.Work` | R-PU21, R-PU23 |
| J12 | The reads of the reconcile (the only ones that it makes). For a row with a `withdrawn` value (also `repo-missing`) whose recorded asset is one of a pair of a final release: the OTHER asset of the pair (the recorded asset is a package or a platform, its bytes are the ones of the index). One read for each such row. Other rows and new labels: no read. A fault of a read leaves that row as it is, for the next run | `Reconcile.reads_needed : { full_name, rows, old, list } -> List({ tag : Str, asset : Str })` | R-PU24, R-PU37 |
| J13 | `Reconcile.list_work` and `Webhook.release_step` stay as they are: they are the view with no reads, and the old tests that pin it stay green | (no change) | |

### 9.2 Where each path reads the archives

| Path | Order of the requests after the release read | Reads |
| --- | --- | --- |
| Ingest (`POST /v1/releases`, no token) and publish (with a token) | J5 on the release. The URL asset (`Archive.read!`, as today: a refusal is the answer). If J5 gave `other`: the other asset (`Archive.read_kind!`, J14), then J6. Then `.roc-version`, then the write. A release with one bundle: no other read | 1 or 2 |
| Webhook job (`IndexQueue.release_work!`) | The release read by id. If J8 is not empty: each name of J8 in asset order, `read_kind!`, stopping at once after an `Unreadable` or a `Fault` of the first (J2). Then J9, the row writes (J10), and `Index(url)`: the index of the URL (`index!`: the release by tag, the full read of the asset as today). A package job of `IndexMany` reads the pair again | 2 more for a pair |
| Reconcile (`ReconcileCron`) | The list. J12 for the withdrawn rows only, before `list_work_kinds`. A new label with a pair: only the message | 0 to 1 for each withdrawn pair row |
| Reconcile job (poll) | As the webhook job | |

| Id | Rule |
| --- | --- |
| J14 | `Archive.read_kind!(url, hash) => Try(Code.Kind, Archive.Error)` reads one bundle for its kind (Q313-5, answered): the same limits as `Archive.read!` (size, window, the hash of the WHOLE download, the strict tar rules until `main.roc` is complete) and the kind from `ArchiveRead.kind_of_header` (the first keyword only: no dep URLs, no pin, no platform entry, no path entry are checked: the app is never a dependency, its own ingest checks them). When `ArchiveRead.header_seen` is true, the read stops the zstd and the tar work and goes on with BLAKE3 only. A bundle with a wrong hash is `Unreadable` (section 3). `Unreadable` for each `Refused`, `Fault` for each `Upstream` and each `Fault`. The mapping is `Ingest.kind_read_of` (pure, tested) |
| J15 | `Ingest.kind_read_of`: `Ok(kind)` is `Read(kind)`. `Err(Refused(r))` is `Unreadable(ArchiveRead.detail(r))` (the text of the `detail` of the 422). `Err(Upstream(_))` and `Err(Fault(_))` are `Fault(text)`. A 404 of the second asset is `Fault` (the asset is in the release list, so a 404 is a fault of GitHub) |
| J16 | A fault (no answer, 5xx) of the second download is a retry, never "no candidate": the ingest and the publish answer 502 `upstream`; the webhook job fails and the queue retries it (R-PU45); the reconcile leaves the row for the next run |
| J17 | `Unreadable` is final: ingest and publish 422, the job acks with its `index job refused` line (R-PU45 "Refusals"), no retry |

### 9.3 313b, `tln publish` (the CLI)

| Id | Rule | Function (313b) |
| --- | --- | --- |
| J18 | The plan of the release. As `Publish.assets`, but a prefix with exactly 2 package assets is a `Pair`, not a failure. 3 or more of a prefix stop the whole publish as today (text P9). The result is in the order of the first asset of each prefix: `One(url)` or `Pair({ prefix, first, second })` (the 2 URLs in asset order). Before the token, as today | `Publish.plan : same input as Publish.assets -> Try(List(Publish.Planned), Fail)` |
| J19 | One bundle read for the CLI: `Publish.read_of : Try(Release, Fail) -> Publish.KindRead` with `KindRead : [Read(Kind), Unreadable(Str), Fault(Fail)]`. `Ok(release)` is `Read(release.kind)`. `Err(fail)` of kind `Network` is `Fault(fail)` (exit 15). Each other kind (`Integrity`, `Input`, `Environment`) is `Unreadable(fail.message)` | `Publish.read_of` |
| J20 | The settle of a pair. `first` and `second` as J3. `Pick`: `Ok(url of that asset)`. `Neither`: `Usage` (exit 2), before the token: for 2 non-apps or 2 apps the text P9 of today (`the release <tag> of <owner>/<repo> has 2 package assets with the prefix <p> (<hash>, <hash>). A release has one for each prefix.`); for `Unreadable` the text `the release <tag> of <owner>/<repo> has 2 package assets <prefix>, and <name> cannot be read: <why>. A release has one for each prefix.`. `Retry`: the `Fail` of the fault (`Network`, 15). `Publish.needs_second` is J2. The reads use `Gather.get!` (the code of the package resolution: the fetch, the hash check, the unpack) and `Release.read` for the kind. They run before the token. They run in asset order, one after the other | `Publish.settle : { tag, owner, repo, planned : pair, first : Publish.KindRead, second : Publish.KindRead } -> Try(Str, Fail)`, `Publish.needs_second` |

**Order of the calls of `tln publish` (J18 to J20, the L2 cases `publish/a313-*`).**

| # | Calls | Rule |
| --- | --- | --- |
| 1 | `args`, `env_all`, `env_all`, `read_files config.toml`, `http_get` of the release | As today (R-PUB1, R-PUB2) |
| 2 | `Publish.plan` (pure). A prefix with 3 or more bundles stops here, with no download | J18 |
| 3 | For each `Pair`, in the order of the plan, and for its 2 bundles in asset order, ONE AFTER THE OTHER (one `Gather.get!` for each bundle, never one call for both: the downloads must not run at the same time): `random`, `list_dirs packages`, `programs curl wget`, `make_dirs <tmp>`, `spawn_all` (curl), `list_dirs toolchains`, `path_roc`, `read_files path-roc.json`, then only for the first fetch of the run `spawn_all limit=1` (`roc version`) and `write_atomic path-roc.json`, then `spawn_all` (`roc unbundle`), `rename`, `delete <tmp>`, `read_files <packages>/<hash>/main.roc`. The sequence is the one of `add/pf1-named-prefixed` | J19, J20 |
| 4 | The second bundle is fetched only when `Publish.needs_second(first)` is true. A failed first fetch of kind `Network` ends the command (exit 15); another failed kind is `Unreadable` and `settle` gives exit 2 | J2, J20 |
| 5 | `Publish.settle` for each pair. A failure stops the command with exit 2 (or 15 for a fault) BEFORE steps 6 to 8: no `db_query`, no registry call, no token request, no POST | J20 |
| 6 | For each chosen URL, in order: `db_query` facts, `http_get` of the group (`roc bump` check), as `pf6-multi-package` | R-PUB3, R-PB5 |
| 7 | One token request (`http_send GET`) before the first POST | R-AP34 |
| 8 | One `http_send POST` for each URL | R-PUB2 |

The order of the fetch calls (rows 3 and 4) is the reading of the test agent (R-PUB2 gives no order): the code agent follows it, or writes a dispute (TW18).

`direct` mode (R-DI4, R-DI15) keeps the warning for 2 assets of one prefix: no test is new (`tests/unit/IndexTest.roc` has the 2-bare case, slice 279b). One L0 test of 313b says that `Index.candidates` of a release with 2 bare assets still has no candidate and the warning.

## 10. Memory and time of 2 reads in one request

Source: `worker/Archive.roc` (the loop), R-PU38 rows 1 to 5, R-WH9, R-AP82. Not measured in this step (no W3, no remote run).

| Question | Finding |
| --- | --- |
| Are the 2 archives read one after the other? | Yes in this design: J2 and the 9.2 table put `Archive.read!` of the URL asset, then `read_kind!` of the other, in one flow with `?`. Each call is a `while` loop over `body.chunk!()`: it holds one chunk, the `ArchiveRead` state, one `Blake3` state and one `ZstdStream`. `close!` runs at the end of each call (also on a refusal). No code opens 2 streams at once, and the tests pin the order of the `GET`s (`expect/github.log`) |
| What does one read hold? | The state (R-PU38 row 1): the header file up to 1 MiB, the list of paths and a set of keys (10,000 members of 255 bytes at most, about 5 MB), the targets. The decoder window is 8 MiB at most (row 3), an output push 16 MiB at most (row 10). The result of a read (`Artifact.Row` or a `Code.Kind`) is small, so the state of the first read is free before the second starts (Roc counts references) |
| Does the second read add to the first? | No, if the first state is dropped first: the peak is that of the larger read, not the sum. This is a rule for the code agent: the first `Artifact.Row` (not the state) is all that the flow keeps. The wasm budget is 80 MB (R-WH9: 128 MB isolate less 48 MB for JS) |
| CPU | The limit is 30 s for one request (`wrangler.toml` has no `limits.cpu_ms`). R-PU38: 21 MB of packed data (70 MB unpacked) take 4.6 s in workerd, and 256 MiB unpacked take about 17 s. 2 full reads of the largest bundles (100 MB packed, 256 MiB unpacked each) would be about 34 s: over 30 s. So the second bundle is read for its kind only (J14, Q313-5): after `main.roc` is complete (`ArchiveRead.header_seen`) the zstd and tar work stop and only BLAKE3 of the stream goes on, as the hash of the whole download must be checked. The cost of that read is the hash of the packed bytes (up to 100 MB). Not measured here. The first read (the URL asset) is the full read as today. Real pairs (joy 0.35.0) are far below the limits |
| Time of the webhook job | A queue consumer has the same CPU limit for one message. The job of a pair makes 2 reads (J8) and then the full read of the chosen asset in `index!`: 3 reads of bundles, one of them full. A package job of `IndexMany` reads the pair again (known cost) |

## 11. Tests (step 1)

`MISSING=1 scripts/rules.sh` is not needed: each test names its rule ids (`# R-DI4 J3 ...`). Ids: `J` of this section.

| Layer | File | What |
| --- | --- | --- |
| W0 | `worker/tests/unit/AppBesideTest.roc` | J1 to J12, J15 |
| W2 | `worker/tests/cases/ingest/a313-*` (16), `publish/a313-*` (2), `webhook/a313-*` (13), `reconcile/a313-*` (6) | J5 to J17, made by `worker/tests/tools/mk-app-beside.mjs` (it writes only these case dirs). Not covered: "no answer" from GitHub (the fake always answers; W0 tests `kind_read_of(NoAnswer)`) |
| L0 | `tests/unit/AppBesideTest.roc` | J18 to J20 and the `direct` guard |
| L2 | `tests/commands/cases/publish/a313-two-packages-stop` (and `a313-app-beside-platform`, deleted in slice 314c2b: `publish/n17-pair` replaces it, N17) | J18 to J20, made by `tests/tools/mk-a313-publish.py` |

## 12. Old tests that change (section 3 changes the case)

| Test | Old rule | Change |
| --- | --- | --- |
| W2 `ingest/pu6-not-candidates` (request 24, `t/two`) | 2 package assets with no prefix: 422 `many` with no read | The 2 assets are 2 real package bundles (`worker/tests/tools/patch-a313-old-cases.mjs`); `github.log` has 2 more `GET`s (the bundles). The answer stays |
| W2 `ingest/r273b-two-of-prefix` | 2 `engine-` assets and a bare one: 422 `many` | Same: 2 real `engine-` bundles; `github.log` has 2 more `GET`s |
| W2 `webhook/pu13-not-candidate` (job m1) | 2 package assets: `TooMany`, no read | Same: 2 real bundles; `github.log` has 2 more `GET`s after the release read |
| W2 `webhook/r273b-many-warn` | 2 `engine-` assets and a bare one: warn, the bare one is indexed | Same: 2 real `engine-` bundles; the 2 `GET`s come after the release read by id; the warn line and the rows stay |
| W0 and old W2 cases of `list_work`, `release_step`, `candidate`, `package_assets` | The old view with no reads | No change (J13): they stay green and pin the view with no reads |

The reason of each change: section 3 makes the Worker read both bundles of a prefix with 2 bundles, so a fixture with names and no bundle gives a read of a missing file. The 2 reconcile cases `reconcile/pu23-list` and `logafter/pu23-reconcile-no-step` have a release 10.0.0 (id 9112) with 2 bare assets and NO row. By J11 a pair is a candidate, so it was sent to the queue. They show "a release that is not a candidate is not sent", so the release got a third bare asset (3 are never a candidate); the expected files did not change (changed by hand, fixture only). J11 has its own W2 case: `reconcile/a313-reconcile-pair-is-candidate`. The fakegithub (`worker/tests/fakegithub.mjs`) took the content type of an n-th answer `<file>.2` as json: it now ignores the `.<n>` suffix.

## 13. Questions (answered 2026-12-19)

| # | Question | Answer |
| --- | --- | --- |
| Q313-5 | What does the read of the other bundle check? | Keyword only: the bundle is read for its kind. Its dep URLs, pin and paths are not checked (its own ingest would check them). Its hash IS checked over the whole download: a wrong hash is `Unreadable` (section 3). After `main.roc` the read stops zstd and tar and goes on with BLAKE3 only (J14). Tests: `AppBesideTest` (`kind_of_header`, `header_seen`), W2 `a313-ingest-platform-beside-app-path-entry` and `a313-job-platform-beside-app-path-entry` (an app with `joy_runtime: "runtime/main.roc"`) |
| Q313-6 | The reconcile sends a pair to the queue and reads only for withdrawn pair rows? | As written (J11, J12) |
| Q313-7 | A release with 2 packages is sent to the queue at each new list | Accepted. It happens only when the list of the repository changes |
| Q313-8 | Order of the reads in the ingest | As written: the URL asset first |
| Q313-9 | A fault of a bundle read in the reconcile | A failure of that row, as a failed list read: no list etag is stored (else the next read is a 304 and the row never comes back), the withdrawn row stays, `fail_count` + 1, the backoff of R-PU37 row 3 applies (now + min(interval, 5 min)). It fits `ReconcileCron.list!`: the read of the other bundle comes after the list read and before the batch, and a `return Err({ error, reserve })` there (as the failed send of the candidates) ends the row with `fail_count` + 1 and no `pass` statement, so no etag is written. W2: `a313-reconcile-fault-keeps-row` (one run) and `a313-reconcile-fault-then-comes-back` (2 runs: the case format has `n`-th answers and several cron lines) |
| Q313-10 | The job reads the platform twice | Accepted. No change of `index!` |
