import lib.Locked

LockedTest :: [].{}

h_cli = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h_json1 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

h_json2 = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"

h_http = "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"

n1 = "nightly-2026-10-09-258ab27"

n2 = "nightly-2026-10-13-91fa0c2"

cli_url = "https://github.com/roc-lang/basic-cli/releases/download/0.25.0/${h_cli}.tar.zst"

json1 = "https://github.com/someone/roc-json/releases/download/2.1.0/${h_json1}.tar.zst"

json2 = "https://github.com/someone/roc-json/releases/download/2.3.0/${h_json2}.tar.zst"

http1 = "https://github.com/roc-lang/http/releases/download/1.9.0/${h_http}.tar.zst"

## An app header with a comment above it, comments in the record, a trailing comment, tabs, a path entry, a foreign URL, and the `roc:` pin last.
app_text = "# my app\napp [main!] {\n\t# the platform\n\tpf: platform \"${cli_url}\", # trailing comment\n\tjson:   \"${json1}\",\n\tutil: \"../util/main.roc\",\n\todd: \"https://example.com/pkg/latest.tar.gz\",\n\troc: \"${n1}\",\n}\n\nimport pf.Stdout\n\nmain! = |_| Ok({})\n"

shown_row = |row| {
	what = match row.what {
		Release(i) => "release ${i.name ?? "?"} ${i.version} ${i.series}"
		Path => "path"
		Foreign => "foreign"
	}
	(row.alias, row.value, row.is_platform, what)
}

# R-H4 R-H7 R-H8 R-PD8 R-TF5 R-C4: the header as the lock. The rows are the entries of the dependency record, in source order, with no `roc:` entry (it is the pin). A row is a release
# (`Ident.of_url`), a path (no `://`: R-H7, the command reads that header later), or foreign (a URL that Talon cannot identify: R-H4). A package header is read as an app header is (R-H8).
# A platform header gives its `packages` record. No header (and no top-level `main!`: slice 299, R-PD8) is a usage failure and a header that does not parse is an input failure with the line (as `Project.check_header`).
expect {
	read_app = Locked.read({ path: "/p/main.roc", text: app_text })
	app_view = match read_app {
		Ok(l) => Ok((l.kind, l.rows.map(shown_row), l.roc, Locked.paths(l)))
		Err(e) => Err(e.line())
	}
	app_want = Ok((
		App,
		[
			("pf", cli_url, Bool.True, "release roc-lang/basic-cli 0.25.0 0.25"),
			("json", json1, Bool.False, "release someone/roc-json 2.1.0 2"),
			("util", "../util/main.roc", Bool.False, "path"),
			("odd", "https://example.com/pkg/latest.tar.gz", Bool.False, "foreign"),
		],
		Ok(n1),
		["../util/main.roc"],
	))
	dbg app_view

	pkg_text = "package [Parser] { unicode: \"https://github.com/roc-lang/unicode/releases/download/1.0.0/${h_http}.tar.zst\" }\n"
	read_pkg = Locked.read({ path: "/p/lib/main.roc", text: pkg_text })
	pkg_view = match read_pkg {
		Ok(l) => Ok((l.kind, l.rows.map(shown_row), l.roc))
		Err(e) => Err(e.line())
	}
	pkg_want = Ok((Package, [("unicode", "https://github.com/roc-lang/unicode/releases/download/1.0.0/${h_http}.tar.zst", Bool.False, "release roc-lang/unicode 1.0.0 1")], Err(NoPin)))
	dbg pkg_view

	plat_text = "platform \"cli\"\n\trequires {} { main! : () => {} }\n\texposes [Stdout]\n\tpackages { json: \"${json1}\" }\n\tprovides [main_for_host!]\n"
	read_plat = Locked.read({ path: "/p/platform/main.roc", text: plat_text })
	plat_view = match read_plat {
		Ok(l) => Ok((l.kind, l.rows.map(shown_row)))
		Err(e) => Err(e.line())
	}
	plat_want = Ok((Platform, [("json", json1, Bool.False, "release someone/roc-json 2.1.0 2")]))
	dbg plat_view

	none_view = match Locked.read({ path: "/p/x.roc", text: "helper = |_| Ok({})\n" }) {
		Ok(_) => "ok"
		Err(e) => e.line()
	}
	bad_view = match Locked.read({ path: "/p/y.roc", text: "app [main!] {\n\tpf: platform \"${cli_url}\"\n\tjson: 5,\n}\n" }) {
		Ok(_) => "ok"
		Err(e) => e.line()
	}
	dbg [none_view, bad_view]
	app_view == app_want and pkg_view == pkg_want and plat_view == plat_want and none_view == "tln: error[usage]: /p/x.roc has no app, package or platform header" and bad_view == "tln: error[input]: /p/y.roc:3: the header is not valid"
}

