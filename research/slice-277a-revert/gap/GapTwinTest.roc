import lib.Pin

GapTwinTest :: [].{}

# Gap tests of the survivors of the slice 277a mutation check (research/slice-277a-revert). Move into tests/unit/SafeTwinTest.roc after the human review.

# G2 (M2, Q277a-2 (a), R-NS1): 2 twins of the same day are ordered by the `published_at` of their rows, and the rows of a twin list are keyed by the twin id. The sha texts say the reverse order,
# so a `Pin.order` that does not read the twin rows as the times of the plain ids gives `Before`.
expect {
	a = "nightly-2026-10-14-1111111-safe"
	b = "nightly-2026-10-14-2222222-safe"
	times = [{ id: a, published_at: 2000 }, { id: b, published_at: 1000 }]
	got = [Pin.order({ a, b, times }), Pin.order({ a: b, b: a, times })]
	dbg got
	got == [After, Before]
}

# G3 (M3, U6, R-NS5): `*` never admits a twin (a twin is a named choice). A plain nightly is admitted.
expect {
	n1 = "nightly-2026-10-14-38a3029"
	got = [Pin.admits({ req: Any, id: "${n1}-safe", times: [] }), Pin.admits({ req: Any, id: n1, times: [] })]
	dbg got
	got == [Bool.False, Bool.True]
}
