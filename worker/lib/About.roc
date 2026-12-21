import records.ModuleDocs

## The pure read of the repository answer of GitHub (Registry R-MD1, R-MD5, R-MD7, R-RE28; slice 312a, G2 to G5, docs/slices/312-github-about.md). No effect, no platform import.
## The effects are in the reconcile (`worker/ReconcileCron.roc`), in the first index of a name (`IngestRoutes.first_about`: the ingest and the index job, slice 336) and in the route (`worker/AboutRoutes.roc`). The tests are `worker/tests/unit/AboutTest.roc` (W0) and `worker/tests/cases/about/`, `worker/tests/cases/reconcile/` (W2).
About :: [].{

	## The most code points of a description (G3).
	description_limit : U64
	description_limit = 200

	## The most tags of a repository (G4).
	tag_limit : U64
	tag_limit = 8

	## The most bytes of a tag (G4).
	tag_bytes : U64
	tag_bytes = 30

	## The 3 fields of a repository (G2). Each one is absent (`Err(None)`, `[]` for the tags) when its member is missing, `null`, of another type, or has no valid value.
	Fields : { description : Try(Str, [None]), tags : List(Str), license : Try(Str, [None]) }

	## G2 to G5: the fields of the body of a 200 answer of `GET /repositories/{id}` or `GET /repos/{owner}/{repo}`. Other members are ignored.
	## `description` (G3): each control character (Unicode category Cc: U+0000 to U+001F, U+007F, U+0080 to U+009F, as R-YK6) becomes a space, a run of spaces becomes one space, and the ends are trimmed.
	## The empty text is absent. More than `description_limit` code points: the first 199 code points and `…` (200 code points). The cut is never inside a code point. Emoji and other letters stay.
	## `tags` (G4), from the member `topics` (a list of text): lower case (ASCII); only the form of R-MD1 (`a` to `z`, `0` to `9` and `-`, not first and not last); at most `tag_bytes` bytes; not one of
	## `roc`, `roc-lang`, `package`, `library`, `platform`; no duplicate (the first one stays); the first `tag_limit` that are left, in the order of GitHub. A `topics` that is not a list gives `[]`.
	## `license` (G5): the member `spdx_id` of the member `license`. `NOASSERTION`, `null`, an empty text or a wrong type: absent.
	## `Err(BadRepo)` only when the body is not a JSON object (not JSON, an array, `null`, a number or a text). `{}` is `Ok` with all 3 fields absent.
	of_repo : Str -> Try(About.Fields, [BadRepo])
	of_repo = |body| {
		# Only a JSON object passes. The reader skips the members that it does not name, so this one reads any valid object.
		shape : Try({ about_none ?: Str }, _)
		shape = Json.parse(body)
		match shape {
			Err(_) => Err(BadRepo)
			Ok(_) => Ok({ description: description_of(body), tags: tags_of(body), license: license_of(body) })
		}
	}

	## G2, G3: a member that is missing, `null` or not a text is absent (the reader fails for it).
	description_of : Str -> Try(Str, [None])
	description_of = |body| {
		member : Try({ description : Str }, _)
		member = Json.parse(body)
		match member {
			Ok(m) => clean_description(m.description)
			Err(_) => Err(None)
		}
	}

	## G2, G4: a `topics` that is not a list is `[]`; an item that is not a text is dropped (Q312-3).
	tags_of : Str -> List(Str)
	tags_of = |body| {
		member : Try({ topics : List(About.Topic) }, _)
		member = Json.parse(body)
		match member {
			Ok(m) => tags_from(m.topics.keep_oks(|t| About.topic_text(t)))
			Err(_) => []
		}
	}

	## H1 (slice 322, Design Q730 (1)): the member `homepage` of the repository answer, cleaned by `ModuleDocs.homepage` (a `/` at the end). A missing member, `null`, another type,
	## an empty text, or a text that H1 refuses: absent. It is not one of `Fields` (the 3 fields of the reader, R-MD1): the reconcile stores it in `repo_about.homepage` (H2).
	homepage_of : Str -> Try(Str, [None])
	homepage_of = |body| {
		member : Try({ homepage : Str }, _)
		member = Json.parse(body)
		match member {
			Ok(m) => ModuleDocs.homepage(m.homepage)
			Err(_) => Err(None)
		}
	}

	## G2, G5: `license.spdx_id`.
	license_of : Str -> Try(Str, [None])
	license_of = |body| {
		member : Try({ license : { spdx_id : Str } }, _)
		member = Json.parse(body)
		match member {
			Ok(m) => if (m.license.spdx_id == "" or m.license.spdx_id == "NOASSERTION") Err(None) else Ok(m.license.spdx_id)
			Err(_) => Err(None)
		}
	}

	## One item of `topics`: a text, or any other scalar (`null`, a flag, a number), which is dropped. An object or a list in `topics` makes the field fail, so the tags are `[]`.
	Topic := [Text(Str), Other].{
		parser_for : encoding -> (state -> Try({ value : Topic, rest : state }, err))
			where [
				encoding.parse_str : encoding, state -> Try({ value : Str, rest : state }, err),
				encoding.parse_null : encoding, state -> Try(state, err),
				encoding.parse_bool : encoding, state -> Try({ value : Bool, rest : state }, err),
				encoding.parse_f64 : encoding, state -> Try({ value : F64, rest : state }, err),
			]
		parser_for = |encoding| {
			Encoding : encoding

			|state| match Encoding.parse_str(encoding, state) {
				Ok(parsed) => Ok({ value: Topic.(Text(parsed.value)), rest: parsed.rest })
				Err(_) => match Encoding.parse_null(encoding, state) {
					Ok(rest) => Ok({ value: Topic.(Other), rest })
					Err(_) => match Encoding.parse_bool(encoding, state) {
						Ok(parsed) => Ok({ value: Topic.(Other), rest: parsed.rest })
						Err(_) => {
							parsed = Encoding.parse_f64(encoding, state)?
							Ok({ value: Topic.(Other), rest: parsed.rest })
						}
					}
				}
			}
		}
	}

	topic_text : About.Topic -> Try(Str, [Other])
	topic_text = |t| match t {
		Topic.(Text(text)) => Ok(text)
		Topic.(Other) => Err(Other)
	}

	## G3: the cleaned line, then the length.
	clean_description : Str -> Try(Str, [None])
	clean_description = |text| text_of(cut_points(clean_line(text), description_limit))

	## The bytes as text. The empty text is absent.
	text_of : List(U8) -> Try(Str, [None])
	text_of = |bytes| match Str.from_utf8(bytes) {
		Ok(clean) => if (clean == "") Err(None) else Ok(clean)
		Err(_) => Err(None)
	}

	## G3: control characters (R-YK6) are spaces, a run of spaces is one, the ends are trimmed. `PackageMeta` uses it too (slice 320, Design Q728 (3)).
	clean_line : Str -> List(U8)
	clean_line = |text| {
		spaced = text.to_utf8().fold({ out: [], held: Bool.False }, step)
		# A held byte 0xC2 at the end cannot be (valid text); it is kept for safety.
		flushed = if (spaced.held) push(spaced.out, 194) else spaced.out
		drop_trailing_space(flushed)
	}

	## True when the text has a control character of `step` (slice 320, Design Q728 (5)). In UTF-8 the byte 0xC2 is always the first byte of a code point.
	has_control : Str -> Bool
	has_control = |text| text.to_utf8().fold(
		{ found: Bool.False, held: Bool.False },
		|acc, b| { found: acc.found or is_c0(b) or (acc.held and is_c1(b)), held: b == 194 },
	).found

	is_c0 : U8 -> Bool
	is_c0 = |b| b < 32 or b == 127

	## The second byte of U+0080 to U+009F, after 0xC2.
	is_c1 : U8 -> Bool
	is_c1 = |b| b >= 128 and b <= 159

	## One byte: a control character (U+0000 to U+001F, U+007F, and U+0080 to U+009F as the pair 0xC2 0x80 to 0xC2 0x9F) is a space.
	step : { out : List(U8), held : Bool }, U8 -> { out : List(U8), held : Bool }
	step = |acc, b| {
		if acc.held {
			if is_c1(b) {
				{ out: push(acc.out, 32), held: Bool.False }
			} else {
				{ out: push(push(acc.out, 194), b), held: Bool.False }
			}
		} else if b == 194 {
			{ out: acc.out, held: Bool.True }
		} else if is_c0(b) {
			{ out: push(acc.out, 32), held: Bool.False }
		} else {
			{ out: push(acc.out, b), held: Bool.False }
		}
	}

	## Append a byte. A space at the start, or after a space, is not written.
	push : List(U8), U8 -> List(U8)
	push = |out, b| if (b == 32 and (out.is_empty() or out.last() == Ok(32))) out else out.append(b)

	drop_trailing_space : List(U8) -> List(U8)
	drop_trailing_space = |bytes| if (bytes.last() == Ok(32)) bytes.drop_last(1) else bytes

	## G3: more than `limit` code points: the first `limit - 1` and `…`. The cut is at the start of a code point.
	cut_points : List(U8), U64 -> List(U8)
	cut_points = |bytes, limit| {
		starts = bytes.fold(
			{ n: 0.U64, at: Err(None), i: 0.U64 },
			|acc, b| {
				is_start = b < 128 or b >= 192
				n = if (is_start) acc.n + 1 else acc.n
				at = if (is_start and acc.n == limit - 1 and acc.at == Err(None)) Ok(acc.i) else acc.at
				{ n, at, i: acc.i + 1 }
			},
		)
		match (starts.at, starts.n > limit) {
			(Ok(at), Bool.True) => bytes.take_first(at).concat([226, 128, 166])
			_ => bytes
		}
	}

	## G4: lower case, the form of R-MD1, at most `tag_bytes` bytes, not a dropped word, no duplicate, the first `tag_limit`.
	tags_from : List(Str) -> List(Str)
	tags_from = |topics| {
		topics
			.map(|t| t.with_ascii_lowercased())
			.keep_if(|t| good_tag(t))
			.fold(
				[],
				|acc, t| if (acc.len() < tag_limit and !acc.contains(t)) acc.append(t) else acc,
			)
	}

	dropped : List(Str)
	dropped = ["roc", "roc-lang", "package", "library", "platform"]

	good_tag : Str -> Bool
	good_tag = |t| {
		bytes = t.to_utf8()
		n = bytes.len()
		n >= 1
			and n <= tag_bytes
			and bytes.all(|b| (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b == 45)
			and bytes.first() != Ok(45)
			and bytes.last() != Ok(45)
			and !dropped.contains(t)
	}
}
