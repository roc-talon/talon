import lib.Progress

ProgressTest :: [].{}

# Slice 294 (docs/first-run-plan.md W4; Design Q692 D8, Q695, Q697; CLI R-DA10 to R-DA16, R-DA6, R-NM6, R-FL4, R-EV9, R-HF1). The pure part of the progress engine.
# The expected value of each row is the text of the design, or a proposal of the test agent for the human review (R-OUT2, TW24), not the code.
# This module calls functions that do not exist yet (red on purpose: a compile error), so it has the driver tests/unit/l0-25.roc.
#
# New signatures (proposed; the code agent may dispute them, TW18). `Progress` is a new module of cli/lib (pure). `Wait` is the type below, written out in each signature.
#
#   Wait : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })]
#
# | Function | Signature | Rule |
# | --- | --- | --- |
# | `Progress.look` | `{ stderr_tty : Bool, quiet : Bool, json : Bool, env : Dict(Str, Str), setting : [Auto, Line, Off], bird : Bool, windows : Bool } -> [Off, Line({ ascii : Bool, color : Bool })]` (a bad value of the setting is `Auto`, R-DA12) | R-DA10, R-DA11, R-DA12 |
# | `Progress.due` | `U64 -> Bool` (the ms since the wait started: a frame is drawn only from 1000 ms) | R-DA11 (the 1 s rule) |
# | `Progress.line` | `{ wait : Wait, width : U64, look : { ascii : Bool, color : Bool }, frame : U64 } -> Str` (one row, no line end, no cursor escapes) | R-DA13, R-DA16 |
# | `Progress.end_line` | `{ wait : Wait, look : { ascii : Bool, color : Bool } } -> Str` (no line end) | R-DA14 |
# | `Progress.round` | `List({ subject : Str, compiler : Str, build : Bool }) -> { kind : [Check, Build], label : Str }` (the caller makes `Check({ label, ms })` or `Build({ label, ms })`) | R-DA14 (one display for a probe round, Design Q699) |
# | `Progress.round_failed` | `List([Exited(I32), Signaled(I32), TimedOut, NotStarted(Str)]) -> Bool` (the ends of the probes of a round: a failed wait erases, else the final line) | R-DA14 (Design Q700) |
# | `Progress.sum` | `List({ name : Str, done : U64, total : Try(U64, [Unknown]) }) -> { name : Str, done : U64, total : Try(U64, [Unknown]) }` | R-DA13 (one display for parallel downloads) |
#
# `done` is the size of the temp file (R-DA6), `total` the asset size or the artifact `size` (R-DA6), `ms` the time since the wait started, `frame` the frame number (10 a second: `ms // 100`).
# `name` is the name of the item (`roc 0.1.0`: `roc` and the compiler id). `label` of a check is `<file> on roc <id>`, of a build `<app> on roc <id>`.
#
# The layout of the 1-row line (TW24 proposals; the order of the parts is the order of R-DA16, Design Q699):
#
# | Form | Row |
# | --- | --- |
# | UTF-8, total known | `<lane>  <name>  <done>/<total> <unit>  <pct>%  <rate>/s` |
# | UTF-8, total not known | `<lane>  <name>  <done>` (R-DA13: the bytes only) |
# | UTF-8, check or build | `<lane>  checking <label>  <s> s` (`building <label>` for a build) |
# | ASCII | The UTF-8 row with the bar `[<inside>]` in the place of the lane (Design Q699: one order, name, bytes, percent, rate) |
#
# - The lane (UTF-8) or the bar (ASCII: `[`, the inside, `]`) takes the free columns, so each row has exactly `width` columns. No part is padded.
# - When the lane or the bar would have fewer than 10 columns, the rate goes first, then the name or the label. (At width 40 the rate of `roc 0.1.0` goes; under 40 the name goes too.)
# - Lane, total known: `━` for the part done (the trail), the bird ` <w>✓<w> ` (5 columns), `─` for the rest. Trail length `p = round(done / total * (lane - 5))`, a half rounds up.
# - Bar, total known: inside the brackets (`lane - 2` columns), `=` for the part done, then `>`: `round(done / total * inside)` times `=`, at most `inside - 1`, then spaces.
# - The wings change with the frame (research/wait-anim/anim.py `FLAP`): pose `FLAP[(frame // 2) % 10]` of up, mid, down, mid, up, mid, down, mid, mid, mid. up ` ╲✓╱ `, mid ` -✓- `, down ` ╱✓╲ `.
# - Total not known, and a check or a build: the bird flies across and wraps (anim.py `lane_loop`): the bird starts at column `x = (frame * 4 // 5) % (lane + 10) - 5`, with the tail `╌──━━` in the 5 columns before it. Spaces elsewhere. Cut at the edges.
#   ASCII: `==>` starts at column `x = (frame * 4 // 5) % (inside + 3) - 3` of the inside, cut at the edges.
# - Units: `<done>/<total> <unit>` has the unit of the total (`Toolchain.size_text`: B, KB, MB, GB), one digit after the point (B: whole bytes). `<done>` alone is `Toolchain.size_text`.
#   `<pct>` is `done * 100 // total` (rounded down, so 100 only at the end). `<rate>` is `Toolchain.size_text(done * 1000 // ms)`. `<s>` is `ms // 100` as tenths (`3.1`), rounded down.
# - Color (not with `NO_COLOR`): the lane from the start of the trail (or tail) to the end of the bird, or the `=...>` of the bar, is in `ESC[38;5;99m` ... `ESC[0m` (Talon purple, 256-color 99). The rest has no color.
# - Probe round (R-DA14, Design Q699: one display for a round, the count in its label): `Progress.round`, below.
# - End line (R-DA14): `✓ <name>  <done>  <s> s`, `✓ checked <label>  <s> s`, `✓ built <label>  <s> s`. ASCII: `ok` in place of `✓`. Color: only the `✓` (or `ok`) is purple.

