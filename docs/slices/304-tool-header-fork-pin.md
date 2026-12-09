# 304 A fork tag in the app header of a tool

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-09. Design: Q709 ruling 5, Q710 (3 rulings of 2026-12-09, added after the first review), Q708. Rules (CLI): R-CH6 (last 3 sentences and the details of Q710), R-CH8, R-T5, R-T7, R-T23, R-T30, R-CH9, R-T11, R-T12, R-T16, R-T25, R-NI8, R-NI17, R-DL1, R-X1. Rules (Resolution): R-SO10.

Reason: Q709 ruling 5. The app header of a tool (`tln tool install`, `tln tool update`, `tln x`) can have `roc: "nightly-reify-2026-11-30-dcc7c46"`. Today the tool code compares that text with the official ids of `Launch.toolchains!`. So the tag is `Missing` and `ToolInstall.want` gives `Install` (a download of a build that has no source) or a consent stop, also when the build is installed.

## 1. Scope

| Topic | Behavior (Design Q709 ruling 5, R-CH6) |
| --- | --- |
| Mapping | The tag is mapped to its `[channels.*]` table by the `tag-prefix` (`Channel.header_channel`): the project `talon.toml` first, then `config.toml`. Only for a header-pinnable tag (`nightly-<name>-<date>-<sha>`). |
| Build installed | Talon uses it: the id of the build (`reify-nightly-2026-11-30-dcc7c46`) is the compiler of the build. No prompt (R-T12). `tools.json` records the build id in `build.nightly` (R-T5, proposal P3). |
| Build not installed | Exit 13 with the existing not-installed text and the build id (proposal P1). No build, no download, for each answer: `--yes`, `--roc pinned`, `--allow-downloads`, `TALON_AUTO_INSTALL=yes`. |
| Commands | `tool install`, `tool update`, `x` (R-X1: the same choice as `tool install`). |
| Never | Talon never downloads a user-channel build for a tool (also not in the prompt of R-NI8 and R-NI17). |
| No table (Q710 (1), R-CH6, R-CH8) | No table has the `tag-prefix`, or 2 tables of `config.toml` have it and no project table: exit 2 with the unknown-channel text (names `<name>` of the tag), or the two-tables text of `Channel.two_tables_text`, as for a project header pin. |
| Not installed (Q710 (2)) | Exit 13 with the not-installed text, also at a terminal. Talon tries no other installed compiler (no R-T30 ladder, also not with `--roc installed`) and shows no R-NI8 prompt. |
| Other commands (Q710 (3)) | `tool rebuild`, `tool update` of a release that did not change, and `tool install --git` follow the rule of `tool install`: map the tag, use the installed build, record its build id in `tools.json`, refuse when the build is not installed. |
| Not in this slice | `tln run` and project tools (`RunTools`, `ToolsPlan`: they use `ToolCompilerFlow.choose!`, so the fix of `choose!` reaches them, but no case checks them). Q-304-4. |

## 2. Code (where the change goes; from a read of the code, the code agent decides)

| Place | Fact |
| --- | --- |
| `ToolInstall.compiler` (`cli/lib/ToolInstall.roc`) | Tests `installed.contains(pin)`. New `compiler_for` maps the tag first. |
| `ToolCompilerFlow.choose!` (`cli/lib/ToolCompilerFlow.roc`) | Reads `Launch.toolchains!` (official ids only) and calls `ToolInstall.compiler`. A `Missing` fork pin must not reach `ToolInstall.want` or `RocInstall.offer!`. |
| `ToolInstall.want` | `Pin.has_source("reify-nightly-...")` is true. `want` gives `Install` for `--yes`, and the consent stop for no answer. So `want` is wrong for a fork build: new `fork_missing`. |
| `ToolBuild.build_in!` (`cli/lib/ToolBuild.roc`), `ToolTry.checked!` | `Launch.toolchains!` then `Launch.program!`: a user id has no program. Use `Launch.toolchains_all!`. |
| `ToolUpdateFlow.consent!`, `ToolUpdate.downloads` | A fork-tag pin is in `downloads`, so `tool update` would ask for a download. New `downloads_for`. |
| `ToolCompiler.candidates_for` | Drops local builds. No change needed for this slice (a `Use` result has no try). |

## 3. Tests

