import Channel
import Compiler
import Consent
import DownloadAsk
import Fail
import Fallback
import Fx
import Launch
import Nightlies
import NightlyPlan
import Pin
import Prompt
import ResolveBase
import RocInstall
import Roots
import Toolchain
import Vars
import WaitFlow

## Command code (TESTING.md 2.2, part C) of the free nightly of `tln upgrade` (slice 039: R-SP8, R-SP9, R-SP12, R-UP6, R-BL3, R-NI12, R-DL1, R-DL3 to R-DL5, R-NI5). `InstallFlow.resolve!` calls `plan!` after the pin of the header is known and before the oracle loop.
## The calls, in order (the L2 cases `upgrade/ur1-roc` and `upgrade/ur2-consent` fix them):
##
## | Step | Call | Rule |
## | --- | --- | --- |
## | 1 | `fx.platform!`, `Toolchain.host`, `Nightlies.list!` (the cache of the list, R-DI2, then `compat.db`, slice 030b). A list that cannot be read (the failure of `Nightlies.list!`, or `Toolchain.offline_no_list` for `--offline` with no cached page) is the failure of the command when the name `roc` is given. With no names the nightly stays H: `Plan.free` is `Err(Held)`, `Plan.note` is `the compiler list could not be read; roc stays <H>` (Q1 answer, TW24 text), and the packages upgrade as usual. `Toolchain.range_failed` (exit 10) when no compiler is allowed (R-NS2) | R-UP6, R-NS2, R-DI12 |
## | 2 | `Launch.toolchains!` (one `list_dirs!` of `<cache>/toolchains`), `NightlyPlan.pick` | R-SP12, R-C7, R-UP1 |
## | 3 | The downloads that the command needs: the newest compiler N (it names it, R-UP6) when it is not installed, and the compiler H that the header holds when it is not installed (the baseline, R-BL3). `RocInstall.offer!` for each, N first | R-UP6, R-BL3 |
## | 4 | One prompt for the run (R-DL1), the table below. Then `RocInstall.install_offer!` for each download, N first | R-NI12, R-NI5, R-DL1 |
##
## Slice 039b (R-NI4, R-DL6, R-UP6; the stub of this slice does not wire it): `Plan` gets a field `optional : { ids : List(Str), sizes : List({ id : Str, size : U64 }) }`, the value of `NightlyPlan.optional` over the same facts as step 2 (the installed list is the one before the downloads of step 4; N and H are no optional ids).
## `PickFlow.prepare!` passes it to the oracle loop (`PickLoop.Setup`), which starts `PickOptional.State.open` with `ids`. `Plan.free` stays the list of `NightlyPlan.pick.askable`: the loop adds the open optional ids to it for each step. A plan with `free: Err(Held)` has no optional ids.
## `Plan.downloads` counts the required downloads of this plan only. `InstallFlow.finish!` adds `PickOptional.State.downloads` for the optional ones.
##
## The prompt (U5, reading (c): it asks for the required downloads only (N, H). An optional compiler is never in the prompt: with no opt-in the search skips it (the line of R-DL4), with the opt-in it is downloaded when a pair needs it, with no second prompt. Slice 039b, rows marked U5):
##
## | N | H | Prompt | Rule |
## | --- | --- | --- | --- |
## | installed | installed | none | |
## | missing | installed | `Consent.roc_install` (default Yes, the command names the download). No person: no prompt, the download starts (R-DL4). `TALON_AUTO_INSTALL=no` does not refuse (the command names it) | R-NI12, R-DL3, R-DL4 |
## | any | missing | `Consent.use_download` for the missing ones, default Yes, one prompt (R-DL1). `Consent.required_want` for H decides (as `roc use`): flags answer, a person is asked, no person exits 13 (`Consent.download_stop`), `TALON_AUTO_INSTALL=no` is `Consent.download_refused` | R-NI5, R-DL1, R-DL5, R-BL3 |
NightlyFlow :: [].{

	## `free` are the values of the compiler slot (`NightlyPlan.pick.askable`), `Err(Held)` when the slot is not free (also when only H can be asked, or when the list could not be read: Q1). `releases` is the compiler list that `plan!` read (slice 089): `Ok([])` when it could not be read, `Err(NotRead)` for a plan that read nothing. The oracle loop starts with it (`Probed.listed`), so the command reads the list once. `downloads` is the number of compilers that this command installed. `note` is a line
	## for stdout and `data.notes` (the list could not be read, or R-C16: the young N that only a pattern of `min-release-age-exclude` keeps visible).
	Plan : { free : Try(List(Str), [Held]), releases : Try(List(Nightlies.Release), [NotRead]), newest : Try(Str, [NoneKnown]), optional : { ids : List(Str), sizes : List({ id : Str, size : U64 }) }, downloads : U64, note : Try(Str, [None]), fell : Try(Fallback.Fell, [None]), look : [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })] }

	## R-WS4, Q3: `NightlyPlan.unify` for a request (`free` is `request.command == Upgrade` and `NightlyPlan.scope(request.names).nightly == Free`): the rows for `Pin.decide` and `differ`.
	unify : ResolveBase.Request, List({ file : Str, pin : Try(Str, [NoPin]), changes : Bool }) -> { members : List({ file : Str, pin : Try(Str, [NoPin]), changes : Bool }), differ : Bool }
	unify = |request, members| NightlyPlan.unify({ members, free: is_free(request) })

	## R-RP1: `NightlyPlan.moved_to` for a request (same `free`). `differ` is `unify(...).differ`.
	moved_to : ResolveBase.Request, Bool, Try(Str, [NoCompiler]), Try(Str, [None]) -> Try(Str, [Same])
	moved_to = |request, differ, held, nightly| NightlyPlan.moved_to({ free: is_free(request), unify: differ, held, nightly })

	## R-RP1: the pin edit of one member for the new id, with its line (`NightlyPlan.pin_line({ old: member.locked.roc, id })`): `{ file: member.file, op: Pin(id), line, did: Pinned(id) }`. `Err(Same)` when the member has the pin.
	pin_edit : Vars.Member, Str -> Try(ResolveBase.Edit, [Same])
	pin_edit = |member, id| NightlyPlan.pin_line({ old: member.locked.roc, id }).map_ok(|line| { file: member.file, op: Pin(id), line, did: Pinned(id) })

	## Slice 039c (R-RP4, D1, D3): the values of the movable compiler of the second search of `upgrade X`: `NightlyPlan.movable` over the installed compilers (`Launch.toolchains!` and the compiler on `PATH`). `releases` is the list that the command read (`PickLoop.releases!`): this function does not read it.
	## `[held]` when `releases` is empty, before the read of the installed compilers.
	## Slice 346 (R-C17, R-SP23, Design Q747 (2)): `hidden` are the installed compilers that `min-release-age` alone hides from the values (`NightlyPlan.hidden_movable`), over the same read: the hidden compilers of the rerun of R-C17. A user build is never hidden.
	movable! : Fx, ResolveBase.Request, { loaded : ResolveBase.Loaded, settings : ResolveBase.Settings }, { held : Str, snapshot : Try(U64, [None]), releases : List(Nightlies.Release) } => { values : List(Str), hidden : List(Nightlies.Release) }
	movable! = |fx, request, ctx, run| {
		if (run.releases.is_empty()) return { values: [run.held], hidden: [] }
		on_path = match request.compiler {
			Ok(found) => [found.id]
			Err(NoCompiler) => []
		}
		# Slice 303b (R-RP4, Design Q709 item 6): one `list_dirs!` call. A user build of the channel of H that is newer than H is a value too (R-CH13). A build of another channel never is (R-CH9).
		all = Launch.toolchains_all!(fx, request.roots)
		installed = all.keep_if(|id| Channel.user_parts(id).is_err()).concat(on_path)
		facts = { releases: run.releases, req: ctx.loaded.intent.toolchain.roc ?? Any, now: request.now, min_age: ctx.settings.min_age, snapshot: run.snapshot, nightly: ctx.settings.nightly, exclude: ctx.settings.exclude, held: run.held, installed }
		official = NightlyPlan.movable(facts)
		newer = all.keep_if(|id| Channel.user_order(id, run.held, []) == Ok(After))
		{ values: official.concat(newer.keep_if(|id| !official.contains(id))), hidden: NightlyPlan.hidden_movable(facts) }
	}

	## Slice 343 (R-C17, Design Q744 (2)): the compilers of the free nightly that `min-release-age` alone hides (`NightlyPlan.hidden_in` in the line of `plan!`). `releases` is the list that the command read. `Stays` (no free nightly) gives none.
	hidden : ResolveBase.Request, { loaded : ResolveBase.Loaded, settings : ResolveBase.Settings }, { held : Str, snapshot : Try(U64, [None]), releases : List(Nightlies.Release) } -> List(Nightlies.Release)
	hidden = |request, ctx, run| {
		facts = { releases: run.releases, req: ctx.loaded.intent.toolchain.roc ?? Any, now: request.now, min_age: ctx.settings.min_age, snapshot: run.snapshot, nightly: ctx.settings.nightly, exclude: ctx.settings.exclude, held: run.held, installed: [] }
		match NightlyPlan.switch_line({ held: run.held, nightly: ctx.settings.nightly, source: ctx.settings.nightly_from }) {
			Stays => []
			Releases => NightlyPlan.hidden_in(facts, Releases)
			Own => NightlyPlan.hidden_in(facts, Own)
		}
	}

	## `held` is H, the compiler of the header (`Pin.Decision.held`). `snapshot` is the time of `--snapshot` (R-C7). The steps and the prompt table are in the comment above.
	plan! : Fx, ResolveBase.Request, ResolveBase.Loaded, ResolveBase.Settings, { held : Str, snapshot : Try(U64, [None]) } => Try(NightlyFlow.Plan, Fail)

	##
	## Slice 269c2 (B6, Q648, Q269c2-3, Q269c2-4): the free compiler stays in the line of H. `NightlyPlan.switch_line`: `Stays` (the switch is off in `config.toml` or by `TALON_NIGHTLY`, H a nightly) reads no list and gives the plan of a held compiler with the note of `NightlyPlan.switch_note`;
	## `Releases` (the switch is off in `talon.toml`) picks in the release line. H of no line (a `git-`, `link-`, `copy-` build) reads no list: no free compiler. In `direct` mode a release H (or `Releases`) reads the release list too (`Nightlies.list_lines!`).
	plan! = |fx, request, loaded, settings, facts| {
		switch = { held: facts.held, nightly: settings.nightly, source: settings.nightly_from }
		line = NightlyPlan.switch_line(switch)
		held_plan = |note| Ok({ free: Err(Held), releases: Err(NotRead), newest: Err(NoneKnown), optional: { ids: [], sizes: [] }, downloads: 0, note, fell: Err(None), look: Unknown })
		match line {
			Stays => return stays!(fx, request, { held: facts.held, note: NightlyPlan.switch_note(switch).map_ok(|text| text.drop_prefix("note: ")) })
			_ => {}
		}
		if (!Pin.same_line(facts.held, facts.held)) return held_plan(Err(None))
		pick_line = match line {
			Releases => Releases
			_ => Own
		}
		stable = pick_line == Releases or Pin.same_line(facts.held, "0.0.0")
		match listed!(fx, request, stable) {
			# R-RG9: a list read that fell back makes the rest of the plan `direct` (the offers read the GitHub list), and `fell` goes to the caller.
			Ok(read) => known!(fx, ResolveBase.routed(request, read.fell), { loaded, settings }, { held: facts.held, snapshot: facts.snapshot, releases: read.releases, fell: read.fell, line: pick_line })
			Err(fail) => if (request.names.contains("roc")) Err(fail) else Ok({ free: Err(Held), releases: Ok([]), newest: Err(NoneKnown), optional: { ids: [], sizes: [] }, downloads: 0, note: Ok("the compiler list could not be read; roc stays ${facts.held}"), fell: Err(None), look: Unknown })
		}
	}
}

