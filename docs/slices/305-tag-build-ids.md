# Slice 305: the release tag is the id of a user-channel build

Status: tests (red). Design Q712 (items A to J) and Q715 (the answers to Q305-1 to Q305-8). Rules: R-CH3, R-CH4, R-CH5, R-CH6, R-CH8, R-CH10, R-CH11, R-CH12, R-CH13, R-CH15, R-CH17, R-GC5, R-GC12, R-GC14, R-NI7, R-PD12, R-SO10, R-CV6, R-TF8.

## 1. Scope

| Item | Change |
|---|---|
| A | The id of a user-channel build is its release tag `<tag-prefix><date>-<sha>` everywhere: dir name in `toolchains/`, `default-roc`, `[toolchain] roc = "=<id>"`, output. The id `<name>-<date>-<sha>` goes. An id is read from the right; the rest is the tag-prefix. |
| B | The key of a channel is (tag-prefix, source). 2 tables of one key are one channel. The project name is the name for refs. |
| C | The reserved words are a check of the tag-prefix: `nightly-` is refused, and so is a prefix that starts with `git-`, `link-`, `copy-`, `zig-`, `debug-`, `local-`, `compat-` or `stable-`. Only the exact words stay reserved names. |
| E | The name in `.talon.json` (`channel`) is not read to find the channel. |
| F, G | No migration. An old dir (its name is not the tag of its record URL) is an unknown form. `tln cache clean` lists it with its size and asks before it removes it. |
| H | An installed build with no table is used (proxy, `roc +<id>`), and GC keeps it. |
| I | 2 tables of one key in one file: both names work; output uses the first table. |
| J | 2 tables with one prefix and 2 sources: the table read is exit 19 (proxy, commands); GC warns and goes on. |
| add | The prefix checks of `roc channel add` run before the network with `--tag-prefix`, else after the list read (ruling of TalonRegistry). |

Not in scope: code (TW18), worker, registry.

## 2. Test list (new)

| Layer | Test | Rules | Red today because |
|---|---|---|---|
| L0 | `tests/unit/ChanneltagTest.roc` (driver `l0-31`): reserved prefixes, `prefix_given`, `prefix_taken`/`taken_text`, `source_conflict` by prefix, `conflict_text`, `update_ref` by tables, `bad_selector_text`, `old_dir` | R-CH4 R-CH5 R-CH8 R-CH12 R-CH13 R-CH15 R-CH17 | 13 "does not exist" and 4 type mismatches; `tag_prefix_check` gives `Ok` for all reserved prefixes |
| L0 | `ChannelidTest` (moved to `l0-31`): `parse_id` returns `prefix`, not `name` | R-CH5 | type mismatch (no field `prefix`) |
| L0 | `ChannelfileTest` new expect: `compare` of 2 files with one prefix and 2 sources | R-CH10 R-CH13, Q712 (B), (J) | `compare` gives `Ok` |
| L0 | `ChannelreadTest`: reserved prefix at read (exit 19), 2 sources (exit 19), same source `Ok` | R-CH4 R-CH10, Q712 (C), (J) | the read gives `Ok` / the old reserved-name failure |
| L0 | `ChannelheaderTest` rewrite: `header_channel` gives the tag as id, `NoTable(prefix)`, first table for one key; tag counts as nightly for the switch | R-CH5 R-CH6, Q712 (A), (I) | the old id, `TwoTables` |
| L2 | `channels/ch12-add-prefix-key` | R-CH12 (5) R-CH4 R-CH13 | run 1 requests acme/roc-other; run 2 adds mine2; nightly- is accepted; 2 prefixes nightly-, nightly-reify- |
| L2 | `clean/cn305-old-dirs` | R-CH17 R-GC5 R-GC12 R-GC14 R-NI7 | `roc list` lists the 2 old dirs and not the tag dir; `cache clean` does not offer the old dirs |
| L3 | `compilers/ch6-header-pin-proxy` new p3 run (installed, no table) | R-CH6 R-CH13, Q712 (H) | the whole case fails earlier (`default-roc: must be a full compiler id`) |
| L3 | `cache/ch17-gc-header-pin` rework: H (p3 kept, no warning), J (p4 warns, project + config), old dir never listed | R-CH17 R-GC5, Q712 (G), (H), (J) | GC lists and removes the old dir; p3 warning |

