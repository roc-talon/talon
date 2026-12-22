import lib.AppName
import lib.ClosureIndex
import lib.Index
import lib.LogProof
import lib.ToolInstall
import lib.ToolKind
import lib.ToolsJson
import lib.ToolsPlan
import records.Release

AppnameTest :: [].{}

# Slice 314c2a (docs/slices/314c2-tln.md; docs/slices/314c-app-name.md N1, N12 to N16; docs/slices/314c1-registry.md N1, N5, N6, N8). Pure: the name of an app with no file prefix (a bare app), from its repository.
# `niclas-ahden/joy` gives `niclas-ahden/joy/joy`. The registry gives such an app in the answer member `apps` (slice 314c1): its `group` ends with the derived prefix (`joy-`), its `url` has no prefix.
# Red now: `AppName`, `ToolKind.choose_apps`, `ToolKind.candidates_apps` and `Index.tool_candidates` are `crash "todo"`. The expects of `ToolsJson.clash`, `ToolInstall.installed_key`, `ToolsPlan.frozen_check` and `LogProof` call functions that exist: they are red by value.

h1 = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h2 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h3 = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h4 = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

h5 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

h6 = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"

# A row of `apps` (a derived row): the group ends with the derived prefix `prefix`, the file in `url` has no prefix. `repo` is `owner/repo`. `ms` is the time in milliseconds.
derived : _, _, _, _, _ -> Release.Row
derived = |repo, prefix, hash, version, ms| {
	log_index: ms // 1000,
	hash,
	group: "github.com/${repo}/releases/download/{v}/${prefix}",
	series: "0.35",
	version,
	url: "https://github.com/${repo}/releases/download/${version}/${hash}.tar.zst",
	tag: Ok(version),
	roc_version: Err(None),
	repo: Ok(repo.with_ascii_lowercased()),
	published_at: ms,
	yanked: Bool.False,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["webhook"],
	kind: Ok(App),
}

# A row of `releases`: `prefix` is the file prefix of the bundle (`""` for none). `kind` is the kind of the artifact.
plain : _, _, _, _, _, _ -> Release.Row
plain = |repo, prefix, hash, version, kind, ms| {
	log_index: ms // 1000,
	hash,
	group: "github.com/${repo}/releases/download/{v}/${prefix}",
	series: "0.35",
	version,
	url: "https://github.com/${repo}/releases/download/${version}/${prefix}${hash}.tar.zst",
	tag: Ok(version),
	roc_version: Err(None),
	repo: Ok(repo.with_ascii_lowercased()),
	published_at: ms,
	yanked: Bool.False,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["webhook"],
	kind,
}

joy = "niclas-ahden/joy"

# N1: the full name of the app of a repository. The derived name is `Ident.shown` of the lower-case repository name and `-` (Q-C2 of slice 314c1). The spelling of `owner/repo` stays as typed.
expect {
	got = |name| AppName.of_repo(name)
	[got(joy), got("o/roc-x"), got("o/Roc-X"), got("o/Joy"), got("o/roc"), got("o/My.App"), got("o/a.b_"), got("o/--"), got("joy"), got("o/r/x"), got("/r"), got("o/")]
		== [Ok("niclas-ahden/joy/joy"), Ok("o/roc-x/x"), Ok("o/Roc-X/x"), Ok("o/Joy/joy"), Ok("o/roc/roc"), Ok("o/My.App/my.app"), Ok("o/a.b_/a.b"), Err(NoName), Err(NotRepo), Err(NotRepo), Err(NotRepo), Err(NotRepo)]
}

# N16 (`tln x --offline`): the names that a typed `owner/repo` can mean. The typed name first, then the derived full name. A full name, a name with no derived name and a text that is no name: only the name.
expect AppName.offline_names("niclas-ahden/joy") == ["niclas-ahden/joy", "niclas-ahden/joy/joy"] and AppName.offline_names("o/roc-x") == ["o/roc-x", "o/roc-x/x"] and AppName.offline_names("niclas-ahden/joy/joy") == ["niclas-ahden/joy/joy"] and AppName.offline_names("o/--") == ["o/--"] and AppName.offline_names("joy") == ["joy"]

