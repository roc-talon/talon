import lib.AppName
import lib.Ident
import lib.Index
import lib.ToolKind
import lib.XCache
import records.Release

Appname2Test :: [].{}

# Slice 314c2a, section 10 (docs/slices/314c2-tln.md; Design Q727): the tests of the 6 decisions of the user. This file is new. The approved file `AppnameTest.roc` is not changed.
# Red now: `choose_apps` has a stub body, and `AppName.local_choice`, `XCache.same_app` and `Index.tool_candidates` are `crash "todo"`.

h1 = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h2 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h3 = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h4 = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

h5 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

h6 = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"

derived : _, _, _, _, _ -> Release.Row
derived = |repo, prefix, hash, version, ms| {
	log_index: ms // 1000,
	hash,
	group: "github.com/${repo}/releases/download/{v}/${prefix}",
	series: "1",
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

plain : _, _, _, _, _, _ -> Release.Row
plain = |repo, prefix, hash, version, kind, ms| {
	log_index: ms // 1000,
	hash,
	group: "github.com/${repo}/releases/download/{v}/${prefix}",
	series: "1",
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

# --- Q-c2-1 (N14): a derived app wins also when a row of `releases` has no known kind (K12 gave `Today` before) ---
expect {
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	unknown_pf = plain("acme/qux", "", h1, "1.0.0", Err(None), 1000)
	unknown_eng = plain("acme/qux", "engine-", h3, "1.0.0", Err(None), 2000)
	known_eng = plain("acme/qux", "engine-", h4, "1.0.0", Ok(App), 3000)
	[
		ToolKind.choose_apps({ name: "acme/qux", rows: [unknown_pf], apps: [ap] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [unknown_pf, unknown_eng], apps: [ap] }),
		ToolKind.choose_apps({ name: "acme/qux", rows: [unknown_eng, known_eng], apps: [ap] }),
	]
		== List.repeat(Prefixed("acme/qux/qux"), 3)
}

# Q-c2-1: a bare app row of `releases` still wins first (N14 row 1), also with an unknown row beside it.
expect {
	ap = derived("acme/qux", "qux-", h2, "1.1.0", 2000)
	bare = plain("acme/qux", "", h1, "1.0.0", Ok(App), 1000)
	unknown = plain("acme/qux", "engine-", h3, "1.0.0", Err(None), 1000)
	ToolKind.choose_apps({ name: "acme/qux", rows: [bare, unknown], apps: [ap] }) == Bare
}

# Q-c2-1: the rule of K12 stays when no derived app is live: no `apps`, or a yanked or withdrawn derived app, with a row of unknown kind, is `Today`. With `apps: []` the result is the result of `choose`.
expect {
	ap = derived("acme/qux", "qux-", h2, "1.0.0", 1000)
	yanked = { ..ap, yanked: Bool.True }
	withdrawn = { ..ap, withdrawn: Ok("asset-replaced") }
	unknown = plain("acme/qux", "engine-", h3, "1.0.0", Err(None), 2000)
	rows = [unknown]
	[
		ToolKind.choose_apps({ name: "acme/qux", rows, apps: [] }),
		ToolKind.choose_apps({ name: "acme/qux", rows, apps: [yanked] }),
		ToolKind.choose_apps({ name: "acme/qux", rows, apps: [withdrawn] }),
	]
		== [ToolKind.choose({ name: "acme/qux", rows }), Today, Today]
}

# --- Q-c2-3 (N16): 3 or more bare files in one release: no candidate for the derived name, and the warning of R-DI4. The neighbour releases with 1 or 2 files are not changed ---
release = |tag, names| {
	asset = |name| "{\"id\":7,\"name\":\"${name}\",\"size\":100,\"browser_download_url\":\"https://github.com/o/joy/releases/download/${tag}/${name}\"}"
	"{\"id\":1,\"tag_name\":\"${tag}\",\"draft\":false,\"prerelease\":false,\"published_at\":\"2026-12-01T10:00:00Z\",\"assets\":[${Str.join_with(names.map(asset), ",")}]}"
}

view : Try({ list : List(Index.Candidate), warnings : List(Str) }, [BadPage(U64)]) -> Try({ list : List((Str, Str)), warnings : List(Str) }, [BadPage(U64)])
view = |r| match r {
	Ok(found) => Ok({ list: found.list.map(|c| (c.ident.version, c.ident.hash)), warnings: found.warnings })
	Err(e) => Err(e)
}

expect {
	page = "[${Str.join_with([release("0.37.0", ["${h1}.tar.zst"]), release("0.36.0", ["${h2}.tar.zst", "${h3}.tar.zst", "${h4}.tar.zst"]), release("0.35.0", ["${h5}.tar.zst", "${h6}.tar.zst"])], ",")}]"
	view(Index.tool_candidates({ owner: "o", repo: "joy", pages: [page], known: [], name: "o/joy/joy" }))
		== Ok({ list: [("0.37.0", h1), ("0.35.0", h5), ("0.35.0", h6)], warnings: ["o/joy 0.36.0: the release has 3 package assets with no prefix (${h2}, ${h3}, ${h4}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."] })
}

# Q-c2-3: a release with 3 bare files and a real file `joy-<hash>`: the real prefix is the app (as in the pair), no warning for the bare files of the derived name.
expect {
	page = "[${release("0.36.0", ["${h1}.tar.zst", "${h2}.tar.zst", "${h3}.tar.zst", "joy-${h4}.tar.zst"])}]"
	view(Index.tool_candidates({ owner: "o", repo: "joy", pages: [page], known: [], name: "o/joy/joy" })).map_ok(|f| f.list) == Ok([("0.36.0", h4)])
}

# --- Q-c2-4: `x owner/repo --offline`: which local build ---
choice = |name, names| AppName.local_choice({ name, names })

# (1) The exact name wins, also when the derived name and other names are there. (2) Else the derived name, also with other names.
expect {
	[
		choice("acme/qux", ["acme/qux/qux", "acme/qux", "acme/qux/engine"]),
		choice("acme/qux", ["acme/qux/engine", "acme/qux/qux", "acme/qux/helper"]),
		choice("acme/qux", ["acme/qux/qux"]),
		choice("acme/roc-x", ["acme/roc-x/x", "acme/roc-x/other"]),
	]
		== [Found("acme/qux"), Found("acme/qux/qux"), Found("acme/qux/qux"), Found("acme/roc-x/x")]
}

# (3) Exactly one other name of the repository (the same name from an entry and an installed tool counts once). (4) 2 names or more: the list, each once, in byte order.
expect {
	[
		choice("acme/qux", ["acme/qux/engine"]),
		choice("acme/qux", ["acme/qux/engine", "acme/qux/engine"]),
		choice("acme/qux", ["acme/qux/helper", "acme/qux/engine", "acme/qux/helper"]),
		choice("acme/qux", ["acme/qux/c", "acme/qux/a", "acme/qux/b"]),
	]
		== [Found("acme/qux/engine"), Found("acme/qux/engine"), Several(["acme/qux/engine", "acme/qux/helper"]), Several(["acme/qux/a", "acme/qux/b", "acme/qux/c"])]
}

# The names must be of the same repository, `owner/repo` compared as it is written. No local name: `None`. A typed name of 3 parts is the exact name only. A repository with no derived name still has the other-name rule.
expect {
	[
		choice("acme/qux", ["acme/quxx/engine", "other/qux/engine", "Acme/qux/engine", "acme/qux"]),
		choice("acme/qux", ["acme/quxx/engine", "other/qux/engine", "Acme/qux/engine"]),
		choice("acme/qux", []),
		choice("acme/qux/engine", ["acme/qux/engine", "acme/qux/qux"]),
		choice("acme/qux/engine", ["acme/qux/qux", "acme/qux"]),
		choice("o/--", ["o/--/a"]),
		choice("o/--", ["o/--/a", "o/--/b"]),
	]
		== [Found("acme/qux"), None, None, Found("acme/qux/engine"), None, Found("o/--/a"), Several(["o/--/a", "o/--/b"])]
}

# --- Q-c2-5: `x owner/repo` with the network: an `x` entry that is stored as `owner/repo` stands for the registry's `owner/repo/<derived>` when the hash is the same ---
cand = |url| match Ident.of_url(url) {
	Ok(ident) => { url, ident, tag: ident.version, published_at: 1000, size: 1 }
	Err(_) => crash "bad url"
}

entry : Str, Str, Str -> XCache.Entry
entry = |name, version, bundle| {
	name,
	source: Release({ version, url: "https://github.com/acme/qux/releases/download/${version}/${bundle}.tar.zst" }),
	hashes: ["H1"],
	nightly: "nightly-2026-10-14-38a3029",
	target: "x64musl",
	sha256: "S",
	libs: [],
	bundle,
	last_run: "2026-10-15T12:00:00Z",
}

expect {
	list = [cand("https://github.com/acme/qux/releases/download/2.0.0/${h1}.tar.zst"), cand("https://github.com/acme/qux/releases/download/1.0.0/${h2}.tar.zst")]
	same = |name, e| XCache.same_app({ name, entry: e, list })
	rows = [
		(same("acme/qux/qux", entry("acme/qux", "2.0.0", h1)), Bool.True),
		(same("acme/qux/qux", entry("acme/qux", "1.0.0", h2)), Bool.True),
		(same("acme/qux/qux", entry("acme/qux", "2.0.0", h3)), Bool.False),
		(same("acme/qux/qux", entry("acme/qux", "1.0.0", h1)), Bool.False),
		(same("acme/qux/qux", entry("acme/qux", "3.0.0", h1)), Bool.False),
		(same("acme/qux/qux", entry("acme/qux/qux", "2.0.0", h3)), Bool.True),
		(same("acme/qux/qux", entry("acme/qux/engine", "2.0.0", h1)), Bool.False),
		(same("acme/qux/qux", entry("other/qux", "2.0.0", h1)), Bool.False),
		(same("acme/qux/engine", entry("acme/qux", "2.0.0", h1)), Bool.False),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}
