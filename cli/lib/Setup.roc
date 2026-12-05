import Args
import Db
import Fail
import JsonDoc
import Projects
import SetupText
import ShareJson
import TalonFile
import ToolsJson
import Text

## `tln setup` (slice 027, CLI 6.7: R-CM18, R-ST1 to R-ST15, R-NI13, R-NI14, R-LY8, R-LY9; Design 6.2: R-HF7, R-HF11). Part A (pure decisions) is here, and part C (the command code) is `SetupFlow.run!`.
## The contract is in the doc comments (tables). Texts and `data` fields are a proposal (R-OUT2, TW24): `docs/slices/027-setup.md`, section 6.
##
## What `tln setup` connects (Linux and macOS: the Windows flow is the Windows CI job, see the slice file, section 9). `<bin>` is the bin dir `<HOME>/.local/bin` (R-LY8), `<data bin>` is `<data>/bin` (R-T3):
##
## | Entry in `<bin>` | Points to | Rule |
## | --- | --- | --- |
## | `tln` | `<data bin>/tln` | R-ST13 |
## | `roc` (the launcher: `tln` runs as the proxy when its program name is `roc`, R-ST8) | `<data bin>/tln` | R-ST14 |
## | `<tool>` for each tool in `tools.json` | `<data bin>/<tool>` | R-ST15 |
##

