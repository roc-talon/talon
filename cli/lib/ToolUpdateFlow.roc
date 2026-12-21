import AppName
import Args
import Bird
import Common
import Consent
import DownloadAsk
import Facts
import Fail
import Fx
import GitRef
import Launch
import Mode
import Out
import Prompt
import RocInstall
import Roots
import Selector
import Text
import ToolBuild
import ToolCompiler
import ToolCompilerFlow
import ToolFlow
import ToolGitFlow
import ToolInstall
import ToolManage
import ToolManageFlow
import ToolTry
import ToolUpdate
import ToolsJson

## The commands `tln tool update [tool]` and `tln tool rebuild [tool]` (slice 048, CLI 6.4: R-T7, R-T24, R-T25, R-T5, R-T6, R-T9, R-T26, R-DL1 to R-DL5, R-CC6, R-CC2, R-B6). Direct style over `Fx` (TESTING.md 2.2 part C): `ToolUpdate` decides, `ToolBuild` builds and installs under the lock of `tools.json` (slice 046), the source steps of `ToolFlow` and `ToolGitFlow` are reused.
## `Run.run!` calls `update!` for `["tool", "update"]` and `rebuild!` for `["tool", "rebuild"]`. No operand: all tools of `tools.json`, in the order of the file. The calls, in order (the L2 cases `tool/tu1-update` and `tool/tr1-rebuild` and the L3 case `tools/ti3-tool-git` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `ToolManage.read(args)` (a failure: `Common.failed!`, no `Fx` call). `ToolManageFlow.machine!` (the machine, `tools.json`, `config.toml`: one `clock!`, one `platform!`). One operand: `ToolManageFlow.find!` (the tool must be installed). No tool: the line of `ToolManage.ls_report`, exit 0. | R-T7, R-T25, R-SC3 |
## | 2 | Plan each tool, in order (no build yet). `update`, `ToolUpdate.way`: `Commit`: no call (`Pinned`). `Release`: `ToolFlow.release_list_for!`, `ToolInstall.pick` with `latest` and `ToolInstall.reuse`: `Keep` is `UpToDate`; else the notes, `entry_verdict!`, `first_app_of!` (the bundle of the newest release that is an app), `platform_for!`. `Branch`: `ToolGitFlow.head!` (the commit now), `ToolUpdate.moved`: `Same` is `UpToDate`; else `entry_verdict!`, `check_curl!`, `source!`, `platform_for!`. | R-T24, R-T9, R-T26 |
## | 2b | `rebuild`, `ToolUpdate.origin`: a release: `entry_verdict!`, `bundle_for!` (the bundle of the URL of the manifest), `platform_for!`. A git tool: `entry_verdict!`, `check_curl!`, `source!` with the commit of the manifest (no request for the commit), `platform_for!`. The compiler is the one of the manifest (R-T5). | R-T7, R-T5 |
## | 3 | The downloads of the command: `Launch.toolchains!`, `ToolUpdate.downloads` (the pins of the tools to build that no installed compiler covers). Not empty: one decision for the command (`Mode.from_env`, one `tty!` if `NeedsTty`, `ToolUpdate.want`). `Download`: `RocInstall.fetch_optional!` for each id. `Ask`: `RocInstall.offer!` for each id, one `Prompt.ask!` with `ToolUpdate.prompt`, then `RocInstall.install_offer!` for each. `Stop`: the failure (exit 13), nothing was changed. | R-T25, R-DL1 to R-DL5 |
## | 4 | For each tool in order: nothing to build: the line. Else `ToolBuild.finish!` with the compiler (no option 2: the header pin of an update, the release of step 2c, the recorded compiler of a rebuild). Slice 296: a job with step 2c candidates (local passes, then registry passes) builds them in turn (`ToolTry.known!`); when none builds, step 4 under R-NI17 for its pin (`consent_with!`, no new list), then the build with the pin. Slice 315 (Design Q725, N4): a job with no `roc:` pin counts no download in step 3; `ToolCompilerFlow.unpinned_build!` tries the installed releases here and then asks for the download. The line of the tool is printed when it is done. A failure ends the command (question Q-U2): the tools done before stay changed. | R-T7, R-CC6, R-B6 |
## | 5 | `delete!` of the scratch dirs of the git sources (also after a failure, R-CC2). `--json`: one envelope with `ToolUpdate.data` (the text goes to stderr). | R-J1 to R-J4 |
ToolUpdateFlow :: [].{

	## `tln tool update`.
	update! : Fx, Args => I32
	update! = |fx, args| ended!(fx, args, Update)

	## `tln tool rebuild`.
	rebuild! : Fx, Args => I32
	rebuild! = |fx, args| ended!(fx, args, Rebuild)

	## Slice 050 (`TalonUpdateFlow`, `--from-source`, step 4e): the decision for the compilers `pins` that the build needs, as step 3 of `tool update`. No pin: no question.
	consent_for! : Fx, Args, ToolBuild.Facts, List(Str) => Try({}, Fail)
	consent_for! = |fx, args, base, pins| consent!(fx, args, base, pins)
}

