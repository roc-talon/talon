import lib.Search
import lib.Catalog
import Fx

SearchTest :: [].{}

# Tests of site/lib/Search.roc: rules S-20 to S-31, S-80, S-81. The catalogue is hand-made (Fx.search_cat, Fx.many_cat), so a search test does not depend on `Catalog.build`.
#
# Slice 321 (Design Q729, docs/slices/321-ratings.md section 8.1): the new text of the rules that change. The code agent copies it into the rule table of `lib/Search.roc`.
# | S-20 | (changed) `sort`: `popular`, `relevance`, `newest`. `name` (an old link) is Relevance. A missing, unknown or bad value is the default: Popular. The other parameters do not change. |
# | S-21 | (changed) The default sort (Popular) is left out of the URL. `sort=relevance`, `sort=newest`. |
# | S-25 | (changed) Popular (the default): the groups of S-81 first; in each group the rating (S-78) high to low, then the rank, then the main package (`shown` is `Err(None)`) before its prefixed packages, then the name order (S-80). |
# | S-26 | (changed) An empty query (no word) matches all packages. Popular is then the rating high to low, then the name order. Relevance is then the name order. Newest does not change. |
# | S-27 | (changed) Relevance: the rank, then the main package before its prefixed packages, then the name order (S-80). The rating is not used. Newest: `published_at` high to low, then `key` (no change). The page shows the choices in the order Popular, Relevance, Newest. |
# | S-80 | (new) The name order: the repo with no leading `roc-` (ASCII lower case), then the full repo, then the shown part (`""` for the main package, so it is first), then `key`. The owner is not part of it, except in `key` for a tie. |
# | S-81 | (new) The groups of Popular, by the rank of S-23 and S-66: group 1 = ranks 1 to 5 (name, a module equal to the word with a tag or the description, a tag), group 2 = ranks 6 and 7 (the description, a module equal to the word only), group 3 = rank 8 (a module name starts with the word). |
# The packages of the old fixtures have no rating, so Popular gives the same order as Relevance for them: the default (Popular) tests the ranks too.

d = Search.default_query

run = |q| Search.run(Fx.search_cat, { ..d, q })

run_with = |query| Search.run(Fx.search_cat, query)

keys_of = |r| r.items.map(|p| p.key)

# ---- S-20: parse ----

# S-20: no parameters give the default query (Popular, slice 321). The default page size is 24.
expect Search.parse([]) == { q: "", kind: All, sort: Popular, page: 1 }
expect Search.page_size == 24

# S-20: each value of `kind` and `sort`.
expect Search.parse([("kind", "packages")]).kind == Packages
expect Search.parse([("kind", "platforms")]).kind == Platforms
expect Search.parse([("kind", "tools")]).kind == Tools
expect Search.parse([("kind", "all")]).kind == All
expect Search.parse([("sort", "newest")]).sort == Newest
expect Search.parse([("sort", "popular")]).sort == Popular
expect Search.parse([("sort", "relevance")]).sort == Relevance

# S-20 (slice 321): `sort=name` is an old link: it gives Relevance (the order by the text match, with the name order).
expect Search.parse([("sort", "name")]).sort == Relevance

# S-20: an unknown value (also another letter case, or an empty one) gives the default.
expect Search.parse([("kind", "tool")]).kind == All
expect Search.parse([("kind", "PACKAGES")]).kind == All
expect Search.parse([("kind", "")]).kind == All
expect Search.parse([("sort", "date")]).sort == Popular
expect Search.parse([("sort", "Relevance")]).sort == Popular
expect Search.parse([("sort", "")]).sort == Popular

# S-20: `page` is a decimal number from 1. Zero, a sign, a bad text or an empty text give 1.
expect Search.parse([("page", "3")]).page == 3
expect Search.parse([("page", "0")]).page == 1
expect Search.parse([("page", "-2")]).page == 1
expect Search.parse([("page", "2x")]).page == 1
expect Search.parse([("page", "")]).page == 1

# S-20: `q` is read as it is (the search trims it, S-22). The first value of a name wins. Another name is ignored.
expect Search.parse([("q", " Json ")]).q == " Json "
expect Search.parse([("q", "a"), ("q", "b")]).q == "a"
expect Search.parse([("x", "a"), ("q", "b")]).q == "b"

# S-20: `q` of more than 100 code points is cut to 100 code points (not bytes). 100 stay.
expect Search.parse([("q", "x".repeat(101))]).q == "x".repeat(100)
expect Search.parse([("q", "x".repeat(100))]).q == "x".repeat(100)
expect Search.parse([("q", "\u(e9)".repeat(150))]).q == "\u(e9)".repeat(100)

