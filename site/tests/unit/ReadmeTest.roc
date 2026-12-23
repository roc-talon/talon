import md.Md
import core.Remote
import ../../Api
import ../../Load
import ../../Readme
import ../../ReadmeDoc

## Slice 325 (`docs/slices/325-readme.md`): the source URL and the cache (S-92), the outcome and the guard (S-93),
## the tree (S-94, S-97, S-99, S-101) and the data through JSON (4.1). Raw HTML: `ReadmeHtmlTest.roc`.
## URL rules: `ReadmeLinkTest.roc`. They run with `roc test checks.roc`.
## The names of the functions and of their results that the design does not give are proposals for the review.
## The CommonMark rules are tested by Boink, not here: one contract test pins what Talon uses.
ReadmeTest :: [].{}

# ---- the parser that Talon uses (S-94): one contract test ----

# S-94: the options of the rule.
s94_opts : Md.Opts
s94_opts = { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 }

# S-94: `Readme.opts` are the options of the rule.
expect Readme.opts == s94_opts

contract_text = "a\nb <br> https://a.example\n\n| h1 | h2 |\n|----|----|\n| c |\n\n# Same\n\n# Same\n\n>>>>>>>>> deep\n"

quoted : Md.Block, U64 -> Md.Block
quoted = |b, n| if (n == 0) b else quoted(Md.Block.Quote([b]), n - 1)

cell : Str -> List(Md.Inline)
cell = |s| [Md.Inline.Text(s)]

contract_blocks : List(Md.Block)
contract_blocks = [
	Md.Block.Para([Md.Inline.Text("a"), Md.Inline.Soft, Md.Inline.Text("b "), Md.Inline.Html("<br>"), Md.Inline.Text(" "), Md.Inline.Link({ dest: "https://a.example", title: "", content: [Md.Inline.Text("https://a.example")], auto: Extended })]),
	Md.Block.Table({ aligns: [Plain, Plain], head: [cell("h1"), cell("h2")], rows: [[cell("c"), []]] }),
	Md.Block.Heading({ level: 1, id: "same", content: cell("Same") }),
	Md.Block.Heading({ level: 1, id: "same-1", content: cell("Same") }),
	quoted(Md.Block.Para(cell("deep")), 8),
]

# S-94: a soft line end is `Soft`, a raw tag is `Html`, a bare URL is a `Link`, a short table row is padded,
# a repeated heading gets `-1`, and of 9 quotes 8 stay with their text. Green with the released package.
expect Md.parse(contract_text, s94_opts) == contract_blocks

# ---- S-92: the source, the tag and the cache ----

# The bytes of a percent-encoded text. A `%` with no 2 hex digits after it stays, so a bare `%` is seen by the checks below.
hex : U8 -> Try(U8, [NotHex])
hex = |c|
	if c >= '0' and c <= '9' {
		Ok(c - '0')
	} else if c >= 'a' and c <= 'f' {
		Ok(c - 'a' + 10)
	} else if c >= 'A' and c <= 'F' {
		Ok(c - 'A' + 10)
	} else {
		Err(NotHex)
	}

unpercent : Str -> Str
unpercent = |s| {
	var $out = []
	var $rest = s.to_utf8()
	while !$rest.is_empty() {
		match $rest {
			['%', a, b, .. as more] => match (hex(a), hex(b)) {
				(Ok(hi), Ok(lo)) => {
					$out = $out.append(hi * 16 + lo)
					$rest = more
				}
				_ => {
					$out = $out.append('%')
					$rest = $rest.drop_first(1)
				}
			}
			[c, .. as more] => {
				$out = $out.append(c)
				$rest = more
			}
			[] => {}
		}
	}
	Str.from_utf8_lossy($out)
}

raw_base = "https://raw.githubusercontent.com"

# Whether the source URL of `tag` is a URL with no raw space, `#` or `?` whose decoded path is the one of the rule.
source_ok : Str -> Bool
source_ok = |tag| {
	url = Readme.source_url(raw_base, "o", "r", tag)
	unpercent(url) == "${raw_base}/o/r/${tag}/README.md" and !url.contains(" ") and !url.contains("#") and !url.contains("?")
}

# S-92: `<README_BASE>/<owner>/<repo>/<tag>/README.md`.
expect Readme.source_url(raw_base, "roc-lang", "basic-cli", "0.29.0") == "https://raw.githubusercontent.com/roc-lang/basic-cli/0.29.0/README.md"

# S-92: a base with a final `/` gives the same URL.
expect Readme.source_url("http://127.0.0.1:8801/", "o", "r", "1.0.0") == "http://127.0.0.1:8801/o/r/1.0.0/README.md" and Readme.source_url("http://127.0.0.1:8801", "o", "r", "1.0.0") == "http://127.0.0.1:8801/o/r/1.0.0/README.md"

# S-92: a tag with `+` stays the same tag (literal or percent-encoded).
expect source_ok("1.0.0+build.1")

# S-92, Q-325-17: `/` stays literal.
expect Readme.source_url(raw_base, "o", "r", "core/0.1.0") == "${raw_base}/o/r/core/0.1.0/README.md"

# S-92, Q-325-17: the tag is percent-encoded again, and `/` is not.
expect Readme.source_url(raw_base, "o", "r", "core/a b#1%") == "${raw_base}/o/r/core/a%20b%231%25/README.md"
expect Readme.source_url(raw_base, "o", "r", "a%2Fb") == "${raw_base}/o/r/a%252Fb/README.md"

# S-92: a space, `%` and `#` in a tag are percent-encoded, so they do not cut or change the URL.
expect source_ok("a b") and source_ok("100%") and source_ok("a%2Fb") and source_ok("v#1")

asset = "https://github.com/o/r/releases/download"

