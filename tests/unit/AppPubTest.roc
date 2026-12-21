import lib.Fail
import lib.Args
import lib.AuditCheck
import lib.Publish
import lib.YankCheck
import records.Release

AppPubTest :: [].{}

# Slice 314c2b (docs/slices/314c2b-publish-yank-audit.md; Design Q724; rules N17, N18, R-AP17 of N9): `tln publish`, `tln yank` and `tln audit` for an app with no file prefix (a bare app).
# Red now: `Publish.writes`, `Publish.named` and `YankCheck.target` are `crash "todo"`; `Args` does not take `--tool` for `yank`; `AuditCheck.state_of` does not read `apps`.
# The texts are proposals for the review (R-OUT2, TW24). ' stands for " in a JSON text.

h_app = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h_plat = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h_other = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

js = |text| text.replace_each("'", "\"")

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

# ---- N17: `Publish.writes` ----

dl = "https://github.com/niclas-ahden/joy/releases/download/0.35.0/"

u_app = "${dl}${h_app}.tar.zst"

u_plat = "${dl}${h_plat}.tar.zst"

e_app = "${dl}engine-${h_app}.tar.zst"

e_plat = "${dl}engine-${h_plat}.tar.zst"

job = { tag: "0.35.0", owner: "niclas-ahden", repo: "joy" }

# N17 (J3): a pair with no file prefix gives 2 writes: the package or platform first, then the app, whatever the order of the assets. The write of the app has `is_app: True`.
expect {
	app_first = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair: { prefix: "", first: u_app, second: u_plat }, first: Read(App), second: Read(Platform) })
	plat_first = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair: { prefix: "", first: u_plat, second: u_app }, first: Read(Platform), second: Read(App) })
	package_first = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair: { prefix: "", first: u_app, second: u_plat }, first: Read(App), second: Read(Package) })
	want = Ok([{ url: u_plat, is_app: Bool.False }, { url: u_app, is_app: Bool.True }])
	app_first == want and plat_first == want and package_first == want
}

# N4, N17: a pair with a real file prefix (`engine-` two times) stays as in slice 313: one write, the non-app, with `app: False`. A guard (the registry gives the app no label).
expect {
	a = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair: { prefix: "engine-", first: e_app, second: e_plat }, first: Read(App), second: Read(Platform) })
	b = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair: { prefix: "engine-", first: e_plat, second: e_app }, first: Read(Platform), second: Read(App) })
	a == Ok([{ url: e_plat, is_app: Bool.False }]) and b == Ok([{ url: e_plat, is_app: Bool.False }])
}

# N17, J20: the failures are those of `settle`, with the same text and kind, for each pair of reads (2 apps, 2 non-apps, an unreadable bundle, a network fault, the first bundle decides first).
expect {
	pair = { prefix: "", first: u_app, second: u_plat }
	reads = [
		(Read(App), Read(App)),
		(Read(Platform), Read(Package)),
		(Unreadable("not a bundle"), Read(Platform)),
		(Read(App), Unreadable("no main.roc")),
		(Fault(Publish.unreachable("u", "no answer in 20 s")), Unreadable("not read")),
		(Read(Package), Fault(Publish.unreachable("u", "no answer in 20 s"))),
	]
	bad = reads.keep_if(
		|(f, s)| {
			old = Publish.settle({ tag: job.tag, owner: job.owner, repo: job.repo, pair, first: f, second: s })
			new = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair, first: f, second: s })
			kind_of(old) != kind_of(new) or msg_of(old) != msg_of(new)
		},
	)
	dbg bad
	bad == [] and kind_of(Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair, first: Read(App), second: Read(App) })) == "usage"
}

# ---- N17, N10, N12: `Publish.named`, the name in the result line ----

release_body = |group, file, hash, repo| js("{'log_index':42,'hash':'${hash}','group':'${group}','series':'0','version':'0.35.0','url':'https://github.com/${repo}/releases/download/0.35.0/${file}','tag':'0.35.0','roc_version':null,'repo':'${repo}','published_at':1792065600000,'yanked':false,'yank_reason':null,'withdrawn':null,'provenance':['oidc']}")

