import lib.Ident

IdentTest :: [].{}

# R-ID1 R-ID2 R-ID3 R-ID4 R-ID5: the identity of a release from its URL: name, version, series, group, label, content id.
# The name is `owner/repo` for a GitHub release URL. The group is the URL form plus the series, so 1.9.0 and 2.0.0 of one
# repo are two groups with one URL form. A path entry, or a URL with no version, 2 versions or 0.0.0, is foreign (R-H4).
expect {
	cli_hash = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"
	uni_hash = "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"
	# Slice 279a (R-ID5): the hash of a release URL is a roc hash text of at least 32 characters, so the rows use real texts (they were `Aaa`, `Bbb`, `Ddd`).
	a_hash = "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS"
	b_hash = "7CLzCK6qUz7zmj6nvBxMEFu11HPwQTnCovKiyWzDSLTW"
	d_hash = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"
	view = |url| match Ident.of_url(url) {
		Ok(i) => Ok((i.name, i.version, i.series, i.group, i.label, i.hash))
		Err(e) => Err(e)
	}
	rows = [
		(
			"https://github.com/roc-lang/basic-cli/releases/download/0.25.0/${cli_hash}.tar.zst",
			Ok((Ok("roc-lang/basic-cli"), "0.25.0", "0.25", { form: "github.com/roc-lang/basic-cli/releases/download/{v}/", series: "0.25" }, Ok("roc-lang/basic-cli@0.25.0"), cli_hash)),
		),
		(
			"https://github.com/roc-lang/unicode/releases/download/4.2.0/${uni_hash}.tar.zst",
			Ok((Ok("roc-lang/unicode"), "4.2.0", "4", { form: "github.com/roc-lang/unicode/releases/download/{v}/", series: "4" }, Ok("roc-lang/unicode@4.2.0"), uni_hash)),
		),
		(
			"https://github.com/roc-lang/http/releases/download/1.9.0/${a_hash}.tar.zst",
			Ok((Ok("roc-lang/http"), "1.9.0", "1", { form: "github.com/roc-lang/http/releases/download/{v}/", series: "1" }, Ok("roc-lang/http@1.9.0"), a_hash)),
		),
		(
			"https://github.com/roc-lang/http/releases/download/2.0.0/${b_hash}.tar.zst",
			Ok((Ok("roc-lang/http"), "2.0.0", "2", { form: "github.com/roc-lang/http/releases/download/{v}/", series: "2" }, Ok("roc-lang/http@2.0.0"), b_hash)),
		),
		("../util/main.roc", Err(Foreign)),
		("https://example.com/pkg/Ccc.tar.zst", Err(Foreign)),
		("https://example.com/1.0.0/2.0.0/Ccc.tar.zst", Err(Foreign)),
		("https://example.com/pkg/0.0.0/Ccc.tar.zst", Err(Foreign)),
	]
	bad = rows.keep_if(|(url, want)| view(url) != want).map(|(url, want)| (url, want, view(url)))
	dbg bad
	# A URL on another host has a group, a version and a hash. Its name is question Q6, so the row has no name.
	other = match Ident.of_url("https://example.com/pkgs/json/2.1.0/${d_hash}.tar.zst") {
		Ok(i) => (i.version, i.series, i.group, i.hash) == ("2.1.0", "2", { form: "example.com/pkgs/json/{v}/", series: "2" }, d_hash)
		Err(_) => Bool.False
	}
	bad == [] and other
}

# R-ID1: the series is the major, or `0.minor` below 1.0.
expect {
	rows = [
		("4.2.0", Ok("4")),
		("1.0.0", Ok("1")),
		("0.25.1", Ok("0.25")),
		("0.0.3", Ok("0.0")),
		("x", Err(BadVersion)),
		("1.2", Err(BadVersion)),
	]
	bad = rows.keep_if(|(v, want)| Ident.series_of(v) != want).map(|(v, want)| (v, want, Ident.series_of(v)))
	dbg bad
	bad == []
}

