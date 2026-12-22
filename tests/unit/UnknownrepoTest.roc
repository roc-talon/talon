import lib.Index

UnknownrepoTest :: [].{}

# Slice 318 (docs/slices/318-unknown-repo-app.md): `Index.send_candidates`, the files that `tln tool install` and `tln x` send to a registry that does not know the repository.
# PROPOSAL: the rules UR1 to UR4 are for the review of the human. Red now: `Index.send_candidates` is `crash "todo"`.
# A test names its rules in the comment above it.

h1 = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h2 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h3 = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h4 = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

h5 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

h6 = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"

# A release of the page. `time` is the text of `published_at`.
release = |tag, time, names| {
	asset = |name| "{\"id\":7,\"name\":\"${name}\",\"size\":100,\"browser_download_url\":\"https://github.com/o/joy/releases/download/${tag}/${name}\"}"
	"{\"id\":1,\"tag_name\":\"${tag}\",\"draft\":false,\"prerelease\":false,\"published_at\":\"${time}\",\"assets\":[${Str.join_with(names.map(asset), ",")}]}"
}

page = |releases| "[${Str.join_with(releases, ",")}]"

# What a test compares: the URL file of each candidate, in order, and the warnings.
sent : Str, List(Str) -> Try({ files : List(Str), warnings : List(Str) }, [BadPage(U64)])
sent = |name, pages| match Index.send_candidates({ owner: "o", repo: "joy", pages, known: [], name }) {
	Ok(found) => Ok({ files: found.list.map(|c| "${c.tag}/${c.url.split_on("/").last() ?? ""}"), warnings: found.warnings })
	Err(e) => Err(e)
}

# UR1: a release that is a pair (a bare platform and a bare app) gives 2 candidates, in the order of the assets, for `owner/repo` and for the derived name. No warning.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "${h2}.tar.zst"])])]
	want = Ok({ files: ["0.35.0/${h1}.tar.zst", "0.35.0/${h2}.tar.zst"], warnings: [] })
	[sent("o/joy", pages), sent("o/joy/joy", pages)] == [want, want]
}

# UR1: the same file list, the other order of the assets: the order of the candidates follows the order of the assets (the platform is not found by its name).
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h2}.tar.zst", "${h1}.tar.zst"])])]
	sent("o/joy", pages) == Ok({ files: ["0.35.0/${h2}.tar.zst", "0.35.0/${h1}.tar.zst"], warnings: [] })
}

# UR1, UR2: one bare file (an app alone, or a package alone) is a candidate for `owner/repo` and for the derived name. Before the slice the derived name kept no bare file.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst"])])]
	want = Ok({ files: ["0.35.0/${h1}.tar.zst"], warnings: [] })
	[sent("o/joy", pages), sent("o/joy/joy", pages)] == [want, want]
}

# UR1: the number of writes. Each release is sent (as today for a release with 1 file): the page has a pair, an app alone and a pair. 5 candidates, in the order of the page.
expect {
	pages = [
		page([
			release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "${h2}.tar.zst"]),
			release("0.34.0", "2026-07-01T12:00:00Z", ["${h3}.tar.zst"]),
			release("0.33.0", "2026-06-01T12:00:00Z", ["${h4}.tar.zst", "${h5}.tar.zst"]),
		]),
	]
	sent("o/joy", pages).map_ok(|f| f.files.len()) == Ok(5)
}

# UR3 (Design Q727 (3), R-DI4): 3 bare files give no candidate and the warning. The neighbours (1 and 2 files) keep their candidates. The same for both names.
expect {
	pages = [
		page([
			release("0.37.0", "2026-09-01T12:00:00Z", ["${h1}.tar.zst"]),
			release("0.36.0", "2026-08-01T12:00:00Z", ["${h2}.tar.zst", "${h3}.tar.zst", "${h4}.tar.zst"]),
			release("0.35.0", "2026-07-01T12:00:00Z", ["${h5}.tar.zst", "${h6}.tar.zst"]),
		]),
	]
	want = Ok({ files: ["0.37.0/${h1}.tar.zst", "0.35.0/${h5}.tar.zst", "0.35.0/${h6}.tar.zst"], warnings: ["o/joy 0.36.0: the release has 3 package assets with no prefix (${h2}, ${h3}, ${h4}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."] })
	[sent("o/joy", pages), sent("o/joy/joy", pages)] == [want, want]
}

