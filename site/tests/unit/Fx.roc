import records.Release
import records.Closure
import lib.Catalog
import RealRows

## Helpers of the site tests: the catalogue of the real rows, hand-made packages for the search, small edits of rows.
Fx :: [].{

	repos : List(Closure.Repo)
	repos = [
		{ name: "lukewilliamboswell/roc-fuzz", state: Moved, successor: Ok("lukewilliamboswell/roc-star"), state_at: 1795912529026, owner_changed: Err(None) },
		{ name: "roc-lang/path", state: Active, successor: Err(None), state_at: 1794045136745, owner_changed: Err(None) },
	]

	## The catalogue of all real rows, with all real artifacts.
	built : Catalog.Data
	built = Catalog.build({ old: Catalog.empty, releases: RealRows.releases, repos: Fx.repos, fetched: RealRows.artifacts })

	## A catalogue of some rows (no repo rows), with all real artifacts.
	of_rows : List(Release.Row) -> Catalog.Data
	of_rows = |rows| Catalog.build({ old: Catalog.empty, releases: rows, repos: [], fetched: RealRows.artifacts })

	rows_of : Str -> List(Release.Row)
	rows_of = |repo| RealRows.releases.keep_if(|r| r.repo == Ok(repo))

	## The rows of one repo and one end of the group (`{v}/`, `{v}/engine-`).
	rows_in : Str, Str -> List(Release.Row)
	rows_in = |repo, tail| RealRows.releases.keep_if(|r| r.repo == Ok(repo) and r.group.ends_with(tail))

	path_rows : List(Release.Row)
	path_rows = Fx.rows_of("roc-lang/path")

	## A copy of the first row with a new version and hash.
	clone : List(Release.Row), Str, Str -> Release.Row
	clone = |rows, version, hash| match rows.first() {
		Ok(r) => { ..r, version, hash }
		Err(_) => RealRows.row(0, "", "", version, hash, "", 0, Err(None), "")
	}

	yank : Release.Row -> Release.Row
	yank = |r| { ..r, yanked: Bool.True, yank_reason: Ok("broken") }

	## Slice 333 (S-111): a release that the operator yanked (`yanked_by` = `operator`), and one that the author yanked.
	operator_yank : Release.Row -> Release.Row
	operator_yank = |r| { ..r, yanked: Bool.True, yank_reason: Ok("superseded by the renamed group"), yanked_by: "operator" }

	author_yank : Release.Row -> Release.Row
	author_yank = |r| { ..r, yanked: Bool.True, yank_reason: Ok("broken"), yanked_by: "author" }

	## A placeholder for a package that `find` did not give: the checks then fail on a value, not on a crash.
	nothing : Catalog.Package
	nothing = Fx.pkg_of({ name: "none/none", kind: Unknown, published_at: 0, modules: [] })

	get : Catalog.Data, Str -> Catalog.Package
	get = |data, name| match Catalog.find(data, name) {
		Ok(p) => p
		Err(_) => Fx.nothing
	}

	in_built : Str -> Catalog.Package
	in_built = |name| Fx.get(Fx.built, name)

	names : Catalog.Data -> List(Str)
	names = |data| data.entries.map(|p| p.name)

	versions_of : Catalog.Package -> List(Str)
	versions_of = |p| p.versions.map(|v| v.version)

	## A hand-made package for the search (no versions). `name` is `owner/repo` or `owner/repo/shown`.
	pkg_of : { name : Str, kind : Catalog.Kind, published_at : U64, modules : List(Str) } -> Catalog.Package
	pkg_of = |a| {
		parts = a.name.split_on("/")
		owner = parts.first() ?? ""
		repo = parts.get(1) ?? ""
		shown = match parts.get(2) {
			Ok(s) => Ok(s)
			Err(_) => Err(None)
		}
		{
			key: a.name.with_ascii_lowercased(),
			name: a.name,
			owner,
			repo,
			shown,
			prefix: match shown {
				Ok(s) => "${s}-"
				Err(_) => ""
			},
			kind: a.kind,
			newest: Ok("1.0.0"),
			moved: Err(None),
			published_at: a.published_at,
			modules: a.modules,
			target_names: [],
			size: 0,
			siblings: [],
			versions: [],
			meta: { description: Err(Missing), tags: [], readme: Err(Missing), examples: Err(Missing), license: Err(Missing), ratings: [] },
		}
	}

	## The texts of a package, as `apply_about` gives them.
	with_text : Catalog.Package, { description : Try(Str, [Missing]), tags : List(Str), license : Try(Str, [Missing]) } -> Catalog.Package
	with_text = |p, t| { ..p, meta: { ..p.meta, description: t.description, tags: t.tags, license: t.license } }

	gone : Catalog.Package -> Catalog.Package
	gone = |p| { ..p, newest: Err(Gone) }

	moved_to : Catalog.Package, Str -> Catalog.Package
	moved_to = |p, to| { ..p, moved: Ok(to) }

	## The catalogue of the search tests (S-20 to S-31).
	search_cat : Catalog.Data
	search_cat = {
		entries: [
			Fx.pkg_of({ name: "acme/roc-json", kind: Package, published_at: 100, modules: ["Json", "Decode"] }),
			Fx.pkg_of({ name: "acme/json", kind: Package, published_at: 200, modules: [] }),
			Fx.pkg_of({ name: "bob/roc-jsonschema", kind: Package, published_at: 300, modules: ["Schema"] }),
			Fx.pkg_of({ name: "bob/parser", kind: Package, published_at: 400, modules: ["Json"] }),
			Fx.pkg_of({ name: "cat/basic-json-cli", kind: Platform, published_at: 500, modules: [] }),
			Fx.pkg_of({ name: "dan/roc-signals", kind: Platform, published_at: 700, modules: [] }),
			Fx.pkg_of({ name: "dan/roc-signals/engine", kind: Package, published_at: 900, modules: ["Engine"] }),
			Fx.pkg_of({ name: "eve/jsonx", kind: App, published_at: 800, modules: [] }),
			Fx.pkg_of({ name: "unk/json", kind: Unknown, published_at: 50, modules: [] }),
			Fx.gone(Fx.pkg_of({ name: "zed/json", kind: Package, published_at: 1000, modules: [] })),
			Fx.moved_to(Fx.pkg_of({ name: "moved/json", kind: Package, published_at: 1100, modules: [] }), "acme/json"),
		],
	}

	## 30 packages `p/n00` to `p/n29`, published_at 0 to 29.
	many_cat : Catalog.Data
	many_cat = {
		entries: List.repeat(0.U64, 30).map_with_index(
			|_, i| {
				n = if (i < 10) "0${i.to_str()}" else i.to_str()
				Fx.pkg_of({ name: "p/n${n}", kind: Package, published_at: i, modules: [] })
			},
		),
	}

	keys : Catalog.Data -> List(Str)
	keys = |data| data.entries.map(|p| p.key)
}
