import Answer
import Consent
import Db
import Facts
import Fail
import Fx
import Launch
import Mode
import Net
import Nightlies
import Pin
import Probe
import ProbeFetch
import ProbeRange
import Registry
import RocInstall
import Roots
import Toolchain
import Units
import WaitFlow

## The command code of `tln probe --range` (slice 037, R-PB3, R-PB4, R-PP2, R-PP4, R-P5, R-AL4, R-NS3, R-C7; slice 037c: R-NI4, R-DL1, R-DL4, R-DL5, R-DL6). The pure rounds are `ProbeRange.step`. The calls, in order (the L2 cases `probe/pc2-range` and `probe/pd1-downloads` fix them):
##
## | Step | Call |
## | --- | --- |
## | 1 | `fx.platform!`, then the compiler list (R-CV1): `Nightlies.list!` for `Direct`, `Nightlies.list_of!` for a registry (slice 269d2b). D is the candidates of the list in the order of R-NS1 (R-EP11). A list that cannot be read is the failure of the run |
## | 2 | One `Facts.load!` for all releases of D (R-AL4) |
## | 3 | `Launch.child_env!` (one `canonical!` call) |
## | 4 | Phase 1 (R-P5 "installed nightlies are tried first"). Rounds. `ProbeRange.step` with the installed candidates as `askable`, `Units.budget` (R-P5), `Launch.program!` and `Launch.touch!` for each compiler (R-CC9), one `fx.probes!` call, `Units.results` for each probe, one `Facts.save!` with `Replace` (R-PP4) |
## | 5 | Phase 2, only when phase 1 ended with no cut. `ProbeRange.step` with all the candidates that the `nightly` switch and `min-release-age` allow as `askable` (R-NS3, R-C7). A `Done` ends the search. A `Need` is one more round, with the table below |
##
## Phase 2 (slice 037c, the tested reading: questions Q1 to Q6 of `docs/slices/037c-probe-downloads.md`). `ids` are the releases of the `Need`. The steps of one round, in this order:
##
## | # | Step | Rule |
## | --- | --- | --- |
## | 1 | `Units.budget` over `ids.len()` (a download is for a probe that can start: no room, no download). `wanted` is the first `room.run` ids. A `cut` ends the search after this round, as in phase 1 | R-P5 |
## | 2 | `Consent.optional_round` with `wanted`, the installed ids, `left` (the cap `probe.max-toolchains` minus the downloads tried so far) and the sizes of the list | R-DL6 |
## | 3 | `Consent.optional_want` with `count` = `fetch.len()`, the mode, `--yes` and `--probe-downloads`. `Nothing`: the search ends. `Skip`: `fx.err!` of `Consent.optional_skipped`, then the search ends (no `tty!` call, no prompt). `Download`: step 4 | R-NI4, R-DL4 |
## | 4 | For each id of `fetch`, in order: `RocInstall.offer!` (`Present`: the compiler is installed, no download), then `fx.err!` of `Consent.optional_line`, then `RocInstall.install_offer!`. A failure of `offer!` or of `install_offer!` is a warning on stderr (`Consent.optional_failed`): the release gets no fact (R-P3) and is not asked again. A failed download counts for the cap | R-DL6, R-P3 |
## | 5 | The round of probes for `asked` without the ids that failed, with the installed list that has the new ids (steps of phase 1). The ids that the cap dropped, and the ids that failed, are not askable for the rest of the search | R-PP2, R-PP4 |
##
## At the end of phase 2, when the cap is above 0 and the cap dropped releases, one line `Consent.optional_capped` on stderr. The number of downloads that went well is `Found.downloads` (`data.downloads`, as slice 025 Q7).
ProbeSearch :: [].{

	## `hash` and `node` name the target. `installed` are the ids of `<cache>/toolchains`. `path` is the `roc` on `PATH` (the program of a link or a copy is not needed: an installed id has its own file). `env` is the environment of the process (`RocInstall.offer!`).
	## `flag`, `yes` and `mode` are the facts of `Consent.optional_want`: `--probe-downloads`, `--yes` and the mode of the run. The cap is `probe.max_toolchains`.
	Run : {
		roots : Roots,
		net : Net.Settings,
		now : U64,
		real ?: U64,
		offline : Bool,

		## Slice 265: the release URL of the node (`""`: not known, no second fetch of a dir that is gone).
		url ?: Str,
		node : Units.Node,
		installed : List(Str),
		path : Try({ id : Str, path : Str }, [NoCompiler]),
		nightly : Bool,
		min_age : U64,
		exclude : List(Str),
		probe : Probe.Settings,
		env : List((Str, Str)),
		flag : Try(Answer, [NoFlag]),
		yes : Bool,
		mode : Mode,

		## Slice 269c2 (B9, Q648): the `roc:` pin of the project. The search is in the line of the pin: a release pin reads the release list only, and no compiler of the other line is probed or downloaded. No pin: the nightlies, as before.
		pin : Try(Str, [NoPin]),

		## Slice 269d2b (B6, Q647, R-CV1, R-NS3, Q269d2b-2): the source of the compiler list of the run (`IndexQuery.list_source`). Left out: `Direct`.
		list ?: Nightlies.Source,

		## Slice 294 (R-DA13, R-DA14): the facts of the drawing of the probe rounds (`WaitFlow.facts`). Left out: no drawing.
		wait ?: WaitFlow.Facts,
	}

	## What the search found: the range, `facts` (R-PB9: only the facts that this run probed, in the probe order, not the stored rows), the number of probes that started, the failure of the budget when `probe.max` cut a round, the number of releases of D with no fact (for `ProbeCmd.stop`), and the number of compilers that the search downloaded.
	Found : { found : ProbeRange.Found, probes : U64, cut : Try(Fail, [None]), unseen : U64, downloads : U64, facts : List(Db.Fact) }

	run! : Fx, ProbeSearch.Run => Try(ProbeSearch.Found, Fail)
	run! = |fx, run| {
		host = Toolchain.host(fx.platform!())?
		list_facts = { net: run.net, roots: run.roots, now: run.?real ?? run.now, offline: run.offline, host }
		stable = match run.pin {
			Ok(pin) => Pin.same_line(pin, "0.0.0")
			Err(NoPin) => Bool.False
		}
		# Slice 269c2 (B9): each list has one line, so D, the askable ids and the downloads are in the line of the pin.
		# Slice 269d2b (B6, Q647, Q269d2b-1): a registry list has both lines, so the search keeps the line of the pin. No fall back of R-RG9 (the search can download): a failure of the built-in default names `TALON_REGISTRY=direct`.
		source = run.?list ?? Direct
		listed = match source {
			Direct => {
				got = if (stable) Nightlies.list_stable!(fx, list_facts)? else Nightlies.list!(fx, list_facts)?
				{ releases: got.releases }
			}
			Registry(_) => {
				got = Nightlies.list_of!(fx, { net: run.net, roots: run.roots, now: list_facts.now, offline: run.offline, host, source, fall: Bool.False }).map_err(no_flag)?
				# Slice 269d2b (Q269d2b-3 (b), R-NS2, R-C6): a yanked id leaves D, as if it were not listed.
				{ releases: Nightlies.not_yanked({ releases: got.releases.keep_if(|r| Pin.same_line(r.id, "0.0.0") == stable), yanked: got.yanked }) }
			}
		}
		domain = Nightlies.candidates(listed.releases).map(|r| r.id)
		allowed = Toolchain.domain({ releases: listed.releases, now: run.now, min_age: run.min_age, nightly: run.nightly, exclude: run.exclude }).auto
		askable = allowed.keep_if(|id| run.installed.contains(id))
		hash = run.node.hash
		rows = Facts.load!(fx, { roots: run.roots, keys: domain.map(|id| { hash, nightly: id, target: "any" }) })?
		env = Launch.child_env!(fx, run.roots, { opted_out: Bool.False })
		start = { facts: rows, probes: 0, cut: Err(None) }
		# Slice 294 (R-DA11, R-HF1): the terminal is asked at the first round that probes, once; the `Fx` that keeps the answer goes on.
		phase1 = rounds!(fx, run, { domain, askable, env }, start, lazy_of(run))?
		first = phase1.state
		wide = { allowed, sizes: sizes_of(listed.releases) }
		more = { facts: first.facts, probes: first.probes, cut: first.cut, have: run.installed, tried: 0, downloads: 0, removed: [], dropped: 0 }
		ended = if (first.cut.is_ok()) Ok(more) else more!(phase1.fx, run, { domain, askable, env }, wide, more, phase1.lazy)
		last = ended?
		if run.probe.max_toolchains > 0 and last.dropped > 0 {
			fx.err!("${Consent.optional_capped({ cap: run.probe.max_toolchains, dropped: last.dropped })}\n")
		}
		input = { hash, domain, askable, facts: last.facts, epochs: [] }
		Ok({
			found: ProbeRange.found(input),
			probes: last.probes,
			cut: last.cut,
			unseen: domain.count_if(|id| !last.facts.any(|f| f.hash == hash and f.nightly == id and f.target == "any")),
			downloads: last.downloads,
			facts: last.facts.drop_first(rows.len()),
		})
	}
}

