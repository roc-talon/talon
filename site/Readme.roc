## The README of a package: the source URL, the guard, the URL rules and the tree (slice 325, S-92 to S-99).
## Pure, Worker only: no module that `app.roc` reaches imports this one.
import md.Md
import lib.Paths
import Api
import ReadmeDoc
import ReadmeHtml

Readme :: [].{

	## `prefixed`: the package has a file prefix (S-101).
	Ctx : { owner : Str, repo : Str, tag : Str, prefixed : Bool }

	## The options of `Md.parse` (S-94).
	opts : Md.Opts
	opts = { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 }

	## The last part of the cache key (S-92). A change of a rule S-93 to S-99 or of `ReadmeDoc` needs a new one.
	rules_version : Str
	rules_version = "1"

	## S-93: the limits of the guard. `max_bytes` is also the limit of the GET.
	max_bytes : U64
	max_bytes = 128 * 1024

	## S-93, 4.3: the limits of `measure`.
	limits : { work : U64, depth : U64, cells : U64 }
	limits = { work: 50_000_000, depth: 100, cells: 100_000 }

	## S-99: the budget.
	budget : { text : U64, nodes : U64 }
	budget = { text: 48 * 1024, nodes: 6000 }

	## S-92: base, owner, repo, tag.
	source_url : Str, Str, Str, Str -> Str
	source_url = |base, owner, repo, tag| "${base.drop_suffix("/")}/${place(owner, repo, tag)}/README.md"

	## S-92: the tag of a release asset URL.
	tag_of : Str -> Try(Str, [NoTag])
	tag_of = |asset_url| {
		if !asset_url.starts_with("https://github.com/") {
			return Err(NoTag)
		}
		found = asset_url.split_first("/releases/download/").map_err(|_| NoTag)?
		file = found.after.split_last("/").map_err(|_| NoTag)?
		tag = Paths.decode(file.before).map_err(|_| NoTag)?
		if (tag == "") Err(NoTag) else Ok(tag)
	}

	## S-92: site, owner, repo, tag.
	cache_key : Str, Str, Str, Str -> Str
	cache_key = |site, owner, repo, tag| "${site}/_readme/${place(owner, repo, tag)}/${Readme.rules_version}"

	## S-92: the seconds in the cache.
	keep_for : Api.Readme -> Try(U64, [NoKeep])
	keep_for = |readme|
		match readme {
			Shown(_) | Absent | TooBig => Ok(86_400)
			Failed | Loading => Err(NoKeep)
		}

	## 4.6: the value in the Cache API. `Started` has the time in ms: a parse began and is not complete.
	Kept : [Done(Api.Readme), Started(U64)]

	## 4.6: the seconds that a marker (`Started`) stays in the cache. After them a view tries again.
	marker_seconds : U64
	marker_seconds = 600

	## 4.6: the second value is the time now, in ms. A request has at most 30 s of CPU time, so a parse that is not complete after 60 s died.
	seen : Readme.Kept, U64 -> [Show(Api.Readme), Wait]
	seen = |kept, now|
		match kept {
			Done(readme) => Show(readme)
			Started(at) => if (now >= at + 60_000) Show(TooBig) else Wait
		}

	## S-93: status and body of the GET. `Parse`: the text for `Md.parse`.
	outcome : U16, List(U8) -> [Parse(Str), Absent, TooBig, Failed]
	outcome = |status, body|
		if status == 404 {
			Absent
		} else if status != 200 {
			Failed
		} else if body.len() > Readme.max_bytes {
			TooBig
		} else {
			match Str.from_utf8(body) {
				Ok(text) => if (Readme.fits(text)) Parse(text) else TooBig
				Err(_) => Failed
			}
		}

	## S-93: the guard before the parse. `Md.parse` 0.0.7 needs quadratic time for many texts, and it is recursive.
	fits : Str -> Bool
	fits = |text|
		text.count_utf8_bytes() <= Readme.max_bytes and {
			m = Readme.measure(text)
			m.work <= Readme.limits.work and m.depth <= Readme.limits.depth and m.cells <= Readme.limits.cells
		}

	## S-93, 4.3: an upper bound of the work of `Md.parse` and `of_blocks`, in one pass over the bytes. Each count is at least what the parser counts.
	## One unit of work is about 10 ns of the native probe. The weights are measured with Boink 0.0.7 and nightly 12-16 (`research/slice-325/guard/`):
	## after an upgrade of one of them, run `cal.mjs` and `worst.mjs` there again.
	measure : Str -> { work : U64, depth : U64, cells : U64 }
	measure = |text| {
		bytes = text.to_utf8()
		var $work = 0
		var $cells = 0
		var $lines = 1
		var $starts = 0
		var $deepest = 0
		# In the file: `<`, `&`, `|`.
		var $angles = 0
		var $amps = 0
		var $pipes = 0
		var $run = no_run
		# In the line: only white space until now, the last byte of it is a carriage return, still in the container markers, the byte before, half the columns of white space and the markers.
		var $blank = Bool.True
		var $cr = Bool.False
		var $prefix = Bool.True
		var $before = 0
		var $half = 0
		var $bars = 0
		# The byte before is a backslash.
		var $slash = Bool.False
		for c in bytes {
			if $prefix {
				if c == ' ' {
					$half = $half + if (ends_marker($before)) 3 else 1
				} else if c == '\t' {
					$half = $half + if (ends_marker($before)) 6 else 4
				} else if c == '>' {
					$half = $half + 2
				} else if c == '\n' or c == '\r' {
					$half = $half + if (ends_marker($before)) 2 else 0
				} else if !(ends_marker(c) or digit(c)) {
					$prefix = Bool.False
					if c == '[' {
						$run = { ..$run, def: Bool.True }
					}
				} else if ends_marker($before) {
					# Two marker bytes with no space between them: no container starts here.
					$prefix = Bool.False
				}
				$deepest = $deepest.max($half)
				$before = c
			}
			if c == '\n' {
				$lines = $lines + 1
				if $blank {
					$work = $work + work_of_run($run)
					$cells = $cells + $run.lines * ($run.bars + 1)
					$run = no_run
				} else {
					$run = { ..$run, lines: $run.lines + 1, bytes: $run.bytes + 1, tokens: $run.tokens + 1, bars: $run.bars.max($bars) }
				}
				$blank = Bool.True
				$cr = Bool.False
				$prefix = Bool.True
				$before = 0
				$half = 0
				$bars = 0
			} else {
				if $blank {
					if $cr {
						$blank = Bool.False
					} else if c == '\r' {
						$cr = Bool.True
					} else if c != ' ' and c != '\t' {
						$blank = Bool.False
						if starts_block(c) {
							$starts = $starts + 1
						}
					}
				}
				if c == '|' {
					$pipes = $pipes + 1
					$bars = $bars + 1
					$run = { ..$run, bytes: $run.bytes + 1 }
				} else if c == '[' {
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, open: $run.open.min($run.bytes) }
				} else if c == ']' {
					# The text back to its `[`, at the most back to the first one of the run.
					label = if ($run.open < $run.bytes) $run.bytes - $run.open else 0
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + 1, labels: $run.labels + label }
				} else if c == '<' {
					$angles = $angles + 1
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + 3 }
				} else if c == '`' {
					escaped = if ($slash) 1 else 0
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, scans: $run.scans + escaped, ticks: $run.ticks + 1 }
				} else if c == '&' {
					$amps = $amps + 1
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1, amps: $run.amps + 1 }
				} else if c == '*' or c == '_' or c == '!' or c == '\\' {
					$run = { ..$run, bytes: $run.bytes + 1, tokens: $run.tokens + 1 }
				} else {
					$run = { ..$run, bytes: $run.bytes + 1 }
				}
			}
			$slash = c == '\\'
		}
		$run = { ..$run, lines: $run.lines + 1, bars: $run.bars.max($bars) }
		cells = $cells + $run.lines * ($run.bars + 1)
		file = 6 * $lines * $lines + 22 * $starts * $starts + $angles * $angles // 2 + 1600 * $amps + 500 * $pipes + 50 * cells + 130 * bytes.len()
		{ work: $work + work_of_run($run) + file, depth: $deepest // 2, cells }
	}

	## S-95.
	link : Readme.Ctx, Str -> Try(Str, [NoLink])
	link = |ctx, dest| {
		low = dest.with_ascii_lowercased()
		if !printable(dest) or dest == "#" {
			Err(NoLink)
		} else if low.starts_with("https://") or low.starts_with("http://") or low.starts_with("mailto:") {
			Ok(dest)
		} else if dest.starts_with("#") {
			Ok("#readme-${dest.drop_prefix("#")}")
		} else {
			relative(dest).map_ok(|path| "${blob(ctx)}/${path}")
		}
	}

	## S-96: ctx, src, alt. The inlines that stand for the image: the image (with no size), a link with the alt text, or the alt text.
	image : Readme.Ctx, Str, Str -> List(ReadmeDoc.Inline)
	image = |ctx, src, alt|
		match image_url(ctx, src) {
			Ok(url) => [ReadmeDoc.Inline.Image({ src: url, alt, width: "", height: "" })]
			Err(_) => {
				# Q-325-19: no alt text gives nothing.
				text = if (alt == "") [] else [ReadmeDoc.Inline.Text(alt)]
				match Readme.link(ctx, src) {
					Ok(href) => wrap(Linked(href), text)
					Err(_) => text
				}
			}
		}

	## S-94 to S-99.
	of_blocks : List(Md.Block), Readme.Ctx -> ReadmeDoc.Doc
	of_blocks = |blocks, ctx| {
		r = blocks_of(ctx, blocks, { text: Readme.budget.text, nodes: Readme.budget.nodes, cut: Bool.False })
		{ blocks: r.out, cut: r.left.cut, prefixed: ctx.prefixed, source: "${blob(ctx)}/README.md" }
	}

	## S-94 to S-99: the answer for a text that passed the guard.
	parsed : Str, Readme.Ctx -> Api.Readme
	parsed = |text, ctx| Shown(Readme.of_blocks(Md.parse(text, Readme.opts), ctx))

	## S-101: the packages of one repository with one tag have one cache entry (S-92), so `prefixed` is the one of the package that is asked for.
	for_package : Api.Readme, Bool -> Api.Readme
	for_package = |readme, prefixed|
		match readme {
			Shown(doc) => Shown({ ..doc, prefixed })
			other => other
		}
}

