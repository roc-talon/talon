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

## 269c2 tests

Status: tests, red, for review (test agent, 2026-12-02). No code was changed. Scope: B6 to B11. Rules: R-UP1, R-SP12, R-SP9, R-UP6, R-NS3, R-NS7, R-C9, R-WS4, R-RP1, R-RP2, R-LF1, R-AP16, R-AP60, R-AP74, R-EF1, R-PB3, Q648, RQ2 (a) and (c), RQ7 (a). The final rule text of Q648 is not in the design, so the tests say Q648 in a comment.
Fixtures: `research/slice-269c2/mk-cases.sh` (the given and fx trees), `mk-expect-rc20.py` and `mk-expect-rc24.py` (the expected files of the 2 red cases that no code gives yet). The red expected files of rc22 were baked from a worktree of HEAD with a throw-away patch of `NightlyPlan.roc` and `Pin.roc` (the same patch makes all new L0 rows pass: it was removed). `TALON_REGISTRY=direct` for all L2 cases.

### Scope of each row

| # | Behaviour | State | Tests |
| --- | --- | --- | --- |
| B6 | `upgrade`, `upgrade roc`: the domain is the line of H, never below H | Tested | L0 `NightlyplanTest` (4 new expects); `UpgradeTest` (guard); L2 rc20, rc21 |
| B7 | `unify`: one line the newer, two lines a conflict (RQ7 (a)) | Tested | L0 `NightlyplanTest` (unify), `PinTest` (`Pin.decide`); L2 rc22 |
| B8 | A pin against a `>=` of the other line is outside (RQ2 (c)) | Guards only (the code has it since 269a2) | L0 `PinTest`; L2 rc23 |
| B9 | Probes: only the line of H or of the pin | `upgrade` (askable, optional) and `probe --range` tested. R-T17 tool order: question Q269c2-1 | L0 `NightlyplanTest` (optional, movable); L2 rc24, rc25 |
| B10 | `ClosureRequest` ends in the line of H | Tested with release rows. Release end with nightly rows only: question Q269c2-2 | L0 `LineWindowTest` (driver l0-16) |
| B11 | Rank 2 facts of a held release at `published_at: 0` | Guards (269a3 did the work; the callers are listed below) | L0 `MatrixTest` |

### Tests

| Layer | Test | Rules | State today |
| --- | --- | --- | --- |
| L0 | `NightlyplanTest` expect "B6, R-UP1": `NightlyPlan.pick`, 17 rows, a world of 6 nightlies and 5 releases. H a nightly: N is the newest allowed nightly, askable and domain are nightlies. H a release: the same for releases, by version. H not in the list: above all (`0.1.5`) and below all (`0.0.9`, M3). A list with one line only. `>=` and a semver range (RQ2 (c)): no N for the other line. `*`, `nightly = false`: guards | R-UP1 R-SP12 R-UP6 R-NS3 R-NS7 R-C9 Q648 RQ2 | red (a value: N is the newest by date across the lines) |
| L0 | same file, expect "B6, F5": a version is not a date. `0.1.5` published after `0.2.0`: H `0.2.0` has no move down, H `0.1.5` moves up. `0.1.10` after `0.1.9` | R-UP1 Q648 | red (value) |
| L0 | same file, expect "B6, B9": `NightlyPlan.optional` (4 rows) and `movable` (3 rows) in the line of H | R-UP6 R-DL2 R-DL6 R-RP4 R-SP23 R-NS3 | red (value) |
| L0 | same file, expect "B7": `NightlyPlan.unify`, 8 rows. 2 releases, `0.1.9` and `0.1.10`: the newer (guard). A nightly and a release, with 3 members, a member with no pin: no unify (`differ` false, rows stay) | R-WS4 R-RP1 R-SP12 Q648 RQ7 | red (value, 4 of 8 rows) |
| L0 | `PinTest` expect "RQ7 (a)": `Pin.decide`, 11 rows. 2 lines: kind `no_tuple` (exit 10), the text names the members and the pins and `tln roc use <id>` only; a prerelease and a nightly are 2 lines. Pins of one line that differ: exit 2, the old text (guard). B8 guards: nightly pin against `>=0.1.0`, release pin against `>=<nightly>`: outside; `>=0.0.9` and `*`: inside | R-WS4 R-RP2 R-NS5 R-NS7 RQ2 RQ7 Q648 | red (4 rows: exit and text); the rest green |
| L0 | `LineWindowTest` (`tests/unit/l0-16.roc`), 13 rows: `ClosureRequest.request` with `Free(domain)` and `Report(domain)`, rows of both lines, the new optional field `held` of `Domain`. H a nightly: the window has nightlies only. H a release: releases only (by version). H not in the list. min-release-age 0, switch off, `>=` bound, snapshot. `Held(id)` as before | R-AP16 R-AP60 R-AP74 R-NS3 Q648 | red (compile error: the field `held` is missing) |
| L0 | `MatrixTest`, expect "B11": `Matrix.rows` with a domain of releases at `published_at: 0`, alone, and mixed with timed nightlies, 5 rows | R-EF1 R-AP17 Q648 | green (guard) |
| L0 | `UpgradeTest`, expect "B6": `Lags.nightly` with releases (a version below N is a lag, `0.1.9` below `0.1.10`), 5 rows | R-UP2 R-UP6 R-C9 | green (guard) |
| L2 | `upgrade/rc20-upgrade-release-stays`: pin 0.1.0 (installed), nightlies n08 to n14 in the list (newer by date), releases 0.1.0 and 0.1.1 (too young): `nothing to change`, exit 0, no download, no write | R-UP1 R-SP12 R-UP6 R-NS3 R-C7 R-C9 Q648 (F5, M2) | red: downloads n12 and moves the pin to it |
| L2 | `upgrade/rc21-upgrade-nightly-no-release`: run 1 of `ur1-roc`, with a release list in the world (0.1.0 dated after every nightly): the pin moves to the newest allowed nightly, the release list is not requested | R-UP1 R-SP12 R-UP6 Q648 (F5, M2) | green (guard) |
| L2 | `upgrade/rc22-pins-two-lines`: workspace, member a a nightly pin, member b `0.1.0`. 3 runs: `install`, `upgrade json`, `upgrade roc`. Each: exit 10, one error line with both pins and `tln roc use <id>`, no write, no list read. `upgrade roc` is the last run, because today it writes the pins | R-WS4 R-RP1 R-RP2 R-SP12 R-UP13 RQ7 Q648 (B7) | red: run 1 and 2 are exit 2, run 3 moves both members |
| L2 | `install/rc23-frozen-outside-line`: p1 a nightly pin with `>=0.1.0`, p2 the release pin with `>=<nightly>`. `install` exit 10, `install --frozen` exit 14 | R-RP2 R-NS5 R-NS7 R-LF1 R-SO17 R-EC14 RQ2 Q648 (B8) | green (guard) |
| L2 | `probe/rc24-probe-range-release`: `probe json --range`, pin 0.1.0, releases 0.1.0 and 0.1.1 and 2 nightlies installed and listed, the unit probe passes everywhere: the range is `0.1.0 .. 0.1.1`, both ends real, exit 0, only the 2 releases are probed | R-PB3 R-PB4 R-NS3 R-EP5 R-EP11 R-C7 Q648 (B9, F13, M5) | red: the search runs over the nightlies |
| L2 | `probe/rc25-probe-range-nightly-line`: the same world with a nightly pin: `n09 .. n10`, no release probed, no request to the release list | same | green (guard) |

