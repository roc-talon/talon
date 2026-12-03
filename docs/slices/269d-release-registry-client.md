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

## 9. 269d3 tests (test agent, 2026-12-03)

Status: tests red, for review. No code was changed (cli/, worker/, packages/ are as before). Scope: B10 (share, hints, smoke share, probe share, publish), B12 (texts), B13 (L3 with the real 0.1.0, written, blocked). No new L0 driver: all L0 tests are in existing modules (`l0-1`, `l0-3`, `l0-4`, `l0-5`, `l0-6`, `l0-7`, `l0-8`, `l0-19`). L2 names: `probe/rd50-share-release` (the ids `rd38` to `rd40` are used by 269d2b). Answers used: RQ16 (b), RQ20 (a), Q672 (2), Q277c-3 (b).

Finding F-D3-1 (the scope text of B10 is stale). Section 2, row B10, says "a release goes only when the registry of the run lists it". That is RQ16 (a). RQ16 was answered (b), and the design says it: CLI R-SH3 filter 3 and Q672 (2): "the facts of a release are shared, hinted and published by the tag form `X.Y.Z`", with NO check of the list of the run (the Worker skips a fact whose id it has no row for, Registry R-AP71, R-CT2). Only a `-safe` twin needs the list (Q277c-3 (b), done in 277c). The tests follow the design: a RECORDED release goes by its tag form; no test asks for the list. If the lead wants (a), rd50, rl1 and the L0 rows of 9.1 change.

### 9.1 Plan

| Layer | Test | Rules | B | State today |
|---|---|---|---|---|
| L0 `l0-8` | `SharequeueTest`, filter 3 (changed): a release `X.Y.Z` with a recorded sha256 is queued with its tag as `nightly`; `0.10.2`; a release with no recorded sha256, a prerelease `0.1.0-RC2`, `v0.1.0`, a release twin `0.1.0-safe` are `Skip(Compiler)`; a release not in an answer is `NotInAnswer` | R-SH3 filter 3, RQ16 (b), Q672, Q277-17 (a) | B10 | red (value) |
| L0 `l0-8` | same, new: a `bot` row of the release stops its fact (`BotRow`); a bot row of a nightly does not | R-SH3 filter 5, R-EF3, Q672 | B10 | red (value, behind filter 3) |
| L0 `l0-5` | `SmokeTest`, row 5 (changed): a release installed and recorded is `build`; not recorded, another release recorded, a prerelease, a named build are `compiler`; a release in no answer is `not-in-answer` | R-SM3 row 5, R-SH3 filter 3, RQ16 (b) | B10 | red (2 rows) |
| L0 `l0-6` | `PublishTest.facts` (changed): releases `0.1.0`, `0.1.1` go (first, text order), nightlies go; a prerelease, `v0.1.0`, git, link, copy, user channel stay local; only a release gives a list | R-PUB3, R-AP71, R-CH16, Q672 | B10 | red (value) |
| L0 `l0-6` | `PublishTest.facts`, new: a release fact has the same other conditions (unit check, target `any`, the hash; `hang` and `crash` go) | R-PUB3, R-AP71 | B10 | red |
| L0 `l0-6` | `PublishTest`, the 500 limit (changed): the local fact is a prerelease (a release counts now) | R-PUB3, R-PUB4, Q510 | B10 | green (guard) |
| L0 `l0-6` | `PublishTest.skipped` (new): the text names `a prerelease`, not `a release` | R-PUB3, R-OUT2 | B12 | red (value) |
| L0 `l0-19` | `SafeEvidenceNewTest`, the text of `Publish.skipped` with and without `unlisted` (changed: `a release` becomes `a prerelease`) | R-OUT2, Q277c-3 (b) | B12 | red (value) |
| L0 `l0-7` | `ProbeshareTest.rows`, filter 3 (changed): `0.4.1` and `0.4.2` recorded go, `0.4.3-rc1` recorded and an unrecorded nightly stay back, the rows in text order | R-PB6, R-SH3 filter 3, RQ16 (b) | B10 | red (value) |
| L0 `l0-7` | `ProbeShare.closure_request` (changed): a recorded release is a window of its own, before the nightly window | R-PB6 (3), Q667, R-AP83 | B10 | red (value) |
| L0 `l0-7` | `closure_request` (new): the window of releases is by VERSION (`0.2.0` to `0.10.0`, not text order); unrecorded, prerelease, hang and other hash are out; only a release gives one window; none gives no `compilers` | R-PB6 (3), R-AP83, R-CV2 | B10 | red (value) |
| L0 `l0-7` | the reason text of `Compiler` (changed): `the compiler has no recorded sha256, or is a source build, a link or a copy` | R-OUT2 | B12 | red (value) |
| L0 `l0-3` | `NightliesTest.failure(Empty)`: `no compiler is known` | R-NS2, R-OUT2 | B12 | red (value) |
| L0 `l0-4` | `PinTest.gate`, the roc on PATH is a nightly and the switch is off: the end `Use a compiler release (tln roc list), or change the nightly switch.` | R-NS2, R-OUT2 | B12 | red (value) |
| L0 `l0-1` | `UpgradeTest.read`, `--no-check`: `moves the compiler` and `hold the compiler` | R-UP9, R-OUT2 | B12 | red (value) |
| L0 `l0-5` | `HelpTest`, `<channel>`: `With none: the line of the default compiler (releases or nightlies)` | R-OUT2 | B12 | red (value) |
| L2 `probe/rd50-share-release` | `tln probe --share` with facts on 0.1.0, 0.2.0, a nightly (recorded), 0.3.0 (not recorded for the host), 0.1.0-rc1, a build row: `pinned=4`; one closure request with 2 windows (releases `0.1.0` to `0.2.0`, then the nightly); one compat request of 3 rows; the lines of the 3 facts that stay back; share.json counts 3 | R-PB6, R-SH3, R-AP10, R-AP16, R-AP83, RQ16 (b), Q672 | B10 | red |
| L2 `publish/rl1-release-fact` (changed, was the case of 269a1) | `tln publish`: 3 of 8 facts go (the release first), the other 5 stay local; run 2: `v0.1.0`, a prerelease, link and git build: none sent | R-PUB3, R-AP71, R-CH16, Q672 | B10, B12 | red |
| L2 text cases (changed): `probe/ps2`, `ps11`, `sf33` (reason text), `norank/nr1-order` (`no compiler is known`), `roc/so9-launcher`, `resolve/rs-no-compiler` (PATH nightly end), `upgrade/ur1`, `ur3`, `ur10` (`the compiler`), `help/hp1` (`<channel>`) | | R-OUT2 | B12 | red (text) |
| L3 text cases (changed): `compilers/so9-launcher`, `ri2-refusals`, `help/q7-help` | | R-OUT2 | B12 | red (text; run: 3 of 3 fail on the old text) |
| L3 `init/rr18-real-init` (NET=1 REAL_ROC=1, tags `net real-roc blocked`) | fresh home, no `roc`, the real registry: `tln init` picks 0.1.0 (pin `roc: "0.1.0"`, `default-roc = "0.1.0"`), `tln add lukewilliamboswell/roc-parser@7.0.0`, the leaf of the log (`roc-lang/roc:<target> 0.1.0 sha256:<real>`) is in the kept log, the real `roc check` of 0.1.0 passes | R-SO14, R-ST16, R-IN2, R-CV1, R-LV1, R-LV2, R-SG3, R-AP80, Q647, Q649, Q672 | B13 | written, skipped (blocked until the deploy) |
| L3 `compilers/rr19-real-0.1.0-pin` (same tags) | `tln roc install 0.1.0` against the real registry: listed, leaf of the log, default; run 2 "already installed"; `.talon.json` has the real sha256 and the source `registry`; `roc version` is `Roc compiler version 0.1.0` | R-CV1, R-CV3, R-CV5, R-LV1, R-LV2, R-SG3, R-AP80, R-SO10, Q647, Q672 | B13 | written, skipped (blocked) |

