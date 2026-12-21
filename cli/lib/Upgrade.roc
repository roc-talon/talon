import Args
import Channel
import Clock
import Common
import Compiler
import Fail
import Fx
import Install
import JsonDoc
import Locked
import NightlyPlan
import ManageUse
import Opts
import Out
import Net
import Project
import Report
import RocUse
import Roots
import ShareHook
import Update

## The command `tln upgrade` for packages (slice 038, R-CM5, Resolution 10): the wiring of a run, in direct style over `Fx` (TESTING.md 2.2, part C). It is the wiring of `Update.run!` with these differences:
##
## | Step | Difference | Rule |
## | --- | --- | --- |
## | 1 | `Upgrade.read(args)`: `--strategy lowest` is a usage failure, `roc` is a name (slice 039) | R-UP8, R-SP8, R-SP9 |
## | 2 | No picker (`-i` is not a flag of `upgrade`) | R-FL12 |
## | 3 | `Resolve.install!` with `command: Upgrade`. The packages are free with no range and in any series (`Vars.scope`), the nightly is held (slice 039 frees it), the ranges of `talon.toml` move with the versions (`Lags.rewrites`), the variables that did not get their newest release are notes (`Lags.of`). | R-SP6, R-SP7, R-UP1 to R-UP5, R-UP12, R-UP13 |
##
## The output is the output of `Update.run!`: the lines of the flow, the line R-DT5, `dry run: nothing was written`, and the envelope of `--json`.
Upgrade :: [].{

	## The flags of an `upgrade` line (R-FL5, R-FL8 to R-FL10, R-FL13, R-UP8). The checks, in this order (each failure has kind `Usage`, exit 2, R-EC2, except the last; the texts are a proposal, TW24):
	##
	## | # | Case | Message | Rule |
	## | --- | --- | --- | --- |
	## | 1 | The failures of `Opts.read` (`--registry`, `--strategy`) | the texts of `Opts.read` | R-FL5, R-FL10 |
	## | 2 | `--frozen` | `flag '--frozen' works only for tln install with no names` | R-FL13 |
	## | 3 | `--strategy lowest` | `--strategy lowest does not work with tln upgrade: upgrade only moves up` | R-UP8 |
	## | 4 | A name with a selector (`json@^3`) (review of Q4) | `tln upgrade does not take a selector: '<name>'. Use tln update <name>` | R-SL5 |
	## | 5 | `--no-check` with a free nightly (no names, or the name `roc`, slice 039). Slice 039 replaces the `Internal` failure of the name `roc` with this check | `--no-check does not work when tln upgrade moves the compiler: the roc pin moves only after the check. Name the packages to hold the compiler: tln upgrade <name> --no-check` | R-UP9, R-EC2 |
	read : Args -> Try({ opts : Opts }, Fail)
	read = |args| {
		given = |flag| args.options.any(|(name, _)| name == flag)
		opts = Opts.read({ ..args, options: args.options.keep_if(|(name, _)| name != "--frozen") })?
		if given("--frozen") {
			return Err(Fail.new(Usage, "flag '--frozen' works only for tln install with no names"))
		}
		match opts.strategy {
			Ok(Lowest) => return Err(Fail.new(Usage, "--strategy lowest does not work with tln upgrade: upgrade only moves up"))
			_ => {}
		}
		match opts.names.find_first(|name| name.contains("@")) {
			Ok(name) => return Err(Fail.new(Usage, "tln upgrade does not take a selector: '${name}'. Use tln update ${name}"))
			Err(_) => {}
		}
		if opts.no_check and NightlyPlan.scope(opts.names).nightly == Free {
			return Err(Fail.new(Usage, "--no-check does not work when tln upgrade moves the compiler: the roc pin moves only after the check. Name the packages to hold the compiler: tln upgrade <name> --no-check"))
		}
		Ok({ opts: opts })
	}

	## Slice 243, slice 301 (R-CH15, R-CH6): the user pin that `tln upgrade roc` moves. `Key(<id>)`: `[toolchain] roc = "=<user id>"` of the root `talon.toml`. Else `Header(<tag>)`: a fork pin of the header of the project file.
	## Slice 308 (Design Q718 D1, R-CH15 detail 2): else `Range(<id>)`: `[toolchain] roc = ">=<user id>"`. The compiler part does not move the range (`nothing to change`).
	## Any other pin is `Err(None)` (the nightly way).
	user_held : { toml : Try(Str, [NoToml]), source : Try(Str, [None]), file : Str } -> Try([Key(Str), Header(Str), Range(Str)], [None])
	user_held = |facts| {
		key = match facts.toml {
			Ok(text) => match Channel.pin_text(text) {
				Ok(value) => match Channel.user_range(value) {
					Ok(Exactly(id)) => Ok(Key(id))
					Ok(AtLeast(id)) => Err(Range(id))
					_ => Err(None)
				}
				Err(_) => Err(None)
			}
			Err(NoToml) => Err(None)
		}
		header = match facts.source {
			Ok(text) => match Locked.read({ path: facts.file, text }) {
				Ok(locked) => match locked.roc {
					Ok(pin) if Channel.fork_name(pin).is_ok() => Ok(Header(pin))
					_ => Err(None)
				}
				Err(_) => Err(None)
			}
			Err(None) => Err(None)
		}
		match (key, header) {
			(Ok(found), _) => Ok(found)
			(_, Ok(found)) => Ok(found)
			(Err(Range(id)), _) => Ok(Range(id))
			_ => Err(None)
		}
	}

	## The exit code of the command. `Upgrade.read` first (a failure is printed as `Common.failed!` does). Then the steps of `Update.run!` (`Install.begin!`, `Install.check_member`, `Known.record!`, `Compiler.toolchain_of`, `Install.compiler!`)
	## and `Resolve.install!` with `command: Upgrade`, `frozen: Bool.False`, `add` with no platform and no alias. The prints are the ones of `Update.run!`.
	##
	## Slice 308 (Design Q718, R-CH15, R-PH8, R-RP4): when the names free the nightly (`NightlyPlan.scope`: no names, or a list with `roc`) and the compiler is a user-channel build, the compiler part runs first, exactly as
	## `tln upgrade roc`. A failure of it stops the run, and nothing is written. Then, when the names free packages, the package part runs on the build that the compiler part selected (`roc_held`): with `--dry-run` it
	## reads the planned texts of the compiler part in place of the files. The lines of the compiler part come first, then the lines of the package part, and `dry run: nothing was written` once at the end.
	## With `--json` the envelope is one: `data` is `{ compiler, packages }`.
	run! : Fx, Args => I32
	run! = |fx, args| match Upgrade.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok({ opts }) => {
			shown = Common.shown_fx(fx, args)
			got = Update.begin_toml!(shown, args)
			begun = got.map_ok(|g| g.start)
			scope = NightlyPlan.scope(opts.names)
			roc_part = scope.nightly == Free
			# Slice 243 (R-CH15): `tln upgrade roc` on `[toolchain] roc = "=<user id>"` runs the check loop over the builds of that channel and writes talon.toml.
			# Slice 301 (R-CH6, R-CH15, Design Q708): a fork pin `nightly-<name>-<date>-<sha>` in the header of the project file is a user pin too (the text of the file is from the search, no new call).
			# Slice 308 (Design Q718): bare `upgrade` and each name list with `roc` take this way too.
			held_user = match got {
				Ok(g) if roc_part => Upgrade.user_held({ toml: g.toml, source: g.source, file: g.start.project.file ?? "" })
				_ => Err(None)
			}
			# Slice 302 (R-PH8, R-CH15, Design Q709 ruling Q3): with no user pin, `upgrade roc` asks for the `roc` on `PATH` here (once: `Update.resolve_with!` gets the answer). A channel build there is a user pin
			# of the project when ranks 3 to 6 select nothing else (`RocUse.upgrade_user!` with `Path`, else `NotPath`). `ROC_TOOLCHAIN` (rank 2) keeps the nightly way.
			path_held = match (held_user, begun) {
				(Err(_), Ok(start)) if roc_part and Compiler.toolchain_of(start.env) == Ok(Err(Unset)) => {
					found = Install.compiler!(shown, start.roots, Ok(start.project), Bool.False)
					match found {
						Ok(c) if Channel.user_parts(c.id).is_ok() => Known(Ok(Path(c.id, found)), found)
						_ => Known(Err(None), found)
					}
				}
				_ => Ask
			}
			held_or = match (held_user, path_held) {
				(Ok(held), _) => Ok(held)
				(_, Known(Ok(held), _)) => Ok(held)
				_ => Err(None)
			}
			moves_packages = scope.who != None
			# Slice 308 (D5, all or nothing): before a package part, the compiler part writes nothing (`planned`). Its pin edits are written after the package part. The lines are printed as the run goes.
			ran = match (held_or, begun) {
				(Ok(held), Ok(start)) => {
					how = if (moves_packages) { dry_run: Bool.True, planned: Bool.True } else { dry_run: opts.dry_run, planned: Bool.False }
					match user_part!(shown, args, start, held, how) {
						Ok(NotPath) => Err(None)
						Ok(done) => Ok(done)
						Err(fail) => return Common.failed!(fx, args, fail)
					}
				}
				(Ok(_), Err(fail)) => return Common.failed!(fx, args, fail)
				_ => Err(None)
			}
			known = match path_held {
				Known(_, found) => Known(found)
				Ask => Ask
			}
			match (ran, begun) {
				(Ok(done), Ok(start)) => {
					if !moves_packages {
						print_user!(fx, shown, args, start.now, done)
						return 0
					}
					user_lines!(shown, start.now, done)
					pending = pending_of(done)
					# Slice 310 (Design Q718, R-CH15): the compiler part printed `nothing to change` (`Kept`). The package part prints nothing else when it changes nothing, so its own `nothing to change` is dropped: the line is printed once.
					once = match done {
						Kept(_) => { ..shown, out!: |text| if (text == "nothing to change\n") {} else shown.out!(text) }
						_ => shown
					}
					match Update.resolve_with!(overlay(once, RocUse.pending_texts(pending)), args, opts, start, { command: Upgrade, names: opts.names, fixed: [], fresh: Bool.False, roc_held: Bool.True }, known) {
						Ok(after) => {
							if !opts.dry_run {
								match RocUse.write_pending!(shown, pending) {
									Ok(_) => {}
									Err(fail) => return ShareHook.failed!(fx, args, fail)
								}
							}
							Update.lines!(shown, opts, after, args.json)
							if args.json {
								compiler = if (opts.dry_run) user_data(no_files(done)) else user_data(done)
								fx.out!(Out.json_ok({ command: args.typed, data: JsonDoc.Obj([("compiler", compiler), ("packages", Update.data(args, after))]) }))
							}
							ShareHook.send!(fx, after.ran, 0)
							0
						}
						Err(fail) => {
							# Slice 308 (D5, TW24 proposal): the compiler lines are on stdout already, so the last line says that the run wrote no pin and no package.
							code = ShareHook.failed!(fx, args, fail)
							fx.err!("nothing was written\n")
							code
						}
					}
				}
				_ => {
					result = match begun {
						Ok(start) => Update.resolve_with!(shown, args, opts, start, { command: Upgrade, names: opts.names, fixed: [], fresh: Bool.False, roc_held: Bool.False }, known)
						Err(fail) => Err(fail)
					}
					match result {
						Ok(done) => {
							Update.print!(fx, shown, args, opts, done)
							ShareHook.send!(fx, done.ran, 0)
							0
						}
						Err(fail) => ShareHook.failed!(fx, args, fail)
					}
				}
			}
		}
	}
}

