import lib.Problem
import lib.Toolchains

ReleaseRowsTest :: [].{}

# W0 tests of slice 268 (docs/slices/268-release-rows.md): one compiler tag becomes `toolchains` rows (Registry R-AP6, R-AP57, R-SG3, R-IK9; Design Q647, Q649, Q651 (A) (B), Q657, Q663 (3);
# D-LEAF, D-ASSET and D-DONE of docs/slices/267-roc-releases-registry.md, sections 2 and 7).
# The ids were made with python (int), not with the Roc code: 0.1.0 = (1 << 59) + (1 << 34) + 511, its twin + (2 << 59).

rel = "0.1.0"

rel_id = 576460769483293183

rels = "0.1.0-safe"

rels_id = 1729382274090140159

t1 = "nightly-2026-10-21-5349569"

n1 = 5569317737833

t1s = "nightly-2026-10-21-5349569-safe"

n1s = 1152927073924584809

# 0.1.0 was published 2026-11-30T02:25:48Z (research/roc-0.1.0/RELEASE.md section 1).
p = 1796005548000

hour = 3600000

day = 86400000

hx = |c| c.repeat(64)

# ---- step 1 (R-AP57, R-IK9) ----

# R-AP57 step 1, R-IK9 code 1 and code 3, Q663 (3): a release tag and a release twin have an id, so the next action is the D1 read of their rows (changes SafeTwinsTest of slice 278).
expect Toolchains.start_compiler(rel) == ReadRows(rel_id)

expect Toolchains.start_compiler(rels) == ReadRows(rels_id)

# R-IK9, Q650 D3: a prerelease, a `v` tag and a version over the limits have no id: 422 as today (guard).
expect {
	got = ["0.1.0-rc1", "v0.1.0", "4096.0.0", "0.1"].map(Toolchains.start_compiler)
	got == ["0.1.0-rc1", "v0.1.0", "4096.0.0", "0.1"].map(|t| Refuse(Toolchains.not_nightly(t)))
}

# Proposal Q268-1 (slice 267 section 5, ROLLBACK risk, and section 7, switches): with the release switch off, a release tag and a release twin get the answer of today.
expect Toolchains.start_put(rel, Bool.False) == Refuse(Toolchains.not_nightly(rel))

expect Toolchains.start_put(rels, Bool.False) == Refuse(Toolchains.not_nightly(rels))

# Proposal Q268-1: the release switch does not touch the nightly line (the bot keeps its PUT of nightlies until its right is dropped, slice 271).
expect Toolchains.start_put(t1, Bool.False) == ReadRows(n1) and Toolchains.start_put(t1s, Bool.False) == ReadRows(n1s)

expect Toolchains.start_put(rel, Bool.True) == ReadRows(rel_id) and Toolchains.start_put(t1, Bool.True) == ReadRows(n1)

expect Toolchains.start_put("v0.1.0", Bool.True) == Refuse(Toolchains.not_nightly("v0.1.0"))

# Q268-2 (a), Design Q670: a release twin (code 3) is not listed until a design change gives its GitHub release and asset rule: refused also with the switch on.
expect Toolchains.start_put(rels, Bool.True) == Refuse(Toolchains.not_nightly(rels))

# ---- step 3: the GitHub read (R-PU8, Q647, D-LEAF) ----

# Q647, D-LEAF: a release (code 1) is a release of `roc-lang/roc`.
expect Toolchains.release_url(rel) == "https://api.github.com/repos/roc-lang/roc/releases/tags/0.1.0"

expect Toolchains.release_url("12.345.6789") == "https://api.github.com/repos/roc-lang/roc/releases/tags/12.345.6789"

# R-PU8: a nightly and a nightly twin stay in `roc-lang/nightlies` (guard).
expect Toolchains.release_url(t1s) == "https://api.github.com/repos/roc-lang/nightlies/releases/tags/${t1s}"

# ---- the leaf (R-SG3, R-SG8, D-LEAF, Q660 (3)) ----

