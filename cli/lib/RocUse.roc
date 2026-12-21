import Age
import Answer
import Args
import Base
import Channel
import Clock
import Common
import Compiler
import Consent
import DownloadAsk
import Fail
import Fx
import HeldRoc
import Install
import Known
import Ladder
import Launch
import Locked
import ManageUpdate
import ManageUse
import Mode
import Net
import Nightlies
import Out
import Pin
import PinOrder
import Project
import Prompt
import ResolveBase
import ResolveLoad
import ResolveSelect
import RocInstall
import Roots
import Text
import Toolchain
import toml.Toml
import WaitFlow

## The command `tln roc use <ref>` (slice 026b, CLI 6.6: R-CS1, R-U1 to R-U6, R-WS13, R-RP1; Design 7 R-PH8). Direct style over `Fx` (TESTING.md 2.2 part C): `Manage` and `Pin` decide, `Ladder.use!` runs the probes,
## this module orders the calls. `Run.tln!` calls it for the command `["roc", "use"]`. The calls, in order (the L2 cases `roc/us1-use`, `roc/us2-workspace` and the L3 case
## `compilers/us1-use` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `ManageUse.read_use(args)`. A failure is printed with `Common.failed!` (no `Fx` call). `--no-check` never gets here: `Args.parse` stops it (R-U4). | R-CM15, R-U1, R-U4 |
## | 2 | `Install.begin!` (`env_all!`, `clock!`, the project), `Known.record!` (each member that the run reads: R-PD9, R-PD14), `Compiler.toolchain_of`, `Install.compiler!` (the `roc` on `PATH`) | R-PD1 to R-PD8, R-PD14 |
## | 3 | `ResolveLoad.load!` (one `read_files!` of the members, the `talon.toml` files, `config.toml`, `.roc-version`), `ResolveSelect.select!`, `ResolveBase.settings_of` | R-PD6, R-SO4 to R-SO7, R-NS8 to R-NS10 |
## | 4 | `Launch.toolchains!` (one `list_dirs!`). The operand names the compiler: a text that is not a step `@-N`, `@+N`, nor `@latest` goes to `Nightlies.pick` over the installed ids first (`roc default` does the same), then `RocInstall.offer!`. `Present` or `Download`. A step needs the base (`Base.selected!`, R-SL7, called by `offer!`). | R-U2, R-SL7, R-SC10 |
## | 5 | `ManageUse.use_pinnable(id)` (R-U1 for a prefix that named a local build), then `Pin.use_gate` with the range and the switch of step 3 (R-U5) and `times`: one `read_files!` of the `.talon.json` files (`Base.times!`, only with a range) and the `published_at` of the new compiler from the list. A refusal is exit 10 (`NoTuple`). No `talon.toml` is edited. | R-U1, R-U5 |
## | 6 | `ManageUse.use_plan` with the pins of the members and the compiler of a member with no pin (`ROC_TOOLCHAIN`, else the selected compiler). A member whose pin is the id has no edit and no probe. When no member has an edit, the command stops here with the line of `ManageUse.use_report` for no file (question Q7): no download, no probe, no write, exit 0. | R-CS1, R-WS13, R-BL1, R-SO14 |
## | 7 | The downloads: the new compiler (when step 4 gave `Download`) and each baseline compiler that is not installed and not the `roc` on `PATH` (`Compiler.find`; `RocInstall.offer!` for its size). A baseline that is not a nightly is `Compiler.require`. See the table below. | R-U2, R-U3, R-DL1 to R-DL5, R-NI5, R-NI6, Q4 |
## | 8 | `RocInstall.install_offer!` for each download, the new compiler first. | R-CC4 |
## | 9 | `Ladder.use!`: one `Ladder.UseMember` for each member with an edit, with its text and `ops` `[Pin(id)]`. The baseline check runs on the old pin, the candidate check and the build on the new compiler. A new error stops the command with exit 11 or 10 (R-H6): nothing is written. | R-U3, R-BL1, R-BL2, R-LD4, R-LD5, R-H6 |
## | 10 | Under no lock (R-CC7): one `read_files!` of the changed members, `Guard.check_all`, `Locked.edit`, one `write_atomic!` of the members (the writes come after all members passed). | R-H1, R-CC7, R-RP1 |
## | 11 | The output: `ManageUse.use_report` on stdout, and the note of `ManageUse.use_note` when `ROC_TOOLCHAIN` is set (R-U6). With `--json` the human text goes to stderr and stdout is the envelope with `ManageUse.use_data`. | R-OUT2, R-J3, R-U6 |
##
## The downloads of step 7 (answer of the review: Q4):
##
## | New compiler missing | Baseline compilers missing | Result |
## | --- | --- | --- |
## | yes | none | The prompt of `roc install` (`Consent.roc_install`, R-NI6): the command names it. A person: default yes. No person: no prompt, the download starts (R-DL4). `TALON_AUTO_INSTALL=no` does not refuse (answer Q2 of slice 026). |
## | any | 1 or more | One prompt for all (R-DL1): `Consent.use_download` (1 id or more, default Yes: `roc use` names its download, R-DL3). `Consent.required_want` decides as for the first probe of `install`: the answer flags, `--yes` and `TALON_AUTO_INSTALL=yes` answer it, a person is asked (default Yes), else exit 13 with `Consent.download_stop` (count, total size). `TALON_AUTO_INSTALL=no` is `Consent.download_refused` (exit 13). |
## | no | none | No prompt, no list request |
RocUse :: [].{

	## Steps 1 to 11 of `tln roc use`.
	use! : Fx, Args => I32
	use! = |fx, args| match ManageUse.read_use(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(text) => {
			shown = Common.shown_fx(fx, args)
			match flow!(shown, args, text) {
				Ok(done) => {
					print!(fx, shown, args, done)
					0
				}
				Err(fail) => Common.failed!(fx, args, fail)
			}
		}
	}

	## Slice 243 (R-CH15, R-UP6, R-RP1, R-U3, R-H6, R-CH11, R-CH16, user decision of 2026-11-12): `tln upgrade roc` on `[toolchain] roc = "=<user id>"` of the root `talon.toml`. `held` is that id. `start` is the result of `Update.begin!`. The calls, in order:
	##
	## | Step | Does |
	## | --- | --- |
	## | 1 | `Compiler.toolchain_of`, `Install.compiler!`, `ResolveLoad.load!` (as `roc use`) |
	## | 2 | The table of the channel of `held`: `config.toml` has it, else exit 19 (the project only: R-CH11) or exit 2 (R-CH8), before any request |
	## | 3 | `platform!`, `Nightlies.list_channel!` (direct, the `source` of the table: R-CH16). `Toolchain.range_pick` over `>=<held>` with the switch and `min-release-age`. No build, or the build is not later than `held` (`Channel.pin_move`): `Newest(held)`, nothing else is done |
	## | 4 | The offer of the new build, the installed list, `install_all!` (the consent, the download), then `Ladder.use!` for every member: the baseline check on `held`, the candidate check and the build on the new build (R-U3, R-H6: a new error is exit 11 and nothing is written) |
	## | 5 | Under no lock (R-CC7): `write!` of the root `talon.toml` with `Channel.use_edit`. A dry run writes nothing |
	##
	## Slice 301 (R-CH6, R-CH14, R-CH15, Design Q708): `held` is `Key(<id>)` for the key of `talon.toml`, or `Header(<tag>)` for a fork pin of the header (`Base.header_pin` maps it to its build, before any request).
	## When every member is an app and the channel is header-pinnable, the pin goes in the header as tag text: the members get the edit `Pin(<tag>)` in the check, the key goes from `talon.toml`.
	## With no newer build, an old key still moves to the header, with no check (`Newest` with the lines of the move). `lines` are the output lines of a header move (no last `the roc pin is now` line).
	##
	## Slice 302 (R-PH8, R-CH15, Design Q709 rulings Q1 and Q3): `Path(<id>)` is a project with no pin whose compiler is the `roc` on `PATH`, a channel build (`compiler`: the answer of `Install.compiler!` that the caller
	## already has). When the members have a pin, or ranks 4 to 6 select another compiler (`ResolveSelect.peek!`), the result is `NotPath` and the caller goes the nightly way. The move writes what `Channel.path_pin` says:
	## the tag text in the header of an app, else the key of `talon.toml`. With no newer build the result is `Kept` (`nothing to change`), and nothing is written.
	## Slice 308 (Design Q718, D4): a move of `upgrade_user!`. `files` are the files that the run wrote, in the order of the write, each with its previous pin text (a header: the old header pin; `talon.toml`: the old key). `planned` are the new texts of the files
	## Slice 308 (D5, all or nothing): with `planned` the run writes nothing. `pending` has the reads and the new texts of the files that it would write (`RocUse.write_pending!` writes them later), and `files` names them.
	## The package part of `tln upgrade` reads the new texts in place of the files. With no `planned`: `pending` is empty.
	UserMove : { id : Str, old : Str, file : Str, written : Bool, files : List({ file : Str, previous : Try(Str, [NoPin]) }), pending : RocUse.Pending, probes : U64, downloads : U64, built : Bool, notes : List(Str), skipped : Try(Str, [None]), lines : Try(List(Str), [None]), added : Bool }

	## Slice 308 (D5): the reads and the new texts of the pin edits that `upgrade_user!` did not write (`edits!`).
	Pending : { files : List({ path : Str, read : Str, now : Str, spans_read : List(Str), spans_now : List(Str) }), edited : List({ path : Str, now : Str, new : Str }) }

	## Slice 308 (D5): the new texts of `pending` that change a file: the package part reads them in place of the files.
	pending_texts : RocUse.Pending -> List({ path : Str, content : Str })
	pending_texts = |pending| pending.edited.keep_if(|e| e.new != e.now).map(|e| { path: e.path, content: e.new })

	## Slice 308 (D5): after the package part, the write of the pending pin edits. A file that the package part wrote already has the pin (it read the new text), so only the files that are still as read are written
	## (`ResolveBase.write_checked!`, R-CC7). Gives the paths that it wrote.
	write_pending! : Fx, RocUse.Pending => Try(List(Str), Fail)
	write_pending! = |fx, pending| {
		changed = pending.edited.keep_if(|e| e.new != e.now)
		if (changed.is_empty()) return Ok([])
		paths = changed.map(|e| e.path)
		texts = fx.read_files!(paths)
		left = changed.map2(texts, |e, got| (e, got)).keep_if(|(e, got)| got == Ok(e.now)).map(|(e, _)| e)
		if (left.is_empty()) return Ok([])
		names = left.map(|e| e.path)
		ResolveBase.write_checked!(fx, { files: pending.files.keep_if(|f| names.contains(f.path)), edited: left })
	}

	upgrade_user! : Fx, Args, { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Project }, { held : [Key(Str), Header(Str), Path(Str, Try({ id : Str, path : Str }, [NoCompiler]))], dry_run : Bool, planned : Bool } => Try([NotPath, Newest(Str, { lines : List(Str), added : Bool, pending : RocUse.Pending, young : Try(Str, [None]) }), Kept({ note : Try(Str, [None]) }), Moved(RocUse.UserMove)], Fail)
	upgrade_user! = |fx, args, start, run| {
		toolchain = Compiler.toolchain_of(start.env)?
		compiler = match run.held {
			Path(_, known) => known
			_ => Install.compiler!(fx, start.roots, Ok(start.project), Bool.False)
		}
		path : Try(Str, [None])
		path = match run.held {
			Path(id, _) => Ok(id)
			_ => Err(None)
		}
		is_path = match path {
			Ok(_) => Bool.True
			Err(None) => Bool.False
		}
		flag = if (args.options.any(|(name, _)| name == "--allow-downloads")) Ok(Yes) else Err(NoFlag)
		mode = Mode.from_env({ env: Dict.from_list(start.env), json: args.json })
		auto = Consent.auto_install(start.env)
		request = request_of(args, start, { compiler, toolchain, flag, mode, auto })
		loaded = ResolveLoad.load!(fx, request)?
		match path {
			Ok(id) => {
				pinned = loaded.members.any(|m| m.locked.roc.is_ok())
				if pinned or ResolveSelect.peek!(fx, request, loaded) != Ok(id) {
					return Ok(NotPath)
				}
			}
			Err(None) => {}
		}
		# Slice 301: the fork pins of the headers (the installed list is read first only when a member has one).
		forked = loaded.members.any(
			|m| match m.locked.roc {
				Ok(pin) => Channel.fork_name(pin).is_ok()
				Err(NoPin) => Bool.False
			},
		)
		known = if (forked) Launch.toolchains_all!(fx, start.roots) else []
		pins = header_pins(loaded, known.concat(compiler.map_ok(|found| [found.id]) ?? []))?
		held = match run.held {
			Key(id) => id
			Header(tag) => tag
			Path(id, _) => id
		}
		table = match user_table(loaded, held, Err(None))? {
			Ok(found) => found
			Err(NotUser) => return Err(Fail.new(Internal, "${held} is not a user-channel build"))
		}
		how = match path {
			Ok(id) => {
				apps = !loaded.members.is_empty() and loaded.members.all(|m| m.locked.kind == App)
				match Channel.path_pin({ id, config: loaded.config.channels, project: project_tables(loaded), kind: if (apps) App else Package }) {
					Header(_) => Header(table, Err(None))
					_ => User(table, Err(None))
				}
			}
			Err(None) => how_of(loaded, { id: held, user: Ok(table), old: pins.channel })
		}
		header = match how {
			Header(_, _) => Bool.True
			_ => Bool.False
		}
		# Slice 305 (Design Q712 (A)): the tag text of a build is its id.
		tag_of = |id| id
		root = toml_path(request.project, loaded)
		# Slice 308 (D6): a header pin with a `>=<user id>` range in `talon.toml`: the header moves, the range stays.
		keeps_range = match run.held {
			Header(_) => match Channel.pin_text(ResolveBase.loaded_text(loaded, root)) {
				Ok(value) => match Channel.user_range(value) {
					Ok(AtLeast(_)) => Bool.True
					_ => Bool.False
				}
				Err(_) => Bool.False
			}
			_ => Bool.False
		}
		plan_for = |id| if (keeps_range) Err(Same) else toml_plan(loaded, { path: root, id, how })
		no_pending = { files: [], edited: [] }
		pending_of! = |id, edits, toml| if (run.dry_run and run.planned) edits!(fx, loaded, { id, rows: edits, toml }) else Ok(no_pending)
		rows_for = |id| loaded.members.map(
			|m| {
				file: m.file,
				baseline: held,
				previous: if (header) m.locked.roc else Err(NoPin),
				op: if (header and m.locked.roc != Ok(tag_of(id))) Ok(Pin(tag_of(id))) else Err(Same),
			},
		)
		# Slice 301 (Design Q708): no newer build. A header move of an old key still happens, with no check.
		newest! = |young| {
			if is_path {
				return Ok(Kept({ note: Err(None) }))
			}
			if !header {
				return Ok(Newest(held, { lines: [], added: Bool.False, pending: no_pending, young }))
			}
			toml = plan_for(held)
			edits = rows_for(held).keep_if(|r| r.op.is_ok())
			if toml.is_err() and edits.is_empty() {
				return Ok(Newest(tag_of(held), { lines: [], added: Bool.False, pending: no_pending, young }))
			}
			written = if (run.dry_run) [] else write!(fx, loaded, { id: held, rows: edits, toml })?
			pending = pending_of!(held, edits, toml)?
			report = header_lines(loaded, { tag: tag_of(held), root, toml, rows: edits, written })
			Ok(Newest(tag_of(held), { lines: report.lines, added: report.added, pending, young }))
		}
		settings = ResolveBase.settings_of(request, loaded)
		system = Toolchain.host(fx.platform!())?
		listed = Nightlies.list_channel!(fx, { net: start.net, roots: start.roots, now: start.real, offline: args.offline, host: system, channel: RocInstall.first_of_key(loaded.config.channels, table) })?
		if (listed.source == Missing) return Err(Toolchain.offline_no_list({}))
		times = listed.releases.map(|r| { id: r.id, published_at: r.published_at })
		# Slice 309 (R-CH15, R-CH8, R-C7): a pin that is newer than the newest build that `min-release-age` admits, while a young build hides a newer one: the pin stays, with the line of `ManageUpdate.young_line`.
		admitted = RocInstall.channel_domain({ releases: listed.releases, now: start.now, min_age: settings.min_age, nightly: settings.nightly, exclude: settings.exclude, table }).auto
		young_now = ManageUpdate.young_pin({ held, allowed: admitted, times, now: start.now, min_age: settings.min_age })
		picked = Toolchain.range_pick({ releases: listed.releases, req: AtLeast(held), now: start.now, min_age: settings.min_age, snapshot: Err(None), nightly: settings.nightly, exclude: settings.exclude })
		_ = match picked {
			Ok(id) => id
			Err(NoneKnown) => if settings.nightly {
				return newest!(young_now)
			} else {
				return Err(Fail.new(NoTuple, "no build of channel ${table.name} is allowed, and nightly is false (set by ${Pin.source_text(settings.nightly_from)})"))
			}
		}
		# R-SP12 (slice 243, user decision of 2026-11-12): the candidates are the builds of the channel later than `held` that the switch and `min-release-age` allow (`>=<held>`), newest first, at most `max_toolchains` of them.
		# The first one that passes the check loop is the answer. A build that fails with a new error (kind `AppError`) is dropped and the next one is tried; any other failure stops the command.
		allowed = Toolchain.range_allowed({ releases: listed.releases, req: AtLeast(held), now: start.now, min_age: settings.min_age, snapshot: Err(None), nightly: settings.nightly, exclude: settings.exclude }).map(|r| r.id)
		later = allowed.keep_if(|each| Channel.user_order(each, held, times) == Ok(After))
		by_newest = later.sort_with(
			|a, b| match Channel.user_order(a, b, times) {
				Ok(After) => Before
				Ok(Before) => After
				_ => Same
			},
		)
		candidates = by_newest.take_first(try_limit)
		if (candidates.is_empty()) return newest!(young_now)
		installed = Launch.toolchains_all!(fx, start.roots)
		ctx = { env: start.env, mode, offline: args.offline, auto, flag, yes: args.yes, quiet: args.quiet, installed, path_roc: compiler, registry: First(args.registry) }
		var $won = no_win
		var $why = no_why
		var $downloads = 0
		var $probes = 0
		for id in candidates {
			rows = rows_for(id)
			members = rows.map(|r| use_member(loaded, r))
			offer = RocInstall.offer_noted!(fx, { id, env: start.env, offline: args.offline, registry: First(args.registry), wait: RocInstall.wait_of(args) })?.offer
			installs = install_all!(fx, args, ctx, { target: offer, id, rows, picked: Err(None) })?
			$downloads = $downloads + installs.installed
			match Ladder.use!(fx, { roots: start.roots, now: start.now, path_roc: compiler, held: id, members, owners: [], downloads: { ..ResolveBase.ladder_downloads_in(request, loaded), look: installs.look }, cwd: request.?cwd ?? "", probe: { max: 100, timeout: 30, slots: 12, max_toolchains: 10 } }) {
				Ok(ran) => {
					$probes = $probes + members.fold(0, |total, m| total + if (m.kind == App) 3 else 2)
					$won = Ok({ id, notes: ran.notes })
					break
				}
				Err(fail) => if fail.kind.code() == 11 {
					$probes = $probes + members.len() * 2
					# The note comes at once, before the ladder lines of the next candidate (the order of ur4-candidate).
					fx.out!("note: roc ${id} is not used: ${fail.message}\n")
					if $why.is_err() {
						$why = Ok({ id, message: fail.message })
					}
				} else {
					return Err(fail)
				}
			}
		}
		chosen = match $won {
			Ok(found) => found
			Err(None) => {
				return Ok(Kept({ note: Err(None) }))
			}
		}
		toml = plan_for(chosen.id)
		edits = rows_for(chosen.id).keep_if(|r| r.op.is_ok())
		if toml.is_err() and edits.is_empty() {
			return Ok(Newest(tag_of(held), { lines: [], added: Bool.False, pending: no_pending, young: Err(None) }))
		}
		written = if (run.dry_run) [] else write!(fx, loaded, { id: chosen.id, rows: edits, toml })?
		pending = pending_of!(chosen.id, edits, toml)?
		# Slice 308 (D4, D5): the files of the write, or of the pending write.
		named = if (written.is_empty()) RocUse.pending_texts(pending).map(|p| p.path) else written
		old_key = match toml {
			Ok(plan) => plan.old ?? ""
			Err(Same) => ""
		}
		files = named.map(
			|done| if done == root {
				{ file: done, previous: Ok(old_key) }
			} else {
				{ file: done, previous: edits.find_first(|r| r.file == done).map_ok(|r| r.previous) ?? Err(NoPin) }
			},
		)
		members = rows_for(chosen.id).map(|r| use_member(loaded, r))
		report = if (header or is_path) Ok(header_lines(loaded, { tag: tag_of(chosen.id), root, toml, rows: edits, written })) else Err(None)
		Ok(
			Moved({
				id: tag_of(chosen.id),
				old: old_key,
				file: root,
				written: !written.is_empty(),
				files,
				pending,
				probes: $probes,
				downloads: $downloads,
				built: members.any(|m| m.kind == App),
				notes: chosen.notes,
				skipped: Err(None),
				lines: match report {
					Ok(r) => Ok(r.lines)
					Err(None) => Err(None)
				},
				added: match report {
					Ok(r) => r.added
					Err(None) => Bool.False
				},
			}),
		)
	}
}

