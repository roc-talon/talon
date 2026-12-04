import lib.Clock
import lib.Fail
import lib.Nightlies

import "../fixtures/releases/list-page1.json" as real_list : Str
import "../fixtures/releases/tag-0.1.0.json" as tag_010 : Str
import "../fixtures/releases/tag-0.1.0-RC2.json" as tag_rc2 : Str
import "../fixtures/releases/tag-0.1.0_RC1.json" as tag_rc1 : Str
import "../fixtures/releases/tag-nightly-2026-11-30-67e986d.json" as tag_n1130 : Str

ReleasesTest :: [].{}

# Slice 269b (docs/slices/269b-release-list-install.md), B1, B5 to B8 (pure parts). Design Q647, Q648, Q650 D3 and D8, Q651 (D), RQ9 (a), RQ10 (N3), RQ22 (a), R-CV2, R-CV3, R-CV4, R-DI3.
# The final rule ids of Q647 to Q651 are not written in DESIGN-CLI.md yet: each row names the decision.
# The functions do not exist yet (red on purpose: this module is the only import of the driver l0-10.roc, so no other l0 file is red). Signatures: research/slice-269b/Signatures.roc.txt.
#
# Fixtures (TW14): the real answers of GitHub, read only with `gh api` on 2026-12-02, not changed:
#   tests/fixtures/releases/list-page1.json      GET /repos/roc-lang/roc/releases?per_page=100 (all 8 releases, one page)
#   tests/fixtures/releases/tag-0.1.0.json       GET /repos/roc-lang/roc/releases/tags/0.1.0 (10 assets, each with a digest)
#   tests/fixtures/releases/tag-0.1.0-RC2.json   GET /repos/roc-lang/roc/releases/tags/0.1.0-RC2 (prerelease)
#   tests/fixtures/releases/tag-0.1.0_RC1.json   GET /repos/roc-lang/roc/releases/tags/0.1.0_RC1 (prerelease, not semver)
#   tests/fixtures/releases/tag-nightly-2026-11-30-67e986d.json   GET /repos/roc-lang/nightlies/releases/tags/nightly-2026-11-30-67e986d (the live case of 2026-12-01)
# The expected values are from research/roc-0.1.0/RELEASE.md sections 1 and 2 (the same values), not from the code.

at : Str -> U64
at = |text| Clock.parse_utc(text) ?? 0

hex64 = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

## One asset of a made-up answer. `digest` is the JSON text of the field, or the empty text for no field.
asset : { name : Str, digest : Str } -> Str
asset = |a| {
	digest = if (a.digest == "") "" else ",\"digest\":${a.digest}"
	"{\"id\":9,\"name\":\"${a.name}\",\"size\":1000${digest},\"content_type\":\"application/x-gtar\",\"browser_download_url\":\"https://github.com/roc-lang/roc/releases/download/x/${a.name}\"}"
}

ok_asset : Str -> Str
ok_asset = |name| asset({ name, digest: "\"sha256:${hex64}\"" })

## One release of a made-up answer. `published` is a time or `null`.
release : { tag : Str, draft : Bool, pre : Bool, published : Str, assets : List(Str) } -> Str
release = |r| {
	published = if (r.published == "null") "null" else "\"${r.published}\""
	"{\"id\":1,\"tag_name\":\"${r.tag}\",\"name\":\"${r.tag}\",\"draft\":${if (r.draft) "true" else "false"},\"prerelease\":${if (r.pre) "true" else "false"},\"published_at\":${published},\"assets\":[${Str.join_with(r.assets, ",")}]}"
}

plain : Str, Str, List(Str) -> Str
plain = |tag, published, assets| release({ tag, draft: Bool.False, pre: Bool.False, published, assets })

page : List(Str) -> Str
page = |releases| "[${Str.join_with(releases, ",")}]"

dl : Str, Str -> Str
dl = |tag, name| "https://github.com/roc-lang/roc/releases/download/${tag}/${name}"

