# How Roc packages and platforms mark their releases: evidence

Date of research: 2026-12-02. Raw data: `.tmp/package-channels/`. Scripts: this directory. Other facts about 0.1.0: `research/roc-0.1.0/`.
**Observed** = read from a page, a file, git, or a program run. **Inferred** = my reading.

## 1. Short result

| Question | Answer (observed, if not marked) |
| --- | --- |
| How many repositories use the prerelease flag? | 26 of 79. 103 of 820 releases. |
| For what, since 2026-06-15 (when the new-compiler packages started)? | 81 flags in 18 repositories: 75 release candidates (tag `-rcN`), 5 other, 1 build input. **0 for "built for a nightly".** |
| Is a nightly build marked a prerelease? | No. 255 of 438 final releases since 2026-06-15 name a nightly in their notes, and none of them has the flag. |
| Does the split conflict with an existing use? | Yes. The flag means "release candidate" for the two owners of the shared release tools and for the tools themselves (section 4). |
| Evidence for the split? | Weak: 1 release (`basic-cli` `alpha-0`, 2026-01-07, "WIP basic-cli migration to new Zig compiler"). |
| What do maintainers do for 0.1.0? | One release for both lines. Four tested statements in release notes, one shared workflow that tests both lines each day (section 5). No release branch for a line. No public plan for a split was found. |
| Does a nightly/stable split of packages exist today in fact? | No. The newest indexed release of 50 repositories: 42 check on 0.1.0, and the same 42 check on `nightly-2026-11-30-67e986d`. The same 8 fail on both (section 6). |
| What does Talon hide because of R-DI3 alone? | 57 releases in 13 repositories (44 of them in repositories that the registry indexes). All 57 have a suffix in the tag. 38 have a later final of the same `X.Y.Z`. One repository (`jaredramirez/roc-redis`) has no other release. |

## 2. Method and coverage

