import MergeProto

GroupmergeProto :: [].{}

# Slice 348 (docs/slices/348-group-merge.md, Design Q749): the client sends each `group` text once in `groups` of a closure query (Registry R-AP16, R-AP63).
# The registry reads one `group` text that is in `groups` 2 times as ONE ask, and a release must fit both filters (R-AP63). So 2 items of one group text with different ranges or series lose releases that one of them needs.
# The functions are proposals of the test agent: the code agent may dispute the names and the places (section 10 of the slice file).
#
# | Function | What it gives |
# | --- | --- |
# | `MergeProto.merge_groups` (new) | The items of one `group` text (exact text, Design Q749: 2 letter cases stay 2 asks, slice 319) become one item. The merge rule is below |
# | `ClosureRequest.request` | The `groups` of the request are `merge_groups` of the given groups (the first query, the query of a successor) |
# | `LogSnapshot.second_request` | The `groups` of the second query of a held move are `merge_groups` of the given groups |
#
# The merge rule (Design Q749):
#
# | Member | Items of one group text | Merged item |
# | --- | --- | --- |
# | `range` | All have the same text | That text |
# | `range` | One item has no range | No range (a range, also `*`, never admits a pre-release; no range keeps them) |
# | `range` | Different texts | One covering range: from the lowest lower bound to the highest upper bound, written `>=<low>, <<high>`, or `>=<low>` when one range has no upper bound |
# | `range` | No covering range can be written | No range (question Q348-1 in the slice file: what this case is) |
# | `series` | All the same | That series |
# | `series` | Different, or one item has no series (all series) | No series |
# | Place | | The place of the first item of that group text. The other items are removed (TW24 proposal: the design gives no order) |

g = "github.com/acme/known/releases/download/{v}/"

g_upper = "github.com/Acme/Known/releases/download/{v}/"

h = "github.com/acme/other/releases/download/{v}/"

item : Str, Try(Str, [None]), Try(Str, [None]) -> { group : Str, series : Try(Str, [None]), range : Try(Str, [None]) }
item = |group, series, range| { group, series, range }

# 2 items of the group `g` with these series and ranges: the one merged item.
two : Try(Str, [None]), Try(Str, [None]), Try(Str, [None]), Try(Str, [None]) -> List({ group : Str, series : Try(Str, [None]), range : Try(Str, [None]) })
two = |s1, r1, s2, r2| MergeProto.merge_groups([item(g, s1, r1), item(g, s2, r2)])

