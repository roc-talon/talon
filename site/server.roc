app [event!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	lib: "lib/main.roc",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-cloudflare-workers/releases/download/0.0.13/Azj1xPoWJ9diRSuaPwhchcx1M1sHxtnbaH8M1CYam3NV.tar.zst",
	records: "../packages/records/main.roc",
	roc: "nightly-2026-12-16-0107675",
}

## The Worker half: one server render for each page request, the JSON routes of the browser, robots.txt and sitemap.xml, and the cron.
## The shell is the index.html that `boink build app.roc` wrote, so build the client first (build.sh).
import pf.Worker
import pf.Env
import pf.Log
import pf.Request
import pf.Response
import pf.Time
import html.Html
import lib.Catalog
import lib.Facet
import lib.Paths
import lib.Search
import lib.Words
import Api
import Head
import Look
import Make
import Registry
import Route
import Routes
import RoutesLayout
import Shell
import "dist/index.html" as shell : Str

## The build: the shell has the hashed names of all files of the client.
build_id : Str
build_id = Facet.seed(shell).to_str()

Site : { url : Str, index : Bool }

site! : () => Site
site! = || {
	url: (Env.var!("SITE_URL") ?? "https://roc-talon.org").drop_suffix("/"),
	index: (Env.var!("INDEXABLE") ?? "no") == "yes",
}

fetch! : Request => Try(Response, _)
fetch! = |req| {
	site = site!()
	res = match req.method() {
		GET | HEAD => match Head.secure(site.url, req.url()) {
			Ok(to) => Response.redirect(301, to).with_header("cache-control", "no-store")
			Err(_) => answer!(req, site)
		}
		_ => Response.from_text(405, "Only GET and HEAD.\n").with_header("allow", "GET, HEAD")
	}
	safe = res
		.with_header("x-content-type-options", "nosniff")
		.with_header("referrer-policy", "strict-origin-when-cross-origin")
	Ok(if (site.index) safe else safe.with_header("x-robots-tag", "noindex"))
}

short_cache : Str
short_cache = "public, max-age=60, stale-while-revalidate=600"

answer! : Request, Site => Response
answer! = |req, site| {
	url = path_and_query(req.url())
	(path, query) = match url.split_first("?") {
		Ok({ before, after }) => (before, after)
		Err(_) => (url, "")
	}
	match path {
		"/robots.txt" => Response.from_text(200, Head.robots({ site: site.url, index: site.index })).with_header("cache-control", short_cache)
		"/llms.txt" => Response.from_text(200, Head.llms({ site: site.url, registry: Registry.base!() })).with_headers([]).with_header("content-type", "text/plain; charset=utf-8").with_header("cache-control", short_cache)
		"/sitemap.xml" => match Registry.light!() {
			Ok(l) => Response.from_text(200, Head.sitemap(site.url, l.data, Words.date)).with_headers([]).with_header("content-type", "application/xml; charset=utf-8").with_header("cache-control", short_cache)
			Err(_) => Response.from_text(503, "The catalogue is not ready.\n").with_header("retry-after", "60")
		}
		_ => if (path == "/api" or path.starts_with("/api/")) api!(req, path.drop_prefix("/api"), query, site) else page!(req, path, query, site)
	}
}

## The data of one page. `stamp` is "" when the answer can change with the same catalogue (the test results).
## `job`: the README to make after the response (S-119).
Data : { part : Api.Part, stamp : Str, now : U64, job : Try(Registry.Job, [NoJob]) }

cache_of : Data -> Str
cache_of = |d| match d.part {
	PkgPart(p) => readme_cache(p.readme)
	_ => short_cache
}

## S-118, S-121: an answer whose README is not ready is not kept.
readme_cache : Api.Readme -> Str
readme_cache = |readme| match readme {
	Loading | Failed => "no-store"
	Shown(_) | Absent | TooBig => short_cache
}