# N12: the name of a row of `apps` comes from its `group`. The URL has no prefix and so no name part. A group with no prefix and a group of another host are `NotDerived`. A tag text before `{v}` (`v1.0.0`) does not change the name.
expect {
	name = |row| AppName.row_name(row)
	vtag = { ..derived("o/joy", "joy-", h1, "1.0.0", 1000), group: "github.com/o/joy/releases/download/v{v}/joy-", url: "https://github.com/o/joy/releases/download/v1.0.0/${h1}.tar.zst" }
	other_host = { ..derived("o/joy", "joy-", h1, "1.0.0", 1000), group: "example.com/o/joy/releases/download/{v}/joy-" }
	[
		name(derived(joy, "joy-", h1, "0.35.0", 1000)),
		name(derived("o/roc-x", "x-", h1, "0.35.0", 1000)),
		name(derived("Acme/Qux", "qux-", h1, "1.0.0", 1000)),
		name(plain("acme/qux", "engine-", h1, "1.0.0", Ok(App), 1000)),
		name(vtag),
		name(plain(joy, "", h1, "0.35.0", Ok(Platform), 1000)),
		name(other_host),
	]
		== [Ok("niclas-ahden/joy/joy"), Ok("o/roc-x/x"), Ok("Acme/Qux/qux"), Ok("acme/qux/engine"), Ok("o/joy/joy"), Err(NotDerived), Err(NotDerived)]
}

# N12, N16: the identity of a bare URL as the app of its repository. The URL stays the real one. The group, the prefix and the name are derived. The hash and the version are those of the URL.
expect {
	url = "https://github.com/niclas-ahden/joy/releases/download/0.35.0/${h1}.tar.zst"
	ident = AppName.ident_of(url)
	got = ident.map_ok(|i| (i.name, i.prefix, i.group.form, i.version, i.hash, i.label, i.url))
	got == Ok((Ok("niclas-ahden/joy/joy"), "joy-", "github.com/niclas-ahden/joy/releases/download/{v}/joy-", "0.35.0", h1, Ok("niclas-ahden/joy/joy@0.35.0"), url))
}

expect {
	rx = AppName.ident_of("https://github.com/o/roc-x/releases/download/1.0.0-rc1/${h1}.tar.zst").map_ok(|i| (i.name, i.prefix, i.group.form, i.version))
	nope = AppName.ident_of("https://github.com/o/--/releases/download/1.0.0/${h1}.tar.zst")
	foreign = AppName.ident_of("./app.roc")
	rx == Ok((Ok("o/roc-x/x"), "x-", "github.com/o/roc-x/releases/download/{v}/x-", "1.0.0-rc1")) and nope == Err(NoName) and foreign == Err(Foreign)
}

# N12: the candidates of `apps`. The name of the candidate is the derived name, the URL is the real URL, the tag, the time (seconds) and the group are those of the row. A row of another repository, a withdrawn row, a name of 2 parts and the name of another app give none.
expect {
	view = |list| list.map(|c| (c.url, c.ident.name, c.ident.prefix, c.ident.group.form, c.ident.version, c.ident.hash, c.tag, c.published_at))
	one = derived(joy, "joy-", h1, "0.35.0", 5000000)
	two = derived(joy, "joy-", h2, "0.36.0", 6000000)
	other_repo = derived("someone/joy", "joy-", h3, "0.36.0", 6000000)
	withdrawn = { ..derived(joy, "joy-", h4, "0.37.0", 7000000), withdrawn: Ok("asset-replaced") }
	apps = [one, two, other_repo, withdrawn]
	got = view(AppName.app_candidates({ apps, name: "niclas-ahden/joy/joy" }))
	want = [
		("https://github.com/niclas-ahden/joy/releases/download/0.35.0/${h1}.tar.zst", Ok("niclas-ahden/joy/joy"), "joy-", "github.com/niclas-ahden/joy/releases/download/{v}/joy-", "0.35.0", h1, "0.35.0", 5000),
		("https://github.com/niclas-ahden/joy/releases/download/0.36.0/${h2}.tar.zst", Ok("niclas-ahden/joy/joy"), "joy-", "github.com/niclas-ahden/joy/releases/download/{v}/joy-", "0.36.0", h2, "0.36.0", 6000),
	]
	got == want and AppName.app_candidates({ apps, name: "niclas-ahden/joy" }) == [] and AppName.app_candidates({ apps, name: "niclas-ahden/joy/other" }) == [] and AppName.app_candidates({ apps: [], name: "niclas-ahden/joy/joy" }) == []
}

