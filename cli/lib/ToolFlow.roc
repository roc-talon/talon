import AppName
import Args
import Bird
import BuildSkip
import BuildTarget
import Clock
import ClosureIndex
import Common
import Compiler
import Consent
import Fail
import Fetch
import Fx
import FullName
import Github
import Help
import Ident
import Index
import IndexQuery
import Item
import Launch
import LogCheck
import Lookup
import Mode
import Net
import OnPath
import Out
import records.Release
import RocInstall
import Roots
import Scope
import Selector
import Setup
import SetupIo
import Start
import Temp
import Text
import ToolBuild
import ToolCompiler
import ToolCompilerFlow
import ToolInstall
import ToolKind
import ToolsJson
import XTake

## The command `tln tool install owner/app` for a release (slice 046, CLI 6.4, R-CM16, R-T1 to R-T6, R-T8 to R-T12, R-T26 to R-T28, R-SE8, R-ST15, R-LY2, R-LY3, R-CC6). Direct style over `Fx` (TESTING.md 2.2 part C): `ToolInstall` and `ToolsJson` decide, this module
## orders the calls. `Run.run!` calls it for the command `["tool", "install"]`. The calls, in order (the L2 cases `tool/ti1-install` and `ti2-refusals` and the L3 case `tools/ti1-tool-install` fix them):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `ToolInstall.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call). | R-CM16, R-T28 |
## | 2 | `env_all!`, `Roots.from_env`, `Net.from_env`, `Clock.now!` (one `clock!` call), `platform!`, `Setup.bin_dir`, `BuildSkip.target` (no target for the machine: kind `Environment`). | R-LY2, R-LY8, R-T8 |
## | 3 | One `read_files!` of `tools.json` (a missing file is no tool), `ToolsJson.read`. Then `RocInstall.read_config!` (one `read_files!` of `config.toml`: `min-release-age`, R-C7). | R-T4, R-T9 |
## | 4 | `Lookup.find` with the scope `Tool` and `ToolsJson.entities`: the full name (an installed tool with that name or short name, else the name as typed). A failure prints its block, then the failure. | R-SC3, R-AD7 |
## | 5 | `ToolInstall.key`, `ToolsJson.clash`: `Taken` and `Elsewhere` stop before any request (exit 2). With a registry and a name `owner/repo` the stop is after step 6b, because the choice can change the name and the key. | R-T28, R-NM11 |
## | 6 | The release list: `Github.releases!`, `Index.candidates`. `--offline` with no cached page: `Github.no_page_failure`. No candidate: `ToolInstall.no_candidate`, with one `http_get!` of `GET <api>/repos/<owner>/<repo>` (no request with `--offline`) for the default branch. | R-DI2, R-DI12, R-T10 |
## | 6b | With a registry (slice 314b, Design Q723): `app_for!`, the choice of `ToolKind.choose` from the kinds of the rows. `Prefixed(full)`: one line on stderr, then steps 4 and 5 for the name `full` (no `Fx` call). `Several`: exit 2. `NoApp`: step 7 (only an installed tool ends well), then `ToolInstall.no_candidate` with no download. | R-T10 |
## | 7 | `ToolInstall.pick`, `ToolInstall.reuse`: `Keep` ends the command (no build, R-T26). `young`: `ToolInstall.age_note` on stderr. | R-T9, R-T26 |
## | 7b | `entry_verdict!` (review of Q8, fail fast): `list_dirs!` of the bin dir, `SetupIo.have_of!`, `sha256_file!` of the data bin file, `ToolInstall.verdict`. `Foreign`: `ToolInstall.foreign_failure` (exit 2) before the download and the build. The same check runs again under the lock (step 12). | R-ST6, R-ST11 |
## | 8 | For each candidate in order: `Fetch.packages!` of its URL, one `read_files!` of `<pkgs>/<hash>/main.roc`, `Release.read`. A bundle that is not an app is dropped (R-T10). None left: `ToolInstall.no_candidate` with the newest tag. `Locked.read` gives the pin. | R-T10, R-T1, R-FE2 |
## | 8b | `check_platform!` (review of Q9): the platform of the app header, when it is a release URL (`Ident.of_url`): `Fetch.packages!` of it, one `read_files!` of `<pkgs>/<hash>/main.roc`, `BuildTarget.targets_of`, `ToolInstall.native`. `WasmOnly`: `ToolInstall.not_native` (exit 2). A path entry or a header with no `targets` is admitted (no call). | R-T2 |
## | 9 | `compile!` (slice 047): `ToolCompilerFlow.choose!` with the run facts (`Facts.probe_timeout` is `probe.timeout`). The pin is installed (R-T12): no more call. Else the evidence, `--roc`, the prompt, option 2. The calls: the doc table of `ToolCompilerFlow` and `ToolTry`. | R-T11 to R-T21, R-NI8 |
## | 10 | `attempt!` (the build of `choose!`, `ToolTry` and `finish!`): `random!`, `ToolInstall.layout`, `ToolInstall.header_lines` on stderr (the platform line for the first attempt only), `Launch.toolchains!`, `Launch.program!`, `Launch.touch!`, `Launch.child_env!`, `make_dirs!` of the temp dir, one `probes!` with `ToolInstall.build_spec`. An attempt that does not pass deletes the temp dir. `finish!` uses the passed attempt of option 2, else one `attempt!`; a result that is not a pass: `ToolInstall.build_failed`. | R-SE8, R-T11, R-T8, R-T5, R-CC9, R-PX6 |
## | 11 | The lock of `tools.json` (`Fx.locked!` on `Roots.item(ToolsJson)`, `Wait`, R-CC3), for the last step only (R-CC6): `read_files!` and `ToolsJson.read` again, `ToolsJson.clash` again (`Taken`, `Elsewhere`), `list_dirs!` of the bin dir, `SetupIo.have_of!`, `sha256_file!` of the old binary, `ToolInstall.verdict` (`Foreign`: exit 2, nothing is written). | R-CC6, R-T28, R-ST6, R-ST11 |
## | 12 | Under the lock: the check of step 7b again (`entry_verdict!`: the file can appear during the build), then `make_dirs!` of the data bin dir and the bin dir, `copy_file!` of the output to the temp name, `rename!` (R-CC1), `sha256_file!` of the binary, `hard_link!` to the temp name of the entry (else `copy_file!`), `rename!`, then `write_atomic!` of `tools.json` (`ToolsJson.add`). | R-T3, R-T4, R-ST7, R-ST15, R-CC1 |
## | 13 | `delete!` of the temp dir (also after a failure, R-CC2). The output: `ToolInstall.report` (`--quiet` hides it, R-FL4). With `--json` the text goes to stderr and stdout is `Out.json_ok` with `ToolInstall.data`. | R-J1 to R-J4, R-OUT2 |
ToolFlow :: [].{

	## What steps 2 and 3 found (slice 049, `tln x`): the machine, `tools.json` with all fields of each tool, `config.toml`. `ToolBuild.Facts` is this and the name of the app.
	Machine : { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, real : U64, os : Setup.Os, bin : Str, target : Str, tools : List(ToolsJson.Tool), items : List(ToolsJson.Item), min_age : U64, exclude : List(Str), probe_timeout : U64, default_roc : Str, registry : Try({ text : Str, at : Str }, [Unset]), log_key : Try({ text : Str, path : Str, line : U64 }, [Unset]) }

	## Steps 1 to 13.
	run! : Fx, Args => I32
	run! = |fx, args| match ToolInstall.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(plan) => match flow!(fx, args, plan) {
			Ok(done) => {
				print!(fx, args, done)
				0
			}
			Err(fail) => Common.failed!(fx, args, fail)
		}
	}

	## The steps of `flow!` for the other tool commands (slice 048: `ToolGitFlow`, `ToolUpdateFlow`). Each one is the private step with the same name.
	machine_for! : Fx => Try(ToolFlow.Machine, Fail)
	machine_for! = |fx| machine!(fx)

	choose_for! : Fx, Args, { roc : [Auto, Pinned, Installed], flag : ToolCompiler.ConsentFlag }, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolCompilerFlow.Chosen, Fail)
	choose_for! = |fx, args, plan, facts, bundle| choose!(fx, args, plan, facts, bundle)

	## R-T30, R-SO2, R-SO6, R-SO7, R-SO10 (slices 079, 079b): the compiler that a tool command selects: `ROC_TOOLCHAIN`, else `default-roc` (`facts.selected`), else (slice 080, R-SO24 case 3) the newest installed nightly or release (one `list_dirs!`, a note on stderr), else the `roc` on `PATH` (rank 7). The lookup of `PATH` is lazy: a rank above 7 decides with no call (R-SO7), so only the commands with nothing installed make the calls of `OnPath.file!`.
	selected_for! : Fx, ToolBuild.Facts => Str
	selected_for! = |fx, facts| {
		env = toolchain_env(facts.env)
		newest = if (env.is_empty() and facts.selected.is_empty()) newest_of!(fx, facts) else ""
		path = if (env.is_empty() and facts.selected.is_empty() and newest.is_empty()) OnPath.file!(fx, facts.roots, { config: [], project: [] }).map_ok(|found| found.id) else Err(NoCompiler)
		ToolCompiler.selected_of({ env, default: if (newest.is_empty()) facts.selected else newest, path })
	}

	gather_for! : Fx, ToolInstall.Plan => Try(ToolBuild.Facts, Fail)
	gather_for! = |fx, plan| gather!(fx, plan)

	release_list_for! : Fx, Args, ToolBuild.Facts => Try(List(Index.Candidate), Fail)
	release_list_for! = |fx, args, facts| release_list!(fx, args, facts).map_ok(|got| got.list)

	## Slice 092 (R-PT20 step 1, Q9): `release_list_for!` with the texts of the pages of the R-DI2 list that it read (the asset digests of the check come from them, no other call).
	## Slice 206f (R-SC3, R-SC4, R-AD35, Design Q547): `release_list_for!` for `tln tool install` and `tln x`: with a registry (`IndexQuery.setting` of `--registry`, `TALON_REGISTRY` and `registry` of `config.toml`) the list is the R-AP1 read of `FullName.read!`, else the GitHub list.
	## Slice 314c2a (N12): `rows` are the `releases` and `apps` the `apps` of the answer (an app whose file has no prefix). `list` has the candidates of `releases` only: `app_for!` adds those of `apps`. `direct` has no row.
	release_list_with_for! : Fx, Args, ToolBuild.Facts, { selector : Try(Selector, [None]), registry : Try({ text : Str, at : Str }, [Unset]) } => Try({ list : List(Index.Candidate), rows : List(Release.Row), apps : List(Release.Row) }, Fail)
	release_list_with_for! = |fx, args, facts, via| release_list_with!(fx, args, facts, via).map_ok(|got| { list: got.list, rows: got.rows, apps: got.apps })

	## Slice 261d (R-LV1, Q261d-1): the log check of the release at `url` (the first app of `tool install` and `x`), before the platform fetch and the build. No registry in the setting: no check.
	log_check_for! : Fx, Args, ToolBuild.Facts, { registry : Try({ text : Str, at : Str }, [Unset]), log_key : Try({ text : Str, path : Str, line : U64 }, [Unset]), rows : List(Release.Row) }, Str => Try({}, Fail)
	log_check_for! = |fx, args, facts, via, url| LogCheck.tool!(fx, { roots: facts.roots, base: log_base(args, facts, via.registry), offline: args.offline, env: facts.env, config: via.log_key, name: facts.name, url, rows: via.rows })

	## Slice 296 (R-T30 step 2, R-AP4): the registry of the compat read of the app hash: the registry of the setting (`log_base`), `Err(None)` for `direct` and with `--offline` (no request).
	origin_for : Args, ToolBuild.Facts, Try({ text : Str, at : Str }, [Unset]) -> Try(Str, [None])
	origin_for = |args, facts, registry| if (args.offline) Err(None) else log_base(args, facts, registry)

	## Slice 261d: the registry of the list for the log check (`Err(None)` for `direct`).
	log_base_for : Args, ToolBuild.Facts, Try({ text : Str, at : Str }, [Unset]) -> Try(Str, [None])
	log_base_for = |args, facts, registry| log_base(args, facts, registry)

	## Slice 250 (R-B3): the index of the run for the note of a reused build. The setting was read (and checked) by the release list before.
	index_for : Args, ToolBuild.Facts, Try({ text : Str, at : Str }, [Unset]) -> [Direct, Registry]
	index_for = |args, facts, registry| index_kind(args, facts, registry)

	release_pages_for! : Fx, Args, ToolBuild.Facts => Try({ list : List(Index.Candidate), pages : List(Str) }, Fail)
	release_pages_for! = |fx, args, facts| release_list!(fx, args, facts)

	notes_for! : Fx, Args, ToolBuild.Facts, ToolInstall.Picked, Index.Candidate => {}
	notes_for! = |fx, args, facts, picked, newest| notes!(fx, args, facts, picked, newest)

	first_app_for! : Fx, Args, ToolBuild.Facts, List(Index.Candidate) => Try(ToolBuild.Bundle, Fail)
	first_app_for! = |fx, args, facts, order| first_app!(fx, args, facts, { order, git: facts.name })

	## Slice 314b (R-T10, K16, Q314b-K7): `first_app_for!` of a name that `app_for!` chose. `git` is the name in the text `--git <name>@<tag>` of the failure: the repository `owner/repo`.
	first_app_of! : Fx, Args, ToolBuild.Facts, { order : List(Index.Candidate), git : Str } => Try(ToolBuild.Bundle, Fail)
	first_app_of! = |fx, args, facts, run| first_app!(fx, args, facts, run)

	## Slice 314b (R-T10, R-X1, Design Q723): which app `tln tool install owner/repo` and `tln x owner/repo` take, after the release list (`ToolKind.choose_apps`). `name` is the operand name, `list` and `rows` are the answer of `release_list_with_for!` (no row for `direct`: no change).
	## The result has the name that the flow goes on with, its candidates, and `has_app`: `Bool.False` when the kinds say that no row is a live app (K11). `Prefixed` prints `ToolKind.line` on stderr, also with `--quiet` and `--json`. `Several` is the failure of K10.
	## Slice 314c2a (N12, N14, Design Q724): the rows of `apps` count too (`ToolKind.choose_apps`, `ToolKind.candidates_apps`).
	app_for! : Fx, { name : Str, list : List(Index.Candidate), rows : List(Release.Row), apps : List(Release.Row) } => Try({ name : Str, list : List(Index.Candidate), has_app : Bool }, Fail)
	app_for! = |fx, facts| {
		choice = ToolKind.choose_apps({ name: facts.name, rows: facts.rows, apps: facts.apps })
		list = ToolKind.candidates_apps({ name: facts.name, choice, list: facts.list, rows: facts.rows, apps: facts.apps })
		match choice {
			Today | Bare => Ok({ name: facts.name, list, has_app: Bool.True })
			NoApp => Ok({ name: facts.name, list, has_app: Bool.False })
			Prefixed(full) => {
				fx.err!("${ToolKind.line({ typed: facts.name, full })}\n")
				Ok({ name: full, list, has_app: Bool.True })
			}
			Several(names) => Err(ToolKind.several_failure({ typed: facts.name, names }))
		}
	}

	## K11 (R-T10): the failure of a repository with no live app, with the newest tag of the rows.
	no_app : { name : Str, list : List(Index.Candidate) } -> Fail
	no_app = |facts| ToolInstall.no_candidate({ name: facts.name, newest: ToolInstall.newest_tag(facts.list), branch: Err(None) })

	platform_for! : Fx, Args, ToolBuild.Facts, ToolBuild.Bundle => Try({}, Fail)
	platform_for! = |fx, args, facts, bundle| check_platform!(fx, args, facts, bundle).map_ok(|_| {})

	## Slice 338 (R-FE4, R-SO24 case 3, Design Q742 item 1): `platform_for!` that gives the bundle again, with `unpacked` set when the fetch of the platform downloaded the compiler for `roc unbundle`.
	platform_bundle_for! : Fx, Args, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolBuild.Bundle, Fail)
	platform_bundle_for! = |fx, args, facts, bundle| check_platform!(fx, args, facts, bundle)

	compile_for! : Fx, Args, ToolInstall.Plan, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolBuild.Done, Fail)
	compile_for! = |fx, args, plan, facts, bundle| compile!(fx, args, plan, facts, bundle)

	bundle_for! : Fx, Args, ToolBuild.Facts, { version : Str, url : Str, hash : Str } => Try(Try(ToolBuild.Bundle, [NotApp]), Fail)
	bundle_for! = |fx, args, facts, rel| read_bundle!(fx, args, facts, rel)

	package_text_for! : Fx, Args, ToolBuild.Facts, { url : Str, hash : Str } => Try(Str, Fail)
	package_text_for! = |fx, args, facts, pkg| package_text!(fx, args, facts, pkg).map_ok(|got| got.text)
}

