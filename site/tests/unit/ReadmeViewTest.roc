import html.Html
import ../../ReadmeDoc
import ../../ReadmeView
import ../../Shell

## Slice 325: the view (4.2, S-100, S-102, S-103) and the CSP (S-102). The class names are a choice of the code,
## so the checks read elements and attribute names. In the HTML of Boink a text and a value have no raw `<` or `>`,
## and a value has no raw `"`.
ReadmeViewTest :: [].{}

render : List(ReadmeDoc.Block) -> Str
render = |blocks| Html.render(ReadmeView.view({ blocks, cut: Bool.False, prefixed: Bool.False, source: "https://github.com/o/r/blob/1.0.0/README.md" }), {})

t : Str -> ReadmeDoc.Inline
t = |s| ReadmeDoc.Inline.Text(s)

p : List(ReadmeDoc.Inline) -> ReadmeDoc.Block
p = |xs| ReadmeDoc.Block.Para(xs)

# The open and close tags of a page: the text between each `<` and the next `>`, with no comments.
tags : Str -> List(Str)
tags = |html|
	html.split_on("<").drop_first(1).map(|part| part.split_on(">").first() ?? "").keep_if(|s| !s.starts_with("!"))

# The open tags of the element `name`, without the name.
open_tags : Str, Str -> List(Str)
open_tags = |html, name| tags(html).keep_if(|s| s == name or s.starts_with("${name} ")).map(|s| s.drop_prefix(name))

found : Str, Str -> Bool
found = |html, name| !open_tags(html, name).is_empty()

# The names of the attributes of all tags: the values are between `"`.
attr_names : Str -> List(Str)
attr_names = |html|
	tags(html).join_map(
		|tag| {
			parts = tag.split_on("\"")
			outside = parts.map_with_index(|part, i| if (i % 2 == 0) part else "")
			Str.join_with(outside, "=").split_on(" ").drop_first(1).map(|w| w.split_on("=").first() ?? "").keep_if(|w| w != "" and w != "/")
		},
	)

# ---- structure ----

table = ReadmeDoc.Block.Table({ aligns: [Left, Right], head: [[t("a")], [t("b")]], rows: [[[t("c")], [t("d")]]] })

# 4.2: a table has an explicit `thead` and `tbody`.
expect {
	html = render([table])
	found(html, "table") and html.contains("<thead") and html.contains("<tbody") and open_tags(html, "th").len() == 2 and open_tags(html, "td").len() == 2 and open_tags(html, "tr").len() == 2
}

list : Bool, Bool, U64 -> ReadmeDoc.Block
list = |ordered, tight, start| ReadmeDoc.Block.Items({ ordered, start, tight, items: [[p([t("a")])], [p([t("b")])]] })

# 4.2: the inlines of a tight list stand in the `li`, with no `p`.
expect {
	html = render([list(Bool.False, Bool.True, 1)])
	found(html, "ul") and open_tags(html, "li").len() == 2 and !found(html, "p") and html.contains(">a</li>")
}

# 4.2: a loose list has a `p` in each item.
expect {
	html = render([list(Bool.False, Bool.False, 1)])
	open_tags(html, "li").len() == 2 and open_tags(html, "p").len() == 2
}

# 4.2: a second block of a tight item is there.
expect {
	html = render([ReadmeDoc.Block.Items({ ordered: Bool.False, start: 1, tight: Bool.True, items: [[p([t("a")]), ReadmeDoc.Block.Code({ lang: "", text: "x" })]] })])
	found(html, "pre") and !found(html, "p") and html.contains("data-copy=\"x\"")
}

# 4.2: an ordered list has its `start`.
expect {
	html = render([list(Bool.True, Bool.True, 3)])
	found(html, "ol") and !found(html, "ul") and html.contains(" start=\"3\"")
}

h : U8, Str -> ReadmeDoc.Block
h = |level, id| ReadmeDoc.Block.Heading({ level, id, content: [t("H")] })

# S-103: the levels 2 to 6 give `h2` to `h6`.
expect {
	html = render([h(2, ""), h(3, ""), h(4, ""), h(5, ""), h(6, "")])
	["h2", "h3", "h4", "h5", "h6"].all(|n| open_tags(html, n).len() == 1)
}

# S-103: the element name never comes from the data: another level is one of the 5 elements (`h6`).
expect {
	html = render([h(1, ""), h(9, "")])
	open_tags(html, "h6").len() == 2 and !found(html, "h1") and !found(html, "h9")
}

# S-97: the id is on the heading, and an empty id gives no `id` attribute.
expect {
	html = render([h(2, "readme-a")])
	html.contains(" id=\"readme-a\"") and attr_names(render([h(2, "")])).all(|n| n != "id") and found(render([h(2, "")]), "h2")
}

# 4.2: the other elements.
expect {
	html = render([ReadmeDoc.Block.Quote([p([ReadmeDoc.Inline.Code("c"), ReadmeDoc.Inline.Break, ReadmeDoc.Inline.Emph([t("e")]), ReadmeDoc.Inline.Strong([t("s")])])]), ReadmeDoc.Block.Rule])
	["blockquote", "p", "code", "br", "em", "strong", "hr"].all(|n| found(html, n))
}

