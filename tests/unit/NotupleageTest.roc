import lib.Fail
import lib.Ident
import lib.NoTupleAge
import lib.Oracle

NotupleageTest :: [].{}

# Slice 328 (Design Q733, Resolution R-C17 to R-C21, R-LF4, CLI R-EC10, R-J5). A `no_tuple` failure of the step, when `min-release-age` hid a release of a slot: the function `NoTupleAge.explain` (a proposal of the
# test agent, the code agent may dispute the name and the place) takes the input of the failed step, the command, and the `Fail` of the step. It runs the search again with the age off (the same facts, the same
# ranges, the same snapshot, the same held values, R-C17), and gives the `Fail` with the lines of R-C18, the fix block of R-C20, and the details of R-C21. The kind stays `no_tuple` (exit code 10). With no
# hidden release the `Fail` is returned as it is. The texts and the fields are a proposal (TW24).
# Slice 343 (Design Q744, R-C18 case 1a and 1b, R-C21 `probed`): `explain` takes one more field, `verdicts : { compiler : Try(Str, [None]), checks : List(Db.Fact) }` (a proposal of the test agent: the compiler of the
# tuple and the rows of `compat.db`), and each hidden compiler of the caller has one more field, `probed : Bool`. With these the line of case 1 says `fits` (1a) or `should fit (not probed)` (1b).
#
# The world: `now` is 2026-10-15 12:00 UTC. `min-release-age` is 2d (172800 s) unless a row says else. json is `someone/roc-json`, the platform is `roc-lang/basic-cli`.

now : U64
now = 1792065600

hour : U64
hour = 3600

day : U64
day = 86400

h_a = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

h_c = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

json_url = |version| "https://github.com/someone/roc-json/releases/download/${version}/${h_a}.tar.zst"

pf_url = |version| "https://github.com/roc-lang/basic-cli/releases/download/${version}/${h_c}.tar.zst"

## A candidate that was published `hours` hours before `now`.
cand = |url, hours| match Ident.of_url(url) {
	Ok(ident) => { url, ident, tag: ident.version, published_at: now - hours * hour, size: 1 }
	Err(_) => crash "bad test URL"
}

new_json = |ranges, candidates| { id: "json", is_platform: Bool.False, ranges, current: Err(None), hold: Free, named: Err(None), candidates, files: [] }

old_json = |current, candidates| { id: "json", is_platform: Bool.False, ranges: ["^2"], current: Ok(json_url(current)), hold: Free, named: Err(None), candidates, files: [] }

held_pf = { id: "pf", is_platform: Bool.True, ranges: [], current: Ok(pf_url("0.25.0")), hold: Held, named: Err(None), candidates: [], files: [] }

json_fact = |version, names| { url: json_url(version), release: { kind: Package, pf: names, deps: [] } }

pf_fact = |version| { url: pf_url(version), release: { kind: Platform, pf: Err(None), deps: [] } }

settings_line = "set min-release-age in [resolution] of talon.toml, or in config.toml (R-C7)"

exclude_line = |repo| "add ${repo} to min-release-age-exclude (R-C11)"

input = |slots, facts, min_age, snapshot, exclude, second| { slots, strategy: Highest, now, min_age, exclude, snapshot, facts, unmanaged: [], paths: [], second }

two_days : U64
two_days = 172800

no_snap = Err(None)

## Slice 343 (Design Q744 (1), R-C18 case 1): the probe facts of the run, for the probe verdict of the tuple of the rerun. `compiler` is the compiler of the tuple (the held nightly; `Err(None)` with `--no-check`),
## `checks` are the rows of `compat.db` (real facts, rank 1 of R-EF1). The tuple has a probe verdict when each release of the tuple (the packages and the platform) has a row `pass` on that compiler.
## `all_pass`: each hash of this world (json, the platform) has a `pass` on the held nightly. So the rows of slice 328 keep the word `fits` (case 1a).
held = "nightly-2026-10-14-38a3029"

pass_row = |hash, nightly| { hash, nightly, target: "any", outcome: Pass, modules: [], closure: "" }

all_pass = { compiler: Ok(held), checks: [pass_row(h_a, held), pass_row(h_c, held)] }

## The failure of the step, then the failure after `explain`: the exit code, the message, the details as one line of JSON (`none` for no details).
explained = |step_in, command| explained_with(step_in, command, [])

## The same, with the hidden compilers of the compiler slot (R-C17, Design Q733 (12), (14)): `compilers` are the compilers in the ranges that the age hides (after `min-release-age-exclude` and the snapshot), in the order of the list: the id, `published_at`, and `fits`, the verdict of the caller's search with the age off (`True`: the compiler is in the tuple that it found, case 1; `False`: not checked, case 2).
## Slice 343 (Design Q744): and `probed`, the probe verdict of the tuple that the caller found (`True`: case 1a, `fits`; `False`: case 1b, `should fit (not probed)`, and each row of case 2).
explained_with = |step_in, command, compilers| explained_verdicts(step_in, command, compilers, all_pass)

## The same, with the probe facts `verdicts` of the run (slice 343).
explained_verdicts = |step_in, command, compilers, verdicts| match Oracle.step(step_in) {
	Fail(fail) => {
		out = NoTupleAge.explain({ step: step_in, command, fail, compilers, verdicts })
		details = match out.details {
			Ok(doc) => doc.render()
			Err(NoDetails) => "none"
		}
		(out.kind.code().to_str(), out.message, details)
	}
	_ => ("no failure", "", "")
}

## The step alone, for the comparison "returned as it is".
plain = |step_in| match Oracle.step(step_in) {
	Fail(fail) => {
		details = match fail.details {
			Ok(doc) => doc.render()
			Err(NoDetails) => "none"
		}
		(fail.kind.code().to_str(), fail.message, details)
	}
	_ => ("no failure", "", "")
}

lines = |rows| Str.join_with(rows, "\n")

no_fit = "no tuple works: the releases of json, pf do not fit together (R-C2, R-C3)"

