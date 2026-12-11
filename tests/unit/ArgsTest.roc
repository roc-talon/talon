import lib.Args

ArgsTest :: [].{}

# The error is one text: kind, `--json` as read, the command words as typed. (A record with a Bool as the
# error value made the pinned compiler crash in `roc test`, so the tests use a text.)
bad_text = |e| "${Str.inspect(e.fail.kind)} json=${Str.inspect(e.json)} typed=${e.typed}"

view = |words| match Args.parse(words) {
	Ok(a) => Ok(a)
	Err(e) => Err(bad_text(e))
}

shape = |words| match view(words) {
	Ok(a) => Ok((a.command, a.typed, a.operands))
	Err(e) => Err(e)
}

# R-CM19 R-CM20: a verb alias is the same command at every level. `command` has the long form.
# `typed` keeps the words as typed: the `--json` envelope names the command as typed (the design example
# of `tln add` has "command": "add").
expect {
	rows = [
		(["install"], Ok((["install"], "install", []))),
		(["add", "json"], Ok((["install"], "add", ["json"]))),
		(["i"], Ok((["install"], "i", []))),
		(["rm", "json"], Ok((["remove"], "rm", ["json"]))),
		(["remove", "json"], Ok((["remove"], "remove", ["json"]))),
		(["ls"], Ok((["list"], "ls", []))),
		(["up", "json"], Ok((["update"], "up", ["json"]))),
		(["update"], Ok((["update"], "update", []))),
		(["why", "parser"], Ok((["why"], "why", ["parser"]))),
		(["tool", "rm", "app"], Ok((["tool", "remove"], "tool rm", ["app"]))),
		(["tool", "ls"], Ok((["tool", "list"], "tool ls", []))),
		(["tool", "i", "owner/app"], Ok((["tool", "install"], "tool i", ["owner/app"]))),
		(["tool", "up", "app"], Ok((["tool", "update"], "tool up", ["app"]))),
		(["roc", "rm", "id"], Ok((["roc", "remove"], "roc rm", ["id"]))),
		(["roc", "i", "ref"], Ok((["roc", "install"], "roc i", ["ref"]))),
		(["roc", "up"], Ok((["roc", "update"], "roc up", []))),
		(["cache", "ls"], Ok((["cache", "list"], "cache ls", []))),
	]
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg bad
	bad == []
}

# R-FL1 R-FL2 R-FL3 R-FL4 R-FL6 R-CM12: the global flags work before and after the command words.
# A flag with a value takes the next word. Other flags go to `options` in the order of the line.
# Words after a bare `--` are never parsed.
expect {
	got = |words| match view(words) {
		Ok(a) => Ok((a.json, a.yes, a.offline, a.quiet, a.registry, a.file, a.operands, a.options, a.passthrough))
		Err(e) => Err(e)
	}
	none = Err(Unset)
	rows = [
		(["--json", "list"], Ok((Bool.True, Bool.False, Bool.False, Bool.False, none, none, [], [], []))),
		(["list", "--json"], Ok((Bool.True, Bool.False, Bool.False, Bool.False, none, none, [], [], []))),
		(["list", "--yes", "--offline", "--quiet"], Ok((Bool.False, Bool.True, Bool.True, Bool.True, none, none, [], [], []))),
		(["--registry", "direct", "list"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, Ok("direct"), none, [], [], []))),
		(["list", "--registry", "https://r.example"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, Ok("https://r.example"), none, [], [], []))),
		(["install", "json", "--file", "app/main.roc"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, none, Ok("app/main.roc"), ["json"], [], []))),
		(["install", "--as", "j", "json"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, none, none, ["json"], [("--as", Ok("j"))], []))),
		(["add", "--no-pin", "json@=1.0.0", "--no-check"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, none, none, ["json@=1.0.0"], [("--no-pin", none), ("--no-check", none)], []))),
		(["x", "owner/app", "--", "--json", "-i"], Ok((Bool.False, Bool.False, Bool.False, Bool.False, none, none, ["owner/app"], [], ["--json", "-i"]))),
	]
	bad = rows.keep_if(|(words, want)| got(words) != want).map(|(words, want)| (words, want, got(words)))
	dbg bad
	bad == []
}