Setup :: [].{

	## The flags of one `setup` line (R-NI13: `--replace-roc`, R-NI14: `--no-modify-path`, R-IS6: `--check`). `--yes`, `--json` and `--quiet` are in `Args`.
	Plan : { replace_roc : Bool, no_modify_path : Bool, check : Bool }

	## R-IS6 (slice 287): the read of one JSON data file for `tln setup --check`, as `Fx.read_files!` gives it.
	CheckRead : { path : Str, text : Try(Str, [NotFound, Denied, Other(Str)]) }

	## R-IS6: what `tln setup --check` read. `db.version` is the result of `Fx.db_user_version!` (0 for a missing file).
	CheckFacts : { tools : Setup.CheckRead, share : Setup.CheckRead, projects : Setup.CheckRead, db : { path : Str, version : Try(U64, Db.Err) } }

	## R-IS6: the state of one file. `Fine` is a file that was read, `Missing` a file that is not there (a `compat.db` of version 0 is `Missing`).
	Finding : { file : Str, state : [Fine, Missing, Fault({ fail : Fail, problem : [NewerFormat(U64), NotParsed, Unreadable] })] }

	## The operating system of `Fx.platform!`.
	Os : [Linux, Macos, Windows, Other(Str)]

	## One bin dir entry: its name in `<bin>` and the name of its file in `<data bin>`.
	Entry : { entry : Str, source : Str }

	## The shells that Talon knows (R-ST4, R-ST18). `Posix` is the sh family (`sh`, `dash`, `ash`, `ksh`, `mksh`, `yash`): it gets `~/.profile` and no completion file.
	Shell : [Bash, Zsh, Fish, Posix]

	## R-CM18, R-NI13, R-NI14: the flags and operands of `setup`. `setup` has no operand: a word gives kind `Usage` (exit 2), `tln setup takes no operand, got <n>`.
	read : Args -> Try(Setup.Plan, Fail)

	##
	## R-IS6, R-FL12 (Design Q688 C1): `--check` takes no other flag of `setup`. `--replace-roc` or `--no-modify-path` with it is kind `Usage`: `flag '<flag>' is not for 'setup --check'`, with the first such flag of the line.
	read = |args| match args.operands {
		[] => {
			checking = has_flag(args, "--check")
			others = args.options.keep_if(|(name, _)| name == "--replace-roc" or name == "--no-modify-path")
			match others.first() {
				Ok((name, _)) if checking => Err(Fail.new(Usage, "flag '${name}' is not for 'setup --check'"))
				_ => Ok({ replace_roc: has_flag(args, "--replace-roc"), no_modify_path: has_flag(args, "--no-modify-path"), check: checking })
			}
		}
		many => Err(Fail.new(Usage, "tln setup takes no operand, got ${many.len().to_str()}"))
	}

	## R-IS6, R-TF3, R-TF6 (slice 287, Design Q681, Q687, Q688 C2): the state of each file of `tln setup --check`, in the order `tools.json`, `share.json`, `projects.json`, `compat.db`.
	## A JSON file is read with `TalonFile.open` only (no other member is looked at).
	##
	## | Read | Result |
	## | --- | --- |
	## | `Err(NotFound)`, `compat.db` `Ok(0)` | `Missing` |
	## | A text that `TalonFile.open` uses, `compat.db` `Ok(n)` with `n` of `Db.format` or less | `Fine` |
	## | A newer `format` (`compat.db`: `Ok(n)` above `Db.format`, or `Err(TooNew(n))`) | `NewerFormat(n)`: kind `Input`, the R-TF3 text with the hint (`TalonFile.open`, `Db.on_err`) |
	## | Other text | `NotParsed`: kind `Input`, `<path>: the content does not parse` (R-TF6, no hint) |
	## | `Err(Denied)`, `Err(Other(_))`, `compat.db` `Err(Busy)` or `Err(Failed(_))` | `Unreadable`: kind `Environment`, `cannot read <path>` |
	findings : Setup.CheckFacts -> List(Setup.Finding)
	findings = |facts| {
		db = facts.db.path
		unreadable = |path| { file: path, state: Fault({ fail: Fail.new(Environment, "cannot read ${path}"), problem: Unreadable }) }
		newer_db = |n| {
			fail = match Db.on_err({ err: TooNew(n), what: Read, path: db }) {
				Stop(f) => f
				Warn(text) => Fail.new(Input, text)
			}
			{ file: db, state: Fault({ fail, problem: NewerFormat(n) }) }
		}
		db_finding = match facts.db.version {
			Ok(0) => { file: db, state: Missing }
			Ok(n) => if (n > Db.format) newer_db(n) else { file: db, state: Fine }
			Err(TooNew(n)) => newer_db(n)
			Err(_) => unreadable(db)
		}
		[
			json_finding(facts.tools, ToolsJson.format),
			json_finding(facts.share, ShareJson.format),
			json_finding(facts.projects, Projects.format),
			db_finding,
		]
	}

	## R-IS6: the faults of `Setup.findings`, one `Fail` for each file with a fault, in the order of the files. No fault: the empty list.
	check : Setup.CheckFacts -> List(Fail)
	check = |facts| Setup.findings(facts).keep_oks(
		|finding| match finding.state {
			Fault(fault) => Ok(fault.fail)
			_ => Err(None)
		},
	)

	## R-IS6 (Design Q688): the exit code of the check. A fault of kind `Input` wins (19: the install script stops only on 19), else the code of the first fault, 0 for none.
	check_exit : List(Fail) -> I32
	check_exit = |faults| match faults.find_first(|fail| fail.kind == Input) {
		Ok(fail) => fail.kind.code()
		Err(_) => match faults.first() {
			Ok(fail) => fail.kind.code()
			Err(_) => 0
		}
	}

	## R-IS6, R-J5 (proposal, R-OUT2): the failure of `--json`: the kind of `check_exit`, the message is the lines of the faults joined with a line end, and
	## `details.files` has one item for each file with a fault: `file`, `problem` (`newer-format`, `not-parsed`, `unreadable`) and `format` (the number found, else `null`).
	## `Err(None)` when there is no fault.
	check_fail : List(Setup.Finding) -> Try(Fail, [None])
	check_fail = |found| {
		faults = found.keep_oks(
			|finding| match finding.state {
				Fault(fault) => Ok((finding.file, fault))
				_ => Err(None)
			},
		)
		fails = faults.map(|(_, fault)| fault.fail)
		first = match fails.find_first(|fail| fail.kind == Input) {
			Ok(fail) => Ok(fail)
			Err(_) => fails.first().map_err(|_| None)
		}
		match first {
			Err(None) => Err(None)
			Ok(lead) => {
				items = faults.map(
					|(file, fault)| {
						(problem, format) = match fault.problem {
							NewerFormat(n) => ("newer-format", JsonDoc.Num(n.to_i64_wrap()))
							NotParsed => ("not-parsed", JsonDoc.Null)
							Unreadable => ("unreadable", JsonDoc.Null)
						}
						JsonDoc.Obj([("file", JsonDoc.Text(file)), ("problem", JsonDoc.Text(problem)), ("format", format)])
					},
				)
				message = Str.join_with(fails.map(|fail| fail.message), "\n")
				Ok({ ..Fail.new(lead.kind, message), details: Ok(JsonDoc.Obj([("files", JsonDoc.Arr(items))])) })
			}
		}
	}

	## R-IS6 (proposal, R-OUT2): the `data` of `tln setup --check --json` with no fault: `{"check":true,"files":[{"file":<path>,"state":"ok"|"missing"}]}`, one item for each file, in the order of the files.
	check_data : List(Setup.Finding) -> JsonDoc
	check_data = |found| JsonDoc.Obj([
		("check", JsonDoc.Flag(Bool.True)),
		(
			"files",
			JsonDoc.Arr(
				found.map(
					|finding| {
						state = match finding.state {
							Missing => "missing"
							_ => "ok"
						}
						JsonDoc.Obj([("file", JsonDoc.Text(finding.file)), ("state", JsonDoc.Text(state))])
					},
				),
			),
		),
	])

	## R-ST1, R-ST13, R-ST14, R-ST15: the entries of the bin dir, in this order: `tln` (the file `tln`), `roc` (the file `tln`), then one entry for each tool in the order of `tools` (the file of the same name). On Windows each
	## name has `.exe` (`tln.exe`, `roc.exe`, `<tool>.exe`). The tool `talon` has no entry of its own (its binary is `tln`, which the first two entries cover). A tool that is named `tln` or `roc`, and a name that repeats, is left out.
	names : { os : Setup.Os, tools : List(Str) } -> List(Setup.Entry)
	names = |facts| {
		ext = if (facts.os == Windows) ".exe" else ""
		tools = facts.tools.fold(
			[],
			|kept, tool| if (["talon", "tln", "roc"].contains(tool) or kept.contains(tool)) kept else kept.append(tool),
		)
		["tln", "roc"].concat(tools).map(|name| { entry: "${name}${ext}", source: "${if (name == "roc") "tln" else name}${ext}" })
	}

	## R-ST2: the name of the old `roc` in the bin dir: `roc.old` (`roc.old.exe` on Windows).
	old_roc : Setup.Os -> Str
	old_roc = |os| if (os == Windows) "roc.old.exe" else "roc.old"

	## R-LY8: the bin dir. Linux and macOS: `<HOME>/.local/bin`. Windows: `<USERPROFILE>\.local\bin`. A variable that is not set or is empty is kind `Environment` (exit 18): `HOME is not set`, `USERPROFILE is not set`.
	bin_dir : { os : Setup.Os, env : List((Str, Str)) } -> Try(Str, Fail)
	bin_dir = |facts| {
		value_of = |name| match facts.env.find_first(|(key, _)| key == name) {
			Ok((_, value)) if !value.is_empty() => Ok(value)
			_ => Err(Unset)
		}
		match facts.os {
			Windows => match value_of("USERPROFILE") {
				Ok(home) => Ok("${SetupText.strip_end(home, "\\")}\\.local\\bin")
				Err(Unset) => Err(Fail.new(Environment, "USERPROFILE is not set"))
			}
			_ => match value_of("HOME") {
				Ok(home) => Ok(Text.join(home, ".local/bin"))
				Err(Unset) => Err(Fail.new(Environment, "HOME is not set"))
			}
		}
	}

	## R-ST11, R-ST6, R-ST7: what to do with one entry. `source` is the file in `<data bin>`: `Missing`, or `Sha(sha256)`. `have` is the entry in `<bin>`: `Absent`, `Dir` (a directory), `Unreadable` (a file that `sha256_file!` could not read),
	## or `Sha(sha256)`. The entry is Talon's when its sha256 equals the one of its source (R-ST11).
	##
	## | `source` | `have` | Result |
	## | --- | --- | --- |
	## | `Missing` | any | `NoSource` |
	## | `Sha(s)` | `Absent` | `Make` |
	## | `Sha(s)` | `Sha(s)` (the same) | `Keep`: Talon's, up to date, nothing is written (R-ST12) |
	## | `Sha(s)` | `Sha(other)`, `Dir`, `Unreadable` | `Foreign`: Talon never overwrites it (R-ST6). For `roc` it is the prompt of R-NI13. |
	judge : { source : [Missing, Sha(Str)], have : [Absent, Dir, Unreadable, Sha(Str)] } -> [NoSource, Make, Keep, Foreign]
	judge = |facts| match (facts.source, facts.have) {
		(Missing, _) => NoSource
		(Sha(_), Absent) => Make
		(Sha(want), Sha(have)) => if (want == have) Keep else Foreign
		(Sha(_), _) => Foreign
	}

	## Slice 078 (R-ST11, R-ST9, R-ST6, R-ST7): `judge` with the record of `tools.json` (`BinRecord.read`). `recorded` is the sha256 that `bin.<name>` has for this entry, or `Err(None)`. The entry is Talon's when its sha256 is the one of its source (R-ST11 (1)) or the recorded one (R-ST11 (2)).
	## The flows use this function. `judge` stays with the same results as before, so it is `judge_bin` with `recorded: Err(None)` and `Repair` cannot happen.
	##
	## | `source` | `have` | `recorded` | Result |
	## | --- | --- | --- | --- |
	## | `Missing` | any | any | `NoSource` |
	## | `Sha(s)` | `Absent` | any | `Make` |
	## | `Sha(s)` | `Sha(s)` | any | `Keep`: Talon's, up to date (also when the record is another sha256) |
	## | `Sha(s)` | `Sha(r)`, with `r` not `s` | `Ok(r)` | `Repair`: Talon's, stale (R-ST9): setup makes the entry again, with no prompt, also for `roc` (no R-NI13) |
	## | `Sha(s)` | `Sha(other)` | `Err(None)` or `Ok(another)` | `Foreign`: R-ST6 keeps it. For `roc` it is the prompt of R-NI13. |
	## | `Sha(s)` | `Dir`, `Unreadable` | any | `Foreign` (the record does not count) |
	judge_bin : { source : [Missing, Sha(Str)], recorded : Try(Str, [None]), have : [Absent, Dir, Unreadable, Sha(Str)] } -> [NoSource, Make, Keep, Repair, Foreign]
	judge_bin = |facts| match (facts.source, facts.have) {
		(Missing, _) => NoSource
		(Sha(_), Absent) => Make
		(Sha(want), Sha(have)) => if want == have {
			Keep
		} else if facts.recorded == Ok(have) {
			Repair
		} else {
			Foreign
		}
		(Sha(_), _) => Foreign
	}

	## R-ST4: is `dir` one of the parts of `path` (the value of `PATH`, parts split by `:`, an empty part is left out, a `/` at the end of a part or of `dir` does not count)?
	on_path : { path : Str, dir : Str } -> Bool
	on_path = |facts| SetupText.parts_of(facts.path).contains(SetupText.clean_part(facts.dir))

	## R-ST20, Design Q693: `on_path` for a system. Linux and macOS: the variable `PATH` (exact name), parts split by `:`, exact compare. Windows: the variable `Path` (any case), parts split by `;`, an empty part left out, the compare of the dirs ignores case.
	on_path_in : { os : Setup.Os, env : List((Str, Str)), dir : Str } -> Bool
	on_path_in = |facts| match facts.os {
		Windows => {
			value = match facts.env.find_first(|(name, _)| name.with_ascii_lowercased() == "path") {
				Ok((_, text)) => text
				Err(_) => ""
			}
			want = facts.dir.with_ascii_lowercased()
			value.split_on(";").keep_if(|part| !part.is_empty()).any(|part| part.with_ascii_lowercased() == want)
		}
		_ => Setup.on_path({ path: SetupText.var_of(facts.env, "PATH"), dir: facts.dir })
	}

	## R-ST20, Design Q692 D9, Q693: the last block on stderr after a good `tln setup`, each line with a line end. Each form starts with an empty line. `on_path` false: the line for the shell (sh form for sh, bash, zsh and an unknown shell; `fish_add_path` for fish; PowerShell on Windows), then the first command. `on_path` true: the first command only. The text is an R-OUT2 proposal.
	end_hint : { os : Setup.Os, shell : Try(Setup.Shell, [Unknown]), on_path : Bool, bin : Str } -> Str
	end_hint = |facts| {
		first = "  tln init my-app\n"
		if facts.on_path {
			"\nTo start a project, run:\n${first}"
		} else {
			line = if facts.os == Windows {
				"  \$env:Path = \"${facts.bin};\$env:Path\""
			} else {
				match facts.shell {
					Ok(Fish) => "  fish_add_path \"${facts.bin}\""
					_ => "  export PATH=\"${facts.bin}:\$PATH\""
				}
			}
			"\nTo use tln in this terminal, run:\n${line}\nor open a new terminal. Then:\n${first}"
		}
	}

	## R-ST3: a `roc` that comes before the bin dir on `PATH`. `found` is the path of each `roc` file on `PATH`, in the order of `PATH` (`Fx.path_roc!`: the path of a file is `<part of PATH>/roc`). The result is the first file whose directory is not `dir` and is a
	## part of `PATH` before the first part that is `dir`. `Err(None)` when `dir` is not a part of `PATH` (nothing comes before it: question Q3), or when no such file is found.
	shadow : { path : Str, dir : Str, found : List(Str) } -> Try(Str, [None])
	shadow = |facts| {
		dir = SetupText.clean_part(facts.dir)
		parts = SetupText.parts_of(facts.path)
		match parts.find_first_index(|part| part == dir) {
			Err(_) => Err(None)
			Ok(at) => {
				before = parts.sublist({ start: 0, len: at })
				facts.found.find_first(|file| before.contains(SetupText.clean_part(Text.dir_of(file)))).map_err(|_| None)
			}
		}
	}

	## R-ST4, R-ST18: the shell from the value of `SHELL` (its last path part): `bash`, `zsh`, `fish`, or the sh family (`sh`, `dash`, `ash`, `ksh`, `mksh`, `yash`: `Posix`). Any other value, and the empty text, is `Err(Unknown)` (question Q5).
	shell_of : Str -> Try(Setup.Shell, [Unknown])
	shell_of = |value| match Text.last_segment(value) {
		"bash" => Ok(Bash)
		"zsh" => Ok(Zsh)
		"fish" => Ok(Fish)
		"sh" | "dash" | "ash" | "ksh" | "mksh" | "yash" => Ok(Posix)
		_ => Err(Unknown)
	}

	## R-RM8, R-ST17 (slice 275, 3.4): every known profile file, in this order: `<home>/.profile`, `<home>/.bash_profile`, `<home>/.bash_login`, `<home>/.bashrc`, `<z>/.zprofile`, `<z>/.zshrc`, then (only when `<z>` is not `<home>`)
	## `<home>/.zprofile`, `<home>/.zshrc`, and last `<home>/.config/fish/conf.d/talon.fish`. `<z>` is `zdotdir` when it is not empty, else `home`. `tln setup` reads all of them in one `read_files!`, `tln tool rm talon --remove-tools` strips all of them.
	candidates : { home : Str, zdotdir : Str } -> List(Str)
	candidates = |facts| {
		at = |name| Text.join(facts.home, name)
		z = zdot(facts.home, facts.zdotdir)
		zsh = if (z == facts.home) [] else [Text.join(z, ".zprofile"), Text.join(z, ".zshrc")]
		[at(".profile"), at(".bash_profile"), at(".bash_login"), at(".bashrc")].concat(zsh).concat([at(".zprofile"), at(".zshrc"), at(".config/fish/conf.d/talon.fish")])
	}

	## R-ST18 (slice 275, 3.1): the files that setup writes, in this order, by the shell. `exists` is the list of the files that exist (it decides `.bash_profile` and `.bash_login`: Talon never makes them).
	##
	## | Shell | Files |
	## | --- | --- |
	## | `Bash` | `<home>/.profile`, the first of `<home>/.bash_profile` and `<home>/.bash_login` that is in `exists`, `<home>/.bashrc` |
	## | `Zsh` | `<home>/.profile`, `<z>/.zprofile`, `<z>/.zshrc` |
	## | `Fish` | `<home>/.profile`, `<home>/.config/fish/conf.d/talon.fish` (form `Fish`) |
	## | `Posix`, `Err(Unknown)` | `<home>/.profile` |
	target_files : { home : Str, zdotdir : Str, shell : Try(Setup.Shell, [Unknown]), exists : List(Str) } -> List({ path : Str, form : [Sh, Fish] })
	target_files = |facts| {
		at = |name| Text.join(facts.home, name)
		z = zdot(facts.home, facts.zdotdir)
		profile = { path: at(".profile"), form: Sh }
		match facts.shell {
			Ok(Bash) => {
				login = match [at(".bash_profile"), at(".bash_login")].find_first(|path| facts.exists.contains(path)) {
					Ok(path) => [{ path, form: Sh }]
					Err(_) => []
				}
				[profile].concat(login).append({ path: at(".bashrc"), form: Sh })
			}
			Ok(Zsh) => [profile, { path: Text.join(z, ".zprofile"), form: Sh }, { path: Text.join(z, ".zshrc"), form: Sh }]
			Ok(Fish) => [profile, { path: at(".config/fish/conf.d/talon.fish"), form: Fish }]
			_ => [profile]
		}
	}

	## R-RM8: the files of `tln tool remove talon --remove-tools`: `candidates` (the shell and the `ZDOTDIR` of the day of `tln setup` are not known).
	profiles : { home : Str, zdotdir : Str } -> List(Str)
	profiles = |facts| Setup.candidates(facts)

	## R-RM8, R-ST4 (slice 275, Q655-f): the text of a profile after the lines with the marker (`path_line`) are removed. No line has the marker: `Keep`. The other lines stay in their order, each with its line end as before: `Write`, or
	## `Delete` when that text is empty (the file had only Talon's lines). The flow keeps `.bash_profile` and `.bash_login` (it writes them empty).
	profile_strip : Str -> [Keep, Write(Str), Delete]
	profile_strip = |text| if text.contains(marker) {
		# The text splits at each line end, so the last part is empty when the text ends with one.
		rest = Str.join_with(text.split_on("\n").keep_if(|line| !line.contains(marker)), "\n")
		if (rest.is_empty()) Delete else Write(rest)
	} else {
		Keep
	}

	## R-ST4, R-ST19 (slice 275, 3.2): the one line that puts `dir` on `PATH`. It ends with the marker comment `# talon: added by tln setup`, so `tln tool rm talon` finds it (CLI 6.5). The form is a proposal (TW24):
	##
	## | Form | Line |
	## | --- | --- |
	## | `Sh` (sh, bash, zsh) | `case ":$PATH:" in *":<dir>:"*) ;; *) export PATH="<dir>:$PATH" ;; esac # talon: added by tln setup` (adds the dir only when it is not a part of `PATH`) |
	## | `Fish` | `fish_add_path "<dir>" # talon: added by tln setup` |
	path_line : { form : [Sh, Fish], dir : Str } -> Str
	path_line = |facts| match facts.form {
		Fish => "fish_add_path \"${facts.dir}\" ${marker}"
		Sh => "case \":\$PATH:\" in *\":${facts.dir}:\"*) ;; *) export PATH=\"${facts.dir}:\$PATH\" ;; esac ${marker}"
	}

	## R-ST4, R-ST12, R-ST17: the new text of one profile file. `existing` is the file (`Err(NotFound)`: no file).
	##
	## | File | Result |
	## | --- | --- |
	## | no file | `Write`: `path_line` and a line end |
	## | no marker | `Write`: the old text, a line end when it does not end with one, `path_line`, a line end |
	## | form `Sh`, no `path_line`, a line that is exactly the old line of 0.0.1 (`export PATH="<dir>:$PATH" # talon: added by tln setup`, this dir) | `Write`: each such line is replaced with `path_line`, the other lines and the line ends stay (Q655-c) |
	## | another marker line | `Keep` (also when it has another dir) |
	profile_edit : { form : [Sh, Fish], dir : Str, existing : Try(Str, [NotFound]) } -> [Keep, Write(Str)]
	profile_edit = |facts| {
		line = Setup.path_line({ form: facts.form, dir: facts.dir })
		old = "export PATH=\"${facts.dir}:\$PATH\" ${marker}"
		match facts.existing {
			Err(NotFound) => Write("${line}\n")
			Ok(text) => if !text.contains(marker) {
				Write(SetupText.appended(text, line))
			} else {
				lines = text.split_on("\n")
				if facts.form == Sh and !lines.contains(line) and lines.contains(old) {
					Write(Str.join_with(lines.map(|each| if (each == old) line else each), "\n"))
				} else {
					Keep
				}
			}
		}
	}

	## R-ST4, R-ST17, R-NI14 (slice 275, 3.3): the plan of the `PATH` step. `files` are the reads of all `candidates`. `M` = the files that have the marker, `W` = the `target_files` whose `profile_edit` is a `Write`.
	##
	## | `on_path` | `M` | `W` | Result |
	## | --- | --- | --- | --- |
	## | false | any | not empty | `Pending` with each file of `W` (path, new text), in the order of `target_files` (one prompt for all) |
	## | false | any | empty | `Present` |
	## | true | empty | any | `OnPath`: no write |
	## | true | not empty | not empty | `Pending` (repair) |
	## | true | not empty | empty | `Present` |
	path_plan : { on_path : Bool, dir : Str, target_files : List({ path : Str, form : [Sh, Fish] }), files : List((Str, Try(Str, [NotFound]))) } -> [OnPath, Present, Pending(List({ path : Str, content : Str }))]
	path_plan = |facts| {
		marked = facts.files.any(
			|(_, got)| match got {
				Ok(text) => text.contains(marker)
				Err(_) => Bool.False
			},
		)
		if facts.on_path and !marked {
			OnPath
		} else {
			writes = facts.target_files.keep_oks(
				|target| {
					existing = match facts.files.find_first(|(path, _)| path == target.path) {
						Ok((_, got)) => got
						Err(_) => Err(NotFound)
					}
					match Setup.profile_edit({ form: target.form, dir: facts.dir, existing }) {
						Write(content) => Ok({ path: target.path, content })
						Keep => Err(Keep)
					}
				},
			)
			if (writes.is_empty()) Present else Pending(writes)
		}
	}

	## R-ST4: the new text of the file that `GITHUB_PATH` names. A line equal to `dir` is in it already: `Keep`. Else `Write`: the old text, a line end when it lacks one, `dir`, and a line end. No file: `dir` and a line end.
	github_edit : { dir : Str, existing : Try(Str, [NotFound]) } -> [Keep, Write(Str)]
	github_edit = |facts| match facts.existing {
		Err(NotFound) => Write("${facts.dir}\n")
		Ok(text) => if (text.split_on("\n").contains(facts.dir)) Keep else Write(SetupText.appended(text, facts.dir))
	}

	## R-ST5: the file of the completions of the shell in the user dir (a proposal, question Q6): bash `<home>/.local/share/bash-completion/completions/tln`, zsh `<home>/.local/share/zsh/site-functions/_tln`, fish `<home>/.config/fish/completions/tln.fish`.
	completion_path : { home : Str, shell : [Bash, Zsh, Fish] } -> Str
	completion_path = |facts| match facts.shell {
		Bash => Text.join(facts.home, ".local/share/bash-completion/completions/tln")
		Zsh => Text.join(facts.home, ".local/share/zsh/site-functions/_tln")
		Fish => Text.join(facts.home, ".config/fish/completions/tln.fish")
	}

	## R-ST5: the text of the completion file of a shell (a proposal, question Q6). It completes the command words (the 21 commands of CLI 1) and the subcommands of `roc`, `tool` and `cache`. The same text each time (R-ST12: no write when the file has it).
	completion : [Bash, Zsh, Fish] -> Str
	completion = |shell| SetupText.completion(shell)

	## R-HF11, R-ST4, R-LY9: the child that adds the bin dir to the user `Path` of Windows (`Add`), or removes exactly that entry (`Remove`, for `tln tool rm talon`). `argv` is `powershell -NoProfile -NonInteractive -Command <script>`. The dir is
	## not in the script: it is the variable `TALON_BIN_DIR` of `env`, so the script needs no quoting. The script reads the `Path` value of `HKCU\Environment` with `GetValue('Path', '', 'DoNotExpandEnvironmentNames')`, writes it back as a
	## `REG_EXPAND_SZ` (`ExpandString`) and sends `WM_SETTINGCHANGE`. It never uses `setx`. The script is the same for each dir.
	windows_path : { dir : Str, op : [Add, Remove] } -> { argv : List(Str), env : List((Str, Str)) }
	windows_path = |facts| {
		argv: ["powershell", "-NoProfile", "-NonInteractive", "-Command", SetupText.windows_script(facts.op)],
		env: [("TALON_BIN_DIR", facts.dir)],
	}

	## R-ST1, R-ST11, R-TF1, R-TF2: the names of the tools in the text of `tools.json` (question Q1: the form is a proposal). `path` is the file, for the messages. The file is read with `TalonFile.open` (`format` 1, `can_recreate` false).
	## The names are the keys of the top-level object `tools`, in the order of the text. No `tools` field: no tool.
	##
	## | Text | Result |
	## | --- | --- |
	## | `{"format":1,"tools":{"foo":{...},"bar":{...}}}` | `Ok(["foo", "bar"])` |
	## | `{"format":1}` | `Ok([])` |
	## | Not JSON, an array, no integer `format` | Kind `Input` (exit 19): `<path>: the content does not parse` |
	## | A `format` above 1 | Kind `Input`: `<path>: format <n> is newer than this tln (format 1). Run: tln tool update talon, or move <path> away to start fresh` |
	## | `tools` is not an object | Kind `Input`: `<path>: tools is not an object` |
	tool_names : { path : Str, text : Str } -> Try(List(Str), Fail)
	tool_names = |facts| match TalonFile.open({ path: facts.path, text: facts.text, newest: ToolsJson.format, can_recreate: Bool.False })? {
		Use(file) => match file.fields.find_first(|(key, _)| key == "tools") {
			Ok((_, JsonDoc.Obj(tools))) => Ok(tools.map(|(name, _)| name))
			Ok(_) => Err(Fail.new(Input, "${facts.path}: tools is not an object"))
			Err(_) => Ok([])
		}
		_ => Ok([])
	}
}

