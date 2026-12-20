import lib.ArchiveRead
import lib.ClosureQuery
import lib.Compat
import lib.Hints
import lib.Ingest
import lib.Problem
import lib.Reads
import base58.Base58

import "fixtures/star-0.9.0-main.roc" as star_main : List(U8)

ZeroHashTest :: [].{}

# W0 tests of slice 273a (Design Q658 part 1, R-PK3): one text for a hash, the text of `roc bundle` = the base58 of the NUMBER, with no leading `1` and any length.
# A padded text (leading `1` for each zero byte of the hash, as `Base58.encode` writes it) is refused with a clear text. There is no length rule.
# The vectors and ids are made by research/slice-273a/gen_vectors.py with python: no expected value comes from the Roc code.
# z0: no zero byte, 44 characters. z0_43: first byte 3, 43 characters (so a 43-character text does not mean a zero byte). z1, z2: 1 and 2 zero bytes (42 and 41 characters).
# sat: the rocsat 0.0.2 hash of the live fault (BLAKE3 00bf460b...).

z0 : List(U8)
z0 = [151, 135, 194, 253, 189, 43, 240, 8, 151, 127, 134, 24, 242, 0, 94, 85, 39, 38, 107, 24, 158, 93, 163, 178, 61, 75, 244, 166, 58, 148, 245, 36]

z0_43 : List(U8)
z0_43 = [3, 180, 198, 232, 233, 163, 34, 147, 121, 26, 240, 234, 90, 59, 199, 35, 41, 44, 144, 124, 234, 43, 254, 7, 188, 161, 176, 165, 84, 149, 171, 76]

z1 : List(U8)
z1 = [0, 26, 117, 109, 85, 192, 208, 12, 50, 71, 142, 93, 166, 216, 88, 171, 60, 230, 176, 212, 136, 26, 46, 247, 223, 215, 49, 26, 97, 192, 188, 227]

z2 : List(U8)
z2 = [0, 0, 13, 36, 153, 120, 235, 203, 133, 137, 14, 179, 19, 200, 121, 135, 85, 116, 192, 179, 247, 221, 187, 20, 115, 229, 46, 127, 43, 110, 166, 45]

sat : List(U8)
sat = [0, 191, 70, 11, 34, 231, 203, 164, 213, 7, 99, 232, 91, 129, 248, 162, 135, 35, 157, 115, 90, 60, 212, 31, 22, 49, 102, 65, 160, 133, 16, 68]

# The text of roc for each vector, and its id (R-IK2).
t_z0 = "BCWdacxs1atELACZpt36zFoMX3FkzMAGcWJiLiSLp4NF"

t_z0_43 = "FU6z6qx7Sb1LS1U3WboP5QnLUTuwnKJoj9daxY5MYc3"

t_z1 = "QQDJPYyP6nNocYksRfv9W3qnQM8faJL8XgM6uJX178"

t_z2 = "3dk5fugzo5aQRvV6sDeU3p6TGz5pLpyRUNN1BEo2L"

t_sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"

# `each` runs a check on the 5 vectors (bytes, text of roc, id), `each_zero` on the 3 with zero bytes. Plain calls, not a list of records or tuples: on nightly 2026-11-27 a list of records
# gave a wrong member and a tuple lambda pattern `|(_, text, _)|` too (seen in a run). The first 2 have no zero byte (a minimal form that an earlier Worker wrote), the last 3 have 1, 2 and 1 zero bytes.
each : (List(U8), Str, I64 -> Bool) -> Bool
each = |check|
	check(z0, t_z0, 6314285764018914613)
		and check(z0_43, t_z0_43, -254893590774603347)
		and check(z1, t_z1, -4657037837958152345)
		and check(z2, t_z2, 7786489632018481340)
		and check(sat, t_sat, 4844463886408190063)

each_zero : (List(U8), Str, I64 -> Bool) -> Bool
each_zero = |check|
	check(z1, t_z1, -4657037837958152345)
		and check(z2, t_z2, 7786489632018481340)
		and check(sat, t_sat, 4844463886408190063)

# Padded texts: `1` for each leading zero byte in front of the text of roc, and also one `1` in front of a text with no zero byte (z0_43).
padded : List(Str)
padded = ["1${t_z1}", "11${t_z1}", "11${t_z2}", "1${t_z2}", "1${t_sat}", "1${t_z0_43}"]