# R-SG3: a release id (odd code) has the group `roc-lang/roc:<target>`, version the tag, hash `sha256:<hex>`.
expect Toolchains.leaf_of({ target: "linux_x86_64", tag: rel, sha256: hx("a"), now_ms: 5 }) == { grp: "roc-lang/roc:linux_x86_64", version: rel, hash: "sha256:${hx("a")}", time: 5 }

expect Toolchains.leaf_of({ target: "windows_x86_64", tag: "0.2.13", sha256: hx("b"), now_ms: 6 }).grp == "roc-lang/roc:windows_x86_64"

# R-SG3, Q267-T5: every twin (codes 2 and 3) has the group `roc-lang/nightlies:<target>` (guard: the trigger of sql/0005_compiler_lines.sql refuses another group).
expect Toolchains.leaf_of({ target: "linux_x86_64", tag: rels, sha256: hx("a"), now_ms: 5 }).grp == "roc-lang/nightlies:linux_x86_64"

expect Toolchains.leaf_of({ target: "linux_x86_64", tag: t1, sha256: hx("a"), now_ms: 5 }).grp == "roc-lang/nightlies:linux_x86_64"

# ---- the assets of a release (D-ASSET, R-AP57 steps 4 and 6) ----

asset = |name, c, size| { name, digest: Ok("sha256:${hx(c)}"), size: Ok(size) }

release_of = |assets| { draft: Bool.False, prerelease: Bool.False, published_at: 1796005548000, assets }

# The 10 assets of 0.1.0 (research/roc-0.1.0/RELEASE.md section 2; the digests here are made up, the names and sizes are real).
real_assets = |_| [
	asset("roc-linux_x86_64-0.1.0.tar.gz", "1", 95016159),
	asset("roc-linux_arm64-0.1.0.tar.gz", "2", 91136016),
	asset("roc-macos_apple_silicon-0.1.0.tar.gz", "3", 92613033),
	asset("roc-macos_x86_64-0.1.0.tar.gz", "4", 98143815),
	asset("roc-windows_x86_64-0.1.0.zip", "5", 92938776),
	asset("roc-source-0.1.0.tar.gz", "6", 33158836),
	asset("roc-source-0.1.0.zip", "7", 35934727),
	asset("echo.wasm.zst", "8", 6636528),
	asset("playground.wasm.zst", "9", 4954673),
	asset("repl.wasm.zst", "a", 5515161),
]

# D-ASSET: exactly `roc-<target>-<tag>.tar.gz`, `.zip` for Windows. The 5 compilers of 0.1.0, in the order of `host_targets`; source and wasm are not compilers.
expect {
	got = Toolchains.candidates(rel, release_of(real_assets({})))
	got
		== Ok([
			{ target: "linux_arm64", asset_name: "roc-linux_arm64-0.1.0.tar.gz", sha256: hx("2"), size: 91136016 },
			{ target: "linux_x86_64", asset_name: "roc-linux_x86_64-0.1.0.tar.gz", sha256: hx("1"), size: 95016159 },
			{ target: "macos_apple_silicon", asset_name: "roc-macos_apple_silicon-0.1.0.tar.gz", sha256: hx("3"), size: 92613033 },
			{ target: "macos_x86_64", asset_name: "roc-macos_x86_64-0.1.0.tar.gz", sha256: hx("4"), size: 98143815 },
			{ target: "windows_x86_64", asset_name: "roc-windows_x86_64-0.1.0.zip", sha256: hx("5"), size: 92938776 },
		])
}