esc = "\u(1b)"

purple = "${esc}[38;5;99m"

reset = "${esc}[0m"

utf8 = { ascii: Bool.False, color: Bool.False }

ascii = { ascii: Bool.True, color: Bool.False }

utf8_color = { ascii: Bool.False, color: Bool.True }

ascii_color = { ascii: Bool.True, color: Bool.True }

# The design example of R-DA16: 42.1 of 95.0 MB, 44 %, 8.3 MB/s (42100000 * 1000 // 5072 = 8300473 bytes a second).
example = Download({ name: "roc 0.1.0", done: 42_100_000, total: Ok(95_000_000), ms: 5072 })

up = " ╲✓╱ "

mid = " -✓- "

down = " ╱✓╲ "

trail = |n| "━".repeat(n)

track = |n| "─".repeat(n)

spaces = |n| " ".repeat(n)

# The number of columns of a row: the code points (every character of the line is 1 column wide), with the color escapes taken away.
columns = |row| {
	plain = row.replace_each(purple, "").replace_each(reset, "")
	plain.to_utf8().keep_if(|b| U8.bitwise_and(b, 0xC0) != 0x80).len()
}

line = |wait, width, look, frame| Progress.line({ wait, width, look, frame })

look_of = |pairs, tty, quiet, json, setting, bird| Progress.look({ stderr_tty: tty, quiet, json, env: Dict.from_list(pairs), setting, bird, windows: Bool.False })

utf8_env = [("LANG", "C.UTF-8")]

# R-DA11: Talon draws only when all are true: stderr is a terminal, no `--quiet`, no `--json`, `TERM` is not `dumb`, the setting is not `off`. Else nothing.
# R-DA12: `auto` and `line` give the 1-row line. R-DA10: `look` gives the 1-row line for a bird word too; from slice 295 `Strip.style` turns it into the strips (tests/unit/StripTest.roc).
expect {
	on = Line({ ascii: Bool.False, color: Bool.True })
	rows = [
		("R-DA11: all true: the 1-row line, UTF-8, color", utf8_env, Bool.True, Bool.False, Bool.False, Auto, Bool.False, on),
		("R-DA11: stderr is not a terminal", utf8_env, Bool.False, Bool.False, Bool.False, Auto, Bool.False, Off),
		("R-DA11, R-FL4: --quiet", utf8_env, Bool.True, Bool.True, Bool.False, Auto, Bool.False, Off),
		("R-DA11: --json", utf8_env, Bool.True, Bool.False, Bool.True, Auto, Bool.False, Off),
		("R-DA11: TERM=dumb", [("LANG", "C.UTF-8"), ("TERM", "dumb")], Bool.True, Bool.False, Bool.False, Auto, Bool.False, Off),
		("R-DA11: TERM=xterm-256color draws", [("LANG", "C.UTF-8"), ("TERM", "xterm-256color")], Bool.True, Bool.False, Bool.False, Auto, Bool.False, on),
		("R-DA11: TERM not set draws (only dumb stops it)", utf8_env, Bool.True, Bool.False, Bool.False, Auto, Bool.False, on),
		("R-DA11, R-DA12: progress = off", utf8_env, Bool.True, Bool.False, Bool.False, Off, Bool.False, Off),
		("R-DA12: progress = line", utf8_env, Bool.True, Bool.False, Bool.False, Line, Bool.False, on),
		("R-DA10: a bird word with auto: the 1-row line here (slice 295: `Strip.style` picks the strips, StripTest)", utf8_env, Bool.True, Bool.False, Bool.False, Auto, Bool.True, on),
		("R-DA10: a bird word with line", utf8_env, Bool.True, Bool.False, Bool.False, Line, Bool.True, on),
		("R-DA11: a bird word with off: nothing", utf8_env, Bool.True, Bool.False, Bool.False, Off, Bool.True, Off),
		("R-DA11: a bird word, no terminal: nothing", utf8_env, Bool.False, Bool.False, Bool.False, Auto, Bool.True, Off),
		("R-DA11: off and --quiet", utf8_env, Bool.True, Bool.True, Bool.False, Off, Bool.False, Off),
	]
	# R-DA11 (Design Q699): on Windows Talon draws nothing until the TTY test of R-HF1 is built there.
	windows = Progress.look({ stderr_tty: Bool.True, quiet: Bool.False, json: Bool.False, env: Dict.from_list(utf8_env), setting: Line, bird: Bool.False, windows: Bool.True })
	dbg windows
	bad = rows.keep_if(|(_, env, tty, quiet, json, setting, bird, want)| look_of(env, tty, quiet, json, setting, bird) != want).map(|(label, env, tty, quiet, json, setting, bird, want)| (label, want, look_of(env, tty, quiet, json, setting, bird)))
	dbg bad
	bad == [] and windows == Off
}

