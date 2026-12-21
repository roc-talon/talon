import records.Closure
import records.Artifact
import Catalog
import semver.Semver

## The compat table of a package page: one row for each version, on one shared time axis (the Roc nightlies).
## The input is the `runs` of `GET /v1/artifacts/{hash}/compat` (Registry R-AP4, R-AP17) of each version. Pure. Rules S-60 to S-65.
## It replaces the first idea of one status for each compiler (design page: research/site-design/gen.mjs, `packagePage`).
##
## | Rule | Text |
## | --- | --- |
## | S-60 | `short_date` of a nightly tag `nightly-2026-11-25-<sha>` is `25 Nov` (day with no leading zero, 3-letter English month, no year). Another text is returned as it is. |
## | S-61 | The rows are the entries with state Ok, in the given order (the caller gives high to low). A row has one line for each run, runs in byte order of `from`: `Passed 25 Nov to 30 Nov`, or `Passed 25 Nov` when `from` = `to`. A run with result fail, hang or crash says `Failed`. A version with no run has the one line `Not tested yet` and no bar. |
## | S-62 | A bar is the run on the shared axis. `axis` is the list of nightlies, oldest first. A run whose `from` or `to` is not in the axis has a line (S-61) and no bar. For `n` nightlies, a = index of `from`, b = index of `to`: `x = round(a * 10000 / n)`, `width = round((b - a + 1) * 10000 / n - 30)`, in hundredths of the axis width (30 is the gap of 0.3). `round` is half up on the exact value. `tall` is true for pass, false for the others. |
## | S-63 | `verdict`: `Err(None)` when the row of `newest` has a run. Else `<newest> is not tested yet. The newest tested release is <v>.` (`v`: the first row with a run; a table with no such row is `NothingTested`, S-64). |
## | S-64 | When no row has a run, the table is `NothingTested` (the page says "No test results yet"). |
## | S-65 | `from` and `to` of the table are `short_date` of the first and the last nightly of the axis ("" for an empty axis). |
## | S-90 | (slice 323) `stable(runs)` gives the marks of the stable compilers for one version: at most 2, the older compiler first. A stable run has a `to` that is a semver and not a nightly tag; its compiler is `to`. G = the highest compiler with a pass. No stable run: no mark. No pass: one red mark, the highest compiler. Else, when a compiler above G has a result that is not a pass: G in green, then the highest such compiler in red. Else, when a compiler below G has a result that is not a pass: the highest such compiler in red, then G in green. Else: G in green only. |
CompatView :: [].{

	Entry : { version : Str, state : Catalog.State, runs : List(Closure.Run) }

	## Hundredths of the axis width.
	Bar : { x : U64, width : U64, tall : Bool }

	Row : { version : Str, bars : List(CompatView.Bar), lines : List(Str) }

	Table : [NothingTested, Tested({ from : Str, to : Str, verdict : Try(Str, [None]), rows : List(CompatView.Row) })]

	## A stable compiler and its result (S-90).
	Mark : { version : Str, pass : Bool }

	## S-90.
	stable : List(Closure.Run) -> List(CompatView.Mark)
	stable = |runs| {
		tested = runs.keep_oks(
			|r| if (r.to.starts_with("nightly-")) Err(Skip) else Semver.parse(r.to).map_ok(|sv| { sv, version: r.to, pass: r.result == Pass }).map_err(|_| Skip),
		)
		above = |a, b| Semver.order_relative_to(a.sv, b.sv) == After
		highest = |list| list.fold(
			Err(Skip),
			|best, t| match best {
				Ok(b) if !above(t, b) => best
				_ => Ok(t)
			},
		)
		mark = |t| { version: t.version, pass: t.pass }
		match highest(tested.keep_if(|t| t.pass)) {
			Err(_) => match highest(tested) {
				Ok(t) => [mark(t)]
				Err(_) => []
			}
			Ok(g) => match highest(tested.keep_if(|t| !t.pass and above(t, g))) {
				Ok(f) => [mark(g), mark(f)]
				Err(_) => match highest(tested.keep_if(|t| !t.pass and above(g, t))) {
					Ok(f) => [mark(f), mark(g)]
					Err(_) => [mark(g)]
				}
			}
		}
	}

	months : List(Str)
	months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

	## S-60.
	short_date : Str -> Str
	short_date = |tag| match tag.split_on("-") {
		["nightly", _y, m, d, ..] => match (U64.from_str(m), U64.from_str(d)) {
			(Ok(mi), Ok(di)) if mi >= 1 and mi <= 12 => "${di.to_str()} ${CompatView.months.get(mi - 1) ?? ""}"
			_ => tag
		}
		_ => tag
	}

	## Half up on the exact value of `num / den` (den > 0).
	round_div : I64, I64 -> I64
	round_div = |num, den| (2 * num + den).div_floor_by(2 * den)

	## S-62.
	bars : List(Str), List(Closure.Run) -> List(CompatView.Bar)
	bars = |axis, runs| {
		n = axis.len()
		runs.keep_oks(
			|r| {
				a = axis.find_first_index(|t| t == r.from)?
				b = axis.find_first_index(|t| t == r.to)?
				if (b < a) Err(NoBar)
				else {
					ni = n.to_i64_wrap()
					x = CompatView.round_div(a.to_i64_wrap() * 10_000, ni)
					w = CompatView.round_div((b - a + 1).to_i64_wrap() * 10_000 - 30 * ni, ni)
					Ok({ x: x.to_u64_wrap(), width: if (w < 0) 0 else w.to_u64_wrap(), tall: r.result == Pass })
				}
			},
		)
	}

	## S-61: one line of a run.
	line : Closure.Run -> Str
	line = |r| {
		word = if (r.result == Pass) "Passed" else "Failed"
		from = CompatView.short_date(r.from)
		if (r.from == r.to) "${word} ${from}" else "${word} ${from} to ${CompatView.short_date(r.to)}"
	}

	## S-61, S-63, S-64, S-65.
	table : { newest : Str, axis : List(Str), entries : List(CompatView.Entry) } -> CompatView.Table
	table = |input| {
		rows = input.entries.keep_if(|e| e.state == Ok).map(
			|e| {
				runs = e.runs.sort_with(|a, b| Artifact.compare(a.from, b.from))
				{ version: e.version, has_runs: !runs.is_empty(), row: { version: e.version, bars: CompatView.bars(input.axis, runs), lines: if (runs.is_empty()) ["Not tested yet"] else runs.map(CompatView.line) } }
			},
		)
		match rows.find_first(|r| r.has_runs) {
			Err(_) => NothingTested
			Ok(tested) => {
				newest_has = rows.any(|r| r.version == input.newest and r.has_runs)
				verdict = if (newest_has) Err(None) else Ok("${input.newest} is not tested yet. The newest tested release is ${tested.version}.")
				Tested({
					from: input.axis.first().map_ok(CompatView.short_date) ?? "",
					to: input.axis.last().map_ok(CompatView.short_date) ?? "",
					verdict,
					rows: rows.map(|r| r.row),
				})
			}
		}
	}
}
