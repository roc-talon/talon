import Channel
import records.Closure as Wire
import Add
import BuildTarget
import Closure
import ClosureIndex
import Db
import Epochs
import Evidence
import Explain
import Facts
import Fail
import Fallback
import Fx
import Gather
import Github
import Ident
import Launch
import Matrix
import Net
import Nightlies
import Oracle
import OracleBase
import PairOrder
import Pin
import PinOrder
import Pick
import PickOptional
import Probe
import ProbeFetch
import Ranges
import Release
import ResolveBase
import Roots
import ShareHook
import Start
import Toolchain
import UnitFlow
import Units

## Step G of the flow: `Oracle.step_probed` (slice 036 and 036b: the solver, the probe facts of one compiler) until `Done` or `Fail` (slice 016, R-AL8, R-AL9). Split from `PickFlow` (module size).
## A `Need` goes to `Gather.get!`, the same call as the closure walk makes: one fetch and one read for all ids of the list. A release URL gives a fact
## (`Release.read`), a path file gives a node of the closure (`Release.entries_of`). The facts and the nodes stay for the walk after the pick (R-AL8, source 1).
## Slice 036b: a `Pairs` is a probe round. The keys that the command did not look up go to the db first (one `Facts.load!`). Then, with `Allowed`, the pairs are probed in one `probes!` call and the facts are written at once (R-PP4);
## the budget `probe.max` (R-P5) counts all probes of the command. A cut is exit 12 after the facts of the probes that ran are saved (R-UP7). With `Off` (`--no-probe`) the lookup is all that a round does (R-LF2).
## Slice 036b2: a `Scan` is the scan of the used modules of the tuple (R-UM1). One row for each release of the verdict, also with no module. The rows stay in `probed.used` for the whole command.
## Slice 036c: a `Wide` is the read of the compiler list D (`wide!`, once for the command: the next step has `Ok(D)`).
## The compiler starts at the first probe (`Start.run!`), and the ladder takes it (`Ladder.Loop`).
PickLoop :: [].{

	## `unmanaged` are the header entries that no slot owns, for each member (`Pick.step`). `want_slots` name the keys of `talon.toml` for the check of R-AD33.
	Input : {
		slots : List(Pick.Slot),
		strategy : [Highest, Lowest],
		min_age : U64,
		exclude : List(Str),
		snapshot : Try(U64, [None]),
		unmanaged : List({ file : Str, entries : List(Closure.Entry) }),
		second : Bool,
		want_slots : List({ key : Str, name : Str, urls : List(Str) }),
	}

	## What the probe rounds need and do not change: `held` is the compiler of D (`Err(None)` for no probe: `--no-check`, `verify`), `probes` is `Off` for `--no-probe`, `settings` are `probe.max`, `probe.timeout` and `probe.slots`.
	## Slice 039: `free` are the values of the compiler slot (`NightlyFlow.Plan.free`), `Err(Held)` when the slot has H only. The compiler of a tuple is `Looped.nightly`.
	## Slice 039b: `optional` are the optional compilers of a free nightly (`NightlyFlow.Plan.optional`): `ids` start `ResolveBase.Probed.optional.open`, and the values of the compiler slot are `free`, the open ones and the installed ones.
	## Slice 039c: `newest` is N of a free nightly (`NightlyFlow.Plan.newest`, for `Lags.nightly`). `movable` are the values of the movable compiler of the second search of `upgrade X` (`NightlyPlan.movable`): with `Ok` the loop calls `Oracle.step_moved` (R-RP4).
	## `members` are the project files of the workspace (kind and header text): the scan of the used modules starts at each of them (slice 036b2). Slice 054: `target` is the `[build] target` of the member (R-C10, `BuildTarget.wanted`).
	Setup : { held : Try(Str, [None]), free : Try(List(Str), [Held]), newest : Try(Str, [NoneKnown]), movable : Try(List(Str), [None]), optional : { ids : List(Str), sizes : List({ id : Str, size : U64 }) }, probes : [Allowed, Off], settings : Probe.Settings, members : List({ file : Str, kind : [App, Package, Platform], text : Str, target : Try(Str, [Unset]) }) }

	## What a search starts with: the facts and the nodes that the command has read, and the facts of the probe rounds.
	State : { facts : List(ResolveBase.Fact), paths : List(Closure.Node), probed : ResolveBase.Probed }

	Looped : { chosen : List(Pick.Chosen), nightly : Try(Str, [None]), facts : List(ResolveBase.Fact), paths : List(Closure.Node), probed : ResolveBase.Probed }

	## A search that ended with no tuple. `facts`, `paths` and `probed` are what the loop read and learned, so the second search of a held move starts with them (slice 017, R-AL8: no file is read twice; slice 036b: the budget goes on).
	Stuck : { fail : Fail, facts : List(ResolveBase.Fact), paths : List(Closure.Node), probed : ResolveBase.Probed }

	## The first state of a command: nothing read, nothing probed.
	start : PickLoop.Setup, List(ResolveBase.Fact) -> PickLoop.State
	start = |setup, facts| { facts, paths: [], probed: { compiler: setup.held, checks: [], looked: [], count: 0, started: Err(None), tried: [], used: [], domain: Err(NotRead), inferred: [], listed: Err(NotRead), optional: { open: setup.optional.ids, got: [], tried: 0, downloads: 0, dropped: 0 }, seen: [], second: Err(NotRead) } }

	## Slice 039c (Q3): the compiler list of the command, `[]` when it cannot be read. The command reads it at most once: the result is `ResolveBase.Probed.listed`.
	## Slice 206e2 (R-CV1, R-IX4): the source is `ResolveBase.list_later`: the kept file of the registry list when the command read it.
	releases! : Fx, ResolveBase.Request => List(Nightlies.Release)
	releases! = |fx, request| listed!(fx, request, ResolveBase.list_first(request)) ?? []

	## Slice 206e2 (R-CV1, R-AP16): `releases!` for the first read of a command that only reports (`tln outdated`): the source is `ResolveBase.list_first` (the registry list of a `Read`).
	## Slice 225 (R-RG9, R-DI14): `fell` is `Ok` when the list read of the built-in default fell back to `direct`. The caller makes the request `direct` with `ResolveBase.routed`.
	first_releases! : Fx, ResolveBase.Request => { releases : List(Nightlies.Release), fell : Try(Fallback.Fell, [None]) }
	first_releases! = |fx, request| listed_via!(fx, request, ResolveBase.list_first(request)) ?? { releases: [], fell: Err(None) }

	## Slice 328 (R-C17, Design Q733): the input of the step that a search with `input`, `setup` and the state `state` gives to the solver (the facts after the gate of the build target, R-C10). `NoTupleAge.explain` runs it again with the age off.
	step_of : U64, PickLoop.Input, PickLoop.Setup, PickLoop.State -> OracleBase.Input
	step_of = |now, input, setup, state| {
		wants = BuildTarget.wanted({ slots: input.slots.map(|s| { is_platform: s.is_platform, urls: slot_urls(s), files: s.files }), members: setup.members.map(|m| { file: m.file, target: m.target }) })
		gated = BuildTarget.gate({ facts: state.facts, seen: state.probed.seen, wanted: wants })
		{ slots: input.slots, strategy: input.strategy, now, min_age: input.min_age, exclude: input.exclude, snapshot: input.snapshot, facts: gated, unmanaged: input.unmanaged, paths: state.paths, second: input.second }
	}

	## Slice 328 (R-C17, Design Q733): the facts of `ids` that Talon has with no download and no network read: the artifact record of the closure answer (`ClosureIndex.header`, no call), else the header file of a release
	## in the package cache, or the path file of an id that is no release URL (as `read_all!`: a node only). One `read_files!` for all of them. A file that is not there or does not read gives nothing.
	known_facts! : Fx, ResolveBase.Request, List(Str) => { facts : List(ResolveBase.Fact), paths : List(Closure.Node) }
	known_facts! = |fx, request, ids| {
		in_answer = |id| match (request.index, Ident.of_url(id)) {
			(Answer(a), Ok(_)) => ClosureIndex.header(a.answer, id).map_err(|_| NotKnown)
			_ => Err(NotKnown)
		}
		recorded = ids.keep_oks(|id| in_answer(id).map_ok(|h| (id, h)))
		rest = ids.keep_if(|id| in_answer(id).is_err())
		files = rest.map(|id| Gather.file_of(request.roots, id))
		texts = if (rest.is_empty()) [] else fx.read_files!(files)
		read = rest.map2(files.map2(texts, |p, t| (p, t)), |id, (path, text)| (id, path, text)).keep_oks(
			|(id, path, text)| match (text, Ident.of_url(id)) {
				(Ok(body), Ok(_)) => match (Release.read({ path, text: body }), Release.entries_of({ path, text: body })) {
					(Ok(release), Ok(entries)) => Ok({ fact: Ok({ url: id, release }), node: { id, entries } })
					_ => Err(NotKnown)
				}
				(Ok(body), Err(Foreign)) => match Release.entries_of({ path, text: body }) {
					Ok(entries) => Ok({ fact: Err(None), node: { id, entries } })
					Err(_) => Err(NotKnown)
				}
				(Err(_), _) => Err(NotKnown)
			},
		)
		{
			facts: recorded.map(|(id, h)| { url: id, release: h.release }).concat(read.keep_oks(|r| r.fact)),
			paths: recorded.map(|(id, h)| { id, entries: h.entries }).concat(read.map(|r| r.node)),
		}
	}

	## Slice 346 (R-C17, R-EF1, R-EF3, Design Q747 (1)): the recorded unit facts of the rerun with the age off. The keys are each release of the slots of `step` (the candidates, the hidden ones too, and the current value) on each compiler of `compilers` (target `any`).
	## The keys that the command did not look up go to the db (one `Facts.load!`, a local read; no keys: no call). Then the rank 2 facts of all keys from the closure answers in memory (`request.index`, then `probed.second`; rank 1 wins). No network read, no probe, no download.
	## `checks` are `probed.checks`, the rank 1 rows and the rank 2 facts that are no `fail`. `fails` are the rank 2 `fail` facts: they stop a tuple in the rerun only (Q747 (1) (b)). They never go into `probed.checks` of a search (Q393, R-EP8).
	recorded! : Fx, ResolveBase.Request, ResolveBase.Probed, OracleBase.Input, List(Str) => Try({ checks : List(Db.Fact), fails : List(Db.Fact) }, Fail)
	recorded! = |fx, request, probed, step, compilers| {
		ids = compilers.fold([], |found, id| if (found.contains(id)) found else found.append(id))
		urls = step.slots
			.join_map(|slot| slot.candidates.map(|c| c.url).concat(slot.current.map_ok(|url| [url]) ?? []))
			.fold([], |found, url| if (found.contains(url)) found else found.append(url))
		keys = urls.join_map(|url| ids.map(|id| { hash: hash_of(url), nightly: id, target: "any" })).keep_if(|k| k.hash != "")
		unknown = keys.keep_if(|k| !probed.looked.contains(k))
		rows = Facts.load!(fx, { roots: request.roots, keys: unknown })?
		local = probed.checks.concat(rows)
		known = probed.listed ?? []
		domain = ids.map(|id| known.find_first(|r| PinOrder.same_id(r.id, id)).map_ok(|r| { ..r, id }) ?? { id, published_at: 0, asset: Err(NoAsset) })
		first = rank2_of(request.index, domain, local, keys)
		second = match probed.second {
			Ok(answer) => Matrix.rank2({ answer, domain, local: local.concat(first.facts).concat(first.fails), keys })
			Err(NotRead) => { facts: [], fails: [], unknown: [] }
		}
		Ok({ checks: local.concat(first.facts).concat(second.facts), fails: first.fails.concat(second.fails) })
	}

	run! : Fx, ResolveBase.Request, PickLoop.Input, PickLoop.Setup, PickLoop.State => Try(PickLoop.Looped, PickLoop.Stuck)
	run! = |fx, request, input, setup, state| run_skipping!(fx, request, input, setup, state, [])

	## Slice 263 (R-IX6, R-DI12, Q643): `run!` with the failures of the candidates that the offline pick skipped (`skipped`, in order of the skip).
	run_skipping! : Fx, ResolveBase.Request, PickLoop.Input, PickLoop.Setup, PickLoop.State, List(Fail) => Try(PickLoop.Looped, PickLoop.Stuck)
	run_skipping! = |fx, request, input, setup, state, skipped| {
		probed = state.probed
		compat = { compiler: probed.compiler, checks: probed.checks, looked: probed.looked, probes: setup.probes, conflicts: probed.tried, used: probed.used, domain: probed.domain, inferred: probed.inferred, failed: Explain.failed_command({ command: request.command, names: request.names }) }
		if (wants_domain(setup, probed)) return match wide!(fx, request, input, probed) {
			Err(fail) => Err({ fail, facts: state.facts, paths: state.paths, probed })
			Ok(next) => run_skipping!(fx, request, input, setup, { ..state, probed: next }, skipped)
		}
		# R-C10, D1 of slice 054: a platform release that lacks the `[build] target` of a member is no candidate. The solver gets it as an `App` release (R-C4).
		wants = BuildTarget.wanted({ slots: input.slots.map(|s| { is_platform: s.is_platform, urls: slot_urls(s), files: s.files }), members: setup.members.map(|m| { file: m.file, target: m.target }) })
		# The platform that the header has now is read first, so the gate knows it before the solver asks (R-C10, R-TG1 rule 1).
		unread = unread_current(input.slots, wants, state.facts)
		if (!unread.is_empty()) return match read_all!(fx, request, unread, state.facts, state.paths) {
			Err(fail) => Err({ fail, facts: state.facts, paths: state.paths, probed })
			Ok(read) => run_skipping!(fx, request, input, setup, { facts: read.facts, paths: read.paths, probed: { ..probed, seen: probed.seen.concat(read.seen) } }, skipped)
		}
		gated = BuildTarget.gate({ facts: state.facts, seen: probed.seen, wanted: wants })
		step_input = { slots: input.slots, strategy: input.strategy, now: request.now, min_age: input.min_age, exclude: input.exclude, snapshot: input.snapshot, facts: gated, unmanaged: input.unmanaged, paths: state.paths, second: input.second }
		verdict = match setup.movable {
			Ok(values) => Oracle.step_moved(step_input, compat, values)
			Err(None) => Oracle.step_free(step_input, compat, setup.free.map_ok(|ids| ids.concat(probed.optional.open).concat(probed.optional.got)))
		}
		match verdict {
			Done(done) => Ok({ chosen: done.chosen, nightly: done.nightly, facts: state.facts, paths: state.paths, probed })
			Fail(fail) => Err({ fail: no_target(input.slots, { wants, seen: probed.seen, before: state.facts, after: gated }, fail), facts: state.facts, paths: state.paths, probed })
			Wide => match wide!(fx, request, input, probed) {
				Err(fail) => Err({ fail, facts: state.facts, paths: state.paths, probed })
				Ok(next) => run_skipping!(fx, request, input, setup, { ..state, probed: next }, skipped)
			}
			Need(ids) => match read_all!(fx, request, ids, state.facts, state.paths) {
				Err(fail) => match skippable(request, input, fail) {
					Ok(url) => {
						slots = input.slots.map(|slot| { ..slot, candidates: slot.candidates.keep_if(|c| c.url != url) })
						all_skipped = skipped.append(fail)
						# Every candidate that a range admits is skipped: the failure is that of the first skipped release (Q643-1 (a)).
						left = slots.map2(input.slots, |n, o| (n, o)).any(|(n, o)| n.candidates.len() < o.candidates.len() and !n.candidates.any(|c| Ranges.admits({ ranges: n.ranges, version: c.ident.version })))
						if left {
							Err({ fail: all_skipped.first() ?? fail, facts: state.facts, paths: state.paths, probed })
						} else {
							run_skipping!(fx, request, { ..input, slots }, setup, state, all_skipped)
						}
					}
					Err(None) => Err({ fail, facts: state.facts, paths: state.paths, probed })
				}
				Ok(read) => match platform_wants(input.want_slots, read.facts) {
					Err(fail) => Err({ fail, facts: read.facts, paths: read.paths, probed })
					Ok(_) => run_skipping!(fx, request, input, setup, { facts: read.facts, paths: read.paths, probed: { ..probed, seen: probed.seen.concat(read.seen) } }, skipped)
				}
			}
			Scan(scan) => {
				rows = scan_rows!(fx, request, input, setup, state, scan)
				run_skipping!(fx, request, input, setup, { ..state, probed: { ..probed, used: probed.used.concat(rows) } }, skipped)
			}
			Pairs(pairs) => match round!(fx, request, setup, probed, state.facts, pairs) {
				Err(fail) => Err({ fail, facts: state.facts, paths: state.paths, probed })
				Ok(next) => run_skipping!(fx, request, input, setup, { ..state, probed: next }, skipped)
			}
		}
	}

	## Slice 206e3 (Resolution R-EF3, Design Q500): the notes of the pairs of the chosen tuple on the compiler of the run (`nightly`, else the held compiler of `probed`) where the `bot` row and the `author` row of the answer differ
	## (`Matrix.rows` on that compiler, `Evidence.of_all`, `Evidence.differ`), one for each pair, in the order of `chosen`: `<name> <version>: the bot and the author rows differ on <compiler>: bot <r>, author <r>` (no `note: ` prefix). No `Answer` index: none.
	differ_notes : ResolveBase.Request, List(Pick.Chosen), ResolveBase.Probed, Try(Str, [None]) -> List(Str)
	differ_notes = |request, chosen, probed, nightly| match (request.index, nightly.on_err(|_| probed.compiler)) {
		(Answer(a), Ok(compiler)) => {
			on = round_domain(probed, [{ id: "", nightly: compiler, is_platform: Bool.False }])
			rows = Matrix.rows({ runs: a.answer.runs, nearest: a.answer.nearest, domain: on })
			chosen
				.map(|c| c.url)
				.fold([], |found, url| if (found.contains(url)) found else found.append(url))
				.join_map(
					|url| match Ident.of_url(url) {
						Ok(ident) => {
							lines = Evidence.of_all({ hash: ident.hash, compiler, facts: [], pin: Err(NoPin), hint: Err(None), rows, shared: [] })
							Evidence.differ({ compiler, lines }).map(|text| "${ident.name ?? url} ${ident.version}: ${text}")
						}
						Err(_) => []
					},
				)
		}
		_ => []
	}

	## Slice 206 (R-AL4, R-EF1 rank 4, R-DI8, R-DI14, R-IX6): the hints of the pairs whose order the budget cuts (`hinted!` passes them to `PairOrder.order`).
	##
	## | `index` | Calls | Hints |
	## | --- | --- | --- |
	## | `Direct` | `Github.hint!` for each item of `PairOrder.asks(pairs)`, in order (as slice 068b) | `Ok(compiler)` of an answer that has one; a failure or no hint gives no item |
	## | `Answer(a)` | None: no `.roc-version` request and no cache file (R-DI14) | for each release URL of `pairs` (each once, in order) with `ClosureIndex.hint(a.answer, url)` `Ok`: one item |
	## | `Offline(_)` | None | None: the evidence is the local facts only (R-IX6) |
	hints! : Fx, { net : Net.Settings, roots : Roots, offline : Bool, index : ClosureIndex.Source }, List(OracleBase.Pair) => List({ id : Str, hint : Try(Str, [None]) })
	hints! = |fx, facts, pairs| match facts.index {
		Direct => {
			var $hints = []
			for ask in PairOrder.asks(pairs) {
				match Github.hint!(fx, { net: facts.net, roots: facts.roots, owner: ask.owner, repo: ask.repo, tag: ask.tag, offline: facts.offline }) {
					Ok(Ok(compiler)) => {
						$hints = $hints.append({ id: ask.id, hint: Ok(compiler) })
					}
					_ => {}
				}
			}
			$hints
		}
		Answer(a) => pairs
			.map(|pair| pair.id)
			.keep_if(|id| Ident.of_url(id).is_ok())
			.fold([], |found, id| if (found.contains(id)) found else found.append(id))
			.keep_oks(|id| ClosureIndex.hint(a.answer, id).map_ok(|compiler| { id, hint: Ok(compiler) }))
		Offline(_) => []
	}
}