# R-DA12: the locale is the first set of `LC_ALL`, `LC_CTYPE`, `LANG`. The ASCII form when it does not name UTF-8, or names a CJK language (`ja`, `ko`, `zh`).
# R-DA12, R-EV9: `NO_COLOR` (any value) takes away the color, not the drawing.
expect {
	look = |pairs| look_of(pairs, Bool.True, Bool.False, Bool.False, Auto, Bool.False)
	u = Line({ ascii: Bool.False, color: Bool.True })
	a = Line({ ascii: Bool.True, color: Bool.True })
	rows = [
		("R-DA12: LANG=C.UTF-8", [("LANG", "C.UTF-8")], u),
		("R-DA12: LANG=en_US.UTF-8", [("LANG", "en_US.UTF-8")], u),
		# R-DA11 (Design Q699): `UTF-8`, `utf8` and other case forms with or without the dash count as UTF-8. An empty variable counts as not set.
		("R-DA11: LANG=en_US.utf8", [("LANG", "en_US.utf8")], u),
		("R-DA11: LANG=en_US.UTF8", [("LANG", "en_US.UTF8")], u),
		("R-DA11: LANG=en_US.Utf-8", [("LANG", "en_US.Utf-8")], u),
		("R-DA11: an empty LC_ALL is not set", [("LC_ALL", ""), ("LANG", "en_US.UTF-8")], u),
		("R-DA11: empty LC_ALL and LC_CTYPE, LANG=C", [("LC_ALL", ""), ("LC_CTYPE", ""), ("LANG", "C")], a),
		("R-DA11: all empty: ASCII", [("LC_ALL", ""), ("LC_CTYPE", ""), ("LANG", "")], a),
		("R-DA12: no locale variable: ASCII", [], a),
		("R-DA12: LANG=C: ASCII", [("LANG", "C")], a),
		("R-DA12: LANG=POSIX: ASCII", [("LANG", "POSIX")], a),
		("R-DA12: LANG=en_US.ISO-8859-1: ASCII", [("LANG", "en_US.ISO-8859-1")], a),
		("R-DA12: LC_ALL comes first", [("LC_ALL", "C"), ("LC_CTYPE", "en_US.UTF-8"), ("LANG", "en_US.UTF-8")], a),
		("R-DA12: LC_ALL UTF-8 over LC_CTYPE C", [("LC_ALL", "en_US.UTF-8"), ("LC_CTYPE", "C")], u),
		("R-DA12: LC_CTYPE before LANG", [("LC_CTYPE", "en_US.UTF-8"), ("LANG", "C")], u),
		("R-DA12: LC_CTYPE C before LANG UTF-8", [("LC_CTYPE", "C"), ("LANG", "en_US.UTF-8")], a),
		("R-DA12: CJK ja: ASCII", [("LANG", "ja_JP.UTF-8")], a),
		("R-DA12: CJK ko: ASCII", [("LANG", "ko_KR.UTF-8")], a),
		("R-DA12: CJK zh_CN: ASCII", [("LANG", "zh_CN.UTF-8")], a),
		("R-DA12: CJK zh_TW: ASCII", [("LANG", "zh_TW.UTF-8")], a),
		("R-DA12: CJK in LC_ALL", [("LC_ALL", "ja_JP.UTF-8"), ("LANG", "en_US.UTF-8")], a),
		("R-DA12: jv (Javanese) is not ja", [("LANG", "jv_ID.UTF-8")], u),
		("R-DA12: de_DE.UTF-8", [("LANG", "de_DE.UTF-8")], u),
		("R-DA12, R-EV9: NO_COLOR=1: no color, still drawn", [("LANG", "C.UTF-8"), ("NO_COLOR", "1")], Line({ ascii: Bool.False, color: Bool.False })),
		("R-EV9: NO_COLOR with an empty value", [("LANG", "C.UTF-8"), ("NO_COLOR", "")], Line({ ascii: Bool.False, color: Bool.False })),
		("R-DA12: NO_COLOR and ASCII", [("LANG", "C"), ("NO_COLOR", "1")], Line({ ascii: Bool.True, color: Bool.False })),
	]
	bad = rows.keep_if(|(_, env, want)| look(env) != want).map(|(label, env, want)| (label, want, look(env)))
	dbg bad
	bad == []
}

