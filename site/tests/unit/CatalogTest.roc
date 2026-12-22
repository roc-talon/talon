import lib.Catalog
import records.About
import records.Release
import records.DerivedName
import Fx
import RealRows

CatalogTest :: [].{}

# Tests of site/lib/Catalog.roc: rules S-1 to S-19. Fixtures: real rows of the registry, cut down (RealRows.roc). W0, all pure.

bp = "lukewilliamboswell/roc-blueprint"

sig = "lukewilliamboswell/roc-signals"

# ---- S-1: one package for one name ----

# S-1: the 28 real rows are 11 packages, sorted by key in bytes. Three URL forms of roc-blueprint (`{v}`, `ir-{v}`, `core-{v}`) are one package, the file prefixes are other packages.
expect Fx.names(Fx.built) == [
	"Karakatiza666/roc-semver",
	"${bp}",
	"${bp}/blueprint-core",
	"${bp}/blueprint-sbom",
	"lukewilliamboswell/roc-fuzz",
	"${sig}",
	"${sig}/engine",
	"${sig}/signals",
	"lukewilliamboswell/roc-star",
	"roc-lang/basic-cli",
	"roc-lang/path",
]

# S-1: the 5 releases of the bare roc-blueprint (3 URL forms, 4 series) are in one list, high to low. 0.2.0 is there twice (two forms).
expect Fx.versions_of(Fx.in_built(bp)) == ["0.15.0", "0.14.1", "0.4.0", "0.2.0", "0.2.0"]

# S-1: the name keeps the case of the GitHub URL in the group, the key is lower case.
expect Fx.in_built("karakatiza666/roc-semver").name == "Karakatiza666/roc-semver"
expect Fx.in_built("karakatiza666/roc-semver").key == "karakatiza666/roc-semver"
expect Fx.in_built("karakatiza666/roc-semver").owner == "Karakatiza666"

# S-1: `find` ignores ASCII case, also in the shown part. An unknown name is `NotFound`.
expect Catalog.find(Fx.built, "KARAKATIZA666/Roc-Semver").map_ok(|p| p.key) == Ok("karakatiza666/roc-semver")
expect Catalog.find(Fx.built, "${sig}/ENGINE").map_ok(|p| p.key) == Ok("${sig}/engine")
expect Catalog.find(Fx.built, "nobody/nothing").map_ok(|p| p.key) == Err(NotFound)

# S-1: the order of the input rows does not change the catalogue.
expect Catalog.build({ old: Catalog.empty, releases: RealRows.releases.rev(), repos: Fx.repos, fetched: RealRows.artifacts }) == Fx.built

# ---- S-2: the shown name ----

# S-2 (R-ID3, Q664, Q279b-1): trailing non-alphanumeric characters are cut first, then a leading `roc-` is dropped only if something is left. Empty: the prefix as is.
expect Catalog.shown_of_prefix("engine-") == "engine"
expect Catalog.shown_of_prefix("roc-blueprint-core-") == "blueprint-core"
expect Catalog.shown_of_prefix("a.b.") == "a.b"
expect Catalog.shown_of_prefix("roc-") == "roc"
expect Catalog.shown_of_prefix("roc-x-") == "x"
expect Catalog.shown_of_prefix("-") == "-"
expect Catalog.shown_of_prefix("..") == ".."

# S-2: the shown part and the prefix of a package. The bare package has none.
expect Fx.in_built("${sig}/engine").shown == Ok("engine")
expect Fx.in_built("${sig}/engine").prefix == "engine-"
expect Fx.in_built("${bp}/blueprint-core").shown == Ok("blueprint-core")
expect Fx.in_built(bp).shown == Err(None)
expect Fx.in_built(bp).prefix == ""

# ---- S-3: kind ----

# S-3: the kind is the kind of the artifact of the newest version.
expect Fx.in_built(bp).kind == Platform
expect Fx.in_built("${bp}/blueprint-core").kind == Package
expect Fx.in_built("${bp}/blueprint-sbom").kind == App
expect Fx.in_built("roc-lang/path").kind == Package

# ---- S-4, S-5, S-6: the newest version ----

# S-4: the highest semver. 0.15.0 is above 0.14.1 and 0.4.0 (numbers, not text). The pre-release 3.0.0-rc1 and the withdrawn 3.0.0 of roc-lang/path are not the newest.
expect Fx.in_built(bp).newest == Ok("0.15.0")
expect Fx.in_built("roc-lang/path").newest == Ok("4.0.0")

# S-4: a yanked newest version is skipped: with 4.0.0 yanked, the withdrawn 3.0.0 and the pre-release 3.0.0-rc1 are skipped too, so 2.0.0 is the newest.
expect Fx.get(Fx.of_rows(Fx.path_rows.map(|r| if (r.version == "4.0.0") Fx.yank(r) else r)), "roc-lang/path").newest == Ok("2.0.0")

