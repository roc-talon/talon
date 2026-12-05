import Progress
import ToolchainReport

## Slice 295 (Design Q692 D8, Q701, Q702; CLI R-DA10, R-DA12, R-DA13, R-DA17 to R-DA20): the 4-row wait strips, pure. A port of the approved prototype
## `research/wait-anim/anim.py` (it stays there as the record). The visual reference `docs/wait-anim/` shows the frames of this module (`dump`, TESTING.md TW37).
## The unit tests are `tests/unit/StripTest.roc` (driver `tests/unit/l0-26.roc`, which also prints the dump).
##
## | Function | Gives | Rule |
## | --- | --- | --- |
## | `compose` | the items of a scene on a grid of spaces, in order, a space is transparent, cut at the edges | R-DA19 |
## | `text_row` | the label on the left, the numbers on the right, `…` cuts the label | R-DA17 |
## | `download`, `compile` | the start state of a download strip or a compile strip | R-DA17 |
## | `step`, `tick` | one frame; all the frames up to the time of the wait (10 fps download, 20 fps compile) | R-DA13, R-DA17, R-DA19 |
## | `scene`, `frame` | the picture items; the 3 picture rows and the text row | R-DA17, R-DA19 |
## | `style` | the strips, the 1-row line or nothing | R-DA10, R-DA12, R-DA17 |
## | `sgr`, `paint_row`, `palette` | the colors of the reference palette | R-DA12, R-DA18 |
## | `sets`, `dump` | the frames of the visual reference, `docs/wait-anim/frames/frames.json` | R-DA18, TW37 |
##
## The port keeps the F64 operations of the reference in the same order, so each frame is the same bit for bit. Python `round` is half to even (`round_even`).
Strip :: { width : U64, frames : U64, kind : [Dl(Dl), Cp(Cp)] }.{

	## R-DA19: a frame. Each row has exactly `width` one-column characters, and `paint` has one key for each character.
	Frame : { rows : List(Str), paint : List(Str) }

	## R-DA19: a sprite (each row a list of one-character strings), its place and its paint key.
	Item : { cells : List(List(Str)), x : I64, y : I64, paint : Str }

	## R-DA19: the items in order on a grid of `width` x `height` spaces. A space is transparent, a later item draws over an earlier one, cells outside the grid are cut.
	compose : U64, U64, List({ cells : List(List(Str)), x : I64, y : I64, paint : Str }) -> { rows : List(Str), paint : List(Str) }
	compose = |width, height, items| {
		w = width.to_i64_wrap()
		h = height.to_i64_wrap()
		var $chars = List.repeat(" ", width * height)
		var $keys = List.repeat(" ", width * height)
		for item in items {
			var $y = item.y
			for row in item.cells {
				if $y >= 0 and $y < h {
					var $x = item.x
					for ch in row {
						if ch != " " and $x >= 0 and $x < w {
							i = ($y * w + $x).to_u64_wrap()
							$chars = set_cell($chars, i, ch)
							$keys = set_cell($keys, i, item.paint)
						}
						$x = $x + 1
					}
				}
				$y = $y + 1
			}
		}
		{ rows: grid_rows($chars, width, height), paint: grid_rows($keys, width, height) }
	}

	## R-DA17: the text row (anim.py `text_row`): a space and the label (paint `t`) on the left, the numbers and a space (paint `d`) on the right. When the label does not fit, `…` cuts it.
	text_row : U64, Str, Str -> { row : Str, paint : Str }
	text_row = |width, left_text, right_text| {
		left0 = chars(" ${left_text}")
		right = chars("${right_text} ")
		room = width.to_i64_wrap() - right.len().to_i64_wrap() - 1
		left = if left0.len().to_i64_wrap() > room {
			if (room > 1) left0.take_first((room - 1).to_u64_wrap()).append("…") else []
		} else {
			left0
		}
		pad = width.minus_saturated(left.len() + right.len())
		row = left.concat(List.repeat(" ", pad)).concat(right).take_first(width)
		keys = List.repeat("t", left.len()).concat(List.repeat(" ", pad)).concat(List.repeat("d", right.len())).take_first(width)
		{ row: Str.join_with(row, ""), paint: Str.join_with(keys, "") }
	}

	## R-DA19: the 31-bit LCG of the reference (the glibc constants).
	lcg : U64 -> U64
	lcg = |r| U64.bitwise_and(r * 1103515245 + 12345, 0x7FFFFFFF)

	## R-DA19: the seed of the compile strip.
	seed : U64
	seed = 2026

	## R-DA19: the peck starts of a stop (anim.py `burst_starts`): the first at tick 6, then a random gap of 0.5 to 1.5 s (at 20 fps) for each next peck.
	burst : U64, U64 -> { rng : U64, starts : List(U64) }
	burst = |rng0, pecks| {
		var $rng = rng0
		var $t = pre_ticks
		var $starts = []
		var $i = 0
		while $i < pecks {
			$starts = $starts.append($t)
			$rng = Strip.lcg($rng)
			$t = $t + peck_len + gap_min + U64.shr_wrap($rng, 16) % (gap_max - gap_min + 1)
			$i = $i + 1
		}
		{ rng: $rng, starts: $starts }
	}

	## R-DA17: the start state of a download strip (anim.py `dl_init`).
	download : U64 -> Strip
	download = |width| { width, frames: 0, kind: Dl({ x: -10.0, phase: Walk, t: 0, tick: 0, moved: Bool.False, carry_tick: 0, walk_tick: Err(NoWalk) }) }

	## R-DA17: the start state of a compile strip (anim.py `cp_init`, the seed 2026).
	compile : U64 -> Strip
	compile = |width| { width, frames: 0, kind: Cp({ c: 0.0, seg: 0, phase: Walk, t: 0, eaten: [], rng: Strip.seed, starts: [] }) }

	## R-DA19: one frame. The download strip follows the progress `done / total` of the wait (no total: it loops). The compile strip does not use the wait.
	step : Strip, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> Strip
	step = |s, wait| match s.kind {
		Dl(d) => { width: s.width, frames: s.frames + 1, kind: Dl(dl_step(d, s.width, progress_of(wait))) }
		Cp(c) => { width: s.width, frames: s.frames + 1, kind: Cp(cp_step(c)) }
	}

	## R-DA19: the picture items of the state (anim.py `dl_scene`, `cp_scene`).
	scene : Strip -> List({ cells : List(List(Str)), x : I64, y : I64, paint : Str })
	scene = |s| match s.kind {
		Dl(d) => dl_scene(d, s.width)
		Cp(c) => cp_scene(c, s.width)
	}

	## R-DA17, R-DA19: the 3 picture rows (`compose` of the scene), then the text row of the wait.
	frame : Strip, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> { rows : List(Str), paint : List(Str) }
	frame = |s, wait| {
		art = Strip.compose(s.width, 3, Strip.scene(s))
		text = text_of(s.width, wait)
		{ rows: art.rows.append(text.row), paint: art.paint.append(text.paint) }
	}

	## R-DA13, R-DA17: the steps up to the frame `ms * fps // 1000` of the wait (10 fps download, 20 fps compile), each with that wait. A state never steps back.
	tick : Strip, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> Strip
	tick = |s, wait| {
		fps = match s.kind {
			Dl(_) => 10
			Cp(_) => 20
		}
		target = ms_of(wait) * fps // 1000
		var $s = s
		while $s.frames < target {
			$s = Strip.step($s, wait)
		}
		$s
	}

	## R-DA10, R-DA12, R-DA17: the strips for a command typed with a bird word, with the setting `auto`, a UTF-8 locale (not the ASCII line), a width of 40 or more and 4 rows or more.
	## Else the 1-row line as it is, or nothing. `NO_COLOR` takes away the color, not the strips.
	style : { look : [Off, Line({ ascii : Bool, color : Bool })], bird : Bool, setting : [Auto, Line, Off], width : U64, height : U64 } -> [Off, Line({ ascii : Bool, color : Bool }), Strips({ color : Bool })]
	style = |facts| match facts.look {
		Off => Off
		Line(l) => if (facts.bird and facts.setting == Auto and !l.ascii and facts.width >= 40 and facts.height >= 4) Strips({ color: l.color }) else Line(l)
	}

	## R-DA18, TW37: the animations of the visual reference: for the widths 80 and 48 the download strip (total known and not known), the compile strip, and the 1-row line of each.
	sets : {} -> List({ name : Str, width : U64, fps : U64, frames : List({ rows : List(Str), paint : List(Str) }), final : Str })
	sets = |{}| {
		look = { ascii: Bool.False, color: Bool.False }
		dl_final = Progress.end_line({ wait: Download({ name: "roc 0.1.0", done: ref_total, total: Ok(ref_total), ms: 10000 }), look })
		cp_final = Progress.end_line({ wait: Check({ label: ref_label, ms: 10000 }), look })
		[80, 48].join_map(
			|w| {
				ws = w.to_str()
				[
					{ name: "download-${ws}", width: w, fps: 10, frames: download_frames(w, Bool.True), final: dl_final },
					{ name: "download-unknown-${ws}", width: w, fps: 10, frames: download_frames(w, Bool.False), final: dl_final },
					{ name: "compile-${ws}", width: w, fps: 20, frames: compile_frames(w), final: cp_final },
					{ name: "minimal-${ws}", width: w, fps: 10, frames: ref_inputs.map_with_index(|done, i| line_frame(w, ref_wait(i, done, Bool.True), i + 1)), final: dl_final },
					{ name: "minimal-unknown-${ws}", width: w, fps: 10, frames: ref_inputs.map_with_index(|done, i| line_frame(w, ref_wait(i, done, Bool.False), i + 1)), final: dl_final },
					{ name: "minimal-compile-${ws}", width: w, fps: 10, frames: ref_inputs.map_with_index(|_, i| line_frame(w, Check({ label: ref_label, ms: (i + 1) * 100 }), i + 1)), final: cp_final },
				]
			},
		)
	}

	## R-DA18: the paint keys with a color and their colors (`#rrggbb`), for `_paint` of the dump (anim.py `PAINT`).
	palette : List((Str, Str))
	palette = [("f", "#a371f9"), ("k", "#f0a030"), ("b", "#e9ddff"), ("g", "#4a4458"), ("s", "#d8cca8"), ("d", "#8a8496"), ("c", "#a371f9"), ("p", "#7c38f5")]

	## R-DA18, TW37: the text of `docs/wait-anim/frames/frames.json`: the sets, then `_paint` and `_fps`, as anim.py `dump` wrote it (no spaces, the characters as they are).
	dump : {} -> Str
	dump = |{}| {
		one = |set| {
			frames = json_list(set.frames.map(|f| "{\"rows\":${json_list(f.rows.map(json_str))},\"paint\":${json_list(f.paint.map(json_str))}}"))
			"${json_str(set.name)}:{\"frames\":${frames},\"final\":${json_str(set.final)},\"fps\":${set.fps.to_str()}}"
		}
		keys = Str.join_with(Strip.palette.map(|(key, color)| "${json_str(key)}:${json_str(color)}"), ",")
		"{${Str.join_with(Strip.sets({}).map(one), ",")},\"_paint\":{${keys}},\"_fps\":10}"
	}

	## R-DA12, R-DA17 (Design Q702): the SGR parameters of a paint key: the 256-color codes of the reference palette, `1` for bold. The key space has no style.
	sgr : Str -> Str
	sgr = |key| match key {
		"f" => "38;5;141"
		"k" => "38;5;214"
		"b" => "38;5;189"
		"g" => "38;5;239"
		"s" => "38;5;187"
		"d" => "38;5;245"
		"t" => "1"
		"c" => "1;38;5;141"
		"p" => "38;5;99"
		_ => ""
	}

	## R-DA12, R-DA17: a row with color: each run of one key with a style is `ESC[<sgr>m<cells>ESC[0m`; cells of a key with no style have no escape.
	paint_row : Str, Str -> Str
	paint_row = |row, keys| {
		cells = chars(row)
		paint = chars(keys)
		var $out = ""
		var $run = ""
		var $key = ""
		var $i = 0
		while $i < cells.len() {
			cell = cells.get($i) ?? " "
			key = paint.get($i) ?? " "
			if $i > 0 and key != $key {
				$out = Str.concat($out, styled($run, $key))
				$run = ""
			}
			$key = key
			$run = Str.concat($run, cell)
			$i = $i + 1
		}
		Str.concat($out, styled($run, $key))
	}
}

