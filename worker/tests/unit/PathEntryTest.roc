import lib.ArchiveRead
import lib.Problem
import base58.Base58
import records.Artifact
import records.Code
import header.Header

PathEntryTest :: [].{}

# W0 tests of slice 314a (docs/slices/314a-path-entries.md; Registry R-PU38 rows 1, 7, 13, 14, 18, R-RE19; CLI R-H7; Design Q723).
# A path entry in the header of `main.roc` (an app, a package or a platform) is accepted when the conditions P2 to P9 hold, else 422 `not-a-candidate`.
# W0 has no zstd: the tests give tar bytes to `ArchiveRead.push` (as ArchiveReadTest) and compare the whole read. The `detail` texts are proposals (TW24).
# The shapes are small synthetic copies of joy 0.35.0 (the app), kai `machine` and kai `std` 0.0.13. No third-party bundle is committed.
# Red now: `resolve_path` is `crash "todo"`, and `read` gives `BadDep` for each path entry.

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

dir : Str -> List(U8)
dir = |path| header_block(path, '5', 0)

end2 : List(U8)
end2 = List.repeat(0, 1024)

# The tar of the members, in the given order.
tar_of : List(List(U8)) -> List(U8)
tar_of = |members| List.join(members).concat(end2)

mod_text = |name| "${name} :: [].{\n\tx : U64\n\tx = 1\n}\n"

# ---- the read of W0 (as ArchiveReadTest) ----

b58 : List(U8) -> Str
b58 = |bytes| Base58.encode(Crypto.BLAKE3.hash(bytes).to_bytes())

read_with : List(U8), U64, Str -> Try(Artifact.Row, ArchiveRead.Refusal)
read_with = |bytes, size, hash| {
	var $s = ArchiveRead.empty()
	for chunk in bytes.chunks_of(size) {
		match $s.count(chunk.len()) {
			Ok(s2) => {
				$s = if (s2.reading()) s2.push(chunk) else s2
			}

			Err(refusal) => return Err(refusal)
		}
	}
	$s.finish(Crypto.BLAKE3.hash(bytes).to_bytes(), hash)
}

read : List(U8) -> Try(Artifact.Row, ArchiveRead.Refusal)
read = |bytes| read_with(bytes, 4096, b58(bytes))

nac = |detail| Problem.new(NotACandidate, detail)

# The detail of the refusal of a read, as the Problem of the answer.
refused : List(U8), Str -> Bool
refused = |bytes, detail| read(bytes).map_err(ArchiveRead.problem) == Err(nac(detail))

# The read gives this row: the hash and the size are those of the bytes.
accepted : List(U8), Code.Kind, List(Str), List(Artifact.Dep) -> Bool
accepted = |bytes, kind, exposed, deps| read(bytes) == Ok({ hash: b58(bytes), kind, exposed, platform_hash: Err(None), roc_pin: Err(None), size: bytes.len(), deps, target_names: [] })

# The detail of a refusal of an entry that names a path (the file that holds the entry, the alias, the value as written).
pe : Str, Str, Str, Str -> Str
pe = |holder, alias, value, why| "${holder} has a path entry ${alias} (${value}): ${why}"

# ---- the URLs and the deps ----

semver_url = "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.0/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst"

# The same hash with another version text: it is NOT the same text as `semver_url` (P6).
semver_url_021 = "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i.tar.zst"

json_hash = "7Hc1J9u5WrD1NGTHxmFr6t3CQ4F9VXPUCyRcZ1HGnFno"

json_url = "https://github.com/t/json/releases/download/v0.25.1/${json_hash}.tar.zst"

plat_url = "https://github.com/t/plat/releases/download/1.2.3/3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe.tar.zst"

semver_dep = { alias: "semver", hash: "BzgH68Q1yBkg7F1ZpFsiEg73ZwkaBrFdcLpX2pUkay9i", group: "github.com/Karakatiza666/roc-semver/releases/download/{v}/", series: Ok("0.2"), version: Ok("0.2.0"), url: semver_url, is_platform: Bool.False }

json_dep = { alias: "json", hash: json_hash, group: "github.com/t/json/releases/download/v{v}/", series: Ok("0.25"), version: Ok("0.25.1"), url: json_url, is_platform: Bool.False }

pf_dep = { alias: "pf", hash: "3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe", group: "github.com/t/plat/releases/download/{v}/", series: Ok("1"), version: Ok("1.2.3"), url: plat_url, is_platform: Bool.True }

# ---- the headers ----

# One header entry line: `alias: "value",`, and the same with the word `platform`.
ent : Str, Str -> Str
ent = |alias, value| "\t${alias}: \"${value}\",\n"

plat_ent : Str, Str -> Str
plat_ent = |alias, value| "\t${alias}: platform \"${value}\",\n"

# The header of a package `Zeta` with the given entry lines.
pkg_h : List(Str) -> Str
pkg_h = |entries| "package [Zeta] {\n${Str.join_with(entries, "")}}\n"

# The header of a nested package that has no entry (the shape of `runtime/main.roc` of joy and `services/main.roc` of kai machine).
bare = |name| "package [${name}] {}\n"

# The package of one path entry `util: "util/main.roc"` and its nested file, in the order of the argument.
util_entry = ent("util", "util/main.roc")

util_main = file("util/main.roc", bare("Util"))

util_mod = file("util/Util.roc", mod_text("Util"))

# A package bundle: `main.roc` has the entries, the other members follow it (as `roc bundle` writes them).
pkg_with : List(Str), List(List(U8)) -> List(U8)
pkg_with = |entries, others| tar_of([file("main.roc", pkg_h(entries)), file("Zeta.roc", mod_text("Zeta"))].concat(others))

# The detail of a URL that main.roc has not (P6): the file and the alias of the URL entry in the nested header.
hidden : Str, Str, Str -> Str
hidden = |file_name, alias, url| "${file_name} has a header entry ${alias} with the URL ${url} that main.roc does not have: a path entry must hide no URL"

# ---- P2: condition 1, the path stays in the bundle (resolve_path) ----

# P2 R-H7 Design Q723 (3): a relative path is resolved from the directory of the header file. `.` and `..` parts go away. The result has no `.` and no `..` part.
expect {
	got = [
		ArchiveRead.resolve_path("main.roc", "util/main.roc"),
		ArchiveRead.resolve_path("main.roc", "./util/main.roc"),
		ArchiveRead.resolve_path("main.roc", "sub/../util/main.roc"),
		ArchiveRead.resolve_path("main.roc", "a/b/../../c/main.roc"),
		ArchiveRead.resolve_path("a/b/main.roc", "x.roc"),
		ArchiveRead.resolve_path("a/b/main.roc", "../c/main.roc"),
		ArchiveRead.resolve_path("a/b/main.roc", "../../model/main.roc"),
	]
	got == [Ok("util/main.roc"), Ok("util/main.roc"), Ok("util/main.roc"), Ok("c/main.roc"), Ok("a/b/x.roc"), Ok("a/c/main.roc"), Ok("model/main.roc")]
}

