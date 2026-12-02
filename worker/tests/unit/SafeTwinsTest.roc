import lib.Compat
import lib.ClosureQuery
import lib.Hints
import lib.Problem
import lib.Publish
import lib.Toolchains

SafeTwinsTest :: [].{}

# W0 tests of slice 278 (docs/slices/278-safe-twins-registry.md): the -safe twins of the compilers in the Worker (Design Q651, Q657; Registry R-IK9, R-SG3, R-AP6, R-AP10, R-AP39, R-AP60, R-AP71).
# The twin ids are the plain id + (2 << 59 = 1152921504606846976). They were made with python (datetime and int), not with the Roc code:
#   nightly-2026-10-21-5349569 = 5569317737833, twin 1152927073924584809
#   nightly-2026-10-31-f7bef6b = 5572174540651, twin 1152927076781387627
#   nightly-2026-10-29-aaaaaaa = 5571556846250, twin 1152927076163693226

t1 = "nightly-2026-10-21-5349569"

t1s = "nightly-2026-10-21-5349569-safe"

n1 = 5569317737833

n1s = 1152927073924584809

t2 = "nightly-2026-10-31-f7bef6b"

t2s = "nightly-2026-10-31-f7bef6b-safe"

n2 = 5572174540651

n2s = 1152927076781387627

# The hash of HintsTest (base58 of 32 bytes).
h1 = "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE"

is_bad : Try(a, [Bad(Problem), TooLarge(Problem, { field : Str, limit : U64 })]) -> Bool
is_bad = |r| match r {
	Err(Bad(_)) => Bool.True
	_ => Bool.False
}

# ---- the routes that take a compiler tag use Id.compiler_id (Q657, R-IK9) ----

pub_url = "https://github.com/acme/roc-json/releases/download/1.2.0/GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1.tar.zst"

pub_fact = |nightly, result| "{\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"${result}\",\"error_digest\":null}"

pub_body = |facts| Publish.parse_body("{\"url\":\"${pub_url}\",\"compat\":[${Str.join_with(facts, ",")}]}".to_utf8())

# R-AP71, Q657: a publish fact of a twin has the twin id. A plain and a twin fact of one build are two facts with two ids (U4: a plain fact never counts for a twin).
expect {
	got = pub_body([pub_fact(t1, "pass"), pub_fact(t1s, "fail"), pub_fact(t2s, "crash")])
	got.map_ok(|p| p.facts.map(|f| f.nightly)) == Ok([n1, n1s, n2s])
}

counted = |facts| Publish.parse_body_counted("{\"url\":\"${pub_url}\",\"compat\":[${Str.join_with(facts, ",")}]}".to_utf8())

# R-AP71, Q663 (1): the counted form keeps the facts that have an id (twins too) and counts none as skipped.
expect {
	got = counted([pub_fact(t1, "pass"), pub_fact(t1s, "fail"), pub_fact(t2s, "crash")])
	got.map_ok(|p| (p.facts.map(|f| f.nightly), p.skipped)) == Ok(([n1, n1s, n2s], 0))
}

# R-AP71, Q663 (1): a fact with a -safe tag that has no id is skipped and counted, never a 400: a release rc (no twin), a bad date, a bad sha, `-safe-safe`, `-safe` alone.
# The facts that stay keep the order of the body.
expect {
	got = counted([
		pub_fact(t1, "pass"),
		pub_fact("0.1.0-rc1-safe", "pass"),
		pub_fact("nightly-2026-02-30-f7bef6b-safe", "pass"),
		pub_fact(t2s, "fail"),
		pub_fact("nightly-2026-10-21-ABCDEF0-safe", "pass"),
		pub_fact("nightly-2026-10-21-5349569-safe-safe", "pass"),
		pub_fact("-safe", "pass"),
	])
	got.map_ok(|p| (p.facts.map(|f| f.nightly), p.skipped)) == Ok(([n1, n2s], 5))
}

# R-AP71: only a -safe tag is skipped. A plain tag with no id is a 400 as before, also after a skipped fact; the other checks (target, result) are as before.
expect {
	got = [
		counted([pub_fact("nightly-2026", "pass")]),
		counted([pub_fact("0.1.0-rc1-safe", "pass"), pub_fact("nightly-2026", "pass")]),
		counted([pub_fact(t1s, "bogus")]),
		counted([pub_fact("0.1.0-rc1-safe", "bogus")]),
	]
	got.map(is_bad) == [Bool.True, Bool.True, Bool.True, Bool.True]
}