# R-UP6, R-UP12: `tln upgrade` with no names, or with the name `roc`, frees the nightly.
is_free : ResolveBase.Request -> Bool
is_free = |request| ResolveBase.free_nightly(request)

# Step 1: the list of the host. `--offline` with no cached page is a failure.
# Slice 206e2 (R-CV1, R-AP19, Design Q489): with a registry the list is the registry list (`ResolveBase.list_first`, `log:N` hides the rows above N). A list that cannot be read acts as in `direct`.
# Slice 269c2 (B6, Q650 D7): `stable` (a release H, or the release line of `Releases`) in `direct` mode reads the release list of `roc-lang/roc` after the nightlies (`Nightlies.list_lines!`).
listed! : Fx, ResolveBase.Request, Bool => Try({ releases : List(Nightlies.Release), fell : Try(Fallback.Fell, [None]) }, Fail)
listed! = |fx, request, stable| {
	host = Toolchain.host(fx.platform!())?
	match ResolveBase.list_first(request) {
		Direct if stable => {
			both = Nightlies.list_lines!(fx, { net: request.net, roots: request.roots, now: request.?real ?? request.now, offline: request.offline, host })?
			if (both.source == Missing) return Err(Toolchain.offline_no_list({}))
			return Ok({ releases: both.releases, fell: Err(None) })
		}
		_ => {}
	}
	# Slice 269b (Q651 (D)): the list is for a compiler download: no fall back of R-RG9.
	found = Nightlies.list_of!(fx, { net: request.net, roots: request.roots, now: request.?real ?? request.now, offline: request.offline, host, source: ResolveBase.list_first(request), fall: Bool.False })?
	if (found.source == Missing) return Err(Toolchain.offline_no_list({}))
	Ok({ releases: found.releases, fell: found.fell })
}