### 2.1 Tests of the Design Q715 rulings

| Ruling | Layer | Test | Rules | Red today because |
|---|---|---|---|---|
| (1) dir with no record or a non-GitHub URL | L0 | ChanneltagTest `old_dir` rows (new field `record : [NoRecord, Url(Str)]` and `config`) | R-CH17 (1) | `Channel.old_dir` does not exist |
| (1), (2) | L2 | `clean/cn305-old-modes` (dry run; `--json` and plain with no terminal keep the old dirs; TALON_AUTO_INSTALL=yes and `--yes` remove them) | R-CH17 (1), (2), R-GC12, R-GC14, R-NI7, R-J3 | the old dirs are never listed: "would free 11 B", "nothing to remove", no `kept` field |
| (2) | L0 | ChanneltagTest `Clean.old_action`, `kept_line`, `kept_note` | R-CH17 (2) | the names do not exist |
| (3) | L0 | ToolforkTest 2 new rows: no table, installed: `Use(id)` | R-CH6, Q715 (3) | `Missing` with the old id |
| (3) | L3 | `tools/tf4-fork-pin-no-table` run 6: the build is installed, no table: `tool install` builds with it | R-CH6 | "unknown compiler channel reify", the old code downloads |
| (4) | L0 | ChanneltagTest `Channel.unknown_pin_text` | R-CH17 (3), R-CH8 | does not exist |
| (4) | L2 | new `channels/ch17-old-default` (old default-roc id, exit 2, text + hint); hint line added to ch06-pin-trust, ch08-step-unknown, ch15-update-errors | R-CH17 (3), R-CH8, R-CH15 | the old code reads the list of reify-nightly |
| (5) | L2 | new `channels/ch17-gc-dup` (2 tables in config.toml, 2 projects pin the build: one warning per GC run) | R-PD12 | no warning |
| (6) | L2 | `channels/ch12-add-prefix-key` run 1 now also has an installed fork- build of another source: the prefix text, no store read | R-CH12 | run 1 sends a request |
| (7) | L2 | new `channels/ch13-install-first` (tables rn then reify, one key: the records say `rn`) | R-CH13, R-CH10 | the old code installs `reify-2026-11-03-1708298` and fails the id install |

Also fixed: old ids `mine-…` left by the first migration in the calls.log or tree.diff of ch17-gc, ch17-gc-pin, ch17-gc-ws and ch15-list, and the jobs needle of ch13-default-by-id and ch08-step-unknown.

## 3. Changed existing cases

All ids `<name>-<date>-<sha>` were changed to the tag of the table (`research/slice-305/migrate.py`); dirs were renamed. Red reason of most: the old code says `'=nightly-reify-…' is not a compiler range`, `default-roc: must be a full compiler id`, or reads the official list for the tag.

