import lib.Strip
import lib.Progress
import "../../docs/wait-anim/frames/frames.json" as committed : Str

StripTest :: [].{}

# Slice 295 (docs/first-run-plan.md W5; Design Q692 D8, Q695, Q701; CLI R-DA10, R-DA12, R-DA13, R-DA17 to R-DA20; TESTING.md TW37). The 4-row wait strips: the pure part.
# The picture rows (rows 0 to 2) and their paint keys of each pinned frame are the output of the approved reference `research/wait-anim/anim.py` (the user approved the look on 2026-12-04):
# they are equal to the frames of `research/wait-anim/frames/frames.json`. The text row (row 3) is a TW24 proposal. The generated part at the end of this file is made by
# `python3 -I tests/fixtures/wait-anim/pins.py test`. This module calls a module that does not exist yet (red on purpose: a compile error), so it has the driver tests/unit/l0-26.roc.
#
# New module (proposed; the code agent may dispute it, TW18): `cli/lib/Strip.roc`, pure. The type `Strip` is the state of one strip (opaque). `Wait` is `Progress.Wait` (slice 294).
#
# | Function | Signature | Rule |
# | --- | --- | --- |
# | `Strip.Frame` | `{ rows : List(Str), paint : List(Str) }`: each row has exactly `width` one-column characters, and `paint` has one key for each character | R-DA19 |
# | `Strip.Item` | `{ cells : List(List(Str)), x : I64, y : I64, paint : Str }`: a sprite (each row a list of one-character strings), its place, its paint key | R-DA19 |
# | `Strip.compose` | `U64, U64, List(Strip.Item) -> Strip.Frame` (width, height): the items in order on a grid of spaces, a space is transparent, cut at the edges | R-DA19 |
# | `Strip.text_row` | `U64, Str, Str -> { row : Str, paint : Str }` (width, left, right): the reference `text_row` (label `t`, numbers `d`, `…` cuts the label) | R-DA17 |
# | `Strip.lcg` | `U64 -> U64`: `(r * 1103515245 + 12345) & 0x7FFFFFFF` | R-DA19 |
# | `Strip.seed` | `U64`: 2026 | R-DA19 |
# | `Strip.burst` | `U64, U64 -> { rng : U64, starts : List(U64) }` (rng, pecks): the reference `burst_starts` | R-DA19 |
# | `Strip.download` | `U64 -> Strip` (width): the start state of a download strip (the reference `dl_init`) | R-DA17 |
# | `Strip.compile` | `U64 -> Strip` (width): the start state of a compile strip (`cp_init`, the seed 2026) | R-DA17 |
# | `Strip.step` | `Strip, Progress.Wait -> Strip`: one frame (`dl_step` with the progress `done / total` of the wait, or no progress with `Err(Unknown)`; `cp_step`) | R-DA19 |
# | `Strip.scene` | `Strip -> List(Strip.Item)`: the picture items (`dl_scene`, `cp_scene`) | R-DA19 |
# | `Strip.frame` | `Strip, Progress.Wait -> Strip.Frame`: `compose` of the scene (3 rows), then the text row of the wait | R-DA17, R-DA19 |
# | `Strip.tick` | `Strip, Progress.Wait -> Strip`: steps to the frame `ms * fps // 1000` of the wait (10 fps download, 20 fps compile), each step with that wait; never back | R-DA13, R-DA17 |
# | `Strip.style` | `{ look : [Off, Line({ ascii : Bool, color : Bool })], bird : Bool, setting : [Auto, Line, Off], width : U64, height : U64 } -> [Off, Line({ ascii : Bool, color : Bool }), Strips({ color : Bool })]` | R-DA10, R-DA12, R-DA17, R-DA20 |
# | `Strip.sets` | `{} -> List({ name : Str, width : U64, fps : U64, frames : List(Strip.Frame), final : Str })`: the animations of the visual reference | R-DA18, TW37 |
# | `Strip.palette` | `List((Str, Str))`: the paint key and its color (`#rrggbb`) for `_paint` of the dump | R-DA18 |
# | `Strip.dump` | `{} -> Str`: the text of `docs/wait-anim/frames/frames.json` | R-DA18, TW37 |
# | `Strip.sgr` | `Str -> Str`: the SGR parameters of a paint key (Design Q702: the 256-color codes of the reference `PAINT`; `1` for bold); empty for the key space | R-DA12, R-DA17 |
# | `Strip.paint_row` | `Str, Str -> Str` (row, paint): each run of one key with a style is `ESC[<sgr>m<cells>ESC[0m`; cells of a key with no style have no escape (with `NO_COLOR` the row is drawn as it is) | R-DA12, R-DA17 |
#
# The port (notes for the code agent; the pins below hold only when they are true):
# - Python floats are F64. Use F64 with the operations of the reference in the same order, so each frame is the same bit for bit: the progress is `done.to_f64() / total.to_f64()`,
#   the target `-10 + progress * (width + 10)`; the compile walk adds 0.3 or 0.4 (a sum of 0.3 in F64 is not 12 after 40 steps). Python `round` rounds a half to even. `//` on a negative
#   number rounds down (`math.floor`).
# - `ground_row`: `((u * 2654435761) >> 7) & 15` with a negative `u` (the camera starts left of 0): Python shifts a negative number down (arithmetic), so use I64.
# - The state of a strip goes from one tick of the poll loop to the next: a callback cannot keep it (TESTING.md 2.1). The fake `Fx` (tests/commands/FakeFx.roc, FakeJobs.roc) carries it:
#   `watch` of `spawn_all!` is `{ sizes, start, tick! : s, { ms, sizes } => s }`, of `probes!` `{ start, tick! : s, { ms, ended } => s }`, and `tty!` gives `height` too (TW17 question 1).
#   The fake is generic in `s`; `cli/lib/Fx.roc` names one concrete type. A scratch check (`Fx` imports `Strip`, `Strip` imports `Progress`) is an import cycle (`Progress` -> `Toolchain` -> ... -> `Fx`),
#   so the type of the state must come from a module that does not import `Progress` (with a `List(U8)` stand-in, the fake compiles and only `WaitFlow` fails).
# - At each tick: `Strip.tick` with the wait of the tick, then a frame from 1 s (R-DA11): the first `draw!` with `up` 0 and the 4 rows, each next `draw!` with `up` 3 (R-DA13).
# - The end (R-DA14, R-DA20, from the shape of `draw!`: cursor up, rows, a line end between rows): with a strip on the screen, the final line is `draw!` `up` 3 with the final line and 3 empty rows,
#   then `draw!` `up` 2 with one empty row (the cursor is under the final line). A failed wait: `draw!` `up` 3 with 4 empty rows, then `draw!` `up` 3 with one empty row (the cursor is on the first
#   row, the error follows there). With no frame on the screen (a wait under 1 s): as in slice 294 (`up` 0). No cursor hide (R-DA20, R-HF8). The L2 cases progress/d20 to d23 show it.
# - The dump (TW37, R-DA18): `roc tests/unit/l0-26.roc > docs/wait-anim/frames/frames.json` (the driver prints `Strip.dump({})`). `docs/wait-anim/preview.html` reads its own copy of the JSON
#   in `<script id="frames">` (a browser does not let a `file://` page fetch a file): the dump step also puts the same text there (README of docs/wait-anim).
#
# TW24 proposals (the human accepts or changes them at the review):
# | Item | Proposal |
# | --- | --- |
# | The text row of a download, total known | `<name>` left; right `<done>/<total> <unit>  <pct>%  <rate>/s` (the numbers of the 1-row line, R-DA16 order); under width 56 the rate goes (the reference rule) |
# | The text row of a download, no total | `<name>` left; right `<done>` (R-DA13: the bytes only; the reference also had the rate) |
# | The text row of a check, a build | `checking <label>`, `building <label>` left (as the 1-row line); right `<s> s` (`Progress` seconds, no pad) |
# | The sets of the dump | the names, the order and the fps of the reference: `download-W`, `download-unknown-W`, `compile-W`, `minimal-W`, `minimal-unknown-W`, `minimal-compile-W` for W = 80, then 48 |
# | The inputs of the dump | the 100 ticks of the reference's fake download (`inputs` below, ms `(i + 1) * 100`); the compile strip 200 frames, ms `(i + 1) * 50`; the label `main.roc on roc 0.1.0` |
# | The `minimal` sets | the 1-row line of slice 294 (`Progress.line`, UTF-8, no color, frame `ms // 100`), not the prototype's own line (R-DA18: the page shows what `tln` draws); paint `p` under the colored part |
# | The final lines of the dump | `Progress.end_line` at 10.0 s: `✓ roc 0.1.0  95.0 MB  10.0 s`, `✓ checked main.roc on roc 0.1.0  10.0 s` |
# | The JSON form | the reference's: no spaces, the characters as they are (no `\u` escapes), keys in the order of `sets`, then `_paint` (each key with a color) and `_fps` 10 (`json` below) |
#
# TW17 questions (stop that part until answered):
# 1. The terminal height (R-DA17: "4 rows"). Answered (Design Q702, waiting for the user's OK) as proposed: `LINES` (a number above 0), else the rows of the `stty size` of R-HF1, else 24; Windows
#    `LINES`, else 24 (R-HF13). The fake does this; L2 d21.
# 2. The colors of the strips. Answered by TalonRegistry (Design Q702, waiting for the user's OK): the strips use the reference palette (the 256-color codes of anim.py `PAINT`), the 1-row line
#    keeps purple 99, `NO_COLOR` takes away all color. The rows under "color" below and the L2 case progress/d24-bird-strip-color check it. The form of the escapes is a TW24 proposal.

