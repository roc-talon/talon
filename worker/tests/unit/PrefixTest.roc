import lib.ArchiveRead
import lib.Ingest
import lib.Problem
import lib.Reconcile
import lib.Webhook

import "fixtures/signals-0.8.0-main.roc" as signals_main : List(U8)

PrefixTest :: [].{}

# W0 tests of slice 273b (Design Q658 part 2, Q664; CLI R-DI4, R-DI5; Registry R-AP15, R-PU6): a file prefix before the hash is part of the package identity.
# The hash is the trailing run of base58 characters of the file name before `.tar.zst`. The prefix is the rest: empty, or its last character is not base58 (`engine-`, `roc_x_`, `a.b.`, `-`).
# Real data: roc-signals 0.8.0 (research/index-missing/fixtures/rel-signals-0.8.0.json): 3 package assets, `engine-<hE>`, `<hB>` (bare) and `signals-<hS>`.
# Plain calls and plain lists of texts, not a list of records or tuples (Roc nightly 2026-11-27 gave a wrong member in `roc test`).

h_engine = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h_bare = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h_sig = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

# t32: 32 characters (a hash, the floor). t31: 31 characters (not a hash). t_z1: the roc text of a hash with a leading zero byte (42 characters). From research/slice-273a/gen_vectors.py.
t32 = "22222222222222222222222222222222"

t31 = "2222222222222222222222222222222"

t_z1 = "QQDJPYyP6nNocYksRfv9W3qnQM8faJL8XgM6uJX178"

prefixes = ["engine-", "roc_x_", "a.b.", "-", "roc-blueprint-core-"]

base = "https://github.com/lukewilliamboswell/roc-signals/releases/download/0.8.0/"

form_base = "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/"

file_of = |prefix, hash| "${prefix}${hash}.tar.zst"

url_of = |prefix, hash| "${base}${file_of(prefix, hash)}"

ghr = |assets| { draft: Bool.False, prerelease: Bool.False, published_at: Ok(5000), assets }

# ---- parse_url (R-ID2, R-ID5, R-DI4, R-DI5, R-PU34 row 4, R-PU6, R-AP15) ----

# R-ID5, R-AP15, R-ID2, Design Q658: `<prefix><hash>.tar.zst` gives the hash with no prefix and the form that ends with the prefix. Each of `engine-`, `roc_x_`, `a.b.`, `-` is a prefix.
# The empty prefix is a guard (green now). Red now: `parse_url` cuts only `.tar.zst`, so the hash text is `engine-<hash>`, which is no hash.
expect {
	check = |prefix| match Ingest.parse_url(url_of(prefix, h_engine)) {
		Ok(t) => t.hash == h_engine and t.form == "${form_base}${prefix}" and t.tag == "0.8.0" and t.url == url_of(prefix, h_engine) and t.name == "lukewilliamboswell/roc-signals"
		Err(_) => Bool.False
	}
	prefixes.all(check) and check("")
}

# R-ID2, R-DI4, Design Q658: the bare asset and the prefixed asset of one release are 2 packages in 2 groups (so R-PU14 sees one label for each, no conflict).
# Red now: the prefixed URL is refused.
expect {
	bare = Ingest.parse_url(url_of("", h_bare))
	engine = Ingest.parse_url(url_of("engine-", h_engine))
	sig = Ingest.parse_url(url_of("signals-", h_sig))
	match (bare, engine, sig) {
		(Ok(b), Ok(e), Ok(s)) => [b.form, e.form, s.form] == [form_base, "${form_base}engine-", "${form_base}signals-"] and b.version == e.version and e.version == s.version
		_ => Bool.False
	}
}

# R-ID5, R-DI4, Design Q658: `zz<hash>.tar.zst` has NO prefix: its hash text is `zz<hash>`, and the hash rules decide. `zz` + t32 is 34 characters and a number under 2^256: a hash with the group of the bare form.
# `zz` + a 44-character hash is a number over 256 bits: not a hash, not a candidate. Both are guards (green now): a split that takes `zz` as a prefix breaks them.
expect {
	ok = match Ingest.parse_url(url_of("", "zz${t32}")) {
		Ok(t) => t.hash == "zz${t32}" and t.form == form_base
		Err(_) => Bool.False
	}
	long = url_of("", "zz${h_engine}")
	ok and Ingest.parse_url(long) == Err(Ingest.not_release_url(long))
}

