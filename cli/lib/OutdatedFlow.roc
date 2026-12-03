import Args
import AuditResolve
import ClosureIndex
import Common
import Db
import Epochs
import Facts
import Fail
import Fetch
import Fx
import Ident
import IndexQuery
import Install
import InstallFlow
import JsonDoc
import Known
import Ls
import Matrix
import Nightlies
import Out
import Outdated
import PickFlow
import PickIndex
import PickLoop
import Pin
import ResolveBase
import ResolveLoad
import ShareHook
import Toolchain
import Vars

## The command code of `tln outdated` (slice 040, R-CM6, TESTING.md 2.2 part C). The pure part is `Outdated`. It resolves nothing, runs no probe, downloads no archive and no compiler, and writes no header and no `talon.toml`.
##
## The steps of `run!`, in order (the L2 cases `outdated/od1-table` and `outdated/od2-edges` fix the calls):
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | `Outdated.read(args)`. A failure is printed with `Common.failed!` (no `Fx` call) | R-FL5, R-FL7, R-CM6 |
## | 2 | `Install.begin!`, then `Known.record!` of the canonical member files (the only write of the run besides the index cache and the compiler list pins) | R-PD1 to R-PD9, R-PD14 |
## | 3 | `ResolveLoad.load!`: the member files and the `talon.toml` files (one `read_files!`). The members are the current member, else all members (as `tln list`) | R-PD5, R-PD6 |
## | 4 | `Vars.build` for each member: the groups, the ranges, the host | R-ID2, R-I2 to R-I4, R-WS1 |
## | 5 | `PickIndex.index!` for the groups of the `Indexed` hosts, one call for all of them (R-DI1: the rows of `tln outdated` are listed). No call when there is no such group. `--offline` uses the cache pages (R-DI12). | R-DI1, R-DI2, R-DI12 |
## | 6 | `Outdated.versions` for each group | R-C1, R-C6, R-C7, R-UP1 |
## | 7 | Only when a row is behind: the compiler list (`PickLoop.releases!`, at most once), then one `Facts.load!` for the keys (hash, release of D, `any`) of the rows. An empty or unread list gives `Unread` and no query | R-EP11, R-EF1 |
## | 8 | The output (below) | R-J1 to R-J6, R-FL4, R-OUT4 |
##
## Slice 206e2 (R-CV1, R-AP16, R-AP74 row 4, R-RG1, R-RG4, R-DI1): with a registry (`--registry`, `TALON_REGISTRY`, `config.toml`: `InstallFlow.setting_of` after step 3), before step 5: the registry compiler list (`PickLoop.first_releases!`, also when no row is behind: the window needs it),
## then the guard and one closure query (`PickFlow.report_query!`) with `IndexQuery.report_groups` of the shown variables and the `Report` window of the list (no `compilers` member when no compiler is allowed: no stop). Step 5 reads the candidates from the answer.
## Step 7 uses that list as D (no second read). Slice 206e3 (R-EP12, R-EP15, R-EF3, R-PB3): step 7 adds the rank 2 facts of the `runs` and `nearest` of the answer after the local rows, and gives the epochs of the answer to `Outdated.range_of` (`evidence_of`).
##
## Output. The notes of the index (the offline line, the warnings of `Index.candidates`) go to stderr as in the other commands. stdout is `Outdated.text` of each member, or with `--json` only the envelope
## `Out.json_ok({ command: args.typed, data: Outdated.data(members) })`. The answer is not hidden by `--quiet` (R-FL4). The exit code is 0 when the report was made (question Q3). A failure is printed with `Common.failed!`.
OutdatedFlow :: [].{

	## The exit code of the command (the steps above).
	run! : Fx, Args => I32
	run! = |fx, args| match Outdated.read(args) {
		Err(fail) => Common.failed!(fx, args, fail)
		Ok(_) => match flow!(fx, args) {
			Err(fail) => ShareHook.failed!(fx, args, fail)
			Ok(done) => {
				AuditResolve.print_owners!(fx, done.owners)
				# Slice 206e4 (R-AP30, Design Q537, Q540): the index notes come after the table, and `data.index_notes` after `members`. `--quiet` hides the notes.
				texts = match done.ran {
					Ok(found) => ShareHook.notes(found)
					Err(None) => []
				}
				if args.json {
					fx.out!(Out.json_ok({ command: args.typed, data: ShareHook.with_index_notes(AuditResolve.with_owners(Out.with_fell_member(Outdated.data_moved(done.members, done.moved, done.pins), done.fell), done.owners), done.ran) }))
				} else {
					for member in done.members {
						fx.out!(Outdated.text_moved(member, done.moved, done.pins))
					}
				}
				if !args.quiet and !args.json {
					for text in texts {
						fx.out!("note: ${text}\n")
					}
				}
				ShareHook.send!(fx, done.ran, 0)
				0
			}
		}
	}
}

