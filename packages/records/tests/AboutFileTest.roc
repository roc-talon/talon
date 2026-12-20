import records.About

AboutFileTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md, rules F1 to F4; Registry R-AP2, slice 320 P12, Design Q728 (8)): the member `about` of `GET /v1/artifacts/{hash}`.
# The Worker writes it (`Reads.artifact_body_file`), the website reads it (`About.decode_file`, S-82).
# Red now: `About.encode_file` and `About.decode_file` are `crash "todo"`.

js : Str -> Str
js = |text| text.replace_each("'", "\"")

none : About.File
none = { description: Err(None), tags: [], license: Err(None), docs: Err(None), example: Err(None), module_docs: Err(None) }

full : About.File
full = { description: Ok("A SQL toolkit"), tags: ["sql", "query-builder"], license: Ok("UPL-1.0"), docs: Ok("https://a.org/x"), example: Ok("Run:\n\n```roc\nx = \"a\"\n```"), module_docs: Ok("https://a.org/{version}/{module}/") }

full_text = js("{'description':'A SQL toolkit','docs':'https://a.org/x','example':'Run:\\n\\n```roc\\nx = \\'a\\'\\n```','license':'UPL-1.0','module_docs':'https://a.org/{version}/{module}/','tags':['sql','query-builder']}")

# The R-AP2 body of an artifact, with the member `about` last (`about` is the text of the object, or "" for none).
body : Str -> Str
body = |about| {
	head = js("{'artifact':{'deps':[],'exposed':['Zeta'],'hash':'H','kind':'package','platform_hash':null,'roc_pin':null,'size':10,'target_names':[]},'releases':[],'repos':[]")
	if (about == "") "${head}}" else "${head},\"about\":${about}}"
}

# F1: all members, in alphabetical order. No white space.
expect About.encode_file(full) == full_text

# F1: `description`, `docs` and `license` are `null` when absent, `tags` is `[]`. F2: `example` and `module_docs` are left out when absent: the object of slice 320.
expect About.encode_file(none) == js("{'description':null,'docs':null,'license':null,'tags':[]}")
expect About.encode_file({ ..none, license: Ok("MIT") }) == js("{'description':null,'docs':null,'license':'MIT','tags':[]}")
expect About.encode_file({ ..none, example: Ok("```roc\nx\n```") }) == js("{'description':null,'docs':null,'example':'```roc\\nx\\n```','license':null,'tags':[]}")
expect About.encode_file({ ..none, module_docs: Ok("https://a.org/{module}") }) == js("{'description':null,'docs':null,'license':null,'module_docs':'https://a.org/{module}','tags':[]}")

# F3: the member `about` of a whole body. A round trip.
expect About.decode_file(body(full_text)) == Ok(full)
expect About.decode_file(body(About.encode_file(none))) == Ok(none)

# F3: no member `about`: `Err(None)` (no row, or a Worker of before slice 320).
expect About.decode_file(body("")) == Err(None)

# F4: a body of slice 320 (no `example`, no `module_docs`) is read with both absent. `null` for them is absent too. An unknown member is ignored.
expect About.decode_file(body(js("{'description':'d','docs':null,'license':null,'tags':['a']}"))) == Ok({ ..none, description: Ok("d"), tags: ["a"] })
expect About.decode_file(body(js("{'description':null,'docs':null,'example':null,'license':null,'module_docs':null,'tags':[]}"))) == Ok(none)
expect About.decode_file(body(js("{'description':null,'docs':null,'license':null,'tags':[],'icon':'x.svg'}"))) == Ok(none)

bad = |r| match r {
	Err(BadJson(_)) => Bool.True
	_ => Bool.False
}

# F3: not JSON, or a wrong form of `about` (a member of the wrong type, `tags` that is `null`, a missing `tags`): `BadJson`.
expect bad(About.decode_file("not json"))
expect bad(About.decode_file(body("5")))
expect bad(About.decode_file(body(js("{'description':null,'docs':null,'license':null,'tags':null}"))))
expect bad(About.decode_file(body(js("{'description':null,'docs':null,'license':null}"))))
expect bad(About.decode_file(body(js("{'description':5,'docs':null,'license':null,'tags':[]}"))))
expect bad(About.decode_file(body(js("{'description':null,'docs':null,'example':['x'],'license':null,'tags':[]}"))))