| Group | Cases | Reason |
|---|---|---|
| L2 channels, ids migrated (red) | ch06-pin-trust, ch07-pin-atleast, ch07-pin-download, ch07-pin-download-atleast, ch07-pin-exact, ch07-pin-warn, ch07-proxy-trust, ch07-proxy-warn, ch08-named-latest, ch08-step, ch08-step-name, ch08-step-trust, ch11-install, ch11-no-default, ch11-project-only, ch11-switch-off, ch11-young, ch12-add-noasset, ch12-add-nobuild, ch12-add-page1, ch12-add-prefix, ch13-default-by-id, ch13-rm, ch14-use-fail, ch14-use-stop, ch15-list, ch15-remove, ch15-update, ch15-update-switch, ch15-upgrade-switch, ch16-registry-set, ch17-gc, ch17-gc-pin, ch17-gc-ws, sy31-roc-drop; publish/pu31-default-roc-user-installed | Q712 (A) |
| L2 new unknown text (TW24) | ch06-pin-trust (run 6), ch11-unknown (runs 2, 3), ch14-use-unknown, ch08-step-unknown, ch15-update-errors (run 1) | an id with no table that is not installed names its tag-prefix |
| L2 add, calls order | ch12-add, ch12-add-forms, ch12-add-json, ch12-add-noasset, ch12-add-nobuild, ch12-add-offline, ch12-add-order, ch12-add-page1, ch12-add-prefix | the `list_dirs toolchains/` call moves after the list read, or goes when no prefix is known (`research/slice-305/move_toolchain_list.py`) |
| L2 add, other | ch12-add-forms (prefixes two-, three-), ch12-add-errors run 3 (reserved prefix, exit 2), ch12-add-order (2 runs, exit 19 by prefix), ch12-add-conflict (rework, conflict after the list read), ch08-bad-selector (hint with the tag) | R-CH12 (5), Q712 (B), (C) |
| L2 guards (changed, green) | ch07-no-user, ch08-bare-nightly, ch11-builtin-free, ch13-add-copy, ch13-rm-alias, ch15-upgrade-errors, sy9-channel-words | ids or records only |
| L2 unchanged | ch14-use, ch14-use-ref, ch15-upgrade, ch15-upgrade-fallback, ch15-upgrade-young | prefix `reify-`: the ids are the same |
| L3 migrated (red) | compilers/ch14-header-pin-use, ch14-header-pin-workspace, ch15-header-pin-upgrade, pd19-default-app-roc-use, ph8-path-fork-package, ph8-path-fork-project-table, ph8-path-fork-roc-use, ph8-path-fork-roc-use-json, ph8-path-fork-upgrade-roc, px8 to px16; tools/tf1 to tf9 | Q712 (A); `.talon.json` added or given GitHub tag URLs (px8, px9, px15, px16) |
| L3 2 sources → exit 19 | compilers/ch6-header-pin-proxy (c2), ch6-path-fork-tag (c2), ph8-path-fork-local (c2), tools/tf4 (run 5) | Q712 (J) |
| L0 migrated | ChannelidTest, ChanneldefaultTest, ChannelrangeTest, ChannelswitchTest, ChannelusepinTest, ChannelrefTest, ChannelinstallTest, ChanneladdTest, ChannelreleaseTest, ChannelTest, PathpinTest, ToolforkTest, SafeEvidenceNewTest, SafeRocTest, SafeTwinTest; PublishTest (guard row: a tag stays local) | Q712 (A), (B), (C) |

## 4. TW24 proposals

