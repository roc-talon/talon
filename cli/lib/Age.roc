import Channel
import Pin
import toml.Value

## The age test of `min-release-age` and the list `min-release-age-exclude` (R-C7, R-C11 to R-C16). Pure functions only.
Age :: [].{

	## R-C12: `owner/repo` or `owner/*`. Each part is not empty, has only ASCII letters, digits, `-`, `_` and `.`, and is not `.` or `..`. `*` is allowed only as the whole repo part.
	check : Str -> Try({}, [BadPattern])
	check = |pattern| parse(pattern).map_ok(|_| {})

	## R-C12: true when the pattern is valid, the name is `Ok`, and the owner (and the repo, for `owner/repo`) are equal in an ASCII case-insensitive compare.
	matches : { pattern : Str, name : Try(Str, [NoName]) } -> Bool
	matches = |input| match (parse(input.pattern), input.name) {
		(Ok(pattern), Ok(name)) => match name.split_on("/") {
			[owner, repo] => owner.caseless_ascii_equals(pattern.owner) and (pattern.repo == "*" or repo.caseless_ascii_equals(pattern.repo))
			_ => Bool.False
		}
		_ => Bool.False
	}

	## R-C12, R-C16: the first pattern of the list that matches the name, as written.
	first_match : { patterns : List(Str), name : Try(Str, [NoName]) } -> Try(Str, [None])
	first_match = |input| input.patterns.find_first(|pattern| Age.matches({ pattern, name: input.name })).map_err(|_| None)

	## R-C14: the union of the two lists. The `talon.toml` list first, then the `config.toml` list. A text that is in the list already is not added again.
	join : { project : List(Str), user : List(Str) } -> List(Str)
	join = |lists| lists.project.concat(lists.user).fold([], |acc, pattern| if (acc.contains(pattern)) acc else acc.append(pattern))

	## R-C7, R-C15: the one age test. `min_age` 0 hides nothing. A release at exactly `min_age` seconds is visible.
	hides : { now : U64, min_age : U64, published_at : U64, exclude : List(Str), name : Try(Str, [NoName]) } -> Bool
	hides = |input| young(input) and Age.first_match({ patterns: input.exclude, name: input.name }).is_err()

	## R-C15, R-DT4: the time of a candidate that the solver sees (slice 082). 0 when a pattern matches the name and the release is not after the snapshot. Else the real time, so that the snapshot still hides a later release.
	seen : { published_at : U64, snapshot : Try(U64, [None]), exclude : List(Str), name : Try(Str, [NoName]) } -> U64
	seen = |input| {
		after_snapshot = match input.snapshot {
			Ok(snapshot) => input.published_at > snapshot
			Err(None) => Bool.False
		}
		if (!after_snapshot and Age.first_match({ patterns: input.exclude, name: input.name }).is_ok()) 0 else input.published_at
	}

	## R-C16, R-C7 (Q732): the note when a release is younger than `min_age` and only a pattern keeps it visible. The text has no `note: ` prefix. An empty `version` (a compiler) is left out with its space.
	## `<id> <version> was released <n> ago, less than min-release-age (<m>) ago. It is not hidden by min-release-age-exclude: <pattern>`.
	note : { id : Str, version : Str, now : U64, min_age : U64, published_at : U64, exclude : List(Str), name : Try(Str, [NoName]) } -> Try(Str, [None])
	note = |input| match Age.first_match({ patterns: input.exclude, name: input.name }) {
		Ok(pattern) if young(input) => Ok("${young_text(input)}. It is not hidden by min-release-age-exclude: ${pattern}")
		_ => Err(None)
	}

	## R-C7 (Q732): the note of a version that the user named and that is younger than `min_age`. The text has no `note: ` prefix: `<id> <version> was released <n> ago, less than min-release-age (<m>) ago. It is used because the version is named.`
	## `Err(None)` when the release is old enough (at exactly `min_age`: old enough) and for `min_age` 0.
	named_note : { id : Str, version : Str, now : U64, min_age : U64, published_at : U64 } -> Try(Str, [None])
	named_note = |input| if (young(input)) Ok(Age.named_text(input)) else Err(None)

	## R-C7 (Q732): the text of `named_note`, with no age test (the caller knows that the release is young).
	named_text : { id : Str, version : Str, now : U64, min_age : U64, published_at : U64 } -> Str
	named_text = |input| "${young_text(input)}. It is used because the version is named."

	## Slice 328 (R-C7, R-C18, Design Q733): `<n>` of the notes: the age in whole hours under one day (`15h`), else in whole days, rounded down.
	age_text : U64 -> Str
	age_text = |seconds| age_unit(seconds)

	## Slice 328 (R-C7, R-C18, R-C21): `<m>` of the notes: the setting in whole days when it is a whole number of days (`2d`), else in whole hours (`36h`).
	setting_text : U64 -> Str
	setting_text = |seconds| setting_unit(seconds)

	## R-C15: the name that a pattern compares for a compiler: `roc-lang/nightlies` for a nightly, `roc-lang/roc` for a release.
	compiler_name : Str -> Str
	compiler_name = |id| if (Pin.is_nightly(id)) "roc-lang/nightlies" else "roc-lang/roc"

	## R-C15, R-CH9 (Design Q614 item 6): the name of a build, given the channel tables. A user-channel build has the `source` of its table. With no table, it has the `source` that its `.talon.json`
	## recorded. With none, `Err(NoName)`: no pattern matches. A nightly and a release always have a name (`compiler_name`).
	compiler_name_in : { tables : List({ name : Str, source : Str, tag_prefix : Str }), recorded : Try(Str, [None]) }, Str -> Try(Str, [NoName])
	compiler_name_in = |facts, id| match Channel.parse_id(id) {
		Ok(parsed) if parsed.prefix != "nightly-" => match facts.tables.find_first(|t| t.tag_prefix == parsed.prefix) {
			Ok(table) => Ok(table.source)
			Err(_) => facts.recorded.map_err(|_| NoName)
		}
		_ => Ok(Age.compiler_name(id))
	}

	## R-C11, R-C13: the value of the key `min-release-age-exclude`, or the reason that it is wrong. The caller adds the path, the line and the key.
	read_list : Value -> Try(List(Str), Str)
	read_list = |value| match value {
		Value.Array(items) => items.map_try(read_pattern)
		_ => Err(not_a_list)
	}
}