# ---- S-93: the guard ----

## A run: the lines between two blank lines. A paragraph and a table of the parser are always inside one run.
## `tokens`: the bytes that can make a token of the inline parser. `scans`: the bytes from which it can read to the end of the paragraph, with their weights.
## `labels`: the sum of the lengths of the texts that a `]` can close. `open`: the place of the first `[`. `ticks`: a run of backticks reads to the end
## only when no later run has its length, so with n backticks there are at most sqrt(2 n) such runs, and one more for each escaped backtick.
## `def`: a line starts with `[`, so the parser can read link definitions again at each line.
Run : { lines : U64, bytes : U64, tokens : U64, scans : U64, amps : U64, bars : U64, ticks : U64, labels : U64, open : U64, def : Bool }

no_run : Run
no_run = { lines: 0, bytes: 0, tokens: 0, scans: 0, amps: 0, bars: 0, ticks: 0, labels: 0, open: U64.highest, def: Bool.False }

work_of_run : Run -> U64
work_of_run = |r| 5 * r.tokens * r.tokens + (r.scans + r.ticks.min(80)) * r.bytes + 20 * r.labels + if (r.def) 12 * r.lines * (r.bytes + 300 * r.amps) else 0

starts_block : U8 -> Bool
starts_block = |c| c == '-' or c == '+' or c == '*' or c == '#' or c == '>' or c == '|' or c == '_' or c == '=' or digit(c)

