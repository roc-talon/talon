import Channel
import Clock
import Fail
import TalonFile
import Pin
import PinOrder
import Text
import semver.Semver

## The compiler of P0 (Design 7, R-PH6 to R-PH8; Resolution 13, R-SO7, R-SO9 to R-SO11). The only installed compiler is the `roc` on `PATH`.
## `Resolve.Request.compiler` is its id. This module reads the id from `roc version` and decides when a compiler is not usable.
Compiler :: [].{

	## R-SO9: the id from the stdout of `roc version`. The text is `Roc compiler version <id>`, with a line end. A text of another form is
	## `Err(BadVersion)`. `PathRoc.finish` uses it for the stdout of `<file> version` (slice 022b).
	version_id : Str -> Try(Str, [BadVersion])
	version_id = |text| {
		prefix = "Roc compiler version "
		id = text.trim().drop_prefix(prefix)
		if (text.trim().starts_with(prefix) and !id.is_empty() and !id.contains(" ")) Ok(id) else Err(BadVersion)
	}

	## R-SO10, R-SO11: `Nightly` for a nightly tag (`Pin.is_nightly`), `Release` for a release version (`X.Y.Z`, no pre-release part), else `Local`
	## (`debug-<sha>`: a local build, Talon never writes it as a `roc:` pin).
	kind : Str -> [Nightly, Release, Local]
	kind = |id| {
		if Pin.is_nightly(id) {
			Nightly
		} else {
			match Semver.parse(id) {
				Ok(v) if v.pre_release().is_empty() => Release
				_ => Local
			}
		}
	}

	## Slice 269d3 (R-SH3 filter 3, R-PUB3, R-SM3 row 5, RQ16 (b), Q672 (2)): the facts of the compiler go to the registry by the tag form, with no check of a list: a nightly tag or a release `X.Y.Z` (`kind` is not `Local`).
	## A prerelease, `v0.1.0`, a release twin text (Q277-17 (a)), a named or local build: `Bool.False`. The `-safe` twin of a nightly is a separate test (`PinOrder.plain_of`).
	is_official : Str -> Bool
	is_official = |id| Compiler.kind(id) != Local

	## R-SO2, R-EV5, R-SC12, R-NS6: `ROC_TOOLCHAIN` (rank 2) from the environment. An empty value is the same as no value. Only the first variable of that name counts.
	## A full compiler id of any kind is accepted: a nightly or a release (`Pin.is_id`), or a named build `git-<name>`, `link-<name>`, `copy-<name>` (R-NS6: chosen by name; the name is not empty and has no `/`, no `\`, no space).
	## Any other text (a prefix such as `nightly-2026-10`, `link-` with no name) is a failure of kind `Usage` (exit 2, as a bad `TALON_NOW`): `ROC_TOOLCHAIN is not a full compiler id: <text>`.
	toolchain_of : List((Str, Str)) -> Try(Try(Str, [Unset]), Fail)
	toolchain_of = |env| match env.find_first(|(name, _)| name == "ROC_TOOLCHAIN") {
		Ok((_, text)) if !text.is_empty() => if Pin.is_name(text) or is_named_build(text) or Channel.user_parts(text).is_ok() {
			Ok(Ok(text))
		} else {
			Err(Fail.new(Usage, "ROC_TOOLCHAIN is not a full compiler id: ${text}"))
		}
		_ => Ok(Err(Unset))
	}

	## The rank that selected a compiler (Resolution 13). Rank 3 (the header pin) is a decision of `Pin.decide`, so it is not here.
	##
	## | Tag | Rank | Source | Rule |
	## | --- | --- | --- | --- |
	## | `Argument` | 1 | `roc +<id>` (the proxy, slice 023) | R-SO1 |
	## | `Env` | 2 | `ROC_TOOLCHAIN` | R-SO2 |
	## | `Range` | 4 | `[toolchain] roc` of `talon.toml`: the newest installed compiler in the range | R-SO4 |
	## | `VersionFile` | 5 | `.roc-version`, only for a project with no `talon.toml` | R-SO5 |
	## | `Default` | 6 | `default-roc` of `config.toml` | R-SO6 |
	## | `Newest` | 6 | Slice 080 (R-SO6, R-SO24 case 3): `default-roc` is not set and a nightly or a release is installed: the newest installed one | R-SO6, R-SO24 |
	## | `Path` | 7 | The `roc` on `PATH` | R-SO7 |
	Rank : [Argument, Env, Range, VersionFile, Default, Newest, Path]

	## The facts of `select`. A rank that has no value is `Err(Unset)`, `Err(None)` or `Err(NoCompiler)`.
	##
	## | Field | Holds |
	## | --- | --- |
	## | `argument` | Rank 1: the full id of `roc +<id>`. A `tln` command has none (R-SO19). |
	## | `env` | Rank 2: `ROC_TOOLCHAIN`, read by `toolchain_of` |
	## | `req` | Rank 4: `[toolchain] roc` of the project (`Err(Unset)` when the key is not set) |
	## | `nightly` | The `nightly` switch (R-NS8 to R-NS11). Off: rank 4 does not choose a nightly (R-NS3). |
	## | `has_toml` | The project has a `talon.toml` (`Project.toml` is `Ok`). Rank 5 is used only when it is false (R-SO5, R-PD6). |
	## | `version_file` | Rank 5: the id of the nearest `.roc-version` (`version_file`) |
	## | `default` | Rank 6: `default-roc` of `config.toml` |
	## | `path` | Rank 7: `on_path` |
	## | `installed` | The ids of `toolchains/` (`installed`). The id of `path` counts as installed too (R-SO10). |
	## | `times` | The `published_at` of the ids that are known (`times`), for the order of rank 4 (`Pin.order`) |
	Facts : {
		argument : Try(Str, [Unset]),
		env : Try(Str, [Unset]),
		req : Try(Pin.Req, [Unset]),
		nightly : Bool,
		has_toml : Bool,
		version_file : Try(Str, [None]),
		default : Try(Str, [Unset]),
		path : Try(Str, [NoCompiler]),
		installed : List(Str),
		times : List({ id : Str, published_at : U64 }),
	}

	## R-SO1 to R-SO7, R-SO10, R-SO12 to R-SO14, R-NS3, R-NS6 (slice 022): the compiler that the ranks select. The first rank that has a value wins, in the order 1, 2, 4, 5, 6, 7:
	##
	## | Rank | Rule | Result |
	## | --- | --- | --- |
	## | 1, 2 | The id as it is | `state` is `Installed` when the id is in `installed` (or is the id of `path`: R-SO10), else `Missing` (R-SO12: a required download, slice 025) |
	## | 4 | `req` is set. The candidates are the ids of `installed` and the id of `path` that are a nightly or a release (not `git-`, `link-`, `copy-`: R-NS6, they are chosen by name only), that `Pin.admits` with `times`, and, with `nightly` false, that are no nightly (R-NS3). The newest by `Pin.newest` wins (slice 269a2: the line of `default` first, else releases first). | `state` is `Installed`. No candidate: `Err(NoneInRange)` (R-SO13: slice 025 downloads the newest in range). It does not go on to rank 5. |
	## | 5 | `has_toml` is false and `version_file` is set | The id, as ranks 1 and 2 |
	## | 6 | `default` is set | The id, as ranks 1 and 2. A `git-` id is allowed (the user named it). |
	## | 6 | `default` is not set and a nightly or a release is installed (R-SO24 case 3) | The newest one (`newest_installed`), rank `Newest`. A build is never chosen |
	## | 7 | `path` is `Ok(id)` | `state` is `Installed` |
	## | none | | `Err(NoCompiler)` (R-SO14) |
	select : Compiler.Facts -> Try({ id : Str, rank : Compiler.Rank, state : [Installed, Missing] }, [NoCompiler, NoneInRange])
	select = |facts| match (facts.argument, facts.env) {
		(Ok(id), _) => Ok(chosen(id, Argument, facts))
		(_, Ok(id)) => Ok(chosen(id, Env, facts))
		_ => match facts.req {
			Ok(req) => in_range(req, facts)
			Err(Unset) => match (facts.version_file, facts.default, facts.path) {
				(Ok(id), _, _) if !facts.has_toml => Ok(chosen(id, VersionFile, facts))
				(_, Ok(id), _) => Ok(chosen(id, Default, facts))
				_ => match Compiler.newest_installed({ installed: facts.installed, times: facts.times }) {
					Ok(id) => Ok({ id, rank: Newest, state: Installed })
					Err(None) => match facts.path {
						Ok(id) => Ok({ id, rank: Path, state: Installed })
						Err(NoCompiler) => Err(NoCompiler)
					}
				}
			}
		}
	}

	## R-SO6, R-SO24 case 3, R-ST16 (slice 080): the newest installed nightly or release, for a run with no `default-roc` and for `tln setup` (the repair). `installed` are the ids of `<cache>/toolchains` (`installed`). A `git-`, `link-` or `copy-` build is never chosen (R-NS6).
	## No nightly and no release: `Err(None)`. `select` calls it for rank 6 when `default` is not set, before rank 7.
	newest_installed : { installed : List(Str), times : List({ id : Str, published_at : U64 }) } -> Try(Str, [None])

	## Slice 269a2 (RQ1, RQ22): the newest release by version first, a nightly only when no release is installed. A prerelease and a version over the limits are never chosen (`Pin.selectable`).
	newest_installed = |facts| Pin.newest({ ids: facts.installed.keep_if(Pin.selectable), held: Err(None), times: facts.times })

	## Slice 269c3 (B12, R-SO24, Q269c3-3 (a)): must the caller of `select` read the times of the installed compilers? True when `facts` has no times, rank 6 takes the newest installed (`Newest`), and `needs_times` holds.
	## The caller then reads them (one `read_files!`) and calls `select` again with them.
	newest_needs_times : Compiler.Facts -> Bool
	newest_needs_times = |facts| facts.times.is_empty() and Compiler.needs_times(facts.installed) and match Compiler.select(facts) {
		Ok({ rank: Newest, .. }) => Bool.True
		_ => Bool.False
	}

	## Slice 269c3 (B12, R-NS1, R-SO24, Q269c3-3 (a)): do the times of the installed compilers change the newest? True only when 2 nightlies of `installed` have the same day in their tags (the 2 tag forms of one nightly are one compiler).
	## A release is ordered by its version and a nightly of another day by its day, so they need no time. The 6 callers of `newest_installed` read the `.talon.json` times (`Launch.newest_times!`) only when this holds.
	needs_times : List(Str) -> Bool
	needs_times = |ids| {
		days = ids.keep_if(Pin.is_nightly).keep_oks(|id| PinOrder.day_of(id, []).map_ok(|day| { id, day }))
		days.any(|a| days.any(|b| a.day == b.day and !Pin.same_id(a.id, b.id)))
	}

	## R-SO24 case 3 (slice 080, a proposal, TW24): the note of a run that used rank 6 with no `default-roc`. No `note: ` and no line end (the command adds them). The text is `default-roc is not set, so <id>, the newest installed compiler, is used. Run: tln setup, or tln roc default <id>`.
	newest_note : Str -> Str
	newest_note = |id| "default-roc is not set, so ${id}, the newest installed compiler, is used. Run: tln setup, or tln roc default ${id}"

	## R-LY1, R-NS6 (slice 022): the compilers in the listing of `<cache>/toolchains` (`Fx.list_dirs!`). A compiler is a directory whose name is a nightly tag, a release version, or starts with `git-`, `link-` or `copy-`.
	## Not a file, not `<id>.lock`, not a temp dir `<id>.<hex>.tmp`, not `zig-<version>`. The ids are sorted (`Text.sorted`: the listing has no order, TW2).
	installed : List({ name : Str, is_dir : Bool, mtime : U64 }) -> List(Str)
	installed = |entries| Text.sorted(entries.keep_if(|e| e.is_dir and is_compiler_dir(e.name)).map(|e| e.name))

	## Slice 241 (R-CH7, R-CH13): the ids of the user-channel builds in the listing of `<cache>/toolchains`, sorted. `installed` has none of them (a run without a pin on a user build neither lists nor reads them). A range `=<user id>` or `>=<user id>` adds them to `installed`.
	installed_users : List({ name : Str, is_dir : Bool, mtime : U64 }) -> List(Str)
	installed_users = |entries| Text.sorted(entries.keep_if(|e| e.is_dir and !e.name.ends_with(".lock") and !e.name.ends_with(".tmp") and Channel.user_parts(e.name).is_ok()).map(|e| e.name))

	## R-NS1, R-LY1 (slice 022, Q5 of the review): the `published_at` of the installed compilers. Each row is an id and the result of reading `toolchains/<id>/.talon.json`. The text is a JSON object with the string
	## `published_at` (a UTC time, `Clock.format_utc`: `2026-10-14T12:00:00Z`). A row with no file, with text that is not JSON, with no `published_at` (an install of slice 021 before it had the field) or with a bad
	## time has no result: the order then falls back to the tag text (`Pin.order`). The order of the result is the order of the rows.
	times : List({ id : Str, text : Try(Str, [NotFound, Denied, Other(Str)]) }) -> List({ id : Str, published_at : U64 })
	times = |rows| rows.keep_oks(|row| published_at_of(row.text).map_ok(|published_at| { id: row.id, published_at }))

	## R-SO5, R-SC12 (slice 022, Q6 of the review): the text of a `.roc-version` file. The trimmed text is the id:
	##
	## | Text | Result |
	## | --- | --- |
	## | A full id (`Pin.is_id`), with or without a line end | `Ok(Ok(id))` |
	## | Empty, or only white space | `Ok(Err(Empty))`: an empty file is no file |
	## | Any other text (a prefix, two words, two lines) | Failure, kind `Input` (exit 19): `<path>: .roc-version is not a full compiler id: <text>` (`<text>` is the trimmed text) |
	version_file : { path : Str, text : Str } -> Try(Try(Str, [Empty]), Fail)
	version_file = |facts| {
		id = facts.text.trim()
		if id.is_empty() {
			Ok(Err(Empty))
		} else if Pin.is_id(id) {
			Ok(Ok(id))
		} else if Pin.plain_of(id).is_ok() {
			# Slice 277a (F4, Q277-11 (a)): `.roc-version` is a project file, so it never names a twin.
			Err(Fail.new(Input, "${facts.path}: .roc-version names the -safe build ${id}, and roc reads only the plain id. Use ${Pin.plain_of(id) ?? ""}. To run the -safe build, set safe-roc = true in config.toml."))
		} else {
			Err(Fail.new(Input, "${facts.path}: .roc-version is not a full compiler id: ${id}"))
		}
	}

	## R-SO18 (slice 022): the warning when the header pin and the `.roc-version` name 2 compilers. `pin` is the `roc:` entry of the header. The text has no `warning: ` and no line end (the command adds them):
	## `.roc-version names <version file id>, the header names <pin>`. `Pin.same_id` decides: the same nightly in the other tag form is no disagreement. No pin, or no `.roc-version`: `Err(None)`.
	roc_version_note : { pin : Try(Str, [NoPin]), version_file : Try(Str, [None]) } -> Try(Str, [None])
	roc_version_note = |facts| match (facts.pin, facts.version_file) {
		(Ok(pin), Ok(id)) if !Pin.same_id(pin, id) => Ok(".roc-version names ${id}, the header names ${pin}")
		_ => Err(None)
	}

	## R-SO14, R-SO13 (slice 022, G2 of the review): the failures of `select`.
	##
	## | Case | Kind | Text |
	## | --- | --- | --- |
	## | `NoCompiler` | `Environment` (exit 18) | `no compiler is selected. Run: tln roc install @latest, then tln roc default <id>` |
	## | `NoneInRange(<req text>)` | `Consent` (exit 13) | Slice 025b (the text fix of 023b Q5): `no installed compiler is in [toolchain] roc (<req text>). TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install <id> for an id in the range, or set TALON_AUTO_INSTALL=yes.` Only the proxy shows it (it has no flag): a run with `TALON_AUTO_INSTALL=no`. Else rank 4 downloads (R-SO13, `Toolchain.range_pick`). A command that resolves has `Consent.range_refused`. |
	failure : [NoCompiler, NoneInRange(Str)] -> Fail
	failure = |why| match why {
		NoCompiler => Fail.new(Environment, "no compiler is selected. Run: tln roc install @latest, then tln roc default <id>")
		NoneInRange(text) => Fail.new(Consent, "no installed compiler is in [toolchain] roc (${text}). TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install <id> for an id in the range, or set TALON_AUTO_INSTALL=yes.")
	}

	## R-SO22, R-SO10, R-CV1, R-DL2 (slice 025): rows 1 and 2 of `require` (an id of `installed` that is `Pin.same_id`, then the `roc` on `PATH` with the same id) with the third row as a value:
	## `Err(Missing)` is a required download (R-DL2), which the command must ask for (R-DL1) before the first probe. `require` is `find` with the refusal of its row 3, so the two agree on each input.
	## The caller (`Ladder`) calls `find`, and `Compiler.require` for the refusal text when the consent rules refuse the download (R-DL5, `Consent.required_want`).
	find : { id : Str, installed : List(Str), path : Try({ id : Str, path : Str }, [NoCompiler]) } -> Try(Str, [Missing])
	find = |facts| match facts.installed.find_first(|id| Pin.same_id(facts.id, id)) {
		Ok(id) => Ok(id)
		Err(_) => match facts.path {
			Ok(found) if Pin.same_id(facts.id, found.id) => Ok(found.id)
			_ => Err(Missing)
		}
	}

	## R-PH7, R-SO22, R-SO10, R-CV1, R-BL3 (slice 023c, it replaces the P0 rule of slice 006): a probe needs the compiler `id` (the held `roc:` pin, or the selected compiler). It gives the id of the compiler that runs it.
	## `installed` are the ids of `<cache>/toolchains` (`installed`). `path` is the `roc` on `PATH` (`Install.on_path_file!`): its id and its file. The first row that holds wins:
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | An id of `installed` is `Pin.same_id` with `id` (the same text, or the other tag form of one nightly, R-CV1) | `Ok(<that id of installed>)`. It wins also when `path` has the same id (the managed copy runs, D7 of slice 023). |
	## | 2 | `path` is `Ok(found)` and `Pin.same_id(id, found.id)` holds | `Ok(found.id)` (R-SO10) |
	## | 3 | Else: the compiler is a required download (R-DL2). `Ladder` (`Start.run!`) applies the consent rules of slice 025 (`Consent.required_want`) and downloads. This function gives the refusal text for the rows of those rules that refuse (R-NS2). | A failure of kind `Consent` (exit 13, R-EC13) |
	##
	## The message of row 3 is a proposal (TW24): `the compiler <id> is not installed. Run: tln roc install <id>.` It is the same text with or without a `roc` on `PATH`. It does not name `--allow-downloads` or
	## `TALON_AUTO_INSTALL` (a command that resolves does not read them before slice 025), and it does not say that tln runs only the `roc` on `PATH` (it is no longer true).
	## The caller lists `toolchains/` first (`Launch.toolchains!`, one `Fx` call), and calls this function only for a run that probes (R-SO22: a run with `--no-check` or `--frozen` has no probe, so it needs no compiler).
	require : { id : Str, installed : List(Str), path : Try({ id : Str, path : Str }, [NoCompiler]) } -> Try(Str, Fail)
	require = |facts| match Compiler.find(facts) {
		Ok(id) => Ok(id)
		Err(Missing) => Err(not_installed(facts.id))
	}
}