Run results: L0 `l0-1`, `l0-3`, `l0-4`, `l0-5`, `l0-6`, `l0-7`, `l0-8`, `l0-19` each fail ONLY in the rows above (compile errors: 0). L2: the 11 changed cases and rd50 fail for the right reason (a text, a count or a body); L3: so9-launcher, ri2-refusals and q7-help fail on the old text; rr18 and rr19 are SKIP lines. `scripts/test.sh selftest` passes. NET=1 cases were not run.

Mutants (for the verify step; M8 of section 5 is the opposite reading and is dropped, F-D3-1): M8b: publish keeps a release local (`PublishTest`, rl1); M11: filter 3 refuses a release (`SharequeueTest`, `SmokeTest`, rd50, rl1); M12: the closure window sorts the releases by text (`closure_request` `0.2.0` to `0.10.0`); M13: `ProbeShareFlow.recorded!` does not look up a release (rd50: `pinned=4`); M14: `Publish.skipped` still says `a release` (L0, rl1).

### 9.2 Proposals (TW24; the code agent may dispute, TW18)

| Item | Proposal |
|---|---|
| Release test | A fact is of a release when `Compiler.kind(id) == Release` (`X.Y.Z`, no prerelease part). `ShareQueue.admit`, `ProbeShare.shareable`, `Smoke.choose`, `Publish.facts` use one function. A release twin is none (Q277-17 (a)) |
| Where the code changes | `ShareQueue.admit` (line 86), `ProbeShare.shareable` and `closure_request`, `ProbeShareFlow.recorded!` and the `domain` of `rows` (lines 93, 130: they keep only nightlies and twins, so a release is never looked up in `pinned`), `Smoke.choose` (line 66), `Publish.facts` (line 235), `PublishFlow` (line 204, the count `sent`), `Publish.skipped` |
| Order of the windows of `closure_request` | releases (oldest to newest by version), then the plain nightlies, then the twins. The releases are first as in the text order of `from` and RQ1 (a). The design does not fix it: a dispute, not a design change |
| Order of the facts | The text order of the tag, as today: `0.1.0` before `nightly-...`. Two releases by text (`0.10.0` before `0.9.0`) is allowed in the rows (the Worker does not care) |
| Text, `Publish.skipped` | `a compiler that the registry does not take: a prerelease, a link, git or copy build, or a user channel build.` (and, with `unlisted`, `a prerelease, a link, git or copy build, a user channel build, or a -safe build that the registry list does not have.`) |
| Text, reason `Compiler` of `--share` | `the compiler has no recorded sha256, or is a source build, a link or a copy` (the words of R-SH3 filter 3). The `data` word `compiler` stays |
| Text, `Nightlies.failure(Empty)` | `no compiler is known`. The text of the switch off (`Toolchain`: `no compiler release is known, and nightly is false (set by ...)`) stays: the domain is the releases then, so it is true |
| Text, `Pin` (rank 4 to 6 gate, a PATH nightly, switch off) | `... is a nightly, and nightly is false (set by <source>). Use a compiler release (tln roc list), or change the nightly switch.` Instead of `No roc release is known, so no compiler can be selected.` (false since 0.1.0). `tln roc use <id>` (`Use a release, or change the nightly switch.`) is true while a release is listed: no change |
| Text, `Upgrade.roc:53` | `--no-check does not work when tln upgrade moves the compiler: the roc pin moves only after the check. Name the packages to hold the compiler: tln upgrade <name> --no-check` (upgrade moves a release too, RQ3 (a)) |
| Text, `Help.roc:303` | `<channel>  The name of a user channel (tln roc channel list). With none: the line of the default compiler (releases or nightlies)` |
| README (not edited: I may not) | The line of the `config.toml` example (today line 268, `nightly = true  # leave it true: false allows compiler releases only, and Roc has none yet`) becomes: `nightly = true                 # leave it true: false allows compiler releases only (Roc has a release: 0.1.0)`. The sentence "If you set none, and the built-in default gives no answer ... the command goes on in `direct` mode" is true only for a command that downloads no compiler (RQ26, Q669, Q269d2-3): the README author should add that |
| `tests/tools/mk-probe-share.sh` (not edited: forbidden) | Two lines have the old reason text `the compiler has no recorded sha256 or is not a nightly` (the generator of the `probe/ps*` cases). Replace with the new text. I changed the 3 expected files by hand (`ps2`, `ps11`, `sf33`) |
| B13, nightly CI | No change of `scripts/env.sh` (`ROC_TAG` stays a nightly) and none of the matrix. `rr18` and `rr19` install the real 0.1.0 by themselves into their own cache dirs (about 95 MB each), so the nightly run `NET=1 REAL_ROC=1` runs them with no change of `.github/`. The step when the deploy is done: remove the tag `blocked` and the file `skip-reason` of the 2 cases (a test change: the test agent, not the code agent), run `NET=1 REAL_ROC=1 tests/run.sh rr18 rr19` once, and read the output. They cover Linux and macOS hosts (the table of `host()` in `cmd`); a Windows host exits 3 |

### 9.3 Questions (TW17: stop until answered)

