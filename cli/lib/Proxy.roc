import Answer
import Base
import Channel
import Clock
import Common
import Compiler
import Consent
import Exit
import Fail
import Fx
import Install
import Intent
import Known
import IndexQuery
import Launch
import Locked
import Mode
import Net
import Nightlies
import NoRank
import OnPath
import Out
import Patched
import Pin
import Project
import Prompt
import RocInstall
import Roots
import SafeRoc
import Text
import Toolchain
import WaitFlow

## The `roc` proxy (CLI 6.2, R-PX1 to R-PX7; slice 023). `tln` runs as the proxy when its program name is `roc` (R-ST8): it selects the compiler (Resolution 13),
## writes the `.last-use` of the compiler (R-CC9) and runs it in place of itself (R-HF6: a child with the terminal of the process, the exit code passes through, R-E1).
## `Run.run!` calls `Proxy.run!` when `Proxy.is_proxy(fx.program_name!())`. This module has the pure decisions (TESTING.md 2.2, part A) and the command code.
## Slice 023 has no download: a compiler that is not installed is a refusal (R-DL8, R-DL10). Slice 023b adds the install (R-PX4): the prompt, `TALON_AUTO_INSTALL` and the lock (steps 9a to 9f below).
## The probes of the other commands still run the name `roc` (slice 023c).
##
## The calls of `run!`, in order (the L2 case `proxy/px1-flow` fixes them). `program_name!` is called by `Run.run!` first and is not in `calls.log`.
## "Early" is: `roc +<id>` is used, or `ROC_TOOLCHAIN` is set (rank 1 or 2). "Opted out" is `TALON_PROXY=0`.
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `args!`, `env_all!`. `Roots.from_env` (a failure is exit 18), `Compiler.toolchain_of` (rank 2: a failure is exit 2), `Proxy.split`, `Proxy.target`, `Proxy.opted_out`. | R-EV13, R-SO1, R-SO2, R-SO8, R-PD7, R-EV7 |
## | 2 | Not opted out: `clock!` and `Clock.now` (`TALON_NOW`: a bad value is exit 2, Q7). Opted out: no `clock!` call. | R-EV22 |
## | 3 | `cwd!` | R-PD7 |
## | 4 | With a target file (`File` or `Main`), and not (opted out and early): `Project.find_loose!` (as `find!`, but a header that does not parse is no failure: the project is returned and only the `roc:` pin is dropped, R-TF5, review of Q6) with `file: Ok(<target>)`, `start: cwd`, `home`. Any other failure is no project (the proxy does not stop, roc reports the error itself). `Main` is the file `main.roc`. | R-PD7, R-PD1, R-PD3, R-PD5, R-PD6, R-TF5 |
## | 5 | A project that has a file, and not opted out: `Known.record_recent!` of `[project.file]`, before the selection (a run that fails later records, as slice 007 D2). A failure is returned. | R-PD9, R-PD10 |
## | 6 | Early (slice 070, R-PX5): not opted out and the project has a `talon.toml` and a header: one `read_files!` of `Base.load_paths` with `Patches` (the project file and the nearest `talon.toml` of the target file, nothing else: no `config.toml`, no `.roc-version`), `Base.load!` with `Patches`: only `patch` of the result counts (all other fields are `Base.no_facts`). A stale patch is exit 14 here too (the check after the read, R-PA6), and the flags are added at step 12 for the compiler of rank 1 or 2. No `talon.toml` or no header, or opted out: no `read_files!`, as before the slice. Else (not early) one `read_files!`, the paths in this order, only those that exist as a path (`Base.load_paths` with `Read`): the project file, the `talon.toml` (the root `talon.toml` of a workspace, else `project.toml`), the nearest `talon.toml` of the target file when it is not that one (slice 070: a member with a `talon.toml` of its own: its `[patch]` is the one that counts), `config.toml`, `.roc-version`. With no project: `config.toml` only. The `roc:` pin is `Locked.read` of the header (a failure is no pin, R-TF5). A `talon.toml`, `config.toml` or `.roc-version` that does not parse is a failure (exit 19, R-TF4, R-SC12, Q5). | R-SO3 to R-SO6, R-TF4, R-TF5 |
## | 7 | One `list_dirs!` of `<cache>/toolchains` (a missing dir is empty, `Compiler.installed`) when early, or a pin, a range, a `.roc-version` with no `talon.toml`, or `default-roc` is set. Else no call. A range and a non-empty listing: one `read_files!` of the `.talon.json` of each installed id (sorted), for `Compiler.times`. | R-SO4, R-NS1 |
## | 8 | `Proxy.select` with `path: Err(NoCompiler)`. A result `Installed` of a rank other than `Range` is the compiler. Else, and not `Proxy.in_proxy`: `Install.on_path_file!` (`path_roc!` and the calls of slice 022b), then `Proxy.select` again with the id of the file. With `TALON_IN_PROXY=1` the call is never made. | R-SO7, R-SO9, R-EV17 |
## | 9 | `NoCompiler`: `Compiler.failure(NoCompiler)` (exit 18). `NoneInRange`: `Compiler.failure(NoneInRange(<range text>))` (exit 13). `Missing`: `Proxy.missing` (exit 13). No `exec!`. | R-SO13, R-SO14, R-DL8, R-DL10 |
## | 9g | Slice 024b (R-LK4): `Launch.program!` with the id of the compiler, `installed` (the listing of step 7, and the id of an install of 9f) and `path`. For a `link-*` id in the listing: one `read_files!` of its `.talon.json`, and the program is the absolute path that it records (`Link.target`). A failure of it is the failure of the run: no `.last-use`, no `canonical!`, no `exec!`. Any other id: no call (`copy-*` runs `toolchains/copy-<name>/roc`). The result is the program of step 12. | R-LK4, R-R5, R-LK2 |
## | 10 | The compiler is in the listing of step 7, and not opted out: `write_atomic!` of `<cache>/toolchains/<id>/.last-use` with `Proxy.last_use(now)`. A failure is ignored (Q7). The compiler on `PATH` has no `.last-use`. | R-CC9, R-PX2 |
## | 11 | Not opted out: `canonical!` of the directory of `roots.cache` (the path of `XDG_CACHE_HOME`) and of `roots.build` (one call, in this order). | R-PX6 |
## | 12 | `exec!` of `[<the program of step 9g>] ++ <the arguments after +<id>>` with `Proxy.child_env`. `Ok(Exited(code))`: the exit code of the run is `code`. `Ok(Signaled(n))`: `128 + n` (slice 087). `Err(NotStarted(text))`: `Proxy.start_failed` (Q8). | R-PX2, R-PX3, R-HF6, R-E1 |
##
## Slice 023b, the install of a compiler that is not installed (R-PX4, R-DL1, R-DL8 to R-DL10, R-NI5, R-CC4). It replaces the refusal of step 9 for `Missing`. `NoCompiler` and `NoneInRange` stay as in step 9
## (R-SO13 is slice 025). The calls, in order (the L2 case `proxy/px2-install` fixes them). The steps 9a to 9d make no `Fx` call except `tty!` in 9b. `<auto>` is `Consent.auto_install`.
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 9a | `Consent.auto_install(env)`. `Mode.from_env({ env, json: Bool.False })`. | R-EV6 |
## | 9b | `Proxy.want({ id, auto, mode })`. `NeedTty`: one `tty!` call, `Mode.with_tty`, then `Proxy.want` again. `Refuse`: the failure `Proxy.missing` (exit 13), no more calls. | R-DL8, R-DL9, R-DL10, R-NI5 |
## | 9c | `RocInstall.offer!(fx, { id, env, offline: Bool.False })` (the steps 2 to 6 of `tln roc install`: the list, the pick, the digest). A failure is returned. `Present`: go to 9f. | R-CC4 step 1, R-CV4 |
## | 9d | `Install`: `Prompt.ask!` with `Consent.proxy_download({ id, source, size })`, `flag: Ok(Yes)` (the answer line goes to stderr, R-NM6). `Ask`: the same with `flag: Err(NoFlag)`, the mode of 9b (`Interactive`, so one `ask!` call). The answer `No`: `Consent.roc_install_declined(id)` (exit 13). No lock is taken yet (R-CC3 point 5, R-CC4 step 2). | R-DL1, R-DL3, R-DL5, R-NI5 |
## | 9e | `RocInstall.install_offer!(fx, offer)` (the steps 8 to 12 of `tln roc install`: the lock, the download: no default, R-SO15). A failure is returned (its kind gives the exit code). | R-CC4, R-SO15 |
## | 9f | The compiler is the `id` of the offer or of the result (the id of the list: the other tag form of a pin gives the id of the list). Steps 10 to 12 go on with it as an installed compiler: `.last-use` is written, `exec!` runs it. | R-CC9, R-PX2 |
##
## Slice 277b (Q277-1 to Q277-5, Q277-9, Q277b-3): the setting `safe-roc` (`SafeRoc.switch`: `TALON_SAFE_ROC` over `config.toml`). Step 8 maps each selection with `SafeRoc.map` before the `PATH` check, and the pick of R-SO14 and of rank 4 after it.
## Ranks 1 and 2 are never mapped. The map reads no file (`platform!` only for the text of a stop). A mapped twin that is not installed is a required download: `SafeRoc.missing` for a refusal, the request by tag when the list
## does not have it, `SafeRoc.no_twin` (exit 10) when no twin is there. The install sets `default-roc` to the plain id when none is set.
##
## Where the output goes (slice 023 D10: the stdout and stderr of the proxy belong to roc): stdout gets nothing from the install, never. stderr gets only these lines: the prompt text (`Fx.ask!`), the answer line (R-NM6), the warnings of `config.toml` that `offer!` prints (D7 of slice 021), `waiting for another tln: <id>` (R-CC5)
## and the line of a failure (R-E4). No progress line (R-DA6 is not built). No `installed ...` line, no `... is now the default compiler` line, no compat warning (Q3).
##
## A failure prints `Fail.line` on stderr, as the other commands (R-E4). The proxy has no `--json` and no flag (R-PD17).
Proxy :: [].{

	## R-ST8, R-PX1, R-HF9: is the program name the proxy? The base name (the text after the last `/` or `\`) without a `.exe` at the end is `roc`. So `roc`, `/home/u/.local/bin/roc`, `roc.exe` and `C:\talon\bin\roc.exe` are the proxy.
	## `tln`, `tln.exe`, `rocky`, `Roc` and the empty text are not.
	is_proxy : Str -> Bool
	is_proxy = |name| {
		segment = Text.last_segment(name)
		base = segment.split_on("\\").last() ?? segment
		base == "roc" or base == "roc.exe"
	}

	## R-SO1: `roc +<id> <arguments>`. When the first argument starts with `+` and has more text, `argument` is `Ok(<text after the +>)` and `rest` is the other arguments. Else `argument` is `Err(Unset)` and
	## `rest` is the arguments as they are (a `+` that is not the first argument goes to roc). The id is not checked here (Q4).
	split : List(Str) -> { argument : Try(Str, [Unset]), rest : List(Str) }
	split = |args| match args {
		[first, .. as rest] if first.starts_with("+") and first != "+" => { argument: Ok(first.drop_prefix("+")), rest }
		_ => { argument: Err(Unset), rest: args }
	}

	## R-SO8, R-PD7: the target file of the proxy, from the arguments after `split` (the path of the file as typed, relative to the current directory).
	##
	## | Arguments | Result |
	## | --- | --- |
	## | The first argument that ends in `.roc` (also `./x/app.roc`, `/a/b.roc`) | `File(<that argument>)`. It is looked for in all the arguments, so `roc check app.roc` and `roc --opt=speed app.roc` and `roc app.roc -- x.roc` all give `app.roc`. |
	## | No such argument, no subcommand or a subcommand that compiles a file (`check`, `build`, `test`, `docs`, `deps`, `run` with no source) | `Main` (roc reads `main.roc`) |
	## | `version`, `help`, `install ...`, `run <source>` where the source is not a `.roc` file (a bundle URL, an installed name), no `.roc` argument | `NoFile` |
	##
	## Not decided (questions Q2, Q3): the subcommands that this list does not name (`fmt`, `bundle`, `repl`, ...), and an option with a separate value (`--replace-dep OLD NEW`, `-j 4`). The tests have no row for them.
	target : List(Str) -> [File(Str), Main, NoFile]
	target = |args| {
		own = match args.split_first("--") {
			Ok(parts) => parts.before
			Err(NotFound) => args
		}
		match own.find_first(is_source_file) {
			Ok(file) => File(file)
			Err(_) => if (no_file_command(own)) NoFile else Main
		}
	}

	## R-PX7, R-EV7: `TALON_PROXY=0`. Any other value, and no variable, is false.
	opted_out : List((Str, Str)) -> Bool
	opted_out = |env| env.contains(("TALON_PROXY", "0"))

	## R-EV17, R-SO9: `TALON_IN_PROXY=1` is set. Any other value, and no variable, is false. A proxy that sees it does not look at `PATH` (rank 7).
	in_proxy : List((Str, Str)) -> Bool
	in_proxy = |env| Base.in_proxy(env)

	## The rank that selected the compiler: `Compiler.Rank` with the header pin (rank 3) between `Env` and `Range` (`Base.Rank`).
	Rank : Base.Rank

	## R-SO1 to R-SO7, R-SO10, R-SO12 to R-SO14, R-CV1 (the ranks of the proxy): `Base.select`. Rank 3 is the `roc:` pin of the header, with no `nightly` switch and no range (R-SO19: the proxy has no gate).
	select : { pin : Try(Str, [NoPin]), facts : Compiler.Facts } -> Try({ id : Str, rank : Proxy.Rank, state : [Installed, Missing] }, [NoCompiler, NoneInRange])
	select = |run| Base.select(run)

	## R-PX4, R-DL8 to R-DL10, R-NI5, R-DL3: what the proxy does for a selected compiler that is not installed, before any request.
	##
	## | Case | Result |
	## | --- | --- |
	## | `id` has no source (`Pin.has_source` is false: a prefix such as `nightly-2026-10`, `git-<sha8>`, `link-<name>`, `copy-<name>`, the empty text), whatever `auto` and `mode` are (a build has no asset). Slice 269b3 (B10, Q647): a release and a prerelease have a source | `Refuse` |
	## | `auto` is `No` | `Refuse`, in each mode (R-DL10) |
	## | `auto` is `Yes` | `Install`, in each mode (R-DL9): the answer is Yes with no prompt |
	## | `auto` is `Ask`, `mode` is `NonInteractive` | `Refuse` (R-DL8: the proxy never prompts in non-interactive mode, R-DL4) |
	## | `auto` is `Ask`, `mode` is `Interactive` | `Install` with no prompt (R-DL8, R-NI5, Design Q694): the answer line of R-NM6, then the download. `Ask` is not given any more |
	## | `auto` is `Ask`, `mode` is `NeedsTty` | `NeedTty`: the caller asks the terminal (R-HF1), then calls again with `Mode.with_tty` |
	##
	## `auto` `Yes` with `NeedsTty` never gives `NeedTty`: the answer needs no person, so the run makes no `tty!` call.
	want : { id : Str, auto : [Ask, Yes, No], mode : Mode } -> [Refuse, Install, Ask, NeedTty]
	want = |run| {
		if !Pin.has_source(run.id) or run.auto == No {
			Refuse
		} else if run.auto == Yes {
			Install
		} else {
			match run.mode {
				Interactive => Install
				NeedsTty => NeedTty
				NonInteractive => Refuse
			}
		}
	}

	## R-DL8, R-DL10, R-NI5: the refusal for a selected id that is not installed. Kind `Consent` (exit 13), before the compiler runs. The text names `tln roc install <id>` and `TALON_AUTO_INSTALL=yes`
	## (a proposal, TW24): `the compiler <id> (<source>) is not installed. Run: tln roc install <id>, or set TALON_AUTO_INSTALL=yes.` `<source>` is the rank: `roc +<id>` (`Argument`), `ROC_TOOLCHAIN` (`Env`),
	## `the roc: entry of the header` (`Pin`), `.roc-version` (`VersionFile`), `the global default` (`Default`). `Range` and `Path` never give `Missing`; the text for them is `the compiler range`
	## and `the roc on PATH`.
	missing : { id : Str, rank : Proxy.Rank } -> Fail
	missing = |run| Fail.new(Consent, "the compiler ${run.id} (${source_text(run)}) is not installed. Run: tln roc install ${run.id}, or set TALON_AUTO_INSTALL=yes.")

	## R-E1: the child did not start. Kind `Environment` (exit 18), the text (a proposal, TW24): `cannot run <program>: <text>`.
	start_failed : { program : Str, text : Str } -> Fail
	start_failed = |run| Fail.new(Environment, "cannot run ${run.program}: ${run.text}")

	## The proxy: steps 1 to 12 of the table above. It gives the exit code of the child (128 + the signal number for a signal), or the code of a failure.
	run! : Fx => I32
	run! = |fx| Exit.of_child(Proxy.ended!(fx))

	## Slice 087 (R-RUN18): `run!` that gives how the child ended, so a `roc` step of `tln run` can tell a signal from an exit code. A failure is `Exited(<its code>)`.
	ended! : Fx => [Exited(I32), Signaled(I32)]
	ended! = |fx| match go!(fx) {
		Ok(ended) => ended
		Err(fail) => {
			fx.err!(Out.fail({ command: "roc", json: Bool.False, fail }).stderr)
			Exited(Exit.choose({ failures: [fail], child: Err(NoChild) }))
		}
	}
}

