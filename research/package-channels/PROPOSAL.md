# Compiler lines for packages and platforms: proposal

Date: 2026-12-02. Status: proposal for the user. No design file changed, no id assigned. Evidence: `EVIDENCE.md` (E1 to E11 are its sections).
**Observed** = read in the code or run. **Inferred** = my reading.

## 1. Recommendation in short

1. **Facts decide the compiler line of a package. The GitHub flag keeps the meaning that it has now: "not recommended for general use".** This is option (b), with a small door to (d) later.
2. **Nothing new in 0.0.2 for packages**, except what the two-line decision (Design Q648, Q649) needs anyway: facts for releases of roc, with no inference between the lines. Keep 5 properties that are hard to undo (section 7).
3. Later, with no client break: name a prerelease (`add X@1.2.0-rc1`), then, only if maintainers ask for it, a marker in the bundle that the author writes.
4. The prerelease/release split that the user prefers is possible in one form with no conflict with recent data (section 4, (d)), but no maintainer uses it, both shared release tools block it, and today it would carry no information: the same 42 of 50 packages check on both lines (E6).

Keep three things apart in each text:

| Thing | What it is | Where it lives | Can change? |
| --- | --- | --- | --- |
| **Flag** | GitHub `prerelease` | Only at GitHub. In no leaf and no row (as a flag). | Yes, also on an immutable release (E8) |
| **Pre-release version** | `-rc1` in the tag | In the URL, so in the group | No, permanent |
| **Compiler line** | "works with 0.1.x" / "works with nightlies" | Facts, header pin, `.roc-version`, notes | It changes as compilers appear |

## 2. What Talon does today (observed)

### 2.1 The flag

| Point | Today | Where |
| --- | --- | --- |
| `direct` | A release with the flag is skipped before its assets are read | R-DI3, `cli/lib/Index.roc` `read_release` |
| Ingest, publish | 422 `not-a-candidate` ("a prerelease") | `worker/lib/Ingest.roc` `candidate`, R-PU6 |
| `tln publish` | Exit 2 before the OIDC token is read: `the release <tag> of <owner>/<repo> is a prerelease. A prerelease is not used.` | `cli/lib/Publish.roc:141`, R-PUB2 |
| Reconcile | A list item with the flag is no new candidate. An indexed row of the same tag gets `withdrawn = 'prereleased'`. | `worker/lib/Reconcile.roc` `list_work`, `state_of` |
| Webhook | Reads the release again; the state on GitHub governs, not the event. Flag and `prereleased`: `withdrawn = 'prereleased'`; flag and `edited`: `'edited'`; flag and `published` or `released`: nothing. No flag: the index flow. | `worker/lib/Webhook.roc` `release_step`, R-PU17 |
| Stored? | **No column and no leaf has the flag.** The only trace is `releases.withdrawn`, which is mutable and is written only for a release that was indexed before. A release that was born with the flag leaves no trace. | `sql/0001_init.sql` |
| Yank | Independent (`yanked` column). A prerelease that is not indexed cannot be yanked (no row). | R-YK, `cli/lib/YankCheck.roc` (not read in full) |
| Audit | `prerelease` from `withdrawn` `prereleased` or `edited`, or the flag with `direct`. A warning: it never fails. | R-AU2, `AuditCheck.roc:180`, `AuditDirect.roc:48` |
| Short names, search | Only indexed packages. A repository with only prereleases (roc-redis) does not exist for them. | R-SN1 |
| Compat bot, sweeps | Live rows only (`withdrawn IS NULL`), so no facts for a withdrawn or a never indexed release | `sql/0002_triggers.sql` |
| `roc bump` baseline of `tln publish` | Skips withdrawn and pre-release rows | `PublishCheck.roc` |
| Channels R-CH* | Compilers only. R-CH4 skips the flag too. `stable` is a reserved channel name (R-CH3). | CLI R-CH1 to R-CH17 |

### 2.2 The pre-release version, and a correction of both messages that I got

The registry owner said first that a release version has no pre-release part, then that R-IK5 has a place for it. In the code both halves are true, at different levels:

