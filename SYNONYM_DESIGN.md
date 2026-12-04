# Talon design: bird-of-prey synonyms

Status: proposal. This file is not yet part of `DESIGN.md`. To adopt it, three things are needed:

| # | Change |
| --- | --- |
| 1 | A Design Q. The id is given by the TalonRegistry session, which owns `DESIGN*.md` and the Q ids. Q676. |
| 2 | Changes to R-CM19 (aliases), R-CM26 (help) and R-CM27 (typo hints) in `DESIGN-CLI.md` section 1. |
| 3 | A change to the usage line in `cli/lib/Help.roc`. |

A rule id `R-SY<n>` is a rule of this file. The source of the choices is `.tmp/reports/bird-verbs.md`. The user made the decisions in sections 1, 2 and 4 (marked "decided"). Section 6 lists what the user must still confirm.

## 1. Synonym table

A synonym is an alias (R-CM19). The long form stays. The table lists the final set.

| Id | Command (long form and old aliases) | Synonym | Levels where it works | Message form (proposal, open item 5; default: the long-form message, R-SY15) | Why | State |
| --- | --- | --- | --- | --- | --- | --- |
| R-SY1 | `install` (`add`, `i`) | `snatch` | top, `tool`, `roc` | `snatched parser 2.0.0` | A bird snatches its quarry: take it and bring it in. It also fits "fetch all" (`tln snatch` with no names, R-CM2). `grab` has no bird image. `catch` reads as `try`/`catch`. | decided |
| R-SY2 | `run` | `fly` | top | not used (past form `flew` is irregular) | Make the script go. 3 letters. | decided |
| R-SY3 | `update` (`up`) | `molt` | top, `tool`, `roc` | `molted parser 1.1.0 to 1.2.0` | A bird molts: old feathers go, new ones of the same kind come. This is the meaning of update (new versions in the same range). | decided |
| R-SY4 | `init` | `hatch` | top | `hatched app foo` | An egg hatches: a new app starts. | decided |
| R-SY5 | `x` | `swoop` | top | not used | One fast dive and it is gone: build an app, run it one time. | decided |
| R-SY6 | `remove` (`rm`) | `drop` | top, `tool`, `roc`, `roc channel` | `dropped parser` | The bird drops what it carries. Plain English: a user can guess it. | decided |
| R-SY7 | `list` (`ls`) | `roost` | top, `tool`, `roc`, `cache`, `roc channel` | not used | The flock at its roost is the closure. `ls` has 2 letters, so the gain is small. | optional |
| R-SY8 | `publish` | `fledge` | top | `fledged parser 1.2.0` | A young bird leaves the nest: the package goes out. It runs only in GitHub Actions, so the value is low. | optional |

R-SY9: The levels in the table follow R-CM19. A synonym works at each level where its long form exists, and at no other level. `tln roc snatch` is `tln roc install`. `tln cache snatch` is an unknown word (R-CM27).

R-SY10: A synonym is a command word only. It is not a flag value, not a package name and not an alias of a header entry (R-CM2 `--as`).

## 2. Policy

All rules here are decided, unless the section 6 marks them.

| Id | Item | Rule | Reason |
| --- | --- | --- | --- |
| R-SY11 | Aliases only | A synonym is an alias. Each long form stays. No command is renamed. | Users of bun, npm and cargo know the plain names. Docs and search results use them. |
| R-SY12 | Same command | A synonym and its long form take the same arguments and the same flags (R-FL12), and give the same exit codes. | One code path. One test set for the command. |
| R-SY13 | `tln --help` | The command list (R-CM26) does not show a synonym. At most one last line may point to them. | The general help is where a new user learns the plain names. |
| R-SY14 | Per-command help | The help of a command adds its synonyms to the "also:" list (R-CM26), for example `(also: add, i, snatch)`. `tln snatch --help` prints the help of `install`. | A user who types a synonym sees the long form. |
| R-SY15 | Output and errors | Output, error text and the usage name the long form (R-CM19). | Logs stay stable for scripts and for support. |
| R-SY16 | `--json` | The `command` member is the word as typed (Q262-8). `tln snatch --json` gives `"command": "snatch"`. | Q262-8 is not changed. A script that reads `command` must accept a synonym. |
| R-SY17 | Templates and docs | The `tln init` templates (including the CI file), the README and the examples in the design files use the plain names only. | A CI log is read by people who do not know the theme. |
| R-SY18 | Typo hints | The candidate set of R-CM27 (Q262-1) has the long forms and the old aliases. It does not have a synonym of this file. The hint prints the long form. | `batch` stays a hint for `patch`, not a tie with `hatch` (distance 1). |
| R-SY19 | Shell completions | Completions list the plain names first. A synonym completes only when its first letter is typed. | The Tab list stays short. |
| R-SY20 | No switch | There is no config key to turn synonyms on or off. | A key adds a test matrix for little gain. |