log_base : Args, ToolBuild.Facts, Try({ text : Str, at : Str }, [Unset]) -> Try(Str, [None])
log_base = |args, facts, registry| match IndexQuery.setting({ flag: args.registry, env: facts.net.registry, config: registry }) {
	Ok(Registry(origin)) => Ok(origin)
	_ => Err(None)
}

index_kind : Args, ToolBuild.Facts, Try({ text : Str, at : Str }, [Unset]) -> [Direct, Registry]
index_kind = |args, facts, registry| match IndexQuery.setting({ flag: args.registry, env: facts.net.registry, config: registry }) {
	Ok(Registry(_)) => Registry
	_ => Direct
}

# Steps 2 to 13.
flow! : Fx, Args, ToolInstall.Plan => Try(ToolBuild.Done, Fail)
flow! = |fx, args, plan| {
	gathered = gather_with!(fx, plan)?
	typed = gathered.facts
	# Slice 314b (K9): with a registry the kinds of the rows can change the name `owner/repo` to `owner/repo/<shown>`, and the key with it. So the check of the binary name waits for the choice.
	open = typed.name.split_on("/").len() == 2 and index_kind(args, typed, gathered.registry) == Registry
	if !open {
		gathered.clash?
	}
	# Slice 049 (R-B7): with `--offline` a matching `x` entry is taken first, and no list is read.
	if args.offline and gathered.clash.is_ok() {
		match XTake.offline!(fx, args, { facts: gathered.offline, selector: plan.ref.selector })? {
			Ok(done) => return Ok(done)
			Err(NoMatch) => {}
		}
	}
	listed = match release_list_with!(fx, args, typed, { selector: plan.ref.selector, registry: gathered.registry }) {
		Ok(got) => got
		Err(fail) => {
			gathered.clash?
			return no_list!(fx, args, { plan, facts: gathered.offline, fail })
		}
	}
	chosen = ToolFlow.app_for!(fx, { name: typed.name, list: listed.list, rows: listed.rows, apps: listed.apps })?
	list = chosen.list
	# Slice 314c2a (N13): the log check of a tool finds the row of the release in `releases` and in `apps`.
	log_rows = listed.rows.concat(listed.apps)
	named = name_facts(gathered.machine, plan, chosen.name)?
	named.clash?
	facts = named.facts
	# K9: the flow of a typed full name takes a matching `x` entry first with `--offline` (R-B7).
	if args.offline and facts.name != typed.name {
		match XTake.offline!(fx, args, { facts: [facts], selector: plan.ref.selector })? {
			Ok(done) => return Ok(done)
			Err(NoMatch) => {}
		}
	}
	picking = ToolInstall.pick({ name: facts.name, list, selector: plan.ref.selector, now: facts.now, min_age: facts.min_age, exclude: facts.exclude })
	picked = if (chosen.has_app) picking? else picking.map_err(|_| ToolFlow.no_app({ name: facts.name, list }))?
	newest = match picked.order.first() {
		Ok(first) => first
		Err(_) => return Err(Fail.new(Internal, "no release was picked"))
	}
	installed = match facts.entries.find_first(|e| e.key == facts.key) {
		Ok(entry) => Ok(entry)
		Err(_) => Err(None)
	}
	match ToolInstall.reuse({ installed, selector: plan.ref.selector, first: newest.ident.version }) {
		Keep(version) => return Ok({ how: Present, key: facts.key, name: facts.name, version, bin: Text.join(facts.bin, facts.file), built: Err(None) })
		Build => {}
	}
	# K11: no live app in the rows. No download.
	if !chosen.has_app {
		return Err(ToolFlow.no_app({ name: facts.name, list }))
	}
	match XTake.online!(fx, args, { facts, selector: plan.ref.selector, list, newest, index: index_kind(args, facts, gathered.registry), log: { base: log_base(args, facts, gathered.registry), config: gathered.log_key, rows: log_rows } })? {
		Ok(done) => return Ok(done)
		Err(NoMatch) => {}
	}
	notes!(fx, args, facts, picked, newest)
	ToolBuild.entry_verdict!(fx, facts, Fresh)?
	bundle = first_app!(fx, args, facts, { order: picked.order, git: typed.name })?
	# Slice 261d (Q261d-1): the log check of the release of the first app, before the platform fetch, the build and any write.
	ToolFlow.log_check_for!(fx, args, facts, { registry: gathered.registry, log_key: gathered.log_key, rows: log_rows }, bundle.url)?
	checked = check_platform!(fx, args, facts, bundle)?
	# Slice 296 (R-T30 step 2, R-AP4): the registry of the compat read of the app hash.
	compile!(fx, args, plan, { ..facts, origin: ToolFlow.origin_for(args, facts, gathered.registry) }, checked)
}

