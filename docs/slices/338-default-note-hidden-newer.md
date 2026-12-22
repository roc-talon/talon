# Slice 338: the false default note after the unpack, and the note of hidden newer compilers

Design Q742. Decided by the user, 2026-12-22. Test agent: this file, the design rows and the red tests. The code agent writes `cli/` (TW18).

## 1. Rules

| Rule | File | Change |
| --- | --- | --- |
| R-SO24 case 3 | DESIGN-RESOLUTION.md | One sentence: the note is only for a run where `default-roc` is not set at the end of the unpack step. |
| R-SO14 | DESIGN-RESOLUTION.md | New text: the note of hidden newer compilers. |
| R-C7 | DESIGN-RESOLUTION.md | One pointer to the note of R-SO14. |
| R-FE4 | DESIGN-CLI.md | One pointer: the downloaded compiler is the default of the run; the note of R-SO14 can follow. |
| R-ST16 | DESIGN-CLI.md | Part 2: `tln setup` prints the note when it writes the latest compiler in the channel, with the other notes of that step (no download line). |
| R-RU1 | DESIGN-CLI.md | Part 2: `tln roc update` prints the note after the download line of the latest compiler in the channel. |
| Q742 | DESIGN.md | New settled row. |

Not changed, but checked by the tests: R-SO15, R-T30, R-NS1, R-NS2, R-C15.

## 2. Item 1: the false note (a bug)

| Step | Today | After the fix |
| --- | --- | --- |
| 1. Gather | `default-roc` is read: not set. `facts.selected` is built. | The same. |
| 2. Unpack (R-FE4, R-SO14 (2)) | Downloads the latest in the channel, writes `default-roc`. | The same. |
| 3. Select the tool compiler (R-T30) | Uses the value of step 1: not set. Rank 6 takes the newest installed compiler and prints `note: default-roc is not set, so <id>, the newest installed compiler, is used. ...` | The downloaded compiler is the selected compiler (rank Default). No note. |

Cause (for the code agent): `cli/lib/ToolFlow.roc`, `Machine.default_roc` read at gather time and `facts.selected` built before the download; the note comes from `Compiler.newest_note` through `newest_of!` and `selected_for!`.

The note stays where it is true: `tool/tc3-newest` run 3 (a compiler is installed, `default-roc` is not set, no download).

## 3. Item 2: the note of hidden newer compilers

When the download of an automatic pick (R-SO14 (2), or R-SO14 (1) when the pick is the latest in the channel; R-SO23 says which package; R-FE4 for a fetch) skips newer compilers because of `min-release-age`, Talon prints one note on stderr, once, after the download line.

| Condition | Note |
| --- | --- |
| 1 or more newer compilers of the line of the pick are hidden by `min-release-age` | Yes |
| None hidden (age `0d`, the pick is the newest, exclude list, only yanked ones are young) | No |
| The user refuses the download (exit 13) | No |
| The compiler is named (a pin, `tln roc use <id>`, `@<id>`) | No |
| A terminal draws the download line (`ok ...`) | Yes, after the drawn line |

Counted: compilers of the line of the pick (R-NS1, R-NS2: a release pick counts releases, a nightly pick counts nightlies), newer than the pick, with an asset for the host, not yanked, not a `-safe` twin, not a prerelease, not over the version limits, and hidden by `min-release-age` (with `min-release-age-exclude`, R-C15).

### Proposed output (TW24)

| Count | Text |
| --- | --- |
| 2 or more | `note: <n> newer compilers are hidden by min-release-age (<m>). The newest is <id>, released <age> ago. It is not used yet.` |
| 1 | `note: 1 newer compiler is hidden by min-release-age (<m>). It is <id>, released <age> ago. It is not used yet.` |

`<m>` and `<age>` use the units of R-C7 (`2d`, `36h`; the age rounded down, whole hours under one day). A `published_at` after the clock gives `0h` (`Age.age_text` of 0). The singular form is a proposal of this slice (the user gave the plural form).

Example, `tool/np7-u6-nothing-installed` (`tln tool install`, nothing installed), stderr after the fix:

```
downloading nightly-2026-10-12-2664a27 (73.6 MB), the default compiler
note: 6 newer compilers are hidden by min-release-age (2d). The newest is nightly-2026-10-18-5349569, released 0h ago. It is not used yet.
trying 1 installed compiler release
...
```

(The false line `note: default-roc is not set, so nightly-2026-10-12-2664a27, the newest installed compiler, is used. ...` is gone.)

### Commands that print it (from the L2 cases)