## The release 0.1.0 as the list reader and the tag reader give it for a host: the values of RELEASE.md section 2.
real_010 : Nightlies.Host -> Nightlies.Release
real_010 = |host| {
	published_at = at("2026-11-30T02:25:48Z")
	one = |name, size, sha| { id: "0.1.0", published_at, asset: Ok({ name, url: dl("0.1.0", name), size, sha256: Ok(sha) }) }
	match host {
		LinuxX64 => one("roc-linux_x86_64-0.1.0.tar.gz", 95016159, "40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd")
		LinuxArm64 => one("roc-linux_arm64-0.1.0.tar.gz", 91136016, "635c38a0128fdc77cfe4f225ecd2e213e24f04fe65e3ccbafea5ca20e041d01f")
		MacosApple => one("roc-macos_apple_silicon-0.1.0.tar.gz", 92613033, "6143ed7eb2b5bebaefa6c4b48f97dede0e97644d4fde076b6258076cbecfc504")
		MacosX64 => one("roc-macos_x86_64-0.1.0.tar.gz", 98143815, "12ac24a0eea147134d74b060746388e7f1981db996c2fbeb47c21f2fafd9ca45")
		WindowsX64 => one("roc-windows_x86_64-0.1.0.zip", 92938776, "32ec57fc3a22303877043b6e0a8a45d10700624abb8ff3ddee180cb176d259ae")
		# X4: no `windows_arm64` asset. The release stays in the list, with no asset for the host (R-CV2).
		WindowsArm64 => { id: "0.1.0", published_at, asset: Err(NoAsset) }
	}
}

hosts : List(Nightlies.Host)
hosts = [LinuxX64, LinuxArm64, MacosApple, MacosX64, WindowsX64, WindowsArm64]

# B1 (R-CV2, R-DI3, D-ASSET, X1 to X7): the real list of `roc-lang/roc`. Only `0.1.0` is a release of the line: `0.1.0-RC2` and `0.1.0_RC1` (prerelease), `alpha4-rolling`, `alpha3-rolling`
# (the old Rust tags, not `X.Y.Z`), `0.0.0-alpha2-rolling`, `0.0.0-alpha1` (not marked prerelease, but the tag has a pre part, so it is no `X.Y.Z`: Q650 D3, a prerelease is never in a list
# of candidates) and `nightly` (prerelease, the 2021 tag) are skipped, and none of them is a bad page. The asset of a host is the asset whose name is EQUAL to `roc-<target>-0.1.0.tar.gz`
# (`.zip` for Windows). `roc-source-*` and `*.wasm.zst` are never an asset of a host. The sha256 is the digest. `published_at` is the GitHub value (X7: not `created_at`).
expect {
	rows = hosts.map(|host| (Nightlies.target(host), Nightlies.stable_releases({ host, pages: [real_list] }), Ok([real_010(host)])))
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(target, got, _)| (target, got))
	dbg bad
	bad == []
}

