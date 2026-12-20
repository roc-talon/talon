import lib.Ingest
import lib.Problem
import lib.Publish
import lib.Reads
import lib.Reconcile
import lib.Webhook
import records.Release
import semver.Semver

AppNameTest :: [].{}

# W0 tests of slice 314c1 (docs/slices/314c1-registry.md, Design Q724, rules N2 to N8, N10, N11): the label of an app whose file has no prefix.
# `h_plat`, `h_app` and `h_cli` are 3 bundles of acme/joy 0.35.0. The derived prefix of the repository is `joy-`.
# Red now, but the guards: the new functions are `crash "todo"`, and the old ones do not know the derived label.

h_plat = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h_app = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h_cli = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

plat = "${h_plat}.tar.zst"

appf = "${h_app}.tar.zst"

joyf = |h| "joy-${h}.tar.zst"

eng = |h| "engine-${h}.tar.zst"

entry = |name, read| { name, read }

plain = "github.com/acme/joy/releases/download/{v}/"

derived = "${plain}joy-"

url_of = |file| "https://github.com/acme/joy/releases/download/0.35.0/${file}"

target : Str, Str, Str -> Ingest.Target
target = |repo, file, hash| {
	url: "https://github.com/acme/${repo}/releases/download/0.35.0/${file}",
	owner: "acme",
	repo,
	name: "acme/${repo}".with_ascii_lowercased(),
	tag: "0.35.0",
	hash,
	form: "github.com/acme/${repo}/releases/download/{v}/${file.drop_suffix("${hash}.tar.zst")}",
	version: Semver.new(0, 35, 0),
	column: { version: "-9223371870000000000", version_text: "" },
}

bare_app = target("joy", appf, h_app)

with_form = |t, form| { ..t, form }

# ---- N2, N6: label_forms ----

# N2 N6: a URL with no prefix reads the plain label and the derived label, in this order. A URL with a prefix, and a repository with no derived name, read one label.
expect {
	Ingest.label_forms(bare_app) == [plain, derived]
		and Ingest.label_forms(target("joy", joyf(h_app), h_app)) == [derived]
		and Ingest.label_forms(target("joy", eng(h_app), h_app)) == ["${plain}engine-"]
		and Ingest.label_forms(target("--", appf, h_app)) == ["github.com/acme/--/releases/download/{v}/"]
}

# N1 N2: the plain form keeps the repository as the URL has it, the prefix is in lower case. A tag with a text before the version keeps it.
expect {
	Ingest.label_forms(target("Roc-X", appf, h_app)) == ["github.com/acme/Roc-X/releases/download/{v}/", "github.com/acme/Roc-X/releases/download/{v}/x-"]
		and Ingest.label_forms(target("My.App", appf, h_app)) == ["github.com/acme/My.App/releases/download/{v}/", "github.com/acme/My.App/releases/download/{v}/my.app-"]
		and Ingest.label_forms(with_form(bare_app, "github.com/acme/joy/releases/download/core-{v}/")) == ["github.com/acme/joy/releases/download/core-{v}/", "github.com/acme/joy/releases/download/core-{v}/joy-"]
}

# ---- N1, N2, N5: settle ----

settle = |t, kind, assets| Ingest.settle({ target: t, kind, assets })

# N2: an app with no prefix gets the derived form, and only the form changes: the URL is the real one. Alone in its release, beside a platform, and beside a file of another name.
expect {
	want = Ok(with_form(bare_app, derived))
	settle(bare_app, App, [appf]) == want
		and settle(bare_app, App, [plat, appf]) == want
		and settle(bare_app, App, [appf, eng(h_cli), "docs.tar.gz"]) == want
}

# N2: a package and a platform keep the plain form, always: also in a repository with no derived name and beside a file with the app name. An app with a prefix keeps its own form.
expect {
	p = target("joy", plat, h_plat)
	no_name = target("--", plat, h_plat)
	real = target("joy", joyf(h_app), h_app)
	engine = target("joy", eng(h_app), h_app)
	settle(p, Platform, [plat, appf]) == Ok(p)
		and settle(p, Package, [plat, joyf(h_app)]) == Ok(p)
		and settle(no_name, Package, [plat]) == Ok(no_name)
		and settle(real, App, [joyf(h_app), plat]) == Ok(real)
		and settle(engine, App, [eng(h_app), plat]) == Ok(engine)
}

