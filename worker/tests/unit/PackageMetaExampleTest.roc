import lib.PackageMeta
import lib.ArchiveRead
import lib.Reads
import records.Artifact
import records.Release
import records.Index

PackageMetaExampleTest :: [].{}

# W0 tests of slice 322 (docs/slices/322-example-and-module-docs.md; Registry R-MD1, R-MD5, R-AP2): the keys `example` and `module_docs` of `package.toml`.
# The rules of the text itself (X1 to X9, M1 to M5) are tested in packages/records/tests/ExampleTest.roc and ModuleDocsTest.roc. This file tests the read of the keys
# (K1 to K5), the row (P1) and the body of R-AP2 (F1, F2). All are proposals of the slice file. Not tested (questions): Q-322-1 (derived links), Q-322-3 (text only).
# Red now: `PackageMeta.read`, `PackageMeta.file_has_any`, `ArchiveRead.file_of` and `Reads.artifact_body_file` are `crash "todo"`.

lines : List(Str) -> Str
lines = |parts| Str.join_with(parts, "\n")

fence = "```"

read_text : Str -> PackageMeta.File
read_text = |text| PackageMeta.read(text.to_utf8())

none_fields : PackageMeta.Fields
none_fields = { description: Err(None), tags: [], license: Err(None), docs: Err(None) }

none : PackageMeta.File
none = { fields: none_fields, example: Err(None), module_docs: Err(None) }

# The clean text of the example of `cli_file` (X9).
cli_example = lines(["Read a line and print it:", "", "${fence}roc", "main! = |_args| {", "\tline = Stdin.line!()?", "\tStdout.line!(line)", "}", fence])

# A file as an author writes it: a multi-line literal string (TOML `'''`), a tab in the code, the template of basic-cli.
cli_file = lines([
	"description = \"Read and print\"",
	"tags = [\"cli\"]",
	"example = '''",
	"Read a line",
	"and print it:",
	"",
	"${fence}roc",
	"main! = |_args| {",
	"\tline = Stdin.line!()?",
	"\tStdout.line!(line)",
	"}",
	fence,
	"'''",
	"module_docs = \"https://roc-lang.github.io/basic-cli/{version}/{module}/\"",
	"",
])

# K1, K2: both keys, cleaned (X9: the two text lines are one paragraph). The 4 fields of slice 320 are those of `of_bytes`.
expect {
	f = read_text(cli_file)
	f.example == Ok(cli_example)
		and f.module_docs == Ok("https://roc-lang.github.io/basic-cli/{version}/{module}/")
		and f.fields == PackageMeta.of_bytes(cli_file.to_utf8())
		and f.fields.description == Ok("Read and print")
}

# K1: the 4 forms of a TOML text are the same key. A basic string with `\n` and `\t` escapes, a multi-line basic string, a literal string.
expect read_text("example = \"${fence}roc\\n\\tx = 1\\n${fence}\"\n").example == Ok("${fence}roc\n\tx = 1\n${fence}")
expect read_text("example = \"\"\"\n${fence}roc\nx = 1\n${fence}\n\"\"\"\n").example == Ok("${fence}roc\nx = 1\n${fence}")
# K1: a one-line literal string is read too; here it is only an open fence, so the example is absent (X6).
expect read_text("example = '${fence}roc'\n").example == Err(None)

# K1: a file with CRLF line ends: the clean text has LF only.
expect read_text(cli_file.replace_each("\n", "\r\n")).example == Ok(cli_example)

# K3, R-MD5: a value of another type, or a text that is not a valid example: the key is absent, the other keys stay.
expect {
	f = read_text("description = \"d\"\nexample = 5\nmodule_docs = \"https://a.org/{module}/\"\n")
	f.example == Err(None) and f.fields.description == Ok("d") and f.module_docs == Ok("https://a.org/{module}/")
}
expect read_text("example = [\"${fence}roc\", \"x\", \"${fence}\"]\nlicense = \"MIT\"\n") == { ..none, fields: { ..none_fields, license: Ok("MIT") } }
expect read_text("example = \"${fence}roc\\nx\"\nlicense = \"MIT\"\n") == { ..none, fields: { ..none_fields, license: Ok("MIT") } }
expect read_text("example = \"\"\nlicense = \"MIT\"\n") == { ..none, fields: { ..none_fields, license: Ok("MIT") } }

# K4, M1: a template that is not valid, or of another type: absent. The other keys stay.
expect read_text("module_docs = \"http://a.org/{module}/\"\nexample = \"${fence}roc\\nx\\n${fence}\"\n") == { ..none, example: Ok("${fence}roc\nx\n${fence}") }
expect read_text("module_docs = \"https://a.org/docs/\"\n") == none
expect read_text("module_docs = [\"https://a.org/{module}/\"]\n") == none

# K5: only the root table counts (slice 320 P10). A key in a table is not the key.
expect read_text("[package]\nexample = \"${fence}roc\\nx\\n${fence}\"\nmodule_docs = \"https://a.org/{module}/\"\n") == none

# K5, P3, P4: a fault of the file makes all keys absent: not TOML, more than 16384 bytes.
expect read_text("example = \"${fence}roc\\nx\\n${fence}\"\nlicense = = =\n") == none
expect {
	head = "example = \"${fence}roc\\nx\\n${fence}\"\n#"
	sized = |n| "${head}${Str.repeat("c", n - head.count_utf8_bytes())}"
	read_text(sized(16384)).example == Ok("${fence}roc\nx\n${fence}") and read_text(sized(16385)) == none
}

