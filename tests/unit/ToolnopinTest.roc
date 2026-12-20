import lib.Db
import lib.Mode
import lib.Prompt
import lib.ToolCompiler
import lib.ToolNoPin

ToolnopinTest :: [].{}

# Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725; CLI R-T30, R-NI8, R-DL1 to R-DL6, R-SO23). Pure: a tool whose app header has no `roc:` pin. Red now: each function of `ToolNoPin` is `crash "todo"`.
# The texts P1 to P4 are proposals (TW24): the human accepts or changes them at the review. Rows that the design does not decide are in the questions of the slice file and are not here.

a = "nightly-2026-10-17-601b54c"

b = "nightly-2026-10-14-38a3029"

c = "nightly-2026-10-12-2664a27"

d = "nightly-2026-10-05-aaaaaaa"

pf = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

bundle = "4twpCGuT3exMfoM14WfkZEh7vP976csuzgq5cJiGuD6d"

other_bundle = "Qvo1hhn2s2AjTeVZGsRwHQ2uUR86QtTzT8zjSSBVpwa"

digest = "ecddc5cc8b779664cd9e82d8e85a1ee4b3ad4e4e04c3ba954e8a0005ec6bddfc"

host = "x64musl"

yn : Bool -> Str
yn = |x| if (x) "y" else "n"

shown : Try(ToolNoPin.Candidate, [None]) -> Str
shown = |got| match got {
	Ok({ id, why: Registry }) => "registry ${id}"
	Ok({ id, why: Channel }) => "channel ${id}"
	Err(None) => "none"
}

cand : { passes : List(Str), channel : Try(Str, [None]), failed : List(Str) } -> Str
cand = |run| shown(ToolNoPin.candidate(run))