# D-ASSET: equality, not a prefix. Names that are near the exact name are not assets: another tag, a `v`, a suffix after the tag, the other archive form, the nightly prefix, case.
decoys = |_| [
	asset("roc-linux_x86_64-0.1.1.tar.gz", "1", 10),
	asset("roc-linux_x86_64-v0.1.0.tar.gz", "1", 10),
	asset("roc-linux_x86_64-0.1.0-safe.tar.gz", "1", 10),
	asset("roc-linux_x86_64-0.1.0.tar.gz.sha256", "1", 10),
	asset("roc-linux_x86_64-0.1.0.zip", "1", 10),
	asset("roc-windows_x86_64-0.1.0.tar.gz", "1", 10),
	asset("roc_nightly-linux_x86_64-0.1.0.tar.gz", "1", 10),
	asset("Roc-linux_x86_64-0.1.0.tar.gz", "1", 10),
	asset("xroc-linux_x86_64-0.1.0.tar.gz", "1", 10),
	asset("roc-linux_x86_64-0.1.0.0.tar.gz", "1", 10),
]

expect Toolchains.candidates(rel, release_of(decoys({}))) == Err(Toolchains.no_candidate(rel))

# D-ASSET: the decoys beside the exact asset do not make a second asset of the target (R-AP57 step 6, "exactly one").
expect {
	got = Toolchains.candidates(rel, release_of(decoys({}).append(asset("roc-linux_x86_64-0.1.0.tar.gz", "c", 77))))
	got == Ok([{ target: "linux_x86_64", asset_name: "roc-linux_x86_64-0.1.0.tar.gz", sha256: hx("c"), size: 77 }])
}

# R-AP57 step 6 (Q109-4, R-AP80) for a release: a missing digest or a size 0 is not an asset for its host; the other hosts stay.
expect {
	bad = [
		{ name: "roc-linux_arm64-0.1.0.tar.gz", digest: Err(Missing), size: Ok(5) },
		asset("roc-linux_x86_64-0.1.0.tar.gz", "d", 0),
		asset("roc-macos_x86_64-0.1.0.tar.gz", "e", 9),
	]
	Toolchains.candidates(rel, release_of(bad)) == Ok([{ target: "macos_x86_64", asset_name: "roc-macos_x86_64-0.1.0.tar.gz", sha256: hx("e"), size: 9 }])
}

# Proposal (D-ASSET names only `windows_x86_64`; R-CV2 gives `.zip` to each `windows_` target): `windows_arm64` of a release is a `.zip`.
expect {
	got = Toolchains.candidates("0.2.0", release_of([asset("roc-windows_arm64-0.2.0.zip", "f", 3), asset("roc-windows_arm64-0.2.0.tar.gz", "f", 3)]))
	got == Ok([{ target: "windows_arm64", asset_name: "roc-windows_arm64-0.2.0.zip", sha256: hx("f"), size: 3 }])
}

# R-AP57 step 4: a release that GitHub marks as a prerelease or a draft is 422 for the whole tag, also with good assets.
expect Toolchains.candidates(rel, { draft: Bool.False, prerelease: Bool.True, published_at: p, assets: real_assets({}) }) == Err(Toolchains.not_final(rel))

# R-CV2: a nightly tag never takes a release asset form (guard).
expect Toolchains.candidates(t1, release_of([asset("roc-linux_x86_64-${t1}.tar.gz", "1", 10)])) == Err(Toolchains.no_candidate(t1))

# ---- D-DONE: the age (Design Q651 (B), slice 267 section 7: 120 minutes, both lines) ----

expect Toolchains.old_enough(p, p + 2 * hour)

expect !Toolchains.old_enough(p, p + 2 * hour - 1)

expect !Toolchains.old_enough(p, p)

# A clock before the publish time is not old enough.
expect !Toolchains.old_enough(p + 1, p)

expect Toolchains.old_enough(p, p + 30 * day)

# The text is a proposal (TW24).
expect Toolchains.too_young(rel) == Problem.new(NotACandidate, "the release 0.1.0 was published less than 120 minutes ago")

expect Toolchains.too_young(t1).http_status() == 422

# ---- D-DONE: rows of missing targets for 7 days (slice 267 section 7) ----

row = |tag, target, i, at| { tag, target, asset_name: "a-${target}", sha256: hx("a"), size: 4096, published_at: at, log_index: i }

