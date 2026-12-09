import lib.Closure
import lib.Fail
import lib.Release

ClosureTest :: [].{}

# Slice 279a (R-ID5, Q658 (3)): the hash of a release URL is a roc hash text: at least 32 base58 characters, no leading `1`. A fixture hash is a readable name
# (`<repo>x<version with x>`) with `0` as `o` and `l` as `L` (not base58), after `2` characters up to 32. `research/slice-279a/migrate_fixtures.py` has the same rule.
fake_hash : Str -> Str
fake_hash = |name| {
	text = name.replace_each(".", "x").replace_each("0", "o").replace_each("l", "L")
	pad = "2".repeat(U64.minus_saturated(32, text.count_utf8_bytes()))
	"${pad}${text}"
}

file = "/p/app/main.roc"

# A release URL of the fixture host. The hash is letters and digits only (a dot in it would be a second version in the URL).
u = |repo, ver| {
	fixture_hash = fake_hash("${repo}x${ver}")
	"https://github.com/acme/${repo}/releases/download/${ver}/${fixture_hash}.tar.zst"
}

dep = |alias, value| { alias, value, is_platform: Bool.False }

plat = |alias, value| { alias, value, is_platform: Bool.True }

node = |id, entries| { id, entries }

form_of = |repo| "github.com/acme/${repo}/releases/download/{v}/"

# A release row. `via` is `Err(None)` for a direct row.
rel = |repo, ver, alias, facts| {
	id: u(repo, ver),
	kind: Release,
	alias,
	name: "acme/${repo}",
	form: form_of(repo),
	version: ver,
	series: facts.series,
	direct: facts.via == Err(None),
	via: facts.via,
	raised: facts.raised,
	is_platform: facts.is_pf,
}

# A row of a path entry or a foreign URL.
other = |kind, id, alias, name, via| { id, kind, alias, name, form: "", version: "", series: "", direct: via == Err(None), via, raised: Err(None), is_platform: Bool.False }

link = |from, alias, to| { from, alias, to }

no_raise = Err(None)

# R-H4 R-H7 R-AL2 R-CM2 R-CM9 R-ID2 R-FE1 (Design 2: only the winner's deps are followed): the walk of one header, round by round. The header has a platform, a package with deps, a package that is raised, a path entry
# (its URL entries are edges of a node, its own path entry is relative to its dir), and a foreign URL. Each round gives `Need` with the ids that the selection follows and that the nodes lack (a release URL, or the absolute file of a
# path entry). A foreign URL is never needed. A lower version that is named while a higher one wins (`core 1.0.0`) is never needed. The last round is `Done`: one row for each group, path file and foreign value, level by level.
expect {
	entries = [plat("pf", u("pfx", "0.1.1")), dep("web", u("web", "1.0.0")), dep("core", u("core", "1.1.0")), dep("util", "../util/main.roc"), dep("ext", "https://example.org/ext.tar.zst")]
	n_pf = node(u("pfx", "0.1.1"), [])
	n_web = node(u("web", "1.0.0"), [dep("core", u("core", "1.0.0")), dep("text", u("text", "1.0.0"))])
	n_core = node(u("core", "1.1.0"), [])
	n_util = node("/p/util/main.roc", [dep("core", u("core", "1.0.0")), dep("txt", u("text", "2.0.0")), dep("inner", "./inner/main.roc")])
	n_text1 = node(u("text", "1.0.0"), [dep("lex", u("lex", "1.0.0"))])
	n_text2 = node(u("text", "2.0.0"), [])
	n_inner = node("/p/util/inner/main.roc", [])
	n_lex = node(u("lex", "1.0.0"), [])
	step = |nodes| Closure.step({ file, entries, nodes })
	rounds = [
		("no node: the 4 entries that have a header", step([]), Need([u("pfx", "0.1.1"), u("web", "1.0.0"), u("core", "1.1.0"), "/p/util/main.roc"])),
		("level 2: core 1.0.0 is not needed", step([n_pf, n_web, n_core, n_util]), Need([u("text", "1.0.0"), u("text", "2.0.0"), "/p/util/inner/main.roc"])),
		("level 3", step([n_pf, n_web, n_core, n_util, n_text1, n_text2, n_inner]), Need([u("lex", "1.0.0")])),
	]
	bad_rounds = rounds.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad_rounds
	all = [n_pf, n_web, n_core, n_util, n_text1, n_text2, n_inner, n_lex]
	one = |series, via, raised, is_pf| { series, via, raised, is_pf }
	want_rows = [
		rel("pfx", "0.1.1", "pf", one("0.1", Err(None), no_raise, Bool.True)),
		rel("web", "1.0.0", "web", one("1", Err(None), no_raise, Bool.False)),
		rel("core", "1.1.0", "core", one("1", Err(None), Ok("1.0.0"), Bool.False)),
		other(Path, "/p/util/main.roc", "util", "../util/main.roc", Err(None)),
		other(Foreign, "https://example.org/ext.tar.zst", "ext", "https://example.org/ext.tar.zst", Err(None)),
		rel("text", "1.0.0", "text", one("1", Ok("web"), no_raise, Bool.False)),
		rel("text", "2.0.0", "txt", one("2", Ok("util"), no_raise, Bool.False)),
		other(Path, "/p/util/inner/main.roc", "inner", "./inner/main.roc", Ok("util")),
		rel("lex", "1.0.0", "lex", one("1", Ok("web"), no_raise, Bool.False)),
	]
	want_links = [
		link(Err(Header), "pf", u("pfx", "0.1.1")),
		link(Err(Header), "web", u("web", "1.0.0")),
		link(Err(Header), "core", u("core", "1.1.0")),
		link(Err(Header), "util", "/p/util/main.roc"),
		link(Err(Header), "ext", "https://example.org/ext.tar.zst"),
		link(Ok(u("web", "1.0.0")), "core", u("core", "1.1.0")),
		link(Ok(u("web", "1.0.0")), "text", u("text", "1.0.0")),
		link(Ok("/p/util/main.roc"), "core", u("core", "1.1.0")),
		link(Ok("/p/util/main.roc"), "txt", u("text", "2.0.0")),
		link(Ok("/p/util/main.roc"), "inner", "/p/util/inner/main.roc"),
		link(Ok(u("text", "1.0.0")), "lex", u("lex", "1.0.0")),
	]
	done = step(all)
	done_ok = done == Done({ rows: want_rows, links: want_links })
	if !done_ok {
		dbg done
	}
	bad_rounds == [] and done_ok
}

