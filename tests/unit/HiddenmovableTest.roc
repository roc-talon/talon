import lib.Nightlies
import lib.NightlyPlan

HiddenmovableTest :: [].{}

# Slice 346 (Design Q747 (2), Resolution R-C17, R-SP23, R-RP4, R-C15, R-C19, Q733 (15b)): the hidden compilers of the movable nightly of `tln upgrade X` (the second search, R-SP24). The function
# `NightlyPlan.hidden_movable` (a proposal of the test agent, the code agent may dispute the name and the place) takes the facts of `NightlyPlan.movable` and gives the compilers that the age alone hides from
# the values of the movable nightly: installed, not older than H, allowed by the range, the switch, `min-release-age-exclude` and the snapshot when the age is off, and not allowed with the age. H itself is a
# value (R-C9), so it is never hidden. A compiler that is not installed is not in the domain of a movable nightly, so it is no hidden release (Q733 (15b)). In the order of `releases` (newest first).
#
# The world of NightlyplanTest (slice 039): 6 nightlies, H is n3, n6 is 1 day old, so `min-release-age` (2 days) hides it.
now = 1792065600

day = 86400

n1 = "nightly-2026-10-01-1111111"

n2 = "nightly-2026-10-02-2222222"

n3 = "nightly-2026-10-03-3333333"

n4 = "nightly-2026-10-04-4444444"

n5 = "nightly-2026-10-05-5555555"

n6 = "nightly-2026-10-06-6666666"

asset = |id| { name: "roc_nightly-linux_x86_64-${id}.tar.gz", url: "http://127.0.0.1:1/dl/${id}", size: 100, sha256: Err(None) }

rel = |id, days| { id, published_at: now - days * day, asset: Ok(asset(id)) }

releases : List(Nightlies.Release)
releases = [rel(n6, 1), rel(n5, 2), rel(n4, 3), rel(n3, 5), rel(n2, 6), rel(n1, 7)]

names = [(n1, "n1"), (n2, "n2"), (n3, "n3"), (n4, "n4"), (n5, "n5"), (n6, "n6")]

nm = |id| names.find_first(|(i, _)| i == id).map_ok(|(_, n)| n) ?? id

base = { releases, req: Any, now, min_age: 2 * day, snapshot: Err(None), nightly: Bool.True, held: n3, installed: [], exclude: [] }

hidden = |f| NightlyPlan.hidden_movable(f).map(|r| nm(r.id))

# R-C17 R-SP23 R-RP4 Q747 (2): n6 is installed, newer than H, in the range, and only the age hides it: it is a hidden compiler of the movable nightly. The values of the movable nightly (`NightlyPlan.movable`) do
# not have it (the age applies to a moved variable, R-SP23), so the rerun with the age off (R-C17) can name it.
expect {
	f = { ..base, installed: [n6, n4] }
	got = hidden(f)
	dbg got
	got == ["n6"] and NightlyPlan.movable(f).map(nm) == ["n4", "n3"]
}

# R-C17 R-C15 R-C19 R-C9 R-CV1 Q733 (15b) Q747 (2): the compilers that are not hidden compilers of the movable nightly.
expect {
	rows = [
		("n6 is not installed: out of the domain of a movable nightly (Q733 (15b))", hidden({ ..base, installed: [n4] }), []),
		("nothing installed", hidden(base), []),
		("min-release-age 0: the age hides nothing", hidden({ ..base, min_age: 0, installed: [n6, n4] }), []),
		("min-release-age-exclude roc-lang/nightlies: n6 is visible (R-C15)", hidden({ ..base, exclude: ["roc-lang/nightlies"], installed: [n6] }), []),
		("a snapshot before n6: the snapshot hides n6, not the age (R-C19)", hidden({ ..base, snapshot: Ok(now - 3 * day), installed: [n6] }), []),
		("the range `=n4`: n6 is outside the range", hidden({ ..base, req: Exactly(n4), installed: [n6] }), []),
		("the switch is off (`nightly = false`)", hidden({ ..base, nightly: Bool.False, installed: [n6] }), []),
		("H is n6 (too young, but H is a value, R-C9)", hidden({ ..base, held: n6, installed: [n6] }), []),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad
	bad == []
}

# R-C17 R-SP23 R-RP4 R-CV1 Q747 (2): with `min-release-age` 6 days, the age hides n5, n4, n2 and n1 too (n3 is H). Only the installed ones that are not older than H count: n5 and n4, not n2 (`upgrade` moves up),
# not n6 (not installed), in the order of the list. An installed compiler in the other tag form of n5 is n5.
expect {
	six = { ..base, min_age: 6 * day }
	rows = [
		("n5, n4 and n2 installed", hidden({ ..six, installed: [n2, n4, n5] }), ["n5", "n4"]),
		("n5 in the other tag form", hidden({ ..six, installed: ["nightly-2026-October-05-5555555"] }), ["n5"]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| (label, got))
	dbg bad
	bad == []
}
