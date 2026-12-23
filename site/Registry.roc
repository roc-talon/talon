import pf.Cache
import pf.Env
import pf.Http
import pf.Io
import pf.Kv
import pf.Log
import pf.Memo
import pf.Request
import pf.Response
import pf.Time
import lib.Catalog
import lib.Docs
import lib.Facet
import lib.Paths
import records.About
import records.Artifact
import records.Closure
import records.Index
import records.Release
import Api
import Make
import Readme

## The effects of the Worker: the registry API, KV, the Cache API and the memory of the isolate.
## KV holds three texts. `catalogue`: `Catalog.to_json`. `light`: a stamp, a line end and the catalogue without its versions. `urls`: the download URL of each release.
Registry :: [].{

	kv : Kv(Str)
	kv = Kv.text("CATALOG")

	## At most this many new artifacts in one run, this many at a time.
	run_limit : U64
	run_limit = 100

	at_once : U64
	at_once = 6

	base! : () => Str
	base! = || (Env.var!("REGISTRY_URL") ?? "https://registry.roc-talon.org").drop_suffix("/")

	text! : Str => Try(Str, [Problem(Str)])
	text! = |url| {
		res = Http.send_with!(Request.get(url), { timeout_ms: 15_000 }).map_err(|e| Problem("${url}: ${Str.inspect(e)}"))?
		if res.status() != 200 {
			return Err(Problem("${url}: status ${res.status().to_str()}"))
		}
		res.text!().map_err(|e| Problem("${url}: ${Str.inspect(e)}"))
	}

	# ---- the cron ----

	Pages : { releases : List(Release.Row), repos : List(Closure.Repo) }

	## All pages of `GET /v1/releases?after=`.
	releases! : Str => Try(Registry.Pages, [Problem(Str)])
	releases! = |root| {
		var $releases = []
		var $repos = []
		var $after = 0
		var $left = 200
		while $left > 0 {
			$left = $left - 1
			body = Registry.text!("${root}/v1/releases?after=${$after.to_str()}")?
			page = Index.decode_page(body).map_err(|e| Problem("releases: ${Str.inspect(e)}"))?
			$repos = $repos.concat(page.repos)
			$releases = $releases.concat(Catalog.page_rows(page))
			next = Catalog.page_after(page, $after)
			if next == $after {
				$left = 0
			}
			$after = next
		}
		Ok({ releases: $releases, repos: $repos })
	}

	## At most this many pages of `GET /v1/repos`.
	about_pages : U64
	about_pages = 20

	## All pages of `GET /v1/repos?after=` (R-AP84): the description, tags and licence of each repository (R-MD1).
	## `Err(Failed)` for 404, 5xx, no answer, bad JSON or too many pages: the catalogue then keeps its texts (S-61). Logs one line.
	about! : Str => Try(List(About.Item), [Failed])
	about! = |root| {
		var $items = []
		var $after = ""
		var $left = Registry.about_pages
		var $done = Bool.False
		while !$done {
			if $left == 0 {
				Log.info!("about", { why: "more than ${Registry.about_pages.to_str()} pages" })
				return Err(Failed)
			}
			$left = $left - 1
			url = if ($after == "") "${root}/v1/repos" else "${root}/v1/repos?after=${Paths.encode($after)}"
			body = match Registry.text!(url) {
				Ok(b) => b
				Err(Problem(why)) => {
					Log.info!(
						"about",
						{
							why
						},
					)
					return Err(Failed)
				}
			}
			page = match About.decode_page(body) {
				Ok(pg) => pg
				Err(BadJson(why)) => {
					Log.info!("about", { why: "bad JSON: ${why}" })
					return Err(Failed)
				}
			}
			$items = $items.concat(page.repos)
			match Catalog.about_after(page) {
				Ok(next) => {
					# The `after` must move forward (byte order, as the registry sorts): else the loop would not end.
					if Artifact.compare(next, $after) != After {
						Log.info!("about", { why: "after does not move: ${next}" })
						return Err(Failed)
					}
					$after = next
				}
				Err(Done) => {
					$done = Bool.True
				}
			}
		}
		Ok($items)
	}

	## The answers for these hashes. `gone` are the hashes with the answer 404: they are recorded with no facts (S-11).
	## Another failure is in no list: the next run asks again (S-12).
	artifacts! : Str, List(Str) => { rows : List(Artifact.Row), gone : List(Str), files : List({ hash : Str, about : About.File }) }
	artifacts! = |root, hashes| {
		var $rows = []
		var $gone = []
		var $files = []
		for chunk in hashes.chunks_of(Registry.at_once) {
			answers = Io.all!(chunk.map(|h| Http.send_with(Request.get("${root}/v1/artifacts/${h}"), { timeout_ms: 15_000 })))
			for (hash, answer) in chunk.map2(answers, |h, a| (h, a)) {
				match answer {
					Ok(res) if res.status() == 200 => match res.text!() {
						Ok(body) => match Index.decode_detail(body) {
							Ok(d) => {
								$rows = $rows.append(d.artifact)
								# S-82: the member `about` of the same body. No member, or a bad one: no file for this hash.
								match About.decode_file(body) {
									Ok(file) => {
										$files = $files.append({ hash: d.artifact.hash, about: file })
									}
									Err(_) => {}
								}
							}
							Err(_) => {}
						}
						Err(_) => {}
					}
					Ok(res) if res.status() == 404 => {
						$gone = $gone.append(hash)
					}
					_ => {}
				}
			}
		}
		{ rows: $rows, gone: $gone, files: $files }
	}

	## S-87: the verdict of one probe. The 2 HEAD requests go at the same time. The platform follows a redirect (it has no option to stop it).
	probe! : Docs.Probe => Docs.Verdict
	probe! = |probe| {
		answers = Io.all!([probe.page, probe.control].map(|url| Http.send_with(Request.new(HEAD, url), { timeout_ms: 5_000 })))
		statuses = answers.map(
			|a| match a {
				Ok(res) => Code(res.status())
				Err(_) => Failed
			},
		)
		match statuses {
			[page, control] => Docs.verdict(page, control)
			_ => Retry
		}
	}

	## S-88: the checks of this run. For each item the probes go in order, and stop at the first `Yes`. `Docs.after` decides.
	docs! : Catalog.Data, List({ hash : Str, homepage : Str, probes : List(Docs.Probe) }), U64 => List({ hash : Str, derived : Docs.Derived })
	docs! = |data, due, now| {
		var $results = []
		for item in due {
			none : List((Docs.Probe, Docs.Verdict))
			none = []
			var $checked = none
			for probe in item.probes {
				if !$checked.any(|c| c.1 == Yes) {
					verdict = Registry.probe!(probe)
					$checked = $checked.append((probe, verdict))
				}
			}
			$results = $results.append({ hash: item.hash, derived: Docs.after(Catalog.derived_of(data, item.hash), item.homepage, $checked, now) })
		}
		$results
	}

	stamp_of : Str -> Str
	stamp_of = |text| Facet.seed(text).to_str()

	## One run: read the registry, build, and write KV only when the catalogue changed. The answer is the new light text.
	refresh! : () => Try({ light : Str, changed : Bool, left : U64 }, [Problem(Str)])
	refresh! = || {
		root = Registry.base!()
		old_text = match Registry.kv.find!("catalogue") {
			Ok(Ok(t)) => t
			Ok(Err(_)) => ""
			Err(e) => return Err(Problem("kv: ${Str.inspect(e)}"))
		}
		old = Catalog.from_json(old_text) ?? Catalog.empty
		read = Registry.releases!(root)?
		# S-112 (slice 333): the releases of a retired group are out before all else: no facts to fetch, no package, no `urls` entry. All rows of a group are here, so S-111 sees the whole group.
		pages = { ..read, releases: Catalog.drop_retired(read.releases) }
		missing = Catalog.missing_hashes(old, Make.fetch_order(pages.releases))
		got = Registry.artifacts!(root, missing.take_first(Registry.run_limit))
		# A release whose facts are not here yet stays out, so `missing_hashes` gives its hash again at the next run.
		var $waiting = Set.empty()
		for h in missing {
			$waiting = $waiting.insert(h)
		}
		for r in got.rows {
			$waiting = $waiting.remove(r.hash)
		}
		for h in got.gone {
			$waiting = $waiting.remove(h)
		}
		waiting = $waiting
		ready = pages.releases.keep_if(|r| !waiting.contains(r.hash))
		if ready.is_empty() {
			return Err(Problem("the registry gave no releases"))
		}
		built = Catalog.build({ old, releases: ready, repos: pages.repos, fetched: got.rows })
		about = Registry.about!(root)
		joined = Catalog.apply_files(Catalog.apply_about(built, about), got.files)
		# S-88: no homepage, so no check, when `GET /v1/repos` failed.
		homes = match about {
			Ok(items) => Catalog.homes_of(items)
			Err(_) => Dict.empty()
		}
		now = Time.now_ms!()
		data = Catalog.apply_docs(joined, Registry.docs!(joined, Catalog.docs_due(joined, homes, now), now))
		text = Catalog.to_json(data)
		light = "${Registry.stamp_of(text)}\n${Catalog.to_json(Make.light(data))}"
		changed = text != old_text
		if changed {
			urls = Json.to_str(Registry.urls_of(ready))
			# `catalogue` last: a run that stops between the writes does all of them again.
			Registry.kv.put!("urls", urls).map_err(|e| Problem("kv: ${Str.inspect(e)}"))?
			Registry.kv.put!("light", light).map_err(|e| Problem("kv: ${Str.inspect(e)}"))?
			Registry.kv.put!("catalogue", text).map_err(|e| Problem("kv: ${Str.inspect(e)}"))?
		}
		Ok({ light, changed, left: waiting.len() })
	}

	urls_of : List(Release.Row) -> Dict(Str, Str)
	urls_of = |rows| {
		var $out = Dict.empty()
		for r in rows {
			match Catalog.parse_group(r.group) {
				Ok(g) => {
					$out = $out.insert(Make.url_key({ name: Catalog.name_of(g), version: r.version, hash: r.hash }), r.url)
				}
				Err(_) => {}
			}
		}
		$out
	}

	# ---- the reads of a request ----

	Light : { stamp : Str, data : Catalog.Data }

	light_memo : Memo(Str)
	light_memo = Memo.new("light", { max_age_ms: 60_000 })

	full_memo : Memo(Str)
	full_memo = Memo.new("catalogue", { max_age_ms: 60_000 })

	urls_memo : Memo(Str)
	urls_memo = Memo.new("urls", { max_age_ms: 60_000 })

	load_light! : () => Try(Str, [NoCatalogue])
	load_light! = || match Registry.kv.find!("light") {
		Ok(Ok(t)) => Ok(t)
		Ok(Err(_)) => Registry.first_build!()
		Err(e) => {
			Log.error!("kv", { why: Str.inspect(e) })
			Err(NoCatalogue)
		}
	}

	## KV is empty: this request builds the catalogue. The key `building` (60 s) keeps other requests from doing it too.
	first_build! : () => Try(Str, [NoCatalogue])
	first_build! = || match Registry.kv.find!("building") {
		Ok(Err(_)) => {
			_ = Registry.kv.put_with!("building", "1", { ttl_ms: 60_000 })
			match Registry.refresh!() {
				Ok(r) => Ok(r.light)
				Err(Problem(why)) => {
					Log.error!(
						"refresh",
						{
							why
						},
					)
					Err(NoCatalogue)
				}
			}
		}
		_ => Err(NoCatalogue)
	}

	## The catalogue for the home page and the search.
	light! : () => Try(Registry.Light, [NoCatalogue])
	light! = || {
		text = Registry.light_memo.get!(Registry.load_light!)?
		match text.split_first("\n") {
			Ok({ before, after }) => match Catalog.from_json(after) {
				Ok(data) => Ok({ stamp: before, data })
				Err(e) => {
					Log.error!("light", { why: Str.inspect(e) })
					Err(NoCatalogue)
				}
			}
			Err(_) => Err(NoCatalogue)
		}
	}

	load_full! : () => Try(Str, [NoCatalogue])
	load_full! = || match Registry.kv.find!("catalogue") {
		Ok(Ok(t)) => Ok(t)
		_ => {
			_ = Registry.load_light!()?
			match Registry.kv.find!("catalogue") {
				Ok(Ok(t)) => Ok(t)
				_ => Err(NoCatalogue)
			}
		}
	}

	full! : () => Try(Catalog.Data, [NoCatalogue])
	full! = || {
		text = Registry.full_memo.get!(Registry.load_full!)?
		Catalog.from_json(text).map_err(|_| NoCatalogue)
	}

	load_urls! : () => Try(Str, [NoCatalogue])
	load_urls! = || match Registry.kv.find!("urls") {
		Ok(Ok(t)) => Ok(t)
		_ => Err(NoCatalogue)
	}

	## The download URLs. The page shows no link when they are missing.
	urls! : () => Dict(Str, Str)
	urls! = || match Registry.urls_memo.get!(Registry.load_urls!) {
		Ok(text) => {
			parsed : Try(Dict(Str, Str), _)
			parsed = Json.parse(text)
			parsed ?? Dict.empty()
		}
		Err(_) => Dict.empty()
	}

	# ---- the test results ----

	axis_memo : Memo(List(Str))
	axis_memo = Memo.new("axis", { max_age_ms: 300_000 })

	load_axis! : () => Try(List(Str), [Problem(Str)])
	load_axis! = || {
		body = Registry.text!("${Registry.base!()}/v1/toolchains")?
		parsed : Try({ toolchains : List({ tag : Str }) }, _)
		parsed = Json.parse(body)
		w = parsed.map_err(|e| Problem("toolchains: ${Str.inspect(e)}"))?
		Ok(Make.axis(w.toolchains.map(|t| t.tag)))
	}

	## The results of the versions of one package, from the Cache API (5 min), else from the registry. An error is `NoAnswer`, never a failed page.
	compat! : Str, Catalog.Package => Api.Compat
	compat! = |site, p| {
		tested = Make.tested_versions(p)
		if tested.is_empty() {
			return NothingTested
		}
		# The hashes are in the key, so a new release has a new entry.
		key = "${site}/_compat/${Registry.stamp_of(Str.join_with(tested.map(|v| v.hash), " "))}"
		cached : Try(Api.Compat, [Nothing])
		cached = match Cache.default.get!(key) {
			Ok(res) => match res.text!() {
				Ok(text) => {
					parsed : Try(Api.Compat, _)
					parsed = Json.parse(text)
					parsed.map_err(|_| Nothing)
				}
				Err(_) => Err(Nothing)
			}
			Err(_) => Err(Nothing)
		}
		match cached {
			Ok(c) => c
			Err(_) => match Registry.ask_compat!(p, tested) {
				Ok(c) => {
					# `put!`, not `put_after!`: see `keep_readme!` (slice 340).
					match Cache.default.put!(key, Response.from_json(200, c).with_header("cache-control", "max-age=300")) {
						Ok(_) => {}
						Err(e) => Log.error!("compat", { why: "${key}: ${Str.inspect(e)}" })
					}
					c
				}
				Err(Problem(why)) => {
					Log.error!(
						"compat",
						{
							why
						},
					)
					NoAnswer
				}
			}
		}
	}

	## S-119: the work that makes one README: its source and its key in the Cache API.
	Job : { ctx : Readme.Ctx, key : Str }

	## The job for the README of the repository at the tag of the shown version (S-92). `NoJob`: the release has no tag on GitHub.
	readme_job : Str, Catalog.Package, Dict(Str, Str) -> Try(Registry.Job, [NoJob])
	readme_job = |site, p, urls| {
		v = Catalog.shown_version(p).map_err(|_| NoJob)?
		asset_url = urls.get(Make.url_key({ name: p.name, version: v.version, hash: v.hash })) ?? ""
		tag = Readme.tag_of(asset_url).map_err(|_| NoJob)?
		Ok({ ctx: { owner: p.owner, repo: p.repo, tag }, key: Readme.cache_key(site, p.owner, p.repo, tag) })
	}

	## S-118: the README for a page: one read of the cache, no wait. The caller does the job after the response.
	page_readme! : Str, Catalog.Package, Dict(Str, Str) => { readme : Api.Readme, job : Try(Registry.Job, [NoJob]) }
	page_readme! = |site, p, urls| match Registry.readme_job(site, p, urls) {
		Err(NoJob) => { readme: Absent, job: Err(NoJob) }
		Ok(job) => match Registry.kept_readme!(job.key) {
			Ok(Show(Failed)) | Ok(Wait) => { readme: Loading, job: Err(NoJob) }
			Ok(Show(r)) => { readme: r, job: Err(NoJob) }
			Err(Nothing) => Registry.start_readme!(job)
		}
	}

	## S-121: the README for the README route. While a job runs: the cache each 250 ms, at most 20 times.
	route_readme! : Str, Catalog.Package, Dict(Str, Str) => { readme : Api.Readme, job : Try(Registry.Job, [NoJob]) }
	route_readme! = |site, p, urls| match Registry.readme_job(site, p, urls) {
		Err(NoJob) => { readme: Absent, job: Err(NoJob) }
		Ok(job) => {
			var $kept = Registry.kept_readme!(job.key)
			var $left = 20
			while $left > 0 and $kept == Ok(Wait) {
				$left = $left - 1
				Time.sleep!(250)
				$kept = Registry.kept_readme!(job.key)
			}
			match $kept {
				Ok(Show(r)) => { readme: r, job: Err(NoJob) }
				Ok(Wait) => { readme: Loading, job: Err(NoJob) }
				Err(Nothing) => Registry.start_readme!(job)
			}
		}
	}

	## S-119: the marker is in the cache before the answer, so the next request does not start the job too.
	start_readme! : Registry.Job => { readme : Api.Readme, job : Try(Registry.Job, [NoJob]) }
	start_readme! = |job| {
		# Q743-2: the count of the misses.
		Log.info!("readme", { miss: job.key })
		Registry.keep_readme!(job.key, Fetching(Time.now_ms!()), Readme.fetching_seconds)
		{ readme: Loading, job: Ok(job) }
	}

	## S-119: only in `Response.after`.
	run_job! : Registry.Job => {}
	run_job! = |job| {
		r = Registry.ask_readme!(job.ctx, job.key)
		match Readme.keep_for(r) {
			Ok(seconds) => Registry.keep_readme!(job.key, Done(r), seconds)
			Err(NoKeep) => {}
		}
	}

	## A text that does not decode is a miss.
	kept_readme! : Str => Try([Show(Api.Readme), Wait], [Nothing])
	kept_readme! = |key| {
		res = Cache.default.get!(key).map_err(|_| Nothing)?
		text = res.text!().map_err(|_| Nothing)?
		parsed : Try(Readme.Kept, _)
		parsed = Json.parse(text)
		kept = parsed.map_err(|_| Nothing)?
		match Readme.seen(kept, Time.now_ms!()) {
			Show(r) => Ok(Show(r))
			Wait => Ok(Wait)
			Again => Err(Nothing)
		}
	}

	## `Cache.put!`, not `put_after!`: the second one runs only for the response that `fetch!` gives. The put is complete when this returns.
	keep_readme! : Str, Readme.Kept, U64 => {}
	keep_readme! = |key, kept, seconds| match Cache.default.put!(key, Response.from_json(200, kept).with_header("cache-control", "max-age=${seconds.to_str()}")) {
		Ok(_) => {}
		Err(e) => Log.error!("readme", { why: "${key}: ${Str.inspect(e)}" })
	}

	readme_base! : () => Str
	readme_base! = || Env.var!("README_BASE") ?? "https://raw.githubusercontent.com"

	## One GET, with no token. 4.6: the marker is in the cache before the parse, so a parse that kills its job is not tried again at each view.
	ask_readme! : Readme.Ctx, Str => Api.Readme
	ask_readme! = |ctx, key| {
		url = Readme.source_url(Registry.readme_base!(), ctx.owner, ctx.repo, ctx.tag)
		failed! = |why| {
			Log.error!("readme", { why: "${url}: ${why}" })
			Failed
		}
		match Http.send_with!(Request.get(url).with_header("user-agent", "talon-site"), { timeout_ms: 5_000, max_bytes: Readme.max_bytes }) {
			Err(Infra(TooLarge)) => TooBig
			Err(e) => failed!(Str.inspect(e))
			Ok(res) => match res.bytes!() {
				Err(e) => failed!(Str.inspect(e))
				Ok(body) => match Readme.outcome(res.status(), body) {
					Parse(text) => {
						Registry.keep_readme!(key, Started(Time.now_ms!()), Readme.marker_seconds)
						Readme.parsed(text, ctx)
					}
					Absent => Absent
					TooBig => TooBig
					Failed => failed!("status ${res.status().to_str()}, or the body is not UTF-8")
				}
			}
		}
	}

	ask_compat! : Catalog.Package, List(Catalog.Version) => Try(Api.Compat, [Problem(Str)])
	ask_compat! = |p, tested| {
		root = Registry.base!()
		axis = Registry.axis_memo.get!(Registry.load_axis!)?
		var $entries = []
		for chunk in tested.chunks_of(Registry.at_once) {
			answers = Io.all!(chunk.map(|v| Http.send_with(Request.get("${root}/v1/artifacts/${v.hash}/compat"), { timeout_ms: 5_000 })))
			for (v, answer) in chunk.map2(answers, |v, a| (v, a)) {
				res = answer.map_err(|e| Problem("compat: ${Str.inspect(e)}"))?
				# 404: the registry has no results for this artifact.
				runs = if res.status() == 404 {
					[]
				} else if res.status() != 200 {
					return Err(Problem("compat ${v.hash}: status ${res.status().to_str()}"))
				} else {
					body = res.text!().map_err(|e| Problem("compat: ${Str.inspect(e)}"))?
					Make.runs_of(v.hash, body).map_err(|e| Problem("compat: ${Str.inspect(e)}"))?
				}
				$entries = $entries.append({ version: v.version, state: v.state, runs })
			}
		}
		Ok(Make.compat({ newest: Make.version_of(p), axis, entries: $entries }))
	}
}