total = 95_000_000

# The 100 ticks of the reference's fake download (anim.py `fake_download`), the bytes rounded to whole bytes. Each pin uses them as the done bytes of tick i (ms `(i + 1) * 100`).
inputs : List(U64)
inputs = [1011656, 2103705, 3272944, 4513089, 5815032, 7167199, 8556016, 9966446, 11382591, 12788326, 14167940, 15506764, 16791754, 18012014, 19159226, 20227988, 21216022, 22124270, 22956854, 23720914, 24426320, 25085282, 25711860, 26321407, 26929952, 26980535, 27031118, 27081700, 27132283, 27182866, 27233449, 27284031, 27334614, 27385197, 28596802, 29874315, 31207138, 32582467, 33985803, 35401532, 36813543, 38205877, 39563357, 40872195, 42120545, 43298969, 44400820, 45422502, 46363614, 47226969, 48018480, 48746923, 49423588, 50061832, 50676539, 51283537, 51898956, 52538594, 53217282, 53948295, 54742819, 55609513, 56554155, 57579417, 58684756, 59866437, 61117683, 62428940, 63788267, 65181800, 66594317, 68009837, 69412258, 70786002, 72116633, 73391436, 74599919, 75734235, 76789494, 77763959, 78659111, 79479595, 80233033, 80929719, 81582210, 82204824, 82813072, 83423036, 84050730, 84711462, 85419221, 86186124, 87021927, 87933642, 88925252, 89997558, 91148140, 92371461, 93659081, 95000000]

label = "main.roc on roc 0.1.0"

# The wait of download tick i (from 0).
dl_wait : U64, U64, Bool -> [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })]
dl_wait = |i, done, known| Download({ name: "roc 0.1.0", done, total: if (known) Ok(total) else Err(Unknown), ms: (i + 1) * 100 })

check_at : U64 -> [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })]
check_at = |ms| Check({ label, ms })

# Step, then draw: the frames of the reference `download_frames` (100 ticks).
download_run : U64, Bool -> List(Strip.Frame)
download_run = |width, known| {
	var $s = Strip.download(width)
	var $out = []
	var $i = 0
	for done in inputs {
		wait = dl_wait($i, done, known)
		$s = Strip.step($s, wait)
		$out = $out.append(Strip.frame($s, wait))
		$i = $i + 1
	}
	$out
}

# The frames of the reference `compile_frames` (n ticks at 20 fps).
compile_run : U64, U64 -> List(Strip.Frame)
compile_run = |width, n| {
	var $s = Strip.compile(width)
	var $out = []
	var $i = 0
	while $i < n {
		wait = check_at(($i + 1) * 50)
		$s = Strip.step($s, wait)
		$out = $out.append(Strip.frame($s, wait))
		$i = $i + 1
	}
	$out
}

# The state after k steps.
download_after : U64, Bool, U64 -> Strip
download_after = |width, known, k| inputs.take_first(k).fold(
	{ s: Strip.download(width), i: 0 },
	|acc, done| { s: Strip.step(acc.s, dl_wait(acc.i, done, known)), i: acc.i + 1 },
).s

compile_after : U64, U64 -> Strip
compile_after = |width, k| {
	var $s = Strip.compile(width)
	var $i = 0
	while $i < k {
		$s = Strip.step($s, check_at(($i + 1) * 50))
		$i = $i + 1
	}
	$s
}

download_80 = download_run(80, Bool.True)

download_48 = download_run(48, Bool.True)

unknown_80 = download_run(80, Bool.False)

unknown_48 = download_run(48, Bool.False)

compile_80 = compile_run(80, 200)

compile_48 = compile_run(48, 200)

# The picture rows and their paint of frame k (from 1). A missing frame, or a frame that is not 4 rows, gives a value that no pin has.
pin : List(Strip.Frame), U64 -> (List(Str), List(Str))
pin = |frames, k| match frames.get(k - 1) {
	Ok(f) if f.rows.len() == 4 => (f.rows.take_first(3), f.paint.take_first(3))
	_ => (["no frame ${k.to_str()}"], [])
}

# The text row and its paint of frame k (from 1).
text : List(Strip.Frame), U64 -> (Str, Str)
text = |frames, k| match frames.get(k - 1) {
	Ok(f) => (f.rows.get(3) ?? "", f.paint.get(3) ?? "")
	Err(_) => ("", "")
}

