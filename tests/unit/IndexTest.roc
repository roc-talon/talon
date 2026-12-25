import lib.Ident
import lib.Index

IndexTest :: [].{}

# Real hashes (base58 of 32 bytes).
h1 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

h2 = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"

h3 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h4 = "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"

h5 = "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS"

h6 = "7CLzCK6qUz7zmj6nvBxMEFu11HPwQTnCovKiyWzDSLTW"

h7 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

h8 = "HDQnwrX2Bcm8Jsf8RMC9ZdbVGwPiqD2nCLP7Zf1osfgU"

# Not hashes: a letter that is not in the base58 alphabet (0), and a text of 31 characters (fewer than 32: slice 279a, U3).
# Slice 279a: `too_short` had 38 characters. That text is the roc text of a hash with leading zero bytes (a number below 2^256 with no leading `1`), so under the rule of 279a it IS a hash.
# Slice 279b (U7): `bad_alphabet` was `0LY5...` (a `0` first). By the prefix grammar that is the prefix `0` and a hash, so a package asset: the `l` is now inside, and the
# trailing base58 run after it (20 characters) is short.
bad_alphabet = "9LY5pVf1tPH1sGnyVhEC45zlR7SZc3MApWRN8QvUat17"

too_short = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3M"

## One release of the GitHub answer, with fields that Talon does not read. `assets` are (name, size) pairs.
release : { repo : Str, tag : Str, draft : Bool, pre : Bool, published : Str, assets : List((Str, U64)) } -> Str
release = |r| {
	asset = |(name, size)| "{\"id\":7,\"name\":\"${name}\",\"size\":${size.to_str()},\"download_count\":3,\"browser_download_url\":\"https://github.com/acme/${r.repo}/releases/download/${r.tag}/${name}\"}"
	published = if (r.published == "null") "null" else "\"${r.published}\""
	"{\"id\":1,\"tag_name\":\"${r.tag}\",\"name\":\"x\",\"draft\":${if (r.draft) "true" else "false"},\"prerelease\":${if (r.pre) "true" else "false"},\"published_at\":${published},\"body\":\"notes with \\\"quotes\\\"\",\"author\":{\"login\":\"a\",\"id\":2},\"assets\":[${Str.join_with(r.assets.map(asset), ",")}]}"
}

page : List(Str) -> Str
page = |releases| "[${Str.join_with(releases, ",")}]"

view : Try({ list : List(Index.Candidate), warnings : List(Str) }, [BadPage(U64)]) -> Try({ list : List((Str, Str, Str, Str, U64, U64, Str)), warnings : List(Str) }, [BadPage(U64)])
view = |r| match r {
	Ok(found) => Ok({ list: found.list.map(|c| (c.tag, c.ident.version, c.ident.series, c.ident.group.form, c.published_at, c.size, c.url)), warnings: found.warnings })
	Err(e) => Err(e)
}

# R-DI3 R-DI4 R-DI5 R-DI10 R-DI14 R-DA6: the candidates of a release list (2 pages). A draft and a prerelease are skipped (R-DI3). The package asset is the one asset
# `<hash>.tar.zst` with a base58 hash of 32 bytes: `docs.tar.gz`, `<hash>.tar.zst.intoto.jsonl`, a name with a bad hash and a bare hash with no `.tar.zst`
# (`1.5.0`: it is not a second asset, so the release is a candidate with no warning) do not count. None: no candidate.
# Two: no candidate and a warning (R-DI4). The version and the group come from the asset URL with the roc rule: a tag with no `X.Y.Z`, with 2 runs
# or `0.0.0` is not a candidate. The text of the tag around the run is part of the group: `v1.7.0` is not in the group of `2.1.0`.
# Slice 281a (R-DI5, R-ID2, R-ID4, Design Q662): a semver pre-release after the run is part of the version, not of the group: `0.26.0-rc1` (no GitHub flag) has the
# version `0.26.0-rc1` and the group `{v}` (it was the group `{v}-rc1` with the version `0.26.0`). The release time is `published_at` (R-DI10), the size is the size of the asset (R-DA6). The order of the pages stays.
expect {
	page1 = page([
		release({ repo: "json", tag: "2.1.0", draft: Bool.False, pre: Bool.False, published: "2026-10-10T10:00:00Z", assets: [("docs.tar.gz", 500), ("${h1}.tar.zst", 1000), ("${h1}.tar.zst.intoto.jsonl", 300)] }),
		release({ repo: "json", tag: "2.2.0-rc1", draft: Bool.False, pre: Bool.True, published: "2026-10-12T10:00:00Z", assets: [("${h2}.tar.zst", 1100)] }),
		release({ repo: "json", tag: "2.2.0", draft: Bool.True, pre: Bool.False, published: "null", assets: [("${h2}.tar.zst", 1100)] }),
		release({ repo: "json", tag: "2.0.5", draft: Bool.False, pre: Bool.False, published: "2026-09-01T09:30:00Z", assets: [("${h3}.tar.zst", 2000)] }),
		release({ repo: "json", tag: "1.9.0", draft: Bool.False, pre: Bool.False, published: "2026-08-01T08:00:00Z", assets: [("${h4}.tar.zst", 10), ("${h5}.tar.zst", 20)] }),
		release({ repo: "json", tag: "1.8.0", draft: Bool.False, pre: Bool.False, published: "2026-07-20T08:00:00Z", assets: [("docs.tar.gz", 5)] }),
		release({ repo: "json", tag: "1.8.1", draft: Bool.False, pre: Bool.False, published: "2026-07-21T08:00:00Z", assets: [("${bad_alphabet}.tar.zst", 5), ("${too_short}.tar.zst", 5)] }),
	])
	page2 = page([
		release({ repo: "json", tag: "v1.7.0", draft: Bool.False, pre: Bool.False, published: "2026-07-01T07:00:00Z", assets: [("${h6}.tar.zst", 3000)] }),
		release({ repo: "json", tag: "1.5.0", draft: Bool.False, pre: Bool.False, published: "2026-06-25T07:00:00Z", assets: [("${h2}", 7), ("${h3}.tar.zst", 8)] }),
		release({ repo: "json", tag: "nightly", draft: Bool.False, pre: Bool.False, published: "2026-06-20T07:00:00Z", assets: [("${h7}.tar.zst", 1)] }),
		release({ repo: "json", tag: "1.0.0-to-2.0.0", draft: Bool.False, pre: Bool.False, published: "2026-06-10T07:00:00Z", assets: [("${h7}.tar.zst", 1)] }),
		release({ repo: "json", tag: "0.0.0", draft: Bool.False, pre: Bool.False, published: "2026-06-05T07:00:00Z", assets: [("${h7}.tar.zst", 1)] }),
		release({ repo: "json", tag: "0.26.0-rc1", draft: Bool.False, pre: Bool.False, published: "2026-06-01T06:00:00Z", assets: [("${h8}.tar.zst", 4000)] }),
	])
	form = "github.com/acme/json/releases/download"
	want = Ok({
		list: [
			("2.1.0", "2.1.0", "2", "${form}/{v}/", 1791626400, 1000, "https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"),
			("2.0.5", "2.0.5", "2", "${form}/{v}/", 1788255000, 2000, "https://github.com/acme/json/releases/download/2.0.5/${h3}.tar.zst"),
			("v1.7.0", "1.7.0", "1", "${form}/v{v}/", 1782889200, 3000, "https://github.com/acme/json/releases/download/v1.7.0/${h6}.tar.zst"),
			("1.5.0", "1.5.0", "1", "${form}/{v}/", 1782370800, 8, "https://github.com/acme/json/releases/download/1.5.0/${h3}.tar.zst"),
			("0.26.0-rc1", "0.26.0-rc1", "0.26", "${form}/{v}/", 1780293600, 4000, "https://github.com/acme/json/releases/download/0.26.0-rc1/${h8}.tar.zst"),
		],
		# Slice 279b (R-DI4, Q658 part 2, text P4): 2 bare assets. The text names the prefix case `with no prefix` (it was `the release has 2 package assets (<h>, <h>). It is not a candidate.`).
		# Slice 330 (R-DI4, Design Q734 (3), text H1): the warning has a second line, the hint, in the same text.
		warnings: ["acme/json 1.9.0: the release has 2 package assets with no prefix (${h4}, ${h5}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."],
	})
	got = view(Index.candidates({ owner: "acme", repo: "json", pages: [page1, page2], known: [] }))
	dbg got
	got == want
}

