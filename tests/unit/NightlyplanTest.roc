import lib.Nightlies
import lib.NightlyPlan

NightlyplanTest :: [].{}

now = 1792065600

day = 86400

# The list of the host (slice 039): 6 nightlies. n3 is the held compiler H. n6 is too new for min-release-age (2 days). The list is newest first, as `Nightlies.list!` gives it.
n1 = "nightly-2026-10-01-1111111"

n2 = "nightly-2026-10-02-2222222"

n3 = "nightly-2026-10-03-3333333"

n4 = "nightly-2026-10-04-4444444"

n5 = "nightly-2026-10-05-5555555"

n6 = "nightly-2026-10-06-6666666"

asset = |id| { name: "roc_nightly-linux_x86_64-${id}.tar.gz", url: "http://127.0.0.1:1/dl/${id}", size: 100, sha256: Err(None) }

rel = |id, days| { id, published_at: now - days * day, asset: Ok(asset(id)) }

releases = [rel(n6, 1), rel(n5, 2), rel(n4, 3), rel(n3, 5), rel(n2, 6), rel(n1, 7)]

names = [(n1, "n1"), (n2, "n2"), (n3, "n3"), (n4, "n4"), (n5, "n5"), (n6, "n6"), ("nightly-2026-10-09-9999999", "n9")]

nm = |id| names.find_first(|(i, _)| i == id).map_ok(|(_, n)| n) ?? id

base = { releases, req: Any, now, min_age: 2 * day, snapshot: Err(None), nightly: Bool.True, held: n3, installed: [], exclude: [] }

view = |f| {
	got = NightlyPlan.pick(f)
	(
		match got.newest {
			Ok(id) => nm(id)
			Err(NoneKnown) => "none"
		},
		got.askable.map(nm),
		got.domain.len(),
	)
}