# P2: a `..` that goes above the root of the bundle is `Leaves`, also after a `..` that stayed inside, and also from a nested header (kai std has `../../model/main.roc` from 2 dirs down: that stays).
expect {
	got = [
		ArchiveRead.resolve_path("main.roc", "../util/main.roc"),
		ArchiveRead.resolve_path("main.roc", ".."),
		ArchiveRead.resolve_path("main.roc", "a/../../util/main.roc"),
		ArchiveRead.resolve_path("main.roc", "./../util/main.roc"),
		ArchiveRead.resolve_path("a/main.roc", "../../x/main.roc"),
		ArchiveRead.resolve_path("a/b/main.roc", "../../../x/main.roc"),
	]
	got == [Err(Leaves), Err(Leaves), Err(Leaves), Err(Leaves), Err(Leaves), Err(Leaves)]
}

# P2: a path that starts with `/` is `Absolute`.
expect {
	got = [
		ArchiveRead.resolve_path("main.roc", "/etc/util/main.roc"),
		ArchiveRead.resolve_path("a/main.roc", "/main.roc"),
	]
	got == [Err(Absolute), Err(Absolute)]
}

# ---- P1, P11: what a path entry is not (header_fields, the header of main.roc alone) ----

# P1 R-PU38 row 13, 14: a path entry has no `deps` row, no platform hash and no pin. The other entries keep their order. This holds for each kind.
expect {
	pkg_r = ArchiveRead.header_fields(pkg_h([ent("json", json_url), util_entry, ent("semver", semver_url)]).to_utf8())
	app_r = ArchiveRead.header_fields("app [main!] {\n${ent("joy_runtime", "runtime/main.roc")}${ent("json", json_url)}}\n\nmain! = |_args| Ok({})\n".to_utf8())
	pkg_r == Ok({ kind: Package, exposed: ["Zeta"], platform_hash: Err(None), roc_pin: Err(None), deps: [json_dep, semver_dep] })
		and app_r == Ok({ kind: App, exposed: [], platform_hash: Err(None), roc_pin: Err(None), deps: [json_dep] })
}

# P1: a path entry beside `roc` and the platform URL of an app: the pin and the platform hash are as before.
expect {
	text = "app [main!] {\n${plat_ent("pf", plat_url)}${ent("joy_runtime", "runtime/main.roc")}${ent("roc", "0.1.0")}}\n\nmain! = |_args| Ok({})\n"
	ArchiveRead.header_fields(text.to_utf8()) == Ok({ kind: App, exposed: [], platform_hash: Ok("3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe"), roc_pin: Ok("0.1.0"), deps: [] })
}

# P1 R-PU38 row 14 (kept): an entry that starts with `http://` is a URL entry, not a path entry. It is still refused as a bad dep.
expect
	ArchiveRead.header_fields(pkg_h([ent("util", "http://github.com/t/u/releases/download/1.0.0/${json_hash}.tar.zst")]).to_utf8())
		== Err(BadDep({ alias: "util", url: "http://github.com/t/u/releases/download/1.0.0/${json_hash}.tar.zst" }))

# ---- P3 to P5: a path entry that holds, the whole read ----

# P3 P4 R-PU38 row 14 (replaced): the entry names a file member whose header is `package`. The row has the deps of main.roc only: the path entry is no dep.
expect {
	bytes = pkg_with([ent("semver", semver_url), util_entry], [util_main, util_mod])
	accepted(bytes, Package, ["Zeta"], [semver_dep])
}

# P2 P3: a `..` that stays in the bundle, a leading `./`, and a nested file with no dir member and with a dir member.
expect {
	a = pkg_with([ent("util", "sub/../util/main.roc")], [util_main])
	b = pkg_with([ent("util", "./util/main.roc")], [util_main])
	c = pkg_with([ent("util", "util/main.roc")], [dir("util/"), util_main])
	[a, b, c].all(|bytes| accepted(bytes, Package, ["Zeta"], []))
}

# P10: the nested header comes before `main.roc` in the archive, between its members, or after them. The result is the same, for chunks of 7, 512 and 4096 bytes.
expect {
	entries = [ent("semver", semver_url), util_entry]
	main = file("main.roc", pkg_h(entries))
	zeta = file("Zeta.roc", mod_text("Zeta"))
	before = tar_of([util_main, util_mod, main, zeta])
	between = tar_of([zeta, util_main, main, util_mod])
	after = tar_of([main, zeta, util_mod, util_main])
	want = |bytes| Ok({ hash: b58(bytes), kind: Package, exposed: ["Zeta"], platform_hash: Err(None), roc_pin: Err(None), size: bytes.len(), deps: [semver_dep], target_names: [] })
	[before, between, after].all(|bytes| [7, 512, 4096].all(|n| read_with(bytes, n, b58(bytes)) == want(bytes)))
}

# P10: the nested header comes before `main.roc`, and the path entry is refused. The same text as when it comes after (the order of the members never changes the answer).
expect {
	text = pe("main.roc", "util", "util/main.roc", "the file util/main.roc has an app header, not a package header")
	app_nested = file("util/main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n")
	main = file("main.roc", pkg_h([util_entry]))
	zeta = file("Zeta.roc", mod_text("Zeta"))
	refused(tar_of([app_nested, main, zeta]), text) and refused(tar_of([main, zeta, app_nested]), text)
}

# P5 R-PU38 row 18: the entry has the word `platform`: refused, also when the file is a package. A package header and an app header, also in a nested file.
expect {
	text = pe("main.roc", "pf", "util/main.roc", "the entry has the word platform: a path entry names a package, not a platform")
	in_pkg = pkg_with([plat_ent("pf", "util/main.roc")], [util_main])
	in_app = tar_of([file("main.roc", "app [main!] {\n${plat_ent("pf", "util/main.roc")}}\n\nmain! = |_args| Ok({})\n"), util_main])
	refused(in_pkg, text) and refused(in_app, text)
}

# P5: the same, in a nested header: the holder of the entry is the nested file.
expect {
	main = pkg_with([util_entry], [file("util/main.roc", "package [Util] {\n${plat_ent("pf", "../w/main.roc")}}\n"), file("w/main.roc", bare("W"))])
	refused(main, pe("util/main.roc", "pf", "../w/main.roc", "the entry has the word platform: a path entry names a package, not a platform"))
}