picture : Strip.Frame -> List(Str)
picture = |f| f.rows.take_first(3)

# The code points of a Str (UTF-8, decoded here so that the test does not use the code under test).
code_points : Str -> List(U32)
code_points = |s| s.to_utf8().fold(
	[],
	|acc, b| if U8.bitwise_and(b, 0xC0) == 0x80 {
		match acc.last() {
			Ok(cp) => acc.drop_last(1).append(cp * 64 + U8.bitwise_and(b, 0x3F).to_u32())
			Err(_) => acc
		}
	} else if b < 0x80 {
		acc.append(b.to_u32())
	} else if U8.bitwise_and(b, 0xE0) == 0xC0 {
		acc.append(U8.bitwise_and(b, 0x1F).to_u32())
	} else if U8.bitwise_and(b, 0xF0) == 0xE0 {
		acc.append(U8.bitwise_and(b, 0x0F).to_u32())
	} else {
		acc.append(U8.bitwise_and(b, 0x07).to_u32())
	},
)

# R-DA19: a character of one column: printable ASCII, box drawing and block elements (U+2500 to U+259F), `•` (U+2022), `…` (U+2026), `✓` (U+2713). No wide character, no mark.
one_column : U32 -> Bool
one_column = |cp| (cp >= 0x20 and cp <= 0x7E) or (cp >= 0x2500 and cp <= 0x259F) or cp == 0x2022 or cp == 0x2026 or cp == 0x2713

# R-DA19: the paint keys of the reference (`PAINT` of anim.py).
paint_key : U32 -> Bool
paint_key = |cp| " fkbgsdtcp".to_utf8().contains(cp.to_u8_wrap()) and cp < 0x80

# R-DA13, R-DA19: a frame of `rows` rows, each exactly `width` one-column characters, and a paint row of `width` keys for each row.
frame_ok : U64, U64, Strip.Frame -> Bool
frame_ok = |width, rows, f| f.rows.len() == rows and f.paint.len() == rows and f.rows.all(
	|r| {
		cps = code_points(r)
		cps.len() == width and cps.all(one_column)
	},
) and f.paint.all(
	|p| {
		cps = code_points(p)
		cps.len() == width and cps.all(paint_key)
	},
)

# The JSON of the dump (TW24 proposal, the form of the reference: `json.dumps(..., ensure_ascii=False, separators=(",", ":"))`).
json_str : Str -> Str
json_str = |s| "\"${s.replace_each("\\", "\\\\").replace_each("\"", "\\\"")}\""

json_list : List(Str) -> Str
json_list = |items| "[${Str.join_with(items, ",")}]"

json : List({ name : Str, width : U64, fps : U64, frames : List(Strip.Frame), final : Str }), List((Str, Str)) -> Str
json = |sets, palette| {
	one = |set| {
		frames = json_list(set.frames.map(|f| "{\"rows\":${json_list(f.rows.map(json_str))},\"paint\":${json_list(f.paint.map(json_str))}}"))
		"${json_str(set.name)}:{\"frames\":${frames},\"final\":${json_str(set.final)},\"fps\":${set.fps.to_str()}}"
	}
	keys = Str.join_with(palette.map(|(key, color)| "${json_str(key)}:${json_str(color)}"), ",")
	"{${Str.join_with(sets.map(one), ",")},\"_paint\":{${keys}},\"_fps\":10}"
}

# --- compose (R-DA19) ---

foot : List(List(Str))
foot = [[" ", "┃", " ", " ", " "], [" ", "┃", " ", " ", " "], ["╺", "┻", "━", "━", "╸"]]

beak : List(List(Str))
beak = [["╲", "━", "┓"], [" ", "╲", "┃"], [" ", " ", "╹"]]

# R-DA19: no item: a grid of spaces, and the paint is all spaces.
expect Strip.compose(10, 3, []) == { rows: ["          ", "          ", "          "], paint: ["          ", "          ", "          "] }

# R-DA19: the items in order, a space is transparent, a cell left of column 0 is cut. The toes replace the ground (the later item draws over the earlier one); a space of the foot keeps the ground.
expect {
	ground = { cells: [["─", "─", "─", "─", "─", "─"]], x: 0, y: 2, paint: "g" }
	Strip.compose(6, 3, [ground, { cells: foot, x: -1, y: 0, paint: "f" }]) == { rows: ["┃     ", "┃     ", "┻━━╸──"], paint: ["f     ", "f     ", "ffffgg"] }
}

# R-DA19: a row above row 0 is cut (y = -2 shows only the tip of the beak), and a cell right of the last column is cut.
expect Strip.compose(5, 3, [{ cells: beak, x: 1, y: -2, paint: "k" }]) == { rows: ["   ╹ ", "     ", "     "], paint: ["   k ", "     ", "     "] }

expect Strip.compose(5, 2, [{ cells: [["a", "b", "c"]], x: 3, y: 1, paint: "t" }]) == { rows: ["     ", "   ab"], paint: ["     ", "   tt"] }

# R-DA19: a row under the last row is cut, and an item fully outside draws nothing.
expect Strip.compose(4, 2, [{ cells: [["x"], ["y"], ["z"]], x: 0, y: 1, paint: "d" }, { cells: [["q"]], x: 9, y: 0, paint: "d" }, { cells: [["q"]], x: -9, y: 0, paint: "d" }]) == { rows: ["    ", "x   "], paint: ["    ", "d   "] }

# R-DA19: the later item wins a cell, its paint too; its space keeps the earlier cell.
expect Strip.compose(3, 1, [{ cells: [["a", "b", "c"]], x: 0, y: 0, paint: "b" }, { cells: [[" ", "•"]], x: 1, y: 0, paint: "s" }]) == { rows: ["ab•"], paint: ["bbs"] }

# --- text row (R-DA17: the label on the left, the numbers on the right, `…` cuts the label) ---

expect Strip.text_row(80, "roc 0.1.0", "8.3/95.0 MB  8%  8.3 MB/s") == { row: " roc 0.1.0                                            8.3/95.0 MB  8%  8.3 MB/s ", paint: "tttttttttt                                            dddddddddddddddddddddddddd" }

expect Strip.text_row(48, "checking main.roc on roc 0.1.0", "2.3 s") == { row: " checking main.roc on roc 0.1.0           2.3 s ", paint: "ttttttttttttttttttttttttttttttt           dddddd" }

expect Strip.text_row(40, "checking main.roc on roc nightly-2026-10-14-38a3029", "12.3 s") == { row: " checking main.roc on roc night… 12.3 s ", paint: "tttttttttttttttttttttttttttttttt ddddddd" }

expect Strip.text_row(40, "abcdefghijklmnopqrstuvwxyz0123456789", "1.0 s") == { row: " abcdefghijklmnopqrstuvwxyz01234… 1.0 s ", paint: "ttttttttttttttttttttttttttttttttt dddddd" }