# One tool that the command builds: the facts of the tool, its source (the bundle), the compiler of the build, and the scratch dir of a git source (R-CC2).
# Slice 315 (Design Q725, N4): `open` is given for an update whose new header has no `roc:` pin (the reads of step 2c). Its `id` is the first candidate of step 2, or `""` (none is known): then the plan counts no download, and the build tries the installed releases and asks.
# Slice 296 (R-T30 step 2, Q698): `known` are the candidates of step 2, local passes then registry passes (`id` is the first): built in turn; when none builds, the tool goes to step 4 under R-NI17. Empty: one build with `id`.
Job : { tool : ToolsJson.Tool, facts : ToolBuild.Facts, bundle : ToolBuild.Bundle, id : Str, temp : Try(Str, [None]), known : List({ id : Str, rank : [Local, Registry] }), open : Try(ToolCompilerFlow.Unpinned, [Pinned]) }

# One tool of the plan: nothing to build (the line and the outcome are known), or a build.
Item : [Skip({ line : Str, outcome : ToolUpdate.Outcome }), Build(Job)]

Kind : [Update, Rebuild]

# Both commands: read the line, run, print the envelope with `--json`, give the exit code.
ended! : Fx, Args, Kind => I32
ended! = |fx, args, kind| match ToolManage.read(args) {
	Err(fail) => Common.failed!(fx, args, fail)
	Ok(cmd) => match run!(fx, args, cmd, kind) {
		Ok(outcomes) => {
			if args.json {
				fx.out!(Out.json_ok({ command: args.typed, data: ToolUpdate.data(outcomes) }))
			}
			# Slice 289 (R-SY3, R-SY29, R-SY31): `tool molt` (and `twig molt`) names each tool that moved, with the old and the new version.
			if kind == Update and Bird.themed(args) {
				moved = outcomes.keep_if(|o| o.how == Updated).map(|o| Molted(o.tool, o.from ?? "", o.to))
				text = Bird.lines(moved)
				if (!text.is_empty()) fx.out!(text)
			}
			0
		}
		Err(fail) => Common.failed!(fx, args, fail)
	}
}