day : U64
day = 86400

not_a_list : Str
not_a_list = "must be a list of owner/repo or owner/* patterns"

# The first part of both notes (R-C7, R-C16): `<who> was released <n> ago, less than min-release-age (<m>) ago`.
young_text : { id : Str, version : Str, now : U64, min_age : U64, published_at : U64, .. } -> Str
young_text = |input| {
	who = if (input.version.is_empty()) input.id else "${input.id} ${input.version}"
	"${who} was released ${age_unit(input.now.minus_saturated(input.published_at))} ago, less than min-release-age (${setting_unit(input.min_age)}) ago"
}

# `<n>`: whole hours under one day, else whole days, rounded down.
age_unit : U64 -> Str
age_unit = |seconds| if (seconds < day) "${(seconds // 3600).to_str()}h" else "${(seconds // day).to_str()}d"

# `<m>`: the setting in whole days when it is a whole number of days, else in whole hours.
setting_unit : U64 -> Str
setting_unit = |seconds| if (seconds % day == 0) "${(seconds // day).to_str()}d" else "${(seconds // 3600).to_str()}h"

young : { now : U64, min_age : U64, published_at : U64, .. } -> Bool
young = |input| input.min_age > 0 and input.published_at + input.min_age > input.now

read_pattern : Value -> Try(Str, Str)
read_pattern = |item| match item {
	Value.String(pattern) => match Age.check(pattern) {
		Ok({}) => Ok(pattern)
		Err(BadPattern) => Err("'${pattern}' must be owner/repo or owner/*")
	}
	_ => Err(not_a_list)
}

# The one parser of a pattern, for `check` and `matches`.
parse : Str -> Try({ owner : Str, repo : Str }, [BadPattern])
parse = |pattern| match pattern.split_on("/") {
	[owner, repo] if good_part(owner) and (repo == "*" or good_part(repo)) => Ok({ owner, repo })
	_ => Err(BadPattern)
}

good_part : Str -> Bool
good_part = |part| !part.is_empty() and part != "." and part != ".." and part.to_utf8().all(good_byte)

good_byte : U8 -> Bool
good_byte = |b| (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9') or b == '-' or b == '_' or b == '.'