expect Strip.text_row(12, "abcdef", "1.0 s") == { row: " abc… 1.0 s ", paint: "ttttt dddddd" }

# --- the seeded generator (R-DA19: the 31-bit LCG of the reference, seed 2026) ---

expect Strip.seed == 2026

expect [Strip.lcg(2026), Strip.lcg(191421147), Strip.lcg(783686008), Strip.lcg(169580625), Strip.lcg(365869238)] == [191421147, 783686008, 169580625, 365869238, 1477462455]

# R-DA19: the mask keeps 31 bits (U64 math, then the mask).
expect Strip.lcg(0) == 12345 and Strip.lcg(0x7FFFFFFF) == 1043980748

# R-DA19: the peck starts of a stop: the first at tick 6, then a gap of `4 + 10 + (rng >> 16) % 21` ticks (0.5 to 1.5 s at 20 fps) for each next peck, a new value for each gap.
expect Strip.burst(2026, 3) == { rng: 169580625, starts: [6, 21, 44] }

expect Strip.burst(2026, 2) == { rng: 783686008, starts: [6, 21] }

expect Strip.burst(2026, 4) == { rng: 365869238, starts: [6, 21, 44, 62] }

# The second stop of the compile strip goes on from the state of the first.
expect Strip.burst(169580625, 2) == { rng: 1477462455, starts: [6, 37] }

# R-DA19: `step` is pure: the same seed gives the same frames on each run.
expect compile_run(80, 130) == compile_80.take_first(130)

# --- scene (R-DA19: `frame` is `compose` of the scene, then the text row) ---

expect {
	s = compile_after(80, 47)
	Strip.compose(80, 3, Strip.scene(s)).rows == picture(Strip.frame(s, check_at(2350))) and picture(Strip.frame(s, check_at(2350))) == pin(compile_80, 47).0
}

expect {
	s = download_after(80, Bool.True, 54)
	Strip.compose(80, 3, Strip.scene(s)) == { rows: pin(download_80, 54).0, paint: pin(download_80, 54).1 }
}

# --- tick (R-DA13, R-DA17: the download strip 10 frames a second, the compile strip 20) ---

# R-DA17: 2000 ms of a compile strip is frame 40, 2350 ms frame 47, 2049 ms still frame 40. A later tick catches up; a tick never steps back.
expect picture(Strip.frame(Strip.tick(Strip.compile(80), check_at(2000)), check_at(2000))) == pin(compile_80, 40).0

expect picture(Strip.frame(Strip.tick(Strip.compile(80), check_at(2049)), check_at(2049))) == pin(compile_80, 40).0

expect picture(Strip.frame(Strip.tick(Strip.compile(80), check_at(2350)), check_at(2350))) == pin(compile_80, 47).0

expect picture(Strip.frame(Strip.tick(Strip.tick(Strip.compile(80), check_at(2000)), check_at(2350)), check_at(2350))) == pin(compile_80, 47).0

expect picture(Strip.frame(Strip.tick(Strip.tick(Strip.compile(80), check_at(2350)), check_at(2000)), check_at(2000))) == pin(compile_80, 47).0

# R-DA17: 4000 ms of a download strip with no total is frame 40, 4999 ms frame 49 (with no total the steps do not depend on the bytes).
expect {
	wait = |ms| Download({ name: "roc 0.1.0", done: 0, total: Err(Unknown), ms })
	picture(Strip.frame(Strip.tick(Strip.download(80), wait(4000)), wait(4000))) == pin(unknown_80, 40).0
}

expect {
	wait = |ms| Download({ name: "roc 0.1.0", done: 0, total: Err(Unknown), ms })
	picture(Strip.frame(Strip.tick(Strip.download(80), wait(4999)), wait(4999))) == pin(unknown_80, 49).0
}

# --- style (R-DA10, R-DA12, R-DA17, R-DA20) ---

expect {
	style = |look, bird, setting, width, height| Strip.style({ look, bird, setting, width, height })
	utf8 = Line({ ascii: Bool.False, color: Bool.True })
	plain = Line({ ascii: Bool.False, color: Bool.False })
	ascii = Line({ ascii: Bool.True, color: Bool.True })
	strips = Strips({ color: Bool.True })
	# The 1-row line as an answer (a new value for each use, so its type is the type of the answer).
	line = |a| Line({ ascii: a, color: Bool.True })
	rows = [
		("R-DA10, R-DA17: a bird word, UTF-8, auto, 80 x 24: the strips", style(utf8, Bool.True, Auto, 80, 24) == strips),
		("R-DA12: NO_COLOR takes away the color, not the strips", style(plain, Bool.True, Auto, 80, 24) == Strips({ color: Bool.False })),
		("R-DA10: no bird word: the 1-row line", style(utf8, Bool.False, Auto, 80, 24) == line(Bool.False)),
		("R-DA17: width 40 is enough", style(utf8, Bool.True, Auto, 40, 24) == strips),
		("R-DA17, R-DA12: width 39: the 1-row line", style(utf8, Bool.True, Auto, 39, 24) == line(Bool.False)),
		("R-DA17: 4 rows are enough", style(utf8, Bool.True, Auto, 80, 4) == strips),
		("R-DA17: 3 rows: the 1-row line", style(utf8, Bool.True, Auto, 80, 3) == line(Bool.False)),
		("R-DA12: progress = line: always the 1-row line", style(utf8, Bool.True, Line, 80, 24) == line(Bool.False)),
		("R-DA12, R-DA20: a non-UTF-8 or CJK locale: the ASCII 1-row line, also for a bird word", style(ascii, Bool.True, Auto, 80, 24) == line(Bool.True)),
		("R-DA11: no drawing stays no drawing", style(Off, Bool.True, Auto, 80, 24) == Off),
		("R-DA11: no drawing, narrow", style(Off, Bool.True, Auto, 20, 2) == Off),
	]
	bad = rows.keep_if(|(_, ok)| !ok).map(|(name, _)| name)
	dbg bad
	bad == []
}

# --- color (R-DA12, R-DA17; Design Q702: the reference palette for the strips, purple 99 stays for the 1-row line) ---

# Design Q702: each paint key and its 256-color code, from anim.py `PAINT`: feet 141, beak 214, box 189, ground 239, grain 187, dim text 245, the label bold with no color, the bird 141 bold,
# the trail of the 1-row line purple 99. The key space has no style.
expect {
	got = ["f", "k", "b", "g", "s", "d", "t", "c", "p", " "].map(|key| (key, Strip.sgr(key)))
	got == [("f", "38;5;141"), ("k", "38;5;214"), ("b", "38;5;189"), ("g", "38;5;239"), ("s", "38;5;187"), ("d", "38;5;245"), ("t", "1"), ("c", "1;38;5;141"), ("p", "38;5;99"), (" ", "")]
}

