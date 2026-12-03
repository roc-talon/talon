# 269d Registry release rows, log check, default, texts, live cases (Roc releases, part 4 of 4)

Phase: P2. Status: scope, 2026-12-02. No tests, no code. Needs: 269a, 269b, 269c. Labels and questions: `269a-release-lines-and-ids.md`. Decisions: Q649 (v0.0.2 waits for the registry rows), Q647, Q650. Server side: slices 267 and 268 (`267-roc-releases-registry.md`, not in this slice). The bot: slice 270.

The client computes no registry id: it compares by the tag. It needs from the registry draft: the row form, D-LEAF, D-DONE, D-LINE. D-ID matters only for RQ16.

## 1. Rules

R-CV1, R-CV3, R-AP47, R-AP50, R-AP57, R-AP80, R-AP17, R-AP19, R-LV1, R-LV2, R-SG3, R-SE11, R-SO14, R-ST16, R-NI8, R-IN, R-SH3 (Q431), R-PUB3, R-CT2, R-OUT2, R-NS2.

## 2. Parts and behaviours

| Part | # | Behaviour | Rule | Finding | Start | Size |
| --- | --- | --- | --- | --- | --- | --- |
| 269d1 | B1 | `from_rows` takes a row whose tag is `X.Y.Z`. The line and repo follow from the tag form (no new member, D-LEAF). A row of another form is skipped, never an error | R-CV1 | F1, F28 | ID (shape); the pure function can be drafted with a fake row | S |
| 269d1 | B2 | URL: `https://github.com/roc-lang/roc/releases/download/<tag>/<asset>`, size of the row. `size` 0 is "no asset" | R-AP80 | F1 | ID | S |
| 269d1 | B3 | Log check: a release leaf has the group `roc-lang/roc:<target>`, version the tag, hash `sha256:<hex>`. A leaf of another group, or a nightly group for a release: exit 16. No leaf for a listed release: exit 16 | R-LV2, R-SG3 | F17 | ID (D-LEAF) | M |
| 269d1 | B4 | `--snapshot log:N`: a listed release is hidden by `log_index` as any row | R-AP19, D8 | | NOW (test) | S |
| 269d1 | B5 | Kept rows: a 0.0.2 that has rows of before the release reads only the new rows (R-AP47). After a downgrade and an update of `tln`, no second full read | R-AP47 | F28 | NOW (test) | S |
| 269d2 | B6 | One list function for all callers of F16: `setup` (`RocInstall.roc:281`), rank-4 fallback (`:253`), R-SO14 (`NoRank.roc:173`), `ToolCompilerFlow.roc:119`, `ToolUpdateFlow.roc:344`, `ProbeSearch.roc:72`, `Start.roc:84`, `GitInstall.roc:151`. Each takes the source of the run, and the compiler it installs is log-checked | R-CV1, R-LV1 | F16 | NOW for nightlies (it closes a gap of today: these skip the registry and the log); the releases need B1 | L |
| 269d2 | B7 | `setup` first default (R-ST16), `init` (no pin), R-SO14: the newest RELEASE that the range, the switch, `min-release-age` (2 days) and the platform allow, log-checked | Q649 | | B1, B6, RQ6 | M |
| 269d2 | B8 | `init` writes the pin `roc: "0.1.0"`; the platform version it writes resolves on it (R-SO14 case 1). An old project or a default is not changed | Q649, Q648 | | B7 | S |
| 269d2 | B9 | R-RG9 fall back (built-in registry does not answer) during B7 (today: the GitHub list). If it stays, Talon would choose an unlogged release by itself, against Q647 | R-RG9, Q647 | | RQ10, RQ21 | S |
| 269d3 | B10 | Share, hints, smoke share, probe share, publish: a release goes only when the registry of the run lists it | Q431, R-SH3 | F6, F22 | RQ16, ID | M |
| 269d1 | B11 | The yank (D-STOP (d)): the client reads the set, keeps it, skips a yanked compiler in each choice of Talon, warns on a name or a pin. Yanked is tested before "not listed", and an automatic choice with only yanked rows never goes to GitHub. An absent member: the kept set stays | D-STOP, Q647 | | RQ23, ID | M |
| 269d3 | B12 | Texts: README line 263, `Pin.roc:303`, `:235`, `ProbeShare.roc:224`, `Upgrade.roc:53`, `Help.roc:303`, `nightly range` column. The `--json` member names stay (compatible) | R-OUT2 | F21, F25 | NOW for the false sentences; the column at the review | S |
| 269d3 | B13 | L3 and nightly CI with the real 0.1.0 and the real registry; `scripts/env.sh` has `ROC_TAG` as a nightly, and the matrix does not change | TW28 | | B7 | S |

## 3. Tests (red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `NightliesTest.from_rows`: release, over-limit version (`16.0.0`), prerelease, `v0.1.0`, 2 targets, size 0 | B1, B2 |
| L0 | `LogproofTest`: leaf of each group for each line, wrong target, wrong tag | B3 |
| L0 | `PublishTest`, `SharequeueTest`, `SmokeTest`: release listed, not listed, no list | B10 |
| L0 | `SetupTest`, `InitTest`, `NoRankTest`: pick table of B7 (too young, range, switch, host, nothing) | B7 |
| L2 | `registry/rr1-install-listed-release`: row, proof, hash, install, no GitHub api request | B1 to B3 |
| L2 | `registry/rr2-leaf-missing`, `rr3-leaf-other-group`, `rr4-hash-differs`: exit 16 each, nothing installed, no GitHub request | B3, Q647 |
| L2 | `registry/rr5-rows-after-update`: kept rows of an older list, then a release row: one `GET` with the last index | B5 |
| L2 | `registry/rr20-yanked-auto` (`init`, `update`, `^0.1` skip it), `rr21-yanked-named` (warning, log check, no GitHub request), `rr22-yanked-kept-list` (kept rows, no new row, the set is new: it is used and stored), `rr23-yanked-offline`, `rr24-all-yanked` | B11 |
| L2 | `registry/rr6-snapshot`: `log:N` before and after the leaf | B4 |
| L2 | `setup/rr7-first-default-release`, `init/rr8-init-release`, `init/rr9-release-too-young`, `norank` in `roc/rr10-so14-release`: newest release, proof, default, pin | Q649, RQ6 |
| L2 | `init/rr11-project-keeps-nightly`: a project with a nightly pin: no change | Q648 |
| L2 | `tool/rr12-tool-compiler-logged`, `probe/rr13-range-logged`, `registry/rr14-rank4-logged`: the F16 callers use the source of the run | F16 |
| L2 | `publish/rr15-release-fact-listed`, `share/rr16-hint-release`: with the list of the run | B10 |
| L2 | `registry/so13-range-none` (changed): `^0.1` finds a release | B1 |
| L3 | `compilers/rr17-release-fake-registry` | B1, B3 |
| L3 (NET=1 REAL_ROC=1, nightly CI) | `init/rr18-real-init`: empty home, `tln init`, `tln add lukewilliamboswell/roc-parser`, `roc check` with the release of the live registry, log check printed. `compilers/rr19-real-0.1.0-pin` | all. Needs the deploy |