# Slice 301 (R-CH14, R-CH15, TW24): the lines of a header move of `upgrade roc`: the lines of `roc use` (`ManageUse.use_toml_report` with the tag text, `with_header_lines`) without the last line. A dry run writes nothing,
# so the lines name the files that the run would write. `added` is true when a member got the header `app [main!] {}` (R-PD19).
header_lines : ResolveBase.Loaded, { tag : Str, root : Str, toml : Try(TomlPlan, [Same]), rows : List(ManageUse.UseRow), written : List(Str) } -> { lines : List(Str), added : Bool }
header_lines = |loaded, run| {
	files = run.rows.map(|r| { file: r.file, previous: r.previous })
	lines = match run.toml {
		Ok(plan) => ManageUse.use_toml_report({ id: run.tag, user: is_user(plan.how), toml: { file: run.root, old: plan.old, added: plan.added, removed: plan.removed }, files })
		Err(Same) => ManageUse.use_report({ id: run.tag, files })
	}
	headers = run.rows.keep_if(|r| Locked.adds_header({ text: ResolveBase.loaded_text(loaded, r.file), ops: ops_of(r) })).map(|r| r.file)
	{ lines: ManageUse.with_header_lines(lines.drop_last(1), headers), added: !headers.is_empty() }
}

Offered : RocInstall.Offer