# A row with the hash of its current release (the key of its facts), before the range is read.
Pending : { file : Str, rows : List({ row : Outdated.Row, hash : Str }), fixed : List(Str) }

# Steps 2 to 8 of the table above.
flow! : Fx, Args => Try({ members : List(Outdated.Member), moved : List(Outdated.Moved), pins : List(Outdated.Pin), owners : List(JsonDoc), ran : Try(Fail.Ran, [None]), fell : Try({ registry : Str, cause : Str }, [None]) }, Fail)
flow! = |fx, args| {
	start = Install.begin!(fx, args)?
	Known.record!(fx, { roots: start.roots, files: Install.canonical_files!(fx, start.project), now: start.now })?
	asked = { ..Ls.request_of(args, start), command: Update, registry: Setting(args.registry) }
	loaded = ResolveLoad.load!(fx, asked)?
	set = { ..InstallFlow.setting_of(asked, loaded)?, selected: Fetch.selected({ held: "", default: loaded.config.default_roc ?? "" }), none: ResolveBase.no_rank(asked, loaded) }
	# R-WS7: one `Vars.build` over all members, as `ResolveLoad.prepared!`, so a key of one member limits the group for every member.
	built = Vars.build({ members: loaded.members, priority: loaded.intent.resolution.priority })?
	settings = ResolveBase.settings_of(set, loaded)
	current = start.project.file ?? ""
	named = loaded.members.keep_if(|m| m.file == current)
	shown = (if (named.is_empty()) loaded.members else named).map(|m| m.file)
	vars = built.vars.keep_if(|v| v.uses.any(|u| shown.contains(u.file)))
	names = vars.keep_oks(|v| indexed_name(v)).fold([], |found, name| if (found.contains(name)) found else found.append(name))
	# Slice 206e2: with a registry the list comes first, then the query with the `Report` window.
	(listed, request) = match set.registry {
		Read(query) => {
			read = PickLoop.first_releases!(fx, set)
			list = read.releases
			window = Report(ResolveBase.compiler_domain(set, loaded, settings, { releases: list, snapshot: query.snapshot }))
			queried = PickFlow.report_query!(fx, ResolveBase.routed({ ..set, registry: Read({ ..query, window, listed: Bool.True }) }, read.fell), loaded, IndexQuery.report_groups(vars))?
			(Ok(list), queried)
		}
		_ => (Err(NotRead), set)
	}
	# Slice 206e4 (R-SH4, Design Q533): a failure after the closure answer carries the run.
	ran = ShareHook.ran_of(request, { notes: Bool.True, second: Err(NotRead) })
	# Slice 269c3 (B14, Q269c3-1 (a), Q269c3-4): H of each shown member is its own `roc:` pin, else `default-roc`, else none (`""`).
	default = loaded.config.default_roc ?? ""
	helds = shown.map(|file| (file, loaded.members.find_first(|m| m.file == file).map_ok(|m| m.locked.roc ?? default) ?? default))
	reported = report!(fx, request, { names, built, shown, vars, settings, listed, helds }).map_err(|fail| ShareHook.attach(fail, ran, Bool.False))?
	# Slice 254 (R-PU30, Q254-5): the owner notes, after the table text is built and before the index notes; printed in `run!` as a warning (Q254-4).
	owners = AuditResolve.owner_docs(request, loaded.members.keep_if(|m| shown.contains(m.file)), Err(NotRead))
	Ok({ members: reported.members, moved: reported.moved, pins: Outdated.pins_of(vars), owners, ran, fell: ResolveBase.fell_of(request) })
}