# R-DA11: "A wait that ends in under 1 s draws no frame": the first frame comes at 1000 ms (the final line is printed all the same, Design Q699).
expect {
	rows = [(0, Bool.False), (100, Bool.False), (999, Bool.False), (1000, Bool.True), (1100, Bool.True), (6200, Bool.True), (600_000, Bool.True)]
	bad = rows.keep_if(|(ms, want)| Progress.due(ms) != want).map(|(ms, want)| (ms, want, Progress.due(ms)))
	dbg bad
	bad == []
}

# R-DA16: the 1-row line with the total known. The design examples, at the widths where they are exact, and the wings of each frame.
expect {
	text = "  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s"
	rows = [
		# Width 80: the text has 40 columns, the lane 40: p = round(0.4432 * 35) = 16, the bird 5, the rest 19.
		("R-DA16: UTF-8, width 80, frame 0 (wings up)", example, 80, utf8, 0, "${trail(16)}${up}${track(19)}${text}"),
		("R-DA16: frame 1 is the same pose (2 frames a pose)", example, 80, utf8, 1, "${trail(16)}${up}${track(19)}${text}"),
		("R-DA16: frame 2: wings level", example, 80, utf8, 2, "${trail(16)}${mid}${track(19)}${text}"),
		("R-DA16: frame 4: wings down", example, 80, utf8, 4, "${trail(16)}${down}${track(19)}${text}"),
		("R-DA16: frame 16: the glide (level)", example, 80, utf8, 16, "${trail(16)}${mid}${track(19)}${text}"),
		("R-DA16: frame 20: the loop starts again (up)", example, 80, utf8, 20, "${trail(16)}${up}${track(19)}${text}"),
		# Width 120: the lane 80: p = round(0.4432 * 75) = 33, the rest 42.
		("R-DA16: UTF-8, width 120", example, 120, utf8, 0, "${trail(33)}${up}${track(42)}${text}"),
		# The ASCII example of R-DA16, exact at width 60: the bar has 20 columns, round(0.4432 * 20) = 9 times `=`, then `>`.
		# The ASCII example of R-DA16 (Design Q699: the same order as the UTF-8 form), exact at width 62: the bar `[...]` takes the lane (22 columns), so 20 inside: round(0.4432 * 20) = 9 times `=`, then `>`.
		("R-DA16: the ASCII form, width 62 (the design example)", example, 62, ascii, 0, "[=========>          ]  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s"),
		("R-DA16: ASCII has no wings: each frame is the same", example, 62, ascii, 5, "[=========>          ]  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s"),
		# Width 40 (TW24): with the rate the lane would have 0 columns, so the rate goes: the lane 10, p = round(0.4432 * 5) = 2.
		("R-DA12: UTF-8, width 40: no rate", example, 40, utf8, 0, "${trail(2)}${up}${track(3)}  roc 0.1.0  42.1/95.0 MB  44%"),
		# Width 39 (under 40, still the 1-row line, R-DA12): the name goes too; the lane 20, p = round(0.4432 * 15) = 7.
		("R-DA12: UTF-8, width 39: no rate, no name", example, 39, utf8, 0, "${trail(7)}${up}${track(8)}  42.1/95.0 MB  44%"),
		# ASCII, width 40: the rate goes, the lane is 10, 8 inside the brackets: round(0.4432 * 8) = 4.
		("R-DA12: ASCII, width 40: no rate", example, 40, ascii, 0, "[====>   ]  roc 0.1.0  42.1/95.0 MB  44%"),
	]
	bad = rows.keep_if(|(_, wait, width, look, frame, want)| line(wait, width, look, frame) != want).map(|(label, wait, width, look, frame, want)| (label, want, line(wait, width, look, frame)))
	dbg bad
	bad == []
}