World : { domain : List(Str), askable : List(Str), env : List((Str, Str)) }

State : { facts : List(Db.Fact), probes : U64, cut : Try(Fail, [None]) }

# One round and the next, until `step` is done or the budget cuts a round.
rounds! : Fx, ProbeSearch.Run, World, State, Lazy => Try({ state : State, fx : Fx, lazy : Lazy }, Fail)
rounds! = |fx, run, world, state, lazy| match ProbeRange.step({ hash: run.node.hash, domain: world.domain, askable: world.askable, facts: state.facts, epochs: [] }) {
	Done(_) => Ok({ state, fx, lazy })
	Need(ids) => {
		room = Units.budget({ max: run.probe.max, started: state.probes, fixed: 0, wanted: ids.len() }) ?? { run: 0, cut: Bool.True }
		asked = ids.take_first(room.run)
		cut = if (room.cut) Ok(Units.spent({ max: run.probe.max, left: ids.len() - asked.len() })) else Err(None)
		if asked.is_empty() {
			Ok({ state: { ..state, cut }, fx, lazy })
		} else {
			made = round!(fx, run, world, asked, lazy)?
			next = { facts: state.facts.concat(made.facts), probes: state.probes + asked.len(), cut }
			if (room.cut) Ok({ state: next, fx: made.fx, lazy: made.lazy }) else rounds!(made.fx, run, world, next, made.lazy)
		}
	}
}

