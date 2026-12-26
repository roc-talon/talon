import records.Closure as Wire
import records.Index as WireIndex
import Add
import ClosureIndex
import ClosureRequest
import Consent
import Fail
import Fallback
import Fx
import FullName
import Help
import Ident
import Index
import IndexQuery
import Lags
import LogSnapshot
import Lookup
import Nightlies
import NightlyFlow
import NightlyPlan
import NoTupleAge
import Oracle
import OracleBase
import Pick
import PickAsk
import PickIndex
import PickLoop
import PickMoves
import PrivacyGuard
import Prompt
import Ref
import ResolveBase
import SafeRoc
import Scope
import SuccessorFlow
import UnknownValues
import Vars

Loaded : ResolveBase.Loaded

Settings : ResolveBase.Settings

Rename : ResolveBase.Rename

Candidates : ResolveBase.Candidates

Asked : ResolveBase.Asked

Picked : ResolveBase.Picked

## The pick of `install`, `update`, `add` and `verify`: the names, the scope, the index and the oracle loop (steps 2 to 7 of `Resolve.install!`). Split from `Resolve` in slice 010.
## Slice 036b: `prepare!` is the part that runs once (the names, the scope, the index). `search!` is the oracle loop (`PickLoop.run!`) with the second search of a held move. The install flow calls `search!` again when the ladder drops a tuple (R-AL6).
PickFlow :: [].{

	## What `search!` needs: the result of `prepare!`. `input` is the input of the first search, `setup` has the probe rounds' settings (`held` is `Err(None)` for no probe).
	## Slice 206b: `request` is the request of the rest of the run: with a registry (`registry` is `Read`), its `index` is the `Answer` of the first closure query.
	Ready : {
		request : ResolveBase.Request,
		loaded : Loaded,
		settings : Settings,
		snapshot : Try(U64, [None]),
		scoped : List(Vars.Scoped),
		asked : Asked,
		stale : { live : List(Vars.Want), renames : List(Rename) },
		found : List(Candidates),
		known : List(Str),
		prepared : ResolveBase.Prepared,
		input : PickLoop.Input,
		setup : PickLoop.Setup,
		second : Try(PickFlow.Second, [None]),
		yanked : List({ name : Str, count : U64, groups : List({ form : Str, series : Str, count : U64 }) }),
		follows : List(SuccessorFlow.Follow),
	}

	## Slice 206d2 (Registry R-AP16 second query, R-AP19, Design Q403, Q404, Q460): what the second closure query of a held move needs, from the first query of a run with a registry. `Err(None)` with no registry answer.
	## `first` is the answer that the first search used (the answer of `UnknownValues.settle!`, not hidden), `compilers` the window of the first request, `keep` its `hashes`, `user` the N of `--snapshot log:N`, `anchors` the anchor URLs (R-DI11).
	Second : { origin : Str, first : Wire.Answer, compilers : Try(List(Wire.Window), [None]), keep : List(Str), user : Try(U64, [None]), anchors : List(Str), source : Str }

	## Slice 039: `free` are the values of the compiler slot (`NightlyFlow.Plan.free`). Slice 039b: `optional` are the optional compilers (`NightlyFlow.Plan.optional`). Slice 039c: `newest` is N (`NightlyFlow.Plan.newest`).
	prepare! : Fx, ResolveBase.Request, Loaded, { vars : List(Vars.Var), wants : List(Vars.Want) }, Settings, Try(U64, [None]), Try(Str, [None]), Try(List(Str), [Held]), Try(Str, [NoneKnown]), { ids : List(Str), sizes : List({ id : Str, size : U64 }) } => Try(PickFlow.Ready, Fail)
	prepare! = |fx, asked_request, loaded, built, settings, snapshot, held, free, newest, optional| {
		# Slice 352 (CLI R-AD34, Design R-I8, Q753): the short keys of `talon.toml` go in the one `?short=` request of the names. A want of the member with the key of a new name is not sent: slice 351 takes it out (`Vars.wants_of_add` row 1).
		current = asked_request.project.file ?? ""
		added = PickAsk.add_keys(asked_request, loaded)
		sent = if (asked_request.command == Install) Vars.short_keys(built.wants.keep_if(|w| !(w.members.contains(current) and added.contains(w.key)))) else []
		got = PickAsk.asked!(fx, asked_request, loaded, built.vars, sent)?
		asked_fresh = got.asked
		# R-RG9: after a fall back the run is `direct` (no registry query, no share send).
		request = ResolveBase.routed(asked_request, asked_fresh.fell)
		# A named header entry is moved as `update X@sel` does it (R-AD22).
		command = match request.command {
			Upgrade => if (NightlyPlan.scope(request.names).who == None) NightlyOnly else Upgrade
			Install => if (asked_fresh.names.is_empty()) Install else Update
			Update => Update
		}
		everyone = Vars.scope_with({
			command,
			names: asked_fresh.names,
			fixed: request.fixed,
			selectors: asked_fresh.picks.keep_oks(|p| PickAsk.range_of_selector(p.selector).map_ok(|range| { alias: p.alias, range })),
			vars: built.vars,
			overridden: loaded.members.join_map(
				|m| match m.toml {
					Ok(t) => t.intent.overrides.keep_if(|o| !t.intent.deps.any(|d| d.key == o.key)).map(|o| { file: m.file, alias: o.key })
					Err(NoToml) => []
				},
			),
		})?
		# `--platform` replaces the platform entry, so the old platform is no variable of the pick (R-AD31).
		scoped = if (request.add.as_platform and !asked_fresh.fresh.is_empty()) everyone.keep_if(|s| !s.variable.is_platform) else everyone
		# Slice 206d (reading 6, Design Q462): with a registry the `direct` text of a `Fixed` host (R-DI11) is not printed. With the `Offline` index it prints `<alias>: fixed: not in the registry index` (Design Q465).
		registry = match (request.registry, request.index) {
			(Read(_), _) | (_, Offline(_)) => Bool.True
			_ => Bool.False
		}
		for s in scoped {
			match s.note {
				Ok(_) if registry and s.variable.host != Indexed => {
					# Design Q465: offline, a value of another host prints the line of R-AP28, as online (online it comes from `settle!`).
					match request.index {
						Offline(_) => fx.out!("${s.variable.uses.first().map_ok(|u| u.alias) ?? ""}: fixed: not in the registry index\n")
						_ => {}
					}
				}
				Ok(note) => fx.out!("${note}\n")
				Err(None) => {}
			}
		}
		# Slice 351 (CLI R-AD39, Design Q752): a want of the member with the key of a new name is that new name (row 1), or a stop (rows 2 and 3), before any registry or GitHub request.
		# Slice 352 (Design R-I8, Q753 (1)): a short key with one match goes on as a key with that full name, before the checks of slice 351.
		matched = Vars.with_matches(loaded.members, built.wants, got.matches)
		wants = Vars.wants_of_add(matched, asked_fresh.fresh.map(|f| { name: f.name, key: f.key, range: f.range }), request.project.file ?? "")?
		# Slice 352 (CLI R-AD40): the full name of each short key with one match that stays a want, written with the other keys.
		asked = { ..asked_fresh, keys: Vars.full_name_writes(built.wants, got.matches).keep_if(|k| wants.any(|w| w.key == k.key and w.from.starts_with("${k.path}:"))) }
		stale = live_wants!(fx, request, wants)?
		known = built.vars.join_map(|v| v.uses.map(|u| u.url))
		# Slice 206f (R-AD35, R-AD36, R-AD37, Design Q545): a new full name is read from the registry (R-AP1) before the first closure query: the group of the query is known only after that read.
		# Slice 347 (Design R-I8, Q748-1, Q748-5): with a registry each live want (a key of `[dependencies]` or `[overrides]` that no header has) takes the lookup of `tln add`: the R-AP1 read, the guard, the ingest on a 404,
		# and the group of R-AD35 step 5 with the range of the key in the closure query. The wants come after the new names of `add` and `install <names>`.
		# `direct` and `--offline` keep the path of `Index.new_entry` on the full release list (Q748-2): no item for a want there.
		want_fresh = match request.registry {
			Read(_) => stale.live.keep_oks(fresh_of_want)
			_ => []
		}
		fresh_all = fresh_items!(fx, request, asked.fresh.concat(want_fresh), known, !asked.answered)?
		fresh = { ..fresh_all, fresh: fresh_all.fresh.take_first(asked.fresh.len()) }
		grouped = with_groups(stale.live, fresh_all.fresh.drop_first(asked.fresh.len()))
		# R-RG9: after a fall back the run is `direct`.
		routed = { ..ResolveBase.routed(request, fresh.fell), told: fresh.told }
		# Slice 328 (R-DT5): a failure keeps the ingests that the registry accepted before it.
		kept = |fail| Fail.with_ingested(fail, routed.?told ?? [])
		queried = query!(fx, routed, loaded, IndexQuery.groups(scoped).concat(fresh.items), !asked.answered and !fresh.answered).map_err(kept)?
		told_all = |fail| Fail.with_ingested(fail, queried.request.?told ?? [])
		# Slice 206d2 (R-SP23, R-DI11): a fixed anchor of the closure answer is never movable.
		held_anchors = IndexQuery.held_anchors({ scoped, anchors: queried.anchors })
		free_names = scoped.keep_if(|s| s.free).keep_oks(|s| s.variable.name.map_err(|_| None))
		want_names = stale.live.keep_oks(|w| w.name.map_err(|_| None))
		repos = free_names.concat(want_names).concat(asked.fresh.map(|f| f.name)).fold(ResolveBase.no_names, |found, name| if (found.contains(name)) found else found.append(name))
		counted = PickIndex.counted!(fx, queried.request, repos, known).map_err(told_all)?
		# Slice 252 (R-PU28, Design Q632): a named entry whose repository has a successor follows it (`SuccessorFlow.follow!`): the variable gets the name and the URL form of the successor, and the index of the run gets its releases.
		(keep, user) = match queried.second {
			Ok(q) => (q.keep, q.user)
			Err(None) => ([], Err(None))
		}
		followed = SuccessorFlow.follow!(fx, queried.request, { scoped: held_anchors, asked, found: counted.found, known, entries: loaded.members.join_map(|m| m.locked.rows.map(|r| r.value)), kept: counted.repos, keep, user }).map_err(told_all)?
		# R-DI12: the line of the kept copies, after the follow (a failure of the follow is the only text, Q252-8).
		PickIndex.cached_line!(fx, counted.oldest)
		indexed = followed.request
		held_scope = followed.scoped
		found = anchored(followed.found, queried.anchors)
		offline_notes!(fx, indexed, held_scope, found)
		# Slice 347 (R-DI6, Design Q748-3, Q748-4): the prefixed stop and the note of each want, before the header reads.
		live = PickIndex.want_checked(grouped, found).map_err(told_all)?
		prepared = PickIndex.prepare!(fx, indexed, loaded, fresh.fresh, found).map_err(told_all)?
		input = PickIndex.slots_of(held_scope, live, found, asked, prepared.rows, settings, snapshot, PickAsk.unmanaged_of(loaded, asked, request.project.file ?? ""), request.project.file ?? "")
		setup = { held, free, newest, movable: Err(None), optional, probes: if (request.probe.no_probe) Off else Allowed, settings: ResolveBase.probe_settings(request, loaded), members: loaded.members.map(|m| { file: m.file, kind: m.locked.kind, text: ResolveBase.loaded_text(loaded, m.file), target: ResolveBase.member_target(m) }) }
		Ok({ request: indexed, loaded, settings, snapshot, scoped: held_scope, asked, stale: { ..stale, live }, found, known, prepared, input, setup, second: queried.second, yanked: counted.yanked, follows: followed.follows })
	}

	## Slice 206e2 (R-AP16, R-AP74, R-RG4, R-DI1, R-CM6): the first closure query of a command that only reports (`tln outdated`), with its `groups` (`IndexQuery.report_groups`) and the window of `request` (`Report`).
	## The calls of `query!` (the guard, one query, `settle!`). The result is the request with the index of the answer. A request that is not `Read`: as it is (no call).
	report_query! : Fx, ResolveBase.Request, Loaded, List(ClosureRequest.Group) => Try(ResolveBase.Request, Fail)
	report_query! = |fx, request, loaded, groups| Ok(query!(fx, request, loaded, groups, Bool.True)?.request)

	## The oracle loop of the first search, and the second search of a held move (R-SP16, R-DI1). `state` has what the command read and probed before: the first call has `PickLoop.start`, the call after a dropped tuple has the facts, the count and the dropped tuples.
	search! : Fx, ResolveBase.Request, PickFlow.Ready, PickLoop.State => Try(Picked, Fail)
	search! = |fx, request, ready, state| {
		failed = |fail| with_close_versions(with_yanked_count(fail, { index: request.index, scoped: ready.scoped, asked: ready.asked, known: ready.known, yanked: ready.yanked }), { scoped: ready.scoped, asked: ready.asked, found: ready.found })
		searched = match PickLoop.run!(fx, request, ready.input, ready.setup, state) {
			Ok(c) => { looped: c, moves: [], found: ready.found }
			Err(stuck) => {
				# Slice 328 (R-C17 to R-C21, Design Q733): the releases that `min-release-age` hid, for the search that failed last.
				aged! = |fail, input, setup, last, moved_hidden| age_hidden!(fx, request, { ready, setup, probed: last.probed, moved_hidden }, fail, PickLoop.step_of(request.now, input, setup, { facts: last.facts, paths: last.paths, probed: last.probed }))
				if (!PickMoves.second_wanted(stuck.fail, ready.scoped)) return Err(aged!(failed(stuck.fail), ready.input, ready.setup, stuck, []))
				# R-SP16, R-DI1: the second search of a held move. The index of the movable groups is read once, in the order of the slots. The facts of the first search stay (R-AL8).
				moved = second_index!(fx, request, ready, stuck.probed.second)?
				again = {
					..PickIndex.slots_of(ready.scoped, ready.stale.live, moved.found, ready.asked, ready.prepared.rows, ready.settings, ready.snapshot, PickAsk.unmanaged_of(ready.loaded, ready.asked, request.project.file ?? ""), request.project.file ?? ""),
					second: Bool.True,
				}
				held = held_nightly!(fx, request, ready, stuck)
				match PickLoop.run!(fx, moved.request, again, held.setup, { facts: stuck.facts, paths: stuck.paths, probed: { ..held.probed, second: moved.second, domain: wider(moved.request.index, held.probed.domain) } }) {
					Ok(c) => { looped: c, found: moved.found, moves: PickMoves.moves_of({ scoped: ready.scoped, slots: again.slots, chosen: c.chosen, facts: c.facts }).concat(roc_moves(ready, { slots: again.slots, setup: held.setup }, c)) }
					Err(second) => if (second.fail.kind == NoTuple) return Err(aged!(failed(stuck.fail), again, held.setup, second, held.hidden)) else return Err(second.fail)
				}
			}
		}
		looped = searched.looped
		# Slice 252 (Q252-3): a followed entry that kept its old value stops the command (exit 2).
		SuccessorFlow.check(ready.follows, looped.chosen.map(|c| { id: c.id, url: c.url }))?
		# R-UP2: only `upgrade` reports the variables that did not get their newest release.
		lags = match request.command {
			Upgrade => Lags.of({
				slots: ready.input.slots,
				chosen: looped.chosen,
				facts: looped.facts,
				now: request.now,
				min_age: ready.settings.min_age,
				exclude: ready.settings.exclude,
				snapshot: ready.snapshot,
				compiler: looped.nightly,
				checks: looped.probed.checks,
				used: looped.probed.used,
			}).concat(nightly_lags(ready, looped))
			_ => []
		}
		Ok({
			facts: { scoped: ready.scoped, wants: ready.stale.live, asked: ready.asked, prepared: ready.prepared, renames: ready.stale.renames, snapshot: ready.snapshot, known: looped.facts, paths: looped.paths, lags },
			chosen: looped.chosen,
			moves: searched.moves,
			nightly: looped.nightly,
			probed: looped.probed,
			found: searched.found,
		})
	}
}

