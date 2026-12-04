import lib.Args
import lib.Help

HelpTest :: [].{}

# Slice 262a (R-CM26, R-CM19, R-FL12, Design Q642, docs/slices/262-cli-ux-fixes.md section 6). The texts were made by
# research/slice-262-help/texts.py from the rule of section 6.3, so the L0 and the L2 files agree.

text_of = |lines| "${Str.join_with(lines, "\n")}\n"

general_lines = [
	"Usage: tln [flags] <command> [words]",
	"       tln help <command>    Show the usage of one command (also: tln <command> --help)",
	"",
	"Commands:",
	"  init      Make a new app or package",
	"  install   Add packages, or fetch the closure of the header (also: add, i)",
	"  remove    Remove a package (also: rm)",
	"  update    Move the packages of this project within the ranges (also: up)",
	"  upgrade   Move the packages and the compiler of this project to the newest releases",
	"  outdated  Show the current, wanted and latest versions",
	"  why       Show why a package is in the closure",
	"  probe     Probe an entry on the selected compiler",
	"  list      Show the closure (also: ls)",
	"  patch     Edit a copy of a dependency",
	"  verify    Resolve and probe, and write nothing",
	"  path      Print the directory of a header entry",
	"  run       Run a script of talon.toml",
	"  x         Build a Roc app and run it once",
	"  publish   Register a release",
	"  audit     Report yanked and changed releases",
	"  roc       Manage compilers: install, link, use, list, remove, default, update, channel",
	"  tool      Manage global tools: install, list, update, rebuild, remove",
	"  cache     Manage the cache: gc, clean, list, dir",
	"  setup     Install the roc proxy and the PATH line",
	"  yank      Yank a release",
	"  move      Set the successor of a package name",
	"  share     Show or change the sharing of test results: on, off, login, logout, forget",
	"  help      Show this text, or the usage of one command",
	"",
	"To update tln itself, run: tln tool update talon",
	"(tln upgrade changes the project, not tln.)",
	"",
	"Flags for every command:",
	"  --json  --yes  --offline  --quiet  --registry <url|direct>  --help (-h)  --version",
	"  --file <path>  The project file, for a command that uses a project",
]

install_lines = [
	"Usage: tln install [<name>[@<sel>]...] [flags]",
	"       tln install --platform <name>[@<sel>] [flags]",
	"       tln install --tool <owner/app>[@<sel>] [flags]",
	"Also: tln add, tln i, tln snatch",
	"",
	"Add packages, or fetch the closure of the header.",
	"",
	"Arguments:",
	"  <name>[@<sel>]       A package: an alias, owner/repo, host/path or a short name, with an optional selector (@1.2.3, @^1.2, @latest)",
	"  <owner/app>[@<sel>]  A Roc app on GitHub, with an optional selector",
	"",
	"Flags:",
	"  --file <path>              The project file",
	"  --frozen                   Fetch the closure of the header, and change nothing (no names only)",
	"  --no-probe                 Run no probe: use only known facts",
	"  --no-check                 Do not check the result",
	"  --snapshot <log:N|time>    Hide the releases after a registry log size or a time",
	"  --strategy highest|lowest  Choose the highest or the lowest versions",
	"  --dry-run                  Show the changes, and write nothing",
	"  --slots <n>                Run at most <n> probes at the same time",
	"  --as <alias>               The alias of the new entry (one name only)",
	"  --no-pin                   With an exact version: start there, with no pin",
	"  --platform                 The name is the platform of the app",
	"  --rename-keys              Rename the stale keys of talon.toml with no prompt",
	"  --allow-moves              Move held entries with no prompt",
	"  --allow-downloads          Download the compilers that the command needs with no prompt",
	"  --tool                     Add a project tool to [tools] of talon.toml",
	"",
	"Flags for every command: --json --yes --offline --quiet --registry <url|direct> --help",
]

roc_update_lines = [
	"Usage: tln roc update [nightly|stable|<channel>]",
	"Also: tln roc up, tln roc molt",
	"",
	"Install the newest compiler release, and move the global default to it.",
	"",
	"Arguments:",
	# Slice 269d3 (B12, F25, R-OUT2, TW24 proposal): with no channel, `roc update` stays in the line of the default compiler (RQ3 (a)): the official compilers are 2 lines now (R-NS1, Q648). The old text was `With none: the nightlies`.
	"  <channel>  nightly, stable, or the name of a user channel (tln roc channel list). With none: the line of the default compiler (releases or nightlies)",
	"",
	"Flags for every command: --json --yes --offline --quiet --registry <url|direct> --help",
]

