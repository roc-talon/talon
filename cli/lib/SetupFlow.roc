import Args
import BinRecord
import BuildSkip
import Clock
import Common
import Compiler
import ConfigToml
import Consent
import Exit
import Fail
import FirstRunFlow
import Fx
import Help
import Launch
import Link
import Mode
import Out
import Prompt
import RocInstall
import Roots
import Setup
import SetupIo
import SetupText
import TalonUpdate
import Temp
import Text
import ToolsJson

## The command code (part C) of `tln setup` (slice 027, CLI 6.7). The pure decisions are in `Setup`, the texts are in `SetupText`, the effects of the files are in `SetupIo`.
##
## The calls of `SetupFlow.run!`, in order (the L2 cases `setup/st1-flow` and `setup/st2-copy-fallback` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Setup.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call). With `--check` (slice 287) the command is `check!` only (its doc comment has the calls), and steps 2 to 12 do not run. | R-CM18, R-FL12, R-IS6 |
## | 2 | `env_all!`, `Roots.from_env`, `platform!`. `Setup.bin_dir`. `Setup.names` needs the tools of step 3. | R-LY8 |
## | 3 | `read_files!` of `tools.json` (a missing file is no tool). `Setup.tool_names`. `ToolsJson.talon` on the same text: no entry is missing, an entry that is not readable is a failure (exit 19, R-TF3). | R-ST1, R-ST11, R-IS6 |
## | 4 | One `list_dirs!` call with 2 dirs: `<data bin>`, then `<bin>` (a missing dir is empty). | R-ST7 |
## | 5 | `sha256_file!` of each source that the listing of `<data bin>` has, once for each distinct source, in the order of `Setup.names`. Then `sha256_file!` of each entry that the listing of `<bin>` has as a file, in the order of `Setup.names`. `Setup.judge` for each entry. The entry `tln` with no source is a failure of kind `Environment` (question Q2). | R-ST11, R-ST6 |
## | 6 | `path_roc!`. `Setup.shadow`: the warning of R-ST3. A foreign `tln` or tool entry gets a warning, nothing is changed (R-ST6). | R-ST3, R-ST6 |
## | 7 | The `PATH` step. `GITHUB_PATH` is set: `OnPath` when `Setup.on_path`, else `read_files!` of that file and `Setup.github_edit`. Else (slice 275) one `read_files!` of all `Setup.candidates` (also when the dir is on `PATH`: R-ST17 looks for the marker), `Setup.target_files` (by `SHELL`, `ZDOTDIR` and the files that exist) and `Setup.path_plan`. `Pending` needs the prompt of step 9. A shell that Talon does not know gets `.profile` and the note of Q655-h. | R-ST4, R-ST17, R-ST18 |
## | 8 | The completions, only when `SHELL` is bash, zsh or fish: `read_files!` of `Setup.completion_path`, then `Setup.completion` (`Keep` when the file has the same text). | R-ST5 |
## | 9 | The prompts, before any write and before any lock (R-CC3 point 5). Slice 293 (Design Q694): one `tty!` call when the mode needs it and a person may be asked (an item with no flag and no `--yes`, or the share question: `FirstRunFlow.wanted`). An item that a flag, `--yes` or no person answers gets its own prompt value and answer line, the `roc` item first (`Consent.setup_replace_roc`, the flag `--replace-roc` is `Ok(Yes)`), then the profile item (`Consent.setup_modify_path`, the flag `--no-modify-path` is `Ok(No)`). The other items are in one prompt, `Consent.setup_items` (R-NI14). A `roc` that stays prints the note of R-ST2 on stderr. Then, with a person, the share question (`FirstRunFlow.setup_ask!`, R-SH11, R-NI16). | R-NI14, R-ST2, R-ST4, R-SH11 |
## | 10a | The entry `talon` (slices 052 and 063), first write of step 10, only when `BuildSkip.target` knows the machine. First `TalonUpdate.setup_entry` decides on the facts of step 3 (no clock needed): `Keep` (the entry has the version and the sha256 of the running `tln`) gives no call and no line. `Put` (missing, or it differs): `Clock.now!`, then `Fx.locked!` on `Roots.item(ToolsJson)`: `read_files!` again, `setup_entry` again on that text (the sha256 is the one of step 5), one `write_atomic!` of `ToolsJson.put_talon`. | R-IS6, R-S4, R-CC1, R-CC6 |
## | 10b | Slice 078 (R-T4, R-ST11, R-ST9), after the last entry and the move of `roc`, when at least one entry was made: `Fx.locked!` on `tools.json`: `read_files!`, `BinRecord.record_all` (the name of each made entry, the sha256 of its source), one `write_atomic!` only when the text changes. | R-T4, R-ST11, R-CC6 |
## | 10 | The writes. `make_dirs!` of `<bin>` when an entry is made. `Yes` for the `roc` item (R-ST2): `rename!` of `<bin>/roc` to `<bin>/roc.old`, then `link-system` (step 11). Each entry to make, in the order of `Setup.names`: `random!`, `hard_link!` to the temp name `<bin>/<entry>.<hex>.tmp`, else `copy_file!` to it, then `rename!` to `<bin>/<entry>` (R-CC1, R-ST7). The `PATH` files: one `write_atomic!` with all of them. The completion: `write_atomic!`. | R-ST7, R-ST2, R-ST4, R-ST5 |
## | 11 | `link-system` (R-ST2, R-LK4): `Clock.now!`, then `Fx.locked!` on the item `<cache>/toolchains/link-system`, in the lock `Launch.toolchains!` (one `list_dirs!`). An item that exists is kept. Else `random!`, `write_atomic!` of `<item>.<hex>.tmp/.talon.json` (`Link.meta` with the path `<bin>/roc.old`), `rename!` of the temp dir. | R-ST2, R-LK4 |
## | 12 | The output: first the line `TalonUpdate.recorded_text` when step 10a wrote the entry, then the lines of the slice file section 6 on stdout (`Common.shown_fx`), or with `--json` the envelope with `data` on stdout and the lines on stderr. | R-OUT2, R-J3 |
SetupFlow :: [].{

	## Steps 1 to 12.
	run! : Fx, Args => I32
	run! = |fx, args| match Setup.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(plan) if plan.check => check!(fx, args)
		Ok(plan) => match flow!(fx, args, plan) {
			Ok(result) => {
				print!(fx, args, result)
				# R-ST20 (slice 291): the last block on stderr, after a good setup, not with `--quiet` or `--json`.
				if (!args.quiet and !args.json) fx.err!(result.hint)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}
}

# `tln setup --check` (slice 287, R-IS6, Design Q681, Q687, Q688): `env_all!`, `Roots.of_run!`, one `read_files!` of `tools.json`, `share.json` and `projects.json`, then `db_user_version!` of `compat.db`.
# No lock, no write, no prompt. `Setup.findings` decides. Each fault is one stderr line `tln: error[<kind>]: <message>`, in the order of the files; the exit code is `Setup.check_exit`.
# With `--json` (R-J2): the same stderr lines, and the envelope on stdout (`Setup.check_fail` or `Setup.check_data`).
# A `compat.db` that exists with `user_version` 0 (no schema yet) is `missing` in the `--json` data: `db_user_version!` gives 0 for it and for a missing file alike (accepted, slice 287).
check! : Fx, Args => I32
check! = |fx, args| {
	env = fx.env_all!()
	match Roots.of_run!(fx, env) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(roots) => {
			paths = [Roots.item(roots, ToolsJson), Roots.item(roots, ShareJson), Roots.item(roots, ProjectsJson)]
			reads = fx.read_files!(paths)
			read_of = |i| {
				path = paths.get(i) ?? ""
				{ path, text: reads.get(i) ?? Err(Other("no result")) }
			}
			db = Roots.item(roots, CompatDb)
			found = Setup.findings({ tools: read_of(0), share: read_of(1), projects: read_of(2), db: { path: db, version: fx.db_user_version!(db) } })
			faults = found.keep_oks(
				|finding| match finding.state {
					Fault(fault) => Ok(fault.fail)
					_ => Err(None)
				},
			)
			for fail in faults {
				fx.err!("${fail.line()}\n")
			}
			if args.json {
				match Setup.check_fail(found) {
					Ok(fail) => fx.out!(Out.json_fail({ command: args.typed, fail }))
					Err(None) => fx.out!(Out.json_ok({ command: args.typed, data: Setup.check_data(found) }))
				}
			}
			Setup.check_exit(faults)
		}
	}
}

