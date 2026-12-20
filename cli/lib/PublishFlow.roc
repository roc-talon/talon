import records.Index as WireIndex
import records.Release
import Args
import Bird
import Channel
import Common
import Compiler
import Db
import Fail
import Fx
import Gather
import Github
import Release as Header
import HeldRoc
import Help
import IndexQuery
import Ident
import Install
import Item
import JsonDoc
import Launch
import Locked
import Net
import Nightlies
import Pin
import Out
import Probe
import ProbeFlow
import Publish
import PublishCheck
import Registry
import RegistryToolchains
import RegistryCache
import ResolveBase
import ResolveLoad
import RocInstall
import Roots
import Share
import Start
import Text
import Toolchain
import UnitFlow

## `tln publish` (slice 221; CLI 1 R-CM13; Registry R-AP8, R-AP27, R-AP34, R-TP2). Direct style over `Fx`. The decisions are in `Publish`. The L2 cases are `tests/commands/cases/publish/pu1` to `pu8`.
## Calls in order (the `calls.log` of the cases fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `env_all!`, `Roots.of_run!`, `read_files!` of `config.toml`, `Share.setting`, `Net.registry` (the flag `--registry`, `TALON_REGISTRY`, the key `registry`): as `ShareAccountFlow.start!`. `Direct`: `Publish.direct` (exit 2). Then `--offline`: `Publish.offline` (exit 15). Then `Publish.operand(args.operands)` (exit 2). `--file` is accepted, no effect. | Q32, Q507, Q508, R-PUB4 items 1, 2 |
## | 2 | `Publish.job(env)` (repository, ref, form of both, safe tag), then `Publish.oidc(env)`: no call, exit 2 on a failure. Both come before any request, and before the release read (R-AP27, Q507). | R-PUB1, R-AP27, R-TP2 |
## | 3 | `http_get!` of `Publish.release_url` with `Net.headers` (the GitHub token: R-RG3, `GITHUB_TOKEN` in the cases), `Publish.asset`. A failure ends the command: no token request. | R-PUB2 |
## | 4 | `db_query!` `FactsOf(hash)` (the hash of `Ident.of_url(asset URL)`). `Err(TooNew)`: exit 19 (`Db.on_err`), no token request. `Busy`, `Failed`: one `warning: ` with `Publish.unread(cause)` and no `compat` member (Q517). | R-PB5, R-TF3 |
## | 5 | `Publish.facts`; its `warning` on stderr (more than 500: Q510). No fact (and no read failure): `warning: ` and `Publish.no_facts(hash)` on stderr. | R-PUB3 |
## | 5b | The API check (slice 222, `check!`, R-PU39, R-PUB4 item 13): never stops. The group read (`newest`, no token), `PublishCheck.previous`, then the compiler of `tln probe` and one `Fx.probes!` spec `roc bump`. | R-PU39 |
## | 6 | The token: `http_send!` of `Publish.token_request`, `Publish.token` (401, 403: exit 2). | R-TP2, Q515 |
## | 7 | The request: `http_send!` of `Publish.request`, `Publish.next`: `Wait(ms)` is `sleep!(ms)` and the same request; `Renew` is steps 6 and 7 again (a new token); `Stop` is `Publish.failure` (with `tries` and `renewed`); `Done` is `Publish.answer`. | R-AP8, R-AP34 |
## | 8 | Output: `Publish.lines` on stdout, or with `--json` the envelope with `Publish.data` (`Out.json_ok`). A failure: `Common.failed!`. `tln publish` does not send the share queue (Q518). | R-OUT2, R-J1, R-SH4 |
PublishFlow :: [].{

	## Returns the exit code.
	run! : Fx, Args => I32

	## Slice 279b (R-PUB2, Q279-8): one result line for each package. A failure after earlier packages: their lines, then the failure with its exit code.
	run! = |fx, args| match flow!(fx, args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(done) => match done.failure {
			Ok(fail) => {
				if !args.json {
					for report in done.reports {
						for line in Publish.lines(report) {
							fx.out!(line)
						}
					}
				}
				# P11 (slice 279c): with `--json`, the packages published already are in `error.details.published`.
				Common.failed!(fx, args, if (args.json) Publish.with_published(fail, done.reports) else fail)
			}
			Err(None) => {
				if args.json {
					fx.out!(Out.json_ok({ command: args.typed, data: Publish.data_all(done.reports) }))
				} else {
					for report in done.reports {
						for line in Publish.lines(report) {
							fx.out!(line)
						}
					}
				}
				# Slice 289 (R-SY8, R-SY29, R-SY30): `land` names each new release by `owner/repo`, after the `published` lines. A release that was published already is no change.
				if Bird.themed(args) {
					text = Bird.lines(done.reports.keep_if(|r| r.created).map(|r| Landed("${r.owner}/${r.repo}", r.tag)))
					if (!text.is_empty()) fx.out!(text)
				}
				0
			}
		}
	}
}

