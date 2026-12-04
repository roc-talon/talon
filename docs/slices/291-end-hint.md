# 291 Install end hint (first-run plan W1)

Phase: P2. Status: done, 2026-12-04. Design: Q692 D9, Q693, rule R-ST20. Plan: `docs/first-run-plan.md` W1. The user approved that our agents edit the banner line of `install/install.sh` and `install/install.ps1`.

## 1. Scope

- At the end of a successful `tln setup` (not `--quiet`, `--json`, `--check`), the last stderr block:
  - bin dir not on PATH: `To use tln in this terminal, run:` / the PATH line (sh, bash, zsh and an unknown shell: `export PATH="<bin>:$PATH"`; fish: `fish_add_path "<bin>"`; Windows: `$env:Path = "<bin>;$env:Path"`) / `or open a new terminal. Then:` / `  tln init my-app`;
  - on PATH: `To start a project, run:` / `  tln init my-app`.
- `Setup.on_path_in`: on Windows reads `Path` in any case, splits on `;`, compares dirs without case (bug fix: before, it split on `:`).
- install.sh and install.ps1: the banner no longer prints "(DESIGN-CLI.md 6.7)".

## 2. Tests

| Test | Where |
| --- | --- |
| L0 new | `tests/unit/SetupHintTest.roc` (driver `l0-23.roc`): the forms per shell and OS, on PATH, `on_path_in` on Windows and Unix, no design names |
| L2 new | `setup/st18-end-hint-silent`, `st19-end-hint-windows`, `st20-end-hint-windows-on-path` |
| L2 changed | stderr of setup/st1 to st17 (most), registry/rd31 to rd37 (the hint at the end) |
| L3 | `setup/st1-setup-real`, `st2-login-shells` (changed); `setup/st3-end-hint-last` (new: with `2>&1` the hint is the last text) |
| Install | `install/test.sh` and `install/test.ps1` (not run here): the output names no design file |

## 3. Verify

- Mutation check: 10 of 11 killed; the survivor (hint before the report lines) got the gap test `st3-end-hint-last`.
- Close run of 291 and 292, 2026-12-04: check fmt selftest l0 l2 l3 and install/test.sh (118) pass.