# R-DA18: the colors of the visual reference (`_paint` of the dump), the hex values of anim.py `PAINT`, in its order (the keys with a color).
expect Strip.palette == [("f", "#a371f9"), ("k", "#f0a030"), ("b", "#e9ddff"), ("g", "#4a4458"), ("s", "#d8cca8"), ("d", "#8a8496"), ("c", "#a371f9"), ("p", "#7c38f5")]

# R-DA17, Design Q702 (TW24 proposal of the escapes): the compile strip at width 80 after 47 steps (the beak hits the grain line), drawn with color: each run of one key in its escape.
expect {
	e = "\u(1b)"
	f = match compile_80.get(46) {
		Ok(one) => one
		Err(_) => { rows: [], paint: [] }
	}
	got = List.map2(f.rows, f.paint, |row, paint| Strip.paint_row(row, paint))
	want = [
		"                       ${e}[38;5;141m┃${e}[0m      ${e}[38;5;141m┃${e}[0m    ${e}[38;5;214m╲━┓${e}[0m                                          ",
		"                       ${e}[38;5;141m┃${e}[0m      ${e}[38;5;141m┃${e}[0m     ${e}[38;5;214m╲┃${e}[0m                                          ",
		"${e}[38;5;239m╵─────────────╵────╵──${e}[0m${e}[38;5;141m╺┻━━╸${e}[0m${e}[38;5;239m──${e}[0m${e}[38;5;141m╺┻━━╸${e}[0m${e}[38;5;239m──${e}[0m${e}[38;5;245m'${e}[0m${e}[38;5;214m╹${e}[0m${e}[38;5;245m'${e}[0m${e}[38;5;239m──────${e}[0m${e}[38;5;187m•${e}[0m${e}[38;5;239m──────╵────────${e}[0m${e}[38;5;187m•${e}[0m${e}[38;5;239m─────────╵────────${e}[0m",
		"${e}[1m checking main.roc on roc 0.1.0${e}[0m                                           ${e}[38;5;245m2.3 s ${e}[0m",
	]
	got == want
}

# R-DA12: a row with only the key space has no escape.
expect Strip.paint_row("ab  ", "    ") == "ab  "

# --- widths (R-DA13, R-DA19, TW37: each frame is exact at the widths 40 to 200) ---

widths : List(U64)
widths = [40, 41, 48, 55, 56, 80, 81, 133, 200]

expect {
	bad = widths.keep_if(|w| !download_run(w, Bool.True).all(|f| frame_ok(w, 4, f)))
	dbg bad
	bad == []
}

expect {
	bad = widths.keep_if(|w| !download_run(w, Bool.False).all(|f| frame_ok(w, 4, f)))
	dbg bad
	bad == []
}

expect {
	bad = widths.keep_if(|w| !compile_run(w, 200).all(|f| frame_ok(w, 4, f)))
	dbg bad
	bad == []
}

# --- the dump (R-DA18, TW37) ---

sets = Strip.sets({})

# TW37: the committed file is what the Roc code dumps now. After a change of an animation: `roc tests/unit/l0-26.roc > docs/wait-anim/frames/frames.json`, in the same commit.
expect Strip.dump({}) == committed

# R-DA18 (TW24 proposal): the JSON form of the reference.
expect Strip.dump({}) == json(sets, Strip.palette)

# R-DA18 (TW24 proposal): the sets of the reference, the widths 80 and 48, the fps of each strip (R-DA17: 10 and 20), the frame counts and the final lines (R-DA14, R-DA20: `Progress.end_line`).
expect {
	got = sets.map(|s| (s.name, s.width, s.fps, s.frames.len(), s.final))
	dl = "✓ roc 0.1.0  95.0 MB  10.0 s"
	cp = "✓ checked main.roc on roc 0.1.0  10.0 s"
	want = [80, 48].join_map(
		|w| [
			("download-${w.to_str()}", w, 10, 100, dl),
			("download-unknown-${w.to_str()}", w, 10, 100, dl),
			("compile-${w.to_str()}", w, 20, 200, cp),
			("minimal-${w.to_str()}", w, 10, 100, dl),
			("minimal-unknown-${w.to_str()}", w, 10, 100, dl),
			("minimal-compile-${w.to_str()}", w, 10, 100, cp),
		],
	)
	got == want
}

# R-DA18, R-DA13: each frame of each set has exactly its width; the strips 4 rows, the 1-row line 1 row.
expect {
	bad = sets.keep_if(|s| !s.frames.all(|f| frame_ok(s.width, if (s.name.starts_with("minimal")) 1 else 4, f))).map(|s| s.name)
	dbg bad
	bad == []
}

# R-DA18: the page shows what `tln` draws: the strips are the frames of `step` and `frame` with the inputs above, the 1-row line is `Progress.line`.
expect {
	frames_of = |name| (sets.find_first(|s| s.name == name) ?? { name, width: 0, fps: 0, frames: [], final: "" }).frames
	frames_of("download-80") == download_80 and frames_of("download-unknown-48") == unknown_48 and frames_of("compile-80") == compile_80 and frames_of("compile-48") == compile_48
}

expect {
	frames_of = |name| (sets.find_first(|s| s.name == name) ?? { name, width: 0, fps: 0, frames: [], final: "" }).frames
	look = { ascii: Bool.False, color: Bool.False }
	rows = |w, known| inputs.map_with_index(|done, i| [Progress.line({ wait: dl_wait(i, done, known), width: w, look, frame: i + 1 })])
	checks = |w| inputs.map_with_index(|_, i| [Progress.line({ wait: check_at((i + 1) * 100), width: w, look, frame: i + 1 })])
	frames_of("minimal-80").map(|f| f.rows) == rows(80, Bool.True) and frames_of("minimal-unknown-48").map(|f| f.rows) == rows(48, Bool.False) and frames_of("minimal-compile-80").map(|f| f.rows) == checks(80)
}

# --- Generated by `python3 -I tests/fixtures/wait-anim/pins.py test` (the reference anim.py); do not edit by hand ---