The Fx calls of rc20, rc22 and rc24 are a proposal (TW24), as in 269c1. rc22: the same 6 calls up to the read of the members in the 3 runs, then the failure (baked). rc20: the tail of the case of a nightly H that is also N (baked), with the 5 calls of the release list read (as `roc/rc1`) added. rc24: the baked calls of rc25 with the names changed and the release list read in place of the nightly list. The proposal is that a list is read where it can be used (D7 of 269a): `upgrade roc` with a release H reads both lists (rc20: the nightly list is read today, and the release list is new), and `probe --range` with a release pin reads the release list only. If the code agent needs another order, it writes a dispute.

### New signatures

| Signature | Meaning |
| --- | --- |
| `ClosureRequest.Domain` gets `held ?: Str` | H, the held compiler. With `held`, `staying` keeps only the rows of the line of H (`Pin.line`), so the oldest and the newest ends of `Free` and `Report` are of that line (a nightly by date, a release by version). Without it: as today. The tests build the record in full, because an optional field cannot be added with `{ ..d, held: ... }` |
| `NightlyPlan.pick`, `optional`, `movable`, `unify` (no new signature) | `pick`: N, `askable` and `domain` are the ids of `releases` in the line of `held`. N is the newest allowed of that line (by `Pin.order`), and can be older than H (as today for a nightly). `askable` has no id below H and no id of the other line. `optional` and `movable`: the same line. `unify`: pins of 2 lines are not changed and `differ` is false |
| `Pin.decide` (no new signature) | Pins of 2 lines (`Pin.line`, a prerelease is `Stable`): `Err` of kind `NoTuple`, the text of the proposal below. Pins of one line that differ: as today |
| Flow (no new signature) | `upgrade` reads the release list when H is a release. `probe --range` takes the line of the pin |

### Output (proposed, TW24)

| Case | Text |
| --- | --- |
| Pins of 2 lines | `tln: error[no_tuple]: members have roc pins of 2 lines: <file> <pin>, <file> <pin>. Run tln roc use <id>.` The members that have a pin, in the order of the members. Exit 10 |
| N is H (a release) | `nothing to change` (the text of today), exit 0 |
| Probe range, a release pin | The text of today with release ids: `acme/json 2.1.0 passes on 0.1.0 .. 0.1.1`, `  lower end: 0.1.0 (real)`, `  upper end: 0.1.1 (real)` |

### Questions (stop until answered, TW17)

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q269c2-1 | B9, R-T17: option 2 of a tool compiler tries the installed compilers, newer first (`ToolCompiler.candidates`). Does it cross the lines? The old row `ToolCompilerTest.roc:50-51` says a release is tried after every nightly by date. This is also B12 (269c3) | (a) a tool with a pin tries its line only; with no pin, the releases first, then the nightlies (RQ1). (b) both lines, releases first. (c) as today | (a). Not tested; the old row stays until it is answered |
| Q269c2-2 | B10: the window of a free compiler when H is a release and the registry list has nightly rows only (before 269d1). A release end is a missing end (R-AP60) | (a) `{ from: Ok(H), to: Err(None) }`: never below H, the Worker places H when it lists releases. (b) no `compilers` member (the whole domain: more facts, no wrong fact). (c) both ends missing | (a). Not tested |
| Q269c2-3 | R-NS5 says that `tln upgrade roc` moves a nightly pin to a release when `nightly = false`. Q648 says that `upgrade` never crosses a line. Which one holds for a switch that is off? The tests of this part do not assert it | (a) R-NS5: the switch is the name, the pin moves to the newest release. (b) Q648: N is none, the text names `tln roc use <release>` | (a): the pin is outside what the team allows, and `upgrade roc` is the fix of R-NS5. Not tested |
| Q269c2-4 | H of no line (a user-channel build, `git-`, `link-`, `copy-`) held by a header: what is the domain of `upgrade roc`? A pin of such an id is not written by Talon (R-H6) but a hand edit can hold one | (a) no free compiler: N none, H alone, a note. (b) as today | (a). Not tested |
| Q269c2-5 | The text of R-RP2 for a pin of the other line than a `>=` bound (rc23) ends with `Run tln upgrade roc or tln roc use <id>`. `upgrade roc` stays in the line of the pin, so it cannot fix this | (a) for this case only `Run tln roc use <id>, or change [toolchain] roc.` (b) leave | (a). rc23 keeps the text of today (a guard); it changes when (a) is answered |

### Deferred rows

| Row | Waits for |
| --- | --- |
| Registry-mode variants of rc20 to rc24 (a registry list with release rows, `TALON_REGISTRY` not `direct`) | 269d1 |
| B10 exact window for a release H when the registry lists release rows: tested in `LineWindowTest` with rows that have releases; the L2 run with the log proofs | 269d1 |
| B11 `ProbeShareFlow.roc:91` and `ShareHook`: `Compiler.kind == Nightly` drops the facts of a release, so they are not shared or published. The other callers of `published_at: 0` (`Ladder`, `EvidenceFlow`, `InstallFlow`, `PickLoop`, `ProbeRange`) are covered by the `MatrixTest` guards and the `EpochsTest` rows of 269a3 | 269d3 (RQ16 (b): facts of a release go by the tag form) |
| `evidence` in `add/rs9-add-held-release`, `update/rs7`: neighbours of the other line do not count (F11, F12). In `direct` mode there is no neighbour fact, so an L2 case would pass today | 269d1 (rank 2 rows of releases) |
| `outdated/rs8`, B14 | 269c3 (table of section 2) |
| `upgrade roc` with a release H and a release list that cannot be read (as `upgrade/ur3-list` for nightlies) | The text and the exit are a decision of the code agent with the user: 269c1 rc2 gives the model (the note stays, nothing moves). Not tested |
| L3 `compilers/rs16-update-line` | Not written (adds nothing to rc20 to rc25 except the real Fx) |

### Old row -> new row