# Steps 2 to 4 with a list of compilers.
known! : Fx, ResolveBase.Request, { loaded : ResolveBase.Loaded, settings : ResolveBase.Settings }, { held : Str, snapshot : Try(U64, [None]), releases : List(Nightlies.Release), fell : Try(Fallback.Fell, [None]), line : [Own, Releases] } => Try(NightlyFlow.Plan, Fail)
known! = |fx_in, request, ctx, run| {
	toolchains = Launch.toolchains!(fx_in, request.roots)
	intent = ctx.loaded.intent.toolchain
	on_path = match request.compiler {
		Ok(found) => [found.id]
		Err(NoCompiler) => []
	}
	picked = NightlyPlan.pick_in({ releases: run.releases, req: intent.roc ?? Any, now: request.now, min_age: ctx.settings.min_age, snapshot: run.snapshot, nightly: ctx.settings.nightly, exclude: ctx.settings.exclude, held: run.held, installed: toolchains.concat(on_path) }, run.line)
	newest = match picked.newest {
		Ok(id) => id
		Err(NoneKnown) => return Err(Toolchain.range_failed({ req_text: intent.roc_text ?? "*", switch: { nightly: ctx.settings.nightly, source: ctx.settings.nightly_from } }))
	}
	missing = |id| Compiler.find({ id, installed: toolchains, path: request.compiler }).is_err()
	baselines = if (missing(run.held) and !Pin.same_id(run.held, newest)) [run.held] else []
	if !baselines.is_empty() and !Pin.has_source(run.held) {
		_ = Roots.stop_try_at!(fx_in, request.roots, request.downloads.env, Compiler.require({ id: run.held, installed: toolchains, path: request.compiler }))?
	}
	new_found = offers!(fx_in, request, if (missing(newest)) [newest] else [])?
	base_found = offers!(fx_in, request, baselines)?
	new_offers = new_found
	base_offers = base_found
	# R-UP6, R-SO14, R-SO15 (slice 072e, Q-E2): `request.selected` is empty when no compiler was selected before the pick. H is then the pick: it is first in the prompt, and it becomes `default-roc` after its download.
	no_rank = request.selected == ""
	# Slice 294 (R-DA11, R-HF1): one look for the downloads of the run. The terminal is asked at the consent or before the first download, once; the `Fx` keeps the answer.
	said = asked!(fx_in, request, { new: new_offers, base: base_offers, held: run.held, picked: no_rank, look: looked(request, new_found.concat(base_found)) })?
	seen = WaitFlow.resolve!(said.fx, if (has_download(new_found.concat(base_found))) said.look else Off)
	fx = seen.fx
	all = with_look(if (no_rank) base_offers.concat(new_offers) else new_offers.concat(base_offers), seen.look)
	var $installed = 0
	for offer in all {
		match offer {
			Download(d) => {
				done = RocInstall.install_offer!(fx, d)?
				if done.how == Installed {
					$installed = $installed + 1
				}
				# Slice 338 (R-SO14, R-C7, Q742 item 2): the download of the pick (H) prints the note of the compilers that `min-release-age` hides from it.
				if no_rank and Pin.same_id(d.id, run.held) {
					RocInstall.print_note!(fx, request.prompt.quiet, request.?hidden ?? Err(None))
				}
			}
			Present(_) => {}
		}
	}
	optional = NightlyPlan.optional_in({ releases: run.releases, req: intent.roc ?? Any, now: request.now, min_age: ctx.settings.min_age, snapshot: run.snapshot, nightly: ctx.settings.nightly, exclude: ctx.settings.exclude, held: run.held, installed: toolchains.concat(on_path) }, run.line)
	only_held = picked.askable.all(|id| Pin.same_id(id, run.held))
	# R-C16 (slice 084): N is a new choice when it is not H. A young N that only a pattern kept gets the note.
	note = if (Pin.same_id(newest, run.held)) Err(None) else Toolchain.kept_note({ id: newest, releases: run.releases, now: request.now, min_age: ctx.settings.min_age, exclude: ctx.settings.exclude })
	Ok({ releases: Ok(run.releases), free: if (only_held) Err(Held) else Ok(picked.askable), newest: picked.newest, optional: if (only_held) { ids: [], sizes: [] } else optional, downloads: $installed, note, fell: run.fell, look: if (has_download(new_found.concat(base_found))) known_look(seen.look) else Unknown })
}