# R-DA17 R-DA19: the download strip at width 80 after 4 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 4) == (["┃                                                                               ", "┃                                     ▗▄▄▄▖                                     ", "┻━━╸──────────────────────────────────▝▀▀▀▘─────────────────────────────────────"], ["f                                                                               ", "f                                     bbbbb                                     ", "ffffggggggggggggggggggggggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 7 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 7) == (["    ┃                                                                           ", "    ┃                                 ▗▄▄▄▖                                     ", "───╺┻━━╸──────────────────────────────▝▀▀▀▘─────────────────────────────────────"], ["    f                                                                           ", "    f                                 bbbbb                                     ", "gggfffffggggggggggggggggggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 20 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 20) == (["         ┃      ┃                                                               ", "         ┃      ┃                     ▗▄▄▄▖                                     ", "────────╺┻━━╸──╺┻━━╸──────────────────▝▀▀▀▘─────────────────────────────────────"], ["         f      f                                                               ", "         f      f                     bbbbb                                     ", "ggggggggfffffggfffffggggggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 30 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 30) == (["            ┃       ┃                                                           ", "           ╭┸─╮     ┃                 ▗▄▄▄▖                                     ", "───────────────────╺┻━━╸──────────────▝▀▀▀▘─────────────────────────────────────"], ["            f       f                                                           ", "           ffff     f                 bbbbb                                     ", "gggggggggggggggggggfffffggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 44 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 44) == (["                         ┃      ┃                                               ", "                         ┃      ┃     ▗▄▄▄▖                                     ", "────────────────────────╺┻━━╸──╺┻━━╸──▝▀▀▀▘─────────────────────────────────────"], ["                         f      f                                               ", "                         f      f     bbbbb                                     ", "ggggggggggggggggggggggggfffffggfffffggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 45 steps (snatch: hop, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 45) == (["                                 ┃          ┃                                   ", "                                ╭┸─╮  ▗▄▄▄▖╭┸─╮                                 ", "──────────────────────────────────────▝▀▀▀▘─────────────────────────────────────"], ["                                 f          f                                   ", "                                ffff  bbbbbffff                                 ", "ggggggggggggggggggggggggggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 47 steps (snatch: land, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 47) == (["                                 ┃          ┃                                   ", "                                 ┃    ▗▄▄▄▖ ┃                                   ", "────────────────────────────────╺┻━━╸─▝▀▀▀▘╺┻━━╸────────────────────────────────"], ["                                 f          f                                   ", "                                 f    bbbbb f                                   ", "ggggggggggggggggggggggggggggggggfffffgbbbbbfffffgggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 49 steps (snatch: grab, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 49) == (["                                      ┃   ┃                                     ", "                                     ┏┻▄▄▄┻┓                                    ", "─────────────────────────────────────┗▀▀▀▀▀┛────────────────────────────────────"], ["                                      f   f                                     ", "                                     ffbbbff                                    ", "gggggggggggggggggggggggggggggggggggggfbbbbbfgggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 52 steps (snatch: lift, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 52) == (["                                     ┏┻▄▄▄┻┓                                    ", "                                     ┗▀▀▀▀▀┛                                    ", "────────────────────────────────────────────────────────────────────────────────"], ["                                     ffbbbff                                    ", "                                     fbbbbbf                                    ", "gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 54 steps (carry, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 54) == (["                                      ┃   ┃                                     ", "                                     ┏┻▄▄▄┻┓                                    ", "─────────────────────────────────-─-─┗▀▀▀▀▀┛────────────────────────────────────"], ["                                      f   f                                     ", "                                     ffbbbff                                    ", "gggggggggggggggggggggggggggggggggdgdgfbbbbbfgggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 57 steps (carry, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 57) == (["                                      ┃   ┃                                     ", "                                     ┏┻▄▄▄┻┓                                    ", "▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁┗▀▀▀▀▀┛▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["                                      f   f                                     ", "                                     ffbbbff                                    ", "gggggggggggggggggggggggggggggggggggggfbbbbbfgggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 80 after 60 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 60) == (["                                       ┃   ┃                                    ", "                                      ┏┻▄▄▄┻┓                                   ", "                                  - - ┗▀▀▀▀▀┛                                   "], ["                                       f   f                                    ", "                                      ffbbbff                                   ", "                                  d d fbbbbbf                                   "])

# R-DA17 R-DA19: the download strip at width 80 after 61 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 61) == (["                                       ┃   ┃                                    ", "                                  - - ┗█████┛                                   ", "                                                                                "], ["                                       f   f                                    ", "                                  d d fbbbbbf                                   ", "                                                                                "])

# R-DA17 R-DA19: the download strip at width 80 after 62 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 62) == (["                                   - - ┗█████┛                                  ", "                                                                                ", "                                                                                "], ["                                   d d fbbbbbf                                  ", "                                                                                ", "                                                                                "])

# R-DA17 R-DA19: the download strip at width 80 after 63 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 63) == (["                                         ┃   ┃                                  ", "                                    - - ┗█████┛                                 ", "                                                                                "], ["                                         f   f                                  ", "                                    d d fbbbbbf                                 ", "                                                                                "])

# R-DA17 R-DA19: the download strip at width 80 after 64 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 64) == (["                                          ┃   ┃                                 ", "                                         ┏┻▄▄▄┻┓                                ", "                                     - - ┗▀▀▀▀▀┛                                "], ["                                          f   f                                 ", "                                         ffbbbff                                ", "                                     d d fbbbbbf                                "])

# R-DA17 R-DA19: the download strip at width 80 after 85 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 85) == (["                                                                                ", "                                                                 ┃   ┃          ", "                                                                ┗█████┛         "], ["                                                                                ", "                                                                 f   f          ", "                                                                fbbbbbf         "])

# R-DA17 R-DA19: the download strip at width 80 after 100 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_80, 100) == (["                                                                              ┃ ", "                                                                             ┏┻▄", "                                                                         - - ┗▀▀"], ["                                                                              f ", "                                                                             ffb", "                                                                         d d fbb"])

# R-DA17 R-DA19: the download strip at width 48 after 10 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 10) == (["   ┃                                            ", "  ╭┸─╮                ▗▄▄▄▖                     ", "──────────────────────▝▀▀▀▘─────────────────────"], ["   f                                            ", "  ffff                bbbbb                     ", "ggggggggggggggggggggggbbbbbggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 42 steps (snatch: hop, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 42) == (["                 ┃          ┃                   ", "                ╭┸─╮  ▗▄▄▄▖╭┸─╮                 ", "──────────────────────▝▀▀▀▘─────────────────────"], ["                 f          f                   ", "                ffff  bbbbbffff                 ", "ggggggggggggggggggggggbbbbbggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 46 steps (snatch: grab, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 46) == (["                      ┃   ┃                     ", "                     ┏┻▄▄▄┻┓                    ", "─────────────────────┗▀▀▀▀▀┛────────────────────"], ["                      f   f                     ", "                     ffbbbff                    ", "gggggggggggggggggggggfbbbbbfgggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 50 steps (snatch: lift, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 50) == (["                     ┏┻▄▄▄┻┓                    ", "                     ┗▀▀▀▀▀┛                    ", "────────────────────────────────────────────────"], ["                     ffbbbff                    ", "                     fbbbbbf                    ", "gggggggggggggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 53 steps (carry, the ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 53) == (["                      ┃   ┃                     ", "                     ┏┻▄▄▄┻┓                    ", "─────────────────────┗▀▀▀▀▀┛────────────────────"], ["                      f   f                     ", "                     ffbbbff                    ", "gggggggggggggggggggggfbbbbbfgggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 55 steps (carry, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 55) == (["                      ┃   ┃                     ", "                     ┏┻▄▄▄┻┓                    ", "▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁┗▀▀▀▀▀┛▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["                      f   f                     ", "                     ffbbbff                    ", "gggggggggggggggggggggfbbbbbfgggggggggggggggggggg"])

# R-DA17 R-DA19: the download strip at width 48 after 58 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 58) == (["                      ┃   ┃                     ", "                     ┗█████┛                    ", "                                                "], ["                      f   f                     ", "                     fbbbbbf                    ", "                                                "])

