import Channel
import Clock
import Selector
import Text
import semver.Semver

## The order and the identity of compiler ids (slice 039s: split from `Pin`; rules R-NS1, R-CV1, Q648 of slice 269a2). A compiler id is of a line (`line`): a nightly, a release or prerelease, a user channel build. 2 lines have no order. Pure. `Pin.order`, `Pin.same_id`, `Pin.is_nightly` and `Pin.admits` use it.
PinOrder :: [].{

	## Is the id a nightly tag (`nightly-` and 3 parts, the form of Design 2)? A release is not.
	is_nightly : Str -> Bool
	is_nightly = |id| Selector.parse(id, Bool.False) == Ok(Nightly(id))

	## R-CV1 (slice 022): are the 2 ids one compiler? Equal texts, or two nightlies with the same date and the same sha (the two tag forms: `nightly-2026-July-23-abc1234` and `nightly-2026-07-23-abc1234`).
	same_id : Str, Str -> Bool
	same_id = |a, b| a == b or (
		match (nightly_key(a), nightly_key(b)) {
			(Ok(x), Ok(y)) => x == y
			_ => match (plain_of(a), plain_of(b)) {
				(Ok(x), Ok(y)) => same_id(x, y)
				_ => Bool.False
			}
		}
	)

	## Slice 277a (A1, R-IK9, Q277a-1 (b)): the `-safe` twin id of a plain nightly id (both tag forms). Any other text has no twin.
	twin_of : Str -> Try(Str, [NoTwin])
	twin_of = |id| if (is_nightly(id)) Ok("${id}-safe") else Err(NoTwin)

	## Slice 277a (A1, Q277-15 (a), Q277-17 (a)): the plain nightly id of a twin id (the tag form is kept). `X-safe-safe`, `Xsafe`, a release twin text and any other text: `Err(NotTwin)`.
	plain_of : Str -> Try(Str, [NotTwin])
	plain_of = |id| if (id.ends_with("-safe") and is_nightly(id.drop_suffix("-safe"))) Ok(id.drop_suffix("-safe")) else Err(NotTwin)

	# Q648 (slice 269a2, B5): a lower bound admits an id of its own line (2 nightlies, or 2 releases with no pre-release part) that `order_of` puts at or after it. RQ22: never an id over the limits.
	at_least : Str, Str, List({ id : Str, published_at : U64 }) -> Bool
	at_least = |bound, id, times| {
		both_nightly = is_nightly(bound) and is_nightly(id)
		both_release = is_release(bound) and is_release(id) and !over_limit(id)
		ordered = match order_of(id, bound, times) {
			After | Same => Bool.True
			_ => Bool.False
		}
		(both_nightly or both_release) and ordered
	}

	## Slice 269a2 (Q648, R-CH5, R-CH7): the channel of an id. `Nightly`: both tag forms. `Stable`: `X.Y.Z` and `X.Y.Z-<pre>` (no build part). `User(name)`: a build of a user channel. `Other`: any other text.
	## Slice 277a (A1): a twin (`<nightly tag>-safe`) is `NightlySafe`. `StableSafe` is made by no text in 0.0.2 (Q277-17 (a)).
	line : Str -> [Nightly, Stable, User(Str), NightlySafe, StableSafe, Other]
	line = |id| if is_nightly(id) {
		Nightly
	} else if plain_of(id).is_ok() {
		NightlySafe
	} else if is_stable(id) {
		Stable
	} else {
		match Channel.user_parts(id) {
			Ok(p) => User(p.prefix)
			Err(_) => Other
		}
	}

	## Slice 269a2 (Q648, B2, B3, B4, R-CH7): the order of 2 ids. The same id (`same_id`) is `Same`. 2 nightlies: the day, then the times, then the sha (R-NS1). 2 releases: the version, never a date.
	## 2 builds of one user channel: `Channel.user_order`. Any other pair (2 lines or channels, a prerelease, an id of no line) is `Apart`: it has no order.
	order_of : Str, Str, List({ id : Str, published_at : U64 }) -> [Before, Same, After, Apart]
	order_of = |a, b, times| if same_id(a, b) {
		Same
	} else {
		match (line(a), line(b)) {
			(Nightly, Nightly) => nightly_order(a, b, times)
			# Slice 277a (Q277a-2 (a)): 2 twins have the order of their plain nightlies. The times of the twin rows are read as times of the plain ids.
			(NightlySafe, NightlySafe) => match (plain_of(a), plain_of(b)) {
				(Ok(x), Ok(y)) => nightly_order(x, y, times.keep_oks(|row| plain_of(row.id).map_ok(|id| { id, published_at: row.published_at })))
				_ => Apart
			}
			(Stable, Stable) if is_release(a) and is_release(b) => by_version(a, b)
			(User(x), User(y)) if x == y => match Channel.user_order(a, b, times) {
				Ok(Before) => Before
				Ok(Same) => Same
				Ok(After) => After
				Err(_) => Apart
			}
			_ => Apart
		}
	}

	## The order of `order_of` for a caller whose rule across the 2 lines is not decided yet (RQ1, RQ2, RQ7 of slice 269a): the same in one line, and across a nightly and a release the date order of
	## R-NS1 before slice 269a (a release with a day in `times` is newer than a nightly of that day; a release with no day is older than each id with a day). Any other pair with no order is `Same`.
	sort_order : Str, Str, List({ id : Str, published_at : U64 }) -> [Before, Same, After]
	sort_order = |a, b, times| match order_of(a, b, times) {
		Before => Before
		Same => Same
		After => After
		Apart => if (is_nightly(a) and is_release(b)) or (is_release(a) and is_nightly(b)) {
			match (day_of(a, times), day_of(b, times)) {
				(Ok(x), Ok(y)) => match compare_dates(x, y) {
					Same => if (is_release(a)) After else Before
					other => other
				}
				(Err(_), Ok(_)) => Before
				(Ok(_), Err(_)) => After
				(Err(_), Err(_)) => Same
			}
		} else {
			Same
		}
	}

	# R-NS1: 2 nightlies. The day of the tag, then the times when both are known and differ, then the sha text.
	nightly_order : Str, Str, List({ id : Str, published_at : U64 }) -> [Before, Same, After, Apart]
	nightly_order = |a, b, times| match (nightly_key(a), nightly_key(b)) {
		(Ok(x), Ok(y)) => match compare_dates(x.date, y.date) {
			Same => match (published(a, times), published(b, times)) {
				(Ok(p), Ok(q)) if p != q => if (p < q) Before else After
				_ => match Text.compare(x.sha, y.sha) {
					Before => Before
					Same => Same
					After => After
				}
			}
			Before => Before
			After => After
		}
		_ => Apart
	}

	# The day as `[year, month, day]`: the date of a tag, or the UTC day of the `published_at` of a release.
	day_of : Str, List({ id : Str, published_at : U64 }) -> Try(List(U64), [NoDay])
	day_of = |id, times| match nightly_key(id) {
		Ok(key) => Ok(key.date)
		Err(_) => match published(id, times) {
			Ok(at) => {
				parts = Clock.format_utc(at).split_first("T").map_ok(|s| s.before.split_on("-").keep_oks(U64.from_str))
				match parts {
					Ok([y, m, d]) => Ok([y, m, d])
					_ => Err(NoDay)
				}
			}
			Err(_) => Err(NoDay)
		}
	}

	published : Str, List({ id : Str, published_at : U64 }) -> Try(U64, [NoTime])
	published = |id, times| match times.find_first(|row| same_id(row.id, id)) {
		Ok(row) => Ok(row.published_at)
		Err(_) => Err(NoTime)
	}

	by_version : Str, Str -> [Before, Same, After]
	by_version = |a, b| match (Semver.parse(a), Semver.parse(b)) {
		(Ok(x), Ok(y)) => x.order_relative_to(y)
		_ => Same
	}

	NightlyKey : { date : List(U64), sha : Str }

	compare_dates : List(U64), List(U64) -> [Before, Same, After]
	compare_dates = |a, b| match (a, b) {
		([x, .. as xs], [y, .. as ys]) => if (x < y) Before else if (x > y) After else compare_dates(xs, ys)
		_ => Same
	}

	# `nightly-<year>-<month or name>-<day>-<sha>` as the date numbers and the sha text.
	nightly_key : Str -> Try(NightlyKey, [NotNightly])
	nightly_key = |id| match id.split_on("-") {
		["nightly", year, month, day, sha] if is_nightly(id) => {
			numbers = [U64.from_str(year), month_number(month), U64.from_str(day)]
			match numbers {
				[Ok(y), Ok(m), Ok(d)] => Ok({ date: [y, m, d], sha })
				_ => Err(NotNightly)
			}
		}
		_ => Err(NotNightly)
	}

	month_number : Str -> Try(U64, [NotMonth])
	month_number = |text| match U64.from_str(text) {
		Ok(n) => Ok(n)
		Err(_) => match months.find_first(|(name, _)| name == text) {
			Ok((_, n)) => Ok(n)
			Err(_) => Err(NotMonth)
		}
	}

	months : List((Str, U64))
	months = [("January", 1), ("February", 2), ("March", 3), ("April", 4), ("May", 5), ("June", 6), ("July", 7), ("August", 8), ("September", 9), ("October", 10), ("November", 11), ("December", 12)]

	## Q648 (B2b, IR-B3): a release of the stable line: `X.Y.Z`, no pre-release part and no build part (`0.1.0+x` is not one).
	is_release : Str -> Bool
	is_release = |text| match Semver.parse(text) {
		Ok(v) => v.pre_release().is_empty() and v.build().is_empty()
		Err(_) => Bool.False
	}

	## Q650 D3 (B9): an id of the stable line: a release or a prerelease `X.Y.Z-<pre>`. No build part.
	is_stable : Str -> Bool
	is_stable = |text| match Semver.parse(text) {
		# Slice 277a (Q277-17 (a)): `X.Y.Z-safe` is a refused twin text, not a prerelease.
		Ok(v) => v.build().is_empty() and !text.ends_with("-safe")
		Err(_) => Bool.False
	}

	## Q650 D3 (B9): a prerelease `X.Y.Z-<pre>`. It can be named, and is never selected.
	is_prerelease : Str -> Bool
	is_prerelease = |text| is_stable(text) and !is_release(text)

	## RQ22 (the user, 2026-12-02): a version over the limits of the registry id (major <= 4095, minor <= 8191, patch < 2^25). It can be named, and is never selected.
	over_limit : Str -> Bool
	over_limit = |text| match Semver.parse(text) {
		Ok(v) => v.major() > 4095 or v.minor() > 8191 or v.patch() >= 33554432
		Err(_) => Bool.False
	}
}