# R-DI15 R-DI14: a tag that is released again with a new asset hash. When the release has the label (group and version) of a URL that Talon knows with another hash, it
# is not a candidate, and a warning names the release and both hashes. The same hash, another version, another group (`v2.0.0` against `2.0.0`, another repo),
# and a URL that is not a package release URL do not count. A URL that is not known is a candidate.
expect {
	releases = page([
		release({ repo: "lib", tag: "2.0.0", draft: Bool.False, pre: Bool.False, published: "2026-10-03T10:00:00Z", assets: [("${h3}.tar.zst", 30)] }),
		release({ repo: "lib", tag: "1.1.0", draft: Bool.False, pre: Bool.False, published: "2026-10-02T10:00:00Z", assets: [("${h2}.tar.zst", 20)] }),
		release({ repo: "lib", tag: "1.0.0", draft: Bool.False, pre: Bool.False, published: "2026-10-01T10:00:00Z", assets: [("${h1}.tar.zst", 10)] }),
	])
	base = "https://github.com/acme/lib/releases/download"
	known = [
		"${base}/1.0.0/${h4}.tar.zst",
		"${base}/1.1.0/${h2}.tar.zst",
		"${base}/3.0.0/${h5}.tar.zst",
		"${base}/v2.0.0/${h6}.tar.zst",
		"https://github.com/other/lib/releases/download/2.0.0/${h7}.tar.zst",
		"../util/main.roc",
	]
	tags_of = |r| match view(r) {
		Ok(found) => Ok((found.list.map(|(tag, _, _, _, _, _, _)| tag), found.warnings))
		Err(e) => Err(e)
	}
	with_known = tags_of(Index.candidates({ owner: "acme", repo: "lib", pages: [releases], known }))
	want_known = Ok((["2.0.0", "1.1.0"], ["acme/lib 1.0.0: the release has the hash ${h1}, but Talon knows ${base}/1.0.0/${h4}.tar.zst with the hash ${h4}. It is not a candidate."]))
	without = tags_of(Index.candidates({ owner: "acme", repo: "lib", pages: [releases], known: [] }))
	want_without = Ok((["2.0.0", "1.1.0", "1.0.0"], []))
	dbg with_known
	dbg without
	with_known == want_known and without == want_without
}

# A page that is not a JSON array of objects, a release with no `tag_name`, and a release that is a candidate and has no `published_at` that
# parses are an error with the 1-based number of the page. A skipped release (a draft, a prerelease) is not read for the time.
# G2: a JSON number that is not an integer (a fraction, an exponent) in a field that Talon does not read is no error.
expect {
	with_float = "[{\"tag_name\":\"1.0.0\",\"draft\":false,\"prerelease\":false,\"published_at\":\"2026-10-01T10:00:00Z\",\"score\":0.5,\"stats\":{\"rate\":1.5e2,\"big\":12345678901234567890},\"assets\":[{\"name\":\"${h1}.tar.zst\",\"size\":10,\"ratio\":-2.25E-1}]}]"
	ok_release = release({ repo: "json", tag: "1.0.0", draft: Bool.False, pre: Bool.False, published: "2026-10-01T10:00:00Z", assets: [("${h1}.tar.zst", 10)] })
	bad_time = release({ repo: "json", tag: "1.1.0", draft: Bool.False, pre: Bool.False, published: "yesterday", assets: [("${h2}.tar.zst", 10)] })
	pre_bad_time = release({ repo: "json", tag: "1.2.0", draft: Bool.False, pre: Bool.True, published: "yesterday", assets: [("${h3}.tar.zst", 10)] })
	rows = [
		("not JSON", ["not json"], Err(BadPage(1))),
		("an object", ["{}"], Err(BadPage(1))),
		("an array of numbers", ["[1]"], Err(BadPage(1))),
		("the second page", [page([ok_release]), "{}"], Err(BadPage(2))),
		("no tag", ["[{\"draft\":false}]"], Err(BadPage(1))),
		("a time that does not parse", [page([bad_time])], Err(BadPage(1))),
		("a prerelease is not read", [page([pre_bad_time])], Ok(0)),
		("an empty list", ["[]"], Ok(0)),
		("no pages", [], Ok(0)),
		("one release", [page([ok_release])], Ok(1)),
		("a float in a field that is not read (G2)", [with_float], Ok(1)),
	]
	count = |r| match r {
		Ok(found) => Ok(found.list.len())
		Err(e) => Err(e)
	}
	bad = rows.keep_if(|(_, pages, want)| count(Index.candidates({ owner: "acme", repo: "json", pages, known: [] })) != want).map(|(label, pages, want)| (label, want, count(Index.candidates({ owner: "acme", repo: "json", pages, known: [] }))))
	dbg bad
	bad == []
}

