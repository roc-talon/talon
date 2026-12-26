import BuildSkip
import Closure
import Consent
import Fail
import Fx
import IntentEdit
import Ladder
import Lags
import Locked
import PatchApply
import Pick
import Pin
import Prompt
import ResolveBase
import ShareHook
import Vars

Request : ResolveBase.Request

Loaded : ResolveBase.Loaded

Edit : ResolveBase.Edit

Pair : ResolveBase.Pair

Rename : ResolveBase.Rename

Ran : ResolveBase.Ran

## The last steps of the flow of `install`, `update` and `add` (slice 036b3: split from `InstallFlow`): the report of the moves and the prompt, the ladder, and the write of the files. Command code.
InstallWrite :: [].{

	# Slice 043 (R-PA5, R-CC7): the new `base` of each rebased patch is an edit of the `[patch]` table of its `talon.toml`. It is in the same second read, the same check and the same write as the keys (the span of the check is the value of the key of the alias in `[patch]`).
	# The second read, the check of R-CC7 and the write, in the order of `Guard.check_all` (Talon first). It gives the files that changed, in the order of the write.
	# With `--dry-run` there is no read and no write: it gives each file of the plan. The lines of the files are printed in both cases (R-LF4).
	write! : Fx, ResolveBase.Request, Loaded, List(Edit), List(Pair), List(Rename), PatchApply.Done => Try(List(Str), Fail)
	write! = |fx, request, loaded, edits, pairs, renames, patch| {
		header_files = loaded.members.keep_if(|m| edits.any(|e| e.file == m.file)).map(|m| m.file)
		toml_files = pairs.map(|p| p.path).concat(renames.map(|r| r.path)).concat(patch.rebased.map(|r| r.toml)).fold([], |found, path| if (found.contains(path)) found else found.append(path))
		paths = header_files.concat(toml_files)
		if (paths.is_empty()) return Ok([])
		if (request.dry_run) Ok(paths) else changed_files!(fx, loaded, { header_files, paths, edits, pairs, renames, rebased: patch.rebased })
	}

	## Slice 255 (Design Q635, D1 strict): the lines of the files (R-LF4), printed by the command after `write!` and after the audit lines.
	report! : Fx, Loaded, List(Edit), List(Pair), List(Rename), List(Str), List(Str) => {}
	report! = |fx, loaded, edits, pairs, renames, touched, anchors| {
		header_files = loaded.members.keep_if(|m| edits.any(|e| e.file == m.file)).map(|m| m.file)
		for path in header_files {
			if touched.contains(path) {
				# Slice 299 (R-PD19): the line of the new header comes before the lines of the file, also with `--dry-run`.
				if InstallWrite.adds_header(loaded, edits, path) {
					fx.out!("${Locked.header_line(path)}\n")
				}
				fx.out!("${path}\n")
				for e in edits.keep_if(|e| e.file == path) {
					fx.out!("  ${e.line}\n")
				}
			}
		}
		for p in pairs {
			if touched.contains(p.path) {
				fx.out!("${p.path}: ${table_prefix(p)}${p.key} = \"${p.value}\"${was_text(loaded, p)}\n")
			}
		}
		# Slice 262b (B9, R2): the anchor notes follow the `talon.toml` lines.
		for text in anchors {
			fx.out!("note: ${text}\n")
		}
		for r in renames {
			if touched.contains(r.path) {
				fx.out!("${r.path}: key ${r.from} -> ${r.to}\n")
			}
		}
	}

	## R-OV3 (slice 350, Design Q751 (3)): one note for each key that the writes and the renames take out of `[overrides]` (`IntentEdit.apply`, `rename`). Also with `--dry-run`.
	override_notes : Loaded, List(Pair), List(Rename) -> List(Str)
	override_notes = |loaded, pairs, renames| pairs.keep_if(|p| p.?table != Ok(Overrides)).map(|p| (p.path, p.key))
		.concat(renames.map(|r| (r.path, r.to)))
		.keep_if(|(path, key)| IntentEdit.table_spans({ text: ResolveBase.loaded_text(loaded, path), keys: [{ table: Overrides, key }] }) != [""])
		.fold(ResolveBase.no_names, |found, (_, key)| if (found.contains(key)) found else found.append(key))
		.map(|key| "talon.toml: removed [overrides] ${key}: [dependencies] now holds it")

	## Slice 299 (R-PD19, Design Q707): the edits of `path` add the header `app [main!] {}` to its text of the first read (`Locked.adds_header`).
	adds_header : Loaded, List(Edit), Str -> Bool
	adds_header = |loaded, edits, path| Locked.adds_header({ text: ResolveBase.loaded_text(loaded, path), ops: edits.keep_if(|e| e.file == path).map(|e| e.op) })

	## Slice 299 (R-PD19, R-J3): the `--json` field `header_added`: the edits of a file in `touched` (written, or planned with `--dry-run`) add the header.
	header_added : Loaded, List(Edit), List(Str) -> Bool
	header_added = |loaded, edits, touched| touched.any(|path| InstallWrite.adds_header(loaded, edits, path))

	# R-SP16, R-SP17, R-SP26, R-NI3: the report of the moves on stderr, then the prompt. It is the last step before the write. `--dry-run` asks nothing. No: exit 13.
	confirm_moves! : Fx, ResolveBase.Request, List(Consent.Move) => Try({}, Fail)
	confirm_moves! = |fx, request, moves| {
		if (moves.is_empty()) return Ok({})
		consent = Consent.move_held(moves)
		fx.err!(consent.report)
		if (request.dry_run) return Ok({})
		done = match Prompt.ask!(fx, consent.prompt, { mode: request.prompt.mode, yes: request.prompt.yes, quiet: request.prompt.quiet, flag: request.prompt.allow_moves }) {
			Ok(d) => d
			Err(fail) => return Err({ ..fail, details: Ok(consent.details) })
		}
		if (done.answer == Yes) Ok({}) else Err(Consent.declined(moves))
	}

	# Slice 006: the place of the probe ladder in the flow (Resolution 4, R-LD4, R-LD5, R-PH9, R-PH10): after the choice and before the write, when a header changes (R-AL6).
	# `facts.changes` are the planned changes of the headers (the pin write is not a change that makes the ladder run). `facts.decision` is the `Pin.decide` of `finish!`. `facts.news` are the wants
	# and the new names, in the order of the slots after `facts.scoped`.
	#
	# | Case | What the body does |
	# | --- | --- |
	# | `request.no_check` (R-BL6, R-LF3) | No `Fx` call. Prints `check: skipped` (a proposal, TW24) and gives `Skipped` for both steps. A pin is not written (`Pin.decide`, R-H6). |
	# | Else | Builds `Ladder.run!` input: one `Ladder.Member` for each member file in `facts.changes` (its `kind` and its text from `loaded`, its `ops` from the changes and from the pin write of `facts.decision.writes`), the `Ladder.Owner` of each hash of the candidate header (the uses of `facts.scoped` and the chosen URLs, with `Vars` names), `moved` (the chosen values that move: `Pick.Chosen.change` is `Move` and the new ones), `path_roc` is `request.compiler`, `held` is `facts.decision.held`, `roots` is `request.roots`. Calls `Ladder.run!`. The probes are 3 for an app and 2 for a package or a platform (D12). |
	ladder! : Fx, ResolveBase.Request, Loaded, { scoped : List(Vars.Scoped), news : List({ name : Str, is_platform : Bool }), chosen : List(Pick.Chosen), changes : List(Edit), decision : Pin.Decision, closures : List({ file : Str, walked : Closure.Walked }), probed : ResolveBase.Probed, candidate : Try(Str, [None]), patch : PatchApply.Done, headers : List({ hash : Str, kind : [Package, Platform, App], names : List(Str) }) } => Try({ ran : Ran, built : List(Fail.Built) }, Fail)
	ladder! = |fx, request, loaded, facts| {
		if request.no_check {
			fx.out!("check: skipped\n")
			Ok({ ran: { probes: 0, downloads: 0, check: Skipped, build: Skipped, notes: [] }, built: [] })
		} else {
			rows = ResolveBase.owner_rows(facts.scoped, facts.news, facts.chosen)
			files = facts.changes.map(|e| e.file).fold(ResolveBase.no_names, |found, file| if (found.contains(file)) found else found.append(file))
			members = files.keep_oks(|file| ladder_member(loaded, facts.changes, facts.decision, facts.patch, file))
			done = Ladder.run!(
				fx,
				{
					roots: request.roots,
					now: request.now,
					path_roc: request.compiler,
					# Slice 277b2 (Q277-6 (a)): the probes of a run that the setting `safe-roc` mapped run on the twins.
					held: ResolveBase.probe_id(
						request,
						match facts.candidate {
							Ok(id) => id
							Err(None) => facts.decision.held ?? ""
						},
					),
					members,
					owners: rows.map(|r| r.owner),
					moved: rows.keep_if(|r| r.moved).map(|r| r.owner),
					downloads: ResolveBase.ladder_downloads_in(request, loaded),
					cwd: request.?cwd ?? "",
					probe: ResolveBase.probe_settings(request, loaded),
					no_probe: request.probe.no_probe,
					closures: facts.closures,
					loop: { started: facts.probed.started, looked: facts.probed.looked, checks: facts.probed.checks, count: facts.probed.count, base: loop_base(facts.candidate, facts.decision).map_ok(|id| ResolveBase.probe_id(request, id)), answer: ResolveBase.answer_of(request), share: ShareHook.ran_of(request, { notes: Bool.False, second: facts.probed.second }).map_ok(|ran| { ..ran, headers: facts.headers }) },
				},
			)?
			# Slice 218 (R-SM1): the builds of step 3 for the smoke build, in `built`.
			Ok({
				ran: {
					probes: done.probes,
					downloads: done.downloads,
					check: Passed,
					build: BuildSkip.state({ apps: members.count_if(|m| m.kind == App), skipped: done.skipped }),
					notes: done.notes,
				},
				built: done.built,
			})
		}
	}
}