roc_lines = [
	"Usage: tln roc <command> [words]",
	"",
	"Manage compilers.",
	"",
	"Commands:",
	"  install  Install a compiler: a nightly, a release or a git ref (also: add, i, snatch)",
	"  link     Use a local roc build under a name",
	"  use      Check the project on a compiler and write the roc: pin of the header",
	"  list     Show the installed compilers (also: ls, roost)",
	"  remove   Remove one compiler (also: rm, drop)",
	"  default  Set the global default compiler",
	"  update   Install the newest compiler and move the global default (also: up, molt)",
	"  channel  Add, remove or list compiler channels",
	"",
	"Run tln roc <command> --help for the usage of one command.",
	"Flags for every command: --json --yes --offline --quiet --registry <url|direct> --help",
]

# R-CM26 R-CM19 R-CM12 Q262-7: what help a line asks for. `--help`, `-h` or the first word `help`, before a bare `--`. The command words are found
# as `Args` finds them: a flag and its value are skipped, an alias gives the long form, the third word of `roc channel` is an operand.
# An unknown word is `Unknown` with the words as typed (the command prints the unknown-command failure, exit 2).
expect {
	rows = [
		(["--help"], General),
		(["-h"], General),
		(["help"], General),
		(["--json", "--help"], General),
		(["help", "help"], General),
		(["--help", "--version"], General),
		(["install", "--help"], Key("install")),
		(["add", "-h"], Key("install")),
		(["help", "i"], Key("install")),
		(["help", "rm"], Key("remove")),
		(["roc", "up", "-h"], Key("roc update")),
		(["help", "roc", "update"], Key("roc update")),
		(["roc", "--help"], Key("roc")),
		(["share", "--help"], Key("share")),
		(["share", "on", "-h"], Key("share on")),
		(["tool", "--help", "install"], Key("tool install")),
		(["--registry", "direct", "install", "-h"], Key("install")),
		(["--json", "install", "json", "--as", "j", "--help"], Key("install")),
		(["install", "--bogus", "--help"], Key("install")),
		(["roc", "channel", "remove", "-h"], Key("roc channel")),
		(["x", "acme/app", "--", "-h"], NoHelp),
		(["x", "acme/app", "--", "--help"], NoHelp),
		(["list"], NoHelp),
		(["--version"], NoHelp),
		(["help", "frob"], Unknown("frob")),
		(["frob", "--help"], Unknown("frob")),
		(["roc", "frob", "-h"], Unknown("roc frob")),
		(["help", "roc", "frob"], Unknown("roc frob")),
	]
	bad = rows.keep_if(|(words, want)| Help.topic(words) != want).map(|(words, want)| (words, want, Help.topic(words)))
	dbg bad
	bad == []
}

# R-CM26, UX2, UX7: the general text names `path`, `run`, the sub words of `roc` (with `channel`), `tool`, `cache` and `share`,
# the update of tln itself, `-h` and `--file` (section 6.2, approved 2026-11-23).
expect {
	dbg Help.usage
	Help.usage == text_of(general_lines)
}

# R-CM26 R-CM19: the 3 samples of section 6.3: a command, a sub command with no flag block, a group.
expect {
	got = [Help.command("install"), Help.command("roc update"), Help.command("roc")]
	want = [Ok(text_of(install_lines)), Ok(text_of(roc_update_lines)), Ok(text_of(roc_lines))]
	dbg got
	got == want
}

# R-CM26 R-CM19: a key is the long form. An alias or a word that is no command has no text.
expect {
	got = [Help.command("rm"), Help.command("add"), Help.command("frob"), Help.command(""), Help.command("roc up")]
	dbg got
	got == [Err(Unknown), Err(Unknown), Err(Unknown), Err(Unknown), Err(Unknown)]
}