# Slice 206f (R-AD35 steps 1 to 5, R-AD36, R-AD37, Design Q430, Q545): the registry read of each new full name of `add` and `install <names>` (`FullName.read!`, the guard included), in the order of the names, and the one item of the closure query for each (`FullName.closure_item`).
# A run with no registry (`direct`) makes no call and gives no item. `--offline` has the copies only (`Offline`: `read!` sends no request). A selector that keeps no release is `Add.no_release` (the text of `add`, with the close versions of the answer).
# `SourceBuild` and the compiler selectors do not reach here: `Ref.parse` stops them for `add` (`Scope.Install`).
# Slice 328 (R-DT5, Design Q733): `told` are the ingests that the registry accepted (`FullName.read_told!`), in the order of the names. A failure has them in `Fail.ingested`.
# Slice 345 (Design Q746): `fresh` are the new names, each with the `group` that step 5 chose and the note of R-DI6 from all rows of the R-AP1 answer that are not yanked and not withdrawn (no other request). In `direct`: the names as they are.
fresh_items! : Fx, ResolveBase.Request, List(ResolveBase.Fresh), List(Str), Bool => Try({ fresh : List(ResolveBase.Fresh), items : List(ClosureRequest.Group), fell : Try(Fallback.Fell, [None]), answered : Bool, told : List({ id : Str, version : Str }) }, Fail)
fresh_items! = |fx, request, fresh, known, first| {
	source = match (request.registry, request.index) {
		(Read(query), _) => Ok({
			origin: query.origin,
			snapshot: match query.snapshot {
				Log(n) => Ok(n)
				_ => Err(None)
			},
			source: query.source,
		})
		(_, Offline(origin)) => Ok({ origin, snapshot: Err(None), source: "" })
		_ => Err(Direct)
	}
	match source {
		Err(Direct) => Ok({ fresh, items: [], fell: Err(None), answered: Bool.False, told: [] })
		Ok(registry) => {
			var $items = no_items
			var $fresh = no_fresh
			var $told = no_told
			for f in fresh {
				typed = match f.selector {
					Ok(selector) => Ok({ selector, text: f.text })
					Err(None) => Err(None)
				}
				read = match FullName.read_told!(fx, { net: request.net, roots: request.roots, origin: registry.origin, version: Help.version, now: request.now, real: request.?real ?? request.now, offline: request.offline, name: f.name, selector: typed, snapshot: registry.snapshot, known, source: registry.source, send: Bool.False }) {
					Ok(got) => {
						$told = $told.concat(got.told)
						got.read
					}
					# R-RG9 (Design Q601): the full-name read is the first registry request of the run: no answer from the built-in default, the run goes on in `direct`.
					Err(fail) => {
						# R-RG9 row 2: only the first registry request of the run falls back. A later one (`$items` has an answer, or the short names had one) is exit 15.
						if (!first or !$items.is_empty()) return Err(Fail.with_ingested(fail, $told))
						return Ok({ fresh, items: [], fell: Ok(Fallback.decide!(fx, fail, registry.origin).map_err(|e| Fail.with_ingested(e, $told))?), answered: Bool.False, told: [] })
					}
				}
				match read {
					Found(releases) => match each_yanked_check(f, releases) {
						Err(fail) => return Err(Fail.with_ingested(fail, $told))
						Ok(_) => match FullName.closure_item({ releases, selector: f.selector, text: f.text, range: f.range }) {
							Ok(item) => {
								form = FullName.closure_form({ releases, selector: f.selector }) ?? item.group
								list = ClosureIndex.candidates({ releases: releases.releases.keep_if(|r| !r.yanked), artifacts: [], name: f.name })
								$items = $items.append(item)
								$fresh = $fresh.append({ ..f, group: { form, note: Index.forms_note({ name: f.name, list, form }) } })
							}
							Err(NoMatch) => return Err(Fail.with_ingested(no_match(f, FullName.successor_of(releases.repos, f.name), releases.releases.keep_if(|r| !r.yanked).map(|r| r.version)), $told))
						}
					}
					NoMatch => return Err(Fail.with_ingested(no_match(f, Err(None), []), $told))
					SourceBuild => return Err(Fail.new(Internal, "${f.name}: a source build is not read from the registry"))
				}
			}
			Ok({ fresh: $fresh, items: $items, fell: Err(None), answered: !$items.is_empty(), told: $told })
		}
	}
}

