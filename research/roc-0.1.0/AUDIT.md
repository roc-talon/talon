# Audit: numbered Roc releases in `tln` (HEAD de1f7426)

Scope: what the design requires, what the code does, what the tests cover. Read only. Corrected 2026-12-02 with `RELEASE.md` and with the answers Q647 to Q650 (section 11). Findings are as of de1f7426. `tln` ran with an isolated `HOME`, `XDG_*` and `ROC_CACHE_DIR` (`.tmp/channel-audit/`), with no token, with live read-only lists and with fake toolchain dirs.

| Word | Meaning |
| --- | --- |
| RUN | Confirmed: `tln` ran (`.work/bin/tln`). Correction: it is byte-identical (`cmp`) to `.tmp/smoke-0.0.2/bin2/tln` of d387aa1b, and `git diff d387aa1b HEAD -- cli` is empty. F1, F2, F3, F4 and F14 were run again on `bin2`: the same results (F2 also with `roc +0.2.0`; F14 with `0.2.0-rc1` and `-safe`; the runs of F1 and F2 used 0.2.0) |
| TEST | Confirmed: a `roc test` against `cli/lib` at HEAD gave the result |
| TRACE | Confirmed: each step was read, with file and line. It was not run |
| PLAUSIBLE | One step was not read, or it depends on a fact |

## 1. Facts of the release that the answers need

| Fact | Answer (RELEASE.md) | Effect on the findings |
| --- | --- | --- |
| X1 repo | `roc-lang/roc`. Nothing in nightlies | F1, F17 as written; URL, group and exclude name `roc-lang/roc` |
| X2 tag | Exactly `0.1.0`, equal to the header id | F28: the bad case `v0.1.0` does not occur |
| X3 `roc version` | Exactly `Roc compiler version 0.1.0` | Read. Rank 7 and probes work |
| X4 assets | `roc-<target>-0.1.0.tar.gz`, `.zip` on Windows; the 5 targets of R-CV8, no `windows_arm64`; also `roc-source-*`, `*.wasm.zst` | F1: a second asset rule, by equality. No ambiguity |
| X5 layout | One top dir, `roc` in it, no links | `--strip-components=1` works. Install is not a risk |
| X6 digest | On all 10 assets. The release is immutable and attested | R-CV4 passes |
| X7 flags | Final, not prerelease. Published 2026-11-30T02:25:48Z, created 11-23 | The audit used the fake date 2026-12-01: no finding changes. Old enough for `min-release-age` from 2026-12-02T02:25:48Z |
| X8 header | roc takes `X.Y.Z[-pre]` and nightly tags. A pin of another compiler is a WARNING, `roc check` exit 2, `0 errors and 1 warning`. Other text is an error, exit 1. Nightly with a release pin: not run | No finding: `Probe.classify` row 7 (R-RC1) reads the summary, not the exit code: `Pass`. The exit 2 is what the user sees through the proxy |
| X9 build-cache dir | NOT answered | F26 stays PLAUSIBLE |
| X10 branch | Release branch: main lacks 3 commits, and is 442 ahead. No nightly has the commit | F11, F12 are real (the order by date says nothing). Basis of Q648 |
| X11 `-safe` | The binary prints the PLAIN id. A `-safe` pin is not in roc's grammar | Section 4 corrected. New finding F31 |

Release candidates: `0.1.0_RC1` (not semver) and `0.1.0-RC2`, both prerelease.

## 2. Findings

Severity is for the 0.0.2 release. "When" says if it is true today (T), or only after a release is in the list (L).

### 2.1 Blockers

