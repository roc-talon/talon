import records.Toolchain

YankPageTest :: [].{}

# W0 tests of the yank set on the pages of GET /v1/toolchains (slice 268, Design Q670: yank Y2; Registry R-AP5, R-AP51, R-AP44; CLI slice 269d B11).
# The member `yanked` is a list of tags, never null, on each page. A page with no member (an older Worker) is read as "unknown", so the client keeps its kept set.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

row_text = "{\"tag\":\"0.1.0\",\"target\":\"linux_x86_64\",\"asset_name\":\"roc-linux_x86_64-0.1.0.tar.gz\",\"sha256\":\"ab\",\"size\":5,\"published_at\":7,\"log_index\":2}"

row = |_| { tag: "0.1.0", target: "linux_x86_64", asset_name: "roc-linux_x86_64-0.1.0.tar.gz", sha256: "ab", size: 5, published_at: 7, log_index: 2 }

# Q670: `yanked` comes after `more`; `[]` when no compiler is yanked (never null, never left out).
expect Toolchain.encode_yank_page({ toolchains: [], more: Bool.False, yanked: [] }) == js("{'toolchains':[],'more':false,'yanked':[]}")

# Q670: the tags in the order given (the Worker sorts them), with the rows of R-AP80 before them.
expect Toolchain.encode_yank_page({ toolchains: [row({})], more: Bool.True, yanked: ["0.1.0", "nightly-2025-12-01-1111111"] }) == "{\"toolchains\":[${row_text}],\"more\":true,\"yanked\":[\"0.1.0\",\"nightly-2025-12-01-1111111\"]}"

# Q670, R-AP51: a decode gives the set.
expect Toolchain.decode_yank_page("{\"toolchains\":[${row_text}],\"more\":false,\"yanked\":[\"0.1.0\"]}") == Ok({ toolchains: [row({})], more: Bool.False, yanked: Ok(["0.1.0"]) })

expect Toolchain.decode_yank_page(js("{'toolchains':[],'more':false,'yanked':[]}")) == Ok({ toolchains: [], more: Bool.False, yanked: Ok([]) })

# Q670 (ID-REVIEW Y2: "the absent member (older Worker) is unknown"): no member is `Err(Missing)`, not an empty set.
expect Toolchain.decode_yank_page(js("{'toolchains':[],'more':false}")) == Ok({ toolchains: [], more: Bool.False, yanked: Err(Missing) })

# R-AP44: an unknown member is ignored.
expect Toolchain.decode_yank_page(js("{'toolchains':[],'more':false,'yanked':['a'],'future':1}")) == Ok({ toolchains: [], more: Bool.False, yanked: Ok(["a"]) })

# R-AP51, Q670 ("never null"): `null`, a text in place of the list, or an item that is not a text is BadJson.
expect {
	bad = |r| match r {
		Err(BadJson(_)) => Bool.True
		_ => Bool.False
	}
	[js("{'toolchains':[],'more':false,'yanked':null}"), js("{'toolchains':[],'more':false,'yanked':'0.1.0'}"), js("{'toolchains':[],'more':false,'yanked':[1]}"), js("{'more':false,'yanked':[]}")]
		.map(Toolchain.decode_yank_page)
		.all(bad)
}

# A round trip gives the same bytes.
expect {
	text = Toolchain.encode_yank_page({ toolchains: [row({})], more: Bool.False, yanked: ["0.1.0"] })
	Toolchain.decode_yank_page(text).map_ok(|p| Toolchain.encode_yank_page({ toolchains: p.toolchains, more: p.more, yanked: p.yanked ?? [] })) == Ok(text)
}