| Command | Case |
| --- | --- |
| `tln tool install` | tool/np7-u6-nothing-installed, tool/np15-u6-one-fails, tool/tc2-nothing, tool/q719-ti-allow-unpack, tool/q719-ti-unpack-then-pin |
| `tln tool reinstall` | tool/q719-tr-unpack |
| `tln tool update` | tool/q719-tu-unpack |
| `tln x` | x/q719-x-allow-unpack, x/q719-x-unpack-then-pin |
| `tln install --frozen` | closure/cl4-frozen-age |
| `tln path` | path/pt2-exclude, path/pt3-nightly-switch |
| `tln init` (deferred pick, drawn line) | init/it4-nocompiler |
| `tln upgrade` (deferred pick, drawn line) | upgrade/ur7-nocompiler |
| `tln probe --smoke` | probe/sm8-no-compiler |
| R-SO14 driver (`norank`) | norank/nr2-exclude, norank/nr3-release-first |
| `tln setup` (R-ST16, part 2; no download line) | setup/st8-first-default, setup/st11-exclude |
| `tln roc update` (R-RU1, part 2) | roc/up1-update, roc/up2-exclude; L3 compilers/ru1-update, compilers/ru2-exclude-age |

Each command that reaches `NoRank.offer!` (the R-SO14 download, direct or deferred by R-SO22) can print it. Part 2 (the user, 2026-12-22): also `tln setup` and `tln roc update`. Not: the proxy, an R-SO14 (1) pick older than the latest, `tln roc install @latest`, R-UP6, R-SO13, R-T29 (c).

### Part 2: where the note goes

| Command | Place | No note |
| --- | --- | --- |
| `tln setup` | stderr, with the notes of the default step (after the R-C16 note and the R-NS2 note) | `default-roc` set, a repair (R-SO24 case 3), an unread list, nothing hidden |
| `tln roc update` | stderr, after the download line (CI: no download line, at its place) | no download (`<id> is the newest`, the R-RU2 line of a young default), nothing hidden |

## 4. Tests

### L0 (`tests/unit/HiddennewerTest.roc`, driver `tests/unit/l0-43.roc`)

New names (a proposal for the code agent; the header comment of the test file has the full signatures):

| Name | Rules |
| --- | --- |
| `Toolchain.hidden_note : { id, releases, now, min_age, exclude, yanked } -> Try(Str, [None])` | R-SO14 R-C7 R-NS1 R-NS2 R-C15 |
| `ToolCompiler.selected_after_unpack : { default : Str, unpacked : Try(Str, [None]) } -> Str` | R-SO24 R-SO15 R-FE4 |

| Expect | Rows |
| --- | --- |
| 1: text | 2 hidden, 1 hidden (singular), 3 hidden by `3d`, setting `36h`, yanked newest skipped, published after the clock (`0h`) |
| 2: no note | the pick is newest, `0d`, exclude `roc-lang/nightlies`, only yanked are young, no host asset, `-safe` twin, the pick is newest of the young ones |
| 3: lines | release pick counts 0.1.2 only (not a young nightly, prerelease, `5000.0.0`), yanked young release, nightly pick ignores a young release, nothing newer |
| 4: default after unpack | not set + download, set + download, set + none, not set + none, with `selected_of` (rank 2 wins; rank 6 before PATH) |

### L2

| Case | Rules | Change |
| --- | --- | --- |
| tool/np7-u6-nothing-installed, tool/np15-u6-one-fails, tool/tc2-nothing, tool/q719-ti-allow-unpack, tool/q719-ti-unpack-then-pin, x/q719-x-allow-unpack, x/q719-x-unpack-then-pin | R-SO24 R-SO15 R-FE4 R-SO14 R-C7 | False note removed; one `list_dirs $HOME/.cache/roc/toolchains` (the newest lookup) removed from calls.log; hidden note added. |
| tool/q719-tr-unpack, tool/q719-tu-unpack | R-SO14 R-C7 | Hidden note added. |
| closure/cl4-frozen-age, init/it4-nocompiler, norank/nr2-exclude, norank/nr3-release-first, path/pt2-exclude, path/pt3-nightly-switch, probe/sm8-no-compiler, upgrade/ur7-nocompiler | R-SO14 R-C7 | Hidden note added (nr2: 3 runs, nr3: 4 runs, ur7: 2). |
| tool/q742-ti-none-hidden (new) | R-SO14 R-C7 R-SO24 R-SO15 R-FE4 R-T30 | Guard: `TALON_NOW` 2026-10-21, the pick is the newest nightly: no hidden note, no false note. |

Each changed `rules` file has a paragraph `Slice 338 (...; hand edit, red until the code lands)`. Guards with no change: fetch/fe-flow, fe-flows, fe-none, install/in2, norank/nr1, probe/pn1, verify/vn1, proxy/px5, tool/tc3-newest (run 3 keeps the true note), the refused runs (sm8 run 1, q719-ti-allow-unpack run 1), the nightly runs of nr3 (the young release is of the other line).

Part 2 (setup, roc update):

| Case | Rules | Change |
| --- | --- | --- |
| setup/st8-first-default | R-ST16 R-RU1 R-C7 R-SO14 | Run 5 (home2, the age hides nightly-2026-10-21-601b54c, 36h): note added. The comment of run 5 in `fx/commands` says so (this case has no `rules` file). |
| setup/st11-exclude | R-ST16 R-SO14 R-C7 | Runs 2 and 3: note added. Run 1 (the pattern lifts the age) and run 4 (no default): none. |
| roc/up1-update | R-RU1 R-SO14 R-C7 | Run 6 (home4, TALON_NOW 2026-10-19T12:00Z): the plural note (2 hidden, 21h). Other runs: the newest is downloaded, or no download. |
| roc/up2-exclude | R-RU1 R-SO14 R-C7 | Runs 1 and 3: the singular note. Runs 2, 5, 6 (pattern) and 4 (no download): none. |

