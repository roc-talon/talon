import lib.PackageMeta
import lib.ArchiveRead
import lib.Reads
import lib.About
import base58.Base58
import tar.Tar
import records.Artifact
import records.Release
import records.Index

PackageMetaTest :: [].{}

# W0 tests of slice 320 (docs/slices/320-package-toml.md; Registry R-MD1 to R-MD3, R-MD5, R-MD7, R-PU38 rows 5 and 7): `package.toml` in the release archive.
# The expected values come from the rules P1 to P16 of the slice file, not from a run. The proposals of the slice file are marked "proposal" and the questions Q-320-n
# are NOT tested: an input of a question has no test in this file.
# Red now: `PackageMeta.of_bytes`, `ArchiveRead.meta_of` and `Reads.artifact_body_about` are `crash "todo"`, and `ArchiveRead.choose` gives `Skip` for `package.toml`.

none : PackageMeta.Fields
none = { description: Err(None), tags: [], license: Err(None), docs: Err(None) }

lines : List(Str) -> Str
lines = |part_list| Str.join_with(part_list, "\n")

of_text : Str -> PackageMeta.Fields
of_text = |text| PackageMeta.of_bytes(text.to_utf8())

# One key of the root table.
only_desc = |text| of_text("description = ${text}\n")

# ---- P5 to P9: the real file of squealbee (the data of the user, src/package.toml) and the 3 adapters ----

core_text = lines([
	"# The metadata of this package for people: search and the package page of Talon (roc-talon.org). It is in the release bundle (scripts/bundle.sh), so a new text needs a new release.",
	"description = \"Typed SQL query builder and migrations for PostgreSQL, SQLite, DuckDB, MySQL and SQL Server, written as plain Roc lambdas. Needs the reify fork of Roc\"",
	"tags = [\"sql\", \"query-builder\", \"postgresql\", \"sqlite\", \"duckdb\", \"mysql\", \"sql-server\", \"migrations\"]",
	"license = \"UPL-1.0\"",
	"docs = \"https://karakatiza666.github.io/roc-reify-squealbee/\"",
	"",
])

core_fields : PackageMeta.Fields
core_fields = {
	description: Ok("Typed SQL query builder and migrations for PostgreSQL, SQLite, DuckDB, MySQL and SQL Server, written as plain Roc lambdas. Needs the reify fork of Roc"),
	tags: ["sql", "query-builder", "postgresql", "sqlite", "duckdb", "mysql", "sql-server", "migrations"],
	license: Ok("UPL-1.0"),
	docs: Ok("https://karakatiza666.github.io/roc-reify-squealbee/"),
}

# P5 to P9: all 4 fields of a real file, in the order of the file.
expect of_text(core_text) == core_fields

# P5 to P9: a second package of the same repository has its own text and its own tags (R-MD3).
expect {
	text = lines([
		"description = \"The PostgreSQL login and session shared by the squealbee drivers, with no platform. Use it to write a driver for another platform. Needs the reify fork of Roc\"",
		"tags = [\"squealbee\", \"database-driver\", \"postgresql\"]",
		"license = \"UPL-1.0\"",
		"docs = \"https://karakatiza666.github.io/roc-reify-squealbee/\"",
	])
	of_text(text).tags == ["squealbee", "database-driver", "postgresql"] and of_text(text) != of_text(core_text)
}

# P5 to P9: the order of the keys, the comments and the empty lines do not matter. A key that is left out is absent; the others stay.
expect of_text("docs = \"https://a.org/x\"\n\n# a comment\nlicense = \"MIT\"\n") == { ..none, license: Ok("MIT"), docs: Ok("https://a.org/x") }
expect of_text("tags = [\"a\"]\n") == { ..none, tags: ["a"] }
expect of_text("") == none
expect of_text("# only a comment\n") == none

# ---- P4: a file that is not valid counts as absent (R-MD5) ----

# P4: not UTF-8 (a lone 0xFF byte inside a text).
expect PackageMeta.of_bytes("description = \"a".to_utf8().append(255).concat("b\"\n".to_utf8())) == none
expect PackageMeta.of_bytes([255, 254, 0]) == none

# P4: not TOML. The whole file is absent, also the keys before the fault.
expect of_text("description = \n") == none
expect of_text("description = \"ok\"\nlicense = MIT\n") == none
expect of_text("description = \"ok\"\n[unclosed\n") == none
expect of_text("this is not toml") == none
expect of_text("{\"description\":\"a\"}") == none