# ---- P2: condition 1 in the read ----

# P2: an absolute path, and a path that leaves the bundle: refused. A `..` that leaves is refused also when the file at the other place would be in the bundle.
expect {
	abs = pkg_with([ent("util", "/util/main.roc")], [util_main])
	up = pkg_with([ent("util", "../util/main.roc")], [util_main])
	mid = pkg_with([ent("util", "a/../../util/main.roc")], [util_main])
	refused(abs, pe("main.roc", "util", "/util/main.roc", "the path is not relative"))
		and refused(up, pe("main.roc", "util", "../util/main.roc", "the path leaves the bundle"))
		and refused(mid, pe("main.roc", "util", "a/../../util/main.roc", "the path leaves the bundle"))
}

# P2 P7: a nested header: a path that leaves the bundle from its own directory is refused. The check starts from the directory of the nested file, not from the root.
expect {
	nested = file("a/b/main.roc", "package [B] {\n${ent("up", "../../../x/main.roc")}}\n")
	refused(pkg_with([ent("b", "a/b/main.roc")], [nested]), pe("a/b/main.roc", "up", "../../../x/main.roc", "the path leaves the bundle"))
}

# ---- P3: condition 2, a file member ----

# P3: no member at the path (the path stays in the bundle): refused, the detail names the resolved path.
expect {
	missing = pkg_with([ent("util", "./util/main.roc")], [util_mod])
	refused(missing, pe("main.roc", "util", "./util/main.roc", "the bundle has no file util/main.roc"))
}

# P3: a dir member is not a file (the entry names the dir). A dir with files below it is a dir too.
expect {
	d = pkg_with([ent("util", "util")], [dir("util/"), util_main])
	refused(d, pe("main.roc", "util", "util", "util is a directory, not a file"))
}

# P3: a nested path entry to a missing file: the holder is the nested file.
expect {
	nested = file("util/main.roc", "package [Util] {\n${ent("gone", "gone/main.roc")}}\n")
	refused(pkg_with([util_entry], [nested]), pe("util/main.roc", "gone", "gone/main.roc", "the bundle has no file util/gone/main.roc"))
}

# ---- P4: condition 3, the header of the file is `package` ----

# P4: an app, a platform, a plain module and a text that is no module: refused, with the reason of the header (the texts of `BadHeader`).
expect {
	app_f = file("util/main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n")
	plat_f = file("util/main.roc", "platform \"\"\n\trequires {\n\t\tmain! : List(Str) => Try({}, [Exit(I32)])\n\t}\n\texposes [Stdout]\n\tpackages {}\n\tprovides { \"roc_main\": main_for_host! }\n\ttargets: {\n\t\tfiles: \"targets/\",\n\t\texe: { x64mac: [\"libhost.a\", app] },\n\t}\n")
	mod_f = file("util/main.roc", "module [x]\n\nx = 1\n")
	bad_text = "package [Util"
	bad_at = match Header.parse(bad_text) {
		Err(BadHeader({ offset })) => offset.to_str()
		_ => "none"
	}
	bad_f = file("util/main.roc", bad_text)
	bin_f = bytes_file("util/main.roc", [0xff, 0xfe, 0x00])
	t = |why| pe("main.roc", "util", "util/main.roc", why)
	refused(pkg_with([util_entry], [app_f]), t("the file util/main.roc has an app header, not a package header"))
		and refused(pkg_with([util_entry], [plat_f]), t("the file util/main.roc has a platform header, not a package header"))
		and refused(pkg_with([util_entry], [mod_f]), t("the file util/main.roc has no valid header: it starts with no app, package or platform header"))
		and refused(pkg_with([util_entry], [bin_f]), t("the file util/main.roc has no valid header: it is not UTF-8"))
		and refused(pkg_with([util_entry], [bad_f]), t("the file util/main.roc has no valid header: the header stops to be valid at byte ${bad_at}"))
}

# P4: an app main.roc with a path entry to an app, and a platform main.roc with a path entry to a platform: refused (the kind of main.roc does not matter).
expect {
	app_main = tar_of([file("main.roc", "app [main!] {\n${util_entry}}\n\nmain! = |_args| Ok({})\n"), file("util/main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n")])
	refused(app_main, pe("main.roc", "util", "util/main.roc", "the file util/main.roc has an app header, not a package header"))
}

# ---- P6: condition 4, nothing hidden ----

# P6 R-H7, R-AP17: each URL of a nested header is in the header of main.roc, as the same text. Then the nested file is accepted, and the deps are the deps of main.roc only (in its order, each once).
expect {
	nested = file("util/main.roc", "package [Util] {\n${ent("semver", semver_url)}${ent("json", json_url)}}\n")
	bytes = pkg_with([ent("json", json_url), util_entry, ent("semver", semver_url)], [nested])
	accepted(bytes, Package, ["Zeta"], [json_dep, semver_dep])
}

# P6: a URL that main.roc has not: refused. The detail names the nested file, the alias there and the URL.
expect {
	nested = file("util/main.roc", "package [Util] {\n${ent("json", json_url)}}\n")
	refused(pkg_with([ent("semver", semver_url), util_entry], [nested]), "util/main.roc has a header entry json with the URL ${json_url} that main.roc does not have: a path entry must hide no URL")
}

# P6: the same hash with another version text is another text: refused.
expect {
	nested = file("util/main.roc", "package [Util] {\n${ent("semver", semver_url_021)}}\n")
	refused(pkg_with([ent("semver", semver_url), util_entry], [nested]), "util/main.roc has a header entry semver with the URL ${semver_url_021} that main.roc does not have: a path entry must hide no URL")
}

# P6: the platform URL of main.roc counts as a URL of main.roc (kai std: the nested headers have only the platform URL).
expect {
	nested = file("util/main.roc", "package [Util] {\n${plat_ent("pf", plat_url)}}\n")
	main_h = "package [Zeta] {\n${plat_ent("pf", plat_url)}${util_entry}}\n"
	accepted(tar_of([file("main.roc", main_h), file("Zeta.roc", mod_text("Zeta")), nested]), Package, ["Zeta"], [pf_dep])
}

# P6: a nested header with a URL in a header of a nested file two levels down: the same check (all URLs of all nested files).
expect {
	deep = file("a/b/main.roc", "package [B] {\n${ent("json", json_url)}}\n")
	mid = file("a/main.roc", "package [A] {\n${ent("b", "b/main.roc")}}\n")
	refused(pkg_with([ent("a", "a/main.roc")], [mid, deep]), "a/b/main.roc has a header entry json with the URL ${json_url} that main.roc does not have: a path entry must hide no URL")
}