# N17, N12: the answer of the registry for the app has the derived group and the real URL: the part is `joy/joy`, for a 201 and a 200 (the same body). `roc-x` gives `x`, an upper case name stays as the group has it.
expect {
	derived = release_body("github.com/niclas-ahden/joy/releases/download/{v}/joy-", "${h_app}.tar.zst", h_app, "niclas-ahden/joy")
	rocx = release_body("github.com/acme/roc-x/releases/download/{v}/x-", "${h_app}.tar.zst", h_app, "acme/roc-x")
	upper = release_body("github.com/Acme/Joy/releases/download/{v}/joy-", "${h_app}.tar.zst", h_app, "acme/joy")
	Publish.named({ owner: "niclas-ahden", fallback: "joy", body: derived }) == "joy/joy"
		and Publish.named({ owner: "acme", fallback: "roc-x", body: rocx }) == "roc-x/x"
		and Publish.named({ owner: "Acme", fallback: "Joy", body: upper }) == "Joy/joy"
}

# N10 guard: a package or a platform (the plain group), and a file with a REAL prefix (the group and the file both have `engine-`) are not derived: the part is `fallback`. A body that does not decode is `fallback` too.
expect {
	plain = release_body("github.com/niclas-ahden/joy/releases/download/{v}/", "${h_plat}.tar.zst", h_plat, "niclas-ahden/joy")
	real = release_body("github.com/acme/json/releases/download/{v}/engine-", "engine-${h_app}.tar.zst", h_app, "acme/json")
	Publish.named({ owner: "niclas-ahden", fallback: "joy", body: plain }) == "joy"
		and Publish.named({ owner: "acme", fallback: "json/engine", body: real }) == "json/engine"
		and Publish.named({ owner: "acme", fallback: "json", body: "{}" }) == "json"
		and Publish.named({ owner: "acme", fallback: "json", body: "nope" }) == "json"
}

# ---- N18: `YankCheck.target` ----

origin = "http://127.0.0.1:9"

row_json : U64, Str, Str, Str, Str, Bool -> Str
row_json = |index, hash, group, file, tag, yanked| js("{'log_index':${index.to_str()},'hash':'${hash}','group':'${group}','series':'0','version':'0.35.0','url':'https://github.com/niclas-ahden/joy/releases/download/${tag}/${file}','tag':'${tag}','roc_version':null,'repo':'niclas-ahden/joy','published_at':1792065600000,'yanked':${if (yanked) "true" else "false"},'yank_reason':null,'withdrawn':null,'provenance':['oidc']}")

g_plain = "github.com/niclas-ahden/joy/releases/download/{v}/"

g_app = "github.com/niclas-ahden/joy/releases/download/{v}/joy-"

r_plat = row_json(41, h_plat, g_plain, "${h_plat}.tar.zst", "0.35.0", Bool.False)

r_app = row_json(42, h_app, g_app, "${h_app}.tar.zst", "0.35.0", Bool.False)

r_app_old = row_json(30, h_other, g_app, "${h_other}.tar.zst", "0.34.0", Bool.False)

# A row of `releases` with a real prefix and NO known kind (the member `kind` is missing): it is never read as an app (Q-b1), so it counts as a package or platform.
r_engine = row_json(43, h_other, "github.com/niclas-ahden/joy/releases/download/{v}/engine-", "engine-${h_other}.tar.zst", "0.35.0", Bool.False)

answer_of = |releases, apps| {
	more = if (apps.is_empty()) "" else ",\"apps\":[${Str.join_with(apps, ",")}]"
	"{\"releases\":[${Str.join_with(releases, ",")}]${more},\"checked\":null,\"repos\":[]}"
}

target = |tool, status, body| YankCheck.target({ origin, owner: "niclas-ahden", repo: "joy", tag: "0.35.0", tool, status, body })

index_of = |result| match result {
	Ok(found) => Ok((found.row.log_index, found.name))
	Err(fail) => Err((fail.kind.name(), fail.message))
}

