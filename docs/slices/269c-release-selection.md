# 269c Selection, moves and evidence under two lines (Roc releases, part 3 of 4)

Phase: P2. Status: scope, 2026-12-02. No tests, no code. Needs: 269a2, 269a3, 269b1. Labels and questions: `269a-release-lines-and-ids.md`. Decisions: Q648, Q649, Q650.

## 1. Rules

R-NS1, R-NS3, R-NS7 (DESIGN: replaced by Q648), R-RU1, R-RU2, R-RR1, R-SO4, R-SO6, R-SO24, R-SO19, R-ST16, R-SP12, R-UP1, R-RP2, R-U5, R-T17, R-SC (steps), R-EF1, R-AP60, R-AP74, R-CH15 (model: a move stays in its channel).

## 2. Parts and behaviours

| Part | # | Behaviour | Rule | Finding | Start | Size |
| --- | --- | --- | --- | --- | --- | --- |
| 269c1 | B1 | `tln roc update` with a default in a line: the newest allowed compiler of that line. An older or equal result: no move, the note `<id> is the newest` with the default, and the project hint is not printed | R-RU2, Q648 | F4 | NOW | M |
| 269c1 | B2 | `roc update nightly` is named, so it installs the newest nightly. The default is in the release line: it does not move (as R-CH15 (1)), and a note says `tln roc default <id>` | Q648, R-CH15 | F4 | DESIGN; `stable`: RQ4 | S |
| 269c1 | B3 | `roc update` with no default | R-RU1 | | RQ1, RQ3 | S |
| 269c1 | B4 | Steps `@-N`, `@+N` count in the line of the base compiler | R-SC, Q648 | F8 | NOW with a base; RQ3 with none | S |
| 269c1 | B5 | `roc remove` of the default: the new default (R-RR1) | R-RR1 | | RQ1 (d) | S |
| 269c2 | B6 | `upgrade`, `upgrade roc`: the domain is the line of the held compiler H. Never below H, also when H is not in the list (a release by version, a nightly by date) | R-UP1, R-SP12, Q648 | F5 | NOW | M |
| 269c2 | B7 | `unify` of member pins in one line: the newer (releases by version, with `times` empty too). Two lines: | | F5 | NOW one line; RQ7 two | S |
| 269c2 | B8 | `Pin.gate`, `Pin.outside`, `--frozen`: a pin against a range. A pin of the other line than `>=`: outside (exit 10, `--frozen` 14) | R-RP2 | F9 | RQ2 | S |
| 269c2 | B9 | Probe compilers (R-NS3 searches: `probe --range`, ladder neighbours, optional downloads, R-T17 tool order): only the line of the held compiler or of the pin; no release or nightly of the other line is downloaded | Q648 | F5, F13 | NOW | M |
| 269c2 | B10 | Windows: `ClosureRequest` ends are in the line of H; the other line has no part. With D-LINE a window with both ends in one line is exact. Until 269d, a release end is "missing end" (R-AP60): more facts, no wrong fact | R-AP60, R-AP74 | F10 | NOW | S |
| 269c2 | B11 | Rank 2 facts on a held release (`published_at: 0` callers: `Ladder`, `EvidenceFlow`, `InstallFlow`, `PickLoop`, `ProbeRange`, `ShareHook`): by 269a3 a release needs no date, so the 0 no longer loses rows. Check each caller | R-EF1 | F18 | NOW (after 269a3) | S |
| 269c3 | B12 | Newest installed: the proxy (R-SO24), `setup` (R-ST16), `tool install`, the unpack compiler, the fetch compiler, `probe`: one pure function for all six, with `times` | R-SO24, R-SO6 | F13 | RQ1 | M |
| 269c3 | B13 | `[toolchain] roc = "*"`, `>=`, no range at rank 4 | R-NS7, R-SO4 | F9 | RQ2 | M |
| 269c3 | B14 | `outdated`, `why`: the column counts the line of the held compiler only; a newer compiler of the other line is not "outdated" | Q648 | F25 | NOW | S |

