app [main!] {
	parser: "https://github.com/lukewilliamboswell/roc-parser/releases/download/8.0.0/QPjv6NUUjYwRwr35Xfj1pjfTLRMre7ZnWq2zyQpxs7M.tar.zst",
}

# Slice 325 probe, option (a): does roc-parser 8.0.0 Markdown build with the site compiler
# (nightly-2026-12-18-7727458), and what does it give for real READMEs?
# The samples are in <repo>/.tmp/s325/samples (research/slice-325/fetch-readmes.sh; not committed).
# Run: roc main.roc (capped; see research/slice-325/README.md).
import parser.Markdown
import "../../../.tmp/s325/samples/karakatiza666__roc-cloudflare-workers.md" as cfw : Str
import "../../../.tmp/s325/samples/thebrandonlucas__kai.md" as kai : Str
import "../../../.tmp/s325/samples/karakatiza666__roc-boink.md" as boink : Str
import "../../../.tmp/s325/samples/lukewilliamboswell__plume.md" as plume : Str
import "../../../.tmp/s325/samples/lukewilliamboswell__roc-graph-layout.md" as graph : Str
import "../../../.tmp/s325/samples/roc-lang__basic-cli.md" as basic : Str

Count : { blocks : U64, headings : U64, code : U64, tables : U64, html_blocks : U64, html_inline : U64, images : U64, links : U64, max_depth : U64 }

zero : Count
zero = { blocks: 0, headings: 0, code: 0, tables: 0, html_blocks: 0, html_inline: 0, images: 0, links: 0, max_depth: 0 }

add : Count, Count -> Count
add = |a, b| {
	blocks: a.blocks + b.blocks,
	headings: a.headings + b.headings,
	code: a.code + b.code,
	tables: a.tables + b.tables,
	html_blocks: a.html_blocks + b.html_blocks,
	html_inline: a.html_inline + b.html_inline,
	images: a.images + b.images,
	links: a.links + b.links,
	max_depth: if (a.max_depth > b.max_depth) a.max_depth else b.max_depth,
}

inl : List(Markdown.Inline), U64 -> Count
inl = |xs, depth|
	xs.fold(
		{ ..zero, max_depth: depth },
		|acc, x|
			match x {
				Strong(c) | Emphasis(c) | Strikethrough(c) => add(acc, inl(c, depth + 1))
				Link({ label, .. }) => add({ ..acc, links: acc.links + 1 }, inl(label, depth + 1))
				Image({ alt, .. }) => add({ ..acc, images: acc.images + 1 }, inl(alt, depth + 1))
				HtmlInline(_) => { ..acc, html_inline: acc.html_inline + 1 }
				_ => acc
			},
	)

blk : List(Markdown), U64 -> Count
blk = |xs, depth|
	xs.fold(
		{ ..zero, max_depth: depth },
		|acc0, x| {
			acc = { ..acc0, blocks: acc0.blocks + 1 }
			match x {
				Heading({ content, .. }) => add({ ..acc, headings: acc.headings + 1 }, inl(content, depth))
				Paragraph(c) => add(acc, inl(c, depth))
				Blockquote(c) => add(acc, blk(c, depth + 1))
				ListBlock({ items, .. }) => items.fold(acc, |a, it| add(a, blk(it.blocks, depth + 1)))
				Code(_) => { ..acc, code: acc.code + 1 }
				Table(_) => { ..acc, tables: acc.tables + 1 }
				HtmlBlock(_) => { ..acc, html_blocks: acc.html_blocks + 1 }
				_ => acc
			}
		},
	)

line : Str, Str -> Str
line = |name, text| {
	c = blk(Markdown.parse_str(text, {}), 0)
	"${name}: bytes ${text.count_utf8_bytes().to_str()} blocks ${c.blocks.to_str()} headings ${c.headings.to_str()} code ${c.code.to_str()} tables ${c.tables.to_str()} html_blocks ${c.html_blocks.to_str()} html_inline ${c.html_inline.to_str()} images ${c.images.to_str()} links ${c.links.to_str()} depth ${c.max_depth.to_str()}\n"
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
