# 302 A PATH fork roc in a project with no pin

Phase: P2. Status: tests (red, waiting for the human review), 2026-12-09. Design: Q708 (the part that slice 301 left open), Q709 (the 4 rulings of section 5, written by TalonRegistry). Rules (Design): R-PH8. Rules (CLI): R-CH6, R-CH9, R-CH14, R-CH15, R-PD18, R-PD19, R-U3. Rules (Resolution): R-SO10, R-SO11, R-RP3.

Reason: slice 301 made a header pin `nightly-<name>-<date>-<sha>` work. The `roc` on `PATH` of the user is the fork build, and a project with no `roc:` entry has no pin yet. R-PH8 says that Talon writes the id of the `PATH` roc, and that a build of a header-pinnable user channel is written as its tag text, in an app only.

## 1. Scope

| Topic | Behavior (the user decision of 2026-12-09 and Design R-PH8, Q708) |
| --- | --- |
| Input | A project with no `roc:` entry. The `roc` on `PATH` reports a tag `nightly-<name>-<date>-<sha>`. No `default-roc` and no installed compiler (else rank 6 selects first, R-SO9). |
| Counts as a build | A `[channels.<name>]` table with the `tag-prefix` `nightly-<name>-` in the project `talon.toml` (looked up first) or in `config.toml`, in the order of the R-CH6 header pin (Q709 Q2). The `PATH` roc then has the id `<name>-<date>-<sha>`. It needs no list and no download, so R-CH11 (exit 19 for a project-only table) does not apply. |
| No probe | Talon does not check that the fork reads its own pin (R-CH6). |
| No table, or 2 tables of `config.toml` and none in the project | A local build (R-SO11): no compiler for rank 7, never written, never run. Guard case, green today. |
| `roc use <PATH build>` | The baseline and the candidate run on the `PATH` roc (R-U3). The header gets the tag text. `talon.toml` gets the table (R-CH14 item 5). No `[toolchain] roc` key. |
| Default app | The header is added first (R-PD19). Then the entry `roc:` with the tag text. |
| `--json` | The same `data` fields as slice 301. Human text on stderr (R-OUT4). |
| Package or platform | The header gets no pin. The root `talon.toml` gets `[toolchain] roc = "=<id>"` (and the table), as R-CH6 does (Q709 Q1). |
| `upgrade roc` | As with an official `PATH` nightly (Q709 Q3): the command reads the channel list and moves to the newest build. It writes the tag text in an app header, and the key in `talon.toml` for a package or platform. When the `PATH` build is the newest: `nothing to change`, nothing written. |
| Other commands | Only `roc use` and `upgrade roc` write the pin (Q709 Q4). `install`, `add`, `update` and `remove` use the `PATH` roc and write no `roc:` entry. |

## 2. What the code does today (slice 301, found by the test run)

| Step | Fact |
| --- | --- |
| 1 | `Install.compiler!` calls `OnPath.file!(fx, roots, [])`: no channel tables. |
| 2 | `Channel.path_build` then gives `Err(NoCompiler)` for each fork tag. |
| 3 | So `roc use` and `upgrade roc` act as if no compiler is on `PATH`: they pick an official nightly (R-SO14) and need the official list (exit 15 with no network, exit 13 with no consent). |
| 4 | `Pin.decide` writes a held id only when `is_compiler_id(id)` (a nightly or a release). A channel id `<name>-<date>-<sha>` is never written, and the tag text is not made. |

## 3. Tests