## 4. Old tests that assert the old rule

| Test | Old assertion | Why |
| --- | --- | --- |
| `LogproofTest` | One compiler group | B3 |
| `SharequeueTest.roc:149`, `SmokeTest.roc:156` | Filter 3 refuses a release always | B10 |
| L2 `registry/so13-range-none` | A semver range has no compiler | B1 |
| `NightliesTest.roc:425` and texts | `no compiler release is known` | B12 |
| `SetupTest`, L2 `setup/st8-first-default`, `init/it1-app`, `roc/so14*`, `x/*` with R-SO14 | The first default is the newest nightly | B7: only where the fixture list gets a release; with nightlies only (RQ6) they stay |
| `ClosurerequestTest.roc:67-71` | A window end `0.1.0` is missing | Stays on the client; the server places it (D-LINE) |
| `worker/tests/unit/ToolchainsTest.roc:290-291`, `packages/records/tests/IdTest.roc:42` | 422, `NotANightly` | Registry session, not here |

## 5. Mutation targets

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | The group is always `roc-lang/nightlies:` | rr1 |
| M2 | The group is not compared | rr3 |
| M3 | A missing leaf passes | rr2 |
| M4 | The URL repo of a release is nightlies | rr1 |
| M5 | `setup` reads the GitHub list | rr7 |
| M6 | `init` picks the newest nightly | rr8 |
| M7 | `min-release-age` not applied to a release | rr9 |
| M9 | Yank set not stored with no new row | rr22, rr23 |
| M10 | Yanked read as not listed | rr21 |
| M8 | Publish sends a release that the list does not have | rr15 |

## 6. Size and start

269d1 L (330), 269d2 L (400), 269d3 M (200). Split 269d2 if the F16 callers pass 400 lines: (b1) callers, (b2) default.

| Can start now | Waits |
| --- | --- |
| B4, B5 (tests), B6 for nightlies, B12 (false sentences) | B1 to B3: ID. B7, B8: B1, RQ6. B9: RQ10. B10: RQ16. B11: RQ23. B13: the deploy |

Release order (Q649): 269a3 in the client, then the registry deploy, then the release of v0.0.2. A client with no 269a3 must not be released after the first release row (269a section 6).

v0.0.1 users: no effect from the rows themselves; they meet the cases of `269a-release-lines-and-ids.md` section 7 (a project pinned to 0.1.0 does not install).

## 7. 269d1 tests (test agent, 2026-12-02)

Status: tests red, for review. No code was changed (cli/, worker/, packages/ are as before). Scope: B1 to B5 and B11. The registry side is live (commit 095f306c): the fixtures have the shape of `GET /v1/toolchains` with the member `yanked` (`records.Toolchain.YankPage`). The data of 0.1.0 is the real data (`research/roc-0.1.0/RELEASE.md`). Answers used: RQ18 (a), RQ24 (b) (first half: see Q269d1-2), Design Q670.

### 7.1 Plan

