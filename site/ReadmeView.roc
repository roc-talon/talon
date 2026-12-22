## The README as a view with no state, for `{@render ReadmeView.view(doc)}` (slice 325, 4.2, S-100, S-102, S-103).
## Each tag, attribute name and class is a literal of this file. README data goes only into texts and attribute values.
## A new class name needs no change in styles/site.css: Tailwind reads this file.
import core.View
import html.Html
import ReadmeDoc

ReadmeView :: [].{

	view : ReadmeDoc.Doc -> View({})
	view = |doc| Html.el("div", [Html.class("readme min-w-0 break-words")], doc.blocks.map(block))
}

block : ReadmeDoc.Block -> View({})
block = |b|
	match b {
		Para(xs) => Html.el("p", [Html.class("my-4 max-w-prose")], xs.map(inline))
		Heading(h) => heading(h)
		Rule => Html.el("hr", [Html.class("my-8 border-rule")], [])
		Code(c) => code(c)
		Quote(bs) => Html.el("blockquote", [Html.class("my-4 border-l-4 border-rule pl-4 text-muted")], bs.map(block))
		Items(l) => {
			items = l.items.map(|bs| Html.el("li", [Html.class("my-1 [&>ol]:my-1 [&>ul]:my-1")], if (l.tight) tight_item(bs) else bs.map(block)))
			if (l.ordered) Html.el("ol", [Html.class("my-4 max-w-prose list-decimal pl-6"), Html.attr("start", l.start.to_str())], items) else Html.el("ul", [Html.class("my-4 max-w-prose list-disc pl-6")], items)
		}
		Table(t) => table(t)
	}

## The inlines of a paragraph stand in the `li`. A line break is between two paragraphs, so two texts are never adjacent: the HTML parser would make them one.
tight_item : List(ReadmeDoc.Block) -> List(View({}))
tight_item = |blocks| {
	var $out = []
	var $after_para = Bool.False
	for b in blocks {
		match b {
			Para(xs) => {
				$out = (if ($after_para) $out.append(Html.el("br", [], [])) else $out).concat(xs.map(inline))
				$after_para = Bool.True
			}
			_ => {
				$out = $out.append(block(b))
				$after_para = Bool.False
			}
		}
	}
	$out
}

heading : { level : U8, id : Str, content : List(ReadmeDoc.Inline) } -> View({})
heading = |h| {
	id = if (h.id == "") [] else [Html.attr("id", h.id)]
	kids = h.content.map(inline)
	match h.level {
		2 => Html.el("h2", id.append(Html.class("mt-10 mb-4 scroll-mt-16 font-title text-3xl font-bold first:mt-0")), kids)
		3 => Html.el("h3", id.append(Html.class("mt-8 mb-3 scroll-mt-16 font-title text-2xl font-bold first:mt-0")), kids)
		4 => Html.el("h4", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-title text-xl font-bold first:mt-0")), kids)
		5 => Html.el("h5", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-bold first:mt-0")), kids)
		_ => Html.el("h6", id.append(Html.class("mt-6 mb-2 scroll-mt-16 font-bold text-muted first:mt-0")), kids)
	}
}

## The markup of `CopyButton.boink`: `shell/site.js` copies the `data-copy` of each button, so it needs no handler. `tabindex`: a box that scrolls must take the focus.
code : { lang : Str, text : Str } -> View({})
code = |c|
	Html.el(
		"div",
		[Html.class("my-4 bg-sheet")],
		[
			Html.el(
				"div",
				[Html.class("flex min-h-11 items-center")],
				[
					Html.el("span", [Html.class("min-w-0 px-4 text-sm text-muted")], [Html.text(c.lang)]),
					Html.el("div", [Html.class("ml-auto")], [Html.el("div", [Html.class("hidden live:block")], [Html.el("button", [Html.attr("type", "button"), Html.class("btn btn-quiet"), Html.attr("data-copy", c.text)], [Html.el("span", [Html.attr("data-copy-label", ""), Html.attr("aria-live", "polite")], [Html.text("Copy")]), Html.el("span", [Html.class("sr-only")], [Html.text("\u(a0)the code")])])])]),
				],
			),
			Html.el("pre", [Html.class("focus-ring overflow-x-auto px-4 pb-4 font-mono text-sm leading-6"), Html.attr("tabindex", "0")], [Html.el("code", [], [Html.text(c.text)])]),
		],
	)

table : { aligns : List([Plain, Left, Center, Right]), head : List(List(ReadmeDoc.Inline)), rows : List(List(List(ReadmeDoc.Inline))) } -> View({})
table = |t| {
	class_at = |i| align(t.aligns.get(i) ?? Plain)
	Html.el(
		"div",
		[Html.class("focus-ring my-4 overflow-x-auto"), Html.attr("tabindex", "0")],
		[
			Html.el(
				"table",
				[Html.class("bg-sheet")],
				[
					# A head cell with no text is no header for a screen reader.
					Html.el("thead", [], [Html.el("tr", [], t.head.map_with_index(|cell, i| Html.el(if (cell.any(has_text)) "th" else "td", [Html.class(class_at(i))], cell.map(inline))))]),
					Html.el("tbody", [], t.rows.map(|row| Html.el("tr", [Html.class("border-t border-rule")], row.map_with_index(|cell, i| Html.el("td", [Html.class(class_at(i))], cell.map(inline)))))),
				],
			),
		],
	)
}

has_text : ReadmeDoc.Inline -> Bool
has_text = |i|
	match i {
		Text(s) | Code(s) => s.trim() != ""
		Break => Bool.False
		Emph(xs) | Strong(xs) => xs.any(has_text)
		Link(l) => l.content.any(has_text)
		Image(m) => m.alt.trim() != ""
	}

align : [Plain, Left, Center, Right] -> Str
align = |a|
	match a {
		Center => "px-4 py-2 text-center align-top"
		Right => "px-4 py-2 text-right align-top"
		_ => "px-4 py-2 text-left align-top"
	}

inline : ReadmeDoc.Inline -> View({})
inline = |i|
	match i {
		Text(s) => Html.text(s)
		Code(s) => Html.el("code", [Html.class("bg-hollow px-1 font-mono text-[0.875em]")], [Html.text(s)])
		Break => Html.el("br", [], [])
		Emph(xs) => Html.el("em", [], xs.map(inline))
		Strong(xs) => Html.el("strong", [], xs.map(inline))
		Link(l) => Html.el("a", [Html.class("link"), Html.attr("href", l.href), Html.attr("rel", "nofollow ugc noopener")], l.content.map(inline))
		Image(m) => {
			size = |name, v| if (v == "") [] else [Html.attr(name, v)]
			# `loading` and `referrerpolicy` before `src`: the browser starts the request at `src` (S-102).
			before = [Html.class("inline max-w-full"), Html.attr("loading", "lazy"), Html.attr("referrerpolicy", "no-referrer")]
			Html.el("img", before.concat(size("width", m.width)).concat(size("height", m.height)).append(Html.attr("alt", m.alt)).append(Html.attr("src", m.src)), [])
		}
	}