# R-DI4, Q658 part 3, 273a: the floor of 32 characters and the padded text apply to the hash part, not to the file name. Red now: `engine-<t32>` is refused (the whole name is no base58 text).
expect {
	ok = Ingest.parse_url(url_of("engine-", t32)).map_ok(|t| t.hash) == Ok(t32)
	short = url_of("engine-", t31)
	padded = url_of("engine-", "1${t_z1}")
	p1 = Problem.new(NotACandidate, "the hash 1${t_z1} in the url has leading 1 characters that roc does not write; the text of this hash is ${t_z1}: ${padded}")
	ok and Ingest.parse_url(short) == Err(Ingest.not_release_url(short)) and Ingest.parse_url(padded) == Err(p1) and Ingest.parse_url(url_of("engine-", t_z1)).map_ok(|t| t.hash) == Ok(t_z1)
}

# R-DI4, R-DI5: no hash character before `.tar.zst` is no hash (NoHash): `engine-.tar.zst` and `-.tar.zst` are no candidate. The version run is searched in the whole URL, the prefix included:
# a prefix with a second `X.Y.Z` gives 2 versions, so no candidate. Guards (green now, and the version rule of roc-app-header 0.2.0 must stay).
expect {
	no_hash = |file| Ingest.parse_url("${base}${file}") == Err(Ingest.not_release_url("${base}${file}"))
	two = url_of("engine-1.2.3-", h_engine)
	no_hash("engine-.tar.zst") and no_hash("-.tar.zst") and no_hash(".tar.zst") and Ingest.parse_url(two) == Err(Ingest.not_release_url(two))
}

# R-DI4, Design Q664 (7), Q279-9: an asset name that a URL must percent-encode (space, `%`, `?`, `#`, non-ASCII) is not a package asset, and its URL is no candidate.
# Guards (green now: the name has no base58 only text). With the new split the trailing hash is valid, so the prefix check alone must refuse these.
expect {
	names = ["my engine-", "é-", "a%b-", "a?b-", "a#b-"]
	asset = names.all(|prefix| !Ingest.is_package_asset(file_of(prefix, h_engine)))
	url = names.all(|prefix| Ingest.parse_url(url_of(prefix, h_engine)) == Err(Ingest.not_release_url(url_of(prefix, h_engine))))
	asset and url
}

# ---- is_package_asset (R-PU6, R-DI4) ----

# R-DI4, R-PU6: a package asset is `<prefix><hash>.tar.zst` with a hash (trailing base58 run, 32 bytes, 32 characters at least). Red now: each prefixed name is false.
expect {
	yes = prefixes.all(|prefix| Ingest.is_package_asset(file_of(prefix, h_engine)))
	no = ["engine-.tar.zst", ".tar.zst", "engine-${t31}.tar.zst", "engine-${h_engine}.tar.zst.intoto.jsonl", "docs.tar.gz"].all(|name| !Ingest.is_package_asset(name))
	zz = Ingest.is_package_asset("zz${t32}.tar.zst") and !Ingest.is_package_asset("zz${h_engine}.tar.zst")
	yes and no and zz
}

# ---- package_assets (new, R-DI4, R-PU6, R-PU13) ----

engine_file = file_of("engine-", h_engine)

bare_file = file_of("", h_bare)

sig_file = file_of("signals-", h_sig)

# The asset names of the real release roc-signals 0.8.0 (rel-signals-0.8.0.json, in the order of GitHub).
real_assets = [
	"engine-AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU.tar.zst",
	"environment.mjs",
	"file-service.mjs",
	"G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA.tar.zst",
	"handoffs.mjs",
	"roc-signals-docs-0.8.0.zip",
	"roc-signals-examples-0.8.0.zip",
	"runtime.mjs",
	"signals-7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y.tar.zst",
	"signals.roc",
	"startup.mjs",
	"worker.mjs",
]

