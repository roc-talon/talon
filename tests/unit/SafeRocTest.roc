import lib.Age
import lib.Base
import lib.ClosureRequest
import lib.Compiler
import lib.ConfigToml
import lib.Fail
import lib.Pin
import lib.Proxy
import lib.SafeRoc

SafeRocTest :: [].{}

# Slice 277b (docs/slices/277-safe-twins.md, section "9b. 277b tests"): the machine setting `safe-roc` and the selection of the `-safe` twin. Pure decisions.
# Rules: R-LY3 R-LY4 R-TF4 R-TF8 R-EV4 R-NS1 R-NS3 R-NS4 R-SO1 R-SO2 R-SO3 R-SO4 R-SO5 R-SO6 R-SO7 R-SO12 R-SO14 R-SO15 R-SO19 R-SO24 R-SL7 R-DL2 R-DL4 R-DL8 R-DL9 R-NI5 R-C7 R-AP16 R-IK9
# Questions: Q277-1 Q277-2 Q277-3 Q277-4 Q277-5 Q277-6 Q277-9 Q277-12 Q277-13 Q663 Q667.
# The module `SafeRoc` and the field `safe_roc` of `ConfigToml.Config` do not exist yet (red on purpose: this module has a driver of its own, tests/unit/l0-12.roc, so no other unit module is red with it).
# New signatures: docs/slices/277-safe-twins.md, section "9b. 277b tests". The texts are proposals (TW24): the human accepts them at the review.

x = "nightly-2026-10-14-38a3029"

x_safe = "nightly-2026-10-14-38a3029-safe"

y = "nightly-2026-10-09-258ab27"

# The month name form of R-CV1 (the same nightly as m_iso).
m = "nightly-2026-July-31-123c5d7"

m_iso = "nightly-2026-07-31-123c5d7"

host = "linux_x86_64"

sel : Str, Base.Rank, [Installed, Missing] -> Base.Selected
sel = |id, rank, state| { id, rank, state }