# Steps 2 to 5: the machine, `tools.json`, `config.toml`, the full name, the binary name.
gather! : Fx, ToolInstall.Plan => Try(ToolBuild.Facts, Fail)
gather! = |fx, plan| {
	gathered = gather_with!(fx, plan)?
	gathered.clash?
	Ok(gathered.facts)
}

# Slice 206f: `gather!` and the `registry` key of `config.toml` that step 3 read (`IndexQuery.setting`, no new call). Slice 314b: `clash` is the stop of step 5 (`name_facts`), which the caller applies, and `machine` is what `name_facts` needs for another name.
# Slice 314c2a (N16): `offline` are the facts of the names that the operand can mean when no list is read (`AppName.offline_names`), the typed name first. A name that clashes with another tool is left out.
gather_with! : Fx, ToolInstall.Plan => Try({ facts : ToolBuild.Facts, offline : List(ToolBuild.Facts), clash : Try({}, Fail), machine : ToolFlow.Machine, registry : Try({ text : Str, at : Str }, [Unset]), log_key : Try({ text : Str, path : Str, line : U64 }, [Unset]) }, Fail)
gather_with! = |fx, plan| {
	m = machine!(fx)?
	name = full_name!(fx, plan, entries_of(m))?
	named = name_facts(m, plan, name)?
	others = AppName.offline_names(name).drop_first(1).keep_oks(
		|other| match name_facts(m, plan, other) {
			Ok({ facts, clash: Ok({}) }) => Ok(facts)
			_ => Err(Clash)
		},
	)
	Ok({ facts: named.facts, offline: [named.facts].concat(others), clash: named.clash, machine: m, registry: m.registry, log_key: m.log_key })
}