candidate : { url : Str, tag : Str, published : U64 } -> Index.Candidate
candidate = |c| match Ident.of_url(c.url) {
	Ok(ident) => { url: c.url, ident, tag: c.tag, published_at: c.published, size: 1 }
	Err(_) => crash "bad test URL"
}

# R-DI6: the candidates of a group are those with an equal group key. For a new entry (`tln add`) the URL form of the newest candidate by
# `published_at` wins (the first one in the list wins a tie), and all its series are candidates. A note names the other URL forms (in byte order), when the repository has any.
expect {
	base = "https://github.com/acme/json/releases/download"
	a = candidate({ url: "${base}/2.1.0/${h1}.tar.zst", tag: "2.1.0", published: 100 })
	b = candidate({ url: "${base}/2.0.5/${h2}.tar.zst", tag: "2.0.5", published: 50 })
	c = candidate({ url: "${base}/v1.7.0/${h3}.tar.zst", tag: "v1.7.0", published: 10 })
	d = candidate({ url: "${base}/3.0.0/${h4}.tar.zst", tag: "3.0.0", published: 200 })
	e = candidate({ url: "${base}/1.0.0/${h5}.tar.zst", tag: "1.0.0", published: 5 })
	f = candidate({ url: "${base}/json-4.0.0/${h6}.tar.zst", tag: "json-4.0.0", published: 1 })
	c_new = candidate({ url: "${base}/v1.7.0/${h3}.tar.zst", tag: "v1.7.0", published: 300 })
	a_tie = candidate({ url: "${base}/2.1.0/${h1}.tar.zst", tag: "2.1.0", published: 300 })
	f1 = "github.com/acme/json/releases/download/{v}/"
	f2 = "github.com/acme/json/releases/download/v{v}/"
	f3 = "github.com/acme/json/releases/download/json-{v}/"
	tags = |list| list.map(|x| x.tag)
	groups = [
		("series 2", { list: [a, b, c, d, e], group: { form: f1, series: "2" } }, ["2.1.0", "2.0.5"]),
		("series 3", { list: [a, b, c, d, e], group: { form: f1, series: "3" } }, ["3.0.0"]),
		("v form", { list: [a, b, c, d, e], group: { form: f2, series: "1" } }, ["v1.7.0"]),
		("no group", { list: [a, b, c, d, e], group: { form: f1, series: "9" } }, []),
	]
	bad_groups = groups.keep_if(|(_, facts, want)| tags(Index.in_group(facts)) != want).map(|(label, facts, want)| (label, want, tags(Index.in_group(facts))))
	dbg bad_groups

	shown = |r| match r {
		Ok(entry) => Ok((entry.form, tags(entry.list), entry.note))
		Err(NoCandidate) => Err(NoCandidate)
	}
	entries = [
		(
			"the newest is in the plain form: all series of it, a note for the v form",
			{ name: "acme/json", list: [a, b, c, d, e], range: "*" },
			Ok((f1, ["2.1.0", "2.0.5", "3.0.0", "1.0.0"], Ok("acme/json also has releases in other URL forms: ${f2}"))),
		),
		(
			"the newest is in the v form",
			{ name: "acme/json", list: [a, c_new, d, e], range: "*" },
			Ok((f2, ["v1.7.0"], Ok("acme/json also has releases in other URL forms: ${f1}"))),
		),
		("one form, no note", { name: "acme/json", list: [a, b, d], range: "*" }, Ok((f1, ["2.1.0", "2.0.5", "3.0.0"], Err(None)))),
		(
			"3 forms: the other 2 in byte order (`j` is before `{`)",
			{ name: "acme/json", list: [f, c_new, a], range: "*" },
			Ok((f2, ["v1.7.0"], Ok("acme/json also has releases in other URL forms: ${f3}, ${f1}"))),
		),
		(
			"a tie of `published_at`: the first one wins",
			{ name: "acme/json", list: [c_new, a_tie], range: "*" },
			Ok((f2, ["v1.7.0"], Ok("acme/json also has releases in other URL forms: ${f1}"))),
		),
		(
			"a tie of `published_at`, the other order",
			{ name: "acme/json", list: [a_tie, c_new], range: "*" },
			Ok((f1, ["2.1.0"], Ok("acme/json also has releases in other URL forms: ${f2}"))),
		),
		("no candidate", { name: "acme/json", list: [], range: "*" }, Err(NoCandidate)),
	]
	bad_entries = entries.keep_if(|(_, facts, want)| shown(Index.new_entry(facts)) != want).map(|(label, facts, want)| (label, want, shown(Index.new_entry(facts))))
	dbg bad_entries
	bad_groups == [] and bad_entries == []
}

# R-DI9: the order in which the solver asks. `Highest` is the newest version first, `Lowest` the oldest. The versions are numbers, not texts
# (`1.10.0` is above `1.9.0`), and the release time does not count. Two candidates of one version keep their order in the list.
expect {
	base = "https://github.com/acme/json/releases/download"
	c1 = candidate({ url: "${base}/1.2.0/${h1}.tar.zst", tag: "1.2.0", published: 500 })
	c2 = candidate({ url: "${base}/1.10.0/${h2}.tar.zst", tag: "1.10.0", published: 300 })
	c3 = candidate({ url: "${base}/1.9.0/${h3}.tar.zst", tag: "1.9.0", published: 900 })
	c4 = candidate({ url: "${base}/1.9.1/${h4}.tar.zst", tag: "1.9.1", published: 100 })
	# The same version in 2 URL forms (2 candidates of one version): they keep the order of the list, for both strategies.
	c5 = candidate({ url: "${base}/v1.9.0/${h5}.tar.zst", tag: "v1.9.0", published: 50 })
	tags = |list| list.map(|x| x.tag)
	highest = tags(Index.order([c1, c2, c3, c4], Highest))
	lowest = tags(Index.order([c1, c2, c3, c4], Lowest))
	empty = tags(Index.order([], Highest))
	same_a = tags(Index.order([c1, c3, c5, c4], Highest))
	same_b = tags(Index.order([c1, c5, c3, c4], Highest))
	same_c = tags(Index.order([c1, c3, c5, c4], Lowest))
	same_d = tags(Index.order([c1, c5, c3, c4], Lowest))
	dbg highest
	dbg lowest
	dbg [same_a, same_b, same_c, same_d]
	same_ok = same_a == ["1.9.1", "1.9.0", "v1.9.0", "1.2.0"] and same_b == ["1.9.1", "v1.9.0", "1.9.0", "1.2.0"] and same_c == ["1.2.0", "1.9.0", "v1.9.0", "1.9.1"] and same_d == ["1.2.0", "v1.9.0", "1.9.0", "1.9.1"]
	highest == ["1.10.0", "1.9.1", "1.9.0", "1.2.0"] and lowest == ["1.2.0", "1.9.0", "1.9.1", "1.10.0"] and empty == [] and same_ok
}

