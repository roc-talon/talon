import lib.Catalog
import lib.Docs
import lib.CompatView
import lib.Paths
import lib.Search
import lib.Words
import records.Artifact
import records.Closure
import records.Code
import records.ModuleDocs
import Api

## The answers of the routes, made from the catalogue. Pure. The Worker imports it, the browser does not.
Make :: [].{

	path_of : Catalog.Package -> Str
	path_of = |p| Paths.package_path({ owner: p.owner, repo: p.repo, shown: p.shown }) ?? "/"

	to_missing : Try(Str, _) -> Try(Str, [Missing])
	to_missing = |t| t.map_err(|_| Missing)

	## The version of the page: the newest one, or the highest one of a package that is gone (S-6).
	version_of : Catalog.Package -> Str
	version_of = |p| p.newest ?? (p.versions.first().map_ok(|v| v.version) ?? "")

	card : Catalog.Package, U64 -> Api.Card
	card = |p, now| {
		name: p.name,
		owner: p.owner,
		repo: p.repo,
		shown: p.shown ?? "",
		path: Make.path_of(p),
		kind: p.kind,
		fact: Words.kind_fact({ kind: p.kind, modules: p.modules, target_names: p.target_names }),
		version: Make.version_of(p),
		date: Words.date(p.published_at),
		age: Words.age({ now, then: p.published_at }),
		description: p.meta.description,
		module_text: Err(Missing),
		rating: Words.rating_text(p.meta.ratings).map_err(|_| Missing),
	}

	## The home page: the counts, and the 6 newest packages with at most one of each repository.
	home : Catalog.Data, U64 -> Api.Home
	home = |data, now| {
		counts = Search.run(data, Search.default_query).counts
		newest = data.entries.keep_if(Catalog.listed).sort_with(|a, b| if (a.published_at > b.published_at) Before else if (a.published_at < b.published_at) After else Make.main_first(a, b))
		var $recent = []
		for p in newest {
			if $recent.len() < 6 and !$recent.any(|r| Catalog.repo_key_of(r) == Catalog.repo_key_of(p)) {
				$recent = $recent.append(p)
			}
		}
		{ pkgs: counts.pkgs, plats: counts.plats, tools: counts.tools, recent: $recent.map(|p| Make.card(p, now)) }
	}

	## Of one repository, published at the same time: the package with no shown part, then one whose shown part is in the repository name (boink of roc-boink), then the one with the most modules.
	main_first : Catalog.Package, Catalog.Package -> [Before, Same, After]
	main_first = |a, b|
		if a.shown.is_err() != b.shown.is_err() {
			if (a.shown.is_err()) Before else After
		} else if Make.named_as_repo(a) != Make.named_as_repo(b) {
			if (Make.named_as_repo(a)) Before else After
		} else if a.modules.len() != b.modules.len() {
			if (a.modules.len() > b.modules.len()) Before else After
		} else {
			Same
		}

	named_as_repo : Catalog.Package -> Bool
	named_as_repo = |p| match p.shown {
		Ok(shown) => p.repo.contains(shown)
		Err(_) => Bool.True
	}

	found : Catalog.Data, Search.Query, U64 -> Api.Found
	found = |data, query, now| {
		r = Search.run(data, query)
		{
			items: r.items.map(|p| { ..Make.card(p, now), module_text: Make.to_missing(Words.exposes_text({ hits: Search.module_hits(p, query.q), total: p.modules.len() })) }),
			total: r.total,
			all: r.counts.all,
			pkgs: r.counts.pkgs,
			plats: r.counts.plats,
			tools: r.counts.tools,
			hint: if (r.counts.all == 0) Make.hint(data, query.q) else Err(Missing),
		}
	}

	## The longest start of the first word (3 bytes or more) that finds something, for a search with no results.
	hint : Catalog.Data, Str -> Try(Str, [Missing])
	hint = |data, q| {
		word = q.trim().split_on(" ").first() ?? ""
		bytes = word.to_utf8()
		var $n = U64.min(bytes.len(), 24)
		var $out = Err(Missing)
		while $n >= 3 and $out.is_err() {
			part = Str.from_utf8(bytes.take_first($n)) ?? ""
			if part != "" and Search.run(data, { ..Search.default_query, q: part }).total > 0 {
				$out = Ok(part)
			}
			$n = $n - 1
		}
		$out
	}

	row : Catalog.Package, Str -> Api.Row
	row = |p, note| { name: p.name, note, path: Ok(Make.path_of(p)), kind: p.kind }

	## A link of the registry is used only when it is an https URL of GitHub.
	safe_url : Try(Str, _) -> Try(Str, [Missing])
	safe_url = |t| match t {
		Ok(u) => if (u.starts_with("https://github.com/")) Ok(u) else Err(Missing)
		Err(_) => Err(Missing)
	}

	## S-85: the `docs` of the file. Only an https URL with a host, and no space or control byte.
	https_url : Try(Str, _) -> Try(Str, [Missing])
	https_url = |t| match t {
		Ok(u) => {
			rest = u.drop_prefix("https://")
			if (u.starts_with("https://") and !rest.is_empty() and !rest.starts_with("/") and !u.to_utf8().any(|b| b < 33 or b == 127)) Ok(u) else Err(Missing)
		}
		Err(_) => Err(Missing)
	}

	## S-85, S-89: the modules of the page, with the link of each when the template (the key of the file, else the derived one) gives one.
	modules_of : Catalog.Package -> List(Api.Module)
	modules_of = |p| {
		file = Catalog.file_of(p)
		version = Catalog.shown_version(p)
		derived = match version {
			Ok(v) => match v.facts {
				Ok(f) => f.derived
				Err(_) => Unchecked
			}
			Err(_) => Unchecked
		}
		template = Docs.template_of(file, derived)
		p.modules.map(
			|name| {
				url = match (template, version) {
					(Ok(t), Ok(v)) => ModuleDocs.link(t, { version: v.version, name }).map_err(|_| Missing)
					_ => Err(Missing)
				}
				{ name, url }
			},
		)
	}

	## The key of a release in the list of URLs.
	url_key : { name : Str, version : Str, hash : Str } -> Str
	url_key = |r| "${r.name.with_ascii_lowercased()} ${r.version} ${r.hash}"

	systems_order : List(Str)
	systems_order = ["macOS", "Linux", "Windows", "OpenBSD", "WebAssembly"]

	## The targets in words: by system, then by name.
	runs_on : List(Str) -> List(Str)
	runs_on = |names| {
		known = Make.systems_order.join_map(|s| names.keep_if(|n| Words.target_system(n) == Ok(s)).map(Words.target_name).sort_with(|a, b| Artifact.compare(a, b)))
		known.concat(names.keep_if(|n| Words.target_system(n).is_err()))
	}

	## The line of the app header: `parser: "https://..."`.
	header_line : Catalog.Package, Try(Str, [Missing]) -> Try(Str, [Missing])
	header_line = |p, url| match (p.kind, url) {
		(Platform, Ok(u)) => Ok("pf: platform \"${u}\",")
		(Package, Ok(u)) => Ok("${Make.alias(p.shown ?? p.repo)}: \"${u}\",")
		_ => Err(Missing)
	}

	alias : Str -> Str
	alias = |name| name.drop_prefix("roc-").replace_each("-", "_").replace_each(".", "_").with_ascii_lowercased()

	## `urls`: the download URL of each release (`url_key`). `compat`: made apart, it can fail.
	pkg : Catalog.Data, Catalog.Package, { now : U64, urls : Dict(Str, Str), compat : Api.Compat } -> Api.Pkg
	pkg = |data, p, o| {
		version = Make.version_of(p)
		url_of = |v| Make.safe_url(o.urls.get(Make.url_key({ name: p.name, version: v.version, hash: v.hash })))
		shown_version = Catalog.shown_version(p)
		url = match shown_version {
			Ok(v) => url_of(v)
			Err(_) => Err(Missing)
		}
		moved = match p.moved {
			Ok(to) => match Catalog.find(data, to) {
				Ok(q) => Ok(Make.row(q, ""))
				Err(_) => Ok({ name: to, note: "", path: Err(Missing), kind: p.kind })
			}
			Err(_) => Err(Missing)
		}
		file = Catalog.file_of(p)
		kind_of = |name| Catalog.find(data, name).map_ok(|q| q.kind) ?? Package
		{
			card: { ..Make.card(p, o.now), version },
			gone: p.newest.is_err(),
			moved,
			install: Make.to_missing(Words.install_command(p.kind, p.name)),
			header_line: Make.header_line(p, url),
			readme: p.meta.readme,
			docs: Make.https_url(file.docs),
			license: p.meta.license,
			tags: p.meta.tags,
			downloads: Err(Missing),
			repo_url: "https://github.com/${Paths.encode(p.owner)}/${Paths.encode(p.repo)}",
			hash: shown_version.map_ok(|v| v.hash) ?? "",
			size: if (p.size == 0) "" else Words.size(p.size),
			runs_on: Make.runs_on(p.target_names),
			modules: Make.modules_of(p),
			deps: Catalog.dependencies(data, p).map(|d| { name: d.name, note: d.version, path: Make.to_missing(d.link), kind: kind_of(d.name) }),
			users: Catalog.used_by(data, p).map(|q| Make.row(q, Make.version_of(q))),
			siblings: p.siblings.keep_oks(|name| Catalog.find(data, name)).map(|q| { ..Make.row(q, q.name), name: q.shown ?? q.repo }),
			versions: p.versions.map(
				|v| {
					(state, why) = match v.state {
						Ok => ("", "")
						Yanked(r) => ("Yanked", r)
						Withdrawn(r) => ("Withdrawn", r)
					}
					{ version: v.version, date: Words.date(v.published_at), state, why, url: url_of(v) }
				},
			),
			compat: o.compat,
		}
	}

	## The versions that the page asks test results for: the 13 highest that are not yanked or withdrawn.
	tested_versions : Catalog.Package -> List(Catalog.Version)
	tested_versions = |p| p.versions.keep_if(|v| Catalog.is_ok_state(v.state)).take_first(13)

	## The members of `GET /v1/artifacts/{hash}/compat` (Registry R-AP4) that the page needs.
	RunWire : { target : Str, source : Str, result : Str, from : Str, to : Str }

	runs_of : Str, Str -> Try(List(Closure.Run), [BadJson(Str)])
	runs_of = |hash, text| {
		parsed : Try({ runs : List(Make.RunWire) }, _)
		parsed = Json.parse(text)
		w = parsed.map_err(|e| BadJson(Str.inspect(e)))?
		w.runs.map_try(
			|r| {
				result = Code.result_from_str(r.result).map_err(|_| BadJson("result ${r.result}"))?
				source = if (r.source == "author") Author else Bot
				Ok({ hash, target: r.target, source, result, error_digest: Err(None), from: r.from, to: r.to })
			},
		)
	}

	compat : { newest : Str, axis : List(Str), entries : List(CompatView.Entry) } -> Api.Compat
	compat = |o| match CompatView.table(o) {
		NothingTested => NothingTested
		Tested(t) => {
			# S-90: the rows are the entries with state Ok, so the first such entry of a version is its row.
			marks = |version| match o.entries.find_first(|e| e.version == version and e.state == Ok) {
				Ok(e) => CompatView.stable(e.runs)
				Err(_) => []
			}
			Tested({ from: t.from, to: t.to, verdict: Make.to_missing(t.verdict), rows: t.rows.map(|r| { version: r.version, bars: r.bars, lines: r.lines, stable: marks(r.version) }) })
		}
	}

	## The time axis: the tags `nightly-YYYY-MM-DD-<sha>` of the toolchains, oldest first, each once.
	axis : List(Str) -> List(Str)
	axis = |tags| {
		var $out = []
		for t in tags.keep_if(|t| t.starts_with("nightly-") and t.count_utf8_bytes() == 26).sort_with(|a, b| Artifact.compare(a, b)) {
			if $out.last() != Ok(t) {
				$out = $out.append(t)
			}
		}
		$out
	}

	## The catalogue without the versions: what the home page and the search need. It is small, so each request reads it fast.
	light : Catalog.Data -> Catalog.Data
	light = |data| { entries: data.entries.map(|p| { ..p, versions: p.versions.take_first(0), siblings: [], meta: { ..p.meta, readme: Err(Missing), examples: Err(Missing) } }) }

	## The releases in the order of the fetches of the facts: first the newest release of each group, then the others, newest first.
	## So the first run of an empty catalogue has the newest version of each package.
	fetch_order : List({ group : Str, hash : Str, log_index : U64, ..r }) -> List({ group : Str, hash : Str, log_index : U64, ..r })
	fetch_order = |rows| {
		sorted = rows.sort_with(|a, b| if (a.log_index > b.log_index) Before else if (a.log_index < b.log_index) After else Same)
		var $seen = Set.empty()
		var $first = []
		var $rest = []
		for r in sorted {
			if $seen.contains(r.group) {
				$rest = $rest.append(r)
			} else {
				$seen = $seen.insert(r.group)
				$first = $first.append(r)
			}
		}
		$first.concat($rest)
	}
}