# ---- P7: condition 5, nested path entries, each file once ----

# P7: a chain of nested path entries (a, then b from a, then c from b), each from its own directory, is accepted.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("b", "../b/main.roc")}}\n")
	b = file("b/main.roc", "package [B] {\n${ent("c", "c/main.roc")}}\n")
	c = file("b/c/main.roc", bare("C"))
	accepted(pkg_with([ent("a", "a/main.roc")], [a, b, c]), Package, ["Zeta"], [])
}

# P7: the entry of a nested file names main.roc (a cycle through the first file), and 2 nested files name each other: accepted. Each file is read once.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("root", "../main.roc")}${ent("b", "../b/main.roc")}}\n")
	b = file("b/main.roc", "package [B] {\n${ent("a", "../a/main.roc")}}\n")
	accepted(pkg_with([ent("a", "a/main.roc")], [a, b]), Package, ["Zeta"], [])
}

# P7: a file named by 2 entries (2 aliases of main.roc, and a spelling with `..`), and a file named by 2 nested files (a diamond): accepted, read once.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("u", "../util/main.roc")}}\n")
	b = file("b/main.roc", "package [B] {\n${ent("u", "../util/main.roc")}}\n")
	entries = [ent("u1", "util/main.roc"), ent("u2", "./util/../util/main.roc"), ent("a", "a/main.roc"), ent("b", "b/main.roc")]
	accepted(pkg_with(entries, [util_main, a, b]), Package, ["Zeta"], [])
}

# P7: the path of a nested entry is a path of the bundle: a cycle does not hide a fault. The fault of a file in the cycle is still found.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("b", "../b/main.roc")}}\n")
	b = file("b/main.roc", "package [B] {\n${ent("a", "../a/main.roc")}${ent("gone", "../gone/main.roc")}}\n")
	refused(pkg_with([ent("a", "a/main.roc")], [a, b]), pe("b/main.roc", "gone", "../gone/main.roc", "the bundle has no file gone/main.roc"))
}

# ---- P8, P9: condition 6, limits ----

# A package with `n` path entries `m1` to `mn`, each to its own nested file `m<i>/main.roc`.
many : U64 -> List(U8)
many = |n| {
	var $entries = []
	var $files = []
	for i in 1.U64..=n {
		name = "m${i.to_str()}"
		$entries = $entries.append(ent(name, "${name}/main.roc"))
		$files = $files.append(file("${name}/main.roc", bare("M${i.to_str()}")))
	}
	pkg_with($entries, $files)
}

# P8: 32 nested headers pass, 33 do not. The detail names the entry of the 33rd nested file.
expect accepted(many(32), Package, ["Zeta"], [])

expect refused(many(33), pe("main.roc", "m33", "m33/main.roc", "more than 32 nested headers"))

# P8: a file that 2 entries name counts once: 32 files named by 33 entries pass.
expect {
	var $entries = [ent("again", "m1/main.roc")]
	var $files = []
	for i in 1.U64..=32 {
		name = "m${i.to_str()}"
		$entries = $entries.append(ent(name, "${name}/main.roc"))
		$files = $files.append(file("${name}/main.roc", bare("M${i.to_str()}")))
	}
	accepted(pkg_with($entries, $files), Package, ["Zeta"], [])
}

# P8: the count is for all nested headers, not for one header: 19 entries and `a` in main.roc are 20 files, and 13 entries in `a` are 13 more: 33. `a` is the last entry of main.roc, so the 33rd file is the last entry of `a` in a walk of any order.
expect {
	var $main_entries = []
	var $a_entries = []
	var $files = []
	for i in 1.U64..=19 {
		name = "m${i.to_str()}"
		$main_entries = $main_entries.append(ent(name, "${name}/main.roc"))
		$files = $files.append(file("${name}/main.roc", bare("M${i.to_str()}")))
	}
	$main_entries = $main_entries.append(ent("a", "a/main.roc"))
	for i in 20.U64..=32 {
		name = "m${i.to_str()}"
		$a_entries = $a_entries.append(ent(name, "../${name}/main.roc"))
		$files = $files.append(file("${name}/main.roc", bare("M${i.to_str()}")))
	}
	a = file("a/main.roc", "package [A] {\n${Str.join_with($a_entries, "")}}\n")
	refused(pkg_with($main_entries, [a].concat($files)), pe("a/main.roc", "m32", "../m32/main.roc", "more than 32 nested headers"))
}

# P9: a nested header of exactly 1 MiB (1048576 bytes) passes, one of 1048577 bytes is refused. The header file is the text and spaces after it.
expect {
	head = bare("Util").to_utf8()
	ok_file = bytes_file("util/main.roc", head.concat(List.repeat(32, 1048576 - head.len())))
	big_file = bytes_file("util/main.roc", head.concat(List.repeat(32, 1048577 - head.len())))
	accepted(pkg_with([util_entry], [ok_file]), Package, ["Zeta"], [])
		and refused(pkg_with([util_entry], [big_file]), pe("main.roc", "util", "util/main.roc", "the file util/main.roc has 1048577 bytes, more than the header limit of 1048576 bytes"))
}

# P9, P10: the same refusal when the big nested header comes before main.roc in the archive.
expect {
	head = bare("Util").to_utf8()
	big_file = bytes_file("util/main.roc", head.concat(List.repeat(32, 1048577 - head.len())))
	main = file("main.roc", pkg_h([util_entry]))
	refused(tar_of([big_file, main, file("Zeta.roc", mod_text("Zeta"))]), pe("main.roc", "util", "util/main.roc", "the file util/main.roc has 1048577 bytes, more than the header limit of 1048576 bytes"))
}

# ---- P11: what does not change ----

# P11 R-PU38 row 5: a file that no entry names is never read as a header. A big module (2 MiB) and a `main.roc` below a dir that is not UTF-8 are no reason to refuse.
expect {
	big = bytes_file("Big.roc", List.repeat(32, 2097152))
	junk = bytes_file("other/main.roc", [0xff, 0xfe, 0x00])
	accepted(pkg_with([ent("semver", semver_url), util_entry], [util_main, big, junk]), Package, ["Zeta"], [semver_dep])
}

# P11 R-PU38 row 14: a release with no path entry is read as before (the row of ArchiveReadTest).
expect accepted(pkg_with([ent("semver", semver_url)], []), Package, ["Zeta"], [semver_dep])

# P11 R-PU38 row 14: `http://` and a URL with no hash are still refused with the text of a bad dep.
expect {
	http = "http://github.com/t/u/releases/download/1.0.0/${json_hash}.tar.zst"
	nohash = "https://github.com/t/u/releases/download/1.0.0/main.roc"
	refused(pkg_with([ent("util", http)], []), "main.roc has a header entry util that is not a package URL with a hash: ${http}")
		and refused(pkg_with([ent("util", nohash)], []), "main.roc has a header entry util that is not a package URL with a hash: ${nohash}")
}

