import ToolchainReport

## Slice 294 (Design Q692 D8, Q695, Q697, Q699, Q700; CLI R-DA10 to R-DA16, R-DA6): the pure part of the progress engine. The command code (`WaitFlow`) asks these functions what to draw,
## and draws with `Fx.draw!`. The unit tests are `tests/unit/ProgressTest.roc` (driver `tests/unit/l0-25.roc`). The 1-row line uses the minimal bird of `research/wait-anim/anim.py` (slice 295 owns the look).
##
## | Function | Gives | Rule |
## | --- | --- | --- |
## | `look` | `Off`, or the 1-row line with its ASCII and color choice | R-DA10, R-DA11, R-DA12 |
## | `due` | true from 1000 ms: the first frame of a wait | R-DA11 |
## | `line` | one row of the 1-row line, exactly `width` columns, no line end | R-DA13, R-DA16 |
## | `end_line` | the final line of a wait that ended | R-DA14 |
## | `sum` | one display for parallel downloads | R-DA13, R-DA5 |
## | `round` | the kind and the label of one probe round | R-DA14 |
## | `round_failed` | a probe round that stops with an error (a probe did not start) | R-DA14 |
Progress :: [].{

	## A wait. `done` is the size of the temp file (R-DA6), `total` the asset size or the artifact `size`, `ms` the time since the wait started. `label` of a check is `<file> on roc <id>`, of a build `<app> on roc <id>`.
	Wait : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })]

	## The look of the waits of one command.
	Look : [Off, Line({ ascii : Bool, color : Bool })]

	## R-DA11: Talon draws only when stderr is a terminal, there is no `--quiet` and no `--json`, `TERM` is not `dumb`, the setting is not `off`, and the system is not Windows (Design Q699).
	## R-DA12: `auto` and `line` give the 1-row line (R-DA10: a bird word too; `Strip.style` turns it into the 4-row strips, slice 295). The ASCII form when the locale (the first set of `LC_ALL`, `LC_CTYPE`, `LANG`; an empty
	## variable is not set) does not name UTF-8 (any case, with or without the dash) or names a CJK language. `NO_COLOR` (any value) takes away the color.
	look : { stderr_tty : Bool, quiet : Bool, json : Bool, env : Dict(Str, Str), setting : [Auto, Line, Off], bird : Bool, windows : Bool } -> [Off, Line({ ascii : Bool, color : Bool })]
	look = |facts| {
		dumb = facts.env.get("TERM") == Ok("dumb")
		if !facts.stderr_tty or facts.quiet or facts.json or dumb or facts.setting == Off or facts.windows {
			Off
		} else {
			Line({ ascii: !utf8_locale(facts.env), color: facts.env.get("NO_COLOR").is_err() })
		}
	}

	## R-DA11: a wait that ends in under 1 s draws no frame. `ms` is the time since the wait started.
	due : U64 -> Bool
	due = |ms| ms >= 1000

	## R-DA13, R-DA16: one row of the 1-row line: the lane (UTF-8) or the bar (ASCII) takes the free columns, then the text. `frame` is the frame number (`ms // 100`).
	line : { wait : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })], width : U64, look : { ascii : Bool, color : Bool }, frame : U64 } -> Str
	line = |row| {
		texts = text_forms(row.wait)
		fits = texts.find_first(|t| columns(t) + 10 <= row.width) ?? (texts.last() ?? "")
		lane = row.width.minus_saturated(columns(fits))
		drawn = match row.wait {
			Download({ done, total: Ok(total), .. }) => if (row.look.ascii) bar(lane, done, total, row.look.color) else trail_lane(lane, done, total, row.frame, row.look.color)
			_ => if (row.look.ascii) ascii_loop(lane, row.frame, row.look.color) else bird_loop(lane, row.frame, row.look.color)
		}
		"${drawn}${fits}"
	}

	## R-DA14: the final line of a wait that ended: `✓ <name>  <done>  <s> s`, `✓ checked <label>  <s> s`, `✓ built <label>  <s> s`. ASCII: `ok` for `✓`. Color: only the mark.
	end_line : { wait : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })], look : { ascii : Bool, color : Bool } } -> Str
	end_line = |facts| {
		plain = if (facts.look.ascii) "ok" else "✓"
		mark = if (facts.look.color) "${purple}${plain}${reset}" else plain
		rest = match facts.wait {
			Download({ name, done, ms, .. }) => "${name}  ${ToolchainReport.size_text(done)}  ${seconds(ms)}"
			Check({ label, ms }) => "checked ${label}  ${seconds(ms)}"
			Build({ label, ms }) => "built ${label}  ${seconds(ms)}"
		}
		"${mark} ${rest}"
	}

	## R-DA13, R-DA5: one display for several downloads. The name is the first item that is not complete (all complete: the last item). The total is known only when each total is known.
	sum : List({ name : Str, done : U64, total : Try(U64, [Unknown]) }) -> { name : Str, done : U64, total : Try(U64, [Unknown]) }
	sum = |items| {
		running = items.find_first(
			|item| match item.total {
				Ok(total) => item.done < total
				Err(Unknown) => Bool.True
			},
		)
		name = match running {
			Ok(item) => item.name
			Err(_) => items.last().map_ok(|item| item.name) ?? ""
		}
		total = items.fold(
			Ok(0),
			|acc, item| match (acc, item.total) {
				(Ok(a), Ok(t)) => Ok(a + t)
				_ => Err(Unknown)
			},
		)
		{ name, done: items.fold(0, |acc, item| acc + item.done), total }
	}

	## R-DA14 (Design Q699): one display for a probe round. One subject on one compiler: `<subject> on roc <id>`; on k compilers: `<subject> on <k> compilers`.
	## More subjects: `<n> items on roc <id>` or `<n> items on <k> compilers` (n probes). `Build` when each probe is a build.
	round : List({ subject : Str, compiler : Str, build : Bool }) -> { kind : [Check, Build], label : Str }
	round = |probes| {
		subjects = distinct(probes.map(|p| p.subject))
		compilers = distinct(probes.map(|p| p.compiler))
		on = match compilers {
			[one] => "roc ${one}"
			_ => "${compilers.len().to_str()} compilers"
		}
		what = match subjects {
			[one] => one
			_ => "${probes.len().to_str()} items"
		}
		kind = if (!probes.is_empty() and probes.all(|p| p.build)) Build else Check
		{ kind, label: "${what} on ${on}" }
	}

	## Slice 295 (R-DA17): the text of the time of a wait, `<s> s` (the text row of a strip uses the numbers of the 1-row line).
	seconds_of : U64 -> Str
	seconds_of = |ms| seconds(ms)

	## Slice 295 (R-DA17): `<done>/<total> <unit>` in the unit of the total, as the 1-row line writes it.
	sizes_of : U64, U64 -> Str
	sizes_of = |done, total| sizes_text(done, total)

	## R-DA14 (Design Q700): a probe round is a failed wait only when a probe did not start. Errors, a hang and a crash are results.
	round_failed : List([Exited(I32), Signaled(I32), TimedOut, NotStarted(Str)]) -> Bool
	round_failed = |ends| ends.any(
		|ended| match ended {
			NotStarted(_) => Bool.True
			_ => Bool.False
		},
	)
}