# Slice 039: a free compiler slot needs D before the first step (`Wide` is the verdict for the other cases). Slice 039c: so does a movable one.
wants_domain : PickLoop.Setup, ResolveBase.Probed -> Bool
wants_domain = |setup, probed| (setup.free.is_ok() or setup.movable.is_ok()) and probed.compiler.is_ok() and (
	match probed.domain {
		Err(NotRead) => Bool.True
		Ok(_) => Bool.False
	}
)

# R-UM1, D1, D8: the scan of the used modules of a tuple, for each member of the workspace (`UnitFlow.scan_in!`, one read for each level). The closure of each member is built from the facts that the loop has. The modules of a release are the union over the members.
scan_rows! : Fx, ResolveBase.Request, PickLoop.Input, PickLoop.Setup, PickLoop.State, { ids : List(Str), chosen : List(Pick.Chosen) } => List({ id : Str, modules : List(Str) })
scan_rows! = |fx, request, input, setup, state, scan| {
	nodes = state.facts.map(|f| Pick.node_of(f)).concat(state.paths)
	picked = input.slots.map2(scan.chosen, |slot, c| { alias: slot.id, files: slot.files, is_platform: slot.is_platform, url: c.url })
	var $used = []
	for member in setup.members {
		mine = picked.keep_if(|p| p.files.is_empty() or p.files.contains(member.file)).map(|p| { alias: p.alias, value: p.url, is_platform: p.is_platform })
		unmanaged = match input.unmanaged.find_first(|u| u.file == member.file) {
			Ok(u) => u.entries
			Err(_) => []
		}
		match Closure.step({ file: member.file, entries: mine.concat(unmanaged), nodes }) {
			Done(walked) => {
				$used = $used.concat(UnitFlow.scan_in!(fx, { roots: request.roots, member: { file: member.file, kind: member.kind, text: member.text }, walked }))
			}
			_ => {}
		}
	}
	used = $used
	scan.ids.map(|id| { id, modules: used.keep_if(|u| u.hash == hash_of(id)).map(|u| u.path).fold([], |found, path| if (found.contains(path)) found else found.append(path)) })
}