# R-DI4, Q658 part 2: at most one package asset for each prefix. The real release has 3 (2 prefixed, 1 bare), each its own package, in asset order. Red now: the stub crashes.
expect Ingest.package_assets(real_assets) == { chosen: [engine_file, bare_file, sig_file], many: [] }

# R-DI4, R-PU6, R-PU13: the bare and the prefixed asset of one release are 2 candidates; noise (`docs.tar.gz`, `.intoto.jsonl`, a percent-encode name) is ignored. Red now: the stub crashes.
expect {
	noise = ["docs.tar.gz", "${bare_file}.intoto.jsonl", "my engine-${h_sig}.tar.zst", "é-${h_sig}.tar.zst"]
	Ingest.package_assets(noise.concat([engine_file, bare_file])) == { chosen: [engine_file, bare_file], many: [] }
		and Ingest.package_assets([bare_file, engine_file]) == { chosen: [bare_file, engine_file], many: [] }
		and Ingest.package_assets(noise) == { chosen: [], many: [] }
}

# R-DI4, R-PU6, R-PU13: 2 assets of one prefix give no candidate of that prefix (`many` names the prefix for the warning); the other prefixes stay. 2 bare assets: the prefix is "".
# Red now: the stub crashes.
expect {
	two_engine = [engine_file, file_of("engine-", h_sig), bare_file]
	two_bare = [bare_file, file_of("", h_sig), engine_file]
	Ingest.package_assets(two_engine) == { chosen: [bare_file], many: ["engine-"] }
		and Ingest.package_assets(two_bare) == { chosen: [engine_file], many: [""] }
		and Ingest.package_assets([engine_file, file_of("engine-", h_sig)]) == { chosen: [], many: ["engine-"] }
}

# ---- candidate (R-PU6, R-DI4, R-AP68 row 8, R-AP75 row 12) ----

cand = |file, assets| match Ingest.parse_url("${base}${file}") {
	Ok(t) => Ingest.candidate(t, ghr(assets))
	Err(p) => Err(p)
}

# R-DI4, R-PU6, Q658 part 2: the bare and the prefixed asset of one release are 2 candidates in 2 groups: the candidate of each target is the one asset of ITS prefix. Red now: `many_package_assets`.
expect {
	both = [bare_file, engine_file]
	three = [engine_file, bare_file, sig_file]
	cand(engine_file, both) == Ok(5000)
		and cand(bare_file, both) == Ok(5000)
		and cand(engine_file, three) == Ok(5000)
		and cand(bare_file, three) == Ok(5000)
		and cand(sig_file, three) == Ok(5000)
}

# R-DI4, R-PU6: 2 assets of the prefix of the target: 422 `many_package_assets` with the count of THAT prefix. The other prefix is a candidate. Red now: the 2 prefixed names are no package assets.
expect {
	two_engine = [bare_file, engine_file, file_of("engine-", h_sig)]
	cand(engine_file, two_engine) == Err(Ingest.many_package_assets("0.8.0", "engine-", 2)) and cand(bare_file, two_engine) == Ok(5000)
}

# R-DI4, R-PU6: no asset of the prefix of the target is `no_package_asset`; one asset of that prefix with another hash is `other_asset`. Red now: `other_asset` for the first, `no_package_asset` for the second.
expect {
	cand(engine_file, [bare_file]) == Err(Ingest.no_package_asset("0.8.0", "engine-"))
		and cand(engine_file, [file_of("engine-", h_sig)]) == Err(Ingest.other_asset("0.8.0", file_of("engine-", h_sig)))
		and cand(bare_file, [file_of("signals-", h_sig)]) == Err(Ingest.no_package_asset("0.8.0", ""))
}

# R-DI4, Design Q664 (7): an asset with a percent-encode name is no package asset: it does not count as a second asset of its prefix. Guard (green now).
expect cand(bare_file, [bare_file, file_of("my engine-", h_engine), file_of("é-", h_bare)]) == Ok(5000)

# ---- plan (R-SG8 row 1, R-AP15, R-IK3): the leaf and the names hold the form with the prefix ----