UserDone : [NotPath, Newest(Str, { lines : List(Str), added : Bool, pending : RocUse.Pending, young : Try(Str, [None]) }), Kept({ note : Try(Str, [None]) }), Moved(RocUse.UserMove)]

# Slice 308 (Design Q718 D1, R-CH15 detail 2): the compiler part of a user-channel build. `Range`: a `>=<user id>` range does not move, so the result is `Kept` (`nothing to change`) with no call. Else `RocUse.upgrade_user!`.
user_part! : Fx, Args, { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Project }, [Key(Str), Header(Str), Range(Str), Path(Str, Try({ id : Str, path : Str }, [NoCompiler]))], { dry_run : Bool, planned : Bool } => Try(UserDone, Fail)
user_part! = |fx, args, start, held, run| match held {
	Range(_) => Ok(Kept({ note: Err(None) }))
	Key(id) => RocUse.upgrade_user!(fx, args, start, { held: Key(id), dry_run: run.dry_run, planned: run.planned })
	Header(tag) => RocUse.upgrade_user!(fx, args, start, { held: Header(tag), dry_run: run.dry_run, planned: run.planned })
	Path(id, found) => RocUse.upgrade_user!(fx, args, start, { held: Path(id, found), dry_run: run.dry_run, planned: run.planned })
}