# Steps 1 to 5. The scratch dirs are deleted after a success and after a failure.
run! : Fx, Args, ToolManage.Cmd, Kind => Try(List(ToolUpdate.Outcome), Fail)
run! = |fx, args, cmd, kind| {
	machine = ToolManageFlow.machine!(fx)?
	tools = match cmd.ref {
		Ok(ref) => {
			# Slice 232 (R-TF8): an item that needs a newer tln stops the command.
			match ToolsJson.newer_for({ items: machine.items, ref: ref.name }) {
				Ok(n) => return Err(ToolsJson.newer_fail({ path: ToolManageFlow.tools_file(machine.facts.roots), item: n }))
				Err(None) => {}
			}
			[ToolManageFlow.find!(fx, { ref, tools: machine.tools })?]
		}
		Err(None) => {
			for item in machine.items {
				match item {
					Newer(n) => fx.err!("${ToolManage.newer_warning(n)}\n")
					Known(_) => {}
				}
			}
			machine.tools
		}
	}
	if tools.is_empty() {
		if machine.items.is_empty() {
			shown = Common.shown_fx(fx, args)
			for line in ToolManage.ls_report([]).stdout {
				shown.out!(line)
			}
		}
		return Ok([])
	}
	# Slice 296 (R-T30 step 2, R-AP4): the registry of the compat read of the app hash.
	base = { ..machine.facts, origin: ToolFlow.origin_for(args, machine.facts, machine.registry) }
	planned = plan!(fx, args, base, tools, kind)?
	(items, installed) = match evidenced!(fx, kind, base, planned) {
		Ok(known) => known
		Err(fail) => {
			clean!(fx, jobs_of(planned))
			return Err(fail)
		}
	}
	jobs = jobs_of(items)
	# Slice 315 (N4): a job with no pin and no known release has no id: no download is counted for it.
	needs = jobs.map(|j| j.id).keep_if(|id| !id.is_empty())
	result = match consent!(fx, args, base, needs) {
		Ok(_) => build_all!(fx, args, items, { kind, base, installed: installed.concat(ToolUpdate.downloads_for({ pins: needs, installed, config: [], project: [] }).downloads) })
		Err(fail) => Err(fail)
	}
	clean!(fx, jobs)
	result
}

jobs_of : List(Item) -> List(Job)
jobs_of = |items| items.keep_oks(
	|item| match item {
		Build(job) => Ok(job)
		Skip(_) => Err(NoJob)
	},
)

# Step 2c (R-T30 step 2, Q1 of the review): `tool update` reads the facts for the jobs whose pin is not installed (one `Launch.toolchains!`, one `Facts.load!`). A job with an installed release that has a recorded pass for its closure is built with that
# release (the line `built with ...` on stderr), so its pin is not downloaded. `rebuild` has no evidence step (R-T7: the recorded compiler).
# Slice 296 (Design Q696, Q698; R-NI17): step 2 is `ToolCompilerFlow.known!` for each job (the same test as `tool install`: with no local pass, the compat read of the app hash). A job with candidates builds with the first (its pin is not counted)
# and keeps them all for the builds in turn of step 4 (`ToolTry.known!`: the line `built with` comes there). The result has the installed ids (`[]` when no job needed the list).
evidenced! : Fx, Kind, ToolBuild.Facts, List(Item) => Try((List(Item), List(Str)), Fail)
evidenced! = |fx, kind, base, items| {
	jobs = jobs_of(items)
	if (kind == Rebuild or jobs.is_empty()) return Ok((items, []))
	# Slice 304 (R-CH6, R-NI17): the user-channel builds too. A job of a user build (the plan mapped its pin) is never a download, so it has no step 2.
	installed = Launch.toolchains_all!(fx, base.roots)
	ids = ToolCompiler.candidates(installed)
	unpinned = |job| job.bundle.pin.is_err()
	missing = |job| unpinned(job) or !ToolUpdate.downloads_for({ pins: [job.id], installed, config: [], project: [] }).downloads.is_empty()
	closure = |job| { pf: ToolBuild.pf_hash(job.bundle), target: job.facts.target }
	pending = jobs.keep_if(missing)
	if (pending.is_empty()) return Ok((items, installed))
	keys = pending.join_map(|job| ToolCompiler.known_keys({ pf: closure(job).pf, target: closure(job).target, ids, bundle: job.bundle.hash }))
	facts = Facts.load!(fx, { roots: base.roots, keys })?
	var $known = []
	for item in items {
		$known = $known.append(
			match item {
				# Slice 315 (U2, U3): no pin, so the releases first, each newest first.
				Build(job) if unpinned(job) => {
					found = ToolCompilerFlow.known_asked!(fx, { roots: base.roots, origin: base.?origin ?? Err(None), now: base.now, ids, pf: closure(job).pf, target: closure(job).target, digest: ToolCompiler.digest({ bundle: job.bundle.hash, hashes: job.bundle.hashes }), facts, bundle: job.bundle.hash })
					id = match found.known {
						[first, ..] => first.id
						[] => ""
					}
					Build({ ..job, id, open: Ok({ installed, facts, known: found.known, registry: found.registry }) })
				}
				# Slice 269c2 (Q269c2-1 (b), R-T17): the line of the pin of the job first, then the other line.
				Build(job) if missing(job) => {
					found = ToolCompilerFlow.known!(fx, { roots: base.roots, origin: base.?origin ?? Err(None), now: base.now, ids: ToolCompiler.candidates_for({ installed, pin: Ok(job.id) }), pf: closure(job).pf, target: closure(job).target, digest: ToolCompiler.digest({ bundle: job.bundle.hash, hashes: job.bundle.hashes }), facts, bundle: job.bundle.hash })
					match found {
						[{ id, rank: _ }, ..] => Build({ ..job, id, known: found })
						[] => item
					}
				}
				_ => item
			},
		)
	}
	Ok(($known, installed))
}

