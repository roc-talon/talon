import lib.Db
import lib.Epochs
import lib.Gc
import lib.Manage
import lib.Matrix
import lib.ProbeShare
import lib.Publish

SafeEvidenceTest :: [].{}

# Slice 277c (docs/slices/277-safe-twins.md, section 9e): the `-safe` twins in the evidence, share, publish, GC and the output of `roc list`. A18 to A21.
# Rules: R-IK9 R-EF1 R-EF3 R-EP2 R-EP3 R-EP6 R-AP83 R-SH3 R-PB6 R-PUB3 R-AP71 R-GC5 R-CC10 R-LY1 R-OUT2 R-OUT4 R-TF2 U4 Q663 Q667 Q277-14 Q277-16.
# This module uses only functions that exist today, so it compiles. Its rows are green (guards: the lines stay apart) or red by value (GC, share, `roc list`).
# The rows that need a new function or a new field are in `SafeEvidenceNewTest` (tests/unit/l0-16.roc).
# The expected value of each row is the design text or the slice file text, not the code. A wrong row prints its label with `dbg`.

c1 = "nightly-2026-10-01-aaaaaaa"

c2 = "nightly-2026-10-03-ccccccc"

c3 = "nightly-2026-10-05-eeeeeee"

c1s = "nightly-2026-10-01-aaaaaaa-safe"

c2s = "nightly-2026-10-03-ccccccc-safe"

c3s = "nightly-2026-10-05-eeeeeee-safe"

day_s = 86400

# A twin is published about 10 s after its plain (F1).
rel = |id, secs| { id, published_at: 1790812800 + secs, asset: Err(NoAsset) }

# D with both lines. The order of D is the order of the caller (R-NS1).
domain = [rel(c1, 0), rel(c2, 2 * day_s), rel(c3, 4 * day_s), rel(c1s, 10), rel(c2s, 2 * day_s + 10), rel(c3s, 4 * day_s + 10)]

row = |hash, nightly, target, source, result| { hash, nightly, target, source, result, error_digest: Err(None) }

run = |hash, target, source, result, from, to| { hash, target, source, result, error_digest: Err(None), from, to }

lfact = |hash, nightly, outcome| { hash, nightly, target: "any", outcome, modules: [], closure: "" }

ep = |from, to| { target: "any", from, to }