## The last byte of a list marker.
ends_marker : U8 -> Bool
ends_marker = |c| c == '-' or c == '+' or c == '*' or c == '.' or c == ')'

digit : U8 -> Bool
digit = |c| c >= '0' and c <= '9'

# ---- S-95, S-96: the URLs ----

## `<owner>/<repo>/<tag>`, percent-encoded. `/` in a tag stays (Q-325-17).
place : Str, Str, Str -> Str
place = |owner, repo, tag| "${Paths.encode(owner)}/${Paths.encode(repo)}/${Str.join_with(tag.split_on("/").map(Paths.encode), "/")}"

blob : Readme.Ctx -> Str
blob = |ctx| "https://github.com/${Paths.encode(ctx.owner)}/${Paths.encode(ctx.repo)}/blob/${Str.join_with(ctx.tag.split_on("/").map(Paths.encode), "/")}"

## 1 to 2,000 bytes with no space, no control character and no backslash (a browser reads it as `/`).
printable : Str -> Bool
printable = |s| s != "" and s.count_utf8_bytes() <= 2000 and s.to_utf8().all(|c| c > 32 and c != 127 and c != '\\')

## The path of a URL, and its query and fragment.
split_path : Str -> { path : Str, rest : Str }
split_path = |url| {
	bytes = url.to_utf8()
	end = bytes.find_first_index(|c| c == '?' or c == '#') ?? bytes.len()
	{ path: Str.from_utf8_lossy(bytes.take_first(end)), rest: Str.from_utf8_lossy(bytes.drop_first(end)) }
}