Crossing (Q648): only when the user names a compiler. These name: an id argument, a line word (`nightly`, and `stable` by RQ4), `roc use`, `roc default`, a changed pin, range or `.roc-version`. These do not: `update`, `upgrade`, `init` in a project that has a pin, `setup` with a default, `verify`, `roc remove`.

Text (proposed, TW24): B1 `0.1.0 is the newest release`; for a nightly the text of today. Text when a newer compiler is only in the other line: none (silence). B2 note: `the default stays 0.1.0 (a release). To use the nightly, run: tln roc default <id>`.

## 3. Tests (red first)

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `ManageTest`: update table (default release or nightly; newest of its line older, same, newer, none; list with only the other line) | R-RU2 |
| L0 | `NightlyPlanTest`, `LagsTest`: H a release in the list, H a release not in the list, H a nightly, both lines in D | R-UP1 |
| L0 | `ClosurerequestTest`, `OutdatedTest`, `EvidenceTest` | R-AP74, B11, B14 |
| L2 | `roc/rs1-update-stays-in-line`: default `0.1.0`, list has newer nightlies and no newer release: no download, `config.toml` the same. Red now: moves to the nightly | F4 |
| L2 | `roc/rs2-update-release`: 0.1.1 in the registry list and old enough: installed, default moves. `rs3`: 0.1.1 is younger than 2 days: no move | R-RU1 |
| L2 | `roc/rs4-update-nightly-default`: default nightly, list has 0.1.0: newest nightly, never 0.1.0 | Q648 |
| L2 | `upgrade/rs5-upgrade-roc-release`: pin 0.1.0, D has nightlies: no move, exit 0; with 0.1.1: moves there; `0.1.5` published after `0.2.0`: no move down | F5 |
| L2 | `upgrade/rs6-upgrade-nightly-with-release`: pin nightly, D has 0.1.0: moves to a nightly only | F5 |
| L2 | `update/rs7-update-held-release`, `outdated/rs8-release`: packages move on evidence of the held release; no bot row of a nightly counts | Q648 |
| L2 | `evidence` in `add/rs9-add-held-release`: facts on neighbours in the other line do not count; the unit probe runs | F11, F12 |
| L2 | `roc/rs10-steps`: `@-1` of 0.1.1 is 0.1.0; `@-1` of 0.1.0 is an error, not a nightly | F8 |
| L2 | `roc/rs11-frozen-outside` (pin against `>=` of the other line) | F9 |
| L2 | `proxy/rs12-newest-installed`, `setup/rs13-first-default-both`, `tool/rs14-tool-order` | F13, RQ1 |
| L2 | `probe/rs15-range-release`: `probe --range ^0.1` with releases; no nightly run | R-NS3 |
| L3 | `compilers/rs16-update-line` (fake server) | F4 |

## 4. Old tests that assert the old rule

| Test | Old assertion | Why |
| --- | --- | --- |
| `ManageTest.roc:369`, `ChanneldefaultTest.roc:43` | `roc update` moves a release default to any nightly | B1 |
| `ManageTest.roc:250-281` | R-RR1 with one date order | RQ1 (d) |
| `ToolCompilerTest.roc:50-51` | A release is always tried last | B9, B12 |
| `ToolchainTest.roc:396-421`, `ChannelswitchTest.roc:21-25` | `range_pick` of a mixed list by one order | 269a2, RQ2 |
| `CompilerTest.roc:155-171` | Rank 4 picks the newest of both kinds | RQ1, RQ2 |
| `ClosurerequestTest.roc:98-141` | The list has nightlies only | B10: new rows; the old stay |
| `ManageTest`, `RocUpdateHintTest`, L2 `roc/up1-update`, `up3-project-hint` | `is the newest` for a nightly | Text for a release is new; the nightly text stays |
| `OutdatedTest` (column `nightly range`) | Word | 269d3 only |

## 5. Mutation targets