| Level | What happens to `1.2.0-rc1` | Where |
| --- | --- | --- |
| `Semver.to_key` | It **can** hold it: bits 0 to 15 are a pre-release code from the first 2 characters of the first identifier. | `roc-semver` `to_key`; R-IK5 |
| `Version.column` | It **can** hold it: not exact, so `version_text` = `Semver.to_str` | `worker/lib/Version.roc` `column` |
| Leaf text | `version` = `Semver.to_str`, so it **can** hold it | `Ingest.roc:323` |
| **What ingest gives them** | The version of a release comes from the URL by roc's rule, which takes only the `X.Y.Z` run. So the version is **`1.2.0`**, the key is exact, `version_text` is empty, and the `-rc1` is in the **group** `.../{v}-rc1/`. | `PackageUrl` (roc-app-header), `Ident.of_url`, R-DI5, R-IK5 "A release version has no pre-release" |
| Proof in the live log | `roc-lang/path` `3.0.0-rc1` (flag not set): row with log index 170, `group` `github.com/roc-lang/path/releases/download/{v}-rc1/`, `version` `3.0.0`. A permanent leaf. | `GET /v1/releases` |

So the code path with a pre-release code is not reached by package releases (only by deps columns that use the same function on the same URL rule, and by `talon_version`). To use it would contradict roc, whose MVS sees `1.2.0` of another url id: **Talon must not "fix" this alone.**

How lossy is the code (`key_ties.mjs`, the model of `research/semver-key/`, and the code of `to_key`)?

| Question | Answer |
| --- | --- |
| Do different pre-releases share a key? | Yes, often: `rc1`, `rc2`, `rc10`, `rc.1`, `rc.2` all have `...1e1f`; each `nightly.<date>` pair; `alpha1` and `alpine`; `pre1` and `preview`; each number of 4094 or more. `RC1` differs from `rc1`. |
| Do they collide as rows? | No. `UNIQUE (form, version, version_text)`, and `version_text` is not empty for them. |
| Do they sort wrongly? | Never against the key order: the key is monotone (200,000 pairs in `research/semver-key/`). Ties need `Semver.order_relative_to` in the Worker. SQL-only code (`r2.version > r.version` in the sweep triggers) would treat a tie as "neither is newer" and take both. |
| A semver surprise | `rc10` sorts before `rc2` (text identifiers). `rc.10` sorts after `rc.2`. |

Consequence of the group rule: **an rc and its final are two packages for Talon and for roc.** `tln update` never moves a project from `{v}-rc1` to `{v}` (inferred from R-DI6, not run). If one closure has both, they do not unify (two url ids).

### 2.3 A flip

| Case | What happens | Observed / inferred |
| --- | --- | --- |
| **Indexed release gets the flag** (release to prerelease) | `withdrawn = 'prereleased'` at the webhook, or at the reconcile in 1 h (24 h with the App). The label keeps its hash, the leaf stays. | Observed in code |
| Projects that already pin it | They go on: R-C9 keeps the header value, `--frozen` makes no index call, the URL still downloads. `audit` and a resolve print a warning. The row is dropped for every other choice. Transitive use continues (headers decide). Facts are not added by the bot any more. | Observed in code and design |
| **The flag is removed again** | The same asset hash: `withdrawn` is cleared, the same `log_index`, the same `published_at`. Another asset: `asset-replaced`. | Observed in code (`row_changes`) |
| **A release that was born with the flag is promoted** | Yes, it can be listed. With the App: action `released` (or `edited`), index job. Without: the next reconcile (1 h). It becomes a normal new row. | Observed in code; the events are from the schemas (the live test was never run) |
| Its place | `log_index` and the leaf time: **the time of promotion**, after releases with larger versions. The resolver orders by version, so the pick is right. `?after=` readers see it. | Observed in code |
| Its `published_at` | What GitHub gives then. Inferred: the time of the **first** publish as a prerelease (an edit does not change it: observed for edited notes; not tested for a flip). | Partly |
| `min-release-age` | Compares `published_at`. So a prerelease that is 2 days old passes the age in the second of its promotion: **the age protects nobody at a promotion.** | Inferred from `Age.hides` |
| `--snapshot <time>` | A time between first publish and promotion now shows a release that was not a candidate at that time: **not reproducible.** `--snapshot log:N` is right. | Inferred |
| Label protection | Before promotion the registry has no hash for the label. On a mutable release the asset can be replaced while the flag is on, and nobody sees it. 204 of 315 recent releases are immutable (E3). A header that pins it has the hash and is safe. | Inferred |
| Bot window | R-MX11 counts 548 days from `published_at`; a promotion does not restart it. | Observed in SQL |

### 2.4 What a user sees today

