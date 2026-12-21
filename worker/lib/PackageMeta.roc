import toml.Toml
import toml.Value
import About
import records.Example
import records.ModuleDocs

## The fields of `package.toml` in a release archive (Registry R-MD1 to R-MD3, R-MD5, R-MD7; slice 320, docs/slices/320-package-toml.md, rules P3 to P12). Pure: no effect, no platform import.
## The bytes of the file come from the archive read (`ArchiveRead.meta_of`). The TOML parser is the package `roc-toml` (by release URL).
## The effects are in `worker/IngestRoutes.roc` (the write) and `worker/ReadRoutes.roc` (the read). The tests are `worker/tests/unit/PackageMetaTest.roc` (W0) and `worker/tests/cases/ingest/a320-*` (W2).
PackageMeta :: [].{

	## P3: the most bytes of the file. A file with more bytes counts as absent (R-MD5). Equal to it passes.
	max_bytes : U64
	max_bytes = 16384

	## P7: the most bytes of `license` (R-MD1 table).
	license_bytes : U64
	license_bytes = 100

	## P8: the most bytes of `docs` (R-MD1 table).
	docs_bytes : U64
	docs_bytes = 500

	## P16: the most `.` bytes of the file, in keys, texts and comments together. A file with more counts as absent.
	## `roc-toml` makes one nested table for each part of a dotted key or header (`a.a.a = 1`), with one level of recursion for each, and has no limit for it (its limit of 128 is for brackets).
	## In the wasm of workerd a key of 3000 parts is a trap (memory access out of bounds), and a trap would refuse the release (P11). 1000 parts pass. The count of all `.` is an upper bound of the depth.
	max_dots : U64
	max_dots = 512

	## The 4 fields of one file (P5 to P8). Each one is absent (`Err(None)`, `[]` for the tags) when the file, the key or the value is missing or not valid.
	Fields : { description : Try(Str, [None]), tags : List(Str), license : Try(Str, [None]), docs : Try(Str, [None]) }

	## P4 to P10: the fields of the bytes of a `package.toml`. Never fails: a fault of the file gives all fields absent, a fault of one value gives that field absent (R-MD5).
	of_bytes : List(U8) -> PackageMeta.Fields
	of_bytes = |bytes| {
		# The limits first: the parser never gets more than `max_bytes` (P3) or more than `max_dots` (P16).
		match root_of(bytes) {
			Ok(root) => fields_of(root)
			Err(None) => absent
		}
	}

	## Slice 322: all keys of one file. `fields` are the 4 fields of slice 320. `example` is the clean text of `Example.clean` (rules X1 to X9), `module_docs` the template of `ModuleDocs.check` (M1 to M3).
	## Each one is absent (`Err(None)`) when the key is missing, has another type, or is not valid (R-MD5). A bad key never changes the other keys.
	File : { fields : PackageMeta.Fields, example : Try(Str, [None]), module_docs : Try(Str, [None]) }

	## Slice 322: the keys of the bytes of a `package.toml`, in one parse. `read(bytes).fields == of_bytes(bytes)`. Never fails.
	read : List(U8) -> PackageMeta.File
	read = |bytes| match root_of(bytes) {
		Ok(root) => { fields: fields_of(root), example: text_at(root, "example", Example.clean), module_docs: text_at(root, "module_docs", ModuleDocs.check) }
		Err(None) => { fields: absent, example: Err(None), module_docs: Err(None) }
	}

	## Slice 322, P1: true when at least one key of the file has a value. Only then the artifact gets a row.
	file_has_any : PackageMeta.File -> Bool
	file_has_any = |file| has_any(file.fields) or file.example.is_ok() or file.module_docs.is_ok()

	## All 4 fields absent.
	absent : PackageMeta.Fields
	absent = { description: Err(None), tags: [], license: Err(None), docs: Err(None) }

	## P1: true when at least one field has a value. Only then the artifact gets a row.
	has_any : PackageMeta.Fields -> Bool
	has_any = |fields| fields != absent
}

# P3, P4, P16: the root table of the file. A fault of the file is `Err(None)`.
root_of : List(U8) -> Try(Dict(Str, Value), [None])
root_of = |bytes| {
	# The limits first: the parser never gets more than `max_bytes` (P3) or more than `max_dots` (P16).
	if bytes.len() > PackageMeta.max_bytes or bytes.count_if(|b| b == '.') > PackageMeta.max_dots {
		return Err(None)
	}
	match Str.from_utf8(bytes) {
		Ok(text) => match Toml.parse(text) {
			Ok(doc) => Ok(Toml.table(doc))
			Err(_) => Err(None)
		}
		Err(_) => Err(None)
	}
}

# P10: the keys of the root table. The other keys are ignored.
fields_of : Dict(Str, Value) -> PackageMeta.Fields
fields_of = |root| {
	description: text_at(root, "description", description_of),
	tags: match root.get("tags") {
		Ok(Value.Array(items)) => About.tags_from(items.keep_oks(item_text))
		_ => []
	},
	license: text_at(root, "license", license_of),
	docs: text_at(root, "docs", docs_of),
}

# P9: the text of a key, with its check. A missing key and a value of another type are absent.
text_at : Dict(Str, Value), Str, (Str -> Try(Str, [None])) -> Try(Str, [None])
text_at = |root, key, check| match root.get(key) {
	Ok(Value.String(text)) => check(text)
	_ => Err(None)
}

# P6: an item that is not text is a bad tag.
item_text : Value -> Try(Str, [None])
item_text = |item| match item {
	Value.String(text) => Ok(text)
	_ => Err(None)
}

# P5, Design Q728 (3): cleaned as the GitHub text, then the length. No cut: a longer text is absent.
description_of : Str -> Try(Str, [None])
description_of = |text| {
	line = About.clean_line(text)
	# A byte 0x80 to 0xBF is not the start of a code point.
	points = line.count_if(|b| b < 128 or b >= 192)
	if (points > About.description_limit) Err(None) else About.text_of(line)
}

# P7, Design Q728 (5): no trim.
license_of : Str -> Try(Str, [None])
license_of = |text| if (text == "" or text.count_utf8_bytes() > PackageMeta.license_bytes or About.has_control(text)) Err(None) else Ok(text)

# P8, Design Q728 (5): the scheme is exact, and the host has at least 1 byte (`https://`, `https:///x`, `https://?x` and `https://#x` have none).
docs_of : Str -> Try(Str, [None])
docs_of = |text| {
	has_host = match text.drop_prefix("https://").to_utf8().first() {
		Ok(b) => b != '/' and b != '?' and b != '#'
		Err(_) => Bool.False
	}
	if (text.starts_with("https://") and has_host and text.count_utf8_bytes() <= PackageMeta.docs_bytes and !About.has_control(text)) Ok(text) else Err(None)
}