# R-SO8: an argument that names the target file. An option and a URL are not a file.
is_source_file : Str -> Bool
is_source_file = |arg| arg.ends_with(".roc") and !arg.starts_with("-") and !arg.contains("://")

# R-SO8, Q2: the commands and flags that have no target file. `run` has none when it names a source that is not a file.
no_file_command : List(Str) -> Bool
no_file_command = |args| {
	flags = args.any(|arg| ["-h", "--help", "-V", "--version"].contains(arg))
	match args.first() {
		Ok("version") | Ok("help") | Ok("install") => Bool.True
		Ok("run") => args.drop_first(1).any(|arg| !arg.starts_with("-"))
		_ => flags
	}
}

source_text : { id : Str, rank : Proxy.Rank } -> Str
source_text = |run| Base.rank_text(run)

# The steps 1 to 12 of the table in the doc of `Proxy`.
go! : Fx => Try([Exited(I32), Signaled(I32)], Fail)
go! = |fx| {
	words = fx.args!()
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	toolchain = Compiler.toolchain_of(env)?
	split = Proxy.split(words)
	off = Proxy.opted_out(env)
	early = split.argument.is_ok() or toolchain.is_ok()
	now = if (off) 0 else Clock.now!(fx, env)?
	cwd = fx.cwd!()
	found = Base.find!(fx, { target: Proxy.target(split.rest), skip: off and early, cwd, env })
	if !off {
		Known.record_recent!(fx, { roots, files: Base.project_files(found), now })?
	}
	# R-PX5: an early run (`roc +<id>`, `ROC_TOOLCHAIN`) reads the patches only, and an opted out run reads nothing.
	read = if (early) (if (off) Ok(Base.no_facts) else Base.load!(fx, roots, found, Patches)) else Base.load!(fx, roots, found, Read)
	loaded = read?
	# R-PA6, R-PX5, R-PX7: a stale patch stops the proxy before the compiler is selected. `TALON_PROXY=0` does no extra work (no check, no flag).
	if !off and !loaded.patch.stale.is_empty() {
		return Err(Patched.stale_fail({ entries: loaded.patch.stale, by: Proxy }))
	}
	# R-SO24 case 3: the list is always read, as rank 6 can take the newest installed compiler.
	# Slice 241 (R-CH7, R-CH13), slice 300 (R-CH5, R-CH13): the list has the installed user builds, always. A user id in `roc +<id>`, `ROC_TOOLCHAIN`, `default-roc` or a pin `=<user id>` or `>=<user id>` is then `Installed`.
	# Rank 4 (`Pin.admits`) and rank 6 (`Pin.selectable`) never pick a user build, so a run with no user id is the same.
	installed = Launch.toolchains_all!(fx, roots)
	ranged_times = if (loaded.req.is_ok() and !installed.is_empty()) Base.times!(fx, roots, installed) else []
	# Slice 269c3 (B12, R-SO24, Q269c3-3 (a)): rank 6 with no `default-roc` and 2 installed nightlies of one day reads the times too (one `read_files!`, the same place).
	first = Base.facts({ argument: split.argument, toolchain, loaded, env_nightly: Common.nightly_of(env), installed, times: ranged_times })
	times = if (Compiler.newest_needs_times(first)) Base.times!(fx, roots, installed) else ranged_times
	# Slice 241 (R-CH6, R-CH11, Design Q615 item 2): the trust of the pin, before any request and before the consent. Not for `roc +<id>` or `ROC_TOOLCHAIN` (they select before the range).
	# Slice 301 (R-CH6, R-CH11, Design Q708): a fork pin of the header is the id of its channel build, before the trust of `[toolchain] roc`. Not for `roc +<id>` or `ROC_TOOLCHAIN`.
	# Slice 302 (R-SO10, Design Q711): a fork pin whose table is only in the project, and whose build is not installed, is trusted when the `roc` on `PATH` is that build (no R-CH11 stop).
	# The `PATH` roc is asked for here only then, and `choose!` reuses the answer.
	early_path = if early {
		Err(Ask)
	} else {
		match Base.untrusted_pin({ pin: loaded.pin, config: loaded.channels, project: loaded.project_channels, installed }) {
			Ok(_) => Ok(if (Base.in_proxy(env)) Err(NoCompiler) else OnPath.file!(fx, roots, { config: loaded.channels, project: loaded.project_channels }))
			Err(None) => Err(Ask)
		}
	}
	path_ids = match early_path {
		Ok(Ok(file)) => [file.id]
		_ => []
	}
	pin = if (early) loaded.pin else Base.header_pin!(fx, { pin: loaded.pin, file: Base.project_files(found).first() ?? "", config: loaded.channels, project: loaded.project_channels, installed: installed.concat(path_ids) })?
	if !early {
		Base.pin_trust!(fx, { text: loaded.req_text, installed, times, config: loaded.channels, project: loaded.project_channels })?
	}
	facts = { ..first, times }
	# Slice 277b (Q277-1 (a)): the setting `safe-roc`. An early run reads no `config.toml`, and its ranks 1 and 2 are never mapped (Q277-2 (b)).
	safe = SafeRoc.switch({ env: SafeRoc.env_of(env), config: loaded.config_safe })
	picked = choose!(fx, { roots, env, pin, facts, safe, channels: loaded.channels, project: loaded.project_channels, known: early_path })?
	on_path = picked.on_path
	selected = picked.selected
	known = installed
	plain = match selected {
		Ok(sel) => sel
		Err(NoCompiler) => picked!(fx, { loaded, roots, env, known })?
		Err(NoneInRange) => ranged!(fx, { loaded, roots, env, now, off })?
	}
	# Slice 277b (A12, Q277-2 (b)): the pick of R-SO14 and of rank 4 are mapped too. The map of a twin gives the twin, so a mapped selection does not change again.
	chosen = mapped!(fx, safe, installed, plain)?
	# R-SO24 case 3: the note goes to stderr. No file is written (R-PX3: stdout is the output of `roc`).
	if chosen.rank == Newest {
		fx.err!("note: ${Compiler.newest_note(SafeRoc.written(chosen.id))}\n")
	}
	missing = chosen.state == Missing
	# A16: a twin of ranks 3 to 7 (or of the pick) is always the work of the setting: a header pin, `.roc-version` and `default-roc` cannot name a twin (277a, F4).
	twin = Pin.plain_of(chosen.id).is_ok() and chosen.rank != Argument and chosen.rank != Env
	id = if (missing) install_missing!(fx, { id: chosen.id, rank: chosen.rank, env, mapped: if (twin) Ok(safe.source) else Err(None) })? else chosen.id
	have = if (missing) known.append(id) else known
	program = Launch.program!(fx, { roots, id, installed: have, path: on_path })?
	if !off and have.contains(id) {
		Launch.touch!(fx, roots, { id, now })
	}
	child_env = Launch.child_env!(fx, roots, { opted_out: off })
	# R-PX5, R-PA10: `--replace-dep <header URL> <copy>` for each `[patch]` entry of the header of the target file.
	args = Patched.proxy_args({ args: split.rest, target: Proxy.target(split.rest), replace: if (off) [] else loaded.patch.replace })
	match fx.exec!({ argv: [program].concat(args), env: child_env }) {
		Ok(ended) => Ok(ended)
		Err(NotStarted(text)) => Err(Proxy.start_failed({ program, text }))
	}
}

