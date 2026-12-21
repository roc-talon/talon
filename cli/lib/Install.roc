import AuditResolve
import Channel
import Args
import Bird
import Clock
import Common
import Compiler
import Consent
import Exit
import Fail
import Fx
import Known
import Mode
import Net
import OnPath
import Opts
import Out
import Project
import Report
import InstallFlow
import Resolve
import Roots
import ShareHook
import Text
import toml.Toml
import ToolsStep
import WaitFlow

## The command `tln install` (also `add` and `i`, R-CM2, R-CM19, R-CM20): the wiring of a run, in direct style over `Fx` (TESTING.md 2.2, part C). It owns no decision:
## `Opts` reads the flags, `Resolve.install!` is the flow of slice 005 and 006 with the add of names, `Report` makes the line of R-DT5 and the `data` of `--json`.
## `Run.run!` calls it for the command `install`, after `Run.check_refs` (W1, W3).
##
## `run!` prints, and gives the exit code (`Exit.choose`). The calls, in order (the L2 case `install/in1-flow` fixes them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Opts.read(args)`. A failure is printed with `Out.fail` (no `Fx` call). | R-FL5, R-FL8 to R-FL14 |
## | 2 | `env_all!` (one call). `Roots.from_env`, `Mode.from_env({ env, json: args.json })`, `Net.from_env`, `TALON_NIGHTLY`, `TALON_NOW`. A failure of `Roots.from_env` is exit 18, a bad `TALON_NOW` is exit 2 (slice 001 Q5). | R-EV1, R-EV4, R-EV13, R-EV22 |
## | 3 | `clock!`, then `Clock.now({ talon_now, real })` | R-EV22 |
## | 4 | `Project.find!` with the start `cwd!`, `--file`, and the home dir (`HOME`) | R-PD1 to R-PD8 |
## | 5 | With names (`add`): the project must have a current member. A workspace root with no current member is a usage failure that lists the members (R-WS12, below). No `Fx` call is made after step 4 for this failure. | R-WS12 |
## | 6 | `canonical!` of the member files that the run reads (the standalone file, or each member of a workspace), then `Known.record!` with `now`. A run that found a project records it, also a run that fails later, a `--dry-run` and a `--frozen`. | R-PD9, R-CC2, R-CC6 |
## | 7 | Not `--frozen`: the compiler. `Install.on_path!`: `path_roc!`, then (when a `roc` file is on `PATH`) the cache `path-roc.json`, the launcher test with `sha256_file!`, and `spawn_all!` of `<file> version` (one job, limit 1) only for a binary with no run in its row (`PathRoc.step`). The step runs for each such run, also when a later step fails (the L3 `roc.log` shows it). `--frozen` needs no compiler (slice 005 Q3). | R-SO7, R-PH6, R-PH8 |
## | 8 | `Resolve.install!` with a `Resolve.Request`: the flags in `Opts`, `Mode.from_env`, `--yes`, `--quiet`, `TALON_NIGHTLY` (`0` or `false`, `1` or `true`: `Resolve.Request.nightly`), `Net.from_env` | R-SP18, R-AD1 to R-AD33 |
## | 9 | The output (below) | R-DT5, R-J1 to R-J6, R-FL4, R-LF4 |
##
## The output. All human text of the flow goes through `fx.out!`. The command gives each step a `Fx` with a changed `out!` (the record update `{ ..fx, out!: ... }` works on `Fx`):
##
## | Flags | `out!` of the `Fx` that the steps get | Why |
## | --- | --- | --- |
## | none | `fx.out!` | |
## | `--json` | `fx.err!` | stdout has the one envelope, stderr has the human text (R-J1, R-J2, R-OUT4) |
## | `--quiet` | no output | each stdout line is `Info` (R-FL4). Errors and answer lines go through `err!` and stay. `--quiet` wins over `--json`: the human text is not shown. |
##
## After `Resolve.install!` gave the `Report.Outcome`, the command prints with the same `Fx`: the line of `Report.resolved_line` when something was resolved and planned (an entry added, moved or pinned, a `talon.toml` key written or renamed: not `--frozen`, not "nothing to change", not a kept entry),
## then, with `--dry-run`, the line `dry run: nothing was written`. These are the last lines of stdout (the lines of the flow come first, question Q4 and the decision D3 of the slice file). With `--json` the envelope is
## `Out.json_ok({ command: args.typed, data: Report.data(outcome) })` on stdout. `command` is the word as typed (`add`, `i`, `install`). A failure is printed with `Out.fail` (the human line on stderr and, with `--json`, the envelope on stdout) and the code is `Exit.choose`.
##
## R-WS12 text (proposal, TW24): `no current member in the workspace at <root>. Members: <file>, <file>. Pass --file <member file>.` Kind `Usage`.
Install :: [].{

	run! : Fx, Args => I32
	run! = |fx, args| match Opts.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(opts) => {
			shown = Common.shown_fx(fx, args)
			match flow!(shown, args, opts) {
				Ok(done) => {
					print!(fx, shown, args, opts, done)
					ShareHook.send!(fx, done.ran, 0)
					0
				}
				Err(fail) => ShareHook.failed!(fx, args, fail)
			}
		}
	}

	# Steps 2 to 4: the environment, the time, and the project (`remove` makes the same calls in the same order).
	begin! : Fx, Args => Try({ env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Project }, Fail)
	begin! = |fx, args| Install.begin_toml!(fx, args).map_ok(|got| got.start)

	## Slice 086: `begin!` and the text of the `talon.toml` of the project (`Project.find_text!`, no new call).
	## Slice 301 (R-CH6, R-CH14): `source` is the text of the project file (`Project.find_source!`, no new call), for a fork pin in its header (`tln upgrade roc`).
	begin_toml! : Fx, Args => Try({ start : { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Project }, toml : Try(Str, [NoToml]), source : Try(Str, [None]) }, Fail)
	begin_toml! = |fx, args| {
		got = Install.begin_loose!(fx, args)?
		found = got.found?
		Ok({ start: { env: got.env, roots: got.roots, net: got.net, now: got.now, real: got.real, cwd: got.cwd, project: found.project }, toml: found.text, source: found.source })
	}

	## Slice 056 (Q3 of the review): the calls of `begin!`, but a failure of the search for the project file is the field `project`, not the failure of the run (`add --tool` makes `talon.toml` in `cwd` when `ToolsPlan.no_project` is true for it). `cwd` is the answer of the one `cwd!` call.
	begin_loose! : Fx, Args => Try({ env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Try(Project, Fail), found : Try({ project : Project, text : Try(Str, [NoToml]), source : Try(Str, [None]) }, Fail) }, Fail)
	begin_loose! = |fx, args| {
		env = fx.env_all!()
		roots = Roots.of_run!(fx, env)?
		net = Net.from_env(env)
		times = Clock.times!(fx, env)?
		now = times.now
		home = match env.find_first(|(name, _)| name == "HOME") {
			Ok((_, dir)) => dir
			Err(_) => ""
		}
		cwd = fx.cwd!()
		found = Project.find_source!(fx, { start: cwd, file: args.file, home })
		Ok({ env, roots, net, now, real: times.real, cwd, project: found.map_ok(|f| f.project), found })
	}

	# Step 5, R-WS12: a run that needs a member (`add` with names, `remove`) needs a current member. No `Fx` call is made after the project is found.
	check_member : Bool, Project -> Try({}, Fail)
	check_member = |needs_member, project| match (project.workspace, project.file) {
		(Ok(ws), Err(NoCurrent)) if needs_member => Err(
			Fail.new(Usage, "no current member in the workspace at ${ws.root}. Members: ${Str.join_with(ws.members, ", ")}. Pass --file <member file>."),
		)
		_ => Ok({})
	}

	# Step 6, R-PD9: the canonical paths of the member files that the run reads.
	canonical_files! : Fx, Project => List(Str)
	canonical_files! = |fx, project| {
		files = match project.workspace {
			Ok(ws) => ws.members
			Err(Standalone) => match project.file {
				Ok(file) => [file]
				Err(NoCurrent) => []
			}
		}
		if files.is_empty() {
			[]
		} else {
			files.map2(fx.canonical!(files), |file, result| result ?? file)
		}
	}

	# Step 7, R-SO9: the `roc` on `PATH` (rank 7). The loop is `OnPath.file!`.
	on_path! : Fx, Roots => Try(Str, [NoCompiler])
	on_path! = |fx, roots| Install.on_path_file!(fx, roots).map_ok(|found| found.id)

	## Slice 023: `on_path!` with the path of the compiler file (rank 7, R-SO9), as `PATH` wrote it. The proxy runs this file (R-PX2). The calls are those of `on_path!`. Not for `--frozen`.
	on_path_file! : Fx, Roots => Try({ id : Str, path : Str }, [NoCompiler])
	on_path_file! = |fx, roots| OnPath.file!(fx, roots, { config: [], project: [] })

	# Step 7, R-SO22: the `roc` on `PATH` (not for `--frozen`). `ROC_TOOLCHAIN` is read apart (`Compiler.toolchain_of`, no `Fx` call) and needs no installed compiler here:
	# the first probe checks it (`Compiler.require`).
	# Slice 302 (R-PH8, R-SO10, R-SO11, Design Q709 ruling Q2): a fork tag `nightly-<name>-<date>-<sha>` is the build of the channel of its tag-prefix (`Channel.path_build`): the tables of the root
	# `talon.toml` of `project` first, then those of `config.toml`. Only for a fork tag: one more `read_files!` of these 2 files (a missing file has no table). Else no compiler.
	compiler! : Fx, Roots, Try(Project, [None]), Bool => Try({ id : Str, path : Str }, [NoCompiler])
	compiler! = |fx, roots, project, frozen| if frozen {
		Err(NoCompiler)
	} else {
		match OnPath.found!(fx, roots) {
			Ok(found) if Channel.fork_name(found.id).is_ok() => {
				tables = path_tables!(fx, roots, project)
				Channel.path_build({ id: found.id, config: tables.config, project: tables.project }).map_ok(|id| { ..found, id })
			}
			other => other
		}
	}
}