# N1: a repository with no derived name: 422, the app has no name.
expect settle(target("--", appf, h_app), App, [appf]) == Err(Ingest.no_app_name("--"))

# N5: the release has a file with the app name: that file is the app, the bare one is refused and the text names the other. The letter case does not count, and `roc-joy-` has the shown name `joy` too.
expect {
	settle(bare_app, App, [appf, joyf(h_cli)]) == Err(Ingest.name_occupied("0.35.0", appf, joyf(h_cli)))
		and settle(bare_app, App, [plat, "Joy-${h_cli}.tar.zst", appf]) == Err(Ingest.name_occupied("0.35.0", appf, "Joy-${h_cli}.tar.zst"))
		and settle(bare_app, App, ["roc-joy-${h_cli}.tar.zst", appf]) == Err(Ingest.name_occupied("0.35.0", appf, "roc-joy-${h_cli}.tar.zst"))
}

# N5: only a package asset has the name: a provenance file, an archive of another type and a longer name do not.
expect settle(bare_app, App, [appf, "${joyf(h_cli)}.intoto.jsonl", "joy-0.35.0.tar.gz", "joy-cli-${h_cli}.tar.zst"]) == Ok(with_form(bare_app, derived))

# N1, N5: the problems (the texts are proposals, slice file section 6).
expect {
	no_name = Ingest.no_app_name("--")
	taken = Ingest.name_occupied("0.35.0", appf, joyf(h_cli))
	no_name.http_status() == 422
		and no_name.type_of() == "/errors/not-a-candidate"
		and no_name.detail_of() == "the app has no name: its file has no prefix, and the repository name -- has no letter and no digit. Give the file a prefix that is the command name, for example mytool-<hash>.tar.zst"
		and taken.http_status() == 422
		and taken.type_of() == "/errors/not-a-candidate"
		and taken.detail_of() == "the release 0.35.0 has ${joyf(h_cli)}, which has the name that the app ${appf} gets from its repository: only ${joyf(h_cli)} is a candidate for that name. To publish the other app too, give its file another prefix, for example mytool-<hash>.tar.zst"
}

# ---- N6: after_read, after_kind ----

# A label row of `form` with a hash of 32 equal bytes. h1 and h2 are the base58 of 32 bytes of 1 and of 2.
h1 = "4vJ9JU1bJJE96FWSJKvHsmmFADCg4gpZQff4P3bkLKi"

h2 = "8qbHbw2BbbTHBW1sbeqakYXVKRQM8Ne7pLK7m6CVfeR"

label_row : U64, Str, U8, Str -> Ingest.LabelRow
label_row = |log_index, form, byte, url| {
	release: {
		log_index,
		hash: List.repeat(byte, 32),
		form,
		version: "-9222809086901288961",
		version_text: "",
		url,
		tag: Ok("2.0.0"),
		roc_version: Err(Missing),
		repo: Ok("acme/joy"),
		published_at: 1000,
		yanked: Bool.False,
		withdrawn: Err(Missing),
		vias: Ok("3,0"),
		kind: Err(Missing),
	},
	has_ingest: Bool.True,
	is_app: form == derived,
}

row_url = |h| "https://github.com/acme/joy/releases/download/2.0.0/${h}.tar.zst"

answer_index = |got| match got {
	Ok(Answer(r)) => Ok({ log_index: r.log_index, url: r.url })
	_ => Err(NotAnswer)
}

# N6 R-PU14: a POST again of an indexed bare app finds the row of the derived label: 200 with the real URL. The row of the platform of the same release is no conflict. The order of the rows does not count.
expect {
	t = target("joy", "${h1}.tar.zst", h1)
	app_label = label_row(7, derived, 1, row_url(h1))
	plat_label = label_row(6, plain, 2, row_url(h2))
	want = Ok({ log_index: 7, url: row_url(h1) })
	nothing = { facts: Bool.False, events: Bool.False }
	answer_index(Ingest.after_read(t, [plat_label, app_label])) == want
		and answer_index(Ingest.after_read(t, [app_label, plat_label])) == want
		and Ingest.after_read(t, [plat_label, { ..app_label, has_ingest: Bool.False }]) == Ok(AddProvenance(7))
		and Ingest.after_read(t, [plat_label]) == Ok(Index)
		and Publish.after_read(t, [plat_label, app_label], { facts: Bool.True, events: Bool.False }) == Ok(Write(7))
		and Publish.after_read(t, [plat_label], nothing) == Ok(Index)
}

