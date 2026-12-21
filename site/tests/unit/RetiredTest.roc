import lib.Catalog
import lib.Search
import records.Release
import records.Artifact
import Fx
import RealRows

RetiredTest :: [].{}

# Tests of the retired groups (slice 333, Design Q738): site rules S-111 and S-112, and the changes of S-6, S-9, S-18, S-19. W0, all pure.
# Fixtures: the real shape of roc-graph-layout (a bare group `{v}/` that the operator yanked, next to the groups `{v}/layout-` and `{v}/mermaid-`), and the real rows of roc-blueprint (`ir-{v}/` and `core-{v}/` inside the platform).
# C3c, C3d and C3e are the site test cases of docs/slices/333-hide-and-remove.md (A.3).

gl = "lukewilliamboswell/roc-graph-layout"

gl_base = "github.com/lukewilliamboswell/roc-graph-layout/releases/download/"

bp = "lukewilliamboswell/roc-blueprint"

row_of : U64, Str, Str, Str, Str -> Release.Row
row_of = |log, tail, series, version, hash| RealRows.row(log, "${gl_base}{v}/${tail}", series, version, hash, gl, 1790000000000 + log, Err(None), "https://${gl_base}${version}/${tail}${hash}.tar.zst")

## The bare group (log 48, 53) with the real log indexes, not yanked.
bare_rows : List(Release.Row)
bare_rows = [row_of(48, "", "0.1", "0.1.0", "GlBare010"), row_of(53, "", "0.2", "0.2.0", "GlBare020")]

layout_rows : List(Release.Row)
layout_rows = [row_of(456, "layout-", "0.3", "0.3.0", "GlLayout030"), row_of(465, "layout-", "0.4", "0.4.0", "GlLayout040")]

mermaid_rows : List(Release.Row)
mermaid_rows = [row_of(460, "mermaid-", "0.3", "0.3.0", "GlMermaid030")]

## A package of another repository, with a dep on the bare group of roc-graph-layout (S-18), and a dep on its `layout-` group.
user_rows : List(Release.Row)
user_rows = [
	RealRows.row(900, "github.com/acme/user/releases/download/{v}/", "1", "1.0.0", "UserHash100", "acme/user", 1791000000000, Err(None), "https://github.com/acme/user/releases/download/1.0.0/UserHash100.tar.zst"),
]

user_art : Artifact.Row
user_art = RealRows.art(
	"UserHash100",
	Package,
	["User"],
	[],
	100,
	[
		RealRows.dep("old", "GlBare020", "${gl_base}{v}/", "0.2.0", "https://${gl_base}0.2.0/GlBare020.tar.zst", Bool.False),
		RealRows.dep("lay", "GlLayout040", "${gl_base}{v}/layout-", "0.4.0", "https://${gl_base}0.4.0/GlLayout040.tar.zst", Bool.False),
	],
)

build : List(Release.Row) -> Catalog.Data
build = |rows| Catalog.build({ old: Catalog.empty, releases: rows, repos: [], fetched: [user_art].concat(RealRows.artifacts) })

retired_all : Catalog.Data
retired_all = build(bare_rows.map(Fx.operator_yank).concat(layout_rows).concat(mermaid_rows).concat(user_rows))

## The same rows with the bare group not yanked: the control of the tests.
live_all : Catalog.Data
live_all = build(bare_rows.concat(layout_rows).concat(mermaid_rows).concat(user_rows))

# ---- C3c, S-111, S-112: a package with operator yanks only is no package ----

# C3c, S-112: roc-graph-layout (bare) has only operator yanks: it is no package. The two prefixed packages and the user stay.
expect Fx.names(retired_all) == ["acme/user", "${gl}/layout", "${gl}/mermaid"]

# C3c (control): with no yank the bare package is there, and 3 packages of the repository.
expect Fx.names(live_all) == ["acme/user", "${gl}", "${gl}/layout", "${gl}/mermaid"]

# C3c, S-112: `find` gives `NotFound` for the bare name, also with another letter case. The page and the API path then answer 404 (e2e).
expect Catalog.find(retired_all, gl).map_ok(|p| p.key) == Err(NotFound)
expect Catalog.find(retired_all, "LukeWilliamBoswell/ROC-Graph-Layout").map_ok(|p| p.key) == Err(NotFound)

# C3c, S-112: the other packages of the repository are found.
expect Catalog.find(retired_all, "${gl}/layout").map_ok(|p| p.key) == Ok("${gl}/layout")

# C3c, S-9, S-112: the retired package is not a sibling. layout and mermaid see only each other.
expect Fx.get(retired_all, "${gl}/layout").siblings == ["${gl}/mermaid"]
expect Fx.get(retired_all, "${gl}/mermaid").siblings == ["${gl}/layout"]