# R-C2 R-OV1 R-CM9 (Design 2: highest wins, only the winner's deps are followed): the winner of a group changes when a node is read. `web` names `core 1.0.0` and `text 1.0.0`. `mid` names `text 1.1.0`. So `text 1.1.0` wins
# (`text 1.0.0` is never needed), and its node names `core 1.1.0`, which wins over the `core 1.0.0` that was needed in the round before. The rows are raised: the mark is of the package, with the lowest named version (question Q9).
expect {
	entries = [dep("mid", u("mid", "1.0.0")), dep("web", u("web", "1.0.0"))]
	n_mid = node(u("mid", "1.0.0"), [dep("text", u("text", "1.1.0"))])
	n_web = node(u("web", "1.0.0"), [dep("core", u("core", "1.0.0")), dep("text", u("text", "1.0.0"))])
	n_text = node(u("text", "1.1.0"), [dep("core", u("core", "1.1.0"))])
	n_core1 = node(u("core", "1.0.0"), [])
	n_core11 = node(u("core", "1.1.0"), [])
	step = |nodes| Closure.step({ file, entries, nodes })
	rounds = [
		("level 1", step([]), Need([u("mid", "1.0.0"), u("web", "1.0.0")])),
		("text 1.1.0 wins, core 1.0.0 for now", step([n_mid, n_web]), Need([u("text", "1.1.0"), u("core", "1.0.0")])),
		("core 1.1.0 wins: core 1.0.0 is dropped", step([n_mid, n_web, n_text, n_core1]), Need([u("core", "1.1.0")])),
	]
	bad_rounds = rounds.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad_rounds
	one = |series, via, raised| { series, via, raised, is_pf: Bool.False }
	want_rows = [
		rel("mid", "1.0.0", "mid", one("1", Err(None), no_raise)),
		rel("web", "1.0.0", "web", one("1", Err(None), no_raise)),
		rel("text", "1.1.0", "text", one("1", Ok("mid"), Ok("1.0.0"))),
		rel("core", "1.1.0", "core", one("1", Ok("web"), Ok("1.0.0"))),
	]
	want_links = [
		link(Err(Header), "mid", u("mid", "1.0.0")),
		link(Err(Header), "web", u("web", "1.0.0")),
		link(Ok(u("mid", "1.0.0")), "text", u("text", "1.1.0")),
		link(Ok(u("web", "1.0.0")), "core", u("core", "1.1.0")),
		link(Ok(u("web", "1.0.0")), "text", u("text", "1.1.0")),
		link(Ok(u("text", "1.1.0")), "core", u("core", "1.1.0")),
	]
	done = step([n_mid, n_web, n_text, n_core1, n_core11])
	done_ok = done == Done({ rows: want_rows, links: want_links })
	if !done_ok {
		dbg done
	}
	bad_rounds == [] and done_ok
}

