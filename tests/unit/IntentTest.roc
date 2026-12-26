import lib.Intent
import lib.IntentEdit

IntentTest :: [].{}

lines = |list| "${Str.join_with(list, "\n")}\n"

# The design example of Design 4.3, with a root `[workspace]`, an override and a snapshot. The comments are part of the file.
full_text = lines([
	"[workspace]", # 1
	"members = [\"apps/*/main.roc\"]", # 2
	"", # 3
	"[toolchain]", # 4
	"roc = \">=nightly-2026-10-09-258ab27\"   # the oldest compiler that our code needs", # 5
	"nightly = true", # 6
	"", # 7
	"[dependencies]", # 8
	"pf = \"0.25.*\"                  # the platform", # 9
	"parser = \"=2.0.0\"              # anchor: hard pin", # 10
	"json = \"^2.1\"", # 11
	"http = \"roc-lang/http@^1\"      # not in the header yet: tln install adds it (R-I5)", # 12
	"yaml = \"yaml@2\"", # 13
	"", # 14
	"[overrides]", # 15
	"unicode = \"roc-lang/unicode@^4.2\"", # 16
	"", # 17
	"[resolution]", # 18
	"priority = [\"parser\", \"pf\", \"roc\"]", # 19
	"strategy = \"lowest\"", # 20
	"min-release-age = \"3d\"", # 21
	"snapshot = \"2026-10-12T00:00:00Z\"", # 22
	"probe = { max = 100, max-toolchains = 10, slots = 12 }", # 23
	"", # 24
	"[audit]", # 25
	"ignore = [\"someone/roc-old@1.0.0:yanked\"]", # 26
	"", # 27
	"[patch]", # 28
	"anything = \"P1 content is not read\"", # 29
])

shown = |r| match r {
	Ok(read) => Ok(read)
	Err(e) => Err(e.line())
}

# R-I1 R-I2 R-I3 R-VA5 R-VA6 R-C7 R-NS7 R-NS9 R-DT3 R-DT4 R-OV1 R-WS5: the intent of `talon.toml`. A key of `[dependencies]` is a header alias. A value is a range, or `<name>@<range>`
# (R-I2: the key `http` with the value `roc-lang/http@^1`; a key that the header has needs only the range). `=2.0.0` is an anchor (it is a range). `[overrides]` has the same value forms
# (R-OV1). The resolution keys are `priority`, `strategy`, `min-release-age` (whole days, in seconds) and `snapshot` (`log:<n>` or a UTC time). The line of each key is 1-based.
# `[audit]`, `[patch]` and `probe` are known and not read in P0 (no warning). The role `Root` and the role `Member` read the same way when the tables are allowed.
expect {
	got = Intent.read({ path: "/r/talon.toml", text: full_text, role: Root })
	view = match got {
		Ok({ intent, warnings }) => Ok((
			(intent.toolchain.roc, intent.toolchain.roc_text, intent.toolchain.nightly),
			intent.deps.map(|d| (d.key, d.name, d.range, d.line)),
			intent.overrides.map(|d| (d.key, d.name, d.range, d.line)),
			(intent.resolution.priority, intent.resolution.strategy, intent.resolution.min_release_age, intent.resolution.snapshot),
			warnings,
		))
		Err(e) => Err(e.line())
	}
	want = Ok((
		(Ok(AtLeast("nightly-2026-10-09-258ab27")), Ok(">=nightly-2026-10-09-258ab27"), Ok(Bool.True)),
		[
			("pf", Err(None), "0.25.*", 9),
			("parser", Err(None), "=2.0.0", 10),
			("json", Err(None), "^2.1", 11),
			("http", Ok("roc-lang/http"), "^1", 12),
			("yaml", Ok("yaml"), "2", 13),
		],
		[("unicode", Ok("roc-lang/unicode"), "^4.2", 16)],
		(Ok(["parser", "pf", "roc"]), Ok(Lowest), Ok(259200), Ok(Time(1791763200))),
		[],
	))
	dbg view

	empty = Intent.read({ path: "/p/talon.toml", text: "", role: Standalone })
	empty_view = match empty {
		Ok({ intent, warnings }) => Ok((intent.toolchain, intent.deps, intent.overrides, intent.resolution, warnings))
		Err(e) => Err(e.line())
	}
	empty_want = Ok(({ roc: Err(Unset), roc_text: Err(Unset), nightly: Err(Unset) }, [], [], { priority: Err(Unset), strategy: Err(Unset), min_release_age: Err(Unset), min_release_age_exclude: [], snapshot: Err(Unset), probe: { max: Err(Unset), timeout: Err(Unset), slots: Err(Unset), max_toolchains: Err(Unset) } }, []))
	dbg empty_view

	member_text = lines(["# a member", "[dependencies]", "json = \"^2.3\"", "", "[overrides]", "x = \"^1\"", "", "[patch]", "y = 1"])
	member = Intent.read({ path: "/r/apps/a/talon.toml", text: member_text, role: Member })
	member_view = match member {
		Ok({ intent, warnings }) => Ok((intent.deps.map(|d| (d.key, d.range, d.line)), warnings))
		Err(e) => Err(e.line())
	}
	logs = Intent.read({ path: "/p/talon.toml", text: "[resolution]\nsnapshot = \"log:184467\"\nmin-release-age = \"0d\"\n", role: Standalone })
	logs_view = match logs {
		Ok({ intent, .. }) => Ok((intent.resolution.snapshot, intent.resolution.min_release_age))
		Err(e) => Err(e.line())
	}
	dbg [member_view == Ok(([("json", "^2.3", 3)], [])), logs_view == Ok((Ok(Log(184467)), Ok(0)))]
	view == want and empty_view == empty_want and member_view == Ok(([("json", "^2.3", 3)], [])) and logs_view == Ok((Ok(Log(184467)), Ok(0)))
}