# Texts of hashes that live Workers hold: no zero byte (the minimal form is the only form).
each_live : (Str, I64 -> Bool) -> Bool
each_live = |check|
	check("H3eSzfPVYWLuu72sYBELu47Au5orUA34FBPBfeW88qaX", 7705458248915431416)
		and check("G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA", -5486995745864375699)
		and check("BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i", 4469800713240684981)

# The roc-star 0.9.0 header with the dep `sat` of the live fault (research/index-missing/fixtures/star-0.9.0-main.roc, the real file of the release).
sat_url = "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/${t_sat}.tar.zst"

url_of = |hash| "https://github.com/acme/lib/releases/download/1.2.3/${hash}.tar.zst"

# ---- ingest: Ingest.parse_url, Ingest.is_package_asset, Ingest.name_text (worker/lib/Ingest.roc 119, 135, 240, 377) ----

# R-PK3, R-DI5, R-PU34 row 4, Design Q658: a URL with the text of roc is a candidate for each of the 0, 1 and 2 zero bytes, and the target holds that text.
# Red now: `Base58.decode` gives 31 and 30 bytes for z1, z2 and sat, so `hash_bytes` is `BadHash` and the URL is `not-a-candidate`.
expect {
	each(|_, text, _| Ingest.parse_url(url_of(text)).map_ok(|t| t.hash) == Ok(text))
}

# R-PK3, R-PU6, Design Q658: an asset with the text of roc is a package asset (it is counted for R-PU6). Red now: z1, z2, sat are not.
expect each(|_, text, _| Ingest.is_package_asset("${text}.tar.zst"))

# R-PK3, R-PU6, Design Q658: an asset with a padded text is no package asset. Red now: `Base58.decode` gives 32 bytes for it.
expect padded.all(|text| !Ingest.is_package_asset("${text}.tar.zst"))

# R-PK3, R-PU34 row 4, Design Q658 part 1, TW24 (the text is a proposal for the review): a URL with a padded text is 422 `not-a-candidate`, and its text names the padded hash and the text of roc.
# Red now: the URL is a candidate.
expect {
	want = |text, roc| Err(Problem.new(NotACandidate, "the hash ${text} in the url has leading 1 characters that roc does not write; the text of this hash is ${roc}: ${url_of(text)}"))
	(Ingest.parse_url(url_of("1${t_z1}")) == want("1${t_z1}", t_z1))
		and (Ingest.parse_url(url_of("11${t_z2}")) == want("11${t_z2}", t_z2))
		and (Ingest.parse_url(url_of("1${t_sat}")) == want("1${t_sat}", t_sat))
		and (Ingest.parse_url(url_of("1${t_z0_43}")) == want("1${t_z0_43}", t_z0_43))
}

# R-PK3, Design Q658 (no length rule, guard: green before and after): a text that is not the text of roc of any hash stays `not-a-candidate` with the plain text: a character that is not base58 (`0`) in the middle
# (slice 273b: a `0` at the start is a file prefix, Design Q658 part 2, and the hash after it is then valid),
# and a number that does not fit in 256 bits (`z` in front of a 44-character text).
expect {
	overflow = "z${t_z0}"
	bad = ["QQDJPYyP6nNocYk0Rfv9W3qnQM8faJL8XgM6uJX178", overflow, "${t_z0}0"]
	bad.all(|text| Ingest.parse_url(url_of(text)) == Err(Ingest.not_release_url(url_of(text))))
}

# R-IK1, R-IK3, Design Q658: the same text everywhere. The text of the leaf (`Target.hash`, which is the URL text) is the text that the wire and the name text give for the 32 bytes.
# Red now: the leaf text is refused, and the name text of z1, z2, sat is the padded text.
expect {
	each(|bytes, text, _| (Ingest.name_text(1, bytes) == text) and (Ingest.parse_url(url_of(text)).map_ok(|t| t.hash) == Ok(text)))
}

# ---- reads: Reads.artifact_id, Reads.base58_of_bytes, Reads.release_of_row, Reads.artifact_of_rows (worker/lib/Reads.roc 34, 376) ----

# R-AP2, R-AP56, R-IK2, Design Q658: the id of a hash from the text of roc (also with 1 and 2 zero bytes). Red now: the text of z1, z2 and sat decodes to 31, 30 and 31 bytes: `BadHash`.
expect each(|_, text, id| Reads.artifact_id(text) == Ok(id))

# R-AP56, R-PK3, Design Q658: a padded text names no artifact (404 like any text that is no hash): `BadHash`. Red now: it decodes to 32 bytes and gives the id.
expect padded.all(|text| Reads.artifact_id(text) == Err(BadHash))