# --- the state ---

Dl : { x : F64, phase : [Walk, Snatch, Carry], t : U64, tick : U64, moved : Bool, carry_tick : U64, walk_tick : Try(U64, [NoWalk]) }

Cp : { c : F64, seg : U64, phase : [Walk, Peck], t : U64, eaten : List(U64), rng : U64, starts : List(U64) }

# --- helpers ---

# The characters of a Str (UTF-8: a character starts at each byte that is not a continuation byte).
chars : Str -> List(Str)
chars = |text| {
	var $out = []
	var $cur = []
	for b in text.to_utf8() {
		if U8.bitwise_and(b, 0xC0) == 0x80 {
			$cur = $cur.append(b)
		} else {
			if !$cur.is_empty() {
				$out = $out.append(Str.from_utf8($cur) ?? "?")
			}
			$cur = [b]
		}
	}
	if ($cur.is_empty()) $out else $out.append(Str.from_utf8($cur) ?? "?")
}

# `List.set` in place (the index is always in the grid).
set_cell : List(Str), U64, Str -> List(Str)
set_cell = |cells, i, value| match cells.set(i, value) {
	Ok(changed) => changed
	Err(OutOfBounds) => []
}

# A sprite from its rows of text.
sprite : List(Str) -> List(List(Str))
sprite = |rows| rows.map(chars)