| Id | Question | Options | Recommendation | Not tested |
|---|---|---|---|---|
| Q269d3-1 | F-D3-1: B10 says "only when the registry lists it" (RQ16 (a)); RQ16 was answered (b) and the design says the tag form with no check. Which is it? | (a) the design as it stands (tag form, no list check; only twins need the list). (b) the list of the run for a release too (as the twin) | (a): safe because the Worker skips (R-AP71, R-CT2) a fact it has no row for; (b) would need the list read in `share`, `hints` and `smoke`, which read no list today | nothing is held for (b); with (b) change rd50, rl1 and the rows of 9.1 |
| Q269d3-2 | `Publish.facts` with more than 500 facts (R-PUB4 item 4) when releases and nightlies are together: which 500? Today the text order cuts the oldest TEXT, so `0.1.0` (`0` before `n`) is dropped first | (a) the text order as today (releases dropped first). (b) all releases stay, the oldest nightlies go. (c) the newest by date of the compiler, both lines together | (b): a release has few facts, and its facts are the ones that the author of the package needs most | the mix over 500: no test (the limit test uses a prerelease) |
| Q269d3-3 | The column `nightly range` of `tln outdated` (`Outdated.roc:186`) and CLI R-CM6 name it. With a held release the column shows release ends (269c3, rc34). Rename? `--json` `nightly_range` stays | (a) keep. (b) `compiler range`. (c) `range` | (b) for the human table only; the `--json` name stays (compatible). The design text of R-CM6 changes in the same commit | no test: `OutdatedTest` and `outdated/*` keep `nightly range` |

### 9.4 Deferred

| Row | Why |
|---|---|
| L2 `share/rd51-queue-release` (a release in the queue of a ladder or an `update`, `ShareRound`, `ShareHook`) | The flows are `share/sh60-ladder-share` (95 calls) and `sh49-update-share`; a release world needs the registry list with a release row, the leaf and the ladder. A hand-written red file of that size is not safe. After the code is green: bake from `sh60` with a held release. The pure part is covered by `SharequeueTest`, and the `pinned` look-up of `ShareRound` and `ShareHook` already asks for every id of the round (no nightly filter there) |
| L2 smoke share with a release (`share/sh70-smoke-build` family) | Same: `Smoke.choose` is covered in L0 (9.1). `ShareHook` queries `pinned` for each key id |
| L3 `compilers/rr17-release-fake-registry` | As in 7.4: the log tiles as bytes in the fake HTTP server (after the code is green) |
| The over-limit release `16.0.0` in a fact | The Worker skips it and counts it (R-AP71): the client sends it; no client rule, so no test |
| B12, the column `nightly range` | Q269d3-3 |
| `--json` members | Not changed: `nightly` in the share and probe data, `nightly_range` stay |

### 9.5 Old tests that assert the old rule (changed only as the rule requires)

| Test | Old assertion | Change |
|---|---|---|
| `SharequeueTest` filter 3 (was line 149) | Q431: a release is `Skip(Compiler)`, recorded or not | The recorded release is `Queue`; the unrecorded one stays `Skip(Compiler)`; new rows for a prerelease, `v0.1.0`, a twin of a release |
| `SmokeTest` row 5 (was line 156) | `0.1.0 x64musl compiler` for a recorded release | `build`; new rows |
| `PublishTest` (3 expects, from 269a1) | A release stays local; `skipped` text names `a release`; the 500 limit used a release as the local fact | The release goes; text with `a prerelease`; the limit uses a prerelease |
| `ProbeshareTest` (filter 3, `closure_request`, the reason text) | A release `X.Y.Z` stays back; the window holds nightlies only | As in 9.1 |
| `SafeEvidenceNewTest` (277c) | `skipped` text with `a release` | `a prerelease` (a text; the `unlisted` part is the same) |
| L2 `publish/rl1-release-fact` | `0.1.0` stays local, 2 of 8 sent | 3 of 8; `home2` has `v0.1.0` in place of `0.1.0`, so run 2 still sends nothing |
| `NightliesTest.roc:425`, `PinTest` (PATH nightly), `UpgradeTest`, `HelpTest`, and their L2 and L3 expected files | The old texts (B12) | The texts of 9.2 (only the changed words; each expected file was read) |
| Stay true | `ToolchainTest` (the switch-off text `no compiler release is known, and nightly is false`), `PinTest` (`Use a release, or change the nightly switch.` of `tln roc use`), `LogproofTest`, `ClosurerequestTest` | none |

### 9.6 How the expected files were made

`probe/rd50-share-release`: copied from `probe/sf33-share-twin` and changed BY HAND (ids, counts, the 2 windows, the 3 rows, the lines of the facts that stay back). No prototype was baked: the case is small, and each line was derived from the design and from the green case. On HEAD it fails on the nightly-only request (the right reason). `publish/rl1-release-fact` and the text cases: edited by hand or with `sed` on the exact old text; each file was read. No expected file has a `/home/` or `/tmp/` path, and none holds a baked failure. If the code agent finds a line that does not match (the order of the kept-back lines of rd50 is the text order of the tag, then the target), that is a dispute (TW18). I ran only the changed L0 drivers, the 12 L2 cases, 5 L3 cases and `selftest`, capped (heavy2 slot, 16G, `timeout 600`): no job hit the cap.

## 10. 269d2b tests (test agent, 2026-12-03)

Status: tests red, for review. No code was changed (cli/, worker/, packages/ are as before). Scope: B6 for the callers that 269d2 left (8.4): `ToolCompilerFlow.roc` (`fetch_optional!` in `download!`, `offer!` in `asked!`), `ToolUpdateFlow.roc` (`fetch_optional!` in `consent!`, `offer!` in `asked!`), `ProbeSearch.roc` (the list read of `run!` and `fetch_optional!` in `fetch!`). Answers used: Q647 (automatic downloads use only the registry list; the compiler installed is log checked), R-CV1, R-NS3 (probe searches), R-LV1, R-IX4, RQ26 / Q669 (a command that downloads a compiler has no fall back), Q672.

### 10.1 Plan

The ids rd38 to rd40 are the next free `rd` ids (rd37 is `registry/rd37-setup-yanked`; check `ls tests/commands/cases/*/rd*` before 269d3 takes more). The 8.4 names `rd36` and `rd37` were taken in 8.7.