# P11 R-PU38 row 9: the order of the refusals. A hash that is not the hash of the URL comes first (before a path fault), and the first refusal in stream order (a bad member path) before the path fault.
expect {
	bad = pkg_with([ent("util", "../util/main.roc")], [util_main])
	with_bad_member = pkg_with([ent("util", "../util/main.roc")], [file("src/../x.roc", "x")])
	wrong = "C6Jtcve7FRNtkwgmuyRBJnZfJyTrfJWhDcLp6gk4w4Gz"
	read_with(bad, 4096, wrong) == Err(HashMismatch({ expected: wrong, actual: b58(bad) }))
		and read(with_bad_member) == Err(BadPath({ path: "src/../x.roc", problem: ParentDir }))
}

# ---- P12: the three real shapes ----

# P12 joy 0.35.0: the app has `http`, `joy_runtime: "runtime/main.roc"`, `pf` and `weaver`, and `runtime/main.roc` is `package [JoyRuntime] {}`. Accepted: the deps are `http` and `weaver`, the platform hash is that of `pf`.
expect {
	header = "app [main!] {\n${ent("http", json_url)}${ent("joy_runtime", "runtime/main.roc")}${plat_ent("pf", plat_url)}${ent("weaver", semver_url)}}\n\nmain! = |_args| Ok({})\n"
	runtime = [dir("runtime/"), file("runtime/main.roc", bare("JoyRuntime"))]
	a = tar_of([file("main.roc", header), file("Helper.roc", mod_text("Helper"))].concat(runtime))
	b = tar_of(runtime.concat([file("main.roc", header), file("Helper.roc", mod_text("Helper"))]))
	want = |bytes| Ok({ hash: b58(bytes), kind: App, exposed: [], platform_hash: Ok("3wQ1i3oJpeXzvm6Sdb7KsQRrxmGiz2Rn4WpTnZcbXtfe"), roc_pin: Err(None), size: bytes.len(), deps: [{ ..json_dep, alias: "http" }, { ..semver_dep, alias: "weaver" }], target_names: [] })
	read(a) == want(a) and read(b) == want(b)
}

# P12 kai `machine` 0.0.13: the package has `services: "services/main.roc"`, and that file is `package [Caddy] {}`.
expect {
	header = "package [Machine] {\n${ent("json", json_url)}${ent("services", "services/main.roc")}}\n"
	bytes = tar_of([file("main.roc", header), file("Machine.roc", mod_text("Machine")), file("services/main.roc", bare("Caddy")), file("services/Caddy.roc", mod_text("Caddy"))])
	accepted(bytes, Package, ["Machine"], [json_dep])
}

# P12 kai `std` 0.0.13: the nested headers have the platform URL only, and main.roc has it too. A nested header has `../../model/main.roc` (from `api/v1/`, it stays in the bundle).
expect {
	pf = plat_ent("pf", plat_url)
	header = "package [Std] {\n${pf}${ent("model", "model/main.roc")}${ent("api", "api/v1/main.roc")}}\n"
	model = file("model/main.roc", "package [Model] {\n${pf}}\n")
	api = file("api/v1/main.roc", "package [Api] {\n${pf}${ent("model", "../../model/main.roc")}}\n")
	a = tar_of([file("main.roc", header), file("Std.roc", mod_text("Std")), model, api])
	b = tar_of([api, model, file("main.roc", header), file("Std.roc", mod_text("Std"))])
	accepted(a, Package, ["Std"], [pf_dep]) and accepted(b, Package, ["Std"], [pf_dep])
}

# P12: a platform whose header has a path entry (`packages { util: "util/main.roc" }`) is accepted; its targets are as before.
expect {
	header = "platform \"\"\n\trequires {\n\t\tmain! : List(Str) => Try({}, [Exit(I32)])\n\t}\n\texposes [Stdout]\n\tpackages {\n\t\tutil: \"util/main.roc\",\n\t}\n\tprovides { \"roc_main\": main_for_host! }\n\ttargets: {\n\t\tfiles: \"targets/\",\n\t\texe: { x64mac: [\"libhost.a\", app] },\n\t}\n"
	bytes = tar_of([file("main.roc", header), file("Stdout.roc", mod_text("Stdout")), util_main, dir("targets/"), file("targets/x64mac/libhost.a", "a")])
	read(bytes) == Ok({ hash: b58(bytes), kind: Platform, exposed: ["Stdout"], platform_hash: Err(None), roc_pin: Err(None), size: bytes.len(), deps: [], target_names: ["x64mac"] })
}

# ================= answers of 2026-12-19 (docs/slices/314a-path-entries.md section 8) =================

# The detail of a bad dep (R-PU38 row 14) in a nested header: the holder is the nested file.
bad_dep_in : Str, Str, Str -> Str
bad_dep_in = |holder, alias, url| "${holder} has a header entry ${alias} that is not a package URL with a hash: ${url}"

# ---- P2 (Q314a-2): a backslash and a drive letter ----

# P2: a path with a backslash is `Backslash`. A path that starts with a drive letter (`C:/x`, `C:x`) is `DriveLetter`. (`C:\x` has both: the text is a question, no case.)
expect {
	got = [
		ArchiveRead.resolve_path("main.roc", "..\\util\\main.roc"),
		ArchiveRead.resolve_path("main.roc", "util\\main.roc"),
		ArchiveRead.resolve_path("a/main.roc", "..\\x.roc"),
		ArchiveRead.resolve_path("main.roc", "C:/x/main.roc"),
		ArchiveRead.resolve_path("main.roc", "C:x/main.roc"),
		ArchiveRead.resolve_path("main.roc", "z:/main.roc"),
	]
	got == [Err(Backslash), Err(Backslash), Err(Backslash), Err(DriveLetter), Err(DriveLetter), Err(DriveLetter)]
}

# P2: the read refuses them, in main.roc and in a nested header, with the texts of the answer.
expect {
	t = |value, why| pe("main.roc", "util", value, why)
	nested = file("a/main.roc", "package [A] {\n${ent("up", "..\\x\\main.roc")}}\n")
	refused(pkg_with([ent("util", "..\\util\\main.roc")], [util_main]), t("..\\util\\main.roc", "the path has a backslash"))
		and refused(pkg_with([ent("util", "C:/util/main.roc")], [util_main]), t("C:/util/main.roc", "the path starts with a drive letter"))
		and refused(pkg_with([ent("util", "C:util/main.roc")], [util_main]), t("C:util/main.roc", "the path starts with a drive letter"))
		and refused(pkg_with([ent("a", "a/main.roc")], [nested]), pe("a/main.roc", "up", "..\\x\\main.roc", "the path has a backslash"))
}

