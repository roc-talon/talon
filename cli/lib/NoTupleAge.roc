import Age
import Clock
import Db
import Explain
import Fail
import Ident
import Index
import JsonDoc
import Oracle
import OracleBase
import Pick

## Slice 328 (Design Q733, Resolution R-C17 to R-C21): the releases that `min-release-age` hid, in a `no_tuple` failure. Pure functions only.
##
## | # | Step | Rule |
## | --- | --- | --- |
## | 1 | The hidden packages: `Pick.hidden` of the step (in the ranges, hidden by the age only, not exempt, open slots only) | R-C17, R-C19 |
## | 2 | No hidden package and no hidden compiler: the failure as it is | R-C17 |
## | 3 | Hidden packages: `NoTupleAge.rerun` (the step again with `min_age` 0: the same facts, ranges, snapshot and held values; no read; the recorded unit facts of `verdicts` stop a tuple). `Fits`: the hidden releases of that tuple fit (case 1a with a probe verdict, else 1b). `ProbeFailed`: the hidden releases of the tuple of the header facts get case 2f, the others case 2. `NotChecked`: all hidden releases are not checked (case 2) | R-C17, R-C18 |
## | 4 | The compilers: the caller gives them, with `fits` and `probed` (its own rerun with the age off). When one fits, only the compilers that fit; else all | R-C17, R-C18 |
## | 5 | The lines (the 3 newest of each slot in case 2 and each case 2f release that the cut hid, Design Q747 (3), then `and <N> more`), one fix block (the R-C20 command lines, the R-AL12 options of the failure, the R-C20 settings lines), and `error.details` | R-C18, R-C20, R-C21, R-AL12 |
NoTupleAge :: [].{

	## The failure `fail` of a search with the input `step`, for the command `command`, with the hidden compilers of the caller (`fits`: the compiler is in the tuple that the caller found with the age off; `probed`: that tuple has a probe verdict, or for `fits` false, a recorded unit fact stopped it).
	## Slice 343 (Design Q744): `verdicts` are the probe facts of the run: `compiler` is the compiler of the tuple (`Err(None)` with `--no-check`), `checks` are the real rows that Talon has (rank 1 or 2 of R-EF1).
	## The kind of the failure stays. The message gets the lines of R-C18 and one fix block (R-C20, R-AL12), and `details` gets the fields of R-C21 (after the fields that it had).
	explain : { step : OracleBase.Input, command : [Add, Install, Update, Upgrade], fail : Fail, compilers : List(NoTupleAge.Compiler), verdicts : NoTupleAge.Verdicts } -> Fail
	explain = |input| {
		step = input.step
		rows = Pick.hidden(step)
		found = if rows.is_empty() {
			[]
		} else {
			match NoTupleAge.rerun(step, input.verdicts) {
				Fits(fit) => rows.keep_oks(|row| fitting(row, fit.chosen, if (fit.probed) Fit else NotProbed))
				ProbeFailed(tuple) => rows.map(|row| row.releases.map(|c| entry_of(row.slot, c, if (in_tuple(row, tuple, c)) ProbeFailed else NotChecked)))
				NotChecked => rows.map(|row| row.releases.map(|c| entry_of(row.slot, c, NotChecked)))
			}
		}
		groups = found.concat(compiler_group(input.compilers)).keep_if(|g| !g.is_empty())
		entries = groups.join_map(|g| g)
		if entries.is_empty() {
			input.fail
		} else {
			texts = groups.join_map(|g| lines_of(g, step))
			commands = command_texts(input.command, entries)
			settings = settings_texts(entries)
			# R-C20, R-AL12 (Design Q744): one fix block. The options of the fix block of the failure come after the command lines; option 1 (`tln roc use <id>`) is left out when a compiler line names the compiler.
			parts = Explain.split_fix(input.fail.message)
			named = entries.any(|e| e.compiler and fits(e))
			options = parts.options.keep_if(|o| !(named and o.starts_with("tln roc use ")))
			block = Explain.fix_block(commands.concat(options).concat(settings))
			fields = [
				("hidden_by_age", JsonDoc.Arr(entries.map(|e| json_of(e, step.min_age)))),
				("min_release_age", JsonDoc.Text(Age.setting_text(step.min_age))),
				("fix", JsonDoc.Arr(commands.concat(settings).map(|t| JsonDoc.Text(t)))),
			]
			details = match input.fail.details {
				Ok(Obj(pairs)) => JsonDoc.Obj(pairs.concat(fields))
				_ => JsonDoc.Obj(fields)
			}
			fail = input.fail
			{ ..fail, message: Str.join_with(parts.head.concat(texts).concat(block), "\n"), details: Ok(details) }
		}
	}

	## Slice 328 (R-C17, Design Q733 (12)): `explain` for a failure of the compiler slot alone (no package slot): the hidden compilers of the caller, with `now` and `min-release-age`.
	explain_compilers : { now : U64, min_age : U64, fail : Fail, compilers : List(NoTupleAge.Compiler) } -> Fail
	explain_compilers = |input| {
		step = { slots: [], strategy: Highest, now: input.now, min_age: input.min_age, exclude: [], snapshot: Err(None), facts: [], unmanaged: [], paths: [], second: Bool.False }
		NoTupleAge.explain({ step, command: Update, fail: input.fail, compilers: input.compilers, verdicts: { compiler: Err(None), checks: [] } })
	}

	## A hidden compiler of the caller (the table above, step 4).
	Compiler : { id : Str, published_at : U64, fits : Bool, probed : Bool }

	## Slice 343 (Design Q744): the probe facts of the run (`explain`).
	Verdicts : { compiler : Try(Str, [None]), checks : List(Db.Fact) }

	## Slice 343 (R-C17, R-C18, Design Q744 (4), (5), (6)): the search `step` again with the age off. It runs no probe and reads nothing. A pair (hash, `verdicts.compiler`) with a real recorded `fail`, `hang` or `crash` (target `any`) is not fit:
	## such a release is a conflict of the caller, and the search runs again. A pair with no row is fit (R-EP9). With `compiler` `Err(None)` no row stops a release.
	##
	## | Result | When |
	## | --- | --- |
	## | `Fits({ chosen, probed })` | The search finds the tuple `chosen`. `probed` is true when `compiler` is `Ok(c)` and each release of the tuple has a real `pass` on `c` (case 1a); else false (case 1b) |
	## | `ProbeFailed(tuple)` | The search with the recorded facts finds no tuple, and the search on the header facts alone finds `tuple` (case 2f) |
	## | `NotChecked` | Else: no tuple, or a header fact that Talon does not have (case 2) |
	rerun : OracleBase.Input, NoTupleAge.Verdicts -> [Fits({ chosen : List(Pick.Chosen), probed : Bool }), ProbeFailed(List(Pick.Chosen)), NotChecked]
	rerun = |step, verdicts| {
		off = { ..step, min_age: 0 }
		match recorded(off, verdicts, []) {
			Done(chosen) => Fits({ chosen, probed: probed_of(chosen, verdicts) })
			Fail(_) => match Oracle.step(off) {
				Done(tuple) => ProbeFailed(tuple)
				_ => NotChecked
			}
			Need(_) => NotChecked
		}
	}

	## Slice 346 (R-C17, Design Q747 (1)): the ids whose header facts `rerun` needs next (the `Need` of the search with the recorded facts, else of the search on the header facts alone). `[]` when the rerun needs no fact.
	## The caller gets the facts that Talon has (no download, no network read) and asks again, so the rerun can stop a release with a recorded fact and go on to the next release.
	needs : OracleBase.Input, NoTupleAge.Verdicts -> List(Str)
	needs = |step, verdicts| {
		off = { ..step, min_age: 0 }
		match recorded(off, verdicts, []) {
			Need(ids) => ids
			Done(_) => []
			Fail(_) => match Oracle.step(off) {
				Need(ids) => ids
				_ => []
			}
		}
	}
}

