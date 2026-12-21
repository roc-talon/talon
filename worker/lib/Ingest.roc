## The pure part of the ingest route `POST /v1/releases` with no token (Registry 4: R-AP9, R-AP26, R-AP41; 5.1: R-IK3; 7: R-PU4, R-PU6, R-PU14, R-PU15,
## R-PU19, R-PU26, R-PU31, R-PU32, R-PU34 rows 3 and 4, R-TP5; slice 112). No effect, no platform import.
## The effects (the body read, the D1 session and its calls, the GitHub reads, the archive read, the clock) are in `worker/IngestRoutes.roc`.
## The tests are in `worker/tests/unit/IngestTest.roc` (W0) and `worker/tests/cases/ingest/` (W2).
## The texts of the `detail` of a problem and the body form are proposals (TW24): `docs/slices/112-ingest.md` section 5.
import records.Sorted
import base58.Base58
import header.PackageUrl
import records.Artifact
import records.Code
import records.DerivedName
import records.Id
import records.Release
import records.VersionPrefix
import ArchiveRead
import semver.Semver
import Problem
import Reads
import Toolchains
import Version

Ingest :: [].{

	# ---- the request ----

	## The release that the URL names (R-DI5, R-PU6). `url` is the request URL as sent, and `owner`, `repo` and `tag` are its path parts, until `placed` and `spelled` give `owner/repo` the stored spelling (slice 316).
	## `name` is `<owner>/<repo>` with the ASCII letters in lower case (R-IK2, R-RE11). `hash` is the base58 hash of the last segment.
	## `form` is `PackageUrl.url_form` (the group, R-AP15). `version` is the `X.Y.Z` run of the URL. `column` is `Version.column(version)` (R-IK5).
	Target : { url : Str, owner : Str, repo : Str, name : Str, tag : Str, hash : Str, form : Str, version : Semver, column : Version.Column }

	## R-AP26, R-AP48 row 6, R-AP51. The body is a JSON object with the member `url` (text, required). The first rule that fails gives the problem:
	## 1. Not JSON, not an object, `url` missing, `null` or not text: 400 `bad-request` (`bad_body`).
	## 2. A member `compat` with a value that is not `null` (any JSON value): 401 `unauthenticated` (`compat_needs_token`). `compat: null` is no value (R-AP51): an ingest.
	## Other members are ignored (R-AP44). The result is the text of `url`.
	parse_body : List(U8) -> Try(Str, Problem)
	parse_body = |bytes| {
		not_object = bad_body("the body is not a JSON object with a text member url")
		if bytes.is_empty() {
			return Err(bad_body("the body is empty"))
		}
		text = Str.from_utf8(bytes).map_err(|_| not_object)?
		parsed : Try({ url : Str }, _)
		parsed = Json.parse(text)
		match parsed {
			Err(_) => Err(not_object)
			Ok(b) => if (top_values(bytes, "compat").any(|v| v != "null")) Err(compat_needs_token) else Ok(b.url)
		}
	}

	## The texts of the values of the top-level members `name` of a JSON object (white space cut). The text is valid JSON (the derived read has passed it).
	## A member name with an escape is read with `Json.parse`, so `"\u0063ompat"` is `compat`.
	top_values : List(U8), Str -> List(Str)
	top_values = |bytes, name| {
		var $depth = 0.U64
		var $in_str = Bool.False
		var $esc = Bool.False
		var $want_key = Bool.True
		var $start = 0.U64
		var $key = ""
		var $out = []
		var $i = 0.U64
		for b in bytes {
			if $in_str {
				if $esc {
					$esc = Bool.False
				} else if b == '\\' {
					$esc = Bool.True
				} else if b == '"' {
					$in_str = Bool.False
					if $depth == 1 and $want_key {
						$key = key_text(bytes.sublist({ start: $start, len: $i + 1 - $start }))
					}
				}
			} else if b == '"' {
				$in_str = Bool.True
				$start = if ($depth == 1 and $want_key) $i else $start
			} else if b == '{' or b == '[' {
				$depth = $depth + 1
			} else if b == '}' or b == ']' {
				if $depth == 1 and !$want_key and $key == name {
					$out = $out.append(value_text(bytes, $start, $i))
				}
				$depth = $depth - 1
			} else if $depth == 1 and b == ':' {
				$want_key = Bool.False
				$start = $i + 1
			} else if $depth == 1 and b == ',' {
				if $key == name {
					$out = $out.append(value_text(bytes, $start, $i))
				}
				$want_key = Bool.True
				$key = ""
			}
			$i = $i + 1
		}
		$out
	}

	key_text : List(U8) -> Str
	key_text = |quoted| {
		text = Str.from_utf8_lossy(quoted)
		parsed : Try(Str, _)
		parsed = Json.parse(text)
		parsed ?? text
	}

	value_text : List(U8), U64, U64 -> Str
	value_text = |bytes, start, end| Str.from_utf8_lossy(bytes.sublist({ start, len: end - start })).trim()

	## R-PU34 row 4, R-DI5, R-PU6. The URL must be `https://github.com/<owner>/<repo>/releases/download/<tag>/<hash>.tar.zst`: exactly these 7 path parts after the host,
	## each part not empty, with no query and no fragment, `<hash>` base58 of exactly 32 bytes, and `PackageUrl.parse` gives `Ok` (one `X.Y.Z` run, not `0.0.0`).
	## Else 422 `not-a-candidate` (`not_release_url`). Another host is also `not_release_url`, with no D1 call and no GitHub call (R-PU40, Design Q155; R-AP68 row 2).
	parse_url : Str -> Try(Ingest.Target, Problem)
	parse_url = |url| {
		refuse = Err(not_release_url(url))
		if url.contains("?") or url.contains("#") {
			return refuse
		}
		match url.split_on("/") {
			["https:", "", "github.com", owner, repo, "releases", "download", tag, file] if owner != "" and repo != "" and tag != "" and file.ends_with(".tar.zst") and file.to_utf8().all(plain_byte) => {
				# Slice 273b: the hash is the trailing base58 run of the file name, the text before it is the prefix (roc-app-header 0.2.0).
				parsed = PackageUrl.parse(url)
				hash = match parsed {
					Ok(p0) => p0.hash()
					Err(_) => return refuse
				}
				# P1 (TW24): a padded text is refused with the text of roc.
				match Reads.hash_of_text(hash) {
					Err(Padded(roc_text)) => return Err(Problem.new(NotACandidate, "the hash ${hash} in the url has leading 1 characters that roc does not write; the text of this hash is ${roc_text}: ${url}"))
					_ => {}
				}
				match (hash_bytes(hash), parsed) {
					(Ok(_), Ok(p)) => {
						v = p.version()
						name = "${owner}/${repo}".with_ascii_lowercased()
						final = Semver.new(v.major, v.minor, v.patch)
						# Slice 274: a pre-release is in the version, not in the group.
						match tag_kind(tag) {
							Refused => refuse
							# Slice 329a (Q735, V2, V3): the form ends with the stable prefix. `url` and `hash` keep the real file name.
							Final => Ok({ url, owner, repo, name, tag, hash, form: Str.concat(p.url_form().drop_suffix(p.prefix()), VersionPrefix.strip({ prefix: p.prefix(), version: final.to_str() })), version: final, column: Version.column(final) })
							PreRelease(pre) =>
								match (Semver.parse("${v.major.to_str()}.${v.minor.to_str()}.${v.patch.to_str()}-${pre}"), p.url_form().split_on("{v}")) {
									(Ok(version), [before, _]) => Ok({ url, owner, repo, name, tag, hash, form: "${before}{v}/${VersionPrefix.strip({ prefix: p.prefix(), version: version.to_str() })}", version, column: Version.column(version) })
									_ => refuse
								}
						}
					}
					_ => refuse
				}
			}
			_ => refuse
		}
	}

	## Slice 316 (Design Q726, G1, G4): the target with the spelling of `full_name` (`owner/repo`, the GitHub name of the repository, or the name in a stored group). Only when `full_name` is
	## `<owner>/<repo>` of the target without the letter case (ASCII): `owner`, `repo`, and these 2 parts of `url` and of `form` get the spelling of `full_name`. `name`, `tag`, `hash`, `version`,
	## `column`, and the rest of `url` and `form` (the tag, the file prefix) do not change. Another name (a repository that moved), or a text that is no name: the target as it is.
	respelled : Ingest.Target, Str -> Ingest.Target
	respelled = |target, full_name| {
		old = "${target.owner}/${target.repo}"
		match full_name.split_on("/") {
			[owner, repo] if full_name.caseless_ascii_equals(old) => {
				url = Str.concat("https://github.com/${full_name}", target.url.drop_prefix("https://github.com/${old}"))
				form = Str.concat("github.com/${full_name}", target.form.drop_prefix("github.com/${old}"))
				{ ..target, url, form, owner, repo }
			}
			_ => target
		}
	}

	## Slice 316 (Design Q726, G4, G5): are 2 group texts (`github.com/<owner>/<repo>/releases/download/<tag form>/<prefix>`) the same group of one repository? The owner and the repository are compared
	## without the letter case (ASCII), all the other text (the tag form, the file prefix) as it is.
	same_group : Str, Str -> Bool
	same_group = |a, b| match (a.split_on("/"), b.split_on("/")) {
		([host_a, owner_a, repo_a, .. as rest_a], [host_b, owner_b, repo_b, .. as rest_b]) => host_a == host_b and owner_a.caseless_ascii_equals(owner_b) and repo_a.caseless_ascii_equals(repo_b) and rest_a == rest_b
		_ => a == b
	}

	## The `owner/repo` of a group text, in its spelling. A text that is no group gives "" (`respelled` then changes nothing).
	name_in_group : Str -> Str
	name_in_group = |form| match form.split_on("/") {
		[_, owner, repo, ..] => "${owner}/${repo}"
		_ => ""
	}

	## Slice 316 (Design Q726, G2, G5): where a release of `target` goes, from the rows of the pre-read. `rows` are, in any order: the rows of the lower-case repository name with the version of the
	## target, and the oldest release of that name (the smallest `log_index`). One row can be both.
	## 1. The rows of the labels of `label_forms(target)`: `same_group` with the form, and the `version` and `version_text` of `target.column`. A URL with a file prefix has 1 label. A URL with no file prefix has 2 labels,
	##    the plain one and the derived one, and the kind decides later (slice 314c1, N6). `rows` of the result has one row for each label that has a row (the smallest `log_index`, if there are more), the plain label first.
	##    `target` has the spelling of the first of them, `known` is true. `after_read` of this result then gives 200, 409, a provenance row, or `Index` (a URL with no file prefix).
	## 2. No row of a label: `rows` is empty. `target` has the spelling of the row with the smallest `log_index`, and `known` is true.
	## 3. No row: `target` as it is, `known` is false. Only then the name of GitHub decides (`spelled`).
	placed : Ingest.Target, List(Ingest.LabelRow) -> { target : Ingest.Target, rows : List(Ingest.LabelRow), known : Bool }
	placed = |target, rows| {
		version_rows = rows.keep_if(|r| r.release.version == target.column.version and r.release.version_text == target.column.version_text)
		found = label_forms(target).keep_oks(|form| oldest_row(version_rows.keep_if(|r| same_group(r.release.form, form))))
		match (found, oldest_row(rows)) {
			([row, ..], _) => { target: respelled(target, name_in_group(row.release.form)), rows: found, known: Bool.True }
			([], Ok(row)) => { target: respelled(target, name_in_group(row.release.form)), rows: [], known: Bool.True }
			([], Err(None)) => { target, rows: [], known: Bool.False }
		}
	}

	## The row with the smallest `log_index`.
	oldest_row : List(Ingest.LabelRow) -> Try(Ingest.LabelRow, [None])
	oldest_row = |rows| rows.fold(
		Err(None),
		|acc, r| match acc {
			Ok(old) if old.release.log_index <= r.release.log_index => Ok(old)
			_ => Ok(r)
		},
	)

	## Slice 316 (Design Q726, G1, G2): the target in the spelling that the registry stores, from the result of `placed` and the name of GitHub (`full_name` of the repository answer, or the claim `repository`
	## of a publish). An indexed repository keeps the spelling of the index. The caller does this before `index!`, so `settle` adds the derived prefix to a group that has its final spelling.
	spelled : { target : Ingest.Target, rows : List(Ingest.LabelRow), known : Bool }, Str -> Ingest.Target
	spelled = |place, full_name| if (place.known) place.target else respelled(place.target, full_name)

	## R-DI5, R-PU6, slice 274 (Design Q662, rewritten): the kind of a release tag, a proposal. `<prefix>X.Y.Z` with nothing after the run is `Final` (the prefix is `v`, `core-`, `types-`, `ir-`, ...).
	## `<prefix>X.Y.Z-<pre>` with a semver pre-release `<pre>` (dot separated identifiers of `0-9A-Za-z-`, none empty, a number with no leading zero) is `PreRelease(pre)` (`3.0.0-rc1` gives `PreRelease("rc1")`,
	## `v3.0.0-beta.2` gives `PreRelease("beta.2")`). Any other text after the run (`+meta`, `.4`, `_x`, `1.2.3.4`, `-` alone, `-rc1+build`) is `Refused`. A tag with no `X.Y.Z` run is not pinned (`parse_url` refuses it).
	## `parse_url`: `Refused` is 422 `not_release_url`. `PreRelease` is a candidate: the group is the group of `<prefix>X.Y.Z` (the pre-release is not in the group), the version is `X.Y.Z-<pre>`, and `column` has the pre-release key and `version_text`.
	tag_kind : Str -> [Final, PreRelease(Str), Refused]
	tag_kind = |tag|
		# The URL form of the tag is `h/<prefix>{v}<suffix>/`: the text after `{v}` is the suffix.
		match PackageUrl.parse("https://h/${tag}/a.tar.zst") {
			Err(_) => Refused
			Ok(p) =>
				match p.url_form().split_on("{v}") {
					[_, after] => {
						suffix = after.drop_suffix("/")
						if suffix == "" {
							Final
						} else if suffix.starts_with("-") {
							pre = suffix.drop_prefix("-")
							if pre.contains("+") {
								Refused
							} else {
								match Semver.parse("0.0.0-${pre}") {
									Ok(_) => PreRelease(pre)
									Err(_) => Refused
								}
							}
						} else {
							Refused
						}
					}
					_ => Refused
				}
		}

	## The 32 bytes of a hash text (`Reads.hash_of_text`). Another text, also a padded one, is `Err(BadHash)`.
	hash_bytes : Str -> Try(List(U8), [BadHash])
	hash_bytes = |hash| Reads.hash_of_text(hash).map_err(|_| BadHash)

	## The GitHub reads, in this order (R-AP68 rows 6, 8, 10; Design Q156). The parts are those of the target, in its spelling (GitHub answers for each letter case).
	repo_url : Ingest.Target -> Str
	repo_url = |t| "https://api.github.com/repos/${t.owner}/${t.repo}"

	release_url : Ingest.Target -> Str
	release_url = |t| "https://api.github.com/repos/${t.owner}/${t.repo}/releases/tags/${t.tag}"

	## R-AP49 `roc_version`, CLI R-DI8.
	roc_version_url : Ingest.Target -> Str
	roc_version_url = |t| "https://raw.githubusercontent.com/${t.owner}/${t.repo}/${t.tag}/.roc-version"

	# ---- the pre-read (D1 call 1, R-AP41 "an optional read batch") ----

	## One release row of the pre-read (the rows are those that `placed` describes), and if it has a `provenance` row with `via` = `ingest` (code 3, R-RE9).
	## Slice 314c1 (Q-C3): `is_app`: the artifact of the row is an app (`artifacts.kind` 0). It is not in `release`, so the answers of the ingest do not change.
	LabelRow : { release : Reads.ReleaseRow, has_ingest : Bool, is_app : Bool }

	## What to do after the pre-read (R-AP68 rows 4 and 7; Design Q156, Q157):
	## - `Conflict(problem)`: the label has another hash (R-PU19): 409 `label_conflict(target, Ok(<the other hash>))`. No GitHub read, no write.
	## - `Answer(release)`: the label has this hash and an `ingest` provenance row (R-PU14): 200 with the record. No GitHub read, no write.
	## - `AddProvenance(log_index)`: the label has this hash, and no `ingest` row: the visibility read (R-PU31), then a batch with the provenance row only (R-PU15), 200.
	## - `Index`: no row for the label: the whole flow.
	## A row that `Reads.release_of_row` refuses, or a hash that is not 32 bytes, is `Err(BadRow)` (500).
	## Slice 314c1 (N6, Design Q724): `rows` are the rows of `label_forms(target)` (`placed` gives them, and `target` has their spelling, slice 316). A row of either label with the hash of the URL decides first (`Answer` or `AddProvenance`), with one exception (Q-C3):
	## for a URL with no file prefix, a row of the derived form counts only when `is_app`. The same package under `joy-<hash>` is not the plain label of the package. For a URL with no file prefix, rows where none decides
	## give `Index`, not `Conflict`: the label is known only after the kind (`after_kind`). For a URL with a prefix nothing changes.
	after_read : Ingest.Target, List(Ingest.LabelRow) -> Try([Conflict(Problem), Answer(Release.Row), AddProvenance(U64), Index], [BadRow(Str)])
	after_read = |target, rows| match decide(target, rows)? {
		Same({ row, release }) => if (row.has_ingest) Ok(Answer(release)) else Ok(AddProvenance(release.log_index))
		Conflict(problem) => Ok(Conflict(problem))
		Index => Ok(Index)
	}

	## N6: the rule that `after_read` and `Publish.after_read` share. `Same`: the row that has the hash of the URL. For a URL with no file prefix, a row of another form than `target.form` counts only when `is_app` (Q-C3).
	## No such row: a URL with no prefix, or no row, is `Index`. A URL with a prefix and a row is `Conflict`: its label is known from the URL.
	decide : Ingest.Target, List(Ingest.LabelRow) -> Try([Same({ row : Ingest.LabelRow, release : Release.Row }), Conflict(Problem), Index], [BadRow(Str)])
	decide = |target, rows| {
		read = rows.map_try(|row| Reads.release_of_row(row.release).map_ok(|release| { row, release }))?
		match read.find_first(|r| r.release.hash == target.hash and (same_group(r.row.release.form, target.form) or r.row.is_app)) {
			Ok(same) => Ok(Same(same))
			Err(_) => match read {
				[first, ..] if stable_of_target(target) != "" => Ok(Conflict(label_conflict(target, Ok(first.release.hash))))
				_ => Ok(Index)
			}
		}
	}

	## N6: the target with the form (and the spelling, slice 316) of the row that has the log index `log_index` (the row of `AddProvenance` or of `Publish.after_read` `Write`). The label read after the write, the facts, the provenance and the cache keys need this form.
	at_row : Ingest.Target, List(Ingest.LabelRow), U64 -> Ingest.Target
	at_row = |target, rows, log_index| match rows.find_first(|r| r.release.log_index == log_index) {
		Ok(row) => { ..respelled(target, name_in_group(row.release.form)), form: row.release.form }
		Err(_) => target
	}

	## The file name of the URL: its last segment.
	file_of : Ingest.Target -> Str
	file_of = |target| target.url.split_on("/").last() ?? ""

	## Slice 329a (Q735, V2, V5): the stable prefix of the file of the URL, with the version of the target. "" is a file with no prefix for the rules of Q724.
	stable_of_target : Ingest.Target -> Str
	stable_of_target = |target| stable_of(file_of(target), target.version.to_str())

	# ---- Slice 314c1 (docs/slices/314c1-registry.md, Design Q724): the label of a file with no prefix. ----

	## N2, N6: the group forms whose label rows decide (the pre-read gives them in any spelling, `placed`), in this order: the plain form (`target.form`), then, for a URL with no file prefix, the derived form (the plain form and `DerivedName.prefix(target.repo)`).
	## A URL with a prefix, or a repository with no derived name: only `target.form`.
	label_forms : Ingest.Target -> List(Str)
	label_forms = |target| if stable_of_target(target) != "" {
		[target.form]
	} else {
		match DerivedName.prefix(target.repo) {
			Ok(prefix) => [target.form, "${target.form}${prefix}"]
			Err(NoName) => [target.form]
		}
	}

	## N1, N2, N5: the final target, after the kind of the URL asset is known (from the archive, never from the request). `assets` are the names of all the assets of the release. The first rule that fits:
	## 1. The kind is not `App`, or the file has a prefix: `Ok(target)`, not changed.
	## 2. The repository has no derived name (N1): 422 `no_app_name(target.repo)`.
	## 3. N5: a package asset of the release has a prefix whose `DerivedName.shown` in lower case is that of the derived prefix: 422 `name_occupied(tag, <the file of the URL>, <the first such asset>)`.
	## 4. Else `Ok` of the target with `form` the derived form. Nothing else changes: `url` is the real URL. The caller uses this `form` for the write, the label read after it, the facts, the provenance and the cache keys.
	settle : { target : Ingest.Target, kind : Code.Kind, assets : List(Str) } -> Try(Ingest.Target, Problem)
	settle = |{ target, kind, assets }| {
		mine = file_of(target)
		if kind != App or stable_of_target(target) != "" {
			return Ok(target)
		}
		prefix = DerivedName.prefix(target.repo).map_err(|NoName| no_app_name(target.repo))?
		match occupant(prefix, assets, target.version.to_str()) {
			Ok(other) => Err(name_occupied(target.tag, mine, other))
			Err(None) => Ok({ ..target, form: "${target.form}${prefix}" })
		}
	}

	## N5: the first package asset whose prefix has the shown name of the derived prefix. The letter case does not count.
	## Slice 329a (Q735, V3): the stable prefix of each asset, with `version` (the version text of the release).
	occupant : Str, List(Str), Str -> Try(Str, [None])
	occupant = |prefix, assets, version| assets.find_first(|n| is_package_asset(n) and DerivedName.shown(stable_of(n, version)).with_ascii_lowercased() == DerivedName.shown(prefix)).map_err(|_| None)

	## N6: the label check after `settle`, before `.roc-version` and before any write. `rows` are the rows of the pre-read (all of `label_forms`). The row whose form is `settled.form`: another hash is
	## `Conflict(label_conflict(settled, Ok(<the hash of the row>)))` (409), also when the other file came first. No row of that form: `Go`. A row that `Reads.release_of_row` refuses is `Err(BadRow)`.
	after_kind : Ingest.Target, List(Ingest.LabelRow) -> Try([Conflict(Problem), Go], [BadRow(Str)])
	after_kind = |settled, rows| match rows.find_first(|r| same_group(r.release.form, settled.form)) {
		Err(_) => Ok(Go)
		Ok(row) => {
			release = Reads.release_of_row(row.release)?
			if (release.hash == settled.hash) Ok(Go) else Ok(Conflict(label_conflict(settled, Ok(release.hash))))
		}
	}

	## N1: 422 `not-a-candidate`. The text is a proposal (slice file section 6).
	no_app_name : Str -> Problem
	no_app_name = |repo| Problem.new(NotACandidate, "the app has no name: its file has no prefix, and the repository name ${repo} has no letter and no digit. Give the file a prefix that is the command name, for example mytool-<hash>.tar.zst")

	## N5: 422 `not-a-candidate`, with the name of the file that has the app name. `tag`, the bare file, the other file. The text is a proposal (slice file section 6).
	name_occupied : Str, Str, Str -> Problem
	name_occupied = |tag, mine_name, other_name| Problem.new(NotACandidate, "the release ${tag} has ${other_name}, which has the name that the app ${mine_name} gets from its repository: only ${other_name} is a candidate for that name. To publish the other app too, give its file another prefix, for example mytool-<hash>.tar.zst")

	# ---- the GitHub answers ----

	## `GET /repos/{owner}/{repo}` (R-PU31, R-TP5): `id`, `owner.id`, and `public` when `visibility` is `public` (R-PU32: `private` and `internal` are not).
	## A text that is not JSON, or with a member missing, is `Err(BadRepo)` (502). Unknown members are ignored.
	Repo : { id : U64, owner_id : U64, public : Bool }

	parse_repo : Str -> Try(Ingest.Repo, [BadRepo])
	parse_repo = |text| {
		parsed : Try({ id : U64, owner : { id : U64 }, visibility : Str }, _)
		parsed = Json.parse(text)
		match parsed {
			Ok(r) => Ok({ id: r.id, owner_id: r.owner.id, public: r.visibility == "public" })
			Err(_) => Err(BadRepo)
		}
	}

	## `GET /repos/{owner}/{repo}/releases/tags/{tag}` (R-PU6): `draft`, `prerelease`, `published_at` (`Toolchains.parse_time`; `null` or missing is `Err(None)`),
	## and the `name` of each asset. A text that is not JSON, a missing `draft`, `prerelease` or `assets`, or a `published_at` text that `parse_time` refuses, is `Err(BadRelease)` (502).
	GithubRelease : { draft : Bool, prerelease : Bool, published_at : Try(U64, [None]), assets : List(Str) }

	parse_release : Str -> Try(Ingest.GithubRelease, [BadRelease])
	parse_release = |text| {
		# The derived JSON reader cannot read `null` (as `Toolchains.null_digests_out`): `"published_at":null` becomes another member, so the member is missing.
		cleaned = text.replace_each("\"published_at\":null", "\"published_at_null\":0").replace_each("\"published_at\": null", "\"published_at_null\":0")
		parsed : Try({ draft : Bool, prerelease : Bool, published_at : Try(Str, [Missing]), assets : List({ name : Str }) }, _)
		parsed = Json.parse(cleaned)
		match parsed {
			Err(_) => Err(BadRelease)
			Ok(r) => {
				published_at = match r.published_at {
					Ok(time) => Ok(Toolchains.parse_time(time).map_err(|_| BadRelease)?)
					Err(Missing) => Err(None)
				}
				Ok({ draft: r.draft, prerelease: r.prerelease, published_at, assets: r.assets.map(|a| a.name) })
			}
		}
	}

	## R-PU6 with CLI R-DI3 and R-DI4. The first rule that fails gives the problem:
	## 1. `draft`: 422 `not_final(tag, "a draft")`. 2. `prerelease`: 422 `not_final(tag, "a prerelease")`.
	## 3. The package assets are the assets named `<b>.tar.zst` with `<b>` base58 of exactly 32 bytes (`x.tar.zst.intoto.jsonl`, `docs.tar.gz` are not).
	##    0 of them: 422 `no_package_asset`. 2 or more: 422 `many_package_assets(tag, count)`.
	## 4. The one package asset is not `<hash>.tar.zst` of the URL: 422 `other_asset(tag, name)`.
	## 5. `published_at` is `Err(None)`: 502 `github_bad("release")`.
	## The result is `published_at` in ms.
	## Slice 329a (Q735, V6): the assets are compared by their stable prefix (the version of the target).
	candidate : Ingest.Target, Ingest.GithubRelease -> Try(U64, Problem)
	candidate = |target, release| {
		mine = file_of(target)
		stable = stable_of_target(target)
		version = target.version.to_str()
		found = release.assets.keep_if(|n| is_package_asset(n) and stable_of(n, version) == stable)
		if release.draft {
			Err(not_final(target.tag, "a draft"))
		} else if release.prerelease {
			Err(not_final(target.tag, "a prerelease"))
		} else {
			match found {
				[] => Err(no_package_asset(target.tag, stable))
				[one] if one != mine => Err(other_asset(target.tag, one))
				[_] => release.published_at.map_err(|_| github_bad("release"))
				_ => Err(many_package_assets(target.tag, stable, found.len()))
			}
		}
	}

	is_package_asset : Str -> Bool
	is_package_asset = |name| name.ends_with(".tar.zst") and name.to_utf8().all(plain_byte) and hash_bytes(hash_of_file(name)).is_ok()

	# The package URL of a file name, as roc-app-header 0.2.0 reads it (a fixed host and version).
	file_parts : Str -> Try(PackageUrl, _)
	file_parts = |name| PackageUrl.parse("https://h/1.0.0/${name}")

	hash_of_file : Str -> Str
	hash_of_file = |name| file_parts(name).map_ok(|p| p.hash()) ?? ""

	prefix_of : Str -> Str
	prefix_of = |name| file_parts(name).map_ok(|p| p.prefix()) ?? ""

	## Slice 329a (Design Q735, V1, V2): the stable prefix of a file name: `VersionPrefix.strip` of its raw prefix with `version`, the version text of the release (`0.5.0`, `0.6.0-rc1`).
	## A `version` that is no semver (`""`) gives the raw prefix: so the functions with no version (`package_assets`, `asset_plan`, ...) keep the rule of before.
	stable_of : Str, Str -> Str
	stable_of = |name, version| VersionPrefix.strip({ prefix: prefix_of(name), version })

	## Slice 329a: the version text of a release tag (`v0.5.0` gives `0.5.0`, `0.6.0-rc1` gives `0.6.0-rc1`), `""` for a tag that is no version (`Reads.tag_version`).
	tag_version : Str -> Str
	tag_version = |tag| Reads.tag_version(tag)

	# RFC 3986 pchar without `%`: a file name byte that needs no percent-encoding (Q668 (6), the rule of `cli/lib/Index.roc`).
	plain_byte : U8 -> Bool
	plain_byte = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9') or "-._~!$&'()*+,;=:@".to_utf8().contains(b)

	## Slice 273b (Design Q658 part 2, R-DI4, R-PU6): the package assets of a release, in groups by prefix. `chosen` are the names of the package assets that are the ONLY package asset of their
	## prefix, in asset order (the bare asset has the prefix ""). `many` are the prefixes with 2 or more package assets, in order of first sight: each has no candidate, and the caller logs one warning.
	package_assets : List(Str) -> { chosen : List(Str), many : List(Str) }
	package_assets = |names| package_assets_at(names, "")

	## Slice 329a (Design Q735, V3, V6): `package_assets` with the stable prefix (`VersionPrefix.strip` with `version`, the version text of the release, `0.5.0` or `0.6.0-rc1`). `chosen` and `many` as `package_assets`; `many` holds stable prefixes.
	package_assets_at : List(Str), Str -> { chosen : List(Str), many : List(Str) }
	package_assets_at = |names, version| {
		found = names.keep_if(is_package_asset)
		prefix = |n| stable_of(n, version)
		many = many_of(found.map(prefix))
		{ chosen: found.keep_if(|n| !many.contains(prefix(n))), many }
	}

	# The prefixes that occur 2 or more times, in order of first sight.
	many_of : List(Str) -> List(Str)
	many_of = |prefixes| prefixes.fold([], |acc, pre| if (!acc.contains(pre) and prefixes.keep_if(|q| q == pre).len() > 1) acc.append(pre) else acc)

	# ---- Slice 313a (docs/slices/313-app-beside-platform.md, section 9): a prefix with 2 bundles, one of them an app. Stubs: the code agent writes the bodies (TW18). ----

	## J-types. `Read(kind)`: the kind of a bundle. `Unreadable(why)`: bad archive, hash that does not match, too large, a header that roc refuses (final). `Fault(why)`: no answer, 5xx, a fault of the Worker (a retry).
	KindRead : [Read(Code.Kind), Unreadable(Str), Fault(Str)]

	KindEntry : { name : Str, read : Ingest.KindRead }

	PairPick : [Pick([First, Second]), Neither, Retry(Str)]

	## J1 (R-DI4, R-PU6): the package assets by prefix. `chosen`: the assets that are alone in their prefix, in asset order. `ask`: the assets of each prefix with exactly 2, in asset order.
	## `many`: the prefixes with 3 or more, in order of first sight. A name that is not a package asset is ignored.
	asset_plan : List(Str) -> { chosen : List(Str), ask : List(Str), many : List(Str) }
	asset_plan = |names| asset_plan_at(names, "")

	## Slice 329a (Design Q735, V6): `asset_plan` with the stable prefix (`version` is the version text of the release). A stable bare pair (`0_5_0-<a>` and `<b>`) is a pair, as 2 real bare files (T4).
	asset_plan_at : List(Str), Str -> { chosen : List(Str), ask : List(Str), many : List(Str) }
	asset_plan_at = |names, version| {
		found = names.keep_if(is_package_asset)
		prefix = |n| stable_of(n, version)
		prefixes = found.map(prefix)
		count = |pre| prefixes.keep_if(|q| q == pre).len()
		firsts = prefixes.fold([], |acc, pre| if (acc.contains(pre)) acc else acc.append(pre))
		{
			chosen: found.keep_if(|n| count(prefix(n)) == 1),
			ask: found.keep_if(|n| count(prefix(n)) == 2),
			many: firsts.keep_if(|pre| count(pre) >= 3),
		}
	}

	## J2: only `Read(_)` is true. After `Unreadable` or `Fault` of the first bundle, the flow reads no second bundle.
	needs_second : Ingest.KindRead -> Bool
	needs_second = |first| match first {
		Read(_) => Bool.True
		_ => Bool.False
	}

	## J2b: the next bundle to read, one pair after the other (the pairs in the order of the first asset of each prefix). `kinds` are the reads so far. The first bundle of the first pair with no read; else the second bundle
	## of a pair whose first read is `Read(_)` and whose second has no read; else the next pair. A `Fault` entry anywhere, or no pair left: `Err(Done)`. An `Unreadable` first bundle skips the second bundle of THAT pair only.
	next_read : List(Str), List(Ingest.KindEntry) -> Try(Str, [Done])
	next_read = |names, kinds| next_read_at(names, kinds, "")

	## Slice 329a (Design Q735, V6): `next_read` with the pairs of the stable prefix (`version` is the version text of the release).
	next_read_at : List(Str), List(Ingest.KindEntry), Str -> Try(Str, [Done])
	next_read_at = |names, kinds, version| {
		faulty = kinds.any(
			|k| match k.read {
				Fault(_) => Bool.True
				_ => Bool.False
			},
		)
		if faulty {
			return Err(Done)
		}
		ask = asset_plan_at(names, version).ask
		firsts = ask.map(|n| stable_of(n, version)).fold([], |acc, pre| if (acc.contains(pre)) acc else acc.append(pre))
		read_of = |name| kinds.find_first(|k| k.name == name)
		var $next = Err(Done)
		for pre in firsts {
			if $next == Err(Done) {
				pair = ask.keep_if(|n| stable_of(n, version) == pre)
				a = pair.first() ?? ""
				b = pair.last() ?? ""
				match read_of(a) {
					Err(_) => {
						$next = Ok(a)
					}
					Ok(first) => if needs_second(first.read) and read_of(b).is_err() {
						$next = Ok(b)
					}
				}
			}
		}
		$next
	}

	## J3 (section 3): one app and one non-app (package or platform): `Pick` of the non-app (`First` or `Second`, the order of the call). 2 apps, or 2 non-apps: `Neither`.
	## `first` `Unreadable`: `Neither` (whatever `second` is). `first` `Fault`: `Retry`. `first` `Read(_)` and `second` `Unreadable`: `Neither`; `second` `Fault`: `Retry`.
	pair_outcome : Ingest.KindRead, Ingest.KindRead -> Ingest.PairPick
	pair_outcome = |first, second| match first {
		Unreadable(_) => Neither
		Fault(why) => Retry(why)
		Read(a) => match second {
			Unreadable(_) => Neither
			Fault(why) => Retry(why)
			Read(b) => if a == App and b != App {
				Pick(Second)
			} else if a != App and b == App {
				Pick(First)
			} else {
				Neither
			}
		}
	}

	## J4: `chosen` has the alone assets and each `Pick` of a pair, in asset order. `many` has the prefixes of 3 or more and the pairs with `Neither`, in order of first sight.
	## A pair with no entry in `kinds` is `many` (the view of `package_assets`). A `Retry` of any pair gives `Err(Retry(why))`.
	## Slice 314c1 (N3, N4, N5): `repo` is the repository name (the part after `/` of `full_name`). A bare pair of an app and a package or platform gives BOTH names in `chosen`. A pair with a real prefix gives only the package, as before.
	## A bare app of a pair is not in `chosen` when a package asset of the release has the same shown name (the rule of `settle` 3), or when `repo` has no derived name. `many` does not name the prefix in these cases.
	## A bare app that is alone in its prefix has no read here, so it stays in `chosen`: `settle` refuses it after the read.
	## N5 and N1 are for new rows only (Q-C5). The row of an indexed bare app is judged by its own file, with N3 and N4 only. So `Reconcile.list_work_kinds` and `IndexQueue.write_changes!` use `resolve_kinds`.
	resolve_assets : { repo : Str, names : List(Str), kinds : List(Ingest.KindEntry) } -> Try({ chosen : List(Str), many : List(Str) }, [Retry(Str)])
	resolve_assets = |{ repo, names, kinds }| resolve_assets_at({ repo, names, kinds, version: "" })

	## Slice 329a (Design Q735, V5, V6): `resolve_assets` with the stable prefix (`version` is the version text of the release). A file with an empty stable prefix is a bare file (V5),
	## and a stable bare pair has the pair exception of Q722 and Q724 (T4).
	resolve_assets_at : { repo : Str, names : List(Str), kinds : List(Ingest.KindEntry), version : Str } -> Try({ chosen : List(Str), many : List(Str) }, [Retry(Str)])
	resolve_assets_at = |{ repo, names, kinds, version }| {
		found = resolve_kinds_at({ names, kinds, version })?
		taken = match DerivedName.prefix(repo) {
			Ok(prefix) => occupant(prefix, names, version).is_ok()
			Err(NoName) => Bool.True
		}
		bare = |n| stable_of(n, version) == ""
		bare_app = |n| bare(n) and kinds.any(|k| k.name == n and k.read == Read(App))
		# A bare pair has 2 names in `chosen`. One alone has no read in the job, so `settle` judges it.
		pair = found.chosen.keep_if(bare).len() == 2
		Ok(if (taken and pair) { ..found, chosen: found.chosen.keep_if(|n| !bare_app(n)) } else found)
	}

	## `resolve_assets` with N3 and N4 only. It judges the row of an indexed file (Q-C5): the name of the repository and the other names of the release do not count.
	resolve_kinds : { names : List(Str), kinds : List(Ingest.KindEntry) } -> Try({ chosen : List(Str), many : List(Str) }, [Retry(Str)])
	resolve_kinds = |{ names, kinds }| resolve_kinds_at({ names, kinds, version: "" })

	## Slice 329a (Design Q735, V6): `resolve_kinds` with the stable prefix (`version` is the version text of the release).
	resolve_kinds_at : { names : List(Str), kinds : List(Ingest.KindEntry), version : Str } -> Try({ chosen : List(Str), many : List(Str) }, [Retry(Str)])
	resolve_kinds_at = |input| {
		prefix = |n| stable_of(n, input.version)
		split = asset_plan_at(input.names, input.version)
		found = input.names.keep_if(is_package_asset)
		firsts = found.map(prefix).fold([], |acc, pre| if (acc.contains(pre)) acc else acc.append(pre))
		var $picked = split.chosen
		var $many = []
		for pre in firsts {
			pair = split.ask.keep_if(|n| prefix(n) == pre)
			if split.many.contains(pre) {
				$many = $many.append(pre)
			} else if pair.len() == 2 {
				a = pair.first() ?? ""
				b = pair.last() ?? ""
				read_of = |name| input.kinds.find_first(|k| k.name == name).map_ok(|k| k.read)
				match read_of(a) {
					Err(_) => {
						$many = $many.append(pre)
					}
					Ok(first) => {
						second = read_of(b) ?? Unreadable("not read")
						match pair_outcome(first, second) {
							# N3: a bare app has its derived label, so it is a candidate beside the package.
							Pick(_) if pre == "" => {
								$picked = $picked.concat(pair)
							}
							Pick(First) => {
								$picked = $picked.append(a)
							}
							Pick(Second) => {
								$picked = $picked.append(b)
							}
							Neither => {
								$many = $many.append(pre)
							}
							Retry(why) => return Err(Retry(why))
						}
					}
				}
			}
		}
		Ok({ chosen: found.keep_if(|n| $picked.contains(n)), many: $many })
	}

	## J5: the rules of `candidate`, but a prefix with exactly 2 package assets, one of them the URL, is `Ok({ published_at, other: Ok(the other name) })`. One asset: `other` is `Err(None)`.
	## 3 or more: `many_package_assets`. 2 assets and none is the URL: `other_asset`.
	release_check : Ingest.Target, Ingest.GithubRelease -> Try({ published_at : U64, other : Try(Str, [None]) }, Problem)
	release_check = |target, release| {
		mine = file_of(target)
		stable = stable_of_target(target)
		version = target.version.to_str()
		found = release.assets.keep_if(|n| is_package_asset(n) and stable_of(n, version) == stable)
		published = release.published_at.map_err(|_| github_bad("release"))
		if release.draft {
			Err(not_final(target.tag, "a draft"))
		} else if release.prerelease {
			Err(not_final(target.tag, "a prerelease"))
		} else {
			match found {
				[] => Err(no_package_asset(target.tag, stable))
				[one] if one != mine => Err(other_asset(target.tag, one))
				[_] => Ok({ published_at: published?, other: Err(None) })
				[a, b] => {
					if a == mine {
						Ok({ published_at: published?, other: Ok(b) })
					} else if b == mine {
						Ok({ published_at: published?, other: Ok(a) })
					} else {
						Err(other_asset(target.tag, a))
					}
				}
				_ => Err(many_package_assets(target.tag, stable, found.len()))
			}
		}
	}

	## Slice 314c1 (N3): with `prefix` "" an app beside a package or a platform is `Ok({})` too, in both directions. With a real prefix the app is still `app_beside_package`.
	## J6: the verdict for a pair. `mine` is the kind of the URL asset, `other` the read of the other asset.
	pair_verdict : { tag : Str, prefix : Str, mine_name : Str, other_name : Str, mine : Code.Kind, other : Ingest.KindRead } -> Try({}, Problem)
	pair_verdict = |input| match input.other {
		Unreadable(why) => Err(pair_unreadable(input.tag, input.other_name, why))
		Fault(why) => Err(pair_fault(input.tag, input.other_name, why))
		Read(other) => {
			if input.mine != App and other == App {
				Ok({})
			} else if input.mine == App and other != App and input.prefix == "" {
				Ok({})
			} else if input.mine == App and other != App {
				Err(app_beside_package(input.tag, input.mine_name, input.other_name))
			} else {
				Err(many_package_assets(input.tag, input.prefix, 2))
			}
		}
	}

	## J7: the problems of a pair (texts: the slice file section 9.1).
	app_beside_package : Str, Str, Str -> Problem
	app_beside_package = |tag, mine_name, other_name| Problem.new(NotACandidate, "the release ${tag} has the app ${mine_name} beside the package ${other_name}: only the package is a candidate. To publish the app as its own package, give its file a prefix that is its command name, for example mytool-<hash>.tar.zst")

	pair_unreadable : Str, Str, Str -> Problem
	pair_unreadable = |tag, other_name, why| Problem.new(NotACandidate, "the release ${tag} has 2 package assets, and ${other_name} cannot be read: ${why}. A release has one package asset for each prefix")

	pair_fault : Str, Str, Str -> Problem
	pair_fault = |tag, other_name, why| Problem.new(Upstream, "the release ${tag} has 2 package assets, and the read of ${other_name} failed: ${why}")

	## J15: `Ok(kind)` is `Read(kind)`. A refusal is `Unreadable` with the `detail` of its 422. No answer, a status, a body that breaks, a fault are `Fault`.
	kind_read_of : Try(Code.Kind, [Refused(ArchiveRead.Refusal), Upstream([Status(U16), NoAnswer, BodyRead]), Fault(Str)]) -> Ingest.KindRead
	kind_read_of = |result| match result {
		Ok(kind) => Read(kind)
		Err(Refused(r)) => Unreadable(ArchiveRead.problem(r).detail_of())
		Err(Upstream(e)) => Fault(ArchiveRead.upstream_problem(e).detail_of())
		Err(Fault(text)) => Fault(text)
	}

	## Slice 273b (Design Q668 (4)): the one warn log line of a release with 2 or more package assets of one prefix: `Ok(text)`, or `Err(None)` when no prefix has 2 or more.
	## Text (a proposal, TW24): `<full_name> <tag>: no candidate for the prefix engine- (2 package assets), no candidate for no prefix (3 package assets)`, the prefixes in order of first sight, joined with `, `.
	many_warning : { full_name : Str, tag : Str, assets : List(Str) } -> Try(Str, [None])

	## Slice 329a (Q735, V6, T2): the prefixes are the stable prefixes, with the version of `tag`.
	many_warning = |input| {
		version = tag_version(input.tag)
		prefixes = input.assets.keep_if(is_package_asset).map(|n| stable_of(n, version))
		parts = many_of(prefixes).map(|pre| "no candidate for ${if (pre == "") "no prefix" else "the prefix ${pre}"} (${prefixes.keep_if(|q| q == pre).len().to_str()} package assets)")
		if (parts.is_empty()) Err(None) else Ok("${input.full_name} ${input.tag}: ${Str.join_with(parts, ", ")}")
	}

	## The text of `.roc-version` at the tag (R-AP49): no white space at the ends.
	roc_version_of : Str -> Str
	roc_version_of = |text| text.trim()

	# ---- the write batch (D1 call 2, R-SG8, R-IK3, R-PU15, R-PU26, R-TP5) ----

	## One `names` row (R-IK3, R-RE22). `value`: the 32 hash bytes for kind 1 (bound as a blob), the UTF-8 bytes of the text for kinds 2 and 3 (bound as text).
	Name : { id : I64, kind : U8, value : List(U8) }

	## The rows of one ingest. Each id is a function of its name (R-IK2: `Id.name_id`). The batch writes them in the order of the slice file section 3.2.
	## - `names`: each name that a row of the plan refers to, once, sorted by `id`: the artifact hash, the platform hash (an app), each dep hash and each dep form
	##   (a dep with a version), the form of the release, the lower-case GitHub name.
	## - `new_targets`: the target names of the artifact with no code yet (`Code.target_code` gives `Err`), in the order of `artifact.target_names` (R-IK7).
	## - `artifact` (R-RE1): `kind` is the code (R-IK7), `exposes_json` the JSON array of the module names in header order (Q106-7), `platform_id` the id of `platform_hash`.
	## - `deps` (R-RE19): in the order of `artifact.deps` sorted by `alias`. `form` and `version` are `Err(None)` for a dep URL with no version. `is_platform` is `d.is_platform` (R-AP81; the statement writes it as `deps.platform`, 1 or 0).
	## - `target_names` (R-RE20): `artifact.target_names`, sorted.
	## - `leaf` (R-SG8 rows 1 and 2): `grp` the form, `version` `Semver.to_str`, `hash` the base58 hash, `time` the clock of the request.
	## - `release` (R-RE2): `repo` the id of `name`, `url` and `tag` of the target, `published_at` of GitHub. `yanked` 0, `withdrawn` NULL.
	## - `provenance_time` (R-PU15): `via` 3 (`ingest`), no claims, this time (the clock).
	## - `repo_row` (R-TP5): a new `repos` row, state `active` (0), no successor, `state_at` and `time` the clock. Not written when the row exists (slice 113 compares the ids, R-TP9).
	## - `check_row` (R-PU26, R-PU22): a new `repo_checks` row: `etag` and `checked_at` NULL, `next_check_at` = the clock + `Reads.interval_ms(Bool.False)` (1 h),
	##   `fail_count` 0, `app_installed` 0. Not written when the row exists.
	Plan : {
		names : List(Ingest.Name),
		new_targets : List(Str),
		artifact : { id : I64, kind : U8, exposes_json : Str, platform_id : Try(I64, [None]), roc_pin : Try(Str, [None]), size : U64 },
		deps : List({ alias : Str, dep : I64, form : Try(I64, [None]), version : Try(Version.Column, [None]), url : Str, is_platform : Bool }),
		target_names : List(Str),
		leaf : { grp : Str, version : Str, hash : Str, time : U64 },
		release : { form : I64, column : Version.Column, artifact : I64, repo : I64, url : Str, tag : Str, roc_version : Try(Str, [None]), published_at : U64 },
		provenance_time : U64,
		repo_row : { repo : I64, repository_id : U64, repository_owner_id : U64, time : U64 },
		check_row : { repo : I64, next_check_at : U64 },
	}

	plan : { target : Ingest.Target, repo : Ingest.Repo, artifact : Artifact.Row, published_at : U64, roc_version : Try(Str, [None]), now_ms : U64 } -> Ingest.Plan
	plan = |input| {
		t = input.target
		a = input.artifact
		hash_name = |h| { id: 0, kind: 1, value: hash_bytes(h) ?? [] }
		text_name = |kind, text| { id: 0, kind, value: text.to_utf8() }
		deps = Sorted.sort_with(a.deps, |x, y| Artifact.compare(x.alias, y.alias))
		dep_names = deps.join_map(
			|d| match d.version {
				Ok(_) => [hash_name(d.hash), text_name(2, d.group)]
				Err(None) => [hash_name(d.hash)]
			},
		)
		platform_names = match a.platform_hash {
			Ok(h) => [hash_name(h)]
			Err(None) => []
		}
		all = [hash_name(a.hash)].concat(platform_names).concat(dep_names).concat([text_name(2, t.form), text_name(3, t.name)])
		unique = all
			.map(|n| { ..n, id: Id.name_id(n.kind, n.value) })
			.fold([], |acc, n| if (acc.any(|m| m.id == n.id)) acc else acc.append(n))
		names = Sorted.sort_with(unique, |x, y| x.id.order_relative_to(y.id))
		id_of_hash = |h| Id.name_id(1, hash_bytes(h) ?? [])
		artifact_id = id_of_hash(a.hash)
		repo = Id.name_id(3, t.name.to_utf8())
		{
			names,
			new_targets: a.target_names.keep_if(|n| Code.target_code(n).is_err()),
			artifact: {
				id: artifact_id,
				kind: Code.kind_code(a.kind),
				exposes_json: Json.to_str(a.exposed),
				platform_id: a.platform_hash.map_ok(id_of_hash),
				roc_pin: a.roc_pin,
				size: a.size,
			},
			deps: deps.map(
				|d| {
					version = d.version.map_ok(|text| Semver.parse(text).map_ok(Version.column))
					match version {
						Ok(Ok(c)) => { alias: d.alias, dep: id_of_hash(d.hash), form: Ok(Reads.form_id(d.group)), version: Ok(c), url: d.url, is_platform: d.is_platform }
						_ => { alias: d.alias, dep: id_of_hash(d.hash), form: Err(None), version: Err(None), url: d.url, is_platform: d.is_platform }
					}
				},
			),
			target_names: Sorted.sort_with(a.target_names, Artifact.compare),
			leaf: { grp: t.form, version: t.version.to_str(), hash: t.hash, time: input.now_ms },
			release: {
				form: Reads.form_id(t.form),
				column: t.column,
				artifact: artifact_id,
				repo,
				url: t.url,
				tag: t.tag,
				roc_version: input.roc_version,
				published_at: input.published_at,
			},
			provenance_time: input.now_ms,
			repo_row: { repo, repository_id: input.repo.id, repository_owner_id: input.repo.owner_id, time: input.now_ms },
			check_row: { repo, next_check_at: input.now_ms + Reads.interval_ms(Bool.False) },
		}
	}

	# ---- the batch result ----

	## The constraint failure of `D1.batch!` (the platform `Sql.Constraint`, the same shape: lib/ has no platform import).
	Constraint : { kind : [PrimaryKey, Unique, ForeignKey, Check, NotNull, Trigger, Datatype, Other], message : Str }

	## `Trigger` with the message `label-conflict` (R-SG8 row 4, Q27): `LabelConflict` (409, `label_conflict(target, Err(None))`, R-AP68 row 11, Design Q164).
	## `PrimaryKey` with the message `UNIQUE constraint failed: names.id` (R-IK3): `IdCollision` (D1 call 3, then `collision`).
	## Each other failure (also `leaf-missing`, R-SG8 row 7, and a `PrimaryKey` of another table): `Fault` (500).
	batch_failure : Ingest.Constraint -> [LabelConflict, IdCollision, Fault]
	batch_failure = |c| match c.kind {
		Trigger if c.message == "label-conflict" => LabelConflict
		PrimaryKey if c.message == "UNIQUE constraint failed: names.id" => IdCollision
		_ => Fault
	}

	## One row of the detail read of R-IK3: `SELECT CAST(id AS TEXT) AS id, kind, CAST(value AS BLOB) AS value FROM names WHERE id IN (...)` with the ids of `plan.names`.
	NameRow : { id : Str, kind : I64, value : List(U8) }

	## R-IK3: the first name of `names` (in its order) for which a row has the same id and another (kind, value) gives 409 `id_collision(new, other)`.
	## A name is shown as text: kind 1 as base58, kinds 2 and 3 as UTF-8. With no such row (it cannot be), 409 `id_collision_unknown`.
	collision : List(Ingest.Name), List(Ingest.NameRow) -> Problem
	collision = |names, rows| {
		found = names.fold_until(
			Err(None),
			|acc, n| {
				other = rows.find_first(|r| r.id == n.id.to_str() and (r.kind != n.kind.to_i64() or r.value != n.value))
				match other {
					Ok(r) => Break(Ok(id_collision((n.kind, name_text(n.kind, n.value)), (r.kind.to_u8_wrap(), name_text(r.kind.to_u8_wrap(), r.value)), r.id)))
					Err(NotFound) => Continue(acc)
				}
			},
		)
		found ?? id_collision_unknown
	}

	## A name as text (R-IK3): kind 1 as base58, kinds 2 and 3 as UTF-8.
	name_text : U8, List(U8) -> Str
	name_text = |kind, value| if (kind == 1) (Base58.encode_hash(value) ?? "") else Str.from_utf8_lossy(value)

	## R-AP8: 201 when the `releases` statement of the batch has `changes` above 0, else 200 (another request wrote the label between the 2 calls, as Q109-6).
	status_of : U64 -> U16
	status_of = |release_changes| if (release_changes > 0) 201 else 200

	## The body of a 200 or 201 answer (R-AP8, TW24 proposal): `{"release":<Release.encode of the record>}`, no white space.
	answer_body : Release.Row -> Str
	answer_body = |release| "{\"release\":${Release.encode(release)}}"

	## R-AP8: the `Location` of a 201 answer.
	location : Str -> Str
	location = |hash| "/v1/artifacts/${hash}"

	## R-AP9: the `Cache-Control` of a 200 and a 201 answer.
	cache_control : Str
	cache_control = "no-store"

	# ---- the problems (R-AP21; the texts are proposals, slice file section 5) ----

	bad_body : Str -> Problem
	bad_body = |why| Problem.new(BadRequest, "the body must be a JSON object with the member url (text): ${why}")

	compat_needs_token : Problem
	compat_needs_token = Problem.new(Unauthenticated, "a body with compat needs a GitHub OIDC token (tln publish)")

	not_release_url : Str -> Problem
	not_release_url = |url| Problem.new(NotACandidate, "the url is not a GitHub release asset URL with a version and a hash (https://github.com/<owner>/<repo>/releases/download/<tag>/<hash>.tar.zst): ${url}")

	## R-PU32: the design gives this `detail`.
	not_public : Problem
	not_public = Problem.new(NotACandidate, "repository not found or not public")

	no_release : Str -> Problem
	no_release = |tag| Problem.new(NotACandidate, "the repository has no published release with the tag ${tag}")

	not_final : Str, Str -> Problem
	not_final = |tag, what| Problem.new(NotACandidate, "the release ${tag} is ${what}")

	## Slice 273b (Design Q668 (9)): `no_package_asset(tag, prefix)` and `many_package_assets(tag, prefix, count)` name the prefix when it is not empty (`engine-<hash>.tar.zst`).
	no_package_asset : Str, Str -> Problem
	no_package_asset = |tag, prefix| Problem.new(NotACandidate, "the release ${tag} has no package asset ${prefix}<hash>.tar.zst")

	many_package_assets : Str, Str, U64 -> Problem
	many_package_assets = |tag, prefix, n| Problem.new(NotACandidate, "the release ${tag} has ${n.to_str()} package assets ${prefix}<hash>.tar.zst, not 1")

	other_asset : Str, Str -> Problem
	other_asset = |tag, name| Problem.new(NotACandidate, "the package asset of the release ${tag} is ${name}, not the asset of the url")

	## R-PU19: the detail says to release a new version. `other` is the hash in the index when the pre-read saw it, `Err(None)` after a race (R-AP68, Design Q164).
	label_conflict : Ingest.Target, Try(Str, [None]) -> Problem
	label_conflict = |t, other| {
		seen : Str
		seen = match other {
			Ok(h) => Str.concat("the hash ", h)
			Err(None) => "another hash"
		}
		Problem.new(LabelConflict, "the label ${t.form} ${t.version.to_str()} has ${seen} in the index, not ${t.hash}: release a new version")
	}

	## R-IK3: `new` and `other` are (kind, text). Kind words: 1 `hash`, 2 `group`, 3 `repository`.
	id_collision : (U8, Str), (U8, Str), Str -> Problem
	id_collision = |(nk, new), (ok, other), id| Problem.new(IdCollision, "the ${kind_word(nk)} ${new} has the id ${id} of the ${kind_word(ok)} ${other} in the index")

	id_collision_unknown : Problem
	id_collision_unknown = Problem.new(IdCollision, "a name of the release has the id of another name in the index")

	kind_word : U8 -> Str
	kind_word = |k| match k {
		1 => "hash"
		2 => "group"
		_ => "repository"
	}

	## 502 `upstream`: `what` is `repository`, `release` or `.roc-version`.
	github_status : Str, U16 -> Problem
	github_status = |what, status| Problem.new(Upstream, "the GitHub ${what} read failed with status ${status.to_str()}")

	github_no_answer : Str -> Problem
	github_no_answer = |what| Problem.new(Upstream, "the GitHub ${what} read failed: no answer")

	github_bad : Str -> Problem
	github_bad = |what| Problem.new(Upstream, "the GitHub ${what} answer is not valid")
}