# S-92: the tag of the shown version is the tag of its asset URL.
expect Readme.tag_of("${asset}/1.0.0/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst") == Ok("1.0.0")

expect Readme.tag_of("${asset}/core-0.1.0/core-abc.tar.zst") == Ok("core-0.1.0")

# S-92: a tag with `/` is the whole text before the file name.
expect Readme.tag_of("${asset}/core/0.1.0/abc.tar.zst") == Ok("core/0.1.0")

tag_in : Str -> Try(Str, [NoTag])
tag_in = |encoded| Readme.tag_of("${asset}/${encoded}/x.tar.zst")

# S-92, Q-325-17: the tag of the asset URL is percent-decoded.
expect tag_in("1.0.0%2Bbuild.1") == Ok("1.0.0+build.1") and tag_in("1.0.0+build.1") == Ok("1.0.0+build.1")
expect tag_in("core%2F0.1.0") == Ok("core/0.1.0") and tag_in("core%2f0.1.0") == Ok("core/0.1.0")
expect tag_in("a%20b") == Ok("a b") and tag_in("100%25") == Ok("100%") and tag_in("v%231") == Ok("v#1")

# S-92, Q-325-17: it is decoded one time only.
expect tag_in("a%252Fb") == Ok("a%2Fb") and tag_in("a%2523") == Ok("a%23") and tag_in("a%2520b") == Ok("a%20b")

# S-92, S-95, S-101, Q-325-17: `source` has the tag encoded, with `/` literal.
expect Readme.of_blocks([], { owner: "o", repo: "r", tag: "core/a b#1%" }).source == "https://github.com/o/r/blob/core/a%20b%231%25/README.md"
expect Readme.of_blocks([], { owner: "o", repo: "r", tag: "a%2Fb" }).source == "https://github.com/o/r/blob/a%252Fb/README.md"

# S-92: a URL that is no release asset has no tag.
expect ["https://github.com/o/r/archive/refs/tags/1.0.0.tar.gz", "https://a.example/x.tar.zst", ""].all(|u| Readme.tag_of(u) == Err(NoTag)) and Readme.tag_of("${asset}/1.0.0/x.tar.zst") == Ok("1.0.0")

# S-92: the key is `<site>/_readme/<owner>/<repo>/<tag>/<rules_version>`.
expect Readme.rules_version != "" and Readme.cache_key("https://roc-talon.org", "o", "r", "1.0.0") == "https://roc-talon.org/_readme/o/r/1.0.0/${Readme.rules_version}"

a_doc : ReadmeDoc.Doc
a_doc = { blocks: [], cut: Bool.False, source: "" }

# S-92: `Shown`, `Absent` and `TooBig` are kept 24 h.
expect Readme.keep_for(Shown(a_doc)) == Ok(86_400) and Readme.keep_for(Absent) == Ok(86_400) and Readme.keep_for(TooBig) == Ok(86_400)

# S-120: `Failed` is kept 10 s, so that the readers that wait do not all ask GitHub again.
expect Readme.keep_for(Failed) == Ok(10) and Readme.keep_for(Absent) == Ok(86_400)

# S-92, Q-325-24: `Loading` is not kept.
expect Readme.keep_for(Loading) == Err(NoKeep) and Readme.keep_for(TooBig) == Ok(86_400)

# ---- 4.6: the value in the Cache API ----

# 4.6: a `Done` value is shown, at each time.
expect [Shown(a_doc), Absent, TooBig].all(|r| Readme.seen(Done(r), 0) == Show(r) and Readme.seen(Done(r), 1_750_000_000_000) == Show(r))

started : U64
started = 1_750_000_000_000

# 4.6: a marker that is less than 60 s old: another request parses now.
expect Readme.seen(Started(started), started) == Wait and Readme.seen(Started(started), started + 59_999) == Wait

# 4.6: a marker of 60 s or more: the parse died.
expect Readme.seen(Started(started), started + 60_000) == Show(TooBig) and Readme.seen(Started(started), started + 600_000) == Show(TooBig)

# 4.6: a marker with a time later than now: `Wait`, also when it is more than 60 s later.
expect Readme.seen(Started(started + 1), started) == Wait and Readme.seen(Started(started + 120_000), started) == Wait

# S-120: a failure that is in the cache is shown as a failure.
expect Readme.seen(Done(Failed), started) == Show(Failed)

# S-120: `Fetching` waits for 10 s. After that the job did not come to the parse, and a new one is allowed.
expect Readme.seen(Fetching(started), started + 9_999) == Wait and Readme.seen(Fetching(started), started + 10_000) == Again

# S-120: a `Fetching` marker with a time later than now: `Wait`, as for `Started`.
expect Readme.seen(Fetching(started + 1), started) == Wait and Readme.seen(Fetching(started + 60_000), started) == Wait and Readme.seen(Fetching(started), started + 60_000) == Again

# 4.6, S-120: each value of the cache goes through JSON. Green with the types alone.
expect [Done(Shown(a_doc)), Done(Absent), Done(TooBig), Done(Failed), Fetching(started), Started(started)].all(
	|k| {
		kept : Readme.Kept
		kept = k
		back : Try(Readme.Kept, _)
		back = Json.parse(Json.to_str(kept))
		back == Ok(kept)
	},
)

# ---- S-93, 4.3: the guard ----

# The expected values are sums of the table of 4.3, done by hand. `T`: the bytes `[ ] * _ ! < & \`, backticks and line ends of a run.
# `B`: the bytes of a run. `L`: the lines of the file. `S`: the lines that start a block. A text here has no line end at its end,
# because the table does not say if a last line end starts one more line.

max_bytes = 131_072

big : U64 -> Str
big = |n| "x".repeat(n)

counts : U64, U64, U64 -> { work : U64, depth : U64, cells : U64 }
counts = |work, depth, cells| { work, depth, cells }