# B1, RQ9 (a): the answer of `GET /repos/roc-lang/roc/releases/tags/<tag>` for a NAMED full id gives the same release as the list. A prerelease is read by its tag, so a named `0.1.0-RC2`
# can be installed (Q650 D3: it can be named), with the asset `roc-<target>-0.1.0-RC2.tar.gz` (the same equality rule). An answer of another tag is not the named release.
# A named nightly is read by its tag from `roc-lang/nightlies` with the asset rule of R-CV2 (`roc_nightly-<target>-`).
expect {
	rc2_at = at("2026-11-25T22:04:29Z")
	rc2 = |name, size, sha| Ok({ id: "0.1.0-RC2", published_at: rc2_at, asset: Ok({ name, url: dl("0.1.0-RC2", name), size, sha256: Ok(sha) }) })
	n1130 = "nightly-2026-11-30-67e986d"
	n_name = "roc_nightly-linux_x86_64-2026-11-30-67e986d.tar.gz"
	n_want = Ok({ id: n1130, published_at: at("2026-11-30T22:42:36Z"), asset: Ok({ name: n_name, url: "https://github.com/roc-lang/nightlies/releases/download/${n1130}/${n_name}", size: 92502668, sha256: Ok("ff7f389c0875ad9bea66547f98036c2953f980f67e5ec0d456184a8d1cdfad28") }) })
	tag_rows = hosts.map(|host| ("0.1.0 on ${Nightlies.target(host)}", Nightlies.tag_release({ host, id: "0.1.0", body: tag_010 }), Ok(real_010(host))))
	rows = tag_rows.concat([
		("0.1.0-RC2, linux x64", Nightlies.tag_release({ host: LinuxX64, id: "0.1.0-RC2", body: tag_rc2 }), rc2("roc-linux_x86_64-0.1.0-RC2.tar.gz", 95016291, "12a1b5f2c5b02ad87c8ad2afecf5af2c195baf5b004492bddd40bd5398f8f3bb")),
		("0.1.0-RC2, windows x64", Nightlies.tag_release({ host: WindowsX64, id: "0.1.0-RC2", body: tag_rc2 }), rc2("roc-windows_x86_64-0.1.0-RC2.zip", 92939947, "ee65c2c87aafc1a1f1d7b9263ff5e123f17dbf2398b09b80c4d7d0ad116c7a61")),
		("the answer of 0.1.0 for the name 0.1.0-RC2", Nightlies.tag_release({ host: LinuxX64, id: "0.1.0-RC2", body: tag_010 }), Err(BadAnswer)),
		("the answer of 0.1.0_RC1 for the name 0.1.0", Nightlies.tag_release({ host: LinuxX64, id: "0.1.0", body: tag_rc1 }), Err(BadAnswer)),
		("not a JSON object", Nightlies.tag_release({ host: LinuxX64, id: "0.1.0", body: "[${tag_010}]" }), Err(BadAnswer)),
		("the 404 body of GitHub", Nightlies.tag_release({ host: LinuxX64, id: "0.1.0", body: "{\"message\":\"Not Found\",\"status\":\"404\"}" }), Err(BadAnswer)),
		("a named nightly, by its tag (Q647, ri7)", Nightlies.tag_release({ host: LinuxX64, id: n1130, body: tag_n1130 }), n_want),
		("a named nightly on windows arm64: no asset", Nightlies.tag_release({ host: WindowsArm64, id: n1130, body: tag_n1130 }), Ok({ id: n1130, published_at: at("2026-11-30T22:42:36Z"), asset: Err(NoAsset) })),
	])
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad
	bad == []
}