# N15: the same tool. `owner/repo` and `owner/repo/<derived>` are one tool; any other pair of names is not.
expect {
	same = |a, b| AppName.same_tool(a, b)
	[same(joy, "niclas-ahden/joy/joy"), same("niclas-ahden/joy/joy", joy), same("o/roc-x", "o/roc-x/x"), same(joy, joy), same(joy, "niclas-ahden/joy/engine"), same("o/roc-x", "o/roc-x/roc-x"), same("a/joy", "b/joy/joy"), same("o/--", "o/--/x")]
		== [Bool.True, Bool.True, Bool.True, Bool.True, Bool.False, Bool.False, Bool.False, Bool.False]
}

# N14: the choice for a typed `owner/repo`, with the rows of `apps`. The repository is `acme/qux`: its derived name is `qux`. See the table of `ToolKind.choose_apps`.
# Row 2: a derived app, with a bare platform beside it (the joy shape), and the app alone in its release.
expect {
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	ToolKind.choose_apps({ name: "acme/qux", rows: [pf], apps: [ap] }) == Prefixed("acme/qux/qux") and ToolKind.choose_apps({ name: "acme/qux", rows: [], apps: [ap] }) == Prefixed("acme/qux/qux")
}

# N14 row 1: a bare app row in `releases` (an older registry) wins first, also when a derived app is there (the label of that app has the plain group).
expect {
	bare = plain("acme/qux", "", h1, "1.0.0", Ok(App), 1000)
	ap = derived("acme/qux", "qux-", h2, "1.1.0", 2000)
	ToolKind.choose_apps({ name: "acme/qux", rows: [bare], apps: [ap] }) == Bare and ToolKind.choose_apps({ name: "acme/qux", rows: [bare, plain("acme/qux", "engine-", h3, "1.2.0", Ok(App), 3000)], apps: [ap] }) == Bare
}

# N14 row 2: the derived name wins over another prefix, and over 2 other prefixes (no `Several`). A real file with the derived prefix (`qux-<hash>`) has the derived name too.
expect {
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	engine = plain("acme/qux", "engine-", h3, "1.0.0", Ok(App), 2000)
	helper = plain("acme/qux", "helper-", h4, "1.0.0", Ok(App), 3000)
	real = plain("acme/qux", "qux-", h5, "1.0.0", Ok(App), 1000)
	[
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine], apps: [ap] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine, helper], apps: [ap] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine, helper, real], apps: [] }),
	]
		== [Prefixed("acme/qux/qux"), Prefixed("acme/qux/qux"), Prefixed("acme/qux/qux")]
}

# N14 rows 4 and 5: no derived app. One prefix is the name (K9). Two or more prefixes are the list of names (K10). A package with the derived prefix is no app. `roc-x`: the derived name is `x`.
expect {
	engine = plain("acme/qux", "engine-", h3, "1.0.0", Ok(App), 2000)
	helper = plain("acme/qux", "helper-", h4, "1.0.0", Ok(App), 3000)
	pk = plain("acme/qux", "qux-", h5, "1.0.0", Ok(Package), 1000)
	rx = derived("o/roc-x", "x-", h2, "1.0.0", 1000)
	[
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine], apps: [] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine, helper], apps: [] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine, pk], apps: [] }),
		ToolKind.choose_apps({ name: "o/roc-x", rows: [], apps: [rx] }),
	]
		== [Prefixed("acme/qux/engine"), Several(["acme/qux/engine", "acme/qux/helper"]), Prefixed("acme/qux/engine"), Prefixed("o/roc-x/x")]
}