# R-DA16, R-DA6: the start and the end of a download, and the units of the sizes and of the rate (TW24: the unit of the total for both sizes).
expect {
	rows = [
		# 0 bytes after 1 s: the bird at the left, no trail. The text `  roc 0.1.0  0.0/95.0 MB  0%  0 B/s` has 35 columns, the lane 45.
		("R-DA16: 0 %", Download({ name: "roc 0.1.0", done: 0, total: Ok(95_000_000), ms: 1000 }), 80, utf8, 0, "${up}${track(40)}  roc 0.1.0  0.0/95.0 MB  0%  0 B/s"),
		# All of it after 6.2 s: 100 %, 95000000 * 1000 // 6200 = 15322580 bytes a second. The text has 42 columns, the lane 38: all trail, the bird at the right end.
		("R-DA16: 100 %", Download({ name: "roc 0.1.0", done: 95_000_000, total: Ok(95_000_000), ms: 6200 }), 80, utf8, 0, "${trail(33)}${up}  roc 0.1.0  95.0/95.0 MB  100%  15.3 MB/s"),
		# 99.99 % is 99 % (rounded down): 100 only at the end.
		# 20 columns inside: round(0.9999 * 20) = 20 is more than 19, so 19 times `=` and the `>`. 94990000 * 1000 // 10000 = 9499000 bytes a second.
		("R-DA16: 99 % stays 99", Download({ name: "roc 0.1.0", done: 94_990_000, total: Ok(95_000_000), ms: 10_000 }), 62, ascii, 0, "[===================>]  roc 0.1.0  95.0/95.0 MB  99%  9.5 MB/s"),
		# GB: 0.4 of 1.2 GB, 400000000 * 1000 // 20000 = 20000000 bytes a second. 20 columns inside the brackets: round(0.3333 * 20) = 7.
		("R-DA16: GB", Download({ name: "zig 0.17.0", done: 400_000_000, total: Ok(1_200_000_000), ms: 20_000 }), 62, ascii, 0, "[=======>            ]  zig 0.17.0  0.4/1.2 GB  33%  20.0 MB/s"),
		# KB: a small package archive. 250000 * 1000 // 2000 = 125000 bytes a second. 25 columns inside: round(0.5 * 25) = 13 (a half rounds up).
		("R-DA16: KB", Download({ name: "json 1.2.0", done: 250_000, total: Ok(500_000), ms: 2000 }), 72, ascii, 0, "[=============>           ]  json 1.2.0  250.0/500.0 KB  50%  125.0 KB/s"),
		# B: whole bytes. 19 columns inside: round(0.5689 * 19) = 11.
		("R-DA16: B", Download({ name: "tiny", done: 512, total: Ok(900), ms: 1000 }), 52, ascii, 0, "[===========>       ]  tiny  512/900 B  56%  512 B/s"),
	]
	bad = rows.keep_if(|(_, wait, width, look, frame, want)| line(wait, width, look, frame) != want).map(|(label, wait, width, look, frame, want)| (label, want, line(wait, width, look, frame)))
	dbg bad
	bad == []
}