# Slice 302 (Design Q709 ruling Q2): the channel tables of the root `talon.toml` of the project (the workspace root, else the `talon.toml` of the project) and of `config.toml`. One `read_files!`.
path_tables! : Fx, Roots, Try(Project, [None]) => { config : List(Channel.Entry), project : List(Channel.Entry) }
path_tables! = |fx, roots, project| {
	toml = match project {
		Ok(p) => match p.workspace {
			Ok(ws) => [Text.join(ws.root, "talon.toml")]
			Err(Standalone) => match p.toml {
				Ok(path) => [path]
				Err(NoToml) => []
			}
		}
		Err(None) => []
	}
	config_path = Roots.item(roots, Config)
	read = fx.read_files!(toml.append(config_path))
	tables_of = |result| match result {
		Ok(text) => match Toml.parse(text) {
			Ok(doc) => Channel.entries(Channel.read(doc, text).tables)
			Err(_) => []
		}
		Err(_) => []
	}
	{
		project: if (toml.is_empty()) [] else tables_of(read.first() ?? Err(NotFound)),
		config: tables_of(read.last() ?? Err(NotFound)),
	}
}

# Steps 2 to 8: the environment, the project, the record, the compiler, and `Resolve.install!`.
flow! : Fx, Args, Opts => Try(InstallFlow.Done, Fail)
flow! = |fx, args, opts| {
	start = Install.begin!(fx, args)?
	env = start.env
	roots = start.roots
	net = start.net
	now = start.now
	real = start.real
	project = start.project
	Install.check_member(!opts.names.is_empty(), project)?
	Known.record!(fx, { roots, files: Install.canonical_files!(fx, project), now })?
	toolchain = Compiler.toolchain_of(env)?
	compiler = Install.compiler!(fx, roots, Ok(project), opts.frozen)
	Resolve.install_with!(
		fx,
		{
			command: Install,
			names: opts.names,
			fixed: [],
			frozen: opts.frozen,
			no_check: opts.no_check,
			project,
			roots,
			net,
			now,
			real,
			cwd: start.cwd,
			offline: args.offline,
			strategy: opts.strategy,
			nightly: Common.nightly_of(env),
			compiler,
			selected: "",
			none: Stop,
			index: Direct,
			# Slice 206e (R-AL2, R-DI1), slice 206f (R-AD35): `install` and `add` read the registry setting, with names or none. `--frozen` makes no index call (R-AU6, R-RG7 row 6): `Off`.
			registry: if (opts.frozen) Off else Setting(args.registry),
			toolchain,
			snapshot: opts.snapshot,
			dry_run: opts.dry_run,
			add: { as_platform: opts.as_platform, as_alias: opts.as_alias, no_pin: opts.no_pin },
			prompt: { mode: Mode.from_env({ env: Dict.from_list(env), json: args.json }), yes: args.yes, quiet: args.quiet, rename_keys: opts.rename_keys, allow_moves: opts.allow_moves },
			wait: WaitFlow.wait_of(args),
			downloads: { auto: Consent.auto_install(env), allow: opts.allow_downloads, probe: opts.probe_downloads, env },
			probe: { no_probe: opts.no_probe, slots: opts.slots },
			# Slice 328 (R-C20): `add` or `install`, for the fix line of a `no_tuple` failure.
			typed: args.typed,
		},
		Ok(args),
	)
}