# R-SE18 R-ID3 R-H4 R-DI1 (slice 076): the one guard for a path part that comes from outside. A safe part is not empty, not `.` or `..`, and has no `/`, no backslash and no NUL
# byte. A dot inside a name is safe (`v1..2`, `a.b`, `.hidden`, `...`). A part with a `/` anywhere is not safe, also when it does not climb (`a/b`, `/a`, `a/`).
expect {
	rows = [
		("a name", "acme", Bool.True),
		("a hash", "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17", Bool.True),
		("2 dots inside", "v1..2", Bool.True),
		("a dot inside", "a.b", Bool.True),
		("a hidden name", ".hidden", Bool.True),
		("3 dots", "...", Bool.True),
		("a hyphen first", "-x", Bool.True),
		("a space", "a b", Bool.True),
		("empty", "", Bool.False),
		("one dot", ".", Bool.False),
		("2 dots", "..", Bool.False),
		("a slash inside", "a/b", Bool.False),
		("a slash first", "/a", Bool.False),
		("a slash last", "a/", Bool.False),
		("a climb", "../x", Bool.False),
		("a climb last", "x/..", Bool.False),
		("a backslash inside", "a\\b", Bool.False),
		("a backslash only", "\\", Bool.False),
		("a climb with backslashes", "..\\x", Bool.False),
		("a NUL byte inside", "a\u(0)b", Bool.False),
		("a NUL byte only", "\u(0)", Bool.False),
	]
	bad = rows.keep_if(|(_, text, want)| Ident.safe_part(text) != want).map(|(label, text, want)| (label, text, want))
	dbg bad
	bad == []
}

# R-SE18 R-ID3 R-H4 R-ID5 R-DI1 (slice 076): the path parts of a release URL. The hash is the name of `packages/<hash>` (R-LY1): a hash that is not a safe part makes the URL foreign (R-H4: a URL that
# has no hash in the form of 4.1), so no command makes a path from it. `owner` and `repo` are the name `owner/repo` and the dir of the index (`talon/index/github/<owner>/<repo>`): an unsafe one gives
# no name (R-ID3, as the other hosts: `Err(NoName)`, so no index call), and the URL keeps its hash, version and group. A dot inside a part is safe.
expect {
	h = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"
	gh = |owner, repo, hash| "https://github.com/${owner}/${repo}/releases/download/2.1.0/${hash}.tar.zst"
	view = |url| match Ident.of_url(url) {
		Ok(i) => Ok((i.name, i.label, i.hash, i.version))
		Err(e) => Err(e)
	}
	no_name = |hash| Ok((Err(NoName), Err(NoName), hash, "2.1.0"))
	rows = [
		("a safe URL", gh("acme", "json", h), Ok((Ok("acme/json"), Ok("acme/json@2.1.0"), h, "2.1.0"))),
		# Slice 279a (R-ID5): this row had the hash `x..y` (a safe part, so a release before 279a). A hash is now a roc hash text: the dots stay in owner and repo, and `x..y` is a row of L0-A3.
		("dots inside owner and repo", gh("a..b", "j.s", h), Ok((Ok("a..b/j.s"), Ok("a..b/j.s@2.1.0"), h, "2.1.0"))),
		("an owner that is ..", gh("..", "json", h), no_name(h)),
		("an owner that is .", gh(".", "json", h), no_name(h)),
		("a repo that is ..", gh("acme", "..", h), no_name(h)),
		("a repo that is .", gh("acme", ".", h), no_name(h)),
		("owner and repo that are ..", gh("..", "..", h), no_name(h)),
		("an owner with a backslash", gh("a\\b", "json", h), no_name(h)),
		("a repo with a backslash", gh("acme", "a\\..\\b", h), no_name(h)),
		("an owner with a NUL byte", gh("a\u(0)b", "json", h), no_name(h)),
		("a hash that is ..", gh("acme", "json", ".."), Err(Foreign)),
		("a hash that is .", gh("acme", "json", "."), Err(Foreign)),
		("a hash with a backslash", gh("acme", "json", "a\\b"), Err(Foreign)),
		("a hash with a NUL byte", gh("acme", "json", "a\u(0)b"), Err(Foreign)),
		("a hash that is .. on another host", "https://example.com/pkgs/json/2.1.0/...tar.zst", Err(Foreign)),
	]
	bad = rows.keep_if(|(_, url, want)| view(url) != want).map(|(label, url, want)| (label, want, view(url)))
	dbg bad
	bad == []
}