## A path from the root of the repository, with `.` and `..` resolved and never above the root. A scheme or `//host`: no link.
relative : Str -> Try(Str, [NoLink])
relative = |url| {
	{ path, rest } = split_path(url)
	segments = path.split_on("/")
	if url.starts_with("//") or (segments.first() ?? "").contains(":") {
		return Err(NoLink)
	}
	var $out = []
	for segment in segments {
		match segment.with_ascii_lowercased().replace_each("%2e", ".") {
			"" | "." => {}
			".." => {
				$out = $out.drop_last(1)
			}
			_ => {
				$out = $out.append(segment)
			}
		}
	}
	Ok("${Str.join_with($out, "/")}${rest}")
}

raw_host : Str
raw_host = "https://raw.githubusercontent.com"

image_url : Readme.Ctx, Str -> Try(Str, [NoImage])
image_url = |ctx, src|
	if !printable(src) or src.starts_with("#") {
		Err(NoImage)
	} else if src.with_ascii_lowercased().starts_with("https://") {
		Ok(github_raw(src) ?? src)
	} else {
		relative(src).map_ok(|path| "${raw_host}/${place(ctx.owner, ctx.repo, ctx.tag)}/${path}").map_err(|_| NoImage)
	}

## The raw form of `https://github.com/<o>/<r>/raw/<ref>/<path>` and of `.../blob/<ref>/<path>?raw=true`.
github_raw : Str -> Try(Str, [Other])
github_raw = |url| {
	{ path, rest } = split_path(url)
	match path.split_on("/") {
		[_, "", host, owner, repo, kind, .. as file] if host.with_ascii_lowercased() == "github.com" and file.len() >= 2 => {
			raw = "${raw_host}/${owner}/${repo}/${Str.join_with(file, "/")}"
			if kind == "raw" {
				Ok("${raw}${rest}")
			} else if kind == "blob" and rest == "?raw=true" {
				Ok(raw)
			} else {
				Err(Other)
			}
		}
		_ => Err(Other)
	}
}

# ---- S-99: the blocks and the budget ----

## What is left of the budget. `cut`: something did not fit, so the tree stops.
Left : { text : U64, nodes : U64, cut : Bool }

Cost : { text : U64, nodes : U64 }

Part : { out : List(ReadmeDoc.Block), left : Left }

spend : Left, Cost -> Left
spend = |l, c| if (l.cut or c.text > l.text or c.nodes > l.nodes) { ..l, cut: Bool.True } else { text: l.text - c.text, nodes: l.nodes - c.nodes, cut: Bool.False }

one_node : Cost
one_node = { text: 0, nodes: 1 }

## The blocks in order, until the budget ends.
blocks_of : Readme.Ctx, List(Md.Block), Left -> Part
blocks_of = |ctx, blocks, left0| {
	var $out = []
	var $left = left0
	for b in blocks {
		if $left.cut {
			break
		}
		r = block(ctx, b, $left)
		$out = $out.concat(r.out)
		$left = r.left
	}
	{ out: $out, left: $left }
}

