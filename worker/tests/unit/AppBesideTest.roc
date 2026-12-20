import lib.ArchiveRead
import lib.Ingest
import lib.Reconcile
import lib.Webhook

import "fixtures/roc-semver-0.2.0.tar" as semver_tar : List(U8)

AppBesideTest :: [].{}

# W0 tests of slice 313a (docs/slices/313-app-beside-platform.md sections 3 to 9; CLI R-DI4, R-DI7; Registry R-PU6, R-PU13, R-PU17, R-PU20, R-PU38).
# A prefix with exactly 2 bundles, one an app and the other a package or a platform: the package or the platform is the candidate.
# The names are real shapes: `h_plat` and `h_app` are 2 bundles of one release with no prefix (joy 0.35.0), `h_cli` is a third bundle.
# Plain calls and plain lists (a Roc nightly gave a wrong member for a list of tuples in `roc test`). Red now: each new function is `crash "todo"`.

h_plat = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h_app = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h_cli = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

plat = "${h_plat}.tar.zst"

appf = "${h_app}.tar.zst"

cli = "${h_cli}.tar.zst"

eng = |h| "engine-${h}.tar.zst"

read_app = Read(App)

read_pkg = Read(Package)

read_plat = Read(Platform)

entry = |name, read| { name, read }

# ---- J1: asset_plan ----

# J1 R-DI4 R-PU6: one bundle is `chosen`, 2 of one prefix are `ask` (asset order), 3 or more are `many`. Names that are not package assets are ignored. 2 prefixes with one bundle each are 2 chosen.
expect {
	one = Ingest.asset_plan([plat, "docs.tar.gz", "${plat}.intoto.jsonl"])
	pair = Ingest.asset_plan([plat, "notes.txt", appf])
	swapped = Ingest.asset_plan([appf, plat])
	three = Ingest.asset_plan([plat, appf, cli])
	none = Ingest.asset_plan(["docs.tar.gz", "my plat.tar.zst"])
	one == { chosen: [plat], ask: [], many: [] }
		and pair == { chosen: [], ask: [plat, appf], many: [] }
		and swapped == { chosen: [], ask: [appf, plat], many: [] }
		and three == { chosen: [], ask: [], many: [""] }
		and none == { chosen: [], ask: [], many: [] }
}

# J1 R-DI4: a pair with no prefix beside a third bundle with another prefix. The pair is `ask`, the engine bundle is `chosen`. The same with the pair in the prefix `engine-`.
expect {
	a = Ingest.asset_plan([plat, appf, eng(h_cli)])
	b = Ingest.asset_plan([eng(h_plat), plat, eng(h_app)])
	c = Ingest.asset_plan([eng(h_plat), eng(h_app), eng(h_cli), plat])
	a == { chosen: [eng(h_cli)], ask: [plat, appf], many: [] }
		and b == { chosen: [plat], ask: [eng(h_plat), eng(h_app)], many: [] }
		and c == { chosen: [plat], ask: [], many: ["engine-"] }
}

# ---- J2, J3: needs_second, pair_outcome ----

# J2 R-DI4: only a bundle that was read gives a reason to read the second.
expect Ingest.needs_second(read_app) and Ingest.needs_second(read_pkg) and Ingest.needs_second(read_plat) and !Ingest.needs_second(Unreadable("bad")) and !Ingest.needs_second(Fault("no answer"))

# J3 section 3: an app and a package or a platform: the non-app is the pick, in both orders.
expect {
	Ingest.pair_outcome(read_plat, read_app) == Pick(First)
		and Ingest.pair_outcome(read_app, read_plat) == Pick(Second)
		and Ingest.pair_outcome(read_pkg, read_app) == Pick(First)
		and Ingest.pair_outcome(read_app, read_pkg) == Pick(Second)
}

# J3 section 3: 2 packages or platforms, in any mix, and 2 apps, are no candidate.
expect {
	Ingest.pair_outcome(read_pkg, read_pkg) == Neither
		and Ingest.pair_outcome(read_plat, read_plat) == Neither
		and Ingest.pair_outcome(read_pkg, read_plat) == Neither
		and Ingest.pair_outcome(read_plat, read_pkg) == Neither
		and Ingest.pair_outcome(read_app, read_app) == Neither
}

