import lib.Fail
import lib.Index
import lib.Publish
import lib.Release as Header

AppBesideTest :: [].{}

# L0 tests of slice 313b (docs/slices/313-app-beside-platform.md sections 3, 5 and 9.3; CLI R-DI4, R-DI7, R-PUB2; Registry R-PU6): `tln publish` of a release with a prefix that has 2 bundles, one an app.
# The package or the platform is the candidate. The kind is the first keyword of `main.roc` (R-DI7), read from the bundle: the pure decisions are here, the reads are in `PublishFlow` (`Gather.get!`).
# The texts of the failures are proposals (R-OUT2, TW24). Red now: each new function is `crash "todo"`.

h_plat = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h_app = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h_cli = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

base = "https://github.com/acme/joy/releases/download/0.35.0"

at = |file| "${base}/${file}"

js = |text| text.replace_each("'", "\"")

named = |file| js("{'name':'${file}','size':1234,'browser_download_url':'${at(file)}'}")

release = |assets| js("{'tag_name':'0.35.0','draft':false,'prerelease':false,'published_at':'2026-10-14T10:00:00Z','assets':[${Str.join_with(assets.map(named), ",")}]}")

plan_of = |files| Publish.plan({ api: "https://api.github.com", owner: "acme", repo: "joy", tag: "0.35.0", now: 1792065600, reply: Ok({ status: 200, headers: [], body: release(files) }) })

kind_of : Try(a, Fail) -> Str
kind_of = |result| match result {
	Ok(_) => "ok"
	Err(fail) => fail.kind.name()
}

msg_of : Try(a, Fail) -> Str
msg_of = |result| match result {
	Ok(_) => "ok"
	Err(fail) => fail.message
}

# The kind of a bundle from the text of its header (`Release.read`, R-DI7).
rel = |text| Header.read({ path: "main.roc", text })

app_header = "app [main!] {}\n\nmain! = |_args| Ok({})\n"

pkg_header = "package [Zeta] {}\n"

plat_header = "platform \"\"\n\trequires {}\n\texposes []\n\tpackages {}\n\tprovides {}\n"

# ---- J18: plan ----

# J18 R-PUB2 R-DI4 section 3: a prefix with exactly 2 bundles is a `Pair` with the URLs in asset order (the kind is not known here). One bundle for a prefix is `One(url)`. 2 prefixes with one bundle each are 2 `One`.
# The order is the order of the first asset of each prefix. A pair with no prefix beside a third bundle with another prefix: the pair and the `One`. The files that are no bundle do not count.
expect {
	pf = "${h_plat}.tar.zst"
	af = "${h_app}.tar.zst"
	ef = "engine-${h_cli}.tar.zst"
	plan_of([pf, af]) == Ok([Pair({ prefix: "", first: at(pf), second: at(af) })])
		and plan_of([af, "docs.tar.gz", pf]) == Ok([Pair({ prefix: "", first: at(af), second: at(pf) })])
		and plan_of([pf]) == Ok([One(at(pf))])
		and plan_of([ef, pf]) == Ok([One(at(ef)), One(at(pf))])
		and plan_of([pf, af, ef]) == Ok([Pair({ prefix: "", first: at(pf), second: at(af) }), One(at(ef))])
		and plan_of([ef, pf, "engine-${h_app}.tar.zst"]) == Ok([Pair({ prefix: "engine-", first: at(ef), second: at("engine-${h_app}.tar.zst") }), One(at(pf))])
}

# J18 R-PUB2 R-DI4: 3 bundles of one prefix stop the whole publish with exit 2 (the text P9 of `Publish.assets`). The failures before the plan stay: no bundle (exit 2), a release that is not a release (exit 15).
expect {
	three = plan_of(["${h_plat}.tar.zst", "${h_app}.tar.zst", "${h_cli}.tar.zst"])
	kind_of(three) == "usage"
		and msg_of(three) == "the release 0.35.0 of acme/joy has 3 package assets with no prefix (${h_plat}, ${h_app}, ${h_cli}). A release has one for each prefix."
		and kind_of(plan_of(["docs.tar.gz"])) == "usage"
		and kind_of(Publish.plan({ api: "https://api.github.com", owner: "acme", repo: "joy", tag: "0.35.0", now: 1792065600, reply: Ok({ status: 500, headers: [], body: "" }) })) == "network"
}

# ---- J19: read_of ----

# J19 R-DI7 section 3: the kind is the first keyword of the header. A failure of kind `Network` is a fault (retry later, exit 15). Each other failure is `Unreadable`: the bundle cannot be used, its kind is not known.
expect {
	net = Fail.new(Network, "cannot reach https://github.com/x: no answer in 20 s")
	bad_hash = Fail.new(Integrity, "the hash of the download is not the hash of the URL")
	no_header = Fail.new(Input, "main.roc: the package has no app, package or platform header")
	Publish.read_of(rel(app_header)) == Read(App)
		and Publish.read_of(rel(pkg_header)) == Read(Package)
		and Publish.read_of(rel(plat_header)) == Read(Platform)
		and Publish.read_of(Err(net)) == Fault(net)
		and Publish.read_of(Err(bad_hash)) == Unreadable("the hash of the download is not the hash of the URL")
		and Publish.read_of(Err(no_header)) == Unreadable("main.roc: the package has no app, package or platform header")
		and Publish.read_of(Err(Fail.new(Environment, "cannot read /x/main.roc"))) == Unreadable("cannot read /x/main.roc")
}

