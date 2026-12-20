import lib.Catalog
import lib.Search
import Api
import Head
import Look
import Make

## Checks of slice 312b (description, tags and licence from `GET /v1/repos`) for the modules that the browser tests cannot reach: Make, Head, Look.
## They run with `roc test checks.roc`. The pure rules of the catalogue and of the search are in `tests/unit/CatalogTest.roc` and `SearchTest.roc`.
## Rules: Registry R-MD1, R-MD8; site S-58, S-60 to S-64 (see the doc comments of `lib/Catalog.roc` and `lib/Search.roc`).
AboutChecks :: [].{}

hostile = "<script>alert(1)</script> \"q\" 'a' {x} &amp; </p>"

text_meta : Str -> Catalog.Meta
text_meta = |description| { description: Ok(description), tags: ["sql", "web-framework"], readme: Err(Missing), examples: Err(Missing), license: Ok("MIT"), ratings: [] }

base : Catalog.Package
base = { key: "a/db", name: "a/db", owner: "a", repo: "db", shown: Err(None), prefix: "", kind: Package, newest: Ok("1.0.0"), moved: Err(None), published_at: 10, modules: ["Sqlite", "SqlMigration", "Other"], target_names: [], size: 0, siblings: [], versions: [], meta: { description: Err(Missing), tags: [], readme: Err(Missing), examples: Err(Missing), license: Err(Missing), ratings: [] } }

with_description : Str -> Catalog.Package
with_description = |d| { ..base, meta: text_meta(d) }

found_texts = |p, q| Make.found({ entries: [p] }, { ..Search.default_query, q }, 20).items.map(|c| (c.description, c.module_text))

pkg_of = |p| Make.pkg({ entries: [p] }, p, { now: 20, urls: Dict.empty(), compat: NothingTested })

# R-MD1: the card shows the description of the repository. The text is kept as it is: the escape is the work of the template and of `Head.escape`.
expect Make.card(with_description("A database."), 20).description == Ok("A database.")
expect Make.card(with_description(hostile), 20).description == Ok(hostile)
expect Make.card(base, 20).description == Err(Missing)

# ---- slice 321, S-79: the rating on the card and on the page ----

rated : List({ provider : Str, count : U64 }) -> Catalog.Package
rated = |ratings| { ..base, meta: { ..base.meta, ratings } }

# S-79: the card has the rating text. No rating, or only 0: no text.
expect Make.card(rated([{ provider: "github", count: 128 }]), 20).rating == Ok("128 GitHub stars")
expect Make.card(rated([{ provider: "github", count: 0 }]), 20).rating == Err(Missing)
expect Make.card(base, 20).rating == Err(Missing)

# S-79: the home page, a search result and the page of the package have the same text (the page reads it from its card).
expect {
	p = rated([{ provider: "github", count: 1 }])
	cards = [pkg_of(p).card].concat(Make.home({ entries: [p] }, 20).recent).concat(Make.found({ entries: [p] }, Search.default_query, 20).items)
	cards.map(|c| c.rating) == [Ok("1 GitHub star"), Ok("1 GitHub star"), Ok("1 GitHub star")]
}

# R-MD8, S-58: a result with a description and a matching module shows both: the description, and the module text as well.
expect found_texts(with_description("A SQL toolkit"), "sql") == [(Ok("A SQL toolkit"), Ok("Exposes Sqlite, SqlMigration and 1 more."))]

# R-MD8, S-58: the module text only when a module name matched. A match by the description only, or by a tag only, has no module text.
expect found_texts(with_description("A toolkit for databases"), "databases") == [(Ok("A toolkit for databases"), Err(Missing))]
expect found_texts(with_description("A toolkit"), "web-framework") == [(Ok("A toolkit"), Err(Missing))]

# R-MD8, S-58: no description, a module matches: the module text shows alone.
expect found_texts(base, "sqlite") == [(Err(Missing), Ok("Exposes Sqlite and 2 more."))]

# R-MD8, S-58: the home page and the card never have a module text, also with a description.
expect Make.home({ entries: [with_description("A SQL toolkit")] }, 20).recent.map(|c| (c.description, c.module_text)) == [(Ok("A SQL toolkit"), Err(Missing))]

# R-MD1, R-MD4: the page of a package has the description, the tags and the licence of the repository.
expect pkg_of(with_description("A SQL toolkit")).card.description == Ok("A SQL toolkit")
expect pkg_of(with_description("A SQL toolkit")).tags == ["sql", "web-framework"]
expect pkg_of(with_description("A SQL toolkit")).license == Ok("MIT")

# R-MD1: no text: no description, no tags, no licence (the page shows its stub).
expect pkg_of(base).tags == []
expect pkg_of(base).license == Err(Missing)
expect pkg_of(base).card.description == Err(Missing)

# R-MD8: each tag links to the search for it (the whole tag is the word, S-21).
expect Look.tag_path("sql") == "/search?q=sql"
expect Look.tag_path("web-framework") == "/search?q=web-framework"

# R-MD8: the link of a tag finds the package that has the tag.
expect Search.run({ entries: [with_description("A SQL toolkit")] }, Search.parse(Look.pairs(Look.tag_path("web-framework").drop_prefix("/search")))).total == 1

# R-MD1: the head uses the description of the package, else the text of today.
expect Head.pkg_text(pkg_of(with_description("A SQL toolkit"))) == "a/db 1.0.0. A SQL toolkit"
expect Head.pkg_text(pkg_of(base)) == "a/db 1.0.0. Package, 3 modules for the Roc language."

# Hostile text: the head attribute is escaped for `meta description` and `og:description`. Quotes, `<` and `>` cannot leave the attribute.
expect {
	head = Head.tags("https://x", { title: "t", description: Head.pkg_text(pkg_of(with_description(hostile))), path: "/packages/a/db", index: Bool.True })
	!head.contains("<script>") and !head.contains("</p>") and !head.contains("\"q\"") and head.contains("'a' {x} &amp;amp; &lt;/p&gt;")
		and head.contains("&lt;script&gt;alert(1)&lt;/script&gt; &quot;q&quot;")
		and head.contains("<meta name=\"description\" content=\"a/db 1.0.0. &lt;script&gt;")
		and head.contains("<meta property=\"og:description\" content=\"a/db 1.0.0. &lt;script&gt;")
}

# Hostile text: `&amp;` in a description is text, so the ampersand is escaped again (no double meaning).
expect Head.tags("https://x", { title: "t", description: "a &amp; b", path: "/", index: Bool.True }).contains("content=\"a &amp;amp; b\"")