# C3c (control), S-9: not retired, the bare package is a sibling.
expect Fx.get(live_all, "${gl}/layout").siblings == [gl, "${gl}/mermaid"]

# C3c, S-18, S-112: a dep on the retired group has no link (`Err(NoPage)`); the dep on a live group keeps its link. The order of the deps is the order of the artifact.
expect (
	{
		p = Fx.get(retired_all, "acme/user")
		Catalog.dependencies(retired_all, p).map(|d| (d.name, d.link))
	} == [(gl, Err(NoPage)), ("${gl}/layout", Ok("/packages/lukewilliamboswell/roc-graph-layout/layout"))]
)

# C3c (control), S-18: not retired, the same dep links to the page of the bare package (any state).
expect (
	{
		p = Fx.get(live_all, "acme/user")
		Catalog.dependencies(live_all, p).map(|d| d.link)
	} == [Ok("/packages/lukewilliamboswell/roc-graph-layout"), Ok("/packages/lukewilliamboswell/roc-graph-layout/layout")]
)

# C3c, S-19, S-112: the retired package is not a user of anything, and the used-by list of a live package has no retired name.
expect Catalog.used_by(retired_all, Fx.get(retired_all, "${gl}/layout")).map(|p| p.key) == ["acme/user"]

# C3c, S-30, S-112: the search and the counts do not have the retired package: 3 listed packages, and a search for the name finds the 2 prefixed packages only.
expect retired_all.entries.keep_if(Catalog.listed).len() == 3
expect (
	{
		found = Search.run(retired_all, { ..Search.default_query, q: "graph" })
		keys = found.items.map(|p| p.key)
		(keys.len(), keys.contains("${gl}/layout"), keys.contains("${gl}/mermaid"), keys.contains(gl), found.counts.all)
	} == (2, Bool.True, Bool.True, Bool.False, 2)
)

# ---- S-111: when is a group retired ----

# S-111: each release must be yanked. One operator yank of 2 releases of the group does not retire it: the package is Gone (S-6) and the yanked release stays as a version.
expect (
	{
		data = build([Fx.operator_yank(row_of(48, "", "0.1", "0.1.0", "GlBare010")), row_of(53, "", "0.2", "0.2.0", "GlBare020")])
		p = Fx.get(data, gl)
		(Fx.names(data), p.newest, Fx.versions_of(p))
	} == ([gl], Ok("0.2.0"), ["0.2.0", "0.1.0"])
)

# S-111: the last yank of each release must be by the operator. One release yanked by the author keeps the group (the author gave a reason that the page shows, S-6).
expect (
	{
		data = build([Fx.operator_yank(row_of(48, "", "0.1", "0.1.0", "GlBare010")), Fx.author_yank(row_of(53, "", "0.2", "0.2.0", "GlBare020"))])
		p = Fx.get(data, gl)
		(p.newest, Fx.versions_of(p))
	} == (Err(Gone), ["0.2.0", "0.1.0"])
)

# S-111: a missing `yanked_by` is not `operator` (a Worker from before slice 333, or a release of another source): the group is not retired.
expect (
	{
		data = build(bare_rows.map(Fx.yank))
		p = Fx.get(data, gl)
		(p.newest, Fx.versions_of(p))
	} == (Err(Gone), ["0.2.0", "0.1.0"])
)

# S-111: a value that is not `operator` (R-AP44, a value from the future) does not retire the group.
expect (
	{
		data = build(bare_rows.map(|r| { ..Fx.operator_yank(r), yanked_by: "moderator" }))
		Catalog.find(data, gl).map_ok(|p| p.newest)
	} == Ok(Err(Gone))
)

# S-111: the state of a group is the state of its own releases. A retired group does not retire the other group of the same repository (the `layout-` group is live).
expect (
	{
		data = build(bare_rows.map(Fx.operator_yank).concat(layout_rows))
		p = Fx.get(data, "${gl}/layout")
		(p.newest, Fx.versions_of(p))
	} == (Ok("0.4.0"), ["0.4.0", "0.3.0"])
)

# S-111, S-112: the whole package can have 2 retired groups (2 URL forms of one name), then it is no package.
expect (
	{
		other = RealRows.row(49, "${gl_base}v{v}/", "0.1", "0.1.1", "GlBareV011", gl, 1790000000049, Err(None), "https://${gl_base}v0.1.1/GlBareV011.tar.zst")
		data = build(bare_rows.concat([other]).map(Fx.operator_yank))
		Fx.names(data)
	} == []
)

# ---- C3d, S-6: an author yank of all versions stays Gone ----