# R-FL12 R-FL6 R-FL7 R-FL1 R-EC2 R-E2: a flag that the command does not take is a usage failure (kind Usage).
# A command that is not known is a usage failure too. The error has `--json` as far as it was read,
# and the command words as typed. The messages are a proposal (TW24).
expect {
	usage = |json, typed| Err("Usage json=${Str.inspect(json)} typed=${typed}")
	only_kind = |words| match view(words) {
		Ok(_) => Ok({})
		Err(text) => Err(text)
	}
	rows = [
		(["frobnicate"], usage(Bool.False, "frobnicate")),
		(["--json", "frobnicate"], usage(Bool.True, "frobnicate")),
		(["frobnicate", "--json"], usage(Bool.True, "frobnicate")),
		(["tool", "frob"], usage(Bool.False, "tool frob")),
		(["list", "--frobnicate"], usage(Bool.False, "list")),
		(["list", "--json", "--frobnicate"], usage(Bool.True, "list")),
		(["list", "--strategy", "lowest"], usage(Bool.False, "list")),
		(["why", "parser", "--slots", "2"], usage(Bool.False, "why")),
		(["cache", "gc", "--file", "main.roc"], usage(Bool.False, "cache gc")),
		(["cache", "gc", "--all"], usage(Bool.False, "cache gc")),
		(["install", "--force"], usage(Bool.False, "install")),
		# R-FL12 (slice 024b, G4 of slice 024): `--copy` is a flag of `roc link` only.
		(["install", "json", "--copy"], usage(Bool.False, "install")),
		(["roc", "install", "--copy", "nightly-2026-10-09-258ab27"], usage(Bool.False, "roc install")),
		(["roc", "rm", "--copy", "link-dev"], usage(Bool.False, "roc rm")),
		(["remove", "json", "--copy"], usage(Bool.False, "remove")),
		(["roc", "link", "--copy=yes", "dev", "p"], usage(Bool.False, "roc link")),
		(["roc", "link", "--frobnicate", "dev", "p"], usage(Bool.False, "roc link")),
		(["remove", "json", "--as", "x"], usage(Bool.False, "remove")),
		(["x", "owner/app", "--json"], usage(Bool.True, "x")),
		(["--registry"], usage(Bool.False, "")),
		(["install", "--as"], usage(Bool.False, "install")),
	]
	bad = rows.keep_if(|(words, want)| only_kind(words) != want).map(|(words, want)| (words, want, only_kind(words)))
	dbg bad
	bad == []
}

# R-FL12 R-FL7 R-FL6 R-NI4 R-NI5 (slice 025: the answer flags of the download prompts): the flags that the design names for a command are accepted.
# Resolve flags: install, remove, update, upgrade, verify, and `--slots` also for probe, tool install and x.
# `--file`: the commands that use a project (R-PD14). `--dry-run` has its own meaning for cache gc and clean.
expect {
	accepted = [
		["install", "--frozen"],
		["install", "json", "--no-probe", "--dry-run", "--strategy", "highest", "--slots", "4", "--snapshot", "log:5"],
		["add", "json", "--platform", "--as", "j", "--rename-keys", "--allow-moves"],
		# R-AD29 R-FL12 (slice 290, Design Q678): `--platform=<ref>` on install and add
		["install", "--platform=acme/pf@0.2.0"],
		["add", "--platform=acme/pf", "--as", "base", "--allow-moves"],
		["remove", "json", "--force", "--no-check"],
		["rm", "json", "--file", "main.roc"],
		["update", "-i"],
		["up", "json", "--strategy", "lowest", "--no-pin", "--allow-moves"],
		["upgrade", "--strategy", "highest", "--allow-moves"],
		["verify", "--strategy", "lowest", "--slots", "2"],
		["install", "--allow-downloads"],
		["add", "json", "--allow-downloads"],
		["update", "json", "--allow-downloads"],
		["remove", "json", "--allow-downloads"],
		["verify", "--allow-downloads"],
		# R-FL12 R-NI4 (slice 069): `--probe-downloads` is for `upgrade`, `probe` and `init` only
		["upgrade", "--probe-downloads", "--allow-downloads", "--yes"],
		["probe", "--probe-downloads", "--slots", "2"],
		["list", "--tree", "--file", "main.roc"],
		["ls", "--tree"],
		["why", "parser", "--file", "main.roc"],
		["probe", "--slots", "2"],
		["roc", "link", "dev", "../roc/zig-out/bin/roc"],
		["roc", "link", "--copy", "fix-1", "../roc/zig-out/bin/roc", "--json"],
		["roc", "link", "--copy", "--force", "fix-1", "p", "--yes", "--quiet"],
		["roc", "update"],
		["roc", "up", "--json", "--yes", "--offline", "--quiet"],
		["roc", "use", "nightly-2026-10-14-38a3029", "--file", "p/main.roc", "--allow-downloads", "--json", "--yes", "--quiet", "--offline"],
		["roc", "use", "@-1"],
		["cache", "gc", "--dry-run"],
		["cache", "clean", "--all", "--dry-run"],
		["tool", "install", "owner/app", "--as", "app", "--slots", "2"],
		["--quiet", "--json", "--yes", "--offline", "--registry", "direct", "list"],
		# R-CM1 R-FL12 (slice 041): `--platform` and `--ci` for init
		["init"],
		["init", "package", "--ci", "none", "--json", "--yes", "--quiet", "--offline"],
		["init", "app", "--platform", "acme/pfx", "--ci", "github"],
		["init", "--allow-downloads", "--probe-downloads", "--yes"],
		# R-CM25 R-FL6 R-PD14 (slice 055): `path` takes one alias and the global flags, and `--file` (it uses a project)
		["path", "pf"],
		["path", "pf", "--file", "p/main.roc", "--json", "--yes", "--quiet", "--offline"],
	]
	bad = accepted.keep_if(|words| Args.parse(words).is_err())
	dbg bad
	bad == []
}