# Step 2: each tool in order, with no build yet (D8). A failure deletes the scratch dirs that are made.
plan! : Fx, Args, ToolBuild.Facts, List(ToolsJson.Tool), Kind => Try(List(Item), Fail)
plan! = |fx, args, base, tools, kind| {
	var $items = []
	for tool in tools {
		facts = ToolManageFlow.facts_of(base, tool)
		planned = match kind {
			Rebuild => rebuild_item!(fx, args, facts, tool)
			Update => update_item!(fx, args, facts, tool)
		}
		match planned {
			Ok(item) => {
				$items = $items.append(item)
			}
			Err(fail) => {
				clean!(fx, jobs_of($items))
				return Err(fail)
			}
		}
	}
	Ok($items)
}

# Step 2b, `rebuild` (R-T7): the source of the manifest, the check of the bin dir entry, the platform. The compiler is the recorded one (R-T5). The checks that need no call come first.
rebuild_item! : Fx, Args, ToolBuild.Facts, ToolsJson.Tool => Try(Item, Fail)
rebuild_item! = |fx, args, facts, tool| {
	origin = ToolUpdate.origin(tool)?
	entry_check!(fx, facts)?
	# Slice 304 (R-CH6, R-T7, Design Q710 (3)): a recorded user-channel build must be installed (no download).
	id = compiler_of!(fx, facts, tool.nightly)?
	(bundle, temp) = match origin {
		Bundle(rel) => {
			got = ToolFlow.bundle_for!(fx, args, facts, { version: ToolManage.source_text(tool), url: rel.url, hash: rel.hash })?
			match got {
				Ok(found) => (found, Err(None))
				Err(NotApp) => return Err(Fail.new(Input, "${tool.key}: the bundle at ${rel.url} is not an app, so tln cannot build it again"))
			}
		}
		Archive(arc) => {
			made = git_source!(fx, facts, tool, { owner: arc.owner, repo: arc.repo, sha: arc.commit })?
			(made.bundle, Ok(made.temp))
		}
	}
	job = { tool, facts, bundle, id, temp, known: [], open: Err(Pinned) }
	platform_item!(fx, args, job)
}

