import lib.CompatView
import records.Closure

CompatViewTest :: [].{}

# Tests of site/lib/CompatView.roc: rules S-60 to S-65. The tags are real nightly tags in form; the runs have the form of `runs` of R-AP17.

n0 = "nightly-2026-11-21-09f4dc3"

n1 = "nightly-2026-11-25-1111111"

n2 = "nightly-2026-11-28-2222222"

n3 = "nightly-2026-11-30-67e986d"

n4 = "nightly-2026-12-05-3333333"

axis5 = [n0, n1, n2, n3, n4]

run = |result, from, to| { hash: "H", target: "any", source: Bot, result, error_digest: Err(None), from, to }

entry = |version, state, runs| { version, state, runs }

# ---- S-60: short dates ----

# S-60: day with no leading zero, 3-letter month, no year. Another text stays.
expect CompatView.short_date(n1) == "25 Nov"
expect CompatView.short_date(n4) == "5 Dec"
expect CompatView.short_date("nightly-2026-01-02-abcdef0") == "2 Jan"
expect CompatView.short_date("nightly-2026-09-30-abcdef0") == "30 Sep"
expect CompatView.short_date("0.1.0") == "0.1.0"
expect CompatView.short_date("") == ""

# ---- S-62: bars on the shared axis ----

# S-62: 5 nightlies, each is 2000 hundredths. A pass is tall, the bar is shorter than its cell by the gap 30.
expect CompatView.bars(axis5, [run(Pass, n0, n3)]) == [{ x: 0, width: 7970, tall: Bool.True }]
expect CompatView.bars(axis5, [run(Fail, n1, n1)]) == [{ x: 2000, width: 1970, tall: Bool.False }]
expect CompatView.bars(axis5, [run(Pass, n4, n4)]) == [{ x: 8000, width: 1970, tall: Bool.True }]

# S-62: fail, hang and crash are all low.
expect CompatView.bars(axis5, [run(Hang, n2, n2)]).map(|b| b.tall) == [Bool.False]
expect CompatView.bars(axis5, [run(Crash, n2, n2)]).map(|b| b.tall) == [Bool.False]

# S-62: the rounding is half up on the exact value. 3 nightlies: x = 3333 and 6667, widths 3303 and 6637.
expect CompatView.bars([n0, n1, n2], [run(Pass, n1, n1), run(Pass, n2, n2), run(Pass, n0, n1)]) == [
	{ x: 3333, width: 3303, tall: Bool.True },
	{ x: 6667, width: 3303, tall: Bool.True },
	{ x: 0, width: 6637, tall: Bool.True },
]

# S-62: a run with an end that is not in the axis has no bar. The other runs keep theirs, in the order given.
expect CompatView.bars(axis5, [run(Pass, "nightly-2026-10-01-aaaaaaa", n1), run(Fail, n2, n2)]) == [{ x: 4000, width: 1970, tall: Bool.False }]
expect CompatView.bars([], [run(Pass, n0, n0)]) == []
expect CompatView.bars(axis5, []) == []

# ---- S-61, S-63, S-65: the table ----

tested_7 = [run(Pass, n1, n3)]

# S-61, S-63, S-65: the newest version 8.0.0 has no run, 7.0.0 passed from 25 Nov to 30 Nov. The yanked 6.0.0 is not a row, though it has a run.
expect CompatView.table({
	newest: "8.0.0",
	axis: axis5,
	entries: [entry("8.0.0", Ok, []), entry("7.0.0", Ok, tested_7), entry("6.0.0", Yanked("bad"), [run(Pass, n0, n0)])],
}) == Tested({
	from: "21 Nov",
	to: "5 Dec",
	verdict: Ok("8.0.0 is not tested yet. The newest tested release is 7.0.0."),
	rows: [
		{ version: "8.0.0", bars: [], lines: ["Not tested yet"] },
		{ version: "7.0.0", bars: [{ x: 2000, width: 5970, tall: Bool.True }], lines: ["Passed 25 Nov to 30 Nov"] },
	],
})