| Id | When | What the user sees | Rules | Where | Status | Depends | Owner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| F1 | T | `tln roc install 0.1.0` (not installed): `error[usage]: no compiler matches 0.1.0`, exit 2. Same for `default`, `use`, `@0.1.0`, with a registry and with `direct`. `=0.2.0` and `^0.2` in `[toolchain] roc`: exit 10 `no compiler release is in [toolchain] roc`. No release list is read anywhere | R-CV1, R-CV2, R-NS1 | `Nightlies.roc:60-79` (`parts`, `asset_prefix`), `:260` (`list!`), `:298` (`from_rows`), `:404` (`row_release` URL) | RUN | X1, X2, X4 to X7 | design, CLI |
| F2 | T | A header pin, `.roc-version`, `ROC_TOOLCHAIN` or `roc +` that names a release that is not installed: exit 13 `... is not installed. Run: tln roc install 0.2.0, or set TALON_AUTO_INSTALL=yes.` Both fixes fail: the first is F1, and with `TALON_AUTO_INSTALL=yes` the same text comes again. Projects that pin a release do not work in CI | R-PX4, R-DL2, R-NS2 | `Proxy.roc:139` (`want`), `Consent.roc:320` (`required_want`), `NightlyFlow.roc:108`, `RocUse.roc:490`, `ToolInstall.roc:213-221` (`tool install`, `x`). All have the gate "not a nightly: refuse" | RUN (proxy), TRACE (others) | none | CLI |
| F3 | T | `[toolchain] roc = ">=0.2.0"` and an installed `0.1.0`: `roc check` **runs 0.1.0**. Cause: the installed id has a date (`.talon.json`), the bound has none, so the bound is older. The reverse is also wrong: `>=0.1.0` refuses an installed `0.2.0` that has no date | R-NS7, R-NS1, R-SO4 | `PinOrder.roc:25-29`, `:33-50`; callers `Compiler.roc:235`, `Proxy.roc:232`, `Base.roc:139`, `ResolveSelect.roc:118` | RUN, TEST | none | CLI |
| F4 | T | `tln roc update` with `default-roc = "0.1.0"` (2026-12-01): `nightly-2026-11-27-f79ae91 is the newest`, `the default compiler moved from 0.1.0 to nightly-2026-11-27-f79ae91`. The default goes back in time, with no note | R-RU2, R-NS1, R-NS3 | `Manage.roc:352-374` (no order test), `RocManage.roc` `moved_default!` | RUN | none | CLI, design D4 |
| F5 | T | `tln upgrade` / `upgrade roc` on a project that holds `0.1.0` (a `roc` on `PATH` or `copy` into `toolchains/`): the domain takes nightlies that are OLDER than 0.1.0, so the pin can move down. H has no date because it is not in the list, so H is older than all. `unify` of 2 member pins (`times: []`) also always takes the nightly | R-SP12, R-UP1 ("moves up"), R-NS1 | `NightlyPlan.roc:106-115`, `:80`, `Lags.roc:58` | TEST | none | CLI |
| F6 | T | `tln publish` sends every stored unit fact of the hash, with no filter of the compiler. One fact on `0.1.0` (also on `link-*`, `git-*`, a user-channel build): the Worker answers 400 `the nightly 0.1.0 of a fact is not a nightly tag` and **the whole publish fails**. A package author who probed the bundle on 0.1.0 cannot publish. (A leak of local ids too: R-CH16) | R-PUB3, R-AP71, R-CH16 | `Publish.roc:202-206`, `PublishFlow.roc:121-145`; `worker/lib/Publish.roc:65` | TEST (client list), TRACE (Worker) | none | CLI (filter) and registry (skip, not 400) |
| F7 | L | `nightly = false` / `TALON_NIGHTLY=0` gives an empty domain, not "the releases only": `roc install @latest`, `roc update`, steps, `setup`, R-SO14, `probe --range` give exit 10 also when a release is in the list. `range_allowed` is right, `domain` is not | R-NS2, R-NS3 | `Toolchain.roc:92`, also `RocInstall.roc:453` (user channels: correct there) | TEST (L), RUN (today: exit 10) | none | CLI |
| F8 | L | The list order puts each release before every nightly (its key is `[0,0,0,at]`). So `@latest`, `@-1`, `setup`, `init`, R-SO14, the oldest-to-newest domain D, epochs and the optional downloads never reach a release, or take it as the oldest compiler | R-NS1, G3 | `Nightlies.roc:436-439` | TEST | none | CLI |
| F9 | L | `>=nightly-<tag>` never admits a release and `>=0.1.0` never admits a nightly. R-NS7 says "each nightly and release that R-NS1 orders at or after that id". A pin `0.1.0` in a project with `roc = ">=nightly-2026-10-01-..."` is "outside" (exit 10, `--frozen` 14), also at `Pin.roc:296` and `:360` where `times` is `[]`, so the date is not known there at all | R-NS7, R-RP2 | `PinOrder.roc:25-29`, `Pin.roc:296`, `:360`; `PinTest.roc:48`, `:51` assert the opposite (old Q9) | TEST | none | CLI; the test rows change with the rule id |
| F10 | L (registry rows) | **A compatibility trap that 0.0.2 ships or fixes.** If the registry later lists releases, a run, epoch or transition can start or end at `0.1.0`. A client whose D has no row for it gives it no date, so it is older than every nightly. A run `[0.1.0, nightly-12-05]: pass` then gives **bot pass facts on every older nightly** that never ran; a run `[nightly-11-20, 0.1.0]` is lost. Each 0.0.2 that does not know releases gets wrong rank 2 facts. v0.0.1 has no registry code, so it is safe | R-AP17, R-EF1, R-AP19 | `Matrix.roc:38-42`, `:84`; `PinOrder.roc:33-50` | TEST | none | CLI now (skip an interval whose end has no place), before any registry row of a release |
| F11 | L (direct-only) | A release in D between 2 nightlies of one registry run gets the bot result of the run as a REAL rank 2 fact. No bot ran it. `outdated`, `why` and the pick show "bot: pass on 0.1.0", and the unit probe is skipped | R-EF1, R-EF3, R-NS12 | `Matrix.roc:38-42`, epochs `:84-110` | TEST | X10 | CLI, design D5 |

### 2.2 Should