# Step 2a, `update` (R-T24): the way of the tool says what to ask.
update_item! : Fx, Args, ToolBuild.Facts, ToolsJson.Tool => Try(Item, Fail)
update_item! = |fx, args, facts, tool| match ToolUpdate.way(tool) {
	Commit => {
		commit = match tool.source {
			Git(git) => git.commit
			Release(_) => ""
		}
		Ok(skip(tool, Pinned, ToolUpdate.pinned_text({ key: tool.key, commit })))
	}
	Release => {
		# Design Q727 (2): a tool that is installed as `owner/repo` from a file with no prefix is read by its derived name, and a build writes that name in `tools.json`. The key stays.
		url = match tool.source {
			Release(rel) => rel.url
			Git(_) => ""
		}
		release_item!(fx, args, { ..facts, name: AppName.update_name({ name: tool.name, url }) }, tool)
	}
	Branch => branch_item!(fx, args, facts, tool)
}

# A release tool: the newest release in `min-release-age`, as `tool install app@latest` (R-T9, R-B2, R-T26).
release_item! : Fx, Args, ToolBuild.Facts, ToolsJson.Tool => Try(Item, Fail)
release_item! = |fx, args, facts, tool| {
	list = ToolFlow.release_list_for!(fx, args, facts)?
	selector = Ok(Selector.Latest)
	picked = ToolInstall.pick({ name: facts.name, list, selector, now: facts.now, min_age: facts.min_age, exclude: facts.exclude })?
	newest = match picked.order.first() {
		Ok(first) => first
		Err(_) => return Err(Fail.new(Internal, "no release was picked"))
	}
	match ToolInstall.reuse({ installed: Ok({ key: tool.key, name: tool.name, source: tool.source }), selector, first: newest.ident.version }) {
		Keep(_) => return Ok(skip(tool, UpToDate, ToolUpdate.up_to_date_text(tool)))
		Build => {}
	}
	ToolFlow.notes_for!(fx, args, facts, picked, newest)
	entry_check!(fx, facts)?
	bundle = ToolFlow.first_app_of!(fx, args, facts, { order: picked.order, git: tool.name })?
	id = compiler_of_pin!(fx, facts, bundle)?
	platform_item!(fx, args, { tool: { ..tool, name: facts.name }, facts, bundle, id, temp: Err(None), known: [], open: Err(Pinned) })
}

# A branch or a tag: the commit of the ref now. The same commit is up to date. Another commit is built from its source archive (R-T24).
branch_item! : Fx, Args, ToolBuild.Facts, ToolsJson.Tool => Try(Item, Fail)
branch_item! = |fx, args, facts, tool| {
	(owner, repo) = match ToolUpdate.origin(tool)? {
		Archive(arc) => (arc.owner, arc.repo)
		Bundle(_) => return Err(Fail.new(Internal, "${tool.key} has no source archive"))
	}
	ref = match tool.source {
		Git(git) => git.ref
		Release(_) => ""
	}
	if (args.offline) return Err(GitRef.offline_failure({ owner, repo, ref }))
	sha = ToolGitFlow.head!(fx, facts.net, { owner, repo, ref }, facts.now)?
	match ToolUpdate.moved({ tool, sha }) {
		Same => return Ok(skip(tool, UpToDate, ToolUpdate.up_to_date_text(tool)))
		Moved => {}
	}
	entry_check!(fx, facts)?
	made = git_source!(fx, facts, tool, { owner, repo, sha })?
	job = { tool, facts, bundle: made.bundle, id: "", temp: Ok(made.temp), known: [], open: Err(Pinned) }
	match compiler_of_pin!(fx, facts, made.bundle) {
		Ok(id) => platform_item!(fx, args, { ..job, id })
		Err(fail) => {
			clean!(fx, [job])
			Err(fail)
		}
	}
}

skip : ToolsJson.Tool, [Updated, UpToDate, Pinned, Rebuilt], Str -> Item
skip = |tool, how, line| Skip({ line, outcome: { tool: tool.key, name: tool.name, how, from: Err(None), to: ToolManage.source_text(tool) } })