# ---- S-102: links and images ----

# S-102: a link has `rel="nofollow ugc noopener"`.
expect {
	html = render([p([ReadmeDoc.Inline.Link({ href: "https://a.example/?a=1&b=2", content: [t("l")] })])])
	match open_tags(html, "a") {
		[a] => a.contains(" href=\"https://a.example/?a=1&amp;b=2\"") and a.contains(" rel=\"nofollow ugc noopener\"")
		_ => Bool.False
	}
}

# S-102: an image has `loading="lazy"` and `referrerpolicy="no-referrer"`, both before `src`.
expect {
	html = render([p([ReadmeDoc.Inline.Image({ src: "https://a.example/x.png", alt: "A", width: "200", height: "40" })])])
	match open_tags(html, "img") {
		[tag] => {
			before = tag.split_first(" src=").map_ok(|s| s.before) ?? ""
			before.contains(" loading=\"lazy\"") and before.contains(" referrerpolicy=\"no-referrer\"") and tag.contains(" src=\"https://a.example/x.png\"") and tag.contains(" alt=\"A\"") and tag.contains(" width=\"200\"") and tag.contains(" height=\"40\"")
		}
		_ => Bool.False
	}
}

# S-98: an image with no size has no `width` and no `height`.
expect {
	html = render([p([ReadmeDoc.Inline.Image({ src: "https://a.example/x.png", alt: "", width: "", height: "" })])])
	found(html, "img") and attr_names(html).all(|n| n != "width" and n != "height")
}

# ---- S-100: code ----

code_text = "a < b && \"c\" > d\n  </pre><script>x</script>"

escaped = "a &lt; b &amp;&amp; &quot;c&quot; &gt; d\n  &lt;/pre&gt;&lt;script&gt;x&lt;/script&gt;"

# S-100: `<pre><code>` with the text as it is, a small label, and no highlighting.
expect {
	html = render([ReadmeDoc.Block.Code({ lang: "roc", text: code_text })])
	found(html, "pre") and found(html, "code") and html.contains(">a &lt; b &amp;&amp; \"c\" &gt; d\n  &lt;/pre&gt;&lt;script&gt;x&lt;/script&gt;</code></pre>") and html.contains(">roc<")
}

# S-100: the Copy button: `type="button"`, `data-copy` with the exact code, the label span, the wrapper, no handler.
expect {
	html = render([ReadmeDoc.Block.Code({ lang: "roc", text: code_text })])
	match open_tags(html, "button") {
		[b] => b.contains(" type=\"button\"") and b.contains(" data-copy=\"${escaped}\"") and html.contains("data-copy-label") and html.contains("hidden live:block") and attr_names(html).all(|n| !n.starts_with("on"))
		_ => Bool.False
	}
}

# ---- S-103: hostile text in each field ----

evil = "\"><script>alert(1)</script><x a=\""

breakout = "\" onmouseover=\"alert(1)"

hostile : Str -> List(ReadmeDoc.Block)
hostile = |x| {
	inl = [t(x), ReadmeDoc.Inline.Code(x), ReadmeDoc.Inline.Link({ href: x, content: [t(x)] }), ReadmeDoc.Inline.Image({ src: x, alt: x, width: x, height: x })]
	[
		p(inl),
		ReadmeDoc.Block.Heading({ level: 2, id: x, content: inl }),
		ReadmeDoc.Block.Code({ lang: x, text: x }),
		ReadmeDoc.Block.Quote([p(inl)]),
		ReadmeDoc.Block.Items({ ordered: Bool.True, start: 1, tight: Bool.True, items: [[p(inl)]] }),
		ReadmeDoc.Block.Table({ aligns: [Plain], head: [inl], rows: [[inl]] }),
	]
}

safe : Str -> Bool
safe = |html|
	!found(html, "script") and !found(html, "x") and !found(html, "style") and !found(html, "iframe") and attr_names(html).all(|n| !n.starts_with("on") and n != "style" and n != "srcdoc" and n != "a")

# S-103: a README value is only a text or an attribute value.
expect {
	html = render(hostile(evil))
	safe(html) and html.contains("&lt;script&gt;alert(1)") and html.contains("data-copy=\"&quot;&gt;&lt;script&gt;")
}

expect {
	html = render(hostile(breakout))
	safe(html) and html.contains("data-copy=\"&quot; onmouseover=&quot;alert(1)\"") and html.contains("href=\"&quot; onmouseover=&quot;alert(1)\"") and html.contains("alt=\"&quot; onmouseover=&quot;alert(1)\"")
}

# ---- S-102: the CSP ----

# S-102: images from each https host, and nothing else changes.
expect Shell.csp == "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-hashes' 'sha256-tcbDxjMo+xKqM21aCGYbs/QAJqB7yUXC06oPWDapBgc='; img-src 'self' https:; font-src 'self'; connect-src 'self'; manifest-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"