# S-4: a higher pre-release does not win over a lower release (0.3.0-rc1 is above 0.2.1 by number, but it is a pre-release).
expect (
	{
		rows = Fx.rows_of("karakatiza666/roc-semver")
		extra = Fx.clone(rows, "0.3.0-rc1", "NEWPRERELEASE")
		Fx.get(Fx.of_rows(rows.append(extra)), "karakatiza666/roc-semver").newest == Ok("0.2.1")
	}
)

# S-5: when only pre-releases are left (1.0.0, 2.0.0 and 4.0.0 yanked, 3.0.0 withdrawn), the highest pre-release that is not yanked or withdrawn is the newest.
expect (
	{
		rows = Fx.path_rows.map(|r| if (r.version != "3.0.0-rc1" and r.version != "3.0.0") Fx.yank(r) else r)
		Fx.get(Fx.of_rows(rows), "roc-lang/path").newest == Ok("3.0.0-rc1")
	}
)

# S-6: when also the pre-release is yanked, the package is Gone: no newest version, not listed, but `find` gives it and the 5 versions stay.
expect (
	{
		data = Fx.of_rows(Fx.path_rows.map(|r| if (r.version != "3.0.0") Fx.yank(r) else r))
		p = Fx.get(data, "roc-lang/path")
		(p.newest, Catalog.listed(p), Fx.versions_of(p).len())
	} == (Err(Gone), Bool.False, 5)
)

# S-6: a Gone package takes kind, modules and size from its highest version of any state (4.0.0, yanked, has facts).
expect (
	{
		data = Fx.of_rows(Fx.path_rows.map(|r| if (r.version != "3.0.0") Fx.yank(r) else r))
		p = Fx.get(data, "roc-lang/path")
		(p.kind, p.modules, p.size)
	} == (Package, ["Path"], 3789)
)

# S-6: a package with a newest version is listed.
expect Catalog.listed(Fx.in_built("roc-lang/path"))

# ---- S-7: moved ----

# S-7: roc-fuzz has the state `moved` with a successor: not listed, `moved` names the successor. Its newest version is still known. The successor is listed.
expect Fx.in_built("lukewilliamboswell/roc-fuzz").moved == Ok("lukewilliamboswell/roc-star")
expect Catalog.listed(Fx.in_built("lukewilliamboswell/roc-fuzz")) == Bool.False
expect Fx.in_built("lukewilliamboswell/roc-fuzz").newest == Ok("0.7.0")
expect Fx.in_built("lukewilliamboswell/roc-star").moved == Err(None)
expect Catalog.listed(Fx.in_built("lukewilliamboswell/roc-star"))

# ---- S-8: facts of a package ----

# S-8: the publish time is that of the newest version that the package shows. The other facts are those of the newest version.
expect Fx.in_built("karakatiza666/roc-semver").published_at == 1795462361000
expect Fx.in_built("karakatiza666/roc-semver").modules == ["Semver", "VersionReq"]
expect Fx.in_built("karakatiza666/roc-semver").target_names == []
expect Fx.in_built("karakatiza666/roc-semver").size == 8313
expect Fx.in_built(bp).target_names == ["arm64mac", "arm64musl", "x64mac", "x64musl", "x64win"]
expect Fx.in_built(bp).modules == ["Config", "EnvName", "FlakeRef", "InputName"]
expect Fx.in_built(bp).size == 6096235
# S-8: with 4.0.0 yanked the newest version is 2.0.0, so the time is that of 2.0.0 (the yanked 4.0.0 is later and does not count).
expect Fx.get(Fx.of_rows(Fx.path_rows.map(|r| if (r.version == "4.0.0") Fx.yank(r) else r)), "roc-lang/path").published_at == 1783404626000

# S-8: a yanked release later than the newest version does not change the time (a new 0.3.0, yanked, published after 0.2.1).
expect (
	{
		rows = Fx.rows_of("karakatiza666/roc-semver")
		later = { ..Fx.yank(Fx.clone(rows, "0.3.0", "LATERYANKED")), published_at: 1799999999000 }
		Fx.get(Fx.of_rows(rows.append(later)), "karakatiza666/roc-semver").published_at
	} == 1795462361000
)

# S-8: a Gone package has the time of its highest version (4.0.0).
expect (
	{
		data = Fx.of_rows(Fx.path_rows.map(|r| if (r.version != "3.0.0") Fx.yank(r) else r))
		Fx.get(data, "roc-lang/path").published_at
	} == 1785099888000
)