# Slice 308 (D5): the pending pin edits of the compiler part.
pending_of : UserDone -> RocUse.Pending
pending_of = |done| match done {
	Moved(moved) => moved.pending
	Newest(_, moved) => moved.pending
	_ => { files: [], edited: [] }
}

# Slice 308 (D4): a dry run names no file in `data.files`.
no_files : UserDone -> UserDone
no_files = |done| match done {
	Moved(moved) => Moved({ ..moved, files: [] })
	_ => done
}

# Slice 308 (Design Q718 reading 1): the package part of a dry run resolves on the build that the compiler part selected. Its reads of the files that the compiler part would write give the planned texts. No plan: `fx`.
overlay : Fx, List({ path : Str, content : Str }) -> Fx
overlay = |fx, planned| if planned.is_empty() {
	fx
} else {
	{
		..fx,
		read_files!: |paths| fx.read_files!(paths).map2(
			paths,
			|got, path| match planned.find_first(|p| p.path == path) {
				Ok(p) => Ok(p.content)
				Err(_) => got
			},
		),
	}
}

# Slice 243 (R-CH15, TW24 proposal): the lines of `tln upgrade roc` on a user pin, then the envelope of `--json`. With `--json` the human text goes to stderr and stdout is the envelope; `data` is the `data` of `roc use`.
print_user! : Fx, Fx, Args, U64, UserDone => {}
print_user! = |fx, shown, args, now, done| {
	user_lines!(shown, now, done)
	match done {
		Moved(moved) if !moved.written => shown.out!("dry run: nothing was written\n")
		_ => {}
	}
	if args.json {
		match done {
			NotPath => {}
			_ => fx.out!(Out.json_ok({ command: args.typed, data: user_data(done) }))
		}
	}
}

