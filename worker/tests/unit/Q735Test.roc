import lib.Ingest
import lib.Reconcile
import semver.Semver

Q735Test :: [].{}

# W0 tests of slice 329a, registry part (docs/slices/329-version-in-prefix.md, Design Q735, rules V1 to V6; Registry R-AP15, R-PU6, R-PU23, R-RE19).
# The strip rule itself is tested in packages/records/tests/VersionPrefixTest.roc. Here: where the Worker uses it.
# The case of the repository `lukewilliamboswell/roc-native-windows`: a platform file `roc-native-windows-<X_Y_Z>-<hash>.tar.zst` and an app file `windows-<X_Y_Z>-<hash>.tar.zst` in each release.
# Red now: `parse_url`, `candidate`, `settle`, `label_forms`, `many_warning` and `list_work*` use the raw prefix; `package_assets_at` is a stub that calls `package_assets`.

h1 = "4vJ9JU1bJJE96FWSJKvHsmmFADCg4gpZQff4P3bkLKi"

h2 = "8qbHbw2BbbTHBW1sbeqakYXVKRQM8Ne7pLK7m6CVfeR"

h3 = "CktRuQ2mttgRGkXJtyksdKHjUdc2C4TgDzyB98oEzy8"

h4 = "GgBaCs3NCBuZN12kCJgAW63ydqohFkHEdfdEXBPzLHq"

h5 = "LbUiWL3xVV8hTFYBVdbTNrpDo41NKS6o3LHHuDzjfcY"

h6 = "QWmroo4YnnMqYW3cnxWkFdaTxGD3P7vMSzwMHGbUzwF"

h7 = "US517G5965aydkZ46HS38QLi7UQiSojurfbQfKCELFx"

h8 = "YMN9Qj5jPNp7j14VPcML1B6xGgcPWVZUGLFU3Mnyfaf"

repo = "lukewilliamboswell/roc-native-windows"

base = "github.com/${repo}/releases/download/{v}/"

dl = |tag, file| "https://github.com/${repo}/releases/download/${tag}/${file}"

# ---- V1, V2, V3, V4, R-PU6, R-AP15: Ingest.parse_url ----

# The form, the hash and the version of one URL (the `url` stays the text of the request).
shape : Str -> Try({ form : Str, hash : Str, version : Semver, url : Str }, _)
shape = |url| Ingest.parse_url(url).map_ok(|t| { form: t.form, hash: t.hash, version: t.version, url: t.url })

# R-AP15, R-PU6, V2, V3: the 2 real 0.5.0 URLs. The form ends with the stable prefix. The hash and the `url` keep the raw file name.
expect {
	plat = dl("0.5.0", "roc-native-windows-0_5_0-${h1}.tar.zst")
	as_app = dl("0.5.0", "windows-0_5_0-${h2}.tar.zst")
	shape(plat) == Ok({ form: "${base}roc-native-windows-", hash: h1, version: Semver.new(0, 5, 0), url: plat })
		and shape(as_app) == Ok({ form: "${base}windows-", hash: h2, version: Semver.new(0, 5, 0), url: as_app })
}

# V3 across releases: the form of 0.4.0 and of 0.5.0 is one form (the point of the slice). Also the first release 0.0.1.
expect {
	forms = [dl("0.4.0", "windows-0_4_0-${h1}.tar.zst"), dl("0.5.0", "windows-0_5_0-${h2}.tar.zst"), dl("0.0.1", "windows-0_0_1-${h3}.tar.zst")].map(|u| Ingest.parse_url(u).map_ok(|t| t.form))
	forms == [Ok("${base}windows-"), Ok("${base}windows-"), Ok("${base}windows-")]
}

# V2, V5: `v`, the separators `_` and `.` and the bare prefix. A prefix with an empty stable prefix has the form with no file prefix.
expect {
	forms = [dl("0.5.0", "windows-v0_5_0-${h1}.tar.zst"), dl("0.5.0", "windows_0_5_0_${h1}.tar.zst"), dl("0.5.0", "0_5_0-${h1}.tar.zst"), dl("0.5.0", "${h1}.tar.zst")].map(|u| Ingest.parse_url(u).map_ok(|t| t.form))
	forms == [Ok("${base}windows-"), Ok("${base}windows_"), Ok(base), Ok(base)]
}