# J3 section 3 (one cannot be read): its kind is not known, so no candidate. A fault (no answer, 5xx) is a retry. The first bundle decides first (J2).
expect {
	Ingest.pair_outcome(Unreadable("bad archive"), read_app) == Neither
		and Ingest.pair_outcome(Unreadable("bad archive"), read_plat) == Neither
		and Ingest.pair_outcome(read_plat, Unreadable("the hash differs")) == Neither
		and Ingest.pair_outcome(read_app, Unreadable("too large")) == Neither
		and Ingest.pair_outcome(Unreadable("a"), Unreadable("b")) == Neither
		and Ingest.pair_outcome(Unreadable("a"), Fault("no answer")) == Neither
		and Ingest.pair_outcome(Fault("no answer"), read_app) == Retry("no answer")
		and Ingest.pair_outcome(read_plat, Fault("status 503")) == Retry("status 503")
		and Ingest.pair_outcome(read_app, Fault("status 502")) == Retry("status 502")
		and Ingest.pair_outcome(Fault("x"), Unreadable("y")) == Retry("x")
}

# ---- J4: resolve_assets ----

# J4 section 3, R-PU6: app + platform, in both asset orders, with the prefix `engine-`: the platform is chosen.
# Slice 314c1 (N3, Design Q724) changed the rows with no prefix: both files are chosen, in asset order (before: only the platform).
expect {
	r = |names, kinds| Ingest.resolve_assets({ repo: "joy", names, kinds })
	r([plat, appf], [entry(plat, read_plat), entry(appf, read_app)]) == Ok({ chosen: [plat, appf], many: [] })
		and r([appf, plat], [entry(appf, read_app), entry(plat, read_plat)]) == Ok({ chosen: [appf, plat], many: [] })
		and r([appf, plat], [entry(appf, read_app), entry(plat, read_pkg)]) == Ok({ chosen: [appf, plat], many: [] })
		and r([eng(h_app), eng(h_plat)], [entry(eng(h_app), read_app), entry(eng(h_plat), read_pkg)]) == Ok({ chosen: [eng(h_plat)], many: [] })
		and r([eng(h_plat), eng(h_app)], [entry(eng(h_plat), read_pkg), entry(eng(h_app), read_app)]) == Ok({ chosen: [eng(h_plat)], many: [] })
}

# J4 section 3: 2 packages, package + platform, 2 apps, and an archive that cannot be read: no candidate of that prefix (`many` names it). 3 bundles: `many`, no read needed.
expect {
	r = |names, kinds| Ingest.resolve_assets({ repo: "joy", names, kinds })
	r([plat, appf], [entry(plat, read_pkg), entry(appf, read_pkg)]) == Ok({ chosen: [], many: [""] })
		and r([plat, appf], [entry(plat, read_pkg), entry(appf, read_plat)]) == Ok({ chosen: [], many: [""] })
		and r([plat, appf], [entry(plat, read_app), entry(appf, read_app)]) == Ok({ chosen: [], many: [""] })
		and r([plat, appf], [entry(plat, read_plat), entry(appf, Unreadable("the hash differs"))]) == Ok({ chosen: [], many: [""] })
		and r([plat, appf], [entry(plat, Unreadable("bad archive")), entry(appf, read_app)]) == Ok({ chosen: [], many: [""] })
		and r([eng(h_plat), eng(h_app)], [entry(eng(h_plat), read_plat), entry(eng(h_app), Unreadable("too large"))]) == Ok({ chosen: [], many: ["engine-"] })
		and r([plat, appf, cli], []) == Ok({ chosen: [], many: [""] })
}