# R-C17 (Design Q744 (5)): the search with the conflicts `given`. A chosen release with a recorded non-pass row on the compiler is one more conflict (that release alone), and the search runs again. Each round stops one more release, so the rounds end.
recorded : OracleBase.Input, NoTupleAge.Verdicts, List(List({ at : U64, id : Str })) -> [Need(List(Str)), Done(List(Pick.Chosen)), Fail(Fail)]
recorded = |step, verdicts, given| match Oracle.step_given(step, given) {
	Done(chosen) => {
		stopped = chosen.map_with_index(|c, i| (c, i)).keep_if(|(c, _)| failed_on(c.url, verdicts)).map(|(c, i)| [{ at: i, id: c.url }])
		if (stopped.is_empty()) Done(chosen) else recorded(step, verdicts, given.concat(stopped))
	}
	other => other
}

# The rows of the release `url` on the compiler of the tuple (target `any`).
rows_on : Str, NoTupleAge.Verdicts -> List(Db.Fact)
rows_on = |url, verdicts| match (verdicts.compiler, Ident.of_url(url)) {
	(Ok(compiler), Ok(ident)) => verdicts.checks.keep_if(|f| f.hash == ident.hash and f.nightly == compiler and f.target == "any")
	_ => []
}

failed_on : Str, NoTupleAge.Verdicts -> Bool
failed_on = |url, verdicts| rows_on(url, verdicts).any(|f| f.outcome != Pass)