# V1 (M1, M2, M3): no strip when the segment is of another version, is inside a word, or is in the middle. The raw prefix stays in the form.
expect {
	forms = [dl("0.5.0", "windows-0_4_0-${h1}.tar.zst"), dl("0.5.0", "foo10_5_0-${h1}.tar.zst"), dl("0.5.0", "windows-0_5_0-x64-${h1}.tar.zst")].map(|u| Ingest.parse_url(u).map_ok(|t| t.form))
	forms == [Ok("${base}windows-0_4_0-"), Ok("${base}foo10_5_0-"), Ok("${base}windows-0_5_0-x64-")]
}

# V4, R-DI5 (M4): a dotted version in the file name gives 2 `X.Y.Z` runs. roc refuses it, so it is no candidate (unchanged).
expect {
	url = dl("0.5.0", "windows-0.5.0-${h1}.tar.zst")
	Ingest.parse_url(url) == Err(Ingest.not_release_url(url))
}

# Q662, V1 PRE, V4: tag `0.6.0-rc1`. The segment `0_6_0-rc1-` and `0_6_0-` give the group of the final release, and the version is the pre-release. A `-rc2-` is another text and stays.
expect {
	got = [dl("0.6.0-rc1", "windows-0_6_0-rc1-${h1}.tar.zst"), dl("0.6.0-rc1", "windows-0_6_0-${h2}.tar.zst"), dl("0.6.0-rc1", "windows-0_6_0-rc2-${h3}.tar.zst")].map(|u| Ingest.parse_url(u).map_ok(|t| (t.form, t.version)))
	pre = Semver.parse("0.6.0-rc1") ?? Semver.new(0, 0, 0)
	got == [Ok(("${base}windows-", pre)), Ok(("${base}windows-", pre)), Ok(("${base}windows-0_6_0-rc2-", pre))]
}

# ---- V6, R-DI4, R-PU6 (M5): 2 package assets with one stable prefix ----

# V6: `windows-0_5_0-<a>` and `windows-<b>` in release 0.5.0 have one stable prefix `windows-`: no candidate for it, in `many`. The version text of the release comes with the call (question Q735-T1).
expect {
	got = Ingest.package_assets_at(["windows-0_5_0-${h1}.tar.zst", "windows-${h2}.tar.zst"], "0.5.0")
	got == { chosen: [], many: ["windows-"] }
}

# V1, V6: 2 prefixes that differ also after the strip are 2 candidates, in the order of the assets. Other files are ignored.
expect {
	got = Ingest.package_assets_at(["roc-native-windows-0_5_0-${h1}.tar.zst", "windows-0_5_0-${h2}.tar.zst", "docs.tar.gz"], "0.5.0")
	got == { chosen: ["roc-native-windows-0_5_0-${h1}.tar.zst", "windows-0_5_0-${h2}.tar.zst"], many: [] }
}

# V5, V6: `0_5_0-<a>` and a real bare file have the same (empty) stable prefix. That is a pair of bare files for Q722 and Q724 (the pair rules are tested in AppNameTest); here the prefix is `many` for `package_assets_at`.
expect {
	got = Ingest.package_assets_at(["0_5_0-${h1}.tar.zst", "${h2}.tar.zst"], "0.5.0")
	got == { chosen: [], many: [""] }
}

# V1 equality in the collision: a segment of another version is a prefix of its own. `windows-0_4_0-` and `windows-` are 2 prefixes in 0.5.0.
expect {
	got = Ingest.package_assets_at(["windows-0_4_0-${h1}.tar.zst", "windows-${h2}.tar.zst"], "0.5.0")
	got == { chosen: ["windows-0_4_0-${h1}.tar.zst", "windows-${h2}.tar.zst"], many: [] }
}