work_of : Str -> U64
work_of = |s| Readme.measure(s).work

depth_of : Str -> U64
depth_of = |s| Readme.measure(s).depth

cells_of : Str -> U64
cells_of = |s| Readme.measure(s).cells

# 4.3: the base of a file: 6 x L x L + 50 x cells + 130 x bytes. Here L = 1 and 1 cell: 6 + 50 + 130 = 186.
expect Readme.measure("a") == counts(186, 0, 1)

# T is 2: 5 x 2 x 2 = 20. Base of 3 bytes: 6 + 50 + 390 = 446.
expect Readme.measure("a**") == counts(466, 0, 1)

# Each byte of T: 5 x 1 x 1 = 5. Base of 2 bytes: 316. `[`, `*`, `_`, `!` and `\` have no other weight here.
expect ["a[", "a*", "a_", "a!", "a\\"].all(|s| work_of(s) == 321)

# `]` with no `[`: also B x 1 = 2, and no distance. 5 + 2 + 316.
expect work_of("a]") == 323

# `<`: also B x 3 = 6, and A x A / 2 = 0 (a whole-number division). 5 + 6 + 316.
expect work_of("a<") == 327

# 2 `<`: 20 + 3 x (3 x 2) + 2 x 2 / 2 + 446 = 20 + 18 + 2 + 446.
expect work_of("a<<") == 486

# `&`: also 1,600. 5 + 1,600 + 316.
expect work_of("a&") == 1921

# 2 `&`: 20 + 3,200 + 446.
expect work_of("a&&") == 3666

# A backtick: also B x min(1, 80) = 2. 5 + 2 + 316.
expect work_of("a`") == 323

# A backtick after a backslash: T = 2, B x (1 after a backslash + 1) = 3 x 2 = 6. 20 + 6 + 446.
expect work_of("a\\`") == 472

# 80 backticks: 5 x 80 x 80 = 32,000; B x 80 = 81 x 80 = 6,480; base 6 + 50 + 10,530 = 10,586.
expect work_of("a${"`".repeat(80)}") == 49_066

# 81 backticks: the count for B stays 80: 32,805 + 82 x 80 (6,560) + 10,716.
expect work_of("a${"`".repeat(81)}") == 50_081

# The distance of `]` to the first `[` of the run is 3: 20 (T) + 5 (B x 1) + 20 x 3 + 706 (base of 5 bytes).
expect work_of("a[bc]") == 791

# Each `]` counts to the first `[`: 3 + 4 = 7. 80 (T = 4) + 12 (B x 2) + 140 + 836.
expect work_of("a[[b]]") == 1068

# A distance over a line end is 2: 45 (T = 3) + 4 + 40 + base (L = 2: 24; 2 cells: 100; 4 bytes: 520).
expect work_of("a[\n]") == 733

# No distance to a `[` of another run: run 1 "a[\n" 20; run 2 "b]" 5 + 2; base (L = 3: 54; 2 cells: 100; 6 bytes: 780).
expect work_of("a[\n\nb]") == 961

# A line of the run starts with `[`: also 12 x lines x B = 36. 20 + 3 (B x 1) + 40 + 36 + 446.
expect work_of("[a]") == 545

# The same `[` after another byte: 20 + 4 + 40 + 576.
expect work_of("x[a]") == 640

# After a container marker it is the start: S = 1 (22), depth 1 + 1. 20 + 6 + 40 + 72 (12 x 1 x 6) + 22 + 836.
expect Readme.measure(">  [a]") == counts(996, 2, 1)

# Also 300 x the count of `&` in this term: 20 + 12 x 1 x (2 + 300) = 3,624; 1,600; base 316.
expect work_of("[&") == 5560

# Lines of the run: 20 (T = 2) + 12 x 2 x 3 = 72; base (L = 2: 24; 2 cells: 100; 3 bytes: 390).
expect work_of("[\na") == 606

# The term is for the run with the `[` only: 20 + 12 x 1 x 2 = 24; base (L = 3: 54; 100; 4 bytes: 520).
expect work_of("[\n\na") == 718

# S = 1 is 22 x 1 x 1: 6 + 22 + 50 + 390.
expect ["- a", "+ a", "# a", "> a", "= a", "5 a"].all(|s| work_of(s) == 468)

# `*` and `_` start a block and are in T: 5 + 22 + 316.
expect work_of("*a") == 343 and work_of("_a") == 343

# `|` starts a block, costs 500 and makes 2 cells: 6 + 22 + 100 + 500 + 260.
expect Readme.measure("|a") == counts(888, 0, 2)

# `|` in a line: 6 + 100 + 500 + 260.
expect Readme.measure("a|") == counts(866, 0, 2)

# A block start after spaces and a tab, 6 bytes: 6 + 22 + 50 + 780. A marker later in the line is no start: 6 + 50 + 650.
expect Readme.measure("  \t# a") == counts(858, 3, 1) and work_of("a - #") == 706

# S is squared: 5 (1 line end) + 22 x 2 x 2 + 6 x 2 x 2 + 50 x 2 + 130 x 7.
expect work_of("- a\n- b") == 1127

# A table: 5 + 22 x 4 (S = 2) + 24 + 500 x 6 + 50 x 8 (2 lines x (3 + 1) cells) + 130 x 11.
expect Readme.measure("|a|b|\n|-|-|") == counts(4947, 0, 8)

# Cells are a sum over the runs: 1 x (3 + 1) + 1 x (1 + 1).
expect cells_of("|||\n\na|") == 6

# ---- the runs and the line ends ----

# One run: 125 (T = 5) + 24 + 100 + 910.
expect Readme.measure("a**\nb**") == counts(1159, 0, 2)

# A blank line ends the run: 45 (T = 3) + 20 (T = 2) + 54 + 100 + 1,040.
expect Readme.measure("a**\n\nb**") == counts(1259, 0, 2)