# S-63: the newest version has a run: no verdict text.
expect (
	match CompatView.table({ newest: "7.0.0", axis: axis5, entries: [entry("7.0.0", Ok, tested_7), entry("6.0.0", Ok, [])] }) {
		Tested(t) => (t.verdict, t.rows.map(|r| r.version))
		NothingTested => (Ok("wrong"), [])
	} == (Err(None), ["7.0.0", "6.0.0"])
)

# S-63: the verdict names the first (highest) row with a run, not the oldest.
expect (
	match CompatView.table({ newest: "9.0.0", axis: axis5, entries: [entry("9.0.0", Ok, []), entry("8.0.0", Ok, []), entry("7.0.0", Ok, tested_7), entry("6.0.0", Ok, [run(Fail, n0, n0)])] }) {
		Tested(t) => t.verdict
		NothingTested => Ok("wrong")
	} == Ok("9.0.0 is not tested yet. The newest tested release is 7.0.0.")
)

# S-61: the lines of one version: runs in byte order of `from`, one line each. Fail, hang and crash say `Failed`. One day: one date.
expect (
	match CompatView.table({
		newest: "1.0.0",
		axis: axis5,
		entries: [entry("1.0.0", Ok, [run(Pass, n3, n4), run(Fail, n0, n1), run(Hang, n2, n2), run(Crash, n4, n4)])],
	}) {
		Tested(t) => t.rows.map(|r| r.lines)
		NothingTested => []
	} == [["Failed 21 Nov to 25 Nov", "Failed 28 Nov", "Passed 30 Nov to 5 Dec", "Failed 5 Dec"]]
)

# S-62: in a row the bars follow the same order as the lines.
expect (
	match CompatView.table({ newest: "1.0.0", axis: axis5, entries: [entry("1.0.0", Ok, [run(Pass, n3, n4), run(Fail, n0, n1)])] }) {
		Tested(t) => t.rows.map(|r| r.bars)
		NothingTested => []
	} == [[{ x: 0, width: 3970, tall: Bool.False }, { x: 6000, width: 3970, tall: Bool.True }]]
)

# S-61: a run that is not on the axis still has its line.
expect (
	match CompatView.table({ newest: "1.0.0", axis: axis5, entries: [entry("1.0.0", Ok, [run(Pass, "nightly-2026-10-01-aaaaaaa", n1)])] }) {
		Tested(t) => t.rows.map(|r| (r.lines, r.bars))
		NothingTested => []
	} == [(["Passed 1 Oct to 25 Nov"], [])]
)

# S-61: a withdrawn version is not a row either.
expect (
	match CompatView.table({ newest: "2.0.0", axis: axis5, entries: [entry("2.0.0", Ok, tested_7), entry("1.0.0", Withdrawn("x"), tested_7)] }) {
		Tested(t) => t.rows.map(|r| r.version)
		NothingTested => []
	} == ["2.0.0"]
)

# S-64: no run at all: nothing tested. Runs of a yanked version do not count. An empty list of versions is nothing tested too.
expect CompatView.table({ newest: "1.0.0", axis: axis5, entries: [entry("1.0.0", Ok, []), entry("0.9.0", Ok, [])] }) == NothingTested
expect CompatView.table({ newest: "1.0.0", axis: axis5, entries: [entry("1.0.0", Ok, []), entry("0.9.0", Yanked(""), tested_7)] }) == NothingTested
expect CompatView.table({ newest: "1.0.0", axis: axis5, entries: [] }) == NothingTested

# S-65: the labels of the axis are its first and its last nightly. An empty axis gives "".
expect (
	match CompatView.table({ newest: "1.0.0", axis: [n2, n3], entries: [entry("1.0.0", Ok, [run(Pass, n2, n3)])] }) {
		Tested(t) => (t.from, t.to)
		NothingTested => ("wrong", "wrong")
	} == ("28 Nov", "30 Nov")
)
expect (
	match CompatView.table({ newest: "1.0.0", axis: [], entries: [entry("1.0.0", Ok, [run(Pass, n2, n3)])] }) {
		Tested(t) => (t.from, t.to)
		NothingTested => ("wrong", "wrong")
	} == ("", "")
)

# ---- S-90: the stable compilers of a version ----

