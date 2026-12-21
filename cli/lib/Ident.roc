import header.PackageUrl
import records.DerivedName
import records.VersionPrefix
import semver.Semver
import base58.Base58

## The identity of a package release, from its URL (Design 4.1, R-ID1 to R-ID5).
## The URL rules (version, group, hash) are in the generic package `roc-app-header` (`PackageUrl`).
## Talon adds the name, the label and the series of a version text.
##
## | Field | Holds | Rule |
## | --- | --- | --- |
## | `url` | The URL text, as given | |
## | `name` | `owner/repo` for `https://github.com/<owner>/<repo>/releases/download/<tag>/<hash>.tar.zst`. A prefixed asset (`<prefix><hash>.tar.zst`): `owner/repo/<shown>` (`shown`, slice 279b, Q664). Other URLs: `Err(NoName)` until question Q6 of the slice file is answered. | R-ID3 |
## | `version` | The `X.Y.Z` run of the URL, as `X.Y.Z`. With a semver pre-release after the run (`0.26.0-rc1`): `X.Y.Z-<pre>` (slice 281a, Q662) | R-ID4 |
## | `series` | The major, or `0.minor` below 1.0 | R-ID1 |
## | `group` | The URL form (the URL with no scheme, `{v}` in place of the version, no hash; it ends with the stable file prefix, slice 279b, slice 329b) and the series. A semver pre-release after the run is not in the form (slice 281a, Q662). A version segment at the end of the file prefix is not in the form (`stable_form`, Design Q735 V2). The closure walk keeps the roc rule (`PackageUrl.group`, Q281-1 (a), R-DI16) | R-ID2 |
## | `label` | `<name>@<version>`: `roc-lang/unicode@4.2.0`. `Err(NoName)` when `name` is. | R-ID4 |
## | `hash` | The hash of the URL: the content id, the trailing base58 run of the file name (never with the prefix). It must be the roc text of the hash (`hash_text`), else the URL is foreign | R-ID5 |
## | `prefix` | The stable prefix (Design Q735 V2, `VersionPrefix.strip`) of the text of the file name before the hash (`engine-`; `windows-0_5_0-` of release 0.5.0 gives `windows-`). Empty for a bare asset and for a file whose stable prefix is empty (slice 279b, Q658 part 2, U7, Q735 V5). The `url` and the `hash` keep the real file name (V3) | R-ID2, R-DI4 |
Ident := {
	url : Str,
	name : Try(Str, [NoName]),
	version : Str,
	series : Str,
	group : { form : Str, series : Str },
	label : Try(Str, [NoName]),
	hash : Str,
	prefix : Str,
}.{
	is_eq : _

	## Reads a release URL. A path entry, or a URL with no version, with two versions, or with `0.0.0`,
	## is `Err(Foreign)`: Talon cannot identify it and never changes it (Design 4.2, R-H4).
	of_url : Str -> Try(Ident, [Foreign])
	of_url = |url| match PackageUrl.parse(url) {
		Err(_) => Err(Foreign)
		Ok(parsed) => if (!Ident.safe_part(parsed.hash()) or Ident.hash_text(parsed.hash()).is_err()) Err(Foreign) else {
			v = parsed.version()
			final = "${v.major.to_str()}.${v.minor.to_str()}.${v.patch.to_str()}"
			# Slice 281a (R-DI5, R-ID2, R-ID4, Q662): a semver pre-release after the run is part of the version, not of the group. Other text stays in the group (roc rule, Q281-7 (a)).
			(version, roc_form) = match form_kind(parsed.url_form()) {
				Ok({ kind: PreRelease(pre), before, suffix, after }) => ("${final}-${pre}", "${before}{v}${after.drop_prefix(suffix)}")
				_ => (final, parsed.url_form())
			}
			# Slice 329b (Design Q735 V2, V3, R-DI5): the index group has the stable prefix. The version is only the dotted run (V4).
			form = Ident.stable_form(roc_form, version)
			name = Ident.form_name(form)
			Ok({
				url,
				name,
				version,
				series: parsed.series(),
				group: { form, series: parsed.series() },
				label: name.map_ok(|n| "${n}@${version}"),
				hash: parsed.hash(),
				prefix: VersionPrefix.strip({ prefix: parsed.prefix(), version }),
			})
		}
	}

	## Slice 329b (Design Q735 V2, V10, R-DI6): the group form `form` of a release of version `version` with `VersionPrefix.strip` applied to its file prefix (the text after the last `/`).
	## `.../{v}/windows-0_5_0-` with `0.5.0` gives `.../{v}/windows-`; with `0.4.0` the form stays as it is. A caller that compares the group of a registry row compares
	## `same_form(stable_form(row.group, row.version), form)`: an old row of a raw form (log 883, 884) is then in the group of its stable form.
	stable_form : Str, Str -> Str
	stable_form = |form, version| match form.split_last("/") {
		Ok({ before, after }) => "${before}/${VersionPrefix.strip({ prefix: after, version })}"
		Err(NotFound) => VersionPrefix.strip({ prefix: form, version })
	}

	## R-ID3: the full name of a URL form `github.com/<owner>/<repo>/releases/download/<tag>/<prefix>`: `owner/repo` with no file prefix, else `owner/repo/<shown prefix>` (slice 279b). The `group` of a registry row (Registry R-AP15) has this form too. `NoName`: another form.
	form_name : Str -> Try(Str, [NoName])
	form_name = |form| match form.split_on("/") {
		["github.com", owner, repo, "releases", "download", tag, prefix] if Ident.safe_part(owner) and Ident.safe_part(repo) and !tag.is_empty() =>
			Ok(if (prefix.is_empty()) "${owner}/${repo}" else "${owner}/${repo}/${Ident.shown(prefix)}")
		_ => Err(NoName)
	}

	## Slice 314c2a (N1, Design Q724): the full name of the app of a repository whose release file has no prefix: `owner/repo` gives `owner/repo/<shown>` (`DerivedName.prefix`, the module of the registry). `NoName`: the repository name has no ASCII letter and no digit. `NotRepo`: not a text of 2 parts.
	app_name : Str -> Try(Str, [NoName, NotRepo])
	app_name = |name| match name.split_on("/") {
		[owner, repo] if !owner.is_empty() and !repo.is_empty() => match DerivedName.prefix(repo) {
			Ok(prefix) => Ok("${name}/${Ident.shown(prefix)}")
			Err(NoName) => Err(NoName)
		}
		_ => Err(NotRepo)
	}

	## Slice 314c2a (N12, N16): the identity of a URL as the identity of an app. A file with no prefix gets the derived prefix of its repository: in `name`, `label`, `prefix` and `group.form`. The other fields, also `url`, are those of `of_url`. A file with a prefix has its own identity.
	## Only tool code calls this. A package keeps the identity of `of_url`.
	app_of_url : Str -> Try(Ident, [NoName, Foreign])
	app_of_url = |url| {
		own = Ident.of_url(url)?
		if !own.prefix.is_empty() {
			Ok(own)
		} else {
			repo = own.name?
			full = match Ident.app_name(repo) {
				Ok(name) => name
				Err(_) => return Err(NoName)
			}
			prefix = DerivedName.prefix(repo.split_on("/").last() ?? "")?
			Ok({ ..own, name: Ok(full), label: Ok("${full}@${own.version}"), prefix, group: { ..own.group, form: "${own.group.form}${prefix}" } })
		}
	}

	## Slice 279b (R-ID3, Q664, text P5): the shown part of a file prefix. The prefix with its trailing non-alphanumeric (ASCII) characters cut, then a leading `roc-` dropped:
	## `engine-` gives `engine`, `roc-blueprint-core-` gives `blueprint-core`, `a.b.` gives `a.b`. When that is empty (`-`, `..`), the prefix as is. Display only: the identity keeps the prefix.
	## Q279b-1 (the user, 2026-12-02): the cut is first, then `roc-` is dropped only when text is left after it (`roc-` gives `roc`, `roc-x-` gives `x`).
	shown : Str -> Str
	shown = |prefix| {
		bytes = prefix.to_utf8()
		var $end = bytes.len()
		while $end > 0 and !is_alnum(bytes.get($end - 1) ?? 0) {
			$end = $end - 1
		}
		cut = Str.from_utf8_lossy(bytes.take_first($end)).drop_prefix("roc-")
		if (cut.is_empty()) prefix else cut
	}

	## Slice 279b (R-ID3, R-DI2): the GitHub repository of a name: `owner/repo`, or `owner/repo/<shown>` of a prefixed package. Other texts: `Err(NotGithub)`.
	github_repo : Str -> Try({ owner : Str, repo : Str }, [NotGithub])
	github_repo = |name| match name.split_on("/") {
		[owner, repo] | [owner, repo, _] if !owner.is_empty() and !repo.is_empty() and !owner.contains(".") => Ok({ owner, repo })
		_ => Err(NotGithub)
	}

	## Slice 317 (docs/slices/317-header-spelling.md, rules HS1 and HS6; a PROPOSAL, for the review of the human; Design Q726, Q-C and Q-D of slice 316): are the group forms `a` and `b` the same group? The same `Worker` rule as `Ingest.same_group` (slice 316, G2).
	## Equal without ASCII letter case in the owner and the repository, and equal as text in all the rest: the host, the part `releases/download`, the tag text around `{v}` (`v{v}`, `{v}`), the file prefix. For a form that is no `github.com/<owner>/<repo>/...` form: equal text.
	## Never true for another repository (`json`, `jsonx`), another owner, another host, another tag form, another file prefix, or a letter that is not ASCII (`Ä` and `ä` are two letters).
	same_form : Str, Str -> Bool
	same_form = |a, b| {
		if a == b {
			Bool.True
		} else {
			pa = a.split_on("/")
			pb = b.split_on("/")
			# Only the owner and the repository (parts 1 and 2) of a `github.com` form are compared with no ASCII letter case. The rest is exact text.
			match (pa, pb) {
				(["github.com", oa, ra, .. as rest_a], ["github.com", ob, rb, .. as rest_b]) =>
					!oa.is_empty() and !ra.is_empty() and oa.caseless_ascii_equals(ob) and ra.caseless_ascii_equals(rb) and rest_a == rest_b
				_ => Bool.False
			}
		}
	}

	## Slice 317 (docs/slices/317-header-spelling.md, rule HS5; a PROPOSAL): are the release URLs `a` and `b` the same release? True when the texts are equal, or when both are release URLs (`of_url`) with the same hash, the same version, the same series and the same group by `same_form`.
	## A header value `acme/json` and the row `Acme/Json` of the registry are the same release: `update` does not move such a value, and writes nothing for it (a letter case alone is no change). Another hash, version, repository, owner, host, tag form or file prefix: false. A text that is no release URL: true only for equal texts.
	same_release : Str, Str -> Bool
	same_release = |a, b| {
		if a == b {
			Bool.True
		} else if !a.caseless_ascii_equals(b) {
			# The cheap test first: the version search calls this for each candidate.
			Bool.False
		} else {
			match (Ident.of_url(a), Ident.of_url(b)) {
				(Ok(x), Ok(y)) => x.hash == y.hash and x.version == y.version and x.group.series == y.group.series and Ident.same_form(x.group.form, y.group.form)
				_ => Bool.False
			}
		}
	}

	## Slice 281a (R-DI5, R-PU6, Q662, Q281-11 (b)): the kind of a release tag. A `tln` copy of the Worker `Ingest.tag_kind` (slice 274), with the same case table.
	## `<prefix>X.Y.Z` with nothing after the run is `Final`. `<prefix>X.Y.Z-<pre>` with a semver pre-release `<pre>` is `PreRelease(pre)`. Any other text after the run
	## (`+meta`, `.4`, `_x`, `-` alone, `-rc1+build`, `-01`) and a tag with no `X.Y.Z` run is `Refused`.
	tag_kind : Str -> [Final, PreRelease(Str), Refused]
	tag_kind = |tag| match Ident.tag_rest(tag) {
		Ok(rest) => suffix_kind(rest)
		Err(NoRun) => Refused
	}

	## Slice 281a (R-DI5, R-AP49, Q662): the kind (`tag_kind`) of the text after the `X.Y.Z` run of a release URL, to the next `/`. A URL that `PackageUrl` does not read is `Refused`.
	## `ClosureIndex.candidates` skips a `Refused` row.
	url_kind : Str -> [Final, PreRelease(Str), Refused]
	url_kind = |url| match PackageUrl.parse(url) {
		Ok(parsed) => match form_kind(parsed.url_form()) {
			Ok(found) => found.kind
			Err(NotFound) => Refused
		}
		Err(_) => Refused
	}

	## Slice 281a (R-PUB2): the text of a tag after its `X.Y.Z` run (`0.26.0+meta` gives `+meta`, `v1.2.0` gives the empty text). A tag with no run (by the roc rule) is `Err(NoRun)`.
	tag_rest : Str -> Try(Str, [NoRun])
	tag_rest = |tag| match PackageUrl.parse("https://h/${tag}/a.tar.zst") {
		Err(_) => Err(NoRun)
		Ok(p) => match p.url_form().split_on("{v}") {
			[_, after] => Ok(after.drop_suffix("/"))
			_ => Err(NoRun)
		}
	}

	## Slice 279a (R-ID5, R-PK3, Q658 (1) (3)): the one hash rule. A hash text is the roc text of a 32-byte hash: base58 with no leading `1` that roc does not write.
	## Under 32 UTF-8 bytes: `Short`, before the decode (`decode_hash` does not check it). `NotCanonical`: `Padded(<the roc text of the same number>)`. Other decode errors: `NotHash`.
	hash_text : Str -> Try(Str, [Short, Padded(Str), NotHash])
	hash_text = |text| if (text.count_utf8_bytes() < 32) Err(Short) else match Base58.decode_hash(text) {
		Ok(_) => Ok(text)
		Err(NotCanonical) => match Base58.decode(text) {
			Ok(all) => {
				number = all.drop_first(all.find_first_index(|b| b != 0) ?? all.len())
				if (number.len() > 32) Err(NotHash) else match Base58.encode_hash(List.repeat(0, 32 - number.len()).concat(number)) {
					Ok(roc_text) => Err(Padded(roc_text))
					Err(_) => Err(NotHash)
				}
			}
			Err(_) => Err(NotHash)
		}
		Err(_) => Err(NotHash)
	}

	## Slice 279a (A6, TW24 P1): the text for a typed release URL whose hash is padded. `Err(NotPadded)` for any other URL.
	padded_message : Str -> Try(Str, [NotPadded])
	padded_message = |url| match PackageUrl.parse(url) {
		Ok(parsed) => match Ident.hash_text(parsed.hash()) {
			Err(Padded(roc_text)) => Ok("${url}: the hash ${parsed.hash()} has leading 1 characters that roc does not write; the text of this hash is ${roc_text}")
			_ => Err(NotPadded)
		}
		Err(_) => Err(NotPadded)
	}

	## Slice 279b (R-H4, Q664 (2), Q279-2, text P2): the warning for a header entry whose hash is padded (the entry is foreign, Talon does not stop). With no `warning: ` start:
	## `<file>: <alias>: the hash <padded> has leading 1 characters that roc does not write; the text of this hash is <roc text>. Talon does not change this entry.` `Err(NotPadded)` for any other value.
	padded_warning : { file : Str, alias : Str, url : Str } -> Try(Str, [NotPadded])
	padded_warning = |entry| match PackageUrl.parse(entry.url) {
		Ok(parsed) => match Ident.hash_text(parsed.hash()) {
			Err(Padded(roc_text)) => Ok("${entry.file}: ${entry.alias}: the hash ${parsed.hash()} has leading 1 characters that roc does not write; the text of this hash is ${roc_text}. Talon does not change this entry.")
			_ => Err(NotPadded)
		}
		Err(_) => Err(NotPadded)
	}

	## Slice 076 (R-ID3, R-H4, R-DI1): the one guard for a part of a path that comes from outside (a part of a URL, a header, a typed name). True when the text is a safe path part: not empty, not `.` or `..`, and with no `/`, no backslash
	## and no NUL byte. So `v1..2`, `a.b` and `.hidden` are safe, and `a/b`, `..` and `a<backslash>b` are not. Every module that joins a text from outside into a path calls this function first (the audit table of the slice file).
	## `of_url` uses it for the hash (an unsafe hash makes the URL foreign, R-H4) and for `owner` and `repo` (an unsafe one gives no name, R-ID3).
	safe_part : Str -> Bool
	safe_part = |part| !part.is_empty() and part != "." and part != ".." and !part.contains("/") and !part.contains("\\") and !part.contains("\u(0)")

	## The series of a version text (R-ID1): `4.2.0` gives `4`, `0.25.1` gives `0.25`.
	## A text that is not `X.Y.Z` is `Err(BadVersion)`. A pre-release part is not tested (question Q10).
	series_of : Str -> Try(Str, [BadVersion])
	series_of = |version| match Semver.parse(version) {
		Ok(v) => Ok(if (v.major() >= 1) v.major().to_str() else "0.${v.minor().to_str()}")
		Err(_) => Err(BadVersion)
	}
}

# Slice 281a: the URL form split at `{v}`, and the kind of the text after `{v}` to the next `/` (`suffix`).
form_kind : Str -> Try({ kind : [Final, PreRelease(Str), Refused], before : Str, suffix : Str, after : Str }, [NotFound])
form_kind = |form| match form.split_first("{v}") {
	Ok({ before, after }) => {
		suffix = after.split_on("/").first() ?? ""
		Ok({ kind: suffix_kind(suffix), before, suffix, after })
	}
	Err(NotFound) => Err(NotFound)
}

# An ASCII letter or digit (P5: the trailing characters that are not are cut).
is_alnum : U8 -> Bool
is_alnum = |b| (b >= '0' and b <= '9') or (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z')

# Slice 281a: the kind of the text after the `X.Y.Z` run (the rules of `tag_kind`).
suffix_kind : Str -> [Final, PreRelease(Str), Refused]
suffix_kind = |suffix| if suffix.is_empty() {
	Final
} else if suffix.starts_with("-") and !suffix.contains("+") {
	pre = suffix.drop_prefix("-")
	match Semver.parse("0.0.0-${pre}") {
		Ok(_) => PreRelease(pre)
		Err(_) => Refused
	}
} else {
	Refused
}