# Slice 347 (CLI R-AD35 step 5, Design Q748-1): a want with a full name as a new name of `tln add`: the selector and the range are the range of the key (`^1` gives `"range":"^1"` in the closure query).
fresh_of_want : Vars.Want -> Try(ResolveBase.Fresh, [Short(Str)])
fresh_of_want = |w| w.name.map_ok(|name| { name, selector: Ok(Range(w.range)), text: w.range, range: w.range, key: w.key, is_platform: Bool.False })

# Slice 347 (Design Q748-2): each want with a full name gets the `group` of its `Fresh` from `fresh_items!` (`fresh` has one item for each want with a full name, in order). A `Fresh` with no group (`direct`, a fall back) gives none.
with_groups : List(Vars.Want), List(ResolveBase.Fresh) -> List(Vars.Want)
with_groups = |wants, fresh| {
	var $left = fresh
	var $out = no_wants
	for w in wants {
		match (w.name, $left) {
			(Ok(_), [f, .. as rest]) => {
				$left = rest
				$out = match f.?group {
					Ok(group) => $out.append({ ..w, group })
					Err(_) => $out.append(w)
				}
			}
			_ => {
				$out = $out.append(w)
			}
		}
	}
	$out
}

no_items : List(ClosureRequest.Group)
no_items = []