# Slice 277b (Q277-5 (a)): step 8 (`Base.choose!`) with the map of the setting. The map is made before the `PATH` check, so a mapped twin that is not installed asks for the `roc` on `PATH`
# as any missing compiler does, and a `PATH` compiler (rank 7) is mapped too: the `PATH` file never runs under the setting.
choose! : Fx, { roots : Roots, env : List((Str, Str)), pin : Try(Str, [NoPin]), facts : Compiler.Facts, safe : { on : Bool, source : SafeRoc.Source }, channels : List(Channel.Entry), project : List(Channel.Entry), known : Try(Try({ id : Str, path : Str }, [NoCompiler]), [Ask]) } => Try({ selected : Try(Base.Selected, [NoCompiler, NoneInRange]), on_path : Try({ id : Str, path : Str }, [NoCompiler]) }, Fail)
choose! = |fx, run| {
	first = mapped_try!(fx, run.safe, run.facts.installed, Base.select({ pin: run.pin, facts: run.facts }))?
	on_path = match first {
		Ok(sel) if sel.state == Installed and sel.rank != Range => Err(NoCompiler)
		_ => match run.known {
			Ok(answer) => answer
			Err(Ask) => if (Base.in_proxy(run.env)) Err(NoCompiler) else OnPath.file!(fx, run.roots, { config: run.channels, project: run.project })
		}
	}
	selected = match on_path {
		Ok(file) => mapped_try!(fx, run.safe, run.facts.installed, Base.select({ pin: run.pin, facts: { ..run.facts, path: Ok(file.id) } }))?
		Err(NoCompiler) => first
	}
	Ok({ selected, on_path })
}

