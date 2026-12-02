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
