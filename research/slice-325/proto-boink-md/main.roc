app [main!] {
	md: "../../../.tmp/s325/vendor/boink-markdown/main.roc",
}

# Slice 325 probe (Design Q731 (2)): the parser files of Boink 0.0.6 plugins/markdown, copied
# unchanged (research/slice-325/vendor-boink-markdown.sh .tmp/s325/vendor/boink-markdown), run at
# run time with the site compiler, and a small text layer: offsets (Seg, Piece) to a tree with
# plain text. It is a sketch of Tree.roc of the design, not the design itself (no tables, no
# autolinks, no limits). Samples: .tmp/s325/samples (not committed).
import md.Block exposing [Node, Seg]
import md.Inline exposing [Inl]
import md.Out exposing [Piece]
import "../../../.tmp/s325/samples/karakatiza666__roc-cloudflare-workers.md" as cfw : Str
import "../../../.tmp/s325/samples/thebrandonlucas__kai.md" as kai : Str
import "../../../.tmp/s325/samples/karakatiza666__roc-boink.md" as boink : Str
import "../../../.tmp/s325/samples/lukewilliamboswell__plume.md" as plume : Str
import "../../../.tmp/s325/samples/lukewilliamboswell__roc-graph-layout.md" as graph : Str
import "../../../.tmp/s325/samples/roc-lang__basic-cli.md" as basic : Str

## The public tree of the design, in small.
Run := [Text(Str), Code(Str), Link(Str, List(Run)), Image(Str, Str), Raw(Str), Br]

Blk : [Para(List(Run)), Head(U64, List(Run)), CodeBlock(Str, Str), Html(Str), Other]

seg_piece : List(U8), Seg -> Piece
seg_piece = |src, s| {
	pad = List.repeat(' ', s.pad)
	{ bytes: pad.concat(src.sublist({ start: s.at, len: s.len })), pos: List.repeat(Out.gen, s.pad + s.len) }
}

segs_piece : List(U8), List(Seg) -> Piece
segs_piece = |src, segs|
	segs.fold_with_index(
		{ bytes: [], pos: [] },
		|acc, s, i| {
			p = seg_piece(src, s)
			if (i == 0) p else { bytes: acc.bytes.append('\n').concat(p.bytes), pos: acc.pos.append(Out.gen).concat(p.pos) }
		},
	)

text : List(U8) -> Str
text = |bytes| Str.from_utf8_lossy(bytes)

runs : Piece, List(Inl) -> List(Run)
runs = |pc, list|
	list.map(
		|i|
			match i {
				Text(s, e) | Auto(s, e, _) => Text(text(Inline.sub(pc, s, e).bytes))
				Raw(s, e) => Raw(text(Inline.sub(pc, s, e).bytes))
				Lit(_, bytes) => Text(text(bytes))
				Code(c) => Code(text(c.bytes))
				Soft(_) => Text(" ")
				Hard(_) => Br
				Emph(_, kids) | Strong(_, kids) => Link("", runs(pc, kids))
				Link(_, d, _, kids) => Link(text(d.bytes), runs(pc, kids))
				Image(_, d, _, kids) => Image(text(d.bytes), text(Inline.plain(pc, kids).bytes))
				Delim(d) => Text(text(Inline.sub(pc, d.s, d.e).bytes))
				_ => Text("")
			},
	)

collect : List(U8), List(Node), Inline.Refs -> Inline.Refs
collect = |src, nodes, refs|
	nodes.fold(
		refs,
		|acc, n|
			match n.kind {
				Para(segs) => {
					(ds, _) = Inline.defs(segs_piece(src, segs))
					ds.fold(acc, |a, (k, d)| if (a.contains(k)) a else a.insert(k, d))
				}
				Quote(kids) | Item(kids) => collect(src, kids, acc)
				Lst(_, _, _, items) => collect(src, items, acc)
				_ => acc
			},
	)

blocks : List(U8), List(Node), Inline.Refs -> List(Blk)
blocks = |src, nodes, refs|
	nodes.join_map(
		|n|
			match n.kind {
				Para(segs) => {
					pc = segs_piece(src, segs)
					(_, start) = Inline.defs(pc)
					body = Inline.sub(pc, start, pc.bytes.len())
					if (body.bytes.is_empty()) [] else [Para(runs(body, Inline.parse(body, refs, Bool.False)))]
				}
				Heading(level, segs) => {
					pc = segs_piece(src, segs)
					[Head(level, runs(pc, Inline.parse(pc, refs, Bool.False)))]
				}
				Code(info, segs) => [CodeBlock(text(seg_piece(src, info).bytes), Str.join_with(segs.map(|s| text(seg_piece(src, s).bytes)), "\n"))]
				Html(segs) => [Html(Str.join_with(segs.map(|s| text(seg_piece(src, s).bytes)), "\n"))]
				Quote(kids) | Item(kids) => blocks(src, kids, refs)
				Lst(_, _, _, items) => blocks(src, items, refs)
				_ => [Other]
			},
	)

count_runs : List(Run) -> { links : U64, images : U64, raw : U64, bytes : U64 }
count_runs = |rs|
	rs.fold(
		{ links: 0, images: 0, raw: 0, bytes: 0 },
		|a, r|
			match r {
				Text(t) | Code(t) => { ..a, bytes: a.bytes + t.count_utf8_bytes() }
				Link(href, kids) => {
					k = count_runs(kids)
					{ links: a.links + k.links + (if (href == "") 0 else 1), images: a.images + k.images, raw: a.raw + k.raw, bytes: a.bytes + k.bytes }
				}
				Image(_, _) => { ..a, images: a.images + 1 }
				Raw(_) => { ..a, raw: a.raw + 1 }
				Br => a
			},
	)

is_head : Blk -> Bool
is_head = |b|
	match b {
		Head(_, _) => Bool.True
		_ => Bool.False
	}

is_html : Blk -> Bool
is_html = |b|
	match b {
		Html(_) => Bool.True
		_ => Bool.False
	}

line : Str, Str -> Str
line = |name, md_text| {
	src = md_text.to_utf8()
	nodes = Block.parse(src, 0, Bool.False, Bool.True)
	refs = collect(src, nodes, Dict.empty())
	bs = blocks(src, nodes, refs)
	z = { links: 0, images: 0, raw: 0, bytes: 0 }
	c = bs.fold(
		z,
		|a, b|
			match b {
				Para(rs) | Head(_, rs) => {
					k = count_runs(rs)
					{ links: a.links + k.links, images: a.images + k.images, raw: a.raw + k.raw, bytes: a.bytes + k.bytes }
				}
				CodeBlock(_, code) => { ..a, bytes: a.bytes + code.count_utf8_bytes() }
				_ => a
			},
	)
	heads = bs.count_if(is_head)
	htmls = bs.count_if(is_html)
	"${name}: bytes ${src.len().to_str()} top-nodes ${nodes.len().to_str()} blocks ${bs.len().to_str()} headings ${heads.to_str()} html_blocks ${htmls.to_str()} links ${c.links.to_str()} images ${c.images.to_str()} raw_inline ${c.raw.to_str()} text_bytes ${c.bytes.to_str()}\n"
}

main! = |_args| {
	echo!(line("cfw", cfw))
	echo!(line("kai", kai))
	echo!(line("boink", boink))
	echo!(line("plume", plume))
	echo!(line("graph", graph))
	echo!(line("basic-cli", basic))
	Ok({})
}
