import lib.Args
import lib.Consent
import lib.Fail
import lib.FirstRun
import lib.Setup

SetupTest :: [].{}

# The expected value of each row is the design text or the slice file text, not the code (docs/slices/027-setup.md). A wrong row prints with `dbg`.
# Texts that the design does not give (the marker, the profile line, the completion text, the texts of failures) are the proposals of the slice file, section 6 (TW24).
# Slice 275 (docs/slices/275-login-shell-path.md, Q655-a to -h as recommended): the rows of R-ST17, R-ST18, R-ST19 follow the sketch of section 5.1, with 2 names changed because `targets` is a keyword of Roc (it does not parse as a
# function name or a record field): `Setup.target_files` (sketch: `targets`), the field `target_files` of `path_plan` and the field `files` of `Consent.setup_modify_path`. The order of `candidates` is the order of the table of 3.4 (a proposal).

usage = |text| Err(Fail.new(Usage, text))

# R-CM18, R-NI13, R-NI14: the flags of `setup`. No operand. `--yes`, `--json` and `--quiet` do not change the plan (they are in `Args`).
expect {
	read = |words| match Args.parse(words) {
		Ok(args) => Setup.read(args)
		Err(_) => Err(Fail.new(Internal, "the test words do not parse"))
	}
	rows = [
		("no flag", ["setup"], Ok({ replace_roc: Bool.False, no_modify_path: Bool.False, check: Bool.False })),
		("R-NI13: --replace-roc", ["setup", "--replace-roc"], Ok({ replace_roc: Bool.True, no_modify_path: Bool.False, check: Bool.False })),
		("R-NI14: --no-modify-path", ["setup", "--no-modify-path"], Ok({ replace_roc: Bool.False, no_modify_path: Bool.True, check: Bool.False })),
		("both, and the global flags", ["setup", "--yes", "--no-modify-path", "--json", "--quiet", "--replace-roc"], Ok({ replace_roc: Bool.True, no_modify_path: Bool.True, check: Bool.False })),
		("one operand", ["setup", "now"], usage("tln setup takes no operand, got 1")),
		("2 operands, flags between them", ["setup", "a", "--yes", "b"], usage("tln setup takes no operand, got 2")),
	]
	bad = rows.keep_if(|(_, words, want)| read(words) != want).map(|(label, words, want)| (label, want, read(words)))
	dbg bad
	bad == []
}

# R-CM18 R-FL12 R-IS6 (Design Q687, Q688 C1): the flag `--check` of `setup`. It is a field `check` of `Setup.read`. It is for `setup` only, with no other flag of `setup` (R-FL12, R-IS6): `--replace-roc` or `--no-modify-path` with it is exit 2 (the text is a TW24 proposal). The global flags do not change the plan. An operand is still a usage failure. `--check` on another command is the text of R-FL12 (the flag is not allowed).
expect {
	read = |words| match Args.parse(words) {
		Ok(args) => Setup.read(args)
		Err(_) => Err(Fail.new(Internal, "the test words do not parse"))
	}
	msg_of = |words| match Args.parse(words) {
		Ok(_) => ""
		Err(e) => e.fail.message
	}
	rows = [
		("R-CM18: --check", ["setup", "--check"], Ok({ replace_roc: Bool.False, no_modify_path: Bool.False, check: Bool.True })),
		("R-CM18: --check and the global flags", ["setup", "--check", "--yes", "--quiet"], Ok({ replace_roc: Bool.False, no_modify_path: Bool.False, check: Bool.True })),
		("R-CM18: --check before the word", ["--check", "setup"], Ok({ replace_roc: Bool.False, no_modify_path: Bool.False, check: Bool.True })),
		("one operand", ["setup", "--check", "now"], Err(Fail.new(Usage, "tln setup takes no operand, got 1"))),
		# Q688 C1: `--check` takes no other flag of `setup` (exit 2). The text is a TW24 proposal.
		("Q688 C1: with --replace-roc", ["setup", "--check", "--replace-roc"], Err(Fail.new(Usage, "flag '--replace-roc' is not for 'setup --check'"))),
		("Q688 C1: with --no-modify-path", ["setup", "--no-modify-path", "--check"], Err(Fail.new(Usage, "flag '--no-modify-path' is not for 'setup --check'"))),
		("Q688 C1: with both, the first flag of the line is named", ["setup", "--check", "--no-modify-path", "--replace-roc"], Err(Fail.new(Usage, "flag '--no-modify-path' is not for 'setup --check'"))),
	]
	bad = rows.keep_if(|(_, words, want)| read(words) != want).map(|(label, words, want)| (label, want, read(words)))
	dbg bad
	others = [
		(["list", "--check"], "flag '--check' is not for 'list'"),
		(["install", "--check"], "flag '--check' is not for 'install'"),
		(["tool", "update", "--check"], "flag '--check' is not for 'tool update'"),
		(["roc", "list", "--check"], "flag '--check' is not for 'roc list'"),
	]
	bad_others = others.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad_others
	bad == [] and bad_others == []
}

# R-FL12 R-SH11 (Design Q687): `setup --check` is a `setup`: the first-run prompt of `tln share` does not run for it (as for `setup`, R-SH11 table row 2). `FirstRun.of_command` gets `Args.command`, with no flags.
expect {
	match Args.parse(["setup", "--check"]) {
		Ok(args) => FirstRun.of_command(args.command) == Skip(Command)
		Err(_) => Bool.False
	}
}