Part 3 (Q742-5, `--quiet`; and 2 setup cases):

| Case | Rules | Change |
| --- | --- | --- |
| tool/q742-ti-quiet (new) | R-FL4 R-SO14 R-C7 R-T30 R-FE4 | The world of np7-u6 with `--quiet`: the download line stays, no hidden note. Made with UPDATE=1, then the note line removed by hand. |
| roc/q742-up-quiet (new) | R-FL4 R-RU1 R-SO14 R-C7 | Run 1 of up2-exclude with `--quiet`: no hidden note. Made with UPDATE=1; the walk lines above `$WORK` removed by hand (TW21). |
| registry/rd31-setup-default-release, registry/rd37-setup-yanked | R-ST16 R-SO14 R-C7 R-NS1 R-NS2 | The note of the young release 0.1.2 (24 h, hidden by 2d) as the first stderr line: setup picks 0.1.1 (rd31) and 0.1.0 (rd37, 0.1.1 yanked). Found by the code agent; it agrees with R-SO14 and R-ST16. |

Guards of part 2 with no change: roc/rc1-update-release-newest (a hidden newer release, but no download: the R-RU2 line only), roc/rc2 to rc12, roc/up3-project-hint, channels/ch15-update (no download or nothing hidden), channels/ch08-bare-nightly, ch08-named-latest, ch11-young, roc/us6-exclude-steps (`roc install @latest`, `roc use`: out of scope, no note), setup/st8 run 3 (the pick is the newest).

L3: part 1 has no change. Part 2 edits by hand (predicted): compilers/ru1-update and compilers/ru2-exclude-age, `expect/stderr`, the note after each `downloading nightly-2026-10-14-38a3029` line (2 in each), with a `# Slice 338 ... predicted` line in `cmd`. compilers/cv1-first-seen and ri1-install-flow (`roc install @latest`) stay without a note.

### How the expected files were made

The expected text was predicted, not baked with `UPDATE=1`. A scratch prototype in `.tmp/s338` (`Toolchain.hidden_note`, a marker note in `NoRank.offer!`, a marker in `newest_of!`) gave the actual output; `research/slice-338/place_notes.py` and `research/slice-338/merge_notes.py` moved each note to its place and applied only the note lines to the expected files. Part 2: markers in `RocInstall.offer_line!` (`@latest`), `RocInstall.latest!` and `RocManage.update_fetch!` (download or no download), placed by `research/slice-338/place_update_notes.py`. Every changed expected file was read. No `/home/` path.

## 5. Red results (real tree, 2026-12-22)

| Layer | Result |
| --- | --- |
| L0 `l0-43.roc` | Compile error: `lib.Toolchain.hidden_note does not exist`, `lib.ToolCompiler.selected_after_unpack does not exist`. With the 2 names in the prototype: `All (4) tests passed`. |
| L2 (19 cases) | 18 FAIL, 1 pass (tool/tc3-newest). Each fail: the hidden note is missing; in the 7 bug cases and the new guard also the false note and the extra `list_dirs`. |
| L2 (all) | `commands: 1216 passed, 18 failed`: only these 18 cases fail. |
| L2 (all), with part 2 (cli at HEAD) | `commands: 1212 passed, 22 failed`: the 18 above and roc/up1-update, roc/up2-exclude, setup/st8-first-default, setup/st11-exclude. Each new fail: only the hidden note lines are missing. |
| L3 fast set (cli at HEAD) | `scenarios: 154 passed, 2 failed, 29 skipped`: compilers/ru1-update, compilers/ru2-exclude-age, only the note lines. |
| L0 | No change in part 2: setup and roc update use `Toolchain.hidden_note` as it is. |

## 6. Out of scope

- The text of the R-NS2 note when no release is allowed (`Toolchain.start_note`): not changed.
- A pick of R-SO14 (1) older than the latest, the proxy, `tln roc install @latest`, R-UP6, R-SO13, R-T29 (c): no note (the user, 2026-12-22).

## 7. Questions (TW17)

Answered by the user, 2026-12-22: Q742-1 (an R-SO14 (1) pick older than the latest: no note), Q742-2 (the proxy: no note), Q742-3 (`tln setup`: the note), Q742-4 (`tln roc update`: the note; `roc install @latest`, R-UP6, R-SO13, R-T29 (c): no note).

| # | Question | Where |
| --- | --- | --- |
| Q742-5 | `--quiet`: does it hide the note? Answered by the user, 2026-12-22: yes, in every place, as the note of R-C16 (R-FL4). Tests: tool/q742-ti-quiet (red today), roc/q742-up-quiet (a guard). | R-SO14, CLI R-FL4 |

Review point (not a question): fixture nightlies with a `published_at` after `TALON_NOW` (the tool and x cases) give `released 0h ago` and count as hidden.