# What the output needs. `written` has the files in the order of the write.
Done : { id : Str, written : List({ file : Str, previous : Try(Str, [NoPin]) }), toml : Try({ file : Str, old : Try(Str, [NoPin]), added : Try(Str, [None]), removed : Try(Str, [None]), user : Bool }, [None]), probes : U64, downloads : U64, built : Bool, notes : List(Str), toolchain : Try(Str, [Unset]), headers : List(Str) }

# The facts that steps 7 and 8 share.
Context : { env : List((Str, Str)), mode : Mode, offline : Bool, auto : [Ask, Yes, No], flag : Try(Answer, [NoFlag]), yes : Bool, quiet : Bool, installed : List(Str), path_roc : Try({ id : Str, path : Str }, [NoCompiler]), registry : [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))] }

# Steps 2 to 10.
flow! : Fx, Args, Str => Try(Done, Fail)
flow! = |fx, args, text| {
	start = Install.begin!(fx, args)?
	Known.record!(fx, { roots: start.roots, files: Install.canonical_files!(fx, start.project), now: start.now })?
	toolchain = Compiler.toolchain_of(start.env)?
	compiler = Install.compiler!(fx, start.roots, Ok(start.project), Bool.False)
	flag = if (args.options.any(|(name, _)| name == "--allow-downloads")) Ok(Yes) else Err(NoFlag)
	mode = Mode.from_env({ env: Dict.from_list(start.env), json: args.json })
	auto = Consent.auto_install(start.env)
	request = request_of(args, start, { compiler, toolchain, flag, mode, auto })
	loaded = ResolveLoad.load!(fx, request)?
	# Slice 243 (R-CH14, R-CH8, Design Q619 C1, C4): the id of a user build that the operand names in full: the table and the range come before any list.
	# Slice 302 (R-PH8, R-SO10, Design Q709 ruling Q2): the build that the `roc` on `PATH` is counts as installed, and a table of the project only is enough for it (no list, no download).
	path_build = match compiler {
		Ok(found) if Channel.user_parts(found.id).is_ok() => Ok(found.id)
		_ => Err(None)
	}
	if Channel.user_parts(text).is_ok() {
		_ = user_table(loaded, text, path_build)?
		Pin.use_gate({ id: text, req: loaded.intent.toolchain.roc, req_text: loaded.intent.toolchain.roc_text, nightly: ResolveBase.settings_of(request, loaded).nightly, source: ResolveBase.settings_of(request, loaded).nightly_from, times: [] })?
	}
	fallback = fallback!(fx, request, loaded)?
	installed = Launch.toolchains_all!(fx, start.roots)
	pickable = match path_build {
		Ok(found) if !installed.contains(found) => installed.append(found)
		_ => installed
	}
	noted = named!(fx, { text, installed: pickable, env: start.env, offline: args.offline, flag: args.registry, wait: RocInstall.wait_of(args) })?
	target = noted.offer
	# Slice 206g (R-IX4): the new compiler read the compiler list when it is a download or a step; the baselines then read the kept rows.
	listed = match target {
		Download(_) => Bool.True
		Present(_) => text.starts_with("@")
	}
	id = match target {
		Present({ id: found }) => found
		Download(offer) => offer.id
	}
	ManageUse.use_pinnable(id)?
	user = user_table(loaded, id, path_build)?
	gate!(fx, request, loaded, { target, id, installed })?
	# Slice 301 (R-CH6, R-CH14, Design Q708): the fork pins of the headers map to the builds of their channels (the baselines), and an app pins a header-pinnable channel in its header with the tag text.
	# Slice 302 (Design Q711): the `PATH` build counts as installed for the trust of a header pin.
	pins = header_pins(loaded, installed.concat(compiler.map_ok(|found| [found.id]) ?? []))?
	how = how_of(loaded, { id, user, old: pins.channel })
	# Slice 305 (Design Q712 (A)): the header pin of a build is its id.
	shown_id = id
	header = match how {
		Header(_, _) => Bool.True
		_ => Bool.False
	}
	planned = ManageUse.use_plan({ id: shown_id, members: loaded.members.map(|m| { file: m.file, pin: m.locked.roc }), fallback: fallback.id, header })?
	rows = planned
	# Slice 243 (R-CH14): the root `talon.toml` of the run: a user build goes in; a nightly takes a user pin out.
	root = toml_path(request.project, loaded)
	toml = toml_plan(loaded, { path: root, id, how })
	# A user build is a change for every member (the compiler of the project changes), a nightly only for a member with an edit.
	changes = if (user.is_ok()) rows else rows.keep_if(|r| r.op.is_ok())
	if rows.keep_if(|r| r.op.is_ok()).is_empty() and toml.is_err() {
		return Ok({ id: shown_id, written: [], toml: Err(None), probes: 0, downloads: 0, built: Bool.False, notes: [], toolchain, headers: [] })
	}
	# R-C16 (slice 084): `roc use` writes a pin, so a young compiler that only a pattern kept is a new choice, also when it is installed. A pin that equals it changes nothing (the return above): no note.
	# Slice 328 (R-U1, R-C7, Design Q733): an exact id that is installed is a compiler that the user names. When it is younger than `min-release-age`, the compiler note of R-C7.
	note = match target {
		Present({ id: found }) if found == text and noted.note == Err(None) => exact_note!(fx, { roots: start.roots, now: start.now, settings: ResolveBase.settings_of(request, loaded), channels: loaded.config.channels, id: found })
		_ => noted.note
	}
	RocInstall.print_note!(fx, args.quiet, note)
	ctx = { env: start.env, mode, offline: args.offline, auto, flag, yes: args.yes, quiet: args.quiet, installed, path_roc: compiler, registry: if (listed) Later(args.registry) else First(args.registry) }
	installs = install_all!(fx, args, ctx, { target, id, rows: changes, picked: fallback.picked })?
	members = changes.map(|r| use_member(loaded, r))
	ran = Ladder.use!(fx, { roots: start.roots, now: start.now, path_roc: compiler, held: id, members, owners: [], downloads: { ..ResolveBase.ladder_downloads_in(request, loaded), look: installs.look }, cwd: request.?cwd ?? "", probe: { max: 100, timeout: 30, slots: 12, max_toolchains: 10 } })?
	written = write!(fx, loaded, { id, rows: changes, toml })?
	moved = written.keep_if(|file| file != root)
	Ok({
		id: shown_id,
		written: moved.map(|file| { file, previous: changes.find_first(|r| r.file == file).map_ok(|r| r.previous) ?? Err(NoPin) }),
		toml: match toml {
			Ok(plan) if written.contains(root) => Ok({ file: root, old: plan.old, added: plan.added, removed: plan.removed, user: is_user(how) })
			_ => Err(None)
		},
		probes: members.fold(0, |total, m| total + if (m.kind == App) 3 else 2),
		downloads: installs.installed,
		built: members.any(|m| m.kind == App),
		notes: ran.notes,
		toolchain,
		# Slice 299 (R-PD19): the members that got the header `app [main!] {}`. A user-channel build in `talon.toml` writes no header entry, so it adds no header (R-CH14); a header pin does (slice 301).
		headers: moved.keep_if(|file| changes.any(|r| r.file == file and Locked.adds_header({ text: ResolveBase.loaded_text(loaded, file), ops: ops_of(r) }))),
	})
}