Report : { owner : Str, repo : Str, tag : Str, hash : Str, created : Bool, facts : U64 }

Run : { origin : Str, setting : Str, net : Net.Settings, oidc : Publish.Oidc }

flow! : Fx, Args => Try({ reports : List(Report), failure : Try(Fail, [None]) }, Fail)
flow! = |fx, args| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	config_path = Roots.item(roots, Item.Config)
	config = Share.setting({ path: config_path, text: RocInstall.read_text!(fx, config_path)? })?
	net = Net.from_env(env)
	origin = match Net.registry({ flag: args.registry, env: net.registry, config: config.registry }) {
		Direct => return Err(Publish.direct({}))
		Url(url) => url
	}
	if args.offline {
		return Err(Publish.offline({}))
	}
	Publish.operand(args.operands)?
	job = Publish.job(env)?
	oidc = Publish.oidc(env)?
	urls = release!(fx, net, job, roots)?
	run = { origin, setting: IndexQuery.source({ flag: args.registry, env: net.registry, config: config.registry }), net, oidc }
	# Slice 279b (R-PUB2, Q279-8): each package in asset order, one OIDC token (read before the first request). A failure stops after the earlier ones.
	var $reports = no_reports
	var $token = Err(None)
	var $listed = Err(NotRead)
	for write in urls {
		match one!(fx, args, { roots, run, job, write, token: $token, listed: $listed }) {
			Ok(sent) => {
				$reports = $reports.append(sent.report)
				$token = Ok(sent.token)
				$listed = sent.listed
			}
			Err(fail) => return if ($reports.is_empty()) Err(fail) else Ok({ reports: $reports, failure: Ok(fail) })
		}
	}
	Ok({ reports: $reports, failure: Err(None) })
}

no_reports : List(Report)
no_reports = []

# Steps 4 to 7 for one package URL. `token` is the token of an earlier package, if any.
one! : Fx, Args, { roots : Roots, run : Run, job : Publish.Job, write : Publish.Write, token : Try(Str, [None]), listed : Try(List(Str), [NotRead]) } => Try({ report : Report, token : Str, listed : Try(List(Str), [NotRead]) }, Fail)
one! = |fx, args, facts| {
	url = facts.write.url
	run = facts.run
	(hash, repo) = match Ident.of_url(url) {
		# P5: a prefixed package is named `owner/repo/<shown>` in its result line.
		Ok(ident) => (ident.hash, (ident.name ?? "${facts.job.owner}/${facts.job.repo}").drop_prefix("${facts.job.owner}/"))
		Err(Foreign) => return Err(Fail.new(Internal, "the asset URL ${url} is not a package URL"))
	}
	found = facts!(fx, { roots: facts.roots, run, listed: facts.listed }, hash)?
	# N17 (3): an app has no API, so its write has no check (R-PUB4 item 13).
	if !facts.write.is_app {
		check!(fx, args, { roots: facts.roots, origin: run.origin, setting: run.setting, url })?
	}
	token = match facts.token {
		Ok(t) => t
		Err(None) => token!(fx, run)?
	}
	(sent, used, answer_body) = post!(fx, run, { url, facts: found.list }, { token, retries: 0, tries: 0, renewed: Bool.False })?
	# N17 (4): the name comes from the answer of the registry (a derived row gives `repo/<shown>`).
	named = Publish.named({ owner: facts.job.owner, fallback: repo, body: answer_body })
	Ok({ report: { owner: facts.job.owner, repo: named, tag: facts.job.tag, hash, created: sent.created, facts: found.list.len() }, token: used, listed: found.listed })
}

