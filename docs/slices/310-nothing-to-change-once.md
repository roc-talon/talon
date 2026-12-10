# 310 `nothing to change` once in a bare upgrade

Phase: P2. Status: tests (red), 2026-12-10. Design: Q718. Rules: R-CH15, R-PH8 (slices 308, 309).

Reason: a bare `tln upgrade` run has 2 parts (slice 308). With an app with no pin and the fork roc on `PATH` (R-PH8) that is the newest, and no package to move, each part prints `nothing to change`. The line is printed twice.

## 1. Decision (user, 2026-12-10)

| Case | Output |
| --- | --- |
| Both parts change nothing | `nothing to change` ONCE, at the end |
| Only one part changes nothing | The own line of that part, as today (`<id> is the newest`, `nothing to change`, the 309 line `... is newer than ... The pin stays.`) |
| `--dry-run`, both parts change nothing | `nothing to change`, then `dry run: nothing was written` (the order of the case `up309-upgrade-young-pin`) |
| The 309 line, then the package part with nothing to change | Stays: both lines are printed (the 309 line is not `nothing to change`) |

## 2. Tests

| Layer | Case and step | Rules | State |
| --- | --- | --- | --- |
| L3 | `compilers/up308-bare-upgrade-path-newest` step `app2` (`tln upgrade`) and step `app2` with `--dry-run`: PATH roc R2 is the newest, no pin, jb is 1.1.0 already | R-CH15 R-PH8 Q718 | red: `nothing to change` is printed twice |

Existing steps checked, no edit needed (none prints the line twice today): `up308-bare-upgrade-path-newest` app and pkg (compiler `nothing to change`, then jb moves: one line); `up308-bare-upgrade-pins` a7 (the same); `up309-upgrade-young-pin` p3 and p4 (the 309 line, then the package `nothing to change`: stays); `ph8-path-fork-upgrade-newest` (`upgrade roc` alone).

## 3. Decision on Q310-1 (user, 2026-12-10)

Both lines stay when the compiler part prints `<id> is the newest` and the package part prints `nothing to change`: `<id> is the newest` names the build, so it is not the same text. Only 2 identical `nothing to change` lines become one. Guard (green today): `up308-bare-upgrade-pins` step e1.

## 4. For the code agent

When the compiler part gives `nothing to change` (PATH roc, no pin) and the package part gives `nothing to change`, print the line once, at the end, before `dry run: nothing was written`. Do not edit the tests.