| Layer | Test | Rules | B | State today |
| --- | --- | --- | --- | --- |
| L0 (`l0-18`) | `ReleaserowsTest`: `from_rows` of a release (id, seconds, asset, size, sha256, URL `roc-lang/roc`) | R-CV1, R-CV3, R-AP50, R-AP80 | B1, B2 | red (value) |
| L0 | same: other hosts, `.zip` for Windows, size 0, bad name, bad sha256 | R-CV2, R-CV8, R-AP80, Q670 (Q268-8) | B1, B2 | red |
| L0 | same: `0.1.0-rc1`, `v0.1.0`, `0.1.0+x`, `0.1`, `0.1.0-safe` give no release | R-CV1, R-IK9, Q650 D3 | B1 | green (guard) |
| L0 | same: release order by version, not text | R-CV2, R-NS1 | B1 | red |
| L0 | same: RQ18 (a): rows for other targets only give the release with `Err(NoAsset)`; a nightly does not | RQ18, R-CV2 | B1 | red |
| L0 | same: 2 rows of one release tag: the record, `row_changes`; the pins | R-CV5, R-CV6 | B1 | red |
| L0 | same: `compiler_check` group by the tag form (release, nightly, twin), `check_leaf`, `check_compiler`, the failure text | R-LV2, R-LV11, R-SG3 | B3 | red (the failure text and the nightly checks are green guards) |
| L0 (`l0-17`) | `YankrowsTest`: `read_page`, `set_after`, `file_text_set`, `parse_yanked`, `not_yanked`, `named_source` with `yanked`, the warning and the stop text | R-AP5, R-AP44, R-AP47, R-AP51, R-IX4, R-NS3, Q647, Q670 | B11 | red (compile: the functions do not exist) |
| L2 | `registry/rd1-install-listed-release`: row, leaf of `roc-lang/roc`, prompt, download from `roc-lang/roc`, `.talon.json` with `registry`; run 2 installed | R-CV1, R-CV3, R-AP80, R-LV1, R-LV2, R-SG3, Q647 | B1 to B3 | red |
| L2 | `rd2-leaf-missing` (the entry at the log index is another entry), `rd3-leaf-other-group` (2 runs: a nightly group for a release, a release group for a nightly), `rd4-hash-differs`: exit 16, no prompt, nothing installed, no GitHub request | R-LV2, R-LV11, R-SG3, R-SE11 | B3 | red (rd3 run 2 is green) |
| L2 | `rd5-rows-after-update`: kept rows (0.0.1 form), then a release row: one GET `after=10`, then `after=20`; no full read | R-AP47, R-IX4 | B5 | red |
| L2 | `rd6-snapshot`: `--snapshot log:30` hides a listed release (row at log index 41), no GitHub, the range failure | R-AP19, R-DT3, Q647 | B4 | green but the member `yanked` in the file tree |
| L2 | `rd7-listed-no-host-row`: windows arm64 host, the release listed for 5 targets: exit 2 `0.1.0 has no asset for windows_arm64`, no GitHub | RQ18, R-CV2, R-IK9 | B1 | red |
| L2 | `rd20-yanked-auto`: `roc update stable` skips the yanked 0.1.1 and takes 0.1.0; set stored; run 2 | R-NS3, R-AP5, Q670 | B11 | red |
| L2 | `rd21-yanked-named`: `roc install 0.1.1` works, listed (no GitHub), full log check, a warning | Q647, Q670, R-LV1 | B11 | red |
| L2 | `rd22-yanked-kept-list`: kept rows, a new set and no new row: the set is used and stored; run 2 offline uses it | R-AP47, R-IX4, R-IX6, Q670 | B11 | red |
| L2 | `rd23-yanked-offline`: `--offline` uses the kept set (the stop names 0.1.0) | R-IX6, R-NS3, Q670 | B11 | red |
| L2 | `rd24-all-yanked`: both releases yanked: exit 10, no GitHub request | R-NS2, R-NS3, Q647, Q670 | B11 | red |
| L2 | `rd25-yanked-member-absent`: a page with no member: the kept set stays, also in the file | R-AP44, R-AP47, Q670 | B11 | red |

The ids rd1 to rd7 and rd20 to rd25 are the `rr` ids of section 3 (rr1 is rd1 and so on; rr20 to rr24 are rd20 to rd24; rd25 is new). `rr2` (no leaf) is rd2: a leaf that is missing at a log index inside the log is another entry (T1, exit 16); an index above the log size is `Behind` (exit 15, lp6 for a nightly).

Mutants (section 5): M1 and M4: rd1 and `ReleaserowsTest` (the URL and the group); M2: rd3 and the L0 `check_leaf`; M3: rd2; M9: rd22, rd23, rd25; M10: rd21 and the L0 `named_source`.

### 7.2 Proposals (TW24; the code agent may dispute, TW18)

| Item | Proposal |
| --- | --- |
| Names and types of the new functions | In `YankrowsTest.roc` (header comment): `RegistryToolchains.read_page`, `set_after`, `parse_yanked`, `file_text_set`; `Nightlies.not_yanked`, `yanked_warning`, `all_yanked`; the optional field `yanked ?: List(Str)` of `Nightlies.named_source`. `page` and `next` keep their types (the old tests stay). |
| The member in `toolchains.json` | `"yanked":[..]` after `rows`, written when the last page has the member (also `[]`), and kept when a page has none. A write with no new row only when the set changed. The old member is replaced, not copied. (Q269d1-3 is the open part.) |
| Warning of a named yanked compiler | `warning: <id> is yanked by the registry. Talon uses it because you named it.` |
| Stop with only yanked releases | exit 10 (NoTuple): `every release that the registry lists for <target> is yanked` |
| Release twin | `0.1.0-safe` is not listed by `from_rows` (Q268-2); its log group is `roc-lang/nightlies:<target>` |

### 7.3 Questions (TW17: stop until answered)

| Id | Question | Options | Recommendation | Not tested |
| --- | --- | --- | --- | --- |
| Q269d1-1 | A registry row whose tag is `X.Y.Z` over the limits of D-ID (`16.0.0`)? The Worker gives it no id, so it cannot be in a list | (a) skipped by `from_rows` as a row of another form. (b) a release that is never selected (RQ22: named only) | (a) | the over-limit row |
| Q269d1-2 | RQ24 (b): a release row whose `asset_name` is not `roc-<target>-<tag>.tar.gz` (`.zip` for `windows_x86_64`), and a leaf `time` that is not the row `published_at`. What does the client do, and when does it read the leaf time? The pick (age gate) comes BEFORE the log check today | (a) name: `NoAsset`. (b) name: exit 16 when picked. Time: the log check of each candidate for an automatic choice, the newest first, and exit 16 when the times differ. (c) time: only after the pick, exit 16 when the release is too young by the leaf | (b) name, (c) time. Needs the design text | the name and the age by the leaf: no test, so rd9 of section 3 is not written |
| Q269d1-3 | The member `yanked` of `toolchains.json` for an empty set when the file has no member and the page has `[]` | (a) written with the rows (`"yanked":[]`, the tests) (b) written only for a non-empty set | (a): one rule, a file of 0.0.1 and 0.0.2 differ only by this member | the form of the file for the empty set (rd1 to rd5 hold (a)) |
| Q269d1-4 | `roc install @latest` in a registry run when the default is a release and a newer nightly is listed: RQ3 (a) says the line of the default. The registry path has no line pick (`arranged` is for the `direct` list only): today it picks the nightly (found while writing rd20) | (a) the line of the default also for the registry list. (b) leave | (a), in 269d2 (B6, B7) | no test here; rd20 run 2 uses `roc update stable` |
| Q269d1-5 | A yank of a nightly in the month-name tag form (`nightly-2026-July-31-...`): does it hold for the other tag form (R-CV1: one nightly)? | (a) yes (`same_nightly`). (b) tag text only | (a) | the nightly yank |

