import records.About

AboutHomepageTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md, rule H3; Registry R-AP84; Design Q730 (1)): the member `homepage` of an item of `GET /v1/repos`.
# Red now: `About.encode_item` does not write `homepage`, and `About.item_of` does not read it.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

cli = { name: "roc-lang/basic-cli", description: Ok("A platform"), tags: ["cli"], license: Ok("UPL-1.0"), ratings: [], homepage: Ok("https://roc-lang.github.io/basic-cli/") }

cli_text = js("{'name':'roc-lang/basic-cli','description':'A platform','tags':['cli'],'license':'UPL-1.0','ratings':[],'homepage':'https://roc-lang.github.io/basic-cli/'}")

bare = { name: "acme/bare", description: Err(None), tags: [], license: Err(None), ratings: [], homepage: Err(None) }

bad = |r| match r {
	Err(BadJson(_)) => Bool.True
	_ => Bool.False
}

# H3: the writer writes `homepage` after `ratings` when present.
expect About.encode_item(cli) == cli_text

# H3: no homepage: no member, so the bytes of slice 321 do not change (and the ETag of the page).
expect About.encode_item(bare) == js("{'name':'acme/bare','description':null,'tags':[],'license':null,'ratings':[]}")

# H3: the reader reads the member.
expect About.decode_page(js("{'repos':[${cli_text}],'more':false}")) == Ok({ repos: [cli], more: Bool.False })

# H3: a missing member is no homepage (a registry of before slice 322).
expect About.decode_page(js("{'repos':[{'name':'acme/bare','description':null,'tags':[],'license':null,'ratings':[]}],'more':false}")) == Ok({ repos: [bare], more: Bool.False })

# H3, R-AP51: `null` or a wrong type is `BadJson` (the writer never writes them).
expect bad(About.decode_page(js("{'repos':[{'name':'a/b','description':null,'tags':[],'license':null,'ratings':[],'homepage':null}],'more':false}")))
expect bad(About.decode_page(js("{'repos':[{'name':'a/b','description':null,'tags':[],'license':null,'ratings':[],'homepage':5}],'more':false}")))

# H3: the round trip.
expect About.decode_page(About.encode_page({ repos: [cli, bare], more: Bool.True })) == Ok({ repos: [cli, bare], more: Bool.True })