| Id | When | What the user sees | Rules | Where | Status | Depends | Owner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| F12 | L | R-EP6 case (b): a pass on the nightly before and after gives an inferred pass on the release between them by date, also when the release is from an older branch | R-EP1, R-EP6 | `Epochs.roc:116+` | TEST | X10 | design D5 |
| F13 | T | No `default-roc`, `0.1.0` (newer) and a nightly installed: the note `nightly-... , the newest installed compiler, is used`, and `tln setup` writes the nightly as the default. `times: []` in each caller. The same in `tool install` (a release is always tried last) and in the unpack compiler | R-SO24, R-SO6, R-NS1, R-T17 | `Proxy.roc:232`, `SetupFlow.roc:135`, `ToolFlow.roc:471`, `ToolCompiler.roc:60`, `Fetch.roc:72`, `ProbeFlow.roc:78` | RUN (proxy), TEST, TRACE | none | CLI |
| F14 | T | A header pin that is not a full id (`0.2.0-rc1`, `nightly-...-safe`, `0.1`, `v0.1.0`, `alpha4-rolling`): `roc check` **runs the default compiler with no message**. `tln install` gives exit 19 `the roc pin ... is not a full compiler id`. `.roc-version` with the same text gives exit 19 in the proxy too. The 3 places differ | R-SC12, R-TF5, Resolution 1 (roc reads `1.0.0-rc1`) | `Base.roc:372-378` against `Locked.roc:54` and `Compiler.roc` `version_file` | RUN | X2, X8 | CLI, design D3 |
| F15 | T | A prefix of a version matches another version: `tln roc install 0.1.1` installs `0.1.10` when 0.1.1 is not in the list. The same for `roc remove 0.1.1` (it removes 0.1.10) and `roc default` | R-SC10, R-SC12 | `Nightlies.roc:554-566` | TEST | none | CLI, design D6 |
| F16 | L | Second sources of the list that do not take the source of the run (they read only the GitHub nightlies list): `setup` (`RocInstall.roc:281`), R-SO14 in commands (`NoRank.roc:173`), `tool install` pin (`ToolCompilerFlow.roc:119`), `tool update` (`ToolUpdateFlow.roc:344`), `probe` range (`ProbeSearch.roc:72`), `Start.roc:84` default, the rank-4 fallback (`RocInstall.roc:253`). A release that only one of the 2 sources has is found by one command and not by another. These also never do the log check | R-CV1, R-LV1 | as listed | TRACE | none | CLI |
| F17 | L | The log check is written for the one group `roc-lang/nightlies:`. A leaf of any other compiler group goes to the package check and fails with the URL fault (exit 16) | R-LV2, R-SG3 | `LogProof.roc:49`, `:69`, `:75` | TEST | X1 | CLI, design D1 |
| F18 | L (registry rows) | Rank 2 rows on one held compiler use a domain with `published_at: 0`. For a nightly the tag has the date. A release then is 1970: rows `[nightly, 0.1.0]` are lost, so the registry evidence of a release is incomplete in the ladder, `why`, `verify`, smoke | R-EF1 | `Ladder.roc:348`, `:429`, `EvidenceFlow.roc:75`, `InstallFlow.roc:376`, `PickLoop.roc:553`, `ProbeRange.roc:82`, `ShareHook.roc:157` | TEST (Matrix), TRACE (callers) | none | CLI |
| F19 | T | `-safe` tags: see section 4 | R-CV1 | section 4 | RUN, TEST | X11 | CLI, registry |
| F20 | T | `tln roc install stable`, `stable@latest`, `roc default stable`: `no compiler matches stable`. `tln roc update stable`: `stable is a reserved channel name`. `roc channel list` shows only `nightly`. The word is refused in 2 ways and no text says what it is | R-CH1, R-CH3, R-CH8 | `Channel.roc:206-219`, `:661`, `:739`; `ManageUpdate.roc:23-30` | RUN | none | design D2 |
| F21 | T | Texts that are false now: README line 263 (`Roc has none yet`); `No roc release is known, so no compiler can be selected.` (`Pin.roc:303`); `Use a release, or change the nightly switch` (`Pin.roc:235`) when none can be installed; `the compiler has no recorded sha256 or is not a nightly` (`ProbeShare.roc:224`); Resolution 1 and R-NS2, R-CV1 in the design | R-OUT2 | as listed | TRACE | none | CLI, design |
| F22 | T | The compat bot, the sweeps, the hints and the probe share never cover a release: `PUT /v1/toolchains/0.1.0` is 422, a hint on it is never sent (filter 3), `BotFlow` refuses the operand. So with a registry a release has no bot evidence at all. Each `add` on 0.1.0 runs its own probes (correct, slower) | R-AP57, R-CT2, R-SH3, R-MX18 | `ShareQueue.roc:86`, `Smoke.roc:66`, `ProbeShare.roc:92`, `BotFlow.roc:150`, worker list in section 6 | TRACE | none | registry |
| F23 | L | The registry order is `nightly >> 28, t, id`; the client order is "on the same date the release is newer" whatever its time. If a release row is added with a date id, the 2 orders differ on the day of the release, and the epochs, runs and windows then mean other intervals on the client | R-MX16, R-NS1 | `worker/sql/closure/prefix.sql:15-16`, `sql/0002_triggers.sql:108-176`, `PinOrder.roc:33-80` | TRACE | none | registry, design D1 |

### 2.3 Later