# One round (R-PP2): the compilers are touched, the probes start in one call, the facts of the round are written at once (R-PP4). The first probe with no fact is the failure, after the facts are saved.
# Slice 294 (R-DA11, R-DA13, R-DA14, R-HF1): `lazy` is the look of the round. `Ask`: the terminal is asked here (`WaitFlow.looked!`), only when the round has a probe. The result has the `Fx` and the look for the next rounds.
round! : Fx, ProbeSearch.Run, World, List(Str), Lazy => Try({ facts : List(Db.Fact), fx : Fx, lazy : Lazy }, Fail)
round! = |fx_in, run, world, asked, lazy| {
	fx = fx_in
	pkgs = run.roots.pkgs
	var $specs = []
	var $entries = []
	for id in asked {
		program = Launch.program!(fx, { roots: run.roots, id, installed: run.installed, path: run.path })?
		Launch.touch!(fx, run.roots, { id, now: run.now })
		made = Units.specs({ nodes: [run.node], compiler: id, program, env: world.env, pkgs, timeout: run.probe.timeout })
		$specs = $specs.concat(made)
		$entries = $entries.concat(made.map(|spec| { node: run.node, url: run.?url ?? "", spec, compiler: id }))
	}
	seen = match lazy {
		Known(known) => { look: known, fx, lazy }
		Ask(facts) =>
			if $specs.is_empty() {
				{ look: Off, fx, lazy }
			} else {
				got = WaitFlow.looked!(fx, facts)
				{ look: got.look, fx: got.fx, lazy: Known(got.look) }
			}
	}
	look = seen.look
	# Slice 294 (R-DA13, R-DA14): the round is one display, the node on the compilers of the round.
	subject = if (run.node.version.is_empty()) run.node.name else "${run.node.name} ${run.node.version}"
	# Slice 265 (Q644): a unit probe that cannot start is `Units.did_not_start` (exit 18), after one fetch again of a package dir that is gone (`--offline`: none).
	outputs = ProbeFetch.probes!(fx, { roots: run.roots, offline: run.offline, downloader: run.net.downloader, program: $specs.first().map_ok(|spec| spec.program) ?? "" }, |all| WaitFlow.probes!(fx, look, { pool: run.probe.slots, specs: all, round: all.map(|spec| { subject: subject, compiler: spec.compiler, build: Bool.False }) }), { lead: [], entries: $entries })?
	if (outputs.len() != asked.len()) return Err(Fail.new(Internal, "the probes gave no result for each probe"))
	results = asked.map2(outputs, |id, output| Units.results({ nodes: [run.node], outputs: [output], nightly: id, compiler: id, pkgs }))
	made = results.join_map(|r| r.facts)
	_ = Facts.save!(fx, { roots: run.roots, rows: made, existing: Replace })?
	match results.keep_oks(|r| r.failure).first() {
		Ok(fail) => Err(fail)
		Err(_) => Ok({ facts: made, fx: seen.fx, lazy: seen.lazy })
	}
}