# U4 (Q725 (3)): the candidate of the download is the newest release that the registry knows to pass, whatever the order of the list, else the newest release of the channel (R-SO23).
expect {
	rows = [
		(cand({ passes: [c], channel: Ok(a), failed: [] }), "registry ${c}"),
		(cand({ passes: [d, b, c], channel: Ok(a), failed: [] }), "registry ${b}"),
		(cand({ passes: [b, c, d], channel: Ok(a), failed: [] }), "registry ${b}"),
		(cand({ passes: [], channel: Ok(a), failed: [] }), "channel ${a}"),
		(cand({ passes: [], channel: Ok(a), failed: [b, c] }), "channel ${a}"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U5: a release that already failed for this app on this machine is not offered. The registry pass that failed is skipped (the next pass, else the channel). The channel release that failed is skipped. Nothing left: `Err(None)`, no candidate.
expect {
	rows = [
		(cand({ passes: [b, c], channel: Ok(a), failed: [b] }), "registry ${c}"),
		(cand({ passes: [b], channel: Ok(a), failed: [b] }), "channel ${a}"),
		(cand({ passes: [b], channel: Ok(a), failed: [b, a] }), "none"),
		(cand({ passes: [], channel: Ok(a), failed: [a] }), "none"),
		(cand({ passes: [], channel: Err(None), failed: [] }), "none"),
		(cand({ passes: [b], channel: Err(None), failed: [b] }), "none"),
		(cand({ passes: [b], channel: Err(None), failed: [] }), "registry ${b}"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U11 (`direct`, or a failed compat request): the caller passes no registry release, so the candidate is the newest of the channel, with no stop.
expect {
	rows = [
		(cand({ passes: [], channel: Ok(c), failed: [] }), "channel ${c}"),
		(cand({ passes: [], channel: Ok(c), failed: [d] }), "channel ${c}"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

fact : { hash : Str, nightly : Str, target : Str, outcome : Db.Outcome, closure : Str } -> Db.Fact
fact = |f| { hash: f.hash, nightly: f.nightly, target: f.target, outcome: f.outcome, modules: [], closure: f.closure }

build_row : Str, Db.Outcome -> Db.Fact
build_row = |id, outcome| fact({ hash: pf, nightly: id, target: host, outcome, closure: digest })

check_row : Str, Db.Outcome -> Db.Fact
check_row = |id, outcome| fact({ hash: bundle, nightly: id, target: "any", outcome, closure: "" })

order : { installed : List(Str), selected : Str, facts : List(Db.Fact) } -> List(Str)
order = |run| ToolNoPin.try_list({ installed: run.installed, selected: run.selected, pf: Ok(pf), digest, facts: run.facts, bundle })

# U3 (R-T17, R-T30 step 3): the installed releases that the try runs. Newer before older, whatever the order of the list. The selected release is first. A selected release that is not installed, or a local build, changes nothing (R-NS6). No epoch of a pin.
expect {
	rows = [
		(order({ installed: [], selected: "", facts: [] }), []),
		(order({ installed: [d, b, c], selected: "", facts: [] }), [b, c, d]),
		(order({ installed: [b, c, d], selected: "", facts: [] }), [b, c, d]),
		(order({ installed: [b, c, d], selected: c, facts: [] }), [c, b, d]),
		(order({ installed: [b, c, d], selected: d, facts: [] }), [d, b, c]),
		(order({ installed: [b, c, d], selected: b, facts: [] }), [b, c, d]),
		(order({ installed: [b, c, d], selected: a, facts: [] }), [b, c, d]),
		(order({ installed: [b, "link-dev", c, "git-0123abcd", "copy-x"], selected: "", facts: [] }), [b, c]),
		(order({ installed: [b, "link-dev", c], selected: "link-dev", facts: [] }), [b, c]),
		(order({ installed: ["link-dev"], selected: "link-dev", facts: [] }), []),
		# N1 (answer of 2026-12-20): releases first, then nightlies, newer before older in each group, and the selected release before all.
		(order({ installed: ["0.1.0", b, c], selected: "", facts: [] }), ["0.1.0", b, c]),
		(order({ installed: [b, "0.1.0", c], selected: "", facts: [] }), ["0.1.0", b, c]),
		(order({ installed: ["0.1.0", "0.2.0", b, c], selected: "", facts: [] }), ["0.2.0", "0.1.0", b, c]),
		(order({ installed: [d, "0.1.0", b], selected: c, facts: [] }), ["0.1.0", b, d]),
		(order({ installed: [d, "0.1.0", b, c], selected: c, facts: [] }), [c, "0.1.0", b, d]),
		(order({ installed: ["0.1.0", b, c], selected: b, facts: [] }), [b, "0.1.0", c]),
		(order({ installed: ["0.1.0", "0.2.0", b], selected: "0.1.0", facts: [] }), ["0.1.0", "0.2.0", b]),
		(order({ installed: ["0.1.0", b, c], selected: "", facts: [build_row("0.1.0", Fail)] }), [b, c]),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U3, Q698 (R-T30, R-RC3): a release with a local `fail` or `crash` of the tool is not tried: a build of this closure (any target), or a check of this bundle. A release that U2 built and that failed in this command has such a row in `facts`. A `hang` stays.
# A row of another bundle or another closure, and a pass, change nothing. With no platform hash a build row cannot match, and a check row still does.
expect {
	all = [b, c, d]
	other_build = fact({ hash: pf, nightly: c, target: host, outcome: Fail, closure: "other" })
	other_check = fact({ hash: other_bundle, nightly: c, target: "any", outcome: Fail, closure: "" })
	other_target = fact({ hash: pf, nightly: c, target: "arm64musl", outcome: Fail, closure: digest })
	rows = [
		(order({ installed: all, selected: "", facts: [build_row(c, Fail)] }), [b, d]),
		(order({ installed: all, selected: "", facts: [build_row(c, Crash)] }), [b, d]),
		(order({ installed: all, selected: "", facts: [check_row(b, Fail)] }), [c, d]),
		(order({ installed: all, selected: "", facts: [check_row(b, Crash)] }), [c, d]),
		(order({ installed: all, selected: "", facts: [build_row(b, Fail), check_row(c, Fail)] }), [d]),
		(order({ installed: all, selected: "", facts: [build_row(b, Fail), check_row(c, Fail), build_row(d, Crash)] }), []),
		(order({ installed: all, selected: c, facts: [build_row(c, Fail)] }), [b, d]),
		(order({ installed: all, selected: "", facts: [build_row(c, Hang)] }), all),
		(order({ installed: all, selected: "", facts: [check_row(c, Hang)] }), all),
		(order({ installed: all, selected: "", facts: [build_row(c, Pass), check_row(b, Pass)] }), all),
		(order({ installed: all, selected: "", facts: [other_build, other_check] }), all),
		(order({ installed: all, selected: "", facts: [other_target] }), [b, d]),
		(ToolNoPin.try_list({ installed: all, selected: "", pf: Err(None), digest, facts: [build_row(c, Fail), check_row(b, Fail)], bundle }), [c, d]),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

want_text : { id : Str, roc : [Auto, Pinned, Installed], auto : [Ask, Yes, No], yes : Bool, mode : Mode, tried : List(ToolCompiler.Tried) } -> Str
want_text = |run| match ToolNoPin.decide({ id: run.id, name: "acme/foo", version: "1.4.0", roc: run.roc, auto: run.auto, yes: run.yes, mode: run.mode, tried: run.tried }) {
	Download => "download"
	TryInstalled => "try"
	Ask => "ask"
	NeedTty => "tty"
	Stop(fail) => fail.line()
}

# U7 (R-T16, R-NM5, R-NM9, R-DL4, R-DL5): the flags for the download of the candidate. `--roc pinned` is exit 2 (no pin), in each mode. `--roc installed` is the try only: no download in any mode, also with `--yes` and `TALON_AUTO_INSTALL`. `--yes` and `TALON_AUTO_INSTALL=yes` are the consent.
# A person is asked. No person and no consent: exit 13, and the text does not name `--roc pinned`. `TALON_AUTO_INSTALL=no` refuses with no prompt (the text of today).
expect {
	run = |roc, auto, yes, mode| want_text({ id: a, roc, auto, yes, mode, tried: [] })
	pinned = "tln: error[usage]: --roc pinned needs a roc: pin, and acme/foo 1.4.0 has none. Leave out --roc, or pass --roc installed."
	consent = "tln: error[consent]: no installed compiler release can build acme/foo 1.4.0. It has no roc: pin. To download ${a}, pass --yes or set TALON_AUTO_INSTALL=yes."
	refused = "tln: error[consent]: the compiler ${a} is not installed. TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install ${a}, pass --allow-downloads, or set TALON_AUTO_INSTALL=yes."
	rows = [
		(run(Pinned, Ask, Bool.False, Interactive), pinned),
		(run(Pinned, Ask, Bool.False, NonInteractive), pinned),
		(run(Pinned, Ask, Bool.False, NeedsTty), pinned),
		(run(Pinned, Yes, Bool.True, NonInteractive), pinned),
		(run(Pinned, No, Bool.False, NonInteractive), pinned),
		(run(Installed, Ask, Bool.False, Interactive), "try"),
		(run(Installed, Ask, Bool.False, NonInteractive), "try"),
		(run(Installed, Ask, Bool.False, NeedsTty), "try"),
		(run(Installed, No, Bool.False, NonInteractive), "try"),
		(run(Installed, Yes, Bool.True, NonInteractive), "try"),
		(run(Auto, Yes, Bool.False, NonInteractive), "download"),
		(run(Auto, Yes, Bool.False, Interactive), "download"),
		(run(Auto, Ask, Bool.True, NonInteractive), "download"),
		(run(Auto, Ask, Bool.True, Interactive), "download"),
		(run(Auto, No, Bool.True, NonInteractive), "download"),
		(run(Auto, Ask, Bool.False, Interactive), "ask"),
		(run(Auto, Ask, Bool.False, NeedsTty), "tty"),
		(run(Auto, Ask, Bool.False, NonInteractive), consent),
		(run(Auto, No, Bool.False, NonInteractive), refused),
		(run(Auto, No, Bool.False, Interactive), refused),
		(run(Auto, No, Bool.False, NeedsTty), refused),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

t1 = ToolCompiler.tried_of({ id: b, stage: Check, class: Fail(2), errors: [{ file: NoFile, title: "type mismatch", message: "m" }] })

t2 = ToolCompiler.tried_of({ id: c, stage: Build, class: Fail(1), errors: [] })

# U4, U7 (P3): the stop with no person and no consent names the releases that were tried and the flags that work (`--yes`, `TALON_AUTO_INSTALL=yes`). It is the text of the stop after `--roc installed` too. Kind `Consent`: exit 13.
expect {
	stop = |tried| ToolNoPin.stop({ name: "acme/foo", version: "1.4.0", id: a, tried })
	rows = [
		(stop([]).line(), "tln: error[consent]: no installed compiler release can build acme/foo 1.4.0. It has no roc: pin. To download ${a}, pass --yes or set TALON_AUTO_INSTALL=yes."),
		(stop([t1]).line(), "tln: error[consent]: no installed compiler release built acme/foo 1.4.0 (${b}: check failed: type mismatch). It has no roc: pin. To download ${a}, pass --yes or set TALON_AUTO_INSTALL=yes."),
		(stop([t1, t2]).line(), "tln: error[consent]: no installed compiler release built acme/foo 1.4.0 (${b}: check failed: type mismatch; ${c}: build failed). It has no roc: pin. To download ${a}, pass --yes or set TALON_AUTO_INSTALL=yes."),
		(want_text({ id: a, roc: Auto, auto: Ask, yes: Bool.False, mode: NonInteractive, tried: [t1, t2] }), stop([t1, t2]).line()),
		(yn(Str.contains(stop([t1]).line(), "--roc pinned")), "n"),
		(Str.inspect(stop([]).kind), "Consent"),
		(Str.inspect(ToolNoPin.pinned_failure({ name: "acme/foo", version: "1.4.0" }).kind), "Usage"),
		(ToolNoPin.pinned_failure({ name: "acme/foo", version: "1.4.0" }).line(), "tln: error[usage]: --roc pinned needs a roc: pin, and acme/foo 1.4.0 has none. Leave out --roc, or pass --roc installed."),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U8 (P1): one line on stderr after the build says which release built the tool and that the app names none.
expect {
	rows = [
		(ToolNoPin.built_line({ id: b }), "built with ${b} (the app has no roc: pin)"),
		(ToolNoPin.built_line({ id: "0.1.0" }), "built with 0.1.0 (the app has no roc: pin)"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

prompt_of : { why : [Registry, Channel], tried : List(ToolCompiler.Tried), becomes_default : Bool } -> Prompt
prompt_of = |facts| ToolNoPin.prompt({ name: "acme/foo", version: "1.4.0", id: a, why: facts.why, size: 73_100_000, tried: facts.tried, becomes_default: facts.becomes_default })

head_channel : Str
head_channel = "acme/foo 1.4.0 has no roc: pin. ${a} is the newest release. It is not installed."

head_registry : Str
head_registry = "acme/foo 1.4.0 has no roc: pin. The registry says that ${a} builds it. It is not installed."

menu : Str
menu = "\n\n  1) Download ${a} (73.1 MB)    [default]\n  3) Cancel\n\nSelect an option"

# U4 (P2; R-NI8, R-NR2, R-NR6, R-NM9): the prompt of the download. It says why it asks, where the candidate comes from, the size, and the options 1 and 3 (no option 2: the try ran before). The line about the default and the list of the failed releases are as for an app with a pin.
# It is a Required prompt (R-NM5) with its own answer flags: `--roc pinned` is not one of them (it is exit 2). The default is option 1. `--yes` answers option 1. No person and no flag gives the stop of `Prompt.decide`.
expect {
	plain = prompt_of({ why: Channel, tried: [], becomes_default: Bool.False })
	rows = [
		(plain.question, "${head_channel}${menu}"),
		(prompt_of({ why: Registry, tried: [], becomes_default: Bool.False }).question, "${head_registry}${menu}"),
		(prompt_of({ why: Channel, tried: [], becomes_default: Bool.True }).question, "${head_channel}\nIt becomes the default compiler.${menu}"),
		(prompt_of({ why: Channel, tried: [t1, t2], becomes_default: Bool.False }).question, "${head_channel}\nNo installed compiler release built it:\n  ${b}: check failed: type mismatch\n  ${c}: build failed${menu}"),
		(prompt_of({ why: Registry, tried: [t1], becomes_default: Bool.True }).question, "${head_registry}\nIt becomes the default compiler.\nNo installed compiler release built it:\n  ${b}: check failed: type mismatch${menu}"),
		(Prompt.text(plain), "${head_channel}${menu} [1-3, default 1] "),
		(plain.id, "tool-compiler"),
		(Str.inspect(plain.kind), "Required([\"--roc installed\", \"TALON_AUTO_INSTALL=yes\"])"),
		(Str.inspect(plain.shape), "Options(3)"),
		(Str.inspect(plain.default), "Option(1)"),
		(plain.subject, "the compiler ${a}"),
		((plain.answer_line)(Option(1)), "downloading ${a} (73.1 MB)"),
		((prompt_of({ why: Channel, tried: [], becomes_default: Bool.True }).answer_line)(Option(1)), "downloading ${a} (73.1 MB), the default compiler"),
		((plain.answer_line)(Option(3)), "cancelled"),
		(Str.inspect(Prompt.decide(plain, { mode: NonInteractive, yes: Bool.True, flag: Err(NoFlag) })), "Use(Option(1))"),
		(Str.inspect(Prompt.decide(plain, { mode: Interactive, yes: Bool.False, flag: Err(NoFlag) })), "Ask"),
		(
			match Prompt.decide(plain, { mode: NonInteractive, yes: Bool.False, flag: Err(NoFlag) }) {
				Stop(fail) => fail.line()
				_ => "no stop"
			},
			"tln: error[consent]: the compiler ${a} needs consent. Pass --roc installed or TALON_AUTO_INSTALL=yes or --yes.",
		),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U4 option 3 (P5; R-NI8, R-NM5): the cancel is exit 13 and tells that nothing was downloaded, and whether a build ran (U3 can have built the app). It does not offer `--roc pinned`: that flag is exit 2 for an app with no pin.
expect {
	rows = [
		(ToolNoPin.declined({ id: a, built: Bool.False }).line(), "tln: error[consent]: the compiler ${a} is not installed. Nothing was downloaded and nothing was built. Run: tln roc install ${a}, pass --yes, or set TALON_AUTO_INSTALL=yes."),
		(ToolNoPin.declined({ id: a, built: Bool.True }).line(), "tln: error[consent]: the compiler ${a} is not installed. Nothing was downloaded. Run: tln roc install ${a}, pass --yes, or set TALON_AUTO_INSTALL=yes."),
		(Str.inspect(ToolNoPin.declined({ id: a, built: Bool.False }).kind), "Consent"),
		(yn(Str.contains(ToolNoPin.declined({ id: a, built: Bool.True }).line(), "--roc pinned")), "n"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U4, N7 (answer of 2026-12-20): the registry candidate must be in the registry's compiler list. A pass for a release that is not in the list is no candidate (the caller then uses the newest of the channel). An installed release is not a download. The other tag form of the same release is the same release.
expect {
	passes = |known, list, installed| ToolNoPin.passes({ known, list, installed })
	rows = [
		(passes([a], [a, b], []), [a]),
		(passes([a, b], [b, c], []), [b]),
		(passes([a], [b, c], []), []),
		(passes([a, b], [a, b], [a]), [b]),
		(passes([a, b, c], [c, b, a], []), [a, b, c]),
		(passes([], [a], []), []),
		(passes([a], [], []), []),
		(passes([b], ["nightly-2026-October-14-38a3029"], []), [b]),
		(passes([b], [b], ["nightly-2026-October-14-38a3029"]), []),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}

# U5, N3 (P8; R-EC11): no candidate is left: exit 11 (kind `AppError`). The text says that the app has no pin, and what the person can do. With releases tried now, it lists them (R-T20).
expect {
	stop = |tried| ToolNoPin.no_candidate({ name: "acme/foo", version: "1.4.0", tried })
	rows = [
		(stop([t1]).line(), "tln: error[app_error]: no compiler release built acme/foo 1.4.0 (${b}: check failed: type mismatch). The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again."),
		(stop([t1, t2]).line(), "tln: error[app_error]: no compiler release built acme/foo 1.4.0 (${b}: check failed: type mismatch; ${c}: build failed). The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again."),
		(stop([]).line(), "tln: error[app_error]: no compiler release can build acme/foo 1.4.0: the ones that tln can use failed for it before. The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again."),
		(Str.inspect(stop([t1]).kind), "AppError"),
	]
	bad = rows.keep_if(|(got, want)| got != want)
	dbg bad
	bad == []
}