# R-FL12 R-NI5 R-DL5 Q719 (slice 311): `tool install` and `x` take `--allow-downloads`. It answers only the unpack download (R-FE4), not the pin download (R-NI8). Red until Args allows it. `tool update` and `tool rebuild` take it already (Design Q679).
expect {
	accepted = [
		["tool", "install", "acme/app", "--allow-downloads"],
		["tool", "install", "acme/app@1.0.0", "--allow-downloads", "--roc", "pinned", "--yes"],
		["x", "acme/app", "--allow-downloads"],
		["x", "acme/app", "--allow-downloads", "--roc", "installed"],
		["tool", "update", "--allow-downloads"],
		["tool", "rebuild", "--allow-downloads"],
	]
	bad = accepted.keep_if(|words| Args.parse(words).is_err())
	dbg bad
	bad == []
}

# R-FL12 R-EC2: the failure message names the flag and the command in the long form (R-CM19).
expect {
	msg = |words| match Args.parse(words) {
		Ok(_) => ""
		Err(e) => e.fail.message
	}
	msgs = [
		msg(["frobnicate"]),
		msg(["tool", "frob"]),
		msg(["rm", "json", "--tree"]),
		msg(["list", "--frobnicate"]),
		msg(["cache", "gc", "--file", "main.roc"]),
		msg(["--registry"]),
		msg(["list", "--allow-downloads"]),
		msg(["roc", "install", "@latest", "--allow-downloads"]),
		msg(["cache", "gc", "--probe-downloads"]),
		msg(["roc", "update", "--file", "main.roc"]),
		msg(["roc", "up", "--allow-downloads"]),
		msg(["roc", "use", "nightly-2026-10-14-38a3029", "--no-check"]),
		msg(["roc", "use", "nightly-2026-10-14-38a3029", "--probe-downloads"]),
		# R-FL7 R-FL12 R-IN3 (slice 041, answer of Q3): `init` takes the consent flags (R-DL1 to R-DL6) and no other resolve flag
		msg(["init", "--dry-run"]),
		msg(["init", "--no-check"]),
		msg(["init", "--no-probe"]),
		msg(["init", "--strategy", "highest"]),
		msg(["init", "--snapshot", "2026-10-01T00:00:00Z"]),
		msg(["init", "--file", "main.roc"]),
		msg(["install", "--ci", "none"]),
		# R-FL7 R-FL12 R-PTH2 (slice 055): `path` fetches but resolves nothing, so it takes no resolve flag
		msg(["path", "pf", "--frozen"]),
		msg(["path", "pf", "--dry-run"]),
		msg(["path", "pf", "--allow-downloads"]),
		# R-FL12 R-NI4 (slice 069): the commands that resolve hold the nightly, so they have no optional download: `--probe-downloads` is exit 2
		msg(["install", "--probe-downloads"]),
		msg(["add", "json", "--probe-downloads"]),
		msg(["i", "json", "--probe-downloads"]),
		msg(["remove", "json", "--probe-downloads"]),
		msg(["update", "json", "--probe-downloads"]),
		msg(["verify", "--probe-downloads", "--allow-downloads"]),
		msg(["tool", "install", "acme/app", "--probe-downloads"]),
		msg(["x", "acme/app", "--probe-downloads"]),
		msg(["path", "pf", "--probe-downloads"]),
	]
	dbg msgs
	msgs == [
		"unknown command 'frobnicate'",
		"unknown command 'tool frob'",
		"flag '--tree' is not for 'remove'",
		"flag '--frobnicate' is not for 'list'",
		"flag '--file' is not for 'cache gc'",
		"flag '--registry' needs a value",
		"flag '--allow-downloads' is not for 'list'",
		"flag '--allow-downloads' is not for 'roc install'",
		"flag '--probe-downloads' is not for 'cache gc'",
		"flag '--file' is not for 'roc update'",
		"flag '--allow-downloads' is not for 'roc update'",
		"flag '--no-check' is not for 'roc use'",
		"flag '--probe-downloads' is not for 'roc use'",
		"flag '--dry-run' is not for 'init'",
		"flag '--no-check' is not for 'init'",
		"flag '--no-probe' is not for 'init'",
		"flag '--strategy' is not for 'init'",
		"flag '--snapshot' is not for 'init'",
		"flag '--file' is not for 'init'",
		"flag '--ci' is not for 'install'",
		"flag '--frozen' is not for 'path'",
		"flag '--dry-run' is not for 'path'",
		"flag '--allow-downloads' is not for 'path'",
		"flag '--probe-downloads' is not for 'install'",
		"flag '--probe-downloads' is not for 'install'",
		"flag '--probe-downloads' is not for 'install'",
		"flag '--probe-downloads' is not for 'remove'",
		"flag '--probe-downloads' is not for 'update'",
		"flag '--probe-downloads' is not for 'verify'",
		"flag '--probe-downloads' is not for 'tool install'",
		"flag '--probe-downloads' is not for 'x'",
		"flag '--probe-downloads' is not for 'path'",
	]
}