# S-15: a release with no repo (another host) is ignored: no package for it, and the others stay.
expect (
	{
		other = { ..Fx.clone(Fx.path_rows, "9.0.0", "OTHERHOST"), repo: Err(None), group: "example.org/x/y/releases/download/{v}/" }
		Fx.names(Fx.of_rows(Fx.path_rows.append(other)))
	} == ["roc-lang/path"]
)

# ---- S-9: siblings ----

# S-9: the other packages of the repository, sorted by key. The bare package and the prefixed ones see each other.
expect Fx.in_built(bp).siblings == ["${bp}/blueprint-core", "${bp}/blueprint-sbom"]
expect Fx.in_built("${bp}/blueprint-core").siblings == [bp, "${bp}/blueprint-sbom"]
expect Fx.in_built(sig).siblings == ["${sig}/engine", "${sig}/signals"]
expect Fx.in_built("roc-lang/path").siblings == []

# ---- S-10: versions ----

# S-10: all releases of roc-lang/path, high to low: the pre-release is below its release, the withdrawn one has its reason.
expect Fx.in_built("roc-lang/path").versions.map(|v| (v.version, v.state)) == [
	("4.0.0", Ok),
	("3.0.0", Withdrawn("prereleased")),
	("3.0.0-rc1", Ok),
	("2.0.0", Ok),
	("1.0.0", Ok),
]

# S-10: a yanked release has its reason, "" for none. Yanked wins over withdrawn.
expect (
	{
		rows = Fx.path_rows.map(
			|r|
				if (r.version == "2.0.0") Fx.yank(r)
				else if (r.version == "1.0.0") { ..r, yanked: Bool.True }
				else if (r.version == "3.0.0") { ..r, yanked: Bool.True, yank_reason: Ok("bad") }
				else r,
		)
		Fx.get(Fx.of_rows(rows), "roc-lang/path").versions.map(|v| v.state)
	} == [Ok, Yanked("bad"), Ok, Yanked("broken"), Yanked("")]
)

# S-10: equal versions (two URL forms): the later release first.
expect Fx.in_built(bp).versions.map(|v| v.published_at).take_last(2) == [1790135503000, 1790134936000]

# ---- S-11: missing artifact facts ----

# S-11: with no fetched artifact, no package is dropped. The kind is `Unknown`, and the facts are empty.
expect (
	{
		data = Catalog.build({ old: Catalog.empty, releases: RealRows.releases, repos: Fx.repos, fetched: [] })
		p = Fx.get(data, bp)
		(data.entries.len(), p.kind, p.modules, p.target_names, p.size, p.newest)
	} == (11, Unknown, [], [], 0, Ok("0.15.0"))
)

# S-11: a version with no facts says so. A newest version with no facts gives kind Unknown even when an older version has facts (4.0.0 of roc-lang/path has facts: here the rows of 5 versions are fetched with the facts of 4.0.0 left out).
expect (
	{
		fetched = RealRows.artifacts.keep_if(|a| a.hash != "7YfABZPwJAXtLBY2vm8FqMyGAtNxncCJ65HdNKHFGNnE")
		data = Catalog.build({ old: Catalog.empty, releases: Fx.path_rows, repos: [], fetched })
		p = Fx.get(data, "roc-lang/path")
		(p.kind, p.versions.first().map_ok(|v| v.facts))
	} == (Unknown, Ok(Err(Missing)))
)

# ---- S-12: hashes to fetch ----

# S-12: with an old catalogue that has all, only the new hashes are asked, once each, in the order of the releases.
expect (
	{
		new_a = Fx.clone(Fx.path_rows, "5.0.0", "NEWHASHA")
		new_b = Fx.clone(Fx.path_rows, "6.0.0", "NEWHASHB")
		Catalog.missing_hashes(Fx.built, RealRows.releases.concat([new_a, new_b, new_a]))
	} == ["NEWHASHA", "NEWHASHB"]
)

# S-12: nothing is new: no hash.
expect Catalog.missing_hashes(Fx.built, RealRows.releases) == []

# S-12: with the empty catalogue every hash is asked, once. The real rows have 28 rows and 26 different hashes (3.0.0 and 3.0.0-rc1 of path, and 0.10.0 and 0.10.1 of engine, share a hash).
expect Catalog.missing_hashes(Catalog.empty, RealRows.releases).len() == 26

# S-12: a hash that was fetched and has no facts (`Missing`) is not asked again.
expect (
	{
		old = Catalog.build({ old: Catalog.empty, releases: RealRows.releases, repos: Fx.repos, fetched: [] })
		Catalog.missing_hashes(old, RealRows.releases)
	} == []
)

# ---- S-16: facts of old versions, facts fetched now ----

# S-16: an old catalogue that has the facts keeps them when nothing is fetched.
expect Catalog.build({ old: Fx.built, releases: RealRows.releases, repos: Fx.repos, fetched: [] }) == Fx.built