| Layer | Case | Checks | Red now because |
| --- | --- | --- | --- |
| L0 | `tests/unit/ToolforkTest.roc` (driver `tests/unit/l0-30.roc`), `compiler_for`: 14 rows (the table in config.toml, in the project, in both; not installed; another build of the channel; no table and 2 tables, Q710 (1); official and no pin unchanged) | R-CH6, R-CH8, R-T11, R-T12 | `ToolInstall.compiler_for` does not exist |
| L0 | same file, `fork_missing`: the text and kind of the stop | R-T16, R-DL1, R-NI8 | `ToolInstall.fork_missing` does not exist |
| L0 | same file, `downloads_for`: 8 rows (no download for a fork tag; `missing` has the build ids; official pins as `downloads`) | R-CH6, R-NI17, R-T25, R-DL1 | `ToolUpdate.downloads_for` does not exist |
| L0 | same file, control: `Channel.header_channel` gives the id | R-CH6 | green now |
| L3 | `tests/scenarios/tools/tf1-fork-pin-install`: run 1 the build is installed (built with the fork build, `tools.json` has its id); runs 2 to 4 the build is not installed (plain, `--yes`, `TALON_AUTO_INSTALL=yes --roc pinned`): exit 13, no build, no compiler request | R-CH6, R-CH9, R-T11, R-T12, R-T16, R-DL1, R-NI8, R-SO10 | run 1 refuses: `the compiler nightly-reify-2026-11-30-dcc7c46 is not installed` (tag text) |
| L3 | `tests/scenarios/tools/tf2-fork-pin-x`: the same 4 runs with `tln x` | R-X1, R-X2, R-CH6, R-T12, R-DL1 | the same |
| L3 | `tests/scenarios/tools/tf3-fork-pin-update`: install 1.0.0 (official pin), `tool update` to 1.2.0 (fork tag, build installed); then the build is gone, back to 1.0.0, `tool update` refuses (also with `--allow-downloads --yes`, `TALON_AUTO_INSTALL=yes`) | R-CH6, R-T5, R-T25, R-NI17, R-DL1 | step 2 refuses with the tag text |
| L3 | `tools/tf4-fork-pin-no-table`: `tool install`, `x`, `tool update` with no table (exit 2, `unknown compiler channel reify`), and `tool install` with 2 tables in `config.toml` (exit 2, two-tables text); forku 1.0.0 (official pin) installs between | R-CH6, R-CH8, R-X1, R-T25 (Q710 (1)) | the 3 commands build the tag with the official compiler (the ladder), or exit 13 |
| L3 | `tools/tf5-fork-pin-missing-no-ladder`: the fork build is not installed, the official fake compiler is: `tool install`, `x`, `tool install --roc installed`: exit 13, no compiler call (no `build.log`), no tool installed | R-CH6, R-T16, R-T30, R-NI8, R-DL1 (Q710 (2)) | `trying 1 installed compiler release`, built with the official compiler, exit 0 |
| L3 | `tools/tf6-fork-pin-missing-tty` (tag `tty`): the same under a pseudo terminal, with the answer `1` ready for a prompt that must not come | R-CH6, R-NI8, R-T30 (Q710 (2)) | the same, and the pty draws the build line |
| L3 | `tools/tf7-fork-pin-rebuild`: install, `tool rebuild` (rebuilt with the build id), `tool update` of the newest release (up to date), then the build is gone: `tool rebuild` exit 13, also with `--allow-downloads --yes` and `TALON_AUTO_INSTALL=yes`; | R-CH6, R-T5, R-T7, R-NI17, R-DL1 (Q710 (3)) | install exits 13 with the tag text |
| L3 | `tools/tf8-fork-pin-git` (tag `linux-x64`): `tool install --git` with a fork pin in `main.roc`, `tool rebuild`, then the build is gone: `--git` of the next commit and `rebuild` exit 13 | R-CH6, R-T23, R-T5, R-T7 (Q710 (3)) | install exits 2 or 13 with the tag text |
| L3 | `tools/tf9-fork-pin-update-unchanged`: a given `tools.json` with fork 1.0.3, the newest release, and no fork build in the store: `tool update fork` and `tool update` print `fork 1.0.3 is up to date`, exit 0 (guard for Q-304-4) | R-CH6, R-T25 (Q710 (4)) | none: green now if the update does not read the pin |

Fixtures: `research/tool-fork-pin/mk-tool-git-fork.sh` (a copy of `tests/tools/mk-tool-git.sh` with the fork pin; it made the `acme/gfork` routes of tf8). `research/tool-fork-pin/mk-tool-pin.sh` (a copy of `tests/tools/mk-tool.sh` with a pin for each release; the real roc of `ROC_TAG` refuses a fork tag in `roc bundle`, so it bundles with the official pin, `repack.py` changes the pin in `main.roc`, and the name is the BLAKE3 hash of the new archive, base58; checked with the real `roc unbundle`). The 3 cases copy `given/http` from its output. The fake compilers write `<id> <dir> <args>` to `build.log`. Each case that fetches a bundle ends with `rm -rf` of the package cache and the list pages, so `expect/tree.diff` is short.
The cmd of each case moves the store dir of the fork build away for the "not installed" runs and moves it back at the end.

## 4. Output (proposed, TW24)