no_fresh : List(ResolveBase.Fresh)
no_fresh = []

no_told : List({ id : Str, version : Str })
no_told = []

# Slice 328 (R-C17, Design Q733): only a failure of the solver (`Pick.step`: `no tuple works: ...`) names the releases that the age hid. A failure of the ladder (a probe, R-AL15) is not a failure of the facts that the rerun has.
# Before `NoTupleAge.explain`, a rerun with the age off that needs facts gets the facts that Talon has with no download and no network read (`PickLoop.known_facts!`), at most 8 rounds. A fact that Talon does not have stays unknown (case 2 of R-C18).
# Slice 343 (R-C17, R-C18, Design Q744): the rerun uses the recorded unit facts of the search (`probed.checks`, `NoTupleAge.rerun`). A free compiler slot (`setup.free`) is a slot of the rerun:
# each compiler of its domain that the age alone hides (`NightlyFlow.hidden`, over the list that the command read; no read here) fits when the rerun with that compiler finds a tuple. The probe verdict of the packages is on the newest compiler that fits, else on the held compiler.
# Slice 346 (Design Q747 (2)): the movable nightly of the second search of `upgrade X` is a slot of the rerun too: its hidden compilers are `moved_hidden` (installed only, `held_nightly!`; a nightly that is not installed stays out, Q733 (15b)).
# Slice 346 (Design Q747 (1)): before the rerun, `PickLoop.recorded!` loads the rank 1 facts and the rank 2 facts in memory of the pairs of the rerun (the held compiler and the hidden compilers). A rank 2 `fail` stops a tuple here only.
age_hidden! : Fx, ResolveBase.Request, { ready : PickFlow.Ready, setup : PickLoop.Setup, probed : ResolveBase.Probed, moved_hidden : List(Nightlies.Release) }, Fail, OracleBase.Input => Fail
age_hidden! = |fx, request, run, fail, step| {
	command = match request.command {
		Install => if ((request.?typed ?? "install") == "add") Add else Install
		Update => Update
		Upgrade => Upgrade
	}
	young = match (run.setup.free, run.setup.movable, run.probed.listed) {
		(Ok(_), Err(None), Ok(releases)) => NightlyFlow.hidden(request, { loaded: run.ready.loaded, settings: run.ready.settings }, { held: SafeRoc.written(run.setup.held ?? ""), snapshot: run.ready.snapshot, releases })
		(_, Ok(_), _) => run.moved_hidden
		_ => []
	}
	if fail.kind == NoTuple and fail.message.starts_with("no tuple works: ") and (!Pick.hidden(step).is_empty() or !young.is_empty()) {
		# The header facts of the rerun on the header facts alone, at most 8 rounds (slice 328).
		var $step = step
		var $round = 0.U64
		while $round < 8 {
			$round = $round + 1
			match Oracle.step({ ..$step, min_age: 0 }) {
				Need(ids) => {
					got = PickLoop.known_facts!(fx, request, ids)
					if got.facts.is_empty() and got.paths.is_empty() {
						$round = 8
					} else {
						$step = { ..$step, facts: $step.facts.concat(got.facts), paths: $step.paths.concat(got.paths) }
					}
				}
				_ => {
					$round = 8
				}
			}
		}
		held_ids = match run.probed.compiler {
			Ok(id) => [id]
			Err(None) => []
		}
		facts = match PickLoop.recorded!(fx, request, run.probed, step, held_ids.concat(young.map(|r| r.id))) {
			Ok(got) => got
			Err(load_fail) => return load_fail
		}
		checks = facts.checks.concat(facts.fails)
		# Slice 346: a release that a recorded fact stops makes the rerun go on to the next release, which can need more header facts (`NoTupleAge.needs` of each rerun: the held compiler, or none, and each hidden compiler). At most 8 more rounds.
		verdict_sets = [{ compiler: run.probed.compiler, checks }].concat(young.map(|r| { compiler: Ok(r.id), checks }))
		var $more = 0.U64
		while $more < 8 {
			$more = $more + 1
			ids = verdict_sets.join_map(|v| NoTupleAge.needs($step, v)).fold([], |found, id| if (found.contains(id)) found else found.append(id))
			got = if (ids.is_empty()) { facts: [], paths: [] } else PickLoop.known_facts!(fx, request, ids)
			if got.facts.is_empty() and got.paths.is_empty() {
				$more = 8
			} else {
				$step = { ..$step, facts: $step.facts.concat(got.facts), paths: $step.paths.concat(got.paths) }
			}
		}
		rerun = $step
		compilers = young.map(
			|r| match NoTupleAge.rerun(rerun, { compiler: Ok(r.id), checks }) {
				Fits(fit) => { id: r.id, published_at: r.published_at, fits: Bool.True, probed: fit.probed }
				ProbeFailed(_) => { id: r.id, published_at: r.published_at, fits: Bool.False, probed: Bool.True }
				NotChecked => { id: r.id, published_at: r.published_at, fits: Bool.False, probed: Bool.False }
			},
		)
		compiler = match compilers.find_first(|c| c.fits) {
			Ok(c) => Ok(c.id)
			Err(_) => run.probed.compiler
		}
		NoTupleAge.explain({ step: rerun, command, fail, compilers, verdicts: { compiler, checks } })
	} else {
		fail
	}
}