Run with a local `tln` build (0.0.1 as printed), `direct`, and a local stub of the GitHub API that serves the cached basic-cli list (`user_sees.sh`; no request left the machine):

| Command | Output |
| --- | --- |
| `tln add o/onlypre` (each release has the flag) | `no release of o/onlypre matches 'latest'.` It does not say that prereleases exist. |
| `tln add roc-lang/basic-cli@0.26.0-rc1` | `no release of roc-lang/basic-cli matches '0.26.0-rc1'. Close versions: 0.26.0, 0.25.0, 0.24.0.` |
| `tln add https://github.com/.../0.26.0-rc1/x.tar.zst` | `... is not a package name: use a short name, owner/repo or host/path` |

So the only way to a prerelease is a hand edit of the header. Then Talon holds the value and reads its facts from the archive (R-AP28: the ingest gives 422, so case 3). The registry answers "unknown" for it in `audit` (a `not-indexed` note). With the registry the missing-name text is R-AD35's (`FullName.roc:78`), which does name prereleases.

Hidden by R-DI3 alone: **57 releases in 13 repositories, all release candidates or development builds, 44 in indexed repositories** (E7). None is "a nightly-line release". So R-DI3 hides today what it should hide.

## 3. The options

| | What it is |
| --- | --- |
| **(a)** | The flag is the line: release = release line, prerelease = nightly line |
| **(b)** | Facts decide. The flag means nothing new (a prerelease is skipped) |
| **(c)** | A marker that the author writes, in the bundle (`roc:` pin or a minimum), the tag, or a semver id |
| **(d)** | (b), and the flag on a **plain `X.Y.Z` tag** as a hint for the nightly line. A flag with a suffix stays a candidate release. |

### 3.1 Comparison

| Question | (a) flag | (b) facts | (c) author marker | (d) mix |
| --- | --- | --- | --- | --- |
| Maintainers must | Mark each nightly-line release, change the shared tools, stop using the flag for RCs | Nothing. Better: send facts for both lines | Write the marker in each release | Nothing; optional flag |
| Existing finals (438 since June, 255 name a nightly, none flagged) on day one | All become "release line". 8 of 50 newest do not check on 0.1.0: wrong. A strict reading (old = nightly) leaves the stable user with 0 to 2 packages. | Right at once: 42 of 50 are usable on 0.1.0, the 8 are refused by fact | Unknown for 49 of the 50 newest until the next release (1 has a pin, and it is a nightly pin) | As (b) |
| Existing prereleases (57 RCs) | All become nightly-line candidates: wrong, and each is in its own group (2.2), where R-DI6 "the group of the newest candidate" would give `tln add roc-parser` the group `{v}-rc.1` (8.0.0-rc.1 is newer than 7.0.0) | No change | No change | No change: no RC has a plain tag |
| One release for both lines | Only as "release = both". A boolean cannot say "both 0.1 and nightly, not 0.2". | Natural: two runs of facts | A range or two values | As (b) |
| Two lines that need two releases | Two tags in one version order. Roc MVS takes the larger version, so a stable app with a transitive need of the nightly-line 1.3.0 is raised to it: **no mark can stop this, roc does not know it.** | The same; the check of the tuple fails and Talon says so (R-C5) | The same | The same |
| Mutable? | Yes, by anyone with write access, also on an immutable release | Facts are added, not edited; bot rows are separate | No: the hash covers it | The hint is mutable; facts are not |
| Authenticity | None: not in the release attestation, not in the log | The bot runs it; author rows by OIDC | The content hash, and the leaf of the hash | Facts as (b); the hint can only hide or order |
| A careless or bad flip | Moves a release in or out of every stable user's candidates. With the promote case: passes `min-release-age` at once. | Withdraws or lists a release, as today | No effect | As (b), plus the nightly line |
| A dependency is prerelease-only (roc-redis; roc-pdf pins `roc-deflate` 0.4.0-rc4) | Stable user: no tuple for a direct dep. Transitive: cannot be applied, headers decide. | As today: direct is not possible by name; transitive works | Works by the marker | As (b) |
| Pins already in headers | Work (R-C9), but `audit` would change meaning: "prerelease" is now normal | No change | No change | No change |
| `releases/latest` | Never points to a nightly-line release: README links, `gh release view`, `roc bump` baseline and the daily nightly tests of roc-automation skip it | No change | No change | As (a) for the few flagged |
| API limit (60/h) | No new call: the flag is in the list | 0 calls with a registry. `direct`: local probes of the candidates (R-DI9, 1 or 2 archives for each variable) | 0 (archive is read anyway) | As (b) |
| `direct` = registry? | Only if the registry stores the flag and follows it; lag up to 1 h. `direct` sees it at once: the two differ (against R-DI14). | Yes for the flag. Facts exist only in the registry; `direct` probes. | Yes: both read the archive | Differ by the lag, for the hint |
| v0.0.1 and 0.0.2 clients | They skip flagged releases in `direct`. If the registry lists them as normal rows, **old clients select them for stable users.** | No change | They ignore it | No change if rows are born withdrawn (section 7) |
| Other tools (roc, install docs, GitHub UI) | roc: no meaning. GitHub UI shows "Pre-release" to nightly users on a release that is fine: wrong message. | None | roc reads only an exact `roc:` pin and warns (exit 2) on a mismatch, so a pin in a bundle is a burden for each other compiler (inferred) | Little |
| Changes over time | The flag is static; "works with 0.1.0" does not say 0.2.0. Maintainers must edit old releases. | New facts for each compiler, by the bot | A minimum ages well; a pin does not | As (b) |