# R-DI11: only the host `github.com` has an index in `direct` mode. Any other host is fixed at its header value. The line that update, upgrade and
# outdated print is in the design.
expect {
	rows = [
		("github", "https://github.com/acme/lib/releases/download/1.0.0/${h1}.tar.zst", Indexed),
		("another host", "https://example.com/pkg/1.0.0/${h1}.tar.zst", Fixed("example.com")),
		("a loopback host with a port", "http://127.0.0.1:8080/pkg/1.0.0/${h1}.tar.zst", Fixed("127.0.0.1:8080")),
		("www.github.com is another host", "https://www.github.com/acme/lib/releases/download/1.0.0/${h1}.tar.zst", Fixed("www.github.com")),
		("github.com as a prefix", "https://github.com.example.org/acme/lib/releases/download/1.0.0/${h1}.tar.zst", Fixed("github.com.example.org")),
	]
	bad = rows.keep_if(|(_, url, want)| Index.host_kind(url) != want).map(|(label, url, want)| (label, want, Index.host_kind(url)))
	dbg bad
	bad == [] and Index.fixed_line("example.com") == "fixed: example.com has no index without a registry"
}

# Slice 263 (R-DI7, R-AD25, R-AD32, R-AD33, Design Q643): the candidate whose header gives the kind of a new name of `tln add` is the newest (highest `published_at`,
# the first wins a tie) that the range of the new entry admits. A newer release outside the range is not read: `add json@2.0.0` reads 2.0.0, not 2.1.0.
expect {
	base = "https://github.com/acme/json/releases/download"
	a = candidate({ url: "${base}/2.0.0/${h1}.tar.zst", tag: "2.0.0", published: 100 })
	b = candidate({ url: "${base}/2.1.0/${h2}.tar.zst", tag: "2.1.0", published: 200 })
	c = candidate({ url: "${base}/2.0.5/${h3}.tar.zst", tag: "2.0.5", published: 150 })
	d = candidate({ url: "${base}/2.0.9/${h4}.tar.zst", tag: "2.0.9", published: 400 })
	e = candidate({ url: "${base}/2.0.7/${h5}.tar.zst", tag: "2.0.7", published: 400 })
	rows = [
		("R-AD25: an exact range keeps the exact release, not the newer 2.1.0", [a, b, c], "=2.0.0", Ok(a.url)),
		("a caret range: the newest", [a, b, c], "^2", Ok(b.url)),
		("a tilde range: the newest that it admits", [a, b, c], "~2.0", Ok(c.url)),
		("newest by published_at, not by version", [a, b, d], "^2", Ok(d.url)),
		("a tie on published_at: the first one", [d, e, a], "^2", Ok(d.url)),
		("the same tie in the other order", [e, d, a], "^2", Ok(e.url)),
		("the range admits no candidate", [a, b, c], "=3.0.0", Err(None)),
		("no candidate", [], "^2", Err(None)),
	]
	got = |list, range| Index.newest_admitted({ list, range }).map_ok(|x| x.url)
	bad = rows.keep_if(|(_, list, range, want)| got(list, range) != want).map(|(label, list, range, want)| (label, want, got(list, range)))
	dbg bad
	bad == []
}

# L0-A4. R-DI4 R-DI5 R-PUB2 Q658 (1) (3) (slice 279a): the package asset of a release is `<hash>.tar.zst` where `<hash>` is a roc hash text (Ident hash rule, A2).
# The real asset of rocsat 0.0.2 (`3vAU...`, 43 characters, BLAKE3 `00bf...`) and a 41-character text (2 zero bytes) are package assets, so each release is a candidate.
# A padded text (`13vAU...`, a leading `1` that roc does not write) and `docs.tar.zst` (short) are not package assets: their releases have no candidate and no warning.
# A release with the roc text and the padded text of one hash has ONE package asset (the roc text), so it is a candidate with no warning.
# Red before 279a: `is_package_name` wants 32 bytes from the standard base58 decode, so `3vAU` (31 bytes) is dropped and `13vAU` (32 bytes) is taken.
expect {
	sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"
	z2 = "3dk5fugzo5aQRvV6sDeU3p6TGz5pLpyRUNN1BEo2L"
	releases = page([
		release({ repo: "sat", tag: "0.0.5", draft: Bool.False, pre: Bool.False, published: "2026-10-05T10:00:00Z", assets: [("docs.tar.zst", 50)] }),
		release({ repo: "sat", tag: "0.0.4", draft: Bool.False, pre: Bool.False, published: "2026-10-04T10:00:00Z", assets: [("1${sat}.tar.zst", 40)] }),
		release({ repo: "sat", tag: "0.0.3", draft: Bool.False, pre: Bool.False, published: "2026-10-03T10:00:00Z", assets: [("${z2}.tar.zst", 30)] }),
		release({ repo: "sat", tag: "0.0.2", draft: Bool.False, pre: Bool.False, published: "2026-10-02T10:00:00Z", assets: [("${sat}.tar.zst", 20)] }),
		release({ repo: "sat", tag: "0.0.1", draft: Bool.False, pre: Bool.False, published: "2026-10-01T10:00:00Z", assets: [("1${sat}.tar.zst", 11), ("${sat}.tar.zst", 10)] }),
	])
	form = "github.com/acme/sat/releases/download/{v}/"
	base = "https://github.com/acme/sat/releases/download"
	want = Ok({
		list: [
			("0.0.3", "0.0.3", "0.0", form, 1791021600, 30, "${base}/0.0.3/${z2}.tar.zst"),
			("0.0.2", "0.0.2", "0.0", form, 1790935200, 20, "${base}/0.0.2/${sat}.tar.zst"),
			("0.0.1", "0.0.1", "0.0", form, 1790848800, 10, "${base}/0.0.1/${sat}.tar.zst"),
		],
		warnings: [],
	})
	got = view(Index.candidates({ owner: "acme", repo: "sat", pages: [releases], known: [] }))
	dbg got
	got == want
}

