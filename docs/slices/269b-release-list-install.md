# 269b The release list, the named compiler, install and consent (Roc releases, part 2 of 4)

Phase: P2. Status: scope, 2026-12-02. No tests, no code. Needs: 269a2, 269a4, 269a5. Labels NOW, DESIGN, RQn, ID and the questions: `269a-release-lines-and-ids.md` (top and section 8).
Decisions: Q647, Q650 (D7, D8, D9).

## 1. Rules

R-CV1, R-CV2, R-CV3, R-CV4, R-CV6, R-DI2, R-DI3, R-DL2, R-NI6, R-PX4, R-NS2, R-NS4, R-C15, R-LV1, R-SE11, R-AP19, R-RG9, Q489; Q647, Q649 (a release is automatic only when listed), Q650.

Facts used (RELEASE.md): X1 repo `roc-lang/roc`; X2 the tag is the id, no `v`; X3 the `roc version` form is the one that Talon reads; X4 `roc-<target>-<tag>.tar.gz` or `.zip`, the 5 known targets, no `windows_arm64`; X5 the layout works with `--strip-components=1`; X6 each asset has a digest; X7 use `published_at`, not `created_at` (7 days apart).

## 2. Parts and behaviours

| Part | # | Behaviour | Rule | Finding | Start | Size |
| --- | --- | --- | --- | --- | --- | --- |
| 269b1 | B1 | Pure reader of a `roc-lang/roc` release: the tag is `X.Y.Z`; the asset name is EQUAL to `roc-<target>-<tag>.tar.gz` (`.zip` on Windows). `roc-source-*` and `*.wasm.zst` never match. No digest: exit 16 (R-CV4). No asset for the host: not a candidate. Drafts, prereleases and other tags (the old Rust tags, RC1) are skipped, and never a bad page | R-CV2, R-DI3, D-ASSET | F1, F30 | NOW (D-ASSET is the same text; accept it with the registry draft) | M |
| 269b1 | B2 | The order of a list: each line by its own order (269a2). The list function keeps the line of a row. `@latest` and `domain` of one line never see the other | Q648 | F8 | NOW | S |
| 269b1 | B3 | `Toolchain.domain` and `latest` with the switch off: the releases of the list, not empty | R-NS2, R-NS3 | F7 | NOW (RQ5 can only confirm) | S |
| 269b1 | B4 | Fetch of the GitHub release list, with its own cache page and etag; a failure of one list does not lose the other. Read only where a release can be used (D7 c). When it cannot be read there: go on, with a note (D7 a) | R-DI2, Q650 D7 | F1, F30 | RQ14 (`direct`: who needs it). With a registry no automatic choice reads it (Q647) | M |
| 269b1 | B5 | `--snapshot log:N`: a release with no leaf is not in the domain. A named, not listed compiler with `log:N`: exit 10, text names the snapshot | Q650 D8, R-AP19 | | NOW (pure) | S |
| 269b2 | B6 | Named and listed: the registry row only. Hash or log fails: exit 16. Never GitHub | Q647, R-LV1 | F16 | NOW for a nightly; ID for a release | S |
| 269b2 | B7 | Named and NOT listed: GitHub, repo by the line, after the normal consent. Digest checked, first-seen row with `source` `github-digest`, `.talon.json` too, and the note always, on stderr, in each output form | Q647, R-CV3, R-CV6, R-DL2, D9 | F1, F16 | RQ8, RQ9, RQ10 | M |
| 269b2 | B8 | The list could not be read: not B7. The command stops or uses the kept row, never a silent unlogged download | Q647 | | RQ10 | S |
| 269b2 | B9 | Source per compiler: `via` of a list becomes `via` of a row, so one run can have a logged nightly and a direct release. Note, first-seen source, log check and URL use it | R-CV3, R-CV6 | 5.1 of the audit | NOW (refactor with no visible change) | M |
| 269b3 | B10 | The gates "not a nightly: refuse" go: `Proxy.want`, `Consent.required_want`, `NightlyFlow` `:108`, `RocUse` `:490`, `ToolInstall` `:213-221`. A prerelease id passes too. `git-*`, `link-*`, `copy-*` and user ids stay refused | R-PX4, R-DL2 | F2 | NOW (with a fake list; B7 gives the bytes) | M |
| 269b3 | B11 | Install: URL of `roc-lang/roc`, layout, `roc version` check equals the id, `typed`, `published_at`. `roc install`, `roc default`, `roc use`, `x`, `tool install`, the proxy (auto install), `install --frozen` | R-CV1, X3, X5 | F1, F2 | B7 | M |
| 269b3 | B12 | The compat dir of a release: `learn_compat`, GC, `cache list` | R-GC | F26 | RQ17 | S |

