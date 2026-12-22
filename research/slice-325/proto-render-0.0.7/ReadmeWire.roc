## Prototype (slice 325 v3), variant B of the data: the tree as a flat list of nodes in document order, each with the number of its children.
## The browser then needs a JSON reader for one record, not for two recursive tag unions.
import ReadmeDoc

ReadmeWire :: [].{

	## `k`: the kind. `s`, `t`: its texts. `n`: the number of children that follow (each with its own children).
	Node : { k : Str, s : Str, t : Str, n : U64 }

	of_blocks : List(ReadmeDoc.Block) -> List(ReadmeWire.Node)
	of_blocks = |bs| bs.join_map(of_block)

	## A node of an unknown kind is left out; a wrong count takes the nodes that there are.
	to_blocks : List(ReadmeWire.Node) -> List(ReadmeDoc.Block)
	to_blocks = |ns| blocks(ns, 0, ns.len()).out
}

node : Str, Str, Str, U64 -> ReadmeWire.Node
node = |k, s, t, n| { k, s, t, n }

of_block : ReadmeDoc.Block -> List(ReadmeWire.Node)
of_block = |b|
	match b {
		Para(xs) => [node("p", "", "", xs.len())].concat(xs.join_map(of_inline))
		Heading(h) => [node("h", h.id, h.level.to_str(), h.content.len())].concat(h.content.join_map(of_inline))
		Rule => [node("r", "", "", 0)]
		Code(c) => [node("x", c.text, c.lang, 0)]
		Quote(bs) => [node("q", "", "", bs.len())].concat(bs.join_map(of_block))
		Items(l) => [node(if (l.ordered) "o" else "u", if (l.tight) "t" else "", l.start.to_str(), l.items.len())].concat(l.items.join_map(|it| [node("i", "", "", it.len())].concat(it.join_map(of_block))))
		Table(t) => {
			row = |r| [node("w", "", "", r.len())].concat(r.join_map(|c| [node("d", "", "", c.len())].concat(c.join_map(of_inline))))
			[node("t", Str.join_with(t.aligns.map(|a| match a {
				Plain => "p"
				Left => "l"
				Center => "c"
				Right => "r"
			}), " "), "", t.rows.len() + 1)].concat(row(t.head)).concat(t.rows.join_map(row))
		}
	}

of_inline : ReadmeDoc.Inline -> List(ReadmeWire.Node)
of_inline = |i|
	match i {
		Text(s) => [node("s", s, "", 0)]
		Code(s) => [node("c", s, "", 0)]
		Break => [node("n", "", "", 0)]
		Emph(xs) => [node("e", "", "", xs.len())].concat(xs.join_map(of_inline))
		Strong(xs) => [node("b", "", "", xs.len())].concat(xs.join_map(of_inline))
		Link(l) => [node("a", l.href, "", l.content.len())].concat(l.content.join_map(of_inline))
		Image(m) => [node("m", m.src, "${m.width} ${m.height} ${m.alt}", 0)]
	}

blocks : List(ReadmeWire.Node), U64, U64 -> { out : List(ReadmeDoc.Block), at : U64 }
blocks = |ns, at0, count| {
	var $out = []
	var $at = at0
	var $left = count
	while $left > 0 and $at < ns.len() {
		$left = $left - 1
		x = ns.get($at) ?? node("", "", "", 0)
		$at = $at + 1
		match x.k {
			"p" => {
				r = inlines(ns, $at, x.n)
				$at = r.at
				$out = $out.append(ReadmeDoc.Block.Para(r.out))
			}
			"h" => {
				r = inlines(ns, $at, x.n)
				$at = r.at
				$out = $out.append(ReadmeDoc.Block.Heading({ level: U8.from_str(x.t) ?? 6, id: x.s, content: r.out }))
			}
			"r" => {
				$out = $out.append(ReadmeDoc.Block.Rule)
			}
			"x" => {
				$out = $out.append(ReadmeDoc.Block.Code({ lang: x.t, text: x.s }))
			}
			"q" => {
				r = blocks(ns, $at, x.n)
				$at = r.at
				$out = $out.append(ReadmeDoc.Block.Quote(r.out))
			}
			"o" | "u" => {
				var $items = []
				var $i = x.n
				while $i > 0 and $at < ns.len() {
					$i = $i - 1
					r = blocks(ns, $at + 1, ns.get($at).map_ok(|y| y.n) ?? 0)
					$at = r.at
					$items = $items.append(r.out)
				}
				$out = $out.append(ReadmeDoc.Block.Items({ ordered: x.k == "o", start: U64.from_str(x.t) ?? 1, tight: x.s == "t", items: $items }))
			}
			"t" => {
				var $rows = []
				var $i = x.n
				while $i > 0 and $at < ns.len() {
					$i = $i - 1
					var $cells = []
					var $c = ns.get($at).map_ok(|y| y.n) ?? 0
					$at = $at + 1
					while $c > 0 and $at < ns.len() {
						$c = $c - 1
						r = inlines(ns, $at + 1, ns.get($at).map_ok(|y| y.n) ?? 0)
						$at = r.at
						$cells = $cells.append(r.out)
					}
					$rows = $rows.append($cells)
				}
				aligns = x.s.split_on(" ").map(|a| match a {
					"l" => Left
					"c" => Center
					"r" => Right
					_ => Plain
				})
				$out = $out.append(ReadmeDoc.Block.Table({ aligns, head: $rows.first() ?? [], rows: $rows.drop_first(1) }))
			}
			_ => {}
		}
	}
	{ out: $out, at: $at }
}

inlines : List(ReadmeWire.Node), U64, U64 -> { out : List(ReadmeDoc.Inline), at : U64 }
inlines = |ns, at0, count| {
	var $out = []
	var $at = at0
	var $left = count
	while $left > 0 and $at < ns.len() {
		$left = $left - 1
		x = ns.get($at) ?? node("", "", "", 0)
		$at = $at + 1
		match x.k {
			"s" => {
				$out = $out.append(ReadmeDoc.Inline.Text(x.s))
			}
			"c" => {
				$out = $out.append(ReadmeDoc.Inline.Code(x.s))
			}
			"n" => {
				$out = $out.append(ReadmeDoc.Inline.Break)
			}
			"e" | "b" | "a" => {
				r = inlines(ns, $at, x.n)
				$at = r.at
				$out = $out.append(match x.k {
					"e" => ReadmeDoc.Inline.Emph(r.out)
					"b" => ReadmeDoc.Inline.Strong(r.out)
					_ => ReadmeDoc.Inline.Link({ href: x.s, content: r.out })
				})
			}
			"m" => {
				p = x.t.split_first(" ") ?? { before: "", after: "" }
				q = p.after.split_first(" ") ?? { before: "", after: "" }
				$out = $out.append(ReadmeDoc.Inline.Image({ src: x.s, alt: q.after, width: p.before, height: q.before }))
			}
			_ => {}
		}
	}
	{ out: $out, at: $at }
}