| Id | What the user sees | Where | Status | Owner |
| --- | --- | --- | --- | --- |
| F24 | A patch of an old series that comes later (`0.1.5` after `0.2.0`): `>=0.2.0` admits `0.1.5`, and `roc update` moves `0.2.0` to `0.1.5`, by date. R-NS1 and R-NS7 say it (settled). Noted so that the owner knows the effect | `PinOrder.roc:33` (TEST) | CLI / design |
| F25 | Words: `tln outdated` column `nightly range` and `nightly_range` in `--json`; `--no-check does not work when tln upgrade moves the nightly` (`Upgrade.roc:53`); help `With none: the nightlies` (`Help.roc:303`); `--json` member `nightly` in share and probe data | as listed (TRACE) | CLI |
| F26 | GC and `cache` know build dirs `compat-`, `nightly-`, `debug-` only. If roc names the dir of a release by its version, GC never removes it and `roc install` warns `the compat id of 0.1.0 is not known` | `Gc.roc` `is_build_name`, `Toolchain.roc` `learn_compat` (PLAUSIBLE, X9) | CLI |
| F27 | A `roc` on `PATH` built from source that prints `0.1.0` has the same id as the official release (R-SO10), so facts of both go to one key of `compat.db` | `PathRoc.roc` `finish`, `Facts.roc:16` (PLAUSIBLE, X3) | design |
| F28 | A 0.0.2 client ignores release rows of `/v1/toolchains` (no harm; after the update `toolchains.json` already has them, so no second read is needed). A release with a tag that is not a semver text (`v0.1.0`) fails each `is_release` check: an id form must be chosen first | `Nightlies.roc:298`, `PinOrder.roc:133` (TEST) | design D1 (X2) |
| F29 | `tln roc channel add safe roc-lang/nightlies` works and gives the official nightlies a second id (`safe-2026-11-30-67e986d`), local only, with no pin form. A user who wants the `-safe` builds gets the plain builds under the name `safe` | `ChannelCmd.roc:234` (RUN) | CLI |
| F30 | A new tag form in a newer roc list is skipped with no warning; a `BadPage` of the second list (one entry with no `tag_name`) would fail the whole run if both lists share one fold | `Nightlies.roc:100-118` (TRACE) | CLI |

| F31 | A `-safe` `roc` on `PATH` is the plain nightly for Talon. Its facts (a panic of a safety check is a crash that the plain build does not have) go to the key of the plain nightly, and can be shared and published. Same class as F27 | `PathRoc.roc` `finish`, `Facts.roc:16` (RELEASE.md 8, TRACE; not run) | design (269a RQ11) |
| F32 | Two nightlies of ONE day: with `published_at: 0` (the callers of F18) the client orders by sha and the Worker by time. A run then gives a FALSE bot pass on the other one. No such pair in the live list; upstream has some (2026-09-01) | `PinOrder.roc` `same_day`, `Matrix.roc:38` (TEST) | CLI (269a3) |
| F33 | `0.1.0+hotfix` is a release id for the client (TEST). roc and the id draft do not take it | `PinOrder.roc:133` | CLI (269a2) |

## 3. What works today (with an installed or fake `0.1.0`)

| Item | Evidence |
| --- | --- |
| `0.1.0` parses, prints and compares as an id in pins, `.roc-version`, `ROC_TOOLCHAIN`, `roc +`, `default-roc`, `[toolchain] roc` (`=`, `^`, `0.1.*`, `>=`, `>=, <`, `0.1`, `*`) | RUN (installed 0.1.0 is selected in each), `PinTest`, `CompilerTest` |
| Mixed order with dates (date, then release after nightly, then version) in `Pin.order` | `PinTest.roc:195-212`. Only with a date for both (F3) |
| Switch off at rank 4 takes the release and not the nightly | RUN, `CompilerTest.roc:156` |
| `range_pick` / `range_allowed`: correct for a list with releases | `ToolchainTest.roc:396-421`, `ChannelswitchTest.roc:21-25` |
| `roc list` (KIND `release`), `roc remove`, the move of the default to a release or a nightly (R-RR1, with dates) | RUN, `ManageTest.roc:250-281` |
| `roc` on `PATH` with a release id counts as installed | `PathrocTest.roc:152-167` |
| Age and exclude names: `roc-lang/roc` for a release, no filter by name | `AgecompilerTest`, `ToolchainTest.roc:570-580` |
| A registry window `from = to = 0.1.0` is accepted and read as missing ends: more facts, none wrong | `worker/lib/ClosureQuery.roc:240-244`, `ClosurerequestTest.roc:67-71`, R-AP60 |
| A held release and runs of nightlies only: no phantom fact (the round domain puts it at 1970) | TEST |
| Old Rust tags: skipped in the list, refused as a pin by `tln` (but see F14 in the proxy) | RUN |
| A user-channel id never parses as a release and a channel name can never be `stable` or look like a version. A user channel cannot shadow a release id | `ChannelidTest`, `Channel.roc:762`, RUN (`roc channel add rel roc-lang/roc`: exit 2 `no release tag ends with <date>-<sha>`) |
| `.talon.json`, `toolchains/0.1.0/`, GC pins, first-seen rows: keyed by text, no nightly form needed | `ToolchainTest.roc:164`, `Gc.roc:234`, TRACE |
| Share, smoke share and probe share never send a release id | `SharequeueTest.roc:149`, `SmokeTest.roc:156`. Only `publish` does (F6) |

## 4. The `-safe` tags of roc-lang/nightlies

Live list, 2026-12-01: each nightly from 2026-11-07 on can have a second, non-draft, non-prerelease release `nightly-<date>-<sha>-safe`, published about 10 s after the plain one, with 5 assets that have a digest. 19 of the newest 100 releases.

