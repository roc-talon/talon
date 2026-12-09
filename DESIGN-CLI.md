# Talon design: CLI

Part of the Talon design. This file holds the `tln` commands, references, exit codes, prompts, the toolchain manager and the fetch pipeline. `DESIGN.md` has the goals, the core model and the list of files.

A reference such as CLI 6.2 is section 6.2 of `DESIGN-CLI.md`. Design, Resolution and Registry name `DESIGN.md`, `DESIGN-RESOLUTION.md` and `DESIGN-REGISTRY.md`. A plain number is a section of this file.

## 1. Commands

| # | Command | Does | Bun equivalent |
| --- | --- | --- | --- |
| R-CM1 | `tln init [app\|package] [--platform <owner/repo>[@<version>]] [--ci github\|none]` | New app or package, with the nightly as the `roc:` entry of the header (not `.roc-version`, Resolution 13) and a CI file. Rules: section 5. | `bun init`, `bun create` |
| R-CM2 | `tln install [name[@sel]...] [--platform] [--tool] [--as <alias>] [--no-pin] [--no-check]` | With no names: keep the header, change only entries that break `talon.toml`, fetch the closure (Resolution 9), and build each project tool that has no binary (6.4, R-PT6). `--tool` adds a project tool (6.4, R-PT3). With names: add each one, resolve, write the header. Lookup, alias and `talon.toml` rules: section 2. `add` and `i` are the same command. | `bun install`, `bun add` |
| R-CM3 | `tln remove <name>... [--force]`, `tln remove --tool <key>` | Remove the entry, its range, its override and its patch entry. Rules: section 2. `--tool` removes a `[tools]` entry (6.4, R-PT3). | `bun remove` |
| R-CM4 | `tln update [pkg[@sel]...] [-i] [--no-pin] [--no-check] [--tool]` | Move within ranges. Project tools move too (6.4, R-PT5). Names limit the scope. `pkg@sel` moves to the selector, also to a new series (Resolution 10). `--no-pin` as in `tln add` (section 2). The nightly does not move (R-RP1). `-i` is an interactive picker. Scope rules: Resolution 9. | `bun update -i` |
| R-CM5 | `tln upgrade [pkg...] [roc] [--no-check] [--tool]` | Move to the newest releases, also to new series, and to the newest nightly. Project tools move too (6.4, R-PT5). Change the `talon.toml` ranges to match. Names limit the scope. The name `roc` frees the nightly. Rules: Resolution 10, R-RP1. | `bun update --latest` |
| R-CM6 | `tln outdated` | Table: current, wanted, latest, nightly range. Also a row for each project tool, with its yank state (6.4, R-PT8). A row is also shown for a header entry whose name has a successor (Registry R-PU28, R-AP32): its `latest` cell ends with ` (moved to <successor>)`, and with `--json` the item has the member `successor` (Design Q632, a proposal, R-OUT2). The `wanted` cell of an anchor row (R-UP1) ends with ` (pinned)`, and with `--json` the item has the optional member `pinned` (the range text, for example `"=1.0.0"`; Design Q642, a proposal, R-OUT2). Exit code 0 also when a row is behind (R-E7) | `bun outdated` |
| R-CM7 | `tln why parser` | Paths from the app to a package, and why this version (evidence) | `bun why` |
| R-CM8 | `tln probe [alias\|<bundle file>] [--range] [--share]`, `tln probe --smoke <alias\|release URL> [--target <t>]...` | Probe a header entry, a bundle file or the project file on the selected compiler. `--range` finds its compiler range. `--share` sends the facts of a header entry to the registry once, also when sharing is off. Rules: Resolution 4, R-PB1 to R-PB6. | |
| R-CM9 | `tln list [--tree]` | Closure with marks: `direct` (a header entry), `raised` (Roc MVS selects a higher version than a package header names, Design 2), `foreign` (R-H4), `patched` (Resolution 7) | `bun pm ls` |
| R-CM10 | `tln patch json [--diff]` | Edit a copy of a dependency. The copy is the patch, and it goes in VCS. `--diff` prints it against the original (Resolution 7, R-PA1 to R-PA8). | `bun patch` |
| R-CM11 | `tln verify [--strategy highest\|lowest]` | Resolve in memory, run the probe ladder (Resolution 4) on the tuple with `--replace-dep`, and print the result. It writes no header and no `talon.toml`. Probes add evidence to `compat.db` as usual. It does not replace `roc check` (N2). Use: Resolution 8. | |
| R-CM12 | `tln x owner/app [-- args]`, `tln x <key> [-- args]` | Build a Roc app and run it once. The binary stays in the cache. Rules: 6.4, R-X1 to R-X5. In a project, a `[tools]` key or the app of a `[tools]` entry runs the project tool (6.4, R-PT11). | `bunx` |
| R-CM13 | `tln publish` | Register a release (Registry 7) | `bun publish` |
| R-CM14 | `tln audit [--ignore <item>]... [--json]` | Report the closure hashes whose release is yanked, withdrawn on GitHub, or has a replaced asset, then the advisories and the scanner hook. With `direct` there is no yank and advisory data, and Talon prints a note (Resolution 2, R-C6). With a registry the yank data is on (Design Q629) and there is no note. The advisories and the scanner hook are P3. Rules: R-AU1 to R-AU12. Phase P2. | `bun audit`, `cargo audit` `tln audit` is built in P2 (Design Q620). With the yank routes (Design Q625) the registry gives all 6 reasons, and the yank data is on from slice 249 (Design Q629). |
| R-CM15 | `tln roc install/link/use/list/remove/default/update/channel` | Compiler management. `channel` manages the user channels (6.8, Design Q677). A nightly, a release, or a git ref built from source (6.6). `link --copy` copies a local build (R-LK2). `use` writes the header `roc:` pin, `default` writes the global default, `update` installs the newest compiler release that the `nightly` switch allows and moves the global default (6.6). | (uv `python`, rustup `toolchain link`) |
| R-CM16 | `tln tool install/list/update/rebuild/remove` | Global tools: build a Roc app (a release or a git ref) and put it on `PATH` (6.4). Talon is one of them (6.5). | `bun add -g` (uv `tool`) |
| R-CM17 | `tln cache gc/clean/list/dir` | Cache management: `gc` keeps what projects use, `clean [--all]` removes on request (6.3) | `bun pm cache` |
| R-CM18 | `tln setup [--check]` | Install the `roc` proxy, the `PATH` line and shell completions (6.7) | |
| R-CM21 | `tln yank <tag> [--reason <text>] [--undo]` | Yank a release of the current GitHub repository, or remove the yank with `--undo`. It runs only in a GitHub Actions `workflow_dispatch` job, and it gets the repository from `$GITHUB_REPOSITORY`. A tag with no indexed release gives exit code 2. Rules: Registry 7.2, R-YK1 to R-YK7. Phase P2 (Design Q629). | (`cargo yank`, `npm deprecate`) |
| R-CM22 | `tln move <old-name> [--to <new-name>] [--undo]` | Set, offer or remove the successor of a package name (Registry 7.3, R-TP14, R-AP31). It runs only in a GitHub Actions `workflow_dispatch` job. It changes no header: a user follows a successor with `tln update <alias>` (Registry R-PU28). Rules: R-MV1 to R-MV5. Phase P2 (Design Q631). | (Packagist "abandoned, use X", `npm deprecate`) |
| R-CM23 | `tln share [on\|off\|login\|logout\|forget]` | Show or change the sharing of probe results with the registry, and the tracker of contributions. Rules: R-SH1 to R-SH10. Phase P2. | (`go telemetry on\|off`) |
| R-CM24 | `tln run [<name>] [--each] [--keep-going] [-- args]` | Run the steps of a script of `[scripts]` in `talon.toml`, in order, with no shell. With `--each`, run it in each workspace directory, in dependency order. With no name, list the scripts or the order. Rules: R-RUN1 to R-RUN19, R-EA1 to R-EA8, R-HK1. Phase P1. | `bun run`, `npm run` |
| R-CM28 | `tln call [<word>]` | Print the bird-word menu: each synonym of R-SY1 to R-SY8 and R-SY32 with a themed one-line text and its long form. Hidden: the general help does not show it (R-SY13). Rules: R-SY25 to R-SY28. | |
| R-CM25 | `tln path <alias>` | Print the directory of a header entry: `packages/<hash>/` for a release URL, fetched when missing. Read-only. Rules: R-PTH1 to R-PTH5. Phase P1. | |

R-CM26: Help. `tln help`, `tln --help` and `tln -h` print the general text. `tln help <command>`, `tln <command> --help` and `tln <command> -h` print the usage of that command: the synopsis, the arguments, and the flags that R-FL12 allows for it. The text goes to stdout, exit code 0. `--help` and `-h` win over a bad flag and over operands. An unknown command is exit code 2 (R-CM27). The help does not show a form that is not built. The general text shows no synonym and no line about them; the help of a command lists its synonyms with its other forms (R-SY13, R-SY14). The texts are a proposal (R-OUT2).

R-CM27: An unknown command word (top level, a sub word, or a `roc channel` word) is exit code 2. The message names the closest command, by the rule of Q262-1 (the table of words from other tools, and the edit distance), when there is one. The candidates are the long forms and the other forms of R-CM19, not the synonyms (R-SY18).

### Synonyms

The user chose bird-of-prey words as more forms of some commands (Design Q676). A synonym is an alias: the long form stays, and no command is renamed.

| Id | Long form | Synonym | Levels | Success line when the synonym is typed (R-SY15) |
| --- | --- | --- | --- | --- |
| R-SY1 | `install` | `snatch` | top, `tool`, `roc` | `snatched parser 2.0.0` |
| R-SY2 | `run` | `fly` | top | plain (the program prints) |
| R-SY3 | `update` | `molt` | top, `tool`, `roc` | `molted parser 1.1.0 → 1.2.0` |
| R-SY4 | `init` | `hatch` | top | `hatched app foo` |
| R-SY5 | `x` | `swoop` | top | plain (the program prints) |
| R-SY6 | `remove` | `drop` | top, `tool`, `roc`, `roc channel` | `dropped parser` |
| R-SY7 | `list` | `roost` | top, `tool`, `roc`, `cache`, `roc channel` | plain (the list) |
| R-SY8 | `publish` | `land` | top | `landed parser 1.2.0` |
| R-SY32 | `tool` (the group) | `twig` | top | the lines of the `tool` level (R-SY31) |

| Id | Rule |
| --- | --- |
| R-SY9 | A synonym works at each level of the table where its long form exists, and at no other level. `tln roc snatch` is `tln roc install`. `twig` (R-SY32) takes each sub word, R-CM19 form and synonym that `tool` takes: `tln twig snatch foo` is `tln tool install foo`, and `tln twig list`, `tln twig roost` work (Design Q691). `tln cache snatch` and `tln roc channel snatch` are unknown words (R-CM27): in `roc channel`, `add` is its own command (R-CM19). |
| R-SY10 | A synonym is a command word only. It is not a flag value, a package name, or a header alias (`--as`). |
| R-SY11 | Aliases only. Each long form and each R-CM19 form stays. |
| R-SY12 | A synonym and its long form take the same arguments and flags (R-FL12) and give the same exit codes and effects. |
| R-SY13 | The general help (`tln --help`) shows no synonym, no line that points to them, and not `tln call`. The synonyms are listed only in `tln call` (R-SY25) and in the help of each command (R-SY14). |
| R-SY14 | The help of a command adds its synonyms after its other forms, for example `Also: tln add, tln i, tln snatch`. In the help of `roc channel`, the forms of `remove` and `list` are named with their synonyms: `rm`, `drop`; `ls`, `roost`. `tln snatch --help` prints the help of `install`. |
| R-SY15 | When the user types the synonym, the success line of human output is the line of the table (the words are an R-OUT2 proposal that the user accepted). Only that line changes. With the long form or another R-CM19 form, with `--quiet`, and with `--json`, the output is plain. Errors, warnings, usage text, progress lines and `--json` `data` are always plain and name the long form (R-CM19). |
| R-SY16 | `--json`: the `command` member is the word as typed (Q262-8): `tln snatch --json` gives `"command": "snatch"`. A script that reads `command` must accept a synonym. |
| R-SY17 | The `tln init` templates (with the CI file), the README command tables and the examples in the design files use the plain names. |
| R-SY18 | The typo hints of R-CM27 do not use the synonyms as candidates, and the hint prints the long form. |
| R-SY19 | Shell completions list the plain names first. A synonym completes only after its first letter is typed. |
| R-SY20 | No config key turns the synonyms on or off. |
| R-SY21 | A new synonym must not be a command, an R-CM19 form, a common shell command or a word of the Q262-1 table. |
| R-SY22 | Reserved: `scout` (a possible search command). No command uses it. |
| R-SY23 | No synonym: `upgrade` (it is already confused with `update`), `outdated`, `why`, `verify`, `audit`, `patch`, `probe`, `path`, `cache`, `setup`, `yank`, `move`, `share`, `help`, `roc use`, `roc default`, `roc link`, `tool rebuild`, `cache gc`, `cache clean`, `cache dir`. |
| R-SY24 | `tln install` prints no themed summary line (no `landed: N packages`): `landed` is only the word of `publish`. |
| R-SY25 | `tln call` prints the bird-word menu to stdout, exit code 0. The text is written by hand, not built from the command table (the code may use the help builder only when that adds little code). It lists the 9 synonyms (R-SY1 to R-SY8, R-SY32) with a themed text and the long form, and names the levels of R-SY9. Its first line is "So you speak bird. Each word below is a tln command in disguise:" (the user's choice, Design Q691). The text is a proposal (R-OUT2). |
| R-SY26 | `tln call` is hidden: it is not in the general help (R-SY13), and the typo hints of R-CM27 do not use it as a candidate (R-SY18). `tln call --help` prints the menu. |
| R-SY27 | `tln call <word>` with a synonym or a command word prints the help of that command, as `tln help <word>` does. Another word is exit code 2 (R-CM27). More than one word is exit code 2. |
| R-SY28 | `tln call` takes no command flag. `--json` is exit code 2 (the menu is text only, as R-FL1 does for `x`). The other global flags are accepted and change nothing. |
| R-SY29 | The themed line of R-SY15 is a new last line of stdout, after the lines of the long form, which stay. It shows only at exit code 0, in human output, with no `--quiet`, no `--json` and no `--dry-run`. A run that changes nothing (for example "nothing to change", "already published") prints no themed line. |
| R-SY30 | The themed line names an entry by its header alias for `snatch`, `molt` and `drop` (`snatched json 2.1.0`), and by `owner/repo` for `land` (`landed acme/json 2.1.0`, after the `published ...` line). A run that changes more than one entry prints one themed line for each changed entry, in the order of the other lines. A molt that also renames (`moved`) prints its themed line with the new name. `hatch` names the template word and the directory name of the new project (the user's choice; `init` has no package name yet), for example `hatched app i1`. |
| R-SY31 | At the `tool`, `roc` and `roc channel` levels, the themed line follows R-SY29 and R-SY30 with the name of that level: the tool name (`snatched app 1.2.0`, `molted app 1.1.0 → 1.2.0`, `dropped app`), the compiler id (`snatched nightly-2026-11-13-03dce41`, `dropped <id>`) or the channel name (`dropped reify`). `roost` and `fly` and `swoop` print no themed line at any level. `molt` at the `roc` level prints no themed line. |
| R-SY33 | More cases of R-SY29 to R-SY31 (Design Q691): the themed line shows only when the verb word itself is a synonym (`tln twig rm foo` has none, `tln twig drop foo` prints `dropped foo`); `snatch --tool` (project tools) has none; a `snatch` that moves an existing entry prints `snatched <alias> <new version>`; a `land` of several packages prints all `published ...` lines first, then the `landed ...` lines. `tln call --bogus --help` prints the menu (`--help` wins, R-CM26); `tln help call` prints the menu; `tln call` needs no R-FL12 row. The help of the `tool` group has `Also: tln twig`. |


R-CM19: Verb aliases. A long form and its other forms are the same command at every level: top level, `tool`, `roc` and `cache`. Help and error text print the long form. The synonyms of R-SY1 to R-SY8 and R-SY32 are more forms, with the rules of R-SY9 to R-SY33. `roc channel` has the words `add`, `remove` (`rm`) and `list` (`ls`). There, `add` is its own command (R-CH12), and `install` and `i` are not forms of it (Design Q677).

| Long form | Other forms | Example |
| --- | --- | --- |
| `remove` | `rm` | `tln rm json`, `tln tool rm app`, `tln roc rm <id>`, `tln roc channel rm <name>` |
| `list` | `ls` | `tln ls`, `tln tool ls`, `tln roc ls`, `tln cache ls`, `tln roc channel ls` |
| `install` | `i`, `add` | `tln i`, `tln add json`, `tln tool i owner/app`, `tln roc i <ref>` |
| `update` | `up` | `tln up json`, `tln tool up app`, `tln roc up` |

R-CM20: The design files use either form. The command table above uses the long form. `add` and `i` are only other spellings of `install`. Each rule of `install` applies to them, and no rule applies to one spelling only.

Global flags work for every command:

| # | Flag | Meaning |
| --- | --- | --- |
| R-FL1 | `--json` | Machine-readable output. Turns on non-interactive mode (section 4). `tln x` and `tln run <name>` reject it with exit code 2, because the app or the steps write to stdout (R-J1, R-RUN11). The `roc` proxy has no Talon flags (6.2). |
| R-FL2 | `--yes` | Answer each prompt of the command with no prompt: "yes" to a yes/no prompt, and the default option of a prompt with options. Downloads too (R-DL5, 6.2). Each Required prompt also has its own answer flag (section 4). |
| R-FL3 | `--offline` | Use the cache only (7.1) |
| R-FL4 | `--quiet` | Hide notes and progress. Errors, warnings (R-J2) and the answer lines of section 4 stay. An answer line records an action, so `--quiet` keeps it. |
| R-FL5 | `--registry <url\|direct>` | Registry base URL. `direct` uses the GitHub API with no registry (Registry 1). |
| R-FL6 | `--file <path>` | The project file (see "The project" below, R-PD1). Only for a command that uses a project. Other commands reject it with exit code 2. |
| R-CM26 | `--help`, `-h` | Print the usage (R-CM26). |
| R-FL16 | `--version` | Print the version of `tln` and stop with exit code 0 (R-SH11, R-S3; Design Q677). |

R-FL7: Resolve flags work only for commands that resolve: `install` (and `add`), `remove`, `update`, `upgrade`, and `verify` (Resolution 8). Other commands (`roc`, `tool`, `cache`, `x`, `list`, `why`, and the rest) reject them with an error. One exception: `--slots` also works for `probe`, `tool install` and `x`, because they run probes (Resolution 4, R-PP2). `init` resolves too, but it takes only the consent flags `--allow-downloads` and `--probe-downloads` (R-FL12) and the global `--yes`. It rejects the other resolve flags.

| # | Flag | Meaning |
| --- | --- | --- |
| R-FL8 | `--frozen`, `--no-probe`, `--no-check`, `--dry-run` | See Resolution 12 |
| R-FL9 | `--snapshot <log:N\|time>` | Hide releases added after a registry log size (`log:N`, registry only) or published after a UTC time (RFC 3339, registry or `direct`). See Resolution 11. |
| R-FL10 | `--strategy highest\|lowest` | Version choice (Resolution 8). `upgrade` rejects `lowest` (R-UP8). |
| R-FL11 | `--slots <n>` | Size of the probe slot pool (Resolution 4, "Parallel probes"). Default 12: 12 checks or 3 builds at the same time. |

R-FL12: Command flags. A flag on a command that this table does not name for it stops with exit code 2.

| Flag | Commands | Where |
| --- | --- | --- |
| `--as <alias>` | `install`, `add` with one name (2 or more names: exit code 2), `tool install` (the binary name) | section 2, 6.4 |
| `--no-pin` | `install`, `add`, `update` with an exact version | section 2 |
| `--platform` | `install`, `add` (the ref is the platform; `--platform=<ref>` also, R-AD29), `init` (the platform of the template, with an optional exact version: R-IN9) | sections 2, 5 |
| `--ci github\|none` | `init` | section 5 |
| `--git` | `tool install`, `x`, `roc install`, `roc default` | section 2 |
| `--path <dir>` | `tool install`, `x`, with a git ref | 6.4 |
| `--from-source` | `tool update talon` | 6.5, R-S2 |
| `-i` | `update` (answers nothing: a picker, R-NI2) | Resolution 9 |
| `--diff` | `patch` | Resolution 7 |
| `--tree` | `list` | section 1 |
| `--range`, `--share`, `--smoke`, `--target` (with `--smoke` only) | `probe` | Resolution 4, R-PB1 to R-PB6, R-PB9, R-PB10 |
| `--all` | `cache clean` | 6.3 |
| `--dry-run` (own meaning) | `cache gc`, `cache clean`, `tool rm talon` | 6.3, 6.5 R-RM4 |
| `--force` | `remove`, `roc link --copy` | section 2, 6.6 R-LK2 |
| `--rename-keys` | `install`, `add` (answers R-NI1) | Design 4.3 |
| `--allow-moves` | `install`, `add`, `update`, `upgrade` (answers R-NI3) | Resolution 9 |
| `--probe-downloads` | `upgrade`, `probe`, `init`, `publish` (answers R-NI4; `publish`: Design Q544). The other commands that resolve hold the nightly (Resolution 9, R-RP2), so no optional download exists for them. | 6.2 |
| `--allow-downloads` | `install`, `add`, `remove`, `update`, `upgrade`, `verify`, `probe`, `init`, `roc use` (answers R-NI5), `tool update`, `tool rebuild` (answer R-NI17, Design Q679) | 6.2, R-DL5 |
| `--roc pinned\|installed`, `--allow-unchecked`, `--resolve` | `tool install`, `x` (answer R-NI8, R-NI9) | 6.4 |
| `--remove-tools`, `--keep-all` | `tool rm talon` (answer R-NI10) | 6.5 |
| `--replace-roc`, `--no-modify-path` | `setup` (answer items of R-NI14) | 6.7 |
| `--check` | `setup` (the read check of R-IS6; with no other flag) | 6.5 R-IS6 |
| `--each` | `run` | section 1, R-RUN13, R-EA1 to R-EA8 |
| `--keep-going` | `run` with `--each` | section 1, R-EA7 |
| `--tool` | `install`, `add` (with one name), `remove`, `update`, `upgrade` | 6.4, R-PT3, R-PT5 |
| `--reason <text>` | `yank` | section 1, R-CM21 |
| `--undo` | `yank`, `move` | section 1, R-CM21, R-CM22 |
| `--to <new-name>` | `move` | section 1, R-CM22 |
| `--ignore <item>` (more than once, R-FL15) | `audit` | section 1, R-CM14 |
| `--tag-prefix <p>` | `roc channel` (add only) | 6.8, R-CH12 |
| `--copy` | `roc link` | 6.6, R-LK2 |

R-FL13: `--frozen` works only for `tln install` with no names. The other commands, and `install` with names, exist to change the header, so they reject `--frozen` with exit code 2.

R-FL14: `tln verify` always writes nothing, so it rejects `--dry-run` and `--frozen`. `--git` (section 2) works only where a ref can be a git ref: `tln tool install`, `tln x`, `tln roc install` and `tln roc default`. `tln tool install` and `tln x` have their own flag `--resolve` (R-T1, R-X1). `tln cache gc` and `tln cache clean` have their own `--dry-run` (6.3).

R-FL15: A flag given more than once on one command line (before a bare `--`) stops with exit code 2: `flag '<flag>' is given more than once`. Two flags are exceptions: `--ignore` (R-AU9) and `--target` (R-PB10, Design Q588). The order of the checks: a missing sub command, then a flag that is not for the command (R-FL12), then the first repeated flag in the order of the line. `--help` wins over this check (R-CM26).

R-RG1: Registry precedence, from high to low:

| Priority | Source |
| --- | --- |
| 1 | `--registry <url\|direct>` |
| 2 | `TALON_REGISTRY` (a URL, or `direct`) |
| 3 | `registry` in `config.toml` (6.1) |
| 4 | The built-in default: `direct` |

R-RG2: The built-in default is one constant in the Talon binary, not a file. It stays `direct` until the registry runs (Design 7, P2). Then a Talon release changes the constant to the registry URL, in the base URL form of R-RG7: `https://registry.roc-talon.org` (R-RG7 row 7, Design Q208). A user who set no registry moves to the registry with `tln tool update talon` (6.5). A user who wants `direct` after that sets it in `config.toml`.

R-RG7: The registry base URL (Design Q207, Q210). A registry setting (R-RG1, priorities 1 to 3) is the text `direct` or a URL. Talon reads a URL with these rules, and keeps only its base URL form:

| # | Item | Rule |
| --- | --- | --- |
| 1 | Scheme | `https`, to any host. `http` only to a loopback host: `127.0.0.1`, `[::1]` or `localhost`, the set of R-FE8 and R-EV25. The scheme is ASCII case-insensitive. Reason: the OIDC token (Registry R-TP2), the JWT and the contributor id (R-SH5) go in request headers, so a plain `http` request to another host sends them in clear text (Design 8). An L3 case uses `http://127.0.0.1:<port>`. |
| 2 | Parts | A host, an optional port, and no other part. The host is ASCII: a name of letters, digits, `-` and `.`, an IPv4 address, or an IPv6 address in `[ ]`. There is no user info, no query, no fragment, and no path except one `/`. Reason: the Worker serves `/v1/...` and `/log/...` at the root of its origin (Registry 4), and the cache keys of Registry R-AP69 are `<origin>/v1/...`. |
| 3 | Base URL form | The ASCII serialization of the origin (RFC 6454, 6.2): the scheme in lower case, `://`, the host in lower case, then `:<port>` only when the port is not the default port of the scheme (443 for `https`, 80 for `http`). No trailing `/`. Examples: `https://registry.example.org`, `http://127.0.0.1:8787`, `http://[::1]:8787`. So `HTTPS://Registry.Example.org:443/` gives `https://registry.example.org`. |
| 4 | Use of the form | The base URL form is the one text of the registry: the `audience` of the OIDC token (Registry R-TP2, R-TP3 row 2, the Worker setting `AUDIENCE`), the name of the registry in messages and `--json`, and the dir of its index copies (R-IX1). |
| 5 | Request URL | The base URL form, then the path of the route, which starts with `/` (Registry 4): `https://registry.example.org/v1/closure`. The query is the form of Registry R-AP69 (item "The query value"). |
| 6 | Not valid | A text that is not `direct` and is not a URL by rows 1 and 2. From `--registry` or `TALON_REGISTRY`: exit code 2 (`usage`). From `config.toml`: exit code 19 (`input`), as R-TF4. The message names the source and the text, and says the allowed forms. The check runs when Talon reads the setting, so a command that uses no registry does not stop for `--registry` or `TALON_REGISTRY`, and stops for `config.toml` as for each other key of R-TF4. With a valid `--registry`, Talon does not read `TALON_REGISTRY` (R-RG1), so a bad value there does not stop the command. A bad `config.toml` value still stops it with exit code 19, also when the flag or the variable wins (Design Q439). Only a command that reads `config.toml` for a key of its own reads and checks it; the registry key adds no read, so `list`, `cache`, `tool list` and `path` do not stop for it (Design Q546). The `roc` proxy checks the key only when it needs the compiler list (Design Q561). Exception: `tln cache gc` reads the registry setting for R-GC15 and stops for a bad value (Design Q611). |
| 7 | The default (R-RG2) | `https://registry.roc-talon.org`: a domain of the org `roc-talon`, not a `workers.dev` name (Design Q208). The root `roc-talon.org` is for the website, not for the registry. The `tln` release that changes the default uses this URL. |

R-RG9: No answer from the registry (Design Q600, Q601; the rule of the user, 2026-11-06). A registry that a person set (`--registry`, `TALON_REGISTRY`, `config.toml`, R-RG1 priorities 1 to 3) that does not answer stops the command with exit code 15 (R-E6). The message names the registry URL and its source, and says how to use `direct` only for a command that can run with `direct`: not for `tln publish`, `tln yank`, `tln move`, `tln share login`, `logout`, `forget` and `tln probe --share`, which need a registry. For them the message names the URL and the source only, in the form of their own texts (for `publish`, R-PUB4 item 9: `... after 4 requests` with the source added) (Design Q602). The built-in default (priority 4) is different: when it does not answer, the command goes on in `direct` mode (7.3), as if the setting were `direct`:

| # | Item | Rule |
| --- | --- | --- |
| 1 | Which failures | No answer: no DNS name, no connection, a TLS failure, a timeout (R-DA9), and a 5xx answer (also 503 `busy`, Registry R-AP82, and a 5xx of a proxy in front of the Worker). A 429 or another 4xx is an answer: R-E6 applies, with no fall back. The fall back to `direct` stays for a command that reads the compiler list but downloads no compiler (`tln outdated`: the list, then the closure). The rule of Design Q651 (D), that a list that cannot be read stops the command, is only for a compiler download (Design Q669). |
| 2 | When | Only at the first registry request of the run, before Talon uses any registry answer. After a registry answer is used, a later request with no answer whose answer the command needs (the second query of R-SP16, a read) stops the command with exit code 15, as for a set registry. Reason: one command uses one index (R-DI14). Two requests are not stops, with each registry: an ingest gives the warning of R-AD35 step 3 and Registry R-AP28 case 2 (the URL and the status, no source), and the share send is silent (R-SH4) (Design Q603). |
| 3 | What `direct` means for the run | Each rule of `direct`: the release lists of GitHub (R-DI2), the GitHub compiler list and its `digest` (R-CV1, R-CV3), no privacy guard (R-RG4 is for a registry), no share send (R-SH2 condition 2), no smoke builds (R-SM3), and the index notes of `direct` (R-DI11). |
| 4 | A command that needs a registry | No fall back: `tln share login`, `logout`, `forget`, `tln probe --share`, `tln publish` and `--snapshot log:N` stop with exit code 15 and the message of a set registry, because `direct` cannot do their work. |
| 5 | Output | One warning on stderr, also with `--quiet` (R-FL4 keeps warnings): `warning: the default registry <url> does not answer (<cause>): this run uses GitHub (direct)`. With `--json`, `data.notes[]` has `{"kind":"registry-direct","registry":"<url>","cause":"<cause>"}`, and a failed run has it in `error.details.notes`. A command whose `data` has no `notes` member gets one, after its other members (for `tln outdated`: after `members`, not in `index_notes`, whose items are the notes of Registry R-AP30, Design Q604). A command that makes no registry request (for example `tln why` now) has no fall back and no note. The texts are a proposal (CLI 3, R-OUT2). |
| 6 | Memory | None. Each run tries the default again. Reason: no state to go stale, and a DNS failure costs a few ms. A host that takes the connection and then does not answer costs the timeout of R-DA9 (20 s) in each run: the user can choose a memory of the failure later (Design Q601). |

R-RG8: The base URL form of the default (R-RG2) and the Worker setting `AUDIENCE` (Registry R-TP3 row 2) are one text. A change of the host is a change of `AUDIENCE` and of the index dir of each user (R-IX1), so it needs a Talon release (R-RG2).

R-RG3: With `direct`, and for the list of nightlies, Talon calls the GitHub API (7.3, R-CV1). With no token, GitHub allows 60 requests an hour for one IP address. So Talon uses a token when it finds one, in this order: `GITHUB_TOKEN`, `GH_TOKEN`, then the output of `gh auth token` when `gh` is installed and logged in. Talon sends the token only to `api.github.com`, never to a registry or a mirror. The one token that goes to the registry is not one of these: `tln share login` gets it from the OAuth App `Talon` for that use, and sends it once (R-SH7). With no token, a rate limit error (exit code 15) names these three sources.

R-RG4: Privacy guard. Talon sends a `github.com` repository to a registry only after GitHub says that it is public. Before the first request that carries its name, its group, a URL of it or a hash of its releases, Talon reads `GET /repos/{owner}/{repo}` with the token rules of R-RG3. These requests are the release list (Registry 4, R-AP1, R-AP13), the closure query (R-AP16: its groups and its hashes), an ingest (R-AP9, from R-AD35 or Registry R-AP28), and `tln probe --share` of a header entry (Resolution 4, R-PB6). The share queue (R-SH4) holds only hashes that came in an answer of the registry (R-SH3 filter 4), so the guard already ran for each of them. `?short=` (R-AD34) carries only the short name that the user typed, so it needs no check.

| # | GitHub answer | Talon does |
| --- | --- | --- |
| R-RG5 | `private` is false | Talon keeps the answer in `talon/index/github/<owner>/<repo>/` with no end, and it does not read it again for that repository. Reason: a name that was public once is not a secret. |
| R-RG6 | `private` is true, or 404 | Talon sends nothing to the registry, and stops with exit code 2. The message says that private packages are not supported (Design N4), and names the full name. With no token, GitHub answers 404 for a private repository, as for a repository that does not exist. So with no token, the message says "not found, or private", and names the three token sources of R-RG3. Talon never keeps this answer. Reason: the owner can make the repository public later, and the next command then reads GitHub again and goes on. |

R-RG4 costs one GitHub API call for each new repository on each machine, only in a command that sends a request to a registry. The kept answer of R-RG5 is the file `talon/index/github/<owner>/<repo>/repo.json`, with the body as it came, beside the release pages of R-DI2 (Design Q200). The details of the guard (Design Q219, Q220):

| # | Item | Rule |
| --- | --- | --- |
| 1 | Which texts name a repository | Each `github.com` text that a request carries: a typed `owner/repo`, a URL with the host `github.com` (`https://github.com/<owner>/<repo>/...`, any path after the 2 parts), and a group or URL form with no scheme (`github.com/<owner>/<repo>/...`, Registry R-AP15). The repository is the first 2 path parts. |
| 2 | Case | GitHub names are ASCII case-insensitive. One check for each name in lower case, and the file key is the lower-case name (`<owner>` and `<repo>` of `repo.json` in lower case), as Registry R-AP69. `Acme/Lib` and `acme/lib` are one check. The release pages of R-DI2 keep their own dir. |
| 3 | An unsafe part (Design 8, R-SE18) | A typed name: exit code 2 (R-EC2, a bad ref). The part count is not a check of the guard (Design Q221): the grammar of R-SL1 reads a typed name first, so `acme` is an alias or a short name (`?short=` needs no guard) and `acme/lib/x` is a `host/path` name on the host `acme`, not on `github.com`. The guard gets only names that the grammar read as `owner/repo`, or as `github.com/<owner>/<repo>/...`. It adds no second error. A text from a header or a dependency: no request carries it (GitHub has no such repository), and the entry acts as Registry R-AP28 case 3. |
| 4 | A 200 answer with no boolean `private`, or a body that is not JSON | Exit code 15, and nothing is kept (as R-E6, last row) |
| 5 | A public answer, then a private one in one command | The command stops (R-RG6), and the public answer stays in `repo.json`: it is true, and it holds no private data (R-RG5) |
 A rate limit error is R-DI13 (7.3). With `--offline`, Talon sends no request, so R-RG4 does not apply. `tln install --frozen` makes no index call (R-DI1), so it does not run R-RG4.

Example. It needs phase P2 (Design 7): the short name and the `log:` snapshot need the registry.

```text
$ tln add parser@2.0.0 --no-check --dry-run
matched "parser": lukewilliamboswell/roc-parser
check: skipped
/home/me/app/main.roc
  + parser: lukewilliamboswell/roc-parser 2.0.0
/home/me/app/talon.toml: parser = "=2.0.0"
note: parser is pinned to =2.0.0: tln update keeps it there, and tln upgrade parser moves it. To start at 2.0.0 with no pin, add --no-pin.
resolved at log:184467, 0 probes
dry run: nothing was written
```

The lines follow R-AD3 (`matched`), Design 4.3 (the `talon.toml` line) and Resolution R-DT5 (`resolved at`). The L2 case `registry/rg2-example-add-short` is this example (TESTING.md TW16, Design Q599).

### Sharing probe results

Phase P2. With sharing on, `tln` sends its probe results of public packages to the registry by itself (Registry 6.1). Reads of compatibility data do not depend on sharing: each user gets all of the matrix (Registry 4, R-AP4, R-AP17).

R-SH1: Sharing is the setting `share` in `config.toml` (6.1): `true` or `false`. When it is not set, sharing is off. `tln share on` and `tln share off` write it (R-CM23). The prompt R-NI16 writes it once, on the first run (R-SH11).

R-SH2: Talon shares by itself only when all of these are true. Talon checks them when a fact goes into the queue, and again before it sends.

| # | Condition | Reason |
| --- | --- | --- |
| 1 | `share = true` | Consent |
| 2 | The registry is a URL, not `direct` (R-RG1) | |
| 3 | No `--offline` | |
| 4 | `DO_NOT_TRACK` is not set, is empty, or is `0` (R-EV26) | `DO_NOT_TRACK=1` is the proposed common opt-out of console tools (consoledonottrack.com). It is not a standard, but to obey it costs nothing. |
| 5 | `CI` does not turn on non-interactive mode (section 4, R-NM1, the row `CI`). `TALON_INTERACTIVE` does not change this. | A CI job never shares by itself. The person who set `share = true` on a runner is often not the owner of the jobs that run on it. |

`tln probe --share` is the one exception: the command names the send (Resolution 4, R-PB6).

R-SH3: A fact goes into the queue only when it passes each filter:

| # | Filter | It stops |
| --- | --- | --- |
| 1 | It is the result of a probe that this command ran while R-SH2 was true | Old facts of `compat.db`, facts that came from the registry, inferred facts (Resolution 4, R-EP14) |
| 2 | The probe is a unit check of a package or a platform (Resolution 4, R-LD2, R-LD3), a smoke build of a platform (Resolution 4, R-SM1 to R-SM5), or the build of a tool app (the table below) | The baseline check, the whole-app check, an app build, the project file and a bundle file. These hold the code of the user, or a hash before its release. |
| 3 | The compiler is an official nightly, with the recorded sha256 (6.2, R-CV6): the sha256 of (the tag of the fact, the asset target of this machine) is in `pinned`, because the probe ran with the compiler of this machine (Design Q492) | Source builds, links and copies (6.6). The tag of a fact is the nightly tag, or for a release the tag form `X.Y.Z`: the facts of a release are shared, hinted and published by that form (RQ16 (b)). A `-safe` twin fact goes into the queue and is sent only when the `GET /v1/toolchains` of the run lists it (Q277-16 (b), Q277c-3 (b)). (Registry R-CT2, R-AP57; Design Q431, Q672) |
| 4 | The hash came in an answer of the registry in this command (Registry 4, R-AP1, R-AP2, R-AP13, R-AP17) | A patched package (Resolution 7), and a hash on another host that the registry does not index. So the request tells the registry no new name and no new hash, and the privacy guard (R-RG4) already ran for it. The set is the `hash` of each artifact record and of each release in the answers of R-AP1, R-AP2, R-AP13, R-AP14 and the closure answer (`artifacts`, `releases`, Registry R-AP17). The hash of a dep of a record, `platform_hash`, the hashes of `unknown`, and the hashes of `runs`, `nearest` and `hints` (they name only hashes of the records) do not add to it (Design Q432). |
| 5 | No answer of this command had a `bot` row for the pair | A fact that a rank 2 row already gives (Resolution 3, R-EF3) |
| 6 | The result is `pass`, `fail` or `crash` (Resolution 4, R-RC1, R-RC2, R-RC4), and a `fail` is not a machine error (Resolution 4, R-SM7): a unit check has none (`roc check` does not link, Design Q536), and a build sets it from the list of R-SM7 | A hang (R-RC3), which a slow or busy machine can cause, a download error, which is no fact (R-P3), and an error that comes from the machine, not the platform |
| 7 | The target is one that the Worker takes for the kind of the record (Registry R-CT2, Design Q173, Q432): `any` for a package; `any` or a name of its `target_names` for a platform; `any` or any target for an app. When the answer has no artifact record of the hash (it came from a release row only), the kind and the targets come from the header of `packages/<hash>/main.roc` (CLI 7.3, R-DI7; the probe had the archive). The command reads a header file once and keeps the text, and this filter uses the kept text (Design Q535). With no such file, the row fails this filter (Design Q450). | A row that makes the whole hint request 400 (a package with a real target, a platform target that it does not build), so one bad row does not stop the rows of the request |

The build of a tool app (6.4, R-T21) passes filter 2 only when all of these are true:

| # | Condition |
| --- | --- |
| 1 | The app is a `github.com` release bundle that the registry indexes with the kind `app` (Registry 5, R-RE1) |
| 2 | The build uses the header of the bundle with no change: no `--resolve` (R-T1) and no override |
| 3 | It is not a build from a git ref (`--git`, section 2) |

Then each input of the build is public, and the app hash fixes all of them. The fact has the key (app hash, nightly, target), with the real target of the build. A smoke build has the key (platform hash, nightly, target). A queued fact holds no error text: the registry does not take one from a user (Registry 6.1, R-CT2).

R-SH4: The queue. Facts wait in the table `share_queue` of `compat.db` (6.1, R-TF7). A command that sent a request to the registry sends the queue at its end, after its output (not `tln publish`, R-PUB4 item 11): at most 2 requests (Registry 4, R-AP10) of at most 500 rows, oldest rows first, in at most 5 s in total (first guesses). The rest waits for a later command. Reason: the send must not hold the end of a command for long when the registry is slow. A row leaves the queue after a 200 or 201 answer, also when the answer lists it in `skipped` (Registry 6.1, R-CT14), or after a 4xx answer other than 429: the registry will not take that row. After a 429 answer, a 5xx answer or no answer, the rows stay, and a later command sends them again. A row that the registry got twice counts once (Registry 6.1, R-CT4). The send never changes the exit code, the output or the `--json` of the command. A queue write that fails (the file is busy, a SQLite error) prints one warning on stderr, the rows of that write are lost, and the command goes on; a `compat.db` with a newer format stops the command with exit code 19, as each write of the file (R-TF3; Design Q435). One write with more new rows than the cap of 10,000 keeps the last 10,000 of them: they are the newest (Design Q436). The details of the send (Design Q452 to Q459):

| # | Case | Rule |
| --- | --- | --- |
| 1 | `share = true` and no `share.json` | Talon makes the file with a new id (R-SH13), then sends |
| 2 | A fault of the send: the queue read is busy or fails, `compat.db` has a newer format, `share.json` does not parse, the `Unqueue` or the totals write fails | No send or no more send, no message, and no change of the exit code: the send runs after the output, and this rule wins over R-TF3 and R-TF6 for it. `tln share` (R-SH8) shows the fault of a file. |
| 3 | The 5 s | Measured with the clock of `Fx` in whole seconds, so the real bound is under 6 s. The timeout of each request is the time that is left, at least 1 s. |
| 4 | A status that this rule does not name (1xx, 202, 204, 3xx) | The rows stay, as for no answer |
| 5 | A 200 or 201 whose body does not decode (Registry R-AP10) | The rows leave, and `sent` counts them. `counted` and `first` add 0. Reason: the registry took the rows, and a row sent again counts once (Registry R-CT4), so rows that stay for a fault of the body would only fill the queue. |
| 6 | The times of R-SH6 | The clock of Talon (R-EV22). Only a request with a 200 or 201 answer is a send for them, so a run with only 4xx answers writes no `share.json`. |
| 7 | The second request | It goes only after a 200, a 201 or another 4xx to the first one. After a 429, a 5xx (also 503 `busy`, Registry R-AP82), a timeout or no answer, Talon stops the send. |
| 8 | `Unqueue` fails after a 200 or 201 | No totals write. The rows go again later, and the registry counts them once (`written` is 0 for them), so the totals stay correct. |
| 9 | After a failed `Unqueue` | The send stops: no second request. The totals cover only the requests whose `Unqueue` worked (Design Q464). Reason: the next write of the file is likely to fail too, and a second request would send rows that stay in the queue, with no gain (the registry counts a row once, Registry R-CT4). |
| 10 | A command that ends with an error (Design Q533) | The send runs when the command got an answer from the registry, except for exit 15, exit 19 and an end by a signal. It never changes the exit code. |
| 11 | Which commands send (Design Q534, Q541) | A command that sent a closure query or a release read of a group (R-DI1) sends: `update`, `install`, `upgrade` in each form that sends it (`upgrade roc` and a bare `upgrade` too), `add`, `verify`, `outdated`, `why`, `audit`. So do the commands that build a tool app or a smoke build, each wired with the slice of its facts. Not: a command that read only the compiler list or a toolchain page (`init`, `roc install`, `roc use`, `roc default`, `roc update`, the proxy), `list`, `share *`, `publish` (R-PUB4 item 11) and `probe --share` (R-PB6). |
| 12 | The queue wiring (Design Q538, Q539, Q543) | A round that probed, in the search or in the ladder, puts its facts in the queue right after the facts write: one `Pinned` read for the (tag, target) pairs of the round, one clock read, one `Queue` write, no call when no fact can pass filters 1 and 2. The rows are in the order of the probe results. A `--dry-run` command queues and sends. The send runs after the output. |
 At most 10,000 rows wait (first guess). Beyond that, Talon drops the oldest rows. `tln share off` empties the queue.

R-SH5: The contributor id is 16 random bytes in lowercase hex. Talon makes it the first time that sharing turns on, and keeps it in `share.json` in the data dir (6.1, R-LY2). It stays when sharing turns off and on again. Only `tln share forget` (R-SH9) makes a new one, and `tln tool rm talon` removes it with the Talon data (6.5, R-RM10). It is not in `config.toml`: people often publish their config files, and the id is a bearer value (Design 8, R-SE15). On Unix, `share.json` has the mode `0600`. Talon prints only the first 8 characters of the id. Talon sends the id only to the registry, in the header `Talon-Contributor`, with user hints (R-AP10), `POST /v1/tokens` (R-AP37) and the machine form of `DELETE /v1/contributors/me` (R-AP36, with no JWT).

R-SH6: The tracker on the machine. `share.json` also holds the totals of this machine: `sent` (the rows sent), `counted` (the sum of `written` of the answers), `first` (the sum of `first` of the answers), and the times of the first and the last send. Talon changes them under the lock of the file (7.4, R-CC6). They stay when sharing turns off. A user who has not logged in has only these totals: the registry keeps the rows of each id (Registry 6.1, R-CT6), but it shows totals only to an account (R-CT10).

R-SH7: `tln share login` uses the GitHub device flow with the OAuth App `Talon` (Registry 6.1, R-CT8). Before the code, Talon says that a login ties this machine to the GitHub account: the results that it sent before move to the account, the next ones count for it, and the registry keeps them until `tln share forget`, or until their compiler is 12 months old, when it keeps only the totals (Registry 6.1, R-CT6, R-CT8, R-CT15). Then Talon prints `https://github.com/login/device` and the code, and waits for the person. Talon sends the GitHub token once, to `POST /v1/tokens` (R-AP37) with the id, and keeps the JWT of the answer in `share.json`. It never writes the GitHub token to a file. A login does not turn sharing on. With no `share.json`, Talon makes it with a new id under its lock before it prints the text, and sends that id (R-SH13, Design Q470). With `--offline` the command sends no request and stops with exit code 15, and the message says that the login needs the network (Design Q476). The text and the code go to stderr in both modes, as a prompt does (R-NR1), and `--quiet` does not hide them. The person declines, or the code expires: exit code 13 (`consent`). GitHub or the registry does not answer: exit code 15.

R-SH8: `tln share` with no word prints: on or off, and the condition of R-SH2 that turns it off; the first 8 characters of the id; the totals of R-SH6; the count of queued rows; and, with a JWT, the GitHub login and the totals of the account (`GET /v1/contributors/me`, R-AP35). A 401 answer means that the JWT expired or stopped: Talon removes it and prints `run tln share login`. The text and the `--json` fields are a proposal (CLI 3, R-OUT2). The details (Design Q477 to Q479, Q488):

| Case | Talon does |
| --- | --- |
| A 401 to the `GET`, or a JWT with `token_expires_at` at or before now (no `GET`) | Removes the JWT. Prints the local lines, then `run tln share login` on stdout. Exit code 0: the status is a report (R-E7). `--json`: `data.login_needed` is `true` (left out otherwise). |
| The registry is `direct`, or `--offline` | No `GET`. The local lines only, exit code 0, the JWT stays. |
| The `GET` has no answer, a 429, a 5xx, or a 2xx body that does not decode | The local lines, and a warning on stderr that names the cause (with the `Retry-After` time for a 429). Exit code 0. The JWT stays. |
| No JWT | `--json` has `"account": null` (the catalog writes `null` for a value that does not exist, section 3), and no account lines. |

R-SH9: `tln share logout` sends `DELETE /v1/tokens` (R-AP38), so each token of the account stops, and removes the JWT from `share.json`. `tln share forget` sends `DELETE /v1/contributors/me` (R-AP36), with the JWT when Talon has one: then the registry removes the account, its results and the links of each machine to it. With no JWT, it removes the results that this machine sent before a login. Then Talon removes the JWT, makes a new id, and sets the totals of R-SH6 to 0. The details (Design Q480 to Q487): the `DELETE` of `logout` and `forget` is a write, so with `--offline` they send no request and exit with code 15, and a failure of it (no answer, 429, 5xx) is exit code 15 and changes no local state. `logout` with no JWT, or with no `share.json`, sends nothing, makes no file, prints that there is no login, and exits with 0. `logout` with a 401, or with a JWT past `token_expires_at` (no request), removes the JWT and exits with 0, because the token is already of no use. `forget` with a JWT sends only `Authorization` (Registry R-CT16 row 7). `forget` with a 401, or with a JWT past `token_expires_at` (no request), changes nothing, JWT included, and tells the person to run `tln share login` and then `tln share forget`: the exit code is 20 for the 401, and 2 for the expired JWT. Reason: the account data is still at the registry, and the JWT must stay so that a later `forget` is not the machine form, which would not delete it. `forget` with no `share.json` sends nothing, makes no file, and exits with 0 after it says that there is nothing to forget. The counts that went into `compat_hints` stay, because they hold no id (Registry 6.1, R-CT7). The message says so. `forget` does not change `share`.

R-SH10: `tln share login`, `logout` and `forget` need a registry: with `direct`, Talon stops with exit code 2. `tln share on` with `direct` writes the setting and prints that Talon shares nothing while the registry is `direct`.

R-SH11: The first-run prompt. When `share` is not set, the first command that runs in interactive mode (section 4, R-NM1) asks R-NI16 before it does its work. Talon writes the answer, `true` or `false`, so it asks once. Talon does not ask in these cases:

| Case | Reason |
| --- | --- |
| `tln share` and its words | The command sets or shows the value |
| `tln setup` with no terminal | With a terminal, `tln setup` asks R-NI16 after the setup prompt R-NI14 (Design Q694), so a new user meets both questions in the install. This first-run rule is the fallback for an install with no terminal or with `--yes` (`--yes` does not answer R-NI16, R-NM10, R-NM12). |
| The `roc` proxy (6.2) | It runs `roc` for the user, and it has no prompts of its own |
| `--help`, `--version` | |
| The conditions 2, 4 or 5 of R-SH2 turn sharing off | The answer would change nothing now. Talon asks on a later run, when the condition is gone. |

With no answer (end of input), Talon writes nothing, and the command goes on with sharing off. The prompt reads and checks the `share` key only: a bad `registry` or another key does not stop it (Design Q556). The prompt shows at most once in one `tln` process, and at most once in a tree of `tln` processes: a `tln` that asked R-NI16, or that has `TALON_SHARE_ASKED=1`, sets `TALON_SHARE_ASKED=1` in the env of each child that it starts (a `tln run` step, R-RUN3, a tool of `tln x`, the compiler of the proxy). A `tln` that sees it does not ask (R-EV29, Design Q215). So the steps of one `tln run` do not ask again after end of input. A later command of the person, with no such parent, asks again (R-NI16).

R-SH12: The device flow of `tln share login` (R-SH7, Registry R-CT8, Design Q206). It follows RFC 8628 and the GitHub device flow. `<web>` is `https://github.com`, or `TALON_GITHUB_WEB` when it is set (R-EV28). Each request has `Accept: application/json` and `User-Agent: tln/<version>` (Registry R-AP45; Design Q471), and its body is a form (`application/x-www-form-urlencoded`) in which every value is percent-encoded, so the `grant_type` is `urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Adevice_code` (Design Q472). Each request has the timeout of every small request, 20 s (R-DA9). Talon never puts a token or a device code in a command line or a log (Design Q224).

| # | Step | Rule |
| --- | --- | --- |
| 1 | The code | `POST <web>/login/device/code` with `client_id` (the constant of Registry R-CT8 row 1) and no `scope`. The answer gives `device_code`, `user_code`, `verification_uri`, `expires_in` and `interval`. Talon prints `<web>/login/device` and `user_code` (R-SH7), not the `verification_uri` of the answer. |
| 2 | The wait | Talon waits `interval` seconds before each poll. No `interval` in the answer: 5 s (RFC 8628, 3.2). Talon uses the value of the answer as it is, also 0 (the fake server of an L3 case gives 0). The wait is a sleep of `Fx` (TESTING.md TW2). |
| 3 | The poll | `POST <web>/login/oauth/access_token` with `client_id`, `device_code` and `grant_type=urn:ietf:params:oauth:grant-type:device_code` |
| 4 | `authorization_pending` | Poll again after the wait |
| 5 | `slow_down` | The wait becomes the `interval` of this answer when it has one, else the wait plus 5 s (RFC 8628, 3.5). Then poll again. |
| 6 | `access_denied` | Exit code 13 (R-SH7) |
| 7 | `expired_token`, or `expires_in` seconds passed since the answer of step 1, by the clock of `Fx` | Exit code 13 (R-SH7). Talon sends no poll after the end time. |
| 8 | An answer with `access_token` | Talon sends it to `POST /v1/tokens` (R-SH7, Registry R-AP37) and keeps it only in memory |
| 9 | Another `error` (`device_flow_disabled`, `incorrect_client_credentials`, `incorrect_device_code`, `unsupported_grant_type`, an unknown text) | Exit code 1 (`internal`): the client id or the code of Talon is wrong. The message gives the `error` text. |
| 10 | No answer, a 5xx answer, or a body that is not JSON | Exit code 15 (R-SH7) |
| 11 | A 2xx body that is JSON but misses a member that the step needs (`device_code`, `user_code`, `expires_in` in step 1; both `error` and `access_token` in step 3), or an answer of `POST /v1/tokens` that does not decode (Registry R-AP51) | Exit code 15, as a 2xx answer that does not decode (R-E6). The message names the step (Design Q475). |

R-SH13: The form of `share.json` (R-SH5 to R-SH7, R-TF1, Design Q201). Format 1. Each time is a UTC time in RFC 3339 text with whole seconds, as the other Talon files (`installed_at`, R-T4). Example: `{"format":1,"id":"<32 hex>","sent":0,"counted":0,"first":0,"first_sent_at":null,"last_sent_at":null,"token":null,"token_expires_at":null,"account":null}`.

| Member | Type | Value |
| --- | --- | --- |
| `format` | integer | 1 |
| `id` | text | The contributor id of R-SH5: 32 lower-case hex characters |
| `sent` | integer | The rows that this machine sent (R-SH6): the sum of the rows of each request that got a 200 or 201 answer |
| `counted` | integer | The sum of `written` of these answers (Registry R-AP10) |
| `first` | integer | The sum of `first` of these answers (Registry R-CT4) |
| `first_sent_at`, `last_sent_at` | text or null | The times of the first and of the last request that got a 200 or 201 answer. `null` before the first one. |
| `token` | text or null | The JWT of `POST /v1/tokens` (Registry R-AP37). `null` with no login. |
| `token_expires_at` | text or null | The `expires_at` of that answer (milliseconds, Registry R-AP50), rounded down to whole seconds, as RFC 3339 text (Design Q474). `null` with no JWT. A JWT past this time is not sent: Talon removes it, as for a 401 (R-SH8). |
| `account` | object or null | `{id, login}` of that answer, for R-SH8. `null` with no JWT. |

`tln share forget` (R-SH9) writes a new `id`, 0 for the 3 totals, and `null` for the other known members of R-SH13. A member that Talon does not know stays (R-TF2, Design Q487). `tln share logout` writes `null` to `token`, `token_expires_at` and `account`. A `share.json` that is missing is made when sharing turns on (R-SH5), or when a send, `tln probe --share` or a login needs the id. `tln share` with no word (R-SH8) makes no file: with no file it prints `id: none` and the totals as 0 (Design Q213). In `--json`, the `data` member is `"id": null`, as the catalog writes `null` for a value that does not exist (section 3, Design Q217). On Unix, Talon sets the mode `0600` on the temp file of R-CC1 before the `rename` (a child `chmod`, as Design R-HF2; nothing on Windows).

### The project

A command that uses a project works on one project file: a `.roc` file with an `app`, `package` or `platform` header. Most projects have one project file, `main.roc`. A workspace (Design 4.4) has one for each member.

| # | Command | Uses a project |
| --- | --- | --- |
| R-PD14 | `install` (and `add`), `remove`, `update`, `upgrade`, `outdated`, `why`, `list`, `patch`, `probe`, `verify`, `audit`, `publish`, `roc use`, `path` (R-PTH4) | Yes. Talon finds it with R-PD1 to R-PD6. |
| R-PD15 | `init` | It creates `main.roc` in the current directory (section 5). It does not search. |
| R-PD16 | The other `roc` subcommands, `tool`, `x`, `cache`, `setup`, `yank`, `move`, `run` | No. They reject `--file`. `run` and `tln x <key>` find a `talon.toml` with the walk of R-RUN12, not a project file (R-RUN12, 6.4 R-PT11). They still record project files (R-PD9). A relative selector `@+N` or `@-N` (section 2) uses the target file of the proxy (R-PD7). |
| R-PD17 | The `roc` proxy | Its target file (R-PD7). It has no Talon flags. |

| # | Rule |
| --- | --- |
| R-PD1 | The start directory is the current directory. With `--file <path>`, the start directory is the directory of that file, and that file is the project file. The command then acts as if it ran in that directory. |
| R-PD2 | Talon walks up from the start directory. The walk stops after the first directory that holds `.git` (a directory or a file), or at the home directory, or at the file system root. Talon checks the stop directory too. So a `main.roc` or a `talon.toml` outside the repository has no effect. |
| R-PD3 | The workspace root is the nearest directory on the walk with a `talon.toml` that has a `[workspace]` table. Its member files are the files that its `members` patterns match (Design 4.4). |
| R-PD4 | With no `--file`, Talon looks for the project file in each directory of the walk, from the start directory up. It stops at the workspace root, if there is one. In each directory: (1) if it holds member files, the project file is the member file when it is the only one, and with 2 or more Talon stops with exit code 2 and lists them; (2) else, if it holds `main.roc`, that is the project file. At the workspace root, only member files count. Talon finds no other file name by itself: for example, the member `examples/hello.roc` needs `--file`, or a start directory where it is the only member file. |
| R-PD5 | A member file is part of its workspace: the command works on the workspace, with that file as the current member (Design 4.4). A project file that is not a member file is a standalone project, also inside a workspace directory: the workspace has no effect on it. With no project file and a workspace root, the command works on the workspace with no current member. With neither, the command stops with exit code 2. The error names the directories that the walk checked, and `--file`. |
| R-PD6 | The `talon.toml` of a standalone project is the `talon.toml` in its own directory, if that file has no `[workspace]` table. A `talon.toml` in a parent directory is the intent of another project and has no effect. The `talon.toml` of a member is the nearest one on the path from the member directory up to the workspace root (Design 4.4). |
| R-PD7 | The `roc` proxy does not search for a project file. Its target file is the file that roc compiles: the first argument that names a `.roc` file, else `main.roc` in the current directory (Resolution 13). Then R-PD1, R-PD3, R-PD5 and R-PD6 apply, as for `--file <target file>`, to find its `talon.toml`. With no target file, the proxy uses no header and no `talon.toml`. |
| R-PD8 | The project file must have an `app`, `package` or `platform` header, or be a default app (R-PD18). Else Talon stops with exit code 2. A file with no header and no `main!` declaration stops with exit code 2 (Design Q707). |

Known projects. GC (6.3) and R-RR2 (6.6) use the list `talon/projects.json` (6.1):

| # | Rule |
| --- | --- |
| R-PD9 | Each command that uses a project records each project file that it reads: its canonical absolute path and the last-use time. A workspace command records each member file that it reads. `tln init` records the file that it creates. `tln run` and `tln x <key>` (6.4, R-PT11) use no project file (R-PD16), but they record the project files under each `talon.toml` that they read: the member files of R-EA1 for a workspace file (each member file for the root file), else the project file of R-PD4 in its directory. With no app file there, they record the path of that `talon.toml` itself. So GC keeps their project tools (6.4, R-PT14). |
| R-PD10 | The proxy records its target file when the file has an `app`, `package` or `platform` header. It writes `projects.json` only when the entry is new or its last-use time is older than 1 day, so most runs write nothing (cost target, 6.2). |
| R-PD11 | Talon never records a temp copy (`talon/tmp/`, 7.4) or a file in `packages/<hash>/`. |
| R-PD12 | An entry holds only the path and the last-use time. GC and R-RR2 read the header of each project file again when they run: its `roc:` pin, and its closure from the package headers in the cache. So a hand edit of the header counts. An entry whose path is a `talon.toml` (R-PD9, `tln run`, `tln x <key>`) has no header: GC reads only its `[tools]` (6.4, R-PT14), and R-RR2 ignores it. GC also reads `[toolchain] roc = "=<id>"` of a root `talon.toml` and keeps that build (R-CH17, Design Q619). A header pin of a user channel is read by the mapping of R-CH6. When no table has its `tag-prefix`, GC prints one warning that names the project and the pin, keeps the entry in the list, keeps no build for that pin, and goes on: GC does not stop on one project (Design Q708). When 2 tables of `config.toml` have the `tag-prefix` of a header pin and no project table has it, GC keeps the build of each table, with the same warning: GC must not remove a build that a project can use. |
| R-PD13 | An entry leaves the list when GC or R-RR2 finds that its file is missing or has no `app`, `package` or `platform` header (for a `talon.toml` entry: that the file is missing), or when GC finds that its last use is older than the GC age (6.3). Such an entry protects nothing. `tln cache clean` keeps the list (6.3). |
| R-PD18 | A default app is a project file with no header and a top-level declaration `main!`. A file with a `module [...]` header is not a default app, also when it declares `main!`: roc reads it as a module (`rootAppKind` gives `.non_app`), so R-PD8 stops with exit code 2. roc builds it with the built-in Echo platform (`src/parse/AST.zig` `rootAppKind`, `src/cli/default_app.zig`). Talon reads it as an app with the header `app [main!] {}`: no platform entry, no packages, no `roc:` pin. Each rule that names a file with an `app` header (for example R-PD13) includes a default app. A command that only reads (`tln list`, `tln outdated`, `tln verify`, `tln audit`) works on a default app and changes no file. The proxy and the lenient search do not change, and the proxy never writes a header (Design Q707). |
| R-PD19 | A command that must write a header entry of a default app first writes the line `app [main!] {}` as line 1, followed by one empty line, as a span edit (R-H1). The 2 new line ends are the line end of the first line of the file (`\r\n` when that line ends with `\r\n`, else `\n`), so a CRLF file stays a CRLF file. Then it does its normal edit. The other bytes of the file do not change. The list is always `[main!]`. The command prints one line that names the new header (the text is a TW24 proposal of CLI slice 299). The commands are those that write the header: `tln add`, `tln install <pkg>`, `tln update`, `tln upgrade`, and `tln roc use` and `tln upgrade roc` when they write a `roc:` pin. A command that writes no header entry never adds the header: `tln roc use <user channel>` writes only `talon.toml` (R-CH14). With `--dry-run` the file does not change and the command prints the same line. With a refusal before the write, the file does not change and the line is not printed. `--json`: the `data` of each command that can write a header has the boolean field `header_added`, always present, `true` or `false` (decided by the user, 2026-12-09) (Design Q707). After Design Q708, `tln roc use <user channel>` writes the header in an app project when the channel is header-pinnable (R-CH6), so it adds the header then. |

### Environment variables

R-EV1: A flag has priority over a variable (6.1).

| # | Variable | Value | Effect | Where |
| --- | --- | --- | --- | --- |
| R-EV2 | `TALON_REGISTRY` | A URL, or `direct` | The registry | Registry precedence above |
| R-EV3 | `GITHUB_TOKEN`, `GH_TOKEN` | A token | GitHub API token | Above |
| R-EV4 | `TALON_NIGHTLY` | `0`, `1` | The `nightly` switch | Resolution 1 |
| R-EV5 | `ROC_TOOLCHAIN` | A full compiler id | Compiler selection, rank 2 | Resolution 13 |
| R-EV6 | `TALON_AUTO_INSTALL` | `ask`, `yes`, `no` | Required compiler and Zig downloads | 6.2, R-DL5 |
| R-EV7 | `TALON_PROXY` | `0` | The proxy does no extra work | 6.2 |
| R-EV8 | `TALON_INTERACTIVE`, `CI`, `DEBIAN_FRONTEND`, `NONINTERACTIVE` | See section 4 | Interactive or non-interactive mode | 4 |
| R-EV9 | `NO_COLOR` | Any | No color | 4 |
| R-EV10 | `TALON_YES` | `1` | The install script does not prompt | 6.5, R-IS4 |
| R-EV11 | `ZIG` | A path | The Zig for source builds | 6.6, R-D1 |
| R-EV12 | `TALON_DOWNLOADER` | `curl`, `wget` | The program for downloads | 7.5, R-DA2 |
| R-EV13 | `XDG_CACHE_HOME`, `ROC_CACHE_DIR`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME` | Paths | Directory roots | 6.1 |
| R-EV14 | `TALON_GITHUB_API` | A base URL | Test hook (below) | Below |
| R-EV15 | `TALON_GITHUB_RAW` | A base URL | Test hook (below) | Below |
| R-EV16 | `TALON_ZIG_INDEX` | A URL | Test hook (below) | Below |
| R-EV17 | `TALON_IN_PROXY` | `1` | Set by the proxy for the compiler that it runs. A proxy that sees it does not use rank 7. | Resolution 13 |
| R-EV18 | `TALON_NOW` | A UTC time, RFC 3339 | Test hook (below) | Below |
| R-EV26 | `DO_NOT_TRACK` | Set, not empty and not `0` | Talon shares nothing by itself. `tln probe --share` still sends. | 1, R-SH2 |
| R-EV27 | `TALON_GITHUB_WEB` | A base URL | Test hook (below) | Below |
| R-EV29 | `TALON_SHARE_ASKED` | `1` | Set by a `tln` for its children after the first-run prompt. A `tln` that sees it does not ask R-NI16. Only the exact text `1` counts. Any other value, also empty, `0` or `true`, is not set (Design Q217). Talon sets it when it showed the prompt (also when the answer was end of input) or when it saw the variable, in the env of each child: a `tln run` step, the compiler of the proxy and a tool run. | 1, R-SH11 |
| R-EV30 | `TALON_LOG_KEY` | A log verifier key | A key for a registry (7.6, R-LV5). It has priority over `log-key` of `config.toml` (R-LY4). A bad value: exit 2. | 7.6 |

Test hooks. With them, a test (`TESTING.md` 3) needs no network and no real clock. A user does not need them.

| # | Variable | Rule |
| --- | --- | --- |
| R-EV19 | `TALON_GITHUB_API` | The base URL of the GitHub REST API, in place of `https://api.github.com` (7.3, R-DI2, the list of compiler releases, and the source archive of a git ref, 6.6, R-R3). When it is set, Talon reads no token source and sends no token. It changes no header URL and no group (R-H5). Asset URLs come from the API answers, so a fake API can give loopback asset URLs. |
| R-EV20 | `TALON_GITHUB_RAW` | The base URL in place of `https://raw.githubusercontent.com`, for the `.roc-version` hint (7.3, R-DI8). Talon sends no token there. |
| R-EV21 | `TALON_ZIG_INDEX` | The URL in place of `https://ziglang.org/download/index.json` (6.6, R-D2). The Zig archive URLs come from its answer. |
| R-EV22 | `TALON_NOW` | The time for each decision of Talon about the age of data: GC ages (6.3), the last-use times that Talon records (R-PD9, R-CC9), `min-release-age` (R-C7), and the time that a resolve prints (Resolution 11). It does not change the age of a lock heartbeat or of a temp (R-CC2, R-CC12): these tell if a process is alive, so they use file modification times and the real clock. It does not change the age of a cached release list page (R-DI2, Design Q639): Talon uses the file time of the page and the real clock. It does not change the clock of roc: roc expires its build-cache files by itself (Design 2.2). |
| R-EV28 | `TALON_GITHUB_WEB` | The base URL in place of `https://github.com` for the 2 requests of the device flow of `tln share login` (R-SH12): `/login/device/code` and `/login/oauth/access_token`, and for the URL that Talon prints (Design Q206). It changes no header URL, no group, no asset URL and no other request. The device flow sends no GitHub token (R-RG3), so the hook reads no token source. |

R-EV23: Packages in tests. Talon has no fetch map from a header URL to another host: that is a second kind of mirror (7.1, R-H5). A test gets a package in one of two ways:

| # | Case | How |
| --- | --- | --- |
| R-EV24 | The header URL must keep `github.com`: group keys, lookup, R-H5 | The case pre-fills `packages/<hash>/` in its cache. Talon and roc accept it with no sidecar (Design 9 Q2, 7.2), and fetch nothing. |
| R-EV25 | A test of the fetch path: download, hash check, a slow body, a 404 | The fixture uses a loopback URL, for example `http://127.0.0.1:<port>/x/1.0.0/<hash>.tar.zst`. Talon accepts the package URLs that roc accepts: `https://` to any host, and `http://` only to `127.0.0.1`, `::1` and `localhost` (`roc:src/unbundle/download.zig`, test in `research/roc-http-fetch/`, Design 9 Q24). A loopback URL is its own group (Design 2), so these cases do not test the identity of a `github.com` package. |

### `tln audit`

`tln audit` is built in P2 (Design 7, R-PH5, Design Q620, Q629). Its advisories and its scanner hook are P3. R-AU7 gives the warnings of a resolve.

R-AU1: `tln audit` checks each hash in the closure of the project file: the header entries (Design 4.2) and the deps of each package header, to the end (7.3, R-DI7). It also checks the hash of the `url` of each project tool of the project (6.4, R-PT8), and only that hash: the closure of a tool is in its own header (R-PT4). It reads the release state of each hash from the index of the command: with a registry, the closure answer (Registry 4.1, R-AP17); with `direct`, the release list of R-DI2 for each group of the closure. So in `direct` mode, `audit` also lists transitive groups, which R-DI1 does not do for a resolve. It uses the state of now, with no snapshot (Registry 7.2, R-YK5). Details (Design Q620): (1) A closure hash with no release in the answer (in `unknown`, or a host with no index): not checked, not counted in `checked`, no ingest (audit writes nothing to the registry); one note for each, `note: not checked: <name> <version>: the registry has no release of it` (JSON `{"kind":"not-indexed","name","version","hash"}`); the exit code does not change. (2) `tln audit --offline`: exit 2, `tln audit reads the index of now, so it does not take --offline`. (3) A repository that the privacy guard (R-RG4) refuses, with no kept public answer: for `tln audit` only, a `repo-missing` finding for each hash of it; its hashes stay out of the query, and the other hashes are checked. (4) The closure query is the body of `tln why` (Design Q499, Q502): no `groups`, the header hashes then the tool hashes, the held nightly as the window when the members agree. With `direct` (Design Q621): (5) An entry with no index: `note: not checked: <name> <version>: no index without a registry`. (6) A package that is not in the cache and whose archive is gone (404): for `tln audit` only, the node is a leaf: its own finding is reported, its deps are not checked, and a note `note: not checked: the deps of <name> <version>: its archive is gone`. (7) Audit uses the R-DI2 60 s page reuse as it is; `--offline` stays exit 2. The last line is the R-C6 note. The gone archive of (6) (Design Q623): only an HTTP 404 of the archive download makes a leaf; any other status, a network error, `--offline` with no archive, or an unbundle failure still stops audit (exit 15, 16 or 18). Any node of the walk can be a leaf, a header entry too; a leaf with no R-AU2 reason gets only the note, no finding. A second `tln audit` downloads the archive again: there is no negative cache of a 404 (it can be a short fault of the host). The note comes after the `not-indexed` notes and before the R-AU4 note, in entry order; in `--json` it is `{"kind":"deps-not-checked","name","version","hash"}`, after the `not-indexed` notes.

R-AU2: A finding has one `reason`. Both modes use these values. A new `withdrawn` value of the registry (Registry 7, for example R-PU24) gets its own row in this table: A `withdrawn` value that this `tln` does not know gives a finding whose `reason` is that text (`Other`). It fails, and in R-AU13 it comes after `repo-missing` and before `release-missing` (Design Q620). With `direct` (Design Q621): (1) `moved`: GitHub's 301 `Location` holds a repository id, not a name. `tln audit` follows one 301, 302, 307 or 308 of page 1, only to the same API base. The finding is `moved` also when no successor is known. The successor is the owner/repo of the `html_url` of the first release in the new list, unless it is the same name in any case. Redirected pages are not kept in the cache. Resolve commands keep exit 15 on a 301. (2) The header tag with 0 package assets: `asset-replaced`, `new_hash` null. The header hash among 2 or more assets: no finding. 2 or more other assets: `asset-replaced`, `new_hash` null. Exactly one other asset: `asset-replaced` with that hash. `since` is null.

| `reason` | Registry source | `direct` source | Fails (R-AU3) |
| --- | --- | --- | --- |
| `yanked` | `releases.yanked` (Registry 7.2, R-YK4; P2, Design Q629) | None (R-AU4) | Yes |
| `release-missing` | `withdrawn` = `deleted` or `unpublished` (Registry 7, R-PU17) | The tag is not in the release list. `direct` cannot tell a deleted release from a draft. | No |
| `prerelease` | `withdrawn` = `prereleased` or `edited` (R-PU17) | `prerelease` is true | No |
| `asset-replaced` | `withdrawn` = `asset-replaced` (Registry 7, R-PU20) | The tag has another package asset (7.3, R-DI15) | Yes |
| `repo-missing` | `withdrawn` = `repo-missing`, and the `repos` state `missing` (Registry R-PU24, R-TP11) | The release list call (R-DI2) answers 404: the repository is deleted, or it is private (Design N4) | Yes |
| `moved` | The `repos` state `moved`, with the successor of R-AP32 (Registry R-TP14) | The release list answer comes from another name, because GitHub redirects a renamed repository. A move to a new repository (R-AP31) has no `direct` source. | No |

| # | Rule |
| --- | --- |
| R-AU3 | Exit code 21 (`findings`, section 3) when a finding that is not ignored (R-AU9) has "Yes" in the column "Fails" of R-AU2. Else exit code 0, and the other findings print as warnings. Reasons: a yank is the decision of the maintainer. A replaced asset breaks a build on a new machine (7.1, R-FE6). A missing repository also breaks it: the asset of a deleted repository is gone, and the asset of a private repository needs a token (Design N4). A missing release still downloads until GitHub removes the asset, a prerelease is a label, not a defect, and a moved name still has the same bytes at its old URL. |
| R-AU4 | With `direct`, Talon also prints the note of Resolution 2, R-C6 (`note: no yank and advisory data without a registry`, id `no-yank-data`). The note is not a finding. With a registry there is no note: the registry has the yank data (Design Q629). The advisories and the scanner hook are P3 and have no note until then. |
| R-AU5 | With `--json`, a run with exit code 21 has `ok` false, `error.kind` `findings`, and the report in `error.details`, in the same form as `data` of a run with exit code 0 (R-J4, R-J5). |
| R-AU6 | `tln install --frozen` (Resolution 12, R-LF1) makes no index call (R-DI1), so it does not see findings. A CI job runs `tln audit` as its own step (section 5, R-IN6). A download 404 of a URL in the closure (7.1, R-FE6) gives a message that names `tln audit`. |
| R-AU7 | A command that resolves prints one warning for each closure hash whose release state it already has and that has a reason of R-AU2: with a registry from the closure answer (R-AP17), with `direct` from the release lists that it read (R-DI1). It sends no extra request, and the warning does not change the exit code. The warning gives the reason and the fix of R-AU8. Details (Design Q622): (1) The commands: `install`, `add`, `update`, `upgrade`, `init`, `verify`; not `--frozen` or `--offline` (no closure answer), and not `outdated`, `why`, `list`, `remove`. (2) The hashes: the closure after the pick (with `--dry-run`, the planned closure), all members, no project tools; with a held move, the second answer is read first. A hash with no release row gives nothing (no `not-indexed` note). (3) `[audit] ignore` applies: an ignored finding gives no warning. A bad item is skipped with no stop and no line; there is no unused-item note. (4) With `direct`, an `asset-replaced` finding with a known new hash prints nothing here, because `Index.candidates` already prints the R-DI15 warning. (5) The text: `warning: <alias | edge via a, b>: <name> <version> <state>. Fix: <fix>.` on stderr, kept with `--json` and `--quiet`. The lines are printed only when the command succeeds: after the check, the consents (the held-move consent) and the writes, just before the owner lines of Registry R-PU30. A command that fails (a failed ladder, a refused consent, a write conflict) prints its error and no line; the `--json` `audit_warnings` data does not change. This holds for `install`, `install <names>`, `add`, `update`, `upgrade`, `init` and `verify` (Design Q635; the owner note, Q634 (9)). `--json` adds `data.audit_warnings` = `[{name, group, version, hash, alias, via, reason, successor, text}]`, left out when empty. With `direct` (Design Q623): R-AU7 uses every release list that the run read (the last read of each repository); it sends no request for the warnings, and `--offline` prints none. Example for `release-missing`: `warning: json1: acme/json 1.0.0 has a deleted release. Fix: tln update json1.` |
| R-AU8 | The fix text. For a header entry: `tln update <alias>`. For a transitive entry: update the package that needs it (`tln why <name>`, with the name of R-SC15), or use `[overrides]` (Resolution 6). For `asset-replaced`, Talon also asks the author to release a new version. For `moved`, and for each other reason when the name has a successor: `tln update <alias>`, which follows the successor (Registry R-PU28). For `repo-missing` with no successor: replace the package (`tln remove <alias>`, then `tln add` of another package), or accept the finding with an ignore item (R-AU9). A project tool (R-PT8): `alias` null, `via` `[]`, the new data field `tool` (the `[tools]` key), the place cell `tool: <key>`, the fix `tln update --tool <key>`. The tool hashes go in `hashes` of the one closure query, after the header hashes (Design Q620). |

R-AU9: Ignore a finding. Two sources, joined: the key `ignore` of the table `[audit]` in `talon.toml` (a list, shared by the team, Design 4.3), and the flag `--ignore <item>`, which can occur more than once (one run). An item is `<full name>@<version>:<reason>`, for example `roc-lang/json@2.1.0:yanked`. The full name is the form of R-SC7 (section 2). The reason is required, so an ignore covers one finding, and a new finding of the same release with another reason still counts. This is the model of `bun audit --ignore` and of `cargo audit --ignore`. The reason of an item is any text of `[a-z][a-z0-9-]*`, so an item for a new `withdrawn` value works with an older `tln`; an item of an unknown reason with no finding is only an unused ignore (Design Q620).

| # | Rule |
| --- | --- |
| R-AU10 | An ignored finding prints as a note (`ignored: <item>`), and does not count for R-AU3. In `--json`, the finding has `ignored` true. |
| R-AU11 | An item that matches no finding prints a note `unused ignore: <item>`, so that a team sees a stale item. It does not change the exit code. |
| R-AU12 | An item that does not parse: exit code 19 in `talon.toml` (`input`, section 3), exit code 2 for the flag. In a workspace, `[audit]` is a table of the root `talon.toml` only (Design 4.4, R-WS5). An advisory (P3) gets its own item form when the design adds advisories. A bad `[audit] ignore` item stops only `tln audit`, not other commands (an exception to R-TF4, Design Q620). |
| R-AU13 | One hash gives at most one finding. When more than one reason of R-AU2 applies, the finding has the first reason in this order: `yanked`, `asset-replaced`, `repo-missing`, `release-missing`, `prerelease`, `moved`. So a reason that fails comes before a reason that does not fail. The finding also has the successor when its name has one, so that the fix of R-AU8 can name it. An unknown `withdrawn` value (R-AU2) comes after `repo-missing` and before `release-missing` (Design Q620). |
| R-AU14 | For the reason `moved`, the R-AU7 warning of a resolve is the note of Registry R-PU28 (`json: moved to acme/roc-json. Run: tln update json`). Talon prints one line for each entry, not a second warning. `repo-missing` is P2 (Registry R-PU24), so its R-AU7 warning starts in P2. `moved` starts in P2, for a rename (R-TP10) and for a move (R-AP31, Design Q626). The moved line is `json: moved to acme/roc-json. Run: tln update json` (Design Q622, Q629). The moved line follows R-AU7 (5): only when the command succeeds (Design Q635). |
| R-AU15 | In a workspace (Design 4.4), `tln audit` works on the workspace (1, R-PD5): it checks the closure of each member. One hash that two members use gives one finding, with the members in `via`. The `[audit]` table is in the root `talon.toml` only (R-AU12, Design 4.4 R-WS5), and R-AU11 counts an item as unused only when it matches no finding of any member. Reason: an ignore item names a release, not a member, so it is one decision for the workspace, as `[resolution]` is. `via` stays the union of the header aliases over the members. The new data field `members` lists the member files that have the hash (`[]` for a tool). `alias` is the first header alias of a member in member order (Design Q620). |

### `tln move`

`tln move` is built in P2 (Design 7, R-PH5, Design Q631): the registry routes are built (Design Q626). It is the client of the move route (Registry 7.3, R-AP31, R-TP15). It runs in a `workflow_dispatch` job, because a move is a manual act, as a yank is (R-CM21).

R-MV1: `<old-name>` and `<new-name>` are full names of `github.com` (section 2, R-SC7). The repository of the job (`$GITHUB_REPOSITORY`) selects the request:

| Job repository | Flags | Request | Result (Registry R-TP15) |
| --- | --- | --- | --- |
| Not `<old-name>` | No `--to`, or `--to` equal to `$GITHUB_REPOSITORY` | `PUT /v1/packages/<old-name>/successor` with `{"name": "$GITHUB_REPOSITORY"}` | The move is done when the owner id of the job repository is the owner id of the old name, or when the old name has an offer that names the job repository. Else 403. |
| `<old-name>` | `--to <new-name>` (required) | `PUT /v1/packages/<old-name>/successor` with `{"name": "<new-name>"}` | An offer (202). The owner of `<new-name>` accepts it with `tln move <old-name>` in a job of `<new-name>`. |
| `<old-name>` or the successor | `--undo` | `DELETE /v1/packages/<old-name>/successor` | The successor is removed |

For `--undo` in a job that is not `<old-name>`, the client reads R-AP1 and stops with exit code 2 when the job is not the successor (R-MV2, Design Q631).

| # | Rule |
| --- | --- |
| R-MV2 | Talon checks these before it sends a request. Each failed check stops with exit code 2 (section 3, R-EC2), and the message names the check: no GitHub Actions OIDC variables (Registry R-TP2); `GITHUB_EVENT_NAME` is not `workflow_dispatch` (the registry refuses other events, R-TP15); `GITHUB_SERVER_URL` is not `https://github.com`; the registry is `direct` (section 1); a name is not a full `github.com` name; `--to` with `--undo`; no `--to` in a job of `<old-name>`; `<old-name>` is equal to the successor; the job repository is neither `<old-name>` nor the successor (for `--undo`, the successor of the old name in the R-AP1 read). The checks run in this order, each stop before any request that follows it (Design Q631): registry `direct` (2); `--offline` (15); the operand (2); the old name is a full name (2); `--undo` with `--to` (2); the value of `--to` is a full name (2); `GITHUB_REPOSITORY` (2); the names against the job (2); `GITHUB_EVENT_NAME` (2); `GITHUB_SERVER_URL` (2); the OIDC variables (2); the privacy guard (2, 15); the R-AP1 read (2, 15); the `--undo` check (2); the token request (2, 15); the write. A `GITHUB_EVENT_NAME` or `GITHUB_SERVER_URL` that is not set or is empty is not the value, and stops. A full name has two parts that are not empty, and Talon sends names in lower case. |
| R-MV3 | The privacy guard (R-RG6) checks the successor only. It does not check `<old-name>`: that name is already in the index, and its repository is often deleted (state `missing`, Registry R-TP11), so the guard would stop the main case of a move. The registry answers 404 for an old name that it does not index. `--undo` names no successor, so it has no guard. |
| R-MV4 | The token is the token of R-TP2 (Registry 7.1), for the job repository. A refused request gives exit code 20 (`rejected`, R-E6). The message gives the problem `detail`: for 422 `successor-mismatch`, the check that failed (Registry R-AP31: index, kind, `exposes`, chain). After a 429, a 5xx or no answer, Talon sends the request again as in Registry R-AP34, because R-AP31 is idempotent. The text is `<detail> (<type>). Fix the names or the workflow, then run the command again.`; for 403 `repository-changed` it is `<detail>. Only the registry operator can change this. Open an issue: <issues_url>` (Registry R-TP12) (Design Q631). |
| R-MV5 | `tln move` uses no project (R-PD16) and writes no file. It changes no header. A user sees the successor in `tln outdated`, and follows it with `tln update <alias>` (Registry R-PU28; built in P2, Design Q632). The output is in the catalog (section 3, a proposal, R-OUT2). Before a `PUT` by the new name, and before a `DELETE`, the client reads R-AP1 once (fresh) for the result `unchanged`; there is no read for an offer, a 404 read gives no `unchanged`, and the read is not sent again (Design Q631). |

### `tln publish`

`tln publish` (R-CM13) registers the release of the tag of the job (Registry 7, R-PU2). It has no argument (Design Q202, Q203).

| # | Rule |
| --- | --- |
| R-PUB1 | The release. Talon reads `GITHUB_REPOSITORY` (`owner/repo`) and `GITHUB_REF`. `GITHUB_REF` must be `refs/tags/<tag>`: the events `release`, a `push` of the tag, and `workflow_dispatch` on the tag give it (Registry R-TP3 rows 7 and 8). A variable that is missing or empty, or a `GITHUB_REF` that is not a tag, stops the command with exit code 2 (`usage`), before any request, as Registry R-AP27. The message names the variable, and for a branch ref it says that the job must run on a tag. |
| R-PUB2 | The asset URL. Talon reads `GET <api>/repos/<owner>/<repo>/releases/tags/<tag>` (`<api>` of R-EV19, the token rules of R-RG3). Then it applies R-DI3 and R-DI4 to that one release, and makes the URL with R-DI5. Each case that gives no candidate stops with exit code 2, before the OIDC token is read, and the message names the case: a 404 (no release for the tag yet), a draft or a prerelease (R-DI3), no `<prefix><hash>.tar.zst` asset (the message says that the upload must run before `tln publish`, Resolution 4, R-PB5), 2 or more such assets (R-DI4), or a URL that R-DI5 refuses. No answer or a 5xx answer: exit code 15. A rate limit: R-DI13. Reasons: the tag of `GITHUB_REF` is the `ref` claim of the token (Registry R-TP3 row 7), so the URL and the token agree, and the registry applies the same rules (Registry R-PU6), so Talon sends no request that gets 422. A release has at most one package asset for each prefix (R-DI4), and each prefix is its own package. `tln publish` of a release with 2 or more prefixes publishes each package in asset order, with one OIDC token, and prints one result line for each. A failure stops with its exit code after the earlier ones (Design Q664, Q279-8). The registry takes one package URL for each request (Registry R-AP75), and one OIDC token serves several requests until its `exp`. With `--json`, when a later package fails, the error output also lists the packages that are already published, because a publish cannot be undone. The text and the JSON shape are a proposal (CLI 3, R-OUT2; CLI slice 279c). |
| R-PUB3 | No facts (Design Q203). When `compat.db` has no fact of the asset hash that the `compat` member can hold (Registry R-AP8, R-PU5), Talon sends the body with no `compat` member (it is optional), and prints the warning `no probe facts for <hash>: run tln probe --range <bundle file> before tln publish` (a proposal, R-OUT2). The exit code does not change. Reason: as Registry R-PU39, the asset is already public, and the webhook, the reconcile and an ingest index it anyway. A stop would lose the provenance of the publish too. A workflow that must have the facts runs `tln probe --range` before the upload (Resolution 4, R-PB5). |
| R-PUB4 | The details of `tln publish` (Design Q507 to Q544). (1) Order of the checks (Q507). In this order, each stop before any request that follows it: the registry is `direct` (exit 2); `--offline` (exit 15, no request, the text says that `publish` needs the network, Design Q476); an operand (exit 2); `GITHUB_REPOSITORY` and `GITHUB_REF` (R-PUB1, item 5); the variables `ACTIONS_ID_TOKEN_REQUEST_URL` and `ACTIONS_ID_TOKEN_REQUEST_TOKEN` (Registry R-AP27, exit 2, the text names `permissions: id-token: write`); the release read and its stops (R-PUB2, exit 2 or 15); the facts of `compat.db` (R-PUB3); the API check (item 13, Q528); the token request; the publish. The variables come before the release read because they cost no request and the missing permission is the common fault. R-PUB2 still holds: the token is fetched after the release stops. (2) Flags (Q508, Q520). `--file` is accepted as for each project command (R-PD14) and names the new package of the API check (item 13, Q524). `--registry <url>` is read (R-FL5, R-RG1, R-RG7): `publish` is in `Opts.reads_registry`. An operand is exit 2. (3) `error_digest` (Q509). Each fact has `error_digest` `null`. `compat.db` keeps no digest, and a digest names a local path (Registry R-CT2). The member is required (Registry R-AP71), so it is written as `null`. (4) More than 500 facts (Q510). Talon sends the 500 facts of the newest nightlies (the order of Resolution R-NS1) and prints one warning: `sent 500 of <n> facts for <hash>: the registry takes at most 500 for a publish`. The exit code does not change. (5) The repository variable (Q512). `GITHUB_REPOSITORY` must be 2 non-empty parts split by one `/`, each of ASCII letters, digits, `.`, `_` and `-`. Else exit 2 and the message names the variable. (6) The timeout (Q511). 20 s for each request (R-DA9, R-CC12), also the publish. A request that Talon cut is sent again (Registry R-AP34, idempotent, R-PU14). After the last try the message says that the publish may be done and that the command can be run again. (7) The token request (Q513, Q515). `GET <ACTIONS_ID_TOKEN_REQUEST_URL>&audience=<B>` where B is percent-encoded (Registry R-TP17), and the header `Authorization: bearer <ACTIONS_ID_TOKEN_REQUEST_TOKEN>`. The answer is JSON with the member `value` (the OIDC token). No answer, a 5xx, a 429, a body that is not JSON or has no text `value`: exit 15. A 401 or 403: exit 2, the message says that the job needs `permissions: id-token: write`. The token is never in a command line or a log (Design Q224). (8) The tag in the path (Q514). The tag of `GITHUB_REF` must be one safe path part: ASCII letters, digits, `.`, `_`, `-`, `+` and `~`. Another tag (a `/`, a space, a `%`) is exit 2, before any request, with the message of R-PUB2 for a URL that R-DI5 refuses. The release path then takes the tag as it is, as the Worker does. (9) Texts after the retries (Q516). A 429 or a 503 `/errors/busy` after the 4 requests of Registry R-AP34 is exit 15 with the text of `Registry.refuse` (429: Design Q424; busy: Q445) and `after 4 requests`. A 401 after the new token is exit 20 (R-E6) with the `detail` of the answer and the words `the registry refused the new token too`. The texts are proposals (R-OUT2). A 403 `repository-changed` with an `issues_url` is exit 20 with the message of R-MV4 (Registry R-TP12): `<detail>. Only the registry operator can change this. Open an issue: <issues_url>`. The `issues_url` is in the message only, not in `--json` `error.details`. Without an `issues_url`, the text of `Registry.refuse` stays; any other 403 type (for example `forbidden`) keeps its own text (Design Q633). (10) `compat.db` busy or failed (Q517). One warning on stderr (`compat.db could not be read (<cause>): publishing with no probe facts`), then the body has no `compat` member. A `compat.db` with a newer format is exit 19 (R-TF3). (11) The queue (Q518). `tln publish` does not send the queue of R-SH4. It runs in a job where `CI` turns sharing off (R-SH2 condition 5), so there is no queue. (12) `Retry-After` (Q519). A whole number of seconds is used as given, at most 60 s, and 0 is 0. A value that is not a whole number (an HTTP date) is ignored and the schedule of R-AP34 (2, 8, 30 s) holds. (13) The API check (R-PU39, Q523 to Q530). It never stops and never changes the exit code. Steps: (a) the group read: `GET /v1/releases?group=<URL form of the asset URL>` with no `series`, `newest`, no token (Q527); (b) the previous release: the row with the largest version below the new version, `yanked` false and `withdrawn` null (Q529; the order of `Semver`); none: the first-release note; (c) the compiler (Q523); (d) `roc bump --old <url of the row> --expect <version> <file>` as one `Fx.probes!` spec in the directory of the project file with the limit `probe.timeout` (Q524, Q526); (e) the reading (Q525). Reading: exit 0 prints nothing; exit 1 with the headline `insufficient version bump`, `must be at least`, and the stdout lines `This is a <LEVEL> change.` and `<old> -> <next>` is the warning; every other result is a note. The texts are proposals (R-OUT2): warning `warning: <version> bumps less than the API change of <old> needs: roc bump wants at least <next> (a <LEVEL> change). The publish goes on.`; first release `note: no earlier release of <form> before <version>: roc bump did not run`; failed read `note: the releases of <form> could not be read (<cause>): roc bump did not run`; no check `note: no API check: <reason>` where `<reason>` is `no project file`, `the project file is not a package`, `no compiler`, `the compiler <id> is not installed (pass --probe-downloads to install it)` (the same words for a pin, `ROC_TOOLCHAIN`, `default-roc` and `.roc-version`), `no installed compiler is in the range <range> (pass --probe-downloads to install it)`, or the first line of the message of a failed step before the run (the project read, a bad pin, a bad `ROC_TOOLCHAIN`, a failed download) with its exit code not used; `publish` never uses the texts of the required-download consent (Q542); `<range>` is the text of `[toolchain] roc` as written, and with no flag no request is sent (Q544); a download that `--probe-downloads` or `--yes` starts follows R-SO15: it sets `default-roc` when none is set, as the download of each command, and prints the line of every download (Q544); failed compare `note: roc bump did not compare <old> and <version>: <cause>. The publish goes on.` where `<cause>` is the name in the last line `── ✗ <name> ──` of stderr, or `exit code <n>` for an exit code that is not 0 or 1 (stderr is then not read); with exit 1 and no such line the text is `note: roc bump did not compare <old> and <version>. The publish goes on.` (Q532); signal `note: roc bump ended with signal <n>: no API check. The publish goes on.` (Q531; a kill at the limit is `TimedOut`, a kind of its own, and has the timeout text); timeout `note: roc bump did not end in <n> s: no API check. The publish goes on.`; no start `note: roc bump could not start (<text>): no API check.`. The reading is of the English text of the nightlies 2026-10-09 to 2026-10-31 (`research/roc-bump`): a text that Talon cannot read gives a note and never a warning. The notes and the warning are on stderr, in the order of the steps; `--json` has no new member. The token is never in a command line or a log (Design Q224). |

### `tln run`

`tln run` is P1 (Design 7, R-PH3). It runs a named list of commands from `[scripts]` of `talon.toml`. It has no shell, and only the user starts it: no other command and no package runs a script (R-HK1). Source: `research/talon-scripts/` 3, 4, 11.

```toml
[scripts]
build = [
  "roc build --target=wasm32 --no-cache --output=app.wasm main.roc",
  "roc-cfw sync",
]
check = ["@build-wasm", "roc-cfw sync --check"]
build-wasm = "roc build --target=wasm32 --no-cache --output=app.wasm main.roc"
dev = ["@build", "wrangler dev --local"]
deploy = ["@check", "wrangler deploy"]
release-notes = "scripts/notes.roc --since v0.3.0"     # a .roc script (R-RUN6)
all = [
  { in = "workers/ledger", run = "@build" },             # another directory (R-RUN8)
  { in = "workers/web", run = "@build" },
]
app = { run = "roc build main.roc", ok-exit = [2] }      # accept exit 2, warnings only (R-RUN18)
```

| # | Rule |
| --- | --- |
| R-RUN1 | `[scripts]` is a table of `talon.toml`. A key is a script name: `[a-z0-9][a-z0-9:_-]*`, at most 64 characters. A value is a step, or an array of steps. A step is a string (a command line, or `@<name>`), or an inline table with the key `run = "<step string>"` (required) and the optional keys `in = "<dir>"` (R-RUN8) and `ok-exit = [<code>, ...]` (R-RUN18). Another form gives exit code 19 (`input`, section 3). |
| R-RUN2 | Talon splits a command line into words. A space or a tab separates two words. `"..."` and `'...'` quote a word, with the escapes `\"` and `\\` in `"..."` only. Talon does no expansion: no `$VAR`, no `~`, no glob, no command substitution. An unquoted word that is `\|`, `&&`, `\|\|`, `;`, `>`, `>>`, `<`, `&`, or a word that starts with `$(` or a backquote, gives exit code 19. The message names the step and says: "a step is one command; use 2 steps, or a .roc script". Reason: the same text runs on Linux, macOS and Windows (`research/talon-scripts/` 11, A3). |
| R-RUN3 | The first word is the program. Talon finds it in this order: (1) the words `roc` and `tln` run the `tln` binary that runs `tln run` (proxy mode for `roc`, 6.2, R-PX1), so the step gets the compiler that Talon selects (Resolution 13), also when `tln setup` did not run; (2) a key of `[tools]` (6.4, R-PT1) runs the binary of the locked release of that key (R-PT9). The table is the `[tools]` of the workspace root (R-PD3) of the `talon.toml` that holds the script. When that file is the `talon.toml` of a standalone project (R-PD5, R-PD6), also inside a workspace directory, it is its own root and the table is its own (R-PT2). An `in` step (R-RUN8) uses the same table; (3) else `PATH` of the environment of `tln run`, as `Cmd` does. Talon adds no directory to `PATH`, so a child of a step does not see the project tools (R-PT10). |
| R-RUN4 | A step `@<name>` runs the script `<name>` of the same `talon.toml`, with all its steps. A name that the file does not have gives exit code 19. A cycle (`a` runs `b`, `b` runs `a`) gives exit code 19 before the first step runs. |
| R-RUN5 | `tln run <name>` runs the steps in order. Each step runs as a child with inherited stdin, stdout and stderr (Design 6.2, R-HF6: a child, not `execve`, because more steps can follow). The next step starts only when the step before it passes: it exits with 0, or with a code of its `ok-exit` (R-RUN18). Talon does not read the output of a step to decide. |
| R-RUN6 | A first word that ends with `.roc` is a Roc script: Talon runs `roc <file> -- <other words>` through the proxy (R-RUN3). The file is relative to the working directory of the step (R-RUN8). Its header names its own platform, as each Roc app does. Talon has no script platform. |
| R-RUN7 | Exit code: the exit code of the first step that fails (a step that does not pass, R-RUN5), else 0 (R-E1). A step that a signal stops gives 128 + the signal number. When Talon itself fails before or between steps (a bad table, a missing program, a cycle), it uses its own codes with the line `tln: error[<kind>]: ...` (R-E4). A program that is not in `PATH` gives exit code 18 (`environment`), and the message names the program and the step. |
| R-RUN8 | The working directory of each step is the directory of the `talon.toml` that holds the script. A step `{ in = "<dir>", run = ... }` runs in `<dir>`, relative to that directory. `<dir>` must be inside the repository (the stop directory of R-PD2); else exit code 19. An `@<name>` step in an `in` table runs the script of the `talon.toml` in `<dir>`; that file must exist and have the name, else exit code 19. The `in` steps of a script run in the order of the script: `[run] after` (R-EA3) does not change it. |
| R-RUN9 | Environment: the environment of `tln run`, plus `TALON_SCRIPT` (the name of the script that the user named) and `TALON_SCRIPT_DIR` (the absolute working directory of the step). Talon reads no `.env` file and sets no other variable. |
| R-RUN10 | `tln run <name> -- <args>` adds `<args>` as words to the end of the last step. When the last step is `@<name>`, the rule applies to that script. With `--each` (R-RUN13), the args go to the last step of the script in each node. With no `--`, a word after the name gives exit code 2. |
| R-RUN11 | `tln run` with no name prints each script of the `talon.toml` that R-RUN12 finds, with its steps. It also prints a note for each `[tools]` key that is also a program on `PATH`: inside `tln run` the key wins (R-RUN3). With `--json`, `data` is `{ file, scripts: [{ name, steps: [...] }] }`, where a step with `in` or `ok-exit` is `{ run, in, ok_exit }` and the other steps are strings (a proposal, R-OUT2, as the text of the note). `tln run <name> --json` gives exit code 2, as `tln x` (R-FL1): the steps write to stdout. |
| R-RUN12 | Which `talon.toml`: Talon walks up from the current directory as in R-PD2, and stops at the workspace root (R-PD3) when there is one. The walk also stops at the `talon.toml` of a standalone project (R-PD5, R-PD6, Design 4.4 R-WS5): the scripts of a `talon.toml` above it have no effect there. The first `talon.toml` on the walk that has the name in `[scripts]` holds the script. With none, exit code 2, and Talon records no project file (R-PD9: no script, so no run). The message lists the files that the walk checked. `--file` is not a flag of `run` (R-FL6, R-PD16): a script is not for one project file. |
| R-RUN13 | `tln run --each <name>` runs the script in each directory of the workspace whose `talon.toml` has the name, except the root file, in the dependency order of R-EA1 to R-EA8. With no workspace, exit code 2. A root script with `in` steps (R-RUN8) is the other way to give an order. |
| R-RUN14 | `[scripts]` is allowed in the root `talon.toml` and in each other `talon.toml` of a workspace (Design 4.4, R-WS5). Talon never reads `[scripts]` of a `talon.toml` in a package archive (Design 4.3, R-I1). |
| R-RUN15 | No other command runs a script. `install`, `add`, `update`, `upgrade`, `remove`, `init`, `tool install`, `x`, the proxy and the probes never read `[scripts]` (R-HK1). |
| R-RUN16 | `tln run` uses no resolve flag (R-FL7), and does not resolve, fetch or write a project file. A step can be `tln install --frozen` when a script needs it. One exception: a project tool with no binary is fetched and built from its locked `url` (6.4, R-PT9). That is no resolve. |
| R-RUN17 | Names of Talon commands are not script names: `tln build` is not `tln run build`. Reason: a new Talon command can never change what an old script name does (`research/talon-scripts/` 11, A7). |
| R-RUN18 | `ok-exit` in a step table (R-RUN1) is an array of 1 or more integers from 0 to 255. Each code in it is a pass for that step (R-RUN5); 0 is always a pass. A step stopped by a signal (R-RUN7) or with a code above 255 (a Windows exception code) is a failure, also when 128 + the signal number is in the array. An empty array, another value, or `ok-exit` with `run = "@<name>"` gives exit code 19: the code of a script is the code of one of its steps, so `ok-exit` goes on that step. When a step passes with a code that is not 0, Talon prints one line on stderr (a proposal, R-OUT2): `tln: note: step "<step>" exited with <code>; this is accepted as success by the ok-exit of the step`. With `--each` and `--keep-going` (R-EA7) the step is a pass. Reason: roc exits with 2 when `check`, `build`, `test` or `run` has warnings and no errors, and a warning in a platform or a package is not in the code of the user. Talon does not change the code of roc by default (R-E1, R-PX3), and a step has no shell for `\|\| true` (R-RUN2). Same as the `-` prefix of `make` and `just`, but limited to the codes that the user names. Decision: `docs/slices/DESIGN-GAPS-2026-10-27.md`, part E. |
| R-RUN19 | When a step whose first word is `roc` and whose next word, after an optional `+<id>` selector (R-SC11), is `check`, `build` or `test` fails with exit code 2, and the step has no `ok-exit`, Talon prints one line on stderr after the output of roc (a proposal, R-OUT2): `tln: note: roc exits with 2 when it finds warnings and no errors; to accept them in this step, use { run = "...", ok-exit = [2] } (R-RUN18)`. The exit code does not change (R-RUN7). The line is not an `error[...]` line, so R-E4 stays true. Other steps get no note: the code 2 of `roc run`, of `roc <file>.roc` and of a `.roc` script (R-RUN6) can be the code of the app. |

```text
tln run build -- --verbose
  |
  v
find the talon.toml (R-RUN12) ---- none ----> exit 2
  |
  v
parse [scripts], expand @names, check cycles and words (R-RUN1, R-RUN2, R-RUN4) ---- bad ----> exit 19
  |
  v
for each step, in order (R-RUN5):
   cwd = dir of the file, or `in` (R-RUN8)
   program = roc|tln -> this tln; [tools] key -> locked tool; *.roc -> roc <file> --; else PATH (R-RUN3, R-RUN6) ---- not found ----> exit 18
   run as a child, inherited stdio
   exit != 0 and not in ok-exit ----> stop, exit with that code (R-RUN7, R-RUN18, R-RUN19)
  |
  v
exit 0
```

What `tln run` does not have. These are explanations, not rules:

| Feature of other runners | In `tln run` | Reason |
| --- | --- | --- |
| A shell (`sh -c`, `cmd /c`) | No (R-RUN2). A user who wants a shell writes `sh -c "..."` as a step, which shows that the step is not portable | Portable text, no quoting bugs, no injection through `-- <args>` |
| `node_modules/.bin` on `PATH` | No (R-RUN3) | No shadowing of a system program by a dependency |
| Implicit `pre<name>` and `post<name>` | No (R-HK1) | Explicit steps (`@name`) say the same with no hidden order |
| File dependencies, caching, parallel tasks (make, just, turbo) | No | Design N2: Talon is not a build system. `make` and `just` stay usable as a step |
| `tln <script>` with no `run` | No (R-RUN17) | A name collision with a future command |
| `.env` loading | No (R-RUN9) | Secrets in files that tools read by themselves |
| `tln run --dry-run` | No. `tln run` with no name prints the scripts, and `tln run --each` with no name prints the order (R-RUN11, R-EA8) | |

Order of `tln run --each`. The nodes are directories, not files: a script is in a `talon.toml`, and `--each` runs one script in each directory.

```toml
# workers/web/talon.toml
[run]
after = ["../ledger"]      # web reads ledger.wasm in its sync, so ledger runs first

[scripts]
build = ["roc build --target=wasm32 --no-cache --output=web.wasm main.roc", "roc-cfw sync"]
```

| # | Rule |
| --- | --- |
| R-EA1 | A node is a directory with a `talon.toml` of the workspace (Design 4.4, R-WS5), except the root directory. A directory with a standalone `talon.toml` is not a node. Its member files are the member files (R-PD3) in that directory or below it, up to the next directory with a `talon.toml`. |
| R-EA2 | Edge kind 1, from the headers: node A comes after node B when a member file of A has a path entry (Design 4.2, R-H7) that names a member file of B, or a file in the directory of B. Talon reads only the project headers, as for R-H7: no import, no build. |
| R-EA3 | Edge kind 2, declared: `after` in the `[run]` table of a `talon.toml` is an array of directories, relative to that file. Node A comes after each of them. Use it for an order that is not a Roc dependency, for example a Worker whose `sync` reads the wasm of another Worker. Each entry must be a node of R-EA1; else exit code 19, and the message names the file and the entry. `[run]` is allowed in each `talon.toml` of the workspace except the root file (Design 4.4, R-WS5). `after` orders the nodes of `--each` only: it has no effect on the `in` steps of a script (R-RUN8). |
| R-EA4 | The edges apply to all scripts. When a node in the middle of a path has no script of that name, the order of the other nodes stays: if A is after B and B is after C, A runs after C also when B has no such script. |
| R-EA5 | A cycle stops the command with exit code 19 (`input`) before the first step runs. The message prints each cycle as a list of directories with the kind of each edge, for example `workers/web -after-> workers/ledger -path-> workers/web`. |
| R-EA6 | Ties: of the nodes that are ready, Talon runs the one with the smallest path (byte order of the path relative to the root). So the order is a function of the files only (Design G3). |
| R-EA7 | One node at a time: no parallel runs. Talon prints one line for each node before its steps. Without `--keep-going`, the first failure stops the command, and Talon exits with that code (R-RUN7). With `--keep-going`, Talon skips each node that comes after a failed node (direct or not), prints `skipped <dir> (after <failed dir>)`, runs all other nodes, and exits with the code of the first failure. |
| R-EA8 | `tln run --each` with no name prints the order and the edges (with `--json`: `data` is `{ order: [dir], edges: [{ from, to, kind }] }`, a proposal, R-OUT2), and runs nothing. |

Limits. These keep `--each` a list in order, not a build system:

| Not in `--each` | Reason |
| --- | --- |
| Parallel runs | Output of two nodes would mix, `roc` and other tools use shared caches, and Windows process groups differ. A later `--jobs` needs output rules first |
| File-change detection, skip of an up-to-date node | Needs inputs and outputs of each step: a build system. Each run runs each step |
| A cache of results | Same reason. `roc` has its own build cache |
| Edges from `import` lines, from service bindings of a platform, or from file names in steps | Talon does not read them. An order that the headers do not give is one `after` line |
| An order between scripts of one node, or other script names in the graph | The steps of a script are already in order (R-RUN5, R-RUN4) |

No hooks. Talon runs no script by itself, and never runs code of a dependency:

| Hook kind | In npm, Bun, pnpm, Cargo | Talon | Reason |
| --- | --- | --- | --- |
| Install scripts of a dependency (`preinstall`, `install`, `postinstall`) | npm runs them by default. Bun and pnpm (v10) run them only for packages on an allow list. Cargo `build.rs` runs at build | Never. A package has no way to declare code for Talon to run | Supply-chain attacks use them first. Talon runs no package output (Design 8, R-SE4). A Roc package needs no build step: `roc` compiles it as part of the app |
| Install scripts of the project (`postinstall` in the root) | npm runs them on `npm install` | No | `tln install --frozen` in CI must be a pure fetch. The user adds a script and calls it |
| `pre<name>` and `post<name>` of the project | npm runs them around `npm run <name>` | No | Hidden order. An explicit `@name` step does the same (R-RUN4) |
| A hook on `roc build` (the proxy) | None | No | The proxy passes each command with no change (R-PX3) and has a cost target of 5 ms (R-PX2) |
| A hook after `tln add` or `tln update` | None | No. The summary already prints a notice when the platform changes (Design 8, R-SE7). The text of that notice can name `tln run` when the project has `[scripts]` (a proposal, R-OUT2) | A command that changes the header must not run project code by itself |
| Git hooks | husky (npm `prepare`) | Out of scope | Not a package manager job |

R-HK1: Talon runs a command of `[scripts]` only in `tln run`, only when the user names the script, and only from the `talon.toml` files of the project or workspace of the current directory (R-RUN12, R-RUN13). No other command, no package, and no file in the cache can make Talon run a program, except the programs of the design: `roc`, the tools that the user installs or names (6.4), the project tools of `[tools]` when a step or `tln x` names them (R-PT9, R-PT11), and the child programs of Design 6.2 (`curl`, `tar`, and so on). A build of a project tool (`tln install`, R-PT6) does not run the tool. Trust: Design 8, R-SE17.

### `tln path`

`tln path <alias>` is P1 (Design 7, R-PH3). It prints the directory of a header entry, so that a tool of a platform (for example the helper of `cloudflare-workers`) can read files of the platform bundle without the cache rule of Design 2.2.

| # | Rule |
| --- | --- |
| R-PTH1 | `tln path <alias>` prints the absolute directory of the header entry `<alias>` of the project file (R-PD4, `--file`): `packages/<hash>/` under the packages root (Design 2.2, R-CR1) for a release URL, and the directory of the file for a path entry (Design 4.2, R-H7). One line on stdout. With `--json`, `data` is `{ alias, kind: "url" \| "path", dir }` (a proposal, R-OUT2). In a workspace the command acts on one member, as `tln add` does (Design 4.4, R-WS12): with no current member it stops with exit code 2 and lists the members, and `--file <member file>` names one. |
| R-PTH2 | When `packages/<hash>/` is missing, Talon fetches the entry first, as `tln install --frozen` fetches (7.1, R-FE2, R-FE3). It resolves nothing and writes no project file. `--offline` and a missing directory give exit code 15. |
| R-PTH3 | An alias that is not in the header gives exit code 2. A foreign URL (Design 4.2, R-H4) gives exit code 2: roc keeps it under another cache rule. |
| R-PTH4 | The command uses a project (R-PD14), so it records the project file (R-PD9). So GC keeps the directory while the project is in use (6.3, R-GC4). |
| R-PTH5 | Talon reads and runs no file in the directory. A caller must not write in it: roc and Talon treat `packages/<hash>/` as fixed by the hash. |

## 2. References in the CLI

R-SL1: One grammar names packages, platforms, tools and compiler releases:

```text
ref      = name [ "@" selector ] | "@" selector | nightly-tag
name     = alias | owner/repo | host/path | short
selector = version | range | series | "latest" | nightly-tag | git-ref | ("+" | "-") count
```

R-SL2: The two short forms are valid only in the `tln roc` scope. There the default name is `roc-lang/roc`:

| Short form | Means |
| --- | --- |
| `@sel` | `roc-lang/roc@sel` |
| `nightly-2026-10-09-258ab27` | A nightly tag with no `@`. `roc-lang/roc@nightly-2026-10-09-258ab27` is the same ref. |

| # | Selector | Example | Meaning |
| --- | --- | --- | --- |
| R-SL3 | Release version | `owner/app@1.4.0` | That release |
| R-SL4 | Range or series | `roc-lang/http@^2`, `roc-lang/http@2`, `roc-lang/basic-cli@0.25` | The newest match. A series (Design 4.1) is the major, or `0.minor` below 1.0. For an installed entity, it selects among the installed ones. |
| R-SL5 | Latest | `owner/app@latest` | The newest release that is not yanked, found online. In `tln tool install` and `tln x`, it turns off the reuse of an older build (6.4, R-B2). In `tln add`, it is the same as no selector. In `tln update X@latest`, it is the newest release, also in a new series (Resolution 10). |
| R-SL6 | Nightly tag | `@nightly-2026-10-09-258ab27` | That nightly (compiler only) A tag of a user channel is not a ref; use `<name>@<selector>` (R-CH8, Design Q612). |
| R-SL7 | Relative step | `@-1`, `@+2` | Compiler only. The compiler release N steps older (`-`) or newer (`+`) than the compiler that Resolution 13 selects in the current directory (with none selected, the id that R-SO14 and R-SO23 pick, with no download and no default change; with a range of `talon.toml` and no installed compiler in it, the newest release in the range, R-SO13, as an id with no download), in the domain of the `nightly` switch (Resolution 1, R-NS3). Talon uses the online list of releases. With `--offline`, or with no network, it uses the installed releases and prints a note. Talon stores the full id. Use: `tln roc use @-1` when the newest nightly breaks a project. The step is inside the user channel when the compiler is a user-channel build (R-CH8, Design Q612). |
| R-SL8 | Git ref | `owner/app@dd03c09e`, `--git owner/app@main` | A source build. A branch or tag is fixed to a commit at install time. |

Talon reads a selector with these rules, in order:

| Id | # | Selector | Result |
| --- | --- | --- | --- |
| R-SL9 | 1 | Matches a release, a range, a nightly, a relative step, or the word `latest` | Used. No marker is needed. A branch named `latest` needs `--git` (rule 3). |
| R-SL10 | 2 | Looks like a commit sha (hex only, at least 7 characters), and no release matches | Taken as a git ref, with no `--git`. |
| R-SL11 | 3 | A branch or tag name | Taken as a git ref only with `--git`. |
| R-SL12 | 4 | None of the above, and no `--git` | Error. Talon lists the close release versions and says `use --git for a branch or tag`. In the `tln roc` scope there is no list and no request: the error is `bad selector 'deadbe' in '@deadbe': use --git for a branch or tag`, exit 2. Close versions are for semver packages and tools (Design Q624). |

R-SL13: So a typo such as `owner/app@mian` is an error. It never starts a source build. `--git` skips rules 1 and 2 and takes the selector as a git ref.

R-SL14: No selector means different things in different scopes. In `tln add` and `tln update`, it means the release in range that `strategy` selects (Resolution 8): the newest with `highest` (the default), the lowest that resolves with `lowest`. For a new entry of `tln add`, the range is the newest series (Design 4.1) that has a candidate, so `lowest` gives the lowest release of that series that resolves. `tln upgrade` ignores package ranges (Resolution 10). In `tln tool install` and `tln x`, it means "this app, at any version": Talon first uses a build that is already on this machine, and builds the newest release only if there is none (6.4, R-B1 and R-B2).

R-SL15: The separator is `@`, not `#` as in npm, because the shell reads `#` at the start of a word as a comment. Some shells also read `^` (zsh with `EXTENDED_GLOB`) and `~` as special. Quote a ref that has them: `'roc-lang/http@^2'`. The shell-safe forms `@2`, `@2.x` and `@2.1.x` need no quotes. `@2.x` means the same as `@^2`, and `@2.1.x` means 2.1.0 up to, but not including, 2.2.0. Below 1.0, the series has two parts (Design 4.1): `@0.25` and `@0.25.x` mean the same as `@^0.25`, that is 0.25.0 up to, but not including, 0.26.0. `@0.x` spans many series, so it is a range over many groups, like `*`. A version with fewer than 3 parts is a caret range, as in Cargo: `@1.2` means `^1.2` (1.2.0 up to, but not including, 2.0.0), `@2` means `^2`, and `@0.25` means `^0.25`. A version with 3 parts is an exact version.

Each command works in one scope, so names of different kinds never collide:

| # | Command | Scope |
| --- | --- | --- |
| R-SC1 | `tln update`, `upgrade`, `remove`, `why`, `patch`, `probe` | Project. `tln why`: the packages of the closure. The other commands: the header entries of the members (Design 4.4, R-WS8). A transitive package is not a name there. In `tln update X@sel`, Talon finds X in the project and the releases that match `sel` in the registry. `tln probe` with no name probes the project file itself, and a path to a bundle file probes that bundle (Resolution 4, R-PB1). `tln list` takes no name (R-CM9). |
| R-SC2 | `tln install` with names (and `add`) | First the project: a header alias (form 1) names that entry ("An entry that is in the header" below). Else the registry index, and with no registry (`TALON_REGISTRY=direct`), GitHub. |
| R-SC3 | `tln tool ...` | `tools.json` (6.4). `tln tool install` with a full name: the registry index (R-AP1, R-AD35). The kind of a candidate comes from the archive header (R-T10), and the command sends no closure query (Design Q547). |
| R-SC4 | `tln x` | Installed tools and `x` cache entries (6.4). With a full name: the registry index (R-AP1, R-AD35). The kind comes from the archive header, and the command sends no closure query (Design Q547). |
| R-SC5 | `tln roc ...`, `roc +<id>` | Installed compiler releases (6.6) |

In a scope, Talon tries these forms in order and uses the first match:

| Id | # | Form | Example | Rule |
| --- | --- | --- | --- | --- |
| R-SC6 | 1 | Header alias | `pf` | Exact. An alias is unique in a header. A path entry and a foreign URL (Design 4.2, R-H4) have no full name: the alias is their only name. A path entry or foreign URL of a package header has no name; `tln why` of the package that needs it shows it. |
| R-SC7 | 2 | Full name | `roc-lang/basic-webserver` | Exact. Non-GitHub hosts use `host/path` (Design 4.1). A prefixed package is `owner/repo/<shown>`, and on a host that is not GitHub it is the group form with `{v}` filled in, the prefix included (Design R-ID3, Q664). |
| R-SC8 | 3 | Short name | `basic-webserver`, `parser` | The repo name, or the repo name minus a leading `roc-` (the alias rule below, without `-` to `_`). So `parser` and `roc-parser` both match `lukewilliamboswell/roc-parser`. A prefixed package is named only by `owner/repo/<shown>` (Design R-ID3, Q664). The shown part is not a short name: `roc-signals` matches only the bare (main) package of that repository. `tln tool install` and `tln x` also accept `owner/repo/<shown>` (Design Q664, Q279b-5). It must match one entity only. |
| R-SC9 | 4 | Unique id prefix | `git-dd03`, `nightly-2026-10-09` | Compiler releases only, as a git short sha. Interactive use only (see the prefix rules below). |

Prefix rules. A prefix that is unique today can become ambiguous after a later install. So Talon stores only full ids:

| # | Place | Prefix allowed? | Behavior |
| --- | --- | --- | --- |
| R-SC10 | `tln roc ...` arguments | Yes | Talon expands it to the full id. An ambiguous prefix is an error that lists the full ids. The exact word `nightly` is `nightly@latest`, not a prefix (R-CH8, Design Q616). |
| R-SC11 | `roc +<id>` typed by hand | Yes | Same expansion and same error. A script must use the full id. |
| R-SC12 | `ROC_TOOLCHAIN`, `roc:` pin, `.roc-version`, `talon.toml` | No | The full id only. A prefix is an error. |
| R-SC13 | `tln roc default` | Stores the full id | Talon expands the prefix first, then stores the full id. |

R-SC14: On a tie, Talon stops with exit code 2 (R-EC2). It lists each match by its name in the scope (R-SC15), with a note: `platform (<alias>)`, `direct (<alias>)`, or `via <alias>` (the header alias of the entry that needs the package). Each name in the list names one package, so the user types one of them, or the alias of a direct match. The same list reports an alias that names 2 groups in a workspace (Design 4.4, R-WS8). In a command that moves an entry (R-SC16), when no match has the series of the selector, the last line asks for the alias of the entry to move. The texts are a proposal (R-OUT2).

```text
"basic-webserver" matches 2 packages:
  roc-lang/basic-webserver      platform (pf)
  someone/basic-webserver       via web_utils
tln: error[usage]: "basic-webserver" matches 2 packages. Use a name from the list.
```

The output of `tln update roc-lang/http@3`:

```text
"roc-lang/http" matches 2 packages:
  roc-lang/http@1      direct (http1)
  roc-lang/http@2      direct (http2)
tln: error[usage]: "roc-lang/http" matches 2 packages. Use the alias of the entry to move: tln update http1@3
```

R-SC15: The group includes the series (Design 2, 4.1), so one closure can hold `roc-lang/http` 1.x and 2.x. The name of a package in a scope (R-SC1 to R-SC5) is its full name (R-SC7). When the scope has 2 or more series of one full name, the name of each of them adds its series in the ref form (R-SL1): `roc-lang/http@1`, `roc-lang/http@2`, `roc-lang/basic-cli@0.25`. This is the Go rule of the major in the module path (`/v2`). Talon prints this name wherever it tells the user what to type: the tie list (R-SC14), and the fix texts (R-AU8). The `--json` field `name` stays the full name, next to `version`.

R-SC16: A selector after a name (`X@sel`) narrows the matches of each form (R-SC6 to R-SC8), as a cargo package id spec does. A command that does not move an entry (`why`, `remove`, `patch`, `probe`) keeps the matches whose version is in `sel` (R-SL4: `@2` is `^2`). No match left is `'<x>' is not in the project`. An unmanaged entry (a path entry or a foreign URL, Design 4.2, R-H4) has no version, so it never matches a name with a selector. A command that moves an entry (`update X@sel`, and `add X@sel` of a header entry, R-AD22) reads `sel` as the target (Resolution 9, R-SP5). With one match it uses that match, also for a new series. With 2 or more matches, it keeps the matches in the series of `sel`. A selector with no single series (`latest`, `0.x`, `*`) keeps all matches. So `text@1`, `acme/text@1` and `acme/text@^1.2` all name series 1, and `tln update http1@3` moves one of 2 entries to series 3. When the one match is an unmanaged entry, Design 4.2, R-H9 applies (exit code 2).

### Lookup in `tln add`

R-AD1: `tln install X`, `tln i X` and `tln add X` are one command (section 1). The design files call it `tln add`. Talon tries form 1 first: when X is a header alias, it names that entry, and the table "An entry that is in the header" below applies. Else X names a package that is not yet in the header, and these rules apply:

| # | Case | Talon does |
| --- | --- | --- |
| R-AD2 | Full name (form 2) | Uses it. No search. |
| R-AD3 | Short name, registry on, one indexed package matches | Uses it. Prints the full name it chose, for example `matched "parser": lukewilliamboswell/roc-parser`. |
| R-AD4 | Short name, registry on, more than one match | Stops. Lists the full names, as in the tie example above. |
| R-AD5 | Short name, no match | Stops. Prints the error. Does not search GitHub. |
| R-AD6 | Short name, registry off | Stops. GitHub has no index of short names. Asks for the full name. |

R-AD7: `tln tool install` and `tln x` do not search the registry for a short name. A short name must match an installed tool or an `x` cache entry. For a new app, the user types the full name. Reason: `tln x` runs the app at once, with no prompt (R-X4). A short-name match in the registry could run a different app with a similar name (typosquat). With no local match, Talon stops with exit code 2 and lists the registry matches as full names.

R-AD34: With a registry, the match set of a short name in R-AD3 to R-AD5, R-AD7 and Design 4.3 R-I8 is the `matches` list of `GET /v1/packages?short=<name>` (Registry 4.3, R-SN1 to R-SN4). One request holds all short names of one command. When 1 or more short names of one command have no match or more than one, Talon stops once with exit code 2 and lists each of them with its matches, as Design 4.3, R-I8 says for `tln install` (Design Q223). A selector stays with the name: `parser@^2` is `lukewilliamboswell/roc-parser@^2`. The suggestions of `?q=` (R-AD5, Registry R-SN5) are read only for a name with no match. A failed `?q=` read gives no suggestion, and the stop stays exit code 2. Talon never selects a package from the ranked results of `?q=` (R-SN5). With `--snapshot log:N`, Talon hides each match above N (R-SN4).

R-AD35: With a registry, a full name `owner/repo` that `GET /v1/packages/{owner}/{repo}/releases` (Registry 4, R-AP1) answers with 404 is a repository that the registry did not index yet. Talon runs the privacy guard of section 1 (R-RG4) before it sends that first request. `tln add` (R-AD2), `tln tool install` and `tln x` (R-SC3, R-SC4) then ask the registry to index its releases, and ask again with the largest `Talon-Bookmark` of the ingest answers (Registry 4, R-AP41 row 5):

| Step | Name | Talon does |
| --- | --- | --- |
| 1 | Read GitHub | The release list of R-DI2, with the token rules of section 1 (R-RG3). The guard (R-RG4) already read `GET /repos/{owner}/{repo}`. Talon selects the candidates with R-DI3 to R-DI5, and with the selector of the command (section 2) when it has one. The selector forms (Design Q397): a version, a range, a series and `latest` (R-SL3 to R-SL5) keep the candidates that they match. A nightly tag and a relative step (R-SL6, R-SL7) are for a compiler only, so on a package or app name the command stops with exit code 2 before any request. A git ref (`--git`, R-SL8, R-SL11) and a text that looks like a commit sha and does not read as a version, a range or a series (R-SL10) are a source build: Talon does not run this path, and sends no ingest. A sha of digits only reads as a series first (R-SL9 rule 1). |
| 2 | Stop cases | A 404 or a private repository: the guard stopped the command before this step (R-RG6, exit code 2, private packages are not supported, Design N4). No release is a candidate: exit code 2, as R-T10 (6.4). |
| 3 | Ingest | For each candidate, newest first by `published_at`, `POST /v1/releases` with no token and the body `{url}` (Registry 4, R-AP9). Up to 4 requests run at the same time (first guess). A 200 or 201 answer indexed the release. A 409 or 422 answer: Talon skips that release and prints a warning that names it and the error `type`. A 429 answer: Talon stops with exit code 15, as R-AP25. A 5xx, a 3xx, a 202 or no answer: Talon skips that release and prints a warning that names it and the status or `no answer`. Another 4xx: Talon skips it with no warning. This is the rule of Registry R-AP28 case 2 (Design Q421, Q398). The releases that the registry indexed stay indexed. |
| 4 | Ask again | Only when at least one ingest answered 200 or 201, as Registry R-AP65 (Design Q423, Q399). Else Talon asks nothing more: when each ingest was skipped for a 409 or 422, the command stops with exit code 2 and the text of no candidate; when one or more got a 5xx, a 3xx, a 202, no answer or another 4xx, it stops with exit code 15 and says that the registry did not index the name now and to run the command again. Then: `GET /v1/packages/{owner}/{repo}/releases` again, with no local copy and with `Cache-Control: no-cache` (Registry 4, R-AP43). Then the command goes on as for a repository that the registry knows. When the answer is still 404 (each ingest answered 202, a queue of Q30), Talon stops with exit code 15, and the message says that the registry indexes the repository and to run the command again. |
| 5 | The closure query of `tln add` and `tln install <names>` (Design Q545, Q555) | The group is the `group` of the newest release (largest `published_at`, then `log_index`) that the selector keeps in the R-AP1 answer and that is not yanked and not withdrawn. The query has one item `{group}`: with `range` set to the range of the new entry (R-AD26: `=1.2.3` for a version, the typed range for a range, `^1` or `^0.25` for a series), with no `range` and no `series` for no selector or `latest`. The candidates, the kinds, the deps and the facts of the new name come from the closure answer (Registry R-AP17), not from R-AP1 and the archive. `tln tool install` and `tln x` send no closure query (R-SC3, R-SC4). |

R-AD36: With `--snapshot log:N`, Talon sends no ingest: a new release has a log index greater than N, so the snapshot hides it (R-AP19). The command stops with exit code 2, and the message says that the name has no release in the log at size N. Talon stops at the 404, with no read of the GitHub release list: the message needs no GitHub data (Design Q396).

R-AD37: With `--offline`, Talon sends no request, and R-DI12 applies (7.3).

Reason for the ingest: one command uses one index (R-DI14), so `--snapshot log:N` (Resolution 11, R-DT3), the matrix and the compat bot (Registry 6, R-MX7) cover the new releases. The next user of the name gets the index with no GitHub calls. Go modules have the same model: the module proxy fetches a module that it does not have on the first request.

### Aliases in `tln add`

R-AD8: The default alias comes from the release name. Talon may shorten the name only to its complete unqualified name: the repo name, without the owner. The only exception: Talon drops a leading `roc-`. For a prefixed package (Design Q658) the alias is `<shown>` (Design R-ID3) with `-` changed to `_` (`engine`, `blueprint_core`), by the same rules (Q664, Q279-7). Talon does not drop other prefixes or suffixes, does not abbreviate and does not guess.

| # | Full name | Default alias | Why |
| --- | --- | --- | --- |
| R-AD9 | `roc-lang/basic-cli` | `basic_cli` | Repo name. `-` becomes `_`. |
| R-AD10 | `roc-lang/unicode` | `unicode` | Repo name |
| R-AD11 | `lukewilliamboswell/roc-parser` | `parser` | Leading `roc-` dropped |
| R-AD12 | `someone/roc-json` | `json` | Leading `roc-` dropped |
| R-AD13 | The platform entry | `pf` | A convention, not a name shortening. A header has one platform, and `pf` is the Roc habit. |

R-AD14: An alias is a Roc identifier. Roc names use only ASCII letters, digits and `_`. A package name starts with a lowercase letter. Some words are reserved (for example `app`, `package`, `module`, `import`, `if`, `match`, `for`). So `basic_cli` is valid. Talon applies these checks to the default alias, in order:

| # | Step | Rule |
| --- | --- | --- |
| R-AD15 | 1 | Change each `-` and `.` to `_`. |
| R-AD16 | 2 | If the result does not start with a lowercase letter, or has another character that is not a letter, digit or `_`, Talon stops. It asks for `--as <alias>`. |
| R-AD17 | 3 | If the result is a reserved word, Talon stops. It asks for `--as <alias>`. |
| R-AD18 | 4 | If the alias exists in the header for a different group or for an unmanaged entry (Design 4.2, R-H4), Talon stops. It asks for `--as <alias>`. It never adds a suffix. For an unmanaged entry, the message also says that `--as <that alias>` replaces it (R-AD38). |

R-AD19: `--as <alias>` sets the alias and skips the default rule. Talon still checks that the alias is a valid identifier, and that it is free or names an unmanaged entry (R-AD38). If the group is already in the header under another alias, `tln add` adds no entry. It reports that alias (see the group check in Design 4.3).

### An entry that is in the header

R-AD20: `tln add X` adds no entry when X is a header alias (form 1), or names a group that the header already has under the same alias:

| # | Case | Talon does |
| --- | --- | --- |
| R-AD21 | No selector (`tln add json`) | Changes nothing. Prints `json: someone/roc-json 2.1.0 is in the header` and names `tln update json`. Exit code 0. For an unmanaged entry (Design 4.2, R-H4), it prints the value as written and names no command. |
| R-AD22 | A selector (`tln add json@^3`) | The same as `tln update json@^3` (Resolution 9, 10): the entry moves inside the selector, also to a new series. Talon writes `talon.toml` as the table below gives for that selector. For an unmanaged entry, exit code 2, as `tln update` (Design 4.2, R-H9). |

R-AD38: `tln add <name>[@sel] --as <alias>`, where `<alias>` is an unmanaged entry (Design 4.2, R-H4), replaces that whole entry under the same alias with the release that `<name>[@sel]` selects (R-H3). The resolve, the check and the build run as for a new entry. The keyword `platform` of the entry stays, and R-C4 and R-AD32 apply to it. `talon.toml` gets what the table "What `tln add` writes to `talon.toml`" gives. A key that the alias already has stays and is the range of the new entry (R-I3). The output names the old value, as the platform note of R-AD31 does.

### What `tln add` writes to `talon.toml`

R-AD23: The key is the header alias. The header always gets the entry.

| # | Command | Header | `talon.toml` |
| --- | --- | --- | --- |
| R-AD24 | `tln add X` (no selector) | New entry, at the version that `strategy` selects (no selector, above) | Nothing. Talon does not create the file (G2). If the file exists, Talon adds no key: the implied range (Design 4.3) applies. |
| R-AD25 | `tln add X@1.2.3` (exact version) | New entry at 1.2.3 | Anchor `X = "=1.2.3"`. Talon creates the file if it is missing, because the user stated intent. |
| R-AD26 | `tln add X@^1.2`, `tln add X@1` (range or series) | New entry, at the version in range that `strategy` selects | Range `X = "^1.2"`, and `X = "^1"` for `@1`. Talon creates the file if it is missing. |
| R-AD27 | `tln add X@1.2.3 --no-pin` | New entry at 1.2.3 | Nothing, as for `tln add X`. A later `tln update` can raise the version inside the series (Design 4.1), as the implied range allows. |

R-AD28: An exact version is a hard pin by default. This keeps Resolution 1 consistent: `tln add parser@2.0.0` makes an anchor. `--no-pin` gives an exact start version with no hard pin. `tln update X@1.2.3 --no-pin` does the same for an entry that moves (Resolution 10). `--as` names one entry, so `tln add` with `--as` and 2 or more names stops with exit code 2. The command prints a note that the entry is pinned, and how `update`, `upgrade <name>` and `--no-pin` act (the text is in section 3, a proposal, R-OUT2).

### `tln add --platform`

R-AD29: `tln add --platform owner/repo[@sel]` sets the platform. A header has one platform (R-C3). `--platform=owner/repo[@sel]` is the same as `--platform owner/repo[@sel]` (Design Q678): the value is the platform ref. Without `=`, `--platform` takes no value and marks the operand. With `=`, the value is the platform, and each other name of the command is an ordinary entry. An empty value (`--platform=`) stops with exit code 2 and the text of `init`, `flag '--platform' needs a value`. On a command that R-FL12 does not name for `--platform`, `--platform=<ref>` gives the R-FL12 text (the flag is not allowed), not `takes no value` (Design Q687).

| # | Case | Talon does |
| --- | --- | --- |
| R-AD30 | No platform in the header | Adds it with the alias `pf`, or the `--as` alias |
| R-AD31 | A platform is in the header | Replaces it under the same alias, also when the new platform is another repo, and also when the old entry is unmanaged (Design 4.2, R-H4). The platform is free inside the selector. Other variables are held (Resolution 9). A package that names a platform must name the new one (R-C3), so it can need a move (prompt R-NI3). The `talon.toml` key of the old platform gets the new range (table in "What `tln add` writes to `talon.toml`"). |
| R-AD32 | The release is not a platform | Error with exit code 2 (R-C4) |
| R-AD33 | `tln add X` with no `--platform`, and X is a platform | Error with exit code 2 that names `--platform` |

### `tln remove`

| # | Case | Talon does |
| --- | --- | --- |
| R-RV1 | An entry that no app module imports | Removes the header entry, its `talon.toml` key and its `[overrides]` entry. Moves no other entry. Runs the whole-app check and the build (Resolution 4) on the new header, because the removed entry can have raised a shared version (Resolution 6). `--no-check` skips them. When the check finds a new error, Talon writes nothing. A new error in an app file gives exit code 11. A new error that blames a package gives exit code 10 (`no_tuple`), because `tln remove` moves no other entry. The error names the package and `--no-check`. |
| R-RV2 | An entry that an app module imports (the lexical scan of Resolution 4) | Stops with exit code 11 (`app_error`) and lists the `import` lines. `--force` removes it anyway and skips the check, because the app cannot check until the user changes the imports. |
| R-RV3 | The platform entry | Error with exit code 2. An app needs a platform. `tln add --platform` changes it. |
| R-RV4 | An entry with a `[patch]` entry (Resolution 7) | Also removes the `[patch]` entry. Keeps the files in `.talon/patches/<alias>/` and prints their path. |
| R-RV5 | An unmanaged entry: a path entry or a foreign URL (Design 4.2, R-H4) | Removes the whole entry as R-RV1 and R-RV2 give (the import scan and the check apply). Removes a `talon.toml` key and an `[overrides]` key of the alias when there is one. Never edits the file that a path entry names. |

## 3. Exit codes and JSON output

R-E5: Exit codes and the `--json` schema are part of the public interface. A change needs a new `schema` version (see below). A new failure kind gets a new code. Talon never reuses a code.

| # | Code | Kind | Meaning | Source |
| --- | --- | --- | --- | --- |
| R-EC0 | 0 | `ok` | The command did its work | |
| R-EC1 | 1 | `internal` | A Talon fault, or a compiler fault with no result | R-P7 (Resolution 4) |
| R-EC2 | 2 | `usage` | Bad flag, bad ref, ambiguous name, invalid alias, a resolve flag on a command that does not resolve, a `log:` snapshot with no registry, an interactive-only flag (`update -i`) in non-interactive mode, `--frozen` on a command that changes the header, `--json` with `tln x` or `tln run <name>`, no project file or no single current member (R-PD4, R-PD5, R-PD8), `--file` on a command that uses no project, a workspace rule (Design 4.4: members with different `roc:` pins, an alias that names two groups), `tln remove` of the platform, `tln patch` of the platform (Resolution 7, R-PA8), `--as` with 2 or more names (section 2), `--no-check` with a free nightly (Resolution 10, R-UP9) or in `tln roc use` (R-U4), `tln probe --share` with no registry, with no hash or with a bundle file (Resolution 4, R-PB6), `tln share login`, `logout` or `forget` with no registry (R-SH10), `tln publish` or `tln yank` with no registry or with no GitHub Actions OIDC token (Registry 4, R-AP27, Registry 7.2, R-YK3), `tln yank` of a tag with no indexed release (R-CM21), a check of `tln move` before it sends (R-MV2), `tln move --undo` in a job that is neither the old name nor its successor (R-MV2), a `github.com` repository that GitHub does not know or that is private, before a registry request (R-RG6), or `tln add`, `tln tool install` and `tln x` of a repo with no release that is a candidate (6.4, R-T10, R-AD35) | Sections 1, 2 and 4, Design 4.4, Resolution 4, 10, 11 and 13, 6.6 |
| R-EC10 | 10 | `no_tuple` | No tuple works. Talon prints the explanation. | Resolution 5 |
| R-EC11 | 11 | `app_error` | A new error in an app file, or `tln remove` of an alias that the app imports. Talon stops and reports. | Resolution 4 ladder step 2, section 2 |
| R-EC12 | 12 | `budget` | A probe budget is spent before a tuple was found | Resolution 4, R-P5 |
| R-EC13 | 13 | `consent` | A required prompt (section 4) has no answer: Talon is in non-interactive mode, and there is no `--yes` and no flag that gives the answer. Also: the person declined the GitHub login of `tln share login`, or its code expired (R-SH7), or the person answered No to a move of a held variable (R-NI3, Resolution 9, R-SP16). | section 4, section 1 |
| R-EC14 | 14 | `frozen` | The header or a patch does not match `talon.toml`: `--frozen` found a mismatch or a needed resolve, or the proxy found a stale patch | Resolution 12, R-PA6 |
| R-EC15 | 15 | `network` | A registry, GitHub or download error that a later run can fix (R-E6 for the registry) | 7.1, 7.3, 7.6, R-E6 |
| R-EC16 | 16 | `integrity` | A hash or checksum does not match | 7.1, 7.6, 6.2 R-CV4 and R-CV6, Design 8 |
| R-EC17 | 17 | `conflict` | Another process changed or uses what the command must change: a project file (the header, `talon.toml`) changed while the command ran (R-CC7), or a compiler to remove runs on Windows (R-CC10). Talon wrote nothing. Run the command again. | 7.4, R-CC7, R-CC10 |
| R-EC18 | 18 | `environment` | A program that Talon needs is not on `PATH`: `curl` or `wget`, `tar`, `xz` for a Zig archive, `sh` on Unix, or `powershell` on Windows (Design 6.2, R-HF11), or the program of a `tln run` step (R-RUN7). The message names the program. A probe (a unit check, a baseline check, a build) that cannot start after the fetch because its package dir or the program of its compiler does not exist (Design Q644; a node that is absent before the probe under `--offline` is R-FE7, exit 15): for a missing package dir only, Talon fetches that hash again once (R-FE1, a known hash, no consent) and starts the probe again; when it still cannot start, or for a missing compiler program (no second install), exit 18. The text names the path: `the unit check of <label> on <compiler> did not start: <path> does not exist. <fix>.` (for the baseline check: `the baseline check of <app path> on <compiler> did not start: <path> does not exist. <fix>.`, with `<app path>` the project file as the user gave it or relative to the current dir), with `<fix>` `Run "tln cache clean --toolchains <id>" and the command again` for a compiler program, else `Run the command again`. Talon checks which path is missing only after the failure, never on the normal path. The text `Run the command again.` is given only where a second run can change the result (a budget cut, a hang), never for a state that a second run does not change. In P0 only: no `roc` on `PATH` (Resolution 13, R-SO14). | Design 6.2, 7.5 |
| R-EC19 | 19 | `input` | A file that Talon reads is not valid: a TOML syntax error, or a known key with a value of the wrong type or form, in `talon.toml` or `config.toml` (for example a range that does not parse); a project header that does not parse; a table in a workspace `talon.toml` that Design 4.4 R-WS5 does not allow; a Talon file with a newer format or with bad content; a known key with a value form that this `tln` does not know, or an item that a command targets and that has an unknown enum word (R-TF8, with the hint line); a `[toolchain] tln` range that this `tln` is outside of or that does not parse (R-TF10). The message names the file, and the line when there is one. | 6.1, R-TF1 to R-TF10, Design 4.4 |
| R-EC20 | 20 | `rejected` | The registry refused a write, and the same request gets the same answer: a token claim, a repository binding, a label with another hash, a release that is not a candidate, or a hash that the registry does not index. Fix the release or the workflow, then run the command again. The message gives the problem `type` and `detail`. | R-E6, Registry 4.2, R-AP21 |
| R-EC21 | 21 | `findings` | `tln audit` found a finding that fails (R-AU3): a yanked release, or a release whose asset was replaced | R-AU3 |

| Rule | Text |
| --- | --- |
| R-E1 | A command that runs a child process (`roc` proxy, `tln x`, `tln run`) exits with the exit code of that process (for `tln run`, the first step that fails, R-RUN7). Talon codes apply only to failures that Talon finds before or after the child runs. |
| R-E2 | A command that fails for two reasons exits with the lower code in the table above, except `ok`. |
| R-E3 | `--quiet` and `--json` do not change an exit code. |
| R-E4 | The exit code alone cannot tell a Talon failure in R-E1 from a child failure with the same code (for example 13). So when Talon fails before or after the child runs, its last line on stderr is `tln: error[<kind>]: <message>`. A script that must tell them apart reads that line. |
| R-E6 | Talon maps an answer of the registry (Registry 4.2, R-AP21) to an exit code with the table below, when no other rule handles that case (for example R-AD35 for ingests, Registry R-AP28). Reason: a CI release job must tell "fix the release" (20) from "try again later" (15). |
| R-E7 | A command that measures or reports facts exits 0 when it did its work, also when the facts are bad. `tln probe` exits 0 for a pass, a fail, a hang or a crash of the target and for a `--range` that finds no pass (Resolution 4, R-PB8). `tln outdated` exits 0 when a row is behind. Exit code 1 is for no fact only (Resolution 4, R-P3). A command that must gate a CI job is `tln verify` (R-EC10, R-EC11). Reference: `pip list --outdated`, `uv pip list --outdated` and `cargo outdated` exit 0 by default. `npm outdated` exits 1, which makes a plain list step fail a job. | A report is not a failure. A script that wants a gate uses a command that is a check. |

R-E6 mapping:

| Answer | Exit code |
| --- | --- |
| 400 `bad-request`, 405 `method-not-allowed`, 415 `unsupported-media-type` | 1 (`internal`): a Talon fault or a version skew. The message names the registry URL and the Talon version. |
| 400 `unsupported-client` (Registry R-AP45) | 1 (`internal`). The message names the `minimum` of the answer: `tln <version> is too old for <registry URL>: update to <minimum> or later`. The text is a proposal (R-OUT2). |
| 413 `too-large` (Registry R-AP46) | 1 (`internal`). The message names the `field` and the `limit` of the answer. |
| 401, 403, 404, 409 or 422 to a write (`POST`, `PUT`, `DELETE`) | 20 (`rejected`) |
| 429, a 5xx answer (a 503 `/errors/busy` of a read is not sent again: the message is `the registry is busy (503). Try again in <n> s.`, or `Try again later.` with no `Retry-After`, a proposal, R-OUT2; Registry R-AP82), no answer, an error answer that is not problem details (for example a URL that is not a registry), a 2xx answer that does not decode (Registry R-AP51), and each other case | 15 (`network`) |

The `--json` contract:

| # | Rule |
| --- | --- |
| R-J1 | stdout holds exactly one JSON document, written when the command ends. There are no JSON lines. |
| R-J2 | Human text, progress and warnings go to stderr. With `--json`, stderr stays human text. A program reads stdout only. |
| R-J3 | The document has a fixed envelope: `schema` (integer, the version of the envelope and of all command data), `command`, `ok`, `data`, `error`. |
| R-J4 | `data` is a command object when `ok` is true, and `null` when `ok` is false. |
| R-J5 | `error` is `null` when `ok` is true. Otherwise it has `kind` (a name from the table above), `code` (its exit code) and `message`. It may have `details`. |
| R-J6 | A new field in `data` does not change `schema`. A removed field, a renamed field or a changed meaning gives a new `schema` number. |
| R-J7 | For an error answer of the registry (R-E6), `error.details` has `status` (the HTTP status) and `type` (the problem type of Registry R-AP21, for example `/errors/label-conflict`). A program reads `details.type`, not the message. |

Example, for `tln add parser@2.0.0` (data fields are shortened). Phase P2, as the example in section 1:

```json
{
  "schema": 1,
  "command": "add",
  "ok": true,
  "data": {
    "snapshot": "log:184467",
    "probes": 3,
    "downloads": 0,
    "added": [{ "alias": "parser", "name": "lukewilliamboswell/roc-parser", "version": "2.0.0" }]
  },
  "error": null
}
```

Example of a failure, for `tln add parser --json` (non-interactive) with a required compiler download. Phase P2: a short name needs the registry:

```json
{
  "schema": 1,
  "command": "add",
  "ok": false,
  "data": null,
  "error": { "kind": "consent", "code": 13, "message": "1 compiler download (70 MB) needs consent. Pass --allow-downloads or set TALON_AUTO_INSTALL=yes." }
}
```

### Who decides the output

The design fixes the facts that a command decides. Most commands have no output example. These rules say who writes the output of such a command:

| # | Rule |
| --- | --- |
| R-OUT1 | The design fixes the exit codes, the `--json` envelope (R-J1 to R-J5), the facts that each command decides, and the design examples (`TESTING.md` TW16). It does not fix the exact human text of other output. |
| R-OUT2 | When the design gives no output for a command or a case, the slice proposes it: the human text (stdout and stderr) and the `data` fields (`TESTING.md` 7). The human accepts or changes the proposal at the test review. A missing output is not an open question (TW17), so the agent does not stop for it. A missing fact (what the command decides) is still a question. |
| R-OUT3 | The accepted `data` fields go in the catalog below, in the same commit as the slice. The L3 expected files (`TESTING.md` 3.1) fix the human text. The human text is not a contract: a program reads `--json`. |
| R-OUT4 | `data` holds each fact that the human text prints. A program never needs to parse human text. |
| R-OUT5 | R-J6 applies to each catalog row from the first Talon release (6.5). Before that release, a slice can change a row with no new `schema` number. `schema` is 1 at the first release. |

Output catalog. One row for each command, or each case with its own `data`. A slice adds or changes rows (R-OUT3).

| Command | `data` fields | Human text | Status |
| --- | --- | --- | --- |
| `install` with names (and `add`) | `snapshot`, `log_size`, `probes`, `downloads`, `dry_run`, `check`, `build`, `added[]` (`alias`, `name`, `version`), `moved[]`, `kept[]`, `pinned`, `toml[]` (`path`, `key`, `value`), `renamed[]`, `notes[]`, `written[]` (Design Q599) | Example in section 1 | Done |
| `upgrade` | Not yet | Example in Resolution 10 | Partial |
| `roc update` | `id`, `path`, `installed`, `previous`, `changed`, `project` (`null`, or `{file, pin, uses}`: the project file, the pin id or `null`, and `uses`: `pin`, `new` or `other`; R-RU5, Design Q642) | `installed <id>` or `<id> is the newest`, the default line, and the note of R-RU5: a pin that is not the new id: `note: the project <path> pins <id>, so it stays on that compiler. To move it with a check, run: tln upgrade roc`; no pin: `note: the project <path> has no roc: pin, so it uses <new> now, with no check. To check it and pin it, run: tln roc use <new>` (approved texts, Design Q642) | Proposal (R-OUT2); the R-RU5 notes are approved |
| A resolve with no tuple (exit 10) | `error.details`: not yet | Example in Resolution 5 | Partial |
| `audit` (R-CM14) | `index` (`registry` or `direct`), `checked` (the count of hashes), `notes[]` (for example `no-yank-data`, `unused-ignore`), `findings[]`: `name`, `group`, `version`, `hash`, `alias` (`null` for a transitive entry), `via` (the header aliases that need it, `[]` for a header entry), `reason` (R-AU2), `fails` (R-AU3), `ignored` (R-AU10), `since` (a time, or `null`), `yank` (`{reason, by}`, or `null`), `new_hash` (the new asset hash, or `null` when the index does not know it), `successor` (a full name, or `null`, R-AU13), `fix` (R-AU8). With exit code 21, the same object is in `error.details` (R-AU5). | Below the table | Proposal (R-OUT2) |
| A registry write that the registry refused (exit 20) | `error.details`: `status`, `type` (R-J7) | `tln: error[rejected]: <detail> (<type>). <what to fix>` | Proposal (R-OUT2) |
| `setup --check` (R-IS6, slice 287) | `check` (`true`), `files[]`: `file` (the path), `state` (`ok` or `missing`), for tools.json, share.json, projects.json and compat.db in that order. With exit code 19 or 18, `error.details.files[]`: `file`, `problem` (`newer-format`, `not-parsed` or `unreadable`), `format` (the format of a newer file, or `null`); a 19 fault wins over an 18 fault (Design Q688) | One `tln: error[input\|environment]: <msg>` line on stderr for each bad file, in the same order (also with `--json`); stdout is empty without `--json` | Proposal (R-OUT2), accepted at the slice 287 review |
| `move` (R-CM22) | `name` (the old name), `result` (`moved`, `offered`, `removed` or `unchanged`), `successor` (a full name, or `null`), `offer` (a full name, or `null`), `state` (the `repos` state, Registry R-TP11) | `moved: <old-name> to <successor>. Users see it in tln outdated, and follow it with tln update <alias>.` For an offer: `offered: <old-name> to <new-name>. To accept, run tln move <old-name> in a workflow_dispatch job of <new-name>.` For `--undo`: `removed: the successor of <old-name>`. When nothing changes: `unchanged: <old-name> has the successor <successor> already`, or `unchanged: <old-name> has no successor` (Design Q631) | Proposal (R-OUT2), P2 |
| `yank` (R-CM21) | `name`, `tag`, `version`, `log_index`, `yanked` (true or false), `reason` (or `null`), `changed` (false when the release was already in that state, Registry R-YK1) | `yanked owner/repo 1.2.0 (tag 1.2.0): <reason>`, or `unyanked owner/repo 1.2.0 (tag 1.2.0)` | Proposal (R-OUT2), P2 (Design Q629) |
| A failed log proof (exit 16 or 15, R-LV11) | `error.details`: `{"log":"<url>/log","reason":<reason>,"size":<N or null>,"index":<log_index or null>,"release":<the release URL or the compiler tag, or null>}`, in this order. `reason`: `entry-differs`, `not-included`, `url-differs`, `bad-signature`, `not-consistent`, `behind`, `no-answer`, `tile-missing`, `offline`, `bad-key`. A success has no member and no text (R-LV12). | Texts T1 to T8b below | Proposal (R-OUT2) |

Texts of the log proof (7.6, a proposal, R-OUT2). All are `tln: error[<kind>]: <text>` (R-E4). `<url>` is the base URL form (R-RG7). `<release>` is `<alias>: <name> <version>` for a header entry (`json: acme/roc-json 2.0.1`), `tool <name> <version>` for a tool, `nightly-<date>-<sha> (<target>)` for a compiler. `<key>` is `<name>+<key id>`. `<source>` is `the built-in key`, `TALON_LOG_KEY`, or `log-key in <path of config.toml>`. `<cause>` has the words of R-RG9 row 5: `timeout`, `status 404`, `status 503`, the text of `Failed`.

| Id | Case | Exit | Text |
| --- | --- | --- | --- |
| T1 | The entry at the index is not the row | 16 | `<release>: the log of <url> has another entry at log index <log_index>: <grp> <version> <hash>. Talon wrote nothing.` |
| T2 | The tiles do not give the signed root | 16 | `<release>: the inclusion proof of log index <log_index> does not match the signed checkpoint of <url> (size <N>). Talon wrote nothing.` |
| T2b | The row `url` is not made from the leaf | 16 | `<release>: the registry <url> gave the URL <url of row>, which is not the URL of its log entry. Talon wrote nothing.` |
| T3 | No valid signature of the key | 16 | `the checkpoint of the log of <url> has no valid signature of <key> (<source>). Talon wrote nothing.` |
| T4 | Not append-only | 16 | `the log of <url> changed its history: the checkpoint of size <N> does not contain the checkpoint of size <M> that Talon kept on <date> (<path>). Talon wrote nothing. Report this to the registry operator.` |
| T5 | Still behind after the reads | 15 | `<release> (log index <log_index>) is not in the log of <url> yet: the checkpoint has size <N> after 4 reads. Try again in a few minutes.` |
| T6 | The checkpoint does not answer (no answer, 404, 5xx) | 15 | `the log of <url> does not answer (<cause>): Talon cannot check <release>. Try again later, or use --registry direct.` |
| T6b | A tile of a signed size is missing | 15 | `the log of <url> has no tile <tile path> for size <N> (<cause>). Try again later.` |
| T7 | `--offline`, no kept proof | 15 | `<release> has no kept log proof and --offline is set. Run the command without --offline.` |
| T8 | Bad `log-key` in `config.toml` | 19 | `<path>: line <n>: log-key: '<text>' is not a log verifier key (the form is <name>+<8 hex digits>+<base64 key>)` |
| T8b | Bad `TALON_LOG_KEY` | 2 | `TALON_LOG_KEY: '<text>' is not a log verifier key (the form is <name>+<8 hex digits>+<base64 key>)` |

Example (T5):

```text
tln: error[network]: json: acme/roc-json 2.0.1 (log index 391) is not in the log of https://registry.roc-talon.org yet: the checkpoint has size 386 after 4 reads. Try again in a few minutes.
```

Human text of `tln audit` (a proposal, R-OUT2):

```text
audit: 14 packages checked (registry)
yanked          json 2.1.0     roc-lang/json                   "parse bug, use 2.1.1"                         header: json
asset replaced  parser 1.0.2   lukewilliamboswell/roc-parser   GitHub has 9fK3..., the header has FrnJ4R...   via json
repo missing    csv 1.1.0      someone/roc-csv                 the repository is deleted or private           header: csv
warning: release missing  util 0.3.0  someone/roc-util  header: util
warning: moved  xml 0.4.0  someone/roc-xml  successor: acme/roc-xml  header: xml
ignored: someone/roc-old@1.0.0:yanked
3 findings, 2 warnings, 1 ignored.
fix: tln update json. parser: update json (tln why parser), or use [overrides]. csv: replace the package, or ignore it. xml: tln update xml.
```

With `direct`, the last line is `note: no yank and advisory data without a registry` (R-AU4).

Warning of a resolve (R-AU7), and of the R-DI15 case (a proposal, R-OUT2):

```text
warning: roc-lang/json 2.1.0 (tag 2.1.0) has a new asset 9fK3... on GitHub. The header has FrnJ4R.... Talon does not use the new asset. Ask the author to release a new version.
```

Error of a refused registry write (exit code 20, R-E6, a proposal, R-OUT2):

```text
tln: error[rejected]: the registry has roc-lang/json 2.1.0 with another hash (/errors/label-conflict). The tag was released again. Release a new version.
tln: error[rejected]: token claim ref is refs/heads/main, the asset URL has the tag 2.1.0 (/errors/forbidden). Run tln publish in a job for the tag.
tln: error[network]: the registry answered 502 (/errors/upstream) 4 times. Try again later.
```

## 4. Prompts and non-interactive mode

R-NM1: Talon is in non-interactive mode when one of these is true. Otherwise it is in interactive mode.

| Source | Value that turns it on |
| --- | --- |
| `CI` | `true` or `1` (any case). GitHub Actions, GitLab CI and most other CI systems set it. |
| `DEBIAN_FRONTEND` | `noninteractive` |
| `NONINTERACTIVE` | `1` or `true` |
| Terminal | stdin or stderr is not a TTY |
| Flag | `--json` |

R-NM2: `TALON_INTERACTIVE` overrides the three variables above. `1` turns on interactive mode, also when `CI` is set. `0` turns on non-interactive mode. It does not override the terminal row or `--json`: with no TTY, or with `--json`, Talon never prompts (R-NR1).

R-NM3: Non-interactive mode changes one thing: a prompt does not show, and Talon uses a fixed answer instead. All other behavior is the same in both modes: what the command does, what it writes, its output and its exit codes. Color and progress output follow the TTY of stderr and `NO_COLOR`, not this mode.

Each prompt is one of three kinds:

| # | Kind | When it applies | Non-interactive answer |
| --- | --- | --- | --- |
| R-NM4 | Default | The default is safe with no person to read it: it confirms what the command names, or it declines extra work | The interactive default |
| R-NM5 | Required | The prompt chooses something that the user did not name: a compiler, a move of a held variable, a file edit that the command does not name, or a build that was not checked online | None. Talon stops with exit code 13 (`consent`, section 3). The error names `--yes` and each flag that gives an answer. It writes nothing. |
| R-NM12 | Consent | The prompt asks to send data that the command does not need (R-NI16) | No, and Talon writes no answer. `--yes` does not answer it. Only the person answers it. A setting can make the prompt not needed: `tln share on` and `tln share off` (section 1, R-SH11). |

So a non-interactive run does what an interactive run does when the user presses Enter at each "Default" prompt. It never takes an answer that the interactive default does not give.

R-NM6: When Talon answers a prompt without a prompt (non-interactive mode, `--yes` or an answer flag), it prints the answer to stderr, for example `kept 3 tools, removed 5 compilers (1.2 GB)`. The text is the same in both modes.

R-NM7: A picker (`tln update -i`) is not a prompt: it is the whole command. In non-interactive mode it stops with exit code 2 (`usage`).

`--yes` works the same in both modes:

| # | Prompt | `--yes` gives |
| --- | --- | --- |
| R-NM8 | Yes/no | Yes. For a prompt with the default No (R-NI3, R-NI4, R-NI9), this is not the answer of Enter. A Consent prompt (R-NM12) is not answered: its answer stays No. |
| R-NM9 | Options | The default option (R-NI8 option 1, R-NI10 option 1) |

R-NM10: So `--yes` answers every prompt of the command at once, except a Consent prompt (R-NM12). Reason: `curl | sh -s -- --yes` must not give consent that nobody read. Each Required prompt also has its own answer flag, which answers only that prompt. A script should use these flags, not `--yes`. An answer flag has priority over `--yes`.

Each prompt in the design files has an id `R-NIn`. Search for the id to find the place. Each new prompt must get an id and a row in this table.

| Id | Command | Prompt | Interactive default | Kind | Non-interactive result | Answer flags | Where |
| --- | --- | --- | --- | --- | --- | --- | --- |
| R-NI1 | `install`, `add` | Rename a stale key in `talon.toml` | Yes | Required | Exit 13, writes nothing | `--rename-keys`, `--yes` | Design 4.3 |
| R-NI2 | `update -i` | Pick the packages to update | None | Picker | Exit 2 | Name the packages: `tln update X Y` | Resolution 9 |
| R-NI3 | `add`, `update`, `upgrade`, `install` | Move a held variable | No | Required | Exit 13, writes nothing | `--allow-moves`, `--yes` | Resolution 9 |
| R-NI4 | `upgrade`, `probe`, `init`, `publish` | Optional compiler downloads for probes | No | Default | No download. Uses installed compilers only. | `--probe-downloads`, `--yes` (inside the cap, R-DL6) | 6.2, R-DL4 |
| R-NI5 | `add`, `update`, `upgrade`, `install`, `remove`, `probe`, `verify`, `roc use` (the baseline compiler, R-U3), the `roc` proxy | A required compiler download that the command does not name, also the baseline compiler (Resolution 4). Interactive mode shows no prompt: no installed compiler can run the command, so the download starts, with the answer line of R-NM6 and progress (R-DA6) (Design Q694) | No prompt (downloads) | Required | Exit 13 | `--allow-downloads`, `--yes`, `TALON_AUTO_INSTALL=yes` | 6.2, R-DL4 |
| R-NI6 | `roc install`, `roc use`, `roc default`, `roc update` | No prompt (Design Q694): the command names the download of the compiler, and Zig is the obvious need of a source build. The download starts with progress (R-DA6) | No prompt (downloads) | Default | Downloads | None needed | 6.2, 6.6 |
| R-NI7 | `cache clean` | Confirm the removal and its size | Yes | Default | Removes | `--dry-run` shows it first | 6.3 |
| R-NI8 | `tool install`, `x` | When no installed release is known to work for the tool (R-T30 steps 1 and 2): 1 download the pin, 2 try the installed releases (when there are any; named), 3 cancel (Design Q696) | Download the pin | Required | Exit 13 | `--roc pinned`, `--roc installed`, `TALON_AUTO_INSTALL=yes` (option 1), `--yes` | 6.4 |
| R-NI9 | `tool install`, `x` | Use a cached build that was not checked online (R-B7) | No | Required | Exit 13 | `--allow-unchecked`, `--yes` | 6.4 |
| R-NI10 | `tool rm talon` | What to remove with Talon | Keep the tools, remove the rest | Default | Keeps the tools, removes the rest (R-RM3) | `--remove-tools`, `--keep-all`, `--dry-run` | 6.5 |
| R-NI11 | Removed in round 2. R-R2 prints a note and does not prompt, because `--yes` would change the result id. | | | | | | 6.6, R-R2 |
| R-NI12 | `upgrade` with the nightly free, `init` | No prompt (Design Q694): the newest nightly is the obvious result of the command. The download starts with progress (R-DA6) | No prompt (downloads) | Default | Downloads | None needed | Resolution 10, R-UP6, section 5 |
| R-NI13 | `setup` | Merged into R-NI14 (Design Q694): the move of a `roc` that Talon did not write is one item of the setup prompt. | | | Keeps the old `roc`. Does not install the launcher. | `--replace-roc`, `--yes` | 6.7, R-ST2 |
| R-NI14 | `setup` | The setup prompt (Design Q655, Q694): one list of each change to the files of the user, then one question. Items: the profile lines of R-ST4, and the move of a `roc` that Talon did not write (R-ST2). No item: no prompt. A declined item prints its manual line. | Yes | Default | Adds the profile lines; keeps a foreign `roc` (as before) | `--no-modify-path` (takes out the profile item), `--replace-roc` (the `roc` item), `--yes` (all items) | 6.7, R-ST2, R-ST4 |
| R-NI15 | `install.sh`, `install.ps1` | Removed (Design Q694): the command names the install, and the setup prompt (R-NI14) is the one confirmation. | | | Installs | | 6.5, R-IS4 |
| R-NI16 | The first interactive run (R-SH11) | Share the probe results of public packages with the registry (R-SH1). The prompt uses plain words and not the words "compatibility" or "probe". It says what Talon sends (R-SH3: the package, the compiler version, the target, the tln version and the result) and that it sends nothing else (no code, no file names, no system details). It names `tln share on` and `tln share off`, and `tln help share` for the details. The prompt names the host of the configured registry (`registry.roc-talon.org` by default), and its subject is "sharing test results". The details are in `tln share` output (each run, on or off; human text only, as they are fixed policy and not facts of the run) and in the long text of `tln help share` (an R-OUT2 proposal), not in the prompt: the random id of this machine, the keep time until `tln share forget` or until the compiler is 12 months old (Registry 6.1, R-CT6, R-CT15), and that reads do not need sharing. The text is an R-OUT2 proposal (Design Q692). | No | Consent | No prompt, and `share` stays not set (off). The next interactive run asks. | None: `tln share on` or `tln share off` sets `share` first | 1, R-SH11 |
| R-NI17 | `tool update`, `tool rebuild` | Download the compilers that the builds need and that are not installed (the pin of the new header for `update`, the recorded compiler for `rebuild`). The prompt counts a compiler only when R-T30 step 1 and step 2 find no installed release for that tool (a read of facts, no build). It has no option 2. Its first download becomes `default-roc` only when none is set (Resolution 13, R-SO24). | Yes | Required | Exit 13 | `--allow-downloads` (Design Q679), `--yes`, `TALON_AUTO_INSTALL=yes` | 6.4, R-T25 |

R-NM11: Not prompts: an invalid alias, an ambiguous name, a short name in `tln x` or `tln tool install` with no local match, and a binary name clash stop the command in both modes with exit code 2 and name the flag to use (`--as`, a full name).

Rules for a new prompt:

| # | Rule |
| --- | --- |
| R-NR1 | A prompt writes to stderr and reads from stdin. It never prompts when stdin or stderr is not a TTY, even if no variable is set. Exception: on Windows, until basic-cli has the TTY test (Design 6.2, R-HF1), Talon cannot see the TTY state. It prompts, and the end of input gives the non-interactive answer. |
| R-NR2 | A prompt shows its default and what the default costs (size, count). |
| R-NR3 | A destructive prompt (removal, overwrite) is "Default" only if the command names what it removes. Otherwise it is "Required". R-NI10 counts as "Default": besides Talon, it removes only the compilers and Talon data, which nothing uses without Talon (R-RM3). |
| R-NR4 | Each picker has a command form that names the choice. |
| R-NR5 | A prompt must not change behavior outside its answer. A new mode-specific behavior is a design error. |
| R-NR6 | Each Required prompt has its own answer flag. `--yes` alone is not enough. |

## 5. `tln init`

| # | Item | Rule |
| --- | --- | --- |
| R-IN1 | Template | `app` (default) or `package`. An app uses the newest `roc-lang/basic-cli` release. `--platform <owner/repo>` selects another platform, and `--platform owner/repo/<shown>` selects a prefixed platform, read as `tln add` reads a full name (Design Q664, Q279b-4), at its newest release that `min-release-age` allows. `--platform <owner/repo>@<version>` names a release of it (R-IN9). With a registry the platform is read as a full name of `add` is (Design Q560); until that slice `init` lists the platform releases from GitHub. `init package` has no platform and no dependency, so it sends no closure query: it reads only the compiler list (R-IX4), and it sends no queue (R-SH4 detail 11, Design Q564). With `--platform owner/repo@<version>` the closure query has `groups` `[]` and `hashes` with the hash of the named release, as the flow of `tln upgrade roc` (R-IN10 (2), Design Q565). |
| R-IN2 | Nightly | Talon resolves the new header as `tln upgrade` does (Resolution 10). An app gets the newest platform release and the newest nightly that pass the ladder (Resolution 4) on the template. A package gets the newest nightly that passes `roc check`. The baseline of a fresh template is the template on the compiler that Resolution 13 selects. With none selected, it is the newest nightly that the command downloads (R-NI12), so the baseline adds no download. With `--platform owner/repo@<version>`, the platform is the named release, and only the nightly is free (R-IN9, R-IN10). |
| R-IN3 | Downloads | The consent rules R-DL1 to R-DL6. The newest nightly is the obvious result of the command: no prompt (R-NI12, Design Q694). The first `tln init` asks nothing. |
| R-IN4 | Pin | The nightly goes in the `roc:` entry of the header. Talon writes no `.roc-version` (Resolution 13). |
| R-IN5 | `talon.toml` | Not created (G2) |
| R-IN6 | CI file | `.github/workflows/ci.yml` for GitHub Actions, on `ubuntu-latest`. Steps: (1) install Talon with `curl -fsSL <releases>/download/v<version>/install.sh \| sh -s -- --yes --version <version>` (6.5), where `<version>` is the version of the `tln` that ran `init`. So a CI job does not take a new Talon release before a person changes this line: R-T9 does not apply to the install scripts. `tln setup` finds `GITHUB_PATH` and adds the bin dir there (R-ST4), so the later steps find `tln` and the `roc` launcher. (2) `tln install --frozen`. (3) `roc check`, then `roc test`. From P3, (4) `tln audit` (section 1, R-AU1). A finding that fails (R-AU3, exit code 21) fails the job, and `[audit] ignore` (R-AU9) is the way to accept one. Reason: `--frozen` sees no yank (R-AU6), and the job is the place where a team sees a yank of a dependency. The job sets `TALON_AUTO_INSTALL=yes` (required downloads only, R-DL5). `--ci none` writes no CI file. |
| R-IN7 | Existing files | Talon never overwrites a file. If `main.roc` exists, it stops with exit code 2 and writes nothing. If `.github/workflows/ci.yml` exists, Talon keeps it, prints a note, and goes on with exit code 0. When the command fails after it wrote its first file (exit code 10, 12, 13, or a failed download), it removes the files that this run made, so the user can run `init` again. It never removes a file that it did not make. |
| R-IN8 | Template text with `--platform` | With `--platform <owner/repo>` or `--platform <owner/repo>@<version>` (R-IN1), the body of `main.roc` is the smoke app of Resolution 4, R-SM2 for that platform, with one change: the body of each stub is `crash "write the app"`. The ladder of R-IN2 builds it for the target of Resolution 4, R-TG6. Reason: Talon knows no example of another platform, and the stub needs no file other than `main.roc` (7.3, R-DI7). A tool of the platform then writes a real body (for example `roc-cfw init`). When the `requires` of the platform has a type that R-SM2 cannot fill (its rows "Any other type" and "A clause with 2 or more entries"), Talon writes nothing and stops with exit code 2. The message names the type. A `--platform` ref that names `roc-lang/basic-cli` gives the basic-cli template of R-IN1, not the stub. |
| R-IN9 | Platform version | `--platform owner/repo@<version>` names a release of the platform. `<version>` is an exact version of 3 parts (R-SL3, R-SL15), for example `roc-lang/basic-cli@0.26.0`. These checks run in order, before any read; each stop is exit code 2 (R-EC2), and the texts are a proposal (R-OUT2). (1) A selector that is not an exact version (a range, a series, `latest`, a nightly tag, a relative step, a git ref, an empty text) stops with `'<selector>' is not an exact version: use owner/repo@1.2.3, or owner/repo for the newest release`. (2) The release list of the repository (R-DI2, with a registry: the closure index) has no release with that version, or the release is yanked (R-C6), a draft or a prerelease (R-DI3): `owner/repo has no release <version>`. Reason for the exact version only: a range, a series, `latest` and no selector all mean "the newest release that the age allows", and `owner/repo` already gives it. So the only new meaning is that the user names a release. A range would also need rules for how far the resolve may move the platform (R-AD31), and `init` writes no `talon.toml` that could keep the range (R-IN5). A later change can add ranges with no break. A release that the user names is not hidden by `min-release-age` or by `min-release-age-exclude` (Resolution 2, R-C7, R-C9). Talon prints its age as R-T9 does: when the release is younger than `min-release-age`, one note on stderr, `<owner/repo> <version> was released at <time>, less than min-release-age ago. It is used because the version is named.` |
| R-IN10 | Use of the named release | (1) Start: the `pf` entry of the new header is the URL form of that release (R-DI6), in place of the newest allowed release. (2) Ladder: the resolve is the flow of `tln upgrade roc` (Resolution 9, R-SP8): the platform is held at the named release, no package is free, and the nightly is free (R-UP6). The platform is not movable (Resolution 9, R-SP23): the user named it, so the second search (R-SP24) does not move it. The newest nightly that passes the ladder (Resolution 4) with this platform is the `roc:` pin (R-IN4). It can be older than the newest nightly. When no nightly passes, Talon stops with exit code 10 (`no_tuple`) and the blame of the ladder, and removes the files that this run made (R-IN7). (3) Template text: R-IN1 and R-IN8 decide it by the repository, not by the version. A named version of `roc-lang/basic-cli` gets the basic-cli template, which is written for the newest release. An older release can fail the baseline: the ladder then decides (exit code 10), and Talon has no special case. (4) CI file: R-IN6 does not name the platform and does not change. The job runs `tln install --frozen` (it reads the header and the pin and chooses nothing, so the age does not apply). (5) The fetch of the release for the stub (R-IN8) and for the ladder follows R-FE2 to R-FE7 as for any platform. |

## 6. Toolchain manager

How Talon selects the compiler for one run is in Resolution 13.

### 6.1 Directory layout

R-LY1: The cache root holds these items. The second column names the program that writes each one:

```text
$XDG_CACHE_HOME/roc/          (else ~/.cache/roc/)
  packages/<hash>/              roc      unpacked package (Talon may pre-fill it, 7.2)
  packages/<hash>.deps.json     roc      sidecar, rebuilt by roc if missing
  compat-<id>/                  roc      build cache per compiler build ($ROC_CACHE_DIR if set)
  nightly-<tag>/, debug-<sha>/  roc      build caches of older compilers (seen up to nightly 10-09)
  files-v2/                     roc      build cache of roc 0.1.0 and of the nightlies (no compat-<id>/ dir anymore): `tln cache list` counts its size, GC never removes it, R-GC10 ignores it (Design Q669)
  toolchains/<id>/roc           talon    installed compilers (<id>: nightly tag, release, <channel>-<date>-<sha> (6.8, R-CH5), git-<sha8>, link-<name>, copy-<name>)
  toolchains/<id>/.talon.json   talon    source URL, sha256 or commit, ref typed, compat id, install time. Written last (R-CC4).
  toolchains/<id>/.last-use     talon    the time of the last use (R-CC9)
  toolchains/<id>.lock          talon    install lock of <id> (7.4, R-CC3, R-CC4)
  toolchains/zig-<version>/     talon    Zig for source builds (6.6), with the lock zig-<version>.lock
  talon/index/                  talon    cached registry and GitHub index responses (ETag, 7.3, R-IX1 to R-IX4)
  talon/index/registry/<origin>/log/tile/  talon  copies of log tiles (7.6, R-IX8), as text
  talon/compat.db               talon    probe results, first-seen compiler sha256 (R-CV6), the share queue (R-SH4), smoke results (R-SM4). Tables of P2: R-TF7
  talon/projects.json           talon    known projects, for GC (R-PD9 to R-PD13). Lock: projects.json.lock (R-CC6).
  talon/path-roc.json           talon    id of the roc on PATH, keyed by path, size and modification time (Resolution 13, rank 7)
  talon/tmp/<16hex>/            talon    temp copies of an app for probes (R-CC2)
  talon/gc.lock                 talon    lock of tln cache gc (R-CC10)
  talon/x/<build digest>/       talon    binary and manifest built by tln x (6.4, R-B1 to R-B8)
```

R-LY2: User settings and tools are not in the cache, so a cache cleanup cannot remove them:

```text
$XDG_CONFIG_HOME/talon/config.toml   (else ~/.config/talon/)        user settings, see below
$XDG_DATA_HOME/talon/bin/            (else ~/.local/share/talon/)   tool binaries (6.4, R-T3)
$XDG_DATA_HOME/talon/tools.json                                     tool manifests (6.4, R-T4)
$XDG_DATA_HOME/talon/share.json                                     contributor id, totals, JWT (1, R-SH5 to R-SH7)
$XDG_DATA_HOME/talon/log/<origin>/checkpoint                         the kept log checkpoint of a registry (7.6, R-IX8)
```

R-LY3: `config.toml`, `tools.json` and `share.json` also have a lock file next to them: `config.toml.lock`, `tools.json.lock`, `share.json.lock` (R-CC6).

```toml
# config.toml
default-roc = "nightly-2026-10-09-258ab27"   # tln roc default writes it. A full id only (section 2).
registry = "direct"                          # or a URL (section 1, registry precedence)
nightly = true                               # the nightly switch (Resolution 1, R-NS1). talon.toml has priority.
min-release-age = "2d"                       # the default (Resolution 2, R-C7). talon.toml [resolution] has priority.
min-release-age-exclude = []                 # owner/repo or owner/* patterns that skip the age (Resolution 2, R-C11 to R-C16). Joined with the list of talon.toml [resolution].
gc-age = "30d"                               # the default GC age (6.3)
share = true                                 # share probe results (section 1, R-SH1). Not set: off.
tool-binaries = true                         # the default. false: no prebuilt binary of a project tool on this machine (6.4, R-PT25).
log-key = "<name>+<key id>+<base64>"         # a log verifier key (7.6, R-LV5). Not set: the built-in key of https://registry.roc-talon.org.
progress = "auto"                            # the default. line: always the 1-row line. off: no progress drawing (7.5, R-DA12).

[channels.reify]                             # a user compiler channel (6.8, R-CH10, Design Q612). tln roc channel add writes it.
shape = "github-release"
source = "Karakatiza666/roc-reify-nightlies"
tag-prefix = "nightly-reify-"

[probe]                                      # same keys as [resolution] probe in talon.toml
slots = 12
max-toolchains = 10
```

R-LY4: A value in a project `talon.toml` has priority over `config.toml`. A flag or an environment variable has priority over both. There are two exceptions: the two lists `min-release-age-exclude` are joined (Resolution 2, R-C14), and a `bin` table of `talon.toml` never overrides `tool-binaries = false` of `config.toml` (6.4, R-PT25).

The paths above are for Linux and macOS. On Windows:

| # | Item | Linux, macOS | Windows |
| --- | --- | --- | --- |
| R-LY5 | Cache root (packages, build caches, `toolchains/`, `talon/`) | `$XDG_CACHE_HOME/roc`, else `~/.cache/roc` | As roc (`packagesCacheDir` in `roc:src/compile/compile_build.zig`), in this order: `%XDG_CACHE_HOME%\roc`, else `%LOCALAPPDATA%\roc`, else `%HOME%\.cache\roc`. With none of them: R-LY10. (Design Q211) |
| R-LY6 | Config | `$XDG_CONFIG_HOME/talon`, else `~/.config/talon` | `%APPDATA%\talon`, else `%HOME%\.config\talon` (R-LY10) |
| R-LY7 | Data (tool binaries, `tools.json`, `share.json`) | `$XDG_DATA_HOME/talon`, else `~/.local/share/talon` | `%LOCALAPPDATA%\talon`, else `%HOME%\.local\share\talon` (R-LY10) |
| R-LY8 | Bin dir (6.7, R-ST1) | `~/.local/bin` | `%USERPROFILE%\.local\bin`, as uv |
| R-LY9 | `PATH` (6.7, R-ST4) | One line in each shell profile file (R-ST18) (Design Q655) | The user `Path` value of the environment |

R-LY10: The variables of the Windows column (Design Q211). A variable that is empty is not set, on each system. On Windows, a value of a root variable that is not absolute (`C:x`, `x\y`, `/home/u`) is not set too (Design Q214, Q216). The root variables are `XDG_CACHE_HOME`, `LOCALAPPDATA`, `APPDATA`, `HOME` and `ROC_CACHE_DIR` (R-CR1). Absolute is a drive letter of any case, `:`, then `\` or `/`, or a value that starts with `\\` or `//` (UNC). Talon checks this before it drops a `\` at the end, so `C:\` stays absolute. A value that is kept is used as it is, so `d:/cache` gives `d:/cache\roc`. The proxy gives roc the cleaned paths (R-PX6), so roc in a proxy run uses the same dirs. A `\` at the end of a value is dropped, and Talon joins the parts with `\`.

| # | Item | Rule |
| --- | --- | --- |
| 1 | Cache root (R-LY5) | The order of roc: `XDG_CACHE_HOME`, `LOCALAPPDATA`, `HOME`. Reason: Talon and roc must find one `packages/` dir (7.2). An `XDG_CACHE_HOME` that is not an absolute path is not set, as on Linux (XDG spec). roc uses such a value as it is, so the two differ only for a value that gives roc a dir relative to the current dir. |
| 2 | Config and data (R-LY6, R-LY7) | `APPDATA` (config) or `LOCALAPPDATA` (data), else `HOME` with the path of the Linux column (`<HOME>\.config\talon`, `<HOME>\.local\share\talon`). Talon does not read `XDG_CONFIG_HOME` or `XDG_DATA_HOME` on Windows. Reasons: the order is the order of the cache root (a Windows variable, then `HOME`), so one environment gives one rule for the 3 roots. Windows sets `APPDATA` and `LOCALAPPDATA` in each session, also in git bash and MSYS, so `HOME` is used only where they are missing (a service, a test env), and the dirs of one person do not move between shells. The XDG variables are read for the cache only because roc reads `XDG_CACHE_HOME` (row 1). No other program must find the config and the data dirs. |
| 3 | No variable of the item is set | Kind `Environment`, exit code 18, as R-LY8 for `USERPROFILE`. The message names the Windows variable: `APPDATA is not set` (config), `LOCALAPPDATA is not set` (data and cache). There is no fallback to `%USERPROFILE%\AppData\...`: that is a guess of a dir that Windows names with the variable. |

#### Talon files: formats and errors

| # | Rule |
| --- | --- |
| R-TF1 | Each JSON file that Talon writes has a top-level integer `format`: `tools.json`, `projects.json`, `share.json`, `path-roc.json`, `.talon.json`, and the manifests in `talon/x/`, and `toolchains.json` of a registry (R-IX4). `compat.db` keeps it in `PRAGMA user_version`. The pages in `talon/index/` are API answers and have no format of their own. |
| R-TF2 | A release never changes the meaning of a field, a table column or a key in place. A changed meaning gets a new name. A new enum word is a new field. A release does not change `format` or `user_version` unless the design shows that the UX is worse without it. A new field does not change `format`. Before Talon 1.0, a release never changes `format` or `user_version` of `tools.json`, `share.json`, `projects.json` or `compat.db` (files that Talon cannot make again); it adds fields only (Design Q681). Talon ignores a field that it does not know, and keeps it when it writes the file (Design Q607). |
| R-TF3 | Talon migrates a file with an older `format` when it writes it next (R-CC1). Talon never writes a file with a newer `format`. A file that Talon can make again (`path-roc.json`, a manifest in `talon/x/`, `toolchains.json` of R-IX4) it then ignores: it works with no cache. For each other file, it stops with exit code 19 (`input`) and names the file and `tln tool update talon`. From Talon 0.0.3 the text also names the other way out: move the file away to start fresh (Design Q681; the words are a TW24 proposal). The hint is in each message about `tools.json`, `share.json`, `projects.json` and `compat.db`, also in the warning of a step that does not stop (for example `Talon does not record this project`). The `.talon.json` of a `link-*` target does not get it: moving that file away turns the link off. Its text names only `tln tool update talon` (Design Q686). So a repair to an older Talon (6.5, R-S4) works when no format changed between the two releases. The release notes of Talon name each format change. Exception: a `.talon.json` with a newer `format` reads as no fields (its time is unknown, and GC keeps the compiler), also when it is not a file that Talon can make again. Only the `link-*` target (6.6, `Link.target`) gives exit code 19. All readers of `.talon.json` use one function (Design Q607). |
| R-TF4 | A `talon.toml` or `config.toml` that is not valid TOML, or a known key with a value of the wrong type or form (a range that does not parse, an unknown `strategy`), stops the command with exit code 19. The message names the file, the line and the key. An unknown key or table gives a warning that names it, and the command goes on, as in Cargo: a newer Talon can know the key. The kept key, the unknown values and the hint line of each value fault: R-TF8. Exception: a bad `[audit] ignore` item stops only `tln audit` (R-AU12, Design Q620). |
| R-TF5 | A project header that the header parser cannot read stops a command that uses a project with exit code 19, with the file and the line. The `roc` proxy does not stop: it uses no `roc:` pin (Resolution 13, rank 3), and roc reports the error itself. |
| R-TF6 | A Talon file with content that does not parse (for example after a disk fault) stops the command with exit code 19 and names the file. A file that Talon can make again (R-TF3) is the exception: Talon deletes it, prints a warning and makes it again. |
| R-TF7 | The tables `share_queue` (R-SH4) and `smoke` (Resolution 4, R-SM4) of `compat.db` (Design Q201). They do not change `format`: `PRAGMA user_version` stays 1. A new table is a new field (R-TF2). Talon makes each one with `CREATE TABLE IF NOT EXISTS` before the first write to that table (an insert or a delete: emptying the queue on an old file makes it too, Design Q451), not at each write of the file, and a read of a table that is not there gives no rows (Design Q433). An older Talon with format 1 ignores them, and a repair to it (6.5, R-S4) works. `seq` is a plain `INTEGER PRIMARY KEY`, not `AUTOINCREMENT`: after the queue is empty it can start at 1 again, and only its order among the rows that are in the table counts (Design Q434). A changed column meaning is a new column. A changed table key is a `user_version` change, and the design must justify it (R-TF2). A row with an unknown word (an `outcome` or `source` that this Talon does not know) is not used, and a write can replace it: the table is a cache of a measurement (Design Q607). The columns are below the table. From Talon 0.0.3, `facts` and `smoke` have the column `talon_version TEXT NOT NULL DEFAULT ''`: the version of the `tln` that wrote the row, because the version names the probe code and the smoke app generator. A row with `''` was written before 0.0.3; a later release can retire such rows as a group. The R-CV6 first-seen table `pinned` gets `channel` and `channel_source` (`TEXT NOT NULL DEFAULT ''`, R-CH13): its column `source` already holds the sha256 source of R-CV5. These are new columns, so `user_version` stays 1, and an older `tln` that inserts without them still works (Design Q680). A table made by an older `tln` gets the columns with `ALTER TABLE ... ADD COLUMN` at the first write to that table, in the same `write!` and transaction as that write; a read never changes the file. A read of a table that does not have a column gives `''` for it. The error `duplicate column name` (another process added it first) is not an error. Another failure of the `ALTER` is a failed write of R-CC8 (`Db.on_err`, `Write`). An insert and a replace of a row write the version of the running `tln` (`Help.version`, as `share_queue` does), also over an old `''` row. Reads do not filter on `talon_version`: it is only recorded (Design Q685). |
| R-TF8 | Unknown values (Design Q607). In `talon.toml` and `config.toml`: an unknown key gives a warning and stays when Talon writes the file (R-TF4). Each exit code 19 for the value of a known key (R-TF4: an unknown word, a wrong type, a range or a `snapshot` that does not parse, a `min-release-age` such as `"48h"`, a bad `registry` text) has one more line: `A newer tln may know this value. Update tln: tln tool update talon`. Only text that is not valid TOML gets no hint line (Design Q609). In a file that Talon writes (`tools.json`, `projects.json`, `share.json`, `compat.db` rows): an unknown field stays. An item with an unknown enum word (for example a `source.kind` of a tool) is not used, stays unchanged when Talon writes the file, and is listed as "needs a newer tln". Only a command that targets that item gives exit code 19 and the hint line. The other items work. `tln tool update talon` reads `config.toml` with no stop (a bad value gives a warning and the key is unset; a `config.toml` that is not valid TOML gives a warning and an empty config, Design Q609) and never stops on an unknown entry of `tools.json`, so the fix of the hint line works. `tln setup` replaces a `talon` entry of `tools.json` that it cannot read. |
| R-TF9 | The project record step (R-PD9, R-PD10) of each command and of the `roc` proxy never stops on a `projects.json` failure of kind `input` (a newer `format`, bad content). It prints a warning and writes nothing. GC (6.3) still stops with exit code 19 (Design Q607). |
| R-TF10 | An optional gate on the `tln` version: the key `tln` in the `[toolchain]` table of the root `talon.toml`, next to `roc`. The value is a semver range, for example `[toolchain] tln = ">=0.4.0"`. A person writes it. Talon never writes it. Each command and each `roc` proxy call that reads the `talon.toml` of the project checks it first. A command or a proxy call that reads no `talon.toml` (for example `roc version`, or a project with no `talon.toml`) does not check it. `tln tool update talon` never checks it, also when it reads `talon.toml`, because it is the fix that the text names. The check compares only the major, minor and patch of this `tln`: `0.4.0-rc.1` counts as `0.4.0`, as Cargo `rust-version` does (Design Q610). When this `tln` is outside the range, the command gives exit code 19 and the text `this project needs tln <range>, this is tln <version>. Run: tln tool update talon`. A range that does not parse gives exit code 19 as R-TF4. Only the root file counts in a workspace, as for `[toolchain] roc` (Design 4.4, R-WS5). A later release can remove the key: an older `tln` that knows it still checks it, and a newer `tln` that does not know it gives only the warning of R-TF8 (Design Q607). |

`compat.db` tables of P2 (R-TF7). A text column is NOT NULL.

| Table | Column | Type | Value |
| --- | --- | --- | --- |
| `share_queue` | `seq` | INTEGER PRIMARY KEY | SQLite gives it, rising. The order key of R-SH4: "oldest first" is the smallest `seq` first, and the drop beyond 10,000 rows removes the smallest `seq`. |
| `share_queue` | `hash`, `nightly`, `target` | TEXT | The key of the fact (R-SH3). `UNIQUE (hash, nightly, target, talon_version)`: a fact that is in the queue already is not added again (`ON CONFLICT DO NOTHING`), so the first one stays, as the Worker keeps the first row (Registry R-CT4). |
| `share_queue` | `result` | TEXT | `pass`, `fail` or `crash` (R-SH3 filter 6) |
| `share_queue` | `talon_version` | TEXT | The version of the `tln` that ran the probe. One request has one `talon_version` (Registry R-AP10). The send takes only the rows of the version that runs. A row of another version leaves the queue with no send. Reason: the version names the probe code and the smoke app generator (Registry R-CT12, R-SM2), so a row of an older `tln` under a newer version counts wrong. |
| `share_queue` | `queued_at` | TEXT | The time that the row went into the queue, RFC 3339 UTC, by the clock of Talon (R-EV22) |
| `smoke` | `hash`, `nightly`, `target` | TEXT | The key (platform hash, nightly, target) of R-SM3. `PRIMARY KEY (hash, nightly, target)`. |
| `smoke` | `outcome` | TEXT | `pass`, `fail`, `hang` or `crash`. A machine error (Resolution 4, R-SM7) writes no row, so a later command builds the key again. |

#### Registry index copies

The copies of registry answers in `talon/index/` (Registry R-AP24, R-AP47, Design Q200). They are a cache: `tln cache clean` removes them (R-GC12), and Talon reads them again from the registry. The concurrency rule of the GitHub pages applies (7.4, R-CC11: no lock, each file is written whole with R-CC1).

| # | Rule |
| --- | --- |
| R-IX1 | Each registry has its own dir: `talon/index/registry/<origin>/`. `<origin>` is the base URL form (R-RG7) with `://` changed to `_`, and each other `:` changed to `_`: `https_registry.example.org`, `http_127.0.0.1_8787`, `http_[__1]_8787`. So the name has only ASCII letters, digits, `.`, `-`, `_`, `[` and `]`, and it is a safe path part on Windows too (TESTING.md TW29). |
| R-IX2 | A `GET` answer with status 200 goes to 2 files in `<origin>/get/`: `<key>.json` holds the body as it came, and `<key>.meta` holds the line `url <path and query>`, then the line `etag <ETag>` when the answer has an ETag, then the line `max-age <n>` when its `Cache-Control` has `max-age=<n>` (Design Q218). A copy is fresh while the time of Talon (R-EV22) minus the modification time of the meta is less than `n`. A copy with no `max-age` line is never fresh. A copy with no `etag` line is read again with no `If-None-Match`. Talon reads only the directives `max-age` and `no-store`: the Worker sends only these (Registry R-AP54), and `s-maxage` and `stale-while-revalidate` are for shared caches (RFC 9111 5.2.2.10, RFC 5861). This is the form of the GitHub pages (R-DI2), and the meta is written last. `<key>` is 32 lower-case hex digits: the first 16 bytes of SHA-256 of the path and query of the request as sent (R-RG7 row 5), for example of `/v1/releases?group=github.com%2Froc-lang%2Funicode%2Freleases%2Fdownload%2F%7Bv%7D%2F`. The age of a copy is the modification time of its meta. A 304 answer writes the meta again, so the age starts again (RFC 9111, 4.3.4). A 404 or a problem answer is not kept (as the Worker, Registry R-AP43). Reason for a hash: a group is a URL text with `/`, so it is not a safe path part (Design 8, R-SE18), and the key is a function of the request bytes, as the key of the Worker (Registry R-AP55). |
| R-IX3 | Talon keeps no copy of an answer with `Cache-Control: no-store`: `POST /v1/closure`, each write, `GET /v1/contributors/me` and `GET /v1/sweeps/{tag}` (Registry 4). A request with `Cache-Control: no-cache` (Registry R-AP43) does not read the copy, and its 200 answer replaces the copy. |
| R-IX7 | Answers that are not a copy (Design Q218). A 3xx answer (Talon follows no redirect of the registry), and a 304 answer to a request with no `If-None-Match` or with no copy: Talon keeps nothing, and the command stops with exit code 15, as an answer that does not decode (CLI 3, R-E6, last row). |
| R-IX4 | The toolchain rows (R-CV1, Registry R-AP47) go to `<origin>/toolchains.json`: `{"format":1,"rows":[...]}`, each row with the members of Registry R-AP49 (Toolchain), in log index order, for all targets. Talon sends no `target` (Registry R-AP5): one store with one `after`, at about 365 KB a year. The `after` of the next read is the `log_index` of the last row. Talon writes the file after the last page (`more` false) with all new rows, so the file never has a gap. This file is not an API answer, so it has a `format` (R-TF1), and Talon can make it again (R-TF3, R-TF6): a file that does not parse is deleted, and the read starts at `after=0`. Details (Design Q222): the pages of `GET /v1/toolchains` get no `get/` copy and have no freshness rule, so each command that needs the compiler list sends one read with `after=<largest>` (and the next pages while `more` is true). Nothing is written when no row is new. The file keeps all rows, and `--snapshot log:N` hides rows when Talon uses them (Registry R-AP19); R-CV6 records a sha256 only of a row that Talon uses. A page with `more` true whose rows do not give a larger log index is exit 15 (R-E6, last row). A file with a newer `format` is not written and not read: Talon reads the list from `after=0` into memory, as R-TF3 says for a file that it can make again. Unknown members of the file and of a row are kept on write (R-TF2). Two rows of one tag and one target: the row with the smaller log index is the record (Registry R-PU10: a recorded row never changes), and a later row with another sha256 is the mismatch of R-CV6 (exit 16). |
| R-IX5 | A command reads and writes only the dir of its registry (R-RG1). After a change of the registry setting, the copies of the old registry stay and are not read. `direct` uses only `talon/index/github/` (7.3). GC removes old dirs (R-GC15). Reason: one command uses one index (R-DI14), and an answer of one registry is no fact of another. |
| R-IX6 | `--offline` with a registry (R-AD37, Design Q205). Talon sends no request, and it uses the copies at any age: the pages of R-IX2, the rows of R-IX4 (the compiler list of the `[toolchain] roc` range and of `log:N`; with no copy the list cannot be read, and the rule of `direct` applies, Design Q467, Q489), the archives in `packages/` (R-DI7) and the facts of `compat.db`. The closure answer has no copy (R-IX3). So the candidates of a group come from a copy of `GET /v1/releases?group=<group>` with no `series` (Registry R-AP13), else from a copy of `GET /v1/packages/{owner}/{repo}/releases` of its repository (R-AP1), with the releases of that group. The kind, the deps and the `roc:` pin come from the archives (R-DI7), and a candidate whose archive is not in `packages/` is skipped. The evidence is the local facts only (Resolution 3, rank 1). A header value on a host other than `github.com` has no copy and never can have one (Registry R-AP28 case 3), so it prints `<alias>: fixed: not in the registry index`, as online (Design Q465). A group with no copy acts as in R-DI11, with the note `<alias>: fixed: offline, no cached index` (a proposal, R-OUT2, the alias of the header entry, Design Q462). This is per group: a name with 2 groups, one with a copy and one with none, uses the copy for the first group, and only the second acts as in R-DI11 (Design Q391). A copy that does not decode is as no copy: Talon deletes it and prints a warning that names the file, as R-TF6 says for a file that it can make again (Design Q392). A new group with no copy (`tln add`), and a short name with no copy of its `?short=` answer (R-AD34), fail with exit code 15. Talon prints `index: cached at <time>` once, with the time of the oldest copy that it used (R-DI12). The file `toolchains.json` (R-IX4) is not a copy for this line and has no time in it: its rows never change (Registry R-PU10), and its file time is the time of the last write of a new row, not of the last read, so it would show an age that no fact has (Design Q490). Talon uses no GitHub page of `talon/index/github/` for a registry command (R-IX5). Reasons: `no-store` tells the client to keep no copy; a closure answer is for one whole body, so a copy fits only an equal request; and the offline rule of `direct` (R-DI12) is the same rule on the copies that exist. |
| R-IX8 | The log copies (7.6, R-LV7, Design Q640). The kept checkpoint of a registry is `$XDG_DATA_HOME/talon/log/<origin>/checkpoint` (R-LY7): the signed note as the registry served it. `tln cache clean` keeps it, so Talon keeps its memory of the log (R-LV10). The tile copies are `talon/index/registry/<origin>/log/tile/<path>`, as text: a hash tile is one line of 64 lower-case hex digits for each hash; an entry bundle is its entries one after the other (each entry ends in `\n`, UTF-8). `<origin>` is the name of R-IX1. Talon writes the checkpoint and the tiles only after the proof passes. A tile never changes, so a copy is never old. `--offline` proves from these copies (R-IX6): it sends no request, and with no kept proof for a release it stops with exit 15 (R-LV11). |

### 6.2 The `roc` proxy

| # | Item | Behavior |
| --- | --- | --- |
| R-PX1 | Install | `tln setup` puts the `roc` launcher in the bin dir: a hard link or a copy of `tln`. `tln` runs in proxy mode when its program name is `roc` (6.7, R-ST7, R-ST8). |
| R-PX2 | Dispatch | Talon selects the compiler (Resolution 13), writes its `.last-use` (R-CC9), and runs it in place of itself (Design 6.2, R-HF6: `execve` on Unix, a child with inherited stdio on Windows and until the upstream PR). The exit code passes through (R-E1). Cost target: under 5 ms. The proxy reads the `registry` key of `config.toml` only when it needs the compiler list (a range with no installed compiler in it, R-SO14): then a bad value is exit 19 (R-RG7 row 6), and a call that needs no list never checks it (Design Q561). |
| R-PX3 | roc commands | The proxy passes each roc command to the selected compiler with no change, also `roc install` and `roc run <name or bundle URL>`. roc keeps such an install for one compiler version (Design 2). After the selected compiler changes, `roc run <name>` does not find the install, and the user runs `roc install` again. This is roc behavior: Talon does not track, move or remove roc installs. |
| R-PX4 | Missing compiler | Follows `TALON_AUTO_INSTALL` and the consent rules R-DL1 to R-DL5 (see "Download consent" below). With no compiler selected at all, Resolution 13, R-SO14 and R-SO23 pick the one to download, with no probe: the proxy keeps its cost target (R-PX2), and its stdout is the stdout of `roc`, so it prints no default-compiler line. Default `ask`. Modeled on Go `GOTOOLCHAIN`. There is no `--no-auto-install` flag: `roc` flags go to the compiler. Use `TALON_AUTO_INSTALL=no`. |
| R-PX5 | Patches | Adds `--replace-dep` for each `[patch]` entry of the nearest `talon.toml` of the target file (R-PD7, R-PD6). It does so for each selected compiler, also when rank 1 or 2 selects it (`roc +<id>`, `ROC_TOOLCHAIN`), so a patch never depends on how the compiler was chosen. A stale patch (Resolution 7, R-PA6) stops the proxy before the compiler runs, with exit code 14. |
| R-PX6 | Cache paths | Sets `XDG_CACHE_HOME` and `ROC_CACHE_DIR` to canonical absolute paths. A dir that exists gets the canonical path of the system. A dir that does not exist yet gets the lexical form, with no file system call: the separator of the system (on Windows a `/` becomes `\`), each `.` part removed, and each `..` part removes the part before it. No symlink is resolved. The roots are absolute (R-LY10), so no current dir is joined (Design Q212). Details (Design Q214): empty parts and a separator at the end are removed; a `..` at the root is dropped, as the system does (`/..` is `/`, `C:\..` is `C:\`); the root of a Windows path is `C:\` (a drive letter, `:` and `\`) or the UNC prefix `\\server\share\` (also written `//server/share`), with a `\` at its end also when no part follows, and a `..` never removes a part of the root; a path that is not absolute (relative, or drive-relative `C:x`) is kept as it is after the `.` and `..` steps, and a `..` at its start stays (`../a` is `..\a` on Windows): it has no root to stop at (Design Q216). So the text names the dir that the system, and so roc, opens for the raw value. With `..` in `XDG_CACHE_HOME`, `roc check` prints "No errors found" for any app (Q15). Probes use the same rule. |
| R-PX7 | Opt out | `TALON_PROXY=0` runs the selected compiler with no extra work. |

R-CV7: Compiler sources: release assets of `roc-lang/nightlies` (the built-in channel `nightly`, R-CH2) and of the repos of user channels (6.8, Design Q612). Archives are `.tar.gz` (Linux, macOS) and `.zip` (Windows), about 70 MB each.

| # | Rule |
| --- | --- |
| R-CV1 | With a registry, Talon lists the compiler releases with `GET /v1/toolchains` (Registry 4). It keeps the rows in `talon/index/` and asks only for the rows after the largest log index that it has (Registry R-AP47). With `direct`, it lists the releases of `roc-lang/nightlies` and of `roc-lang/roc` with the list call of R-DI2 (7.3) (RQ14 (a)). A release is a nightly when its tag is a nightly tag in one of the two forms that roc reads (Design 2): `nightly-YYYY-MM-DD-<sha>`, or with the month as an English name, `nightly-2026-July-31-123c5d7`. The id of a nightly is its tag text. A pin in the other form names the same nightly when the date and the sha are equal. Talon does not rewrite such a pin (R-H1), and writes the tag text in a new pin. R-DI3 applies: Talon skips a draft and a prerelease. Talon reads the releases of `roc-lang/roc`. A registry run takes them from `GET /v1/toolchains`: rows with code 1 and the group `roc-lang/roc:<target>`; release assets on Windows are `.zip` (Design Q670, slice 269d1). A direct run reads the GitHub release list of `roc-lang/roc` beside `roc-lang/nightlies` (RQ14 (a)). A named release that no list has is read by its tag, `GET /repos/roc-lang/roc/releases/tags/<tag>` (RQ9 (a)). A nightly tag + `-safe` is the twin of that nightly, a line of its own (Q277-15). `X.Y.Z-safe` is refused (Q277-17 (a)). (Design Q672) Channels (Design Q612): this list is the source of the built-in channel `nightly` (R-CH2). The compiler releases of this rule are the built-in channel `stable` (R-CH1, RQ4 (a)). (Design Q672) A user channel has its own list (R-CH4). A tag `nightly-<name>-<date>-<sha>` is not an official nightly tag: the nightly reader refuses it, and only the channel mapping of R-CH6 reads it (Design Q708). |
| R-CV2 | The asset for a host is the one asset whose name starts with `roc_nightly-<target>-` and ends with `.tar.gz`, or `.zip` for Windows, with `<target>` from the table below. Talon does not compare the date or the sha in the asset name with the tag: 3 releases have another sha there, for example `nightly-2026-February-10-c95f04d` has `roc_nightly-linux_x86_64-2026-02-10-ea7058b.tar.gz`. A release with 2 or more such assets for a host is not a candidate on that host. Other assets are not compilers, for example `roc_nightly-source-*` and `*.wasm.zst`. A nightly with no asset for the host is not a candidate on that host. An asset whose name is not a safe path part (Design 8, R-SE18) does not count as an asset. A source build (6.6) is the other way to get it. For a user channel the prefix is `"roc_" + <tag-prefix> + <target> + "-"` (R-CH4, Design Q612). |
| R-CV3 | The sha256 of the asset comes from one source. With `direct`: the `digest` field (`sha256:<hex>`) of the asset in the answer of R-CV1. GitHub computes it at upload (Design Q20). With a registry: the sha256 of `GET /v1/toolchains`. The registry copies it from the same `digest` the first time it sees the nightly, and never changes it. With a registry, the size of the asset is the `size` of the row, and the download URL is built from the tag and the asset name (Registry R-AP80). So a later swap of the asset on GitHub gives a mismatch for registry users. A user channel always uses the `digest` (`direct`), also when a registry is set (R-CH4, R-CH16, Design Q612). |
| R-CV4 | Talon computes the sha256 of the download before it extracts it. A mismatch, or an asset with no sha256, stops the install with exit code 16 (`integrity`). Talon deletes the download. There is no override. |
| R-CV5 | `.talon.json` (6.1) records the sha256 and its source: `github-digest` or `registry`. The record also holds `channel` and `source` (R-CH13, Design Q612). Only a user-channel build records them; a record without them is the built-in `nightly` (Design Q615). |
| R-CV6 | Trust on first use. The first time Talon sees a sha256 for a compiler asset (tag and target), from either source in R-CV3, it records it in `talon/compat.db`. That file stays after `tln cache clean --all` and `tln roc rm` (6.3), and the index cache does not. When a later list gives another sha256 for the same tag and target, Talon stops with exit code 16. The error names the tag, both values and their sources. There is no override: that tag is not a candidate on this machine, and the user selects another compiler. An installed compiler with that tag stays in use, because its bytes match the first value. The first-seen row also records `channel` and `source` (R-CH13, Design Q612). Only a user-channel build records them, and its row is keyed by the id, not the tag text (Design Q615). |

R-CV8: Asset targets, as in the nightly `nightly-2026-10-14-38a3029`:

| Host | `<target>` | Archive |
| --- | --- | --- |
| Linux x86_64 | `linux_x86_64` | `.tar.gz` |
| Linux arm64 | `linux_arm64` | `.tar.gz` |
| macOS arm64 | `macos_apple_silicon` | `.tar.gz` |
| macOS x86_64 | `macos_x86_64` | `.tar.gz` |
| Windows x86_64 | `windows_x86_64` | `.zip` |
| Windows arm64 | `windows_arm64` | `.zip` |

A nightly can lack the asset of a host: for example `nightly-2026-10-14-38a3029` has no `windows_arm64` asset, and older nightlies have one. Such a nightly is not a candidate on that host (R-CV2).

#### Download consent

R-DL7: One rule set covers each command that downloads a compiler or Zig: `add`, `update`, `upgrade`, `install`, `remove`, `verify`, `probe`, `init`, `roc install`, `roc use`, `roc default`, `roc update`, `tool install`, `tool update`, `tool rebuild`, `x`, `run` (the build of a project tool, 6.4 R-PT9), the build of a project tool in `install` and `install --frozen` (6.4, R-PT6), the `roc` proxy, and the Zig install of 6.6. Other sections refer to these rules and do not repeat them.

| # | Rule |
| --- | --- |
| R-DL1 | Talon asks once for each command, not once for each download. The prompt shows how many downloads can happen and their total size. A download that is not in the prompt does not start. One exception: an optional download (R-DL2) starts when the user opted in with `--probe-downloads` or `--yes` (R-NI4). That flag is the consent for it, and the prompt does not list it. So the prompt of a command lists the required downloads only, and one prompt covers them. Required and optional downloads are never two prompts, and never one prompt that lists both. |
| R-DL2 | A required download is one without which the command cannot finish. Examples: the `roc:` pin that the proxy must run, the compiler of `tool install`, Zig for a source build, the compiler of the baseline check when it is not installed (Resolution 4, "Baseline check"). An optional download only widens a probe search (Resolution 4, R-P5). |
| R-DL3 | In interactive mode (section 4), Talon asks only where the user has a real choice (Design Q694). No prompt, and the download starts with progress (R-DA6): a download that the command names or that is its obvious result (`roc install`, `roc use`, `roc default`, `roc update`, the Zig of a source build, the newest nightly of `upgrade` and `init`: R-NI6, R-NI12), and a required download when no installed compiler can run the command (R-NI5, also in the `roc` proxy). A prompt stays for an optional download (R-NI4, default no) and for the tool downloads of R-NI8 and R-NI17 (default yes), which come only when no installed compiler is known to work (R-T30). |
| R-DL4 | In non-interactive mode (section 4), Talon never prompts. A download that a `tln roc` command names (`roc install`, `roc use`, `roc default`, `roc update`, and the Zig that the build needs) starts: the command is the consent (R-NI6). The newest nightly of `tln upgrade` and `tln init` also starts (R-NI12). Any other required download fails with exit code 13 and an error that names `--allow-downloads` and `TALON_AUTO_INSTALL=yes` (R-NI5). An optional download does not start. Talon prints `skipped N compiler downloads (<size>), pass --probe-downloads` and uses the installed compilers only (R-NI4). An interactive run prints the same line when the user gave no opt-in. It shows once for a command, when a search needs a compiler that it may not download. N and the size count all the open compilers inside the cap (R-DL6). A search that goes on after the skip does not print it again. |
| R-DL5 | `--yes` (global, section 1) accepts every prompt of the command, downloads included. `TALON_AUTO_INSTALL=yes` accepts only required compiler and Zig downloads (R-NI5, and option 1 of R-NI8), in the proxy and in every other command. `--allow-downloads` gives the same answer for one command. The proxy has no Talon flags, so it uses the variable. It answers no other prompt: not optional probe downloads (R-NI4), not a key rename (R-NI1), not a move (R-NI3), not a build that was not checked online (R-NI9). `TALON_AUTO_INSTALL=no` refuses each required download that the command does not name (R-NI5, R-NI8) with no prompt, with exit code 13, in both modes. It does not stop a download that the command names (R-DL4): the command is the consent. |
| R-DL6 | Consent never goes past the cap `probe.max-toolchains` (Resolution 4, R-P5) for optional downloads. With `probe.max-toolchains = 0`, Talon does not offer an optional download, and prompt R-NI4 does not show. |

The proxy runs inside build scripts, and `roc` flags go to the compiler. So the proxy has no Talon flag. `TALON_AUTO_INSTALL` sets its behavior:

| # | Value | Missing compiler, interactive | Missing compiler, non-interactive (section 4) |
| --- | --- | --- | --- |
| R-DL8 | `ask` (default) | No prompt (R-NI5, Design Q694): install with progress on stderr, then run | Error that names `TALON_AUTO_INSTALL=yes` and `tln roc install <id>`. Exit code 13 before the compiler runs. |
| R-DL9 | `yes` | Install and run, no prompt. For CI. | Same |
| R-DL10 | `no` | Error, no prompt | Same |

### 6.3 Garbage collection

| # | Item | roc today | `tln cache gc` |
| --- | --- | --- | --- |
| R-GC1 | Files inside build caches | Expires after 30 days, in the background | Leaves to roc |
| R-GC2 | `nightly-<tag>/`, `debug-<sha>/` dirs | Never removed | Removes a dir when no file in it changed in the GC age. Compilers after the nightly of 2026-10-09 do not write them: the nightly of 2026-10-11 is the first that writes `compat-*` dirs. (3.1 GB here.) |
| R-GC3 | `compat-<id>/` dirs | Never removed | Removes the dir of each compiler that GC or `tln roc rm` removes. Removes another dir only when no file in it changed in the GC age. So the dir of a compiler that Talon did not install (the `roc` on `PATH`, Resolution 13 rank 7) stays while that compiler is in use. The dir `files-v2/` (roc 0.1.0 and the nightlies) is never removed by GC, and the size of it is part of the size that `tln cache list` shows (Design Q669). |
| R-GC4 | `packages/<hash>/` | Never removed | Removes it if no known project used it in the GC age, and nothing in it changed in the last day: a resolve can read a new candidate that is in no closure yet (7.3, R-DI7). The bundle of a `[tools]` URL of a known project counts as used by that project (6.4, R-PT14) |
| R-GC5 | Toolchains | n/a | Keeps a toolchain when any one of these is true (OR, not AND): it is the default; a known project pins it (R-PD9); it was used in the GC age. A pinned toolchain stays also when it is old, because a nightly can leave the release list and a pin that was removed may not download again. Never removes a toolchain that an install holds or that a run used in the last day (R-CC10). Never removes a `link-*` or `copy-*` entry: the user made it by hand (6.6, R-LK2), so only `tln roc rm` removes it. A `git-*` build follows the rule of a nightly (R-R6). A Zig install (`toolchains/zig-<version>/`) is a toolchain for R-CC10. It has no GC age, because no project pins a Zig: it stays only while its last use (R-CC9) is in the last day or an install holds its lock. A `.last-use` that GC cannot read keeps the Zig. A `toolchains/` dir name of a form that this Talon does not know is not listed, not selected and never removed (Design Q607). A user-channel build follows the rule of a nightly; an installed build whose channel was removed is still a toolchain of that rule (R-CH13, R-CH17, Design Q612). |
| R-GC6 | Temps and `.trash` dirs that a crash left (R-CC2) | n/a | Removes them when they are older than 1 day |
| R-GC7 | `talon/x/<build digest>/` (binaries of `tln x` and of project tools, 6.4) | n/a | Removes an entry that no `tln x` run used in the GC age, except an entry whose bundle hash is a `[tools]` URL of a known project that was used in the GC age (6.4, R-PT14) |
| R-GC8 | App installs of `roc install` (Design 2) | Never removed. They are outside the cache root. | Leaves to roc |

R-GC9: The GC age is `gc-age` in `config.toml` (6.1). The default is `30d`, the same as the expiry of roc build-cache files (Design 2.2). Last uses are the times that Talon records (R-PD9, R-CC9, R-X2), compared with the clock of Talon (`TALON_NOW`, section 1). The age of a file in a build-cache dir is its modification time, compared with the real clock.

R-GC10: The compat id is a build-time hash that `roc` does not print. Talon learns it at install: it runs one `roc check` on an empty file and records which `compat-<id>/` dir the run touched. It ignores `files-v2/` (Design Q669). When the run does not touch exactly one `compat-<id>/` dir (no dir: roc 0.1.0 and the nightlies that use `files-v2/`; or 2 or more dirs), Talon records the compat id as unknown and prints no warning (Design Q675, from Talon 0.0.3). Upstream request: print the id in `roc version --verbose`.

R-GC11: `tln cache gc --dry-run` prints what it would free. GC can run while builds and other `tln` commands run: the rules are in 7.4 (R-CC10).

`tln cache clean` removes cache content on request, with no age rule. `gc` keeps what a known project uses. `clean` does not.

| # | Command | Removes | Keeps |
| --- | --- | --- | --- |
| R-GC12 | `tln cache clean` | `talon/index/` (the log tile copies of R-IX8 too) and `talon/x/` | Everything else. The kept checkpoint (data dir, R-IX8) stays. |
| R-GC13 | `tln cache clean --all` | The above, and `packages/`, `compat-<id>/`, `nightly-<tag>/`, `debug-<sha>/` | Toolchains, tools, `talon/compat.db`, `talon/projects.json` |

R-GC15: The registry copies (R-IX1 to R-IX4, Design Q200). `tln cache gc` removes a page of `get/` (its 2 files) whose meta is older than the GC age. It removes a dir `talon/index/registry/<origin>/` of another registry than the registry of the GC run when no file in it changed in the GC age. It keeps `toolchains.json` of the registry of the run: the rows never change (Registry R-AP47), and a new read from `after=0` costs more than the file. The GitHub pages of `talon/index/github/` have no GC rule: `tln cache clean` removes them (R-GC12). The details (Design Q611): (1) `tln cache gc` takes the registry of the run in the order of R-RG1 (`--registry`, `TALON_REGISTRY`, `config.toml`, the default). This is an exception to R-RG7 row 6 and Design Q546 (a cache command reads no registry), only for this rule. A bad value stops GC with the error of R-RG7 row 6 (with the hint line of R-TF8) before Talon removes anything. (2) The page rule runs only in the dir of the registry of the run. A dir of another registry goes whole (each file is older than the GC age) or stays whole. (3) In `get/`, only the names `<32 hex>.json` and `<32 hex>.meta` are pages. A half page gets its age from the file that exists (an orphan `.json` from its own modification time). Other names stay. (4) The age of a page is the modification time of the file, compared with the real clock, as for the other file ages of R-GC9, not `TALON_NOW`.

R-GC14: `tln cache clean` never removes a toolchain, a Zig install or a tool: use `tln roc rm` (6.6) or `tln tool rm` (6.4), or leave a Zig to GC (R-D2). It shows the size to free and asks for confirmation (prompt R-NI7, section 4, default yes). In non-interactive mode it removes with no prompt: the command names what it removes, and Talon can fetch all of it again. `--dry-run` prints what it would remove and removes nothing.

### 6.4 Global tools

`tln tool install owner/app` builds a Roc app from source and puts the binary on `PATH`, as `cargo install --locked` and `uv tool install` do.

`npm i -g` has a known problem: a global script runs with the `node` that is on `PATH` now, and that can be a different version from the one used at install. A Roc tool does not have this problem, because the nightly is used only at build time:

| | `npm i -g` | `tln tool install` |
| --- | --- | --- |
| What is installed | Scripts | A native binary with the platform host linked in |
| Toolchain needed at run time | Yes, the shared `node` | No |
| Two tools that need different versions | They share one `node` | Each binary is self-contained |

roc has its own `roc install <name> <bundle URL>` and `roc run <name>` (Design 2). It keeps one install for each compiler version, so a change of the selected compiler hides the install. `tln tool install` keeps the binary apart from any compiler (R-T5) and puts it on `PATH` (R-T3). Both build the same source: the app bundle of the release (R-T10).

R-T11: Install flow:

```text
tln tool install owner/app
  |
  v
resolve the release online (yank and advisory check)
  |
  v
a build of this app is already on this machine (R-B1, R-B2)? --yes--> take it over (R-B4), done
  |
  no
  v
fetch the app bundle of the release (R-T10), read the app header (hashes + roc: pin)
  |
  v
select a compiler release (table below)
  |
  v
print the platform URL and hash, then roc build --opt
  |
  v
copy the binary to the bin dir, write the manifest
```

Compiler release selection:

| # | Case | Behavior |
| --- | --- | --- |
| R-T12 | The pinned release is installed | Build with it. No prompt. |
| R-T13 | An installed release has a recorded pass for this closure (Resolution 3) | Build with it. Print `built with nightly-2026-10-12-2664a27 (pin: nightly-2026-10-09-258ab27)`. No prompt. |
| R-T14 | Other releases are installed, with no evidence | Prompt R-NI8 (section 4) with options 1 (download the pin), 2 (try the installed releases, R-T30 step 3; the prompt names them in the order of R-T17) and 3 (cancel). Default: option 1. When option 2 finds no release that works: R-T20 (Design Q696) |
| R-T15 | No release is installed | Prompt R-NI8 (section 4) with options 1 and 3. Nothing is tried (R-T30) |
| R-T29 | The app header has no `roc:` pin | The command stops with exit code 2. The prompt needs the tested compiler, and Talon does not guess one for a tool. The author adds a pin with `tln roc use` (R-CS1). |
| R-T16 | Non-interactive mode (section 4) | No prompt (R-DL4). `--roc pinned` selects option 1, `--roc installed` selects the try of the installed releases only (R-T30 step 3, no download), and `--yes` or `TALON_AUTO_INSTALL=yes` selects option 1 (the default). With none of them, Talon stops with exit code 13 and an error that names these flags. |
| R-T30 | Always (Resolution 13, R-SO24: a compiler is selected when one is installed) | The order is for `tool install`, `x`, a project tool build (R-PT6) and `tool update`. The unpack of the app bundle comes first and uses R-FE4 (with nothing installed, R-SO23: the latest in the channel). Then, for the tool: (1) The pin is installed (R-T12): use it. (2) An installed release is known to work for the tool (R-T13): use it. Known to work is a local pass of the closure in `compat.db` (rank 1), or, with a registry and not `--offline`, a registry pass for the app hash on the host target from `GET /v1/artifacts/{hash}/compat` (Registry R-AP4): a run (`bot` or `author`, with the precedence of Resolution 3, R-EF3) that passes, or, with no run, user hints with a pass count and no fail or crash count (Design Q696, Q698). A release with a local fail or crash of the tool (a check or a build, any target; not a hang) is not known to work, whatever the registry says. The candidates of step 2 are the releases with a local pass, then those with a registry pass, each group in the order of R-T17; the request is sent only when no installed release has a local pass and at least one is installed. Talon builds with the first candidate; on a fail, with the next; when none is left, step 2 found nothing. Users who share send these facts (R-SH3, the build of a tool app), so the registry holds tool compatibility as it does for packages. A registry pass only selects the compiler: the build is the proof, and its result is a fact (R-T21). With `direct`, or when the request fails, only rank 1 counts, with no stop. More than one: the order of R-T17. (3) Try the other installed releases, as R-T17 to R-T19 say. In interactive mode, step 3 runs only when the user picks option 2 of R-NI8 (Design Q696): no build runs before the answer. Option 2 names and tries only the installed releases with no local fail of the tool, so a release that failed in step 2 is not tried again (Design Q698). The same holds for `--roc installed` and for step 3 in non-interactive mode. A local fail here is a `fail` or a `crash` (Resolution 4, R-RC1 to R-RC4). A hang (R-RC3) does not exclude a release, because a slow or busy machine can cause it. `tool update`: when its step 2 build fails, the tool goes to step 4 under R-NI17 (interactive: the R-NI17 prompt for that tool; non-interactive: R-T16). In non-interactive mode it runs as R-T16 says. The selected compiler, when it is installed, is tried first, then the others in the order of R-T17. The selected compiler is the one that ranks 2, 6 and 7 of Resolution 13 give (a tool has no project ranks). A `roc` on `PATH` counts when its id is a nightly tag or a release (R-SO10). A local build (`link-*`, `copy-*`, `git-*`, or a `PATH` `roc` with another id, R-SO11) is never tried: the build id of a tool needs a compiler that Talon can download again (R-T5, R-T7), and R-NS6 says that a local build is not a candidate. Each pass and fail is a fact (R-T21). The first pass builds the tool. (4) Only when no installed release works: download the pin (R-T15, R-T20), under the consent rules R-DL1 to R-DL6, with the prompt R-NI8 (options 1 and 3). A release that steps 1 to 3 use is not a download. `--roc pinned` skips step 3. `--roc installed` answers the try only and ends after step 3. When no installed release works, an interactive person sees the prompt of R-T20 (options 1 and 3), because the flag is no consent for a download (R-NM10). With no person, Talon stops with exit code 13 (R-T16). In non-interactive mode step 3 runs too, and step 4 follows R-T16. The compiler of step 4 becomes `default-roc` only when none is set (Resolution 13, R-SO24), and then the prompt adds the line `It becomes the default compiler.` (a proposal, R-OUT2). A release of steps 1 to 3 is not a download. `tool update`: the plan builds nothing (R-T25), so it applies steps 1, 2 and 4, and not step 3 (the user, 2026-10-26). Step 2 only reads facts, so the plan keeps it: a new release that has evidence needs no download. `tool rebuild` has no choice: it uses the compiler of the build id (R-T7, R-NI17). |

The prompt:

```text
owner/app 1.4.0 was tested with compiler release nightly-2026-10-09-258ab27. It is not installed.

  1) Download nightly-2026-10-09-258ab27 (70 MB)    [default]
  2) Try the installed compilers: 0.1.0, nightly-2026-11-13-03dce41
  3) Cancel
```

The prompt shows only what the user needs to decide: why it asks, the cost of the download (the size of the archive, which the release list gives), and, after a try, the first error line of each installed release (R-T20). Option 2 (try the installed releases, R-T30 step 3) is in the prompt when an installed release has no local fail of the tool; after option 2 found no release that works, the prompt of R-T20 has options 1 and 3 only (Design Q696, Q698). The download is the default because the user runs the binary, and the author tested only the output of the pinned release.

The try of the installed releases (R-T30 step 3), inside Talon:

| # | Step | Behavior |
| --- | --- | --- |
| R-T17 | Order | Releases in the same epoch as the pin first (Resolution 4, R-EP4: no result changed inside an epoch), then newer before older |
| R-T18 | Each release | `roc check` on the app, with `probe.timeout`. On a fail, go to the next release. |
| R-T19 | First pass | `roc build` with that release. On a fail, go to the next release. |
| R-T20 | All fail | Show the prompt with options 1 and 3 and a list of each release with the first error line. The try ran once, so the prompt cannot loop. Option 3 stops with exit code 13. |
| R-T21 | Record | Each pass and fail of the try goes in `compat.db`, and so does the build with a compiler that a registry pass selected (R-T30 step 2, Design Q696). The next install of this closure finds the evidence and shows no prompt. A normal build with the pin or with a release that has a local pass records no fact. |

| # | Rule | Reason |
| --- | --- | --- |
| R-T1 | Build from the app header as it is (hashes and `roc:` pin). Do not resolve again. `--resolve` allows a new resolution. | The header is the lock (G1). A new resolution can select packages that the author did not test. |
| R-T2 | Only an app whose platform makes a native executable can be installed. | A `package` has no entry point. A wasm platform, such as `cloudflare-workers`, makes no CLI. |
| R-T3 | Binaries go in `$XDG_DATA_HOME/talon/bin/` (else `~/.local/share/talon/bin/`), not in the cache. The bin dir `~/.local/bin/` gets a hard link or a copy of each (R-ST7, R-ST9). The final step of an install (move the binary, the bin dir entry, `tools.json`) runs under the lock of `tools.json` (R-CC6). | The cache has a 30-day expiry and GC (6.3). A cleanup must not delete a tool. |
| R-T4 | `$XDG_DATA_HOME/talon/tools.json` records, for each tool: source, build id (hashes, nightly, target), binary sha256, run-time libraries (R-T8), install time, and the sha256 of each bin dir entry that Talon made (`bin`, R-ST11). `bin` is a new field, so `format` does not change (R-TF2). The sha256 identifies the installed file only. Talon does not compare it with the sha256 of another build. | `tln tool ls`, `update` and `rebuild` read it. A build of the same build id can give other bytes: a build on a warm cache differs from a build on an empty cache (Q18). |
| R-T5 | A tool does not keep its nightly. GC (6.3) can remove the nightly after the build. | The binary does not need it. A rebuild installs it again. |
| R-T6 | A download follows the consent rules R-DL1 to R-DL6 (6.2). `--roc pinned` also counts as consent for the pinned download. An installed release is used without a prompt only when evidence supports it, or when its try passed (R-T30). | No surprise download of 228 MB, and no silent build with a release that nobody tested. |
| R-T7 | `tln tool rebuild` builds again from the manifest, with the same build id. | Repair after an OS upgrade breaks a dynamic link (R-T8). |
| R-T8 | Talon builds a tool with no `--target`, and with `--no-cache` (Resolution 4, R-LD8). roc then uses the musl target of the platform, else its glibc target. For a glibc build, `tools.json` records the libraries in the ELF `NEEDED` list, and `tln tool ls` shows them. | A musl build is static and has no run-time dependency. A glibc build needs system libraries: roc-ray needs `libX11.so.6` (Q16). |
| R-T9 | `min-release-age` (Resolution 2, R-C7) applies to the release that `tln tool install`, `tln x` and `tln tool update` select: with no selector, `@latest`, a range or a series. `tln tool update talon` is one of them (6.5, R-S2). A release of a repository that `min-release-age-exclude` names (Resolution 2, R-C11 to R-C16) is not hidden by the age; the pattern compares `owner/repo` of the tool, and `roc-talon/talon` for Talon. An exact version is a release that the user names: Talon installs it and prints its age. The install scripts make no API call, so they do not know the release time and do not apply it: `install.sh` with no `--version` installs the newest release. | A compromised maintainer account can push a release. The age gives others time to find it (Design 8). |
| R-T10 | The source of a release is its app bundle: the one `<hash>.tar.zst` asset (7.3, R-DI4) whose header has the kind `app` (R-DI7). Talon checks the hash and extracts it as a package (7.1). A release with no app bundle is not a candidate. When no release of the repo is a candidate (the repo has no release, or no release has an app bundle), `tln tool install` and `tln x` stop with exit code 2. The error names `--git owner/app@<tag>` with the newest release tag, or `--git owner/app@<default branch>` when the repo has no release. Talon does not start a source build by itself (section 2, selector rule 3). A git ref uses the source archive (6.6, R-R3). | The same form as `roc install <name> <bundle URL>` and `roc run <bundle URL>` (Design 2). The hash fixes the source, as for a package. |

R-T22: Prebuilt binaries: a release can attach a binary for each target, as `cargo-binstall` expects. Then an install needs no compiler release, and the source build is the fallback. P1 builds this path for Talon itself (6.5). Prebuilt binaries of other global tools are P3 (Design 7, Q38): Talon uses one only when it has a GitHub artifact attestation from a workflow of the same repository at the release tag, with the asset name and the check of the project tools (R-PT17, R-PT20). Before P3, `tln tool install` builds other tools from source. Project tools use prebuilt binaries with a lock in `talon.toml` from P1 (R-PT17 to R-PT25, Design R-PH3, Q135).

Tools from a git ref (section 2):

| # | Command | Effect |
| --- | --- | --- |
| R-T23 | `tln tool install --git owner/app@main` | Get the commit as a source archive (6.6, R-R3, R-R7), read `main.roc`, then build as above. `--path apps/cli` selects an app in a subdirectory. `tools.json` records the commit and the ref that the user typed. |
| R-T24 | `tln tool update app` | Installed from a branch: build the new head. From a commit: no change, and Talon prints `pinned to commit dd03c09e`. The ref that the user typed decides: 7 or more hex digits are a commit (R-SL10), also when a branch has that name. From a release: the newest release, selected as `tln tool install app@latest` does (R-B2). The build is always new: `update` takes over no `x` cache entry (R-B4), which waits for GC. |
| R-T25 | `tln tool update` with no name | Updates each tool with the rule of its source (row above). One prompt covers the downloads of all tools (R-DL1): prompt R-NI17, which `tln tool rebuild` shares. A failure of the plan builds nothing. A failure of one build stops the command, and the tools that were done stay updated, because each tool is its own write. |
| R-T26 | `tln tool install foo` when foo is installed | With no selector, or with a selector that the installed version satisfies (R-B1, R-B2): no build. Talon prints `foo 1.2.0 is installed`. Else it builds and replaces the tool. |
| R-T27 | `tln tool install owner/app` | One install for each name. It replaces a git install of the same tool. |
| R-T28 | Binary name clash | When a second tool has the same binary name, the install stops. `--as <name>` sets another name. |

Project dependencies from git are out of scope. A header holds only hash URLs (R-H3), so use `[patch]` (Resolution 7) or a path entry.

#### Run once: `tln x`

`tln x owner/app [-- args]` builds a Roc app and runs it once. It is the same build as `tln tool install`, with a different place for the binary.

| # | Rule | Reason |
| --- | --- | --- |
| R-X1 | Compiler choice, R-T1 (no new resolution, `--resolve` allows it), R-T6 and the R-DL1 to R-DL6 consent rules are the same as for `tln tool install`. The compiler release selection table and the prompt above apply, and R-T30. `--roc pinned`, `--roc installed` and `--yes` work the same. | One build path. One set of consent rules. |
| R-X2 | Talon keeps the built binary and its manifest in `talon/x/<build digest>/` (6.1). The digest is a hash of the build id. A later run reuses an installed tool or this cache entry, with the rules of "Build reuse" below. | A repeat run is fast, as with `bunx`. |
| R-X3 | Talon puts nothing on `PATH`, writes nothing in the bin dir (R-T3) and writes nothing in `tools.json` (R-T4). A run of an installed tool uses the tool binary in place, with no copy (R-B5). | `x` leaves no install behind. |
| R-X4 | `tln x` runs the output. Probes do not (R-P1). Talon prints the platform URL and hash before the build. It does not ask again before the run: the user named the app. The app runs in place of `tln` (Design 6.2, R-HF6), so the exit code of `tln x` is the exit code of the app (R-E1). | The run is the purpose of the command. |
| R-X5 | `tln cache gc` and `tln cache clean` (6.3) can remove the binary. The next run builds it again. | The cache is not a store (R-T3). |

In a project, `tln x <key>` and `tln x owner/app` with no selector run the project tool of `[tools]` (R-PT11 below). The rules above apply outside a project, and to `tln x owner/app@<sel>`.

#### Build reuse between `tln x` and `tln tool install`

A build of an app is expensive: a `roc build --opt`, and maybe a compiler download. So Talon reuses a build that is already on this machine. Each binary has one owner at a time: the `x` cache or the tool list. Talon moves a binary between them. It never keeps two copies, except in one case of R-B4: an entry that a project tool uses.

R-B9: Each `tln x` cache entry has a manifest, with the same fields as a `tools.json` entry (R-T4): full name, source kind (release, or the commit and ref of a git build), version, build id, binary sha256, last run. The manifest also holds the hash of the app bundle that the build used (R-T10), so that a project tool finds the entry by its `url` (R-PT9).

R-B10: Talon finds a reusable build by its manifest, not by its build id. A build matches a request when all of these are equal:

| Field | Must be equal | Reason |
| --- | --- | --- |
| Full name (host and owner/repo, Design 4.1) | Yes | `alice/foo` and `bob/foo` are different programs with the same binary name |
| Source kind | Yes | A git build from `tln x --git owner/app@main` does not satisfy a release request, and the reverse |
| Target | Yes | The binary must run on this machine |
| Version | Only if the selector asks for it (R-B2) | The user did not ask for a new build when a newer version exists |
| Nightly | No | `tools.json` records the real build id, so `tln tool rebuild` (R-T7) builds the same thing again |
| Binary | The entry dir holds the file that the manifest names | A stop between the move of the binary and the delete of the entry leaves a manifest and no binary. Such an entry is no match, and the next build replaces it. |

| # | Rule | Reason |
| --- | --- | --- |
| R-B1 | With no selector, any matching build is used. When there are more than one, the newest version wins. An installed tool wins over an `x` cache entry of the same version. | No rebuild only because a newer version was released |
| R-B2 | With a selector, a matching build is used only if its version satisfies the selector. `@latest`: the version is the newest release. `@1.3.0`: the version is 1.3.0. A range or series (`@1`, `@^1.2`): the version is the newest release in that range. | The user asked for a version, so an older build is not enough |
| R-B3 | Online, Talon always resolves the request first. It checks that the version of the matching build is not yanked and has no advisory. If it is, Talon does not use the build and builds the newest release that is not yanked. There is no override. With a registry the yank data is on (Design Q629, Q630): a matching build of a yanked release is not used, and Talon builds the newest release that is not yanked. The advisories are P3 and have no note until then (R-AU4). With `direct` there is no yank and advisory data: Talon checks only that the release is still a candidate (R-DI3) and prints the note of R-C6. The note shows only with `direct`, and only when a cached build is reused. A new build takes its release from the list (R-T10, R-DI3), so it skips no check and prints no note. When the matching build is older than the newest release, Talon prints `installed cached 1.2.0 (1.4.0 is available: tln tool install foo@latest)`. | Reuse skips the build, not the safety checks (R-C6, `tln audit`) |
| R-B4 | `tln tool install` takes over a matching `x` cache entry. It moves the binary to the bin dir (R-T3), checks the sha256, writes the `tools.json` entry from the manifest, makes the bin dir entry (R-ST7), and removes the cache entry. If a `rename` is not possible (another filesystem, or a running `.exe` on Windows), it copies, checks the sha256, then deletes the cache entry. When the `[tools]` of a known project (R-PD9) uses the entry (its bundle hash is a `[tools]` URL, R-PT14), Talon copies the binary, checks the sha256, and keeps the cache entry. | One owner, no second copy. The tool now has the lifetime of a tool, not of a cache entry. The exception keeps the build of a project tool, which never runs a global binary (R-PT12). |
| R-B5 | `tln x` with a matching installed tool runs the tool binary in place. It writes no cache entry. | No copy, no build |
| R-B6 | `tln tool rm` deletes the binary. Nothing goes back to the `x` cache. | The user asked for it to go |
| R-B7 | With no network, or with `--offline`, Talon cannot resolve the request or check yanks. A matching `x` cache entry is then offered in a prompt: `foo 1.2.0 is in the cache. It was not checked online for yanks and advisories. Install it? [y/N]` (prompt R-NI9, section 4). In non-interactive mode, Talon stops with exit code 13 (`consent`, section 3). `--allow-unchecked` or `--yes` accepts. With no matching build, the command fails with exit code 15 (`network`). Offline, only a request with no selector, or with an exact version, can match a build: the newest release is not known, so `@latest`, a range or a series match no build. | A build that nobody checked online needs a choice from the user |
| R-B8 | With no network, `tln x` runs a matching installed tool with a note and no prompt. A matching `x` cache entry needs the R-B7 prompt. | The user installed the tool on purpose. A cache entry is only a leftover. |

Lifecycle of one binary:

```text
tln x foo ───────────── build ──▶ x cache entry (manifest + binary)
                                     │
tln tool install foo ── R-B1/R-B2 match ─┴─▶ move to bin dir, write tools.json (R-B4)
                        no match ──────▶ normal build. The old cache entry waits for GC.

tln x foo ───────────── installed tool matches ──▶ run it in place (R-B5)
tln tool rm foo ─────── binary deleted, nothing goes back to the cache (R-B6)
offline install ─────── match? prompt, "not checked online" (R-B7). Non-interactive: exit 13.
```

#### Project tools: `[tools]`

A project tool is a tool app that a project pins in `[tools]` of its `talon.toml`, with a range (`ref`) and the locked release URL (`url`). `tln run` and `tln x` run the project version before a global one. Prior art: Go 1.24 `tool` lines in `go.mod`, `uv tool run` with a version. Phase P1 (Design 7, R-PH3). Source: `research/talon-scripts/` 6.2.

```toml
# talon.toml (the root file of a workspace, or the file of a standalone project)
[tools]
roc-cfw = { ref = "Karakatiza666/roc-cloudflare-workers-cli@^1", url = "https://github.com/Karakatiza666/roc-cloudflare-workers-cli/releases/download/1.0.3/<hash>.tar.zst", bin = { x64mac = "<sha256>", x64musl = "<sha256>" } }
```

`bin` is optional: the sha256 of each prebuilt binary that the lock-time check passed, or `false` for no prebuilt binary (R-PT17 to R-PT25).

A tool is an app, so it cannot be an entry of the project header (Resolution 2, R-C4: an `app` release is never a candidate, and an unused header entry joins MVS, Design 2). So the lock of a tool is the `url` next to its intent (`ref`). This is the only lock value in `talon.toml` (Design G1, G2). There is no lock file.

```text
[tools] key ──ref──▶ intent: owner/app + range       (the human writes it, or tln add --tool)
            └─url──▶ lock: release URL + hash          (Talon writes it; the tool's own header locks its closure and roc:)
```

| # | Rule |
| --- | --- |
| R-PT1 | `[tools]` is a table of `talon.toml`. A key is the name of the program in a step: `[a-z0-9][a-z0-9._-]*`. A key that has the form of a file name (`x.roc`) is a tool key: in a step it is a tool (R-RUN3). A value is an inline table with `ref` (required: a ref of section 2, `owner/app` and a selector; no selector is `@latest`, as R-T26) and `url` (a release URL of Design 4.1 with a version and a hash, Design 4.2, R-H3), and the optional `bin` (the hashes of the prebuilt binaries of that release, or `false`, R-PT18, R-PT25). Another form gives exit code 19. |
| R-PT2 | Where: a standalone project has `[tools]` in its own `talon.toml` (R-PD6). In a workspace, only the root `talon.toml` has `[tools]` (Design 4.4, R-WS5, as `[toolchain]`). A `[tools]` table in another file of the workspace gives exit code 19. So a workspace has one version of each tool, as it has one nightly (R-WS4). The `talon.toml` of a standalone project (R-PD5, R-PD6, Design 4.4 R-WS5) is its own root, also inside a workspace directory: its `[tools]` is allowed, and its steps use it (R-RUN3). |
| R-PT3 | `tln add --tool owner/app[@sel] [--as <key>]` selects a release (R-PT4), builds it (R-PT6), and only then writes the entry: `ref` with the selector, or `^<version>` when there is none (as Design 4.3, R-I4), and `url`. Talon creates `talon.toml` when it is missing. The default key is the binary name of the app (R-T28 form). A key that exists gives exit code 2 unless the `ref` names the same app: then the command acts as `tln update <key>`, and it keeps `bin = false` (R-PT25, Design Q230) and each subkey that Talon does not know (Design Q607). `tln remove --tool <key>` removes the entry. `--tool` takes no project resolve flag except `--snapshot`, `--dry-run` and `--allow-downloads` (R-FL7). |
| R-PT4 | Selection of a release, in `add --tool`, `update`, `upgrade` and `install` of an entry with no `url`: the rules of `tln tool install` for one release: candidates of R-T10 (one app bundle), R-DI3 (no draft, no prerelease), `min-release-age` (R-T9, Resolution 2, R-C7, with `min-release-age-exclude`, R-C15) for a range, no yanked release (R-B3), and `--snapshot` (Resolution 11). The newest candidate in the range wins. A tool is not a variable of the project resolve: its closure, its platform and its nightly come from its own header (R-T1), and no probe runs against the project. |
| R-PT5 | Which commands move a `url`. `tln update` and `tln upgrade` with no names move each tool, as each header entry: `update` inside the `ref` range, `upgrade` to the newest release, with the `ref` range changed to match (Resolution 10, R-UP5). With names, a name that is a `[tools]` key moves that tool. A name that is a header alias and a `[tools]` key gives exit code 2 and names `--tool` (as Design 4.4, R-WS8). With `--tool`, each name of `update` and `upgrade` is a `[tools]` key. With `--tool` and no names, `update` and `upgrade` move only the tools, and no header entry. `tln install` with no names writes the `url` of an entry that has only `ref` (as Design 4.3, R-I5). As in R-PT3, Talon builds the new release (R-PT6) before it writes the `url`. No other command writes `url`. A hand edit of `url` is accepted, as a hand edit of the header (Design 4.1, R-ID7). A selector on a tool key (`update foo@^2`) stops with exit code 2 and names `tln add --tool owner/app@<sel>`, which changes the `ref` (R-PT3). With `--json`, `install`, `update` and `upgrade` that move, lock or build a tool give `data.tools`: one row for each tool, with `key`, `name`, `action`, `ref`, `url`, `version`, `previous`, `file`, `built` and `would_build`, as the `--tool` commands (a proposal, R-OUT2). |
| R-PT6 | Build. When `bin` has the host target, Talon uses the prebuilt binary and does not build (R-PT21). Else a project tool builds with the path of `tln x` (R-X1, R-T1, R-T8, R-T12 to R-T21) from its app bundle at `url`. The hash of the bundle is checked (7.1, R-FE2). Talon prints the platform URL and hash before the build (Design 8, R-SE8). The binary goes in `talon/x/<build digest>/` with its manifest (R-X2, R-B9), and the manifest also holds the bundle hash. `tln install` (with or without `--frozen`) gets each tool that has no binary (the prebuilt binary of R-PT21, else a build), after the fetch of the closure. So a CI job that runs `tln install --frozen` runs no build in `tln run`. |
| R-PT7 | `--frozen` (Resolution 12, R-LF1). `tln install --frozen` fails with exit code 14 when an entry has no `url`, or when the version of `url` is not in the range of `ref`, or when the app of `url` is not the app of `ref` (its group, Design 4.1). It makes no index call (7.3, R-DI1): it downloads the binary of `bin` for the host target (R-PT21), else it fetches the bundle at `url` and builds. A host target with no hash in `bin` is no failure: the tool builds from source, also when the release has a binary for it, because `--frozen` reads no release list. `--frozen` never writes `bin`. So it does not see a yank (R-AU6). |
| R-PT8 | No online check at run time. A run of a project tool (R-PT9, R-PT11) uses the `url` as the lock, as a build uses the header: no resolve, no yank check, no R-B3 request and no R-B7 prompt. Reason: the project chose the hash, as it chose the header hashes. A cache entry is not a leftover here. Yanks and advisories of tool URLs are findings of `tln audit` (R-AU1 to R-AU12: the `[tools]` URLs join the list of hashes) and rows of `tln outdated` (R-CM6). |
| R-PT9 | `tln run`: a step whose first word is a `[tools]` key (R-RUN3) runs the binary of that `url`. Talon finds it in this order: (1) a `talon/x/` entry with the same bundle hash and target (R-B9), and for a prebuilt entry also the sha256 of `bin` and the permission of R-PT25 (R-PT22); (2) else the prebuilt binary of `bin` for the host target (R-PT21); (3) else Talon builds it (R-PT6) and then runs it. A project tool never runs the binary of a global tool (R-PT12). `tln run` and `tln x <key>` do not write `last_run` of the `x` entry of a project tool: GC keeps it through the project (R-PT14). A build in `tln run` follows the consent rules R-DL1 to R-DL6 (R-DL7 names `run`): a compiler download is a required download (R-DL2). In non-interactive mode it needs `TALON_AUTO_INSTALL=yes`, else exit code 13. |
| R-PT10 | Talon adds no directory to `PATH` (R-RUN3). A program that a step starts does not find a project tool by its key. A step that needs it in a child names it as a step of its own. |
| R-PT11 | `tln x <key> [-- args]`, in a directory where the walk of R-RUN12 finds a `talon.toml` whose `[tools]` table (the table of R-RUN3: the workspace root, or the file of a standalone project) has that key, runs the project tool as R-PT9. `tln x owner/app` with no selector, when a `[tools]` entry has the same app (group), also runs the project version, and prints `project tool <key> <version> (talon.toml)`. `tln x owner/app@<sel>` with a selector keeps the rules of R-X1 to R-X5: the user asked for a version. Outside a project, `tln x` is as before. When the nearest `talon.toml` has no such key or app, the run is as outside a project: it records no project file (R-PD9) and prints no R-TF4 warning. A failure of the walk (a `talon.toml` that is not valid, R-TF4, R-TF5) stops the command, also for an app that no project tool names. `--roc` and `--allow-unchecked` have no effect on a project tool (its pin and its `url` are the lock, R-PT8), so they stop the command with exit code 2. App names compare as text, with case, as groups do (Design 4.1, R-ID2). |
| R-PT12 | Global and project tools are independent. `tln tool install`, `update`, `rebuild` and `rm` never read or write `[tools]`. `tln add --tool` and `tln update` never change `tools.json`. A project tool never runs the binary of a global tool, also when the bundle hash is equal: its builds are only in `talon/x/` (R-B9), and no data of a project tool goes in `tools.json`. A global tool does not change what a step runs: inside `tln run`, the project version wins. Outside `tln run` and `tln x`, a shell finds the global tool on `PATH` (R-T3), not the project version. |
| R-PT13 | `tln tool install` of a `talon/x/` entry that a project tool also uses: R-B4 copies the binary to the bin dir and keeps the entry, so the project tool keeps its build (R-PT9). `tln tool rm` deletes only the global copy (R-B6). |
| R-PT14 | GC (6.3). R-GC7 keeps a `talon/x/` entry whose bundle hash is a `[tools]` URL of a known project (R-PD9, which `tln run` and `tln x <key>` also update) that was used in the GC age, also when no `tln x` run used the entry. R-GC4 keeps the extracted bundle `packages/<hash>/` of such a URL in the same way. GC reads the `talon.toml` of each known project file, and each known `talon.toml` entry, again when it runs (as R-PD12). For a member file, GC takes the `[tools]` of the first `talon.toml` above it that has `[workspace]` (R-PT2), and else of the file system root walk; it can keep more than a strict reading needs, and never less. `tln cache clean` removes them (R-GC12, R-GC13): the next run builds again. |
| R-PT15 | `--offline` (R-FL3): a run needs the binary or the cache. A prebuilt binary is a download, so `--offline` skips step 2 of R-PT9. With no binary, Talon builds from `packages/<hash>/` and an installed compiler. With neither, exit code 15. |
| R-PT16 | A tool of `[tools]` must be an app with a native platform (R-T2). Talon checks the platform header of the bundle before the build. A wasm platform gives exit code 2. |

| Case | Network | Prompt | Exit code |
| --- | --- | --- | --- |
| `tln run` with the binary present | None | None | The code of the step |
| `tln run` with no binary, bundle and compiler in cache | None | None | The code of the step |
| `tln run` with no binary, compiler missing, interactive | Bundle, compiler | R-NI5 (required download) | 13 on No |
| Same, CI with `TALON_AUTO_INSTALL=yes` | Bundle, compiler | None | The code of the step |
| `tln run` with no `talon/x/` entry, `bin` has the host target | The binary only | None | The code of the step |
| `tln install --frozen` with an entry with no `url` | None | None | 14 |
| `--offline` with no binary and no cache | None | None | 15 |

#### Prebuilt binaries of project tools

A cold build of a project tool downloads a compiler release and the closure of the tool (the platform included), and runs `roc build --opt`. For roc-cfw (a basic-cli app) a cold `tln add --tool` took 25.8 s (cloudflare-workers report E8, 2026-11-02). A release can attach a prebuilt binary for each target. Then a machine with the lock needs no compiler and no closure. The source build stays: it is the fallback for each target that has no usable binary. Prior art: `cargo-binstall`, and the release of Talon itself (6.5).

The trust model has two steps:

```text
lock time (add --tool, update, upgrade, install of a new url)      use time (run, x <key>, install, install --frozen)
  release list: <hash>-<target> assets + GitHub digest               bin.<host target> in talon.toml?
  download each binary, sha256 = digest                                yes: download <hash>-<target>, sha256 = bin value
  gh attestation verify: bundle and binary,                                 no attestation check, no index call
    same repo, same tag, same commit, same workflow                    no: build from source (R-PT6)
  write bin = { <target> = "<sha256>", ... } next to url
```

The person who writes the lock checks the attestation once. Each later machine checks only the sha256 in `talon.toml`, as a build checks the header hashes (R-PT8): the project chose the hash. So a CI job needs no `gh`.

| # | Rule |
| --- | --- |
| R-PT17 | What a release gives. A prebuilt binary of the app bundle `<hash>.tar.zst` (R-T10) is the asset `<hash>-<target>` of the same release, and `<hash>-<target>.exe` for `x64win`. `<hash>` is the text of the bundle name without `.tar.zst` (Design 4.1, R-ID5). `<target>` is one of the 5 targets of R-HF10: `x64musl`, `arm64musl`, `x64mac`, `arm64mac`, `x64win`. Example: `https://github.com/Karakatiza666/roc-cloudflare-workers-cli/releases/download/1.0.3/<hash>-x64musl`. Reasons: Talon makes the asset URL from `url` with no API call (`--frozen`, `tln run`); the name ties the binary to one bundle, also in a release with more than one app; and Talon needs no binary name (the default binary name is open, R-T28). The release also has a GitHub artifact attestation (`actions/attest-build-provenance`) whose subjects are the bundle `<hash>.tar.zst` and each binary, made by a workflow of the same repository on a GitHub-hosted runner, at the ref `refs/tags/<tag>` of `url`. One attestation for all subjects, or one for each subject, both work (R-PT20). Talon reads no checksum file: it computes the sha256 itself (R-PT20). A `SHA256SUMS` or `sha256sums.txt` asset is allowed and Talon does not read it. A Linux binary is static musl (Design Q16); Talon uses no glibc binary. |
| R-PT18 | The `bin` key of a `[tools]` entry: an inline table, or `false` (R-PT25). A key of the table is a target of R-PT17. A value is the sha256 of that binary: 64 lower case hex digits, with no prefix (the form of `tools.json`, R-T4, and of the Zig index, R-D2). Example: `bin = { arm64mac = "<64 hex>", arm64musl = "<64 hex>", x64mac = "<64 hex>", x64musl = "<64 hex>", x64win = "<64 hex>" }`. Talon writes the keys in text order. An empty table is valid: Talon checked, and no target passed. The value `false` is valid too: the project uses no prebuilt binary of this tool (R-PT25). A key that is not a known target gives a warning and stays (a newer Talon can know the target). It is removed with the whole table at a new `url`. Another value form, or a value that is not a sha256, gives exit code 19 (R-PT1, Design Q607). A `bin` table belongs to the `url` next to it: a hand edit of `url` must remove it (a stale value gives exit code 16 at use time, R-PT21). With no `bin` key, each target builds from source, and the next check can add values (R-PT19). |
| R-PT19 | Which commands write `bin`: the commands that write `url` (R-PT3, R-PT5), at the same write: `add --tool`, `update`, `upgrade`, and `install` of an entry with only `ref`. A new `url` gets a new `bin` table from the check of R-PT20 when step 1 ran and found no asset of R-PT17 (`bin = {}`: Talon checked, and the release has no binary, Design Q239), or when step 2 found a usable `gh` (the targets that pass, also `bin = {}` when the bundle or each binary fails, steps 3 to 5). A new `url` gets no `bin` key when the check does not run or stops at step 2: a `url` that is not on `github.com` (step 1, Q234), no usable `gh` while step 1 found an asset (step 2), or `tool-binaries = false` (R-PT25): the old table belongs to the old `url`, so Talon removes it. No command writes, changes or removes `bin = false`, also at a new `url` (R-PT25). `update` and `upgrade` of a tool whose `url` stays check each target that has no value in `bin` (also when `bin` is missing), and add a value for each target that passes. They never change or remove a value that is there. So a binary that the release attaches later (a release whose binaries come after the bundle, or a target that failed and was built again) gets its hash at the next `tln update`. `install` of an entry with `url`, `install --frozen`, `run`, `x` and `--dry-run` never write `bin`. `--dry-run` runs only step 1 of R-PT20: it downloads no binary, runs no `gh` and writes nothing in `talon/x/`. With `--json`, its rows give `would_check`: the targets that have an asset of R-PT17 and no value in `bin` (a proposal, R-OUT2, Design Q233). A write of an entry keeps each subkey that Talon does not know (Design Q607). |
| R-PT20 | The check, at the time of R-PT19, when R-PT25 allows binaries for the entry. The steps run in this order, so that no file is downloaded that the check cannot use (Design Q231, Q232). (1) The release list (`direct`: the R-DI2 list that the command already read for R-PT4, with no other call; with a registry: the one call `GET https://api.github.com/repos/<owner>/<repo>/releases/tags/<tag>`, because the registry records no binaries, Q38) has the asset name of R-PT17 for a target, with a `digest` (`sha256:<hex>`). A target with no such asset gets no value and no note (the release has no binary for it). When no target has an asset, the check ends here, with no note. A `url` that is not on `github.com` (Design 4.1) has no release list and no GitHub attestation: the check does not run, with no note, and a new `url` gets no `bin` key, as with no `gh` (R-PT19, Design Q234). (2) `gh` is installed, is new enough, and is logged in. New enough means gh 2.68.0 or later: the first version that has all flags of steps 3 and 5 (`gh attestation` is from 2.49.0, `--source-ref` is from 2.68.0; the Ubuntu package 2.46.0 has no `gh attestation`). Talon reads no version text. It runs once for the command `gh attestation verify --repo x/y --source-ref refs/tags/t --deny-self-hosted-runners --format json --help`: exit code 0 means new enough, and any other exit code means too old (an unknown command or flag fails before the help text). Then it runs `gh auth status`, as R-S2. Else: no value for any target, and one note for the command (R-PT23). The GitHub REST call `GET /repos/{owner}/{repo}/attestations/sha256:{digest}` is no replacement for `gh`: it gives the Sigstore bundle, not a verified result (Q133, Q169). Talon does not write the `digest` of step 1 with a warning, as R-S2 does for Talon itself: the digest proves only the upload, and a tool has a source path (Design Q133). Talon has no check without `gh`: a check of the Sigstore bundle from the GitHub attestations API needs ECDSA P-256, X.509 and the Sigstore trust root, which basic-cli does not have (Design R-PL1, Q133). With no usable `gh`, Talon downloads no binary. (3) Talon runs `gh attestation verify <file> --repo <owner>/<repo> --source-ref refs/tags/<tag> --deny-self-hosted-runners --format json` on the bundle archive that it fetched for `url` (7.1). From the JSON, Talon reads for each verified attestation `verificationResult.signature.certificate.sourceRepositoryDigest` (the commit) and `buildSignerURI` (the workflow file and its ref). The verified attestations of the bundle must name one commit and one workflow file. A run that does not exit with 0, or a bundle whose attestations name two or more commits or workflow files, gives no value for any target, downloads no binary, and prints one note for the tool that names the reason (R-PT23, Design Q232, Q235). (4) Talon downloads the asset of each target of step 1 (7.5, up to 8 at the same time, R-DA5) to a temp file, and computes its sha256. A sha256 that is not the digest gives exit code 16, as R-CV4. This is the only exit code 16 of the check. (5) Talon runs the command of step 3 on each binary. A binary passes when one of its verified attestations has the commit and the workflow file of the bundle (step 3). So all targets that pass have the commit of the bundle. A run that does not exit with 0, or a binary with no such attestation, gives no value for that target, and one note for that target with the last stderr line, or with both commits. This includes a file with no attestation, and an attestation from a self-hosted runner: a self-hosted runner is a machine of the owner, so its attestation proves no more than a binary with no attestation (Design Q133). Talon does not run a `gh` command again after a failure, also for a network or rate-limit error: the target builds from source, and the next `tln update` checks it again (R-PT19, Design Q236). A target that passes gets its sha256 in `bin`. The temp file of the host target goes to its `talon/x/` entry (R-PT22), and the other temp files are deleted. Only a failed digest (step 4) stops the command: every other failure leaves the target to the source build, which is the path of today. The field names of steps 3 and 5 are those of `gh` 2.6x; the slice checks them against a real `gh` (`research/`). |
| R-PT21 | Use. The host target is the target of the running `tln` (6.5, R-IS2): on Windows on ARM64 it is `x64win`, and under Rosetta it is `arm64mac`. When R-PT25 allows binaries for the entry, `bin` has a value for it, and step 1 of R-PT9 finds no entry, Talon downloads `<url dir>/<hash>-<target>` (R-PT17) with the adapter (7.5), and computes the sha256. A sha256 that is not the `bin` value gives exit code 16: Talon deletes the file and does not build from source, because a locked asset that changed is an event for the user, as R-CV6. The message names the target, both values and the way on: remove the target from `bin` to build from source. A download error (an HTTP error, 7.5 R-DA7) is no failure: Talon prints a warning and builds from source (R-PT6). Then Talon sets the executable bit (Design 6.2, R-HF2) and writes the entry (R-PT22). No attestation check, no index call, no compiler, no closure fetch, and no prompt: a binary download is not a compiler download, so R-DL1 to R-DL6 do not apply (R-DL7). The check of R-PT16 ran at lock time, so the use reads no bundle. Talon does not run `--version` on the binary: it runs the tool only when a step names it (R-HK1). In `tln install` (also `--frozen`) with more than one tool, an exit code 16 stops the command, as a failed build does (R-T25): the downloads and builds that run are stopped and their temp files removed (R-CC2), and the `talon/x/` entries that are done stay, because each entry is its own write (Design Q238). The value is the lock, and Talon does not check who wrote it: a hand edit or a cloned repository can write any value, with the trust of `url` and `[scripts]` (Design R-SE17, R-SE20). |
| R-PT22 | The cache entry. A prebuilt binary goes in `talon/x/<digest>/`, where the digest is a hash of the bundle hash, the target and the sha256. Its manifest (R-B9) has the source kind `prebuilt`, the full name, the version, the bundle hash, the target, the sha256 and the asset URL, and no build id. Step 1 of R-PT9 uses a prebuilt entry only when R-PT25 allows binaries for the entry and its sha256 is the `bin` value of its target. A source build entry with the same bundle hash and target is also used (it needs no `bin`). When both are there, Talon takes the prebuilt entry: the lock names its bytes, so each machine runs the same binary (Design Q237). The digest is the hash function of R-X2 over the text `prebuilt\n<bundle hash>\n<target>\n<sha256>\n`, so it never equals the digest of a build id. The file in the entry has the name of the file of a source build (R-X2: the repo name, with `.exe` on Windows), not the asset name. The source kind `prebuilt` is not `release` (R-B10), so `tln x owner/app@<sel>` and `tln tool install` never use or take over a prebuilt entry (R-B4): a global tool builds from source until R-T22. GC is as R-PT14 and R-GC7: the bundle hash keeps the entry. |
| R-PT23 | Output (a proposal, R-OUT2). Lock time, on stderr: `roc-cfw 1.0.3: attested binaries for arm64mac, arm64musl, x64mac, x64musl, x64win (commit 1a2b3c4d, .github/workflows/release.yml)`. A target with no value and an asset: `note: roc-cfw 1.0.3 x64win: no valid attestation (<reason>). It builds from source.` A bundle with no valid attestation (R-PT20 step 3), one line for the tool: `note: roc-cfw 1.0.3: the bundle has no valid attestation (<reason>). Each target builds from source.` No `gh`, or not logged in: `note: binaries of roc-cfw 1.0.3 not checked (needs gh, logged in). Each target builds from source. To lock them, run tln update roc-cfw with gh.` (the text of R-S2 with the tool). A `gh` that is too old (R-PT20 step 3): `note: binaries of roc-cfw 1.0.3 not checked (gh is too old, needs 2.68.0 or later). Each target builds from source. To lock them, update gh and run tln update roc-cfw.` Each note is one line on stderr, only when step 1 of R-PT20 found at least one binary asset (a release with no binary prints no note), and once for the command. With `--json`, the note still goes to stderr, and each row of `data.tools` also has `bin_skip` (a proposal, R-OUT2, R-OUT4): `"no-gh"`, `"gh-old"` or `null`. An opt-out (R-PT25) prints no line: the build prints the platform line of R-SE8. Use time, in place of the platform line of R-SE8: `roc-cfw 1.0.3: prebuilt x64musl binary, sha256 <12 hex> (talon.toml)`. A download error: `warning: the x64musl binary of roc-cfw 1.0.3 could not be downloaded (<last line>). Talon builds it from source.` With `--json`, each row of `data.tools` (R-PT5) also has `bin` (the list of targets with a value after the command, or `false` for `bin = false`) and `binary` (`prebuilt`, `built`, or `null` when the command got no binary). |
| R-PT24 | Limits. The check proves that one workflow file of the repository, at one commit and the release tag, made the bundle and the binary on a GitHub-hosted runner (one run, or a run and its re-runs). It does not prove that the binary was compiled from the bytes of the bundle: a build of one build id can give other bytes (Q18), so Talon cannot build again and compare. The workflow file at that commit is public, and a person can read it. A source build stays the stronger path, because the user compiles the host files of the platform (R-SE8). The trust choices are settled (Design Q133 to Q135): with no `gh`, no attestation or a self-hosted runner, the target builds from source (R-PT20); the opt-outs are R-PT25; the phase is P1 for project tools (Design R-PH3), and global tools stay P3 (R-T22). |
| R-PT25 | Opt-out, at two levels. Machine: the `config.toml` key `tool-binaries` (6.1), a boolean, default `true`. Project: `bin = false` in a `[tools]` entry (R-PT18). Talon allows binaries for an entry only when `tool-binaries` is not `false` and `bin` is not `false`. When it does not allow them, Talon downloads no binary of that tool (R-PT21), uses no prebuilt `talon/x/` entry (R-PT9, R-PT22), runs no check (R-PT20) and writes no `bin` value (R-PT19), and each target builds from source (R-PT6, also with `--frozen`, R-PT7). `tool-binaries = false` keeps a `bin` table of a `url` that stays, so the lock of the project does not change for the other machines. A `bin` table never overrides `tool-binaries = false`: this is an exception to R-LY4, as R-C14 is, so a cloned repository cannot turn binaries on for a user that turned them off (Design R-SE20). No flag and no environment variable: a CI job that wants source builds writes the key in its `config.toml`, or the project writes `bin = false`. No command and no template writes either key (as R-SE19). A `tool-binaries` value that is not a boolean gives exit code 19 (R-TF4). Reason for two levels: a user can require source builds on one machine, and a project for all its contributors. Without the project level, the next `tln update` of any contributor writes `bin` again (R-PT19). |

Notes for a release workflow (not rules of Talon, R-PT17 gives the rules): the binaries can come after the bundle. Then for a short time the release has no binary, and a `tln add --tool` in that time writes `bin = {}` or fewer targets, and builds from source; the next `tln update` adds the hashes (R-PT19). `min-release-age` (2 days, R-PT4) makes this rare for a range. A workflow that builds first and then makes the release with all assets in one step (as R-S7 does for Talon) has no such window. A target whose build failed stays out of `bin` until the release has it.

### 6.5 Talon as a tool

Talon manages itself as one more entry in `tools.json`. Only a few rules are different, because a broken `tln` cannot repair itself, and it also breaks the `roc` proxy (6.2).

```text
first install:  curl -fsSL <releases>/latest/download/install.sh | sh             (Linux, macOS)
                irm <releases>/latest/download/install.ps1 | iex                    (Windows)
                  -> download the prebuilt tln for this target, verify it
                  -> put it in the bin dir (R-T3)
                  -> run tln setup: it writes the tools.json entry of tln (source: install script)
later:          tln tool update talon
repair:         curl -fsSL <releases>/latest/download/install.sh | sh -s -- --version 0.3.1
                & ([scriptblock]::Create((irm <releases>/latest/download/install.ps1))) -Version 0.3.1
```

`<releases>` is `https://github.com/roc-talon/talon/releases`. The scripts are in `install/` (Design 6.3), and `install/test.sh` tests them against a fake release. Their structure follows the rocup installers (Design 3).

| # | Rule | Reason |
| --- | --- | --- |
| R-S1 | `install.sh` downloads a prebuilt binary from the GitHub Release assets of Talon. It checks the sha256 from the release, and the attestation when there is one (Design 8). | `install.sh` cannot build from source: that needs a compiler release (228 MB) before the user has `tln`. |
| R-S2 | `tln tool update talon` uses the prebuilt binary. On Windows on ARM64 it takes `tln-x64win.exe`, as `install.ps1` does (R-IS2). It checks the sha256 from `sha256sums.txt` (exit code 16), and the attestation as R-IS3 does: when `gh` is usable (R-IS3), it runs `gh attestation verify <file> --repo roc-talon/talon` on the download before the first use, and a failure is exit code 16. When `gh` is not usable, it prints the note of R-IS3 and the update goes on (Design Q703). `--from-source` builds the tag `v<version>` of the pick (`roc-talon/talon`, the dir `cli`) as in 6.4. It builds also when the pick equals the installed version, and it is up to date only when the entry is a git entry with the same commit. | Same reason as R-S1, and a download is faster |
| R-S3 | An update writes the new binary to a temp file, sets it executable (Design 6.2, R-HF2), runs `tln --version` on it, then does a `rename` over the old one. On Windows, it renames the running `.exe` first (R-ST10). Then it makes the bin dir entries `tln` and `roc` again (R-ST9). The check of `--version` reads the exit code only: the output is not read. It runs for a source build too. A source build reads the `roc` entry once, before the build; an entry that goes during the build gives exit code 18 at the rename. A foreign `tln` in the bin dir (R-ST11) stops the update with exit code 2 before the download. A foreign `roc` is kept with a warning. The entry check runs before the download, and again under the lock of `tools.json` (R-CC6), because the bin dir can change during the download. | A binary that does not start never replaces the working one. A running `.exe` cannot be overwritten. |
| R-S4 | No rollback command, and no copy of the old binary. The repair path is `install.sh --version <v>`. The script runs `tln setup` (R-IS6), which makes the `talon` entry match the repaired binary, so `tln tool update talon` reads the right version. | A broken binary cannot run a rollback command. `install.sh` does not need a working `tln`. |
| R-S5 | `tln tool rm talon` asks what to remove (prompt R-NI10, section 4), then removes it. See "Remove Talon" below. | One namespace for all tools. Removing Talon also removes the proxy, so the user must confirm. |
| R-S6 | The `talon` entry of `tools.json` is Talon itself, not a tool. Its source is `prebuilt` with `version` and `url` (the release asset URL of that version, from `install.sh` or `tln tool update talon`), or `git` with the commit, the ref `v<version>` and the path `cli` (`--from-source`). `tln tool ls` and `tln tool update` with no name do not read it as a tool. `tln tool update talon` reads it. With no entry (Talon came from an older install script), the update works and writes the entry, and the installed version is the version of the running `tln`. The installed version of an entry is the `version` of a prebuilt entry, or the version of the tag ref of a git entry. A lower release is not installed (no downgrade): Talon prints `current`. `tln tool rebuild talon` is not supported: it stops with exit code 2 and names `tln tool update talon --from-source`. A failed `chmod` of the new file is exit code 18 (`environment`). | One entry form, so `tln tool update talon` reads the version that `tln setup` and the install script wrote (R-IS6). |

The release is made by one workflow, `.github/workflows/release.yml`:

| # | Rule |
| --- | --- |
| R-S7 | The workflow runs on a push of a tag `v<X.Y.Z>` only: no branch, no pull request, no schedule, no manual run. The top-level permission is `contents: read`. Job `build`: a matrix of 5 entries (`x64musl` and `arm64musl` on a Linux runner, `x64mac` and `arm64mac` on a macOS runner, `x64win` on a Windows runner: the other systems cannot link, `research/release-targets/`). A guard step fails the job when the tag is not `v` and `Help.version`, the constant in `cli/lib/Help.roc`: a release is a commit that sets it, then the tag. Each job gets the compiler as `ci.yml` does, and runs `roc build cli/main.roc --opt=speed --target=<target>`. Job `publish` (needs `build`, the only job with write rights: `contents: write`, `id-token: write`, `attestations: write`): it runs `install/test.sh` and `install/test.ps1 -Only Parse`, makes `sha256sums.txt`, attests the binaries (`actions/attest-build-provenance`), and runs `gh release create --verify-tag` with the 5 binaries (R-IS2), `sha256sums.txt`, `install.sh` and `install.ps1`. Each action has a pinned version. `ci.yml` runs the install tests on each push and pull request: `install/test.sh` on Linux and macOS, `install/test.ps1` on Windows PowerShell 5.1 and PowerShell 7. (Design Q656) |
| R-S8 | The self-update and uninstall contract is fixed for all releases, as R-CC2 is for temp names: each released `tln` depends on it (Design Q682). Its items: the repository `roc-talon/talon`; release tags `v<X.Y.Z>` that are not drafts or prereleases; the asset names `tln-<target>` (with `.exe` on Windows); `sha256sums.txt` with `<hex> <name>` lines; the attestation that `gh attestation verify --repo roc-talon/talon` reads; a new binary that exits 0 on `--version`; the install path `<data>/bin/tln`; and the profile marker `# talon: added by tln setup` (R-ST4, R-RM8). A release can add an item, and never changes or removes one: for example it keeps publishing `tln-<target>` beside a new asset name, and recognizes the old marker forever. A move of the repository needs GitHub redirects or a last bridge release that still has the old items. |

The install scripts follow these rules:

| # | Rule |
| --- | --- |
| R-IS1 | Two scripts: `install.sh` for Linux and macOS (POSIX `sh`: tested with dash, bash and busybox), and `install.ps1` for Windows (PowerShell 5.1 and later). Each Talon release has both as assets, so `latest/download/install.sh` is the script of the newest release. PowerShell 7 too: both are tested in CI (R-S7). (Design Q656) |
| R-IS2 | A release has one binary for each Roc target: `tln-x64musl`, `tln-arm64musl`, `tln-x64mac`, `tln-arm64mac`, `tln-x64win.exe`, and `sha256sums.txt`. These are the targets of basic-cli (Design 6.2, R-HF10). The Linux binaries are static musl, so one binary works on each distribution (Design Q16). On macOS, a shell under Rosetta gets the arm64 binary. basic-cli has no `arm64win` target, so on Windows on ARM64, `install.ps1` installs `tln-x64win.exe`. Windows 11 on ARM64 runs it by emulation, and Talon then selects `windows_x86_64` compilers (R-CV2), which also run by emulation. Other systems stop with an error that lists the targets. |
| R-IS3 | The script checks the sha256 from `sha256sums.txt` (exit code 16), and the attestation when `gh` is usable (R-S1). Usable means three checks, in this order: `gh` is on `PATH`; the probe `gh attestation verify --repo roc-talon/talon --help` exits with 0 (gh 2.49.0 or later; the Ubuntu 24.04 package 2.46.0 has no `gh attestation` and fails); `gh auth status` exits with 0. The probe runs once and reads no output, as R-PT20 step 2 (Design Q169). When `gh` is usable, `gh attestation verify <file> --repo roc-talon/talon` runs on the download, and a run that does not exit with 0 is exit code 16. When `gh` is not usable, the script prints one note line (where the old note went), `note: attestation not checked (needs gh 2.49.0 or later, logged in)`, and the install goes on. The note does not name the found version or which check failed: the script reads no version text (Design Q703). It uses `latest/download/` URLs, so it needs no GitHub API call and no token. |
| R-IS4 | The script asks no question of its own (Design Q694; the prompt R-NI15 is removed). The command names the install. The prompts are those of `tln setup` (R-NI14, R-NI16), with `/dev/tty` (R-IS6). `--yes` (`-Yes`) and `TALON_YES=1` are still accepted, and the script gives `--yes` to `tln setup`. `TALON_YES=1` is the only way under `irm \| iex`. |
| R-IS5 | The download goes to a temp file in the bin dir. The script runs `--version` on it, then renames it over the old binary (R-S3). On Windows it first renames the old `tln.exe` to `tln.<16hex>.del` (R-ST10). A failed check keeps the old binary and leaves no temp file. When stderr is a terminal, the download of `tln` shows the progress bar of the downloader (`curl -#`; Design Q699). `install.ps1` shows the bar of `Invoke-WebRequest` on PowerShell 7 and later only: on Windows PowerShell 5.1 that bar makes the download slow, so it stays off (Design Q700). |
| R-IS6 | After the `--version` check of R-IS5 and before its rename, the script runs the new binary (the temp file) with a read check of the data files: `tln setup --check`. It reads `tools.json`, `share.json` and `projects.json` with the readers of R-TF3, and only `PRAGMA user_version` of `compat.db`, opened read-only with no WAL switch. It writes nothing, takes no lock and asks nothing. It exits 0 when each file is readable or missing, and exits 19 with the R-TF3 text (with the hint) that names each file with a newer format. The script stops only on 19: another code (2 from an older `tln` that does not know the flag, 18 for a file that it cannot read) does not stop it, and it goes on as before. On 19, the script keeps the old binary, lets the stderr of the check through (it names the files), prints its own 2 lines (TW24 proposal), and exits with 19 (R-IS7). `install.ps1` does the same before the R-ST10 rename of the old `tln.exe`. The R-IS12 path (same sha256, no download, no rename) runs no check (Design Q681, Q687; from Talon 0.0.3). `--check` takes no other flag of `setup`: `--replace-roc` or `--no-modify-path` with it is exit code 2. A file that does not parse gives exit code 19 with the R-TF6 text (no hint), so the script keeps the old binary too; a file that cannot be read (denied, another I/O error, a `compat.db` that does not open) gives exit code 18. When the check finds a fault of each kind, the exit code is 19, because the script stops only on 19 (Design Q688). `--json` is allowed: an error is the error envelope of R-J1 to R-J5 (Design Q688). Then the script runs `tln setup`, with `--yes` and `--no-modify-path` when the user gave them. `tln setup` makes the `talon` entry of `tools.json` match the running `tln`, then applies R-ST1 to R-ST6 and R-ST16 (the first default compiler). The entry matches when its version and its sha256 are those of the running binary. When the entry is missing, or it differs (for example after `install.sh --version <older>`, R-S4), `tln setup` writes the entry again as a prebuilt entry: the version, the release URL of that version, the sha256 of the file in the data bin dir (R-T3), the target and the install time (R-S6). The URL always names the release page of Talon, `<releases>/download/v<version>/<asset>`, also when the script used a mirror (`TALON_DOWNLOAD_BASE`, `TALON_REPO`), because setup does not know the mirror. A machine that has no release target (R-IS2) gets no entry and no error. An entry that matches is not changed. Any other tool entry is not changed. With a terminal, `install.sh` connects `/dev/tty` to `tln setup`, so its prompts (R-NI14, R-NI16) work under `curl \| sh`. |
| R-IS7 | Exit codes as in section 3: 2 for a bad argument, 15 for a download error, 16 for a checksum or attestation error, 1 for the rest. When `tln setup` fails, the script exits with the code of `tln setup`. `install.ps1` under `irm \| iex` runs in the shell of the user, so it throws an error and does not exit: an exit would close that shell. |
| R-IS8 | There is no uninstall script. `tln tool rm talon` removes Talon (R-S5). If `tln` does not start, `install.sh --version <v>` repairs it first (R-S4). |
| R-IS9 | The Worker `talon-install` (`install-site/`) has exactly two routes on the zone `roc-talon.org`: `roc-talon.org/*` and `www.roc-talon.org/*`. It never has `*.roc-talon.org/*`: `registry.roc-talon.org` is a custom domain of `talon-registry` and stays out. The Worker answers in this order: (1) a method that is not `GET` and not `HEAD`: 405 with `Allow: GET, HEAD`, for every host and path. (2) Host `www.roc-talon.org` (http or https, any path): 301 to `https://roc-talon.org<path>`, the query dropped. (3) http on another host: 301 to `https://<same host><path>`, the query dropped. (4) Path exactly `/install.sh` or `/install.ps1`: 302 to `https://github.com/roc-talon/talon/releases/latest/download/<file>`, the query ignored. (5) Path exactly `/`: 302 to `https://github.com/roc-talon/talon`. (6) Any other path: 404. Every answer has `Cache-Control: no-store` and no `Set-Cookie`. A redirect has an empty body. A 404 or 405 has a short text body. The status for http is 301, not 308, because Windows PowerShell 5.1 (.NET Framework `HttpWebRequest`) does not follow 308, and `irm roc-talon.org/install.ps1` with no scheme starts with http. The method change of 301 does not matter, because only `GET` and `HEAD` get a redirect. The Worker never serves a script or a copy of one, so R-IS1, R-S1 and R-IS3 stay. The DNS records do not change. (Design Q674) |
| R-IS10 | R-IN6 stays: a CI file uses the `download/v<version>` URL of GitHub, not the short URL. |
| R-IS11 | A cut `install.sh` runs no command: the body is in a brace group with `main`, so also a script that is cut after the word `main` runs nothing (Design Q646). `install.ps1`: R-IS14. (Design Q656) |
| R-IS12 | `install.sh` and `install.ps1` get `sha256sums.txt` before the binary. When the sha256 of the installed `tln` (`tln.exe` on Windows) in the data bin dir equals the line of the asset and its `tln --version` works, it does not download the binary, and it runs `tln setup`. (Design Q656) |
| R-IS13 | `install.sh` prints a note when `command -v tln` is a file outside the data bin dir and `~/.local/bin`. `install.ps1` prints a note when `Get-Command tln.exe` is a file outside `$Bin` and `~\.local\bin`. (Design Q656) |
| R-IS14 | A cut `install.ps1` runs no command: the whole run is in the function `Install-Talon`, and the last statement is the call `Install-Talon` with no argument. A script that is cut before the call defines the function only. A script that is cut inside the call name is a command-not-found error. A test cuts the script at each statement end and checks that nothing runs. (Design Q656) |

#### Remove Talon

Talon manages more than its own binary. Without Talon, compilers and Talon data are not used, so they are leftovers. Tools still run, because each binary is self-contained (6.4), but nothing can update them.

```text
$ tln tool rm talon
Remove Talon 0.3.1 (tln and the roc proxy)?

Talon also manages:
  tools        3 (foo, bar, baz)                      42 MB   they run without Talon
  compilers    4 nightlies, 1 git build, zig 0.17.0   1.2 GB
  Talon data   index, x cache, compat.db, config     310 MB

The roc command goes with Talon. A kept compiler stays in toolchains/<id>/roc.

  1) Remove Talon, the compilers and the data. Keep the tools.   [default]
  2) Remove Talon and all of the above
  3) Remove Talon only
  4) Cancel
```

| # | Group | Paths (6.1, 6.4) | Option 1 (default) | Option 2 (`--remove-tools`) | Option 3 (`--keep-all`) |
| --- | --- | --- | --- | --- | --- |
| R-RM7 | Talon | The `tln` binary, the `roc` launcher, the `talon` entry of `tools.json` | Removed | Removed | Removed |
| R-RM8 | Tools | Each other tool binary, its link in `~/.local/bin/`, `tools.json`, the `PATH` lines of `tln setup` in each file of R-ST18 for every shell (6.7), with `.zprofile` and `.zshrc` in both `ZDOTDIR` and `HOME`. A file that is empty after the strip is deleted, but never `.bash_profile` or `.bash_login` (Design Q655) | Kept | Removed | Kept |
| R-RM9 | Compilers | `toolchains/<id>/`, `toolchains/zig-<version>/`, and the `compat-<id>/` dir of each removed compiler | Removed | Removed | Kept |
| R-RM10 | Talon data | `talon/` in the cache (index, `x`, `compat.db`, `projects.json`), `config.toml` and `share.json` (6.1) | Removed | Removed | Kept |

| # | Rule |
| --- | --- |
| R-RM1 | Talon never removes what roc owns and uses without Talon: `packages/`, the build caches of compilers that Talon did not install, and the app installs of `roc install` (Design 2). `tln cache clean --all` before the removal removes the first two (6.3). |
| R-RM2 | `tln roc link` entries (`link-<name>`) are links. Talon removes the link and never the target. |
| R-RM3 | The default (option 1) keeps the tools, because they still run without Talon. It removes the compilers and the Talon data, because nothing uses them without Talon. In non-interactive mode (section 4), and with `--json` and no answer flag, Talon uses option 1 with no prompt. `--remove-tools` and `--keep-all` select options 2 and 3 in both modes. `--yes` selects option 1. |
| R-RM4 | `--dry-run` prints the screen of the prompt with the size of each group, and removes nothing. |
| R-RM5 | Talon removes its own binary last, and the bin dir entries `tln` and `roc` with it. On Windows, it renames each running `.exe` (R-ST10). No later `tln` start deletes them, so Talon starts a launcher that ends at once and leaves a process that waits until Talon ends, then deletes them: `cmd.exe /d /c start "" /b <argv>` on Windows (the basic-cli `Cmd.spawn!` is not detached). The Windows launcher and its quoting are checked on the Windows CI job. A rename of a `.del` file that gives `NotFound` is skipped, and any other rename error stops with exit code 18 (the files that were renamed before stay, with no roll back). If the launcher fails, the renamed files stay. A `powershell` that starts and ends with a code other than 0 is exit code 18, as one that is not on `PATH` (R-EC18). A later install of Talon deletes them (R-ST10). |
| R-RM6 | The `roc` launcher always goes with Talon. Talon prints the path of each compiler that stays (option 3), so the user can put one on `PATH`. If `tln setup` moved an old `roc` to `roc.old` (6.7, R-ST2), Talon moves it back. Then `link-system` points to the new place, `roc`, and the printed path is that path. |
| R-RM11 | Three limits. (1) The line that `tln setup` added to the file of `GITHUB_PATH` (R-ST4) stays in option 2: the file of a CI job does not last. (2) Talon removes `talon/` in the cache with no lock: a `tln` that runs at the same time can fail once, and the user must end it first. (3) A tool whose bin dir entry is not Talon's (R-ST11) keeps that entry in option 2, with a warning: the data file is deleted (R-ST6). (4) On Windows, option 2 renames each tool `.exe` to a `.del` file, and the one cleanup of R-RM5 deletes them. A refused rename stops the command with exit code 18, with no roll back: option 2 can leave the compilers removed and Talon installed, and the user runs the command again. |

### 6.6 Compilers from source

| # | Command | Result id |
| --- | --- | --- |
| R-R8 | `tln roc install nightly-2026-10-09-258ab27` | `nightly-2026-10-09-258ab27` |
| R-R9 | `tln roc install --git @main` (short for `roc-lang/roc@main`, see section 2) | `git-<sha8>` |
| R-R10 | `tln roc install --git Karakatiza666/roc@my-branch` | `git-<sha8>`. A fork works the same way. |
| R-R11 | `tln roc install @dd03c09e` | `git-dd03c09e`. A sha needs no `--git`. |
| R-R12 | `tln roc link dev ../roc/zig-out/bin/roc` | `link-dev`. No build, no copy, as `rustup toolchain link`. |
| R-R13 | `tln roc link --copy fix-1 ../roc/zig-out/bin/roc` | `copy-fix-1`. A copy of the binary, as `rocup freeze`. |

| # | Rule | Reason |
| --- | --- | --- |
| R-R1 | The id is `git-<sha8>`. `.talon.json` records the repo URL, the full sha and the ref that the user typed. | A commit sha is unique across forks. 8 characters match the local form `debug-c6dfe61b` of roc (`roc:src/base/roc_version.zig:21-22`). |
| R-R2 | If the commit is the commit of a nightly, Talon builds the ref that the user typed and prints a note, for example `dd03c09e is nightly-2026-10-09-258ab27. tln roc install nightly-2026-10-09-258ab27 downloads it.` It does not prompt (R-NI11 is removed). Talon knows the commit of a nightly from its tag, which ends with 7 or 8 hex digits of the commit: the commit is the commit of that nightly when its sha starts with them. The note is best effort: when the compiler list cannot be read, Talon prints no note and builds. A nightly with no asset for the host is not named. | Same code, and a download is much faster than a build. A script that typed a git ref can expect the id `git-<sha8>`. |
| R-R3 | Talon gets the source as a GitHub archive, not with git: `GET <api>/repos/<owner>/<repo>/tarball/<sha>`, which redirects to `codeload.github.com`. `<api>` is `https://api.github.com`, or `TALON_GITHUB_API` (section 1). Talon finds the commit of `<ref>` first with `GET <api>/repos/<owner>/<repo>/commits/<ref>` and the header `Accept: application/vnd.github.sha`: the answer is the 40 hex digits. The request carries the token of the other GitHub API requests (section 1), and a full sha gets it too, so a wrong sha fails before the build. `--offline` stops there with exit code 15, because the commit cannot be known. The archive has one top dir, `<owner>-<repo>-<sha7>`, which `tar` strips (`--strip-components=1`). It builds with `zig build roc -Doptimize=ReleaseFast -Dcompiler-version=git-<sha8>`, as roc CI does (`roc:.github/workflows/ci_zig.yml:268`). | With no `.git`, roc reports the version `no-git` (`roc:build.zig`, `getCompilerVersionGit`). The flag gives the id instead (Q17). |
| R-R4 | Talon never writes `git-*` or `link-*` into a `roc:` pin. R-H6 keeps the old pin. Probe results for these ids stay local. | roc does not accept a local build as a pin, by design (`roc_version.zig:21-23`). Other users cannot reproduce such a result. A user-channel id is local in the same way (R-CH16). It can go in `[toolchain] roc` of `talon.toml` as `=<id>`, never in a header `roc:` pin (R-CH6, Design Q612). Changed by Design Q708: a build of a header-pinnable user channel in an app project is written as a header pin (R-CH6). `git-*` and `link-*` are never written. |
| R-R5 | Selection uses the same rules as a nightly (Resolution 13): `roc +git-dd03c09e check`, `ROC_TOOLCHAIN=git-dd03c09e`, or `tln roc default --git Karakatiza666/roc@my-branch`. The last command picks the newest installed build of that branch, and stores its full id. "Newest" is the latest `installed_at`; two builds with one time give the id that is later in byte order. A sha selector (`--git @<hex>`) also matches a build whose full sha starts with the hex. With no installed build of that ref, the command stops with exit code 2 and names `tln roc install --git`. Prefixes follow the rules in section 2. | A stored value must not change meaning after a later install |
| R-R6 | When the user installs a branch again, Talon builds the new head as a new id. The old id stays until GC. | An id never changes meaning |
| R-R14 | `--git` takes one operand: `owner/repo@ref` or `@ref` (the form of R-SL13; `@ref` means `roc-lang/roc`). A name with no `@ref`, a name that is not `owner/repo`, or more than one operand stops with exit code 2. Talon does not guess the default branch. A bare word with no `@` is not a sha: `tln roc install deadbeef` names a compiler id. `@` and at least 7 hex digits is a sha (R-SL10). | A source build is expensive and its id is a commit: a guess about the ref would build the wrong code. Details (Design Q624): (1) Upper-case hex (`@DEADBEE`) is a sha. (2) R-R14 covers `tln roc install` and `tln roc default` only; `tln tool install --git` and `tln x --git` follow R-T23 and R-SL13. (3) `--git` with a nightly tag (for example `--git nightly-2026-10-21-5349569`): `--git takes owner/repo@ref or @ref; for a nightly use tln roc install <tag>`; other names keep `'<name>' has no ref: use owner/repo@ref or @ref`. A bad selector in the `tln roc` scope: see R-SL12. |
| R-R15 | `tln roc list` shows the repo and the ref that the user typed for each `git-*` id (R-R1). The text is a proposal (CLI 3, R-OUT2). | Two ids of one branch differ by head, and the ref tells the user which is which (R-R6). |
| R-R7 | GitHub publishes no hash for a source archive. Talon downloads it with `curl` over `https://` only, also after a redirect (7.5, R-DA3), computes its sha256, and records it in `.talon.json` (R-R1), or for a tool in `tools.json` (R-T4). `tar` extracts it into a temp dir (Design 6.2, R-HF5). | The commit sha in the URL names the source. GitHub makes the archive again on request, so its bytes are not fixed, and Talon does not compare the sha256 with an earlier one. The trust is TLS to `github.com`, the same as a `git clone` (Design 8). |

Links and copies of a local build:

| # | Rule | Reason |
| --- | --- | --- |
| R-LK1 | A `link-<name>` follows its target, so a rebuild changes the compiler under the same id. Talon keys the local probe results of a link by the sha256 of the binary, not by the id. | Old evidence must not apply to a new build |
| R-LK2 | `tln roc link --copy <name> <path>` copies the binary (it follows symlinks) into `toolchains/copy-<name>/`. A later rebuild of the source tree does not change it. A name that exists is an error. `--force` replaces it. | A fixed local build to compare against, or to keep while the tree changes |
| R-LK3 | `copy-*` follows R-R4 and R-R5, as `git-*` does: it is never a `roc:` pin, and its probe results stay local | roc does not accept a local build as a pin |
| R-LK4 | A `link-<name>` is not a file system link. `toolchains/link-<name>/.talon.json` records the absolute path of the target, and Talon runs that path. | Same on all systems. A symlink on Windows needs developer mode or admin rights, and a hard link does not follow a rebuild (Design 6.2, R-HF7). |

The commands that select a compiler differ in where they store the choice:

| # | Command | Writes | Scope |
| --- | --- | --- | --- |
| R-CS1 | `tln roc use <ref>` | The `roc:` entry of the app header in the current project (selection priority 3, Resolution 13). In a workspace, each member (Design 4.4). Except for a user channel (R-CH14): then `[toolchain] roc` and `[channels.<name>]` of the root `talon.toml` (Design Q612). | This project |
| R-CS2 | `tln roc default <ref>` | The global default (priority 6) | This user |
| R-CS3 | `tln roc update` | Installs the newest nightly, or the newest build of channel `<name>` with `tln roc update <name>` (R-CH15, Design Q612). Moves the global default to it (R-RU2). | This user |

`tln roc use` follows these rules. It keeps the header as the lock (G1), so it writes no `talon.toml` key and no `.roc-version`, except for a user channel (R-CH14, Design Q612):

| # | Rule |
| --- | --- |
| R-U1 | The ref must be a nightly or a release. `git-*`, `link-*` and `copy-*` ids are an error (R-R4, R-LK3). Talon says to use `tln roc default` or `ROC_TOOLCHAIN`. A user-channel id or `<name>@<selector>` is allowed (R-CH14, Design Q612). |
| R-U2 | A missing nightly follows the consent rules R-DL1 to R-DL6 (6.2). It is a required download (R-DL2). |
| R-U3 | Talon runs the baseline check and the final ladder (Resolution 4) on the current header with that nightly. The baseline runs with the current pin. When that compiler is not installed, it is a required download (R-DL2, prompt R-NI5), in the same prompt as the new nightly (R-DL1). With no pin and no compiler selected, the baseline compiler is the pick of R-SO14 (R-SO23): it is in the same one prompt, it downloads first and becomes the default (R-SO15), and the new compiler downloads second. It writes `roc:` only if there are no new errors (R-H6). It uses a span-based edit (R-H1). |
| R-U4 | `--no-check` is an error for this command: R-H6 allows no pin move without the check. |
| R-U5 | If `talon.toml` has `[toolchain] roc` and the nightly is out of range, or the `nightly` switch is off and the ref is a nightly (Resolution 1, R-NS5), Talon stops and names the range or the switch. It does not edit `talon.toml`. An `=<user id>` or `>=<user id>` pin is replaced, not a stop (R-CH14, Design Q619). |
| R-U6 | A command argument or `ROC_TOOLCHAIN` still has higher priority than the new pin (Resolution 13). Talon prints a note when one of them is set. |

`tln roc update` (alias `tln roc up`) gets the newest compiler release, also when a project does not work with it yet:

| # | Rule |
| --- | --- |
| R-RU1 | Talon finds the newest compiler release online that the `nightly` switch (Resolution 1, R-NS3) and `min-release-age` (R-C7) allow, and installs it. With the defaults, that is the newest nightly that is at least 2 days old. A pattern of `min-release-age-exclude` that matches `roc-lang/nightlies` (R-C15) lifts the age: then it is the newest nightly. The command names the download (R-NI6). If the newest nightly is already installed, Talon prints `nightly-2026-10-13-91fa0c2 is the newest` and does nothing. With a channel name, `tln roc update <name>` installs the newest build of that channel (R-CH15, Design Q612). |
| R-RU2 | Talon moves the global default (Resolution 13, priority 6) to the new compiler when the default is a nightly, a release, a prerelease or is not set, and the new compiler is in the line of the default (or no default is set) and is newer. A prerelease default always moves: it is never the base of "never back" (Design Q671). `tln roc update nightly` or `tln roc update stable` when the default is in the other line: Talon installs the newest compiler of the named line, the default does not move, and a note names `tln roc default <id>`, as R-CH15 (1) (Design Q671). A `git-*`, `link-*` or `copy-*` default does not change. Talon prints a note. With a user-channel default, the default moves only to a build of the same channel (R-CH15, Design Q612). For a user-channel default, see R-CH15 (Design Q619). |
| R-RU3 | Talon runs no check and writes no project file. A project with a `roc:` pin keeps it. A project with no pin selects with priority 4 to 6 (Resolution 13), so it uses the new nightly at once. That can break it. To move a project pin with a check, use `tln upgrade roc` or `tln roc use` (R-RP1). An app that `roc install` installed stays with the old compiler version, so `roc run <name>` does not find it with the new one (6.2, Design 2). For a user channel, see R-CH15 (4) (Design Q619). |
| R-RU4 | Older nightlies stay until GC (6.3). |
| R-RU5 | The hint for a project. `tln roc update` finds the project by the walk of R-PD1 to R-PD6 from the current directory (no `--file`, R-PD16). It records nothing (R-PD9 does not apply: the command still uses no project). Any failure of the walk gives no hint, no warning and no change of the exit code. The pin is the `roc:` pin of the header of the current member (in a workspace; no current member: no hint). A pin that is not the new id: a note that the project stays on its pin, and the command `tln upgrade roc`. No pin, no `ROC_TOOLCHAIN`, no `[toolchain] roc`, no `.roc-version`, and the default now is the new id: a note that the project uses the new compiler at once with no check, and the command `tln roc use <new id>`. Other cases (a pin equal to the new id, another source of Resolution 13 that decides, or the default stays): no note. The note for a pin that is not the id is also printed when the result is `<id> is the newest` (Design Q671). `--json`: the member `project` of `data` (`null`, or `{file, pin, uses}`). Texts: CLI 3 (a proposal, R-OUT2). R-PD16 stays true (Design Q642). |

`tln roc remove <id>` (alias `tln roc rm`) removes one compiler. It never removes a Zig: GC does (R-D2).

| # | Rule |
| --- | --- |
| R-RR1 | If the compiler is the global default, Talon moves the default to the newest installed compiler that the `nightly` switch admits, and prints a note. Only when none is admitted, it moves to the newest installed nightly or release of any kind, so the default stays set (Resolution 13, R-SO24). That default gives exit code 10 at the next use (R-SO19) until the user changes the switch or installs an admitted compiler. With none installed, the default is not set (Resolution 13, R-SO24). A user-channel build counts as a nightly here, and the default moves only inside its channel (R-CH9, R-CH15, Design Q612). A user-channel default with no other installed build of its channel becomes unset, with a note; it never falls back to a nightly (R-CH15, Design Q619). |
| R-RR2 | If a known project (`talon/projects.json`) pins the compiler, Talon prints the projects and removes it. The command names the removal, so there is no prompt. The proxy downloads it again when a project needs it (R-DL1 to R-DL6). |
| R-RR3 | For `link-*`, Talon removes the link and never the target (R-RM2). |

R-D4: Build dependencies. The commit names its Zig version: `minimum_zig_version` in `build.zig.zon` (`roc:build.zig.zon:4`). Zig changes its API between minor versions, so Talon needs the same `major.minor`. A dev value (`0.17.0-dev.31+abc`) has the series of the number before `-dev` (here `0.17`). A `build.zig.zon` with no `minimum_zig_version` stops with exit code 19 (`input`): the message names the repo and the ref, and Talon does not guess a Zig. Talon extracts the source into `talon/tmp/<hex>/` (R-CC2) before it takes the lock, because it reads `build.zig.zon` for the Zig prompt, and a prompt never runs inside a lock (R-CC3). The build runs under the lock of `git-<sha8>`. A failed `zig build` is `internal` (exit code 1): the message has the exit code of `zig` and the last line of its stderr, and Talon deletes the temp dirs.

```text
$ tln roc install --git Karakatiza666/roc@my-branch
Build roc from Karakatiza666/roc@my-branch (dd03c09e)

Dependencies:
  [ ] zig 0.17.x            found zig 0.16.0 on PATH
  [ ] LLVM bundle           x86_64-linux-musl, zig gets it during the build

Install zig 0.17.0 (54 MB) for Talon builds? [Y/n]
```

This download (R-NI6, section 4: no prompt, Design Q694) follows the consent rules R-DL1 to R-DL6 (6.2). The Zig download is required for the build. The command names the build, so in non-interactive mode Talon installs Zig with no prompt (R-DL4).

| # | Rule |
| --- | --- |
| R-D1 | Zig search order: `$ZIG`, then `zig` on `PATH` with a matching version, then a Zig that Talon installed. `$ZIG` is the choice of the user: Talon uses it with no version check. A `$ZIG` that does not run stops with exit code 18 (`environment`) and names `ZIG`. Of the installed Zig dirs, the newest fitting version wins, compared by the numbers (`0.17.10` is newer than `0.17.9`). |
| R-D2 | Talon installs Zig from `ziglang.org/download/index.json` (it gives the sha256) into `toolchains/zig-<version>/`. The index has one key for each release (`X.Y.Z`) and the key `master`, which never counts. A release has one object for each target with `tarball`, `shasum` and `size`. The archive name is the last segment of `tarball`. When it is not a safe path part (Design 8, R-SE18), Talon stops before any write with exit code 18, as for a release with no archive. Talon takes the newest release of the series (R-D4). With no such release it stops with exit code 18 (`environment`): `the Zig index has no release of zig <series>`. The install follows R-CC4: the prompt comes before the lock, then the lock, the checks of `xz` and of the download program (R-EC18), a temp dir, the sha256 check (exit code 16), `tar` with the top dir stripped, `.talon.json` last, and the `rename`. `.talon.json` has `id` (`zig-<version>`), `url`, `sha256`, `sha256_source` (`zig-index`) and `installed_at` (R-TF1). A source build needs a Zig only while it runs. So GC removes the Zig when no running source build uses it (R-CC10, last-day rule), and an installed `git-*` toolchain keeps no Zig. A dir `toolchains/zig-<X.Y.Z>` counts as a Zig of Talon by its name, also when a person made it, so GC removes it too. |
| R-D3 | `[x]` is found. `[ ]` with a reason is missing. The LLVM bundle line gives the LLVM target of the host (`x86_64-linux-musl`, `aarch64-linux-musl`, `aarch64-macos`, `x86_64-macos`, `x86_64-windows`, `aarch64-windows`). It has no size, because Talon sends no request for it: the build gets the bundle. |

### 6.7 Setup

R-ST12: `tln setup` connects Talon to the shell. `install.sh` runs it (6.5). It can run again: it changes only what is missing or out of date.

| # | Rule |
| --- | --- |
| R-ST1 | Talon writes into the bin dir `~/.local/bin/` one entry (R-ST7) for each of: `tln`, the `roc` launcher (6.2, R-ST8) and each tool (R-T3). On Windows each name has `.exe`. |
| R-ST2 | If a `roc` that Talon did not write is in the bin dir, the setup prompt (R-NI14, default yes) lists its move as one item (Design Q694; it was the prompt R-NI13, default no). In non-interactive mode Talon keeps it, unless `--replace-roc` or `--yes`. Yes: Talon moves it to `~/.local/bin/roc.old` (`roc.old.exe` on Windows) and links it as the compiler `link-system` (6.6), so `roc +link-system` still runs it. No: Talon does not install the launcher, and prints `tln setup --replace-roc`. |
| R-ST3 | If a `roc` comes before the bin dir on `PATH` (for example `/usr/local/bin/roc`), Talon prints a warning with its path. It changes nothing there. |
| R-ST4 | If the bin dir is not on `PATH`, or it is on `PATH` and a profile file has the marker line (R-ST17), Talon asks one time (prompt R-NI14, default yes) to add one line to each profile file of R-ST18 that does not have the marker. The line adds the bin dir only when it is not on `PATH` (R-ST19). Each line has a marker comment, so `tln tool rm talon` can find it (6.5). On Windows, Talon adds the bin dir to the user `Path` value of the environment once (6.1, Design 6.2 R-HF11), and `tln tool rm talon` removes exactly that entry. `--no-modify-path` skips it and prints the line or the entry, and the files. When `GITHUB_PATH` is set (GitHub Actions), Talon appends the bin dir to the file that it names, in place of a profile line: a CI job reads no shell profile. (Design Q655) |
| R-ST5 | Shell completions go in the user completion dir of the shell, with no prompt. |
| R-ST6 | Talon never deletes or overwrites a file that it did not write, except with the R-ST2 consent. |
| R-ST16 | When `config.toml` has no `default-roc` and a nightly or release is installed (a hand edit, Resolution 13, R-SO24 case 3), setup writes the newest installed one, with no list read and no download. When `config.toml` has no `default-roc` and nothing is installed, Talon writes it: the latest compiler in the channel, which is the newest release that the `nightly` switch and `min-release-age` allow (R-RU1). `min-release-age` and `min-release-age-exclude` are the keys of `config.toml`, else 2 days and the empty list, as for `tln roc update` (R-C7, R-C15, R-NS3). Reference: pnpm `minimumReleaseAge` and uv `exclude-newer` also apply to the newest version that a tool picks. This is the first install, and it is a user act for Resolution 13, R-SO15. `tln setup` downloads no compiler: the compiler is downloaded when a command needs it (R-DL1 to R-DL6). It reads the compiler list once (R-CV1). Setup tries all allowed releases, newest first, and only when none fits the newest allowed nightly, with a note (Q269d2-1). The R-RG9 fall back stays only for a command that reads a list and downloads nothing (RQ26). Setup downloads no compiler, but it chooses one automatically: when the built-in registry gives no list, there is no fall back to GitHub, setup stops with exit code 15, and the text names `TALON_REGISTRY=direct` (Q269d2-3). When the list has no release and no nightly that the switch and the age allow, setup writes no default, prints a note, and does not fail (never exit code 10: the install script passes the exit code of setup on, R-IS7, and a young channel must not fail an install): R-SO14 applies at the first command that needs a compiler, and gives exit code 10 there when no release is allowed (R-NS2). A `default-roc` that is set is never changed by setup. (Design Q672) |
| R-ST17 | Repair: when the bin dir is on `PATH` and no known profile file (the R-RM8 list) has the marker, setup changes no profile file. When at least one has it, setup adds the line to each R-ST18 file without it. A marker line in the old form (no guard) is replaced with the R-ST19 form at the same place. A marker line with other text is kept. `tln tool update talon` does not run this repair. (Design Q655) |
| R-ST18 | The profile files, by the last part of `SHELL`: bash: `~/.profile`, the first that exists of `~/.bash_profile` and `~/.bash_login`, `~/.bashrc`. zsh: `~/.profile`, `$ZDOTDIR/.zprofile`, `$ZDOTDIR/.zshrc` (`$ZDOTDIR`, else `HOME`). fish: `~/.profile`, `~/.config/fish/conf.d/talon.fish`. `sh`, `dash`, `ash`, `ksh`, `mksh`, `yash`: `~/.profile`. Other shell or `SHELL` not set: `~/.profile`, and the note with the line. Talon never creates `~/.bash_profile` or `~/.bash_login`: a new one stops bash login from reading `~/.profile`. Reason: bash and zsh login shells (macOS Terminal, `bash -l`, `ssh`) and `sh` login shells do not read `.bashrc` or `.zshrc`. (Design Q655) |
| R-ST19 | The line for sh, bash and zsh adds the bin dir only when it is not a part of `PATH`, so a file that sources another (Ubuntu `.profile` sources `.bashrc`) gives the dir one time. fish uses `fish_add_path`. (Design Q655) |
| R-ST20 | The end hint (Design Q692). When the bin dir is not a part of the `PATH` that `tln setup` sees (the `PATH` of the shell that ran `install.sh`), setup prints a last block on stderr: how to use `tln` in this terminal (the line for the shell: `export PATH=...` for sh, bash and zsh; `fish_add_path` for fish; `$env:Path = ...` for PowerShell), or open a new terminal; then a first command, `tln init <name>`. When the bin dir is on `PATH`, only the first command is printed. An unknown shell or no `SHELL` gets the sh form (as R-ST18). The on-`PATH` check splits `PATH` with the separator of the system (`;` on Windows, where the name of the variable and the compare of the dirs ignore case). The hint is printed after a good setup only: not by `tln setup --check`, not after a failed setup, and not with `--quiet` or `--json`. `--yes`, CI and non-interactive runs print it too. `install.sh` runs setup last, so the hint is the end of the install. The text is an R-OUT2 proposal. User output names no section of the design files (Design Q693). |

Bin dir entries and launchers. One form on Linux, macOS and Windows, so one code path, and the Linux CI tests the Windows form too:

| # | Entry in the bin dir | Points to | Form |
| --- | --- | --- | --- |
| R-ST13 | `tln`, `tln.exe` | `tln` in the data bin dir (R-T3) | Hard link, else a copy |
| R-ST14 | `roc`, `roc.exe` | The same `tln` file | Hard link, else a copy. `tln` runs as the proxy (R-ST8). |
| R-ST15 | `<tool>`, `<tool>.exe` | The tool binary in the data bin dir | Hard link, else a copy |

| # | Rule | Reason |
| --- | --- | --- |
| R-ST7 | Each bin dir entry is a hard link (`Path.hard_link!`) to its file in the data bin dir (R-T3). When the hard link fails (another file system or volume), Talon copies the file and sets it executable (Design 6.2, R-HF2). Talon writes the entry as a temp and a `rename` (R-CC1). | basic-cli has no symlink function (R-HF7), and a symlink on Windows needs developer mode or admin rights. A hard link costs no disk space. |
| R-ST8 | The `roc` entry is the `tln` binary with another name. At start, `tln` reads its program name (`Env.program_name!`, R-HF9) and takes the base name without `.exe`. When it is `roc`, `tln` runs as the proxy (6.2). Else it runs as `tln`. There is no `.cmd`, `.bat` or `.ps1` launcher, and no separate launcher `.exe`. | `cmd.exe` parses the arguments of a `.cmd` file again (`%`, `^`, `&`, `"`), asks `Terminate batch job (Y/N)?` after Ctrl-C, and can lose the exit code (R-E1). A separate launcher is one more binary to build and to verify. |
| R-ST9 | When Talon replaces a file in the data bin dir (`tln tool update talon` R-S3, `tool update`, `tool rebuild`, the R-B4 take-over), it makes each bin dir entry of that file again. When a step fails or the process stops before it, `tln setup` repairs the entries, because it changes what is out of date. An entry that the step left on the old file is Talon's by R-ST11 (2), so setup replaces it with no prompt. | After a `rename` over the file, a hard link still points to the old file. The record of R-ST11 tells that file from a file of the user. |
| R-ST10 | On Windows, Talon renames a `.exe` before it replaces or deletes it: to `<name>.<16hex>.del` in the same dir. Each start of `tln` tries to delete the `*.del` files in the bin dir and the data bin dir. A delete fails while the file runs, and the next start tries again. Each start counts: a command, the `roc` proxy, `--help` and `--version`. The sweep prints nothing, never changes an exit code and never stops a command, also when it cannot list a dir or delete a file. A `.del` file that stays prints nothing, also after `tln tool rm`. A rename of a running `.exe` that fails (not `NotFound`) is exit code 18 with the message `cannot move <from> to <to>: <error>`, and the files that were renamed before it stay (R-S4: no roll back). On Linux and macOS a `rename` over a running binary works, so there is no `.del` file. Talon makes the `.del` rename for each place that replaces or deletes a `.exe` of the bin dir or the data bin dir (`tool install`, `update`, `rebuild`, `rm`, `tool update talon`). It makes none in `talon/x/`: a delete there that fails waits for GC (R-B4). | Windows does not let a process delete or overwrite a running `.exe`, but it lets it rename one |
| R-ST11 | A bin dir entry is Talon's when its name is `tln`, `roc` or a tool name in `tools.json`, and its sha256 is one of these: (1) the sha256 of the file that it points to in the data bin dir; (2) the sha256 that `tools.json` records for that name in the field `bin`. Talon writes `bin.<name>` each time it makes an entry (R-ST7, R-ST9): the sha256 of the file that it put there. The field is in the entry of the tool, and the `talon` entry has `tln` and `roc` (R-S6). A name has no `.exe`. An entry that was made before the field existed, or by an older Talon, has no record, and only (1) counts. An entry with neither sha256 is foreign: R-ST2 and R-ST6 keep it. R-ST2, R-ST6 and R-RM6 use this test. | A hard link or a copy has no link target to read. The old sha256 of a stale entry is the only sign that Talon made it. Cargo (`.crates.toml`) and Homebrew also keep a record of the files that they made, and never replace a file that is not in it. |

### 6.8 Channels

A channel is a source of compiler builds that the user names. The built-in `nightly` channel is the source of R-CV1. A user adds a fork with `tln roc channel add <name> <URL>` (Design Q612). The text of the rules comes from `research/compiler-channels/PROPOSAL.md`, revision 4.

| Item | Value |
| --- | --- |
| Why | A fork of roc (for example `reify`) publishes nightly builds in its own repo. Its tag form is not a form that roc reads in a `roc:` pin (roc fails with "Invalid Roc Version"). |
| Shape now | `github-release` only. Later shapes (names only): the `stable` shape (R-CV1), `git-build`, `forgejo-release` and `gitlab-release`, `url-index`. |
| Name | The user always gives it. Talon never derives a name from the URL or from a tag. |
| Scope | The compiler of this machine and of a project. No Registry row, no bot, no share (R-CH16). |

| Id | Rule |
| --- | --- |
| R-CH1 | A channel is a table: `name`, `shape`, `source`, and the parameters of its shape. Built-in tables (`nightly`, and later `stable`, 1.3) go through the same code as user tables. A user cannot change a built-in table. Its name is reserved. |
| R-CH2 | The built-in `nightly` table: shape `github-release`, source `roc-lang/nightlies`, tag-prefix `nightly-`. |
| R-CH3 | Names: `[a-z][a-z0-9-]*`, 2 to 24 characters, no `-` at the end. Reserved: `nightly`, `stable`, `git`, `link`, `copy`, `zig`, `debug`, `local`, `compat`. A name that starts with a reserved word and `-` (`git-`, `link-`, `copy-`, `zig-`, `nightly-`, `stable-`, `debug-`, `local-`, `compat-`) is refused as a reserved name: the id of a channel `git-fork` would start with `git-` (Design Q614). |
| R-CH4 | Shape `github-release`. Parameters: `source` (`owner/repo`) and `tag-prefix`. A build is a non-draft, non-prerelease release (R-DI3) whose tag is `<tag-prefix><date>-<sha>` (the form `parts` reads). Asset: R-CV2 with prefix `"roc_" + <tag-prefix> + <target> + "-"`. sha256: the GitHub `digest` (R-CV3 `direct`). URL: `https://github.com/<source>/releases/download/<tag>/<asset>`. Forms (Design Q614): `source` is `owner/repo`, exactly 2 parts, each of `A-Z a-z 0-9 . _ -`, not starting with `.`, no `.git` and no `/` at the end, case kept as written. `tag-prefix` is 1 to 40 characters of `a-z 0-9 . _ -` and ends with `-`. A bad `source` or `tag-prefix` is a fault of the table read (R-CH10): exit 19 with no R-TF8 hint, as a missing key (Design Q613 item 1). The built-in `nightly` table is not checked. A user-channel tag has the form `<YYYY-MM-DD>-<sha>` after the prefix: the English month-name form is only for old official nightly tags. The download uses the `browser_download_url` of the GitHub answer, as for the nightlies (R-EV19): the URL above is the form that GitHub gives. |
| R-CH5 | Ids. A `github-release` id is `<name>-<date>-<sha>`, so a `nightly` id is the tag text, as today. Talon reads an id from the right (sha, day, month, year); the rest is the name. A user-channel id never parses as a nightly or release id. The id is the `toolchains/` dir name and the value in `roc +<id>`, `ROC_TOOLCHAIN`, `default-roc`, `[toolchain] roc`. R-SC10 to R-SC13 unchanged. A user-channel id has the ISO date only (Design Q614). |
| R-CH6 | Header pins (Design Q708, which replaces the Q616 form for an app). A user channel is header-pinnable when its `tag-prefix` has the form `nightly-<name>-`, with `<name>` = `[a-z][a-z0-9]*`. This is the form `nightly-<name>-<date>-<sha>` that a fork compiler reads as its own pin. The test is the form of the `tag-prefix` only: Talon runs no probe and has no channel parameter for it, because a fork must read its own pin, and a fork that does not is a fault of the fork. In a project whose file has an `app` header (or is a default app, R-PD18), a build of a header-pinnable channel is pinned in the header: the `roc:` entry holds the tag text `<tag-prefix><date>-<sha>`, the text that this roc reports and reads, not the channel id. Talon maps a header pin to a channel by the `tag-prefix`: first the `[channels.*]` tables of the project `talon.toml`, then those of `config.toml`. When no table has that `tag-prefix`: exit code 2 with the unknown-channel text (R-CH8), which names `<name>`. When 2 tables of `config.toml` have that `tag-prefix` and no project table has it: exit code 2. The trust rule R-CH11 does not change: a table only in the project is exit 19 before a list or a download. Each other case keeps the pin in the root `talon.toml` as `[toolchain] roc = "=<id>"` (in git, so it reaches other machines and CI): a channel that is not header-pinnable, and a project with a `package` or `platform` header, because an official compiler stops with a parse error on a dependency header that it cannot read. `tln publish` refuses a header with a user-channel pin: it reads the header of the project file at the API check (R-PUB4 item 13, before the token request) and stops with exit code 2, and the text names the pin (TW24). The header inside the archive is checked by the registry, and the registry refuses it too (Registry R-PU38 row 19). Known cost, accepted by the user: an official roc cannot run, check or format an app with such a pin (checked on nightly-2026-11-27-f79ae91: `invalid roc version`, and `roc fmt` fails and leaves the file). R-PH8 stays. A pin `=<user id>` with the table in `config.toml` but not in the project `talon.toml` gives a warning, not a stop, because other machines and CI cannot resolve the pin; the same warning applies to a header pin whose table is only in `config.toml` (Design Q616). A tool app header (`tln tool install`, `tln tool update`, `tln x`) with a fork tag is mapped in the same way, project table first, then `config.toml`. When the build is installed, Talon uses it. When it is not, Talon stops with the existing not-installed text: Talon never downloads a user-channel build for a tool (Design Q709). |
| R-CH7 | Ranges. `*`, semver ranges, and `=<id>` / `>=<id>` with a nightly id or a release keep their meaning (R-NS7). `=<id>` and `>=<id>` with a user-channel id are over that channel only. No other range form matches a user channel. There is no order across channels: a range never mixes channels, and no build of a user channel is ordered against a nightly or a build of another channel. A pin `=<user id>` or `>=<user id>` whose build is not installed and whose channel has no table in either file: exit 2, `unknown compiler channel <name>. Add it: tln roc channel add <name> <URL>` (as R-CH8) (Design Q616). |
| R-CH8 | Refs. `<name>@<selector>` selects in one channel (`reify@latest`, `reify@-1`, `nightly@latest`). A bare `<name>` means `<name>@latest`. A selector with no name works as today, or in the user channel of the selected compiler (R-SL7). `tln roc install <name>` is `tln roc install <name>@latest`: the `nightly` switch (R-NS3, R-CH9) and `min-release-age` apply as for `nightly@latest`, so `nightly = false` gives exit 10 and a young build is hidden. With no table for `<name>` in `config.toml` or in the project `talon.toml`: exit 2, `unknown compiler channel <name>. Add it: tln roc channel add <name> <URL>` (Design Q615). `<name>@-N` and `<name>@+N` count from `<name>@latest` (the newest allowed build, after the `nightly` switch and `min-release-age`), so `reify@-1` is the second newest. A step with no name keeps R-SL7. After a name, only `latest` and a step are allowed; other forms (`reify@abc1234`, `reify@2026-11-03`, `reify@<id>`) give exit 2 (usage) with a hint to use the full id. A bare `nightly` is `nightly@latest`: for that exact word this replaces the ambiguous-prefix error of R-SC10 (Design Q616). |
| R-CH9 | Each user channel is ordered alone by R-NS1. A user-channel build counts as a nightly for the switch. `min-release-age` uses the release `published_at` (R-C7). The R-C15 name is the channel `source`. "Counts as a nightly" applies only to the rules about the `nightly` switch (Resolution R-NS3). For the `roc:` header pin (R-SO10, R-SO11), the version of roc, the consent of R-NS2 and the registry, a user-channel build is not a nightly: it is local only (R-CH16). The R-C15 name of an installed build whose channel table is unknown (the channel was removed, R-CH13) is the `source` in its `.talon.json`; with no recorded `source`, no pattern matches it (Design Q614). Changed by Design Q708: for the `roc:` header pin, a build of a header-pinnable channel is a pin source (R-CH6), and a `PATH` roc that reports its tag can count as that build (Resolution R-SO10). For the version of roc, the consent of R-NS2 and the registry, it is still not a nightly. |
| R-CH10 | Declaration. A user channel is a `[channels.<name>]` table with all its parameters and no defaults, in `config.toml` (this machine) and in the root `talon.toml` (the project needs it). A project needs no table for a built-in channel. A name in both files: the tables must be equal, else exit 19. A reserved name: exit 19. Unknown `shape` word: exit 19 with the R-TF8 hint. Unknown key: warning. The details (Design Q613): (1) A table with a missing key (for example `source`): exit 19, `channels.<name>: missing key <key>`, with no R-TF8 hint. (2) A table name that R-CH3 refuses (upper case, 1 character, more than 24 characters, `-` at the end): exit 19, as a reserved name. (3) `[channels]` in a `talon.toml` of a workspace member: exit 19, as `[toolchain]`. Only the root file holds it (Design 4.4, R-WS5). (4) Each command that reads both files (`config.toml` and the root `talon.toml`) checks that the tables are equal. `tln tool update talon` does not check it. (5) The check compares only the known keys. An unknown key gives only the warning. (6) The forms of `source` (`owner/repo`) and `tag-prefix` are checked by the shape (R-CH4). The table read checks only that they are strings. (7) `[channels]` that is not a table (`channels = 5`), or an item that is not a table (`[channels] reify = "x"`): exit 19 with the R-TF8 hint. (8) `tln tool update talon` reads a bad channel table of `config.toml` with no stop: a warning, and the table is ignored (R-TF8). (9) The gate of R-TF10 comes first: it wins over a channel fault in the same `talon.toml`. (10) When both files have a channel fault in one run, the fault of `config.toml` shows. |
| R-CH11 | Trust. A built-in channel needs no consent. Talon lists or downloads from a user channel only when `config.toml` has its table. When only the project has it: exit 19 before any request, `talon.toml uses compiler channel reify (github.com/Karakatiza666/roc-reify-nightlies). Run: tln roc channel add reify`. `--yes` and `TALON_AUTO_INSTALL` do not give this consent. The stop prints two lines: `talon.toml uses compiler channel reify (github.com/<source>).` and `Run: tln roc channel add reify`. It comes before `--offline` (exit 19, not 15), because it comes before any request. `tln roc install <name>` reads the project `talon.toml` with the normal project search (as `tln install`), and only when `config.toml` has no table for `<name>` (Design Q615). A pinned user build that is already installed, with the table only in the project `talon.toml`, needs no consent and gets no stop (R-CH13): the stop blocks only a list or a download. With `nightly = false` and a pin whose table is only in the project, the trust stop comes first (exit 19, not exit 10) (Design Q616). |
| R-CH12 | `tln roc channel add <name> <URL> [--tag-prefix <p>]`. The name is required and comes only from the user. A name that R-CH3 rejects: exit 2. Forms: `https://github.com/<owner>/<repo>` (optionally `/releases`, `/releases/tag/<tag>`, `/`) and `<owner>/<repo>`. Other forms: exit 2, `known channel sources: github.com/<owner>/<repo>`. The host gives the shape. Talon reads page 1 of the release list (`--offline`: exit 15). Tags that end with `<date>-<sha>` give the tag-prefix (the text before the date); 2 or more prefixes, or none: exit 2, listed, pass `--tag-prefix`. Checks R-CH3; exit 19 when installed ids of that name record another source. Writes the table to `config.toml`, prints it, the newest build, and whether it has an asset for this host. Details (Design Q617): (1) When `config.toml` already has `[channels.<name>]`: the same source gives exit 0, "already added", no change and no request; another source gives exit 2 with a hint to run `tln roc channel rm <name>` first. (2) All local checks come before the network, in this order: the name (R-CH3, exit 2), the URL form (exit 2), an existing table (1), a conflict with installed ids of another source (exit 19), `--offline` (exit 15), then the release-list request. `--offline` is always exit 15, also with a cached list, because the add is a trust step and must see the current list. (3) A `--tag-prefix` value that breaks the R-CH4 form: exit 2. No tag on page 1 with that prefix: exit 2. A derived prefix that breaks R-CH4 (also an empty prefix, from a tag like `2026-11-03-abc1234`) does not count as a prefix. (4) The newest build that `add` prints is the newest build (R-CH4) on page 1; the `nightly` switch and `min-release-age` do not apply, because it only reports. `add` says when that build has no asset for this host. When page 1 has no build (R-CH4: every tag that ends with `<date>-<sha>` is a draft or a prerelease): exit 2, nothing is written, `github.com/<source> has no build on page 1 (drafts and prereleases do not count)`. The prefix derivation and the newest build read builds only (R-CH4, R-DI3) (Design Q618). |
| R-CH13 | `tln roc channel add <name>` (no URL) copies the table from the project `talon.toml`, no network (the CI line). `tln roc channel remove <name>` (also `rm`) changes no installed build. `tln roc channel list` (also `ls`) shows built-in and user tables. `.talon.json` and the R-CV6 first-seen row record `channel` and `source`. An installed build stays selectable by its id after its channel is removed; `tln roc list` marks it `(channel removed)`. Only a user-channel build records `channel` and `source`: in `.talon.json` they are the last keys, and the first-seen row gets two more columns (`channel`, `channel_source`; R-TF7, Design Q685). A record without them is the built-in `nightly`, so nightly records do not change. The first-seen row of a user-channel build is keyed by its id, not by the tag text, because two forks can use the same tag text (Design Q615). Details (Design Q617): (1) `add <name>` with no URL: no project, no `talon.toml`, or no table for the name gives exit 2. An equal table already in `config.toml`: exit 0, no change. A different table: exit 19 (R-CH10). (2) `remove <name>` of an unknown name, a built-in name, or a table that only the project has: exit 2. `remove` edits only `config.toml`. (3) `list` also shows a table that only the project `talon.toml` has, marked as not added; unequal tables give exit 19 (R-CH10). (4) The `tln roc list` row of a user build with `(channel removed)` is in CLI slice 242; the default marks come in slice 243. |
| R-CH14 | `tln roc use <id or ref>` on a user channel writes `[toolchain] roc = "=<id>"` and the `[channels.<name>]` table into the root `talon.toml`, and removes the header `roc:` entries. R-U2 to R-U6 apply. Back to `nightly`: header pin, and removes the `roc` key and an unused `[channels]` table. Details (Design Q619): (1) When `talon.toml` already has `[toolchain] roc`, an `=<user id>` or `>=<user id>` pin is replaced; any other range (`*`, semver, `>=nightly-...`) stops as R-U5 says, with no edit. (2) When the `roc` key is removed and `[toolchain]` is left empty, the empty table is removed too. (3) When a pin moves from one channel to another, Talon removes only the `[channels.<old>]` table of the channel it leaves; other `[channels.*]` tables stay. (4) `tln roc use <user id>` with no table for its channel in either file: exit 2, the unknown-channel text (R-CH8). (5) In a project with no `talon.toml`, Talon creates the root `talon.toml` with only the `[toolchain]` and `[channels.<name>]` tables. Changed by Design Q708: in an app project, with a header-pinnable channel (R-CH6), `tln roc use <id or ref>` writes the header `roc:` entry (the tag text) and the `[channels.<name>]` table, and no `[toolchain] roc` key. It removes an old `[toolchain] roc = "=<user id>"` or `>=<user id>` key (detail 2 applies to an empty table); `tln upgrade roc` does the same move. An old project with only the key keeps working until then. A header pin and a `[toolchain] roc` key that name 2 different builds are the case of Resolution R-SO17, with no new rule: the proxy uses the header, the commands of R-RP2 stop with exit code 10, and `tln install --frozen` fails with exit code 14. `tln upgrade roc` moves an old key to the header also when no newer build exists: it prints that the build is the newest, and changes only the pin place. When the move back to `nightly` leaves `talon.toml` with no key, Talon leaves the empty file: it does not delete a file of the user. Back to `nightly`: the header pin changes, and an unused `[channels]` table is removed. On a default app the header is added first (R-PD19). In a `package` or `platform` project, and for a channel that is not header-pinnable, the text before this change applies with no change. Workspace (Design 4.4, one compiler): `tln roc use <header-pinnable channel>` writes the header pin only when each member is an app; else it writes the `talon.toml` form for the whole workspace, so a workspace has one pin form. |
| R-CH15 | `tln upgrade roc` moves a user-channel pin to the newest build of that channel. `tln roc update [nightly\|stable\|<name>]` installs the newest build of `<name>`; no name: the channel of `default-roc`, else as today. R-RU2, R-RR1 move the default only inside that channel. `tln init`, `tln setup`, R-SO14 never pick a user channel. An install of a user build never sets the default, also when there is no default: the user runs `tln roc default` (Design Q615). Details (Design Q619): (1) `tln roc update <user name>` when the default is a nightly, a release or unset: install the newest build of that channel and do not move the default (Design Q615); a note says to run `tln roc default <id>`. (2) `tln upgrade roc` with `>=<user id>` works as a `>=nightly-...` range; only an `=<user id>` pin moves to the newest build of its channel. (3) `tln roc update` with no name, when the default is a user build whose channel has no table in either file: exit 2, the unknown-channel text (R-CH8). (4) `tln roc update <name>` reads the project `talon.toml` only when `config.toml` has no table for the name, as `tln roc install <name>` (R-CH11); a project-only table gives exit 19 with the `channel add` hint; no project file is written (R-RU3). (5) `tln roc remove` of a user-channel default with no other installed build of that channel: the default becomes unset, with a note; it never falls back to a nightly. |
| R-CH16 | A user-channel build is local only, as `git-*` (R-R4): listed with `direct` also when a registry is set, no toolchain rows, no leaves, no bot, not shared (R-IK4). Probe results stay in `compat.db` under its id. |
| R-CH17 | Older `tln` (Q607): `[channels]` is an unknown key (warning); `=reify-...` is exit 19 with the R-TF8 hint; a `reify-*` dir is an unknown form (R-GC5). No format bump. GC treats a user-channel build as a nightly. GC keeps a build that a project pins with `[toolchain] roc = "=<id>"` in its root `talon.toml` (R-PD12, Design Q619). GC also keeps a user-channel build that an app header pins by its tag text (R-CH6, mapped by `tag-prefix`; Design Q708). An older `tln` reads such a header pin as an unknown compiler id. |

Examples (the output texts are proposals, CLI 3, R-OUT2):

```text
$ tln roc channel add reify https://github.com/Karakatiza666/roc-reify-nightlies/releases
read 1 release of github.com/Karakatiza666/roc-reify-nightlies
added channel reify to ~/.config/talon/config.toml:
  [channels.reify]
  shape = "github-release"
  source = "Karakatiza666/roc-reify-nightlies"
  tag-prefix = "nightly-reify-"
newest: reify-2026-11-03-1708298 (has linux_x86_64). Install: tln roc install reify
$ tln roc channel add mine https://github.com/someone/roc-builds   # tags v1, v2
error: no release tag ends with <date>-<sha>. Pass --tag-prefix.   # exit 2
$ tln roc channel add https://github.com/someone/roc-builds
error: give the channel name: tln roc channel add <name> <URL>   # exit 2
$ tln roc channel list
nightly  github-release  roc-lang/nightlies                  built-in
reify    github-release  Karakatiza666/roc-reify-nightlies   config.toml
$ tln roc install reify && tln roc default reify-2026-11-03-1708298
$ tln roc use reify@latest     # writes [toolchain] roc = "=reify-..." and [channels.reify], removes header roc:
$ git clone .../app && cd app && roc check
error: talon.toml uses compiler channel reify (github.com/Karakatiza666/roc-reify-nightlies).
Run: tln roc channel add reify                                     # exit 19
```

```toml
# talon.toml of the project (no table is needed for nightly)
[toolchain]
roc = "=reify-2026-11-03-1708298"
[channels.reify]
shape = "github-release"
source = "Karakatiza666/roc-reify-nightlies"
tag-prefix = "nightly-reify-"
```

| Tag | Channel | Id |
| --- | --- | --- |
| `nightly-2026-11-09-9e85de7` | nightly | `nightly-2026-11-09-9e85de7` |
| `nightly-reify-2026-11-03-1708298` | reify | `reify-2026-11-03-1708298` |
| `nightly-2026-11-09-9e85de7-safe` | none | skipped |

Questions of the user (Design Q612, all answered (a), 2026-11-09): trust of a project-only channel is exit 19 (R-CH11); `add <URL>` reads the network (R-CH12); `*` and `>=nightly-...` do not include user channels (R-CH7); the official `-safe` releases are not used (R-CH4); a `PATH` roc that reports a fork version is a local build (Resolution R-SO11). Design Q708 (2026-12-09) changes the last answer and the pin place: an app pins a header-pinnable channel in its header (R-CH6), and a `PATH` roc that reports `nightly-<name>-...` is a channel build when `config.toml` has a table with that `tag-prefix` (Resolution R-SO10).

## 7. Store and fetch

### 7.1 Pipeline

| # | Property | How |
| --- | --- | --- |
| R-FE1 | No waterfall | The registry returns the header facts of the full closure up front (Resolution 5, R-AL2). All fetches of the chosen closure start at once (7.5). With `direct`, the facts of a node come from its archive (Resolution 5, R-AL8, source 4), so the fetch of a level waits for the level before it: a closure of depth d takes at most d rounds, and the nodes of one round download at the same time. |
| R-FE2 | Verify | Talon downloads the archive as `<hash>.tar.zst` into a temp dir (7.5), and runs `roc unbundle <hash>.tar.zst` there (Design 6.2, R-HF5). roc computes the BLAKE3 of the file, compares its base58 form to the name (`roc:src/unbundle/unbundle.zig:557-680`), and checks the paths and the size limits. A failure gives exit code 16. Measured: `research/roc-unbundle/`. |
| R-FE3 | Atomic | Same protocol as roc: the temp dir is `packages/<hash>.<16hex>.tmp/`, and Talon renames its `<hash>/` dir to `packages/<hash>/` (`package_resolution.zig:2188-2306`). If the rename loses to roc or to another `tln`, Talon drops its copy. No lock is needed (7.4, R-CC11). |
| R-FE4 | Compiler for `roc unbundle` | The format of a package archive does not depend on the nightly. So Talon uses the selected compiler (Resolution 13) when it is installed, else the newest installed compiler, else the `roc` on `PATH` (rank 7). "Selected" is the compiler before the command picks a new nightly (a held move can change it later, R-SO19). "Newest" follows R-NS1; a release with no `published_at` is older than every nightly; a `git-*`, `link-*` or `copy-*` build never counts as the newest (R-NS6), but a build that is selected by name does count as selected. With none of them, Talon applies Resolution 13, R-SO14 and R-SO23: it downloads a compiler (required, R-DL2) that suits the project of the command, or the latest in the channel when the command has no project, and sets it as the default (R-SO15). A tool has no fact before its app bundle is unpacked (the pin is in the bundle), so a fetch for a tool takes the latest in the channel. |
| R-FE5 | Sidecar | Talon does not write `<hash>.deps.json`. roc rebuilds it from `main.roc` on first use. |
| R-FE6 | Mirrors | On a 404, Talon tries mirrors. The hash proves the bytes. The header URL does not change (R-H5). The registry gives the mirror list, from P3 (Design 7). Before P3, and with `direct`, the list is empty, and a 404 gives exit code 15. There is no user setting for mirrors. The message: R-FE10. |
| R-FE10 | 404 message | When a closure URL gives 404 and no mirror has it (R-FE6), the message names the package, the version and the URL. When the command already has the release state of that hash (the closure answer, Registry R-AP17, or the release lists of 7.3), and that state has a reason of R-AU2 (`asset-replaced`, `repo-missing`, `release-missing`), the message gives the reason and its fix (R-AU8). Else it names `tln audit` (R-AU6). `tln install --frozen` makes no index call (R-DI1), so its message always names `tln audit`. Talon sends no extra request for the message. The exit code stays 15. Text (a proposal, R-OUT2): `tln: error[network]: download of roc-lang/json 2.1.0 failed: 404 (<url>). The registry says: the asset was replaced. Ask the author to release a new version, then run tln update json.` With no state: `tln: error[network]: download of roc-lang/json 2.1.0 failed: 404 (<url>). Run tln audit to see why.` For `asset-replaced`, `repo-missing` and `release-missing`, the 404 text is `... failed: 404 (<url>). The registry says: <state>. <fix>.` (`GitHub says:` with `direct`); other cases keep `Run tln audit to see why.` (Design Q622). |
| R-FE7 | Offline | `--offline` uses the cache only. A package that a command must fetch (the pick, the probe paths, the baseline fetch of Resolution R-BL7) and that is not in the cache stops the command with exit code 15, kind `network`: `<name> <version> is not in the package cache and --offline is set (<url>)`. A run online can get it (Design Q643, Q645). This is a node that is absent before the probe; a dir that is gone after the fetch is R-EC18 (Design Q644). |
| R-FE8 | URL schemes | Talon accepts the package URLs that roc accepts: `https://` to any host, and `http://` to loopback only (`127.0.0.1`, `::1`, `localhost`). Measured: `research/roc-http-fetch/`. |

### 7.2 Cache contract with the compiler

R-FE9: Option B from draft 1 is now confirmed in the source: when `packages/<hash>/main.roc` exists without a sidecar, roc rescans it and writes the sidecar (`package_resolution.zig:2160-2183`). A conformance test runs this check against each new nightly.

### 7.3 Index with no registry (`direct`)

R-DI14: With `direct` (section 1, registry precedence), GitHub Releases are the index. Talon makes the same candidate facts as a registry record (Registry 5): version, group, hash, URL, kind, deps, `roc:` pin, `published_at`. The registry uses R-DI3 to R-DI5 when it indexes a release (Registry 7), so both modes see the same candidates. There is one exception: a tag that is released again with a new asset hash (R-DI15).

```text
group to resolve ──▶ list releases (R-DI2, cached with ETag)
                        │  skip draft, prerelease (R-DI3)
                        │  select the <hash>.tar.zst asset (R-DI4)
                        │  version and group from the URL (R-DI5, R-DI6)
                        ▼
                     candidates, newest first
                        │  solver asks for one candidate
                        ▼
                     download, check hash, extract to packages/<hash>/ (R-DI7)
                        │
                        ▼
                     kind, deps, roc: pin from main.roc
```

| # | Rule |
| --- | --- |
| R-DI1 | Talon lists releases only for a group that it must resolve or show: a free direct dep, the platform, an `[overrides]` group (Resolution 6), the group of `tln add`, the group of a movable variable in the second search of a held move (Resolution 9, R-SP24, only when the search with the held variables fixed finds no tuple), and the rows of `tln outdated`. A transitive group needs no list, because package headers set its version (MVS, Design 2). With a registry, the closure query gives the lists (Registry 4.1, R-AP16), and the groups of the movable variables come in a second query. A command that resolves nothing (`tln install --frozen`, `tln list`, the `roc` proxy) makes no index call, also with a registry. `tln why` shows evidence (R-CM7), so with a registry it sends the closure query with no `groups`, the `hashes` of the header and the nightly of the workspace as the window (with members that have different `roc:` pins, R-WS4, `why` resolves nothing and stops for nothing: it sends no `compilers` member and shows, in the block of each member, the facts of the pin of that member, Design Q502; a member with no pin gets the pin of the others and does not count as a difference, and with different pins its block shows the facts of the selected compiler, Design Q521), and shows rank 2 and rank 6 from the answer (Design Q499); it sends none with `direct` or `--offline`. `tln install` with no names, `tln verify` and the other commands that check the header with the ladder resolve, also when no variable is free (R-SP20): with a registry they send the closure query with no `groups` and the `hashes` of the header (the records, the matrix and `log_size`), so the header facts, the evidence and the R-DT5 snapshot come from one answer (Design Q469). With no group and no hash to ask for, they send none. It reads the closure from `packages/` and the archives (Resolution 5, R-AL8, sources 3 and 4). |
| R-DI2 | The list call is `GET https://api.github.com/repos/<owner>/<repo>/releases?per_page=100`. `TALON_GITHUB_API` replaces the base `https://api.github.com` when it is set (section 1). Talon follows the `Link: rel="next"` header to the last page. It keeps each page and its `ETag` in `talon/index/github/<owner>/<repo>/` (6.1). An `owner` or a `repo` that is not a safe path part (Design 8, R-SE18) gets no call and no file. A page younger than 60 s is used with no request, as `GET /v1/packages/{owner}/{repo}/releases` (Registry 4, R-AP1, R-AP24). The age of a page is the real clock minus the file time of the page (Design Q639). `TALON_NOW` does not change it (R-EV22). For an older page, Talon sends `If-None-Match`. A `304` answer keeps the page. GitHub does not count a `304` answer against the rate limit when the request has a token. `tln audit` uses this reuse as it is (Design Q621). |
| R-DI3 | Only a published release is a candidate. Talon skips a draft, a release that GitHub marks `prerelease`, and a package release whose tag has text after `X.Y.Z` that is not a semver pre-release (R-DI5). A deleted release is not in the list, so it is not a candidate (R-C6). |
| R-DI4 | The package asset has the name `<prefix><hash>.tar.zst`, where `<hash>` is the trailing run of base58 characters of the file name before `.tar.zst` (as roc does) and `<prefix>` is the whole text before that run (Design Q658). The prefix is empty, or its last character is not a base58 character (`engine-`, `roc_x_`, `a.b.`, `-`). Any text that roc accepts is allowed. A name `zz<H>.tar.zst` has no prefix, and its hash text is `zz<H>`. The text `<hash>` is the base58 form of 32 bytes (Design 2): the roc text, with no leading `1` and at least 32 characters (Design Q658). An asset name with bytes that a URL must percent-encode (space, `%`, `?`, `#`, non-ASCII) is not a package asset, and Talon prints one warning (Design Q664, Q279-9). Other assets are not packages, for example `docs.tar.gz` and `<hash>.tar.zst.intoto.jsonl`. A release has at most one asset for each prefix, and at most one bare asset (no prefix). Each is a separate package, in its own group (R-DI5). A prefixed asset and the bare asset of one release are 2 packages, each with its own label (group, version), so the one hash for each label rule (Registry R-PU14) sees no conflict between them. A release with no such asset is not a candidate. A release with 2 or more assets of the same prefix (or 2 bare assets) has no candidate of that prefix, because roc rejects one label with two hashes (Design 2, "Conflicting Package Contents"). Talon prints a warning that names the release. |
| R-DI5 | The candidate URL is `https://github.com/<owner>/<repo>/releases/download/<tag>/<prefix><hash>.tar.zst` (R-DI4). Talon gets the version and the group from this URL with the roc rule (Design 2): the one `X.Y.Z` run in the URL. A URL with no such run, with two runs, or with `0.0.0` is not a candidate (R-H3). The tag text around the run is part of the group, and so is the prefix of the file name before the hash (`engine-`, `roc-blueprint-core-`; a leading `roc-` is kept, `tln` drops it only in displayed names; Design Q658). So the tags `v1.2.0` and `1.2.0` give two groups. A tag `<prefix>X.Y.Z-<pre>` with a semver pre-release (`-rc1`, `-beta.2`) is a pre-release: its group is the group of `<prefix>X.Y.Z`, and its version is `X.Y.Z-<pre>` (Registry R-IK5, Design Q662). `tln` selects it only when the selector asks for a pre-release by semver rules (CLI slice 281). Any other text after `X.Y.Z` (`+meta`, `.4`, `_x`) is not a candidate: Talon skips it (Registry R-PU6). Text before the run stays part of the group (`v1.2.0`, `core-1.2.0`). |
| R-DI6 | A candidate is in the group of a header entry only when its group key is equal. For a new entry (`tln add`), Talon uses the URL form (the group without the series, Design 4.1) of the newest candidate by `published_at` that the selector admits (Design Q665, Q281-6). When the newest release has several packages with one `published_at`, `tln add owner/repo` takes the bare package when there is one. With only prefixed packages it stops with exit 2 and lists the shown names (Design R-ID3, Q664, Q279-4). All series in that URL form are candidates. When the repo has candidates in another URL form, Talon prints a note. |
| R-DI7 | Kind, deps and the `roc:` pin come from the archive, only when the solver or the closure walk asks for them (Resolution 5, R-AL8, sources 3 and 4). A registry answer that lacks a hash uses the same rule (Registry 4.1, R-AP28, case 3). Talon downloads the asset, checks the hash, and extracts it into `packages/<hash>/` (7.1, 7.2). Then it reads the header of `packages/<hash>/main.roc`: the first keyword gives the kind (`app`, `package` or `platform`), the URL entries give the deps, and the `roc:` entry gives the pin (Resolution 3, rank 3). The kind check of `tln add X@<version>` (direct mode, R-AD25) reads the archive of the release that the selector admits, never the newest release of the group (Design Q643). Talon keeps no second copy of these facts. After GC removes the package, Talon downloads it again. |
| R-DI8 | The `.roc-version` hint (Resolution 3, rank 4) comes from `https://raw.githubusercontent.com/<owner>/<repo>/<tag>/.roc-version`, only when the solver needs a hint for that candidate. A `404` answer means no hint. Talon keeps each answer in `talon/index/github/<owner>/<repo>/<tag>.roc-version` (only for a safe `owner`, `repo` and `tag`, Design 8, R-SE18): the file text, or an empty file for a `404`. A tag is fixed, so the file has no end of life and Talon never asks again. `tln cache clean` removes it with the rest of `talon/index/` (R-GC12). `--offline` uses the file, and with no file there is no hint. `tln why` and the evidence of a command show rank 4 from these files only. |
| R-DI9 | The solver asks for candidates in the order of the strategy: newest first for `highest`, oldest first for `lowest`. So a resolve usually downloads one or two archives for each free variable. Archive and `.roc-version` downloads do not go to `api.github.com`, so they do not use the API rate limit, and Talon sends no token with them (section 1). |
| R-DI10 | The release time is the GitHub `published_at` of the release. `min-release-age`, `min-release-age-exclude` and `--snapshot <time>` use it (R-C7, R-C15, Resolution 11). |
| R-DI11 | A URL whose host is not `github.com` has no index in `direct` mode. The entry acts as an anchor at its header value: its domain is that one value, and no command frees it. Talon still fetches it, reads its deps (R-DI7) and probes it. `tln update`, `tln upgrade` and `tln outdated` print `fixed: <host> has no index without a registry`. `tln add` of a name on such a host stops with exit code 2 and names `--registry`. With a registry, the registry index gives the candidates (Registry 4, R-AP13). In P2 no registry path indexes such a host (Registry 7, R-PU40), and Talon sends it no ingest (Registry 4, R-AP28 case 3), so the entry also acts as an anchor with a registry. |
| R-DI12 | With `--offline`, Talon sends no request. It uses the cached pages and prints `index: cached at <time>` once. A candidate whose archive is not in `packages/` is skipped by the pick (`add`, `install`, `update`, `upgrade`), which reads the archives. `tln outdated --offline` reads no archive, so it skips nothing: its `wanted` and `latest` cells use the rows of the kept copy (Design Q643). When the pick skips every candidate that the range admits, the command fails with exit code 15, kind `network`, and the offline text of R-FE7 for the release that the selector admits: `<name> <version> is not in the package cache and --offline is set (<url>)`. The release exists; only a run online can get it (Design Q643). A group with no cached page acts as in R-DI11. A new group with no cached page (`tln add`) fails with exit code 15. Without `--offline`, a network error stops the command with exit code 15, and the message names `--offline`. |
| R-DI13 | When GitHub answers with a rate limit error, Talon stops with exit code 15 and writes nothing. The message gives the reset time and the three token sources (section 1). |
| R-DI15 | A tag that is released again with a new asset hash. When a candidate has the label (group and version) of a URL that Talon already knows with another hash, the candidate is not a candidate. Talon knows a URL from a header entry (Design 4.2), and from the deps of each package header in the closure that it has read (R-DI7). Talon prints a warning that names the release and both hashes, as for R-DI4. The header value keeps its old hash (Resolution 2, R-C9). Its download fails with a 404 when the old asset is not in `packages/` (7.1, R-FE6). With no such URL, the new hash is a candidate, and here `direct` mode and the registry differ (R-DI14, Registry 7, R-PU19 and R-PU20). Reason: `direct` mode has no log, and Talon keeps no second copy of index facts (R-DI7). R-AU7 prints no second warning for this case (Design Q622). |

Cost of one command in `direct` mode:

| Action | REST API calls | Other downloads |
| --- | --- | --- |
| List one repo (R-DI2) | 1 for each 100 releases. Most repos need 1 (basic-cli has 46 releases). | 0 |
| List one repo again after 60 s | 1 for each page. A `304` answer is free with a token. | 0 |
| Kind, deps and pin of one candidate (R-DI7) | 0 | 1 archive, at most 10 MB |
| The closure of one tuple (Resolution 5, R-AL8, R-AL9) | 0 | 1 archive for each winner that is not in `packages/`, in at most d rounds (d: the depth of the closure) |
| `.roc-version` hint (R-DI8) | 0 | 1 small file |
| List the compiler releases (R-CV1, 6.2) | 1 for each 100 nightlies | 0 |
| `tln add` in an app with 3 direct deps and a platform | About 5 | About 4 to 8 archives |

With no token, the limit is 60 API calls an hour (section 1). That is about 10 such commands an hour.

### 7.4 Concurrent Talon processes

Many `tln` processes can run at the same time: 3 `roc` builds through the proxy, a CI matrix on one machine, an editor plugin, `tln cache gc` in a second terminal. This section has all the rules for them. Other sections refer to it.

| Item | Writers | Mechanism | Rule |
| --- | --- | --- | --- |
| `packages/<hash>/` | roc, `tln` | Temp and `rename`. The loser drops its copy. | R-CC11 |
| `toolchains/<id>/`, `toolchains/zig-<version>/` | `tln` | Lock of the id, then temp and `rename` | R-CC4 |
| `toolchains/<id>/.last-use` | proxy, probes | Write with no read | R-CC9 |
| `tools.json`, `projects.json`, `config.toml` | `tln` | Lock of the file around read, change, write | R-CC6 |
| App header, `talon.toml` | `tln`, people, editors | No lock. Compare the bytes before the `rename`. | R-CC7 |
| `talon/compat.db` | `tln` | SQLite WAL and a busy timeout | R-CC8 |
| `talon/x/<build digest>/`, `talon/index/` | `tln` | Temp and `rename` | R-CC11 |
| All of the above | `tln cache gc`, `tln roc rm` | GC lock, toolchain lock, age rule, rename to `.trash` | R-CC10 |

| # | Rule | Reason |
| --- | --- | --- |
| R-CC1 | Each write of a file or a dir goes to a temp `<target>.<16hex>.tmp` in the same dir, then a `rename` to the target. Talon writes no file in place. | A reader sees the old or the new item, never a part of one. The same dir gives the same file system, so the `rename` is atomic. |
| R-CC2 | Talon has no signal handler (Design 6.2, R-HF8). A crash, a kill or Ctrl-C can leave a temp, or a `.trash` dir (R-CC10). No command reads a temp. The lock holder of an item deletes the temps of that item (R-CC4). The name forms are fixed for all releases (Design Q607): `<target>.<16hex>.tmp`, `<item>.<16hex>.trash`, `<item>.lock.<16hex>.stale` (R-CC12), `talon/tmp/<16hex>/`, `talon/tmp/<16hex>.locks` and, on Windows, `<name>.<16hex>.del` (R-ST10). A release adds a form in addition and never changes one. `tln cache gc` deletes the other temps, the `.trash` dirs and `talon/tmp/<16hex>/` (probe copies of an app) when they are older than 1 day (6.3). This age is the file modification time, compared with the real clock (section 1, `TALON_NOW`). A command deletes its own `talon/tmp/` dir when it ends. | One rule covers Ctrl-C, a kill and a power loss. A signal handler covers only Ctrl-C. A temp younger than 1 day can belong to a running process. |
| R-CC3 | Locks have one interface, in the `Fx` record (`TESTING.md` 2.3): `lock!(item, Wait \| NoWait)` gives `Held(lock)` or `Busy`, and `unlock!(lock)`. Command code takes a lock only with `with_lock!(fx, item, mode, body!)`, which calls `unlock!` also when `body!` returns an error. The contract: (1) an item has one holder at a time, across all processes on the machine; (2) a lock ends when the holder releases it, or at most 30 s after the holder process ends (a crash or a kill); (3) a lock stays held during all other `Fx` calls of the holder, also a long download or probe round; (4) the lock of the item `X` is at the path `X.lock` (6.1); (5) no `ask!` call (a prompt, section 4) runs while the command holds a lock, because a blocking read of stdin cannot keep a lock alive (R-CC12). A command asks before it takes a lock (R-CC4, step 2). No other rule and no command says how a lock is made. The dir lock of R-CC12 is a contract between releases: a later mechanism is added in addition and never instead, so two releases that run at the same time still exclude each other (Design Q607). R-CC12 is the implementation, and only the real `Fx` contains it. | A change of the lock mechanism (for example an OS file lock, when basic-cli has one, Design 6.2, R-HF3) changes R-CC12 and the real `Fx` only. The rules that take locks, the command code and the L2 tests stay the same. |
| R-CC4 | A toolchain install (a compiler or Zig) follows the steps in the table below. | Only one process downloads a missing compiler. The others wait for it. |
| R-CC5 | A process that waits for a lock prints `waiting for another tln: <item>` once to stderr. It waits until the lock ends (R-CC3, point 2). Ctrl-C stops the wait. | A wait needs no other timeout: a live holder releases the lock, and the lock of a dead holder ends. |
| R-CC6 | `tools.json`, `projects.json`, `share.json` and `config.toml` change only under the lock of the file (the item `tools.json`, and so on, R-CC3). Talon takes the lock, reads the file, changes it, writes it (R-CC1), and releases the lock. A person can edit `config.toml` too, so Talon changes it with the span edit of `roc-toml` (comments and order stay, as R-H1) and the byte compare of R-CC7 before the `rename`. It holds the lock for this step only, not during a build or a download. A command that builds first (`tln tool install`) takes the lock for its final step, and checks again for a binary name clash under the lock (6.4). | Last writer wins loses data: a lost `tools.json` entry leaves a binary that no command manages (R-T4), a lost `projects.json` entry lets GC remove a compiler that a project pins (6.3), and a lost `config.toml` change undoes `tln roc default`. The lock is held for milliseconds, so a wait is short. |
| R-CC7 | Project files (the app header, member files, `talon.toml`) get no lock: people and editors write them, and they do not take Talon locks. Talon keeps the bytes that it read. Just before the `rename` (R-CC1), it reads the file again. Same bytes: Talon writes. Other bytes, but each span that Talon edits has the same text (in a `.roc` file the header, in `talon.toml` each table that Talon changes): Talon applies its span edit (R-H1, `roc-toml`) to the new bytes, then writes. Else Talon writes no project file, names the file, and stops with exit code 17 (`conflict`, section 3). For more than one file, Talon checks all of them first, then writes each: each `talon.toml` first, the `.roc` files last. | A probe run can take minutes. Talon must not overwrite an edit that a person made in that time. The second of two `tln` commands in one project gets exit code 17 and runs again. A crash between two writes leaves new ranges and an old header, and the next `tln install` finishes the move (Resolution 9). The other order would leave a new header out of the old range, and `tln install` would move it back. |
| R-CC8 | `compat.db` uses the SQLite WAL journal (`PRAGMA journal_mode=WAL`) and a busy timeout of 5000 ms. The busy timeout is an option of `Sqlite.open!` in basic-cli 0.26. Each `query!` and each `write!` of the real `Fx` opens its own connection, because basic-cli 0.26 opens a new connection for each `Sqlite.open!`. A call uses its one connection for all of its statements, so the busy timeout and a transaction hold. Each write round of probe facts (R-PP4) is one `write!` and one transaction. If the database stays busy past the timeout, Talon keeps the facts in memory for this command, prints a warning, and goes on. When the file system does not support WAL, SQLite keeps its default journal, and the busy timeout still applies. | Readers do not block the writer in WAL mode. A fact is evidence: a lost write costs a probe later, not a wrong result. |
| R-CC9 | The last use of a toolchain is the time in `toolchains/<id>/.last-use`. The proxy and each probe write the time of Talon (`TALON_NOW`, section 1) to this file (R-CC1) before the compiler starts. `tln roc install --git` writes it for the Zig of Talon (`toolchains/zig-<version>/`) before it builds, also when it waits for a lock (6.6, R-D2). | A write with no read needs no lock, so parallel builds do not wait for each other. `.talon.json` stays unchanged after the install. |
| R-CC10 | `tln cache gc` takes the lock of the item `talon/gc` with `NoWait`. When another GC holds it, GC prints `another tln cache gc runs` and exits with code 0. For each toolchain to remove, GC takes its lock with no wait, and skips it when an install holds the lock. It also skips a toolchain with a last use (R-CC9) in the last day: a running build wrote it when it started. Then GC renames `toolchains/<id>/` to `toolchains/<id>.<16hex>.trash` and deletes that dir. `tln roc rm` (6.6) does the same with no age rule, because the user named the compiler. On Linux and macOS, a running compiler keeps its open file. On Windows, the `rename` fails while the compiler runs: Talon reports the compiler as in use, removes nothing, and exits with code 17 (`conflict`, section 3). GC removes `packages/<hash>/` with the age rule of 6.3 only. | GC never removes a compiler while an install writes it, or a compiler that a build uses. A build of a project that is not known can lose a package while it runs. That build fails once, and the next `roc` run fetches the package again. |
| R-CC11 | `packages/<hash>/`, `talon/x/<build digest>/` and the pages in `talon/index/` get no lock. Two processes can write the same item. Each writes a temp (R-CC1). The first `rename` wins. The second drops its copy (a dir), or replaces the file with equal content (an index page). | The content of each item is fixed by its name (a hash, a digest) or is a full answer. Any copy is correct. roc takes no lock for `packages/`, so a Talon lock cannot exclude roc. |
| R-CC12 | The implementation of R-CC3. The lock is the directory `<item>.lock/`. All releases take it, also when a later release adds another mechanism (R-CC3, Design Q607). `lock!` takes it with `Path.create_dir!`, which fails when the directory exists. The holder writes a random token (16 hex digits from `Random`) and its start time to `owner` in that directory: basic-cli gives no process id and no host name. `unlock!` deletes the directory only when `owner` holds its own token. A lock directory with no `beat` file (a crash between `create_dir!` and the first write of `beat`) has the age of the directory: its modification time. The real `Fx` writes the file `beat` again every 2 s for each lock that it holds. It does this inside its own waits (the poll loop of 7.5 and R-PP1, and the wait of `lock!`), so command code does nothing for it. `unlock!` deletes the directory. A lock whose `beat` is older than 30 s is stale: `lock!` renames it to `<item>.lock.<16hex>.stale`, deletes that, and tries again. With `Wait`, `lock!` checks every 200 ms. The age of `beat` is its modification time, compared with the real clock, not `TALON_NOW` (section 1). Each step of the real `Fx` that is not a wait ends in under 25 s, so a beat is never 30 s late: the real `Fx` starts each child process (for example `tar`, `roc unbundle`, `curl`, `wget`, `zig build`, probes) with `spawn!` and polls it, gives each `Http.send!` a timeout of 20 s, and a hash of an archive (at most 512 MB, Design 2) takes a few seconds. | basic-cli has no OS file lock (Design 6.2, R-HF3). A lock in a child process does not work: a child that lives on after a crash of `tln` keeps the lock, and the `flock` command exists on Linux only. Cargo, Go and uv use an OS lock. npm tools (`proper-lockfile`) use this directory form. `mkdir` is atomic also on NFS. Limit: two processes that find the same stale lock in the same moment can both take it. This needs a crash first, and the temp and `rename` of R-CC1 keep each file whole. An OS lock has no such limit. |

Steps of a toolchain install (R-CC4). The same steps apply to `toolchains/zig-<version>/`:

| Step | Action |
| --- | --- |
| 1 | If `toolchains/<id>/` exists, use it. Take no lock. |
| 2 | Apply the consent rules R-DL1 to R-DL6 (6.2). The one prompt of the command (R-DL1) shows here, before Talon takes a lock (R-CC3, point 5). With no consent, stop (exit code 13). |
| 3 | Take the lock of the item `toolchains/<id>` with `NoWait`. If the answer is `Busy`, print the R-CC5 line and take it with `Wait`. |
| 4 | With the lock: if `toolchains/<id>/` exists now, release the lock and use it. A process that waited downloads nothing. |
| 5 | Delete each `toolchains/<id>.*.tmp`. Only the lock holder writes them, so each one is stale. |
| 6 | Download (7.5), check the sha256 (R-CV4), and extract with `tar` (Design 6.2, R-HF5) into `toolchains/<id>.<16hex>.tmp/`. Write `.talon.json` last. `rename` the dir to `toolchains/<id>/`. |
| 7 | Release the lock. A process that waits gets it and goes to step 4. If the dir is still missing (the first process failed), that process goes on at step 5 itself, with the consent of its own step 2. |

Example: 3 `roc build` runs start at the same time through the proxy. Each needs `nightly-2026-10-13-91fa0c2`, which is not installed. `TALON_AUTO_INSTALL=yes` is set.

```text
run A  step 3: lock ── download 70 MB, extract, rename ── release ── build
run B  step 3: waiting for another tln: nightly-2026-10-13-91fa0c2 ── step 4: dir exists ── build
run C  step 3: waiting for another tln: nightly-2026-10-13-91fa0c2 ── step 4: dir exists ── build
```

### 7.5 Download adapter

basic-cli `Http.send!` blocks and keeps the whole body in memory (Design 6.2, R-HF4). A nightly is 70 MB. So Talon downloads each file with a child process, `curl` or `wget`. One child writes one file, and many children run at the same time. `curl` is part of macOS, Windows 10 (1803 or later) and most Linux systems. `wget` covers most of the others. The install scripts use the same pair (6.5).

| # | Rule |
| --- | --- |
| R-DA1 | The adapter downloads package archives (7.1), compiler and Zig archives (6.2, 6.6), prebuilt binaries (6.4, 6.5) and nothing else. Small API answers (R-DI2, R-DI8, R-CV1, the registry API) use `Http.send!`. The one exception is a list of small requests that must run at the same time (R-DA8, Design Q224). |
| R-DA2 | Talon uses `curl` when it is on `PATH`, else `wget`. `TALON_DOWNLOADER=curl` or `wget` selects one (section 1, environment variables). With none of them, the command stops with exit code 18 (`environment`). |
| R-DA3 | Command lines. `curl`: `curl --fail --location --silent --show-error --proto =https,http --proto-redir =https --retry 2 --connect-timeout 30 --output <temp> <url>`. `wget`: `wget --quiet --tries=3 --timeout=30 --output-document=<temp> <url>`. Talon checks the URL scheme first (7.1, URL schemes). With `curl`, a redirect never goes to `http://` (`--proto-redir`). `wget` has no such option, so a download with no published hash (a source archive, 6.6, R-R7) needs `curl`: with only `wget`, it stops with exit code 18 and names `curl`. Talon passes no token and no header, so a download carries no credentials (section 1, R-DI9). Both programs read the proxy variables (`HTTPS_PROXY`, `NO_PROXY`) and the CA store of the system, so Talon reaches the network as other tools on that machine do. |
| R-DA4 | The output goes to a temp file in the target dir (7.4, R-CC1). Talon checks the hash before any other use: BLAKE3 for a package (`roc unbundle`, 7.1), sha256 for a compiler (R-CV4), for Zig (R-D2), for `tln` (R-S1) and for a prebuilt tool binary (6.4, R-PT20, R-PT21). A source archive has no published hash (6.6, R-R7). Then it renames or extracts the file. |
| R-DA5 | Talon runs up to 8 downloads at the same time. It polls them with `poll!` in the same loop as the probes. A download takes no probe slot (Resolution 4, R-PP1). The same item is downloaded once, also by many processes (7.4, R-CC4 for toolchains, R-CC11 for packages). |
| R-DA6 | Progress is the size of the temp file, read in the poll loop. The total comes from the asset size in the release list (R-DI2, R-CV1), or from the `size` of the artifact record of the registry for a package (Registry R-AP49), when it is known. |
| R-DA10 | The progress style (Design Q692 D8, Q695). The 4-row strips (a download, a check or build) show only when the user typed the command as a synonym of R-SY1 to R-SY8 or R-SY32 (the test of the themed lines, R-SY33: the verb word itself, also after `twig`). A command typed with its long form or another R-CM19 form shows the 1-row line (the flying bird). The `roc` proxy has no synonym, so it shows the 1-row line. The fallbacks apply to both: a width under 40, a locale that is not UTF-8 or is CJK, or a user setting, give the 1-row line or nothing. The other drawing rules are R-DA11 to R-DA20. |
| R-DA11 | When to draw (Design Q697). Talon draws progress on stderr only when all are true: stderr is a terminal (R-NM3, Design 6.2 R-HF1); no `--quiet` (R-FL4); no `--json`; `TERM` is not `dumb`; the setting `progress` is not `off` (R-DA12). Else it draws nothing, and the output is as before. A wait that ends in under 1 s draws no frame (first guess), but its final line (R-DA14) is printed. On Windows Talon draws nothing until the TTY test of R-HF1 is built there, and the answer line stays (Design Q699). Locale: an empty variable counts as not set, and `UTF-8`, `utf8` and other case forms with or without the dash count as UTF-8. |
| R-DA12 | The style. The setting `progress` in `config.toml` (6.1): `auto` (the default: R-DA10 chooses the 4-row strips or the 1-row line), `line` (always the 1-row line) or `off` (no drawing). Another value gives a warning and works as `auto`, so a value of a newer `tln` does not stop an older one (Design Q699). The 1-row line is also used when the terminal width is under 40, and it takes its ASCII form when the locale (the first set of `LC_ALL`, `LC_CTYPE`, `LANG`) does not name UTF-8, or names a CJK language (`ja`, `ko`, `zh`), because of characters of ambiguous width. `NO_COLOR` takes away the color, not the drawing. The 1-row line uses the Talon purple (256-color 99). The 4-row strips use the palette of the reference (R-DA18), for example feet 141, beak 214, box 189, ground 239 (Design Q702). |
| R-DA13 | The engine. The poll loop of R-DA5 reads the size of each temp file (R-DA6) and draws about 10 frames a second (the compile strip: 20, R-DA17). Several downloads at the same time have one display for the total, which names the current item (R-DA5). With no known total, the display loops and shows the bytes only. A check or a build (a probe, the ladder, a tool build) shows its label and the time since it started. The frame state and its `step` and `scene` are pure functions, tested with `roc test` (the width of each frame is exact at sample widths from 40 to 200: 40, 41, 48, 55, 56, 80, 81, 133, 200; Design Q702). The real draw is one `Fx` call that writes a frame to stderr: cursor up, the rows again, erase to the end of each line. The terminal width is a second `Fx` call, read once for each command: `COLUMNS`, else `stty size` with the terminal in the same `sh` call as the TTY test (R-HF1), else 80 (Windows: `COLUMNS`, else 80). |
| R-DA14 | The end. When the wait ends, the display becomes one final line on stderr (an R-OUT2 proposal): `✓ roc 0.1.0  95.0 MB  6.2 s` for a download, `✓ checked main.roc on roc 0.1.0  3.1 s` for a check, `✓ built app on roc 0.1.0  12.4 s` for a build. The ASCII form has `ok` in place of `✓`. A failed wait erases its rows and ends with no final line, and its error follows as before. A failed wait is one that stops with an error (a download error, a process that does not start). A check or a build that finds errors is a wait that ended: it prints its final line, and the probe output shows the result (Design Q700). The wait of a download includes its sha256 check (6.2): the final line comes after the check passes, before the extract; a mismatch is a failed wait. Talon does not hide the cursor, because it has no signal handler to show it again (Design 6.2, R-HF8). The waits that draw: downloads (compilers, Zig, packages), checks and builds (a probe round, the ladder, a tool build: one display for a round, with the count in its label). The extract and the install check of a compiler draw no display of their own (Design Q699). In a terminal with drawing, the final line takes the place of the answer line of R-NM6 for that download. With no drawing (R-DA11), the R-NM6 answer line is printed as before (also with `--quiet`, R-FL4), and there is no final line. |
| R-DA15 | The `roc` proxy draws the 1-row line on stderr while it downloads a compiler (R-DL8), under R-DA11. It adds nothing else to the output of the compiler. |
| R-DA16 | The 1-row line (an R-OUT2 proposal): the flapping bird is the head of the bar and flies to the right, the trail behind it is the part done, and the right side has the name, the bytes done and the total, the percent and the rate, for example `<bird and trail>  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s`. The ASCII form has the same order: `[=========>          ]  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s` (Design Q699). With no total, the bird flies across and wraps. The look of the bird and of the 4-row strips is slice 295 (the reference: `research/wait-anim/`). |
| R-DA17 | The 4-row strips (Design Q692 D8, Q701). Each has 3 picture rows and 1 text row. The download strip is for downloads (compilers, Zig, packages): bird feet walk left to right, their place is the progress, they take a box in the middle and carry it in the air. The compile strip is for checks and builds (a probe round, the ladder, a tool build): the camera follows the bird, which walks, hops and pecks the ground in bursts. The text row has the label on the left and the numbers on the right (R-DA16 order), and cuts the label with `…` when the width is small. The look, the sprites and the timing are those of the reference (R-DA18), approved by the user on 2026-12-04: download strip 10 frames a second, compile strip 20. A strip needs a width of 40 or more and 4 rows; else the 1-row line (R-DA12). It is drawn only for a command typed as a synonym (R-DA10). |
| R-DA18 | The visual reference is `docs/wait-anim/`: `preview.html` plays every animation from `frames/frames.json` in a browser, and `README.md` gives the frame format, the compose rules, the sprites and the timing. Slice 295 moves the page from `research/wait-anim/` to `docs/wait-anim/`. From then on, the frames come from the Roc code: a dump writes `frames.json` at the widths 80 and 48, so the page shows what `tln` draws (TESTING.md TW37). The Python prototype `research/wait-anim/anim.py` stays in `research/` as the record of the design; it is not the reference after the move. |
| R-DA19 | The shape in Roc. A frame is `{ rows : List Str, paint : List Str }`: each row has exactly `width` one-column characters, and `paint` has one color key for each character. Each strip is a pure state, a pure `step` and a pure `scene`, and `compose` draws the items of a scene in order, with a space as transparent and clipping at the edges. A sprite row is a list of one-character strings (a `Str` is UTF-8 bytes, so code never indexes a `Str`). The random gaps of the compile strip come from a seeded generator in the state (the 31-bit LCG of the reference, seed 2026), so `step` stays pure and a test gets the same frames each run. |
| R-DA20 | Where the reference and these rules differ, these rules win: the cursor stays shown (R-DA14, R-HF8); a CJK or non-UTF-8 locale gets the ASCII 1-row line (R-DA12), not "final line only"; the final lines are those of R-DA14. |
| R-DA7 | A child that exits with an error gives exit code 15 (`network`). The message names the URL and the last stderr line of the program. An HTTP error answer (`curl` exit 22, `wget` exit 8) makes Talon try the mirrors first (7.1). Ctrl-C also stops the children, because they share the process group (Unix) or the console (Windows). A temp file that stays is removed as in R-CC2. |
| R-DA8 | Parallel small requests (`http_all!` of the `Fx`, Design Q224 to Q226). basic-cli `Http.send!` blocks, so a list of requests that runs at the same time (Registry R-AP28 case 2, the ingests of R-AD35 step 3, up to 4) uses `curl` children. Only `curl`: with no `curl`, the command stops with exit code 18 and names `curl`, as R-DA3 for a source archive. The command checks for `curl` before it calls `http_all!`; the `Fx` call has no exit code, and with no `curl` each result is `Failed` (Design Q229). The rules: (1) a request of the list carries no credential, so no `Authorization` and no `Talon-Contributor` header (a request with one uses `Http.send!`, one at a time), because a command line can be read by other users of the machine. A request of the list with such a header (the name in any case) is not sent, and its result is `Failed("credential")` (Design Q228); (2) the other headers go as `-H`, and the body is a temp file in `talon/tmp/` (R-CC2; the caller gives the dir, because the `Fx` has no roots), sent with `--data-binary @<file>`; (3) no `--fail` (a status of 400 or more is an answer) and no `--location` (Talon follows no redirect of the registry, R-IX7); (4) `--proto =https,http` and the URL check of R-RG7; (5) the timeout is `--max-time`. The limit of the list is the count that the rule gives (4 for R-AD35). It is separate from the 8 downloads of R-DA5. A limit of 0 runs 1 request at a time, as `spawn_all!` (Design Q226). The results are in the order of the list, and a failed request does not stop the others. |
| R-DA9 | The timeout of a small request (`http_send!` and each request of `http_all!`, Design Q225) is the time of the whole answer: from the start of the request to the last byte of the body, not to the first byte. It is the one value of basic-cli `Http.send!` (`TimeoutMilliseconds`) and `curl --max-time`. So a request ends in the timeout, and a step that is not a wait keeps the bound of R-CC12. The `Fx` gives the timeout in seconds and `sleep!` in milliseconds (a proposal, R-OUT2). |


### 7.6 Log proofs

The registry has an append-only log of each release and each compiler (Registry R-SG2 to R-SG4). `tln` checks that the release that it writes is a leaf of that log (Design R-SE2, R-SE11, Q640). The tlog math is in `packages/records` (Design Q636 (14)). SHA-512 and Ed25519 verify are in the generic package `roc-ed25519` (Design R-PK10, R-HF12, Q640). The registry has no change for this section (Registry R-AP11).

```mermaid
flowchart TB
    P["pick done: the new values (rows with log_index)"] --> K{"a key for this registry? (R-LV5)"}
    K -->|no| W["ladder, prompts, write (as today)"]
    K -->|yes| C["checkpoint: the kept one if it covers every index, else GET /log/checkpoint (R-LV6)"]
    C --> S["signature with the key (R-LV4)"]
    S --> CO["consistency with the kept checkpoint (R-LV10)"]
    CO --> T["tiles: the kept copy, else GET /log/tile/... (R-LV7)"]
    T --> E["entry at index log_index - 1 equals the row (R-LV2)"]
    E --> I["leaf hash up the tiles to the signed root (R-LV3)"]
    I --> KEEP["keep the checkpoint and the tiles (R-IX8)"]
    KEEP --> W
    S -->|fails| X16["exit 16"]
    CO -->|fails| X16
    E -->|fails| X16
    I -->|fails| X16
    C -->|no answer, behind after the reads| X15["exit 15"]
```

| # | Rule |
| --- | --- |
| R-LV1 | Which releases (Design Q640 (2), (3)). Talon checks each release whose URL the command writes (a new header value, a new `[tools]` lock, a new `tools.json` entry) and whose row came from a registry answer (the closure, Registry R-AP1, R-AP13). This is in `add`, `install`, `update`, `upgrade`, `init`, `tool install`, `tool update`, `x` and the `[tools]` step. Talon also checks each compiler that it installs with the sha256 of `GET /v1/toolchains` (R-CV3), before the download. A value that the header has now is not checked (Design R-SE2). A candidate that is not chosen is not checked. Details (Design Q640, user 2026-11-24, slice 261d): `tool install` checks the chosen app release once, after the app is chosen (R-T10 finds it only after the candidate bundles are read) and before the platform fetch, the build, the prompts and the writes, not each candidate. When `tool install` takes over an `x` entry, the `tools.json` URL from the `x` manifest is checked with its R-AP1 row, as any release written from a registry answer. When the `x` manifest URL has no R-AP1 row (the `x` build came from a direct build, or from an asset that the registry now lists with another hash), there is no take-over: `tool install` builds the registry release and checks it, as when no `x` entry matches (the `x` entry is matched by version only, so without this rule it reached `tools.json` with no log check). `tool update` and the `[tools]` step read only the GitHub list today, so they have no registry row and no check. A compiler is checked in one place: the download of a compiler from a registry list (`RocInstall.offer_noted!`). |
| R-LV2 | Which leaf. The leaf is at tlog index `log_index - 1` (Registry R-SG2). Its entry is in the entry bundle. The entry must have `grp`, `version` and `hash` equal to the row (a compiler: `roc-lang/nightlies:<target>`, the tag and `sha256:<hex>`, Registry R-SG3), and 4 fields with a decimal `time`. The row `url` must be `https://` + `grp` with `{v}` changed to `version`, + `hash` + `.tar.zst` (R-ID2, Registry R-AP15); else exit 16 (T2b). A different entry is exit 16 (T1). |
| R-LV3 | The proof from tiles. The checkpoint has size N, with N >= `log_index`. The root of N comes from the tiles of the edge of N. The leaf hash of the entry must be the hash at its index in the level-0 tile. Each full tile on the path hashes (RFC 6962) to the hash at its place in the tile one level up. The path ends in a tile of the edge of N. No hash from the registry is used without a check against the signed root. A fail is exit 16 (T2). |
| R-LV4 | The signature. The checkpoint text must have a signature line `— <key name> <base64(key id ‖ sig)>` with the name and the key id of the key, and the Ed25519 signature of the note text must verify (the rules of Go `crypto/ed25519`: cofactorless, S below L, the key and R must decode). Other signature lines are ignored. The origin line must equal the key name. A fail is exit 16 (T3). |
| R-LV5 | The key of a registry (Design Q640 (4), (12)). The key text is `<name>+<key id>+<base64 key>` (Registry R-SG4). The sources, in order: the variable `TALON_LOG_KEY` (R-EV30), the setting `log-key` of `config.toml` (R-LY3), the built-in key `registry.roc-talon.org/log+e5942107+AcChrF9eGpi29YDCTnBoS8Jd3xEVR1To+6RRg3korCQy`. A key applies to the registry whose base URL (R-RG7) has the authority `<host>[:<port>]` when the key name is `<authority>/log`. A set key with the name of the built-in key replaces it. A registry with no key has no check and no note. There is no opt-out: no value `off` and no flag. A user whose log is broken uses `--registry direct`, which has no log and no check (R-DI14). A bad value: exit 19 for `config.toml` (T8, R-TF4), exit 2 for `TALON_LOG_KEY` (T8b). When `TALON_LOG_KEY` is set, `log-key` of `config.toml` is not read, so a bad value there is no error (as `registry` in Design Q439; Design Q640, user 2026-11-24). The key text of each source is trimmed of white space at the start and end before the parse (slice 261b). |
| R-LV6 | The checkpoint of a command. All leaves of one command are checked against one checkpoint. Talon uses the kept checkpoint (R-IX8) when its size covers each needed `log_index`: no request. Else it reads `GET <base>/log/checkpoint`. |
| R-LV7 | Requests. `GET <base>/log/checkpoint` and `GET <base>/log/tile/<path>`, each with `User-Agent: tln/<version>` and no other header. Tiles are read one at a time, with the `Fx` call `http_get_bytes!` (TESTING.md 2.3), and a copy is used before a request. Talon writes the checkpoint and the tiles to the copies of R-IX8 only after the proof passes. `--dry-run` also writes these copies and the kept checkpoint: they are caches, as the index copies of R-IX2. It never writes the project files (Design Q640, user 2026-11-24). |
| R-LV8 | When. After the final pick, before the ladder (downloads, probes), before the prompts (R-NI3) and before any write. Also with `--dry-run` and `--no-check` (`--no-check` skips probes, not integrity checks). `tln publish` does not check the leaf of its own release. |
| R-LV9 | A checkpoint behind the release (`log_index` > size). Talon reads the checkpoint again up to 3 more times, with `sleep!` of 2, 4 and 8 s before them (14 s at most). Then it stops with exit 15 (T5, `reason` `behind`). |
| R-LV10 | Append-only. Talon keeps the largest checkpoint that passed. A new checkpoint must contain it: the consistency check from the tiles. At the same size the root must be equal. A smaller new checkpoint is checked the other way. A fail is exit 16 (T4). |
| R-LV11 | Exit codes. 16 `integrity` (R-EC16): a bad signature, a failed inclusion, a failed consistency check, an entry that is not the row, a URL that is not the leaf. 15 `network` (R-EC15): no answer, a 404 or 5xx of the checkpoint (T6) or of a tile of a signed size (T6b), a checkpoint still behind (T5), `--offline` with no kept proof (T7). The log of the built-in registry that does not answer is exit 15 and does not fall back to `direct` (R-RG9 row 2). 19 or 2: a bad setting (R-LV5). |
| R-LV12 | Output. A success has no line and no `--json` member. A failure has the text of T1 to T8b and `error.details` of the catalog (section 3). |