| Where | Text or flow |
|---|---|
| unknown id | `tln: error[usage]: unknown compiler channel for <id>: no channel table has the tag-prefix <prefix>. Add it: tln roc channel add <name> <URL> --tag-prefix <prefix>` (exit 2) |
| add, reserved | `<prefix> is a reserved tag-prefix. A tag-prefix must not be nightly- and must not start with git-, link-, copy-, zig-, debug-, local-, compat- or stable-, because the tag is the build id.` (exit 2, before the network) |
| add, taken (other source) | `the tag-prefix <p> is the tag-prefix of channel <n> already. A tag-prefix names one channel: pass another --tag-prefix, or remove <n> first: tln roc channel remove <n>` (exit 2) |
| add, taken (same source) | `github.com/<src> with the tag-prefix <p> is already added as channel <n>. Use the name <n>, or remove it first: tln roc channel remove <n>` (exit 2) |
| add, installed conflict | `channel <n>: installed builds with the tag-prefix <p> record the source <rec>, not <src>`, hint `Remove them with tln roc remove <id>.` (exit 19) |
| table read, 2 sources | `<file>:<line>: channels.<a>: the tag-prefix <p> is also the tag-prefix of channels.<b> (line <l>), with another source (<b-src>, not <a-src>). One tag-prefix is one channel: remove one of the tables.` (exit 19; `in <file>:<l>` when the other table is in the other file) |
| GC, 2 sources | `warning: <main.roc> pins roc "<id>", but 2 compiler channels have the tag-prefix <p> and 2 sources: <a> (<src>) in talon.toml, <b> (<src>) in config.toml. GC keeps the pinned build and goes on.` |
| bad selector hint | `To name one build, use its full id: tln roc install <tag-prefix><date>-<sha>` |
| cache clean | The old dirs join the R-GC12 list also with no `--all`, after the index items, in byte order. Dry run: `would remove <path> (<size>, an old compiler dir of tln 0.0.4 or older)`. The prompt counts them: `Remove 3 cache dirs, 1.1 KB? [Y/n] `. The answer n removes nothing; Enter removes them under `talon/gc`. `removed <path> (<size>)`. |
| GC, installed no table | No warning (Q712 (H)). |
| GC, 2 sources only in config.toml (Q715 (5)) | `warning: 2 compiler channels in $HOME/.config/talon/config.toml have the tag-prefix <p> and 2 sources: <a> (<src>), <b> (<src>). GC keeps the pinned builds of this tag-prefix and goes on.` (once for each conflict) |
| old id hint (Q715 (4)) | after the R-CH8 text, for an id from `default-roc` or `[toolchain] roc` only: `User-channel builds are now named by their release tag. If tln 0.0.4 or older wrote this id, install the build again with tln roc install <channel> and set the pin again.` |
| cache clean, kept (Q715 (2)) | for each old dir `kept <path> (<size>, an old compiler dir of tln 0.0.4 or older)` (stdout; stderr with `--json`), then on stderr `note: kept <n> old compiler dirs of tln 0.0.4 or older (<size>): there is no terminal to ask. Remove them with tln cache clean --yes`. `--json` data: a new field `kept: [{path, bytes}]`. Only kept dirs: no "nothing to remove" line. |

## 5. TW17 questions (answered by Design Q715)

| Id | Question |
|---|---|
| Q305-1 | An old-form check for a user-form dir with no `.talon.json`: is it an old dir? |
| Q305-2 | An old-form check for a dir whose record URL is not the GitHub `/releases/download/<tag>/` form (for example the objects.example.org URL of ch11-install run 2). |
| Q305-3 | A tool header pin of a build that is installed but has no table: item H, or the R-CH6 Q710 sentence "When no table has the tag-prefix, exit code 2"? (No test row.) |
| Q305-4 | `cache clean` in non-interactive mode, `--yes` and `--json` with old dirs: R-NI7 says "removes", R-CH17 says "never removes without a question". (Not tested.) |
| Q305-5 | GC with the 2-source conflict in `config.toml` only: does it warn for each project, or once? (The case puts one table in the project to avoid it.) |
| Q305-6 | The order of the R-CH12 (5) check (another table) and the installed-conflict check (exit 19), when both fail. |
| Q305-7 | The `channel` name that `.talon.json` records when 2 tables have one key (Q712 (B)). |
| Q305-8 | A `default-roc` or `[toolchain] roc` with an old id whose form is a valid tag of an existing table prefix (`reify-nightly-…` and a table `reify-nightly-`): R-CH17 calls it an unknown form, but only the dir has a test. The L0 row of `update_ref` gives `NoTable("reify-nightly-")` only when no table has that prefix. |

Q715 answers: (1) Q305-1, Q305-2; (2) Q305-4; (3) Q305-3; (4) Q305-8; (5) Q305-5; (6) Q305-6: the prefix check first; (7) Q305-7: the first table. The texts of section 4 for the dry-run line, the prompt, the R-CH8 text and the `channel add` texts are approved (Q715 (8)).

## 6. Design rules that still show the old id or the old rule

The rows of the first version (R-CH6 Q710 detail, R-CH12 (5) order, R-GC14 / R-NI7 against R-CH17, the R-CH8 text for an id) are settled by Q715 in R-CH6, R-CH12, R-CH17 and R-CH8. The grep of `DESIGN*.md` finds no example id of the form `<name>-<date>-<sha>` outside the Q712, R-CH5 and R-CH17 texts that describe it as old. The kept line, the note, the `kept` JSON field, the old-id hint and the config-only GC warning are not in the design yet (TW24 proposals of section 4).

