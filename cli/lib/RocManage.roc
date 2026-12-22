import Args
import Bird
import Channel
import Clock
import Common
import Compiler
import Fail
import Fx
import Intent
import Locked
import Known
import Launch
import Manage
import ManageUpdate
import Nightlies
import Out
import Pin
import Project
import RocInstall
import Roots
import SafeRoc
import Text
import Toolchain
import Trash

## The commands `tln roc list` (`ls`), `tln roc default <ref>`, `tln roc remove <id>` (`rm`) and `tln roc update` (`up`, slice 026) (slice 024, CLI 6.6: R-CS2, R-RR1 to R-RR3; R-CM15, R-CM19). Direct style over `Fx` (TESTING.md 2.2 part C): `Manage` decides, this module orders
## the calls. `Run.tln!` calls them for the commands `["roc", "list"]`, `["roc", "default"]` and `["roc", "remove"]`. The calls, in order (the L2 cases `roc/ls1-list`, `roc/df1-default`
## and `roc/rm1-remove`, and the L3 case `compilers/mg1-manage` fix them). There is no new `Fx` call in this slice.
##
## `roc list`:
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Manage.read_list(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-CM15 |
## | 2 | `env_all!`, `Roots.from_env`, then one `read_files!` of `config.toml` (a missing file is the empty text), `Intent.read_config` (the warnings go to stderr, one line each, `warning: <text>`). No `clock!`, no `platform!`. | R-LY1 |
## | 3 | `Launch.toolchains!`: one `list_dirs!` of `<cache>/toolchains` | R-LY1 |
## | 4 | One `read_files!` with 2 paths for each installed id, in the order of the ids: `.talon.json`, then `.last-use`. No call when no compiler is installed. | R-CC9 |
## | 5 | `Manage.rows` and `Manage.origins` (slice 071, R-R15: the repo and the typed ref of a `git-*` id, from the same `.talon.json` text: no new `Fx` call), then the table on stdout and the warning on stderr (`Manage.ls_report`). With `--json` stdout is only the envelope (`Manage.ls_data`) and no table is printed. The table is the answer of the command: `--quiet` does not hide it. | R-OUT2, R-J3 |
##
## `roc default`:
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Manage.read` with `Default`. A failure is printed with `Common.failed!`. | R-CM15 |
## | 2 | `env_all!`, `Roots.from_env`, `Launch.toolchains!` (one `list_dirs!`) | R-LY1 |
## | 3 | The installed compilers first (R-SC9: `git-dd03` is a prefix of an installed id, and no list has it). A text that does not start with `@` goes to `Nightlies.pick` with `named` and `auto` both the installed ids and `base: Err(None)`. `Ok(id)`: go to step 5. `Ambiguous`: `Nightlies.failure`. `NoMatch`, and a text that starts with `@`: step 4. | R-SC5, R-SC10, R-SC13, R-R5 |
## | 4 | The text names a compiler that is not installed: `RocInstall.offer!` (`id` the text, `offline` from `--offline`). `Present(found)`: step 5 with `found.id`. `Download(offer)`: `Prompt.ask!` with `Consent.roc_install` (the prompt of `roc install`, R-DL3: the command names the download, so the default is yes), a decline is `Consent.roc_install_declined` (exit 13, nothing changes). Then `RocInstall.install_offer!`. | R-DL3, R-DL4, R-NI6, R-CC4 |
## | 5 | `Fx.with_lock!` on `Roots.item(Config)` with `Wait`: `read_files!` of `config.toml` (a missing file is the empty text), `Manage.default_set`. `Same`: no more calls. `Set(text)`: a second `read_files!`, the bytes must be the first bytes, else `default_set` runs on the new bytes (R-CC7), then `write_atomic!`. | R-CS2, R-CC6, R-CC7 |
## | 6 | The output: `Manage.default_report` on stdout (with `--json` on stderr, and stdout is only the envelope with `Manage.default_data`). The compat warnings of an install: the `stderr` lines of `Toolchain.report` (`how` `Installed`). | R-OUT2, R-J3 |
##
## `roc remove`:
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Manage.read` with `Remove`. A failure is printed with `Common.failed!`. | R-CM15 |
## | 2 | `env_all!`, `Roots.from_env`, one `read_files!` of `config.toml`, `Intent.read_config` (warnings as in `list`): `default_roc` and the `nightly` switch (`Pin.switch` with `Common.nightly_of(env)`, no `talon.toml`, R-NS8) | R-RR1, R-NS3 |
## | 3 | `Launch.toolchains!`. `Nightlies.pick` with `named` and `auto` the installed ids and `base: Err(None)`: a full id, or a prefix of an installed id. A failure is `Nightlies.failure` (`no compiler matches <text>`, or the ambiguous list: exit 2). | R-SC5, R-SC10 |
## | 4 | One `read_files!` of `projects.json` (`Missing` is no project), `Projects.entries` (a failure: exit 19, R-TF6). With one project or more: one `read_files!` of the project files, in the order of the entries. Then `Manage.pinned_by`. | R-RR2, R-PD9 |
## | 5 | One `read_files!` of the `.talon.json` of each installed id, in the order of the ids: `Manage.compat_of` for the id, `Compiler.times` for the order of `next_default`. | R-GC3, R-RR1 |
## | 6 | `Fx.with_lock!` on the item `Roots.item(Toolchain(id))` with `Wait` (`Fx.with_lock!` prints `waiting for another tln: <item>` once when the lock is busy, as `roc install`, R-CC5). In the lock: `random!`, `rename!` of the item to `Manage.trash_name`, then one `delete!` of the trash dir and the compat dir `Roots.item(Compat(<compat id>))` (no compat dir when `compat_of` is `Err`). R-CC10: no age rule, the user named it. R-RR3, R-RM2: a `link-*` entry is only the dir in `toolchains/`, so the dir goes and the target of the link is never touched. | R-CC10, R-RR3, R-RM2, R-GC3 |
## | 7 | The compiler was the default (`Pin.same_id` of `default_roc` and the id): `Manage.next_default` (`installed` without the id, the switch, `Compiler.times`). `Fx.with_lock!` on the `config.toml` item with `Wait`: `read_files!`, `Manage.default_set` or `Manage.default_unset` for `Err(None)`, a second `read_files!` and `write_atomic!` as in `default` step 5. | R-RR1, R-CC6, R-CC7 |
## | 8 | The output: `Manage.remove_report` on stdout (with `--json` on stderr, stdout is only the envelope with `Manage.remove_data`). | R-RR2, R-OUT2, R-J3 |
##
## `roc update` (slice 026, R-CS3, R-RU1 to R-RU4). It has no flag of its own and takes no operand. The calls, in order (the L2 case `roc/up1-update` and the L3 case `compilers/ru1-update` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `ManageUpdate.read_update(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-CM15 |
## | 2 | `env_all!`, `Roots.from_env`, `RocInstall.read_config!` (one `read_files!` of `config.toml`): `default-roc` is the default before the command. | R-RU2 |
## | 3 | `RocInstall.offer!` with the text `@latest` (the steps 2 to 6 of `roc install`: the list, and `Nightlies.pick` over the compilers that the `nightly` switch and `min-release-age` allow). `Present`: the newest compiler is installed already, so nothing is downloaded and the first line is `<id> is the newest` (answer Q1 of the review). The default is still decided in step 5. A failure is the failure of `roc install @latest` (exit 10 for the switch, exit 15 for `--offline` with no cached list). | R-RU1, R-NS2, R-NS3, R-C7, R-DI12 |
## | 3b | Slice 269c1 (R-RU1, R-RU2, Q648, RQ4 (a), Q269c1-2): `update_check` on the pick, before any lock or download. `Newest(default)` (no operand or a line word, and the pick is not after the default in its line): no install, no move, the first line is `<default> is the newest`, then the project hint. A line word (`nightly`, `stable`: `offer_line!` with `Stable`) with the default in the other line installs the pick, and the default stays with the note of `ManageUpdate.line_note`. | R-RU1, R-RU2, R-CH15 |
## | 4 | `Download(offer)`: `RocInstall.ask_download!` (the prompt of `roc install`: interactive, the default is yes; non-interactive: no prompt, the answer line on stderr), then `RocInstall.install_offer!` (lock, download, extract: no default, R-SO15). A No is `Consent.roc_install_declined` (exit 13). | R-NI6, R-DL3, R-DL4, R-CC4 |
## | 5 | The default (a user act, R-SO15). The default text is the id already: `Same`, no call, `changed` is false. Else `Manage.update_move({ default: <step 2> })`: `Stay` makes no call. `Move` (also when no default is set): under the lock of `config.toml` (`Wait`), `Manage.default_set` as `roc default` does (two reads, `write_atomic!`: R-CC6, R-CC7). | R-RU2, R-SO15 |
## | 6 | The output: `ManageUpdate.update_report` (stdout, and the compat warnings on stderr), or with `--json` the envelope with `ManageUpdate.update_data` on stdout and the human text on stderr. No project file is read or written, and no known project is recorded (R-RU3). | R-OUT2, R-J3, R-RU3 |
RocManage :: [].{

	## Steps 1 to 5 of `roc list`.
	list! : Fx, Args => I32
	list! = |fx, args| match Manage.read_list(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok({}) => match list_flow!(fx, args) {
			Ok({}) => 0
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## Steps 1 to 6 of `roc default`.
	default! : Fx, Args => I32
	default! = |fx, args| match Manage.read({ args, verb: Default }) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(text) => match default_flow!(fx, args, text) {
			Ok(done) => {
				print_default!(fx, args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## Steps 1 to 8 of `roc remove`.
	remove! : Fx, Args => I32
	remove! = |fx, args| match Manage.read({ args, verb: Remove }) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(text) => match remove_flow!(fx, text) {
			Ok(done) => {
				print_remove!(fx, args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## Slice 045 (R-R5): `tln roc default --git <owner/repo@ref>` picked the installed id `run.id`. This sets the default as `roc default <id>` does: the edit of `config.toml` (`Manage.default_set`) and the text of `print_default!` for an id that is installed.
	set_default! : Fx, Args, { roots : Roots, id : Str } => I32
	set_default! = |fx, args, run| {
		path = Roots.item(run.roots, Config)
		match edit_config!(fx, path, |current| Manage.default_set({ path, text: current, id: run.id })) {
			Ok(edited) => {
				print_default!(fx, args, { id: run.id, installed: Bool.False, compat: Err(Unknown), edited })
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## `tln roc update` (`up`, slice 026, R-CS3, R-RU1 to R-RU4). The calls are in the table at the top of this file. The body is the work of the code agent.
	update! : Fx, Args => I32
	update! = |fx, args| match ManageUpdate.update_name(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(name) => match update_flow!(fx, args, name) {
			Ok(done) => {
				print_update!(fx, args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}
}

# What the edit of `config.toml` gives: the old default, and whether a write happened.
Edited : { previous : Try(Str, [Unset]), changed : Bool }

# Steps 2 to 5 of `roc list`, and the output.
list_flow! : Fx, Args => Try({}, Fail)
list_flow! = |fx, args| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	config = RocInstall.read_config!(fx, roots)?
	# Slice 242 (R-CH13): the user-channel builds are rows too.
	ids = Launch.toolchains_all!(fx, roots)
	paths = ids.join_map(|id| [Roots.item(roots, ToolchainMeta(id)), Roots.item(roots, ToolchainLastUse(id))])
	reads = if (ids.is_empty()) [] else fx.read_files!(paths)
	found = Manage.current_dirs(Manage.found_of(ids, reads), config.channels)
	facts = { rows: Manage.rows({ found, default: config.default_roc }), origins: Manage.origins(found), default: config.default_roc, users: Manage.users({ found, channels: config.channels }) }
	# Slice 277c (A21, R-LY4): the setting `safe-roc` gives one line before the table.
	report = Manage.ls_report({ rows: facts.rows, origins: facts.origins, default: facts.default, users: facts.users, safe: SafeRoc.switch({ env: SafeRoc.env_of(env), config: config.safe_roc }) })
	data = Manage.ls_data({ rows: facts.rows, origins: facts.origins, default: facts.default, users: facts.users })
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data }))
	} else {
		for line in report.stdout {
			fx.out!(line)
		}
	}
	for line in report.stderr {
		fx.err!(line)
	}
	Ok({})
}

# What `default!` prints: the id, the 2 flags of `Manage.default_data`, the compat lines of a download.
Defaulted : { id : Str, installed : Bool, compat : Try(Str, [Unknown, Several(List(Str))]), edited : Edited }

# Steps 2 to 5 of `roc default`.
default_flow! : Fx, Args, Str => Try(Defaulted, Fail)
default_flow! = |fx, args, text| {
	env = fx.env_all!()
	# Slice 277a (Q277-8 (a), Q277-17 (a)): `default-roc` is a plain id.
	Pin.twin_refusal(text, Default)?
	roots = Roots.of_run!(fx, env)?
	installed = Launch.toolchains_all!(fx, roots)
	got = fetched!(fx, args, { env, installed, text })?
	path = Roots.item(roots, Config)
	# R-SO24: an install that set the default made the edit already. The output keeps `Set`.
	edited = if got.defaulted {
		{ previous: Err(Unset), changed: Bool.True }
	} else {
		edit_config!(fx, path, |current| Manage.default_set({ path, text: current, id: got.id }))?
	}
	Ok({ id: got.id, installed: got.installed, compat: got.compat, edited })
}

# What a fetch gives. `defaulted` is true when the install set `default-roc` (R-SO24: under the lock of the item, before the rename).
Fetched : { id : Str, installed : Bool, compat : Try(Str, [Unknown, Several(List(Str))]), defaulted : Bool }

# Steps 3 and 4: an installed compiler (a unique prefix is expanded), else the download of `roc install`.
fetched! : Fx, Args, { env : List((Str, Str)), installed : List(Str), text : Str } => Try(Fetched, Fail)
fetched! = |fx, args, facts| {
	present = |id| Ok({ id, installed: Bool.False, compat: Err(Unknown), defaulted: Bool.False })
	if facts.text.starts_with("@") {
		download!(fx, args, facts, Off)
	} else {
		match Nightlies.pick({ text: facts.text, named: facts.installed, auto: facts.installed, base: Err(None) }) {
			Ok(id) => present(id)
			Err(NoMatch(_)) => download!(fx, args, facts, Off)
			Err(error) => Err(Nightlies.failure(error))
		}
	}
}

# Step 4: `roc install` for the text. The consent comes before the lock.
# Slice 277b (Q277-13 (a)): `safe` is `Update(<source>)` for `roc update` under the setting: the install is the twin, and it is an install for a run (the default is the plain id).
download! : Fx, Args, { env : List((Str, Str)), text : Str, installed : List(Str) }, [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)] => Try(Fetched, Fail)
download! = |fx, args, facts, safe| {
	noted = RocInstall.offer_noted!(fx, { id: facts.text, env: facts.env, offline: args.offline, registry: First(args.registry), safe, wait: RocInstall.wait_of(args) })?
	match noted.offer {
		Present(found) => Ok({ id: found.id, installed: Bool.False, compat: Err(Unknown), defaulted: Bool.False })
		Download(offer) => {
			# R-C16 (slice 084): the note comes before the download line. An installed compiler changes nothing: no note.
			RocInstall.print_note!(fx, args.quiet, noted.note)
			said = RocInstall.ask_download!(fx, args, facts.env, { id: offer.id, size: offer.size, look: offer.ctx.look })?
			done = RocInstall.install_offer!(said.fx, { ..offer, ctx: { ..offer.ctx, for_run: safe != Off, look: said.look } })?
			Ok({ id: done.id, installed: done.how == Installed, compat: done.compat, defaulted: done.default == Set })
		}
	}
}

# Step 5, R-CC6, R-CC7: the edit of `config.toml` under its lock. `decide` makes the edit from the text. When it gives `Set`, the file is read again, and
# `decide` runs again on new bytes before the write.
edit_config! : Fx, Str, (Str -> Try({ previous : Try(Str, [Unset]), edit : [Same, Set(Str)] }, Fail)) => Try(Edited, Fail)
edit_config! = |fx, path, decide| fx.locked!(path, || write_config!(fx, path, decide))

write_config! : Fx, Str, (Str -> Try({ previous : Try(Str, [Unset]), edit : [Same, Set(Str)] }, Fail)) => Try(Edited, Fail)
write_config! = |fx, path, decide| {
	first = RocInstall.read_text!(fx, path)?
	done = decide(first)?
	match done.edit {
		Same => Ok({ previous: done.previous, changed: Bool.False })
		Set(_) => {
			second = RocInstall.read_text!(fx, path)?
			last = if (second == first) done else decide(second)?
			match last.edit {
				Same => Ok({ previous: last.previous, changed: Bool.False })
				Set(content) => match fx.write_atomic!([{ path, content }]) {
					Ok(_) => Ok({ previous: last.previous, changed: Bool.True })
					Err({ path: failed, err }) => Err(Fail.new(Environment, "cannot write ${failed}: ${Str.inspect(err)}"))
				}
			}
		}
	}
}

# What `update!` prints: the compiler, what the default did, and the facts of `ManageUpdate.update_data`.
Updated : { id : Str, item : Str, installed : Bool, compat : Try(Str, [Unknown, Several(List(Str))]), default : [Set, Moved(Str), Stay(Str), Same, NoDefault], previous : Try(Str, [Unset]), changed : Bool, young : Try(Str, [None]), project : Try({ file : Str, pin : Try(Str, [NoPin]), uses : [Pin, New, Other], line : Try(Str, [None]) }, [None]) }

# Steps 2 to 5 of `roc update`.
update_flow! : Fx, Args, Try(Str, [NoName]) => Try(Updated, Fail)
update_flow! = |fx, args, name| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	config = RocInstall.read_config!(fx, roots)?
	before = config.default_roc
	# Slice 277b (Q277-1 (a), Q277-13 (a)): the setting `safe-roc`.
	switch = SafeRoc.switch({ env: SafeRoc.env_of(env), config: config.safe_roc })
	safe = if (switch.on) Update(switch.source) else Off
	# Slice 243 (R-CH15, R-CH8): a name gives the list of that channel; no name gives the channel of a user-channel default, else the nightlies (`@latest`).
	# Slice 269c1 (RQ4 (a)): the word `stable` is `@latest` in the release line.
	word = line_word(name)
	# Slice 305 (Design Q712 (A), (B); R-CH15 (3), R-CH17 (3)): the channel of a user default is the table of its tag-prefix. The project `talon.toml` is read only when `config.toml` has no table of it.
	text = if word == Ok(Stable) {
		"@latest"
	} else {
		match Channel.update_ref({ name, default: before, config: config.channels, project: [] }) {
			Ok(ref) => ref
			Err(NoTable(_)) => match Channel.update_ref({ name, default: before, config: config.channels, project: RocInstall.project_tables!(fx, env) }) {
				Ok(ref) => ref
				Err(NoTable(_)) => {
					id = before ?? ""
					said = Channel.unknown_pin_text(id) ?? { message: Channel.unknown_text(id) ?? id, hint: "" }
					return Err(Fail.new(Usage, "${said.message}\n${said.hint}"))
				}
			}
		}
	}
	# Slice 309 (R-RU2, R-CH8, R-C7): `min-release-age` tells whether a young build hides a newer one than the pick. The time is read only when the pick is not after the default.
	min_age = config.min_release_age ?? 172800
	fetched = update_fetch!(fx, args, { env, text, stable: word == Ok(Stable), check: |id, times| update_check({ word, named: name.is_ok(), before, id, times }), min_age }, safe)?
	match fetched {
		# Slice 269c1 (R-RU1, R-RU2, Q648): no move back and no move into the other line: nothing is installed, and the default is the newest.
		Kept(current, young) => {
			project = project_of!(fx, env, { id: current, default: Same })
			Ok({ id: current, item: Roots.item(roots, Toolchain(current)), installed: Bool.False, compat: Err(Unknown), default: Same, previous: before, changed: Bool.False, young, project })
		}
		Got(got) => {
			# Slice 277b (Q277-13 (a), M8): the default and the project hint name the plain id of a twin.
			plain = SafeRoc.written(got.id)
			moved = if got.defaulted {
				{ default: Set, previous: Err(Unset), changed: Bool.True }
			} else {
				moved_default!(fx, roots, { id: plain, before, word })?
			}
			project = project_of!(fx, env, { id: plain, default: moved.default })
			Ok({ id: got.id, item: Roots.item(roots, Toolchain(got.id)), installed: got.installed, compat: got.compat, default: moved.default, previous: moved.previous, changed: moved.changed, young: Err(None), project })
		}
	}
}

# Slice 269c1 (Q648, RQ4 (a)): the line that the operand of `roc update` names: `nightly`, `stable`, else none (no operand, a user channel).
line_word : Try(Str, [NoName]) -> Try([Nightly, Stable], [None])
line_word = |name| match name {
	Ok(word) if word == "nightly" => Ok(Nightly)
	Ok(word) if word == "stable" => Ok(Stable)
	_ => Err(None)
}

# Slice 269c1 (R-RU1, R-RU2, Q648, Q269c1-2): the check between the pick `id` and the install. A line word with the default in the other line: install (the default stays, `line_note`).
# No operand, or a line word in the line of the default: `ManageUpdate.line_step`, with `times` of the list rows (Q648: 2 nightlies of one day by time). A user channel: install (`Manage.update_move_to` decides the default).
update_check : { word : Try([Nightly, Stable], [None]), named : Bool, before : Try(Str, [Unset]), id : Str, times : List({ id : Str, published_at : U64 }) } -> [Take, Newest(Str)]
update_check = |facts| {
	plain = SafeRoc.written(facts.id)
	crossed = match (facts.word, facts.before) {
		(Ok(_), Ok(current)) => ManageUpdate.line_note({ default: current, id: plain }).is_ok()
		_ => Bool.False
	}
	step = if crossed {
		Take
	} else {
		match ManageUpdate.line_step({ default: facts.before, id: plain, times: facts.times }) {
			# A name of a user channel installs (`Manage.update_move_to` decides the default), except for a move back.
			Newest(_) if facts.named and facts.word.is_err() => Take
			other => other
		}
	}
	# Slice 309 (R-RU2, R-CH8): the pick is older than the default (a young build hides the newer one): nothing moves, also in a user channel.
	match (step, facts.before) {
		(Take, Ok(current)) => if (Pin.order({ a: plain, b: current, times: facts.times }) == Before) Newest(current) else Take
		_ => step
	}
}

# Step 4 of `roc update`: as `download!`, with the check of `update_check` between the pick and the install. `Kept(default)`: no install.
update_fetch! : Fx, Args, { env : List((Str, Str)), text : Str, stable : Bool, min_age : U64, check : Str, List({ id : Str, published_at : U64 }) -> [Take, Newest(Str)] }, [Off, Mapped(SafeRoc.Source), Update(SafeRoc.Source)] => Try([Got(Fetched), Kept(Str, Try(Str, [None]))], Fail)
update_fetch! = |fx, args, facts, safe| {
	noted = RocInstall.offer_line!(fx, { id: facts.text, env: facts.env, offline: args.offline, registry: First(args.registry), safe, wait: RocInstall.wait_of(args) }, if (facts.stable) Stable else Any)?
	picked = match noted.offer {
		Present(found) => found.id
		Download(offer) => offer.id
	}
	match (facts.check)(picked, noted.times) {
		Newest(current) => {
			# Slice 309 (R-RU2, R-CH8, R-C7): a build that `min-release-age` hides is newer than the pick: the line of `ManageUpdate.young_line`, not `<default> is the newest`.
			plain = SafeRoc.written(picked)
			# The clock is read only when the list has a build after the pick and the default is after the pick.
			listed_after = noted.times.any(|row| Pin.order({ a: row.id, b: plain, times: noted.times }) == After)
			young = if listed_after and Pin.order({ a: current, b: plain, times: noted.times }) == After {
				now = match Clock.now({ talon_now: RocInstall.env_var(facts.env, "TALON_NOW"), real: fx.clock!() }) {
					Ok(t) => t
					Err(BadTime(bad)) => return Err(Fail.new(Usage, "TALON_NOW is not a UTC time: ${bad}"))
				}
				if ManageUpdate.hidden_newer({ newest: plain, times: noted.times, now, min_age: facts.min_age }) {
					Ok(ManageUpdate.young_line({ held: current, newest: plain, min_age: facts.min_age, who: Default }))
				} else {
					Err(None)
				}
			} else {
				Err(None)
			}
			Ok(Kept(current, young))
		}
		Take => match noted.offer {
			Present(found) => Ok(Got({ id: found.id, installed: Bool.False, compat: Err(Unknown), defaulted: Bool.False }))
			Download(offer) => {
				# R-C16 (slice 084): the note comes before the download line. An installed compiler changes nothing: no note.
				RocInstall.print_note!(fx, args.quiet, noted.note)
				said = RocInstall.ask_download!(fx, args, facts.env, { id: offer.id, size: offer.size, look: offer.ctx.look })?
				done = RocInstall.install_offer!(said.fx, { ..offer, ctx: { ..offer.ctx, for_run: safe != Off, look: said.look } })?
				# Slice 338 (R-RU1, R-SO14, R-C7, Q742): the note of the newer compilers that `min-release-age` hides from the pick, after the download.
				RocInstall.print_note!(fx, args.quiet, noted.hidden)
				Ok(Got({ id: done.id, installed: done.how == Installed, compat: done.compat, defaulted: done.default == Set }))
			}
		}
	}
}

# Slice 262b (R-RU5, R-PD16, Q262-5, Q262-6): the project of the current directory for the hint of `roc update`. No `--file`, no record in `projects.json`. A failure of the walk (no project file, a `talon.toml` or a header that does not read) is no project: no hint, no warning.
project_of! : Fx, List((Str, Str)), { id : Str, default : [Set, Moved(Str), Stay(Str), Same, NoDefault] } => Try({ file : Str, pin : Try(Str, [NoPin]), uses : [Pin, New, Other], line : Try(Str, [None]) }, [None])
project_of! = |fx, env, facts| {
	home = match env.find_first(|(name, _)| name == "HOME") {
		Ok((_, dir)) => dir
		Err(_) => ""
	}
	cwd = fx.cwd!()
	found = Project.find_source!(fx, { start: cwd, file: Err(Unset), home })
	match found {
		Err(_) => Err(None)
		Ok(got) => match got.project.file {
			Err(NoCurrent) => Err(None)
			Ok(file) => {
				pin = match got.source {
					Ok(text) => match Locked.read({ path: file, text }) {
						Ok(locked) => locked.roc
						Err(_) => Err(NoPin)
					}
					Err(None) => Err(NoPin)
				}
				env_set = match Compiler.toolchain_of(env) {
					Ok(Ok(_)) => Bool.True
					_ => Bool.False
				}
				range_set = match got.text {
					Ok(text) => match Intent.read({ path: Text.join(Text.dir_of(file), "talon.toml"), text, role: Root }) {
						Ok(scanned) => scanned.intent.toolchain.roc.is_ok()
						Err(_) => Bool.False
					}
					Err(NoToml) => Bool.False
				}
				other = env_set or range_set or got.project.roc_version.is_ok()
				hint = ManageUpdate.project_hint({ file, pin, other, default: facts.default, id: facts.id })
				Ok({ file, pin, uses: hint.uses, line: hint.line })
			}
		}
	}
}

# Step 5, R-RU2: the default is the id already (no lock), a local build (stays), or moves under the lock of `config.toml`.
moved_default! : Fx, Roots, { id : Str, before : Try(Str, [Unset]), word : Try([Nightly, Stable], [None]) } => Try({ default : [Set, Moved(Str), Stay(Str), Same, NoDefault], previous : Try(Str, [Unset]), changed : Bool }, Fail)
moved_default! = |fx, roots, facts| match facts.before {
	Ok(current) if current == facts.id => Ok({ default: Same, previous: facts.before, changed: Bool.False })
	# Slice 269c1 (Q269c1-2 (a), R-CH15 (1)): a line word installs in the other line than the default: the default stays, with the note of `ManageUpdate.line_note`.
	Ok(current) if facts.word.is_ok() and ManageUpdate.line_note({ default: current, id: facts.id }).is_ok() => Ok({ default: Stay(current), previous: facts.before, changed: Bool.False })
	Ok(current) if Manage.update_move_to({ default: facts.before, id: facts.id }) == Stay => Ok({ default: Stay(current), previous: facts.before, changed: Bool.False })
	# Slice 243 (R-CH15, Design Q619 U1): no default is set and the new build is a user build: it stays unset.
	Err(Unset) if Manage.update_move_to({ default: facts.before, id: facts.id }) == Stay => Ok({ default: NoDefault, previous: facts.before, changed: Bool.False })
	_ => {
		path = Roots.item(roots, Config)
		edited = edit_config!(fx, path, |text| Manage.default_set({ path, text, id: facts.id }))?
		default : [Set, Moved(Str), Stay(Str), Same, NoDefault]
		default = match (edited.changed, edited.previous) {
			(Bool.False, _) => Same
			(Bool.True, Ok(old)) => Moved(old)
			(Bool.True, Err(Unset)) => Set
		}
		Ok({ default, previous: edited.previous, changed: edited.changed })
	}
}

# Step 6: the text of `roc update`, or the envelope.
print_update! : Fx, Args, Updated => {}
print_update! = |fx, args, done| {
	shown = Common.shown_fx(fx, args)
	lines = ManageUpdate.update_report({ id: done.id, installed: done.installed, default: done.default, compat: done.compat, default_id: SafeRoc.written(done.id) })
	# Slice 309: a young build hides a newer one than the pick: the line of `ManageUpdate.young_line` replaces `<id> is the newest`.
	for line in (if (done.young.is_ok()) [done.young ?? ""] else lines.stdout) {
		shown.out!(line)
	}
	match done.project {
		Ok(p) => match p.line {
			Ok(line) => shown.out!(line)
			Err(None) => {}
		}
		Err(None) => {}
	}
	for line in lines.stderr {
		fx.err!(line)
	}
	if args.json {
		project = done.project.map_ok(|p| { file: p.file, pin: p.pin, uses: p.uses })
		fx.out!(Out.json_ok({ command: args.typed, data: ManageUpdate.update_data_project({ id: done.id, item: done.item, installed: done.installed, previous: done.previous, changed: done.changed }, project) }))
	}
}

# Step 6: the text of `roc default`.
print_default! : Fx, Args, Defaulted => {}
print_default! = |fx, args, done| {
	shown = Common.shown_fx(fx, args)
	edit : [Same, Set]
	edit = if (done.edited.changed) Set else Same
	for line in Manage.default_report({ id: done.id, installed: done.installed, edit }) {
		shown.out!(line)
	}
	if done.installed {
		for line in Toolchain.report({ id: done.id, how: Installed, default: Kept, compat: done.compat }).stderr {
			fx.err!(line)
		}
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: Manage.default_data({ id: done.id, previous: done.edited.previous, edit, installed: done.installed }) }))
	}
}

# What `remove!` prints.
Removed : { id : Str, item : Str, was_default : Bool, default : Try(Str, [None]), projects : List(Str) }

# Steps 2 to 7 of `roc remove`.
remove_flow! : Fx, Str => Try(Removed, Fail)
remove_flow! = |fx, text| {
	env = fx.env_all!()
	Pin.twin_refusal(text, Remove)?
	roots = Roots.of_run!(fx, env)?
	config = RocInstall.read_config!(fx, roots)?
	switch = Pin.switch({ env: Common.nightly_of(env), toml: Err(Unset), config: config.nightly })
	# Slice 243 (R-CH15): the user-channel builds are installed ids here.
	installed = Launch.toolchains_all!(fx, roots)
	id = Nightlies.pick({ text, named: installed, auto: installed, base: Err(None) }).map_err(|error| Nightlies.failure(error))?
	projects = pinned!(fx, roots, id)?
	metas = fx.read_files!(installed.map(|each| Roots.item(roots, ToolchainMeta(each))))
	rows = installed.map2(metas, |each, meta| { id: each, text: meta })
	own = rows.find_first(|row| row.id == id)
	compat = match own {
		Ok(row) => Manage.compat_of(row.text)
		Err(_) => Err(None)
	}
	item = Roots.item(roots, Toolchain(id))
	trash!(fx, roots, { id, item, compat })?
	was_default = match config.default_roc {
		Ok(default) => Pin.same_id(default, id)
		Err(Unset) => Bool.False
	}
	next = if was_default {
		Manage.next_default({ installed: installed.keep_if(|each| each != id), removed: id, nightly: switch.nightly, times: Compiler.times(rows) })
	} else {
		Err(None)
	}
	if was_default {
		move_default!(fx, roots, next)?
		# R-RR1: a note when the switch rejects the new default.
		match next {
			Ok(moved_to) => match Manage.move_note({ next: moved_to, nightly: switch.nightly }) {
				Ok(note) => fx.err!("note: ${note}\n")
				Err(None) => {}
			}
			Err(None) => match Manage.unset_note({ removed: id }) {
				# Slice 243 (R-RR1, Design Q619 R1): a user default with no other build of its channel is unset, with a note.
				Ok(note) => fx.err!("note: ${note}\n")
				Err(None) => {}
			}
		}
	}
	after = if (was_default) next else config.default_roc.map_err(|Unset| None)
	Ok({ id, item, was_default, default: after, projects })
}

# Step 4, R-RR2: `projects.json` (a missing file has no project), then the project files in one call.
pinned! : Fx, Roots, Str => Try(List(Str), Fail)
pinned! = |fx, roots, id| {
	entries = Known.entries!(fx, roots)?
	if entries.is_empty() {
		Ok([])
	} else {
		reads = fx.read_files!(entries.map(|entry| entry.path))
		Ok(Manage.pinned_by({ id, projects: entries.map2(reads, |entry, read| { path: entry.path, text: read }) }))
	}
}

# Step 6, R-CC10, R-RR3, R-RM2: under the lock of the item, the dir is renamed to the trash name, then the trash dir and the compat dir are deleted.
# A `link-*` dir holds no target: the dir goes, the target stays. A failed delete is ignored: the trash dir is stale and GC removes it (R-CC2).
trash! : Fx, Roots, { id : Str, item : Str, compat : Try(Str, [None]) } => Try({}, Fail)
trash! = |fx, roots, facts| fx.locked!(facts.item, || Trash.move!(fx, roots, { item: facts.item, compat: facts.compat }))

# Step 7, R-RR1: the default goes to the next compiler, or is unset.
move_default! : Fx, Roots, Try(Str, [None]) => Try({}, Fail)
move_default! = |fx, roots, next| {
	path = Roots.item(roots, Config)
	decide = |current| match next {
		Ok(id) => Manage.default_set({ path, text: current, id })
		Err(None) => Manage.default_unset({ path, text: current }).map_ok(|edit| { previous: Err(Unset), edit })
	}
	_ = edit_config!(fx, path, decide)?
	Ok({})
}

# Step 8: the text of `roc remove`.
print_remove! : Fx, Args, Removed => {}
print_remove! = |fx, args, done| {
	shown = Common.shown_fx(fx, args)
	for line in Manage.remove_report({ id: done.id, was_default: done.was_default, next: done.default, projects: done.projects }) {
		shown.out!(line)
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: Manage.remove_data(done) }))
	}
	# Slice 289 (R-SY6, R-SY29, R-SY31): `roc drop` names the compiler id.
	if Bird.themed(args) {
		fx.out!(Bird.lines([Dropped(done.id)]))
	}
}