# Step 3: the release of the tag, and the asset URL of each package (slice 279b, `Publish.assets`).
release! : Fx, Net.Settings, Publish.Job, Roots => Try(List(Publish.Write), Fail)
release! = |fx, net, job, roots| {
	url = Publish.release_url({ api: net.api, owner: job.owner, repo: job.repo, tag: job.tag })
	gh = match net.token {
		AskGh => Github.ask_gh!(fx)
		_ => Err(None)
	}
	reply = fx.http_get!({ url, headers: Net.headers({ token: Net.token({ plan: net.token, gh }), etag: Err(None) }) })
	# The clock is read only for a rate limit answer.
	now = match reply {
		Ok(answer) => if (answer.status == 403 or answer.status == 429) fx.clock!() else 0
		Err(_) => 0
	}
	planned = Publish.plan({ api: net.api, owner: job.owner, repo: job.repo, tag: job.tag, now, reply })?
	# Slice 313b (J18 to J20, R-DI4, R-DI7): a prefix with 2 bundles. Each bundle is fetched and unpacked in its turn (never 2 at once), before the token. The second one only after a first one that was read (J2).
	var $urls = []
	for item in planned {
		match item {
			One(one) => {
				$urls = $urls.append({ url: one, is_app: Bool.False })
			}
			Pair(pair) => {
				first = bundle_kind!(fx, net, roots, pair.first)
				second = if (Publish.needs_second(first)) bundle_kind!(fx, net, roots, pair.second) else Unreadable("not read")
				# N17 (1): a pair with no file prefix gives 2 writes, the package or platform first, then the app.
				picked = Publish.writes({ tag: job.tag, owner: job.owner, repo: job.repo, pair, first, second })?
				$urls = $urls.concat(picked)
			}
		}
	}
	Ok($urls)
}

# Slice 313b (J19): the kind of one bundle of a pair. `Gather.get!` is the call of the package resolution: the download, the hash check, the unpack, and the read of `main.roc`. A failure of kind `Network` is a fault, another failure is `Unreadable`.
bundle_kind! : Fx, Net.Settings, Roots, Str => Publish.KindRead
bundle_kind! = |fx, net, roots, url| match Gather.get!(fx, { roots, net, offline: Bool.False, selected: "", none: Stop }, [url]) {
	Ok([got]) => Publish.read_of(Header.read({ path: got.path, text: got.text }))
	Ok(_) => Unreadable("the bundle ${url} gave no header file")
	Err(fail) => Publish.read_of(Err(fail))
}