entries_of : ToolFlow.Machine -> List(ToolsJson.Entry)
entries_of = |m| m.tools.map(|t| { key: t.key, name: t.name, source: t.source })

# Step 5: the facts of the app `name`, with its binary name. `clash` is the answer of the check of that name against `tools.json` (R-T28, R-NM11). Pure.
name_facts : ToolFlow.Machine, ToolInstall.Plan, Str -> Try({ facts : ToolBuild.Facts, clash : Try({}, Fail) }, Fail)
name_facts = |m, plan, name| {
	entries = entries_of(m)
	key = match plan.as_name {
		Ok(_) => ToolInstall.key({ plan, name })
		Err(Unset) => match ToolInstall.installed_key({ entries, name }) {
			Ok(installed) => installed
			Err(None) => ToolInstall.key({ plan, name })
		}
	}
	# Slice 232 (R-TF8): an item that needs a newer tln, with this key or this name, stops the install.
	for ref in [key, name] {
		match ToolsJson.newer_for({ items: m.items, ref }) {
			Ok(n) => return Err(ToolsJson.newer_fail({ path: Roots.item(m.roots, Item.ToolsJson), item: n }))
			Err(None) => {}
		}
	}
	clash = match ToolsJson.clash({ entries, key, name }) {
		Taken(other) => Err(ToolInstall.clash_failure({ key, taken: other.name, name }))
		Elsewhere(other) => Err(ToolInstall.elsewhere_failure({ key: other.key, name }))
		_ => Ok({})
	}
	Ok({ facts: { env: m.env, roots: m.roots, net: m.net, now: m.now, real: m.real, os: m.os, bin: m.bin, target: m.target, entries, min_age: m.min_age, exclude: m.exclude, probe_timeout: m.probe_timeout, name, key, file: ToolInstall.file_name({ os: m.os, key }), selected: Fetch.selected({ held: "", default: m.default_roc }) }, clash })
}