R-SY21: A synonym must not be the same word as a command, an alias, a common shell command, or a word in the Q262-1 table of words from other tools. The 8 words of section 1 pass this check. The closest pair of two synonyms is `fly` and `ls` (distance 2).

## 3. Output words

All text here is a proposal for the human review (R-OUT2). It is for human output only: never in `--json`, never in errors, never with `--quiet`.

| Id | Place | Text | State |
| --- | --- | --- | --- |
| R-SY22 | End of a good `install` | `landed: 3 packages` | optional |
| R-SY23 | End of `init` | `hatched app foo` | optional |

R-SY24: Progress lines, `verify` and `audit` output, and `tln --version` stay plain. A CI log and a script read them. If the user takes no synonym, the user takes no output word.

## 4. Reserved words and commands with no synonym

R-SY25: `scout` is reserved (decided). No command uses it now. It is kept free for a possible future search command. Talon has no `search` or `build` command (`roc` builds), so those two have no synonym.

| Id | Command | Reason for no synonym |
| --- | --- | --- |
| R-SY26 | `upgrade` | `update` and `upgrade` are already confused (UX2, slice 262). A second pair (`molt` and a word for `upgrade`) makes it worse. |
| R-SY27 | `outdated` | No bird verb means "show what is behind". `scout` reads as "search" and is reserved. |
| R-SY28 | `why` | 3 letters and exact. `track` reads as "start to track". |
| R-SY29 | `verify`, `audit` | CI and safety commands. Plain words are better in a log and in a workflow file. |
| R-SY30 | `patch`, `probe`, `path`, `cache`, `setup`, `yank`, `move`, `share`, `help` | Rare or exact. A bird verb hides the meaning. `cache gc` and `cache clean` delete data: no cute name. |
| R-SY31 | `roc use`, `roc default` | Short and exact. They get `snatch`, `molt`, `drop` and `roost` by R-SY9. |

## 5. Rejected words

| Word | For | Reason |
| --- | --- | --- |
| `grab` | install | No bird image. `snatch` is chosen (decided). |
| `catch` | install | Reads as `try`/`catch`. |
| `hunt` | install, search | Means "look for", not "take". Kept for search. |
| `bind` | install | Bash builtin and a code term. |
| `nab`, `seize` | install | Police slang. Heavy legal sense. |
| `soar` | run | `fly` is shorter and means "go" more directly. |
| `preen` | update, verify, cache gc | Means "tidy". |
| `moult` | update | British spelling. One spelling only. |
| `nest` | init, setup | "Nested" is a code term. Fallback for `init` only. |
| `stoop`, `strike` | x | Read as "bend down". Read as an error or a work stop. |
| `shed`, `release` | remove, publish | "Shed" is a building. "Release" is a key Talon noun. |
| `flock`, `watch` | list, audit | Linux commands (`flock` is used on this machine). |
| `perch`, `mews` | list, path | One bird, not a list. Nobody can guess `mews`. |
| `track` | why | Reads as "start tracking". |
| `talon`, `claw`, `roc` | any | The tool name, or the compiler and the `tln roc` group. |
| `caw`, `squawk`, `screech` | any | Silly in a CI log. |
| Replace the plain names | all | Breaks habits, docs, search results and existing CI files. |

## 6. Open items for the user

| # | Item | Default if the user does not answer |
| --- | --- | --- |
| 1 | `roost` for `list` (R-SY7) | Not added. |
| 2 | `fledge` for `publish` (R-SY8) | Not added. |
| 3 | Output words `landed: N packages` and `hatched app foo` (R-SY22, R-SY23) | Not added. |
| 4 | The last line of `tln --help` that points to the synonyms (R-SY13) | No line. |
| 5 | Message forms for `snatch`, `molt`, `drop` and `fledge` in section 1 (R-OUT2 proposals) | The messages of the long forms. |
