import lib.Facet

FacetTest :: [].{}

# Tests of site/lib/Facet.roc: rules S-70 to S-73. The golden values are the output of research/site-design/facet.mjs, in tenths of a unit
# (site/tests/tools/gen_facet_golden.mjs prints them). 2 names of each kind.

expect Facet.facets(Package, "lukewilliamboswell/roc-parser") == [
	{ points: [(1000, 1000), (170, 1000), (613, 836)], paint: "fill-fold stroke-fold" },
	{ points: [(1000, 1000), (328, 715), (636, 790)], paint: "fill-wing stroke-wing" },
	{ points: [(1000, 1000), (169, 520), (799, 666)], paint: "fill-feather stroke-feather" },
	{ points: [(1000, 1000), (681, 469), (878, 546)], paint: "fill-beak stroke-beak" },
	{ points: [(1000, 1000), (824, 343), (1000, 490)], paint: "fill-feather stroke-feather" },
]

expect Facet.facets(Package, "roc-lang/path") == [
	{ points: [(1000, 1000), (20, 1000), (596, 853)], paint: "fill-beak stroke-beak" },
	{ points: [(1000, 1000), (154, 692), (712, 767)], paint: "fill-feather stroke-feather" },
	{ points: [(1000, 1000), (510, 604), (801, 763)], paint: "fill-fold stroke-fold" },
	{ points: [(1000, 1000), (556, 471), (813, 536)], paint: "fill-wing stroke-wing" },
	{ points: [(1000, 1000), (697, 249), (1000, 640)], paint: "fill-feather stroke-feather" },
]

expect Facet.facets(Platform, "roc-lang/basic-cli") == [
	{ points: [(670, 760), (0, 1000), (200, 660)], paint: "fill-amber stroke-amber" },
	{ points: [(670, 760), (200, 660), (470, 310)], paint: "fill-amber-deep stroke-amber-deep" },
	{ points: [(670, 760), (470, 310), (1000, 40)], paint: "fill-amber-light stroke-amber-light" },
	{ points: [(670, 760), (1000, 40), (1000, 1000)], paint: "fill-amber-fold stroke-amber-fold" },
	{ points: [(670, 760), (1000, 1000), (0, 1000)], paint: "fill-amber-light stroke-amber-light" },
]

expect Facet.facets(Platform, "lukewilliamboswell/roc-signals") == [
	{ points: [(790, 630), (0, 1000), (220, 660)], paint: "fill-amber-deep stroke-amber-deep" },
	{ points: [(790, 630), (220, 660), (500, 210)], paint: "fill-amber-light stroke-amber-light" },
	{ points: [(790, 630), (500, 210), (1000, 160)], paint: "fill-amber-fold stroke-amber-fold" },
	{ points: [(790, 630), (1000, 160), (1000, 1000)], paint: "fill-amber stroke-amber" },
	{ points: [(790, 630), (1000, 1000), (0, 1000)], paint: "fill-amber-fold stroke-amber-fold" },
]

expect Facet.facets(App, "lukewilliamboswell/roc-blueprint/blueprint-sbom") == [
	{ points: [(1000, 1000), (1000, 390), (620, 550)], paint: "fill-tool-mid stroke-tool-mid" },
	{ points: [(1000, 390), (520, 130), (620, 550)], paint: "fill-tool stroke-tool" },
	{ points: [(520, 130), (40, 910), (620, 550)], paint: "fill-tool-light stroke-tool-light" },
]

expect Facet.facets(App, "karakatiza666/roc-boink/boink") == [
	{ points: [(1000, 1000), (1000, 330), (660, 590)], paint: "fill-tool-mid stroke-tool-mid" },
	{ points: [(1000, 330), (590, 100), (660, 590)], paint: "fill-tool stroke-tool" },
	{ points: [(590, 100), (140, 840), (660, 590)], paint: "fill-tool-light stroke-tool-light" },
]

# S-73: the name is made lower case first, so one mark for each letter case.
expect Facet.facets(Package, "Roc-Lang/PATH") == Facet.facets(Package, "roc-lang/path")
expect Facet.facets(App, "Karakatiza666/ROC-boink/Boink") == Facet.facets(App, "karakatiza666/roc-boink/boink")

# S-71: the number of facets: 4 or 5 feathers, 5 of a platform, 3 of a tool, none for an unknown kind.
expect Facet.facets(Platform, "any/name").len() == 5
expect Facet.facets(App, "any/name").len() == 3
expect Facet.facets(Unknown, "any/name") == []
expect [4, 5].contains(Facet.facets(Package, "any/name").len())