# S-16: an old catalogue with `Missing` facts gets them from `fetched`.
expect (
	{
		old = Catalog.build({ old: Catalog.empty, releases: RealRows.releases, repos: Fx.repos, fetched: [] })
		Catalog.build({ old, releases: RealRows.releases, repos: Fx.repos, fetched: RealRows.artifacts })
	} == Fx.built
)

# ---- S-13, S-14: the JSON form ----

# S-13: the text of an empty catalogue. The schema number is 1.
expect Catalog.schema == 1
expect Catalog.to_json(Catalog.empty) == "{\"schema\":1,\"entries\":[]}"
expect Catalog.from_json("{\"schema\":1,\"entries\":[]}") == Ok(Catalog.empty)

# S-13: the real catalogue goes to JSON and back with no change.
expect Catalog.from_json(Catalog.to_json(Fx.built)) == Ok(Fx.built)

# S-13: another schema number is an `Err`, with the number that was found. Bad JSON and a missing member are an `Err`.
expect Catalog.from_json("{\"schema\":2,\"entries\":[]}") == Err(OtherSchema(2))
expect Catalog.from_json("{\"schema\":0,\"entries\":[]}") == Err(OtherSchema(0))
expect Catalog.from_json("{\"schema\":1").is_err()
expect Catalog.from_json("").is_err()
expect Catalog.from_json("{\"entries\":[]}").is_err()
expect Catalog.from_json("{\"schema\":1}").is_err()

# S-14: the text fields are Missing today.
expect {
	m = Fx.in_built(bp).meta
	(m.description, m.tags, m.license, m.ratings) == (Err(Missing), [], Err(Missing), [])
}

# S-14: when the fields are present they survive the JSON form.
expect (
	{
		p = Fx.in_built("roc-lang/path")
		full = { ..p, meta: { ..Catalog.no_meta, description: Ok("Paths"), license: Ok("UPL-1.0") } }
		data = { entries: [full] }
		Catalog.from_json(Catalog.to_json(data))
	} == Ok({ entries: [{ ..Fx.in_built("roc-lang/path"), meta: { ..Catalog.no_meta, description: Ok("Paths"), license: Ok("UPL-1.0") } }] })
)

# ---- S-17, S-18, S-19: dependencies and used by ----

# S-17: the deps of the newest version of the bare roc-signals (a platform), as names with the case of the URL, in the order of the artifact.
expect Fx.in_built(sig).versions.first().map_ok(|v| v.facts.map_ok(|f| f.deps.map(|d| (d.name, d.version)))) == Ok(
	Ok([
		("lukewilliamboswell/roc-cbor", "0.6.3"),
		("lukewilliamboswell/roc-signals/engine", "0.10.1"),
		("lukewilliamboswell/roc-parser", "6.0.0"),
		("roc-lang/unicode", "4.3.3"),
	]),
)

# S-18: a dep that the catalogue has links to its page (also a prefixed one). A dep that it has not shows its name with no link.
expect Catalog.dependencies(Fx.built, Fx.in_built(sig)) == [
	{ name: "lukewilliamboswell/roc-cbor", version: "0.6.3", link: Err(NoPage) },
	{ name: "lukewilliamboswell/roc-signals/engine", version: "0.10.1", link: Ok("/packages/lukewilliamboswell/roc-signals/engine") },
	{ name: "lukewilliamboswell/roc-parser", version: "6.0.0", link: Err(NoPage) },
	{ name: "roc-lang/unicode", version: "4.3.3", link: Err(NoPage) },
]

# S-18: the link has the letter case of the catalogue name.
expect Catalog.dependencies(Fx.built, Fx.in_built("${sig}/signals")).map(|d| d.link) == [Ok("/packages/roc-lang/basic-cli")]

# S-18: a package with no deps has none.
expect Catalog.dependencies(Fx.built, Fx.in_built("roc-lang/path")) == []

# S-19: used by: the packages whose newest version has a dep on this package.
expect Catalog.used_by(Fx.built, Fx.in_built("${bp}/blueprint-core")).map(|p| p.key) == [bp, "${bp}/blueprint-sbom"]
expect Catalog.used_by(Fx.built, Fx.in_built("${sig}/engine")).map(|p| p.key) == [sig]
expect Catalog.used_by(Fx.built, Fx.in_built("roc-lang/basic-cli")).map(|p| p.key) == ["${sig}/signals"]

# S-19: nobody uses roc-semver, and a package is not used by itself.
expect Catalog.used_by(Fx.built, Fx.in_built("karakatiza666/roc-semver")) == []
expect Catalog.used_by(Fx.built, Fx.in_built(bp)).map(|p| p.key) == []