| Reader | Result | Status |
| --- | --- | --- |
| `Nightlies.parts_of` (the GitHub list, `list!`) | Skipped before `published_at` and the assets are read. It cannot be the newest, cannot shadow or duplicate, cannot make a `BadPage` | TEST, `ChannelreleaseTest.roc:63`, `:162` |
| `tln roc install <tag>-safe` | Exit 2 `no compiler matches ...` (registry and `direct`) | RUN |
| Asset choice of the plain release | Only assets inside the plain release are read; no second match seen | live list, TRACE |
| Page slots of the client | Not lost: all pages are read (`Github.roc` `next_page!`). Cost: 4 pages now, 1 more request sooner. Without a token (60 an hour) it counts | live `Link` header |
| `ROC_TOOLCHAIN`, `.roc-version` | Exit 2, exit 19 | RUN |
| Header pin `-safe` | `tln`: exit 19. Proxy: **silently runs the default compiler** (F14) | RUN |
| `roc` on `PATH` that is a `-safe` build | It prints the plain id (X11), so it counts as the PLAIN nightly (F31). The first text of this row (`Local`) was wrong | TEST of the parse, RELEASE.md 8 |
| Registry `PUT`, hints, facts | No id (`NotANightly`): 422 or 400. The bot drops the tag before | TEST |
| Bot: `releases?per_page=7` | **Page slots are lost.** The newest 7 releases now have 3 plain nightlies (11-30, 11-27, 11-26). The design says "the newest 7 nightlies", so a bot stop of 4 days loses nightlies for ever. With one more variant per day it is 2. Severity: should, owner registry (`BotFlow.roc:160`) | live list, TRACE |
| `roc channel add` | Reads page 1 only, skips `-safe`; see F29 | RUN |
| `scripts/real-cache.sh:47` | Exact pattern, not affected. `get-roc.sh` takes any `ROC_TAG` | TRACE |
| v0.0.1 users | `parts` and `Selector` at tag v0.0.1 read exactly 5 parts too: skipped. They have the extra page and the silent proxy of F14 (PLAUSIBLE: not run). v0.0.1 has no registry, publish, log check or channel code | TRACE (`git show v0.0.1`) |

## 5. Option analysis for a registry run (R-CH16 style or listed)

### 5.1 "A release is direct-only for 0.0.2, also when a registry is set"

| Part | What the CLI needs | What breaks or is silently wrong if it is not done |
| --- | --- | --- |
| List | Read the second GitHub list in each place of F16 and next to each `list_registry!` (`Nightlies.roc:357-377`, `RocInstall.roc:245`), then merge with R-NS1 (F8) | `list_registry!` filters by `parts`, so nothing appears. `--snapshot log:N`: a release has no log index, so R-AP19 cannot hide it; the result of a run with `log:N` is not reproducible (G3) |
| Source per compiler | `via` is one value for the list. It must be per row: `sha256_source`, the first-seen `source`, `LogCheck` (`RocInstall.roc` offer, `source_of`) | A direct row with `via = Registry` is recorded as `registry`. The log check finds no row for it and does nothing |
| Log check (R-LV1, R-SE11) | A decision: skip for a release, and say so | No check and no message: the user of a registry believes that the compiler is in the log |
| Network | A registry run now calls api.github.com (rate limit 60 an hour with no token). If that list fails, the rule must say if the command goes on with nightlies only | Each `add`, `update`, `install` in CI can fail, or the pick changes with the weather |
| Closure window (R-AP60, R-AP74) | Either end can be a release (`ClosureRequest.ends`). The Worker reads it as a missing end: correct but a bigger answer. Better: the nearest listed nightly on the right side | No wrong fact. `0.1.*` with the switch off asks for the whole domain each time |
| Evidence | Leave releases out of `Matrix.rows`, of `Matrix.intervals` and of case (b) of R-EP6, or only in the epoch of their own | **F11, F12: false bot passes**, silently. They also reach `outdated` and `why` |
| Held release | `Held("0.1.0")` gives both ends missing. Rank 1 facts are used. No bot row ever matches | Correct |
| Share / hints | Filter 3 already drops it (Q431). Nothing to do | None |
| Publish | Filter `Publish.facts` (F6). Fewer facts: a package tested only on 0.1.0 gives the warning `no probe facts` | F6: publish fails with 400 |
| `tln` bot | Nothing. It never sees a release | No evidence for releases (F22) |
| Audit | `Held(pin)` window only; audit does not read compiler facts | None |
| Privacy guard | It checks repositories of packages. A release id names none. The GitHub list is of a public repo | None |
| R-RG9 fallback | The second list is the same in both modes | None |
| Old clients | None: no registry row changes | None |

### 5.2 "Only when the registry lists it"