# One entry with the verdict of `Setup.judge` (step 5).
Row : { entry : Setup.Entry, verdict : [NoSource, Make, Keep, Repair, Foreign], source_sha : Str }

# What steps 2 to 5 found.
Facts : { env : List((Str, Str)), os : Setup.Os, roots : Roots, bin : Str, data_bin : Str, home : Str, rows : List(Row), bin_names : List(Str), talon : Try(ToolsJson.Talon, [None]), target : Try(Str, [Unknown]) }

# Steps 7 and 8: what is still to write. `Pending` has each file, its new text and the line for the declined text (Windows: one item, the user `Path`). `no_shell` is the line of the note of an unknown shell (Q655-h).
PathPlan : { plan : [OnPath, Present, Pending(List({ path : Str, content : Str, line : Str }))], no_shell : Try(Str, [Known]) }

CompletionPlan : [Present, None, Pending({ path : Str, content : Str })]

# The result of the prompts (step 9).
Answers : { replace : Bool, modify : Bool }

# Steps 2 to 11.
flow! : Fx, Args, Setup.Plan => Try({ done : SetupText.Done, lead : List(Str), hint : Str }, Fail)
flow! = |fx, args, plan| {
	facts = gather!(fx)?
	warn!(fx, facts)
	path = path_step!(fx, facts)?
	completion = completion_step!(fx, facts)?
	answers = ask!(fx, args, plan, { facts, path })?
	lead = record_talon!(fx, facts)?
	forms = write_entries!(fx, facts, answers.replace)?
	record_bin!(fx, facts, forms)?
	if answers.modify {
		match path.plan {
			Pending(files) => write_path!(fx, facts, files)?
			_ => {}
		}
	}
	match completion {
		Pending(pending) => SetupIo.write_file!(fx, pending.path, pending.content)?
		_ => {}
	}
	chosen = default_step!(fx, args, facts)?
	done = {
		bin: facts.bin,
		roc: roc_path(facts),
		old: old_path(facts),
		entries: facts.rows.map(|row| { name: row.entry.entry, act: act_of(row, forms) }),
		moved: answers.replace,
		path: match path.plan {
			OnPath => OnPath
			Present => Present
			Pending(files) => if (answers.modify) Added({ files: files.map(|file| file.path) }) else Declined({ files: files.map(|file| { path: file.path, line: file.line }) })
		},
		no_shell: path.no_shell,
		completion: match completion {
			Pending(pending) => Written(pending.path)
			Present => Present
			None => None
		},
		default: chosen,
	}
	hint = Setup.end_hint({ os: facts.os, shell: Setup.shell_of(SetupText.var_of(facts.env, "SHELL")), on_path: Setup.on_path_in({ os: facts.os, env: facts.env, dir: facts.bin }), bin: facts.bin })
	Ok({ done, lead, hint })
}

