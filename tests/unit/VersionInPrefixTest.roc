import lib.Closure
import lib.ClosureIndex
import lib.Ident
import lib.Index
import lib.LogProof
import records.Release

VersionInPrefixTest :: [].{}

# Slice 329b (docs/slices/329-version-in-prefix.md, Design Q735): the CLI part of "a file prefix that holds the version". The strip rule itself (`VersionPrefix.strip`, V1, V2) has its own tests
# in packages/records/tests/VersionPrefixTest.roc. Here: where `tln` uses it. The world is the real repository `lukewilliamboswell/roc-native-windows` (slice 329 section 1): each release has a
# platform `roc-native-windows-X_Y_Z-<hash>.tar.zst` and an app `windows-X_Y_Z-<hash>.tar.zst`. The hashes are real base58 texts of 32 bytes (fixture values, not the real hashes).
# Red before 329b: `Ident.of_url` keeps the raw prefix in the group and in the name (`windows-0_1_1-`), the R-DI4 count is of raw prefixes, and `LogProof.check_release` rebuilds the URL from the
# leaf group (V9). The closure walk test is green before and after 329b (R-DI16: a guard, mutant M7).

h1 = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

h2 = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"

h3 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h4 = "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"

h5 = "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS"

h6 = "7CLzCK6qUz7zmj6nvBxMEFu11HPwQTnCovKiyWzDSLTW"

base : Str
base = "https://github.com/lukewilliamboswell/roc-native-windows/releases/download"

form : Str
form = "github.com/lukewilliamboswell/roc-native-windows/releases/download/{v}/"

# The release URL of a file of the tag.
url : Str, Str -> Str
url = |tag, file| "${base}/${tag}/${file}"

# --- Ident.of_url: the index group (R-DI5, R-ID2, R-ID3, V2) ---

# Slice 329b. R-DI5 R-ID2 R-ID3 R-ID4 V2 (B6): the app files of 0.1.1 and 0.1.2 (`windows-0_1_1-`, `windows-0_1_2-`) are in ONE group: the form ends with the stable prefix `windows-`,
# the name is `lukewilliamboswell/roc-native-windows/windows`. The version is the dotted run (V4). The hash and the URL keep the real file name (V3).
# Red before 329b: the form ends with `windows-0_1_1-`, the name is `.../windows-0_1_1`.
expect {
	view = |text| Ident.of_url(text).map_ok(|i| (i.url, i.name, i.version, i.series, i.group.form, i.label, i.hash))
	u11 = url("0.1.1", "windows-0_1_1-${h1}.tar.zst")
	u12 = url("0.1.2", "windows-0_1_2-${h2}.tar.zst")
	name = "lukewilliamboswell/roc-native-windows/windows"
	got = [view(u11), view(u12)]
	want = [
		Ok((u11, Ok(name), "0.1.1", "0.1", "${form}windows-", Ok("${name}@0.1.1"), h1)),
		Ok((u12, Ok(name), "0.1.2", "0.1", "${form}windows-", Ok("${name}@0.1.2"), h2)),
	]
	if got != want {
		dbg got
	}
	got == want
}

# Slice 329b. R-ID2 R-ID3 V2 (B6): the platform file `roc-native-windows-0_5_0-` of 0.5.0 gives the form `.../{v}/roc-native-windows-` and the name `.../native-windows` (the shown name drops `roc-`).
# `v0_5_0` is stripped too (V1: `v` is optional, lower case). The separator `_` before E is kept in H (`windows_0_5_0_` gives `windows_`).
expect {
	view = |text| Ident.of_url(text).map_ok(|i| (i.name, i.group.form))
	got = [
		view(url("0.5.0", "roc-native-windows-0_5_0-${h3}.tar.zst")),
		view(url("0.5.0", "windows-v0_5_0-${h3}.tar.zst")),
		view(url("0.5.0", "windows_0_5_0_${h3}.tar.zst")),
	]
	want = [
		Ok((Ok("lukewilliamboswell/roc-native-windows/native-windows"), "${form}roc-native-windows-")),
		Ok((Ok("lukewilliamboswell/roc-native-windows/windows"), "${form}windows-")),
		Ok((Ok("lukewilliamboswell/roc-native-windows/windows"), "${form}windows_")),
	]
	if got != want {
		dbg got
	}
	got == want
}

