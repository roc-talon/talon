## The pure part of the read routes (Registry 4: R-AP1, R-AP2, R-AP13, R-AP14, R-AP18, R-AP24, R-AP29, R-AP32, R-AP41, R-AP43; slice 106). No effect, no platform import.
## The effects (the D1 session and its one call, the Cache API, the clock, the headers) are in `worker/ReadRoutes.roc`.
## The tests are in `worker/tests/unit/ReadsTest.roc` (W0) and `worker/tests/cases/reads/` (W2).
## The ETag, the conditional request and the cache rules are design facts: R-AP53 (answers), R-AP54 (ETag, 304, 200), R-AP55 (Cache API, `Talon-Bookmark`), R-AP56 (path and query).
## The texts of the `detail` of a problem are proposals, accepted at the review (TW24): `docs/slices/106-read-routes.md` section 6.
## Every body is built here as text, so that two answers of one state have the same bytes and the same ETag (R-AP24, R-AP49).
import records.Sorted
import records.Artifact
import records.Closure
import records.Code
import base58.Base58
import records.Id
import PackageMeta
import records.Index
import records.Release
import semver.Semver
import Problem
import Version
import header.PackageUrl
import records.VersionPrefix

Reads :: [].{

	## R-AP14: at most this many releases in a page (first guess).
	page_limit : U64
	page_limit = 1000

	## R-AP1, R-AP2, R-AP13, R-AP14: the `Cache-Control` of a 200 answer and of a 304 answer. R-AP43 puts the answer in the Cache API for this time.
	cache_control : Str
	cache_control = "max-age=60"

	# ---- the ids of the request (R-IK2): bound as text by the platform (R-IK2 "Write"), so the type is I64 ----

	## Q658 part 3, R-DI4: a hash text has at least this many characters (roc unbundle refuses a shorter file name).
	hash_floor : U64
	hash_floor = 32

	## Q658, R-PK3: the 32 bytes of a hash text. The text is the base58 of the number, as roc writes it. A shorter text than `hash_floor` or any other fault is `BadHash`.
	## A text with leading `1` characters that roc does not write (a padded text) is `Padded(roc_text)`.
	hash_of_text : Str -> Try(List(U8), [BadHash, Padded(Str)])
	hash_of_text = |text| {
		if text.count_utf8_bytes() < hash_floor {
			return Err(BadHash)
		}
		match Base58.decode_hash(text) {
			Ok(bytes) => Ok(bytes)
			Err(NotCanonical) => Err(Padded(strip_ones(text)))
			Err(_) => Err(BadHash)
		}
	}

	## The text without its leading `1` characters (the text of roc). The number 0 is `1`.
	strip_ones : Str -> Str
	strip_ones = |text| {
		rest = if (text.starts_with("1")) strip_ones(text.drop_prefix("1")) else text
		if (rest == "") "1" else rest
	}

	## P2 (TW24): the `detail` of a bot row or a hint row with a bad hash text.
	hash_fault : Str -> Str
	hash_fault = |hash| match hash_of_text(hash) {
		Err(Padded(roc_text)) => "the hash ${hash} of a row has leading 1 characters that roc does not write; the text of this hash is ${roc_text}"
		_ => "the hash ${hash} of a row is not a base58 hash of 32 bytes"
	}

	## The id of an artifact from its hash text: `hash_of_text`, then `Id.name_id(1, bytes)`. Anything else is `Err(BadHash)`.
	## R-AP56: a text that is no hash is 404 `not-found` with the `detail` of an unknown hash (`no_artifact`) and no D1 call. This function only tells that the text is no hash.
	artifact_id : Str -> Try(I64, [BadHash])
	artifact_id = |hash| match hash_of_text(hash) {
		Ok(bytes) => Ok(Id.name_id(1, bytes))
		Err(_) => Err(BadHash)
	}

	## The id of a group from its URL form: `Id.name_id(2, the UTF-8 bytes)`.
	form_id : Str -> I64
	form_id = |form| Id.name_id(2, form.to_utf8())

	## The id of a GitHub name from the two path segments (R-AP56): the ASCII letters of `<owner>/<repo>` are made lower case, then `Id.name_id(3, bytes)`.
	## So `Roc-Lang`, `Unicode` and `roc-lang`, `unicode` give one id. Only ASCII letters change.
	repo_id : Str, Str -> I64
	repo_id = |owner, repo| Id.name_id(3, "${owner}/${repo}".with_ascii_lowercased().to_utf8())

	# ---- the query of GET /v1/releases (R-AP13, R-AP14) ----

	## The three query parameters as the request gives them (`Request.query`, percent-decoded).
	QueryInput : { group : Try(Str, [NotFound]), series : Try(Str, [NotFound]), after : Try(Str, [NotFound]) }

	## `ByGroup`: R-AP13, also with `after` (R-AP14 "`after` and `group` can go together"). `ByAfter`: R-AP14 alone.
	## `series` is checked with `Version.series_bounds`. `after` is decimal digits, no leading zero (only `0` itself), at most 2^63 - 1 (R-AP56).
	Query : [ByGroup({ group : Str, series : Try(Str, [None]), after : Try(U64, [None]) }), ByAfter(U64)]

	## The first rule that fails gives `BadRequest` (R-AP48 row 6, before any D1 call):
	## 1. no `group` and no `after`: `GET /v1/releases needs the query parameter group or after`
	## 2. `group` present and empty: `the query parameter group must not be empty`
	## 3. `after` present and not in the form of R-AP56 (empty, a sign, a point, a letter, a leading zero as in `007` and `00`, above 2^63 - 1):
	##    `the query parameter after must be a log index (decimal digits), got <text>`
	## 4. `series` present and `Version.series_bounds` gives `Err(BadSeries)`: `the query parameter series must be a series (M or 0.m), got <text>`
	## R-AP56: a `series` with no `group` and no `after` is rule 1 (400). With `after` and no `group` the `series` is ignored, also a bad one: `ByAfter`.
	parse_query : Reads.QueryInput -> Try(Reads.Query, Problem)
	parse_query = |q| match q.group {
		Err(NotFound) => match q.after {
			Err(NotFound) => Err(bad_request("GET /v1/releases needs the query parameter group or after"))
			Ok(text) => after_value(text).map_ok(|n| ByAfter(n))
		}
		Ok(group) => if group == "" {
			Err(bad_request("the query parameter group must not be empty"))
		} else {
			after : Try(U64, [None])
			after = match q.after {
				Err(NotFound) => Err(None)
				Ok(text) => Ok(after_value(text)?)
			}
			series = match q.series {
				Err(NotFound) => Ok(Err(None))
				Ok(text) => match Version.series_bounds(text) {
					Ok(_) => Ok(Ok(text))
					Err(BadSeries) => Err(bad_request("the query parameter series must be a series (M or 0.m), got ${text}"))
				}
			}?
			Ok(ByGroup({ group, series, after }))
		}
	}

	# ---- the ETag and the conditional request (R-AP24) ----

	## The ETag of a body: a strong ETag, the first 16 bytes of `Crypto.SHA256.hash(body)` as 32 lower-case hex digits, in double quotes.
	etag_of : List(U8) -> Str
	etag_of = |body| {
		hex = Crypto.SHA256.hash(body).to_hex()
		"\"${Str.from_utf8_lossy(hex.to_utf8().take_first(32))}\""
	}

	## `If-None-Match` against the current ETag (RFC 9110 13.1.2, weak comparison): the value is `*`, or a comma separated list of entity tags.
	## A tag `W/"x"` matches `"x"`. White space around a tag is ignored. A text that is no tag never matches (so `abc` does not match `"abc"`).
	etag_matches : Str, Str -> Bool
	etag_matches = |if_none_match, etag| {
		value = if_none_match.trim()
		if value == "*" {
			Bool.True
		} else {
			value.split_on(",").any(|item| strong_part(item.trim()) == etag)
		}
	}

	# ---- the cache decision and the session (R-AP43, R-AP41 row 5) ----

	## R-AP43: true when the request must not read the Cache API: the `Cache-Control` request header has the directive `no-cache`
	## (comma separated list, no case, white space around a directive ignored, the whole directive: `no-cachex` is not it), or the `Pragma`
	## request header has the directive `no-cache` (same list rule). R-AP55: no other directive counts (`max-age=0`, `no-store`, `private`), and no other header (`Expires`).
	bypass_cache : { cache_control : Try(Str, [NotFound]), pragma : Try(Str, [NotFound]) } -> Bool
	bypass_cache = |h| has_no_cache(h.cache_control) or has_no_cache(h.pragma)

	## R-AP41 row 5: the value of the request header `Talon-Bookmark` gives `After(<the value with white space cut>)`. No header, or an empty value: `Any`.
	session_of : Try(Str, [NotFound]) -> [Any, After(Str)]
	session_of = |bookmark| match bookmark {
		Ok(text) => if (text.trim() == "") Any else After(text.trim())
		Err(NotFound) => Any
	}

	# ---- checked (R-AP29) and repos (R-AP32) ----

	## R-PU22 (first guesses): 1 hour for a repository with no App installation, 24 hours for one with the App.
	interval_ms : Bool -> U64
	interval_ms = |app_installed| if (app_installed) 86_400_000 else 3_600_000

	## R-AP29: stale when `checked_at` is `Err(None)` (never read since the first ingest), or `now_ms - checked_at` is more than 2 intervals.
	## Exactly 2 intervals is not stale. A `checked_at` after `now_ms` is not stale.
	stale : { checked_at : Try(U64, [None]), app_installed : Bool, now_ms : U64 } -> Bool
	stale = |c| match c.checked_at {
		Err(None) => Bool.True
		Ok(at) => c.now_ms > at and c.now_ms - at > 2 * interval_ms(c.app_installed)
	}

	## The row of `repo_checks` joined with the name of the repo (`names.value`, kind 3).
	CheckRow : { name : Str, checked_at : Try(U64, [Missing]), app_installed : Bool }

	## An item of `checked` (R-AP29): `{name, checked_at, stale}`. It is the type of `records` (slice 104b).
	CheckedItem : Closure.Checked

	checked_of_row : Reads.CheckRow, U64 -> Reads.CheckedItem
	checked_of_row = |row, now_ms| {
		checked_at = row.checked_at.map_err(|_| None)
		{ name: row.name, checked_at, stale: stale({ checked_at, app_installed: row.app_installed, now_ms }) }
	}

	## The row of `repos` joined with the names of the repo and of the successor (`names.value`, kind 3). `state` is the code 0, 1, 2.
	RepoRow : { name : Str, state : I64, successor : Try(Str, [Missing]), state_at : U64, owner_action : Try(I64, [Missing]), owner_at : Try(U64, [Missing]) }

	## Slice 247b (R-AP32, R-PU30, Design Q626): the member `owner_changed` of an item. `owner_action` and `owner_at` are the columns `action` (1 `transfer`, 3 `recreate`, R-RE15) and `time` of the LAST event of the repo
	## (the largest `seq`) whose action is 1 or 3, from a sub-select of the statement that reads the `repos` row (no D1 call more, R-AP41). `Err(Missing)` (NULL, or no column) for both: none.
	## `owner_changed_of` is `Err(None)` for none and for no column. A row with only one of the 2 columns, or an action that is not 1 or 3, is `Err(BadRow(text))`.
	owner_changed_of : Try(I64, [Missing]), Try(U64, [Missing]) -> Try(Try(Closure.OwnerChanged, [None]), [BadRow(Str)])
	owner_changed_of = |action, at| match (action, at) {
		(Err(Missing), Err(Missing)) => Ok(Err(None))
		(Ok(1), Ok(time)) => Ok(Ok({ action: Transfer, at: time }))
		(Ok(3), Ok(time)) => Ok(Ok({ action: Recreate, at: time }))
		(Ok(code), Ok(_)) => Err(BadRow("the owner event action ${I64.to_str(code)} is not 1 or 3"))
		_ => Err(BadRow("the owner event has only one of the columns owner_action and owner_at"))
	}

	## An item of `repos` (R-AP32): `{name, state, successor, state_at}`. `state` is `active`, `missing` or `moved` on the wire. It is the type of `records` (slice 104b).
	RepoItem : Closure.Repo

	## A `state` that is not 0, 1 or 2 is `Err(BadRow)`.
	repo_item_of_row : Reads.RepoRow -> Try(Reads.RepoItem, [BadRow(Str)])
	repo_item_of_row = |row| {
		state = match row.state {
			0 => Ok(Active)
			1 => Ok(Missing)
			2 => Ok(Moved)
			other => Err(BadRow("repo ${row.name}: the state code ${I64.to_str(other)} is not known"))
		}?
		owner_changed = owner_changed_of(row.owner_action, row.owner_at)?
		Ok({ name: row.name, state, successor: row.successor.map_err(|_| None), state_at: row.state_at, owner_changed })
	}

	# ---- the rows of releases and artifacts ----

	## Slice 314b (K6, Design Q723): `kind` is the column `kind` of the artifact of the release (`artifacts.kind`: app 0, package 1, platform 2, R-IK7), `Err(Missing)` for no value.
	## One release as a D1 row (the SQL of the route joins `names`): `hash` is `names.value` of the artifact (a BLOB, the 32 bytes of the hash; it reads into
	## `List(U8)` with the `--opt=speed` build, slice file D106-1), `form` is `names.value`
	## of `releases.form`, `version` is `CAST(version AS TEXT)`, `repo` is `names.value` of `releases.repo` (kind 3), `yanked` is 0 or 1.
	ReleaseRow : {
		log_index : U64,
		hash : List(U8),
		form : Str,
		version : Str,
		version_text : Str,
		url : Str,
		tag : Try(Str, [Missing]),
		roc_version : Try(Str, [Missing]),
		repo : Try(Str, [Missing]),
		published_at : U64,
		yanked : Bool,
		withdrawn : Try(Str, [Missing]),
		vias : Try(Str, [Missing]),
		kind : Try(U8, [Missing]),
	}

	## The first columns of a `ReleaseRow`. The handlers read a release row in 2 parts, because the time of an `--opt=speed` build
	## doubles for each field of a record that is read from a row (research/worker-build-time). A new column goes into the smaller part.
	ReleaseHead : { log_index : U64, hash : List(U8), form : Str, version : Str, version_text : Str, url : Str, tag : Try(Str, [Missing]) }

	## The other columns of a `ReleaseRow`.
	ReleaseRest : { roc_version : Try(Str, [Missing]), repo : Try(Str, [Missing]), published_at : U64, yanked : Bool, withdrawn : Try(Str, [Missing]), vias : Try(Str, [Missing]), kind : Try(U8, [Missing]) }

	## The two parts of one row.
	release_row : Reads.ReleaseHead, Reads.ReleaseRest -> Reads.ReleaseRow
	release_row = |head, rest| {
		log_index: head.log_index,
		hash: head.hash,
		form: head.form,
		version: head.version,
		version_text: head.version_text,
		url: head.url,
		tag: head.tag,
		roc_version: rest.roc_version,
		repo: rest.repo,
		published_at: rest.published_at,
		yanked: rest.yanked,
		withdrawn: rest.withdrawn,
		vias: rest.vias,
		kind: rest.kind,
	}

	## Slice 122, R-AP49 `provenance`, R-PU15, R-RE9: the `via` texts of the provenance rows of a release, strongest first. `vias` is the column `vias` of the row: the codes of `provenance.via`
	## (R-RE9: `oidc` 0, `webhook` 1, `poll` 2, `ingest` 3) as decimal digits with a comma between them, in any order, for example `3,0`. NULL (`Err(Missing)`) when the release has no row.
	## The result has the texts of `Code.via_name`, in the order of `Code.via_sort`: `3,0` gives `["oidc", "ingest"]`. A code that is not 0 to 3, and a text that is not a list of codes, is `Err(BadRow(text))`.
	## No row (`Err(Missing)`) is the question Q122-1 of the slice file: until the human answers it, the result is `Err(BadRow(text))`.
	provenance_of : Try(Str, [Missing]) -> Try(List(Str), [BadRow(Str)])
	provenance_of = |vias| match vias {
		# Q341: a release with no row has the empty list.
		Err(Missing) => Ok([])
		Ok(text) => Ok(Code.via_sort(text.split_on(",").map_try(via_of_item)?))
	}

	via_of_item : Str -> Try(Str, [BadRow(Str)])
	via_of_item = |item| {
		code = U8.from_str(item).map_err(|_| BadRow("provenance: ${item} is not a via code"))?
		Code.via_name(code).map_err(|_| BadRow("provenance: the via code ${item} is not known"))
	}

	## Slice 314b, R-AP1, R-AP49, R-IK7: the kind of the artifact of a release from the column `kind` (`artifacts.kind`). No value (NULL, or a statement with no such column, as the closure and the ingest) is `Err(None)`: not known.
	kind_of : Try(U8, [Missing]) -> Try(Try(Code.Kind, [None]), [BadRow(Str)])
	kind_of = |column| match column {
		Err(Missing) => Ok(Err(None))
		Ok(code) => Code.kind_from_code(code).map_ok(|kind| Ok(kind)).map_err(|_| BadRow("release: ${U8.to_str(code)} is not a kind code"))
	}

	## The wire record of R-AP49. `provenance`: `provenance_of(row.vias)` (slice 122; a stub gives `[]` until the code agent writes it). `hash`: `Base58.encode_hash` of the 32 bytes; another length is `BadRow`. `group`: `form`. `version` and `series`: `Version.read`, then
	## `Semver.to_str` and `Version.series_of`. `yank_reason`: always `Err(None)` here (slice 246: the reason is not a column of the row, `with_reasons` sets it). The nullable columns are `Err(None)` when missing.
	## A hash with other than 32 bytes, or a version column that `Version.read` refuses, is `Err(BadRow)` with a text (the handler gives 500 `internal`, R-AP48).
	release_of_row : Reads.ReleaseRow -> Try(Release.Row, [BadRow(Str)])
	release_of_row = |row| {
		hash = base58_of_bytes(row.hash)?
		version = Version.read({ version: row.version, version_text: row.version_text }).map_err(|_| BadRow("release ${U64.to_str(row.log_index)}: the version column is not valid"))?
		Ok({
			log_index: row.log_index,
			hash,
			group: row.form,
			series: Version.series_of(version),
			version: version.to_str(),
			url: row.url,
			tag: row.tag.map_err(|_| None),
			roc_version: row.roc_version.map_err(|_| None),
			repo: row.repo.map_err(|_| None),
			published_at: row.published_at,
			yanked: row.yanked,
			yank_reason: Err(None),
			withdrawn: row.withdrawn.map_err(|_| None),
			provenance: provenance_of(row.vias)?,
			kind: kind_of(row.kind)?,
		})
	}

	## Slice 246, R-AP49, R-YK1: the reason of the last yank of a release (`yanks.reason`, NULL for none). The SQL of a read route gives one row for each yanked release of the page, as one more statement of its batch.
	## It is a separate list, so that `ReleaseRow` has no new field (slice file 3.5).
	## Slice 333 (Design Q738, R-AP49, R-RE10): `by_code` is the `by` code of the same last row (0 `author`, 1 `operator`, R-IK7), read in the same statement (R-AP41).
	ReasonRow : { log_index : U64, reason : Try(Str, [Missing]), by_code : Try(U8, [Missing]) }

	## Slice 246, R-AP49: the records of `releases` with `yank_reason` set. A release that is yanked and has a row in `reasons` gets its reason (`Err(Missing)` is none). Another release is not changed:
	## an unyanked release has no reason (an unyank gives null).
	with_reasons : List(Release.Row), List(Reads.ReasonRow) -> List(Release.Row)
	with_reasons = |releases, reasons| releases.map(
		|release| if release.yanked {
			match reasons.find_first(|r| r.log_index == release.log_index) {
				Ok(found) => {
					shown = { ..release, yank_reason: found.reason.map_err(|_| None) }
					match found.by_code {
						Ok(code) => { ..shown, yanked_by: yanker_name(code) }
						Err(Missing) => shown
					}
				}
				Err(NotFound) => release
			}
		} else {
			release
		},
	)

	## Slice 246b, Design Q627: as `with_reasons`, but a yanked release with no row in `reasons` (it has no row in `yanks`: `reasons_select` gives a row only for a release that has one) is `Err(BadRow)`.
	with_reasons_checked : List(Release.Row), List(Reads.ReasonRow) -> Try(List(Release.Row), [BadRow(Str)])
	with_reasons_checked = |releases, reasons| {
		missing = releases.find_first(|r| r.yanked and !reasons.any(|x| x.log_index == r.log_index))
		match missing {
			Ok(r) => Err(BadRow("release ${r.log_index.to_str()} is yanked and has no row in yanks"))
			Err(NotFound) => Ok(with_reasons(releases, reasons))
		}
	}

	## Slice 333 (R-RE10, R-IK7): the wire text of a `by` code of `yanks`: 0 `author`, 1 `operator`. A code that is not known gives its digits, so that the site does not retire the release (S-111).
	yanker_name : U8 -> Str
	yanker_name = |code| match code {
		0 => "author"
		1 => "operator"
		other => other.to_str()
	}

	## Slice 246: the `SELECT` that gives the `ReasonRow`s of the CTE `source` (`page` in `ReadRoutes`, `rel` in the closure): the reason of the last `yanks` row of each yanked release. The caller puts its `WITH` text before it.
	## Slice 333 (R-AP49, R-RE10, R-AP41): the same last row also gives `by`, in the same statement.
	reasons_select : Str -> Str
	reasons_select = |source| "SELECT r.log_index AS log_index, y.reason AS reason, y.by AS by_code FROM ${source} r JOIN yanks y ON y.release = r.log_index AND y.seq = (SELECT MAX(s.seq) FROM yanks s WHERE s.release = r.log_index) WHERE r.yanked = 1 AND EXISTS (SELECT 1 FROM yanks z WHERE z.release = r.log_index) ORDER BY r.log_index"

	## One artifact as D1 rows. `kind` is the code 0, 1, 2. `exposed_json` is `artifacts.exposes`: a JSON array of text in the order of the header (R-RE1). `hash` and `platform_hash` are `names.value` (the 32 bytes) as for `ReleaseRow`.
	ArtifactRow : { hash : List(U8), kind : I64, exposed_json : Str, platform_hash : Try(List(U8), [Missing]), roc_pin : Try(Str, [Missing]), size : U64 }

	## One row of `deps` with `hash` = `names.value` of `dep` (the 32 bytes), `form` = `names.value` of `deps.form`, `version` = `CAST(version AS TEXT)`.
	## `is_platform` is `deps.platform` (0 or 1, selected `AS is_platform`: `platform` is a reserved word of Roc), R-AP81.
	## `form` and `version` are NULL together (R-RE19). R-AP49: a dep with no `form` has `group` made from `url`: no scheme, no last segment (`<hash>.tar.zst`),
	## no `{v}`. Example: `https://example.com/pkg/lib/<hash>.tar.zst` gives `example.com/pkg/lib/`. Its `series` and `version` are `Err(None)`.
	DepRow : { alias : Str, hash : List(U8), form : Try(Str, [Missing]), version : Try(Str, [Missing]), version_text : Try(Str, [Missing]), url : Str, is_platform : Bool }

	## The artifact record of R-AP49 from its rows. `target_names` are the `targets.name` of `artifact_targets`. `kind` code to `Code.Kind` (an unknown code is `BadRow`).
	## `deps` series and version: as `release_of_row`, `Err(None)` when `version` is missing. The sort of deps and targets is done by `Artifact.encode`.
	artifact_of_rows : { artifact : Reads.ArtifactRow, deps : List(Reads.DepRow), target_names : List(Str) } -> Try(Artifact.Row, [BadRow(Str)])
	artifact_of_rows = |rows| {
		row = rows.artifact
		hash = base58_of_bytes(row.hash)?
		kind = match row.kind {
			0 => Ok(App)
			1 => Ok(Package)
			2 => Ok(Platform)
			other => Err(BadRow("artifact ${hash}: the kind code ${I64.to_str(other)} is not known"))
		}?
		exposed : Try(List(Str), _)
		exposed = Json.parse(row.exposed_json)
		platform_hash = match row.platform_hash {
			Ok(text) => Ok(base58_of_bytes(text)?)
			Err(Missing) => Err(None)
		}
		deps = rows.deps.map_try(dep_of_row)?
		Ok({
			hash,
			kind,
			exposed: exposed.map_err(|_| BadRow("artifact ${hash}: exposes is not a JSON array of text"))?,
			platform_hash,
			roc_pin: row.roc_pin.map_err(|_| None),
			size: row.size,
			deps,
			target_names: rows.target_names,
		})
	}

	# ---- the bodies (R-AP1, R-AP13, R-AP14, R-AP2) ----

	## Slice 314c1 (N10, Design Q724): true when the release has a derived label: a bare app. Its `url` is the real URL of the file with no prefix, and its `group` ends with the derived prefix.
	## N10 (the answer to Q-C1): the last segment of `group` is not empty (a file prefix), and the last segment of `url` is `<hash>.tar.zst` (a file with no prefix). The tag and the version do not count: the tag `01.0.0` has the version 1.0.0.
	is_derived : Release.Row -> Bool
	is_derived = |release| is_derived_label({ group: release.group, url: release.url, hash: release.hash })

	## N10 for the 3 fields of a row. `Reconcile` has only these.
	## Slice 329a (Design Q735, V5; Registry R-AP15): "a file with no prefix" is a file with no STABLE prefix: `0_5_0-<hash>.tar.zst` under the tag `0.5.0` counts as `<hash>.tar.zst`.
	## The version of the strip is the version of the tag in `url` (`tag_version`).
	is_derived_label : { group : Str, url : Str, hash : Str } -> Bool
	is_derived_label = |{ group, url, hash }| {
		parts = url.split_on("/")
		file = parts.last() ?? ""
		tag = parts.get(parts.len().minus_saturated(2)) ?? ""
		end = "${hash}.tar.zst"
		!group.ends_with("/") and url.ends_with("/${file}") and file.ends_with(end) and VersionPrefix.strip({ prefix: file.drop_suffix(end), version: tag_version(tag) }) == ""
	}

	## Slice 329a (Design Q735): the version text of a release tag, for `VersionPrefix.strip`: the one `X.Y.Z` run of the tag (roc rule, R-DI5), then the semver pre-release text when the tag has
	## `-<pre>` after the run (`v0.5.0` gives `0.5.0`, `0.6.0-rc1` gives `0.6.0-rc1`, `01.0.0` gives `1.0.0`). A tag with no run, or another text after it, gives `""` (no strip).
	tag_version : Str -> Str
	tag_version = |tag| match PackageUrl.parse("https://h/${tag}/a.tar.zst") {
		Err(_) => ""
		Ok(p) => {
			v = p.version()
			core = "${v.major.to_str()}.${v.minor.to_str()}.${v.patch.to_str()}"
			match p.url_form().split_on("{v}") {
				[_, after] => {
					suffix = after.drop_suffix("/")
					if suffix == "" {
						core
					} else if suffix.starts_with("-") and !suffix.contains("/") {
						"${core}${suffix}"
					} else {
						""
					}
				}
				_ => ""
			}
		}
	}

	## N9, N11: the rows in 2 lists, each in the order of `rows`.
	split_apps : List(Release.Row) -> { releases : List(Release.Row), apps : List(Release.Row) }
	split_apps = |rows| { releases: rows.keep_if(|r| !is_derived(r)), apps: rows.keep_if(is_derived) }

	# Slice 314c1 (N9, N11): the three bodies take ALL the rows in `releases`, as before. A derived row (`is_derived`) goes to the member `apps`, each other row to `releases`. The order of the rows is kept in each list.
	# So the 404 of R-AP1, the limit of a page and `repos` are for both lists together, with no change in `ReadRoutes`.

	## R-AP1 and R-AP13 (R-AP53): `Index.encode_releases` of `records` (slice 124): `{"releases":[<Release.encode each>],"checked":<item or null>,"repos":[<items>]}`. No white space.
	## The items of `repos` are sorted by `name` (bytes) here, because the encoder writes the lists in the order given (R-AP53).
	releases_body : { releases : List(Release.Row), checked : Try(Reads.CheckedItem, [None]), repos : List(Reads.RepoItem) } -> Str
	releases_body = |a| {
		{ releases, apps } = split_apps(a.releases)
		Index.encode_releases({ releases, apps, checked: a.checked, repos: sorted_repos(a.repos) })
	}

	## R-AP14 without a group: `Index.encode_page`: `{"releases":[..],"repos":[..]}`.
	page_body : { releases : List(Release.Row), repos : List(Reads.RepoItem) } -> Str
	page_body = |a| {
		{ releases, apps } = split_apps(a.releases)
		Index.encode_page({ releases, apps, repos: sorted_repos(a.repos) })
	}

	## R-AP2 (R-AP53): `Index.encode_detail`: `{"artifact":<Artifact.encode>,"releases":[..],"repos":[..]}`.
	artifact_body : { artifact : Artifact.Row, releases : List(Release.Row), repos : List(Reads.RepoItem) } -> Str
	artifact_body = |a| {
		{ releases, apps } = split_apps(a.releases)
		Index.encode_detail({ artifact: a.artifact, releases, apps, repos: sorted_repos(a.repos) })
	}

	## Slice 320, P12: R-AP2 with the metadata of the artifact (`artifact_about`). `Err(None)`: no row, and the body is `artifact_body` of the same arguments, byte for byte.
	## `Ok(fields)`: the same body with the member `about` last: `"about":{"description":<text or null>,"docs":<text or null>,"license":<text or null>,"tags":[..]}`.
	artifact_body_about : { artifact : Artifact.Row, releases : List(Release.Row), repos : List(Reads.RepoItem), about : Try(PackageMeta.Fields, [None]) } -> Str
	artifact_body_about = |a| {
		body = artifact_body({ artifact: a.artifact, releases: a.releases, repos: a.repos })
		match a.about {
			Err(None) => body
			Ok(fields) => "${body.drop_suffix("}")},\"about\":${about_json(fields)}}"
		}
	}

	## Slice 322, F1, F2: R-AP2 with all keys of the file. The members of `about` in alphabetical order: `description`, `docs`, `license`, `module_docs`, `tags` (no `example`, Design Q730 (7)).
	## `module_docs` is left out when absent, so a file without it gives the body of `artifact_body_about`, byte for byte. `Err(None)`: no row, the body of `artifact_body`.
	artifact_body_file : { artifact : Artifact.Row, releases : List(Release.Row), repos : List(Reads.RepoItem), about : Try(PackageMeta.File, [None]) } -> Str
	artifact_body_file = |a| {
		body = artifact_body({ artifact: a.artifact, releases: a.releases, repos: a.repos })
		match a.about {
			Err(None) => body
			Ok(file) => "${body.drop_suffix("}")},\"about\":${about_file_json(file)}}"
		}
	}

	## F1, F2: the object of the member `about` with all keys. `module_docs` is left out when absent: then it is `about_json` of the fields, byte for byte.
	about_file_json : PackageMeta.File -> Str
	about_file_json = |file| {
		f = file.fields
		module_docs = match file.module_docs {
			Ok(text) => "\"module_docs\":${Json.to_str(text)},"
			Err(None) => ""
		}
		"{\"description\":${text_or_null(f.description)},\"docs\":${text_or_null(f.docs)},\"license\":${text_or_null(f.license)},${module_docs}\"tags\":${Json.to_str(f.tags)}}"
	}

	## The object of the member `about`, with the members in alphabetical order.
	about_json : PackageMeta.Fields -> Str
	about_json = |f| "{\"description\":${text_or_null(f.description)},\"docs\":${text_or_null(f.docs)},\"license\":${text_or_null(f.license)},\"tags\":${Json.to_str(f.tags)}}"

	text_or_null : Try(Str, [None]) -> Str
	text_or_null = |value| match value {
		Ok(text) => Json.to_str(text)
		Err(None) => "null"
	}

	## Slice 320, P1: one row of the table `artifact_about`. NULL is an absent text.
	## Slice 322: and `module_docs` (5 fields, the limit is 10).
	AboutRow : { description : Try(Str, [Missing]), tags : Str, license : Try(Str, [Missing]), docs : Try(Str, [Missing]), module_docs : Try(Str, [Missing]) }

	## The fields of the rows of one artifact: no row is `Err(None)`. A stored `tags` that is not a list of text (it cannot be, the Worker writes it) gives no tags.
	about_of_rows : List(Reads.AboutRow) -> Try(PackageMeta.File, [None])
	about_of_rows = |rows| match rows {
		[] => Err(None)
		[row, ..] => {
			tags : Try(List(Str), _)
			tags = Json.parse(row.tags)
			fields = { description: row.description.map_err(|_| None), tags: tags ?? [], license: row.license.map_err(|_| None), docs: row.docs.map_err(|_| None) }
			Ok({ fields, module_docs: row.module_docs.map_err(|_| None) })
		}
	}

	# ---- the problems of the three routes (R-AP21) ----

	## R-AP1, 404: `no indexed release for <owner>/<repo>` (the two path segments as sent).
	no_repo_releases : Str, Str -> Problem
	no_repo_releases = |owner, repo| Problem.new(NotFound, "no indexed release for ${owner}/${repo}")

	## R-AP2, 404: `no artifact <hash>` (the path segment as sent).
	no_artifact : Str -> Problem
	no_artifact = |hash| Problem.new(NotFound, "no artifact ${hash}")

	# ---- helpers (private use) ----

	bad_request : Str -> Problem
	bad_request = |detail| Problem.new(BadRequest, detail)

	max_after : U64
	max_after = 9223372036854775807

	## R-AP56: decimal digits, no leading zero (only `0` itself), at most 2^63 - 1.
	after_value : Str -> Try(U64, Problem)
	after_value = |text| {
		bytes = text.to_utf8()
		digits = !bytes.is_empty() and bytes.all(|b| b >= '0' and b <= '9')
		plain = bytes.len() == 1 or bytes.first() != Ok('0')
		number = if (digits and plain) U64.from_str(text).map_err(|_| BadNumber) else Err(BadNumber)
		match number {
			Ok(n) if n <= max_after => Ok(n)
			_ => Err(bad_request("the query parameter after must be a log index (decimal digits), got ${text}"))
		}
	}

	## The tag of an entity tag with the weak mark `W/` cut (RFC 9110 13.1.2 weak comparison).
	strong_part : Str -> Str
	strong_part = |tag| tag.drop_prefix("W/")

	## R-AP55: the directive `no-cache` in a comma separated list, no case, white space around a directive ignored.
	has_no_cache : Try(Str, [NotFound]) -> Bool
	has_no_cache = |header| match header {
		Ok(text) => text.split_on(",").any(|item| item.trim().caseless_ascii_equals("no-cache"))
		Err(NotFound) => Bool.False
	}

	## The 32 bytes of a hash become its base58 text (R-IK1). Another length is `BadRow`.
	base58_of_bytes : List(U8) -> Try(Str, [BadRow(Str)])
	base58_of_bytes = |bytes| if (bytes.len() == 32) Ok(Base58.encode_hash(bytes) ?? "") else Err(BadRow("a hash has ${U64.to_str(bytes.len())} bytes, not 32"))

	## R-AP49: one dep. With a `form`, its group is `form`. Without one, the group is made from `url`.
	dep_of_row : Reads.DepRow -> Try(Artifact.Dep, [BadRow(Str)])
	dep_of_row = |dep| {
		hash = base58_of_bytes(dep.hash)?
		column = match dep.version {
			Ok(version) => Ok(Version.read({ version, version_text: dep.version_text ?? "" }))
			Err(Missing) => Err(None)
		}
		version : Try(Semver, [None])
		version = match column {
			Ok(read) => Ok(read.map_err(|_| BadRow("dep ${dep.alias}: the version column is not valid"))?)
			Err(None) => Err(None)
		}
		Ok({
			alias: dep.alias,
			hash,
			group: match dep.form {
				Ok(form) => form
				Err(Missing) => group_of_url(dep.url)
			},
			series: version.map_ok(Version.series_of),
			version: version.map_ok(|v| v.to_str()),
			url: dep.url,
			is_platform: dep.is_platform,
		})
	}

	## R-AP49 (Q106-8): the URL with no scheme and no last segment.
	group_of_url : Str -> Str
	group_of_url = |url| {
		rest = match url.split_on("://") {
			[_, .. as after] => Str.join_with(after, "://")
			_ => url
		}
		"${Str.join_with(rest.split_on("/").drop_last(1), "/")}/"
	}

	## R-AP53: `repos` sorted by `name` (bytes).
	sorted_repos : List(Reads.RepoItem) -> List(Reads.RepoItem)
	sorted_repos = |repos| Sorted.sort_with(repos, |a, b| Artifact.compare(a.name, b.name))
}