hash_of : Str -> Str
hash_of = |url| match Ident.of_url(url) {
	Ok(ident) => ident.hash
	Err(_) => ""
}

# Slice 263 (R-IX6, R-DI12): the URL of a candidate that the offline pick skips: the failure is `Fetch.offline_missing` for the URL of a candidate of a slot that is not the value that the header holds now (the header names that one: R-FE7).
skippable : ResolveBase.Request, PickLoop.Input, Fail -> Try(Str, [None])
skippable = |request, input, fail| match fail.missing {
	Ok(url) if request.offline and input.slots.any(|s| s.candidates.any(|c| c.url == url)) and !input.slots.any(|s| s.current == Ok(url)) => Ok(url)
	_ => Err(None)
}

# One `Gather.facts!` for the ids of a `Need`: a release URL gives a fact, a path file gives a node of the closure. Slice 206 (R-AL8 source 2, R-DI14): a record of the closure answer gives the fact
# and, for a platform, its target names (R-RE20), with no read.
read_all! : Fx, ResolveBase.Request, List(Str), List(ResolveBase.Fact), List(Closure.Node) => Try({ facts : List(ResolveBase.Fact), paths : List(Closure.Node), seen : List(BuildTarget.Seen) }, Fail)
read_all! = |fx, request, ids, facts, paths| {
	got = Gather.facts!(fx, { roots: request.roots, net: request.net, offline: request.offline, selected: request.selected, none: request.none, index: request.index }, ids)?
	var $facts = facts
	var $paths = paths
	var $seen = no_seen
	for fact in got {
		match fact {
			Record(r) => {
				$facts = $facts.append({ url: r.id, release: r.header.release })
				$paths = $paths.append({ id: r.id, entries: r.header.entries })
				if r.header.release.kind == Platform {
					$seen = $seen.append({ url: r.id, found: Ok(r.header.target_names) })
				}
			}
			Text(g) => match Ident.of_url(g.id) {
				Ok(_) => {
					release = Release.read({ path: g.path, text: g.text })?
					$facts = $facts.append({ url: g.id, release })
					# Slice 244c: the entries with their aliases, for the walk (`ResolveBase.walk_known`): the fact keeps none.
					$paths = $paths.append({ id: g.id, entries: Release.entries_of({ path: g.path, text: g.text })? })
					if release.kind == Platform {
						$seen = $seen.append({ url: g.id, found: BuildTarget.targets_of(g.text) })
					}
				}
				Err(Foreign) => {
					$paths = $paths.append({ id: g.id, entries: Release.entries_of({ path: g.path, text: g.text })? })
				}
			}
		}
	}
	Ok({ facts: $facts, paths: $paths, seen: $seen })
}