# R-SG8 row 1, R-AP15, R-ID2: `leaf.grp` is the form with the prefix, the same text as the `names` value (kind 2) of `releases.form`. A dep with a prefixed group keeps its prefix in its `names` row.
# Red now: `parse_url` refuses the prefixed URL.
expect {
	dep_group = "github.com/lukewilliamboswell/roc-signals/releases/download/{v}/signals-"
	pkg = {
		hash: h_engine,
		kind: Package,
		exposed: [],
		platform_hash: Err(None),
		roc_pin: Err(None),
		size: 5,
		deps: [{ alias: "sig", hash: h_sig, group: dep_group, series: Ok("0.8"), version: Ok("0.8.0"), url: url_of("signals-", h_sig), is_platform: Bool.False }],
		target_names: [],
	}
	match Ingest.parse_url(url_of("engine-", h_engine)) {
		Ok(t) => {
			p = Ingest.plan({ target: t, repo: { id: 1, owner_id: 2, public: Bool.True }, artifact: pkg, published_at: 1, roc_version: Err(None), now_ms: 2 })
			in_names = |text| p.names.any(|n| n.kind == 2 and n.value == text.to_utf8())
			(p.leaf.grp == "${form_base}engine-") and in_names("${form_base}engine-") and in_names(dep_group)
		}
		Err(_) => Bool.False
	}
}

# ---- Webhook.release_step (R-PU13, R-PU6, R-DI4) ----

step = |assets| Webhook.release_step({ action: "published", full_name: "lukewilliamboswell/roc-signals", read: { tag: "0.8.0", release: ghr(assets) } })

# R-PU13, R-DI4, Q658 part 2: a final release with 2 or more candidates is `IndexMany(urls)` in asset order (one URL for each prefix with exactly one package asset); one candidate is `Index(url)`;
# 2 assets of every prefix are `TooMany` (no read again, R-PU13); 2 of one prefix and one bare: the bare one only; an asset with a percent-encode name is `NoAsset`.
# Red now: `TooMany` for the first 4, `NoAsset` for `Index(engine)`.
expect {
	u = |file| "${base}${file}"
	step([engine_file, bare_file, sig_file]) == IndexMany([u(engine_file), u(bare_file), u(sig_file)])
		and step(real_assets) == IndexMany([u(engine_file), u(bare_file), u(sig_file)])
		and step([bare_file, engine_file]) == IndexMany([u(bare_file), u(engine_file)])
		and step([engine_file]) == Index(u(engine_file))
		and step([engine_file, file_of("engine-", h_sig), bare_file]) == Index(u(bare_file))
		and step([engine_file, file_of("engine-", h_sig)]) == TooMany
		and step([file_of("my engine-", h_sig)]) == NoAsset
}

# ---- Reconcile.list_work (R-PU23, R-PU6, R-PU17, R-PU19, R-DI4): candidates, and the clear of a row ----

row = |log_index, tag, hash, withdrawn| { log_index, tag, hash, form: form_base, url: "${base}${hash}.tar.zst", withdrawn }

final = |id, tag, assets| { id, tag, release: { draft: Bool.False, prerelease: Bool.False, published_at: Ok(1792497600000), assets } }

# R-PU23, R-PU6, R-DI4: a final release with a package asset of a prefix (a prefixed asset alone, or with the bare asset) is a new candidate (the id of the release is queued, and the job reads it again).
# 2 assets of every prefix are no candidate. 2 of one prefix and one bare: a candidate (the bare one). Red now: no candidate for the first 3.
expect {
	list = [
		final(7, "0.8.0", [engine_file, bare_file]),
		final(8, "0.9.0", [engine_file]),
		final(9, "1.0.0", [engine_file, file_of("engine-", h_sig)]),
		final(10, "1.1.0", [engine_file, file_of("engine-", h_sig), bare_file]),
	]
	Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows: [], list }).candidates == [7, 8, 10]
}

# R-PU20, R-PU17, R-DI4, Q668 (2): a bare row with a withdrawn value whose recorded asset is there, in a release that has also an `engine-` asset: the bare package is still a candidate, so the value is cleared
# (a fix that counts the prefixed asset as "2 package assets" fails the clear), and the `engine-` label has no row, so the release is a candidate for it (per label). The clear is green now, the candidate is red now.
expect {
	list = [final(5, "0.8.0", [engine_file, bare_file])]
	work = Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows: [row(1, "0.8.0", h_bare, Ok("edited"))], list })
	work.changes == [{ log_index: 1, to: Err(Clear) }] and work.candidates == [5]
}

