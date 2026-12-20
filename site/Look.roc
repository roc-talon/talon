import lib.Catalog
import lib.Facet
import lib.Paths
import lib.Search

## Small pure helpers of the templates: the facet marks, the texts of the search page, the links of its filters.
Look :: [].{

	Piece : { id : U64, points : Str, paint : Str }

	## The facet mark of a package, ready for `<polygon>`.
	mark : Catalog.Kind, Str -> List(Look.Piece)
	mark = |kind, name| Facet.facets(kind, name).map_with_index(
		|p, i| { id: i, points: Str.join_with(p.points.map(|(x, y)| "${Look.tenths(x)},${Look.tenths(y)}"), " "), paint: p.paint },
	)

	## A number of tenths as text: 125 is `12.5`, 120 is `12`, -5 is `-0.5`.
	tenths : I64 -> Str
	tenths = |n| {
		sign = if (n < 0) "-" else ""
		m = n.abs()
		if (m % 10 == 0) "${sign}${(m // 10).to_str()}" else "${sign}${(m // 10).to_str()}.${(m % 10).to_str()}"
	}

	## The link of a tag on the package page: the search for the tag (R-MD8, S-21).
	tag_path : Str -> Str
	tag_path = |tag| Search.to_url({ ..Search.default_query, q: tag })

	## The decoded parameters of a query string: `+` is a space. A pair with a bad escape is left out.
	pairs : Str -> List((Str, Str))
	pairs = |text| text.drop_prefix("?").split_on("&").keep_oks(
		|part| {
			(name, value) = match part.split_first("=") {
				Ok({ before, after }) => (before, after)
				Err(_) => (part, "")
			}
			n = Look.decode(name)?
			v = Look.decode(value)?
			if (n == "") Err(NoMatch) else Ok((n, v))
		},
	)

	decode : Str -> Try(Str, [NoMatch])
	decode = |s| Paths.decode(s.replace_each("+", " "))

	count : U64, Str, Str -> Str
	count = |n, one, many| "${n.to_str()} ${if (n == 1) one else many}"

	kind_count : Search.Kind, U64 -> Str
	kind_count = |kind, n| match kind {
		All => Look.count(n, "package, platform or tool", "packages, platforms and tools")
		Packages => Look.count(n, "package", "packages")
		Platforms => Look.count(n, "platform", "platforms")
		Tools => Look.count(n, "tool", "tools")
	}

	## The heading of the search page.
	heading : Search.Query, U64 -> Str
	heading = |query, total| {
		q = query.q.trim()
		if q == "" {
			Look.kind_count(query.kind, total)
		} else if total == 0 {
			"Nothing found for “${q}”"
		} else {
			"${Look.count(total, "result", "results")} for “${q}”"
		}
	}

	searching : Search.Query -> Str
	searching = |query| {
		q = query.q.trim()
		if (q == "") "Loading the packages" else "Searching for “${q}”"
	}

	title : Search.Query -> Str
	title = |query| {
		q = query.q.trim()
		if q != "" {
			"${q} - Talon search"
		} else match query.kind {
			All => "All packages - Talon"
			Packages => "Packages - Talon"
			Platforms => "Platforms - Talon"
			Tools => "Tools - Talon"
		}
	}

	## The filter and sort links keep the rest of the query and go to page 1.
	with_kind : Search.Query, Search.Kind -> Str
	with_kind = |query, kind| Search.to_url({ ..query, kind, page: 1 })

	with_sort : Search.Query, Search.Sort -> Str
	with_sort = |query, sort| Search.to_url({ ..query, sort, page: 1 })

	with_page : Search.Query, U64 -> Str
	with_page = |query, page| Search.to_url({ ..query, page })

	kind_param : Search.Kind -> Str
	kind_param = |k| match k {
		All => ""
		Packages => "packages"
		Platforms => "platforms"
		Tools => "tools"
	}

	sort_param : Search.Sort -> Str
	sort_param = |s| match s {
		Popular => crash "todo"
		Relevance => ""
		Newest => "newest"
		Name => "name"
	}

	## `1 to 24 of 37`.
	range : U64, U64 -> Str
	range = |page, total| {
		first = (page - 1) * Search.page_size + 1
		last = U64.min(page * Search.page_size, total)
		if (first == last) "${last.to_str()} of ${total.to_str()}" else "${first.to_str()} to ${last.to_str()} of ${total.to_str()}"
	}

	## How many items the next page has, 0 for none.
	next_count : U64, U64 -> U64
	next_count = |page, total| {
		seen = page * Search.page_size
		if (seen >= total) 0 else U64.min(total - seen, Search.page_size)
	}
}

expect Look.tenths(125) == "12.5"
expect Look.tenths(120) == "12"
expect Look.tenths(-5) == "-0.5"
expect Look.range(1, 37) == "1 to 24 of 37"
expect Look.range(2, 37) == "25 to 37 of 37"
expect Look.range(2, 25) == "25 of 25"
expect Look.next_count(1, 37) == 13
expect Look.next_count(2, 37) == 0
expect Look.next_count(1, 24) == 0
expect Look.heading({ ..Search.default_query, q: "roc" }, 1) == "1 result for “roc”"
expect Look.heading({ ..Search.default_query, kind: Platforms }, 2) == "2 platforms"
expect Look.with_kind({ ..Search.default_query, q: "a b", page: 3 }, Tools) == "/search?q=a%20b&kind=tools"
expect Look.mark(App, "a/b").len() > 0
expect Look.pairs("?q=a+b%26&kind=tools&x&bad=%zz") == [("q", "a b&"), ("kind", "tools"), ("x", "")]
expect Look.pairs("") == []
