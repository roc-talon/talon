import Nullable

## The answer of `GET /v1/repos` (Registry R-AP84, R-MD1, R-MD7, R-RE28; slice 312a, G8, G9, docs/slices/312-github-about.md). Pure. The website uses the same reader (G9).
## The tests are `packages/records/tests/AboutTest.roc`.
## The writer writes the bytes of the answer: no white space, the members of an item in this order: `name`, `description`, `tags`, `license`, `ratings`; the members of the page: `repos`, `more`.
## `description` and `license` are required members that can be `null` (R-AP51): the writer writes `null` for none and never leaves them out. `tags` is a list, `[]` for none, never `null`.
## The reader follows R-AP51: all members are required, `null` is allowed only for `description` and `license`, a member with the wrong type is `BadJson`, an unknown member is ignored.
## `ratings` (slice 321, A5, A6, docs/slices/321-ratings.md): the writer always writes it (`[]` for none). It is the one member that the reader takes as `[]` when it is missing: a registry of before slice 321 does not send it.
## `homepage` (slice 322, H3): the writer writes it after `ratings`, and only when present, so the bytes of an item with no homepage do not change. The reader takes a missing member as `Err(None)`; `null` or a wrong type is `BadJson`.
About :: [].{

	## One repository (R-AP84). `name` is the lower-case `owner/repo`. `description` is one line of up to 200 code points (G3). `tags` are the tags of G4. `license` is an SPDX id (G5).
	## `homepage` (slice 322, H3, Design Q730 (1)): the GitHub homepage, as `ModuleDocs.homepage` cleans it. The website uses it only for the derived module links (S-87), never as a link of its own (Q730 (2)).
	Item : { name : Str, description : Try(Str, [None]), tags : List(Str), license : Try(Str, [None]), ratings : List(About.Rating), homepage : Try(Str, [None]) }

	## The count of likes that one provider has for the repository (slice 321, A5). `provider` is a lower-case name (`github`). A reader keeps a provider that it does not know.
	Rating : { provider : Str, count : U64 }

	## R-AP84: `{"repos":[..],"more":<bool>}`.
	Page : { repos : List(About.Item), more : Bool }

	## The wire form of an item: the nullable members as `Nullable(Str)`. `ratings` is optional (A6): a missing member is `[]`, but `null` or a wrong value is `BadJson`.
	ItemWire : { name : Str, description : Nullable(Str), tags : List(Str), license : Nullable(Str), ratings ?: List(About.Rating), homepage ?: Str }

	PageWire : { repos : List(About.ItemWire), more : Bool }

	## The bytes of one item (G8, G9).
	encode_item : About.Item -> Str
	encode_item = |item| {
		name = Json.to_str(item.name)
		description = text_or_null(item.description)
		tags = Json.to_str(item.tags)
		license = text_or_null(item.license)
		ratings = Str.join_with(item.ratings.map(encode_rating), ",")
		homepage = match item.homepage {
			Ok(text) => ",\"homepage\":${Json.to_str(text)}"
			Err(None) => ""
		}
		"{\"name\":${name},\"description\":${description},\"tags\":${tags},\"license\":${license},\"ratings\":[${ratings}]${homepage}}"
	}

	## A5: `{"provider":"github","count":12}`.
	encode_rating : About.Rating -> Str
	encode_rating = |r| "{\"provider\":${Json.to_str(r.provider)},\"count\":${r.count.to_str()}}"

	## The text of a member that can be `null`.
	text_or_null : Try(Str, [None]) -> Str
	text_or_null = |value| match value {
		Ok(text) => Json.to_str(text)
		Err(None) => "null"
	}

	## The bytes of a page (G8, G9).
	encode_page : About.Page -> Str
	encode_page = |page| {
		items = Str.join_with(page.repos.map(encode_item), ",")
		more = if (page.more) "true" else "false"
		"{\"repos\":[${items}],\"more\":${more}}"
	}

	## G9, R-AP51: a page of the wire. `BadJson` for text that is not JSON, for a missing member, for `null` in a member that is not `description` or `license`, and for a member of the wrong type.
	decode_page : Str -> Try(About.Page, [BadJson(Str)])
	decode_page = |text| {
		parsed : Try(About.PageWire, _)
		parsed = Json.parse(text)
		match parsed {
			Ok(wire) => Ok({ repos: wire.repos.map(item_of), more: wire.more })
			Err(e) => Err(BadJson(Str.inspect(e)))
		}
	}

	## Slice 322: the member `about` of `GET /v1/artifacts/{hash}` (Registry R-AP2, R-RE29): the fields of the `package.toml` of the archive (slice 320 P12, slice 322 rules F1 to F4).
	## The website reads it (S-82). `example` is the clean text of `Example.clean`, `module_docs` the template of `ModuleDocs.check`.
	File : { description : Try(Str, [None]), tags : List(Str), license : Try(Str, [None]), docs : Try(Str, [None]), example : Try(Str, [None]), module_docs : Try(Str, [None]) }

	## F1, F2: the object of the member `about`. The members in alphabetical order: `description`, `docs`, `example`, `license`, `module_docs`, `tags`.
	## `description`, `docs` and `license` are `null` when absent (slice 320 P12). `example` and `module_docs` are left out when absent, so an object with neither is the object of slice 320, byte for byte.
	encode_file : About.File -> Str
	encode_file = |file| {
		example = match file.example {
			Ok(text) => "\"example\":${Json.to_str(text)},"
			Err(None) => ""
		}
		module_docs = match file.module_docs {
			Ok(text) => "\"module_docs\":${Json.to_str(text)},"
			Err(None) => ""
		}
		"{\"description\":${text_or_null(file.description)},\"docs\":${text_or_null(file.docs)},${example}\"license\":${text_or_null(file.license)},${module_docs}\"tags\":${Json.to_str(file.tags)}}"
	}

	## F3: the wire form of the member `about`. `example` and `module_docs` can be missing or `null`.
	FileWire : { description : Nullable(Str), docs : Nullable(Str), example ?: Nullable(Str), license : Nullable(Str), module_docs ?: Nullable(Str), tags : List(Str) }

	## F3, F4: the member `about` of a whole R-AP2 body. `Err(None)`: the body has no member `about` (no row, or a Worker of before slice 320).
	## `Err(BadJson(_))`: the body is not JSON, or `about` has the wrong form (as R-AP51). `example` and `module_docs` can be missing or `null` (absent). An unknown member is ignored.
	decode_file : Str -> Try(About.File, [None, BadJson(Str)])
	decode_file = |body| {
		parsed : Try({ about ?: About.FileWire }, _)
		parsed = Json.parse(body)
		match parsed {
			Ok(whole) => match whole.?about {
				Ok(w) => Ok({ description: Nullable.read(w.description), tags: w.tags, license: Nullable.read(w.license), docs: Nullable.read(w.docs), example: Nullable.read(w.?example ?? Nullable.write(Err(None))), module_docs: Nullable.read(w.?module_docs ?? Nullable.write(Err(None))) })
				Err(_) => Err(None)
			}
			Err(e) => Err(BadJson(Str.inspect(e)))
		}
	}

	## A6: a missing `ratings` is `[]`.
	item_of : About.ItemWire -> About.Item
	item_of = |w| { name: w.name, description: Nullable.read(w.description), tags: w.tags, license: Nullable.read(w.license), ratings: w.?ratings ?? [], homepage: w.?homepage.map_err(|_| None) }
}
