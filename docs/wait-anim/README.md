# Wait animations for tln: the visual reference

Status: the reference of the 4-row wait strips and of the 1-row line (CLI R-DA17 to R-DA20, Design Q701, Q702). The user approved the look on 2026-12-04.

The reference is the Roc code: `cli/lib/Strip.roc` (the strips) and `cli/lib/Progress.roc` (the 1-row line). The Python prototype `research/wait-anim/anim.py` stays in `research/` as the record of the design. It is not the reference.

## Files

| File | What it is |
|---|---|
| `frames/frames.json` | All frames at the widths 80 and 48, with the paint keys. The dump of the Roc code. |
| `preview.html` | Self-contained page. It plays all animations from its own copy of the JSON (a `file://` page cannot read another file). |

## After a change of an animation

Do these steps in the same commit (TESTING.md TW37). The L0 test `tests/unit/StripTest.roc` fails when the committed file is not equal to the dump.

1. Write the dump: `roc tests/unit/l0-26.roc > docs/wait-anim/frames/frames.json`.
2. Put the same text into `preview.html`, in `<script id="frames" type="application/json">`. Write each `</` as `<\/`.
3. Open `preview.html` in a browser for the human review.

`preview.html?still=download-80:20,49,60&fs=28` shows single frames (for screenshots).
Add `&color=0` for no colour, and `&crop=20,60` for columns 20 to 59.

## Where the CLI rules win (R-DA20)

| Item | The prototype | `tln` (the rule) |
|---|---|---|
| Cursor | Hides the cursor | Does not hide the cursor: it has no signal handler to show it again (R-DA14, R-HF8) |
| CJK or non-UTF-8 locale | Final line only | The ASCII 1-row line (R-DA12) |
| Final lines | `✓ roc 0.1.0  95.0 MB  9.9 s` | The lines of R-DA14 (`Progress.end_line`) |
| Text row | Its own numbers | The numbers of the 1-row line, R-DA16 order (TW24 proposal) |
| `minimal` sets | The prototype's line | The 1-row line of `tln` (`Progress.line`), paint `p` under its purple part |
| Colors | Truecolor or 256 colors | 256 colors of the reference palette; the 1-row line purple 99; `NO_COLOR` removes all color (R-DA12) |
| Drawing | Draws on stdout | Draws on stderr only under R-DA11, from 1 s; 4 rows and a width of 40 or more, else the 1-row line (R-DA17) |

## The three animations

| Name | Rows | What happens |
|---|---|---|
| Download strip | 4 (3 art + 1 text) | Two bird feet (side view) walk left to right. The x position is the progress. In the middle, they hop over a box, the digits close round it, and they lift it. The legs leave the top edge. Then the bird takes off: the ground goes down (`─`, then `▁`, then out of view, 0.6 s by time), as if the camera rises with it. In the air the box bobs by time in an inverted cycloid over all 3 picture rows, in half-row steps (`▄`/`▀` over two rows, or `█` in one row): it stays low (the bottom picture row), rises fast, touches the top row for one frame (still in view), and comes back. The legs above it clip at the top edge. Motion lines show it flies. Total not known: when the feet start again from the left, the ground comes back up the same way, then a new box appears. |
| Compile strip | 4 (3 art + 1 text), 20 fps | The camera follows the bird, so the feet stay at 1/3 of the width and the ground (grass `╵`, grains `•`) scrolls. The bird walks or hops, stops, and pecks a burst of 2 to 4 quick pecks. Between the pecks the beak goes back above the top edge. The last peck eats the grain. Then it walks on. Loops for any time. |
| Minimal | 1 | The bird is the progress head: ` ╲✓╱ ` (a check mark with flapping wings) flies to the right, and the filled part is its trail `━`. The rest of the lane is a dim `─`. Bytes and percent are in a fixed column on the right. Total not known, and compile: the bird flies across a blank lane and wraps, with a short fading trail `╌──━━`. |

Key frames (width 80, cut):