| # | Mutant | Must fail |
| --- | --- | --- |
| M1 | No order test in the default move | rs1 |
| M2 | The domain of `upgrade roc` is both lines | rs5, rs6 |
| M3 | H not in the list is "oldest" | `NightlyPlanTest` |
| M4 | Steps over the whole list | rs10 |
| M5 | A neighbour of the other line is probed or inferred | rs9 |
| M6 | `outdated` counts the other line | rs8 |
| M7 | `published_at` 0 loses a row of a held release | `EvidenceTest` |

## 6. Size and start

269c1 M (250), 269c2 L (400), 269c3 M (250).

| Can start now (after 269a2, 269a3) | Waits |
| --- | --- |
| B1, B4 (with a base), B6, B7 (one line), B9, B10, B11, B14 | B2: the design text of R-RU2. B3, B5, B8, B12, B13: RQ1, RQ2, RQ3, RQ4, RQ7 |

v0.0.1 users: no effect (269a section 7). They keep F4 and F5: `roc update` moves a 0.1.0 default to a nightly.

## 269c1 tests

Status: tests, red, for review (test agent, 2026-12-02). No code was changed. Scope: B1 to B5. Questions: Q269c1-1 to Q269c1-3 were answered by the user (section "Answers 269c1", all (a)); the tests follow the answers. The final rule text of Q648 is not written in the design yet, so the tests name R-RU1, R-RU2, R-SL7, R-RR1 and say Q648 in a comment.

### Scope of each row

| # | Behaviour | State | Tests |
| --- | --- | --- | --- |
| B1 | `roc update`: stay in the line, never move back | Tested. The hint stays (Q269c1-1 (a)): guard rc10 | L0 `line_step`; L2 rc1 to rc4, rc6 |
| B2 | `roc update nightly` / `stable` with the default in the other line (Q269c1-2 (a)) | Tested: install the newest of the named line, the default stays, a note | L0 `line_note`; L2 rc9; rc5 (guard) |
| B3 | `roc update` with no default | Tested (RQ1 (a), RQ3 (a)) | L0 `line_step` rows 1 and 2; L2 rc6 run 2 |
| B4 | Steps `@-N`, `@+N` in the line of the base | Tested with a base. With no base: RQ3 (a) says RQ1; the pure rows `NoBase` stay as today | L0 `Nightlies.pick` (42 rows); L2 rc7 |
| B5 | `roc remove` of the default | The pure rows are in `ManageTest` (269a2, RQ1 (d)). L2 guard for the whole command | L2 rc8 |

### Tests