# The command keys of section 6.4 (no group key).
keys = [
	"init",
	"install",
	"remove",
	"update",
	"upgrade",
	"outdated",
	"why",
	"probe",
	"list",
	"patch",
	"verify",
	"path",
	"run",
	"x",
	"publish",
	"audit",
	"yank",
	"move",
	"share",
	"share on",
	"share off",
	"share login",
	"share logout",
	"share forget",
	"roc install",
	"roc link",
	"roc use",
	"roc list",
	"roc remove",
	"roc default",
	"roc update",
	"roc channel",
	"tool install",
	"tool list",
	"tool update",
	"tool rebuild",
	"tool remove",
	"cache gc",
	"cache clean",
	"cache list",
	"cache dir",
	"setup",
]

# The fixed flag order of section 6.3 (the order of `Args.allows`). The global flags are not in it.
order = [
	"--file",
	"--frozen",
	"--no-probe",
	"--no-check",
	"--snapshot",
	"--strategy",
	"--dry-run",
	"--slots",
	"--as",
	"--no-pin",
	"--platform",
	"--ci",
	"--git",
	"--path",
	"--from-source",
	"-i",
	"--diff",
	"--tree",
	"--range",
	"--share",
	"--smoke",
	"--target",
	"--all",
	"--force",
	"--copy",
	"--rename-keys",
	"--allow-moves",
	"--probe-downloads",
	"--allow-downloads",
	"--roc",
	"--allow-unchecked",
	"--resolve",
	"--remove-tools",
	"--keep-all",
	"--replace-roc",
	"--no-modify-path",
	"--tag-prefix",
	"--reason",
	"--to",
	"--undo",
	"--ignore",
	"--tool",
	"--each",
	"--keep-going",
]

# UX16: the forms that are not built are not in the help.
not_built = |key, flag| (key == "x" and ["--git", "--path", "--resolve"].contains(flag)) or (key == "tool install" and flag == "--resolve")

# R-FL12 is the oracle: `Args.parse` takes the flag for the key (with a value word after it, which a flag with no value leaves as an operand).
allowed = |key, flag| Args.parse(key.split_on(" ").concat([flag, "v"])).is_ok()

# The first word of each line of the `Flags:` block.
flags_of = |text| {
	lines = text.split_on("\n")
	after = match lines.find_first_index(|l| l == "Flags:") {
		Ok(i) => lines.drop_first(i + 1)
		Err(_) => []
	}
	end = match after.find_first_index(|l| l == "") {
		Ok(n) => n
		Err(_) => after.len()
	}
	after.take_first(end).map(
		|l| match l.trim_start().split_first(" ") {
			Ok({ before, after: _ }) => before
			Err(_) => l.trim_start()
		},
	)
}

# R-CM26 R-FL12 UX16: for each key, the `Flags:` block lists exactly the flags that `Args` allows for it, in the fixed order,
# with no global flag and no form that is not built (no `--git`, `--path`, `--resolve` for `x`, no `--resolve` for `tool install`).
expect {
	bad = keys.keep_if(
		|key| match Help.command(key) {
			Ok(text) => flags_of(text) != order.keep_if(|f| allowed(key, f) and !not_built(key, f))
			Err(_) => Bool.True
		},
	)
	dbg bad
	bad == []
}

# R-CM26 R-FL1: each text starts with `Usage: tln <key>` and ends with the line of the global flags. `x` takes no `--json`.
expect {
	global = "Flags for every command: --json --yes --offline --quiet --registry <url|direct> --help"
	global_x = "Flags for every command: --yes --offline --quiet --registry <url|direct> --help"
	ok_text = |key, text| {
		lines = text.split_on("\n")
		last = lines.drop_last(1).last() ?? ""
		text.starts_with("Usage: tln ${key}") and text.ends_with("\n") and last == (if (key == "x") global_x else global)
	}
	bad = keys.keep_if(
		|key| match Help.command(key) {
			Ok(text) => !ok_text(key, text)
			Err(_) => Bool.True
		},
	)
	dbg bad
	bad == []
}

# UX16 R-S6: `tool rebuild` does not name `talon` (R-S6: not supported); `x` names no git form.
expect {
	rebuild = Help.command("tool rebuild") ?? ""
	x = Help.command("x") ?? ""
	got = (rebuild.contains("talon"), x.contains("--git"), x.contains("--path"), x.contains("--resolve"), (Help.command("tool install") ?? "").contains("--resolve"))
	dbg got
	got == (Bool.False, Bool.False, Bool.False, Bool.False, Bool.False)
}