# Slice 328 (R-U1, R-C7, R-C15, Design Q733): the note of an installed compiler that the user names by its exact id, when `min-release-age` would hide it: `<id> was released <n> ago, less than min-release-age (<m>) ago. It is used because the version is named.`
# The time is the `published_at` of its `.talon.json` (one `read_files!`). An id with a date part (a nightly, a build of a user channel such as `nightly-reify-<date>-<sha>` or `reify-<date>-<sha>`) whose date is older than `min-release-age` and 2 days is old enough with no read. `min-release-age` 0: no read.
exact_note! : Fx, { roots : Roots, now : U64, settings : ResolveBase.Settings, channels : List(Channel.Entry), id : Str } => Try(Str, [None])
exact_note! = |fx, run| {
	min_age = run.settings.min_age
	parts = run.id.split_on("-")
	at = parts.find_first_index(|p| p.to_utf8().len() == 4 and p.to_utf8().all(|c| c >= '0' and c <= '9')) ?? parts.len()
	day = Clock.parse_utc("${Str.join_with(parts.drop_first(at).take_first(3), "-")}T00:00:00Z")
	maybe = match day {
		Ok(start) => start + min_age + 172800 > run.now
		Err(_) => Bool.True
	}
	if min_age == 0 or !maybe {
		Err(None)
	} else {
		match Base.times!(fx, run.roots, [run.id]).first() {
			Ok(t) => {
				name = Age.compiler_name_in({ tables: run.channels, recorded: Err(None) }, run.id)
				if Age.hides({ now: run.now, min_age, published_at: t.published_at, exclude: run.settings.exclude, name }) {
					Ok(Age.named_text({ id: run.id, version: "", now: run.now, min_age, published_at: t.published_at }))
				} else {
					Err(None)
				}
			}
			Err(_) => Err(None)
		}
	}
}