no_seen : List(BuildTarget.Seen)
no_seen = []

# The release URLs of a slot: its candidates and its current value (R-C10).
slot_urls : Pick.Slot -> List(Str)
slot_urls = |slot| slot.candidates.map(|c| c.url).concat(slot.current.map_ok(|url| [url]) ?? [])

# The URLs that platform slots have now, that a member wants a target of (R-C10), and that no fact has yet. A value that is no release URL is not read.
unread_current : List(Pick.Slot), List(BuildTarget.Want), List(ResolveBase.Fact) -> List(Str)
unread_current = |slots, wants, facts| slots
	.keep_if(|slot| slot.is_platform)
	.keep_oks(|slot| slot.current)
	.keep_if(|url| wants.any(|w| w.url == url) and Ident.of_url(url).is_ok() and !facts.any(|f| f.url == url))
	.fold(ResolveBase.no_names, |found, url| if (found.contains(url)) found else found.append(url))

# R-C10, OP10: when the gate left a platform slot with no release, the failure of the solver (R-C4) is the failure of the build target (exit 10). Another failure stays as it is.
no_target : List(Pick.Slot), { wants : List(BuildTarget.Want), seen : List(BuildTarget.Seen), before : List(ResolveBase.Fact), after : List(ResolveBase.Fact) }, Fail -> Fail
no_target = |slots, facts, fail| {
	out = |url| facts.before.any(|f| f.url == url and f.release.kind == Platform) and facts.after.any(|f| f.url == url and f.release.kind == App)
	read = |slot| slot_urls(slot).keep_if(|url| facts.before.any(|f| f.url == url))
	dead = slots.find_first(|slot| slot.is_platform and !read(slot).is_empty() and read(slot).all(out))
	lacking = |urls, w| urls.contains(w.url) and facts.seen.any(|s| s.url == w.url and (s.found.map_ok(|list| !list.contains(w.target)) ?? Bool.False))
	if fail.kind != NoTuple {
		fail
	} else {
		match dead {
			Ok(slot) => match facts.wants.find_first(|w| lacking(slot_urls(slot), w)) {
				Ok(w) => BuildTarget.no_release({ alias: slot.id, target: w.target })
				Err(_) => fail
			}
			Err(_) => fail
		}
	}
}