# R-IK1, R-PK3, Design Q658: the 32 bytes become the text of roc. Red now: z1, z2, sat give the padded text.
expect each(|bytes, text, _| Reads.base58_of_bytes(bytes) == Ok(text))

# R-IK1: a length other than 32 is still `BadRow` (no length rule applies to a TEXT, but a row that holds 31 bytes is a fault).
expect Reads.base58_of_bytes(z1.drop_first(1)).is_err() and Reads.base58_of_bytes(z0.append(1)).is_err()

# R-AP49, R-IK1, Design Q658: the wire text of a release and of an artifact with a zero-byte hash is the text of roc, in the `hash` of the release, of the artifact, and of the platform hash.
# Red now: each is the padded text.
expect {
	row = |bytes| {
		log_index: 7,
		hash: bytes,
		form: "github.com/acme/lib/releases/download/{v}/",
		version: "-9222246128357933057",
		version_text: "",
		url: "x",
		tag: Ok("1.0.0"),
		roc_version: Err(Missing),
		repo: Ok("acme/lib"),
		published_at: 1700000000000,
		yanked: Bool.False,
		withdrawn: Err(Missing),
		vias: Ok("3"),
		kind: Err(Missing),
	}
	art = |bytes, plat| { artifact: { hash: bytes, kind: 2, exposed_json: "[]", platform_hash: plat, roc_pin: Err(Missing), size: 1 }, deps: [], target_names: [] }
	rel_ok = each_zero(|bytes, text, _| Reads.release_of_row(row(bytes)).map_ok(|r| r.hash) == Ok(text))
	art_ok = each_zero(|bytes, text, _| Reads.artifact_of_rows(art(bytes, Ok(z2))).map_ok(|a| (a.hash, a.platform_hash)) == Ok((text, Ok(t_z2))))
	rel_ok and art_ok
}

# R-AP2, Design Q658 part 1 ("a hash text already stored by an earlier Worker reads back unchanged"): a text with no zero byte (the only form that earlier Workers could store, as the 3 live
# hashes and z0, z0_43) gives the same id as before and the same text from its bytes. This test is green before and after the change: it guards the change. It also holds for
# a 43-character text with no zero byte (z0_43), so a length rule would break it.
expect {
	ids_ok = each_live(|text, id| Reads.artifact_id(text) == Ok(id))
	back_ok = (Reads.base58_of_bytes(z0) == Ok(t_z0)) and (Reads.base58_of_bytes(z0_43) == Ok(t_z0_43)) and Reads.artifact_id(t_z0).is_ok() and Reads.artifact_id(t_z0_43).is_ok()
	round = each_live(|text, _| Base58.decode_hash(text).map_ok(|bytes| Reads.base58_of_bytes(bytes)) == Ok(Ok(text)))
	ids_ok and back_ok and round
}

# ---- bot and hint rows: Compat.parse_post, Hints.parse (worker/lib/Compat.roc 88, Hints.roc 81; R-AP66 check 6, R-AP70) ----

nightly = "nightly-2026-10-21-5349569"

row_text = |hash| "{\"hash\":\"${hash}\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\"}"

# A bot row has the member `error_digest` (R-AP51), a hint row has not (R-CT2).
bot_row_text = |hash| "{\"hash\":\"${hash}\",\"nightly\":\"${nightly}\",\"target\":\"any\",\"result\":\"pass\",\"error_digest\":null}"

# R-AP66, R-PK3, Design Q658: a row with the text of roc of a hash with zero bytes is accepted (bot path and hint path) and keeps the text. Red now: the text decodes to 31 or 30 bytes: 400.
expect {
	text_of = |t| "{\"rows\":[${bot_row_text(t)}]}"
	hints_of = |t| "{\"talon_version\":\"1.0.0\",\"rows\":[${row_text(t)}]}"
	bot_ok = each_zero(|_, text, id| Compat.parse_post(text_of(text).to_utf8()).map_ok(|p| p.rows.map(|r| (r.hash, r.artifact))) == Ok([(text, id)]))
	hint_ok = each_zero(|_, text, id| Hints.parse(hints_of(text).to_utf8()).map_ok(|p| p.rows.map(|r| (r.hash, r.artifact))) == Ok([(text, id)]))
	bot_ok and hint_ok
}