not_installed : Str -> Fail
not_installed = |id| Fail.new(Consent, "the compiler ${id} is not installed. Run: tln roc install ${id}.")

# R-SO10, R-SO12: an id named by rank 1, 2, 5 or 6 is installed when it is in the listing, or is the `roc` on `PATH`.
chosen : Str, Compiler.Rank, Compiler.Facts -> { id : Str, rank : Compiler.Rank, state : [Installed, Missing] }
chosen = |id, rank, facts| {
	known = facts.installed.contains(id) or facts.path == Ok(id)
	{ id, rank, state: if (known) Installed else Missing }
}

# R-SO4, R-SO13, R-NS3, R-NS6: the newest candidate in the range. No candidate is `NoneInRange`: the ranks below do not run.
in_range : Pin.Req, Compiler.Facts -> Try({ id : Str, rank : Compiler.Rank, state : [Installed, Missing] }, [NoCompiler, NoneInRange])
in_range = |req, facts| {
	on_path = match facts.path {
		Ok(id) if !facts.installed.contains(id) => [id]
		_ => []
	}
	# Slice 241 (R-CH7, R-CH9): a user build is a candidate for `=<user id>` and `>=<user id>` (`Pin.admits`), and counts as a nightly for the switch.
	fits = |id| (Pin.is_id(id) or Channel.user_parts(id).is_ok()) and Pin.admits({ req, id, times: facts.times }) and (facts.nightly or !Pin.counts_as_nightly(id))
	# Slice 269a2 (RQ1, RQ2): the pick stays in the line of the held compiler (the default, rank 6), else releases first.
	held = match facts.default {
		Ok(id) => Ok(id)
		Err(Unset) => Err(None)
	}
	match Pin.newest({ ids: facts.installed.concat(on_path).keep_if(fits), held, times: facts.times }) {
		Ok(id) => Ok({ id, rank: Range, state: Installed })
		Err(None) => Err(NoneInRange)
	}
}

