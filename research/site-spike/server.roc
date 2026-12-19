app [event!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.5/roc-boink-core-DhNXYYKaNor1WdAjncZUSXdfB9WT3QvAUA7RR2xdfqxN.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.5/roc-boink-html-CKxCC8DfKx5jVbbZFozpw2MXhPab92VcFD1WZcsKvn8.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-cloudflare-workers/releases/download/0.0.12/DPWcTDdBdS1dqpjHiMJnu1GkneuUJDpiBBuLVTQQCurq.tar.zst",
}

## The Worker half: one SSR render for each page request, and the JSON route of the search.
## The shell is the index.html that `boink build app.roc` wrote, so build the client first.
import pf.Worker
import pf.Request
import pf.Response
import pf.Http
import pf.Time
import pf.Log
import html.Html
import Api
import Route
import Routes
import Shell
import "dist/index.html" as shell : Str

registry : Str
registry = "https://registry.roc-talon.org/v1/packages"

## The packages of a search, from the public registry.
search! : Str => Try(Api.Found, Str)
search! = |q| {
	res = Http.get!("${registry}?q=${Api.encode(q)}").map_err(|e| Str.inspect(e))?
	if res.status() != 200 {
		return Err("status ${res.status().to_str()}")
	}
	# `packages` is a reserved word of Roc, so no record field can read it: the answer is a Dict.
	body : Dict(Str, List(Api.Pkg))
	body = res.json!().map_err(|e| Str.inspect(e))?
	Ok({ items: body.get("packages") ?? [] })
}

fetch! : Request => Try(Response, _)
fetch! = |req| {
	out = match req.segments() {
		["api", "packages"] => match search!(req.query("q") ?? "") {
			Ok(found) => Response.from_json(200, found)
			Err(why) => {
				Log.error!("registry", { why })
				Response.from_json(502, { error: "registry" })
			}
		}
		_ => page!(req)
	}
	Ok(out)
}

page! : Request => Response
page! = |req| {
	url = path_and_query(req.url())
	q = req.query("q") ?? ""
	seed = match Route.parse(url) {
		Search if q != "" => match search!(q) {
			Ok(found) => Api.seed_text({ q, at: Time.now_ms!(), found })
			Err(why) => {
				Log.error!("registry", { why })
				""
			}
		}
		_ => ""
	}
	flags = "${url}\n0\n${seed}"
	model = Routes.start(flags)
	status = match Route.parse(url) {
		Path(_) => 404
		_ => 200
	}
	html = Shell.page(shell, Html.render(Routes.view, model), Html.title_of(Routes.view, model), flags)
	Response.from_text(status, html)
		.with_headers([])
		.with_header("content-type", "text/html; charset=utf-8")
		.with_header("content-security-policy", Shell.csp)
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

worker = Worker.new({ fetch!: fetch! })

event! = |e| worker.event!(e)