# R-CM26 R-CM19: a group text lists each sub word with its long form, one line each, in the order of `Args`.
expect {
	subs = [
		("tool", ["install", "list", "update", "rebuild", "remove"]),
		("cache", ["gc", "clean", "list", "dir"]),
		("roc", ["install", "link", "use", "list", "remove", "default", "update", "channel"]),
	]
	bad = subs.keep_if(
		|(group, words)| match Help.command(group) {
			Ok(text) => !text.starts_with("Usage: tln ${group} <command> [words]\n") or !words.all(|w| text.contains("\n  ${w} "))
			Err(_) => Bool.True
		},
	)
	dbg bad
	bad == []
}

# Slice 285 (Design Q677, N29 of the naming audit): R-FL12 names `--dry-run` (own meaning), `--remove-tools` and `--keep-all` only for `tool rm talon`
# (R-RM4, R-NI10). The help of `tool remove` marks these 3 flag rows with the note `(tln tool remove talon only)`, as `--from-source` has `(tln tool update talon)`. No other flag row has it.
expect {
	note = " (tln tool remove talon only)"
	text = Help.command("tool remove") ?? ""
	rows = text.split_on("\n").keep_if(|l| l.starts_with("  -"))
	flag_of = |l| l.trim_start().split_on(" ").first() ?? ""
	marked = rows.keep_if(|l| l.ends_with(note)).map(flag_of)
	unmarked_talon = ["--dry-run", "--remove-tools", "--keep-all"].keep_if(|f| !marked.contains(f))
	extra = marked.keep_if(|f| !["--dry-run", "--remove-tools", "--keep-all"].contains(f))
	dbg (rows, unmarked_talon, extra)
	unmarked_talon == [] and extra == [] and rows.len() == 3
}

# Slice 285 (N29): the `--dry-run` row of `cache gc` and `cache clean` has no such note.
expect {
	got = ["cache gc", "cache clean"].keep_if(|k| (Help.command(k) ?? "").contains("tln tool remove talon only"))
	dbg got
	got == []
}

# ---- Slice 289 (Design Q676, R-SY1 to R-SY24): the bird synonyms in the help ----

synonyms = ["snatch", "fly", "molt", "hatch", "swoop", "drop", "roost", "land"]

# R-SY13 R-CM26: the general text shows no synonym and no line that points to them. It has the other forms of R-CM19 (`add, i`, `rm`, `up`, `ls`) as before.
# The text is cut into words at spaces and marks, so `landing` or `island` would not count as `land`.
expect {
	cut = [",", ":", "(", ")", ".", "<", ">", "|", "-", "\n", "[", "]", "@", "/", "=", "'"]
	spaced = cut.fold(Help.usage, |text, mark| text.replace_each(mark, " "))
	words = spaced.split_on(" ")
	found = synonyms.keep_if(|s| words.contains(s)).concat(if (words.contains("scout")) ["scout"] else [])
	dbg found
	found == [] and Help.usage == text_of(general_lines)
}

# R-SY14 R-CM26 (TW24 proposal for the order): the `Also:` line of a command lists the other forms of R-CM19 first, then the synonyms, as the design example
# `(also: add, i, snatch)`. The words that have no synonym (R-SY23: `upgrade`, `outdated`, `why`, `verify`, `probe`, `path`, `audit`, `patch`, `setup`, `yank`, `move`,
# `share`, `roc use`, `roc default`, `roc link`, `tool rebuild`, `cache gc`, `cache clean`, `cache dir`) have none. `roc channel` is left out (question Q289-3).
expect {
	table = [
		("init", "Also: tln hatch"),
		("install", "Also: tln add, tln i, tln snatch"),
		("remove", "Also: tln rm, tln drop"),
		("update", "Also: tln up, tln molt"),
		("list", "Also: tln ls, tln roost"),
		("run", "Also: tln fly"),
		("x", "Also: tln swoop"),
		("publish", "Also: tln land"),
		("roc install", "Also: tln roc add, tln roc i, tln roc snatch"),
		("roc list", "Also: tln roc ls, tln roc roost"),
		("roc remove", "Also: tln roc rm, tln roc drop"),
		("roc update", "Also: tln roc up, tln roc molt"),
		("tool install", "Also: tln tool add, tln tool i, tln tool snatch"),
		("tool list", "Also: tln tool ls, tln tool roost"),
		("tool remove", "Also: tln tool rm, tln tool drop"),
		("tool update", "Also: tln tool up, tln tool molt"),
		("cache list", "Also: tln cache ls, tln cache roost"),
	]
	also_of = |key| (Help.command(key) ?? "").split_on("\n").keep_if(|l| l.starts_with("Also: "))
	want_of = |key| match table.find_first(|(k, _)| k == key) {
		Ok((_, line)) => [line]
		Err(_) => []
	}
	bad = keys.keep_if(|k| k != "roc channel").keep_if(|k| also_of(k) != want_of(k)).map(|k| (k, want_of(k), also_of(k)))
	dbg bad
	bad == []
}