# R-DA17 R-DA19: the download strip at width 48 after 61 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 61) == (["                      ┃   ┃                     ", "                     ┏┻▄▄▄┻┓                    ", "                     ┗▀▀▀▀▀┛                    "], ["                      f   f                     ", "                     ffbbbff                    ", "                     fbbbbbf                    "])

# R-DA17 R-DA19: the download strip at width 48 after 62 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 62) == (["                                                ", "                      ┃   ┃                     ", "                     ┗█████┛                    "], ["                                                ", "                      f   f                     ", "                     fbbbbbf                    "])

# R-DA17 R-DA19: the download strip at width 48 after 100 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(download_48, 100) == (["                                              ┃ ", "                                         - - ┗██", "                                                "], ["                                              f ", "                                         d d fbb", "                                                "])

# R-DA17 R-DA19: the unknown strip at width 80 after 40 steps (snatch: hop, the ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 40) == (["                                 ┃          ┃                                   ", "                                ╭┸─╮  ▗▄▄▄▖╭┸─╮                                 ", "──────────────────────────────────────▝▀▀▀▘─────────────────────────────────────"], ["                                 f          f                                   ", "                                ffff  bbbbbffff                                 ", "ggggggggggggggggggggggggggggggggggggggbbbbbggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 80 after 49 steps (carry, the ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 49) == (["                                      ┃   ┃                                     ", "                                     ┏┻▄▄▄┻┓                                    ", "─────────────────────────────────-─-─┗▀▀▀▀▀┛────────────────────────────────────"], ["                                      f   f                                     ", "                                     ffbbbff                                    ", "gggggggggggggggggggggggggggggggggdgdgfbbbbbfgggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 80 after 55 steps (carry, no ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 55) == (["                                            ┃   ┃                               ", "                                           ┏┻▄▄▄┻┓                              ", "                                       - - ┗▀▀▀▀▀┛                              "], ["                                            f   f                               ", "                                           ffbbbff                              ", "                                       d d fbbbbbf                              "])

# R-DA17 R-DA19: the unknown strip at width 80 after 96 steps (walk, no ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 96) == (["                                                                                ", "                                                                                ", "                                                                                "], ["                                                                                ", "                                                                                ", "                                                                                "])

# R-DA17 R-DA19: the unknown strip at width 80 after 99 steps (walk, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 99) == (["                                                                                ", "                                                                                ", "▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["                                                                                ", "                                                                                ", "gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 80 after 100 steps (walk, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(unknown_80, 100) == (["┃                                                                               ", "┃                                                                               ", "┻━━╸▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["f                                                                               ", "f                                                                               ", "ffffgggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 48 after 64 steps (walk, no ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 64) == (["                                                ", "                                                ", "                                                "], ["                                                ", "                                                ", "                                                "])

# R-DA17 R-DA19: the unknown strip at width 48 after 67 steps (walk, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 67) == (["                                                ", "                                                ", "▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["                                                ", "                                                ", "gggggggggggggggggggggggggggggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 48 after 70 steps (walk, the ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 70) == (["┃                                               ", "┃                     ▗▄▄▄▖                     ", "┻━━╸──────────────────▝▀▀▀▘─────────────────────"], ["f                                               ", "f                     bbbbb                     ", "ffffggggggggggggggggggbbbbbggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 48 after 88 steps (snatch: hop, the ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 88) == (["                 ┃          ┃                   ", "                ╭┸─╮  ▗▄▄▄▖╭┸─╮                 ", "──────────────────────▝▀▀▀▘─────────────────────"], ["                 f          f                   ", "                ffff  bbbbbffff                 ", "ggggggggggggggggggggggbbbbbggggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 48 after 97 steps (carry, the ground): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 97) == (["                      ┃   ┃                     ", "                     ┏┻▄▄▄┻┓                    ", "─────────────────-─-─┗▀▀▀▀▀┛────────────────────"], ["                      f   f                     ", "                     ffbbbff                    ", "gggggggggggggggggdgdgfbbbbbfgggggggggggggggggggg"])

