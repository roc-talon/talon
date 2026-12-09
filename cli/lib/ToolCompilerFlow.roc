import records.Closure as Wire
import Answer
import Args
import Channel
import Consent
import Facts
import Fail
import Fx
import Help
import Launch
import Mode
import Prompt
import Registry
import RegistryCache
import RocInstall
import Roots
import ToolCompiler
import ToolInstall
import ToolTry
import Db

## The compiler choice of `tln tool install`, `x`, a project tool build and `tool --git` (slice 047, slice 079: CLI 6.4: R-T11 to R-T16, R-T29, R-T30, R-NI8, R-DL1 to R-DL5). Command code, direct style over `Fx`. `ToolCompiler` decides, `ToolTry` is the try of step 3 of R-T30.
## `ToolFlow.compile!` calls `choose!` (step 9). Slice 079: the selected compiler is tried first. Slice 296 (Design Q696): with a person, the question R-NI8 comes before any check, and the try runs only for option 2; with no person or with a flag, the try runs before step 4 as in slice 079. The calls, in order (the L2 cases `tool/ti3-compiler`, `ti4-nothing`, `tc1-order`, `tc2-nothing` and `ti2-refusals` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Launch.toolchains!` (one `list_dirs!`, also for a header with no pin: the calls of slice 046 stay) and `ToolInstall.compiler`. `NoPin`: `ToolInstall.no_pin` (exit 2, before any try and any prompt: Q-A2). `Use(id)`: the result, no more call (R-T12, R-T30 (1)). | R-T29, R-T11, R-T12, R-T30 |
## | 2 | Slice 296 (Design Q696, Q698): one `Facts.load!` (one `db_query!`) with `ToolCompiler.known_keys` of the `candidates_for` (the build keys and the check keys of the bundle). `known!`: `ToolCompiler.known` (rank 1); with no local pass, a release installed and a registry (`run.origin`): one `compat!` (R-AP4 through `RegistryCache.get!`) and `known` again. Then `ToolTry.known!`: the candidates are built in turn (a passed build: the line `built_line` after it, TW24; a registry pass also records its row; a failed build: its row and the `tried_text` line, then the next). A passed build is the result. | R-T13, R-T17, R-T21, R-T30 (2), R-EF3 |
## | 3 | `ToolCompiler.tryable` (no release with a local fail of the tool, the rows of step 2 too), `decided!` (`Mode.from_env`, `ToolCompiler.decide`; `NeedTty`: one `tty!`). `Ask` (a person): step 5. Else the try: `ToolCompiler.try_order` of `tryable`, the line `trying_line`, `ToolTry.installed!`. `Passed`: the result. `Failed(tried)`: step 4. | R-T30 (3), R-T17 to R-T19, R-T21, Q698 |
## | 4 | The decision of step 3. `Stop(fail)`: `ToolCompiler.after_try` (with `tried` empty: `fail` as it is). `Download`: `RocInstall.fetch_optional!` (it prints `downloading <id> (<size>)`), (slice 080: the install sets the default, R-SO24, so no call after it). `TryInstalled` (`--roc installed`): non-interactive: `ToolCompiler.all_failed` (exit 13); interactive: the prompt of R-T20 (`asked!`). | R-T30 (4), R-T6, R-T16, R-DL1, R-SO15 |
## | 5 | `question!`: `RocInstall.offer!` (once; `Present`: the pin is the result), one `RocInstall.read_config!` when no compiler is selected (`becomes_default`), then `Prompt.ask!` with `ToolCompiler.question` until `question_allowed`. Option 1: `RocInstall.install_offer!`. Option 2: the try of step 3 with `tryable`; a failed try: `ToolCompiler.prompt` (options 1 and 3, the list) with the same offer. Option 3: `declined_of` (`declined_after_build` after a build in the command, else `declined`). | R-NI8, R-T14, R-T15, R-T20, R-SO15, Q696 |
##
## `first` of `Chosen` is false when an attempt of step 3 built the app (its `platform` line is printed, R-SE8). `ToolFlow.package_text!` (the fetch of the bundle and of the platform) passes `none: Download({ scope: Outside, ... })` in place of `Stop` (R-FE4: a tool has no fact before its bundle is unpacked, so the latest in the channel, and it becomes the default).
## The line of the answer of a prompt that a flag answered is printed on stderr (R-NM6): `--roc pinned`, `--yes` and `TALON_AUTO_INSTALL=yes` give the line of `RocInstall.fetch_optional!`, `--roc installed` gives `trying_line`. A person's answer prints no line.
## A command that is not `tool install` (`install --frozen`, `run`) rewrites the text of a consent stop that follows a try (`ToolsPlan.compiler_stop`, `RunTools.stop`: they must match the end of the message, as the code agent decides).
ToolCompilerFlow :: [].{

	## What `choose!` gives. `id` is the compiler of the build. `passed` is `Ok(layout)` when option 2 built the app with `id` already (the output is in `layout.output`, the attempt passed): the caller installs it and builds nothing. `Err(None)`: the caller builds with `id`. `first` is false when an attempt of option 2 built the app before (its `building` and `platform` lines are printed already, R-SE8: the platform line once for each command).
	Chosen : { id : Str, passed : Try(ToolInstall.Layout, [None]), first : Bool }

	## Steps 1 to 5 of the doc table. `build` is the build attempt of the caller (`ToolFlow.attempt!`): it runs `roc build` with the release `req.id`, and gives its class, its errors and its paths. `first` is true for the first attempt of the command.
	choose! : Fx, Args, ToolCompiler.Run, { build : { id : Str, first : Bool } => Try(ToolCompiler.Attempt, Fail) } => Try(Chosen, Fail)
	choose! = |fx, args, run, hooks| {
		# Slice 304 (R-CH6, Design Q709 (5), Q710): a fork tag (or a user id) is the installed build, or a stop. No try, no prompt, no download.
		match ToolCompilerFlow.user_build!(fx, { roots: run.roots, env: run.env, pin: run.pin })? {
			Build(id) => return Ok(own(id))
			Official => {}
		}
		installed = Launch.toolchains!(fx, run.roots)
		pin = match ToolInstall.compiler({ pin: run.pin, installed }) {
			NoPin => return Err(ToolInstall.no_pin({ name: run.name, version: run.version }))
			Use(id) => return Ok(own(id))
			Missing(id) => id
		}
		# Slice 269c2 (Q269c2-1 (b), R-T17): the line of the pin first, then the other line.
		ids = ToolCompiler.candidates_for({ installed, pin: Ok(pin) })
		digest = ToolCompiler.digest({ bundle: run.bundle, hashes: run.hashes })
		facts = Facts.load!(fx, { roots: run.roots, keys: ToolCompiler.known_keys({ pf: run.pf, target: run.target, ids, bundle: run.bundle }) })?
		# Slice 296 (R-T30 step 2, Q698): the local passes, then the registry passes, built in turn.
		known = ToolCompilerFlow.known!(fx, { roots: run.roots, origin: run.origin, now: run.now, ids, pf: run.pf, target: run.target, digest, facts, bundle: run.bundle })
		step2 = ToolTry.known!(fx, run, { known, pin, build: hooks.build })?
		(rows, built) = match step2 {
			Passed(done) => return Ok({ id: done.id, passed: Ok(done.layout), first: Bool.False })
			Failed(failed) => (failed.rows, failed.built)
		}
		# Slice 296 (Q698): step 3 names and tries only the releases with no local fail of the tool, in every mode.
		tryable = ToolCompiler.tryable({ ids, pf: run.pf, digest, facts: facts.concat(rows), bundle: run.bundle })
		ctx = { args, run, pin, list: [], built }
		build! = |req| (hooks.build)({ id: req.id, first: req.first and !built })
		(want, mode) = decided!(fx, ctx)
		match want {
			# Slice 296 (Design Q696, R-NI8, R-T14): a person is asked first; step 3 runs only for option 2.
			Ask => question!(fx, ctx, { tryable, build: build! })
			_ => {
				order = ToolCompiler.try_order({ ids: tryable, selected: run.selected, roc: run.roc })
				list = match tried!(fx, run, { build: build! }, { order, pin })? {
					Passed(chosen) => return Ok(chosen)
					Failed(failed) => failed
				}
				download!(fx, { ..ctx, list }, { want, mode })
			}
		}
	}

	## Slice 304 (R-CH6, R-CH8, R-T5, R-T12, R-DL1, Design Q709 (5), Q710): the build of a user channel for a tool pin. `Official`: the pin is not a fork tag and not a user id (no call: the steps of `choose!` decide).
	## Else one `Launch.toolchains_all!` and `ToolInstall.compiler_for`. Only for a fork tag: one `RocInstall.read_config!` and `RocInstall.project_tables!` (the project search from `cwd`), the project tables first.
	##
	## | `compiler_for` | Result |
	## | --- | --- |
	## | `Use(id)` | `Build(id)`: the build id is the compiler (and goes to `tools.json`, R-T5) |
	## | `Missing(id)` | `ToolInstall.fork_missing(id)` (exit 13), with every flag and at a terminal (Q710 (2)): no other compiler is tried, no prompt, no download |
	## | `NoTable(name)` | `Channel.unknown_name_text(name)` (exit 2, R-CH8) |
	## | `TwoTables(names)` | `Channel.two_tables_text` (exit 2) |
	##
	## `tool install`, `x`, `tool install --git` (through `choose!`), and `tool update` and `tool rebuild` (the plan of each tool) call it.
	user_build! : Fx, { roots : Roots, env : List((Str, Str)), pin : Try(Str, [NoPin]) } => Try([Build(Str), Official], Fail)
	user_build! = |fx, x| match x.pin {
		Ok(text) if Channel.fork_name(text).is_ok() or Channel.user_parts(text).is_ok() => {
			installed = Launch.toolchains_all!(fx, x.roots)
			(config, project) = if Channel.fork_name(text).is_ok() {
				read = RocInstall.read_config!(fx, x.roots)?
				(read.channels, RocInstall.project_tables!(fx, x.env))
			} else {
				([], [])
			}
			match ToolInstall.compiler_for({ pin: x.pin, installed, config, project }) {
				Use(id) => Ok(Build(id))
				Missing(id) => Err(ToolInstall.fork_missing(id))
				NoTable(name) => Err(Fail.new(Usage, Channel.unknown_name_text(name)))
				TwoTables(names) => Err(Fail.new(Usage, Channel.two_tables_text({ tag: text, names })))
				NoPin => Ok(Official)
			}
		}
		_ => Ok(Official)
	}

	## Slice 296 (Design Q696, Q698; R-T30 step 2, R-AP4, R-EF3): the candidates of step 2 (`ToolCompiler.known`). `facts` are the local rows of the evidence query. With no local pass, at least one release in `ids` and a registry (`origin`): one
	## `compat!` (the registry facts of the app hash `bundle`), and `known` again with them. Else no request. `tool update` uses it too (R-NI17 counts with the same test).
	known! : Fx, { roots : Roots, origin : Try(Str, [None]), now : U64, ids : List(Str), pf : Try(Str, [None]), target : Str, digest : Str, facts : List(Db.Fact), bundle : Str } => List({ id : Str, rank : [Local, Registry] })
	known! = |fx, x| {
		local = ToolCompiler.known({ ids: x.ids, pf: x.pf, target: x.target, digest: x.digest, facts: x.facts, bundle: x.bundle, registry: Err(None) })
		if local.any(|k| k.rank == Local) or x.ids.is_empty() {
			local
		} else {
			registry = ToolCompilerFlow.compat!(fx, { roots: x.roots, origin: x.origin, now: x.now, bundle: x.bundle })
			match registry {
				Ok(_) => ToolCompiler.known({ ids: x.ids, pf: x.pf, target: x.target, digest: x.digest, facts: x.facts, bundle: x.bundle, registry })
				Err(None) => local
			}
		}
	}

	## Slice 296 (Registry R-AP4, R-IX2; CLI R-T30 step 2): `GET /v1/artifacts/{bundle}/compat` through the read cache (`RegistryCache.get!` of `Registry.artifact_url` and `/compat`), decoded with `Registry.compat_answer`. `origin` is `Err(None)` (`direct`,
	## `--offline`): no call. A failed request, a status that is not 200, a body that does not decode: `Err(None)`, with no stop and no line (only rank 1 counts).
	compat! : Fx, { roots : Roots, origin : Try(Str, [None]), now : U64, bundle : Str } => Try({ runs : List(Wire.Run), hints : List(Wire.Hint) }, [None])
	compat! = |fx, x| match x.origin {
		Err(None) => Err(None)
		Ok(origin) => {
			path = "${Registry.artifact_url({ origin: "", hash: x.bundle })}/compat"
			match RegistryCache.get!(fx, { roots: x.roots, origin, version: Help.version, path, now: x.now, offline: Bool.False, newest: Bool.False, bookmark: Err(None) }) {
				Ok(Answer(answer)) if answer.status == 200 => Registry.compat_answer(answer.body).map_err(|_| None)
				_ => Err(None)
			}
		}
	}
}