# N18 row 1: `tln yank <tag>` of a pair yanks the package, with or without the row of the app in `apps`. The name is `GITHUB_REPOSITORY`, as today.
expect {
	pair = answer_of([r_plat], [r_app])
	older = answer_of([r_plat], [])
	index_of(target(Bool.False, 200, pair)) == Ok((41, "niclas-ahden/joy"))
		and index_of(target(Bool.False, 200, older)) == Ok((41, "niclas-ahden/joy"))
}

# N18 rows 2 and 4: `--tool` yanks the app of a pair. A release that has only an app needs no flag; with the flag it is the same. The name is the derived name (N12, from the group).
expect {
	pair = answer_of([r_plat], [r_app])
	only = answer_of([], [r_app])
	index_of(target(Bool.True, 200, pair)) == Ok((42, "niclas-ahden/joy/joy"))
		and index_of(target(Bool.False, 200, only)) == Ok((42, "niclas-ahden/joy/joy"))
		and index_of(target(Bool.True, 200, only)) == Ok((42, "niclas-ahden/joy/joy"))
}

# N18 rows 3 and 6: no row of the tag in either list (also a tag of another version, and a 404): the text of `release`, with and with no `--tool`.
expect {
	other_tag = answer_of([], [r_app_old])
	none_text = "niclas-ahden/joy has no indexed release for the tag 0.35.0. Run tln publish for the tag first, or wait until the registry indexes it."
	index_of(target(Bool.False, 200, other_tag)) == Err(("usage", none_text))
		and index_of(target(Bool.True, 200, other_tag)) == Err(("usage", none_text))
		and index_of(target(Bool.False, 404, "{}")) == Err(("usage", none_text))
		and index_of(target(Bool.True, 404, "{}")) == Err(("usage", none_text))
}

# N18 row 5 (P3): `--tool` on a release that has only a package, with an older registry too: kind `Usage` (exit 2), a text that names the other command. A row of `releases` with no known kind (`r_engine`) is not read as an app (Q-b1): the text is the same.
expect {
	text = "niclas-ahden/joy has no app for the tag 0.35.0: the release has only a package. Run tln yank 0.35.0 with no --tool to yank the package."
	index_of(target(Bool.True, 200, answer_of([r_plat], []))) == Err(("usage", text))
		and index_of(target(Bool.True, 200, answer_of([r_engine], []))) == Err(("usage", text))
}

# N18 row 7: 2 rows of the tag on the side that the flag chooses is an internal error, as for `release` today. A row of the other side does not count. A row with no known kind (`r_engine`) counts as a non-app (Q-b1).
expect {
	two_apps = answer_of([r_plat], [r_app, row_json(44, h_other, g_app, "${h_other}.tar.zst", "0.35.0", Bool.False)])
	two_plat = answer_of([r_plat, r_engine], [r_app])
	index_of(target(Bool.True, 200, two_apps)) == Err(("internal", "the registry gave 2 releases for the tag 0.35.0 (log indexes 42, 44)"))
		and index_of(target(Bool.False, 200, two_plat)) == Err(("internal", "the registry gave 2 releases for the tag 0.35.0 (log indexes 41, 43)"))
		and index_of(target(Bool.True, 200, two_plat)) == Ok((42, "niclas-ahden/joy/joy"))
}

# ---- Q-b1 (Design Q724, answer of the user 2026-12-20): an app with a REAL prefix is in `releases` with `kind` app ----

# The same row with the member `kind`.
with_kind = |body, kind| body.replace_each("\"provenance\"", "\"kind\":\"${kind}\",\"provenance\"")

# 41: a package (kind package). 43: the app `engine-` (kind app). 45: a second app `other-`. 46: a row with no kind. 47: a platform.
k_pkg = with_kind(r_plat, "package")

k_eng = with_kind(r_engine, "app")

k_eng2 = with_kind(row_json(45, h_other, "github.com/niclas-ahden/joy/releases/download/{v}/other-", "other-${h_other}.tar.zst", "0.35.0", Bool.False), "app")

k_none = row_json(46, h_other, "github.com/niclas-ahden/joy/releases/download/{v}/misc-", "misc-${h_other}.tar.zst", "0.35.0", Bool.False)

k_plat = with_kind(row_json(47, h_other, g_plain, "${h_other}.tar.zst", "0.35.0", Bool.False), "platform")