# ---- P3 (Q314a-3): exact case ----

# P3: `Util/main.roc` does not name the member `util/main.roc`. The member with the same case is found.
expect {
	upper = pkg_with([ent("util", "Util/main.roc")], [util_main])
	nested = pkg_with([ent("a", "a/main.roc")], [file("a/main.roc", "package [A] {\n${ent("u", "../Util/main.roc")}}\n"), util_main])
	refused(upper, pe("main.roc", "util", "Util/main.roc", "the bundle has no file Util/main.roc"))
		and refused(nested, pe("a/main.roc", "u", "../Util/main.roc", "the bundle has no file Util/main.roc"))
		and accepted(pkg_with([ent("util", "Util/main.roc")], [file("Util/main.roc", bare("Util"))]), Package, ["Zeta"], [])
}

# ---- P1, P6 (Q314a-4): values with `://` and the empty value ----

# P1 R-PU38 row 14 (kept, green now): in main.roc a value with `://` that is not https and the empty value are not a path: a bad dep.
expect {
	ftp = "ftp://x/y"
	file_url = "file:///x"
	refused(pkg_with([ent("util", ftp)], []), "main.roc has a header entry util that is not a package URL with a hash: ${ftp}")
		and refused(pkg_with([ent("util", file_url)], []), "main.roc has a header entry util that is not a package URL with a hash: ${file_url}")
		and refused(pkg_with([ent("util", "")], []), "main.roc has a header entry util that is not a package URL with a hash: ")
}

# P1 (green now): the same at the level of `header_fields`.
expect {
	got = ["ftp://x/y", "file:///x", ""].map(|u| ArchiveRead.header_fields(pkg_h([ent("util", u)]).to_utf8()))
	got == [Err(BadDep({ alias: "util", url: "ftp://x/y" })), Err(BadDep({ alias: "util", url: "file:///x" })), Err(BadDep({ alias: "util", url: "" }))]
}

# P6: in a nested header a value with `://` is a URL: it must be in main.roc. Here it is not: refused with the text of a hidden URL. The empty value is a bad dep of the nested file.
expect {
	nest = |value| pkg_with([util_entry], [file("util/main.roc", "package [Util] {\n${ent("x", value)}}\n")])
	refused(nest("ftp://x/y"), hidden("util/main.roc", "x", "ftp://x/y"))
		and refused(nest("file:///x"), hidden("util/main.roc", "x", "file:///x"))
		and refused(nest(""), bad_dep_in("util/main.roc", "x", ""))
}

# ---- P6 (Q314a-5): the alias does not matter, also for a platform entry ----

# P6: the nested header has the URL of main.roc under another alias, as a platform entry, or as a plain entry where main.roc has a platform entry.
expect {
	main_plain = ent("std", plat_url)
	nested_plat = file("util/main.roc", "package [Util] {\n${plat_ent("pf", plat_url)}}\n")
	a = pkg_with([main_plain, util_entry], [nested_plat])
	main_plat = plat_ent("pf", plat_url)
	nested_plain = file("util/main.roc", "package [Util] {\n${ent("other", plat_url)}}\n")
	b = pkg_with([main_plat, util_entry], [nested_plain])
	accepted(a, Package, ["Zeta"], [{ ..pf_dep, alias: "std", is_platform: Bool.False }])
		and accepted(b, Package, ["Zeta"], [pf_dep])
}

# ---- P6 (Q314a-8): a nested `roc` entry ----

# P6: a nested `roc` pin that is not a URL is ignored. A nested `roc` entry with a URL that main.roc has not is refused. With a URL that main.roc has: accepted.
expect {
	pin = pkg_with([util_entry], [file("util/main.roc", "package [Util] {\n${ent("roc", "0.1.0")}}\n")])
	url_hidden = pkg_with([util_entry], [file("util/main.roc", "package [Util] {\n${ent("roc", json_url)}}\n")])
	url_in_main = pkg_with([ent("json", json_url), util_entry], [file("util/main.roc", "package [Util] {\n${ent("roc", json_url)}}\n")])
	accepted(pin, Package, ["Zeta"], [])
		and refused(url_hidden, hidden("util/main.roc", "roc", json_url))
		and accepted(url_in_main, Package, ["Zeta"], [json_dep])
}

# ---- P4 (Q314a-6, Q314a-9): an app main.roc, the name of the file ----

# P4: a nested file that names an app `main.roc` (a cycle to an app) is refused. Also a platform `main.roc`.
expect {
	app_main = tar_of([file("main.roc", "app [main!] {\n${ent("a", "a/main.roc")}}\n\nmain! = |_args| Ok({})\n"), file("a/main.roc", "package [A] {\n${ent("root", "../main.roc")}}\n")])
	refused(app_main, pe("a/main.roc", "root", "../main.roc", "the file main.roc has an app header, not a package header"))
}

# P4 (Q314a-9): a package file with another name that ends with `.roc` is accepted. A file that does not end with `.roc` is refused, also when its text is a package header.
expect {
	named = pkg_with([ent("util", "util/Util.roc")], [file("util/Util.roc", bare("Util"))])
	txt = pkg_with([ent("util", "util/main.txt")], [file("util/main.txt", bare("Util"))])
	accepted(named, Package, ["Zeta"], [])
		and refused(txt, pe("main.roc", "util", "util/main.txt", "the file util/main.txt is not a .roc file"))
}

# ---- P7 (Q314a-7): the order of faults ----

# P7: entries in header order, the first fault wins: 2 bad entries in main.roc.
expect {
	bytes = pkg_with([ent("b", "../x/main.roc"), ent("a", "gone/main.roc")], [])
	refused(bytes, pe("main.roc", "b", "../x/main.roc", "the path leaves the bundle"))
}

# P7: breadth first. `a` names a file with a missing path entry, `b` names an app file. Both are named by main.roc, so the fault of `b` (P4) comes before the fault in the file of `a`.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("gone", "../gone/main.roc")}}\n")
	b = file("b/main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n")
	refused(pkg_with([ent("a", "a/main.roc"), ent("b", "b/main.roc")], [a, b]), pe("main.roc", "b", "b/main.roc", "the file b/main.roc has an app header, not a package header"))
}