| Layer | Test | Rules | State today |
| --- | --- | --- | --- |
| L0 | `tests/unit/SelectionLineTest.roc` (driver `tests/unit/l0-13.roc`), expect 1: `ManageUpdate.line_step`, 17 rows: no default; newer, same, older nightly; newer, same, older release; version order (0.1.10 after 0.1.9); a later date is no order (0.1.5 against 0.2.0); the other line; `git-`, `link-`, `copy-` defaults | R-RU1 R-RU2 Q648 B1 B3 | red (the function is missing: compile error) |
| L0 | same file, expect 2: `update_report` text for a release and a nightly with `default: Same` | R-RU1 B1 | green (guard) |
| L0 | same file, expect 3: `Nightlies.pick` with a step and a mixed `auto`, 14 rows in 3 orders of `auto`: `@-1` of 0.1.1 is 0.1.0; `@-1` of 0.1.0 and `@+1` of the newest release are `OutOfRange`; the oldest and the newest nightly give `OutOfRange`, never a release; a nightly step in nightlies; `BaseNotListed`, `NoBase` stay | R-SL7 R-NS1 Q648 RQ3 B4 | red (a value: the step counts over the whole `auto`) |
| L2 | `roc/rc1-update-release-newest`: default 0.1.0, 0.1.1 is younger than 2 days, newer nightlies: `0.1.0 is the newest`, no download | R-RU1 R-RU2 R-C7 Q648 B1 | green (guard) |
| L2 | `roc/rc2-update-no-release-list`: default 0.1.0, the release list answers 500 (D7 (a)): no move into the nightly | R-RU1 R-RU2 Q648 B1 (F4, M1) | red: installs the nightly and moves the default |
| L2 | `roc/rc3-update-never-back`: default 0.1.5 (not in the list), list has 0.1.1: `0.1.5 is the newest` | R-RU1 R-RU2 Q648 B1 (F4, F5, M1) | red: installs 0.1.1 and moves back |
| L2 | `roc/rc4-update-nightly-never-back`: nightly default newer than the whole list | R-RU1 R-RU2 Q648 B1 (M1) | red: installs the older nightly and moves back |
| L2 | `roc/rc5-update-nightly-default`: nightly default, 0.1.0 in roc-lang/roc: no request to the release list, `<nightly> is the newest` | R-RU1 R-RU2 Q648 B2 | green (guard) |
| L2 | `roc/rc6-update-release-moves`: run 1 default 0.1.0, 0.1.1 old enough: installed, default moves. Run 2 no default, nothing installed: the newest release first | R-RU1 R-RU2 R-SO15 R-C7 RQ1 (a) RQ3 (a) B1 B3 | green (guard, slice 269b1 does it in `direct`) |
| L2 | `roc/rc7-steps-in-line`: 4 runs in 4 homes: `@-1` of 0.1.1 is 0.1.0 (installed), `@+1` of 0.1.1 is exit 2, `@-1` of 0.1.0 is exit 2, `@+1` of 0.1.0 is 0.1.1 | R-SL7 Q648 RQ3 B4 (F8, M4) | red: `0.1.1 is not in the list of compilers, so a relative step has no start` |
| L2 | `roc/rc8-remove-default-in-line`: default 0.1.1 removed, 0.1.0 and a nightly installed: the default is 0.1.0 | R-RR1 R-RR2 R-SO24 RQ1 (d) B5 | green (guard) |

`TALON_REGISTRY=direct` for all L2 cases: the registry release rows are 269d1. The fixtures are made by `research/slice-269c1/mk-cases.sh`. The tree diff covers `home/` only, so rc7 (4 homes) and rc6 run 2 show their effects in `calls.log`.

The Fx calls of the red cases (rc2, rc3, rc4, rc7) are a proposal (TW24): the calls of today up to the end of the list read and the `compat.db` pins, then the decision, with no lock, no download and no write. rc3 ends as rc1 (the project walk), rc4 ends as rc5. rc7 has no walk after the answer. If the code agent needs another order, it writes a dispute.

### New signatures

| Signature | Meaning |
| --- | --- |
| `ManageUpdate.line_step : { default : Try(Str, [Unset]), id : Str, times : List({ id : Str, published_at : U64 }) } -> [Take, Newest(Str)]` | `id` is the newest allowed compiler of the line of the default, as the pick of `@latest` gives it. `Take`: install `id` when it is missing, and go on with the move of `Manage.update_move_to`. `Newest(default)`: no install, no move, the text `<default> is the newest`. `Newest` only when the default has a line (`Pin.line` is `Nightly` or `Stable`) and `Pin.order` of `id` against the default is not `After` (`Before`, `Same`, `Apart`). No default, or a default of no line (`git-`, `link-`, `copy-`, a user build): `Take` |
| `Nightlies.pick` with a step (no new signature) | The domain of `@-N` and `@+N` is the ids of `auto` that have the line of `base` (`Pin.line`), in the order of `auto` for that line (oldest first). A step that leaves it is `OutOfRange`. The relative order of the 2 lines in `auto` does not matter |
| Flow (no new signature) | The release list is read also for a step (today only for `@latest`, `Nightlies.reads_releases`). The check `line_step` runs between the pick and the install |

### Output (proposed, TW24)