# Steps 9 to the end of the table above: the candidates, the compiler list and the facts of the rows that are behind.
# Slice 252 (R-PU28, Q252-9, section 7a): `moved` are the names with a successor, from the `repos` items of the answer (or of the kept copies with `--offline`). Their rows are shown also when they are not behind.
report! : Fx, ResolveBase.Request, { names : List(Str), built : { vars : List(Vars.Var), wants : List(Vars.Want) }, shown : List(Str), vars : List(Vars.Var), settings : ResolveBase.Settings, listed : Try(List(Nightlies.Release), [NotRead]), helds : List((Str, Str)) } => Try({ members : List(Outdated.Member), moved : List(Outdated.Moved) }, Fail)
report! = |fx, request, ctx| {
	names = ctx.names
	built = ctx.built
	shown = ctx.shown
	vars = ctx.vars
	settings = ctx.settings
	listed = ctx.listed
	counted = PickIndex.counted!(fx, request, names, built.vars.join_map(|v| v.uses.map(|u| u.url)))?
	PickIndex.cached_line!(fx, counted.oldest)
	found = counted.found
	repos = match request.index {
		Answer(a) => a.answer.repos
		_ => counted.repos
	}
	moved = Outdated.moved_names({ names, repos })
	pending = shown.map(|file| pending_of(file, vars, found, { now: request.now, min_age: settings.min_age, exclude: settings.exclude, moved }))
	behind = pending.join_map(|p| p.rows)
	# R-DI1, D8: the compiler list and the facts are read only when a row is behind.
	# Slice 269c3 (B14, Q648, Q269c3-4): in `direct` mode the lists of the lines of the H of the members: only releases H read the release list of `roc-lang/roc` only;
	# releases H and others read both (the release list first, `Nightlies.list_lines_stable_first!`); else the list as before.
	helds = ctx.helds.map(|(_, h)| h)
	release_h = helds.any(|h| Pin.same_line(h, "0.0.0"))
	other_h = helds.any(|h| !Pin.same_line(h, "0.0.0"))
	direct = is_direct(ResolveBase.list_first(request))
	releases = match listed {
		Ok(list) => list
		Err(NotRead) if behind.is_empty() => []
		Err(NotRead) if direct and release_h and !other_h => stable_releases!(fx, request)
		Err(NotRead) if direct and release_h and other_h => both_releases!(fx, request)
		Err(NotRead) => PickLoop.releases!(fx, request)
	}
	listed_d = Nightlies.candidates(releases)
	# Slice 269c3 (B14, F25): the D of a member is the line of its H only (`Outdated.held_domain`). The keys of the facts are the ids of the D of any shown member.
	all_ids = listed_d.map(|r| r.id)
	domain = all_ids.keep_if(|id| helds.any(|h| !Outdated.held_domain([id], h).is_empty()))
	held_of = |file| ctx.helds.find_first(|(f, _)| f == file).map_ok(|(_, h)| h) ?? ""
	hashes = behind.map(|r| r.hash).fold([], |found_hashes, hash| if (found_hashes.contains(hash)) found_hashes else found_hashes.append(hash))
	local = Facts.load!(fx, { roots: request.roots, keys: hashes.join_map(|hash| domain.map(|id| { hash, nightly: id, target: "any" })) })?
	ranged = evidence_of(request.index, listed_d, local)
	members = pending.map(|p| { file: p.file, rows: p.rows.map(|r| { ..r.row, range: Outdated.range_of({ hash: r.hash, domain, facts: ranged.facts, epochs: ranged.epochs, held: held_of(p.file) }) }), fixed: p.fixed })
	Ok({ members, moved })
}

# Slice 269c3 (Q269c3-4): both lists, the release list first (`Nightlies.list_lines_stable_first!`). A list that cannot be read is empty, as `PickLoop.releases!`.
both_releases! : Fx, ResolveBase.Request => List(Nightlies.Release)
both_releases! = |fx, request| match Toolchain.host(fx.platform!()) {
	Ok(host) => match Nightlies.list_lines_stable_first!(fx, { net: request.net, roots: request.roots, now: request.?real ?? request.now, offline: request.offline, host }) {
		Ok(found) => found.releases
		Err(_) => []
	}
	Err(_) => []
}