# J4 R-DI4: a pair with no prefix beside a third bundle with another prefix: all three are candidates, in asset order (slice 314c1, N3; before: not the app). A pair with no entry in `kinds` is `many` (the old view of `package_assets`).
expect {
	r = |names, kinds| Ingest.resolve_assets({ repo: "joy", names, kinds })
	r([plat, appf, eng(h_cli)], [entry(plat, read_plat), entry(appf, read_app)]) == Ok({ chosen: [plat, appf, eng(h_cli)], many: [] })
		and r([eng(h_cli), appf, plat], [entry(appf, read_app), entry(plat, read_plat)]) == Ok({ chosen: [eng(h_cli), appf, plat], many: [] })
		and r([plat, appf], []) == Ok({ chosen: [], many: [""] })
		and r([plat], []) == Ok({ chosen: [plat], many: [] })
}

# J4 J16 section 3: a fault of a read (no answer, 5xx) is a retry for the whole release, not "no candidate". Even when another prefix is fine.
expect {
	r = |names, kinds| Ingest.resolve_assets({ repo: "joy", names, kinds })
	r([plat, appf], [entry(plat, read_plat), entry(appf, Fault("status 503"))]) == Err(Retry("status 503"))
		and r([plat, appf, eng(h_cli)], [entry(plat, Fault("no answer")), entry(appf, read_app)]) == Err(Retry("no answer"))
}

# ---- J5: release_check (ingest, publish) ----

url_of = |file| "https://github.com/acme/joy/releases/download/0.35.0/${file}"

ghr = |assets| { draft: Bool.False, prerelease: Bool.False, published_at: Ok(5000), assets }

check = |file, assets| match Ingest.parse_url(url_of(file)) {
	Ok(t) => Ingest.release_check(t, ghr(assets))
	Err(p) => Err(p)
}

# J5 section 4, R-PU6: the URL is one of 2 bundles of its prefix: ok, with the name of the other. One bundle: `other` is `Err(None)` (no extra download). The check is for the URL, so the app URL is ok here too (J6 refuses it after the reads).
expect {
	check(plat, [plat, appf]) == Ok({ published_at: 5000, other: Ok(appf) })
		and check(plat, [appf, plat]) == Ok({ published_at: 5000, other: Ok(appf) })
		and check(appf, [plat, appf]) == Ok({ published_at: 5000, other: Ok(plat) })
		and check(plat, [plat]) == Ok({ published_at: 5000, other: Err(None) })
		and check(plat, [plat, "docs.tar.gz", "${appf}.intoto.jsonl"]) == Ok({ published_at: 5000, other: Err(None) })
		and check(eng(h_plat), [eng(h_plat), eng(h_app), appf]) == Ok({ published_at: 5000, other: Ok(eng(h_app)) })
}

# J5 R-PU6 R-DI4: the pair of another prefix does not count. 3 bundles of the prefix of the URL: `many_package_assets` with 3. A pair beside a URL that is none of them: `other_asset`. No asset of the prefix: `no_package_asset`.
# A draft and a prerelease are refused as before.
expect {
	check(plat, [plat, eng(h_app), eng(h_cli)]) == Ok({ published_at: 5000, other: Err(None) })
		and check(plat, [plat, appf, cli]) == Err(Ingest.many_package_assets("0.35.0", "", 3))
		and check(plat, [appf, cli]) == Err(Ingest.other_asset("0.35.0", appf))
		and check(eng(h_plat), [plat, appf]) == Err(Ingest.no_package_asset("0.35.0", "engine-"))
		and check(plat, [appf]) == Err(Ingest.other_asset("0.35.0", appf))
}

# ---- J6, J7: pair_verdict and the texts ----

verdict = |mine, other| Ingest.pair_verdict({ tag: "0.35.0", prefix: "", mine_name: plat, other_name: appf, mine, other })

# J6 section 4: the URL is the package or the platform and the other is an app: ok.
expect verdict(Platform, read_app) == Ok({}) and verdict(Package, read_app) == Ok({})

