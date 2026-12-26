import records.Closure as Wire
import semver.Semver
import semver.VersionReq
import Age
import Fail
import Ident
import Pin
import Toolchain

## The body of `POST /v1/closure` from the resolve request (slice 205, Registry 4.1, R-AP16, R-AP60, R-AP61; CLI 7.3, R-DI1; Design 4.1, R-ID7). Pure.
## The type of the body is `records.Closure.Request` (R-PK7). The client limits (R-AP46, R-AP78) are `check` and `check_shorts`: the flow counts and calls them before the send.
ClosureRequest :: [].{

	## One group of the request, as `Wire.GroupQuery`: `group` is the URL form (R-AP15), `series` and `range` are optional. `range` is one text in the form of `talon.toml` (how a variable with 2 or more ranges gives one text is question Q2).
	Group : { group : Str, series : Try(Str, [None]), range : Try(Str, [None]) }

	## One row of the compiler list of the registry (R-AP5, R-RE4): the tag, the GitHub `published_at` in seconds (R-DI10) and the log index (R-AP19).
	Row : { id : Str, published_at : U64, log_index : U64 }

	## The `snapshot` of the run for compilers (R-C7, R-DT3, R-DT4): the time form hides a compiler that is published after it, the log form hides a row with a log index above N.
	Snapshot : [None, Time(U64), Log(U64)]

	## What decides the domain of a free compiler (R-NS3): `rows` are the compiler list (nightlies only, R-AP57 step 1). `nightly` is the switch (R-NS1, R-NS8: the result of `Pin.switch`). `req` is the text of the `[toolchain] roc` range (R-NS7, checked at load: `Pin.parse_req` reads it). `now`, `min_age` (seconds) and `exclude` (R-C15 patterns) are for `min-release-age` (R-C7).
	## Slice 206d2 (Design Q468): `nightly_from` is the source of the switch (`Pin.switch`), for the text of `no_compiler`. Left out: `Default`.
	## Slice 269c2 (B10, R-AP74, Q648): `held` is H, the compiler that the command holds. With it only the rows of the line of H stay (`Pin.same_line`), so both ends of the window are of that line. Left out: as before.
	Domain : { rows : List(ClosureRequest.Row), nightly : Bool, nightly_from ?: Pin.Source, req : Try(Str, [Unset]), now : U64, min_age : U64, exclude : List(Str), snapshot : ClosureRequest.Snapshot, held ?: Str }

	## The window W (R-AP16 `compilers`). `Held(id)`: the `roc:` pin is held (Resolution 9, R-RP2): `from` = `to` = `id`, as it is in the header (a release or a nightly that the registry does not list too, R-AP60). `Free(domain)`: the oldest and the newest compiler of the domain.
	## `None`: no window (`tln probe --range`).
	## `Report(domain)` (slice 205b, R-AP74 row 4): as `Free`, for a command that only reports. When no compiler stays it gives no `compilers` member (`Err(None)`), not `Err(NoCompiler)`.
	Window : [None, Held(Str), Free(ClosureRequest.Domain), Report(ClosureRequest.Domain)]

	## The facts of the first query. `groups` are in the order that the caller gives (the order of the variables). `entries` are the values of the header entries (Design 4.2): a release URL, a path, or another text.
	Facts : { groups : List(ClosureRequest.Group), entries : List(Str), window : ClosureRequest.Window }

	## R-AP16, R-ID7, R-DI1: the request. `groups`: `merge_groups` of the given groups (slice 348, Design Q749), with the members of `Group`. `hashes`: the hash of each entry that is a release URL (`Ident.of_url`), each hash once, in the order of first appearance in `entries` (R-AP74 row 5). An entry that is a path or a URL that has no hash (`Foreign`) gives no hash.
	## `compilers` (R-AP16, R-AP60, R-AP61):
	##
	## | `window` | `compilers` |
	## | --- | --- |
	## | `None` | `Err(None)` (no member) |
	## | `Held(id)` | `Ok([{ from: Ok(id), to: Ok(id) }])`. Slice 277b (Q667): a twin id adds the window of its plain id after it |
	## | `Free(domain)` | `Ok([{ from: Ok(oldest), to: Ok(newest) }])` (a list of 1 window, Design Q667) of the compilers that stay (below). No compiler stays: `Err(NoCompiler)` (R-AP61: the command stops, see `no_compiler`). |
	## | `Report(domain)` | As `Free`. No compiler stays: `Err(None)` (no member). |
	##
	## The compilers that stay, in the order of R-NS1 (`Pin.order` with the `published_at` of the rows): a row stays when
	## all hold: (1) a nightly tag (`Pin.is_nightly`) only when `nightly` is true (the list has nightlies only, R-AP57 step 1: with the switch off nothing stays, R-NS2); (2) `req` is `Err(Unset)` or `Pin.admits` it (R-NS7);
	## (3) it is not hidden by `min_age` and `exclude` (`Age.hides`, R-C7, R-C15); (4) the `snapshot` allows it: `Time(t)`: `published_at <= t`; `Log(n)`: `log_index <= n`; `None`: always.
	request : ClosureRequest.Facts -> Try(Wire.Request, [NoCompiler])
	request = |facts| {
		# Slice 277b (Q667, Q663 part 5): a held twin sends 2 windows in one request: the twin, then its plain compiler.
		plain = match facts.window {
			Held(id) => Pin.plain_of(id).map_ok(|p| [{ from: Ok(p), to: Ok(p) }]) ?? []
			_ => []
		}
		compilers = ClosureRequest.window_of(facts.window)?.map_ok(|window| [window].concat(plain))
		found = facts.entries.keep_oks(|entry| Ident.of_url(entry).map_ok(|ident| ident.hash))
		hashes = found.fold([], |acc, hash| if (acc.contains(hash)) acc else acc.append(hash))
		Ok({ groups: ClosureRequest.merge_groups(facts.groups), hashes, compilers })
	}

	## Slice 348 (R-AP16, R-AP63, R-DI1, Design Q749): the client sends each `group` text once. The items of one exact `group` text (letter case counts, slice 319) become one item, at the place of the first item.
	##
	## | Member | Items of one group text | Merged item |
	## | --- | --- | --- |
	## | `series` | All the same | That series |
	## | `series` | Different, or one item has no series | No series |
	## | `range` | One item has no range | No range |
	## | `range` | All the same text | That text |
	## | `range` | Different texts | The covering range: `>=<low>, <<high>`, or `>=<low>` when one range has no upper bound |
	## | `range` | One text does not parse (Q749-1) | No range |
	merge_groups : List(ClosureRequest.Group) -> List(ClosureRequest.Group)
	merge_groups = |items| {
		var $out = []
		for it in items {
			if !$out.any(|o| o.group == it.group) {
				$out = $out.append(merged(it, items.keep_if(|x| x.group == it.group)))
			}
		}
		$out
	}

	window_of : ClosureRequest.Window -> Try(Try(Wire.Window, [None]), [NoCompiler])
	window_of = |window| match window {
		None => Ok(Err(None))
		Held(id) => Ok(Ok({ from: Ok(id), to: Ok(id) }))
		Report(domain) => match open_release(domain) {
			Ok(id) => Ok(Ok({ from: Ok(id), to: Err(None) }))
			Err(None) => match ClosureRequest.ends(ClosureRequest.staying(domain), domain.rows) {
				Ok(span) => Ok(Ok({ from: Ok(span.oldest), to: Ok(span.newest) }))
				Err(NoCompiler) => Ok(Err(None))
			}
		}
		Free(domain) => match open_release(domain) {
			Ok(id) => Ok(Ok({ from: Ok(id), to: Err(None) }))
			Err(None) => {
				span = ClosureRequest.ends(ClosureRequest.staying(domain), domain.rows)?
				Ok(Ok({ from: Ok(span.oldest), to: Ok(span.newest) }))
			}
		}
	}

	## The rows that stay in the domain.
	staying : ClosureRequest.Domain -> List(ClosureRequest.Row)
	staying = |domain| {
		times = domain.rows.map(|r| { id: r.id, published_at: r.published_at })
		req = match domain.req {
			Err(Unset) => Ok(Any)
			Ok(text) => Pin.parse_req(text)
		}
		match req {
			Err(BadReq) => []
			Ok(parsed) => domain.rows.keep_if(
				|r| in_held_line(domain, r.id)
					and (!Pin.is_nightly(r.id) or domain.nightly)
					# R-CH16: a user-channel build is local only, so it is never in a registry window.
					and (Pin.is_nightly(r.id) or !Pin.counts_as_nightly(r.id))
					and Pin.admits({ req: parsed, id: r.id, times })
					and !Age.hides({ now: domain.now, min_age: domain.min_age, published_at: r.published_at, exclude: domain.exclude, name: Ok(Age.compiler_name(r.id)) })
					and ClosureRequest.allowed(domain.snapshot, r),
			)
		}
	}

	allowed : ClosureRequest.Snapshot, ClosureRequest.Row -> Bool
	allowed = |snapshot, row| match snapshot {
		None => Bool.True
		Time(t) => row.published_at <= t
		Log(n) => row.log_index <= n
	}

	## The oldest and the newest of the rows, by `Pin.order` (R-NS1).
	ends : List(ClosureRequest.Row), List(ClosureRequest.Row) -> Try({ oldest : Str, newest : Str }, [NoCompiler])
	ends = |kept, all| match kept {
		[] => Err(NoCompiler)
		[first, .. as rest] => {
			times = all.map(|r| { id: r.id, published_at: r.published_at })
			ordered = |a, b| Pin.sort_order({ a, b, times })
			Ok(
				rest.fold(
					{ oldest: first.id, newest: first.id },
					|acc, r| {
						oldest = if (ordered(r.id, acc.oldest) == Before) r.id else acc.oldest
						newest = if (ordered(r.id, acc.newest) == After) r.id else acc.newest
						{ oldest, newest }
					},
				),
			)
		}
	}

	## R-AP74 row 3, G-C26 (slice 205b): the one `range` text of a variable with 2 or more ranges. The distinct ranges in the order of first appearance, joined with `, ` (the intersection). A range `*` is dropped. No range left (also an empty list): `Err(None)`, and `range` is left out.
	join_ranges : List(Str) -> Try(Str, [None])
	join_ranges = |ranges| {
		distinct = ranges.fold([], |acc, range| if (range == "*" or acc.contains(range)) acc else acc.append(range))
		if (distinct.is_empty()) Err(None) else Ok(Str.join_with(distinct, ", "))
	}

	## Slice 206d2 (Design Q468): the switch and the range cause give `Toolchain.range_failed` (exit 10), as `direct`. The other causes keep the texts below.
	## R-AP74 row 4, R-NS2 (slice 205b): the failure of a command that must choose a compiler when `request` gave `Err(NoCompiler)`. Kind `NoTuple` (exit 10). The message names the first of these that leaves no compiler, in this order: the list is empty, the `nightly` switch, the `[toolchain] roc` range, `min-release-age`, the snapshot (the texts are a proposal, see the slice file).
	no_compiler : ClosureRequest.Domain -> Fail
	no_compiler = |domain| {
		no_age = { ..domain, snapshot: None }
		no_age_no_snapshot = { ..no_age, min_age: 0 }
		# Design Q468, R-SO13: the switch and the range give the text of `Toolchain.range_failed`, as `direct` (the req text as written, `""` when unset as in `ResolveSelect.ranged!`).
		range_failed = Toolchain.range_failed({ req_text: domain.req ?? "", switch: { nightly: domain.nightly, source: domain.?nightly_from ?? Default } })
		cause = if domain.rows.is_empty() {
			"the compiler list of the registry is empty"
		} else if !domain.nightly or ClosureRequest.staying(no_age_no_snapshot).is_empty() {
			return range_failed
		} else if ClosureRequest.staying(no_age).is_empty() {
			"min-release-age hides each compiler"
		} else {
			"the snapshot hides each compiler"
		}
		Fail.new(NoTuple, "no compiler is left: ${cause}")
	}

	## The JSON text of `request` (`records.Closure.encode_request`).
	body : ClosureRequest.Facts -> Try(Str, [NoCompiler])
	body = |facts| ClosureRequest.request(facts).map_ok(Wire.encode_request)

	## R-AP78, R-AP46: the limits of a closure query, checked before the send. A request is never split. The counts are those of the request (`groups`, `hashes`) and the byte length of its body text. The checks run in this order: the body (262144 bytes), `groups` (300), `hashes` (1000). A count at the limit is valid.
	## Over a limit: `Err` with kind `Internal` (exit 1) and the message `the closure query has <count> <item>, over the limit of <limit>: the project is past what Talon supports now`, with `<item>` = `bytes`, `groups` or `hashes` (a proposal, R-OUT2).
	check : { groups : U64, hashes : U64, bytes : U64 } -> Try({}, Fail)
	check = |counts| {
		over = |item, count, limit| Err(Fail.new(Internal, "the closure query has ${count.to_str()} ${item}, over the limit of ${limit.to_str()}: the project is past what Talon supports now"))
		if counts.bytes > 262144.U64 {
			over("bytes", counts.bytes, 262144.U64)
		} else if counts.groups > 300 {
			over("groups", counts.groups, 300.U64)
		} else if counts.hashes > 1000 {
			over("hashes", counts.hashes, 1000.U64)
		} else {
			Ok({})
		}
	}

	## R-AP78, R-AP46, R-SN1: more than 50 short names in one command (a count of 50 is valid): `Err` with kind `Usage` (exit 2) and the message `<count> short names are over the limit of 50: use full names (owner/repo) in the command or in talon.toml, or run 2 commands` (a proposal). Slice 211 calls it.
	check_shorts : U64 -> Try({}, Fail)
	check_shorts = |count| if count > 50 {
		Err(Fail.new(Usage, "${count.to_str()} short names are over the limit of 50: use full names (owner/repo) in the command or in talon.toml, or run 2 commands"))
	} else {
		Ok({})
	}
}