| Case | Text |
| --- | --- |
| `Newest(default)`, a release | `0.1.0 is the newest` on stdout, nothing else. Same form as the nightly text of today |
| `--json` of `Newest(default)` | `data.id` is the default, `installed` false, `previous` the default, `changed` false, `path` the install dir of the default. Not tested (no `--json` run) |
| A release list that cannot be read | The note of slice 269b1 stays on stderr, also when nothing is installed (rc2) |
| An error of a step | `no compiler is 1 step older than 0.1.0`, `no compiler is 1 step newer than 0.1.1` (kind `usage`, exit 2: the text of `Nightlies.failure`) |
| Text when a newer compiler is only in the other line | None (silence), as the scope text says |

### Added after the answers (test agent, 2026-12-02)

| Layer | Test | Rules | State today |
| --- | --- | --- | --- |
| L0 | `SelectionLineTest` expect 1: 3 rows more (Q269c1-3): a prerelease default gives `Take` for a release, a newer release and a nightly | R-RU2 Q648 Q269c1-3 | red (with `line_step`) |
| L0 | `SelectionLineTest` expect 4: `ManageUpdate.line_note`, 7 rows: release default with a nightly, nightly default with a release, prerelease default with a nightly give the note; 2 nightlies, 2 releases, `link-`, `git-` defaults give `Err(None)` | R-RU2 R-CH15 Q648 Q269c1-2 B2 | red (function missing) |
| L2 | `roc/rc9-update-named-other-line`: run 1 `roc update nightly` with default 0.1.0: the nightly is installed, the default stays, the note. Run 2 `roc update stable` with the newest nightly as default: 0.1.1 is installed, the default stays, the note | R-RU1 R-RU2 R-CH15 Q648 RQ4 (a) Q269c1-2 B2 | red: run 1 moves the default; run 2 is exit 2 (`stable is a reserved channel name`) |
| L2 | `roc/rc10-update-newest-hint`: default 0.1.0 is the newest release, the project pins a nightly: `0.1.0 is the newest` and the hint line A | R-RU1 R-RU5 Q648 Q269c1-1 B1 | green (guard) |

New signature: `ManageUpdate.line_note : { default : Str, id : Str } -> Try(Str, [None])`. `Ok(note)` only when the default and `id` are in different lines (`Pin.line` `Nightly` or `Stable`; a prerelease is `Stable`). Same line, or a default with no line: `Err(None)` (then `Manage.update_move_to` decides). The flow: a named line (`nightly`, `stable`) installs the newest allowed compiler of that line (the list of that line is read), and when `line_note` gives a note, the default is not written. `stable` is not a reserved-name error any more for `roc update` (RQ4 (a)).

Output (proposed, TW24), after the line `installed <id>` or `<id> is the newest`:

| Default | Text |
| --- | --- |
| A release (or prerelease) | `note: the default compiler <default> is a release, so it stays. To use <id>, run: tln roc default <id>` |
| A nightly | `note: the default compiler <default> is a nightly, so it stays. To use <id>, run: tln roc default <id>` |

`--json`: `changed` false, `previous` the default. The `data` is not tested here. Project hint: as today (rc10 shows it stays; the case rc9 has no project).

### Note for TalonRegistry: text for R-RU2 (and R-RU1, R-CH15) in the design

Not written into DESIGN by the test agent. Proposed text:

| Rule | New text |
| --- | --- |
| R-RU1 | Replace "the newest nightly" by: the newest allowed compiler of the line of the default (Q648). A default in a line is never moved back, and never into the other line: when the newest allowed compiler of that line is older than the default, equal to it, or when the line has none, nothing is installed and the text is `<default> is the newest`. With no default, the release line comes first (RQ1 (a), RQ3 (a)). A line word names a line: `tln roc update nightly` installs the newest allowed nightly, `tln roc update stable` the newest allowed release (RQ4 (a)) |
| R-RU2 | The default moves to the new compiler when the default is a nightly, a release, a prerelease or not set, and the new compiler is in the line of the default (or no default is set) and is newer. A default in the other line than a named `nightly` or `stable` stays, and a note names `tln roc default <id>` (as R-CH15 (1) for a user channel). `git-*`, `link-*`, `copy-*` stay as today. A prerelease default moves (Q269c1-3) |
| R-RU5 | The hint stays on `<id> is the newest` (Q269c1-1). No hint only when there is no project |