# Step 13 (R-ST16, slice 072a), after the writes: the first default compiler. The calls, in order (the L2 case `setup/st8-first-default` fixes them):
#
# | # | Does | Rule |
# | --- | --- | --- |
# | 13a | `RocInstall.read_config!`: one `read_files!` of `config.toml` (a missing file is the empty text). `default-roc` is set: `Kept(id)`, no more call, no line. | R-ST16 |
# | 13a2 | Not set (slice 080, R-ST16, R-SO24): `Launch.toolchains!` (one `list_dirs!`), `Launch.newest_times!` (slice 269c3: one `read_files!` only for 2 nightlies of one day) and `Compiler.newest_installed`. `Ok(id)`: `RocInstall.first_default!`, the result is `Repaired(id)`. No download. `Err(None)`: step 13b. | R-ST16 |
# | 13b | Not set and nothing installed: `RocInstall.latest!` with `args.offline` (the calls of its doc). `Unread(why)`: one line on stderr, `SetupText.unread_note(why)` (no `--quiet` hides it), the result is `Unread(why)`, setup does not fail. | R-ST16, R-CV1 |
# | 13c | `Ok(id)`: `RocInstall.first_default!` (the lock of `config.toml`, two reads, `write_atomic!`, unlock: as `tln roc install`). The result is `Set(id)`. No download, no `spawn_all!`, no toolchains dir. | R-ST16, R-SO15 |
default_step! : Fx, Args, Facts => Try(SetupText.Default, Fail)
default_step! = |fx, args, facts| {
	config = RocInstall.read_config!(fx, facts.roots)?
	match config.default_roc {
		Ok(id) => Ok(Kept(id))
		Err(Unset) => {
			installed = Launch.toolchains!(fx, facts.roots)
			# Slice 269c3 (B12, R-ST16, Q269c3-3 (a)): the times only for 2 installed nightlies of one day.
			match Compiler.newest_installed({ installed, times: Launch.newest_times!(fx, facts.roots, installed) }) {
				Ok(id) => {
					_ = RocInstall.first_default!(fx, facts.roots, id)?
					Ok(Repaired(id))
				}
				Err(None) => latest_default!(fx, args, facts, config)
			}
		}
	}
}