# Phase 2 (R-NI4): `allowed` are the releases that the switch and `min-release-age` allow. `sizes` are the asset sizes of the list.
Wide : { allowed : List(Str), sizes : List({ id : Str, size : U64 }) }

# `have` are the installed ids (also the downloaded ones). `tried` counts the downloads that started (a failed one too, R-DL6). `removed` are the ids that are not asked again (failed or dropped by the cap). `dropped` counts the ids that the cap dropped.
More : { facts : List(Db.Fact), probes : U64, cut : Try(Fail, [None]), have : List(Str), tried : U64, downloads : U64, removed : List(Str), dropped : U64 }

sizes_of : List(Nightlies.Release) -> List({ id : Str, size : U64 })
sizes_of = |releases| releases.keep_oks(
	|r| match r.asset {
		Ok(asset) => Ok({ id: r.id, size: asset.size })
		Err(_) => Err(NoAsset)
	},
)

# One round of phase 2: the budget, the downloads that the cap and the opt-in allow, the probes, then the next round.
more! : Fx, ProbeSearch.Run, World, Wide, More, Lazy => Try(More, Fail)
more! = |fx, run, world, wide, state, lazy| {
	askable = wide.allowed.keep_if(|id| !state.removed.contains(id))
	match ProbeRange.step({ hash: run.node.hash, domain: world.domain, askable, facts: state.facts, epochs: [] }) {
		Done(_) => Ok(state)
		Need(ids) => {
			room = Units.budget({ max: run.probe.max, started: state.probes, fixed: 0, wanted: ids.len() }) ?? { run: 0, cut: Bool.True }
			wanted = ids.take_first(room.run)
			cut = if (room.cut) Ok(Units.spent({ max: run.probe.max, left: ids.len() - wanted.len() })) else Err(None)
			if wanted.is_empty() {
				Ok({ ..state, cut })
			} else {
				plan = Consent.optional_round({ ids: wanted, installed: state.have, left: run.probe.max_toolchains - state.tried, sizes: wide.sizes })
				match Consent.optional_want({ count: plan.fetch.len(), mode: run.mode, yes: run.yes, flag: run.flag }) {
					Nothing => Ok({ ..state, dropped: state.dropped + plan.dropped.len() })
					Skip => {
						fx.err!("${Consent.optional_skipped({ count: plan.fetch.len(), size: plan.size })}\n")
						Ok(state)
					}
					Download => {
						fetched = fetch!(fx, run, plan.fetch, state, lazy)
						got = fetched.got
						after = probed!(fetched.fx, run, world, { plan, got, cut, state }, fetched.lazy)?
						if (room.cut) Ok(after.more) else more!(after.fx, run, world, wide, after.more, after.lazy)
					}
				}
			}
		}
	}
}

Plan : { asked : List(Str), fetch : List({ id : Str, size : U64 }), dropped : List(Str), size : U64 }

Got : { have : List(Str), failed : List(Str), tried : U64, downloads : U64 }