# R-PD18 R-PD19 R-H1 R-PD8 (slice 299, Design Q707): a default app (no header, a top-level `main!`). `read` gives it as the app `app [main!] {}`: kind `App`, no rows, no pin.
# An edit with ops first writes the line `app [main!] {}` and one empty line before the first byte of the file, then applies the ops to that text. So the result is equal to
# the edit of the text with that line already in it, and the other bytes of the file do not change. The list is always `[main!]`. An edit with no ops writes no header
# entry, so it adds no header: the text does not change. A file with no header and no `main!` stays a usage failure, also for `edit`.
# R-PD19: the 2 new line ends are the line end of the first line of the file: CRLF when it ends with `\r\n`, else LF. A file with no line end gets LF.
expect {
	body = "# a script\n\nmain! = |_args| {\n\techo!(\"hi\")\n\tOk({})\n}\n"
	with_header = "app [main!] {}\n\n${body}"
	body_crlf = body.replace_each("\n", "\r\n")
	no_end = "main! = |_args| Ok({})"
	edit = |text, ops| Locked.edit({ path: "/p/main.roc", text, ops }).map_err(|e| e.line())
	read_view = match Locked.read({ path: "/p/main.roc", text: body }) {
		Ok(l) => Ok((l.kind, l.rows.map(shown_row), l.roc))
		Err(e) => Err(e.line())
	}
	read_want = Ok((App, [], Err(NoPin)))
	add = [Add({ alias: "http", url: http1, is_platform: Bool.False })]
	rows = [
		("add: the exact bytes", edit(body, add), Ok("app [main!] { http: \"${http1}\" }\n\n${body}")),
		("add: as the edit of the text with the header line", edit(body, add), edit(with_header, add)),
		("pin: as the edit of the text with the header line", edit(body, [Pin(n2)]), edit(with_header, [Pin(n2)])),
		("add and pin: as the edit of the text with the header line", edit(body, [Add({ alias: "json", url: json1, is_platform: Bool.False }), Pin(n2)]), edit(with_header, [Add({ alias: "json", url: json1, is_platform: Bool.False }), Pin(n2)])),
		("a CRLF file: the 2 new line ends are CRLF", edit(body_crlf, add), Ok("app [main!] { http: \"${http1}\" }\r\n\r\n${body_crlf}")),
		("a file with no line end: the 2 new line ends are LF", edit(no_end, add), Ok("app [main!] { http: \"${http1}\" }\n\n${no_end}")),
		("no ops: no header is added", edit(body, []), Ok(body)),
		("no header and no main!: a usage failure", edit("helper = 1\n", add), Err("tln: error[usage]: /p/main.roc has no app, package or platform header")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg (read_view, bad)
	read_view == read_want and bad == []
}

# R-H1 R-H2 R-H3 R-H4 R-H6 R-H8 R-H9 R-RP3 R-CC7 R-RV5: the span edits. Each edit changes only its own bytes: comments, order, tabs, spaces inside an entry, the keyword `platform`, the line ends and the file
# after the header stay byte for byte (the expected text is the old text with one replaced piece). `roc:` is set when it is there, else it is added as the last entry. The URL that Talon
# writes must be a release URL (R-H3). A path or foreign row is never set (R-H4): the failure is a Talon fault (kind `internal`). `Remove` works for them (R-H4, R-H9, R-RV5: the user names the alias in `tln remove`). `Replace` is the other whole-entry op (the next expect). P0 has no mirror, so the URL of an op is the URL of an index
# candidate (R-H5). `spans` gives the text that each op changes (R-CC7).
expect {
	edit = |text, ops| Locked.edit({ path: "/p/main.roc", text, ops })
	shown = |r| match r {
		Ok(text) => Ok(text)
		Err(e) => Err(e.line())
	}
	cli2 = "https://github.com/roc-lang/basic-cli/releases/download/0.26.0/${h_json2}.tar.zst"
	set_json = edit(app_text, [Set({ alias: "json", url: json2 })])
	want_set_json = Ok(app_text.replace_each(json1, json2))
	set_pf = edit(app_text, [Set({ alias: "pf", url: cli2 })])
	want_set_pf = Ok(app_text.replace_each(cli_url, cli2))
	add_http = edit(app_text, [Add({ alias: "http", url: http1, is_platform: Bool.False })])
	want_add_http = Ok(app_text.replace_each("\troc: \"${n1}\",\n", "\troc: \"${n1}\",\n\thttp: \"${http1}\",\n"))
	remove_json = edit(app_text, [Remove("json")])
	want_remove_json = Ok(app_text.replace_each("\tjson:   \"${json1}\",\n", ""))
	remove_path = edit(app_text, [Remove("util")])
	want_remove_path = Ok(app_text.replace_each("\tutil: \"../util/main.roc\",\n", ""))
	remove_foreign = edit(app_text, [Remove("odd")])
	want_remove_foreign = Ok(app_text.replace_each("\todd: \"https://example.com/pkg/latest.tar.gz\",\n", ""))
	pin_set = edit(app_text, [Pin(n2)])
	want_pin_set = Ok(app_text.replace_each(n1, n2))
	no_roc = app_text.replace_each("\troc: \"${n1}\",\n", "")
	pin_add = edit(no_roc, [Pin(n2)])
	want_pin_add = Ok(no_roc.replace_each("\todd: \"https://example.com/pkg/latest.tar.gz\",\n", "\todd: \"https://example.com/pkg/latest.tar.gz\",\n\troc: \"${n2}\",\n"))
	crlf = app_text.replace_each("\n", "\r\n")
	set_crlf = edit(crlf, [Set({ alias: "json", url: json2 })])
	want_set_crlf = Ok(crlf.replace_each(json1, json2))
	one_line = "app [main!] { pf: platform \"${cli_url}\", json: \"${json1}\" }\n"
	add_one = edit(one_line, [Add({ alias: "http", url: http1, is_platform: Bool.False })])
	want_add_one = Ok(one_line.replace_each(" }\n", ", http: \"${http1}\" }\n"))
	ops_in_order = edit(app_text, [Set({ alias: "json", url: json2 }), Add({ alias: "http", url: http1, is_platform: Bool.False }), Pin(n2)])
	want_ops = Ok(app_text.replace_each(json1, json2).replace_each("\troc: \"${n1}\",\n", "\troc: \"${n2}\",\n\thttp: \"${http1}\",\n"))
	pkg_text = "package [Parser] {\n\tjson: \"${json1}\", # lowest version that works\n}\n"
	set_pkg = edit(pkg_text, [Set({ alias: "json", url: json2 })])
	want_set_pkg = Ok(pkg_text.replace_each(json1, json2))
	dbg [shown(set_json), shown(add_http)]
	edits = [
		("set a URL", set_json, want_set_json),
		("set a platform URL: the keyword stays", set_pf, want_set_pf),
		("add an entry after the last one", add_http, want_add_http),
		("remove a whole line", remove_json, want_remove_json),
		("remove a path entry (R-H9, R-RV5)", remove_path, want_remove_path),
		("remove a foreign URL (R-H9, R-RV5)", remove_foreign, want_remove_foreign),
		("set the roc pin", pin_set, want_pin_set),
		("add the roc pin as the last entry", pin_add, want_pin_add),
		("CRLF line ends stay", set_crlf, want_set_crlf),
		("one line header", add_one, want_add_one),
		("ops in order", ops_in_order, want_ops),
		("a package header (R-H8)", set_pkg, want_set_pkg),
	]
	bad_edits = edits.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad_edits

	refusals = [
		("set a path entry", [Set({ alias: "util", url: json2 })], "tln: error[internal]: util is a path entry or a foreign URL: tln never changes it (R-H4)"),
		("set a foreign URL", [Set({ alias: "odd", url: json2 })], "tln: error[internal]: odd is a path entry or a foreign URL: tln never changes it (R-H4)"),
		("remove an alias that is not there", [Remove("nope")], "tln: error[internal]: nope is not in the header"),
		("a URL with no version and no hash (R-H3)", [Set({ alias: "json", url: "https://example.com/json-main.tar.gz" })], "tln: error[internal]: https://example.com/json-main.tar.gz is not a release URL with a version and a hash (R-H3)"),
		("add a URL with no version (R-H3)", [Add({ alias: "x", url: "../x/main.roc", is_platform: Bool.False })], "tln: error[internal]: ../x/main.roc is not a release URL with a version and a hash (R-H3)"),
		("set an alias that is not there", [Set({ alias: "nope", url: json2 })], "tln: error[internal]: nope is not in the header"),
		("add an alias that is there", [Add({ alias: "json", url: json2, is_platform: Bool.False })], "tln: error[internal]: json is already in the header"),
		("add the alias roc", [Add({ alias: "roc", url: json2, is_platform: Bool.False })], "tln: error[internal]: roc is already in the header"),
		# Slice 279a (R-ID5): the `$` was in the hash (`a$b`), which is no hash text now. It is in the owner, so the URL is a release URL that needs an escape.
		("a value that needs an escape", [Set({ alias: "json", url: "https://github.com/some\$one/roc-json/releases/download/2.3.0/${h_json2}.tar.zst" })], "tln: error[internal]: https://github.com/some\$one/roc-json/releases/download/2.3.0/${h_json2}.tar.zst cannot be written to a header"),
	]
	bad_refusals = refusals.keep_if(|(_, ops, want)| shown(edit(app_text, ops)) != Err(want)).map(|(label, ops, want)| (label, want, shown(edit(app_text, ops))))
	dbg bad_refusals

	ops = [Set({ alias: "json", url: json2 }), Add({ alias: "http", url: http1, is_platform: Bool.False }), Pin(n2), Remove("util"), Set({ alias: "gone", url: json2 })]
	spans = Locked.spans({ text: app_text, ops })
	dbg spans
	spans_ok = spans == [json1, "", n1, "../util/main.roc", ""] and Locked.spans({ text: no_roc, ops: [Pin(n2)] }) == [""]
	bad_edits == [] and bad_refusals == [] and spans_ok
}

# R-H4 R-H9 R-H1 R-H3 R-AD31 R-AD38 R-CC7 (slice 015): `Replace`, the whole-entry replace of an unmanaged entry. `Set` refuses a path or a foreign row (the expect above), so a command that moves one stays a Talon fault.
# `Replace` takes any row: a path entry, a foreign URL, the platform entry (the keyword `platform` and the comment of the line stay), and a release row. Only the text between the quotes changes. The URL must be a release URL (R-H3).
# An alias that is not in the header is a Talon fault, as for `Set`. The ops run in order, and `spans` gives the old value of the entry (R-CC7).
expect {
	edit = |text, ops| Locked.edit({ path: "/p/main.roc", text, ops })
	shown = |r| match r {
		Ok(text) => Ok(text)
		Err(e) => Err(e.line())
	}
	path_pf = "../platform/main.roc"
	odd = "https://example.com/pkg/latest.tar.gz"
	text = "# my app\napp [main!] {\n\tpf: platform \"${path_pf}\", # my platform\n\tutil: \"../util/main.roc\",\n\todd: \"${odd}\",\n\tjson:   \"${json1}\",\n\troc: \"${n1}\",\n}\n\nmain! = |_| Ok({})\n"
	cli2 = "https://github.com/roc-lang/basic-cli/releases/download/0.26.0/${h_json2}.tar.zst"
	replace = |alias, url| Replace({ alias, url })
	edits = [
		("a path entry", edit(text, [replace("util", json2)]), Ok(text.replace_each("\"../util/main.roc\"", "\"${json2}\""))),
		("a foreign URL", edit(text, [replace("odd", json2)]), Ok(text.replace_each("\"${odd}\"", "\"${json2}\""))),
		("a path platform: the keyword and the comment stay", edit(text, [replace("pf", cli_url)]), Ok(text.replace_each("\"${path_pf}\"", "\"${cli_url}\""))),
		("a release row, with its spaces", edit(text, [replace("json", json2)]), Ok(text.replace_each(json1, json2))),
		("2 ops in order", edit(text, [replace("util", json2), replace("pf", cli2), Remove("odd")]), Ok(text.replace_each("\"../util/main.roc\"", "\"${json2}\"").replace_each("\"${path_pf}\"", "\"${cli2}\"").replace_each("\todd: \"${odd}\",\n", ""))),
		("the same bytes as Set for a release row", edit(text, [replace("json", json2)]), edit(text, [Set({ alias: "json", url: json2 })])),
	]
	bad_edits = edits.keep_if(|(_, got, want)| shown(got) != shown(want)).map(|(label, got, want)| (label, shown(want), shown(got)))
	dbg bad_edits

	refusals = [
		("a foreign URL as the new value (R-H3)", [replace("util", "https://example.com/other.tar.gz")], "tln: error[internal]: https://example.com/other.tar.gz is not a release URL with a version and a hash (R-H3)"),
		("a path as the new value (R-H3)", [replace("util", "../x/main.roc")], "tln: error[internal]: ../x/main.roc is not a release URL with a version and a hash (R-H3)"),
		("an alias that is not there", [replace("nope", json2)], "tln: error[internal]: nope is not in the header"),
		("Set still refuses a path entry", [Set({ alias: "util", url: json2 })], "tln: error[internal]: util is a path entry or a foreign URL: tln never changes it (R-H4)"),
	]
	bad_refusals = refusals.keep_if(|(_, ops, want)| shown(edit(text, ops)) != Err(want)).map(|(label, ops, want)| (label, want, shown(edit(text, ops))))
	dbg bad_refusals

	spans = Locked.spans({ text, ops: [replace("util", json2), replace("pf", cli_url), replace("odd", json2), replace("gone", json2)] })
	dbg spans
	bad_edits == [] and bad_refusals == [] and spans == ["../util/main.roc", path_pf, odd, ""]
}

# Slice 269a4 (B8, B9, B10, F14, F33): the `roc:` pin of a header that the parser reads. A prerelease (`0.1.0-RC2`) is a full id that can be named, so it is the pin. `0.2.0+x`, `0.1.0_RC1`, `v0.1.0`, `0.1`, `alpha4-rolling` are not ids:
# the failure `<file>:<line>: the roc pin <text> is not a full compiler id` (kind Input, exit 19), which the proxy now shows too (L2 `proxy/rl2-bad-pin`). # Rules: Q650 D3, R-SC12, R-TF5.
expect {
	with_pin = |pin| "app [main!] {\n\tpf: platform \"${cli_url}\",\n\troc: \"${pin}\",\n}\n\nmain! = |_args| Ok({})\n"
	shown = |pin| match Locked.read({ path: "/p/main.roc", text: with_pin(pin) }) {
		Ok(locked) => match locked.roc {
			Ok(id) => "pin ${id}"
			Err(NoPin) => "no pin"
		}
		Err(fail) => "${fail.kind.code().to_str()} ${fail.message}"
	}
	not_id = |pin| "19 /p/main.roc:3: the roc pin ${pin} is not a full compiler id"
	rows = [
		("a nightly", shown(n1), "pin ${n1}"),
		("a release", shown("0.1.0"), "pin 0.1.0"),
		("a prerelease is an id that can be named", shown("0.1.0-RC2"), "pin 0.1.0-RC2"),
		("a prerelease with a dot", shown("1.0.0-rc.1"), "pin 1.0.0-rc.1"),
		("build metadata is not an id (F33)", shown("0.2.0+x"), not_id("0.2.0+x")),
		("the underscore of RC1", shown("0.1.0_RC1"), not_id("0.1.0_RC1")),
		("a v prefix", shown("v0.1.0"), not_id("v0.1.0")),
		("a prefix of a version", shown("0.1"), not_id("0.1")),
		("alpha4-rolling", shown("alpha4-rolling"), not_id("alpha4-rolling")),
		("a nightly prefix", shown("nightly-2026-10"), not_id("nightly-2026-10")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