### 7.4 Deferred

| Row | Why |
| --- | --- |
| B11, the warning on a pin (`.roc-version`, header pin, `talon.toml`) | The callers of the pin read the list in 269d2 (B6: `Start.roc`, `ToolCompilerFlow.roc`, ...). `rd21` covers a name. |
| B11 `init`, `update` (range `^0.1`) skip a yanked compiler | `init` and the default are B7/B8 (269d2). `roc update stable` covers the automatic choice of `RocInstall`. |
| L3 `compilers/rr17-release-fake-registry` (B1, B3) | An L3 case needs the log tiles as bytes and a signed key on the fake HTTP server: after the code is green, with the same fixtures (`research/slice-269d1/gen.py`). Not written. |
| `rr18`, `rr19` (NET=1 REAL_ROC=1) | Need the deploy (B13, 269d3). |
| `so13-range-none` of section 3 | The real case has a NIGHTLY range (`>=nightly-...`): it stays true. A case of `^0.1` that finds a release is range picking in B7 (269d2). |

### 7.5 Old tests

No old test needs a change for 269d1: `LogproofTest` has nightly rows only (it stays true: the group of a nightly is unchanged); `RegtoolchainsTest` has the row `v1.0.0` (skipped, stays true); no L2 fixture has a release tag in `GET /v1/toolchains`; the old fixtures have pages with no member `yanked` (stays true: the kept set stays). The `registry/so13-range-none` row of section 4 is not true (see 7.4). Not mine: `NightliesTest.roc:425` and the texts (B12, 269d3), `SharequeueTest`, `SmokeTest` (B10).

### 7.6 How the expected files were made

rd1 to rd6, rd20 to rd25: baked with `UPDATE=1` in a throwaway worktree of HEAD (`.tmp/wt-269d1`) where a scratch prototype of the intended behaviour was applied (release rows in `from_rows`, group by tag form, the yank set). The prototype is NOT in the tree (`cli/` is unchanged). Each file was then read against the design and the analog green cases (`roc/ri1-install-unlisted`, `logproof/lp17-compiler`): no `/home/` or `/tmp/` path (`research/slice-269d1/clean.sh` takes out the ancestor `list_dirs` lines), no baked failure. Written by hand: the stderr of rd7 (`0.1.0 has no asset for windows_arm64`: the prototype has no `NoAsset` release for other targets). All 13 cases fail on HEAD; with the prototype 12 pass.

### Answers 269d1 (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q269d1-1 | (a) A release row over the D-ID limits is skipped (RQ22 (a)) |
| Q269d1-2 | (a) RQ24 (b) mismatch: a wrong `asset_name` or a leaf time newer than the row's `published_at` stops the install with exit 16, as a hash mismatch |
| Q269d1-3 | (lead, file form, TW24) `toolchains.json` gets `"yanked":[]` for an empty set when the page has the member, as the tests assume |
| Q269d1-4 | (a) Fix in 269d2: `@latest` with the registry list stays in the line of the default (RQ3 (a)) |
| Q269d1-5 | (a) A yank holds for both tag forms of one build (`same_id`) |

### 7.7 Tests for the answers 269d1 (test agent)

| Answer | Test | State |
| --- | --- | --- |
| Q269d1-1 (a) | L0 `ReleaserowsTest`: rows `4096.0.0`, `16000.0.0`, `0.8192.0`, `0.1.33554432` are skipped, `0.1.0` beside them stays | red |
| Q269d1-2 (a) name | L0 `ReleasecheckTest` (driver `l0-17`): `release_asset` (D-ASSET, `.zip` for Windows), `asset_check` (exit 16, nightly not checked). L2 `registry/rd8-asset-name-differs`: exit 16 before the log call, rows still pinned | red (compile / fail) |
| Q269d1-2 (a) time | L0 `ReleasecheckTest`: `time_check` (later leaf is `TimeNewer`, equal or earlier is good), `time_failure`. L2 `registry/rd9-leaf-time-newer`: the proof passes, then exit 16, nothing written (as rd4) | red |
| Q269d1-3 | No change: rd1 to rd5 hold `"yanked":[]` | as before |
| Q269d1-4 | 269d2, no test here | noted |
| Q269d1-5 (a) | L0 `YankrowsTest`: a yank of the month-name or the number form hides both forms (`not_yanked`), `named_source` gives `Listed` for the other form; another sha stays | red (compile) |

Proposed texts (TW24): asset: `<tag> (<target>): the registry row names the asset <name>, but the asset of the release is <expected>. Talon wrote nothing.` Time: `<tag> (<target>): the log of <base> has the time <leaf UTC> at log index <n>, later than the row time <row UTC>. Talon wrote nothing.` Assumption of rd8 (the code agent may dispute): the asset check is at the pick, after the pins of the list and before the log call, so the row is pinned (`pinned=2`). rd8 and rd9 expected files are written by hand from rd4 (same flow), checked to fail on HEAD (exit 15 from GitHub).

### 7.8 269d1 code (code agent, 2026-12-02)

Status: code green, except 3 expects of `YankrowsTest` that do not compile (dispute D1). L0 `l0-18` 13 of 13; `l0-17` 8 of 11 (`ReleasecheckTest` 4 of 4). L2 `registry/rd1` to `rd9`, `rd20` to `rd25`: 15 of 15.

| Id | Test | Rule | Dispute |
| --- | --- | --- | --- |
| D1 | `YankrowsTest`, the expects of `named_source` (the line `base = { id: "0.1.1", ... }` and the Q269d1-5 (a) expect) | B11, M10, Q269d1-5 | `{ ..base, yanked: [..] }` adds a field to a record that has no field `yanked`. Roc does not allow this: "This record does not have a field named yanked" (compile error, also with the optional field `yanked ?:` in `named_source`). Proposal: put `yanked: []` in `base`, and write the case with no set as a record literal with no `yanked`. |
| D2 | `YankrowsTest`, the `read_page` expect (`page_text([], ...)`) | R-AP5, R-AP51 | `[]` gives `row_text` no type, so `r.size.to_str()` has no type: "a to_str method on a value whose type never resolved". Proposal: annotate `row_text` (`Toolchain.Row -> Str`) or the empty list. |