# The probes of the asked releases that did not fail to download, with the new ids in the installed list.
probed! : Fx, ProbeSearch.Run, World, { plan : Plan, got : Got, cut : Try(Fail, [None]), state : More }, Lazy => Try({ more : More, fx : Fx, lazy : Lazy }, Fail)
probed! = |fx, run, world, step, lazy| {
	ids = step.plan.asked.keep_if(|id| !step.got.failed.contains(id))
	made = if (ids.is_empty()) { facts: [], fx, lazy } else round!(fx, { ..run, installed: step.got.have }, world, ids, lazy)?
	Ok({
		more: {
			facts: step.state.facts.concat(made.facts),
			probes: step.state.probes + ids.len(),
			cut: step.cut,
			have: step.got.have,
			tried: step.got.tried,
			downloads: step.got.downloads,
			removed: step.state.removed.concat(step.got.failed).concat(step.plan.dropped),
			dropped: step.state.dropped + step.plan.dropped.len(),
		},
		fx: made.fx,
		lazy: made.lazy,
	})
}

# The downloads of one round, in order. A failure is a warning: the release gets no fact (R-P3) and is not asked again.
# Slice 294 (R-HF1): the look and the `Fx` that keeps the answer of the terminal go from one download to the next, and to the round after them.
fetch! : Fx, ProbeSearch.Run, List({ id : Str, size : U64 }), More, Lazy => { got : Got, fx : Fx, lazy : Lazy }
fetch! = |fx_in, run, list, state, lazy_in| {
	var $got = { have: state.have, failed: [], tried: state.tried, downloads: state.downloads }
	var $fx = fx_in
	var $lazy = lazy_in
	for item in list {
		fx = $fx
		done = RocInstall.fetch_optional_seen!(fx, { id: item.id, env: run.env, offline: run.offline, list: kept(run.?list ?? Direct), wait: flags_of(run) }, to_wait($lazy))
		$fx = done.fx
		$lazy = from_wait(done.look, $lazy)
		match done.got {
			Ok(Present) => {
				$got = { ..$got, have: $got.have.append(item.id) }
			}
			Ok(Installed) => {
				$got = { ..$got, have: $got.have.append(item.id), tried: $got.tried + 1, downloads: $got.downloads + 1 }
			}
			Err(fail) => {
				fx.err!("${Consent.optional_failed({ id: item.id, text: fail.message })}\n")
				$got = { ..$got, failed: $got.failed.append(item.id), tried: $got.tried + 1 }
			}
		}
	}
	{ got: $got, fx: $fx, lazy: $lazy }
}

to_wait : Lazy -> WaitFlow.Lazy
to_wait = |lazy| match lazy {
	Ask(facts) => Ask(facts)
	Known(Line(style)) => Line(style)
	Known(Off) => Off
}

# The look after a download: a known look stays known. `Ask` (no terminal test was made) keeps the look of the loop.
from_wait : WaitFlow.Lazy, Lazy -> Lazy
from_wait = |look, before| match look {
	Line(style) => Known(Line(style))
	Off => Known(Off)
	Ask(_) => before
}

# Slice 269d2b (R-IX4): a download of phase 2 uses the kept rows of the list that `run!` read (no second request).
kept : Nightlies.Source -> Nightlies.Source
kept = |source| match source {
	Direct => Direct
	Registry(r) => Registry({ ..r, kept: Bool.True, first: Bool.False })
}

# Slice 269d2b (Q269d2b-1, as `RocInstall.latest!`): `probe` has no `--registry` flag, so the text of the built-in default names `TALON_REGISTRY=direct`.
no_flag : Fail -> Fail
no_flag = |fail| match fail.fallback {
	Ok(_) => { ..fail, message: Registry.no_flag_text(fail.message) }
	Err(None) => fail
}

# Slice 294 (R-DA11, R-HF1): the look of the probe rounds. `Ask`: not known yet (the terminal is asked at the first round that probes). `Known`: the look, with no more call.
Lazy : [Ask(WaitFlow.Facts), Known([Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })])]

lazy_of : ProbeSearch.Run -> Lazy
lazy_of = |run| match run.?wait {
	Ok(facts) => Ask(facts)
	Err(_) => Known(Off)
}

# Slice 294 (R-DA11): the flags of the downloads of phase 2. No `wait`: `--quiet`, so no drawing.
flags_of : ProbeSearch.Run -> { quiet : Bool, json : Bool, bird : Bool }
flags_of = |run| match run.?wait {
	Ok(facts) => { quiet: facts.quiet or facts.setting == Off, json: facts.json, bird: facts.bird }
	Err(_) => { quiet: Bool.True, json: Bool.False, bird: Bool.False }
}
