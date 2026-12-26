import lib.Ident
import lib.Index

WantProto :: [].{}

# Slice 347 (docs/slices/347-want-query.md, Design Q748): the candidates of a want (a key of `[dependencies]` or `[overrides]` that no header has, Design 4.3 row "no, yes", R-I5, R-I8).
# The 2 functions are proposals of the test agent: the code agent may dispute the names and the places.
#
# | Function | What it gives |
# | --- | --- |
# | `want_candidates` | With a registry, `form` is the URL form that R-AD35 step 5 chose from the R-AP1 rows: the candidates of that form in the closure answer, with no second application of the release lines (Q748-2, slice 345 F1). With no `form` (`direct`, `--offline`): `Index.new_entry` (the release lines and the note of R-DI6) |
# | `want_prefixed` | The stop of Q748-3: `owner/repo` whose newest admitted candidate (by the release lines) is a prefixed package. The text of `Index.prefixed_stop` after `<from>: the key "<key>" names <name>. ` (TW24 proposal) |

# Real hashes (base58 of 32 bytes).
h1 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

h2 = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"

h5 = "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS"

h7 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

candidate : { url : Str, tag : Str, published : U64 } -> Index.Candidate
candidate = |c| match Ident.of_url(c.url) {
	Ok(ident) => { url: c.url, ident, tag: c.tag, published_at: c.published, size: 1 }
	Err(_) => crash "bad test URL"
}

# The repository of IndexTest (slice 345): `threads-{v}` with the bare package, `ws-{v}` with the prefixed package `ws-`, and `{v}` with a later bare package.
threads : Str, Str, Str, U64 -> Index.Candidate
threads = |tag, file, hash, published| candidate({ url: "https://github.com/acme/threads/releases/download/${tag}/${file}${hash}.tar.zst", tag, published })

main1 = threads("threads-0.1.0", "", h1, 100)

ws1 = threads("ws-0.1.0", "ws-", h2, 200)

main_old = threads("threads-0.0.9", "", h5, 50)

plain = threads("0.3.0", "", h7, 120)

# One row of `want_candidates`: the tags of the list and the note (`-` for none), or `none` for `Err(NoCandidate)`.
slot : List(Index.Candidate), Str, Try(Str, [None]) -> (List(Str), Str)
slot = |list, range, form| match want_candidates({ name: "acme/threads", list, range, form }) {
	Ok(got) => (got.list.map(|c| c.tag), got.note ?? "-")
	Err(NoCandidate) => (["none"], "-")
}

# R-AD35 step 5, R-AP17, R-DI6, R-I5, R-I8, Q748-1, Q748-2 (slice 345 F1), RED (compile: the name does not exist): with a registry the want keeps the candidates of the chosen form only.
# The closure answer can have an old bare row of a form that the release lines would choose (a dep row of another package, R-AP17): it is not a candidate when step 5 chose another form.
# With no form (`direct`, `--offline`), the release lines of `Index.new_entry` choose, and the note of R-DI6 comes with them (Q748-4).
expect {
	form_main = main_old.ident.group.form
	rows = [
		("the chosen form: the lines are not applied again (a newer bare line is in the answer)", [main_old, plain, ws1], "*", Ok(form_main), (["threads-0.0.9"], "-")),
		("the chosen form in another letter case of the owner and the repository (R-ID2)", [main_old, plain], "*", Ok("github.com/Acme/Threads/releases/download/threads-{v}/"), (["threads-0.0.9"], "-")),
		("no form (direct): the release lines, and the note of the other form", [ws1, main1], "*", Err(None), (["threads-0.1.0"], "acme/threads also has releases in other URL forms: github.com/acme/threads/releases/download/ws-{v}/ws-")),
		("no form, the range admits no candidate", [ws1, main1], "^9", Err(None), (["none"], "-")),
	]
	bad = rows.keep_if(|(_, list, range, form, want)| slot(list, range, form) != want).map(|(label, list, range, form, want)| (label, want, slot(list, range, form)))
	dbg bad
	bad == []
}

# R-DI6, R-ID3, R-I8, Q748-3 (slice 345 F10), RED (compile: the name does not exist): a want `owner/repo` with only prefixed packages stops, in each index mode, with the key and its line.
# `owner/repo/<shown>` has only the candidates of its own name, so it does not stop. A bare package in another line does not stop (Q746). No admitted candidate is not this stop.
expect {
	from = "$PROJECT/p1/talon.toml:2"
	stop = |name, list, range|
		match want_prefixed({ from, key: "both", name, list, range }) {
			Ok(text) => text
			Err(None) => "-"
		}
	rows = [
		("only a prefixed package", "acme/threads", [ws1], "*", "$PROJECT/p1/talon.toml:2: the key \"both\" names acme/threads. acme/threads ws-0.1.0 has only prefixed packages: acme/threads/ws. Name one of them."),
		("a bare package in another line", "acme/threads", [ws1, main1], "*", "-"),
		("a shown name", "acme/threads/ws", [ws1], "*", "-"),
		("no admitted candidate", "acme/threads", [ws1], "^9", "-"),
	]
	bad = rows.keep_if(|(_, name, list, range, want)| stop(name, list, range) != want).map(|(label, name, list, range, want)| (label, want, stop(name, list, range)))
	dbg bad
	bad == []
}

# Prototype of the 2 functions (slice 347): only to check that the rows of tests/unit/WantslotTest.roc can all pass together.
want_candidates : { name : Str, list : List(Index.Candidate), range : Str, form : Try(Str, [None]) } -> Try({ list : List(Index.Candidate), note : Try(Str, [None]) }, [NoCandidate])
want_candidates = |facts| match facts.form {
	Ok(form) => Ok({ list: facts.list.keep_if(|c| Ident.same_form(c.ident.group.form, form)), note: Err(None) })
	Err(None) => Index.new_entry({ name: facts.name, list: facts.list, range: facts.range }).map_ok(|e| { list: e.list, note: e.note })
}

want_prefixed : { from : Str, key : Str, name : Str, list : List(Index.Candidate), range : Str } -> Try(Str, [None])
want_prefixed = |facts|
	if (facts.name.split_on("/").len() != 2) Err(None)
	else Index.only_prefixed({ name: facts.name, list: facts.list, range: facts.range }).map_ok(|text| "${facts.from}: the key \"${facts.key}\" names ${facts.name}. ${text}")
