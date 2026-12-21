import records.About
import lib.Catalog
import lib.Docs
import Fx

DocsCatalogTest :: [].{}

# Site tests of slice 322b (docs/slices/322-example-and-module-docs.md, rule S-88; Design Q730 (1)): the derived module links in the catalogue.
# Red now: `Catalog.homes_of`, `Catalog.docs_due` and `Catalog.apply_docs` are `crash "todo"`, and the JSON form does not keep `derived`.

home = "https://roc-lang.github.io/basic-cli/"

item : Str, Try(Str, [None]) -> About.Item
item = |name, homepage| { name, description: Err(None), tags: [], license: Err(None), ratings: [], homepage }

facts : List(Str), Docs.Derived -> Catalog.Facts
facts = |exposed, derived| { kind: Platform, exposed, target_names: [], size: 0, deps: [], about: Catalog.no_file, derived }

ver : Str, Str, Catalog.State, Catalog.Facts -> Catalog.Version
ver = |version, hash, state, f| { version, hash, published_at: 10, state, facts: Ok(f) }

pkg : Str, List(Catalog.Version), Str -> Catalog.Package
pkg = |name, versions, newest| {
	p = Fx.pkg_of({ name, kind: Platform, published_at: 10, modules: ["Random"] })
	{ ..p, versions, newest: Ok(newest) }
}

cli = pkg("roc-lang/basic-cli", [ver("0.30.0", "h3", Yanked("bad"), facts(["Random"], Unchecked)), ver("0.29.0", "h2", Ok, facts(["Random", "Stdout"], Unchecked))], "0.29.0")

homes = Dict.empty().insert("roc-lang/basic-cli", home)

probes_029 = [
	{ template: "${home}{version}/{module}/", page: "${home}0.29.0/Random/", control: "${home}0.29.0/TalonNoSuchModule0/" },
	{ template: "${home}{module}/", page: "${home}Random/", control: "${home}TalonNoSuchModule0/" },
]

# ---- homes_of ----

# S-88: the key is `owner/repo` in lower case. No homepage, or one that H1 refuses: not in the dict. The value is checked again (H1 adds the `/`).
expect {
	got = Catalog.homes_of([item("Roc-Lang/Basic-Cli", Ok("https://roc-lang.github.io/basic-cli")), item("acme/none", Err(None)), item("acme/http", Ok("http://a.org/"))])
	got.to_list() == [("roc-lang/basic-cli", home)]
}

# ---- docs_due ----

# S-88: the shown version (0.29.0, not the yanked 0.30.0), its first exposed module, and the probes of the homepage.
expect Catalog.docs_due({ entries: [cli] }, homes, 0) == [{ hash: "h2", homepage: home, probes: probes_029 }]

# S-88: no homepage for the repository: no check.
expect Catalog.docs_due({ entries: [cli] }, Dict.empty(), 0) == []

# S-88: a prefixed package (`owner/repo/engine`) uses the homepage of its repository.
expect {
	engine = pkg("roc-lang/basic-cli/engine", [ver("0.29.0", "e2", Ok, facts(["Random"], Unchecked))], "0.29.0")
	Catalog.docs_due({ entries: [engine] }, homes, 0).map(|d| d.hash) == ["e2"]
}

# S-88, Design Q730 (1): the file has a valid `module_docs`: the key wins, no check.
expect {
	keyed = { ..facts(["Random"], Unchecked), about: { ..Catalog.no_file, module_docs: Ok("https://a.org/{module}/") } }
	Catalog.docs_due({ entries: [pkg("roc-lang/basic-cli", [ver("0.29.0", "h2", Ok, keyed)], "0.29.0")] }, homes, 0) == []
}

# S-88: not due (found for this homepage less than 7 days ago, or absent and checked less than 24 h ago): no check. Due again after 24 h.
expect {
	at = |derived| { entries: [pkg("roc-lang/basic-cli", [ver("0.29.0", "h2", Ok, facts(["Random"], derived))], "0.29.0")] }
	absent = Absent({ homepage: home, at: 1000 })
	Catalog.docs_due(at(Found({ homepage: home, template: "${home}{module}/", at: 1 })), homes, 5) == []
		and Catalog.docs_due(at(absent), homes, 1000 + Docs.retry_after_ms - 1) == []
		and Catalog.docs_due(at(absent), homes, 1000 + Docs.retry_after_ms).map(|d| d.hash) == ["h2"]
}