| Layer | Case | Checks | State |
| --- | --- | --- | --- |
| L0 | `tests/unit/PathpinTest.roc` (driver `tests/unit/l0-28.roc`). `Channel.path_pin : { id, config, project, kind } -> [Header(Str), Key(Str), NotWritten]` (new, proposed): nightly and release give `Header(id)` for each kind; a fork build in an app gives `Header(tag text)`; in a package or platform it gives `Key(id)`; a build of a channel that is not header-pinnable gives `Key(id)` in an app too; no table or a local id give `NotWritten`; a table only in the project works (project first) | R-PH8 R-CH6 R-SO11 R-R4, Q709 Q1 Q2 | red: `Channel.path_pin` does not exist (19 calls), and the new `Channel.path_build` form has too few args (9 calls) |
| L0 | same file, last expect: `Channel.path_build : { id, config, project } -> Try(Str, [NoCompiler])` (the new form replaces `path_build : Str, List(E)` of slice 301): one table, project-only table, the project table first, no table, another prefix, 2 tables in `config.toml`, nightly, release | R-SO10 R-SO11, Q709 Q2 | red with the same errors |
| L3 | `tests/scenarios/compilers/ph8-path-fork-roc-use`: `roc use <PATH build>` on an app and a default app, table in `config.toml`, store empty | R-PH8 R-CH6 R-CH14 R-SO10 R-PD18 R-PD19 R-U3 | red: exit 15, the `PATH` roc is no compiler |
| L3 | `ph8-path-fork-roc-use-json`: the same with `--json` | R-PH8 R-J3 R-OUT4 | red, the same reason |
| L3 | `ph8-path-fork-project-table`: the table only in the project `talon.toml`; `roc use <PATH build>` writes the header tag, `talon.toml` is unchanged | R-PH8 R-CH6 R-CH11 R-SO10, Q709 Q2 | red: exit 19 (`talon.toml uses compiler channel reify-nightly`, the R-CH11 stop), the header is not written |
| L3 | `ph8-path-fork-package`: `roc use <PATH build>` in a package: the key `[toolchain] roc = "=<id>"` and the table in `talon.toml`, the header is not changed | R-PH8 R-CH6 R-CH14, Q709 Q1 | red: exit 15, no `talon.toml` |
| L3 | `ph8-path-fork-upgrade-roc`: `upgrade roc` with the `PATH` roc R1 (older), the channel list R1 and R2, R2 downloaded from a fake archive (`given/http/dl`, hand made, 585 bytes). An app gets the tag of R2 in the header; a package gets the key. The baseline runs on the `PATH` roc | R-PH8 R-CH15 R-CH6 R-DL1, Q709 Q1 Q3 | red: exit 2 `no GitHub repository roc-lang/nightlies`: the `PATH` fork roc is no compiler, so the official list is read |
| L3 | `ph8-path-fork-upgrade-newest`: `upgrade roc` with the `PATH` roc R2 (the newest), app and package: `nothing to change`, nothing written, roc.log has only `version` | R-PH8 R-CH15, Q709 Q3 | red: exit 2, the same reason |
| L3 | `ph8-path-fork-add`: `tln add acme/util` with a fork `PATH` roc and a table: the util entry is written, no `roc:` entry, no `talon.toml`, the `PATH` roc ran `check` | R-PH8 R-RP3, Q709 Q4 | red: exit 2, the `PATH` roc is no compiler |
| L3 | `ph8-path-fork-local`: no table (config dir c0) and 2 tables (c2): `roc use <nightly>` and `upgrade roc` never run or write the `PATH` fork roc. Each step prints only its exit code and the kind of its error | R-PH8 R-SO11 R-SO10 | guard, green today; `expect/` written with `UPDATE=1` on this new case and read by hand |

Run: `roc test tests/unit/l0-28.roc` and `tests/run.sh ph8-`, both capped, `TMPDIR` in `.tmp/`.

## 4. Output (proposed, TW24, for the human review)