# Slice 329b. R-DI5 Q662 V1 V2 Q735-5 (B6): a pre-release tag `0.6.0-rc1`. `windows-0_6_0-rc1-` and `windows-0_6_0-` give the form `.../{v}/windows-` and the version `0.6.0-rc1`.
# `windows-0_6_0-rc2-` (another pre-release text) keeps its prefix (mutant M10).
expect {
	view = |text| Ident.of_url(text).map_ok(|i| (i.version, i.group.form))
	got = [
		view(url("0.6.0-rc1", "windows-0_6_0-rc1-${h4}.tar.zst")),
		view(url("0.6.0-rc1", "windows-0_6_0-${h4}.tar.zst")),
		view(url("0.6.0-rc1", "windows-0_6_0-rc2-${h4}.tar.zst")),
	]
	want = [
		Ok(("0.6.0-rc1", "${form}windows-")),
		Ok(("0.6.0-rc1", "${form}windows-")),
		Ok(("0.6.0-rc1", "${form}windows-0_6_0-rc2-")),
	]
	if got != want {
		dbg got
	}
	got == want
}

# Slice 329b. R-DI5 V1 Q735-2 Q735-3 (B6): no strip when the segment is not the version of this release (`windows-0_4_0-` in 0.5.0), has no H boundary (`foo10_5_0-`), is in the middle
# (`windows-0_5_0-x64-`), or uses `-` (`windows-0-5-0-`). The form keeps the raw prefix. Green before 329b (a guard against a strip of any `N_N_N`, mutants M1 to M3).
expect {
	view = |file| Ident.of_url(url("0.5.0", "${file}${h5}.tar.zst")).map_ok(|i| i.group.form)
	files = ["windows-0_4_0-", "foo10_5_0-", "windows-0_5_0-x64-", "windows-0-5-0-"]
	got = files.map(view)
	want = files.map(|f| Ok("${form}${f}"))
	if got != want {
		dbg got
	}
	got == want
}

# Slice 329b. R-DI5 V4: a dotted version segment in the file name gives 2 runs: no release URL (`Foreign`), as roc refuses it. Unchanged by 329b (mutant M4).
expect Ident.of_url(url("0.5.0", "windows-0.5.0-${h5}.tar.zst")) == Err(Foreign)

# Slice 329b. V5 Q724 R-ID2 (B6): a file whose stable prefix is empty (`0_5_0-<h>` in 0.5.0) is a bare file. As a package (`of_url`) it is in the plain group `.../{v}/` with the name
# `owner/repo`. As an app (`app_of_url`, tools only) it gets the derived prefix of the repository: `niclas-ahden/joy/joy`, form `.../{v}/joy-`. The URL keeps the real file name.
expect {
	joy = "https://github.com/niclas-ahden/joy/releases/download/0.5.0/0_5_0-${h6}.tar.zst"
	joy_form = "github.com/niclas-ahden/joy/releases/download/{v}/"
	view = |r| r.map_ok(|i| (i.url, i.name, i.group.form, i.hash))
	got = [view(Ident.of_url(joy)), view(Ident.app_of_url(joy).map_err(|_| Foreign))]
	want = [
		Ok((joy, Ok("niclas-ahden/joy"), joy_form, h6)),
		Ok((joy, Ok("niclas-ahden/joy/joy"), "${joy_form}joy-", h6)),
	]
	if got != want {
		dbg got
	}
	got == want
}

# --- Index.candidates (direct mode): R-DI4, R-DI5, R-DI6 with the stable prefix ---

# One release of the GitHub answer (the fields that `Index.candidates` reads). `assets` are file names.
release : Str, Str, List(Str) -> Str
release = |tag, published, assets| {
	asset = |name| "{\"name\":\"${name}\",\"size\":10,\"browser_download_url\":\"${url(tag, name)}\"}"
	"{\"tag_name\":\"${tag}\",\"draft\":false,\"prerelease\":false,\"published_at\":\"${published}\",\"assets\":[${Str.join_with(assets.map(asset), ",")}]}"
}