# Slice 243 (R-CH14, R-CH8, R-CH11, Design Q619 C4): the table of the channel of a user build. `Err(NotUser)` for any other id. A table of `config.toml` is the answer; a table of the project only is exit 19 (R-CH11); no table is exit 2.
# Slice 302 (R-PH8, Design Q709 ruling Q2): `path` is the build that the `roc` on `PATH` is. For that id a table of the project only is the answer: no list and no download is needed.
user_table : ResolveBase.Loaded, Str, Try(Str, [None]) -> Try(Try(Channel.Entry, [NotUser]), Fail)
# Slice 305 (Design Q712 (A), (B)): the table of the tag-prefix of the id. When `config.toml` has it, the project table of that tag-prefix is the answer (its name is the name in that project), else the table of `config.toml`.
user_table = |loaded, id, path| match Channel.user_parts(id) {
	Err(_) => Ok(Err(NotUser))
	Ok(parts) => {
		project = project_tables(loaded)
		match Channel.table_by_prefix({ prefix: parts.prefix, config: loaded.config.channels, project }) {
			Config(t) => Ok(Ok(project.find_first(|p| p.tag_prefix == parts.prefix) ?? t))
			Project(t) if path == Ok(id) => Ok(Ok(t))
			Project(t) => {
				said = Channel.trust_text(t)
				Err(Fail.new(Input, "${said.message}\n${said.hint}"))
			}
			Neither => Err(Fail.new(Usage, Channel.unknown_id_text(id, parts.prefix)))
		}
	}
}

# The root `talon.toml`: the workspace root, else the directory of the first member.
toml_path : Project, ResolveBase.Loaded -> Str
toml_path = |project, loaded| {
	root = match project.workspace {
		Ok(ws) => ws.root
		Err(Standalone) => loaded.members.first().map_ok(|m| Text.dir_of(m.file)) ?? ""
	}
	Text.join(root, "talon.toml")
}

# Slice 243 (R-CH14): the edit of the root `talon.toml`. `Err(Same)`: no edit. A user build sets `[toolchain] roc = "=<id>"` (and the table); a nightly takes out a pin of a user build.
# `old` is the text of `[toolchain] roc` before when the edit removes or replaces it, `added` and `removed` are the channel tables that the edit adds and removes (for the output).
# Slice 301 (R-CH14, Design Q708): `how` is the kind of the edit. `User(table, old)`: the pin goes in `talon.toml`. `Header(table, old)`: the pin goes in the header, the key goes, the table goes in. `Back(old)`: a nightly.
# `old` is the channel of the old header pin, whose table goes when the pin leaves that channel.
How : [User(Channel.Entry, Try(Str, [None])), Header(Channel.Entry, Try(Str, [None])), Back(Try(Str, [None]))]

TomlPlan : { old : Try(Str, [NoPin]), added : Try(Str, [None]), removed : Try(Str, [None]), how : How, path : Str }

is_user : How -> Bool
is_user = |how| match how {
	User(_, _) => Bool.True
	_ => Bool.False
}