# ---- Slice 281a (docs/slices/281-package-prereleases.md, Design Q662): never choose a package pre-release automatically ----

# Slice 281a. R-DI3 R-DI5 R-ID2 R-ID4 Q662 (B1, B2, M5, M7): the tag text after `X.Y.Z`. A semver pre-release with no GitHub flag (`0.27.0-rc1`, `v0.26.0-beta.2`) is a candidate:
# its version has the pre-release, its group is the group of `<prefix>X.Y.Z`. A flagged `-rc2` stays skipped (R-DI3: the flag wins over the tag text). Any other text after the run
# (`+meta`, `_x`, `-rc1+b`, `-` alone, `-01` (a number with a leading zero), `.4`) is no candidate, and gives no warning (the classifier of the Worker `Ingest.tag_kind`, TT-274-1, Q281-11).
# Red before 281a: the rc is version `0.27.0` in the group `{v}-rc1`, and the 5 texts `+meta` to `-01` are candidates, each in its own group.
expect {
	r = |tag, pre, published, hash| release({ repo: "json", tag, draft: Bool.False, pre, published, assets: [("${hash}.tar.zst", 10)] })
	releases = page([
		r("0.27.0-rc2", Bool.True, "2026-11-02T00:00:00Z", h1),
		r("0.27.0-rc1", Bool.False, "2026-11-01T00:00:00Z", h2),
		r("0.26.0+meta", Bool.False, "2026-10-01T00:00:00Z", h3),
		r("0.26.0_x", Bool.False, "2026-10-01T00:00:00Z", h4),
		r("0.26.0-rc1+b", Bool.False, "2026-10-01T00:00:00Z", h5),
		r("0.26.0-", Bool.False, "2026-10-01T00:00:00Z", h6),
		r("0.26.0-01", Bool.False, "2026-10-01T00:00:00Z", h7),
		r("0.26.0.4", Bool.False, "2026-10-01T00:00:00Z", h7),
		r("v0.26.0-beta.2", Bool.False, "2026-09-15T00:00:00Z", h8),
		r("0.26.0", Bool.False, "2026-09-01T00:00:00Z", h1),
	])
	form = "github.com/acme/json/releases/download"
	base = "https://github.com/acme/json/releases/download"
	want = Ok({
		list: [
			("0.27.0-rc1", "0.27.0-rc1", "0.27", "${form}/{v}/", 1793491200, 10, "${base}/0.27.0-rc1/${h2}.tar.zst"),
			("v0.26.0-beta.2", "0.26.0-beta.2", "0.26", "${form}/v{v}/", 1789430400, 10, "${base}/v0.26.0-beta.2/${h8}.tar.zst"),
			("0.26.0", "0.26.0", "0.26", "${form}/{v}/", 1788220800, 10, "${base}/0.26.0/${h1}.tar.zst"),
		],
		warnings: [],
	})
	got = view(Index.candidates({ owner: "acme", repo: "json", pages: [releases], known: [] }))
	dbg got
	got == want
}

# Slice 281a. R-DI9 Q662 (B4, M4): the order is the semver precedence (`Semver.order_relative_to`): a pre-release is below its final (`0.26.0-rc1` < `0.26.0`), the identifiers
# compare by the semver rules (`beta.2` < `rc.2` < `rc.10` < `rc1`: a number below a text, numbers as numbers, a shorter list of equal identifiers first). Both strategies.
# Red before 281a: the version of each rc is `0.26.0` (Ident), and the numeric split ties `0.26.0-rc1` with `0.26.0` and puts `0.26.0-beta.2` above it.
expect {
	base = "https://github.com/acme/json/releases/download"
	c = |tag, hash| candidate({ url: "${base}/${tag}/${hash}.tar.zst", tag, published: 1 })
	list = [c("0.26.0-rc1", h1), c("0.26.1", h2), c("0.26.0-beta.2", h3), c("0.25.9", h4), c("0.26.0", h5), c("0.26.0-rc.10", h6), c("0.26.0-rc.2", h7)]
	tags = |l| l.map(|x| x.tag)
	highest = tags(Index.order(list, Highest))
	lowest = tags(Index.order(list, Lowest))
	want = ["0.26.1", "0.26.0", "0.26.0-rc1", "0.26.0-rc.10", "0.26.0-rc.2", "0.26.0-beta.2", "0.25.9"]
	dbg (highest, lowest)
	highest == want and lowest == want.rev()
}

# Slice 281a. R-DI6 R-DI7 R-C1 R-AD25 Q662 Q281-6 (B5, T5, M2): `tln add acme/json` with no selector (range `*`). The final `0.26.0` (October) and a newer `0.27.0-rc1` (November, no flag)
# are one URL form `{v}`, so the form is `{v}`, the list has both, and there is no note. The range `*` admits no pre-release (roc-semver `VersionReq.matches`), so the release
# whose header is read is `0.26.0`, not the newer rc. `^0.27` and `=0.27.0-rc1` admit nothing in 281a (the opt-in is slice 281b).
# Red before 281a: the rc has the form `{v}-rc1` and the version `0.27.0`: the form is `{v}-rc1`, a note names `{v}`, and `*` admits the rc.
expect {
	base = "https://github.com/acme/json/releases/download"
	final = candidate({ url: "${base}/0.26.0/${h1}.tar.zst", tag: "0.26.0", published: 1790812800 })
	rc = candidate({ url: "${base}/0.27.0-rc1/${h2}.tar.zst", tag: "0.27.0-rc1", published: 1793491200 })
	entry = match Index.new_entry({ name: "acme/json", list: [final, rc], range: "*" }) {
		Ok(e) => Ok((e.form, e.list.map(|x| x.tag), e.note))
		Err(NoCandidate) => Err(NoCandidate)
	}
	admitted = |range| Index.newest_admitted({ list: [final, rc], range }).map_ok(|x| x.tag)
	dbg (entry, admitted("*"), admitted("^0.27"), admitted("=0.27.0-rc1"))
	entry == Ok(("github.com/acme/json/releases/download/{v}/", ["0.26.0", "0.27.0-rc1"], Err(None)))
		and admitted("*") == Ok("0.26.0")
		and admitted("^0.27") == Err(None)
		and admitted("=0.27.0-rc1") == Err(None)
}