# P4: a key that is set two times is not TOML (roc-toml refuses it): the whole file is absent.
expect of_text("description = \"a\"\ndescription = \"b\"\n") == none

# P4: a byte order mark at the start is accepted by roc-toml and does not stop the read.
expect PackageMeta.of_bytes([239, 187, 191].concat("license = \"MIT\"\n".to_utf8())) == { ..none, license: Ok("MIT") }

# P4: CRLF line ends.
expect of_text("description = \"a\"\r\nlicense = \"MIT\"\r\n") == { ..none, description: Ok("a"), license: Ok("MIT") }

# P3: at most 16384 bytes. The size is the bytes of the file.
sized : U64 -> List(U8)
sized = |n| {
	base = "description = \"ok\"\n#"
	base.to_utf8().concat(Str.repeat("c", n - base.count_utf8_bytes()).to_utf8())
}

expect PackageMeta.max_bytes == 16384
expect sized(16384).len() == 16384 and sized(16385).len() == 16385
expect PackageMeta.of_bytes(sized(16384)) == { ..none, description: Ok("ok") }
expect PackageMeta.of_bytes(sized(16385)) == none
expect PackageMeta.of_bytes(sized(100000)) == none

# ---- P10: an unknown key, a table and the icon key are ignored ----

# P10: an unknown key is ignored, and the known keys stay (R-MD5).
expect of_text("description = \"a\"\nauthor = \"me\"\nversion = 3\n") == { ..none, description: Ok("a") }

# P10: `icon` is out of scope (R-MD6, later): the key is ignored and it is no field.
expect of_text("icon = \"icon.svg\"\nlicense = \"MIT\"\n") == { ..none, license: Ok("MIT") }

# P10: only the root table counts (R-MD2 keys). A key of a table is not a key of the root.
expect of_text("[package]\ndescription = \"a\"\nlicense = \"MIT\"\n") == none
expect of_text("license = \"MIT\"\n[extra]\ndescription = \"a\"\ndocs = \"https://a.org\"\n") == { ..none, license: Ok("MIT") }
expect of_text("[[extra]]\ndescription = \"a\"\n") == none

# ---- P5: description (R-MD1 table: 1 to 200 code points; a bad value makes the field absent, R-MD5) ----

expect only_desc("\"A SQL toolkit\"") == { ..none, description: Ok("A SQL toolkit") }

# P5: empty text, a wrong type: absent. The other fields stay.
expect only_desc("\"\"") == none
expect only_desc("5") == none
expect only_desc("true") == none
expect only_desc("[\"a\"]") == none
expect only_desc("{ a = 1 }") == none
expect only_desc("1979-05-27") == none
expect of_text("description = 5\nlicense = \"MIT\"\ntags = [\"sql\"]\n") == { ..none, license: Ok("MIT"), tags: ["sql"] }

# P5: the limit counts code points, not bytes. 200 passes, 201 is a bad value: the field is absent (the cut with `…` is for GitHub only, R-MD1 table).
expect only_desc("\"${Str.repeat("a", 200)}\"") == { ..none, description: Ok(Str.repeat("a", 200)) }
expect only_desc("\"${Str.repeat("a", 201)}\"") == none
expect only_desc("\"${Str.repeat("é", 200)}\"") == { ..none, description: Ok(Str.repeat("é", 200)) }
expect only_desc("\"${Str.repeat("🚀", 200)}\"") == { ..none, description: Ok(Str.repeat("🚀", 200)) }
expect only_desc("\"${Str.repeat("🚀", 201)}\"") == none

# P5: other letters and emoji stay. A literal string ('...') and a multi-line text that has one line are the same text.
expect only_desc("\"Fast parser 🚀 für Roc\"") == { ..none, description: Ok("Fast parser 🚀 für Roc") }
expect only_desc("'single quoted'") == { ..none, description: Ok("single quoted") }
expect only_desc("\"a \\\"quoted\\\" word\"") == { ..none, description: Ok("a \"quoted\" word") }

# ---- P6: tags (R-MD1 table: the form of a GitHub topic, 30 bytes, 5 dropped words, no duplicate; a bad tag drops that one tag) ----

tagged = |items| of_text("tags = ${items}\n")

expect tagged("[]") == none
expect tagged("[\"sql\", \"database\"]") == { ..none, tags: ["sql", "database"] }