| Part | What is needed | What breaks or is silently wrong if it is not done |
| --- | --- | --- |
| Registry | All of section 6 | `tln` has no release (F1) |
| Clients | F10 fixed in 0.0.2 BEFORE the first row. A row that a client does not know is skipped, but run and epoch ends are not | **F10: wrong bot facts on all nightlies** for each client that shipped without it |
| `direct` users, R-RG9 fallback | They have no list of releases. A fallback run loses the release: `^0.1` is exit 10, `upgrade roc` moves a 0.1.0 project to a nightly (F5) | Two modes with 2 domains. `direct` is a supported mode |
| Places of F16 | Each must read the registry list | `setup`, R-SO14, tools and `probe --range` do not see the release |
| URL, log | `row_release` (URL repo), `LogProof` group, both by the row | 404 at download; exit 16 (F17) |
| Order | F23, F18 | Interval meanings differ on one day; lost evidence |
| Window | A release is a placeable end | None |
| Evidence | The bot sweeps it, so F11 does not occur for runs (the release is its own place). F12 stays when it was not swept | F12 |
| Share, hints, publish | Change Q431 and `Publish.facts` only when the Worker takes the id; an older Worker refuses (F6) | 400 |
| Audit, privacy guard | Nothing | None |
| Time | Two deploys before 0.0.2 has any value | Release date |

## 6. Registry: what the TalonRegistry session must change

Live `GET https://registry.roc-talon.org/v1/toolchains` (no token): 134 rows, 27 tags, one page (`more` false). **No row that is not a nightly.** Newest tag `nightly-2026-11-27-f79ae91`. `nightly-2026-11-30-67e986d` (published 2026-11-30 22:42 UTC) was not there at 2026-12-01 21:58 UTC. The last scheduled bot run is 2026-11-30 16:06 (success); no run of 2026-12-01 was listed. The cause was not checked.

| Must hold a release | Today | Where |
| --- | --- | --- |
| Id (R-IK4, 64-bit, date in the high bits) | `NotANightly` | `packages/records/Id.roc:13-27`. A version has no date: the id cannot be computed from the tag alone, which each route does |
| `PUT /v1/toolchains/{tag}` | 422 step 1; GitHub URL fixed to roc-lang/nightlies; asset prefix `roc_nightly-` | `worker/lib/Toolchains.roc:31`, `:199`, `:227-231`, `picked_for`; `worker/ToolchainRoutes.roc:50` |
| Leaf group (R-SG3) and the trigger | `'roc-lang/nightlies:' \|\| NEW.target` in SQL: a new migration | `worker/lib/Toolchains.roc:199`, `sql/0002_triggers.sql:26-31` |
| Order (R-MX16) | `nightly >> 28, t, id` in the shared CTEs, the artifact queries and the transition triggers | `worker/sql/closure/prefix.sql:15`, `worker/sql/compat/artifact_runs.sql:3`, `artifact_hints.sql:2`, `sql/0002_triggers.sql:108-176` |
| Compat post, sweeps, work list | 400, 404 | `worker/lib/Compat.roc:89`, `:97`; `worker/CompatReadRoutes.roc:39` |
| Hints | 400 for the WHOLE request | `worker/lib/Hints.roc:82` |
| Publish facts | 400 for the whole publish (F6). Advice: skip and count, so an older registry never blocks a publish | `worker/lib/Publish.roc:65` |
| Closure window | Missing end (good) | `worker/lib/ClosureQuery.roc:240` |
| Trim (R-CT15) | Works by `published_at`; no change | `worker/lib/Daily.roc:30` |
| `records.Toolchain` row | No member names the repo. A row of a release needs a source (a new optional member, or a rule on the tag form) | `packages/records/Toolchain.roc` |
| Bot | Operands and list: nightlies only. `per_page=7` (section 4) | `BotFlow.roc:150-160`, `Bot.roc:227` |

## 7. Test gaps

Tests that use a release id:

| Layer | Cases |
| --- | --- |
| L0 | `PinTest`, `CompilerTest`, `ManageTest`, `ToolchainTest`, `AgecompilerTest`, `PathrocTest`, `ChannelswitchTest`, `ChannelidTest`, `ChanneldefaultTest`, `ChannelinstallTest`, `ChannelrangeTest`, `ProxyTest`, `ConsentTest`, `ToolTest`, `ToolCompilerTest`, `ClosurerequestTest`, `SharequeueTest`, `SmokeTest`, `IntentTest` (config) |
| L2 | `roc/so1-ranks` (an installed release), `roc/us1-use` (project p28: exit 13), `consent/dl1-resolve` (u11: exit 13) |
| L3 | None: each `0.1.0` in `tests/scenarios/compilers` is a package version |
| W0 to W2 | `ToolchainsTest:290` (422), `IdTest:42` (no id) only |

Flows with no release case at all: the list and its paging, install, the asset choice, the log check, `roc update`, `init`, `setup`, `upgrade`, `upgrade roc`, `outdated`, `why`, `install`, `add`, `x`, `tool install` with an installed release (except the order), the proxy with a release in the list, `probe` and `probe --range`, `publish` facts, epochs, matrix, inferred facts, a run end that is not in D, GC of a release, `TalonRemove` counts, `channel list` with `stable`.

Assertions that rest on "only nightlies exist" (they change with the slices):

