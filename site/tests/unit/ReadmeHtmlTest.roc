import md.Md
import ../../Readme
import ../../ReadmeDoc
import ../../ReadmeHtml

## Slice 325: the raw HTML of a README (S-98, with S-94, S-95, S-96, S-97 on HTML). Nothing is copied as HTML.
## Most tests give `of_blocks` the blocks as the parser gives them, so they pin Talon's rules and not the parser.
ReadmeHtmlTest :: [].{}

ctx : Readme.Ctx
ctx = { owner: "o", repo: "r", tag: "1.0.0", prefixed: Bool.False }

blob = "https://github.com/o/r/blob/1.0.0"

raw = "https://raw.githubusercontent.com/o/r/1.0.0"

opts : Md.Opts
opts = { tables: Bool.True, autolinks: Bool.True, ids: Bool.True, max_depth: 8 }

# The tree of one HTML block, and of one paragraph of inlines.
block : Str -> List(ReadmeDoc.Block)
block = |html| Readme.of_blocks([Md.Block.Html(html)], ctx).blocks

para : List(Md.Inline) -> List(ReadmeDoc.Block)
para = |xs| Readme.of_blocks([Md.Block.Para(xs)], ctx).blocks

# The tree of a text, through the parser with the options of S-94.
parsed : Str -> List(ReadmeDoc.Block)
parsed = |md| Readme.of_blocks(Md.parse(md, opts), ctx).blocks

mt : Str -> Md.Inline
mt = |s| Md.Inline.Text(s)

tag : Str -> Md.Inline
tag = |s| Md.Inline.Html(s)

t : Str -> ReadmeDoc.Inline
t = |s| ReadmeDoc.Inline.Text(s)

one : List(ReadmeDoc.Inline) -> List(ReadmeDoc.Block)
one = |xs| [ReadmeDoc.Block.Para(xs)]

plain : Str -> List(ReadmeDoc.Block)
plain = |s| one([t(s)])

link : Str, List(ReadmeDoc.Inline) -> ReadmeDoc.Inline
link = |href, content| ReadmeDoc.Inline.Link({ href, content })

img : Str, Str, Str, Str -> ReadmeDoc.Inline
img = |src, alt, width, height| ReadmeDoc.Inline.Image({ src, alt, width, height })

strong : List(ReadmeDoc.Inline) -> ReadmeDoc.Inline
strong = |xs| ReadmeDoc.Inline.Strong(xs)

emph : List(ReadmeDoc.Inline) -> ReadmeDoc.Inline
emph = |xs| ReadmeDoc.Inline.Emph(xs)

# ---- the tokens ----

tok_text : Str -> ReadmeHtml.Tok
tok_text = |s| ReadmeHtml.Tok.Text(s)

tok_tag : Bool, Str, List((Str, Str)) -> ReadmeHtml.Tok
tok_tag = |close, name, attrs| ReadmeHtml.Tok.Tag({ close, name, attrs })

# S-98: a tag with its attributes and its close tag; the references of a value are decoded.
expect ReadmeHtml.tokens("<a href=\"?a=1&amp;b=2\">t</a>") == [tok_tag(Bool.False, "a", [("href", "?a=1&b=2")]), tok_text("t"), tok_tag(Bool.True, "a", [])]

# S-98: quoted with `'`, and not quoted.
expect ReadmeHtml.tokens("<img src=x.png alt='a \"b\"'>") == [tok_tag(Bool.False, "img", [("src", "x.png"), ("alt", "a \"b\"")])]

# The texts of the tokens, joined, and the count of tags.
texts : Str -> Str
texts = |html| ReadmeHtml.tokens(html).fold(
	"",
	|a, k| match k {
		Text(s) => a.concat(s)
		Tag(_) => a
	},
)

tag_count : Str -> U64
tag_count = |html| ReadmeHtml.tokens(html).count_if(
	|k| match k {
		Tag(_) => Bool.True
		Text(_) => Bool.False
	},
)

# S-98: comments give nothing, closed or open.
expect texts("a<!-- <b> x -->b") == "ab" and tag_count("a<!-- <b> x -->b") == 0
expect texts("a<!-- x <script>") == "a" and tag_count("a<!-- x <script>") == 0

# S-98: the content of a dropped element gives nothing.
expect texts("a<script>x<b>y</script>b") == "ab"

# ---- tags with no effect, and dropped elements ----

# S-98: every other tag is dropped, and the text around it stays. Each other attribute is dropped.
expect block("<div class=\"x\" style=\"color:red\" onclick=\"a()\" align=\"center\">a<span>b</span></div>") == plain("ab")
expect para([mt("a"), tag("<span onmouseover=\"x\">"), mt("b"), tag("</span>"), mt("c")]) == plain("abc")
expect block("<object data=x></object><embed src=x><form action=x><input></form><meta http-equiv=refresh><base href=x>ok") == plain("ok")

