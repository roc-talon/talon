import lib.Evidence
import lib.Gc
import lib.Manage
import lib.Matrix
import lib.Publish
import lib.SafeRoc

SafeEvidenceNewTest :: [].{}

# Slice 277c (docs/slices/277-safe-twins.md, section 9e): the `-safe` twins, the rows that need a NEW function or a NEW field. A18, A20, A21.
# Red on purpose: `Matrix.twin_rows`, the field `default` of `Gc.toolchains` and the field `safe` of `Manage.ls_report` do not exist yet. This module has a driver of its own (tests/unit/l0-16.roc),
# so no other unit module is red with it. Signatures: section 9e of the slice file.
# Rules: R-IK9 R-EF1 R-EF3 R-AP83 R-GC5 R-SO24 R-LY4 R-OUT2 U4 Q663 Q667 Q277-9 Q277-14.
# The expected value of each row is the design text or the slice file text, not the code. A wrong row prints its label with `dbg`.

c2 = "nightly-2026-10-03-ccccccc"

c3 = "nightly-2026-10-05-eeeeeee"

c2s = "nightly-2026-10-03-ccccccc-safe"

c3s = "nightly-2026-10-05-eeeeeee-safe"

c2s_month = "nightly-2026-October-03-ccccccc-safe"

day_s = 86400

row = |hash, nightly, target, source, result| { hash, nightly, target, source, result, error_digest: Err(None) }

lfact = |hash, nightly, outcome| { hash, nightly, target: "any", outcome, modules: [], closure: "" }