| Layer | Test | Rules | B | State today |
|---|---|---|---|---|
| L2 `tool/rd38-tool-compiler-logged` (from `tool/ti4-nothing`, 225 calls) | Registry `http://127.0.0.1:9` in `config.toml`, TALON_LOG_KEY set, no GitHub list of `roc-lang/nightlies` (a 404). Run 1 `tool install acme/x` (answer `1`): the pin is not installed, so the prompt; the offer of the pin reads the registry list (one GET `/v1/toolchains?after=0`), checks the leaf of log index 10 before the prompt, downloads from `roc-lang/nightlies` with the size of the row; `.talon.json` has `sha256_source` `registry`. Run 2 `tool install acme/y --roc pinned`: no prompt (`fetch_optional!`), the page `after=11` (kept rows), the leaf of index 11, the download | R-T14, R-T16, R-T30, R-NI8, R-DL1, R-DL3, R-CV1, R-LV1, R-LV2, R-SG3, R-IX4, R-NS3, R-RG4, Q647, Q672 | B6 | red (both runs exit 2: the list is the GitHub list, 404) |
| L2 `tool/rd39-tool-update-compiler-logged` (from `tool/tu1-update`, 203 calls) | `tool update foo` (answer `y`: `asked!`, `offer!`) and `tool update bar --yes` (`consent!`, `fetch_optional!`): the pins are not installed. The compiler list is the registry list, log checked (leaf 10 and 11), no GitHub list of `roc-lang/nightlies`. The app lists stay GitHub lists (R-LV1: `tool update` has no registry app list and no app check) | R-T24, R-T25, R-DL1, R-DL3, R-CV1, R-LV1, R-LV2, R-SG3, R-IX4, R-NS3, R-SO15, Q647, Q672 | B6 | red (exit 2 on the first run) |
| L2 `probe/rd40-range-logged` (from `probe/rc25-probe-range-nightly-line`, 85 calls) | `probe json --range --probe-downloads` with a registry: D is read from the registry list (one GET), n09 is installed, n10 is not: phase 2 downloads n10 from the SAME kept list (no second GET), log checked (leaf of index 11) before the lock and the download, then the probe passes: both ends real, exit 0 | R-PB3, R-PB4, R-NI4, R-DL4, R-DL5, R-NS3, R-C7, R-CV1, R-LV1, R-LV2, R-SG3, R-IX4, Q647, Q648, Q672 | B6 | red (exit 2: the list is the GitHub list) |
| L2 `probe/rd41-range-default-down` (from rd40, no registry setting) | Q269d2b-1 (a): the built-in default registry gives no answer (no DNS); a GitHub list of `roc-lang/nightlies` that WOULD answer is in the case. `probe json --range --probe-downloads`: exit 15, the text names `Set TALON_REGISTRY=direct, or registry = "direct" in config.toml` (as `registry/rd36`), one request (the registry), no GitHub request, no probe | R-PB3, R-NS3, R-CV1, R-RG9, R-OUT4, Q647, Q669, Q672, Q269d2b-1 | B6, B9 | red (exit 0: the search runs on the GitHub list) |

Direct guards (no new case, they exist and stay green): `tool/ti3-compiler` run 8 and `tool/ti4-nothing` (`fetch_optional!`/`offer!` of `ToolCompilerFlow`, `TALON_REGISTRY=direct`: the GitHub list, no log call), `tool/tu1-update` (`ToolUpdateFlow`, direct), `probe/pd1-downloads` and `probe/rc25-probe-range-nightly-line` (`ProbeSearch`, direct). No L0 row: the three code changes only pass `list` and `registry` to functions that are tested already (`RocInstall.offer!`, `Nightlies.list_of!`: `registry/rd1`, `rd30`, `rd35`), and no new pure function is needed (no `l0-22` driver was taken).

Mutants: M-a (`ToolCompilerFlow.download!` passes no `registry`): rd38 run 2; M-b (`ToolCompilerFlow.asked!`): rd38 run 1; M-c (`ToolUpdateFlow.consent!`): rd39 run 2; M-d (`ToolUpdateFlow.asked!`): rd39 run 1; M-e (`ProbeSearch.run!` reads `Nightlies.list!`): rd40; M-f (`ProbeSearch.fetch!` without the kept list: a second GET or the GitHub list): rd40; M-g (no log check of the pick: the `checkpoint` and tile lines are missing): rd38, rd39, rd40.

### 10.2 Old tests changed (TW21: each expected file was read)

The cause is the same as in 8.5. A registry run now reads the registry list in `ToolUpdateFlow`, `ToolCompilerFlow` and in `probe --range`. A case with no `TALON_REGISTRY` and no registry in `config.toml` has the built-in default registry (R-RG2), which has no answer in L2. Those cases are cases of the `direct` world.

| Test | Change | State today |
|---|---|---|
| L2 `probe/pc2-range`, `pc3-exclude`, `pc4-range-facts`, `pd1-downloads`, `rc24-probe-range-release`, `rc25-probe-range-nightly-line` | `fx/env`: the line `TALON_REGISTRY=direct`. No expected file changes (the rules text of rc24 and rc25 already says `TALON_REGISTRY=direct`) | green (probe ignores the registry today) |
| L2 `tool/tr1-rebuild`, `tool/tr2-selected` | `fx/env`: the line `TALON_REGISTRY=direct` (`tool rebuild` downloads a compiler through `ToolUpdateFlow.consent!`). No expected file changes | green |
| L2 `probe/ps14-share-after-12` (`config.toml` has a registry) | The GitHub list of `roc-lang/nightlies` (10 nightlies) is now the registry list: `fx/http/127.0.0.1%3A9/v1/toolchains?after=0` has the same 10 rows (tag, size, sha256 and time as the GitHub list; log index 1 to 10, oldest first), the GitHub route is deleted. `expect/calls.log`: the GET of the registry (`toolchains?after=0`, no `Authorization` header: the token goes only to GitHub) in place of the GitHub list; `expect/tree.diff`: the kept `toolchains.json` in place of the GitHub cache page, and `sha256_source` `registry` in the 10 `pinned` rows. Stdout, stderr and exit (12) are unchanged | red (the list is the GitHub list: a 404 now) |

The fixtures: `research/slice-269d2b/gen.py` (`python3 research/slice-269d2b/gen.py [rd38 rd39 rd40 ps14]`). The generator copies an existing direct case, changes it to the registry world, and writes `mk-log.json` (the log leaves) through `tests/tools/mk-log.mjs`.

### 10.3 Proposals (TW24; the code agent may dispute, TW18)