Consent text (proposed, TW24): as today with the size, and one line after it. Note (D9, always printed, stderr):
`note: 0.1.0 is not in the registry log: it comes from https://github.com/roc-lang/roc/releases/tag/0.1.0 and only its GitHub digest is checked.`
For a nightly the same line with `roc-lang/nightlies`. `--json`: `data.compiler.source` is `registry` or `github`, `data.compiler.in_log` is a boolean.

Cost: with a registry, one named compiler that is not listed costs 1 request to api.github.com (60 an hour with no token). A listed compiler costs none. Automatic choices cost none.

## 3. Tests (red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `NightliesTest`, new `ReleasesTest`: the real answer of `roc-lang/roc` 0.1.0 as fixture (10 assets), RC1, RC2, a Rust tag, no digest, a double name, the other repo prefix, `windows_arm64`, `roc-source-0.1.0.tar.gz` for target `source` | R-CV2, R-DI3 |
| L0 | `ToolchainTest`: `domain`, `latest` with the switch off; `log:N` | R-NS2, D8 |
| L0 | `ConsentTest`, `ProxyTest`, `ToolTest`, `ToolCompilerTest`: each gate takes `0.1.0` and `0.1.0-RC2`, refuses `git-*` | F2 |
| L2 | `roc/ri1-install-unlisted`: registry list read, no row: one GitHub request by the named id, consent, note, hash, first-seen row, `.talon.json`. Exit 0. Red now: exit 2 | Q647 |
| L2 | `roc/ri2-install-unlisted-no-consent`: not a terminal, no consent: exit 13, no download, no first-seen row | R-DL2 |
| L2 | `roc/ri3-digest-mismatch`: exit 16, nothing installed | R-CV3 |
| L2 | `roc/ri4-first-seen-other`: exit 16 (R-CV6) | RQ12 (a) |
| L2 | `registry/ri5-listed-hash-fails`: a row is listed and the hash fails: exit 16, NO request to GitHub api | Q647 |
| L2 | `registry/ri6-list-fails`: the list gives 500, then offline, then a bad body: no GitHub request, no install (the exit by RQ10) | Q647 |
| L2 | `registry/ri7-named-nightly-unlisted`: `nightly-2026-11-30-67e986d` (live case of 2026-12-01): as ri1 with the other repo | Q647 |
| L2 | `roc/ri8-auto-never-github`: `roc install @latest`, `roc update`, `setup`, R-SO14, a range: no request to GitHub releases when a registry is set | Q647, Q649 |
| L2 | `proxy/ri9-pin-release`: header pin `0.1.0` not installed: with consent installs and runs; without: exit 13 and the fix it names works in the next step of the case | F2 |
| L2 | `consent/ri10-verify-pin`, `roc/ri11-use`: `roc use 0.1.0` pins, the header and the probe | F1, F2 |
| L2 | `tool/ri12-tool-pin-release`, `x/ri13-pin-release` | F2 |
| L2 | `roc/ri14-direct-release-list`: `TALON_REGISTRY=direct`, 2 lists, one of them fails (D7) | RQ14 |
| L2 | `roc/ri15-snapshot-log`: `--snapshot log:N` and a named, not listed release: exit 10 | D8 |
| L2 | `roc/ri16-windows-zip`, `ri17-no-asset-windows-arm64` | R-CV2 |
| L3 | `compilers/ri20-release-install` (fake server): install, run, remove, GC | F1 |
| L3 (NET=1 REAL_ROC=1, nightly CI) | `compilers/ri21-real-0.1.0`: install, `roc version`, `roc check` of basic-cli 0.28.1 | X3, X5 |

## 4. Old tests that assert the old rule