# D11: the compiler of an update is the pin of the new header. Slice 315 (Design Q725): no pin is no stop: `""`, and `evidenced!` looks for a known release.
compiler_of_pin! : Fx, ToolBuild.Facts, ToolBuild.Bundle => Try(Str, Fail)
compiler_of_pin! = |fx, facts, bundle| match bundle.pin {
	Ok(pin) => compiler_of!(fx, facts, pin)
	Err(NoPin) => Ok("")
}

# Slice 304 (R-CH6, R-T5, Design Q709 (5), Q710 (3)): the compiler of a build for the pin `pin` (the header pin of an update, the recorded compiler of a rebuild). A fork tag or a user id: the installed build
# (`ToolCompilerFlow.user_build!`), or its stop. Any other pin as it is (no call).
compiler_of! : Fx, ToolBuild.Facts, Str => Try(Str, Fail)
compiler_of! = |fx, facts, pin| match ToolCompilerFlow.user_build!(fx, { roots: facts.roots, env: facts.env, pin: Ok(pin) })? {
	Build(id) => Ok(id)
	Official => Ok(pin)
}

# R-ST6, R-ST11: the bin dir entry must be a file that tln wrote. The text has no `--as` (Q-U3).
entry_check! : Fx, ToolBuild.Facts => Try({}, Fail)
entry_check! = |fx, facts| match ToolBuild.entry_state!(fx, facts, Fresh)? {
	Make => Ok({})
	Foreign => Err(ToolUpdate.foreign_failure(Text.join(facts.bin, facts.file)))
}

# The source archive of a commit, with the `--path` of the tool (R-T23). Only curl (R-DA3).
git_source! : Fx, ToolBuild.Facts, ToolsJson.Tool, { owner : Str, repo : Str, sha : Str } => Try({ bundle : ToolBuild.Bundle, temp : Str }, Fail)
git_source! = |fx, facts, tool, want| {
	ref = match tool.source {
		Git(git) => git.ref
		Release(_) => ""
	}
	ToolGitFlow.check_curl!(fx, facts.net)?
	ToolGitFlow.source!(fx, facts, { source: { owner: want.owner, repo: want.repo, ref }, sha: want.sha, path: tool.path })
}

# R-T2: the platform of the app. A failure deletes the scratch dir.
platform_item! : Fx, Args, Job => Try(Item, Fail)
platform_item! = |fx, args, job| match ToolFlow.platform_for!(fx, args, job.facts, job.bundle) {
	Ok(_) => Ok(Build(job))
	Err(fail) => {
		clean!(fx, [job])
		Err(fail)
	}
}

# Step 3 (R-T25, R-DL1 to R-DL5): the compilers that no installed release covers, one decision for the command. No build: no question.
# Slice 269d2b (B6, Q647, R-CV1, R-LV1, R-IX4): each download takes the list of the run (the registry list in a registry run) and the log check. The first id reads the list (`First`), the next ids use the kept rows (`Later`): one request for the command.
consent! : Fx, Args, ToolBuild.Facts, List(Str) => Try({}, Fail)
consent! = |fx, args, base, pins| {
	if (pins.is_empty()) return Ok({})
	# Slice 304 (R-CH6, R-NI17): the user-channel builds too (never a download).
	installed = Launch.toolchains_all!(fx, base.roots)
	consent_with!(fx, args, base, { pins, installed })
}

# Step 3 with the installed ids known. Slice 296 (Q698, R-NI17): also step 4 of a tool whose step 2 builds failed (no new list of the toolchains).
consent_with! : Fx, Args, ToolBuild.Facts, { pins : List(Str), installed : List(Str) } => Try({}, Fail)
consent_with! = |fx, args, base, have| Roots.stop_try_at!(fx, base.roots, base.env, consent_steps!(fx, args, base, have))

