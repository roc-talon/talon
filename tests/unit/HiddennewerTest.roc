import lib.Clock
import lib.Nightlies
import lib.Toolchain
import lib.ToolCompiler

HiddennewerTest :: [].{}

# Slice 338 (docs/slices/338-default-note-hidden-newer.md), Design Q742 (decided by the user, 2026-12-22). R-SO14 R-C7 R-NS1 R-NS2 R-SO24 R-SO15 R-FE4.
# New names for the code agent (a proposal; until they exist this file does not compile: red on purpose):
#   `Toolchain.hidden_note : { id : Str, releases : List(Nightlies.Release), now : U64, min_age : U64, exclude : List(Str), yanked : List(Str) } -> Try(Str, [None])`   (new, R-SO14, R-C7, Q742 item 2:
#       the note after the download of the R-SO14 pick `id`, with no `note: ` prefix and no line end. The hidden compilers are the candidates of `releases` on the host (`Nightlies.candidates`) that
#       `min-release-age` hides (`Age.hides` with `exclude`), that are not yanked (`yanked`, as `Nightlies.is_yanked`), that an automatic choice can take (no `-safe` twin, no prerelease, no version over the
#       limits), and that are newer than `id` in its line (`Pin.order` gives `After`; a nightly and a release have no order, R-NS1, R-NS2). None: `Err(None)`. The text (TW24, a proposal):
#       2 or more: `<n> newer compilers are hidden by min-release-age (<m>). The newest is <newest>, released <age> ago. It is not used yet.`
#       1: `1 newer compiler is hidden by min-release-age (<m>). It is <id>, released <age> ago. It is not used yet.`
#       `<m>` is `Age.setting_text(min_age)`, `<age>` is `Age.age_text(now - published_at)` of the newest hidden one (0 when it is published after `now`).)
#   `ToolCompiler.selected_after_unpack : { default : Str, unpacked : Try(Str, [None]) } -> Str`   (new, R-SO24 case 3, R-SO15, R-FE4, Q742 item 1: the `default-roc` that rank 6 of a tool command
#       reads after the unpack step. `default` is `default-roc` as read before the unpack (`""`: not set). `unpacked` is the compiler that the unpack downloaded (R-SO14: it became `default-roc`).
#       A set default stays (R-SO15). Else the downloaded compiler. Else `""`: then rank 6 is the newest installed compiler with the note of R-SO24 case 3, as before.)

t = |text| Clock.parse_utc(text) ?? 0

asset : Str -> Nightlies.Asset
asset = |id| { name: "roc_nightly-linux_x86_64-${id}.tar.gz", url: "http://127.0.0.1:1/dl/${id}", size: 73000000, sha256: Err(None) }

rel : Str, Str -> Nightlies.Release
rel = |id, at| { id, published_at: t(at), asset: Ok(asset(id)) }

n14 = "nightly-2026-10-14-38a3029"

n15 = "nightly-2026-10-15-38e6c42"

n16 = "nightly-2026-10-16-1df370f"

n17 = "nightly-2026-10-17-601b54c"

n18 = "nightly-2026-10-18-5349569"

# The nightly list of the L2 case `tool/np7-u6-nothing-installed` (each at 15:00 UTC), from 10-14.
nightlies = [rel(n18, "2026-10-18T15:00:00Z"), rel(n17, "2026-10-17T15:00:00Z"), rel(n16, "2026-10-16T15:00:00Z"), rel(n15, "2026-10-15T15:00:00Z"), rel(n14, "2026-10-14T15:00:00Z")]

day : U64
day = 86400

# 2026-10-19T12:00Z, 2 days: n16 (2d21h) is the latest that is allowed; n17 (1d21h) and n18 (21h) are hidden.
now = t("2026-10-19T12:00:00Z")

note = |id, releases, f| Toolchain.hidden_note({ id, releases, now: f.now, min_age: f.min_age, exclude: f.exclude, yanked: f.yanked })

base = { now, min_age: 2 * day, exclude: [], yanked: [] }

