import lib.Clock
import lib.Compiler
import lib.Fetch
import lib.Nightlies
import lib.Outdated
import lib.Toolchain

NewestLineTest :: [].{}

# Slice 269c3 (docs/slices/269c-release-selection.md, "269c3 tests"), B12, B13, B14. Rules: R-SO24 R-SO6 R-ST16 R-FE4 R-SO4 R-SO13 R-NS1 R-NS3 R-NS7 R-PB3 R-PB4 R-EP11 Q648 RQ1 RQ2.
# New signatures (none exists yet, so this module is red on purpose with a compile error, and has the driver tests/unit/l0-20.roc):
#   `Fetch.unbundler` gets `times ?: List({ id : Str, published_at : U64 })` (B12: the same pure choice as `Compiler.newest_installed`, with the times of the installed compilers).
#   `Toolchain.range_pick` gets `held ?: Str` (B13, RQ2 (a): the pick stays in the line of the held compiler, the default of rank 6; with none held, RQ1: releases first).
#   `Outdated.range_of` gets `held ?: Str` (B14, F25: the compiler list D of the column has only the ids of the line of H).
#   `Compiler.needs_times : List(Str) -> Bool` (B12): the flows of the 6 callers read the `.talon.json` times of the installed compilers only when this holds.

n_a = "nightly-2026-10-14-38a3029"

n_b = "nightly-2026-10-18-5349569"

same_early = "nightly-2026-10-18-fffffff"

same_late = "nightly-2026-10-18-aaaaaaa"

t = |text| Clock.parse_utc(text) ?? 0

sha = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

one_asset : Str -> Nightlies.Asset
one_asset = |id| { name: "roc-${id}.tar.gz", url: "http://127.0.0.1:1/dl/${id}", size: 454, sha256: Ok(sha) }

rel : Str, Str -> Nightlies.Release
rel = |id, at| { id, published_at: t(at), asset: Ok(one_asset(id)) }