esc : Str
esc = "\u(1b)"

purple : Str
purple = "${esc}[38;5;99m"

reset : Str
reset = "${esc}[0m"

# The wings: anim.py `FLAP` (2 frames a pose).
pose : U64 -> Str
pose = |frame| match (frame // 2) % 10 {
	0 | 4 => " ╲✓╱ "
	2 | 6 => " ╱✓╲ "
	_ => " -✓- "
}

# The cells of the bird.
pose_cells : U64 -> List(Str)
pose_cells = |frame| match (frame // 2) % 10 {
	0 | 4 => [" ", "╲", "✓", "╱", " "]
	2 | 6 => [" ", "╱", "✓", "╲", " "]
	_ => [" ", "-", "✓", "-", " "]
}

tail_cells : List(Str)
tail_cells = ["╌", "─", "─", "━", "━"]

# The columns of a row: the code points (each character of the line is 1 column wide). The text has no escapes.
columns : Str -> U64
columns = |text| text.to_utf8().keep_if(|b| U8.bitwise_and(b, 0xC0) != 0x80).len()

# `ms // 100` as tenths and the unit: `3.1 s`.
seconds : U64 -> Str
seconds = |ms| "${tenths(ms // 100)} s"

tenths : U64 -> Str
tenths = |n| "${(n // 10).to_str()}.${(n % 10).to_str()}"