# R-DA13, R-DA16: no known total: the bird flies across and wraps, and the row shows the bytes only. A check or a build: the label and the time since it started.
expect {
	unknown = Download({ name: "roc 0.1.0", done: 27_200_000, total: Err(Unknown), ms: 3000 })
	check = Check({ label: "main.roc on roc 0.1.0", ms: 3100 })
	build = Build({ label: "app on roc 0.1.0", ms: 12_400 })
	rows = [
		# Width 80: the text `  roc 0.1.0  27.2 MB` has 20 columns, the lane 60. Frame 10: x = (40 // 5) % 70 - 5 = 3: the tail `──━━` is cut to `─━━` (columns 0 to 2), the bird at 3 (frame 10: level).
		("R-DA13: total not known, frame 10", unknown, 80, utf8, 10, "─━━${mid}${spaces(52)}  roc 0.1.0  27.2 MB"),
		# Frame 88: x = (352 // 5) % 70 - 5 = -5: the bird and the tail are out of view at the left.
		("R-DA13: total not known, frame 88 (wrapped, out of view)", unknown, 80, utf8, 88, "${spaces(60)}  roc 0.1.0  27.2 MB"),
		# Frame 95: x = (380 // 5) % 70 - 5 = 1: one column of the tail (`━`), the bird at 1 (frame 95: pose 7, level).
		("R-DA13: total not known, frame 95 (back at the left)", unknown, 80, utf8, 95, "━${mid}${spaces(54)}  roc 0.1.0  27.2 MB"),
		# Frame 70: x = 56 % 70 - 5 = 51: the whole tail at 46 to 50, the bird at 51 to 55 (frame 70: pose 5, level), 4 spaces to the end of the lane.
		("R-DA13: total not known, frame 70 (whole tail)", unknown, 80, utf8, 70, "${spaces(46)}╌──━━${mid}${spaces(4)}  roc 0.1.0  27.2 MB"),
		# A check: the text `  checking main.roc on roc 0.1.0  3.1 s` has 39 columns, the lane 41.
		("R-DA13: a check", check, 80, utf8, 10, "─━━${mid}${spaces(33)}  checking main.roc on roc 0.1.0  3.1 s"),
		# A build: `  building app on roc 0.1.0  12.4 s` has 35 columns, the lane 45.
		("R-DA13: a build", build, 80, utf8, 10, "─━━${mid}${spaces(37)}  building app on roc 0.1.0  12.4 s"),
		# ASCII, total not known: the lane 40, 38 inside. Frame 10: `==>` at x = 8 % 41 - 3 = 5.
		("R-DA16: ASCII, total not known", unknown, 60, ascii, 10, "[${spaces(5)}==>${spaces(30)}]  roc 0.1.0  27.2 MB"),
		# ASCII check: the lane 41, 39 inside.
		("R-DA16: ASCII, a check", check, 80, ascii, 10, "[${spaces(5)}==>${spaces(31)}]  checking main.roc on roc 0.1.0  3.1 s"),
		# Frame 0 of ASCII: x = -3: out of view.
		("R-DA16: ASCII, total not known, frame 0", unknown, 60, ascii, 0, "[${spaces(38)}]  roc 0.1.0  27.2 MB"),
	]
	bad = rows.keep_if(|(_, wait, width, look, frame, want)| line(wait, width, look, frame) != want).map(|(label, wait, width, look, frame, want)| (label, want, line(wait, width, look, frame)))
	dbg bad
	bad == []
}

# R-DA12: color is the Talon purple (256-color 99), on the trail and the bird (UTF-8) or on the `=...>` (ASCII); `NO_COLOR` (look.color false) takes only the color away: the rows above are the same with the escapes taken out.
expect {
	text = "  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s"
	unknown = Download({ name: "roc 0.1.0", done: 27_200_000, total: Err(Unknown), ms: 3000 })
	rows = [
		("R-DA12: UTF-8 with color", example, 80, utf8_color, 0, "${purple}${trail(16)}${up}${reset}${track(19)}${text}"),
		("R-DA12: ASCII with color", example, 62, ascii_color, 0, "[${purple}=========>${reset}${spaces(10)}]  roc 0.1.0  42.1/95.0 MB  44%  8.3 MB/s"),
		("R-DA12: total not known, with color: the tail and the bird", unknown, 80, utf8_color, 70, "${spaces(46)}${purple}╌──━━${mid}${reset}${spaces(4)}  roc 0.1.0  27.2 MB"),
	]
	bad = rows.keep_if(|(_, wait, width, look, frame, want)| line(wait, width, look, frame) != want).map(|(label, wait, width, look, frame, want)| (label, want, line(wait, width, look, frame)))
	dbg bad
	bad == []
}

# R-DA13: "the width of each frame is exact at the widths 40 to 200", for each kind of wait, each form, with and without color, over many frames.
# The ASCII form has ASCII characters only (R-DA12: no character of ambiguous width).
expect {
	waits = [
		example,
		Download({ name: "roc 0.1.0", done: 0, total: Ok(95_016_159), ms: 1000 }),
		Download({ name: "roc 0.1.0", done: 95_016_159, total: Ok(95_016_159), ms: 6200 }),
		Download({ name: "roc nightly-2026-10-13-91fa0c2", done: 9_999_999, total: Ok(73_500_000), ms: 1234 }),
		Download({ name: "roc 0.1.0", done: 27_200_000, total: Err(Unknown), ms: 3000 }),
		Download({ name: "zig 0.17.0", done: 999_999_999, total: Ok(1_000_000_000), ms: 99_999 }),
		Check({ label: "main.roc on roc 0.1.0", ms: 3100 }),
		Build({ label: "examples/very-long-app-name/main.roc on roc nightly-2026-10-13-91fa0c2", ms: 612_400 }),
	]
	widths = [40, 41, 47, 48, 59, 60, 79, 80, 81, 99, 120, 133, 160, 199, 200]
	frames = [0, 1, 3, 7, 10, 19, 44, 70, 88, 95, 123, 999]
	looks = [utf8, ascii, utf8_color, ascii_color]
	bad = waits.join_map(
		|wait| widths.join_map(
			|width| looks.join_map(
				|look| frames.keep_if(
					|frame| {
						row = line(wait, width, look, frame)
						wide = columns(row) != width
						not_ascii = look.ascii and row.replace_each(purple, "").replace_each(reset, "").to_utf8().any(|b| b >= 128)
						wide or not_ascii
					},
				).map(|frame| (width, look, frame, line(wait, width, look, frame))),
			),
		),
	)
	dbg bad
	bad == []
}

