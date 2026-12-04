# 285 CLI naming errata and `--allow-downloads` for tool update and rebuild

Phase: P2. Status: done, 2026-12-04. Design: Q677 (errata N1 to N9, N13, N29 of the naming audit), Q679 (folded in by the user). The slice number and the Q ids come from TalonRegistry (design pushed as 21e6a770).

## 1. Scope

| Part | Change | Rules |
| --- | --- | --- |
| N6 | `tln roc update --help`: `Usage: tln roc update [nightly\|stable\|<channel>]`; the `<channel>` row starts `nightly, stable, or the name of a user channel` (TW24 text, approved at the test review). | R-CM26, Q671 |
| N29 | `tln tool remove --help`: `--dry-run`, `--remove-tools` and `--keep-all` end with ` (tln tool remove talon only)`. No other command has the note. | R-FL12, R-NI10, R-RM4 |
| N7 | README `--yes` row: yes to a yes/no prompt (also when the default is no), the default option of a prompt with options, no consent to share. Edited by the lead. | R-FL2, R-NM8 |
| Flag table | New L0 test: each (flag, command) pair of the R-FL12 table in DESIGN-CLI.md is accepted by `Args.allowed`, and each pair that the code accepts is in the table. Global and resolve flags are out of scope. | R-FL12 |
| Q679 | `--allow-downloads` answers the download prompt R-NI17 of `tln tool update` and `tln tool rebuild`: no prompt at a terminal or in CI, and it wins over `TALON_AUTO_INSTALL=no` as `--yes` does. The stop texts name `--allow-downloads` and `TALON_AUTO_INSTALL=yes` (R-DL4). `ToolUpdate.prompt` is `Required(["--allow-downloads", "TALON_AUTO_INSTALL=yes"])`. `tln tool rebuild --help` gets a Flags block. | R-NI17, R-NR6, R-DL4, R-DL5, R-FL12 |

## 2. Tests

| Test | File | Rules |
| --- | --- | --- |
| L0 new | `tests/unit/FlagtableTest.roc` (driver `l0-22.roc`, new): parser guard, spec to code, code to spec | R-FL12 |
| L0 changed | `tests/unit/HelpTest.roc` (`l0-5`): `roc_update_lines`, 2 new expects for the talon-only note and its guard | R-CM26, R-FL12 |
| L0 changed | `tests/unit/ToolSourceTest.roc` (`l0-4`): `ToolUpdate.want` texts, `ToolUpdate.prompt` | R-DL4, R-NR6 |
| L2 new | `tool/q679-tu-allow-tty`, `q679-tu-allow-ci`, `q679-tu-allow-auto-no`, `q679-tr-allow-ci` | R-NI17, R-DL5, R-T25 |
| L2 changed | `help/hp1-command-help`, `tool/tu1-update`, `tool/tr1-rebuild` | R-CM26, R-DL4 |
| L3 changed | `help/q7-help` | R-CM26 |

## 3. Verify

- Mutation check, flag table and help: 6 of 6 killed (a new code flag, a wider allow, a spec row the code refuses, a lost table marker, the note on a wrong command, a lost note).
- Mutation check, Q679: 5 of 6 killed. The survivor (any option in `args.options` counts as consent) is equivalent today: `tool update` refuses `--from-source` (its only other option) before the consent step unless the operand is `talon`, and `tool rebuild` has no other option.
- Close run, 2026-12-04: check fmt selftest l0 l2 l3 all pass.