| # | Text or field | Where |
| --- | --- | --- |
| O1 | The lines of `roc use` for a PATH fork build are the lines of slice 301 (`check: passed`, `build: passed`, the 2 file blocks, `the roc pin is now <tag text>`). No new line, and no note about the `PATH` roc. | `ph8-path-fork-roc-use`, stderr empty |
| O2 | `--json` `data.id` is the id of the ref (`reify-nightly-2026-11-30-dcc7c46`), not the tag text. `files` has `talon.toml` (previous `null`) then `main.roc` (previous `null`, no old entry). `probes` is 3, `downloads` is 0, `header_added` is false. | `ph8-path-fork-roc-use-json` |
| O3 | Calls of the `PATH` roc in the first case: `version` 1 (the cache `path-roc.json` answers later runs: 0), `check` 2 (baseline, candidate), `build` 1. | `ph8-path-fork-roc-use` |
| O5 | `upgrade roc` that moves a `PATH` build: the lines are those of slice 301 (`check: passed`, `build: passed`, the file block `+ roc: <tag text>`, `resolved at ...`); for a package `check: passed` and `+ [toolchain] roc: =<id>`. The download line on stderr is `downloading reify-nightly-2026-11-30-dcc7c46 (585 B)`. The count `<n> probes` is masked in the case. |
| O6 | `upgrade roc` with the `PATH` build as the newest prints `nothing to change`, the text of the official case (no table or key written). |
| O7 | `roc use` in a package: the lines of slice 301 (`+ [toolchain] roc: =<id>`, `+ [channels.reify-nightly]`, `the roc pin is now =<id> (in talon.toml)`), with 2 `check` calls of the `PATH` roc and no `build`. |
| O8 | The order of the key and the table in a new `talon.toml` of a package is `[toolchain]` then `[channels.*]` (as slice 301). In the `upgrade roc` case the key is added after the existing table (the hunk of `tree.diff`). |
| O4 | The default app step prints the line `$PROJECT/dflt/main.roc: added the header app [main!] {}` after the `talon.toml` block (order of slice 301). | same |

## 5. Rulings (Design Q709, from the user; the questions Q1 to Q4 are closed)

| # | Question | Ruling | Tests |
| --- | --- | --- | --- |
| Q1 | What does R-PH8 write for a package or platform with a `PATH` fork roc? | `roc use` and `upgrade roc` write `[toolchain] roc = "=<id>"` in the root `talon.toml`, as R-CH6 does. The header gets no pin. | `PathpinTest` (`Key`), `ph8-path-fork-package`, the package step of `ph8-path-fork-upgrade-roc` |
| Q2 | Does a table only in the project count? | A table in the project `talon.toml` (first) or in `config.toml` makes the `PATH` fork roc a channel build, in the order of the R-CH6 header pin. R-CH11 exit 19 does not apply: no list and no download. | `PathpinTest` (`project` input), `ph8-path-fork-project-table` |
| Q3 | `upgrade roc` with no pin and a fork `PATH` roc | As with an official `PATH` nightly: read the channel list, move to the newest build, write its tag (app header) or the key (package, platform). The newest `PATH` build: `nothing to change`, nothing written. | `ph8-path-fork-upgrade-roc`, `ph8-path-fork-upgrade-newest` |
| Q4 | Which commands write the `PATH` fork pin? | Only `roc use` and `upgrade roc`. `install`, `add`, `update` and `remove` use the `PATH` roc and write no pin. | `ph8-path-fork-add` |

Design text (R-PH8, R-SO10, R-SO11, R-CH6) is changed by the design agent in Q709, not by this slice.

## 6. Code for the code agent (a proposal, not a test)

| Item | Note |
| --- | --- |
| `Install.compiler!` and `OnPath.file!` | Pass the channel tables of `config.toml` (today `[]`). |
| `Channel.path_pin`, `Channel.path_build` | `path_pin` is new and pure, `path_build` gets a `project` input (signatures in `PathpinTest.roc`). `Pin.decide` writes through `path_pin`: `Header` into the `roc:` entry, `Key` into the root `talon.toml`. |
| Callers | Each caller of `Install.compiler!` and `OnPath.file!` passes the project tables and the `config.toml` tables. A lock command (`add`, `install`, `update`, `remove`) writes no pin for a fork build. |
| Files | `cli/lib/Install.roc`, `OnPath.roc`, `Pin.roc`, `Channel.roc`, `RocUse.roc`, `Upgrade.roc` (and the other callers of `Install.compiler!`: ProbeFlow, Verify, Remove, Update, PublishFlow, EvidenceFlow). |