## S-119: the job runs after the response.
with_job : Response, Try(Registry.Job, [NoJob]) -> Response
with_job = |res, job| match job {
	Ok(j) => res.after(
		|| {
			Registry.run_job!(j)
			Ok({})
		},
	)
	Err(NoJob) => res
}

none : Api.Problem, U64 -> Data
none = |why, now| { part: ProblemPart(why), stamp: "", now, job: Err(NoJob) }

home! : U64 => Data
home! = |now| match Registry.light!() {
	Ok(l) => { part: HomePart(Make.home(l.data, now)), stamp: l.stamp, now, job: Err(NoJob) }
	Err(_) => none(Broken, now)
}

found! : Str, U64 => Data
found! = |query, now| match Registry.light!() {
	Ok(l) => { part: FoundPart(Make.found(l.data, Search.parse(Look.pairs(query)), now)), stamp: l.stamp, now, job: Err(NoJob) }
	Err(_) => none(Broken, now)
}

## `path` is `/packages/...` in any letter case.
pkg! : Str, Site, U64 => Data
pkg! = |path, site, now| match find!(path) {
	Err(NotFound) => none(Absent, now)
	Err(NoCatalogue) => none(Broken, now)
	Ok({ data, p }) => {
		compat = Registry.compat!(site.url, p)
		urls = Registry.urls!()
		{ readme, job } = Registry.page_readme!(site.url, p, urls)
		{ part: PkgPart(Make.pkg(data, p, { now, urls, compat, readme })), stamp: "", now, job }
	}
}

find! : Str => Try({ data : Catalog.Data, p : Catalog.Package }, [NotFound, NoCatalogue])
find! = |path| {
	t = Paths.parse(path).map_err(|_| NotFound)?
	data = Registry.full!()?
	p = Catalog.find(data, name_of(t))?
	Ok({ data, p })
}

name_of : Paths.Target -> Str
name_of = |t| match t.shown {
	Ok(s) => "${t.owner}/${t.repo}/${s}"
	Err(_) => "${t.owner}/${t.repo}"
}

## The tag of an answer: the build, the catalogue, the day (the ages change each day) and the address.
etag_of : Data, Str -> Str
etag_of = |d, url| "W/\"${build_id}-${d.stamp}-${(d.now // Words.day_ms).to_str()}-${Facet.seed(url).to_str()}\""

## 304 when the browser has this answer already. An answer with no stamp has no tag.
tagged : Request, Data, Str, Response -> Response
tagged = |req, d, url, res|
	if d.stamp == "" {
		res
	} else {
		tag = etag_of(d, url)
		if Head.matches(req.header("if-none-match"), tag) {
			Response.from_status(304).with_header("etag", tag).with_header("cache-control", short_cache)
		} else {
			res.with_header("etag", tag)
		}
	}

# ---- the JSON routes ----

api! : Request, Str, Str, Site => Response
api! = |req, path, query, site| {
	if path.starts_with("/readme/packages/") {
		return readme!(path.drop_prefix("/readme"), site)
	}
	now = Time.now_ms!()
	d = match path {
		"/home" => home!(now)
		"/search" => found!(query, now)
		_ => pkg!(path, site, now)
	}
	match d.part {
		ProblemPart(Absent) => problem(404, "There is no such package or route.")
		ProblemPart(_) => problem(503, "The catalogue is not ready.")
		HomePart(h) => json(req, d, "/api${path}", Response.from_json(200, h))
		FoundPart(f) => json(req, d, "/api${path}?${query}", Response.from_json(200, f))
		PkgPart(p) => with_job(json(req, d, "/api${path}", Response.from_json(200, p)), d.job)
		NoPart => problem(404, "There is no such route.")
	}
}

## S-121: `GET /api/readme/packages/{owner}/{repo}[/{shown}]`. `path` is `/packages/...`.
readme! : Str, Site => Response
readme! = |path, site| match find!(path) {
	Err(NotFound) => problem(404, "There is no such package or route.")
	Err(NoCatalogue) => problem(503, "The catalogue is not ready.")
	Ok({ p, .. }) => {
		{ readme, job } = Registry.route_readme!(site.url, p, Registry.urls!())
		with_job(Response.from_json(200, readme).with_header("cache-control", readme_cache(readme)), job)
	}
}