| Test | Old assertion | Why |
| --- | --- | --- |
| `ProxyTest.roc:168`, `:202`; `ConsentTest.roc:288-289`; `ToolTest.roc:306`; `ToolCompilerTest.roc:190-191` | A release is refused for a download | B10 |
| L2 `roc/us1-use` stderr line 28 (p28); `consent/dl1-resolve` u11 | Exit 13 for a release | B10 |
| `ToolchainTest.roc:148-155`, and the `domain` / `latest` rows with the switch off | Empty domain | B3 |
| `ToolchainTest.roc:412` | The list has nightlies only | B2 |
| `NightliesTest.roc:73`, `ChannelreleaseTest.roc:85` | `0.1.0` is no build. The nightlies reader stays so for the `roc-lang/nightlies` repo; the assertion moves to "not from this repo" | B1 |
| L2 `registry/so13-range-none` | A semver range has no compiler | Stays in a registry run until 269d lists rows (Q647: automatic is registry only); text changes in 269d3 |
| L3 `compilers/cl1-nightly-list` | Call count of one list | Only if B4 reads the second list there (RQ14) |
| L2 `roc/cv1-pins` run 15 (home4) | `roc install @latest` in direct mode with no default and no compiler reads only the nightlies list | B4, D4 (changed by the test agent) |

## 5. Mutation targets

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | Prefix in place of equality for the asset | `ReleasesTest` |
| M2 | A failed list read as "not listed" | ri6 |
| M3 | Listed and hash fails, then GitHub | ri5 |
| M4 | The note is printed only on a terminal | ri1 |
| M5 | `via` of the list in place of the row | ri1 (first-seen source) |
| M6 | An automatic choice reads GitHub | ri8 |
| M7 | Gate lets `git-*` pass | `ConsentTest` |
| M8 | `log:N` not applied to a direct release | ri15 |
| M9 | A bad entry of one list fails the run | `ReleasesTest`, ri14 |

Mutation check (research/slice-269b-revert/RESULT.md): 13 mutants, 12 killed. The survivor (`RocInstall.named_offer!` without the "seen once, now gone" check) has the gap test `roc/ri4b-seen-gone` (Q647 Q651-D R-CV6). The first form of M1 (`==` to `starts_with`) was equivalent (`read_asset` already compares the full name); the full prefix form is killed.

## 6. Size and start

269b1 M (350), 269b2 L (350 to 400), 269b3 M (250).

| Can start now | Waits |
| --- | --- |
| 269b1 B1, B2, B3, B5; 269b2 B9 (refactor); 269b3 B10 (pure) | B4: RQ14. B7, B8: RQ8, RQ9, RQ10. B11: B7. B6 for a release: ID. B12: RQ17 |

v0.0.1 users: no effect (269a section 7).

## 7. RQ17 measured (test agent, 2026-12-02)

Script: `research/slice-269b/rq17_measure.sh` (capped scope, `HOME` and `XDG_*` under `.tmp/slice-269b/rq17/<label>/`, the basic-cli 0.28.1 package copied from `.tmp/roc-0.1.0/`, no network). Raw output: `.tmp/slice-269b/rq17/<label>/report.txt`.

| Step | 0.1.0 (`.tmp/roc-0.1.0/x86/`) | `nightly-2026-11-30-67e986d` (`.tmp/roc-0.1.0/nl/`) |
| --- | --- | --- |
| `roc check empty.roc` (the R-GC10 learn step), exit | 1 | 1 |
| New dir in `$XDG_CACHE_HOME/roc/` | `files-v2/7a2ed8e73fea801e79143501765a4a9ffcfb2e062fb55d7b20d929920ff123c7/` | `files-v2/75db24e41efd3846d933a2c3503d8f85f488b984826945033b5d4c952328d24e/` |
| The same with `ROC_CACHE_DIR` set | `$ROC_CACHE_DIR/files-v2/7a2ed8e7.../` with `canonicalized/`, `checked/` | `$ROC_CACHE_DIR/files-v2/75db24e4.../` with `canonicalized/`, `checked/` |
| `compat-*`, `nightly-*`, `debug-*` dir | none | none |
| `roc check` and `roc build --opt=dev` of a basic-cli app | exit 0; adds only `roc/tmp/` | exit 0; adds only `roc/tmp/` |
| The hash of 0.1.0 in 2 homes (`.tmp/roc-0.1.0/home` of RELEASE.md, and this run) | equal (`7a2ed8e7...`) | |
| Files in `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CONFIG_HOME`, `TMPDIR` | none | none |

Result: a release writes the same form of build-cache dir as a current nightly: `files-v2/<64 hex>/`, one for each compiler, at the build root of R-CR1 (`Roots.build`). No compiler of today writes `compat-<id>/`. So:

| Item | Effect |
| --- | --- |
| `Toolchain.learn_compat` (R-GC10, `cli/lib/Toolchain.roc:280`) | Gives `Unknown` for 0.1.0 AND for each current nightly. `roc install` then prints `warning: the compat id of <id> is not known: roc check touched no compat dir` for each install (TRACE of the code with the measured dirs; not run through `tln`) |
| GC (R-GC2, R-GC3, `Gc.is_build_name`, `cli/lib/Gc.roc:268`) | Never removes a `files-v2/<hash>/` dir, of a release or of a nightly. `tln cache gc` and `roc remove` leave it |
| `cache list` | Does not count it as a build dir |
| B12 ("the compat dir of a release") | Not a question of the release line. The design (R-GC2, R-GC3, R-GC10, R-CR1, Roots `Compat(id)`) names only `compat-<id>/`. It does not say what Talon does with `files-v2/<hash>/` |

B12 stopped (TW17) on question RQ25 in section 8. RQ25 is now answered (Q669): the B12 tests are in the section "Disputes resolved".

## 8. Questions (test agent, 2026-12-02)

| Id | Question | Tests that wait |
| --- | --- | --- |
| RQ25 (TW17) | A real roc (0.1.0 and the nightlies of 2026-11) writes its build cache to `files-v2/<hash>/`, not to `compat-<id>/` (section 7). What do GC (R-GC2, R-GC3, R-GC10), `learn_compat` and `cache list` do with `files-v2/`? This is a question for all current compilers, not only for the release line. | B12 (answered by Q669: tests written, see "Disputes resolved") |
| RQ26 | Q651 (D) removes the R-RG9 fall back for compiler downloads. Does R-RG9 stay for a command that reads the compiler list and downloads nothing (`outdated`, the unchanged case `registry/rg9-list-then-closure`)? The tests keep it there. | none (the case is unchanged) |

Points that the tests read in one way (for the human review; change them with the tests if the reading is wrong):

| Point | Reading in the tests |
| --- | --- |
| RQ9 (a) in direct mode | A NAMED release (`roc install 0.1.0`, `roc use 0.1.0`, a header pin in the proxy) with `TALON_REGISTRY=direct` is read by its tag (`/releases/tags/<id>`), not from the list (ri9, ri11, ri16, ri17) |
| The note (Q650 D9) | It is printed before the consent prompt and before `downloading` (ri1, ri2, ri7, ri16) |
| First-seen (Q651 (D), R-CV6) | The first-seen row is read before the prompt (a changed sha256 stops before the prompt, ri4) and written after the consent (no row when the answer is no, ri2) |
| "user ids" stay refused | A git, link or copy build (`git-*`, `link-*`) keeps the old stop texts; user-channel builds are unchanged |
| `--json` | `data.compiler = {"source":"github","in_log":false}` for a named compiler that the registry does not list (ri1 run 3, TW24 proposal) |
| Release list read order (D7, RQ14) | In direct mode `roc install @latest` reads the nightlies list first, then the release list (ri14). A failed release list gives a note, never a failed run |
| Case id `ri1` | The id of the doc collides with the old case `roc/ri1-flow`. The dirs differ, so the runner is not affected. Rename `ri1-install-unlisted` if the ids must be unique |

## 9. Tests written (test agent, 2026-12-02)

Run: the L2 app was built from a copy of the tree with the HEAD form of `packages/records/Closure.roc`, because another session has an unfinished change of that file (it does not compile today: `ClosureRequest.roc:48`, `LogSnapshot.roc:60`). The l0 drivers were run on the same copy. `roc fmt --check` passes on each changed unit file.

### L0