release = |assets| { draft: Bool.False, prerelease: Bool.False, published_at: Ok(5000), assets }

# R-PU6, R-DI4, V6: the candidate rule of the ingest path. The asset of the URL and a second asset with the same stable prefix: 422 `many_package_assets`, with the stable prefix in the text.
expect {
	url = dl("0.5.0", "windows-0_5_0-${h1}.tar.zst")
	match Ingest.parse_url(url) {
		Ok(t) => Ingest.candidate(t, release(["windows-0_5_0-${h1}.tar.zst", "windows-${h2}.tar.zst"])) == Err(Ingest.many_package_assets("0.5.0", "windows-", 2))
		Err(_) => Bool.False
	}
}

# R-PU6: the platform file beside the app file is no collision, and the candidate rule finds the asset of the URL (the raw file name).
expect {
	url = dl("0.5.0", "windows-0_5_0-${h1}.tar.zst")
	match Ingest.parse_url(url) {
		Ok(t) => Ingest.candidate(t, release(["roc-native-windows-0_5_0-${h2}.tar.zst", "windows-0_5_0-${h1}.tar.zst"])) == Ok(5000)
		Err(_) => Bool.False
	}
}

# R-DI4, V6: the warning of the job names the stable prefix. (TW24, the text of the existing line; the text of section 9 of the slice is another proposal, question Q735-T2.)
expect {
	assets = ["windows-0_5_0-${h1}.tar.zst", "windows-${h2}.tar.zst"]
	Ingest.many_warning({ full_name: "acme/win", tag: "0.5.0", assets }) == Ok("acme/win 0.5.0: no candidate for the prefix windows- (2 package assets)")
}

# R-DI4: no warning when the stable prefixes differ.
expect Ingest.many_warning({ full_name: "acme/win", tag: "0.5.0", assets: ["roc-native-windows-0_5_0-${h1}.tar.zst", "windows-0_5_0-${h2}.tar.zst"] }) == Err(None)

# ---- V5, R-AP15, R-PU6 (b) (M9): an empty stable prefix is a bare file for the rules of Q724 ----

bare_target = |tag, file| match Ingest.parse_url("https://github.com/acme/joy/releases/download/${tag}/${file}") {
	Ok(t) => t
	Err(_) => crash "the url must parse"
}

# V5, R-AP15: a bare file under a version prefix has the label forms of a bare file: the plain form and the derived form of the repository.
expect {
	t = bare_target("0.5.0", "0_5_0-${h1}.tar.zst")
	Ingest.label_forms(t) == ["github.com/acme/joy/releases/download/{v}/", "github.com/acme/joy/releases/download/{v}/joy-"]
}

# V5 (M9): an app `0_5_0-<h>` of the repository `joy` gets the derived form; a package or a platform gets the plain form. The `url` is the real URL.
expect {
	t = bare_target("0.5.0", "0_5_0-${h1}.tar.zst")
	as_app = Ingest.settle({ target: t, kind: App, assets: ["0_5_0-${h1}.tar.zst"] }).map_ok(|x| (x.form, x.url))
	as_pkg = Ingest.settle({ target: t, kind: Package, assets: ["0_5_0-${h1}.tar.zst"] }).map_ok(|x| (x.form, x.url))
	url = "https://github.com/acme/joy/releases/download/0.5.0/0_5_0-${h1}.tar.zst"
	as_app == Ok(("github.com/acme/joy/releases/download/{v}/joy-", url)) and as_pkg == Ok(("github.com/acme/joy/releases/download/{v}/", url))
}

# R-PU6 (b), V5, V3: a platform `joy-0_5_0-<h>` beside the bare app. Its shown name is the derived name, so the name is occupied (N5). The stable prefix of the other asset is compared.
expect {
	t = bare_target("0.5.0", "0_5_0-${h1}.tar.zst")
	other = "joy-0_5_0-${h2}.tar.zst"
	Ingest.settle({ target: t, kind: App, assets: [other, "0_5_0-${h1}.tar.zst"] }) == Err(Ingest.name_occupied("0.5.0", "0_5_0-${h1}.tar.zst", other))
}