# Slice 269c2 (Q269c2-3): `Stays`, H is held with the note and no list is read. Steps 2 to 4 with no N: H is the baseline (R-BL3), a required download when it is not installed (one `Launch.toolchains!`).
stays! : Fx, ResolveBase.Request, { held : Str, note : Try(Str, [None]) } => Try(NightlyFlow.Plan, Fail)
stays! = |fx, request, run| {
	toolchains = Launch.toolchains!(fx, request.roots)
	missing = Compiler.find({ id: run.held, installed: toolchains, path: request.compiler }).is_err()
	var $installed = 0
	var $look = Unknown
	if missing and Pin.has_source(run.held) {
		found = offers!(fx, request, [run.held])?
		said = asked!(fx, request, { new: [], base: found, held: run.held, picked: request.selected == "", look: looked(request, found) })?
		seen = WaitFlow.resolve!(said.fx, if (has_download(found)) said.look else Off)
		$look = if (has_download(found)) known_look(seen.look) else Unknown
		base = with_look(found, seen.look)
		for offer in base {
			match offer {
				Download(d) => {
					done = RocInstall.install_offer!(seen.fx, d)?
					if done.how == Installed {
						$installed = $installed + 1
					}
					# Slice 338 (R-SO14, R-C7, Q742 item 2): the download of the pick prints the note of the compilers that `min-release-age` hides from it.
					if request.selected == "" {
						RocInstall.print_note!(seen.fx, request.prompt.quiet, request.?hidden ?? Err(None))
					}
				}
				Present(_) => {}
			}
		}
	}
	Ok({ free: Err(Held), releases: Err(NotRead), newest: Err(NoneKnown), optional: { ids: [], sizes: [] }, downloads: $installed, note: run.note, fell: Err(None), look: $look })
}