# S-19: a package whose newest version depends on itself is not in its own `used_by`.
expect (
	{
		p = Fx.in_built("karakatiza666/roc-semver")
		selfdep = { ..p, versions: p.versions.map(|v| { ..v, facts: v.facts.map_ok(|f| { ..f, deps: [{ name: "Karakatiza666/roc-semver", version: "0.2.1" }] }) }) }
		Catalog.used_by({ entries: [selfdep] }, selfdep).map(|q| q.key)
	} == []
)

# ---- S-60 to S-63: description, tags and licence of the repository (slice 312b) ----

about_item = |name, description, tags, license| { name, description, tags, license, ratings: [], homepage: Err(None) }

# A hand-made catalogue: a repository with 2 packages (one with a file prefix), one with a main package only, one that has no item.
about_data = {
	entries: [
		Fx.pkg_of({ name: "acme/sql", kind: Package, published_at: 1, modules: [] }),
		Fx.pkg_of({ name: "acme/sql/engine", kind: Package, published_at: 2, modules: [] }),
		Fx.pkg_of({ name: "bob/other", kind: Package, published_at: 3, modules: [] }),
		Fx.pkg_of({ name: "cat/none", kind: Package, published_at: 4, modules: [] }),
	],
}

texts_of = |data, key| Catalog.find(data, key).map_ok(|p| (p.meta.description, p.meta.tags, p.meta.license))

old_texts = { entries: about_data.entries.map(|p| Fx.with_text(p, { description: Ok("Old"), tags: ["old"], license: Ok("MIT") })) }

# S-61, R-MD1: a package gets the description, the tags and the licence of its repository.
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("acme/sql", Ok("A SQL toolkit"), ["sql", "database"], Ok("MIT"))]))
	texts_of(data, "acme/sql") == Ok((Ok("A SQL toolkit"), ["sql", "database"], Ok("MIT")))
}

# S-61: a package with a file prefix (`owner/repo/engine`) gets the text of its repository.
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("acme/sql", Ok("A SQL toolkit"), ["sql"], Ok("MIT"))]))
	texts_of(data, "acme/sql/engine") == Ok((Ok("A SQL toolkit"), ["sql"], Ok("MIT")))
}

# S-61: the names match with no letter case (the package keeps the case of the URL, the item has any case).
expect {
	cased = { entries: [Fx.pkg_of({ name: "Acme/SQL", kind: Package, published_at: 1, modules: [] })] }
	data = Catalog.apply_about(cased, Ok([about_item("acme/sql", Ok("A SQL toolkit"), ["sql"], Err(None))]))
	texts_of(data, "acme/sql") == Ok((Ok("A SQL toolkit"), ["sql"], Err(Missing)))
}
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("ACME/Sql", Ok("Upper"), [], Err(None))]))
	texts_of(data, "acme/sql") == Ok((Ok("Upper"), [], Err(Missing)))
}

# S-61, R-MD1: a repository with no item gives no text.
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("acme/sql", Ok("A SQL toolkit"), ["sql"], Ok("MIT"))]))
	texts_of(data, "cat/none") == Ok((Err(Missing), [], Err(Missing)))
}

# S-61, R-MD1: an item with null fields gives no text for these fields. Another field of the item still counts.
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("bob/other", Err(None), [], Err(None)), about_item("acme/sql", Err(None), ["sql"], Ok("MIT"))]))
	texts_of(data, "bob/other") == Ok((Err(Missing), [], Err(Missing))) and texts_of(data, "acme/sql") == Ok((Err(Missing), ["sql"], Ok("MIT")))
}

# S-61: the route answered, so the list is the truth: new text replaces the old one, and a repository with no item loses it (the registry deleted the row: R-MD7, G7).
expect {
	data = Catalog.apply_about(old_texts, Ok([about_item("acme/sql", Ok("New"), ["new"], Err(None))]))
	texts_of(data, "acme/sql") == Ok((Ok("New"), ["new"], Err(Missing))) and texts_of(data, "cat/none") == Ok((Err(Missing), [], Err(Missing)))
}

# S-61: an empty list (the route answered 200 with no rows) gives no text, and no package goes away.
expect {
	data = Catalog.apply_about(old_texts, Ok([]))
	data.entries.map(|p| (p.key, p.meta.description, p.meta.tags)) == about_data.entries.map(|p| (p.key, Err(Missing), []))
}

# S-61: nothing is added (an item of no package) and nothing is dropped; the order stays.
expect {
	data = Catalog.apply_about(about_data, Ok([about_item("zed/new", Ok("Not in the catalogue"), [], Err(None)), about_item("acme/sql", Ok("A"), [], Err(None))]))
	data.entries.map(|p| p.key) == about_data.entries.map(|p| p.key)
}

