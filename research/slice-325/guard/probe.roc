app [main!] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	lib: "lib/main.roc",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
	records: "../packages/records/main.roc",
}

## `probe <mode> <piece> <count> [<piece> <count> ...]`: the text is each piece `count` times (an argument has at most 128 KiB).
## Modes: `fits` (the guard of site/), `new` (Guard.roc), `md` (only `Md.parse`), `map` (parse and rules), `json` (and the JSON), `page` (and the HTML).
## build.sh copies this file next to the modules of site/.
import Guard
import Readme
import ReadmeView
import html.Html
import md.Md

text_of : List(Str) -> Str
text_of = |args|
	match args {
		[piece, count, .. as rest] => piece.repeat(U64.from_str(count) ?? 1).concat(text_of(rest))
		_ => ""
	}

main! = |args| {
	mode = args.get(0) ?? "page"
	text = text_of(args.drop_first(1))
	size = text.count_utf8_bytes().to_str()
	if mode == "fits" {
		echo!("${size} ${Str.inspect(Readme.fits(text))}\n")
	} else if mode == "new" {
		echo!("${size} ${Str.inspect(Guard.fits(text))} ${Str.inspect(Guard.measure(text))}\n")
	} else {
		blocks = Md.parse(text, Readme.opts)
		if mode == "md" {
			echo!("${size} ${blocks.len().to_str()}\n")
		} else {
			doc = Readme.of_blocks(blocks, { owner: "o", repo: "r", tag: "1.0", prefixed: Bool.False })
			json = if (mode == "map") "" else Encoding.Json.to_str(doc)
			page = if (mode == "page") Html.render(ReadmeView.view(doc), {}) else ""
			echo!("${size} ${doc.blocks.len().to_str()} cut ${Str.inspect(doc.cut)} json ${json.count_utf8_bytes().to_str()} html ${page.count_utf8_bytes().to_str()}\n")
		}
	}
	Ok({})
}
