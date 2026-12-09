# 299 A project file with no header is a default app

Phase: P2. Status: done, 2026-12-09. Design: Q707 (DESIGN.md). Rules: R-PD8, R-PD18, R-PD19 (CLI). User decisions, 2026-12-09: all header-writing commands add the header; read-only commands work; a file with no `main!` keeps exit 2; `header_added` is always present.

## 1. Scope

A project file with no header and a top-level `main!` is a default app. `roc` runs it on its built-in Echo platform. Talon reads it as `app [main!] {}`.

| Case | Behavior |
| --- | --- |
| No header, top-level `main!` | default app (R-PD8, R-PD18) |
| Read-only command (for example `list`) | works; it reads the file as `app [main!] {}`; no write |
| No header and no `main!` | exit 2 |
| Module header | exit 2 |
| Header-writing command: add, install `<pkg>`, update, upgrade, roc use, upgrade roc | inserts `app [main!] {}` and an empty line at the start of the file, then does its normal edit (R-PD19) |
| Line ends of the inserted text | copy the line ends of the first line |
| Output | one line: `<path>: added the header app [main!] {}`; also with `--dry-run` |
| `--json` | `data.header_added` is always present (true or false) for these commands; not for `init` |

## 2. Code

| File | Change |
| --- | --- |
| `cli/lib/Project.roc` | `check_header`, `is_default_app` |
| `cli/lib/Locked.roc` | `Locked.edit`: `adds_header`, `with_header` |
| `cli/lib/InstallWrite.roc`, `cli/lib/InstallFlow.roc` | write the header; print the line |
| `cli/lib/Report.roc` | `install_data` has `header_added`; `init` keeps `Report.data` |
| `cli/lib/ManageUse.roc`, `cli/lib/RocUse.roc`, `cli/lib/Upgrade.roc`, `cli/lib/Update.roc` | the same for each command |

## 3. Tests

- L0: `tests/unit/ProjectTest.roc`, `tests/unit/LockedTest.roc`, `tests/unit/RunscriptTest.roc` (2 rows now use `helper = 1`, because a file with `main!` is a default app).
- Scenarios: `add/pd19-default-app-add`, `add/pd8-no-header-no-main`, `compilers/pd19-default-app-roc-use`, `compilers/pd19-default-app-upgrade-roc`, `list/pd18-default-app-list`.
- L2 and L3: `"header_added":false` is added to 41 expected files.

## 4. Verify

- Close run, 2026-12-09 (capped): check, fmt, selftest, l0, l2, l3 pass; `install/test.sh` (dash, bash, busybox sh) 124 passed; TW20 budget warnings only.
- A first run found `init` and `hatch` with `header_added` (4 L2 fails). Fixed in `Update.print!`.