# Q2, R-AD33: a key of `talon.toml` whose release is a platform is not added as a package.
platform_wants : List({ key : Str, name : Str, urls : List(Str) }), List(ResolveBase.Fact) -> Try({}, Fail)
platform_wants = |wants, facts| {
	found = wants.join_map(|w| facts.keep_if(|f| f.release.kind == Platform and w.urls.contains(f.url)).map(|f| (w, f.url)))
	match found {
		[] => Ok({})
		[(w, url), ..] => match Add.decide({ selector: Err(None), chosen: { name: w.name, url, kind: Platform }, platform_flag: Bool.False, no_pin: Bool.False, as_alias: Ok(w.key), header: [] }) {
			Err(fail) => Err(fail)
			Ok(_) => Ok({})
		}
	}
}

key_of : OracleBase.Pair -> Db.Key
key_of = |pair| {
	hash = match Ident.of_url(pair.id) {
		Ok(ident) => ident.hash
		Err(_) => ""
	}
	{ hash, nightly: pair.nightly, target: "any" }
}

# The unit of a pair, for `Units.specs` and `Units.results`.
node_of : OracleBase.Pair -> Units.Node
node_of = |pair| match Ident.of_url(pair.id) {
	Ok(ident) => { hash: ident.hash, name: ident.name ?? pair.id, version: ident.version, is_platform: pair.is_platform }
	Err(_) => { hash: "", name: pair.id, version: "", is_platform: pair.is_platform }
}