| # | Text | Where |
| --- | --- | --- |
| P1 | `tln: error[consent]: the compiler <build id> is not installed. Run: tln roc install <build id>.` (exit 13). It is the text of the `Refuse` row of `ToolInstall.want`, with the build id and not the tag text, because `tln roc install` reads the build id. | the 3 commands |
| P2 | The header lines of a build with the fork build are the existing ones: `platform pf/main.roc`, `building <name> <version> with <build id>`. | tf1, tf2, tf3 |
| P3 | `tools.json` `build.nightly` is the build id (R-T5: the compiler id of the build). A later `tool rebuild` then names a user build (Q-304-3). | tf1, tf3 |
| P4 | The `roc.log` of tf1 and tf2: `unbundle ...` for each bundle, and one `version` line, in run 2 (the first run with no installed compiler: the `roc` on PATH is read once, then its answer is cached, R-SO9). `Fetch.program_of!` no longer reads PATH when the selected compiler is installed (R-FE4 row 1, R-SO7), so run 1 has no `version` line. tf1 and tf2 have a `version` rule in `given/roc.tsv` (`Roc compiler version nightly-2026-10-14-38a3029`): without it the fake PATH `roc` exits 99 for `version`, no compiler can unbundle, and tln goes to the R-SO14 download (exit 2, a 404) before the pin is read. A `roc` on PATH is the realistic setup, and it is no candidate for a ladder. | tf1, tf2 |

## 5. Questions and rulings

| Id | Ruling (Design Q710, R-CH6, 2026-12-09) | Where tested |
| --- | --- | --- |
| Q-304-1 (answered) | Q710 (1): no table, or 2 tables in `config.toml` and none in the project: exit 2 with the unknown-channel text (R-CH8), as for a project header pin. | `compiler_for` rows, tf4 |
| Q-304-2 (answered) | Q710 (2): not installed gives exit 13 with the not-installed text, at a terminal too. No other installed compiler is tried, no R-NI8 prompt. | tf5, tf6 |
| Q-304-3 (answered) | Q710 (3): `tool rebuild`, `tool update` of an unchanged release, `tool install --git` follow `tool install`. | tf7, tf8 |
| Q-304-4 (answered: Design Q710 (4), end of R-CH6) | Q710 (4): the rule of Q710 (3) applies only when tln builds. When `tool update` finds that the newest release is installed, it does not read the pin: it prints `<key> <version> is up to date`, exit 0, also when the fork build is not installed. | tf9 (a guard, may be green now) |

The not-installed text is the text of P1 (build id). The text for exit 2 is the existing text of `Channel.unknown_name_text` (names the `<name>` of the tag) and `Channel.two_tables_text`.

## 6. Verify

Red run, 2026-12-09, with `tln` rebuilt from the tree after slice 303 (`.tmp/bin304/tln`, `--opt=dev`). Capped runs. The L0 driver gives 3 `does not exist` errors. A stub copy of the 3 functions in `.tmp/` passes all 4 `expect`s, so the rows are consistent. The 8 L3 cases fail now: the old code tries the official compiler for a fork tag (the R-T30 ladder: `trying 1 installed compiler release`, `built with nightly-2026-10-14-38a3029 (pin: nightly-reify-...)`), or stops with the tag text `the compiler nightly-reify-... is not installed`.

## 7. Code

| File | Change |
| --- | --- |
| `cli/lib/ToolInstall.roc` | New `compiler_for` (`Channel.header_channel`, the project tables first) and `fork_missing` (the `Refuse` text of `want`, which now calls it). |
| `cli/lib/ToolUpdate.roc` | New `downloads_for`: a fork tag or a user id is never in `downloads`; a build that is not installed is in `missing`. |
| `cli/lib/ToolCompilerFlow.roc` | New `user_build!`: for a fork tag or a user id, one `Launch.toolchains_all!` and `compiler_for` (only a fork tag reads `config.toml` and the project `talon.toml`). `Use` is the compiler; `Missing` is exit 13 (`fork_missing`); `NoTable` and `TwoTables` are exit 2. `choose!` calls it first, so no try, no prompt and no download for a fork pin. Any other pin: no call, the old steps. |
| `cli/lib/ToolUpdateFlow.roc` | `compiler_of!` (`user_build!`) in the plan of each tool: the header pin of an update (release and branch) and the recorded compiler of a rebuild. The evidence step and the consent step list with `Launch.toolchains_all!` and use `downloads_for` (a `missing` id stops with `fork_missing`). |
| `cli/lib/ToolBuild.roc` `build_in!`, `cli/lib/ToolTry.roc` `checked!` | `Launch.toolchains_all!`, so `Launch.program!` finds a user build. |
| `cli/lib/Fetch.roc` `program_of!` | An installed selected compiler (also a user build) decides row 1 of R-FE4, so `PATH` is not read (R-SO7). This removes the `version` call of tf1 run 1 and tf7 run 1. |

Result (2026-12-09): L0 `l0-30` green. L3 tf3, tf4, tf7, tf8, tf9 green. tf1, tf2, tf5, tf6 red on fixture points (see the report of the code agent): tf1 and tf2 runs 2 to 4 have no compiler for `roc unbundle` (no installed build, the fake `roc` on `PATH` has no `version` rule, and its failed `version` is cached by R-SO9), so the fetch asks for the official list (exit 2) before the pin is read; tf5 and tf6 have no `rm -rf` of the package cache and the list pages, so `tree.diff` has those files.