# P1: a row when at least one key has a value: the example alone, the template alone, a field of slice 320 alone. No key: no row.
expect PackageMeta.file_has_any({ ..none, example: Ok("${fence}roc\nx\n${fence}") })
expect PackageMeta.file_has_any({ ..none, module_docs: Ok("https://a.org/{module}/") })
expect PackageMeta.file_has_any({ ..none, fields: { ..none_fields, tags: ["sql"] } })
expect !PackageMeta.file_has_any(none)

# ---- the archive read: the same keys from a tar, in each order (slice 320 P3) ----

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

header_block : Str, U64 -> List(U8)
header_block = |name, size| {
	before = field(name.to_utf8(), 100)
		.concat(octal(0o644, 7).append(0))
		.concat(octal(0, 7).append(0))
		.concat(octal(0, 7).append(0))
		.concat(octal(size, 11).append(0))
		.concat(octal(0, 11).append(0))
	after = ['0']
		.concat(field([], 100))
		.concat("ustar".to_utf8().append(0))
		.concat("00".to_utf8())
		.concat(List.repeat(0, 80))
		.concat(field([], 155))
		.concat(List.repeat(0, 12))
	sum = before.concat(List.repeat(32, 8)).concat(after).fold(0.U64, |acc, b| acc + b.to_u64())
	before.concat(octal(sum, 6)).concat([0, 32]).concat(after)
}

file : Str, Str -> List(U8)
file = |path, text| {
	data = text.to_utf8()
	header_block(path, data.len()).concat(data).concat(List.repeat(0, (512 - (data.len() % 512)) % 512))
}

tar_of : List(List(U8)) -> List(U8)
tar_of = |members| List.join(members).concat(List.repeat(0, 1024))

main_roc = file("main.roc", "package [Zeta] {}\n")

file_in : List(List(U8)), U64 -> PackageMeta.File
file_in = |members, size| {
	var $s = ArchiveRead.empty()
	for chunk in tar_of(members).chunks_of(size) {
		$s = if ($s.reading()) $s.push(chunk) else $s
	}
	ArchiveRead.file_of($s)
}

# K1, slice 320 P3: the file before and after `main.roc`, in chunks of 7 and 4096 bytes: the same keys.
expect file_in([file("package.toml", cli_file), main_roc], 7) == read_text(cli_file)
expect file_in([main_roc, file("package.toml", cli_file)], 4096) == read_text(cli_file)
expect file_in([main_roc, file("package.toml", cli_file)], 4096).example == Ok(cli_example)
expect file_in([main_roc], 4096) == none

# ---- F1, F2: the body of R-AP2 ----

art : Artifact.Row
art = { hash: "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE", kind: Package, exposed: ["Unicode"], platform_hash: Err(None), roc_pin: Err(None), size: 12345, deps: [], target_names: [] }

rel : Release.Row
rel = { log_index: 2, hash: "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE", group: "github.com/roc-lang/unicode/releases/download/{v}/", series: "4", version: "4.2.0", url: "https://github.com/roc-lang/unicode/releases/download/4.2.0/thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE.tar.zst", tag: Ok("4.2.0"), roc_version: Ok("0.1.0"), repo: Ok("roc-lang/unicode"), published_at: 1700000000000, yanked: Bool.False, yank_reason: Err(None), withdrawn: Err(None), provenance: ["oidc", "ingest"], kind: Err(None) }

repo : Reads.RepoItem
repo = { name: "roc-lang/unicode", state: Active, successor: Err(None), state_at: 1699999000000, owner_changed: Err(None) }

with_about = |about| { artifact: art, releases: [rel], repos: [repo], about }

sql_fields : PackageMeta.Fields
sql_fields = { description: Ok("A SQL toolkit"), tags: ["sql"], license: Ok("MIT"), docs: Ok("https://a.org") }

# F2: no row: the body of before. A file with no `example` and no `module_docs`: the body of slice 320, byte for byte (the ETag of an old row does not change).
expect Reads.artifact_body_file(with_about(Err(None))) == Reads.artifact_body({ artifact: art, releases: [rel], repos: [repo] })
expect Reads.artifact_body_file(with_about(Ok({ ..none, fields: sql_fields }))) == Reads.artifact_body_about(with_about(Ok(sql_fields)))

# F1: both keys, in alphabetical order between the other members. The text is JSON text (a line end is `\n`, a quote is `\"`).
expect {
	body = Reads.artifact_body_file(with_about(Ok({ fields: sql_fields, example: Ok("Run:\n\n${fence}roc\nx = \"a\"\n${fence}"), module_docs: Ok("https://a.org/{version}/{module}/") })))
	body.ends_with("\"about\":{\"description\":\"A SQL toolkit\",\"docs\":\"https://a.org\",\"example\":\"Run:\\n\\n${fence}roc\\nx = \\\"a\\\"\\n${fence}\",\"license\":\"MIT\",\"module_docs\":\"https://a.org/{version}/{module}/\",\"tags\":[\"sql\"]}}")
}

# F2: one key alone; the absent texts of slice 320 are still `null`.
expect {
	body = Reads.artifact_body_file(with_about(Ok({ ..none, module_docs: Ok("https://a.org/{module}/") })))
	body.ends_with("\"about\":{\"description\":null,\"docs\":null,\"license\":null,\"module_docs\":\"https://a.org/{module}/\",\"tags\":[]}}")
}

# F1, slice 320 P13: an old client ignores the new members and reads the same record.
expect {
	body = Reads.artifact_body_file(with_about(Ok({ fields: sql_fields, example: Ok("${fence}roc\nx\n${fence}"), module_docs: Ok("https://a.org/{module}/") })))
	Index.decode_detail(body).map_ok(|d| (d.artifact, d.releases.len(), d.repos.len())) == Ok((art, 1, 1))
}