toml_plan : ResolveBase.Loaded, { path : Str, id : Str, how : How } -> Try(TomlPlan, [Same])
toml_plan = |loaded, run| {
	text = ResolveBase.loaded_text(loaded, run.path)
	key = Channel.pin_text(text).map_err(|None| NoPin)
	rows = match Toml.parse(text) {
		Ok(doc) => Channel.read(doc, text).tables
		Err(_) => []
	}
	tables = rows.map(|t| t.name)
	# Slice 305: the channel of the key is the table of the tag-prefix of its id.
	key_channel = match key {
		Ok(value) => match Channel.user_range(value) {
			Ok(Exactly(bound)) | Ok(AtLeast(bound)) => match Channel.prefix_of(bound) {
				Ok(prefix) => rows.find_first(|t| t.tag_prefix == Ok(prefix)).map_ok(|t| t.name).map_err(|_| None)
				Err(_) => Err(None)
			}
			Err(_) => Err(None)
		}
		Err(_) => Err(None)
	}
	has_table = |table| tables.contains(table.name) or rows.any(|t| t.tag_prefix == Ok(table.tag_prefix))
	user_key = match key {
		Ok(value) if Channel.user_range(value).is_ok() => Ok(value)
		_ => Err(NoPin)
	}
	gone = |keep| [key_channel, old_of(run.how)].keep_oks(|name| name).keep_if(|name| tables.contains(name) and Ok(name) != keep).first().map_err(|_| None)
	match toml_edit({ path: run.path, text, id: run.id, how: run.how }) {
		Ok(new) if new != text => match run.how {
			User(table, _) => Ok({ old: key, added: if (has_table(table)) Err(None) else Ok(table.name), removed: gone(Ok(table.name)), how: run.how, path: run.path })
			Header(table, _) => Ok({ old: user_key, added: if (has_table(table)) Err(None) else Ok(table.name), removed: gone(Ok(table.name)), how: run.how, path: run.path })
			Back(_) => Ok({ old: user_key, added: Err(None), removed: gone(Err(None)), how: run.how, path: run.path })
		}
		_ => Err(Same)
	}
}

# Slice 301: the channel of the old header pin of an edit.
old_of : How -> Try(Str, [None])
old_of = |how| match how {
	User(_, old) => old
	Header(_, old) => old
	Back(old) => old
}

# Slice 301 (R-CH14, Design Q708): the new text of the root `talon.toml` for `how`. A user build in `talon.toml` also drops the table of the channel of an old header pin that it leaves.
toml_edit : { path : Str, text : Str, id : Str, how : How } -> Try(Str, Fail)
toml_edit = |run| match run.how {
	User(table, old) => {
		edited = Channel.use_edit({ path: run.path, text: run.text, id: run.id, table })?
		match old {
			Ok(name) if name != table.name => Ok(Channel.drop_table(edited, name))
			_ => Ok(edited)
		}
	}
	Header(table, old) => Channel.header_use_edit({ path: run.path, text: run.text, table, old })
	Back(old) => match Channel.header_unuse_edit({ path: run.path, text: run.text, old })? {
		Set(new) => Ok(new)
		Same => Ok(run.text)
	}
}

# Slice 301 (R-CH6, R-CH14): the kind of the edit of `roc use`. A build of a header-pinnable channel goes in the header when every member is an app (or a default app, R-PD18); a package or a platform keeps the pin in `talon.toml`.
how_of : ResolveBase.Loaded, { id : Str, user : Try(Channel.Entry, [NotUser]), old : Try(Str, [None]) } -> How
how_of = |loaded, run| match run.user {
	Ok(table) => {
		apps = !loaded.members.is_empty() and loaded.members.all(|m| m.locked.kind == App)
		if (apps and Channel.header_tag({ id: run.id, table }).is_ok()) Header(table, run.old) else User(table, run.old)
	}
	Err(NotUser) => Back(run.old)
}

# Slice 301 (R-CH6, R-CH11, R-CH8): the fork pins of the headers of the members. `pairs` are the pin texts with their build ids (`pin_build`); `channel` is the channel of the first fork pin.
# A pin with no table, or of 2 tables of `config.toml`, is exit 2; a build that is not installed with its table only in the project is exit 19 (`Base.header_pin`).
header_pins : ResolveBase.Loaded, List(Str) -> Try({ pairs : List((Str, Str)), channel : Try(Str, [None]) }, Fail)
header_pins = |loaded, installed| {
	project = project_tables(loaded)
	found = loaded.members.map_try(
		|m| match m.locked.roc {
			Ok(tag) => {
				done = Base.header_pin({ pin: Ok(tag), file: m.file, config: loaded.config.channels, project, installed })?
				# Slice 305 (Design Q712 (A)): the build id of a fork pin is its tag.
				match done.pin {
					Ok(id) if Channel.fork_name(tag).is_ok() => Ok(Ok((tag, id)))
					_ => Ok(Err(None))
				}
			}
			Err(NoPin) => Ok(Err(None))
		},
	)?
	pairs = found.keep_oks(|pair| pair)
	channel = match pairs.first() {
		Ok((tag, _)) => match Channel.header_channel({ tag, config: loaded.config.channels, project }) {
			Found(f) => Ok(f.table.name)
			_ => Err(None)
		}
		Err(_) => Err(None)
	}
	Ok({ pairs, channel })
}

# Slice 301: the channel tables of the root `talon.toml` that `load!` read.
project_tables : ResolveBase.Loaded -> List(Channel.Entry)
project_tables = |loaded| loaded.tomls.join_map(
	|t| match Toml.parse(t.text) {
		Ok(doc) => Channel.entries(Channel.read(doc, t.text).tables)
		Err(_) => []
	},
)

# The `ResolveBase.Request` that `load!`, `select!` and `ladder_downloads` read.
request_of : Args, { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, cwd : Str, project : Project }, { compiler : Try({ id : Str, path : Str }, [NoCompiler]), toolchain : Try(Str, [Unset]), flag : Try(Answer, [NoFlag]), mode : Mode, auto : [Ask, Yes, No] } -> ResolveBase.Request
request_of = |args, start, facts| {
	command: Update,
	names: [],
	fixed: [],
	frozen: Bool.False,
	no_check: Bool.False,
	project: start.project,
	roots: start.roots,
	net: start.net,
	now: start.now,
	real: start.real,
	cwd: start.cwd,
	offline: args.offline,
	strategy: Err(Unset),
	nightly: Common.nightly_of(start.env),
	compiler: facts.compiler,
	selected: "",
	none: Stop,
	index: Direct,
	registry: Off,
	toolchain: facts.toolchain,
	snapshot: Err(Unset),
	dry_run: Bool.False,
	add: { as_platform: Bool.False, as_alias: Err(Unset), no_pin: Bool.False },
	prompt: { mode: facts.mode, yes: args.yes, quiet: args.quiet, rename_keys: Err(NoFlag), allow_moves: Err(NoFlag) },
	wait: WaitFlow.wait_of(args),
	downloads: { auto: facts.auto, allow: facts.flag, probe: Err(NoFlag), env: start.env },
	probe: { no_probe: Bool.False, slots: Err(Unset) },
}

