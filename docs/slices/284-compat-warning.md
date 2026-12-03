# 284 Drop the compat warning for an unknown compat id

Phase: P2. Status: tests (red), 2026-12-03. Stop for the review. Design: Q675, CLI R-GC10 (changed, uncommitted). The slice number 284 and the id Q675 come from the lead.

## 1. Scope

When `roc check` of the empty file touches no `compat-<id>/` dir, Talon records the compat id as unknown (`.talon.json` `compat` is `null`) and prints no warning. The same holds for 2 or more touched dirs (`Several`, widened by the user, 2026-12-03). This is true for roc 0.1.0 and the nightlies that use `files-v2/` (Q669). The warning `warning: the compat id of <id> is not known: roc check touched no compat dir` is removed. Code: `ToolchainReport.report` (the arm `(Installed, Err(Unknown))`), and its doc table. `ManageUpdate.update_report` calls `ToolchainReport` through `Toolchain.report`, so it changes with it.

The `Several` warning is dropped too (see Answers). `learn_compat`, `Toolchain.meta` (`compat: null`) and `ToolchainReport.data` stay as they are: `data` has no compat key today (keys: `id`, `path`, `installed`, `default`), so `--json` never said the compat id is unknown. The record of the unknown id is the `.talon.json` field `compat: null` (L0 row of `Toolchain.meta`, `unknown`, green now and after).

## 2. Plan

| Test | File | What | Rules | State |
| --- | --- | --- | --- | --- |
| L0 new expect | `tests/unit/ToolchainTest.roc` (run in `l0-8.roc`) | `report` with `Err(Unknown)` gives `stderr == []` for `Installed`/`Present` and `Set`/`Kept`, stdout unchanged. `Ok(id)` gives none. `Several` gives no warning either | R-GC10, Q675 | red (the code gives the warning) |
| L0 edited row | same file, the expect of R-OUT2 (`none`) | `Installed`, `Unknown`: `stderr: []` (was the warning) | R-GC10, Q675, R-OUT2 | red |
| L0 edited row | `tests/unit/ManageTest.roc` (run in `l0-1.roc`), `warned` | `update_report` with `installed` and `Unknown`: `stderr: []` (was the warning) | R-GC10, Q675 | red |
| L0 edited rows | `ToolchainTest.roc` `many`; `ManageTest.roc` `several` | `Several`: `stderr: []` | R-GC10, Q675 | red |
| L0 kept | `ToolchainTest.roc` `Toolchain.meta` `unknown` | `.talon.json` has `\"compat\":null` for `Unknown` | R-GC10, R-CV5 | green, unchanged |
| L2 expected stderr | the cases of section 3 | The line `... touched no compat dir` is removed from `expect/stderr`. The `touched 2 compat dirs` line (`roc/ri1-flow`) is removed too | R-GC10, Q675 | red (the real run still prints it; L2 was not run by the test agent, it needs a built `tln`) |

## 3. Old tests that asserted the old rule

L0: `tests/unit/ToolchainTest.roc` (`none`), `tests/unit/ManageTest.roc` (`warned`). Changed.

L2 cases, `expect/stderr` (the line was deleted; 3 files are now empty: `logproof/lp17-compiler`, `logproof/lp17f-duplicate-row`, `registry/cv1-roc-default`):

| Case |
| --- |
| `logproof/lp17-compiler` |
| `logproof/lp17f-duplicate-row` |
| `registry/cv1-roc-default` |
| `registry/rd1-install-listed-release` |
| `registry/rd20-yanked-auto` |
| `registry/rd21-yanked-named` |
| `registry/rd22-yanked-kept-list` |
| `registry/rd25-yanked-member-absent` |
| `registry/rd30-latest-line-registry` |
| `registry/rd5-rows-after-update` |
| `registry/rd9-leaf-time-later-ok` |
| `registry/ri7-named-nightly-unlisted` |
| `roc/bs2-no-pin` |
| `roc/rc12-update-same-day-moves` |
| `roc/rc6-update-release-moves` |
| `roc/rc9-update-named-other-line` |
| `roc/ri1-flow` |
| `roc/ri1-install-unlisted` |
| `roc/ri14-direct-release-list` |
| `roc/ri16-windows-zip` |
| `roc/ri8-auto-never-github` |
| `roc/sf1-named-twin` |
| `roc/sf16-update-safe` |
| `roc/sf19-install-latest-plain` |
| `roc/sf3-twin-no-default` |
| `roc/sf4-auto-never-twin` |
| `roc/sf5-first-seen-twin` |
| `roc/up1-update` |

Files with no change needed: `tests/commands/cases/*/expect/stdout`, the L3 cases (none has the text, grep of `touched no compat`).

Docs that name the old text (slice files 021, 269b, 277) are history; not changed.

## 4. Questions (TW17)

None open.

Answers:

| Id | Answer |
| --- | --- |
| Q675 widened | The user, 2026-12-03: drop the `Several` warning too. When `roc check` touches no `compat-<id>/` dir or 2 or more, the compat id is recorded as unknown and no warning is printed. |

## 5. Deferred

The code agent changes `cli/lib/ToolchainReport.roc` (arm and doc table, `Unknown` gives `[]`) and the comment of `ManageUpdate.update_report`. The comment of R-OUT2 in `ToolchainReport.report` (line `compat` is the answer...) also changes.