# Slice 269c2 (B10, Q648): with `held`, a row of the line of H only.
in_held_line : ClosureRequest.Domain, Str -> Bool
in_held_line = |domain, id| match domain.?held {
	Ok(held) => Pin.same_line(held, id)
	Err(_) => Bool.True
}

# Slice 269c2 (Q269c2-2 (a), R-AP60): H a release (or prerelease) and a list with no row of the release line (the registry before slice 269d1): the window is from H with no end. No nightly is free.
open_release : ClosureRequest.Domain -> Try(Str, [None])
open_release = |domain| match domain.?held {
	Ok(held) if Pin.same_line(held, "0.0.0") and !domain.rows.any(|r| Pin.same_line(held, r.id)) => Ok(held)
	_ => Err(None)
}

# Slice 348 (Design Q749): the one item of the items `same` of one group text. `first` is the first item of `same`.
merged : ClosureRequest.Group, List(ClosureRequest.Group) -> ClosureRequest.Group
merged = |first, same| {
	series = if (same.all(|x| x.series == first.series)) first.series else Err(None)
	range = if same.any(|x| x.range == Err(None)) {
		Err(None)
	} else if same.all(|x| x.range == first.range) {
		first.range
	} else {
		covering(same.keep_oks(|x| x.range))
	}
	{ group: first.group, series, range }
}

# Slice 348 (Design Q749, Q749-1): each range is one interval [lo, hi) of release keys (an AND list of intervals). The cover is [lowest lo, highest hi).
# A text that does not parse gives no range.
covering : List(Str) -> Try(Str, [None])
covering = |texts| {
	bounds = texts.map(|t| VersionReq.parse(t).map_ok(|req| req.key_bounds()))
	if bounds.any(|b| b.is_err()) {
		Err(None)
	} else {
		ok = bounds.keep_oks(|b| b)
		lo = ok.fold(U64.highest, |m, b| m.min(b.lo))
		hi = ok.fold(0, |m, b| m.max(b.hi))
		match Semver.from_key(lo) {
			Err(NotExact) => Err(None)
			Ok(low) => if hi == U64.highest {
				Ok(">=${low.to_str()}")
			} else {
				match Semver.from_key(hi) {
					Ok(high) => Ok(">=${low.to_str()}, <${high.to_str()}")
					Err(NotExact) => Err(None)
				}
			}
		}
	}
}