page : List(Str) -> Str
page = |releases| "[${Str.join_with(releases, ",")}]"

# Slice 329b. R-DI4 R-DI5 R-DI6 R-DI14 V2 V3 (B7): the GitHub list of 3 releases, each with a platform and an app file whose prefix holds the version. One group for each kind of file
# (the stable prefix), for all releases: 6 candidates in 2 forms, the URL of each is the real asset URL. `of_name` with `.../windows` keeps the 3 app files. `new_entry` for
# `.../native-windows` takes the form of the newest one and gives no note of other URL forms (all releases are in one form).
# Red before 329b: 6 forms (one for each file), `of_name` keeps nothing (the names are `.../windows-0_5_0` and so on).
expect {
	pages = [
		page([
			release("0.5.0", "2026-12-01T10:00:00Z", ["roc-native-windows-0_5_0-${h1}.tar.zst", "windows-0_5_0-${h2}.tar.zst"]),
			release("0.4.0", "2026-11-01T10:00:00Z", ["roc-native-windows-0_4_0-${h3}.tar.zst", "windows-0_4_0-${h4}.tar.zst"]),
			release("0.1.2", "2026-10-01T10:00:00Z", ["roc-native-windows-0_1_2-${h5}.tar.zst", "windows-0_1_2-${h6}.tar.zst"]),
		]),
	]
	found = Index.candidates({ owner: "lukewilliamboswell", repo: "roc-native-windows", pages, known: [] })
	view = |list| list.map(|c| (c.tag, c.ident.version, c.ident.group.form, c.url))
	pf = "${form}roc-native-windows-"
	app_g = "${form}windows-"
	want_list = [
		("0.5.0", "0.5.0", pf, url("0.5.0", "roc-native-windows-0_5_0-${h1}.tar.zst")),
		("0.5.0", "0.5.0", app_g, url("0.5.0", "windows-0_5_0-${h2}.tar.zst")),
		("0.4.0", "0.4.0", pf, url("0.4.0", "roc-native-windows-0_4_0-${h3}.tar.zst")),
		("0.4.0", "0.4.0", app_g, url("0.4.0", "windows-0_4_0-${h4}.tar.zst")),
		("0.1.2", "0.1.2", pf, url("0.1.2", "roc-native-windows-0_1_2-${h5}.tar.zst")),
		("0.1.2", "0.1.2", app_g, url("0.1.2", "windows-0_1_2-${h6}.tar.zst")),
	]
	match found {
		Ok({ list, warnings }) => {
			apps = Index.of_name(list, "lukewilliamboswell/roc-native-windows/windows").map(|c| c.ident.version)
			platforms = Index.of_name(list, "lukewilliamboswell/roc-native-windows/native-windows")
			entry = Index.new_entry({ name: "lukewilliamboswell/roc-native-windows", list: platforms, range: "*" }).map_ok(|e| (e.form, e.list.map(|c| c.ident.version), e.note))
			got = (view(list), warnings, apps, entry)
			want = (want_list, [], ["0.5.0", "0.4.0", "0.1.2"], Ok((pf, ["0.5.0", "0.4.0", "0.1.2"], Err(None))))
			if got != want {
				dbg got
			}
			got == want
		}
		Err(_) => Bool.False
	}
}