# A18, Q663 part 5, Q667, R-AP83: the answer of ONE closure request with the windows `[twin, plain]` of a held twin (277b, `ClosureRequest`). The decision for the twin uses its own rows where it has some, else the rows of its plain compiler.
# `Matrix.twin_rows({ held, rows })` gives the rows as they are, then one copy of each row of the plain id of `held` (the other tag form too, R-CV1) with `nightly` = `held`, for each key (`hash`, `target`) that has no row on `held`.
# The copies come after the rows, in the order of the rows. Nothing else changes: a row of another compiler is not copied, a row of `held` is not changed. `held` that is no twin (a plain id, a release, a local build): the rows as they are.
# Q277c-1 (a) (the user): the key is (`hash`, `target`). Not tested: free windows of `upgrade` (the domain has no twin rows, slice 278).
expect {
	tr = |held, rows| Matrix.twin_rows({ held, rows })
	plain = row("H1", c2, "any", Bot, Pass)
	plain_copy = row("H1", c2s, "any", Bot, Pass)
	own = row("H1", c2s, "any", Bot, Fail)
	rows = [
		(tr(c2s, [plain]), [plain, plain_copy], "the twin has no row: the plain row counts for it"),
		(tr(c2s, [plain, own]), [plain, own], "the twin has its own row: no copy"),
		(tr(c2s, [own]), [own], "only the twin row"),
		(tr(c2s, []), [], "no row"),
		(tr(c2s, [row("H1", c3, "any", Bot, Pass)]), [row("H1", c3, "any", Bot, Pass)], "a row of another compiler is not copied"),
		(tr(c2, [plain]), [plain], "held is a plain nightly: unchanged"),
		(tr("0.1.0", [plain]), [plain], "held is a release: unchanged"),
		(tr("link-dev", [plain]), [plain], "held is a local build: unchanged"),
		(tr(c2s_month, [plain]), [plain, row("H1", c2s_month, "any", Bot, Pass)], "held in the other tag form: the copy has the id of held"),
		(tr(c2s, [row("H1", "nightly-2026-October-03-ccccccc", "any", Bot, Pass)]), [row("H1", "nightly-2026-October-03-ccccccc", "any", Bot, Pass), plain_copy], "the plain row in the other tag form"),
		(tr(c2s, [plain, row("H1", c2, "any", Author, Fail)]), [plain, row("H1", c2, "any", Author, Fail), plain_copy, row("H1", c2s, "any", Author, Fail)], "a bot and an author row: both copied, in order"),
		(tr(c2s, [row("H1", c2, "linux_x86_64", Bot, Pass), own]), [row("H1", c2, "linux_x86_64", Bot, Pass), own, row("H1", c2s, "linux_x86_64", Bot, Pass)], "a row of a host target of the plain id, the twin has a unit row only"),
		# Q277c-1 (a): per (hash, target). The twin has a row for (H1, any). The plain rows of (H1, linux) and of (H2, any) are copied ((b) per hash would copy only H2, (c) per answer none).
		(tr(c2s, [row("H1", c2, "any", Bot, Pass), row("H1", c2, "linux_x86_64", Bot, Pass), row("H2", c2, "any", Bot, Fail), own]), [row("H1", c2, "any", Bot, Pass), row("H1", c2, "linux_x86_64", Bot, Pass), row("H2", c2, "any", Bot, Fail), own, row("H1", c2s, "linux_x86_64", Bot, Pass), row("H2", c2s, "any", Bot, Fail)], "per (hash, target): the twin row of one key does not hide the plain rows of the other keys"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A18, U4, Q663 part 5, R-EF1 (rank 1 wins), R-EF3 (a `bot` row wins): the facts of the copies. A plain bot row for the key gives a registry fact on the twin; a local fact of the twin wins over it; the local plain fallback is `Matrix.twin_local` (Q277c-2 b), below. The order of a twin row of rank 2 against a plain fact of rank 1 is Q277c-5 (a), tested below.
# The bot row wins over the author row of the same key (R-EF3), also after the copy.
expect {
	copied = Matrix.twin_rows({ held: c2s, rows: [row("H1", c2, "any", Author, Pass), row("H1", c2, "any", Bot, Fail)] })
	reg = Matrix.real({ local: [], rows: copied })
	of_twin = |facts| facts.keep_if(|f| f.nightly == c2s).map(|f| f.outcome)
	local_twin = Matrix.real({ local: [lfact("H1", c2s, Pass)], rows: copied })
	dbg reg
	dbg local_twin
	of_twin(reg) == [Fail] and of_twin(local_twin) == [Pass]
}

# A20, Q277-14 (a), R-SO24 case 4, Q277-9 (a), Q277b-4 (a): an install for a run under the setting writes `default-roc = <plain id>`, and the plain id is NOT installed: only its twin is. GC must keep that twin: the default id is an input of `Gc.toolchains`
# (the optional field `default`, the `default-roc` of `config.toml` as `Try(Str, [Unset])`, as `Manage.rows` has it). The twin of the default is `Keep(Default)` whatever its age, also when the plain row is not in `rows` and in the other tag form.
# No default, or another default: the twin goes by its age as a nightly (R-GC5). The field is optional: a call with no `default` is as before.
expect {
	now = 100000000.U64
	age = 2592000.U64
	old = Ok(now - 40 * day_s)
	one = { id: c2s, kind: Nightly, installed_at: Err(Unknown), last_use: old, is_default: Bool.False }
	verdict = |default| Gc.toolchains({ rows: [one], projects: [], now, age, default }).map(|c| c.verdict)
	rows = [
		(verdict(Ok(c2)), [Keep(Default)], "the default is the plain id, not installed"),
		(verdict(Ok("nightly-2026-October-03-ccccccc")), [Keep(Default)], "the default in the other tag form"),
		(verdict(Err(Unset)), [Remove], "no default"),
		(verdict(Ok(c3)), [Remove], "another default"),
		(verdict(Ok(c3s)), [Remove], "a default that is another twin (default-roc is never a twin, Q277-8 (a); an older value is no keep)"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A21, R-LY4, R-OUT2 (proposal, slice file section 5): `roc list` with the setting on prints one line before the table: `safe-roc = true (<source>): runs use the -safe twin of the selected compiler`.
# `<source>` is `config.toml` for the key and `TALON_SAFE_ROC=1` for the environment (as the no-twin text of `SafeRoc.no_twin`). The field `safe` of `Manage.ls_report` is optional: the setting off, the setting `Default` and a call with no field print no line.
expect {
	a = { id: c2, kind: Nightly, installed_at: Ok(1792497600), last_use: Err(Unknown), is_default: Bool.True }
	table = Manage.ls_report({ rows: [a], origins: [], default: Ok(c2) }).stdout
	shown = |safe| Manage.ls_report({ rows: [a], origins: [], default: Ok(c2), safe }).stdout
	line = |source| "safe-roc = true (${source}): runs use the -safe twin of the selected compiler\n"
	on_config = shown({ on: Bool.True, source: Config })
	on_env = shown({ on: Bool.True, source: Env })
	off_env = shown({ on: Bool.False, source: Env })
	off_default = shown({ on: Bool.False, source: Default })
	dbg on_config
	on_config == [line("config.toml")].concat(table) and on_env == [line("TALON_SAFE_ROC=1")].concat(table) and off_env == table and off_default == table
}

# Q277-4 (b), A23, gap 3 of 277b2: a `tln` command that holds a local build or a user-channel build under the setting prints the note `<id> has no -safe build; it runs as it is (safe-roc = true)` (the proxy prints none).
# `SafeRoc.held` is the step of the commands (Q277-6 (a)), and today it drops the note that `SafeRoc.map` makes. The result gets a third member `note : Try(Str, [None])`: the text for a local or user-channel build that is mapped (ranks 3 to 7), else `Err(None)`.
# Q277c-4 (a) (the user): the note is for the commands that hold and run the selected compiler (verify, probe, update, add, x, run). A local build named by `ROC_TOOLCHAIN` gets the note too (the setting does not protect it); a plain nightly named by `ROC_TOOLCHAIN` is not mapped (Q277-2 b) and has no note (Q277c-6). The setting off: no note. A plain nightly is mapped to its twin and has no note.
expect {
	x = "nightly-2026-10-14-38a3029"
	run = |on, id, from| SafeRoc.held({ on, source: Config, host: "linux_x86_64", id, from })
	text = |id| "${id} has no -safe build; it runs as it is (safe-roc = true)"
	kept = |id| Ok({ id, mapped: Err(None), note: Ok(text(id)) })
	user = "nightly-reify-2026-11-03-1708298"
	rows = [
		("link build, default", run(Bool.True, "link-mine", Default), kept("link-mine")),
		("git build, default", run(Bool.True, "git-5a5a5a5a", Default), kept("git-5a5a5a5a")),
		("copy build, path", run(Bool.True, "copy-mine", Path), kept("copy-mine")),
		("user-channel build, pin", run(Bool.True, user, Pin), kept(user)),
		("link build, ROC_TOOLCHAIN (Q277c-4 a, Q277c-6)", run(Bool.True, "link-mine", Env), kept("link-mine")),
		("a plain nightly, ROC_TOOLCHAIN: named, no twin, no note", run(Bool.True, x, Env), Ok({ id: x, mapped: Err(None), note: Err(None) })),
		("link build, the setting off", run(Bool.False, "link-mine", Default), Ok({ id: "link-mine", mapped: Err(None), note: Err(None) })),
		("a plain nightly: its twin, no note", run(Bool.True, x, Pin), Ok({ id: "${x}-safe", mapped: Ok("the roc: entry of the header"), note: Err(None) })),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A18, Q277c-2 (b) (the user), Q277c-1 (a), U4: a local plain fact (rank 1, `compat.db`) also counts for the held twin when the twin has none. `Matrix.twin_local({ held, local, rows })` gives `local` as it is, then one copy of each plain fact of `held`
# (the plain id of `held`, either tag form) with `nightly` = `held`, for each key (`hash`, `target`) that has no fact on `held`, in the order of `local`. A build fact keeps its `closure`. The copies are a decision input only: they are never written to `compat.db`.
# `rows` are the registry rows of the answer: a key that has a row on `held` there gets no copy (Q277c-5 (a), the user: the twin's own evidence first at any rank, then plain local, then plain registry). `held` that is no twin, a fact of another compiler: as they are.
expect {
	tl = |held, local| Matrix.twin_local({ held, local, rows: [] })
	build = |hash, nightly, outcome| { hash, nightly, target: "linux_x86_64", outcome, modules: [], closure: "abc" }
	rows = [
		(tl(c2s, [lfact("H1", c2, Pass)]), [lfact("H1", c2, Pass), lfact("H1", c2s, Pass)], "the twin has no fact: the plain fact counts"),
		(tl(c2s, [lfact("H1", c2, Pass), lfact("H1", c2s, Fail)]), [lfact("H1", c2, Pass), lfact("H1", c2s, Fail)], "the twin has its own fact: no copy"),
		(tl(c2s, [lfact("H1", c2, Pass), lfact("H2", c2, Fail), lfact("H1", c2s, Fail)]), [lfact("H1", c2, Pass), lfact("H2", c2, Fail), lfact("H1", c2s, Fail), lfact("H2", c2s, Fail)], "per (hash, target): the twin fact of H1 does not hide H2"),
		(tl(c2s, [build("H1", c2, Pass)]), [build("H1", c2, Pass), build("H1", c2s, Pass)], "a build fact: the copy keeps the closure"),
		(tl(c2s, [lfact("H1", c3, Pass)]), [lfact("H1", c3, Pass)], "a fact of another compiler is not copied"),
		(tl(c2, [lfact("H1", c2, Pass)]), [lfact("H1", c2, Pass)], "held is a plain nightly: unchanged"),
		(tl("link-dev", [lfact("H1", c2, Pass)]), [lfact("H1", c2, Pass)], "held is a local build: unchanged"),
		(tl(c2s_month, [lfact("H1", c2, Pass)]), [lfact("H1", c2, Pass), lfact("H1", c2s_month, Pass)], "held in the other tag form"),
		(tl(c2s, []), [], "no fact"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A19, Q277c-3 (b) (the user, not the recommendation), Q277-16 (b), R-PUB3, R-AP71, Q663 (1): `tln publish` reads `GET /v1/toolchains` and sends the twin facts that the list has. `Publish.facts` gets the optional field `listed`, the tags of the registry list of the run (twin or plain).
# A twin fact goes when its id is in `listed` (`PinOrder.same_id`: either tag form). A twin fact that the list does not have stays local. With no `listed` (no list read): no twin fact goes. A plain nightly fact goes as before whatever `listed` is. The order is the text order of the nightly (a prefix first: X before X-safe).
expect {
	fact = |nightly, outcome| { hash: "H1", nightly, target: "any", outcome, modules: [], closure: "" }
	stored = [fact(c3s, Fail), fact(c2s, Pass), fact(c2, Pass)]
	sent = |listed| Publish.facts({ hash: "H1", stored, listed }).list.map(|f| f.nightly)
	none = Publish.facts({ hash: "H1", stored }).list.map(|f| f.nightly)
	rows = [
		(sent([c2s]), [c2, c2s], "one twin listed"),
		(sent([c2s, c3s]), [c2, c2s, c3s], "both twins listed"),
		(sent([]), [c2], "a list with no twin row"),
		(sent([c2, c3]), [c2], "the plain rows of the list are not twin rows"),
		(sent(["nightly-2026-October-03-ccccccc-safe"]), [c2, c2s], "the other tag form of the listed twin"),
		(none, [c2], "no list: no twin fact"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# A19, Q277c-3 (b), TW24 proposal: the text about the facts that stay local. `Publish.skipped` gets the optional field `unlisted`, the number of stored twin facts that the list does not have. With `unlisted` 0 or left out: the text of the L2 case `publish/rl1-release-fact`. Slice 269d3 (B10, B12, TW24 proposal): a release goes (RQ16 (b)), so the text no longer names `a release`; it names `a prerelease` (R-OUT2).
# With `unlisted` above 0 the list of reasons ends with `, or a -safe build that the registry list does not have`.
expect {
	why = "a compiler that the registry does not take: a prerelease, a link, git or copy build, a user channel build, or a -safe build that the registry list does not have."
	old = "a compiler that the registry does not take: a prerelease, a link, git or copy build, or a user channel build."
	some = Publish.skipped({ hash: "H1", sent: 2, stored: 4, unlisted: 1 })
	none = Publish.skipped({ hash: "H1", sent: 0, stored: 3, unlisted: 3 })
	zero = Publish.skipped({ hash: "H1", sent: 2, stored: 4, unlisted: 0 })
	left = Publish.skipped({ hash: "H1", sent: 2, stored: 4 })
	dbg some
	some == Ok({ kind: Note, text: "2 of 4 facts for H1 were sent. The other 2 are on ${why}" })
		and none == Ok({ kind: Warning, text: "none of the 3 facts for H1 was sent. They are on ${why}" })
		and zero == Ok({ kind: Note, text: "2 of 4 facts for H1 were sent. The other 2 are on ${old}" })
		and left == zero
}

# Q277c-5 (a) (the user): the twin's own evidence first at any rank, then the plain fallbacks (plain local fact, then plain registry row). A twin registry row beats a plain LOCAL fact; a plain local fact beats a plain registry row (R-EF1: rank 1 before rank 2).
# The facts are `Matrix.real({ local: Matrix.twin_local({ held, local, rows }), rows: Matrix.twin_rows({ held, rows }) })`.
expect {
	held = c2s
	decide = |local, rows| Matrix.real({ local: Matrix.twin_local({ held, local, rows }), rows: Matrix.twin_rows({ held, rows }) }).keep_if(|f| f.nightly == held).map(|f| f.outcome)
	rows = [
		(decide([lfact("H1", c2, Pass)], [row("H1", c2s, "any", Bot, Fail)]), [Fail], "a twin registry row beats a plain local fact"),
		(decide([lfact("H1", c2, Pass)], [row("H1", c2, "any", Bot, Fail)]), [Pass], "a plain local fact beats a plain registry row"),
		(decide([lfact("H1", c2s, Pass)], [row("H1", c2s, "any", Bot, Fail)]), [Pass], "a twin local fact beats a twin registry row"),
		(decide([lfact("H1", c2s, Pass), lfact("H1", c2, Fail)], [row("H1", c2, "any", Bot, Fail)]), [Pass], "a twin local fact beats both plain fallbacks"),
		(decide([], [row("H1", c2, "any", Bot, Fail)]), [Fail], "only a plain registry row"),
		(decide([lfact("H1", c2, Pass)], []), [Pass], "only a plain local fact"),
	]
	bad = rows.keep_if(|(got, want, _)| got != want).map(|(got, want, label)| (label, got, want))
	dbg bad
	bad == []
}

# Mutation gap tests (research/slice-277c-revert/RESULT.md, 17 mutants, 13 killed). Rules: A18 U4 R-EF1 R-AP83 R-OUT2 Q277c-1 (a) Q277c-5 (a) Q663 (5).
tfact = |hash, nightly, target, outcome| { hash, nightly, target, outcome, modules: [], closure: "" }

rel = |id, secs| { id, published_at: 1790812800 + secs, asset: Err(NoAsset) }

# G1 (mutant M2, `Facts.twin_local`: per hash only). Q277c-1 (a): the key is (hash, target). A local fact of the twin for (H1, linux) does not hide the plain local fact of (H1, any). The 9 rows of `SafeEvidenceNewTest` use the target `any` for all
# the facts but one build row, so a per-hash fallback is not seen.
expect {
	tl = |local, rows| Matrix.twin_local({ held: c2s, local, rows })
	got_local = tl([tfact("H1", c2, "any", Pass), tfact("H1", c2s, "linux_x86_64", Fail)], [])
	want_local = [tfact("H1", c2, "any", Pass), tfact("H1", c2s, "linux_x86_64", Fail), tfact("H1", c2s, "any", Pass)]
	# the same with a registry row of the twin for (H1, linux_x86_64): `own` is per (hash, target) too
	got_rows = tl([tfact("H1", c2, "any", Pass)], [{ hash: "H1", nightly: c2s, target: "linux_x86_64", source: Bot, result: Fail, error_digest: Err(None) }])
	want_rows = [tfact("H1", c2, "any", Pass), tfact("H1", c2s, "any", Pass)]
	dbg (got_local, got_rows)
	got_local == want_local and got_rows == want_rows
}

# G2 (mutant M6, `Matrix.rank2`: a twin key takes no plain rows). The decision of a held twin in the ladder: the answer has a run of the PLAIN id only, the key is on the twin, `domain` is the twin only (`Ladder.known_facts!`).
# The twin gets a rank 2 fact from the plain row (Q663 part 5). No test calls `Matrix.rank2`; `twin_rows` is tested alone.
expect {
	answer = { artifacts: [], releases: [], apps: [], epochs: [], runs: [{ hash: "H1", target: "any", source: Bot, result: Pass, error_digest: Err(None), from: c2, to: c2 }], nearest: [], hints: [], log_size: 1, unknown: [], checked: [], repos: [] }
	key = { hash: "H1", nightly: c2s, target: "any" }
	got = Matrix.rank2({ answer, domain: [rel(c2s, 0)], local: [], keys: [key] })
	plain_key = Matrix.rank2({ answer, domain: [rel(c2, 0)], local: [], keys: [{ hash: "H1", nightly: c2, target: "any" }] })
	dbg (got.facts, plain_key.facts)
	got.facts == [tfact("H1", c2s, "any", Pass)] and plain_key.facts == [tfact("H1", c2, "any", Pass)]
}

# G3 (mutant M16, `Evidence.safe_line`: the Env text). `TALON_SAFE_ROC=1` names the environment in place of `safe-roc = true in config.toml`. The L2 case `evidence/sf32-why-twin` runs with the setting in config.toml and with `TALON_SAFE_ROC=0` only.
expect {
	env = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Env })
	config = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Config })
	dflt = Evidence.safe_line({ twin: c2s, plain: c2, source: "the global default", from: Default })
	env == "roc: ${c2s}, the -safe twin of ${c2} (the global default); TALON_SAFE_ROC=1"
		and config == "roc: ${c2s}, the -safe twin of ${c2} (the global default); safe-roc = true in config.toml"
		and dflt == config
}
