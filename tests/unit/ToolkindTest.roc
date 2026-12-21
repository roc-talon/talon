import lib.ToolKind
import records.Release

ToolkindTest :: [].{}

# Slice 314b (docs/slices/314b-tool-kind.md, Design Q723; CLI R-T10, R-X1, R-PT4; Registry R-AP1). Pure: which app `tln tool install owner/repo`, `tln x owner/repo` and `tln add --tool owner/repo` take, from the kind of each release row.
# Red now: `ToolKind.choose`, `line` and `several_failure` are `crash "todo"`. The names are real shapes (joy: the platform and the app are 2 bundles of one release; roc-boink: apps with a file prefix).

h1 = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h2 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h3 = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h4 = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

h5 = "2B3sC6U2dWkVUK2VY2gJS5Wej9YCDo3ZYq2e7tMWUCNp"

h6 = "2CLmeph6kVSdi6orXdVymPEDaudFDtB28sm3zpnsvmGN"

# One row of the R-AP1 answer of acme/qux. `prefix` is the file prefix of the bundle (`""` for none). The group of a prefixed package ends with its prefix (Registry R-AP15). `ms` is the time of the release in milliseconds.
row : _, _, _, _, _, _ -> Release.Row
row = |prefix, hash, version, kind, yanked, ms| {
	log_index: ms // 1000,
	hash,
	group: "github.com/acme/qux/releases/download/{v}/${prefix}",
	series: "1",
	version,
	url: "https://github.com/acme/qux/releases/download/${version}/${prefix}${hash}.tar.zst",
	tag: Ok(version),
	roc_version: Err(None),
	repo: Ok("acme/qux"),
	published_at: ms,
	yanked,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["webhook"],
	kind,
}

# K8 (R-T10, R-X1): a bare app always wins the name `owner/repo`. Today `pick` takes the newest URL form, so a newer prefixed app would win.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.False, 1000)] }) == Bare

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 5000)] }) == Bare

# K8: the bare app beside a bare platform of another version, and an app with a prefix: still the bare app.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.False, 1000), row("", h2, "1.1.0", Ok(Platform), Bool.False, 2000), row("engine-", h3, "1.1.0", Ok(App), Bool.False, 2000)] }) == Bare

# K8: a row whose kind is not known does not stop a known bare app (the bare app wins whatever the other rows are).
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.False, 1000), row("engine-", h2, "1.0.0", Err(None), Bool.False, 1000)] }) == Bare

# K9 (Q314-2): no bare app and the apps have one prefix: the full name of that prefix. The joy shape: a bare platform and an app `joy-<hash>`.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Platform), Bool.False, 1000), row("joy-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/joy")

# K9: a bare package beside the app, a repo with only the app, and `roc-` in the prefix (the shown name of R-ID3).
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

expect ToolKind.choose({ name: "acme/qux", rows: [row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("roc-sbom-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/sbom")

# K9: many versions of the apps of one prefix are one name.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000), row("engine-", h3, "1.1.0", Ok(App), Bool.False, 2000), row("engine-", h4, "1.2.0", Ok(App), Bool.False, 3000)] }) == Prefixed("acme/qux/engine")

# K9: a prefix with a package and no app is not a name (an app of the prefix `lib-` does not exist).
expect ToolKind.choose({ name: "acme/qux", rows: [row("lib-", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

# K10 (Q314-2): no bare app and apps with 2 or more prefixes: all full names, each once, in byte order (the rows are not in that order).
expect ToolKind.choose({ name: "acme/qux", rows: [row("helper-", h1, "1.0.0", Ok(App), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 2000), row("helper-", h3, "1.1.0", Ok(App), Bool.False, 3000)] }) == Several(["acme/qux/engine", "acme/qux/helper"])

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Platform), Bool.False, 1000), row("b-", h2, "1.0.0", Ok(App), Bool.False, 1000), row("a-", h3, "1.0.0", Ok(App), Bool.False, 1000), row("c-", h4, "1.0.0", Ok(App), Bool.False, 1000)] }) == Several(["acme/qux/a", "acme/qux/b", "acme/qux/c"])

# K11 (R-T10): the kinds are known and no row is an app: `NoApp`, which is the failure of today with no download of a bundle.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000)] }) == NoApp

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Platform), Bool.False, 1000), row("lib-", h2, "1.0.0", Ok(Package), Bool.False, 1000)] }) == NoApp

