import lib.ManageUpdate
import lib.Nightlies

SelectionLineTest :: [].{}

# Slice 269c1 (docs/slices/269c-release-selection.md, section "269c1 tests"): selection, moves and evidence under two lines, part 1. Pure decisions.
# Rules: R-RU1 R-RU2 R-SL7 R-NS1 R-NS3 R-RR1 R-CH15 (Q648: the final rule text is not written yet. B1, B3, B4 of 269c).
# `ManageUpdate.line_step` does not exist yet (red on purpose: this module has a driver of its own, tests/unit/l0-13.roc, so no other unit module is red with it).
# The `Nightlies.pick` rows with a mixed `auto` are red on a value (a step counts over the whole `auto` today).
# New signature: docs/slices/269c-release-selection.md, section "269c1 tests".

n1 = "nightly-2026-10-09-258ab27"

n2 = "nightly-2026-10-14-38a3029"

n3 = "nightly-2026-10-18-5349569"

# One release row of `times`: a release has a date, and the date decides nothing.
at = |id, time| { id, published_at: time }

# R-RU2, R-RU1, Q648, Q671, B1, B3 (F4): `ManageUpdate.line_step` decides between the pick of `roc update` (`id`, the newest allowed compiler of the line of the default) and the default.
# `Take`: install `id` when it is missing, and move the default (R-RU2). `Newest(default)`: no install, no move, the text `<default> is the newest`. Only a default that is in a line (a nightly, a release) can be `Newest`.
# `id` that is older than the default, equal to it, or in the other line (no order) is `Newest`: `roc update` never moves back and never crosses a line (Q648).
# A local build (`git-*`, `link-*`, `copy-*`) or no default is `Take` (the rows of `Manage.update_move_to` decide the move). The order of 2 releases is the version, never the date.
expect {
	step = |default, id, times| ManageUpdate.line_step({ default, id, times })
	rows = [
		("B3: no default, a nightly", step(Err(Unset), n3, []), Take),
		("B3: no default, a release", step(Err(Unset), "0.1.0", []), Take),
		("a nightly default, a newer nightly", step(Ok(n1), n3, []), Take),
		("the same nightly: the default is the newest", step(Ok(n3), n3, []), Newest(n3)),
		("a nightly default that is newer than the pick (a stale list): no move back", step(Ok(n3), n1, []), Newest(n3)),
		("a release default, a newer release", step(Ok("0.1.0"), "0.1.1", []), Take),
		("the same release", step(Ok("0.1.0"), "0.1.0", []), Newest("0.1.0")),
		("a release default that is newer than the pick (0.1.5 is not in the list): no move back", step(Ok("0.1.5"), "0.1.1", []), Newest("0.1.5")),
		("a version is not a text: 0.1.10 is newer than 0.1.9", step(Ok("0.1.9"), "0.1.10", []), Take),
		("a version is not a text: 0.1.9 is newer than 0.1.10", step(Ok("0.1.10"), "0.1.9", []), Newest("0.1.10")),
		("a release with a later date is not newer: 0.1.5 is older than 0.2.0", step(Ok("0.2.0"), "0.1.5", [at("0.1.5", 1796000000), at("0.2.0", 1790000000)]), Newest("0.2.0")),
		("a release with a later date is not newer: 0.2.0 is newer than 0.1.5", step(Ok("0.1.5"), "0.2.0", [at("0.1.5", 1796000000), at("0.2.0", 1790000000)]), Take),
		("a release default, a nightly pick: the other line, no move, no text about it", step(Ok("0.1.0"), n3, []), Newest("0.1.0")),
		("a nightly default, a release pick: the other line", step(Ok(n3), "0.1.0", []), Newest(n3)),
		("a git default, a nightly", step(Ok("git-dd03c09e"), n3, []), Take),
		("a link default, a nightly", step(Ok("link-dev"), n3, []), Take),
		("a copy default, a release", step(Ok("copy-fix-1"), "0.1.0", []), Take),
		("Q671 Q269c1-3: a prerelease default moves to the release", step(Ok("0.1.0-RC2"), "0.1.0", []), Take),
		("Q671 Q269c1-3: a prerelease default moves to a newer release", step(Ok("0.1.0-RC2"), "0.1.1", []), Take),
		("Q671 Q269c1-3: a prerelease default, a nightly pick", step(Ok("0.1.0-RC2"), n3, []), Take),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q671 R-RU1, B1 (a proposal of the text, TW24): the text of a release is the text of a nightly. The report of `Newest(default)` is the report of the default with `installed` false and `default: Same`.
# Green today: a guard for the code agent (the project hint of this result is the question Q269c1-1).
expect {
	release = ManageUpdate.update_report({ id: "0.1.0", installed: Bool.False, default: Same, compat: Err(Unknown) })
	nightly = ManageUpdate.update_report({ id: n3, installed: Bool.False, default: Same, compat: Err(Unknown) })
	release == { stdout: ["0.1.0 is the newest\n"], stderr: [] } and nightly == { stdout: ["${n3} is the newest\n"], stderr: [] }
}

# R-SL7, Q648, RQ3 (a), B4: a step `@-N`, `@+N` counts in the line of the base compiler. A step never goes into the other line. `auto` has the 2 lines, each oldest first. The relative order of the lines in `auto`
# is not decided here, so the rows run with 3 orders (the lines apart, the release line last, the lines mixed).
expect {
	r0 = "0.1.0"
	r1 = "0.1.1"
	r2 = "0.1.2"
	named = [n1, n2, n3, r0, r1, r2]
	apart_a = [r0, r1, r2, n1, n2, n3]
	apart_b = [n1, n2, n3, r0, r1, r2]
	mixed = [n1, r0, n2, r1, n3, r2]
	pick = |auto, text, base| Nightlies.pick({ text, named, auto, base })
	one = |auto| [
		("0.1.1 @-1 is 0.1.0", pick(auto, "@-1", Ok(r1)), Ok(r0)),
		("0.1.2 @-2 is 0.1.0", pick(auto, "@-2", Ok(r2)), Ok(r0)),
		("0.1.0 @+1 is 0.1.1", pick(auto, "@+1", Ok(r0)), Ok(r1)),
		("0.1.0 @+2 is 0.1.2", pick(auto, "@+2", Ok(r0)), Ok(r2)),
		("0.1.0 @-1 is an error, not a nightly", pick(auto, "@-1", Ok(r0)), Err(OutOfRange({ base: r0, step: -1 }))),
		("0.1.2 @+1 is an error, not a nightly", pick(auto, "@+1", Ok(r2)), Err(OutOfRange({ base: r2, step: 1 }))),
		("0.1.1 @+2 is an error", pick(auto, "@+2", Ok(r1)), Err(OutOfRange({ base: r1, step: 2 }))),
		("the oldest nightly @-1 is an error, not a release", pick(auto, "@-1", Ok(n1)), Err(OutOfRange({ base: n1, step: -1 }))),
		("the newest nightly @+1 is an error, not a release", pick(auto, "@+1", Ok(n3)), Err(OutOfRange({ base: n3, step: 1 }))),
		("a nightly @-1", pick(auto, "@-1", Ok(n2)), Ok(n1)),
		("a nightly @+1", pick(auto, "@+1", Ok(n2)), Ok(n3)),
		("a nightly @-2", pick(auto, "@-2", Ok(n3)), Ok(n1)),
		("the base is not listed: unchanged", pick(auto, "@-1", Ok("0.1.9")), Err(BaseNotListed("0.1.9"))),
		("no base: unchanged", pick(auto, "@-1", Err(None)), Err(NoBase)),
	]
	rows = one(apart_a).concat(one(apart_b)).concat(one(mixed))
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-RU2, R-CH15 (1), Q648, Q671, Q269c1-2 (B2), TW24 proposal: `roc update nightly` or `roc update stable` names a line. When the default is in the other line, the new compiler `id` is installed and the default stays.
# `ManageUpdate.line_note` gives the note (with its line end). A default and an `id` of the same line, a default with no line (`git-`, `link-`, `copy-`, a user build): `Err(None)` (the rows of `update_move_to` decide).
# The text of a user-channel or local default stays as today (`stay_note`). A prerelease default is in the release line.
expect {
	note = |default, id| ManageUpdate.line_note({ default, id })
	rows = [
		("a release default, a nightly", note("0.1.0", n3), Ok("note: the default compiler 0.1.0 is a release, so it stays. To use ${n3}, run: tln roc default ${n3}\n")),
		("a nightly default, a release", note(n1, "0.1.1"), Ok("note: the default compiler ${n1} is a nightly, so it stays. To use 0.1.1, run: tln roc default 0.1.1\n")),
		("a prerelease default, a nightly", note("0.1.0-RC2", n3), Ok("note: the default compiler 0.1.0-RC2 is a release, so it stays. To use ${n3}, run: tln roc default ${n3}\n")),
		("2 nightlies: no note", note(n1, n3), Err(None)),
		("2 releases: no note", note("0.1.0", "0.1.1"), Err(None)),
		("a link default: no note", note("link-dev", n3), Err(None)),
		("a git default: no note", note("git-dd03c09e", "0.1.0"), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q648, R-RU1, Q671 (known limit of the lead): 2 nightlies of one day. `times` orders them by publish time; the sha text order disagrees. `line_step` must read `times` (as `Pin.order`).
expect {
	d = "nightly-2026-10-18-aaaaaaa"
	f = "nightly-2026-10-18-fffffff"
	d_late = [at(d, 1792335600), at(f, 1792317600)]
	f_late = [at(d, 1792317600), at(f, 1792335600)]
	step = |default, id, times| ManageUpdate.line_step({ default, id, times })
	rows = [
		("the default is later by time, the pick has the later sha text: the default is the newest", step(Ok(d), f, d_late), Newest(d)),
		("the pick is later by time: take it", step(Ok(d), f, f_late), Take),
		("the default has the later sha text, the pick is later by time: take it", step(Ok(f), d, d_late), Take),
		("the default has the later sha text and the later time: the newest", step(Ok(f), d, f_late), Newest(f)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