| Old test | Old assertion | New row |
| --- | --- | --- |
| `NightlyplanTest` expect 1 (`pick`, 16 rows), expects of `optional`, `movable`, `unify` (nightlies only) | The domain is the list | STAY: the lists have one line. The rows of 2 lines are the 4 new expects at the end of the file |
| `PinTest` row "pins that differ: exit 2" | Pins that differ are exit 2 | STAYS (2 nightlies). 2 lines are the new expect |
| `ClosurerequestTest.roc:98-141` | The list has nightlies only | STAYS (B10 note of section 4). `LineWindowTest` has rows with both lines |
| `UpgradeTest` `Lags.nightly` rows | Nightlies only | STAY. New guard rows for releases |
| L2 `upgrade/ur1-roc` to `ur11`, `ur3-list` | Nightly pins | STAY (rc21 shows the nightly line with a release list) |
| `ToolCompilerTest.roc:50-51`, `CompilerTest.roc:155-171` | See section 4 | Q269c2-1, 269c3 |

No old test file was changed except the new expects added at the end of `NightlyplanTest.roc`, `PinTest.roc`, `MatrixTest.roc` and `UpgradeTest.roc` (no old line was edited).

### Mutation targets (section 5)

| # | Test that must fail |
| --- | --- |
| M2 | `NightlyplanTest` "B6, R-UP1" rows 1 to 4, rc20 |
| M3 | `NightlyplanTest` rows "H a release that is not in the list" (above and below) |
| M5 | rc24, `NightlyplanTest` "optional" row 3, `LineWindowTest` |
| M7 | `MatrixTest` expect "B11" |

### Verify results (test agent)