# R-AP60, Q657: a twin tag of `compilers` is an end of the window, with the twin id (the window then holds the facts of the twin line only, R-AP83).
expect {
	req = "{\"groups\":[],\"hashes\":[],\"compilers\":{\"from\":\"${t1s}\",\"to\":\"${t2s}\"}}"
	got = ClosureQuery.parse(req.to_utf8())
	got.map_ok(|q| (q.from, q.to)) == Ok((Ok(n1s), Ok(n2s)))
}

# R-AP60: a plain end and a twin end are two ends of two lines, each with its own id (the SQL then answers by R-AP83).
expect {
	req = "{\"groups\":[],\"hashes\":[],\"compilers\":{\"from\":\"${t1}\",\"to\":\"${t2s}\"}}"
	got = ClosureQuery.parse(req.to_utf8())
	got.map_ok(|q| (q.from, q.to)) == Ok((Ok(n1), Ok(n2s)))
}

# R-AP60: a twin of a bad tag stays a missing end, not an error.
expect {
	req = "{\"groups\":[],\"hashes\":[],\"compilers\":{\"from\":\"nightly-2026-02-30-f7bef6b-safe\",\"to\":\"${t2s}\"}}"
	got = ClosureQuery.parse(req.to_utf8())
	got.map_ok(|q| (q.from, q.to)) == Ok((Err(None), Ok(n2s)))
}

hint_row = |nightly, result| "{\"hash\":\"${h1}\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"${result}\"}"

hint_body = |rows| Hints.parse("{\"talon_version\":\"0.4.1\",\"rows\":[${Str.join_with(rows, ",")}]}".to_utf8())

# R-AP70, R-CT14, Q657: a hint row of a twin has the twin id. The SQL then decides by the `toolchains` row of that id (`unknown-nightly` for a twin with no row: W2 case hints/sf-twin-hints).
expect {
	got = hint_body([hint_row(t1, "pass"), hint_row(t1s, "fail"), hint_row(t2s, "crash")])
	got.map_ok(|p| p.rows.map(|r| r.nightly)) == Ok([n1, n1s, n2s])
}

# R-AP70, R-CT14, Q663 (4): a hint row with a -safe tag that has no id is not a 400: `parse` keeps the row (its place in the body is the `row` of `skipped`) and the SQL skips it as `unknown-nightly`.
# A plain tag with no id is still a 400.
expect {
	got = hint_body([hint_row(t1s, "pass"), hint_row("0.1.0-rc1-safe", "pass"), hint_row("nightly-2026-02-30-f7bef6b-safe", "fail"), hint_row(t2s, "crash")])
	got.map_ok(|p| p.rows.len()) == Ok(4) and got.map_ok(|p| p.rows.first().map_ok(|r| r.nightly)) == Ok(Ok(n1s))
}

expect is_bad(hint_body([hint_row(t1s, "pass"), hint_row("nightly-2026", "pass")]))

# ---- bot rows of a twin (Q663 (2): allowed, written as any bot row; the bot only builds no twin) ----

bot_row = |nightly| "{\"hash\":\"${h1}\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\",\"error_digest\":null}"

bot_body = |rows, sweep| Compat.parse_post("{\"rows\":[${Str.join_with(rows, ",")}],\"sweep\":${sweep}}".to_utf8())

# R-AP66 check 6, Q663 (2): a row of a twin has the twin id, like any bot row, after a plain row too.
expect {
	got = bot_body([bot_row(t1), bot_row(t1s), bot_row(t2s)], "null")
	got.map_ok(|p| p.rows.map(|r| r.nightly)) == Ok([n1, n1s, n2s])
}

# R-AP66 check 6: a twin of a bad tag is a 400 (it has no id), as a plain bad tag. The first bad row is the answer.
expect {
	got = bot_body([bot_row("nightly-2026-02-30-f7bef6b-safe"), bot_row(t1s)], "null")
	got == Err(Bad(Problem.new(BadRequest, "the nightly nightly-2026-02-30-f7bef6b-safe of a row is not a nightly tag")))
}

# R-AP66 check 6, R-MX4, Q663 (4): a sweep of a twin is a 400 (a twin has no sweep), also a twin of a bad tag has no id (the old text). The text is a proposal (TW24).
expect {
	sweep = |tag| "{\"nightly\":\"${tag}\",\"target\":\"any\",\"upto_log_index\":5}"
	bot_body([], sweep(t1s)) == Err(Bad(Problem.new(BadRequest, "the nightly ${t1s} of the sweep is a -safe twin: a twin has no sweep")))
		and bot_body([bot_row(t1s)], sweep(t2s)) == Err(Bad(Problem.new(BadRequest, "the nightly ${t2s} of the sweep is a -safe twin: a twin has no sweep")))
		and is_bad(bot_body([], sweep("nightly-2026-02-30-f7bef6b-safe")))
}