# N6 (Q-C3) R-PU14: the same package is indexed as `joy-<hash>`. A POST of the file with no prefix does not get that row: the package gets its plain label. With a plain row, that row answers, in both orders. After the kind there is no conflict.
expect {
	t = target("joy", "${h1}.tar.zst", h1)
	real = { ..label_row(7, derived, 1, "https://github.com/acme/joy/releases/download/2.0.0/joy-${h1}.tar.zst"), is_app: Bool.False }
	own = label_row(8, plain, 1, row_url(h1))
	nothing = { facts: Bool.False, events: Bool.False }
	want = Ok({ log_index: 8, url: row_url(h1) })
	Ingest.after_read(t, [real]) == Ok(Index)
		and Ingest.after_read(t, [{ ..real, has_ingest: Bool.False }]) == Ok(Index)
		and Publish.after_read(t, [real], nothing) == Ok(Index)
		and Publish.after_read(t, [real, own], { facts: Bool.True, events: Bool.False }) == Ok(Write(8))
		and answer_index(Ingest.after_read(t, [real, own])) == want
		and answer_index(Ingest.after_read(t, [own, real])) == want
		and Ingest.after_kind(t, [real]) == Ok(Go)
}

# Guard (green now), N6 (Q-C3): a POST of `joy-<hash>` itself finds its row, also when the artifact is a package.
expect {
	real = { ..label_row(7, derived, 1, "https://github.com/acme/joy/releases/download/2.0.0/joy-${h1}.tar.zst"), is_app: Bool.False }
	answer_index(Ingest.after_read(target("joy", joyf(h1), h1), [real])) == Ok({ log_index: 7, url: "https://github.com/acme/joy/releases/download/2.0.0/joy-${h1}.tar.zst" })
}

# Guard (green now), N6 R-PU19: a URL with a prefix: the label is known from the URL, so another hash is the 409 at once, with no GitHub call. Also when the row is that of a bare app.
expect {
	t = target("joy", joyf(h1), h1)
	held = label_row(7, derived, 2, row_url(h2))
	Ingest.after_read(t, [held]) == Ok(Conflict(Ingest.label_conflict(t, Ok(h2))))
		and Publish.after_read(t, [held], { facts: Bool.True, events: Bool.True }) == Ok(Conflict(Ingest.label_conflict(t, Ok(h2))))
}

# Guard (green now), N6: the same hash under both names is one row: a POST of the `joy-` file finds the row of the bare file, with the first URL.
expect answer_index(Ingest.after_read(target("joy", joyf(h1), h1), [label_row(7, derived, 1, row_url(h1))])) == Ok({ log_index: 7, url: row_url(h1) })

# N6 R-PU19: after the kind. Only the row of the settled form counts. Another hash there is the 409 of that label, whichever came first (the row has the bare URL or the URL of a real `joy-` file).
expect {
	t = with_form(target("joy", "${h1}.tar.zst", h1), derived)
	p = target("joy", "${h1}.tar.zst", h1)
	plat_label = label_row(6, plain, 2, row_url(h2))
	Ingest.after_kind(t, []) == Ok(Go)
		and Ingest.after_kind(t, [plat_label]) == Ok(Go)
		and Ingest.after_kind(t, [plat_label, label_row(7, derived, 2, row_url(h2))]) == Ok(Conflict(Ingest.label_conflict(t, Ok(h2))))
		and Ingest.after_kind(t, [label_row(7, derived, 2, "https://github.com/acme/joy/releases/download/2.0.0/joy-${h2}.tar.zst")]) == Ok(Conflict(Ingest.label_conflict(t, Ok(h2))))
		and Ingest.after_kind(p, [plat_label]) == Ok(Conflict(Ingest.label_conflict(p, Ok(h2))))
		and Ingest.after_kind(p, [label_row(7, derived, 2, row_url(h2))]) == Ok(Go)
}

# N6 R-AP48: a hash in the row that is not 32 bytes is a fault (500).
expect {
	broken = label_row(7, derived, 1, row_url(h1))
	match Ingest.after_kind(with_form(target("joy", "${h1}.tar.zst", h1), derived), [{ ..broken, release: { ..broken.release, hash: [1, 2] } }]) {
		Err(BadRow(_)) => Bool.True
		_ => Bool.False
	}
}

# ---- N3, N4, N5: resolve_assets, release_step_with ----