# P6: a bad tag drops that tag only, the order of the others stays. A tag has `a` to `z`, `0` to `9` and `-`, and not `-` first or last.
expect tagged("[\"sql\", \"-bad\", \"bad-\", \"a b\", \"a_b\", \"é\", \"\", \"a.b\", \"ok-1\"]") == { ..none, tags: ["sql", "ok-1"] }
expect tagged("[\"a-\", \"-\", \"b\"]") == { ..none, tags: ["b"] }

# P6: at most 30 bytes.
expect tagged("[\"${Str.repeat("a", 30)}\", \"${Str.repeat("a", 31)}\", \"z\"]") == { ..none, tags: [Str.repeat("a", 30), "z"] }

# P6: the 5 dropped words say nothing here. A longer tag that has one is kept.
expect tagged("[\"roc\", \"roc-lang\", \"package\", \"library\", \"platform\", \"sql\", \"roc-sql\", \"package-x\"]") == { ..none, tags: ["sql", "roc-sql", "package-x"] }

# P6: no duplicate, the first stays.
expect tagged("[\"b\", \"a\", \"b\", \"a\", \"c\"]") == { ..none, tags: ["b", "a", "c"] }

# P6: an item that is not text is a bad tag: that item is dropped, the others stay (R-MD5; the same answer as Q312-3).
expect tagged("[\"a\", 1, \"b\", true, \"c\", [\"x\"], { k = \"v\" }, 2.5]") == { ..none, tags: ["a", "b", "c"] }

# P6: `tags` that is not a list is a wrong type: the field is absent. The other fields stay.
expect tagged("\"sql\"") == none
expect tagged("5") == none
expect tagged("{ a = 1 }") == none
expect of_text("tags = \"sql\"\nlicense = \"MIT\"\n") == { ..none, license: Ok("MIT") }

# P6: a list that spans lines, with a comment and a trailing comma (TOML 1.0.0).
expect of_text(lines(["tags = [", "\t\"a\", # first", "\t\"b\",", "]"])) == { ..none, tags: ["a", "b"] }

# P6 (reuse): the tag rules are those of the GitHub topics, so the worker has one function for both (`About.good_tag`, `About.dropped`).
expect About.good_tag("sql") and !About.good_tag("roc") and !About.good_tag("-x") and !About.good_tag(Str.repeat("a", 31))

# ---- P7: license (R-MD1 table: an SPDX expression, shown as text, 100 bytes) ----

lic = |text| of_text("license = ${text}\n")

expect lic("\"UPL-1.0\"") == { ..none, license: Ok("UPL-1.0") }
expect lic("\"MIT OR Apache-2.0\"") == { ..none, license: Ok("MIT OR Apache-2.0") }
expect lic("\"\"") == none
expect lic("5") == none
expect lic("[\"MIT\"]") == none
expect lic("true") == none
expect PackageMeta.license_bytes == 100
expect lic("\"${Str.repeat("L", 100)}\"") == { ..none, license: Ok(Str.repeat("L", 100)) }
expect lic("\"${Str.repeat("L", 101)}\"") == none

# ---- P8: docs (R-MD1 table: an `https://` URL, 500 bytes) ----

docs = |text| of_text("docs = ${text}\n")

expect docs("\"https://karakatiza666.github.io/roc-reify-squealbee/\"") == { ..none, docs: Ok("https://karakatiza666.github.io/roc-reify-squealbee/") }
expect docs("\"https://example.org\"") == { ..none, docs: Ok("https://example.org") }
expect docs("\"http://example.org\"") == none
expect docs("\"ftp://example.org\"") == none
expect docs("\"javascript:alert(1)\"") == none
expect docs("\"mailto:a@b.org\"") == none
expect docs("\"//example.org\"") == none
expect docs("\"example.org\"") == none
expect docs("\"\"") == none
expect docs("5") == none
expect docs("[\"https://example.org\"]") == none

# P8: 500 bytes pass, 501 is a bad value (the field is absent).
docs_of_len : U64 -> Str
docs_of_len = |n| "https://example.org/${Str.repeat("p", n - 20)}"

expect PackageMeta.docs_bytes == 500
expect docs_of_len(500).count_utf8_bytes() == 500
expect docs("\"${docs_of_len(500)}\"") == { ..none, docs: Ok(docs_of_len(500)) }
expect docs("\"${docs_of_len(501)}\"") == none