# ---- S-21: print ----

# S-21: the default prints no parameter. The URL is `/search`.
expect Search.to_query(d) == ""
expect Search.to_url(d) == "/search"

# S-21: only the values that are not the default, in the order q, kind, sort, page.
expect Search.to_query({ ..d, q: "json" }) == "q=json"
expect Search.to_query({ ..d, kind: Platforms }) == "kind=platforms"
expect Search.to_query({ ..d, kind: Packages }) == "kind=packages"
expect Search.to_query({ ..d, kind: Tools }) == "kind=tools"
expect Search.to_query({ ..d, sort: Newest }) == "sort=newest"
expect Search.to_query({ ..d, sort: Relevance }) == "sort=relevance"
expect Search.to_query({ ..d, sort: Popular }) == ""
expect Search.to_url({ ..d, q: "json", sort: Relevance }) == "/search?q=json&sort=relevance"
expect Search.to_query({ ..d, page: 2 }) == "page=2"
expect Search.to_query({ q: "x", kind: Platforms, sort: Newest, page: 2 }) == "q=x&kind=platforms&sort=newest&page=2"
expect Search.to_url({ ..d, q: "json" }) == "/search?q=json"

# S-21: `q` is percent-encoded by bytes, upper case hex. `-._~` and the letters and digits stay.
expect Search.to_query({ ..d, q: "a b&c" }) == "q=a%20b%26c"
expect Search.to_query({ ..d, q: "\u(e9)" }) == "q=%C3%A9"
expect Search.to_query({ ..d, q: "a-b.c_d~1" }) == "q=a-b.c_d~1"

# S-20: all four parameters together.
expect Search.parse([("q", "a b"), ("kind", "tools"), ("sort", "relevance"), ("page", "4")]) == { q: "a b", kind: Tools, sort: Relevance, page: 4 }

# ---- S-22: words ----

# S-22 (S-23, S-25): the query is trimmed and case-insensitive. All forms give the same answer.
expect keys_of(run("json")) == ["acme/json", "unk/json", "acme/roc-json", "bob/roc-jsonschema", "eve/jsonx", "cat/basic-json-cli", "bob/parser"]
expect run("  JSON  ") == run("json")
expect run("JsOn") == run("json")

# S-22: the words are split by spaces (any number); every word must match. "acme" matches only the two packages of acme.
expect keys_of(run("json acme")) == ["acme/json", "acme/roc-json"]
expect run("json    acme") == run("json acme")
expect run("acme json") == run("json acme")

# S-22: one word that matches nothing gives no item.
expect keys_of(run("json zzz")) == []
expect run("zzz").total == 0

# ---- S-23: ranks ----

# S-23 rank 1: equal to the name, the repo part, the short part (repo without `roc-`) or the shown part. A name with a slash matches as a whole.
expect keys_of(run("acme/json")) == ["acme/json"]
# S-23: `roc-json` is exact for acme/roc-json (rank 1) and a prefix of bob/roc-jsonschema (rank 2), so both match, the exact one first.
expect keys_of(run("roc-json")) == ["acme/roc-json", "bob/roc-jsonschema"]
expect keys_of(run("engine")) == ["dan/roc-signals/engine"]

# S-23: the short part of `roc-signals` is `signals`: both the main package and the prefixed one match it exactly (the repo is the same).
expect keys_of(run("signals")) == ["dan/roc-signals", "dan/roc-signals/engine"]

# S-23 rank 2 (same rank: the name order, S-80): the name or one part starts with the word. `acme/j` starts the name, `roc-j` the repo, `jsonsch` the short part.
expect keys_of(run("acme/j")) == ["acme/json"]
expect keys_of(run("roc-js")) == ["acme/roc-json", "bob/roc-jsonschema"]
expect keys_of(run("jsonsch")) == ["bob/roc-jsonschema"]

# S-23 rank 3: the word is inside the name only.
expect keys_of(run("me/js")) == ["acme/json"]
expect keys_of(run("c-json-c")) == ["cat/basic-json-cli"]

# S-23 rank 4: an exposed module name starts with the word (case-insensitive). `deco` is the module `Decode` of acme/roc-json.
expect keys_of(run("deco")) == ["acme/roc-json"]
expect keys_of(run("DECODE")) == ["acme/roc-json"]

# S-23: a word in the middle of a module name does not match.
expect keys_of(run("ecode")) == []