| Test | Rule ids | Red now because |
| --- | --- | --- |
| `tests/unit/ReleasesTest.roc:79` B1 real list per host | R-CV2 R-DI3 D-ASSET Q648 | `Nightlies.stable_releases` does not exist (compile error, only driver `l0-10.roc`) |
| `tests/unit/ReleasesTest.roc:89` RQ9 (a) by tag (0.1.0, RC2, nightly, wrong tag, 404 body, windows_arm64) | RQ9-a Q650-D3 R-CV2 | `Nightlies.tag_release` does not exist |
| `tests/unit/ReleasesTest.roc:116` synthetic rows (equality, `Several(2)`, digest, skips) | R-CV2 R-CV4 R-DI3 | `stable_releases` does not exist |
| `tests/unit/ReleasesTest.roc:174` version order over 2 pages, `BadPage(n)` | Q648 | `stable_releases` does not exist |
| `tests/unit/ReleasesTest.roc:192` `repo_of` | Q647 R-CV1 | `Nightlies.repo_of` does not exist |
| `tests/unit/ReleasesTest.roc:216` the note text | Q650-D9 | `Nightlies.not_in_log` does not exist |
| `tests/unit/ReleasesTest.roc:236` `named_source` table | Q647 Q651-D RQ10-N3 Q650-D8 | `Nightlies.named_source` does not exist |
| `tests/unit/ToolchainTest.roc:129` switch off: domain and latest are the releases | R-NS2 R-NS3 Q648 Q649 | today the domain is empty |
| `tests/unit/ToolchainTest.roc:170` `Nightlies.order` with both lines | Q648 | today a release has the key of its date |
| `tests/unit/ConsentTest.roc:242` (rows `:290` to `:307`) | Q647 Q650-D3 R-DL2 R-PX4 | a release is refused today |
| `tests/unit/ProxyTest.roc:181` (rows `:203` to `:217`) | Q647 Q650-D3 R-PX4 R-DL8 R-DL10 | a release is refused today |
| `tests/unit/ToolTest.roc:286` (row `:307`) | Q647 Q650-D3 R-DL2 | a release pin gives the old text |
| `tests/unit/ToolCompilerTest.roc:165` (row `:191`) | Q647 Q650-D3 R-DL2 | a release pin gives the old text |

Guards in the same blocks (green now): a text that is no full id (`0.1.0_RC1`, `0.1.0+x`, `v0.1.0`, `0.1`) stays refused; git and link builds keep the old text. A prototype body in `research/slice-269b/test-check/` (TEST CHECK ONLY) makes all 7 `ReleasesTest` expects pass, and the mutants M1 (prefix in place of equality) and M2 (`Unread` to `Github`) are killed.

### L2

| Case | Rule ids | Red now because |
| --- | --- | --- |
| `roc/ri1-install-unlisted` (3 runs, `--json` in run 3) | Q647 Q650-D9 R-CV3 | exit 2 `no compiler matches 0.1.0`, no tag request |
| `roc/ri2-install-unlisted-no-consent` | Q647 R-DL2 | exit 2 in place of exit 13 |
| `roc/ri3-digest-mismatch` | R-CV3 | exit 2 in place of exit 16 |
| `roc/ri4-first-seen-other` | R-CV6 RQ12-a | run 1: exit 2 in place of exit 16. Run 2 is a guard (green) |
| `registry/ri5-listed-hash-fails` | Q647 R-LV1 R-CV4 | GUARD, green |
| `registry/ri6-list-fails` | Q647 Q651-D RQ10-N3 R-RG9 | run 4 only: today the built-in default falls back to GitHub (exit 2), intended exit 15. Runs 1 to 3 are guards |
| `registry/ri7-named-nightly-unlisted` | Q647 Q650-D9 | exit 2, no tag request to `roc-lang/nightlies` |
| `roc/ri8-auto-never-github` | Q647 Q649 RQ21 | GUARD, green |
| `proxy/ri9-pin-release` | Q647 R-PX4 R-DL8 R-DL9 RQ9-a | runs 2 and 3: exit 13 in place of the install. Run 1 is a guard |
| `roc/ri11-use` | Q647 R-U3 RQ9-a | exit 2: today `0.1.0` is looked up in the nightlies list |
| `roc/ri14-direct-release-list` | Q650-D7 RQ14-a R-DI2 | no request to `roc-lang/roc` and no note |
| `roc/ri15-snapshot-log` | Q650-D8 R-AP19 RQ8-b | the old `no_tuple` text in place of the snapshot text |
| `roc/ri16-windows-zip` | R-CV2 D-ASSET | exit 2, no tag request, no `.zip` install |
| `roc/ri17-no-asset-windows-arm64` | R-CV2 | `no compiler matches 0.1.0` in place of `0.1.0 has no asset for windows_arm64` |

### Old tests changed (section 4)