# ---- P4, P16: a hostile file of at most 16 KiB. roc-toml refuses more than 128 levels of arrays and inline tables, so the read ends with a fault, not with a stack overflow ----

expect of_text("x = ${Str.repeat("[", 9000)}\n") == none
expect of_text("x = ${Str.repeat("[", 129)}${Str.repeat("]", 129)}\ndescription = \"a\"\n") == none
expect of_text("x = ${Str.repeat("{ a = ", 200)}1${Str.repeat(" }", 200)}\ndescription = \"a\"\n") == none
expect of_text("x = ${Str.repeat("[", 100)}${Str.repeat("]", 100)}\ndescription = \"a\"\n") == { ..none, description: Ok("a") }

numbered : (Str -> Str), U64 -> Str
numbered = |make, n| {
	var $out = []
	for i in U64.until(0, n) {
		$out = $out.append(make(i.to_str()))
	}
	Str.join_with($out, "\n")
}

# P16: many keys, many tables, a long key and a long text: the read ends and the known keys stay.
many_keys = numbered(|i| "k${i} = ${i}", 1000)
expect of_text("description = \"a\"\n${many_keys}\n") == { ..none, description: Ok("a") }
many_tables = numbered(|i| "[t${i}]", 1500)
expect of_text("license = \"MIT\"\n${many_tables}\n") == { ..none, license: Ok("MIT") }
# P16 (Q728 code): more than `max_dots` (512) bytes `.` count as absent, as a trap of workerd stopped the read of a key of 3000 parts.
expect of_text("${Str.repeat("a.", 3000)}b = 1\ndescription = \"a\"\n") == none
expect of_text("description = \"a\"\nbig = \"${Str.repeat("x", 15000)}\"\n") == { ..none, description: Ok("a") }

# ---- P2, P3: the read of the archive. `package.toml` is the member at the root with that exact name; it can come before or after main.roc ----

entry : Str, U64 -> Tar.Entry
entry = |path, size| { path, kind: File, size, mode: 0o644, link: "", offset: 0, type_byte: '0' }

# P2: the exact path at the root is collected, up to 16384 bytes, in each state of the read (also when `main.roc` has no path entry: `NoPath`).
expect ArchiveRead.max_meta_bytes == 16384
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("package.toml", 300)) == Collect(16384)
expect ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("package.toml", 300)) == Collect(16384)
expect ArchiveRead.choose({ main: HasPath, kept: 0 }, entry("package.toml", 300)) == Collect(16384)
expect ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("package.toml", 16384)) == Collect(16384)

# P2, P3: a file over 16384 bytes is skipped (the tar reader would refuse a collect over the limit): the file is absent, the release is not refused.
expect ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("package.toml", 16385)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("package.toml", 10000000)) == Skip

