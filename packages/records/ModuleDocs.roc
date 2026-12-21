## The key `module_docs` of `package.toml` (slice 322, docs/slices/322-example-and-module-docs.md, rules M1 to M5): a URL template of the docs page of one module.
## Example: `https://roc-lang.github.io/basic-cli/{version}/{module}/`. Pure. No dependency. The Worker checks the template, the website makes the links.
## The tests are `packages/records/tests/ModuleDocsTest.roc`.
ModuleDocs :: [].{

	## M1: the most bytes of the template.
	max_bytes : U64
	max_bytes = 500

	## M1 to M3: the template when it is valid, else `Err(None)` (R-MD5: the field is absent).
	check : Str -> Try(Str, [None])
	check = |template| {
		bytes = template.to_utf8()
		rest = template.drop_prefix("https://").to_utf8()
		ok_bytes = template.starts_with("https://") and bytes.len() <= max_bytes and !bytes.any(|b| b < 33 or b == 127) and !has_c1(bytes)
		modules = template.split_on("{module}").len() - 1
		versions = template.split_on("{version}").len() - 1
		other = template.replace_each("{module}", "").replace_each("{version}", "").to_utf8().any(|b| b == '{' or b == '}')
		if (ok_bytes and has_host(rest) and host_fixed(rest) and modules == 1 and versions <= 1 and !other) Ok(template) else Err(None)
	}

	## M4, M5: the link of one module of one version. `Err(None)` when the template is not valid (`check`), or the module or the version has a byte that M5 does not allow.
	link : Str, { version : Str, name : Str } -> Try(Str, [None])
	link = |template, of| {
		valid = check(template)?
		name_ok = of.name != "" and of.name.to_utf8().all(|b| is_alnum(b) or b == '_' or b == '.')
		uses_version = valid.contains("{version}")
		version_ok = !uses_version or (of.version != "" and of.version.to_utf8().all(|b| is_alnum(b) or b == '.' or b == '+' or b == '-'))
		if (name_ok and version_ok) Ok(valid.replace_each("{module}", of.name).replace_each("{version}", of.version)) else Err(None)
	}

	## H1 (slice 322, Design Q730 (1)): the most bytes of a homepage (after the `/` is added), so that a derived template has at most `max_bytes`.
	max_homepage_bytes : U64
	max_homepage_bytes = 400

	## H1: the GitHub `homepage` of a repository as the base of a derived template, else `Err(None)`. The Worker cleans it before it stores it (R-RE28), and the website checks it again.
	## Spaces and tabs at the ends are cut. Then: starts with `https://` (lower case), a host of at least 1 byte, no byte below 0x21, no DEL, none of `? # { } \\ " < > '`.
	## A `/` is added at the end when it is missing. At most `max_homepage_bytes` bytes. The letter case of the rest does not change.
	homepage : Str -> Try(Str, [None])
	homepage = |text| {
		var $bytes = text.to_utf8()
		while $bytes.first().map_ok(is_blank) == Ok(Bool.True) {
			$bytes = $bytes.drop_first(1)
		}
		while $bytes.last().map_ok(is_blank) == Ok(Bool.True) {
			$bytes = $bytes.drop_last(1)
		}
		trimmed = Str.from_utf8($bytes) ?? ""
		ended = if (trimmed.ends_with("/")) trimmed else "${trimmed}/"
		rest = trimmed.drop_prefix("https://").to_utf8()
		ok_bytes = !$bytes.any(|b| b < 33 or b == 127 or refused.contains(b)) and !has_c1($bytes)
		if (trimmed.starts_with("https://") and has_host(rest) and ok_bytes and ended.count_utf8_bytes() <= max_homepage_bytes) Ok(ended) else Err(None)
	}

	## S-87: the derived templates of a homepage (H1), in the order of the checks: layout A `<homepage>{version}/{module}/`, then layout B `<homepage>{module}/`. `[]` when `homepage` refuses the text.
	derived : Str -> List(Str)
	derived = |text| match homepage(text) {
		Ok(base) => ["${base}{version}/{module}/", "${base}{module}/"]
		Err(None) => []
	}
}

# H1: the bytes that could break a link or a template: `? # { } \\ " < > '`.
refused : List(U8)
refused = ['?', '#', '{', '}', '\\', '"', '<', '>', '\'']

# M1, H1 (Design Q730 (6)): a C1 control character U+0080 to U+009F, in UTF-8 the byte 0xC2 and then 0x80 to 0x9F. In UTF-8 the byte 0xC2 is always the first byte of a code point.
has_c1 : List(U8) -> Bool
has_c1 = |bytes| bytes.fold(
	{ found: Bool.False, held: Bool.False },
	|acc, b| { found: acc.found or (acc.held and b >= 0x80 and b <= 0x9F), held: b == 0xC2 },
).found

is_blank : U8 -> Bool
is_blank = |b| b == 32 or b == 9

# M5: an ASCII letter or digit.
is_alnum : U8 -> Bool
is_alnum = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9')

# M1, H1: the bytes after `https://` start with a host of at least 1 byte (as `docs`, slice 320 P8).
has_host : List(U8) -> Bool
has_host = |rest| match rest.first() {
	Ok(b) => b != '/' and b != '?' and b != '#' and b != '{'
	Err(_) => Bool.False
}

# M3: in the bytes after `https://`, a `/` comes before the first `{`.
host_fixed : List(U8) -> Bool
host_fixed = |rest| match (rest.find_first_index(|b| b == '/'), rest.find_first_index(|b| b == '{')) {
	(Ok(slash), Ok(brace)) => slash < brace
	(Ok(_), Err(_)) => Bool.True
	_ => Bool.False
}