# R-AL4, R-LF2: one round of the oracle loop. The keys that the command did not look up are asked of the db first (one call). Slice 206e3 (R-EF1, R-EF3, Q393): with an `Answer` index, then the rank 2 facts of these keys (`rank2_of`, after the db: rank 1 wins). Then the probes: R-P5 cuts them, the compiler starts, one `probes!` call runs the pairs, and the facts are written before the next step (R-PP4).
round! : Fx, ResolveBase.Request, PickLoop.Setup, ResolveBase.Probed, List(ResolveBase.Fact), List(OracleBase.Pair) => Try(ResolveBase.Probed, Fail)
round! = |fx, request, setup, probed, known, pairs| {
	unknown = pairs.map(key_of).keep_if(|key| !probed.looked.contains(key))
	if !unknown.is_empty() {
		rows = Facts.load!(fx, { roots: request.roots, keys: unknown })?
		local = probed.checks.concat(rows)
		reg = rank2_of(request.index, round_domain(probed, pairs), local, unknown)
		Ok({ ..probed, checks: local.concat(reg.facts), inferred: reg.unknown.concat(probed.inferred), looked: probed.looked.concat(unknown) })
	} else if setup.probes == Off {
		Err(Fail.new(Internal, "the lookup of the facts gave no result for each pair"))
	} else {
		probe_round!(fx, request, setup, probed, known, pairs)
	}
}

probe_round! : Fx, ResolveBase.Request, PickLoop.Setup, ResolveBase.Probed, List(ResolveBase.Fact), List(OracleBase.Pair) => Try(ResolveBase.Probed, Fail)
probe_round! = |fx, request, setup, probed, known, pairs| {
	max = setup.settings.max
	budget = match Units.budget({ max, started: probed.count, fixed: 0, wanted: pairs.len() }) {
		Ok(done) => done
		Err(Spent) => return Err(Units.spent({ max, left: 0 }))
	}
	if (budget.run == 0) return Err(Units.spent({ max, left: 0 }))
	# Slice 039b (R-P5): a download is for a probe that can start, so the step runs after the budget and before the compiler starts.
	# Slice 068b (R-AL4, R-DI8): a cut round asks for the `.roc-version` hints and runs the hinted pairs first. A round that the budget does not cut asks for none: all its pairs run.
	ordered = if (budget.cut) hinted!(fx, request, pairs) else pairs
	stepped = PickOptional.step!(fx, request, { settings: setup.settings, sizes: setup.optional.sizes, pairs: ordered.take_first(budget.run) }, probed.optional)?
	if (stepped.pairs.is_empty()) return Ok({ ..probed, optional: stepped.state })
	begun = begin!(fx, request, setup, { ..probed, optional: stepped.state })?
	started = { ..begun.started, installed: begun.started.installed.concat(stepped.state.got) }
	run = stepped.pairs
	pkgs = request.roots.pkgs
	var $groups = no_groups
	var $specs = []
	var $entries = []
	# One compiler can have 2 spellings (R-CV1): the started compiler keeps its id.
	of = |p| if (Pin.same_id(p.nightly, started.id)) started.id else p.nightly
	for id in run.map(of).fold([], |found, nightly| if (found.contains(nightly)) found else found.append(nightly)) {
		in_group = run.keep_if(|p| of(p) == id)
		nodes = in_group.map(node_of)
		on = on_compiler!(fx, request, started, id)?
		$groups = $groups.append({ id, nodes })
		made = Units.specs({ nodes, compiler: id, program: on.program, env: on.env, pkgs, timeout: setup.settings.timeout })
		$specs = $specs.concat(made)
		# Slice 264 (Q644): the name of the compiler in the text of a failure is the name that `Units.results` gets.
		named = if (id == started.id) setup.held ?? started.id else id
		$entries = $entries.concat(in_group.map2(made, |p, spec| { node: node_of(p), url: p.id, spec, compiler: named }))
	}
	# Slice 264 (R-FE1, R-FE4, R-AL4, R-PP2): the packages of the probes that start are in `packages/` before the probes start. The compiler that starts the probes runs `roc unbundle`. A probe that cannot start after that: Q644.
	fetching = { roots: request.roots, offline: request.offline, downloader: request.net.downloader, program: started.program }
	UnitFlow.touch!(fx, { roots: request.roots, now: request.now, started, base: started })
	ProbeFetch.fetch!(fx, fetching, $entries)?
	outputs = ProbeFetch.probes!(fx, fetching, |specs| fx.probes!({ pool: setup.settings.slots, specs, watch: Err(None) }), { lead: [], entries: $entries })?
	if (outputs.len() != $specs.len()) return Err(Fail.new(Internal, "the probes gave no result for each probe"))
	var $facts = []
	var $failure = Err(None)
	var $at = 0
	for g in $groups {
		results = Units.results({ nodes: g.nodes, outputs: outputs.drop_first($at).take_first(g.nodes.len()), nightly: g.id, compiler: if (g.id == started.id) setup.held ?? started.id else g.id, pkgs })
		$facts = $facts.concat(results.facts)
		$at = $at + g.nodes.len()
		match ($failure, results.failure) {
			(Err(None), Ok(fail)) => {
				$failure = Ok(fail)
			}
			_ => {}
		}
	}
	_ = Facts.save!(fx, { roots: request.roots, rows: $facts, existing: Replace })?
	# Slice 206e4 (R-SH3, R-PP4, Design Q539): the unit facts of the round go into the share queue, right after the write of the facts.
	ShareHook.enqueue!(fx, request, { facts: $facts, known, seen: begun.probed.seen, second: begun.probed.second, domain: round_domain(probed, pairs) })?
	match $failure {
		Ok(fail) => Err(fail)
		Err(None) => if budget.cut {
			Err(Units.spent({ max, left: pairs.len() - run.len() }))
		} else {
			Ok({ ..begun.probed, checks: begun.probed.checks.concat($facts), count: begun.probed.count + run.len() })
		}
	}
}

