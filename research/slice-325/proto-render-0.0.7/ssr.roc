app [main!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
	roc: "nightly-2026-12-16-0107675",
}

## The server half, native: `ssr <markdown> [n]` prints JSON { flags, html, cut, equal }: the flags (the data as JSON), the server render of the
## page from those flags, and whether the JSON round trip of the recursive type is equal. `n` repeats the parse (for a time).
import html.Html
import Page
import Readme
import ReadmeDoc

main! = |args| {
	text = args.get(0) ?? ""
	n = U64.from_str(args.get(1) ?? "1") ?? 1
	var $doc = { blocks: [], cut: Bool.False, source: "" }
	var $i = 0
	while $i < n {
		$doc = Readme.doc(text, { owner: "o", repo: "r", tag: "1.0" })
		$i = $i + 1
	}
	# A text that starts with `{` is the flags as they are: the data with no Talon rule applied.
	flags = if (text.starts_with("{")) text else Encoding.Json.to_str($doc)
	back : Try(ReadmeDoc.Doc, _)
	back = Encoding.Json.parse(flags)
	html = Html.render(Page.view, Page.of_flags(flags))
	echo!(Encoding.Json.to_str({ flags, html, cut: $doc.cut, equal: back == Ok($doc), fits: Readme.fits(text) }))
	Ok({})
}