# R-H7 R-H4 R-C2: a path entry is part of the closure. Its URL entries are edges of a node, not root edges: `util` names `json 2.0.0` and the header has `json 2.1.0`, so `json` is raised and there is no failure. Its own path entry is
# relative to its dir (`./deep/main.roc` gives `/p/util/deep/main.roc`), and the deps of that file join the closure too. 2 aliases of one file give one row and 2 links. A path value in the header of a release is ignored, and a foreign URL
# in it is a row with `via`.
expect {
	entries = [dep("json", u("json", "2.1.0")), dep("util", "../util/main.roc"), dep("again", "../util/../util/main.roc"), dep("web", u("web", "1.0.0"))]
	n_json = node(u("json", "2.1.0"), [])
	n_util = node("/p/util/main.roc", [dep("j", u("json", "2.0.0")), dep("deep", "./deep/main.roc")])
	n_web = node(u("web", "1.0.0"), [dep("local", "./x/main.roc"), dep("old", "https://example.org/old.tar.zst")])
	n_deep = node("/p/util/deep/main.roc", [dep("lex", u("lex", "1.0.0"))])
	n_lex = node(u("lex", "1.0.0"), [])
	step = |nodes| Closure.step({ file, entries, nodes })
	rounds = [
		("level 1: one file for 2 aliases", step([]), Need([u("json", "2.1.0"), "/p/util/main.roc", u("web", "1.0.0")])),
		("level 2: the deep file, no file for the path value of the release, no foreign URL", step([n_json, n_util, n_web]), Need(["/p/util/deep/main.roc"])),
		("level 3", step([n_json, n_util, n_web, n_deep]), Need([u("lex", "1.0.0")])),
	]
	bad_rounds = rounds.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad_rounds
	want_rows = [
		rel("json", "2.1.0", "json", { series: "2", via: Err(None), raised: Ok("2.0.0"), is_pf: Bool.False }),
		other(Path, "/p/util/main.roc", "util", "../util/main.roc", Err(None)),
		rel("web", "1.0.0", "web", { series: "1", via: Err(None), raised: no_raise, is_pf: Bool.False }),
		other(Path, "/p/util/deep/main.roc", "deep", "./deep/main.roc", Ok("util")),
		other(Foreign, "https://example.org/old.tar.zst", "old", "https://example.org/old.tar.zst", Ok("web")),
		rel("lex", "1.0.0", "lex", { series: "1", via: Ok("util"), raised: no_raise, is_pf: Bool.False }),
	]
	want_links = [
		link(Err(Header), "json", u("json", "2.1.0")),
		link(Err(Header), "util", "/p/util/main.roc"),
		link(Err(Header), "again", "/p/util/main.roc"),
		link(Err(Header), "web", u("web", "1.0.0")),
		link(Ok("/p/util/main.roc"), "j", u("json", "2.1.0")),
		link(Ok("/p/util/main.roc"), "deep", "/p/util/deep/main.roc"),
		link(Ok(u("web", "1.0.0")), "old", "https://example.org/old.tar.zst"),
		link(Ok("/p/util/deep/main.roc"), "lex", u("lex", "1.0.0")),
	]
	done = step([n_json, n_util, n_web, n_deep, n_lex])
	done_ok = done == Done({ rows: want_rows, links: want_links })
	if !done_ok {
		dbg done
	}
	bad_rounds == [] and done_ok
}