# Slice 049 (R-B7): a release list that fails with the kind `Network` (no network, and no `--offline`) is the offline case: a matching `x` entry is offered. No match, or another kind: the failure of the list.
no_list! : Fx, Args, { plan : ToolInstall.Plan, facts : List(ToolBuild.Facts), fail : Fail } => Try(ToolBuild.Done, Fail)
no_list! = |fx, args, run| match run.fail.kind {
	Network if !args.offline => match XTake.offline!(fx, args, { facts: run.facts, selector: run.plan.ref.selector })? {
		Ok(done) => Ok(done)
		Err(NoMatch) => Err(run.fail)
	}
	_ => Err(run.fail)
}

# Steps 2 and 3: the machine, `tools.json`, `config.toml`.
machine! : Fx => Try(ToolFlow.Machine, Fail)
machine! = |fx| {
	env = fx.env_all!()
	roots = Roots.of_run!(fx, env)?
	net = Net.from_env(env)
	times = Clock.times!(fx, env)?
	now = times.now
	host = fx.platform!()
	bin = Setup.bin_dir({ os: host.os, env })?
	target = match BuildSkip.target(host) {
		Ok(known) => known
		Err(Unknown) => return Err(Fail.new(Environment, "tln has no build target for this machine"))
	}
	tools_file = Roots.item(roots, Item.ToolsJson)
	tools_text = SetupIo.read_text!(fx, tools_file)?
	tools = ToolsJson.manifest({ path: tools_file, text: tools_text })?
	items = ToolsJson.items({ path: tools_file, text: tools_text })?
	config = RocInstall.read_config!(fx, roots)?
	Ok({ env, roots, net, now, real: times.real, os: host.os, bin, target, tools, items, min_age: config.min_release_age ?? 172800, exclude: config.min_release_age_exclude, probe_timeout: ToolBuild.probe_timeout(config), default_roc: config.default_roc ?? "", registry: config.registry, log_key: config.log_key })
}