# The 5 targets of 0.1.0 (no windows_arm64).
five = |tag, at| ["linux_arm64", "linux_x86_64", "macos_apple_silicon", "macos_x86_64", "windows_x86_64"].map_with_index(|t, i| row(tag, t, i + 1, at))

six = |tag, at| five(tag, at).append(row(tag, "windows_arm64", 6, at))

expect Toolchains.after_rows_at(rel, [], p + day) == ReadGithub

# A target of `host_targets` has no row, 1 day after the publish: read GitHub again for it.
expect Toolchains.after_rows_at(rel, five(rel, p), p + day) == AddMissing(five(rel, p))

expect Toolchains.after_rows_at(rel, five(rel, p), p + 7 * day - 1) == AddMissing(five(rel, p))

# From 7 days on: the rows as they are, no GitHub read (R-AP57 step 2).
expect Toolchains.after_rows_at(rel, five(rel, p), p + 7 * day) == Answer(five(rel, p))

# Each target has a row: no GitHub read, also on day 1.
expect Toolchains.after_rows_at(rel, six(rel, p), p + day) == Answer(six(rel, p))

# Proposal: a clock before the publish time is not in the 7 days.
expect Toolchains.after_rows_at(rel, five(rel, p), p - 1) == Answer(five(rel, p))

# The nightly line has the same rule (both lines, Q651 (B)).
expect Toolchains.after_rows_at(t1, five(t1, p), p + day) == AddMissing(five(t1, p))

# R-IK4, R-IK9: a row of another tag text with the same id is 422, as today.
expect Toolchains.after_rows_at(t1, [row("nightly-2026-October-21-5349569", "linux_x86_64", 1, p)], p + day) == Refuse(Toolchains.id_taken(t1, "nightly-2026-October-21-5349569"))

pick = |target, c| { target, asset_name: "roc-${target}-0.1.0.tar.gz", sha256: hx(c), size: 99 }

# R-PU9, R-PU10: a re-read only adds the targets that have no row. A pick of a target with a row is dropped, also with another digest.
expect {
	picked = [pick("linux_arm64", "a"), pick("linux_x86_64", "f"), pick("windows_arm64", "b")]
	Toolchains.missing_only(five(rel, p), picked) == [pick("windows_arm64", "b")]
}

expect Toolchains.missing_only([], [pick("linux_arm64", "a")]) == [pick("linux_arm64", "a")]

expect Toolchains.missing_only(six(rel, p), [pick("windows_arm64", "b")]) == []

# ---- the yank set on the page (Design Q670: Y2) ----

# Q670: each page has `yanked`, `[]` with none.
expect Toolchains.page_body_yanked({ rows: [], more: Bool.False }, []) == "{\"toolchains\":[],\"more\":false,\"yanked\":[]}"

# Q670 (proposal of the order): the tags in the byte order of the text, each once, whatever the order of the D1 read.
expect Toolchains.page_body_yanked({ rows: [], more: Bool.True }, [t1, rel, t1]) == "{\"toolchains\":[],\"more\":true,\"yanked\":[\"0.1.0\",\"${t1}\"]}"

# Q670: a page with rows keeps the row form of R-AP80, then `more`, then `yanked`.
expect {
	r = row(rel, "linux_x86_64", 2, p)
	Toolchains.page_body_yanked({ rows: [r], more: Bool.False }, [rel]) == "{\"toolchains\":[${Toolchains.put_body([r]).drop_prefix("{\"toolchains\":[").drop_suffix("]}")}],\"more\":false,\"yanked\":[\"0.1.0\"]}"
}

# Q268-5 (a), Design Q670: a row added in the 7 days keeps the `published_at` of the rows of the tag. `writes_of` writes the value that it gets, so the route passes the stored one
# (W2 rl-missing-targets request 2: GitHub shows another time). Guard of `writes_of`.
expect Toolchains.writes_of({ tag: rel, nightly: rel_id, published_at: p, now_ms: p + day, picked: [pick("windows_arm64", "b")] }).map(|w| w.published_at) == [p]