### 3.2 Where the two meanings of the flag conflict

| Release | "Not recommended for general use" | "Built for a nightly" | (a) reads | Right for the stable user | Right for the nightly user |
| --- | --- | --- | --- | --- | --- |
| RC of a library, built with 0.1.0 | yes | no | nightly line | skip | **skip too**, unless named |
| RC, built with a nightly (62 of 79 today) | yes | yes | nightly line | skip | **skip too** |
| Good release, built with a nightly, works on both (most today) | no | yes | either flag is wrong | take | take |
| Good release that needs a newer nightly | no | yes | nightly line: right | skip | take |
| RC of a nightly-only release | yes | yes | cannot say it: one bit for two facts | skip | skip |

Only row 4 is helped by the split. Today nobody in the survey has published such a release with a mark, and facts handle row 4 without one.

### 3.3 For the user's split (evidence for it, weighed fairly)

- It is easy to explain, it is visible in the GitHub UI, and it keeps `releases/latest` good for stable users.
- The slot "flag and plain tag" has been free since 2026-06-15 (0 of 81), so (d) has no conflict with recent data.
- Facts can lie in one direction: a package can check on 0.1.0 and still misbehave there (the unit probe runs nothing). An author could know this and want to say it.
- A registry that is down, or `direct`, has no bot facts. A flag would help there. (A local probe helps more.)

## 4. Recommendation and why

**(b) now. The flag stays "not recommended".** Reasons:

1. The flag already has one clear meaning: 75 of 81 recent uses are release candidates, both shared tools enforce it, and the roc compiler releases use it so too.
2. The largest independent group (niclas-ahden, 24 repositories) has already built (b) for both lines since 2026-12-01: one release, tested each day on the newest release and the newest nightly, the result written next to it. roc-star and roc-signals (2026-11-30, 12-01) are finals that say "also passed with 0.1.0". Talon's bot does the same work with a better record.
3. The flag is mutable and not authenticated, and Talon's promise is a log. A line that decides what stable users get must not be an unlogged bit.
4. On day one (b) is right for 50 of 50 packages. (a) is wrong for the 8 finals that fail and for the 57 RCs.
5. It needs nothing from maintainers.

What (b) needs, and it is the work of the release-line slices anyway: **bot facts for release 0.1.0.** Without them the stable line has no matrix facts (E6: none today), each stable user probes locally, and "no inference between the lines" (Q648) means that nightly facts do not help. The hints of rank 3 and 4 (pins) name only nightlies, so they give no order on the release line either: rank 5 (date) and the version order do the work. Inferred: on day one a stable resolve tries the newest release first, and 42 of 50 times it passes at once.

**What would change my mind**

