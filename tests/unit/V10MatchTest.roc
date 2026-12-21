import lib.AuditCheck
import lib.AuditTypes
import lib.ClosureIndex
import lib.Index
import lib.UnknownValues
import records.Closure as Wire
import records.Release

V10MatchTest :: [].{}

# Slice 329b, the decisions of the user of 2026-12-21 (Design Q735 V10, CLI R-DI6): `same_form(stable_form(row.group, row.version), <form>)` applies to each match of a header value to a
# registry row: the closure answer (`ClosureIndex`), the R-DT5 snapshot (here: R-AP28 case 1 with `--snapshot log:N`, `UnknownValues.classify` with `snapshot`), the R-AU7 warnings
# (`AuditCheck.resolve_findings`) and `tln audit` (`AuditCheck.state_of`, `of_answer`). A row of the stable form wins, also when it is yanked and the old raw row is live. The old raw rows are
# in the same URL form, so they give no R-DI6 note of "another URL form".
# World: the platform of `lukewilliamboswell/roc-native-windows`. The header names the raw URL `.../0.1.2/roc-native-windows-0_1_2-<h5>.tar.zst`. An old raw row has the group
# `.../{v}/roc-native-windows-0_1_2-` (log 883, 884: written before slice 329a); a new row has the stable group `.../{v}/roc-native-windows-`.

h4 = "4W8SHzvwet9hH9qZewJ1J1CVQoH7YKA6zyijWFTB3y1w"

h5 = "6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS"

h6 = "7CLzCK6qUz7zmj6nvBxMEFu11HPwQTnCovKiyWzDSLTW"

base : Str
base = "https://github.com/lukewilliamboswell/roc-native-windows/releases/download"

form : Str
form = "github.com/lukewilliamboswell/roc-native-windows/releases/download/{v}/"

stable : Str
stable = "${form}roc-native-windows-"

raw_of : Str -> Str
raw_of = |version| "${form}roc-native-windows-${version.replace_each(".", "_")}-"

url_of : Str, Str -> Str
url_of = |version, hash| "${base}/${version}/roc-native-windows-${version.replace_each(".", "_")}-${hash}.tar.zst"

row : { log_index : U64, hash : Str, group : Str, version : Str, yanked : Bool } -> Release.Row
row = |r| {
	log_index: r.log_index,
	hash: r.hash,
	group: r.group,
	series: "0.1",
	version: r.version,
	url: url_of(r.version, r.hash),
	tag: Ok(r.version),
	roc_version: Err(None),
	repo: Ok("lukewilliamboswell/roc-native-windows"),
	published_at: 1790000000000 + r.log_index * 1000,
	yanked: r.yanked,
	yank_reason: if (r.yanked) Ok("broken build") else Err(None),
	withdrawn: Err(None),
	provenance: ["ingest"],
	kind: Err(None),
}

# The old raw row of 0.1.2 (log 883) and the new stable row of 0.1.2 (after the re-scan of slice 329 section 6), with the same hash.
old_live : Release.Row
old_live = row({ log_index: 883, hash: h5, group: raw_of("0.1.2"), version: "0.1.2", yanked: Bool.False })

old_yanked : Release.Row
old_yanked = { ..old_live, yanked: Bool.True, yank_reason: Ok("broken build") }

new_live : Release.Row
new_live = row({ log_index: 900, hash: h5, group: stable, version: "0.1.2", yanked: Bool.False })

new_yanked : Release.Row
new_yanked = { ..new_live, yanked: Bool.True, yank_reason: Ok("broken build") }

answer_of : List(Release.Row) -> Wire.Answer
answer_of = |releases| {
	artifacts: [],
	releases,
	apps: [],
	epochs: [],
	runs: [],
	nearest: [],
	hints: [],
	log_size: 901,
	unknown: [],
	checked: [],
	repos: [],
}

# The audit entry of the header value pf (the walk row: its id is the raw URL, its form is the stable form, Design R-ID2).
entry : AuditTypes.Entry
entry = {
	url: url_of("0.1.2", h5),
	name: "lukewilliamboswell/roc-native-windows/native-windows",
	group: stable,
	version: "0.1.2",
	hash: h5,
	alias: Ok("pf"),
	edge: "pf",
	via: [],
	tool: Err(None),
	members: ["p1/main.roc"],
	why: "lukewilliamboswell/roc-native-windows/native-windows",
}