## A block that is in the tree as a whole or not at all.
whole : ReadmeDoc.Block, Cost, Left -> Part
whole = |b, c, left| {
	l = spend(left, { ..c, nodes: c.nodes + 1 })
	{ out: if (l.cut) [] else [b], left: l }
}

para : List(ReadmeDoc.Inline), Left -> Part
para = |xs, left| if (xs.is_empty()) { out: [], left } else whole(ReadmeDoc.Block.Para(xs), cost(xs), left)

## S-97: one level down. The id is text of the budget (Q-325-20).
heading : U8, Str, List(ReadmeDoc.Inline), Left -> Part
heading = |level, id, content, left| {
	c = cost(content)
	whole(ReadmeDoc.Block.Heading({ level: if (level >= 5) 6 else level + 1, id, content }), { ..c, text: c.text + id.count_utf8_bytes() }, left)
}

block : Readme.Ctx, Md.Block, Left -> Part
block = |ctx, b, left|
	match b {
		Para(xs) => para(inlines(ctx, off, xs), left)
		Heading(h) => heading(h.level, if (h.id == "") "" else "readme-${h.id}", inlines(ctx, off, h.content), left)
		Rule => whole(ReadmeDoc.Block.Rule, { text: 0, nodes: 0 }, left)
		Code(c) => {
			lang = first_word(c.info)
			whole(ReadmeDoc.Block.Code({ lang, text: no_cr(c.text) }), { text: lang.count_utf8_bytes() + c.text.count_utf8_bytes(), nodes: 0 }, left)
		}
		Html(html) => html_block(ctx, html, left)
		Quote(kids) => {
			r = blocks_of(ctx, kids, spend(left, one_node))
			{ out: if (r.left.cut and r.out.is_empty()) [] else [ReadmeDoc.Block.Quote(r.out)], left: r.left }
		}
		List(l) => {
			var $items = []
			var $left = spend(left, one_node)
			for item in l.items {
				if $left.cut {
					break
				}
				r = blocks_of(ctx, item, spend($left, one_node))
				$left = r.left
				if !$left.cut {
					$items = $items.append(r.out)
				}
			}
			{ out: if ($left.cut and $items.is_empty()) [] else [ReadmeDoc.Block.Items({ ordered: l.ordered, start: l.start, tight: l.tight, items: $items })], left: $left }
		}
		Table(t) => {
			row = |cells| cells.map(|c| inlines(ctx, off, c))
			head = row(t.head)
			var $left = spend(spend(left, one_node), row_cost(head))
			if $left.cut {
				return { out: [], left: $left }
			}
			var $rows = []
			for r in t.rows {
				if $left.cut {
					break
				}
				cells = row(r)
				$left = spend($left, row_cost(cells))
				if !$left.cut {
					$rows = $rows.append(cells)
				}
			}
			{ out: [ReadmeDoc.Block.Table({ aligns: t.aligns, head, rows: $rows })], left: $left }
		}
	}

row_cost : List(List(ReadmeDoc.Inline)) -> Cost
row_cost = |cells|
	cells.fold(
		one_node,
		|sum, cell| {
			c = cost(cell)
			{ text: sum.text + c.text, nodes: sum.nodes + c.nodes + 1 }
		},
	)

cost : List(ReadmeDoc.Inline) -> Cost
cost = |xs|
	xs.fold(
		{ text: 0, nodes: 0 },
		|sum, x| {
			c = match x {
				Text(s) | Code(s) => { text: s.count_utf8_bytes(), nodes: 0 }
				Break => { text: 0, nodes: 0 }
				Emph(ys) | Strong(ys) => cost(ys)
				Link(l) => {
					inner = cost(l.content)
					{ ..inner, text: inner.text + l.href.count_utf8_bytes() }
				}
				Image(m) => { text: m.src.count_utf8_bytes() + m.alt.count_utf8_bytes(), nodes: 0 }
			}
			{ text: sum.text + c.text, nodes: sum.nodes + c.nodes + 1 }
		},
	)

first_word : Str -> Str
first_word = |s| {
	bytes = s.trim_start().to_utf8()
	Str.from_utf8_lossy(bytes.keep_until(ReadmeHtml.space))
}

# ---- S-98: an HTML block ----