| Observation | Then |
| --- | --- |
| 3 or more independent maintainers ask for, or start, a nightly-line release series that **checks** on the release compiler but must not be used there | (c) or (d) |
| roc adds a compiler range for packages (Anton's "version in the main roc file") | (c) with roc's own field, at once |
| roc-lang/release-package or roc-automation adopts "flag = nightly line" | (d), then a new look at (a) |
| The measurement of E6 repeated after 0.1.1 shows that more than about 1/4 of the newest releases fail on the release line and an older release passes | (b) is still right, but the search cost and the messages need work |
| The real GitHub flip test shows that `published_at` changes on promotion | Question 4 below is moot |

## 5. What changes for users under (b) (texts are for the human review, TW24)

| Case | Text or behaviour (draft) |
| --- | --- |
| `add X`, each version fails on the held release compiler, a nightly passes | The normal exit 10, plus: `X 1.3.0 passes on nightly-2026-11-30-67e986d. Your line is releases. To change it: tln roc use <nightly>` (a fact, not a move) |
| `add o/r` with only prereleases | `o/r has 4 releases, each is marked as a prerelease (newest 0.1.0-rc4). Talon does not choose a prerelease.` |
| `add X@0.26.0-rc1` | Now: say that the release exists and has the flag. Later: take it (question 2). |
| `outdated`, `why` | One column or line for each line of the facts (no inference) |

## 6. Questions (TW17)

### Question 1. What does the GitHub flag mean for a package or platform release?

| Option | |
| --- | --- |
| (a) | The nightly line |
| **(b)** | Not recommended for general use; skipped, as R-DI3 today. Facts decide the line. **Recommended.** |
| (d) | (b), and a flag on a plain `X.Y.Z` tag is a nightly-line candidate |

### Question 2. Can a user name a prerelease (`tln add X@1.2.0-rc1`)?

| Option | |
| --- | --- |
| (a) | No, as today. Only a better message. **Recommended for 0.0.2** (or nothing). |
| (b) | Yes, an exact tag by name, never by a range. It needs an answer to the group (2.2): the entry is in the group `{v}-rc1`, `update` cannot leave it. Talon could offer `update` to the plain group of the same repository when a final of the same or a larger `X.Y.Z` exists. **Recommended for later**, as Q650 D3 does for compilers ("an id that can be named and is never selected"). 11 published packages already pin such URLs. |

### Question 3. Does the registry index prereleases at all?

| Option | |
| --- | --- |
| **(a)** | No, as today. **Recommended for 0.0.2.** Nothing permanent. |
| (b) | Later, as rows that are **born** with `withdrawn = 'prereleased'`. Old clients then skip them in each choice, audit warns and does not fail, the hash is logged before a promotion, and the bot could give facts. A new text (for example `prerelease`) would make the audit of old clients fail (R-AU2 `Other`), so use the existing one. Cost: a permanent leaf for each RC. |
| (c) | As normal rows with a new member `prerelease`. **Not possible without harm:** 0.0.1 and 0.0.2 ignore the member and select them. |

### Question 4. When a prerelease is promoted, which time counts for `min-release-age` and `--snapshot <time>`?

| Option | |
| --- | --- |
| (a) | GitHub `published_at`, as today. A promoted release has no waiting time, and a time snapshot is not stable. |
| **(b)** | With a registry: the later of `published_at` and the leaf time of its row. **Recommended**, as a registry-side field or a rule of the client. Note: for a repository that is indexed for the first time, the leaf time is now for all its old releases, so the rule must apply only to a release whose row came in later than the repository's first row plus the reconcile interval, or the age would hide the whole package for 2 days. The rule needs its own small design. `direct` has no such time. |
| (c) | The registry writes the first-seen time of the **final** state in a new member, NULL for a first index. The cleanest; it needs a column. |

Not for 0.0.2: RCs are not promoted by a flip today (0 found). It becomes urgent if question 1 is (a) or (d).

### Question 5. A marker by the author, if it is ever needed: where?

| Option | |
| --- | --- |
| (a) | `roc:` pin in the package header: roc warns for each other compiler (exit 2), exact only, 1 of 50 use it. Not recommended. |
| (b) | A minimum for each line in a file in the bundle, for example `talon.toml` `[package] roc = [">=0.1.0", ">=nightly-2026-11-13"]`. Immutable, hashed. Old clients ignore it (an unknown key is a warning; in a bundle nobody reads it). It needs a rule for `roc bundle` (does it add the file?). **Recommended if needed.** |
| (c) | A "Compatible with:" line in the notes: exists in 22 packages, but free text and mutable. Use it only to **show**, never to decide. |
| (d) | A tag or semver id (`1.2.0-nightly.N`): roc makes a new group for each N, so MVS, `update` and type identity break. Not recommended. |
| (e) | Wait for a field of roc. **Recommended now.** |

### Question 6. `roc-lang/path` `3.0.0-rc1`: an RC without the flag, indexed for ever.

| Option | |
| --- | --- |
| **(a)** | Nothing: it is in its own group, R-DI6 chooses the group of the newest release (4.0.0). **Recommended.** |
| (b) | A tag with a suffix after `X.Y.Z` is not a candidate (a stricter R-DI5). It would hide tags such as `1.2.0-core` that are normal somewhere. Today 1 of 295 rows is touched. |

### Question 7. Does the bot probe the release line for the same bot set as the nightlies?

| Option | |
| --- | --- |
| **(a)** | Yes: the newest live release of each series, on each roc release. **Recommended**: the stable line depends on it. It is one more compiler for each sweep, not a new set. |
| (b) | Only the newest release of each package. Cheaper, but `lowest` and held ranges have no facts. |

## 7. 0.0.2: what belongs in it, and what is hard to undo

| Item | In 0.0.2? | Hard to undo? |
| --- | --- | --- |
| Facts on the release line, no inference between lines (Q648, Q650 D5) | Yes, already decided | The compiler ids and leaves: yes, permanent (slice 267) |
| R-DI3 as it is (skip the flag in `direct`, ingest, publish, reconcile) | Yes, **unchanged** | No. Skipping at ingest writes nothing, so listing can start later. Listing first cannot be taken back (a leaf, R-PU19). **Skipping is the choice that keeps all options open.** |
| Package leaf = (group, version, hash, time), no flag | Unchanged | Yes: permanent, and right. A mutable flag must not be in a leaf. |
| Suffix in the group (R-DI5) | Unchanged | Yes: it is roc's identity rule, and one such leaf exists |
| A row with an unknown or known `withdrawn` is never a candidate (`ClosureIndex`, R-AP49) | **Keep, with a test on the release binary** | Yes: it is the only lever that stops a 0.0.2 client from selecting a kind of row that it does not know. Question 3 (b) depends on it. |
| Audit of `prereleased` = warning, unknown text = fail | Keep | Partly: 0.0.2 clients live on. A later normal use of prereleases with `withdrawn` makes one warning for each in old clients. |
| The message for a hidden prerelease (section 5, rows 2 and 3) | Optional, small | No |
| The name `stable` (R-CH3) reserved | Keep | No |
| Any new key in `talon.toml` about lines of packages | **No** | Old clients only warn about an unknown key and then resolve without it. A key that hides releases would be silently ignored by 0.0.2. |
| A text in README or `--help` that says "a prerelease is for nightlies" | **No** | Hard: maintainers follow it, and releases get flags that cannot be read another way later |
| `published_at` as the age of a release | Unchanged | No: the leaf time is in the log, so question 4 can be answered later for old releases too |

## 8. Shepherding (draft; nothing was posted, opened or sent)

### 8.1 Convention text

> **Releases of Roc packages and compiler lines**
>
> 1. One release serves both lines (Roc releases and nightlies) as long as it passes `roc check` and your tests on both. You need no second release and no mark.
> 2. Tag `X.Y.Z` for a release. Tag `X.Y.Z-rc1` **and** set GitHub's "pre-release" for a candidate. Never one without the other. A candidate becomes final as a new tag and a new bundle, not by a change of the flag. A change of a tag suffix gives roc a different package.
> 3. "Pre-release" means "not recommended for general use". Do not use it for "needs a nightly". A release that needs a nightly is a normal release: raise the minor (major from 1.0) version, so that users of Roc 0.1 stay on the older series by their range.
> 4. Say in the notes what you tested: `Compatible with: Roc 0.1.0 and roc nightly-2026-11-30-67e986d.`
> 5. Put no `roc:` pin in the header of a released **package or platform** (apps and examples: yes). Keep `.roc-version` at the tag: the compiler you built with.
> 6. One `<hash>.tar.zst` for each tag. Turn on immutable releases. Make a draft, upload, verify, publish.
> 7. Keep one main branch and one version order. If you must fix an old series for Roc 0.1 users, branch from its tag and release a patch of that series. Publish it with "latest" off.

Rule 3 is the important one for the resolver: versions, not flags, keep two populations apart, and roc's own MVS understands versions.

### 8.2 Workflow snippet (draft)

`tln publish` needs `GITHUB_REF` = the tag (R-PUB1). The shared tools dispatch on `main` and make the release with `GITHUB_TOKEN`, which starts no `on: release` workflow. A dispatch by `GITHUB_TOKEN` is the exception, so the release job starts it on the tag. Not run.

```yaml
# .github/workflows/talon.yml
name: Talon
on:
  workflow_dispatch:          # started on the tag, see below
jobs:
  publish:
    if: startsWith(github.ref, 'refs/tags/')
    runs-on: ubuntu-24.04
    permissions: { contents: read, id-token: write }
    steps:
      - uses: actions/checkout@<full sha>
      - run: curl -fsSL https://github.com/roc-talon/talon/releases/download/v<version>/install.sh | sh -s -- --yes --version <version>
      - id: rel
        env: { GH_TOKEN: "${{ github.token }}" }
        run: echo "pre=$(gh release view "$GITHUB_REF_NAME" --json isPrerelease -q .isPrerelease)" >> "$GITHUB_OUTPUT"
      - if: steps.rel.outputs.pre == 'false'      # a candidate is not published (R-PUB2: exit 2)
        env: { GH_TOKEN: "${{ github.token }}" }
        run: |
          gh release download "$GITHUB_REF_NAME" --pattern '*.tar.zst' --dir dist
          tln probe --range dist/*.tar.zst        # facts; both lines when Talon has both
          tln publish
```

```yaml
# the last step of the release job (permissions: actions: write)
- run: gh workflow run talon.yml --ref "$TAG"
  env: { GH_TOKEN: "${{ github.token }}" }
```

Test matrix for a package: `roc: [ "0.1.0", "<newest nightly>" ]`. The release line is required, the nightly leg reports only, or the reverse for a package that follows nightlies.

### 8.3 What Talon could generate or check

| Where | Draft | When |
| --- | --- | --- |
| `tln init package` | The CI matrix of two compilers; the header pin as today (R-IN4) and a comment that a released bundle should not have it. (R-IN4 writes the pin in the `main.roc` of a package: it conflicts with rule 5. A design question for later.) | Later |
| `tln publish` | Warn: suffix without flag (path 3.0.0-rc1) or flag without suffix; a pin in the header of a package; facts for one line only. Never stop: R-PU39's reason applies (the asset is already public). | Later |
| `tln publish` on a candidate | Exit 2 as today. Perhaps exit 0 with a note, so that one workflow works for candidates and finals. | A small question |
| `tln probe --range` | Two ranges, one for each line (Q648) | With the release-line slices |
| Registry web page or badge | "0.1.0: pass, nightly 11-30: pass" from the matrix: the thing niclas-ahden's daily job writes by hand | Later; the best offer to maintainers |

### 8.4 Outreach plan (contact nobody before the user says so)

| # | Whom | Why, and what to ask | When |
| --- | --- | --- | --- |
| 1 | niclas-ahden (roc-workflows) | Already does rule 1 and 4 for both lines. Ask: would a matrix from the Talon bot replace the daily edit of notes? Would he add a `tln publish` step? | After 0.0.2 |
| 2 | Anton-4 (roc-lang/release-package, setup-roc, basic-webserver, unicode) | Show the convention and ask for a correction. Ask if `roc` will get a compiler range for packages (he wrote in 2025-01 that it was agreed). | After 1 |
| 3 | lukewilliamboswell (roc-automation, 29 repositories) | His nightly job tests finals on nightlies only. Ask for a second leg on the Roc release. Also: `<word>-<hash>.tar.zst` and several bundles in one release are not found by Talon (E7: roc-graph-layout and roc-ray; not yet known for roc-signals and roc-blueprint). This matters more to his users than the line. | After 2 |
| 4 | Zulip #ideas, one topic | The convention text, after 1 to 3 agree with it | Then |
| 5 | jaredramirez | roc-redis has only candidates: tell him that package managers skip it | With 4 |
| 6 | Others by the registry list | Only a page in the docs | Later |

## 9. Not verified

- The flip of the flag on real GitHub: events, `published_at`. Not tested (it needs a repository and a webhook).
- The wire path of a withdrawn row in a 0.0.2 binary (only the source was read: `ClosureIndex.roc`, `AuditCheck.roc`).
- `tln update` from an `-rc1` group to the plain group, and two url ids in one closure: from the rules, not run.
- `roc bundle` with a `talon.toml` in it, and whether roc warns about a pin in a dependency header.
- The workflow snippet. The OIDC `ref` claim of a dispatch on a tag is as Registry R-TP3 says, not run.
- Cost of question 7 in bot minutes.
- Only a part of `YankCheck`, `PublishRoutes`, `WebhookRoutes` was read; the rules above come from `lib/` and the design.