# Slice 281a. R-DI6 R-C1 Q662 Q281-6 (a) (B5): the URL form of a new entry is the form of the newest candidate that the range admits. A newer pre-release in another prefix form
# (`v0.27.0-rc1`, form `v{v}`) does not give the form, because `*` admits no pre-release: the form is `{v}` of the final `0.26.0`. A named range that only the `v{v}` form admits gives that form.
# Red before 281a: the form is `v{v}` (the newest of all), which has no release that `*` admits, so `tln add` fails.
expect {
	base = "https://github.com/acme/json/releases/download"
	final = candidate({ url: "${base}/0.26.0/${h1}.tar.zst", tag: "0.26.0", published: 1790812800 })
	old_v = candidate({ url: "${base}/v0.25.0/${h3}.tar.zst", tag: "v0.25.0", published: 1788220800 })
	rc_v = candidate({ url: "${base}/v0.27.0-rc1/${h2}.tar.zst", tag: "v0.27.0-rc1", published: 1793491200 })
	shown = |range| Index.new_entry({ name: "acme/json", list: [final, old_v, rc_v], range }).map_ok(|e| (e.form, e.list.map(|x| x.tag)))
	f1 = "github.com/acme/json/releases/download/{v}/"
	f2 = "github.com/acme/json/releases/download/v{v}/"
	dbg (shown("*"), shown("=0.25.0"), shown("^5"))
	shown("*") == Ok((f1, ["0.26.0"]))
		and shown("=0.25.0") == Ok((f2, ["v0.25.0", "v0.27.0-rc1"]))
		and shown("^5") == Err(NoCandidate)
}

# ---- Slice 279b (docs/slices/279-hash-text-prefixes.md, Design Q658 part 2, Q664): prefixed bundle names in direct mode ----

# The real hashes of roc-signals 0.8.0 (research/index-missing/fixtures/rel-signals-0.8.0.json).
sig_bare = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

sig_engine = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

sig_signals = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

# Slice 279b. L0-B4. R-DI4 R-DI5 R-ID2 Q658 part 2 Q664 Q279-9 (B5, M7): a release has at most one package asset for each prefix and one bare asset, and each is a candidate in its
# own group (the form ends with the prefix). 0.8.0 (the assets of the real release, with the other files): 3 candidates. 0.7.0: 2 `engine-` assets: no `engine-` candidate and the
# warning P4 that names the prefix; the bare and the `signals-` asset stay candidates. 0.6.0: 2 bare assets: no bare candidate (P4 `with no prefix`), `engine-` stays.
# 0.5.0 and 0.4.0 (Q279-9 (A)): an asset name with a byte that a URL must percent-encode (a space, a non-ASCII letter) is not a package asset, with one warning each (text P7, a
# proposal of this slice, TW24); the bare asset of 0.4.0 stays. The candidates are compared as a set (the order inside one release is not a rule).
# Red before 279b: no prefixed asset is a package asset (279a: `engine-<H>` is no hash text), so 0.8.0 has 1 candidate, 0.7.0 and 0.6.0 have no P4 warning.
expect {
	at = |file| ("${file}.tar.zst", 10)
	releases = page([
		release({ repo: "roc-signals", tag: "0.8.0", draft: Bool.False, pre: Bool.False, published: "2026-11-30T22:32:16Z", assets: [at("engine-${sig_engine}"), ("environment.mjs", 5), at(sig_bare), at("signals-${sig_signals}"), ("signals.roc", 5)] }),
		release({ repo: "roc-signals", tag: "0.7.0", draft: Bool.False, pre: Bool.False, published: "2026-10-07T10:00:00Z", assets: [at("engine-${h1}"), at(h3), at("engine-${h2}"), at("signals-${h4}")] }),
		release({ repo: "roc-signals", tag: "0.6.0", draft: Bool.False, pre: Bool.False, published: "2026-10-06T10:00:00Z", assets: [at(h5), at("engine-${h7}"), at(h6)] }),
		release({ repo: "roc-signals", tag: "0.5.0", draft: Bool.False, pre: Bool.False, published: "2026-10-05T10:00:00Z", assets: [at("engine x-${h8}")] }),
		release({ repo: "roc-signals", tag: "0.4.0", draft: Bool.False, pre: Bool.False, published: "2026-10-04T10:00:00Z", assets: [at("motör-${h8}"), at(h1)] }),
	])
	base = "https://github.com/acme/roc-signals/releases/download"
	form = "github.com/acme/roc-signals/releases/download/{v}/"
	got = view(Index.candidates({ owner: "acme", repo: "roc-signals", pages: [releases], known: [] }))
	c = |tag, prefix, hash, published| (tag, tag, "0.${tag.split_on(".").get(1) ?? "x"}", "${form}${prefix}", published, 10, "${base}/${tag}/${prefix}${hash}.tar.zst")
	want_list = [
		c("0.4.0", "", h1, 1791108000),
		c("0.6.0", "engine-", h7, 1791280800),
		c("0.7.0", "", h3, 1791367200),
		c("0.7.0", "signals-", h4, 1791367200),
		c("0.8.0", "", sig_bare, 1796077936),
		c("0.8.0", "engine-", sig_engine, 1796077936),
		c("0.8.0", "signals-", sig_signals, 1796077936),
	]
	want_warnings = [
		"acme/roc-signals 0.7.0: the release has 2 package assets with the prefix engine- (${h1}, ${h2}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst.",
		"acme/roc-signals 0.6.0: the release has 2 package assets with no prefix (${h5}, ${h6}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst.",
		"acme/roc-signals 0.5.0: the asset engine x-${h8}.tar.zst has a character that a URL must percent-encode. It is not a package asset.",
		"acme/roc-signals 0.4.0: the asset motör-${h8}.tar.zst has a character that a URL must percent-encode. It is not a package asset.",
	]
	same_list = match got {
		Ok(found) => found.list.len() == want_list.len() and want_list.all(|w| found.list.contains(w))
		Err(_) => Bool.False
	}
	dbg got
	same_list and got.map_ok(|found| found.warnings) == Ok(want_warnings)
}

