# 287 Newer-format hint, `tln setup --check`, and the install read check

Phase: P2. Status: done, 2026-12-04. Design: Q681 (from F1 of the state upgrade audit), Q686, Q687, Q688 (rulings on the test questions). The user approved that our agents take `install/install.sh` and `install/install.ps1` for this slice (the install owner session is gone). The slice number and the Q ids come from TalonRegistry.

## 1. Scope

| Part | Change | Rules |
| --- | --- | --- |
| Exit-19 text | A file of a newer format (tools.json, share.json, projects.json, compat.db) adds `, or move <path> away to start fresh`. The projects.json warnings that do not stop get it too. The link-* `.talon.json` keeps the old text (`TalonFile.open_plain`). | R-TF3, Q681, Q686 |
| `tln setup --check` | Reads the 3 JSON files and the compat.db `user_version` (new `Fx.db_user_version!`: read-only, `immutable=1`, no WAL files, no lock, a missing file is 0). Writes nothing. One stderr line per bad file, in file order. Newer: 19 with the hint. Not parsed: 19, no hint. Cannot read: 18, `cannot read <path>`. Mixed: 19 wins (the user's decision). `--replace-roc`, `--no-modify-path` with `--check`: exit 2. `--json`: catalog row in DESIGN-CLI.md. | R-IS6, R-CM18, R-FL12, R-TF2, R-TF6, R-J2, Q687, Q688 |
| install.sh, install.ps1 | Before the rename, run `<new tln> setup --check`. On 19: keep the old tln and its links, print the check's stderr and 2 lines (approved TW24 text), exit 19. Any other code goes on as today (2 is an older tln). No check on the R-IS12 path. install.ps1: the check is before the R-ST10 rename. | R-IS6, R-IS7, R-IS12, R-ST10 |
| Test tool | `tests/tools/mk-probe-share.sh`, `mk-publish.sh`: the compat.db text gets the hint (approved by the user). | |
| Install test G1 | A cut that is the whole script (only trailing whitespace missing) is skipped, so G1 does not fail by chance at size minus 1. | R-IS |

## 2. Tests

| Test | Where | Rules |
| --- | --- | --- |
| L0 | ToolManageTest, ToolnewerTest, ToolTest, TalonUpdateTest, BinrecordTest, SetupTest (also `Setup.check`, `check_exit`, `read`), ShareTest, TalonfileTest, ProjectsTest, DbTest, SharequeueTest | R-TF3, R-IS6 |
| L2 changed | cc1-store, cv1-pins, sh10-queue-errors, pu5-compat-too-new, ev1-why, ps7-share-file-faults, gc8-projects-input, pd3-record-newer, pd1-record-newer | R-TF3 |
| L2 new | `setup/sc1` to `sc8` (ok, one newer, several newer, not parsed, unreadable, db fails, `--json` error, `--json` ok); `FakeDb.user_version!` and its FakeFx wiring | R-IS6 |
| L3 | `compilers/cv1-first-seen`, `files/tf-bad-projects-json` (changed); `setup/sc9-check-real-db` (new, real SQLite: no file made, bytes unchanged, no -wal/-shm) | R-TF3, R-IS6 |
| Install | `install/test.sh` R-IS6 cases on dash, bash, busybox sh; `install/test.ps1` R-IS6 cases (Windows CI only, not run here) | R-IS6 |

## 3. Verify

- Mutation check, text: 5 of 5 killed (hint on links, hint missing on compat.db or the JSON files, a fixed word or the dir in place of the path).
- Mutation check, `setup --check` and install.sh: 12 of 12 killed. Notes: 18-over-19 and `--replace-roc` are caught only by L0; the `immutable=1` open and "a missing db is not made" only by L3 sc9.
- Not tested here: install.ps1 and the Windows `file:///C:/...` URI of `immutable_uri` (no Windows L2/L3 in CI).
- Close run with slice 290, 2026-12-04: see the plan row.