# S-61: failure (404, 5xx, bad JSON): the data does not change, so the packages keep the texts that they had and never disappear.
expect Catalog.apply_about(old_texts, Err(Failed)) == old_texts
expect Catalog.apply_about(about_data, Err(Failed)) == about_data
expect Catalog.apply_about(Catalog.empty, Err(Failed)) == Catalog.empty

# S-61 with S-16: a failed read after a good one. `build` takes the texts of the old catalogue, and `apply_about(Err)` keeps them.
expect {
	old = { entries: [Fx.with_text(Fx.in_built("roc-lang/path"), { description: Ok("Paths"), tags: ["path", "files"], license: Ok("UPL-1.0") })] }
	built = Catalog.build({ old, releases: Fx.path_rows, repos: [], fetched: RealRows.artifacts })
	texts_of(Catalog.apply_about(built, Err(Failed)), "roc-lang/path") == Ok((Ok("Paths"), ["path", "files"], Ok("UPL-1.0")))
}

# S-61: the texts apply to packages that `build` made from real rows, also the one with a file prefix.
expect {
	data = Catalog.apply_about(Fx.built, Ok([about_item("lukewilliamboswell/roc-signals", Ok("Signals"), ["signals"], Ok("MIT"))]))
	texts_of(data, "${sig}/engine") == Ok((Ok("Signals"), ["signals"], Ok("MIT"))) and texts_of(data, sig) == Ok((Ok("Signals"), ["signals"], Ok("MIT")))
}

# S-62: the next `after`.
page_of = |names, more| { repos: names.map(|n| about_item(n, Err(None), [], Err(None))), more }
expect Catalog.about_after(page_of(["acme/a", "acme/b"], Bool.True)) == Ok("acme/b")
expect Catalog.about_after(page_of(["acme/a"], Bool.False)) == Err(Done)
expect Catalog.about_after(page_of([], Bool.False)) == Err(Done)
expect Catalog.about_after(page_of([], Bool.True)) == Err(Done)

# S-63: the JSON form keeps the tags.
expect {
	p = Fx.with_text(Fx.get(about_data, "acme/sql"), { description: Ok("A SQL toolkit"), tags: ["sql", "database"], license: Ok("MIT") })
	Catalog.from_json(Catalog.to_json({ entries: [p] })) == Ok({ entries: [p] })
}

# S-63: a catalogue text that was saved before `tags` (no member `tags`) is read with no tags, or is `OtherSchema` (the cron builds it again). It is never `BadJson`.
old_text = "{\"schema\":1,\"entries\":[{\"key\":\"a/b\",\"name\":\"a/b\",\"owner\":\"a\",\"repo\":\"b\",\"shown\":[],\"prefix\":\"\",\"kind\":\"package\",\"newest\":[\"1.0.0\"],\"moved\":[],\"published_at\":5,\"modules\":[\"M\"],\"target_names\":[],\"size\":0,\"siblings\":[],\"versions\":[],\"description\":[\"Old text\"],\"readme\":[],\"examples\":[],\"license\":[\"MIT\"]}]}"
expect match Catalog.from_json(old_text) {
	Ok(d) => d.entries.map(|p| (p.key, p.meta.description, p.meta.tags, p.meta.license)) == [("a/b", Ok("Old text"), [], Ok("MIT"))]
	Err(OtherSchema(_)) => Bool.True
	Err(BadJson(_)) => Bool.False
}

# S-91 (slice 325): the catalogue keeps no README and no examples. `old_text` has both members (empty): it is read and the new text has neither.
expect match Catalog.from_json(old_text) {
	Ok(d) => {
		new = Catalog.to_json(d)
		!new.contains("\"readme\"") and !new.contains("\"examples\"") and new.contains("Old text")
	}
	Err(_) => Bool.False
}

# S-91: an old text with a README and examples that are not empty is read; the members are ignored.
old_readme_text = old_text.replace_each("\"readme\":[],\"examples\":[]", "\"readme\":[\"# Old README\"],\"examples\":[\"old = 1\"]")
expect match Catalog.from_json(old_readme_text) {
	Ok(d) => {
		new = Catalog.to_json(d)
		d.entries.map(|p| (p.key, p.meta.description, p.meta.license)) == [("a/b", Ok("Old text"), Ok("MIT"))] and !new.contains("Old README") and !new.contains("old = 1")
	}
	Err(_) => Bool.False
}

# ---- S-67, S-78 (slice 321): the ratings of the repository ----

rated_item = |name, ratings| { ..about_item(name, Err(None), [], Err(None)), ratings }

ratings_of = |data, key| Catalog.find(data, key).map_ok(|p| p.meta.ratings)

gh = |count| { provider: "github", count }

# The catalogue of the last run: each package has 5 stars.
old_ratings = { entries: about_data.entries.map(|p| { ..p, meta: { ..p.meta, ratings: [gh(5)] } }) }