# R-C17 R-C18 R-C20 R-C21 R-C7 Q733 case (1): the ldap3-roc case. The platform is held at 0.25.0. json 2.3.0 is 15 hours old (hidden by the age) and names 0.25.0. json 2.2.0 is old and names 0.24.0, so it conflicts
# with the held platform (R-C3). So the first search finds no tuple. The search with the age off finds (json 2.3.0, pf 0.25.0), and its json release is hidden: one line with `fits`, the time when it is old enough
# (published_at + min-release-age, in UTC, to the minute), the fix block with the command that failed and an exact version, then the 2 settings lines. A new name (`add`, `install`) is named by `owner/repo`.
# The first line stays the line of the step. The kind stays `no_tuple`.
expect {
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	hidden = "{\"id\":\"json\",\"version\":\"2.3.0\",\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":true,\"probed\":true}"
	details = |fix| "{\"hidden_by_age\":[${hidden}],\"min_release_age\":\"2d\",\"fix\":[${fix}]}"
	line = "  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	want = |fix_command| (
		"10",
		lines([no_fit, line, "  fix: ${fix_command}", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}"]),
		details("\"${fix_command}\",\"${settings_line}\",\"${exclude_line("someone/roc-json")}\""),
	)
	add = explained(run, Add) == want("tln add someone/roc-json@2.3.0")
	install = explained(run, Install) == want("tln install someone/roc-json@2.3.0")
	# The step has no change in its own result: the first line is the line of the step.
	first_line = match plain(run) {
		(_, message, _) => message == no_fit
	}
	dbg explained(run, Add)
	add and install and first_line
}