mapped_try! : Fx, { on : Bool, source : SafeRoc.Source }, List(Str), Try(Base.Selected, [NoCompiler, NoneInRange]) => Try(Try(Base.Selected, [NoCompiler, NoneInRange]), Fail)
mapped_try! = |fx, safe, installed, found| match found {
	Ok(sel) => Ok(Ok(mapped!(fx, safe, installed, sel)?))
	Err(e) => Ok(Err(e))
}

# Slice 277b: `SafeRoc.map`, the note dropped (the proxy prints none, Q277-4 (b)). The host is read (`platform!`) only for the text of a stop.
mapped! : Fx, { on : Bool, source : SafeRoc.Source }, List(Str), Base.Selected => Try(Base.Selected, Fail)
mapped! = |fx, safe, installed, selected| {
	run = { on: safe.on, source: safe.source, host: "", selected, installed }
	match SafeRoc.map(run) {
		Ok(done) => Ok(done.selected)
		Err(_) => {
			host = Nightlies.target(Toolchain.host(fx.platform!())?)
			Ok(SafeRoc.map({ ..run, host })?.selected)
		}
	}
}

# Steps 9a to 9f: the compiler that is not installed. It gives the id of the compiler that is installed after it.
# Slice 277b (A16): `mapped` is the source of the setting when the id is a twin that the setting chose: the refusal is `SafeRoc.missing`, and a twin that no list has is `SafeRoc.no_twin` (exit 10).
install_missing! : Fx, { id : Str, rank : Proxy.Rank, env : List((Str, Str)), mapped : Try(SafeRoc.Source, [None]) } => Try(Str, Fail)
install_missing! = |fx, run| {
	auto = Consent.auto_install(run.env)
	mode = Mode.from_env({ env: Dict.from_list(run.env), json: Bool.False })
	first = Proxy.want({ id: run.id, auto, mode })
	# R-HF1: one `tty!` call. Slice 294: the `Fx` that goes on has the answer, so the look of the download (R-DA11, R-DA15) asks no second time.
	(asked, known) = if first == NeedTty {
		tty = fx.tty!()
		({ ..fx, tty!: || tty }, Mode.with_tty(mode, tty))
	} else {
		(fx, mode)
	}
	match Proxy.want({ id: run.id, auto, mode: known }) {
		Install => offer_and_install!(asked, run, { mode: known, flag: Ok(Yes) })
		Ask => offer_and_install!(asked, run, { mode: known, flag: Err(NoFlag) })
		Refuse | NeedTty => Err(Roots.stop!(fx, run.env, if (run.mapped.is_ok()) SafeRoc.missing({ id: run.id, rank: run.rank }) else Proxy.missing({ id: run.id, rank: run.rank })))
	}
}