# Slice 337 (R-LY11, Design Q741): the steps of `consent_with!`. A stop for a compiler that is not installed gets the line `searched` there.
consent_steps! : Fx, Args, ToolBuild.Facts, { pins : List(Str), installed : List(Str) } => Try({}, Fail)
consent_steps! = |fx, args, base, have| {
	installed = have.installed
	# Slice 304 (R-CH6, R-NI17, R-DL1, Design Q709 (5)): a user-channel build is never downloaded for a tool. The plan maps each fork tag, so only a build that is gone since then is `missing`.
	found = ToolUpdate.downloads_for({ pins: have.pins, installed, config: [], project: [] })
	match found.missing {
		[id, ..] => return Err(ToolInstall.fork_missing(id))
		[] => {}
	}
	ids = found.downloads
	if (ids.is_empty()) return Ok({})
	mode = Mode.from_env({ env: Dict.from_list(base.env), json: args.json })
	decide = |at| ToolUpdate.want({ ids, auto: Consent.auto_install(base.env), yes: args.yes or args.options.any(|(name, _)| name == "--allow-downloads"), mode: at })
	(want, known) = match decide(mode) {
		NeedTty => {
			with_tty = Mode.with_tty(mode, fx.tty!())
			(decide(with_tty), with_tty)
		}
		other => (other, mode)
	}
	match want {
		Stop(fail) => Err(fail)
		Download => {
			var $read = First(Err(Unset))
			for id in ids {
				_ = RocInstall.fetch_optional!(fx, { id, env: base.env, offline: args.offline, registry: $read })?
				$read = Later(Err(Unset))
			}
			Ok({})
		}
		Ask => asked!(fx, args, base, { ids, mode: known })
		NeedTty => Err(Fail.new(Internal, "the mode of the run is not known"))
	}
}

# Step 3, `Ask`: the offers of all ids, one prompt, then the downloads.
asked! : Fx, Args, ToolBuild.Facts, { ids : List(Str), mode : Mode } => Try({}, Fail)
asked! = |fx, args, base, run| {
	var $offers = []
	var $read = First(Err(Unset))
	for id in run.ids {
		$offers = $offers.append(RocInstall.offer!(fx, { id, env: base.env, offline: args.offline, registry: $read })?)
		$read = Later(Err(Unset))
	}
	sum = DownloadAsk.totals($offers)
	if (sum.ids.is_empty()) return Ok({})
	asked = Prompt.ask!(fx, ToolUpdate.prompt(sum), { mode: run.mode, yes: args.yes, quiet: args.quiet, flag: Err(NoFlag) })?
	if (asked.answer != Yes) return Err(ToolUpdate.declined(run.ids))
	for offer in $offers {
		match offer {
			Download(found) => {
				_ = RocInstall.install_offer!(fx, found)?
			}
			Present(_) => {}
		}
	}
	Ok({})
}

# Step 4: the tools one by one, in the order of the plan. The line of a tool is printed when it is done. A failure ends the command, the tools done before stay changed (Q-U2).
build_all! : Fx, Args, List(Item), { kind : Kind, base : ToolBuild.Facts, installed : List(Str) } => Try(List(ToolUpdate.Outcome), Fail)
build_all! = |fx, args, items, run| {
	kind = run.kind
	shown = Common.shown_fx(fx, args)
	var $outcomes = []
	# Slice 294 (R-HF1): with 2 builds or more, the look of the builds is read before the first build, once for the command. One build reads it at its wait (`ToolBuild.build_in!`).
	builds = items.count_if(
		|item| match item {
			Build(_) => Bool.True
			Skip(_) => Bool.False
		},
	)
	var $look = Unknown
	# Slice 315 (U3): the compiler of each tool that is done is installed for the tools after it (the offer of U4 can have downloaded it).
	var $installed = run.installed
	for item in items {
		match item {
			Skip(done) => {
				shown.out!("${done.line}\n")
				$outcomes = $outcomes.append(done.outcome)
			}
			Build(job) => {
				if builds >= 2 and $look == Unknown {
					$look = match ToolBuild.look_of!(fx, args, job.facts) {
						Line(style) => Line(style)
						Off => Off
					}
				}
				chosen = known_build!(fx, args, { job, facts: { ..job.facts, look: $look }, base: run.base, installed: $installed })?
				$installed = if ($installed.contains(chosen.id)) $installed else $installed.append(chosen.id)
				match ToolBuild.finish!(fx, args, { ..job.facts, look: $look }, job.bundle, chosen) {
					Ok(_) => {
						done = built(job, kind)
						shown.out!("${done.line}\n")
						$outcomes = $outcomes.append(done.outcome)
					}
					Err(fail) => return Err(fail)
				}
			}
		}
	}
	Ok($outcomes)
}