# UR1, R-DI4, N16: a real file `joy-<hash>` beside 2 bare files: the real prefix is the app, so the 2 bare files are 2 files of one prefix and are no candidate (the warning of R-DI4, as `candidates` gives it). Only `joy-<hash>` is sent, for both names.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "${h2}.tar.zst", "joy-${h3}.tar.zst"])])]
	[sent("o/joy", pages).map_ok(|f| f.files), sent("o/joy/joy", pages).map_ok(|f| f.files)] == [Ok(["0.35.0/joy-${h3}.tar.zst"]), Ok(["0.35.0/joy-${h3}.tar.zst"])]
}

# UR1: a bare file and a real file `joy-<hash>` (2 files, 2 prefixes): `owner/repo` sends both, as today. The derived name sends only the real one (the name filter).
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "joy-${h2}.tar.zst"])])]
	[sent("o/joy", pages).map_ok(|f| f.files), sent("o/joy/joy", pages).map_ok(|f| f.files)]
		== [Ok(["0.35.0/${h1}.tar.zst", "0.35.0/joy-${h2}.tar.zst"]), Ok(["0.35.0/joy-${h2}.tar.zst"])]
}

# UR4: another name of 3 parts: no bare file is sent (the pair is not the app `o/joy/engine`), and the warning of R-DI4 stays as `tool_candidates` gives it.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "${h2}.tar.zst"])])]
	sent("o/joy/engine", pages)
		== Ok({ files: [], warnings: ["o/joy 0.35.0: the release has 2 package assets with no prefix (${h1}, ${h2}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."] })
}

# UR4: a real prefix of another name: `o/joy/engine` keeps its file, with a pair beside it, and `owner/repo` sends it too.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["engine-${h3}.tar.zst", "${h1}.tar.zst", "${h2}.tar.zst"])])]
	[sent("o/joy/engine", pages).map_ok(|f| f.files), sent("o/joy", pages).map_ok(|f| f.files)]
		== [Ok(["0.35.0/engine-${h3}.tar.zst"]), Ok(["0.35.0/engine-${h3}.tar.zst", "0.35.0/${h1}.tar.zst", "0.35.0/${h2}.tar.zst"])]
}

# R-DI3, R-DI5: a draft, a prerelease, a tag with no version and a pair with a bad hash are not sent. A bad page is `BadPage(n)`.
expect {
	draft = "{\"tag_name\":\"0.36.0\",\"draft\":true,\"prerelease\":false,\"published_at\":\"2026-08-01T12:00:00Z\",\"assets\":[{\"name\":\"${h1}.tar.zst\",\"size\":1,\"browser_download_url\":\"https://github.com/o/joy/releases/download/0.36.0/${h1}.tar.zst\"},{\"name\":\"${h2}.tar.zst\",\"size\":1,\"browser_download_url\":\"https://github.com/o/joy/releases/download/0.36.0/${h2}.tar.zst\"}]}"
	pages = [page([draft, release("latest", "2026-08-01T12:00:00Z", ["${h3}.tar.zst", "${h4}.tar.zst"]), release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "bad.tar.zst"])])]
	[sent("o/joy", pages), sent("o/joy", ["{}"])] == [Ok({ files: ["0.35.0/${h1}.tar.zst"], warnings: [] }), Err(BadPage(1))]
}

# Guard (R-DI4, Q-318-3): `candidates` (the read of `tln add`) is NOT changed: a pair gives no candidate and the warning.
expect {
	pages = [page([release("0.35.0", "2026-08-01T12:00:00Z", ["${h1}.tar.zst", "${h2}.tar.zst"])])]
	match Index.candidates({ owner: "o", repo: "joy", pages, known: [] }) {
		Ok(found) => found.list.is_empty() and found.warnings == ["o/joy 0.35.0: the release has 2 package assets with no prefix (${h1}, ${h2}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."]
		Err(_) => Bool.False
	}
}