srun = |result, to| run(result, to, to)

green = |v| { version: v, pass: Bool.True }

red = |v| { version: v, pass: Bool.False }

# S-90: no run, and only nightly runs: no mark.
expect CompatView.stable([]) == []
expect CompatView.stable([srun(Pass, n1), srun(Fail, n2)]) == []
# S-90: a `to` that is not a semver is not a stable run.
expect CompatView.stable([srun(Pass, "latest"), srun(Fail, "")]) == []
# S-90: a nightly run does not change the marks of the stable runs.
expect CompatView.stable([srun(Fail, n1), srun(Pass, "0.1.0"), srun(Pass, n3)]) == [green("0.1.0")]
# S-90: one compiler only: green or red.
expect CompatView.stable([srun(Pass, "0.1.0")]) == [green("0.1.0")]
expect CompatView.stable([srun(Fail, "0.1.0")]) == [red("0.1.0")]
# S-90: always passed: the highest compiler, green. The order is by semver, not by text.
expect CompatView.stable([srun(Pass, "0.1.0"), srun(Pass, n1)]) == [green("0.1.0")]
expect CompatView.stable([srun(Pass, "0.10.0"), srun(Pass, "0.9.0")]) == [green("0.10.0")]
expect CompatView.stable([srun(Pass, "0.9.0"), srun(Pass, "0.10.0")]) == [green("0.10.0")]
# S-90: never passed: the highest compiler, red. Hang and crash are failures.
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Hang, "0.2.0")]) == [red("0.2.0")]
expect CompatView.stable([srun(Crash, "0.1.0")]) == [red("0.1.0")]
expect CompatView.stable([srun(Fail, "0.9.0"), srun(Fail, "0.10.0")]) == [red("0.10.0")]
# S-90: passes on the newest, failed before: red (the highest below G), then green.
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Fail, "0.2.0"), srun(Pass, "0.3.0"), srun(Pass, "0.4.0")]) == [red("0.2.0"), green("0.4.0")]
expect CompatView.stable([srun(Fail, "0.9.0"), srun(Pass, "0.10.0")]) == [red("0.9.0"), green("0.10.0")]
# S-90: a failure of crash or hang below G is red too.
expect CompatView.stable([srun(Crash, "0.1.0"), srun(Hang, "0.2.0"), srun(Pass, "0.3.0")]) == [red("0.2.0"), green("0.3.0")]
# S-90: fails on the newest, passed before: green, then red (the highest). An older failure is not shown.
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Pass, "0.2.0"), srun(Fail, "0.3.0"), srun(Fail, "0.10.0")]) == [green("0.2.0"), red("0.10.0")]
expect CompatView.stable([srun(Pass, "0.9.0"), srun(Fail, "0.10.0")]) == [green("0.9.0"), red("0.10.0")]
# S-90: failures on both sides of G: only the one above G is shown.
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Pass, "0.2.0"), srun(Crash, "0.3.0")]) == [green("0.2.0"), red("0.3.0")]
# S-90: a pass and a failure on the same compiler (two targets) is a pass: green only.
expect CompatView.stable([srun(Pass, "0.1.0"), srun(Fail, "0.1.0")]) == [green("0.1.0")]
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Pass, "0.1.0")]) == [green("0.1.0")]
expect CompatView.stable([srun(Fail, "0.2.0"), srun(Pass, "0.2.0"), srun(Pass, "0.1.0")]) == [green("0.2.0")]
# S-90: a pass below a mixed compiler: the mixed compiler is G, the failure below G is shown first.
expect CompatView.stable([srun(Fail, "0.1.0"), srun(Pass, "0.2.0"), srun(Fail, "0.2.0")]) == [red("0.1.0"), green("0.2.0")]
# S-90: the order of the input does not change the marks.
expect CompatView.stable([srun(Pass, "0.3.0"), srun(Fail, "0.1.0"), srun(Fail, "0.2.0")]) == [red("0.2.0"), green("0.3.0")]
# S-90: a run over a range of stable compilers counts for its `to`.
expect CompatView.stable([run(Pass, "0.1.0", "0.2.0")]) == [green("0.2.0")]