| Item | Proposal |
|---|---|
| The code of the three callers | `ToolCompilerFlow` (`download!`, `asked!`): `registry: First(Err(Unset))` in `RocInstall.fetch_optional!` and `RocInstall.offer!`, as `Proxy.roc:328`: neither step reads the compiler list before (the closure and the app list are not compiler lists). `ToolUpdateFlow` (`consent!`, `asked!`): `First(Err(Unset))` for the first id and `Later(Err(Unset))` for the next ids (R-IX4: one GET for the command; rd39 has one id in each run, so the split is not tested, see 10.5). `ProbeSearch`: a field `list ?: Nightlies.Source` in `ProbeSearch.Run`, `ProbeFlow.ranged!` fills it with `IndexQuery.list_source` (flag `Err(Unset)`, `net.registry`, `config.registry`, `kept: Bool.False`); `run!` reads `Nightlies.list_of!` (no `fall`) for a registry and the old reads for `Direct`; `fetch!` passes the kept form (`kept: True`, `first: False`) to `fetch_optional!`. The prototype (the file `research/slice-269d2b/proto.patch`, 4 files, 121 lines; for rd41 `ProbeSearch.run!` maps the failure with `Registry.no_flag_text`, as `RocInstall.latest!`) bakes the expected files; the code agent may choose another shape if the calls are the same |
| The registry setting of `probe` | `probe --range` takes the setting from `TALON_REGISTRY` and `config.toml` only (no `--registry` flag in this slice; `ProbeFlow` has `registry: Off` today). A `--registry` flag for `probe` is a design change and not in this slice |
| Calls | In a registry run: no `api.github.com/repos/roc-lang/nightlies` request; one `GET /v1/toolchains` for the command (the later reads use the kept file); the log check (`checkpoint`, tile) of the downloaded compiler before the lock; `.talon.json` has `sha256_source` `registry`. The app lists of `tool update` stay GitHub lists |

### 10.4 Questions (TW17: stop until answered)

| Id | Question | Options | Recommendation | Not tested |
|---|---|---|---|---|
| Q269d2b-1 (answered (a), 2026-12-03: rd41) | `probe --range` with the BUILT-IN default registry that does not answer. Today the list is the GitHub list, and the search can download compilers (`--probe-downloads`). Q647 and RQ21 (a) say that a choice of Talon never comes from an unlogged list. The probe search reports a range, but its phase 2 downloads | (a) exit 15, the text of the built-in default names `TALON_REGISTRY=direct` (as `setup`, rd36). (b) the fall back of R-RG9 stays for the list (the note of R-RG9), and phase 2 downloads nothing from it. (c) the fall back stays for both | (a): one rule for all callers of B6, no search over an unlogged list | none (rd41 holds (a)) |
| Q269d2b-2 | Resolution of the old cases: a case of the `direct` world now needs `TALON_REGISTRY=direct` (10.2: 8 cases). Is this the intended reading, that `probe --range` and `tool rebuild` with NO registry setting use the built-in default registry (R-RG2) and not the GitHub list? | (a) yes (Q647, R-CV1, R-NS3 name the probe searches). (b) `probe` with no set registry stays `direct` | (a) | none (10.2 holds (a); with (b) revert the 6 probe lines and ps14 stays) |

### 10.5 Deferred

| Row | Why |
|---|---|
| `probe --range` with a release pin in a registry run (the line filter: `ProbeSearch.run!` reads `list_stable!` for a release pin, 269c2 B9) | `Nightlies.list_of!` gives both lines. The pick of the line for a registry list is in the code of this slice. No case: rd40 has a nightly pin. After the code: `probe/rd41-range-release-registry` from `probe/rc24-probe-range-release`, baked with the prototype |
| `tool update` with 2 ids in one run (First then Later, one GET) | rd39 has one id for each run. After the code: a third run `tool update` with both tools out of date and both pins not installed (one prompt for 2 compilers, one GET) |
| `tool update talon` / `tln x` / `tool install` of a second app after a first download in one run | The same two functions (`ToolCompilerFlow`); no new rule |
| `--offline` for the three callers (the kept rows, R-IX6, no request) | `registry/rd23`-style: after the code |
| (none: Q269d2b-1 is answered and tested by rd41) | |

### 10.6 How the expected files were made

rd38, rd39, rd40, rd41 and ps14 were baked with `UPDATE=1` in a copy of the working tree (`.tmp/wt-269d2b`, the files `cli/`, `bot/`, `packages/`, `scripts/`, `tests/`) where the prototype `research/slice-269d2b/proto.patch` was applied (`research/slice-269d2b/bake.sh <case> ...`; the prototype is NOT in `cli/`). Each file was read against the design and the analog green cases (`tool/ti4-nothing`, `tool/tu1-update`, `probe/rc25-probe-range-nightly-line`, `registry/rd1`): no `/home/` or `/tmp/` path (`research/slice-269d1/clean.sh`), no baked failure, exit 0 in each run. With the prototype: the 3 new cases and ps14 pass, the 8 old cases of 10.2 pass, and `registry/`, `tool/`, `x/`, `channels/`, `gate/`, `logproof/`, `run/`, `share/`, `probe/` give no other failure (the 4 failures of `probe/` are `ps2`, `ps11`, `sf33` and `rd50`, tests of 269d3 for code that is not in the copy). On the code of the tree: rd38, rd39, rd40 and ps14 fail for the right reason (a request to `roc-lang/nightlies`, exit 2), and the 8 old cases pass.

Findings (not tests of a rule, for the review):

| Id | Finding |
|---|---|
| F-D2b-1 | `tool install` that downloads the pin (rd38 run 1: no `default-roc`, the `roc` on `PATH` is the selected compiler, rank 7) writes `default-roc = "<the pin>"` to `config.toml` (R-SO24 sets the default when none is set). The text of `tool/ti4-nothing` says that a selected compiler of rank 7 gives no default. This is the same with `direct` on the code of the tree (a check with a copy of ti4 and the answer `1`): it is not a result of this slice. rd38 holds the behaviour of the code (the expected `tree.diff` has the line). If the text of ti4 is the intended rule, this is a bug of `RocInstall.install_offer!` and rd38 changes |
| F-D2b-2 | The old cases `probe/rc24` and `rc25` have the text `TALON_REGISTRY=direct` in their rules, but their `fx/env` had no such line (they ran with the default registry that `probe` ignored). 10.2 makes the text true |

### 10.7 269d2b code (code agent, 2026-12-03)

| Part | Change |
| --- | --- |
| `ToolCompilerFlow.download!`, `asked!` | `registry: First(Err(Unset))` in `RocInstall.fetch_optional!` and `RocInstall.offer!` (the list of the run, the log check of the pin) |
| `ToolUpdateFlow.consent!`, `asked!` | `First(Err(Unset))` for the first id, `Later(Err(Unset))` for the next ids (R-IX4: one request for the command) |
| `ProbeSearch.Run` | New field `list ?: Nightlies.Source` (left out: `Direct`) |
| `ProbeSearch.run!` | `Direct`: the old reads (`list_stable!` for a release pin, else `list!`). A registry: `Nightlies.list_of!` with `fall: False`; the rows are kept only in the line of the pin (`Pin.same_line` with a release, 10.5 row 1: no case yet). A failure of the built-in default gets `Registry.no_flag_text` (rd41, exit 15); a failure of a set registry is as it is |
| `ProbeSearch.fetch!` | `list` is the kept form of the run's source (`kept: True`, `first: False`): no second request, the log check of each download |
| `ProbeFlow.ranged!` | `list` = `IndexQuery.list_source` (flag `Err(Unset)`, `net.registry`, `config.registry`, `kept: False`) |