# Slice 279a. Vectors from `research/slice-273a/gen_vectors.py` (Python, no value from the Roc code), and the real asset of `lukewilliamboswell/rocsat` 0.0.2
# (`research/zero-hash/RESULT.md`, BLAKE3 `00bf460b...`). The roc text of a hash is the base58 of the NUMBER, with no leading `1` (Q658 (1)).
z0 = "BCWdacxs1atELACZpt36zFoMX3FkzMAGcWJiLiSLp4NF"

z0_43 = "FU6z6qx7Sb1LS1U3WboP5QnLUTuwnKJoj9daxY5MYc3"

z1 = "QQDJPYyP6nNocYksRfv9W3qnQM8faJL8XgM6uJX178"

z2 = "3dk5fugzo5aQRvV6sDeU3p6TGz5pLpyRUNN1BEo2L"

sat = "3vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"

sat_url = |hash| "https://github.com/lukewilliamboswell/rocsat/releases/download/0.0.2/${hash}.tar.zst"

# L0-A1. R-ID5 R-PK3 Q658 (1) (3): `of_url` takes the roc text of each hash, also with 1 or 2 zero bytes (42 and 41 characters) and a 43-character text with no zero byte (`z0_43`),
# and the real `3vAU...` (43 characters, BLAKE3 `00bf...`). The hash of the identity is the text as written. No length rule other than "at least 32" (32 times `2` is a hash, a number
# with many leading zero bytes). Green before 279a: a guard against a fix with a length rule (43 or 44 means a zero byte) or a pad to 44 characters.
expect {
	view = |url| match Ident.of_url(url) {
		Ok(i) => Ok((i.name, i.version, i.hash))
		Err(e) => Err(e)
	}
	rows = [
		("z0 (44, no zero byte)", z0),
		("z0_43 (43, no zero byte)", z0_43),
		("z1 (42, 1 zero byte)", z1),
		("z2 (41, 2 zero bytes)", z2),
		("rocsat 0.0.2 (43, 1 zero byte)", sat),
		("32 times 2 (32)", "22222222222222222222222222222222"),
		("the highest hash, 2^256 - 1 (44)", "JEKNVnkbo3jma5nREBBJCDoXFVeKkD56V3xKrvRmWxFG"),
	]
	bad = rows.keep_if(|(_, hash)| view(sat_url(hash)) != Ok((Ok("lukewilliamboswell/rocsat"), "0.0.2", hash))).map(|(label, hash)| (label, view(sat_url(hash))))
	dbg bad
	bad == []
}

# L0-A3. R-ID5 R-H4 Q658 (1) (3): a URL whose hash is not a roc hash text is foreign (R-H4), so no command makes a path, a fetch or a compare from it.
# Padded (a leading `1` that roc does not write: U2), short (fewer than 32 characters, checked before any decode: U3), and not a hash (a character out of the alphabet,
# more than 44 characters, a number of 2^256 or more). `zz<H>`: the `zz` is part of the hash text (U7); with a 44-character `<H>` it is 46 characters, so not a hash.
# Red before 279a: each row is accepted (the old rule checks only a safe path part).
expect {
	rows = [
		("padded rocsat (44)", "13vAUWAXKSUvBxELd63BG4FjmGjgrJoHscu2GVFQTHhu"),
		("padded z1 (43)", "1QQDJPYyP6nNocYksRfv9W3qnQM8faJL8XgM6uJX178"),
		("padded z2, 2 ones (43)", "113dk5fugzo5aQRvV6sDeU3p6TGz5pLpyRUNN1BEo2L"),
		("padded z2, 1 one (42)", "13dk5fugzo5aQRvV6sDeU3p6TGz5pLpyRUNN1BEo2L"),
		("padded z0_43, no zero byte (44)", "1FU6z6qx7Sb1LS1U3WboP5QnLUTuwnKJoj9daxY5MYc3"),
		("32 times 1: hash 0, padded", "11111111111111111111111111111111"),
		("31 characters", "2222222222222222222222222222222"),
		("a short fixture hash", "Aaa"),
		("1: the text of hash 0 is short", "1"),
		# Slice 279b (U7): this row was `0LY5...` (a `0` first). By the prefix grammar `0` is then a prefix and `LY5...` a hash (a row of L0-B1), so the row has an `l` inside:
		# the trailing base58 run after it has 20 characters (short).
		("an l in the text", "9LY5pVf1tPH1sGnyVhEC45zlR7SZc3MApWRN8QvUat17"),
		("45 characters", "222222222222222222222222222222222222222222222"),
		("2^256 (44)", "JEKNVnkbo3jma5nREBBJCDoXFVeKkD56V3xKrvRmWxFH"),
		("zz and a 44-character hash", "zz${z0}"),
		("zz and a 43-character hash (45)", "zz${sat}"),
		("dots inside (the old row of slice 076)", "x..y"),
	]
	bad = rows.keep_if(|(_, hash)| Ident.of_url(sat_url(hash)).is_ok()).map(|(label, _)| label)
	dbg bad
	bad == []
}

