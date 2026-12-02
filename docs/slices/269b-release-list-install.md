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
| 269b3 | B12 | The compat dir of a release: `learn_compat`, GC, `cache show` | R-GC | F26 | RQ17 | S |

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

## 6. Size and start

269b1 M (350), 269b2 L (350 to 400), 269b3 M (250).

| Can start now | Waits |
| --- | --- |
| 269b1 B1, B2, B3, B5; 269b2 B9 (refactor); 269b3 B10 (pure) | B4: RQ14. B7, B8: RQ8, RQ9, RQ10. B11: B7. B6 for a release: ID. B12: RQ17 |

v0.0.1 users: no effect (269a section 7).