# N14 with K13, K20: a yanked or a withdrawn derived app does not count. A live app of another prefix is then the choice. With no live app and known kinds: `NoApp`.
expect {
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	yanked = { ..ap, yanked: Bool.True }
	withdrawn = { ..ap, withdrawn: Ok("asset-replaced") }
	engine = plain("acme/qux", "engine-", h3, "1.0.0", Ok(App), 2000)
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	[
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine], apps: [yanked] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [engine], apps: [withdrawn] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [pf], apps: [yanked] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [pf], apps: [withdrawn] }),
	]
		== [Prefixed("acme/qux/engine"), Prefixed("acme/qux/engine"), NoApp, NoApp]
}

# N14: a derived app of another repository is not read. A typed `owner/repo/<shown>` is the flow of today (K14). No row at all is the flow of today.
expect {
	other = derived("someone/qux", "qux-", h2, "1.0.0", 1000)
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	[
		ToolKind.choose_apps({ name: "acme/qux", rows: [pf], apps: [other] }),
		ToolKind.choose_apps({ name: "acme/qux/qux", rows: [pf], apps: [ap] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [], apps: [] }),
	]
		== [NoApp, Today, Today]
}

# N14, no `apps` member: the choice is the choice of `choose` for the same rows (guard: an answer with no `apps` works as today).
expect {
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	bare = plain("acme/qux", "", h2, "1.0.0", Ok(App), 1000)
	engine = plain("acme/qux", "engine-", h3, "1.0.0", Ok(App), 2000)
	unknown = plain("acme/qux", "engine-", h4, "1.0.0", Err(None), 2000)
	sets = [[pf], [bare], [pf, engine], [engine, plain("acme/qux", "helper-", h4, "1.0.0", Ok(App), 3000)], [pf, unknown], []]
	sets.map(|rows| ToolKind.choose_apps({ name: "acme/qux", rows, apps: [] })) == sets.map(|rows| ToolKind.choose({ name: "acme/qux", rows }))
}

# N12, N14: the candidates after a choice. `Prefixed(derived name)`: the derived rows of `apps` and the real rows of that name, with no yanked row and no other name, in the order of `log_index`. Another name of the same repository keeps its own rows.
expect {
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	a1 = derived("acme/qux", "qux-", h2, "1.0.0", 2000)
	a2 = derived("acme/qux", "qux-", h3, "1.1.0", 4000)
	a3 = { ..derived("acme/qux", "qux-", h4, "1.2.0", 5000), yanked: Bool.True }
	real = plain("acme/qux", "qux-", h5, "0.9.0", Ok(App), 1000)
	engine = plain("acme/qux", "engine-", h6, "1.0.0", Ok(App), 3000)
	rows = [pf, real, engine]
	apps = [a1, a2, a3]
	list = ToolKind.candidates_apps({ name: "acme/qux", choice: Prefixed("acme/qux/qux"), list: [], rows, apps })
	engine_list = ToolKind.candidates_apps({ name: "acme/qux", choice: Prefixed("acme/qux/engine"), list: [], rows, apps })
	versions = |l| l.map(|c| c.ident.version)
	names = |l| l.map(|c| c.ident.name)
	versions(list) == ["0.9.0", "1.0.0", "1.1.0"] and names(list) == List.repeat(Ok("acme/qux/qux"), 3) and versions(engine_list) == ["1.0.0"] and names(engine_list) == [Ok("acme/qux/engine")]
}