| Test | Assertion |
| --- | --- |
| `PinTest.roc:48`, `:51` | `>=` never admits the other kind (F9) |
| `PinTest.roc:211-212`, `CompilerTest.roc:324`, `ToolCompilerTest.roc:50-51` | A release with no date is older than each nightly (F3, F5, F13) |
| `ProxyTest.roc:168`, `:202`; `ConsentTest.roc:288-289`; `ToolTest.roc:306`; `ToolCompilerTest.roc:190-191` | A release is refused for a download (F2) |
| `ToolchainTest.roc:148-155` and the `domain` / `latest` rows with the switch off | Empty domain (F7) |
| `ToolchainTest.roc:412`, `ClosurerequestTest.roc:98-141` | The list has nightlies only |
| `NightliesTest.roc:73`, `ChannelreleaseTest.roc:85`, `NightliesTest.roc:425` | `0.1.0` is no build; `no compiler release is known` |
| `ManageTest.roc:369`, `ChanneldefaultTest.roc:43` | `roc update` moves a release default to any nightly (F4) |
| `ManageTest` and `RocUpdateHintTest` texts | `is the newest` with a nightly only |
| `SharequeueTest.roc:149`, `SmokeTest.roc:156` | Filter 3 refuses a release (stays true for direct-only) |
| `ClosurerequestTest.roc:71` | Window `0.1.0` (stays) |
| `MatrixTest`, `EpochsTest` | D has nightlies only; a hidden end is always a dated nightly (F10, F11) |
| `BotTest` (`tags`) | The list has nightlies only, no `-safe` row |
| `LogproofTest` | One compiler group (F17) |
| `OutdatedTest`, `PublishTest` (CLI facts) | Nightly ids only; no row of another kind (F6) |
| L2 `roc/us1-use` stderr line 28, `consent/dl1-resolve` u11 | Exit 13 for a release (F2) |
| L2 `registry/so13-range-none` | A semver range has no compiler |
| L3 `compilers/cl1-nightly-list` | The call count of the list (one repo) |
| `worker/tests/unit/ToolchainsTest.roc:290-291`, `packages/records/tests/IdTest.roc:42` | 422 / `NotANightly` |

Note: `flowprobe nightlies` prints `nightly <id>` for each row (`cli/flowprobe.roc:325`).

## 8. Design questions (TW17: options, with a recommendation; not decided)

R-NS1 to R-NS11, R-C15, R-CH3, R-DI3 and N3 are settled and are not here.

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| D1 | The source and the asset rule of a release (R-CV1, R-CV2), the id form, the registry id (R-IK4), the leaf group (R-SG3) and R-AP57 step 1 for 0.0.2 | (a) direct-only, also with a registry. (b) only when the registry lists it. (c) direct-only now, the registry after 0.0.2, with F10 fixed now | (c). It has no deploy before 0.0.2, and it is safe only with F10, F11 and F6 done. Section 5 |
| D2 | The shape and the words of `stable` (R-CH1): is `stable` a ref (`stable`, `stable@latest`, `stable@-1`)? Does `roc update stable` exist? Does `channel list` show it? | (a) all three. (b) ref and list, no `update` word. (c) ids only in 0.0.2, `stable` stays reserved with one clear text | (a) if the cost fits, else (c). Not the 2 different refusals of F20 |
| D3 | A pin that is not a full id (F14): what does the proxy do, and is `X.Y.Z-rcN` an id? roc reads `1.0.0-rc1`. R-DI3 only hides it from the list | Proxy: (a) exit 19 as `tln`. (b) a warning and the default. Id: (c) a prerelease is an id that can be named and is never selected. (d) it is not an id | (a) and (c) |
| D4 | F4: `roc update` when the newest allowed compiler is older than the default. R-RU2 says "moves to the new release". And: should it move from a release to a nightly? With R-NS1 it does, at the first nightly that is 2 days old after the release | (1) never move to an older id (note). (2) also stay in the kind of the default (nightly or release), as R-CH15 does for user channels. (3) as written | (1) is needed. (2) is a product choice for the user: with (3) each user who runs `roc install 0.1.0` and later `roc update` is on nightlies again |
| D5 | F11, F12: the evidence of a release that the registry does not list | (a) a release is never in a registry run or epoch, and is never an R-EP6 (b) target or a source next to a nightly. (b) only rank 2 is cut, R-EP6 (b) stays. (c) as written (by date) | (a). It costs probes and gives no false pass |
| D6 | F15: prefix match of versions | (a) a text that parses as a full version is never a prefix. (b) a version prefix matches only at a `.` (`0.1` matches `0.1.x`). (c) both | (c) |
| D7 | 5.1 with a registry: the GitHub list of releases cannot be read | (a) go on with the registry list and a note. (b) exit 15. (c) read it only when the range, the pin or the command can take a release | (c) then (a) |
| D8 | `--snapshot log:N` and a direct-only release | (a) hide all releases. (b) compare the time of leaf N. (c) refuse | (a): G3 |
| D9 | No log check for a direct-only release with a registry set (R-LV1, R-SE11) | (a) one line at install. (b) silent | (a) |
| D10 | `tln init` and R-SO14: with R-NS1 a new project gets the newest by date, so a nightly again 2 days after the release. Intended? The design settles it; asked only because the user wants "0.1.0 support" | (a) as written. (b) `init` prefers the newest release | The user decides. No change is needed to ship |
| D11 | `-safe` builds | (a) stay not supported, one clear text (`<tag> is a -safe build: Talon does not install it`). (b) an id of their own | (a) for 0.0.2 |

## 9. Proposed split (order; no ids given)