| Test | Change |
| --- | --- |
| `ConsentTest`, `ProxyTest`, `ToolTest`, `ToolCompilerTest` | The "a release is refused" rows are replaced by the B10 rows above (no row deleted without a successor) |
| `ToolchainTest.roc:480-481` | 2 `range_pick` rows relabelled (B2, RQ1 (a)); values unchanged |
| `NightliesTest.roc:65` | Comment only: `0.1.0` stays `NotNightly` for `roc-lang/nightlies` |
| L2 `roc/us1-use` p28, `consent/dl1-resolve` u11 | `TALON_AUTO_INSTALL=no` added; the expected text is the AutoNo text of a release (red: the old text) |
| L2 `registry/rg9-toolchains-down`, `registry/rg9-upgrade-list-then-closure` | Q651 (D): exit 15 with the built-in default stop text, no GitHub fall back (red: today the fall back installs) |

### Staged files

| File | Content |
| --- | --- |
| `research/slice-269b/Signatures.roc.txt` | `stable_releases`, `tag_release`, `repo_of`, `not_in_log`, `named_source` |
| `research/slice-269b/test-check/` | TEST CHECK ONLY prototype and its runner |
| `research/slice-269b/mk_l2.py`, `exp_l2.py` | the generators of the L2 worlds and expected files |
| `research/slice-269b/rq17_measure.sh` | the RQ17 measurement (section 7) |
| `tests/fixtures/releases/` | the real GitHub answers (read only, 2026-12-02) |

### Not written

| Case | Why |
| --- | --- |
| B12 | written after Q669, see "Disputes resolved" |
| `consent/ri10-verify-pin`, `tool/ri12-tool-pin-release`, `x/ri13-pin-release` | the gate rows of L0 (`ConsentTest`, `ToolTest`, `ToolCompilerTest`) cover them; ri9 and ri11 cover the flow |
| L3 `compilers/ri20-release-install`, `compilers/ri21-real-0.1.0` | not written in this pass (L3 fake server and nightly CI). For the next pass |

## Answers of the user (2026-12-02)

| Id | Answer |
| --- | --- |
| RQ25 | roc's build cache `files-v2/` (all compilers): `tln cache list` counts its size; GC never removes it (it is roc's own cache); `learn_compat` ignores it. B12 follows this. |
| RQ26 | The R-RG9 fallback stays for commands that read the compiler list and download nothing (`outdated`, list then closure). Q651 (D) removes it only for compiler downloads. |

## Disputes (code agent 269b, 2026-12-02)

The code agent did not change these tests (TW18). Each row stops that part.

| # | Test | Problem | Proposal |
| --- | --- | --- | --- |
| D1 | `tests/commands/cases/roc/ri1-install-unlisted/expect/tree.diff:5-9`, `roc/ri3-digest-mismatch/expect/tree.diff` (compat.tsv) | The row `0.1.0` is after the 3 nightly rows. The fake db writes `compat.tsv` with `Db.file_text`, which sorts the pinned rows by tag (`cli/lib/Db.roc:221`, `:314`), so `0.1.0` is first. The generator `research/slice-269b/exp_l2.py:157` does not sort. The code writes the right row (same tag, target, sha256, source). | Sort the rows in the generator, or `UPDATE=1` the 2 files and read them. |
| D2 | `tests/commands/cases/roc/ri11-use/expect/tree.diff` | The block `toolchains/nightly-2026-10-09-258ab27/.last-use` is before the `toolchains/0.1.0/*` blocks. `tree_diff` sorts the paths with `LC_ALL=C` (TW30), so `0.1.0` comes first. Only the order differs. | `UPDATE=1` and read. |
| D3 | `tests/commands/cases/proxy/ri9-pin-release/expect/stderr:3`, `expect/calls.log` (run 2), `expect/tree.diff` | Run 2 expects (a) the compat warning on stderr and (b) no default (`R-SO15`). The proxy prints only the answer line, and `install_offer!` sets `default-roc` when none is set (R-SO24, for each install). The nightly case of the same world, `proxy/px2-install` (`expect/stderr`, `expect/tree.diff:191-194`), shows exactly this: no compat warning, and `default-roc` is written. A release is installed by the same code. | Use the px2 behaviour: no warning line, and the `config.toml` read, write and tree diff of R-SO24. Or say which rule makes a release differ from a nightly here. |
| D4 | `tests/commands/cases/roc/ri14-direct-release-list` against `roc/cv1-pins/fx/commands:10` and `:30` | ri14 expects that `roc install @latest --yes` with `TALON_REGISTRY=direct` reads the list of `roc-lang/roc` after the list of `roc-lang/nightlies`. cv1-pins runs the same command in the same mode (runs 5 and 15) and expects no request to `roc-lang/roc` (no route, a fixed calls.log). The two worlds differ in nothing that the design names (D7 (c): "where a release can be used"). Section 4 lists L3 `compilers/cl1-nightly-list` but not cv1-pins. B4 is NOT built: ri14 stays red. | Add `roc/cv1-pins` (runs 5 and 15, and each other direct `@latest` run) to section 4 and change its expected files, then the code agent builds B4. Or say where the release list is not read. |

