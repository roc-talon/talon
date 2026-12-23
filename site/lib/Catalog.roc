import records.About
import records.ModuleDocs
import records.Release
import records.Artifact
import records.Closure
import records.Index
import records.Code
import records.DerivedName
import records.VersionPrefix
import semver.Semver
import Paths
import Docs

## The catalogue of the website: a list of packages built from the releases of the registry (Registry R-AP13, R-AP14, R-AP1, R-AP2, R-AP49, R-AP32).
## Pure. A cron builds it and keeps its JSON form in KV. These are the site rules S-1 to S-16.
##
## | Rule | Text |
## | --- | --- |
## | S-1 | One package is one name `owner/repo` or `owner/repo/<shown>` (Design R-ID3). The URL forms and the series of one name are one package. The shown name (`name`) keeps the letter case of the GitHub URL in the group. `key` is `name` in ASCII lower case, and `find` ignores ASCII case. |
## | S-2 | `<shown>` is the file prefix of the group with its trailing non-alphanumeric characters cut, then a leading `roc-` dropped only if something is left. When that is empty, the prefix as is (R-ID3). `shown_of_prefix` is that rule. The Q664 code that exists is `Ident.shown` and `Ident.safe_part` in `cli/lib/Ident.roc`: copy or import it, with a note. |
## | S-3 | `kind` is the kind of the artifact of the newest version (S-4 to S-6). The site shows `App` as "Tool". |
## | S-4 | The newest version is the highest semver that is not yanked, not withdrawn and not a pre-release. On a tie (same version in two URL forms) the later `published_at` wins. |
## | S-5 | When S-4 has none, the highest pre-release that is not yanked and not withdrawn. |
## | S-6 | When S-5 has none, the package is Gone: `newest` is `Err(Gone)`. It is not in the search, but `find` still gives it and its page says so. A package whose groups are all retired (S-111) is no package (S-112): Gone is for the other cases. For `kind`, `modules`, `target_names` and `size` a Gone package uses its highest version of any state. |
## | S-7 | A package whose repo has state `moved` with a successor (Closure.Repo, R-AP32) has `moved = Ok(successor)`. It is not in the search. Its page names the successor. |
## | S-8 | `published_at` is the publish time of the newest version that the package shows (S-4, S-5): a yanked or later release does not change it. A Gone package: the time of its highest version (S-6). `modules`, `target_names` and `size` come from the artifact facts of the newest version (S-3). |
## | S-9 | `siblings` are the names of the other packages of the same repository (any state), sorted by key in byte order. A package that S-112 drops is not here (slice 333). |
## | S-10 | `versions` are all releases of the package, sorted high to low by semver, then later `published_at` first. The state is Ok, `Yanked(reason)` ("" for none) or `Withdrawn(reason)`. A release that is both yanked and withdrawn is `Yanked`. |
## | S-11 | A release whose artifact facts are missing does not drop the package. Its `facts` is `Err(Missing)`, and a package whose newest version has no facts has kind `Unknown`, no modules, no target names and size 0. |
## | S-12 | `missing_hashes` gives the hashes of the given releases that no version of the old catalogue has. No duplicates, in the order of the releases. The Worker records facts only for a 200 answer, so a failed fetch is not in `fetched` and its hash is asked again at the next run. A hash that is in the old catalogue with `Err(Missing)` is not asked again. |
## | S-13 | The JSON form is `{"schema":1,"entries":[...]}` (`to_json`). It has a schema number. `from_json` of another number, or of bad JSON, is `Err`. Then the cron builds the catalogue again. `from_json(to_json(c)) == Ok(c)`. |
## | S-14 | `description` and `license` are `Try(Str, [Missing])`. They are `Err(Missing)` today, and they survive the JSON form when present. |
## | S-91 | (slice 325) The catalogue keeps no README and no examples. An old text (schema 1) with the members `readme` and `examples` is read, and they are ignored. The README of a page comes from GitHub (`Registry.readme!`, S-92). |
## | S-15 | A release with `repo = Err(None)` (another host) is ignored: it makes no package and does not change another. |
## | S-16 | `build` keeps the facts of an old version, and takes the facts of a hash from `fetched` first. |
## | S-17 | `Facts.deps` are the deps of the artifact: `name` is the name of the dep as S-1 and S-2 give it from the dep group (`owner/repo[/shown]`, the letter case of the URL), `version` the dep version ("" for none). Before S-2, the version segment of the file prefix is stripped with the version of the dep (slice 329c, Design Q735, V8; `VersionPrefix.strip`). |
## | S-18 | `dependencies` are the deps of the newest version (a Gone package: its highest version), in the order of the artifact. `link` is the page path of the package in the catalogue (any state; `Paths.package_path` of its `name`), else `Err(NoPage)`: then the page shows the name with no link. A package that S-112 drops has no page, so its dep link is `Err(NoPage)` (slice 333). |
## | S-60 | `Meta.tags` are the tags of the repository (Registry R-MD1, G4), `[]` for none. `description` and `license` come from the same place. |
## | S-61 | `apply_about(data, about)` fills `description`, `tags` and `license` of each package from the item of its repository (`owner/repo`, compared with no letter case): a package with a file prefix (`owner/repo/engine`) gets the text of its repository. `Ok(items)`: a repository with no item, and a field that is `None` in an item, give no text (`Err(Missing)`, `[]`). `Err(Failed)` (the route gave 404, 5xx or bad JSON): `data` does not change, so the texts that `build` took from the old catalogue stay. No package is added or dropped. |
## | S-62 | `about_after(page)` is the `after` of the next request of `GET /v1/repos` (R-AP84): `Ok(name of the last item)` when `more` is true, else `Err(Done)`. A page with `more` and no item is `Err(Done)` (no endless loop). |
## | S-63 | An old catalogue text (schema 1, saved before `tags`) with no `tags` member: `from_json` gives `Ok` with `tags = []` for each package, or `Err(OtherSchema(_))` (the cron then builds it again). It is never a bad page and never `Err(BadJson(_))`. `from_json(to_json(c)) == Ok(c)` also for `tags`. |
## | S-67 | (slice 321) `Meta.ratings` are the ratings of the repository (Registry `ratings` of `GET /v1/repos`): the count of likes for each provider, `[]` for none. `apply_about` fills it as the texts (S-61): `Ok(items)` is the truth (no item: `[]`), `Err(Failed)` changes nothing. A prefixed package has the ratings of its repository. The JSON form keeps it; an old catalogue text with no `ratings` is read with `[]` (as S-63). |
## | S-78 | (slice 321) `rating_of(p)` is the one number that the orders use (S-25, S-27): the sum of the counts of all providers, also of one that the site does not know. No rating is 0. |
## | S-74 | `page_rows(page)` (slice 314c3, Design Q724, N9): the rows of one page of `GET /v1/releases?after=` are `releases` and `apps` together, each row once. A bare app (a row of `apps`) has a group with a derived file prefix (`.../{v}/joy-`) and the real URL (`.../<hash>.tar.zst`), so S-1 and S-2 give it the name `owner/repo/joy` with no new rule. The order of the rows is not part of the rule (the callers sort). An answer with no `apps` gives its `releases` as they are. |
## | S-75 | `page_after(page, after)` (N11): the `after` of the next request is the largest `log_index` of `releases` and `apps` together, and never less than the `after` of this request. A page whose last row is in `apps` moves the `after` too, so the loop does not stop early. |
## | S-76 | A repository with a platform (or package) and a bare app has 2 packages: `owner/repo` and `owner/repo/<shown>` (kind App, shown as a tool). They are siblings. A repository with a bare app only has the one package `owner/repo/<shown>`; `find` of `owner/repo` is `NotFound` (see question Q1 of `docs/slices/314c3-site.md`). A yanked row of `apps` is a yanked version (S-10), as for any row. |
## | S-111 | (slice 333, Design Q738) A group is **retired** when each release of the group is yanked and the last yank of each is by the operator (`yanked_by` = `operator`, Registry R-AP49). A missing `yanked_by` is not `operator`. An author yank never retires a group: a package whose releases are all yanked by the author stays Gone (S-6). |
## | S-112 | (slice 333, Design Q738) `build` drops the releases of the retired groups before S-1 to S-11: no version row, no sibling, no user, no dep link, no count, no search item and no sitemap entry. A name with no release left is no package: `find` gives `NotFound`, and the page and the API path answer 404 "There is no such package or route." with `noindex`. A retired tag-form group inside a live package (roc-blueprint `core-{v}/`, `ir-{v}/`) gives no row in its `versions`. Site test cases: C3c (a package with operator yanks only: no package), C3d (an author yank of all versions: still Gone, C3), C3e (a retired tag-form group inside a live package: no rows in `versions`). |
## | S-19 | `used_by` are the packages of the catalogue, with a newest version, whose newest version has a dep with the key of this package. Sorted by key. Not the package itself. A package that S-112 drops is not a user (slice 333). |
Catalog :: [].{

	## `Unknown` is a state: the artifact facts are missing (S-11).
	Kind : [App, Package, Platform, Unknown]

	State : [Ok, Yanked(Str), Withdrawn(Str)]

	## The facts of an artifact that the site uses (`Artifact.Row` without the deps).
	## Slice 322, S-82: `about` is the member `about` of R-AP2 for the hash (the fields of its `package.toml`), `no_file` for none.
	## Slice 322, S-88: `derived` is the result of the checks of the derived module links for the hash (`Docs.Derived`), `Unchecked` for none.
	Facts : { kind : Code.Kind, exposed : List(Str), target_names : List(Str), size : U64, deps : List(Catalog.Dep), about : About.File, derived : Docs.Derived }

	## S-17.
	Dep : { name : Str, version : Str }

	## S-18.
	DepView : { name : Str, version : Str, link : Try(Str, [NoPage]) }

	Version : { version : Str, hash : Str, published_at : U64, state : Catalog.State, facts : Try(Catalog.Facts, [Missing]) }

	## S-14: the text fields of the package page. All are `Err(Missing)` today.
	Meta : { description : Try(Str, [Missing]), tags : List(Str), license : Try(Str, [Missing]), ratings : List(About.Rating) }

	Package : {
		key : Str,
		name : Str,
		owner : Str,
		repo : Str,
		shown : Try(Str, [None]),
		prefix : Str,
		kind : Catalog.Kind,
		newest : Try(Str, [Gone]),
		moved : Try(Str, [None]),
		published_at : U64,
		modules : List(Str),
		target_names : List(Str),
		size : U64,
		siblings : List(Str),
		versions : List(Catalog.Version),
		meta : Catalog.Meta,
	}

	Data : { entries : List(Catalog.Package) }

	## The input of `build`: all releases, the repo rows, the artifacts fetched in this run, and the last catalogue.
	Input : { old : Catalog.Data, releases : List(Release.Row), repos : List(Closure.Repo), fetched : List(Artifact.Row) }

	empty : Catalog.Data
	empty = { entries: [] }

	## S-13: the schema number of the JSON form.
	schema : U64
	schema = 1

	# ---- names (S-1, S-2) ----

	## The parts of a group (R-AP15): `github.com/<owner>/<repo>/releases/download/<tag form>/<file prefix>`.
	GroupParts : { owner : Str, repo : Str, prefix : Str }

	parse_group : Str -> Try(Catalog.GroupParts, [NotGithub])
	parse_group = |group| match group.split_on("/") {
		["github.com", owner, repo, "releases", "download", _form, prefix] => Ok({ owner, repo, prefix })
		_ => Err(NotGithub)
	}

	is_alnum : U8 -> Bool
	is_alnum = |b| (b >= 48 and b <= 57) or (b >= 97 and b <= 122) or (b >= 65 and b <= 90)

	## S-2. The rule is `DerivedName.shown` of `packages/records` (slice 314c3, Q2): one rule for the registry, `tln` and the site.
	shown_of_prefix : Str -> Str
	shown_of_prefix = |prefix| DerivedName.shown(prefix)

	name_of : Catalog.GroupParts -> Str
	name_of = |g| if (g.prefix.is_empty()) "${g.owner}/${g.repo}" else "${g.owner}/${g.repo}/${Catalog.shown_of_prefix(g.prefix)}"

	## S-17: the name of a dep as S-1 and S-2 give it, with the stable prefix for the version of the dep (V8). A group that is not GitHub stays as it is.
	dep_name : Str, Str -> Str
	dep_name = |group, version| match Catalog.parse_group(group) {
		Ok(g) => Catalog.name_of({ ..g, prefix: VersionPrefix.strip({ prefix: g.prefix, version }) })
		Err(_) => group
	}

	kind_of_code : Code.Kind -> Catalog.Kind
	kind_of_code = |k| match k {
		App => App
		Package => Package
		Platform => Platform
	}

	facts_of_artifact : Artifact.Row -> Catalog.Facts
	facts_of_artifact = |a| {
		kind: a.kind,
		exposed: a.exposed,
		target_names: a.target_names,
		size: a.size,
		deps: a.deps.map(|d| { name: Catalog.dep_name(d.group, d.version ?? ""), version: d.version ?? "" }),
		about: Catalog.no_file,
		derived: Unchecked,
	}

	state_of : Release.Row -> Catalog.State
	state_of = |r| {
		if (r.yanked) Yanked(r.yank_reason ?? "")
		else match r.withdrawn {
			Ok(text) => Withdrawn(text)
			Err(_) => Ok
		}
	}

	is_ok_state : Catalog.State -> Bool
	is_ok_state = |st| match st {
		Ok => Bool.True
		_ => Bool.False
	}

	# ---- build ----

	## A release that makes a package: a GitHub repo and a group that has the GitHub form (S-15).
	Item : { key : Str, name : Str, owner : Str, repo : Str, prefix : Str, repo_key : Str, row : Release.Row }

	item_of : Release.Row -> Try(Catalog.Item, [Ignored])
	item_of = |row| {
		repo_key = row.repo.map_err(|_| Ignored)?
		g = Catalog.parse_group(row.group).map_err(|_| Ignored)?
		name = Catalog.name_of(g)
		Ok({ key: name.with_ascii_lowercased(), name, owner: g.owner, repo: g.repo, prefix: g.prefix, repo_key, row })
	}

	## The groups of consecutive items that have one key (the list is sorted by it).
	group_runs : List(a), (a -> Str) -> List(List(a))
	group_runs = |items, key_of| {
		var $groups = []
		var $cur = []
		var $cur_key = ""
		for item in items {
			k = key_of(item)
			if $cur.is_empty() or k == $cur_key {
				$cur = $cur.append(item)
			} else {
				$groups = $groups.append($cur)
				$cur = [item]
			}
			$cur_key = k
		}
		if ($cur.is_empty()) $groups else $groups.append($cur)
	}

	## A version with its semver, for the order (S-10).
	Sorted : { sv : Semver, v : Catalog.Version }

	version_order : Catalog.Sorted, Catalog.Sorted -> [Before, Same, After]
	version_order = |a, b| match Semver.order_relative_to(b.sv, a.sv) {
		Same =>
			if (a.v.published_at != b.v.published_at) (if (a.v.published_at > b.v.published_at) Before else After)
			else match Artifact.compare(a.v.version, b.v.version) {
				Same => Artifact.compare(a.v.hash, b.v.hash)
				other => other
			}
		other => other
	}

	Context : { fetched : Dict(Str, Catalog.Facts), old : Dict(Str, Catalog.Facts), moved : Dict(Str, Str), metas : Dict(Str, Catalog.Meta) }

	no_meta : Catalog.Meta
	no_meta = { description: Err(Missing), tags: [], license: Err(Missing), ratings: [] }

	## S-16: the facts of a hash from `fetched` first, then from the old catalogue.
	facts_for : Catalog.Context, Str -> Try(Catalog.Facts, [Missing])
	facts_for = |ctx, hash| match ctx.fetched.get(hash) {
		Ok(f) => Ok(f)
		Err(_) => match ctx.old.get(hash) {
			Ok(f) => Ok(f)
			Err(_) => Err(Missing)
		}
	}

	## S-3 to S-11 for one group of releases of one name.
	package_of : Catalog.Context, List(Catalog.Item) -> Catalog.Package
	package_of = |ctx, items| {
		first = items.first() ?? crash "empty group"
		# The name, the owner, the repo and the prefix: the smallest text, so that the order of the rows does not matter.
		pick = |f| items.map(f).sort_with(|x, y| Artifact.compare(x, y)).first() ?? ""
		name = pick(|i| i.name)
		versions : List(Catalog.Sorted)
		versions = items.map(
			|i| {
				sv = Semver.parse(i.row.version) ?? Semver.new(0, 0, 0)
				{ sv, v: { version: i.row.version, hash: i.row.hash, published_at: i.row.published_at, state: Catalog.state_of(i.row), facts: Catalog.facts_for(ctx, i.row.hash) } }
			},
		).sort_with(Catalog.version_order)
		stable = versions.find_first(|x| Catalog.is_ok_state(x.v.state) and x.sv.pre_release().is_empty())
		shown_x = match stable {
			Ok(x) => Ok(x)
			Err(_) => versions.find_first(|x| Catalog.is_ok_state(x.v.state))
		}
		basis = match shown_x {
			Ok(x) => x
			Err(_) => versions.first() ?? crash "empty group"
		}
		facts = basis.v.facts
		repo_key = first.repo_key
		{
			key: name.with_ascii_lowercased(),
			name,
			owner: pick(|i| i.owner),
			repo: pick(|i| i.repo),
			shown: match pick(|i| i.prefix) {
				"" => Err(None)
				prefix => Ok(Catalog.shown_of_prefix(prefix))
			},
			prefix: pick(|i| i.prefix),
			kind: match facts {
				Ok(f) => Catalog.kind_of_code(f.kind)
				Err(_) => Unknown
			},
			newest: match shown_x {
				Ok(x) => Ok(x.v.version)
				Err(_) => Err(Gone)
			},
			moved: match ctx.moved.get(repo_key) {
				Ok(to) => Ok(to)
				Err(_) => Err(None)
			},
			published_at: basis.v.published_at,
			modules: match facts {
				Ok(f) => f.exposed
				Err(_) => []
			},
			target_names: match facts {
				Ok(f) => f.target_names
				Err(_) => []
			},
			size: match facts {
				Ok(f) => f.size
				Err(_) => 0
			},
			siblings: [],
			versions: versions.map(|x| x.v),
			meta: ctx.metas.get(name.with_ascii_lowercased()) ?? Catalog.no_meta,
		}
	}

	## S-111: a release that counts for a retired group: yanked, and the last yank by the operator. A missing `yanked_by` or another value is not `operator`.
	is_operator_yank : Release.Row -> Bool
	is_operator_yank = |r| r.yanked and r.?yanked_by == Ok("operator")

	## S-111: the retired groups (URL forms) of the rows: each release of the group is an operator yank.
	retired_groups : List(Release.Row) -> Set(Str)
	retired_groups = |rows| {
		var $live = Set.empty()
		var $yanked = Set.empty()
		for r in rows {
			if Catalog.is_operator_yank(r) {
				$yanked = $yanked.insert(r.group)
			} else {
				$live = $live.insert(r.group)
			}
		}
		$yanked.difference($live)
	}

	## S-112: the rows without the releases of the retired groups. Call it on all rows of the registry, before a filter that drops some rows of a group.
	drop_retired : List(Release.Row) -> List(Release.Row)
	drop_retired = |rows| {
		retired = Catalog.retired_groups(rows)
		if (retired.is_empty()) rows else rows.drop_if(|r| retired.contains(r.group))
	}

	## S-1 to S-11, S-14, S-16, S-112. The packages are sorted by `key` (bytes).
	build : Catalog.Input -> Catalog.Data
	build = |input| {
		var $old_facts = Dict.empty()
		var $metas = Dict.empty()
		for p in input.old.entries {
			$metas = $metas.insert(p.key, p.meta)
			for v in p.versions {
				match v.facts {
					Ok(f) => {
						$old_facts = $old_facts.insert(v.hash, f)
					}
					Err(_) => {}
				}
			}
		}
		var $fetched = Dict.empty()
		for a in input.fetched {
			$fetched = $fetched.insert(a.hash, Catalog.facts_of_artifact(a))
		}
		var $moved = Dict.empty()
		for r in input.repos {
			match (r.state, r.successor) {
				(Moved, Ok(to)) => {
					$moved = $moved.insert(r.name, to)
				}
				_ => {}
			}
		}
		ctx = { fetched: $fetched, old: $old_facts, moved: $moved, metas: $metas }
		items = Catalog.drop_retired(input.releases).keep_oks(|r| Catalog.item_of(r)).sort_with(
			|a, b| match Artifact.compare(a.repo_key, b.repo_key) {
				Same => Artifact.compare(a.key, b.key)
				other => other
			},
		)
		pkgs = Catalog.group_runs(items, |i| i.key).map(|g| Catalog.package_of(ctx, g))
		# The siblings: the other packages of one repository, by key.
		with_siblings = Catalog.group_runs(pkgs, |p| Catalog.repo_key_of(p)).map(
			|run| {
				sorted = run.sort_with(|a, b| Artifact.compare(a.key, b.key))
				sorted.map(|p| { ..p, siblings: sorted.keep_if(|q| q.key != p.key).map(|q| q.name) })
			},
		).join()
		{ entries: with_siblings.sort_with(|a, b| Artifact.compare(a.key, b.key)) }
	}

	## The lower-case `owner/repo` of a package.
	repo_key_of : Catalog.Package -> Str
	repo_key_of = |p| "${p.owner}/${p.repo}".with_ascii_lowercased()

	## S-61.
	apply_about : Catalog.Data, Try(List(About.Item), [Failed]) -> Catalog.Data
	apply_about = |data, about| match about {
		Err(Failed) => data
		Ok(items) => {
			var $by_repo = Dict.empty()
			for item in items {
				$by_repo = $by_repo.insert(item.name.with_ascii_lowercased(), item)
			}
			by_repo = $by_repo
			{
				entries: data.entries.map(
					|p| {
						meta = match by_repo.get(Catalog.repo_key_of(p)) {
							Ok(item) => { ..p.meta, description: Catalog.to_missing(item.description), tags: item.tags, license: Catalog.to_missing(item.license), ratings: item.ratings }
							Err(_) => { ..p.meta, description: Err(Missing), tags: [], license: Err(Missing), ratings: [] }
						}
						{ ..p, meta }
					},
				),
			}
		}
	}

	## Slice 322, S-82: no field of a `package.toml`.
	no_file : About.File
	no_file = { description: Err(None), tags: [], license: Err(None), docs: Err(None), module_docs: Err(None) }

	## Slice 322, S-83: keeps the `about` of the fetched hashes in their facts, then joins the file fields of the shown version of each package with the GitHub fields of `meta` (R-MD1).
	## The cron calls it after `apply_about`.
	apply_files : Catalog.Data, List({ hash : Str, about : About.File }) -> Catalog.Data
	apply_files = |data, files| {
		var $by_hash = Dict.empty()
		for f in files {
			$by_hash = $by_hash.insert(f.hash, f.about)
		}
		by_hash = $by_hash
		stored = data.entries.map(
			|p| {
				versions = p.versions.map(
					|v| match (v.facts, by_hash.get(v.hash)) {
						(Ok(facts), Ok(about)) => { ..v, facts: Ok({ ..facts, about }) }
						_ => v
					},
				)
				{ ..p, versions }
			},
		)
		{
			entries: stored.map(
				|p| {
					file = Catalog.file_of(p)
					meta = p.meta
					joined = {
						..meta,
						description: match file.description {
							Ok(text) => Ok(text)
							Err(_) => meta.description
						},
						tags: if (file.tags.is_empty()) meta.tags else file.tags,
						license: match file.license {
							Ok(text) => Ok(text)
							Err(_) => meta.license
						},
					}
					{ ..p, meta: joined }
				},
			),
		}
	}

	## Slice 322, S-84: the file fields of the version that the page shows (`shown_version`). `no_file` when it has none.
	file_of : Catalog.Package -> About.File
	file_of = |p| match Catalog.shown_version(p) {
		Ok(v) => match v.facts {
			Ok(f) => f.about
			Err(_) => Catalog.no_file
		}
		Err(_) => Catalog.no_file
	}

	## Slice 322, S-88: the homepage of each repository of `GET /v1/repos`: the key is `owner/repo` in lower case (as `apply_about`), the value the homepage that `ModuleDocs.homepage` takes.
	## An item with no homepage, or a homepage that H1 refuses, is not in the dict.
	homes_of : List(About.Item) -> Dict(Str, Str)
	homes_of = |items| {
		var $homes = Dict.empty()
		for item in items {
			match ModuleDocs.homepage(item.homepage ?? "") {
				Ok(home) => {
					$homes = $homes.insert(item.name.with_ascii_lowercased(), home)
				}
				Err(_) => {}
			}
		}
		$homes
	}

	## Slice 322, S-88: the checks of this run. For each package, in the order of `data`: the version that the page shows (`shown_version`), when it has facts, its file has no
	## `module_docs` that `ModuleDocs.check` takes, its repository has a homepage in `homes`, `Docs.due` is true, and `Docs.probes` of its first exposed module is not empty.
	## At most `Docs.run_limit` items. A hash is in the list at most once.
	docs_due : Catalog.Data, Dict(Str, Str), U64 -> List({ hash : Str, homepage : Str, probes : List(Docs.Probe) })
	docs_due = |data, homes, now| {
		var $out = []
		for p in data.entries {
			if $out.len() < Docs.run_limit {
				match Catalog.docs_check(p, homes, now) {
					Ok(item) => {
						if !$out.any(|o| o.hash == item.hash) {
							$out = $out.append(item)
						}
					}
					Err(_) => {}
				}
			}
		}
		$out
	}

	## S-88: the result of the checks of one hash, `Unchecked` for none.
	derived_of : Catalog.Data, Str -> Docs.Derived
	derived_of = |data, hash| match data.entries.join_map(|p| p.versions).find_first(|v| v.hash == hash) {
		Ok(v) => match v.facts {
			Ok(f) => f.derived
			Err(_) => Unchecked
		}
		Err(_) => Unchecked
	}

	## The check of one package, or `Err(None)` when it needs none (S-88).
	docs_check : Catalog.Package, Dict(Str, Str), U64 -> Try({ hash : Str, homepage : Str, probes : List(Docs.Probe) }, [None])
	docs_check = |p, homes, now| {
		v = Catalog.shown_version(p)?
		f = v.facts.map_err(|_| None)?
		if ModuleDocs.check(f.about.module_docs ?? "").is_ok() {
			return Err(None)
		}
		home = homes.get(Catalog.repo_key_of(p)).map_err(|_| None)?
		if !Docs.due(f.derived, home, now) {
			return Err(None)
		}
		first = f.exposed.first().map_err(|_| None)?
		probes = Docs.probes(home, { version: v.version, name: first })
		if (probes.is_empty()) Err(None) else Ok({ hash: v.hash, homepage: home, probes })
	}

	## Slice 322, S-88: keeps the result of the checks of each hash in its facts. A hash that no version has changes nothing; a version with no facts gets none.
	apply_docs : Catalog.Data, List({ hash : Str, derived : Docs.Derived }) -> Catalog.Data
	apply_docs = |data, results| {
		var $by_hash = Dict.empty()
		for r in results {
			$by_hash = $by_hash.insert(r.hash, r.derived)
		}
		by_hash = $by_hash
		{
			entries: data.entries.map(
				|p| {
					versions = p.versions.map(
						|v| match (v.facts, by_hash.get(v.hash)) {
							(Ok(facts), Ok(derived)) => { ..v, facts: Ok({ ..facts, derived }) }
							_ => v
						},
					)
					{ ..p, versions }
				},
			),
		}
	}

	## S-78.
	rating_of : Catalog.Package -> U64
	rating_of = |p| p.meta.ratings.fold(0, |sum, r| sum + r.count)

	to_missing : Try(Str, _) -> Try(Str, [Missing])
	to_missing = |t| match t {
		Ok(x) => Ok(x)
		Err(_) => Err(Missing)
	}

	## S-62.
	about_after : About.Page -> Try(Str, [Done])
	about_after = |page| if (page.more) match page.repos.last() {
		Ok(item) => Ok(item.name)
		Err(_) => Err(Done)
	} else Err(Done)

	## S-12.
	missing_hashes : Catalog.Data, List(Release.Row) -> List(Str)
	missing_hashes = |old, releases| {
		var $seen = Dict.empty()
		for p in old.entries {
			for v in p.versions {
				$seen = $seen.insert(v.hash, Bool.True)
			}
		}
		var $out = []
		for r in releases {
			if Catalog.item_of(r).is_ok() and $seen.get(r.hash).is_err() {
				$seen = $seen.insert(r.hash, Bool.True)
				$out = $out.append(r.hash)
			}
		}
		$out
	}

	## S-74.
	page_rows : Index.Page -> List(Release.Row)
	page_rows = |page| page.releases.concat(page.apps)

	## S-75.
	page_after : Index.Page, U64 -> U64
	page_after = |page, after| Catalog.page_rows(page).fold(after, |m, r| U64.max(m, r.log_index))

	## S-1: the package of a name in any letter case.
	find : Catalog.Data, Str -> Try(Catalog.Package, [NotFound])
	find = |data, name| {
		key = name.with_ascii_lowercased()
		data.entries.find_first(|p| p.key == key).map_err(|_| NotFound)
	}

	## The version that the page shows: the newest one, or the highest one of a Gone package (S-6).
	shown_version : Catalog.Package -> Try(Catalog.Version, [None])
	shown_version = |p| match p.newest {
		Ok(v) => versions_find(p, v)
		Err(_) => p.versions.first().map_err(|_| None)
	}

	versions_find : Catalog.Package, Str -> Try(Catalog.Version, [None])
	versions_find = |p, v| p.versions.find_first(|x| x.version == v and Catalog.is_ok_state(x.state)).map_err(|_| None)

	deps_of : Catalog.Package -> List(Catalog.Dep)
	deps_of = |p| match Catalog.shown_version(p) {
		Ok(v) => match v.facts {
			Ok(f) => f.deps
			Err(_) => []
		}
		Err(_) => []
	}

	## S-18.
	dependencies : Catalog.Data, Catalog.Package -> List(Catalog.DepView)
	dependencies = |data, p| Catalog.deps_of(p).map(
		|d| {
			link = match Catalog.find(data, d.name) {
				Ok(q) => Paths.package_path({ owner: q.owner, repo: q.repo, shown: q.shown }).map_err(|_| NoPage)
				Err(_) => Err(NoPage)
			}
			{ name: d.name, version: d.version, link }
		},
	)

	## S-19.
	used_by : Catalog.Data, Catalog.Package -> List(Catalog.Package)
	used_by = |data, p| data.entries.keep_if(
		|q| q.key != p.key and q.newest.is_ok() and Catalog.deps_of(q).any(|d| d.name.with_ascii_lowercased() == p.key),
	)

	## S-7, S-6: true when the package is in the search (newest version exists and it is not moved).
	listed : Catalog.Package -> Bool
	listed = |p| p.newest.is_ok() and p.moved.is_err()

	# ---- JSON (S-13, S-14) ----
	# An optional text is a list of zero or one text, so that the form has no null.

	## S-82: the member `about` of `package.toml`, each optional text as a list of 0 or 1 text.
	AboutWire : { description : List(Str), tags : List(Str), license : List(Str), docs : List(Str), module_docs : List(Str) }

	## S-88: `Docs.Derived` as `kind` (`found`, `absent`) with the members of `Found` and `Absent`; no item is `Unchecked`.
	DerivedWire : { kind : Str, homepage : Str, template : Str, at : U64 }

	## `about` and `derived` are lists of 0 or 1 item: a catalogue saved before slice 322 has none (S-82, S-88).
	FactsWire := { kind : Str, exposed : List(Str), target_names : List(Str), size : U64, deps : List(Catalog.Dep), about : List(Catalog.AboutWire) ?? [], derived : List(Catalog.DerivedWire) ?? [] }.{
		parser_for : _
		encoder_for : _
	}

	about_to_wire : About.File -> Catalog.AboutWire
	about_to_wire = |f| { description: Catalog.opt(f.description), tags: f.tags, license: Catalog.opt(f.license), docs: Catalog.opt(f.docs), module_docs: Catalog.opt(f.module_docs) }

	about_from_wire : List(Catalog.AboutWire) -> About.File
	about_from_wire = |l| match l.first() {
		Ok(w) => { description: Catalog.unopt_none(w.description), tags: w.tags, license: Catalog.unopt_none(w.license), docs: Catalog.unopt_none(w.docs), module_docs: Catalog.unopt_none(w.module_docs) }
		Err(_) => Catalog.no_file
	}

	derived_to_wire : Docs.Derived -> List(Catalog.DerivedWire)
	derived_to_wire = |d| match d {
		Unchecked => []
		Found(f) => [{ kind: "found", homepage: f.homepage, template: f.template, at: f.at }]
		Absent(a) => [{ kind: "absent", homepage: a.homepage, template: "", at: a.at }]
	}

	derived_from_wire : List(Catalog.DerivedWire) -> Docs.Derived
	derived_from_wire = |l| match l.first() {
		Ok(w) => match w.kind {
			"found" => Found({ homepage: w.homepage, template: w.template, at: w.at })
			"absent" => Absent({ homepage: w.homepage, at: w.at })
			_ => Unchecked
		}
		Err(_) => Unchecked
	}

	VersionWire : { version : Str, hash : Str, published_at : U64, state : Str, reason : Str, facts : List(Catalog.FactsWire) }

	## `tags` has a default: a catalogue saved before `tags` is read with `[]` (S-63).
	PackageWire := {
		key : Str,
		name : Str,
		owner : Str,
		repo : Str,
		shown : List(Str),
		prefix : Str,
		kind : Str,
		newest : List(Str),
		moved : List(Str),
		published_at : U64,
		modules : List(Str),
		target_names : List(Str),
		size : U64,
		siblings : List(Str),
		versions : List(Catalog.VersionWire),
		description : List(Str),
		tags : List(Str) ?? [],
		license : List(Str),
		ratings : List(About.Rating) ?? [],
	}.{
		parser_for : _
		encoder_for : _
	}

	opt : Try(Str, _) -> List(Str)
	opt = |t| match t {
		Ok(x) => [x]
		Err(_) => []
	}

	unopt : List(Str) -> Try(Str, [Missing])
	unopt = |l| match l.first() {
		Ok(x) => Ok(x)
		Err(_) => Err(Missing)
	}

	unopt_none : List(Str) -> Try(Str, [None])
	unopt_none = |l| match l.first() {
		Ok(x) => Ok(x)
		Err(_) => Err(None)
	}

	unopt_gone : List(Str) -> Try(Str, [Gone])
	unopt_gone = |l| match l.first() {
		Ok(x) => Ok(x)
		Err(_) => Err(Gone)
	}

	kind_text : Catalog.Kind -> Str
	kind_text = |k| match k {
		App => "app"
		Package => "package"
		Platform => "platform"
		Unknown => "unknown"
	}

	kind_from_text : Str -> Try(Catalog.Kind, [BadJson(Str)])
	kind_from_text = |t| match t {
		"app" => Ok(App)
		"package" => Ok(Package)
		"platform" => Ok(Platform)
		"unknown" => Ok(Unknown)
		other => Err(BadJson("unknown kind ${other}"))
	}

	version_to_wire : Catalog.Version -> Catalog.VersionWire
	version_to_wire = |v| {
		(state, reason) = match v.state {
			Ok => ("ok", "")
			Yanked(r) => ("yanked", r)
			Withdrawn(r) => ("withdrawn", r)
		}
		facts = match v.facts {
			Ok(f) => [Catalog.FactsWire.{ kind: Catalog.kind_text(Catalog.kind_of_code(f.kind)), exposed: f.exposed, target_names: f.target_names, size: f.size, deps: f.deps, about: [Catalog.about_to_wire(f.about)], derived: Catalog.derived_to_wire(f.derived) }]
			Err(_) => []
		}
		{ version: v.version, hash: v.hash, published_at: v.published_at, state, reason, facts }
	}

	version_from_wire : Catalog.VersionWire -> Try(Catalog.Version, [BadJson(Str)])
	version_from_wire = |w| {
		state = match w.state {
			"ok" => Ok(Ok)
			"yanked" => Ok(Yanked(w.reason))
			"withdrawn" => Ok(Withdrawn(w.reason))
			other => Err(BadJson("unknown state ${other}"))
		}?
		facts = match w.facts.first() {
			Err(_) => Ok(Err(Missing))
			Ok(f) => {
				kind = match f.kind {
					"app" => Ok(App)
					"package" => Ok(Package)
					"platform" => Ok(Platform)
					other => Err(BadJson("unknown artifact kind ${other}"))
				}?
				Ok(Ok({ kind, exposed: f.exposed, target_names: f.target_names, size: f.size, deps: f.deps, about: Catalog.about_from_wire(f.about), derived: Catalog.derived_from_wire(f.derived) }))
			}
		}?
		Ok({ version: w.version, hash: w.hash, published_at: w.published_at, state, facts })
	}

	package_to_wire : Catalog.Package -> Catalog.PackageWire
	package_to_wire = |p| Catalog.PackageWire.{
		key: p.key,
		name: p.name,
		owner: p.owner,
		repo: p.repo,
		shown: Catalog.opt(p.shown),
		prefix: p.prefix,
		kind: Catalog.kind_text(p.kind),
		newest: Catalog.opt(p.newest),
		moved: Catalog.opt(p.moved),
		published_at: p.published_at,
		modules: p.modules,
		target_names: p.target_names,
		size: p.size,
		siblings: p.siblings,
		versions: p.versions.map(Catalog.version_to_wire),
		description: Catalog.opt(p.meta.description),
		tags: p.meta.tags,
		license: Catalog.opt(p.meta.license),
		ratings: p.meta.ratings,
	}

	package_from_wire : Catalog.PackageWire -> Try(Catalog.Package, [BadJson(Str)])
	package_from_wire = |w| {
		kind = Catalog.kind_from_text(w.kind)?
		versions = w.versions.map_try(|v| Catalog.version_from_wire(v))?
		Ok({
			key: w.key,
			name: w.name,
			owner: w.owner,
			repo: w.repo,
			shown: Catalog.unopt_none(w.shown),
			prefix: w.prefix,
			kind,
			newest: Catalog.unopt_gone(w.newest),
			moved: Catalog.unopt_none(w.moved),
			published_at: w.published_at,
			modules: w.modules,
			target_names: w.target_names,
			size: w.size,
			siblings: w.siblings,
			versions,
			meta: {
				description: Catalog.unopt(w.description),
				tags: w.tags,
				license: Catalog.unopt(w.license),
				ratings: w.ratings,
			},
		})
	}

	## S-13.
	to_json : Catalog.Data -> Str
	to_json = |data| {
		entries : List(Catalog.PackageWire)
		entries = data.entries.map(Catalog.package_to_wire)
		"{\"schema\":${Catalog.schema.to_str()},\"entries\":${Json.to_str(entries)}}"
	}

	## S-13: `OtherSchema` carries the number that was found.
	from_json : Str -> Try(Catalog.Data, [BadJson(Str), OtherSchema(U64)])
	from_json = |text| {
		head : Try({ schema : U64 }, _)
		head = Json.parse(text)
		found = head.map_err(|e| BadJson(Str.inspect(e)))?
		if found.schema != Catalog.schema {
			Err(OtherSchema(found.schema))
		} else {
			full : Try({ schema : U64, entries : List(Catalog.PackageWire) }, _)
			full = Json.parse(text)
			wire = full.map_err(|e| BadJson(Str.inspect(e)))?
			entries = wire.entries.map_try(|p| Catalog.package_from_wire(p))?
			Ok({ entries: entries })
		}
	}
}