# S-66: `sql` finds both `Sql` and `Sqlite`. The packages with a module named exactly `sql` are first, in the name order (S-80), then the prefix. A longer word than the module does not match.
sql_cat = {
	entries: [
		Fx.pkg_of({ name: "a/db-one", kind: Package, published_at: 10, modules: ["Sql"] }),
		Fx.pkg_of({ name: "b/db-two", kind: Package, published_at: 20, modules: ["Sqlite"] }),
		Fx.pkg_of({ name: "c/db-three", kind: Package, published_at: 30, modules: ["Other", "SQL"] }),
		Fx.pkg_of({ name: "d/db-four", kind: Package, published_at: 40, modules: ["Mysql"] }),
	],
}

sql_run = |q| keys_of(Search.run(sql_cat, { ..d, q }))
expect sql_run("sql") == ["a/db-one", "c/db-three", "b/db-two"]
expect sql_run("Sql") == ["a/db-one", "c/db-three", "b/db-two"]
expect sql_run("sqlite") == ["b/db-two"]
expect sql_run("sqlites") == []

# S-23: rank 1 is before rank 2, 3, 4 (the order of "json"): exact (3 mains), prefix (2), inside the name (1), module (1).
expect keys_of(run("json")).take_first(3) == ["acme/json", "unk/json", "acme/roc-json"]

# ---- S-24, S-25: the worst word, the ties ----

# ---- S-32: module_hits ----

hit_pkg = |modules| Fx.pkg_of({ name: "owner/roc-lib", kind: Package, published_at: 1, modules })

hits = |modules, q| Search.module_hits(hit_pkg(modules), q)

# S-32: the names keep their original letter case, though the query has not.
expect hits(["Sqlite"], "sqlite") == ["Sqlite"]
expect hits(["Sqlite"], "SQLITE") == ["Sqlite"]
expect hits(["SQLite"], "sqlite") == ["SQLite"]

# S-32: a module that starts with the word is a hit. The word is not the whole name.
expect hits(["Sqlite"], "sql") == ["Sqlite"]
expect hits(["Sqlite", "SqlMigration", "Other"], "sql") == ["Sqlite", "SqlMigration"]

# S-32: the middle or the end of a module name is no hit.
expect hits(["Sqlite"], "lite") == []
expect hits(["Decode"], "code") == []

# S-32: all matching modules, in the order of `p.modules` (not the order of the words).
expect hits(["Json", "Decode", "Encode"], "decode json") == ["Json", "Decode"]
expect hits(["Json", "Decode", "Encode"], "code") == []
expect hits(["Json", "Decode", "Encode"], "e") == ["Encode"]

# S-32: a module is listed once, also when two words match it.
expect hits(["Sqlite"], "sql sqlite") == ["Sqlite"]
expect hits(["Sqlite"], "sql sql") == ["Sqlite"]

# S-32: no rank: a package that matches by its name also lists its matching modules.
expect Search.module_hits(Fx.pkg_of({ name: "owner/json", kind: Package, published_at: 1, modules: ["Json", "JsonEncode", "Other"] }), "json") == ["Json", "JsonEncode"]
expect Search.module_hits(Fx.pkg_of({ name: "owner/roc-json", kind: Package, published_at: 1, modules: ["Decode"] }), "owner") == []

# S-32: a word that matches only by the name gives no module; a word that matches a module gives it.
expect Search.module_hits(Fx.pkg_of({ name: "acme/roc-json", kind: Package, published_at: 1, modules: ["Json", "Decode"] }), "acme dec") == ["Decode"]

# S-32: an empty query, a query of spaces, no match, no module.
expect hits(["Sqlite"], "") == []
expect hits(["Sqlite"], "   ") == []
expect hits(["Sqlite"], "zzz") == []
expect hits([], "sqlite") == []

# S-32: the spaces around the words do not change the answer.
expect hits(["Sqlite"], "  sqlite  ") == ["Sqlite"]

# S-24: the rank of a package is the rank of its worst word. For "bob json": bob/roc-jsonschema is 2 and 2, bob/parser is 2 and 4. So the schema package is first, though its key is after bob/parser.
expect keys_of(run("bob json")) == ["bob/roc-jsonschema", "bob/parser"]

# S-25, S-27: a tie of the rank: the main package before its prefixed packages (the prefixed engine is newer, 900 against 700), then the name order.
expect keys_of(run("signals")) == ["dan/roc-signals", "dan/roc-signals/engine"]
expect keys_of(run("jsonx json")) == ["eve/jsonx"]