# R-ID5 U7 (slice 279a): `zz` before a 41-character hash gives a 43-character text that IS a roc hash text (a number below 2^256 with no leading `1`): the hash of the URL is
# `zz<H>`, as in roc (it then fails the BLAKE3 check of the download, not the identity). Green before 279a: a guard that a fix does not cut the text before the hash.
expect {
	text = "zz${z2}"
	match Ident.of_url(sat_url(text)) {
		Ok(i) => i.hash == text
		Err(_) => Bool.False
	}
}

# L0-A2. R-ID5 R-PK3 Q658 (1) (3) (slice 279a, moved from research/slice-279a/IdentHashText.roc.txt): the one hash rule. `0x` is `Short`: the length is checked first (A2). Each refusal has its own tag, so a caller can give the text P1 (the roc text of a padded hash).
expect {
	rows = [
		# Ok: the roc text of the number.
		("z0 (44)", z0, Ok(z0)),
		("z0_43 (43, no zero byte)", z0_43, Ok(z0_43)),
		("z1 (42)", z1, Ok(z1)),
		("z2 (41)", z2, Ok(z2)),
		("rocsat 3vAU (43)", sat, Ok(sat)),
		("32 times 2", "22222222222222222222222222222222", Ok("22222222222222222222222222222222")),
		("2^256 - 1", "JEKNVnkbo3jma5nREBBJCDoXFVeKkD56V3xKrvRmWxFG", Ok("JEKNVnkbo3jma5nREBBJCDoXFVeKkD56V3xKrvRmWxFG")),
		("zz before a 41-character hash: a hash text of its own", "zz${z2}", Ok("zz${z2}")),
		# Short: under 32 characters, before any decode. `1` is the roc text of hash 0, and it is short too.
		("31 characters", "2222222222222222222222222222222", Err(Short)),
		("docs", "docs", Err(Short)),
		("x", "x", Err(Short)),
		("empty", "", Err(Short)),
		("hash 0", "1", Err(Short)),
		("0x (short first, not NotHash)", "0x", Err(Short)),
		("31 characters with a bad character", "000000000000000000000000000000l", Err(Short)),
		# Padded: the roc text of the same number in the payload.
		("padded rocsat (44)", "1${sat}", Err(Padded(sat))),
		("padded z1 (43)", "1${z1}", Err(Padded(z1))),
		("padded z2, 2 ones (43)", "11${z2}", Err(Padded(z2))),
		("padded z2, 1 one (42)", "1${z2}", Err(Padded(z2))),
		("padded z0_43, no zero byte (44)", "1${z0_43}", Err(Padded(z0_43))),
		("32 times 1: hash 0", "11111111111111111111111111111111", Err(Padded("1"))),
		("31 ones and a 2", "11111111111111111111111111111112", Err(Padded("2"))),
		# NotHash: a character out of the alphabet, more than 44 characters, 2^256 or more.
		("a 0 in the text (44)", "0LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17", Err(NotHash)),
		("a dash in the text: engine-<H> before slice 279b", "engine-${z0}", Err(NotHash)),
		("45 characters", "222222222222222222222222222222222222222222222", Err(NotHash)),
		("2^256", "JEKNVnkbo3jma5nREBBJCDoXFVeKkD56V3xKrvRmWxFH", Err(NotHash)),
		("44 times z", "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz", Err(NotHash)),
		("zz before a 44-character hash (46)", "zz${z0}", Err(NotHash)),
		("33 dots", ".................................", Err(NotHash)),
	]
	bad = rows.keep_if(|(_, text, want)| Ident.hash_text(text) != want).map(|(label, _, want)| (label, want))
	dbg bad
	bad == []
}