# Step 13b and 13c: nothing is installed, so the latest compiler of the channel is the first default (no download).
latest_default! : Fx, Args, Facts, ConfigToml.Config => Try(SetupText.Default, Fail)
latest_default! = |fx, args, facts, config| match RocInstall.latest!(fx, { env: facts.env, offline: args.offline, config })? {
	Err(Unread(why)) => {
		fx.err!(SetupText.unread_note(why))
		Ok(Unread(why))
	}
	Ok(latest) => {
		# R-C16 (slice 084): the note of a young compiler that only a pattern kept, before the default is written.
		RocInstall.print_note!(fx, args.quiet, latest.note)
		# Slice 269d2 (RQ6 (c), Q651 (F)): a nightly while the list has a release.
		RocInstall.print_note!(fx, args.quiet, latest.start)
		# Slice 338 (R-ST16, R-SO14, R-C7, Q742): the note of the newer compilers that `min-release-age` hides from the latest one.
		RocInstall.print_note!(fx, args.quiet, latest.hidden)
		match RocInstall.first_default!(fx, facts.roots, latest.id)? {
			Set => Ok(Set(latest.id))
			Kept => Ok(Kept(latest.id))
		}
	}
}

# Step 10b (slice 078): the record of the entries that were made, in the lock of `tools.json`. The file is read again (R-CC6). A missing file or the same text gives no write.
record_bin! : Fx, Facts, List((Str, [HardLink, Copy])) => Try({}, Fail)
record_bin! = |fx, facts, forms| {
	made = facts.rows.keep_if(|row| forms.any(|(name, _)| name == row.entry.entry)).map(|row| { entry: row.entry.entry, sha256: row.source_sha })
	if (made.is_empty()) return Ok({})
	path = Roots.item(facts.roots, ToolsJson)
	fx.locked!(
		path,
		|| {
			text = SetupIo.read_text!(fx, path)?
			after = BinRecord.record_all({ path, text, made })?
			if (text == Ok(after) or text == Err(NotFound)) Ok({}) else SetupIo.write_file!(fx, path, after)
		},
	)
}

# Step 10a (R-IS6, R-S4): the entry `talon`, when it is missing or differs from the running `tln`. The result is the line of the output (none when the entry stays). A machine that `BuildSkip.target` does not know gets no entry (D11, and a differing entry stays: slice 063 Q-1).
record_talon! : Fx, Facts => Try(List(Str), Fail)
record_talon! = |fx, facts| match facts.target {
	Ok(target) => match decide_talon(facts, { have: facts.talon, target, now: 0 }) {
		Keep => Ok([])
		Put(_) => {
			now = Clock.now!(fx, facts.env)?
			fx.locked!(Roots.item(facts.roots, ToolsJson), || put_talon!(fx, facts, { target, now }))
		}
	}
	Err(_) => Ok([])
}

# The decision of `TalonUpdate.setup_entry` for the entry `have` (the sha256 is the one of step 5).
decide_talon : Facts, { have : Try(ToolsJson.Talon, [None]), target : Str, now : U64 } -> [Keep, Put(ToolsJson.Talon)]
decide_talon = |facts, run| {
	sha256 = match facts.rows.first() {
		Ok(row) => row.source_sha
		Err(_) => ""
	}
	TalonUpdate.setup_entry({ have: run.have, version: Help.version, os: facts.os, target: run.target, sha256, now: run.now })
}

# In the lock: the file is read again (R-CC6) and the entry is decided on that text.
put_talon! : Fx, Facts, { target : Str, now : U64 } => Try(List(Str), Fail)
put_talon! = |fx, facts, run| {
	path = Roots.item(facts.roots, ToolsJson)
	text = SetupIo.read_text!(fx, path)?
	have = ToolsJson.talon_repair({ path, text })?
	match decide_talon(facts, { have, target: run.target, now: run.now }) {
		Keep => Ok([])
		Put(talon) => {
			SetupIo.write_file!(fx, path, ToolsJson.put_talon({ path, text, talon })?)?
			Ok([TalonUpdate.recorded_text({ version: Help.version, path })])
		}
	}
}

roc_path : Facts -> Str
roc_path = |facts| Text.join(facts.bin, exe_name(facts.os, "roc"))

old_path : Facts -> Str
old_path = |facts| Text.join(facts.bin, Setup.old_roc(facts.os))

exe_name : Setup.Os, Str -> Str
exe_name = |os, name| if (os == Windows) "${name}.exe" else name