resolve = |names, kinds| Ingest.resolve_assets({ repo: "joy", names, kinds })

bare_pair = [entry(plat, Read(Platform)), entry(appf, Read(App))]

# Guard (green now), N5 N3: a pair whose app name is taken by a real file: the platform and the real file, not the bare app. `many` is empty: the release is not wrong for this reason.
expect {
	resolve([plat, appf, joyf(h_cli)], bare_pair) == Ok({ chosen: [plat, joyf(h_cli)], many: [] })
		and resolve([joyf(h_cli), appf, plat], bare_pair) == Ok({ chosen: [joyf(h_cli), plat], many: [] })
		and resolve([plat, appf, "Joy-${h_cli}.tar.zst"], bare_pair) == Ok({ chosen: [plat, "Joy-${h_cli}.tar.zst"], many: [] })
}

# Guard (green now), N1 N3: the repository has no derived name: the pair gives the platform only.
expect Ingest.resolve_assets({ repo: "--", names: [plat, appf], kinds: bare_pair }) == Ok({ chosen: [plat], many: [] })

# Guard (green now), N4: refused as before: 2 bare apps, 2 bare packages, an unreadable bundle, 3 bare bundles. The pair with a real prefix keeps the rule of 313, also with the prefix `joy-`.
expect {
	resolve([plat, appf], [entry(plat, Read(App)), entry(appf, Read(App))]) == Ok({ chosen: [], many: [""] })
		and resolve([plat, appf], [entry(plat, Read(Package)), entry(appf, Read(Platform))]) == Ok({ chosen: [], many: [""] })
		and resolve([plat, appf], [entry(plat, Read(Platform)), entry(appf, Unreadable("bad archive"))]) == Ok({ chosen: [], many: [""] })
		and resolve([plat, appf, "${h_cli}.tar.zst"], []) == Ok({ chosen: [], many: [""] })
		and resolve([joyf(h_plat), joyf(h_app)], [entry(joyf(h_plat), Read(Platform)), entry(joyf(h_app), Read(App))]) == Ok({ chosen: [joyf(h_plat)], many: [] })
}

step = |assets, kinds| Webhook.release_step_with({ action: "published", full_name: "acme/joy", read: { tag: "0.35.0", release: { draft: Bool.False, prerelease: Bool.False, published_at: Ok(1000), assets } }, kinds })

# Guard (green now), N5 R-PU13: a pair whose name is taken gives the URLs of the platform and of the real file.
expect step([plat, appf, joyf(h_cli)], bare_pair) == Ok(IndexMany([url_of(plat), url_of(joyf(h_cli))]))

# ---- N7: recorded_file, row_changes ----

# N7: the recorded asset is the last segment of the URL of the row.
expect [url_of(appf), url_of(eng(h_cli)), "https://example.com/pkg/1.0.0/x.tar.zst", "noslash"].map(Webhook.recorded_file) == [appf, eng(h_cli), "x.tar.zst", "noslash"]

app_hook = |withdrawn| { log_index: 2, hash: h_app, form: derived, url: url_of(appf), withdrawn }

changes = |assets, candidate, withdrawn| Webhook.row_changes({ state: Final({ assets, candidate }), rows: [app_hook(withdrawn)] })

# N7 R-PU17 R-PU20: the row of a bare app whose file is in the release keeps its state (never `asset-replaced` because of the prefix of its label). A file with the prefix in its name is another file.
expect {
	changes([plat, appf], Bool.True, Err(None)) == []
		and changes([plat, appf], Bool.True, Ok("edited")) == [{ log_index: 2, to: Err(Clear) }]
		and changes([plat], Bool.False, Err(None)) == [{ log_index: 2, to: Ok("asset-replaced") }]
		and changes([plat, "${h_cli}.tar.zst"], Bool.True, Err(None)) == [{ log_index: 2, to: Ok("asset-replaced") }]
}

# Guard (green now), N7: the rows with a plain form and with a real prefix: the URL and the form with the hash give the same file.
expect {
	p = { log_index: 1, hash: h_plat, form: plain, url: url_of(plat), withdrawn: Err(None) }
	e = { log_index: 3, hash: h_cli, form: "${plain}engine-", url: url_of(eng(h_cli)), withdrawn: Err(None) }
	Webhook.row_changes({ state: Final({ assets: [plat, eng(h_cli)], candidate: Bool.True }), rows: [p, e] }) == []
		and Webhook.row_changes({ state: Final({ assets: [plat], candidate: Bool.True }), rows: [p, e] }) == [{ log_index: 3, to: Ok("asset-replaced") }]
}