Not done (no test, no rule given): a yanked compiler of the registry list is not removed from the phase 2 downloads of `probe --range` (269d1 B11 names the automatic choices; R-NS3 names the probe searches). Proposal: a later row with `Nightlies.not_yanked` on `allowed`. Done later in 10.10 by Q269d2b-3 (b).

Status: `check`, `fmt`, `l0` pass. L2 `tool/`, `probe/`, `registry/`, `x/`, `channels/`, `gate/`, `logproof/`, `run/`, `share/`, `setup/`, `norank/`: all pass (rd38 to rd41, ps14, the 8 cases of 10.2). L3 `tools/`, `ptools/`, `probe/`, `compilers/cl2`, `compilers/px1`, `run/rn1`, `fx/pl1`: pass (`registry/cw6` is skipped by its tag).

Disputes: none.

### Answers 269d3 and 269d2b (the user and the lead, 2026-12-03)

| Id | Answer | By |
| --- | --- | --- |
| Q269d3-1 | (a) The design as it stands: a release fact goes by the tag form `X.Y.Z`, with no check of the list of the run (RQ16 (b), CLI R-SH3 filter 3, Design Q672 (2)). The B10 row of section 2 is older than RQ16 (b); it is not true. | the lead, from the user's RQ16 (b) |
| Q269d3-2 | (b) Over 500 facts, `Publish.facts` keeps all release facts and drops the oldest nightly facts first. The user asked why not split into more requests: a publish is one idempotent request that makes the release (R-PU14), and the cap is the D1 statement size (R-AP46), so a split needs a new registry endpoint. That is a later registry item, not 0.0.2. | the user |
| Q269d3-3 | (b) The human column is `compiler range`. The `--json` member `nightly_range` stays. | the user |
| Q269d2b-1 | (a) `probe --range` with the built-in default registry down: exit 15, the text names `TALON_REGISTRY=direct` (as `setup`, rd36). | the user |
| Q269d2b-2 | (a) With no registry set, `probe --range` and `tool rebuild` use the built-in default registry (Q647, R-CV1, R-NS3). | the user |
| F-D2b-1 | No change: a download sets `default-roc` when none is set (Resolution R-SO15), as in rd38. | the lead |
| `tests/tools/mk-probe-share.sh` | Old reason text in 2 lines. Not editable by the slice agents; the lead asks its owner after 269d3 is green. | the lead |

### 9.7 Answers 269d3 and tests for them (test agent, 2026-12-03)

Q269d3-1 (a), Q269d3-2 (b) and Q269d3-3 (b) are answered (the table "Answers 269d3 and 269d2b" above). Section 9.3 is closed. F-D3-1: the design stands, the tests of 9.1 stay.

| Answer | Test | State |
|---|---|---|
| Q269d3-1 (a) | none new: 9.1 holds it | as before |
| Q269d3-2 (b) | L0 `PublishTest` (new expect, `l0-6`): 3 releases and 499 nightlies are 502 facts: the 3 releases and the 497 newest nightlies go (the list is in text order, releases first), the 2 oldest nightlies stay local, the warning counts 502; 2 releases and 498 nightlies are 500: all go, no warning | red (value: HEAD drops the releases first) |
| Q269d3-3 (b) | L0 `OutdatedTest` (`l0-1`, the table text): the header is `compiler range`; the `--json` `nightly_range` stays (the same expect checks the `data`). L2: the header line of 18 expected stdout files of `outdated/*`, `registry/*` (cv1, pb3, of1, of2, op9, rg9, ap30, su11, yf1), `fetch/fe-flows`, `share/sh51-send-outdated`, `update/sf27-update-twin` | red (text); run: `outdated/od1`, `rc34`, `registry/pb3` fail only on the header |

Changed: the header words only (no other line of any file). The old column text in a comment or a `rules` file is a history word and was not changed. No `outdated` L3 case has the column.

Answers used (the user, 2026-12-03, "Answers 269d3 and 269d2b"): Q269d2b-1 (a): rd41. Q269d2b-2 (a): the 8 `TALON_REGISTRY=direct` edits of 10.2 stand. F-D2b-1: no change (R-SO15), rd38 holds the `default-roc` line.

### 9.8 269d3 code (code agent, 2026-12-03)

Status: code green for 269d3, except one old L2 case (dispute D3-1). No test file was changed (TW18).

| File | Change | B |
|---|---|---|
| `cli/lib/Compiler.roc` | New `Compiler.is_official` (a nightly tag or a release `X.Y.Z`: `kind` is not `Local`). The one test of the tag form for filter 3, R-SM3 row 5 and R-PUB3 (proposal 9.2 "Release test") | B10 |
| `cli/lib/ShareQueue.roc` | Filter 3: `is_official` or a nightly twin, and recorded | B10 |
| `cli/lib/Smoke.roc` | Row 5: `is_official` and recorded (no twin, as before) | B10 |
| `cli/lib/ProbeShare.roc` | `shareable` takes a release. `closure_request`: windows releases (sorted by `PinOrder.by_version`), then plain nightlies, then twins. Reason text of `Compiler` | B10, B12 |
| `cli/lib/ProbeShareFlow.roc` | `recorded!` and the `domain` of `rows` take the releases too | B10 |
| `cli/lib/Publish.roc` | New `Publish.goes` (`is_official` or a listed twin). `facts`: over 500, all releases stay, the oldest nightlies go first (Q269d3-2 (b)). `skipped` text: `a prerelease` | B10, B12 |
| `cli/lib/PublishFlow.roc` | The count `sent` uses `Publish.goes` | B10 |
| `cli/lib/Nightlies.roc`, `Pin.roc`, `Upgrade.roc`, `Help.roc`, `Outdated.roc` | The texts of 9.2, the column `compiler range` (Q269d3-3 (b)) | B12 |

Runs (capped, heavy2): `scripts/test.sh check fmt l0` pass. L2 `probe publish share outdated registry fetch update upgrade help roc resolve norank`: all pass but `publish/sf37-twin-facts`. L3 `compilers/ help/`: 27 pass, `rr19` SKIP (blocked).

Finding (test runs): the two code agents both used `TMPDIR=<wd>/.tmp/tmp`, so the L2 work dirs (`$TMPDIR/talon-l2/<case>`) were the same; 4 probe cases failed at random until I used `TMPDIR=<wd>/.tmp/tmp-d3`. Two agents that run L2 at one time need two TMPDIR values.

