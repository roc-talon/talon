import Base
import Channel
import Fail
import Pin

## Slice 277b (docs/slices/277-safe-twins.md, section 3, Q277-1 to Q277-13): the machine setting `safe-roc` and the map of the selected compiler to its `-safe` twin. Pure decisions (TESTING.md 2.2, part A).
##
## | Function | Does | Rule |
## | --- | --- | --- |
## | `env_of`, `switch` | The setting: `TALON_SAFE_ROC` over `config.toml` over off | Q277-1 (a), R-LY4 |
## | `map` | The selected compiler under the setting | Q277-2 (b), Q277-3 (a), Q277-4 (b), Q277-5 (a) |
## | `no_twin`, `missing` | The texts of a stop (exit 10) and of a refused twin download (exit 13) | Q277-3, A16 |
## | `written`, `default_to_set` | The pin and the default that Talon writes: always the plain id | Q277-6 (a), Q277-9 (a) |
## | `update_pick` | The pick of `tln roc update` | Q277-13 (a), Q277b-2 (a) |
## | `gate_id`, `age_time` | The gates of a twin are the gates of its plain id | Q277-12 (a) |
## | `held` | The compiler that a command holds and probes (slice 277b2) | Q277-6 (a) |
SafeRoc :: [].{

	## Where the setting comes from (for the texts).
	Source : [Env, Config, Default]

	## Q277-1 (a), R-EV4: `TALON_SAFE_ROC` is `0` or `false`, `1` or `true`. Another value, an empty value and no variable are `Err(Unset)`. The first variable counts.
	env_of : List((Str, Str)) -> Try(Bool, [Unset])
	env_of = |env| match env.find_first(|(name, _)| name == "TALON_SAFE_ROC") {
		Ok((_, "0")) | Ok((_, "false")) => Ok(Bool.False)
		Ok((_, "1")) | Ok((_, "true")) => Ok(Bool.True)
		_ => Err(Unset)
	}

	## Q277-1 (a), R-LY4: the environment, then `config.toml`, then off. `talon.toml` has no part.
	switch : { env : Try(Bool, [Unset]), config : Try(Bool, [Unset]) } -> { on : Bool, source : SafeRoc.Source }
	switch = |facts| match (facts.env, facts.config) {
		(Ok(on), _) => { on, source: Env }
		(_, Ok(on)) => { on, source: Config }
		_ => { on: Bool.False, source: Default }
	}

	## The selection step of the setting (section 3 of the slice file).
	##
	## | Case | Result |
	## | --- | --- |
	## | Setting off, rank `Argument` or `Env`, a twin already | As it is, no note |
	## | A plain nightly | Its twin: `Installed` with the id of `installed` (`Pin.same_id`), else `Missing` (a required download, R-DL2). Also rank 7 (`Path`): the `PATH` file never runs |
	## | A `git-`, `link-`, `copy-` build or a user-channel build | As it is, with the note `<id> has no -safe build; it runs as it is (safe-roc = true)` |
	## | A release or a prerelease | `Err(no_twin)` (exit 10) |
	map : { on : Bool, source : SafeRoc.Source, host : Str, selected : Base.Selected, installed : List(Str) } -> Try({ selected : Base.Selected, note : Try(Str, [None]) }, Fail)
	map = |run| {
		sel = run.selected
		same = Ok({ selected: sel, note: Err(None) })
		named = sel.rank == Argument or sel.rank == Env
		if !run.on or named or Pin.plain_of(sel.id).is_ok() {
			same
		} else {
			match Pin.twin_of(sel.id) {
				Ok(twin) => match run.installed.find_first(|one| Pin.same_id(one, twin)) {
					Ok(found) => Ok({ selected: { ..sel, id: found, state: Installed }, note: Err(None) })
					Err(_) => Ok({ selected: { ..sel, id: twin, state: Missing }, note: Err(None) })
				}
				Err(NoTwin) => if is_local(sel.id) or Channel.user_parts(sel.id).is_ok() {
					Ok({ selected: sel, note: Ok(SafeRoc.local_note(sel.id)) })
				} else {
					Err(SafeRoc.no_twin({ id: sel.id, host: run.host, source: run.source }))
				}
			}
		}
	}

	## Slice 277b2 (Q277-6 (a), Q277-2 (b)): the compiler that a command holds and probes (R-SO19: `install`, `add`, `update`, `upgrade`, `verify`, `probe`, `outdated`). `from` is the rank of the held id.
	## As `map` with no installed list (the start of the probes finds the twin or downloads it): rank `Env` (`ROC_TOOLCHAIN`) is named and stays, a nightly gives its twin, a local or user-channel build stays, a release stops (exit 10).
	## `mapped` is the source text of the held id (`Base.rank_text`) for the consent text of a twin download (Q277b2-1 (a)). `Err(None)` when the id did not change.
	## `note` (slice 277c, Q277-4 (b), Q277c-4 (a), Q277c-6 (a)): the text for a local or user-channel build that the command runs under the setting, at any rank (also `Env`). Else `Err(None)`.
	held : { on : Bool, source : SafeRoc.Source, host : Str, id : Str, from : Base.Rank } -> Try({ id : Str, mapped : Try(Str, [None]), note : Try(Str, [None]) }, Fail)
	held = |run| {
		done = SafeRoc.map({ on: run.on, source: run.source, host: run.host, selected: { id: run.id, rank: run.from, state: Installed }, installed: [] })?
		id = done.selected.id
		note = if (run.on and (is_local(run.id) or Channel.user_parts(run.id).is_ok())) Ok(SafeRoc.local_note(run.id)) else Err(None)
		Ok({ id, mapped: if (id == run.id) Err(None) else Ok(Base.rank_text({ id: run.id, rank: run.from })), note })
	}

	## Q277-4 (b): the note of a build that has no twin and runs as it is.
	local_note : Str -> Str
	local_note = |id| "${id} has no -safe build; it runs as it is (safe-roc = true)"

	## Q277-3 (a), A16: the stop when the setting is on and the selected compiler has no twin for the host. Kind `NoTuple` (exit 10). `id` is the PLAIN id.
	no_twin : { id : Str, host : Str, source : SafeRoc.Source } -> Fail
	no_twin = |run| {
		from = match run.source {
			Env => "TALON_SAFE_ROC=1"
			Config | Default => "config.toml"
		}
		Fail.new(NoTuple, "${run.id} has no -safe build for ${run.host}, and safe-roc = true (${from}). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.")
	}

	## A16, R-DL2, R-NI5: the refusal of a mapped twin that is not installed. As `Proxy.missing`, with `, mapped by safe-roc` after the source. Kind `Consent` (exit 13).
	missing : { id : Str, rank : Base.Rank } -> Fail
	missing = |run| Fail.new(Consent, "the compiler ${run.id} (${Base.rank_text(run)}, mapped by safe-roc) is not installed. Run: tln roc install ${run.id}, or set TALON_AUTO_INSTALL=yes.")

	## Q277-6 (a), F4: the pin that Talon writes. The plain id of a twin, any other id as it is.
	written : Str -> Str
	written = |id| Pin.plain_of(id) ?? id

	## Q277-9 (a), R-SO24 case 4: the default that an install for a run sets: the PLAIN id when no default is set. A default that is set is `Err(Keep)`.
	default_to_set : { installed : Str, default : Try(Str, [Unset]) } -> Try(Str, [Keep])
	default_to_set = |run| match run.default {
		Ok(_) => Err(Keep)
		Err(Unset) => Ok(SafeRoc.written(run.installed))
	}

	## Q277-13 (a), Q277b-2 (a), R-RU1, R-RU2: the pick of `tln roc update`. `rows` are the allowed PLAIN rows, `twins` the twin ids that the list has for the host.
	## On: the newest row whose twin is in `twins`: `install` is the twin, `default` the plain id. Off: the newest row for both. No row: `Err(NoCandidate)`. Rows, none with a twin: `Err(NoTwin(<newest plain id>))`.
	update_pick : { on : Bool, rows : List({ id : Str, published_at : U64 }), twins : List(Str) } -> Try({ default : Str, install : Str }, [NoCandidate, NoTwin(Str)])
	update_pick = |run| {
		newest_first = run.rows.sort_with(|a, b| if (a.published_at > b.published_at) Before else if (a.published_at < b.published_at) After else Same)
		match newest_first.first() {
			Err(_) => Err(NoCandidate)
			Ok(newest) => if run.on {
				found = newest_first.keep_oks(
					|row| match Pin.twin_of(row.id) {
						Ok(twin) => run.twins.find_first(|one| Pin.same_id(one, twin)).map_ok(|one| { default: row.id, install: one })
						Err(NoTwin) => Err(NotFound)
					},
				)
				match found.first() {
					Ok(pick) => Ok(pick)
					Err(_) => Err(NoTwin(newest.id))
				}
			} else {
				Ok({ default: newest.id, install: newest.id })
			}
		}
	}

	## Q277-12 (a): the id whose gates (age, the `nightly` switch, the class) decide for `id`: the plain id of a twin, else the id.
	gate_id : Str -> Str
	gate_id = |id| SafeRoc.written(id)

	## Q277-12 (a), R-C7: the `published_at` that `Age.hides` reads for `id`: the row of `gate_id(id)`. No such row: `Err(NoRow)`.
	age_time : { id : Str, rows : List({ id : Str, published_at : U64 }) } -> Try(U64, [NoRow])
	age_time = |run| {
		gate = SafeRoc.gate_id(run.id)
		match run.rows.find_first(|row| row.id == gate) {
			Ok(row) => Ok(row.published_at)
			Err(_) => Err(NoRow)
		}
	}
}

# Q277-4 (b): a local build (`git-`, `link-`, `copy-` with a name) has no twin.
is_local : Str -> Bool
is_local = |id| ["git-", "link-", "copy-"].any(|prefix| id.starts_with(prefix) and !id.drop_prefix(prefix).is_empty())
