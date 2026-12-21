## The pure logic of the Talon website (site/). No platform import: these modules run in the Worker and in the browser.
## Test slice: the rules are S-1 and up, in the doc comments of each module. The tests are in `site/tests/unit/`.
## The registry types are reused from `packages/records` (Release, Artifact, Closure, Code, Id).
package
	[Catalog, CompatView, Docs, Facet, Paths, Search, Words]
	{
		records: "../../packages/records/main.roc",
		semver: "https://github.com/Karakatiza666/roc-semver/releases/download/0.2.1/6BPnjRNpioc4pS8vxuiYDV3kNi13wMC6emA4qiPHK75L.tar.zst",
	}