# The text of the line, from the full form to the shortest: the rate goes first, then the name (or the label).
text_forms : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> List(Str)
text_forms = |wait| match wait {
	Download({ name, done, total: Ok(total), ms }) => {
		kept = if (done > total) total else done
		sizes = sizes_text(kept, total)
		pct = if (total == 0) 100 else kept * 100 // total
		rate = ToolchainReport.size_text(if (ms == 0) 0 else kept * 1000 // ms)
		["  ${name}  ${sizes}  ${pct.to_str()}%  ${rate}/s", "  ${name}  ${sizes}  ${pct.to_str()}%", "  ${sizes}  ${pct.to_str()}%"]
	}
	Download({ name, done, total: Err(Unknown), .. }) => ["  ${name}  ${ToolchainReport.size_text(done)}", "  ${ToolchainReport.size_text(done)}"]
	Check({ label, ms }) => ["  checking ${label}  ${seconds(ms)}", "  ${seconds(ms)}"]
	Build({ label, ms }) => ["  building ${label}  ${seconds(ms)}", "  ${seconds(ms)}"]
}

# `<done>/<total> <unit>` in the unit of the total (`ToolchainReport.size_text`): one digit after the point, whole bytes for B.
sizes_text : U64, U64 -> Str
sizes_text = |done, total| if total < 1000 {
	"${done.to_str()}/${total.to_str()} B"
} else if total < 999_950 {
	"${tenths((done + 50) // 100)}/${tenths((total + 50) // 100)} KB"
} else if total < 999_950_000 {
	"${tenths((done + 50_000) // 100_000)}/${tenths((total + 50_000) // 100_000)} MB"
} else {
	"${tenths((done + 50_000_000) // 100_000_000)}/${tenths((total + 50_000_000) // 100_000_000)} GB"
}

# `round(done / total * cols)`, a half rounds up.
part : U64, U64, U64 -> U64
part = |done, total, cols| if total == 0 {
	cols
} else {
	kept = if (done > total) total else done
	(2 * kept * cols + total) // (2 * total)
}

paint : Str, Bool -> Str
paint = |text, color| if (color and !text.is_empty()) "${purple}${text}${reset}" else text

# UTF-8, total known: the trail, the bird, the rest of the track.
trail_lane : U64, U64, U64, U64, Bool -> Str
trail_lane = |lane, done, total, frame, color| if lane < 5 {
	" ".repeat(lane)
} else {
	room = lane - 5
	p = part(done, total, room)
	"${paint("${"━".repeat(p)}${pose(frame)}", color)}${"─".repeat(room - p)}"
}

# ASCII, total known: `[`, `=` for the part done, `>`, spaces, `]`.
bar : U64, U64, U64, Bool -> Str
bar = |lane, done, total, color| if lane < 3 {
	" ".repeat(lane)
} else {
	inside = lane - 2
	n0 = part(done, total, inside)
	n = if (n0 > inside - 1) inside - 1 else n0
	"[${paint("${"=".repeat(n)}>", color)}${" ".repeat(inside - 1 - n)}]"
}

# The visible part of a sprite whose first column is `x` (signed) in a lane of `lane` columns: the spaces before, the cells, the spaces after.
cut : U64, I64, List(Str), Bool -> Str
cut = |lane, x, cells, color| {
	width = lane.to_i64_wrap()
	count = cells.len().to_i64_wrap()
	first = if (x < 0) 0 else x
	last = if (x + count > width) width else x + count
	if last <= first {
		" ".repeat(lane)
	} else {
		shown = cells.drop_first((first - x).to_u64_wrap()).take_first((last - first).to_u64_wrap())
		before = " ".repeat(first.to_u64_wrap())
		after = " ".repeat((width - last).to_u64_wrap())
		"${before}${paint(Str.join_with(shown, ""), color)}${after}"
	}
}

# UTF-8, no known total (and a check or a build): the bird flies across and wraps, the tail in the 5 columns before it (anim.py `lane_loop`).
bird_loop : U64, U64, Bool -> Str
bird_loop = |lane, frame, color| {
	x = ((frame * 4 // 5) % (lane + 10)).to_i64_wrap() - 10
	cut(lane, x, tail_cells.concat(pose_cells(frame)), color)
}

# ASCII, no known total: `==>` moves across the inside of the bar and wraps.
ascii_loop : U64, U64, Bool -> Str
ascii_loop = |lane, frame, color| if lane < 2 {
	" ".repeat(lane)
} else {
	inside = lane - 2
	x = ((frame * 4 // 5) % (inside + 3)).to_i64_wrap() - 3
	"[${cut(inside, x, ["=", "=", ">"], color)}]"
}

# R-DA11, R-DA12: the locale is UTF-8 and not CJK.
utf8_locale : Dict(Str, Str) -> Bool
utf8_locale = |env| {
	set = ["LC_ALL", "LC_CTYPE", "LANG"].keep_oks(|name| env.get(name)).keep_if(|value| !value.is_empty())
	match set.first() {
		Err(_) => Bool.False
		Ok(value) => {
			low = value.with_ascii_lowercased()
			language = low.split_on("_").first().map_ok(|s| s.split_on(".").first() ?? s) ?? low
			utf8 = low.contains("utf-8") or low.contains("utf8")
			utf8 and !["ja", "ko", "zh"].contains(language)
		}
	}
}

distinct : List(Str) -> List(Str)
distinct = |items| items.fold([], |acc, item| if (acc.contains(item)) acc else acc.append(item))