# R-AP16, R-AP63, Q749 (range, series), RED (compile: the name does not exist): 2 items of one group text give one item.
# The covering range of `^1` and `^3` holds 2.x too: each slot filters the answer again with its own range and series (Q749 "filter again"; the L2 cases q749-*).
expect {
	rows = [
		("equal items: one item, the range text as written", two(Ok("1"), Ok("^1"), Ok("1"), Ok("^1")), [item(g, Ok("1"), Ok("^1"))]),
		("equal ranges, no series", two(Err(None), Ok("~1.2"), Err(None), Ok("~1.2")), [item(g, Err(None), Ok("~1.2"))]),
		("equal items with no range and no series", two(Err(None), Err(None), Err(None), Err(None)), [item(g, Err(None), Err(None))]),
		("^1 and ^3 (2 series): the covering range, no series", two(Ok("1"), Ok("^1"), Ok("3"), Ok("^3")), [item(g, Err(None), Ok(">=1.0.0, <4.0.0"))]),
		("~1.2 and ^1.5 (a gap 1.3 to 1.5)", two(Err(None), Ok("~1.2"), Err(None), Ok("^1.5")), [item(g, Err(None), Ok(">=1.2.0, <2.0.0"))]),
		("^0.2 and ^0.4", two(Ok("0.2"), Ok("^0.2"), Ok("0.4"), Ok("^0.4")), [item(g, Err(None), Ok(">=0.2.0, <0.5.0"))]),
		(">=1.0.0, <1.5.0 and ^1.4 (overlap), one series", two(Ok("1"), Ok(">=1.0.0, <1.5.0"), Ok("1"), Ok("^1.4")), [item(g, Ok("1"), Ok(">=1.0.0, <2.0.0"))]),
		("^1 and ^1.1: the covering range is that of ^1, in the written form", two(Err(None), Ok("^1"), Err(None), Ok("^1.1")), [item(g, Err(None), Ok(">=1.0.0, <2.0.0"))]),
		("=1.2.3 (add with a version, R-AD26) and ^1.4", two(Err(None), Ok("=1.2.3"), Err(None), Ok("^1.4")), [item(g, Err(None), Ok(">=1.2.3, <2.0.0"))]),
		("^1 and >=2.0.0 (no upper bound)", two(Err(None), Ok("^1"), Err(None), Ok(">=2.0.0")), [item(g, Err(None), Ok(">=1.0.0"))]),
		("the same set in 2 texts: different texts, so the written form", two(Err(None), Ok("^1"), Err(None), Ok(">=1.0.0, <2.0.0")), [item(g, Err(None), Ok(">=1.0.0, <2.0.0"))]),
		("one item with no range: no range", two(Ok("1"), Ok("^1"), Ok("1"), Err(None)), [item(g, Ok("1"), Err(None))]),
		("one item with no range, the other first", two(Ok("1"), Err(None), Ok("1"), Ok("^1")), [item(g, Ok("1"), Err(None))]),
		("different series, equal ranges: no series", two(Ok("1"), Ok("^1"), Ok("2"), Ok("^1")), [item(g, Err(None), Ok("^1"))]),
		("one series and no series (all series): no series", two(Ok("1"), Ok("^1"), Err(None), Ok("^1")), [item(g, Err(None), Ok("^1"))]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-AP16, Q749 (same group, place), slice 319 (Registry R-AP16: 2 spellings of one group are 2 asks), RED (compile): which items merge, and where the merged item goes.
expect {
	rows = [
		("no duplicate: the list as given", MergeProto.merge_groups([item(g, Ok("1"), Ok("^1")), item(h, Err(None), Err(None))]), [item(g, Ok("1"), Ok("^1")), item(h, Err(None), Err(None))]),
		("the empty list", MergeProto.merge_groups([]), []),
		("2 letter cases of one group stay 2 items", MergeProto.merge_groups([item(g, Ok("1"), Ok("^1")), item(g_upper, Ok("1"), Ok("^1.1"))]), [item(g, Ok("1"), Ok("^1")), item(g_upper, Ok("1"), Ok("^1.1"))]),
		("the merged item has the place of the first item of its group", MergeProto.merge_groups([item(h, Err(None), Ok("^2")), item(g, Ok("1"), Ok("^1")), item(h, Err(None), Ok("^2")), item(g, Ok("3"), Ok("^3"))]), [item(h, Err(None), Ok("^2")), item(g, Err(None), Ok(">=1.0.0, <4.0.0"))]),
		("3 items of one group", MergeProto.merge_groups([item(g, Ok("2"), Ok("^2")), item(g, Ok("1"), Ok("^1")), item(g, Ok("3"), Ok("^3"))]), [item(g, Err(None), Ok(">=1.0.0, <4.0.0"))]),
		("3 items, one with no range", MergeProto.merge_groups([item(g, Ok("1"), Ok("^1")), item(g, Ok("1"), Err(None)), item(g, Ok("1"), Ok("^1.1"))]), [item(g, Ok("1"), Err(None))]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q348-1 (TW17 question, the reading of the test agent): "no covering range can be written". roc-semver 0.2.1 `VersionReq` is an AND list of comparators, and each comparator is one interval,
# so the set of each range is one interval, and one interval always covers 2 intervals: `>=<low>, <<high>`. The reading: only a range text that does not parse (the client checks each range at load, R-TF4,
# so this is a guard) gives no range. An upper-only range and a lower-only range give `>=0.0.0` (every release; still no pre-release), not "no range". The human accepts or changes these rows.
expect {
	rows = [
		("<1.0.0 and >=2.0.0: every release, written >=0.0.0", two(Err(None), Ok("<1.0.0"), Err(None), Ok(">=2.0.0")), [item(g, Err(None), Ok(">=0.0.0"))]),
		("<1.5.0 and ^1.4: the lowest lower bound is 0.0.0", two(Err(None), Ok("<1.5.0"), Err(None), Ok("^1.4")), [item(g, Err(None), Ok(">=0.0.0, <2.0.0"))]),
		("a text that does not parse: no range", two(Err(None), Ok("latest"), Err(None), Ok("^1")), [item(g, Err(None), Err(None))]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