Choices of the code (not in the tests; the review can change them):

| Item | Choice |
| --- | --- |
| Leaf time (Q269d1-2 (a)) | Checked for a release row (`X.Y.Z`) only, after the proof of the leaf and before any write (`LogCheck.compiler!`). A nightly row is not checked. |
| Write of the set only (no new row) | Only when the kept file has rows. A file with no row is not written for a set alone (R-IX4: no empty file). |
| Stop with only yanked releases | `offer!`: the pick is `Empty` and the yank took at least one release out of `auto` (in the line of `stable`). Then `Nightlies.all_yanked`. |
| Warning of a named yanked id | `offer!`: the text of the pick has no `@` and the pick is not the twin of `--safe` update. |

### Rulings on 269d1 code (the lead, 2026-12-02)

| Id | Ruling |
| --- | --- |
| D1 | Code is right. `YankrowsTest` `named_source` expects: put `yanked: []` in `base`, and write the "no set" case as a plain literal (a record update cannot add a field) |
| D2 | Code is right. `YankrowsTest` `read_page`: annotate `row_text : Toolchain.Row -> Str` so `page_text([], ...)` compiles |
| Choices in 7.8 | Accepted as proposals for the review (TW24): leaf time check only for release rows, after the proof and before any write; the file is written for a changed yank set only when it already has rows; `all_yanked` when the pick finds nothing and the yank removed at least one release of the line; the yank warning only for a named id |

## 8. 269d2 tests (test agent, 2026-12-03)

Status: tests red, for review. No code was changed (cli/, worker/, packages/ are as before). Scope: B6 (one list for the callers), B7 (the newest release as the first default of `setup`, `init`, R-SO14), B8 (the pin of `init`), B9 (R-RG9 during these choices), and Q269d1-4 (`@latest` in the line of the default with the registry list). Answers used: RQ6 (c), RQ14 (a) and the D4 ruling of 269b (direct mode: with no default and no compiler the release list is read too), RQ21 (a) as Q651 (D) applies it (exit 15, the existing text names `--registry direct`; RQ26 / Q669: only for a compiler download), RQ24 (b), Q269d1-4 (a). The L0 driver is `l0-21` (`l0-20` is 269c3).

### 8.1 Plan

| Layer | Test | Rules | B | State today |
| --- | --- | --- | --- | --- |
| L0 (existing driver `l0-8`) | `ToolchainTest`, the last `expect`: `Toolchain.latest` with 2 lines (12 rows): the newest allowed release by version, also when a nightly is newer by date; an older release when the newest is too young; no release allowed: the newest allowed nightly; prerelease and over-limit never; switch off; `min-release-age-exclude` | R-ST16, R-SO14, R-NS2, R-NS3, R-C7, R-C15, RQ1, RQ6, Q649, Q651 (F) | B7 | red (value) |
| L0 (existing driver `l0-5`) | `NoRankTest`, the last `expect`: `NoRank.pick` with 2 lines (7 rows): outside a project and in a project with no fact, the release comes before a newer nightly; by version; order of `auto` does not matter | R-SO14, R-EF1, RQ1, RQ6, Q649 | B7 | red (value) |
| L0 (new driver `l0-21`) | `StartpickTest`: `Toolchain.start_note` (new function, proposal): the note when the pick is a nightly and the list has a release candidate; none for a release pick, nightlies only, a prerelease, an over-limit version | RQ6 (c), Q651 (F), R-OUT2 | B7 | red (compile: the function does not exist) |
| L2 `registry/rd30-latest-line-registry` | `roc install @latest` with the registry list: with a release default the pick is the newest allowed RELEASE (0.1.1, log checked, from roc-lang/roc), not the newer nightly; with a nightly default the newest nightly (run 2, guard) | RQ3 (a), RQ1, R-SO15, R-LV1, R-LV2, R-AP80, Q647, Q269d1-4 | B6, B7 | red (run 1) |
| L2 `registry/rd31-setup-default-release` | `setup` with the registry list (N1, 0.1.0, 0.1.1, 0.1.2 too young, a newer nightly): `default-roc = "0.1.1"`, one registry GET, no GitHub call, no log call (nothing is downloaded) | R-ST16, R-SO15, R-SO24, R-NS3, R-C7, RQ6, Q649, Q651 (F) | B6, B7 | red |
| L2 `registry/rd32-setup-no-release-fits` | the only release is too young: the newest allowed nightly, the note on stderr, exit 0 | R-ST16, R-C7, RQ6 (c), Q651 (F) | B7 | red |
| L2 `registry/rd33-setup-registry-down` | the registry of `config.toml` answers 500: the unread note (the registry text), exit 0, no default, NO GitHub request although the fake GitHub has a release | R-ST16, R-RG9 (1), Q647, Q651 (D), RQ26 | B6, B9 | red |
| L2 `registry/rd34-setup-direct-release` | `TALON_REGISTRY=direct`: both GitHub lists are read, the first default is the release 0.1.1. Run 2 (home2): the release list answers 500: the D7 note, the default is the newest nightly, no `no release is allowed` note | R-ST16, R-DI2, RQ14 (a), Q650 D7, D4 of 269b | B7 | red (run 1) |
| L2 `registry/rd35-range-caret-release` | rank 4 (R-SO13) with `[toolchain] roc = "^0.1"` and the registry list: the newest allowed release in the range (0.1.1), log checked from the same read of the list (one GET), prompt, download from roc-lang/roc | R-SO13, R-NS7, R-LV1, R-IX4, Q647 | B6, B7 | green (GUARD: the code does it already) |
| L2 `norank/nr3-release-first` (entry `norank`, the word `list:env` is new in `L2NoRank.roc`) | R-SO14 and `init` (which uses it with the scope Outside), 10 runs: (1) newest allowed release, log checked; (2) a yanked release is skipped: 0.1.0; (3) both allowed releases yanked: the nightly with the note; (4) only a young release: the nightly with the note; (5) switch off: the release; (6) switch off, no release: exit 10; (7) registry 500: exit 15, no GitHub; (8) a project with no fact: the release; (9) direct: both GitHub lists, release 0.1.1, no log; (10) the built-in default does not answer: exit 15, no fall back | R-SO14, R-SO15, R-SO23, R-SO24, R-NS2, R-NS3, R-C7, R-CV1, R-LV1, R-LV2, R-RG9, RQ1, RQ6, RQ14, RQ21, Q647, Q649, Q651 | B6, B7, B8, B9 | red (runs 1 to 5, 7, 8, 10; 6 and 9 differ too) |

