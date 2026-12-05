# 295 Wait strips for bird words (first-run plan W5)

Phase: P2. Status: done, 2026-12-05. Design: Q692 D8, Q695, Q701, Q702; rules R-DA10, R-DA12, R-DA13, R-DA17 to R-DA20, R-HF13; TESTING.md TW37. Plan: `docs/first-run-plan.md` W5. The user approved the tests and texts; talon-76 (the author of the prototype) agreed to the move.

## 1. Scope

- `cli/lib/Strip.roc` (pure): the port of `research/wait-anim/anim.py` (the approved look of 2026-12-04): frames of exactly `width` cells, compose with space as transparent and clipping, sprites, the LCG (seed 2026), the download strip (10 fps) and the compile strip (20 fps), the text row (label left, numbers right, `…` cuts the label), the palette (strips) and purple 99 (the 1-row line), `dump`.
- A bird-typed command on a terminal of 40 columns and 4 rows or more draws the 4-row strip; otherwise, and for plain commands and the proxy, the 1-row line of slice 294.
- Fx: `tty!` also gives the height (LINES, else `stty size`, else 24); the watch of `spawn_all!` and `probes!` carries a state.
- The reference moves to `docs/wait-anim/` (`preview.html`, `README.md`, `frames/frames.json` dumped by `roc tests/unit/l0-26.roc`). `anim.py` stays in `research/wait-anim/` as the record.

## 2. Tests

| Test | Where |
| --- | --- |
| L0 | `tests/unit/StripTest.roc` (driver `l0-26.roc`): 65 picture pins from the prototype, text rows, compose, LCG, palette, widths at 40, 41, 48, 55, 56, 80, 81, 133, 200, and TW37 (the committed frames.json equals `Strip.dump`) |
| L2 | `progress/d20` to `d24` (strip, short terminal, fail, compile strip, color); `d10` (width 39) |
| L3 | `compilers/dl5-lines-tty` (LINES=3 gives the 1-row line, LINES=10 the strip, on a real pty) |
| Tool | `tests/fixtures/wait-anim/pins.py` makes the pins from anim.py (read only) |

## 3. Verify

- Mutation check: 14 of 15 killed; the survivor (the real `tty!` ignored LINES) got the gap test `dl5-lines-tty`.
- Close run, 2026-12-05: see the plan row.