# S-98: the content of these elements is dropped, also with another letter case.
dropped = ["script", "style", "iframe", "template", "textarea", "title", "noscript", "svg", "math", "object", "SCRIPT", "Style", "IFrame"]

expect dropped.all(|e| block("a<${e} src=\"x\">alert(1) <img src=x></${e}>b") == plain("ab"))

# S-98: a block of only a dropped element gives no block.
expect block("<script>x</script>") == [] and block("<p>ok</p>") == plain("ok")

# S-98: an open dropped element drops the rest of the block.
expect block("a<script>alert(1)") == plain("a")

# S-98: in a paragraph the text between two inline tags is text and stays, as text.
expect para([tag("<script>"), mt("x"), tag("</script>")]) == plain("x")
expect parsed("a <script>alert(1)</script> b\n") == plain("a alert(1) b")

# S-98: a comment, closed or open.
expect block("a<!-- <script>x</script> -->b") == plain("ab")
expect block("a<!-- x") == plain("a")
expect para([mt("a"), tag("<!-- c -->"), mt("b")]) == plain("ab")

# S-98: `<a` at the end of the text is no link, and the text before it stays.
starts : List(ReadmeDoc.Block), Str -> Bool
starts = |blocks, start| match blocks {
	[Para([Text(s)])] => s.starts_with(start)
	_ => Bool.False
}

expect starts(block("see <a"), "see")
expect starts(block("see <a href=\"javascript:x\""), "see")

# ---- links ----

# S-98: `<a href>` sets the link up to the close tag.
expect para([tag("<a href=\"https://a.example/\">"), mt("t"), tag("</a>"), mt(" u")]) == one([link("https://a.example/", [t("t")]), t(" u")])

# S-98, S-95: the address of `<a>` passes the link rule.
expect block("<a href=\"docs/a.md\">t</a>") == one([link("${blob}/docs/a.md", [t("t")])])
expect block("<a href=\"#Install\">t</a>") == one([link("#readme-Install", [t("t")])])
expect block("<a href=\"javascript:x\">t</a>") == plain("t")
expect block("<a href=\"data:text/html,x\">t</a>") == plain("t")
expect block("<a href=\"vbscript:x\">t</a>") == plain("t")
expect block("<a href=\"//evil.example\">t</a>") == plain("t")
expect block("<A HREF=\"JavaScript:x\">t</A>") == plain("t")
expect block("<a href='javascript:x'>t</a>") == plain("t")
expect block("<a href=javascript:x>t</a>") == plain("t")
expect block("<a name=\"x\">t</a>") == plain("t")

# S-98: the references are decoded before S-95.
evil = ["&#106;avascript:x", "&#x6A;avascript:x", "&#x6a;avascript:x", "&#0000106;avascript:x", "javascript&#58;x", "java&#9;script:x", "java&#x0A;script:x", "&#32;javascript:x", "&#47;&#47;evil.example", "&#92;&#92;evil.example", "https://a.example/a&#32;b", "https://a.example/a&nbsp;\u(20)b"]

expect evil.all(|href| block("<a href=\"${href}\">t</a>") == plain("t")) and block("<a href=\"&#104;ttps://a.example/\">t</a>") == one([link("https://a.example/", [t("t")])])

# S-98: `&amp;` in an address is `&`.
expect block("<a href=\"https://a.example/?a=1&amp;b=2\">t</a>") == one([link("https://a.example/?a=1&b=2", [t("t")])])

expect match block("<a href=\"?a=1&amp;b=2\">t</a>") {
	[Para([Link(l)])] => l.href.starts_with(blob) and l.href.ends_with("?a=1&b=2") and l.content == [t("t")]
	_ => Bool.False
}

# S-94, F12: no link in a link: `<a>` in `<a>`, a Markdown link or a bare URL in `<a href>`, `<a>` in a Markdown link.
a_open = tag("<a href=\"https://a.example/\">")

md_link : Str, List(Md.Inline) -> Md.Inline
md_link = |dest, content| Md.Inline.Link({ dest, title: "", content, auto: No })

expect para([a_open, tag("<a href=\"https://b.example/\">"), mt("x"), tag("</a>"), tag("</a>")]) == one([link("https://a.example/", [t("x")])])
expect para([a_open, md_link("https://b.example/", [mt("x")]), tag("</a>")]) == one([link("https://a.example/", [t("x")])])
expect para([md_link("https://a.example/", [tag("<a href=\"https://b.example/\">"), mt("x"), tag("</a>")])]) == one([link("https://a.example/", [t("x")])])
expect parsed("<span></span><a href=\"https://a.example/\">see https://b.example</a>\n") == one([link("https://a.example/", [t("see https://b.example")])])

