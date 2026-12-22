app [main!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
}

import ReadmeDoc
import Readme
import ReadmeView
import html.Html

main! = |_args| {
	doc = Readme.doc("# A\n\n- x\n  > q **b**\n", { owner: "o", repo: "r", tag: "1" })
	echo!(Html.render(ReadmeView.view(doc), {}))
	Ok({})
}

ctx : Readme.Ctx
ctx = { owner: "o", repo: "r", tag: "1.0" }

expect {
	doc = Readme.doc("# A\n", ctx)
	doc.blocks == [ReadmeDoc.Block.Heading({ level: 2, id: "readme-a", content: [ReadmeDoc.Inline.Text("A")] })]
}

# S-95, S-96: the refused and the changed addresses.
expect ["javascript:alert(1)", "JavaScript:x", "java\tscript:x", " javascript:x", "data:text/html,x", "vbscript:x", "//evil.example", "\\\\evil.example", "https:evil", "x:y", "a b", "", "#"].all(|d| Readme.link(ctx, d) == Err(NoLink))
expect Readme.link(ctx, "../../x/./y.md?q=1#z") == Ok("https://github.com/o/r/blob/1.0/x/y.md?q=1#z")
expect Readme.link(ctx, "a/%2E%2e/%2e%2E/b") == Ok("https://github.com/o/r/blob/1.0/b")
expect Readme.link(ctx, "#Install") == Ok("#readme-Install")
expect Readme.image(ctx, "http://a.example/x.png") == Err(NoImage)
expect Readme.image(ctx, "./x.png") == Ok("https://raw.githubusercontent.com/o/r/1.0/x.png")

# The second line of defence: the view with data that passed no Talon rule.
expect {
	bad = { blocks: [ReadmeDoc.Block.Para([ReadmeDoc.Inline.Link({ href: "javascript:x", content: [ReadmeDoc.Inline.Text("<script>")] }), ReadmeDoc.Inline.Image({ src: "\" onerror=\"x", alt: "", width: "", height: "" })])], cut: Bool.False, source: "" }
	html = Html.render(ReadmeView.view(bad), {})
	!html.contains("javascript:") and !html.contains("<script>") and html.contains("src=\"&quot; onerror=&quot;x\"")
}