# S-25: rank 2 of "json" and "jsonsch": only bob/roc-jsonschema. Same rank: the name order (S-80), not the date: `tie/a` before `tie/c`, which is newer.
expect keys_of(run("jsonsch json")) == ["bob/roc-jsonschema"]
expect keys_of(Search.run({ entries: [Fx.pkg_of({ name: "tie/b", kind: Package, published_at: 10, modules: [] }), Fx.pkg_of({ name: "tie/a", kind: Package, published_at: 10, modules: [] }), Fx.pkg_of({ name: "tie/c", kind: Package, published_at: 20, modules: [] })] }, { ..d, q: "tie" })) == ["tie/a", "tie/b", "tie/c"]

# ---- S-26: the empty query ----

# S-26 (slice 321): an empty query, and a query of spaces only, give all listed packages. Popular: the rating (none here), then the name order (S-80): `roc-json` is next to `json`, the owner does not count.
expect keys_of(run("")) == ["cat/basic-json-cli", "acme/json", "unk/json", "acme/roc-json", "bob/roc-jsonschema", "eve/jsonx", "bob/parser", "dan/roc-signals", "dan/roc-signals/engine"]
expect run("   ") == run("")
expect run("").total == 9

# S-26: the empty query with Relevance is the name order (the same list here: no rating). Newest does not change: published_at high to low.
expect run_with({ ..d, sort: Relevance }) == run("")
expect keys_of(run_with({ ..d, sort: Newest })) == ["dan/roc-signals/engine", "eve/jsonx", "dan/roc-signals", "cat/basic-json-cli", "bob/parser", "bob/roc-jsonschema", "acme/json", "acme/roc-json", "unk/json"]

# ---- S-27: sort ----

# S-27: Newest: published_at high to low (the query "json").
expect keys_of(run_with({ ..d, q: "json", sort: Newest })) == ["eve/jsonx", "cat/basic-json-cli", "bob/parser", "bob/roc-jsonschema", "acme/json", "acme/roc-json", "unk/json"]

# S-27 (slice 321): Relevance with a text: the rank, the main package, then the name order (S-80, Q-321-2: `roc-json` next to `json`).
expect keys_of(run_with({ ..d, q: "json", sort: Relevance })) == ["acme/json", "unk/json", "acme/roc-json", "bob/roc-jsonschema", "eve/jsonx", "cat/basic-json-cli", "bob/parser"]

# S-26, S-80: Relevance with the empty query: all, in the name order. `dan/roc-signals` is before `dan/roc-signals/engine`.
expect keys_of(run_with({ ..d, sort: Relevance })) == ["cat/basic-json-cli", "acme/json", "unk/json", "acme/roc-json", "bob/roc-jsonschema", "eve/jsonx", "bob/parser", "dan/roc-signals", "dan/roc-signals/engine"]

# ---- S-28: kind filter and counts ----

# S-28: the counts are for the query, not for the selected kind. App is a Tool. The package of unknown kind is in All only.
expect run("json").counts == { all: 7, pkgs: 4, plats: 1, tools: 1 }
expect run_with({ ..d, q: "json", kind: Platforms }).counts == { all: 7, pkgs: 4, plats: 1, tools: 1 }
expect run_with({ ..d, q: "json", kind: Tools }).counts == { all: 7, pkgs: 4, plats: 1, tools: 1 }

# S-28: the filter keeps one kind, `total` is the count of that kind.
expect keys_of(run_with({ ..d, q: "json", kind: Platforms })) == ["cat/basic-json-cli"]
expect keys_of(run_with({ ..d, q: "json", kind: Tools })) == ["eve/jsonx"]
expect keys_of(run_with({ ..d, q: "json", kind: Packages })) == ["acme/json", "acme/roc-json", "bob/roc-jsonschema", "bob/parser"]
expect run_with({ ..d, q: "json", kind: Packages }).total == 4
expect run_with({ ..d, kind: Platforms }).total == 2

# S-28: the empty query has counts too.
expect run("").counts == { all: 9, pkgs: 5, plats: 2, tools: 1 }

# ---- S-29: pages ----

many = |query| Search.run(Fx.many_cat, query)

# S-29: 24 items on page 1, 6 on page 2. `total` is 30. The empty query: the name order (S-26).
expect many(d).items.len() == 24
expect many(d).total == 30
expect many({ ..d, page: 2 }).items.len() == 6
expect many({ ..d, page: 2 }).total == 30
expect keys_of(many(d)).first() == Ok("p/n00")
expect keys_of(many({ ..d, page: 2 })) == ["p/n24", "p/n25", "p/n26", "p/n27", "p/n28", "p/n29"]
expect keys_of(many({ ..d, sort: Newest })).first() == Ok("p/n29")

# S-29: a page beyond the end has no item and the true total.
expect many({ ..d, page: 3 }).items == []
expect many({ ..d, page: 3 }).total == 30
expect many({ ..d, page: 999 }).total == 30

