import Args
import Bird
import Base
import Channel
import ClosureRequest
import Clock
import Common
import Compiler
import ConfigToml
import Consent
import Db
import Download
import Facts
import Fail
import Fx
import Github
import IndexQuery
import JsonDoc
import Item
import LogCheck
import Mode
import Net
import Nightlies
import NoTupleAge
import Out
import Pin
import PinOrder
import Project
import Prompt
import Registry
import RegistryToolchains
import Roots
import SafeRoc
import Temp
import Text
import Toolchain
import WaitFlow
import toml.Toml

## The command `tln roc install <id>` (also `tln roc i`, `tln roc add`: R-CM15, R-CM19, R-R8; slice 021). Direct style over `Fx` (TESTING.md 2.2 part C): `Toolchain` and `Nightlies` decide,
## this module orders the calls. `Run.run!` calls it for the command `["roc", "install"]`. The body is the work of the code agent. The calls, in order (the L2 case `roc/ri1-flow`
## and the L3 cases `compilers/ri1-install-flow`, `ri2-refusals` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Toolchain.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-CM15 |
## | 2 | `env_all!`, `Roots.from_env`, `Net.from_env`, `TALON_NOW` (`Clock.now`, one `clock!` call), `platform!`, `Toolchain.host`. `config.toml` is read with one `read_files!` call: `Intent.read_config` gives `min-release-age` (R-C7, default 2 days) and `nightly` (R-NS10). Slice 022: the switch is `Pin.switch` with `TALON_NIGHTLY` (`Common.nightly_of`, R-NS8), no `talon.toml` (R-PD16: no project), and the `nightly` of `config.toml`. | R-EV13, R-EV22, R-CV8, R-C7, R-NS3 |
## | 3 | One `list_dirs!` of `<cache>/toolchains` (a missing dir is empty). The text is an installed dir name (a full id): go to step 12 with `Present`, with no request. | R-CC4 step 1 |
## | 4 | `Nightlies.list!` (one fetch, the cache of R-DI2). `source` is `Missing`: `Toolchain.offline_no_list`. `Toolchain.domain` (with the switch: slice 022, R-NS3), then, slice 026 (R-SL7, R-PD16): when `Toolchain.needs_base(<the text>)` (a relative step `@-N`, `@+N`), the base is `Base.selected!` (`env`, `roots`, the installed ids of step 3, `config.toml` of step 2), called between step 3 and the list (any other text makes no call for a base). Then `Nightlies.pick` with that `base` (`Err(None)` when there is none). A `PickError` is `Toolchain.pick_failed` (with the switch: `Empty` names it, slice 022, R-NS2; `Nightlies.failure`, and the host in the text for the exact id of a nightly with no asset). Slice 030b: `Nightlies.list!` calls `compat.db` after the list (the `db_query!` and `db_write!` of `Facts.pin_all!`), and `found.changed` has the tags with a changed sha256, which are not in `found.releases`. Review Q1 (R-CV6, R-C9): the `auto` of `Nightlies.pick` is `Nightlies.auto_with_base` of `found.releases`, `found.dropped`, `lists.auto` and the base (an installed base with a changed tag stays a base for `@-N`, `@+N`). After a successful pick, one line `warning: <Toolchain.changed_warning>` on stderr (`fx.err!`) for each change. After a `PickError`: `Toolchain.changed_failed` with the text of the caller. `Ok(fail)`: that failure (exit 16), no warning. `Err(NotNamed)`: the warnings, then `pick_failed`. | R-SC10, R-SL5, R-NS4, R-C7, R-CV6 |
## | 5 | The picked id is in the listing of step 3: `Present`. | R-CC4 step 1 |
## | 6 | `Toolchain.require_digest` (the asset has a digest, else exit 16, before any download). `--offline`: `Toolchain.offline_missing`. | R-CV4, R-DI12 |
## | 7 | `Prompt.ask!(Consent.roc_install)` with the mode of `Mode.from_env`, `args.yes`, `args.quiet` and no flag. `No`: `Consent.roc_install_declined`. Before the lock (R-CC3 point 5). | R-NI6, R-DL1, R-DL3, R-DL4 |
## | 8 | `Fx.with_lock!` on `Toolchain.Plan.item` with `Wait` (the line `waiting for another tln: <id>` comes from it). Steps 9 to 11 run inside. | R-CC3, R-CC4 step 3, R-CC5 |
## | 9 | One `list_dirs!` of `<cache>/toolchains`. The id is a dir now: `Present`, no more calls. Else `Temp.of_item` gives the stale temps, and one `delete!` removes them (no call when there are none). | R-CC4 steps 4, 5 |
## | 10 | One `random!`. `programs!(["curl", "wget"])` and `Download.choose` (the downloader of `Net.Settings`). `make_dirs!([temp])`. One `spawn_all!` (limit 8): `Download.command` with `dest: archive`, `cwd: Err(Inherit)`. A failure: `Toolchain.download_failed`. | R-DA2, R-DA3, R-DA4, R-HF4 |
## | 11 | `sha256_file!(archive)`, `Toolchain.check_download`. A failure deletes the temp dir. Then one `spawn_all!` (limit 1): `Toolchain.tar_command`, `cwd: Err(Inherit)`. Then `delete!([archive])`. Then one `spawn_all!` with `Toolchain.chmod_command` (no call for `Err(NotNeeded)`). Then the compat check: `list_dirs!([Roots.build])`, `write_atomic!([probe_file ""])`, one `spawn_all!` of `<roc> check <probe_file>` with `cwd: Ok(probe_dir)` (the exit code is not read), `list_dirs!([Roots.build])`, `delete!([probe_dir])`, `Toolchain.learn_compat`. Then `write_atomic!([meta])` (last, with the `published_at` of the picked release: slice 022, Q5), then `rename!({ from: temp, to: item })`. `Err(Exists)` is `Installed` (the other process won, drop the temp, as R-FE3). Each failure after step 10 deletes the temp dir and the probe dir. | R-CV4, R-HF2, R-HF5, R-SE9, R-GC10, R-CV5, R-CC4 step 6 |
## | 12 | The unlock is done by `with_lock!` (R-CC4 step 7). Slice 080 (R-SO24): `install_offer!` does the same edit inside steps 9 to 11, before the rename, for every install. Then, in `flow!` only for `Present` (`tln roc install` is a user act, R-SO15): `Fx.with_lock!` on the item `Roots.item(Config)` with `Wait`: `read_files!([config])` (a missing file is the empty text), `Toolchain.default_edit`. `Set(text)`: a second `read_files!`, the bytes must be the first bytes, else `default_edit` runs on the new bytes (R-CC7), then `write_atomic!([config])`. | R-SO15, R-CC6, R-CC7 |
## | 13 | The output: `Toolchain.report`. With `--json`: the human text goes to stderr and stdout is only `Out.json_ok({ command: args.typed, data: Toolchain.data(...) })`. `--quiet` hides the stdout lines (R-FL4, as `Common.shown_fx`). | R-J1 to R-J4, R-FL4 |
##
## The exit code is `Exit.choose` of the failure, as in `Install.run!`. A failure writes no file in the toolchains dir: no `<id>` dir, no temp, no download (R-CC2).
## Slice 023b: `tln roc install` is also a function that the `roc` proxy calls (R-PX4), in two parts with the consent in between (R-CC4 step 2: the one prompt of the command comes before the lock, R-CC3 point 5).
## `run!` is the same command as before: the same calls in the same order (the L2 case `roc/ri1-flow` and the L3 cases of slices 021 do not change). `run!` is `Toolchain.read`, `offer!` with its own `env` and `args.offline`,
## `ask_download!`, `install_offer!`, `print!`. The proxy calls `offer!`, asks with its own prompt (`Consent.proxy_download`), and calls `install_offer!`. Neither part prints on stdout or stderr, except the lines that the steps
## above name (`waiting for another tln: <id>`, the warnings of `config.toml`): `print!` is `run!` only.
##
## | Part | Steps of the table above | Result |
## | --- | --- | --- |
## | `offer!` | 2 to 6: `env_all!` is not called (the caller gives `env`), then `Roots.from_env`, `clock!`, `platform!`, `config.toml`, the early `Present`, the list, the pick, the digest, the `--offline` check | `Present` (the pick is a dir in `toolchains/`), or `Download` with the asset size |
## | `install_offer!` | 8 to 12: the lock, the install. R-SO24: the default is set under the lock of the item, before the rename, when none is set: `default` is `Set` or `Kept` | `Done`: the id, the item, `how` (`Installed` or `Present`: the other process won), `default`, `compat` |
RocInstall :: [].{

	## What `offer!` found. `Present`: the id is a dir in `toolchains/` already (no request was needed or the pick is an installed id): `id` is that id. `Download`: the pick is not installed. `id` is the id of the list (not the text that the
	## caller gave: the other tag form of a nightly gives the tag text of the list), `size` is the size of the asset in bytes (R-DA6), `ctx` is what `install_offer!` needs.
	Offer : [Present({ id : Str }), Download({ id : Str, size : U64, ctx : Ctx })]

	## Steps 2 to 6 of the table. `id` is the text of the compiler (as `Toolchain.read` gives it for `roc install`: a full id, a prefix, `@latest`). `env` is the environment (`Fx.env_all!` of the caller). A failure is the failure of the step
	## (as `run!` prints it): the usage, network, integrity, environment and consent failures of slices 020 and 021.
	## Slice 206e2 (R-CV1, R-IX4, R-CV5): `list` is the source of the compiler list (`Nightlies.list_of!`). Left out: `Direct`. A compiler of a registry list gets `sha256_source` `registry` in `.talon.json`.
	offer! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } } => Try(RocInstall.Offer, Fail)
	offer! = |fx, run| Ok(RocInstall.offer_noted!(fx, run)?.offer)

	## R-C16 (slice 084): `offer!` with the note of a compiler that Talon selects by itself (`@latest`, `@+N`, `@-N`) when it is young and only a pattern of `min-release-age-exclude` keeps it visible. A text that names the compiler gets no note (R-NS4).
	## The caller prints the note (`print_note!`) only when the selection changes something.
	offer_noted! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } } => Try({ offer : RocInstall.Offer, note : Try(Str, [None]) }, Fail)
	offer_noted! = |fx, run| {
		got = RocInstall.offer_line!(fx, run, Any)?
		Ok({ offer: got.offer, note: got.note })
	}

	## Slice 269c1 (RQ4 (a), Q648): `offer_noted!` with a line. `Stable` (`tln roc update stable`, with the text `@latest`): the release list is read whatever the default is, and only the release line is picked. `Any`: as `offer_noted!`. `times` (slice 269c1, Q648) are the `published_at` of the rows of the list (empty when no list was read), for the order of 2 nightlies of one day.
	offer_line! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } }, [Any, Stable] => Try({ offer : RocInstall.Offer, note : Try(Str, [None]), times : List({ id : Str, published_at : U64 }), hidden : Try(Str, [None]) }, Fail)

	## Slice 294 (R-DA11, R-DA14): `wait` is given by a command that draws its download (its `--quiet`, `--json` and the bird word, `Args.bird_typed`). An offer that is a `Download` then gets the look of
	## `Ask` with the facts (the setting `progress` of `config.toml`) in its `ctx`: no call here. The consent (`WaitFlow.drawn!`) or the download (`WaitFlow.resolve!`) asks the terminal, and the caller drops the answer line of R-NM6 when
	## the look is not `Off`: the final line takes its place. No `wait`: the look is `Off`.
	offer_line! = |fx, run, line| {
		got = offer_found!(fx, run, line, Newest)?
		match (got.offer, run.?wait) {
			(Download(d), Ok(w)) => {
				look = Ask({ quiet: w.quiet, json: w.json, env: run.env, setting: d.ctx.progress, bird: w.bird })
				Ok({ ..got, offer: Download({ ..d, ctx: { ..d.ctx, look } }) })
			}
			_ => Ok(got)
		}
	}

	## Slice 315 (Design Q725, U4, N7): `offer_noted!` of `@latest` with a choice in the list that was read (one read of the list). `list` has the releases that an automatic choice can take (the switch, `min-release-age`, not yanked: R-NS3, R-C7), `newest` is the pick of `@latest` (R-SO23).
	## `all` has each release of the list as it was read (no filter). `choose!` gives the release of the offer, or the failure of the command. It can read facts (U5): it runs after the list calls and before the checks of the download.
	offer_chosen! : Fx, { env : List((Str, Str)), offline : Bool }, ({ all : List(Str), list : List(Str), newest : Str } => Try(Str, Fail)) => Try({ offer : RocInstall.Offer, note : Try(Str, [None]) }, Fail)
	offer_chosen! = |fx, run, choose!| {
		got = offer_found!(fx, { id: "@latest", env: run.env, offline: run.offline, registry: First(Err(Unset)) }, Any, Choose(choose!))?
		Ok({ offer: got.offer, note: got.note })
	}

	offer_found! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } }, [Any, Stable], [Newest, Choose(({ all : List(Str), list : List(Str), newest : Str } => Try(Str, Fail)))] => Try({ offer : RocInstall.Offer, note : Try(Str, [None]), times : List({ id : Str, published_at : U64 }), hidden : Try(Str, [None]) }, Fail)
	offer_found! = |fx, run, line, how| {
		roots = Roots.of_run!(fx, run.env)?
		real = fx.clock!()
		now = match Clock.now({ talon_now: RocInstall.env_var(run.env, "TALON_NOW"), real }) {
			Ok(t) => t
			Err(BadTime(text)) => return Err(Fail.new(Usage, "TALON_NOW is not a UTC time: ${text}"))
		}
		system = Toolchain.host(fx.platform!())?
		config = RocInstall.read_config!(fx, roots)?
		min_age = config.min_release_age ?? 172800
		exclude = config.min_release_age_exclude
		switch = Pin.switch({ env: Common.nightly_of(run.env), toml: Err(Unset), config: config.nightly })
		entries = RocInstall.toolchain_entries!(fx, Text.join(roots.cache, "toolchains"))
		if (RocInstall.has_dir(entries, run.id)) return Ok({ offer: Present({ id: run.id }), note: Err(None), times: [], hidden: Err(None) })
		# Slice 241 (R-CH8, Design Q616 items 2 to 4): `<name>@<selector>` and the bare word `nightly`.
		named = RocInstall.named_ref!(fx, { text: run.id, config: config.channels, env: run.env })?
		# Slice 240 (R-CH11, R-CH5, R-CH8): a user channel. An installed id (a unique prefix) comes first (R-SC10), then the tables.
		ref = match named {
			NotNamed => RocInstall.channel_ref!(fx, { text: run.id, config: config.channels, entries, env: run.env })?
			_ => NotChannel
		}
		match ref {
			Installed(found_id) => return Ok({ offer: Present({ id: found_id }), note: Err(None), times: [], hidden: Err(None) })
			_ => {}
		}
		user_named = match (named, ref) {
			(User(table, _), _) => Ok(table)
			(_, Latest(table)) => Ok(table)
			(_, Build(table, _)) => Ok(table)
			_ => Err(None)
		}
		pick_text = match (named, ref) {
			(Builtin(sel), _) => sel
			(User(_, sel), _) => sel
			(_, Latest(_)) => "@latest"
			_ => run.id
		}
		# Design Q616 item 2: a step after a name counts from the newest allowed build of that channel, whatever the selected compiler is.
		named_step = match named {
			Builtin(sel) => sel != "@latest"
			User(_, sel) => sel != "@latest"
			NotNamed => Bool.False
		}
		basis = if Toolchain.needs_base(run.id) {
			Base.selected!(fx, { env: run.env, roots, installed: Text.sorted(Compiler.installed(entries).concat(Compiler.installed_users(entries))), config })?
		} else {
			{ base: Err(None), hashes: [], range: Err(None) }
		}
		# Slice 241 (R-SL7, R-CH8): a step with no name is inside the user channel of the selected compiler, when that compiler is a user build and `config.toml` has its table.
		user = match user_named {
			Ok(table) => Ok(table)
			Err(_) => match basis.base {
				Ok(base_id) if Toolchain.needs_base(run.id) => match Channel.user_parts(base_id) {
					# Slice 305 (Design Q712 (A)): the channel of the id is the table of its tag-prefix.
					Ok(parts) => match config.channels.find_first(|t| t.tag_prefix == parts.prefix) {
						Ok(table) => Ok(table)
						# Slice 241 (R-SL7, R-CH11, Design Q615 item 7): no table in `config.toml`: a table of the project only is exit 19, no table at all is exit 2. No fallback to the nightlies list.
						Err(_) => match RocInstall.project_tables!(fx, run.env).find_first(|t| t.tag_prefix == parts.prefix) {
							Ok(table) => return Err(RocInstall.trust_stop(table))
							# Slice 305 (R-CH17 (3), Design Q715 (4)): the base is the default or the pin: the R-CH8 text and the hint of an old id.
							Err(_) => {
								said = Channel.unknown_pin_text(base_id) ?? { message: Channel.unknown_id_text(base_id, parts.prefix), hint: Channel.old_id_hint }
								return Err(Fail.new(Usage, "${said.message}\n${said.hint}"))
							}
						}
					}
					Err(_) => Err(None)
				}
				_ => Err(None)
			}
		}
		# Slice 206g (R-CV1, R-IX4, R-IX6, R-RG1): `registry` makes the list the registry list (`First`: the request, `Later`: the kept rows), with the flag of the caller. Left out: `list`.
		list = match run.?registry ?? Off {
			Off => run.?list ?? Direct
			First(flag) => IndexQuery.list_source({ flag, env: Net.from_env(run.env).registry, config: config.registry, offline: run.offline, kept: Bool.False })?
			Later(flag) => IndexQuery.list_source({ flag, env: Net.from_env(run.env).registry, config: config.registry, offline: run.offline, kept: Bool.True })?
		}
		# Slice 269b (Q647, B7, RQ9 (a), B11): a named release or prerelease with no list of releases (`direct`): one request by its tag to `roc-lang/roc`, no list read.
		plain_name = match (user, named) {
			(Err(_), NotNamed) => Bool.True
			_ => Bool.False
		}
		# Slice 269c3 (B13, RQ14 (a)): `lines` (the compiler of a `*` range that read both lists) reads both lists again, so a release of the pick needs no request by its tag.
		lines_read = run.?lines ?? Bool.False
		match list {
			Direct if plain_name and PinOrder.is_stable(run.id) and !lines_read => return no_times(named_offer!(fx, { roots, env: run.env, id: run.id, offline: run.offline, system, now, real, repo: "roc-lang/roc", registry: Bool.False, switch, absent: Err(None), progress: config.progress }))
			_ => {}
		}
		# Slice 269b1 (B4; Q651 (E), Q650 D7): `@latest` in `direct` mode on the release line (`Nightlies.reads_releases`) reads the release list of `roc-lang/roc` too.
		# Slice 269c1 (Q648, B2, B4): also `stable`, and a step `@-N`, `@+N` from a release base. With no base the step stays as today (RQ3 (a): the base is the pick of R-SO14 in the nightlies).
		stable = line == Stable
		release_line = Nightlies.reads_releases({ default: config.default_roc, installed: Compiler.installed(entries) })
		step_line = match basis.base {
			Ok(base_id) => PinOrder.is_stable(base_id)
			Err(_) => Bool.False
		}
		reads = (run.id == "@latest" and (stable or release_line)) or (Toolchain.needs_base(run.id) and step_line) or lines_read
		lines = match list {
			Direct if plain_name and reads => Ok(Nightlies.list_lines!(fx, { net: Net.from_env(run.env), roots, now: real, offline: run.offline, host: system })?)
			_ => Err(None)
		}
		# Slice 269b (Q651 (D)): the list is for a compiler download, so no fall back of R-RG9 (`fall` false).
		found = match (lines, user) {
			(Ok(both), _) => Nightlies.via({ releases: both.releases, source: both.source, changed: both.changed, dropped: both.dropped }, Direct, Err(None))
			(_, Ok(table)) => Nightlies.list_of!(fx, { net: Net.from_env(run.env), roots, now: real, offline: run.offline, host: system, source: list, channel: RocInstall.first_of_key(config.channels, table), fall: Bool.False })?
			(_, Err(_)) => Nightlies.list_of!(fx, { net: Net.from_env(run.env), roots, now: real, offline: run.offline, host: system, source: list, fall: Bool.False })?
		}
		if (found.source == Missing) return Err(Toolchain.offline_no_list({}))
		times = found.releases.map(|r| { id: r.id, published_at: r.published_at })
		domain = match user {
			Ok(table) => RocInstall.channel_domain({ releases: found.releases, now, min_age, nightly: switch.nightly, exclude, table })
			Err(_) => Toolchain.domain({ releases: found.releases, now, min_age, nightly: switch.nightly, exclude })
		}
		# Slice 269d1 (B11, R-NS3, Q670): an automatic choice skips a yanked compiler of the registry list (`found.yanked`); a name can still take it (`named` keeps it).
		lists = { ..domain, auto: domain.auto.keep_if(|one| !Nightlies.is_yanked(found.yanked, one)) }
		# R-SL7, R-SO23 (slice 072e): with no compiler selected the base is a pick as an id (no download), else the base of `selected!`.
		base = if named_step {
			match lists.auto.last() {
				Ok(newest) => Ok(newest)
				Err(_) => Err(None)
			}
		} else if Toolchain.needs_base(run.id) {
			Base.listed!(fx, { roots, basis, releases: found.releases, auto: lists.auto, now, min_age, nightly: switch.nightly, exclude })?
		} else {
			Err(None)
		}
		listed_auto = Nightlies.auto_with_base({ releases: found.releases, dropped: found.dropped, auto: lists.auto, base })
		# Slice 269b1 (B4; RQ1 (a), RQ3 (a)): with the release list read, `@latest` is the newest of the release line, else of the nightlies (`Pin.newest`, the line of the default first).
		# Slice 269d2 (Q269d1-4 (a), RQ3 (a)): the same for `@latest` with a registry list (it has both lines): only for the text `@latest`, a step is not changed.
		registry_latest = match (list, user) {
			(Registry(_), Err(_)) => run.id == "@latest"
			_ => Bool.False
		}
		by_newest = || match Pin.newest({ ids: listed_auto, held: config.default_roc.map_err(|_| None), times: found.releases.map(|r| { id: r.id, published_at: r.published_at }) }) {
			Ok(newest) => listed_auto.keep_if(|one| one != newest).append(newest)
			Err(None) => listed_auto
		}
		arranged = match lines {
			Ok(both) if both.stable => by_newest()
			_ => if (registry_latest) by_newest() else listed_auto
		}
		# Slice 269c1 (RQ4 (a)): `stable` picks in the release line only.
		auto = if (stable) arranged.keep_if(|one| PinOrder.line(one) == Stable) else arranged
		# Slice 277b (Q277-13 (a), Q277b-2 (a)): `tln roc update` under the setting installs the twin of the newest allowed plain nightly that has one. The twin takes the gates of its plain (Q277-12 (a)).
		safe = run.?safe ?? Off
		update_twin = match safe {
			Update(source) if no_user(user) and pick_text == "@latest" => {
				rows = auto.keep_if(|one| Pin.plain_of(one).is_err()).map(|one| { id: one, published_at: RocInstall.published_of(found.releases, one) })
				twins = found.releases.keep_if(|r| Pin.plain_of(r.id).is_ok() and r.asset.is_ok()).map(|r| r.id)
				match SafeRoc.update_pick({ on: Bool.True, rows, twins }) {
					Ok(pick) => Ok(pick.install)
					Err(NoTwin(plain)) => return Err(SafeRoc.no_twin({ id: plain, host: Nightlies.target(system), source }))
					Err(NoCandidate) => Err(None)
				}
			}
			_ => Err(None)
		}
		# Slice 277b (Q277b-3 (b)): a mapped twin that the list does not have is asked by its tag; a 404 or no asset for the host is the stop of the setting (exit 10).
		absent = match safe {
			Mapped(source) => match Pin.plain_of(run.id) {
				Ok(plain) => Ok(SafeRoc.no_twin({ id: plain, host: Nightlies.target(system), source }))
				Err(_) => Err(None)
			}
			_ => Err(None)
		}
		picked_id = match update_twin {
			Ok(twin) => Ok(twin)
			Err(None) => Nightlies.pick({ text: pick_text, named: lists.named, auto, base })
		}
		id = match picked_id {
			Ok(picked) => {
				warn_changed!(fx, found.changed)
				match how {
					Newest => picked
					Choose(choose!) => choose!({ all: found.releases.map(|r| r.id), list: auto, newest: picked })?
				}
			}
			Err(error) => {
				# Slice 269d1 (B11, R-NS2, D-STOP condition 2): an automatic choice that finds only yanked releases stops (exit 10), and never goes to GitHub.
				only_yanked = domain.auto.any(|one| Nightlies.is_yanked(found.yanked, one) and (!stable or PinOrder.line(one) == Stable))
				match error {
					Empty if only_yanked => return Err(Nightlies.all_yanked(Nightlies.target(system)))
					_ => {}
				}
				match Toolchain.changed_failed({ text: run.id, changed: found.changed }) {
					Ok(fail) => return Err(fail)
					Err(NotNamed) => warn_changed!(fx, found.changed)
				}
				match (absent, list) {
					(Ok(_), Direct) => return no_times(named_offer!(fx, { roots, env: run.env, id: run.id, offline: run.offline, system, now, real, repo: "roc-lang/nightlies", registry: Bool.False, switch, absent, progress: config.progress }))
					_ => {}
				}
				# Slice 269b (Q647, Q651 (D), Q650 D8, B5 to B8): a named full id that the registry list does not have comes from GitHub (`Nightlies.named_source`).
				match list {
					Registry(r) if plain_name and Nightlies.repo_of(run.id).is_ok() => match Nightlies.named_source({ id: run.id, list: Read(found.tags), seen: Bool.False, log: r.log, yanked: found.yanked })? {
						Github(repo) => return no_times(named_offer!(fx, { roots, env: run.env, id: run.id, offline: run.offline, system, now, real, repo, registry: Bool.True, switch, absent, progress: config.progress }))
						Listed => {}
					}
					_ => {}
				}
				return Err(RocInstall.pick_failed_in({ error, releases: found.releases, host: system, switch, user }))
			}
		}
		note = if (pick_text == "@latest" or Toolchain.needs_base(pick_text)) Toolchain.kept_note({ id, releases: found.releases, now, min_age, exclude }) else Err(None)
		# Slice 269d1 (B11, Q647, Q670): a yanked compiler that the user names is used, with a warning.
		auto_twin = match update_twin {
			Ok(_) => Bool.True
			Err(None) => Bool.False
		}
		if (!pick_text.starts_with("@") and !auto_twin and Nightlies.is_yanked(found.yanked, id)) fx.err!("${Nightlies.yanked_warning(id)}\n")
		if (RocInstall.has_dir(entries, id)) return Ok({ offer: Present({ id: id }), note, times, hidden: Err(None) })
		asset = RocInstall.asset_of(found.releases, id)?
		sha = Toolchain.require_digest({ id, asset })?
		if (run.offline) return Err(Toolchain.offline_missing(id))
		# Slice 261d (R-LV1, R-LV8, Q261d): a compiler of a registry list is checked against the log before the prompt, the lock and the download.
		RocInstall.log_check!(fx, { via: found.via, rows: found.rows, id, system, roots, offline: run.offline, env: run.env, log_key: config.log_key })?
		# Slice 315: the text of a chosen offer is its id (the caller names that release).
		typed = match how {
			Newest => run.id
			Choose(_) => id
		}
		item = Roots.item(roots, Item.Toolchain(id))
		ctx = { roots, net: Net.from_env(run.env), now, published_at: RocInstall.published_of(found.releases, id), typed, id, item, asset, sha, system, source: RocInstall.source_of(found.via, user.map_ok(|t| RocInstall.first_of_key(config.channels, t))), first_seen: Err(None), github: Bool.False, for_run: Bool.False, progress: config.progress, look: Off }
		# Slice 338 (R-RU1, R-SO14, R-C7, Design Q742): `hidden` is the note of the newer compilers that `min-release-age` hides from the pick of `@latest` (`Toolchain.hidden_note`). The caller prints it after the download.
		hidden = if (pick_text == "@latest" and !auto_twin) Toolchain.hidden_note({ id, releases: found.releases, now, min_age, exclude, yanked: found.yanked }) else Err(None)
		Ok({ offer: Download({ id, size: asset.size, ctx }), note, times, hidden })
	}

	## R-SO13, R-NS3, R-C7 (slice 025b): the id of the compiler that rank 4 needs when no installed compiler is in the range of `[toolchain] roc`. It reads the list of the host and picks the newest release in the range
	## (`Toolchain.range_pick`). It downloads nothing and writes only the list cache (`Nightlies.list!`). The download is the first probe of the run (R-SO22): `Start.run!` finds the id missing and asks (R-NI5), as for a pin.
	## `now` is `Clock.now`. `min_age` is `min-release-age` in seconds and `snapshot` is `--snapshot` as a time. `switch` is `Pin.switch` (with the `talon.toml` value). `req_text` is the range as written.
	## The calls, in order: `platform!`, then the calls of `Nightlies.list!` (the cache of the list, R-DI2, then `compat.db`, slice 030b), then `Toolchain.range_pick` over `found.releases` (a changed tag is not in it). No warning here: the warnings of a run come from `offer!` (a ladder run calls `range_id!` and then `offer!` for the same list). The failures:
	##
	## | Case | Failure |
	## | --- | --- |
	## | The host has no asset (`Toolchain.host`) | `Toolchain.host`: kind `Environment` (exit 18) |
	## | `Nightlies.list!` | Its failure (`Network`, exit 15) |
	## | The list is `Missing` (`--offline`, no cached page) | `Toolchain.offline_no_list` (exit 15) |
	## | `range_pick` gives `Err(NoneKnown)` | `Toolchain.range_failed` (kind `NoTuple`, exit 10) |
	## R-C16 (slice 084): `note` is the note of `Toolchain.kept_note` for the pick (rank 4 selects by itself).
	## Slice 206d2 (R-CV1, R-AP19, R-DT3): `registry` `Ok({ origin, version, log })` (a run with a registry): the list is `Nightlies.list_registry!` (the registry list, the rows above `log:N` hidden) in place of `Nightlies.list!`. `Err(None)`: as before.
	## Slice 269c3 (B13, RQ1 (a), RQ2 (a)): `held` is the held compiler (`default-roc`, absent or `""`: none), for `Toolchain.range_pick`: the line of H first, else releases first. A `*` range in `direct` mode reads both lists (`Nightlies.list_lines!`).
	range_id! : Fx, { roots : Roots, net : Net.Settings, now : U64, real ?: U64, offline : Bool, req : Pin.Req, req_text : Str, min_age : U64, exclude : List(Str), snapshot : Try(U64, [None]), switch : { nightly : Bool, source : Pin.Source }, registry : Try({ origin : Str, version : Str, log : Try(U64, [None]), source : Str }, [None]), config ?: Try({ text : Str, at : Str }, [Unset]), channels ?: List({ name : Str, source : Str, tag_prefix : Str }), held ?: Str, aged ?: Bool } => Try({ id : Str, note : Try(Str, [None]) }, Fail)
	range_id! = |fx, run| {
		held = run.?held ?? ""
		system = Toolchain.host(fx.platform!())?
		# Slice 241 (R-CH7, R-CH16, Design Q615 item 3): a pin `=<user id>` or `>=<user id>` lists its own channel (direct, the `source` of the table). It never reads `roc-lang/nightlies` or a registry.
		user_table = match Channel.user_range(run.req_text) {
			Ok(Exactly(bound)) => RocInstall.table_of_id(run.?channels ?? [], bound)
			Ok(AtLeast(bound)) => RocInstall.table_of_id(run.?channels ?? [], bound)
			Err(_) => Err(None)
		}
		if user_table.is_ok() {
			table = user_table ?? { name: "", source: "", tag_prefix: "" }
			listed = Nightlies.list_channel!(fx, { net: run.net, roots: run.roots, now: run.?real ?? run.now, offline: run.offline, host: system, channel: table })?
			if (listed.source == Missing) return Err(Toolchain.offline_no_list({}))
			return match Toolchain.range_pick({ releases: listed.releases, req: run.req, now: run.now, min_age: run.min_age, snapshot: run.snapshot, nightly: run.switch.nightly, exclude: run.exclude }) {
				Ok(id) => Ok({ id, note: Err(None) })
				Err(_) => Err(Toolchain.range_failed({ req_text: run.req_text, switch: run.switch }))
			}
		}
		# Slice 206g (Design Q561): the proxy gives the `registry` key of `config.toml` in `config`; the form is checked here, after `platform!`, when the list is needed (exit 19 for a bad value).
		registry = match run.?config {
			Ok(config) => match IndexQuery.list_source({ flag: Err(Unset), env: run.net.registry, config, offline: run.offline, kept: Bool.False })? {
				Direct => Err(None)
				Registry(r) => Ok({ origin: r.origin, version: r.version, log: r.log, source: r.source })
			}
			Err(_) => run.registry
		}
		# Slice 269b (RQ8 (b), Q647, Q650 D8, B5): `=<full id>` names one compiler. With a registry and no row of it (all tags, before `log:N`): `Nightlies.named_source`.
		exact = match run.req {
			Exactly(text) if Nightlies.repo_of(text).is_ok() => Ok(text)
			_ => Err(None)
		}
		found = match registry {
			Ok(r) => {
				listed = Nightlies.list_registry!(fx, { roots: run.roots, origin: r.origin, version: r.version, offline: run.offline, host: system, log: r.log, source: r.source })?
				# Design Q489 (changes Q467): offline with no kept rows (`Missing`) the list cannot be read: the failure of `direct` (`Toolchain.offline_no_list`, exit 15).
				if (listed.source == Missing) return Err(Toolchain.offline_no_list({}))
				picked = Toolchain.range_pick({ releases: listed.releases, req: run.req, now: run.now, min_age: run.min_age, snapshot: run.snapshot, nightly: run.switch.nightly, exclude: run.exclude, held })
				match (picked, exact) {
					(Err(_), Ok(text)) => match Nightlies.named_source({ id: text, list: Read(listed.tags), seen: Bool.False, log: r.log, yanked: listed.yanked })? {
						Github(_) => return Ok({ id: text, note: Err(None) })
						Listed => {}
					}
					_ => {}
				}
				# R-AP74 row 4: a list that was read and has no row is empty: the first cause of `ClosureRequest.no_compiler` (exit 10).
				if (listed.releases.is_empty()) return Err(ClosureRequest.no_compiler({ rows: [], nightly: run.switch.nightly, nightly_from: run.switch.source, req: Ok(run.req_text), now: run.now, min_age: run.min_age, exclude: run.exclude, snapshot: None }))
				listed
			}
			Err(None) => {
				list_facts = { net: run.net, roots: run.roots, now: run.?real ?? run.now, offline: run.offline, host: system }
				# Slice 269c3 (B13, RQ14 (a), D7): a `*` range can use both lines, so in `direct` mode it reads the release list of `roc-lang/roc` after the nightlies (`Nightlies.list_lines!`).
				plain = match run.req {
					Any => {
						both = Nightlies.list_lines!(fx, list_facts)?
						{ releases: both.releases, source: both.source, changed: both.changed, dropped: both.dropped }
					}
					_ => Nightlies.list!(fx, list_facts)?
				}
				{ releases: plain.releases, source: plain.source, changed: plain.changed, dropped: plain.dropped, rows: [], tags: [], yanked: [] }
			}
		}
		if (found.source == Missing) return Err(Toolchain.offline_no_list({}))
		match Toolchain.range_pick({ releases: found.releases, req: run.req, now: run.now, min_age: run.min_age, snapshot: run.snapshot, nightly: run.switch.nightly, exclude: run.exclude, held }) {
			Ok(id) => Ok({ id, note: Toolchain.kept_note({ id, releases: found.releases, now: run.now, min_age: run.min_age, exclude: run.exclude }) })
			Err(_) => {
				failed = Toolchain.range_failed({ req_text: run.req_text, switch: run.switch })
				if (run.?aged ?? Bool.False) Err(RocInstall.range_aged({ releases: found.releases, req: run.req, now: run.now, min_age: run.min_age, snapshot: run.snapshot, nightly: run.switch.nightly, exclude: run.exclude, held }, failed)) else Err(failed)
			}
		}
	}

	## Slice 328 (R-C17, R-C18, R-C20, Design Q733 (12), (14)): the failure of `range_id!` for a resolving command (`aged`), with the compilers in the range that `min-release-age` hid (after `min-release-age-exclude` and the snapshot,
	## which stay). A compiler fits when the pick with the age off takes it (also with `--no-check`). The rerun reads nothing: it uses the list that `range_id!` read.
	range_aged : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str }, Fail -> Fail
	range_aged = |facts, failed| {
		visible = Toolchain.range_allowed({ releases: facts.releases, req: facts.req, now: facts.now, min_age: facts.min_age, snapshot: facts.snapshot, nightly: facts.nightly, exclude: facts.exclude }).map(|r| r.id)
		hidden = Toolchain.range_allowed({ releases: facts.releases, req: facts.req, now: facts.now, min_age: 0, snapshot: facts.snapshot, nightly: facts.nightly, exclude: facts.exclude }).keep_if(|r| !visible.contains(r.id))
		fit = Toolchain.range_pick({ releases: facts.releases, req: facts.req, now: facts.now, min_age: 0, snapshot: facts.snapshot, nightly: facts.nightly, exclude: facts.exclude, held: facts.held })
		# Slice 343 (Design Q744 (1)): the compiler slot alone has no tuple of packages, so no probe verdict (case 1b).
		compilers = hidden.map(|r| { id: r.id, published_at: r.published_at, fits: fit == Ok(r.id), probed: Bool.False })
		NoTupleAge.explain_compilers({ now: facts.now, min_age: facts.min_age, fail: failed, compilers })
	}

	## R-ST16, R-RU1 (slice 072a): the latest compiler in the channel, for `tln setup`. It downloads nothing and writes only the list cache (`Nightlies.list!`). The calls, in order: `clock!` (one call: `Clock.now` of `TALON_NOW` and the real
	## clock for the cache), `platform!`, then the calls of `Nightlies.list!` (the list cache, `compat.db`: slice 030b). Then `Toolchain.latest` over `found.releases` with `min-release-age` of `config` (default 2 days) and the switch
	## (`Pin.switch` with `TALON_NIGHTLY` and the `nightly` of `config`, as `offer!`). The result is `Ok(Err(Unread(text)))`, and no failure, for a list that cannot be read: a failure of `Nightlies.list!` (the text is its message), the list
	## `Missing` (`--offline` and no cached page: the text of `Toolchain.offline_no_list`), and (question Q1 of slice 072a) a list with no release that the switch and `min-release-age` allow (manager answer Q1 of slice 072a), and a host that has no asset (`Toolchain.host`:
	## the text is its message, `no compiler asset exists for <os> <arch>`; manager answer Q2 of slice 072a: setup does not fail for the first default, and `Nightlies.list!` is not called). The outer failure is a bad `TALON_NOW` (kind
	## `Usage`) and a missing home dir (`Roots.from_env`).
	## R-C16 (slice 084): `note` is the note of `Toolchain.kept_note` for the latest compiler.
	## Slice 269d2 (B6, B7, B9, R-ST16, RQ6 (c), RQ14 (a), Q651 (D), Q269d2-1, Q269d2-3, Q269d2-5): the list is the list of the run (`IndexQuery.list_source` of `TALON_REGISTRY` and `config.toml`, no flag). A registry list: `Nightlies.list_of!` with no fall back
	## of R-RG9; a failure of the built-in default is the failure of the command (exit 15, `Registry.no_flag_text`), a failure of a set registry is `Unread`. `direct`: both GitHub lists (`Nightlies.list_lines!`). A yanked compiler is not chosen.
	## `start` is the note of `Toolchain.start_note` (a nightly while the list has a release).
	## Slice 338 (R-ST16, R-SO14, R-C7, Design Q742): `hidden` is the note of `Toolchain.hidden_note`: the newer compilers of the line of the latest one that `min-release-age` hides.
	latest! : Fx, { env : List((Str, Str)), offline : Bool, config : ConfigToml.Config } => Try(Try({ id : Str, note : Try(Str, [None]), start : Try(Str, [None]), hidden : Try(Str, [None]) }, [Unread(Str)]), Fail)
	latest! = |fx, run| {
		roots = Roots.of_run!(fx, run.env)?
		real = fx.clock!()
		now = match Clock.now({ talon_now: RocInstall.env_var(run.env, "TALON_NOW"), real }) {
			Ok(t) => t
			Err(BadTime(text)) => return Err(Fail.new(Usage, "TALON_NOW is not a UTC time: ${text}"))
		}
		system = match Toolchain.host(fx.platform!()) {
			Ok(host) => host
			Err(fail) => return Ok(Err(Unread(fail.message)))
		}
		net = Net.from_env(run.env)
		source = IndexQuery.list_source({ flag: Err(Unset), env: net.registry, config: run.config.registry, offline: run.offline, kept: Bool.False })?
		read = match source {
			Direct => Nightlies.list_lines!(fx, { net, roots, now: real, offline: run.offline, host: system }).map_ok(|both| { releases: both.releases, source: both.source, yanked: [] })
			Registry(_) => Nightlies.list_of!(fx, { net, roots, now: real, offline: run.offline, host: system, source, fall: Bool.False }).map_ok(|got| { releases: got.releases, source: got.source, yanked: got.yanked })
		}
		found = match read {
			Ok(got) => got
			Err(fail) => return match fail.fallback {
				Ok(_) => Err({ ..fail, message: Registry.no_flag_text(fail.message) })
				Err(None) => Ok(Err(Unread(fail.message)))
			}
		}
		if (found.source == Missing) return Ok(Err(Unread(Toolchain.offline_no_list({}).message)))
		switch = Pin.switch({ env: Common.nightly_of(run.env), toml: Err(Unset), config: run.config.nightly })
		min_age = run.config.min_release_age ?? 172800
		exclude = run.config.min_release_age_exclude
		allowed = Nightlies.not_yanked({ releases: found.releases, yanked: found.yanked })
		match Toolchain.latest({ releases: allowed, now, min_age, nightly: switch.nightly, exclude }) {
			Ok(id) => Ok(Ok({ id, note: Toolchain.kept_note({ id, releases: found.releases, now, min_age, exclude }), start: Toolchain.start_note({ id, releases: found.releases }), hidden: Toolchain.hidden_note({ id, releases: found.releases, now, min_age, exclude, yanked: found.yanked }) }))
			Err(Empty) => Ok(Err(Unread("no compiler release is allowed by the nightly switch and min-release-age")))
		}
	}

	## Slice 261d (R-LV1, R-LV8, Q261d): a compiler `id` of a registry list (`via`) is checked against the log before the prompt, the lock and the download: the row of the host with the lowest `log_index`. A `Direct` list, or no row: nothing.
	## Slice 269d1 (Q269d1-2 (a), D-ASSET): the asset name of a release row is checked before the log call (exit 16). Slice 269d2 (B6, F-D2-1): `NoRank.offer!` uses it too.
	log_check! : Fx, { via : Nightlies.Source, rows : List(RegistryToolchains.Row), id : Str, system : Nightlies.Host, roots : Roots, offline : Bool, env : List((Str, Str)), log_key : Try({ text : Str, path : Str, line : U64 }, [Unset]) } => Try({}, Fail)
	log_check! = |fx, facts| match facts.via {
		Registry(r) => {
			target = Nightlies.target(facts.system)
			mine = facts.rows.keep_if(|row| row.tag == facts.id and row.target == target)
			match mine.sort_with(|a, b| if (a.log_index < b.log_index) Before else if (a.log_index > b.log_index) After else Same).first() {
				Ok(row) => {
					Nightlies.asset_check({ tag: row.tag, target, name: row.asset_name })?
					LogCheck.compiler!(fx, { roots: facts.roots, base: r.origin, offline: facts.offline, env: facts.env, config: facts.log_key, row })
				}
				Err(_) => Ok({})
			}
		}
		Direct => Ok({})
	}

	## R-C16 (slice 084): one line `note: <text>` on stderr for a compiler that only a pattern kept. `--quiet` hides it (R-FL4).
	print_note! : Fx, Bool, Try(Str, [None]) => {}
	print_note! = |fx, quiet, note| match note {
		Ok(text) if !quiet => fx.err!("note: ${text}\n")
		_ => {}
	}

	## Steps 8 to 12 of the table, for the `Download` of `offer!`: the lock of the item (`Wait`), the checks under the lock, the download, the extract and the rename. R-SO24: it sets the default when none is set, under the lock of `config.toml` and before the rename (steps 9 to 11 of the table).
	## The unlock is done by the lock helper. A failure deletes the temp dir and the probe dir (D14 of slice 021). The kind of the failure gives the exit code.
	install_offer! : Fx, { id : Str, size : U64, ctx : Ctx } => Try({ id : Str, item : Str, how : [Installed, Present], default : [Set, Kept], compat : Compat }, Fail)
	install_offer! = |fx, offer| {
		ctx = offer.ctx
		# Slice 269b (B7, R-CV6): the first-seen row of a named compiler from GitHub is written after the consent, before the lock.
		match ctx.first_seen {
			Ok(listed) => Facts.record!(fx, { roots: ctx.roots, listed })?
			Err(None) => {}
		}
		locked = fx.locked!(ctx.item, || install!(fx, ctx, Text.join(ctx.roots.cache, "toolchains")))?
		Ok({ id: ctx.id, item: ctx.item, how: locked.how, default: locked.default, compat: locked.compat })
	}

	## Slice 037c and 039b (R-NI4, R-DL5, R-DL6): the fetch of one optional compiler of a probe search. `offer!`, then the answer line `Consent.optional_line` on stderr, then `install_offer!`.
	## `Present`: another process installed the compiler, so no download was made.
	## Slice 206e2: `list` as in `offer!`.
	fetch_optional! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } } => Try([Present, Installed], Fail)
	fetch_optional! = |fx, run| RocInstall.fetch_optional_seen!(fx, run, Ask(WaitFlow.facts(Err(MissingField), Off, run.env))).got

	## Slice 294 (R-DA11, R-HF1): `fetch_optional!` in a loop of downloads. `given` is the look that the loop knows (`Ask`: not known yet, the look of the offer is used). The result has the look after the download and the `Fx`
	## that keeps the answer of the terminal, for the next download and the next round: the terminal is asked once.
	fetch_optional_seen! : Fx, { id : Str, env : List((Str, Str)), offline : Bool, list ?: Nightlies.Source, registry ?: [Off, First(Try(Str, [Unset])), Later(Try(Str, [Unset]))], safe ?: [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool } }, WaitFlow.Lazy => { got : Try([Present, Installed], Fail), fx : Fx, look : WaitFlow.Lazy }
	fetch_optional_seen! = |fx, run, given| match RocInstall.offer!(fx, run) {
		Err(fail) => { got: Err(fail), fx, look: given }
		Ok(Present(_)) => { got: Ok(Present), fx, look: given }
		Ok(Download(offer)) => {
			lazy = match given {
				Line(style) => Line(style)
				Off => Off
				Ask(_) => offer.ctx.look
			}
			seen = WaitFlow.resolve!(fx, lazy)
			if (WaitFlow.known(seen.look) == Off) seen.fx.err!("${Consent.optional_line({ id: offer.id, size: offer.size })}\n")
			got = RocInstall.install_offer!(seen.fx, { ..offer, ctx: { ..offer.ctx, look: seen.look } }).map_ok(|_| Installed)
			{ got, fx: seen.fx, look: seen.look }
		}
	}

	## Slice 294 (R-DA11): the `wait` of `offer_line!` for a command with these arguments (`WaitFlow.wait_of`).
	wait_of : Args -> { quiet : Bool, json : Bool, bird : Bool }
	wait_of = WaitFlow.wait_of

	## Slice 045 and 062 (R-SO15): the default of the first compiler for the install of a git build (a user act).
	first_default! : Fx, Roots, Str => Try([Set, Kept], Fail)
	first_default! = |fx, roots, id| set_default!(fx, roots, id)

	## Slice 240 (R-CH11, R-CH5, Design Q615 items 4, 7, 8): what the text of `tln roc install` names. `Installed`: a unique prefix of the id of an installed user build (R-SC10). `Latest` and `Build`: a channel with a table in `config.toml`.
	## `NotChannel`: the old rules decide. A text that can name a channel, with no table in `config.toml`: the project `talon.toml` is read (the normal project search). A table there only is exit 19 (no consent, before any request).
	## No table at all is exit 2 (`Channel.unknown_text`).
	channel_ref! : Fx, { text : Str, config : List({ name : Str, source : Str, tag_prefix : Str }), entries : Entries, env : List((Str, Str)) } => Try([NotChannel, Installed(Str), Latest({ name : Str, source : Str, tag_prefix : Str }), Build({ name : Str, source : Str, tag_prefix : Str }, Str)], Fail)
	channel_ref! = |fx, run| match Channel.install_ref({ text: run.text, config: run.config, project: [] }) {
		Latest(table) => Ok(Latest(table))
		Build(table, id) => Ok(Build(table, id))
		_ => match Channel.unknown_text(run.text) {
			Err(_) => Ok(NotChannel)
			Ok(unknown) => match RocInstall.installed_prefix(run.entries, run.text) {
				Ok(id) => Ok(Installed(id))
				Err(_) => match Channel.install_ref({ text: run.text, config: run.config, project: RocInstall.project_tables!(fx, run.env) }) {
					ProjectOnly(table) => {
						said = Channel.trust_text(table)
						Err(Fail.new(Input, "${said.message}\n${said.hint}"))
					}
					# Slice 305 (Design Q712 (B)): a project table with the key of a table of `config.toml` is trusted.
					Latest(table) => Ok(Latest(table))
					Build(table, id) => Ok(Build(table, id))
					_ => Err(Fail.new(Usage, unknown))
				}
			}
		}
	}

	## Slice 241 (R-CH8, R-CH11, Design Q615 item 7, Design Q616 items 3 and 4): what `<name>@<selector>` names (`Channel.named_ref`). `config` are the tables of `config.toml`. When `config.toml` has no table for the name, the project `talon.toml`
	## is read (the normal project search, as `channel_ref!`). A table there only is exit 19 (no consent, before any request); no table at all is exit 2 (`Channel.unknown_name_text`); a bad selector is exit 2 (`Channel.bad_selector_text`).
	named_ref! : Fx, { text : Str, config : List({ name : Str, source : Str, tag_prefix : Str }), env : List((Str, Str)) } => Try([NotNamed, Builtin(Str), User({ name : Str, source : Str, tag_prefix : Str }, Str)], Fail)
	named_ref! = |fx, run| match Channel.named_ref({ text: run.text, config: run.config, project: [] }) {
		NotNamed => Ok(NotNamed)
		Builtin(sel) => Ok(Builtin(sel))
		User(table, sel) => Ok(User(table, sel))
		ProjectOnly(table) => Err(RocInstall.trust_stop(table))
		BadSelector(sel) => Err(RocInstall.bad_selector(run.text, sel, run.config))
		NoTable(name) => {
			project = RocInstall.project_tables!(fx, run.env)
			match Channel.named_ref({ text: run.text, config: run.config, project }) {
				ProjectOnly(table) => Err(RocInstall.trust_stop(table))
				# Slice 305 (Design Q712 (B)): a project table with the key of a table of `config.toml` is trusted.
				User(table, sel) => Ok(User(table, sel))
				BadSelector(sel) => Err(RocInstall.bad_selector(run.text, sel, project))
				_ => Err(Fail.new(Usage, Channel.unknown_name_text(name)))
			}
		}
	}

	trust_stop : { name : Str, source : Str, tag_prefix : Str } -> Fail
	trust_stop = |table| {
		said = Channel.trust_text(table)
		Fail.new(Input, "${said.message}\n${said.hint}")
	}

	## Slice 305: `tables` has the table of the name, for its tag-prefix.
	bad_selector : Str, Str, List({ name : Str, source : Str, tag_prefix : Str }) -> Fail
	bad_selector = |text, selector, tables| {
		name = text.split_first("@").map_ok(|s| s.before) ?? text
		prefix = tables.find_first(|t| t.name == name).map_ok(|t| t.tag_prefix) ?? "${name}-"
		said = Channel.bad_selector_text({ name, prefix, selector })
		Fail.new(Usage, "${said.message}\n${said.hint}")
	}

	## Slice 241: the table of the channel of a user id (`config.toml`).
	table_of_id : List({ name : Str, source : Str, tag_prefix : Str }), Str -> Try({ name : Str, source : Str, tag_prefix : Str }, [None])
	table_of_id = |tables, id| match Channel.user_parts(id) {
		Ok(parts) => match tables.find_first(|t| t.tag_prefix == parts.prefix) {
			Ok(t) => Ok(t)
			Err(_) => Err(None)
		}
		Err(_) => Err(None)
	}

	## Slice 240 (R-SC10): the one installed user build that has the text as a prefix of its id. The text must be longer than the tag-prefix (slice 305), so a bare tag-prefix is no prefix.
	installed_prefix : Entries, Str -> Try(Str, [NoOne])
	installed_prefix = |entries, text| {
		hits = entries.keep_oks(
			|e| match Channel.parse_id(e.name) {
				Ok(parts) if e.is_dir and parts.prefix != "nightly-" and e.name.starts_with(text) and text.count_utf8_bytes() > parts.prefix.count_utf8_bytes() => Ok(e.name)
				_ => Err(NoOne)
			},
		)
		match hits {
			[one] => Ok(one)
			_ => Err(NoOne)
		}
	}

	## Slice 240 (R-CH11, Design Q615 item 4): the tables of the root `talon.toml` of the project (the normal project search from `cwd`). No project, or a text that is not TOML, gives none.
	project_tables! : Fx, List((Str, Str)) => List({ name : Str, source : Str, tag_prefix : Str })
	project_tables! = |fx, env| match RocInstall.project_toml!(fx, env) {
		Ok(found) => match Toml.parse(found.text) {
			Ok(doc) => Channel.entries(Channel.read(doc, found.text).tables)
			Err(_) => []
		}
		Err(_) => []
	}

	## Slice 242 (R-CH13): the path and the text of the root `talon.toml` of the project (the normal project search from `cwd`: the workspace root, else the nearest `talon.toml`). No project, or no `talon.toml` there, is `NoProject`.
	project_toml! : Fx, List((Str, Str)) => Try({ path : Str, text : Str }, [NoProject])
	project_toml! = |fx, env| {
		home = match RocInstall.env_var(env, "HOME") {
			Ok(dir) => dir
			Err(_) => ""
		}
		RocInstall.root_toml!(fx, { start: fx.cwd!(), home })
	}

	## Slice 243 (R-PD12, R-GC5): as `project_toml!` for the project search that starts at `start` (a directory), not at `cwd`.
	root_toml! : Fx, { start : Str, home : Str } => Try({ path : Str, text : Str }, [NoProject])
	root_toml! = |fx, facts| {
		match Project.scan!(fx, facts) {
			Ok(found) => {
				# The workspace root, else the nearest `talon.toml`.
				at = match found.root {
					Ok(dir) => found.walk.find_first(|d| d.dir == dir)
					Err(NoWorkspace) => found.walk.find_first(|d| d.toml.is_ok())
				}
				match at {
					Ok(d) => match d.toml {
						Ok(content) => Ok({ path: Text.join(d.dir, "talon.toml"), text: content })
						Err(_) => Err(NoProject)
					}
					Err(_) => Err(NoProject)
				}
			}
			Err(_) => Err(NoProject)
		}
	}

	## Slice 240 (R-CH8, R-CH9, R-NS3, R-NS4, R-C7): as `Toolchain.domain` for the builds of one user channel. A name is not limited. The age uses the `source` of the table (R-C15).
	channel_domain : { releases : List(Nightlies.Release), now : U64, min_age : U64, nightly : Bool, exclude : List(Str), table : { name : Str, source : Str, tag_prefix : Str } } -> { named : List(Str), auto : List(Str) }
	channel_domain = |facts| {
		found = Nightlies.candidates(facts.releases)
		shown = Nightlies.visible({ list: found, now: facts.now, min_age: facts.min_age, snapshot: Err(None), keep: [], exclude: facts.exclude, channels: [facts.table] })
		{ named: found.map(|r| r.id), auto: if (facts.nightly) shown.map(|r| r.id) else [] }
	}

	## Slice 240 (Design Q615 item 5, TW24): `Toolchain.pick_failed`, and for a user channel with the switch off, the text of R-NS2 with the channel name.
	pick_failed_in : { error : Nightlies.PickError, releases : List(Nightlies.Release), host : Nightlies.Host, switch : { nightly : Bool, source : Pin.Source }, user : Try({ name : Str, source : Str, tag_prefix : Str }, [None]) } -> Fail
	pick_failed_in = |facts| match (facts.error, facts.user) {
		(Empty, Ok(table)) if !facts.switch.nightly => Fail.new(NoTuple, "no build of channel ${table.name} is allowed, and nightly is false (set by ${Pin.source_text(facts.switch.source)})")
		_ => Toolchain.pick_failed({ error: facts.error, releases: facts.releases, host: facts.host, switch: facts.switch })
	}

	## Slice 305 (Design Q712 (I), Q715 (7)): the first table of `config.toml` with the key (tag-prefix, source) of `table`, else `table`. A new build records its name.
	first_of_key : List({ name : Str, source : Str, tag_prefix : Str }), { name : Str, source : Str, tag_prefix : Str } -> { name : Str, source : Str, tag_prefix : Str }
	first_of_key = |tables, table| tables.find_first(|t| t.tag_prefix == table.tag_prefix and t.source == table.source) ?? table

	## Slice 240 (R-CV5, R-CH13): the source of the sha256 of the picked build. A user build holds its channel name and `source`.
	source_of : Nightlies.Source, Try({ name : Str, source : Str, tag_prefix : Str }, [None]) -> Db.Source
	source_of = |via, user| match user {
		Ok(table) => GithubChannel({ name: table.name, source: table.source })
		Err(_) => Nightlies.digest_source(via)
	}

	## Shared helpers of `offer!` (slice 072b: `NoRank.offer!` uses them too): the environment variable, the entries of a dir, an installed dir, the asset and the date of a release.
	env_var : List((Str, Str)), Str -> Try(Str, [NotSet])
	env_var = |env, name| match env.find_first(|(key, _)| key == name) {
		Ok((_, value)) => Ok(value)
		Err(_) => Err(NotSet)
	}

	toolchain_entries! : Fx, Str => Entries
	toolchain_entries! = |fx, dir| match fx.list_dirs!([dir]) {
		[Ok(entries)] => entries
		_ => []
	}

	has_dir : Entries, Str -> Bool
	has_dir = |entries, name| entries.any(|e| e.is_dir and e.name == name)

	asset_of : List(Nightlies.Release), Str -> Try(Nightlies.Asset, Fail)
	asset_of = |releases, id| match releases.find_first(|r| r.id == id) {
		Ok(release) => release.asset.map_err(|_| Fail.new(Internal, "${id} has no asset for this host"))
		Err(NotFound) => Err(Fail.new(Internal, "${id} is not in the list"))
	}

	# Q5 of slice 022: the GitHub `published_at` of the picked release, for `.talon.json`.
	published_of : List(Nightlies.Release), Str -> U64
	published_of = |releases, id| match releases.find_first(|r| r.id == id) {
		Ok(release) => release.published_at
		Err(NotFound) => 0
	}

	## One child process (slice 045: shared with `GitInstall`). The result is `NotStarted` when the call gives none.
	spawn_one! : Fx, { argv : List(Str), cwd : Try(Str, [Inherit]) }, U64 => { ended : Download.Ended, stdout : Str, stderr_last : Str }
	spawn_one! = |fx, job, limit| match fx.spawn_all!({ jobs: [job], limit, watch: Err(None) }) {
		[done] => { ended: done.ended, stdout: done.stdout, stderr_last: done.stderr_last }
		_ => { ended: NotStarted("no result"), stdout: "", stderr_last: "" }
	}

	## One text of a file. A missing file is the empty text.
	read_text! : Fx, Str => Try(Str, Fail)
	read_text! = |fx, path| match fx.read_files!([path]) {
		[Ok(text)] => Ok(text)
		[Err(NotFound)] => Ok("")
		other => Err(Fail.new(Environment, "cannot read ${path}: ${Str.inspect(other)}"))
	}

	## Step 2, R-C7, R-NS10: `config.toml`. `min-release-age` is 2 days when it is not set.
	read_config! : Fx, Roots => Try(ConfigToml.Config, Fail)
	read_config! = |fx, roots| {
		path = Roots.item(roots, Item.Config)
		read = ConfigToml.read({ path, text: RocInstall.read_text!(fx, path)? })?
		for w in read.warnings {
			fx.err!("warning: ${w}\n")
		}
		Ok(read.config)
	}

	## Slice 305 (R-PD12, Design Q712 (J), Q715 (5)): the read of `config.toml` for `tln cache gc`: 2 tables of one tag-prefix with 2 sources are a warning (`Channel.config_clashes`), once for each conflict.
	read_config_gc! : Fx, Roots => Try(ConfigToml.Config, Fail)
	read_config_gc! = |fx, roots| {
		path = Roots.item(roots, Item.Config)
		read = ConfigToml.read_gc({ path, text: RocInstall.read_text!(fx, path)? })?
		for w in read.warnings {
			fx.err!("warning: ${w}\n")
		}
		for w in Channel.config_clashes(path, read.config.channels) {
			fx.err!("warning: ${w}\n")
		}
		Ok(read.config)
	}

	## Slice 231 (R-TF8): the lenient read of `config.toml` for `tln tool update talon`. It never fails on the text: a bad value is a warning on stderr and the key is unset.
	read_config_lenient! : Fx, Roots => Try(ConfigToml.Config, Fail)
	read_config_lenient! = |fx, roots| {
		path = Roots.item(roots, Item.Config)
		read = ConfigToml.read_lenient({ path, text: RocInstall.read_text!(fx, path)? })
		for w in read.warnings {
			fx.err!("warning: ${w}\n")
		}
		Ok(read.config)
	}

	## Step 7, R-NI6: the download that the command names. No prompt in any mode (Design Q694): the answer line of R-NM6 on stderr (not with `--quiet`), so no `tty!` call. It runs before the lock (R-CC3 point 5).
	## Slice 294 (R-DA14): `look` is the look of the download wait: with drawing, the final line takes the place of the answer line. The result is the look (known after a yes, `WaitFlow.drawn!`) and the `Fx` that goes on.
	ask_download! : Fx, Args, List((Str, Str)), { id : Str, size : U64, look : WaitFlow.Lazy } => Try({ look : WaitFlow.Lazy, fx : Fx }, Fail)
	ask_download! = |fx, args, env, facts| {
		mode = Mode.from_env({ env: Dict.from_list(env), json: args.json })
		decide = { mode, yes: args.yes, flag: Ok(Yes) }
		seen = WaitFlow.drawn!(fx, facts.look, Consent.roc_install({ id: facts.id, size: facts.size }), decide)
		asked = Prompt.ask!(seen.fx, seen.prompt, { mode, yes: args.yes, quiet: args.quiet, flag: Ok(Yes) })?
		if (asked.answer == Yes) Ok({ look: seen.look, fx: seen.fx }) else Err(Roots.stop!(fx, env, Consent.roc_install_declined(facts.id)))
	}

	run! : Fx, Args => I32
	run! = |fx, args| match Toolchain.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(typed) => match flow!(fx, args, typed) {
			Ok(done) => {
				print!(fx, Common.shown_fx(fx, args), args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}
}

Compat : Try(Str, [Unknown, Several(List(Str))])

Entries : List({ name : Str, is_dir : Bool, mtime : U64 })

# The result of a run. `how` and `default` are the words of `Toolchain.report`. Slice 269b: `github` is true for a named compiler that the registry does not list (`--json` `data.compiler`).
Done : { id : Str, item : Str, how : [Installed, Present], default : [Set, Kept], compat : Compat, github : Bool }

# What the steps after the pick need.
# Slice 206e2 (R-CV5): `source` is the `sha256_source` of `.talon.json`.
# Slice 269b (B7): `first_seen` is the R-CV6 row that `install_offer!` writes after the consent (a named compiler from GitHub that has no row yet). `github` is true for a named compiler that the registry does not list.
# Slice 277b (Q277-9 (a)): `for_run` is true for an install for a run (the proxy, `roc update` under the setting): a twin then sets `default-roc` to its plain id. A named twin install (`false`) sets none.
# Slice 294 (R-DA11 to R-DA14): `progress` is the setting of `config.toml`, `look` the look of the download wait (`Off` unless the caller gave `wait` to `offer_line!`; then `Ask` until the consent or the download, `WaitFlow.Lazy`).
Ctx : { roots : Roots, net : Net.Settings, now : U64, published_at : U64, typed : Str, id : Str, item : Str, asset : Nightlies.Asset, sha : Str, system : Nightlies.Host, source : Db.Source, first_seen : Try(Db.Pinned, [None]), github : Bool, for_run : Bool, progress : [Auto, Line, Off], look : WaitFlow.Lazy }

# Steps 2 to 12: `offer!`, the consent, `install_offer!`. `roc install` is a user act: it sets the default when none is set (R-SO15).
flow! : Fx, Args, Str => Try(Done, Fail)
flow! = |fx, args, typed| {
	env = fx.env_all!()
	# Slice 277a (Q277-17 (a)): `X.Y.Z-safe` names a build that does not exist.
	Pin.twin_refusal(typed, Install)?
	noted = RocInstall.offer_noted!(fx, { id: typed, env, offline: args.offline, registry: First(args.registry), wait: RocInstall.wait_of(args) })?
	match noted.offer {
		Present(found) => {
			roots = Roots.of_run!(fx, env)?
			default = if (Channel.user_parts(found.id).is_ok() or Pin.plain_of(found.id).is_ok()) Kept else set_default!(fx, roots, found.id)?
			Ok({ ..present(roots, found.id), default })
		}
		Download(offer) => {
			RocInstall.print_note!(fx, args.quiet, noted.note)
			said = RocInstall.ask_download!(fx, args, env, { id: offer.id, size: offer.size, look: offer.ctx.look })?
			done = RocInstall.install_offer!(said.fx, { ..offer, ctx: { ..offer.ctx, look: said.look } })?
			Ok({ id: done.id, item: done.item, how: done.how, default: done.default, compat: done.compat, github: offer.ctx.github })
		}
	}
}

# Slice 269c1: a named offer has no list rows, so no `times`.
no_times : Try({ offer : RocInstall.Offer, note : Try(Str, [None]) }, Fail) -> Try({ offer : RocInstall.Offer, note : Try(Str, [None]), times : List({ id : Str, published_at : U64 }), hidden : Try(Str, [None]) }, Fail)
no_times = |got| got.map_ok(|o| { offer: o.offer, note: o.note, times: [], hidden: Err(None) })

present : Roots, Str -> Done
present = |roots, id| { id, item: Roots.item(roots, Item.Toolchain(id)), how: Present, default: Kept, compat: Err(Unknown), github: Bool.False }

# R-CV6: one warning for each tag that the list dropped (the command did not name it).
warn_changed! : Fx, List(Facts.Change) => {}
warn_changed! = |fx, changed| for change in changed {
	fx.err!("warning: ${Toolchain.changed_warning(change)}\n")
}

# Steps 9 to 11, inside the lock of the item.
install! : Fx, Ctx, Str => Try({ how : [Installed, Present], compat : Compat, default : [Set, Kept] }, Fail)
install! = |fx, ctx, dir| {
	entries = RocInstall.toolchain_entries!(fx, dir)
	if (RocInstall.has_dir(entries, ctx.id)) return Ok({ how: Present, compat: Err(Unknown), default: Kept })
	stale = Temp.of_item({ item: ctx.item, entries })
	if !stale.is_empty() {
		_ = fx.delete!(stale)
	}
	p = Toolchain.plan({ roots: ctx.roots, host: ctx.system, id: ctx.id, asset: ctx.asset.name, hex: Temp.hex(fx.random!()) })
	found = match fx.programs!(["curl", "wget"]) {
		[curl, wget] => { curl, wget }
		_ => { curl: Bool.False, wget: Bool.False }
	}
	program = Download.choose({ want: ctx.net.downloader, curl: found.curl, wget: found.wget })?
	match fx.make_dirs!([p.temp]) {
		Ok(_) => {}
		Err(err) => return Err(Fail.new(Environment, "cannot make ${p.temp}: ${Str.inspect(err)}"))
	}
	match build!(fx, ctx, p, program) {
		Err(fail) => {
			_ = fx.delete!([p.temp, p.probe_dir])
			Err(fail)
		}
		Ok(compat) => {
			# R-SO24: the default is set under the lock of the item, before the final rename. Slice 240 (R-CH15, Design Q615 item 6): a user build never sets it.
			default = match ctx.source {
				GithubChannel(_) => Kept
				# Slice 277a (Q277-9 (a)): a named twin install sets no default. Slice 277b (Q277-9 (a), Q277b-4 (a)): an install for a run (`for_run`) sets the PLAIN id.
				_ if Pin.plain_of(ctx.id).is_ok() and !ctx.for_run => Kept
				_ => match set_default!(fx, ctx.roots, SafeRoc.written(ctx.id)) {
					Ok(kind) => kind
					Err(fail) => {
						_ = fx.delete!([p.temp, p.probe_dir])
						return Err(fail)
					}
				}
			}
			match fx.rename!({ from: p.temp, to: ctx.item }) {
				Ok(_) => Ok({ how: Installed, compat, default })
				Err(Exists) => {
					_ = fx.delete!([p.temp])
					Ok({ how: Installed, compat, default })
				}
				Err(err) => {
					_ = fx.delete!([p.temp, p.probe_dir])
					Err(Fail.new(Environment, "cannot move ${p.temp} to ${ctx.item}: ${Str.inspect(err)}"))
				}
			}
		}
	}
}

# Step 11: download, check, extract, chmod, compat id, `.talon.json` last.
# Slice 294 (R-DA14, Design Q699): the wait of the download includes its sha256 check. The final line comes after the check passes, before the extract; a failure of the download or of the check erases the row.
build! : Fx, Ctx, Toolchain.Plan, Download.Program => Try(Compat, Fail)
build! = |fx_in, ctx_in, p, program| {
	# Slice 294 (R-DA11, R-HF1): the look is known at the latest here, at the wait.
	seen = WaitFlow.resolve!(fx_in, ctx_in.look)
	fx = seen.fx
	ctx = { ..ctx_in, look: seen.look }
	look = WaitFlow.known(seen.look)
	ms = match download!(fx, ctx, p, program) {
		Ok(time) => time
		Err(failed) => {
			WaitFlow.erase!(fx, look, failed.ms)
			return Err(failed.fail)
		}
	}
	got = match fx.sha256_file!(p.archive) {
		Ok(digits) => digits
		Err(err) => {
			WaitFlow.erase!(fx, look, ms)
			return Err(Fail.new(Environment, "cannot read ${p.archive}: ${Str.inspect(err)}"))
		}
	}
	match Toolchain.check_download({ id: ctx.id, want: ctx.sha, got }) {
		Ok(_) => {}
		Err(fail) => {
			WaitFlow.erase!(fx, look, ms)
			return Err(fail)
		}
	}
	items = [{ total: total_of(ctx.asset.size), path: p.archive }]
	if look != Off {
		WaitFlow.ended!(fx, look, Download({ name: "roc ${ctx.id}", done: WaitFlow.final_size!(fx, items), total: total_of(ctx.asset.size), ms }))
	}
	extract!(fx, ctx, p)?
	set_executable!(fx, ctx, p)?
	compat = learn_compat!(fx, ctx, p)?
	meta = match ctx.source {
		GithubChannel(c) => Toolchain.meta_from({ id: ctx.id, url: ctx.asset.url, sha256: ctx.sha, typed: ctx.typed, compat, now: ctx.now, published_at: ctx.published_at, channel: c }, ctx.source)
		_ => Toolchain.meta_from({ id: ctx.id, url: ctx.asset.url, sha256: ctx.sha, typed: ctx.typed, compat, now: ctx.now, published_at: ctx.published_at }, ctx.source)
	}
	match fx.write_atomic!([{ path: p.meta, content: meta }]) {
		Ok(_) => Ok(compat)
		Err({ path, err }) => Err(Fail.new(Environment, "cannot write ${path}: ${Str.inspect(err)}"))
	}
}

# Slice 294 (R-DA6, R-DA13): the download draws its 1-row line when the look is not `Off`. The result is the time of the download in ms.
download! : Fx, Ctx, Toolchain.Plan, Download.Program => Try(U64, { fail : Fail, ms : U64 })
download! = |fx, ctx, p, program| {
	job = { argv: Download.command({ program, url: ctx.asset.url, dest: p.archive }), cwd: Err(Inherit) }
	done = match WaitFlow.downloads!(fx, WaitFlow.known(ctx.look), { jobs: [job], limit: 8, items: [{ name: "roc ${ctx.id}", total: total_of(ctx.asset.size), path: p.archive }] }) {
		[one] => one
		_ => { ended: NotStarted("no result"), stdout: "", stderr_last: "", ms: 0 }
	}
	failed = |outcome| Toolchain.download_failed({ id: ctx.id, url: ctx.asset.url, program, ended: done.ended, outcome, last_line: done.stderr_last })
	match Download.outcome({ program, ended: done.ended, last_line: done.stderr_last }) {
		Done => Ok(done.ms)
		Http(status) => Err({ fail: failed(Http(status)), ms: done.ms })
		Failed => Err({ fail: failed(Failed), ms: done.ms })
	}
}

# R-HF5: `tar` runs, then the archive is deleted.
extract! : Fx, Ctx, Toolchain.Plan => Try({}, Fail)
extract! = |fx, ctx, p| {
	done = RocInstall.spawn_one!(fx, { argv: Toolchain.tar_command({ archive: p.archive, dir: p.temp }), cwd: Err(Inherit) }, 1)
	match done.ended {
		Exited(0) => {
			_ = fx.delete!([p.archive])
			Ok({})
		}
		ended => Err(Toolchain.tar_failed({ id: ctx.id, url: ctx.asset.url, ended, last_line: done.stderr_last }))
	}
}

# R-HF2
set_executable! : Fx, Ctx, Toolchain.Plan => Try({}, Fail)
set_executable! = |fx, ctx, p| match Toolchain.chmod_command({ host: ctx.system, file: p.roc }) {
	Err(NotNeeded) => Ok({})
	Ok(argv) => match RocInstall.spawn_one!(fx, { argv, cwd: Err(Inherit) }, 1).ended {
		Exited(0) => Ok({})
		ended => Err(Fail.new(Environment, "cannot set the executable bit of ${p.roc}: ${Str.inspect(ended)}"))
	}
}

# R-GC10: `roc check` of an empty file, and the compat dir that it touched. The exit code of `roc check` is not read (D10).
learn_compat! : Fx, Ctx, Toolchain.Plan => Try(Compat, Fail)
learn_compat! = |fx, ctx, p| {
	before = build_entries!(fx, ctx.roots)
	match fx.write_atomic!([{ path: p.probe_file, content: "" }]) {
		Ok(_) => {}
		Err({ path, err }) => return Err(Fail.new(Environment, "cannot write ${path}: ${Str.inspect(err)}"))
	}
	_ = RocInstall.spawn_one!(fx, { argv: [p.roc, "check", p.probe_file], cwd: Ok(p.probe_dir) }, 1)
	after = build_entries!(fx, ctx.roots)
	_ = fx.delete!([p.probe_dir])
	Ok(Toolchain.learn_compat({ before, after }))
}

build_entries! : Fx, Roots => Entries
build_entries! = |fx, roots| RocInstall.toolchain_entries!(fx, roots.build)

# Step 12, R-SO15, R-CC6: the first compiler of a user act is the default, under the lock of `config.toml`.
set_default! : Fx, Roots, Str => Try([Set, Kept], Fail)
set_default! = |fx, roots, id| {
	path = Roots.item(roots, Item.Config)
	fx.locked!(path, || edit_config!(fx, path, id))
}

# R-CC7: the file is read again before the write, and the edit runs again when it changed.
edit_config! : Fx, Str, Str => Try([Set, Kept], Fail)
edit_config! = |fx, path, id| {
	first = RocInstall.read_text!(fx, path)?
	match Toolchain.default_edit({ path, text: first, id })? {
		Keep => Ok(Kept)
		Set(edited) => {
			second = RocInstall.read_text!(fx, path)?
			again = if (second == first) Ok(Set(edited)) else Toolchain.default_edit({ path, text: second, id })
			match again? {
				Keep => Ok(Kept)
				Set(content) => match fx.write_atomic!([{ path, content }]) {
					Ok(_) => Ok(Set)
					Err({ path: failed, err }) => Err(Fail.new(Environment, "cannot write ${failed}: ${Str.inspect(err)}"))
				}
			}
		}
	}
}

# Step 13: the text, or the envelope. `shown` has the `out!` of `--json` and `--quiet`.
print! : Fx, Fx, Args, Done => {}
print! = |fx, shown, args, done| {
	lines = Toolchain.report({ id: done.id, how: done.how, default: done.default, compat: done.compat })
	# Slice 269b (TW24, roc/ri1-install-unlisted run 3): the warnings come before the result lines (with `--json` both go to stderr).
	for line in lines.stderr {
		fx.err!(line)
	}
	# Slice 277a (Q277a-3 (a)): the note after each twin download, also when a default is set.
	if done.how == Installed {
		match Toolchain.twin_note(done.id) {
			Ok(note) => fx.err!("${note}\n")
			Err(None) => {}
		}
	}
	for line in lines.stdout {
		shown.out!(line)
	}
	if args.json {
		data = Toolchain.data({ id: done.id, item: done.item, how: done.how, default: done.default })
		fx.out!(Out.json_ok({ command: args.typed, data: if (done.github) with_compiler(data) else data }))
	}
	# Slice 289 (R-SY1, R-SY29, R-SY31): `roc snatch` names the compiler id when it installed one (no line for a compiler that was there).
	if done.how == Installed and Bird.themed(args) {
		fx.out!(Bird.lines([Snatched(done.id, "")]))
	}
}

# Slice 277b: no user channel is named or selected.
no_user : Try({ name : Str, source : Str, tag_prefix : Str }, [None]) -> Bool
no_user = |user| match user {
	Ok(_) => Bool.False
	Err(None) => Bool.True
}

# Slice 269b (Q650 D9, TW24 proposal of the slice file): `data.compiler` of a named compiler that the registry does not list: `{"source":"github","in_log":false}`.
with_compiler : JsonDoc -> JsonDoc
with_compiler = |data| match data {
	JsonDoc.Obj(pairs) => JsonDoc.Obj(pairs.append(("compiler", JsonDoc.Obj([("source", JsonDoc.Text("github")), ("in_log", JsonDoc.Flag(Bool.False))]))))
	other => other
}

# Slice 269b (Q647, RQ9 (a), B7, B9, B11, Q650 D9, R-CV3, R-CV4, R-CV6): a named full id that no list gives. One request by its tag to `repo` (`Github.tag!`), the asset of the host
# (`Nightlies.tag_release`: no asset is the text of `Toolchain.pick_failed`, exit 2), the digest (`Toolchain.require_digest`, exit 16), then the first-seen rows of the asset (`Facts.recorded!`):
# a row with the source `registry` is the exit 16 of Q651 (D) (`registry` only), another sha256 is R-CV6 (exit 16), no row is the row that `install_offer!` writes after the consent.
# Then the note of Q650 D9 on stderr when a registry is set (always: also with no terminal and with `--json`). The source of `.talon.json` is `github-digest`.
named_offer! : Fx, { roots : Roots, env : List((Str, Str)), id : Str, offline : Bool, system : Nightlies.Host, now : U64, real : U64, repo : Str, registry : Bool, switch : { nightly : Bool, source : Pin.Source }, absent : Try(Fail, [None]), progress : [Auto, Line, Off] } => Try({ offer : RocInstall.Offer, note : Try(Str, [None]) }, Fail)
named_offer! = |fx, run| {
	if (run.offline) return Err(Toolchain.offline_missing(run.id))
	net = Net.from_env(run.env)
	(owner, repo) = match run.repo.split_first("/") {
		Ok(parts) => (parts.before, parts.after)
		Err(_) => ("", "")
	}
	body = match Github.tag!(fx, { net, owner, repo, tag: run.id, now: run.real })? {
		Ok(text) => text
		Err(NotFound) => return Err(run.absent ?? Nightlies.failure(NoMatch(run.id)))
	}
	release = match Nightlies.tag_release({ host: run.system, id: run.id, body }) {
		Ok(found) => found
		Err(BadAnswer) => return Err(Fail.new(Network, "the GitHub answer for the tag ${run.id} of ${run.repo} is not that release"))
	}
	asset = match release.asset {
		Ok(found) => found
		Err(_) => return Err(run.absent ?? Toolchain.pick_failed({ error: NoMatch(run.id), releases: [release], host: run.system, switch: run.switch }))
	}
	sha = Toolchain.require_digest({ id: run.id, asset })?
	listed = { tag: run.id, target: Nightlies.target(run.system), sha256: sha, source: GithubDigest }
	recorded = Facts.recorded!(fx, { roots: run.roots, key: { tag: listed.tag, target: listed.target } })?
	from_registry = recorded.any(
		|row| row.tag == listed.tag and row.target == listed.target and match row.source {
			Registry => Bool.True
			_ => Bool.False
		},
	)
	if run.registry and from_registry {
		_ = Nightlies.named_source({ id: run.id, list: Read([]), seen: Bool.True, log: Err(None) })?
	}
	first = match Facts.first_seen({ recorded, listed }) {
		New => Ok(listed)
		Same => Err(None)
		Changed(change) => return Err(Facts.changed_fail(change))
	}
	if run.registry {
		fx.err!("${Nightlies.not_in_log(run.id)}\n")
	}
	item = Roots.item(run.roots, Item.Toolchain(run.id))
	ctx = { roots: run.roots, net, now: run.now, published_at: release.published_at, typed: run.id, id: run.id, item, asset, sha, system: run.system, source: GithubDigest, first_seen: first, github: run.registry, for_run: Bool.False, progress: run.progress, look: Off }
	Ok({ offer: Download({ id: run.id, size: asset.size, ctx }), note: Err(None) })
}

# Slice 294 (R-DA6): the total of a download. An asset size of 0 is not known.
total_of : U64 -> Try(U64, [Unknown])
total_of = |size| if (size == 0) Err(Unknown) else Ok(size)