## Its headings, and one paragraph for each part between them.
html_block : Readme.Ctx, Str, Left -> Part
html_block = |ctx, html, left0| {
	var $parts = []
	var $toks = []
	# 0: not in a heading.
	var $level = 0
	for tok in ReadmeHtml.tokens(html) {
		(level, close) = match tok {
			Tag(g) => (ReadmeHtml.heading_level(g.name), g.close)
			Text(_) => (0, Bool.False)
		}
		if level == 0 or (close and $level == 0) {
			$toks = $toks.append(tok)
		} else {
			$parts = $parts.append({ level: $level, toks: $toks })
			$toks = []
			$level = if (close) 0 else level
		}
	}
	$parts = $parts.append({ level: $level, toks: $toks })
	var $out = []
	var $left = left0
	for part in $parts {
		xs = trim_end(squeeze(merge(run(ctx, off, part.toks.map(item_of), 0, []).out), Bool.True).out)
		if !$left.cut and !xs.is_empty() {
			r = if (part.level == 0) para(xs, $left) else heading(part.level, "", xs, $left)
			$out = $out.concat(r.out)
			$left = r.left
		}
	}
	{ out: $out, left: $left }
}

## Q-325-18: each run of white space is one space. `after_space`: the text before ends with a space, or there is none.
squeeze : List(ReadmeDoc.Inline), Bool -> { out : List(ReadmeDoc.Inline), after_space : Bool }
squeeze = |xs, after_space| {
	var $out = []
	var $space = after_space
	for x in xs {
		match x {
			Text(s) | Code(s) => {
				var $bytes = []
				for c in s.to_utf8() {
					if !ReadmeHtml.space(c) {
						$bytes = $bytes.append(c)
						$space = Bool.False
					} else if !$space {
						$bytes = $bytes.append(' ')
						$space = Bool.True
					}
				}
				text = Str.from_utf8_lossy($bytes)
				$out = if (text == "") $out else $out.append(with_text(x, text))
			}
			Emph(ys) => {
				r = squeeze(ys, $space)
				$out = $out.concat(wrap(Emphasis, r.out))
				$space = r.after_space
			}
			Strong(ys) => {
				r = squeeze(ys, $space)
				$out = $out.concat(wrap(Bold, r.out))
				$space = r.after_space
			}
			Link(l) => {
				r = squeeze(l.content, $space)
				$out = $out.concat(wrap(Linked(l.href), r.out))
				$space = r.after_space
			}
			Break | Image(_) => {
				$out = $out.append(x)
				$space = Bool.False
			}
		}
	}
	{ out: merge($out), after_space: $space }
}

with_text : ReadmeDoc.Inline, Str -> ReadmeDoc.Inline
with_text = |x, text|
	match x {
		Code(_) => ReadmeDoc.Inline.Code(text)
		_ => ReadmeDoc.Inline.Text(text)
	}

## Without the space at the end, also inside a style. An element that is then empty goes too.
trim_end : List(ReadmeDoc.Inline) -> List(ReadmeDoc.Inline)
trim_end = |xs| {
	before = xs.drop_last(1)
	last = match xs.last() {
		Ok(Text(s)) => wrap(Plain, if (s == " ") [] else [ReadmeDoc.Inline.Text(s.drop_suffix(" "))])
		Ok(Code(s)) => wrap(Plain, if (s == " ") [] else [ReadmeDoc.Inline.Code(s.drop_suffix(" "))])
		Ok(Emph(ys)) => wrap(Emphasis, trim_end(ys))
		Ok(Strong(ys)) => wrap(Bold, trim_end(ys))
		Ok(Link(l)) => wrap(Linked(l.href), trim_end(l.content))
		Ok(x) => [x]
		Err(_) => return []
	}
	if (last.is_empty()) trim_end(before) else before.concat(last)
}

# ---- S-94, S-98: the inlines ----

## The styles that are on: a style inside itself adds no element.
On : { strong : Bool, em : Bool, code : Bool, link : Bool }

off : On
off = { strong: Bool.False, em: Bool.False, code: Bool.False, link: Bool.False }

Style : [Bold, Emphasis, Mono, Linked(Str), Plain]