is_direct : Nightlies.Source -> Bool
is_direct = |source| match source {
	Direct => Bool.True
	_ => Bool.False
}

# Slice 269c3 (B14): the release list of `roc-lang/roc` (`Nightlies.list_stable!`). A list that cannot be read is empty, as `PickLoop.releases!`.
stable_releases! : Fx, ResolveBase.Request => List(Nightlies.Release)
stable_releases! = |fx, request| match Toolchain.host(fx.platform!()) {
	Ok(host) => match Nightlies.list_stable!(fx, { net: request.net, roots: request.roots, now: request.?real ?? request.now, offline: request.offline, host }) {
		Ok(found) => found.releases
		Err(_) => []
	}
	Err(_) => []
}

# Slice 206e3 (R-EP12, R-EP15, R-EF3, R-PB3): the facts and the epochs of the `nightly range` column. With an `Answer` index: the local rows first, then the rank 2 rows of the `runs` and `nearest` of the answer on D (`Matrix.real`: rank 1 wins, a `bot` row wins),
# and the epochs of the answer on D (`Matrix.intervals`). Else the local rows and no epoch (each release of D is its own epoch, R-EP4).
evidence_of : ClosureIndex.Source, List(Nightlies.Release), List(Db.Fact) -> { facts : List(Db.Fact), epochs : List(Epochs.Interval) }
evidence_of = |index, releases, local| match index {
	Answer(a) => {
		joined = Matrix.real({ local, rows: Matrix.rows({ runs: a.answer.runs, nearest: a.answer.nearest, domain: releases }) })
		{ facts: joined, epochs: Matrix.intervals({ domain: releases, epochs: a.answer.epochs, facts: joined }) }
	}
	_ => { facts: local, epochs: [] }
}

# The repository of a group with an index (R-DI11: a `Fixed` host has none).
indexed_name : Vars.Var -> Try(Str, [NoIndex])
indexed_name = |v| match (v.host, v.name) {
	(Indexed, Ok(name)) => Ok(name)
	_ => Err(NoIndex)
}

# One member: a row for each group that it uses and that is behind, and the `Fixed` hosts (R-DI11), each once.
pending_of : Str, List(Vars.Var), List(ResolveBase.Candidates), { now : U64, min_age : U64, exclude : List(Str), moved : List(Outdated.Moved) } -> Pending
pending_of = |file, vars, found, ctx| {
	mine = vars.keep_if(|v| v.uses.any(|u| u.file == file))
	hosts = mine.keep_oks(
		|v| match v.host {
			Fixed(host) => Ok(host)
			Indexed => Err(NoHost)
		},
	)
	{
		file,
		rows: mine.keep_oks(|v| row_of(file, v, found, ctx)),
		fixed: hosts.fold([], |seen, host| if (seen.contains(host)) seen else seen.append(host)),
	}
}

# R-WS1: the alias and `current` are of the first use in the member. A group that is not behind has no row, unless its name has a successor (slice 252, `Outdated.is_shown`).
row_of : Str, Vars.Var, List(ResolveBase.Candidates), { now : U64, min_age : U64, exclude : List(Str), moved : List(Outdated.Moved) } -> Try({ row : Outdated.Row, hash : Str }, [NoRow])
row_of = |file, v, found, ctx| match (indexed_name(v), v.uses.find_first(|u| u.file == file)) {
	(Ok(name), Ok(first)) => {
		list = found.find_first(|c| c.name == name).map_ok(|c| c.list) ?? []
		got = Outdated.versions({ current: first.url, ranges: v.ranges.map(|r| r.range), list, now: ctx.now, min_age: ctx.min_age, exclude: ctx.exclude, snapshot: Err(None) })
		row = { alias: first.alias, name, current: first.version, wanted: got.wanted, latest: got.latest, new_series: got.new_series, range: Unread }
		if (Outdated.is_shown(row, ctx.moved)) Ok({ row, hash: Ident.of_url(first.url).map_ok(|ident| ident.hash) ?? "" }) else Err(NoRow)
	}
	_ => Err(NoRow)
}