Sizes: S below 100 lines of code, M 100 to 300, L above 300, tests not counted.

| Order | Slice | Findings | Size | Before 0.0.2 | Needs |
| --- | --- | --- | --- | --- | --- |
| 1 | Publish facts: only compilers that the registry takes | F6 | S | Yes | none. Worth it even if releases wait |
| 2 | Order and ranges: an id with no date (bound, run end, H) has no place in place of "oldest"; two releases compare by version when a date is missing; R-NS7 over both kinds; `times` to `Pin.gate`, `outside`, `newest_installed` and the tool order | F3, F5, F9, F10, F13, F18 | M to L. May split: (2a) PinOrder and ranges, (2b) Matrix and epoch ends, (2c) callers with `times: []` | Yes. 2b is the one that cannot be fixed after shipping | D4 (1) |
| 3 | List of releases: the pure reader, the asset rule, the order key, `domain` with the switch off, the second GitHub list, merge, first-seen rows | F1, F7, F8, F30 | L. Split: (3a) pure, (3b) fetch and the one list function that all callers of F16 use | Yes | D1, D7, D8, X1 to X7 |
| 4 | Install and consent of a release: `want`, `required_want`, baselines, tool pins, per-row source, URL, log line | F2, F16, F17 | M | Yes | D1, D9, X3, X5, X9 |
| 5 | Evidence of an unlisted release | F11, F12 | M | Yes (with slice 3) | D5 |
| 6 | `roc update` / default moves | F4 | S | Yes | D4 |
| 7 | Names: proxy on a bad pin, prereleases, version prefixes, `stable`, `-safe` text | F14, F15, F19, F20 | M | F14, F15 yes; the rest if time | D2, D3, D6, D11 |
| 8 | Texts, README, help, one live L3 / nightly CI case with the real release | F21, F25 | S | Yes | 3, 4 |
| 9 | Registry: Worker skips unknown ids in publish facts and hints; bot reads enough pages for 7 plain nightlies | F6, section 4 | S | The bot part soon | none |
| 10 | Registry: release rows (id, leaf, trigger, order, bot, records) | F22, F23, section 6 | L | No | D1, slice 2b shipped |
| 11 | GC, `cache`, words | F26, F27, F29 | S | No | X9 |

The bugs that v0.0.1 already has (the same code is at tag v0.0.1; source read, not run): F1, F2, F3, F4, F5, F7, F13, F14, F15. They need a `0.1.0` in `toolchains/`, on `PATH`, in a pin or in a range. F6, F10, F11, F16 to F18 need registry code, which v0.0.1 does not have.

Smallest safe set if 0.0.2 must ship with no release support: 1, 2b, F3, F4 and F5 of slice 2, the proxy part of 7, and README line 263. These are true for users today who have a `roc` 0.1.0 on `PATH`.

## 10. How it was checked

| Item | Detail |
| --- | --- |
| Probe tests | `.tmp/channel-audit/u/P.roc` with `roc test` (pinned nightly), in a 16 GB scope; no job reached its cap |
| CLI runs | `.tmp/channel-audit/h/` (isolated), fake `roc` scripts in `toolchains/0.1.0` and one nightly, with a real `.talon.json` form |
| Live reads | `/v1/toolchains` (2 reads), page 1 of `roc-lang/nightlies` (no token), `gh run list` of the bot workflow (read only) |
| Not checked | macOS and Windows install; a real release archive (X5); `roc use`, `add`, `init`, `upgrade` end to end on a real 0.1.0 (the fake `roc` cannot unpack: F5 is a TEST of the plan function); L2 / L3 with a fake release list; v0.0.1 binary (source only); the Worker was not run (TRACE); performance of the larger closure answers; `cloudflare-workers/`; why the bot has no run of 2026-12-01 |

## 11. After the answers (2026-12-02)

| Finding | Change | Slice |
| --- | --- | --- |
| F3 | A release compares by version (Q648), not by date: the date is not needed | 269a2 |
| F4, F5 | Stay in the line, never backwards (Q648) | 269c1, 269c2 |
| F8 | Two lists in place of one order | 269b1 |
| F9 | The rule of R-NS7 is replaced. The code of today (own kind only) is right if RQ2 (c) is accepted. No longer a blocker | 269a2, 269c2 |
| F10, F11, F12, F18, F32 | No place, no inference across lines | 269a3 |
| F13 | One function; which line first is open (RQ1) | 269c3 |
| F15 | Q650 D6 | 269a5 |
| F14, F19 | Q650 D3, D11 | 269a4 |
| F23 | Replaced by D-LINE and D-ORDER of the registry draft. The rest: ID-REVIEW section 5 | 267, 268 |
| F24 | Gone: versions, not dates | 269a2 |
| D1 | Q647, Q649 and the registry draft. Option (c) was not chosen: automatic choices wait for the registry | 269b, 269d |
| D4, D10 | Q648, Q649 | 269c, 269d2 |
| D2 | Not answered: RQ4 | 269c1 |
| D3, D5 to D9, D11 | Q650 | 269a, 269b |
| Section 5 | Both options are replaced by Q647 (named: direct) and Q649 (automatic: listed). The lists stay useful as check lists | 269b, 269d |
| Section 9 | Replaced by `docs/slices/269a` to `269d` and `270` | |