### Questions of the first round (answered)

The questions are for the user. They are not yet in Design 9 (Open): the test agent does not edit `DESIGN*.md`.

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q269c1-1 | B1 says: for an older or equal result the project hint is not printed. R-RU5 and the cases `roc/up1-update` runs 2 and 3, `roc/up3-project-hint` runs 2 to 8 and the L3 case `compilers/ru1-update` print the hint when the result is `<id> is the newest` (default `Same`). Which one holds? | (a) B1: no hint when nothing moves and nothing is installed. Then those runs change (the hint line goes). (b) R-RU5 as written: the hint is printed in each case that has a pin that is not the id | (b): the hint is about the project, not about the move. No test asserts either today for a release |
| Q269c1-2 | B2: `roc update nightly` (and `stable`, RQ4 (a)) when the default is in the other line. R-RU2 says the default moves to the new compiler when it is a release. B2 and R-CH15 (1) say it stays, with a note. The "Crossing" list of this file says a line word names a compiler. Does the default move? | (a) it stays, the note `the default stays 0.1.0 (a release). To use the nightly, run: tln roc default <id>`. (b) it moves: a line word is the name that Q648 asks for | (a), as B2 and as for a user channel. Needs the new text of R-RU2 in the design |
| Q269c1-3 | A prerelease default (`0.1.0-RC2`) has no order against any id (`Apart`). `roc update` with it: stay (`Newest`) or move to the newest release? | (a) move: a prerelease is a pin that can be named, never a base of "never back" (`line_step` gives `Take`). (b) stay | (a) |

### Deferred rows

| Row | Waits for |
| --- | --- |
| `rs1`, `rs2`, `rs3`, `rs4` of section 3 in registry mode (a registry list with release rows, 0.1.1 "in the registry list") | 269d1 (registry release rows). The pure decision and the `direct` flow are tested here (rc1 to rc6) |
| `registry/...` variant of rc2 (a registry list with nightlies only and a release default) | 269d1: it needs the registry fixtures with the log proofs; the pure path is the same as rc2 |
| L3 `compilers/rs16-update-line` | Not written. It adds nothing to rc1 to rc4 except the real Fx; the verify step may add it |
| `--json` run of `Newest(default)` | The `data` fields are a proposal; a human accepts them first |

B6 to B14 are 269c2 and 269c3.

### Old row -> new row

| Old test | Old assertion | New row |
| --- | --- | --- |
| `ChanneldefaultTest.roc:43` (`a release default, a nightly` is `Move`), `ManageTest.roc` `update_move` rows | `Manage.update_move_to` moves a release default to a nightly | STAYS. The function decides only by the kind of the default (user channel, local build). It is called only after `line_step` gave `Take`, so a release default never reaches it with a nightly. The new rows are `SelectionLineTest` expect 1, rows "a release default, a nightly pick" and "a nightly default, a release pick". The comment of the old row says "the rules of today": the code agent may add the words `after line_step` (a comment is not a test change; if a row must change, write a dispute) |
| `ManageTest.roc:250-281` | R-RR1 with one date order | Changed in 269a2 (`Slice 269a2 (RQ1, R-RR1)`). rc8 is the whole-command guard |
| `Nightlies.pick` rows in `NightliesTest` / `ManageTest` (`pick` over one `ids` list, steps by position) | A step counts over `auto` | STAY: these lists have one line. The rows with 2 lines are `SelectionLineTest` expect 3 |
| `roc/up1-update` runs 2, 3, 8; `roc/up3-project-hint`; L3 `compilers/ru1-update` | `<id> is the newest` with the project hint | NOT changed (Q269c1-1 (a): the hint stays). Guard under two lines: rc10 |
| `ToolCompilerTest.roc:50-51`, `ToolchainTest.roc:396-421`, `ChannelswitchTest.roc:21-25`, `CompilerTest.roc:155-171` | See section 4 | 269c3 (B9, B12), not in this part |