# R-SO14 R-C7 (Q742 item 2): the count, the newest hidden one, its age (whole hours under one day, else whole days, rounded down), the setting in its unit. One hidden compiler has the singular form.
expect {
	rows = [
		("2 hidden: the newest is n18, 21h old", note(n16, nightlies, base), Ok("2 newer compilers are hidden by min-release-age (2d). The newest is ${n18}, released 21h ago. It is not used yet.")),
		("1 hidden (the singular form): n18 only; n17 is old enough at 3 days", note(n17, nightlies, { ..base, min_age: day }), Ok("1 newer compiler is hidden by min-release-age (1d). It is ${n18}, released 21h ago. It is not used yet.")),
		("3d from the pick n15: n16 (2d21h), n17 and n18 are hidden", note(n15, nightlies, { ..base, min_age: 3 * day }), Ok("3 newer compilers are hidden by min-release-age (3d). The newest is ${n18}, released 21h ago. It is not used yet.")),
		("the setting in hours (36h): n17 is 1d21h old, so only n18 is hidden", note(n17, nightlies, { ..base, min_age: 36 * 3600 }), Ok("1 newer compiler is hidden by min-release-age (36h). It is ${n18}, released 21h ago. It is not used yet.")),
		("the age of the newest in whole days (1d): n18 is yanked, so the newest hidden one is n17", note(n16, nightlies, { ..base, yanked: [n18] }), Ok("1 newer compiler is hidden by min-release-age (2d). It is ${n17}, released 1d ago. It is not used yet.")),
		("a release published after now (a fixture of np7-u6): its age is 0h", note(n14, nightlies, { ..base, now: t("2026-10-17T12:00:00Z") }), Ok("4 newer compilers are hidden by min-release-age (2d). The newest is ${n18}, released 0h ago. It is not used yet.")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-SO14 R-C7 R-C15 R-NS1 R-NS2 (Q742 item 2): no note when no newer compiler of the line of the pick is hidden by the age.
expect {
	twin = "nightly-2026-10-18-5349569-safe"
	no_asset = { id: n18, published_at: t("2026-10-18T15:00:00Z"), asset: Err(NoAsset) }
	rows = [
		("the pick is the newest of the list: nothing is newer", note(n18, nightlies, { ..base, now: t("2026-10-21T12:00:00Z") }), Err(None)),
		("min-release-age 0d hides nothing", note(n16, nightlies, { ..base, min_age: 0 }), Err(None)),
		("min-release-age-exclude roc-lang/nightlies: the age hides no nightly (R-C15)", note(n16, nightlies, { ..base, exclude: ["roc-lang/nightlies"] }), Err(None)),
		("the only young compilers are yanked: not hidden by the age", note(n16, nightlies, { ..base, yanked: [n17, n18] }), Err(None)),
		("a young nightly with no asset for the host is no candidate", note(n17, [no_asset, rel(n17, "2026-10-17T15:00:00Z")], { ..base, min_age: day }), Err(None)),
		("a young -safe twin is never an automatic choice", note(n16, [rel(twin, "2026-10-18T15:00:00Z"), rel(n16, "2026-10-16T15:00:00Z")], base), Err(None)),
		("an older compiler is not newer: young n17 and n18 with the pick n18", note(n18, nightlies, base), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-NS1 R-NS2 (Q742 item 2): the line of the pick. A release pick counts the young releases that are newer by version; a young nightly is of another line (no order) and is not counted, also
# when it is later by date. A young prerelease and a version over the limits are never an automatic choice.
expect {
	stable = [
		rel("0.1.2", "2026-10-18T12:00:00Z"),
		rel("0.1.1", "2026-10-10T12:00:00Z"),
		rel("0.1.0", "2026-10-01T12:00:00Z"),
		rel("0.2.0-rc1", "2026-10-19T00:00:00Z"),
		rel("5000.0.0", "2026-10-19T00:00:00Z"),
	]
	releases = stable.append(rel(n18, "2026-10-18T15:00:00Z"))
	rows = [
		("release pick 0.1.1: 0.1.2 is hidden (1d); the young nightly, the prerelease and 5000.0.0 do not count", note("0.1.1", releases, base), Ok("1 newer compiler is hidden by min-release-age (2d). It is 0.1.2, released 1d ago. It is not used yet.")),
		("release pick 0.1.0 (0.1.1 is yanked and old enough): 0.1.2 is hidden", note("0.1.0", releases, { ..base, yanked: ["0.1.1"] }), Ok("1 newer compiler is hidden by min-release-age (2d). It is 0.1.2, released 1d ago. It is not used yet.")),
		("release pick 0.1.1, the young 0.1.2 is yanked: not hidden by the age", note("0.1.1", releases, { ..base, yanked: ["0.1.2"] }), Err(None)),
		("nightly pick n16 with a young release 0.1.2: another line, only the young nightlies count", note(n16, stable.concat(nightlies), base), Ok("2 newer compilers are hidden by min-release-age (2d). The newest is ${n18}, released 21h ago. It is not used yet.")),
		("release pick 0.1.2 when 0.1.2 is old enough: nothing newer of its line", note("0.1.2", releases, { ..base, now: t("2026-10-25T12:00:00Z") }), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-SO24 case 3, R-SO15, R-FE4 (Q742 item 1): the default that rank 6 of a tool command reads after the unpack. The unpack download wrote `default-roc`, so the downloaded compiler is the
# selected compiler (the note of R-SO24 case 3 is only for a run where `default-roc` is not set at the end of the unpack step). The rank order of `ToolCompiler.selected_of` does not change.
expect {
	after = |default, unpacked| ToolCompiler.selected_after_unpack({ default, unpacked })
	rows = [
		("nothing set, the unpack downloaded n16: n16 (the bug of Q742 item 1)", after("", Ok(n16)), n16),
		("a default is set: it stays (R-SO15)", after(n14, Ok(n16)), n14),
		("a default is set and no download", after(n14, Err(None)), n14),
		("nothing set and no download: no default (rank 6 then takes the newest installed one, with the note of case 3)", after("", Err(None)), ""),
		("selected_of with it: ROC_TOOLCHAIN still wins (rank 2)", ToolCompiler.selected_of({ env: n15, default: after("", Ok(n16)), path: Err(NoCompiler) }), n15),
		("selected_of with it: the downloaded compiler is rank 6, before PATH (rank 7)", ToolCompiler.selected_of({ env: "", default: after("", Ok(n16)), path: Ok(n14) }), n16),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