# Q-b1, N18 (1): with no flag, a release with a package and an app that has a real prefix: the one row that is NOT an app is yanked (today: an internal error, 2 rows). The name is `GITHUB_REPOSITORY`, as today. A platform is a non-app too.
expect {
	index_of(target(Bool.False, 200, answer_of([k_pkg, k_eng], []))) == Ok((41, "niclas-ahden/joy"))
		and index_of(target(Bool.False, 200, answer_of([k_eng, k_pkg], []))) == Ok((41, "niclas-ahden/joy"))
		and index_of(target(Bool.False, 200, answer_of([k_eng, k_plat], [r_app]))) == Ok((47, "niclas-ahden/joy"))
}

# Q-b1: with no flag and only an app that has a real prefix (no non-app row): it is yanked, as today. With a derived app in `apps` too, the row of `releases` still wins (as today: `releases` first).
expect {
	index_of(target(Bool.False, 200, answer_of([k_eng], []))) == Ok((43, "niclas-ahden/joy"))
		and index_of(target(Bool.False, 200, answer_of([k_eng], [r_app]))) == Ok((43, "niclas-ahden/joy"))
}

# Q-b1: `--tool` reads `apps` first. With no row of the tag there, it takes the one row of `releases` with kind app. The name of that app is the name of its group (N12): `niclas-ahden/joy/engine`. A row of `apps` wins over a row of `releases`.
expect {
	index_of(target(Bool.True, 200, answer_of([k_pkg, k_eng], []))) == Ok((43, "niclas-ahden/joy/engine"))
		and index_of(target(Bool.True, 200, answer_of([k_eng], []))) == Ok((43, "niclas-ahden/joy/engine"))
		and index_of(target(Bool.True, 200, answer_of([k_pkg, k_eng], [r_app]))) == Ok((42, "niclas-ahden/joy/joy"))
}

# Q-b1: a row with no known kind is never read as an app. Beside an app it counts as NOT an app (proposal): with no flag it is the row that is yanked, with `--tool` the app is.
expect {
	index_of(target(Bool.False, 200, answer_of([k_none, k_eng], []))) == Ok((46, "niclas-ahden/joy"))
		and index_of(target(Bool.True, 200, answer_of([k_none, k_eng], []))) == Ok((43, "niclas-ahden/joy/engine"))
		and index_of(target(Bool.True, 200, answer_of([k_none], []))) == Err(("usage", "niclas-ahden/joy has no app for the tag 0.35.0: the release has only a package. Run tln yank 0.35.0 with no --tool to yank the package."))
}

# Q-b1: 2 apps or 2 non-apps of one tag on the chosen side: the internal error stays. The text has the log indexes of the rows of the chosen side only (the app 43 is not named in the first, the package 41 is not named in the second).
expect {
	text = |a, b| "the registry gave 2 releases for the tag 0.35.0 (log indexes ${a}, ${b})"
	index_of(target(Bool.False, 200, answer_of([k_pkg, k_eng, k_none], []))) == Err(("internal", text("41", "46")))
		and index_of(target(Bool.True, 200, answer_of([k_pkg, k_eng, k_eng2], []))) == Err(("internal", text("43", "45")))
		and index_of(target(Bool.False, 200, answer_of([k_eng, k_eng2], []))) == Err(("internal", text("43", "45")))
}

# N18 row 8, guard: the other failures are those of `release` (a body that is no list is `network`, a 500 is refused with the registry text).
expect {
	got = target(Bool.True, 200, "nope")
	same = YankCheck.release({ origin, owner: "niclas-ahden", repo: "joy", tag: "0.35.0", status: 200, body: "nope" })
	kind_of(got) == "network" and msg_of(got) == msg_of(same)
}