expect Make.axis(["nightly-2026-11-02-aaaaaaa", "x", "nightly-2026-11-01-aaaaaaa", "nightly-2026-11-02-aaaaaaa"]) == ["nightly-2026-11-01-aaaaaaa", "nightly-2026-11-02-aaaaaaa"]
expect Make.safe_url(Ok("https://github.com/a/b")) == Ok("https://github.com/a/b")
expect Make.safe_url(Ok("javascript:alert(1)")) == Err(Missing)
expect Make.safe_url(Ok("https://github.com.evil.example/a")) == Err(Missing)
expect Make.alias("roc-date-time") == "date_time"
expect Make.runs_on(["x64win", "arm64mac", "strange", "x64mac"]) == ["macOS, Apple silicon", "macOS, Intel", "Windows, x64", "strange"]
expect Make.fetch_order([{ group: "a", hash: "1", log_index: 1 }, { group: "a", hash: "2", log_index: 2 }, { group: "b", hash: "3", log_index: 0 }]).map(|r| r.hash) == ["2", "3", "1"]
expect Make.hint(Catalog.empty, "graphql") == Err(Missing)
expect Make.runs_of("h", "{\"hints\":[],\"runs\":[{\"error_digest\":null,\"from\":\"a\",\"to\":\"b\",\"hash\":\"h\",\"result\":\"pass\",\"source\":\"bot\",\"target\":\"any\"}]}").map_ok(|l| l.len()) == Ok(1)
expect Make.runs_of("h", "{\"runs\":[{\"from\":\"a\",\"to\":\"b\",\"result\":\"odd\",\"source\":\"bot\",\"target\":\"any\"}]}").is_err()

