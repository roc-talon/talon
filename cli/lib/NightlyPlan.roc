import Nightlies
import Pin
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
	pick : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> { newest : Try(Str, [NoneKnown]), askable : List(Str), domain : List(Str) }
	pick = |f| {
		newest = Toolchain.range_pick({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude })
		{ newest: newest, askable: askable_of(f, newest), domain: f.releases.map(|r| r.id) }
	}

	## R-UP6, R-NI4, R-DL2, R-DL6 (slice 039b): the optional downloads of a free nightly. A compiler is optional when the search may ask it, and it is not installed: the allowed compilers (as `pick`) that are not older than H, that are not installed,
	## that are not N (N is a required download, R-UP6) and that are not H (the baseline, a required download, R-BL3). `ids` are in the order of `releases` (newest first, so the cap R-DL6 keeps the compilers that are nearest to N).
	## `sizes` are the asset sizes of `ids`, one row for each id (R-DL1: the line of a skipped download shows the size). A release with no asset for the host is no candidate (R-CV2), so it is never optional.
	## The search asks an optional compiler only when a pair needs it (slice 039b, `PickOptional`). With no opt-in (`--probe-downloads`, `--yes`) none is downloaded: they leave the search.
	optional : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> { ids : List(Str), sizes : List({ id : Str, size : U64 }) }
	optional = |f| {
		times = f.releases.map(|r| { id: r.id, published_at: r.published_at })
		newest = Toolchain.range_pick({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude })
		have = |id| f.installed.any(|i| Pin.same_id(i, id))
		fit = |id| Pin.sort_order({ a: id, b: f.held, times }) != Before and !have(id) and newest != Ok(id) and !Pin.same_id(id, f.held)
		listed = Toolchain.range_allowed({ releases: f.releases, req: f.req, now: f.now, min_age: f.min_age, snapshot: f.snapshot, nightly: f.nightly, exclude: f.exclude }).keep_if(|r| fit(r.id))
		{ ids: listed.map(|r| r.id), sizes: listed.keep_oks(|r| r.asset.map_ok(|asset| { id: r.id, size: asset.size })) }
	}

	## R-RP4, R-SP23, R-SP24, R-UP1, R-C7, R-C9 (slice 039c): the values of the movable compiler of `tln upgrade X` (the nightly is held, and a held move can include it). `releases`, `req`, `nightly`, `min_age`, `snapshot`, `held` and `installed` are the facts of `pick`.
	## The values are the compilers that the second search may move the nightly to: the allowed compilers (`Toolchain.range_allowed`: the range, the switch, `min-release-age`, the snapshot) that are installed, and H itself (R-C9: it stays a value, also when it is outside the range or too young).
	## A compiler older than H (`Pin.order`) is no value: `upgrade` moves up (D2 of slice 039, question Q2 of slice 039c). The order is the order of `releases`. A compiler that is not installed is no value: a held move makes no download (question Q1 of slice 039c). The id of the other tag form of H is H (`Pin.same_id`).
	movable : { releases : List(Nightlies.Release), req : Pin.Req, now : U64, min_age : U64, snapshot : Try(U64, [None]), nightly : Bool, exclude : List(Str), held : Str, installed : List(Str) } -> List(Str)
	movable = |f| askable_of(f, Err(NoneKnown))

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
	unify = |f| {
		texts = f.members.keep_oks(|m| m.pin).fold([], |found, text| if (found.contains(text)) found else found.append(text))
		differ = f.free and texts.len() >= 2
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
	not_older = |id| Pin.sort_order({ a: id, b: f.held, times }) != Before
	fit = |id| Pin.same_id(id, f.held) or (not_older(id) and (have(id) or extra == Ok(id)))
	listed = allowed.keep_if(fit)
	if (listed.any(|id| Pin.same_id(id, f.held))) listed else listed.append(f.held)
}