# R-SY14 R-CM26: a group text (`roc`, `tool`, `cache`) puts the synonyms after the other forms in the `(also: ...)` note of a sub word, and only for the sub words of the table.
expect {
	rows = [
		("roc", "install", " (also: add, i, snatch)"),
		("roc", "list", " (also: ls, roost)"),
		("roc", "remove", " (also: rm, drop)"),
		("roc", "update", " (also: up, molt)"),
		("roc", "link", ""),
		("roc", "use", ""),
		("roc", "default", ""),
		("roc", "channel", ""),
		("tool", "install", " (also: add, i, snatch)"),
		("tool", "list", " (also: ls, roost)"),
		("tool", "update", " (also: up, molt)"),
		("tool", "rebuild", ""),
		("tool", "remove", " (also: rm, drop)"),
		("cache", "gc", ""),
		("cache", "clean", ""),
		("cache", "list", " (also: ls, roost)"),
		("cache", "dir", ""),
	]
	note_of = |group, sub| {
		lines = (Help.command(group) ?? "").split_on("\n").keep_if(|l| l.starts_with("  ${sub} "))
		match lines {
			[line] => match line.split_first(" (also:") {
				Ok({ before: _, after }) => " (also:${after}"
				Err(_) => ""
			}
			_ => "no line"
		}
	}
	bad = rows.keep_if(|(g, s, want)| note_of(g, s) != want).map(|(g, s, want)| (g, s, want, note_of(g, s)))
	dbg bad
	bad == []
}

# R-SY14 R-CM26: `tln snatch --help` prints the help of `install`: the key is the long form. A synonym is not a key of `command`, as an alias is not (R-CM19).
# R-SY9: at a level where the synonym does not exist the word is unknown. `scout` is reserved and unknown (R-SY22).
expect {
	rows = [
		(["snatch", "--help"], Key("install")),
		(["help", "snatch"], Key("install")),
		(["molt", "-h"], Key("update")),
		(["drop", "--help"], Key("remove")),
		(["roost", "-h"], Key("list")),
		(["fly", "--help"], Key("run")),
		(["hatch", "-h"], Key("init")),
		(["swoop", "--help"], Key("x")),
		(["land", "-h"], Key("publish")),
		(["tool", "snatch", "-h"], Key("tool install")),
		(["tool", "molt", "--help"], Key("tool update")),
		(["tool", "drop", "-h"], Key("tool remove")),
		(["help", "tool", "roost"], Key("tool list")),
		(["roc", "snatch", "--help"], Key("roc install")),
		(["roc", "molt", "-h"], Key("roc update")),
		(["roc", "drop", "-h"], Key("roc remove")),
		(["roc", "roost", "-h"], Key("roc list")),
		(["cache", "roost", "--help"], Key("cache list")),
		(["--json", "snatch", "json", "--as", "j", "--help"], Key("install")),
		(["snatch", "--bogus", "--help"], Key("install")),
		(["cache", "snatch", "-h"], Unknown("cache snatch")),
		(["cache", "drop", "-h"], Unknown("cache drop")),
		(["tool", "fly", "-h"], Unknown("tool fly")),
		(["tool", "land", "-h"], Unknown("tool land")),
		(["roc", "hatch", "-h"], Unknown("roc hatch")),
		(["scout", "--help"], Unknown("scout")),
		(["help", "scout"], Unknown("scout")),
		(["snatch"], NoHelp),
	]
	bad = rows.keep_if(|(words, want)| Help.topic(words) != want).map(|(words, want)| (words, want, Help.topic(words)))
	dbg bad
	bad == []
}

# R-SY14 R-CM19: `command` takes the long form key only.
expect {
	got = synonyms.map(|s| Help.command(s))
	dbg got
	got.all(|r| r == Err(Unknown))
}