# S-29: the result says the page that it shows.
expect many({ ..d, page: 2 }).page == 2

# ---- S-30: packages that are not listed ----

# S-30: a Gone package (`zed/json`) and a moved one (`moved/json`) are not in the items and not in the counts, also when the name is the query.
expect keys_of(run("zed/json")) == []
expect keys_of(run("moved/json")) == []
expect run("zed").counts == { all: 0, pkgs: 0, plats: 0, tools: 0 }

# ---- S-31: the same answer ----

# S-31: the same catalogue and the same query give the same result.
expect run("json") == run("json")

# ---- R-MD8, S-64 (slice 312b): tag, description, module ----

# S-64 (R-MD8): the order of the ranks, best first: name (S-23 1 to 3), tag (the whole tag is the word), description (a word of the description has the text inside), exposed module (prefix). All compare with no letter case. The catalogue is hand-made. `published_at` goes the other way, so that only the rank can give the order.
text = |p, description, tags| Fx.with_text(p, { description, tags, license: Err(Missing) })

about_cat = {
	entries: [
		Fx.pkg_of({ name: "acme/sql", kind: Package, published_at: 100, modules: [] }),
		text(Fx.pkg_of({ name: "bob/store", kind: Package, published_at: 200, modules: [] }), Err(Missing), ["sql", "db"]),
		text(Fx.pkg_of({ name: "bob/store2", kind: Package, published_at: 250, modules: [] }), Err(Missing), ["sql"]),
		text(Fx.pkg_of({ name: "cat/lib", kind: Package, published_at: 300, modules: [] }), Ok("Migrations for a SQLite database"), []),
		Fx.pkg_of({ name: "dan/tools", kind: Package, published_at: 400, modules: ["SqlMigration"] }),
		text(Fx.pkg_of({ name: "eve/other", kind: Package, published_at: 500, modules: [] }), Ok("Nothing here"), ["sqlite"]),
		text(Fx.pkg_of({ name: "fay/upper", kind: Package, published_at: 600, modules: [] }), Err(Missing), ["SQL"]),
		text(Fx.pkg_of({ name: "gus/tool", kind: Package, published_at: 700, modules: [] }), Ok("A JSON PARSER"), []),
		text(Fx.pkg_of({ name: "hal/both", kind: Package, published_at: 50, modules: ["Sql"] }), Ok("SQL helpers"), []),
	],
}

about_run = |q| Search.run(about_cat, { ..d, q })

about_keys = |q| keys_of(about_run(q))

# R-MD8, S-66: name, then a module named exactly as the word together with a tag or a description (`hal/both`), then tag (the name order inside a rank, S-80), then description, then module. `eve/other` has the tag `sqlite`, not `sql`, so it has no match.
expect about_keys("sql") == ["acme/sql", "hal/both", "bob/store", "bob/store2", "fay/upper", "cat/lib", "dan/tools"]

# R-MD8: no letter case, in the query and in the texts (the tag `SQL`, the description `A JSON PARSER`).
expect about_keys("SQL") == about_keys("sql")
expect about_keys("Parser") == ["gus/tool"]
expect about_keys("pArSeR") == ["gus/tool"]

# R-MD8: a tag matches only as a whole: `sq` is not the tag `sql`. The name, the description and the module still match by their own rules.
expect about_keys("sq") == ["acme/sql", "hal/both", "cat/lib", "dan/tools"]
expect about_keys("db") == ["bob/store"]
expect about_keys("sqlit") == ["cat/lib"]

# R-MD8: a word of the description has the text inside (not only at the start): `igrat` is in `Migrations`. The module `SqlMigration` is a prefix match only, so `igrat` does not find `dan/tools`.
expect about_keys("igrat") == ["cat/lib"]

# R-MD8: the tag of a package is found by the word. The tag `sqlite` is the whole tag.
expect about_keys("sqlite") == ["eve/other", "cat/lib"]

# R-MD8: the worst word gives the rank (S-24). `sql` is a tag (4) and `store` is a name (1 or 2): rank 5, and inside the rank the name order (S-80).
expect about_keys("sql store") == ["bob/store", "bob/store2"]

# R-MD8: all words must match (S-22). `sql` and `database` are both in the description of `cat/lib` only.
expect about_keys("sql database") == ["cat/lib"]
expect about_keys("sql nothingmatches") == []

# R-MD8: a text of the description does not give a name rank: the same word as a name part stays rank 1 to 3 (the ranking of names does not change).
expect about_keys("sql").first() == Ok("acme/sql")
expect about_keys("lib") == ["cat/lib"]