# S-88, Q-322-4: a found link is checked again after 7 days.
expect {
	found = Found({ homepage: home, template: "${home}{module}/", at: 1000 })
	data = { entries: [pkg("roc-lang/basic-cli", [ver("0.29.0", "h2", Ok, facts(["Random"], found))], "0.29.0")] }
	Catalog.docs_due(data, homes, 1000 + Docs.recheck_found_ms - 1) == [] and Catalog.docs_due(data, homes, 1000 + Docs.recheck_found_ms).map(|d| d.hash) == ["h2"]
}

# S-88: no exposed module, or no facts: no check.
expect Catalog.docs_due({ entries: [pkg("roc-lang/basic-cli", [ver("0.29.0", "h2", Ok, facts([], Unchecked))], "0.29.0")] }, homes, 0) == []
expect Catalog.docs_due({ entries: [pkg("roc-lang/basic-cli", [{ version: "0.29.0", hash: "h2", published_at: 10, state: Ok, facts: Err(Missing) }], "0.29.0")] }, homes, 0) == []

# S-88: at most `Docs.run_limit` items, in the order of the catalogue.
expect {
	many = List.repeat(0.U64, Docs.run_limit + 3).map_with_index(
		|_, i| pkg("roc-lang/basic-cli/p${i.to_str()}", [ver("1.0.0", "x${i.to_str()}", Ok, facts(["Random"], Unchecked))], "1.0.0"),
	)
	got = Catalog.docs_due({ entries: many }, homes, 0)
	got.len() == Docs.run_limit and got.first().map_ok(|d| d.hash) == Ok("x0")
}

# ---- apply_docs ----

derived_at : Catalog.Data, Str -> Try(Docs.Derived, [NoFacts])
derived_at = |data, hash| {
	found = data.entries.join_map(|p| p.versions).keep_if(|v| v.hash == hash)
	match found {
		[v, ..] => v.facts.map_ok(|f| f.derived).map_err(|_| NoFacts)
		_ => Err(NoFacts)
	}
}

result = Found({ homepage: home, template: "${home}{version}/{module}/", at: 1 })

# S-88: the hash gets its result; another version keeps its own.
expect {
	data = Catalog.apply_docs({ entries: [cli] }, [{ hash: "h2", derived: result }])
	derived_at(data, "h2") == Ok(result) and derived_at(data, "h3") == Ok(Unchecked)
}

# S-88: a hash that no version has changes nothing. No package is added or dropped.
expect Catalog.apply_docs({ entries: [cli] }, [{ hash: "zz", derived: result }]) == { entries: [cli] }

# S-88: the about of the file stays.
expect {
	keyed = pkg("roc-lang/basic-cli", [ver("0.29.0", "h2", Ok, { ..facts(["Random"], Unchecked), about: { ..Catalog.no_file, description: Ok("D") } })], "0.29.0")
	data = Catalog.apply_docs({ entries: [keyed] }, [{ hash: "h2", derived: result }])
	Catalog.file_of(Fx.get(data, "roc-lang/basic-cli")).description == Ok("D")
}

# ---- the JSON form ----

# S-88: each form of `derived` survives the catalogue JSON.
expect {
	data = { entries: [pkg("roc-lang/basic-cli", [ver("0.30.0", "h3", Ok, facts(["Random"], Absent({ homepage: home, at: 77 }))), ver("0.29.0", "h2", Ok, facts(["Random"], result))], "0.30.0")] }
	Catalog.from_json(Catalog.to_json(data)) == Ok(data)
}

# S-88, S-63: a catalogue text of before slice 322 (facts with no `derived`) is read with `Unchecked`.
old_text = "{\"schema\":1,\"entries\":[{\"key\":\"a/b\",\"name\":\"a/b\",\"owner\":\"a\",\"repo\":\"b\",\"shown\":[],\"prefix\":\"\",\"kind\":\"package\",\"newest\":[\"1.0.0\"],\"moved\":[],\"published_at\":10,\"modules\":[\"M\"],\"target_names\":[],\"size\":0,\"siblings\":[],\"versions\":[{\"version\":\"1.0.0\",\"hash\":\"h1\",\"published_at\":10,\"state\":\"ok\",\"reason\":\"\",\"facts\":[{\"kind\":\"package\",\"exposed\":[\"M\"],\"target_names\":[],\"size\":0,\"deps\":[]}]}],\"description\":[],\"tags\":[],\"readme\":[],\"examples\":[],\"license\":[],\"ratings\":[]}]}"

expect Catalog.from_json(old_text).map_ok(|d| derived_at(d, "h1")) == Ok(Ok(Unchecked))