# Step 4 (R-SC3, R-AD7): an installed tool by its name or short name, else the name as typed. A failure prints its block first.
full_name! : Fx, ToolInstall.Plan, List(ToolsJson.Entry) => Try(Str, Fail)
full_name! = |fx, plan, entries| match Lookup.find(Scope.Tool, plan.ref, ToolsJson.entities(entries)) {
	Ok(Lookup.Existing(found)) => Ok(found.name)
	Ok(Lookup.New(name)) => Ok(name)
	Err({ fail, block }) => {
		if (!block.is_empty()) fx.err!(block)
		Err(fail)
	}
}

# Step 6 (R-DI2, R-DI12, R-T10): the candidates of the repo. No candidate is the failure of R-T10.
release_list! : Fx, Args, ToolBuild.Facts => Try({ list : List(Index.Candidate), pages : List(Str) }, Fail)
release_list! = |fx, args, facts| {
	# Slice 279c (R-SC8, Q279b-5): `owner/repo/<shown>` reads the list of the repo `owner/repo` and keeps the candidates of its own name (Q279-5).
	(owner, repo) = match Ident.github_repo(facts.name) {
		Ok(r) => (r.owner, r.repo)
		Err(NotGithub) => return Err(Fail.new(Usage, "'${facts.name}' is not an owner/repo name. tln tool install reads the releases of GitHub repos only."))
	}
	fetched = Github.releases!(fx, { net: facts.net, roots: facts.roots, owner, repo, now: facts.?real ?? facts.now, offline: args.offline })?
	match fetched.source {
		Missing => return Err(Github.no_page_failure(facts.name))
		Cached(time) => fx.err!("${Github.offline_line(time)}\n")
		Live => {}
	}
	# Slice 314c2a (N16): for the derived name of the repository the files with no prefix are candidates too.
	listed = match Index.tool_candidates({ owner, repo, pages: fetched.pages, known: [], name: facts.name }) {
		Ok(got) => got
		Err(BadPage(n)) => return Err(Fail.new(Network, "the release list of ${facts.name} (page ${n.to_str()}) is not a list of releases"))
	}
	for w in listed.warnings {
		fx.err!("warning: ${w}\n")
	}
	if listed.list.is_empty() {
		return Err(ToolInstall.no_candidate({ name: facts.name, newest: Err(None), branch: default_branch!(fx, args, facts) }))
	}
	Ok({ list: listed.list, pages: fetched.pages })
}

# R-T10: the default branch of a repo with no release. One request, never with `--offline`, with the token of the other GitHub requests (R-RG3). Any problem is `Err(None)`.
default_branch! : Fx, Args, ToolBuild.Facts => Try(Str, [None])
default_branch! = |fx, args, facts| if args.offline {
	Err(None)
} else {
	# Slice 279c: the repo of a prefixed name is `owner/repo`.
	repo_name = match Ident.github_repo(facts.name) {
		Ok(r) => "${r.owner}/${r.repo}"
		Err(NotGithub) => facts.name
	}
	url = "${facts.net.api}/repos/${repo_name}"
	gh = match facts.net.token {
		AskGh => Github.ask_gh!(fx)
		_ => Err(None)
	}
	token = Net.token({ plan: facts.net.token, gh })
	match fx.http_get!({ url, headers: Net.headers({ token, etag: Err(None) }) }) {
		Ok(answer) => ToolInstall.branch_of({ status: answer.status, body: answer.body })
		Err(_) => Err(None)
	}
}

# Slice 206f (R-SC3, R-SC4, R-AD35, R-AD36, R-AD37, Design Q430, Q547): step 6 with a registry. `direct` is `release_list!`. With a registry the list is the answer of R-AP1 (`FullName.read!`: the guard, the ingest of a 404, `--offline` with the kept copy).
# The kind of a candidate comes from the archive header (R-T10), so there is no closure query. A selector that keeps no release is an empty list: `ToolInstall.pick` gives the text of the command (`<name> has no release <v>`). A list with no release: R-T10 as `release_list!`.
release_list_with! : Fx, Args, ToolBuild.Facts, { selector : Try(Selector, [None]), registry : Try({ text : Str, at : Str }, [Unset]) } => Try({ list : List(Index.Candidate), pages : List(Str), rows : List(Release.Row), apps : List(Release.Row) }, Fail)
release_list_with! = |fx, args, facts, via| match IndexQuery.setting({ flag: args.registry, env: facts.net.registry, config: via.registry })? {
	Direct => release_list!(fx, args, facts).map_ok(|got| { list: got.list, pages: got.pages, rows: [], apps: [] })
	Registry(origin) => {
		typed = match via.selector {
			Ok(selector) => Ok({ selector, text: selector_text(selector) })
			Err(None) => Err(None)
		}
		read = FullName.read_real!(fx, { net: facts.net, roots: facts.roots, origin, version: Help.version, now: facts.now, real: facts.?real ?? facts.now, offline: args.offline, name: facts.name, selector: typed, snapshot: Err(None), known: [], source: IndexQuery.source({ flag: args.registry, env: facts.net.registry, config: via.registry }), send: Bool.True })?
		match read {
			NoMatch => Ok({ list: [], pages: [], rows: [], apps: [] })
			SourceBuild => Err(Fail.new(Internal, "${facts.name}: a source build is not read from the registry"))
			Found(releases) => {
				list = ClosureIndex.candidates({ releases: releases.releases.keep_if(|r| !r.yanked), artifacts: [], name: facts.name })
				# Slice 314c2a (N12): a repository whose only release is an app with no file prefix has its row in `apps`.
				live_apps = releases.apps.keep_if(|r| !r.yanked)
				has_app = AppName.offline_names(facts.name).any(|name| !AppName.app_candidates({ apps: live_apps, name }).is_empty())
				if list.is_empty() and !has_app {
					Err(ToolInstall.no_candidate({ name: facts.name, newest: Err(None), branch: default_branch!(fx, args, facts) }))
				} else {
					Ok({ list, pages: [], rows: releases.releases, apps: releases.apps })
				}
			}
		}
	}
}