# Slice 250 (Design Q630-3, R-AD35 step 2): a name with releases, no selector, and each release yanked or withdrawn: exit 2, before the closure query.
# Slice 254 (R-PU29, T1): with a successor in the `repos` item of the answer, the text names it.
each_yanked_check : ResolveBase.Fresh, WireIndex.Releases -> Try({}, Fail)
each_yanked_check = |f, found| {
	rows = found.releases
	no_selector = match f.selector {
		Err(None) | Ok(Latest) => Bool.True
		_ => Bool.False
	}
	if (no_selector and !rows.is_empty() and rows.all(|r| r.yanked or r.withdrawn != Err(None))) Err(each_yanked_fail(f, found)) else Ok({})
}

# Design Q430: the text of `add`. A name with no selector and no release at all is the text of R-AD35 step 2.
each_yanked_fail : ResolveBase.Fresh, WireIndex.Releases -> Fail
each_yanked_fail = |f, found| match FullName.successor_of(found.repos, f.name) {
	Ok(successor) => FullName.each_yanked_moved({ name: f.name, successor })
	Err(None) => FullName.each_yanked({ name: f.name })
}

# Slice 254 (R-PU29, T2): a selector with no match gets the successor hint.
no_match : ResolveBase.Fresh, Try(Str, [None]), List(Str) -> Fail
no_match = |f, successor, versions| match f.selector {
	Ok(_) => {
		base = Add.no_release({ name: f.name, selector: f.selector, text: f.text, versions })
		match successor {
			Ok(s) => { ..base, message: "${base.message}${FullName.successor_hint(s)}" }
			Err(None) => base
		}
	}
	Err(None) => FullName.no_candidate({ name: f.name })
}

# Slice 206e3b (Design Q522, R-EP4, D8): the second search infers the facts again with the merged `epochs` of both answers: a domain that has more than the held compiler is read again (`PickLoop.wide!`, no new list read). A domain of the held compiler only has nothing to infer.
wider : ClosureIndex.Source, Try(List(Str), [NotRead]) -> Try(List(Str), [NotRead])
wider = |index, domain| match (index, domain) {
	(Answer(_), Ok(ids)) if ids.len() > 1 => Err(NotRead)
	_ => domain
}

# R-RP4, D3: `upgrade X` holds the nightly, and its second search can move it. The values are the installed compilers (`NightlyFlow.movable!`). The compiler list is read once for the command (`Probed.listed`, Q3).
# Slice 346 (R-C17, Design Q747 (2)): `hidden` are the installed compilers that the age alone hides from the movable nightly (`NightlyFlow.movable!`, the same read). No move: none.
held_nightly! : Fx, ResolveBase.Request, PickFlow.Ready, PickLoop.Stuck => { setup : PickLoop.Setup, probed : ResolveBase.Probed, hidden : List(Nightlies.Release) }
held_nightly! = |fx, request, ready, stuck| {
	moves = request.command == Upgrade and NightlyPlan.scope(request.names).nightly == Held and ready.setup.held.is_ok()
	if (!moves) return { setup: ready.setup, probed: stuck.probed, hidden: [] }
	releases = match stuck.probed.listed {
		Ok(list) => list
		Err(NotRead) => PickLoop.releases!(fx, request)
	}
	# Slice 277b2: the nightly moves read the plain id of a held twin (the line of the pin, Q277-6 (a)).
	moved = NightlyFlow.movable!(fx, request, { loaded: ready.loaded, settings: ready.settings }, { held: SafeRoc.written(ready.setup.held ?? ""), snapshot: ready.snapshot, releases })
	{ setup: { ..ready.setup, movable: Ok(moved.values) }, probed: { ..stuck.probed, listed: Ok(releases) }, hidden: moved.hidden }
}

# The chosen releases with the alias of their slot, in the order of the slots.
chosen_rows : List(Pick.Slot), List(Pick.Chosen) -> List({ alias : Str, url : Str, version : Str })
chosen_rows = |slots, chosen| slots.map2(chosen, |slot, c| { alias: slot.id, url: c.url, version: c.version })