# R-DA14: the end line, which takes the place of the display (the design examples). ASCII: `ok` for `✓`. Color: only the mark.
expect {
	dl = Download({ name: "roc 0.1.0", done: 95_016_159, total: Ok(95_016_159), ms: 6200 })
	check = Check({ label: "main.roc on roc 0.1.0", ms: 3100 })
	build = Build({ label: "app on roc 0.1.0", ms: 12_400 })
	rows = [
		("R-DA14: a download (design example)", dl, utf8, "✓ roc 0.1.0  95.0 MB  6.2 s"),
		("R-DA14: a check (design example)", check, utf8, "✓ checked main.roc on roc 0.1.0  3.1 s"),
		("R-DA14: a build (design example)", build, utf8, "✓ built app on roc 0.1.0  12.4 s"),
		("R-DA14: ASCII: ok", dl, ascii, "ok roc 0.1.0  95.0 MB  6.2 s"),
		("R-DA14: ASCII check", check, ascii, "ok checked main.roc on roc 0.1.0  3.1 s"),
		("R-DA14: ASCII build", build, ascii, "ok built app on roc 0.1.0  12.4 s"),
		("R-DA14, R-DA12: color on the mark only", dl, utf8_color, "${purple}✓${reset} roc 0.1.0  95.0 MB  6.2 s"),
		("R-DA14, R-DA12: ASCII color", check, ascii_color, "${purple}ok${reset} checked main.roc on roc 0.1.0  3.1 s"),
		# The size is the bytes done (also with no known total); the time is rounded down to tenths.
		("R-DA14: total not known", Download({ name: "roc 0.1.0", done: 27_200_000, total: Err(Unknown), ms: 3000 }), utf8, "✓ roc 0.1.0  27.2 MB  3.0 s"),
		("R-DA14: 6249 ms is 6.2 s", Download({ name: "roc 0.1.0", done: 95_016_159, total: Ok(95_016_159), ms: 6249 }), utf8, "✓ roc 0.1.0  95.0 MB  6.2 s"),
		("R-DA14: under 1 s", Check({ label: "main.roc on roc 0.1.0", ms: 999 }), utf8, "✓ checked main.roc on roc 0.1.0  0.9 s"),
		("R-DA14: a minute", Build({ label: "app on roc 0.1.0", ms: 60_000 }), utf8, "✓ built app on roc 0.1.0  60.0 s"),
		("R-DA14: a nightly, GB", Download({ name: "roc nightly-2026-10-13-91fa0c2", done: 1_234_567_890, total: Ok(1_234_567_890), ms: 61_234 }), utf8, "✓ roc nightly-2026-10-13-91fa0c2  1.2 GB  61.2 s"),
	]
	bad = rows.keep_if(|(_, wait, look, want)| Progress.end_line({ wait, look }) != want).map(|(label, wait, look, want)| (label, want, Progress.end_line({ wait, look })))
	dbg bad
	bad == []
}

# R-DA13, R-DA5: several downloads at the same time have one display for the total, which names the current item.
# TW24 proposal: the current item is the first item, in the order of the list, that is not complete (all complete: the last item). The total is known only when each total is known.
expect {
	rows = [
		("R-DA13: two items, the first runs", [{ name: "roc 0.1.0", done: 10, total: Ok(100) }, { name: "zig 0.17.0", done: 0, total: Ok(50) }], { name: "roc 0.1.0", done: 10, total: Ok(150) }),
		("R-DA13: the first is complete: the second is current", [{ name: "roc 0.1.0", done: 100, total: Ok(100) }, { name: "zig 0.17.0", done: 20, total: Ok(50) }], { name: "zig 0.17.0", done: 120, total: Ok(150) }),
		("R-DA13: all complete: the last", [{ name: "roc 0.1.0", done: 100, total: Ok(100) }, { name: "zig 0.17.0", done: 50, total: Ok(50) }], { name: "zig 0.17.0", done: 150, total: Ok(150) }),
		("R-DA13: one total not known: no total", [{ name: "a 1.0.0", done: 10, total: Err(Unknown) }, { name: "b 2.0.0", done: 5, total: Ok(50) }], { name: "a 1.0.0", done: 15, total: Err(Unknown) }),
		("R-DA13: one item", [{ name: "roc 0.1.0", done: 7, total: Ok(9) }], { name: "roc 0.1.0", done: 7, total: Ok(9) }),
	]
	bad = rows.keep_if(|(_, items, want)| Progress.sum(items) != want).map(|(label, items, want)| (label, want, Progress.sum(items)))
	dbg bad
	bad == []
}