# ---- ArchiveRead.url_hash and dep_of (R-PU38 rows 14 and 18, R-AP49, R-ID5) ----

# R-ID5, R-PU38 row 14, Design Q658: the hash text of a URL is the trailing base58 run before `.tar.zst`, with no prefix. `NoHash` when no base58 character is before `.tar.zst`. Red now: the whole name.
expect {
	got = |prefix, hash| ArchiveRead.url_hash("https://example.org/pkg/${file_of(prefix, hash)}")
	ok = (prefixes.all(|prefix| got(prefix, h_engine) == Ok(h_engine))) and (got("", h_engine) == Ok(h_engine)) and (got("", "zz${t32}") == Ok("zz${t32}"))
	none = ["engine-", "-", "", "roc_x_"].all(|prefix| ArchiveRead.url_hash("https://example.org/pkg/${prefix}.tar.zst") == Err(NoHash))
	ok and none
}

dep_of_text = |url| ArchiveRead.header_fields("package [A] { d: \"${url}\" }\n".to_utf8())

# R-PU38 row 14, R-AP49, R-ID2, Q658: a dep URL with a version and a prefix: the hash has no prefix, the group ends with the prefix, the version is the run. Red now (roc-app-header 0.1.1: `hash()` has the prefix).
# After the bump to 0.2.0 alone this is green.
expect {
	got = |prefix| dep_of_text("https://github.com/acme/lib/releases/download/1.2.3/${file_of(prefix, h_engine)}").map_ok(|f| f.deps.map(|d| (d.alias, d.hash, d.group, d.version)))
	prefixes.all(|prefix| got(prefix) == Ok([("d", h_engine, "github.com/acme/lib/releases/download/{v}/${prefix}", Ok("1.2.3"))]))
}

# R-PU38 row 14, R-ID5: a dep URL with NO version (the second branch of `dep_of`) and a prefix: the hash has no prefix. The group of such a dep ends with the prefix (Design Q668 (5), R-AP15). Red now: `BadDep`.
expect {
	got = |prefix| dep_of_text("https://example.org/pkg/${file_of(prefix, h_engine)}").map_ok(|f| f.deps.map(|d| (d.hash, d.group, d.version)))
	prefixes.all(|prefix| got(prefix) == Ok([(h_engine, "example.org/pkg/${prefix}", Err(None))])) and (got("") == Ok([(h_engine, "example.org/pkg/", Err(None))]))
}

# R-PU38 row 14, Q658 parts 1 and 3: a prefixed dep with a padded hash or a short hash is `BadDep`, in both branches. Red now (both): the URL with a version is `BadDep` for the wrong reason only before the bump,
# and after the bump a padded or short hash is already refused by `Reads.hash_of_text`, so this is a guard after the bump.
expect {
	bad = |t| (dep_of_text("https://github.com/acme/lib/releases/download/1.2.3/engine-${t}.tar.zst") == Err(BadDep({ alias: "d", url: "https://github.com/acme/lib/releases/download/1.2.3/engine-${t}.tar.zst" })))
		and (dep_of_text("https://example.org/pkg/engine-${t}.tar.zst") == Err(BadDep({ alias: "d", url: "https://example.org/pkg/engine-${t}.tar.zst" })))
	bad("1${t_z1}") and bad(t31)
}

# R-PU38 row 18, R-AP49: the platform URL of an app has a prefix: `platform_hash` is the hash with no prefix. Red now: `BadDep`.
expect {
	url = "https://github.com/acme/pf/releases/download/1.0.0/engine-${h_engine}.tar.zst"
	ArchiveRead.header_fields("app [main!] { pf: platform \"${url}\" }\n\nmain! = |_args| Ok({})\n".to_utf8()).map_ok(|f| f.platform_hash) == Ok(Ok(h_engine))
}