# N18 (R-FL12, R-CM21): `--tool` is a flag of `yank`. It takes no value, so the tag stays the operand, before or after it. It stays refused for the commands that did not take it. A guard: `--tool` of `install` and `update`.
expect {
	a = Args.parse(["yank", "--tool", "0.35.0"])
	b = Args.parse(["yank", "0.35.0", "--tool", "--undo"])
	has_tool = |parsed| match parsed {
		Ok(args) => args.options.any(|(name, _)| name == "--tool") and args.operands == ["0.35.0"]
		Err(_) => Bool.False
	}
	refused = |words| match Args.parse(words) {
		Ok(_) => "parsed"
		Err(e) => e.fail.message
	}
	has_tool(a) and has_tool(b)
		and refused(["publish", "--tool"]) == "flag '--tool' is not for 'publish'"
		and refused(["audit", "--tool"]) == "flag '--tool' is not for 'audit'"
		and refused(["move", "--tool", "1.0.0"]) == "flag '--tool' is not for 'move'"
		and refused(["update", "--tool"]) == "parsed"
}

# ---- R-AP17, N9: `tln audit` of a tool that is a bare app ----

form = |name| "github.com/${name}/releases/download/{v}/"

bare = |name, version, hash| "https://github.com/${name}/releases/download/${version}/${hash}.tar.zst"

u_qux = bare("acme/qux", "1.0.0", h_app)

u_pkg = bare("acme/qux", "1.0.0", h_plat)

# The row of a derived app in `apps` (N10): the derived group, the real URL.
app_row : _, _, _, _ -> Release.Row
app_row = |name, prefix, version, hash| {
	log_index: 7,
	hash,
	group: "${form(name)}${prefix}",
	series: "1",
	version,
	url: bare(name, version, hash),
	tag: Ok(version),
	roc_version: Err(None),
	repo: Ok(name),
	published_at: 1790000000000,
	yanked: Bool.False,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["webhook"],
	kind: Ok(App),
}

active = |name| { name, state: Active, successor: Err(None), state_at: 1700000000000, owner_changed: Err(None) }

answer_with = |releases, apps| {
	artifacts: [],
	releases,
	apps,
	epochs: [],
	runs: [],
	nearest: [],
	hints: [],
	log_size: 50,
	unknown: [],
	checked: [],
	repos: [active("acme/qux")],
}

# The entry of a project tool whose `url` has no file prefix (`entries`, R-PT8): the name and the group are the plain ones, as today.
tool_entries = AuditCheck.entries({ members: [], tools: [{ key: "qux", url: u_qux }] })

summary = |got| (got.checked, got.findings.map(|f| (f.entry.name, f.entry.hash, f.reason)), got.unindexed.map(|e| e.hash))

# R-AU1, R-AP17, N9: a yanked derived app that a tool uses is found in `apps`, with its hash, its version and the derived group of the repository of the URL. The finding names the app `acme/qux/qux` (N12, a proposal for the text).
# The group of the finding is the derived group (as for a file with a real prefix) and `why` is the name. The yank reason is kept. The entry still has the key `qux`, so the fix is `tln update --tool qux`.
expect {
	row = { ..app_row("acme/qux", "qux-", "1.0.0", h_app), yanked: Bool.True, yank_reason: Ok("bad build") }
	got = AuditCheck.of_answer({ answer: answer_with([], [row]), entries: tool_entries })
	summary(got) == (1, [("acme/qux/qux", h_app, Yanked)], [])
		and got.findings.map(|f| (f.yank_reason, f.entry.tool, f.entry.group, f.entry.why)) == [(Ok("bad build"), Ok("qux"), "${form("acme/qux")}qux-", "acme/qux/qux")]
		and AuditCheck.fix(got.findings.first() ?? crash "no finding") == "tln update --tool qux"
}

# R-AU1, N9: a live derived app is checked and clean: it is counted, it is not "not indexed", it gives no finding.
expect {
	got = AuditCheck.of_answer({ answer: answer_with([], [app_row("acme/qux", "qux-", "1.0.0", h_app)]), entries: tool_entries })
	summary(got) == (1, [], [])
}

# R-AU2, R-AU13, N9: a withdrawn derived app: `asset-replaced` fails, `deleted` is a warning reason (`release-missing`). The first reason of R-AU13 wins (a yank first).
expect {
	reasons = |row| AuditCheck.of_answer({ answer: answer_with([], [row]), entries: tool_entries }).findings.map(|f| f.reason)
	live = app_row("acme/qux", "qux-", "1.0.0", h_app)
	reasons({ ..live, withdrawn: Ok("asset-replaced") }) == [AssetReplaced]
		and reasons({ ..live, withdrawn: Ok("deleted") }) == [ReleaseMissing]
		and reasons({ ..live, yanked: Bool.True, withdrawn: Ok("asset-replaced") }) == [Yanked]
}