# Slice 279b. L0-B5. R-DI15 R-DI4 R-ID2 Q658 part 2 (B5): a re-release is checked inside the group of the prefix. Talon knows `engine-<h3>` of 1.0.0: the `engine-<h2>` asset of 1.0.0
# is no candidate (a warning names both hashes, the text of R-DI15), and the bare asset `<h1>` of 1.0.0 is a candidate (another group). Talon knows the bare `<h4>` of 1.0.0: the
# bare asset is no candidate, the `engine-` asset is.
# Red before 279b: the `engine-` asset is never a candidate, and the known `engine-` URL is foreign.
expect {
	releases = page([release({ repo: "lib", tag: "1.0.0", draft: Bool.False, pre: Bool.False, published: "2026-10-01T10:00:00Z", assets: [("${h1}.tar.zst", 10), ("engine-${h2}.tar.zst", 20)] })])
	base = "https://github.com/acme/lib/releases/download/1.0.0"
	urls_of = |known| match view(Index.candidates({ owner: "acme", repo: "lib", pages: [releases], known })) {
		Ok(found) => Ok((found.list.map(|(_, _, _, _, _, _, url)| url), found.warnings))
		Err(e) => Err(e)
	}
	engine_known = urls_of(["${base}/engine-${h3}.tar.zst"])
	bare_known = urls_of(["${base}/${h4}.tar.zst"])
	dbg (engine_known, bare_known)
	engine_known == Ok((["${base}/${h1}.tar.zst"], ["acme/lib 1.0.0: the release has the hash ${h2}, but Talon knows ${base}/engine-${h3}.tar.zst with the hash ${h3}. It is not a candidate."]))
		and bare_known == Ok((["${base}/engine-${h2}.tar.zst"], ["acme/lib 1.0.0: the release has the hash ${h1}, but Talon knows ${base}/${h4}.tar.zst with the hash ${h4}. It is not a candidate."]))
}

# Slice 279b. R-DI6 R-ID3 Q664 Q279-4 (A) (B6): `tln add owner/repo` when the newest release has several packages with one `published_at`: the bare package gives the URL form, also
# when a prefixed asset is first in the asset list (the old rule "the first one wins a tie" would take `engine-`). The prefixed packages are other URL forms (the note of R-DI6).
# The case "only prefixed packages: exit 2" is the L2 case `add/pf2-only-prefixed`. Green before 279b (the prefixed assets are not candidates): a guard against "the first asset wins".
expect {
	releases = page([
		release({ repo: "roc-signals", tag: "0.8.0", draft: Bool.False, pre: Bool.False, published: "2026-11-30T22:32:16Z", assets: [("engine-${sig_engine}.tar.zst", 10), ("${sig_bare}.tar.zst", 10), ("signals-${sig_signals}.tar.zst", 10)] }),
	])
	got = match Index.candidates({ owner: "acme", repo: "roc-signals", pages: [releases], known: [] }) {
		Ok(found) => match Index.new_entry({ name: "acme/roc-signals", list: found.list, range: "*" }) {
			Ok(entry) => Ok((entry.form, entry.list.map(|x| x.url)))
			Err(NoCandidate) => Err(NoCandidate)
		}
		Err(_) => Err(NoCandidate)
	}
	dbg got
	got == Ok(("github.com/acme/roc-signals/releases/download/{v}/", ["https://github.com/acme/roc-signals/releases/download/0.8.0/${sig_bare}.tar.zst"]))
}

# Slice 281a. R-DI6 Q662 Q281-14 (decided by the user, 2026-12-02): the note of a new entry (`also has releases in other URL forms`) does not name a URL form that has only pre-releases.
# The form `v{v}` with only `v0.27.0-rc1` is not named; the form `json-{v}` with a final and a pre-release is named. Red before the change: the note names `v{v}` too.
expect {
	base = "https://github.com/acme/json/releases/download"
	final = candidate({ url: "${base}/0.26.0/${h1}.tar.zst", tag: "0.26.0", published: 100 })
	rc_only = candidate({ url: "${base}/v0.27.0-rc1/${h2}.tar.zst", tag: "v0.27.0-rc1", published: 200 })
	other_final = candidate({ url: "${base}/json-0.25.0/${h3}.tar.zst", tag: "json-0.25.0", published: 50 })
	other_rc = candidate({ url: "${base}/json-0.26.0-rc1/${h4}.tar.zst", tag: "json-0.26.0-rc1", published: 60 })
	note_of = |list| Index.new_entry({ name: "acme/json", list, range: "*" }).map_ok(|entry| entry.note)
	only_rc = note_of([final, rc_only])
	mixed = note_of([final, rc_only, other_final, other_rc])
	dbg (only_rc, mixed)
	only_rc == Ok(Err(None)) and mixed == Ok(Ok("acme/json also has releases in other URL forms: github.com/acme/json/releases/download/json-{v}/"))
}

# Slice 279b gap (mutation M5). R-DI4 R-DI5 Q664 (7) Q279-9 (text P7): `%` counts as a byte that a URL must percent-encode (the name is not encoded). A name with `%` is no package asset: P7, no candidate.
expect {
	releases = page([release({ repo: "lib", tag: "1.0.0", draft: Bool.False, pre: Bool.False, published: "2026-10-01T10:00:00Z", assets: [("a%2Fb-${h8}.tar.zst", 10)] })])
	got = view(Index.candidates({ owner: "acme", repo: "lib", pages: [releases], known: [] }))
	dbg got
	got.map_ok(|found| (found.list.len(), found.warnings)) == Ok((0, ["acme/lib 1.0.0: the asset a%2Fb-${h8}.tar.zst has a character that a URL must percent-encode. It is not a package asset."]))
}

# Slice 345 (docs/slices/345-release-lines.md, Design Q746): a release line is the releases of a repository with one tag form (the URL form up to its last `/`). The repository of these tests, `acme/threads`, has 2 lines
# (the shape of Karakatiza666/threaded-cli): `threads-{v}` with the bare main package, and `ws-{v}` with the prefixed package `ws-`, which is released last.
threads : Str, Str, Str, U64 -> Index.Candidate
threads = |tag, file, hash, published| candidate({ url: "https://github.com/acme/threads/releases/download/${tag}/${file}${hash}.tar.zst", tag, published })