# What happened to the entry of `row`: made (it is in `forms`), kept, or skipped.
act_of : Row, List((Str, [HardLink, Copy])) -> SetupText.Act
act_of = |row, forms| match forms.find_first(|(name, _)| name == row.entry.entry) {
	Ok((_, form)) => Made(form)
	Err(_) => if (row.verdict == Keep) Kept else Skipped
}

# Steps 2 to 5: the facts of the run. A missing `tln` file is a failure (question Q2).
gather! : Fx => Try(Facts, Fail)
gather! = |fx| {
	env = fx.env_all!()
	machine = fx.platform!()
	roots = Roots.of_run!(fx, env)?
	bin = Setup.bin_dir({ os: machine.os, env })?
	data_bin = Roots.item(roots, Bin)
	tools_file = Roots.item(roots, ToolsJson)
	text = SetupIo.read_text!(fx, tools_file)?
	tools = match text {
		Ok(content) => Setup.tool_names({ path: tools_file, text: content })?
		Err(NotFound) => []
	}
	talon = ToolsJson.talon_repair({ path: tools_file, text })?
	names = Setup.names({ os: machine.os, tools })
	listed = SetupIo.listings!(fx, { data_bin, bin })?
	recorded = BinRecord.read({ path: tools_file, text })?
	rows = judged!(fx, { names, bin, data_bin, listed, recorded })?
	match rows.first() {
		Ok(first) => if first.verdict == NoSource {
			return Err(Fail.new(Environment, "${Text.join(data_bin, first.entry.source)} is missing. Install Talon with its install script."))
		}
		Err(_) => {}
	}
	Ok({ env, os: machine.os, roots, bin, data_bin, home: SetupText.var_of(env, "HOME"), rows, bin_names: listed.bin.map(|e| e.name), talon, target: BuildSkip.target(machine) })
}

# Step 5: the sha256 of each source (once for each distinct one), then of each entry in `<bin>` that is a file. `Setup.judge` for each entry.
judged! : Fx, { names : List(Setup.Entry), bin : Str, data_bin : Str, listed : SetupIo.Listed, recorded : List((Str, Str)) } => Try(List(Row), Fail)
judged! = |fx, run| {
	var $shas = []
	for entry in run.names {
		if run.listed.data.contains(entry.source) and !$shas.any(|(name, _)| name == entry.source) {
			path = Text.join(run.data_bin, entry.source)
			match fx.sha256_file!(path) {
				Ok(sha) => {
					$shas = $shas.append((entry.source, sha))
				}
				Err(NotFound) => {}
				Err(err) => return Err(Fail.new(Environment, "cannot read ${path}: ${Str.inspect(err)}"))
			}
		}
	}
	var $rows = []
	for entry in run.names {
		source = match $shas.find_first(|(name, _)| name == entry.source) {
			Ok((_, sha)) => Sha(sha)
			Err(_) => Missing
		}
		have = SetupIo.have_of!(fx, run.bin, run.listed.bin, entry.entry)
		source_sha = match source {
			Sha(sha) => sha
			Missing => ""
		}
		recorded = match run.recorded.find_first(|(name, _)| name == entry.entry.drop_suffix(".exe")) {
			Ok((_, sha)) => Ok(sha)
			Err(_) => Err(None)
		}
		$rows = $rows.append({ entry, verdict: Setup.judge_bin({ source, recorded, have }), source_sha })
	}
	Ok($rows)
}

# Step 6: the warnings on stderr (R-ST6, R-ST3, D13). `--quiet` does not hide them (D11). The foreign `roc` is the prompt of step 9.
warn! : Fx, Facts => {}
warn! = |fx, facts| {
	found = fx.path_roc!().found.map(|file| file.path)
	for row in facts.rows {
		match row.verdict {
			Foreign => {
				if row.entry.entry != exe_name(facts.os, "roc") {
					fx.err!("warning: ${Text.join(facts.bin, row.entry.entry)} is not a Talon file, so tln setup left it as it is.\n")
				}
			}
			NoSource => fx.err!("warning: ${Text.join(facts.data_bin, row.entry.source)} is missing, so tln setup made no entry for ${row.entry.entry}.\n")
			_ => {}
		}
	}
	if facts.os != Windows {
		match Setup.shadow({ path: SetupText.var_of(facts.env, "PATH"), dir: facts.bin, found }) {
			Ok(file) => fx.err!("warning: ${file} comes before ${facts.bin} on PATH, so it runs in place of the roc launcher. Talon changes nothing there.\n")
			Err(None) => {}
		}
	}
}