# Steps 4 and 5: the facts of the hash. A `compat.db` that is busy or cannot be read is one warning and no facts (Q517).
# Slice 277c (Q277c-3 (b)): when a stored unit fact is on a `-safe` twin, the registry list (`GET /v1/toolchains`, once for the command: `listed` keeps it) gives the twin tags that can go.
facts! : Fx, { roots : Roots, run : Run, listed : Try(List(Str), [NotRead]) }, Str => Try({ list : List(Publish.Fact), listed : Try(List(Str), [NotRead]) }, Fail)
facts! = |fx, input, hash| {
	roots = input.roots
	open = { path: Roots.item(roots, Item.CompatDb), busy_ms: Db.busy_ms, format: Db.format }
	read = match fx.db_query!(open, FactsOf(hash)) {
		Ok(Facts(rows)) => Ok(rows)
		Ok(_) => Ok([])
		Err(TooNew(found)) => match Db.on_err({ err: TooNew(found), what: Read, path: open.path }) {
			Stop(fail) => return Err(fail)
			Warn(_) => Ok([])
		}
		Err(Busy) => Err("busy")
		Err(Failed(why)) => Err(why)
	}
	match read {
		Err(cause) => {
			fx.err!("warning: ${Publish.unread(cause)}\n")
			Ok({ list: [], listed: input.listed })
		}
		Ok(stored) => {
			units = Publish.units({ hash, stored })
			listed = match input.listed {
				Ok(tags) => tags
				Err(NotRead) if units.any(|f| Pin.plain_of(f.nightly).is_ok()) => twin_tags!(fx, input.run, roots)
				Err(NotRead) => []
			}
			kept = if (input.listed.is_ok() or units.any(|f| Pin.plain_of(f.nightly).is_ok())) Ok(listed) else input.listed
			chosen = Publish.facts({ hash, stored, listed })
			match chosen.warning {
				Ok(text) => fx.err!("warning: ${text}\n")
				Err(None) => {}
			}
			# Slice 269a1 (B1): the facts that stay local. The R-PUB3 text is only for no stored fact.
			sent = units.keep_if(|f| Publish.goes(f.nightly, listed)).len()
			match Publish.skipped({ hash, sent, stored: units.len(), unlisted: Publish.unlisted({ hash, stored, listed }) }) {
				Ok(line) => match line.kind {
					Warning => fx.err!("warning: ${line.text}\n")
					Note => fx.err!("note: ${line.text}\n")
				}
				Err(None) => {}
			}
			if units.is_empty() {
				fx.err!("warning: ${Publish.no_facts(hash)}\n")
			}
			Ok({ list: chosen.list, listed: kept })
		}
	}
}

# Slice 277c (Q277c-3 (b), R-IX4): the tags of the registry compiler list for the host (`RegistryToolchains.list!`: the kept file, then `GET /v1/toolchains`). No list read is no tag: the twin facts stay local.
twin_tags! : Fx, Run, Roots => List(Str)
twin_tags! = |fx, run, roots| {
	target = match Toolchain.host(fx.platform!()) {
		Ok(host) => Ok(Nightlies.target(host))
		Err(_) => Err(None)
	}
	match RegistryToolchains.list!(fx, { roots, origin: run.origin, version: Help.version, offline: Bool.False, source: run.setting }) {
		Ok(got) => got.rows.keep_if(|row| Ok(row.target) == target).map(|row| row.tag)
		Err(_) => []
	}
}

# Step 5b (slice 222): the API check. It never stops and never changes the exit code (R-PU39). Notes and the warning go to stderr.
# Slice 301 (R-CH6, R-PUB4 item 13, Design Q708): the one stop of the check: a user-channel pin in the header of the project file (exit 2, before the token request).
check! : Fx, Args, { roots : Roots, origin : Str, setting : Str, url : Str } => Try({}, Fail)
check! = |fx, args, run| match Ident.of_url(run.url) {
	Err(Foreign) => Ok({})
	Ok(ident) => {
		form = ident.group.form
		match group!(fx, run, form) {
			Err(why) => fx.err!("note: ${PublishCheck.read_failed({ form, cause: why })}\n")
			Ok(rows) => match PublishCheck.previous({ version: ident.version, rows }) {
				Err(NoPrevious) => fx.err!("note: ${PublishCheck.first_note({ form, version: ident.version })}\n")
				Ok(prev) => match bump!(fx, args, { old: prev.url, version: ident.version, roots: run.roots }) {
					Err(why) => fx.err!("note: ${PublishCheck.unavailable({ reason: why })}\n")
					Ok(ForkPin(fail)) => return Err(fail)
					Ok(Ran(done)) => match PublishCheck.report({ verdict: done.verdict, old: prev.version, version: ident.version, timeout: done.timeout }) {
						Err(Silent) => {}
						Ok(line) => match line.kind {
							Warning => fx.err!("warning: ${line.text}\n")
							Note => fx.err!("note: ${line.text}\n")
						}
					}
				}
			}
		}
		Ok({})
	}
}