# R-C2 R-EC10 R-AL9 (Design 2: an app pin that is lower than a dependency needs fails): the failures of `Mvs.select` come back as a problem, only when the nodes of all followed packages are read. The lists are in byte order (Mvs gives no order).
# A `Cycle` is not tested: its start is not fixed.
expect {
	step = |entries, nodes| Closure.step({ file, entries, nodes })
	pinned = [dep("core", u("core", "1.0.0")), dep("mid", u("mid", "1.0.0"))]
	n_core = node(u("core", "1.0.0"), [])
	n_mid = node(u("mid", "1.0.0"), [dep("text", u("text", "1.1.0"))])
	n_text = node(u("text", "1.1.0"), [dep("core", u("core", "1.1.0"))])
	roots = [dep("a", u("core", "1.0.0")), dep("b", u("core", "1.1.0"))]
	other_hash = "https://github.com/acme/core/releases/download/1.0.0/otherhashotherhashotherhashotherhash.tar.zst"
	content = [dep("web", u("web", "1.0.0")), dep("mid2", u("mid", "2.0.0"))]
	n_web = node(u("web", "1.0.0"), [dep("core", u("core", "1.0.0"))])
	n_mid2 = node(u("mid", "2.0.0"), [dep("core", other_hash)])
	rows = [
		("pinned core 1.0.0, mid needs text 1.1.0: the problem is not known before its node is read", step(pinned, [n_core, n_mid]), Need([u("text", "1.1.0")])),
		("VersionConflict", step(pinned, [n_core, n_mid, n_text]), Fail(VersionConflict([{ pinned: u("core", "1.0.0"), needed: u("core", "1.1.0"), by: u("text", "1.1.0") }]))),
		("RootConflict", step(roots, [node(u("core", "1.0.0"), []), node(u("core", "1.1.0"), [])]), Fail(RootConflict([u("core", "1.0.0"), u("core", "1.1.0")]))),
		("ContentConflict: one group and version, 2 hashes", step(content, [n_web, n_mid2, node(u("core", "1.0.0"), []), node(other_hash, [])]), Fail(ContentConflict([u("core", "1.0.0"), other_hash]))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad
	bad == []
}

# R-EC10 R-E4 R-AL9 (question Q16, now R-AL9; TW24): the failure of a problem: kind `no_tuple` (exit 10) and the texts, with the label `<name> <version>`.
expect {
	view = |problem| Fail.line(Closure.failure(problem))
	prefix = "tln: error[no_tuple]: "
	rows = [
		(Cycle([u("web", "1.0.0"), u("core", "1.0.0")]), "${prefix}the closure has a cycle: acme/web 1.0.0 -> acme/core 1.0.0"),
		(RootConflict([u("core", "1.0.0"), u("core", "1.1.0")]), "${prefix}the header names one package at 2 versions or more: acme/core 1.0.0, acme/core 1.1.0"),
		(ContentConflict([u("core", "1.0.0"), "https://github.com/acme/core/releases/download/1.0.0/otherhashotherhashotherhashotherhash.tar.zst"]), "${prefix}one release has 2 hashes in the closure: acme/core 1.0.0 (2222222222222222222222corex1xoxo), acme/core 1.0.0 (otherhashotherhashotherhashotherhash)"),
		(
			VersionConflict([{ pinned: u("core", "1.0.0"), needed: u("core", "1.1.0"), by: u("text", "1.1.0") }, { pinned: u("core", "1.0.0"), needed: u("core", "1.2.0"), by: u("mid", "1.0.0") }]),
			"${prefix}acme/text 1.1.0 needs acme/core 1.1.0, but the header names acme/core 1.0.0; acme/mid 1.0.0 needs acme/core 1.2.0, but the header names acme/core 1.0.0",
		),
		(PlatformMismatch([u("pfx", "0.1.0"), u("pfx", "0.1.1")]), "${prefix}the platforms in the closure are not one release: acme/pfx 0.1.0 (22222222222222222222222pfxxox1xo), acme/pfx 0.1.1 (22222222222222222222222pfxxox1x1)"),
	]
	bad = rows.keep_if(|(problem, want)| view(problem) != want).map(|(problem, _)| view(problem))
	dbg bad
	bad == []
}

# R-C8 R-CM9 (question Q11): 2 series of one package (one URL form) in the closure. One clash for each form, in the order of its first row. `via` is the alias of a direct row, else the `via` of the row. 3 series say `3`. Two forms
# with one name (the tag `v1.0.0` and the tag `1.0.0`) are 2 packages to Roc, so they are no clash. A path row and a foreign row are never a clash.
expect {
	crow = |name, form, series, alias, via| {
		id: "${name}${series}",
		kind: Release,
		alias,
		name,
		form,
		version: "${series}.0.0",
		series,
		direct: via == Err(None),
		via,
		raised: Err(None),
		is_platform: Bool.False,
	}
	json = "github.com/acme/json/releases/download/{v}/"
	xml = "github.com/acme/xml/releases/download/{v}/"
	json_v = "github.com/acme/json/releases/download/v{v}/"
	p = other(Path, "/p/a.roc", "a", "./a.roc", Err(None))
	f = other(Foreign, "https://x.org/e.zst", "e", "https://x.org/e.zst", Err(None))
	one = [crow("acme/json", json, "2", "json", Err(None)), crow("acme/parser", "github.com/acme/parser/releases/download/{v}/", "1", "parser", Err(None)), crow("acme/json", json, "1", "json1", Ok("parser"))]
	many = [
		crow("acme/json", json, "3", "json", Err(None)),
		crow("acme/xml", xml, "1", "xml", Err(None)),
		crow("acme/json", json, "2", "j2", Ok("a")),
		crow("acme/xml", xml, "2", "x2", Ok("b")),
		crow("acme/json", json, "1", "j1", Ok("c")),
	]
	none = [crow("acme/json", json, "1", "json", Err(None)), crow("acme/json", json_v, "2", "j2", Ok("a")), p, f, p, f]
	clashes = [
		("one clash", Closure.clashes(one), [{ name: "acme/json", series: [{ series: "2", via: "json" }, { series: "1", via: "parser" }] }]),
		(
			"2 clashes, 3 series",
			Closure.clashes(many),
			[
				{ name: "acme/json", series: [{ series: "3", via: "json" }, { series: "2", via: "a" }, { series: "1", via: "c" }] },
				{ name: "acme/xml", series: [{ series: "1", via: "xml" }, { series: "2", via: "b" }] },
			],
		),
		("2 forms, path and foreign rows", Closure.clashes(none), []),
		("no row", Closure.clashes([]), []),
	]
	notes = [
		("one", Closure.notes(one), ["warning: acme/json has 2 series in the closure: 2 via json, 1 via parser. The types of the 2 series are different types."]),
		(
			"many",
			Closure.notes(many),
			[
				"warning: acme/json has 3 series in the closure: 3 via json, 2 via a, 1 via c. The types of the 3 series are different types.",
				"warning: acme/xml has 2 series in the closure: 1 via xml, 2 via b. The types of the 2 series are different types.",
			],
		),
		("none", Closure.notes(none), []),
	]
	bad_clashes = clashes.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	bad_notes = notes.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad_clashes
	dbg bad_notes
	bad_clashes == [] and bad_notes == []
}

# R-H7 R-C3 R-CM9: `Release.entries_of` gives each entry of the dependency record, with the alias and `is_platform`, in source order, and not the `roc` entry. An app and a package header have the platform entry in the list. A platform header
# gives its `packages` record.
expect {
	app_text = "app [main!] {\n\tpf: platform \"https://x.org/pf/1.0.0/pfhash.tar.zst\",\n\tjson: \"https://x.org/json/2.1.0/jsonhash.tar.zst\",\n\tutil: \"../util/main.roc\",\n\troc: \"nightly-2026-10-14-38a3029\",\n}\n\nmain! = |_| Ok({})\n"
	package_text = "package [Lib] {\n\tpf: platform \"https://x.org/pf/1.0.0/pfhash.tar.zst\",\n\tjson: \"https://x.org/json/2.1.0/jsonhash.tar.zst\",\n}\n"
	platform_text = "platform \"acme\"\n\trequires {} { main! : () => {} }\n\texposes [Std]\n\tpackages {\n\t\tjson: \"https://x.org/json/2.1.0/jsonhash.tar.zst\",\n\t\tutil: \"../util/main.roc\",\n\t}\n\tprovides [main_for_host!]\n"
	empty_text = "package [Lib] {}\n"
	read = |text| match Release.entries_of({ path: "/p/main.roc", text }) {
		Ok(entries) => Ok(entries)
		Err(f) => Err(Fail.line(f))
	}
	pf = { alias: "pf", value: "https://x.org/pf/1.0.0/pfhash.tar.zst", is_platform: Bool.True }
	json = { alias: "json", value: "https://x.org/json/2.1.0/jsonhash.tar.zst", is_platform: Bool.False }
	util = { alias: "util", value: "../util/main.roc", is_platform: Bool.False }
	rows = [
		("app", read(app_text), Ok([pf, json, util])),
		("package", read(package_text), Ok([pf, json])),
		("platform", read(platform_text), Ok([json, util])),
		("no entry", read(empty_text), Ok([])),
		("no header", read("main = 1\n"), Err("tln: error[input]: /p/main.roc: the package has no app, package or platform header")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(name, got, _)| (name, got))
	dbg bad
	bad == []
}

# L0-A6. R-H4 R-ID5 Q658 (1) (3) (slice 279a, A5): a header entry whose hash is a padded text (`13vAU...`, a leading `1` that roc does not write) or a short text is foreign
# (R-H4): its row is `Foreign`, it is never needed, and it is no group of Mvs. The roc text of the same hash (`3vAU...`) is a release URL, so the closure needs it.
# Red before 279a: both entries are `Release` (the old rule checks only a safe path part), so the first round is `Need` with both URLs.
expect {
	sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"
	at = |hash| "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/${hash}.tar.zst"
	padded = at("1${sat}")
	short = at("2222222222222222222222222222222")
	foreign_only = Closure.step({ file, entries: [dep("sat", padded), dep("short", short)], nodes: [] })
	want_foreign = Done({
		rows: [other(Foreign, padded, "sat", padded, Err(None)), other(Foreign, short, "short", short, Err(None))],
		links: [link(Err(Header), "sat", padded), link(Err(Header), "short", short)],
	})
	roc_text = Closure.step({ file, entries: [dep("sat", at(sat))], nodes: [] })
	dbg foreign_only
	foreign_only == want_foreign and roc_text == Need([at(sat)])
}

# ---- Slice 281a (docs/slices/281-package-prereleases.md, Design Q662, Q281-1 (a)) ----

# A release URL of a version with a pre-release: the fixture hash has `x` for `-` too (`-` is not base58).
u_pre = |repo, ver| {
	fixture_hash = fake_hash("${repo}x${ver.replace_each("-", "x")}")
	"https://github.com/acme/${repo}/releases/download/${ver}/${fixture_hash}.tar.zst"
}

# Slice 281a. R-C2 R-AL9 R-CM9 R-ID2 Q281-1 (a) (B6, M6): the closure walk keeps the roc rule. The header holds `json 0.26.0-rc1` and `web 1.0.0`, and `web` names `json 0.26.0`.
# For roc the text around the `X.Y.Z` run is part of the URL id, so `.../0.26.0-rc1/` and `.../0.26.0/` are 2 packages (2 groups of Mvs, `PackageUrl.group`): the walk is `Done` with 2 json rows,
# no raise, no R-C2 failure (`VersionConflict`), and no R-C8 clash. Green before 281a: a guard that 281a does not move the Q662 group (Ident) into `Closure.key_of`.
expect {
	rc = u_pre("json", "0.26.0-rc1")
	entries = [dep("json", rc), dep("web", u("web", "1.0.0"))]
	nodes = [node(rc, []), node(u("web", "1.0.0"), [dep("json", u("json", "0.26.0"))]), node(u("json", "0.26.0"), [])]
	got = match Closure.step({ file, entries, nodes }) {
		Done(walked) => Ok((walked.rows.map(|r| (r.id, r.kind, r.direct, r.raised)), Closure.clashes(walked.rows).len()))
		Need(ids) => Err(Need(ids))
		Fail(problem) => Err(Fail(problem))
	}
	dbg got
	got == Ok(([(rc, Release, Bool.True, no_raise), (u("web", "1.0.0"), Release, Bool.True, no_raise), (u("json", "0.26.0"), Release, Bool.False, no_raise)], 0))
}

# Slice 281a. R-ID2 R-ID4 R-CM9 Q662 Q281-1 (a) (B1): the rows of that walk show the Q662 identity (output only): the row of `0.26.0-rc1` has the version with its pre-release and
# the form `{v}`, as the row of `0.26.0`. They stay 2 rows (2 groups for roc), and they are one series of one form, so there is no R-C8 clash.
# Red before 281a: the rc row has the version `0.26.0` and the form `{v}-rc1`.
expect {
	rc = u_pre("json", "0.26.0-rc1")
	entries = [dep("json", rc), dep("web", u("web", "1.0.0"))]
	nodes = [node(rc, []), node(u("web", "1.0.0"), [dep("json", u("json", "0.26.0"))]), node(u("json", "0.26.0"), [])]
	got = match Closure.step({ file, entries, nodes }) {
		Done(walked) => walked.rows.keep_if(|r| r.name == "acme/json").map(|r| (r.version, r.form, r.series))
		_ => []
	}
	dbg got
	got == [("0.26.0-rc1", form_of("json"), "0.26"), ("0.26.0", form_of("json"), "0.26")]
}

# ---- Slice 279b (docs/slices/279-hash-text-prefixes.md, Design Q658 part 2) ----

# Slice 279b. L0-B6. R-ID2 R-C2 R-C8 R-AL9 Q658 part 2 Q279-1 (B1, C12, M6): the header of the real roc-signals 0.8.0 platform (research/index-missing/fixtures/signals-0.8.0-main.roc).
# The app holds the bare platform 0.8.0 (hash A), and the platform names `engine-<B>.tar.zst` of the same release (hash B). For roc these are 2 groups (the prefix is in the group, F3),
# so the walk is `Done` with 2 release rows: no `ContentConflict`, no R-C8 clash. The row of the engine has the name P5 and the form with the prefix. 2 `engine-` URLs of one version with
# 2 hashes are still one group: `ContentConflict` (byte order: `7uUr...` before `AEVC...`).
# Red before 279b: the `engine-` URL is foreign (279a), so it is a `Foreign` row and never needed.
expect {
	base = "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0"
	pf = "${base}/G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst"
	engine = "${base}/engine-AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst"
	engine2 = "${base}/engine-7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y.tar.zst"
	form = "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/"
	got = match Closure.step({ file, entries: [plat("pf", pf)], nodes: [node(pf, [dep("engine", engine)]), node(engine, [])] }) {
		Done(walked) => Ok((walked.rows.map(|r| (r.id, r.kind, r.name, r.form, r.direct)), Closure.clashes(walked.rows).len()))
		Need(ids) => Err(Need(ids))
		Fail(problem) => Err(Fail(problem))
	}
	want = Ok((
		[
			(pf, Release, "lukewilliamboswell/roc-signals", form, Bool.True),
			(engine, Release, "lukewilliamboswell/roc-signals/engine", "${form}engine-", Bool.False),
		],
		0,
	))
	two = Closure.step({ file, entries: [plat("pf", pf), dep("engine", engine2)], nodes: [node(pf, [dep("engine", engine)]), node(engine, []), node(engine2, [])] })
	dbg (got, two)
	got == want and two == Fail(ContentConflict([engine2, engine]))
}

# Slice 279b. R-H7 R-C2 (B1, risk of the scope brief "Closure.made_up"): a path entry gets a made-up release URL for Mvs (`made_up`: the bytes of the path as 3-digit numbers, in the
# dir and in the file name). With roc-app-header 0.2.0 the hash is the trailing base58 run of the file name, and `0` is not base58: a path whose last byte has a code that ends in 0
# (`n` 110, `d` 100) gives a made-up name that ends in `0`, so no hash (`NoHash`), and the path edge would lose its Mvs URL. The walk must be the same as for a path that ends in `.roc`
# (`c` 99): each path file is a row, its node is read and its URL entries join the closure. Proposed fix (for the code agent): a made-up file name that always ends in a base58
# character (for example `x<code>x.tar.zst`). This block is green with and without that trailing `x` (a path row is walked also with no Mvs URL), so it guards the rows only;
# the check of the made-up hash is the gap test of mutation M12 below (a lost R-C2 `VersionConflict`).
expect {
	entries = [dep("fun", "../lib/fun"), dep("old", "../lib/old"), dep("main", "../lib/main.roc")]
	n_fun = node("/p/lib/fun", [dep("lex", u("lex", "1.0.0"))])
	n_old = node("/p/lib/old", [dep("text", u("text", "1.0.0"))])
	n_main = node("/p/lib/main.roc", [])
	nodes = [n_fun, n_old, n_main, node(u("lex", "1.0.0"), []), node(u("text", "1.0.0"), [])]
	got = Closure.step({ file, entries, nodes: [] })
	done = Closure.step({ file, entries, nodes })
	want_rows = [
		other(Path, "/p/lib/fun", "fun", "../lib/fun", Err(None)),
		other(Path, "/p/lib/old", "old", "../lib/old", Err(None)),
		other(Path, "/p/lib/main.roc", "main", "../lib/main.roc", Err(None)),
		rel("lex", "1.0.0", "lex", { series: "1", via: Ok("fun"), raised: no_raise, is_pf: Bool.False }),
		rel("text", "1.0.0", "text", { series: "1", via: Ok("old"), raised: no_raise, is_pf: Bool.False }),
	]
	rows_ok = match done {
		Done(walked) => walked.rows == want_rows
		_ => Bool.False
	}
	dbg (got, done)
	got == Need(["/p/lib/fun", "/p/lib/old", "/p/lib/main.roc"]) and rows_ok
}

# Slice 279b gap (mutation M12). R-H7 R-C2 R-AL9 (N3): a path entry whose made-up URL has a hash joins Mvs. `../lib/fun` ends in `n` (110), so the made-up name ends in `0` without the trailing `x`:
# no hash, no Mvs URL, and the dep `lex 1.1.0` of the path file is never compared with the header pin `lex 1.0.0` (R-C2 `VersionConflict` is lost, the walk says Done).
expect {
	entries = [dep("lex", u("lex", "1.0.0")), dep("fun", "../lib/fun")]
	nodes = [node("/p/lib/fun", [dep("lex", u("lex", "1.1.0"))]), node(u("lex", "1.0.0"), []), node(u("lex", "1.1.0"), [])]
	got = Closure.step({ file, entries, nodes })
	dbg got
	match got {
		Fail(VersionConflict(rows)) => rows.len() == 1
		_ => Bool.False
	}
}

# Slice 306. R-C8 R-CM9 Q713 (6): no clash when every series of the form is a direct entry of the header (the user added them on purpose, for a move in steps). `direct` is `via == Err(None)`.
expect {
	crow = |name, form, series, alias, via| {
		id: "${name}${series}",
		kind: Release,
		alias,
		name,
		form,
		version: "${series}.0.0",
		series,
		direct: via == Err(None),
		via,
		raised: Err(None),
		is_platform: Bool.False,
	}
	json = "github.com/acme/json/releases/download/{v}/"
	xml = "github.com/acme/xml/releases/download/{v}/"
	two_direct = [crow("acme/json", json, "2", "json", Err(None)), crow("acme/json", json, "1", "json1", Err(None))]
	three_direct = [crow("acme/json", json, "3", "json3", Err(None)), crow("acme/json", json, "2", "json", Err(None)), crow("acme/json", json, "1", "json1", Err(None))]
	# xml has 2 direct series (no clash), json has a dep-only series (a clash): the clash of json stays, and only it.
	mixed_forms = [crow("acme/xml", xml, "1", "xml", Err(None)), crow("acme/json", json, "2", "json", Err(None)), crow("acme/xml", xml, "2", "xml2", Err(None)), crow("acme/json", json, "1", "j1", Ok("parser"))]
	bad = [("2 direct", Closure.clashes(two_direct)), ("3 direct", Closure.clashes(three_direct))].keep_if(|(_, got)| got != [])
	bad_notes = [("2 direct", Closure.notes(two_direct)), ("3 direct", Closure.notes(three_direct))].keep_if(|(_, got)| got != [])
	dbg bad
	dbg bad_notes
	names = |rows| Closure.clashes(rows).map(|c| c.name)
	bad == [] and bad_notes == [] and names(mixed_forms) == ["acme/json"] and Closure.notes(mixed_forms).len() == 1
}

# Slice 306. R-C8 R-CM9 Q713 (6), guard (green before 306): the warning stays when at least one series of the form has no direct row (it comes only through a dependency).
expect {
	crow = |name, form, series, alias, via| {
		id: "${name}${series}",
		kind: Release,
		alias,
		name,
		form,
		version: "${series}.0.0",
		series,
		direct: via == Err(None),
		via,
		raised: Err(None),
		is_platform: Bool.False,
	}
	json = "github.com/acme/json/releases/download/{v}/"
	two_direct_one_dep = [crow("acme/json", json, "2", "json", Err(None)), crow("acme/json", json, "1", "json1", Err(None)), crow("acme/json", json, "3", "j3", Ok("parser"))]
	one_direct_one_dep = [crow("acme/json", json, "2", "json", Err(None)), crow("acme/json", json, "1", "j1", Ok("parser"))]
	two_dep = [crow("acme/json", json, "2", "j2", Ok("a")), crow("acme/json", json, "1", "j1", Ok("b"))]
	names = |rows| Closure.clashes(rows).map(|c| c.name)
	names(two_direct_one_dep) == ["acme/json"] and names(one_direct_one_dep) == ["acme/json"] and names(two_dep) == ["acme/json"] and Closure.notes(two_direct_one_dep).len() == 1 and Closure.notes(one_direct_one_dep).len() == 1
}