# P7: files in the order in which they are named. The file of `a` is read before the file of `b`, so the fault of the nested entry of `a` comes before the one of `b`, whatever the order in the archive.
expect {
	a = file("a/main.roc", "package [A] {\n${ent("ga", "../ga/main.roc")}}\n")
	b = file("b/main.roc", "package [B] {\n${ent("gb", "../gb/main.roc")}}\n")
	want = pe("a/main.roc", "ga", "../ga/main.roc", "the bundle has no file ga/main.roc")
	refused(pkg_with([ent("a", "a/main.roc"), ent("b", "b/main.roc")], [a, b]), want)
		and refused(pkg_with([ent("a", "a/main.roc"), ent("b", "b/main.roc")], [b, a]), want)
}

# P7: inside one entry the order is P5, P2, P3, P9, P4, P8. Each pair below has 2 faults in one entry, and the first one wins.
expect {
	# P5 before P2: the platform word and a path that leaves
	p5_p2 = pkg_with([plat_ent("pf", "../x/main.roc")], [])
	# P5 before P3: the platform word and a missing file
	p5_p3 = pkg_with([plat_ent("pf", "gone/main.roc")], [])
	# P2 before P3 is the same case as P2 (a path that leaves has no file in the bundle)
	# P9 before P4: a file of 1048577 bytes that is also an app header
	head = "app [main!] {}\n\nmain! = |_args| Ok({})\n".to_utf8()
	big_app = bytes_file("util/main.roc", head.concat(List.repeat(32, 1048577 - head.len())))
	p9_p4 = pkg_with([util_entry], [big_app])
	# P3 before P4 is trivial. P4 before P8: the 33rd file is an app header
	var $entries = []
	var $files = []
	for i in 1.U64..=32 {
		name = "m${i.to_str()}"
		$entries = $entries.append(ent(name, "${name}/main.roc"))
		$files = $files.append(file("${name}/main.roc", bare("M${i.to_str()}")))
	}
	p4_p8 = pkg_with($entries.append(ent("m33", "m33/main.roc")), $files.append(file("m33/main.roc", "app [main!] {}\n\nmain! = |_args| Ok({})\n")))
	refused(p5_p2, pe("main.roc", "pf", "../x/main.roc", "the entry has the word platform: a path entry names a package, not a platform"))
		and refused(p5_p3, pe("main.roc", "pf", "gone/main.roc", "the entry has the word platform: a path entry names a package, not a platform"))
		and refused(p9_p4, pe("main.roc", "util", "util/main.roc", "the file util/main.roc has 1048577 bytes, more than the header limit of 1048576 bytes"))
		and refused(p4_p8, pe("main.roc", "m33", "m33/main.roc", "the file m33/main.roc has an app header, not a package header"))
}

# P7: a URL entry is checked at its place in the header. A bad path entry before a bad URL entry: the path text. The other order: the text of the bad dep.
expect {
	http = "http://github.com/t/u/releases/download/1.0.0/${json_hash}.tar.zst"
	path_first = pkg_with([util_entry, ent("bad", http)], [])
	url_first = pkg_with([ent("bad", http), util_entry], [])
	refused(path_first, pe("main.roc", "util", "util/main.roc", "the bundle has no file util/main.roc"))
		and refused(url_first, "main.roc has a header entry bad that is not a package URL with a hash: ${http}")
}

# P7: the same inside a nested header: a missing file before a hidden URL, and a hidden URL before a missing file.
expect {
	missing_first = file("util/main.roc", "package [Util] {\n${ent("gone", "gone/main.roc")}${ent("json", json_url)}}\n")
	url_first = file("util/main.roc", "package [Util] {\n${ent("json", json_url)}${ent("gone", "gone/main.roc")}}\n")
	refused(pkg_with([util_entry], [missing_first]), pe("util/main.roc", "gone", "gone/main.roc", "the bundle has no file util/gone/main.roc"))
		and refused(pkg_with([util_entry], [url_first]), hidden("util/main.roc", "json", json_url))
}

# ---- P15 (Q314a-1): what the reader collects ----

coll = |name, size, main, kept| ArchiveRead.collect_choice({ name, size, main, kept, limit: 100 })

# P15: `main.roc` is complete and has no path entry: no other file is collected, whatever its name and size.
expect {
	got = [coll("util/main.roc", 10, NoPath, 0), coll("A.roc", 0, NoPath, 0), coll("a/b/c.roc", 1048576, NoPath, 0)]
	got == [Skip, Skip, Skip]
}

# P15: `main.roc` is not complete yet (it comes after), or it has a path entry: a file that ends with `.roc`, of at most 1 MiB, is collected.
expect {
	got = [
		coll("util/main.roc", 10, Unknown, 0),
		coll("A.roc", 0, Unknown, 0),
		coll("util/main.roc", 10, HasPath, 0),
		coll("a/b/c.roc", 1048576, HasPath, 0),
		coll("a/b/c.roc", 1048576, Unknown, 0),
	]
	got == [Collect, Collect, Collect, Collect, Collect]
}

# P15: a name that does not end with `.roc` (`main.txt`, `Roc`, `a.roc.bak`, `targets/x64mac/libhost.a`) and a file over 1 MiB (1048577 bytes) are not collected.
expect {
	got = [
		coll("util/main.txt", 10, Unknown, 0),
		coll("roc", 10, HasPath, 0),
		coll("a.roc.bak", 10, HasPath, 0),
		coll("targets/x64mac/libhost.a", 10, Unknown, 0),
		coll("big/main.roc", 1048577, Unknown, 0),
		coll("big/main.roc", 1048577, HasPath, 0),
	]
	got == [Skip, Skip, Skip, Skip, Skip, Skip]
}

# P15: the kept bytes are below the limit (99 of 100): the file is collected. The reader is over the limit (101 of 100): no more file is collected, also with a path entry in main.roc.
expect {
	got = [coll("a.roc", 10, Unknown, 99), coll("a.roc", 10, HasPath, 99), coll("a.roc", 10, Unknown, 101), coll("a.roc", 10, HasPath, 101)]
	got == [Collect, Collect, Skip, Skip]
}

# P15: the real limit is 8 MiB (8388608 bytes).
expect ArchiveRead.max_kept_bytes == 8388608

# P15: over the limit with a path entry in main.roc: refused. At the limit, or below, passes. With no path entry in main.roc the limit has no effect.
expect {
	over = ArchiveRead.kept_verdict(101, 100, Bool.True)
	at = ArchiveRead.kept_verdict(100, 100, Bool.True)
	none_over = ArchiveRead.kept_verdict(1000000000, 100, Bool.False)
	below = ArchiveRead.kept_verdict(5, 100, Bool.True)
	over == Err(KeptOver(100)) and at == Ok({}) and none_over == Ok({}) and below == Ok({})
}

