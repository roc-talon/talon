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