#### Disputes (TW18)

| Id | Test | Why | Proposal |
|---|---|---|---|
| D3-1 | L2 `publish/sf37-twin-facts` (slice 277c) | Its 5 stored facts have a release `0.1.0`. The case asserts the old rule (Design Q431): the release fact stays local (`3 facts sent`, `3 of 5`, the body has no `0.1.0`, the note says `a release`). Q672 (2) and RQ16 (b) send a release by the tag form, so the code sends 4 facts. Section 9.5 does not list this case. | Test agent: change the expected files of sf37 only as the rule requires: stdout `4 facts sent`; stderr `note: 4 of 5 facts ... The other 1 are on a compiler that the registry does not take: a prerelease, a link, git or copy build, a user channel build, or a -safe build that the registry list does not have.`; the body of the POST in `calls.log` has `{"error_digest":null,"nightly":"0.1.0","result":"pass","target":"any"}` first. Or replace the release fact in `given/` with `v0.1.0` (as `rl1` home2) to keep `3 of 5`. Also the `rules` text ("the release stay local"). |

### 9.9 Ruling on D3-1 (the lead, 2026-12-03)

The code is right. Under Q672 (2) and RQ16 (b) the stored release fact `0.1.0` of `publish/sf37-twin-facts` goes. The test agent changed the case (the release is NOT swapped for `v0.1.0`): `4 facts sent`; the note `4 of 5 facts for <hash> were sent. The other 1 are on a compiler that the registry does not take: a prerelease, a link, git or copy build, a user channel build, or a -safe build that the registry list does not have.`; `0.1.0` is first in the POST body (text order); the `rules` text says so. Run with the current tree (TMPDIR `.tmp/tmp-t3`): `publish/sf37` passes.

### 10.8 Two more tests (test agent, 2026-12-03, after 10.7)

| Layer | Test | Rules | B | State |
|---|---|---|---|---|
| L2 `probe/rd42-range-line-registry` (from `probe/rc25-probe-range-nightly-line`, 2 runs) | The registry lists BOTH lines (n09, n10, 0.1.0, 0.1.1; all installed, no download, no log key). Run 1 (nightly pin n09): D has the nightlies only: `n09 .. n10`, both ends real, only the 2 nightlies are probed. Run 2 (release pin 0.1.0): D has the releases only: `0.1.0 .. 0.1.1`, only the 2 releases are probed. A mutant with no line filter fails both runs (the 4 compilers are in D, never ordered, Q648) | R-PB3, R-PB4, R-NS2, R-NS3, R-EP11, R-CV1, R-IX4, RQ3 (a), Q648, Q672 | B6 | green (guard: the line filter of 10.7) |
| L2 yank of phase 2 of `probe --range` (name proposed: `probe/rd43-range-yanked`) | NOT written: TW17, Q269d2b-3 | R-NS2, R-C6, D-STOP (d), Q670 | B11 | stopped |

rd42 expected files: baked with `UPDATE=1` in a copy of the current tree (`.tmp/wt-t2b`, no prototype: the code is green) with `research/slice-269d2b/bake.sh` (`WT=` and `TMPDIR=` set), and read: no machine path, both runs exit 0, one GET `toolchains?after=0` in run 1 and one `after=13` (the kept rows) in run 2. The fixtures come from `research/slice-269d2b/gen.py rd42`.

| Id | Question | Options | Recommendation | Not tested |
|---|---|---|---|---|
| Q269d2b-3 | A YANKED compiler of the registry list in `probe --range` (B11, D-STOP (d), R-NS2, R-C6: automatic choices skip a yanked id, a name or a pin can still take it). Phase 2 downloads and probes compilers by itself, so it must skip a yanked one. The design does not say what stays of it in D, the domain of the search, and `ProbeRange` reads a release of D with no real fact as an unknown cell that breaks the contiguity of a range. Example: D = n08 (not installed), n09 (installed, passes), n10 (not installed, YANKED). With n10 in D the upper end of the range is `unknown` (exit 12, "no real fact"); with n10 out of D it is real (exit 0). The same for the print: nothing is printed for the skipped id in any option | (a) The yanked id stays in D and leaves only `askable` (`Nightlies.not_yanked` on `allowed`, the proposal of 10.7): it is never downloaded or probed, its cell stays unknown, a range next to it has an unknown end. (b) The yanked id leaves D too (as if unlisted): the ends next to it are real. (c) As (a), plus a line on stderr that names each skipped yanked id | (a): D is the list as the registry has it (R-C9 spirit: a yank hides a candidate from a choice, it does not erase it), the range stays honest, and no new text is needed | the whole yank row. After the answer: `probe/rd43-range-yanked` (registry list with `yanked: [n10]`; phase 2 downloads n08 only; no download and no probe of n10), red on the code of 10.7, baked with a prototype of `Nightlies.not_yanked` on `allowed` |

### Answer Q269d2b-3 (the user, 2026-12-03)

The user's answer: if exit 12 means that the search ends early, (b); else (a). R-PB4: exit 12 (`budget`) is the code of a search that stopped before it found real ends (the budget is spent, or no download is allowed), and each end that is not a real fact is `unknown`. A yanked id in the window would give that stop on each run, and no later run could clear it. So the answer is (b): a yanked id leaves the search window D in a registry run, and the ends next to it are real.

### 10.9 Yank of phase 2 (test agent, 2026-12-03, after "Answer Q269d2b-3")

| Layer | Test | Rules | B | State |
|---|---|---|---|---|
| L2 `probe/rd43-range-yanked` (from `probe/rd40-range-logged`) | Q269d2b-3 (b): the registry lists n08 (log index 10, not installed), n09 (11, installed) and n10 (12, not installed), and the page has `yanked: [n10]`. json passes on n09 and fails on n08. `probe json --range --probe-downloads`: a yanked id leaves D, so D is n08, n09. Phase 2 downloads n08 (log checked, leaf 10) and probes it (a fail): the range is `n09 .. n09`, both ends real, exit 0. n10 is never downloaded and never probed, and nothing is printed for it | R-PB3, R-PB4, R-NI4, R-DL4, R-NS2, R-NS3, R-C6, R-CV1, R-LV1, R-LV2, R-SG3, R-IX4, R-EC12, Q647, Q670, Q672, Q269d2b-3 (b) | B11 | red (D keeps n10: the range is `n09 .. n10`, the search asks for n10) |

Prototype (`research/slice-269d2b/proto-yank.patch`, one line in the registry branch of `ProbeSearch.run!`): `Nightlies.not_yanked({ releases: <the rows of the line of the pin>, yanked: got.yanked })`. The expected files were baked with it in the copy `.tmp/wt-t2b` and read: exit 0, one GET of the list, the log check and the download of n08 only, 2 probes (n09, n08), no `nightly-2026-10-10` in any call, no machine path. Q269d2b-3 is answered, so the row "stopped" of 10.8 is now written.