## Disputes resolved (test agent, 2026-12-02, rulings of the coordinator)

| # | Ruling | Change |
| --- | --- | --- |
| D1 | The code is right: `Db.file_text` sorts the pinned rows by (tag, target) | `roc/ri1-install-unlisted`, `roc/ri3-digest-mismatch` `expect/tree.diff`: the `0.1.0` row is first. `research/slice-269b/exp_l2.py` `tsv` sorts the rows (byte order). The other generated cases give the same files again (checked) |
| D2 | The code is right: `tree_diff` sorts with `LC_ALL=C` | `roc/ri11-use/expect/tree.diff`: the `nightly-2026-10-09-258ab27/.last-use` block is after the `0.1.0/*` blocks |
| D3 | A release goes through the install code of a nightly. No design rule makes it differ (none found) | `proxy/ri9-pin-release` run 2 follows `proxy/px2-install`: no compat warning in the proxy, `default-roc = "0.1.0"` (R-SO24). Taken with `UPDATE=1` and read (only these 3 changes). `rules` updated |
| D4 | Q651 (E), RQ3 (a), RQ1 (a), Q650 D7 (c), RQ14 (a): `@latest` follows the line of the default or the held compiler; with none it is the release line, so the release list is read | ri14 is right (no default, no compiler). `roc/cv1-pins` run 5 is right (the default of run 1 is a nightly: no release list). `roc/cv1-pins` run 15 (home4: no default, no compiler) was wrong: it now reads `roc-lang/roc` after the nightlies list (fake: an empty list `[]`, so `pinned=10` and exit 19 do not change). Changed: `fx/commands` (comment), `fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100`, `expect/calls.log`, `rules` |

Section 4 gets one row more: `roc/cv1-pins` run 15 (D4). Other cases in direct mode with an automatic choice (`@latest`, `roc update`, `init`) that can have no default and no compiler, to check when B4 is built (a failure there only because of the release-list read follows D4): `channels/ch08-named-latest`, `channels/ch14-use-ref`, `channels/ch15-update*`, `init/it1-app` to `init/it4-nocompiler`, `roc/up1-update`, `roc/up2-exclude`, `roc/up3-project-hint`, `roc/us6-exclude-steps`, `x/x1-run`. Not changed now: `init` and `update` are the lines of 269c (RQ3, Q651 (F)).

### B12 (Q669)

| Test | Rule ids | Status |
| --- | --- | --- |
| L2 `cache/ri18-files-v2` runs 1 and 2: `cache list` shows `$HOME/.cache/roc/files-v2` as one item with the size of the whole dir (500 B), after the `compat-` dirs (by path), and the total counts it. TW24 proposal: one item for the dir, not one for each hash | Q669 RQ25 R-CM17 R-GC13 | RED: not listed today |
| L2 `cache/ri18-files-v2` runs 3 and 4: GC removes an old `compat-old` and never the old `files-v2` | Q669 R-GC2 R-GC3 | GUARD, green |
| `tests/unit/GcTest.roc` (the expect before "R-GC11, R-OUT2, R-OUT4"): `Gc.candidates` never takes `files-v2` (build root or cache root); `Gc.is_build_name("files-v2")` is false | Q669 R-GC2 R-GC3 | GUARD, green |
| `tests/unit/ToolchainTest.roc` learn_compat block: 3 rows. A new or touched `files-v2` gives `Err(Unknown)`; with a new `compat-abc` the id is `abc` | Q669 R-GC10 | GUARD, green |

Question RQ27 (TW17, not tested): `tln cache list` shows "what `cache clean --all` removes" (R-GC13, `Clean.asks`, case `cache/cv1-view`). Q669 says that the list counts `files-v2` and that GC never removes it. Does `cache clean --all` remove `files-v2` (an explicit request of the user), or does the list show an item that `clean --all` keeps? The code agent must not change `Clean.asks` for `clean --all` until this is answered; `cache/ri18-files-v2` does not run `clean`.