# What the steps need after a failed try: the flags, the facts of the run, the pin, the releases that gave no build. `built`: a build of step 2 ran (its platform line is printed, R-SE8).
Ctx : { args : Args, run : ToolCompiler.Run, pin : Str, list : List(ToolCompiler.Tried), built : Bool }

# The build uses the release `id` as it is (nothing was built yet).
own : Str -> ToolCompilerFlow.Chosen
own = |id| { id, passed: Err(None), first: Bool.True }

# Step 3 (R-T30): the try of the installed releases, with no prompt. An empty order (`--roc pinned`, no release) makes no call.
tried! : Fx, ToolCompiler.Run, { build : { id : Str, first : Bool } => Try(ToolCompiler.Attempt, Fail) }, { order : List(Str), pin : Str } => Try([Passed(ToolCompilerFlow.Chosen), Failed(List(ToolCompiler.Tried))], Fail)
tried! = |fx, run, hooks, step| {
	if (step.order.is_empty()) return Ok(Failed([]))
	fx.err!("${ToolCompiler.trying_line(step.order.len())}\n")
	match ToolTry.installed!(fx, run, { ids: step.order, build: hooks.build })? {
		Passed(done) => {
			fx.err!("${ToolCompiler.built_line({ id: done.id, pin: step.pin })}\n")
			Ok(Passed({ id: done.id, passed: Ok(done.layout), first: Bool.False }))
		}
		Failed(list) => Ok(Failed(list))
	}
}