# R-RP4, R-SP16, R-SP25: the held move of the nightly, after the moves of the packages. None when the nightly stays H.
roc_moves : PickFlow.Ready, { slots : List(Pick.Slot), setup : PickLoop.Setup }, PickLoop.Looped -> List(Consent.Move)
roc_moves = |ready, second, looped| match second.setup.movable {
	Err(None) => []
	Ok(_) => {
		held = SafeRoc.written(ready.setup.held ?? "")
		why = Lags.blame({ releases: chosen_rows(second.slots, looped.chosen), compiler: held, checks: looped.probed.checks, inferred: looped.probed.inferred, used: looped.probed.used }) ?? "it does not fit the closure of the tuple"
		match NightlyPlan.roc_move({ held, nightly: looped.nightly, why, members: ready.loaded.members.map(|m| m.file) }) {
			Ok(move) => [move]
			Err(Same) => []
		}
	}
}

# R-UP2: the lag of the nightly, when it is free and the search did not take N.
nightly_lags : PickFlow.Ready, PickLoop.Looped -> List(Lags.Lag)
nightly_lags = |ready, looped| match Lags.nightly({ newest: ready.setup.newest, got: looped.nightly, releases: chosen_rows(ready.input.slots, looped.chosen), checks: looped.probed.checks, inferred: looped.probed.inferred, used: looped.probed.used }) {
	Ok(lag) => [lag]
	Err(NoLag) => []
}

# The names of the movable variables that have no page yet (D6), no repeat.
movable_names : List(Vars.Scoped), List(Candidates) -> List(Str)
movable_names = |scoped, found| scoped
	.keep_if(|s| s.movable)
	.keep_oks(|s| s.variable.name.map_err(|_| None))
	.fold(ResolveBase.no_names, |names, name| if (names.contains(name) or found.any(|c| c.name == name)) names else names.append(name))

PickInput : PickLoop.Input

# Slice 250 (Design Q630-4, R-PH13): the failure of an empty domain counts the yanked rows that `ClosureIndex.live` dropped for its name (`Pick.with_yanked`). The count is read from the closure answer; no answer, no count.
with_yanked_count : Fail, { index : ClosureIndex.Source, scoped : List(Vars.Scoped), asked : Asked, known : List(Str), yanked : List({ name : Str, count : U64, groups : List({ form : Str, series : Str, count : U64 }) }) } -> Fail
with_yanked_count = |fail, facts| match (fail.kind, facts.index) {
	(NoTuple, index) => {
		first_alias = |s| s.variable.uses.first().map_ok(|u| u.alias) ?? ""
		starts = |id| fail.message.starts_with("no tuple works: ${id} has no release ")
		slot = facts.scoped.find_first(|s| starts(first_alias(s)))
		name = match slot {
			Ok(s) => s.variable.name.map_err(|_| None)
			Err(_) => match facts.asked.fresh.find_first(|f| starts(f.key)) {
				Ok(f) => Ok(f.name)
				Err(_) => Err(None)
			}
		}
		match name {
			Ok(n) => {
				count = match index {
					# Slice 259 (R-C6, R-ID2): the same group rule as offline: one series slot counts only its own group.
					Answer(a) => match slot {
						Ok(s) if !s.any_series => ClosureIndex.dropped_groups({ releases: a.answer.releases, artifacts: a.answer.artifacts, name: n, held: facts.known }).keep_if(|g| g.form == s.variable.group.form and g.series == s.variable.group.series).fold(0, |sum, g| sum + g.count)
						_ => ClosureIndex.dropped({ releases: a.answer.releases, artifacts: a.answer.artifacts, name: n, held: facts.known })
					}
					# Slice 259 (R-C6, R-IX6, R-ID2): a slot in one series counts only the rows of its own group. An `any_series` slot (a selector, `upgrade`) and a new name count the rows of every series of the form.
					Offline(_) => match facts.yanked.find_first(|y| y.name == n) {
						Ok(y) => match slot {
							Ok(s) if !s.any_series => y.groups.keep_if(|g| g.form == s.variable.group.form and g.series == s.variable.group.series).fold(0, |sum, g| sum + g.count)
							_ => y.count
						}
						Err(_) => 0
					}
					Direct => 0
				}
				{ ..fail, message: Pick.with_yanked({ message: fail.message, yanked: count }) }
			}
			Err(None) => fail
		}
	}
	_ => fail
}

# R-SL12, U3 of slice 009: the failure "has no release that satisfies" of a variable with a selector (`update X@sel`) names the close versions of its repository.
with_close_versions : Fail, { scoped : List(Vars.Scoped), asked : Asked, found : List(Candidates) } -> Fail
with_close_versions = |fail, facts| {
	first_alias = |s| s.variable.uses.first().map_ok(|u| u.alias) ?? ""
	hit = facts.scoped.find_first(|s| s.free and fail.message.starts_with("no tuple works: ${first_alias(s)} has no release that satisfies "))
	pick_of = |s| facts.asked.picks.find_first(|p| s.variable.uses.any(|u| u.alias == p.alias))
	match (hit, fail.kind) {
		(Ok(s), NoTuple) => match (pick_of(s), s.variable.name) {
			(Ok(p), Ok(name)) => {
				versions = match facts.found.find_first(|c| c.name == name) {
					Ok(c) => c.list.map(|x| x.ident.version)
					Err(_) => []
				}
				Fail.new(NoTuple, "${fail.message}${Add.close_note({ selector: Ok(p.selector), versions })}")
			}
			_ => fail
		}
		_ => fail
	}
}