B8 (the pin of `init`): `init` takes its compiler from R-SO14 (`init/it4-nocompiler`: scope Outside) and the resolve writes the held compiler as `roc: <id>` (R-IN2, R-IN4). So `nr3` run 1 (the compiler is 0.1.1) is the pick; the pin text `roc: "0.1.1"` is the id as it is. No separate pure function exists for the pin, so no L0 row. The old project and the default are not changed: no code path writes a pin, so no new test (`init/it1-app` to `it3`, unchanged and green).

Mutants (section 5): M5: rd31 and rd34 (setup reads the GitHub list); M6: nr3 run 1 and rd30 run 1 (a nightly is picked); M7: nr3 run 4 (a young release is taken by the age gate: it must not be); a mutant that checks no leaf for the pick of `NoRank.offer!`: nr3 runs 1, 2, 5, 8 (the `checkpoint` and tile calls), a mutant that reads the GitHub list in a registry run: nr3 run 7 and rd33.

### 8.2 Proposals (TW24; the code agent may dispute, TW18)

| Item | Proposal |
| --- | --- |
| `Toolchain.start_note : { id : Str, releases : List(Nightlies.Release) } -> Try(Str, [None])` | The text is `no compiler release is old enough or allowed. Talon takes the newest allowed nightly: <id>.` The caller prints `note: <text>` (`RocInstall.print_note!`) before the default is written (setup) or before the download line (R-SO14, `init`). Only when the pick is a nightly and the list has a release `X.Y.Z` (no prerelease, no over-limit version): so a run with nightlies only, or a list with no release, prints nothing new |
| `Toolchain.latest` | The pick is `Pin.newest` of `auto` with no held compiler (releases by version, then nightlies, RQ1 (a)). `NoRankPure.pick` takes the same order. `auto` has no yanked id for setup, R-SO14 and `init` (the yank of 269d1 B11) |
| The source of the list | `setup` reads `IndexQuery.list_source` (the environment and `config.toml`, no flag): a registry list (`Nightlies.list_of!`, no `fall: false`: RQ26) or, for `direct`, both GitHub lists (`Nightlies.list_lines!`, RQ14 (a)). `NoRank.ensure!` passes `list` of its `Start.Downloads` to `offer!` (today it does not: finding F-D2-1). `NoRank.offer!` runs the log check of the pick (`LogCheck.compiler!`, as `RocInstall.offer!`) for a registry list |
| `@latest` with the registry list | The same arrangement as the direct list: `Pin.newest` with the default as `held`, applied only for the text `@latest` (a step is not changed) |
| The word `list:env` of `L2NoRank` | `tests/commands/L2NoRank.roc`: the list of the run is `IndexQuery.list_source` of `TALON_REGISTRY` (as a command); no word: `Direct` (the old cases) |

### 8.3 Questions (answered by the user, 2026-12-03: all six are (a), see "Answers 269d2")

| Id | Question | Options | Recommendation | Not tested |
| --- | --- | --- | --- | --- |
| Q269d2-1 | RQ6 (c) says `setup` takes the newest allowed nightly with a note when no release fits. Q651 (F) says `setup`, `init` and R-SO14: the newest release, then OLDER releases, then the nightly. Does `setup` try an older release when the newest is too young? | (a) yes, as Q651 (F). (b) no: the newest release only, else the nightly | (a): one function for the 3 callers | rd31 holds (a) (0.1.2 is too young, 0.1.1 is the default). With (b) change rd31 |
| Q269d2-2 | R-SO14 (1) with a project that HAS facts and 2 lines: the first compiler of the order (releases, then nightlies) that suits, or the newest that suits in any line (a nightly with a pass before a release with no fact)? | (a) the order of the lines: the newest release that suits, else the newest nightly that suits, else the newest release. (b) the evidence first: any compiler that suits, then the order of the lines | (a) | the project with facts and 2 lines |
| Q269d2-3 | `setup` and the built-in default registry that does not answer: RQ26 (a command that downloads no compiler keeps the fall back of R-RG9) says GitHub. But then setup writes a default that Talon chose from an unlogged list (Q647) | (a) the fall back stays (the note of R-RG9, a nightly or a release from GitHub). (b) no fall back: the unread note, no default | (b), as the set registry (rd33): the default is a choice of Talon | the built-in default for `setup` (rd33 uses a set registry) |
| Q269d2-4 | R-SO14 and `init` when every allowed release is YANKED: the nightly with the note (nr3 run 3), or the stop of `roc update stable` (exit 10, `Nightlies.all_yanked`)? | (a) the nightly, as RQ6 (c): `update stable` names a line, R-SO14 does not. (b) exit 10 | (a) | nr3 run 3 holds (a) |
| Q269d2-5 | In `direct` mode, `setup`, `init` and R-SO14 (no default, no compiler) read the release list of `roc-lang/roc` too (RQ14 (a), the D4 ruling of 269b, Q650 D7 (c)). This changes 23 old L2 cases and 1 L3 case (8.5): one more list read, no change of the pick. The tests hold it | (a) as the D4 ruling. (b) a `direct` run reads the nightlies only for these 3 | (a) | the whole 8.5 |
| Q269d2-6 | `GitInstall.note!` (R-R2: the note that a source build is a nightly) reads `Nightlies.list!`. Which list in a registry run? B6 says each caller takes the source of the run | (a) the registry list (kept, no new request). (b) leave: the note is best effort and reads GitHub | (a) | `GitInstall.note!` |