# J6 J7 section 4: the URL is the app and the other is a package or a platform, with the prefix `engine-`: 422 `not-a-candidate`, the detail says that the release also has a package and names a prefix as the fix.
# Slice 314c1 (N3): with no prefix the app is a candidate too (before: the same 422).
expect {
	p = Ingest.pair_verdict({ tag: "0.35.0", prefix: "engine-", mine_name: eng(h_app), other_name: eng(h_plat), mine: App, other: read_plat })
	bare = |other| Ingest.pair_verdict({ tag: "0.35.0", prefix: "", mine_name: appf, other_name: plat, mine: App, other })
	want = Ingest.app_beside_package("0.35.0", appf, plat)
	p == Err(Ingest.app_beside_package("0.35.0", eng(h_app), eng(h_plat)))
		and bare(read_plat) == Ok({})
		and bare(read_pkg) == Ok({})
		and want.http_status() == 422
		and want.type_of() == "/errors/not-a-candidate"
		and want.detail_of() == "the release 0.35.0 has the app ${appf} beside the package ${plat}: only the package is a candidate. To publish the app as its own package, give its file a prefix that is its command name, for example mytool-<hash>.tar.zst"
}

# J6 J7 section 3: 2 packages, package + platform, 2 apps: `many_package_assets` with 2, as today. One that cannot be read: 422 with the name of the other and the reason. A fault: 502 `upstream`.
expect {
	two = Ingest.many_package_assets("0.35.0", "", 2)
	unreadable = Ingest.pair_unreadable("0.35.0", appf, "the BLAKE3 hash of the asset is X, not the hash Y of the URL")
	fault = Ingest.pair_fault("0.35.0", appf, "the asset read answered status 503")
	verdict(Package, read_pkg) == Err(two)
		and verdict(Platform, read_plat) == Err(two)
		and verdict(Package, read_plat) == Err(two)
		and verdict(App, read_app) == Err(two)
		and verdict(Platform, Unreadable("the BLAKE3 hash of the asset is X, not the hash Y of the URL")) == Err(unreadable)
		and unreadable.http_status() == 422
		and unreadable.type_of() == "/errors/not-a-candidate"
		and unreadable.detail_of() == "the release 0.35.0 has 2 package assets, and ${appf} cannot be read: the BLAKE3 hash of the asset is X, not the hash Y of the URL. A release has one package asset for each prefix"
		and verdict(Platform, Fault("the asset read answered status 503")) == Err(fault)
		and fault.http_status() == 502
		and fault.type_of() == "/errors/upstream"
		and fault.detail_of() == "the release 0.35.0 has 2 package assets, and the read of ${appf} failed: the asset read answered status 503"
}

# ---- J15: kind_read_of ----

# J15 J16 J17: the kind is the read. A refusal is final (`Unreadable`, with the detail of its 422). No answer, a status (also a 404), a body that breaks, and a fault of the Worker are `Fault` (a retry).
expect {
	refusal = match ArchiveRead.check_length(Ok("999999999999999999999999")) {
		Err(r) => r
		Ok(_) => crash "the length check must refuse this"
	}
	unreadable = Ingest.kind_read_of(Err(Refused(refusal)))
	(
		match unreadable {
			Unreadable(why) => why == ArchiveRead.problem(refusal).detail_of()
			_ => Bool.False
		}
	)
		and Ingest.kind_read_of(Ok(App)) == Read(App)
		and Ingest.kind_read_of(Ok(Platform)) == Read(Platform)
		and Ingest.kind_read_of(Ok(Package)) == Read(Package)
		and Ingest.needs_second(Ingest.kind_read_of(Ok(App)))
		and !Ingest.needs_second(Ingest.kind_read_of(Err(Upstream(NoAnswer))))
		and (
			match Ingest.kind_read_of(Err(Upstream(Status(503)))) {
				Fault(_) => Bool.True
				_ => Bool.False
			}
		)
		and (
			match Ingest.kind_read_of(Err(Upstream(Status(404)))) {
				Fault(_) => Bool.True
				_ => Bool.False
			}
		)
		and (
			match Ingest.kind_read_of(Err(Upstream(BodyRead))) {
				Fault(_) => Bool.True
				_ => Bool.False
			}
		)
		and (
			match Ingest.kind_read_of(Err(Fault("zstd feed"))) {
				Fault(_) => Bool.True
				_ => Bool.False
			}
		)
}

# ---- J8, J9: the webhook job ----

read_of = |tag, draft, prerelease, assets| { tag, release: { draft, prerelease, published_at: Ok(1792497600000), assets } }