# P2: a folder, another path or another letter case is not the file (R-MD2: the exact path at the root).
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("sub/package.toml", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("util/package.toml", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("Package.toml", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("PACKAGE.TOML", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("package.toml.bak", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("package.tom", 300)) == Skip
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, { ..entry("package.toml", 0), kind: Dir }) == Skip

# P2: the choice for `main.roc` and for a nested header does not change.
expect ArchiveRead.choose({ main: Unknown, kept: 0 }, entry("main.roc", 100)) == Collect(1048576)
expect ArchiveRead.choose({ main: HasPath, kept: 0 }, entry("util/main.roc", 10)) == Collect(1048576)

# ---- a small ustar writer (as ArchiveReadTest) ----

octal : U64, U64 -> List(U8)
octal = |n, width| {
	var $digits = []
	var $v = n
	while $v > 0 {
		$digits = $digits.prepend(48 + ($v % 8).to_u8_wrap())
		$v = $v // 8
	}
	List.repeat(48, width - $digits.len()).concat($digits)
}

field : List(U8), U64 -> List(U8)
field = |bytes, len| bytes.concat(List.repeat(0, len - bytes.len()))

header_block : Str, U8, U64 -> List(U8)
header_block = |name, kind, size| {
	before = field(name.to_utf8(), 100)
		.concat(octal(0o644, 7).append(0))
		.concat(octal(0, 7).append(0))
		.concat(octal(0, 7).append(0))
		.concat(octal(size, 11).append(0))
		.concat(octal(0, 11).append(0))
	after = [kind]
		.concat(field([], 100))
		.concat("ustar".to_utf8().append(0))
		.concat("00".to_utf8())
		.concat(List.repeat(0, 80))
		.concat(field([], 155))
		.concat(List.repeat(0, 12))
	sum = before.concat(List.repeat(32, 8)).concat(after).fold(0.U64, |acc, b| acc + b.to_u64())
	before.concat(octal(sum, 6)).concat([0, 32]).concat(after)
}

pad : List(U8) -> List(U8)
pad = |bytes| bytes.concat(List.repeat(0, (512 - (bytes.len() % 512)) % 512))

bytes_file : Str, List(U8) -> List(U8)
bytes_file = |path, data| header_block(path, '0', data.len()).concat(pad(data))

file : Str, Str -> List(U8)
file = |path, text| bytes_file(path, text.to_utf8())

tar_of : List(List(U8)) -> List(U8)
tar_of = |members| List.join(members).concat(List.repeat(0, 1024))

main_roc = file("main.roc", "package [Zeta] {}\n")

zeta = file("Zeta.roc", "Zeta :: [].{\n\tx : U64\n\tx = 1\n}\n")

b58 : List(U8) -> Str
b58 = |bytes| Base58.encode(Crypto.BLAKE3.hash(bytes).to_bytes())

# The read of W0: the chunks of `size` bytes go to `push`. The state at the end, and the row of `finish`.
state_of : List(U8), U64 -> ArchiveRead
state_of = |bytes, size| {
	var $s = ArchiveRead.empty()
	for chunk in bytes.chunks_of(size) {
		$s = if ($s.reading()) $s.push(chunk) else $s
	}
	$s
}

row_of : List(U8) -> Try(Artifact.Row, ArchiveRead.Refusal)
row_of = |bytes| state_of(bytes, 4096).finish(Crypto.BLAKE3.hash(bytes).to_bytes(), b58(bytes))

meta_in : List(List(U8)), U64 -> PackageMeta.Fields
meta_in = |members, size| ArchiveRead.meta_of(state_of(tar_of(members), size))

core_file = file("package.toml", core_text)

# P3: `package.toml` before `main.roc`, after it, and between 2 other files: the same fields. The size of the chunks does not change the fields.
expect meta_in([core_file, main_roc, zeta], 4096) == core_fields
expect meta_in([main_roc, zeta, core_file], 4096) == core_fields
expect meta_in([main_roc, core_file, zeta], 4096) == core_fields
expect meta_in([zeta, core_file, main_roc], 4096) == core_fields
expect meta_in([core_file, main_roc, zeta], 7) == core_fields
expect meta_in([main_roc, zeta, core_file], 513) == core_fields
expect meta_in([main_roc, zeta, core_file], 1000000) == core_fields

# P3: the read ends with a release as before. The row of `finish` does not have the fields (the Row of R-RE1 does not change, P1).
expect row_of(tar_of([core_file, main_roc, zeta])).map_ok(|row| row.kind) == Ok(Package)
expect row_of(tar_of([main_roc, zeta, core_file])).map_ok(|row| row.exposed) == Ok(["Zeta"])

# P2: no file, a file in a sub folder, another letter case: all fields are absent, and the release is a release.
expect meta_in([main_roc, zeta], 4096) == none
expect meta_in([main_roc, file("sub/package.toml", core_text), zeta], 4096) == none
expect meta_in([main_roc, file("Package.toml", core_text), zeta], 4096) == none
expect meta_in([main_roc, file("package.toml.txt", core_text), zeta], 4096) == none
expect row_of(tar_of([main_roc, file("Package.toml", core_text), zeta])).map_ok(|row| row.kind) == Ok(Package)
expect row_of(tar_of([main_roc, file("sub/package.toml", core_text), zeta])).map_ok(|row| row.kind) == Ok(Package)

# P2: a file in a sub folder does not take the place of the file at the root, in each order.
expect meta_in([file("sub/package.toml", "license = \"GPL\"\n"), main_roc, core_file], 4096) == core_fields
expect meta_in([core_file, main_roc, file("sub/package.toml", "license = \"GPL\"\n")], 4096) == core_fields

# P11, R-MD5: a fault of the file never refuses the release. Each case: the fields are absent and `finish` is `Ok`.
bad_size = bytes_file("package.toml", sized(16385))

not_utf8 = bytes_file("package.toml", [100, 61, 34, 255, 34, 10])

not_toml = file("package.toml", "description = = =\n")

expect meta_in([main_roc, zeta, bad_size], 4096) == none
expect meta_in([bad_size, main_roc, zeta], 4096) == none
expect meta_in([main_roc, zeta, not_utf8], 4096) == none
expect meta_in([main_roc, zeta, not_toml], 4096) == none
expect row_of(tar_of([main_roc, zeta, bad_size])).map_ok(|row| row.kind) == Ok(Package)
expect row_of(tar_of([bad_size, main_roc, zeta])).map_ok(|row| row.kind) == Ok(Package)
expect row_of(tar_of([main_roc, zeta, not_utf8])).map_ok(|row| row.kind) == Ok(Package)
expect row_of(tar_of([not_toml, main_roc, zeta])).map_ok(|row| row.kind) == Ok(Package)

# P11: an empty file (size 0) is no file. A file of exactly 16384 bytes is read.
expect meta_in([main_roc, file("package.toml", "")], 4096) == none
expect meta_in([main_roc, bytes_file("package.toml", sized(16384))], 4096) == { ..none, description: Ok("ok") }

# P3: an app and a platform bundle can have the file too (the file is next to `main.roc`, R-MD2). The read does not look at the kind.
expect meta_in([file("main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n"), core_file], 4096) == core_fields

# ---- P12, P13: the read route (R-AP2) and the old clients ----

art : Artifact.Row
art = { hash: "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE", kind: Package, exposed: ["Unicode"], platform_hash: Err(None), roc_pin: Err(None), size: 12345, deps: [], target_names: [] }

rel : Release.Row
rel = { log_index: 2, hash: "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE", group: "github.com/roc-lang/unicode/releases/download/{v}/", series: "4", version: "4.2.0", url: "https://github.com/roc-lang/unicode/releases/download/4.2.0/thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE.tar.zst", tag: Ok("4.2.0"), roc_version: Ok("0.1.0"), repo: Ok("roc-lang/unicode"), published_at: 1700000000000, yanked: Bool.False, yank_reason: Err(None), withdrawn: Err(None), provenance: ["oidc", "ingest"], kind: Err(None) }

repo : Reads.RepoItem
repo = { name: "roc-lang/unicode", state: Active, successor: Err(None), state_at: 1699999000000, owner_changed: Err(None) }

parts = { artifact: art, releases: [rel], repos: [repo] }

# P12: no row (`Err(None)`): the body of the route is the body of before, byte for byte (the ETag does not change for an artifact with no file).
expect Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Err(None) }) == Reads.artifact_body(parts)
expect !Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Err(None) }).contains("about")

