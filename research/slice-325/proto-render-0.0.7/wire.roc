app [main!] {
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
}

## `wire <markdown>`: the sizes of the two forms of the data, and whether variant B gives the same tree back.
import Readme
import ReadmeWire

main! = |args| {
	doc = Readme.doc(args.get(0) ?? "", { owner: "o", repo: "r", tag: "1.0" })
	ns = ReadmeWire.of_blocks(doc.blocks)
	text = Encoding.Json.to_str(ns)
	back : Try(List(ReadmeWire.Node), _)
	back = Encoding.Json.parse(text)
	same = match back {
		Ok(b) => ReadmeWire.to_blocks(b) == doc.blocks
		Err(_) => Bool.False
	}
	echo!("${if (same) "same" else "DIFFERENT"} A ${Encoding.Json.to_str(doc.blocks).count_utf8_bytes().to_str()} B ${text.count_utf8_bytes().to_str()}\n")
	Ok({})
}