```
download: walking (back foot lifted, digits sag)     hop over the box, then land
        ┃                                      ┃          ┃             ┃          ┃
─╮      ┃                ▗▄▄▄▖                ╭┸─╮  ▗▄▄▄▖╭┸─╮            ┃    ▗▄▄▄▖ ┃
───────╺┻━━╸─────────────▝▀▀▀▘─────     ──────────▝▀▀▀▘──────     ────╺┻━━╸─▝▀▀▀▘╺┻━━╸─

download: the grab            carried
      ┃   ┃                         ┏┻▄▄▄┻┓
     ┏┻▄▄▄┻┓                    - - ┗▀▀▀▀▀┛
─────┗▀▀▀▀▀┛─────             ───────────────────
 roc 0.1.0               47.2 / 95.0 MB   50%  8.6 MB/s

compile: one peck, 1 tick each at 20 fps            hop
   ┃      ┃          ┃      ┃     ╲┃     ┃      ┃    ╲━┓          ┃      ┃
   ┃      ┃          ┃      ┃      ╹     ┃      ┃     ╲┃         ╭┸─╮   ╭┸─╮
──╺┻━━╸──╺┻━━╸───•  ╺┻━━╸──╺┻━━╸───•   ╺┻━━╸──╺┻━━╸──'╹'─     ──────────────•──
(out of view)       (half in)              (hit)
 checking main.roc on roc 0.1.0                       2.3 s

minimal
 roc 0.1.0  ━━━ ╱✓╲ ────────────────────────────────────────   5.8/95.0 MB   6%
 roc 0.1.0  ━━━━━━━━━━━━ -✓- ───────────────────────────────  27.2/95.0 MB  29%
 roc 0.1.0                ╌──━━ -✓-                                     27.2 MB
 checking main.roc on roc 0.1.0                  ╌──━━ ╲✓╱                3.0 s
```

## Frame format

A frame is plain data:

```
Frame : { rows : List Str, paint : List Str }
```

- `rows`: the text. Every row has exactly `width` characters, and every character is 1 column wide. `tests/unit/StripTest.roc` checks this for every dumped frame and at 9 widths from 40 to 200.
- `paint`: one key a character, the same length as the row. The key gives the colour (`Strip.sgr`, `Strip.palette`): `f` feet, `k` beak, `b` box, `g` ground and the dim lane, `s` grain, `d` dim text, `t` label, `c` check mark (the bird), `p` the trail. Space is the default colour.
- The text alone must read well. Colour only helps. With `NO_COLOR`, `tln` writes the rows without escapes.

## Compose rules

```
Sprite : List Str          # ' ' is transparent
Item   : { sprite, x, y, paint }
compose : width, height, List Item -> Frame
```

1. Start with an empty grid (`height` x `width` spaces).
2. Draw the items in list order. A later item draws over an earlier one.
3. A space in a sprite is transparent. A sprite cell outside the grid is clipped (x or y can be negative or too large). This lets the feet enter and leave the strip, and lets the beak come in from the top (`y = -2` shows only its tip).
4. The ground is the first item: a row of `▁` at y = 2. Toes on the ground replace the ground character.
5. The text row is not composed. `text_row` puts the label on the left and the numbers on the right, and cuts the label with `…` when the width is small.

Each animation is two pure functions plus `compose`:

| Function | Download | Compile |
|---|---|---|
| state | `{ x, phase (walk, snatch, carry), t, tick, moved }` | `{ c (world x), seg, phase (walk, peck), t, eaten, rng, starts }` |
| `step : State, Input -> State` | `dl_step(s, width, progress or None)` | `cp_step(s)` |
| `scene : State, Width -> List Item` | `dl_scene` | `cp_scene` |

The widths adapt: the box is at `width / 2`, the compile camera is at `width / 3`, the bar takes the free columns. Frames are made at any width from 40 up (dumped at 80 and 48).

In Roc a `Str` is UTF-8 bytes, so the code does not index it. Each sprite row is a `List Str` of one character each (`Strip.Item`), and a row is joined only at the end.

## Sprites

The ground is a light line `─` at the middle of row 2. Feet use heavy lines, so they stay apart from the ground without colour.

