import lib.ManageUpdate

ManageupdateTest :: [].{}

# Slice 309 (R-RU2, R-CH15, R-CH8, R-C7): a young build is hidden from the choice of the newest. It does not make an older build newer.
# `now` is 2026-12-09T12:00:00Z (1796817600). The user builds N (12-08, 26 h old), A (11-30), B (11-24); the official nightlies ON (12-08, 26 h old), OA (12-01).

now : U64
now = 1796817600

day : U64
day = 86400

n_id = "nightly-reify-2026-12-08-2ceefc5"

a_id = "nightly-reify-2026-11-30-dcc7c46"

b_id = "nightly-reify-2026-11-24-5e1f0a2"

on_id = "nightly-2026-12-08-aaaaaaa"

oa_id = "nightly-2026-12-01-bbbbbbb"

times = [
	{ id: n_id, published_at: 1796724000 },
	{ id: a_id, published_at: 1796032800 },
	{ id: b_id, published_at: 1795514400 },
	{ id: on_id, published_at: 1796724000 },
	{ id: oa_id, published_at: 1796137200 },
]

# R-CH8 R-C7: hidden_newer
expect ManageUpdate.hidden_newer({ newest: a_id, times, now, min_age: 2 * day }) == True # user channel: N is young and after A
expect ManageUpdate.hidden_newer({ newest: oa_id, times, now, min_age: 2 * day }) == True # official
expect ManageUpdate.hidden_newer({ newest: n_id, times, now, min_age: 2 * day }) == False # equal build: nothing is after it
expect ManageUpdate.hidden_newer({ newest: n_id, times, now, min_age: 0 }) == False # age 0: nothing is hidden
expect ManageUpdate.hidden_newer({ newest: a_id, times, now, min_age: 0 }) == False
expect ManageUpdate.hidden_newer({ newest: a_id, times, now, min_age: day }) == False # N is 26 h old: not hidden by 1d
expect ManageUpdate.hidden_newer({ newest: a_id, times, now, min_age: 2 * day }) == True
expect ManageUpdate.hidden_newer({ newest: a_id, times: [{ id: a_id, published_at: 1796032800 }, { id: b_id, published_at: 1795514400 }], now, min_age: 2 * day }) == False # stale list: no hidden build
expect ManageUpdate.hidden_newer({ newest: oa_id, times: [{ id: oa_id, published_at: 1796137200 }], now, min_age: 2 * day }) == False # stale list, official
# R-C15 R-CH8: `min-release-age-exclude` lifts the age for the whole source, so the young build is itself the newest admitted build (`newest` = N), and no hidden build is after it.
# The function needs no exclude argument: with the exclusion the caller picks N, and the row N is not after N. This is right by R-CH8 (a young build is hidden from the newest only when the age applies).
expect ManageUpdate.hidden_newer({ newest: n_id, times, now, min_age: 2 * day }) == False

# R-CH15: newest_of
expect ManageUpdate.newest_of([b_id, a_id], times) == Ok(a_id)
expect ManageUpdate.newest_of([a_id, b_id], times) == Ok(a_id)
expect ManageUpdate.newest_of([oa_id], times) == Ok(oa_id)
expect ManageUpdate.newest_of([a_id, n_id, b_id], times) == Ok(n_id)
expect ManageUpdate.newest_of([], times) == Err(None)

# R-RU2 R-CH8 TW24: young_line, the 2 approved texts, the age in whole days
expect ManageUpdate.young_line({ held: n_id, newest: a_id, min_age: 2 * day, who: Default }) == "${n_id} is the default and is newer than ${a_id}, the newest build that is old enough (min-release-age 2d). It stays the default.\n"
expect ManageUpdate.young_line({ held: on_id, newest: oa_id, min_age: 2 * day, who: Default }) == "${on_id} is the default and is newer than ${oa_id}, the newest build that is old enough (min-release-age 2d). It stays the default.\n"
expect ManageUpdate.young_line({ held: n_id, newest: a_id, min_age: 2 * day, who: Pin }) == "${n_id} is newer than ${a_id}, the newest build that is old enough (min-release-age 2d). The pin stays.\n"
expect ManageUpdate.young_line({ held: n_id, newest: a_id, min_age: day, who: Pin }) == "${n_id} is newer than ${a_id}, the newest build that is old enough (min-release-age 1d). The pin stays.\n"
expect ManageUpdate.young_line({ held: n_id, newest: a_id, min_age: 0, who: Default }) == "${n_id} is the default and is newer than ${a_id}, the newest build that is old enough (min-release-age 0d). It stays the default.\n"
expect ManageUpdate.young_line({ held: n_id, newest: a_id, min_age: 5 * day, who: Pin }) == "${n_id} is newer than ${a_id}, the newest build that is old enough (min-release-age 5d). The pin stays.\n"

# R-CH15 R-CH8 R-C7: young_pin
expect ManageUpdate.young_pin({ held: n_id, allowed: [a_id, b_id], times, now, min_age: 2 * day }) == Ok("${n_id} is newer than ${a_id}, the newest build that is old enough (min-release-age 2d). The pin stays.\n") # pin newer than the newest admitted
expect ManageUpdate.young_pin({ held: on_id, allowed: [oa_id], times, now, min_age: 2 * day }) == Ok("${on_id} is newer than ${oa_id}, the newest build that is old enough (min-release-age 2d). The pin stays.\n")
expect ManageUpdate.young_pin({ held: a_id, allowed: [a_id, b_id], times, now, min_age: 2 * day }) == Err(None) # the pin is the newest admitted build: the old text
expect ManageUpdate.young_pin({ held: b_id, allowed: [a_id, b_id], times, now, min_age: 2 * day }) == Err(None) # the pin is older: it moves
expect ManageUpdate.young_pin({ held: a_id, allowed: [a_id, b_id], times: [{ id: a_id, published_at: 1796032800 }, { id: b_id, published_at: 1795514400 }], now, min_age: 2 * day }) == Err(None) # stale list
expect ManageUpdate.young_pin({ held: n_id, allowed: [a_id, b_id], times: [{ id: a_id, published_at: 1796032800 }, { id: b_id, published_at: 1795514400 }, { id: n_id, published_at: 1796724000 }], now, min_age: 0 }) == Err(None) # age 0: nothing is hidden
expect ManageUpdate.young_pin({ held: n_id, allowed: [], times, now, min_age: 2 * day }) == Err(None)