# S-67: a package gets the ratings of its repository, all providers, also a prefixed package. The names match with no letter case.
expect {
	data = Catalog.apply_about(about_data, Ok([rated_item("Acme/SQL", [gh(12), { provider: "other", count: 3 }])]))
	both = [gh(12), { provider: "other", count: 3 }]
	ratings_of(data, "acme/sql") == Ok(both) and ratings_of(data, "acme/sql/engine") == Ok(both) and ratings_of(data, "bob/other") == Ok([])
}

# S-67: the route answered, so the list is the truth: a new count replaces the old one, `[]` and a missing item take the rating away.
expect {
	data = Catalog.apply_about(old_ratings, Ok([rated_item("acme/sql", [gh(4)]), rated_item("bob/other", [])]))
	ratings_of(data, "acme/sql") == Ok([gh(4)]) and ratings_of(data, "bob/other") == Ok([]) and ratings_of(data, "cat/none") == Ok([])
}

# S-67: a failed read changes nothing.
expect Catalog.apply_about(old_ratings, Err(Failed)) == old_ratings

# S-67: the JSON form of the catalogue keeps the ratings.
expect Catalog.from_json(Catalog.to_json(old_ratings)) == Ok(old_ratings)

# S-67: a catalogue text of before slice 321 (no member `ratings`) is read with no rating. It is never `BadJson`.
expect match Catalog.from_json(old_text) {
	Ok(data) => data.entries.map(|p| p.meta.ratings) == [[]]
	Err(_) => Bool.False
}

# S-78: the one number: the sum of all providers, 0 for none.
rating_sum = |ratings| {
	p = Fx.pkg_of({ name: "a/b", kind: Package, published_at: 1, modules: [] })
	Catalog.rating_of({ ..p, meta: { ..p.meta, ratings } })
}
expect rating_sum([]) == 0
expect rating_sum([gh(0)]) == 0
expect rating_sum([gh(12)]) == 12
expect rating_sum([gh(12), { provider: "other", count: 3 }]) == 15

# ---- S-74 to S-76 (slice 314c3, Design Q724): an app in a bare file is in the answer member `apps` ----
# Fixture: the repository `niclas-ahden/joy` has a platform (a bare file, group `{v}/`) and an app (a bare file too). The registry gives the app in `apps`, with the derived group `{v}/joy-` and the real URL.

jr = "niclas-ahden/joy"

joy_group = "github.com/niclas-ahden/joy/releases/download/{v}/"

joy_url = |version, hash| "https://github.com/niclas-ahden/joy/releases/download/${version}/${hash}.tar.zst"

joy_plat = |index, version, hash| RealRows.row(index, joy_group, "0.35", version, hash, jr, 5000 + index, Err(None), joy_url(version, hash))

joy_app = |index, version, hash| RealRows.row(index, "${joy_group}joy-", "0.35", version, hash, jr, 5000 + index, Err(None), joy_url(version, hash))

joy_arts = [
	RealRows.art("PlatHash", Platform, ["Joy"], ["x64mac"], 100, []),
	RealRows.art("AppHash", App, [], [], 200, []),
	RealRows.art("AppHash2", App, [], [], 200, []),
]

idx_page = |releases, apps| { releases, apps, repos: [] }

built_of = |page| Catalog.build({ old: Catalog.empty, releases: Catalog.page_rows(page), repos: [], fetched: joy_arts })

index_sorted = |rows| rows.map(|r| r.log_index).sort_with(|a, b| if (a < b) Before else if (a > b) After else Same)

pair_page = idx_page([joy_plat(10, "0.35.0", "PlatHash")], [joy_app(11, "0.35.0", "AppHash")])

app_only_page = idx_page([], [joy_app(11, "0.35.0", "AppHash")])

# S-74: the rows of `releases` and of `apps` are all in the result, each once.
expect index_sorted(Catalog.page_rows(pair_page)) == [10, 11]
expect index_sorted(Catalog.page_rows(app_only_page)) == [11]
expect index_sorted(Catalog.page_rows(idx_page([joy_plat(10, "0.35.0", "PlatHash")], []))) == [10]

# S-74: an answer with no `apps` (the registry of before 314c1) gives its `releases` as they are, so the catalogue does not change.
expect Catalog.page_rows(idx_page(RealRows.releases, [])) == RealRows.releases
expect Catalog.build({ old: Catalog.empty, releases: Catalog.page_rows(idx_page(RealRows.releases, [])), repos: Fx.repos, fetched: RealRows.artifacts }) == Fx.built