# B1 (R-CV2, R-CV4, R-DI3, D-ASSET): made-up rows of the list (one page). The asset rule is equality, not a prefix (mutant M1): `roc-linux_x86_64-0.2.0-debug.tar.gz` and
# `roc-linux_x86_64-0.1.9.tar.gz` in the release 0.2.0 start with `roc-linux_x86_64-` and end with `.tar.gz`, and are not the asset. The asset of the other repo (`roc_nightly-...`), a source
# archive for the target `source`, a wasm file and a checksum file are never the asset. Two assets with the equal name: `Several(2)`, not a candidate. No digest, a null digest, another
# algorithm: `sha256` is `Err(None)` (R-CV4 stops the install with exit 16). A draft and a prerelease are skipped (R-DI3); so are a tag with a pre part, a build part, a `v`, a nightly tag in
# this repo, a tag that is not a version. A skipped release is never read further: a null `published_at` or no assets there is no bad page.
expect {
	skipped = [
		release({ tag: "0.6.0", draft: Bool.True, pre: Bool.False, published: "2026-11-01T00:00:00Z", assets: [ok_asset("roc-linux_x86_64-0.6.0.tar.gz")] }),
		release({ tag: "0.7.0", draft: Bool.False, pre: Bool.True, published: "2026-11-01T00:00:00Z", assets: [ok_asset("roc-linux_x86_64-0.7.0.tar.gz")] }),
		plain("0.8.0-rc1", "2026-11-01T00:00:00Z", [ok_asset("roc-linux_x86_64-0.8.0-rc1.tar.gz")]),
		plain("0.9.0+build", "2026-11-01T00:00:00Z", [ok_asset("roc-linux_x86_64-0.9.0+build.tar.gz")]),
		plain("v0.9.1", "2026-11-01T00:00:00Z", [ok_asset("roc-linux_x86_64-v0.9.1.tar.gz")]),
		plain("nightly-2026-11-30-67e986d", "2026-11-30T22:42:36Z", [ok_asset("roc_nightly-linux_x86_64-2026-11-30-67e986d.tar.gz")]),
		plain("alpha5-rolling", "null", []),
		release({ tag: "0.9.2", draft: Bool.True, pre: Bool.False, published: "null", assets: [] }),
		release({ tag: "0.9.3-rc1", draft: Bool.False, pre: Bool.True, published: "null", assets: [] }),
	]
	kept = [
		plain(
			"0.2.0",
			"2026-11-02T00:00:00Z",
			[
				ok_asset("roc-linux_x86_64-0.2.0-debug.tar.gz"),
				ok_asset("roc-linux_x86_64-0.1.9.tar.gz"),
				ok_asset("roc_nightly-linux_x86_64-0.2.0.tar.gz"),
				ok_asset("roc-source-0.2.0.tar.gz"),
				ok_asset("roc-source-0.2.0.zip"),
				ok_asset("echo.wasm.zst"),
				ok_asset("roc-linux_x86_64-0.2.0.tar.gz.sha256"),
				ok_asset("roc-windows_x86_64-0.2.0.tar.gz"),
			],
		),
		plain("0.3.0", "2026-11-03T00:00:00Z", [ok_asset("roc-linux_x86_64-0.3.0.tar.gz"), ok_asset("roc-linux_x86_64-0.3.0.tar.gz")]),
		plain("0.4.0", "2026-11-04T00:00:00Z", [asset({ name: "roc-linux_x86_64-0.4.0.tar.gz", digest: "" }), asset({ name: "roc-macos_x86_64-0.4.0.tar.gz", digest: "null" }), asset({ name: "roc-linux_arm64-0.4.0.tar.gz", digest: "\"sha1:0123456789abcdef0123456789abcdef01234567\"" })]),
		plain("0.5.0", "2026-11-05T00:00:00Z", [ok_asset("roc-windows_arm64-0.5.0.zip"), ok_asset("roc-linux_x86_64-0.5.0.zip")]),
	]
	text = page(skipped.concat(kept))
	ids = |host| Nightlies.stable_releases({ host, pages: [text] }).map_ok(|list| list.map(|r| r.id))
	asset_of = |host, id| Nightlies.stable_releases({ host, pages: [text] }).map_ok(|list| list.keep_if(|r| r.id == id).map(|r| r.asset))
	no_sha = |name| Ok([Ok({ name, url: dl("x", name), size: 1000, sha256: Err(None) })])
	id_rows = [
		("the ids, linux x64: the skipped tags are not there, the others are in version order", ids(LinuxX64), Ok(["0.2.0", "0.3.0", "0.4.0", "0.5.0"])),
		("the same ids on windows arm64 (a release with no asset stays in the list)", ids(WindowsArm64), Ok(["0.2.0", "0.3.0", "0.4.0", "0.5.0"])),
	]
	rows = [
		("0.2.0 on linux x64: no name is equal (M1)", asset_of(LinuxX64, "0.2.0"), Ok([Err(NoAsset)])),
		("0.2.0 on windows x64: a .tar.gz is not the Windows asset", asset_of(WindowsX64, "0.2.0"), Ok([Err(NoAsset)])),
		("0.3.0 on linux x64: 2 equal names", asset_of(LinuxX64, "0.3.0"), Ok([Err(Several(2))])),
		("0.4.0 on linux x64: no digest field", asset_of(LinuxX64, "0.4.0"), no_sha("roc-linux_x86_64-0.4.0.tar.gz")),
		("0.4.0 on macos x64: a null digest", asset_of(MacosX64, "0.4.0"), no_sha("roc-macos_x86_64-0.4.0.tar.gz")),
		("0.4.0 on linux arm64: a sha1 digest", asset_of(LinuxArm64, "0.4.0"), no_sha("roc-linux_arm64-0.4.0.tar.gz")),
		("0.5.0 on windows arm64: a windows_arm64 asset is taken when it exists", asset_of(WindowsArm64, "0.5.0"), Ok([Ok({ name: "roc-windows_arm64-0.5.0.zip", url: dl("x", "roc-windows_arm64-0.5.0.zip"), size: 1000, sha256: Ok(hex64) })])),
		("0.5.0 on linux x64: a .zip is not the Linux asset", asset_of(LinuxX64, "0.5.0"), Ok([Err(NoAsset)])),
	]
	bad_ids = id_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad_ids
	dbg bad
	bad_ids == [] and bad == []
}