# R-MX4: a plain sweep is accepted with its id (guard: the nightly ids do not change).
expect {
	sweep = "{\"nightly\":\"${t1}\",\"target\":\"any\",\"upto_log_index\":5}"
	bot_body([bot_row(t1)], sweep).map_ok(|p| (p.rows.map(|r| r.nightly), p.sweep.map_ok(|s| s.nightly))) == Ok(([n1], Ok(n1)))
}

# ---- PUT /v1/toolchains/{tag} (R-AP6, R-AP57 steps 1, 4 and 6; R-CV2) ----

# R-AP57 step 1, Q657: a twin tag has an id (the plain id + (2 << 59)), so the next action is the D1 read of its rows. A text with no compiler id is 422 as before.
expect Toolchains.start_compiler(t1s) == ReadRows(n1s)

expect Toolchains.start_compiler(t1) == ReadRows(n1)

expect {
	got = [Toolchains.start_compiler("nightly-2026-02-30-f7bef6b-safe"), Toolchains.start_compiler("nightly-2026-10-21-5349569-safe-safe"), Toolchains.start_compiler("v1.2.3")]
	got
		== [
			Refuse(Toolchains.not_nightly("nightly-2026-02-30-f7bef6b-safe")),
			Refuse(Toolchains.not_nightly("nightly-2026-10-21-5349569-safe-safe")),
			Refuse(Toolchains.not_nightly("v1.2.3")),
		]
}

hx = |c| c.repeat(64)

asset = |name, c, size| { name, digest: Ok("sha256:${hx(c)}"), size: Ok(size) }

release_of = |assets| { draft: Bool.False, prerelease: Bool.False, published_at: 1792594874000, assets }

plain_assets = [
	asset("roc_nightly-linux_arm64-2026-10-21-5349569.tar.gz", "a", 11),
	asset("roc_nightly-linux_x86_64-2026-10-21-5349569.tar.gz", "b", 12),
	asset("roc_nightly-windows_x86_64-2026-10-21-5349569.zip", "c", 13),
]

safe_assets = [
	asset("roc_nightly-linux_arm64-2026-10-21-5349569-safe.tar.gz", "d", 21),
	asset("roc_nightly-linux_x86_64-2026-10-21-5349569-safe.tar.gz", "e", 22),
	asset("roc_nightly-windows_x86_64-2026-10-21-5349569-safe.zip", "f", 23),
]

names_of = |r| r.map_ok(|picked| picked.map(|p| p.asset_name))

# R-CV2, Q657: a twin tag takes the assets that end with `-safe.tar.gz` (`-safe.zip` for Windows), exactly one for each target.
expect {
	got = Toolchains.candidates(t1s, release_of(safe_assets))
	names_of(got) == Ok(safe_assets.map(|a| a.name))
}

# R-CV2: the plain assets are not assets of a twin. A release of a twin tag that has only plain assets is 422 `no_candidate`.
expect Toolchains.candidates(t1s, release_of(plain_assets)) == Err(Toolchains.no_candidate(t1s))

# R-CV2, Q657: a plain tag never takes an asset that ends with `-safe`. A plain tag that has only such assets is 422 `no_candidate`.
expect Toolchains.candidates(t1, release_of(safe_assets)) == Err(Toolchains.no_candidate(t1))

# R-CV2: the plain tag with plain and -safe assets in one release takes the plain ones only (the -safe asset is not a second asset of the target: R-AP57 step 6, "exactly one").
expect {
	got = Toolchains.candidates(t1, release_of(plain_assets.concat(safe_assets)))
	names_of(got) == Ok(plain_assets.map(|a| a.name))
}

# R-CV2, Q657: the twin tag with both takes the -safe ones only.
expect {
	got = Toolchains.candidates(t1s, release_of(plain_assets.concat(safe_assets)))
	names_of(got) == Ok(safe_assets.map(|a| a.name))
}

# R-AP57 step 6, Q657: two -safe assets for one target of a twin tag: no row for that target, the others stay.
expect {
	extra = asset("roc_nightly-linux_arm64-2026-10-21-0000000-safe.tar.gz", "9", 31)
	got = Toolchains.candidates(t1s, release_of(safe_assets.append(extra)))
	names_of(got) == Ok(["roc_nightly-linux_x86_64-2026-10-21-5349569-safe.tar.gz", "roc_nightly-windows_x86_64-2026-10-21-5349569-safe.zip"])
}

