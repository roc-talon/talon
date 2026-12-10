import Args
import Channel
import Compiler
import Item
import RocInstall
import Text
import Toolchain
import Clean
import Common
import Consent
import Fail
import Fx
import Gc
import Mode
import Out
import Prompt
import Roots

## `tln cache clean` (slice 029, CLI 6.3, R-CM17, R-GC12 to R-GC14, R-NI7, R-NR3). Direct style over `Fx` (TESTING.md 2.2 part C): `Clean` decides, this module orders the calls.
## `Run.tln!` calls `run!` for the command `["cache", "clean"]`. The calls, in order (the L2 case `clean/cn1-clean` and the L3 case `cache/cl1-real` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Clean.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-CM17 |
## | 2 | `env_all!`, `Roots.from_env`. No `clock!` call: `clean` has no age rule. | R-GC12 |
## | 3 | With `--all`: one `list_dirs!` with the one dir `roots.build`, then `Gc.entries`. Without `--all`: no call. | R-GC13 |
## | 4 | `Clean.asks`, one `tree_info!` with the paths, `Gc.Measured`, `Clean.found`. The call is made also in a dry run. It is never skipped (the list has 2 paths at least). | R-GC12, R-GC13 |
## | 5 | No path exists: the outcome `Nothing`, no more call (no prompt, no `delete!`). A dry run: the outcome `DryRun`, no more call. | R-GC14 |
## | 6 | `Mode.from_env` and `Prompt.ask!` with `Consent.cache_clean` (count and total size of the items), the flag `Err(NoFlag)`, `yes` from `--yes`, `quiet` from `--quiet`. `Prompt.ask!` calls `tty!` when the mode is `NeedsTty` (not with `--yes`), and `ask!` for a person. With no person (CI, `--json`, no terminal) the answer is Yes, and the answer line goes to stderr (R-NM6). | R-NI7, R-NR3, R-NM6 |
## | 7 | The answer No: the outcome `Declined`, exit 0, no lock, no `delete!`. The answer Yes: `Fx.locked!` (`Wait`) on `Roots.item(roots, Gc)` (the item `talon/gc`, taken after the prompt: R-CC3 point 5), and in it one `delete!` with the paths in the order of `Clean.found`, then `Clean.check` on the results (a refused path is exit 18). A busy lock prints `waiting for another tln: gc` on stderr and waits, so `clean` never deletes while `cache gc` runs, and a GC that starts later finds the lock busy and exits 0 (R-CC10). A dry run, a declined run and a run with no item take no lock (question Q2, answer of the manager). | R-GC14, R-CC3, R-CC5, R-CC10 |
## | 8 | The output: `Clean.report` on stdout (`--quiet` hides it, with `--json` it goes to stderr), with `--json` the envelope with `Clean.data` on stdout. | R-OUT2, R-J3 |
CacheClean :: [].{

	## Steps 1 to 8.
	run! : Fx, Args => I32
	run! = |fx, args| match Clean.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(plan) => match clean_flow!(fx, args, plan) {
			Ok(ran) => {
				print!(fx, args, ran.done, ran.olds)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## Steps 3 and 4: the items that exist and their sizes. With `all`: one `list_dirs!` of `roots.build` first (R-GC13). One `tree_info!` for all paths (R-GC12, R-GC14). `CacheShow.list!` calls it too.
	## Slice 269b3 (B12, Q669): the items of `tln cache list` (`Clean.list_asks`: the items of `clean --all` and roc's `files-v2`). The same calls as `measure!` with `all`.
	measure_list! : Fx, Roots => { paths : List(Str), sizes : List(Gc.Sized) }
	measure_list! = |fx, roots| {
		builds = Gc.entries({ dirs: [roots.build], listed: fx.list_dirs!([roots.build]) })
		asks = Clean.list_asks({ roots, builds })
		infos = fx.tree_info!(asks.map(|ask| ask.path))
		Clean.found(asks.map2(infos, |ask, info| { item: ask.item, path: ask.path, info }))
	}

	measure! : Fx, Roots, Bool => { paths : List(Str), sizes : List(Gc.Sized) }
	measure! = |fx, roots, all| CacheClean.measure_with!(fx, roots, all, [])

	## Slice 305 (R-CH17): `measure!` with more paths (the old compiler dirs) at the end of the one `tree_info!` call.
	measure_with! : Fx, Roots, Bool, List(Str) => { paths : List(Str), sizes : List(Gc.Sized) }
	measure_with! = |fx, roots, all, more| {
		builds = if (all) Gc.entries({ dirs: [roots.build], listed: fx.list_dirs!([roots.build]) }) else []
		asks = Clean.asks({ roots, all, builds }).concat(more.map(|path| { item: path, path }))
		infos = fx.tree_info!(asks.map(|ask| ask.path))
		Clean.found(asks.map2(infos, |ask, info| { item: ask.item, path: ask.path, info }))
	}
}

# Steps 2 to 7.
# Slice 305 (R-CH17, R-GC12, R-GC14, R-NI7, Design Q712 (G), Q715 (1), (2)): the old compiler dirs of tln 0.0.4 or older join the list, after the other paths, in byte order. The `toolchains/` dir is listed and the
# `.talon.json` of each dir of the user-tag form is read (`Channel.old_dir`); `config.toml` is read for its channel tables only when a record does not decide. A dry run names them; `--yes` or `TALON_AUTO_INSTALL=yes` removes them;
# in a terminal one prompt asks for all paths; with no terminal they are kept (`Clean.old_action`).
clean_flow! : Fx, Args, Clean.Plan => Try({ done : Clean.Done, olds : Clean.Old }, Fail)
clean_flow! = |fx, args, plan| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	users = Compiler.installed_users(RocInstall.toolchain_entries!(fx, Text.join(roots.cache, "toolchains")))
	records = if (users.is_empty()) [] else fx.read_files!(users.map(|id| Roots.item(roots, Item.ToolchainMeta(id))))
	rows = users.map2(records, |id, read| (id, Channel.record_of(read)))
	# `config.toml` is read only when a record does not decide (no record, or a URL that is not a release download URL).
	needs_tables = rows.any(|(id, record)| Channel.old_dir_needs_tables({ name: id, record }))
	tables = if (needs_tables) RocInstall.read_config!(fx, roots)?.channels else []
	old_ids = rows.keep_if(|(id, record)| Channel.old_dir({ name: id, record, config: tables })).map(|(id, _)| id)
	old_paths = Text.sorted(old_ids.map(|id| Text.join(roots.cache, "toolchains/${id}")))
	found = CacheClean.measure_with!(fx, roots, plan.all, old_paths)
	old = found.paths.keep_if(|path| old_paths.contains(path))
	done = { all: plan.all, outcome: Removed, paths: found.paths, sizes: found.sizes }
	shown = { old, kept: [] }
	if found.paths.is_empty() {
		Ok({ done: { ..done, outcome: Nothing }, olds: shown })
	} else if plan.dry_run {
		Ok({ done: { ..done, outcome: DryRun }, olds: shown })
	} else {
		mode = Mode.from_env({ env: Dict.from_list(env), json: args.json })
		yes = args.yes or Consent.auto_install(env) == Yes
		action = if old.is_empty() or yes {
			Clean.old_action({ dry_run: Bool.False, yes, terminal: Bool.False })
		} else {
			terminal = match mode {
				Interactive => Bool.True
				NonInteractive => Bool.False
				NeedsTty => Mode.with_tty(mode, fx.tty!()) == Interactive
			}
			Clean.old_action({ dry_run: Bool.False, yes, terminal })
		}
		(paths, kept) = if (action == Keep) (found.paths.keep_if(|path| !old.contains(path)), old) else (found.paths, [])
		todo = { ..done, paths }
		olds = { old: [], kept }
		if paths.is_empty() {
			Ok({ done: { ..todo, outcome: Nothing }, olds })
		} else {
			prompt = Consent.cache_clean({ count: paths.len(), size: Clean.freed(todo) })
			asked = Prompt.ask!(fx, prompt, { mode, yes, quiet: args.quiet, flag: Err(NoFlag) })?
			if asked.answer == Yes {
				remove!(fx, roots, paths)?
				Ok({ done: todo, olds })
			} else {
				Ok({ done: { ..todo, outcome: Declined }, olds })
			}
		}
	}
}

# Step 7, R-CC3, R-CC10: one `delete!` in the GC lock, taken after the prompt.
remove! : Fx, Roots, List(Str) => Try({}, Fail)
remove! = |fx, roots, paths| fx.locked!(
	Roots.item(roots, Gc),
	|| {
		results = fx.delete!(paths)
		Clean.check({ paths, results })
	},
)

# Step 8: the text (hidden by `--quiet`, on stderr with `--json`), and with `--json` the envelope.
print! : Fx, Args, Clean.Done, Clean.Old => {}
print! = |fx, args, done, olds| {
	shown = Common.shown_fx(fx, args)
	for line in Clean.report_old(done, olds) {
		shown.out!(line)
	}
	# Slice 305 (Design Q715 (2), TW24): the note of the kept old compiler dirs, on stderr.
	if !olds.kept.is_empty() and !args.quiet {
		fx.err!("${Clean.kept_note({ count: olds.kept.len(), size: Toolchain.size_text(Clean.kept_bytes(done, olds)) })}\n")
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: Clean.data_old(done, olds) }))
	}
}