# B1, B2 (Q648, 269a2): the list of the line is in version order, the oldest first, never by date: 0.1.9 is published after 0.1.10 and 0.2.0 before both. 2 pages are one list.
# A page that is not a JSON array is `BadPage(n)` (the number of the page), as the reader of the nightlies.
expect {
	p1 = page([plain("0.1.10", "2026-12-10T00:00:00Z", [ok_asset("roc-linux_x86_64-0.1.10.tar.gz")]), plain("0.2.0", "2026-12-01T00:00:00Z", [ok_asset("roc-linux_x86_64-0.2.0.tar.gz")])])
	p2 = page([plain("0.1.9", "2026-12-20T00:00:00Z", [ok_asset("roc-linux_x86_64-0.1.9.tar.gz")]), plain("0.1.0", "2026-11-30T02:25:48Z", [ok_asset("roc-linux_x86_64-0.1.0.tar.gz")])])
	ids = |pages| Nightlies.stable_releases({ host: LinuxX64, pages }).map_ok(|list| list.map(|r| r.id))
	rows = [
		("2 pages, version order", ids([p1, p2]), Ok(["0.1.0", "0.1.9", "0.1.10", "0.2.0"])),
		("no page", ids([]), Ok([])),
		("an empty page", ids(["[]"]), Ok([])),
		("page 2 is not an array", ids([p1, "{\"message\":\"Bad credentials\"}"]), Err(BadPage(2))),
		("page 1 is not JSON", ids(["<html>", p2]), Err(BadPage(1))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad
	bad == []
}

# Q647, B7, B10 (R-CV1): the repo of a full id. A release and a prerelease of the release line: `roc-lang/roc`. A nightly in each tag form: `roc-lang/nightlies`.
# A text that is no full id of the 2 lines has no source: a git, link or copy build, a build part, `0.1.0_RC1`, `v0.1.0`, a prefix, the empty text.
expect {
	rows = [
		("0.1.0", Nightlies.repo_of("0.1.0"), Ok("roc-lang/roc")),
		("0.1.10", Nightlies.repo_of("0.1.10"), Ok("roc-lang/roc")),
		("0.1.0-RC2", Nightlies.repo_of("0.1.0-RC2"), Ok("roc-lang/roc")),
		("4096.0.0 (over the limits: named only, RQ22 (a))", Nightlies.repo_of("4096.0.0"), Ok("roc-lang/roc")),
		("a nightly", Nightlies.repo_of("nightly-2026-11-30-67e986d"), Ok("roc-lang/nightlies")),
		("a nightly, month name", Nightlies.repo_of("nightly-2026-July-31-123c5d7"), Ok("roc-lang/nightlies")),
		("git build", Nightlies.repo_of("git-0123abcd"), Err(NoSource)),
		("link build", Nightlies.repo_of("link-dev"), Err(NoSource)),
		("copy build", Nightlies.repo_of("copy-x"), Err(NoSource)),
		("build part", Nightlies.repo_of("0.1.0+x"), Err(NoSource)),
		("0.1.0_RC1", Nightlies.repo_of("0.1.0_RC1"), Err(NoSource)),
		("v0.1.0", Nightlies.repo_of("v0.1.0"), Err(NoSource)),
		("a prefix", Nightlies.repo_of("0.1"), Err(NoSource)),
		("a nightly prefix", Nightlies.repo_of("nightly-2026-11"), Err(NoSource)),
		("the empty text", Nightlies.repo_of(""), Err(NoSource)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad
	bad == []
}

# Q647, Q650 D9, B7 (TW24: the text of section 2 of the slice file): the note for a named compiler that the registry does not list. One line, with no line end. The page of the tag.
expect {
	Nightlies.not_in_log("0.1.0") == "note: 0.1.0 is not in the registry log: it comes from https://github.com/roc-lang/roc/releases/tag/0.1.0 and only its GitHub digest is checked."
		and Nightlies.not_in_log("0.1.0-RC2") == "note: 0.1.0-RC2 is not in the registry log: it comes from https://github.com/roc-lang/roc/releases/tag/0.1.0-RC2 and only its GitHub digest is checked."
		and Nightlies.not_in_log("nightly-2026-11-30-67e986d") == "note: nightly-2026-11-30-67e986d is not in the registry log: it comes from https://github.com/roc-lang/nightlies/releases/tag/nightly-2026-11-30-67e986d and only its GitHub digest is checked."
}

# Q647, Q651 (D), RQ10 (N3), Q650 D8, B5 to B8: where a NAMED full id comes from when a registry is set. `list` is `Read(tags)`: the tags of all rows of `GET /v1/toolchains` that this run read to
# its end (each target, before each filter), or `Unread(fail)`: the read failed (no answer, a 5xx, a bad body, offline with no kept list). `seen` is true when the tag is in the kept rows of an
# earlier read, or has a first-seen row with the source `registry` (Q651 (D)). `log` is `--snapshot log:N`.
#
# | Case | Result |
# | --- | --- |
# | Listed (also in the other tag form of a nightly, R-CV1) | `Listed`: the registry row only, never GitHub (B6; a failed hash or log check is exit 16) |
# | Read, not listed, seen before | exit 16 (kind Integrity): the registry no longer lists it (Q651 (D)) |
# | Read, not listed, `log:N` | exit 10 (kind NoTuple), the text names the snapshot (Q650 D8, R-AP19) |
# | Read, not listed | `Github(<repo>)`: the release line from `roc-lang/roc`, a nightly from `roc-lang/nightlies` (Q647) |
# | Unread | the failure of the read, unchanged (exit 15; never the path of `Github`, mutant M2) |
#
# The texts (TW24, proposals): `<id> was in the registry list before, and the registry no longer lists it. Talon does not take it from GitHub.` and
# `<id> is not in the registry log, so --snapshot log:<N> cannot select it. A compiler that the registry does not list has no log index.`
expect {
	n1130 = "nightly-2026-11-30-67e986d"
	tags = ["nightly-2026-10-12-2664a27", "nightly-2026-10-13-91fa0c2", n1130]
	unread = Fail.new(Network, "the registry https://registry.roc-talon.org (the built-in default) gave no answer: no DNS. Use --registry direct, or registry = \"direct\" in config.toml, to read GitHub in place of it.")
	source = |id, list, seen, log| Nightlies.named_source({ id, list, seen, log })
	gone = |id| Err(Fail.new(Integrity, "${id} was in the registry list before, and the registry no longer lists it. Talon does not take it from GitHub."))
	snap = |id, n| Err(Fail.new(NoTuple, "${id} is not in the registry log, so --snapshot log:${n} cannot select it. A compiler that the registry does not list has no log index."))
	rows = [
		("listed nightly", source(n1130, Read(tags), Bool.False, Err(None)), Ok(Listed)),
		("listed nightly, the month-name form (R-CV1)", source("nightly-2026-November-30-67e986d", Read(tags), Bool.False, Err(None)), Ok(Listed)),
		("listed nightly with log:N (the row filter of R-AP19 decides later, not this)", source(n1130, Read(tags), Bool.False, Ok(5)), Ok(Listed)),
		("listed release", source("0.1.0", Read(["0.1.0"]), Bool.False, Err(None)), Ok(Listed)),
		("listed, seen: still listed", source("0.1.0", Read(["0.1.0"]), Bool.True, Err(None)), Ok(Listed)),
		("not listed release: GitHub roc-lang/roc", source("0.1.0", Read(tags), Bool.False, Err(None)), Ok(Github("roc-lang/roc"))),
		("not listed prerelease: GitHub roc-lang/roc", source("0.1.0-RC2", Read(tags), Bool.False, Err(None)), Ok(Github("roc-lang/roc"))),
		("not listed nightly: GitHub roc-lang/nightlies (ri7)", source("nightly-2026-12-01-0abc123", Read(tags), Bool.False, Err(None)), Ok(Github("roc-lang/nightlies"))),
		("an empty list that was read is a list (no row of the tag)", source("0.1.0", Read([]), Bool.False, Err(None)), Ok(Github("roc-lang/roc"))),
		("not listed, seen before: exit 16", source("0.1.0", Read(tags), Bool.True, Err(None)), gone("0.1.0")),
		("not listed nightly, seen before: exit 16", source("nightly-2026-12-01-0abc123", Read(tags), Bool.True, Err(None)), gone("nightly-2026-12-01-0abc123")),
		("not listed with log:7: exit 10", source("0.1.0", Read(tags), Bool.False, Ok(7)), snap("0.1.0", "7")),
		("unread: the failure of the read (M2)", source("0.1.0", Unread(unread), Bool.False, Err(None)), Err(unread)),
		("unread nightly: the failure of the read", source(n1130, Unread(unread), Bool.False, Err(None)), Err(unread)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	code_rows : List((Try([Listed, Github(Str)], Fail), I32))
	code_rows = [(gone("x"), 16), (snap("x", "7"), 10), (Err(unread), 15)]
	codes = code_rows.keep_if(
		|(got, code)| match got {
			Err(f) => f.kind.code() != code
			Ok(_) => Bool.True
		},
	)
	dbg bad
	bad == [] and codes == []
}

# Q651 (E), Q650 D7 (c), RQ1 (a), RQ3 (a), RQ14 (a), B4 (slice 269b1, disputes D4 and round 2): does `@latest` or `roc update` in `direct` mode read the release list of
# `roc-lang/roc`? It follows the line of `default-roc`; with no default, the line of the installed compilers; with none, the release line.
#
# | `default` | `installed` | Result |
# | --- | --- | --- |
# | A release or a prerelease | any | read |
# | Another id (a nightly, a git build) | any | no read |
# | Unset | empty | read |
# | Unset | has an id of the release line | read |
# | Unset | only other ids | no read |
expect {
	rows = [
		("default release", { default: Ok("0.1.0"), installed: ["nightly-2026-10-09-258ab27"] }, Bool.True),
		("default prerelease", { default: Ok("0.1.0-RC2"), installed: [] }, Bool.True),
		("default nightly", { default: Ok("nightly-2026-10-09-258ab27"), installed: ["0.1.0"] }, Bool.False),
		("default git build", { default: Ok("git-0123abcd"), installed: [] }, Bool.False),
		("unset, nothing installed", { default: Err(Unset), installed: [] }, Bool.True),
		("unset, a release installed", { default: Err(Unset), installed: ["nightly-2026-10-09-258ab27", "0.1.0"] }, Bool.True),
		("unset, only other ids", { default: Err(Unset), installed: ["nightly-2026-10-09-258ab27", "git-0123abcd"] }, Bool.False),
	]
	bad = rows.keep_if(|(_, f, want)| Nightlies.reads_releases(f) != want).map(|(name, _, _)| name)
	dbg bad
	bad == []
}