# ---- N7, N8, N10: the reconcile ----

plat_row = |withdrawn| { log_index: 1, tag: "0.35.0", hash: h_plat, form: plain, url: url_of(plat), withdrawn }

app_row = |withdrawn| { log_index: 2, tag: "0.35.0", hash: h_app, form: derived, url: url_of(appf), withdrawn }

joy_row = |withdrawn| { log_index: 3, tag: "0.35.0", hash: h_cli, form: derived, url: url_of(joyf(h_cli)), withdrawn }

item = |assets| { id: 9101, tag: "0.35.0", release: { draft: Bool.False, prerelease: Bool.False, published_at: Ok(1000), assets } }

work = |rows, assets, kinds| Reconcile.list_work_kinds({ full_name: "acme/joy", rows, old: [], list: [item(assets)], kinds })

# N8 R-PU23: both rows of a pair are there: no candidate and no write, in both orders of the files. The second reconcile after the index does nothing (no `asset-replaced`).
expect {
	both = [plat_row(Err(None)), app_row(Err(None))]
	a = work(both, [plat, appf], [])
	b = work(both, [appf, plat], [])
	a.candidates == [] and a.changes == [] and b.candidates == [] and b.changes == []
}

# N8 R-PU23: one of the two rows is missing: the release is a candidate (the job reads the kinds). The present row keeps its state.
expect {
	only_plat = work([plat_row(Err(None))], [plat, appf], [])
	only_app = work([app_row(Err(None))], [plat, appf], [])
	only_plat.candidates == [9101] and only_plat.changes == [] and only_app.candidates == [9101] and only_app.changes == []
}

# N7 N8 R-PU17: an app that is alone in its release: its row is the row of the file, so no candidate and no write.
expect {
	alone = work([app_row(Err(None))], [appf], [])
	alone.candidates == [] and alone.changes == []
}

# N8: after a rename the rows have the form of the old name. The release is the same, so the app is not indexed again under the new name, and no row changes.
expect {
	renamed = |rows| Reconcile.list_work_kinds({ full_name: "acme/jig", rows, old: [], list: [item([plat, appf])], kinds: [] })
	r = renamed([plat_row(Err(None)), app_row(Err(None))])
	alone = Reconcile.list_work_kinds({ full_name: "acme/jig", rows: [app_row(Err(None))], old: [], list: [item([appf])], kinds: [] })
	r.candidates == [] and r.changes == [] and alone.candidates == [] and alone.changes == []
}

# N7 N10 R-PU17 R-PU20: a withdrawn row of a bare app comes back when the release is fine again, with the kind of the other file. The kind of its own file is `App` by its label: no read for it.
expect {
	back = work([plat_row(Err(None)), app_row(Ok("edited"))], [plat, appf], [entry(plat, Read(Platform))])
	two = work([plat_row(Ok("edited")), app_row(Ok("edited"))], [plat, appf], bare_pair)
	alone = work([app_row(Ok("unpublished"))], [appf], [])
	unread = work([plat_row(Err(None)), app_row(Ok("edited"))], [plat, appf], [entry(plat, Unreadable("bad archive"))])
	back.changes == [{ log_index: 2, to: Err(Clear) }]
		and two.changes == [{ log_index: 1, to: Err(Clear) }, { log_index: 2, to: Err(Clear) }]
		and alone.changes == [{ log_index: 2, to: Err(Clear) }]
		and unread.changes == []
}

# N7 R-PU17: the file of the app is gone: only its row gets `asset-replaced`. The file of the platform is gone: only that row.
expect {
	both = [plat_row(Err(None)), app_row(Err(None))]
	work(both, [plat], []).changes == [{ log_index: 2, to: Ok("asset-replaced") }]
		and work(both, [appf], []).changes == [{ log_index: 1, to: Ok("asset-replaced") }]
}