### 8.4 Deferred

| Row | Why |
| --- | --- |
| B6 for `ToolCompilerFlow.roc:98`, `:120`, `ToolUpdateFlow.roc:331`, `:345`, `ProbeSearch.roc:228` (their `fetch_optional!` and `offer!` take no `list` or `registry`, so no log check) | An L2 case needs a tool or probe flow in registry mode (the closure of the package comes from the registry too): `tool/ti3-compiler` has 568 calls. A hand-written red expected file is not safe. Proposal for the code: `registry: First(Err(Unset))` / `Later(...)` as `Proxy.roc:328` and `RocUse.roc:448`. The case: `tool/rd36-tool-compiler-logged`, `probe/rd37-range-logged` (from `ti3` run 8 and a probe range case) after the code is green, with a prototype to bake. This is a real gap: those downloads are unlogged today |
| `ProbeSearch.roc:72` `Nightlies.list!` | Same: the list is the GitHub list in a registry run. The line of the pin (269c2) is kept |
| `init` L2 with the registry (full flow, B7, B8) | `init/it4-nocompiler` has 120 calls with the ladder; the registry run needs the closure answers of the platform. The choice is `NoRank.ensure!` (nr3). Not written |
| The callers that build `NoRank.Run` (`Fetch`, `ResolveBase.no_rank`, `PathFlow`, `Init`) set `downloads.list` | `ensure!` ignores `list` today (F-D2-1). nr3 sets it by the word `list:env`; an L2 case of one real flow (for example `install --frozen` with a registry and no compiler) is written after the code is green |
| B11 `update ^0.1` skips a yanked compiler (the row of 269d1 7.4) | rank 4 with a range and a yank: no case yet (`rd35` has no yank). With the code of B6 |
| L3 `compilers/rr17-release-fake-registry`, `init/rr18-real-init`, `compilers/rr19-real-0.1.0-pin` | As in 7.4 (log tiles as bytes in the fake HTTP server; the deploy) |
| `GitInstall.note!` | Q269d2-6 |

### 8.5 Old tests changed (TW21: each expected file was read; only lines were added)

The cause: with no default and no compiler, a `direct` run reads `roc-lang/roc` after `roc-lang/nightlies` (Q269d2-5). Each case gets the empty list `[]` as the route of `roc-lang/roc` (so no note), and its `calls.log` and `tree.diff` get the call lines and the cache file of that read (`index/github/roc-lang/roc/1.json`, `1.meta`). No line was removed or changed.

| Test | Change |
| --- | --- |
| L2 `setup/st8-first-default`, `setup/st11-exclude` | route `[]`; `calls.log`, `tree.diff` |
| L2 `setup/st7-talon-bad`, `setup/st8-first-default`, `setup/st11-exclude` | `fx/env`: `TALON_REGISTRY=direct` (these runs of `setup` read the list, and the committed `setup` ignored the registry; with the registry list of 269d2 the built-in default would be read) |
| L2 `norank/nr1-order`, `norank/nr2-exclude`, `init/it4-nocompiler` | route `[]`; `calls.log` (and `tree.diff` for nr1, nr2) |
| L2 `closure/cl3-frozen-none`, `closure/cl4-frozen-age`, `fetch/fe-flow`, `fetch/fe-flows`, `fetch/fe-none`, `install/in2-nocompiler`, `install/sf34-pick-twin`, `path/pt2-exclude`, `path/pt3-nightly-switch`, `probe/pn1-nocompiler`, `probe/sm8-no-compiler`, `proxy/px1-flow`, `proxy/px5-no-rank`, `roc/us5-both-missing`, `tool/tc2-nothing`, `upgrade/ur7-nocompiler`, `verify/vn1-nocompiler` | route `[]`; `calls.log` (and `tree.diff` where the cache file is new) |
| L3 `compilers/px1-proxy` | route `[]` (`given/http/api/repos/roc-lang/roc/releases%3Fper_page=100`); `http.log`: one line `GET /api/repos/roc-lang/roc/releases?per_page=100 200` |
| `tests/commands/L2NoRank.roc` | the word `list:env` (no word: `Direct`, the old cases are the same) |

No old unit test asserts the old rule: `ToolchainTest` and `NoRankTest` have nightlies only in the `latest` and `pick` rows (they stay true). `SetupTest`, `InitTest` and the other L0 files pass with the prototype. `init/it1-app` to `it3` and `x/*` are not changed (they have a default or an installed compiler: no R-SO14, no release list read).

### 8.6 How the expected files were made