# R-FE4 R-SO6 R-SO24 R-NS6 RQ1 (a) Q648 (B12): `Fetch.unbundler` is the compiler of `roc unbundle` for each fetch and probe (the "unpack" and the "fetch" compiler). With no installed `selected`, its newest installed compiler is the one function of the proxy
# (R-SO24), `tln setup` (R-ST16), `tln tool install`, and `probe`: `Compiler.newest_installed`. Releases first (by version), a nightly only when no release is installed, the order of 2 nightlies of one day by `times` (R-NS1),
# a prerelease and a version over the limits never (Q650 D3, RQ22), a `git-`, `link-` and `copy-` build never (R-NS6).
expect {
	times = [{ id: same_late, published_at: t("2026-10-18T15:00:00Z") }, { id: same_early, published_at: t("2026-10-18T10:00:00Z") }]
	pick = |installed, tm| match Fetch.unbundler({ selected: "", installed, path: Err(NoCompiler), times: tm }) {
		Ok(id) => id
		Err(NoCompiler) => "none"
	}
	rows = [
		("a release and 2 nightlies, the nightlies later by date: the release (RQ1 (a))", pick([n_a, n_b, "0.1.0"], []), "0.1.0"),
		("2 releases: the version", pick(["0.1.9", "0.1.10", n_b], []), "0.1.10"),
		("a release that was published before a later version: the version, not the date", pick(["0.2.0", "0.1.5"], [{ id: "0.2.0", published_at: t("2026-10-01T00:00:00Z") }, { id: "0.1.5", published_at: t("2026-10-09T00:00:00Z") }]), "0.2.0"),
		("nightlies only: the newest by day", pick([n_a, n_b], []), n_b),
		("2 nightlies of one day, with times: the time, not the sha text", pick([same_early, same_late], times), same_late),
		("the same, the other list order", pick([same_late, same_early], times), same_late),
		("2 nightlies of one day, no times: the tag text (as before)", pick([same_early, same_late], []), same_early),
		("a prerelease is never the newest", pick(["0.1.0-RC2", n_a], []), n_a),
		("a prerelease and a release: the release", pick(["0.2.0-RC1", "0.1.0"], []), "0.1.0"),
		("a version over the limits is never the newest", pick(["4096.0.0", "0.1.0"], []), "0.1.0"),
		("a build is never the newest", pick(["link-mine", "git-dev", "copy-x", n_a], []), n_a),
		("only builds: none (the roc on PATH is the next rank)", pick(["link-mine", "git-dev"], []), "none"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-FE4 R-SO6 R-SO24 R-ST16 (B12, "one pure function for all six"): `Fetch.unbundler` with no `selected` and no `roc` on PATH gives what `Compiler.newest_installed` gives, for each list of installed ids and each `times`.
# The proxy, `tln setup`, `tln tool install` and `probe` call `Compiler.newest_installed`. The flows give it the times (the L2 cases `proxy/rc30` and `setup/rc31`; the tool and probe cases are deferred, see the slice file).
expect {
	times = [{ id: same_late, published_at: t("2026-10-18T15:00:00Z") }, { id: same_early, published_at: t("2026-10-18T10:00:00Z") }]
	lists = [
		[],
		[n_a],
		[n_a, n_b, "0.1.0"],
		["0.1.9", "0.1.10"],
		[same_early, same_late],
		["0.1.0-RC2", "4096.0.0", n_a],
		["link-mine", "git-dev", "copy-x"],
		["link-mine", n_b, "0.1.1", "0.1.0"],
	]
	via_unbundler = |installed| match Fetch.unbundler({ selected: "", installed, path: Err(NoCompiler), times }) {
		Ok(id) => Ok(id)
		Err(NoCompiler) => Err(None)
	}
	via_newest = |installed| Compiler.newest_installed({ installed, times })
	bad = lists.keep_if(|installed| via_unbundler(installed) != via_newest(installed)).map(|installed| (installed, via_newest(installed), via_unbundler(installed)))
	dbg bad
	bad == []
}

# R-SO13 R-SO4 R-NS1 R-NS3 R-NS7 R-C7 RQ1 (a) RQ2 (a) (c) Q648 (B13): `Toolchain.range_pick`, the compiler that rank 4 downloads when no installed compiler is in the range of `[toolchain] roc`. A list of 2 lines.
# `*` (and no range at rank 4): both lines. The pick stays in the line of the held compiler (`held`, the `default-roc` of rank 6). With none held (or a line that has no allowed id), the releases first, a nightly only when no release is allowed (RQ1 (a)).
# `>=<id>` admits its own line only (RQ2 (c)): `held` does not cross it. The switch and `min-release-age` cut first (R-NS3, R-C7). In a line the newest by `Pin.order`: a release by version, 2 nightlies of one day by `published_at`.
expect {
	now = t("2026-12-01T00:00:00Z")
	day = 86400
	mixed = [rel(n_a, "2026-10-14T15:00:00Z"), rel(n_b, "2026-10-18T15:00:00Z"), rel("0.1.0", "2026-10-02T12:00:00Z"), rel("0.1.1", "2026-10-09T12:00:00Z")]
	nightlies = [rel(n_a, "2026-10-14T15:00:00Z"), rel(n_b, "2026-10-18T15:00:00Z")]
	releases = [rel("0.1.0", "2026-10-02T12:00:00Z"), rel("0.1.1", "2026-10-09T12:00:00Z")]
	pick = |list, req, held, nightly| match held {
		Ok(h) => Toolchain.range_pick({ releases: list, req, now, min_age: 0, snapshot: Err(None), nightly, exclude: [], held: h })
		Err(None) => Toolchain.range_pick({ releases: list, req, now, min_age: 0, snapshot: Err(None), nightly, exclude: [] })
	}
	young = [rel(n_b, "2026-10-18T15:00:00Z"), rel("0.1.0", "2026-10-02T12:00:00Z"), rel("0.1.1", "2026-11-30T20:00:00Z")]
	one_day = Toolchain.range_pick({ releases: young, req: Any, now, min_age: 2 * day, snapshot: Err(None), nightly: Bool.True, exclude: [] })
	only_young = Toolchain.range_pick({ releases: [rel(n_b, "2026-10-18T15:00:00Z"), rel("0.1.1", "2026-11-30T20:00:00Z")], req: Any, now, min_age: 2 * day, snapshot: Err(None), nightly: Bool.True, exclude: [] })
	version_not_date = [rel("0.2.0", "2026-10-01T00:00:00Z"), rel("0.1.5", "2026-10-09T00:00:00Z")]
	same_day = [rel(same_early, "2026-10-18T10:00:00Z"), rel(same_late, "2026-10-18T15:00:00Z")]
	rows = [
		("`*`, none held, 2 lines: the newest release (RQ1 (a)), not the later nightly", pick(mixed, Any, Err(None), Bool.True), Ok("0.1.1")),
		("`*`, a nightly held: the newest nightly (RQ2 (a))", pick(mixed, Any, Ok(n_a), Bool.True), Ok(n_b)),
		("`*`, a release held: the newest release", pick(mixed, Any, Ok("0.1.0"), Bool.True), Ok("0.1.1")),
		("`*`, a nightly held that is not in the list: its line", pick(mixed, Any, Ok("nightly-2026-09-01-abcdef0"), Bool.True), Ok(n_b)),
		("`*`, a release held that is not in the list: its line", pick(mixed, Any, Ok("0.0.9"), Bool.True), Ok("0.1.1")),
		("`*`, a nightly held and the list has no nightly: the releases", pick(releases, Any, Ok(n_a), Bool.True), Ok("0.1.1")),
		("`*`, a release held and the list has no release: the nightlies", pick(nightlies, Any, Ok("0.1.0"), Bool.True), Ok(n_b)),
		("`*`, none held, nightlies only: the newest nightly", pick(nightlies, Any, Err(None), Bool.True), Ok(n_b)),
		("`*`, none held, a release 0.1.5 published after 0.2.0: the version", pick(version_not_date, Any, Err(None), Bool.True), Ok("0.2.0")),
		("`*`, a nightly held, 2 nightlies of one day: the time", pick(same_day, Any, Ok(same_early), Bool.True), Ok(same_late)),
		("`>=<release>`, a nightly held: the release line only (RQ2 (c))", pick(mixed, AtLeast("0.1.0"), Ok(n_a), Bool.True), Ok("0.1.1")),
		("`>=<nightly>`, a release held: the nightly line only (RQ2 (c))", pick(mixed, AtLeast(n_a), Ok("0.1.0"), Bool.True), Ok(n_b)),
		("a semver range, a nightly held: releases only (R-NS7)", pick(mixed, Semver("0.1.*"), Ok(n_a), Bool.True), Ok("0.1.1")),
		("the switch is off, a nightly held: the release (R-NS3 first)", pick(mixed, Any, Ok(n_a), Bool.False), Ok("0.1.1")),
		("a young release is hidden: the older release, not the nightly (R-C7, RQ1 (a))", one_day, Ok("0.1.0")),
		("every release is young: the nightly (RQ1 (a): a nightly only when no release is allowed)", only_young, Ok(n_b)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-PB3 R-PB4 R-EP11 R-EF1 Q648 (B14, F25): `Outdated.range_of` with `held`. The compiler list D of the column `nightly range` is the ids of the line of H only: a newer compiler of the other line is no part of D, so no end is "unknown" for it.
# D below is in the order of the list: 3 nightlies, then 2 releases. Without `held` D is as given (the rows of `OutdatedTest` stay). H a nightly or a release, also one that is not in D.
expect {
	n1 = "nightly-2026-10-08-8c8c8c8"
	n2 = "nightly-2026-10-09-9d9d9d9"
	n3 = "nightly-2026-10-10-0e0e0e0"
	r1 = "0.1.0"
	r2 = "0.1.1"
	d = [n1, n2, n3, r1, r2]
	fact = |id| { hash: "H", nightly: id, target: "any", outcome: Pass, modules: [], closure: "" }
	by_held = |held, facts| Outdated.range_text(Outdated.range_of({ hash: "H", domain: d, facts: facts.map(fact), epochs: [], held }))
	without = |facts| Outdated.range_text(Outdated.range_of({ hash: "H", domain: d, facts: facts.map(fact), epochs: [] }))
	rows = [
		("H a nightly: the nightlies only, the upper end is the end of D (real)", by_held(n2, [n1, n2, n3]), "${n1} .. ${n3}"),
		("H a release: the releases only, the lower end is the start of D (real)", by_held(r1, [r1, r2]), "${r1} .. ${r2}"),
		("H a release, the facts are on nightlies only: none known", by_held(r1, [n2]), "none known"),
		("H a nightly, the facts are on releases only: none known", by_held(n2, [r1, r2]), "none known"),
		("H a release that is not in D: the releases", by_held("0.1.5", [r1, r2]), "${r1} .. ${r2}"),
		("H a nightly that is not in D: the nightlies", by_held("nightly-2026-09-01-abcdef0", [n1, n2, n3]), "${n1} .. ${n3}"),
		("H a nightly, no fact: none known", by_held(n2, []), "none known"),
		("no `held`: D as it is, a pass on each id gives the whole of D", without([n1, n2, n3, r1, r2]), "${n1} .. ${r2}"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-NS1 R-SO24 R-SO6 R-ST16 Q648 Q671 (B12): `Compiler.needs_times`, a proposal (TW24): the 6 callers of `Compiler.newest_installed` (the proxy, `tln setup`, `tln tool install`, the unpack and the fetch compiler, `probe`) read the `.talon.json` of each installed compiler
# (one `read_files!`, as `Base.times!`) only when this holds. It holds when 2 selectable nightlies of `installed` have the same day in their tags (the 2 tag forms of one nightly are one compiler): only then the order needs `published_at` (R-NS1). Releases are by version
# and a nightly of another day is by its day, so they need no time. So a run with no such pair makes the Fx calls of today (no case that has none changes).
expect {
	rows = [
		("nothing installed", Compiler.needs_times([]), Bool.False),
		("one nightly", Compiler.needs_times([n_a]), Bool.False),
		("2 nightlies of 2 days", Compiler.needs_times([n_a, n_b]), Bool.False),
		("2 nightlies of one day", Compiler.needs_times([same_early, same_late]), Bool.True),
		("the same, with a release and another nightly", Compiler.needs_times([n_a, "0.1.0", same_late, same_early]), Bool.True),
		("2 releases", Compiler.needs_times(["0.1.0", "0.1.1"]), Bool.False),
		("a release and a nightly", Compiler.needs_times(["0.1.0", n_a]), Bool.False),
		("the 2 tag forms of one nightly are one compiler", Compiler.needs_times(["nightly-2026-July-23-abc1234", "nightly-2026-07-23-abc1234"]), Bool.False),
		("2 builds of one day are no candidates", Compiler.needs_times(["link-mine", "link-other"]), Bool.False),
		("a build and a nightly", Compiler.needs_times(["git-dev", n_a]), Bool.False),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-FE4 R-SO24 Q269c3-2 (a) RQ1 (a) RQ2 (a) Q648 (B12, gap of mutant M5): `Fetch.unbundler` with `selected` set but not installed and 2 lines installed: the newest installed in the line of `selected` first, else the releases first.
# The other expects give `selected: ""`, and the `FetchTest` row "the selected compiler is not installed" has nightlies only, so no other row asks for the line of `selected`.
expect {
	installed = ["0.1.0", "0.1.2", n_a, n_b]
	pick = |selected| Fetch.unbundler({ selected, installed, path: Err(NoCompiler) })
	rows = [
		("a nightly that is not installed: the newest nightly, not the release", pick("nightly-2026-10-20-aaaaaaa"), Ok(n_b)),
		("a release that is not installed: the newest release", pick("0.1.9"), Ok("0.1.2")),
		("nothing selected: the releases first", pick(""), Ok("0.1.2")),
		("a build of no line: the releases first", pick("link-mine"), Ok("0.1.2")),
		("a nightly selected, one release and one nightly installed: the nightly", Fetch.unbundler({ selected: "nightly-2026-10-20-aaaaaaa", installed: ["0.1.0", n_a], path: Err(NoCompiler) }), Ok(n_a)),
		("the selected compiler is installed: row 1", pick(n_a), Ok(n_a)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