# R-SY13 R-SY26 R-CM28: the general text does not show `tln call`. `Help.command` has no key `call`: the menu is its own text (R-SY25).
expect {
	cut = [",", ":", "(", ")", ".", "<", ">", "|", "-", "\n", "[", "]", "@", "/", "=", "'"]
	words = cut.fold(Help.usage, |text, mark| text.replace_each(mark, " ")).split_on(" ")
	dbg words
	!words.contains("call") and Help.command("call") == Err(Unknown)
}

# R-SY14 R-CM26 (Design Q690, a proposal for the text, TW24): the help of `roc channel` names the forms of `remove` and `list` with their synonyms, in one line after the usage lines:
# the other form first, then the synonym, as in the other `Also:` lines.
expect {
	line = "Also: tln roc channel rm, tln roc channel drop (for remove); tln roc channel ls, tln roc channel roost (for list)"
	lines = (Help.command("roc channel") ?? "").split_on("\n")
	dbg lines
	lines.contains(line) and lines.keep_if(|l| l.starts_with("Also:")).len() == 1
}

# ---- Slice 289 (user decision 2026-12-04): `twig`, a synonym of the `tool` group ----

# R-SY13 R-SY14 R-SY9 (a proposal for the text, TW24): the general text does not show `twig`. The group help of `tool` has the line `Also: tln twig` after its usage line (the form of the `Also:` line of a command).
# No other group text has it. `twig` is no key of `command`.
expect {
	cut = [",", ":", "(", ")", ".", "<", ">", "|", "-", "\n", "[", "]", "@", "/", "=", "'"]
	words = cut.fold(Help.usage, |text, mark| text.replace_each(mark, " ")).split_on(" ")
	has_also = |key| (Help.command(key) ?? "").split_on("\n").keep_if(|l| l.starts_with("Also:"))
	tool_lines = (Help.command("tool") ?? "").split_on("\n")
	dbg (has_also("tool"), has_also("roc"), has_also("cache"))
	!words.contains("twig") and has_also("tool") == ["Also: tln twig"] and has_also("roc") == [] and has_also("cache") == []
		and tool_lines.take_first(2) == ["Usage: tln tool <command> [words]", "Also: tln twig"] and Help.command("twig") == Err(Unknown)
}

# R-SY14 R-SY9 R-CM26: the words that ask for help through `twig`: the key is the long form. `twig` is unknown at other levels.
expect {
	rows = [
		(["twig", "--help"], Key("tool")),
		(["help", "twig"], Key("tool")),
		(["twig", "-h"], Key("tool")),
		(["twig", "snatch", "-h"], Key("tool install")),
		(["twig", "roost", "--help"], Key("tool list")),
		(["help", "twig", "drop"], Key("tool remove")),
		(["twig", "molt", "-h"], Key("tool update")),
		(["roc", "twig", "-h"], Unknown("roc twig")),
		(["cache", "twig", "--help"], Unknown("cache twig")),
		(["twig", "fly", "-h"], Unknown("twig fly")),
	]
	bad = rows.keep_if(|(words, want)| Help.topic(words) != want).map(|(words, want)| (words, want, Help.topic(words)))
	dbg bad
	bad == []
}

# R-CM26 R-NI16 R-SH8, Design Q692 D7, Q693: `tln help share` has a long body after the description: what is sent, the machine id, the keep time, `forget`, and that reads do not need sharing. The words "compatibility" and "probe" are not in the body. The other keys have no such body. Proposal, TW24.
expect {
	body = [
		"When sharing is on, tln sends the result of a test of a public package to the registry: the package, the compiler version, the target, the tln version and the result (works, fails or crashes). It sends nothing else: no code, no file names, no system details.",
		"The registry keeps each result with a random id of this machine until you run tln share forget, or until its compiler is 12 months old. Then it keeps only the totals.",
		"Reading the registry does not need sharing.",
		"Turn sharing on with tln share on and off with tln share off. tln share shows the state.",
		"",
	]
	lines = (Help.command("share") ?? "").split_on("\n")
	at = lines.map_with_index(|l, i| (l, i)).keep_if(|(l, _)| l == "Show or change the sharing of test results.").map(|(_, i)| i).first() ?? 0
	lines.drop_first(at + 2).take_first(body.len()) == body
		and (lines.get(at + 1) ?? "x") == ""
		and !(Help.command("share on") ?? "").contains("random id")
}