# Steps 9c to 9f. The prompt comes after the offer (it needs the size) and before the lock (R-CC3 point 5).
offer_and_install! : Fx, { id : Str, rank : Proxy.Rank, env : List((Str, Str)), mapped : Try(SafeRoc.Source, [None]) }, { mode : Mode, flag : Try(Answer, [NoFlag]) } => Try(Str, Fail)
offer_and_install! = |fx, run, how| {
	safe = match run.mapped {
		Ok(source) => Mapped(source)
		Err(None) => Off
	}
	offered = RocInstall.offer!(fx, { id: run.id, env: run.env, offline: Bool.False, registry: if (run.rank == Range or run.rank == Picked) Later(Err(Unset)) else First(Err(Unset)), safe, wait: { quiet: Bool.False, json: Bool.False, bird: Bool.False } })?
	offered_install!(fx, run, how, offered)
}

offered_install! : Fx, { id : Str, rank : Proxy.Rank, env : List((Str, Str)), mapped : Try(SafeRoc.Source, [None]) }, { mode : Mode, flag : Try(Answer, [NoFlag]) }, RocInstall.Offer => Try(Str, Fail)
offered_install! = |fx, run, how, offered| match offered {
	Present(found) => Ok(found.id)
	Download(offer) => {
		# Slice 294 (R-DA14, R-DA15): with drawing, the final line takes the place of the answer line.
		seen = WaitFlow.drawn!(fx, offer.ctx.look, Consent.proxy_download({ id: offer.id, source: source_text({ id: run.id, rank: run.rank }), size: offer.size }), { mode: how.mode, yes: Bool.False, flag: how.flag })
		asked = Prompt.ask!(seen.fx, seen.prompt, { mode: how.mode, yes: Bool.False, quiet: Bool.False, flag: how.flag })?
		if asked.answer == Yes {
			# Slice 277b (Q277-9 (a), Q277b-4 (a)): an install for a run sets `default-roc` to the plain id when none is set.
			done = RocInstall.install_offer!(seen.fx, { ..offer, ctx: { ..offer.ctx, for_run: Bool.True, look: seen.look } })?
			Ok(done.id)
		} else {
			Err(Roots.stop!(fx, run.env, Consent.roc_install_declined(offer.id)))
		}
	}
}