final = |assets| read_of("0.35.0", Bool.False, Bool.False, assets)

job_url = |file| "https://github.com/acme/joy/releases/download/0.35.0/${file}"

step = |action, assets, kinds| Webhook.release_step_with({ action, full_name: "acme/joy", read: final(assets), kinds })

# J8 R-PU13: the names to read: the 2 of a pair, in asset order. Nothing for one bundle, 3 bundles, 2 prefixes with one bundle each, a draft, a prerelease, and a tag that is no candidate (R-DI5).
expect {
	Webhook.pair_reads(final([plat, appf])) == [plat, appf]
		and Webhook.pair_reads(final(["docs.tar.gz", appf, plat])) == [appf, plat]
		and Webhook.pair_reads(final([plat, appf, eng(h_cli)])) == [plat, appf]
		and Webhook.pair_reads(final([plat])) == []
		and Webhook.pair_reads(final([plat, appf, cli])) == []
		and Webhook.pair_reads(final([plat, eng(h_app)])) == []
		and Webhook.pair_reads(read_of("0.35.0", Bool.True, Bool.False, [plat, appf])) == []
		and Webhook.pair_reads(read_of("0.35.0", Bool.False, Bool.True, [plat, appf])) == []
		and Webhook.pair_reads(read_of("1.2.3.4", Bool.False, Bool.False, [plat, appf])) == []
}

# J9 section 3 R-PU13: app + platform and app + package with the prefix `engine-`: `Index(url)` of the non-app. Slice 314c1 (N3): with no prefix both files are `IndexMany` in asset order (before: `Index` of the non-app), also with a third bundle of another prefix.
expect {
	both = [entry(plat, read_plat), entry(appf, read_app)]
	step("published", [plat, appf], both) == Ok(IndexMany([job_url(plat), job_url(appf)]))
		and step("released", [appf, plat], both) == Ok(IndexMany([job_url(appf), job_url(plat)]))
		and step("edited", [appf, plat], [entry(plat, read_pkg), entry(appf, read_app)]) == Ok(IndexMany([job_url(appf), job_url(plat)]))
		and step("released", [eng(h_app), eng(h_plat)], [entry(eng(h_plat), read_plat), entry(eng(h_app), read_app)]) == Ok(Index(job_url(eng(h_plat))))
		and step("published", [plat, appf, eng(h_cli)], both) == Ok(IndexMany([job_url(plat), job_url(appf), job_url(eng(h_cli))]))
		and step("published", [eng(h_cli), appf, plat], both) == Ok(IndexMany([job_url(eng(h_cli)), job_url(appf), job_url(plat)]))
}

# J9 section 3 R-PU13: 2 packages, package + platform, 2 apps, one that cannot be read, and 3 bundles: `TooMany` (not read again). A fault of a read: `Err(Retry)`.
# One bundle: `Index(url)`, as `release_step` (no read needed).
expect {
	step("published", [plat, appf], [entry(plat, read_pkg), entry(appf, read_pkg)]) == Ok(TooMany)
		and step("published", [plat, appf], [entry(plat, read_plat), entry(appf, read_pkg)]) == Ok(TooMany)
		and step("published", [plat, appf], [entry(plat, read_app), entry(appf, read_app)]) == Ok(TooMany)
		and step("published", [plat, appf], [entry(plat, read_plat), entry(appf, Unreadable("the hash differs"))]) == Ok(TooMany)
		and step("published", [plat, appf, cli], []) == Ok(TooMany)
		and step("published", [plat, appf], [entry(plat, read_plat), entry(appf, Fault("status 503"))]) == Err(Retry("status 503"))
		and step("published", [plat], []) == Ok(Index(job_url(plat)))
		and step("published", [], []) == Ok(NoAsset)
}

# J9 R-PU17 R-PU13: a release that is not final is `Withdraw` or `Skip` with no read, as `release_step`.
expect {
	r = read_of("0.35.0", Bool.False, Bool.True, [plat, appf])
	Webhook.release_step_with({ action: "edited", full_name: "acme/joy", read: r, kinds: [] }) == Ok(Withdraw("edited"))
		and Webhook.release_step_with({ action: "published", full_name: "acme/joy", read: r, kinds: [] }) == Ok(Skip)
}