# N12, K14: a typed `owner/repo/<shown>` is `Today`, and the derived rows of `apps` with that name are still its candidates (added to `list`, no yanked row). A typed name of another app gets none. `Bare`, `Today` of 2 parts and `NoApp`: the apps are not read, `list` as `candidates` gives it.
expect {
	pf = plain("acme/qux", "", h1, "1.0.0", Ok(Platform), 1000)
	bare = plain("acme/qux", "", h2, "1.1.0", Ok(App), 2000)
	a1 = derived("acme/qux", "qux-", h3, "1.2.0", 3000)
	a2 = { ..derived("acme/qux", "qux-", h4, "1.3.0", 4000), yanked: Bool.True }
	apps = [a1, a2]
	today = ClosureIndex.candidates({ releases: [pf, bare], artifacts: [], name: "acme/qux" })
	versions = |l| l.map(|c| c.ident.version)
	full = ToolKind.candidates_apps({ name: "acme/qux/qux", choice: Today, list: [], rows: [pf], apps })
	other = ToolKind.candidates_apps({ name: "acme/qux/other", choice: Today, list: [], rows: [pf], apps })
	two = ToolKind.candidates_apps({ name: "acme/qux", choice: Today, list: today, rows: [pf, bare], apps })
	bare_only = ToolKind.candidates_apps({ name: "acme/qux", choice: Bare, list: today, rows: [pf, bare], apps })
	no_app = ToolKind.candidates_apps({ name: "acme/qux", choice: NoApp, list: today, rows: [pf, bare], apps })
	versions(full) == ["1.2.0"] and other == [] and versions(two) == ["1.0.0", "1.1.0"] and versions(bare_only) == ["1.0.0", "1.1.0"] and versions(no_app) == ["1.0.0", "1.1.0"]
}