# Slice 243 (R-CH15, TW24 proposal): the lines of `tln upgrade roc` on a user pin. `Newest`: `<id> is the newest`. `Kept`: `nothing to change`. A move: the root `talon.toml` and `  ~ [toolchain] roc: =<old> -> =<new>`
# (slice 301: the lines of a header move), then `resolved at <time>, <n> probes`. `print_user!` adds `dry run: nothing was written`; slice 308 prints it once, after the package part.
user_lines! : Fx, U64, UserDone => {}
user_lines! = |shown, now, done| match done {
	NotPath => {}
	Newest(id, moved) => {
		# Slice 309 (R-CH15, R-CH8): a young build hides a newer one, and the pin is newer than the newest admitted build: the line of `ManageUpdate.young_line`.
		shown.out!(moved.young ?? "${id} is the newest\n")
		# Slice 301 (Design Q708): an old key moves to the header also with no newer build.
		for line in moved.lines {
			shown.out!(line)
		}
	}
	Kept(_) => {
		# As `upgrade roc` when no later nightly works (ur5-optional): the note, `nothing to change`, exit 0.
		shown.out!("nothing to change\n")
	}
	Moved(moved) => {
		match moved.skipped {
			Ok(text) => shown.out!("note: ${text}\n")
			Err(None) => {}
		}
		match moved.lines {
			# Slice 301 (R-CH14, R-CH15): a header pin of a user channel: the lines of the header move.
			Ok(lines) => {
				for line in lines {
					shown.out!(line)
				}
			}
			Err(None) => {
				shown.out!("${moved.file}\n")
				shown.out!("  ~ [toolchain] roc: ${moved.old} -> =${moved.id}\n")
			}
		}
		shown.out!("${Report.resolved_line({ at: Clock.format_utc(now), log: Err(None), probes: moved.probes })}\n")
	}
}

# Slice 243 (R-CH15): the `data` of `--json` of the compiler part. Slice 299 (R-PD19): `header_added`. Slice 308 (D4): `files` are the files that the run wrote, with their previous pin texts (`RocUse.UserMove.files`).
user_data : UserDone -> JsonDoc
user_data = |done| match done {
	NotPath => JsonDoc.Null
	Newest(id, moved) => JsonDoc.Obj([("id", JsonDoc.Text(id)), ("changed", JsonDoc.Flag(!moved.lines.is_empty())), ("header_added", JsonDoc.Flag(moved.added))])
	Kept(_) => JsonDoc.Obj([("changed", JsonDoc.Flag(Bool.False)), ("header_added", JsonDoc.Flag(Bool.False)), ("notes", JsonDoc.Arr([]))])
	Moved(moved) => ManageUse.use_data_header({ id: moved.id, files: moved.files, probes: moved.probes, downloads: moved.downloads, built: moved.built, notes: moved.notes }, moved.added)
}