# R-TF4 R-WS5 R-EC19 R-I2 R-SC12: a `talon.toml` that is not valid TOML, or a known key with a value of the wrong type or form (a range that does not parse, an unknown `strategy`), stops the command
# with exit 19 and names the file, the line and the key. A known table that a workspace member file may not have (R-WS5) is the same failure, with the line of the table. An unknown key or table
# is a warning and the command goes on (a newer Talon can know it). The text of `roc-toml` is not shown.
expect {
	read = |text, role| Intent.read({ path: "/p/talon.toml", text, role })
	fails = |text, role| match read(text, role) {
		Ok(_) => "no failure"
		Err(e) => e.line()
	}
	failures = [
		("not TOML", "[dependencies]\njson = = 1\n", Standalone, "tln: error[input]: /p/talon.toml:2: not valid TOML"),
		("a range that does not parse", "[dependencies]\njson = \"latest\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: dependencies.json: 'latest' is not a version range\nA newer tln may know this value. Update tln: tln tool update talon"),
		("the range of a value with a name", "[dependencies]\n\nhttp = \"roc-lang/http@mian\"\n", Standalone, "tln: error[input]: /p/talon.toml:3: dependencies.http: 'mian' is not a version range\nA newer tln may know this value. Update tln: tln tool update talon"),
		# R-I2: the name ends at the first `@`, so the range is the rest, `^1@x`.
		("2 @ in a value: the range is after the first one", "[dependencies]\nhttp = \"roc-lang/http@^1@x\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: dependencies.http: '^1@x' is not a version range\nA newer tln may know this value. Update tln: tln tool update talon"),
		("an override with a bad range", "[overrides]\nx = \"^\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: overrides.x: '^' is not a version range\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a dependency that is not a string", "[dependencies]\njson = 5\n", Standalone, "tln: error[input]: /p/talon.toml:2: dependencies.json: must be a string\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a compiler range", "[toolchain]\nroc = \"latest\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: toolchain.roc: 'latest' is not a compiler range\nA newer tln may know this value. Update tln: tln tool update talon"),
		# R-SC12 (slice 012): the full id only. A prefix of a nightly id, with or without a bound, is an error.
		("a prefix of a compiler id, with a bound", "[toolchain]\nroc = \">=nightly-2026-10-09\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: toolchain.roc: '>=nightly-2026-10-09' is not a compiler range\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a prefix of a compiler id, exact", "[toolchain]\nroc = \"=nightly-2026-10\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: toolchain.roc: '=nightly-2026-10' is not a compiler range\nA newer tln may know this value. Update tln: tln tool update talon"),
		("nightly is not a boolean", "[toolchain]\nnightly = \"yes\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: toolchain.nightly: must be true or false\nA newer tln may know this value. Update tln: tln tool update talon"),
		("an unknown strategy", "[resolution]\nstrategy = \"middle\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: resolution.strategy: must be \"highest\" or \"lowest\"\nA newer tln may know this value. Update tln: tln tool update talon"),
		("min-release-age in hours", "[resolution]\nmin-release-age = \"48h\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: resolution.min-release-age: must be a number of days, for example \"2d\"\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a snapshot", "[resolution]\nsnapshot = \"yesterday\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: resolution.snapshot: must be \"log:<n>\" or a UTC time\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a priority that is not a list of strings", "[resolution]\npriority = [1]\n", Standalone, "tln: error[input]: /p/talon.toml:2: resolution.priority: must be a list of strings\nA newer tln may know this value. Update tln: tln tool update talon"),
		("[resolution] in a member file (R-WS5)", "# member\n[dependencies]\njson = \"^2\"\n\n[resolution]\nstrategy = \"lowest\"\n", Member, "tln: error[input]: /p/talon.toml:5: the table [resolution] is not allowed in a workspace member file (it has only dependencies, overrides, patch and build)"),
		("[toolchain] in a member file", "[toolchain]\nroc = \"*\"\n", Member, "tln: error[input]: /p/talon.toml:1: the table [toolchain] is not allowed in a workspace member file (it has only dependencies, overrides, patch and build)"),
		("[audit] in a member file", "[audit]\nignore = []\n", Member, "tln: error[input]: /p/talon.toml:1: the table [audit] is not allowed in a workspace member file (it has only dependencies, overrides, patch and build)"),
		("[workspace] in a member file", "[workspace]\nmembers = []\n", Member, "tln: error[input]: /p/talon.toml:1: the table [workspace] is not allowed in a workspace member file (it has only dependencies, overrides, patch and build)"),
		# R-EC19 R-PA12 R-PA15 R-SE18 (slice 076, Q1): a `[patch]` `base` is a hash, which names `packages/<base>`: a text that is not a safe path part is a value of the wrong form (exit 19, before any read)
		("a [patch] base that is ..", "[patch]\njson = { path = \"./x/main.roc\", base = \"..\" }\n", Standalone, "tln: error[input]: /p/talon.toml:2: patch.json.base: '..' is not a hash\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a [patch] base with a /", "[patch]\njson = { path = \"./x/main.roc\", base = \"a/../b\" }\n", Standalone, "tln: error[input]: /p/talon.toml:2: patch.json.base: 'a/../b' is not a hash\nA newer tln may know this value. Update tln: tln tool update talon"),
		("a [patch] base with a backslash", "[patch]\nx = 1\njson = { path = \"./x/main.roc\", base = \"a\\\\b\" }\n", Standalone, "tln: error[input]: /p/talon.toml:3: patch.json.base: 'a\\b' is not a hash\nA newer tln may know this value. Update tln: tln tool update talon"),
		("an empty [patch] base", "[patch]\njson = { path = \"./x/main.roc\", base = \"\" }\n", Standalone, "tln: error[input]: /p/talon.toml:2: patch.json.base: '' is not a hash\nA newer tln may know this value. Update tln: tln tool update talon"),
		("the first one in file order", "[dependencies]\njson = \"latest\"\n\n[resolution]\nstrategy = \"x\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: dependencies.json: 'latest' is not a version range\nA newer tln may know this value. Update tln: tln tool update talon"),
	]
	bad_failures = failures.keep_if(|(_, text, role, want)| fails(text, role) != want).map(|(label, text, role, want)| (label, want, fails(text, role)))
	dbg bad_failures

	warned = |text, role| match read(text, role) {
		Ok({ warnings, .. }) => warnings
		Err(e) => [e.line()]
	}
	warnings = [
		("an unknown table", "[extra]\nx = 1\n", Standalone, ["/p/talon.toml:1: unknown table [extra]"]),
		("an unknown key of a known table", "[toolchain]\nroc = \"*\"\nfoo = 1\n\n[resolution]\ncolor = \"red\"\n", Standalone, ["/p/talon.toml:3: unknown key toolchain.foo", "/p/talon.toml:6: unknown key resolution.color"]),
		("an unknown key at the top", "top = 1\n[dependencies]\njson = \"^2\"\n", Standalone, ["/p/talon.toml:1: unknown key top"]),
		("the known tables and keys of P1 and P3: no warning", "[audit]\nignore = []\n[patch]\nz = 1\n[resolution]\nprobe = { max = 5 }\n", Standalone, []),
		("a member file with an unknown table", "[dependencies]\njson = \"^2\"\n\n[x]\ny = 1\n", Member, ["/p/talon.toml:4: unknown table [x]"]),
	]
	bad_warnings = warnings.keep_if(|(_, text, role, want)| warned(text, role) != want).map(|(label, text, role, want)| (label, want, warned(text, role)))
	dbg bad_warnings
	bad_failures == [] and bad_warnings == []
}

