app [main!] { semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst" }

# Slice 281a test agent: checks that roc-semver 0.2.1 `order_relative_to` gives the semver precedence that IndexTest (R-DI9 order) expects. Not a suite test.
import semver.Semver

lt = |a, b| match (Semver.parse(a), Semver.parse(b)) {
	(Ok(x), Ok(y)) => x.order_relative_to(y) == Before
	_ => Bool.False
}

expect lt("0.26.0-beta.2", "0.26.0-rc.2")
expect lt("0.26.0-rc.2", "0.26.0-rc.10")
expect lt("0.26.0-rc.10", "0.26.0-rc1")
expect lt("0.26.0-rc1", "0.26.0")
expect lt("0.25.9", "0.26.0-beta.2")
expect lt("0.26.0", "0.26.1")

main! = |_args| Ok({})