# A18, U4, R-AP17, R-AP83, R-IK9: a run of the answer covers the releases of ITS line. A run on the plain line gives no row on a twin and the reverse, also when the twin lies between the ends in D.
expect {
	ids = |runs| Matrix.rows({ runs, nearest: [], domain }).map(|r| r.nightly)
	plain_run = ids([run("H1", "any", Bot, Pass, c1, c3)])
	twin_run = ids([run("H1", "any", Bot, Fail, c1s, c3s)])
	one_twin = ids([run("H1", "any", Bot, Fail, c2s, c2s)])
	one_plain = ids([run("H1", "any", Bot, Pass, c2, c2)])
	rows = [
		(plain_run, [c1, c2, c3], "a plain run: the 3 plain releases"),
		(twin_run, [c1s, c2s, c3s], "a twin run: the 3 twins"),
		(one_twin, [c2s], "a run of one twin"),
		(one_plain, [c2], "a run of one plain release"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A18, U4, R-EF1 (rank 1 wins over rank 2), R-CV1: a local fact on X is not a fact on X-safe, and the reverse. The key of a fact is its compiler; X and X-safe are 2 keys.
expect {
	of_plain = Matrix.real({ local: [lfact("H1", c2, Pass)], rows: [row("H1", c2s, "any", Bot, Fail)] })
	of_twin = Matrix.real({ local: [lfact("H1", c2s, Pass)], rows: [row("H1", c2, "any", Bot, Fail)] })
	keys = |facts| facts.map(|f| (f.nightly, f.outcome))
	dbg of_plain
	dbg of_twin
	keys(of_plain) == [(c2, Pass), (c2s, Fail)] and keys(of_twin) == [(c2s, Pass), (c2, Fail)]
}

# A18, U4, R-EP2, R-EP3, R-EP4: an epoch of the answer holds the releases of D in ITS line. A twin between the ends of a plain epoch is not in it: it is an epoch of its own (R-EP4). The reverse holds too.
# No interval joins 2 lines.
expect {
	plain_epoch = Matrix.intervals({ domain, epochs: [ep(c1, c3)], facts: [] })
	both = Matrix.intervals({ domain, epochs: [ep(c1, c3), ep(c1s, c3s)], facts: [] })
	mixed_d = [rel(c1, 0), rel(c2s, 2 * day_s + 10), rel(c3, 4 * day_s)]
	between = Matrix.intervals({ domain: mixed_d, epochs: [ep(c1, c3)], facts: [] })
	iv = |from, to| { from, to }
	rows = [
		(plain_epoch, [iv(c1, c3), iv(c1s, c1s), iv(c2s, c2s), iv(c3s, c3s)], "a plain epoch, the twins are their own"),
		(both, [iv(c1, c3), iv(c1s, c3s)], "an epoch of each line"),
		(between, [iv(c1, c1), iv(c2s, c2s), iv(c3, c3)], "a twin between 2 plain releases ends the epoch of the plain line"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A18, U4, R-EP6 (a) and (b), Q648: an inferred fact never has a source on the other line. The twin c2s lies between 2 passes of the plain line and in the same epoch of the answer: no inferred fact.
# The reverse: the plain c2 between 2 passes of the twin line. A twin line with its own 2 passes infers inside its line.
expect {
	d = [rel(c1, 0), rel(c2s, 2 * day_s + 10), rel(c3, 4 * day_s)]
	plain_sides = Epochs.infer({ domain: d, epochs: [{ from: c1, to: c3 }], facts: [lfact("H1", c1, Pass), lfact("H1", c3, Pass)] })
	d2 = [rel(c1s, 10), rel(c2, 2 * day_s), rel(c3s, 4 * day_s + 10)]
	twin_sides = Epochs.infer({ domain: d2, epochs: [{ from: c1s, to: c3s }], facts: [lfact("H1", c1s, Pass), lfact("H1", c3s, Pass)] })
	d3 = [rel(c1s, 10), rel(c2s, 2 * day_s + 10), rel(c3s, 4 * day_s + 10)]
	in_line = Epochs.infer({ domain: d3, epochs: [{ from: c1s, to: c3s }], facts: [lfact("H1", c1s, Pass), lfact("H1", c3s, Pass)] })
	dbg plain_sides
	dbg twin_sides
	dbg in_line
	plain_sides == [] and twin_sides == [] and in_line.map(|i| (i.nightly, i.outcome, i.from)) == [(c2s, Pass, [c1s, c3s])]
}

# A20, Q277-14 (a), R-GC5, R-CC10: a twin is kept when its plain id is kept: the global default (Keep(Default)) or a pin of a live project (Keep(Pinned)), whatever the age of the twin, and whatever the setting is now.
# A twin that nothing keeps goes (Remove), by its own `.last-use` as a nightly (R-GC9): used in the last day, used in the age, older.
expect {
	now = 100000000.U64
	age = 2592000.U64
	old = Ok(now - 40 * day_s)
	row_of = |id, last_use, is_default| { id, kind: Nightly, installed_at: Err(Unknown), last_use, is_default }
	header = |pin| "app [main!] {\n\tpf: platform \"https://github.com/acme/pf/releases/download/0.1.0/895yiekWBru1NBsyGpzBzHzqjLdBGbe5MkhtZ4325wWw.tar.zst\",\n\troc: \"${pin}\",\n}\n\nmain! = |_args| Ok({})\n"
	pa = { path: "/p/a/main.roc", text: Ok(header(c2)) }
	pb = { path: "/p/b/main.roc", text: Ok(header("nightly-2026-October-05-eeeeeee")) }
	rows = [
		row_of(c1, old, Bool.True),
		row_of(c1s, old, Bool.False),
		row_of(c2s, old, Bool.False),
		row_of(c3s, old, Bool.False),
		row_of("nightly-2026-10-07-0a0a0a0-safe", old, Bool.False),
		row_of("nightly-2026-10-08-0b0b0b0-safe", Ok(now - 10 * day_s), Bool.False),
		row_of("nightly-2026-10-09-0c0c0c0-safe", Ok(now - 3600), Bool.False),
		row_of("nightly-2026-10-09-0d0d0d0", old, Bool.False),
		row_of("nightly-2026-10-02-0e0e0e0-safe", Err(Unknown), Bool.False),
	]
	got = Gc.toolchains({ rows, projects: [pa, pb], now, age }).map(|c| (c.id, c.verdict))
	want = [
		(c1, Keep(Default)),
		(c1s, Keep(Default)),
		(c2s, Keep(Pinned)),
		(c3s, Keep(Pinned)),
		("nightly-2026-10-07-0a0a0a0-safe", Remove),
		("nightly-2026-10-08-0b0b0b0-safe", Keep(Used)),
		("nightly-2026-10-09-0c0c0c0-safe", Keep(LastDay)),
		("nightly-2026-10-09-0d0d0d0", Remove),
		("nightly-2026-10-02-0e0e0e0-safe", Keep(NoTime)),
	]
	dbg got
	got == want
}

# A20, Q277-14 (a), Slice 243 (R-CH17): the ids of `pinned` (the `[toolchain] roc = "=<id>"` pins of the live projects) keep the twin of the pinned plain id too.
expect {
	now = 100000000.U64
	age = 2592000.U64
	old = Ok(now - 40 * day_s)
	row_of = |id| { id, kind: Nightly, installed_at: Err(Unknown), last_use: old, is_default: Bool.False }
	got = Gc.toolchains({ rows: [row_of(c2s), row_of(c3s)], projects: [], now, age, pinned: [c2] }).map(|c| (c.id, c.verdict))
	dbg got
	got == [(c2s, Keep(Pinned)), (c3s, Remove)]
}

# A21, R-LY1, R-OUT2: the row of `roc list` for a twin. The kind word in the table is `nightly-safe` (proposal, slice file section 5). The default star stays on the plain row only: a twin is never the default (Q277-8 (a)).
expect {
	read = |when| Ok("{\"format\":1,\"installed_at\":\"${when}\"}")
	found = [
		{ id: c1, meta: read("2026-10-20T12:00:00Z"), last_use: Err(NotFound) },
		{ id: c1s, meta: read("2026-10-20T12:30:00Z"), last_use: Ok("2026-10-22T08:30:00Z\n") },
	]
	rows = Manage.rows({ found, default: Ok(c1) })
	shown = Manage.ls_report({ rows, origins: [], default: Ok(c1) })
	dbg shown
	shown.stdout
		== [
			"  ID                               KIND          INSTALLED   LAST USE\n",
			"* ${c1}       nightly       2026-10-20  -\n",
			"  ${c1s}  nightly-safe  2026-10-20  2026-10-22\n",
		]
		and shown.stderr == []
		and rows.map(|r| r.is_default) == [Bool.True, Bool.False]
}

# A21, R-TF2, R-OUT4 (proposal): `roc list --json`. The `kind` stays `nightly` (R-TF2: no new enum word) and the row of a twin has the new member `twin_of`, the plain id, after `default`. A plain row has no such member.
expect {
	a = { id: c1, kind: Nightly, installed_at: Ok(1792497600), last_use: Err(Unknown), is_default: Bool.True }
	t = { id: c1s, kind: Nightly, installed_at: Ok(1792499400), last_use: Ok(1792657800), is_default: Bool.False }
	shown = Manage.ls_data({ rows: [a, t], origins: [], default: Ok(c1) }).render()
	want = "{\"default\":\"${c1}\",\"compilers\":[{\"id\":\"${c1}\",\"kind\":\"nightly\",\"installed_at\":\"2026-10-20T12:00:00Z\",\"last_use\":null,\"default\":true},{\"id\":\"${c1s}\",\"kind\":\"nightly\",\"installed_at\":\"2026-10-20T12:30:00Z\",\"last_use\":\"2026-10-22T08:30:00Z\",\"default\":false,\"twin_of\":\"${c1}\"}]}"
	dbg shown
	shown == want
}

# --- Share (A19, Q277-16 (b), R-SH3 filter 3, R-PB6) ---

version = "0.9.0"

at = "2026-11-03T10:00:00Z"

art = |hash| { hash, kind: Package, exposed: [], platform_hash: Err(None), roc_pin: Err(None), size: 10, deps: [], target_names: [] }

answer = |runs| { artifacts: [art("H1")], releases: [], apps: [], epochs: [], runs, nearest: [], hints: [], log_size: 40, unknown: [], checked: [], repos: [] }

fact : Str, Str, Str, Db.Outcome, Str -> Db.Fact
fact = |hash, nightly, target, outcome, closure| { hash, nightly, target, outcome, modules: [], closure }

input = |facts, recorded, answers| { hash: "H1", facts, recorded, answers, headers: [], domain, talon_version: version, queued_at: at }

queued = |nightly, result| { hash: "H1", nightly, target: "any", result, talon_version: version, queued_at: at }

# Q277-16 (b), R-SH3 filter 3, R-CV6: a twin fact is shared when the first-seen row of the twin tag for the host is recorded. That row is made only by a list that has the twin row (U3), so it is the proof that the list of a run had it.
# No recorded row of the twin: the fact stays local (kept back `Compiler`), also when the PLAIN id is recorded. A plain fact is shared as before.
expect {
	facts = [fact("H1", c1, "any", Pass, ""), fact("H1", c2s, "any", Fail, ""), fact("H1", c3s, "any", Pass, "")]
	listed = ProbeShare.rows(input(facts, [c1, c2, c2s, c3], [answer([])]))
	unlisted = ProbeShare.rows(input(facts, [c1, c2, c3], [answer([])]))
	other_form = ProbeShare.rows(input([fact("H1", "nightly-2026-October-03-ccccccc-safe", "any", Pass, "")], [c2s], [answer([])]))
	dbg listed
	dbg unlisted
	dbg other_form
	listed.rows == [queued(c1, Pass), queued(c2s, Fail)]
		and listed.kept_back == [{ nightly: c3s, target: "any", why: Compiler }]
		and unlisted.rows == [queued(c1, Pass)]
		and unlisted.kept_back == [{ nightly: c2s, target: "any", why: Compiler }, { nightly: c3s, target: "any", why: Compiler }]
		and other_form.rows == [queued("nightly-2026-October-03-ccccccc-safe", Pass)]
}

# A18, U4, Q663 (2), R-EF3, R-SH3 filter 5: a bot row on X is no bot row on X-safe, so it does not stop the twin fact. A bot row on X-safe (a twin row of the bot is allowed, Q663 (2)) stops it, as on a plain compiler (kept back `BotRow`).
expect {
	facts = [fact("H1", c2s, "any", Pass, "")]
	recorded = [c2, c2s]
	plain_bot = answer([run("H1", "any", Bot, Pass, c2, c2)])
	twin_bot = answer([run("H1", "any", Bot, Pass, c2s, c2s)])
	a = ProbeShare.rows(input(facts, recorded, [plain_bot]))
	b = ProbeShare.rows(input(facts, recorded, [twin_bot]))
	dbg a
	dbg b
	a.rows == [queued(c2s, Pass)] and b.rows == [] and b.kept_back == [{ nightly: c2s, target: "any", why: BotRow }]
}

# A18, A19, Q667, R-AP16, R-AP83, R-PB6 (3): the one `POST /v1/closure` of `--share` has one window for each line of the facts that can be sent: a window never holds 2 lines. Plain facts only: one window as today (guard).
# The windows of 2 lines are in the one list (Q667). The order of the 2 windows is not fixed (the answer does not depend on it, R-AP83): the test reads them as a set.
expect {
	r = |facts, recorded| ProbeShare.closure_request({ hash: "H1", facts, recorded }).compilers
	all_rec = [c1, c2, c3, c1s, c2s, c3s]
	plain_only = r([fact("H1", c1, "any", Pass, ""), fact("H1", c3, "any", Pass, "")], all_rec)
	twin_only = r([fact("H1", c3s, "any", Pass, ""), fact("H1", c1s, "any", Fail, "")], all_rec)
	both = r([fact("H1", c3, "any", Pass, ""), fact("H1", c1s, "any", Pass, ""), fact("H1", c1, "any", Pass, ""), fact("H1", c3s, "any", Fail, "")], all_rec)
	unlisted_twin = r([fact("H1", c1, "any", Pass, ""), fact("H1", c2s, "any", Pass, "")], [c1])
	only_unlisted = r([fact("H1", c2s, "any", Pass, "")], [c2])
	w_plain = { from: Ok(c1), to: Ok(c3) }
	w_twin = { from: Ok(c1s), to: Ok(c3s) }
	in_set = |got, want| match got {
		Ok(windows) => windows.len() == want.len() and want.all(|w| windows.contains(w))
		Err(None) => want == []
	}
	rows = [
		(in_set(plain_only, [w_plain]), "plain facts: one window"),
		(in_set(twin_only, [w_twin]), "twin facts: one window of the twin line"),
		(in_set(both, [w_plain, w_twin]), "2 lines: 2 windows"),
		(in_set(unlisted_twin, [{ from: Ok(c1), to: Ok(c1) }]), "a twin with no recorded row is no window"),
		(in_set(only_unlisted, []), "no recorded fact: no member"),
	]
	bad = rows.keep_if(|(ok, _)| !ok).map(|(_, label)| label)
	dbg bad
	bad == []
}

# --- Publish (A19, Q277-16, R-PUB3, R-AP71) ---

# Guard, Q277c-3 (b): `Publish.facts` with only the stored facts (no list of the run read) sends the plain nightlies only. A twin fact stays local and is no `facts` row.
# `Publish.skipped` counts it as stored and not sent. The text of the note is as today (it names a compiler that the registry does not take).
expect {
	stored = [fact("H1", c1, "any", Pass, ""), fact("H1", c1s, "any", Pass, ""), fact("H1", c2s, "any", Fail, "")]
	got = Publish.facts({ hash: "H1", stored })
	units = Publish.units({ hash: "H1", stored }).len()
	note = Publish.skipped({ hash: "H1", sent: got.list.len(), stored: units })
	dbg got
	got.list.map(|f| f.nightly) == [c1] and got.warning == Err(None) and units == 3 and note.is_ok()
}
