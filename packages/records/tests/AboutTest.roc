import records.About

AboutTest :: [].{}

# W0 tests of packages/records/About.roc (slice 312a, docs/slices/312-github-about.md G8, G9; Registry R-AP84, R-AP51). The page of `GET /v1/repos`.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

lib = { name: "acme/lib", description: Ok("A SQL toolkit"), tags: ["sql", "database"], license: Ok("MIT") }

lib_text = js("{'name':'acme/lib','description':'A SQL toolkit','tags':['sql','database'],'license':'MIT'}")

bare = { name: "acme/bare", description: Err(None), tags: [], license: Err(None) }

bare_text = js("{'name':'acme/bare','description':null,'tags':[],'license':null}")

bad = |r| match r {
	Err(BadJson(_)) => Bool.True
	_ => Bool.False
}

# G8, R-AP84: `{"repos":[..],"more":<bool>}`. No white space. The members of an item: `name`, `description`, `tags`, `license`.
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
	odd = { name: "acme/odd", description: Ok("say \"hi\" \\ 🚀"), tags: ["a-b"], license: Ok("Apache-2.0") }
	text = About.encode_page({ repos: [odd], more: Bool.False })
	text.contains("\\\"hi\\\"") and About.decode_page(text) == Ok({ repos: [odd], more: Bool.False })
}

# G9: a decode gives the page, with `null` as none.
expect About.decode_page(js("{'repos':[${lib_text},${bare_text}],'more':true}")) == Ok({ repos: [lib, bare], more: Bool.True })
expect About.decode_page(js("{'repos':[],'more':false}")) == Ok({ repos: [], more: Bool.False })

# G9, R-AP44: an unknown member is ignored, in the page and in an item.
expect About.decode_page(js("{'repos':[{'name':'acme/lib','description':'A SQL toolkit','tags':['sql','database'],'license':'MIT','icon':'x.png','stars':5}],'more':false,'future':[1]}")) == Ok({ repos: [lib], more: Bool.False })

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