# R-AP66, R-AP70, R-PK3, Design Q658 part 1, TW24 (the text is a proposal for the review): a row with a padded text is 400 `bad-request`, and its detail names the padded hash and the text of roc.
# Red now: the padded text is accepted.
expect {
	want = |text, roc| Err(Bad(Problem.new(BadRequest, "the hash ${text} of a row has leading 1 characters that roc does not write; the text of this hash is ${roc}")))
	bot = |t| Compat.parse_post("{\"rows\":[${bot_row_text(t)}]}".to_utf8()).map_ok(|_| {})
	hint = |t| Hints.parse("{\"talon_version\":\"1.0.0\",\"rows\":[${row_text(t)}]}".to_utf8()).map_ok(|_| {})
	both = |text, roc| (bot(text) == want(text, roc)) and (hint(text) == want(text, roc))
	both("1${t_z1}", t_z1) and both("11${t_z2}", t_z2) and both("1${t_sat}", t_sat) and both("1${t_z0_43}", t_z0_43)
}

# ---- closure query: ClosureQuery.unknown_of (worker/lib/ClosureQuery.roc 104; R-AP59) ----

# R-AP59, R-PK3, Design Q658: a padded text is a text that is no hash: it is in `unknown`, as sent. The text of roc of a zero-byte hash is a hash: not in `unknown` when the batch finds it (`idx` position 0 is missing, 1 is found).
# Red now: the padded text is a hash (not in `unknown`), and the text of roc of z1 is a text that is no hash (in `unknown`).
expect {
	q = { groups_json: "[]", hashes_json: "[1,2]", from: Err(None), to: Err(None), hash_texts: [t_z1, "1${t_z1}", t_z2], filters: [] }
	ClosureQuery.unknown_of(q, [1]) == ["1${t_z1}", t_z2]
}

# ---- the archive read: ArchiveRead.header_fields (dep_of 417), ArchiveRead.finish (232) ----

# R-PU38 row 14, R-AP49, R-PK3, Design Q658: the real header of roc-star 0.9.0 (the live refusal): its dep `sat` has the text of roc of a hash with a zero byte. The read accepts the header and the dep keeps the text.
# Red now: `BadDep({ alias: "sat", ... })`, because `Base58.decode` gives 31 bytes.
expect {
	match ArchiveRead.header_fields(star_main) {
		Ok(f) => f.deps.map(|d| (d.alias, d.hash, d.version)) == [("sat", t_sat, Ok("0.0.2"))]
		Err(_) => Bool.False
	}
}

# R-PU38 row 14, R-PK3, Design Q658: both branches of `dep_of` (a URL with a version, and a URL with no version) take the text of roc for 0, 1 and 2 zero bytes.
# Red now: z1, z2 and sat are `BadDep`.
expect {
	versioned = |t| ArchiveRead.header_fields("package [A] { d: \"${url_of(t)}\" }\n".to_utf8()).map_ok(|f| f.deps.map(|d| d.hash))
	unversioned = |t| ArchiveRead.header_fields("package [A] { d: \"https://example.org/pkg/${t}.tar.zst\" }\n".to_utf8()).map_ok(|f| f.deps.map(|d| d.hash))
	each(|_, text, _| (versioned(text) == Ok([text])) and (unversioned(text) == Ok([text])))
}

# R-PU38 row 14, R-PK3, Design Q658: a dep with a padded text is `BadDep` in both branches (one text for a hash). Red now: it is accepted.
# The detail text for this case is question Q-273a-1 (docs/slices/272-274-index-fixes.md): the tag `BadDep` is the proposal.
expect {
	versioned = |t| ArchiveRead.header_fields("package [A] { d: \"${url_of(t)}\" }\n".to_utf8())
	unversioned = |t| ArchiveRead.header_fields("package [A] { d: \"https://example.org/pkg/${t}.tar.zst\" }\n".to_utf8())
	padded.all(|t| (versioned(t) == Err(BadDep({ alias: "d", url: url_of(t) }))) and (unversioned(t) == Err(BadDep({ alias: "d", url: "https://example.org/pkg/${t}.tar.zst" }))))
}

# ---- the floor: a hash text has at least 32 characters (Design Q658 part 3, CLI R-DI4; slice 273a Q-273a-1) ----
# `decode_hash` does not check the length, so the Worker checks it before the decode. The 2 edges: t32 (32 characters, a valid hash: the number 58^31 + ... of `2` times 32) and
# t31 (31 characters, a text that decodes, but is not a hash). `docs` is a short text of a word. Ids from python (research/slice-273a/gen_vectors.py).