# S-75 (N11): the next `after` is the largest log index of both lists.
expect Catalog.page_after(pair_page, 0) == 11
expect Catalog.page_after(idx_page([joy_plat(50, "0.35.0", "PlatHash")], [joy_app(60, "0.35.0", "AppHash")]), 0) == 60
expect Catalog.page_after(idx_page([joy_plat(70, "0.35.0", "PlatHash")], [joy_app(60, "0.35.0", "AppHash")]), 0) == 70

# S-75: a page with only `apps` moves the `after` (this is the case where the loop of today stops early).
expect Catalog.page_after(app_only_page, 5) == 11

# S-75: no row, or only rows below `after`: the `after` stays. It never goes back.
expect Catalog.page_after(idx_page([], []), 7) == 7
expect Catalog.page_after(app_only_page, 40) == 40

# S-76: a platform and an app of one repository are 2 packages, siblings, with the kinds of their artifacts.
expect Fx.names(built_of(pair_page)) == ["${jr}", "${jr}/joy"]
expect Fx.get(built_of(pair_page), "${jr}/joy").kind == App
expect Fx.get(built_of(pair_page), "${jr}").kind == Platform
expect Fx.get(built_of(pair_page), "${jr}/joy").siblings == ["${jr}"]
expect Fx.get(built_of(pair_page), "${jr}").siblings == ["${jr}/joy"]

# S-1, S-2 for a row of `apps`: the name comes from the group, so it is the same as for a tool with a real prefix.
expect Fx.get(built_of(pair_page), "${jr}/joy").shown == Ok("joy")
expect Fx.get(built_of(pair_page), "${jr}/joy").prefix == "joy-"
expect Fx.get(built_of(pair_page), "${jr}/joy").newest == Ok("0.35.0")
expect Fx.versions_of(Fx.get(built_of(pair_page), "${jr}/joy")) == ["0.35.0"]
expect Fx.get(built_of(pair_page), "${jr}/joy").versions.map(|v| v.hash) == ["AppHash"]

# S-76: a repository with only an app (`releases` empty): one package `owner/repo/joy`. `find` ignores the letter case. `owner/repo` is `NotFound`.
expect Fx.names(built_of(app_only_page)) == ["${jr}/joy"]
expect Fx.get(built_of(app_only_page), "${jr}/joy").kind == App
expect Fx.get(built_of(app_only_page), "${jr}/joy").siblings == []
expect Catalog.find(built_of(app_only_page), "NICLAS-AHDEN/Joy/JOY").map_ok(|p| p.key) == Ok("${jr}/joy")
expect Catalog.find(built_of(app_only_page), "${jr}").map_ok(|p| p.key) == Err(NotFound)

# S-12: the hash of an app that is only in `apps` is asked for its facts.
expect Catalog.missing_hashes(Catalog.empty, Catalog.page_rows(app_only_page)) == ["AppHash"]
expect Catalog.missing_hashes(built_of(app_only_page), Catalog.page_rows(app_only_page)) == []

# S-1 (N1 of 314c1): the repository `roc-x` gives the group prefix `x-` and the name `o/roc-x/x`; the letter case of the repository is kept in the name.
expect {
	row = RealRows.row(3, "github.com/Acme/Roc-X/releases/download/{v}/x-", "1", "1.0.0", "AppHash", "acme/roc-x", 9000, Err(None), "https://github.com/Acme/Roc-X/releases/download/1.0.0/AppHash.tar.zst")
	data = Catalog.build({ old: Catalog.empty, releases: Catalog.page_rows(idx_page([], [row])), repos: [], fetched: joy_arts })
	Fx.names(data) == ["Acme/Roc-X/x"]
}

# S-10: a yanked row of `apps` is a yanked version. With another version that is not yanked, the newest is that one.
expect {
	data = built_of(idx_page([], [Fx.yank(joy_app(11, "0.35.0", "AppHash")), joy_app(12, "0.36.0", "AppHash2")]))
	p = Fx.get(data, "${jr}/joy")
	p.newest == Ok("0.36.0") and p.versions.map(|v| v.state) == [Ok, Yanked("broken")]
}

# S-6: a bare app whose only version is yanked is Gone: it is not in the search, but `find` gives it.
expect {
	data = built_of(idx_page([], [Fx.yank(joy_app(11, "0.35.0", "AppHash"))]))
	p = Fx.get(data, "${jr}/joy")
	p.newest == Err(Gone) and !Catalog.listed(p) and p.versions.map(|v| v.state) == [Yanked("broken")]
}

# Guard: the shown name of a group prefix is the rule of `DerivedName.shown` of `packages/records` (the site copy `shown_of_prefix` can be replaced by it: question Q2 of the slice file).
expect ["engine-", "roc-blueprint-core-", "a.b.", "roc-", "roc-x-", "-", "..", "joy-", "x-"].all(|x| Catalog.shown_of_prefix(x) == DerivedName.shown(x))