# R-C18 case 1a (Design Q744 (4) (a)): the whole tuple has a real `pass` on the compiler.
probed_of : List(Pick.Chosen), NoTupleAge.Verdicts -> Bool
probed_of = |chosen, verdicts| verdicts.compiler.is_ok() and chosen.all(|c| rows_on(c.url, verdicts).any(|f| f.outcome == Pass))

## One hidden release. `id` is the alias of a package (R-C7) or the compiler id. `version` is `Err(None)` for a compiler. `fix_name` names it in the version line (R-C20: `owner/repo` for a new entry, else the alias).
## `repo` is the `owner/repo` of the exclude line (the pattern of R-C15 for a compiler). `compiler` marks the compiler form of the lines and of the fix line.
## Slice 343 (Design Q744): `state` is the case of R-C18: `Fit` (1a), `NotProbed` (1b), `ProbeFailed` (2f), `NotChecked` (2).
Entry : { id : Str, version : Try(Str, [None]), fix_name : Str, repo : Str, published_at : U64, state : State, compiler : Bool }

State : [Fit, NotProbed, ProbeFailed, NotChecked]

# Case 1 (1a or 1b): the release fits.
fits : Entry -> Bool
fits = |e| e.state == Fit or e.state == NotProbed

entry_of : Pick.Slot, Index.Candidate, State -> Entry
entry_of = |slot, c, state| {
	repo = match c.ident.name {
		Ok(name) => name
		Err(_) => slot.id
	}
	fix_name = match slot.current {
		Ok(_) => slot.id
		Err(None) => repo
	}
	{ id: slot.id, version: Ok(c.ident.version), fix_name, repo, published_at: c.published_at, state, compiler: Bool.False }
}

## Case 1: the hidden release of the slot that is in the tuple of the rerun, or no row (the tuple took a visible release).
fitting : { at : U64, slot : Pick.Slot, releases : List(Index.Candidate) }, List(Pick.Chosen), State -> Try(List(Entry), [NoRow])
fitting = |row, chosen, state| match chosen.get(row.at) {
	Ok(c) => match row.releases.find_first(|r| r.url == c.url) {
		Ok(r) => Ok([entry_of(row.slot, r, state)])
		Err(_) => Err(NoRow)
	}
	Err(_) => Err(NoRow)
}

## Case 2f: the hidden release `c` of the row is in the tuple `tuple` of the header facts.
in_tuple : { at : U64, slot : Pick.Slot, releases : List(Index.Candidate) }, List(Pick.Chosen), Index.Candidate -> Bool
in_tuple = |row, tuple, c| match tuple.get(row.at) {
	Ok(chosen) => chosen.url == c.url
	Err(_) => Bool.False
}

## Step 4: one group of the compilers, newest first. When one fits, only the compilers that fit.
compiler_group : List(NoTupleAge.Compiler) -> List(List(Entry))
compiler_group = |all| {
	fit = all.keep_if(|c| c.fits)
	kept = if (fit.is_empty()) all else fit
	sorted = kept.sort_with(|a, b| if (a.published_at > b.published_at) Before else if (a.published_at < b.published_at) After else Same)
	state_of = |c| if c.fits {
		if (c.probed) Fit else NotProbed
	} else {
		if (c.probed) ProbeFailed else NotChecked
	}
	[sorted.map(|c| { id: c.id, version: Err(None), fix_name: c.id, repo: Age.compiler_name(c.id), published_at: c.published_at, state: state_of(c), compiler: Bool.True })]
}