grid_rows : List(Str), U64, U64 -> List(Str)
grid_rows = |cells, width, height| {
	var $rows = []
	var $r = 0
	while $r < height {
		$rows = $rows.append(Str.join_with(cells.drop_first($r * width).take_first(width), ""))
		$r = $r + 1
	}
	$rows
}

# Python `math.floor`.
floor : F64 -> I64
floor = |x| F64.floor_to_i64_try(x) ?? 0

# Python `round`: a half rounds to the even neighbour.
round_even : F64 -> I64
round_even = |x| {
	f = floor(x)
	d = x - f.to_f64()
	if d > 0.5 {
		f + 1
	} else if d < 0.5 {
		f
	} else if f.is_even() {
		f
	} else {
		f + 1
	}
}

item : List(List(Str)), I64, I64, Str -> { cells : List(List(Str)), x : I64, y : I64, paint : Str }
item = |cells, x, y, paint| { cells, x, y, paint }

styled : Str, Str -> Str
styled = |run, key| {
	params = Strip.sgr(key)
	if (params.is_empty() or run.is_empty()) run else "\u(1b)[${params}m${run}\u(1b)[0m"
}

ms_of : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> U64
ms_of = |wait| match wait {
	Download({ ms, .. }) => ms
	Check({ ms, .. }) => ms
	Build({ ms, .. }) => ms
}