## 7. Tools

`research/slice-305/migrate.py` (id migration of case files and names), `tables.py` (tag-prefixes of a case), `move_toolchain_list.py` (calls.log order of `add`), `apply_log_diff.py` (applies a checked diff of an L2 or L3 log to an expected file, used for the call orders accepted in the code review).

### 7.1 Code (code agent, progress log)

| Step | State |
|---|---|
| 1 id parse and form | Done: `Channel.parse_id` gives `prefix`; `tag_prefix_check` refuses reserved prefixes; `name_check` keeps only the exact words; `Nightlies.id_of` gives the tag; `PinOrder.line` is `User(<tag-prefix>)`. |
| 2 store dir and install | Done: the id is the tag; `InstallFlow.header_text` removed; a new build records the name of the first table of its key (`RocInstall.first_of_key`). |
| 3 refs and pins | Done: tables by tag-prefix (`table_by_prefix`, `named_by_prefix`); a project table with a key of `config.toml` is trusted; `TwoTables` removed; an installed build with no table is used (proxy, tool pin). |
| 4 channel add and read | Done: reserved prefix in `read_add`; `prefix_checks!` (prefix taken, then the store) before the network with `--tag-prefix`, else after the list read; 2 sources are exit 19 in `Channel.read` and `Channel.compare`. |
| 5 GC and cache clean | Done: `Channel.old_dir`, `Manage.current_dirs` (roc list, GC never show old dirs), `CacheClean` old dirs with `Clean.old_action`, kept lines and note, `kept` in `--json`; GC reads `config.toml` with `ConfigToml.read_gc` and warns for 2 sources. |
| 6 tools | Done: `ToolInstall.compiler_for` uses an installed build with no table. |

Disputes (tests that this code does not make green; evidence in the report of the code agent):

| Case | Point |
|---|---|
| ChannelusepinTest row "the channel is read from the right" | expects the table `my-fork` to go for the id `my-fork-2026-...`; by Q712 (E) the name in an id is not read, and no table has the tag-prefix `my-fork-`. |
| ChannelrangeTest row "a prefix with one match names the build (guard)", L2 ch13-default-by-id run 1, L3 px14-default-user-ambiguous | the prefix texts `reify-2026-11`, `reify-2026-11-03` and `reify-nightly-2026-11` were not migrated: they are no prefix of the ids `nightly-reify-...`. |
| L2 ch13-rm, ch15-list (`roc list`) | the expected ID column keeps the old width (28); the ids are longer now. |
| L2 ch17-gc | the expected size 515 B is the old size; the migrated dir has 523 B. |
| L2 cn1-clean, cache/ri19-clean-all-files-v2, gc/gc9-foreign-newer | `cache clean` must list `toolchains/` to find old dirs (R-CH17): one more `list_dirs` call. |
| L2 cn305-old-modes | `config.toml` is read only when a record does not decide (after the record reads), so cn305-old-dirs needs no read; run 5 also has the `tty` call of the first-run check. |
| L2 ch15-update-errors run 1, ch17-old-default | `roc update` finds the channel of the default before the offer: the project search comes before `clock`, `platform`, the config read and the store list. |
| L3 ph8-path-fork-local | `http.log` still has the requests of the c2 steps, which stop with exit 19 before any request. |
| L3 tf4-fork-pin-no-table | run 5 stops at the config read before the download of fork 1.0.1; run 6 downloads fork 1.0.2 (and prints `platform pf/main.roc`). |
| fmt step | `tests/unit/ChanneltagTest.roc` fails `roc fmt --check` (5 continuation lines `== "..."` need one more tab). A test file: the test agent formats it. |

Close set (2026-12-10): check pass, selftest pass; fmt fails only on ChanneltagTest.roc; l0 fails only on the 2 disputed rows (l0-9); l2 red = the 10 disputed cases; l3 red = ph8-path-fork-local, px14-default-user-ambiguous, tf4-fork-pin-no-table (disputed).