# ---- J20: needs_second, settle ----

# J20 J2: only a bundle that was read gives a reason to read the second.
expect {
	Publish.needs_second(Read(App)) and Publish.needs_second(Read(Platform)) and Publish.needs_second(Read(Package))
		and !Publish.needs_second(Unreadable("bad")) and !Publish.needs_second(Fault(Fail.new(Network, "x")))
}

pf_url = at("${h_plat}.tar.zst")

af_url = at("${h_app}.tar.zst")

pair = { prefix: "", first: pf_url, second: af_url }

settle = |first, second| Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair, first, second })

# J20 section 3, R-PUB2: an app and a package or a platform, in both orders: the URL of the non-app. This is the case of joy 0.35.0.
expect {
	swapped = { prefix: "", first: af_url, second: pf_url }
	Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair, first: Read(Platform), second: Read(App) }) == Ok(pf_url)
		and Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair, first: Read(Package), second: Read(App) }) == Ok(pf_url)
		and Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair: swapped, first: Read(App), second: Read(Platform) }) == Ok(pf_url)
		and Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair: swapped, first: Read(App), second: Read(Package) }) == Ok(pf_url)
}

# J20 section 3, R-PUB2, R-DI4: 2 packages or platforms (any mix), and 2 apps: exit 2 before the token, the text P9 (as today), with the 2 hashes in asset order. With a prefix: `with the prefix engine-`.
expect {
	p9 = "the release 0.35.0 of acme/joy has 2 package assets with no prefix (${h_plat}, ${h_app}). A release has one for each prefix."
	prefixed = { prefix: "engine-", first: at("engine-${h_plat}.tar.zst"), second: at("engine-${h_app}.tar.zst") }
	e = Publish.settle({ tag: "0.35.0", owner: "acme", repo: "joy", pair: prefixed, first: Read(Package), second: Read(Package) })
	kind_of(settle(Read(Package), Read(Package))) == "usage"
		and msg_of(settle(Read(Package), Read(Package))) == p9
		and msg_of(settle(Read(Platform), Read(Platform))) == p9
		and msg_of(settle(Read(Package), Read(Platform))) == p9
		and msg_of(settle(Read(App), Read(App))) == p9
		and msg_of(e) == "the release 0.35.0 of acme/joy has 2 package assets with the prefix engine- (${h_plat}, ${h_app}). A release has one for each prefix."
}

# J20 section 3, J17: a bundle that cannot be read (bad archive, wrong hash, too large): its kind is not known, so there is no candidate: exit 2 before the token, the text names the bundle and the reason.
# The first bundle decides first (J2): after an `Unreadable` first, the second is not looked at.
expect {
	why = "the hash of the download is not the hash of the URL"
	second_bad = settle(Read(Platform), Unreadable(why))
	first_bad = settle(Unreadable(why), Read(App))
	kind_of(second_bad) == "usage"
		and msg_of(second_bad) == "the release 0.35.0 of acme/joy has 2 package assets with no prefix, and ${h_app}.tar.zst cannot be read: ${why}. A release has one for each prefix."
		and msg_of(first_bad) == "the release 0.35.0 of acme/joy has 2 package assets with no prefix, and ${h_plat}.tar.zst cannot be read: ${why}. A release has one for each prefix."
		and msg_of(settle(Unreadable(why), Unreadable("other"))) == msg_of(first_bad)
		and kind_of(settle(Unreadable(why), Fault(Fail.new(Network, "x")))) == "usage"
}

# J20 J16: a fault of GitHub during a download (no answer, 5xx) is a retry, never "no candidate": exit 15 (`Network`), the failure of the read. Also for the second bundle after a good first.
expect {
	net = Fail.new(Network, "cannot reach ${af_url}: no answer in 20 s")
	settle(Read(Platform), Fault(net)) == Err(net)
		and settle(Fault(net), Read(App)) == Err(net)
		and kind_of(settle(Read(App), Fault(net))) == "network"
}

# ---- direct mode (section 5): no change ----

# Section 5 R-DI4 R-DI15 (guard, green now): in `direct` mode the names are all that Talon sees, so a release with 2 bare bundles (a platform and an app) still has no candidate, and the warning of R-DI4 names the release.
# `tln` would have to download both bundles to list the versions: it keeps the warning. One more known difference between the modes.
expect {
	page = js("[{'tag_name':'0.35.0','draft':false,'prerelease':false,'published_at':'2026-10-14T10:00:00Z','assets':[{'name':'${h_plat}.tar.zst','size':1234,'browser_download_url':'${at("${h_plat}.tar.zst")}'},{'name':'${h_app}.tar.zst','size':99,'browser_download_url':'${at("${h_app}.tar.zst")}'}]}]")
	got = Index.candidates({ owner: "acme", repo: "joy", pages: [page], known: [] })
	match got {
		Ok({ list, warnings }) => list.is_empty() and warnings == ["acme/joy 0.35.0: the release has 2 package assets with no prefix (${h_plat}, ${h_app}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."]
		Err(_) => Bool.False
	}
}