# The progress of a download with a known total, 0 to 1. A check, a build and no total: `Err(Unknown)` (the strip loops).
progress_of : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> Try(F64, [Unknown])
progress_of = |wait| match wait {
	Download({ done, total: Ok(total), .. }) => if (total == 0) Ok(1.0) else Ok((if (done > total) total else done).to_f64() / total.to_f64())
	_ => Err(Unknown)
}

# R-DA17 (TW24): the text row of a wait: the numbers of the 1-row line (R-DA16 order); under width 56 the rate goes.
text_of : U64, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> { row : Str, paint : Str }
text_of = |width, wait| match wait {
	Download({ name, done, total: Ok(total), ms }) => {
		kept = if (done > total) total else done
		pct = if (total == 0) 100 else kept * 100 // total
		rate = ToolchainReport.size_text(if (ms == 0) 0 else kept * 1000 // ms)
		sizes = Progress.sizes_of(kept, total)
		right = if (width >= 56) "${sizes}  ${pct.to_str()}%  ${rate}/s" else "${sizes}  ${pct.to_str()}%"
		Strip.text_row(width, name, right)
	}
	Download({ name, done, total: Err(Unknown), .. }) => Strip.text_row(width, name, ToolchainReport.size_text(done))
	Check({ label, ms }) => Strip.text_row(width, "checking ${label}", Progress.seconds_of(ms))
	Build({ label, ms }) => Strip.text_row(width, "building ${label}", Progress.seconds_of(ms))
}

# --- sprites (anim.py `SPRITES`; a space is transparent) ---

foot : List(List(Str))
foot = sprite([" ┃   ", " ┃   ", "╺┻━━╸"])

foot_up : List(List(Str))
foot_up = sprite([" ┃   ", "╭┸─╮ "])

box : List(List(Str))
box = sprite(["▗▄▄▄▖", "▝▀▀▀▘"])

grab : List(List(Str))
grab = sprite([" ┃   ┃ ", "┏┻   ┻┓", "┗     ┛"])

box_held : List(List(Str))
box_held = sprite(["  ▄▄▄  ", " ▀▀▀▀▀ "])

box_row : List(List(Str))
box_row = sprite([" █████ "])

grab_row : List(List(Str))
grab_row = sprite([" ┃   ┃ ", "┗     ┛"])

trail : List(List(Str))
trail = sprite(["- -"])

beak : List(List(Str))
beak = sprite(["╲━┓", " ╲┃", "  ╹"])

grain : List(List(Str))
grain = sprite(["•"])

dust : List(List(Str))
dust = sprite(["' '"])

# --- walking (anim.py `feet_at`, `feet_scene`, `hop_scene`) ---

stride : F64
stride = 4.0

gap : F64
gap = 7.0

# The back and the front foot: the place in the world and lifted or not.
feet_at : F64 -> List((F64, Bool))
feet_at = |c| {
	k = floor(c / stride).to_f64()
	u = c - k * stride
	base = k * stride
	front = if u < 1.0 {
		(base + gap, Bool.False)
	} else if u < 2.0 {
		(base + gap + (u - 1.0) * stride, Bool.True)
	} else {
		(base + gap + stride, Bool.False)
	}
	back = if (u < 3.0) (base, Bool.False) else (base + (u - 3.0) * stride, Bool.True)
	[back, front]
}

# Two walking feet for the body place c, with the body drawn at screen_x. The sprite starts 1 column left of the leg (`GAP // 2` is 3).
feet_scene : F64, F64 -> List({ cells : List(List(Str)), x : I64, y : I64, paint : Str })
feet_scene = |c, screen_x| feet_at(c).map(
	|(pos, up)| {
		x = screen_x + (pos - c) - 3.0 - 1.0
		item(if (up) foot_up else foot, round_even(x), 0, "f")
	},
)

# Both feet together: one hop moves STRIDE columns; the feet are up in the middle.
hop_scene : F64, F64 -> List({ cells : List(List(Str)), x : I64, y : I64, paint : Str })
hop_scene = |c, screen_x| {
	k = floor(c / stride).to_f64()
	u = c - k * stride
	up = 1.2 <= u and u < stride - 0.4
	pos = if (up) c else k * stride
	cells = if (up) foot_up else foot
	x = round_even(screen_x + (pos - c) - 3.0 - 1.0)
	[item(cells, x, 0, "f"), item(cells, x + 7, 0, "f")]
}

# --- the download strip (anim.py `dl_step`, `dl_scene`) ---

snatch_len : U64
snatch_len = 9

# The steps of the snatch: hop, hop, land, land, grab, grab, grab, lift, lift.
snatch_at : U64 -> [Hop, Land, Grab, Lift]
snatch_at = |t| if (t < 2) Hop else if (t < 4) Land else if (t < 7) Grab else Lift

# The carried box bobs: the lift in half rows over its lowest place (anim.py `cycloid_levels(top=4)`).
bob : List(I64)
bob = [4, 2, 1, 0, 0, 0, 0, 0, 1, 2]

dl_box_x : U64 -> I64
dl_box_x = |width| (width // 2).to_i64_wrap() - 2

# The ground now: the line in the middle of row 2, the line at the bottom of row 2, or none. It drops at the take-off and comes back when a new walk starts.
dl_ground : Dl -> [Mid, Low, Gone]
dl_ground = |s| {
	stage = |k| if (k == 0) Mid else if (k == 1) Low else Gone
	match (s.phase, s.walk_tick) {
		(Carry, _) => stage(U64.min((s.tick - s.carry_tick) // 3, 2))
		(Walk, Ok(walk_tick)) => stage(U64.minus_saturated(2, (s.tick - walk_tick) // 3))
		_ => Mid
	}
}

dl_step : Dl, U64, Try(F64, [Unknown]) -> Dl
dl_step = |s, width, progress| {
	tick = s.tick + 1
	bx = dl_box_x(width)
	target = match progress {
		Ok(p) => -10.0 + p * (width + 10).to_f64()
		Err(Unknown) => s.x + 1.0
	}
	move = F64.max(0.0, F64.min(target - s.x, 1.5))
	moved = move > 0.05
	match s.phase {
		Walk => {
			x = s.x + move
			front = feet_scene(x, x).fold(I64.lowest, |top, f| if (f.x > top) f.x else top)
			if front + 4 >= bx - 2 {
				{ ..s, tick, moved, x, phase: Snatch, t: 0 }
			} else {
				{ ..s, tick, moved, x }
			}
		}
		Snatch => {
			t = s.t + 1
			if t >= snatch_len {
				{ ..s, tick, moved, t, phase: Carry, x: (bx + 2).to_f64(), carry_tick: tick }
			} else {
				{ ..s, tick, moved, t }
			}
		}
		Carry => {
			x = s.x + move
			if progress.is_err() and x > (width + 6).to_f64() {
				{ ..s, tick, moved, x: -10.0, phase: Walk, walk_tick: Ok(tick) }
			} else {
				{ ..s, tick, moved, x }
			}
		}
	}
}

dl_scene : Dl, U64 -> List({ cells : List(List(Str)), x : I64, y : I64, paint : Str })
dl_scene = |s, width| {
	bx = dl_box_x(width)
	g = dl_ground(s)
	ground = match g {
		Mid => [item([List.repeat("─", width)], 0, 2, "g")]
		Low => [item([List.repeat("▁", width)], 0, 2, "g")]
		Gone => []
	}
	rest = match s.phase {
		Walk => {
			boxed = if (g == Mid) [item(box, bx, 1, "b")] else []
			boxed.concat(feet_scene(s.x, s.x))
		}
		Snatch => match snatch_at(s.t) {
			Hop => [item(box, bx, 1, "b"), item(foot_up, bx - 6, 0, "f"), item(foot_up, bx + 5, 0, "f")]
			Land => [item(box, bx, 1, "b"), item(foot, bx - 6, 0, "f"), item(foot, bx + 5, 0, "f")]
			Grab => [item(grab, bx - 1, 0, "f"), item(box_held, bx - 1, 1, "b")]
			Lift => [item(grab, bx - 1, -1, "f"), item(box_held, bx - 1, 0, "b")]
		}
		Carry => {
			xf = s.x - 3.0
			x = floor(xf)
			lift = bob.get((s.tick - s.carry_tick + 2) % 10) ?? 0
			h = if (g == Gone) 4 - lift else I64.min(3, 4 - lift)
			held = if h.is_odd() {
				y = (h - 1) // 2
				{ items: [item(grab, x, y - 1, "f"), item(box_held, x, y, "b")], low: y + 1 }
			} else {
				y = h // 2
				{ items: [item(grab_row, x, y - 1, "f"), item(box_row, x, y, "b")], low: y }
			}
			if (s.moved and lift > 0) held.items.append(item(trail, floor(xf - 4.0), held.low, "d")) else held.items
		}
	}
	ground.concat(rest)
}

download_frames : U64, Bool -> List({ rows : List(Str), paint : List(Str) })
download_frames = |width, known| {
	var $s = Strip.download(width)
	var $out = []
	var $i = 0
	for done in ref_inputs {
		wait = ref_wait($i, done, known)
		$s = Strip.step($s, wait)
		$out = $out.append(Strip.frame($s, wait))
		$i = $i + 1
	}
	$out
}

# --- the compile strip (anim.py `cp_step`, `cp_scene`) ---

# The plan, repeated: the columns to move, how, the pecks.
plan_at : U64 -> { dist : U64, hop : Bool, pecks : U64 }
plan_at = |seg| match seg % 4 {
	0 => { dist: 12, hop: Bool.False, pecks: 3 }
	1 => { dist: 8, hop: Bool.True, pecks: 2 }
	2 => { dist: 16, hop: Bool.False, pecks: 4 }
	_ => { dist: 8, hop: Bool.True, pecks: 2 }
}

# The world place of stop `seg`.
stop_at : U64 -> F64
stop_at = |seg| {
	var $c = 0
	var $i = 0
	while $i <= seg {
		$c = $c + plan_at($i).dist
		$i = $i + 1
	}
	$c.to_f64()
}

peck_len : U64
peck_len = 4

gap_min : U64
gap_min = 10

gap_max : U64
gap_max = 30

pre_ticks : U64
pre_ticks = 6

post_ticks : U64
post_ticks = 6

beak_ahead : I64
beak_ahead = 9

# The beak y of one peck: half in, hit, half in, out of view.
peck_y : U64 -> Try(I64, [Out])
peck_y = |i| match i {
	0 => Ok(-1)
	1 => Ok(0)
	2 => Ok(-1)
	_ => Err(Out)
}

beak_y : U64, List(U64) -> Try(I64, [Out])
beak_y = |t, starts| match starts.find_first(|st| st <= t and t < st + peck_len) {
	Ok(st) => peck_y(t - st)
	Err(_) => Err(Out)
}

cp_step : Cp -> Cp
cp_step = |s| {
	stop_c = stop_at(s.seg)
	planned = plan_at(s.seg)
	match s.phase {
		Walk => {
			speed : F64
			speed = if (planned.hop) 0.4 else 0.3
			c = F64.min(s.c + speed, stop_c)
			if c >= stop_c {
				b = Strip.burst(s.rng, planned.pecks)
				{ ..s, c, phase: Peck, t: 0, rng: b.rng, starts: b.starts }
			} else {
				{ ..s, c }
			}
		}
		Peck => {
			t = s.t + 1
			last = s.starts.last() ?? 0
			eaten = if (t == last + 1) s.eaten.append(s.seg) else s.eaten
			if t >= last + peck_len + post_ticks {
				{ ..s, t, eaten, phase: Walk, seg: s.seg + 1 }
			} else {
				{ ..s, t, eaten }
			}
		}
	}
}

# The ground of the compile strip: a light line with a few grass blades, fixed in the world, so they scroll with the camera. I64: `u` is negative left of 0.
ground_row : U64, I64 -> List(Str)
ground_row = |width, offset| {
	var $out = []
	var $i = 0
	while $i < width.to_i64_wrap() {
		u = $i + offset
		h = I64.bitwise_and(I64.shr_wrap(u * 2654435761, 7), 15)
		$out = $out.append(if (h == 0) "╵" else "─")
		$i = $i + 1
	}
	$out
}

cp_scene : Cp, U64 -> List({ cells : List(List(Str)), x : I64, y : I64, paint : Str })
cp_scene = |s, width| {
	cam = (width // 3).to_i64_wrap()
	off = round_even(s.c) - cam
	var $items = [item([ground_row(width, off)], 0, 2, "g")]
	var $i = 0
	while $i < s.seg + 3 {
		if !s.eaten.contains($i) {
			gx = stop_at($i) + 9.0 + 2.0 - off.to_f64()
			$items = $items.append(item(grain, round_even(gx), 2, "s"))
		}
		$i = $i + 1
	}
	feet = if (s.phase == Walk and plan_at(s.seg).hop) hop_scene(s.c, cam.to_f64()) else feet_scene(s.c, cam.to_f64())
	$items = $items.concat(feet)
	if s.phase == Peck {
		match beak_y(s.t, s.starts) {
			Ok(y) => {
				bx = cam + beak_ahead
				$items = $items.append(item(beak, bx, y, "k"))
				if y == 0 {
					$items = $items.append(item(dust, bx + 1, 2, "d"))
				}
			}
			Err(Out) => {}
		}
	}
	$items
}

compile_frames : U64 -> List({ rows : List(Str), paint : List(Str) })
compile_frames = |width| {
	var $s = Strip.compile(width)
	var $out = []
	var $i = 0
	while $i < 200 {
		wait = Check({ label: ref_label, ms: ($i + 1) * 50 })
		$s = Strip.step($s, wait)
		$out = $out.append(Strip.frame($s, wait))
		$i = $i + 1
	}
	$out
}

# --- the inputs of the visual reference (TW24) ---

ref_total : U64
ref_total = 95_000_000

ref_label : Str
ref_label = "main.roc on roc 0.1.0"

# The 100 ticks of the reference's fake download (anim.py `fake_download`): the done bytes of tick i, rounded to whole bytes.
ref_inputs : List(U64)
ref_inputs = [1011656, 2103705, 3272944, 4513089, 5815032, 7167199, 8556016, 9966446, 11382591, 12788326, 14167940, 15506764, 16791754, 18012014, 19159226, 20227988, 21216022, 22124270, 22956854, 23720914, 24426320, 25085282, 25711860, 26321407, 26929952, 26980535, 27031118, 27081700, 27132283, 27182866, 27233449, 27284031, 27334614, 27385197, 28596802, 29874315, 31207138, 32582467, 33985803, 35401532, 36813543, 38205877, 39563357, 40872195, 42120545, 43298969, 44400820, 45422502, 46363614, 47226969, 48018480, 48746923, 49423588, 50061832, 50676539, 51283537, 51898956, 52538594, 53217282, 53948295, 54742819, 55609513, 56554155, 57579417, 58684756, 59866437, 61117683, 62428940, 63788267, 65181800, 66594317, 68009837, 69412258, 70786002, 72116633, 73391436, 74599919, 75734235, 76789494, 77763959, 78659111, 79479595, 80233033, 80929719, 81582210, 82204824, 82813072, 83423036, 84050730, 84711462, 85419221, 86186124, 87021927, 87933642, 88925252, 89997558, 91148140, 92371461, 93659081, 95000000]

ref_wait : U64, U64, Bool -> [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })]
ref_wait = |i, done, known| Download({ name: "roc 0.1.0", done, total: if (known) Ok(ref_total) else Err(Unknown), ms: (i + 1) * 100 })

# R-DA18: one frame of the 1-row line (`Progress.line`, UTF-8, no color); paint `p` under the part that has the purple with color.
line_frame : U64, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })], U64 -> { rows : List(Str), paint : List(Str) }
line_frame = |width, wait, n| {
	row = Progress.line({ wait, width, look: { ascii: Bool.False, color: Bool.False }, frame: n })
	colored = Progress.line({ wait, width, look: { ascii: Bool.False, color: Bool.True }, frame: n })
	{ rows: [row], paint: [line_paint(colored)] }
}

# The paint of a colored 1-row line: `p` for the cells between the purple and the reset, a space for the others.
line_paint : Str -> Str
line_paint = |colored| {
	parts = colored.split_on("\u(1b)[38;5;99m")
	keys = parts.map_with_index(
		|part, i| if i == 0 {
			List.repeat(" ", chars(part).len())
		} else {
			match part.split_on("\u(1b)[0m") {
				[inside, .. as after] => List.repeat("p", chars(inside).len()).concat(List.repeat(" ", chars(Str.join_with(after, "")).len()))
				[] => []
			}
		},
	)
	Str.join_with(keys.join_map(|k| k), "")
}

json_str : Str -> Str
json_str = |s| "\"${s.replace_each("\\", "\\\\").replace_each("\"", "\\\"")}\""

json_list : List(Str) -> Str
json_list = |items| "[${Str.join_with(items, ",")}]"