# ---- Slice 281a (docs/slices/281-package-prereleases.md, Design Q662, Q281-1 (a)): a semver pre-release is part of the version, not of the group ----

# Slice 281a. R-ID2 R-ID4 R-DI5 Q662 (B1, M1): a tag `<prefix>X.Y.Z-<pre>` with a semver pre-release gives the version `X.Y.Z-<pre>`, the label `<name>@X.Y.Z-<pre>`, and the
# group of `<prefix>X.Y.Z` (the pre-release is not in the group; the series is of `X.Y.Z`). So `0.26.0` and `0.26.0-rc1` are one group. This group is for the index, the selection and
# the output only: the closure walk keeps the roc rule (Q281-1 (a), `ClosureTest.roc`).
# Red before 281a: the version is `X.Y.Z` (the pre-release is lost), and the pre-release is in the group form (`{v}-rc1`).
expect {
	h = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"
	gh = |repo, tag| "https://github.com/acme/${repo}/releases/download/${tag}/${h}.tar.zst"
	form = |repo, prefix| "github.com/acme/${repo}/releases/download/${prefix}{v}/"
	view = |url| match Ident.of_url(url) {
		Ok(i) => Ok((i.name, i.version, i.series, i.group, i.label, i.hash))
		Err(e) => Err(e)
	}
	rows = [
		(gh("json", "0.26.0-rc1"), Ok((Ok("acme/json"), "0.26.0-rc1", "0.26", { form: form("json", ""), series: "0.26" }, Ok("acme/json@0.26.0-rc1"), h))),
		(gh("json", "v0.26.0-beta.2"), Ok((Ok("acme/json"), "0.26.0-beta.2", "0.26", { form: form("json", "v"), series: "0.26" }, Ok("acme/json@0.26.0-beta.2"), h))),
		(gh("lib", "core-1.2.0-rc.1"), Ok((Ok("acme/lib"), "1.2.0-rc.1", "1", { form: form("lib", "core-"), series: "1" }, Ok("acme/lib@1.2.0-rc.1"), h))),
		(gh("path", "3.0.0-rc1"), Ok((Ok("acme/path"), "3.0.0-rc1", "3", { form: form("path", ""), series: "3" }, Ok("acme/path@3.0.0-rc1"), h))),
	]
	bad = rows.keep_if(|(url, want)| view(url) != want).map(|(url, want)| (url, want, view(url)))
	dbg bad
	one_group = match (Ident.of_url(gh("json", "0.26.0")), Ident.of_url(gh("json", "0.26.0-rc1"))) {
		(Ok(final), Ok(pre)) => final.group == pre.group and final.version != pre.version
		_ => Bool.False
	}
	bad == [] and one_group
}

# Slice 281a. R-ID2 R-ID4 R-H4 Q281-7 (a): a URL whose tag has other text after `X.Y.Z` (`+meta`, `_x`, `-rc1+b`, `-01` with a leading zero, `-` alone) is no candidate
# (`Index.candidates`, `ClosureIndex.candidates`), but `Ident` still reads it with the roc rule: the version is `X.Y.Z` and the text is in the group, so a header value of that form
# is held in its own group, as roc reads it (not foreign). Green before 281a: a guard that the classifier does not make these URLs foreign or move them into the group of `X.Y.Z`.
expect {
	h = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"
	gh = |tag| "https://github.com/acme/json/releases/download/${tag}/${h}.tar.zst"
	view = |tag| match Ident.of_url(gh(tag)) {
		Ok(i) => Ok((i.version, i.group.form, i.label))
		Err(e) => Err(e)
	}
	form = |suffix| "github.com/acme/json/releases/download/{v}${suffix}/"
	rows = [
		("0.26.0+meta", Ok(("0.26.0", form("+meta"), Ok("acme/json@0.26.0")))),
		("0.26.0_x", Ok(("0.26.0", form("_x"), Ok("acme/json@0.26.0")))),
		("0.26.0-rc1+b", Ok(("0.26.0", form("-rc1+b"), Ok("acme/json@0.26.0")))),
		("0.26.0-01", Ok(("0.26.0", form("-01"), Ok("acme/json@0.26.0")))),
		("0.26.0-", Ok(("0.26.0", form("-"), Ok("acme/json@0.26.0")))),
	]
	bad = rows.keep_if(|(tag, want)| view(tag) != want).map(|(tag, want)| (tag, want, view(tag)))
	dbg bad
	bad == []
}