## R-C18: the lines of one slot. Case 2 shows the 3 newest, then each case 2f release that the cut hid (Design Q747 (3)), in the newest-first order of the group.
## Then `and <N> more hidden by min-release-age`, where N counts only the releases with no line.
lines_of : List(Entry), OracleBase.Input -> List(Str)
lines_of = |group, step| {
	kept = group.map_with_index(|e, i| (e, i)).keep_if(|(e, i)| i < 3 or e.state == ProbeFailed).map(|(e, _)| e)
	shown = kept.map(|e| line_of(e, step))
	more = group.len() - kept.len()
	if (more == 0) shown else shown.append("  and ${more.to_str()} more hidden by min-release-age")
}

line_of : Entry, OracleBase.Input -> Str
line_of = |e, step| {
	name = match e.version {
		Ok(version) => "${e.id} ${version}"
		Err(None) => e.id
	}
	age = Age.age_text(if (step.now > e.published_at) step.now - e.published_at else 0)
	setting = Age.setting_text(step.min_age)
	old_enough = minute_text(e.published_at + step.min_age)
	match e.state {
		Fit => "  ${name} fits, but it was released ${age} ago, less than min-release-age (${setting}) ago. It is old enough at ${old_enough} UTC."
		NotProbed => "  ${name} should fit (not probed), but it was released ${age} ago, less than min-release-age (${setting}) ago. It is old enough at ${old_enough} UTC."
		ProbeFailed => "  ${name} was released ${age} ago, less than min-release-age (${setting}) ago. It does not fit (a probe failed)."
		NotChecked => "  ${name} was released ${age} ago, less than min-release-age (${setting}) ago. It is not checked."
	}
}

## `YYYY-MM-DD HH:MM` in UTC.
minute_text : U64 -> Str
minute_text = |seconds| Str.from_utf8_lossy(Clock.format_utc(seconds).to_utf8().take_first(16)).replace_each("T", " ")

## R-C20: the command lines of the fix block (the version line, then the compiler lines), with no `fix: ` or `or ` prefix. Case 1 (1a and 1b) only.
command_texts : [Add, Install, Update, Upgrade], List(Entry) -> List(Str)
command_texts = |command, entries| {
	verb = match command {
		Add => "add"
		Install => "install"
		Update => "update"
		Upgrade => "upgrade"
	}
	names = entries.keep_if(|e| fits(e) and !e.compiler).keep_oks(|e| e.version.map_ok(|v| "${e.fix_name}@${v}"))
	version_line = if (names.is_empty()) [] else ["tln ${verb} ${Str.join_with(names, " ")}"]
	version_line.concat(entries.keep_if(|e| fits(e) and e.compiler).map(|e| "tln roc use ${e.id}, then run the command again"))
}

## R-C20: the settings line and the exclude lines, one for each repository, with no repeat.
settings_texts : List(Entry) -> List(Str)
settings_texts = |entries| {
	repos = entries.fold([], |seen, e| if (seen.contains(e.repo)) seen else seen.append(e.repo))
	["set min-release-age in [resolution] of talon.toml, or in config.toml (R-C7)"].concat(repos.map(|repo| "add ${repo} to min-release-age-exclude (R-C11)"))
}

## R-C21: one row of `hidden_by_age`.
json_of : Entry, U64 -> JsonDoc
json_of = |e, min_age| JsonDoc.Obj([
	("id", JsonDoc.Text(e.id)),
	(
		"version",
		match e.version {
			Ok(v) => JsonDoc.Text(v)
			Err(None) => JsonDoc.Null
		},
	),
	("published_at", JsonDoc.Text(Clock.format_utc(e.published_at))),
	("old_enough_at", JsonDoc.Text(Clock.format_utc(e.published_at + min_age))),
	(
		"fits",
		match e.state {
			Fit | NotProbed => JsonDoc.Flag(Bool.True)
			ProbeFailed => JsonDoc.Flag(Bool.False)
			NotChecked => JsonDoc.Text("not checked")
		},
	),
	("probed", JsonDoc.Flag(e.state == Fit or e.state == ProbeFailed)),
])