# R-MD8: the counts and the kind filter see the new matches (S-28).
expect about_run("sql").counts == { all: 7, pkgs: 7, plats: 0, tools: 0 }

# R-MD8: a package with no text gets no new match: the old catalogue of the tests gives the same result for a query that no text has.
expect about_keys("zzz") == []

# ---- S-66: a module named exactly as the word ----

# S-66: the ranks after the name: 4 a module is equal to the word, and a tag or the description matches too; 5 tag; 6 description; 7 a module is equal to the word; 8 a module name starts with the word.
# The packages of one repository share its description and its tags, so the module says which package is meant: `kit/squeal` before `basic-cli` and `session` of the same repository, which are newer here.
# Each rank has one package or more, and `published_at` goes the other way.
squeal_about = "A SQL query builder: PostgreSQL and SQLite"

module_cat = {
	entries: [
		Fx.pkg_of({ name: "acme/roc-sql", kind: Package, published_at: 100, modules: [] }),
		text(Fx.pkg_of({ name: "kim/pg", kind: Package, published_at: 150, modules: ["Pg", "Sql"] }), Ok("PostgreSQL client"), []),
		text(Fx.pkg_of({ name: "kim/tagged", kind: Package, published_at: 160, modules: ["SQL"] }), Err(Missing), ["sql"]),
		text(Fx.pkg_of({ name: "owl/kit/squeal", kind: Package, published_at: 200, modules: ["Sql", "Sqlite"] }), Ok(squeal_about), []),
		text(Fx.pkg_of({ name: "lee/tag", kind: Package, published_at: 250, modules: ["Sqlite"] }), Err(Missing), ["sql"]),
		text(Fx.pkg_of({ name: "owl/kit/basic-cli", kind: Package, published_at: 300, modules: ["Cmd", "SqliteCli"] }), Ok(squeal_about), []),
		text(Fx.pkg_of({ name: "owl/kit/session", kind: Package, published_at: 310, modules: ["Session"] }), Ok(squeal_about), []),
		text(Fx.pkg_of({ name: "max/workers", kind: Platform, published_at: 400, modules: ["Http", "Sql"] }), Ok("A platform for workers"), ["wasm"]),
		text(Fx.pkg_of({ name: "ned/basic-cli", kind: Platform, published_at: 500, modules: ["Http", "Sqlite"] }), Ok("A basic platform"), []),
	],
}

module_keys = |q| keys_of(Search.run(module_cat, { ..d, q }))

# S-66: all ranks in one list: name; module with a text (the main packages first, in the name order, then the prefixed one, S-25); tag; description; module alone; module prefix.
expect module_keys("sql") == ["acme/roc-sql", "kim/pg", "kim/tagged", "owl/kit/squeal", "lee/tag", "owl/kit/basic-cli", "owl/kit/session", "max/workers", "ned/basic-cli"]

# S-66: no letter case, in the query and in the module name (`SQL` of `kim/tagged`).
expect module_keys("SQL") == module_keys("sql")

# S-66: a module name that only starts with the word does not lift a package: for `sqlit`, the 3 packages of the repository are equal (the description has the text), in the name order of the shown part.
expect module_keys("sqlit") == ["owl/kit/basic-cli", "owl/kit/session", "owl/kit/squeal", "ned/basic-cli", "lee/tag"]

# S-66: the whole word `sqlite` is a module of `owl/kit/squeal`, and its description has it: it is before its siblings.
expect module_keys("sqlite") == ["owl/kit/squeal", "owl/kit/basic-cli", "owl/kit/session", "ned/basic-cli", "lee/tag"]

# S-66: `http` is only a module here (no tag, no description has it): rank 7 for both, in the name order (`basic-cli` before `workers`).
expect module_keys("http") == ["ned/basic-cli", "max/workers"]

# S-66, S-24: the worst word still gives the rank. `sql` is 4 and `owl` is a name for the 3 packages of `owl/kit`: the order is by `sql`.
expect module_keys("owl sql") == ["owl/kit/squeal", "owl/kit/basic-cli", "owl/kit/session"]

# S-66: the rank changes only the order for Popular and Relevance. Newest is by date, and the counts are the same.
expect keys_of(Search.run(module_cat, { ..d, q: "sql", sort: Newest })).first() == Ok("ned/basic-cli")
expect Search.run(module_cat, { ..d, q: "sql" }).counts == { all: 9, pkgs: 7, plats: 2, tools: 0 }

# ---- slice 321: the rating in the orders (S-25, S-27, S-78) ----

