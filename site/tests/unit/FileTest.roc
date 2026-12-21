import records.About
import lib.Catalog
import lib.Search
import Fx

FileTest :: [].{}

# Site tests of slice 322b (docs/slices/322-example-and-module-docs.md, rules S-82 to S-84, S-64 changed; Registry R-MD1, R-MD4, Design Q728 (2)):
# the fields of `package.toml` in the catalogue, and the join with the GitHub fields. All are proposals of the slice file.
# Not tested (a question): the links derived from the GitHub `homepage` (Q-322-1).
# Red now: `Catalog.apply_files` and `Catalog.file_of` are `crash "todo"`, and the JSON form does not keep `about`.

facts : Catalog.Facts
facts = { kind: Package, exposed: ["Sqlite"], target_names: [], size: 0, deps: [], about: Catalog.no_file, derived: Unchecked }

ver : Str, Str, Catalog.State -> Catalog.Version
ver = |version, hash, state| { version, hash, published_at: 10, state, facts: Ok(facts) }

# A package with versions (high to low, S-10) and the GitHub texts of `apply_about`.
pkg : Str, List(Catalog.Version), Str -> Catalog.Package
pkg = |name, versions, newest| {
	p = Fx.pkg_of({ name, kind: Package, published_at: 10, modules: ["Sqlite"] })
	Fx.with_text({ ..p, versions, newest: Ok(newest) }, { description: Ok("Repo text"), tags: ["database"], license: Ok("MIT") })
}

sql = pkg("acme/sql", [ver("1.1.0", "h2", Ok), ver("1.0.0", "h1", Ok)], "1.1.0")

core : About.File
core = { description: Ok("Typed SQL query builder"), tags: ["postgresql", "sqlite"], license: Ok("UPL-1.0"), docs: Ok("https://a.org/docs/"), example: Ok("```roc\nx = 1\n```"), module_docs: Ok("https://a.org/{version}/{module}/") }

old_core : About.File
old_core = { ..Catalog.no_file, description: Ok("Old text") }

get : Catalog.Data, Str -> Catalog.Package
get = |data, name| Fx.get(data, name)

about_at : Catalog.Package, Str -> Try(About.File, [NoFacts])
about_at = |p, hash| match p.versions.find_first(|v| v.hash == hash) {
	Ok(v) => v.facts.map_ok(|f| f.about).map_err(|_| NoFacts)
	Err(_) => Err(NoFacts)
}

# ---- S-82: `apply_files` keeps the `about` of each fetched hash in its facts ----

# S-82: the hash that is in the list gets its `about`; another version keeps none.
expect {
	p = get(Catalog.apply_files({ entries: [sql] }, [{ hash: "h2", about: core }]), "acme/sql")
	about_at(p, "h2") == Ok(core) and about_at(p, "h1") == Ok(Catalog.no_file)
}

# S-82, R-MD3: the `about` of a hash never changes, so a later run with no file for it keeps it (the cron does not fetch a hash again).
expect {
	once = Catalog.apply_files({ entries: [sql] }, [{ hash: "h2", about: core }])
	about_at(get(Catalog.apply_files(once, []), "acme/sql"), "h2") == Ok(core)
}

# S-82: a version with no facts (S-11) gets no facts from a file.
expect {
	p = pkg("acme/sql", [{ version: "1.0.0", hash: "h1", published_at: 10, state: Ok, facts: Err(Missing) }], "1.0.0")
	about_at(get(Catalog.apply_files({ entries: [p] }, [{ hash: "h1", about: core }]), "acme/sql"), "h1") == Err(NoFacts)
}

# S-82: no package is added or dropped, and a hash that no version has changes nothing.
expect Fx.names(Catalog.apply_files({ entries: [sql] }, [{ hash: "zz", about: core }])) == ["acme/sql"]
expect Catalog.apply_files({ entries: [] }, [{ hash: "h1", about: core }]) == { entries: [] }

# ---- S-84: `file_of` is the `about` of the version that the page shows (R-MD4) ----

expect Catalog.file_of(get(Catalog.apply_files({ entries: [sql] }, [{ hash: "h2", about: core }, { hash: "h1", about: old_core }]), "acme/sql")) == core

# S-84, R-MD4: the newest version is yanked: the page shows 1.0.0, and its file.
expect {
	p = pkg("acme/sql", [ver("1.1.0", "h2", Yanked("bad")), ver("1.0.0", "h1", Ok)], "1.0.0")
	Catalog.file_of(get(Catalog.apply_files({ entries: [p] }, [{ hash: "h2", about: core }, { hash: "h1", about: old_core }]), "acme/sql")) == old_core
}

# S-84, S-6: a package that is gone shows its highest version, and its file.
expect {
	p = { ..pkg("acme/sql", [ver("1.1.0", "h2", Yanked("bad")), ver("1.0.0", "h1", Withdrawn("x"))], "1.0.0"), newest: Err(Gone) }
	Catalog.file_of(get(Catalog.apply_files({ entries: [p] }, [{ hash: "h2", about: core }, { hash: "h1", about: old_core }]), "acme/sql")) == core
}

# S-84: no version, or no file: `no_file`.
expect Catalog.file_of(pkg("acme/sql", [], "1.0.0")) == Catalog.no_file
expect Catalog.file_of(sql) == Catalog.no_file

# ---- S-83, R-MD1, Design Q728 (2): the join, field by field: the file first, then GitHub ----

meta_after : List({ hash : Str, about : About.File }) -> Catalog.Meta
meta_after = |files| get(Catalog.apply_files({ entries: [sql] }, files), "acme/sql").meta