# C3d, S-6: all 5 versions of roc-lang/path yanked by the author: the package is Gone, `find` gives it, and the 5 versions stay (the page says why).
expect (
	{
		data = Fx.of_rows(Fx.path_rows.map(Fx.author_yank))
		p = Fx.get(data, "roc-lang/path")
		(Catalog.find(data, "roc-lang/path").is_ok(), p.newest, Catalog.listed(p), Fx.versions_of(p).len())
	} == (Bool.True, Err(Gone), Bool.False, 5)
)

# C3d, S-6: the version rows keep the reason of the author.
expect (
	{
		p = Fx.get(Fx.of_rows(Fx.path_rows.map(Fx.author_yank)), "roc-lang/path")
		p.versions.keep_if(|v| v.state == Yanked("broken")).len()
	} == 5
)

# C3d, S-111: an operator yank of all versions of a package with ONE group (all 5 releases of roc-lang/path, 2 forms) retires the groups that the operator yanked entirely. The pre-release group `{v}-rc1/` of 3.0.0 is withdrawn, not yanked: the package stays with that group.
expect (
	{
		rows = Fx.path_rows.map(|r| if (r.group.contains("-rc1")) r else Fx.operator_yank(r))
		data = Fx.of_rows(rows)
		(Fx.names(data), Fx.versions_of(Fx.get(data, "roc-lang/path")))
	} == (["roc-lang/path"], ["3.0.0"])
)

# ---- C3e, S-112: a retired tag-form group inside a live package ----

# C3e: the platform roc-blueprint has the groups `{v}/`, `ir-{v}/` (log 236) and `core-{v}/` (log 240). The operator yanks the 2 groups: the version list has no row of them. Before: 0.4.0 and a second 0.2.0.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 236 or r.log_index == 240) Fx.operator_yank(r) else r)
		data = Fx.of_rows(rows)
		Fx.versions_of(Fx.get(data, bp))
	} == ["0.15.0", "0.14.1", "0.2.0"]
)

# C3e: the platform stays a platform with the same newest version, kind and siblings, and the catalogue has the same 11 packages.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 236 or r.log_index == 240) Fx.operator_yank(r) else r)
		data = Fx.of_rows(rows)
		p = Fx.get(data, bp)
		(Fx.names(data) == Fx.names(Fx.built), p.newest, p.kind, p.siblings)
	} == (Bool.True, Ok("0.15.0"), Platform, ["${bp}/blueprint-core", "${bp}/blueprint-sbom"])
)

# C3e: no version row is `Yanked`: the retired releases are not shown as yanked rows (S-10), they are not there.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 236 or r.log_index == 240) Fx.operator_yank(r) else r)
		Fx.get(Fx.of_rows(rows), bp).versions.keep_if(|v| v.state != Ok).len()
	} == 0
)

# C3e, S-111: an AUTHOR yank of the same 2 releases keeps the 2 rows, as `Yanked` (the author's reason is shown).
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 236 or r.log_index == 240) Fx.author_yank(r) else r)
		Fx.versions_of(Fx.get(Fx.of_rows(rows), bp))
	} == ["0.15.0", "0.14.1", "0.4.0", "0.2.0", "0.2.0"]
)

# C3e, S-111: a group is retired as a whole. The `{v}/roc-blueprint-core-` group has 2 releases (439, 650); the operator yanks one: no retire, the row stays as `Yanked`.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 439) Fx.operator_yank(r) else r)
		p = Fx.get(Fx.of_rows(rows), "${bp}/blueprint-core")
		(p.newest, Fx.versions_of(p), p.versions.keep_if(|v| v.state != Ok).len())
	} == (Ok("0.15.0"), ["0.15.0", "0.14.1"], 1)
)

# C3e, S-111: the 2 releases of the `blueprint-core` group yanked by the operator retire the group: the package `${bp}/blueprint-core` is no package, and the platform lists it no more as a sibling.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 439 or r.log_index == 650) Fx.operator_yank(r) else r)
		data = Fx.of_rows(rows)
		(Catalog.find(data, "${bp}/blueprint-core").map_ok(|p| p.key), Fx.get(data, bp).siblings)
	} == (Err(NotFound), ["${bp}/blueprint-sbom"])
)

# C3e, S-18, S-112: the platform 0.15.0 depends on `core` (the group `{v}/roc-blueprint-core-`). When that group is retired, the dep shows the name with no link.
expect (
	{
		rows = RealRows.releases.map(|r| if (r.log_index == 439 or r.log_index == 650) Fx.operator_yank(r) else r)
		data = Fx.of_rows(rows)
		Catalog.dependencies(data, Fx.get(data, bp)).keep_if(|d| d.name == "${bp}/blueprint-core").map(|d| d.link)
	} == [Err(NoPage)]
)