# R-I5, R-I8, R-NI1 (D8): a stale key of `[dependencies]` is the prompt of `install` and `add`: the report, then the question. `Yes` renames the key
# at the write, `No` keeps it. `update` and a stale key of `[overrides]` keep the warning. A key with a short name has no index (R-AD6).
live_wants! : Fx, ResolveBase.Request, List(Vars.Want) => Try({ live : List(Vars.Want), renames : List(Rename) }, Fail)
live_wants! = |fx, request, wants| {
	var $live = no_wants
	var $ask = no_wants
	var $shorts = no_shorts
	for w in wants {
		match w.stale {
			Ok(alias) => if request.command == Install and w.table == Dependencies {
				$ask = $ask.append(w)
			} else {
				fx.err!("warning: ${w.from}: the key \"${w.key}\" names ${w.name ?? w.key}, which the header has as \"${alias}\"\n")
			}
			Err(None) => if request.command == Install {
				match w.name {
					Err(Short(text)) => {
						$shorts = $shorts.append({ from: w.from, text })
					}
					Ok(_) => {
						$live = $live.append(w)
					}
				}
			}
		}
	}
	# Slice 352 (CLI R-AD6, Design R-I8, Q753 (3)): a short key that is a want here had no registry search (`direct`, or after a fall back). One stop lists each of them.
	match short_stop($shorts) {
		Ok({}) => {}
		Err({ fail, block }) => {
			if (!block.is_empty()) fx.err!(block)
			return Err(fail)
		}
	}
	Ok({ live: $live, renames: ask_rename!(fx, request, $ask)? })
}

# Slice 352 (CLI R-AD6, Design Q753 (3)): the stop of the short keys with no registry search. One key: `short_failure` (the old text). 2 or more: a key whose text is no valid name stops with that
# failure first. Else one failure, kind `Usage`, with a block of one line for each key, `<from>: '<text>' is a short name`, and the message `<n> keys of talon.toml are short names, and GitHub has no index of short names. Use the full name (owner/repo) of each.` (TW24, slice 352).
short_stop : List({ from : Str, text : Str }) -> Try({}, { fail : Fail, block : Str })
short_stop = |shorts| match shorts {
	[] => Ok({})
	[one] => Err({ fail: short_failure(one.from, one.text), block: "" })
	_ => match shorts.find_first(|s| Ref.parse(s.text, Scope.Install, Bool.False).map_ok(|ref| ref.form == Bare) != Ok(Bool.True)) {
		Ok(bad) => Err({ fail: short_failure(bad.from, bad.text), block: "" })
		Err(_) => Err({
			fail: Fail.new(Usage, "${shorts.len().to_str()} keys of talon.toml are short names, and GitHub has no index of short names. Use the full name (owner/repo) of each."),
			block: Str.join_with(shorts.map(|s| "${s.from}: '${s.text}' is a short name\n"), ""),
		})
	}
}

no_shorts : List({ from : Str, text : Str })
no_shorts = []

ask_rename! : Fx, ResolveBase.Request, List(Vars.Want) => Try(List(Rename), Fail)
ask_rename! = |fx, request, stale| {
	if (stale.is_empty()) return Ok([])
	consent = Consent.rename_keys(stale.map(|w| { key: w.key, name: w.name ?? w.key, alias: w.stale ?? "" }))
	fx.err!(consent.report)
	done = Prompt.ask!(fx, consent.prompt, { mode: request.prompt.mode, yes: request.prompt.yes, quiet: request.prompt.quiet, flag: request.prompt.rename_keys })?
	if done.answer == Yes {
		Ok(
			stale.map(
				|w| {
					path = match w.from.split_last(":") {
						Ok({ before, .. }) => before
						Err(_) => w.from
					}
					{ path, from: w.key, to: w.stale ?? "" }
				},
			),
		)
	} else {
		Ok([])
	}
}

no_wants : List(Vars.Want)
no_wants = []

short_failure : Str, Str -> Fail
short_failure = |from, text| match Ref.parse(text, Scope.Install, Bool.False) {
	Err(fail) => Fail.new(fail.kind, "${from}: ${fail.message}")
	Ok(ref) => match Lookup.find(Scope.Install, ref, []) {
		Err({ fail, .. }) => Fail.new(fail.kind, "${from}: ${fail.message}")
		Ok(_) => Fail.new(Usage, "${from}: '${text}' is a short name, and GitHub has no index of short names. Use the full name (owner/repo).")
	}
}

# Slice 206b (R-AL2 step 2, R-RG4, R-AP16, R-AP19, R-DI1, R-DI14): the first closure query of a run with a registry (`registry` is `Read`), after the scope and before the index.
# The guard checks what the query carries (`IndexQuery.sources`: the groups, then the URLs with a hash), then one query (`ClosureIndex.query!`) with the groups of the free variables (`IndexQuery.groups`), the header entries and the window of the query (`Query.window`: `Held`, `Free` for the free nightly of `upgrade` (slice 206e2), or none: Q437).
# `--snapshot log:N` hides the answer above N, with the `hashes` of the request as the keep list (Q403). The result is the request with `index` = `Answer`. Any other `registry`: the request as it is (no call).
# Slice 206d (R-AP28, R-AP65, R-DI7, R-DI11, R-C9, Design Q425, Q460, Q462): `UnknownValues.settle!` after the first query (the header values as `urls`, `snapshot` true for `log:N`), then `hide_above`. The index is the answer of `settle!`.
# Slice 206e (Design Q469): with no group and no hash (no source) there is no guard and no query: the request as it is.
# Each value whose `anchor_note` is `Ok` (no release of its group in the answer of `settle!`) prints `<alias>: <note>` on stdout, in the order of `unknown`, and is an anchor (`anchors`: its URL).
# Slice 206e2: `groups` are given by the caller (`IndexQuery.groups` of the scope, or `IndexQuery.report_groups` for `tln outdated`).
query! : Fx, ResolveBase.Request, Loaded, List(ClosureRequest.Group), Bool => Try({ request : ResolveBase.Request, anchors : List(Str), second : Try(PickFlow.Second, [None]) }, Fail)
query! = |fx, request, loaded, groups, is_first| match request.registry {
	Read(query) => {
		entries = loaded.members.join_map(|m| m.locked.rows.map(|r| r.value))
		sources = IndexQuery.sources({ groups, entries })
		# Slice 206e (Design Q469, R-DI1): a run with no group and no hash sends no query (no guard): the run is as `direct`.
		if sources.is_empty() {
			return Ok({ request, anchors: [], second: Err(None) })
		}
		PrivacyGuard.check!(fx, { net: request.net, roots: request.roots, sources, offline: request.offline, frozen: request.frozen })?
		facts = { groups, entries, window: query.window }
		(keep, compilers) = match ClosureRequest.request(facts) {
			Ok(wire) => (wire.hashes, wire.compilers)
			Err(_) => ([], Err(None))
		}
		# R-RG9 (Design Q601): the first request of a run with the built-in default gives no answer: the run goes on in `direct`.
		first = match ClosureIndex.query!(fx, { origin: query.origin, version: Help.version, facts, source: query.source }) {
			Ok(answer) => answer
			Err(fail) => {
				if (!is_first) return Err(fail)
				return Ok({ request: { ..request, registry: Fell(Fallback.decide!(fx, fail, query.origin)?) }, anchors: [], second: Err(None) })
			}
		}
		log = match query.snapshot {
			Log(_) => Bool.True
			_ => Bool.False
		}
		settled = UnknownValues.settle!(fx, { origin: query.origin, version: Help.version, roots: request.roots, facts, first, urls: entries, snapshot: log, source: query.source })?
		told = (request.?told ?? []).concat(settled.told)
		rows = loaded.members.join_map(|m| m.locked.rows)
		var $anchors = []
		for v in settled.values {
			match UnknownValues.anchor_note({ end: v.end, url: v.url, releases: settled.answer.releases }) {
				Ok(note) => {
					alias = rows.find_first(|r| r.value == v.url).map_ok(|r| r.alias) ?? ""
					fx.out!("${alias}: ${note}\n")
					$anchors = $anchors.append(v.url)
				}
				Err(None) => {}
			}
		}
		(shown, user) = match query.snapshot {
			Log(n) => (LogSnapshot.hide_above(settled.answer, { n, keep }), Ok(n))
			_ => (settled.answer, Err(None))
		}
		second = { origin: query.origin, first: settled.answer, compilers, keep, user, anchors: $anchors, source: query.source }
		Ok({ request: { ..request, index: Answer({ origin: query.origin, answer: shown }), told }, anchors: $anchors, second: Ok(second) })
	}
	_ => Ok({ request, anchors: [], second: Err(None) })
}