# R-PU38 row 14, TW24 (proposal P3 of 273a, now with a prefix): the problem of a padded dep names the roc text of the HASH, with the URL as sent. Red now: the old text (the whole name is no hash).
expect {
	url = "https://github.com/acme/lib/releases/download/1.2.3/engine-1${t_z1}.tar.zst"
	got = ArchiveRead.problem(BadDep({ alias: "d", url })).to_json()
	got.contains("main.roc has a header entry d whose hash has leading 1 characters that roc does not write; the text of this hash is ${t_z1}: ${url}")
}

# R-PU38 rows 14 and 18, R-AP49, R-ID5: THE REAL CASE. The `main.roc` of roc-signals 0.8.0 (a platform, research/index-missing/fixtures/signals-0.8.0-main.roc) has the dep `engine`
# `.../roc-signals/releases/download/0.8.0/engine-AEVCB1...tar.zst`. The release was refused with `BadDep` (research/index-missing/RESULT.md). Now: the 4 deps are read, the engine dep has the hash with no prefix
# and the group with the prefix. Red now: `BadDep` (roc-app-header 0.1.1 gives the hash `engine-AEVC...`). After the bump alone this is green.
expect {
	match ArchiveRead.header_fields(signals_main) {
		Ok(f) => {
			engine = f.deps.keep_if(|d| d.alias == "engine").map(|d| (d.hash, d.group, d.version))
			(f.kind == Platform) and (f.deps.map(|d| d.alias) == ["cbor", "engine", "parser", "unicode"]) and (engine == [(h_engine, "${form_base}engine-", Ok("0.8.0"))])
		}
		Err(_) => Bool.False
	}
}

# ---- Design Q668 (the 9 answers of 273b) ----

# (6) R-DI4, Q668 (6), CLI Q279-9 (`cli/lib/Index.roc:293`, RFC 3986 `pchar`): the same rule as the CLI. A prefix byte that a URL path segment must percent-encode (not unreserved, not a sub-delim, not `:` or `@`)
# makes the name no package asset and the URL no candidate: control byte, space, `"`, `%`, `<`, `>`, `\`, `^`, backtick, `{`, `|`, `}`, `[`, `]`, `?`, `#`, non-ASCII. A prefix of unreserved bytes and sub-delims
# (`+ ! $ & ' ( ) * , ; = : @`) is a package. The first part is a guard (green now), the second is red now. The CLI function is not in a shared module, so the cases are the same cases as `tests/unit/IndexTest.roc`.
expect {
	encode = ["a\tb-", "a b-", "a\"b-", "a%b-", "a<b-", "a>b-", "a\\b-", "a^b-", "a`b-", "a{b-", "a|b-", "a}b-", "a[b-", "a]b-", "a?b-", "a#b-", "é-", "日本-"]
	plain = ["a+b-", "a!b-", "a$b-", "a&b-", "a'b-", "a(b)-", "a*b-", "a,b-", "a;b-", "a=b-", "a:b-", "a@b-", "a~b-", "a_b-"]
	no = encode.all(|prefix| !Ingest.is_package_asset(file_of(prefix, h_engine)) and Ingest.parse_url(url_of(prefix, h_engine)) == Err(Ingest.not_release_url(url_of(prefix, h_engine))))
	yes = plain.all(|prefix| Ingest.is_package_asset(file_of(prefix, h_engine)) and Ingest.parse_url(url_of(prefix, h_engine)).map_ok(|t| (t.hash, t.form)) == Ok((h_engine, "${form_base}${prefix}")))
	no and yes
}

# (7) R-PU38 row 14, Q668 (7): a dep URL with a trailing `/` after `.tar.zst` stays `BadDep` (both branches, with and without a prefix). Guard (green now).
expect {
	versioned = |prefix| "https://github.com/acme/lib/releases/download/1.2.3/${file_of(prefix, h_engine)}/"
	unversioned = |prefix| "https://example.org/pkg/${file_of(prefix, h_engine)}/"
	bad = |prefix| (dep_of_text(versioned(prefix)) == Err(BadDep({ alias: "d", url: versioned(prefix) }))) and (dep_of_text(unversioned(prefix)) == Err(BadDep({ alias: "d", url: unversioned(prefix) })))
	bad("engine-") and bad("") and Ingest.parse_url("${url_of("engine-", h_engine)}/") == Err(Ingest.not_release_url("${url_of("engine-", h_engine)}/"))
}

