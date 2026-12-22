## Prototype (slice 325 v3): `Md.Block` to `ReadmeDoc.Block`: the URL rules, the HTML allow-list, the budget. Pure, Worker only.
import md.Md
import Html0
import ReadmeDoc

Readme :: [].{

	Ctx : { owner : Str, repo : Str, tag : Str }

	max_text : U64
	max_text = 48 * 1024

	max_nodes : U64
	max_nodes = 6000

	opts : Md.Opts
	opts = { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 }

	## S-93: the guard before the parse. `Md.parse` 0.0.7 needs quadratic time in the number of blocks, and of marks in one paragraph (growth-md.out).
	## A mark is one byte of `[ ] * _ ! < &` or a backtick. A block line starts (after spaces) with `- + * # > | _ =` or a digit. A quoted line is always a block line.
	fits : Str -> Bool
	fits = |text| {
		bytes = text.to_utf8()
		if (bytes.len() > 128 * 1024) {
			return Bool.False
		}
		var $lines = 0
		var $all = 0
		var $part = 0
		var $most = 0
		# The start of a line: no other byte than space, tab and `>` yet.
		var $start = Bool.True
		for c in bytes {
			if c == '\n' {
				if $start {
					$part = 0
				}
				$start = Bool.True
			} else {
				if $start and c != ' ' and c != '\t' and c != '\r' {
					$start = Bool.False
					if c == '-' or c == '+' or c == '*' or c == '#' or c == '>' or c == '|' or c == '_' or c == '=' or (c >= '0' and c <= '9') {
						$lines = $lines + 1
					}
				}
				if c == '[' or c == ']' or c == '*' or c == '_' or c == '`' or c == '!' or c == '<' or c == '&' {
					$all = $all + 1
					$part = $part + 1
					$most = if ($part > $most) $part else $most
				}
			}
		}
		$lines <= 2000 and $most <= 2000 and $all <= 20_000
	}

	doc : Str, Readme.Ctx -> ReadmeDoc.Doc
	doc = |text, ctx| {
		r = blocks_of(ctx, Md.parse(text, Readme.opts), { text: Readme.max_text, nodes: Readme.max_nodes, cut: Bool.False })
		{ blocks: r.out, cut: r.left.cut, source: "https://github.com/${ctx.owner}/${ctx.repo}/blob/${ctx.tag}/README.md" }
	}

	## S-95. The safe address of a link, or no link.
	link : Readme.Ctx, Str -> Try(Str, [NoLink])
	link = |ctx, dest| {
		low = dest.with_ascii_lowercased()
		if !printable(dest) or dest == "" {
			Err(NoLink)
		} else if low.starts_with("https://") or low.starts_with("http://") or low.starts_with("mailto:") {
			Ok(dest)
		} else if dest.starts_with("#") {
			if (dest == "#") Err(NoLink) else Ok("#readme-${dest.drop_prefix("#")}")
		} else {
			relative(dest).map_ok(|p| "https://github.com/${ctx.owner}/${ctx.repo}/blob/${ctx.tag}/${p}")
		}
	}

	## S-96. The https address of an image, or no image.
	image : Readme.Ctx, Str -> Try(Str, [NoImage])
	image = |ctx, src| {
		low = src.with_ascii_lowercased()
		if !printable(src) or src == "" {
			Err(NoImage)
		} else if low.starts_with("https://") {
			Ok(src)
		} else if src.starts_with("#") {
			Err(NoImage)
		} else {
			relative(src).map_ok(|p| "https://raw.githubusercontent.com/${ctx.owner}/${ctx.repo}/${ctx.tag}/${p}").map_err(|_| NoImage)
		}
	}
}

## At most 2,000 bytes; no space, no control character, no backslash (a browser reads it as `/`).
printable : Str -> Bool
printable = |s| s.count_utf8_bytes() <= 2000 and s.to_utf8().all(|c| c > 32 and c != 127 and c != '\\')

## A path in the repository, from its root, with `.` and `..` resolved and never above the root. A scheme or `//host`: Err.
relative : Str -> Try(Str, [NoLink])
relative = |s| {
	bytes = s.to_utf8()
	end = bytes.find_first_index(|c| c == '?' or c == '#') ?? bytes.len()
	path = Str.from_utf8_lossy(bytes.take_first(end))
	rest = Str.from_utf8_lossy(bytes.drop_first(end))
	first = path.split_on("/").first() ?? ""
	if s.starts_with("//") or first.contains(":") {
		Err(NoLink)
	} else {
		var $out = []
		for seg in path.split_on("/") {
			match seg.with_ascii_lowercased().replace_each("%2e", ".") {
				"" | "." => {}
				".." => {
					$out = $out.drop_last(1)
				}
				_ => {
					$out = $out.append(seg)
				}
			}
		}
		Ok("${Str.join_with($out, "/")}${rest}")
	}
}

Left : { text : U64, nodes : U64, cut : Bool }

## Takes the cost of a node from the budget, or marks the cut.
spend : Left, U64, U64 -> Left
spend = |l, text, nodes| if (l.cut or text > l.text or nodes > l.nodes) { ..l, cut: Bool.True } else { text: l.text - text, nodes: l.nodes - nodes, cut: Bool.False }

## The blocks in order, until the budget ends. A quote, a list and a table can stop inside; each other block is whole.
blocks_of : Readme.Ctx, List(Md.Block), Left -> { out : List(ReadmeDoc.Block), left : Left }
blocks_of = |ctx, bs, left0| {
	var $out = []
	var $left = left0
	for b in bs {
		if $left.cut {
			break
		}
		r = block(ctx, b, $left)
		$out = $out.concat(r.out)
		$left = r.left
	}
	{ out: $out, left: $left }
}

whole : List(ReadmeDoc.Block), U64, U64, Left -> { out : List(ReadmeDoc.Block), left : Left }
whole = |out, text, nodes, left| {
	l = spend(left, text, nodes)
	{ out: if (l.cut) [] else out, left: l }
}

block : Readme.Ctx, Md.Block, Left -> { out : List(ReadmeDoc.Block), left : Left }
block = |ctx, b, left|
	match b {
		Para(xs) => {
			i = inlines(ctx, off, xs)
			c = cost(i)
			if (i.is_empty()) { out: [], left } else whole([ReadmeDoc.Block.Para(i)], c.text, c.nodes + 1, left)
		}
		Heading(h) => {
			i = inlines(ctx, off, h.content)
			c = cost(i)
			level = if (h.level >= 5) 6 else h.level + 1
			whole([ReadmeDoc.Block.Heading({ level, id: if (h.id == "") "" else "readme-${h.id}", content: i })], c.text + h.id.count_utf8_bytes(), c.nodes + 1, left)
		}
		Rule => whole([ReadmeDoc.Block.Rule], 0, 1, left)
		Code(c) => whole([ReadmeDoc.Block.Code({ lang: c.info.split_on(" ").first() ?? "", text: c.text })], c.text.count_utf8_bytes() + c.info.count_utf8_bytes(), 1, left)
		Html(t) => html_block(ctx, t, left)
		Quote(kids) => {
			r = blocks_of(ctx, kids, spend(left, 0, 1))
			{ out: if (r.out.is_empty()) [] else [ReadmeDoc.Block.Quote(r.out)], left: r.left }
		}
		List(l) => {
			var $items = []
			var $left = spend(left, 0, 1)
			for it in l.items {
				$left = spend($left, 0, 1)
				if $left.cut {
					break
				}
				r = blocks_of(ctx, it, $left)
				$items = $items.append(r.out)
				$left = r.left
			}
			{ out: if ($items.is_empty()) [] else [ReadmeDoc.Block.Items({ ordered: l.ordered, start: l.start, tight: l.tight, items: $items })], left: $left }
		}
		Table(t) => {
			row = |cells| cells.map(|c| inlines(ctx, off, c))
			row_cost = |cells| cells.fold({ text: 0, nodes: 1 }, |a, c| { k = cost(c)
				{ text: a.text + k.text, nodes: a.nodes + k.nodes + 1 } })
			head = row(t.head)
			hc = row_cost(head)
			var $left = spend(left, hc.text, hc.nodes)
			if $left.cut {
				return { out: [], left: $left }
			}
			var $rows = []
			for r in t.rows {
				# The nodes of the cells are counted before the row is mapped.
				if $left.cut {
					break
				}
				cells = row(r)
				c = row_cost(cells)
				$left = spend($left, c.text, c.nodes)
				if !$left.cut {
					$rows = $rows.append(cells)
				}
			}
			{ out: [ReadmeDoc.Block.Table({ aligns: t.aligns, head, rows: $rows })], left: $left }
		}
	}

## An HTML block: its headings, and one paragraph for the rest.
html_block : Readme.Ctx, Str, Left -> { out : List(ReadmeDoc.Block), left : Left }
html_block = |ctx, t, left| {
	toks = Html0.tokens(t)
	para = |ts| {
		i = trim(run(ctx, off, ts))
		if (i.is_empty()) [] else [ReadmeDoc.Block.Para(i)]
	}
	var $out = []
	var $part = []
	var $level = 0
	for k in toks {
		match k {
			Tag(g) if Html0.heading_level(g.name) > 0 => {
				if $level > 0 {
					i = trim(run(ctx, off, $part))
					$out = if (i.is_empty()) $out else $out.append(ReadmeDoc.Block.Heading({ level: $level, id: "", content: i }))
				} else {
					$out = $out.concat(para($part))
				}
				$part = []
				$level = if (g.close) 0 else U8.lowest.plus(Html0.heading_level(g.name)).plus(1).min(6)
			}
			Tag(g) => {
				$part = $part.append(Html0.Tok.Tag(g))
			}
			Text(s) => {
				$part = $part.append(Html0.Tok.Text(s))
			}
		}
	}
	$out = $out.concat(para($part))
	c = $out.fold({ text: 0, nodes: 0 }, |a, b| {
		k = match b {
			Para(i) => cost(i)
			Heading(h) => cost(h.content)
			_ => { text: 0, nodes: 0 }
		}
		{ text: a.text + k.text, nodes: a.nodes + k.nodes + 1 }
	})
	whole($out, c.text, c.nodes, left)
}

trim : List(ReadmeDoc.Inline) -> List(ReadmeDoc.Inline)
trim = |xs| if (xs.all(|x| match x {
	Text(s) => s.trim() == ""
	Break => Bool.True
	_ => Bool.False
})) [] else xs

cost : List(ReadmeDoc.Inline) -> { text : U64, nodes : U64 }
cost = |xs|
	xs.fold(
		{ text: 0, nodes: 0 },
		|a, x| {
			k =
				match x {
					Text(s) | Code(s) => { text: s.count_utf8_bytes(), nodes: 0 }
					Break => { text: 0, nodes: 0 }
					Emph(ys) | Strong(ys) => cost(ys)
					Link(l) => {
						c = cost(l.content)
						{ text: c.text + l.href.count_utf8_bytes(), nodes: c.nodes }
					}
					Image(m) => { text: m.src.count_utf8_bytes() + m.alt.count_utf8_bytes(), nodes: 0 }
				}
			{ text: a.text + k.text, nodes: a.nodes + k.nodes + 1 }
		},
	)

## The styles that are on: a style inside itself adds no element, so the inlines are at most 4 deep, also for HTML pairs.
On : { strong : Bool, em : Bool, link : Bool }

off : On
off = { strong: Bool.False, em: Bool.False, link: Bool.False }

Kind : [KStrong, KEm, KCode, KLink(Str)]

wrap : Kind, List(ReadmeDoc.Inline) -> List(ReadmeDoc.Inline)
wrap = |k, xs|
	if xs.is_empty() {
		[]
	} else {
		match k {
			KStrong => [ReadmeDoc.Inline.Strong(xs)]
			KEm => [ReadmeDoc.Inline.Emph(xs)]
			KCode => [ReadmeDoc.Inline.Code(plain(xs))]
			KLink(href) => [ReadmeDoc.Inline.Link({ href, content: xs })]
		}
	}

plain : List(ReadmeDoc.Inline) -> Str
plain = |xs| xs.fold("", |a, x| a.concat(match x {
	Text(s) | Code(s) => s
	Break => " "
	Emph(ys) | Strong(ys) => plain(ys)
	Link(l) => plain(l.content)
	Image(m) => m.alt
}))

image_of : Readme.Ctx, On, { src : Str, alt : Str, width : Str, height : Str } -> List(ReadmeDoc.Inline)
image_of = |ctx, on, m|
	match Readme.image(ctx, m.src) {
		Ok(src) => [ReadmeDoc.Inline.Image({ ..m, src })]
		Err(_) => {
			alt = if (m.alt == "") [] else [ReadmeDoc.Inline.Text(m.alt)]
			match Readme.link(ctx, m.src) {
				Ok(href) if !on.link => wrap(KLink(href), alt)
				_ => alt
			}
		}
	}

## Works on HTML tokens and Markdown inlines in one pass: a stack of open HTML pairs.
Item : [T(Str), C(Str), B, G({ close : Bool, name : Str, attrs : List((Str, Str)) }), In(Md.Inline)]

inlines : Readme.Ctx, On, List(Md.Inline) -> List(ReadmeDoc.Inline)
inlines = |ctx, on, xs|
	go(
		ctx,
		on,
		xs.join_map(
			|x|
				match x {
					Text(s) => [T(s)]
					Code(s) => [C(s)]
					Soft => [T(" ")]
					Hard => [B]
					Html(h) => Html0.tokens(h).map(tok)
					_ => [In(x)]
				},
		),
	)

run : Readme.Ctx, On, List(Html0.Tok) -> List(ReadmeDoc.Inline)
run = |ctx, on, ts| go(ctx, on, ts.map(tok))

tok : Html0.Tok -> Item
tok = |t|
	match t {
		Text(s) => T(s)
		Tag(g) => G(g)
	}

Frame : { name : Str, kind : Kind, on : On, before : List(ReadmeDoc.Inline) }

go : Readme.Ctx, On, List(Item) -> List(ReadmeDoc.Inline)
go = |ctx, on0, items| {
	var $on = on0
	var $out : List(ReadmeDoc.Inline)
	var $out = []
	var $stack : List(Frame)
	var $stack = []
	for it in items {
		match it {
			T(s) => {
				$out = push_text($out, s)
			}
			C(s) => {
				$out = $out.append(ReadmeDoc.Inline.Code(no_cr(s)))
			}
			B => {
				$out = $out.append(ReadmeDoc.Inline.Break)
			}
			In(Emph(ys)) => {
				kids = inlines(ctx, { ..$on, em: Bool.True }, ys)
				$out = $out.concat(if ($on.em) kids else wrap(KEm, kids))
			}
			In(Strong(ys)) => {
				kids = inlines(ctx, { ..$on, strong: Bool.True }, ys)
				$out = $out.concat(if ($on.strong) kids else wrap(KStrong, kids))
			}
			In(Link(l)) => {
				match Readme.link(ctx, l.dest) {
					Ok(href) if !$on.link => {
						$out = $out.concat(wrap(KLink(href), inlines(ctx, { ..$on, link: Bool.True }, l.content)))
					}
					_ => {
						$out = $out.concat(inlines(ctx, $on, l.content))
					}
				}
			}
			In(Image(m)) => {
				$out = $out.concat(image_of(ctx, $on, { src: m.src, alt: m.alt, width: "", height: "" }))
			}
			In(_) => {}
			G(g) => {
				if g.close {
					# Closes the pairs up to the one with this name; a close tag with no open tag is dropped.
					if $stack.any(|f| same(f.name, g.name)) {
						var $go = Bool.True
						while $go {
							match $stack.last() {
								Ok(f) => {
									$out = f.before.concat(wrap(f.kind, $out))
									$on = f.on
									$stack = $stack.drop_last(1)
									$go = !same(f.name, g.name)
								}
								Err(_) => {
									$go = Bool.False
								}
							}
						}
					}
				} else {
					attr = |n| Html0.attr(g.attrs, n)
					opened =
						match g.name {
							"strong" | "b" if !$on.strong => Ok((KStrong, { ..$on, strong: Bool.True }))
							"em" | "i" if !$on.em => Ok((KEm, { ..$on, em: Bool.True }))
							"code" if !$stack.any(|f| f.name == "code") => Ok((KCode, $on))
							"a" if !$on.link => match Readme.link(ctx, attr("href")) {
								Ok(href) => Ok((KLink(href), { ..$on, link: Bool.True }))
								Err(_) => Err({})
							}
							_ => Err({})
						}
					match opened {
						Ok((kind, on)) => {
							$stack = $stack.append({ name: g.name, kind, on: $on, before: $out })
							$out = []
							$on = on
						}
						Err(_) =>
							if g.name == "br" {
								$out = $out.append(ReadmeDoc.Inline.Break)
							} else if g.name == "img" {
								$out = $out.concat(image_of(ctx, $on, { src: attr("src"), alt: attr("alt"), width: Html0.size(attr("width")), height: Html0.size(attr("height")) }))
							}
					}
				}
			}
		}
	}
	while !$stack.is_empty() {
		match $stack.last() {
			Ok(f) => {
				$out = f.before.concat(wrap(f.kind, $out))
				$stack = $stack.drop_last(1)
			}
			Err(_) => {}
		}
	}
	$out
}

same : Str, Str -> Bool
same = |a, b| canon(a) == canon(b)

canon : Str -> Str
canon = |n|
	match n {
		"b" => "strong"
		"i" => "em"
		_ => n
	}

## Adjacent texts are one text, so the browser and the view have the same text nodes.
push_text : List(ReadmeDoc.Inline), Str -> List(ReadmeDoc.Inline)
push_text = |out, s0| {
	s = no_cr(s0)
	match out.last() {
		_ if s == "" => out
		Ok(Text(t)) => out.drop_last(1).append(ReadmeDoc.Inline.Text(t.concat(s)))
		_ => out.append(ReadmeDoc.Inline.Text(s))
	}
}

## A `&#13;` gives a carriage return, which the HTML parser reads as a line end: the browser then has another text than the data.
no_cr : Str -> Str
no_cr = |s| s.replace_each("\u(d)", " ")