# Step 4 (R-HF1: `tty!` only when `decide` says `NeedTty`, and only once): the decision and the mode that it knows.
decided! : Fx, Ctx => (ToolCompiler.Want, Mode)
decided! = |fx, ctx| {
	mode = Mode.from_env({ env: Dict.from_list(ctx.run.env), json: ctx.args.json })
	ask = |at| ToolCompiler.decide({ id: ctx.pin, roc: ctx.run.roc, auto: Consent.auto_install(ctx.run.env), yes: ctx.args.yes, mode: at })
	match ask(mode) {
		NeedTty => {
			with_tty = Mode.with_tty(mode, fx.tty!())
			(ask(with_tty), with_tty)
		}
		decided => (decided, mode)
	}
}

# Step 4 after the try (no person to ask first, or a flag): the decision of `decided!`.
download! : Fx, Ctx, { want : ToolCompiler.Want, mode : Mode } => Try(ToolCompilerFlow.Chosen, Fail)
download! = |fx, ctx, decision| {
	known = decision.mode
	match decision.want {
		Stop(fail) => Err(ToolCompiler.after_try({ fail, name: ctx.run.name, version: ctx.run.version, pin: ctx.pin, tried: ctx.list }))
		Download => {
			# Slice 269d2b (B6, Q647, R-CV1, R-LV1): the list of the run (the registry list in a registry run), and the log check of the pin. No step before reads the compiler list.
			_ = RocInstall.fetch_optional!(fx, { id: ctx.pin, env: ctx.run.env, offline: ctx.args.offline, registry: First(Err(Unset)) })?
			Ok(after(ctx))
		}
		TryInstalled => match known {
			NeedsTty => interactive!(fx, ctx, Mode.with_tty(known, fx.tty!()))
			_ => interactive!(fx, ctx, known)
		}
		Ask => asked!(fx, ctx)
		NeedTty => Err(Fail.new(Internal, "the mode of the run is not known"))
	}
}