# Slice 068b, D3: a hint that fails is no hint (R-EF2: a hint only orders the search). Slice 206: the hints come from the index of the run (`PickLoop.hints!`).
# Slice 206e3 (R-AL4, R-EF1 rank 6, Q395): with an `Answer` index, `PairOrder.order_shared` with the `hints` of the answer.
hinted! : Fx, ResolveBase.Request, List(OracleBase.Pair) => List(OracleBase.Pair)
hinted! = |fx, request, pairs| {
	hints = PickLoop.hints!(fx, { net: request.net, roots: request.roots, offline: request.offline, index: request.index }, pairs)
	match request.index {
		Answer(a) => PairOrder.order_shared({ pairs, hints, shared: a.answer.hints })
		_ => PairOrder.order({ pairs, hints })
	}
}

no_groups : List({ id : Str, nodes : List(Units.Node) })
no_groups = []

# Slice 039: the program and the variables of a compiler of the probes. The compiler that started keeps its own. Another compiler is installed (the command downloaded it), so it needs no start: its `.last-use` is written (R-CC9).
on_compiler! : Fx, ResolveBase.Request, Start.Started, Str => Try({ program : Str, env : List((Str, Str)) }, Fail)
on_compiler! = |fx, request, started, id| {
	if (id == started.id) return Ok({ program: started.program, env: started.env })
	program = Launch.program!(fx, { roots: request.roots, id, installed: started.installed, path: request.compiler })?
	if started.installed.contains(id) {
		Launch.touch!(fx, request.roots, { id, now: request.now })
	}
	Ok({ program, env: started.env })
}

# The compiler of the probes starts once for the command (R-SO22, R-PH7). The facts that were read with the spelling of the held compiler get its id (R-CV1: one compiler, 2 spellings).
begin! : Fx, ResolveBase.Request, PickLoop.Setup, ResolveBase.Probed => Try({ started : Start.Started, probed : ResolveBase.Probed }, Fail)
begin! = |fx, request, setup, probed| match probed.started {
	Ok(started) => Ok({ started, probed })
	Err(None) => {
		held = setup.held ?? ""
		run = { roots: request.roots, path_roc: request.compiler, held, downloads: ResolveBase.ladder_downloads(request) }
		# R-SO14, R-SO19: `request.selected` is empty when no compiler was selected before the pick. The held compiler is then the pick (`HeldRoc.picked!`).
		started = if (request.selected == "" and !held.is_empty()) Start.run_picked!(fx, run)? else Start.run!(fx, run)?
		Ok({ started, probed: rekey({ ..probed, started: Ok(started) }, held, started.id) })
	}
}

rekey : ResolveBase.Probed, Str, Str -> ResolveBase.Probed
rekey = |probed, old, id| if old == id {
	probed
} else {
	{
		..probed,
		compiler: Ok(id),
		checks: probed.checks.map(|f| if (f.nightly == old) { ..f, nightly: id } else f),
		looked: probed.looked.map(|k| if (k.nightly == old) { ..k, nightly: id } else k),
	}
}