## Disputes, round 2 (code agent 269b, 2026-12-02)

| # | Test | Problem | Proposal |
| --- | --- | --- | --- |
| D5 | `tests/commands/cases/roc/up1-update`: runs 5 (home3) and 7 (home5) of `fx/commands` | B4 (`Nightlies.reads_releases`, the D4 ruling): `roc update` in `direct` mode with no `default-roc` and no installed compiler follows the release line, so it now reads `GET /repos/roc-lang/roc/releases?per_page=100` after the nightlies list. The case has no route for it (404), so each run prints the note `note: the release list of roc-lang/roc cannot be read (no GitHub repository roc-lang/roc (a private repository needs a token)): this run chooses from the nightlies only.` and the calls `list_dirs .../index/github/roc-lang/roc`, `programs gh`, `http_get`. The exits and the installs do not change. This is the read that D4 says is right. | Add a route `api.github.com/repos/roc-lang/roc/releases%3Fper_page=100` with `[]` (as cv1-pins run 15), then `UPDATE=1` and read: the 2 runs get only the 4 call lines, and no note. |
| D6 | L3 `tests/scenarios/compilers/ri2-refusals`, `compilers/ru1-update`, `compilers/ru2-exclude-age` | The same as D5 in L3: `roc install @latest` or `roc update` in `direct` mode with no `default-roc` and no compiler now reads the release list of `roc-lang/roc`. The fake server has no route (404), so each such run adds `GET /api/repos/roc-lang/roc/releases?per_page=100 404` to `expect/http.log` and the note to `expect/stderr` (2, 2 and 5 runs). Exits and installs do not change. | Add a `given/http` route with `[]` for that list (no note then), or take the note lines and the 404 rows into the expected files. |

## Disputes, round 2, resolved (test agent, 2026-12-02)

| # | Change |
| --- | --- |
| B4 rule | `tests/unit/ReleasesTest.roc`, last expect: the table of `Nightlies.reads_releases` (default a release or a prerelease: read; another id: no; unset and nothing installed: read; unset and a release installed: read; unset and only other ids: no). 7 rows. Mutant check: `Err(Unset) => installed.is_empty()` only is killed by the row "unset, a release installed" |
| D5 | L2 `roc/up1-update`: route `fx/http/api.github.com/repos/roc-lang/roc/releases%3Fper_page=100` = `[]`. `UPDATE=1` and read: run 5 (home3) and run 7 (home5) get the 5 call lines of the release list read (with the cache write), run 8 (home6, `--offline`, no kept list) gets `list_dirs` of its cache dir only. No note, no other change. The `UPDATE=1` run also baked 4 `list_dirs /home/...` lines (the walk above the work dir) into 11 places: removed (the runner filters them) |
| D6 | L3 `compilers/ri2-refusals`, `compilers/ru1-update`, `compilers/ru2-exclude-age`: route `given/http/api/repos/roc-lang/roc/releases%3Fper_page=100` = `[]`. `UPDATE=1` and read: `expect/http.log` gets one `GET /api/repos/roc-lang/roc/releases?per_page=100 200` line in each such run (2, 2, 5), `expect/tree.diff` gets the cached page `talon/index/github/roc-lang/roc/1.json` (`[]`). `UPDATE=1` also made a new `expect/facts.tsv` in ri2 and ru1: removed (not an output of this slice, TW21) |

Point for the review: with `--offline` and no kept release list (up1 run 8), the code prints no D7 note. The run stops with exit 15 for the nightlies list anyway, so the case does not show it.

Answer RQ27 (the user, 2026-12-02): yes. `tln cache clean --all` also removes roc's `files-v2/` (an explicit request of the user). GC still never removes it (Q669). Follow-up 269b2: a test of `clean --all` with `files-v2/` (test agent), then `Clean.asks` (code agent).

269b2 tests (test agent, 2026-12-02): RED. L0 `tests/unit/CleanTest.roc` (expect before "R-GC14: which asked paths are items"): `Clean.asks` with `all` includes `files-v2` (sorted with the build-cache dirs), never without `all`, never as a file or as `files-v2x` (R-GC13 Q669 RQ27). L2 `cache/ri19-clean-all-files-v2`: run 1 GC keeps `files-v2` (guard, green), run 2 dry run and run 4 `clean --all --yes` list and remove it (red), run 3 `clean` without `--all` keeps it (guard). Expected files are by hand from the design.