# Step 5b (a): the releases of the group, `newest`, no token, no series (R-AP13, R-RG3, Q527). `Err` has the cause for `PublishCheck.read_failed`. The clock is not read: `now` is 0 (`newest` has no age).
group! : Fx, { roots : Roots, origin : Str, setting : Str, url : Str }, Str => Try(List(Release.Row), Str)
group! = |fx, run, form| {
	path = Registry.releases_url({ origin: "", group: form, series: Err(None) })
	got = RegistryCache.get_via!(fx, { roots: run.roots, origin: run.origin, version: Help.version, path, now: 0, offline: Bool.False, newest: Bool.True, bookmark: Err(None), source: run.setting })
	match got {
		Err(fail) => Err(fail.message)
		Ok(NoCopy) => Err("no answer")
		Ok(Answer(answer)) => if answer.status == 200 {
			match WireIndex.decode_releases(answer.body) {
				Ok(decoded) => Ok(decoded.releases)
				Err(BadJson(_)) => Err("the answer does not decode")
			}
		} else {
			Err("HTTP ${answer.status.to_str()}")
		}
	}
}

# Step 5b (c) to (e): the project file, the compiler of `tln probe` (`Install.begin!`, `Install.compiler!`, `ResolveLoad.prepared!`, `ResolveBase.check_pin`, `HeldRoc.held!`), one `roc bump` probe. `Err(reason)` is a reason of `PublishCheck.unavailable`.
# A pin that is not installed is an optional download: `Start.run!` only with `--probe-downloads` or `--yes` (Q523). `publish` never prompts. No `Known.record!`: `publish` does not write `projects.json`.
bump! : Fx, Args, { old : Str, version : Str, roots : Roots } => Try([Ran({ verdict : PublishCheck.Verdict, timeout : U64 }), ForkPin(Fail)], Str)
bump! = |fx, args, run| {
	begun = Install.begin_toml!(fx, args).map_err(|_| "no project file")?
	start = begun.start
	file = start.project.file.map_err(|_| "no project file")?
	# Slice 301 (R-CH6, R-PUB4 item 13, Design Q708): a fork pin `nightly-<name>-<date>-<sha>` in the header of the project file stops the publish, before the compiler and the token (the text of the file is from the search, no new call).
	match begun.source {
		Ok(text) => match Locked.read({ path: file, text }) {
			Ok(locked) => match locked.roc {
				Ok(tag) if Channel.fork_name(tag).is_ok() => return Ok(ForkPin(Fail.new(Usage, Locked.fork_pin_text({ path: file, text, tag }))))
				_ => {}
			}
			Err(_) => {}
		}
		Err(None) => {}
	}
	toolchain = Compiler.toolchain_of(start.env).map_err(|fail| first_line(fail.message))?
	compiler = Install.compiler!(fx, start.roots, Ok(start.project), Bool.False)
	wanted = args.yes or args.options.any(|(name, _)| name == "--probe-downloads")
	flagged = ProbeFlow.request_of(args, { allow: if (wanted) Ok(Yes) else Err(NoFlag), probe: Err(NoFlag), slots: Err(Unset), none: Stop }, start, { toolchain, compiler })
	# Q542: with no flag the consent is `No` for the whole run, so a range with no installed compiler is refused before any request (`ResolveSelect.ranged!`), and the refusal is read as the note of Q542.
	request = if (wanted) flagged else { ..flagged, downloads: { ..flagged.downloads, auto: No } }
	prepared = ResolveLoad.prepared!(fx, request, Verify).map_err(|fail| prepared_reason(fail))?
	kind = prepared.loaded.members.find_first(|m| m.file == file).map_ok(|m| m.locked.kind) ?? App
	if (kind != Package) return Err("the project file is not a package")
	settings = ResolveBase.settings_of(request, prepared.loaded)
	ResolveBase.check_pin(prepared.loaded, settings, prepared.decision, Verify).map_err(|fail| first_line(fail.message))?
	# Q542: no required-download consent. With no flag `Start.run!` runs only for a compiler that is installed (or on `PATH`). A flag starts the download with no prompt.
	held = match prepared.decision.held {
		Ok(id) => id
		Err(NoCompiler) => if wanted {
			HeldRoc.held!(fx, request, prepared.loaded, prepared.decision.held).map_err(|fail| first_line(fail.message))?
		} else {
			return Err(no_compiler(prepared.decision.held_from, prepared.loaded.intent.toolchain.roc_text))
		}
	}
	# `Path` and the newest installed compiler (rank 6: `default-roc` is not set, `ResolveSelect` listed the toolchains) are installed by definition.
	rank6 = prepared.decision.held_from == Default and prepared.loaded.config.default_roc == Err(Unset)
	if !wanted and prepared.decision.held_from != Path and !rank6 {
		installed = Launch.toolchains_all!(fx, request.roots)
		if Compiler.find({ id: held, installed, path: request.compiler }) == Err(Missing) {
			return Err("the compiler ${held} is not installed (pass --probe-downloads to install it)")
		}
	}
	started = Start.run!(fx, { roots: request.roots, path_roc: request.compiler, held, downloads: ResolveBase.ladder_downloads_in(request, prepared.loaded) }).map_err(|fail| first_line(fail.message))?
	probe = ResolveBase.probe_settings(request, prepared.loaded)
	spec = {
		compiler: started.id,
		program: started.program,
		args: PublishCheck.bump_args({ old: run.old, version: run.version, file }),
		dir: Text.dir_of(file),
		env: started.env,
		timeout: probe.timeout,
		weight: Probe.weight(Check),
	}
	match UnitFlow.probes!(fx, { roots: request.roots, now: request.now, pool: probe.slots, started, base: started, specs: [spec] }) {
		[output] => Ok(Ran({ verdict: PublishCheck.verdict({ ended: output.ended, stdout: output.stdout, stderr: output.stderr }), timeout: probe.timeout }))
		_ => Err("the probes gave no result")
	}
}