with_ratings : Catalog.Package, List({ provider : Str, count : U64 }) -> Catalog.Package
with_ratings = |p, ratings| { ..p, meta: { ..p.meta, ratings } }

stars : Catalog.Package, U64 -> Catalog.Package
stars = |p, count| with_ratings(p, [{ provider: "github", count }])

pk = |name, published_at| Fx.pkg_of({ name, kind: Package, published_at, modules: [] })

keys_in = |entries, query| keys_of(Search.run({ entries: entries }, query))

pkm = |name, published_at, modules| Fx.pkg_of({ name, kind: Package, published_at, modules })

pop = |q| { ..d, q }

rel = |q| { ..d, q, sort: Relevance }

# S-25, S-81: inside group 1 the rating is first, before the rank: `a/x-http` (rank 3, the name has the word inside) with 9000 stars is before `c/http` (rank 1) with 0.
expect keys_in([stars(pk("a/x-http", 30), 9000), stars(pk("b/httpd", 20), 5000), pk("c/http", 10)], pop("http")) == ["a/x-http", "b/httpd", "c/http"]

# S-27: Relevance does not use the rating: the same packages by rank.
expect keys_in([stars(pk("a/x-http", 30), 9000), stars(pk("b/httpd", 20), 5000), pk("c/http", 10)], rel("http")) == ["c/http", "b/httpd", "a/x-http"]

# S-81: a group-1 package with 0 stars (a tag, rank 5) is before a group-2 package with 128 stars (the description, rank 6).
expect keys_in([text(stars(pk("x/basic-webserver", 10), 128), Ok("A webserver with SQL"), []), text(pk("y/pg", 20), Err(Missing), ["sql"])], pop("sql")) == ["y/pg", "x/basic-webserver"]

# S-81: rank 7 (a module equal to the word only) is in group 2 with the description: there the rating decides. Relevance keeps the rank.
expect keys_in([stars(pkm("m/mod", 10, ["Sql"]), 50), text(stars(pk("n/text", 20), 3), Ok("SQL tools"), [])], pop("sql")) == ["m/mod", "n/text"]
expect keys_in([stars(pkm("m/mod", 10, ["Sql"]), 50), text(stars(pk("n/text", 20), 3), Ok("SQL tools"), [])], rel("sql")) == ["n/text", "m/mod"]

# S-81: group 3 (rank 8, a module name only starts with the word) with many stars is after group 2 with 1 star (as `roc-ray` for `sql` on live data).
expect keys_in([stars(pkm("r/roc-ray", 10, ["Sqlish"]), 87), text(stars(pk("s/store", 20), 1), Ok("Data in SQL"), [])], pop("sql")) == ["s/store", "r/roc-ray"]

# S-25: all 3 groups together; each group by the rating.
expect keys_in(
	[
		stars(pkm("g3/high", 1, ["Sqlish"]), 900),
		stars(pkm("g3/low", 2, ["Sqlite"]), 1),
		text(stars(pk("g2/high", 3), 500), Ok("sql"), []),
		stars(pkm("g2/low", 4, ["Sql"]), 2),
		text(stars(pk("g1/tag", 5), 0), Err(Missing), ["sql"]),
		stars(pk("g1/sql", 6), 10),
	],
	pop("sql"),
) == ["g1/sql", "g1/tag", "g2/high", "g2/low", "g3/high", "g3/low"]

# S-25: the same rating: the rank, then the main package, then the name order (not the date).
expect keys_in([stars(pk("t/b", 10), 7), stars(pk("t/a", 10), 7), stars(pk("t/c", 20), 7)], pop("t/")) == ["t/a", "t/b", "t/c"]
expect keys_in([stars(pk("x/http-b", 30), 7), stars(pk("z/http", 10), 7), stars(pk("y/http-a", 20), 7)], pop("http")) == ["z/http", "y/http-a", "x/http-b"]

# S-25: the same rating and rank: the main package before a prefixed package. The prefixed packages of one repository have the rating of the repository (S-67).
expect keys_in([stars(pk("big/kit/engine", 40), 900), stars(pk("big/kit", 30), 900), stars(pk("sma/kit", 20), 1), stars(pk("mid/kit/engine", 50), 20)], pop("kit")) == ["big/kit", "big/kit/engine", "mid/kit/engine", "sma/kit"]

# S-27: Relevance: the main packages first (all rank 1 here), then the name order; the stars do not count.
expect keys_in([stars(pk("big/kit/engine", 40), 900), stars(pk("big/kit", 30), 900), stars(pk("sma/kit", 20), 1), stars(pk("mid/kit/engine", 50), 20)], rel("kit")) == ["big/kit", "sma/kit", "big/kit/engine", "mid/kit/engine"]