# Step 9: the lines after the flow, or the envelope.
print! : Fx, Fx, Args, Opts, InstallFlow.Done => {}
print! = |fx, shown, args, opts, done| {
	outcome = done.outcome
	planned = !outcome.added.is_empty() or !outcome.moved.is_empty() or outcome.pinned.is_ok() or !outcome.toml.is_empty() or !outcome.renamed.is_empty()
	if planned {
		shown.out!("${Report.resolved_line({ at: outcome.at, log: outcome.log, probes: outcome.probes })}\n")
	}
	told = done.?told ?? []
	if opts.dry_run {
		shown.out!("dry run: nothing was written\n")
		# Slice 328 (R-DT5, Design Q733): the ingests that the registry accepted. With `--json` the text is in `data.notes` only.
		match Fail.told_text(if (args.json) [] else told) {
			Ok(text) => shown.out!("${text}\n")
			Err(None) => {}
		}
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: Out.with_told_note(Out.with_fell_note(AuditResolve.with_warnings(ToolsStep.with_tools({ base: Report.install_data(outcome, done.header_added), rows: done.tools }), done.ran), done.fell), told) }))
	}
	# Slice 289 (R-SY1, R-SY29, R-SY30): `snatch` names each new or moved entry by its alias, as the last lines.
	if Bird.themed(args) {
		added = outcome.added.map(|e| Snatched(e.alias, e.version))
		moved = outcome.moved.map(|m| Snatched(m.alias, m.to.version))
		text = Bird.lines(added.concat(moved))
		if (!text.is_empty()) fx.out!(text)
	}
}
