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

## Slice 294 (Design Q692 D8, Q697, Q699, Q700; CLI R-DA6, R-DA11 to R-DA16): the command code of the progress engine. Direct style over `Fx`: `Progress` decides what to draw, this module
## makes the calls. The width comes with the terminal test (`tty!`, Design R-HF13), in the look. A wait that draws draws a frame for each tick of the poll loop from 1 s (`Progress.due`), then the final line or the erase.
##
## | Function | Does | Rule |
## | --- | --- | --- |
## | `look!` | `Progress.look` with the facts of the command. `fx.windows!()` (no line in `calls.log`), and `fx.tty!()` only when the other facts allow drawing. | R-DA11, R-DA12, R-HF1 |
## | `downloads!` | One `spawn_all!`. `Off`: no watch, no other call. A line: `spawn_all!` with the watch of the temp files: one display for all the items (`Progress.sum`). | R-DA6, R-DA13, R-DA5 |
## | `ended!` | The final line of a wait that ended: one `draw!` with the row and an empty row (it ends with a line end). `Off`: no call. | R-DA14 |
## | `erase!` | A failed wait: one `draw!` with one empty row. `Off`: no call. | R-DA14 |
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
	look! : Fx, WaitFlow.Facts => [Off, Line({ ascii : Bool, color : Bool, width : U64 })]
	look! = |fx, given| {
		first = Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: given.setting, bird: given.bird, windows: fx.windows!() })
		match first {
			Off => Off
			Line(style) => {
				tty = fx.tty!()
				if (tty.stderr) Line({ ascii: style.ascii, color: style.color, width: tty.width }) else Off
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
	look_read! : Fx, WaitFlow.Flags, Roots => [Off, Line({ ascii : Bool, color : Bool, width : U64 })]
	look_read! = |fx, given, roots| {
		wanted = { quiet: given.quiet, json: given.json, bird: given.bird, setting: Auto, env: given.env }
		if !WaitFlow.may_draw!(fx, wanted) {
			return Off
		}
		tty = fx.tty!()
		if !tty.stderr {
			return Off
		}
		match Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: WaitFlow.setting!(fx, roots), bird: given.bird, windows: Bool.False }) {
			Off => Off
			Line(style) => Line({ ascii: style.ascii, color: style.color, width: tty.width })
		}
	}

	## Slice 294 (R-DA11, R-HF1): a look that is not known yet. `Ask`: the facts of the command; the terminal is asked only at a real wait (`resolve!`) or at a consent that says yes with no question (`drawn!`).
	## `Off` and `Line` are known.
	Lazy : [Off, Line({ ascii : Bool, color : Bool, width : U64 }), Ask(WaitFlow.Facts)]

	## The known look (`Ask`: `Off`).
	known : WaitFlow.Lazy -> [Off, Line({ ascii : Bool, color : Bool, width : U64 })]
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
	looked! : Fx, WaitFlow.Facts => { look : [Off, Line({ ascii : Bool, color : Bool, width : U64 })], fx : Fx }
	looked! = |fx, given| {
		first = Progress.look({ stderr_tty: Bool.True, quiet: given.quiet, json: given.json, env: Dict.from_list(given.env), setting: given.setting, bird: given.bird, windows: fx.windows!() })
		match first {
			Off => { look: Off, fx }
			Line(style) => {
				tty = fx.tty!()
				{ look: if (tty.stderr) Line({ ascii: style.ascii, color: style.color, width: tty.width }) else Off, fx: { ..fx, tty!: || tty } }
			}
		}
	}

	## R-DA6, R-DA13: the download jobs, one item for each job (in the order of the jobs). `path` is the temp file of the job, `total` its known size.
	downloads! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64 })], { jobs : List({ argv : List(Str), cwd : Try(Str, [Inherit]) }), limit : U64, items : List({ name : Str, total : Try(U64, [Unknown]), path : Str }) } => List({ ended : [Exited(I32), Signaled(I32), NotStarted(Str)], stdout : Str, stderr_last : Str, ms : U64 })
	downloads! = |fx, look, batch| match look {
		Off => fx.spawn_all!({ jobs: batch.jobs, limit: batch.limit, watch: Err(None) })
		Line(style) => {
			width = style.width
			shape = { ascii: style.ascii, color: style.color }
			tick! = |t| {
				if Progress.due(t.ms) {
					items = batch.items.map_with_index(|item, i| { name: item.name, done: t.sizes.get(i) ?? 0, total: item.total })
					one = Progress.sum(items)
					row = Progress.line({ wait: Download({ name: one.name, done: one.done, total: one.total, ms: t.ms }), width, look: shape, frame: t.ms // 100 })
					fx.draw!({ up: 0, rows: [row] })
				}
			}
			fx.spawn_all!({ jobs: batch.jobs, limit: batch.limit, watch: Ok({ sizes: batch.items.map(|item| item.path), tick! }) })
		}
	}

	## R-DA14: the final line of a wait that ended. It takes the place of the 1-row line.
	ended! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64 })], [Download({ name : Str, done : U64, total : Try(U64, [Unknown]), ms : U64 }), Check({ label : Str, ms : U64 }), Build({ label : Str, ms : U64 })] => {}
	ended! = |fx, look, wait| match look {
		Off => {}
		Line(style) => fx.draw!({ up: 0, rows: [Progress.end_line({ wait, look: { ascii: style.ascii, color: style.color } }), ""] })
	}

	## R-DA14: a failed wait erases its row, and its error follows as before.
	erase! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64 })] => {}
	erase! = |fx, look| match look {
		Off => {}
		Line(_) => fx.draw!({ up: 0, rows: [""] })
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
	probes! : Fx, [Off, Line({ ascii : Bool, color : Bool, width : U64 })], { pool : U64, specs : List(Probe.Spec), round : List({ subject : Str, compiler : Str, build : Bool }) } => List(Probe.Output)
	probes! = |fx, look, batch| match look {
		Line(style) if !batch.specs.is_empty() => {
			width = style.width
			shape = { ascii: style.ascii, color: style.color }
			shown = Progress.round(batch.round)
			wait_at = |ms| match shown.kind {
				Check => Check({ label: shown.label, ms })
				Build => Build({ label: shown.label, ms })
			}
			tick! = |t| match t.ended {
				Err(Running) => {
					if Progress.due(t.ms) {
						fx.draw!({ up: 0, rows: [Progress.line({ wait: wait_at(t.ms), width, look: shape, frame: t.ms // 100 })] })
					}
				}
				Ok(outputs) => {
					if Progress.round_failed(outputs.map(|o| o.ended)) {
						fx.draw!({ up: 0, rows: [""] })
					} else {
						fx.draw!({ up: 0, rows: [Progress.end_line({ wait: wait_at(t.ms), look: shape }), ""] })
					}
				}
			}
			fx.probes!({ pool: batch.pool, specs: batch.specs, watch: Ok({ tick!: tick! }) })
		}
		_ => fx.probes!({ pool: batch.pool, specs: batch.specs, watch: Err(None) })
	}
}

lift : [Off, Line({ ascii : Bool, color : Bool, width : U64 })] -> WaitFlow.Lazy
lift = |look| match look {
	Off => Off
	Line(style) => Line(style)
}