# R-OV3 R-TF4 R-EC19 R-OV1 R-I2 R-WS5 (slice 350, Design Q751): a key in both `[dependencies]` and `[overrides]` of one `talon.toml` is an input error: exit 19. The message has the line of the `[overrides]` key
# (the form `<path>:<line>: <table>.<key>: <why>` of the other faults) and names the line of the `[dependencies]` key. It has no hint line of R-TF8: the fault is not the value of a key. The text is a proposal (TW24).
# `read` gives one failure, the first one by line, so 2 such keys give 2 failures one after the other. The same key in 2 files is not an error: `read` sees one file.
expect {
	fails = |text, role| match Intent.read({ path: "/p/talon.toml", text, role }) {
		Ok(_) => "no failure"
		Err(e) => e.line()
	}
	both = |line, key, dep_line| "tln: error[input]: /p/talon.toml:${line}: overrides.${key}: the key is also in [dependencies] (line ${dep_line}). Keep it in one table."
	two = "[dependencies]\na = \"^1\"\nb = \"^1\"\n\n[overrides]\nb = \"^1.2\"\na = \"^1.2\"\n"
	rows = [
		("a key in both tables", "[dependencies]\nknown = \"acme/known@^1.0\"\n\n[overrides]\nknown = \"acme/known@^1.1\"\n", Standalone, both("5", "known", "2")),
		("the 2 values are equal", "[dependencies]\nknown = \"^1\"\n[overrides]\nknown = \"^1\"\n", Standalone, both("4", "known", "2")),
		("2 names for one key", "[dependencies]\nknown = \"acme/known@^1\"\n[overrides]\nknown = \"other/known@^1\"\n", Standalone, both("4", "known", "2")),
		("[overrides] comes first in the file: the line of the [overrides] key still", "[overrides]\nknown = \"^1\"\n\n[dependencies]\nknown = \"^1\"\n", Standalone, both("2", "known", "5")),
		("2 keys: the first by the line of [overrides]", two, Standalone, both("6", "b", "3")),
		("2 keys: after the first is mended, the second", two.replace_each("b = \"^1.2\"\n", ""), Standalone, both("6", "a", "2")),
		("a workspace member file", "# member\n[dependencies]\njson = \"^2\"\n\n[overrides]\njson = \"^2.1\"\n", Member, both("6", "json", "3")),
		("a workspace root file", "[workspace]\nmembers = []\n[dependencies]\njson = \"^2\"\n[overrides]\njson = \"^2.1\"\n", Root, both("6", "json", "4")),
		("a fault of an earlier line wins", "[resolution]\nstrategy = \"x\"\n[dependencies]\njson = \"^2\"\n[overrides]\njson = \"^2\"\n", Standalone, "tln: error[input]: /p/talon.toml:2: resolution.strategy: must be \"highest\" or \"lowest\"\nA newer tln may know this value. Update tln: tln tool update talon"),
		("this fault wins over a later line", "[dependencies]\njson = \"^2\"\n[overrides]\njson = \"^2\"\n[resolution]\nstrategy = \"x\"\n", Standalone, both("4", "json", "2")),
		# Not errors.
		("a key only in [overrides]", "[dependencies]\npf = \"^1\"\n[overrides]\nknown = \"acme/known@^1.1\"\n", Standalone, "no failure"),
		("the same key in [dependencies] and [patch]", "[dependencies]\njson = \"^2\"\n[patch]\njson = { path = \"./x/main.roc\", base = \"abc\" }\n", Standalone, "no failure"),
		("2 files (R-WS5): the root file has the key in [dependencies]", "[workspace]\nmembers = []\n[dependencies]\njson = \"^2\"\n", Root, "no failure"),
		("2 files (R-WS5): a member file has it in [overrides]", "[overrides]\njson = \"^2.1\"\n", Member, "no failure"),
	]
	bad = rows.keep_if(|(_, text, role, want)| fails(text, role) != want).map(|(label, text, role, want)| (label, want, fails(text, role)))
	dbg bad
	bad == []
}