# Step 3, R-BL1, R-SO14: the compiler of a member with no pin: `ROC_TOOLCHAIN`, else rank 4 to 7 (`select!` looks at the members with no pin only, R-SO6). Slice 072e (R-SO14, R-SO23, R-U3): when no rank gives a compiler,
# Talon picks one as an id (`HeldRoc.picked!`, no download). `picked` is that id. It is a baseline that is not installed, so it is in the one prompt of step 7 and it becomes the default after its download.
fallback! : Fx, ResolveBase.Request, ResolveBase.Loaded => Try({ id : Try(Str, [NoCompiler]), picked : Try(Str, [None]) }, Fail)
fallback! = |fx, request, loaded| {
	unpinned = loaded.members.keep_if(|m| m.locked.roc.is_err())
	if unpinned.is_empty() {
		Ok({ id: Err(NoCompiler), picked: Err(None) })
	} else {
		match request.toolchain {
			Ok(id) => Ok({ id: Ok(id), picked: Err(None) })
			Err(Unset) => {
				members = { ..loaded, members: unpinned }
				match ResolveSelect.select!(fx, request, members)?.selected.id {
					Ok(id) => Ok({ id: Ok(id), picked: Err(None) })
					Err(NoCompiler) => {
						id = HeldRoc.picked!(fx, request, members)?
						Ok({ id: Ok(id), picked: Ok(id) })
					}
				}
			}
		}
	}
}

# Step 4, R-U2: the operand names an installed compiler (a unique prefix is expanded), else the compiler of `roc install` (`@latest`, a step, a new id).
# R-C16: `note` is the note of `RocInstall.offer_noted!` (a step or `@latest` only).
named! : Fx, { text : Str, installed : List(Str), env : List((Str, Str)), offline : Bool, flag : Try(Str, [Unset]), wait : { quiet : Bool, json : Bool, bird : Bool } } => Try({ offer : Offered, note : Try(Str, [None]) }, Fail)
named! = |fx, run| {
	if run.text.starts_with("@") {
		RocInstall.offer_noted!(fx, { id: run.text, env: run.env, offline: run.offline, registry: First(run.flag), wait: run.wait })
	} else {
		match Nightlies.pick({ text: run.text, named: run.installed, auto: run.installed, base: Err(None) }) {
			Ok(id) => Ok({ offer: Present({ id: id }), note: Err(None) })
			Err(NoMatch(_)) => RocInstall.offer_noted!(fx, { id: run.text, env: run.env, offline: run.offline, registry: First(run.flag), wait: run.wait })
			Err(error) => Err(Nightlies.failure(error))
		}
	}
}

# Step 5, R-U5, R-NS1: the switch and the range. The order of nightlies is by `published_at`: the installed ones (`.talon.json`, only with a range) and the new one (the list).
gate! : Fx, ResolveBase.Request, ResolveBase.Loaded, { target : Offered, id : Str, installed : List(Str) } => Try({}, Fail)
gate! = |fx, request, loaded, run| {
	toolchain = loaded.intent.toolchain
	settings = ResolveBase.settings_of(request, loaded)
	known = if (toolchain.roc.is_ok() and !run.installed.is_empty()) Base.times!(fx, request.roots, run.installed) else []
	times = match run.target {
		Download(offer) => known.append({ id: offer.id, published_at: offer.ctx.published_at })
		Present(_) => known
	}
	Pin.use_gate({ id: run.id, req: toolchain.roc, req_text: toolchain.roc_text, nightly: settings.nightly, source: settings.nightly_from, times })
}

# The member of the ladder for one row of the plan (the text that the first read gave).
use_member : ResolveBase.Loaded, ManageUse.UseRow -> Ladder.UseMember
use_member = |loaded, row| {
	kind = match loaded.members.find_first(|m| m.file == row.file) {
		Ok(m) => m.locked.kind
		Err(_) => App
	}
	{ file: row.file, kind, text: ResolveBase.loaded_text(loaded, row.file), ops: ops_of(row), baseline: row.baseline }
}

# The header edit of a row: its op, or none for a member that the plan leaves as it is.
ops_of : ManageUse.UseRow -> List(Locked.Op)
ops_of = |row| match row.op {
	Ok(op) => [op]
	Err(Same) => []
}

# Steps 7 and 8: the downloads, then the installs, the new compiler first. It gives the number of compilers that this run installed.
# Slice 072e (R-U3, R-SO15): the pick (`run.picked`) is a baseline. It is first in the prompt and in the installs, and it becomes `default-roc` after its download.
install_all! : Fx, Args, Context, { target : Offered, id : Str, rows : List(ManageUse.UseRow), picked : Try(Str, [None]) } => Try({ installed : U64, look : [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })] }, Fail)
install_all! = |fx_in, args, ctx, run| {
	baselines = Roots.stop_try!(fx_in, ctx.env, missing_baselines(ctx, run))?
	# Slice 269b3 (B10, R-DL5, us1-use p28): a missing release baseline would cost one GitHub request by its tag (RQ9 (a)). `TALON_AUTO_INSTALL=no` with no flag refuses it before that request.
	match baselines.find_first(|id| PinOrder.is_stable(id)) {
		Ok(id) => match Consent.required_want({ id, auto: ctx.auto, mode: ctx.mode, yes: ctx.yes, flag: ctx.flag }) {
			AutoNo => return Err(Roots.stop!(fx_in, ctx.env, Consent.download_refused(id)))
			_ => {}
		}
		Err(_) => {}
	}
	var $offers = no_offers
	for id in baselines {
		match RocInstall.offer!(fx_in, { id, env: ctx.env, offline: ctx.offline, registry: ctx.registry })? {
			Download(offer) => {
				$offers = $offers.append(Download(offer))
			}
			Present(_) => {}
		}
	}
	is_pick = |offer| match offer {
		Download(d) => run.picked == Ok(d.id)
		Present(_) => Bool.False
	}
	picks = $offers.keep_if(is_pick)
	bases = picks.concat($offers.keep_if(|offer| !is_pick(offer)))
	new = match run.target {
		Download(offer) => [Download(offer)]
		Present(_) => []
	}
	given = picks.concat(new).concat(bases.drop_first(picks.len()))
	# Slice 294 (R-DA11, R-HF1): one look for all the downloads of the run: the look of the new compiler, else one `WaitFlow.look!`.
	# The look is not known yet (`Ask`): the consent or the first download asks the terminal, once (R-HF1).
	lazy = match run.target {
		Download(d) => d.ctx.look
		Present(_) => match given.keep_oks(
			|o| match o {
				Download(d) => Ok(d.ctx.progress)
				Present(_) => Err(None)
			},
		).first() {
			Ok(setting) => Ask(WaitFlow.facts(Ok(WaitFlow.wait_of(args)), setting, ctx.env))
			Err(_) => Off
		}
	}
	sum = DownloadAsk.totals(given)
	said = if $offers.is_empty() {
		match sum.ids {
			[id] => RocInstall.ask_download!(fx_in, args, ctx.env, { id, size: sum.size, look: lazy })?
			_ => { look: lazy, fx: fx_in }
		}
	} else {
		DownloadAsk.required!(fx_in, { env: ctx.env, auto: ctx.auto, mode: ctx.mode, yes: ctx.yes, quiet: ctx.quiet, flag: ctx.flag }, { all: given, first: DownloadAsk.totals(bases).ids.first() ?? "", look: lazy })?
	}
	seen = WaitFlow.resolve!(said.fx, if (sum.ids.is_empty()) Off else said.look)
	look = seen.look
	fx = seen.fx
	all = given.map(
		|o| match o {
			Download(d) => Download({ ..d, ctx: { ..d.ctx, look } })
			Present(p) => Present(p)
		},
	)
	var $installed = 0
	for offer in all {
		match offer {
			Download(d) => {
				done = RocInstall.install_offer!(fx, d)?
				if done.how == Installed {
					$installed = $installed + 1
				}
			}
			Present(_) => {}
		}
	}
	# Slice 294 (R-HF1): the look after the downloads goes to the ladder (`Unknown`: no download, so no terminal test).
	known = match look {
		Line(style) if !sum.ids.is_empty() => Line(style)
		Off if !sum.ids.is_empty() => Off
		_ => Unknown
	}
	Ok({ installed: $installed, look: known })
}

