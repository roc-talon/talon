# 294 Progress engine and the 1-row line (first-run plan W4)

Phase: P2. Status: done, 2026-12-05. Design: Q692 D8, Q695, Q697, Q699, Q700; rules R-DA6, R-DA10 to R-DA16, R-IS5, R-HF13. Plan: `docs/first-run-plan.md` W4. The 4-row strips are slice 295. The user approved the texts and the install edits.

## 1. Scope

- `cli/lib/Progress.roc` (pure): `look` (when to draw: a terminal on stderr, no `--quiet`, no `--json`, TERM not dumb, `progress` not off, not Windows), `due` (frames from 1 s), `line` (the 1-row line: the anim.py bird and trail, or `[=====>   ]` in ASCII; it drops the rate, then the name, to fit the width), `end_line` (`✓ roc 0.1.0  95.0 MB  6.2 s`, `ok` in ASCII), `sum`, `round`, `round_failed`.
- `cli/lib/WaitFlow.roc`: the look is read lazily at the first real wait; the Fx that keeps the tty answer carries it (R-HF1).
- Fx: `tty!` also gives the width (R-HF13: COLUMNS, else `stty size` in the same sh call, else 80); `draw!`; `spawn_all!` and `probes!` take a `watch` callback, and each job result has `ms`.
- Draws: compiler, Zig and package downloads (the sha256 check is in the wait), probe rounds, ladder rounds, tool builds, the proxy. The final line replaces the R-NM6 answer line; a failed wait erases the row. A check that finds errors still ends with `✓ checked ...`.
- config.toml `progress = auto|line|off`; a bad value warns and uses auto.
- install.sh: `curl -#` for the tln download when stderr is a terminal. install.ps1: the Invoke-WebRequest bar on PowerShell 6+ only.

## 2. Tests

| Test | Where |
| --- | --- |
| L0 | `tests/unit/ProgressTest.roc` (driver `l0-25.roc`) |
| L2 new | `progress/d1` to `d19` |
| L2 re-baked | about 180 cases (draw lines, the final line in place of the answer line, one `tty` per command); each diff was checked by script for only those changes |
| L3 | `compilers/dl2-consent-tty` (re-baked), `compilers/dl4-columns-tty` (new: COLUMNS=50 on a real pty) |
| Install | `install/test.sh`, `install/test.ps1` (not run here) |
| Fake | `tests/commands/FakeFx.roc`, `FakeJobs.roc`, `L2Harness.roc` (the new Fx calls) |

## 3. Verify

- Mutation check: 13 of 15 killed; the 2 survivors (the tty answer reuse, COLUMNS in RealFx) got gap tests d18 and dl4, and d19 gives L2 cover of the width cut. d18 run 2 found an R-HF1 bug in `probe --range` (fixed).
- Known gap: registry/sm6-bot-fail-update asks the terminal twice (the second ladder after a dropped tuple; `Fail.again` has a fixed shape). fetch/fe-none and resolve/rs-stale-key-ask did so before this slice.
- Close run, 2026-12-05, on a copy with the slice 296 red tests set back: see the plan row.