# Step 7: the `PATH` step (R-ST4, R-ST17, R-ST18). Windows has no file to read: the user `Path` is changed by a child.
path_step! : Fx, Facts => Try(PathPlan, Fail)
path_step! = |fx, facts| {
	known = Err(Known)
	if (facts.os == Windows) return Ok({ plan: Pending([{ path: "the user Path", content: "", line: "" }]), no_shell: known })
	on_path = Setup.on_path({ path: SetupText.var_of(facts.env, "PATH"), dir: facts.bin })
	github = SetupText.var_of(facts.env, "GITHUB_PATH")
	if !github.is_empty() {
		if (on_path) return Ok({ plan: OnPath, no_shell: known })
		existing = SetupIo.read_text!(fx, github)?
		return match Setup.github_edit({ dir: facts.bin, existing }) {
			Keep => Ok({ plan: Present, no_shell: known })
			Write(content) => Ok({ plan: Pending([{ path: github, content, line: facts.bin }]), no_shell: known })
		}
	}
	shell = Setup.shell_of(SetupText.var_of(facts.env, "SHELL"))
	zdotdir = SetupText.var_of(facts.env, "ZDOTDIR")
	paths = Setup.candidates({ home: facts.home, zdotdir })
	files = read_all!(fx, paths)?
	exists = files.keep_oks(|(path, read)| read.map_ok(|_| path))
	target_files = Setup.target_files({ home: facts.home, zdotdir, shell, exists })
	plan = match Setup.path_plan({ on_path, dir: facts.bin, target_files, files }) {
		OnPath => OnPath
		Present => Present
		Pending(writes) => Pending(
			writes.map(
				|file| {
					form = match target_files.find_first(|target| target.path == file.path) {
						Ok(target) => target.form
						Err(_) => Sh
					}
					{ path: file.path, content: file.content, line: Setup.path_line({ form, dir: facts.bin }) }
				},
			),
		)
	}
	no_shell = match shell {
		Err(Unknown) => Ok(Setup.path_line({ form: Sh, dir: facts.bin }))
		Ok(_) => known
	}
	Ok({ plan, no_shell })
}

# One `read_files!` of `paths`: each path with its text, or `Err(NotFound)`. Another error is a failure.
read_all! : Fx, List(Str) => Try(List((Str, Try(Str, [NotFound]))), Fail)
read_all! = |fx, paths| {
	var $files = []
	for each in paths.map2(fx.read_files!(paths), |path, read| (path, read)) {
		(path, read) = each
		match read {
			Ok(text) => {
				$files = $files.append((path, Ok(text)))
			}
			Err(NotFound) => {
				$files = $files.append((path, Err(NotFound)))
			}
			Err(Denied) => return Err(Fail.new(Environment, "cannot read ${path}: permission denied"))
			Err(Other(text)) => return Err(Fail.new(Environment, "cannot read ${path}: ${text}"))
		}
	}
	Ok($files)
}

# Step 8: the completion file of the shell (R-ST5). The sh family and an unknown shell get none.
completion_step! : Fx, Facts => Try(CompletionPlan, Fail)
completion_step! = |fx, facts| {
	if (facts.os == Windows) return Ok(None)
	shell = match Setup.shell_of(SetupText.var_of(facts.env, "SHELL")) {
		Ok(Bash) => Bash
		Ok(Zsh) => Zsh
		Ok(Fish) => Fish
		_ => return Ok(None)
	}
	path = Setup.completion_path({ home: facts.home, shell })
	want = Setup.completion(shell)
	match SetupIo.read_text!(fx, path)? {
		Ok(text) if text == want => Ok(Present)
		_ => Ok(Pending({ path, content: want }))
	}
}

