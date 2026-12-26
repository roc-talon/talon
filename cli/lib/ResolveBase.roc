import records.Closure as Wire
import records.Release as WireRelease
import Add
import Age
import Answer
import BuildTarget
import Channel
import Closure
import ClosureRequest
import ClosureIndex
import Compiler
import ConfigToml
import Consent
import Db
import Epochs
import Fail
import Fallback
import Fx
import Gather
import Help
import Guard
import Ident
import Index
import Intent
import Ladder
import Lags
import LadderJudge
import Locked
import Mode
import Net
import NoRank
import Nightlies
import NightlyPlan
import Pick
import Pin
import Probe
import Project
import Release
import Report
import Roots
import SafeRoc
import Selector
import Setting
import Start
import Text
import Toolchain
import Vars
import Walk
import WaitFlow
import toml.Toml

## The types and the helpers that the flows of `Resolve` share: `Request`, the load of the files, the pin and snapshot checks, the read of the releases, the edits of a header (slice 010 split of `Resolve`).
ResolveBase :: [].{

	## One run. `names` are the operands of `update` as typed (`json`, `json@^3`, `roc-lang/json`): `Ref.parse` and `Lookup.find` read them (slice 004).
	## `strategy` is `--strategy`. `nightly` is `TALON_NIGHTLY` (R-NS8). `compiler` is the id and the file of the `roc` on `PATH` (R-PH8; the file is new in slice 023c: a probe runs it by its path, R-PX2). `now` is `Clock.now`.
	## Slice 025 (R-NI4, R-NI5, R-DL5, R-EV6): `downloads` has the facts of the consent rules. `auto` is `TALON_AUTO_INSTALL` (`Consent.auto_install`). `allow` is `--allow-downloads` and `probe` is `--probe-downloads`
	## (`Ok(Yes)` when the flag is set). `env` is the environment of the process: the offer of a compiler (`RocInstall.offer!`) reads `TALON_NOW`, the cache dirs, the net settings and `TALON_NIGHTLY` from it.
	## Slice 060 (R-FE4, question Q1): `selected` is the compiler that the fetches of the run call selected (`Fetch.selected`: the held compiler of a flow with a decision, else the `default-roc` of `config.toml` when the flow knows it, else `""`). Every constructor gives `""`; a flow sets it with `{ ..request, selected: ... }` after it has loaded the files.
	## Slice 072b (R-SO14, R-LF1): `none` is what a fetch does when no compiler is installed and none is on `PATH` (`Fetch.Unbundler`): `Stop` (exit code 18) or `Download`. Every constructor gives `Stop`; `InstallFlow.install_with!` sets `no_rank(request, loaded)` with `selected`.
	## `toolchain` is `ROC_TOOLCHAIN` (rank 2, R-SO2), a full compiler id (`Compiler.toolchain_of`), `Err(Unset)` when it is not set (slice 013: R-SO19 to R-SO22). It goes to `Pin.decide`.
	## Slice 206 (R-DI14, R-AL8 source 2): `index` is the one index of the run (`ClosureIndex.Source`). Every constructor gives `Direct`. `read_releases!` and `closure!` read the facts of a hash that an `Answer` has from its record (no fetch, no read).
	## Slice 206b (R-RG1, R-AL2 step 2): `registry` says if the command reads the registry setting. `Off`: it does not (the index stays `Direct`, as before the slice): every constructor except `Update.request_of` gives it, until a later sub-slice
	## wires that command. `Setting(flag)`: the flow reads the setting after the load (`IndexQuery.setting` with `flag` = the value of `--registry`, `net.registry` = `TALON_REGISTRY` and the key `registry` of `config.toml`), sends the first closure query and sets `index`.
	## The flow replaces `Setting` after the load (`InstallFlow`): `Off` for `direct` (and for `--offline`: slice 206d), `Read(query)` for a registry. `PickFlow.prepare!` sends the query of a `Read` and sets `index` to `Answer`.
	## Slice 085 (R-SP23, R-IN10): `fixed` are the aliases of variables that are never movable (`Vars.scope`): the platform that `tln init` names with a version. Every other constructor gives `[]`.
	Request : {
		command : [Install, Update, Upgrade],
		names : List(Str),
		fixed : List(Str),
		frozen : Bool,
		no_check : Bool,
		project : Project,
		roots : Roots,
		net : Net.Settings,
		now : U64,

		## Slice 260 (Design Q639): the real clock, for the age of a cached release list page (R-DI2). A flow that does not set it uses `now`.
		real ?: U64,

		## Slice 265 (Design CLI R-EC18): the current directory, to show the project file in a text. Not set: the absolute path.
		cwd ?: Str,
		offline : Bool,
		strategy : Try([Highest, Lowest], [Unset]),
		nightly : Try(Bool, [Unset]),
		compiler : Try({ id : Str, path : Str }, [NoCompiler]),
		selected : Str,
		none : NoRank.Fallback,
		index : ClosureIndex.Source,
		# Slice 206g (Design Q560): `Compilers` is a registry for the compiler list only (`init`: the platform and package lists stay GitHub lists).
		registry : [Off, Setting(Try(Str, [Unset])), Read(ResolveBase.Query), Compilers(ResolveBase.Query), Fell({ registry : Str, cause : Str })],
		toolchain : Try(Str, [Unset]),
		snapshot : Try(Str, [Unset]),
		dry_run : Bool,
		add : { as_platform : Bool, as_alias : Try(Str, [Unset]), no_pin : Bool },
		prompt : { mode : Mode, yes : Bool, quiet : Bool, rename_keys : Try(Answer, [NoFlag]), allow_moves : Try(Answer, [NoFlag]) },
		downloads : { auto : [Ask, Yes, No], allow : Try(Answer, [NoFlag]), probe : Try(Answer, [NoFlag]), env : List((Str, Str)) },
		probe : { no_probe : Bool, slots : Try(U64, [Unset]) },

		## Slice 277b2 (Q277-6 (a)): `Mapped` when the setting `safe-roc` mapped the held compiler of the command to its twin (`safe_held!`). It goes to the consent facts of the probes (`ladder_downloads`). Not set: `Off`.
		safe ?: [Off, Mapped({ source : SafeRoc.Source, text : Str })],

		## Slice 269c3 (B13, RQ14 (a)): true when the rank 4 pick of a `*` range read both lists in `direct` mode (`ResolveBase.with_lines`). The offer of the held compiler then reads both lists too (`RocInstall.offer!` `lines`). Not set: false.
		lines ?: Bool,

		## Slice 294 (R-DA11): the flags of a command that draws its waits (`WaitFlow.wait_of`). Not set: no drawing.
		wait ?: { quiet : Bool, json : Bool, bird : Bool },

		## Slice 294 (R-HF1): the look of the waits when the command asked the terminal already (a download before the ladder). The ladder then asks no second time. Not set: `Unknown`.
		look ?: [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })],

		## Slice 308 (Design Q718, R-CH15): true when the compiler part of `tln upgrade` (the user-channel way of `upgrade roc`) ran first. The package part then holds the build that it selected, also when the names free the nightly. Not set: false.
		roc_held ?: Bool,

		## Slice 328 (R-DT5, Design Q733): the ingests that the registry accepted in this run (an answer 200 or 201), as `owner/repo` and version, in the order of the ingests. `PickFlow.prepare!` sets it. Not set: none.
		told ?: List({ id : Str, version : Str }),

		## Slice 328 (R-C20, Design Q733): the word that the user typed for `install` (`add` or `install`), for the fix line of R-C20. Not set: `install`.
		typed ?: Str,

		## Slice 338 (R-SO14, R-C7, Design Q742 item 2): the note of the compilers that `min-release-age` hides from the pick of `HeldRoc.picked_noted!`. The first probe prints it after the download (`ladder_downloads`). Not set: none.
		hidden ?: Try(Str, [None]),
	}

	## R-UP6, R-UP12, R-SP9: is the nightly free in this run? `upgrade` with no names, or with the name `roc` (`NightlyPlan.scope`), and not held by the compiler part of slice 308 (`roc_held`).
	free_nightly : ResolveBase.Request -> Bool
	free_nightly = |request| request.command == Upgrade and NightlyPlan.scope(request.names).nightly == Free and !(request.?roc_held ?? Bool.False)

	## Slice 031 (R-P5, R-LY4, R-FL11): the probe settings of the run. `Probe.settings` with the flag `--slots` (`request.probe.slots`), the `[resolution] probe` keys of the `talon.toml` of the run
	## (`loaded.intent.resolution.probe`) and the `[probe]` table of `config.toml` (`loaded.config.probe`).
	probe_settings : ResolveBase.Request, ResolveBase.Loaded -> Probe.Settings
	probe_settings = |request, loaded| Probe.settings({ flag_slots: request.probe.slots, project: loaded.intent.resolution.probe, user: loaded.config.probe })

	## Slice 206e3b (R-EF1 rank 2): the closure answer of the command for the ladder (`Ladder.Loop.answer`). `Err(None)` with no registry answer.
	answer_of : ResolveBase.Request -> Try(Wire.Answer, [None])
	answer_of = |request| match request.index {
		Answer(a) => Ok(a.answer)
		_ => Err(None)
	}

	## Slice 025: the facts of the consent rules for the ladder (`Ladder.Downloads`). The flows pass them to `Ladder.run!` and `Ladder.verify!`: the mode, `--yes`, `--quiet` and `--offline` come from `request.prompt` and `request.offline`.
	## Slice 206e2 (R-IX4): `list` is `list_later`: the offer of the first probe uses the kept registry list when the command read it.
	## Slice 294 (R-DA12): `ladder_downloads` with the setting `progress` of the `config.toml` of the run, for the probe rounds of the ladder.
	ladder_downloads_in : ResolveBase.Request, ResolveBase.Loaded -> Ladder.Downloads
	ladder_downloads_in = |request, loaded| { ..ResolveBase.ladder_downloads(request), progress: loaded.config.progress }

	ladder_downloads : ResolveBase.Request -> Ladder.Downloads
	ladder_downloads = |request| {
		auto: request.downloads.auto,
		allow: request.downloads.allow,
		yes: request.prompt.yes,
		mode: request.prompt.mode,
		quiet: request.prompt.quiet,
		offline: request.offline,
		env: request.downloads.env,
		list: ResolveBase.list_later(request),
		downloader: request.net.downloader,
		safe: request.?safe ?? Off,
		lines: request.?lines ?? Bool.False,
		wait: request.?wait ?? { quiet: Bool.True, json: Bool.False, bird: Bool.False },
		look: request.?look ?? Unknown,
		hidden: request.?hidden ?? Err(None),
	}

	## Slice 269c3 (B13, RQ14 (a)): the request after the rank 4 pick of a `*` range (`loaded.selected.from` is `Range`, `[toolchain] roc` is `*`) in `direct` mode: `lines` is true. Other requests stay.
	with_lines : ResolveBase.Request, ResolveBase.Loaded -> ResolveBase.Request
	with_lines = |request, loaded| {
		direct = match ResolveBase.list_first(request) {
			Direct => Bool.True
			_ => Bool.False
		}
		star = match loaded.intent.toolchain.roc {
			Ok(Any) => Bool.True
			_ => Bool.False
		}
		if (direct and star and loaded.selected.from == Range) { ..request, lines: Bool.True } else request
	}

	## Slice 277b2 (Q277-6 (a), Q277-2 (b), Q277-3 (a), R-SO19): the setting `safe-roc` (`TALON_SAFE_ROC` over `config.toml`) and the held compiler of a command that probes. The caller runs it after `check_pin`: the gates of a twin are the gates of its plain id (Q277-12 (a)).
	## With the setting on, the held id of ranks 3 to 7 is mapped (`SafeRoc.held`): `decision.held` becomes the twin, so the probes, `.last-use`, the facts and the window of the closure query are those of the twin. `decision.writes` stay plain (the pin that Talon writes is the plain id).
	## `request.safe` becomes `Mapped` for the consent text and the offer of the twin. A local or user-channel build prints the note of `SafeRoc.held` (slice 277c). A release stops with exit 10 (`SafeRoc.no_twin`: `platform!` is read only for that text). Setting off, no held id, or `ROC_TOOLCHAIN`: both stay.
	safe_held! : Fx, ResolveBase.Request, ResolveBase.Loaded, Pin.Decision => Try({ request : ResolveBase.Request, decision : Pin.Decision }, Fail)
	safe_held! = |fx, request, loaded, decision| {
		switch = SafeRoc.switch({ env: SafeRoc.env_of(request.downloads.env), config: loaded.config.safe_roc })
		match decision.held {
			Ok(id) if switch.on => {
				from = match decision.held_from {
					Pin => Pin
					Env => Env
					Range => Range
					VersionFile => VersionFile
					Default => Default
					Path => Path
				}
				run = { on: switch.on, source: switch.source, host: "", id, from }
				done = match SafeRoc.held(run) {
					Ok(found) => found
					Err(_) => {
						host = Nightlies.target(Toolchain.host(fx.platform!())?)
						SafeRoc.held({ ..run, host })?
					}
				}
				# Slice 277c (Q277-4 (b), Q277c-4 (a), Q277c-6 (a)): a local or user-channel build runs as it is, with a note on stderr (any rank). `--quiet` hides it.
				match done.note {
					Ok(text) if !request.prompt.quiet => fx.err!("note: ${text}\n")
					_ => {}
				}
				match done.mapped {
					Ok(text) => Ok({ request: { ..request, safe: Mapped({ source: switch.source, text }) }, decision: { ..decision, held: Ok(done.id) } })
					Err(None) => Ok({ request, decision })
				}
			}
			_ => Ok({ request, decision })
		}
	}

	## Slice 277b2 (Q277-6 (a)): the compiler that runs the probes for `id` in a run whose held compiler the setting mapped (`request.safe` is `Mapped`): the twin of a plain nightly. Else `id`.
	probe_id : ResolveBase.Request, Str -> Str
	probe_id = |request, id| match request.?safe ?? Off {
		Mapped(_) => Pin.twin_of(id) ?? id
		Off => id
	}

	## R-SO14, R-FE4, R-LF1 (slice 072b): what a fetch does when no compiler is installed and none is on `PATH`. `Download` with the scope `Project` and the hashes of the release entries of the headers of the members
	## (`m.locked.rows` whose `what` is `Release`, in the order of the members and the rows, the repeats stay: `NoRank.keys` drops them), because `install`, `update`, `upgrade` and `add` run in a project (R-PD1 to R-PD8).
	## The consent facts are those of the ladder (`ladder_downloads`). Only `InstallFlow.install_with!` calls it in this slice; the other flows keep `Stop` (slice 072c).
	no_rank : ResolveBase.Request, ResolveBase.Loaded -> NoRank.Fallback
	no_rank = |request, loaded| {
		rows = loaded.members.join_map(|m| m.locked.rows)
		hashes = rows.keep_oks(
			|row| match row.what {
				Release(ident) => Ok(ident.hash)
				_ => Err(NotRelease)
			},
		)
		# Slice 086 (R-C7, R-NS9): the age and the switch of the project go to the pick too.
		toml = { min_age: loaded.intent.resolution.min_release_age, nightly: loaded.intent.toolchain.nightly }
		Download({ scope: Project(hashes), exclude: loaded.intent.resolution.min_release_age_exclude, toml, downloads: ResolveBase.ladder_downloads_in(request, loaded) })
	}

	## Slice 225 (R-RG9, R-DI14): the request of a run that fell back to `direct` (`fell` `Ok`): no registry, the index of `direct`. Else the request as it is. The one place that makes it (`PickFlow`, `OutdatedFlow`).
	routed : ResolveBase.Request, Try(Fallback.Fell, [None]) -> ResolveBase.Request
	routed = |request, fell| match fell {
		Ok(f) => { ..request, registry: Fell(f), index: Direct }
		Err(None) => request
	}

	## Slice 225 (R-RG9 row 2): true while no registry answer was used by the run: the index of the request is not an `Answer`.
	no_answer_yet : ResolveBase.Request -> Bool
	no_answer_yet = |request| match request.index {
		Answer(_) => Bool.False
		_ => Bool.True
	}

	## Slice 225 (R-RG9): `Ok` when the run fell back to `direct` (the registry of the request is `Fell`), for the note and for `Fail.with_fell`.
	fell_of : ResolveBase.Request -> Try({ registry : Str, cause : Str }, [None])
	fell_of = |request| match request.registry {
		Fell(f) => Ok(f)
		_ => Err(None)
	}

	## Slice 206b: the registry of a run after the setting was read. `origin` is the base URL form (R-RG7). `snapshot` is `IndexQuery.snapshot` with a registry.
	## Slice 206e2: `window` is the `compilers` window of the first query (R-AP16): `Held(id)` for the held compiler (`Pin.Decision.held`), `Free(domain)` for the free nightly of `upgrade`, `None` for no window (Q437).
	## `listed` is true when the command has read the registry compiler list (R-IX4: the later reads use the kept file, `list_later`).
	## Slice 206e4 (R-SH1, R-SH2): `share` is the key `share` of `config.toml`, for the share hooks (`ShareHook`).
	## R-RG9: `source` is the place of the registry setting (`IndexQuery.source`), for the text of a failure with no answer.
	Query : { origin : Str, snapshot : [None, Time(U64), Log(U64)], window : ClosureRequest.Window, listed : Bool, share : Try(Bool, [Unset]), source : Str }

	## Slice 206e2b (R-CV1, R-IX4, R-IX6): the source of the first compiler list read of a command (`HeldRoc.picked!`, `NightlyFlow.plan!`, `PickLoop.releases!`): the registry of a `Read` (the kept file when `listed`), the kept file of the registry with `--offline` (`Offline`, any age, no request), else `Direct`.
	list_first : ResolveBase.Request -> Nightlies.Source
	list_first = |request| match request.registry {
		Read(query) => Registry({ origin: query.origin, version: Help.version, log: log_of(query), kept: query.listed, source: query.source, first: ResolveBase.no_answer_yet(request) })
		Compilers(query) => Registry({ origin: query.origin, version: Help.version, log: Err(None), kept: query.listed or request.offline, source: query.source, first: ResolveBase.no_answer_yet(request) })
		_ => match request.index {
			Offline(origin) => Registry({ origin, version: Help.version, log: Err(None), kept: Bool.True, source: "", first: Bool.False })
			_ => Direct
		}
	}

	## Slice 206e2b (R-IX4): the source of each later read (the offers, the optional compilers): the kept file of the registry (no request: the first read of the command asked once), else `Direct`.
	list_later : ResolveBase.Request -> Nightlies.Source
	list_later = |request| match request.registry {
		Read(query) => Registry({ origin: query.origin, version: Help.version, log: log_of(query), kept: Bool.True, source: query.source, first: Bool.False })
		Compilers(query) => Registry({ origin: query.origin, version: Help.version, log: Err(None), kept: Bool.True, source: query.source, first: Bool.False })
		_ => list_first(request)
	}

	## Slice 206e2 (R-AP16): the domain of a `Free` or `Report` window: the compilers of `releases` (the list that the command read), with the switch, the `[toolchain] roc` range, `min-release-age` and the snapshot of the run.
	## `log:N` hid the rows above N in the read of the list (R-AP19), so only a time snapshot is left in the domain (`log_index` is not used).
	compiler_domain : ResolveBase.Request, ResolveBase.Loaded, ResolveBase.Settings, { releases : List(Nightlies.Release), snapshot : [None, Time(U64), Log(U64)] } -> ClosureRequest.Domain
	compiler_domain = |request, loaded, settings, facts| {
		rows: facts.releases.map(|r| { id: r.id, published_at: r.published_at, log_index: 0 }),
		nightly: settings.nightly,
		nightly_from: settings.nightly_from,
		req: loaded.intent.toolchain.roc_text,
		now: request.now,
		min_age: settings.min_age,
		exclude: settings.exclude,
		snapshot: match facts.snapshot {
			Time(t) => Time(t)
			_ => None
		},
	}

	## Slice 269c2 (B10, R-AP74, Q648): `compiler_domain` with `held`, H: the window has the ends of the line of H only (`ClosureRequest.Domain.held`).
	held_domain : ResolveBase.Request, ResolveBase.Loaded, ResolveBase.Settings, { releases : List(Nightlies.Release), snapshot : [None, Time(U64), Log(U64)], held : Str } -> ClosureRequest.Domain
	held_domain = |request, loaded, settings, facts| {
		d = ResolveBase.compiler_domain(request, loaded, settings, { releases: facts.releases, snapshot: facts.snapshot })
		{ rows: d.rows, nightly: d.nightly, nightly_from: settings.nightly_from, req: d.req, now: d.now, min_age: d.min_age, exclude: d.exclude, snapshot: d.snapshot, held: facts.held }
	}

	## Slice 206e2: the request after a read of the registry compiler list (`listed` true). Other requests stay.
	listed : ResolveBase.Request -> ResolveBase.Request
	listed = |request| match request.registry {
		Read(query) => { ..request, registry: Read({ ..query, listed: Bool.True }) }
		Compilers(query) => { ..request, registry: Compilers({ ..query, listed: Bool.True }) }
		_ => request
	}

	Fact : { url : Str, release : Release }

	Loaded : {
		members : List(Vars.Member),
		headers : List({ path : Str, text : Str }),
		tomls : List({ path : Str, text : Str }),
		intent : Intent,
		config : ConfigToml.Config,
		version_file : Try(Str, [None]),
		selected : Selected,
	}

	## Slice 022 (R-SO4 to R-SO7, R-SO19): the compiler that ranks 4 to 7 select when no header has a pin and `ROC_TOOLCHAIN` is not set, with the rank (`Pin.decide` input `compiler`, `compiler_from`).
	## `load!` makes it from the `roc` on `PATH` (rank 7). `select!` replaces it. `version_file` is the id of the nearest `.roc-version` (`Compiler.version_file`), read in the same `read_files!` call as the headers.
	Selected : { id : Try(Str, [NoCompiler]), from : [Range, VersionFile, Default, Path] }

	Settings : { nightly : Bool, nightly_from : Pin.Source, strategy : [Highest, Lowest], min_age : U64, exclude : List(Str) }

	# What a planned change did, for `Report.Outcome` (the line of a change is in `Edit.line`).
	Did : [Added(Report.Entry), Moved({ alias : Str, from : { name : Str, version : Str }, to : { name : Str, version : Str } }), Pinned(Str)]

	# One planned change of a header, with its line of output (R-OUT2: the texts are a proposal).
	Edit : { file : Str, op : Locked.Op, line : Str, did : Did }

	## A key of `talon.toml` that the command writes (`Report.TomlKey`). Slice 352 (CLI R-AD40): a key with `table: Overrides` stays in `[overrides]` (`IntentEdit.set_values`).
	Pair : Report.TomlKey

	# A stale key of `talon.toml` that the person agreed to rename (R-NI1).
	Rename : { path : Str, from : Str, to : Str }

	## Slice 206 (R-IX6, Design Q391): `missing` is true when the name has no index at all (`direct`: no cached page 1 offline; a registry offline: no kept copy for any group of the name).
	## `missing_forms` are the group forms (`Ident.group.form`) that have no kept copy offline with a registry: each acts as in R-DI11, and the other groups use their copies. `direct` and an answer give `[]`.
	# Slice 261c (R-LV1): `rows` are the registry rows of the kept copies that `--offline` read (with a closure answer the rows are in the answer; else `[]`). The log check reads their `log_index`.
	Candidates : { name : Str, list : List(Index.Candidate), missing : Bool, missing_forms : List(Str), pages : List(Str), rows : List(WireRelease.Row) }

	# An entry of the header that `add` found and keeps (R-AD21).
	Kept : { alias : Str, name : Str, version : Str, note : Str }

	# A new name of `add`: `range` is what the pick uses (`*` with no selector, the held version for a group that another member holds, Q9).
	# Slice 345 (R-AD35 step 5, Design Q746): `group` is set with a registry, from the R-AP1 answer: the URL form that the release lines give, and the note of R-DI6 (`Index.forms_note`). In `direct` it is not set.
	Fresh : { name : Str, selector : Try(Selector, [None]), text : Str, range : Str, key : Str, is_platform : Bool, group ?: { form : Str, note : Try(Str, [None]) } }

	Asked : { names : List(Str), picks : List({ alias : Str, selector : Selector }), kept : List(Kept), fresh : List(Fresh), fell : Try({ registry : Str, cause : Str }, [None]), answered : Bool, keys : List({ path : Str, table : [Dependencies, Overrides], key : Str, value : Str }) }

	Row : { alias : Str, url : Str, is_platform : Bool }

	# A new name with the candidates of its URL form and the kind of its newest candidate (R-AD32, R-AD33).
	# Slice 345 (R-DI6, Design Q746): `note` is the note of the other URL forms.
	FreshRow : { fresh : Fresh, list : List(Index.Candidate), note : Try(Str, [None]) }

	Prepared : { rows : List(FreshRow), facts : List(Fact) }

	# What the ladder did: the number of `roc` runs and the state of the steps (R-DT5, R-LF3).
	Ran : { probes : U64, downloads : U64, check : [Passed, Skipped, NotRun], build : [Passed, Skipped, NotRun], notes : List(Str) }

	# Steps H to J: the plan, the second read, the check of R-CC7, one `write_atomic!` call and the output.
	Finish : { scoped : List(Vars.Scoped), wants : List(Vars.Want), asked : Asked, prepared : Prepared, renames : List(Rename), snapshot : Try(U64, [None]), known : List(Fact), paths : List(Closure.Node), lags : List(Lags.Lag) }

	## Slice 036b (R-AL4, R-P5, R-AL6): what the probe rounds of the oracle loop know, for the whole command (both searches, and the tuples that the ladder dropped). `compiler` is the compiler of the facts (the held spelling,
	## then the id of the started compiler), `Err(None)` for no probe and no lookup. `checks` are the db rows that the command has. `looked` are the keys that it looked up. `count` is the number of probes that it started (the budget `probe.max`).
	## `started` is the compiler that the first probe started. `tried` are the tuples that the ladder dropped, for `OracleBase.Compat.conflicts`.
	## Slice 036b2: `used` are the scan results (`OracleBase.Compat.used`): one row for each release that the command scanned.
	## Slice 039b: `optional` is the state of `PickOptional` (the type of `PickOptional.State`, written here because `PickOptional` imports this module): the optional compilers that are open, the ones that the command installed, and the counts. It goes on to a second search and to a re-search of the ladder.
	## Slice 054 (R-C10): `seen` are the target names of the platform releases that the loop read (`BuildTarget.targets_of`). `BuildTarget.gate` needs them.
	## Slice 036c: `domain` is D (`OracleBase.Compat.domain`): `Err(NotRead)` until the command reads the compiler list (the verdict `Wide`), then the ids oldest first, or `[compiler]` when the list cannot be read. `inferred` are the inferred facts of `Epochs.epochs` over D and the rows.
	Probed : { compiler : Try(Str, [None]), checks : List(Db.Fact), looked : List(Db.Key), count : U64, started : Try(Start.Started, [None]), tried : List(List({ at : U64, id : Str })), used : List({ id : Str, modules : List(Str) }), domain : Try(List(Str), [NotRead]), inferred : List(Epochs.Inferred), listed : Try(List(Nightlies.Release), [NotRead]), optional : { open : List(Str), got : List(Str), tried : U64, downloads : U64, dropped : U64 }, seen : List(BuildTarget.Seen), second : Try(Wire.Answer, [NotRead]) }

	# The tuple that the pick chose, with the facts that `finish!` and `verified!` need, and the facts of the probe rounds.
	Picked : { facts : Finish, chosen : List(Pick.Chosen), moves : List(Consent.Move), nightly : Try(Str, [None]), probed : Probed, found : List(ResolveBase.Candidates) }

	## R-NS8 to R-NS10, R-C7, R-LY4: the settings. The priority is the flag or the environment, `talon.toml`, `config.toml`, the default.
	## It reads only `command`, `strategy` and `nightly` of the request, so a caller can give any record that has them.
	settings_of : { command : [Install, Update, Upgrade], strategy : Try([Highest, Lowest], [Unset]), nightly : Try(Bool, [Unset]), .. }, Loaded -> Settings
	settings_of = |request, loaded| {
		intent = loaded.intent
		strategy = match request.strategy {
			Ok(s) => s
			Err(Unset) => if (request.command == Upgrade) Highest else intent.resolution.strategy ?? Highest
		}
		(nightly, nightly_from) = match (request.nightly, intent.toolchain.nightly, loaded.config.nightly) {
			(Ok(b), _, _) => (b, Env)
			(_, Ok(b), _) => (b, Toml)
			(_, _, Ok(b)) => (b, Config)
			_ => (Bool.True, Default)
		}
		{
			nightly,
			nightly_from,
			strategy,
			min_age: Setting.pick({ flag: Err(Unset), env: Err(Unset), project: intent.resolution.min_release_age, user: loaded.config.min_release_age }) ?? 172800,
			exclude: Age.join({ project: intent.resolution.min_release_age_exclude, user: loaded.config.min_release_age_exclude }),
		}
	}

	# R-RP2, R-NS2, R-NS4, R-NS5, R-SO13, R-SO19, G5: a pin that stops the command, then the gate of a held compiler that no pin gave.
	# A pin has no gate (the pin compiler is checked at the first probe). `Verify` runs the `ROC_TOOLCHAIN` compiler without a gate (R-NS4).
	# Slice 072d (R-SO22, R-BL6, R-SO21): no held compiler stops only a `Lock` run (exit 18). Slice 072e: an install-family run that will probe has picked a compiler before (`HeldRoc.picked!`), so it has a held compiler here. A run that runs no probe
	# (`--no-check`, `--frozen`, a plain `install` with nothing to change) has the role `LockNoCheck` and needs no compiler. `Verify` picks its own compiler (`HeldRoc.held!`).
	check_pin : Loaded, Settings, Pin.Decision, [Lock, LockNoCheck, Verify] -> Try({}, Fail)
	check_pin = |loaded, settings, decision, role| match decision.outside {
		Ok(pin) => Err(Pin.outside_failure({ pin, req_text: loaded.intent.toolchain.roc_text, nightly: settings.nightly, source: settings.nightly_from }))
		Err(None) => match decision.held {
			Err(NoCompiler) => match role {
				Lock => Err(Compiler.failure(NoCompiler))
				_ => Ok({})
			}
			Ok(id) => {
				gate = |held_from| Pin.gate({ compiler: id, held_from, req: loaded.intent.toolchain.roc, req_text: loaded.intent.toolchain.roc_text, nightly: settings.nightly, source: settings.nightly_from })
				match (decision.held_from, role) {
					(Pin, _) => Ok({})
					(Env, Verify) => Ok({})
					(Env, Lock) => gate(Env)
					(Env, LockNoCheck) => gate(Env)
					(Range, _) => gate(Range)
					(VersionFile, _) => gate(VersionFile)
					(Default, _) => gate(Default)
					(Path, _) => gate(Path)
				}
			}
		}
	}

	## R-SO18 (slice 022): the lines of the warning for a `.roc-version` that differs from the header pin, without `warning: ` and without a line end. One line for each different pin text of the members (`Text.sorted_unique`), in
	## byte order, from `Compiler.roc_version_note` with `loaded.version_file`. No `.roc-version`, or no pin, or the same compiler: no line. `install` and `ls` print them (`warning: <line>` on stderr).
	roc_version_warnings : Loaded -> List(Str)
	roc_version_warnings = |loaded| Text.sorted_unique(loaded.members.keep_oks(|m| m.locked.roc)).keep_oks(|pin| Compiler.roc_version_note({ pin: Ok(pin), version_file: loaded.version_file }))

	# R-SO20: the note of `Pin.decide` as a list of 0 or 1 lines.
	pin_notes : Pin.Decision -> List(Str)
	pin_notes = |decision| match decision.note {
		Ok(text) => [text]
		Err(None) => []
	}

	## R-CC7, R-CC1: the end of each write of project files. `files` are the facts of `Guard.check_all` (the text of the first read, the text just before the write, and the spans). `edited` has the new text of each file. The files that `Guard.check_all` lets pass, in its order, are written with one `write_atomic!` call, and only those whose new text differs from the text just read. A conflict is the failure of `Guard.check_all` (exit 17). It gives the paths that were written, and makes no call when there are none.
	write_checked! : Fx, { files : List({ path : Str, read : Str, now : Str, spans_read : List(Str), spans_now : List(Str) }), edited : List({ path : Str, now : Str, new : Str }) } => Try(List(Str), Fail)
	write_checked! = |fx, run| {
		ordered = Guard.check_all(run.files)?
		changed = ordered.keep_oks(|o| run.edited.find_first(|e| e.path == o.path)).keep_if(|e| e.new != e.now)
		if (changed.is_empty()) return Ok([])
		match fx.write_atomic!(changed.map(|e| { path: e.path, content: e.new })) {
			Ok(_) => Ok(changed.map(|e| e.path))
			Err(failed) => Err(Fail.new(Environment, "cannot write ${failed.path}"))
		}
	}

	## Slice 301 (R-CH6, R-SO17, Design Q708): the fork pins of the headers of the members (`nightly-<name>-<date>-<sha>`) with the builds that they name, by the tag-prefix (`Channel.header_channel`: the tables of
	## the root `talon.toml` first, then those of `config.toml`). A pin that maps to no build is not here (`ResolveLoad.load!` stops on it first).
	fork_pairs : Loaded -> List((Str, Str))
	fork_pairs = |loaded| {
		project = loaded.tomls.join_map(
			|t| match Toml.parse(t.text) {
				Ok(doc) => Channel.entries(Channel.read(doc, t.text).tables)
				Err(_) => []
			},
		)
		loaded.members.keep_oks(
			|m| match m.locked.roc {
				Ok(tag) => match Channel.header_channel({ tag, config: loaded.config.channels, project }) {
					Found(found) => Ok((tag, found.id))
					_ => Err(None)
				}
				Err(NoPin) => Err(None)
			},
		)
	}

	## Slice 301: the build of a pin text (`fork_pairs`). Any other text is as it is.
	fork_build : List((Str, Str)), Str -> Str
	fork_build = |pairs, text| pairs.find_first(|(tag, _)| tag == text).map_ok(|(_, id)| id) ?? text

	## Slice 301 (R-SO17, R-RP2): the pin text of a build of `fork_pairs`, for the texts of a failure. Any other id is as it is.
	fork_tag : List((Str, Str)), Str -> Str
	fork_tag = |pairs, id| pairs.find_first(|(_, built)| built == id).map_ok(|(tag, _)| tag) ?? id

	# The text that the first read gave (`""` for a `talon.toml` that was not there).
	loaded_text : Loaded, Str -> Str
	loaded_text = |loaded, path| match loaded.headers.find_first(|t| t.path == path) {
		Ok(t) => t.text
		Err(_) => match loaded.tomls.find_first(|t| t.path == path) {
			Ok(t) => t.text
			Err(_) => ""
		}
	}

	# The header facts of release URLs (R-AL8, R-DI7): `Gather.facts!` (slice 206: a record of the closure answer, source 2), then `Release.read` of each text (sources 3 and 4).
	read_releases! : Fx, ResolveBase.Request, List(Str) => Try(List(Fact), Fail)
	read_releases! = |fx, request, urls| {
		got = Gather.facts!(fx, { roots: request.roots, net: request.net, offline: request.offline, selected: request.selected, none: request.none, index: request.index, wait: WaitFlow.flags(request.?wait, request.downloads.env) }, urls)?
		var $facts = ResolveBase.no_facts
		for g in got {
			match g {
				Record(r) => {
					$facts = $facts.append({ url: r.id, release: r.header.release })
				}
				Text(t) => {
					release = Release.read({ path: t.path, text: t.text })?
					$facts = $facts.append({ url: t.id, release })
				}
			}
		}
		Ok($facts)
	}

	# The rows of the header of the current member, for `Add.decide`.
	current_rows : List(Vars.Member), Str -> List(Row)
	current_rows = |members, file| match members.find_first(|m| m.file == file) {
		Ok(m) => m.locked.rows.map(|r| { alias: r.alias, url: r.value, is_platform: r.is_platform })
		Err(_) => []
	}

	# The owner of the hash of each chosen value, with the flag that the entry moves (a new entry moves too).
	owner_rows : List(Vars.Scoped), List({ name : Str, is_platform : Bool }), List(Pick.Chosen) -> List({ owner : LadderJudge.Owner, moved : Bool })
	owner_rows = |scoped, news, chosen| {
		count = scoped.len()
		var_rows = scoped.map2(chosen.take_first(count), |s, c| (s.variable.name ?? s.variable.group.form, s.variable.is_platform, c, is_move(c)))
		new_rows = news.map2(chosen.drop_first(count), |n, c| (n.name, n.is_platform, c, Bool.True))
		var_rows.concat(new_rows).keep_oks(|(name, is_platform, c, moved)| owner_of(name, is_platform, c).map_ok(|owner| { owner, moved }))
	}

	# R-H1: a header entry moves to the URL that was chosen, for each use of the variable.
	# Slice 252 (R-PU28, R-UP3, section 7): an entry that follows a successor changes its repository. The line names both: `~ <alias>: <old name> <old version> -> <new name> <new version>`.
	set_edits : Vars.Scoped, Pick.Chosen -> List(Edit)
	set_edits = |s, c| {
		name = s.variable.name ?? s.variable.group.form
		name_of = |url| Ident.of_url(url).map_ok(|ident| ident.name ?? name) ?? name
		to = name_of(c.url)
		s.variable.uses
			.keep_if(|u| !Ident.same_release(u.url, c.url))
			.map(
				|u| {
					from = name_of(u.url)
					if from.with_ascii_lowercased() == to.with_ascii_lowercased() {
						{
							file: u.file,
							op: Set({ alias: u.alias, url: c.url }),
							line: "~ ${u.alias}: ${name} ${u.version} -> ${c.version}",
							did: Moved({ alias: u.alias, from: { name, version: u.version }, to: { name, version: c.version } }),
						}
					} else {
						{
							file: u.file,
							op: Set({ alias: u.alias, url: c.url }),
							line: "~ ${u.alias}: ${from} ${u.version} -> ${to} ${c.version}",
							did: Moved({ alias: u.alias, from: { name: from, version: u.version }, to: { name: to, version: c.version } }),
						}
					}
				},
			)
	}

	## Slice 038 (R-UP3): the chosen release is in another series than the variable has now (another group: a replace under the same alias).
	new_series : Vars.Scoped, Pick.Chosen -> Bool
	new_series = |s, c| match Ident.of_url(c.url) {
		Ok(ident) => ident.group.series != s.variable.group.series or !Ident.same_form(ident.group.form, s.variable.group.form)
		Err(_) => Bool.False
	}

	# R-SE7, U2 of slice 009: the notice for a platform entry that moves (once for each change of the version, also when 2 members use it).
	moved_platform_notes : List(Vars.Scoped), List(Pick.Chosen) -> List(Str)
	moved_platform_notes = |scoped, chosen| scoped
		.map2(chosen, |s, c| (s, c))
		.keep_if(|(s, _)| s.variable.is_platform)
		.join_map(|(s, c)| ResolveBase.set_edits(s, c))
		.keep_oks(
			|e| match e.did {
				Moved(m) => Ok(Add.platform_note({ from: m.from, to: m.to }))
				_ => Err(NotMoved)
			},
		)
		.fold(ResolveBase.no_names, |found, text| if (found.contains(text)) found else found.append(text))

	## Slice 010 (R-AL2): the entries of a member after the planned edits. A `Set` or `Replace` changes the value of an entry, an `Add` appends one. The pin write is no entry.
	entries_after : Vars.Member, List(Edit) -> List(Closure.Entry)
	entries_after = |member, edits| {
		ops = edits.keep_if(|e| e.file == member.file).map(|e| e.op)
		start = member.locked.rows.map(|r| { alias: r.alias, value: r.value, is_platform: r.is_platform })
		ops.fold(
			start,
			|rows, op| match op {
				Set({ alias, url }) => rows.map(|r| if (r.alias == alias) { ..r, value: url } else r)
				Replace({ alias, url }) => rows.map(|r| if (r.alias == alias) { ..r, value: url } else r)
				Add({ alias, url, is_platform }) => rows.append({ alias, value: url, is_platform })
				Remove(alias) => rows.keep_if(|r| r.alias != alias)
				Pin(_) => rows
				Unpin => rows
			},
		)
	}

	## Slice 010: the headers that the pick read, as the nodes of the closure walk (D3). The pick keeps no alias, so the aliases of these nodes are empty. A platform entry is the first entry.
	known_nodes : List(Fact) -> List(Closure.Node)
	known_nodes = |facts| facts.map(|f| Pick.node_of(f))

	## Slice 244c: the known nodes of the closure walk: the nodes of the pick that have aliases (a release URL in `paths`) first, the facts that have no such node (no alias), then the path nodes. `Closure.step` takes the first node of an id.
	walk_known : { known : List(Fact), paths : List(Closure.Node) } -> List(Closure.Node)
	walk_known = |facts| {
		aliased = facts.paths.keep_if(|n| Ident.of_url(n.id).is_ok())
		aliased.concat(ResolveBase.known_nodes(facts.known).keep_if(|n| !aliased.any(|a| a.id == n.id))).concat(facts.paths.keep_if(|n| Ident.of_url(n.id).is_err()))
	}

	## Slice 054 (R-TG1, R-TG5, R-PD6): `[build] target` of the nearest `talon.toml` of a member (the root file when the member has no file of its own). `Err(Unset)` for no file or no key.
	member_target : Vars.Member -> Try(Str, [Unset])
	member_target = |member| match member.toml {
		Ok(t) => t.intent.build.target
		Err(NoToml) => Err(Unset)
	}

	## Slice 010 (R-CM2, R-H7, R-AL2): the closure walk of the members, in the order of the list. A node that one walk read is not read again by the next. A failure of one walk is the failure.
	closure! : Fx, Request, { members : List({ file : Str, entries : List(Closure.Entry) }), known : List(Closure.Node) } => Try(List({ file : Str, walked : Closure.Walked }), Fail)
	closure! = |fx, request, facts| {
		var $nodes = facts.known
		var $done = no_closures
		for m in facts.members {
			run = Walk.run!(fx, { roots: request.roots, net: request.net, offline: request.offline, selected: request.selected, none: request.none, index: request.index, file: m.file, entries: m.entries, known: $nodes, wait: WaitFlow.flags(request.?wait, request.downloads.env) })?
			$nodes = run.nodes
			$done = $done.append({ file: m.file, walked: run.walked })
		}
		Ok($done)
	}

	## Slice 010 (R-C8, question Q11): the warnings of the closures on stderr, one line for each text, no repeat. `--quiet` hides them (question Q22).
	closure_notes! : Fx, Request, List({ file : Str, walked : Closure.Walked }) => {}
	closure_notes! = |fx, request, closures| {
		lines = closures.join_map(|c| Closure.notes(c.walked.rows)).fold(ResolveBase.no_names, |found, line| if (found.contains(line)) found else found.append(line))
		if !request.prompt.quiet {
			for line in lines {
				fx.err!("${line}\n")
			}
		}
	}

	no_names : List(Str)
	no_names = []

	no_facts : List(Fact)
	no_facts = []
}

is_move : Pick.Chosen -> Bool
is_move = |c| match c.change {
	Move(_) => Bool.True
	Keep => Bool.False
}

# The owner of the hash of a chosen URL (R-PH13: the blame names `<name> <version>`).
owner_of : Str, Bool, Pick.Chosen -> Try(LadderJudge.Owner, [Foreign])
owner_of = |name, is_platform, c| Ident.of_url(c.url).map_ok(|ident| { hash: ident.hash, name, version: c.version, is_platform })

no_closures : List({ file : Str, walked : Closure.Walked })
no_closures = []

# R-AP19: `--snapshot log:N` hides the toolchain rows above N.
log_of : ResolveBase.Query -> Try(U64, [None])
log_of = |query| match query.snapshot {
	Log(n) => Ok(n)
	_ => Err(None)
}