No old test file was changed in 269c1.

### Verify results (test agent)

| Run | Result |
| --- | --- |
| `roc test tests/unit/l0-13.roc` | 4 tests: 1 passed (guard), 1 failed (`Nightlies.pick`, a value), 2 compile errors (`line_step`, `line_note` are missing) |
| `tests/commands/run.sh roc/rc` | 10 cases: rc1, rc5, rc6, rc8, rc10 pass (guards). rc2, rc3, rc4, rc7, rc9 fail, for the reason in the table: stdout, stderr and Fx calls from the decision on. The calls before the decision match |
| `MISSING=1 scripts/rules.sh R-RU R-RR R-SL R-NS R-CH` | Empty (no rule of these groups is without a test) |
| Revert check (TW12) | Not run (the code agent's step). Mutants M1 (rc2, rc3, rc4), M4 (rc7 and the `Nightlies.pick` expect) |

### Answers 269c1 (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q269c1-1 | (a) Keep the project hint on `<id> is the newest` (R-RU5, up1, up3, ru1 unchanged). Row B1 changes: no hint only when there is no project |
| Q269c1-2 | (a) `roc update nightly` / `stable` with the default in the other line: install the newest of the named line, the default stays, a note names `tln roc default <id>` (B2, R-CH15 (1)). R-RU2 needs this design text |
| Q269c1-3 | (a) A prerelease default moves: `line_step` gives `Take` for it |

### 269c1 code

Status: code done (code agent, 2026-12-02). It replaces the paused status. No test was changed.

| File | Functions |
| --- | --- |
| `cli/lib/ManageUpdate.roc` | New `line_step`, `line_note` (and `other_line_note`). `stay_note` gives the `line_note` text first. `update_name` takes `stable` (RQ4 (a)). Import `PinOrder` |
| `cli/lib/Nightlies.roc` | `step_from`: a step counts only over the ids of `auto` in the line of the base (B4). Doc rows of `pick` and `OutOfRange` |
| `cli/lib/RocInstall.roc` | `offer_noted!` is now `offer_line!(fx, run, Any)`. New `offer_line!` with `[Any, Stable]`: `Stable` reads the release list for any default and keeps only release ids in `auto`. The release list is also read for a step `@-N`, `@+N` when the base is a release. With no base, a step stays as before (`roc/bs2-no-pin`) |
| `cli/lib/RocManage.roc` | `update_flow!` with `update_fetch!` (the check between the pick and the install, `Kept(default)`: no install, no move), new `line_word`, `update_check`. `moved_default!` has `word`: a line word with the default in the other line gives `Stay(default)` and the `line_note` text. Table row 3b |

Known limit: `update_check` gives `line_step` `times: []`, so 2 nightlies of one day have the order of the tag text.

| Run | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| `roc test tests/unit/l0-1.roc` to `l0-13.roc` | all pass (l0-13: 4 of 4) |
| L2 `roc/ channels/ update/ proxy/ consent/ registry/` | 393 pass, 2 fail: `registry/sf23-verify-closure-twin` (277b2, red on purpose, not 269c1), `roc/rc7-steps-in-line` (dispute D1) |
| L3 `compilers/ru1-update`, `compilers/ru2-exclude-age` | 2 pass |

Disputes:

| Id | Test | Rule | Why |
| --- | --- | --- | --- |
| D1 | `roc/rc7-steps-in-line`, `expect/calls.log`, runs 1 and 4 | R-SO15, `RocInstall` table step 12 | The step itself is right: the stdout, the stderr and the exit codes match (`0.1.0 is already installed`, `0.1.1 is already installed`, exit 2 twice). Only 3 Fx calls are missing from the expectation: `lock`, `read_files` and `unlock` of `config.toml` after the list. `roc install` of an installed pick (`Present`) always runs `set_default!` under the lock of `config.toml` (R-SO15, step 12 of the table). It makes no write, because the default is set. The green case `roc/bs2-no-pin` run 1 (a nightly `@-1` that is installed, with a default set) has the same 3 calls. Proposal: the test agent adds the 3 lines at the end of runs 1 and 4 (`UPDATE=1` gives them) |

### Rulings on 269c1 code (the lead, 2026-12-02)

| Id | Ruling |
| --- | --- |
| D1 | Code is right. `roc/rc7-steps-in-line` runs 1 and 4 expect the `lock`, `read_files`, `unlock` of `config.toml` of R-SO15 (step 12 of the `RocInstall` table), as `roc/bs2-no-pin` run 1 |
| Known limit | Not accepted. `update_check` must give `line_step` the publish times of the list rows, so 2 nightlies of the same day are ordered by time (Q648, as `Pin.order`). Test agent: a red test (L0 `line_step` rows with `times`, and an L2 run of `roc update` with 2 nightlies of the same day whose sha text order and time order disagree). Code agent: pass the times |

### Added after the rulings (test agent, 2026-12-02)

| Layer | Test | Rules | State |
| --- | --- | --- | --- |
| L2 | `roc/rc7-steps-in-line`: re-baked (D1): runs 1 and 4 now have the `lock`, `read_files`, `unlock` of `config.toml` (R-SO15). Only those 6 lines changed | R-SL7 R-SO15 Q648 | green with the code |
| L0 | `SelectionLineTest` expect 5: `line_step` with `times`, 2 nightlies of one day, sha text order against time order, 4 rows | Q648 R-RU1 Q671 | green (`line_step` reads `times`; a guard) |
| L2 | `roc/rc11-update-same-day`: default `nightly-2026-10-18-aaaaaaa` (15:00), `fffffff` at 10:00: `<default> is the newest` | Q648 R-RU1 Q671 | green (guard: the pick is the default) |
| L2 | `roc/rc12-update-same-day-moves`: the mirror. Default `fffffff` (10:00), `aaaaaaa` published 15:00: installed, the default moves | Q648 R-RU1 Q671 | red: `update_check` gives `times: []`, so `fffffff` is later by text than the pick and the result is `Newest` |

The case rc11 as the lead described it cannot be red: the pick is the default, whatever `times` is. The red run is rc12 (default later by text, earlier by time).

### 269c1 code, after the rulings (code agent, 2026-12-02)

`update_check` now gives `line_step` the `published_at` of the list rows: `RocInstall.offer_line!` returns `times` (the rows of `found.releases`; `[]` for an installed text and a named offer, `no_times`). `offer_noted!` keeps its old result. `update_fetch!` passes `noted.times` to the check.

| Run | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| l0 drivers | all pass (l0-13: 5 of 5). l0-14 fails: 277b2, left out. l0-12 passes |
| L2 `roc/ channels/ update/` | 144 pass, 2 fail: `update/sf27-update-twin` (277b2, left out), `roc/rc12-update-same-day-moves` (D2) |
| L3 `compilers/ru1-update`, `compilers/ru2-exclude-age` | 2 pass |

| Id | Test | Rule | Why |
| --- | --- | --- | --- |
| D2 | `roc/rc12-update-same-day-moves`, `expect/tree.diff`, `home/.cache/roc/talon/compat.tsv` | Q648 (none for the row order) | The decision is right: stdout, stderr, exit and `calls.log` match (`aaaaaaa` is installed and the default moves). Only the order of the 2 `pinned` rows in `compat.tsv` differs. The expectation has `fffffff` first, and the run writes `aaaaaaa` first. The list fixture is the same as in `roc/rc11-update-same-day` (`aaaaaaa` 15:00 first, `fffffff` 10:00), and rc11 expects `aaaaaaa` first. The rows come from `Facts.pin_all!` in the order of the list, before the decision, and 269c1 did not change that code. Proposal: re-bake rc12 with `UPDATE=1`, and check that only these 2 lines change |

D2 ruled for the code; rc12 re-baked (the 2 `pinned` rows of `compat.tsv` follow the list order, as in rc11).