# A line with only spaces and tabs is blank: 45 + 20 + 54 + 100 + 1,430 (11 bytes). Its 6 columns of white space are a depth of 3.
expect Readme.measure("a**\n  \t\nb**") == counts(1649, 3, 2)

# CRLF: a CR before the line end is part of a blank line. The same sum, 10 bytes.
expect Readme.measure("a**\r\n\r\nb**") == counts(1519, 0, 2)

# CRLF in one run: 5 + 24 + 100 + 520. A CR is not in T.
expect work_of("a\r\nb") == 649

# A CR that is not before the line end makes no blank line: one run, T = 6 (180) + 54 + 150 (3 cells) + 1,300.
expect Readme.measure("a**\n\r \nb**") == counts(1684, 0, 3)

# ---- the depth ----

# 1 for each `>`; 1 for a list marker with white space after it; 0.5 for each column of white space.
expect depth_of(">>>>a") == 4 and depth_of("> > a") == 3
expect ["- - a", "+ + a", "* * a", "1. 1) a"].all(|s| depth_of(s) == 3)

# A tab is 4 columns.
expect depth_of("    a") == 2 and depth_of("-\ta") == 3 and depth_of("\t- - a") == 5

# A marker with the line end after it, LF or CRLF.
expect depth_of("-\na") == 1 and depth_of("-\r\na") == 1

# The start ends at 2 marker bytes with no space between them, and at another byte.
expect depth_of("- - --") == 3 and ["-a", "--a", "**a**", "a > > >"].all(|s| depth_of(s) == 0) and depth_of(">>a") == 2

# The depth of the file is the largest one of its lines.
expect depth_of("x\n- - a\ny") == 3

# ---- the limits: 128 KiB, depth 100, 100,000 cells, 50,000,000 units of work ----

# At most 128 KiB. The work of the largest one: 6 + 50 + 130 x 131,072.
expect work_of(big(max_bytes)) == 17_039_416 and Readme.fits(big(max_bytes)) and !Readme.fits(big(max_bytes + 1))

deep_100 = "${"- ".repeat(66)}>a"

deep_101 = "${">".repeat(101)}a"

# A depth of 100 fits and 101 does not.
expect depth_of(deep_100) == 100 and Readme.fits(deep_100) and depth_of(deep_101) == 101 and !Readme.fits(deep_101)

# Tabs: 50 tabs are 100, and 2 more spaces are 101.
expect Readme.fits("${"\t".repeat(50)}a") and !Readme.fits("${"\t".repeat(50)}  a")

# 100 lines x (999 + 1) cells. Work: 49,005 (T = 99) + 499,500 (999 `|`) + 5,000,000 (cells) + 60,000 (L = 100) + 22 + 155,610 (1,197 bytes).
cells_max = "${"|".repeat(999)}${"\na".repeat(99)}"

# 100,000 cells fit, and one more (a second run of 1 cell) does not.
expect Readme.measure(cells_max) == counts(5_764_137, 0, 100_000) and Readme.fits(cells_max)
expect cells_of("${cells_max}\n\na") == 100_001 and !Readme.fits("${cells_max}\n\na")

# `n` times `!` after an `a`: 5 x n x n + 6 + 50 + 130 x (n + 1).
bangs : U64 -> Str
bangs = |n| "a${"!".repeat(n)}"

# The largest one that fits: n = 3,149 gives 49,581,005 + 409,556.
work_max = bangs(3149)

# n = 3,150 gives 49,612,500 + 409,686.
work_over = bangs(3150)

expect work_of(work_max) == 49_990_561 and Readme.fits(work_max)
expect work_of(work_over) == 50_022_186 and !Readme.fits(work_over)

# 2 paragraphs of 2,000: 20,020,005 (T = 2,001) + 20,000,000 + 54 + 100 + 520,520 (4,004 bytes). In one run they do not fit.
two_runs = "${bangs(2000)}\n\n${bangs(2000)}"

expect work_of(two_runs) == 40_540_679 and Readme.fits(two_runs) and !Readme.fits("${bangs(2000)}\n${bangs(2000)}")

# ---- the hostile texts of `research/slice-325/guard/proposed.out` and `worker-holes.out` ----

