import records.About

AboutTest :: [].{}

# W0 tests of packages/records/About.roc (slice 312a, docs/slices/312-github-about.md G8, G9; Registry R-AP84, R-AP51). The page of `GET /v1/repos`.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

lib = { name: "acme/lib", description: Ok("A SQL toolkit"), tags: ["sql", "database"], license: Ok("MIT"), ratings: [{ provider: "github", count: 12 }], homepage: Err(None) }

lib_text = js("{'name':'acme/lib','description':'A SQL toolkit','tags':['sql','database'],'license':'MIT','ratings':[{'provider':'github','count':12}]}")

bare = { name: "acme/bare", description: Err(None), tags: [], license: Err(None), ratings: [], homepage: Err(None) }

bare_text = js("{'name':'acme/bare','description':null,'tags':[],'license':null,'ratings':[]}")

bad = |r| match r {
	Err(BadJson(_)) => Bool.True
	_ => Bool.False
}

# G8, R-AP84: `{"repos":[..],"more":<bool>}`. No white space. The members of an item: `name`, `description`, `tags`, `license`, `ratings` (slice 321, A5).
expect About.encode_page({ repos: [], more: Bool.False }) == js("{'repos':[],'more':false}")
expect About.encode_page({ repos: [lib], more: Bool.True }) == js("{'repos':[${lib_text}],'more':true}")

# G8, R-AP51: `description` and `license` are required members: `null` for none, never left out. `tags` is `[]` for none.
expect About.encode_item(bare) == bare_text
expect About.encode_item(lib) == lib_text
expect About.encode_page({ repos: [lib, bare], more: Bool.False }) == js("{'repos':[${lib_text},${bare_text}],'more':false}")

# G8: the items are in the order given.
expect About.encode_page({ repos: [bare, lib], more: Bool.False }) == js("{'repos':[${bare_text},${lib_text}],'more':false}")

# The text has a quote, a back slash and an emoji: the bytes are valid JSON, and a decode gives the same value.
expect {
	odd = { name: "acme/odd", description: Ok("say \"hi\" \\ 🚀"), tags: ["a-b"], license: Ok("Apache-2.0"), ratings: [], homepage: Err(None) }
	text = About.encode_page({ repos: [odd], more: Bool.False })
	text.contains("\\\"hi\\\"") and About.decode_page(text) == Ok({ repos: [odd], more: Bool.False })
}

# G9: a decode gives the page, with `null` as none.
expect About.decode_page(js("{'repos':[${lib_text},${bare_text}],'more':true}")) == Ok({ repos: [lib, bare], more: Bool.True })
expect About.decode_page(js("{'repos':[],'more':false}")) == Ok({ repos: [], more: Bool.False })

# G9, R-AP44: an unknown member is ignored, in the page and in an item.
expect About.decode_page(js("{'repos':[{'name':'acme/lib','description':'A SQL toolkit','tags':['sql','database'],'license':'MIT','ratings':[{'provider':'github','count':12,'url':'x'}],'icon':'x.png','stars':5}],'more':false,'future':[1]}")) == Ok({ repos: [lib], more: Bool.False })

# G9, R-AP51: a required member that is missing is `BadJson`, in the page and in an item. `description` and `license` are required too (they can be `null`).
expect {
	texts = [
		js("{'more':false}"),
		js("{'repos':[]}"),
		js("{'repos':[{'description':null,'tags':[],'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','tags':[],'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'tags':[]}],'more':false}"),
	]
	texts.map(About.decode_page).all(bad)
}

# G9, R-AP51: `null` in a member that is not allowed to be `null`, and a member of the wrong type, are `BadJson`.
expect {
	texts = [
		js("{'repos':null,'more':false}"),
		js("{'repos':[],'more':null}"),
		js("{'repos':[],'more':'no'}"),
		js("{'repos':[{'name':null,'description':null,'tags':[],'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'tags':null,'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':5,'tags':[],'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'tags':'sql','license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'tags':[1],'license':null}],'more':false}"),
		js("{'repos':[{'name':'a/b','description':null,'tags':[],'license':['MIT']}],'more':false}"),
		js("{'repos':{},'more':false}"),
	]
	texts.map(About.decode_page).all(bad)
}

# G9: text that is not JSON, and JSON that is not an object, are `BadJson`.
expect ["", "nope", "[]", "null", "{'repos':["].map(About.decode_page).all(bad)

# G9: a round trip gives the same bytes.
expect {
	text = About.encode_page({ repos: [lib, bare], more: Bool.True })
	About.decode_page(text).map_ok(About.encode_page) == Ok(text)
}

# ---- slice 321 (docs/slices/321-ratings.md A5, A6): `ratings` ----

rated = |ratings| { ..bare, ratings }

rated_text = |json| js("{'repos':[{'name':'acme/bare','description':null,'tags':[],'license':null,'ratings':${json}}],'more':false}")

# A5: one object for each provider, in the order given (the route sorts). The members: `provider`, `count`. 0 is a count.
expect About.encode_item(rated([{ provider: "github", count: 0 }])) == js("{'name':'acme/bare','description':null,'tags':[],'license':null,'ratings':[{'provider':'github','count':0}]}")
expect About.encode_page({ repos: [rated([{ provider: "github", count: 12 }, { provider: "gitlab", count: 7 }])], more: Bool.False }) == rated_text("[{'provider':'github','count':12},{'provider':'gitlab','count':7}]")

# A6: the reader keeps all providers, also one that it does not know, in the order of the answer.
expect About.decode_page(rated_text("[{'provider':'github','count':12},{'provider':'other','count':4294967295}]")) == Ok({ repos: [rated([{ provider: "github", count: 12 }, { provider: "other", count: 4294967295 }])], more: Bool.False })

# A6: no member `ratings` (a registry of before slice 321, or an old answer in a cache): no rating, and the item is read. The other required members stay required (R-AP51, the tests above).
expect About.decode_page(js("{'repos':[{'name':'acme/bare','description':null,'tags':[],'license':null}],'more':false}")) == Ok({ repos: [bare], more: Bool.False })

# A6, R-AP51: a wrong `ratings` is `BadJson`: `null`, not a list, no `provider`, no `count`, a count that is a text, negative, or not a whole number.
expect {
	texts = ["null", "{'github':12}", "[12]", "[{'count':12}]", "[{'provider':'github'}]", "[{'provider':'github','count':'12'}]", "[{'provider':'github','count':-1}]", "[{'provider':'github','count':1.5}]"]
	texts.map(|json| About.decode_page(rated_text(json))).all(bad)
}