# Slice 281a. R-DI5 R-PU6 Q662 Q281-11 (b) (B2, M5; the rows of the Worker test TT-274-1, worker/tests/unit/IngestTest.roc:461): the kind of a release tag.
# A prefix is no suffix (Final). A semver pre-release is PreRelease(text). Any other text after the run is Refused. Also `0.26.0-01` (a number with a leading zero) is Refused.
expect {
	finals = ["1.2.0", "v1.2.0", "core-0.4.0", "types-0.7.0", "ir-1.0.0", "01.2.3", "v10.20.30"]
	pres = [("3.0.0-rc1", "rc1"), ("v3.0.0-beta.2", "beta.2"), ("3.0.0-rc.1", "rc.1"), ("core-0.4.0-alpha4", "alpha4"), ("1.2.3-alpha4", "alpha4"), ("1.2.0-linux", "linux")]
	refused = ["1.2.0+build", "1.2.3.4", "1.2.3_x", "v1.2.3.beta", "1.2.0-", "3.0.0-rc1+build", "3.0.0-rc_1", "latest", "nightly", "v1", "1.2", "0.26.0-01"]
	bad_finals = finals.keep_if(|t| Ident.tag_kind(t) != Final)
	bad_pres = pres.keep_if(|(t, pre)| Ident.tag_kind(t) != PreRelease(pre)).map(|(t, _)| t)
	bad_refused = refused.keep_if(|t| Ident.tag_kind(t) != Refused)
	dbg (bad_finals, bad_pres, bad_refused)
	bad_finals == [] and bad_pres == [] and bad_refused == []
}

# ---- Slice 279b (docs/slices/279-hash-text-prefixes.md, Design Q658 part 2 and the prefix grammar, Q664): prefixed bundle names ----

# The real assets of `lukewilliamboswell/roc-signals` 0.8.0 (research/index-missing/fixtures/rel-signals-0.8.0.json): the bare platform, `engine-` and `signals-`.
sig_bare = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

sig_engine = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

sig_url = |file| "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/${file}.tar.zst"

# L0-B1. R-ID2 R-ID5 R-DI4 R-DI5 Q658 U7 (279b, B2, M5, M6): a file prefix before the hash. The hash is the trailing base58 run of the file name (`<H>`, never with the prefix); the
# group form ends with the prefix (`.../{v}/engine-`), and a leading `roc-` stays in it (U6, M8). The name is `owner/repo/<shown>` and the label `<name>@<version>` (R-ID3, R-ID4,
# Q279-5, Q279-6, text P5): `<shown>` is the prefix with its trailing non-alphanumeric characters cut and a leading `roc-` dropped; when it is empty, the prefix as is.
# The prefixes of the scope (section 5): `engine-`, `roc-blueprint-core-`, `roc_x_`, `a.b.`, `-`, `..`, a backslash, a NUL byte, upper case, a 1000-byte prefix, `a%20` (the last
# character `0` is not base58, so `%20` stays in the prefix). Another host: no name, the form ends with the prefix.
# Red before 279b: roc-app-header 0.1.1 gives the whole stem (`engine-<H>`) as the hash, which is no hash text (279a), so each URL is `Err(Foreign)`.
expect {
	h = sig_engine
	gh = |repo, prefix| "https://github.com/acme/${repo}/releases/download/0.8.0/${prefix}${h}.tar.zst"
	form = |repo, prefix| "github.com/acme/${repo}/releases/download/{v}/${prefix}"
	view = |url| match Ident.of_url(url) {
		Ok(i) => Ok((i.name, i.version, i.series, i.group, i.label, i.hash))
		Err(e) => Err(e)
	}
	named = |repo, prefix, shown| Ok((Ok("acme/${repo}/${shown}"), "0.8.0", "0.8", { form: form(repo, prefix), series: "0.8" }, Ok("acme/${repo}/${shown}@0.8.0"), h))
	long = "x".repeat(999).concat("-")
	rows = [
		("engine-", gh("roc-signals", "engine-"), named("roc-signals", "engine-", "engine")),
		("roc- is dropped in the shown name only", gh("roc-blueprint", "roc-blueprint-core-"), named("roc-blueprint", "roc-blueprint-core-", "blueprint-core")),
		("roc_x_: no roc- to drop", gh("json", "roc_x_"), named("json", "roc_x_", "roc_x")),
		("a.b.", gh("json", "a.b."), named("json", "a.b.", "a.b")),
		("-: the shown name is empty, so the prefix as is", gh("json", "-"), named("json", "-", "-")),
		("..", gh("json", ".."), named("json", "..", "..")),
		("a backslash", gh("json", "\\"), named("json", "\\", "\\")),
		("a NUL byte", gh("json", "\u(0)"), named("json", "\u(0)", "\u(0)")),
		("upper case", gh("json", "Engine-"), named("json", "Engine-", "Engine")),
		("1000 bytes: not cut", gh("json", long), named("json", long, "x".repeat(999))),
		("a%20: the 0 is not base58", gh("json", "a%20"), named("json", "a%20", "a%20")),
		("0: a prefix of one character that is not base58 (the old row of L0-A3)", gh("json", "0"), named("json", "0", "0")),
		(
			"another host: no name",
			"https://example.com/pkgs/json/2.1.0/engine-${h}.tar.zst",
			Ok((Err(NoName), "2.1.0", "2", { form: "example.com/pkgs/json/{v}/engine-", series: "2" }, Err(NoName), h)),
		),
	]
	# Only the labels: the NUL row would put a NUL byte in the log.
	bad = rows.keep_if(|(_, url, want)| view(url) != want).map(|(label, _, _)| label)
	dbg bad
	bad == []
}