# R-PU6 (b): an asset with a segment of another release does not occupy the name (it keeps its raw prefix `joy-0_4_0-`).
expect {
	t = bare_target("0.5.0", "0_5_0-${h1}.tar.zst")
	Ingest.settle({ target: t, kind: App, assets: ["joy-0_4_0-${h2}.tar.zst", "0_5_0-${h1}.tar.zst"] }).map_ok(|x| x.form) == Ok("github.com/acme/joy/releases/download/{v}/joy-")
}

# ---- B5, V3, R-PU23 (M6): the reconcile compares stable prefixes ----

tags = ["0.0.1", "0.1.0", "0.1.1", "0.1.2", "0.2.0", "0.3.0", "0.4.0", "0.5.0"]

under = |tag| Str.join_with(tag.split_on("."), "_")

# The GitHub list: 8 releases, 2 assets each (platform, app), newest last. The ids are 1 to 8.
list : List(Reconcile.ListItem)
list = tags.map_with_index(
	|tag, i| {
		h = [h1, h2, h3, h4, h5, h6, h7, h8].get(i) ?? h1
		g = [h1, h2, h3, h4, h5, h6, h7, h8].get((i + 1) % 8) ?? h2
		{ id: i + 1, tag, release: { draft: Bool.False, prerelease: Bool.False, published_at: Ok(1792497600000), assets: ["roc-native-windows-${under(tag)}-${h}.tar.zst", "windows-${under(tag)}-${g}.tar.zst"] } }
	},
)

# One indexed row of a tag. `which` is `roc-native-windows-` or `windows-`; `form_prefix` is the file prefix in the form of the row.
indexed : U64, Str, Str, Str, Str -> Reconcile.Indexed
indexed = |log_index, tag, hash, file, form_prefix| { log_index, tag, hash, form: "${base}${form_prefix}", url: dl(tag, "${file}-${hash}.tar.zst"), withdrawn: Err(None) }

# Log 883 and 884 of the index: the raw forms of 0.5.0 (the hashes are those of the list item of 0.5.0).
raw_rows = [
	indexed(883, "0.5.0", h8, "roc-native-windows-0_5_0", "roc-native-windows-0_5_0-"),
	indexed(884, "0.5.0", h1, "windows-0_5_0", "windows-0_5_0-"),
]

# The rows of the stable forms for all 8 tags.
stable_rows : List(Reconcile.Indexed)
stable_rows = list.join_map(
	|item| {
		i = item.id - 1
		h = [h1, h2, h3, h4, h5, h6, h7, h8].get(i) ?? h1
		g = [h1, h2, h3, h4, h5, h6, h7, h8].get((i + 1) % 8) ?? h2
		[
			indexed(item.id * 2, item.tag, h, "roc-native-windows-${under(item.tag)}", "roc-native-windows-"),
			indexed(item.id * 2 + 1, item.tag, g, "windows-${under(item.tag)}", "windows-"),
		]
	},
)

all_ids = [1, 2, 3, 4, 5, 6, 7, 8]

# R-PU23, B5, V3 (M6): the raw rows of log 883 and 884 do not block the label of the stable form. The 8 releases are all candidates, so 0.5.0 is indexed again in the stable groups. The old rows stay as they are (R-RE6): no change.
expect {
	work = Reconcile.list_work({ full_name: repo, rows: raw_rows, list })
	work.candidates == all_ids and work.changes == []
}

# The same for the reconcile with the reads of pairs (the call of the cron). The kinds are not read: no pair here.
expect {
	work = Reconcile.list_work_kinds({ full_name: repo, rows: raw_rows, old: [], list, kinds: [] })
	work.candidates == all_ids and work.changes == []
}