# N8 (Q-C4) R-PU23: one file with no prefix that no row recorded, and the tag has the row of another file: a candidate, the job reads the kind. The old row gets `asset-replaced`. The same for a swapped package and for an app in place of the platform.
expect {
	swapped = work([plat_row(Err(None))], [appf], [])
	other_app = work([app_row(Err(None))], ["${h_cli}.tar.zst"], [])
	again = work([plat_row(Ok("asset-replaced"))], [appf], [])
	swapped == { candidates: [9101], changes: [{ log_index: 1, to: Ok("asset-replaced") }] }
		and other_app == { candidates: [9101], changes: [{ log_index: 2, to: Ok("asset-replaced") }] }
		and again == { candidates: [9101], changes: [] }
}

# Guard (green now), N8 (Q-C4): the tag has the row of an app and the row of a platform, so no label is free: a third file is no candidate.
expect work([plat_row(Err(None)), app_row(Err(None))], ["${h_cli}.tar.zst"], []).candidates == []

# Guard (green now), N8 R-DI5: the tag is not a version: one file or a pair is no candidate.
expect {
	latest = |assets| Reconcile.list_work_kinds({ full_name: "acme/joy", rows: [], old: [], list: [{ ..item(assets), tag: "latest" }], kinds: [] })
	latest([appf]).candidates == [] and latest([plat, appf]).candidates == []
}

# N8 (Q-C4) R-PU37: after the job, each file of the release is recorded. The next reconcile of this release has no candidate, no change and no read, also when a row of a file that is gone is there.
expect {
	after_swap = [plat_row(Ok("asset-replaced")), app_row(Err(None))]
	w = work(after_swap, [appf], [])
	w == { candidates: [], changes: [] }
		and Reconcile.reads_needed({ full_name: "acme/joy", rows: after_swap, old: [], list: [item([appf])] }) == []
		and Reconcile.reads_needed({ full_name: "acme/joy", rows: [plat_row(Err(None)), app_row(Err(None))], old: [], list: [item([plat, appf])] }) == []
}

# N5 (Q-C5), N7, R-PU17: the bare app is indexed, then a `joy-` file is added to the release. After a withdraw and a return the row of the bare app is cleared: N5 is for new rows only. Alone, beside a platform, and after `repo-missing`.
expect {
	clear = [{ log_index: 2, to: Err(Clear) }]
	kinds = [entry(plat, Read(Platform))]
	with_plat = |withdrawn| work([plat_row(Err(None)), app_row(Ok(withdrawn))], [plat, appf, joyf(h_cli)], kinds)
	with_plat("edited").changes == clear
		and with_plat("repo-missing").changes == clear
		and work([app_row(Ok("edited"))], [appf, joyf(h_cli)], []).changes == clear
		and Reconcile.reads_needed({ full_name: "acme/joy", rows: [plat_row(Err(None)), app_row(Ok("edited"))], old: [], list: [item([plat, appf, joyf(h_cli)])] }) == [{ tag: "0.35.0", asset: plat }]
}

# N1 (Q-C5), N7: the same for a repository that now has a name with no derived name (a rename to `--`): the row is there, so its own file decides.
expect Reconcile.list_work_kinds({ full_name: "acme/--", rows: [plat_row(Err(None)), app_row(Ok("edited"))], old: [], list: [item([plat, appf])], kinds: [entry(plat, Read(Platform))] }).changes == [{ log_index: 2, to: Err(Clear) }]

# N7 R-PU24 R-PU37: the reads of the reconcile for a withdrawn app row: the other file of the pair.
expect {
	needs = |rows, assets| Reconcile.reads_needed({ full_name: "acme/joy", rows, old: [], list: [item(assets)] })
	needs([app_row(Ok("edited"))], [plat, appf]) == [{ tag: "0.35.0", asset: plat }]
		and needs([app_row(Ok("edited"))], [appf]) == []
		and needs([app_row(Err(None))], [plat, appf]) == []
}

# Guard (green now), N7 N8: the row of a real `joy-` file is of its own file. The release with both rows gives no work.
expect {
	r = work([plat_row(Err(None)), joy_row(Err(None))], [plat, joyf(h_cli)], [])
	gone = work([plat_row(Err(None)), joy_row(Err(None))], [plat], [])
	r.candidates == [] and r.changes == [] and gone.changes == [{ log_index: 3, to: Ok("asset-replaced") }]
}

# Guard (green now), N7: the claim of the reconcile has the URL of each row.
expect {
	json = "[{\"log_index\":2,\"tag\":\"0.35.0\",\"version_text\":\"\",\"hash\":\"${h_app}\",\"form\":\"${derived}\",\"url\":\"${url_of(appf)}\",\"withdrawn\":\"\"}]"
	Reconcile.indexed_of(json) == Ok([app_row(Err(None))]) and Reconcile.claim_sql().contains("r.url")
}