# R-NS6, R-SC12: a build that is chosen by name: `git-`, `link-` or `copy-` and a name that is one safe path part (not empty, no `/`, no `\`, no white space).
is_named_build : Str -> Bool
is_named_build = |text| ["git-", "link-", "copy-"].any(|prefix| text.starts_with(prefix) and is_safe_name(text.drop_prefix(prefix)))

is_safe_name : Str -> Bool
is_safe_name = |name| !name.is_empty() and !name.contains("/") and !name.contains("\\") and !name.to_utf8().any(|b| b == 32 or (b >= 9 and b <= 13))

# R-LY1, R-NS6: a nightly, a release, or a named local build. Not a lock, a temp dir or a Zig dir.
is_compiler_dir : Str -> Bool
is_compiler_dir = |name| {
	named = ["git-", "link-", "copy-"].any(|prefix| name.starts_with(prefix) and !name.drop_prefix(prefix).is_empty())
	!name.ends_with(".lock") and !name.ends_with(".tmp") and (Pin.is_name(name) or named)
}

# R-NS1: the `published_at` of a `.talon.json` text. A file that is missing or does not read, text that is not JSON, and a missing or bad time have none.
published_at_of : Try(Str, [NotFound, Denied, Other(Str)]) -> Try(U64, [NoTime])
published_at_of = |text| match TalonFile.fields_of(text) {
	Ok(pairs) => match pairs.find_first(|(key, _)| key == "published_at") {
		Ok((_, Text(when))) => Clock.parse_utc(when).map_err(|BadTime| NoTime)
		_ => Err(NoTime)
	}
	Err(None) => Err(NoTime)
}