# ---- styles ----

# S-98: `<strong>` and `<b>`, `<em>` and `<i>`, `<code>`.
expect para([tag("<b>"), mt("t"), tag("</b>")]) == one([strong([t("t")])])
expect para([tag("<strong>"), mt("t"), tag("</strong>")]) == one([strong([t("t")])])
expect para([tag("<i>"), mt("t"), tag("</i>")]) == one([emph([t("t")])])
expect para([tag("<em>"), mt("t"), tag("</em>")]) == one([emph([t("t")])])
expect para([tag("<code>"), mt("t"), tag("</code>")]) == one([ReadmeDoc.Inline.Code("t")])
expect block("<b>t</b>") == one([strong([t("t")])])

# S-98: with no close tag the style goes to the end of the paragraph, not into the next one.
expect Readme.of_blocks([Md.Block.Para([mt("a"), tag("<em>"), mt("b")]), Md.Block.Para([mt("c")])], ctx).blocks == [ReadmeDoc.Block.Para([t("a"), emph([t("b")])]), ReadmeDoc.Block.Para([t("c")])]

# S-98: a close tag with no open tag is dropped.
expect para([mt("a"), tag("</b>"), mt("c")]) == plain("ac")

# S-98: tags that overlap.
expect para([tag("<b>"), tag("<i>"), mt("x"), tag("</b>"), tag("</i>")]) == one([strong([emph([t("x")])])])

# S-94: a style inside the same style adds no element, also between HTML and Markdown.
expect para([Md.Inline.Strong([tag("<b>"), mt("x"), tag("</b>")])]) == one([strong([t("x")])])
expect block("<em><i>x</i></em>") == one([emph([t("x")])])

# S-98: `<br>` is a line break, in each form.
expect ["<br>", "<br/>", "<br />", "<BR>"].all(|br| para([mt("a"), tag(br), mt("b")]) == one([t("a"), ReadmeDoc.Inline.Break, t("b")]))
expect block("a<br>b") == one([t("a"), ReadmeDoc.Inline.Break, t("b")])

# ---- images ----

# S-98, S-103: of `<img src=x onerror=alert(1)>` only the image stays.
expect block("<img src=x onerror=alert(1)>") == one([img("${raw}/x", "", "", "")])
expect para([tag("<img src=x onerror=alert(1)>")]) == one([img("${raw}/x", "", "", "")])

# S-98, S-96: the logo in a centred paragraph.
expect block("<p align=\"center\"><img src=\"logo.png\" width=\"200\"></p>") == one([img("${raw}/logo.png", "", "200", "")])

# S-98: the same through the parser, with line ends between the tags.
has_image : List(ReadmeDoc.Block) -> Bool
has_image = |blocks| blocks.any(
	|b| match b {
		Para(xs) => xs.contains(img("${raw}/logo.png", "L", "", "40"))
		_ => Bool.False
	},
)

expect has_image(parsed("<p align=\"center\">\n  <img src=\"logo.png\" alt=\"L\" height=\"40\">\n</p>\n"))

# S-98: `width` and `height` are 1 to 4 digits, else they are left out.
sized : Str, Str -> Bool
sized = |w, kept| block("<img src=\"x.png\" width=\"${w}\" height=\"${w}\">") == one([img("${raw}/x.png", "", kept, kept)])

expect sized("1", "1") and sized("9999", "9999")
expect sized("7", "7") and sized("99999", "") and sized("10000", "")
expect sized("7", "7") and sized("100%", "") and sized("20px", "") and sized("-1", "") and sized("", "") and sized("1;x", "")

# S-98: the references of an attribute value: `amp`, `lt`, `gt`, `quot`, `apos`, `nbsp`, `copy` and the numeric ones.
expect block("<img src=\"x.png\" alt=\"say &quot;hi&quot;\">") == one([img("${raw}/x.png", "say \"hi\"", "", "")])
expect block("<img src=\"x.png\" alt=\"&amp;&lt;&gt;&apos;&nbsp;&copy;&#65;&#x42;\">") == one([img("${raw}/x.png", "&<>'\u(a0)\u(a9)AB", "", "")])

# S-98: another reference stays as written, and a reference is decoded one time.
expect block("<img src=\"x.png\" alt=\"&foo; &amp;lt; & &amp\">") == one([img("${raw}/x.png", "&foo; &lt; & &amp", "", "")])

# S-98: the quote rules of HTML: `>` and the other quote are part of a quoted value.
expect block("<img alt='a>b \"c\"' src=\"x.png\">") == one([img("${raw}/x.png", "a>b \"c\"", "", "")])
expect block("<img alt=\" onerror=alert(1) \" src=\"x.png\">") == one([img("${raw}/x.png", " onerror=alert(1) ", "", "")])