no_offers : List(Offered)
no_offers = []

# R-U3, R-BL1, R-DL2: the baseline compilers that are not installed, in member order with no repeat (the other tag form of one nightly counts as one). The new compiler is not one. A baseline with no source
# (`Pin.has_source`: a git, link or copy build; slice 269b3 B10: a release has one) is the failure of `Compiler.require` (R-NS2).
missing_baselines : Context, { target : Offered, id : Str, rows : List(ManageUse.UseRow), picked : Try(Str, [None]) } -> Try(List(Str), Fail)
missing_baselines = |ctx, run| {
	distinct = run.rows.map(|r| r.baseline).fold([], |found, id| if (found.any(|seen| Pin.same_id(seen, id))) found else found.append(id))
	missing = distinct.keep_if(|id| !Pin.same_id(id, run.id) and Compiler.find({ id, installed: ctx.installed, path: ctx.path_roc }).is_err())
	match missing.find_first(|id| !Pin.has_source(id)) {
		Ok(id) => Compiler.require({ id, installed: ctx.installed, path: ctx.path_roc }).map_ok(|_| missing)
		Err(_) => Ok(missing)
	}
}

# Step 10, R-CC7, R-WS13: no lock. Each changed header and the root `talon.toml` (slice 243) are read again, checked against the first read, and all of them are written with one `write_atomic!` call. It gives the files that were written.
write! : Fx, ResolveBase.Loaded, { id : Str, rows : List(ManageUse.UseRow), toml : Try(TomlPlan, [Same]) } => Try(List(Str), Fail)
write! = |fx, loaded, run| ResolveBase.write_checked!(fx, edits!(fx, loaded, run)?)

# The reads and the new texts of `write!`, with no write (slice 308: the planned texts of a dry run).
edits! : Fx, ResolveBase.Loaded, { id : Str, rows : List(ManageUse.UseRow), toml : Try(TomlPlan, [Same]) } => Try({ files : List({ path : Str, read : Str, now : Str, spans_read : List(Str), spans_now : List(Str) }), edited : List({ path : Str, now : Str, new : Str }) }, Fail)
edits! = |fx, loaded, run| {
	paths = run.rows.map(|r| r.file)
	toml_files = match run.toml {
		Ok(plan) => [plan.path]
		Err(Same) => []
	}
	var $files = no_files
	var $edited = no_edited
	for (path, result) in paths.concat(toml_files).map2(fx.read_files!(paths.concat(toml_files)), |path, result| (path, result)) {
		is_toml = toml_files.contains(path)
		now = match result {
			Ok(text) => text
			Err(NotFound) if is_toml => ""
			Err(_) => return Err(Fail.new(Environment, "cannot read ${path}"))
		}
		read = ResolveBase.loaded_text(loaded, path)
		if is_toml {
			plan = match run.toml {
				Ok(p) => p
				Err(Same) => return Err(Fail.new(Internal, "${path}: no edit"))
			}
			new = toml_edit({ path, text: now, id: run.id, how: plan.how })?
			$files = $files.append({ path, read, now, spans_read: Channel.use_spans(read), spans_now: Channel.use_spans(now) })
			$edited = $edited.append({ path, now, new })
		} else {
			ops = match run.rows.find_first(|r| r.file == path) {
				Ok(row) => ops_of(row)
				Err(_) => []
			}
			$files = $files.append({ path, read, now, spans_read: Locked.spans({ text: read, ops }), spans_now: Locked.spans({ text: now, ops }) })
			$edited = $edited.append({ path, now, new: Locked.edit({ path, text: now, ops })? })
		}
	}
	Ok({ files: $files, edited: $edited })
}

no_files : List({ path : Str, read : Str, now : Str, spans_read : List(Str), spans_now : List(Str) })
no_files = []

no_edited : List({ path : Str, now : Str, new : Str })
no_edited = []

# Step 11, R-OUT2, R-J3, R-U6: the lines of `ManageUse.use_report` and the note, or the envelope (the human text is on stderr with `--json`).
print! : Fx, Fx, Args, Done => {}
print! = |fx, shown, args, done| {
	lines = match done.toml {
		Ok(toml) => ManageUse.use_toml_report({ id: done.id, user: toml.user, toml: { file: toml.file, old: toml.old, added: toml.added, removed: toml.removed }, files: done.written })
		Err(None) => ManageUse.use_report({ id: done.id, files: done.written })
	}
	for line in ManageUse.with_header_lines(lines, done.headers) {
		shown.out!(line)
	}
	note = match done.toolchain {
		Ok(toolchain) if !done.written.is_empty() or done.toml.is_ok() => [ManageUse.use_note({ toolchain, id: done.id })]
		_ => []
	}
	for text in note {
		shown.out!("note: ${text}\n")
	}
	if args.json {
		listed = match done.toml {
			Ok(toml) => [{ file: toml.file, previous: toml.old }].concat(done.written)
			Err(None) => done.written
		}
		# Slice 302 (Design Q711, D5): `data.id` is the text written as the pin: the tag text in an app header, the id after `=` in a key of `talon.toml`.
		data = ManageUse.use_data_header({ id: done.id, files: listed, probes: done.probes, downloads: done.downloads, built: done.built, notes: done.notes.concat(note) }, !done.headers.is_empty())
		fx.out!(Out.json_ok({ command: args.typed, data }))
	}
}

# R-SP12 (slice 243): the most candidates that `upgrade roc` on a user pin tries (the `max_toolchains` of the probe settings, as the ladder run).
try_limit : U64
try_limit = 10

no_win : Try({ id : Str, notes : List(Str) }, [None])
no_win = Err(None)

no_why : Try({ id : Str, message : Str }, [None])
no_why = Err(None)
