app [main!] {
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
}

## `mdonly <markdown> ids|noids|slug`: only `Md.parse` of the released package, to know where the time goes (growth-md.mjs).
import md.Md

main! = |args| {
	mode = args.get(1) ?? "ids"
	blocks = Md.parse(args.get(0) ?? "", { ..Md.default, ids: mode == "ids", max_depth: 8 })
	echo!("${blocks.len().to_str()}\n")
	Ok({})
}
