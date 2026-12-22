## Prototype (slice 325 v3): the README data as a plain view with no state, for `{@render ReadmeView.view(doc)}`.
## Each tag, attribute name and class is a literal of this file. Data goes only into texts and attribute values.
import core.View
import html.Html
import ReadmeDoc

ReadmeView :: [].{

	view : ReadmeDoc.Doc -> View({})
	view = |doc| Html.el("div", [Html.class("readme min-w-0")], doc.blocks.map(block))
}

block : ReadmeDoc.Block -> View({})
block = |b|
	match b {
		Para(xs) => Html.el("p", [Html.class("my-4")], xs.map(inline))
		Heading(h) => heading(h)
		Rule => Html.el("hr", [Html.class("my-8 border-rule")], [])
		Code(c) => code(c)
		Quote(bs) => Html.el("blockquote", [Html.class("my-4 border-l-4 border-rule pl-4 text-muted")], bs.map(block))
		Items(l) => {
			lis = l.items.map(|it| Html.el("li", [], it.join_map(|x| item_block(l.tight, x))))
			if (l.ordered) Html.el("ol", [Html.class("my-4 list-decimal pl-6"), Html.attr("start", l.start.to_str())], lis) else Html.el("ul", [Html.class("my-4 list-disc pl-6")], lis)
		}
		Table(t) => table(t)
	}

## A paragraph of a tight list has no `p`.
item_block : Bool, ReadmeDoc.Block -> List(View({}))
item_block = |tight, b|
	match b {
		Para(xs) if tight => xs.map(inline)
		_ => [block(b)]
	}

heading : { level : U8, id : Str, content : List(ReadmeDoc.Inline) } -> View({})
heading = |h| {
	id = if (h.id == "") [] else [Html.attr("id", h.id)]
	kids = h.content.map(inline)
	match h.level {
		2 => Html.el("h2", id.append(Html.class("mt-10 mb-4 scroll-mt-16 font-title text-3xl font-bold")), kids)
		3 => Html.el("h3", id.append(Html.class("mt-8 mb-3 scroll-mt-16 font-title text-2xl font-bold")), kids)
		4 => Html.el("h4", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-title text-xl font-bold")), kids)
		5 => Html.el("h5", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-bold")), kids)
		_ => Html.el("h6", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-bold text-muted")), kids)
	}
}

## The button has no handler: `shell/site.js` copies `data-copy` of any button (as CopyButton.boink).
code : { lang : Str, text : Str } -> View({})
code = |c|
	Html.el(
		"div",
		[Html.class("my-4 bg-sheet")],
		[
			Html.el(
				"div",
				[Html.class("flex items-center justify-between")],
				[
					Html.el("span", [Html.class("px-4 text-sm text-muted")], [Html.text(c.lang)]),
					Html.el(
						"div",
						[Html.class("hidden live:block")],
						[Html.el("button", [Html.attr("type", "button"), Html.class("btn btn-quiet"), Html.attr("data-copy", c.text)], [Html.el("span", [Html.attr("data-copy-label", ""), Html.attr("aria-live", "polite")], [Html.text("Copy")]), Html.el("span", [Html.class("sr-only")], [Html.text(" the code")])])],
					),
				],
			),
			Html.el("pre", [Html.class("overflow-x-auto px-4 py-3 font-mono text-sm")], [Html.el("code", [], [Html.text(c.text)])]),
		],
	)

table : { aligns : List([Plain, Left, Center, Right]), head : List(List(ReadmeDoc.Inline)), rows : List(List(List(ReadmeDoc.Inline))) } -> View({})
table = |t| {
	cells = |tag, row| row.map_with_index(|c, i| Html.el(tag, [Html.class(align(t.aligns.get(i) ?? Plain))], c.map(inline)))
	Html.el(
		"div",
		[Html.class("my-4 overflow-x-auto")],
		[
			Html.el(
				"table",
				[Html.class("bg-sheet")],
				[
					Html.el("thead", [], [Html.el("tr", [], cells("th", t.head))]),
					Html.el("tbody", [], t.rows.map(|r| Html.el("tr", [Html.class("border-t border-rule")], cells("td", r)))),
				],
			),
		],
	)
}

align : [Plain, Left, Center, Right] -> Str
align = |a|
	match a {
		Center => "px-4 py-2 text-center"
		Right => "px-4 py-2 text-right"
		_ => "px-4 py-2 text-left"
	}

inline : ReadmeDoc.Inline -> View({})
inline = |i|
	match i {
		Text(t) => Html.text(t)
		Code(t) => Html.el("code", [Html.class("bg-hollow px-1 font-mono text-sm break-words")], [Html.text(t)])
		Break => Html.el("br", [], [])
		Emph(xs) => Html.el("em", [], xs.map(inline))
		Strong(xs) => Html.el("strong", [], xs.map(inline))
		Link(l) => Html.el("a", [Html.class("link"), Html.attr("href", l.href), Html.attr("rel", "nofollow ugc noopener")], l.content.map(inline))
		Image(m) => {
			size = |name, v| if (v == "") [] else [Html.attr(name, v)]
			Html.el("img", [Html.class("inline h-auto max-w-full"), Html.attr("src", m.src), Html.attr("alt", m.alt), Html.attr("loading", "lazy"), Html.attr("referrerpolicy", "no-referrer")].concat(size("width", m.width)).concat(size("height", m.height)), [])
		}
	}
