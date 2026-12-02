app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	parser: "https://github.com/lukewilliamboswell/roc-parser/releases/download/7.0.0/AQYo9jyEyvvZDqbburZzjF2v1H2Ei1PSsipXYeQypWyh.tar.zst",
	semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst",
	hdr: "https://github.com/Karakatiza666/roc-app-header/releases/download/0.1.1/Ev4sYWkY8XDbQsPxtaaXZaARYjH9KS2x2dbmVch2d4qS.tar.zst",
}

import pf.Stdout
import parser.Parser
import semver.Semver
import hdr.Header

main! = |_args| {
    Stdout.line!("Hello, World!")?
    Ok({})
}
