import lib.Nightlies

SafeAgeTest :: [].{}

# Slice 277b2 (docs/slices/277-safe-twins.md, section 9c): Q277-12 (a), Q277b2-2 (a), R-C7, F1. `Nightlies.visible` (where the list reader decides the age) reads the time of the PLAIN row for a twin row.
# The twin is published about 10 s after its plain. At the age edge the plain row is exactly `min_age` old (visible), and the twin row alone would be 10 s too young.
# Red today: `visible` reads the own time of each row, so the twin is hidden for 10 s. No new signature.

x = "nightly-2026-10-14-38a3029"

x_safe = "nightly-2026-10-14-38a3029-safe"

y = "nightly-2026-10-09-258ab27"

# the other tag form of the same nightly (R-CV1: equal date and sha)
x_month = "nightly-2026-October-14-38a3029"

row = |id, published_at| { id, published_at, asset: Err(NoAsset) }

expect {
	t1 = 1791540000
	list = [row(y, t1 - 86400), row(x, t1), row(x_safe, t1 + 10)]
	see = |now, min_age, snapshot| Nightlies.visible({ list, now, min_age, snapshot, keep: [], exclude: [] }).map(|r| r.id)
	edge = see(t1 + 172800, 172800, Err(None))
	one_before = see(t1 + 172799, 172800, Err(None))
	# A snapshot at the time of the plain row also shows its twin (the map is no new choice).
	snap = see(t1 + 999999, 0, Ok(t1))
	dbg edge
	edge == [y, x, x_safe] and one_before == [y] and snap == [y, x, x_safe]
}

# Mutation gap tests (research/slice-277b2-revert/RESULT.md). Rules: Q277-12 (a), Q277b2-2 (a), R-C7.
# Kills M2 (a twin with no plain row in the list gets time 0, so it is never too young or after the snapshot).
expect {
	t1 = 1791540000
	list = [row(x_safe, t1 + 10)]
	see = |now, min_age, snapshot| Nightlies.visible({ list, now, min_age, snapshot, keep: [], exclude: [] }).map(|r| r.id)
	young = see(t1 + 10 + 172799, 172800, Err(None))
	old = see(t1 + 10 + 172800, 172800, Err(None))
	before_snap = see(t1 + 999999, 0, Ok(t1 + 9))
	young == [] and old == [x_safe] and before_snap == []
}

# Kills M3 (the plain row is found by the exact id only): the plain row has the month-name tag form.
expect {
	t1 = 1791540000
	list = [row(x_month, t1), row(x_safe, t1 + 10)]
	see = |now, min_age, snapshot| Nightlies.visible({ list, now, min_age, snapshot, keep: [], exclude: [] }).map(|r| r.id)
	edge = see(t1 + 172800, 172800, Err(None))
	one_before = see(t1 + 172799, 172800, Err(None))
	edge == [x_month, x_safe] and one_before == []
}
