import lib.Catalog
import records.Release
import records.Artifact
import Fx
import RealRows

DepPrefixTest :: [].{}

# Tests of the names of deps with a version segment in their file prefix (slice 329c, Design Q735): site rules S-17, S-18 and S-19 with V1, V2 and V8 of docs/slices/329-version-in-prefix.md. W0, all pure.
# The strip table is in the tests of `VersionPrefix`. These tests check only that the site uses the strip, with the version of the dep.
# `deps.form` keeps the roc form (the raw file prefix). The releases of the registry have the stable prefix.

nw = "lukewilliamboswell/roc-native-windows"

nw_base = "github.com/lukewilliamboswell/roc-native-windows/releases/download/"

nw_page = "/packages/lukewilliamboswell/roc-native-windows/native-windows"

## The stable package: the group has the stable prefix `roc-native-windows-`, the url has the raw file name.
stable_row : Release.Row
stable_row = RealRows.row(883, "github.com/${nw}/releases/download/{v}/roc-native-windows-", "0.5", "0.5.0", "NwPlatform050", nw, 1797000000000, Err(None), "https://${nw_base}0.5.0/roc-native-windows-0_5_0-NwPlatform050.tar.zst")

## The user. Its version (1.0.0) is not the version of its dep (0.5.0).
user_row : Release.Row
user_row = RealRows.row(900, "github.com/acme/user/releases/download/{v}/", "1", "1.0.0", "UserHash100", "acme/user", 1797000000001, Err(None), "https://github.com/acme/user/releases/download/1.0.0/UserHash100.tar.zst")

## A dep on a file of `repo` with the raw prefix `prefix`.
dep_of : Str, Str, Str -> Artifact.Dep
dep_of = |repo, prefix, version| RealRows.dep("d", "DepHash", "github.com/${repo}/releases/download/{v}/${prefix}", version, "https://github.com/${repo}/releases/download/${version}/${prefix}DepHash.tar.zst", Bool.False)

nw_dep : Artifact.Dep
nw_dep = dep_of(nw, "roc-native-windows-0_5_0-", "0.5.0")

## The catalogue of the stable package and the user with these deps.
build : List(Artifact.Dep) -> Catalog.Data
build = |deps| Catalog.build({
	old: Catalog.empty,
	releases: [stable_row, user_row],
	repos: [],
	fetched: [RealRows.art("UserHash100", Package, ["User"], [], 100, deps)],
})

## The dep views of the user.
views : List(Artifact.Dep) -> List(Catalog.DepView)
views = |deps| {
	data = build(deps)
	Catalog.dependencies(data, Fx.get(data, "acme/user"))
}

names_of : List(Artifact.Dep) -> List(Str)
names_of = |deps| views(deps).map(|d| d.name)

# ---- V8: the version segment is stripped with the version of the dep ----

# S-17, V2, V8: the name of the dep has no version segment. The version of the dep does not change.
expect views([nw_dep]).map(|d| (d.name, d.version)) == [("${nw}/native-windows", "0.5.0")]

# S-18, V8: the dep links to the page of the stable package.
expect views([nw_dep]).map(|d| d.link) == [Ok(nw_page)]

# S-19, V8: the stable package has the user of the dep in `used_by`.
expect (
	{
		data = build([nw_dep])
		Catalog.used_by(data, Fx.get(data, "${nw}/native-windows")).map(|p| p.key)
	} == ["acme/user"]
)

# S-17, V2, V8: a file prefix that is only the version segment gives the bare name `owner/repo`.
expect names_of([dep_of("acme/bare", "0_5_0-", "0.5.0")]) == ["acme/bare"]

# ---- guards: names that do not change ----

# S-17, V1, V8: a segment that is not the version of the dep stays. The second dep has the version of the user (1.0.0) in its prefix: it stays too.
expect (names_of([dep_of(nw, "windows-0_4_0-", "0.5.0"), dep_of(nw, "tools-1_0_0-", "0.2.0")])
	== ["${nw}/windows-0_4_0", "${nw}/tools-1_0_0"])

# S-17, V8: a dep with no version keeps its name, and its version is "".
expect (views([{ ..dep_of(nw, "windows-0_5_0-", "0.5.0"), version: Err(None) }]).map(|d| (d.name, d.version))
	== [("${nw}/windows-0_5_0", "")])

# S-17, S-2, V8: a usual prefix and a bare group keep their names.
expect (names_of([dep_of("lukewilliamboswell/roc-signals", "engine-", "0.10.1"), dep_of("roc-lang/path", "", "1.0.0")])
	== ["lukewilliamboswell/roc-signals/engine", "roc-lang/path"])
