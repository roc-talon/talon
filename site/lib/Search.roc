import records.Artifact
import Catalog
import Paths

## The search of the website. Pure. Rules S-20 to S-32. Only packages with `Catalog.listed` are searched (S-30).
##
## | Rule | Text |
## | --- | --- |
## | S-20 | `parse` reads decoded URL parameters (`(name, value)` pairs; the first `q`, `kind`, `sort`, `page` wins). `kind`: `all`, `packages`, `platforms`, `tools`. `sort`: `relevance`, `newest`, `name`. `page`: a decimal number from 1. A missing, unknown or bad value is the default (All, Relevance, 1, empty `q`). `q` is cut to 100 code points. |
## | S-21 | `to_query` prints the query parameters in the order `q`, `kind`, `sort`, `page`, joined by `&`, with no `?`. A default value is left out. `q` is percent-encoded (each byte but `A-Z a-z 0-9 - . _ ~` is `%XX`, upper case hex). `to_url` is `/search`, then `?` and the query when it is not empty. |
## | S-22 | The text of `q` is trimmed and in ASCII lower case, and split by spaces. Every word must match (S-23). |
## | S-23 | Rank of one word: 1 exact: the word is equal to the name, the repo part, the short part (repo without a leading `roc-`) or the shown part. 2 prefix: one of these starts with the word. 3: the name has the word inside. The ranks after the name are in S-64 and S-66. Else no match. The name is `Package.key`, the repo part is the repo, the shown part is `shown` in lower case. |
## | S-24 | The rank of a package is the rank of its worst word. |
## | S-25 | Relevance order: rank; then the main package of a repository (`shown` is `Err(None)`) before its prefixed packages; then the rating (S-78) high to low (slice 321); then `published_at` high to low; then `key` in byte order. |
## | S-26 | An empty query (no word) matches all packages. Relevance then means Newest. |
## | S-27 | `Newest`: `published_at` high to low, then `key`. `Name` (slice 321): the name with no owner in byte order, then the rating (S-78) high to low, then `key`. The name is, in lower case: the repo with no leading `roc-`, then the repo, then the shown part (the main package first). So `json` and `roc-json` are side by side, and the rating decides only between packages of different owners with the same name. `Newest` does not use the rating. |
## | S-28 | The kind filter: Packages, Platforms and Tools keep one kind (App is a Tool). Unknown kind shows only under All. `counts` (`all`, `pkgs`, `plats`, `tools`) are for the query and do not depend on the selected kind. |
## | S-29 | The page size is 24. `page` starts at 1. A page beyond the end has no items and the true `total`. `total` is the count of the selected kind. |
## | S-30 | A package that is not listed (Gone or moved) is not in the items and not in the counts. |
## | S-31 | The same catalogue and the same query give the same answer (no random order). |
## | S-64 | Ranks after the name (R-MD8, ASCII case-insensitive): a tag of the repository is equal to the word (the whole tag), a word of the description has the word inside (the description is split at spaces, so `json.` has `json`), an exposed module name starts with the word. The numbers are in S-66. |
## | S-66 | Ranks after the name (slice search-rank, R-MD8): 4 an exposed module is equal to the word, and a tag or the description matches too. 5 a tag. 6 the description. 7 an exposed module is equal to the word. 8 an exposed module name starts with the word. The packages of one repository share its description and tags, so the module says which package is meant. |
## | S-32 | `module_hits(p, q)` gives the names, in their original letter case and in the order of `p.modules`, of all modules of `p` whose name starts with a word of `q` (words as S-22, ASCII case-insensitive). It does not depend on the rank: a package that matches by its name also lists its matching modules. Empty query or no match: `[]`. A module is listed once. `Make.found` uses it for the text of the card (S-58). |
Search :: [].{

	Kind : [All, Packages, Platforms, Tools]

	## STUB of the test agent (slice 321, S-20): `Popular` is new; the code agent removes `Name` (an old link `sort=name` is Relevance) and makes Popular the default.
	Sort : [Popular, Relevance, Newest, Name]

	Query : { q : Str, kind : Search.Kind, sort : Search.Sort, page : U64 }

	Counts : { all : U64, pkgs : U64, plats : U64, tools : U64 }

	Result : { items : List(Catalog.Package), total : U64, counts : Search.Counts, page : U64 }

	## One searchable package: the lower-case texts are made once.
	Entry : { pkg : Catalog.Package, repo : Str, short : Str, shown : Str, mods : List(Str), tags : List(Str), words : List(Str), main : U64 }

	page_size : U64
	page_size = 24

	default_query : Search.Query
	default_query = { q: "", kind: All, sort: Relevance, page: 1 }

	## S-20: the first value of a name.
	first_of : List((Str, Str)), Str -> Try(Str, [NotFound])
	first_of = |params, name| match params.find_first(|p| p.0 == name) {
		Ok(p) => Ok(p.1)
		Err(_) => Err(NotFound)
	}

	## S-20: `q` cut to 100 code points (a byte that is not a continuation byte starts one).
	cut_q : Str -> Str
	cut_q = |q| {
		bytes = q.to_utf8()
		var $count = 0
		var $at = bytes.len()
		var $found = Bool.False
		var $i = 0
		for b in bytes {
			if b < 128 or b >= 192 {
				if $count == 100 and !$found {
					$at = $i
					$found = Bool.True
				}
				$count = $count + 1
			}
			$i = $i + 1
		}
		if ($found) Str.from_utf8_lossy(bytes.take_first($at)) else q
	}

	parse_page : Str -> U64
	parse_page = |text| {
		digits = !text.is_empty() and text.to_utf8().all(|b| b >= 48 and b <= 57)
		if digits {
			n = U64.from_str(text) ?? 1
			if (n == 0) 1 else n
		} else 1
	}

	parse : List((Str, Str)) -> Search.Query
	parse = |params| {
		q = Search.cut_q(Search.first_of(params, "q") ?? "")
		kind = match Search.first_of(params, "kind") {
			Ok("packages") => Packages
			Ok("platforms") => Platforms
			Ok("tools") => Tools
			_ => All
		}
		sort = match Search.first_of(params, "sort") {
			Ok("newest") => Newest
			Ok("name") => Name
			_ => Relevance
		}
		page = Search.parse_page(Search.first_of(params, "page") ?? "")
		{ q, kind, sort, page }
	}

	## S-21.
	to_query : Search.Query -> Str
	to_query = |query| {
		q_part = if (query.q.is_empty()) [] else ["q=${Paths.encode(query.q)}"]
		kind_part = match query.kind {
			All => []
			Packages => ["kind=packages"]
			Platforms => ["kind=platforms"]
			Tools => ["kind=tools"]
		}
		sort_part = match query.sort {
			Popular => crash "todo"
			Relevance => []
			Newest => ["sort=newest"]
			Name => ["sort=name"]
		}
		page_part = if (query.page == 1) [] else ["page=${query.page.to_str()}"]
		Str.join_with(q_part.concat(kind_part).concat(sort_part).concat(page_part), "&")
	}

	to_url : Search.Query -> Str
	to_url = |query| {
		text = Search.to_query(query)
		if (text.is_empty()) "/search" else "/search?${text}"
	}

	entry_of : Catalog.Package -> Search.Entry
	entry_of = |p| {
		repo = p.repo.with_ascii_lowercased()
		{
			pkg: p,
			repo,
			short: repo.drop_prefix("roc-"),
			shown: match p.shown {
				Ok(s) => s.with_ascii_lowercased()
				Err(_) => ""
			},
			mods: p.modules.map(|m| m.with_ascii_lowercased()),
			tags: p.meta.tags.map(|t| t.with_ascii_lowercased()),
			words: match p.meta.description {
				Ok(d) => d.with_ascii_lowercased().split_on(" ").keep_if(|x| !x.is_empty())
				Err(_) => []
			},
			main: match p.shown {
				Ok(_) => 1
				Err(_) => 0
			},
		}
	}

	## S-23: the rank of one word (1 best), 0 for no match.
	rank_word : Search.Entry, Str -> U64
	rank_word = |e, w| {
		key = e.pkg.key
		has_shown = e.pkg.shown.is_ok()
		if (key == w or e.repo == w or e.short == w or (has_shown and e.shown == w)) 1
		else if (key.starts_with(w) or e.repo.starts_with(w) or e.short.starts_with(w) or (has_shown and e.shown.starts_with(w))) 2
		else if (key.contains(w)) 3
		else {
			is_tag = e.tags.contains(w)
			in_text = e.words.any(|x| x.contains(w))
			is_mod = e.mods.any(|m| m == w)
			if (is_mod and (is_tag or in_text)) 4
			else if (is_tag) 5
			else if (in_text) 6
			else if (is_mod) 7
			else if (e.mods.any(|m| m.starts_with(w))) 8
			else 0
		}
	}

	## S-22: the words of a query text.
	words_of : Str -> List(Str)
	words_of = |text| text.trim().with_ascii_lowercased().split_on(" ").keep_if(|w| !w.is_empty())

	## S-32: the modules whose name starts with a word of the query, each once, in the order of the package.
	module_hits : Catalog.Package, Str -> List(Str)
	module_hits = |p, q| {
		words = Search.words_of(q)
		p.modules.fold(
			[],
			|acc, m| {
				low = m.with_ascii_lowercased()
				if (!acc.contains(m) and words.any(|w| low.starts_with(w))) acc.append(m) else acc
			},
		)
	}

	## S-24: the rank of the worst word, 0 when a word does not match. No word: 1.
	rank : Search.Entry, List(Str) -> U64
	rank = |e, words| {
		var $worst = 1
		for w in words {
			r = Search.rank_word(e, w)
			if r == 0 or $worst == 0 {
				$worst = 0
			} else if r > $worst {
				$worst = r
			}
		}
		$worst
	}

	newer_first : Catalog.Package, Catalog.Package -> [Before, Same, After]
	newer_first = |a, b| {
		if (a.published_at > b.published_at) Before
		else if (a.published_at < b.published_at) After
		else Artifact.compare(a.key, b.key)
	}

	in_kind : Search.Kind, Catalog.Kind -> Bool
	in_kind = |sel, k| match sel {
		All => Bool.True
		Packages => k == Package
		Platforms => k == Platform
		Tools => k == App
	}

	## S-22 to S-31.
	run : Catalog.Data, Search.Query -> Search.Result
	run = |data, query| {
		words = Search.words_of(query.q)
		ranked = data.entries.keep_if(|p| Catalog.listed(p)).keep_oks(
			|p| {
				e = Search.entry_of(p)
				r = Search.rank(e, words)
				if (r == 0) Err(NoMatch) else Ok({ e, r })
			},
		)
		count = |kind| ranked.count_if(|x| Search.in_kind(kind, x.e.pkg.kind))
		counts = { all: ranked.len(), pkgs: count(Packages), plats: count(Platforms), tools: count(Tools) }
		selected = ranked.keep_if(|x| Search.in_kind(query.kind, x.e.pkg.kind))
		sorted = match (query.sort, words.is_empty()) {
			(Popular, _) => crash "todo"
			(Name, _) => selected.sort_with(|a, b| Artifact.compare(a.e.pkg.key, b.e.pkg.key))
			(Newest, _) | (Relevance, Bool.True) => selected.sort_with(|a, b| Search.newer_first(a.e.pkg, b.e.pkg))
			(Relevance, Bool.False) => selected.sort_with(
				|a, b|
					if (a.r != b.r) (if (a.r < b.r) Before else After)
					else if (a.e.main != b.e.main) (if (a.e.main < b.e.main) Before else After)
					else Search.newer_first(a.e.pkg, b.e.pkg),
			)
		}
		total = sorted.len()
		items = if (query.page - 1 > total // Search.page_size) [] else sorted.drop_first((query.page - 1) * Search.page_size).take_first(Search.page_size).map(|x| x.e.pkg)
		{ items, total, counts, page: query.page }
	}
}
