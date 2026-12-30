import lib.Clock
import lib.Compiler
import lib.Intent
import lib.Locked
import lib.Nightlies
import lib.Pin
import lib.Text

SafeTwinTest :: [].{}

# Slice 277a (docs/slices/277-safe-twins.md, section "277a tests"): the `-safe` compiler twins, pure decisions. A1, A4, A6, A10, A11.
# Rules: R-CV1 R-CV2 R-CV4 R-SC10 R-SC11 R-SC12 R-DI3 R-IK9 R-NS1 R-NS4 R-SO2 R-U1 Q650 D11 Q277-7 Q277-8 Q277-10 Q277-11 Q277-15 Q277-17.
# The functions Pin.twin_of, Pin.plain_of, Pin.is_name and the tags NightlySafe and StableSafe of Pin.line do not exist yet (red on purpose: this module has a driver of its own, tests/unit/l0-11.roc,
# so no other unit module is red with it). Signatures: docs/slices/277-safe-twins.md, section "277a tests".
# The texts of the refusals are proposals (TW24): the human accepts them at the review (section 5 of the slice file).

n1 = "nightly-2026-10-14-38a3029"

n2 = "nightly-2026-10-09-258ab27"

# The month name form of R-CV1, the same nightly as m1_iso.
m1 = "nightly-2026-July-31-123c5d7"

m1_iso = "nightly-2026-07-31-123c5d7"

hex64 = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

at : Str -> U64
at = |text| Clock.parse_utc(text) ?? 0

## One asset of a made-up answer. `digest` is the JSON text of the field, or the empty text for no field.
asset : { name : Str, size : U64, digest : Str } -> Str
asset = |a| {
	digest = if (a.digest == "") "" else ",\"digest\":${a.digest}"
	"{\"id\":9,\"name\":\"${a.name}\",\"size\":${a.size.to_str()}${digest},\"content_type\":\"application/gzip\",\"browser_download_url\":\"http://127.0.0.1:1/dl/x/${a.name}\"}"
}

good : Str -> Str
good = |name| asset({ name, size: 22, digest: "\"sha256:${hex64}\"" })

## One release of a made-up answer: not a draft, not a prerelease.
release : { tag : Str, published : Str, assets : List(Str) } -> Str
release = |r| "{\"id\":1,\"tag_name\":\"${r.tag}\",\"name\":\"${r.tag}\",\"draft\":false,\"prerelease\":false,\"published_at\":\"${r.published}\",\"assets\":[${Str.join_with(r.assets, ",")}]}"

page : List(Str) -> Str
page = |releases| "[${Str.join_with(releases, ",")}]"

# The names of the assets of one nightly: the plain build and its twin. `ds` is `<date>-<sha>`.
plain_tgz = |target, ds| "roc_nightly-${target}-${ds}.tar.gz"

safe_tgz = |target, ds| "roc_nightly-${target}-${ds}-safe.tar.gz"

safe_zip = |target, ds| "roc_nightly-${target}-${ds}-safe.zip"