# Step 9: the prompts (slice 293, R-NI14): one prompt for the open items, the answer lines of the others, then the share question with a person (R-SH11). All come before the first write (D5).
ask! : Fx, Args, Setup.Plan, { facts : Facts, path : PathPlan } => Try(Answers, Fail)
ask! = |fx, args, plan, run| {
	facts = run.facts
	from_env = Mode.from_env({ env: Dict.from_list(facts.env), json: args.json })
	roc_foreign = facts.rows.any(|row| row.entry.entry == exe_name(facts.os, "roc") and row.verdict == Foreign)
	roc_flag = if (plan.replace_roc) Ok(Yes) else Err(NoFlag)
	path_files : Try(List(Str), [None])
	path_files = match run.path.plan {
		Pending(files) => Ok(files.map(|file| file.path))
		_ => Err(None)
	}
	path_flag = if (plan.no_modify_path) Ok(No) else Err(NoFlag)
	# The items that a person may answer: no answer flag and no `--yes` (R-NI14, R-NM10).
	open_roc = roc_foreign and roc_flag.is_err() and !args.yes
	open_path = path_files.is_ok() and path_flag.is_err() and !args.yes
	share = FirstRunFlow.wanted(args, facts.env)
	roc_alone! = |mode| {
		answer = Prompt.ask!(fx, Consent.setup_replace_roc({ path: roc_path(facts), old: old_path(facts) }), { mode, yes: args.yes, quiet: args.quiet, flag: roc_flag })?.answer
		if answer == Yes {
			conflict(facts)?
		} else {
			declined_roc!(fx, facts)
		}
		Ok(answer == Yes)
	}
	# An item that a flag or `--yes` answers keeps its own prompt value and its answer line (R-NM6), before any `tty!` call. The roc item first, then the profile item (the order of the answer lines). A `roc.old` that exists stops the run here (R-ST2).
	roc_early = if (roc_foreign and !open_roc) Ok(roc_alone!(from_env)?) else Err(None)
	# R-HF1: one `tty!` call, only when a person may be asked (an open item or the share question).
	mode = if (from_env == NeedsTty and (open_roc or open_path or share)) Mode.with_tty(from_env, fx.tty!()) else from_env
	person = mode == Interactive
	# With no person, an open item gets its answer line too.
	roc_alone = if (open_roc and !person) Ok(roc_alone!(mode)?) else roc_early
	path_alone = match path_files {
		Ok(files) if !(open_path and person) => Ok(Prompt.ask!(fx, Consent.setup_modify_path({ dir: facts.bin, files }), { mode, yes: args.yes, quiet: args.quiet, flag: path_flag })?.answer == Yes)
		_ => Err(None)
	}
	# R-NI14 (Design Q694): one prompt for the open items, the profile item first. No item: no prompt.
	list_path = open_path and person
	list_roc = open_roc and person
	listed_path = if (list_path) path_files.map_ok(|files| { dir: facts.bin, files }) else Err(None)
	listed_roc = if (list_roc) Ok({ path: roc_path(facts), old: old_path(facts) }) else Err(None)
	together = if list_path or list_roc {
		Prompt.ask!(fx, Consent.setup_items({ path: listed_path, roc: listed_roc }), { mode, yes: args.yes, quiet: args.quiet, flag: Err(NoFlag) })?.answer == Yes
	} else {
		Bool.False
	}
	replace = match roc_alone {
		Ok(answer) => answer
		Err(None) => list_roc and together
	}
	if list_roc and !together {
		declined_roc!(fx, facts)
	}
	if list_roc and together {
		conflict(facts)?
	}
	modify = match path_alone {
		Ok(answer) => answer
		Err(None) => list_path and together
	}
	# R-SH11, R-NI16 (slice 293): with a person, the share question comes after the setup prompt and before the writes.
	if share and person {
		FirstRunFlow.setup_ask!(fx, args, facts.env)?
	}
	Ok({ replace, modify })
}

# R-ST2: a `roc.old` that exists stops a move of `roc` (exit 17), before any write.
conflict : Facts -> Try({}, Fail)
conflict = |facts| if facts.bin_names.contains(Setup.old_roc(facts.os)) {
	Err(Fail.new(Conflict, "${old_path(facts)} exists. Talon does not replace it. Move it away, then run tln setup --replace-roc again."))
} else {
	Ok({})
}

# R-ST2: the note of a `roc` that Talon did not write and that stays.
declined_roc! : Fx, Facts => {}
declined_roc! = |fx, facts| fx.err!("note: ${roc_path(facts)} is not a Talon file, so no roc launcher was installed. To replace it, run: tln setup --replace-roc\n")

# Step 10: the entries. `make_dirs!` of `<bin>` when an entry is made. A replaced `roc` moves first (D15). Each entry is made in the order of `Setup.names`.
write_entries! : Fx, Facts, Bool => Try(List((Str, [HardLink, Copy])), Fail)
write_entries! = |fx, facts, replace| {
	roc = exe_name(facts.os, "roc")
	todo = facts.rows.keep_if(|row| row.verdict == Make or row.verdict == Repair or (replace and row.entry.entry == roc))
	if !todo.is_empty() {
		match fx.make_dirs!([facts.bin]) {
			Ok(_) => {}
			Err(err) => return Err(Fail.new(Environment, "cannot make ${facts.bin}: ${Str.inspect(err)}"))
		}
	}
	if replace {
		move_roc!(fx, facts)?
	}
	var $forms = []
	for row in todo {
		form = make_entry!(fx, facts, row.entry)?
		$forms = $forms.append((row.entry.entry, form))
	}
	Ok($forms)
}