# The end of the line that Talon adds to a profile (CLI 6.5 finds the line with it).
marker = "# talon: added by tln setup"

# `<z>`: `ZDOTDIR` when it is not empty, else `HOME` (zsh reads its files there).
zdot : Str, Str -> Str
zdot = |home, zdotdir| if (zdotdir.is_empty()) home else zdotdir

# R-IS6: the finding of one JSON file (`Setup.findings`).
json_finding : Setup.CheckRead, U64 -> Setup.Finding
json_finding = |read, newest| match read.text {
	Err(NotFound) => { file: read.path, state: Missing }
	Err(_) => { file: read.path, state: Fault({ fail: Fail.new(Environment, "cannot read ${read.path}"), problem: Unreadable }) }
	Ok(text) => match TalonFile.open({ path: read.path, text, newest, can_recreate: Bool.False }) {
		Ok(_) => { file: read.path, state: Fine }
		Err(fail) => {
			problem = match JsonDoc.parse(text) {
				Ok(Obj(pairs)) => match pairs.find_first(|(key, _)| key == "format") {
					Ok((_, Num(n))) if n >= 0 and n.to_u64_wrap() > newest => NewerFormat(n.to_u64_wrap())
					_ => NotParsed
				}
				_ => NotParsed
			}
			{ file: read.path, state: Fault({ fail, problem }) }
		}
	}
}

has_flag : Args, Str -> Bool
has_flag = |args, flag| args.options.any(|(name, _)| name == flag)
