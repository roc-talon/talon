import lib.ClosureRequest
import lib.Pin

LineWindowTest :: [].{}

# Slice 269c2 (docs/slices/269c-release-selection.md, section "269c2 tests"), B10, F10. Rules: R-AP16 R-AP60 R-AP74 R-NS3 Q648 (D-LINE of slice 267: a window has the ends of one line).
# `ClosureRequest.Domain` gets the optional field `held ?: Str`: H, the compiler that the command holds (the pin, else the selected compiler). With H the window of `Free` and `Report` is in the line of H only: its oldest and newest ends are the
# oldest and the newest staying rows of that line (a nightly by date, a release by version), and the rows of the other line have no part. Without `held` the code is as before. `Held(id)` does not change.
# This module calls a field that does not exist yet (red on purpose: a compile error), so it has a driver of its own, tests/unit/l0-16.roc.
# The rows are the compiler list of the registry with the release rows of slice 269d1 (the leaves, D-ASSET). Until 269d1 the list has nightlies only: a release end is then a missing end (R-AP60). That case is a question of the slice file (Q269c2-2), not tested here.
# The dates: the releases are dated before and between the nightlies, so the date order of today puts r010 first and r011 between n2 and n3: the 2 orders disagree.
n1 = "nightly-2026-10-01-1111111"

n2 = "nightly-2026-10-05-2222222"

n3 = "nightly-2026-10-09-3333333"

n4 = "nightly-2026-10-13-4444444"

r010 = "0.1.0"

r011 = "0.1.1"

r012 = "0.1.2"

rows = [
	{ id: n3, published_at: 1791540000, log_index: 3 },
	{ id: r011, published_at: 1791300000, log_index: 6 },
	{ id: n1, published_at: 1790848800, log_index: 1 },
	{ id: r010, published_at: 1790000000, log_index: 5 },
	{ id: n4, published_at: 1791885600, log_index: 4 },
	{ id: n2, published_at: 1791194400, log_index: 2 },
	{ id: r012, published_at: 1791890000, log_index: 7 },
]

two_days = 172800

# A full record: an optional field cannot be added with the update syntax (`d(n2)` is a compile error).
dom : Str, U64, Try(Str, [Unset]), Bool, ClosureRequest.Snapshot -> ClosureRequest.Domain
dom = |held, min_age, req, nightly, snapshot| { rows, nightly, req, held, now: 1791972000, min_age, exclude: [], snapshot }

d = |held| dom(held, two_days, Err(Unset), Bool.True, None)

compilers_of = |window| ClosureRequest.request({ groups: [], entries: [], window }).map_ok(|r| r.compilers)

win = |from, to| Ok(Ok([{ from: Ok(from), to: Ok(to) }]))

# B10: the window of a free compiler is in the line of H. n4 and 0.1.2 are 1 day old (min-release-age hides them). H a nightly: the nightlies n1 to n3. H a release: 0.1.0 and 0.1.1.
expect {
	rows_of = [
		("H a nightly: the nightlies only", compilers_of(Free(d(n2))), win(n1, n3)),
		("H a nightly, `Report`: the same", compilers_of(Report(d(n2))), win(n1, n3)),
		("H a release: the releases only, by version", compilers_of(Free(d(r010))), win(r010, r011)),
		("H a release, `Report`: the same", compilers_of(Report(d(r010))), win(r010, r011)),
		("H a nightly that is not in the list: its line", compilers_of(Free(d("nightly-2026-10-12-9999999"))), win(n1, n3)),
		("H a release that is not in the list (a release branch): its line", compilers_of(Free(d("0.1.5"))), win(r010, r011)),
		("H a release, min-release-age 0: 0.1.2 is the newest", compilers_of(Free(dom(r010, 0, Err(Unset), Bool.True, None))), win(r010, r012)),
		("H a nightly, min-release-age 0: n4 is the newest", compilers_of(Free(dom(n2, 0, Err(Unset), Bool.True, None))), win(n1, n4)),
		("H a release, `nightly = false`: the releases (the switch limits the nightlies only)", compilers_of(Free(dom(r010, two_days, Err(Unset), Bool.False, None))), win(r010, r011)),
		("H a release, the range `>=0.1.1`: the lower end is 0.1.1", compilers_of(Free(dom(r010, two_days, Ok(">=0.1.1"), Bool.True, None))), win(r011, r011)),
		("H a nightly, the range `>=<n2>`: the lower end is n2, a release bound has no part", compilers_of(Free(dom(n2, two_days, Ok(">=${n2}"), Bool.True, None))), win(n2, n3)),
		("H a nightly, a time snapshot just after n2: the end is n2", compilers_of(Free(dom(n2, two_days, Err(Unset), Bool.True, Time(1791194400 + 3600)))), win(n1, n2)),
		("`Held` is not changed: from and to are H", compilers_of(Held(r010)), win(r010, r010)),
	]
	bad = rows_of.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q269c2-2 (a) (the user): H a release and a list of nightly rows only (the registry before slice 269d1): the window is `{ from: Ok(H), to: Err(None) }`: never below H, and the end of the domain (R-AP60: the Worker cannot place a release that it does not list, so it is a missing end, and
# slice 269d1 makes it exact). No nightly is free: the nightlies have no part. `Report` is the same. The rows are the nightly rows of the list above.
expect {
	nrows = [
		{ id: n3, published_at: 1791540000, log_index: 3 },
		{ id: n1, published_at: 1790848800, log_index: 1 },
		{ id: n4, published_at: 1791885600, log_index: 4 },
		{ id: n2, published_at: 1791194400, log_index: 2 },
	]
	dn : Str -> ClosureRequest.Domain
	dn = |held| { rows: nrows, nightly: Bool.True, req: Err(Unset), held, now: 1791972000, min_age: two_days, exclude: [], snapshot: None }
	open_from = |id| Ok(Ok([{ from: Ok(id), to: Err(None) }]))
	rows_of = [
		("H a release, nightly rows only: from H, no end", compilers_of(Free(dn(r010))), open_from(r010)),
		("H a release, nightly rows only, `Report`: the same", compilers_of(Report(dn(r010))), open_from(r010)),
		("H a release that is not in the list, nightly rows only: from H", compilers_of(Free(dn("0.1.5"))), open_from("0.1.5")),
		("guard: H a nightly, nightly rows only: the nightlies as before", compilers_of(Free(dn(n2))), win(n1, n3)),
	]
	bad = rows_of.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-UP1 Q648 Q269c2-4 (a), gap of mutant M1 (`Pin.same_line`: an id of no line is in a line with itself): an id of no line (`git-`, `link-`, `copy-`, any other text) is in no line, also with itself.
# The 2 rows of "Q269c2-4 (a)" in NightlyplanTest give the same result with or without this rule, because the list has no id that equals H. This row asks the rule itself.
expect Pin.same_line("link-mine", "link-mine") == Bool.False
expect Pin.same_line("git-mine", "git-mine") == Bool.False
expect Pin.same_line("copy-mine", "copy-mine") == Bool.False
expect Pin.same_line("something-else", "something-else") == Bool.False
# Guards: a line with itself, and the 2 tag forms of the nightly line.
expect Pin.same_line("nightly-2026-10-09-258ab27", "nightly-2026-10-14-38a3029") == Bool.True
expect Pin.same_line("0.1.0", "0.2.0") == Bool.True
expect Pin.same_line("0.1.0-rc1", "0.1.0") == Bool.True
expect Pin.same_line("nightly-2026-10-09-258ab27", "0.1.0") == Bool.False