# ---- J10: the rows of an indexed release (R-PU17, R-PU20) ----

form = "github.com/acme/joy/releases/download/{v}/"

row_of = |hash, withdrawn| { log_index: 1, hash, form, url: url_of("${hash}.tar.zst"), withdrawn }

# The state of a release for `row_changes`: the recorded asset is a candidate when it is in `chosen` of `resolve_assets` (J10).
changes = |assets, kinds, hash, withdrawn| match Ingest.resolve_assets({ repo: "joy", names: assets, kinds }) {
	Ok({ chosen, many: _ }) => Webhook.row_changes({ state: Final({ assets, candidate: chosen.contains(Webhook.recorded_file(url_of("${hash}.tar.zst"))) }), rows: [row_of(hash, withdrawn)] })
	Err(Retry(_)) => []
}

# J10 R-PU17 R-PU20 section 4: an indexed platform whose release gets an app beside it keeps its state (no write). A withdrawn row of it comes back (the value is cleared), `repo-missing` stays (R-PU24).
# The recorded asset that is gone is still `asset-replaced`, with an app beside the other asset.
expect {
	kinds = [entry(plat, read_plat), entry(appf, read_app)]
	changes([plat, appf], kinds, h_plat, Err(None)) == []
		and changes([plat, appf], kinds, h_plat, Ok("edited")) == [{ log_index: 1, to: Err(Clear) }]
		and changes([plat, appf], kinds, h_plat, Ok("asset-replaced")) == [{ log_index: 1, to: Err(Clear) }]
		and changes([plat, appf], kinds, h_plat, Ok("repo-missing")) == []
		and changes([appf, plat], kinds, h_plat, Ok("unpublished")) == [{ log_index: 1, to: Err(Clear) }]
		and changes([appf, cli], [entry(appf, read_app), entry(cli, read_pkg)], h_plat, Err(None)) == [{ log_index: 1, to: Ok("asset-replaced") }]
		and changes([appf, cli], [entry(appf, read_app), entry(cli, read_pkg)], h_plat, Ok("edited")) == []
}

# J10 R-PU17 section 3: a withdrawn row stays withdrawn when its release has 2 packages (no candidate), and when the other bundle cannot be read.
expect {
	changes([plat, appf], [entry(plat, read_plat), entry(appf, read_pkg)], h_plat, Ok("edited")) == []
		and changes([plat, appf], [entry(plat, read_plat), entry(appf, Unreadable("bad archive"))], h_plat, Ok("edited")) == []
		and changes([plat, appf, cli], [], h_plat, Ok("edited")) == []
}

# ---- J11, J12: the reconcile ----

zst = |h| "${h}.tar.zst"

indexed = |log_index, tag, hash, withdrawn| { log_index, tag, hash, form, url: "https://github.com/acme/joy/releases/download/${tag}/${hash}.tar.zst", withdrawn }

item = |id, tag, assets| { id, tag, release: { draft: Bool.False, prerelease: Bool.False, published_at: Ok(1792497600000), assets } }

work = |rows, list, kinds| Reconcile.list_work_kinds({ full_name: "acme/joy", rows, old: [], list, kinds })

# J11 section 4 R-PU21 R-PU23: a release with no row of its label and a pair is a candidate (its id goes to the queue, the job reads the bundles). 3 or more of a prefix, and no bundle, are not.
# A pair beside a bundle of another prefix is a candidate too. Slice 314c1 (N8): a tag that has a row of the platform only is a candidate for its app (before: not a candidate).
expect {
	work([], [item(9101, "0.35.0", [plat, appf])], []).candidates == [9101]
		and work([], [item(9101, "0.35.0", [appf, plat]), item(9102, "0.36.0", [plat, appf, cli]), item(9103, "0.37.0", [plat])], []).candidates == [9101, 9103]
		and work([], [item(9101, "0.35.0", [plat, appf, eng(h_cli)])], []).candidates == [9101]
		and work([indexed(1, "0.35.0", h_plat, Err(None))], [item(9101, "0.35.0", [plat, appf])], [entry(appf, read_app)]).candidates == [9101]
}