# Slice 329b. R-DI4 V6 Q735-4 (B7): 2 package assets of one release with one stable prefix (`windows-0_5_0-<a>` and `windows-<b>` in 0.5.0): no candidate of `windows-`, no fallback to the
# raw prefix, and the R-DI4 warning names the stable prefix. The platform file of the release stays a candidate. A release with only `windows-0_4_0-` keeps its candidate.
# The warning is the text of R-DI4 (P4 of slice 279b) with the stable prefix (a PROPOSAL, TW24; slice 329 section 9).
# Red before 329b: the 2 files have 2 raw prefixes, so both are candidates and there is no warning.
expect {
	pages = [
		page([
			release("0.5.0", "2026-12-01T10:00:00Z", ["roc-native-windows-0_5_0-${h1}.tar.zst", "windows-0_5_0-${h2}.tar.zst", "windows-${h3}.tar.zst"]),
			release("0.4.0", "2026-11-01T10:00:00Z", ["windows-0_4_0-${h4}.tar.zst"]),
		]),
	]
	got = Index.candidates({ owner: "lukewilliamboswell", repo: "roc-native-windows", pages, known: [] })
		|> Try.map_ok(|found| (found.list.map(|c| (c.tag, c.ident.group.form)), found.warnings))
	want = Ok((
		[("0.5.0", "${form}roc-native-windows-"), ("0.4.0", "${form}windows-")],
		["lukewilliamboswell/roc-native-windows 0.5.0: the release has 2 package assets with the prefix windows- (${h2}, ${h3}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst."],
	))
	if got != want {
		dbg got
	}
	got == want
}

# --- ClosureIndex.candidates (registry): the real URL of the row, the stable group ---

row : { log_index : U64, hash : Str, group : Str, version : Str, url : Str, yanked : Bool } -> Release.Row
row = |r| {
	log_index: r.log_index,
	hash: r.hash,
	group: r.group,
	series: "0.1",
	version: r.version,
	url: r.url,
	tag: Ok(r.version),
	roc_version: Err(None),
	repo: Ok("lukewilliamboswell/roc-native-windows"),
	published_at: 1790000000000 + r.log_index * 1000,
	yanked: r.yanked,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["ingest"],
	kind: Err(None),
}

# Slice 329b. R-DI6 R-DI14 R-AP17 V3 (B6): the registry rows of the stable group `.../{v}/windows-` (after the re-scan of slice 329 section 6) have the real URLs (`windows-0_1_1-`, `windows-0_1_2-`).
# The candidates of the name `.../windows` are both rows, each with the URL of its row (never a URL made from the group), in one group form. A row of the platform is not of this name.
# Red before 329b: the name of a row URL is `.../windows-0_1_1`, so the name keeps no row.
expect {
	app_g = "${form}windows-"
	rows = [
		row({ log_index: 10, hash: h1, group: app_g, version: "0.1.1", url: url("0.1.1", "windows-0_1_1-${h1}.tar.zst"), yanked: Bool.False }),
		row({ log_index: 11, hash: h2, group: "${form}roc-native-windows-", version: "0.1.2", url: url("0.1.2", "roc-native-windows-0_1_2-${h2}.tar.zst"), yanked: Bool.False }),
		row({ log_index: 12, hash: h3, group: app_g, version: "0.1.2", url: url("0.1.2", "windows-0_1_2-${h3}.tar.zst"), yanked: Bool.False }),
	]
	got = ClosureIndex.candidates({ releases: rows, artifacts: [], name: "lukewilliamboswell/roc-native-windows/windows" }).map(|c| (c.url, c.ident.version, c.ident.group.form))
	want = [(url("0.1.1", "windows-0_1_1-${h1}.tar.zst"), "0.1.1", app_g), (url("0.1.2", "windows-0_1_2-${h3}.tar.zst"), "0.1.2", app_g)]
	if got != want {
		dbg got
	}
	got == want
}

# --- LogProof: R-LV2 exception V9 ---

app_form : Str
app_form = "${form}windows-"

check : { group : Str, version : Str, hash : Str, url : Str }, Str -> Try({}, [EntryDiffers, UrlDiffers])
check = |r, grp| LogProof.check_release(r, { grp, version: r.version, hash: r.hash, time: 1790000000000 })