t32 = "22222222222222222222222222222222"

t31 = "2222222222222222222222222222222"

id32 = -115693805620359783

short_texts : List(Str)
short_texts = [t31, "docs", "x", "abc"]

# R-PK3, R-DI5, R-PU34 row 4, R-PU6: a URL with the 32-character text is a candidate; a URL with a shorter text is `not-a-candidate` (the plain text); `docs.tar.zst` is no package asset.
# Red now (the short texts): `Base58.decode` accepts them. Guard for t32: green now.
expect {
	ok = Ingest.parse_url(url_of(t32)).map_ok(|t| t.hash) == Ok(t32)
	refused = short_texts.all(|text| Ingest.parse_url(url_of(text)) == Err(Ingest.not_release_url(url_of(text))))
	asset = Ingest.is_package_asset("${t32}.tar.zst") and short_texts.all(|text| !Ingest.is_package_asset("${text}.tar.zst"))
	ok and refused and asset
}

# R-AP2, R-AP56: `artifact_id` gives the id of the 32-character text, and `BadHash` (404, plain) for each shorter text. Red now: the short texts give an id.
expect Reads.artifact_id(t32) == Ok(id32) and short_texts.all(|text| Reads.artifact_id(text) == Err(BadHash))

# R-AP66, R-AP70: a bot row and a hint row take the 32-character text and refuse each shorter text with 400. Red now: the short texts are accepted.
expect {
	bot = |t| Compat.parse_post("{\"rows\":[${bot_row_text(t)}]}".to_utf8())
	hint = |t| Hints.parse("{\"talon_version\":\"1.0.0\",\"rows\":[${row_text(t)}]}".to_utf8())
	is_400 = |r| match r {
		Err(Bad(p)) => p.http_status() == 400
		_ => Bool.False
	}
	ok = bot(t32).map_ok(|p| p.rows.map(|r| r.artifact)) == Ok([id32]) and hint(t32).map_ok(|p| p.rows.map(|r| r.artifact)) == Ok([id32])
	refused = short_texts.all(|text| is_400(bot(text)) and is_400(hint(text)))
	ok and refused
}

# R-AP59: a text shorter than 32 characters is in `unknown`, as sent (a hash that the batch finds is not). Red now: a short text that decodes is a hash.
expect {
	q = { groups_json: "[]", hashes_json: "[1]", from: Err(None), to: Err(None), hash_texts: [t32, t31, "docs"], filters: [] }
	ClosureQuery.unknown_of(q, []) == [t31, "docs"]
}

# R-PU38 row 14: both branches of `dep_of` take the 32-character text and refuse each shorter text with `BadDep`. Red now: the short texts are accepted.
expect {
	versioned = |t| ArchiveRead.header_fields("package [A] { d: \"${url_of(t)}\" }\n".to_utf8())
	unversioned = |t| ArchiveRead.header_fields("package [A] { d: \"https://example.org/pkg/${t}.tar.zst\" }\n".to_utf8())
	ok = (versioned(t32).map_ok(|f| f.deps.map(|d| d.hash)) == Ok([t32])) and (unversioned(t32).map_ok(|f| f.deps.map(|d| d.hash)) == Ok([t32]))
	refused = short_texts.all(|t| (versioned(t) == Err(BadDep({ alias: "d", url: url_of(t) }))) and (unversioned(t) == Err(BadDep({ alias: "d", url: "https://example.org/pkg/${t}.tar.zst" }))))
	ok and refused
}

# R-PU38 row 14, Q-273a-3, TW24 (proposal P3): the problem of a padded dep names the padded text and the roc text:
# `main.roc has a header entry <alias> whose hash has leading 1 characters that roc does not write; the text of this hash is <roc text>: <url>`.
# A short dep keeps the old text (`... is not a package URL with a hash: <url>`). Red now: the padded dep has the old text.
expect {
	padded_url = url_of("1${t_z1}")
	got = ArchiveRead.problem(BadDep({ alias: "d", url: padded_url })).to_json()
	short_url = url_of(t31)
	short_got = ArchiveRead.problem(BadDep({ alias: "d", url: short_url })).to_json()
	got.contains("main.roc has a header entry d whose hash has leading 1 characters that roc does not write; the text of this hash is ${t_z1}: ${padded_url}")
		and short_got.contains("main.roc has a header entry d that is not a package URL with a hash: ${short_url}")
}