# J12 R-PU24 R-PU37: the reads of the reconcile. For a row with a value whose recorded asset is one of a pair of a final release: the OTHER asset. No read for a row with no value, a release with one bundle, 3 bundles,
# a release that is a draft or a prerelease, or a row that is not in the list.
expect {
	needs = |rows, list| Reconcile.reads_needed({ full_name: "acme/joy", rows, old: [], list })
	needs([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat, appf])]) == [{ tag: "0.35.0", asset: appf }]
		and needs([indexed(1, "0.35.0", h_plat, Ok("repo-missing"))], [item(9101, "0.35.0", [appf, plat])]) == [{ tag: "0.35.0", asset: appf }]
		and needs([indexed(1, "0.35.0", h_plat, Err(None))], [item(9101, "0.35.0", [plat, appf])]) == []
		and needs([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat])]) == []
		and needs([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat, appf, cli])]) == []
		and needs([indexed(1, "0.35.0", h_plat, Ok("edited"))], []) == []
}

# J11 section 4 R-PU17 R-PU20: an indexed platform whose release gets an app beside it keeps its state (no row write). A withdrawn row comes back, also `repo-missing` (the reconcile reads by id first, R-PU24).
# The recorded asset that is gone is `asset-replaced`. 2 packages, or an app that cannot be read (no entry in `kinds`): the row stays.
expect {
	kinds = [entry(appf, read_app)]
	keep = work([indexed(1, "0.35.0", h_plat, Err(None))], [item(9101, "0.35.0", [plat, appf])], [])
	back = work([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat, appf])], kinds)
	back_missing = work([indexed(1, "0.35.0", h_plat, Ok("repo-missing"))], [item(9101, "0.35.0", [appf, plat])], kinds)
	gone = work([indexed(1, "0.35.0", h_plat, Err(None))], [item(9101, "0.35.0", [appf, cli])], [entry(appf, read_app), entry(cli, read_pkg)])
	two_pkgs = work([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat, appf])], [entry(appf, read_pkg)])
	unread = work([indexed(1, "0.35.0", h_plat, Ok("edited"))], [item(9101, "0.35.0", [plat, appf])], [entry(appf, Unreadable("bad archive"))])
	keep.changes == []
		and back.changes == [{ log_index: 1, to: Err(Clear) }]
		and back_missing.changes == [{ log_index: 1, to: Err(Clear) }]
		and gone.changes == [{ log_index: 1, to: Ok("asset-replaced") }]
		and two_pkgs.changes == []
		and unread.changes == []
}

# Guard (green now): the old views stay: `list_work` and `release_step` have no reads, so a pair is no candidate there (J13).
expect {
	Reconcile.list_work({ full_name: "acme/joy", rows: [], list: [item(9101, "0.35.0", [zst(h_plat), zst(h_app)])] }).candidates == []
		and Webhook.release_step({ action: "published", full_name: "acme/joy", read: final([plat, appf]) }) == TooMany
}

# ---- J14, Q313-5: the other bundle is read for its kind only (the app of joy 0.35.0 has a path entry) ----

joy_app = "app [main!] {\n\tpf: platform \"https://github.com/acme/joy/releases/download/0.35.0/${h_plat}.tar.zst\",\n\tjoy_runtime: \"runtime/main.roc\",\n}\n\nmain! = |_args| Ok({})\n"

# J14 Q313-5: an app header with a path entry (`joy_runtime: "runtime/main.roc"`) gives its kind. Slice 314a (P1): the full header read does not refuse the same text any more: `header_fields` is `Ok` with no dep row for the path entry (slice 313a said `is_err()`, R-PU38 row 14 before 314a).
# A text that is not UTF-8, a text with no header, and a header that does not parse are refused as `header_fields` refuses them.
expect {
	ArchiveRead.kind_of_header(joy_app.to_utf8()) == Ok(App)
		and ArchiveRead.header_fields(joy_app.to_utf8()) == Ok({ kind: App, exposed: [], platform_hash: Ok(h_plat), roc_pin: Err(None), deps: [] })
		and ArchiveRead.kind_of_header("package [Zeta] {}\n".to_utf8()) == Ok(Package)
		and ArchiveRead.kind_of_header("platform \"\"\n\trequires {}\n\texposes []\n\tpackages {}\n\tprovides {}\n".to_utf8()) == Ok(Platform)
		and ArchiveRead.kind_of_header([255, 254, 253]) == ArchiveRead.header_fields([255, 254, 253]).map_ok(|f| f.kind)
		and ArchiveRead.kind_of_header("x = 1\n".to_utf8()) == ArchiveRead.header_fields("x = 1\n".to_utf8()).map_ok(|f| f.kind)
}