# S-83: all 3 fields from the file.
expect {
	m = meta_after([{ hash: "h2", about: core }])
	(m.description, m.tags, m.license) == (Ok("Typed SQL query builder"), ["postgresql", "sqlite"], Ok("UPL-1.0"))
}

# S-83: each field on its own. A field that the file does not give comes from GitHub. An empty `tags` is no value (Q728 (2)).
expect {
	m = meta_after([{ hash: "h2", about: { ..Catalog.no_file, description: Ok("Pkg text") } }])
	(m.description, m.tags, m.license) == (Ok("Pkg text"), ["database"], Ok("MIT"))
}
expect {
	m = meta_after([{ hash: "h2", about: { ..Catalog.no_file, tags: ["postgresql"], license: Ok("UPL-1.0") } }])
	(m.description, m.tags, m.license) == (Ok("Repo text"), ["postgresql"], Ok("UPL-1.0"))
}

# S-83: no file: the GitHub texts as they are. The other fields of `meta` (readme, ratings) do not change.
expect meta_after([]) == sql.meta
expect {
	rated = { ..sql, meta: { ..sql.meta, ratings: [{ provider: "github", count: 12 }], readme: Ok("R") } }
	m = get(Catalog.apply_files({ entries: [rated] }, [{ hash: "h2", about: core }]), "acme/sql").meta
	m.ratings == [{ provider: "github", count: 12 }] and m.readme == Ok("R")
}

# S-83, R-MD4: the file of the shown version, not of a newer yanked one.
expect {
	p = pkg("acme/sql", [ver("1.1.0", "h2", Yanked("bad")), ver("1.0.0", "h1", Ok)], "1.0.0")
	get(Catalog.apply_files({ entries: [p] }, [{ hash: "h2", about: core }, { hash: "h1", about: old_core }]), "acme/sql").meta.description == Ok("Old text")
}

# S-83, R-MD3: 2 packages of one repository: each has its own file; a package with no file keeps the GitHub texts.
cli = pkg("acme/sql/cli", [ver("1.1.0", "c2", Ok)], "1.1.0")

# A function, not a constant: a constant is computed at compile time, and the stub would stop the build.
two : () -> Catalog.Data
two = || Catalog.apply_files({ entries: [sql, cli] }, [{ hash: "h2", about: core }])

expect get(two(), "acme/sql").meta.tags == ["postgresql", "sqlite"]
expect get(two(), "acme/sql/cli").meta.tags == ["database"] and get(two(), "acme/sql/cli").meta.description == Ok("Repo text")

# S-83: a second run gives the same catalogue (the cron runs it each 5 minutes on the catalogue of the last run).
expect Catalog.apply_files(two(), []) == two()

# S-83, S-61: the order of the cron. `apply_about` gives the GitHub texts again, then `apply_files` joins. A failed `GET /v1/repos` keeps the joined texts.
expect {
	item = { name: "acme/sql", description: Ok("New repo text"), tags: ["db"], license: Ok("MIT"), ratings: [], homepage: Err(None) }
	after = Catalog.apply_files(Catalog.apply_about(two(), Ok([item])), [])
	failed = Catalog.apply_files(Catalog.apply_about(two(), Err(Failed)), [])
	get(after, "acme/sql").meta.tags == ["postgresql", "sqlite"]
		and get(after, "acme/sql/cli").meta.tags == ["db"]
		and get(after, "acme/sql/cli").meta.description == Ok("New repo text")
		and failed == two()
}

# ---- S-64 (changed): the search uses the tags and the description of each package, after the join ----

keys_in = |data, q| Search.run(data, { ..Search.default_query, q }).items.map(|p| p.key)

# S-64: a tag of the file finds only its package. A GitHub tag that the file replaced does not find it.
expect keys_in(two(), "postgresql") == ["acme/sql"]
expect keys_in(two(), "database") == ["acme/sql/cli"]

# S-64: the description of the file finds its package.
expect {
	data = Catalog.apply_files({ entries: [sql, cli] }, [{ hash: "c2", about: { ..Catalog.no_file, description: Ok("Queries from a terminal app") } }])
	Search.run(data, { ..Search.default_query, q: "terminal" }).items.map(|p| p.key) == ["acme/sql/cli"]
}

# ---- S-82: the JSON form of the catalogue keeps `about`; an old text has none ----

expect {
	data = Catalog.apply_files({ entries: [sql] }, [{ hash: "h2", about: core }])
	Catalog.from_json(Catalog.to_json(data)) == Ok(data)
}

# S-82, S-63: a catalogue text of before slice 322 (facts with no `about`) is read with `no_file`, never as a bad page.
old_text = "{\"schema\":1,\"entries\":[{\"key\":\"a/b\",\"name\":\"a/b\",\"owner\":\"a\",\"repo\":\"b\",\"shown\":[],\"prefix\":\"\",\"kind\":\"package\",\"newest\":[\"1.0.0\"],\"moved\":[],\"published_at\":10,\"modules\":[\"M\"],\"target_names\":[],\"size\":0,\"siblings\":[],\"versions\":[{\"version\":\"1.0.0\",\"hash\":\"h1\",\"published_at\":10,\"state\":\"ok\",\"reason\":\"\",\"facts\":[{\"kind\":\"package\",\"exposed\":[\"M\"],\"target_names\":[],\"size\":0,\"deps\":[]}]}],\"description\":[],\"tags\":[],\"readme\":[],\"examples\":[],\"license\":[],\"ratings\":[]}]}"

expect Catalog.from_json(old_text).map_ok(|d| d.entries.map(|p| about_at(p, "h1"))) == Ok([Ok(Catalog.no_file)])