# R-SO14, R-SO23, R-PX4 (slice 072e): no compiler is selected. The pick is an id (`NoRank.pick_id!`): the newest compiler in the channel with a recorded pass for each hash of the header of the target file that has a fact,
# else the latest. The proxy runs no probe (R-PX2). A pick that is not installed is `Missing`, and `install_missing!` applies the consent rules of the proxy.
picked! : Fx, { loaded : Base.Loaded, roots : Roots, env : List((Str, Str)), known : List(Str) } => Try(Base.Selected, Fail)
picked! = |fx, run| {
	# Slice 206g (R-CV1, Design Q561): the registry form is checked here, when the list is needed.
	list = IndexQuery.list_source({ flag: Err(Unset), env: Net.from_env(run.env).registry, config: run.loaded.config_registry, offline: Bool.False, kept: Bool.False })?
	id = NoRank.pick_id!(fx, { list, roots: run.roots, env: run.env, offline: Bool.False, scope: Project(run.loaded.hashes), exclude: run.loaded.exclude, toml: { min_age: Ok(run.loaded.min_age), nightly: run.loaded.toml_nightly }, listed: run.known })?
	Ok({ id, rank: Picked, state: if (run.known.contains(id)) Installed else Missing })
}

# R-SO13, R-DL5, R-DL8 (slice 025b): no installed compiler is in the range. `TALON_AUTO_INSTALL=no` refuses (the proxy has no flag). Else the newest compiler that the range allows is the missing compiler of rank 4.
# With `TALON_PROXY=0` `now` is 0, so the time is read here.
ranged! : Fx, { loaded : Base.Loaded, roots : Roots, env : List((Str, Str)), now : U64, off : Bool } => Try(Base.Selected, Fail)
ranged! = |fx, run| {
	loaded = run.loaded
	if Consent.auto_refuses({ auto: Consent.auto_install(run.env), yes: Bool.False, flag: Err(NoFlag) }) {
		return Err(Roots.stop_at!(fx, run.roots, run.env, Compiler.failure(NoneInRange(loaded.req_text))))
	}
	req = match loaded.req {
		Ok(found) => found
		Err(Unset) => Any
	}
	now = if (run.off) Clock.now!(fx, run.env)? else run.now
	switch = Pin.switch({ env: Common.nightly_of(run.env), toml: loaded.toml_nightly, config: loaded.config_nightly })
	id = RocInstall.range_id!(fx, { roots: run.roots, net: Net.from_env(run.env), now, offline: Bool.False, req, req_text: loaded.req_text, min_age: loaded.min_age, exclude: loaded.exclude, snapshot: Err(None), switch, registry: Err(None), channels: loaded.channels, config: loaded.config_registry, held: loaded.default ?? "" })?.id
	Ok({ id, rank: Range, state: Missing })
}