| Sprite | Rows | Notes |
|---|---|---|
| `foot` | `" ┃   "`, `" ┃   "`, `"╺┻━━╸"` | Planted, side view. A short back digit (the hallux), a longer front digit, flat on the ground. |
| `foot_up` | `" ┃   "`, `"╭┸─╮ "` | Lifted one row. The digits are light and sag: their tips curl down. |
| `box` | `"▗▄▄▄▖"`, `"▝▀▀▀▘"` | The package, 1 row high, on the ground line. |
| `grab` + `box_held` | `" ┃   ┃ "`, `"┏┻▄▄▄┻┓"`, `"┗▀▀▀▀▀┛"` | The digits close round the box. At y = -1 the legs leave the strip: lifted and carried. |
| `grab_row` + `box_row` | `" ┃   ┃ "`, `"┗█████┛"` | The carried box half a row higher: one full row, the hooks hold its sides. |
| `beak` | `"╲━┓"`, `" ╲┃"`, `"  ╹"` | Side view in line style. The tip `╹` ends on the ground line. y = -1 is half in, y = 0 is a hit. |
| `grain`, `dust`, `trail` | `"•"`, `"' '"`, `"- -"` | |

Walking: the two feet do not cross. (In a side view the feet cross, but at this size two crossed feet read as one foot.) One cycle moves the body 4 columns: the front foot steps 4, then the back foot steps 4. The legs are 7 or 11 columns apart. Each foot is planted at its old place or at its new place; it is drawn lifted (sagging) only during its step. When the bird stops at a multiple of 4, both feet are planted.

## Timing

| Item | Value |
|---|---|
| Frame rate | Download strip and minimal: 10 fps. Compile strip: 20 fps, so that a peck is a quick dip. Each set in `frames.json` has its own `fps`. |
| Download: feet speed | Follows the progress, at most 1.5 columns a tick (smooth when the progress jumps). The snatch is 9 ticks and does not depend on progress; the feet catch up after it. |
| Download: take-off | After the grab the ground goes down by time: `─` (middle of row 2) for 3 ticks, `▁` (bottom of row 2) for 3 ticks, then none. While the ground is in view, the box stays on or above it. |
| Download: carried box bob | By time, not by progress: `BOB` = `[4, 2, 1, 0, 0, 0, 0, 0, 1, 2]` half rows of lift over the bottom picture row, one value a tick (1.0 s a bounce). Keyframes from the inverted cycloid: x = θ − sin θ, height = 4 − 4(1 − cos θ)/2, sampled at even steps of x and rounded to half rows. 0 = the box fills the bottom row; 4 = the box fills the top row. Odd: `▄▄▄` over `▀▀▀▀▀` with the `grab` talons; even: one row `█████` with the `grab_row` hooks `┗ ┛` at its sides. |
| Download, total not known | 1 column a tick. At the right edge the feet start again from the left, with a new box. |
| Compile | Walk 0.3 or hop 0.4 columns a tick. A stop: 6 ticks without the beak, then the burst, then 6 ticks without the beak. One peck is 4 ticks (0.2 s): half in, hit, half in, out of view. Between two pecks of a burst the beak is out of view for a random 0.5 to 1.5 s (10 to 30 ticks), a new value for each gap. Plan `(12 walk, 3 pecks) (8 hop, 2) (16 walk, 4) (8 hop, 2)`, repeated. |
| Minimal wings | 2 ticks a pose: up, level, down, level, two times, then a short glide. 2 s a loop. |
| Minimal, total not known | 0.8 columns a tick, then it wraps. |

### Random gaps

The compile state holds `rng`, the state of a 31-bit LCG: `rng' = (rng * 1103515245 + 12345) & 0x7FFFFFFF` (in Roc: U64 math, then the mask). When the bird stops, `burst_starts` draws one value for each gap, `gap = 10 + (rng >> 16) % 21` ticks, and keeps the start tick of each peck in the state. `step` stays pure, and the same seed (`SEED = 2026`) gives the same frames on every run.