# R-AU1 R-AU2 R-DI6 V10 (the user, 2026-12-21): a row of the stable form wins, also when it is yanked and the old raw row is live. The old raw row comes first in the answer.
# `tln audit` then reports the yank of the stable row. With only the old raw row, that row is the row of the entry (V10).
expect {
	state = |releases| AuditCheck.state_of({ answer: answer_of(releases), entry }).map_ok(|s| (s.row.log_index, s.row.yanked))
	reasons = |releases| AuditCheck.of_answer({ answer: answer_of(releases), entries: [entry] }).findings.map(|f| AuditCheck.reason_text(f.reason))
	got = (
		state([old_live, new_yanked]),
		reasons([old_live, new_yanked]),
		state([old_yanked, new_live]),
		reasons([old_yanked, new_live]),
		state([old_yanked]),
		reasons([old_yanked]),
	)
	want = (
		Ok((900, Bool.True)),
		["yanked"],
		Ok((900, Bool.False)),
		[],
		Ok((883, Bool.True)),
		["yanked"],
	)
	if got != want {
		dbg got
	}
	got == want
}

# R-AU7 R-DI6 V10 (the user, 2026-12-21: every header-row match): the warnings of a resolve come from the same row as `tln audit`. A yanked stable row with a live old raw row: 1 warning.
# A yanked old raw row alone: 1 warning (V10 matches it). A live stable row with a yanked old raw row: no warning.
expect {
	warned = |releases| AuditCheck.resolve_findings({ answers: [answer_of(releases)], entries: [entry], items: [] }).map(|f| AuditCheck.reason_text(f.reason))
	got = (warned([old_live, new_yanked]), warned([old_yanked]), warned([old_yanked, new_live]))
	want = (["yanked"], ["yanked"], [])
	if got != want {
		dbg got
	}
	got == want
}

# R-DT5 R-AP28 (case 1, also with `--snapshot log:N`) V10 (the user, 2026-12-21: every header-row match): an unknown header hash whose label (stable group, version) has an old raw row
# with another hash is case 1 (`Label`), with a snapshot and without one. `anchor_note` (R-AP28, R-DI11): an old raw row of the group is a row of the group, so no `fixed: not in the registry index`.
expect {
	header = url_of("0.1.2", h6)
	other = row({ log_index: 883, hash: h4, group: raw_of("0.1.2"), version: "0.1.2", yanked: Bool.False })
	cases = |snapshot| UnknownValues.classify({ unknown: [h6], urls: [header], releases: [other], snapshot }).map(|v| (v.hash, v.case))
	got = (
		cases(Bool.True),
		cases(Bool.False),
		UnknownValues.anchor_note({ end: Archive, url: header, releases: [other] }),
	)
	want = (
		[(h6, Label({ other: Ok(h4) }))],
		[(h6, Label({ other: Ok(h4) }))],
		Err(None),
	)
	if got != want {
		dbg got
	}
	got == want
}

# R-DI6 R-AD31 V10 (the user, 2026-12-21: "V10 first, no note"): `tln add` with a registry. The rows of the repository are an old raw row (0.1.1) and a stable row (0.1.2). Both are in the
# one URL form `.../{v}/roc-native-windows-`, so `Index.new_entry` gives no note of another URL form, and the list has both, each with the real URL of its row (V3).
expect {
	rows = [
		row({ log_index: 883, hash: h4, group: raw_of("0.1.1"), version: "0.1.1", yanked: Bool.False }),
		new_live,
	]
	list = ClosureIndex.candidates({ releases: rows, artifacts: [], name: "lukewilliamboswell/roc-native-windows/native-windows" })
	got = Index.new_entry({ name: "lukewilliamboswell/roc-native-windows", list, range: "*" }).map_ok(|e| (e.form, e.list.map(|c| c.url), e.note))
	want = Ok((stable, [url_of("0.1.1", h4), url_of("0.1.2", h5)], Err(None)))
	if got != want {
		dbg got
	}
	got == want
}