## 7. Code (code agent, 2026-12-09)

| File | Change |
| --- | --- |
| `Channel.roc` | `path_build : { id, config, project }` (the project tables first). New `path_pin` (pure). Helper `plain_release`. |
| `OnPath.roc` | `file!` takes `{ config, project }`. New `found!`: the loop, with the id as the `PATH` roc reports it. |
| `Install.roc` | `compiler! : Fx, Roots, Try(Project, [None]), Bool`. Only for a fork tag: one more `read_files!` of the root `talon.toml` and `config.toml`, then `Channel.path_build`. Other ids make no new call, so the L2 call logs do not change. All callers pass the project (`ProbeFlow.bare!` passes `Err(None)`). |
| `RocUse.roc` | `roc use`: the `PATH` channel build counts as installed (`named!`), and a project-only table is enough for it (`user_table` gets the `PATH` id). `upgrade_user!` gets `Path(id, compiler)`: `NotPath` when a member has a pin or `ResolveSelect.peek!` selects another compiler; the edit is what `Channel.path_pin` says; no newer build is `Kept` (`nothing to change`); the lines are `header_lines` (with `user` from the plan, so a package gets `+ [toolchain] roc: =<id>`). |
| `Upgrade.roc` | `upgrade roc` with no user pin and no `ROC_TOOLCHAIN` asks `Install.compiler!` once. A channel build goes to `upgrade_user!` with `Path`; else (and on `NotPath`) `Update.resolve_with!` gets the answer, so the calls are not made twice. |
| `Update.roc` | New `resolve_with!` (`resolve!` calls it with `Ask`). |
| `Base.roc`, `Proxy.roc` | The project tables go to `OnPath.file!` (D4). |
| `Fetch.roc`, `ToolFlow.roc` | The new `OnPath.file!` form, with no tables of the project. |
| `ResolveLoad.roc` | The `PATH` build counts as installed for the trust of a header pin (D4). |
| `Pin.roc` | No change: `Pin.decide` already writes no channel id, so `add`, `install`, `update`, `remove` write no pin (Q4). |

## 8. Disputes, verify results

| # | Fact | Result |
| --- | --- | --- |
| D1 to D3 | Defects of the cases `ph8-path-fork-project-table`, `-roc-use-json`, `-upgrade-roc`, `-upgrade-newest` (`roc.log`, `grep -c` under `sh -e`, a hunk of `pkg/talon.toml`) | The test agent corrected the cases. |
| D4 | The proxy and Q709 Q2 | Design Q711: the proxy follows Q709 Q2. `Base.choose!` and `Proxy.choose!` give the project tables to `OnPath.file!`. New `Base.untrusted_pin`: when a header fork pin has its table only in the project and its build is not installed, the proxy asks for the `PATH` roc before `header_pin!`. When the `PATH` roc is that build, it counts as installed (no R-CH11 stop), and `choose!` uses the same answer (`known`). `ResolveLoad.load!` and `RocUse.header_pins` also count the `PATH` build as installed. |
| D5 | `--json` `data.id` | Design Q711: the text written as the pin (the tag text in an app header, the id after `=` in a key). `roc use` gives `ManageUse` the pin text, as slice 301 did. |

Verify: `roc check`, fmt check: pass. Close set (`check fmt l0 l2 l3`): check, fmt, l2 pass. l0 fails only `l0-30` (slice 304). l3: 140 passed; it fails only `tools/tf1` to `tf8` (slice 304). All `ph8-` cases and `ch6-path-fork-tag` pass.