# Slice 039 (R-BL3): with a new compiler as the candidate, the baseline check runs on the compiler H of the header.
loop_base : Try(Str, [None]), Pin.Decision -> Try(Str, [None])
loop_base = |candidate, decision| match candidate {
	Ok(_) => decision.held.map_err(|_| None)
	Err(None) => Err(None)
}

# Q6 (a) of slice 038: a toml line of a key that had another value ends with ` (was "<old>")`.
# Slice 352 (CLI R-AD40): for a key of `[overrides]` the old value is the value of that key in `[overrides]`.
was_text : Loaded, Pair -> Str
was_text = |loaded, p| {
	old_value = match p.?table {
		Ok(Overrides) => override_was(loaded, p)
		_ => Lags.was({ members: loaded.members, path: p.path, key: p.key })
	}
	match old_value {
		Ok(old) => if (old == p.value) "" else " (was \"${old}\")"
		Err(None) => ""
	}
}

# Slice 352 (CLI R-AD40): the value of a key of `[overrides]` as written (`<name>@<range>`, or the range).
override_was : Loaded, Pair -> Try(Str, [None])
override_was = |loaded, p| match loaded.members.keep_oks(|m| m.toml).find_first(|t| t.path == p.path) {
	Ok(t) => match t.intent.overrides.find_first(|d| d.key == p.key) {
		Ok(d) => Ok(
			match d.name {
				Ok(name) => "${name}@${d.range}"
				Err(None) => d.range
			},
		)
		Err(_) => Err(None)
	}
	Err(_) => Err(None)
}

