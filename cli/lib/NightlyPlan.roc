import Nightlies
import Pin
import PinOrder
import Toolchain

## The free nightly of `tln upgrade` (slice 039, Resolution 9 and 10: R-SP8, R-SP9, R-SP12, R-SP13, R-UP1, R-UP6, R-UP12, R-UP13). Pure (TESTING.md 2.2, part A).
## `NightlyFlow` is the command code that uses it. This module is separate from `Upgrade` because `Upgrade` imports `Resolve`, which imports `PickFlow` (as `Lags`).
NightlyPlan :: [].{

	## R-SP6 to R-SP9, R-UP12, R-UP13: what the names of `tln upgrade` free. `names` are the operands as typed (slice 038 gives the failure for a selector first).
	##
	## | Names | `who` | `nightly` | Rule |
	## | --- | --- | --- | --- |
	## | none | `All` | `Free` | R-SP6, R-UP12 |
	## | only `roc` | `None` (all packages are held) | `Free` | R-SP8, R-UP13 |
	## | `X [Y...]` | `Named([X, Y...])` | `Held` | R-SP7, R-UP13 |
	## | `X [Y...] roc` | `Named([X, Y...])` (without `roc`) | `Free` | R-SP9, R-UP13 |
	##
	## The names keep their order. `roc` twice is `roc` once.
	scope : List(Str) -> { who : [All, Named(List(Str)), None], nightly : [Free, Held] }
	scope = |names| {
		named = names.keep_if(|name| name != "roc")
		nightly = if (named.is_empty() or names.contains("roc")) Free else Held
		who = if (!named.is_empty()) Named(named) else if (names.contains("roc")) None else All
		{ who, nightly }
	}

	## R-UP6, R-SP12, R-UP1, R-C7, R-NS3, R-C9: the compilers of a free nightly. `releases` is the list of the host (`Nightlies.list!`), `req` and `nightly` are the range `[toolchain] roc` and the switch,
	## `min_age` and `snapshot` hide new compilers (R-C7). `held` is the compiler H that the header holds now (the pin, else the selected compiler). `installed` are the ids that can run now: the dirs of `<cache>/toolchains`
	## and the id of the `roc` on `PATH`.
	##
	## | Field | Value |
	## | --- | --- |
	## | `newest` | The newest allowed compiler N (`Toolchain.range_pick`): the one download that the command names (R-UP6). `Err(NoneKnown)` when none is allowed |
	## | `askable` | The compilers that the search may probe on: the allowed compilers that are not older than H (`Pin.order`) and are installed or are N, and H itself (R-C9: it stays in the domain). In the order of `releases` |
	## | `domain` | D: the ids of `releases` (the order of the list), for the checks and the inferred facts (R-EP11) |
	##
	## An installed compiler that is not allowed (too new for `min-release-age`, outside the range, the switch is off) is not askable: Talon selects it by itself here (R-NS3). A compiler older than H is not askable: `upgrade` moves up.
	##
	## Slice 269c2 (B6, Q648, R-UP1, F5): the domain is the line of H (`Pin.same_line`): the ids of `releases` of that line. N, `askable` and `domain` have no id of the other line, and "older than H" is the order of that line (a release by version, never by date).
	## H of no line (a `git-`, `link-`, `copy-` build, Q269c2-4 (a)): no free compiler (N none, H alone, the domain empty).
	pick : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> { newest : Try(Str, [NoneKnown]), askable : List(Str), domain : List(Str) }
	pick = |f| NightlyPlan.pick_in(f, Own)

	## Slice 269c2 (Q269c2-3, `switch_line`): `pick` in a line. `Own`: the line of H (`pick`). `Releases`: the release line, for a nightly H when `nightly = false` is set in `talon.toml` (the pin moves to the newest fitting release, R-NS5).
	## H stays askable (R-C9). An id of another line than H is never "older than H".
	pick_in : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }, [Own, Releases] -> { newest : Try(Str, [NoneKnown]), askable : List(Str), domain : List(Str) }
	pick_in = |f, line| {
		g = in_line(f, line)
		newest = Toolchain.range_pick({ releases: g.releases, req: g.req, now: g.now, min_age: g.min_age, snapshot: g.snapshot, nightly: g.nightly, exclude: g.exclude })
		{ newest: newest, askable: askable_of(g, newest), domain: g.releases.map(|r| r.id) }
	}

	## Slice 269c2 (Q269c2-3, the user): the line of a free compiler when the switch is off. `nightly = false` with a nightly H: set in `talon.toml` (`source` `Toml`) gives `Releases` (`tln upgrade roc` moves the pin to the newest fitting release, R-NS5);
	## set in `config.toml` or by `TALON_NIGHTLY` gives `Stays` (the pin stays, `switch_note`). Any other case: `Own` (the line of H).
	switch_line : { held : Str, nightly : Bool, source : Pin.Source } -> [Own, Releases, Stays]
	switch_line = |f| if f.nightly or !Pin.is_nightly(f.held) {
		Own
	} else {
		match f.source {
			Toml => Releases
			Config | Env | Default => Stays
		}
	}

	## Slice 269c2 (Q269c2-3): the note of `Stays` (a proposal, TW24): `note: nightly is false (set by <source text>), so the roc pin <pin> stays. To use a release, run: tln roc use <release>`. Any other case: `Err(None)`.
	switch_note : { held : Str, nightly : Bool, source : Pin.Source } -> Try(Str, [None])
	switch_note = |f| match NightlyPlan.switch_line(f) {
		Stays => Ok("note: nightly is false (set by ${Pin.source_text(f.source)}), so the roc pin ${f.held} stays. To use a release, run: tln roc use <release>")
		_ => Err(None)
	}

	## R-UP6, R-NI4, R-DL2, R-DL6 (slice 039b): the optional downloads of a free nightly. A compiler is optional when the search may ask it, and it is not installed: the allowed compilers (as `pick`) that are not older than H, that are not installed,
	## that are not N (N is a required download, R-UP6) and that are not H (the baseline, a required download, R-BL3). `ids` are in the order of `releases` (newest first, so the cap R-DL6 keeps the compilers that are nearest to N).
	## `sizes` are the asset sizes of `ids`, one row for each id (R-DL1: the line of a skipped download shows the size). A release with no asset for the host is no candidate (R-CV2), so it is never optional.
	## The search asks an optional compiler only when a pair needs it (slice 039b, `PickOptional`). With no opt-in (`--probe-downloads`, `--yes`) none is downloaded: they leave the search.
	optional : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> { ids : List(Str), sizes : List({ id : Str, size : U64 }) }
	optional = |f| NightlyPlan.optional_in(f, Own)

	## Slice 269c2: `optional` in a line (`pick_in`).
	optional_in : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }, [Own, Releases] -> { ids : List(Str), sizes : List({ id : Str, size : U64 }) }
	optional_in = |whole, line| {
		f = in_line(whole, line)
		times = f.releases.map(|r| { id: r.id, published_at: r.published_at })
		newest = Toolchain.range_pick({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude })
		have = |id| f.installed.any(|i| Pin.same_id(i, id))
		fit = |id| not_older(f.held, id, times) and !have(id) and newest != Ok(id) and !Pin.same_id(id, f.held)
		listed = Toolchain.range_allowed({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude }).keep_if(|r| fit(r.id))
		{ ids: listed.map(|r| r.id), sizes: listed.keep_oks(|r| r.asset.map_ok(|asset| { id: r.id, size: asset.size })) }
	}

	## Slice 343 (R-C17, Design Q744 (2)): the compilers of a free nightly that `min-release-age` alone hides: the compilers of the line (as `pick_in`) that `Toolchain.range_allowed` allows with the age off and not with the age.
	## The range, the switch, `min-release-age-exclude` and the snapshot stay (R-C15, R-C19). A compiler that is not installed counts too (the domain of a free nightly is the list, R-EP11). A compiler older than H is not counted. In the order of `releases`.
	hidden_in : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }, [Own, Releases] -> List(Nightlies.Release)
	hidden_in = |whole, line| {
		f = in_line(whole, line)
		times = f.releases.map(|r| { id: r.id, published_at: r.published_at })
		visible = Toolchain.range_allowed({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude }).map(|r| r.id)
		Toolchain.range_allowed({ releases: f.releases, req: f.req, now: f.now, min_age: 0, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude }).keep_if(|r| !visible.contains(r.id) and not_older(f.held, r.id, times))
	}

	## R-RP4, R-SP23, R-SP24, R-UP1, R-C7, R-C9 (slice 039c): the values of the movable compiler of `tln upgrade X` (the nightly is held, and a held move can include it). `releases`, `req`, `nightly`, `min_age`, `snapshot`, `held` and `installed` are the facts of `pick`.
	## The values are the compilers that the second search may move the nightly to: the allowed compilers (`Toolchain.range_allowed`: the range, the switch, `min-release-age`, the snapshot) that are installed, and H itself (R-C9: it stays a value, also when it is outside the range or too young).
	## A compiler older than H (`Pin.order`) is no value: `upgrade` moves up (D2 of slice 039, question Q2 of slice 039c). The order is the order of `releases`. A compiler that is not installed is no value: a held move makes no download (question Q1 of slice 039c). The id of the other tag form of H is H (`Pin.same_id`).
	movable : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> List(Str)
	movable = |f| askable_of(in_line(f, Own), Err(NoneKnown))

	## Slice 346 (R-C17, R-SP23, R-RP4, Design Q747 (2)): the compilers that `min-release-age` alone hides from the values of the movable compiler (`movable`): the values with the age off that are not values with the age, and not H (R-C9: H is a value).
	## So a compiler must be installed (Q733 (15b): a compiler that is not installed is not in the domain of a movable nightly), not older than H, and allowed by the range, the switch, `min-release-age-exclude` and the snapshot (R-C15, R-C19). In the order of `releases`.
	hidden_movable : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> List(Nightlies.Release)
	hidden_movable = |whole| {
		f = in_line(whole, Own)
		visible = askable_of(f, Err(NoneKnown))
		open = askable_of({ ..f, min_age: 0 }, Err(NoneKnown))
		f.releases.keep_if(|r| open.contains(r.id) and !visible.contains(r.id) and !Pin.same_id(r.id, f.held))
	}

	## R-RP4, R-SP16, R-SP25 (slice 039c): the held move of the nightly, as a `Consent.Move` (the report and the prompt of R-NI3 name it `roc`). `held` is H, `nightly` is the compiler of the second search (`OracleBase.Free.Done`), `why` is the reason (`Lags.blame` over the chosen releases of the tuple, on H),
	## `members` are the member files that the move writes: each member gets the pin (slice 039 D8). `Err(Same)` when the tuple is on H (also the other tag form of H, R-CV1: `Pin.same_id`) or the run has no compiler. The row is `{ alias: "roc", name: "roc", from: <H>, to: <the compiler>, why, members }`.
	roc_move : { held : Str, nightly : Try(Str, [None]), why : Str, members : List(Str) } -> Try({ alias : Str, name : Str, from : Str, to : Str, why : Str, members : List(Str) }, [Same])
	roc_move = |f| match f.nightly {
		Ok(to) => if (Pin.same_id(f.held, to)) Err(Same) else Ok({ alias: "roc", name: "roc", from: f.held, to, why: f.why, members: f.members })
		Err(None) => Err(Same)
	}

	## R-WS4, R-RP1 (slice 039, Q3 answer): members with different `roc:` pins. `Pin.decide` fails for them and its text names `tln upgrade roc` as the fix, so a free nightly accepts them. `members` are the rows that `Pin.decide` gets.
	## `differ` is true when `free` is true and 2 or more different pin texts are in the members. Then every member that has a pin gets the newest pin (`Pin.order`, no times: a tie of 2 nightlies of one day is the byte order of the text) in the rows,
	## so `Pin.decide` gives no failure and `held` (H) is the newest pin. Nobody moves down. With `differ` false the rows are the same.
	unify : { members : List({ file : Str, pin : Try(Str, [NoPin]), changes : Bool }), free : Bool } -> { members : List({ file : Str, pin : Try(Str, [NoPin]), changes : Bool }), differ : Bool }

	##
	## Slice 269c2 (B7, RQ7 (a), Q648): pins of 2 lines (`Pin.two_lines`) are not unified: `differ` is false and the rows stay, so `Pin.decide` stops (exit 10). Pins of one line: the newest of that line (a release by version).
	unify = |f| {
		texts = f.members.keep_oks(|m| m.pin).fold([], |found, text| if (found.contains(text)) found else found.append(text))
		differ = f.free and texts.len() >= 2 and !Pin.two_lines(texts)
		newest = match texts {
			[first, .. as rest] => rest.fold(first, |best, text| if (Pin.sort_order({ a: text, b: best, times: [] }) == After) text else best)
			[] => ""
		}
		members = if (differ) f.members.map(|m| { ..m, pin: m.pin.map_ok(|_| newest) }) else f.members
		{ members, differ }
	}

	## R-RP1, R-SP12: the compiler that the command writes as the new pin, or `Err(Same)` when no pin changes. `free` is true when the nightly is free (`scope`), `held` is H, `nightly` is the compiler of the tuple (`OracleBase.Free.Done`).
	## `unify` is `unify(...).differ`: the members have different pins, so the result is written to each member that does not have it, also when it is H.
	## A held nightly, a run with no compiler, and a tuple on H (the other tag form of H too, R-CV1: `Pin.same_id`) give `Err(Same)`, except with `unify`.
	moved_to : { free : Bool, unify : Bool, held : Try(Str, [NoCompiler]), nightly : Try(Str, [None]) } -> Try(Str, [Same])
	moved_to = |f| match (f.free, f.held, f.nightly) {
		(Bool.True, Ok(h), Ok(n)) => if (Pin.same_id(h, n) and !f.unify) Err(Same) else Ok(n)
		_ => Err(Same)
	}

	## R-RP1, R-RP3, R-OUT2 (TW24): the line of the pin edit of one member. `old` is its `roc:` entry text (`Err(NoPin)` for none). The new id `id` is the new pin:
	## `~ roc: <old> -> <id>` for a member with a pin, `+ roc: <id>` for a member with no pin (the line of slice 013, R-RP3). `Err(Same)` when the member has the pin already (the same id or the other tag form of it): no edit.
	pin_line : { old : Try(Str, [NoPin]), id : Str } -> Try(Str, [Same])
	pin_line = |f| match f.old {
		Ok(old) => if (Pin.same_id(old, f.id)) Err(Same) else Ok("~ roc: ${old} -> ${f.id}")
		Err(NoPin) => Ok("+ roc: ${f.id}")
	}
}