# R-DA14 (Design Q699): a probe round is one display, with the count in its label. `subject` is the file of an app check (`main.roc`), the package of a unit check (`acme/json 2.1.0`) or the app of a build;
# `compiler` is the compiler id. TW24 proposal: one subject on one compiler: `<subject> on roc <id>` (the design examples); one subject on k compilers: `<subject> on <k> compilers`;
# n probes of more than one subject: `<n> items on roc <id>`, or `<n> items on <k> compilers`. The kind is `Build` when each probe is a build, else `Check`.
expect {
	p = |subject, compiler, build| { subject, compiler, build }
	rows = [
		("R-DA14: one check (the design example)", [p("main.roc", "0.1.0", Bool.False)], { kind: Check, label: "main.roc on roc 0.1.0" }),
		("R-DA14: one build (the design example)", [p("app", "0.1.0", Bool.True)], { kind: Build, label: "app on roc 0.1.0" }),
		("R-DA14: one package on 2 compilers (a range probe)", [p("acme/json 2.1.0", "0.1.1", Bool.False), p("acme/json 2.1.0", "0.1.0", Bool.False)], { kind: Check, label: "acme/json 2.1.0 on 2 compilers" }),
		("R-DA14: 3 packages on one nightly", [p("acme/a 1.0.0", "nightly-2026-10-14-38a3029", Bool.False), p("acme/b 1.0.0", "nightly-2026-10-14-38a3029", Bool.False), p("acme/c 2.0.0", "nightly-2026-10-14-38a3029", Bool.False)], { kind: Check, label: "3 items on roc nightly-2026-10-14-38a3029" }),
		("R-DA14: 2 packages on 2 compilers: 4 probes", [p("a 1.0.0", "0.1.0", Bool.False), p("b 1.0.0", "0.1.0", Bool.False), p("a 1.0.0", "0.1.1", Bool.False), p("b 1.0.0", "0.1.1", Bool.False)], { kind: Check, label: "4 items on 2 compilers" }),
		("R-DA14: 2 builds", [p("app", "0.1.0", Bool.True), p("tool", "0.1.0", Bool.True)], { kind: Build, label: "2 items on roc 0.1.0" }),
		("R-DA14: a check and a build: Check", [p("main.roc", "0.1.0", Bool.False), p("app", "0.1.0", Bool.True)], { kind: Check, label: "2 items on roc 0.1.0" }),
	]
	bad = rows.keep_if(|(_, probes, want)| Progress.round(probes) != want).map(|(label, probes, want)| (label, want, Progress.round(probes)))
	dbg bad
	bad == []
}

# R-DA14 (Design Q700): a check or a build that finds errors is a wait that ended: it prints its final line (`✓ checked <label>  <s> s`). Only an error that stops the command is a failed wait:
# for a probe round, a probe that does not start. A hang (`TimedOut`) and a crash (`Signaled`) are results of the probe (R-P3), not a stop: the round ended.
expect {
	rows = [
		("R-DA14: all pass", [Exited(0), Exited(0)], Bool.False),
		("R-DA14, Q700: a check that finds errors ended", [Exited(0), Exited(1)], Bool.False),
		("R-DA14, Q700: all find errors", [Exited(1), Exited(2)], Bool.False),
		("R-DA14, R-P3: a hang is a result", [TimedOut, Exited(0)], Bool.False),
		("R-DA14, R-P3: a crash is a result", [Signaled(11)], Bool.False),
		("R-DA14, Q700: a probe that does not start: a failed wait", [Exited(0), NotStarted("NotFound")], Bool.True),
		("R-DA14, Q700: one probe, does not start", [NotStarted("no such file")], Bool.True),
		("R-DA14: no probe", [], Bool.False),
	]
	bad = rows.keep_if(|(_, ends, want)| Progress.round_failed(ends) != want).map(|(label, ends, want)| (label, want, Progress.round_failed(ends)))
	dbg bad
	bad == []
}