| Run | Result |
| --- | --- |
| `roc test tests/unit/l0-3.roc` (HEAD) | 141 tests: 137 passed, 4 failed (the 4 new `NightlyplanTest` expects, by value) |
| `roc test tests/unit/l0-4.roc` (HEAD) | 168 tests: 167 passed, 1 failed (`PinTest` "RQ7 (a)") |
| `roc test tests/unit/l0-1.roc`, `l0-5.roc` (HEAD) | all pass (the `MatrixTest` and `UpgradeTest` guards) |
| `roc test tests/unit/l0-16.roc` (HEAD) | 1 compile error (`held` is not a field of `Domain`), as intended |
| With a throw-away patch (a line filter in `NightlyPlan.pick`, `optional`, `askable_of`, `unify`; a line check in `Pin.decide`; `held` in `ClosureRequest`) | l0-3 141 of 141, l0-4 168 of 168, l0-16 1 of 1: the expectations are consistent with one simple implementation |
| `roc fmt --check` of the 6 changed or new Roc files | pass |
| `tests/commands/run.sh upgrade/rc2 install/rc2 probe/rc2` (HEAD) | 6 cases: rc21, rc23, rc25 pass (guards). rc20, rc22, rc24 fail for the reasons in the table |
| `MISSING=1 scripts/rules.sh R-UP R-SP R-RP R-NS R-WS R-AP R-EF R-PB R-LF R-EC` | empty |
| Revert check (TW12) | Not run (the code agent's step) |

### Answers 269c2 (the user, 2026-12-02)

| Id | Answer |
| --- | --- |
| Q269c2-1 | (b) NOT the recommendation: a tool with a compiler pin tries its own line first, then the other line (R-T17 crosses lines for tools) |
| Q269c2-2 | (a) A release H with a list of nightly rows only: the window is `{from: Ok(H), to: Err(None)}`; no nightly is free |
| Q269c2-3 | Split by where the switch is set. `nightly = false` in the global `config.toml` (or the environment): a nightly pin stays, with a note that names `tln roc use <release>`. `nightly = false` in the project (`talon.toml`): `tln upgrade roc` moves the pin to the newest fitting release |
| Q269c2-4 | (a) H with no line (user build, `git-`, `link-`, `copy-`): no free compiler |
| Q269c2-5 | (a) A pin of the other line than a `>=` bound: the text says the pin is in the other line and names `tln roc use <id>`, not `tln upgrade roc` |

### Added after the answers 269c2 (test agent, 2026-12-02)

| Layer | Test | Rules | State today |
| --- | --- | --- | --- |
| L0 | `LineToolTest` (driver l0-16), 13 rows: new `ToolCompiler.candidates_for : { installed : List(Str), pin : Try(Str, [NoPin]) } -> List(Str)`. A pin: its line first (newest first: a release by version, a nightly by day then tag text), then the other line. No pin: the releases first, then the nightlies (RQ1 (a)). Local builds and repeats dropped | R-T17 R-NS3 R-NS6 Q648 RQ1 Q269c2-1 (b) | red (compile error: function missing) |
| L0 | `ToolCompilerTest` rows 8 and 9 of the `candidates` expect: CHANGED (see the table below) | R-T17 Q269c2-1 (b) RQ1 | red (value) |
| L0 | `LineSwitchTest` (driver l0-16): new `NightlyPlan.switch_line : { held, nightly, source : Pin.Source } -> [Own, Releases, Stays]` and `switch_note` (same input) `-> Try(Str, [None])`. `nightly = false` with a nightly H: source `Toml` (the project) gives `Releases` (the pin moves to the newest fitting release), source `Config` or `Env` gives `Stays` and a note. Else `Own`. 13 rows | R-NS5 R-NS2 R-NS3 R-NS8 R-UP6 Q648 Q269c2-3 | red (compile error) |
| L0 | `LineWindowTest` expect "Q269c2-2 (a)": H a release (also not listed), the list has nightly rows only: `{ from: Ok(H), to: Err(None) }`, for `Free` and `Report`. Guard: H a nightly | R-AP16 R-AP60 Q269c2-2 | red (compile error, with the module) |
| L0 | `NightlyplanTest` expect "Q269c2-4 (a)": H a user build (`link-`, `git-`, `copy-`): N none, H alone, `optional` empty, `movable` is H, domain empty | R-UP1 R-UP6 R-H6 Q269c2-4 | red (value) |
| L0 | `PinTest` expect "Q269c2-5 (a)": `Pin.outside_failure`, 6 rows. A pin in another line than a `>=` bound (and a nightly pin with a semver range: a reading of the answer, R-NS7) gets the new text. Pins of the same line keep the old text (3 guards) | R-RP2 R-NS7 RQ2 Q269c2-5 | red (3 rows) |
| L2 | `install/rc23-frozen-outside-line`: the stderr of the 2 `install` runs (exit 10) changed to the new text. The `--frozen` runs and the exits are guards | R-RP2 R-NS5 R-NS7 R-LF1 RQ2 Q269c2-5 | red (stderr text) |
| L2 | `upgrade/rc26-upgrade-switch-config`: `nightly = false` in the global `config.toml`, a nightly pin (installed): the note, `nothing to change`, exit 0, no write, no list read | R-NS5 R-NS2 R-NS3 R-NS8 Q648 Q269c2-3 | red: exit 10 `no compiler release is in [toolchain] roc (*), and nightly is false (set by nightly in config.toml)` |

Proposed texts (TW24):

| Case | Text |
| --- | --- |
| `Stays` note (before `nothing to change`, stdout) | `note: nightly is false (set by <source text>), so the roc pin <pin> stays. To use a release, run: tln roc use <release>` (`<source text>`: `TALON_NIGHTLY` or `nightly in config.toml`) |
| `Pin.outside_failure`, a pin in another line than the bound | `the roc pin <pin> is in another line than [toolchain] roc (<req text>). Run tln roc use <id>.` Kind `no_tuple`, exit 10 |

Notes for the code agent and the lead:
- The case with the switch in the project `talon.toml` (the pin moves to the newest fitting release) has L0 rows only (`LineSwitchTest`: `Releases`). An L2 run needs the fake download of a release and the files of its install; it is deferred to the verify step or to 269d1 (the registry fixtures have the release rows).
- `Pin.outside_failure` with the switch off from `config.toml` or `TALON_NIGHTLY` still says `Run tln upgrade roc or tln roc use <id>`. With Q269c2-3 `upgrade roc` stays for these sources, so the text is misleading there: a follow-up question for the user (not changed here).
- `LineWindowTest` row "H a release that is not in the list" (`0.1.5`, rows of both lines) expects the oldest staying release as `from`, as for a nightly. "Never below H" would make it `from: H`. Not asked; tell me if it should change.
- Q269c2-1 (b) in the flow: the evidence pass (`ToolCompiler.evidence`) reads the same `ids` as before, now in the new order.

Old row -> new row (after the answers):

| Old test | Old assertion | New row |
| --- | --- | --- |
| `ToolCompilerTest` `candidates`, `["0.1.0", c, a]` is `[a, c, "0.1.0"]` | A release is older than each nightly | CHANGED to `["0.1.0", a, c]` (no pin: releases first, RQ1 (a)). With a pin: `LineToolTest` |
| `ToolCompilerTest` `candidates`, `["0.1.0", "0.2.0", b]` is `[b, "0.2.0", "0.1.0"]` | Same | CHANGED to `["0.2.0", "0.1.0", b]` |
| `CompilerTest` (the rows of rank 4 and `newest_installed`) | The newest of both kinds | No change needed: the rows were changed in 269a2, and the whole module passes under the new order |

Verify (test agent, HEAD): `l0-5` 167 passed, 1 failed (`ToolCompilerTest`); `l0-3` 137 passed, 5 failed (the 4 of before and Q269c2-4); `l0-4` 172 passed, 2 failed (RQ7 and Q269c2-5); `l0-16` 4 compile errors (3 modules, as intended). With a throw-away patch (not kept) l0-3, l0-4, l0-5 pass in full and l0-16 passes except the `Report` row of Q269c2-2, which my quick patch did not cover. `roc fmt --check` passes. L2 `upgrade/rc2 install/rc2 probe/rc2`: rc21, rc25 pass; rc20, rc22, rc23, rc24, rc26 fail for the reasons above.

### Lead rulings on the 269c2 open points (2026-12-02)

| Point | Ruling |
| --- | --- |
| `Pin.outside_failure` with the switch off in `config.toml` or `TALON_NIGHTLY` | Text proposal (TW24, from Q269c2-3 and Q269c2-5): do not name `tln upgrade roc` there (it keeps the pin); name only `tln roc use <id>`. Test agent writes the rows |
| `LineWindowTest` "H a release not in the list (0.1.5)" | Keep the agent's choice: `from` is the oldest staying release, as for a nightly H not in the list (same rule in both lines) |

### Added after the rulings 269c2 (test agent, 2026-12-02)

| Test | Change | State |
| --- | --- | --- |
| `PinTest` expect "Q269c2-5 (a)": 4 rows more. The switch off in `config.toml` or by `TALON_NIGHTLY` (with and without a range): `the roc pin <pin> is a nightly, and nightly is false (set by <source>). Run tln roc use <id>.` The switch off in `talon.toml`: the old text with `tln upgrade roc` (guard) | New rows | red (3 rows) |
| `PinTest` (the old `switch_text` check of the `Pin.decide` expect, `config.toml` source) | Old row -> new row: the text ended `Run tln upgrade roc or tln roc use <id>.`, now `Run tln roc use <id>.` | red |
| L3 `scenarios/verify/vf1-verify`, `expect/stderr` lines 14 (`TALON_NIGHTLY`) and 19 (`config.toml`) | Old row -> new row: the same text change. Line 15 (`talon.toml`) stays | red when the scenario runs (not run here) |

`LineWindowTest` `0.1.5`: kept as ruled.

## 269c2 code

Status: code done (code agent, 2026-12-02). No test was changed.

| File | Functions |
| --- | --- |
| `cli/lib/Pin.roc` | New `same_line`, `two_lines` (and the private `line_key`, `other_line`). `decide`: pins of 2 lines are kind `NoTuple` with the RQ7 (a) text. `outside_failure`: the "another line" text (Q269c2-5 (a)), and `Run tln roc use <id>.` for the switch off in `config.toml` or `TALON_NIGHTLY` |
| `cli/lib/NightlyPlan.roc` | `pick` is `pick_in(f, Own)`. New `pick_in`, `optional_in` (`[Own, Releases]`), `switch_line`, `switch_note`. `optional`, `movable`, `askable_of` stay in the line of H (private `in_line`, `not_older`). `unify`: 2 lines give `differ` false |
| `cli/lib/NightlyFlow.roc` | `plan!`: `switch_line` first. `Stays`: new `stays!` (no list read, one `Launch.toolchains!`, H is a baseline download when it is missing, the note). H of no line: no list read, no free compiler (Q269c2-4 (a)), no note. A release H or `Releases`: `listed!` reads the release list too in `direct` mode (`Nightlies.list_lines!`). `known!` takes the line |
| `cli/lib/ClosureRequest.roc` | `Domain` gets `held ?: Str`. `staying` keeps the line of H. A release H with no release row: `{ from: Ok(H), to: Err(None) }` (Q269c2-2 (a), private `open_release`) |
| `cli/lib/ResolveBase.roc`, `cli/lib/InstallFlow.roc` | New `ResolveBase.held_domain`. The `Free` window of `upgrade` gets `held` (N when the plan moved to the release line, else H: `window_held`) |
| `cli/lib/Nightlies.roc` | New `list_stable!` (the release list of `roc-lang/roc` only) |
| `cli/lib/ProbeSearch.roc`, `cli/lib/ProbeFlow.roc` | `ProbeSearch.Run` gets `pin`. A release pin reads `list_stable!` only (B9). `ProbeFlow.range_pin` |
| `cli/lib/ToolCompiler.roc`, `ToolCompilerFlow.roc`, `ToolUpdateFlow.roc` | New `candidates_for` (Q269c2-1 (b)). `candidates` is `candidates_for` with no pin. The flows pass the pin of the tool (`tool update`: of each job, for the evidence order) |

Not done in this part: `OutdatedFlow` keeps the `Report` window with no `held` (B14 is 269c3).

| Run | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| l0 drivers | all pass (l0-3 142, l0-4 174, l0-5 169, l0-16 4). l0-15 and l0-19 fail: 277c, left out |
| L2 `upgrade/ probe/ install/ roc/ tool/ ptool/ channels/ update/ registry/ workspace/ verify/ evidence/ outdated/` | 564 pass, 7 fail: 277c reds `evidence/sf32-why-twin`, `install/sf34-pick-twin`, `probe/sf33-share-twin`, `probe/sf35-local-note`, `roc/sf31-list-twin`, `verify/sf22-plain-facts-fallback-twin`; and `upgrade/ur1-roc` (D3) |
| L2 the other areas | 306 pass, 4 fail: 277c reds `gc/sf30-twin-kept`, `publish/sf37-twin-facts`; `gaps/g1-slice009`, `resolve/rs-failures` (D4) |
| L3 `verify/ compilers/` | 25 pass (with `vf1-verify`) |
| Revert check | Not run |

Disputes:

| Id | Test | Rule | Why |
| --- | --- | --- | --- |
| D3 | `upgrade/ur1-roc` run 9 (`TALON_NIGHTLY=0 upgrade roc --file p9/main.roc`, a nightly pin) | Q269c2-3 (the user), `LineSwitchTest` row "nightly false by TALON_NIGHTLY, a nightly pin: stays" | The old run expects exit 10 (`no compiler release is in [toolchain] roc (*), and nightly is false (set by TALON_NIGHTLY)`) after a read of the list. Q269c2-3 says the switch in the environment keeps the pin with the note, as `rc26` for `config.toml`. The code gives the note, `nothing to change`, exit 0 and no list read. Proposal: re-bake run 9 (`UPDATE=1`), only the lines of run 9 change |
| D4 | `gaps/g1-slice009`, `resolve/rs-failures` (`expect/stderr`, a nightly pin against `[toolchain] roc = "0.1.0"`) | Q269c2-5 (a), `PinTest` row "a nightly pin, a semver range (releases only)" | `0.1.0` is a semver range (releases only, R-NS7), so the pin is in another line and `tln upgrade roc` cannot fix it. The new `PinTest` row asks for `the roc pin <pin> is in another line than [toolchain] roc (0.1.0). Run tln roc use <id>.` The old cases have the old text. Proposal: re-bake these lines (1 line in g1, 2 lines in rs-failures) |
| D5 | `upgrade/rc26-upgrade-switch-config` `expect/calls.log` (`list_dirs` of `toolchains`) | Q269c2-3, R-BL3 | Not a dispute of the result: the case is green. The read of `toolchains` has a use in the code (H is a baseline download when it is missing, `stays!`), so the call is kept. Noted for the review |

### Rulings on 269c2 code (the lead, 2026-12-02)

| Id | Ruling |
| --- | --- |
| D3 | Code is right. `upgrade/ur1-roc` run 9 (`TALON_NIGHTLY=0`, a nightly pin): the pin stays, the note, exit 0 (Q269c2-3: the environment is a global setting). Re-bake run 9 only |
| D4 | Code is right. `gaps/g1-slice009` and `resolve/rs-failures`: the "in another line" text for a nightly pin against a semver range (Q269c2-5). Re-bake those stderr lines only |
| D5 | Accepted (review note) |
| No note for H with no line | Accepted: Q269c2-4 gives no note |

### Mutation gap tests 269c2 (test agent, 2026-12-03)

Revert check (`research/slice-269c2-revert/RESULT.md`): 19 mutants, 17 killed, gap tests for M1 and M11. M1: 8 rows of `Pin.same_line` (no-line ids are in no line, also with themselves) at the end of `LineWindowTest` (driver l0-16). M11: L2 `upgrade/rc27-user-build-no-list` (H a user build held by `ROC_TOOLCHAIN=link-mine`: `nothing to change`, exit 0, no list read). Rules: R-UP1 R-UP6 R-H6 Q648 Q269c2-4 (a). Both pass with the code.

## 269c3 tests

Status: tests, red, for review (test agent, 2026-12-03). No code was changed. Scope: B12, B13, B14. Rules: R-SO24, R-SO6, R-SO4, R-SO13, R-ST16, R-FE4, R-NS1, R-NS3, R-NS7, R-PB3, R-PB4, R-EP11, R-C7, R-CM6, Q648, Q671, RQ1 (a), RQ2 (a) and (c). The final rule text of Q648 is not in the design, so the tests say Q648 in a comment.
Fixtures: `research/slice-269c3/mk-cases.sh` (the given and fx trees of rc30, rc31, rc33, rc34; the commands, rules and expect files are baked and then edited by hand). `TALON_REGISTRY=direct` for all L2 cases. Driver of the new L0 module: `tests/unit/l0-20.roc`.

### Scope of each row

| # | Behaviour | State | Tests |
| --- | --- | --- | --- |
| B12 | Newest installed: one pure function for the 6 callers, with `times` | Tested for the pure part, the proxy and `setup`. The proxy, `setup`, `tool install` and `probe` already call `Compiler.newest_installed` (it is RQ1 (a), done in 269a2). What is new: the callers give it no times (`times: []`), and the unpack and fetch compiler (`Fetch.unbundler`) has its own date order | L0 `NewestLineTest` (3 expects); `FetchTest` (1 row changed); L2 rc30 (proxy), rc31 (setup) |
| B13 | `[toolchain] roc = "*"`, `>=`, no range at rank 4 | `Compiler.in_range` is done (269a2, `held` is the default). Not done: the download pick `Toolchain.range_pick` (rank 4, no compiler in range) takes the newest by date across the lines and has no `held` | L0 `NewestLineTest` (16 rows); L2 rc33 |
| B14 | `outdated`: the column counts the line of H only | Tested. `why`: no code path (below) | L0 `NewestLineTest` (8 rows); L2 rc34 |

### Tests

| Layer | Test | Rules | State today |
| --- | --- | --- | --- |
| L0 | `tests/unit/NewestLineTest.roc` (driver `tests/unit/l0-20.roc`), expect 1: `Fetch.unbundler` with the new optional field `times`, 12 rows: a release before 2 later nightlies (RQ1 (a)); 0.1.10 after 0.1.9; a version, not a date; 2 nightlies of one day by `times`, in both list orders; with no times the tag text (as before); a prerelease, a version over the limits and a build are never the newest | R-FE4 R-SO6 R-SO24 R-NS1 R-NS6 Q648 RQ1 B12 | red (compile error: the field `times` is missing) |
| L0 | same file, expect 2: `Fetch.unbundler` gives what `Compiler.newest_installed` gives, for 8 lists of installed ids (the one function for all callers) | R-FE4 R-SO24 R-ST16 B12 | red (same) |
| L0 | same file, expect 3: `Toolchain.range_pick` with the new optional field `held`, 16 rows: `*` with none held gives the newest release (RQ1 (a)); a nightly held gives the newest nightly, a release held the newest release (RQ2 (a)); a held id that is not in the list; a line with no id allowed; `>=<release>` with a nightly held gives a release, `>=<nightly>` with a release held a nightly (RQ2 (c)); a semver range; the switch off beats `held`; a young release is hidden (R-C7); every release young gives the nightly; 0.1.5 after 0.2.0 gives 0.2.0; 2 nightlies of one day by time | R-SO13 R-SO4 R-NS1 R-NS3 R-NS7 R-C7 Q648 RQ1 RQ2 B13 | red (compile error: the field `held` is missing) |
| L0 | same file, expect 4: `Outdated.range_of` with the new optional field `held`, 8 rows: the list D has 3 nightlies and 2 releases. H a nightly or a release (also not in D): D is the line of H, so an end is real when it is the end of that line; facts of the other line are no part of the range; no `held`: D as it is | R-PB3 R-PB4 R-EP11 Q648 B14 (F25, M6) | red (compile error: the field `held` is missing) |
| L0 | same file, expect 5: `Compiler.needs_times : List(Str) -> Bool`, 10 rows: true only when 2 selectable nightlies of the list have the same day (the 2 tag forms of one nightly are one compiler; releases, other days, builds: false) | R-NS1 R-SO24 Q648 Q671 B12 | red (compile error: the function is missing) |
| L0 | `FetchTest` (driver `l0-6`), the unbundler expect: the row "a release with no time is older than a nightly" is CHANGED to "a release is before a nightly" (`0.2.0`) | R-FE4 R-NS6 RQ1 B12 | red (value) |
| L2 | `proxy/rc30-newest-same-day`: no default, no pin, `roc version`, 3 homes. Run 1: 2 nightlies of one day, the tag text says `fffffff`, the time says `aaaaaaa`: `aaaaaaa` runs, and the `.talon.json` of both are read. Run 2: a release and a later nightly: the release, no read. Run 3: the pair and a release: the release, the 3 `.talon.json` are read | R-SO24 R-SO6 R-SO4 R-NS1 Q648 Q671 RQ1 B12 | red: run 1 runs `fffffff` and reads nothing (stderr, tree.diff, calls.log). Runs 2 and 3 choose the release, as the code does (run 3: the read is red) |
| L2 | `setup/rc31-newest-same-day`: `setup --json`, 2 homes with no default. Run 1: the pair: the default is `aaaaaaa`, the `.talon.json` of both are read. Run 2: a release and a later nightly: the default is `0.1.0`, no read | R-ST16 R-SO24 R-SO6 R-NS1 Q648 Q671 RQ1 B12 | red: run 1 writes `fffffff`, no read (stdout, stderr, tree.diff, calls.log). Run 2 green |
| L2 | `consent/rc33-range-star-two-lines`: `[toolchain] roc = "*"`, no installed compiler, `verify` with `CI=true`: exit 13, and the size in the text is the size of the pick. The nightly (newest) is 73.0 MB, the release 0.1.0 (older by date than each nightly) is 95.0 MB. Run 1 no default: 95.0 MB. Run 2 default a nightly (not installed): 73.0 MB. Run 3 default `0.1.0`: 95.0 MB. All 3 runs read the release list after the nightly list | R-SO13 R-SO4 R-NS1 R-NS3 R-NS7 R-DL1 R-DL2 R-DL4 R-C7 Q648 RQ1 RQ2 B13 | red: runs 1 and 3 say 73.0 MB; no run reads the release list (`pinned=13`, the cache read) |
| L2 | `outdated/rc34-outdated-release-line`: the header pin `0.1.0` (a release), json 2.1.0, facts on both releases, one fail and 2 passes on nightlies: the column is `0.1.0 .. 0.1.1` (both ends real). Only the release list is read, `pinned=2`, `facts=2` | R-CM6 R-PB3 R-PB4 R-EP11 R-DI1 R-C7 Q648 B14 (F25, M6) | red: the column is `nightly-2026-10-09-9d9d9d9 .. nightly-2026-10-10-0e0e0e0?`, and the nightly list is read |

The Fx calls of rc30, rc31, rc33 and rc34 are a proposal (TW24), as in 269c1 and 269c2:

| Case | Proposal |
| --- | --- |
| rc30, rc31 | One `read_files` of the `.talon.json` of each installed id (sorted: `Base.times!`), after `list_dirs` of `toolchains`, and only when `Compiler.needs_times(installed)` holds. A run with no pair of one day makes the calls of today, so no old case changes (about 20 L2 cases and 8 L3 scenarios have the note `default-roc is not set, so ...`) |
| rc33 | A `*` range can use both lists, so the run reads both, the release list after the nightly list (live: `list_dirs`, `programs gh`, `http_get`, `write_atomic`, then `db_query` and `db_write` with `pinned=13`; cached: `list_dirs` and `read_files` of `1.meta` and `1.json`, then `db_query` with `pinned=13`). This is RQ14 (a) and D7: a list is read where it can be used. Which list is read first and the cache read are a decision of the code agent (a dispute) |
| rc34 | H a release: only the release list is read (the nightly list cannot be used for the column). `pinned=2`, then one `db_query` with `facts=2` (1 hash on the 2 releases of D) |

### New signatures

| Signature | Meaning |
| --- | --- |
| `Fetch.unbundler` gets `times ?: List({ id : Str, published_at : U64 })` | The choice of row 2 is `Compiler.newest_installed({ installed, times })`: releases first, in a line the newest by `Pin.order`, never a prerelease, a version over the limits or a build. `times` absent: `[]` |
| `Toolchain.range_pick` gets `held ?: Str` | H, the default of rank 6. The pick is `Pin.newest` over the allowed releases (`range_allowed`: the range, the switch, `min-release-age` and the snapshot first), with `held`. The bound `>=` still admits its own line only |
| `Outdated.range_of` gets `held ?: Str` | D is the ids of `domain` in the line of H (`Pin.line`). Absent: as today |
| `Compiler.needs_times : List(Str) -> Bool` | True when 2 selectable nightlies of the list have the same day. The callers read the times only then |

### Questions (stop until answered, TW17)

| Id | Question | Options | Recommendation |
| --- | --- | --- | --- |
| Q269c3-1 | B14: which compiler is H for `outdated`? Today `outdated` has no held compiler: `Fetch.selected({ held: "", default })` is the default | (a) the `roc:` pin of the current (or first shown) member, else `default-roc`, else none (no filter: both lines in D, releases first for the ends). (b) always `default-roc`. (c) the compiler that Resolution 13 selects for the file (`Compiler.select`) | (a): the column answers "on which compilers does the package that I have pass", and the project pin is what the project runs. rc34 has the pin and no default, so it does not decide between (a) and (c) |
| Q269c3-2 | B12: `Fetch.unbundler` with `selected` set but not installed, and 2 lines installed. Row 2 of its table takes the newest installed | (a) the line of `selected` first (RQ2 (a): `selected` is the held compiler), then releases first. (b) releases first (RQ1 (a)). The format of an archive does not depend on the compiler | (a). Not tested: the `FetchTest` row "the selected compiler is not installed" has nightlies only |
| Q269c3-3 | B12, R-SO24: the proxy reads the times only for a pair of one day (`needs_times`). Is this the rule, or should a run with no default always read the times (about 28 old cases would change)? | (a) only for a pair (the proposal). (b) always | (a): the order of a release against a nightly and of 2 days needs no time |

### Deferred rows

| Row | Waits for |
| --- | --- |
| L2 `tool install` (`ToolFlow.newest_of!`), B12 | The world of `tool/tc3-newest` has 4 compilers, the unbundle compiler (`Fetch.unbundler`), the order of the try and the evidence. Where the flow reads the times once for all of them is not fixed by the design, so the Fx calls cannot be written now. The pure choice is in `NewestLineTest` expect 1 and 2, and the same-day pair in rc30 and rc31. The tool order of R-T17 (`rs14`) was done in 269c2 (`LineToolTest`) |
| L2 `probe` (`ProbeFlow.bare!`, `times: []`), B12 | `bare!` runs only for a bundle operand with no project or `--smoke URL`; the compiler is not in any output line. Same pure rows |
| L2 the fetch and unpack compiler | `tests/commands/main.roc` runs `fetch` from a fixed script (entry `fetch`), and I do not change the harness. Same pure rows (`Fetch.unbundler`) |
| `why`, B14 | `EvidenceFlow` asks `Matrix.rows` for one id (the compiler of the run), so there is no column of both lines. No code path |
| `outdated` with a registry (`Report` window with `held`, `ClosureRequest` ends) | 269d1. The `Report` window of `ClosureRequest.Domain` already has `held` (269c2, `LineWindowTest`); the flow does not pass it. In `direct` the window is not used, so the L2 case rc34 does not show it. `PickFlow.report_query!` gets `held` with Q269c3-1 |
| `setup/rs13-first-default-both`, `init`, R-SO14 | 269d2 (RQ6 (c), `Toolchain.latest`) |
| Registry-mode variants of rc30 to rc34 (the registry list with release rows) | 269d1 and 269d3 |

### Old row -> new row

| Old test | Old assertion | New row |
| --- | --- | --- |
| `FetchTest` unbundler expect, "a release with no time is older than a nightly (it has no day)" | `Fetch.unbundler` takes the newest by date across the lines: a nightly wins over a release | CHANGED to "a release is before a nightly" (`0.2.0`). Red by value |
| `ToolchainTest` rows of `range_pick` with `mixed`, `early`, `late` | Changed in 269b2 (the label says "releases first") | STAY. They pass with the new rule too (each has the release as the newest by version and by day) |
| `ToolchainTest`, `ChannelswitchTest:21-25` | `range_pick`, `range_allowed` of a list with one line | STAY |
| `CompilerTest` (rank 4 and `newest_installed`), `ToolCompilerTest` | Changed in 269a2 and 269c2 | STAY |
| `OutdatedTest` (`range_of` rows) | D of one line | STAY (no `held`). `NewestLineTest` expect 4 has the 2 lines |
| L2 cases with the note `default-roc is not set, so ...` (about 20) and L3 scenarios `tools/ti1-tool-install` and the like | The calls of rank 6 | STAY: none of them has 2 nightlies of one day, so `needs_times` is false and the calls do not change (Q269c3-3) |

### Mutation targets (section 5)

| # | Test that must fail |
| --- | --- |
| M6 | `NewestLineTest` expect 4, rc34 |
| M-B12a | `Fetch.unbundler` keeps the date order: `NewestLineTest` expects 1 and 2, `FetchTest` unbundler row |
| M-B12b | the callers give `times: []` (the flows of the proxy and `setup` do not read): rc30, rc31 |
| M-B12c | `needs_times` is always false: rc30 run 1, rc31 run 1, `NewestLineTest` expect 5 |
| M-B13a | `range_pick` ignores `held`: `NewestLineTest` expect 3 (rows 2, 4, 10), rc33 run 2 (calls) and run 3 |
| M-B13b | `range_pick` stays in the date order: expect 3 (row 1, `young`), rc33 run 1 |
| M-B13c | `held` crosses a `>=` bound: expect 3 rows 11 and 12 |

### Verify results (test agent)

| Run | Result |
| --- | --- |
| `roc test tests/unit/l0-20.roc` (HEAD) | 4 compile errors (the 3 optional fields and the function), as intended; no other message |
| `roc test tests/unit/l0-6.roc` (HEAD) | 185 tests: 184 passed, 1 failed (the changed `FetchTest` row, by value) |
| With a throw-away patch in a worktree of HEAD (`Fetch.unbundler`, `Toolchain.range_pick`, `Outdated.range_of`, `Compiler.needs_times`; removed) | `l0-20` 5 of 5, `l0-6` 185 of 185, `l0-3`, `l0-4`, `l0-5`, `l0-9` all pass: the expectations are consistent with one simple implementation |
| `tests/commands/run.sh proxy/rc30 setup/rc31 consent/rc33 outdated/rc34` (HEAD) | 4 cases, 4 fail, for the reasons in the table. The calls before the decision match |
| `MISSING=1 scripts/rules.sh` | see the report |
| Revert check (TW12) | Not run (the code agent's step) |

### Answers 269c3 (the user, 2026-12-03)

| Id | Answer |
| --- | --- |
| Q269c3-1 | (a) H for `outdated` is the current member's `roc:` pin, else `default-roc` |
| Q269c3-2 | (a) The unbundle compiler: the newest installed in the line of the selected compiler first, else releases first (RQ1) |
| Q269c3-3 | (a) The times in `.talon.json` are read only when two installed nightlies share a day (`Compiler.needs_times`) |

## 269c3 code

Status: code done (code agent, 2026-12-03). No test was changed.

| File | Functions |
| --- | --- |
| `cli/lib/Compiler.roc` | New `needs_times` (2 nightlies of one day, the 2 tag forms are one compiler), `newest_needs_times` (rank 6 `Newest`, no times yet, and `needs_times`) |
| `cli/lib/Launch.roc` | New `newest_times!`: one `read_files!` of the `.talon.json` of the installed ids, only when `Compiler.needs_times` holds |
| `cli/lib/Fetch.roc` | `unbundler` gets `times ?:`. Row 2 is `Pin.newest` with `held` = `selected` (Q269c3-2 (a)) over `Pin.selectable` ids. `program_of!`: `Launch.newest_times!` when `selected` is not installed; `OnPath.file!` when no selectable id is installed |
| `cli/lib/Toolchain.roc` | `range_pick` gets `held ?: Str`: `Pin.newest` over `range_allowed` (the line of H, else releases first). Ids that `Pin.newest` does not take (a prerelease, a twin): the old date order |
| `cli/lib/Outdated.roc` | `range_of` gets `held ?: Str`. New `held_domain` (D is the line of H) |
| `cli/lib/OutdatedFlow.roc` | H = the `roc:` pin of the shown member, else `default-roc` (Q269c3-1 (a)). A release H in `direct` mode reads `Nightlies.list_stable!` only (new `stable_releases!`, `is_direct`). D of the facts and of the column is `held_domain` |
| `cli/lib/Proxy.roc`, `cli/lib/Base.roc` (`selected!`), `cli/lib/ProbeFlow.roc` (`bare!`) | Rank 6 reads the times when `Compiler.newest_needs_times` (Q269c3-3 (a)). The proxy: the same place as the range read. `Proxy.ranged!` gives `held` (`default-roc`) to `range_id!` |
| `cli/lib/SetupFlow.roc` (`default_step!`), `cli/lib/ToolFlow.roc` (`newest_of!`) | `Compiler.newest_installed` with `Launch.newest_times!` |
| `cli/lib/RocInstall.roc` | `range_id!` gets `held ?: Str` (to `range_pick`). `req` `Any` in `direct` mode reads `Nightlies.list_lines!`. `offer!`, `offer_noted!`, `offer_line!`, `fetch_optional!` get `lines ?: Bool`: a release id is not asked by its tag, both lists are read (rc33, the second read) |
| `cli/lib/ResolveSelect.roc` | `ranged!` gives `held` (`default-roc`) |
| `cli/lib/ResolveBase.roc`, `cli/lib/Start.roc` | `Request.lines ?: Bool`, `Start.Downloads.lines ?: Bool`, `ladder_downloads` passes it. New `ResolveBase.with_lines` (a `*` range pick, `direct`) |
| `cli/lib/VerifyFlow.roc`, `cli/lib/InstallFlow.roc`, `cli/lib/ProbeFlow.roc` (`started!`) | `ResolveBase.with_lines` after `prepared!` |

| Run | Result |
| --- | --- |
| `scripts/test.sh check fmt` | pass |
| l0 | l0-20 5 of 5, l0-6 185 of 185, the other drivers pass, except: l0-21, l0-5 (`NoRankTest` 128 and 149) and l0-8 (`ToolchainTest` 665): 269d2 reds. l0-8 also has the compile error of D6 |
| L2 full | 983 cases: 952 pass, 31 fail. 29 are 269d2 reds (the 22 old cases differ only in the `roc-lang/roc` list read; `registry/rd30` to `rd34`, `rd36`, `norank/nr3`). 2 are D7. rc30, rc31, rc33, rc34 pass |
| L3 `compilers/ verify/` | 24 pass, 1 fail: `compilers/px1-proxy` (269d2 red, the `roc-lang/roc` list read only) |
| Revert check | Not run |

Disputes:

| Id | Test | Rule | Why |
| --- | --- | --- | --- |
| D6 | `tests/unit/ToolchainTest.roc:592` (l0-8): `Toolchain.range_pick(ask(...))` | `NewestLineTest` expect 3 (the signature `range_pick` gets `held ?: Str`) | Roc fills an optional field only in a record literal at the call. `ask(...)` gives a record value with no `held`, so the call is a type mismatch (checked with the pinned compiler on a small file: a let-bound record with no optional field is refused too). No signature can take both calls. Proposal: write the record literal in line 592: `Toolchain.range_pick({ releases, req, now: today, min_age: 2 * day, snapshot, nightly, exclude })`. With this one line in a copy, l0-8 is green except the 269d2 row (665) |
| D7 | `consent/dl3-rank4`, `proxy/px2-install`: the runs with `[toolchain] roc = "*"` and `nightly` false | B13, RQ14 (a), D7, the rc33 proposal ("a `*` range can use both lists, so the run reads both") | A `*` range now reads the release list after the nightlies in `direct` mode, as rc33 asks. These fixtures have no `roc-lang/roc` page, so the run makes the 4 calls of that read and prints `releases_note` (404); the result and the exit stay the same. With `nightly` false only a release can be picked, so the read is needed most there. Proposal: re-bake these lines (`UPDATE=1`), or give the fixtures an empty `roc-lang/roc` page |

Not tested (deferred rows of 269c3 tests): `tool install`, `probe` `bare!`, the fetch compiler and `Base.selected!` read the times by the same rule. The proxy rank 4 offer (`Proxy.offer_and_install!`) does not get `lines`: a release pick of a `*` range is asked by its tag there.

### Rulings on 269c3 code (the lead, 2026-12-03)

| Id | Ruling |
| --- | --- |
| D6 | Code is right. `ToolchainTest.roc:592` calls `range_pick` with a record literal (an optional field is filled only in a literal) |
| D7 | Code is right. `consent/dl3-rank4` and `proxy/px2-install`: add an empty `roc-lang/roc` release page to the fixtures (no 404 note), then re-bake only the list-read lines |
| Proxy rank-4 offer without `lines` | Accepted for 0.0.2: the proxy asks a release that a `*` range picks by its tag (RQ9 (a)), one request more. Note for later |

### Mutation gap tests 269c3 (test agent)

Revert check (`research/slice-269c3-revert/RESULT.md`): 12 mutants, 10 killed, 2 gap tests. M5: `NewestLineTest` expect 6 (the 6 rows of `Fetch.unbundler` with `selected` not installed, Q269c3-2 (a), RQ1). M8: L2 `outdated/rc35-outdated-member-pin` (`outdated --file apps/a/main.roc`: H is the pin of the current member a, Q269c3-1 (a); only the release list is read). Both pass with the code.

### Answer Q269c3-4 (the user, 2026-12-03)

`tln outdated` in a workspace with no current member: each member's row uses its own `roc:` pin as H (else `default-roc`); members of two lines show two windows. The lead's note: `rc35` with `--file apps/a/main.roc` no longer kills M8 (one shown member); a new case with no current member and members of two lines covers M8 and this answer.

### 269c3 code, Q269c3-4 (code agent, 2026-12-03)

| File | Change |
| --- | --- |
| `cli/lib/OutdatedFlow.roc` | `report!` gets `helds` (file, H) in place of one `held`: H of each shown member is its own `roc:` pin, else `default-roc`. `direct`: only release H read the release list only; release H and other H read both (new `both_releases!`); else as before. The keys of the facts are the ids of the D of any member; each row's `range_of` gets the H of its member |
| `cli/lib/Nightlies.roc` | New `list_lines_stable_first!`: the release list first, then the nightlies, one `Facts.pin_all!` (the order of the rc36 proposal) |

Results: check, fmt pass. l0: l0-20 6 of 6; only the 269d2 reds fail (l0-21, l0-5 `NoRankTest` 128 and 149, l0-8 `ToolchainTest` 665). L2 `outdated/ proxy/ setup/ consent/`: 47 pass, 4 fail (269d2 reds `proxy/px1`, `px5`, `setup/st8`, `st11`); rc34, rc35, rc36 pass. L3 `compilers/`: 23 pass, 1 fail (`px1-proxy`, 269d2). No dispute: the rc36 calls order is the one of the code.
