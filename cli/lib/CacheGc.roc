import Args
import Channel
import Clock
import Common
import Compiler
import Fail
import Fx
import Gather
import Item
import Gc
import IndexQuery
import Known
import Locked
import Net
import Manage
import Out
import Pin
import Projects
import RegistryCache
import RocInstall
import Roots
import Temp
import Text
import ToolsHeld
import Trash
import XCache
import toml.Toml

## `tln cache gc` (slice 028 part 1, CLI 6.3, R-GC5, R-GC6, R-GC9, R-GC11, R-CC2, R-CC10, R-PD12, R-PD13). Direct style over `Fx` (TESTING.md 2.2 part C): `Gc` decides, this module orders the calls.
## `Run.tln!` calls `run!` for the command `["cache", "gc"]`. Slice 028b adds the new `Fx` call `tree_info!` and the steps 5b, 6b, 8 (more decisions) and 10 (more paths): the L2 cases `gc/gc1-select` and `gc/gc3-caches` and the L3 case `cache/gc1-real` fix them. The calls, in order (the L2 cases `gc/gc1-select` and `gc/gc2-busy` and the L3 case `cache/gc1-real` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Gc.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-GC11 |
## | 2 | `env_all!`, `Roots.from_env`, one `clock!` (the real time, for the age of temps). The time of Talon is `TALON_NOW` when it is set, else the same real time (`Clock.now`). A bad `TALON_NOW` is a failure of kind `Usage`: `TALON_NOW is not a UTC time: <text>`. | R-EV22 |
## | 3 | Not a dry run: the lock of the item `Roots.item(roots, Gc)` with `NoWait` (`Fx.with_lock!`). `Busy`: no more calls, the line `another tln cache gc runs`, exit 0. A dry run takes no lock (question Q4). Steps 4 to 11 run in the lock. | R-CC10, R-GC11 |
## | 4 | `RocInstall.read_config!` (one `read_files!` of `config.toml`, the warnings on stderr): `gc-age`, `default-roc` | R-GC9 |
## | 5 | One `list_dirs!` with the 6 dirs of `Gc.scan_dirs`. The first result is the listing of the compilers (`Compiler.installed`). | R-CC2, R-LY1 |
## | 5b | (028b) One `list_dirs!` with the one dir `roots.build` (`ROC_CACHE_DIR`, else the cache root): the build-cache dirs. `Gc.entries` makes its entries. A missing dir has no entry. | R-GC2, R-GC3 |
## | 6 | One `read_files!` of `talon/projects.json` (a missing file is no project), `Projects.entries` (a failure is exit 19, R-TF6, and nothing is removed). With one entry or more, one `read_files!` of the project files, in the order of the entries. | R-PD12 |
## | 6b | (028b) The walk of `Gc.protected` over the live projects (`known.live`), only when the listing of `roots.pkgs` has a package dir (`Gc.candidates` with no protected hash has a package). Each `Need(ids)` is one `read_files!` of `Gather.file_of(roots, id)` for the ids, in the order of the ids, and its answers are the new `Gc.Node`s. Never a fetch. No call when no package dir exists or `Need` is empty. | R-GC4 |
## | 7 | With one compiler or more, one `read_files!` with 2 paths for each id, in the order of the ids: `.talon.json`, then `.last-use` (as `roc list`). | R-CC9 |
## | 7b | (061) With one Zig dir or more in the first listing (`Gc.zig_dirs`), one `read_files!` of the `.last-use` of each Zig, in the order of the ids. `Gc.zigs` gives the Zig installs that go. They join `going` after the compilers. | R-D2, R-CC9, R-CC10 |
## | 8 | The decisions: `Gc.projects`, `Manage.rows`, `Gc.toolchains`, `Temp.old` of `Gc.entries` (with the real time), `Manage.compat_of`. Then (028b) `Gc.candidates`, `Gc.asks` and one `tree_info!` with all the asks (no call when `asks` is empty; a dry run calls it too), `Gc.expired` (builds: span `gc-age`, packages: span 86400, both with the real time) and `Gc.sizes`. A dry run stops here and prints. | R-GC5, R-GC6, R-GC3, R-GC2, R-GC4, R-GC11 |
## | 9 | For each toolchain to remove, in the order of the ids: `Fx.with_lock!` on `Roots.item(roots, Toolchain(id))` with `NoWait`. `Busy`: the id is skipped and nothing else is done for it. Held: `random!`, `rename!` of the dir to `Manage.trash_name`, then one `delete!` of the trash dir and the compat dir of the compiler (`Roots.item(roots, Compat(<compat id>))`, none when `compat_of` is `Err`). | R-CC10, R-GC3 |
## | 8b | (049, R-GC7) The `x` entries: `XCache.dirs_of` of the entries of step 5, one `read_files!` of `XCache.manifest_of` of each dir (no call for no dir), `XCache.expired` with the time of Talon, `gc-age` and `kept: []` (the `[tools]` hashes are slice 056). The expired dirs are builds: they join `builds` (the report and `data.builds`) and the one `tree_info!` call. | R-GC7, R-GC9 |
## | 10 | One `delete!` with the stale paths of step 8, then (028b) the expired build dirs, then for each expired package its dir and `<dir>.deps.json` (no call when all are empty). | R-CC2, R-GC6, R-GC2, R-GC4 |
## | 11 | When `Gc.projects` has `gone` entries: `Fx.locked!` on `projects.json`: `read_files!`, `Projects.prune` for the entries of the first pass only (an entry that was added after step 6 stays), `write_atomic!` when something left. | R-PD13, R-CC6 |
## | 12 | The output: `Gc.report` on stdout (`--quiet` hides it, with `--json` it goes to stderr), with `--json` the envelope with `Gc.data` on stdout. | R-OUT2, R-J3 |
CacheGc :: [].{

	## Steps 1 to 12.
	run! : Fx, Args => I32
	run! = |fx, args| match Gc.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(plan) => match gc_flow!(fx, plan, args.registry) {
			Ok(done) => {
				print!(fx, args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## R-EV22, step 2: the real time (for the temps) and the time of Talon (`TALON_NOW`, else the real time) for the ages of toolchains and projects. A bad `TALON_NOW` is a failure of kind `Usage`.
	clocks_of : { env : List((Str, Str)), real : U64 } -> Try({ real : U64, now : U64 }, Fail)
	clocks_of = |facts| {
		talon_now = match facts.env.find_first(|(name, _)| name == "TALON_NOW") {
			Ok((_, text)) => Ok(text)
			Err(_) => Err(NotSet)
		}
		match Clock.now({ talon_now, real: facts.real }) {
			Ok(now) => Ok({ real: facts.real, now })
			Err(BadTime(text)) => Err(Fail.new(Usage, "TALON_NOW is not a UTC time: ${text}"))
		}
	}
}

Clocks : { real : U64, now : U64 }

# What GC did, for the output. No lock for a dry run (Q4).
gc_flow! : Fx, Gc.Plan, Try(Str, [Unset]) => Try(Gc.Done, Fail)
gc_flow! = |fx, plan, flag| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	clocks = CacheGc.clocks_of({ env, real: fx.clock!() })?
	if plan.dry_run {
		work!(fx, roots, clocks, plan, { flag, env: Net.from_env(env).registry, home: RocInstall.env_var(env, "HOME") ?? "" })
	} else {
		match fx.with_lock!(Roots.item(roots, Gc), NoWait, || work!(fx, roots, clocks, plan, { flag, env: Net.from_env(env).registry, home: RocInstall.env_var(env, "HOME") ?? "" })) {
			Ok(done) => Ok(done)
			Err(Busy) => Ok({ dry_run: Bool.False, ran: Bool.False, toolchains: [], skipped: [], compat: [], stale: [], builds: [], pkgs: [], projects: [], sizes: [] })
			Err(Failed(fail)) => Err(fail)
		}
	}
}

# Steps 4 to 11, in the GC lock. All reads come first: a failure there ends the run with nothing removed (D7).
work! : Fx, Roots, Clocks, Gc.Plan, { flag : Try(Str, [Unset]), env : Try(Str, [Unset]), home : Str } => Try(Gc.Done, Fail)
work! = |fx, roots, clocks, plan, registry| {
	# Slice 305 (Design Q712 (J), Q715 (5)): a tag-prefix with 2 sources in `config.toml` is a warning, and GC goes on.
	config = RocInstall.read_config_gc!(fx, roots)?
	# R-GC15, Design Q611: the registry of the run, in the R-RG1 order. A bad value stops GC before any listing.
	current = IndexQuery.setting({ flag: registry.flag, env: registry.env, config: config.registry })?
	age = Gc.age(config.gc_age)
	dirs = Gc.scan_dirs(roots)
	listed = fx.list_dirs!(dirs)
	ids = match listed {
		# Slice 243 (R-GC5, R-CH17): a user-channel build is a toolchain of the rule of a nightly.
		[Ok(found), ..] => Text.sorted(Compiler.installed(found).concat(Compiler.installed_users(found)))
		_ => []
	}
	builds = Gc.entries({ dirs: [roots.build], listed: fx.list_dirs!([roots.build]) })
	entries = Gc.entries({ dirs, listed })
	index = index_listings!(fx, roots, { current, entries })
	known = known_projects!(fx, roots, { now: clocks.now, age })?
	protected = protect!(fx, roots, { live: known.live, entries })
	projects = known.live.map(|project| project.path)
	pinned = toml_pins!(fx, registry.home, known.live).concat(header_pins!(fx, registry.home, known.live, config.channels))
	paths = ids.join_map(|id| [Roots.item(roots, ToolchainMeta(id)), Roots.item(roots, ToolchainLastUse(id))])
	reads = if (ids.is_empty()) [] else fx.read_files!(paths)
	# Slice 305 (R-CH17, R-GC5, Design Q712 (G)): GC never lists or removes an old compiler dir of tln 0.0.4 or older (`tln cache clean` asks for it).
	found = Manage.current_dirs(Manage.found_of(ids, reads), config.channels)
	rows = Manage.rows({ found, default: config.default_roc })
	choices = Gc.toolchains({ rows, projects: known.live, now: clocks.now, age, pinned, default: config.default_roc })
	zig_ids = match listed {
		[Ok(found_dirs), ..] => Gc.zig_dirs(found_dirs)
		_ => []
	}
	zig_reads = if (zig_ids.is_empty()) [] else fx.read_files!(zig_ids.map(|id| Roots.item(roots, ToolchainLastUse(id))))
	zigs = Gc.zigs({ ids: zig_ids, reads: zig_reads, now: clocks.now })
	going = choices.keep_if(|choice| choice.verdict == Remove).map(|choice| choice.id).concat(zigs)
	compat_of = |id| match found.find_first(|each| each.id == id) {
		Ok(each) => Manage.compat_of(each.meta)
		Err(_) => Err(None)
	}
	stale = Temp.old({ entries, now: clocks.real })
	compat = going.keep_oks(|id| compat_of(id).map_ok(|c| Roots.item(roots, Compat(c))))
	aged = aged!(fx, roots, { clocks, age, index, going, compat, stale, entries, builds, protected, projects })
	if plan.dry_run {
		return Ok({ dry_run: Bool.True, ran: Bool.True, toolchains: going, skipped: [], compat, stale, builds: aged.builds, pkgs: aged.pkgs, projects: known.gone, sizes: aged.sizes })
	}
	removed = remove_all!(fx, roots, going.map(|id| { id, compat: compat_of(id) }))?
	gone = stale.concat(aged.builds).concat(aged.pkgs.join_map(|dir| [dir, "${dir}.deps.json"]))
	if !gone.is_empty() {
		_ = fx.delete!(gone)
	}
	prune!(fx, roots, { now: clocks.now, gone: known.gone })?
	Ok({ dry_run: Bool.False, ran: Bool.True, toolchains: removed.held, skipped: removed.busy, compat: removed.compat, stale, builds: aged.builds, pkgs: aged.pkgs, projects: known.gone, sizes: aged.sizes })
}

# Step 6b, R-GC4: the hashes of the packages that live projects use. The walk runs only when a package dir can go (D9). `Need` is answered with the files in the package cache, never with a fetch.
protect! : Fx, Roots, { live : List(Gc.Project), entries : List({ path : Str, is_dir : Bool, mtime : U64 }) } => List(Str)
protect! = |fx, roots, facts| {
	open = Gc.candidates({ roots, entries: facts.entries, builds: [], protected: [], owned: [] })
	if (open.pkgs.is_empty()) [] else walk!(fx, roots, facts.live, [])
}

walk! : Fx, Roots, List(Gc.Project), List(Gc.Node) => List(Str)
walk! = |fx, roots, live, nodes| match Gc.protected({ projects: live, nodes }) {
	Done(hashes) => hashes
	Need(ids) => {
		got = fx.read_files!(ids.map(|id| Gather.file_of(roots, id)))
		walk!(fx, roots, live, nodes.concat(ids.map2(got, |id, read| { id, read })))
	}
}

# Step 8 (028b), R-GC2, R-GC3, R-GC4, R-GC9, R-GC11: the dirs that the age rule removes, and the size of each ask. One `tree_info!` for all asks (D11), also in a dry run. `now` is the real clock (R-EV22).
aged! : Fx, Roots, { clocks : Clocks, age : U64, index : { dirs : List(Str), dir : Str, pages : List({ name : Str, is_dir : Bool, mtime : U64 }) }, going : List(Str), compat : List(Str), stale : List(Str), entries : List({ path : Str, is_dir : Bool, mtime : U64 }), builds : List({ path : Str, is_dir : Bool, mtime : U64 }), protected : List(Str), projects : List(Str) } => { builds : List(Str), pkgs : List(Str), sizes : List(Gc.Sized) }
aged! = |fx, roots, facts| {
	x_reads = x_reads!(fx, roots, facts.entries)
	open = Gc.candidates({ roots, entries: facts.entries, builds: [], protected: facts.protected, owned: [] })
	expired = |kept| XCache.expired({ dirs: x_reads.dirs, reads: x_reads.reads, now: facts.clocks.now, age: facts.age, kept })
	# Slice 056 (R-PT14, R-GC4, R-GC7): the `[tools]` of the live projects keep an `x` entry and a package dir. They are read when something would go without them.
	held = if (!facts.projects.is_empty() and (!expired([]).is_empty() or !open.pkgs.is_empty())) ToolsHeld.of!(fx, facts.projects) else []
	candidates = Gc.candidates({ roots, entries: facts.entries, builds: facts.builds, protected: facts.protected.concat(held), owned: facts.compat })
	x_dirs = expired(held)
	pages = Gc.index_pages({ dir: facts.index.dir, entries: facts.index.pages, now: facts.clocks.real, age: facts.age })
	asks = Gc.asks({ roots, toolchains: facts.going, compat: facts.compat, stale: facts.stale, builds: candidates.builds.concat(x_dirs).concat(facts.index.dirs).concat(pages), pkgs: candidates.pkgs })
	infos = if (asks.is_empty()) [] else fx.tree_info!(asks.map(|ask| ask.path))
	measured = asks.map2(infos, |ask, info| { item: ask.item, path: ask.path, info })
	{
		builds: Gc.expired({ dirs: candidates.builds.concat(facts.index.dirs), measured, now: facts.clocks.real, span: facts.age }).concat(x_dirs).concat(pages),
		pkgs: Gc.expired({ dirs: candidates.pkgs, measured, now: facts.clocks.real, span: 86400 }),
		sizes: Gc.sizes(measured),
	}
}

# Step 5c (slice 237, R-GC15, R-IX5): the registry copies. The one listing of `talon/index/registry` runs only when `talon/index` has a dir `registry`. The listing of `get/` runs only for a registry of the run that has a dir there.
index_listings! : Fx, Roots, { current : [Direct, Registry(Str)], entries : List({ path : Str, is_dir : Bool, mtime : U64 }) } => { dirs : List(Str), dir : Str, pages : List({ name : Str, is_dir : Bool, mtime : U64 }) }
index_listings! = |fx, roots, facts| {
	registry = Text.join(Roots.item(roots, Item.Index), "registry")
	if !facts.entries.any(|e| e.is_dir and e.path == registry) {
		return { dirs: [], dir: "", pages: [] }
	}
	listed = Gc.entries({ dirs: [registry], listed: fx.list_dirs!([registry]) })
	dirs = Gc.index_dirs({ roots, current: facts.current, entries: listed })
	own = match facts.current {
		Direct => Err(None)
		Registry(origin) => Ok(RegistryCache.origin_dir({ roots, origin }))
	}
	match own {
		Ok(dir) if listed.any(|e| e.is_dir and e.path == dir) => {
			get = Text.join(dir, "get")
			pages = match fx.list_dirs!([get]) {
				[Ok(found)] => found
				_ => []
			}
			{ dirs, dir: get, pages }
		}
		_ => { dirs, dir: "", pages: [] }
	}
}

# Step 8b, R-GC7: the manifests of the entry dirs of `talon/x`. The reads come before any removal.
x_reads! : Fx, Roots, List({ path : Str, is_dir : Bool, mtime : U64 }) => { dirs : List(Str), reads : List(Try(Str, [NotFound, Denied, Other(Str)])) }
x_reads! = |fx, roots, entries| {
	dirs = XCache.dirs_of({ roots, entries })
	{ dirs, reads: if (dirs.is_empty()) [] else fx.read_files!(dirs.map(XCache.manifest_of)) }
}

# Step 6, R-PD12: the entries of `projects.json` and the project files. A text that does not parse ends the run (exit 19, R-TF6).
known_projects! : Fx, Roots, { now : U64, age : U64 } => Try({ live : List(Gc.Project), gone : List(Str) }, Fail)
known_projects! = |fx, roots, facts| {
	entries = Known.entries!(fx, roots)?
	reads = if (entries.is_empty()) [] else fx.read_files!(entries.map(|entry| entry.path))
	Ok(Gc.projects({ entries, reads, now: facts.now, age: facts.age }))
}

# Slice 243 (R-GC5, R-CH17, R-PD12, Design Q619 G1): the ids that the root `talon.toml` of the live projects pins with `[toolchain] roc = "=<id>"` (any id: a nightly, a release, a user build). The root is the project search from the directory of the project file
# (`RocInstall.root_toml!`: the workspace root, else the nearest `talon.toml`). A root that two projects share is read once. A project with no root `talon.toml` pins nothing.
toml_pins! : Fx, Str, List(Gc.Project) => List(Str)
toml_pins! = |fx, home, live| {
	var $texts = []
	var $seen = []
	for project in live {
		match RocInstall.root_toml!(fx, { start: Text.dir_of(project.path), home }) {
			Ok(found) => if !$seen.contains(found.path) {
				$seen = $seen.append(found.path)
				$texts = $texts.append(found.text)
			}
			Err(NoProject) => {}
		}
	}
	$texts.keep_oks(
		|text| match Channel.pin_text(text) {
			Ok(value) => match Pin.parse_req(value) {
				Ok(Exactly(id)) => Ok(id)
				_ => Err(None)
			}
			Err(_) => Err(None)
		},
	)
}

# Slice 301 (R-CH17, R-PD12, Design Q708): the user-channel builds that the header pins of the live projects keep. A fork pin maps by its tag-prefix: the tables of the root `talon.toml` of the project first, then those of `config.toml`.
# A pin with no table prints one warning and keeps nothing. GC does not stop on one project.
header_pins! : Fx, Str, List(Gc.Project), List(Channel.Entry) => List(Str)
header_pins! = |fx, home, live, config| {
	var $ids = []
	for project in live {
		tag = match project.text {
			Ok(text) => match Locked.read({ path: project.path, text }) {
				Ok(locked) => match locked.roc {
					Ok(pin) if Channel.fork_name(pin).is_ok() => Ok(pin)
					_ => Err(None)
				}
				Err(_) => Err(None)
			}
			Err(_) => Err(None)
		}
		match tag {
			Ok(pin) => {
				tables = match RocInstall.root_toml!(fx, { start: Text.dir_of(project.path), home }) {
					Ok(found) => match Toml.parse(found.text) {
						Ok(doc) => Channel.entries(Channel.read(doc, found.text).tables)
						Err(_) => []
					}
					Err(NoProject) => []
				}
				kept = Channel.gc_pin({ path: project.path, tag: pin, config, project: tables })
				match kept.warning {
					Ok(text) => fx.err!("warning: ${text}\n")
					Err(None) => {}
				}
				$ids = $ids.concat(kept.ids)
			}
			Err(None) => {}
		}
	}
	$ids
}

# Step 9, R-CC10: each compiler under its own lock with `NoWait`. A busy lock skips it. The result lists are in the order of `ids`.
remove_all! : Fx, Roots, List({ id : Str, compat : Try(Str, [None]) }) => Try({ held : List(Str), busy : List(Str), compat : List(Str) }, Fail)
remove_all! = |fx, roots, going| {
	var $held = []
	var $busy = []
	var $compat = []
	for each in going {
		item = Roots.item(roots, Toolchain(each.id))
		match fx.with_lock!(item, NoWait, || Trash.move!(fx, roots, { item, compat: each.compat })) {
			Ok({}) => {
				$held = $held.append(each.id)
				$compat = $compat.concat(each.compat.map_ok(|c| [Roots.item(roots, Compat(c))]) ?? [])
			}
			Err(Busy) => {
				$busy = $busy.append(each.id)
			}
			Err(Failed(fail)) => return Err(fail)
		}
	}
	Ok({ held: $held, busy: $busy, compat: $compat })
}

# Step 11, R-PD13, R-CC6: under the lock of `projects.json`, the entries of the first read that left are removed from the new text. An entry that was added since stays (D12).
prune! : Fx, Roots, { now : U64, gone : List(Str) } => Try({}, Fail)
prune! = |fx, roots, facts| if facts.gone.is_empty() {
	Ok({})
} else {
	item = Roots.item(roots, ProjectsJson)
	fx.locked!(item, || prune_text!(fx, item, facts))
}

prune_text! : Fx, Str, { now : U64, gone : List(Str) } => Try({}, Fail)
prune_text! = |fx, item, facts| match fx.read_files!([item]) {
	[Ok(text)] => {
		current = Projects.entries({ path: item, text })?
		valid = current.map(|entry| entry.path).keep_if(|path| !facts.gone.contains(path))
		pruned = Projects.prune({ path: item, text, now: facts.now, max_age: Err(NoLimit), valid })?
		if pruned.removed.is_empty() {
			Ok({})
		} else {
			match fx.write_atomic!([{ path: item, content: pruned.text }]) {
				Ok(_) => Ok({})
				Err({ path, err }) => Err(Fail.new(Environment, "cannot write ${path}: ${Str.inspect(err)}"))
			}
		}
	}
	_ => Ok({})
}

# Step 12: the text (hidden by `--quiet`, on stderr with `--json`), and with `--json` the envelope.
print! : Fx, Args, Gc.Done => {}
print! = |fx, args, done| {
	shown = Common.shown_fx(fx, args)
	for line in Gc.report(done) {
		shown.out!(line)
	}
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: Gc.data(done) }))
	}
}