# R-IS6 R-TF3 R-TF6 R-TF2 (Design Q681, Q687, Q688 C2): `Setup.check` is the pure part of `tln setup --check`. It gets the read result of the 3 JSON files (`Try(Str, [NotFound, Denied, Other(Str)])`, as `Fx.read_files!` gives it) and the
# read of `PRAGMA user_version` of `compat.db` (`db`: `Ok(n)`, 0 for a file that does not exist or has no schema; `Err(Busy)` or `Err(Failed(text))` as `Db.Err`). It gives one `Fail` for each file with a fault, in the order `tools.json`,
# `share.json`, `projects.json`, `compat.db` (the order of R-IS6; TW24 proposal). A newer `format` is kind `Input` (exit 19) with the R-TF3 text and the hint. Text that does not parse is kind `Input` with the R-TF6 text `<path>: the content does not parse`
# and no hint (Q688 C2). A file that cannot be read (`Denied`, `Other`) and a `compat.db` that does not open is kind `Environment` (exit 18): `cannot read <path>`. No fault: the empty list. The command prints each as one line `tln: error[<kind>]: <message>` on stderr and
# exits with the code of the first fault of kind `Input` when there is one (exit 19 wins, because the script stops only on 19; this rule is a TW24 proposal, slice 287, and has a row), else with the code of the first fault. A file is read with `TalonFile.open` only
# (R-IS6): no other member is looked at, so `{"format":1}` is a good `share.json` here. The paths are the real paths of the data files.
expect {
	tools = "/d/talon/tools.json"
	share = "/d/talon/share.json"
	projects = "/c/roc/talon/projects.json"
	db = "/c/roc/talon/compat.db"
	good_tools = Ok("{\"format\":1,\"tools\":{}}")
	good_share = Ok("{\"format\":1}")
	good_projects = Ok("{\"format\":1,\"projects\":[]}")
	new_tools = Ok("{\"format\":2,\"tools\":{}}")
	new_share = Ok("{\"format\":3,\"id\":\"x\"}")
	new_projects = Ok("{\"format\":2,\"projects\":[]}")
	check = |t, s, p, v| Setup.check({
		tools: { path: tools, text: t },
		share: { path: share, text: s },
		projects: { path: projects, text: p },
		db: { path: db, version: v },
	})
	input = |text| Fail.new(Input, text)
	env = |text| Fail.new(Environment, text)
	msg = |path, n, fmt| "${path}: format ${n} is newer than this tln (format ${fmt}). Run: tln tool update talon, or move ${path} away to start fresh"
	db_msg = |n| "${db} has format ${n}. This tln writes format 1. Run: tln tool update talon, or move ${db} away to start fresh"
	missing = Err(NotFound)
	rows = [
		("R-IS6: all 4 readable", check(good_tools, good_share, good_projects, Ok(1)), []),
		("R-IS6: all 4 missing", check(missing, missing, missing, Ok(0)), []),
		("R-IS6: a mix of readable and missing", check(good_tools, missing, good_projects, Ok(0)), []),
		("R-TF2: unknown fields are no problem", check(Ok("{\"format\":1,\"next\":[1],\"tools\":{}}"), good_share, good_projects, Ok(1)), []),
		("R-IS6: only tools.json is newer", check(new_tools, good_share, good_projects, Ok(1)), [input(msg(tools, "2", "1"))]),
		("R-IS6: only share.json is newer", check(good_tools, new_share, good_projects, Ok(1)), [input(msg(share, "3", "1"))]),
		("R-IS6: only projects.json is newer", check(good_tools, good_share, new_projects, Ok(1)), [input(msg(projects, "2", "1"))]),
		("R-IS6: only compat.db is newer", check(good_tools, good_share, good_projects, Ok(2)), [input(db_msg("2"))]),
		("R-IS6: compat.db with a much newer version", check(missing, missing, missing, Ok(9)), [input(db_msg("9"))]),
		("R-IS6: each newer file is named, in the order of R-IS6", check(new_tools, new_share, new_projects, Ok(2)), [input(msg(tools, "2", "1")), input(msg(share, "3", "1")), input(msg(projects, "2", "1")), input(db_msg("2"))]),
		("R-IS6: 2 newer files, the other 2 missing", check(missing, new_share, missing, Ok(4)), [input(msg(share, "3", "1")), input(db_msg("4"))]),
		("R-TF6, Q688 C2: a file that does not parse, no hint", check(good_tools, Ok("not json"), good_projects, Ok(1)), [input("${share}: the content does not parse")]),
		("R-TF6: no integer format", check(Ok("{\"tools\":{}}"), good_share, good_projects, Ok(1)), [input("${tools}: the content does not parse")]),
		("R-TF6: an array", check(good_tools, good_share, Ok("[]"), Ok(1)), [input("${projects}: the content does not parse")]),
		("R-TF6, R-TF3: one does not parse, one is newer, in the order of the files", check(Ok("x"), good_share, new_projects, Ok(1)), [input("${tools}: the content does not parse"), input(msg(projects, "2", "1"))]),
		("Q688 C2: a file that is denied: exit 18", check(good_tools, Err(Denied), good_projects, Ok(1)), [env("cannot read ${share}")]),
		("Q688 C2: another I/O error: exit 18", check(Err(Other("is a directory")), good_share, good_projects, Ok(1)), [env("cannot read ${tools}")]),
		("Q688 C2: compat.db does not open: exit 18", check(good_tools, good_share, good_projects, Err(Failed("file is not a database"))), [env("cannot read ${db}")]),
		("Q688 C2: compat.db is busy: exit 18", check(good_tools, good_share, good_projects, Err(Busy)), [env("cannot read ${db}")]),
		("Q688 C2: unreadable and newer: both are named, in the order of the files", check(Err(Denied), good_share, new_projects, Err(Failed("x"))), [env("cannot read ${tools}"), input(msg(projects, "2", "1")), env("cannot read ${db}")]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	# The exit code: 19 wins over 18 (TW24 proposal), else the code of the first fault, 0 for none.
	codes = [
		([], 0),
		([input("a")], 19),
		([env("a")], 18),
		([env("a"), input("b")], 19),
		([input("a"), env("b")], 19),
	]
	bad_codes = codes.keep_if(|(faults, want)| Setup.check_exit(faults) != want).map(|(faults, want)| (faults, want, Setup.check_exit(faults)))
	dbg bad_codes
	bad == [] and bad_codes == []
}

# R-ST1, R-ST13, R-ST14, R-ST15, R-ST2: the entries of the bin dir. `tln` and `roc` both come from the file `tln` (the launcher is the same binary, R-ST8, R-ST14). Each tool is its own file, in the order of `tools.json`. On Windows each name has `.exe`,
# also the source. The tool `talon` has no entry (its binary is `tln`). A tool that is named `tln` or `roc`, and a repeated name, is left out. `roc.old` is `roc.old.exe` on Windows.
expect {
	e = |entry, source| { entry, source }
	rows = [
		("R-ST13, R-ST14: no tool", Linux, [], [e("tln", "tln"), e("roc", "tln")]),
		("R-ST15: 2 tools, in order", Linux, ["foo", "bar"], [e("tln", "tln"), e("roc", "tln"), e("foo", "foo"), e("bar", "bar")]),
		("the entry talon of tools.json has no entry of its own", Macos, ["talon", "foo"], [e("tln", "tln"), e("roc", "tln"), e("foo", "foo")]),
		("a tool named tln or roc, and a repeat, is left out", Linux, ["roc", "foo", "tln", "foo"], [e("tln", "tln"), e("roc", "tln"), e("foo", "foo")]),
		("R-ST1: Windows, each name has .exe", Windows, ["foo"], [e("tln.exe", "tln.exe"), e("roc.exe", "tln.exe"), e("foo.exe", "foo.exe")]),
		("another system is a Unix", Other("freebsd"), ["foo"], [e("tln", "tln"), e("roc", "tln"), e("foo", "foo")]),
	]
	bad = rows.keep_if(|(_, os, tools, want)| Setup.names({ os, tools }) != want).map(|(label, os, tools, want)| (label, want, Setup.names({ os, tools })))
	dbg bad
	old = [Setup.old_roc(Linux), Setup.old_roc(Macos), Setup.old_roc(Windows), Setup.old_roc(Other("x"))]
	dbg old
	bad == [] and old == ["roc.old", "roc.old", "roc.old.exe", "roc.old"]
}

# R-LY8, R-ST1: the bin dir is `<HOME>/.local/bin` on Linux and macOS, `<USERPROFILE>\.local\bin` on Windows (as uv). A variable that is not set or is empty is `Environment` (exit 18).
# HOME is not used on Windows, USERPROFILE not on Linux.
expect {
	env = |pairs| pairs
	rows = [
		("R-LY8: Linux", Linux, env([("HOME", "/home/u")]), Ok("/home/u/.local/bin")),
		("a / at the end of HOME", Macos, env([("HOME", "/Users/u/")]), Ok("/Users/u/.local/bin")),
		("R-LY8: Windows", Windows, env([("USERPROFILE", "C:\\Users\\u"), ("HOME", "/wrong")]), Ok("C:\\Users\\u\\.local\\bin")),
		("a \\ at the end of USERPROFILE", Windows, env([("USERPROFILE", "C:\\Users\\u\\")]), Ok("C:\\Users\\u\\.local\\bin")),
		("Linux does not read USERPROFILE", Linux, env([("USERPROFILE", "C:\\Users\\u")]), Err(Fail.new(Environment, "HOME is not set"))),
		("an empty HOME", Linux, env([("HOME", "")]), Err(Fail.new(Environment, "HOME is not set"))),
		("Windows with no USERPROFILE", Windows, env([("HOME", "/h")]), Err(Fail.new(Environment, "USERPROFILE is not set"))),
	]
	bad = rows.keep_if(|(_, os, vars, want)| Setup.bin_dir({ os, env: vars }) != want).map(|(label, os, vars, want)| (label, want, Setup.bin_dir({ os, env: vars })))
	dbg bad
	bad == []
}

# R-ST11, R-ST6, R-ST7, R-ST12: the ownership test and what follows. An entry is Talon's only when its sha256 equals the one of its source. A missing entry is made. A Talon entry that is up to date is kept (nothing is written: setup can run again).
# A file with other content, a directory and a file that cannot be read are foreign: Talon never overwrites them (R-ST6). A source that is missing gives no entry.
expect {
	s = Sha("aa")
	rows = [
		("R-ST7: no entry", s, Absent, Make),
		("R-ST11: the same sha256 is Talon's", s, Sha("aa"), Keep),
		("R-ST6: another content is foreign", s, Sha("bb"), Foreign),
		("R-ST6: a directory is foreign", s, Dir, Foreign),
		("R-ST6: an unreadable file is foreign", s, Unreadable, Foreign),
		("no source file, no entry", Missing, Absent, NoSource),
		("no source file, and an entry that is there", Missing, Sha("aa"), NoSource),
	]
	bad = rows.keep_if(|(_, source, have, want)| Setup.judge({ source, have }) != want).map(|(label, source, have, want)| (label, want, Setup.judge({ source, have })))
	dbg bad
	bad == []
}

# R-ST4, R-ST3: the `PATH` tests. `on_path`: the bin dir is a part of `PATH` (an empty part and a `/` at the end do not matter). `shadow`: a `roc` file in a part of `PATH` before the first part that is the bin dir. The files of `found` are in the order of
# `PATH` (`Fx.path_roc!`). A `roc` in the bin dir itself is not a shadow. A `roc` after the bin dir is not. When the bin dir is not on `PATH` nothing comes before it (question Q3).
expect {
	bin = "/home/u/.local/bin"
	on = |path| Setup.on_path({ path, dir: bin })
	shadow = |path, found| Setup.shadow({ path, dir: bin, found })
	on_rows = [
		("R-ST4: first", "${bin}:/usr/bin", Bool.True),
		("last", "/usr/bin:${bin}", Bool.True),
		("a / at the end, an empty part", "/usr/bin::${bin}/:", Bool.True),
		("not on PATH", "/usr/bin:/bin", Bool.False),
		("a longer path is not the dir", "${bin}/x:/usr/bin", Bool.False),
		("a shorter path is not the dir", "/home/u/.local:/usr/bin", Bool.False),
		("an empty PATH", "", Bool.False),
	]
	shadow_rows = [
		("R-ST3: /usr/local/bin/roc comes first", "/usr/local/bin:${bin}:/usr/bin", ["/usr/local/bin/roc"], Ok("/usr/local/bin/roc")),
		("the first of two", "/opt/a:/opt/b:${bin}", ["/opt/a/roc", "/opt/b/roc"], Ok("/opt/a/roc")),
		("a roc after the bin dir is no shadow", "${bin}:/usr/local/bin", ["/usr/local/bin/roc"], Err(None)),
		("the roc in the bin dir is no shadow", "/usr/bin:${bin}", ["${bin}/roc"], Err(None)),
		("the roc of the bin dir is skipped, a shadow before it is found", "/usr/local/bin:${bin}", ["/usr/local/bin/roc", "${bin}/roc"], Ok("/usr/local/bin/roc")),
		("a // before roc, as path_roc writes a PATH part with a /", "/usr/local/bin/:${bin}", ["/usr/local/bin//roc"], Ok("/usr/local/bin//roc")),
		("the bin dir is not on PATH: nothing is before it (Q3)", "/usr/local/bin:/usr/bin", ["/usr/local/bin/roc"], Err(None)),
		("no roc file", "/usr/bin:${bin}", [], Err(None)),
	]
	bad_on = on_rows.keep_if(|(_, path, want)| on(path) != want).map(|(label, path, want)| (label, want, on(path)))
	bad_shadow = shadow_rows.keep_if(|(_, path, found, want)| shadow(path, found) != want).map(|(label, path, found, want)| (label, want, shadow(path, found)))
	dbg bad_on
	dbg bad_shadow
	bad_on == [] and bad_shadow == []
}

# R-ST4, R-ST18, R-ST5, R-LY9 (slice 275, Q655): the shell of the user by the last path part of `SHELL`. bash, zsh and fish as before. The sh family (`sh`, `dash`, `ash`, `ksh`, `mksh`, `yash`) is `Posix` (R-ST18: it gets `~/.profile`).
# Another shell, an empty value and a name that only contains `bash` have no shell. The completion paths do not change (R-ST5).
expect {
	home = "/home/u"
	shells = [
		("/bin/bash", Ok(Bash)),
		("/usr/bin/zsh", Ok(Zsh)),
		("/usr/local/bin/fish", Ok(Fish)),
		("bash", Ok(Bash)),
		# R-ST18: the sh family.
		("/bin/sh", Ok(Posix)),
		("/usr/bin/dash", Ok(Posix)),
		("/bin/ash", Ok(Posix)),
		("/bin/ksh", Ok(Posix)),
		("/bin/mksh", Ok(Posix)),
		("/usr/bin/yash", Ok(Posix)),
		("/bin/tcsh", Err(Unknown)),
		("/usr/bin/nu", Err(Unknown)),
		("/opt/mybash", Err(Unknown)),
		("/bin/shell", Err(Unknown)),
		("", Err(Unknown)),
	]
	bad_shell = shells.keep_if(|(value, want)| Setup.shell_of(value) != want).map(|(value, want)| (value, want, Setup.shell_of(value)))
	completions = [
		(Bash, "/home/u/.local/share/bash-completion/completions/tln"),
		(Zsh, "/home/u/.local/share/zsh/site-functions/_tln"),
		(Fish, "/home/u/.config/fish/completions/tln.fish"),
	]
	bad_completion = completions.keep_if(|(shell, path)| Setup.completion_path({ home, shell }) != path).map(|(shell, path)| (path, Setup.completion_path({ home, shell })))
	dbg bad_shell
	dbg bad_completion
	bad_shell == [] and bad_completion == []
}

# R-RM8, R-ST17, R-ST18 (slice 275, 3.3 and 3.4): `candidates` is every known profile file, the list of R-RM8, in one order (a proposal: the order of the table of 3.4). `tln setup` reads all of them in one `read_files!`,
# and `tln tool rm talon --remove-tools` strips all of them. `<z>` is `ZDOTDIR` when it is set and not empty, else `HOME`. When `<z>` is not `HOME`, the zsh files of both dirs are in the list (the `ZDOTDIR` of the day of setup is not known).
expect {
	home = "/home/u"
	same = ["/home/u/.profile", "/home/u/.bash_profile", "/home/u/.bash_login", "/home/u/.bashrc", "/home/u/.zprofile", "/home/u/.zshrc", "/home/u/.config/fish/conf.d/talon.fish"]
	rows = [
		("no ZDOTDIR (the empty text)", "", same),
		("ZDOTDIR is HOME", home, same),
		(
			"ZDOTDIR is another dir: the zsh files of both dirs",
			"/home/u/.config/zsh",
			["/home/u/.profile", "/home/u/.bash_profile", "/home/u/.bash_login", "/home/u/.bashrc", "/home/u/.config/zsh/.zprofile", "/home/u/.config/zsh/.zshrc", "/home/u/.zprofile", "/home/u/.zshrc", "/home/u/.config/fish/conf.d/talon.fish"],
		),
	]
	bad = rows.keep_if(|(_, zdotdir, want)| Setup.candidates({ home, zdotdir }) != want).map(|(label, zdotdir, want)| (label, want, Setup.candidates({ home, zdotdir })))
	# `profiles` (R-RM8, the list of `tln tool rm talon`) is the same list.
	bad_profiles = rows.keep_if(|(_, zdotdir, want)| Setup.profiles({ home, zdotdir }) != want).map(|(label, _, _)| label)
	dbg bad
	dbg bad_profiles
	bad == [] and bad_profiles == []
}

# R-ST18 (slice 275, 3.1, Q655-a, Q655-d, Q655-h): the files that setup writes, in this order, by the shell. Each shell gets `~/.profile` (the `Sh` form, also for zsh and fish). bash: `.profile`, the first that exists of `.bash_profile` and
# `.bash_login`, then `.bashrc`; Talon never adds a `.bash_profile` or `.bash_login` that does not exist (a new one stops bash login from reading `.profile`). zsh: `.profile`, `<z>/.zprofile`, `<z>/.zshrc` (not `.zshenv`, Q655-d).
# fish: `.profile`, then `conf.d/talon.fish` (the `Fish` form). The sh family and an unknown shell (or no `SHELL`): only `.profile`.
expect {
	home = "/home/u"
	sh = |path| { path, form: Sh }
	fish = |path| { path, form: Fish }
	profile = sh("/home/u/.profile")
	bashrc = sh("/home/u/.bashrc")
	rows = [
		("bash, no .bash_profile and no .bash_login: none is made", Ok(Bash), "", [], [profile, bashrc]),
		("bash, .bashrc exists", Ok(Bash), "", ["/home/u/.bashrc"], [profile, bashrc]),
		("bash with .bash_profile", Ok(Bash), "", ["/home/u/.bash_profile", "/home/u/.bashrc"], [profile, sh("/home/u/.bash_profile"), bashrc]),
		("bash with .bash_login only", Ok(Bash), "", ["/home/u/.bash_login"], [profile, sh("/home/u/.bash_login"), bashrc]),
		("bash with both: the first only (.bash_profile)", Ok(Bash), "", ["/home/u/.bash_login", "/home/u/.bash_profile"], [profile, sh("/home/u/.bash_profile"), bashrc]),
		("bash: a .bash_profile in ZDOTDIR does not count", Ok(Bash), "/z", ["/z/.bash_profile"], [profile, bashrc]),
		("zsh, no ZDOTDIR", Ok(Zsh), "", [], [profile, sh("/home/u/.zprofile"), sh("/home/u/.zshrc")]),
		("zsh, ZDOTDIR is set: .zprofile and .zshrc there, .profile in HOME", Ok(Zsh), "/home/u/.config/zsh", [], [profile, sh("/home/u/.config/zsh/.zprofile"), sh("/home/u/.config/zsh/.zshrc")]),
		("zsh: an existing .bash_profile is not a target", Ok(Zsh), "", ["/home/u/.bash_profile"], [profile, sh("/home/u/.zprofile"), sh("/home/u/.zshrc")]),
		("fish", Ok(Fish), "", [], [profile, fish("/home/u/.config/fish/conf.d/talon.fish")]),
		("sh, dash, ash: .profile only", Ok(Posix), "", ["/home/u/.bashrc", "/home/u/.bash_profile"], [profile]),
		("Q655-h: an unknown shell or no SHELL: .profile only", Err(Unknown), "/z", ["/home/u/.bash_profile"], [profile]),
	]
	got = |shell, zdotdir, exists| Setup.target_files({ home, zdotdir, shell, exists })
	bad = rows.keep_if(|(_, shell, zdotdir, exists, want)| got(shell, zdotdir, exists) != want).map(|(label, shell, zdotdir, exists, want)| (label, want, got(shell, zdotdir, exists)))
	dbg bad
	bad == []
}

# R-ST19, R-ST4 (slice 275, 3.2, Q655-b option A): one line in each file, with the marker comment at the end (`tln tool rm talon` finds it, CLI 6.5). The sh form (sh, bash, zsh) adds the dir only when it is not a part of `PATH`, so a file
# that sources another (Ubuntu `.profile` sources `.bashrc`) gives the dir one time. The fish form is `fish_add_path` (idempotent by itself). The text is the proposal of the slice file (TW24).
expect {
	dir = "/home/u/.local/bin"
	sh = Setup.path_line({ form: Sh, dir })
	fish = Setup.path_line({ form: Fish, dir })
	want_sh = "case \":\$PATH:\" in *\":/home/u/.local/bin:\"*) ;; *) export PATH=\"/home/u/.local/bin:\$PATH\" ;; esac # talon: added by tln setup"
	want_fish = "fish_add_path \"/home/u/.local/bin\" # talon: added by tln setup"
	dbg (sh, fish)
	sh == want_sh and fish == want_fish and !sh.contains("\n") and !fish.contains("\n")
}

# R-ST4, R-ST12, R-ST17, R-ST19 (slice 275, Q655-c): the edit of one profile file, and of the file of `GITHUB_PATH` (unchanged). A file with a marker line in the new form: `Keep`. A marker line that is exactly the old line of 0.0.1
# (`export PATH="<dir>:$PATH" # talon: added by tln setup`, the same dir) is replaced with the new line at the same place; the other lines and the line ends stay. A marker line with any other text is kept (`Keep`). No marker: the line
# is added at the end, with a line end before it when the old text has no last line end. No file: the line alone.
expect {
	dir = "/home/u/.local/bin"
	line = "case \":\$PATH:\" in *\":${dir}:\"*) ;; *) export PATH=\"${dir}:\$PATH\" ;; esac # talon: added by tln setup"
	old = "export PATH=\"${dir}:\$PATH\" # talon: added by tln setup"
	fish = "fish_add_path \"${dir}\" # talon: added by tln setup"
	profile = |form, existing| Setup.profile_edit({ form, dir, existing })
	github = |existing| Setup.github_edit({ dir, existing })
	profile_rows = [
		("R-ST4: no file", Sh, Err(NotFound), Write("${line}\n")),
		("an empty file", Sh, Ok(""), Write("${line}\n")),
		("a text with a last line end", Sh, Ok("alias a=b\n"), Write("alias a=b\n${line}\n")),
		("a text with no last line end", Sh, Ok("alias a=b"), Write("alias a=b\n${line}\n")),
		("R-ST12: the new line is there", Sh, Ok("alias a=b\n${line}\nalias c=d\n"), Keep),
		("R-ST17, Q655-c: the old line is replaced at the same place", Sh, Ok("alias a=b\n${old}\nalias c=d\n"), Write("alias a=b\n${line}\nalias c=d\n")),
		("Q655-c: the old line is the only line", Sh, Ok("${old}\n"), Write("${line}\n")),
		("Q655-c: the old line is last, with no line end: still no line end", Sh, Ok("x=1\n${old}"), Write("x=1\n${line}")),
		("Q655-c: an old line with another dir is not the exact old form: kept", Sh, Ok("export PATH=\"/old/bin:\$PATH\" # talon: added by tln setup\n"), Keep),
		("Q655-c: a changed old line (indented) is kept", Sh, Ok("  ${old}\n"), Keep),
		("Q655-c: a marker line with other text is kept", Sh, Ok("export PATH=\"${dir}:\$PATH:/x\" # talon: added by tln setup\n"), Keep),
		("the dir without the marker is not the line of Talon", Sh, Ok("export PATH=\"${dir}:\$PATH\"\n"), Write("export PATH=\"${dir}:\$PATH\"\n${line}\n")),
		("fish: no file", Fish, Err(NotFound), Write("${fish}\n")),
		("fish: the line is there", Fish, Ok("${fish}\n"), Keep),
	]
	github_rows = [
		("R-ST4: no file", Err(NotFound), Write("${dir}\n")),
		("an empty file", Ok(""), Write("${dir}\n")),
		("other lines, a last line end", Ok("/a/bin\n"), Write("/a/bin\n${dir}\n")),
		("other lines, no last line end", Ok("/a/bin"), Write("/a/bin\n${dir}\n")),
		("R-ST12: the dir is a line", Ok("/a/bin\n${dir}\n"), Keep),
		("a longer path is not the dir", Ok("${dir}/x\n"), Write("${dir}/x\n${dir}\n")),
	]
	bad_profile = profile_rows.keep_if(|(_, form, existing, want)| profile(form, existing) != want).map(|(label, form, existing, want)| (label, want, profile(form, existing)))
	bad_github = github_rows.keep_if(|(_, existing, want)| github(existing) != want).map(|(label, existing, want)| (label, want, github(existing)))
	dbg bad_profile
	dbg bad_github
	bad_profile == [] and bad_github == []
}

# R-ST4, R-ST17, R-NI14 (slice 275, 3.3, Q655-g): the plan of the `PATH` step. `M` = the read files (all candidates) that have the marker. `W` = the targets whose edit is a `Write` (no marker, or the exact old line of Q655-c).
#
# | On `PATH` | `M` | `W` | Result |
# | --- | --- | --- | --- |
# | no | any | not empty | `Pending` with each file of `W`, in the order of the targets (one prompt R-NI14 for all) |
# | no | any | empty | `Present` |
# | yes | empty | any | `OnPath`: no write (the user manages `PATH`) |
# | yes | not empty | not empty | `Pending` (repair: Talon completes its own set) |
# | yes | not empty | empty | `Present` |
expect {
	dir = "/home/u/.local/bin"
	line = "case \":\$PATH:\" in *\":${dir}:\"*) ;; *) export PATH=\"${dir}:\$PATH\" ;; esac # talon: added by tln setup"
	old = "export PATH=\"${dir}:\$PATH\" # talon: added by tln setup"
	fish = "fish_add_path \"${dir}\" # talon: added by tln setup"
	profile = "/home/u/.profile"
	bashrc = "/home/u/.bashrc"
	zshrc = "/home/u/.zshrc"
	talon_fish = "/home/u/.config/fish/conf.d/talon.fish"
	bash_targets = [{ path: profile, form: Sh }, { path: bashrc, form: Sh }]
	fish_targets = [{ path: profile, form: Sh }, { path: talon_fish, form: Fish }]
	# The reads of all candidates (a file that is not there is `NotFound`).
	reads = |pairs| ["/home/u/.profile", "/home/u/.bash_profile", "/home/u/.bash_login", bashrc, "/home/u/.zprofile", zshrc, talon_fish].map(
		|path| match pairs.find_first(|(p, _)| p == path) {
			Ok((_, text)) => (path, Ok(text))
			Err(_) => (path, Err(NotFound))
		},
	)
	plan = |on_path, target_files, pairs| Setup.path_plan({ on_path, dir, target_files, files: reads(pairs) })
	skel = "# ~/.profile of /etc/skel\nif [ -d \"\$HOME/.local/bin\" ] ; then\n    PATH=\"\$HOME/.local/bin:\$PATH\"\nfi\n"
	rows = [
		("R-ST4: not on PATH, no file: both files, in order", plan(Bool.False, bash_targets, []), Pending([{ path: profile, content: "${line}\n" }, { path: bashrc, content: "${line}\n" }])),
		("not on PATH, .bashrc has the line: only .profile", plan(Bool.False, bash_targets, [(bashrc, "x=1\n${line}\n")]), Pending([{ path: profile, content: "${line}\n" }])),
		("not on PATH, each target has the line: Present", plan(Bool.False, bash_targets, [(profile, "${line}\n"), (bashrc, "${line}\n")]), Present),
		("R-ST17, Q655-g: on PATH, no marker anywhere (the skel .profile adds the dir): OnPath, no write", plan(Bool.True, bash_targets, [(profile, skel), (bashrc, "alias a=b\n")]), OnPath),
		("R-ST17: on PATH, no file at all: OnPath", plan(Bool.True, bash_targets, []), OnPath),
		(
			"R-ST17: on PATH, the new line in .bashrc only (an install of 0.0.2 before .profile): .profile is added",
			plan(Bool.True, bash_targets, [(profile, skel), (bashrc, "alias a=b\n${line}\n")]),
			Pending([{ path: profile, content: "${skel}${line}\n" }]),
		),
		(
			"R-ST17, Q655-c: on PATH, the old line of 0.0.1 in .bashrc: .profile is added and the .bashrc line is rewritten in its place",
			plan(Bool.True, bash_targets, [(bashrc, "alias a=b\n${old}\nalias c=d\n")]),
			Pending([{ path: profile, content: "${line}\n" }, { path: bashrc, content: "alias a=b\n${line}\nalias c=d\n" }]),
		),
		("R-ST17: on PATH, the marker in each target: Present", plan(Bool.True, bash_targets, [(profile, "${line}\n"), (bashrc, "${line}\n")]), Present),
		(
			"R-ST17: on PATH, the marker in a file that is not a target (.zshrc of an old zsh setup) also counts: the bash targets are added",
			plan(Bool.True, bash_targets, [(zshrc, "${old}\n")]),
			Pending([{ path: profile, content: "${line}\n" }, { path: bashrc, content: "${line}\n" }]),
		),
		("fish: not on PATH, .profile has the line: only talon.fish, in the fish form", plan(Bool.False, fish_targets, [(profile, "${line}\n")]), Pending([{ path: talon_fish, content: "${fish}\n" }])),
		("not on PATH, a marker line with another dir in .profile is kept", plan(Bool.False, [{ path: profile, form: Sh }], [(profile, "export PATH=\"/old/bin:\$PATH\" # talon: added by tln setup\n")]), Present),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-NI14 (slice 275, 3.3): one prompt for all files of `W`, default yes. The question and the answer line name each file, in the order of the targets, with `, ` between them (a proposal, TW24). The answer is one for all files.
expect {
	dir = "/home/u/.local/bin"
	two = Consent.setup_modify_path({ dir, files: ["/home/u/.profile", "/home/u/.bashrc"] })
	one = Consent.setup_modify_path({ dir, files: ["/home/u/.config/fish/conf.d/talon.fish"] })
	rows = [
		(two.id, "modify-path"),
		(two.question, "Add /home/u/.local/bin to PATH in /home/u/.profile, /home/u/.bashrc?"),
		((two.answer_line)(Yes), "adding /home/u/.local/bin to PATH in /home/u/.profile, /home/u/.bashrc"),
		((two.answer_line)(No), "not adding /home/u/.local/bin to PATH"),
		(one.question, "Add /home/u/.local/bin to PATH in /home/u/.config/fish/conf.d/talon.fish?"),
		((one.answer_line)(Yes), "adding /home/u/.local/bin to PATH in /home/u/.config/fish/conf.d/talon.fish"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == [] and two.default == Yes and two.kind == Default
}

# R-ST5, R-ST12: the completion text. It names each command of CLI 1 and the subcommands of `roc`, `tool` and `cache` (the words that `Args` knows), and it is the same text on each call (so a second setup writes nothing). The form of each shell is a proposal
# (question Q6): bash has `complete -F`, zsh starts with `#compdef tln`, fish has `complete -c tln`.
expect {
	commands = ["init", "install", "remove", "update", "upgrade", "outdated", "why", "probe", "list", "patch", "verify", "x", "publish", "audit", "roc", "tool", "cache", "setup", "yank", "move", "share"]
	subs = ["link", "use", "default", "rebuild", "gc", "clean", "dir"]
	words_of = |text| text.replace_each("\"", " ").replace_each("'", " ").replace_each("(", " ").replace_each(")", " ").replace_each(";", " ").replace_each("\n", " ").replace_each("\t", " ").split_on(" ")
	missing = |text| commands.concat(subs).keep_if(|word| !words_of(text).contains(word))
	bash = Setup.completion(Bash)
	zsh = Setup.completion(Zsh)
	fish = Setup.completion(Fish)
	dbg (missing(bash), missing(zsh), missing(fish))
	missing(bash) == [] and missing(zsh) == [] and missing(fish) == []
		and bash.contains("complete -F _tln tln") and zsh.starts_with("#compdef tln\n") and fish.contains("complete -c tln")
		and Setup.completion(Bash) == bash and bash != zsh and zsh != fish
}

# R-HF11, R-ST4, R-LY9: the Windows `Path` edit as a command line. `powershell -NoProfile -NonInteractive -Command <script>`. The dir is in the variable `TALON_BIN_DIR`, not in the script: a dir with a space, a quote, `$` or `%` needs no quoting, and the script
# is the same for each dir. The script reads the value with no expansion of `%VAR%` (`DoNotExpandEnvironmentNames`), writes it as `REG_EXPAND_SZ` (`ExpandString`), sends `WM_SETTINGCHANGE`, and never uses `setx` (it cuts the value at 1024 characters).
# `Add` and `Remove` are 2 scripts.
expect {
	dir = "C:\\Users\\A B\\it's\\%X%\\$y\\.local\\bin"
	add = Setup.windows_path({ dir, op: Add })
	remove = Setup.windows_path({ dir, op: Remove })
	other = Setup.windows_path({ dir: "D:\\bin", op: Add })
	script = |cmd| match cmd.argv {
		["powershell", "-NoProfile", "-NonInteractive", "-Command", text] => text
		_ => ""
	}
	has_all = |text| ["GetValue('Path', '', 'DoNotExpandEnvironmentNames')", "ExpandString", "WM_SETTINGCHANGE", "TALON_BIN_DIR"].all(|word| text.contains(word))
	registry = |text| text.contains("CurrentUser") and text.contains("'Environment'")
	dbg (add.argv.len(), add.env, remove.env)
	add.argv.len() == 5 and script(add) != "" and has_all(script(add)) and registry(script(add))
		and !script(add).contains("setx") and !script(add).contains(dir) and !script(add).contains("A B")
		and add.env == [("TALON_BIN_DIR", dir)] and remove.env == [("TALON_BIN_DIR", dir)]
		and script(add) == script(other) and script(add) != script(remove) and has_all(script(remove))
}

# R-ST1, R-ST11, R-TF1, R-TF2, R-TF3, R-TF6: the tool names in `tools.json` (question Q1: the form is a proposal). The names are the keys of the object `tools`, in the order of the text. No `tools` field gives no tool. A field that Talon does not know
# is no problem (R-TF2). A text that does not parse, or has no integer `format`, a `format` above 1, and a `tools` that is not an object are `Input` (exit 19). The file is named in the message.
expect {
	path = "/d/talon/tools.json"
	input = |text| Err(Fail.new(Input, text))
	rows = [
		("R-ST1: 2 tools, in order", "{\"format\":1,\"tools\":{\"foo\":{\"bin\":\"foo\"},\"bar\":{}}}", Ok(["foo", "bar"])),
		("the entry talon is a name like the others", "{\"format\":1,\"tools\":{\"talon\":{},\"foo\":{}}}", Ok(["talon", "foo"])),
		("no tools field", "{\"format\":1}", Ok([])),
		("an empty object", "{\"format\":1,\"tools\":{}}", Ok([])),
		("R-TF2: a field that Talon does not know", "{\"format\":1,\"next\":[1],\"tools\":{\"foo\":{}}}", Ok(["foo"])),
		("R-TF6: not JSON", "tools", input("${path}: the content does not parse")),
		("R-TF6: an array", "[]", input("${path}: the content does not parse")),
		("R-TF1: no format", "{\"tools\":{}}", input("${path}: the content does not parse")),
		("R-TF3: a newer format", "{\"format\":2,\"tools\":{}}", input("${path}: format 2 is newer than this tln (format 1). Run: tln tool update talon, or move ${path} away to start fresh")),
		("tools is not an object", "{\"format\":1,\"tools\":[\"foo\"]}", input("${path}: tools is not an object")),
	]
	bad = rows.keep_if(|(_, text, want)| Setup.tool_names({ path, text }) != want).map(|(label, text, want)| (label, want, Setup.tool_names({ path, text })))
	dbg bad
	bad == []
}

# R-RM8 R-ST4 (slice 051, slice 275 3.4, Q655-f): `tln tool remove talon --remove-tools` takes the lines of `tln setup` out of each candidate file (`Setup.candidates`, tested above). `profile_strip` removes each line that has the marker
# (`# talon: added by tln setup`, whatever the rest of the line: the old form, the new form, the fish form, another dir) and keeps all other lines and their order. No such line: `Keep` (nothing is written). A file that is the empty text
# after the strip (it had only Talon's lines) is `Delete`. The text of the last line does not change (a final line end stays, a missing one stays missing). A text with other lines, also only a blank line, is `Write`.
# (The flow keeps `.bash_profile` and `.bash_login` as empty files in place of `Delete`: the L2 case tool/rm8-login-files.)
expect {
	dir = "/h/.local/bin"
	line = Setup.path_line({ form: Sh, dir })
	old = "export PATH=\"${dir}:\$PATH\" # talon: added by tln setup"
	fish_line = Setup.path_line({ form: Fish, dir })
	strip = |text| match Setup.profile_strip(text) {
		Keep => "keep"
		Delete => "delete"
		Write(new) => "write ${Str.inspect(new)}"
	}
	rows = [
		("no marker: keep", strip("# mine\nalias ll='ls -l'\n"), "keep"),
		("the empty text: keep", strip(""), "keep"),
		("the line in the middle", strip("# mine\n${line}\nalias ll='ls -l'\n"), "write ${Str.inspect("# mine\nalias ll='ls -l'\n")}"),
		("the line is the last, with a line end", strip("# mine\n${line}\n"), "write ${Str.inspect("# mine\n")}"),
		("the line is the last, with no line end", strip("# mine\n${line}"), "write ${Str.inspect("# mine")}"),
		("Q655-f: only the line: delete", strip("${line}\n"), "delete"),
		("Q655-f: only the line, no line end: delete", strip(line), "delete"),
		("Q655-f: only the fish line: delete", strip("${fish_line}\n"), "delete"),
		("the old line of 0.0.1 goes too", strip("x=1\n${old}\n"), "write ${Str.inspect("x=1\n")}"),
		("the fish line", strip("# fish\n${fish_line}\n"), "write ${Str.inspect("# fish\n")}"),
		("2 lines with the marker, each goes", strip("${line}\nx\n${old}\ny\n"), "write ${Str.inspect("x\ny\n")}"),
		("Q655-f: 2 marker lines and nothing else: delete", strip("${line}\n${old}\n"), "delete"),
		("the marker with another dir", strip("# x\nexport PATH=\"/other:\$PATH\" # talon: added by tln setup\n"), "write ${Str.inspect("# x\n")}"),
		("a blank line stays, so the file is not empty: write", strip("\n${line}\n"), "write ${Str.inspect("\n")}"),
		("a line that only names talon stays", strip("# talon is nice\nexport T=1\n"), "keep"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}
