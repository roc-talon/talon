import lib.Hints
import lib.Problem
import lib.Publish
import lib.ReleaseCron
import lib.Toolchains

ReleaseCronTest :: [].{}

# W0 tests of slice 271 (docs/slices/271-release-cron.md): the routes take release ids (R-IK9 codes 1 and 3; CLI RQ16 (b)), and the pure part of the listing cron
# (Design Q651 (H), slice 267 section 7: two switches). The route parse tests of release tags are at the end of SafeTwinsTest.roc (they replace the guards of slice 278).
# Ids made with python: X.Y.Z final = (1 << 59) + (X << 47) + (Y << 34) + (Z << 9) + 511; a twin + (2 << 59).

n1 = 5569317737833

n1s = 1152927073924584809

rel_id = 576460769483293183

rels_id = 1729382274090140159

# 0.1.1
rel2_id = 576460769483293695

fact = |id| { nightly: id, result: Pass, error_digest: Err(None) }

# ---- publish facts of a release (R-AP71, Q663 (1); RQ16 (b): proposal Q271-5, "as a twin fact") ----

# A release fact (code 1) or a release twin fact (code 3) whose id has no `toolchains` row is skipped and counted, as a twin fact (code 2) with no row.
# A plain nightly fact (code 0) stays with no row (slice 115a, Q663 (1): "plain facts as before").
expect {
	facts = [fact(n1), fact(rel_id), fact(rel2_id), fact(rels_id), fact(n1s)]
	got = Publish.keep_known(facts, [rel_id, n1s])
	(got.facts.map(|f| f.nightly), got.skipped) == ([n1, rel_id, n1s], 2)
}

expect Publish.keep_known([fact(rel_id)], []).skipped == 1

# The statement that reads which ids have a `toolchains` row gets each id that needs a row: codes 1, 2 and 3, each once, in the order of the facts. Never code 0.
expect Publish.twin_ids_json([fact(n1), fact(rel_id), fact(n1s), fact(rel_id), fact(rels_id)]) == "[${rel_id.to_str()},${n1s.to_str()},${rels_id.to_str()}]"

# ---- hints and texts with no id stay as they are (guards) ----

hint = |nightly| Hints.parse("{\"talon_version\":\"0.4.1\",\"rows\":[{\"hash\":\"thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\"}]}".to_utf8())

# R-AP70: a plain text with no id (a prerelease, a `v` tag) is a 400 as before. tln never sends one (RQ16 (b) names `X.Y.Z` only).
expect {
	bad = |r| match r {
		Err(Bad(_)) => Bool.True
		_ => Bool.False
	}
	bad(hint("0.1.0-rc1")) and bad(hint("v0.1.0"))
}

# R-AP70: a release that has no `toolchains` row is kept by the parse with its id: the SQL skips it as `unknown-nightly` (R-CT14).
expect hint("0.1.1").map_ok(|b| b.rows.map(|r| r.nightly)) == Ok([rel2_id])

# ---- the switches (proposal Q271-1) ----

expect ReleaseCron.switch_on(Ok("on"))

expect [Ok("off"), Ok(""), Ok("ON"), Ok("true"), Ok("1"), Ok(" on"), Err(NotFound)].map(ReleaseCron.switch_on) == [Bool.False, Bool.False, Bool.False, Bool.False, Bool.False, Bool.False, Bool.False]

# ---- the list reads (proposal Q271-3) ----

expect ReleaseCron.list_url(Nightlies) == "https://api.github.com/repos/roc-lang/nightlies/releases?per_page=30"

expect ReleaseCron.list_url(Releases) == "https://api.github.com/repos/roc-lang/roc/releases?per_page=30"

listed = |tag, draft, prerelease| { tag, draft, prerelease }

# The release line takes code 1 only (a release twin, code 3, waits for a design change: Q268-2 (a), Q670), not a draft and not a prerelease, oldest first. `0.1.0_RC1` and `0.1.0-RC2` have no id (Q650 D3).
# GitHub gives the list newest first.
expect {
	page = [
		listed("0.2.0", Bool.True, Bool.False),
		listed("0.1.1-safe", Bool.False, Bool.False),
		listed("0.1.1", Bool.False, Bool.False),
		listed("0.1.0", Bool.False, Bool.False),
		listed("0.1.0-RC2", Bool.False, Bool.True),
		listed("0.1.0_RC1", Bool.False, Bool.False),
		listed("nightly-2026-10-21-5349569", Bool.False, Bool.False),
		listed("v0.0.9", Bool.False, Bool.False),
	]
	ReleaseCron.due_tags(Releases, page) == ["0.1.0", "0.1.1"]
}

# The nightly line takes codes 0 and 2 only. A prerelease is skipped (R-AP57 step 4), a release tag is not of this line.
expect {
	page = [
		listed("nightly-2026-10-22-aaaaaaa-safe", Bool.False, Bool.False),
		listed("nightly-2026-10-22-aaaaaaa", Bool.False, Bool.False),
		listed("nightly-2026-10-21-5349569", Bool.False, Bool.True),
		listed("0.1.0", Bool.False, Bool.False),
		listed("nightly-2026-02-30-1234567", Bool.False, Bool.False),
		listed("nightly-2026-10-20-bbbbbbb", Bool.False, Bool.False),
	]
	ReleaseCron.due_tags(Nightlies, page) == ["nightly-2026-10-20-bbbbbbb", "nightly-2026-10-22-aaaaaaa", "nightly-2026-10-22-aaaaaaa-safe"]
}

expect ReleaseCron.due_tags(Releases, []) == []

# ---- an X.Y.Z text with no id (Q271-6 (a), Design Q670) ----

pub_fact = |nightly| "{\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\",\"error_digest\":null}"

counted = |facts| Publish.parse_body_counted("{\"url\":\"https://github.com/acme/roc-json/releases/download/1.2.0/GDEmHbkSpoRbt2HmNveu99RfF3CwmLgnGYn9vHFPsnk1.tar.zst\",\"compat\":[${Str.join_with(facts.map(pub_fact), ",")}]}".to_utf8())

# A text of 3 groups of decimal digits that has no id (over the limits of R-IK9, or a leading zero) is skipped and counted in a publish, never a 400. The other facts stay.
expect {
	got = counted(["nightly-2026-10-21-5349569", "4096.0.0", "0.8192.0", "0.0.33554432", "01.1.0", "0.1.0"])
	got.map_ok(|b| (b.facts.map(|f| f.nightly), b.skipped)) == Ok(([n1, rel_id], 4))
}

# The other texts with no id stay 400: a `v`, two groups, a prerelease.
expect {
	bad = |r| match r {
		Err(Bad(_)) => Bool.True
		_ => Bool.False
	}
	bad(counted(["v0.1.0"])) and bad(counted(["0.1"])) and bad(counted(["0.1.0-rc1"]))
}

# R-AP70, Q271-6 (a): a hint with `4096.0.0` is not a 400: the row is kept (with no id) and the SQL skips it as `unknown-nightly`, as a -safe text with no id.
expect hint("4096.0.0").map_ok(|b| b.rows.len()) == Ok(1)

# ---- BOT_PUT (Q271-2 (a), Design Q670) ----

# The bot loses its PUT right only for the exact text `off`. A missing setting keeps the right (the deploy keeps the bot PUT until the user turns it off).
expect !Toolchains.bot_put_on(Ok("off"))

expect [Ok("on"), Ok(""), Ok("OFF"), Ok("no"), Err(NotFound)].map(Toolchains.bot_put_on) == [Bool.True, Bool.True, Bool.True, Bool.True, Bool.True]