# S = 2,000: 22 x 2,000 x 2,000 is 88,000,000.
expect !Readme.fits("${"# a\n".repeat(1000)}\n".repeat(2))

# S = 1,900: 79,420,000.
expect !Readme.fits("${"- a\n  b\n".repeat(100)}\n".repeat(19))

# Link definitions: 12 x 1,000 lines x 7,000 bytes is 84,000,000.
expect !Readme.fits("[a]: b\n".repeat(1000))
expect !Readme.fits("${"[a]: b\n".repeat(1000)}\n".repeat(3))

# 100 references: 12 x 900 lines x 30,000 is over 300,000,000.
expect !Readme.fits("[a]: ${"&a;".repeat(100)}\n${"b\n".repeat(900)}")

# Distances: 20 x 200 x about 20,000, and 20 x 1,000 x about 7,000.
expect !Readme.fits("${"[".repeat(200)}${"a ".repeat(10_000)}${"]".repeat(200)}")
expect !Readme.fits("${"[".repeat(1000)}${"a ".repeat(3000)}${"]".repeat(1000)}")

# 10 runs of about 2,000 bytes of T: 10 x 20,000,000.
expect !Readme.fits("${"[a](b) ".repeat(999)}\n\n".repeat(10))

# 1,999 `<`: 102,000 bytes x 6,000.
expect !Readme.fits("a${"<?".repeat(1999)}${"a".repeat(100_000)}")

# T = 32,000.
expect !Readme.fits("${"\\(".repeat(30_000)}${"]".repeat(2000)}")

# Depth.
expect !Readme.fits("${">".repeat(4000)}a\n")
expect !Readme.fits("${"- ".repeat(4000)}a\n")
expect [1000, 1200, 1400, 1600].all(|d| !Readme.fits("${"- ".repeat(d)}a\n"))
expect [3000, 6000, 12_000, 25_000].all(|d| !Readme.fits("${">".repeat(d)}a\n"))

# A table of 4,000 x 4,000 cells.
expect !Readme.fits("${"|".repeat(4000)}\n${"|-".repeat(3999)}|\n${"a\n".repeat(4000)}")

# ---- S-93: the outcome ----

got : U16, Str -> [Parse(Str), Absent, TooBig, Failed]
got = |status, text| Readme.outcome(status, text.to_utf8())

# S-93: 200 with a body that passes the guard goes to the parser with its text.
expect got(200, "# A \u(e9)\r\n") == Parse("# A \u(e9)\r\n")

# S-93: 404 is `Absent`, also with a body.
expect got(404, "404: Not Found") == Absent

# S-93: another status is `Failed`.
expect got(200, "ok") == Parse("ok") and [204, 301, 403, 429, 500, 503].all(|s| got(s, "# A\n") == Failed)

# S-93: a body that is not UTF-8 is `Failed`.
expect got(200, "ok") == Parse("ok") and Readme.outcome(200, [0x61, 0xff, 0x62]) == Failed and Readme.outcome(200, [0xc3]) == Failed

# S-93: each limit of the guard at its value and one over: bytes, depth, cells, work.
expect got(200, big(max_bytes)) == Parse(big(max_bytes)) and got(200, big(max_bytes + 1)) == TooBig
expect got(200, deep_100) == Parse(deep_100) and got(200, deep_101) == TooBig
expect got(200, cells_max) == Parse(cells_max) and got(200, "${cells_max}\n\na") == TooBig
expect got(200, work_max) == Parse(work_max) and got(200, work_over) == TooBig

# ---- S-94, S-97, S-99, S-101: the tree ----

ctx : Readme.Ctx
ctx = { owner: "o", repo: "r", tag: "1.0.0" }

source = "https://github.com/o/r/blob/1.0.0/README.md"

of : List(Md.Block) -> ReadmeDoc.Doc
of = |blocks| Readme.of_blocks(blocks, ctx)

# A whole tree with no cut.
full : List(ReadmeDoc.Block) -> ReadmeDoc.Doc
full = |blocks| { blocks, cut: Bool.False, source }

mt : Str -> Md.Inline
mt = |s| Md.Inline.Text(s)

mp : Str -> Md.Block
mp = |s| Md.Block.Para([mt(s)])

t : Str -> ReadmeDoc.Inline
t = |s| ReadmeDoc.Inline.Text(s)

p : Str -> ReadmeDoc.Block
p = |s| ReadmeDoc.Block.Para([t(s)])

md_link : Str, List(Md.Inline) -> Md.Inline
md_link = |dest, content| Md.Inline.Link({ dest, title: "", content, auto: No })

link : Str, List(ReadmeDoc.Inline) -> ReadmeDoc.Inline
link = |href, content| ReadmeDoc.Inline.Link({ href, content })

# S-101: `source` is the GitHub blob URL of the README at the tag.
expect of([]) == full([])
expect Readme.of_blocks([], { owner: "roc-lang", repo: "basic-cli", tag: "0.29.0" }) == { blocks: [], cut: Bool.False, source: "https://github.com/roc-lang/basic-cli/blob/0.29.0/README.md" }

# S-94: each inline kind. The title of a link and of an image is not kept.
expect of([Md.Block.Para([mt("a "), Md.Inline.Code("c"), Md.Inline.Hard, Md.Inline.Emph([mt("e")]), Md.Inline.Strong([mt("s")]), Md.Inline.Link({ dest: "https://a.example/", title: "T", content: [mt("l")], auto: No }), Md.Inline.Image({ src: "i.png", title: "T", alt: "A" })])]) == full([ReadmeDoc.Block.Para([t("a "), ReadmeDoc.Inline.Code("c"), ReadmeDoc.Inline.Break, ReadmeDoc.Inline.Emph([t("e")]), ReadmeDoc.Inline.Strong([t("s")]), link("https://a.example/", [t("l")]), ReadmeDoc.Inline.Image({ src: "https://raw.githubusercontent.com/o/r/1.0.0/i.png", alt: "A", width: "", height: "" })])])

# S-94: each block kind. S-100: the label of a code block is the first word of `info`, and the text is as it is.
expect of([Md.Block.Rule, Md.Block.Code({ info: "roc ignore", text: "a <b> &amp;\n  c" }), Md.Block.Code({ info: "", text: "" }), Md.Block.Quote([mp("q")])]) == full([ReadmeDoc.Block.Rule, ReadmeDoc.Block.Code({ lang: "roc", text: "a <b> &amp;\n  c" }), ReadmeDoc.Block.Code({ lang: "", text: "" }), ReadmeDoc.Block.Quote([p("q")])])

expect of([Md.Block.List({ ordered: Bool.True, start: 3, tight: Bool.False, items: [[mp("a")], [mp("b"), Md.Block.Rule]] })]) == full([ReadmeDoc.Block.Items({ ordered: Bool.True, start: 3, tight: Bool.False, items: [[p("a")], [p("b"), ReadmeDoc.Block.Rule]] })])

expect of([Md.Block.Table({ aligns: [Left, Center, Right, Plain], head: [[mt("a")], [mt("b")], [], []], rows: [[[mt("1")], [], [Md.Inline.Strong([mt("3")])], []]] })]) == full([ReadmeDoc.Block.Table({ aligns: [Left, Center, Right, Plain], head: [[t("a")], [t("b")], [], []], rows: [[[t("1")], [], [ReadmeDoc.Inline.Strong([t("3")])], []]] })])

# S-94: a `Soft` is a space, adjacent texts are one text, an empty text is left out.
expect of([Md.Block.Para([mt(""), mt("a"), Md.Inline.Soft, mt("b"), mt(""), mt("c")])]) == full([p("a bc")])

# S-94, F12: a carriage return in a text is a space, also one from `&#13;`.
expect of([mp("a\rb")]) == full([p("a b")])
expect Readme.of_blocks(Md.parse("a&#13;b\n", s94_opts), ctx) == full([p("a b")])

# S-94: a style inside the same style adds no element.
expect of([Md.Block.Para([Md.Inline.Strong([mt("a"), Md.Inline.Strong([mt("b")]), mt("c")])])]) == full([ReadmeDoc.Block.Para([ReadmeDoc.Inline.Strong([t("abc")])])])
expect of([Md.Block.Para([Md.Inline.Emph([Md.Inline.Emph([mt("a")])])])]) == full([ReadmeDoc.Block.Para([ReadmeDoc.Inline.Emph([t("a")])])])

# S-94: a style inside another style stays, and a style inside itself through another adds none.
expect of([Md.Block.Para([Md.Inline.Emph([Md.Inline.Strong([Md.Inline.Emph([mt("a")])])])])]) == full([ReadmeDoc.Block.Para([ReadmeDoc.Inline.Emph([ReadmeDoc.Inline.Strong([t("a")])])])])

# S-94, F12: a link inside a link gives only its content.
expect of([Md.Block.Para([md_link("https://a.example/", [mt("a "), md_link("https://b.example/", [mt("b")])])])]) == full([ReadmeDoc.Block.Para([link("https://a.example/", [t("a b")])])])

# S-95, S-94: a refused destination gives the content only, merged with the texts around it. `ftp://` of an autolink too.
expect of([Md.Block.Para([mt("a"), md_link("javascript:alert(1)", [mt("b")]), mt("c")])]) == full([p("abc")])
expect Readme.of_blocks(Md.parse("see ftp://a.example/x\n", s94_opts), ctx) == full([p("see ftp://a.example/x")])

# S-95: an email autolink stays a `mailto:` link.
expect Readme.of_blocks(Md.parse("<a@b.example>\n", s94_opts), ctx) == full([ReadmeDoc.Block.Para([link("mailto:a@b.example", [t("a@b.example")])])])

# S-96: an image in a link keeps the link. An image that is not allowed to load gives its alt text there, with no second link.
expect of([Md.Block.Para([md_link("https://a.example/", [Md.Inline.Image({ src: "b.svg", title: "", alt: "A" })])])]) == full([ReadmeDoc.Block.Para([link("https://a.example/", [ReadmeDoc.Inline.Image({ src: "https://raw.githubusercontent.com/o/r/1.0.0/b.svg", alt: "A", width: "", height: "" })])])])
expect of([Md.Block.Para([md_link("https://a.example/", [Md.Inline.Image({ src: "http://b.example/x.png", title: "", alt: "A" })])])]) == full([ReadmeDoc.Block.Para([link("https://a.example/", [t("A")])])])

mh : U8, Str -> Md.Block
mh = |level, id| Md.Block.Heading({ level, id, content: [mt("H")] })

h : U8, Str -> ReadmeDoc.Block
h = |level, id| ReadmeDoc.Block.Heading({ level, id, content: [t("H")] })

# S-97: levels 1 to 6 give h2, h3, h4, h5, h6, h6, and the id gets `readme-`.
expect of([mh(1, "a"), mh(2, "b"), mh(3, "c"), mh(4, "d"), mh(5, "e"), mh(6, "f")]) == full([h(2, "readme-a"), h(3, "readme-b"), h(4, "readme-c"), h(5, "readme-d"), h(6, "readme-e"), h(6, "readme-f")])

# S-97: an empty id gives no id.
expect of([mh(1, "")]) == full([h(2, "")])

# S-99: a heading in a list, a quote in a quote, a quote in a list and a list in a quote stay what they are.
md_list : List(List(Md.Block)) -> Md.Block
md_list = |xs| Md.Block.List({ ordered: Bool.False, start: 1, tight: Bool.True, items: xs })

items : List(List(ReadmeDoc.Block)) -> ReadmeDoc.Block
items = |xs| ReadmeDoc.Block.Items({ ordered: Bool.False, start: 1, tight: Bool.True, items: xs })

expect of([md_list([[mh(1, "a"), Md.Block.Quote([mp("q")])]]), Md.Block.Quote([Md.Block.Quote([md_list([[mp("x")]]), mh(2, "b")])])]) == full([items([[h(2, "readme-a"), ReadmeDoc.Block.Quote([p("q")])]]), ReadmeDoc.Block.Quote([ReadmeDoc.Block.Quote([items([[p("x")]]), h(3, "readme-b")])])])

deep_md : Md.Block, U64 -> Md.Block
deep_md = |b, n| if (n == 0) b else deep_md(md_list([[b]]), n - 1)

deep : ReadmeDoc.Block, U64 -> ReadmeDoc.Block
deep = |b, n| if (n == 0) b else deep(items([[b]]), n - 1)

# S-99: a list 8 deep stays 8 deep.
expect of([deep_md(mp("x"), 8)]) == full([deep(p("x"), 8)])

# ---- S-99: the budget. 48 KiB of text and 6,000 nodes. ----

max_text = 49_152

max_nodes = 6000

cut_to : List(ReadmeDoc.Block) -> ReadmeDoc.Doc
cut_to = |blocks| { blocks, cut: Bool.True, source }

# S-99: a text of 48 KiB fits, one byte more does not, and a paragraph is whole.
expect of([mp(big(max_text))]) == full([p(big(max_text))])
expect of([mp(big(max_text + 1))]) == cut_to([])

# S-99: the budget is for all blocks together, in bytes and not in characters.
expect of([mp(big(max_text - 1)), mp("y")]) == full([p(big(max_text - 1)), p("y")])
expect of([mp(big(max_text - 1)), mp("yz")]) == cut_to([p(big(max_text - 1))])
expect of([mp("\u(e9)".repeat(24_576))]) == full([p("\u(e9)".repeat(24_576))])
expect of([mp("\u(e9)".repeat(24_577))]) == cut_to([])

# S-99: at the end of the budget the tree stops: a later small block is not added.
expect of([mp(big(max_text + 1)), Md.Block.Rule, mp("y")]) == cut_to([])

# S-99: code is text of the budget, and a first code block over the budget gives no block.
expect of([Md.Block.Code({ info: "", text: big(max_text) })]) == full([ReadmeDoc.Block.Code({ lang: "", text: big(max_text) })])
expect of([Md.Block.Code({ info: "", text: big(max_text + 1) })]) == cut_to([])

# S-99: a heading is whole.
expect of([mp(big(max_text)), mh(1, "")]) == cut_to([p(big(max_text))])

# S-99: the URL of a link is text of the budget.
url_100 = "https://a.example/${"u".repeat(82)}"

expect of([Md.Block.Para([md_link(url_100, [mt(big(max_text - 100))])])]) == full([ReadmeDoc.Block.Para([link(url_100, [t(big(max_text - 100))])])])
expect of([Md.Block.Para([md_link(url_100, [mt(big(max_text - 99))])])]) == cut_to([])

# S-99: the alt text and the URL of an image are text of the budget.
image_of_alt : Str -> Md.Block
image_of_alt = |alt| Md.Block.Para([Md.Inline.Image({ src: url_100, title: "", alt })])

expect of([image_of_alt(big(max_text - 100))]) == full([ReadmeDoc.Block.Para([ReadmeDoc.Inline.Image({ src: url_100, alt: big(max_text - 100), width: "", height: "" })])])
expect of([image_of_alt(big(max_text - 99))]) == cut_to([])

rules : U64 -> List(Md.Block)
rules = |n| List.repeat(Md.Block.Rule, n)

# The count of blocks and `cut`.
size_of : ReadmeDoc.Doc -> (U64, Bool)
size_of = |d| (d.blocks.len(), d.cut)

# S-99: 6,000 nodes fit, one more does not.
expect size_of(of(rules(max_nodes))) == (max_nodes, Bool.False)
expect size_of(of(rules(max_nodes + 1))) == (max_nodes, Bool.True)

# S-99: each inline is one node, also the ones inside a style: 5,997 rules and a paragraph, an emphasis and a text.
styled = Md.Block.Para([Md.Inline.Emph([mt("a")])])

expect size_of(of(rules(5997).append(styled))) == (5998, Bool.False)
expect size_of(of(rules(5998).append(styled))) == (5998, Bool.True)
expect size_of(of([Md.Block.Para(List.repeat(Md.Inline.Hard, 5999))])) == (1, Bool.False)
expect size_of(of([Md.Block.Para(List.repeat(Md.Inline.Hard, 6000))])) == (0, Bool.True)

# S-99: a quote is one node, and it is cut between its blocks.
quote_len : ReadmeDoc.Doc -> Try(U64, [NoQuote])
quote_len = |d| match d.blocks {
	[Quote(kids)] => Ok(kids.len())
	_ => Err(NoQuote)
}

expect {
	d = of([Md.Block.Quote(rules(5999))])
	quote_len(d) == Ok(5999) and !d.cut
}

expect {
	d = of([Md.Block.Quote(rules(6000)), mp("after")])
	quote_len(d) == Ok(5999) and d.cut
}

# How many blocks come before the last one, and the items of the last one when it is a list.
list_at_end : ReadmeDoc.Doc -> Try((U64, U64), [NoList])
list_at_end = |d| match d.blocks.last() {
	Ok(Items(l)) => Ok((d.blocks.len() - 1, l.items.len()))
	_ => Err(NoList)
}

# S-99: a list is one node and each item is one. 1 list + 3 items of (item, paragraph, text) = 10 nodes.
three = md_list([[mp("a")], [mp("b")], [mp("c")]])

expect {
	d = of(rules(5990).append(three))
	list_at_end(d) == Ok((5990, 3)) and !d.cut
}

# S-99: a list stops between items.
expect {
	d = of(rules(5991).append(three).append(Md.Block.Rule))
	list_at_end(d) == Ok((5991, 2)) and d.cut
}

# S-99: the text budget also cuts a list between items, and nothing comes after it.
expect {
	x = big(20_000)
	of([md_list([[mp(x)], [mp(x)], [mp(x)]]), Md.Block.Rule]) == cut_to([items([[p(x)], [p(x)]])])
}

table_at_end : ReadmeDoc.Doc -> Try((U64, U64), [NoTable])
table_at_end = |d| match d.blocks.last() {
	Ok(Table(tb)) => Ok((d.blocks.len() - 1, tb.rows.len()))
	_ => Err(NoTable)
}

# S-99: a table, each row (also the head), each cell and each inline are one node: 4 for the head, 3 for each row.
table = Md.Block.Table({ aligns: [Plain], head: [[mt("h")]], rows: [[[mt("a")]], [[mt("b")]], [[mt("c")]]] })

expect {
	d = of(rules(5987).append(table))
	table_at_end(d) == Ok((5987, 3)) and !d.cut
}

# S-99: a table stops between rows.
expect {
	d = of(rules(5988).append(table).append(Md.Block.Rule))
	table_at_end(d) == Ok((5988, 2)) and d.cut
}

# S-99: the text budget also cuts a table between rows.
expect {
	x = big(20_000)
	of([Md.Block.Table({ aligns: [Plain], head: [[mt("h")]], rows: [[[mt(x)]], [[mt(x)]], [[mt(x)]]] }), Md.Block.Rule]) == cut_to([ReadmeDoc.Block.Table({ aligns: [Plain], head: [[t("h")]], rows: [[[t(x)]], [[t(x)]]] })])
}

# S-99, S-100, Q-325-20: the label of a code block counts as text: the first word of `info`, not the rest of it.
labelled : U64 -> Md.Block
labelled = |n| Md.Block.Code({ info: "roc ${big(200)}", text: big(n) })

expect of([labelled(max_text - 3)]) == full([ReadmeDoc.Block.Code({ lang: "roc", text: big(max_text - 3) })])
expect of([labelled(max_text - 2)]) == cut_to([])

# S-99, S-97, Q-325-20: the id of a heading, with `readme-`, counts as text.
long_id = "i".repeat(20)

titled : U64 -> Md.Block
titled = |n| Md.Block.Heading({ level: 1, id: long_id, content: [mt(big(n))] })

titled_doc : U64 -> ReadmeDoc.Block
titled_doc = |n| ReadmeDoc.Block.Heading({ level: 2, id: "readme-${long_id}", content: [t(big(n))] })

# `readme-` and the id are 27 bytes: with a text of 48 KiB less 27 it fits, and one byte more does not.
expect of([titled(max_text - 27)]) == full([titled_doc(max_text - 27)])
expect of([titled(max_text - 26)]) == cut_to([])

# S-96, Q-325-19: an image that is not shown and has no alt text gives nothing, so the texts around it are one text.
no_alt : Str -> Md.Inline
no_alt = |src| Md.Inline.Image({ src, title: "", alt: "" })

expect ["http://a.example/x.png", "data:image/png;base64,AAAA", "javascript:x"].all(|src| of([Md.Block.Para([mt("a"), no_alt(src), mt("c")])]) == full([p("ac")]))

# ---- 4.1: the data through JSON ----

nest_inline : ReadmeDoc.Inline, U64 -> ReadmeDoc.Inline
nest_inline = |i, n|
	if n == 0 {
		i
	} else {
		ReadmeDoc.Inline.Emph([ReadmeDoc.Inline.Strong([ReadmeDoc.Inline.Link({ href: "https://a.example/?a=1&b=2", content: [nest_inline(i, n - 1)] })])])
	}

every_inline : List(ReadmeDoc.Inline)
every_inline = [t("a \"b\" </script> \u(e9)"), ReadmeDoc.Inline.Code("c\n"), ReadmeDoc.Inline.Break, ReadmeDoc.Inline.Image({ src: "https://a.example/i.png", alt: "A", width: "10", height: "" })].map(|i| nest_inline(i, 3))

every_block : List(ReadmeDoc.Block)
every_block = [
	ReadmeDoc.Block.Para(every_inline),
	ReadmeDoc.Block.Heading({ level: 6, id: "readme-a", content: every_inline }),
	ReadmeDoc.Block.Rule,
	ReadmeDoc.Block.Code({ lang: "roc", text: "x\n  y" }),
	ReadmeDoc.Block.Table({ aligns: [Plain, Left, Center, Right], head: [every_inline, [], [], []], rows: [[every_inline, [], [], []], []] }),
]

nest_block : List(ReadmeDoc.Block), U64 -> List(ReadmeDoc.Block)
nest_block = |bs, n|
	if n == 0 {
		bs
	} else {
		nest_block([ReadmeDoc.Block.Quote([ReadmeDoc.Block.Items({ ordered: Bool.True, start: 7, tight: Bool.False, items: [bs, []] })])], n - 1)
	}

# 4.1: each kind, nested 3 deep, is equal after JSON. Green with the types alone.
expect {
	d : ReadmeDoc.Doc
	d = { blocks: every_block.concat(nest_block(every_block, 3)), cut: Bool.True, source }
	back : Try(ReadmeDoc.Doc, _)
	back = Json.parse(Json.to_str(d))
	back == Ok(d)
}

# 4.1, S-92: the answer with its tag goes through JSON in the flags of the page. Green with the types alone.
expect [Shown(full(every_block)), Absent, TooBig, Failed, Loading].all(
	|r| {
		answer : Api.Readme
		answer = r
		back : Try(Api.Readme, _)
		back = Json.parse(Json.to_str(answer))
		back == Ok(answer)
	},
)

# ---- slice 342 (`docs/slices/341-342-readme-after-page.md`): the README after the page ----

# S-122: the browser asks at once, then after 0.5, 1, 2, 4, 8, 15, 15 and 15 s.
expect Load.waits.keep_if(|ms| ms != 0) == [500, 1_000, 2_000, 4_000, 8_000, 15_000, 15_000, 15_000]

# S-122: the waits are 60 s or more, so that a parse that died ends as "too large".
expect Load.waits.fold(0, |sum, ms| sum + ms) >= 60_000

# S-118: the value of the page wins over the answer of the route, if it is not `Loading`.
expect [Shown(a_doc), Absent, TooBig].all(
	|page| [Idle, Loading, Ready(Failed), Ready(Absent), Failed(Broken)].all(|answer| Load.shown_readme(page, answer) == page),
)

# S-118, S-122: a page with `Loading` takes the answer of the route.
expect [Shown(a_doc), Absent, TooBig, Failed, Loading].all(|r| Load.shown_readme(Loading, Ready(r)) == r)

# S-122: with no answer yet, the page stays `Loading`.
expect [Idle, Loading].all(|answer| Load.shown_readme(Loading, answer) == Loading)

# S-122: the last request failed, so the reading is over. The page says so.
expect [Offline, Broken, Absent].all(|problem| Load.shown_readme(Loading, Failed(problem)) == Failed)