# (8) R-DI5, Q668 (8): a prefix with digits follows roc-app-header 0.2.0 (the version run is searched in the whole URL: a dotted number with exactly 3 parts). `v2-`, `e2e-`, `x1.2-` (2 parts), `1.2.3.4-` (4 parts,
# not a run) are prefixes and the version is the tag's. `x1.2.3-` and `a.1.2.3-` hold a second run: 2 versions, no candidate (guard, green now). Red now: the first part.
expect {
	ok = ["v2-", "e2e-", "x1.2-", "1.2.3.4-"].all(|prefix| Ingest.parse_url(url_of(prefix, h_engine)).map_ok(|t| (t.hash, t.form)) == Ok((h_engine, "${form_base}${prefix}")))
	two = ["x1.2.3-", "a.1.2.3-"].all(|prefix| Ingest.parse_url(url_of(prefix, h_engine)) == Err(Ingest.not_release_url(url_of(prefix, h_engine))))
	ok and two
}

# (9) R-PU6, R-DI4, Q668 (9), TW24: the refusal texts name the prefix when it is not empty (`engine-<hash>.tar.zst`); with no prefix the text is as before. Red now: `<hash>.tar.zst` for each prefix.
expect {
	none_engine = Ingest.no_package_asset("0.8.0", "engine-").to_json()
	many_engine = Ingest.many_package_assets("0.8.0", "engine-", 2).to_json()
	none_bare = Ingest.no_package_asset("0.8.0", "").to_json()
	many_bare = Ingest.many_package_assets("0.8.0", "", 2).to_json()
	none_engine.contains("the release 0.8.0 has no package asset engine-<hash>.tar.zst")
		and many_engine.contains("the release 0.8.0 has 2 package assets engine-<hash>.tar.zst, not 1")
		and none_bare.contains("the release 0.8.0 has no package asset <hash>.tar.zst")
		and many_bare.contains("the release 0.8.0 has 2 package assets <hash>.tar.zst, not 1")
}

# (4) R-PU6, R-PU13, Q668 (4), TW24: ONE warn log line for each release with 2 or more assets of one prefix, with the prefix and the count. The text is a proposal. No such prefix: `Err(None)`. Red now: stub.
expect {
	w = |assets| Ingest.many_warning({ full_name: "acme/roc-thing", tag: "1.2.3", assets })
	two = [engine_file, file_of("engine-", h_sig), bare_file]
	both = [engine_file, file_of("engine-", h_sig), bare_file, file_of("", h_sig), file_of("signals-", h_bare)]
	(w(two) == Ok("acme/roc-thing 1.2.3: no candidate for the prefix engine- (2 package assets)"))
		and (w(both) == Ok("acme/roc-thing 1.2.3: no candidate for the prefix engine- (2 package assets), no candidate for no prefix (2 package assets)"))
		and (w([engine_file, bare_file, sig_file]) == Err(None))
}

# (3) R-PU13, Q668 (3): a release with several packages gives one index job for each package, each with its own failures and retries: `package_messages` gives one message for each URL of `IndexMany`, in order,
# with the file name of the package. Fewer than 2 URLs give none (the job indexes a single candidate itself). Red now: stub.
expect {
	u = |file| "${base}${file}"
	input = |urls| { action: "published", installation_id: 7, repository_id: 501, release_id: 9, urls }
	msg = |asset| { action: "published", installation_id: 7, repository_id: 501, release_id: 9, asset }
	(Webhook.package_messages(input([u(engine_file), u(bare_file), u(sig_file)])) == [msg(engine_file), msg(bare_file), msg(sig_file)])
		and (Webhook.package_messages(input([u(engine_file)])) == [])
		and (Webhook.package_messages(input([])) == [])
}

