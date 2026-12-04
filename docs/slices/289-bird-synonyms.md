# 289 Bird synonyms, `twig`, themed lines and `tln call`

Phase: P2. Status: done, 2026-12-04. Design: Q676 (synonyms), Q689 (`tln call`), Q690 (themed lines), Q691 (`twig` and the code choices), DESIGN-CLI.md section 1 "Synonyms" (R-SY1 to R-SY33), R-CM19, R-CM26, R-CM27, R-CM28. The user chose the words, the menu text, `twig` and the dir name for `hatch` at the test review. The slice number and the Q ids come from TalonRegistry.

## 1. Scope

| Word | Long form | Levels | Themed line (human output, exit 0, not with --quiet, --json, --dry-run) |
| --- | --- | --- | --- |
| `snatch` | `install` | top, tool, twig, roc | `snatched <alias> <version>`; `snatched <compiler id>` |
| `molt` | `update` | top, tool, twig, roc | `molted <alias> <old> → <new>` (none at the roc level) |
| `drop` | `remove` | top, tool, twig, roc, roc channel | `dropped <alias>` (tool name, compiler id, channel name) |
| `roost` | `list` | top, tool, twig, roc, cache, roc channel | none |
| `hatch` | `init` | top | `hatched app\|package <dir name>` |
| `fly` | `run` | top | none |
| `swoop` | `x` | top | none |
| `land` | `publish` | top | `landed <owner/repo> <version>`, after the `published` lines |
| `twig` | `tool` (group) | top | the lines of the tool level |

- One themed line for each changed entry; none when nothing changed; only when the verb word typed is a synonym.
- Errors, usage, warnings, progress and `--json` data stay plain; the `--json` `command` is the word as typed.
- Hidden: the general help shows no synonym, no `twig`, no `call`; typo hints never suggest them; `scout` is reserved (unknown).
- Each command help lists its synonyms after the other forms (`Also: tln add, tln i, tln snatch`); the tool group help has `Also: tln twig`.
- `tln call [<word>]`: the hand-written menu ("So you speak bird. ..."); `call <word>` prints that word's help; 2 or more words, another word, `--json` or a command flag: exit 2; `--help` wins over a bad flag.

## 2. Tests

| Test | Where |
| --- | --- |
| L0 | `tests/unit/ArgsTest.roc`, `HelpTest.roc` (`l0-5`): the map at each level, unknown levels, `scout`, hints, flags, `call`, `twig`, Also lines, group notes |
| L2 new | `install/sy1-snatch`, `install/sy29-snatch-lines`, `update/sy3-molt`, `remove/sy6-drop`, `publish/sy8-land`, `init/sy4-hatch`, `run/sy2-fly`, `x/sy5-swoop`, `list/sy7-roost`, `cache/sy7-cache-roost`, `roc/sy7-roc-roost`, `roc/sy31-roc-snatch`, `channels/sy31-roc-drop`, `channels/sy9-channel-words`, `tool/sy6-tool-words`, `tool/sy35-twig`, `help/sy14-synonym-help`, `help/sy18-synonym-words`, `help/sy34-call` |
| L2, L3 changed | `help/hp1-command-help`, `help/q7-help` (the Also lines) |

## 3. Verify

- Mutation check: 17 of 18 killed; the survivor (`call --bogus --help` gave exit 2) got a gap test in `sy34`.
- Not covered by a test: `tln call <word> --bogus --help` prints the menu, not the word's help (an edge; noted).
- Close run, 2026-12-04: check fmt selftest l0 l2 l3 all pass.