# Slice 296 (R-T30 step 2, R-T21, Q698, R-NI17): the compiler of the build of a job. No step 2 candidate: `id`, built by `finish!`. Else `ToolTry.known!` builds the candidates in turn (each build recorded); a passed build is the result (`finish!` installs it).
# When none builds, step 4 under R-NI17 for the pin (`consent_with!`: interactive, the prompt of R-NI17; no person, R-T16), then the build with the pin.
known_build! : Fx, Args, { job : Job, facts : ToolBuild.Facts, base : ToolBuild.Facts, installed : List(Str) } => Try(ToolCompilerFlow.Chosen, Fail)
known_build! = |fx, args, x| {
	job = x.job
	if (job.known.is_empty() and job.open.is_err()) return Ok({ id: job.id, passed: Err(None), first: Bool.True })
	pin = job.bundle.pin ?? job.id
	run = {
		env: x.facts.env,
		roots: x.facts.roots,
		now: x.facts.now,
		target: x.facts.target,
		name: x.facts.name,
		version: job.bundle.version,
		bundle: job.bundle.hash,
		pin: job.bundle.pin,
		pf: ToolBuild.pf_hash(job.bundle),
		hashes: job.bundle.hashes,
		roc: Auto,
		timeout: x.facts.probe_timeout,
		selected: x.facts.selected,
		origin: x.facts.?origin ?? Err(None),
		dir: job.bundle.dir,
		flag: Yes,
	}
	build! = |req| ToolBuild.attempt!(fx, args, x.facts, job.bundle, req)
	match job.open {
		# Slice 315 (N4): U2, U3 and U4 in the build. `installed` also has the releases that this command downloaded for other tools.
		Ok(open) => return ToolCompilerFlow.unpinned_build!(fx, args, run, { have: { ..open, installed: x.installed }, build: build! })
		Err(_) => {}
	}
	match ToolTry.known!(fx, run, { known: job.known, line: |id| ToolCompiler.built_line({ id, pin }), build: build! })? {
		Passed(done) => Ok({ id: done.id, passed: Ok(done.layout), first: Bool.False })
		Failed(failed) => {
			consent_with!(fx, args, x.base, { pins: [pin], installed: x.installed })?
			Ok({ id: pin, passed: Err(None), first: !failed.built })
		}
	}
}

# The line and the outcome of a tool that was built.
built : Job, Kind -> { line : Str, outcome : ToolUpdate.Outcome }
built = |job, kind| match kind {
	Rebuild => {
		line: ToolUpdate.rebuilt_text({ tool: job.tool }),
		outcome: { tool: job.tool.key, name: job.tool.name, how: Rebuilt, from: Err(None), to: ToolManage.source_text(job.tool) },
	}
	Update => {
		line: ToolUpdate.updated_text({ tool: job.tool, new: job.bundle.version }),
		outcome: { tool: job.tool.key, name: job.tool.name, how: Updated, from: Ok(ToolManage.source_text(job.tool)), to: job.bundle.version },
	}
}

# Step 5 (R-CC2): the scratch dirs of the git sources.
clean! : Fx, List(Job) => {}
clean! = |fx, jobs| {
	temps = jobs.keep_oks(|j| j.temp)
	if !temps.is_empty() {
		_ = fx.delete!(temps)
	}
}