# Slice 296 (Design Q696, Q698; R-NI8, R-T14, R-T15, R-T20): the question of a person, before any check: the offer of the pin (read once), `ToolCompiler.question` (option 2 names `tryable`), `Prompt.ask!` until `ToolCompiler.question_allowed`.
# Option 1: the download. Option 2: the try of step 3 (`tried!` with `try_order`); a failed try gives the prompt of R-T20 (`ToolCompiler.prompt` with the list, options 1 and 3) with the same offer. Option 3: `declined_of`.
question! : Fx, Ctx, { tryable : List(Str), build : { id : Str, first : Bool } => Try(ToolCompiler.Attempt, Fail) } => Try(ToolCompilerFlow.Chosen, Fail)
question! = |fx, ctx, step| {
	offer = RocInstall.offer!(fx, { id: ctx.pin, env: ctx.run.env, offline: ctx.args.offline, registry: First(Err(Unset)) })?
	match offer {
		Present(_) => Ok(after(ctx))
		Download(found) => {
			becomes_default = ToolCompiler.sets_default({ selected: ctx.run.selected, default_now: default_now!(fx, ctx)? })
			first = ToolCompiler.question({ name: ctx.run.name, version: ctx.run.version, pin: ctx.pin, size: found.size, installed: step.tryable, becomes_default })
			match ask_question!(fx, ctx, { prompt: first, installed: step.tryable })? {
				Option(1) => {
					_ = RocInstall.install_offer!(fx, found)?
					Ok(after(ctx))
				}
				Option(2) => {
					order = ToolCompiler.try_order({ ids: ToolCompiler.candidates_for({ installed: step.tryable, pin: Ok(ctx.pin) }), selected: ctx.run.selected, roc: ctx.run.roc })
					list = match tried!(fx, ctx.run, { build: step.build }, { order, pin: ctx.pin })? {
						Passed(chosen) => return Ok(chosen)
						Failed(failed) => failed
					}
					tried_ctx = { ..ctx, list }
					prompt = ToolCompiler.prompt({ name: ctx.run.name, version: ctx.run.version, pin: ctx.pin, size: found.size, tried: list, becomes_default })
					match ask!(fx, tried_ctx, prompt)? {
						Option(1) => {
							_ = RocInstall.install_offer!(fx, found)?
							Ok(after(tried_ctx))
						}
						_ => Err(declined_of(tried_ctx))
					}
				}
				_ => Err(declined_of(ctx))
			}
		}
	}
}