| Set | Count | Source |
| --- | --- | --- |
| Repositories with an indexed release in the registry | 50 (295 releases, 266 artifacts) | `GET https://registry.roc-talon.org/v1/releases?after=` (`page_registry.py`) |
| Repositories read | 105: the 50, each link of the roc-awesome list (`lukewilliamboswell/roc-awesome`), the active repositories of `roc-lang` and `lukewilliamboswell`, `niclas-ahden/joy-cli-platform` | Public release pages, tag, badges, time, notes, asset names (`html_releases.py`) |
| Counted | **79 repositories, 820 releases.** Not counted: `roc-lang/roc`, `roc-lang/nightlies`, `Karakatiza666/roc-reify-nightlies` (compilers), `lukewilliamboswell/roc-fuzz` (the old name of `roc-star`, the same list), repositories with no release | `analyse.py`, `notes.py` |
| API release lists (full JSON) | 19 repositories: 12 of the 13 with a hidden bundle (not the author's own cli), and unicode, path, roc-ray, joy, roc-pg, roc-time, basic-ssg | `gh.py`, cached with ETag. The flag counts agree with the pages. |
| Workflows and branches | 17 repositories | Blobless git clones (`clone.sh`) |
| Chat | 49 topics of the public Zulip export | `https://github.com/roc-lang/zulip-export` (`topic.py`) |

The GitHub API limit (60 requests an hour, shared) had 15 left when I started, so most data comes from release pages. After the reset I read 17 more lists. 11 of the 79 repositories are the Talon author's own: they are not independent evidence. 24 belong to niclas-ahden and 29 to lukewilliamboswell, so 2 persons decide for 53 of 79.

| Owner | Repositories with releases | That use the flag | `-rc` flags |
| --- | --- | --- | --- |
| lukewilliamboswell | 29 | 17 | 62 |
| niclas-ahden | 24 | 0 | 0 |
| Karakatiza666 (Talon author) | 11 | 1 (`0.0.2-pre1`) | 0 |
| roc-lang | 7 | 5 | 8 |
| jaredramirez | 2 | 2 | 6 |
| hasnep, imclerran, kili-ilo, obust, thebrandonlucas | 6 | 1 (2022 only) | 0 |

`Anton-4` has no Roc package of his own with activity since 2026-05 (API repository list): his release work is in `roc-lang/*`.

## 3. What the flag meant (all 103)

| Meaning | Count | Examples |
| --- | --- | --- |
| Release candidate: the tag has `-rcN` | 76 | [basic-cli 0.26.0-rc1](https://github.com/roc-lang/basic-cli/releases/tag/0.26.0-rc1) "Release candidate ... for testing the MSVC host" (2026-10-12); [basic-webserver 0.14.0-rc1](https://github.com/roc-lang/basic-webserver/releases/tag/0.14.0-rc1) (2026-07-24); [roc-parser 8.0.0-rc.1](https://github.com/lukewilliamboswell/roc-parser/releases/tag/8.0.0-rc.1) (2026-11-29) |
| Plain `X.Y` or `X.Y.Z` tag, flag set, 2022 to 2025-08 (old compiler, no `.tar.zst` bundle) | 14 | `basic-cli` 0.6.0 to 0.6.2, `basic-webserver` 0.2.0, `basic-ssg` 0.0.1 to 0.8.0, `roc-ray` 0.5.0, `roc-random` 0.1 |
| of which a stated reason is known | 3 | Anton, Zulip #404824678, 2023-11-29: "I still have to type up the release notes for 0.6, which is why it's still marked as pre-release. But it's fine to update the tutorial to 0.6.2" |
| Test or "do not use" | 6 | `path` `spike-basic-cli` "DO NOT USE"; `weaver` `test-01` |
| Development builds | 3 | `roc-blueprint` `0.0.3-blueprint`, `0.0.3-blueprint-nix`; `roc-cloudflare-workers-cli` `0.0.2-pre1` |
| Build inputs, not a package | 3 | `basic-cli` `linker-inputs-548c70b9...` (2026-11-11); `roc-bootstrap` `llvm-21.1.8-scaling-1/2` |
| **For another compiler** | **1 (inferred)** | `basic-cli` `alpha-0`, 2026-01-07, title "WIP basic-cli migration to new Zig compiler". It is also "unstable", so it fits both meanings. |

Sum: 76 + 14 (the 3 with a stated reason are in the 14) + 6 + 3 + 3 + 1 = 103.

| Other property | Observed |
| --- | --- |
| A `-rc` tag with NO flag | 1 of 77: `roc-lang/path` `3.0.0-rc1` (2026-07-22). The registry indexes it as version 3.0.0 of the group `.../{v}-rc1/` (log index 170). |
| An `alpha-N` tag with no flag | 2: `roc-ray` `alpha-1`, `alpha-2` (2026-01) |
| Plain `X.Y.Z` tag with the flag since 2026-06-15 | **0** (see PROPOSAL (d): this slot is free) |
| The reason is an old compiler | 0 found |
| Rolling tags (`latest`, `nightly`) on a package | 0 found |
| Branches for nightlies of a package | None that releases. Bots make pin-update branches (`update-roc-nightly`, `automation/roc-nightly`) that merge to main. |
| Immutable releases (API `immutable`) | 204 of 315 releases since 2026-06-15 in the 19 API lists |
| Drafts | Not visible without a login. Both shared tools and joy make a draft first and then publish. |
| `roc:` pin in the released header | 13 of 266 artifacts, **1 of the 50 newest** (`obust/terrocotta` 0.3.0). Each is an exact nightly. |
| `.roc-version` at the tag | 67 of 295 releases, 7 of the 50 newest. Each is a nightly. |
| Flag changed after publish | None proved. `basic-cli` 0.6.0, 0.6.1, 0.6.2 were edited 4 to 10 days after publish (2023-11-29) and have the flag today. Of the prereleases since 2026-06-15 in the 19 API lists (`updated_at` more than 5 minutes after `published_at`), only 6 have one, all inside one day. A page or the API does not show the old value, so a flip cannot be excluded. Not one release with a `-rc` tag became a final by a flip: each final has its own tag. |
| Published packages that pin a prerelease-looking URL in their header | 11 indexed releases: `roc-pdf` 0.1.0 to 0.7.0 (8) pin `roc-deflate` `0.4.0-rc4`; `roc-signals` 0.6.0 and 0.7.0 pin `roc-parser` `6.0.0-rc.3`, `-rc.5`; `weaver` 0.6.0 pins `path` `3.0.0-rc1`. So a final release can depend on a prerelease today. |

## 4. The shared tools decide the meaning (evidence against the split)

| Tool | Rule | Source |
| --- | --- | --- |
| `lukewilliamboswell/roc-automation` `actions/publish-release` | `prerelease`: "must agree with whether `version` has a prerelease suffix". A run that disagrees is refused before it publishes, and a test checks the refusal. | [docs/actions.adoc](https://github.com/lukewilliamboswell/roc-automation/blob/main/docs/actions.adoc), `.github/workflows/release-tools.yml` (the refusal test, line 286) |
| the same, manual | "A release candidate, such as `0.12.0-rc1`, is a prerelease published for users to test before the maintainers commit to the release." "Everything that speaks of 'the latest release' means the latest release that is not a prerelease." The final is a new artifact under a new tag. | [docs/workflows.adoc](https://github.com/lukewilliamboswell/roc-automation/blob/main/docs/workflows.adoc), "Release candidates" |
| the same, nightly job | It tests the newest **final** release on the newest **nightly** each day, and "excludes drafts, prereleases". | [docs/nightly-compatibility.adoc](https://github.com/lukewilliamboswell/roc-automation/blob/main/docs/nightly-compatibility.adoc) |
| `roc-lang/release-package` | Flag = the version has a suffix. "The prerelease suffix is the only RC-specific input; do not add a separate workflow flag". `roc bump` compares with GitHub's latest final. | [README](https://github.com/roc-lang/release-package#release-candidates), `scripts/release/release.py:537` |
| `roc-lang/roc` | The compiler itself uses the flag for release candidates (`0.1.0_RC1`, `0.1.0-RC2`), not for nightlies. Nightlies in `roc-lang/nightlies` do not have the flag. | `research/roc-0.1.0/RELEASE.md` 1, 8 |
| `roc-lang/basic-webserver` `update_roc_release.yml` | Reads the compiler flag as RC: "ignoring prereleases once there is a stable one". | [workflow](https://github.com/roc-lang/basic-webserver/blob/main/.github/workflows/update_roc_release.yml) |
| `niclas-ahden/joy` `versions.json` | Lists finals and candidates. "./joy upgrade only moves to a candidate that is named." | `.github/scripts/versions.roc` |
| `niclas-ahden/roc-workflows` | No use of the flag. "Release candidates don't count" for the Roc release. | `resolve-versions.yml` |

So, if a maintainer marks a nightly-line release with the flag today: (1) one shared tool refuses to publish it with a plain version, the other never sets the flag on a plain version; (2) the daily nightly test of roc-automation stops testing exactly that release; (3) `releases/latest` (README links, docs redirects, `versions.json` of joy, `roc bump` baselines) skips it.

## 5. What maintainers say and do about compiler versions

| Practice | Who | Evidence |
| --- | --- | --- |
| "Use Roc nightly X or later" in the notes | basic-cli | [0.28.1](https://github.com/roc-lang/basic-cli/releases/tag/0.28.1), 2026-11-13 |
| "Built and tested with Roc nightly X" | roc-automation users | 255 of 438 finals since 2026-06-15 name a nightly; 62 of 79 prereleases do too. A nightly name does not separate the two. The newest final of 50 of 73 repositories names a nightly (`notes.py`). |
| "Compatible with: ..." line that a daily job moves forward in the published notes | niclas-ahden: 22 of 24 newest releases | [roc-pg 0.5.4](https://github.com/niclas-ahden/roc-pg/releases/tag/0.5.4) (published 2026-11-21) now says "Compatible with: Roc 0.1.0 and roc nightly-2026-11-30-67e986d. We test the latest roc-pg release against the latest Roc release and the latest Roc nightly". |
| The same for both lines, in shared workflows, since 0.1.0 | niclas-ahden/roc-workflows commit `09a18da`, 2026-12-01: "Test and name Roc releases, and write badges.json"; README: "a daily run that tests the latest published bundle against the newest Roc release and nightly" | [roc-workflows](https://github.com/niclas-ahden/roc-workflows) |
| A minimum: "Needs Roc 0.1.0-rc1 or a recent nightly." Machine-read as `roc_minimum` in `versions.json` | joy | [0.35.0](https://github.com/niclas-ahden/joy/releases/tag/0.35.0), 2026-11-24 |
| "The release examples also passed with Roc 0.1.0 on each supported target" (built with a nightly) | roc-star | [0.9.0](https://github.com/lukewilliamboswell/roc-star/releases/tag/0.9.0), 2026-12-01, a final release |
| "Also verified on Apple silicon macOS with Roc 0.1.0" (built with a nightly) | roc-signals | [0.8.0](https://github.com/lukewilliamboswell/roc-signals/releases/tag/0.8.0), 2026-11-30, a final release |
| Repository pin moved from nightly to the release | basic-webserver main `0.1.0-RC2` (2026-11-28), branch `update-roc-release` `0.1.0` (2026-11-30); unicode main `0.1.0_RC1` (2026-11-27), nightlies are only tested and a PR opens on failure | git. Not basic-cli: its CI pins `nightly-2026-11-13-03dce41` on 2026-12-01. |
| Repository pin on nightlies | All read lukewilliamboswell repositories | git |
| `roc-stable` means "the tooling compiler", and it is a nightly today | roc-automation users | Notes of roc-signals 0.8.0: "Release tooling ran on ... nightly-2026-11-27-f79ae91 (roc-stable)" |

Public discussion that bears on a plan:

| Date | Who, where | Text |
| --- | --- | --- |
| 2026-11-30 | Luke Boswell, Zulip #644657285 ("draft 0.1.0 announcement post") | "This will provide a lot more stability across the ecosystem as everyone can sync up on the same version. Roc will follow SEMVER ... Using nightlies can be challenging because everyone is tracking a different version" |
| 2026-11-25 | Richard Feldman, #643709882 | 0.1.1 is planned "hopefully within a couple of weeks" |
| 2026-09-11 | Luke Boswell, #623315971 and a gist | `setup-roc` proposal `stable-and-nightly`: two compilers side by side. It is about tooling against package work, not about package releases. Richard and Anton agree. |
| 2025-01-29 | Anthony Bullard, #496520967, and Anton, #496521420 | Wish: platform versions "harmonized with the compiler version". Answer: "we already agreed on the feature of putting the version in the main roc file of a platform or app" (an explicit marker, (c)). |
| 2024-10-24 | Luke Boswell, #478608428 | "Roc maintains a recommended nightly version, updated when 'supported' packages and platforms are working" (evidence decides, (b)) |

I found no text in the 49 topics, the manuals, the workflows or the notes that proposes the prerelease flag for nightly-line package releases.

### After 0.1.0 was published (2026-11-30T02:25:48Z)

| Repository | Tag | Flag | Says about compilers |
| --- | --- | --- | --- |
| Karakatiza666/roc-jwt | 0.0.2 (11-30) | no | nothing |
| lukewilliamboswell/roc-signals | 0.8.0 (11-30) | no | nightly 11-27, also verified with 0.1.0 |
| lukewilliamboswell/roc-pdf-bindings | v0.1.0 (11-30) | no | JavaScript and Python bindings, not a Roc package |
| lukewilliamboswell/roc-star | 0.9.0 (12-01) | no | nightly 11-30, also passed with 0.1.0 |

Three Roc releases in two days: too few for a trend. No release of the surveyed set has a tag, a flag or a branch for a compiler line. (roc-pdf 0.7.0 came 39 minutes before 0.1.0.)

## 6. A measurement: do the two lines differ for packages today?

`check_010.py`, capped scope (16 GB, no swap, 600 s; it ended with no cap hit): `roc check main.roc` of the newest indexed release of each of the 50 repositories, linux x64, with release 0.1.0 and `nightly-2026-11-30-67e986d`. A run with 0 errors and only warnings counts as pass. It is the unit probe (ladder step 1) only: no link, no run.

| | 0.1.0 pass | 0.1.0 fail |
| --- | --- | --- |
| nightly 11-30 pass | **42** | 0 |
| nightly 11-30 fail or crash | 0 | **8** |

The 8: hasnep/roc-ascii v0.5.0, imclerran/roc-isodate v0.10.0, roc-blueprint 0.4.1, roc-graph-layout 0.2.0, roc-ray types-0.9.0, joy 0.34.0, obust/terrocotta 0.3.0 (the nightly crashes, exit 139), thebrandonlucas/kai v0.0.13. None has the flag. The registry bot has the same numbers for `nightly-2026-11-27` (42 pass, 7 fail, 1 crash, `facts.py`). It has runs for 50 of 50, and none for a release compiler.

So the stable-line user is not left with nothing. Inferred: the lines will diverge later (main is 442 commits ahead of 0.1.0), so this table is a snapshot of day 2.

## 7. What Talon hides

| Set | Releases | Repositories |
| --- | --- | --- |
| Flag set (all 79 repositories) | 103 | 26 |
| with at least 1 `<hash>.tar.zst` asset | 78 | 16 |
| **with exactly 1, and a version in the tag: hidden by R-DI3 alone** | **57** | **13** |
| of these, in repositories that the registry indexes | 44 | 8 (blueprint 12, parser 10, pdf 7, basic-cli 6, signals 5, star 3, basic-webserver 1 in this set; docx, font, gui, redis, uuid and the author's cli are not indexed) |
| of these, with a plain `X.Y.Z` tag | 0 | 0 |
| Repositories whose newest bundle release is a prerelease | 2 | roc-parser (8.0.0-rc.1 over 7.0.0), roc-redis (rc only) |

The sum of the row "of these, in repositories that the registry indexes" is 44 = 12 + 10 + 7 + 6 + 5 + 3 + 1. (8 names are listed as 7: roc-star is indexed under its old name roc-fuzz.)

A side finding, larger than R-DI3 and not part of this task: the newest **final** release of 6 indexed repositories is not in the index on 2026-12-02 (`not_indexed.py`): joy 0.35.0 (2 bundles, R-DI4), roc-graph-layout 0.4.0 and roc-ray 0.13.1 (bundles are named `<word>-<hash>.tar.zst`, so 0 match R-DI4), and roc-signals 0.8.0, roc-blueprint 0.14.1 and roc-fuzz/roc-star 0.9.0 (exactly 1 match, so R-DI4 passes). For roc-blueprint the registry says `stale: true`, last checked 2026-11-19: its reconcile does not succeed (the cause was not found). The other 49 were checked on 2026-12-01. The operator should look at this.

## 8. GitHub facts about the flag

| Fact | Source |
| --- | --- |
| An **immutable** release locks only tag and assets: "You can still edit the title and release notes of a published immutable release, and change whether it is marked as a pre-release or as the latest release." | [GitHub docs, Immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases) |
| Anyone with write access can change it. | GitHub docs, "Managing releases in a repository" |
| The release attestation (in-toto `release/v0.2`) does **not** have the flag: its predicate has ids, the purl, the repository and the tag. | Decoded from `.tmp/roc-0.1.0/api/att_roc.json` |
| A release that a workflow makes with `GITHUB_TOKEN` starts no other workflow, except by `workflow_dispatch` and `repository_dispatch` | GitHub docs, "Triggering a workflow" (known, not read again) |
| `releases/latest` skips drafts and prereleases | GitHub REST docs |

## 9. roc itself

Observed in the roc source (main `057435faaf`, 2026-12-01): no use of the GitHub API, of `releases/latest` or of the flag. The only file in `src` that has the word is `src/base/roc_version.zig`. `src/base/url.zig` reads only the `X.Y.Z` run and says that the version can be "embedded in a segment like `v1.9.0-rc2`". So for roc, `1.2.0-rc1` is version 1.2.0 of another url id, and a flag does not exist. A `roc:` pin is exact: a mismatch is a warning and `roc check` exit 2 (`research/roc-0.1.0/RELEASE.md` 4).

## 10. Other ecosystems (only what bears on the decision)

| System | Channel mark | Where | What it teaches |
| --- | --- | --- | --- |
| Cargo | Semver pre-release id. "Version requirements exclude pre-release versions ... unless specifically asked for." ([ref](https://doc.rust-lang.org/cargo/reference/specifying-dependencies.html)) | In the version, immutable | The pre-release is about the package, not the compiler |
| Rust nightly | A crate that needs nightly is a normal release. `rust-version` is a **minimum** written by the author, and `-nightly` identifiers of the compiler are ignored in the check ([ref](https://doc.rust-lang.org/cargo/reference/rust-version.html)). | In the manifest, immutable | Two compiler lines, one package line. The author marks a floor. |
| npm | dist-tags: "Typically, projects only use the `latest` tag for stable release versions". "Other than `latest`, no tag has any special significance to npm itself." ([docs](https://docs.npmjs.com/cli/commands/npm-dist-tag)) | Mutable, outside the version | A mutable label can serve a channel only because the lockfile pins bytes, and only one label is automatic |
| PyPI | Pre-releases are excluded, "unless ... the only available version that satisfies the version specifier is a pre-release" ([spec](https://packaging.python.org/en/latest/specifications/version-specifiers/#handling-of-pre-releases)); the interpreter range is a separate field (`Requires-Python`). | In the version and the metadata | Two meanings, two fields. The "only a prerelease" rule exists. |
| Zig | `minimum_zig_version` in `build.zig.zon`. Not read again. | In the package | As Rust |
| Elm | `elm-version` range in `elm.json` of the package. Not read again. | In the package, immutable | The compiler range is data of the package |

No system that I know uses a mutable "pre-release" flag of the host for the compiler line (inferred; I did not search more than these).

## 11. Not verified

- **A flip of the flag on GitHub**: which events come, and that `published_at` stays. The live test (`research/github-release-events/README.md`) has not been run. The schemas and the GitHub docs give the events.
- Flag history: GitHub has no public history. I did not read the events API or GH Archive.
- Full JSON lists of the 60 other repositories: draft state, `updated_at`, `immutable`.
- GitHub issues, pull requests and discussions: not searched. Discord and the rest of Zulip (about 4,700 topics): not searched, only 49 topics by name.
- Packages on hosts other than github.com (for example GitLab `roc-net`), and repositories that are in no list.
- `roc-automation` open branches after 2026-12-01 and private repositories.
- The unit probe of section 6 covers linux x64 only, and no package function is run.
- A `roc:` pin in a dependency header: if roc warns for it when an app uses the package was not run.