# Q542: the reason of a failure of `ResolveLoad.prepared!`. The refusal of `Consent.range_refused` (no installed compiler in the range, no request) carries the range (`refused_range`): the words of Q542 replace its text. Else the first line.
prepared_reason : Fail -> Str
prepared_reason = |fail| match fail.refused_range {
	Ok(range) => "no installed compiler is in the range ${range} (pass --probe-downloads to install it)"
	Err(None) => first_line(fail.message)
}

# Q542: the first line of the message of a failure (its exit code is not used).
first_line : Str -> Str
first_line = |text| text.split_on("\n").first() ?? text

# Q542: no held compiler, and no flag. A range that no installed compiler fits has its own words.
no_compiler : [Pin, Env, Range, VersionFile, Default, Path], Try(Str, [Unset]) -> Str
no_compiler = |from, text| match (from, text) {
	(Range, Ok(range)) => "no installed compiler is in the range ${range} (pass --probe-downloads to install it)"
	_ => "no compiler"
}

# Step 6: the OIDC token.
token! : Fx, Run => Try(Str, Fail)
token! = |fx, run| Publish.token(fx.http_send!(Publish.token_request({ oidc: run.oidc, origin: run.origin })))

State : { token : Str, retries : U64, tries : U64, renewed : Bool }

# Step 7: the request, with the waits and the new token (R-AP34).
post! : Fx, Run, { url : Str, facts : List(Publish.Fact) }, State => Try(({ created : Bool, hash : Str, version : Str }, Str, Str), Fail)
post! = |fx, run, body, state| {
	reply = fx.http_send!(Publish.request({ origin: run.origin, version: Help.version, token: state.token, url: body.url, facts: body.facts }))
	tries = state.tries + 1
	match Publish.next({ retries: state.retries, renewed: state.renewed, reply }) {
		Done => match reply {
			Ok(answer) => Publish.answer({ origin: run.origin, status: answer.status, body: answer.body }).map_ok(|done| (done, state.token, answer.body))
			Err(_) => Err(Fail.new(Internal, "no answer after a good answer"))
		}
		Renew => {
			new_token = token!(fx, run)?
			post!(fx, run, body, { ..state, token: new_token, tries, renewed: Bool.True })
		}
		Wait(ms) => {
			fx.sleep!(ms)
			post!(fx, run, body, { ..state, retries: state.retries + 1, tries })
		}
		Stop => Err(Publish.failure({ origin: run.origin, version: Help.version, tries, renewed: state.renewed, reply, source: run.setting }))
	}
}