# R-SG3, R-SG8, Q657: the leaf of a twin row has the group of the repo (`roc-lang/nightlies:<target>`) and the -safe tag as its version. (Guard: `leaf_of` has no id, so it holds now.)
expect Toolchains.leaf_of({ target: "linux_x86_64", tag: t1s, sha256: hx("e"), now_ms: 5 }) == { grp: "roc-lang/nightlies:linux_x86_64", version: t1s, hash: "sha256:${hx("e")}", time: 5 }

# R-PU8, Q657: a twin is a release of `roc-lang/nightlies` with its own tag. (Guard.)
expect Toolchains.release_url(t1s) == "https://api.github.com/repos/roc-lang/nightlies/releases/tags/${t1s}"

# ---- release tags (Q663 (3): slices 268 and 271; CLI RQ16 (b): tln shares, hints and publishes the facts of a release by its tag `X.Y.Z`) ----
# Slice 278 had guards here (every route answered for `0.1.0` and `0.1.0-safe` as for a text that is not a nightly tag). Slices 268 and 271 change each of them:
# a release tag has the id of R-IK9 code 1 and a release twin code 3 (`Id.compiler_id` in every route; `ClosureQuery.nightly_compiler_id` goes).

rel = "0.1.0"

rels = "0.1.0-safe"

# Made with python: (1 << 59) + (1 << 34) + 511, and + (2 << 59).
rel_id = 576460769483293183

rels_id = 1729382274090140159

# Slice 271, R-AP66 check 6 (was: 400 "not a nightly tag"): a bot row with a release tag or a release twin has its id, as any bot row.
expect {
	got = [bot_body([bot_row(rel)], "null"), bot_body([bot_row(t1), bot_row(rels)], "null")]
	got.map(|r| r.map_ok(|b| b.rows.map(|x| x.nightly))) == [Ok([rel_id]), Ok([n1, rels_id])]
}

# Slice 271, R-AP66 check 6, R-MX4, Q663 (4) (was: both 400): the sweep of a release is accepted with its id (the bot sweeps a release as a nightly, slice 270 B3);
# a release twin has no sweep (400, the text of slice 278).
expect {
	sweep = |tag| "{\"nightly\":\"${tag}\",\"target\":\"any\",\"upto_log_index\":5}"
	bot_body([], sweep(rel)).map_ok(|b| b.sweep.map_ok(|s| s.nightly)) == Ok(Ok(rel_id))
		and bot_body([], sweep(rels)) == Err(Bad(Problem.new(BadRequest, "the nightly ${rels} of the sweep is a -safe twin: a twin has no sweep")))
}

# Slice 271, R-AP71, RQ16 (b) (was: `0.1.0` 400, `0.1.0-safe` skipped): both are facts with their ids. Whether the release has a `toolchains` row is decided after the parse
# (`Publish.keep_known`, ReleaseCronTest).
expect {
	one = counted([pub_fact(rel, "pass")])
	two = counted([pub_fact(t1, "pass"), pub_fact(rels, "pass"), pub_fact(t1s, "fail")])
	one.map_ok(|b| (b.facts.map(|f| f.nightly), b.skipped)) == Ok(([rel_id], 0))
		and two.map_ok(|b| (b.facts.map(|f| f.nightly), b.skipped)) == Ok(([n1, rels_id, n1s], 0))
}

# Slice 271, R-AP70, RQ16 (b) (was: `0.1.0` 400): a hint with a release tag or a release twin has its id. The SQL skips it as `unknown-nightly` when it has no `toolchains` row (R-CT14).
expect {
	two = hint_body([hint_row(t1, "pass"), hint_row(rels, "fail"), hint_row(rel, "pass")])
	two.map_ok(|b| b.rows.map(|r| r.nightly)) == Ok([n1, rels_id, rel_id])
}

# Slice 271, R-AP60, R-AP83 (was: missing ends): a release tag and a release twin are ends of the window, with their ids.
expect {
	req = "{\"groups\":[],\"hashes\":[],\"compilers\":{\"from\":\"${rel}\",\"to\":\"${rels}\"}}"
	ClosureQuery.parse(req.to_utf8()).map_ok(|q| (q.from, q.to)) == Ok((Ok(rel_id), Ok(rels_id)))
}

# Slice 268, R-AP57 step 1 (was: 422): `PUT /v1/toolchains/0.1.0` and `/0.1.0-safe` read the rows of the id. The release switch is `Toolchains.start_put` (ReleaseRowsTest).
expect Toolchains.start_compiler(rel) == ReadRows(rel_id)

expect Toolchains.start_compiler(rels) == ReadRows(rels_id)