# Slice 296: ask the question until the answer is one of the options that it shows.
ask_question! : Fx, Ctx, { prompt : Prompt, installed : List(Str) } => Try(Answer, Fail)
ask_question! = |fx, ctx, q| {
	got = Prompt.ask!(fx, q.prompt, { mode: Interactive, yes: ctx.args.yes, quiet: ctx.args.quiet, flag: Err(NoFlag) })?
	if (ToolCompiler.question_allowed({ answer: got.answer, installed: q.installed })) Ok(got.answer) else ask_question!(fx, ctx, q)
}

# Slice 296 (R-NI8 option 3, Design Q698): the cancel. After a build in this command (step 2, or a build of the try): `declined_after_build`. Else `declined`.
declined_of : Ctx -> Fail
declined_of = |ctx| if (ctx.built or ctx.list.any(|t| built(t))) ToolCompiler.declined_after_build(ctx.pin) else ToolCompiler.declined(ctx.pin)

# `--roc installed` after a failed try: a person gets the prompt of R-T20, no person gets the stop with the list.
interactive! : Fx, Ctx, Mode => Try(ToolCompilerFlow.Chosen, Fail)
interactive! = |fx, ctx, mode| match mode {
	Interactive => asked!(fx, ctx)
	_ => Err(ToolCompiler.all_failed({ name: ctx.run.name, version: ctx.run.version, pin: ctx.pin, tried: ctx.list }))
}

# Step 5: the prompt, with the size of the download, the list of the failed releases and the line about the default.
asked! : Fx, Ctx => Try(ToolCompilerFlow.Chosen, Fail)
asked! = |fx, ctx| {
	# Slice 269d2b (B6, Q647): the list of the run and the log check, as `download!`.
	offer = RocInstall.offer!(fx, { id: ctx.pin, env: ctx.run.env, offline: ctx.args.offline, registry: First(Err(Unset)) })?
	match offer {
		Present(_) => Ok(own(ctx.pin))
		Download(found) => {
			becomes_default = ToolCompiler.sets_default({ selected: ctx.run.selected, default_now: default_now!(fx, ctx)? })
			prompt = ToolCompiler.prompt({ name: ctx.run.name, version: ctx.run.version, pin: ctx.pin, size: found.size, tried: ctx.list, becomes_default })
			match ask!(fx, ctx, prompt)? {
				Option(1) => {
					_ = RocInstall.install_offer!(fx, found)?
					Ok(after(ctx))
				}
				_ => Err(declined_of(ctx))
			}
		}
	}
}

# Steps 4 and 5: ask until the answer is one of the options that the prompt shows (D-E4).
ask! : Fx, Ctx, Prompt => Try(Answer, Fail)
ask! = |fx, ctx, prompt| {
	got = Prompt.ask!(fx, prompt, { mode: Interactive, yes: ctx.args.yes, quiet: ctx.args.quiet, flag: Err(NoFlag) })?
	if (ToolCompiler.allowed({ answer: got.answer })) Ok(got.answer) else ask!(fx, ctx, prompt)
}

# The `default-roc` of `config.toml` now (the unpack of the bundle can have set it, R-FE4). One read, and only when no compiler is selected: a selected compiler decides without it.
default_now! : Fx, Ctx => Try(Str, Fail)
default_now! = |fx, ctx| if ctx.run.selected.is_empty() {
	config = RocInstall.read_config!(fx, ctx.run.roots)?
	Ok(config.default_roc ?? "")
} else {
	Ok("")
}

# The pin is the result. The platform line is printed already when a try built the app (R-SE8).
after : Ctx -> ToolCompilerFlow.Chosen
after = |ctx| { id: ctx.pin, passed: Err(None), first: !ctx.built and !ctx.list.any(|t| built(t)) }

# Did the try build the app (a try that failed the check did not start a build)?
built : ToolCompiler.Tried -> Bool
built = |t| match t.stage {
	Build => Bool.True
	Check => Bool.False
}