### 10.10 269d2b code for Q269d2b-3 (code agent, 2026-12-03)

| Part | Change |
| --- | --- |
| `ProbeSearch.run!` (registry branch) | `Nightlies.not_yanked` with `got.yanked` on the rows of the line of the pin: a yanked id leaves D (Q269d2b-3 (b)), so it is never asked, downloaded or probed. `Direct` is not changed (no yank in the GitHub lists) |

Status: `check` and `fmt` pass. L2 `probe/`, `tool/`, `registry/`, `norank/`: 396 passed, 0 failed (rd42 and rd43 too). `l0`: only `l0-7` fails, on a duplicate name `plain` in `tests/unit/ProbeshareTest.roc` (lines 39 and 292, a test file of 269d3, not this code). Disputes: none.

### 10.10 Two gap cases of the mutation check (test agent, 2026-12-03)

The cases `gap-n3-update-two-yes` and `gap-n4-update-two-ask` of `research/slice-269d2b-revert/gap/cases/tool/` are moved into the suite, with the rules text and the ids changed. They kill the mutants N3, N4 and N5 (`ToolUpdateFlow` reads the list again for the next ids).

| Layer | Test | Rules | B | State |
|---|---|---|---|---|
| L2 `tool/rd44-update-two-yes` | One command `tool update --yes` updates foo and bar (two compilers that are not installed): `consent!` `Download`, `fetch_optional!` for each id. One GET `toolchains?after=0` for the command (the first id `First`, the next id `Later`: the kept rows), the leaves 10 and 11 are checked, both compilers are downloaded, both tools are built | R-T24, R-T25, R-DL1, R-DL3, R-CV1, R-LV1, R-LV2, R-SG3, R-IX4, R-NS3, Q647, Q672 | B6 | green |
| L2 `tool/rd45-update-two-ask` | The same with no `--yes` and the answer `y`: `asked!` offers both ids with one GET, one question for 2 compilers (`Download 2 compilers, 147.3 MB`), then both downloads | same | B6 | green |

The expected files were made by the mutation check on the code of 269d2b. I ran them on the code of the tree (copy `.tmp/wt-t2b`, no prototype): both pass. I read them: exit 0, the lines of both tools, one request to the registry list in each, the checkpoint read once and the tiles once, the kept `toolchains.json` read for the second id, no GitHub list of `roc-lang/nightlies`, no machine path. Mutant N3 or N5 (a second `First`) gives a second `GET`; N4 in `asked!` the same.

## 11. Leaf time fix (found by the nightly smoke test, 2026-12-03)

The nightly run of 6e5f33a2 ran L3 `init/rr18-real-init` with the real 0.1.0 and the live registry: exit 16, `0.1.0 (linux_x86_64): the log of https://registry.roc-talon.org has the time 2026-12-02T18:51:11Z at log index 569, later than the row time 2026-11-30T02:25:48Z`. The registry logs a release after GitHub publishes it, so the leaf time is always later than `published_at`, and the Q269d1-2 (a) time check refuses each real release.

| Id | Question | Answer (the user, 2026-12-03) |
| --- | --- | --- |
| Q269d1-6 (Design Q673) | What does tln do with the leaf time of a release? (a) the age counts from the later of the row time and the leaf time, no stop; (b) the age counts from the leaf time only; (c) drop the time check (RQ24 (a) for the time: only `asset_name` is checked) | (c). This changes the time half of Q269d1-2 (a) and RQ24 (b). The `asset_name` check (exit 16) stays. The age of a release comes from the row `published_at`, as for a nightly. |

Work: tests (rd9-leaf-time-newer and the time rows of ReleasecheckTest change: a later leaf time is good), then code (LogProof.time_check, time_failure and the call in LogCheck go).

### 11.1 Tests (test agent, 2026-12-03)

| Layer | Test | Rules | State today |
|---|---|---|---|
| L2 `registry/rd9-leaf-time-later-ok` (renamed from `rd9-leaf-time-newer`; rules rewritten) | As rd1, but the leaf time (2026-12-05) is later than the row `published_at` (2026-11-30): the install goes on (prompt, download from roc-lang/roc, copies of the log, default), exit 0 | R-LV2, R-LV11, R-SG3, R-AP80, Q647, Q269d1-6 (c) | red: exit 16 `... later than the row time ...` |
| L0 `ReleasecheckTest` (`l0-17`) | The 2 expects of `LogProof.time_check` and `LogProof.time_failure` are removed (the functions go); the header says so. `release_asset` and `asset_check` rows stay | Q269d1-6 (c) | green (9 of 9; the rows are gone, so no test needs the functions) |
| L3 `init/rr18-real-init`, `compilers/rr19-real-0.1.0-pin` | No change of the expected files: they already expect a normal install (the real leaf, index 569, time 2026-12-02T18:51:11Z, is later than the row; TALON_NOW 2026-12-05). A comment in each `cmd` says why this is good. Still `blocked` until the deploy is checked by the lead | R-LV2, R-SG3, Q269d1-6 (c) | not run |
| `rd8-asset-name-differs` | stays (the `asset_name` check, exit 16) | RQ24 (b) name | unchanged |

No other test names the text `later than the row time`. How rd9 was made: baked with `UPDATE=1` on a COPY of the tree outside the repo (`.tmp/proto-269d3`, removed) where the `TimeNewer` branch in `LogCheck.roc` did nothing; the files are those of rd1 run 1 with the later leaf time (read: no machine path, no failure, exit 0). `cli/` was not touched. The code change: remove `LogProof.time_check`, `LogProof.time_failure` and their call in `LogCheck` (with the `times` list that only fed them).

### 11.2 Code (code agent, 2026-12-03)

| Part | Change |
| --- | --- |
| `LogProof.time_check`, `LogProof.time_failure` | Removed (Q269d1-6 (c), Design Q673). `import Clock` of `LogProof` removed (no other use) |
| `LogCheck.compiler!` | Calls `LogCheck.run!` with the check of the row. The list `times` and `run_timed!` are removed (only the time check used them); `prove!` has no `times` parameter. `import PinOrder` of `LogCheck` removed (no other use) |
| Asset name check | Not changed (`Nightlies.asset_check` in `RocInstall.log_check!`, exit 16) |

Status: `check`, `fmt`, `l0` pass. L2 `registry/`, `logproof/`, `norank/`, `setup/`: 307 passed, 0 failed (rd9, rd8, rd1 too). Disputes: none.
