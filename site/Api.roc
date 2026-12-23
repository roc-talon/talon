import lib.Catalog
import ReadmeDoc

## The data that the Worker and the browser share: the answers of the routes under `/api/`, and the seed of the first page.
## All times and sizes are texts that the Worker made, so the browser shows the same words as the server.
Api :: [].{

	## One card of a grid. `shown` is "" when the package has no shown part. `path` is its page.
	Card : {
		name : Str,
		owner : Str,
		repo : Str,
		shown : Str,
		path : Str,
		kind : Catalog.Kind,
		fact : Str,
		version : Str,
		date : Str,
		age : Str,
		description : Try(Str, [Missing]),

		## S-58: only in a search result (`Make.found`), when a module matched the query.
		module_text : Try(Str, [Missing]),

		## S-79: the rating text (`12 GitHub stars`). `Err(Missing)` for no rating or 0.
		rating : Try(Str, [Missing]),
	}

	## Slice 322, S-85: one module of the page. `url` is the docs page of the module (`ModuleDocs.link`).
	Module : { name : Str, url : Try(Str, [Missing]) }

	## `GET /api/home`.
	Home : { pkgs : U64, plats : U64, tools : U64, recent : List(Api.Card) }

	## `GET /api/search?q=&kind=&sort=&page=`. `hint` is a shorter word that finds something, for a search with no results.
	Found : { items : List(Api.Card), total : U64, all : U64, pkgs : U64, plats : U64, tools : U64, hint : Try(Str, [Missing]) }

	## A row that names another package. `path` is missing when the package is not in the registry.
	Row : { name : Str, note : Str, path : Try(Str, [Missing]), kind : Catalog.Kind }

	## `state` is "" or `Yanked` or `Withdrawn`. `why` is the reason, "" for none.
	Version : { version : Str, date : Str, state : Str, why : Str, url : Try(Str, [Missing]) }

	Bar : { x : U64, width : U64, tall : Bool }

	## A stable compiler and its result (S-90).
	Mark : { version : Str, pass : Bool }

	## `lines`: the text of each run, now the tooltip of the row. `stable`: at most 2 marks, the older compiler first (S-90).
	CompatRow : { version : Str, bars : List(Api.Bar), lines : List(Str), stable : List(Api.Mark) }

	## `NoAnswer`: the registry did not answer, so the page leaves the part out and says so.
	Compat : [NoAnswer, NothingTested, Tested({ from : Str, to : Str, verdict : Try(Str, [Missing]), rows : List(Api.CompatRow) })]

	## Slice 325, S-92 and S-93: the README of the package page. `Absent`, `TooBig`, `Failed` and `Loading` show the stub (S-101). `Loading`: it is not ready, so the browser asks `GET /api/readme/packages/...`, which gives a bare `Api.Readme` (S-118, S-121).
	Readme : [Shown(ReadmeDoc.Doc), Absent, TooBig, Failed, Loading]

	## `GET /api/packages/{owner}/{repo}[/{shown}]`.
	Pkg : {
		card : Api.Card,

		## All releases are yanked or withdrawn.
		gone : Bool,
		moved : Try(Api.Row, [Missing]),
		install : Try(Str, [Missing]),
		header_line : Try(Str, [Missing]),
		readme : Api.Readme,

		license : Try(Str, [Missing]),

		## Slice 322, S-85: the `docs` of the `package.toml`, only an https URL with a host.
		docs : Try(Str, [Missing]),

		## The tags of the repository (R-MD1). Each links to the search for it (`Look.tag_path`).
		tags : List(Str),
		downloads : Try(Str, [Missing]),
		repo_url : Str,
		hash : Str,
		size : Str,
		runs_on : List(Str),

		## Slice 322, S-85: each exposed module, with the link to its docs page when the template gives one.
		modules : List(Api.Module),
		deps : List(Api.Row),
		users : List(Api.Row),
		siblings : List(Api.Row),
		versions : List(Api.Version),
		compat : Api.Compat,
	}

	## Why a page has no data. `Absent`: there is no such package.
	## Only the browser makes `NewVersion` and `Outdated` (S-114, S-115): it cannot read the answer. `NewVersion`: the page loads again now.
	Problem : [Offline, Broken, Absent, NewVersion, Outdated]

	Part : [NoPart, HomePart(Api.Home), FoundPart(Api.Found), PkgPart(Api.Pkg), ProblemPart(Api.Problem)]

	## The data of the first page. `key` is the key in the query cache of the browser, `at` the time (ms).
	Seed : { key : Str, at : I64, part : Api.Part }

	seed_text : Api.Seed -> Str
	seed_text = |s| Json.to_str(s)

	seed_of : Str -> Try(Api.Seed, [NoSeed])
	seed_of = |text| if (text == "") Err(NoSeed) else {
		parsed : Try(Api.Seed, _)
		parsed = Json.parse(text)
		parsed.map_err(|_| NoSeed)
	}

	card_key : Api.Card -> Str
	card_key = |c| c.name.with_ascii_lowercased()
}

expect {
	s : Api.Seed
	s = { key: "a", at: 5, part: ProblemPart(Absent) }
	Api.seed_of(Api.seed_text(s)) == Ok(s)
}
expect {
	card : Api.Card
	card = { name: "a/b", owner: "a", repo: "b", shown: "", path: "/packages/a/b", kind: App, fact: "Tool", version: "1.0.0", date: "2026-12-01", age: "today", description: Err(Missing), module_text: Ok("Exposes A."), rating: Ok("12 GitHub stars") }
	s : Api.Seed
	s = { key: "", at: 5, part: HomePart({ pkgs: 1, plats: 2, tools: 3, recent: [card] }) }
	Api.seed_of(Api.seed_text(s)) == Ok(s)
}
expect Api.seed_of("") == Err(NoSeed)
