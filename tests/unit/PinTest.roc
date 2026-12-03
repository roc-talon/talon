import lib.Clock
import lib.Fail
import lib.Pin

PinTest :: [].{}

n1 = "nightly-2026-10-09-258ab27"

n2 = "nightly-2026-10-13-91fa0c2"

n3 = "nightly-2026-10-14-38a3029"

# R-NS7 R-NS5 R-SC12: the compiler range of `[toolchain] roc`. R-SC12: a bound that is a prefix of a nightly id (`>=nightly-2026-10-09`, no hash part) is `BadReq`: only a full id is allowed. `*` is any compiler. A lower bound `>=<id>` and an exact `=<id>` name a compiler id. A semver range
# (`0.1.*`, `^1`) is for releases only, so it never admits a nightly. The order of two nightlies is the date, then the text of the tag (R-NS1).
# A release has no date in P0, so a lower bound that is a nightly admits no release, and a lower bound that is a release admits no nightly (question Q9).
# Slice 269a2 (B5): the rows of `>=` with an id of the other line stay. Only the rule id changes: Q648 replaces Q9 (`>=` admits its own line only: a release by version, a nightly by date).
# Q9: a pre-release id (`0.1.0-rc1`) is not a release. `>=0.1.0-rc1` is read as a semver range (it admits `0.1.0`). A bound or an id with a pre-release part gives no order in `AtLeast`, so it admits nothing.
expect {
	parsed = [
		("*", Ok(Any)),
		(">=${n1}", Ok(AtLeast(n1))),
		("=${n1}", Ok(Exactly(n1))),
		("0.1.*", Ok(Semver("0.1.*"))),
		("^1", Ok(Semver("^1"))),
		(">=0.1.0", Ok(AtLeast("0.1.0"))),
		(">=0.1.0-rc1", Ok(Semver(">=0.1.0-rc1"))),
		(">=1.2", Ok(Semver(">=1.2"))),
		("", Err(BadReq)),
		("latest", Err(BadReq)),
		(">=nightly-2026-10-09", Err(BadReq)),
		(n1, Err(BadReq)),
	]
	bad_parsed = parsed.keep_if(|(text, want)| Pin.parse_req(text) != want).map(|(text, want)| (text, want, Pin.parse_req(text)))
	dbg bad_parsed

	same_day_low = "nightly-2026-10-09-0000000"
	same_day_high = "nightly-2026-10-09-fffffff"
	admits = [
		(Any, n1, Bool.True),
		(Any, "0.1.0", Bool.True),
		(Exactly(n1), n1, Bool.True),
		(Exactly(n1), n2, Bool.False),
		(AtLeast(n1), n1, Bool.True),
		(AtLeast(n1), n2, Bool.True),
		(AtLeast(n2), n1, Bool.False),
		(AtLeast("nightly-2025-12-31-aaaaaaa"), "nightly-2026-01-01-0000000", Bool.True),
		(AtLeast(n1), same_day_high, Bool.True),
		(AtLeast(n1), same_day_low, Bool.False),
		(AtLeast(n1), "0.1.0", Bool.False),
		(AtLeast("0.1.0"), "0.2.0", Bool.True),
		(AtLeast("0.1.0"), "0.0.9", Bool.False),
		(AtLeast("0.1.0"), n3, Bool.False),
		(AtLeast("0.1.0-rc1"), "0.1.0", Bool.False),
		(AtLeast("0.1.0-rc1"), "0.1.0-rc2", Bool.False),
		(AtLeast("0.1.0"), "0.2.0-rc1", Bool.False),
		(Semver(">=0.1.0-rc1"), "0.1.0", Bool.True),
		(Semver("0.1.*"), "0.1.5", Bool.True),
		(Semver("0.1.*"), "0.2.0", Bool.False),
		(Semver("0.1.*"), n1, Bool.False),
	]
	bad_admits = admits.keep_if(|(req, id, want)| Pin.admits({ req, id, times: [] }) != want).map(|(req, id, want)| (req, id, want))
	dbg bad_admits
	kinds = [(n1, Bool.True), ("0.1.0", Bool.False), ("debug-3f9a1c2", Bool.False), ("nightly-2026-10-09", Bool.False)]
	bad_kinds = kinds.keep_if(|(id, want)| Pin.is_nightly(id) != want)
	dbg bad_kinds
	bad_parsed == [] and bad_admits == [] and bad_kinds == []
}