# Slice 352 (CLI R-AD40, TW24): the line of a key of `[overrides]` has `[overrides] ` before the key.
table_prefix : Pair -> Str
table_prefix = |p| match p.?table {
	Ok(Overrides) => "[overrides] "
	_ => ""
}

# A member file with its header text and the edits for the candidate: the planned changes, and the pin that the command writes after the check (R-RP3).
ladder_member : Loaded, List(Edit), Pin.Decision, PatchApply.Done, Str -> Try(Ladder.Member, [NoMember])
ladder_member = |loaded, changes, decision, patch, file| match loaded.members.find_first(|m| m.file == file) {
	Ok(m) => Ok({
		file,
		kind: m.locked.kind,
		text: ResolveBase.loaded_text(loaded, file),
		ops: changes.keep_if(|e| e.file == file).map(|e| e.op).concat(decision.writes.keep_if(|w| w.file == file).map(|w| Pin(w.id))),
		patch: PatchApply.member(patch, file),
		target: ResolveBase.member_target(m),
	})
	Err(_) => Err(NoMember)
}

# Reads each file again, checks it (R-CC7), and writes the files that change with one `write_atomic!` call. The rename of the keys is after the key writes.
changed_files! : Fx, Loaded, { header_files : List(Str), paths : List(Str), edits : List(Edit), pairs : List(Pair), renames : List(Rename), rebased : List(PatchApply.Rebased) } => Try(List(Str), Fail)
changed_files! = |fx, loaded, plan| {
	now_texts = plan.paths.map2(fx.read_files!(plan.paths), |path, result| (path, result))
	var $files = no_files
	var $edited = no_edited
	for (path, result) in now_texts {
		is_header = plan.header_files.contains(path)
		read = ResolveBase.loaded_text(loaded, path)
		now = match result {
			Ok(text) => text
			Err(NotFound) => if (is_header) return Err(Fail.new(Environment, "cannot read ${path}")) else ""
			Err(_) => return Err(Fail.new(Environment, "cannot read ${path}"))
		}
		ops = plan.edits.keep_if(|e| e.file == path).map(|e| e.op)
		mine = plan.pairs.keep_if(|p| p.path == path)
		renames = plan.renames.keep_if(|r| r.path == path)
		keys = mine.map(|p| p.key).concat(renames.map(|r| r.from))
		# Slice 352 (CLI R-AD40): the full name of a short key of `[overrides]` stays in `[overrides]` (`IntentEdit.set_values`); the other keys go in `[dependencies]` (`IntentEdit.apply`).
		writes = mine.keep_if(|p| p.?table != Ok(Overrides)).map(|p| { key: p.key, value: p.value })
		kept_writes = mine.keep_if(|p| p.?table == Ok(Overrides)).map(|p| { table: Overrides, key: p.key, value: p.value })
		rebased = plan.rebased.keep_if(|r| r.toml == path)
		# R-OV3, R-CC7: the `[overrides]` keys that the writes and the renames take out are spans that Talon changes.
		override_keys = mine.map(|p| p.key).concat(renames.map(|r| r.to)).map(|key| { table: Overrides, key })
		patch_keys = rebased.map(|r| { table: Patch, key: r.entry.alias })
		spans_of = |text| if (is_header) Locked.spans({ text, ops }) else IntentEdit.spans({ text, keys }).concat(IntentEdit.table_spans({ text, keys: override_keys.concat(patch_keys) }))
		spans_read = spans_of(read)
		spans_now = spans_of(now)
		new = if (is_header) Locked.edit({ path, text: now, ops })? else with_bases(path, IntentEdit.rename({ path, text: IntentEdit.set_values({ path, text: IntentEdit.apply({ path, text: now, writes })?, writes: kept_writes })?, renames: renames.map(|r| { from: r.from, to: r.to }) })?, rebased)?
		$files = $files.append({ path, read, now, spans_read, spans_now })
		$edited = $edited.append({ path, now, new })
	}
	ResolveBase.write_checked!(fx, { files: $files, edited: $edited })
}

no_files : List({ path : Str, read : Str, now : Str, spans_read : List(Str), spans_now : List(Str) })
no_files = []

no_edited : List({ path : Str, now : Str, new : Str })
no_edited = []

# R-PA5: the new `base` of each rebased patch of the file, an edit of its `[patch]` entry (`IntentEdit.add_patch` replaces the entry where it is).
with_bases : Str, Str, List(PatchApply.Rebased) -> Try(Str, Fail)
with_bases = |path, text, rebased| rebased.fold_try(text, |now, r| IntentEdit.add_patch({ path, text: now, alias: r.entry.alias, entry: r.entry.path, base: r.hash }))