# R-C20 R-C18 R-C21 R-SP24 Q733 (7): the entries that exist are named by their alias (`tln update json@2.3.0`, `tln upgrade json@2.3.0`). json has the header value 2.1.0, which names 0.24.0 and so conflicts with the held
# platform too. The header value is never hidden (R-C9), and it does not make the line (it is not hidden).
expect {
	slots = [old_json("2.1.0", [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720), cand(json_url("2.1.0"), 900)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), json_fact("2.1.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	line = "  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	want = |fix_command| ("10", lines([no_fit, line, "  fix: ${fix_command}", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}"]))
	got = |command| match explained(run, command) {
		(code, message, _) => (code, message)
	}
	got(Update) == want("tln update json@2.3.0") and got(Upgrade) == want("tln upgrade json@2.3.0")
}

# R-C20 R-C18 R-C21 R-SP24 Q733 (7) (9): a hidden release of another slot goes into the same command as one more name: `tln add <X> pf@<version>`, `tln update json@2.3.0 pf@0.26.0`. In the second search the
# platform is movable (R-SP23): it has the current value 0.25.0, and the release 0.26.0 is 3 hours old. json 2.3.0 (15 hours old) names 0.26.0, json 2.2.0 names 0.24.0. The first search (age on) has no tuple.
# The search with the age off moves the platform and finds (json 2.3.0, pf 0.26.0): 2 lines, in the order of the slots, and the 2 repositories in the exclude lines. The new name json has the form `owner/repo` and the platform entry
# has the alias `pf`. The first line stays the line of the step.
expect {
	pf_slot = { ..held_pf, hold: Movable, candidates: [cand(pf_url("0.25.0"), 720), cand(pf_url("0.26.0"), 3)] }
	facts = [json_fact("2.3.0", Ok(pf_url("0.26.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0"), pf_fact("0.26.0")]
	json_line = "  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	pf_line = "  pf 0.26.0 fits, but it was released 3h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-17 09:00 UTC."
	want = |fix_command| ("10", lines([no_fit, json_line, pf_line, "  fix: ${fix_command}", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}", "       or ${exclude_line("roc-lang/basic-cli")}"]))
	got = |slots, command| match explained(input(slots, facts, two_days, no_snap, [], Bool.True), command) {
		(code, message, _) => (code, message)
	}
	added = got([new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), pf_slot], Add)
	more_facts = facts.append(json_fact("2.1.0", Ok(pf_url("0.24.0"))))
	updated_ok = match explained(input([old_json("2.1.0", [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720), cand(json_url("2.1.0"), 900)]), pf_slot], more_facts, two_days, no_snap, [], Bool.True), Update) {
		(code, message, _) => (code, message) == want("tln update json@2.3.0 pf@0.26.0")
	}
	added == want("tln add someone/roc-json@2.3.0 pf@0.26.0") and updated_ok
}

# R-C17 R-C18 R-C20 R-C21 Q733 (2) case (2): the search with the age off finds no tuple. All 5 young releases of json name 0.24.0, and the platform is held at 0.25.0 (the held values stay in the search, R-C17, Q733 (9)).
# Talon cannot say that a release fits. For each package the 3 newest hidden releases, each with `It is not checked.`, then `and 2 more hidden by min-release-age`. The newest first. The fix block has no
# version line (a proposal, TW24): `fix:` comes before the first settings line, and the exclude line names the repository once. `--json` has all 5 hidden releases, with `"fits":"not checked"` (R-C21).
expect {
	young = [cand(json_url("2.6.0"), 1), cand(json_url("2.5.0"), 3), cand(json_url("2.4.0"), 15), cand(json_url("2.3.0"), 28), cand(json_url("2.2.0"), 40), cand(json_url("2.1.0"), 720)]
	slots = [new_json(["^2"], young), held_pf]
	facts = young.map(|c| { url: c.url, release: { kind: Package, pf: Ok(pf_url("0.24.0")), deps: [] } }).append(pf_fact("0.25.0"))
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	row = |version, published, old_enough| "{\"id\":\"json\",\"version\":\"${version}\",\"published_at\":\"${published}\",\"old_enough_at\":\"${old_enough}\",\"fits\":\"not checked\",\"probed\":false}"
	rows = [
		row("2.6.0", "2026-10-15T11:00:00Z", "2026-10-17T11:00:00Z"),
		row("2.5.0", "2026-10-15T09:00:00Z", "2026-10-17T09:00:00Z"),
		row("2.4.0", "2026-10-14T21:00:00Z", "2026-10-16T21:00:00Z"),
		row("2.3.0", "2026-10-14T08:00:00Z", "2026-10-16T08:00:00Z"),
		row("2.2.0", "2026-10-13T20:00:00Z", "2026-10-15T20:00:00Z"),
	]
	fix_texts = "\"${settings_line}\",\"${exclude_line("someone/roc-json")}\""
	want_details = "{\"hidden_by_age\":[${Str.join_with(rows, ",")}],\"min_release_age\":\"2d\",\"fix\":[${fix_texts}]}"
	not_checked = |version, age| "  json ${version} was released ${age} ago, less than min-release-age (2d) ago. It is not checked."
	want_message = lines([
		no_fit,
		not_checked("2.6.0", "1h"),
		not_checked("2.5.0", "3h"),
		not_checked("2.4.0", "15h"),
		"  and 2 more hidden by min-release-age",
		"  fix: ${settings_line}",
		"       or ${exclude_line("someone/roc-json")}",
	])
	dbg explained(run, Add)
	explained(run, Add) == ("10", want_message, want_details)
}

# R-C17 R-C18 Q733 (2) case (2), the other cause: the search with the age off needs a fact that Talon does not have (R-AL15 `Need`), and a rerun makes no read (R-C17). json 2.3.0 (15 hours old) has no fact, json 2.2.0
# is old and conflicts. With the age off the first tuple is (json 2.3.0, pf 0.25.0) and it needs the fact of 2.3.0. So the line says `It is not checked.`, the fix block has the 2 settings lines only, and `fits` is `not checked`.
expect {
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	want = (
		"10",
		lines([
			no_fit,
			"  json 2.3.0 was released 15h ago, less than min-release-age (2d) ago. It is not checked.",
			"  fix: ${settings_line}",
			"       or ${exclude_line("someone/roc-json")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"json\",\"version\":\"2.3.0\",\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":\"not checked\",\"probed\":false}],\"min_release_age\":\"2d\",\"fix\":[\"${settings_line}\",\"${exclude_line("someone/roc-json")}\"]}",
	)
	explained(run, Add) == want
}

# R-C17 Q733 (9): the rerun keeps the held values, so a held slot is not freed. The platform is movable, but the first search is not the second search, so it is held at 0.25.0. json 2.3.0 (15 hours old) names 0.26.0,
# which is 3 hours old. With the age off and the platform held, no tuple exists, so the answer is case (2): only json 2.3.0 is named, and the platform release 0.26.0 is not in the domain of the held slot (no line for it).
expect {
	pf_slot = { ..held_pf, hold: Movable, candidates: [cand(pf_url("0.25.0"), 720), cand(pf_url("0.26.0"), 3)] }
	facts = [json_fact("2.3.0", Ok(pf_url("0.26.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0"), pf_fact("0.26.0")]
	run = input([new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), pf_slot], facts, two_days, no_snap, [], Bool.False)
	want = lines([
		no_fit,
		"  json 2.3.0 was released 15h ago, less than min-release-age (2d) ago. It is not checked.",
		"  fix: ${settings_line}",
		"       or ${exclude_line("someone/roc-json")}",
	])
	match explained(run, Add) {
		(code, message, _) => code == "10" and message == want
	}
}

# R-C19 R-C17 R-DT3 R-DT4 Q733: a snapshot (the time form: 5 hours before `now`). json 2.4.0 is 3 hours old: the snapshot and the age both hide it, so it counts as hidden by the snapshot. json 2.3.0 is 15 hours old and
# before the snapshot: the age hides it. The search with the age off keeps the snapshot, so 2.4.0 stays hidden, and a snapshot never ages: no line names 2.4.0, and it is not in `hidden_by_age`.
expect {
	snap = Ok(now - 5 * hour)
	slots = [new_json(["^2"], [cand(json_url("2.4.0"), 3), cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.4.0", Ok(pf_url("0.25.0"))), json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, snap, [], Bool.False)
	line = "  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	want = ("10", lines([no_fit, line, "  fix: tln add someone/roc-json@2.3.0", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}"]))
	got = match explained(run, Add) {
		(code, message, details) => ((code, message), details.contains("2.4.0"))
	}
	got == (want, Bool.False)
}

# R-C19 R-C7 R-C1 R-C17 R-C18: the empty slot (the `too new` count of the step) splits the 2 causes, and then R-C18 names the releases. 3 releases: 1.0.0 is outside `^2`, 2.4.0 is hidden by the snapshot
# (it is 3 hours old, so the age hides it too, and it counts for the snapshot), 2.3.0 is hidden by the age. So `2 too new (1 hidden by min-release-age, 1 after the snapshot)`. The first line has the 2 causes, then the
# line of 2.3.0 (it fits with the age off), then the fix block. A slot with no snapshot has `(<young> hidden by min-release-age, 0 after the snapshot)`.
expect {
	snap = Ok(now - 5 * hour)
	slots = [new_json(["^2"], [cand(json_url("2.4.0"), 3), cand(json_url("2.3.0"), 15), cand(json_url("1.0.0"), 720)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.4.0", Ok(pf_url("0.25.0"))), json_fact("1.0.0", Err(None)), pf_fact("0.25.0")]
	first = "no tuple works: json has no release that satisfies ^2 (3 releases, 1 outside the ranges, 2 too new (1 hidden by min-release-age, 1 after the snapshot))"
	line = "  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	want = ("10", lines([first, line, "  fix: tln add someone/roc-json@2.3.0", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}"]))
	plain_first = match plain(input(slots, facts, two_days, snap, [], Bool.False)) {
		(_, message, _) => message == first
	}
	no_snapshot_slots = [new_json(["^2"], [cand(json_url("2.4.0"), 3), cand(json_url("2.3.0"), 15), cand(json_url("1.0.0"), 720)]), held_pf]
	counts = match plain(input(no_snapshot_slots, facts, two_days, no_snap, [], Bool.False)) {
		(_, message, _) => message == "no tuple works: json has no release that satisfies ^2 (3 releases, 1 outside the ranges, 2 too new (2 hidden by min-release-age, 0 after the snapshot))"
	}
	got = match explained(input(slots, facts, two_days, snap, [], Bool.False), Add) {
		(code, message, _) => (code, message)
	}
	plain_first and counts and got == want
}

# R-C19 Q733: only the snapshot hides (the release is after the snapshot and old enough by age). The age hid nothing, so R-C17 does not apply: the `Fail` is returned as the step gave it (the text of the step
# with the split counts: `1 too new (0 hidden by min-release-age, 1 after the snapshot)`), and `error.details` has no `hidden_by_age`.
expect {
	snap = Ok(now - 10 * day)
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 24 * 5)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, snap, [], Bool.False)
	same = explained(run, Add) == plain(run)
	counts = match plain(run) {
		(_, message, _) => message == "no tuple works: json has no release that satisfies ^2 (1 releases, 0 outside the ranges, 1 too new (0 hidden by min-release-age, 1 after the snapshot))"
	}
	same and counts
}

# R-C17 R-C15 R-C12 Q733: no hidden release, so no change. (a) 2 releases, both old, that do not fit (the plain R-C2, R-C3 text). (b) The young release is kept visible by `min-release-age-exclude`
# (`someone/*`): it is not hidden (R-C15), and the failure is as the step gave it. (c) `min-release-age` is `0d` (0 s): the age hides nothing. (d) The ranges exclude the young release: it is not in the ranges of the
# slot (R-C17 counts only hidden releases in the ranges).
expect {
	facts = [json_fact("2.3.0", Ok(pf_url("0.24.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	old_only = input([new_json(["^2"], [cand(json_url("2.3.0"), 300), cand(json_url("2.2.0"), 720)]), held_pf], facts, two_days, no_snap, [], Bool.False)
	young_kept = input([new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf], facts, two_days, no_snap, ["someone/*"], Bool.False)
	age_off = input([new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf], facts, 0, no_snap, [], Bool.False)
	out_of_range = input([new_json(["=2.2.0"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf], facts, two_days, no_snap, [], Bool.False)
	rows = [("old only", old_only), ("exclude", young_kept), ("age 0", age_off), ("outside the ranges", out_of_range)]
	bad = rows.keep_if(|(_, case_in)| explained(case_in, Add) != plain(case_in)).map(|(label, _)| label)
	not_failure = rows.keep_if(|(_, case_in)| plain(case_in).0 == "no failure").map(|(label, _)| label)
	dbg bad
	bad == [] and not_failure == []
}

# R-C7 R-C18 R-C21 Q733: the units of `<n>` and `<m>` are those of the note of R-C7. `<n>` is whole hours under one day (`15h`), else whole days, rounded down (28 hours is `1d`). `<m>` is the setting in whole days
# when it is a whole number of days, else in whole hours (`36h`, 129600 s). The time `old enough` is published_at plus min-release-age, to the minute, in UTC. A release of 59 minutes is `0h` old.
expect {
	check = |hours, min_age, age_text, setting_text, old_enough_text, old_enough_json| {
		slots = [new_json(["^2"], [cand(json_url("2.3.0"), hours), cand(json_url("2.2.0"), 720)]), held_pf]
		facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
		line = "  json 2.3.0 fits, but it was released ${age_text} ago, less than min-release-age (${setting_text}) ago. It is old enough at ${old_enough_text} UTC."
		match explained(input(slots, facts, min_age, no_snap, [], Bool.False), Add) {
			(code, message, details) => code == "10" and message.split_on("\n").get(1) == Ok(line) and details.contains("\"min_release_age\":\"${setting_text}\"") and details.contains("\"old_enough_at\":\"${old_enough_json}\"")
		}
	}
	rows = [
		("28 hours, 2d", check(28, two_days, "1d", "2d", "2026-10-16 08:00", "2026-10-16T08:00:00Z")),
		("15 hours, 36h", check(15, 129600, "15h", "36h", "2026-10-16 09:00", "2026-10-16T09:00:00Z")),
		("1 hour, 3d", check(1, 3 * day, "1h", "3d", "2026-10-18 11:00", "2026-10-18T11:00:00Z")),
	]
	bad = rows.keep_if(|(_, ok)| !ok).map(|(label, _)| label)
	dbg bad
	bad == []
}

# R-C20 R-C18 Q733 (3): a hidden release of the tuple that is the header value or that the user named is never hidden (R-C7, R-C9), so it has no line. Here json 2.3.0 is the named version (`named`), it is 15 hours old,
# and the failure is about the platform only: the named release is not in the lines. The hidden platform release 0.26.0 (3 hours old) is the only line, and the fix names it: `tln update pf@0.26.0`.
expect {
	json_slot = { ..old_json("2.1.0", [cand(json_url("2.3.0"), 15), cand(json_url("2.1.0"), 900)]), named: Ok("2.3.0") }
	pf_slot = { ..held_pf, hold: Movable, candidates: [cand(pf_url("0.25.0"), 720), cand(pf_url("0.26.0"), 3)] }
	facts = [json_fact("2.3.0", Ok(pf_url("0.26.0"))), json_fact("2.1.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0"), pf_fact("0.26.0")]
	line = "  pf 0.26.0 fits, but it was released 3h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-17 09:00 UTC."
	want = ("10", lines([no_fit, line, "  fix: tln update pf@0.26.0", "       or ${settings_line}", "       or ${exclude_line("roc-lang/basic-cli")}"]))
	got = match explained(input([json_slot, pf_slot], facts, two_days, no_snap, [], Bool.True), Update) {
		(code, message, _) => (code, message)
	}
	dbg got
	got == want
}

## A step that gives no failure of its own (a held platform, a json that fits), and a failure of the compiler slot that the caller found (the first line is the text of the caller).
explained_compiler = |command, compilers| {
	step_in = input([new_json(["^2"], [cand(json_url("2.2.0"), 720)]), held_pf], [json_fact("2.2.0", Ok(pf_url("0.25.0"))), pf_fact("0.25.0")], two_days, no_snap, [], Bool.False)
	fail = Fail.new(NoTuple, "no compiler release is in [toolchain] roc (>=nightly-2026-10-14-0000000)")
	out = NoTupleAge.explain({ step: step_in, command, fail, compilers, verdicts: all_pass })
	details = match out.details {
		Ok(doc) => doc.render()
		Err(NoDetails) => "none"
	}
	(out.kind.code().to_str(), out.message, details)
}

compiler_first = "no compiler release is in [toolchain] roc (>=nightly-2026-10-14-0000000)"

# R-C17 R-C18 R-C20 R-C21 R-C7 R-C15 Q733 (12), (14): a hidden compiler that fits (case 1). The compiler has the R-C7 compiler form (the id, no version). The failed command cannot name a compiler, so the fix line is
# `tln roc use <id>, then run the command again`, for each of `add`, `install`, `update` and `upgrade`. The exclude line has the pattern of R-C15: `roc-lang/nightlies` for a nightly, `roc-lang/roc` for a release.
# `--json`: `version` is `null`, `id` is the compiler id. The first line is the line of the caller.
expect {
	nightly = { id: "nightly-2026-10-14-9b8a7c6", published_at: now - 15 * hour, fits: Bool.True, probed: Bool.True }
	release = { id: "0.1.1", published_at: now - 28 * hour, fits: Bool.True, probed: Bool.True }
	nightly_want = (
		"10",
		lines([
			compiler_first,
			"  nightly-2026-10-14-9b8a7c6 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC.",
			"  fix: tln roc use nightly-2026-10-14-9b8a7c6, then run the command again",
			"       or ${settings_line}",
			"       or ${exclude_line("roc-lang/nightlies")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"nightly-2026-10-14-9b8a7c6\",\"version\":null,\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":true,\"probed\":true}],\"min_release_age\":\"2d\",\"fix\":[\"tln roc use nightly-2026-10-14-9b8a7c6, then run the command again\",\"${settings_line}\",\"${exclude_line("roc-lang/nightlies")}\"]}",
	)
	release_want = (
		"10",
		lines([
			compiler_first,
			"  0.1.1 fits, but it was released 1d ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 08:00 UTC.",
			"  fix: tln roc use 0.1.1, then run the command again",
			"       or ${settings_line}",
			"       or ${exclude_line("roc-lang/roc")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"0.1.1\",\"version\":null,\"published_at\":\"2026-10-14T08:00:00Z\",\"old_enough_at\":\"2026-10-16T08:00:00Z\",\"fits\":true,\"probed\":true}],\"min_release_age\":\"2d\",\"fix\":[\"tln roc use 0.1.1, then run the command again\",\"${settings_line}\",\"${exclude_line("roc-lang/roc")}\"]}",
	)
	commands = [Add, Install, Update, Upgrade]
	bad_nightly = commands.keep_if(|c| explained_compiler(c, [nightly]) != nightly_want)
	bad_release = commands.keep_if(|c| explained_compiler(c, [release]) != release_want)
	dbg explained_compiler(Add, [nightly])
	bad_nightly == [] and bad_release == []
}

# R-C17 R-C18 R-C20 R-C21 Q733 (12), (14): a hidden compiler that is not checked (case 2) gets no command line, as a package. Only the 2 settings lines, the exclude pattern of the compiler, and `"fits":"not checked"`.
expect {
	nightly = { id: "nightly-2026-10-14-9b8a7c6", published_at: now - 15 * hour, fits: Bool.False, probed: Bool.False }
	want = (
		"10",
		lines([
			compiler_first,
			"  nightly-2026-10-14-9b8a7c6 was released 15h ago, less than min-release-age (2d) ago. It is not checked.",
			"  fix: ${settings_line}",
			"       or ${exclude_line("roc-lang/nightlies")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"nightly-2026-10-14-9b8a7c6\",\"version\":null,\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":\"not checked\",\"probed\":false}],\"min_release_age\":\"2d\",\"fix\":[\"${settings_line}\",\"${exclude_line("roc-lang/nightlies")}\"]}",
	)
	explained_compiler(Update, [nightly]) == want
}

# R-C17 R-C18 R-C20 Q733 (12): a package and the compiler are both hidden and both fit (case 1). The lines are in the order of the slots: the package first, the compiler last. The fix block: the command with the package
# (`fix: tln add someone/roc-json@2.3.0`), then `or tln roc use <id>, then run the command again`, then the settings line, then one exclude line for each repository, in the order of the lines (`someone/roc-json`, `roc-lang/nightlies`).
expect {
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	nightly = { id: "nightly-2026-10-14-9b8a7c6", published_at: now - 3 * hour, fits: Bool.True, probed: Bool.True }
	want = lines([
		no_fit,
		"  json 2.3.0 fits, but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC.",
		"  nightly-2026-10-14-9b8a7c6 fits, but it was released 3h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-17 09:00 UTC.",
		"  fix: tln add someone/roc-json@2.3.0",
		"       or tln roc use nightly-2026-10-14-9b8a7c6, then run the command again",
		"       or ${settings_line}",
		"       or ${exclude_line("someone/roc-json")}",
		"       or ${exclude_line("roc-lang/nightlies")}",
	])
	match explained_with(input(slots, facts, two_days, no_snap, [], Bool.False), Add, [nightly]) {
		(code, message, _) => code == "10" and message == want
	}
}

# R-C17 R-C19 R-C15 R-DT4 Q733 (12): a compiler that a pattern keeps visible, or that the snapshot hides, is not a hidden compiler: the caller does not list it, so the failure is as it was. (The caller's list is the
# input; this row checks that an empty list changes nothing.)
expect {
	explained_compiler(Add, []) == ("10", compiler_first, "none")
}

# Slice 343 (Design Q744 (1), R-C18 case 1b, R-C20, R-C21): the ldap3-roc world of the first row (json 2.3.0 is 15 hours old and fits with the held platform when the age is off), with no probe verdict.
# `--no-check`: the run has no compiler for the tuple (`compiler` is `Err(None)`), so no pair has a verdict, also when `compat.db` has rows. The line says `should fit (not probed)` in place of `fits`.
# Case 1b gets the same fix block as case 1a (the version line, then the 2 settings lines). `--json`: `fits` stays `true`, and `probed` is `false`. The texts are a proposal (TW24).
expect {
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	no_check = { compiler: Err(None), checks: all_pass.checks }
	line = "  json 2.3.0 should fit (not probed), but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	fix_command = "tln add someone/roc-json@2.3.0"
	hidden = "{\"id\":\"json\",\"version\":\"2.3.0\",\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":true,\"probed\":false}"
	want = (
		"10",
		lines([no_fit, line, "  fix: ${fix_command}", "       or ${settings_line}", "       or ${exclude_line("someone/roc-json")}"]),
		"{\"hidden_by_age\":[${hidden}],\"min_release_age\":\"2d\",\"fix\":[\"${fix_command}\",\"${settings_line}\",\"${exclude_line("someone/roc-json")}\"]}",
	)
	dbg explained_verdicts(run, Add, [], no_check)
	explained_verdicts(run, Add, [], no_check) == want
}

# Slice 343 (Design Q744 (1), R-C18 case 1a and 1b, R-EF1, R-EP8): the probe verdict of the tuple (json 2.3.0, pf 0.25.0) on the held nightly. A verdict needs a real `pass` row of each release of the tuple on the
# compiler of the tuple. (a) Both rows `pass` on the held nightly: `fits`. (b) No row of the hidden release json 2.3.0 (a unit with no fact): `should fit (not probed)`. (c) The rows are of another nightly only: no
# verdict on the held nightly. (d) No row at all. Each case of (b), (c), (d) has no real `pass` of the pair of the hidden release, so the whole-tuple reading and the hidden-release reading of Q343-1 agree.
expect {
	slots = [new_json(["^2"], [cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [json_fact("2.3.0", Ok(pf_url("0.25.0"))), json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	other = "nightly-2026-10-12-2a2a2a2"
	word = |verdicts| match explained_verdicts(run, Update, [], verdicts) {
		(_, message, details) => {
			second = message.split_on("\n").get(1) ?? ""
			if second.starts_with("  json 2.3.0 fits, but it was released 15h ago") and details.contains("\"fits\":true,\"probed\":true}") {
				"fits"
			} else if second.starts_with("  json 2.3.0 should fit (not probed), but it was released 15h ago") and details.contains("\"fits\":true,\"probed\":false}") {
				"not probed"
			} else {
				"other: ${message} ${details}"
			}
		}
	}
	rows = [
		("both pass", word(all_pass), "fits"),
		("no row of json", word({ compiler: Ok(held), checks: [pass_row(h_c, held)] }), "not probed"),
		("another nightly", word({ compiler: Ok(held), checks: [pass_row(h_a, other), pass_row(h_c, other)] }), "not probed"),
		("no row", word({ compiler: Ok(held), checks: [] }), "not probed"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, _)| "${label}: ${got}")
	dbg bad
	bad == []
}

# Slice 343 (Design Q744 (1), (2), R-C18 case 1b, R-C20, R-C21): a hidden compiler that fits with no probe verdict (`probed: False`, for example `--no-check`, or a pair on it with no fact). The compiler form of
# case 1b has no version: `  <id> should fit (not probed), but it was released ...`. The fix line `tln roc use <id>, then run the command again` stays (case 1), then the 2 settings lines with `roc-lang/nightlies`.
# `--json`: `fits` is `true`, `probed` is `false`.
expect {
	nightly = { id: "nightly-2026-10-14-9b8a7c6", published_at: now - 15 * hour, fits: Bool.True, probed: Bool.False }
	use_line = "tln roc use nightly-2026-10-14-9b8a7c6, then run the command again"
	want = (
		"10",
		lines([
			compiler_first,
			"  nightly-2026-10-14-9b8a7c6 should fit (not probed), but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC.",
			"  fix: ${use_line}",
			"       or ${settings_line}",
			"       or ${exclude_line("roc-lang/nightlies")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"nightly-2026-10-14-9b8a7c6\",\"version\":null,\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":true,\"probed\":false}],\"min_release_age\":\"2d\",\"fix\":[\"${use_line}\",\"${settings_line}\",\"${exclude_line("roc-lang/nightlies")}\"]}",
	)
	dbg explained_compiler(Upgrade, [nightly])
	explained_compiler(Upgrade, [nightly]) == want and explained_compiler(Update, [nightly]) == want
}

# Slice 343 (Design Q744 (1), R-C18): `explain_compilers` (the compiler slot alone, the `[toolchain] roc` path of registry/q733-compiler-hidden) takes the probe verdict of the caller (`probed`). With
# `probed: False` the line is case 1b; with `probed: True` it is case 1a. The rest of the text is the same.
expect {
	fail = Fail.new(NoTuple, compiler_first)
	line_of = |probed| {
		out = NoTupleAge.explain_compilers({ now, min_age: two_days, fail, compilers: [{ id: "nightly-2026-10-14-9b8a7c6", published_at: now - 15 * hour, fits: Bool.True, probed }] })
		out.message.split_on("\n").get(1) ?? ""
	}
	tail = "but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC."
	line_of(Bool.False) == "  nightly-2026-10-14-9b8a7c6 should fit (not probed), ${tail}" and line_of(Bool.True) == "  nightly-2026-10-14-9b8a7c6 fits, ${tail}"
}

## Slice 343, after the review (Design Q744 (5), R-C17): a json release with a hash of its own, so a probe row of it does not touch the other json releases (h_a).
h_b = "7nSfgZRxD962BZE1AZZuYbyCJD5SgeG4HtEDLe355p8A"

json_url_b = |version| "https://github.com/someone/roc-json/releases/download/${version}/${h_b}.tar.zst"

probe_row = |hash, nightly, outcome| { hash, nightly, target: "any", outcome, modules: [], closure: "" }

# Slice 343 (Design Q744 (5), (6), R-C17, R-C18 case 2f, R-C21, R-EP9, R-EF1): the rerun with the age off uses the recorded unit facts. json 2.3.0 (15 hours old, its own hash h_b) names the held platform 0.25.0; json 2.2.0
# conflicts with the platform. So the only tuple with the hidden release is (json 2.3.0, pf 0.25.0). (a) A recorded `fail` of json 2.3.0 on the held nightly, (b) a `hang`, (b2) a `crash`, (c) a `fail` of the platform: the tuple is
# not fit, the rerun finds no tuple, and the rerun on the header facts alone finds it: json 2.3.0 gets case 2f (`It does not fit (a probe failed).`, no version line, `"fits":false,"probed":true`). Never `fits`,
# never `should fit`, never `It is not checked.` (d) A `fail` on another nightly only does not count on the held nightly: the tuple is found, and with no `pass` of json 2.3.0 on the held nightly it is case 1b.
expect {
	slots = [new_json(["^2"], [cand(json_url_b("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [{ url: json_url_b("2.3.0"), release: { kind: Package, pf: Ok(pf_url("0.25.0")), deps: [] } }, json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	other = "nightly-2026-10-12-2a2a2a2"
	no_fit_probe = (
		"10",
		lines([
			no_fit,
			"  json 2.3.0 was released 15h ago, less than min-release-age (2d) ago. It does not fit (a probe failed).",
			"  fix: ${settings_line}",
			"       or ${exclude_line("someone/roc-json")}",
		]),
		"{\"hidden_by_age\":[{\"id\":\"json\",\"version\":\"2.3.0\",\"published_at\":\"2026-10-14T21:00:00Z\",\"old_enough_at\":\"2026-10-16T21:00:00Z\",\"fits\":false,\"probed\":true}],\"min_release_age\":\"2d\",\"fix\":[\"${settings_line}\",\"${exclude_line("someone/roc-json")}\"]}",
	)
	got = |checks| explained_verdicts(run, Add, [], { compiler: Ok(held), checks })
	second_line = |checks| match got(checks) {
		(_, message, _) => message.split_on("\n").get(1) ?? ""
	}
	rows = [
		("fail of json", got([probe_row(h_b, held, Fail), pass_row(h_c, held)]) == no_fit_probe),
		("hang of json", got([probe_row(h_b, held, Hang), pass_row(h_c, held)]) == no_fit_probe),
		("crash of json", got([probe_row(h_b, held, Crash), pass_row(h_c, held)]) == no_fit_probe),
		("fail of the platform", got([pass_row(h_b, held), probe_row(h_c, held, Fail)]) == no_fit_probe),
		("fail on another nightly", second_line([probe_row(h_b, other, Fail), pass_row(h_c, held)]).starts_with("  json 2.3.0 should fit (not probed), but it was released 15h ago")),
		("both pass", second_line([pass_row(h_b, held), pass_row(h_c, held)]).starts_with("  json 2.3.0 fits, but it was released 15h ago")),
	]
	bad = rows.keep_if(|(_, ok)| !ok).map(|(label, _)| label)
	dbg bad
	bad == []
}

# Slice 343 (Design Q744 (4) (a), answer of Q343-1, R-C18 case 1): the probe verdict is of the whole tuple. json 2.3.0 (the hidden release) has a `pass` on the held nightly, but the held platform 0.25.0 (not hidden)
# has no row on it. A pair of the tuple has no real `pass`, so the line is `should fit (not probed)`, not `fits`, and `probed` is `false`.
expect {
	slots = [new_json(["^2"], [cand(json_url_b("2.3.0"), 15), cand(json_url("2.2.0"), 720)]), held_pf]
	facts = [{ url: json_url_b("2.3.0"), release: { kind: Package, pf: Ok(pf_url("0.25.0")), deps: [] } }, json_fact("2.2.0", Ok(pf_url("0.24.0"))), pf_fact("0.25.0")]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	match explained_verdicts(run, Update, [], { compiler: Ok(held), checks: [pass_row(h_b, held)] }) {
		(code, message, details) => code == "10" and message.split_on("\n").get(1) == Ok("  json 2.3.0 should fit (not probed), but it was released 15h ago, less than min-release-age (2d) ago. It is old enough at 2026-10-16 21:00 UTC.") and details.contains("\"fits\":true,\"probed\":false}")
	}
}

## Slice 346 (Design Q747 (3), R-C18 case 2): the line of a hidden release of case 2f, and of a hidden release that is not checked.
not_checked_line = |version, age| "  json ${version} was released ${age} ago, less than min-release-age (2d) ago. It is not checked."

probe_failed_line = |version, age| "  json ${version} was released ${age} ago, less than min-release-age (2d) ago. It does not fit (a probe failed)."

## A row of `hidden_by_age` (R-C21) of case 2: `not checked` or 2f.
age_row = |version, published, old_enough, failed| {
	tail = if (failed) "\"fits\":false,\"probed\":true}" else "\"fits\":\"not checked\",\"probed\":false}"
	"{\"id\":\"json\",\"version\":\"${version}\",\"published_at\":\"${published}\",\"old_enough_at\":\"${old_enough}\",${tail}"
}

# Slice 346 (Design Q747 (3), R-C17, R-C18 case 2 and 2f, R-C21, Q744 (6)): the cut to the 3 newest hidden releases of a slot keeps the line of case 2f. The platform is held at 0.25.0. json has 5 hidden
# releases: 2.7.0 (1 hour old), 2.6.0 (3h), 2.5.0 (5h) and 2.4.0 (10h) name 0.24.0, so the header facts stop them; 2.3.0 (15h, its own hash h_b) names 0.25.0. json 2.2.0 is old and names 0.24.0. A recorded
# `fail` of json 2.3.0 on the held nightly. The rerun with the recorded facts finds no tuple; the rerun on the header facts alone finds T = (json 2.3.0, pf 0.25.0). So 2.3.0 gets case 2f, and it is not one of the
# 3 newest. The text: the 3 newest (`It is not checked.`), then the line of 2.3.0, newest first, then `and 1 more hidden by min-release-age` (only 2.4.0 has no line). Before the slice: the 3 newest and
# `and 2 more`, so the 2f line was only in `--json`. `--json` lists all 5, newest first (R-C21). The fix block of case 2: the settings line and the exclude line only.
expect {
	young = [cand(json_url("2.7.0"), 1), cand(json_url("2.6.0"), 3), cand(json_url("2.5.0"), 5), cand(json_url("2.4.0"), 10), cand(json_url_b("2.3.0"), 15), cand(json_url("2.2.0"), 720)]
	slots = [new_json(["^2"], young), held_pf]
	facts = [
		json_fact("2.7.0", Ok(pf_url("0.24.0"))),
		json_fact("2.6.0", Ok(pf_url("0.24.0"))),
		json_fact("2.5.0", Ok(pf_url("0.24.0"))),
		json_fact("2.4.0", Ok(pf_url("0.24.0"))),
		{ url: json_url_b("2.3.0"), release: { kind: Package, pf: Ok(pf_url("0.25.0")), deps: [] } },
		json_fact("2.2.0", Ok(pf_url("0.24.0"))),
		pf_fact("0.25.0"),
	]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	rows = [
		age_row("2.7.0", "2026-10-15T11:00:00Z", "2026-10-17T11:00:00Z", Bool.False),
		age_row("2.6.0", "2026-10-15T09:00:00Z", "2026-10-17T09:00:00Z", Bool.False),
		age_row("2.5.0", "2026-10-15T07:00:00Z", "2026-10-17T07:00:00Z", Bool.False),
		age_row("2.4.0", "2026-10-15T02:00:00Z", "2026-10-17T02:00:00Z", Bool.False),
		age_row("2.3.0", "2026-10-14T21:00:00Z", "2026-10-16T21:00:00Z", Bool.True),
	]
	want = (
		"10",
		lines([
			no_fit,
			not_checked_line("2.7.0", "1h"),
			not_checked_line("2.6.0", "3h"),
			not_checked_line("2.5.0", "5h"),
			probe_failed_line("2.3.0", "15h"),
			"  and 1 more hidden by min-release-age",
			"  fix: ${settings_line}",
			"       or ${exclude_line("someone/roc-json")}",
		]),
		"{\"hidden_by_age\":[${Str.join_with(rows, ",")}],\"min_release_age\":\"2d\",\"fix\":[\"${settings_line}\",\"${exclude_line("someone/roc-json")}\"]}",
	)
	got = explained_verdicts(run, Add, [], { compiler: Ok(held), checks: [probe_row(h_b, held, Fail), pass_row(h_c, held)] })
	dbg got
	got == want
}

# Slice 346 (Design Q747 (3), R-C18 case 2 and 2f, guard): the release of case 2f is one of the 3 newest. 2.6.0 (3 hours old, hash h_b) names the held platform 0.25.0 and has a recorded `fail`; 2.7.0, 2.5.0,
# 2.4.0 and 2.3.0 name 0.24.0. The 3 newest lines in the newest-first order (2.6.0 with `It does not fit (a probe failed).` in its place), no extra line, and `and 2 more hidden by min-release-age`.
expect {
	young = [cand(json_url("2.7.0"), 1), cand(json_url_b("2.6.0"), 3), cand(json_url("2.5.0"), 5), cand(json_url("2.4.0"), 10), cand(json_url("2.3.0"), 15), cand(json_url("2.2.0"), 720)]
	slots = [new_json(["^2"], young), held_pf]
	facts = [
		json_fact("2.7.0", Ok(pf_url("0.24.0"))),
		{ url: json_url_b("2.6.0"), release: { kind: Package, pf: Ok(pf_url("0.25.0")), deps: [] } },
		json_fact("2.5.0", Ok(pf_url("0.24.0"))),
		json_fact("2.4.0", Ok(pf_url("0.24.0"))),
		json_fact("2.3.0", Ok(pf_url("0.24.0"))),
		json_fact("2.2.0", Ok(pf_url("0.24.0"))),
		pf_fact("0.25.0"),
	]
	run = input(slots, facts, two_days, no_snap, [], Bool.False)
	want = lines([
		no_fit,
		not_checked_line("2.7.0", "1h"),
		probe_failed_line("2.6.0", "3h"),
		not_checked_line("2.5.0", "5h"),
		"  and 2 more hidden by min-release-age",
		"  fix: ${settings_line}",
		"       or ${exclude_line("someone/roc-json")}",
	])
	match explained_verdicts(run, Add, [], { compiler: Ok(held), checks: [probe_row(h_b, held, Fail), pass_row(h_c, held)] }) {
		(code, message, _) => code == "10" and message == want
	}
}

# Slice 346 (Design Q747 (3), Q733 (15) (d), R-C18 case 2 and 2f, R-C20): the same rule for the compilers. 5 hidden compilers, none fits; the oldest (15 hours old) has `probed: True` (case 2f: a recorded
# `fail` stopped its tuples). The 3 newest (`It is not checked.`), then the 2f compiler line, then `and 1 more hidden by min-release-age` (only the compiler of 12 hours has no line). With 4 compilers (no
# compiler of 12 hours), each has a line and no `and` line comes.
expect {
	nightly = |id, hours, failed| { id, published_at: now - hours * hour, fits: Bool.False, probed: failed }
	five = [nightly("nightly-2026-10-15-1a1a1a1", 3, Bool.False), nightly("nightly-2026-10-15-2b2b2b2", 6, Bool.False), nightly("nightly-2026-10-15-3c3c3c3", 9, Bool.False), nightly("nightly-2026-10-15-4d4d4d4", 12, Bool.False), nightly("nightly-2026-10-14-5e5e5e5", 15, Bool.True)]
	four = five.keep_if(|c| c.id != "nightly-2026-10-15-4d4d4d4")
	message_of = |compilers| NoTupleAge.explain_compilers({ now, min_age: two_days, fail: Fail.new(NoTuple, compiler_first), compilers }).message
	not_checked_c = |id, age| "  ${id} was released ${age} ago, less than min-release-age (2d) ago. It is not checked."
	head = [
		compiler_first,
		not_checked_c("nightly-2026-10-15-1a1a1a1", "3h"),
		not_checked_c("nightly-2026-10-15-2b2b2b2", "6h"),
		not_checked_c("nightly-2026-10-15-3c3c3c3", "9h"),
		"  nightly-2026-10-14-5e5e5e5 was released 15h ago, less than min-release-age (2d) ago. It does not fit (a probe failed).",
	]
	tail = ["  fix: ${settings_line}", "       or ${exclude_line("roc-lang/nightlies")}"]
	want_five = lines(head.append("  and 1 more hidden by min-release-age").concat(tail))
	want_four = lines(head.concat(tail))
	dbg message_of(five)
	message_of(five) == want_five and message_of(four) == want_four
}