# R-AU1: the row of `apps` belongs to the entry only when the hash, the version and the derived group of the repository of the URL are the same (N13). Another hash, another version, another repository: "not indexed", no finding.
expect {
	check = |row| summary(AuditCheck.of_answer({ answer: answer_with([], [row]), entries: tool_entries }))
	base = { ..app_row("acme/qux", "qux-", "1.0.0", h_app), yanked: Bool.True }
	check({ ..base, hash: h_other }) == (0, [], [h_app])
		and check({ ..base, version: "1.1.0" }) == (0, [], [h_app])
		and check({ ..base, group: "${form("acme/other")}qux-" }) == (0, [], [h_app])
		and check({ ..base, group: "${form("acme/qux")}other-" }) == (0, [], [h_app])
		and check({ ..base, group: form("acme/qux") }) == (0, [], [h_app])
}

# R-AU1, R-AP17 (guard): the audit of a PACKAGE never reads `apps`. A closure entry with a bare URL that is no tool has no row in `releases`: it is "not indexed", even when `apps` has a row with its hash and the derived group.
expect {
	pkg_entries = AuditCheck.entries({
		members: [
			{
				file: "/p/main.roc",
				walked: {
					rows: [{ id: u_qux, kind: Release, alias: "qux", name: "acme/qux", form: form("acme/qux"), version: "1.0.0", series: "1", direct: Bool.True, via: Err(None), raised: Err(None), is_platform: Bool.False }],
					links: [{ from: Err(Header), alias: "qux", to: u_qux }],
				},
			},
		],
		tools: [],
	})
	row = { ..app_row("acme/qux", "qux-", "1.0.0", h_app), yanked: Bool.True }
	got = AuditCheck.of_answer({ answer: answer_with([], [row]), entries: pkg_entries })
	pkg_entries.map(|e| e.tool) == [Err(None)] and summary(got) == (0, [], [h_app])
}

# R-AU1 (guard): an older registry has no `apps` (the decoder gives the empty list). A tool whose bare row is in `releases` with the plain group is checked as today, with the name `acme/qux`.
expect {
	row = { ..app_row("acme/qux", "", "1.0.0", h_app), yanked: Bool.True }
	got = AuditCheck.of_answer({ answer: answer_with([row], []), entries: tool_entries })
	summary(got) == (1, [("acme/qux", h_app, Yanked)], [])
}

# R-AU1 (guard): a tool that is a package URL with the same hash as a row of `releases` keeps the row of `releases`, even when `apps` has a derived row of another hash for the same repository and version.
expect {
	pkg_tool = AuditCheck.entries({ members: [], tools: [{ key: "qux", url: u_pkg }] })
	row = { ..app_row("acme/qux", "", "1.0.0", h_plat), yanked: Bool.True }
	got = AuditCheck.of_answer({ answer: answer_with([row], [app_row("acme/qux", "qux-", "1.0.0", h_app)]), entries: pkg_tool })
	summary(got) == (1, [("acme/qux", h_plat, Yanked)], [])
}

# R-AU1, N9: `state_of` of a tool entry gives the row of `apps` and its `repos` item.
expect {
	row = app_row("acme/qux", "qux-", "1.0.0", h_app)
	entry = tool_entries.first() ?? crash "no entry"
	AuditCheck.state_of({ answer: answer_with([], [row]), entry }) == Ok({ row, repo: Ok(active("acme/qux")) })
}

# ---- Q-b4 (Design Q724, N15, R-AU9): an `[audit] ignore` item and the name of a derived tool ----

# The entry of a derived tool, as `of_answer` gives it after N9 (the derived name and group) and the finding of a yank. Written out, so that these expects do not depend on the code of `state_of`.
derived_entry = {
	url: u_qux,
	name: "acme/qux/qux",
	group: "${form("acme/qux")}qux-",
	version: "1.0.0",
	hash: h_app,
	alias: Err(None),
	edge: "qux",
	via: [],
	tool: Ok("qux"),
	members: [],
	why: "acme/qux/qux",
}