# A1 (R-IK9, Q277-15, Q277-17): `Pin.twin_of` and `Pin.plain_of`. A twin id is a plain nightly tag (both forms of R-CV1) and `-safe`, nothing else. `X-safe-safe`, `Xsafe`, another case, a twin of a prefix,
# a twin of a release (`X.Y.Z-safe`, no upstream form, F5) and a twin of a user build are not twins. `Pin.twin_of` is tested for a nightly only: an id with no twin gives `Err(NoTwin)` (Q277a-1 (b)).
expect {
	rows = [
		("twin_of, ISO form", Pin.twin_of(n1), Ok("${n1}-safe")),
		("twin_of, month name form (Q277-15 (a))", Pin.twin_of(m1), Ok("${m1}-safe")),
		("twin_of of a twin (Q277a-1 (b))", Pin.twin_of("${n1}-safe"), Err(NoTwin)),
		("twin_of of a release", Pin.twin_of("0.1.0"), Err(NoTwin)),
		("twin_of of a prerelease", Pin.twin_of("0.1.0-RC2"), Err(NoTwin)),
		("twin_of of a release twin text", Pin.twin_of("0.1.0-safe"), Err(NoTwin)),
		("twin_of of a user build", Pin.twin_of("nightly-reify-2026-11-03-1708298"), Err(NoTwin)),
		("twin_of of a link build", Pin.twin_of("link-dev"), Err(NoTwin)),
		("twin_of of a prefix", Pin.twin_of("nightly-2026-10"), Err(NoTwin)),
		("twin_of of the empty text", Pin.twin_of(""), Err(NoTwin)),
		("plain_of, ISO form", Pin.plain_of("${n1}-safe"), Ok(n1)),
		("plain_of, month name form: the form is kept", Pin.plain_of("${m1}-safe"), Ok(m1)),
		("plain_of of a plain nightly", Pin.plain_of(n1), Err(NotTwin)),
		("plain_of of X-safe-safe", Pin.plain_of("${n1}-safe-safe"), Err(NotTwin)),
		("plain_of of Xsafe (no dash)", Pin.plain_of("${n1}safe"), Err(NotTwin)),
		("plain_of, another case", Pin.plain_of("${n1}-Safe"), Err(NotTwin)),
		("plain_of, another suffix", Pin.plain_of("${n1}-fast"), Err(NotTwin)),
		("plain_of of a prefix and -safe", Pin.plain_of("nightly-2026-10-safe"), Err(NotTwin)),
		("plain_of of a date with no sha", Pin.plain_of("nightly-2026-10-14-safe"), Err(NotTwin)),
		("plain_of of -safe", Pin.plain_of("-safe"), Err(NotTwin)),
		("plain_of of the empty text", Pin.plain_of(""), Err(NotTwin)),
		("plain_of of a release twin text (Q277-17 (a))", Pin.plain_of("0.1.0-safe"), Err(NotTwin)),
		("plain_of of a release", Pin.plain_of("0.1.0"), Err(NotTwin)),
		("plain_of of a user build twin text", Pin.plain_of("nightly-reify-2026-11-03-1708298-safe"), Err(NotTwin)),
		("plain_of of a link build", Pin.plain_of("link-dev-safe"), Err(NotTwin)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A1 (R-CH5, Q648): the line of a twin is `NightlySafe`, never `Nightly`, `Stable` or `Other`. A release twin text has no line (Q277-17 (a): refused, so `Other`; `StableSafe` is made by no text in 0.0.2).
# `Pin.is_nightly` is false for a twin (R-CV1: a twin is never the plain nightly). `Pin.is_id` stays false (a twin is not a pin: F4). `Pin.is_name` is true for a plain id and a twin (a name a user can type),
# false for a release twin text, a prefix and any other text. `Pin.has_source` is true for a twin (it comes from `roc-lang/nightlies`), `Pin.selectable` is false (U6: a twin is never an automatic choice).
expect {
	rows = [
		("line of a twin, ISO form", Pin.line("${n1}-safe"), NightlySafe),
		("line of a twin, month name form", Pin.line("${m1}-safe"), NightlySafe),
		("line of a plain nightly, as before", Pin.line(n1), Nightly),
		("line of a release, as before", Pin.line("0.1.0"), Stable),
		("line of a release twin text", Pin.line("0.1.0-safe"), Other),
		("line of X-safe-safe", Pin.line("${n1}-safe-safe"), Other),
		("line of a user build (slice 305: the tag-prefix names the line)", Pin.line("nightly-reify-2026-11-03-1708298"), User("nightly-reify-")),
	]
	bad_lines = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	bools = [
		("is_nightly of a twin", Pin.is_nightly("${n1}-safe"), Bool.False),
		("is_id of a twin", Pin.is_id("${n1}-safe"), Bool.False),
		("is_id of a release twin text", Pin.is_id("0.1.0-safe"), Bool.False),
		("is_name of a twin", Pin.is_name("${n1}-safe"), Bool.True),
		("is_name of a twin, month name form", Pin.is_name("${m1}-safe"), Bool.True),
		("is_name of a plain nightly", Pin.is_name(n1), Bool.True),
		("is_name of a release", Pin.is_name("0.1.0"), Bool.True),
		("is_name of a prerelease", Pin.is_name("0.1.0-RC2"), Bool.True),
		("is_name of a release twin text (Q277-17 (a))", Pin.is_name("0.1.0-safe"), Bool.False),
		("is_name of X-safe-safe", Pin.is_name("${n1}-safe-safe"), Bool.False),
		("is_name of a prefix", Pin.is_name("nightly-2026-10"), Bool.False),
		("is_name of a prefix and -safe", Pin.is_name("nightly-2026-10-safe"), Bool.False),
		("has_source of a twin", Pin.has_source("${n1}-safe"), Bool.True),
		("has_source of a release twin text", Pin.has_source("0.1.0-safe"), Bool.False),
		("selectable: a twin is never an automatic choice (U6)", Pin.selectable("${n1}-safe"), Bool.False),
		("selectable: the plain nightly is, as before", Pin.selectable(n1), Bool.True),
	]
	bad_bools = bools.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad_lines
	dbg bad_bools
	bad_lines == [] and bad_bools == []
}

# A1 (R-NS1, R-CV1): `Pin.order` of a plain nightly and its twin is `Apart`, in both directions (2 lines have no order). The same twin is `Same`. A twin in the 2 tag forms is one id (R-CV1 for twins);
# a twin is never the same id as its plain nightly.
expect {
	order = |a, b| Pin.order({ a, b, times: [] })
	rows = [
		("plain, twin", order(n1, "${n1}-safe"), Apart),
		("twin, plain", order("${n1}-safe", n1), Apart),
		("an older plain, a newer twin", order(n2, "${n1}-safe"), Apart),
		("a newer plain, an older twin", order(n1, "${n2}-safe"), Apart),
		("the same twin", order("${n1}-safe", "${n1}-safe"), Same),
		("a twin in 2 tag forms", order("${m1}-safe", "${m1_iso}-safe"), Same),
		# Q277a-2 (a): 2 twins have the order of their plain nightlies
		("2 twins: older, newer", order("${n2}-safe", "${n1}-safe"), Before),
		("2 twins: newer, older", order("${n1}-safe", "${n2}-safe"), After),
		("2 twins, the same day: by the sha text", order("nightly-2026-10-14-1111111-safe", "nightly-2026-10-14-2222222-safe"), Before),
		("2 twins, month name form against ISO form of another day", order("${m1}-safe", "${n1}-safe"), Before),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	same = [
		("same_id: twin, plain", Pin.same_id("${n1}-safe", n1), Bool.False),
		("same_id: a twin in 2 tag forms", Pin.same_id("${m1}-safe", "${m1_iso}-safe"), Bool.True),
		("same_id: a twin and the plain of the other form", Pin.same_id("${m1}-safe", m1_iso), Bool.False),
	]
	bad_same = same.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	dbg bad_same
	bad == [] and bad_same == []
}

# A4, A6 (R-CV1, R-CV2, R-CV3, R-DI3, R-IK9): the GitHub list of `roc-lang/nightlies` for one host. Each `-safe` tag is the row of the twin id, with the asset that ends with `-safe.tar.gz`
# (`-safe.zip` for Windows). The plain tag has the asset with no `-safe`. A twin is never the row of its plain id and the reverse. The twin tag has its own `published_at`. A twin with no plain row, and a plain row with
# no twin, are as they are. The ids are in the list as the tags (the order of the rows is not tested here).
expect {
	ds = "2026-10-21-5349569"
	x = "nightly-${ds}"
	view = |host, pages| match Nightlies.releases({ host, pages }) {
		Ok(list) => list.map(|r| (r.id, r.asset.map_ok(|a| a.name))).sort_with(|(a, _), (b, _)| Text.compare(a, b))
		Err(_) => [("bad page", Err(NoAsset))]
	}
	both = page([
		release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_x86_64", ds)), good(safe_tgz("linux_arm64", ds))] }),
		release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(plain_tgz("linux_x86_64", ds)), good(plain_tgz("linux_arm64", ds))] }),
	])
	win = page([
		release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_zip("windows_x86_64", ds)), good(safe_tgz("linux_x86_64", ds))] }),
		release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good("roc_nightly-windows_x86_64-${ds}.zip")] }),
	])
	only_twin = page([release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_x86_64", ds))] })])
	only_plain = page([release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(plain_tgz("linux_x86_64", ds))] })])
	# a twin release with 2 assets of the host that fit (R-CV2: exactly one)
	two_safe = page([release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_x86_64", ds)), good(safe_tgz("linux_x86_64", "2026-10-21-aaaaaaa"))] })])
	# a twin release that has only the plain asset name, and a twin release with no asset of the host
	twin_plain_name = page([release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(plain_tgz("linux_x86_64", ds))] })])
	twin_no_host = page([release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_arm64", ds))] })])
	# a plain release with the plain and the twin asset of the host: the plain asset is the one (the guard of 269a4 stays); a plain release with the twin asset only has no asset
	plain_with_safe = page([release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(safe_tgz("linux_x86_64", ds)), good(plain_tgz("linux_x86_64", ds))] })])
	plain_only_safe = page([release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(safe_tgz("linux_x86_64", ds))] })])
	# a twin in the month name form of the tag (Q277-15 (a))
	month = page([release({ tag: "nightly-2026-July-31-123c5d7-safe", published: "2026-07-31T10:00:10Z", assets: [good(safe_tgz("linux_x86_64", "2026-07-31-123c5d7"))] })])
	# a draft and a prerelease twin are skipped as a plain one is (R-DI3)
	draft = page(["{\"id\":1,\"tag_name\":\"${x}-safe\",\"draft\":true,\"prerelease\":false,\"published_at\":null,\"assets\":[]}"])
	# a tag with 2 suffixes is no release
	double = page([release({ tag: "${x}-safe-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_x86_64", ds))] })])
	rows = [
		("2 ids, 2 assets (linux x64)", view(LinuxX64, [both]), [(x, Ok(plain_tgz("linux_x86_64", ds))), ("${x}-safe", Ok(safe_tgz("linux_x86_64", ds)))]),
		("2 ids, 2 assets (linux arm64)", view(LinuxArm64, [both]), [(x, Ok(plain_tgz("linux_arm64", ds))), ("${x}-safe", Ok(safe_tgz("linux_arm64", ds)))]),
		("windows: the twin asset is -safe.zip", view(WindowsX64, [win]), [(x, Ok("roc_nightly-windows_x86_64-${ds}.zip")), ("${x}-safe", Ok(safe_zip("windows_x86_64", ds)))]),
		("windows arm64: no asset for the twin (F2)", view(WindowsArm64, [win]), [(x, Err(NoAsset)), ("${x}-safe", Err(NoAsset))]),
		("a twin with no plain row", view(LinuxX64, [only_twin]), [("${x}-safe", Ok(safe_tgz("linux_x86_64", ds)))]),
		("a plain row with no twin", view(LinuxX64, [only_plain]), [(x, Ok(plain_tgz("linux_x86_64", ds)))]),
		("a twin with 2 assets of the host is no candidate", view(LinuxX64, [two_safe]), [("${x}-safe", Err(Several(2)))]),
		("a twin with a plain asset name has no asset", view(LinuxX64, [twin_plain_name]), [("${x}-safe", Err(NoAsset))]),
		("a twin with no asset of the host", view(LinuxX64, [twin_no_host]), [("${x}-safe", Err(NoAsset))]),
		("a plain release takes the plain asset, not the twin one (guard)", view(LinuxX64, [plain_with_safe]), [(x, Ok(plain_tgz("linux_x86_64", ds)))]),
		("a plain release with the twin asset only has no asset (guard)", view(LinuxX64, [plain_only_safe]), [(x, Err(NoAsset))]),
		("a twin in the month name form", view(LinuxX64, [month]), [("nightly-2026-July-31-123c5d7-safe", Ok(safe_tgz("linux_x86_64", "2026-07-31-123c5d7")))]),
		("a draft twin is skipped", view(LinuxX64, [draft]), []),
		("a tag with 2 suffixes is skipped", view(LinuxX64, [double]), []),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A4, A6 (R-CV3, R-CV4): the sha256 of a twin is the digest of its own asset, never the digest of the plain one. 2 rows with 2 digests keep them apart. A twin with no digest has `Err(None)` (R-CV4: the install
# stops with exit 16) while its plain row has one.
expect {
	ds = "2026-10-21-5349569"
	x = "nightly-${ds}"
	other = "fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210"
	text = page([
		release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [asset({ name: safe_tgz("linux_x86_64", ds), size: 99, digest: "\"sha256:${other}\"" })] }),
		release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(plain_tgz("linux_x86_64", ds))] }),
	])
	no_digest = page([
		release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [asset({ name: safe_tgz("linux_x86_64", ds), size: 99, digest: "" })] }),
		release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(plain_tgz("linux_x86_64", ds))] }),
	])
	sha = |pages, id| match Nightlies.releases({ host: LinuxX64, pages }) {
		Ok(list) => list.keep_if(|r| r.id == id).map(|r| r.asset.map_ok(|a| (a.size, a.sha256)))
		Err(_) => []
	}
	rows = [
		("twin: its own digest and size", sha([text], "${x}-safe"), [Ok((99, Ok(other)))]),
		("plain: its own digest and size", sha([text], x), [Ok((22, Ok(hex64)))]),
		("twin with no digest", sha([no_digest], "${x}-safe"), [Ok((99, Err(None)))]),
		("plain next to a twin with no digest", sha([no_digest], x), [Ok((22, Ok(hex64)))]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A4, A8 (Q647, R-CV1, R-CV2): the answer of `GET /repos/roc-lang/nightlies/releases/tags/<tag>` for a NAMED twin has the twin asset. The answer of another tag is not the named release: the answer
# of the plain tag for the name `X-safe`, and the reverse, are `BadAnswer` (M2). The repo of a twin is `roc-lang/nightlies` (U3). A release twin text has no source (Q277-17 (a)).
expect {
	ds = "2026-10-21-5349569"
	x = "nightly-${ds}"
	twin_body = release({ tag: "${x}-safe", published: "2026-10-21T15:01:16Z", assets: [good(safe_tgz("linux_x86_64", ds)), good(safe_zip("windows_x86_64", ds))] })
	plain_body = release({ tag: x, published: "2026-10-21T15:01:06Z", assets: [good(plain_tgz("linux_x86_64", ds))] })
	twin_row = Ok({ id: "${x}-safe", published_at: at("2026-10-21T15:01:16Z"), asset: Ok({ name: safe_tgz("linux_x86_64", ds), url: "http://127.0.0.1:1/dl/x/${safe_tgz("linux_x86_64", ds)}", size: 22, sha256: Ok(hex64) }) })
	rows = [
		("a named twin, by its tag", Nightlies.tag_release({ host: LinuxX64, id: "${x}-safe", body: twin_body }), twin_row),
		("a named twin on windows arm64: no asset", Nightlies.tag_release({ host: WindowsArm64, id: "${x}-safe", body: twin_body }), Ok({ id: "${x}-safe", published_at: at("2026-10-21T15:01:16Z"), asset: Err(NoAsset) })),
		("the answer of the plain tag for the twin name", Nightlies.tag_release({ host: LinuxX64, id: "${x}-safe", body: plain_body }), Err(BadAnswer)),
		("the answer of the twin tag for the plain name", Nightlies.tag_release({ host: LinuxX64, id: x, body: twin_body }), Err(BadAnswer)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	repos = [
		("repo_of a twin", Nightlies.repo_of("${x}-safe"), Ok("roc-lang/nightlies")),
		("repo_of a twin, month name form", Nightlies.repo_of("${m1}-safe"), Ok("roc-lang/nightlies")),
		("repo_of a release twin text", Nightlies.repo_of("0.1.0-safe"), Err(NoSource)),
		("repo_of X-safe-safe", Nightlies.repo_of("${x}-safe-safe"), Err(NoSource)),
	]
	bad_repos = repos.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	dbg bad_repos
	bad == [] and bad_repos == []
}

# A10 (R-SC10, R-SC11, R-CV1, Q277-10 (a)): the argument of `tln roc ...` with X and X-safe installed. A prefix matches plain ids only. The exact id X stays exact although it is a prefix of X-safe.
# The full twin id is exact, in the 2 tag forms. A part of the twin id (`...-s`, `...-safe` cut) is no match. With only the twin installed, a date prefix matches nothing (a twin needs its full id).
expect {
	x = n1
	t = "${n1}-safe"
	pick = |named, text| Nightlies.pick({ text, named, auto: [], base: Err(None) })
	both = [n2, x, t]
	rows = [
		("a date prefix: the plain id only (M6)", pick(both, "nightly-2026-10-14"), Ok(x)),
		("the exact plain id", pick(both, x), Ok(x)),
		("the exact twin id", pick(both, t), Ok(t)),
		("a prefix up to the dash before safe", pick(both, "${x}-"), Err(NoMatch("${x}-"))),
		("a part of the twin suffix", pick(both, "${x}-s"), Err(NoMatch("${x}-s"))),
		("a part of the twin suffix, longer", pick(both, "${x}-saf"), Err(NoMatch("${x}-saf"))),
		("only the twin installed: a date prefix matches nothing", pick([t], "nightly-2026-10-14"), Err(NoMatch("nightly-2026-10-14"))),
		("only the twin installed: the full twin id", pick([t], t), Ok(t)),
		("only the twin installed: the plain id is not the twin", pick([t], x), Err(NoMatch(x))),
		("a twin in the other tag form (R-CV1)", pick(["${m1_iso}-safe"], "${m1}-safe"), Ok("${m1_iso}-safe")),
		("a plain id in the other tag form, twin installed too", pick([m1_iso, "${m1_iso}-safe"], m1), Ok(m1_iso)),
		("2 plain ids with one prefix stay ambiguous, the twins do not count", pick([n2, "${n2}-safe", "nightly-2026-10-09-91fa0c2"], "nightly-2026-10-09"), Err(Ambiguous({ text: "nightly-2026-10-09", ids: [n2, "nightly-2026-10-09-91fa0c2"] }))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A11 (F4, Q650 D11, Q277-11 (a), R-TF5, R-EC19): a header pin `X-safe` is exit 19 with file and line. One text that names the setting (a TW24 proposal). A plain pin is as before.
# A twin of a release (`0.1.0-safe`, Q277-17 (a)) is exit 19 too, with the text of a pin that is not a full id (it has no -safe build to name).
expect {
	cli_url = "https://github.com/roc-lang/basic-cli/releases/download/0.25.0/895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw.tar.zst"
	with_pin = |pin| "app [main!] {\n\tpf: platform \"${cli_url}\",\n\troc: \"${pin}\",\n}\n\nmain! = |_args| Ok({})\n"
	shown = |pin| match Locked.read({ path: "/p/main.roc", text: with_pin(pin) }) {
		Ok(locked) => match locked.roc {
			Ok(id) => "pin ${id}"
			Err(NoPin) => "no pin"
		}
		Err(fail) => "${fail.kind.code().to_str()} ${fail.message}"
	}
	refused = |pin, plain| "19 /p/main.roc:3: the roc pin ${pin} names a -safe build, and roc reads only the plain id. Pin ${plain}. To run the -safe build, set safe-roc = true in config.toml."
	rows = [
		("a plain nightly pin, as before", shown(n1), "pin ${n1}"),
		("a twin pin", shown("${n1}-safe"), refused("${n1}-safe", n1)),
		("a twin pin, month name form", shown("${m1}-safe"), refused("${m1}-safe", m1)),
		("a release twin text", shown("0.1.0-safe"), "19 /p/main.roc:3: the roc pin 0.1.0-safe is not a full compiler id"),
		("X-safe-safe", shown("${n1}-safe-safe"), "19 /p/main.roc:3: the roc pin ${n1}-safe-safe is not a full compiler id"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A11 (Q277-11 (a), R-SO5, R-SC12): `.roc-version` with a twin id is exit 19 with one text that names the setting (a TW24 proposal). `ROC_TOOLCHAIN=X-safe` is a name (rank 2): it is accepted (the frozen
# rows of 269a4 are revived with the new rule). `X-safe-safe` and a release twin text are not names: exit 2 with the text of a name that is not a full id.
expect {
	shown_file = |r| match r {
		Ok(Ok(id)) => "id ${id}"
		Ok(Err(Empty)) => "empty"
		Err(fail) => "${fail.kind.code().to_str()} ${fail.message}"
	}
	shown_env = |r| match r {
		Ok(Ok(id)) => "id ${id}"
		Ok(Err(Unset)) => "unset"
		Err(fail) => "${fail.kind.code().to_str()} ${fail.message}"
	}
	version = |text| shown_file(Compiler.version_file({ path: "/p/.roc-version", text }))
	toolchain = |text| shown_env(Compiler.toolchain_of([("PATH", "/bin"), ("ROC_TOOLCHAIN", text)]))
	refused_file = |id, plain| "19 /p/.roc-version: .roc-version names the -safe build ${id}, and roc reads only the plain id. Use ${plain}. To run the -safe build, set safe-roc = true in config.toml."
	not_name = |text| "2 ROC_TOOLCHAIN is not a full compiler id: ${text}"
	rows = [
		("version file: a plain nightly, as before", version("${n1}\n"), "id ${n1}"),
		("version file: a twin", version("${n1}-safe\n"), refused_file("${n1}-safe", n1)),
		("version file: a twin with blanks around", version("  ${n1}-safe  \r\n"), refused_file("${n1}-safe", n1)),
		("version file: a release twin text", version("0.1.0-safe\n"), "19 /p/.roc-version: .roc-version is not a full compiler id: 0.1.0-safe"),
		("ROC_TOOLCHAIN: a plain nightly, as before", toolchain(n1), "id ${n1}"),
		("ROC_TOOLCHAIN: a twin is a name", toolchain("${n1}-safe"), "id ${n1}-safe"),
		("ROC_TOOLCHAIN: a twin, month name form", toolchain("${m1}-safe"), "id ${m1}-safe"),
		("ROC_TOOLCHAIN: X-safe-safe", toolchain("${n1}-safe-safe"), not_name("${n1}-safe-safe")),
		("ROC_TOOLCHAIN: a release twin text", toolchain("0.1.0-safe"), not_name("0.1.0-safe")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A11 (Q277-11 (a), R-TF8, R-EC19): `[toolchain] roc` of `talon.toml` with a twin id, in the forms `=` and `>=`, is exit 19 with file, line and key, and one text that names the setting (a TW24 proposal).
# The text has no "A newer tln may know this value" line: a newer tln would not read a twin there either.
expect {
	read = |text| match Intent.read({ path: "/p/talon.toml", text, role: Standalone }) {
		Ok(_) => "no failure"
		Err(e) => e.line()
	}
	roc = |value| "[toolchain]\nroc = \"${value}\"\n"
	refused = |value, plain| "tln: error[input]: /p/talon.toml:2: toolchain.roc: '${value}' names a -safe build, and roc reads only the plain id. Use ${plain}. To run the -safe build, set safe-roc = true in config.toml."
	rows = [
		("= a twin", read(roc("=${n1}-safe")), refused("=${n1}-safe", n1)),
		(">= a twin", read(roc(">=${n1}-safe")), refused(">=${n1}-safe", n1)),
		("= a twin, month name form", read(roc("=${m1}-safe")), refused("=${m1}-safe", m1)),
		("= a plain nightly is a range, as before", read(roc("=${n1}")), "no failure"),
		(">= a plain nightly is a range, as before", read(roc(">=${n1}")), "no failure"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# G2 (M2; rules: Q277a-2, Q648, R-NS1): 2 twins of the same day are ordered by the `published_at` of their rows, and the rows of a twin list are keyed by the twin id. The sha texts say the reverse order,
# so a `Pin.order` that does not read the twin rows as the times of the plain ids gives `Before`.
expect {
	a = "nightly-2026-10-14-1111111-safe"
	b = "nightly-2026-10-14-2222222-safe"
	times = [{ id: a, published_at: 2000 }, { id: b, published_at: 1000 }]
	got = [Pin.order({ a, b, times }), Pin.order({ a: b, b: a, times })]
	got == [After, Before]
}

# G3 (M3; rules: U6, A1, R-NS5): `*` never admits a twin (a twin is a named choice). A plain nightly is admitted.
expect {
	got = [Pin.admits({ req: Any, id: "${n1}-safe", times: [] }), Pin.admits({ req: Any, id: n1, times: [] })]
	got == [Bool.False, Bool.True]
}

# Section 4, row A5: the rows of `GET /v1/toolchains`. The tag, the asset name, the size and the sha256 are in the shape of the live registry.
row_of = |tag, target, asset_name, sha256, log_index| { tag, target, asset_name, sha256, size: 22, published_at: 1791817200000, log_index }

plain_hex = "1111111111111111111111111111111111111111111111111111111111111111"

twin_hex = "2222222222222222222222222222222222222222222222222222222222222222"

plain_row = row_of(n1, "linux_x86_64", plain_tgz("linux_x86_64", "2026-10-14-38a3029"), plain_hex, 10)

twin_row = row_of("${n1}-safe", "linux_x86_64", safe_tgz("linux_x86_64", "2026-10-14-38a3029"), twin_hex, 11)

# A5 (R-CV1, R-CV2, R-CV3, U3): a registry row with the tag `X-safe` is the row of the twin, with its own asset, sha256 and URL. The row of `X` keeps its own.
expect {
	got = Nightlies.from_rows({ host: LinuxX64, rows: [twin_row, plain_row] }).map(|r| (r.id, r.asset.map_ok(|a| (a.name, a.sha256, a.url))))
	url = |tag, name| "https://github.com/roc-lang/nightlies/releases/download/${tag}/${name}"
	got.len() == 2
		and got.contains((n1, Ok((plain_row.asset_name, Ok(plain_hex), url(n1, plain_row.asset_name)))))
		and got.contains(("${n1}-safe", Ok((twin_row.asset_name, Ok(twin_hex), url("${n1}-safe", twin_row.asset_name)))))
}

# A5 (R-CV2): "not listed" is per id. A twin with no plain row, a plain row with no twin, and a twin of another target.
expect {
	ids = |rows| Nightlies.from_rows({ host: LinuxX64, rows }).map(|r| r.id)
	ids([twin_row]) == ["${n1}-safe"] and ids([plain_row]) == [n1] and ids([{ ..twin_row, target: "linux_arm64" }]) == []
}

# A5, A6 (R-CV2, F19): a twin takes only a `-safe` asset, and a plain id never takes one, as in the GitHub list.
expect {
	assets = |rows| Nightlies.from_rows({ host: LinuxX64, rows }).map(|r| r.asset.map_ok(|a| a.name))
	assets([{ ..twin_row, asset_name: plain_row.asset_name }]) == [Err(NoAsset)] and assets([{ ..plain_row, asset_name: twin_row.asset_name }]) == [Err(NoAsset)]
}

# A5 (R-CV1, Q277-15, Q277-17): a `-safe` text that is no twin of a nightly gives no row.
expect {
	tags = ["${n1}-safe-safe", "nightly-2026-10-14-safe", "0.1.0-safe", "-safe"]
	Nightlies.from_rows({ host: LinuxX64, rows: tags.map(|tag| { ..twin_row, tag }) }) == []
}

# A7 (R-CV6): two rows of one twin with another sha256 are one change of the twin tag. A plain row and a twin row never conflict.
expect {
	later = { ..twin_row, sha256: plain_hex, log_index: 12 }
	pin = |sha256| { tag: "${n1}-safe", target: "linux_x86_64", sha256, source: Registry }
	Nightlies.row_changes({ host: LinuxX64, rows: [plain_row, twin_row] }) == [] and Nightlies.row_changes({ host: LinuxX64, rows: [plain_row, twin_row, later] }) == [{ first: pin(twin_hex), now: pin(plain_hex) }]
}