# The allowed compilers that are installed, or are `extra`, and not older than H. H is always a value (R-C9). The order of `releases`.
askable_of : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }, Try(Str, [NoneKnown]) -> List(Str)
askable_of = |f, extra| {
	times = f.releases.map(|r| { id: r.id, published_at: r.published_at })
	allowed = Toolchain.range_allowed({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude }).map(|r| r.id)
	have = |id| f.installed.any(|i| Pin.same_id(i, id))
	fit = |id| Pin.same_id(id, f.held) or (not_older(f.held, id, times) and (have(id) or extra == Ok(id)))
	listed = allowed.keep_if(fit)
	if (listed.any(|id| Pin.same_id(id, f.held))) listed else listed.append(f.held)
}

# Slice 269c2 (B6, Q648): `releases` keeps the ids of the line of H (`Own`) or the release line (`Releases`). H of no line keeps none (Q269c2-4 (a)).
in_line : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }, [Own, Releases] -> { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) }
in_line = |f, line| {
	keep = |id| match line {
		Own => Pin.same_line(f.held, id)
		Releases => PinOrder.line(id) == Stable
	}
	{ ..f, releases: f.releases.keep_if(|r| keep(r.id)) }
}

# Not older than H: the order of the line of H. An id of another line than H (`Releases`) has no order against H, so it is not older.
not_older : Str, Str, List({ id : Str, published_at : U64 }) -> Bool
not_older = |held, id, times| !Pin.same_line(held, id) or Pin.sort_order({ a: id, b: held, times }) != Before