# R-PU23, R-PU14 (no loop): when each tag has its rows in the stable forms, no release is a candidate. The recorded asset is the raw file name, and it is still there: no change.
expect {
	work = Reconcile.list_work({ full_name: repo, rows: stable_rows, list })
	work.candidates == [] and work.changes == []
}

expect {
	work = Reconcile.list_work_kinds({ full_name: repo, rows: stable_rows, old: [], list, kinds: [] })
	work.candidates == [] and work.changes == []
}

# R-PU23: one stable row does not hide the other label of its tag: only the app of 0.5.0 is indexed in its stable form, so the platform label of 0.5.0 is new, and all 8 releases are candidates (a guard, it holds today too).
expect {
	only_app = [indexed(9, "0.5.0", h1, "windows-0_5_0", "windows-")]
	work = Reconcile.list_work({ full_name: repo, rows: only_app, list })
	work.candidates == all_ids
}

# R-PU23: a release that is not indexed in any form stays a candidate (no regression).
expect Reconcile.list_work({ full_name: repo, rows: [], list }).candidates == all_ids

# ---- V5, V6, Q722, Q724 (T4): the stable bare pair `0_5_0-<h>` beside a real bare file ----

bare_real = "${h2}.tar.zst"

bare_ver = "0_5_0-${h1}.tar.zst"

kind_of = |name, read| { name, read }

resolve_at = |names, kinds| Ingest.resolve_assets_at({ repo: "joy", names, kinds, version: "0.5.0" })

# V6: the 2 files have the same stable prefix (empty). `asset_plan_at` puts them in a pair (`ask`), as 2 real bare files.
expect Ingest.asset_plan_at([bare_real, bare_ver], "0.5.0") == { chosen: [], ask: [bare_real, bare_ver], many: [] }

# V6: 3 files of the stable bare prefix are `many`.
expect Ingest.asset_plan_at([bare_real, bare_ver, "${h3}.tar.zst"], "0.5.0") == { chosen: [], ask: [], many: [""] }

# V1: a file with another stable prefix is alone, and the pair is not changed by it.
expect Ingest.asset_plan_at(["roc-native-windows-0_5_0-${h3}.tar.zst", bare_real, bare_ver], "0.5.0") == { chosen: ["roc-native-windows-0_5_0-${h3}.tar.zst"], ask: [bare_real, bare_ver], many: [] }

# Q722, Q724, V6: the pair exception for a stable bare pair: an app and a platform give both names in `chosen`, as for 2 real bare files (a guard, it holds with the stub).
expect {
	kinds = [kind_of(bare_real, Read(Platform)), kind_of(bare_ver, Read(App))]
	resolve_at([bare_real, bare_ver], kinds) == Ok({ chosen: [bare_real, bare_ver], many: [] })
}

# N4, V6: 2 apps, or 2 packages, in a stable bare pair are `many` with the empty prefix, as 2 real bare files.
expect {
	apps = [kind_of(bare_real, Read(App)), kind_of(bare_ver, Read(App))]
	pkgs = [kind_of(bare_real, Read(Package)), kind_of(bare_ver, Read(Platform))]
	resolve_at([bare_real, bare_ver], apps) == Ok({ chosen: [], many: [""] }) and resolve_at([bare_real, bare_ver], pkgs) == Ok({ chosen: [], many: [""] })
}

# N4, V6: an unreadable bundle of the stable bare pair gives `many` too.
expect resolve_at([bare_real, bare_ver], [kind_of(bare_real, Read(Platform)), kind_of(bare_ver, Unreadable("bad archive"))]) == Ok({ chosen: [], many: [""] })

# N3, N5, V6: the app of a stable bare pair is not in `chosen` when a real file has the derived name (`joy-0_5_0-<h>` has the stable prefix `joy-`).
expect {
	kinds = [kind_of(bare_real, Read(Platform)), kind_of(bare_ver, Read(App))]
	resolve_at([bare_real, bare_ver, "joy-0_5_0-${h3}.tar.zst"], kinds) == Ok({ chosen: [bare_real, "joy-0_5_0-${h3}.tar.zst"], many: [] })
}