# One row of the 3 functions on one list: the URL of `newest_admitted`; the tags of `new_entry`; the text of `only_prefixed` (`-` for none).
choice : List(Index.Candidate), Str -> (Str, List(Str), Str)
choice = |list, range| (
	match Index.newest_admitted({ list, range }) {
		Ok(c) => c.url
		Err(None) => "-"
	},
	match Index.new_entry({ name: "acme/threads", list, range }) {
		Ok(entry) => entry.list.map(|c| c.tag)
		Err(NoCandidate) => []
	},
	match Index.only_prefixed({ name: "acme/threads", list, range }) {
		Ok(text) => text
		Err(None) => "-"
	},
)

# R-DI6 R-ID3 (slice 345, Q746), RED: the newest release of each line, then the newest bare one of those. A prefixed package that is newer in another line does not hide the bare package: no stop, and the URL form of the bare package.
expect {
	main1 = threads("threads-0.1.0", "", h1, 100)
	ws1 = threads("ws-0.1.0", "ws-", h2, 200)
	main2 = threads("threads-0.2.0", "", h3, 150)
	engine2 = threads("threads-0.2.0", "engine-", h4, 150)
	main_old = threads("threads-0.0.9", "", h5, 50)
	main_rc = threads("threads-0.2.0-rc1", "", h6, 180)
	plain = threads("0.3.0", "", h7, 120)
	moved2 = threads("threads-0.2.0", "threads-", h8, 160)
	rows = [
		("the prefixed line is newer", [ws1, main1], "*", (main1.url, ["threads-0.1.0"], "-")),
		("the other order of the list", [main1, ws1], "*", (main1.url, ["threads-0.1.0"], "-")),
		("a version that both lines have", [ws1, main1], "=0.1.0", (main1.url, ["threads-0.1.0"], "-")),
		("a range that both lines have: the newest of the main line", [ws1, main2, main1, main_old], "^0.1", (main1.url, ["threads-0.2.0", "threads-0.1.0", "threads-0.0.9"], "-")),
		("the main release has a bare and a prefixed package: the bare one", [ws1, engine2, main2, main1], "*", (main2.url, ["threads-0.2.0", "threads-0.1.0"], "-")),
		("a pre-release is not admitted, so it is not the newest of its line", [ws1, main_rc, main1], "*", (main1.url, ["threads-0.2.0-rc1", "threads-0.1.0"], "-")),
		("2 lines with a bare package and a newer prefixed line: the newest of the 2 bare ones", [ws1, plain, main1], "*", (plain.url, ["0.3.0"], "-")),
		("one line moved to a prefixed package, another line has a bare one", [moved2, plain, main1], "*", (plain.url, ["0.3.0"], "-")),
		("the selector comes first: the version is before the move, so its line has a bare package", [ws1, moved2, main1], "=0.1.0", (main1.url, ["threads-0.1.0"], "-")),
	]
	bad = rows.keep_if(|(_, list, range, want)| choice(list, range) != want).map(|(label, list, range, want)| (label, want, choice(list, range)))
	dbg bad
	bad == []
}

# R-DI6 R-ID3 R-ID2 (slice 345, Q746), GREEN before the slice: what the rule must not change. One line that moved from a bare file to a prefixed file (roc-graph-layout) stops: "the newest bare package" would add the old one.
# The letter case of the owner and of the repository does not make 2 lines (`Ident.same_form`, slice 317).
expect {
	main1 = threads("threads-0.1.0", "", h1, 100)
	moved2 = threads("threads-0.2.0", "threads-", h2, 160)
	ws1 = threads("ws-0.1.0", "ws-", h3, 200)
	ws2 = threads("ws-0.2.0", "ws-", h4, 250)
	main_rc = threads("threads-0.2.0-rc1", "", h5, 180)
	ws_old = threads("ws-0.1.0", "ws-", h3, 40)
	upper = candidate({ url: "https://github.com/Acme/Threads/releases/download/threads-0.1.0/${h1}.tar.zst", tag: "threads-0.1.0", published: 100 })
	ws_tie = threads("ws-0.1.0", "ws-", h3, 160)
	# R-DI6 (Design Q746, finding F3 and mutant M11 of the slice file): the newest release of a line has its own place in the list, not the place of an older release of that line. So `plain_tie` is before `main2_tie`, and the first one wins the tie.
	plain_tie = threads("0.3.0", "", h6, 160)
	main2_tie = threads("threads-0.2.0", "", h7, 160)
	stop = |tag, name| "acme/threads ${tag} has only prefixed packages: acme/threads/${name}. Name one of them."
	rows = [
		("one line that moved from bare to prefixed", [moved2, main1], "*", (moved2.url, ["threads-0.2.0"], stop("threads-0.2.0", "threads"))),
		("the same line in 2 letter cases", [moved2, upper], "*", (moved2.url, ["threads-0.2.0"], stop("threads-0.2.0", "threads"))),
		("2 lines, each with a prefixed package as the newest", [ws1, moved2, main1], "*", (ws1.url, ["ws-0.1.0"], stop("ws-0.1.0", "ws"))),
		("a version that only the prefixed line has", [ws2, ws1, main1], "=0.2.0", (ws2.url, ["ws-0.2.0", "ws-0.1.0"], stop("ws-0.2.0", "ws"))),
		("the bare line has only a pre-release", [ws1, main_rc], "*", (ws1.url, ["ws-0.1.0"], stop("ws-0.1.0", "ws"))),
		("a tie of 2 prefixed lines: the first one of the list", [moved2, ws_tie], "*", (moved2.url, ["threads-0.2.0"], stop("threads-0.2.0", "threads"))),
		("the same tie, the other order", [ws_tie, moved2], "*", (ws_tie.url, ["ws-0.1.0"], stop("ws-0.1.0", "ws"))),
		("a tie of 2 bare lines, and an older release of the second line is first in the list", [main1, plain_tie, main2_tie], "*", (plain_tie.url, ["0.3.0"], "-")),
		("the bare line is the newest", [main1, ws_old], "*", (main1.url, ["threads-0.1.0"], "-")),
		("no candidate is admitted", [ws1, main1], "=9.9.9", ("-", [], "-")),
	]
	bad = rows.keep_if(|(_, list, range, want)| choice(list, range) != want).map(|(label, list, range, want)| (label, want, choice(list, range)))
	dbg bad
	bad == []
}