## The element of a style around its content. No content: no element.
wrap : Style, List(ReadmeDoc.Inline) -> List(ReadmeDoc.Inline)
wrap = |style, xs|
	if xs.is_empty() {
		[]
	} else {
		match style {
			Bold => [ReadmeDoc.Inline.Strong(xs)]
			Emphasis => [ReadmeDoc.Inline.Emph(xs)]
			Linked(href) => [ReadmeDoc.Inline.Link({ href, content: xs })]
			Mono => {
				text = plain(xs)
				if (text == "") [] else [ReadmeDoc.Inline.Code(text)]
			}
			Plain => xs
		}
	}

## `<code>` holds text only.
plain : List(ReadmeDoc.Inline) -> Str
plain = |xs|
	Str.join_with(
		xs.map(
			|x|
				match x {
					Text(s) | Code(s) => s
					Break => " "
					Emph(ys) | Strong(ys) => plain(ys)
					Link(l) => plain(l.content)
					Image(m) => m.alt
				},
		),
		"",
	)

## A Markdown inline, or a token of raw HTML: one pass reads both, because an HTML pair can be around Markdown.
Item : [Chars(Str), Mark(Md.Inline), Open({ name : Str, attrs : List((Str, Str)) }), Close(Str)]

item_of : ReadmeHtml.Tok -> Item
item_of = |tok|
	match tok {
		Text(s) => Chars(s)
		Tag(g) => if (g.close) Close(g.name) else Open({ name: g.name, attrs: g.attrs })
	}

inlines : Readme.Ctx, On, List(Md.Inline) -> List(ReadmeDoc.Inline)
inlines = |ctx, on, xs| {
	items = xs.join_map(
		|x|
			match x {
				Html(html) => ReadmeHtml.tokens(html).map(item_of)
				other => [Mark(other)]
			},
	)
	merge(run(ctx, on, items, 0, []).out)
}

## More open HTML pairs than this inside each other: the next one has no effect, so the recursion has a limit.
max_open : U64
max_open = 16

## The items from `start` to the close tag of one of the pairs `open`, or to the end. `closed` is the name of that tag, "" for the end.
run : Readme.Ctx, On, List(Item), U64, List(Str) -> { out : List(ReadmeDoc.Inline), next : U64, closed : Str }
run = |ctx, on, items, start, open| {
	var $out = []
	var $i = start
	while $i < items.len() {
		item = items.get($i) ?? Chars("")
		$i = $i + 1
		match item {
			Chars(s) => {
				$out = $out.append(ReadmeDoc.Inline.Text(s))
			}
			Mark(x) => {
				$out = $out.concat(inline(ctx, on, x))
			}
			Close(name) => {
				if open.contains(name) {
					return { out: $out, next: $i, closed: name }
				}
			}
			Open(g) => {
				attr = |name| ReadmeHtml.attr(g.attrs, name)
				if g.name == "br" {
					$out = $out.append(ReadmeDoc.Inline.Break)
				} else if g.name == "img" {
					$out = $out.concat(picture(ctx, on, { src: attr("src"), alt: attr("alt"), width: ReadmeHtml.size(attr("width")), height: ReadmeHtml.size(attr("height")) }))
				} else if open.len() < max_open {
					match pair(ctx, on, g.name, attr("href")) {
						Ok(p) => {
							r = run(ctx, p.on, items, $i, open.append(g.name))
							$out = $out.concat(wrap(p.style, merge(r.out)))
							$i = r.next
							# A close tag of a pair around this one closes this one too.
							if r.closed != g.name and r.closed != "" {
								return { out: $out, next: $i, closed: r.closed }
							}
						}
						Err(_) => {}
					}
				}
			}
		}
	}
	{ out: $out, next: $i, closed: "" }
}

## The style of an HTML pair. `Plain`: the pair adds no element (the same style is on, or the link is refused), but its close tag belongs to it.
pair : Readme.Ctx, On, Str, Str -> Try({ style : Style, on : On }, [NoPair])
pair = |ctx, on, name, href|
	match name {
		"strong" | "b" => Ok({ style: if (on.strong) Plain else Bold, on: { ..on, strong: Bool.True } })
		"em" | "i" => Ok({ style: if (on.em) Plain else Emphasis, on: { ..on, em: Bool.True } })
		"code" => Ok({ style: if (on.code) Plain else Mono, on: { ..on, code: Bool.True } })
		"a" => Ok(linked(ctx, on, href))
		_ => Err(NoPair)
	}

