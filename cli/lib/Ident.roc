import header.PackageUrl
import semver.Semver
import base58.Base58

## The identity of a package release, from its URL (Design 4.1, R-ID1 to R-ID5).
## The URL rules (version, group, hash) are in the generic package `roc-app-header` (`PackageUrl`).
## Talon adds the name, the label and the series of a version text.
##
## | Field | Holds | Rule |
## | --- | --- | --- |
## | `url` | The URL text, as given | |
## | `name` | `owner/repo` for `https://github.com/<owner>/<repo>/releases/download/<tag>/<hash>.tar.zst`. Other URLs: `Err(NoName)` until question Q6 of the slice file is answered. | R-ID3 |
## | `version` | The `X.Y.Z` run of the URL, as `X.Y.Z`. With a semver pre-release after the run (`0.26.0-rc1`): `X.Y.Z-<pre>` (slice 281a, Q662) | R-ID4 |
## | `series` | The major, or `0.minor` below 1.0 | R-ID1 |
## | `group` | The URL form (the URL with no scheme, `{v}` in place of the version, no hash) and the series. A semver pre-release after the run is not in the form (slice 281a, Q662). The closure walk keeps the roc rule (`PackageUrl.group`, Q281-1 (a)) | R-ID2 |
## | `label` | `<name>@<version>`: `roc-lang/unicode@4.2.0`. `Err(NoName)` when `name` is. | R-ID4 |
## | `hash` | The hash of the URL: the content id. It must be the roc text of the hash (`hash_text`), else the URL is foreign | R-ID5 |
Ident := {
	url : Str,
	name : Try(Str, [NoName]),
	version : Str,
	series : Str,
	group : { form : Str, series : Str },
	label : Try(Str, [NoName]),
	hash : Str,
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
			name = github_name(parsed.url_form())
			# Slice 281a (R-DI5, R-ID2, R-ID4, Q662): a semver pre-release after the run is part of the version, not of the group. Other text stays in the group (roc rule, Q281-7 (a)).
			(version, form) = match form_kind(parsed.url_form()) {
				Ok({ kind: PreRelease(pre), before, suffix, after }) => ("${final}-${pre}", "${before}{v}${after.drop_prefix(suffix)}")
				_ => (final, parsed.url_form())
			}
			Ok({
				url,
				name,
				version,
				series: parsed.series(),
				group: { form, series: parsed.series() },
				label: name.map_ok(|n| "${n}@${version}"),
				hash: parsed.hash(),
			})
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

# R-ID3: `owner/repo` of the URL form `github.com/<owner>/<repo>/releases/download/<tag>/`.
github_name : Str -> Try(Str, [NoName])
github_name = |form| match form.split_on("/") {
	["github.com", owner, repo, "releases", "download", tag, ""] if Ident.safe_part(owner) and Ident.safe_part(repo) and !tag.is_empty() => Ok("${owner}/${repo}")
	_ => Err(NoName)
}