# Q277-1 (a): the value of `TALON_SAFE_ROC` is read as `TALON_NIGHTLY` is (R-EV4): `0` or `false`, `1` or `true`. Any other value, an empty value and no variable are no value. Only the first variable of that name counts.
expect {
	rows = [
		("0", SafeRoc.env_of([("TALON_SAFE_ROC", "0")]), Ok(Bool.False)),
		("false", SafeRoc.env_of([("TALON_SAFE_ROC", "false")]), Ok(Bool.False)),
		("1", SafeRoc.env_of([("TALON_SAFE_ROC", "1")]), Ok(Bool.True)),
		("true", SafeRoc.env_of([("TALON_SAFE_ROC", "true")]), Ok(Bool.True)),
		("yes is no value", SafeRoc.env_of([("TALON_SAFE_ROC", "yes")]), Err(Unset)),
		("empty is no value", SafeRoc.env_of([("TALON_SAFE_ROC", "")]), Err(Unset)),
		("no variable", SafeRoc.env_of([("TALON_NIGHTLY", "1")]), Err(Unset)),
		("the first variable counts", SafeRoc.env_of([("TALON_SAFE_ROC", "0"), ("TALON_SAFE_ROC", "1")]), Ok(Bool.False)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-1 (a), R-LY4: the priority is the environment, then `config.toml`, then off. `talon.toml` has no part (the function has no input for it). The source is for the text of a refusal.
expect {
	rows = [
		("env off over config on", SafeRoc.switch({ env: Ok(Bool.False), config: Ok(Bool.True) }), { on: Bool.False, source: Env }),
		("env on over config off", SafeRoc.switch({ env: Ok(Bool.True), config: Ok(Bool.False) }), { on: Bool.True, source: Env }),
		("config on", SafeRoc.switch({ env: Err(Unset), config: Ok(Bool.True) }), { on: Bool.True, source: Config }),
		("config off", SafeRoc.switch({ env: Err(Unset), config: Ok(Bool.False) }), { on: Bool.False, source: Config }),
		("nothing set: off", SafeRoc.switch({ env: Err(Unset), config: Err(Unset) }), { on: Bool.False, source: Default }),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-1 (a), R-LY3, R-LY4, R-TF4, R-TF8: the key `safe-roc` of `config.toml` is a boolean. No unknown-key warning. Another type is a failure of kind Input (exit 19) with the hint of R-TF8.
expect {
	read = |text| match ConfigToml.read({ path: "config.toml", text }) {
		Ok(r) => Ok((r.config.safe_roc, r.warnings))
		Err(e) => Err("${e.kind.code().to_str()} ${e.message}")
	}
	rows = [
		("true", read("safe-roc = true\n"), Ok((Ok(Bool.True), []))),
		("false", read("safe-roc = false\n"), Ok((Ok(Bool.False), []))),
		("not set", read("nightly = true\n"), Ok((Err(Unset), []))),
		("a string", read("safe-roc = \"yes\"\n"), Err("19 config.toml:1: safe-roc: must be true or false\nA newer tln may know this value. Update tln: tln tool update talon")),
		("the key on line 3", read("nightly = true\n\nsafe-roc = 1\n"), Err("19 config.toml:3: safe-roc: must be true or false\nA newer tln may know this value. Update tln: tln tool update talon")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-2 (b), Q277-4 (b), Q277-5 (a), Q277-9: `SafeRoc.map` with the setting on. Ranks 1 and 2 (`roc +X`, `ROC_TOOLCHAIN=X`) are named: they run exactly X. Ranks 3 to 7 and the pick of R-SO14 give the twin of X. The twin is
# `Installed` when `installed` has it (also in the other tag form: `Pin.same_id`, the id of `installed` is given), else `Missing`: a required download (R-SO12, R-DL2). A `roc` on `PATH` (rank 7) never runs: its id gives the twin.
expect {
	run = |selected, installed| SafeRoc.map({ on: Bool.True, source: Config, host, selected, installed })
	mapped = |id, rank, state| Ok({ selected: sel(id, rank, state), note: Err(None) })
	rows = [
		("rank 1, X installed: X as typed", run(sel(x, Argument, Installed), [x, x_safe]), mapped(x, Argument, Installed)),
		("rank 1, X missing: X as typed", run(sel(x, Argument, Missing), [x_safe]), mapped(x, Argument, Missing)),
		("rank 2, X installed: X as typed", run(sel(x, Env, Installed), [x, x_safe]), mapped(x, Env, Installed)),
		("rank 3 pin, twin installed", run(sel(x, Pin, Installed), [x, x_safe]), mapped(x_safe, Pin, Installed)),
		("rank 3 pin, twin not installed: a required download", run(sel(x, Pin, Installed), [x]), mapped(x_safe, Pin, Missing)),
		("rank 3 pin, X and twin not installed", run(sel(x, Pin, Missing), []), mapped(x_safe, Pin, Missing)),
		("rank 3 pin in the month name form, the twin is installed in the ISO form", run(sel(m, Pin, Missing), ["${m_iso}-safe"]), mapped("${m_iso}-safe", Pin, Installed)),
		("rank 4 range", run(sel(x, Range, Installed), [x, x_safe]), mapped(x_safe, Range, Installed)),
		("rank 5 .roc-version", run(sel(x, VersionFile, Installed), [x, x_safe]), mapped(x_safe, VersionFile, Installed)),
		("rank 6 default, X not installed, the twin is (Q277-9 (a): the default is the plain id)", run(sel(x, Default, Missing), [x_safe]), mapped(x_safe, Default, Installed)),
		("rank 6 newest", run(sel(x, Newest, Installed), [x, x_safe]), mapped(x_safe, Newest, Installed)),
		("rank 7 PATH, no twin installed: the PATH file never runs", run(sel(x, Path, Installed), []), mapped(x_safe, Path, Missing)),
		("rank 7 PATH, twin installed", run(sel(x, Path, Installed), [x_safe]), mapped(x_safe, Path, Installed)),
		("the pick of R-SO14", run(sel(x, Picked, Missing), []), mapped(x_safe, Picked, Missing)),
		("a twin already: as it is", run(sel(x_safe, Default, Installed), [x_safe]), mapped(x_safe, Default, Installed)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-4 (b): a local build (`git-*`, `link-*`, `copy-*`) and a user-channel build have no twin. They run as they are, with a note for a `tln` command (the proxy prints none: the caller drops it, tested by the L2 case sf15).
expect {
	run = |selected| SafeRoc.map({ on: Bool.True, source: Config, host, selected, installed: [] })
	note = |id| "${id} has no -safe build; it runs as it is (safe-roc = true)"
	kept = |id, rank, state| Ok({ selected: sel(id, rank, state), note: Ok(note(id)) })
	rows = [
		("link build, default", run(sel("link-mine", Default, Installed)), kept("link-mine", Default, Installed)),
		("copy build, default", run(sel("copy-mine", Default, Installed)), kept("copy-mine", Default, Installed)),
		("git build, default", run(sel("git-abc12345", Default, Installed)), kept("git-abc12345", Default, Installed)),
		("user-channel build, pin", run(sel("nightly-reify-2026-11-03-1708298", Pin, Installed)), kept("nightly-reify-2026-11-03-1708298", Pin, Installed)),
		("user-channel build, default, not installed", run(sel("nightly-reify-2026-11-03-1708298", Default, Missing)), kept("nightly-reify-2026-11-03-1708298", Default, Missing)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-3 (a): the setting is on and the selected compiler is a release or a prerelease (0.1.0 has no twin, F5; Pin.twin_of is `Err(NoTwin)`): a stop of kind NoTuple (exit 10), the plain build never runs.
# Ranks 1 and 2 name the build and are not mapped, so they never stop. The text names the id, the host, the setting and its source, and 2 fixes (section 5 of the slice file).
expect {
	run = |on, source, selected| SafeRoc.map({ on, source, host, selected, installed: [] })
	stop = |id, source_text| Err(Fail.new(NoTuple, "${id} has no -safe build for ${host}, and safe-roc = true (${source_text}). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0."))
	rows = [
		("release as pin", run(Bool.True, Config, sel("0.1.0", Pin, Installed)), stop("0.1.0", "config.toml")),
		("release as default", run(Bool.True, Config, sel("0.1.0", Default, Missing)), stop("0.1.0", "config.toml")),
		("release on PATH", run(Bool.True, Config, sel("0.1.0", Path, Installed)), stop("0.1.0", "config.toml")),
		("prerelease as range", run(Bool.True, Config, sel("0.1.0-rc1", Range, Installed)), stop("0.1.0-rc1", "config.toml")),
		("the setting comes from the environment", run(Bool.True, Env, sel("0.1.0", Pin, Installed)), stop("0.1.0", "TALON_SAFE_ROC=1")),
		("rank 1 names it: no stop", run(Bool.True, Config, sel("0.1.0", Argument, Installed)), Ok({ selected: sel("0.1.0", Argument, Installed), note: Err(None) })),
		("rank 2 names it: no stop", run(Bool.True, Config, sel("0.1.0", Env, Installed)), Ok({ selected: sel("0.1.0", Env, Installed), note: Err(None) })),
		("the setting is off: nothing changes", run(Bool.False, Default, sel("0.1.0", Pin, Installed)), Ok({ selected: sel("0.1.0", Pin, Installed), note: Err(None) })),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-2, Q277-3: the setting is off: no rank changes, no note, for each kind of compiler (M5: a mapping with the setting off).
expect {
	run = |selected| SafeRoc.map({ on: Bool.False, source: Default, host, selected, installed: [x, x_safe] })
	same = |id, rank, state| Ok({ selected: sel(id, rank, state), note: Err(None) })
	rows = [
		("pin", run(sel(x, Pin, Installed)), same(x, Pin, Installed)),
		("default, missing", run(sel(x, Default, Missing)), same(x, Default, Missing)),
		("PATH", run(sel(x, Path, Installed)), same(x, Path, Installed)),
		("link build", run(sel("link-mine", Default, Installed)), same("link-mine", Default, Installed)),
		("the pick of R-SO14", run(sel(x, Picked, Missing)), same(x, Picked, Missing)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A16, Q277-3, section 5: the text of the stop when the twin is not in the list (a nightly before 2026-11-07, a twin not yet listed or published, no asset for the host). The id is the PLAIN id (the one the user selected).
# The source is `config.toml` or `TALON_SAFE_ROC=1`. Kind NoTuple (exit 10, as R-NS2).
expect {
	rows = [
		("config", SafeRoc.no_twin({ id: x, host, source: Config }), Fail.new(NoTuple, "${x} has no -safe build for linux_x86_64, and safe-roc = true (config.toml). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.")),
		("env", SafeRoc.no_twin({ id: x, host: "macos_arm64", source: Env }), Fail.new(NoTuple, "${x} has no -safe build for macos_arm64, and safe-roc = true (TALON_SAFE_ROC=1). Pin a newer nightly (tln roc use <id>), or run this once with TALON_SAFE_ROC=0.")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A16, R-DL2, R-NI5, R-DL10: a mapped twin that is not installed is a REQUIRED download, so the refusal is the one of `Proxy.missing` for the twin id, with the source and the words `mapped by safe-roc`.
# Kind Consent (exit 13). The text names `tln roc install <twin>` and `TALON_AUTO_INSTALL=yes`. The setting is no consent.
expect {
	rows = [
		("pin", SafeRoc.missing({ id: x_safe, rank: Pin }), Fail.new(Consent, "the compiler ${x_safe} (the roc: entry of the header, mapped by safe-roc) is not installed. Run: tln roc install ${x_safe}, or set TALON_AUTO_INSTALL=yes.")),
		("default", SafeRoc.missing({ id: x_safe, rank: Default }), Fail.new(Consent, "the compiler ${x_safe} (the global default, mapped by safe-roc) is not installed. Run: tln roc install ${x_safe}, or set TALON_AUTO_INSTALL=yes.")),
		("PATH", SafeRoc.missing({ id: x_safe, rank: Path }), Fail.new(Consent, "the compiler ${x_safe} (the roc on PATH, mapped by safe-roc) is not installed. Run: tln roc install ${x_safe}, or set TALON_AUTO_INSTALL=yes.")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# A16, R-DL8 to R-DL10 (guard, green before the code): the consent decision for the twin id is the one for any nightly. `ask` in a non-interactive run refuses, `no` refuses, `yes` installs. The setting gives no consent.
expect {
	rows = [
		("ask, non-interactive", Proxy.want({ id: x_safe, auto: Ask, mode: NonInteractive }), Refuse),
		("no, interactive", Proxy.want({ id: x_safe, auto: No, mode: Interactive }), Refuse),
		("yes, non-interactive", Proxy.want({ id: x_safe, auto: Yes, mode: NonInteractive }), Install),
		# Slice 293 (Design Q694, R-DL8, R-NI5): `ask` with a person installs with no prompt, as for any nightly.
		("ask, interactive: no prompt (slice 293)", Proxy.want({ id: x_safe, auto: Ask, mode: Interactive }), Install),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-6 (a), R-RP2, R-H6: a pin that Talon writes is the plain id, whatever compiler ran the probes (M8).
expect {
	rows = [
		("twin", SafeRoc.written(x_safe), x),
		("twin, month name form", SafeRoc.written("${m}-safe"), m),
		("plain", SafeRoc.written(x), x),
		("release", SafeRoc.written("0.1.0"), "0.1.0"),
		("local build", SafeRoc.written("link-mine"), "link-mine"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-9 (a), R-SO15, R-SO24 case 4: an install that a command or the proxy makes for a run under the setting sets `default-roc` to the PLAIN id (which need not be installed) when no default is set, and never changes a default that is set.
expect {
	rows = [
		("twin installed, no default", SafeRoc.default_to_set({ installed: x_safe, default: Err(Unset) }), Ok(x)),
		("plain installed, no default", SafeRoc.default_to_set({ installed: x, default: Err(Unset) }), Ok(x)),
		("twin installed, default set", SafeRoc.default_to_set({ installed: x_safe, default: Ok(y) }), Err(Keep)),
		("plain installed, default set", SafeRoc.default_to_set({ installed: x, default: Ok(y) }), Err(Keep)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-9 (a), R-SO24 (guard, green before the code): a twin is not "a nightly or release is installed". With only a twin installed and no default, `Compiler.newest_installed` and `Compiler.select` choose nothing;
# a twin never wins against an older plain nightly. U6: an automatic choice is never a twin.
expect {
	times = [{ id: y, published_at: 100 }, { id: x, published_at: 200 }, { id: x_safe, published_at: 210 }]
	facts = |installed| { argument: Err(Unset), env: Err(Unset), req: Err(Unset), nightly: Bool.True, has_toml: Bool.False, version_file: Err(None), default: Err(Unset), path: Err(NoCompiler), installed, times }
	rows = [
		("only a twin installed", Compiler.newest_installed({ installed: [x_safe], times }), Err(None)),
		("a twin and an older plain", Compiler.newest_installed({ installed: [y, x_safe], times }), Ok(y)),
		("select: only a twin, no PATH", Compiler.select(facts([x_safe])).map_ok(|s| s.id), Err(NoCompiler)),
		("select: plain and twin of the same day", Compiler.select(facts([x, x_safe])).map_ok(|s| s.id), Ok(x)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-13 (a), R-RU1, R-RU2: `tln roc update` under the setting. The candidates are PLAIN rows (the caller took out the twin rows). With the setting on, a plain candidate whose twin the list does not have for the host is skipped,
# the install is the twin of the newest remaining one, and the default is the plain id. With the setting off, the newest plain is installed and is the default (as today). No candidate at all: `Err(NoCandidate)`.
# Q277b-2 (a): candidates exist and none has a twin for the host: `Err(NoTwin(<newest plain id>))`, and the caller stops with exit 10 and `SafeRoc.no_twin` of that id.
expect {
	t0 = 1000000
	rows_plain = [{ id: y, published_at: t0 }, { id: x, published_at: t0 + 86400 }, { id: "nightly-2026-11-20-abcdef0", published_at: t0 + 2 * 86400 }]
	pick = |on, rows, twins| SafeRoc.update_pick({ on, rows, twins })
	cases = [
		("on: the newest has no twin, so the second", pick(Bool.True, rows_plain, [x_safe]), Ok({ default: x, install: x_safe })),
		("on: the newest has a twin", pick(Bool.True, rows_plain, [x_safe, "nightly-2026-11-20-abcdef0-safe"]), Ok({ default: "nightly-2026-11-20-abcdef0", install: "nightly-2026-11-20-abcdef0-safe" })),
		("on: only the oldest has a twin", pick(Bool.True, rows_plain, ["${y}-safe"]), Ok({ default: y, install: "${y}-safe" })),
		("off: the newest plain, whatever twins exist", pick(Bool.False, rows_plain, [x_safe]), Ok({ default: "nightly-2026-11-20-abcdef0", install: "nightly-2026-11-20-abcdef0" })),
		("on: candidates, none has a twin (Q277b-2)", pick(Bool.True, rows_plain, []), Err(NoTwin("nightly-2026-11-20-abcdef0"))),
		("on: candidates, the twins are of other ids (Q277b-2)", pick(Bool.True, rows_plain, ["nightly-2026-10-01-1111111-safe"]), Err(NoTwin("nightly-2026-11-20-abcdef0"))),
		("off: candidates, no twin needed", pick(Bool.False, rows_plain, []), Ok({ default: "nightly-2026-11-20-abcdef0", install: "nightly-2026-11-20-abcdef0" })),
		("on: no row", pick(Bool.True, [], [x_safe]), Err(NoCandidate)),
		("off: no row", pick(Bool.False, [], []), Err(NoCandidate)),
	]
	bad = cases.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q277-12 (a): a mapped twin takes the decision of its plain build: the gates read the plain id. `gate_id` is the plain id of a twin, and any other id as it is.
expect {
	rows = [
		("twin", SafeRoc.gate_id(x_safe), x),
		("twin, month name form", SafeRoc.gate_id("${m}-safe"), m),
		("plain", SafeRoc.gate_id(x), x),
		("release", SafeRoc.gate_id("0.1.0"), "0.1.0"),
		("local build", SafeRoc.gate_id("link-mine"), "link-mine"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	# R-NS3: the twin counts as a nightly for the `nightly` switch, as its plain does (the class is read from the gate id).
	bad == [] and Pin.counts_as_nightly(SafeRoc.gate_id(x_safe)) and !Pin.counts_as_nightly(SafeRoc.gate_id("0.1.0"))
}

# Q277-12 (a), R-C7, F1: `min-release-age` reads the time of the PLAIN row for a twin (the twin is published about 10 s after its plain). `age_time` finds the row of the gate id. A twin whose plain has no row has no time.
# With the 10 s gap a twin would be hidden for 10 s after its plain became visible (M: the age of the twin row).
expect {
	t1 = 1791540000
	rows = [{ id: y, published_at: t1 - 86400 }, { id: x, published_at: t1 }, { id: x_safe, published_at: t1 + 10 }]
	now = t1 + 172800
	hidden = |published_at| Age.hides({ now, min_age: 172800, published_at, exclude: [], name: Err(NoName) })
	own = SafeRoc.age_time({ id: x_safe, rows }) == Ok(t1) and SafeRoc.age_time({ id: x, rows }) == Ok(t1) and SafeRoc.age_time({ id: y, rows }) == Ok(t1 - 86400)
	missing = SafeRoc.age_time({ id: x_safe, rows: [{ id: x_safe, published_at: t1 + 10 }] }) == Err(NoRow) and SafeRoc.age_time({ id: x, rows: [] }) == Err(NoRow)
	# The plain row is exactly 2 days old: visible. The twin row alone would be 10 s too young.
	gap = !hidden(t1) and hidden(t1 + 10)
	via = match SafeRoc.age_time({ id: x_safe, rows }) {
		Ok(published_at) => !hidden(published_at)
		Err(_) => Bool.False
	}
	own and missing and gap and via
}

# Q667, Q663 part 5, R-AP16, R-AP83: ONE closure request for a held twin has a list of 2 windows: the twin window, then the plain window of its plain compiler (no second request, no fallback). The twin line and the plain line are separate lines
# for the Worker (R-IK9), so the answer has the twin evidence where present and the plain rows for the rest. A plain compiler has one window as today. A twin with a month name tag keeps its form in both windows.
expect {
	win = |a| { from: Ok(a), to: Ok(a) }
	compilers_of = |window| ClosureRequest.request({ groups: [], entries: [], window }).map_ok(|r| r.compilers)
	rows = [
		("held twin: twin window, then plain window", compilers_of(Held(x_safe)), Ok(Ok([win(x_safe), win(x)]))),
		("held twin, month name form", compilers_of(Held("${m}-safe")), Ok(Ok([win("${m}-safe"), win(m)]))),
		("held plain: one window as today", compilers_of(Held(x)), Ok(Ok([win(x)]))),
		("held release: one window as today", compilers_of(Held("0.1.0")), Ok(Ok([win("0.1.0")]))),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	body = ClosureRequest.body({ groups: [], entries: [], window: Held(x_safe) }) == Ok("{\"compilers\":[{\"from\":\"${x_safe}\",\"to\":\"${x_safe}\"},{\"from\":\"${x}\",\"to\":\"${x}\"}],\"groups\":[],\"hashes\":[]}")
	dbg bad
	bad == [] and body
}