The new L2 cases (all but rd35's guard: it is green on HEAD too) and the changed expected files of 8.5 were baked with `UPDATE=1` in a throwaway worktree of HEAD (`.tmp/wt-269d2`) where a scratch PROTOTYPE of the intended behaviour was applied (it is NOT in the tree; the worktree is removed): `Toolchain.latest` and `NoRankPure.pick` by `Pin.newest`, `Toolchain.start_note`, `RocInstall.latest!` with the list of the run, the log check, the yank filter and the list of the direct lines in `NoRank.offer!`, `list` in `NoRank.ensure!`, the arrangement of `@latest` for a registry list. With it all 978 L2 cases pass but the 4 of 269c3, all 103 L3 cases pass, and all L0 drivers pass. On HEAD the new cases fail: nr3, rd30 to rd34 (the right reason: HEAD reads GitHub, or picks the last id of `auto`); rd35 is green. Each expected file was read: no `/home/` or `/tmp/` path (the `talon/tmp/` of the cache is not a machine path), no baked failure; the exit codes of nr3 (10, 15, 15) and rd33 (0, the unread note) are the intended ones. The generator is `research/slice-269d2/gen.py` (`python3 research/slice-269d2/gen.py [case ...]`, then UPDATE with a prototype).

Finding F-D2-1: `NoRank.ensure!` does not pass the list of the run to `NoRank.offer!` (only `pick_id!` does). So the download of R-SO14 (and of `init`) never reads the registry list in the committed code, and has no log check. The harness word `list:env` exposes it (nr3). Finding F-D2-2: `RocInstall.latest!` (setup) reads `Nightlies.list!` only, so `setup` ignores the registry; a `TALON_REGISTRY` of `setup` runs in L2 before this slice needed `direct` in `fx/env` (8.5).

### Answers 269d2 (the user, 2026-12-03)

| Id | Answer |
| --- | --- |
| Q269d2-1 | (a) `setup` tries all releases newest first; only when none fits, the newest allowed nightly with a note |
| Q269d2-2 | (a) R-SO14 with project facts of two lines: the newest release with evidence first, else the newest nightly with evidence, else as with no facts (RQ1, RQ6) |
| Q269d2-3 | (a) `setup` with the built-in default registry down: no GitHub fall back, exit 15, the text names `TALON_REGISTRY=direct` |
| Q269d2-4 | (a) R-SO14 with every allowed release yanked: the newest allowed nightly with a note |
| Q269d2-5 | (a) Direct mode: setup, init and R-SO14 read both GitHub lists (RQ14 (a), 269b D4) |
| Q269d2-6 | (a) `tln git install` note: the run's registry list (both lines) |


### 8.7 Tests for the answers 269d2 (test agent, 2026-12-03)

Q672 (TalonRegistry, Design: R-NS2 and Resolution 1 with 2 lines, R-SH3 filter 3, no fall back for automatic downloads) is added to the `rules` files of rd31 to rd36 and nr3 (rd30: no change, it checks none of these), rd35, and to the test comments of the `ToolchainTest` and `NoRankTest` rows. Rule ids only.

| Answer | Test | State |
| --- | --- | --- |
| Q269d2-1 (a), Q269d2-4 (a), Q269d2-5 (a) | as before (rd31, nr3 run 3, rd34, nr3 run 9) | unchanged |
| Q269d2-2 (a) | L0 `NoRankTest`, last `expect` (5 rows): project with facts and 2 lines: the newest release with a pass; 2 releases; nightlies with evidence only (a release with no evidence loses); 2 hashes; a known hash that fails everywhere: as no facts | red (value) |
| Q269d2-3 (a) | L2 `registry/rd36-setup-default-down`: no registry set, the built-in default gives no answer, a GitHub list has a release: exit 15, no GitHub request, no `default-roc`. Text (TW24): the text of the built-in default with `Set TALON_REGISTRY=direct, or registry = "direct" in config.toml, ...` (the old text names `--registry direct`, and `setup` has no flag). The expected files are WRITTEN BY HAND from rd33 (calls up to the failed GET; the entries are made before the default step; no stdout after the failure: an assumption the code agent may dispute) | red |
| Q269d2-6 (a) | L0 `GitTest`, last `expect`: `GitRef.nightly_note` with both lines: a release id is never the commit of a nightly; the nightly of the list is still named | green (guard) |

Deferred (Q269d2-6, L2): which list `GitInstall.note!` reads in a registry run. A `git install` case needs the Zig and source-build calls of `roc/gi1-install` (hundreds of calls) and the note is best effort, so a hand-written red file is not safe. After the code: `roc/gi6-note-registry-list` from `gi1-install` with a registry world, baked with a prototype. The code change: `note!` takes the run's source (`Nightlies.list_of!` with `fall: Bool.True` or the kept list; RQ26: it downloads no compiler).

### 8.8 269d2 code (code agent, 2026-12-03)

| Part | Change |
| --- | --- |
| `Toolchain.latest` | `Toolchain.newest_auto` of `auto`: `Pin.newest` with no held compiler (the releases by version, then the nightlies). Ids of no line only: the last id. A tie keeps the later id of `auto` (the old rule) |
| `Toolchain.start_note` | New, as the proposal of `StartpickTest` |
| `NoRankPure.pick` | `Toolchain.newest_auto` in place of `last()`, for `auto` and for the ids that suit (Q269d2-2 (a)) |
| `RocInstall.latest!` (setup) | The list of the run (`IndexQuery.list_source`, no flag). `direct`: `Nightlies.list_lines!`. A registry: `Nightlies.list_of!` with `fall: False`; a failure of the built-in default is the failure of `setup` (exit 15, `Registry.no_flag_text`), a failure of a set registry is the unread note (rd33). A yanked id is not chosen. The result has `start` (`Toolchain.start_note`); `SetupFlow` prints it after the kept note |
| `Registry.no_flag_text` | New (TW24, rd36): `Use --registry direct, or` becomes `Set TALON_REGISTRY=direct, or` |
| `RocInstall.log_check!` | New: the log check of a registry pick (the block of `offer_line!`, moved). `offer_line!` and `NoRank.offer!` use it |
| `NoRank.offer!` | `direct`: both GitHub lists (`Nightlies.list_lines!`). The yank filter on `auto`. The start note after the kept note. The log check of the pick |
| `NoRank.ensure!` | Passes `downloads.list` to `offer!` (F-D2-1) |
| `RocInstall.offer_line!` | `@latest` with a registry list (no user channel): `Pin.newest` with the default as held (rd30) |
| `GitInstall.note!` | Q269d2-6 (a): the list of the run (`TALON_REGISTRY`, else `config.toml` read only when the variable is not set). A registry: `Nightlies.list_of!` (fall back of R-RG9 kept, RQ26). `direct`: the nightlies list, as before (the `gi` cases are `direct`). No L2 case (8.7 deferred) |

Not done (8.4 deferred, no test): `ToolCompilerFlow`, `ToolUpdateFlow`, `ProbeSearch` (no `registry` field yet).

Disputes: none.