# Slice 206d (R-AP28, R-DI11): the group of an anchor URL acts as a group with no index: its form is in `missing_forms` of its name, so the pick holds the header value (R-C9).
anchored : List(Candidates), List(Str) -> List(Candidates)
anchored = |found, anchors| {
	idents = anchors.keep_oks(Ident.of_url)
	found.map(
		|c| {
			lower = c.name.with_ascii_lowercased()
			forms = idents
				.keep_if(|ident| (ident.name.map_ok(|n| n.with_ascii_lowercased() == lower) ?? Bool.False))
				.map(|ident| ident.group.form)
				.fold(c.missing_forms, |list, form| if (list.contains(form)) list else list.append(form))
			{ ..c, missing_forms: forms }
		},
	)
}

# Slice 206d (R-IX6, Design Q462): with the index `Offline`, each variable whose group has no kept copy (`missing`, or its form in `missing_forms`) prints `<alias>: fixed: offline, no cached index` (the alias of its first use), in the order of the variables.
offline_notes! : Fx, ResolveBase.Request, List(Vars.Scoped), List(Candidates) => {}
offline_notes! = |fx, request, scoped, found| match request.index {
	Offline(_) => {
		for s in scoped {
			match s.variable.name {
				Ok(name) => match found.find_first(|c| c.name == name) {
					Ok(c) if c.missing or c.missing_forms.contains(s.variable.group.form) => {
						alias = s.variable.uses.first().map_ok(|u| u.alias) ?? ""
						fx.out!("${alias}: fixed: offline, no cached index\n")
					}
					_ => {}
				}
				Err(NoName) => {}
			}
		}
	}
	_ => {}
}

# Slice 206d2 (R-SP24, Registry R-AP16, R-AP19, R-AL8, Design Q404, Q460): the index of the second search. With no registry answer: the release lists of the movable names that have no page yet (R-DI1), as before.
# With a registry answer: one second closure query (`LogSnapshot.second!`), once per command (Design Q466: `kept` is the second answer of an earlier search of the command, for example before a ladder drop, and is used again with no request) with the groups of the movable variables (`IndexQuery.second_groups`). The candidates of the movable names come from the second answer (after the hide).
# The second search reads its facts from the records of both answers (the second first), so the facts of a moved release need no archive read. The request that `finish!` gets keeps the first answer (R-DT5: the first `log_size`).
second_index! : Fx, ResolveBase.Request, PickFlow.Ready, Try(Wire.Answer, [NotRead]) => Try({ request : ResolveBase.Request, found : List(Candidates), second : Try(Wire.Answer, [NotRead]) }, Fail)
second_index! = |fx, request, ready, kept| match (ready.second, request.index) {
	(Ok(q), Answer(a)) => {
		answer = match kept {
			Ok(got) => got
			Err(NotRead) => LogSnapshot.second!(fx, { origin: q.origin, version: Help.version, first: q.first, compilers: q.compilers, groups: IndexQuery.second_groups(ready.scoped), keep: q.keep, user: q.user, source: q.source })?
		}
		names = ready.scoped
			.keep_if(|s| s.movable)
			.keep_oks(|s| s.variable.name.map_err(|_| None))
			.fold(ResolveBase.no_names, |list, name| if (list.contains(name)) list else list.append(name))
		more = anchored(PickIndex.index!(fx, { ..request, index: Answer({ origin: q.origin, answer }) }, names, ready.known)?, q.anchors)
		both = LogSnapshot.merged({ first: a.answer, second: answer })
		Ok({ request: { ..request, index: Answer({ origin: a.origin, answer: both }) }, found: joined(ready.found, more), second: Ok(answer) })
	}
	_ => {
		more = PickIndex.index!(fx, request, movable_names(ready.scoped, ready.found), ready.known)?
		Ok({ request, found: ready.found.concat(more), second: kept })
	}
}

# The candidates of the first index with those of the second answer: a name in both gets the releases of the second answer that its list does not have.
joined : List(Candidates), List(Candidates) -> List(Candidates)
joined = |found, more| {
	merged = found.map(
		|c| match more.find_first(|m| m.name == c.name) {
			Ok(m) => { ..c, list: c.list.concat(m.list.keep_if(|x| !c.list.any(|y| y.url == x.url))) }
			Err(_) => c
		},
	)
	merged.concat(more.keep_if(|m| !found.any(|c| c.name == m.name)))
}