# P12: a row: the member `about` with the 4 fields; `null` for a field that is absent and `[]` for no tag. The other members are those of before.
about_text = "\"about\":{\"description\":\"A SQL toolkit\",\"docs\":\"https://a.org/x\",\"license\":\"UPL-1.0\",\"tags\":[\"sql\",\"query-builder\"]}"

expect {
	body = Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Ok({ description: Ok("A SQL toolkit"), tags: ["sql", "query-builder"], license: Ok("UPL-1.0"), docs: Ok("https://a.org/x") }) })
	body.contains(about_text) and body.contains("\"artifact\":{") and body.contains("\"releases\":[{") and body.contains("\"repos\":[{")
}

expect {
	body = Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Ok({ description: Err(None), tags: [], license: Ok("MIT"), docs: Err(None) }) })
	body.contains("\"about\":{\"description\":null,\"docs\":null,\"license\":\"MIT\",\"tags\":[]}")
}

# P12: a text with a quote, a backslash and an emoji is written as JSON text.
expect {
	body = Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Ok({ ..none, description: Ok("a \"b\" \\ 🚀") }) })
	body.contains("\"description\":\"a \\\"b\\\" \\\\ 🚀\"")
}

# P13: an old client (`Index.decode_detail` of tln 0.0.5 and 0.0.6) ignores the new member `about`, and reads the same record as without it.
expect {
	body = Reads.artifact_body_about({ artifact: art, releases: [rel], repos: [repo], about: Ok({ description: Ok("A SQL toolkit"), tags: ["sql"], license: Ok("MIT"), docs: Ok("https://a.org") }) })
	Index.decode_detail(body).map_ok(|d| (d.artifact, d.releases.len(), d.repos.len())) == Ok((art, 1, 1))
}