## S-94, F12: a link inside a link gives only its content. S-95: a refused address too.
linked : Readme.Ctx, On, Str -> { style : Style, on : On }
linked = |ctx, on, dest|
	match Readme.link(ctx, dest) {
		Ok(href) if !on.link => { style: Linked(href), on: { ..on, link: Bool.True } }
		_ => { style: Plain, on }
	}

inline : Readme.Ctx, On, Md.Inline -> List(ReadmeDoc.Inline)
inline = |ctx, on, x|
	match x {
		Text(s) => [ReadmeDoc.Inline.Text(s)]
		Code(s) => [ReadmeDoc.Inline.Code(no_cr(s))]
		Soft => [ReadmeDoc.Inline.Text(" ")]
		Hard => [ReadmeDoc.Inline.Break]
		Emph(ys) => wrap(if (on.em) Plain else Emphasis, inlines(ctx, { ..on, em: Bool.True }, ys))
		Strong(ys) => wrap(if (on.strong) Plain else Bold, inlines(ctx, { ..on, strong: Bool.True }, ys))
		Link(l) => {
			p = linked(ctx, on, l.dest)
			wrap(p.style, inlines(ctx, p.on, l.content))
		}
		Image(m) => picture(ctx, on, { src: m.src, alt: m.alt, width: "", height: "" })
		Html(_) => []
	}

picture : Readme.Ctx, On, { src : Str, alt : Str, width : Str, height : Str } -> List(ReadmeDoc.Inline)
picture = |ctx, on, m|
	match Readme.image(ctx, m.src, no_cr(m.alt)) {
		[Image(shown)] => [ReadmeDoc.Inline.Image({ ..shown, width: m.width, height: m.height })]
		[Link(l)] if on.link => l.content
		other => other
	}

## Adjacent texts are one text, and an empty text is left out, so the browser and the view have the same text nodes.
merge : List(ReadmeDoc.Inline) -> List(ReadmeDoc.Inline)
merge = |xs| {
	var $out = []
	var $texts = []
	for x in xs {
		match x {
			Text(s) => {
				$texts = $texts.append(s)
			}
			other => {
				$out = $out.concat(text_of($texts)).append(other)
				$texts = []
			}
		}
	}
	$out.concat(text_of($texts))
}

text_of : List(Str) -> List(ReadmeDoc.Inline)
text_of = |texts| {
	text = no_cr(Str.join_with(texts, ""))
	if (text == "") [] else [ReadmeDoc.Inline.Text(text)]
}

## The HTML parser reads a carriage return as a line end, and the browser then has another text than the data (F12).
no_cr : Str -> Str
no_cr = |s| s.replace_each("\u(d)", " ")

expect Readme.for_package(Shown({ blocks: [], cut: Bool.False, prefixed: Bool.False, source: "" }), Bool.True) == Shown({ blocks: [], cut: Bool.False, prefixed: Bool.True, source: "" })
expect Readme.parsed("a\n", { owner: "o", repo: "r", tag: "1", prefixed: Bool.True }) == Shown({ blocks: [ReadmeDoc.Block.Para([ReadmeDoc.Inline.Text("a")])], cut: Bool.False, prefixed: Bool.True, source: "https://github.com/o/r/blob/1/README.md" })

# S-93: a carriage return that is not directly before the line end is no white space for the parser, so the line does not end the run (3 lines x 1 cell). After the spaces it does (2 runs of 1 line).
expect Readme.measure("a\n\r \nb").cells == 3 and Readme.measure("a\n \r\nb").cells == 2

# S-98: a pair with a style that is already on keeps its own close tag.
expect Readme.of_blocks([Md.Block.Html("<b>a<strong>b</strong>c</b>d")], { owner: "o", repo: "r", tag: "1", prefixed: Bool.False }).blocks == [ReadmeDoc.Block.Para([ReadmeDoc.Inline.Strong([ReadmeDoc.Inline.Text("abc")]), ReadmeDoc.Inline.Text("d")])]