# P15 P14: the text of the refusal (the real limit).
expect
	ArchiveRead.problem(KeptOver(8388608))
		== nac("the package headers of the bundle have more than 8388608 bytes of entries")

# ================= traps of the code step (docs/slices/314a-path-entries.md section 10) =================

# The read with a chunk of 1 MiB (a big archive: a chunk of 4096 bytes would take long).
read_big : List(U8) -> Try(Artifact.Row, ArchiveRead.Refusal)
read_big = |bytes| read_with(bytes, 1048576, b58(bytes))

# `n` members `M1.roc` to `Mn.roc` of 1 MiB of spaces each.
blank_mods : U64 -> List(List(U8))
blank_mods = |n| {
	blank = List.repeat(32, 1048576)
	var $mods = []
	for i in 1.U64..=n {
		$mods = $mods.append(bytes_file("M${i.to_str()}.roc", blank))
	}
	$mods
}

# `n` members `k1.roc` to `kn.roc` with the entry `a: <big URL>`.
url_mods : U64 -> List(List(U8))
url_mods = |n| {
	var $files = []
	for i in 1.U64..=n {
		$files = $files.append(file("k${i.to_str()}.roc", "package [K] {\n\ta: \"${big_url}\",\n}\n"))
	}
	$files
}

# P15 (trap 3): more than 16 MiB of `.roc` text before main.roc, with a path entry: accepted. The default limit of roc-tar for the sum of the collected files (16 MiB) would refuse it.
expect {
	mods = blank_mods(17)
	bytes = tar_of(mods.concat([util_main, file("main.roc", pkg_h([util_entry])), file("Zeta.roc", mod_text("Zeta"))]))
	read_big(bytes).map_ok(|row| row.kind) == Ok(Package)
}

# P15 (trap 3): the same with main.roc first. Its path entry is known, so each `.roc` file is collected.
expect {
	mods = blank_mods(17)
	bytes = tar_of([file("main.roc", pkg_h([util_entry])), file("Zeta.roc", mod_text("Zeta")), util_main].concat(mods))
	read_big(bytes).map_ok(|row| row.kind) == Ok(Package)
}

# A URL of exactly 524287 bytes (`big`): with the alias `a` (1 byte) one entry has 524288 bytes, and 16 of them are 8 MiB.
big_url : Str
big_url = "https://github.com/t/${Str.from_utf8(List.repeat('a', 524189)) ?? ""}/releases/download/1.0.0/${json_hash}.tar.zst"

# A bundle with 15 nested `.roc` files that have the entry `a: <big URL>` (7864320 bytes of entries), and a 16th file `roc: "<r bytes>"` (3 + r bytes: the pin is no URL, so it is not checked).
# `main.roc` has the URL (so no nested URL is hidden) and a path entry. The bytes of entries are 7864320 + 3 + r. `first`: main.roc is the first member, else the last.
kept_bundle : U64, Bool -> List(U8)
kept_bundle = |r, first| {
	var $files = url_mods(15)
	pin = Str.from_utf8(List.repeat('b', r)) ?? ""
	$files = $files.append(file("kz.roc", "package [K] {\n\troc: \"${pin}\",\n}\n"))
	main = file("main.roc", pkg_h([ent("big", big_url), util_entry]))
	rest = [file("Zeta.roc", mod_text("Zeta")), util_main].concat($files)
	if (first) tar_of([main].concat(rest)) else tar_of(rest.append(main))
}

kept_over_text = "the package headers of the bundle have more than 8388608 bytes of entries"

# P15 (trap 2): the real limit, end to end. 8388607 and 8388608 bytes of entries pass, 8388609 are refused, with main.roc first and with main.roc last: the same answer.
expect {
	ok_kind = |bytes| read_big(bytes).map_ok(|row| row.kind) == Ok(Package)
	over = |bytes| read_big(bytes).map_err(ArchiveRead.problem) == Err(nac(kept_over_text))
	ok_kind(kept_bundle(524284, Bool.True))
		and ok_kind(kept_bundle(524284, Bool.False))
		and ok_kind(kept_bundle(524285, Bool.True))
		and ok_kind(kept_bundle(524285, Bool.False))
		and over(kept_bundle(524286, Bool.True))
		and over(kept_bundle(524286, Bool.False))
}

# P15 (trap 2): over the limit with NO path entry in main.roc: no effect (the files are not kept, or are dropped when main.roc comes last).
expect {
	files = url_mods(17)
	main = file("main.roc", pkg_h([ent("big", big_url)]))
	a = tar_of([main, file("Zeta.roc", mod_text("Zeta"))].concat(files))
	b = tar_of([file("Zeta.roc", mod_text("Zeta"))].concat(files).append(main))
	read_big(a).map_ok(|row| row.kind) == Ok(Package) and read_big(b).map_ok(|row| row.kind) == Ok(Package)
}

# P15 (trap, kind read): `empty_kind` collects only main.roc. The choice for another file with the state of a kind read (`main` is `NoPath`) is `Skip`, and for main.roc it is `Collect(1048576)`.
expect {
	entry = |path, size| { path, kind: File, size, mode: 0o644, link: "", offset: 0, type_byte: '0' }
	ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("util/main.roc", 10)) == Skip
		and ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("A.roc", 0)) == Skip
		and ArchiveRead.choose({ main: NoPath, kept: 0 }, entry("main.roc", 100)) == Collect(1048576)
		and ArchiveRead.choose({ main: HasPath, kept: 0 }, entry("util/main.roc", 10)) == Collect(1048576)
}

# P15 (trap, kind read): a kind read of a bundle with a path entry, a nested file that does not exist and 17 MiB of `.roc` text gives the kind and nothing else: no path is checked, nothing is walked.
expect {
	mods = blank_mods(17)
	bytes = tar_of([file("main.roc", pkg_h([ent("gone", "../gone/main.roc"), util_entry]))].concat(mods))
	var $s = ArchiveRead.empty_kind()
	for chunk in bytes.chunks_of(1048576) {
		$s = if ($s.reading()) $s.push(chunk) else $s
	}
	$s.finish_kind(Crypto.BLAKE3.hash(bytes).to_bytes(), b58(bytes)) == Ok(Package)
}

# ---- P6 (section 10, point 5): a URL that main.roc has only as the value of its `roc` entry is hidden ----

# P6: the `roc` entry of main.roc gives the pin and no dep, so `tln` does not see its URL. A nested header with that URL is refused. The nested header has the URL under another alias.
expect {
	nested = file("util/main.roc", "package [Util] {\n${ent("json", json_url)}}\n")
	refused(pkg_with([ent("roc", json_url), util_entry], [nested]), hidden("util/main.roc", "json", json_url))
}