# R-ST2: `roc` goes to `roc.old`, then it is the compiler `link-system`.
move_roc! : Fx, Facts => Try({}, Fail)
move_roc! = |fx, facts| {
	match fx.rename!({ from: roc_path(facts), to: old_path(facts) }) {
		Ok(_) => {}
		Err(err) => return Err(Fail.new(Environment, "cannot move ${roc_path(facts)} to ${old_path(facts)}: ${Str.inspect(err)}"))
	}
	now = Clock.now!(fx, facts.env)?
	item = Roots.item(facts.roots, Toolchain("link-system"))
	fx.locked!(item, || link_item!(fx, facts, { item, now }))
}

# R-ST2, R-LK4, D6: in the lock, `link-system` is made when it is not there. One that exists stays as it is.
link_item! : Fx, Facts, { item : Str, now : U64 } => Try({}, Fail)
link_item! = |fx, facts, run| {
	if Launch.toolchains!(fx, facts.roots).contains("link-system") {
		return Ok({})
	}
	temp = Temp.name({ target: run.item, hex: Temp.hex(fx.random!()) })
	meta = Link.meta({ id: "link-system", kind: Link, path: old_path(facts), now: run.now })
	match fx.write_atomic!([{ path: Text.join(temp, ".talon.json"), content: meta }]) {
		Ok(_) => {}
		Err(failure) => return Err(SetupIo.dropped!(fx, temp, "cannot write ${failure.path}: ${Str.inspect(failure.err)}"))
	}
	match fx.rename!({ from: temp, to: run.item }) {
		Ok(_) => Ok({})
		Err(err) => Err(SetupIo.dropped!(fx, temp, "cannot make ${run.item}: ${Str.inspect(err)}"))
	}
}

# R-ST7, R-CC1: a hard link to a temp name, else a copy, then a rename.
make_entry! : Fx, Facts, Setup.Entry => Try([HardLink, Copy], Fail)
make_entry! = |fx, facts, entry| {
	target = Text.join(facts.bin, entry.entry)
	from = Text.join(facts.data_bin, entry.source)
	temp = Temp.name({ target, hex: Temp.hex(fx.random!()) })
	form = match fx.hard_link!({ from, to: temp }) {
		Ok(_) => HardLink
		Err(_) => match fx.copy_file!({ from, to: temp }) {
			Ok(_) => Copy
			Err(err) => return Err(SetupIo.dropped!(fx, temp, "cannot make ${target}: ${Str.inspect(err)}"))
		}
	}
	match fx.rename!({ from: temp, to: target }) {
		Ok(_) => Ok(form)
		Err(err) => Err(SetupIo.dropped!(fx, temp, "cannot make ${target}: ${Str.inspect(err)}"))
	}
}

# The `PATH` change. Windows runs the child of `Setup.windows_path` (R-HF11), other systems write the profile files (one `write_atomic!` with all of them) or the file of `GITHUB_PATH`.
write_path! : Fx, Facts, List({ path : Str, content : Str, line : Str }) => Try({}, Fail)
write_path! = |fx, facts, files| if facts.os == Windows {
	command = Setup.windows_path({ dir: facts.bin, op: Add })
	match fx.exec!({ argv: command.argv, env: command.env }) {
		Ok(ended) => {
			code = Exit.of_child(ended)
			if (code == 0) Ok({}) else Err(Fail.new(Environment, "the change of the user Path failed (exit code ${code.to_str()})"))
		}
		Err(NotStarted(text)) => Err(Fail.new(Environment, "cannot start powershell: ${text}"))
	}
} else {
	match fx.write_atomic!(files.map(|file| { path: file.path, content: file.content })) {
		Ok(_) => Ok({})
		Err(failure) => Err(Fail.new(Environment, "cannot write ${failure.path}: ${Str.inspect(failure.err)}"))
	}
}

# Step 12: the lines on stdout, or with `--json` the lines on stderr and the envelope on stdout (`--quiet` hides the lines).
print! : Fx, Args, { done : SetupText.Done, lead : List(Str), hint : Str } => {}
print! = |fx, args, result| {
	done = result.done
	shown = Common.shown_fx(fx, args)
	for line in result.lead {
		shown.out!("${line}\n")
	}
	for line in SetupText.report(done) {
		shown.out!(line)
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: SetupText.data(done) }))
	}
}