# L0-B3. R-ID2 R-DI4 Q658 part 2 (279b, M6): the bare asset and the `engine-` asset of one release (roc-signals 0.8.0) are 2 packages: 2 groups (one series, 2 forms), 2 hashes,
# 2 names and 2 labels. The bare one keeps the name `owner/repo` (R-ID3 is not changed for it).
# Red before 279b: the `engine-` URL is `Err(Foreign)`.
expect {
	got = match (Ident.of_url(sig_url(sig_bare)), Ident.of_url(sig_url("engine-${sig_engine}"))) {
		(Ok(bare), Ok(engine)) => Ok((bare.group != engine.group, bare.group.series == engine.group.series, bare.hash, engine.hash, bare.label, engine.label))
		_ => Err(Foreign)
	}
	dbg got
	got == Ok((Bool.True, Bool.True, sig_bare, sig_engine, Ok("lukewilliamboswell/roc-signals@0.8.0"), Ok("lukewilliamboswell/roc-signals/engine@0.8.0")))
}

# R-ID5 R-H4 Q658 (1) (3) (279b): the hash rule of 279a applies to the trailing run after the prefix. A padded run (`engine-13vAU...`) and a short run (31 characters) make the
# URL foreign. `engine-zz<H44>`: `zz` is part of the run (U7), so the run has 46 characters: no hash. Green before 279b (each is foreign as a whole stem): a guard that the split does not
# skip the hash rule.
expect {
	rows = [
		("padded after a prefix", "engine-1${sat}"),
		("short after a prefix", "engine-2222222222222222222222222222222"),
		("zz and a 44-character hash after a prefix", "engine-zz${z0}"),
		("a prefix and no hash", "engine-"),
	]
	bad = rows.keep_if(|(_, file)| Ident.of_url(sig_url(file)).is_ok()).map(|(label, _)| label)
	dbg bad
	bad == []
}

# Slice 279b, moved from research/slice-279b/IdentPrefix.roc.txt (`Ident.prefix` exists now).
# L0-B1b. R-ID2 R-ID5 Q658 part 2 U7 (B2): the prefix of the file name, as written (bytes, no case change); empty for a bare asset and for `zz<H>` (U7: `zz` is part of the hash).
expect {
	at = |file| "https://github.com/acme/json/releases/download/0.8.0/${file}.tar.zst"
	prefix_of = |url| Ident.of_url(url).map_ok(|i| i.prefix)
	prefix_of(at("engine-${sig_engine}")) == Ok("engine-")
		and prefix_of(at("roc-blueprint-core-${sig_engine}")) == Ok("roc-blueprint-core-")
		and prefix_of(at("Engine-${sig_engine}")) == Ok("Engine-")
		and prefix_of(at(sig_engine)) == Ok("")
		and prefix_of(at("zz${z2}")) == Ok("")
}