# S-25: no rating is as 0: `t/none` and `t/zero` are then in the name order.
expect keys_in([pk("t/zero", 50), stars(pk("t/none", 40), 0), stars(pk("t/few", 30), 2), stars(pk("t/many", 10), 128)], pop("t/")) == ["t/many", "t/few", "t/none", "t/zero"]

# S-78, S-25: the number is the sum of the providers: 6 and 5 are more than 10 of one.
expect keys_in([stars(pk("t/one", 20), 10), with_ratings(pk("t/two", 10), [{ provider: "github", count: 6 }, { provider: "other", count: 5 }])], pop("t/")) == ["t/two", "t/one"]

# The decision of the user: the rating does not change Newest, with a text and with no text.
expect keys_in([stars(pk("t/old", 10), 900), pk("t/new", 20)], { ..d, q: "t/", sort: Newest }) == ["t/new", "t/old"]
expect keys_in([stars(pk("t/old", 10), 900), pk("t/new", 20)], { ..d, sort: Newest }) == ["t/new", "t/old"]

# S-26: no search text: Popular is the rating high to low, then the name order (the main package is not lifted: `d/kit/app` with 3 stars is before `e/ansi` with none).
expect keys_in([pk("e/ansi", 5), stars(pk("d/kit/app", 4), 3), stars(pk("d/kit", 3), 3), stars(pk("c/roc-zip", 2), 999), pk("b/roc-json", 1)], { ..d, q: "" }) == ["c/roc-zip", "d/kit", "d/kit/app", "e/ansi", "b/roc-json"]

# S-26: no search text, the same rating: the name order only. A prefixed package (`a/ansi/app`) is before the main package of another repository (`b/zip`): no rank and no "main first" step.
expect keys_in([pk("b/zip", 1), pk("a/ansi/app", 2)], { ..d, q: "" }) == ["a/ansi/app", "b/zip"]
expect keys_in([pk("b/zip", 1), pk("a/ansi/app", 2)], { ..d, sort: Relevance }) == ["a/ansi/app", "b/zip"]

# S-26: no search text: Relevance is the name order, the stars do not count.
expect keys_in([pk("e/ansi", 5), stars(pk("d/kit/app", 4), 3), stars(pk("d/kit", 3), 3), stars(pk("c/roc-zip", 2), 999), pk("b/roc-json", 1)], { ..d, sort: Relevance }) == ["e/ansi", "b/roc-json", "d/kit", "d/kit/app", "c/roc-zip"]

# S-26, S-80: the same name of 3 owners with no text: Popular by the rating, Relevance by the key.
expect keys_in([pk("amy/roc-json", 1), stars(pk("bob/roc-json", 2), 4), stars(pk("cat/roc-json", 3), 30)], { ..d, q: "" }) == ["cat/roc-json", "bob/roc-json", "amy/roc-json"]
expect keys_in([pk("amy/roc-json", 1), stars(pk("bob/roc-json", 2), 4), stars(pk("cat/roc-json", 3), 30)], { ..d, sort: Relevance }) == ["amy/roc-json", "bob/roc-json", "cat/roc-json"]

# S-80: the name has no letter case; the same name: the key.
expect keys_in([pk("bob/Roc-JSON", 2), pk("amy/roc-json", 1)], { ..d, sort: Relevance }) == ["amy/roc-json", "bob/roc-json"]

# S-80 (Q-321-2): `json` and `roc-json` are side by side, the full repo decides (`json` before `roc-json`).
expect keys_in([pk("amy/roc-json", 1), pk("bob/json", 2), pk("cat/roc-jpeg", 3), pk("dan/kafka", 4)], { ..d, sort: Relevance }) == ["cat/roc-jpeg", "bob/json", "amy/roc-json", "dan/kafka"]

# S-80: a prefixed package has the name repo and shown part. It comes after the main package, and before a longer repo name (the parts are compared one after the other, not as one text with a `/`).
expect keys_in([pk("amy/kit-x", 1), pk("bob/kit/web", 2), pk("cat/kit/web", 3), pk("dan/kit", 4), pk("bob/kit/app", 2)], { ..d, sort: Relevance }) == ["dan/kit", "bob/kit/app", "bob/kit/web", "cat/kit/web", "amy/kit-x"]

# S-20, S-27: an old link `sort=name` gives the Relevance order.
expect keys_in([stars(pk("a/x-http", 30), 9000), pk("c/http", 10)], { ..d, q: "http", sort: Search.parse([("sort", "name")]).sort }) == ["c/http", "a/x-http"]