# S-58, S-32: `module_text`. `found` fills it from the modules that match the query; `home` and `card` give `Err(Missing)`.
# (`Fx` is not in reach of this file, so the hand-made package is built here.)
expect {
	base : Catalog.Package
	base = { key: "a/db", name: "a/db", owner: "a", repo: "db", shown: Err(None), prefix: "", kind: Package, newest: Ok("1.0.0"), moved: Err(None), published_at: 10, modules: ["Sqlite", "SqlMigration", "Other"], target_names: [], size: 0, siblings: [], versions: [], meta: { description: Err(Missing), tags: [], readme: Err(Missing), examples: Err(Missing), license: Err(Missing), ratings: [] } }
	texts = |p, q| Make.found({ entries: [p] }, { ..Search.default_query, q }, 20).items.map(|c| c.module_text)
	named = { ..base, key: "a/sql", name: "a/sql", repo: "sql" }
	described = { ..base, meta: { ..base.meta, description: Ok("A database.") } }
	# a prefix finds the modules; the rest counts the other modules.
	texts(base, "sql") == [Ok("Exposes Sqlite, SqlMigration and 1 more.")]
		and texts(base, "sqlite") == [Ok("Exposes Sqlite and 2 more.")]
		# all modules match: no rest.
		and texts({ ..base, modules: ["Sqlite", "SqlMigration"] }, "sql") == [Ok("Exposes Sqlite and SqlMigration.")]
		# a package that matches by its name also lists its modules.
		and texts(named, "sql") == [Ok("Exposes Sqlite, SqlMigration and 1 more.")]
		# a package with a description gets the text too.
		and texts(described, "sql") == [Ok("Exposes Sqlite, SqlMigration and 1 more.")]
		# an empty query: no text. The name matches and no module does: no text.
		and texts(base, "") == [Err(Missing)]
		and texts(base, "db") == [Err(Missing)]
		# home and card: no text.
		and Make.home({ entries: [base] }, 20).recent.map(|c| c.module_text) == [Err(Missing)]
		and Make.card(base, 20).module_text == Err(Missing)
}
