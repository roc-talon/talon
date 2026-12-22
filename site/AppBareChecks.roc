import records.Artifact
import records.Code
import records.Release
import lib.Catalog
import lib.Search
import Api
import Make

## Checks of slice 314c3 (Design Q724, N9) for the modules that the unit tests cannot reach: `Make` (cards, the page of a package, the home counts, the search).
## They run with `roc test checks.roc`. The rules of the catalogue (S-74 to S-76) are in `tests/unit/CatalogTest.roc`.
## An app in a bare file is in the answer member `apps`. Its group has the derived prefix (`.../{v}/joy-`) and its URL is the real one (`.../<hash>.tar.zst`). The site shows it as the tool `owner/repo/joy`, like a tool with a real file prefix.
AppBareChecks :: [].{}

row : U64, Str, Str, Str -> Release.Row
row = |log_index, group_url, version, hash| {
	log_index,
	hash,
	group: group_url,
	series: "0.35",
	version,
	url: "https://github.com/niclas-ahden/joy/releases/download/${version}/${hash}.tar.zst",
	tag: Err(None),
	kind: Err(None),
	roc_version: Err(None),
	repo: Ok("niclas-ahden/joy"),
	published_at: 1_000_000 + log_index,
	yanked: Bool.False,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["poll"],
}

facts : Str, Code.Kind -> Artifact.Row
facts = |hash, kind| { hash, kind, exposed: ["Joy"], platform_hash: Err(None), roc_pin: Err(None), size: 1000, deps: [], target_names: [] }

group = "github.com/niclas-ahden/joy/releases/download/{v}/"

pair : Catalog.Data
pair = Catalog.build({
	old: Catalog.empty,
	releases: Catalog.page_rows({ releases: [row(10, group, "0.35.0", "PlatHash")], apps: [row(11, "${group}joy-", "0.35.0", "AppHash")], repos: [] }),
	repos: [],
	fetched: [facts("PlatHash", Platform), facts("AppHash", App)],
})

only_app : Catalog.Data
only_app = Catalog.build({
	old: Catalog.empty,
	releases: Catalog.page_rows({ releases: [], apps: [row(11, "${group}joy-", "0.35.0", "AppHash")], repos: [] }),
	repos: [],
	fetched: [facts("AppHash", App)],
})

app_of = |data| Catalog.find(data, "niclas-ahden/joy/joy") ?? crash "no app"

plat_of = |data| Catalog.find(data, "niclas-ahden/joy") ?? crash "no platform"

pkg_of = |data, p| Make.pkg(data, p, { now: 2_000_000, urls: Dict.empty(), compat: NothingTested, readme: Absent })

# The install line of the app is the line of a tool with a file prefix: the full name (S-55). `tln tool install owner/repo` is not shown (question Q3 of the slice file).
expect pkg_of(pair, app_of(pair)).install == Ok("tln tool install niclas-ahden/joy/joy")
expect pkg_of(only_app, app_of(only_app)).install == Ok("tln tool install niclas-ahden/joy/joy")
expect pkg_of(pair, plat_of(pair)).install == Ok("tln add --platform niclas-ahden/joy")

# The page of the app: the name, the path, the kind and the words of a tool (S-56, S-59). An app has no header line.
expect pkg_of(pair, app_of(pair)).card.name == "niclas-ahden/joy/joy"
expect pkg_of(pair, app_of(pair)).card.path == "/packages/niclas-ahden/joy/joy"
expect pkg_of(pair, app_of(pair)).card.fact == "Tool"
expect pkg_of(pair, app_of(pair)).card.kind == App
expect pkg_of(pair, app_of(pair)).header_line == Err(Missing)
expect pkg_of(pair, app_of(pair)).card.version == "0.35.0"

# The page of the platform names the app as a sibling with the name `joy` and the kind App, and the page of the app names the platform.
expect pkg_of(pair, plat_of(pair)).siblings.map(|s| (s.name, s.kind, s.path)) == [("joy", App, Ok("/packages/niclas-ahden/joy/joy"))]
expect pkg_of(pair, app_of(pair)).siblings.map(|s| (s.name, s.kind)) == [("joy", Platform)]

# The home page counts the app as a tool: a pair is 1 platform and 1 tool; an app alone is 1 tool.
expect {
	h = Make.home(pair, 2_000_000)
	(h.pkgs, h.plats, h.tools) == (0, 1, 1)
}
expect {
	h = Make.home(only_app, 2_000_000)
	(h.pkgs, h.plats, h.tools) == (0, 0, 1) and h.recent.map(|c| c.name) == ["niclas-ahden/joy/joy"]
}

# The search finds the app by the repository name, by the shown name and under the filter Tools. It is not found under Packages or Platforms.
expect Make.found(only_app, { ..Search.default_query, q: "joy" }, 2_000_000).items.map(|c| c.name) == ["niclas-ahden/joy/joy"]
expect Make.found(only_app, { ..Search.default_query, q: "joy", kind: Tools }, 2_000_000).items.map(|c| (c.name, c.fact)) == [("niclas-ahden/joy/joy", "Tool")]
expect Make.found(only_app, { ..Search.default_query, q: "joy", kind: Packages }, 2_000_000).items == []
expect Make.found(pair, { ..Search.default_query, q: "joy" }, 2_000_000).items.map(|c| c.name) == ["niclas-ahden/joy", "niclas-ahden/joy/joy"]
expect Make.found(pair, { ..Search.default_query, q: "joy" }, 2_000_000).tools == 1

# An answer with no `apps` is as before: the same rows give the same catalogue.
expect Catalog.build({ old: Catalog.empty, releases: Catalog.page_rows({ releases: [row(10, group, "0.35.0", "PlatHash")], apps: [], repos: [] }), repos: [], fetched: [facts("PlatHash", Platform)] }).entries.map(|p| p.name) == ["niclas-ahden/joy"]

# The download links are for packages only: the `urls` of an app have no effect on its page (no header line, no link).
expect {
	urls = Dict.empty().insert(Make.url_key({ name: "niclas-ahden/joy/joy", version: "0.35.0", hash: "AppHash" }), "https://github.com/niclas-ahden/joy/releases/download/0.35.0/AppHash.tar.zst")
	Make.pkg(pair, app_of(pair), { now: 2_000_000, urls, compat: NothingTested, readme: Absent }).header_line == Err(Missing)
}
