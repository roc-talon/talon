## The handler of `GET /v1/repos` (Registry R-AP84, R-AP24, R-AP54, R-AP55, R-AP41; slice 312a, G8). The decisions are in `lib/About.roc` and `packages/records/About.roc` (pure, W0).
## This module only orders the effects. The tests are W2: `worker/tests/cases/about/`.
##
## `list!` flow (G8): `?after=<name>` (R-AP84), compared in lower case; no `after`: the first page. Then the read mechanism of the other list routes (`ToolchainRoutes.list!`: the Cache API of R-AP43 with the whole URL as the key,
## the session and `Talon-Bookmark` of R-AP41 row 5, the ETag and the 304 of R-AP54). ONE D1 call: the `repos` rows with state `active` (0) that have a `repo_about` row, joined with `names` (kind 3) for the name,
## `ORDER BY name` in byte order, `name > after`, `LIMIT 1001` (the page is 1000, the extra row gives `more`). `max-age=300`. No row: 200 with `{"repos":[],"more":false}`.
## Slice 321a (A5, A7): the same D1 call gives the rows of `repo_ratings` of each repository as one JSON column (a correlated subquery, sorted by provider in byte order). A rating with no `repo_about` row is not served.
import pf.Request
import pf.Response
import pf.D1
import pf.Sql
import pf.Cache
import lib.Problem
import lib.Reads
import records.About

AboutRoutes :: [].{

	## The error of a handler: the same form as `ReadRoutes.Error`.
	Error : [Refuse(Problem), Fault(Str)]

	## The most repositories of one page (G8, first guess).
	page_limit : U64
	page_limit = 1000

	## `GET /v1/repos?after=` (R-AP84).
	list! : Request => Try(Response, AboutRoutes.Error)
	list! = |req| {
		after = req.query("after").map_ok(|text| text.with_ascii_lowercased()) ?? ""
		key = req.url()
		bypass = Reads.bypass_cache({ cache_control: req.header("cache-control"), pragma: req.header("pragma") })
		hit = if (bypass) Err(NotFound) else Cache.default.get!(key).map_err(|_| NotFound)
		answer = match hit {
			Ok(cached) => cached
			Err(NotFound) => fresh!(req, key, after)?
		}
		Ok(conditional(answer, req.header("if-none-match")))
	}

	db = D1.binding("DB")

	## The `Cache-Control` of the 200 answer (R-AP84).
	cache_control : Str
	cache_control = "max-age=300"

	## One row of the read. `description` and `license` are NULL for none. `ratings` is a JSON array of `{"provider":..,"count":..}` (A5), `[]` for none.
	## Slice 322 (H3): `homepage` is NULL for none.
	Row : { name : Str, description : Try(Str, [Missing]), tags : Str, license : Try(Str, [Missing]), ratings : Str, homepage : Try(Str, [Missing]) }

	## A5: the ratings of the repository `a.repo`, by provider in byte order (the default collation BINARY). The inner `ORDER BY` gives the order of `json_group_array`.
	ratings_sql : Str
	ratings_sql = "(SELECT json_group_array(json_object('provider', x.provider, 'count', x.count)) FROM (SELECT provider, count FROM repo_ratings WHERE repo = a.repo ORDER BY provider) x) AS ratings"

	## The read: the `active` repositories that have a `repo_about` row, by name in byte order, one more than the page.
	sql : Str
	sql = "SELECT n.value AS name, a.description AS description, a.tags AS tags, a.license AS license, ${ratings_sql}, a.homepage AS homepage FROM repo_about a JOIN repos r ON r.repo = a.repo AND r.state = 0 JOIN names n ON n.id = a.repo AND n.kind = 3 WHERE n.value > ?1 ORDER BY n.value LIMIT ${(page_limit + 1).to_str()}"

	## A miss or a bypass: ONE D1 call, the 200 answer, and the Cache API (R-AP55).
	fresh! : Request, Str, Str => Try(Response, AboutRoutes.Error)
	fresh! = |req, key, after| {
		session = db.with_session!(Reads.session_of(req.header("talon-bookmark"))).map_err(|e| Fault(Str.inspect(e)))?
		results = session.batch!([Sql.stmt(sql, [after])]).map_err(|e| Fault(Str.inspect(e)))?
		first = match results {
			[one] => one
			_ => return Err(Fault("the repos read gave ${results.len().to_str()} results, not 1"))
		}
		rows : Try(List(AboutRoutes.Row), _)
		rows = first.all()
		found = rows.map_err(|e| Fault(Str.inspect(e)))?
		body = About.encode_page({ repos: found.take_first(page_limit).map(item_of), more: found.len() > page_limit }).to_utf8()
		res = Response.from_bytes(200, "application/json", body)
			.with_header("cache-control", cache_control)
			.with_header("etag", Reads.etag_of(body))
		Ok(Cache.default.put!(key, res) ?? res)
	}

	## A stored `tags` that is not a list of text (it cannot be, the Worker writes it) gives no tags. The same for `ratings`: a text that is not a list of ratings gives `[]`.
	item_of : AboutRoutes.Row -> About.Item
	item_of = |row| {
		tags : Try(List(Str), _)
		tags = Json.parse(row.tags)
		ratings : Try(List(About.Rating), _)
		ratings = Json.parse(row.ratings)
		{
			name: row.name,
			description: row.description.map_err(|_| None),
			tags: tags ?? [],
			license: row.license.map_err(|_| None),
			ratings: ratings ?? [],
			homepage: row.homepage.map_err(|_| None),
		}
	}

	## R-AP54: `If-None-Match` against the `ETag` of the answer. A match is 304 with `ETag` and `Cache-Control`, and no `Content-Type`.
	conditional : Response, Try(Str, [NotFound]) -> Response
	conditional = |answer, if_none_match| match (if_none_match, answer.header("etag")) {
		(Ok(wanted), Ok(etag)) if Reads.etag_matches(wanted, etag) =>
			Response.from_status(304).with_header("etag", etag).with_header("cache-control", cache_control)
		_ => answer
	}
}