json : Request, Data, Str, Response -> Response
json = |req, d, url, res| tagged(req, d, url, res.with_header("cache-control", cache_of(d)))

problem : U16, Str -> Response
problem = |status, text| Response.from_json(status, { error: text }).with_header("cache-control", "no-store")

# ---- the pages ----

page! : Request, Str, Str, Site => Response
page! = |req, path, query, site| {
	first = Head.redirect(path, |_| Err(NotFound))
	match first {
		To(to) => moved(to, query)
		Stay => {
			now = Time.now_ms!()
			url = if (query == "") path else "${path}?${query}"
			match Route.parse(url) {
				Index => render(req, site, url, "home", home!(now))
				About => render(req, site, url, "about", { part: NoPart, stamp: "", now, job: Err(NoJob) })
				Search => render(req, site, url, RoutesLayout.key_of(RoutesLayout.query_of(url)), found!(query, now))
				PackagesOwnerRepoShown(_) => {
					d = pkg!(path, site, now)
					res = match d.part {
						PkgPart(p) if p.card.path != path => moved(p.card.path, "")
						_ => render(req, site, url, path, d)
					}
					with_job(res, d.job)
				}
				_ => render(req, site, url, "", none(Absent, now))
			}
		}
	}
}

moved : Str, Str -> Response
moved = |path, query| Response.redirect(301, if (query == "") path else "${path}?${query}").with_header("cache-control", "public, max-age=3600")

render : Request, Site, Str, Str, Data -> Response
render = |req, site, url, key, d| {
	seed = Api.seed_text({ key, at: d.now.to_i64_wrap(), part: d.part })
	flags = "${url}\n0\n${seed}"
	model = Routes.start(flags)
	title = Html.title_of(Routes.view, model)
	(status, info) = match d.part {
		HomePart(_) => (200, { title, description: Head.site_text, path: "/", index: Bool.True })
		NoPart => (200, { title, description: Head.about_text, path: "/about", index: Bool.True })
		# The results of a search are not pages for a search engine: only the plain lists are.
		FoundPart(_) => (200, { title, description: Head.site_text, path: Search.to_url(RoutesLayout.query_of(url)), index: RoutesLayout.query_of(url).q == "" })
		PkgPart(p) => (200, { title, description: Head.pkg_text(p), path: p.card.path, index: Bool.True })
		ProblemPart(Absent) => (404, { title, description: Head.site_text, path: "/", index: Bool.False })
		_ => (503, { title, description: Head.site_text, path: "/", index: Bool.False })
	}
	html = Shell.page(shell, { body: Html.render(Routes.view, model), title, flags, head: Head.tags(site.url, info) })
	res = Response.from_text(status, html)
		.with_headers([])
		.with_header("content-type", "text/html; charset=utf-8")
		.with_header("content-security-policy", Shell.csp)
	if (status == 200) tagged(req, d, url, res.with_header("cache-control", cache_of(d))) else res.with_header("cache-control", "no-store")
}

## The path and the query of an absolute URL.
path_and_query : Str -> Str
path_and_query = |url| {
	rest = url.split_first("://").map_ok(|p| p.after) ?? url
	match rest.split_first("/") {
		Ok({ after, .. }) => "/${after}"
		Err(_) => "/"
	}
}

# ---- the cron ----

## A failed run keeps the old catalogue and logs one line.
refresh! : Worker.Scheduled => Try({}, [Never])
refresh! = |_| {
	match Registry.refresh!() {
		Ok(r) => Log.info!("refresh", { changed: r.changed, left: r.left })
		Err(Problem(why)) => Log.error!(
			"refresh",
			{
				why
			},
		)
	}
	Ok({})
}

worker = Worker.new({
	fetch!: fetch!,
	crons: [Worker.cron("*/5 * * * *", refresh!)],
	bindings: [Registry.kv.declare()],
})

event! = |e| worker.event!(e)