# Slice 329b. R-LV2 V9 (B8): the leaf `grp` is the stable group `.../{v}/windows-`, the row url has the raw prefix `windows-0_5_0-` of the leaf version 0.5.0: `Ok`.
# The same url for a leaf of version 0.4.0 (row and leaf 0.4.0, tag 0.4.0): the prefix does not strip with 0.4.0, `UrlDiffers` (mutant M8). Another text in place of the version
# (`windows-x-`): `UrlDiffers`. Another hash in the url: `UrlDiffers`. Another tag (`v0.5.0`), another owner: `UrlDiffers` (nothing else may differ). A raw leaf (`grp` ends with
# `windows-0_5_0-`, log 883 and 884) and the same url: `Ok` (as before).
# Red before 329b: the first row gives `UrlDiffers` (the url is not `https://` + grp + hash).
expect {
	r = { group: app_form, version: "0.5.0", hash: h1, url: url("0.5.0", "windows-0_5_0-${h1}.tar.zst") }
	r4 = { group: app_form, version: "0.4.0", hash: h1, url: url("0.4.0", "windows-0_5_0-${h1}.tar.zst") }
	got = [
		("stable leaf, raw url", check(r, app_form)),
		("leaf version 0.4.0", check(r4, app_form)),
		("other text", check({ ..r, url: url("0.5.0", "windows-x-${h1}.tar.zst") }, app_form)),
		("other hash in the url", check({ ..r, url: url("0.5.0", "windows-0_5_0-${h2}.tar.zst") }, app_form)),
		("other tag", check({ ..r, url: url("v0.5.0", "windows-0_5_0-${h1}.tar.zst") }, app_form)),
		("other owner", check({ ..r, url: "https://github.com/someone/roc-native-windows/releases/download/0.5.0/windows-0_5_0-${h1}.tar.zst" }, app_form)),
		("raw leaf, raw url", check({ ..r, group: "${form}windows-0_5_0-" }, "${form}windows-0_5_0-")),
	]
	want = [
		("stable leaf, raw url", Ok({})),
		("leaf version 0.4.0", Err(UrlDiffers)),
		("other text", Err(UrlDiffers)),
		("other hash in the url", Err(UrlDiffers)),
		("other tag", Err(UrlDiffers)),
		("other owner", Err(UrlDiffers)),
		("raw leaf, raw url", Ok({})),
	]
	bad = List.map2(got, want, |g, w| (g, w)).keep_if(|(g, w)| g != w).map(|(g, _)| g)
	if !bad.is_empty() {
		dbg bad
	}
	bad == []
}

# Slice 329b. R-LV2 V9 V5 Q662 (B8): more raw prefixes that strip to the prefix of the leaf group. A pre-release `windows-0_6_0-rc1-` under the tag `0.6.0-rc1` (leaf version `0.6.0-rc1`): `Ok`.
# A package `0_5_0-<h>` whose stable prefix is empty, leaf group `.../{v}/` (the plain group, V5): `Ok`. A raw prefix that strips to ANOTHER prefix than the leaf (`windows-0_5_0-` with the
# leaf `.../{v}/`, or with the leaf `.../{v}/roc-native-windows-`): `UrlDiffers`. A pre-release text that is not the tag (`windows-0_6_0-rc2-`): `UrlDiffers`.
expect {
	rc = { group: app_form, version: "0.6.0-rc1", hash: h1, url: url("0.6.0-rc1", "windows-0_6_0-rc1-${h1}.tar.zst") }
	bare = { group: form, version: "0.5.0", hash: h2, url: url("0.5.0", "0_5_0-${h2}.tar.zst") }
	other = { group: form, version: "0.5.0", hash: h2, url: url("0.5.0", "windows-0_5_0-${h2}.tar.zst") }
	got = [
		("pre-release", check(rc, app_form)),
		("stable bare package", check(bare, form)),
		("strips to windows-, leaf bare", check(other, form)),
		("strips to windows-, leaf of the platform", check({ ..other, group: "${form}roc-native-windows-" }, "${form}roc-native-windows-")),
		("other pre-release text", check({ ..rc, url: url("0.6.0-rc1", "windows-0_6_0-rc2-${h1}.tar.zst") }, app_form)),
	]
	want = [
		("pre-release", Ok({})),
		("stable bare package", Ok({})),
		("strips to windows-, leaf bare", Err(UrlDiffers)),
		("strips to windows-, leaf of the platform", Err(UrlDiffers)),
		("other pre-release text", Err(UrlDiffers)),
	]
	bad = List.map2(got, want, |g, w| (g, w)).keep_if(|(g, w)| g != w).map(|(g, _)| g)
	if !bad.is_empty() {
		dbg bad
	}
	bad == []
}

