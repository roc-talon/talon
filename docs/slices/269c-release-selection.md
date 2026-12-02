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