# The text after `@` of a selector, for the message of `FullName.compiler_only` (a nightly tag or a step).
selector_text : Selector -> Str
selector_text = |selector| match selector {
	Exact(text) | Range(text) | Nightly(text) | GitSha(text) | GitRef(text) => text
	Latest => "latest"
	Step(n) => if (n >= 0) "+${n.to_str()}" else n.to_str()
}

# Step 7 (R-T9, R-C16): the notes on stderr for a build. The note of a release that only a pattern kept is hidden by `--quiet` (R-FL4).
notes! : Fx, Args, ToolBuild.Facts, ToolInstall.Picked, Index.Candidate => {}
notes! = |fx, args, facts, picked, newest| {
	match picked.note {
		Ok(note) => fx.err!("note: ${note}\n")
		Err(None) => {}
	}
	if picked.young {
		fx.err!("note: ${ToolInstall.age_note({ name: facts.name, version: newest.ident.version, published_at: newest.published_at, now: facts.now, min_age: facts.min_age })}\n")
	}
	match picked.kept {
		Ok(text) if !args.quiet => fx.err!("note: ${text}\n")
		_ => {}
	}
}

# Step 8 (R-T10, R-T1): the first candidate, newest first, whose bundle is an app. None left is the failure of R-T10 with the newest tag.
# `git` is the name in the failure (slice 314b, K16): the operand name, as `--git` takes a repository.
first_app! : Fx, Args, ToolBuild.Facts, { order : List(Index.Candidate), git : Str } => Try(ToolBuild.Bundle, Fail)
first_app! = |fx, args, facts, run| {
	match try_each!(fx, args, facts, run.order)? {
		Ok(bundle) => Ok(bundle)
		Err(None) => Err(ToolInstall.no_candidate({ name: run.git, newest: ToolInstall.newest_tag(run.order), branch: Err(None) }))
	}
}

try_each! : Fx, Args, ToolBuild.Facts, List(Index.Candidate) => Try(Try(ToolBuild.Bundle, [None]), Fail)
try_each! = |fx, args, facts, rest| match rest {
	[] => Ok(Err(None))
	[cand, .. as more] => match read_app!(fx, args, facts, cand)? {
		Ok(bundle) => Ok(Ok(bundle))
		Err(NotApp) => try_each!(fx, args, facts, more)
	}
}

# One candidate: fetch the bundle, read its header (R-T1). A bundle that is no app is `NotApp`.
read_app! : Fx, Args, ToolBuild.Facts, Index.Candidate => Try(Try(ToolBuild.Bundle, [NotApp]), Fail)
read_app! = |fx, args, facts, cand| read_bundle!(fx, args, facts, { version: cand.ident.version, url: cand.url, hash: cand.ident.hash })

# The bundle of one release: fetched when its dir is missing, its `main.roc` read as an app header. `dir` is the package dir, the source is the release, there is no `--path`.
read_bundle! : Fx, Args, ToolBuild.Facts, { version : Str, url : Str, hash : Str } => Try(Try(ToolBuild.Bundle, [NotApp]), Fail)
read_bundle! = |fx, args, facts, rel| {
	got = package_text!(fx, args, facts, { url: rel.url, hash: rel.hash })?
	dir = Roots.item(facts.roots, Item.Package(rel.hash))
	match ToolBuild.app_header({ path: Text.join(dir, "main.roc"), text: got.text })? {
		Ok(header) => Ok(Ok({ version: rel.version, url: rel.url, hash: rel.hash, dir, source: Release({ version: rel.version, url: rel.url }), path: Err(None), pin: header.pin, pf: header.pf, hashes: header.hashes, unpacked: got.unpacked }))
		Err(NotApp) => Ok(Err(NotApp))
	}
}

# The text of the `main.roc` of a package that is fetched when its dir is missing (R-FE2, R-FE7). Slice 338: `unpacked` is the compiler that the fetch downloaded for `roc unbundle` (`Fetch.packages_with!`).
package_text! : Fx, Args, ToolBuild.Facts, { url : Str, hash : Str } => Try({ text : Str, unpacked : Try(Str, [None]) }, Fail)
package_text! = |fx, args, facts, pkg| {
	fetched = Fetch.packages_with!(fx, { roots: facts.roots, urls: [pkg.url], offline: args.offline, unbundler: Choose({ selected: facts.selected, none: Download({ scope: Outside, exclude: [], downloads: downloads_of(args, facts) }) }), downloader: facts.net.downloader })
	match fetched.results {
		[Ok(_)] => {}
		[Err(fail)] => return Err(fail)
		_ => return Err(Fail.new(Internal, "the fetch of ${pkg.url} gave no answer"))
	}
	path = Text.join(Roots.item(facts.roots, Item.Package(pkg.hash)), "main.roc")
	match fx.read_files!([path]) {
		[Ok(text)] => Ok({ text, unpacked: fetched.unpacked })
		_ => Err(Fail.new(Environment, "cannot read ${path}"))
	}
}