# Slice 329b. R-LV2 V9 Q724 (B8): V9 holds for a package check (`to_check`, no `derived`) and for a tool check (`derived`). A tool app whose raw prefix `0_5_0-` strips to the empty prefix,
# with the derived leaf group `.../{v}/joy-` of its repository: `Ok` (the Q724 exception with a stable-bare raw prefix). The same url for a package check: `UrlDiffers` (the derived
# exception is for a tool only).
expect {
	pkg : LogProof.Check
	pkg = { text: "w: lukewilliamboswell/roc-native-windows/windows 0.5.0", log_index: 884, group: app_form, version: "0.5.0", hash: h1, url: url("0.5.0", "windows-0_5_0-${h1}.tar.zst") }
	leaf = { grp: app_form, version: "0.5.0", hash: h1, time: 1790000000000 }
	joy_form = "github.com/niclas-ahden/joy/releases/download/{v}/joy-"
	joy_url = "https://github.com/niclas-ahden/joy/releases/download/0.5.0/0_5_0-${h2}.tar.zst"
	tool = { text: "tool niclas-ahden/joy/joy 0.5.0", log_index: 9, group: joy_form, version: "0.5.0", hash: h2, url: joy_url, derived: Bool.True }
	joy_pkg : LogProof.Check
	joy_pkg = { text: tool.text, log_index: 9, group: joy_form, version: "0.5.0", hash: h2, url: joy_url }
	joy_leaf = { grp: joy_form, version: "0.5.0", hash: h2, time: 1790000000000 }
	got = [
		("package check", LogProof.check_leaf(pkg, leaf)),
		("tool check", LogProof.check_leaf({ text: pkg.text, log_index: pkg.log_index, group: pkg.group, version: pkg.version, hash: pkg.hash, url: pkg.url, derived: Bool.True }, leaf)),
		("derived tool, stable bare", LogProof.check_leaf(tool, joy_leaf)),
		("derived url, package check", LogProof.check_leaf(joy_pkg, joy_leaf)),
	]
	want = [
		("package check", Ok({})),
		("tool check", Ok({})),
		("derived tool, stable bare", Ok({})),
		("derived url, package check", Err(UrlDiffers)),
	]
	bad = List.map2(got, want, |g, w| (g, w)).keep_if(|(g, w)| g != w).map(|(g, _)| g)
	if !bad.is_empty() {
		dbg bad
	}
	bad == []
}

# --- Closure: R-DI16, the roc group (Q665 (1)) ---

dep = |alias, value| { alias, value, is_platform: Bool.False }

# Slice 329b. R-DI16 R-C2 R-C3 Q665 (B9): the closure walk keeps the roc group key (the raw prefix). The header names `windows-0_1_2-`, and the package `mid` names `windows-0_1_1-`.
# For roc these are 2 packages (the suffix of the url id differs, slice 329 section 2), so the walk reads both and has 2 rows, neither raised (no R-C2 raise to 0.1.2).
# Green before 329b (a guard, mutant M7: `Closure.key_of` must not take the index group).
expect {
	w12 = url("0.1.2", "windows-0_1_2-${h2}.tar.zst")
	w11 = url("0.1.1", "windows-0_1_1-${h1}.tar.zst")
	mid = "https://github.com/acme/mid/releases/download/1.0.0/${h3}.tar.zst"
	entries = [dep("w", w12), dep("mid", mid)]
	nodes = [{ id: w12, entries: [] }, { id: mid, entries: [dep("w", w11)] }, { id: w11, entries: [] }]
	step = |known| Closure.step({ file: "/p/app/main.roc", entries, nodes: known })
	got = (
		step([]),
		step([{ id: w12, entries: [] }, { id: mid, entries: [dep("w", w11)] }]),
		match step(nodes) {
			Done(walked) => Ok(walked.rows.map(|r| (r.id, r.version, r.raised)))
			_ => Err(NotDone)
		},
	)
	want = (
		Need([w12, mid]),
		Need([w11]),
		Ok([(w12, "0.1.2", Err(None)), (mid, "1.0.0", Err(None)), (w11, "0.1.1", Err(None))]),
	)
	if got != want {
		dbg got
	}
	got == want
}