# S-98, S-96: the address of `<img>` passes the image rule.
expect block("<img src=\"http://a.example/x.png\" alt=\"A\">") == one([link("http://a.example/x.png", [t("A")])])
expect block("<img src=\"data:image/png;base64,AAAA\" alt=\"A\">") == plain("A")
expect block("<img src=\"javascript:x\" alt=\"A\">") == plain("A")
expect block("<img src=\"&#106;avascript:x\" alt=\"A\">") == plain("A")
expect block("<img src=\"https://github.com/a/b/raw/main/x.png\">") == one([img("https://raw.githubusercontent.com/a/b/main/x.png", "", "", "")])

# S-96: an image in `<a href>` keeps the link.
expect block("<a href=\"https://a.example/\"><img src=\"x.png\" alt=\"A\"></a>") == one([link("https://a.example/", [img("${raw}/x.png", "A", "", "")])])

# ---- text and headings ----

# S-98: block text has its references decoded.
expect block("<p>&amp;&lt;script&gt; &quot;&apos; &#65;&#x42; &foo;</p>") == plain("&<script> \"' AB &foo;")

# S-98, S-94: a carriage return from a reference is a space.
expect block("<p>a&#13;b</p>") == plain("a b")

heading : U8, Str -> ReadmeDoc.Block
heading = |level, s| ReadmeDoc.Block.Heading({ level, id: "", content: [t(s)] })

# S-98, S-97: `<h1>` to `<h6>` give a heading with no id, one level down.
expect block("<h1>a</h1><h2>b</h2><h3>c</h3><h4>d</h4><h5>e</h5><h6>f</h6>") == [heading(2, "a"), heading(3, "b"), heading(4, "c"), heading(5, "d"), heading(6, "e"), heading(6, "f")]

# S-98: an id of raw HTML is dropped.
expect block("<h1 id=\"app\" class=\"x\">T</h1>") == [heading(2, "T")]

# S-98: the rest gives one paragraph for each part between headings.
expect block("<p>before</p><h1>T</h1><p>after</p>") == [ReadmeDoc.Block.Para([t("before")]), heading(2, "T"), ReadmeDoc.Block.Para([t("after")])]

# ---- white space in block text (Q-325-18) ----

# S-98: each run of white space, line ends too, is one space.
expect block("<p>a \t\r\n  b\nc</p>") == plain("a b c")

# S-98: no white space at the start or the end of a paragraph, also inside a style.
expect block("<p>\n  a\n</p>\n") == plain("a")
expect block("<p> <b> a </b> </p>") == one([strong([t("a")])])

# S-98: none at the start or the end of a heading, and the white space between tags gives no paragraph.
expect block("<p>a</p>\n<h1>\n  T  U\n</h1>\n<p>b</p>") == [ReadmeDoc.Block.Para([t("a")]), heading(2, "T U"), ReadmeDoc.Block.Para([t("b")])]
expect block("\n<h1>T</h1>\n\n  <h2>U</h2>\n") == [heading(2, "T"), heading(3, "U")]

# S-98: a part of only white space gives no paragraph.
expect block("<p>  </p>\n <div>\n</div>\n") == [] and block("<p> a </p>") == plain("a")

# S-98: the white space between two inline elements is one space.
expect block("<b>a</b>\n   <i>c</i>") == one([strong([t("a")]), t(" "), emph([t("c")])])

# S-98: a dropped tag or a comment does not make two spaces of one run.
expect block("a <span> </span> b") == plain("a b")
expect block("a <!-- c --> b") == plain("a b")

# S-98: the logo through the parser, with line ends between the tags: the image only, with no space.
expect parsed("<p align=\"center\">\n  <img src=\"logo.png\" alt=\"L\" height=\"40\">\n</p>\n") == one([img("${raw}/logo.png", "L", "", "40")])

# S-96, Q-325-19: `<img>` that is not shown, with no alt, gives nothing.
expect block("a<img src=\"http://a.example/x.png\">b") == plain("ab")
expect block("a<img src=\"data:image/png;base64,AAAA\" alt=\"\">b") == plain("ab")

# ---- a tag that is still open at the end (Q-325-21) ----

# S-98: the open tag is dropped, and the text before it stays.
expect block("see <a") == plain("see")
expect block("see <a href=\"javascript:x\"") == plain("see")
expect block("see <a href=\"https://a.example/\"") == plain("see")
expect block("see <img src=\"x.png") == plain("see")
expect block("see <img src=x.png alt='a>b") == plain("see")
expect block("<p>see</p><script") == plain("see")
