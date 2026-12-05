import Answer
import Args
import ConfigToml
import Fx
import Item
import Mode
import Probe
import Progress
import Prompt
import Roots
import Strip

## Slice 294 (Design Q692 D8, Q697, Q699, Q700; CLI R-DA6, R-DA11 to R-DA16): the command code of the progress engine. Direct style over `Fx`: `Progress` decides what to draw, this module
## makes the calls. The width comes with the terminal test (`tty!`, Design R-HF13), in the look. A wait that draws draws a frame for each tick of the poll loop from 1 s (`Progress.due`), then the final line or the erase.
## Slice 295 (Design Q701, Q702; CLI R-DA10, R-DA17 to R-DA20): a command typed with a bird word gets the 4-row strips (`Strip.style`, the look has `strips`): the download strip for downloads, the compile
## strip for probe rounds. The watch of `spawn_all!` and `probes!` carries the strip from tick to tick. The first frame is drawn at the cursor (`up` 0), each next one 3 rows up.
##
## | Function | Does | Rule |
## | --- | --- | --- |
## | `look!` | `Progress.look` with the facts of the command. `fx.windows!()` (no line in `calls.log`), and `fx.tty!()` only when the other facts allow drawing. | R-DA11, R-DA12, R-HF1 |
## | `downloads!` | One `spawn_all!`. `Off`: no watch, no other call. A line: `spawn_all!` with the watch of the temp files: one display for all the items (`Progress.sum`). | R-DA6, R-DA13, R-DA5 |
## | `ended!` | The final line of a wait that ended: one `draw!` with the row and an empty row (it ends with a line end). A strip on the screen: `draw!` `up` 3 with the row and 3 empty rows, then `up` 2 with one empty row. `Off`: no call. | R-DA14, R-DA20 |
## | `erase!` | A failed wait: one `draw!` with one empty row. A strip on the screen (the time of the wait is 1 s or more): `draw!` `up` 3 with 4 empty rows, then `up` 3 with one empty row. `Off`: no call. | R-DA14 |
## | `probes!` | One `probes!` round. A line: the frames of the round (`Progress.round`), and at the end the final line, or the erase when a probe did not start (`Progress.round_failed`). | R-DA13, R-DA14 |
## | `final_size!` | The bytes of the final line: the total when it is known, else the sizes of the files (`tree_info!`). | R-DA14 |
WaitFlow :: [].{

	## The facts of a command for `look!`: its flags (`wait_of`), the setting `progress` of `config.toml` and the environment.
	Facts : { quiet : Bool, json : Bool, bird : Bool, setting : [Auto, Line, Off], env : List((Str, Str)) }

	## Slice 294 (R-DA10, R-DA11): the flags of a command that draws: `--quiet`, `--json` and the bird word (`Args.bird_typed`, R-SY33).
	wait_of : Args -> { quiet : Bool, json : Bool, bird : Bool }
	wait_of = |args| { quiet: args.quiet, json: args.json, bird: Args.bird_typed(args) }

	## The facts of a flow that may have the flags. No flags: facts that never draw (the setting `Off`, so no `tty!` and no `width!` call).
	facts : Try({ quiet : Bool, json : Bool, bird : Bool }, [MissingField]), [Auto, Line, Off], List((Str, Str)) -> WaitFlow.Facts
	facts = |given, setting, env| match given {
		Ok(f) => { quiet: f.quiet, json: f.json, bird: f.bird, setting, env }
		Err(_) => { quiet: Bool.True, json: Bool.False, bird: Bool.False, setting: Off, env }
	}

	## R-DA11, R-DA12: the look of the waits of a command. The terminal is asked last, and only when the other facts allow drawing (R-HF1: the `fx` of a command that asked it already answers with no new call).
	look! : Fx, WaitFlow.Facts => [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
	look! = |fx, given| {
		first = Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: given.setting, bird: given.bird, windows: fx.windows!() })
		match first {
			Off => Off
			Line(style) => {
				tty = fx.tty!()
				if (tty.stderr) shown(style, given.bird, given.setting, tty) else Off
			}
		}
	}

	## The flags and the environment of a flow that reads the setting only when it may draw (`setting!`). `quiet` true: no drawing.
	Flags : { quiet : Bool, json : Bool, bird : Bool, env : List((Str, Str)) }

	## The `Flags` of a request: its `wait` (no `wait`: no drawing) and the environment.
	flags : Try({ quiet : Bool, json : Bool, bird : Bool }, [MissingField]), List((Str, Str)) -> WaitFlow.Flags
	flags = |wait, env| match wait {
		Ok(w) => { quiet: w.quiet, json: w.json, bird: w.bird, env }
		Err(_) => { quiet: Bool.True, json: Bool.False, bird: Bool.False, env }
	}

	## Slice 294 (R-DA12): the setting `progress` of `config.toml` (one `read_files!`; a file that cannot be read: `auto`). Its warnings are not printed here (the command printed them when it read the file).
	setting! : Fx, Roots => [Auto, Line, Off]
	setting! = |fx, roots| {
		path = Roots.item(roots, Item.Config)
		match fx.read_files!([path]) {
			[Ok(text)] => ConfigToml.read_lenient({ path, text }).config.progress
			_ => Auto
		}
	}

	## The look of a wait of a flow that has the `Flags` only: `may_draw!`, then `tty!`, then the setting (`setting!`, read only with a terminal on stderr). No drawing possible: `Off`, no more call.
	look_read! : Fx, WaitFlow.Flags, Roots => [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
	look_read! = |fx, given, roots| {
		wanted = { quiet: given.quiet, json: given.json, bird: given.bird, setting: Auto, env: given.env }
		if !WaitFlow.may_draw!(fx, wanted) {
			return Off
		}
		tty = fx.tty!()
		if !tty.stderr {
			return Off
		}
		setting = WaitFlow.setting!(fx, roots)
		match Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting, bird: given.bird, windows: Bool.False }) {
			Off => Off
			Line(style) => shown(style, given.bird, setting, tty)
		}
	}

	## Slice 294 (R-DA11, R-HF1): a look that is not known yet. `Ask`: the facts of the command; the terminal is asked only at a real wait (`resolve!`) or at a consent that says yes with no question (`drawn!`).
	## `Off` and `Line` are known.
	Lazy : [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool }), Ask(WaitFlow.Facts)]

	## The known look (`Ask`: `Off`).
	known : WaitFlow.Lazy -> [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
	known = |lazy| match lazy {
		Line(style) => Line(style)
		_ => Off
	}

	## At a real wait: `Ask` becomes known (`looked!`: one `tty!`, and the `Fx` that keeps the answer). A known look: no call.
	resolve! : Fx, WaitFlow.Lazy => { look : WaitFlow.Lazy, fx : Fx }
	resolve! = |fx, lazy| match lazy {
		Ask(given) => {
			seen = WaitFlow.looked!(fx, given)
			{ look: lift(seen.look), fx: seen.fx }
		}
		_ => { look: lazy, fx }
	}

	## R-DA14: the prompt of a download. When the consent gives `Yes` with no question (a flag, `--yes`, a setting) or needs the terminal to know, the look becomes known here, so the final line can take
	## the place of the answer line (`Prompt.drawn`). Else (a refusal, a stop, a question to a person): no call, and the look stays as it is (the download resolves it, `resolve!`).
	drawn! : Fx, WaitFlow.Lazy, Prompt, { mode : Mode, yes : Bool, flag : Try(Answer, [NoFlag]) } => { prompt : Prompt, look : WaitFlow.Lazy, fx : Fx }
	drawn! = |fx, lazy, prompt, decide| {
		seen = match Prompt.decide(prompt, decide) {
			Use(Yes) | NeedTty => WaitFlow.resolve!(fx, lazy)
			_ => { look: lazy, fx }
		}
		{ prompt: Prompt.drawn(prompt, WaitFlow.known(seen.look)), look: seen.look, fx: seen.fx }
	}

	## The facts other than the terminal and the setting allow drawing (no `--quiet`, no `--json`, `TERM` not `dumb`, not Windows). No `tty!` call: a caller reads the setting only when this is true.
	may_draw! : Fx, WaitFlow.Facts => Bool
	may_draw! = |fx, given| Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: Auto, bird: given.bird, windows: fx.windows!() }) != Off

	## `look!` and the `Fx` that goes on: when `look!` asked the terminal, the new `Fx` keeps the answer, so a later wait of the command asks no second time (R-HF1).
	looked! : Fx, WaitFlow.Facts => { look : [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], fx : Fx }
	looked! = |fx, given| {
		first = Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: given.setting, bird: given.bird, windows: fx.windows!() })
		match first {
			Off => { look: Off, fx }
			Line(style) => {
				tty = fx.tty!()
				{ look: if (tty.stderr) shown(style, given.bird, given.setting, tty) else Off, fx: { ..fx, tty!: || tty } }
			}
		}
	}

	## R-DA6, R-DA13: the download jobs, one item for each job (in the order of the jobs). `path` is the temp file of the job, `total` its known size.
	downloads! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], { jobs : List({ argv : List(Str), cwd : Try(Str, [Inherit]) }), limit : U64, items : List({ name : Str, total : Try(U64, [Unknown]), path : Str }) } => List({ ended : [Exited(I32), Signaled(I32), NotStarted(Str)], stdout : Str, stderr_last : Str, ms : U64 })
	downloads! = |fx, look, batch| match look {
		Off => fx.spawn_all!({ jobs: batch.jobs, limit: batch.limit, watch: Err(None) })
		Line(style) => {
			width = style.width
			shape = { ascii: style.ascii, color: style.color }
			wait_at = |t| {
				items = batch.items.map_with_index(|item, i| { name: item.name, done: t.sizes.get(i) ?? 0, total: item.total })
				one = Progress.sum(items)
				Download({ name: one.name, done: one.done, total: one.total, ms: t.ms })
			}
			tick! = |state, t| {
				wait = wait_at(t)
				if style.strips {
					strip!(fx, state, wait, shape.color)
				} else {
					if Progress.due(t.ms) {
						fx.draw!({ up: 0, rows: [Progress.line({ wait, width, look: shape, frame: t.ms // 100 })] })
					}
					state
				}
			}
			fx.spawn_all!({ jobs: batch.jobs, limit: batch.limit, watch: Ok({ sizes: batch.items.map(|item| item.path), start: { strip: Strip.download(width), drawn: Bool.False }, tick! }) })
		}
	}

	## R-DA14: the final line of a wait that ended. It takes the place of the 1-row line. Slice 295 (R-DA14, R-DA20): a strip with a frame on the screen (the wait took 1 s or more, R-DA11)
	## becomes the final line and 3 erased rows, then the cursor goes to the row under the final line.
	ended! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] => {}
	ended! = |fx, look, wait| match look {
		Off => {}
		Line(style) => {
			final = Progress.end_line({ wait, look: { ascii: style.ascii, color: style.color } })
			if style.strips and Progress.due(ms_of(wait)) {
				strip_end!(fx, final)
			} else {
				fx.draw!({ up: 0, rows: [final, ""] })
			}
		}
	}

	## R-DA14: a failed wait erases its row, and its error follows as before. `ms` is the time of the wait. Slice 295: a strip with a frame on the screen erases its 4 rows, and the cursor
	## goes back to the first row.
	erase! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], U64 => {}
	erase! = |fx, look, ms| match look {
		Off => {}
		Line(style) => if (style.strips and Progress.due(ms)) strip_erase!(fx) else fx.draw!({ up: 0, rows: [""] })
	}

	## R-DA14: the bytes of a final line. The total when each is known, else the sizes of the files.
	final_size! : Fx, List({ total : Try(U64, [Unknown]), path : Str }) => U64
	final_size! = |fx, items| {
		summed = items.fold(
			Ok(0),
			|acc, item| match (acc, item.total) {
				(Ok(a), Ok(t)) => Ok(a + t)
				_ => Err(Unknown)
			},
		)
		match summed {
			Ok(bytes) => bytes
			Err(Unknown) => fx.tree_info!(items.map(|item| item.path)).fold(
				0,
				|acc, one| match one {
					Ok(info) => acc + info.size
					Err(_) => acc
				},
			)
		}
	}

	## R-DA13, R-DA14 (Design Q699, Q700): one probe round with one display. `round` names the subject, the compiler and the kind of each probe (`Progress.round`).
	probes! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], { pool : U64, specs : List(Probe.Spec), round : List({ subject : Str, compiler : Str, build : Bool }) } => List(Probe.Output)
	probes! = |fx, look, batch| match look {
		Line(style) if !batch.specs.is_empty() => {
			width = style.width
			shape = { ascii: style.ascii, color: style.color }
			shown_round = Progress.round(batch.round)
			wait_at = |ms| match shown_round.kind {
				Check => Check({ label: shown_round.label, ms })
				Build => Build({ label: shown_round.label, ms })
			}
			tick! = |state, t| match t.ended {
				Err(Running) => {
					if style.strips {
						strip!(fx, state, wait_at(t.ms), shape.color)
					} else {
						if Progress.due(t.ms) {
							fx.draw!({ up: 0, rows: [Progress.line({ wait: wait_at(t.ms), width, look: shape, frame: t.ms // 100 })] })
						}
						state
					}
				}
				Ok(outputs) => {
					on_screen = style.strips and state.drawn
					if Progress.round_failed(outputs.map(|o| o.ended)) {
						if (on_screen) strip_erase!(fx) else fx.draw!({ up: 0, rows: [""] })
					} else {
						final = Progress.end_line({ wait: wait_at(t.ms), look: shape })
						if (on_screen) strip_end!(fx, final) else fx.draw!({ up: 0, rows: [final, ""] })
					}
					state
				}
			}
			fx.probes!({ pool: batch.pool, specs: batch.specs, watch: Ok({ start: { strip: Strip.compile(width), drawn: Bool.False }, tick! }) })
		}
		_ => fx.probes!({ pool: batch.pool, specs: batch.specs, watch: Err(None) })
	}
}

lift : [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })] -> WaitFlow.Lazy
lift = |look| match look {
	Off => Off
	Line(style) => Line(style)
}

# R-DA10, R-DA12, R-DA17: the look of a terminal: the strips (`Strip.style`) or the 1-row line, with the width.
shown : { ascii : Bool, color : Bool }, Bool, [Auto, Line, Off], { stdin : Bool, stderr : Bool, width : U64, height : U64 } -> [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
shown = |style, bird, setting, tty| match Strip.style({ look: Line(style), bird, setting, width: tty.width, height: tty.height }) {
	Strips({ color }) => Line({ ascii: Bool.False, color, width: tty.width, strips: Bool.True })
	Line(line) => Line({ ascii: line.ascii, color: line.color, width: tty.width, strips: Bool.False })
	Off => Off
}

# R-DA13, R-DA17: one tick of a strip: it steps to the time of the wait; from 1 s it draws the 4 rows (the first frame at the cursor, each next one 3 rows up).
strip! : Fx, { strip : Strip, drawn : Bool }, [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })], Bool => { strip : Strip, drawn : Bool }
strip! = |fx, state, wait, color| {
	moved = Strip.tick(state.strip, wait)
	if Progress.due(ms_of(wait)) {
		f = Strip.frame(moved, wait)
		rows = if (color) List.map2(f.rows, f.paint, |row, paint| Strip.paint_row(row, paint)) else f.rows
		fx.draw!({ up: if (state.drawn) 3 else 0, rows })
		{ strip: moved, drawn: Bool.True }
	} else {
		{ strip: moved, drawn: state.drawn }
	}
}

# R-DA14, R-DA20: the strip becomes the final line: the final line and 3 erased rows, then the cursor goes to the row under the final line.
strip_end! : Fx, Str => {}
strip_end! = |fx, final| {
	fx.draw!({ up: 3, rows: [final, "", "", ""] })
	fx.draw!({ up: 2, rows: [""] })
}

# R-DA14: a failed wait erases the 4 rows of its strip; the cursor goes back to the first row, where the error follows.
strip_erase! : Fx => {}
strip_erase! = |fx| {
	fx.draw!({ up: 3, rows: ["", "", "", ""] })
	fx.draw!({ up: 3, rows: [""] })
}

ms_of : [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] -> U64
ms_of = |wait| match wait {
	Download({ ms, .. }) => ms
	Check({ ms, .. }) => ms
	Build({ ms, .. }) => ms
}