# J14 Q313-5: the header file is complete when its member is complete. The real bundle roc-semver 0.2.0 has `main.roc` first. An empty state and the first 300 bytes (a header block and a part of the file) are not.
expect {
	whole = ArchiveRead.empty().push(semver_tar)
	part = ArchiveRead.empty().push(semver_tar.sublist({ start: 0, len: 300 }))
	ArchiveRead.header_seen(whole) and !ArchiveRead.header_seen(part) and !ArchiveRead.header_seen(ArchiveRead.empty())
}

# J10 J4 Q313-5: a platform beside an app that has a path entry is a candidate (the kind is `Read(App)`; the header is not read further). Slice 314c1 (N3): the app is one too.
expect {
	kind = match ArchiveRead.kind_of_header(joy_app.to_utf8()) {
		Ok(k) => Ingest.kind_read_of(Ok(k))
		Err(_) => Unreadable("refused")
	}
	Ingest.resolve_assets({ repo: "joy", names: [plat, appf], kinds: [entry(plat, read_plat), entry(appf, kind)] }) == Ok({ chosen: [plat, appf], many: [] })
}

# ---- J2b: next_read ----

# J2b J1 J2 R-DI4: each pair is read alone, in the order of the first asset of each prefix. The first bundle of the first pair; then its second only when the first was read; then the next pair.
# An `Unreadable` first bundle skips the second bundle of THAT pair, not the other pairs. Names: the bare pair (`plat`, `appf`) and the pair of `engine-`.
expect {
	ea = eng(h_app)
	ep = eng(h_plat)
	names = [plat, appf, ea, ep]
	Ingest.next_read(names, []) == Ok(plat)
		and Ingest.next_read(names, [entry(plat, read_plat)]) == Ok(appf)
		and Ingest.next_read(names, [entry(plat, read_plat), entry(appf, read_app)]) == Ok(ea)
		and Ingest.next_read(names, [entry(plat, Unreadable("bad archive"))]) == Ok(ea)
		and Ingest.next_read(names, [entry(plat, Unreadable("bad archive")), entry(ea, read_app)]) == Ok(ep)
		and Ingest.next_read(names, [entry(plat, read_plat), entry(appf, Unreadable("the hash differs"))]) == Ok(ea)
		and Ingest.next_read(names, [entry(plat, Unreadable("bad archive")), entry(ea, read_app), entry(ep, read_pkg)]) == Err(Done)
		and Ingest.next_read(names, [entry(plat, read_plat), entry(appf, read_app), entry(ea, Unreadable("x"))]) == Err(Done)
}

# J2b J16: a fault of any read ends all reads of the release (the job retries). No pair (one bundle, 3 bundles of a prefix, 2 prefixes with one bundle each): nothing to read. A name that is no bundle is ignored.
expect {
	names = [plat, appf, eng(h_app), eng(h_plat)]
	Ingest.next_read(names, [entry(plat, Fault("status 503"))]) == Err(Done)
		and Ingest.next_read(names, [entry(plat, read_plat), entry(appf, read_app), entry(eng(h_app), Fault("no answer"))]) == Err(Done)
		and Ingest.next_read([plat], []) == Err(Done)
		and Ingest.next_read([plat, appf, cli], []) == Err(Done)
		and Ingest.next_read([plat, eng(h_app)], []) == Err(Done)
		and Ingest.next_read(["docs.tar.gz", plat, "notes.txt", appf], []) == Ok(plat)
}