# ---- N9, N10, N11: the answers ----

rel : U64, Str, Str, Str -> Release.Row
rel = |log_index, hash, group, url| { log_index, hash, group, series: "0.35", version: "0.35.0", url, tag: Ok("0.35.0"), roc_version: Err(None), repo: Ok("acme/joy"), published_at: 1000, yanked: Bool.False, yank_reason: Err(None), withdrawn: Err(None), provenance: ["webhook"], kind: Err(None) }

r_plat = { ..rel(1, h_plat, plain, url_of(plat)), kind: Ok(Platform) }

r_app = { ..rel(2, h_app, derived, url_of(appf)), kind: Ok(App) }

r_joy = { ..rel(3, h_cli, derived, url_of(joyf(h_cli))), kind: Ok(App) }

# N10: the row of a bare app is derived. A platform, a real `joy-` file, a file with another prefix and an app that an old Worker wrote with the plain label are not. The kind does not decide, the URL does.
expect {
	pre = { ..r_plat, version: "0.35.0-rc1", tag: Ok("v0.35.0-rc1"), group: "github.com/acme/joy/releases/download/v{v}/", url: "https://github.com/acme/joy/releases/download/v0.35.0-rc1/${plat}" }
	Reads.is_derived(r_app)
		and Reads.is_derived({ ..r_app, kind: Err(None) })
		and Reads.is_derived({ ..pre, group: "${pre.group}joy-" })
		and !Reads.is_derived(r_plat)
		and !Reads.is_derived(r_joy)
		and !Reads.is_derived({ ..r_joy, group: "${plain}engine-", url: url_of(eng(h_cli)) })
		and !Reads.is_derived({ ..r_plat, kind: Ok(App) })
		and !Reads.is_derived(pre)
}

# N10 (Q-C1): the tag `01.0.0` has the version 1.0.0, so the URL is not the group with the version. A package and a real `joy-` file with such a tag are not derived, a bare app is. A row with another file name and no prefix in its group is not derived.
expect {
	odd = |file| "https://github.com/acme/joy/releases/download/01.0.0/${file}"
	at_odd = |r, file| { ..r, version: "1.0.0", tag: Ok("01.0.0"), url: odd(file) }
	!Reads.is_derived(at_odd(r_plat, plat))
		and !Reads.is_derived(at_odd(r_joy, joyf(h_cli)))
		and Reads.is_derived(at_odd(r_app, appf))
		and !Reads.is_derived({ ..r_plat, url: "https://example.com/pkg/1.0.0/x.tar.zst" })
}

texts = |rows| Str.join_with(rows.map(Release.encode), ",")

# N9 N11 R-AP1 R-AP13: the body of a list has the derived rows in `apps` and the others in `releases`, each in the order of the rows.
expect {
	r_app4 = { ..r_app, log_index: 4 }
	Reads.releases_body({ releases: [r_plat, r_app, r_joy, r_app4], checked: Err(None), repos: [] }) == "{\"releases\":[${texts([r_plat, r_joy])}],\"apps\":[${texts([r_app, r_app4])}],\"checked\":null,\"repos\":[]}"
		and Reads.releases_body({ releases: [r_app], checked: Err(None), repos: [] }) == "{\"releases\":[],\"apps\":[${texts([r_app])}],\"checked\":null,\"repos\":[]}"
}

# N9 N11 R-AP14, R-AP2: the same for the page and for the artifact.
expect {
	art = { hash: h_app, kind: App, exposed: [], platform_hash: Ok(h_plat), roc_pin: Err(None), size: 10, deps: [], target_names: [] }
	Reads.page_body({ releases: [r_plat, r_app], repos: [] }) == "{\"releases\":[${texts([r_plat])}],\"apps\":[${texts([r_app])}],\"repos\":[]}"
		and Reads.artifact_body({ artifact: art, releases: [r_app], repos: [] }).contains(",\"releases\":[],\"apps\":[${texts([r_app])}],\"repos\":[]}")
}

# Guard (green now), N9 R-AP3: the body of rows with no bare app does not change.
expect Reads.releases_body({ releases: [r_plat, r_joy], checked: Err(None), repos: [] }) == "{\"releases\":[${texts([r_plat, r_joy])}],\"checked\":null,\"repos\":[]}"
