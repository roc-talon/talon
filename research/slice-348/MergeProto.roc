import semver.Semver
import semver.VersionReq

MergeProto :: [].{

	## Slice 348 prototype (Design Q749): the merge of the items of one `group` text. Not the code of the slice: it shows that the rows of `tests/unit/GroupmergeTest.roc` can all pass together.
	merge_groups : List({ group : Str, series : Try(Str, [None]), range : Try(Str, [None]) }) -> List({ group : Str, series : Try(Str, [None]), range : Try(Str, [None]) })
	merge_groups = |items| {
		var $out = []
		for it in items {
			if !$out.any(|o| o.group == it.group) {
				same = items.keep_if(|x| x.group == it.group)
				$out = $out.append(merged(same))
			}
		}
		$out
	}
}

merged = |same| match same {
	[] => crash "no item"
	[first, .. as rest] => {
		series = if (rest.all(|x| x.series == first.series)) first.series else Err(None)
		ranges = same.map(|x| x.range)
		range = if ranges.any(|r| r == Err(None)) {
			Err(None)
		} else if rest.all(|x| x.range == first.range) {
			first.range
		} else {
			covering(ranges.keep_oks(|r| r))
		}
		{ group: first.group, series, range }
	}
}

# Each range is one interval [lo, hi) of release keys (an AND list of intervals). The cover is [min lo, max hi).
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