# R-UP6 R-SP12 R-C7 R-C9 R-NS3 R-NS7 (slice 039): the compilers of a free nightly. N is the newest allowed compiler (`Toolchain.range_pick`): the one download that the command names. The askable compilers are the allowed ones that are
# not older than H and are installed or are N, and H itself (R-C9: H stays in the search, as the baseline, even when it is outside the range or the age window). The order is the one of the list (newest first), H last when it is added.
# An installed compiler that is not allowed (too new, outside the range, the switch is off) is not askable. U5 (reading (c)): a compiler that is not installed and is not N is not askable.
expect {
	rows = [
		("nothing installed: N and H", view(base), ("n5", ["n5", "n3"], 6)),
		("n4 installed: N, n4 and H", view({ ..base, installed: [n4] }), ("n5", ["n5", "n4", "n3"], 6)),
		("n5 and n4 installed, and H: all three, no repeat", view({ ..base, installed: [n5, n4, n3] }), ("n5", ["n5", "n4", "n3"], 6)),
		("n1 and n2 installed (older than H): not askable", view({ ..base, installed: [n1, n2] }), ("n5", ["n5", "n3"], 6)),
		("n6 installed but too new (min-release-age): not askable, N is n5", view({ ..base, installed: [n6] }), ("n5", ["n5", "n3"], 6)),
		("min-release-age of 0: n6 is N", view({ ..base, min_age: 0 }), ("n6", ["n6", "n3"], 6)),
		("a snapshot at the time of n4: n5 is hidden, N is n4", view({ ..base, snapshot: Ok(now - 3 * day) }), ("n4", ["n4", "n3"], 6)),
		("the range `>=n4`: H is outside, N is n5, and H stays askable (R-C9)", view({ ..base, req: AtLeast(n4) }), ("n5", ["n5", "n3"], 6)),
		("the range `>=n4` and n4 installed: n4 is askable", view({ ..base, req: AtLeast(n4), installed: [n4] }), ("n5", ["n5", "n4", "n3"], 6)),
		("the range `=n4`: N is n4, H stays askable", view({ ..base, req: Exactly(n4) }), ("n4", ["n4", "n3"], 6)),
		("H is the newest allowed compiler: N is H, H alone is askable", view({ ..base, held: n5 }), ("n5", ["n5"], 6)),
		("H is newer than every allowed compiler (n6 is hidden): N is older than H, and H alone is askable", view({ ..base, held: n6, installed: [n4] }), ("n5", ["n6"], 6)),
		("the switch is off (`nightly = false`): no compiler is allowed, H alone is askable", view({ ..base, nightly: Bool.False }), ("none", ["n3"], 6)),
		("H is not in the list and is newer than every compiler of it (the id of a path compiler): H alone is askable", view({ ..base, held: "nightly-2026-10-09-9999999" }), ("n5", ["n9"], 6)),
		("H is not in the list and is older (an old path compiler): it is added, last", view({ ..base, held: "nightly-2026-09-30-0000000" }), ("n5", ["n5", "nightly-2026-09-30-0000000"], 6)),
		("an empty list: no N, H alone", view({ ..base, releases: [] }), ("none", ["n3"], 0)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-SP6 R-SP7 R-SP8 R-SP9 R-UP12 R-UP13 (slice 039): what the names of `tln upgrade` free. The names keep their order. `roc` twice is `roc` once.
expect {
	rows = [
		("no names: all packages and the nightly (R-SP6, R-UP12)", NightlyPlan.scope([]), { who: All, nightly: Free }),
		("only roc: no package is free, the nightly is (R-SP8, R-UP13)", NightlyPlan.scope(["roc"]), { who: None, nightly: Free }),
		("roc twice: the same", NightlyPlan.scope(["roc", "roc"]), { who: None, nightly: Free }),
		("a package: the nightly is held (R-SP7)", NightlyPlan.scope(["json"]), { who: Named(["json"]), nightly: Held }),
		("2 packages, in order", NightlyPlan.scope(["parser", "json"]), { who: Named(["parser", "json"]), nightly: Held }),
		("a package and roc: both are free (R-SP9)", NightlyPlan.scope(["json", "roc"]), { who: Named(["json"]), nightly: Free }),
		("roc first: the same, without roc in the names", NightlyPlan.scope(["roc", "json", "parser"]), { who: Named(["json", "parser"]), nightly: Free }),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-RP1 R-SP12 (slice 039): the new pin. A free nightly and a tuple on a compiler other than H: the pin moves to it. Same compiler (also the other tag form of H, R-CV1), a held nightly, a run with no compiler: no move.
expect {
	rows = [
		("free, the tuple is on n5: the pin moves to n5", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Ok(n3), nightly: Ok(n5) }), Ok(n5)),
		("free, the tuple is on H: no move", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Ok(n3), nightly: Ok(n3) }), Err(Same)),
		("free, the tuple is on H in the other tag form of it: no move (R-CV1)", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Ok(n3), nightly: Ok("nightly-2026-October-03-3333333") }), Err(Same)),
		("held nightly, the tuple is on n5: no move", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.False, held: Ok(n3), nightly: Ok(n5) }), Err(Same)),
		("free, no compiler (`--no-check`): no move", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Err(NoCompiler), nightly: Err(None) }), Err(Same)),
		("free, no compiler for H but a tuple: no move", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Err(NoCompiler), nightly: Ok(n5) }), Err(Same)),
		("free, the tuple is on H, the members have different pins (unify): the pin is written (Q3)", NightlyPlan.moved_to({ unify: Bool.True, free: Bool.True, held: Ok(n3), nightly: Ok(n3) }), Ok(n3)),
		("free, the tuple is on n5, unify: n5", NightlyPlan.moved_to({ unify: Bool.True, free: Bool.True, held: Ok(n3), nightly: Ok(n5) }), Ok(n5)),
		("a held nightly with unify (cannot be: the rows are the same): no move", NightlyPlan.moved_to({ unify: Bool.True, free: Bool.False, held: Ok(n3), nightly: Ok(n3) }), Err(Same)),
		("free, H and no tuple compiler: no move", NightlyPlan.moved_to({ unify: Bool.False, free: Bool.True, held: Ok(n3), nightly: Err(None) }), Err(Same)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-RP1 R-RP3 R-OUT2 (slice 039, TW24 proposal): the line of the pin edit of one member. A member with a pin: `~ roc: <old> -> <id>`. A member with no pin: `+ roc: <id>` (the line of slice 013). The same id (also the other tag form): no edit.
expect {
	rows = [
		("a member with a pin", NightlyPlan.pin_line({ old: Ok(n3), id: n5 }), Ok("~ roc: ${n3} -> ${n5}")),
		("a member with no pin", NightlyPlan.pin_line({ old: Err(NoPin), id: n5 }), Ok("+ roc: ${n5}")),
		("a member that has the pin already", NightlyPlan.pin_line({ old: Ok(n5), id: n5 }), Err(Same)),
		("a member that has the other tag form of the pin", NightlyPlan.pin_line({ old: Ok("nightly-2026-October-05-5555555"), id: n5 }), Err(Same)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-WS4 R-RP1 (slice 039, Q3 answer): members with different `roc:` pins. A free nightly accepts them: each member that has a pin gets the newest pin in the rows for `Pin.decide` (H is the newest pin). A member with no pin keeps none. With
# the same pin in all members, with one member, with no pins, or with a held nightly (`free` false) the rows do not change and `differ` is false.
expect {
	row = |file, pin| { file, pin, changes: Bool.False }
	shown = |f| {
		got = NightlyPlan.unify(f)
		(got.members.map(|m| (m.file, m.pin.map_err(|_| "none"))), got.differ)
	}
	a = row("/w/a/main.roc", Ok(n3))
	b = row("/w/b/main.roc", Ok(n5))
	c = row("/w/c/main.roc", Err(NoPin))
	d = row("/w/d/main.roc", Ok(n4))
	rows = [
		("2 pins: both are the newest", shown({ members: [a, b], free: Bool.True }), ([("/w/a/main.roc", Ok(n5)), ("/w/b/main.roc", Ok(n5))], Bool.True)),
		("3 pins: the newest, in any order", shown({ members: [b, a, d], free: Bool.True }), ([("/w/b/main.roc", Ok(n5)), ("/w/a/main.roc", Ok(n5)), ("/w/d/main.roc", Ok(n5))], Bool.True)),
		("a member with no pin keeps none", shown({ members: [a, c, b], free: Bool.True }), ([("/w/a/main.roc", Ok(n5)), ("/w/c/main.roc", Err("none")), ("/w/b/main.roc", Ok(n5))], Bool.True)),
		("one pin text in all members: no change", shown({ members: [a, a], free: Bool.True }), ([("/w/a/main.roc", Ok(n3)), ("/w/a/main.roc", Ok(n3))], Bool.False)),
		("one member with a pin and one with none: no change", shown({ members: [a, c], free: Bool.True }), ([("/w/a/main.roc", Ok(n3)), ("/w/c/main.roc", Err("none"))], Bool.False)),
		("no pin: no change", shown({ members: [c], free: Bool.True }), ([("/w/c/main.roc", Err("none"))], Bool.False)),
		("a held nightly: the pins stay different (Pin.decide fails, R-WS4)", shown({ members: [a, b], free: Bool.False }), ([("/w/a/main.roc", Ok(n3)), ("/w/b/main.roc", Ok(n5))], Bool.False)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-UP6 R-NI4 R-DL2 R-DL6 R-CV1 R-CV2 R-C7 R-C9 R-NS3 (slice 039b): the optional compilers of a free nightly: allowed, not older than H, not installed, not N (a required download, R-UP6) and not H (the baseline,
# R-BL3). Newest first (the order of the list), so the cap R-DL6 keeps the compilers that are nearest to N. One size row for each id. An installed compiler is not optional, also in the other tag form (R-CV1).
# A nightly with no asset for the host is no candidate (R-CV2), so it is never optional. The same world as expect 1: min-release-age 2 days hides n6, H is n3.
expect {
	sized = |id, days, size| { id, published_at: now - days * day, asset: Ok({ ..asset(id), size }) }
	rels = [sized(n6, 1, 106), sized(n5, 2, 105), sized(n4, 3, 104), sized(n3, 5, 103), sized(n2, 6, 102), sized(n1, 7, 101)]
	start = { ..base, releases: rels }
	shown = |f| {
		got = NightlyPlan.optional(f)
		(got.ids.map(nm), got.sizes.map(|s| (nm(s.id), s.size)))
	}
	rows = [
		("nothing installed: n4 only (n5 is N, n3 is H, n2 and n1 are older than H)", shown(start), (["n4"], [("n4", 104)])),
		("min-release-age 0: n6 is N, and n5 and n4 are optional, newest first", shown({ ..start, min_age: 0 }), (["n5", "n4"], [("n5", 105), ("n4", 104)])),
		("n5 installed: it is not optional", shown({ ..start, min_age: 0, installed: [n5] }), (["n4"], [("n4", 104)])),
		("all installed: none", shown({ ..start, min_age: 0, installed: [n5, n4] }), ([], [])),
		("n4 installed in the other tag form (R-CV1): none", shown({ ..start, installed: ["nightly-2026-October-04-4444444"] }), ([], [])),
		("H is N (n5): none", shown({ ..start, held: n5 }), ([], [])),
		("H is newer than every allowed compiler (n6 is hidden): none", shown({ ..start, held: n6 }), ([], [])),
		("H is n1: n4, n3 and n2 are optional (n5 is N, n1 is H)", shown({ ..start, held: n1 }), (["n4", "n3", "n2"], [("n4", 104), ("n3", 103), ("n2", 102)])),
		("H is not in the list and is older: all allowed compilers except N", shown({ ..start, held: "nightly-2026-09-30-0000000" }), (["n4", "n3", "n2", "n1"], [("n4", 104), ("n3", 103), ("n2", 102), ("n1", 101)])),
		("the range `>=n4`: n4 is in it, H is not", shown({ ..start, req: AtLeast(n4) }), (["n4"], [("n4", 104)])),
		("the switch is off (`nightly = false`): no compiler is allowed", shown({ ..start, nightly: Bool.False }), ([], [])),
		("a snapshot at the time of n4: N is n4, nothing is between N and H", shown({ ..start, snapshot: Ok(now - 3 * day) }), ([], [])),
		("n4 has no asset for the host (R-CV2): it is no candidate", shown({ ..start, releases: [sized(n6, 1, 106), sized(n5, 2, 105), { id: n4, published_at: now - 3 * day, asset: Err(NoAsset) }, sized(n3, 5, 103)] }), ([], [])),
		("an empty list: none", shown({ ..start, releases: [] }), ([], [])),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-RP4 R-SP23 R-SP24 R-UP1 R-C7 R-C9 R-CV1 (slice 039c): the values of the movable compiler of `tln upgrade X` (the nightly is held, and a held move can include it). The allowed compilers (range, switch, min-release-age, snapshot) that are installed, and H
# itself (R-C9). A compiler older than H is no value: `upgrade` moves up (D2 of slice 039, question Q2 of slice 039c). A compiler that is not installed is no value: a held move makes no download (question Q1 of slice 039c). The order is the order of the list (newest first), H last when it is added.
expect {
	view_movable = |f| NightlyPlan.movable(f).map(nm)
	rows = [
		("nothing installed: H alone (no move is possible)", view_movable(base), ["n3"]),
		("n4 installed: n4 and H", view_movable({ ..base, installed: [n4] }), ["n4", "n3"]),
		("n5 is the newest allowed one and is not installed: it is no value (no download for a held move, unlike a free nightly)", view_movable({ ..base, installed: [n4] }), ["n4", "n3"]),
		("n5 and n4 installed: both, in the order of the list (H is in the list, so it is not last)", view_movable({ ..base, installed: [n5, n4] }), ["n5", "n4", "n3"]),
		("n2 and n1 are installed but older than H: no value (`upgrade` moves up)", view_movable({ ..base, installed: [n5, n2, n1] }), ["n5", "n3"]),
		("H installed: no repeat", view_movable({ ..base, installed: [n4, n3] }), ["n4", "n3"]),
		("n6 installed but too new (min-release-age): no value", view_movable({ ..base, installed: [n6, n4] }), ["n4", "n3"]),
		("min-release-age of 0: n6 is a value", view_movable({ ..base, min_age: 0, installed: [n6, n4] }), ["n6", "n4", "n3"]),
		("a snapshot at the time of n4: n5 is hidden", view_movable({ ..base, snapshot: Ok(now - 3 * day), installed: [n5, n4] }), ["n4", "n3"]),
		("the range `>=n4`: H is outside, and stays a value (R-C9). n2 is outside the range", view_movable({ ..base, req: AtLeast(n4), installed: [n5, n4, n2] }), ["n5", "n4", "n3"]),
		("the range `=n4`: n4 and H", view_movable({ ..base, req: Exactly(n4), installed: [n5, n4] }), ["n4", "n3"]),
		("the switch is off: no compiler is allowed, H alone", view_movable({ ..base, nightly: Bool.False, installed: [n5, n4] }), ["n3"]),
		("H is newer than every allowed compiler (n6 is hidden): the installed ones are older than H, so H alone", view_movable({ ..base, held: n6, installed: [n4] }), ["n6"]),
		("H is not in the list and is newer than all (the id of a path compiler): H alone", view_movable({ ..base, held: "nightly-2026-10-09-9999999", installed: [n4] }), ["n9"]),
		("H is not in the list and is older than all (an old path compiler): the installed ones, H added last", view_movable({ ..base, held: "nightly-2026-09-30-0000000", installed: [n4, n2] }), ["n4", "n2", "nightly-2026-09-30-0000000"]),
		("an installed compiler in the other tag form of n4 is n4 (R-CV1)", view_movable({ ..base, installed: ["nightly-2026-October-04-4444444"] }), ["n4", "n3"]),
		("H installed in the other tag form: H once", view_movable({ ..base, installed: [n4, "nightly-2026-October-03-3333333"] }), ["n4", "n3"]),
		("an empty list: H alone", view_movable({ ..base, releases: [], installed: [n4] }), ["n3"]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-RP4 R-SP16 R-SP25 R-CV1 (slice 039c): the held move of the nightly as a `Consent.Move`: alias `roc`, name `roc`, the old and the new id, the reason, the member files that get the pin. No move when the tuple is on H (the other tag form too), or the run has no compiler.
expect {
	mv = |held, nightly| NightlyPlan.roc_move({ held, nightly, why: "json 1.0.0 fails the unit check on ${held}", members: ["a/main.roc", "b/main.roc"] })
	rows = [
		("a move to n4", mv(n3, Ok(n4)), Ok({ alias: "roc", name: "roc", from: n3, to: n4, why: "json 1.0.0 fails the unit check on ${n3}", members: ["a/main.roc", "b/main.roc"] })),
		("the tuple is on H", mv(n3, Ok(n3)), Err(Same)),
		("the tuple is on H in the other tag form (R-CV1)", mv(n3, Ok("nightly-2026-October-03-3333333")), Err(Same)),
		("H is the other tag form, the tuple has the full id", mv("nightly-2026-October-03-3333333", Ok(n3)), Err(Same)),
		("no compiler (`--no-check`)", mv(n3, Err(None)), Err(Same)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-UP6 R-RP4 R-C15 R-C7 R-C9 R-NS3 R-NS7 R-DT4 R-SP12 (slice 084): the list `min-release-age-exclude` in the plan of a free nightly. A pattern that matches `roc-lang/nightlies` (or `roc-lang/*`, decision Q1) lifts the age: n6 (1 day old) is
# the newest allowed compiler N, so it is the download that the command names (`pick`), the optional compilers are the ones below it (`optional`), and an installed n6 is a value of a held move (`movable`). `roc-lang/roc` and `acme/*`
# do not match a nightly. The switch, the range and the snapshot still cut. An installed compiler that is not allowed (too new, no pattern) stays not askable and not a value. The world is the one of expect 1: H is n3, now is 2026-10-15.
expect {
	sized = |id, days, size| { id, published_at: now - days * day, asset: Ok({ ..asset(id), size }) }
	rels = [sized(n6, 1, 106), sized(n5, 2, 105), sized(n4, 3, 104), sized(n3, 5, 103), sized(n2, 6, 102), sized(n1, 7, 101)]
	start = { ..base, releases: rels }
	nightlies = ["roc-lang/nightlies"]
	shown_pick = |f| view(f)
	shown_optional = |f| {
		got = NightlyPlan.optional(f)
		(got.ids.map(nm), got.sizes.map(|s| (nm(s.id), s.size)))
	}
	view_movable = |f| NightlyPlan.movable(f).map(nm)
	rows = [
		("pick, no pattern: N is n5 (n6 is too new)", shown_pick(start), ("n5", ["n5", "n3"], 6)),
		("pick, roc-lang/nightlies: N is n6", shown_pick({ ..start, exclude: nightlies }), ("n6", ["n6", "n3"], 6)),
		("pick, roc-lang/*: N is n6 (Q1)", shown_pick({ ..start, exclude: ["roc-lang/*"] }), ("n6", ["n6", "n3"], 6)),
		("pick, other case: N is n6", shown_pick({ ..start, exclude: ["ROC-LANG/NIGHTLIES"] }), ("n6", ["n6", "n3"], 6)),
		("pick, roc-lang/roc: a nightly is not in it, N is n5", shown_pick({ ..start, exclude: ["roc-lang/roc"] }), ("n5", ["n5", "n3"], 6)),
		("pick, acme/*: N is n5", shown_pick({ ..start, exclude: ["acme/*"] }), ("n5", ["n5", "n3"], 6)),
		("pick, a pattern and n6 installed: n6 and H are askable", shown_pick({ ..start, exclude: nightlies, installed: [n6] }), ("n6", ["n6", "n3"], 6)),
		("pick, no pattern and n6 installed: not allowed, not askable (R-C9 for H only)", shown_pick({ ..start, installed: [n6] }), ("n5", ["n5", "n3"], 6)),
		("pick, a pattern and the switch off: no compiler is allowed (R-NS3)", shown_pick({ ..start, exclude: nightlies, nightly: Bool.False }), ("none", ["n3"], 6)),
		("pick, a pattern and the range `=n4`: N is n4 (R-NS7)", shown_pick({ ..start, exclude: nightlies, req: Exactly(n4) }), ("n4", ["n4", "n3"], 6)),
		("pick, a pattern and a snapshot at the time of n4: n6 and n5 are hidden (R-DT4)", shown_pick({ ..start, exclude: nightlies, snapshot: Ok(now - 3 * day) }), ("n4", ["n4", "n3"], 6)),
	]
	optional_rows = [
		("optional, a pattern: n6 is N, n5 and n4 are optional, newest first", shown_optional({ ..start, exclude: nightlies }), (["n5", "n4"], [("n5", 105), ("n4", 104)])),
		("optional, no pattern: n4 only", shown_optional(start), (["n4"], [("n4", 104)])),
		("optional, a pattern and n5 installed: n4 only", shown_optional({ ..start, exclude: nightlies, installed: [n5] }), (["n4"], [("n4", 104)])),
		("optional, a pattern and H is n6: none", shown_optional({ ..start, exclude: nightlies, held: n6 }), ([], [])),
		("optional, roc-lang/roc: n4 only", shown_optional({ ..start, exclude: ["roc-lang/roc"] }), (["n4"], [("n4", 104)])),
	]
	movable_rows = [
		("movable, no pattern, n6 installed: not a value", view_movable({ ..base, installed: [n6, n4] }), ["n4", "n3"]),
		("movable, a pattern, n6 installed: a value", view_movable({ ..base, exclude: nightlies, installed: [n6, n4] }), ["n6", "n4", "n3"]),
		("movable, roc-lang/*, n6 installed: a value", view_movable({ ..base, exclude: ["roc-lang/*"], installed: [n6, n4] }), ["n6", "n4", "n3"]),
		("movable, a pattern, n6 not installed: no download for a held move", view_movable({ ..base, exclude: nightlies, installed: [n4] }), ["n4", "n3"]),
		("movable, a pattern and the switch off: H alone", view_movable({ ..base, exclude: nightlies, nightly: Bool.False, installed: [n6, n4] }), ["n3"]),
		("movable, acme/*: n6 is not a value", view_movable({ ..base, exclude: ["acme/*"], installed: [n6, n4] }), ["n4", "n3"]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	bad_optional = optional_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	bad_movable = movable_rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	dbg bad_optional
	dbg bad_movable
	bad == [] and bad_optional == [] and bad_movable == []
}

# Slice 269c2 (docs/slices/269c-release-selection.md, section "269c2 tests"): `upgrade` and `upgrade roc` under two lines. B6, B7, B9. Rules: R-UP1 R-SP12 R-SP9 R-UP6 R-NS3 R-NS7 R-C9 R-WS4 R-RP1 (Q648: the final rule text is not written yet. RQ2 (a) and (c), RQ7 (a)).
# The domain of a free compiler is the line of H, the compiler that the header holds (a nightly, or a release by version). N, the askable ids, the optional downloads and the values of a held move are all in that line. The other line has no part: no compiler of it is
# chosen, probed, or downloaded. Never below H: a release is below H by version, never by date, also when H is not in the list (`0.1.5` against a list that has `0.1.3`). A `[toolchain] roc` range admits its own line only (`>=<release>` and a semver range: releases, `>=<nightly>`: nightlies, RQ2 (c)).
# World: the nightlies n1 to n6 of expect 1 (n6 is hidden by min-release-age) and 5 releases. 0.1.0 is old (25 days), 0.1.1 to 0.1.3 are old enough, 0.1.4 is 1 day old (hidden). The list: nightlies, then releases, each newest first. Today (before 269c2) the order across the lines is the date, so N is
# a release when H is a nightly, and a nightly when H is a release (red on a value). The release rows come from the release list that 269b1 reads for `roc update`; 269c2 reads it for `upgrade` too.
r010 = "0.1.0"

r011 = "0.1.1"

r012 = "0.1.2"

r013 = "0.1.3"

r014 = "0.1.4"

two_lines = [rel(n6, 1), rel(n5, 2), rel(n4, 3), rel(n3, 5), rel(n2, 6), rel(n1, 7), rel(r014, 1), rel(r013, 6), rel(r012, 8), rel(r011, 10), rel(r010, 25)]

view_line = |f| {
	got = NightlyPlan.pick(f)
	(
		match got.newest {
			Ok(id) => nm(id)
			Err(NoneKnown) => "none"
		},
		got.askable.map(nm),
		got.domain.map(nm),
	)
}

line_world = { ..base, releases: two_lines }

nights = ["n6", "n5", "n4", "n3", "n2", "n1"]

stables = [r014, r013, r012, r011, r010]

# B6, R-UP1, R-SP12, R-UP6: `upgrade roc`, the compilers of the line of H. A nightly H: the nightlies only. A release H: the releases only, by version.
expect {
	rows = [
		("H a nightly: N is the newest allowed nightly, never a release", view_line(line_world), ("n5", ["n5", "n3"], nights)),
		("H a nightly, n4 and a release installed: n4 is askable, the release is not", view_line({ ..line_world, installed: [r013, n4] }), ("n5", ["n5", "n4", "n3"], nights)),
		("H a nightly, min-release-age 0: N is n6, not 0.1.4", view_line({ ..line_world, min_age: 0 }), ("n6", ["n6", "n3"], nights)),
		("H a release: N is the newest allowed release, never a nightly", view_line({ ..line_world, held: r010 }), (r013, [r013, r010], stables)),
		("H a release, a nightly and 0.1.1 installed: 0.1.1 is askable, the nightly is not", view_line({ ..line_world, held: r010, installed: [n4, r011] }), (r013, [r013, r011, r010], stables)),
		("H a release, min-release-age 0: N is 0.1.4", view_line({ ..line_world, held: r010, min_age: 0 }), (r014, [r014, r010], stables)),
		("H a release that is not in the list and is newer than all: never below H, H alone is askable (N is older than H, as a nightly H of expect 1)", view_line({ ..line_world, held: "0.1.5", installed: [r011] }), (r013, ["0.1.5"], stables)),
		("H a release that is not in the list and is older than all (M3): H is the oldest, it is added last", view_line({ ..line_world, held: "0.0.9", installed: [r011] }), (r013, [r013, r011, "0.0.9"], stables)),
		("H a nightly that is not in the list and is newer than all: H alone is askable, N is n5", view_line({ ..line_world, held: "nightly-2026-10-09-9999999" }), ("n5", ["n9"], nights)),
		("a list with releases only, H a nightly: no N, H alone, no domain", view_line({ ..line_world, releases: [rel(r011, 10), rel(r010, 25)] }), ("none", ["n3"], [])),
		("a list with nightlies only, H a release: no N, H alone, no domain", view_line({ ..line_world, releases: [rel(n5, 2), rel(n4, 3)], held: r010 }), ("none", [r010], [])),
		("`nightly = false`, H a release: the releases only, as before", view_line({ ..line_world, held: r010, nightly: Bool.False }), (r013, [r013, r010], stables)),
		("RQ2 (c): H a nightly, the range `>=0.1.0`: no nightly is admitted, so no N", view_line({ ..line_world, req: AtLeast(r010) }), ("none", ["n3"], nights)),
		("RQ2 (c): H a release, the range `>=<nightly>`: no release is admitted, so no N", view_line({ ..line_world, held: r010, req: AtLeast(n2) }), ("none", [r010], stables)),
		("R-NS7: H a nightly, the range `0.1.*` (releases only): no N", view_line({ ..line_world, req: Semver("0.1.*") }), ("none", ["n3"], nights)),
		("R-NS7: H a release, the range `^0.1`: N is 0.1.3 (guard)", view_line({ ..line_world, held: r010, req: Semver("^0.1") }), (r013, [r013, r010], stables)),
		("RQ2 (a): H a nightly, the range `*`: the nightlies (guard)", view_line({ ..line_world, req: Any }), ("n5", ["n5", "n3"], nights)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# B6, F5, Q648: a version is not a date. `0.1.5` was published after `0.2.0` (a release branch): H `0.2.0` has no move down, and H `0.1.5` moves up to `0.2.0`. N never depends on the days of the list.
expect {
	list = [rel(n5, 2), rel(n4, 3), rel("0.1.5", 3), rel("0.2.0", 30)]
	rows = [
		("H 0.2.0: N is 0.2.0, 0.1.5 is not askable also when it is installed", view_line({ ..line_world, releases: list, held: "0.2.0", installed: ["0.1.5"] }), ("0.2.0", ["0.2.0"], ["0.1.5", "0.2.0"])),
		("H 0.1.5: N is 0.2.0", view_line({ ..line_world, releases: list, held: "0.1.5" }), ("0.2.0", ["0.1.5", "0.2.0"], ["0.1.5", "0.2.0"])),
		("H 0.1.9, a list with 0.1.10: a version is not a text", view_line({ ..line_world, releases: [rel("0.1.10", 5), rel("0.1.9", 6)], held: "0.1.9" }), ("0.1.10", ["0.1.10", "0.1.9"], ["0.1.10", "0.1.9"])),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# B6, B9, R-UP6 R-DL2 R-DL6 R-NS3: the optional downloads of a free compiler are in the line of H. Newest first (the order of the list). A nightly is never optional for a release H, and a release never for a nightly H.
# B6, R-RP4 R-SP23: the values of a held move are in the line of H.
expect {
	opt = |f| NightlyPlan.optional(f).ids.map(nm)
	mov = |f| NightlyPlan.movable(f).map(nm)
	rows = [
		("optional, H 0.1.0: 0.1.2 and 0.1.1 (N is 0.1.3, H is the baseline), no nightly", opt({ ..line_world, held: r010 }), [r012, r011]),
		("optional, H 0.1.0, 0.1.1 installed: 0.1.2", opt({ ..line_world, held: r010, installed: [r011] }), [r012]),
		("optional, H n3: n4 (N is n5), no release", opt(line_world), ["n4"]),
		("optional, H 0.1.5 (not in the list, above all): none", opt({ ..line_world, held: "0.1.5" }), []),
		("movable, H 0.1.0, installed 0.1.1, n4, 0.1.3: the releases, H last", mov({ ..line_world, held: r010, installed: [r011, n4, r013] }), [r013, r011, r010]),
		("movable, H n3, installed n4, 0.1.3, n2: n4 and H", mov({ ..line_world, installed: [n4, r013, n2] }), ["n4", "n3"]),
		("movable, H 0.1.2, installed 0.1.1 (older), 0.1.3, 0.1.0 (older): 0.1.3 and H", mov({ ..line_world, held: r012, installed: [r011, r013, r010] }), [r013, r012]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# B7, RQ7 (a), R-WS4 R-RP1 R-SP12 (Q648): members with `roc:` pins of one line: the newest (a release by version, with `times` empty too: 0.1.10 is newer than 0.1.9). Pins of 2 lines: no member is unified (nothing crosses a line with no name),
# so `differ` is false and the rows stay different, and `Pin.decide` stops (the next `expect` of `PinTest`, exit 10, the text names both, `tln roc use <id>` settles it). 2 lines are 2 lines also with 3 members (2 nightlies and a release).
expect {
	row = |file, pin| { file, pin, changes: Bool.False }
	shown = |f| {
		got = NightlyPlan.unify(f)
		(got.members.map(|m| (m.file, m.pin.map_err(|_| "none"))), got.differ)
	}
	a = row("/w/a/main.roc", Ok(n3))
	b = row("/w/b/main.roc", Ok(n5))
	c = row("/w/c/main.roc", Err(NoPin))
	x = row("/w/x/main.roc", Ok(r010))
	y = row("/w/y/main.roc", Ok(r011))
	p9 = row("/w/p/main.roc", Ok("0.1.9"))
	p10 = row("/w/q/main.roc", Ok("0.1.10"))
	rows = [
		("2 releases: both are the newest by version (guard)", shown({ members: [x, y], free: Bool.True }), ([("/w/x/main.roc", Ok(r011)), ("/w/y/main.roc", Ok(r011))], Bool.True)),
		("2 releases in the other order (guard)", shown({ members: [y, x], free: Bool.True }), ([("/w/y/main.roc", Ok(r011)), ("/w/x/main.roc", Ok(r011))], Bool.True)),
		("0.1.9 and 0.1.10: a version is not a text (guard)", shown({ members: [p9, p10], free: Bool.True }), ([("/w/p/main.roc", Ok("0.1.10")), ("/w/q/main.roc", Ok("0.1.10"))], Bool.True)),
		("a nightly and a release: no unify", shown({ members: [a, x], free: Bool.True }), ([("/w/a/main.roc", Ok(n3)), ("/w/x/main.roc", Ok(r010))], Bool.False)),
		("a release and a nightly, the other order: no unify", shown({ members: [x, a], free: Bool.True }), ([("/w/x/main.roc", Ok(r010)), ("/w/a/main.roc", Ok(n3))], Bool.False)),
		("2 nightlies and a release: no unify, not even the nightlies", shown({ members: [a, b, x], free: Bool.True }), ([("/w/a/main.roc", Ok(n3)), ("/w/b/main.roc", Ok(n5)), ("/w/x/main.roc", Ok(r010))], Bool.False)),
		("a member with no pin keeps none, the 2 lines stay", shown({ members: [a, c, x], free: Bool.True }), ([("/w/a/main.roc", Ok(n3)), ("/w/c/main.roc", Err("none")), ("/w/x/main.roc", Ok(r010))], Bool.False)),
		("a held nightly (free false): the pins stay different, as before", shown({ members: [a, x], free: Bool.False }), ([("/w/a/main.roc", Ok(n3)), ("/w/x/main.roc", Ok(r010))], Bool.False)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Slice 269c2 (Q269c2-4 (a), the user): H with no line (a user build `link-`, `git-`, `copy-` that a hand edit holds): no free compiler. N is none, H alone is askable and a value, no compiler is optional, and the domain is empty (no id of the list has the line of H).
expect {
	rows = [
		("link- build: no N, H alone, no domain", view_line({ ..line_world, held: "link-dev" }), ("none", ["link-dev"], [])),
		("git- build: no N, H alone", view_line({ ..line_world, held: "git-0123abcd", installed: [n4, r011] }), ("none", ["git-0123abcd"], [])),
		("copy- build: no N, H alone", view_line({ ..line_world, held: "copy-fix-1" }), ("none", ["copy-fix-1"], [])),
	]
	opt = NightlyPlan.optional({ ..line_world, held: "link-dev", installed: [n4] }).ids
	mov = NightlyPlan.movable({ ..line_world, held: "link-dev", installed: [n4, r011] })
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == [] and opt == [] and mov == ["link-dev"]
}