# R-TG3 R-TG1 R-TG5 R-WS5 R-TF4 R-EC19 R-TG4 (slice 054): the table `[build]` has one key, `target`: a Roc target name (`BuildTarget.is_name`). Every role may have the table (a workspace root, a member file, a standalone file: R-WS5, R-TG5).
# `Intent.read` never fails for a bad value (a string that is no Roc target, or a value that is not a string): `target` is `Err(Unset)` and `bad` has the line and the reason (manager answer to Q3: the file of a package has no build, so its `[build]` has no effect, R-TG4).
# `Intent.build_check` is the failure, for the kind of the member that uses the file: an app gives exit 19 with the file, the line of the key and the key. A package and a platform give no failure. Another key of `[build]` is a warning (R-TF4). `[build]` is no longer an unknown table.
expect {
	read = |text, role| Intent.read({ path: "/p/talon.toml", text, role })
	view = |text, role| match read(text, role) {
		Ok(r) => Ok((Str.inspect(r.intent.build.target), r.warnings, r.intent.build.bad.map_ok(|n| "${n.line.to_str()}: ${n.message}") ?? ""))
		Err(e) => Err(e.line())
	}
	check = |text, kind| match read(text, Standalone) {
		Ok(r) => match Intent.build_check({ path: "/p/talon.toml", bad: r.intent.build.bad, kind }) {
			Ok(_) => Ok(("check", [], "no failure"))
			Err(e) => Err(e.line())
		}
		Err(e) => Err(e.line())
	}
	wasm = "[build]\ntarget = \"wasm32\"\n"
	rows = [
		("a target in a standalone file", view(wasm, Standalone), Ok(("Ok(\"wasm32\")", [], ""))),
		("a target in the root file", view(wasm, Root), Ok(("Ok(\"wasm32\")", [], ""))),
		("a target in a member file (R-WS5, R-TG5)", view(wasm, Member), Ok(("Ok(\"wasm32\")", [], ""))),
		("no table", view("[dependencies]\njson = \"^2\"\n", Standalone), Ok(("Err(Unset)", [], ""))),
		("the table with no key", view("[build]\n", Member), Ok(("Err(Unset)", [], ""))),
		("the empty text", view("", Standalone), Ok(("Err(Unset)", [], ""))),
		("the table with other tables around it", view("[dependencies]\njson = \"^2\"\n\n[build]\ntarget = \"x64glibc\"\n\n[patch]\n", Member), Ok(("Ok(\"x64glibc\")", [], ""))),
		("another key: a warning, the target is read", view("[build]\ntarget = \"x64musl\"\nflags = 1\n", Standalone), Ok(("Ok(\"x64musl\")", ["/p/talon.toml:3: unknown key build.flags"], ""))),
		("a baseline target that exists", view("[build]\ntarget = \"x64v1musl\"\n", Standalone), Ok(("Ok(\"x64v1musl\")", [], ""))),
		("not a string: the read does not fail", view("[dependencies]\njson = \"^2\"\n\n[build]\ntarget = 5\n", Standalone), Ok(("Err(Unset)", [], "5: build.target: must be a string"))),
		("a list", view("[build]\ntarget = [\"wasm32\"]\n", Root), Ok(("Err(Unset)", [], "2: build.target: must be a string"))),
		("not a Roc target", view("[build]\ntarget = \"x64MUSL\"\n", Standalone), Ok(("Err(Unset)", [], "2: build.target: 'x64MUSL' is not a Roc target"))),
		("any is no Roc target", view("[build]\ntarget = \"any\"\n", Standalone), Ok(("Err(Unset)", [], "2: build.target: 'any' is not a Roc target"))),
		("the empty name", view("[build]\ntarget = \"\"\n", Standalone), Ok(("Err(Unset)", [], "2: build.target: '' is not a Roc target"))),
		("a bad value in a member file", view("[dependencies]\njson = \"^2\"\n[build]\ntarget = \"wasm64\"\n", Member), Ok(("Err(Unset)", [], "4: build.target: 'wasm64' is not a Roc target"))),
		("check: an app with a bad value is exit 19", check("[build]\ntarget = \"wasm64\"\n", App), Err("tln: error[input]: /p/talon.toml:2: build.target: 'wasm64' is not a Roc target\nA newer tln may know this value. Update tln: tln tool update talon")),
		("check: an app with a value that is no string is exit 19", check("[build]\ntarget = 5\n", App), Err("tln: error[input]: /p/talon.toml:2: build.target: must be a string\nA newer tln may know this value. Update tln: tln tool update talon")),
		("check: an app with a good value", check(wasm, App), Ok(("check", [], "no failure"))),
		("check: an app with no table", check("", App), Ok(("check", [], "no failure"))),
		("check: a package with a bad value has no failure (R-TG4)", check("[build]\ntarget = \"wasm64\"\n", Package), Ok(("check", [], "no failure"))),
		("check: a package with a value that is no string has no failure (R-TG4)", check("[build]\ntarget = 5\n", Package), Ok(("check", [], "no failure"))),
		("check: a platform with a bad value has no failure (R-TG4)", check("[build]\ntarget = \"any\"\n", Platform), Ok(("check", [], "no failure"))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-AD25 R-AD26 R-UP11 R-WS14 R-H1: the edit of `talon.toml`. A key that is there gets a new string value: only the bytes of the old value change, so the comment on its line stays. A key that is not
# there is added after the last entry of `[dependencies]`; the table is made when it is missing; the empty text gives a new file. The same value is no change. R-CC7: `spans` is the printed value of each
# key. R-PD6: `paths` are the files that can be the nearest `talon.toml` of a member. R-DT3: a `log:` snapshot is a usage failure with `direct`.
expect {
	text = lines(["# our intent", "[dependencies]", "pf = \"0.25.*\"  # the platform", "json = \"^2.1\"   # keep me", "", "# other tables", "[resolution]", "strategy = \"lowest\""])
	apply = |t, writes| match Intent.apply({ path: "/p/talon.toml", text: t, writes }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	json_up = apply(text, [{ key: "json", value: "^3" }])
	want_json_up = Ok(text.replace_each("\"^2.1\"", "\"^3\""))
	http_add = apply(text, [{ key: "http", value: "^1" }])
	want_http_add = Ok(text.replace_each("json = \"^2.1\"   # keep me\n", "json = \"^2.1\"   # keep me\nhttp = \"^1\"\n"))
	both = apply(text, [{ key: "json", value: "=3.0.2" }, { key: "http", value: "^1" }])
	want_both = Ok(text.replace_each("\"^2.1\"", "\"=3.0.2\"").replace_each("json = \"=3.0.2\"   # keep me\n", "json = \"=3.0.2\"   # keep me\nhttp = \"^1\"\n"))
	same = apply(text, [{ key: "json", value: "^2.1" }])
	no_table = "# only a resolution\n[resolution]\nstrategy = \"lowest\"\n"
	made = apply(no_table, [{ key: "json", value: "^2" }])
	want_made = Ok("${no_table}\n[dependencies]\njson = \"^2\"\n")
	new_file = apply("", [{ key: "json", value: "^2" }])
	not_toml = apply("[dependencies\n", [{ key: "json", value: "^2" }])
	nothing = apply("anything at all, not read", [])
	dbg [json_up, http_add]
	apply_rows = [
		("replace a value, keep the comment", json_up, want_json_up),
		("add a key after the last entry", http_add, want_http_add),
		("replace and add", both, want_both),
		("the same value: no change", same, Ok(text)),
		("add the table", made, want_made),
		("a new file", new_file, Ok("[dependencies]\njson = \"^2\"\n")),
		("not TOML", not_toml, Err("tln: error[input]: /p/talon.toml:1: not valid TOML")),
		("no writes: the text as it is", nothing, Ok("anything at all, not read")),
	]
	bad_apply = apply_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad_apply

	spans = Intent.spans({ text, keys: ["json", "pf", "http"] })
	dbg spans
	paths = [
		("a member 2 levels below the root", { member: "/r/apps/a/main.roc", root: "/r" }, ["/r/apps/a/talon.toml", "/r/apps/talon.toml", "/r/talon.toml"]),
		("a member in the root dir", { member: "/r/main.roc", root: "/r" }, ["/r/talon.toml"]),
		("a member 1 level below", { member: "/r/examples/hello.roc", root: "/r" }, ["/r/examples/talon.toml", "/r/talon.toml"]),
		("a member that is not under the root", { member: "/other/main.roc", root: "/r" }, ["/r/talon.toml"]),
		("a root named like a prefix", { member: "/rx/a/main.roc", root: "/r" }, ["/r/talon.toml"]),
	]
	bad_paths = paths.keep_if(|(_, facts, want)| Intent.paths(facts) != want).map(|(label, facts, want)| (label, want, Intent.paths(facts)))
	dbg bad_paths

	snap = |s| match Intent.direct_snapshot(s) {
		Ok(t) => Ok(t)
		Err(e) => Err(e.line())
	}
	snaps = [
		(Err(Unset), Ok(Err(None))),
		(Ok(Time(1791763200)), Ok(Ok(1791763200))),
		(Ok(Log(184467)), Err("tln: error[usage]: snapshot log:184467 needs a registry: direct has no log. Use a UTC time, for example 2026-10-12T00:00:00Z.")),
	]
	bad_snaps = snaps.keep_if(|(s, want)| snap(s) != want)
	dbg bad_snaps
	bad_apply == [] and spans == ["\"^2.1\"", "\"0.25.*\"", ""] and bad_paths == [] and bad_snaps == []
}

# R-NI1 R-I8 R-H1 R-CC7 (slice 007): the rename of a stale key. Only the bytes of the key change: the value, the comment on the line, the order, the other tables and all other bytes stay.
# The key of `[dependencies]` is renamed. A missing key and a new key that is already there are failures. No rename gives the text as it is.
# `spans` of the old keys is what `Guard` compares (R-CC7).
expect {
	text = lines(["# our intent", "[dependencies]", "pf = \"0.25.*\"  # the platform", "js = \"acme/json@^2\"   # keep me", "json_old = \"^1\"", "", "[overrides]", "p = \"acme/parser@^1\"", "", "[resolution]", "strategy = \"lowest\""])
	rename = |renames| match Intent.rename({ path: "/p/talon.toml", text, renames }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	rows = [
		("one key, the comment stays", rename([{ from: "js", to: "json" }]), Ok(text.replace_each("js = \"acme/json@^2\"   # keep me", "json = \"acme/json@^2\"   # keep me"))),
		(
			"2 keys",
			rename([{ from: "js", to: "json" }, { from: "json_old", to: "older" }]),
			Ok(text.replace_each("js = ", "json = ").replace_each("json_old = ", "older = ")),
		),
		("no rename", rename([]), Ok(text)),
		("a key that is not there", rename([{ from: "nosuch", to: "x" }]), Err("tln: error[internal]: /p/talon.toml: the key 'nosuch' is not there")),
		("a new key that is there", rename([{ from: "js", to: "pf" }]), Err("tln: error[usage]: /p/talon.toml: the key 'pf' is already there")),
		(
			"not TOML",
			match Intent.rename({ path: "/p/talon.toml", text: "[dependencies\n", renames: [{ from: "js", to: "json" }] }) {
				Ok(done) => Ok(done)
				Err(e) => Err(e.line())
			},
			Err("tln: error[input]: /p/talon.toml:1: not valid TOML"),
		),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == [] and Intent.spans({ text, keys: ["js", "json_old"] }) == ["\"acme/json@^2\"", "\"^1\""]
}

# R-OV3 R-OV1 R-NI1 R-H1 R-I2 (slice 350, Design Q751 (3)): a write that puts a key in `[dependencies]` takes the same key out of `[overrides]`, in the same edit, for a new value (`apply`) and for a renamed
# stale key (`rename`). The line goes with the comment on it. The comment lines above, the header of a table that becomes empty, the other keys and all other bytes stay. So the result is a file that `read` accepts.
expect {
	apply = |t, writes| match Intent.apply({ path: "/p/talon.toml", text: t, writes }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	rename = |t, renames| match Intent.rename({ path: "/p/talon.toml", text: t, renames }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	both = lines(["[dependencies]", "pf = \"^1\"", "", "[overrides]", "# the raise", "json = \"^2\"   # why", "other = \"^1\""])
	rows = [
		(
			"apply: the key goes to [dependencies], the line of [overrides] goes",
			apply(both, [{ key: "json", value: "^2.1" }]),
			Ok(lines(["[dependencies]", "pf = \"^1\"", "json = \"^2.1\"", "", "[overrides]", "# the raise", "other = \"^1\""])),
		),
		(
			"apply: no [dependencies] table yet",
			apply(lines(["[overrides]", "json = \"^2\"", "other = \"^1\""]), [{ key: "json", value: "^2.1" }]),
			Ok(lines(["[overrides]", "other = \"^1\"", "", "[dependencies]", "json = \"^2.1\""])),
		),
		(
			"apply: the value of the override is the new value: it still moves",
			apply(lines(["[overrides]", "json = \"^2\"", "other = \"^1\""]), [{ key: "json", value: "^2" }]),
			Ok(lines(["[overrides]", "other = \"^1\"", "", "[dependencies]", "json = \"^2\""])),
		),
		(
			"apply: 2 writes, both were overrides",
			apply(both, [{ key: "other", value: "^1.1" }, { key: "json", value: "^2.1" }]),
			Ok(lines(["[dependencies]", "pf = \"^1\"", "other = \"^1.1\"", "json = \"^2.1\"", "", "[overrides]", "# the raise"])),
		),
		(
			"apply: a write of another key leaves [overrides]",
			apply(both, [{ key: "pf", value: "^1.1" }]),
			Ok(both.replace_each("pf = \"^1\"", "pf = \"^1.1\"")),
		),
		(
			"rename: the new name is a key of [overrides]",
			rename(lines(["[dependencies]", "js = \"acme/json@^2\"   # keep me", "", "[overrides]", "json = \"^2\"", "other = \"^1\""]), [{ from: "js", to: "json" }]),
			Ok(lines(["[dependencies]", "json = \"acme/json@^2\"   # keep me", "", "[overrides]", "other = \"^1\""])),
		),
		(
			"rename: no key of [overrides] has the new name",
			rename(lines(["[dependencies]", "js = \"^2\"", "", "[overrides]", "other = \"^1\""]), [{ from: "js", to: "json" }]),
			Ok(lines(["[dependencies]", "json = \"^2\"", "", "[overrides]", "other = \"^1\""])),
		),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CM3 R-RV1 R-RV4 R-OV1 R-PA12 R-H1 R-CC7 (slice 008): the removal of the keys of an alias. Only the lines of the keys go (with the comment on the line). The comment lines above, the header of a table that
# becomes empty, the other keys and all other bytes stay. A `[patch]` entry is an inline table: it goes whole. The order of the keys makes no difference. A key that is not there is a failure (the command
# must never ask for it), and a text that is not TOML is the failure of `read`. No key gives the text as it is. `table_spans` is what `Guard` compares (R-CC7).
expect {
	text = lines([
		"# our intent",
		"[dependencies]",
		"pf = \"0.25.*\"  # the platform",
		"# the range of json",
		"json = \"^2.1\"   # keep me",
		"http = \"^1\"",
		"",
		"[overrides]",
		"json = \"someone/roc-json@^2.1.3\"",
		"",
		"[patch]",
		"json = { path = \"./.talon/patches/json/main.roc\", base = \"abc\" }",
		"other = { path = \"./.talon/patches/other/main.roc\", base = \"def\" }",
		"",
		"[resolution]",
		"strategy = \"lowest\"",
	])
	remove = |input, keys| match Intent.remove({ path: "/p/talon.toml", text: input, keys }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	dep_json = { table: Dependencies, key: "json" }
	ov_json = { table: Overrides, key: "json" }
	patch_json = { table: Patch, key: "json" }
	all_three = text.replace_each("json = \"^2.1\"   # keep me\n", "").replace_each("json = \"someone/roc-json@^2.1.3\"\n", "").replace_each("json = { path = \"./.talon/patches/json/main.roc\", base = \"abc\" }\n", "")
	rows = [
		("one key: the comment on its line goes, the comment above stays", remove(text, [dep_json]), Ok(text.replace_each("json = \"^2.1\"   # keep me\n", ""))),
		("the 3 keys: an empty table keeps its header", remove(text, [dep_json, ov_json, patch_json]), Ok(all_three)),
		("the order of the keys does not matter", remove(text, [patch_json, dep_json, ov_json]), Ok(all_three)),
		("an inline table goes whole, the next entry stays", remove(text, [patch_json]), Ok(text.replace_each("json = { path = \"./.talon/patches/json/main.roc\", base = \"abc\" }\n", ""))),
		("no key", remove(text, []), Ok(text)),
		("a key that is not there", remove(text, [{ table: Dependencies, key: "nosuch" }]), Err("tln: error[internal]: /p/talon.toml: the key 'nosuch' is not there")),
		("the key of another table", remove(text, [{ table: Overrides, key: "http" }]), Err("tln: error[internal]: /p/talon.toml: the key 'http' is not there")),
		("not TOML", remove("[dependencies\n", [dep_json]), Err("tln: error[input]: /p/talon.toml:1: not valid TOML")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	spans = Intent.table_spans({ text, keys: [dep_json, ov_json, patch_json, { table: Overrides, key: "http" }, { table: Dependencies, key: "nosuch" }] })
	dbg spans
	bad == [] and spans == ["\"^2.1\"", "\"someone/roc-json@^2.1.3\"", "{ path = \"./.talon/patches/json/main.roc\", base = \"abc\" }", "", ""]
}

# R-SO6 R-TF4 R-SC12 R-LY1 (slice 022): `default-roc` of `config.toml` is the global default (rank 6). It is a full compiler id: a nightly tag in either form, a release, or a build that has a name (`git-<sha8>`, `link-<name>`,
# `copy-<name>`, R-NS6). A prefix, another local build (`debug-<sha>`), and a value that is not a string are a value of the wrong form: exit 19 with the file, the line and the key (R-TF4).
expect {
	read = |text| Intent.read_config({ path: "/c/config.toml", text })
	cfg_shown = |r| match r {
		Ok(done) => Ok((done.config.default_roc, done.config.nightly, done.config.min_release_age))
		Err(f) => Err((f.kind.code(), f.message))
	}
	bad_form = Err((19, "/c/config.toml:2: default-roc: must be a full compiler id\nA newer tln may know this value. Update tln: tln tool update talon"))
	rows = [
		("a nightly", "default-roc = \"nightly-2026-10-09-258ab27\"\n", Ok((Ok("nightly-2026-10-09-258ab27"), Err(Unset), Err(Unset)))),
		("the other tag form", "default-roc = \"nightly-2026-July-23-fdd77c3\"\n", Ok((Ok("nightly-2026-July-23-fdd77c3"), Err(Unset), Err(Unset)))),
		("a release", "default-roc = \"0.1.0\"\n", Ok((Ok("0.1.0"), Err(Unset), Err(Unset)))),
		("a git build", "default-roc = \"git-0123abcd\"\n", Ok((Ok("git-0123abcd"), Err(Unset), Err(Unset)))),
		("a link build, with the other keys", "nightly = false\ndefault-roc = \"link-dev\"\nmin-release-age = \"1d\"\n", Ok((Ok("link-dev"), Ok(Bool.False), Ok(86400)))),
		("not set", "nightly = true\n", Ok((Err(Unset), Ok(Bool.True), Err(Unset)))),
		("git with no name", "# the default\ndefault-roc = \"git-\"\n", bad_form),
		("a prefix", "# the default\ndefault-roc = \"nightly-2026-10\"\n", bad_form),
		("a local build of roc", "# the default\ndefault-roc = \"debug-3f9a1c2\"\n", bad_form),
		("not a string", "# the default\ndefault-roc = 5\n", bad_form),
		("empty", "# the default\ndefault-roc = \"\"\n", bad_form),
	]
	bad = rows.keep_if(|(_, text, want)| cfg_shown(read(text)) != want).map(|(label, text, want)| (label, want, cfg_shown(read(text))))
	dbg bad
	bad == []
}

# R-GC9 R-TF4 R-LY3 (slice 028): `gc-age` of `config.toml` is the GC age: `"<n>d"`, a whole number of days, as `min-release-age`. Not set: `Unset` (the command uses 30 days). A value of the wrong form is exit 19 with the file, the line and the key.
expect {
	read = |text| Intent.read_config({ path: "/c/config.toml", text })
	age_of = |r| match r {
		Ok(done) => Ok((done.config.gc_age, done.config.min_release_age, done.warnings))
		Err(f) => Err((f.kind.code(), f.message))
	}
	bad_form = |line| Err((19, "/c/config.toml:${line}: gc-age: must be a number of days, for example \"30d\"\nA newer tln may know this value. Update tln: tln tool update talon"))
	rows = [
		("7 days", "gc-age = \"7d\"\n", Ok((Ok(604800), Err(Unset), []))),
		("30 days and the other key", "min-release-age = \"2d\"\ngc-age = \"30d\"\n", Ok((Ok(2592000), Ok(172800), []))),
		("0 days", "gc-age = \"0d\"\n", Ok((Ok(0), Err(Unset), []))),
		("not set", "nightly = true\n", Ok((Err(Unset), Err(Unset), []))),
		("no unit", "# the age\ngc-age = \"7\"\n", bad_form("2")),
		("hours", "# the age\ngc-age = \"7h\"\n", bad_form("2")),
		("a number", "# the age\n# more\ngc-age = 7\n", bad_form("3")),
		("empty", "gc-age = \"\"\n", bad_form("1")),
	]
	bad = rows.keep_if(|(_, text, want)| age_of(read(text)) != want).map(|(label, text, want)| (label, want, age_of(read(text))))
	dbg bad
	bad == []
}

# R-C11 R-C13 R-TF4 R-WS5 R-EC19 (slice 081): the key `min-release-age-exclude` of `[resolution]` in `talon.toml` is a list of patterns (`owner/repo` or `owner/*`, `Age.check`). Not set: the empty list. The list is read as written (no case fold, no sort).
# A bad pattern, or a value that is not a list of texts, is exit 19 with the file, the line, the key `resolution.min-release-age-exclude` and the pattern. The key is known: no `unknown key` warning.
# A member file of a workspace has no `[resolution]` table (R-WS5): the failure is the one of `strategy`, with the line of the table. Standalone and root files read the key.
expect {
	read = |text, role| Intent.read({ path: "/p/talon.toml", text, role })
	exclude_shown = |r| match r {
		Ok(done) => Ok((done.intent.resolution.min_release_age_exclude, done.warnings))
		Err(f) => Err(f.line())
	}
	key = "resolution.min-release-age-exclude"
	bad_pattern = |line, pattern| Err("tln: error[input]: /p/talon.toml:${line}: ${key}: '${pattern}' must be owner/repo or owner/*\nA newer tln may know this value. Update tln: tln tool update talon")
	bad_form = |line| Err("tln: error[input]: /p/talon.toml:${line}: ${key}: must be a list of owner/repo or owner/* patterns\nA newer tln may know this value. Update tln: tln tool update talon")
	rows = [
		("two patterns, as written", read("[resolution]\nmin-release-age-exclude = [\"acme/*\", \"Roc-Lang/basic-cli\"]\n", Standalone), Ok((["acme/*", "Roc-Lang/basic-cli"], []))),
		("the root file reads it", read("[workspace]\nmembers = [\"apps/*/main.roc\"]\n\n[resolution]\nmin-release-age-exclude = [\"acme/*\"]\n", Root), Ok((["acme/*"], []))),
		("the order of the file is kept", read("[resolution]\nmin-release-age-exclude = [\"z/y\", \"a/b\", \"z/y\"]\n", Standalone), Ok((["z/y", "a/b", "z/y"], []))),
		("an empty list", read("[resolution]\nmin-release-age-exclude = []\n", Standalone), Ok(([], []))),
		("the other keys of the table are read too", read("[resolution]\nmin-release-age = \"3d\"\nmin-release-age-exclude = [\"acme/*\"]\nstrategy = \"lowest\"\n", Standalone), Ok((["acme/*"], []))),
		("absent", read("[resolution]\nstrategy = \"highest\"\n", Standalone), Ok(([], []))),
		("no resolution table", read("[dependencies]\njson = \"^2\"\n", Standalone), Ok(([], []))),
		("an empty file", read("", Standalone), Ok(([], []))),
		("a bad pattern", read("[resolution]\nmin-release-age-exclude = [\"acme/*/x\"]\n", Standalone), bad_pattern("2", "acme/*/x")),
		("the first bad pattern of the list is named", read("# c\n[resolution]\nmin-release-age-exclude = [\"acme/ok\", \"*/*\", \"bad pattern\"]\n", Standalone), bad_pattern("3", "*/*")),
		("a version in the pattern", read("[resolution]\nmin-release-age-exclude = [\"acme/lib@1.0.0\"]\n", Root), bad_pattern("2", "acme/lib@1.0.0")),
		("an empty pattern", read("[resolution]\nmin-release-age-exclude = [\"\"]\n", Standalone), bad_pattern("2", "")),
		("not a list: a text", read("[resolution]\nmin-release-age-exclude = \"acme/*\"\n", Standalone), bad_form("2")),
		("a list of a number", read("[resolution]\nmin-release-age-exclude = [1]\n", Standalone), bad_form("2")),
		("a list of a text and a number", read("[resolution]\nstrategy = \"highest\"\nmin-release-age-exclude = [\"acme/*\", 2]\n", Standalone), bad_form("3")),
		("a number", read("[resolution]\nmin-release-age-exclude = 5\n", Standalone), bad_form("2")),
		("a member file has no [resolution] table (R-WS5)", read("# member\n[dependencies]\njson = \"^2\"\n\n[resolution]\nmin-release-age-exclude = [\"acme/*\"]\n", Member), Err("tln: error[input]: /p/talon.toml:5: the table [resolution] is not allowed in a workspace member file (it has only dependencies, overrides, patch and build)")),
	]
	bad = rows.keep_if(|(_, got, want)| exclude_shown(got) != want).map(|(label, got, want)| (label, want, exclude_shown(got)))
	dbg bad
	bad == []
}

# R-C11 R-C13 R-TF4 R-EC19 (slice 081): the key `min-release-age-exclude` of `config.toml` (a top-level key). The same patterns and failures as in `talon.toml`, with the key as `min-release-age-exclude` (no table name, as `min-release-age`).
# The message names the line of the key (the first line of the key, also when the list has many lines). The key is known: no `unknown key` warning. Not set: the empty list.
expect {
	read = |text| Intent.read_config({ path: "/c/config.toml", text })
	exclude_shown = |r| match r {
		Ok(done) => Ok((done.config.min_release_age_exclude, done.config.min_release_age, done.warnings))
		Err(f) => Err((f.kind.code(), f.message))
	}
	bad_pattern = |line, pattern| Err((19, "/c/config.toml:${line}: min-release-age-exclude: '${pattern}' must be owner/repo or owner/*\nA newer tln may know this value. Update tln: tln tool update talon"))
	bad_form = |line| Err((19, "/c/config.toml:${line}: min-release-age-exclude: must be a list of owner/repo or owner/* patterns\nA newer tln may know this value. Update tln: tln tool update talon"))
	rows = [
		("two patterns, as written", read("min-release-age-exclude = [\"acme/*\", \"Roc-Lang/basic-cli\"]\n"), Ok((["acme/*", "Roc-Lang/basic-cli"], Err(Unset), []))),
		("with min-release-age", read("min-release-age = \"3d\"\nmin-release-age-exclude = [\"roc-lang/*\"]\n"), Ok((["roc-lang/*"], Ok(259200), []))),
		("not set", read("nightly = true\n"), Ok(([], Err(Unset), []))),
		("an empty list", read("min-release-age-exclude = []\n"), Ok(([], Err(Unset), []))),
		("an empty file", read(""), Ok(([], Err(Unset), []))),
		("a list on many lines", read("nightly = true\nmin-release-age-exclude = [\n\t\"a/x\",\n\t\"b/*\",\n]\n"), Ok((["a/x", "b/*"], Err(Unset), []))),
		("a bad pattern", read("# the list\nmin-release-age-exclude = [\"acme/*/x\"]\n"), bad_pattern("2", "acme/*/x")),
		("a bad pattern: all", read("min-release-age-exclude = [\"*/*\"]\n"), bad_pattern("1", "*/*")),
		("a bad pattern after a good one, on the line of the key", read("# c\nmin-release-age-exclude = [\n\t\"a/x\",\n\t\"b/y/z\",\n]\nnightly = true\n"), bad_pattern("2", "b/y/z")),
		("a second key after a good list: the line of the other key", read("min-release-age-exclude = [\"a/x\", \"b/y\"]\nmin-release-age = \"48h\"\n"), Err((19, "/c/config.toml:2: min-release-age: must be a number of days, for example \"2d\"\nA newer tln may know this value. Update tln: tln tool update talon"))),
		("not a list: a text", read("min-release-age-exclude = \"acme/*\"\n"), bad_form("1")),
		("a list of a number", read("# c\nmin-release-age-exclude = [1]\n"), bad_form("2")),
		("a table", read("[min-release-age-exclude]\nx = 1\n"), bad_form("1")),
	]
	bad = rows.keep_if(|(_, got, want)| exclude_shown(got) != want).map(|(label, got, want)| (label, want, exclude_shown(got)))
	dbg bad
	bad == []
}

no_probe = { max: Err(Unset), timeout: Err(Unset), slots: Err(Unset), max_toolchains: Err(Unset) }

# R-P5 R-PP7 R-TF4 R-LY4 (slice 031): the probe keys of `talon.toml`, the inline table `probe` of `[resolution]` (the example of Design 4.3). The 4 keys are whole numbers, and 0 is a value (`max-toolchains = 0`, R-DL6). A key that is not in the file is `Unset`.
# A value that is not a whole number is exit 19 with the file, the line and the key. `slots` and `timeout` need 1 or more (question Q5 of the slice). A key that is not one of the 4 is a warning (R-TF4).
expect {
	read = |text| Intent.read({ path: "/p/talon.toml", text, role: Root })
	probe_shown = |r| match r {
		Ok(done) => Ok((done.intent.resolution.probe, done.warnings))
		Err(f) => Err((f.kind.code(), f.message))
	}
	bad_key = |line, key, why| Err((19, "/p/talon.toml:${line}: resolution.probe.${key}: ${why}\nA newer tln may know this value. Update tln: tln tool update talon"))
	whole = "must be a whole number"
	rows = [
		("the example of Design 4.3", "[resolution]\nprobe = { max = 100, max-toolchains = 10, slots = 12 }\n", Ok(({ max: Ok(100), timeout: Err(Unset), slots: Ok(12), max_toolchains: Ok(10) }, []))),
		("the 4 keys, 0 is a value", "[resolution]\nstrategy = \"highest\"\nprobe = { max = 0, timeout = 5, slots = 1, max-toolchains = 0 }\n", Ok(({ max: Ok(0), timeout: Ok(5), slots: Ok(1), max_toolchains: Ok(0) }, []))),
		("the table has other keys", "[resolution]\nmin-release-age = \"3d\"\nprobe = { timeout = 7 }\nsnapshot = \"log:5\"\n", Ok(({ ..no_probe, timeout: Ok(7) }, []))),
		("no probe key", "[resolution]\nstrategy = \"highest\"\n", Ok((no_probe, []))),
		("no resolution table", "[dependencies]\njson = \"^2.1\"\n", Ok((no_probe, []))),
		("a string", "[resolution]\nprobe = { slots = \"12\" }\n", bad_key("2", "slots", whole)),
		("a decimal number", "[resolution]\nstrategy = \"highest\"\nprobe = { max = 1.5 }\n", bad_key("3", "max", whole)),
		("a negative number", "[resolution]\nprobe = { timeout = -1 }\n", bad_key("2", "timeout", whole)),
		("a boolean", "[resolution]\nprobe = { max-toolchains = true }\n", bad_key("2", "max-toolchains", whole)),
		("slots 0", "[resolution]\nprobe = { slots = 0 }\n", bad_key("2", "slots", "must be 1 or more")),
		("timeout 0", "[resolution]\nprobe = { max = 3, timeout = 0 }\n", bad_key("2", "timeout", "must be 1 or more")),
		("an unknown key is a warning", "[resolution]\nprobe = { max = 5, speed = 2 }\n", Ok(({ ..no_probe, max: Ok(5) }, ["/p/talon.toml:2: unknown key resolution.probe.speed"]))),
	]
	bad = rows.keep_if(|(_, text, want)| probe_shown(read(text)) != want).map(|(label, text, want)| (label, want, probe_shown(read(text))))
	dbg bad
	bad == []
}

# R-P5 R-PP7 R-TF4 R-LY4 (slice 031): the probe keys of `config.toml`, the table `[probe]` (CLI 6.1). The same keys, values and failures as in `talon.toml`. The key in the message is `probe.<key>`. Other keys of the file are read as before.
expect {
	read = |text| Intent.read_config({ path: "/c/config.toml", text })
	probe_shown = |r| match r {
		Ok(done) => Ok((done.config.probe, done.config.gc_age, done.warnings))
		Err(f) => Err((f.kind.code(), f.message))
	}
	bad_key = |line, key, why| Err((19, "/c/config.toml:${line}: probe.${key}: ${why}\nA newer tln may know this value. Update tln: tln tool update talon"))
	whole = "must be a whole number"
	rows = [
		("the example of CLI 6.1", "nightly = true\n\n[probe]\nslots = 12\nmax-toolchains = 10\n", Ok(({ ..no_probe, slots: Ok(12), max_toolchains: Ok(10) }, Err(Unset), []))),
		("the 4 keys, 0 is a value", "gc-age = \"7d\"\n[probe]\nmax = 0\ntimeout = 1\nslots = 4\nmax-toolchains = 0\n", Ok(({ max: Ok(0), timeout: Ok(1), slots: Ok(4), max_toolchains: Ok(0) }, Ok(604800), []))),
		("no table", "nightly = false\n", Ok((no_probe, Err(Unset), []))),
		("a string", "[probe]\nmax = 5\nslots = \"many\"\n", bad_key("3", "slots", whole)),
		("a negative number", "[probe]\nmax = -3\n", bad_key("2", "max", whole)),
		("a decimal number", "[probe]\ntimeout = 2.5\n", bad_key("2", "timeout", whole)),
		("slots 0", "[probe]\nslots = 0\n", bad_key("2", "slots", "must be 1 or more")),
		("timeout 0", "[probe]\n\ntimeout = 0\n", bad_key("3", "timeout", "must be 1 or more")),
		("an unknown key is a warning", "[probe]\nslots = 2\nspeed = 9\n", Ok(({ ..no_probe, slots: Ok(2) }, Err(Unset), ["/c/config.toml:3: unknown key probe.speed"]))),
	]
	bad = rows.keep_if(|(_, text, want)| probe_shown(read(text)) != want).map(|(label, text, want)| (label, want, probe_shown(read(text))))
	dbg bad
	bad == []
}

# R-PA12 R-PA9 R-CM9 (slice 042): the `[patch]` table of `talon.toml` is read: for each key, the `path` and the `base`, in the order of the lines. The entry of R-PA9 is an inline table. An entry that is not a table
# with a string `path` and a string `base` is not read, and it is no failure and no warning (as before the slice: the old rows with `[patch]` and `y = 1` stay). A member file can have the table (R-WS5).
expect {
	text = lines([
		"[dependencies]",
		"json = \"^2\"",
		"",
		"[patch]",
		"json = { path = \"./.talon/patches/json/main.roc\", base = \"abc\" }",
		"bad = 1",
		"odd = { path = \"x\" }",
		"num = { path = \"x\", base = 2 }",
		"other = { base = \"def\", path = \"../o/main.roc\" }",
	])
	read = |t, role| match Intent.read({ path: "/p/talon.toml", text: t, role }) {
		Ok(r) => Ok((r.intent.patches.map(|p| (p.key, p.path, p.base)), r.warnings))
		Err(e) => Err(e.line())
	}
	want = [("json", "./.talon/patches/json/main.roc", "abc"), ("other", "../o/main.roc", "def")]
	rows = [
		("the entries, in the order of the lines", read(text, Root), Ok((want, []))),
		("the same in a member file", read(text, Member), Ok((want, []))),
		("no [patch] table", read("[dependencies]\njson = \"^2\"\n", Standalone), Ok(([], []))),
		("the empty text", read("", Standalone), Ok(([], []))),
		("[patch] with a key that is no table: no entry, no warning", read("[patch]\ny = 1\n", Root), Ok(([], []))),
		# Gap (manager decision): the table form is read like the inline table (the TOML value is the same).
		("the table form [patch.json] is read like the inline table", read("[patch.json]\npath = \"./a/main.roc\"\nbase = \"abc\"\n", Root), Ok(([("json", "./a/main.roc", "abc")], []))),
	]
	bad = rows.keep_if(|(_, got, want_row)| got != want_row).map(|(label, got, want_row)| (label, want_row, got))
	dbg bad
	bad == []
}

# R-PA1 R-PA9 R-PA12 R-H1 (slice 042): the edit of `talon.toml` that adds the `[patch]` entry. The entry is an inline table, `path` first (the form of R-PA9). A new `[patch]` table goes at the end after a blank line. The entry of an existing
# table goes after its last entry, before the blank lines and the tables that follow. All other bytes stay, the comments too. A text with no line end at its end gets one. A talon.toml that Talon makes (the empty text) is `[patch]` and the entry
# (not the form `[patch.json]`). A text that is not TOML is the failure of `read` (kind `Input`).
expect {
	entry = "json = { path = \"./.talon/patches/json/main.roc\", base = \"abc\" }"
	add = |text| match IntentEdit.add_patch({ path: "/p/talon.toml", text, alias: "json", entry: "./.talon/patches/json/main.roc", base: "abc" }) {
		Ok(done) => Ok(done)
		Err(e) => Err(e.line())
	}
	deps = "# our intent\n[dependencies]\njson = \"^2\"   # keep me\n"
	with_patch = "[dependencies]\njson = \"^2\"\n\n[patch]\nother = { path = \"./.talon/patches/other/main.roc\", base = \"def\" }\n\n[resolution]\nstrategy = \"lowest\"\n"
	has_key = "[patch]\n# first\njson = { path = \"./old/main.roc\", base = \"zzz\" }\nother = { path = \"./x/main.roc\", base = \"def\" }\n"
	rows = [
		("a talon.toml that Talon makes", add(""), Ok("[patch]\n${entry}\n")),
		("a file with comments and no [patch]: a blank line and the table", add(deps), Ok("${deps}\n[patch]\n${entry}\n")),
		("a comment only", add("# nothing yet\n"), Ok("# nothing yet\n\n[patch]\n${entry}\n")),
		("a [patch] table: after its last entry", add(with_patch), Ok(with_patch.replace_each("def\" }\n", "def\" }\n${entry}\n"))),
		("the key is in [patch] already: the entry is replaced where it is (answer Q3)", add(has_key), Ok("[patch]\n# first\n${entry}\nother = { path = \"./x/main.roc\", base = \"def\" }\n")),
		("no line end at the end", add("[dependencies]\njson = \"^2\""), Ok("[dependencies]\njson = \"^2\"\n\n[patch]\n${entry}\n")),
		("not TOML", add("[dependencies\n"), Err("tln: error[input]: /p/talon.toml:1: not valid TOML")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