# (1) R-PU20, R-PU17, R-AP15, Q668 (1): an indexed row carries its group form (`log.grp`, with the prefix), so the recorded asset is `<prefix><hash>.tar.zst`. A prefixed row whose asset is there is NOT `asset-replaced`;
# a row whose recorded asset is gone is; a row with a value is cleared only when its recorded asset is there and the release is a candidate. Red now: the recorded asset is `<hash>.tar.zst`.
expect {
	eng = |withdrawn| { log_index: 1, hash: h_engine, form: "${form_base}engine-", url: "${base}${engine_file}", withdrawn }
	bare = |withdrawn| { log_index: 2, hash: h_bare, form: form_base, url: "${base}${bare_file}", withdrawn }
	fin = |assets| Final({ assets, candidate: Bool.True })
	all = [engine_file, bare_file, sig_file]
	(Webhook.row_changes({ state: fin(all), rows: [eng(Err(None)), bare(Err(None))] }) == [])
		and (Webhook.row_changes({ state: fin([bare_file]), rows: [eng(Err(None)), bare(Err(None))] }) == [{ log_index: 1, to: Ok("asset-replaced") }])
		and (Webhook.row_changes({ state: fin([engine_file]), rows: [eng(Err(None)), bare(Err(None))] }) == [{ log_index: 2, to: Ok("asset-replaced") }])
		and (Webhook.row_changes({ state: fin(all), rows: [eng(Ok("edited")), bare(Ok("unpublished"))] }) == [{ log_index: 1, to: Err(Clear) }, { log_index: 2, to: Err(Clear) }])
}

# (1) R-PU20, R-PU23, Q668 (1): the same in `list_work`, and a row is a candidate of its own prefix: an `engine-` row with a value in a release that has 2 `engine-` assets and a bare one is not cleared;
# with one `engine-` asset it is. Red now: the recorded asset is `<hash>.tar.zst`.
expect {
	eng = |withdrawn| { log_index: 1, tag: "0.8.0", hash: h_engine, form: "${form_base}engine-", url: "${base}${engine_file}", withdrawn }
	work = |withdrawn, assets| Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows: [eng(withdrawn)], list: [final(5, "0.8.0", assets)] }).changes
	two = [engine_file, file_of("engine-", h_sig), bare_file]
	(work(Err(None), [engine_file, bare_file]) == [])
		and (work(Err(None), [bare_file]) == [{ log_index: 1, to: Ok("asset-replaced") }])
		and (work(Ok("edited"), [engine_file, bare_file]) == [{ log_index: 1, to: Err(Clear) }])
		and (work(Ok("edited"), two) == [])
}

# (1) R-PU23, Q668 (1): the claim reads the group form of each row (`log.grp`, in the member `form` of the JSON), and `indexed_of` keeps it. Red now: no `grp` in the statement, `form` is "".
expect {
	c = Reconcile.claim_sql()
	json = "[{\"log_index\":1,\"tag\":\"0.8.0\",\"version_text\":\"\",\"hash\":\"${h_engine}\",\"form\":\"${form_base}engine-\",\"url\":\"${base}${engine_file}\",\"withdrawn\":\"\"}]"
	(c.contains("l.grp") and c.contains("'form', x.form") and c.contains("'url', x.url"))
		and (Reconcile.indexed_of(json) == Ok([{ log_index: 1, tag: "0.8.0", hash: h_engine, form: "${form_base}engine-", url: "${base}${engine_file}", withdrawn: Err(None) }]))
}

# (2) R-PU14, R-PU19, R-PU23, Q668 (2): the reconcile skips a release PER LABEL (form and tag), not per tag. A tag with the bare row only still gives a candidate for its `engine-` asset; with both rows, or
# a row of the same label with another hash (R-PU19), it gives none. Red now: a tag that has a row gives no candidate.
expect {
	bare_row = { log_index: 1, tag: "0.8.0", hash: h_bare, form: form_base, url: "${base}${bare_file}", withdrawn: Err(None) }
	eng_row = { log_index: 2, tag: "0.8.0", hash: h_engine, form: "${form_base}engine-", url: "${base}${engine_file}", withdrawn: Err(None) }
	list = [final(5, "0.8.0", [bare_file, engine_file])]
	cands = |rows| Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows, list }).candidates
	moved = [final(5, "0.8.0", [bare_file, file_of("engine-", h_sig)])]
	(cands([bare_row]) == [5])
		and (cands([eng_row]) == [5])
		and (cands([bare_row, eng_row]) == [])
		and (Reconcile.list_work({ full_name: "lukewilliamboswell/roc-signals", rows: [bare_row, eng_row], list: moved }).candidates == [])
}
