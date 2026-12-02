import lib.Nightlies

SafeAgeGapTest :: [].{}

# Gap tests of the mutation check of slice 277b2 (proposal for the test agent; to go in tests/unit/SafeAgeTest.roc, same `row`, `x`, `x_safe`).
# Q277-12 (a), Q277b2-2 (a), R-C7: `Nightlies.visible` reads the time of the plain row for a twin, else the own time.

x = "nightly-2026-10-14-38a3029"

x_safe = "nightly-2026-10-14-38a3029-safe"

# the other tag form of the same nightly (R-CV1: equal date and sha)
x_month = "nightly-2026-October-14-38a3029"

row = |id, published_at| { id, published_at, asset: Err(NoAsset) }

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