# R-FE4, R-SO14 (2), R-DL1 to R-DL6: the consent facts of the download of a compiler that the unpack of a bundle needs. `--allow-downloads` answers this download (R-NI5, Design Q719), in `tool install`, `x`, `tool update` and `tool rebuild`. It does not answer the pin download (R-NI8): that one does not read this record.
downloads_of : Args, ToolBuild.Facts -> Start.Downloads
downloads_of = |args, facts| {
	auto: Consent.auto_install(facts.env),
	allow: if (args.options.any(|(name, _)| name == "--allow-downloads")) Ok(Yes) else Err(NoFlag),
	yes: args.yes,
	mode: Mode.from_env({ env: Dict.from_list(facts.env), json: args.json }),
	quiet: args.quiet,
	offline: args.offline,
	env: facts.env,
}

# Step 8b (R-T2): the platform of the app must make a native executable. A path entry and a header with no `targets` are admitted.
# Slice 338: the result is the bundle, with `unpacked` set when the fetch of the platform downloaded the compiler.
check_platform! : Fx, Args, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolBuild.Bundle, Fail)
check_platform! = |fx, args, facts, bundle| match bundle.pf {
	Err(None) => Ok(bundle)
	Ok(url) => match Ident.of_url(url) {
		Err(Foreign) => Ok(bundle)
		Ok(ident) => {
			got = package_text!(fx, args, facts, { url, hash: ident.hash })?
			match ToolInstall.native(BuildTarget.targets_of(got.text)) {
				Native => Ok(
					match got.unpacked {
						Ok(id) => { ..bundle, unpacked: Ok(id) }
						Err(None) => bundle
					},
				)
				WasmOnly(names) => Err(ToolInstall.not_native({ name: facts.name, version: bundle.version, hash: ident.hash, names }))
			}
		}
	}
}

# Steps 9 to 12: the compiler (`ToolCompilerFlow.choose!`: the pin, the evidence, the prompt, option 2), the build, then the install.
compile! : Fx, Args, ToolInstall.Plan, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolBuild.Done, Fail)
compile! = |fx, args, plan, facts, bundle| {
	chosen = choose!(fx, args, { roc: plan.roc, flag: Yes }, facts, bundle)?
	ToolBuild.finish!(fx, args, facts, bundle, chosen)
}

# Step 9 (R-X1): the compiler choice (`ToolCompilerFlow.choose!`: the pin, the evidence, the prompt, option 2) with the run facts of the build.
choose! : Fx, Args, { roc : [Auto, Pinned, Installed], flag : ToolCompiler.ConsentFlag }, ToolBuild.Facts, ToolBuild.Bundle => Try(ToolCompilerFlow.Chosen, Fail)
choose! = |fx, args, plan, facts, bundle| {
	run = {
		env: facts.env,
		roots: facts.roots,
		now: facts.now,
		target: facts.target,
		name: facts.name,
		version: bundle.version,
		bundle: bundle.hash,
		pin: bundle.pin,
		pf: ToolBuild.pf_hash(bundle),
		hashes: bundle.hashes,
		roc: plan.roc,
		timeout: facts.probe_timeout,
		# Slice 338 (R-SO24 case 3, Q742 item 1): the compiler that the unpack downloaded is `default-roc` now, so it is the selected compiler (rank 6) and no note of case 3 is printed.
		selected: ToolFlow.selected_for!(fx, { ..facts, selected: ToolCompiler.selected_after_unpack({ default: facts.selected, unpacked: bundle.?unpacked ?? Err(None) }) }),
		origin: facts.?origin ?? Err(None),
		dir: bundle.dir,
		flag: plan.flag,
	}
	ToolCompilerFlow.choose!(fx, args, run, { build: |req| ToolBuild.attempt!(fx, args, facts, bundle, req) })
}

# R-SO6, R-SO24 case 3: rank 6 with no `default-roc` is the newest installed nightly or release. One `list_dirs!`, and the note on stderr when a compiler is found. `""` when none is installed.
newest_of! : Fx, ToolBuild.Facts => Str
newest_of! = |fx, facts| {
	installed = Launch.toolchains!(fx, facts.roots)
	# Slice 269c3 (B12, Q269c3-3 (a)): the times only for 2 installed nightlies of one day.
	match Compiler.newest_installed({ installed, times: Launch.newest_times!(fx, facts.roots, installed) }) {
		Ok(id) => {
			fx.err!("note: ${Compiler.newest_note(id)}\n")
			id
		}
		Err(None) => ""
	}
}

# R-SO2: `ROC_TOOLCHAIN` (rank 2), `""` when it is not set.
toolchain_env : List((Str, Str)) -> Str
toolchain_env = |env| match env.find_first(|(name, _)| name == "ROC_TOOLCHAIN") {
	Ok((_, text)) => text
	Err(_) => ""
}

# Step 13: the line on stdout (`--quiet` hides it), or with `--json` the line on stderr and the envelope on stdout.
print! : Fx, Args, ToolBuild.Done => {}
print! = |fx, args, done| {
	shown = Common.shown_fx(fx, args)
	shown.out!(ToolInstall.report({ how: done.how, key: done.key, name: done.name, version: done.version }))
	if args.json {
		fx.out!(Out.json_ok({ command: args.typed, data: ToolInstall.data(done) }))
	}
	# Slice 289 (R-SY1, R-SY29, R-SY31): `tool snatch` (and `twig snatch`) names the tool and its version when it installed or replaced it.
	if args.command == ["tool", "install"] and done.how != Present and Bird.themed(args) {
		fx.out!(Bird.lines([Snatched(done.key, done.version)]))
	}
}