# Step 3: `RocInstall.offer!` for each id, in order. An id that is installed after all (`Present`) is no download.
# Slice 206e2 (R-IX4, R-CV3, R-CV5): the offer uses the list of step 1 (with a registry: its kept file, no second request).
offers! : Fx, ResolveBase.Request, List(Str) => Try(List(RocInstall.Offer), Fail)
offers! = |fx, request, ids| {
	var $found = no_offers
	list = ResolveBase.list_later(ResolveBase.listed(request))
	for id in ids {
		match RocInstall.offer!(fx, { id, env: request.downloads.env, offline: request.offline, list })? {
			Download(offer) => {
				$found = $found.append(Download(offer))
			}
			Present(_) => {}
		}
	}
	Ok($found)
}

no_offers : List(RocInstall.Offer)
no_offers = []

# Step 4: the prompt of the table in the doc of `NightlyFlow`. With no baseline to download, the compiler that the command names is downloaded with no prompt in any mode (`Consent.roc_install` with the answer `Ok(Yes)`: the answer line of R-NM6; R-NI6, R-NI12, Design Q694).
# Slice 294 (R-DA14): the result is the look (known after a yes with no question, `WaitFlow.drawn!`) and the `Fx` that goes on.
asked! : Fx, ResolveBase.Request, { new : List(RocInstall.Offer), base : List(RocInstall.Offer), held : Str, picked : Bool, look : WaitFlow.Lazy } => Try({ look : WaitFlow.Lazy, fx : Fx }, Fail)
asked! = |fx, request, run| {
	ctx = { env: request.downloads.env, auto: request.downloads.auto, mode: request.prompt.mode, yes: request.prompt.yes, quiet: request.prompt.quiet, flag: request.downloads.allow }
	if !run.base.is_empty() {
		DownloadAsk.required!(fx, ctx, { all: if (run.picked) run.base.concat(run.new) else run.new.concat(run.base), first: run.held, look: run.look })
	} else {
		match DownloadAsk.totals(run.new).ids {
			[id] => {
				size = DownloadAsk.totals(run.new).size
				# Q-E2: the compiler that the command names is also the pick. The question says that it becomes the default.
				question = if (run.picked and Pin.same_id(id, run.held)) Consent.roc_install_default({ id, size }) else Consent.roc_install({ id, size })
				seen = WaitFlow.drawn!(fx, run.look, question, { mode: ctx.mode, yes: ctx.yes, flag: Ok(Yes) })
				asked = Prompt.ask!(seen.fx, seen.prompt, { mode: ctx.mode, yes: ctx.yes, quiet: ctx.quiet, flag: Ok(Yes) })?
				if (asked.answer == Yes) Ok({ look: seen.look, fx: seen.fx }) else Err(Roots.stop_at!(fx, request.roots, request.downloads.env, Consent.roc_install_declined(id)))
			}
			_ => Ok({ look: run.look, fx })
		}
	}
}