# R-AD29 R-FL12 (Design Q687): `--platform=<ref>` on a command that R-FL12 does not name for `--platform` gives the text of R-FL12 (the flag is not allowed), not `takes no value`. `init` is unchanged: it takes `--platform=<ref>`.
expect {
	rows = [
		(["remove", "json", "--platform=a/b"], "flag '--platform' is not for 'remove'"),
		(["update", "--platform=a/b"], "flag '--platform' is not for 'update'"),
		(["verify", "--platform=a/b"], "flag '--platform' is not for 'verify'"),
		(["list", "--platform=a/b"], "flag '--platform' is not for 'list'"),
		(["init", "--platform=a/b"], ""),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# R-FL12 R-IN1 R-AD29 (Design Q687: `init` is unchanged; slice 290 gap tests): `init --platform` has a value. With no value it is exit 2 (`needs a value`). The value as a next word or after `=` parses. An empty inline value parses in `Args` (as at HEAD, `(Ok(value), _)` has no check of the text): `Init` then refuses the name (InitTest).
expect {
	rows = [
		(["init", "--platform"], "flag '--platform' needs a value"),
		(["init", "--platform", "--ci", "none"], "flag '--platform' needs a value"),
		(["init", "--platform", "a/b"], ""),
		(["init", "--platform=a/b"], ""),
		(["init", "--platform="], ""),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# R-IN1 (slice 290 gap test): the value of `init --platform` is in the options (`init --platform a/b` and `init --platform=a/b` give the same line).
expect {
	a = Args.parse(["init", "--platform", "a/b"])
	b = Args.parse(["init", "--platform=a/b"])
	c = Args.parse(["init", "--platform", "c/d"])
	a.is_ok() and a == b and a != c
}

# Slice 262a (Design Q642). The text of a failure, or "" when the line parses.
msg_of = |words| match Args.parse(words) {
	Ok(_) => ""
	Err(e) => e.fail.message
}

# R-CM27 Q262-1 (approved 2026-11-23): an unknown command word gets the closest command. The rule: first the table of words from other tools
# (`uninstall`, `delete` -> `remove`; `tool upgrade`, `roc upgrade` -> `update`; `cache clear`, `cache purge` -> `cache clean`; `cache prune` -> `cache gc`;
# `self` -> `tool update talon`), else the edit distance (a swap of 2 letters counts 1) to each long form and each other form of that level:
# at most 1 for a word of 4 letters or less, at most 2 for a longer word. A tie: the first in the order of the general text. The hint names the long form.
# No close word: the text of today (`frobnicate`, `tool frob`, `zz`).
expect {
	hint = |typed, cmd| "unknown command '${typed}' (did you mean 'tln ${cmd}'?)"
	rows = [
		(["isntall"], hint("isntall", "install")),
		(["instal"], hint("instal", "install")),
		(["--json", "isntall"], hint("isntall", "install")),
		(["upgade"], hint("upgade", "upgrade")),
		(["outdate"], hint("outdate", "outdated")),
		(["lst"], hint("lst", "list")),
		(["pach"], hint("pach", "patch")),
		# R-CM27 Q262-1 (slice 262 mutation gap, m2): the length bound of the limit. A word of 5 letters 2 edits away gets a hint (verfi: a swap and an insert);
		# a word of 4 letters 2 edits away gets none (lxsx: 2 edits from list and from ls).
		(["verfi"], hint("verfi", "verify")),
		(["lxsx"], "unknown command 'lxsx'"),
		(["uninstall"], hint("uninstall", "remove")),
		(["delete"], hint("delete", "remove")),
		(["self", "update"], hint("self", "tool update talon")),
		(["roc", "instal"], hint("roc instal", "roc install")),
		(["roc", "upgrade"], hint("roc upgrade", "roc update")),
		(["tool", "upgrade"], hint("tool upgrade", "tool update")),
		(["tool", "uninstall", "app"], hint("tool uninstall", "tool remove")),
		(["cache", "clear"], hint("cache clear", "cache clean")),
		(["cache", "purge"], hint("cache purge", "cache clean")),
		(["cache", "prune"], hint("cache prune", "cache gc")),
		(["frobnicate"], "unknown command 'frobnicate'"),
		(["zz"], "unknown command 'zz'"),
		(["tool", "frob"], "unknown command 'tool frob'"),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# R-FL15 Q262-2 Q262-9 (approved 2026-11-23): a flag given more than once before a bare `--` is a usage failure (exit 2), for each flag:
# a flag with no value, a flag with a value, a global flag (before and after the command), `--registry` and `--file` (last-wins before), the `=` form.
# The failure names the flag whose second use comes first in the line.
expect {
	twice = |flag| "flag '${flag}' is given more than once"
	rows = [
		(["install", "json", "--as", "a", "--as", "b"], twice("--as")),
		(["list", "--json", "--json"], twice("--json")),
		(["--json", "list", "--json"], twice("--json")),
		(["--yes", "list", "--yes"], twice("--yes")),
		(["list", "--registry", "direct", "--registry", "https://r.example"], twice("--registry")),
		(["install", "--file=a/main.roc", "--file", "b/main.roc"], twice("--file")),
		(["update", "-i", "-i"], twice("-i")),
		(["verify", "--strategy", "lowest", "--strategy", "highest"], twice("--strategy")),
		(["add", "json", "--no-check", "--dry-run", "--dry-run", "--no-check"], twice("--dry-run")),
		(["add", "json", "--no-check", "--dry-run", "--no-check", "--dry-run"], twice("--no-check")),
		(["yank", "1.0.0", "--reason", "a", "--reason", "b"], twice("--reason")),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# R-FL15 Q262-9: the order of the failures. A value failure stops the walk first; then a missing subcommand; then a flag that is not for the command;
# then the repeat. A repeated `--json` still gives the envelope (json is true).
expect {
	rows = [
		(["install", "--as", "a", "--as"], "flag '--as' needs a value"),
		(["roc", "--json", "--json"], "command 'roc' needs a subcommand"),
		(["list", "--as", "a", "--as", "b"], "flag '--as' is not for 'list'"),
		(["list", "--tree", "--tree", "--frobnicate"], "flag '--frobnicate' is not for 'list'"),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	json = match Args.parse(["list", "--json", "--json"]) {
		Ok(_) => "parsed"
		Err(e) => bad_text(e)
	}
	dbg (bad, json)
	bad == [] and json == "Usage json=${Str.inspect(Bool.True)} typed=list"
}

# R-FL15 Q262-2, R-AU9, R-PB10 (Design Q588): `--ignore` and `--target` stay repeatable. Words after a bare `--` are not counted (R-CM12).
expect {
	accepted = [
		["audit", "--ignore", "a/b@1.0.0:yanked", "--ignore", "c/d@2.0.0:yanked"],
		["probe", "--smoke", "pf", "--target", "x64musl", "--target", "arm64musl"],
		["probe", "--smoke", "pf", "--target", "x64musl", "--target", "x64musl"],
		["x", "owner/app", "--slots", "2", "--", "--slots", "3", "--slots", "4"],
		["run", "test", "--", "--json", "--json"],
	]
	bad = accepted.keep_if(|words| Args.parse(words).is_err()).map(|words| (words, msg_of(words)))
	dbg bad
	bad == []
}

# ---- Slice 289 (Design Q676, R-SY1 to R-SY24): the bird synonyms ----

# R-SY1 R-SY2 R-SY3 R-SY4 R-SY5 R-SY6 R-SY7 R-SY8 R-SY9 R-SY16: each synonym is the long form at each level of the table. `command` has the long form,
# `typed` has the words as typed (R-SY16: `--json` names the command as typed, Q262-8).
expect {
	rows = [
		(["snatch", "json"], Ok((["install"], "snatch", ["json"]))),
		(["fly", "build"], Ok((["run"], "fly", ["build"]))),
		(["molt", "json"], Ok((["update"], "molt", ["json"]))),
		(["hatch", "app"], Ok((["init"], "hatch", ["app"]))),
		(["swoop", "owner/app"], Ok((["x"], "swoop", ["owner/app"]))),
		(["drop", "json"], Ok((["remove"], "drop", ["json"]))),
		(["roost"], Ok((["list"], "roost", []))),
		(["land"], Ok((["publish"], "land", []))),
		(["tool", "snatch", "owner/app"], Ok((["tool", "install"], "tool snatch", ["owner/app"]))),
		(["tool", "molt", "app"], Ok((["tool", "update"], "tool molt", ["app"]))),
		(["tool", "drop", "app"], Ok((["tool", "remove"], "tool drop", ["app"]))),
		(["tool", "roost"], Ok((["tool", "list"], "tool roost", []))),
		(["roc", "snatch", "ref"], Ok((["roc", "install"], "roc snatch", ["ref"]))),
		(["roc", "molt"], Ok((["roc", "update"], "roc molt", []))),
		(["roc", "drop", "id"], Ok((["roc", "remove"], "roc drop", ["id"]))),
		(["roc", "roost"], Ok((["roc", "list"], "roc roost", []))),
		(["cache", "roost"], Ok((["cache", "list"], "cache roost", []))),
	]
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg bad
	bad == []
}

# R-SY9 R-SY22 R-CM27: a synonym is unknown at a level where its long form does not exist, and at a level that the table does not name.
# `scout` is reserved and no command (R-SY22). `tln roc channel snatch` is in `ChannelCmd` (L2 case `channels/sy9-channel-words`).
expect {
	usage = |json, typed| Err("Usage json=${Str.inspect(json)} typed=${typed}")
	rows = [
		(["cache", "snatch"], usage(Bool.False, "cache snatch")),
		(["cache", "molt"], usage(Bool.False, "cache molt")),
		(["cache", "drop"], usage(Bool.False, "cache drop")),
		(["tool", "fly"], usage(Bool.False, "tool fly")),
		(["tool", "hatch"], usage(Bool.False, "tool hatch")),
		(["tool", "swoop"], usage(Bool.False, "tool swoop")),
		(["tool", "land"], usage(Bool.False, "tool land")),
		(["roc", "fly"], usage(Bool.False, "roc fly")),
		(["roc", "hatch"], usage(Bool.False, "roc hatch")),
		(["roc", "swoop"], usage(Bool.False, "roc swoop")),
		(["roc", "land"], usage(Bool.False, "roc land")),
		(["scout"], usage(Bool.False, "scout")),
		(["--json", "scout"], usage(Bool.True, "scout")),
		(["scout", "json"], usage(Bool.False, "scout")),
		(["tool", "scout"], usage(Bool.False, "tool scout")),
		(["roc", "scout"], usage(Bool.False, "roc scout")),
		(["cache", "scout"], usage(Bool.False, "cache scout")),
	]
	only_kind = |words| match view(words) {
		Ok(_) => Ok({})
		Err(text) => Err(text)
	}
	bad = rows.keep_if(|(words, want)| only_kind(words) != want).map(|(words, want)| (words, want, only_kind(words)))
	dbg bad
	bad == []
}

# R-SY10: a synonym is a command word only. As an operand, a flag value or a package name it is only text.
expect {
	rows = [
		(["install", "snatch"], Ok((["install"], "install", ["snatch"]))),
		(["snatch", "snatch"], Ok((["install"], "snatch", ["snatch"]))),
		(["remove", "drop"], Ok((["remove"], "remove", ["drop"]))),
		(["why", "molt"], Ok((["why"], "why", ["molt"]))),
		(["x", "roost"], Ok((["x"], "x", ["roost"]))),
	]
	opts = match view(["install", "json", "--as", "snatch"]) {
		Ok(a) => Ok((a.command, a.operands, a.options))
		Err(e) => Err(e)
	}
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg (bad, opts)
	bad == [] and opts == Ok((["install"], ["json"], [("--as", Ok("snatch"))]))
}

# R-SY11 R-CM19: aliases only. Each long form and each other form stays the same as before the slice.
expect {
	rows = [
		(["install", "json"], Ok((["install"], "install", ["json"]))),
		(["add", "json"], Ok((["install"], "add", ["json"]))),
		(["i", "json"], Ok((["install"], "i", ["json"]))),
		(["rm", "json"], Ok((["remove"], "rm", ["json"]))),
		(["ls"], Ok((["list"], "ls", []))),
		(["up"], Ok((["update"], "up", []))),
		(["run", "build"], Ok((["run"], "run", ["build"]))),
		(["init"], Ok((["init"], "init", []))),
		(["x", "owner/app"], Ok((["x"], "x", ["owner/app"]))),
		(["publish"], Ok((["publish"], "publish", []))),
		(["tool", "rm", "app"], Ok((["tool", "remove"], "tool rm", ["app"]))),
	]
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg bad
	bad == []
}

# R-SY12: a synonym and its long form take the same flags and operands and give the same result (the same `Args`, the same failures), at each level.
# The only difference is `typed`. A flag that the long form refuses is refused for the synonym, and the message names the long form (R-SY15, R-CM19).
expect {
	pairs = [
		("snatch", "install", ["json", "--as", "j", "--no-pin", "--dry-run", "--json"]),
		("snatch", "install", ["--platform", "pf", "--allow-downloads", "--slots", "2"]),
		("snatch", "install", ["json", "--copy"]),
		("molt", "update", ["json", "-i", "--strategy", "lowest"]),
		("molt", "update", ["--tool", "--yes"]),
		("molt", "update", ["json", "--as", "x"]),
		("drop", "remove", ["json", "--force", "--file", "a/main.roc"]),
		("drop", "remove", ["json", "--tool"]),
		("drop", "remove", ["json", "--as", "x"]),
		("roost", "list", ["--tree", "--json"]),
		("roost", "list", ["--frozen"]),
		("fly", "run", ["build", "--each", "--", "--json"]),
		("hatch", "init", ["package", "--ci", "none", "--platform", "acme/pf"]),
		("hatch", "init", ["lib"]),
		("swoop", "x", ["owner/app", "--", "-i"]),
		("swoop", "x", ["owner/app", "--json"]),
		("land", "publish", ["--tag-prefix", "v", "--json"]),
		("land", "publish", ["--bogus"]),
	]
	words_of = |res| match res {
		Ok(a) => Ok((a.command, a.operands, a.passthrough, a.json, a.yes, a.offline, a.quiet, a.registry, a.file, a.options))
		Err(e) => Err((e.fail.kind, e.fail.message, e.json))
	}
	same = |(syn, long, rest)| words_of(Args.parse([syn].concat(rest))) == words_of(Args.parse([long].concat(rest)))
	bad = pairs.keep_if(|p| !same(p))
	dbg bad
	bad == []
}

# R-SY12 R-SY15 R-EC2 R-FL12: the failure of a synonym with a flag that the command does not take names the long form, and keeps the words as typed.
expect {
	rows = [
		(["snatch", "json", "--copy"], "flag '--copy' is not for 'install'"),
		(["drop", "json", "--as", "x"], "flag '--as' is not for 'remove'"),
		(["molt", "--tree"], "flag '--tree' is not for 'update'"),
		(["roost", "--force"], "flag '--force' is not for 'list'"),
		(["tool", "snatch", "--tree"], "flag '--tree' is not for 'tool install'"),
		(["roc", "drop", "--copy", "id"], "flag '--copy' is not for 'roc remove'"),
		(["cache", "roost", "--all"], "flag '--all' is not for 'cache list'"),
		(["swoop", "owner/app", "--json"], "flag '--json' is not for 'x'"),
		(["hatch", "--bogus"], "flag '--bogus' is not for 'init'"),
		(["land", "--bogus"], "flag '--bogus' is not for 'publish'"),
		(["fly", "--bogus"], "flag '--bogus' is not for 'run'"),
		(["snatch", "json", "--as", "a", "--as", "b"], "flag '--as' is given more than once"),
	]
	typed_of = |words| match Args.parse(words) {
		Ok(_) => "parsed"
		Err(e) => e.typed
	}
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	typed = [typed_of(["snatch", "json", "--copy"]), typed_of(["tool", "drop", "--tree"]), typed_of(["hatch", "--bogus"])]
	dbg (bad, typed)
	bad == [] and typed == ["snatch", "tool drop", "hatch"]
}

# R-SY18 R-CM27 Q262-1: the typo hints do not use the synonyms as candidates. A word one edit away from a synonym and far from each command and each other form
# gets no hint (`snatc`, `mol`, `fli`, `roos`, `scou`, `hatc`, `swoo`, `lan`, `dro`). A hint, when there is one, names the long form.
expect {
	none = |typed| "unknown command '${typed}'"
	rows = [
		(["snatc"], none("snatc")),
		(["snach"], none("snach")),
		(["mol"], none("mol")),
		(["fli"], none("fli")),
		(["roos"], none("roos")),
		(["scou"], none("scou")),
		(["hatc"], none("hatc")),
		(["swoo"], none("swoo")),
		(["lan"], none("lan")),
		(["dro"], none("dro")),
		(["tool", "snatc"], none("tool snatc")),
		(["tool", "mol"], none("tool mol")),
		(["tool", "dro"], none("tool dro")),
		(["tool", "roos"], none("tool roos")),
		(["roc", "snatc"], none("roc snatc")),
		(["roc", "dro"], none("roc dro")),
		(["cache", "roos"], none("cache roos")),
		(["scout"], none("scout")),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# R-SY18 R-SY9: the hint of `roc channel` (the word is an operand there, `Args.hint_for` gives the hint) names no synonym and none for a synonym of another level.
expect {
	words = [["roc", "channel", "snatch"], ["roc", "channel", "molt"], ["roc", "channel", "roos"], ["roc", "channel", "dro"], ["roc", "channel", "scout"]]
	got = words.map(|w| Args.hint_for(w))
	dbg got
	got.all(|r| r == Err(NoHint))
}

# R-SY18 R-CM27: the hint of a word that is close to a long form still names the long form, with the synonyms in the list of other forms of a level.
expect {
	rows = [
		(["instal"], "unknown command 'instal' (did you mean 'tln install'?)"),
		(["lst"], "unknown command 'lst' (did you mean 'tln list'?)"),
		(["tool", "instal"], "unknown command 'tool instal' (did you mean 'tln tool install'?)"),
		(["roc", "remov"], "unknown command 'roc remov' (did you mean 'tln roc remove'?)"),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == []
}

# ---- Slice 289 (Design Q689, R-CM28, R-SY25 to R-SY28): `tln call` ----

# R-CM28 R-SY27: `call` is a command with no sub word. A word after it is an operand (the command code decides: a synonym or a command word prints help, another word is exit 2).
# R-SY28: the global flags are accepted and change nothing.
expect {
	rows = [
		(["call"], Ok((["call"], "call", []))),
		(["call", "snatch"], Ok((["call"], "call", ["snatch"]))),
		(["call", "install"], Ok((["call"], "call", ["install"]))),
		(["call", "roc"], Ok((["call"], "call", ["roc"]))),
		(["call", "foo"], Ok((["call"], "call", ["foo"]))),
		(["call", "a", "b"], Ok((["call"], "call", ["a", "b"]))),
		(["call", "--yes", "--quiet", "--offline", "--registry", "direct"], Ok((["call"], "call", []))),
		(["--quiet", "call"], Ok((["call"], "call", []))),
		(["call", "--help"], Ok((["call"], "call", []))),
	]
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg bad
	bad == []
}

# R-SY28 R-FL12 R-FL1: `tln call` takes no command flag. `--json` is a usage failure (exit 2) before or after the word, with the envelope (json is true).
# The message follows the one of `x` (a proposal, TW24).
expect {
	usage = |json, typed, text| Err("Usage json=${Str.inspect(json)} typed=${typed} ${text}")
	got = |words| match Args.parse(words) {
		Ok(_) => Ok({})
		Err(e) => Err("${Str.inspect(e.fail.kind)} json=${Str.inspect(e.json)} typed=${e.typed} ${e.fail.message}")
	}
	rows = [
		(["call", "--json"], Err("Usage json=True typed=call flag '--json' is not for 'call'")),
		(["--json", "call"], Err("Usage json=True typed=call flag '--json' is not for 'call'")),
		(["call", "snatch", "--json"], Err("Usage json=True typed=call flag '--json' is not for 'call'")),
		(["call", "--as", "x"], Err("Usage json=False typed=call flag '--as' is not for 'call'")),
		(["call", "--dry-run"], Err("Usage json=False typed=call flag '--dry-run' is not for 'call'")),
		(["call", "--file", "a/main.roc"], Err("Usage json=False typed=call flag '--file' is not for 'call'")),
	]
	_ = usage
	bad = rows.keep_if(|(words, want)| got(words) != want).map(|(words, want)| (words, want, got(words)))
	dbg bad
	bad == []
}

# R-SY26 R-SY18 R-CM27: `call` is not a candidate of a typo hint (a word near it gets no hint), and no hint ever names `tln call`.
expect {
	rows = ["cal", "cll", "calll", "ca", "cal l", "clal"]
	got = rows.map(|w| msg_of([w]))
	dbg got
	got == ["unknown command 'cal'", "unknown command 'cll'", "unknown command 'calll'", "unknown command 'ca'", "unknown command 'cal l'", "unknown command 'clal'"]
}

# ---- Slice 289 (Design Q689 follow-up, user decision 2026-12-04): `twig`, a synonym of the `tool` group ----

# R-SY9 R-SY31 R-SY16 R-CM19: `twig` is `tool` at the top level, with every sub word, alias and synonym of `tool`. `command` has the long form, `typed` has the words as typed.
expect {
	rows = [
		(["twig", "snatch", "foo"], Ok((["tool", "install"], "twig snatch", ["foo"]))),
		(["twig", "install", "foo"], Ok((["tool", "install"], "twig install", ["foo"]))),
		(["twig", "add", "foo"], Ok((["tool", "install"], "twig add", ["foo"]))),
		(["twig", "i", "foo"], Ok((["tool", "install"], "twig i", ["foo"]))),
		(["twig", "list"], Ok((["tool", "list"], "twig list", []))),
		(["twig", "ls"], Ok((["tool", "list"], "twig ls", []))),
		(["twig", "roost"], Ok((["tool", "list"], "twig roost", []))),
		(["twig", "update", "foo"], Ok((["tool", "update"], "twig update", ["foo"]))),
		(["twig", "up", "foo"], Ok((["tool", "update"], "twig up", ["foo"]))),
		(["twig", "molt", "foo"], Ok((["tool", "update"], "twig molt", ["foo"]))),
		(["twig", "rebuild"], Ok((["tool", "rebuild"], "twig rebuild", []))),
		(["twig", "remove", "foo"], Ok((["tool", "remove"], "twig remove", ["foo"]))),
		(["twig", "rm", "foo"], Ok((["tool", "remove"], "twig rm", ["foo"]))),
		(["twig", "drop", "foo"], Ok((["tool", "remove"], "twig drop", ["foo"]))),
		(["--yes", "twig", "roost"], Ok((["tool", "list"], "twig roost", []))),
	]
	bad = rows.keep_if(|(words, want)| shape(words) != want).map(|(words, want)| (words, want, shape(words)))
	dbg bad
	bad == []
}

# R-SY9: `twig` is unknown at every level but the top, and a word that `tool` does not take is unknown after it. `twig` alone needs a sub word, as `tool` does.
expect {
	rows = [
		(["roc", "twig"], "unknown command 'roc twig'"),
		(["cache", "twig"], "unknown command 'cache twig'"),
		(["tool", "twig"], "unknown command 'tool twig'"),
		(["twig", "twig"], "unknown command 'twig twig'"),
		(["twig", "frob"], "unknown command 'twig frob'"),
		(["twig", "fly"], "unknown command 'twig fly'"),
		(["twig", "land"], "unknown command 'twig land'"),
		(["twig"], msg_of(["tool"])),
	]
	bad = rows.keep_if(|(words, want)| msg_of(words) != want).map(|(words, want)| (words, want, msg_of(words)))
	dbg bad
	bad == [] and msg_of(["tool"]) != ""
}

# R-SY12 R-SY15: `twig <word>` and `tool <word>` take the same flags, and give the same result. The failure message names the long form.
expect {
	pairs = [
		(["snatch", "owner/app", "--as", "x", "--json"], "install"),
		(["snatch", "owner/app", "--tree"], "install"),
		(["roost", "--json"], "list"),
		(["roost", "--all"], "list"),
		(["molt", "app", "--from-source"], "update"),
		(["drop", "app", "--remove-tools", "--dry-run"], "remove"),
		(["drop", "app", "--force"], "remove"),
		(["rebuild", "--json"], "rebuild"),
	]
	words_of = |res| match res {
		Ok(a) => Ok((a.command, a.operands, a.passthrough, a.json, a.options))
		Err(e) => Err((e.fail.kind, e.fail.message, e.json))
	}
	bad = pairs.keep_if(|(rest, _)| words_of(Args.parse(["twig"].concat(rest))) != words_of(Args.parse(["tool"].concat(rest))))
	dbg bad
	bad == [] and msg_of(["twig", "snatch", "owner/app", "--tree"]) == "flag '--tree' is not for 'tool install'"
}

# R-SY18 R-SY26 (user decision): a typo near `twig` gets no hint: `twig` is not a candidate.
expect {
	rows = ["twg", "twi", "tiwg", "twigg"]
	got = rows.map(|w| msg_of([w]))
	dbg got
	got == ["unknown command 'twg'", "unknown command 'twi'", "unknown command 'tiwg'", "unknown command 'twigg'"]
}