# R-WS4 R-RP1 R-RP2 R-RP3 R-H6 R-PH8 R-SP1 R-NS5 R-SO11 R-SO3 R-SO4: the `roc:` pin of the members. R-SO3: the header pin (rank 3) is the held value, also when the `roc` on `PATH` is another id.
# R-SO4: `[toolchain] roc` (rank 4) is read as a range, and a pin that it does not admit is `outside` (P0 reports it, R-RP2). P0 holds the nightly: the held value is the pin, or the selected compiler (the `roc`
# on `PATH`) when no member has a pin. A member with no pin gets the held value when its header is written for another change, after the check (R-RP3).
# A pin is never written over a pin (R-RP1). `--no-check` writes none (R-H6). A pin that `[toolchain] roc` does not admit, or a nightly pin with the switch off, is `outside`.
expect {
	member = |file, pin, changes| { file, pin, changes }
	none = Err(NoPin)
	decide = |members, compiler, req, nightly, no_check| Pin.decide({ members, compiler, compiler_from: Path, toolchain: Err(Unset), role: Lock, req, nightly, no_check })
	shown = |r| match r {
		Ok(d) => Ok((d.held, d.writes.map(|w| (w.file, w.id)), d.outside))
		Err(fail) => Err((fail.kind.code(), fail.message))
	}
	a = "/w/a/main.roc"
	b = "/w/b/main.roc"
	rows = [
		("no pin, header changes: write the compiler", decide([member(a, none, Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n1), [(a, n1)], Err(None)))),
		("--no-check: no write (R-H6)", decide([member(a, none, Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.True), Ok((Ok(n1), [], Err(None)))),
		("a missing pin alone is not a change (R-RP3)", decide([member(a, none, Bool.False)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n1), [], Err(None)))),
		("a pin stays, also when it is not the compiler (R-RP1, R-RP2)", decide([member(a, Ok(n2), Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n2), [], Err(None)))),
		("no compiler, or a local build: nothing to write (R-SO11)", decide([member(a, none, Bool.True)], Err(NoCompiler), Err(Unset), Bool.True, Bool.False), Ok((Err(NoCompiler), [], Err(None)))),
		("a member with no pin gets the workspace pin (R-WS4)", decide([member(a, Ok(n2), Bool.True), member(b, none, Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n2), [(b, n2)], Err(None)))),
		("the same pin in 2 members", decide([member(a, Ok(n2), Bool.True), member(b, Ok(n2), Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n2), [], Err(None)))),
		("2 members, no pin, only b changes", decide([member(a, none, Bool.False), member(b, none, Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Ok((Ok(n1), [(b, n1)], Err(None)))),
		("pins that differ: exit 2, the members and the commands (R-WS4)", decide([member(a, Ok(n1), Bool.True), member(b, none, Bool.True), member("/w/c/main.roc", Ok(n2), Bool.True)], Ok(n1), Err(Unset), Bool.True, Bool.False), Err((2, "members have different roc pins: ${a} ${n1}, /w/c/main.roc ${n2}. Run tln roc use <id> or tln upgrade roc."))),
		("a pin below the lower bound (R-RP2, R-NS7)", decide([member(a, Ok(n1), Bool.True)], Ok(n1), Ok(AtLeast(n2)), Bool.True, Bool.False), Ok((Ok(n1), [], Ok(n1)))),
		("a pin inside the range", decide([member(a, Ok(n2), Bool.True)], Ok(n1), Ok(AtLeast(n1)), Bool.True, Bool.False), Ok((Ok(n2), [], Err(None)))),
		("a nightly pin, the switch is off (R-NS5)", decide([member(a, Ok(n1), Bool.True)], Ok(n1), Err(Unset), Bool.False, Bool.False), Ok((Ok(n1), [], Ok(n1)))),
		("a release pin, the switch is off", decide([member(a, Ok("0.1.0"), Bool.True)], Ok(n1), Err(Unset), Bool.False, Bool.False), Ok((Ok("0.1.0"), [], Err(None)))),
		("a nightly pin and a semver range (R-NS7)", decide([member(a, Ok(n1), Bool.True)], Ok(n1), Ok(Semver("0.1.*")), Bool.True, Bool.False), Ok((Ok(n1), [], Ok(n1)))),
	]
	bad = rows.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad

	failure = |pin, req_text, nightly, source| Pin.outside_failure({ pin, req_text, nightly, source })
	range_text = failure(n1, Ok(">=${n2}"), Bool.True, Env)
	switch_text = failure(n1, Err(Unset), Bool.False, Config)
	both = failure(n1, Ok("*"), Bool.False, Toml)
	dbg [range_text.line(), switch_text.line(), both.line()]
	texts_ok = range_text.line() == "tln: error[no_tuple]: the roc pin ${n1} is outside [toolchain] roc (>=${n2}). Run tln upgrade roc or tln roc use <id>." and switch_text.line() == "tln: error[no_tuple]: the roc pin ${n1} is a nightly, and nightly is false (set by nightly in config.toml). Run tln roc use <id>." and both.kind.code() == 10
	bad == [] and texts_ok
}

# R-SO19 R-SO20 R-SO21 R-SO22 R-RP3 R-RP2 R-H6 (slice 013, G-pin-gate section 3): the held nightly and the run compiler. `ROC_TOOLCHAIN` (`toolchain`, rank 2) never moves a header pin: a `Lock` command (install, add, update, remove)
# holds the pin and prints one note. `Verify` writes nothing, so it holds `toolchain` (R-SO21), and still reports a pin that the header does not admit (`outside`, R-RP2). With no pin, rank 2 selects the held nightly, and it
# needs no `roc` on `PATH` (R-SO22). `held_from` is the rank that selected `held`: the `gate` of a no-pin run reads it.
expect {
	member = |file, pin, changes| { file, pin, changes }
	a = "/w/a/main.roc"
	note = |pin, toolchain| "ROC_TOOLCHAIN is ${toolchain}, but the header pin is ${pin}. This command keeps the pin. To change the pin, run tln roc use ${toolchain}."
	hold = |members, compiler, toolchain, role, req, no_check| Pin.decide({ members, compiler, compiler_from: Path, toolchain, role, req, nightly: Bool.True, no_check })
	shown = |r| match r {
		Ok(d) => Ok((d.held, d.held_from, d.note, d.writes.map(|w| (w.file, w.id)), d.outside))
		Err(fail) => Err((fail.kind.code(), fail.message))
	}
	pinned = [member(a, Ok(n3), Bool.True)]
	free = [member(a, Err(NoPin), Bool.True)]
	quiet = [member(a, Err(NoPin), Bool.False)]
	rows = [
		("a pin, ROC_TOOLCHAIN names another id, Lock: the pin stays and one note (R-SO20)", hold(pinned, Ok(n3), Ok(n1), Lock, Err(Unset), Bool.False), Ok((Ok(n3), Pin, Ok(note(n3, n1)), [], Err(None)))),
		("the same, Verify: the probes run on ROC_TOOLCHAIN, no note (R-SO21)", hold(pinned, Ok(n3), Ok(n1), Verify, Err(Unset), Bool.False), Ok((Ok(n1), Env, Err(None), [], Err(None)))),
		("ROC_TOOLCHAIN names the pin, Lock: no note", hold(pinned, Ok(n3), Ok(n3), Lock, Err(Unset), Bool.False), Ok((Ok(n3), Pin, Err(None), [], Err(None)))),
		("a pin, ROC_TOOLCHAIN is not set: the pin, no note (R-SO3)", hold(pinned, Ok(n2), Err(Unset), Lock, Err(Unset), Bool.False), Ok((Ok(n3), Pin, Err(None), [], Err(None)))),
		("a pin outside the range, Verify with ROC_TOOLCHAIN: outside is still the pin (R-SO21, R-RP2)", hold(pinned, Ok(n3), Ok(n1), Verify, Ok(Exactly(n2)), Bool.False), Ok((Ok(n1), Env, Err(None), [], Ok(n3)))),
		("no pin, ROC_TOOLCHAIN, header changes: rank 2 is held and written as the pin (R-SO19, R-RP3)", hold(free, Ok(n3), Ok(n1), Lock, Err(Unset), Bool.False), Ok((Ok(n1), Env, Err(None), [(a, n1)], Err(None)))),
		("the same with --no-check: no write (R-H6)", hold(free, Ok(n3), Ok(n1), Lock, Err(Unset), Bool.True), Ok((Ok(n1), Env, Err(None), [], Err(None)))),
		("no pin, ROC_TOOLCHAIN, Verify: rank 2 is held", hold(quiet, Ok(n3), Ok(n1), Verify, Err(Unset), Bool.False), Ok((Ok(n1), Env, Err(None), [], Err(None)))),
		("no pin, no roc on PATH, ROC_TOOLCHAIN: it is held, no compiler on PATH is needed (R-SO22)", hold(quiet, Err(NoCompiler), Ok(n1), Lock, Err(Unset), Bool.False), Ok((Ok(n1), Env, Err(None), [], Err(None)))),
		("no pin, ROC_TOOLCHAIN is not set: the roc on PATH, rank 7 (R-SO19)", hold(free, Ok(n3), Err(Unset), Lock, Err(Unset), Bool.False), Ok((Ok(n3), Path, Err(None), [(a, n3)], Err(None)))),
		# R-R4 R-LK3 R-SO11 R-H6 (slice 024b): a local build is held and probed, and never written as the pin. The header stays as it was.
		("R-R4: no pin, ROC_TOOLCHAIN is a link build: held, no write", hold(free, Ok(n3), Ok("link-dev"), Lock, Err(Unset), Bool.False), Ok((Ok("link-dev"), Env, Err(None), [], Err(None)))),
		("R-LK3: the same for a copy build", hold(free, Ok(n3), Ok("copy-fix-1"), Lock, Err(Unset), Bool.False), Ok((Ok("copy-fix-1"), Env, Err(None), [], Err(None)))),
		("R-R4: the same for a git build", hold(free, Ok(n3), Ok("git-dd03c09e"), Lock, Err(Unset), Bool.False), Ok((Ok("git-dd03c09e"), Env, Err(None), [], Err(None)))),
		("R-R4: rank 6 gives a link build (the default): held, no write", Pin.decide({ members: free, compiler: Ok("link-dev"), compiler_from: Default, toolchain: Err(Unset), role: Lock, req: Err(Unset), nightly: Bool.True, no_check: Bool.False }), Ok((Ok("link-dev"), Default, Err(None), [], Err(None)))),
		("R-R4: 2 members, one changes, a link build is held: no write", Pin.decide({ members: [member(a, Err(NoPin), Bool.True), member("/w/b/main.roc", Err(NoPin), Bool.True)], compiler: Ok(n3), compiler_from: Path, toolchain: Ok("link-dev"), role: Lock, req: Err(Unset), nightly: Bool.True, no_check: Bool.False }), Ok((Ok("link-dev"), Env, Err(None), [], Err(None)))),
		("a nightly is still written after a link build was held in another row (R-RP3)", hold(free, Ok(n3), Ok(n1), Lock, Err(Unset), Bool.False), Ok((Ok(n1), Env, Err(None), [(a, n1)], Err(None)))),
	]
	bad = rows.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad
	text = Pin.toolchain_note({ pin: n3, toolchain: n1 })
	bad == [] and text == note(n3, n1)
}

# R-SO19 R-SO13 R-NS2 R-NS3 R-PH7 R-EC13 (slice 013): `gate` checks the compiler that a rank selected when the header has no pin. `Path` (rank 7) is as in slice 012: a nightly with the switch off is exit 10,
# a range that does not admit it is exit 13 (a required download that P0 refuses). `Env` (`ROC_TOOLCHAIN`, rank 2) is exit 10 in both cases (R-SO19), and the text names the variable. The switch is checked first.
# The call is not made when the header has a pin (G5): that is an L2 run (`ladder/ld-no-check-refuse`).
expect {
	gate = |compiler, held_from, req, req_text, nightly, source| Pin.gate({ compiler, held_from, req, req_text, nightly, source })
	shown = |r| match r {
		Ok(_) => Ok({})
		Err(fail) => Err((fail.kind.code(), fail.message))
	}
	late = Ok(AtLeast(n3))
	late_text = Ok(">=${n3}")
	all_ok = |results| results.keep_if(|r| shown(r) != Ok({})).is_empty()
	rows = [
		("Env, a nightly, the switch is off: exit 10, names the variable and the switch", gate(n1, Env, Err(Unset), Err(Unset), Bool.False, Config), Err((10, "the compiler ${n1} from ROC_TOOLCHAIN is a nightly, and nightly is false (set by nightly in config.toml). Change ROC_TOOLCHAIN or the nightly switch."))),
		("Env, outside the range: exit 10, names the variable and the range", gate(n1, Env, late, late_text, Bool.True, Default), Err((10, "the compiler ${n1} from ROC_TOOLCHAIN is outside [toolchain] roc (>=${n3}). Change ROC_TOOLCHAIN or [toolchain] roc."))),
		("Env, the switch is off and the range does not admit it: the switch first", gate(n1, Env, late, late_text, Bool.False, Env), Err((10, "the compiler ${n1} from ROC_TOOLCHAIN is a nightly, and nightly is false (set by TALON_NIGHTLY). Change ROC_TOOLCHAIN or the nightly switch."))),
		("Env, inside the range", gate(n3, Env, late, late_text, Bool.True, Default), Ok({})),
		("Env, a release with the switch off: no nightly, no stop", gate("0.1.0", Env, Err(Unset), Err(Unset), Bool.False, Toml), Ok({})),
		("Path, outside the range: exit 13 as in slice 012 (R-SO13, R-PH7)", gate(n1, Path, late, late_text, Bool.True, Default), Err((13, "the roc on PATH, ${n1}, is outside [toolchain] roc (>=${n3}). This version of tln runs only the roc on PATH, so it cannot select another compiler."))),
		# Slice 022 (R-SO19, R-NS2, R-NS6): the ranks 4, 5 and 6. Exit 10 for the switch and for the range, the text names the rank and the fix. The switch is first. A local build is never checked.
		("VersionFile, a nightly, the switch is off: exit 10, names .roc-version", gate(n1, VersionFile, Err(Unset), Err(Unset), Bool.False, Env), Err((10, "the compiler ${n1} from .roc-version is a nightly, and nightly is false (set by TALON_NIGHTLY). Change .roc-version or the nightly switch."))),
		("VersionFile, outside the range", gate(n1, VersionFile, late, late_text, Bool.True, Default), Err((10, "the compiler ${n1} from .roc-version is outside [toolchain] roc (>=${n3}). Change .roc-version or [toolchain] roc."))),
		("Default, a nightly, the switch is off: exit 10, names the global default", gate(n1, Default, Err(Unset), Err(Unset), Bool.False, Toml), Err((10, "the compiler ${n1} from the global default is a nightly, and nightly is false (set by [toolchain] nightly in talon.toml). Change the default (tln roc default) or the nightly switch."))),
		("Default, outside the range", gate(n1, Default, late, late_text, Bool.True, Default), Err((10, "the compiler ${n1} from the global default is outside [toolchain] roc (>=${n3}). Change the default (tln roc default) or [toolchain] roc."))),
		("Range is never checked: rank 4 chose inside the range and the switch", gate(n1, Range, late, late_text, Bool.False, Config), Ok({})),
		("Default, inside the range, a release with the switch off", gate("0.1.0", Default, Ok(Semver("0.1.*")), Ok("0.1.*"), Bool.False, Env), Ok({})),
		("a git build is never checked, for each rank (R-NS6)", if (all_ok([Env, Range, VersionFile, Default, Path].map(|from| gate("git-0123abcd", from, Ok(Exactly(n3)), Ok("=${n3}"), Bool.False, Env)))) Ok({}) else Err(Fail.new(Internal, "a git build was checked")), Ok({})),
		("a link build and a copy build are never checked", if (all_ok([gate("link-dev", Default, late, late_text, Bool.False, Env), gate("copy-dev", VersionFile, late, late_text, Bool.False, Env)])) Ok({}) else Err(Fail.new(Internal, "a local build was checked")), Ok({})),
		# R-NS2 R-OUT2 (slice 269d3, B12, F21, TW24 proposal): a release exists (0.1.0), so the text `No roc release is known, so no compiler can be selected.` is false. The new end names the way out, as `tln roc use` does (`Use a release, or change the nightly switch.`).
		("Path, a nightly, the switch is off: exit 10 as in slice 012 (R-NS2)", gate(n1, Path, Err(Unset), Err(Unset), Bool.False, Env), Err((10, "the roc on PATH, ${n1}, is a nightly, and nightly is false (set by TALON_NIGHTLY). Use a compiler release (tln roc list), or change the nightly switch."))),
	]
	bad = rows.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad
	bad == []
}

# Slice 269a2 (Q648, B3, B4): CHANGED. The rows that ordered a release against a nightly (a release newer than a nightly of its day, older on an earlier day, older with no time) are gone: the 2 lines have no order
# (the rows of `research/slice-269a/PinApart.roc.txt` give them the result `Apart`). The rows of 2 releases stay: 2 releases are in version order (the new expects at the end of this file).
# R-NS1 R-NS7 R-CV1 (slice 022, G1 of slice 020): the order of 2 compiler ids, and `admits` and `same_id` that use it. The day comes first (a nightly: the date of its tag in both tag forms; a release: the UTC day of its
# `published_at`). A release is newer than a nightly of the same day, and 2 releases of one day are in the order of the versions. Two nightlies of one day are in the order of `published_at` when `times` has both (a row of `times` is found with `same_id`, so the other tag form finds it),
# else of the tag text. A release with no time has no day: it is older than each id that has a day. The real pair of 2026-07-23 (`fdd77c3` at 06:04, `306abd6` at 11:30) has the order of the times, which is the reverse of the tag text.
expect {
	t = |text| Clock.parse_utc(text) ?? 0
	f = "nightly-2026-July-23-fdd77c3"
	e = "nightly-2026-July-23-306abd6"
	f7 = "nightly-2026-07-23-fdd77c3"
	e7 = "nightly-2026-07-23-306abd6"
	times = [{ id: f, published_at: t("2026-07-23T06:04:47Z") }, { id: e, published_at: t("2026-07-23T11:30:53Z") }]
	one_day = [{ id: "0.1.0", published_at: t("2026-07-23T08:00:00Z") }, { id: "0.2.0", published_at: t("2026-07-23T09:00:00Z") }, { id: "0.10.0", published_at: t("2026-07-23T10:00:00Z") }]
	order_rows = [
		("the date first, no times", Pin.order({ a: n1, b: n2, times: [] }), Before),
		("the reverse", Pin.order({ a: n2, b: n1, times: [] }), After),
		("the same id", Pin.order({ a: n1, b: n1, times: [] }), Same),
		("one day, no times: the tag text (fdd77c3 is after 306abd6)", Pin.order({ a: f7, b: e7, times: [] }), After),
		("one day, both times: the times (the reverse of the tag text)", Pin.order({ a: f7, b: e7, times }), Before),
		("the other tag form of a row of times finds it", Pin.order({ a: e, b: f7, times }), After),
		("one day, a time for one id only: the tag text", Pin.order({ a: f7, b: e7, times: [{ id: f, published_at: 1 }] }), After),
		("2 releases of one day with times: by version (0.1.0 before 0.2.0)", Pin.order({ a: "0.1.0", b: "0.2.0", times: one_day }), Before),
		("2 releases of one day with times, the reverse", Pin.order({ a: "0.2.0", b: "0.1.0", times: one_day }), After),
		("2 releases of one day with times: by version, not by text (0.10.0 after 0.2.0)", Pin.order({ a: "0.10.0", b: "0.2.0", times: one_day }), After),
		("2 releases with no day: by version, not by text (0.10.0 is after 0.2.0)", Pin.order({ a: "0.2.0", b: "0.10.0", times: [] }), Before),
	]
	bad_order = order_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad_order

	admits_rows = [
		("AtLeast e: f is before it by the times", Pin.admits({ req: AtLeast(e7), id: f7, times }), Bool.False),
		("AtLeast e: f is after it by the tag text, with no times", Pin.admits({ req: AtLeast(e7), id: f7, times: [] }), Bool.True),
		("AtLeast f: e is after it by the times", Pin.admits({ req: AtLeast(f7), id: e7, times }), Bool.True),
		("AtLeast f: e is before it by the tag text, with no times", Pin.admits({ req: AtLeast(f7), id: e7, times: [] }), Bool.False),
		("AtLeast: the bound itself", Pin.admits({ req: AtLeast(f7), id: f, times }), Bool.True),
		("Exactly in the other tag form (R-CV1)", Pin.admits({ req: Exactly(f), id: f7, times: [] }), Bool.True),
		("Exactly the other nightly of the day", Pin.admits({ req: Exactly(f), id: e7, times: [] }), Bool.False),
		("Exactly a release", Pin.admits({ req: Exactly("0.1.0"), id: "0.1.0", times: [] }), Bool.True),
		("Exactly another sha of the date", Pin.admits({ req: Exactly(f), id: "nightly-2026-07-23-fdd77c4", times: [] }), Bool.False),
	]
	bad_admits = admits_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad_admits

	same_rows = [
		(f, f7, Bool.True),
		(f7, f, Bool.True),
		(f, f, Bool.True),
		(f, e, Bool.False),
		("0.1.0", "0.1.0", Bool.True),
		("0.1.0", "0.1.1", Bool.False),
		("git-0123abcd", "git-0123abcd", Bool.True),
		("git-0123abcd", n1, Bool.False),
	]
	bad_same = same_rows.keep_if(|(a, b, want)| Pin.same_id(a, b) != want).map(|(a, b, want)| (a, b, want))
	dbg bad_same
	bad_order == [] and bad_admits == [] and bad_same == []
}

# R-NS8 R-NS9 R-NS10 R-NS11 (slice 022): the value of the `nightly` switch and its source. The environment wins over `talon.toml`, which wins over `config.toml`, which wins over the default (on). `tln roc install`
# has no project (R-PD16), so it passes `toml: Err(Unset)`.
expect {
	sw = |env, toml, config| Pin.switch({ env, toml, config })
	un = Err(Unset)
	rows = [
		(sw(Ok(Bool.False), Ok(Bool.True), Ok(Bool.True)), { nightly: Bool.False, source: Env }),
		(sw(Ok(Bool.True), Ok(Bool.False), Ok(Bool.False)), { nightly: Bool.True, source: Env }),
		(sw(un, Ok(Bool.False), Ok(Bool.True)), { nightly: Bool.False, source: Toml }),
		(sw(un, un, Ok(Bool.False)), { nightly: Bool.False, source: Config }),
		(sw(un, un, Ok(Bool.True)), { nightly: Bool.True, source: Config }),
		(sw(un, un, un), { nightly: Bool.True, source: Default }),
	]
	bad = rows.keep_if(|(got, want)| got != want).map(|(got, want)| (want, got))
	dbg bad
	bad == []
}

# R-SO4 R-SO5 R-SO6 R-SO7 R-SO19 (slice 022): `held_from` of a run with no pin and no `ROC_TOOLCHAIN` is the rank that `Compiler.select` gave (`compiler_from`). A header pin, or `ROC_TOOLCHAIN`, still wins over it.
expect {
	member = |pin| { file: "/w/a/main.roc", pin, changes: Bool.True }
	decide = |pin, toolchain, from| Pin.decide({ members: [member(pin)], compiler: Ok(n2), compiler_from: from, toolchain, role: Lock, req: Err(Unset), nightly: Bool.True, no_check: Bool.False })
	shown = |r| match r {
		Ok(d) => Ok((d.held, d.held_from, d.writes.map(|w| w.id)))
		Err(fail) => Err(fail.kind.code())
	}
	none = Err(NoPin)
	rows = [
		("rank 4", decide(none, Err(Unset), Range), Ok((Ok(n2), Range, [n2]))),
		("rank 5", decide(none, Err(Unset), VersionFile), Ok((Ok(n2), VersionFile, [n2]))),
		("rank 6", decide(none, Err(Unset), Default), Ok((Ok(n2), Default, [n2]))),
		("rank 7", decide(none, Err(Unset), Path), Ok((Ok(n2), Path, [n2]))),
		("a pin wins over rank 6", decide(Ok(n3), Err(Unset), Default), Ok((Ok(n3), Pin, []))),
		("ROC_TOOLCHAIN wins over rank 6", decide(none, Ok(n1), Default), Ok((Ok(n1), Env, [n1]))),
	]
	bad = rows.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad
	bad == []
}

# R-SO20 R-R4 R-LK3 (slice 026, gap G2 of slice 024b): `tln roc use` refuses a `git-`, `link-` or `copy-` id (R-U1), so the note of R-SO20 must not tell the user to run it for such an id.
# The note has 2 forms. A nightly or a release: `... To change the pin, run tln roc use <id>.` A local build: it says that a build is never a pin, and names `ROC_TOOLCHAIN` and `tln roc default` (the two ways of R-U1).
expect {
	n3_pin = n3
	first = |toolchain| "ROC_TOOLCHAIN is ${toolchain}, but the header pin is ${n3_pin}. This command keeps the pin. To change the pin, run tln roc use ${toolchain}."
	second = |toolchain| "ROC_TOOLCHAIN is ${toolchain}, but the header pin is ${n3_pin}. This command keeps the pin. A git, link or copy build cannot be a pin, so tln roc use does not take it. Use ROC_TOOLCHAIN or tln roc default for it."
	note = |toolchain| Pin.toolchain_note({ pin: n3_pin, toolchain })
	# The same through `decide`: a Lock command with a pin and `ROC_TOOLCHAIN` set to a local build.
	decided = |toolchain| match Pin.decide({ members: [{ file: "/w/a/main.roc", pin: Ok(n3_pin), changes: Bool.True }], compiler: Ok(n3_pin), compiler_from: Path, toolchain: Ok(toolchain), role: Lock, req: Err(Unset), nightly: Bool.True, no_check: Bool.False }) {
		Ok(d) => d.note
		Err(_) => Err(None)
	}
	notes = [
		(n1, first(n1)),
		("0.1.0", first("0.1.0")),
		("link-dev", second("link-dev")),
		("copy-fix-1", second("copy-fix-1")),
		("git-dd03c09e", second("git-dd03c09e")),
	]
	bad = notes.keep_if(|(toolchain, want)| note(toolchain) != want).map(|(toolchain, want)| (toolchain, want, note(toolchain)))
	dbg bad
	bad == [] and decided("link-dev") == Ok(second("link-dev")) and decided(n1) == Ok(first(n1))
}

# R-U5, R-NS5, R-NS7, R-NS2 (slice 026b, proposal): the stop of `tln roc use` for a compiler that `[toolchain] roc` or the `nightly` switch does not admit. The switch is checked first (as R-NS2 and `Pin.gate`): a nightly with the switch off names the switch and its source. A range that does not admit the
# id names the range. A release is not a nightly, so the switch does not stop it. No range, or a range that admits it, is `Ok`. Kind `NoTuple` (exit 10, as R-NS2, review of slice 026b). The command never edits `talon.toml`, and the text says so.
expect {
	req_text_of = |req| match req {
		Ok(AtLeast(id)) => Ok(">=${id}")
		Ok(Semver(text)) => Ok(text)
		Ok(Exactly(id)) => Ok("=${id}")
		Ok(Any) => Ok("*")
		Err(Unset) => Err(Unset)
	}
	gate = |id, req, nightly, source| Pin.use_gate({ id, req, req_text: req_text_of(req), nightly, source, times: [] })
	bound = "nightly-2026-10-14-ffffff0"
	gate_t = |id, req, times| Pin.use_gate({ id, req, req_text: req_text_of(req), nightly: Bool.True, source: Default, times })
	keep = "tln roc use does not change talon.toml."
	switch_text = |id, source| Err(Fail.new(NoTuple, "tln roc use ${id}: it is a nightly, and nightly is false (set by ${source}). Use a release, or change the nightly switch. ${keep}"))
	range_text = |id, range| Err(Fail.new(NoTuple, "tln roc use ${id}: it is outside [toolchain] roc (${range}). Use a compiler in the range, or change [toolchain] roc. ${keep}"))
	at_least = Ok(AtLeast("nightly-2026-10-12-2664a27"))
	rows = [
		("no range, the switch on", gate(n1, Err(Unset), Bool.True, Default), Ok({})),
		("a nightly in the range", gate(n3, at_least, Bool.True, Toml), Ok({})),
		("the nightly at the bound", gate("nightly-2026-10-12-2664a27", at_least, Bool.True, Toml), Ok({})),
		("a nightly below the range", gate(n1, at_least, Bool.True, Toml), range_text(n1, ">=nightly-2026-10-12-2664a27")),
		("a nightly with the switch off, from the environment", gate(n3, Err(Unset), Bool.False, Env), switch_text(n3, "TALON_NIGHTLY")),
		("the switch off, from talon.toml", gate(n3, Err(Unset), Bool.False, Toml), switch_text(n3, "[toolchain] nightly in talon.toml")),
		("the switch off, from config.toml", gate(n3, Err(Unset), Bool.False, Config), switch_text(n3, "nightly in config.toml")),
		("the switch is checked before the range", gate(n1, at_least, Bool.False, Env), switch_text(n1, "TALON_NIGHTLY")),
		("a release with the switch off, no range", gate("0.1.0", Err(Unset), Bool.False, Env), Ok({})),
		("a release in a semver range", gate("0.1.3", Ok(Semver("0.1.*")), Bool.True, Default), Ok({})),
		("a release outside a semver range", gate("0.2.0", Ok(Semver("0.1.*")), Bool.True, Default), range_text("0.2.0", "0.1.*")),
		("a nightly under a semver range (releases only)", gate(n3, Ok(Semver("0.1.*")), Bool.True, Default), range_text(n3, "0.1.*")),
		("the other tag form of the exact nightly", gate("nightly-2026-October-14-38a3029", Ok(Exactly(n3)), Bool.True, Toml), Ok({})),
		("two nightlies of one day: the later time is in the range", gate_t(n3, Ok(AtLeast(bound)), [{ id: n3, published_at: 200 }, { id: bound, published_at: 100 }]), Ok({})),
		("two nightlies of one day: the earlier time is below the range", gate_t(bound, Ok(AtLeast(n3)), [{ id: n3, published_at: 200 }, { id: bound, published_at: 100 }]), range_text(bound, ">=${n3}")),
		("two nightlies of one day, no times: the tag text orders them", gate_t(n3, Ok(AtLeast(bound)), []), range_text(n3, ">=${bound}")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269a2 (B3, B5, F3): two releases are compared by version, never by date. The date of a release changes nothing, and a release with no date has its place by version. 0.1.10 is after 0.1.9. 0.1.5 with a later date than 0.2.0 is older.
# Rules: Q648 (rule text of Q648 is not written yet: mark the final id), R-NS1 (replaced by Q648).
expect {
	t = |text| Clock.parse_utc(text) ?? 0
	dated = [{ id: "0.1.5", published_at: t("2026-12-01T08:00:00Z") }, { id: "0.2.0", published_at: t("2026-11-01T08:00:00Z") }, { id: "0.10.0", published_at: t("2026-07-01T08:00:00Z") }]
	only_old = [{ id: "0.1.5", published_at: t("2026-12-01T08:00:00Z") }]
	rows = [
		("0.1.10 is after 0.1.9", Pin.order({ a: "0.1.10", b: "0.1.9", times: [] }), After),
		("0.1.9 is before 0.1.10", Pin.order({ a: "0.1.9", b: "0.1.10", times: [] }), Before),
		("0.1.5 with a later date than 0.2.0 is older", Pin.order({ a: "0.1.5", b: "0.2.0", times: dated }), Before),
		("0.2.0 is newer than 0.1.5, the reverse", Pin.order({ a: "0.2.0", b: "0.1.5", times: dated }), After),
		("0.10.0 with an earlier date than 0.2.0 is newer", Pin.order({ a: "0.10.0", b: "0.2.0", times: dated }), After),
		("a missing date changes nothing: 0.2.0 has no date, 0.1.5 has one", Pin.order({ a: "0.1.5", b: "0.2.0", times: only_old }), Before),
		("a missing date changes nothing: the reverse", Pin.order({ a: "0.2.0", b: "0.1.5", times: only_old }), After),
		("the same release", Pin.order({ a: "0.1.0", b: "0.1.0", times: dated }), Same),
		("2 nightlies as today: the date first", Pin.order({ a: n1, b: n2, times: [] }), Before),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269a2 (B5, F3, F9): `>=<release>` admits only releases at or after it, by version, with or without dates. `>=<nightly>` admits only nightlies. `=`, a semver range and `*` as before: `*` admits both lines.
# The cross pairs are the other line: refused. Rules: Q648 (replaces R-NS7 and Q9), R-NS7 (the old text), R-RP2.
expect {
	t = |text| Clock.parse_utc(text) ?? 0
	old_dated = [{ id: "0.1.0", published_at: t("2026-11-30T02:25:48Z") }]
	both_dated = [{ id: "0.1.0", published_at: t("2026-11-30T02:25:48Z") }, { id: "0.2.0", published_at: t("2026-10-01T00:00:00Z") }]
	rows = [
		(">=0.2.0 refuses 0.1.0 that has a date (today it runs: F3)", Pin.admits({ req: AtLeast("0.2.0"), id: "0.1.0", times: old_dated }), Bool.False),
		(">=0.2.0 refuses 0.1.0 with no date", Pin.admits({ req: AtLeast("0.2.0"), id: "0.1.0", times: [] }), Bool.False),
		(">=0.1.0 admits 0.2.0 that has no date, 0.1.0 has one", Pin.admits({ req: AtLeast("0.1.0"), id: "0.2.0", times: old_dated }), Bool.True),
		(">=0.1.0 admits 0.1.0 itself", Pin.admits({ req: AtLeast("0.1.0"), id: "0.1.0", times: old_dated }), Bool.True),
		(">=0.1.9 admits 0.1.10", Pin.admits({ req: AtLeast("0.1.9"), id: "0.1.10", times: [] }), Bool.True),
		(">=0.2.0 refuses 0.1.0 when 0.2.0 is dated before it", Pin.admits({ req: AtLeast("0.2.0"), id: "0.1.0", times: both_dated }), Bool.False),
		(">=nightly never admits a release", Pin.admits({ req: AtLeast(n1), id: "0.2.0", times: old_dated }), Bool.False),
		(">=release never admits a nightly, also a newer one", Pin.admits({ req: AtLeast("0.1.0"), id: n3, times: old_dated }), Bool.False),
		("* admits a nightly", Pin.admits({ req: Any, id: n1, times: [] }), Bool.True),
		("* admits a release", Pin.admits({ req: Any, id: "0.1.0", times: [] }), Bool.True),
		("= a release", Pin.admits({ req: Exactly("0.1.0"), id: "0.1.0", times: [] }), Bool.True),
		("= a release does not admit another", Pin.admits({ req: Exactly("0.1.0"), id: "0.1.1", times: [] }), Bool.False),
		("0.1.* admits 0.1.5 and not a nightly", Pin.admits({ req: Semver("0.1.*"), id: "0.1.5", times: [] }), Bool.True),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269a4 (B9, B2b, F14, F33): `X.Y.Z-<pre>` (the semver grammar that roc reads) is an id that can be named: `Pin.is_id` is true, so a pin, `.roc-version`, `ROC_TOOLCHAIN` and `roc +` take it. It is never selected
# (`admits` with `*`, a range, or `>=`). `0.1.0+x` (build metadata), `0.1.0_RC1`, `v0.1.0`, `0.1` and 4 parts are not ids. Rules: Q650 D3, R-DI3, R-SC12, Q648 (B2b: the release line is the grammar of D-ID).
expect {
	ids = [
		("a release", "0.1.0", Bool.True),
		("a prerelease with a hyphen and capitals (the real tag of RC2)", "0.1.0-RC2", Bool.True),
		("a prerelease, lower case", "0.1.0-rc1", Bool.True),
		("a prerelease with a dot", "1.0.0-rc.1", Bool.True),
		("a nightly", n1, Bool.True),
		("build metadata is not an id (F33, B3)", "0.1.0+x", Bool.False),
		("build metadata of a prerelease", "0.1.0-rc1+x", Bool.False),
		("the underscore of RC1 is not semver", "0.1.0_RC1", Bool.False),
		("a v prefix", "v0.1.0", Bool.False),
		("a prefix of a version", "0.1", Bool.False),
		("4 parts", "0.1.0.1", Bool.False),
		("alpha4-rolling", "alpha4-rolling", Bool.False),
		("a nightly prefix", "nightly-2026-10", Bool.False),
	]
	bad = ids.keep_if(|(_, id, want)| Pin.is_id(id) != want).map(|(label, id, want)| (label, id, want))
	dbg bad
	never_selected = [
		("* does not admit a prerelease", Pin.admits({ req: Any, id: "0.1.0-RC2", times: [] }), Bool.False),
		("^0.1 does not admit it", Pin.admits({ req: Semver("^0.1"), id: "0.1.0-RC2", times: [] }), Bool.False),
		(">=0.1.0 does not admit it", Pin.admits({ req: AtLeast("0.1.0"), id: "0.1.0-RC2", times: [] }), Bool.False),
		(">=0.0.1 does not admit 0.1.0-RC2", Pin.admits({ req: AtLeast("0.0.1"), id: "0.1.0-RC2", times: [] }), Bool.False),
		("= names it, so it is admitted", Pin.admits({ req: Exactly("0.1.0-RC2"), id: "0.1.0-RC2", times: [] }), Bool.True),
	]
	bad_never = never_selected.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad_never
	bad == [] and bad_never == []
}

# Slice 269a2 (RQ22, decided by the user 2026-12-02; the rule text is not written yet: mark the final id): the registry id takes major <= 4095, minor <= 8191, patch < 2^25 (33,554,432). A larger X.Y.Z can be named (it is an id: pin, `.roc-version`, `ROC_TOOLCHAIN`, `roc +`)
# and is never chosen: no range, `*`, `>=` and no step takes it. The tests use `Pin` only (no `records` function).
expect {
	over = ["4096.0.0", "0.8192.0", "0.0.33554432", "4097.1.0"]
	inside = ["4095.0.0", "0.8191.0", "0.0.33554431", "0.1.1023", "15.0.0", "16.0.0", "2026.12.0"]
	named = over.map(|id| ("is_id ${id}", Pin.is_id(id), Bool.True))
	exact = over.map(|id| ("= ${id} admits it (it is named)", Pin.admits({ req: Exactly(id), id, times: [] }), Bool.True))
	star_over = over.map(|id| ("* does not admit ${id}", Pin.admits({ req: Any, id, times: [] }), Bool.False))
	star_in = inside.map(|id| ("* admits ${id}", Pin.admits({ req: Any, id, times: [] }), Bool.True))
	at_least = over.map(|id| (">=0.0.1 does not admit ${id}", Pin.admits({ req: AtLeast("0.0.1"), id, times: [] }), Bool.False))
	at_least_in = inside.map(|id| (">=0.0.1 admits ${id}", Pin.admits({ req: AtLeast("0.0.1"), id, times: [] }), Bool.True))
	semver = [("0.1.* does not admit 0.1.33554432", Pin.admits({ req: Semver("0.1.*"), id: "0.1.33554432", times: [] }), Bool.False), ("0.1.* admits 0.1.1023", Pin.admits({ req: Semver("0.1.*"), id: "0.1.1023", times: [] }), Bool.True)]
	rows = named.concat(exact).concat(star_over).concat(star_in).concat(at_least).concat(at_least_in).concat(semver)
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269a2 (R-CH7, R-CH9, guard; no new behaviour): 2 builds of ONE user channel are ordered by the day, then `published_at`, then the sha (`Channel.user_order`). The rows of 2 DIFFERENT channels (no order: the result `Apart`) are in `research/slice-269a/PinApart.roc.txt`.
expect {
	acme = "acme-2026-10-09-abc1234"
	acme2 = "acme-2026-10-10-abc1235"
	same_day_low = "acme-2026-10-09-0000000"
	rows = [
		("an earlier day", Pin.order({ a: acme, b: acme2, times: [] }), Before),
		("a later day", Pin.order({ a: acme2, b: acme, times: [] }), After),
		("the same build", Pin.order({ a: acme, b: acme, times: [] }), Same),
		("one day, the sha text", Pin.order({ a: same_day_low, b: acme, times: [] }), Before),
		("one day, both times: the times", Pin.order({ a: acme, b: same_day_low, times: [{ id: acme, published_at: 1 }, { id: same_day_low, published_at: 2 }] }), Before),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269a (gap of mutant M4, Q648 B2b, Q650 D3): `Pin.selectable` never takes a build part. `0.1.0+x` is no release, so it is not selectable; `0.1.0` is.
# `sort_order` of a nightly and `0.1.0+x` is `Same` (no line: no date order), as for any id of no line.
expect {
	rows = [
		("0.1.0", Bool.True),
		("0.1.0+x", Bool.False),
		("0.1.0-rc1+x", Bool.False),
		("0.1.0-rc1", Bool.False),
		(n1, Bool.True),
	]
	rows.all(|(id, want)| Pin.selectable(id) == want)
}

expect {
	dated = [{ id: "0.1.0+x", published_at: 1_760_000_000 }, { id: n1, published_at: 1_760_000_000 }]
	Pin.sort_order({ a: n1, b: "0.1.0+x", times: dated }) == Same and Pin.sort_order({ a: "0.1.0+x", b: n1, times: dated }) == Same
}

# Slice 269c2 (docs/slices/269c-release-selection.md, "269c2 tests"), B7, B8, RQ7 (a), RQ2 (c), Q648. Rules: R-WS4 R-RP1 R-RP2 R-NS5 R-NS7.
# RQ7 (a): members (the workspace, or a header and `talon.toml`) with `roc:` pins of 2 lines (a release and a nightly) are a conflict: kind `NoTuple` (exit 10, as R-RP2), not `Usage`. Nothing crosses a line with no name, so the text names the members and the pins, and has ONE fix: `tln roc use <id>`
# (`tln upgrade roc` stays in a line, so it does not settle it). The text is a proposal (TW24): `members have roc pins of 2 lines: <file> <pin>, <file> <pin>. Run tln roc use <id>.` Pins of one line that differ keep the text and the exit 2 of today (the first rows).
# B8: a pin of the other line than a `>=` bound is outside (R-RP2: exit 10; `--frozen`: exit 14), as for a semver range. These rows are guards: `Pin.admits` has this since slice 269a2.
expect {
	member = |file, pin, changes| { file, pin, changes }
	none = Err(NoPin)
	decide = |members, compiler, req, nightly| Pin.decide({ members, compiler, compiler_from: Path, toolchain: Err(Unset), role: Lock, req, nightly, no_check: Bool.False })
	shown = |r| match r {
		Ok(d) => Ok((d.held, d.outside))
		Err(fail) => Err((fail.kind.code(), fail.message))
	}
	a = "/w/a/main.roc"
	b = "/w/b/main.roc"
	c = "/w/c/main.roc"
	rows = [
		("2 nightlies that differ: exit 2 as before (guard)", decide([member(a, Ok(n1), Bool.True), member(b, Ok(n2), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((2, "members have different roc pins: ${a} ${n1}, ${b} ${n2}. Run tln roc use <id> or tln upgrade roc."))),
		("2 releases that differ: exit 2 as before (guard)", decide([member(a, Ok("0.1.0"), Bool.True), member(b, Ok("0.1.1"), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((2, "members have different roc pins: ${a} 0.1.0, ${b} 0.1.1. Run tln roc use <id> or tln upgrade roc."))),
		("RQ7 (a): a nightly and a release: exit 10, both named, `roc use` only", decide([member(a, Ok(n1), Bool.True), member(b, Ok("0.1.0"), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((10, "members have roc pins of 2 lines: ${a} ${n1}, ${b} 0.1.0. Run tln roc use <id>."))),
		("RQ7 (a): the release first, the members in their order", decide([member(a, Ok("0.1.0"), Bool.True), member(b, Ok(n1), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((10, "members have roc pins of 2 lines: ${a} 0.1.0, ${b} ${n1}. Run tln roc use <id>."))),
		("RQ7 (a): 2 nightlies and a release, a member with no pin: the members with a pin, in order", decide([member(a, Ok(n1), Bool.True), member(b, none, Bool.True), member(c, Ok("0.1.0"), Bool.True), member("/w/d/main.roc", Ok(n2), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((10, "members have roc pins of 2 lines: ${a} ${n1}, ${c} 0.1.0, /w/d/main.roc ${n2}. Run tln roc use <id>."))),
		("a prerelease and a nightly: the prerelease is a stable-line id, so 2 lines", decide([member(a, Ok(n1), Bool.True), member(b, Ok("0.1.0-RC2"), Bool.True)], Ok(n1), Err(Unset), Bool.True), Err((10, "members have roc pins of 2 lines: ${a} ${n1}, ${b} 0.1.0-RC2. Run tln roc use <id>."))),
		("B8: a nightly pin, the range `>=0.1.0`: outside (guard)", decide([member(a, Ok(n1), Bool.True)], Ok(n1), Ok(AtLeast("0.1.0")), Bool.True), Ok((Ok(n1), Ok(n1)))),
		("B8: a release pin, the range `>=<nightly>`: outside (guard)", decide([member(a, Ok("0.1.0"), Bool.True)], Ok(n1), Ok(AtLeast(n1)), Bool.True), Ok((Ok("0.1.0"), Ok("0.1.0")))),
		("B8: a release pin, the range `>=0.0.9`: inside (guard)", decide([member(a, Ok("0.1.0"), Bool.True)], Ok(n1), Ok(AtLeast("0.0.9")), Bool.True), Ok((Ok("0.1.0"), Err(None)))),
		("RQ2 (a): a release pin, the range `*`: inside (guard)", decide([member(a, Ok("0.1.0"), Bool.True)], Ok(n1), Ok(Any), Bool.True), Ok((Ok("0.1.0"), Err(None)))),
		("RQ2 (a): a nightly pin, the range `*`: inside (guard)", decide([member(a, Ok(n1), Bool.True)], Ok(n1), Ok(Any), Bool.True), Ok((Ok(n1), Err(None)))),
	]
	bad = rows.keep_if(|(_, got, want)| shown(got) != want).map(|(label, got, want)| (label, want, shown(got)))
	dbg bad
	bad == []
}

# Slice 269c2 (Q269c2-5 (a), the user), B8, RQ2 (c), R-RP2, R-NS7. A pin that is in the other line than a `>=` bound (or a semver range, which admits releases only) is not fixed by `tln upgrade roc`: it stays in the line of the pin. So the text of `Pin.outside_failure` says that the pin
# is in another line, and names `tln roc use <id>` only (a proposal, TW24): `the roc pin <pin> is in another line than [toolchain] roc (<req text>). Run tln roc use <id>.` A pin of the same line that is outside the range keeps the text of today (guards), also with the switch off.
# The semver range with a nightly pin is the same case (R-NS7: releases only); that row is a reading of the answer, not named by it.
expect {
	text = |pin, req_text, nightly, source| Pin.outside_failure({ pin, req_text, nightly, source }).line()
	other = |pin, range| "tln: error[no_tuple]: the roc pin ${pin} is in another line than [toolchain] roc (${range}). Run tln roc use <id>."
	off = |pin, source, follow| "tln: error[no_tuple]: the roc pin ${pin} is a nightly, and nightly is false (set by ${source}). ${follow}"
	same = |pin, range| "tln: error[no_tuple]: the roc pin ${pin} is outside [toolchain] roc (${range}). Run tln upgrade roc or tln roc use <id>."
	rows = [
		("a nightly pin, the bound is a release", text(n1, Ok(">=0.1.0"), Bool.True, Default), other(n1, ">=0.1.0")),
		("a release pin, the bound is a nightly", text("0.1.0", Ok(">=${n2}"), Bool.True, Default), other("0.1.0", ">=${n2}")),
		("a nightly pin, a semver range (releases only)", text(n1, Ok("0.1.*"), Bool.True, Default), other(n1, "0.1.*")),
		("guard: a nightly pin below a nightly bound: the text of today", text(n1, Ok(">=${n2}"), Bool.True, Default), same(n1, ">=${n2}")),
		("guard: a release pin below a release bound", text("0.1.0", Ok(">=0.2.0"), Bool.True, Default), same("0.1.0", ">=0.2.0")),
		("guard: a release pin outside a semver range", text("0.1.0", Ok("^1"), Bool.True, Default), same("0.1.0", "^1")),
		# Lead ruling (Q269c2-3, Q269c2-5): the switch is off in the global config.toml or by TALON_NIGHTLY: `upgrade roc` keeps the pin, so the text names `tln roc use <id>` only. In talon.toml `upgrade roc` moves the pin to a release: the text is as before.
		("the switch off in config.toml: `roc use` only", text(n1, Err(Unset), Bool.False, Config), off(n1, "nightly in config.toml", "Run tln roc use <id>.")),
		("the switch off by TALON_NIGHTLY: `roc use` only", text(n1, Err(Unset), Bool.False, Env), off(n1, "TALON_NIGHTLY", "Run tln roc use <id>.")),
		("the switch off in config.toml, with a range", text(n1, Ok("*"), Bool.False, Config), off(n1, "nightly in config.toml", "Run tln roc use <id>.")),
		("guard: the switch off in talon.toml: `upgrade roc` is the fix", text(n1, Err(Unset), Bool.False, Toml), off(n1, "[toolchain] nightly in talon.toml", "Run tln upgrade roc or tln roc use <id>.")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