# Slice 294 (R-DA11): the look of the downloads of a run, not known yet: `Ask` with the setting of the first download, else `Off`. No call.
looked : ResolveBase.Request, List(RocInstall.Offer) -> WaitFlow.Lazy
looked = |request, offers| match offers.keep_oks(
	|o| match o {
		Download(d) => Ok(d.ctx.progress)
		Present(_) => Err(None)
	},
).first() {
	Ok(setting) => Ask(WaitFlow.facts(request.?wait, setting, request.downloads.env))
	Err(_) => Off
}

has_download : List(RocInstall.Offer) -> Bool
has_download = |offers| offers.any(
	|o| match o {
		Download(_) => Bool.True
		Present(_) => Bool.False
	},
)

# Slice 294: the offers with the look of the run.
with_look : List(RocInstall.Offer), WaitFlow.Lazy -> List(RocInstall.Offer)
with_look = |offers, look| offers.map(
	|o| match o {
		Download(d) => Download({ ..d, ctx: { ..d.ctx, look } })
		Present(p) => Present(p)
	},
)

# Slice 294 (R-HF1): the look after the consent and the downloads, for the waits after the plan (`Unknown`: the terminal was not asked).
known_look : WaitFlow.Lazy -> [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
known_look = |lazy| match lazy {
	Line(style) => Line(style)
	Off => Off
	Ask(_) => Unknown
}