# R-DA17 R-DA19: the unknown strip at width 48 after 100 steps (carry, the ground low): the picture rows and their paint keys are those of the reference.
expect pin(unknown_48, 100) == (["                         ┃   ┃                  ", "                        ┏┻▄▄▄┻┓                 ", "▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁┗▀▀▀▀▀┛▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁▁"], ["                         f   f                  ", "                        ffbbbff                 ", "ggggggggggggggggggggggggfbbbbbfggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 1 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 1) == (["                       ┃      ┃                                                 ", "                       ┃      ┃                                                 ", "────────────╵─────────╺┻━━╸──╺┻━━╸───────────╵───•───────•──────╵────────•──────"], ["                       f      f                                                 ", "                       f      f                                                 ", "ggggggggggggggggggggggfffffggfffffgggggggggggggggsgggggggsgggggggggggggggsgggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 20 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 20) == (["                     ┃          ┃                                               ", "                     ┃         ╭┸─╮                                             ", "──────╵─────────────╺┻━━╸╵─────────────╵───•───────•──────╵────────•─────────╵──"], ["                     f          f                                               ", "                     f         ffff                                             ", "ggggggggggggggggggggfffffggggggggggggggggggsgggggggsgggggggggggggggsgggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 40 steps (peck, the beak out of view): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 40) == (["                       ┃      ┃                                                 ", "                       ┃      ┃                                                 ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸───•───────•──────╵────────•─────────╵────────"], ["                       f      f                                                 ", "                       f      f                                                 ", "ggggggggggggggggggggggfffffggfffffgggsgggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 46 steps (peck, the beak half in): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 46) == (["                       ┃      ┃     ╲┃                                          ", "                       ┃      ┃      ╹                                          ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸───•───────•──────╵────────•─────────╵────────"], ["                       f      f     kk                                          ", "                       f      f      k                                          ", "ggggggggggggggggggggggfffffggfffffgggsgggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 47 steps (peck, the beak hits the ground): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 47) == (["                       ┃      ┃    ╲━┓                                          ", "                       ┃      ┃     ╲┃                                          ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸──'╹'──────•──────╵────────•─────────╵────────"], ["                       f      f    kkk                                          ", "                       f      f     kk                                          ", "ggggggggggggggggggggggfffffggfffffggdkdggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 48 steps (peck, the beak half in): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 48) == (["                       ┃      ┃     ╲┃                                          ", "                       ┃      ┃      ╹                                          ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸───•───────•──────╵────────•─────────╵────────"], ["                       f      f     kk                                          ", "                       f      f      k                                          ", "ggggggggggggggggggggggfffffggfffffgggsgggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 49 steps (peck, the beak out of view): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 49) == (["                       ┃      ┃                                                 ", "                       ┃      ┃                                                 ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸───•───────•──────╵────────•─────────╵────────"], ["                       f      f                                                 ", "                       f      f                                                 ", "ggggggggggggggggggggggfffffggfffffgggsgggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 84 steps (peck, the beak half in): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 84) == (["                       ┃      ┃     ╲┃                                          ", "                       ┃      ┃      ╹                                          ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸───•───────•──────╵────────•─────────╵────────"], ["                       f      f     kk                                          ", "                       f      f      k                                          ", "ggggggggggggggggggggggfffffggfffffgggsgggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 85 steps (peck, the beak hits the ground): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 85) == (["                       ┃      ┃    ╲━┓                                          ", "                       ┃      ┃     ╲┃                                          ", "╵─────────────╵────╵──╺┻━━╸──╺┻━━╸──'╹'──────•──────╵────────•─────────╵────────"], ["                       f      f    kkk                                          ", "                       f      f     kk                                          ", "ggggggggggggggggggggggfffffggfffffggdkdggggggsgggggggggggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 100 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 100) == (["                       ┃      ┃                                                 ", "                      ╭┸─╮   ╭┸─╮                                               ", "────────────╵────╵─────────────╵───────────•──────╵────────•───────•─╵──────────"], ["                       f      f                                                 ", "                      ffff   ffff                                               ", "gggggggggggggggggggggggggggggggggggggggggggsgggggggggggggggsgggggggsgggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 104 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 104) == (["                       ┃      ┃                                                 ", "                       ┃      ┃                                                 ", "──────────╵────╵──────╺┻━━╸──╺┻━━╸───────•──────╵────────•───────•─╵────────────"], ["                       f      f                                                 ", "                       f      f                                                 ", "ggggggggggggggggggggggfffffggfffffgggggggsgggggggggggggggsgggggggsgggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 121 steps (peck, the beak half in): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 121) == (["                       ┃      ┃     ╲┃                                          ", "                       ┃      ┃      ╹                                          ", "──────╵────╵──────────╺┻━━╸──╺┻━━╸───•──────╵────────•───────•─╵─────────────╵──"], ["                       f      f     kk                                          ", "                       f      f      k                                          ", "ggggggggggggggggggggggfffffggfffffgggsgggggggggggggggsgggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 122 steps (peck, the beak hits the ground): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 122) == (["                       ┃      ┃    ╲━┓                                          ", "                       ┃      ┃     ╲┃                                          ", "──────╵────╵──────────╺┻━━╸──╺┻━━╸──'╹'─────╵────────•───────•─╵─────────────╵──"], ["                       f      f    kkk                                          ", "                       f      f     kk                                          ", "ggggggggggggggggggggggfffffggfffffggdkdggggggggggggggsgggggggsgggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 80 after 200 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_80, 200) == (["                     ┃         ┃                                                ", "                    ╭┸─╮       ┃                                                ", "╵─────────────╵───────────────╺┻━━╸───────•───────•─╵─────────•───╵─────────────"], ["                     f         f                                                ", "                    ffff       f                                                ", "ggggggggggggggggggggggggggggggfffffgggggggsgggggggsgggggggggggsggggggggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 48 after 20 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_48, 20) == (["           ┃          ┃                         ", "           ┃         ╭┸─╮                       ", "──────────╺┻━━╸╵─────────────╵───•───────•──────"], ["           f          f                         ", "           f         ffff                       ", "ggggggggggfffffggggggggggggggggggsgggggggsgggggg"])

# R-DA17 R-DA19: the compile strip at width 48 after 47 steps (peck, the beak hits the ground): the picture rows and their paint keys are those of the reference.
expect pin(compile_48, 47) == (["             ┃      ┃    ╲━┓                    ", "             ┃      ┃     ╲┃                    ", "────╵────╵──╺┻━━╸──╺┻━━╸──'╹'──────•──────╵─────"], ["             f      f    kkk                    ", "             f      f     kk                    ", "ggggggggggggfffffggfffffggdkdggggggsgggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 48 after 85 steps (peck, the beak hits the ground): the picture rows and their paint keys are those of the reference.
expect pin(compile_48, 85) == (["             ┃      ┃    ╲━┓                    ", "             ┃      ┃     ╲┃                    ", "────╵────╵──╺┻━━╸──╺┻━━╸──'╹'──────•──────╵─────"], ["             f      f    kkk                    ", "             f      f     kk                    ", "ggggggggggggfffffggfffffggdkdggggggsgggggggggggg"])

# R-DA17 R-DA19: the compile strip at width 48 after 104 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_48, 104) == (["             ┃      ┃                           ", "             ┃      ┃                           ", "╵────╵──────╺┻━━╸──╺┻━━╸───────•──────╵────────•"], ["             f      f                           ", "             f      f                           ", "ggggggggggggfffffggfffffgggggggsgggggggggggggggs"])

# R-DA17 R-DA19: the compile strip at width 48 after 200 steps (walk): the picture rows and their paint keys are those of the reference.
expect pin(compile_48, 200) == (["           ┃         ┃                          ", "          ╭┸─╮       ┃                          ", "────╵───────────────╺┻━━╸───────•───────•─╵─────"], ["           f         f                          ", "          ffff       f                          ", "ggggggggggggggggggggfffffgggggggsgggggggsggggggg"])

# R-DA17 (TW24 proposal): the text row of the download strip at width 80 after 10 steps.
expect text(download_80, 10) == (" roc 0.1.0                                         12.8/95.0 MB  13%  12.8 MB/s ", "tttttttttt                                         ddddddddddddddddddddddddddddd")

# R-DA17 (TW24 proposal): the text row of the download strip at width 80 after 100 steps.
expect text(download_80, 100) == (" roc 0.1.0                                         95.0/95.0 MB  100%  9.5 MB/s ", "tttttttttt                                         ddddddddddddddddddddddddddddd")

# R-DA17 (TW24 proposal): the text row of the download strip at width 48 after 10 steps.
expect text(download_48, 10) == (" roc 0.1.0                    12.8/95.0 MB  13% ", "tttttttttt                    dddddddddddddddddd")

# R-DA17 (TW24 proposal): the text row of the download strip at width 48 after 100 steps.
expect text(download_48, 100) == (" roc 0.1.0                   95.0/95.0 MB  100% ", "tttttttttt                   ddddddddddddddddddd")

# R-DA17 (TW24 proposal): the text row of the unknown strip at width 80 after 10 steps.
expect text(unknown_80, 10) == (" roc 0.1.0                                                              12.8 MB ", "tttttttttt                                                              dddddddd")

# R-DA17 (TW24 proposal): the text row of the compile strip at width 80 after 47 steps.
expect text(compile_80, 47) == (" checking main.roc on roc 0.1.0                                           2.3 s ", "ttttttttttttttttttttttttttttttt                                           dddddd")

# R-DA17 (TW24 proposal): the text row of the compile strip at width 48 after 200 steps.
expect text(compile_48, 200) == (" checking main.roc on roc 0.1.0          10.0 s ", "ttttttttttttttttttttttttttttttt          ddddddd")

# --- End of the generated part ---