# N15: a tool that is installed as `o/r` (from a bare file) and the full name `o/r/<derived>` are one tool for the binary name and the full name (`ToolsJson.clash`). The same key and the same tool is `Same`. Another key and the same tool is `Elsewhere`.
# The same key and another tool stays `Taken`, also for another name of the same repository.
expect {
	entries = [
		{ key: "joy", name: "niclas-ahden/joy", source: Release({ version: "0.34.0", url: "u" }) },
		{ key: "roc-x", name: "o/roc-x", source: Release({ version: "1.0.0", url: "v" }) },
		{ key: "eng", name: "acme/qux/engine", source: Release({ version: "1.0.0", url: "w" }) },
	]
	clash = |key, name| match ToolsJson.clash({ entries, key, name }) {
		Free => "free"
		Same(e) => "same ${e.key}"
		Taken(e) => "taken ${e.key} ${e.name}"
		Elsewhere(e) => "elsewhere ${e.key}"
	}
	rows = [
		(clash("joy", "niclas-ahden/joy/joy"), "same joy"),
		(clash("x", "o/roc-x/x"), "elsewhere roc-x"),
		(clash("joy", "someone/joy/joy"), "taken joy niclas-ahden/joy"),
		(clash("joy", "niclas-ahden/joy/engine"), "taken joy niclas-ahden/joy"),
		(clash("qux", "acme/qux/qux"), "free"),
		(clash("eng", "acme/qux/engine"), "same eng"),
		(clash("eng", "acme/qux/qux"), "taken eng acme/qux/engine"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# N15: `tln tool install` with no `--as` takes the key of the installed tool of the same app (R-T26). The installed name `o/r` and the full name `o/r/<derived>` are one app.
expect {
	entries = [
		{ key: "roc-x", name: "o/roc-x", source: Release({ version: "1.0.0", url: "v" }) },
		{ key: "joy", name: "niclas-ahden/joy/joy", source: Release({ version: "0.34.0", url: "u" }) },
	]
	key = |name| ToolInstall.installed_key({ entries, name })
	[key("o/roc-x/x"), key("niclas-ahden/joy/joy"), key("niclas-ahden/joy"), key("o/roc-x/other"), key("niclas-ahden/joy/engine")] == [Ok("roc-x"), Ok("joy"), Ok("joy"), Err(None), Err(None)]
}

# N15: the check of the `[tools]` of `install --frozen`: the name of a bare URL is `owner/repo`, and the ref `owner/repo/<derived>` of the same repository is the same app. Another name after the repository, and another repository, are findings.
expect {
	bare = |repo, hash| "https://github.com/${repo}/releases/download/0.35.0/${hash}.tar.zst"
	e = |key, ref, url, line| { key, ref, url: Ok(url), line }
	check = |tools| match ToolsPlan.frozen_check({ path: "/p/talon.toml", tools }) {
		Ok({}) => "ok"
		Err(f) => "${f.kind.code().to_str()} ${f.message}"
	}
	ok = [e("a", "niclas-ahden/joy/joy", bare("niclas-ahden/joy", h1), 2), e("b", "niclas-ahden/joy", bare("niclas-ahden/joy", h1), 3), e("c", "o/roc-x/x@0.35.0", bare("o/roc-x", h2), 4), e("d", "niclas-ahden/joy/joy@latest", bare("niclas-ahden/joy", h1), 5)]
	bad = [e("a", "niclas-ahden/joy/engine", bare("niclas-ahden/joy", h1), 2), e("b", "someone/joy/joy", bare("niclas-ahden/joy", h1), 3), e("c", "o/roc-x/roc-x", bare("o/roc-x", h2), 4)]
	check(ok) == "ok" and check(bad) == "14 the [tools] of /p/talon.toml are not locked: tools.a: the url is of niclas-ahden/joy, the ref is of niclas-ahden/joy/engine; tools.b: the url is of niclas-ahden/joy, the ref is of someone/joy/joy; tools.c: the url is of o/roc-x, the ref is of o/roc-x/roc-x"
}

# --- N16: the candidates of a GitHub list for a tool name ---
release = |tag, names| {
	asset = |name| "{\"id\":7,\"name\":\"${name}\",\"size\":100,\"browser_download_url\":\"https://github.com/o/joy/releases/download/${tag}/${name}\"}"
	"{\"id\":1,\"tag_name\":\"${tag}\",\"draft\":false,\"prerelease\":false,\"published_at\":\"2026-12-01T10:00:00Z\",\"assets\":[${Str.join_with(names.map(asset), ",")}]}"
}

page = |releases| "[${Str.join_with(releases, ",")}]"

view : Try({ list : List(Index.Candidate), warnings : List(Str) }, [BadPage(U64)]) -> Try({ list : List((Str, Try(Str, [NoName]), Str, Str, Str)), warnings : List(Str) }, [BadPage(U64)])
view = |r| match r {
	Ok(found) => Ok({ list: found.list.map(|c| (c.ident.version, c.ident.name, c.ident.prefix, c.ident.group.form, c.url)), warnings: found.warnings })
	Err(e) => Err(e)
}

tool_list : Str, Str, List(Str) -> Try({ list : List((Str, Try(Str, [NoName]), Str, Str, Str)), warnings : List(Str) }, [BadPage(U64)])
tool_list = |repo, name, pages| view(Index.tool_candidates({ owner: "o", repo, pages, known: [], name }))

# N16: a release with a bare platform and a bare app (a pair): both files are candidates for the derived name, in the order of the assets. `first_app!` reads the header and skips the platform. No warning.
expect {
	pair = page([release("0.35.0", ["${h1}.tar.zst", "${h2}.tar.zst"])])
	form = "github.com/o/joy/releases/download/{v}/joy-"
	tool_list("joy", "o/joy/joy", [pair])
		== Ok({
			list: [
				("0.35.0", Ok("o/joy/joy"), "joy-", form, "https://github.com/o/joy/releases/download/0.35.0/${h1}.tar.zst"),
				("0.35.0", Ok("o/joy/joy"), "joy-", form, "https://github.com/o/joy/releases/download/0.35.0/${h2}.tar.zst"),
			],
			warnings: [],
		})
}

# N16: an app that is alone in its release, and 3 releases with 1, 2 and 1 bare files (the order of the releases and of the assets stays). `roc-x`: the name is `o/roc-x/x`.
expect {
	one = page([release("0.34.0", ["${h1}.tar.zst"])])
	three = page([release("0.36.0", ["${h3}.tar.zst"]), release("0.35.0", ["${h1}.tar.zst", "${h2}.tar.zst"]), release("0.34.0", ["${h4}.tar.zst"])])
	versions = |r| r.map_ok(|f| f.list.map(|(v, _, _, _, u)| (v, u.drop_prefix("https://github.com/o/joy/releases/download/"))))
	rx = tool_list("roc-x", "o/roc-x/x", [one]).map_ok(|f| f.list.map(|(_, n, p, form, _)| (n, p, form)))
	versions(tool_list("joy", "o/joy/joy", [one])) == Ok([("0.34.0", "0.34.0/${h1}.tar.zst")]) and versions(tool_list("joy", "o/joy/joy", [three])) == Ok([("0.36.0", "0.36.0/${h3}.tar.zst"), ("0.35.0", "0.35.0/${h1}.tar.zst"), ("0.35.0", "0.35.0/${h2}.tar.zst"), ("0.34.0", "0.34.0/${h4}.tar.zst")]) and rx == Ok([(Ok("o/roc-x/x"), "x-", "github.com/o/roc-x/releases/download/{v}/x-")])
}

# N16: a file with the real prefix is the app. The bare files of that release are not candidates for the derived name. A release with no real prefix still gives its bare files. A real prefix of another name (`engine-`) is not the derived name: the bare files are candidates.
expect {
	both = page([release("0.35.0", ["${h1}.tar.zst", "joy-${h2}.tar.zst"]), release("0.34.0", ["${h3}.tar.zst", "${h4}.tar.zst"]), release("0.33.0", ["${h5}.tar.zst", "engine-${h6}.tar.zst"])])
	got = tool_list("joy", "o/joy/joy", [both]).map_ok(|f| f.list.map(|(v, n, p, _, u)| (v, n, p, u.drop_prefix("https://github.com/o/joy/releases/download/"))))
	got
		== Ok([
			("0.35.0", Ok("o/joy/joy"), "joy-", "0.35.0/joy-${h2}.tar.zst"),
			("0.34.0", Ok("o/joy/joy"), "joy-", "0.34.0/${h3}.tar.zst"),
			("0.34.0", Ok("o/joy/joy"), "joy-", "0.34.0/${h4}.tar.zst"),
			("0.33.0", Ok("o/joy/joy"), "joy-", "0.33.0/${h5}.tar.zst"),
		])
}

# N16 guard: another name keeps today's rules. `owner/repo` with 2 bare files has no candidate and the R-DI4 warning (`add` and `direct` do not change). A name that is not the derived name has no bare candidate. `engine`: the file with its prefix.
expect {
	pair = page([release("0.35.0", ["${h1}.tar.zst", "${h2}.tar.zst"])])
	with_engine = page([release("0.35.0", ["${h1}.tar.zst", "engine-${h2}.tar.zst"])])
	today = tool_list("joy", "o/joy", [pair])
	engine = tool_list("joy", "o/joy/engine", [with_engine]).map_ok(|f| f.list.map(|(_, n, p, _, _)| (n, p)))
	other = tool_list("joy", "o/joy/engine", [pair])
	today == Ok({ list: [], warnings: ["o/joy 0.35.0: the release has 2 package assets with no prefix (${h1}, ${h2}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."] }) and engine == Ok([(Ok("o/joy/engine"), "engine-")]) and other == Ok({ list: [], warnings: ["o/joy 0.35.0: the release has 2 package assets with no prefix (${h1}, ${h2}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."] })
}

# N16: a page that is not a list is `BadPage` as in `Index.candidates`.
expect Index.tool_candidates({ owner: "o", repo: "joy", pages: ["{}"], known: [], name: "o/joy/joy" }) == Err(BadPage(1))

# --- N13: the log check of a tool release with a derived group ---
leaf_of = |row| { grp: row.group, version: row.version, hash: row.hash, time: 1788264000000 }

# N13: for a tool, the URL with no prefix is the URL of a derived group of the repository of the URL. The leaf is the leaf of the row (the group with the derived prefix).
expect {
	row = derived(joy, "joy-", h1, "0.35.0", 5000000)
	rx = derived("o/roc-x", "x-", h2, "1.0.0", 5000000)
	upper = derived("Acme/QUX", "qux-", h3, "1.0.0", 5000000)
	vtag = { ..derived("o/joy", "joy-", h4, "1.0.0", 5000000), group: "github.com/o/joy/releases/download/v{v}/joy-", url: "https://github.com/o/joy/releases/download/v1.0.0/${h4}.tar.zst" }
	check = |name, r| LogProof.check_leaf(LogProof.tool_check({ name, row: r }), leaf_of(r))
	[check("niclas-ahden/joy/joy", row), check("o/roc-x/x", rx), check("Acme/QUX/qux", upper), check("o/joy/joy", vtag)] == [Ok({}), Ok({}), Ok({}), Ok({})]
}

# N13: the entry of the log is still compared first (T1), and the URL of a row with a derived group is compared with the hash of the leaf.
expect {
	row = derived(joy, "joy-", h1, "0.35.0", 5000000)
	tool = LogProof.tool_check({ name: "niclas-ahden/joy/joy", row })
	leaf = leaf_of(row)
	[LogProof.check_leaf(tool, { ..leaf, hash: h2 }), LogProof.check_leaf(tool, { ..leaf, grp: "github.com/niclas-ahden/joy/releases/download/{v}/" }), LogProof.check_leaf({ ..tool, url: "https://github.com/niclas-ahden/joy/releases/download/0.35.0/${h2}.tar.zst" }, leaf)]
		== [Err(EntryDiffers), Err(EntryDiffers), Err(UrlDiffers)]
}

# N13: refused for a tool when the group is not the derived group of the repository of the URL: the group of another repository, another prefix (`engine-`), a prefix of another repository name, a group of another host.
expect {
	url = "https://github.com/niclas-ahden/joy/releases/download/0.35.0/${h1}.tar.zst"
	with_group = |group| { ..derived(joy, "joy-", h1, "0.35.0", 5000000), group, url }
	check = |group| {
		row = with_group(group)
		LogProof.check_leaf(LogProof.tool_check({ name: "niclas-ahden/joy/joy", row }), leaf_of(row))
	}
	[
		check("github.com/someone/joy/releases/download/{v}/joy-"),
		check("github.com/niclas-ahden/joy/releases/download/{v}/engine-"),
		check("github.com/niclas-ahden/other/releases/download/{v}/other-"),
		check("example.com/niclas-ahden/joy/releases/download/{v}/joy-"),
		check("github.com/niclas-ahden/joy/releases/download/{v}/joy"),
	]
		== List.repeat(Err(UrlDiffers), 5)
}

# N13: refused for a package. A row that a package command checks (`LogProof.to_check`) with a derived group and a URL with no prefix is `UrlDiffers`, whatever the group is. The strict compare of `add` and `lock` stays.
expect {
	row = derived(joy, "joy-", h1, "0.35.0", 5000000)
	checks = LogProof.to_check({ before: [], after: [{ alias: "joy", name: "niclas-ahden/joy", url: row.url }], rows: [row] })
	checks.map(|c| LogProof.check_leaf(c, leaf_of(row))) == [Err(UrlDiffers)]
}

# N13 guard: the checks of today. A tool row with a real prefix, and a bare tool row with the plain group (an older registry), are as before.
expect {
	real = plain("acme/foo", "engine-", h1, "1.0.0", Ok(App), 5000000)
	bare = plain("acme/foo", "", h2, "1.0.0", Ok(App), 5000000)
	check = |r| LogProof.check_leaf(LogProof.tool_check({ name: "acme/foo", row: r }), leaf_of(r))
	[check(real), check(bare)] == [Ok({}), Ok({})]
}