# K12 (R-AP44, Design 5 "kind not known"): the kind of no row is known (an older registry): the flow of today. The same for no row at all.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Err(None), Bool.False, 1000), row("engine-", h2, "1.0.0", Err(None), Bool.False, 1000)] }) == Today

expect ToolKind.choose({ name: "acme/qux", rows: [] }) == Today

# K13 (section 3: "Only app rows that are not yanked count"): a yanked app is not an app.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.True, 1000)] }) == NoApp

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.True, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

expect ToolKind.choose({ name: "acme/qux", rows: [row("helper-", h1, "1.0.0", Ok(App), Bool.True, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(App), Bool.True, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000), row("", h3, "1.1.0", Ok(App), Bool.False, 2000)] }) == Bare

# K12 (Q-K4, answer (a)): with no known live bare app, one row of unknown kind makes the result `Today`: the choice is made only from complete facts.
expect ToolKind.choose({ name: "acme/qux", rows: [row("engine-", h1, "1.0.0", Ok(App), Bool.False, 1000), row("helper-", h2, "1.0.0", Err(None), Bool.False, 1000)] }) == Today

expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), row("engine-", h2, "1.0.0", Err(None), Bool.False, 1000)] }) == Today

expect ToolKind.choose({ name: "acme/qux", rows: [row("a-", h1, "1.0.0", Ok(App), Bool.False, 1000), row("b-", h2, "1.0.0", Ok(App), Bool.False, 1000), row("c-", h3, "1.0.0", Err(None), Bool.False, 1000)] }) == Today

# K8 (Q-K4): the same unknown row with a known live bare app: the bare app wins (a yanked bare app is no bare app, K13).
expect ToolKind.choose({ name: "acme/qux", rows: [row("engine-", h1, "1.0.0", Ok(App), Bool.False, 1000), row("helper-", h2, "1.0.0", Err(None), Bool.False, 1000), row("", h3, "1.0.0", Ok(App), Bool.False, 1000)] }) == Bare

# K20 (Q-K6): a withdrawn row does not count as an app. A withdrawn bare app: the live prefixed app is the choice.
expect ToolKind.choose({ name: "acme/qux", rows: [{ ..row("", h1, "1.0.0", Ok(App), Bool.False, 1000), withdrawn: Ok("deleted") }, row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

# K20: a withdrawn prefixed app is not a name: one live prefix is left (not `Several`), and a live bare app still wins.
expect ToolKind.choose({ name: "acme/qux", rows: [{ ..row("helper-", h1, "1.0.0", Ok(App), Bool.False, 1000), withdrawn: Ok("edited") }, row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Prefixed("acme/qux/engine")

expect ToolKind.choose({ name: "acme/qux", rows: [{ ..row("helper-", h1, "1.0.0", Ok(App), Bool.False, 1000), withdrawn: Ok("edited") }, row("", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Bare

# K20: the only app is withdrawn (the kinds are all known): `NoApp`.
expect ToolKind.choose({ name: "acme/qux", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000), { ..row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000), withdrawn: Ok("deleted") }] }) == NoApp

# K14 (section 3 last row): a typed `owner/repo/<shown>` is the flow of today, whatever the rows say.
expect ToolKind.choose({ name: "acme/qux/engine", rows: [row("", h1, "1.0.0", Ok(App), Bool.False, 1000), row("engine-", h2, "1.0.0", Ok(App), Bool.False, 1000)] }) == Today

expect ToolKind.choose({ name: "acme/qux/engine", rows: [row("", h1, "1.0.0", Ok(Package), Bool.False, 1000)] }) == Today

# K9 (proposal P2): the line before the flow goes on.
expect ToolKind.line({ typed: "niclas-ahden/joy", full: "niclas-ahden/joy/joy" }) == "niclas-ahden/joy: the app is niclas-ahden/joy/joy"

# K10 (proposal P3): exit code 2 (`Usage`) and the full names.
expect {
	fail = ToolKind.several_failure({ typed: "acme/qux", names: ["acme/qux/engine", "acme/qux/helper"] })
	fail.kind.code() == 2 and fail.message == "acme/qux has apps with 2 names: acme/qux/engine, acme/qux/helper. Name one of them."
}