# R-EP10, R-EP11, Q1 (b) of slice 036: D is the compiler list (`Nightlies.list!` with the clock of the command) when it has the held compiler H, else `[H]` with no inferred fact. A list that cannot be read is no failure of the command.
# Then one `Facts.load!` for the rows of the releases of the slots on each compiler of D that the command has not looked up, and `Epochs.epochs` for the inferred facts.
# Slice 206e3 (R-EF1, R-EF3, R-EP12, R-EP15, Q393): with an `Answer` index, the rank 2 facts of these keys after the local rows (`rank2_of`), and `Matrix.found` with the `epochs` of the answer and the facts of rank 1 and rank 2.
wide! : Fx, ResolveBase.Request, PickLoop.Input, ResolveBase.Probed => Try(ResolveBase.Probed, Fail)
wide! = |fx, request, input, probed| {
	held = probed.compiler ?? ""
	official = match probed.listed {
		Ok(list) => list
		Err(NotRead) => PickLoop.releases!(fx, request)
	}
	next = { ..probed, listed: Ok(official) }
	# Slice 303b (R-RP4, Design Q709 item 6): H is a user build (not in the official list): D is the installed builds of its channel, oldest first (R-CH9: no order across channels).
	releases = if Channel.user_parts(held).is_ok() and !official.any(|r| r.id == held) {
		Launch.toolchains_all!(fx, request.roots)
			.keep_if(|id| Channel.user_order(id, held, []) != Err(NoOrder))
			.sort_with(
				|a, b| match Channel.user_order(a, b, []) {
					Ok(order) => order
					Err(NoOrder) => Same
				},
			)
			.map(|id| { id, published_at: 0, asset: Err(NoAsset) })
	} else {
		official
	}
	if releases.any(|r| r.id == held) {
		keys = domain_keys(input, releases, probed.looked)
		rows = Facts.load!(fx, { roots: request.roots, keys })?
		local = probed.checks.concat(rows)
		reg = rank2_of(request.index, releases, local, keys)
		found = Matrix.found({ domain: releases, epochs: epochs_of(request.index), facts: local.concat(reg.facts).concat(reg.fails) })
		# Slice 206e3b (Q522): the second search of a held move reads D again with the merged epochs. The inferred facts of the pairs that it infers again replace the old ones; the others stay.
		fresh = reg.unknown.concat(found.inferred)
		Ok({ ..next, domain: Ok(releases.map(|r| r.id)), checks: local.concat(reg.facts), looked: probed.looked.concat(keys), inferred: fresh.concat(probed.inferred.keep_if(|old| !fresh.any(|i| i.hash == old.hash and PinOrder.same_id(i.nightly, old.nightly)))) })
	} else {
		Ok({ ..next, domain: Ok([held]) })
	}
}

listed! : Fx, ResolveBase.Request, Nightlies.Source => Try(List(Nightlies.Release), [Unread])
listed! = |fx, request, source| Ok(listed_via!(fx, request, source)?.releases)

listed_via! : Fx, ResolveBase.Request, Nightlies.Source => Try({ releases : List(Nightlies.Release), fell : Try(Fallback.Fell, [None]) }, [Unread])
listed_via! = |fx, request, source| match Toolchain.host(fx.platform!()) {
	Err(_) => Err(Unread)
	Ok(host) => match Nightlies.list_of!(fx, { net: request.net, roots: request.roots, now: request.?real ?? request.now, offline: request.offline, host, source }) {
		Ok(found) => Ok({ releases: found.releases, fell: found.fell })
		Err(_) => Err(Unread)
	}
}

# The keys of each release of the slots (the candidates and the header value) on each compiler of D, less the keys that the command looked up.
domain_keys : PickLoop.Input, List(Nightlies.Release), List(Db.Key) -> List(Db.Key)
domain_keys = |input, releases, looked| input.slots
	.join_map(|slot| slot.candidates.map(|c| c.url).concat(slot.current.map_ok(|url| [url]) ?? []))
	.fold([], |found, url| if (found.contains(url)) found else found.append(url))
	.join_map(|url| releases.map(|r| { hash: hash_of(url), nightly: r.id, target: "any" }))
	.keep_if(|key| !looked.contains(key))

# Slice 206e3 (R-EF1 rank 2, R-EF3, R-EP12, Q393): the rank 2 facts of the `keys` from the `runs` and `nearest` of an `Answer` index on `domain` (`Matrix.rows`), for the keys that `local` (rank 1) does not have (`Matrix.real`: rank 1 wins, a `bot` row wins).
# `facts` are the rank 2 facts that are no `fail`: they go to the checks. A rank 2 `fail` has an unknown set of modules (Q393): it is no check row, but an inferred fact with no module (`unknown`), so it never decides alone (R-EP8) and the pair is probed.
# This is the check that `Matrix.unknown_sets` gives (`source: Inferred`, `modules: []`): `OracleDomain.checks` makes it from `unknown`. `fails` are the rank 2 `fail` facts for the epochs (R-EP6). Another index: none.
rank2_of : ClosureIndex.Source, List(Nightlies.Release), List(Db.Fact), List(Db.Key) -> { facts : List(Db.Fact), fails : List(Db.Fact), unknown : List(Epochs.Inferred) }
rank2_of = |index, domain, local, keys| match index {
	Answer(a) => Matrix.rank2({ answer: a.answer, domain, local, keys })
	_ => { facts: [], fails: [], unknown: [] }
}

# Slice 206e3 (R-EP15): the `epochs` of an `Answer` index. Another index has none (`Matrix.found` is then `Epochs.epochs`).
epochs_of : ClosureIndex.Source -> List(Wire.Epoch)
epochs_of = |index| match index {
	Answer(a) => a.answer.epochs
	_ => []
}

# Slice 206e3 (reading 2 of the slice file): the compilers of a round for `Matrix.rows`: the compilers of the pairs, each once, with the time of the compiler list when the command read it, else the date of the tag (R-NS1). No list is read.
round_domain : ResolveBase.Probed, List(OracleBase.Pair) -> List(Nightlies.Release)
round_domain = |probed, pairs| {
	known = probed.listed ?? []
	pairs
		.map(|p| p.nightly)
		.fold([], |found, id| if (found.contains(id)) found else found.append(id))
		.map(|id| known.find_first(|r| PinOrder.same_id(r.id, id)).map_ok(|r| { ..r, id }) ?? { id, published_at: 0, asset: Err(NoAsset) })
}