yanked_finding = |entry| { entry, reason: Yanked, ignored: Err(None), since: Err(None), yank_reason: Err(None), new_hash: Err(None), successor: Err(None) }

ignore_of = |entry, items| {
	got = AuditCheck.ignore({ findings: [yanked_finding(entry)], items })
	(got.findings.map(|f| f.ignored), got.unused)
}

# Q-b4: an item matches a derived tool by its derived name (as today) and by `owner/repo` (the name of the key `ref`, one tool by N15). The letter case does not count (R-AP56). The finding keeps the item as written.
expect {
	ignore_of(derived_entry, ["acme/qux/qux@1.0.0:yanked"]) == ([Ok("acme/qux/qux@1.0.0:yanked")], [])
		and ignore_of(derived_entry, ["acme/qux@1.0.0:yanked"]) == ([Ok("acme/qux@1.0.0:yanked")], [])
		and ignore_of(derived_entry, ["Acme/QUX@1.0.0:yanked"]) == ([Ok("Acme/QUX@1.0.0:yanked")], [])
}

# Q-b4, guard: an item of another repository, another file prefix, another version or another reason does not match. The item is `unused` (R-AU11) and the finding stays.
expect {
	no = |item| ignore_of(derived_entry, [item]) == ([Err(None)], [item])
	no("acme/other@1.0.0:yanked")
		and no("acme/other/qux@1.0.0:yanked")
		and no("acme/qux/other@1.0.0:yanked")
		and no("acme/qux@1.0.1:yanked")
		and no("acme/qux@1.0.0:asset-replaced")
		and no("other/qux@1.0.0:yanked")
}

# Q-b4, R-AU11: an item that matches next to one that does not: the finding is ignored by the first, and only the second is `unused`.
expect {
	ignore_of(derived_entry, ["acme/qux@1.0.0:yanked", "acme/qux/other@1.0.0:yanked"]) == ([Ok("acme/qux@1.0.0:yanked")], ["acme/qux/other@1.0.0:yanked"])
		and ignore_of(derived_entry, ["acme/qux/other@1.0.0:yanked", "acme/qux/qux@1.0.0:yanked"]) == ([Ok("acme/qux/qux@1.0.0:yanked")], ["acme/qux/other@1.0.0:yanked"])
}

# Q-b4: a PACKAGE entry is not changed. A package `acme/qux` (no `tool`, the plain group) is ignored by `acme/qux@...` only. The derived name of its repository does not match it. A tool that has the plain group (an older registry, name `acme/qux`) is as today: by its name only.
expect {
	pkg_entry = { ..derived_entry, name: "acme/qux", group: form("acme/qux"), tool: Err(None), edge: "qux", why: "acme/qux" }
	old_tool = { ..pkg_entry, tool: Ok("qux") }
	ignore_of(pkg_entry, ["acme/qux@1.0.0:yanked"]) == ([Ok("acme/qux@1.0.0:yanked")], [])
		and ignore_of(pkg_entry, ["acme/qux/qux@1.0.0:yanked"]) == ([Err(None)], ["acme/qux/qux@1.0.0:yanked"])
		and ignore_of(old_tool, ["acme/qux@1.0.0:yanked"]) == ([Ok("acme/qux@1.0.0:yanked")], [])
}

# R-AU1, N9 with slice 317 (HS3): the URL of the tool has another letter case of the owner and the repository than the row of `apps`: the row is found, and the finding has the spelling of the registry. HS6: another file prefix in another letter case is another group.
expect {
	stored = { ..app_row("Acme/Qux", "qux-", "1.0.0", h_app), yanked: Bool.True }
	other = { ..app_row("Acme/Qux", "QUX-", "1.0.0", h_app), yanked: Bool.True }
	found = |row| AuditCheck.of_answer({ answer: answer_with([], [row]), entries: tool_entries }).findings.map(|f| f.entry.name)
	found(stored) == ["Acme/Qux/qux"] and found(other) == []
}
