import lib.Answer
import lib.Db
import lib.Prompt
import lib.ToolCompiler
import lib.ToolUpdate

ToolKnownTest :: [].{}

# Slice 296 (Design Q696, Q698; CLI R-T30 step 2, R-T13, R-T14, R-T15, R-T17, R-T21, R-NI8, R-NI17; Resolution 3 R-EF1, R-EF3; Registry R-AP4, R-AP58; CLI R-SH3). The expected value of each row is the text of the design, or a
# proposal of the slice file (TW24), not the code. This module calls functions that do not exist yet (red on purpose: a compile error), so it has the driver tests/unit/l0-24.roc.
#
# New signatures (the code agent may dispute them, TW18):
#
# | Function | Signature |
# | --- | --- |
# | `ToolCompiler.known` | `{ ids : List(Str), pf : Try(Str, [None]), target : Str, digest : Str, facts : List(Db.Fact), bundle : Str, registry : Try({ runs : List(records.Closure.Run), hints : List(records.Closure.Hint) }, [None]) } -> List({ id : Str, rank : [Local, Registry] })` |
# | `ToolCompiler.tryable` | `{ ids : List(Str), pf : Try(Str, [None]), digest : Str, facts : List(Db.Fact), bundle : Str } -> List(Str)` |
# | `ToolCompiler.question` | `{ name : Str, version : Str, pin : Str, size : U64, installed : List(Str), becomes_default : Bool } -> Prompt` |
# | `ToolCompiler.question_allowed` | `{ answer : Answer, installed : List(Str) } -> Bool` |
#
# `known` is R-T30 step 2 for `tool install`, `x`, a project tool build and `tool update` (one function: R-NI17 counts with it too). It gives the candidates of step 2 in the order of the builds (Q698): the releases with a local
# pass first, then the releases with a registry pass, each group in the order of `ids` (R-T17, `ToolCompiler.candidates_for`). Talon builds with the first; on a fail, with the next. An empty list: step 2 found nothing.
# `pf`, `target`, `digest` and `facts` are the inputs of `ToolCompiler.evidence` today (rank 1: a local build pass of the closure, `BuildSkip.decide`). `facts` also holds the check rows of the app bundle (hash `bundle`, target `any`).
# `bundle` is the app hash (the hash of the release bundle, the key of a shared tool build, R-SH3). `registry` is the answer of `GET /v1/artifacts/{bundle}/compat` (R-AP4: `{runs, hints}`, the types of the closure answer,
# records.Closure); `Err(None)` is no answer: the registry is `direct`, `--offline`, the request failed, or it was not sent. `rank` is `Registry` for a registry pass (R-T21: that build is recorded), `Local` for a local pass.
# Q698: a release with a local `fail` or `crash` of the tool (a check of the bundle, or a build of the closure, on any target; not a `hang`, R-RC3) is never a candidate, whatever the registry says. A run of either source counts (`bot` wins over `author`, R-EF3);
# the hints count only when the pair has no run.
# `tryable` (Q698) gives the installed releases that step 3 names and tries, in every mode (option 2, `--roc installed`, non-interactive step 3): `ids` with no local `fail` or `crash` of the tool (a `hang` stays, R-RC3), in the order of `ids`.
# `ToolCompiler.declined_after_build : Str -> Fail` is the cancel of the question after a build was tried in this command (Q698: `Nothing was downloaded.`); `ToolCompiler.declined` stays for a cancel with no build.
# Reuse (the user, 2026-12-04, Design Q696): the code reads the rows with the package code (`Matrix.rows` with the ids as D, `Matrix.real` for R-EF3, `Matrix.shared` for the counts), not a copy of it.

pin = "nightly-2026-10-11-1a2b3c4"

a = "nightly-2026-10-14-38a3029"

b = "nightly-2026-10-12-2664a27"

c = "nightly-2026-10-05-aaaaaaa"

# Real hashes (base58 of 32 bytes): the platform, a dependency, the app bundle (the app hash), another app.
pf = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

dep = "3zDZDG7iHnTKLRPPd5KSrCj4pJq6CPjeT1HyqHAFp6Wm"

tool_app = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

other_app = "J3fdXfd44AGuuqZMdge6UxcjrCJBwHzF2uiQxbu2ZCnr"

host = "x64musl"

digest : Str
digest = ToolCompiler.digest({ bundle: tool_app, hashes: [pf, dep] })

ids3 : List(Str)
ids3 = [a, b, c]

# A run of R-AP4 (R-AP17 form): the rows of one (hash, target, source) with one result on the compilers `from` to `to`.
run = |hash, target, source, result, from, to| { hash, target, source, result, error_digest: if (result == Pass) Err(None) else Ok("d1"), from, to }

bot_pass = |id| run(tool_app, host, Bot, Pass, id, id)

hint = |nightly, target, p, f, cr| { hash: tool_app, nightly, target, pass_count: p, fail_count: f, crash_count: cr }

# A local build row of the closure (the key of `BuildSkip`: the platform hash, the release, the target, the digest).
local : Str, Db.Outcome -> Db.Fact
local = |id, outcome| { hash: pf, nightly: id, target: host, outcome, modules: [], closure: digest }

# A local check row of the app bundle (the check of option 2, `ToolCompiler.check_row`: target `any`, no closure).
checked : Str, Db.Outcome -> Db.Fact
checked = |id, outcome| { hash: tool_app, nightly: id, target: "any", outcome, modules: if (outcome == Fail) ["main.roc"] else [], closure: "" }

reply = |runs, hints| Ok({ runs, hints })

shown : List({ id : Str, rank : [Local, Registry] }) -> Str
shown = |got| if (got.is_empty()) "none" else Str.join_with(got.map(|k| "${k.id} ${if (k.rank == Local) "local" else "registry"}"), ", ")

known_of = |ids, facts, registry| shown(ToolCompiler.known({ ids, pf: Ok(pf), target: host, digest, facts, bundle: tool_app, registry }))

# R-T30 step 2, R-T13, R-T17 (Design Q696, Q698): known to work is a local pass of the closure (rank 1) or a registry pass for the app hash on the host target (rank 2): a run that passes, or, with no run, user hints with a
# pass count and no fail or crash count. The candidates: the local passes first, then the registry passes, each group in the order of R-T17 (the order of `ids`).
expect {
	rows = [
		("nothing: no local fact, an empty answer", known_of(ids3, [], reply([], [])), "none"),
		("rank 1 only, as today: a local build pass of the closure", known_of(ids3, [local(b, Pass)], reply([], [])), "${b} local"),
		("rank 1 with no answer (direct, --offline, a failed request): rank 1 still counts, no stop", known_of(ids3, [local(c, Pass)], Err(None)), "${c} local"),
		("two local passes: R-T17 order", known_of(ids3, [local(c, Pass), local(a, Pass)], Err(None)), "${a} local, ${c} local"),
		("no answer: a registry pass is not known (there is none)", known_of(ids3, [], Err(None)), "none"),
		("rank 2: a bot run that passes, of one compiler", known_of(ids3, [], reply([bot_pass(b)], [])), "${b} registry"),
		("rank 2: an author run that passes (Q698: a run of either source)", known_of(ids3, [], reply([run(tool_app, host, Author, Pass, b, b)], [])), "${b} registry"),
		("rank 2: the run covers the compiler inside its interval (from C to A holds B; Matrix.rows, R-AP17)", known_of([b], [], reply([run(tool_app, host, Bot, Pass, c, a)], [])), "${b} registry"),
		("rank 2: hints with a pass count and no fail or crash count, and no run", known_of(ids3, [], reply([], [hint(b, host, 2, 0, 0)])), "${b} registry"),
		("R-T17: two registry passes, the newer release first", known_of(ids3, [], reply([bot_pass(c), bot_pass(b)], [])), "${b} registry, ${c} registry"),
		("Q698: a local pass of an older release comes before a registry pass of a newer one", known_of(ids3, [local(c, Pass)], reply([bot_pass(a)], [])), "${c} local, ${a} registry"),
		("Q698: a local pass of a newer release, then a registry pass of an older one", known_of(ids3, [local(a, Pass)], reply([bot_pass(b)], [])), "${a} local, ${b} registry"),
		("a release with a local pass and a registry pass is in the local group only", known_of(ids3, [local(b, Pass)], reply([bot_pass(b), bot_pass(c)], [])), "${b} local, ${c} registry"),
		("a registry pass of a compiler that is not installed is not known", known_of(ids3, [], reply([bot_pass(pin)], [hint(pin, host, 5, 0, 0)])), "none"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-T30 step 2 (Design Q696, Q698), R-EF1, R-EF3, R-AP4: what is NOT a registry pass. The rule names the host target and the app hash; the hints count only with no run, and only with no fail and no crash (stricter than the rank 6
# `pass` hint of R-EF3, `pass_count` > `fail_count` + `crash_count`). R-EF3: in rank 2 a `bot` row wins over an `author` row. Q698: a local fail of the tool (a check or a build, any target) excludes the release.
expect {
	rows = [
		("hints with a fail count (3 pass, 1 fail: a rank 6 pass hint of R-EF3, but not a pass here)", known_of(ids3, [], reply([], [hint(b, host, 3, 1, 0)])), "none"),
		("hints with a crash count", known_of(ids3, [], reply([], [hint(b, host, 3, 0, 1)])), "none"),
		("hints with no pass count", known_of(ids3, [], reply([], [hint(b, host, 0, 0, 0)])), "none"),
		("a bot run that fails", known_of(ids3, [], reply([run(tool_app, host, Bot, Fail, b, b)], [])), "none"),
		("an author run that fails", known_of(ids3, [], reply([run(tool_app, host, Author, Fail, b, b)], [])), "none"),
		("a bot run that hangs", known_of(ids3, [], reply([run(tool_app, host, Bot, Hang, b, b)], [])), "none"),
		("a bot run that crashes", known_of(ids3, [], reply([run(tool_app, host, Bot, Crash, b, b)], [])), "none"),
		("a bot pass on another target", known_of(ids3, [], reply([run(tool_app, "arm64mac", Bot, Pass, b, b)], [])), "none"),
		("a bot pass on the target any (a check, not a build on the host)", known_of(ids3, [], reply([run(tool_app, "any", Bot, Pass, b, b)], [])), "none"),
		("hints on another target", known_of(ids3, [], reply([], [hint(b, "arm64mac", 4, 0, 0)])), "none"),
		("a bot pass of another hash (the platform)", known_of(ids3, [], reply([run(pf, host, Bot, Pass, b, b)], [])), "none"),
		("hints of another hash", known_of(ids3, [], reply([], [{ hash: other_app, nightly: b, target: host, pass_count: 4, fail_count: 0, crash_count: 0 }])), "none"),
		("R-EF3: a bot fail wins over an author pass of the pair", known_of(ids3, [], reply([run(tool_app, host, Author, Pass, b, b), run(tool_app, host, Bot, Fail, b, b)], [])), "none"),
		("R-EF3: a bot pass wins over an author fail of the pair", known_of(ids3, [], reply([run(tool_app, host, Author, Fail, b, b), bot_pass(b)], [])), "${b} registry"),
		("Q698: a bot fail and hints that pass: the run decides (hints only with no run)", known_of(ids3, [], reply([run(tool_app, host, Bot, Fail, b, b)], [hint(b, host, 9, 0, 0)])), "none"),
		("Q698: an author fail and hints that pass: the run decides", known_of(ids3, [], reply([run(tool_app, host, Author, Fail, b, b)], [hint(b, host, 9, 0, 0)])), "none"),
		("a bot pass and hints that fail: the run decides", known_of(ids3, [], reply([bot_pass(b)], [hint(b, host, 1, 5, 0)])), "${b} registry"),
		("Q698: a local build fail of the closure excludes the release, also with a bot pass", known_of(ids3, [local(b, Fail)], reply([bot_pass(b)], [])), "none"),
		("Q698: a local build fail of the closure excludes the release, also with hints that pass", known_of(ids3, [local(b, Fail)], reply([], [hint(b, host, 4, 0, 0)])), "none"),
		("Q698: a local build fail on another target excludes the release (any target)", known_of(ids3, [{ hash: pf, nightly: b, target: "arm64mac", outcome: Fail, modules: [], closure: digest }], reply([bot_pass(b)], [])), "none"),
		("Q698: a local check fail of the app bundle (target any) excludes the release", known_of(ids3, [checked(b, Fail)], reply([bot_pass(b)], [])), "none"),
		("Q698: a local build crash of the closure excludes the release (a crash is a fail here)", known_of(ids3, [local(b, Crash)], reply([bot_pass(b)], [])), "none"),
		("Q698: a local check crash of the app bundle excludes the release", known_of(ids3, [checked(b, Crash)], reply([bot_pass(b)], [])), "none"),
		("Q698, R-RC3: a local build hang does not exclude (a busy machine can cause it): the registry pass counts", known_of(ids3, [local(b, Hang)], reply([bot_pass(b)], [])), "${b} registry"),
		("Q698, R-RC3: a local check hang does not exclude", known_of(ids3, [checked(b, Hang)], reply([bot_pass(b)], [])), "${b} registry"),
		("a local check pass of the app bundle is no local pass of a build, and does not exclude", known_of(ids3, [checked(b, Pass)], reply([bot_pass(b)], [])), "${b} registry"),
		("per release: a local fail of B does not block a registry pass of C", known_of(ids3, [local(b, Fail)], reply([bot_pass(b), bot_pass(c)], [])), "${c} registry"),
		("a local fail of another closure (another digest) is not a fail of this tool", known_of(ids3, [{ hash: pf, nightly: b, target: host, outcome: Fail, modules: [], closure: "other" }], reply([bot_pass(b)], [])), "${b} registry"),
		("a check fail of another app is not a fail of this tool", known_of(ids3, [{ hash: other_app, nightly: b, target: "any", outcome: Fail, modules: ["main.roc"], closure: "" }], reply([bot_pass(b)], [])), "${b} registry"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-T30 step 2: the platform has no hash (a path entry or a foreign URL): rank 1 has no key (`ToolCompiler.evidence`), but the registry pass is of the app hash, so it still selects. A local build of the `ids` never comes in
# (`candidates_for` drops it), and with no ids nothing is known.
expect {
	no_pf = |registry| shown(ToolCompiler.known({ ids: ids3, pf: Err(None), target: host, digest, facts: [local(b, Pass)], bundle: tool_app, registry }))
	rows = [
		("no platform hash, no answer: nothing", no_pf(Err(None)), "none"),
		("no platform hash, a bot pass of the app hash", no_pf(reply([bot_pass(c)], [])), "${c} registry"),
		("no installed release", known_of([], [local(b, Pass)], reply([bot_pass(b)], [hint(b, host, 3, 0, 0)])), "none"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-T30 step 3, R-NI8 (Design Q698): option 2 names and tries only the installed releases with no local fail of the tool (a check of the bundle or a build of the closure, any target), in the order of `ids`. A release whose
# step 2 build failed has that fail (R-T21), so it is not tried again. A pass, a fail of another tool, and a release with no fact stay.
expect {
	try_of = |facts| ToolCompiler.tryable({ ids: ids3, pf: Ok(pf), digest, facts, bundle: tool_app })
	rows = [
		("no fact: all, in order", try_of([]), ids3),
		("a build fail of the closure (the step 2 build) drops the release", try_of([local(a, Fail)]), [b, c]),
		("a build fail on another target drops it too", try_of([{ hash: pf, nightly: c, target: "arm64mac", outcome: Fail, modules: [], closure: digest }]), [a, b]),
		("a check fail of the bundle drops the release", try_of([checked(b, Fail)]), [a, c]),
		("passes do not drop", try_of([local(a, Pass), checked(b, Pass)]), ids3),
		("a fail of another closure or of another app does not drop", try_of([{ hash: pf, nightly: a, target: host, outcome: Fail, modules: [], closure: "other" }, { hash: other_app, nightly: b, target: "any", outcome: Fail, modules: [], closure: "" }]), ids3),
		("all failed: nothing to try", try_of([local(a, Fail), checked(b, Fail), checked(c, Fail)]), []),
		("a build crash drops the release", try_of([local(a, Crash)]), [b, c]),
		("a check crash drops the release", try_of([checked(c, Crash)]), [a, b]),
		("R-RC3: a hang does not drop (build or check)", try_of([local(a, Hang), checked(b, Hang)]), ids3),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-NI17, R-T30 (`tool update`: steps 1, 2 and 4), Design Q696: the prompt counts a compiler only when step 1 and step 2 find no installed release for that tool. Step 2 is the same `known` (a registry pass counts as it does
# for `tool install`). Two tools with the same pin: the pin is counted when one of them has no known release.
expect {
	installed = [a, c]
	job = |registry, facts| ToolCompiler.known({ ids: ToolCompiler.candidates_for({ installed, pin: Ok(pin) }), pf: Ok(pf), target: host, digest, facts, bundle: tool_app, registry })
	needed : List(List({ id : Str, rank : [Local, Registry] })) -> List(Str)
	needed = |jobs| ToolUpdate.downloads({ pins: jobs.keep_if(|j| j.is_empty()).map(|_| pin), installed })
	rows = [
		("a registry pass: no download is counted", needed([job(reply([bot_pass(c)], []), [])]), []),
		("hints that pass: no download is counted", needed([job(reply([], [hint(a, host, 1, 0, 0)]), [])]), []),
		("hints with a fail: the pin is counted", needed([job(reply([], [hint(a, host, 1, 1, 0)]), [])]), [pin]),
		("no answer (direct): rank 1 only, the pin is counted", needed([job(Err(None), [])]), [pin]),
		("no answer, a local pass: no download", needed([job(Err(None), [local(c, Pass)])]), []),
		("a registry pass of a release with a local fail: the pin is counted", needed([job(reply([bot_pass(c)], []), [local(c, Fail)])]), [pin]),
		("two tools, one is known by the registry, one is not: one pin", needed([job(reply([bot_pass(a)], []), []), job(reply([], []), [])]), [pin]),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

head : Str
head = "acme/foo 1.4.0 was tested with compiler release ${pin}. It is not installed."

question_of : { installed : List(Str), becomes_default : Bool } -> Prompt
question_of = |x| ToolCompiler.question({ name: "acme/foo", version: "1.4.0", pin, size: 73_000_000, installed: x.installed, becomes_default: x.becomes_default })

# R-NI8, R-T14, R-T15, R-T17, R-NR2, R-NM9 (Design Q696): in interactive mode, one question before any build: 1 download the pin, 2 try the installed releases (only when there are any; it names them in the order of R-T17), 3 cancel.
# `installed` is the list of `ToolCompiler.tryable` (Q698: no release with a local fail of the tool); the question also orders it and drops a local build.
# Default: option 1. `installed` are the ids of `Launch.toolchains!` as they come: the question orders them with `candidates_for` (the pin line first, newer first) and drops a local build (R-NS6: it is never tried).
# With no release to try, the question is the prompt of R-T15 (options 1 and 3, the text of today). The text of option 2 and its answer line are proposals (TW24, R-OUT2).
expect {
	two = question_of({ installed: [c, "link-dev", a], becomes_default: Bool.False })
	none = question_of({ installed: [], becomes_default: Bool.False })
	rows = [
		("R-T14: options 1, 2 (named, newer first, no local build) and 3", two.question, "${head}\n\n  1) Download ${pin} (73.0 MB)    [default]\n  2) Try the installed compilers: ${a}, ${c}\n  3) Cancel\n\nSelect an option"),
		("one release: the same form", question_of({ installed: [b], becomes_default: Bool.False }).question, "${head}\n\n  1) Download ${pin} (73.0 MB)    [default]\n  2) Try the installed compilers: ${b}\n  3) Cancel\n\nSelect an option"),
		("R-T30: the line about the default comes before the options", question_of({ installed: [a], becomes_default: Bool.True }).question, "${head}\nIt becomes the default compiler.\n\n  1) Download ${pin} (73.0 MB)    [default]\n  2) Try the installed compilers: ${a}\n  3) Cancel\n\nSelect an option"),
		("R-T15: no release installed: options 1 and 3 only", none.question, "${head}\n\n  1) Download ${pin} (73.0 MB)    [default]\n  3) Cancel\n\nSelect an option"),
		("only local builds installed: nothing to try, options 1 and 3", question_of({ installed: ["link-dev", "git-mine"], becomes_default: Bool.False }).question, none.question),
		("the prompt text and its range", Prompt.text(two), "${head}\n\n  1) Download ${pin} (73.0 MB)    [default]\n  2) Try the installed compilers: ${a}, ${c}\n  3) Cancel\n\nSelect an option [1-3, default 1] "),
		("the default is option 1", Str.inspect(two.default), "Option(1)"),
		("the shape", Str.inspect(two.shape), "Options(3)"),
		("the kind and the answer flags (R-T16, R-NR6)", Str.inspect(two.kind), "Required([\"--roc pinned\", \"--roc installed\", \"TALON_AUTO_INSTALL=yes\"])"),
		("the id", two.id, "tool-compiler"),
		("the subject", two.subject, "the compiler ${pin}"),
		("the answer line of option 1", (two.answer_line)(Option(1)), "downloading ${pin} (73.0 MB)"),
		("the answer line of option 2: the line of the try (R-NM6)", (two.answer_line)(Option(2)), "trying 2 installed compiler releases"),
		("the answer line of option 3", (two.answer_line)(Option(3)), "cancelled"),
		("--yes answers option 1 (R-NM9)", Str.inspect(Prompt.decide(two, { mode: NonInteractive, yes: Bool.True, flag: Err(NoFlag) })), "Use(Option(1))"),
		("a person is asked", Str.inspect(Prompt.decide(two, { mode: Interactive, yes: Bool.False, flag: Err(NoFlag) })), "Ask"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-NI8 (Design Q696): the answers that the question takes. Option 2 only when the question shows it (a release to try). Any other answer: the command asks again.
expect {
	ok = |answer, installed| if (ToolCompiler.question_allowed({ answer, installed })) "y" else "n"
	rows = [
		("1 with releases", ok(Option(1), [a]), "y"),
		("2 with releases", ok(Option(2), [a]), "y"),
		("3 with releases", ok(Option(3), [a]), "y"),
		("4", ok(Option(4), [a]), "n"),
		("yes", ok(Yes, [a]), "n"),
		("1 with none", ok(Option(1), []), "y"),
		("2 with none: not shown", ok(Option(2), []), "n"),
		("2 with only a local build: not shown", ok(Option(2), ["link-dev"]), "n"),
		("3 with none", ok(Option(3), []), "y"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-NI8 option 3, Design Q698: the cancel after a build was tried in the command (a failed step 2 build) says only that nothing was downloaded. With no build tried, the text of `declined` stays.
expect {
	pin_ = "nightly-2026-10-12-2664a27"
	rows = [
		("after a tried build", ToolCompiler.declined_after_build(pin_).line(), "tln: error[consent]: the compiler ${pin_} is not installed. Nothing was downloaded. Run: tln roc install ${pin_}, pass --roc pinned, or set TALON_AUTO_INSTALL=yes."),
		("no build tried: the text of today", ToolCompiler.declined(pin_).line(), "tln: error[consent]: the compiler ${pin_} is not installed. Nothing was downloaded and nothing was built. Run: tln roc install ${pin_}, pass --roc pinned, or set TALON_AUTO_INSTALL=yes."),
		("the kind: Consent (exit 13)", Str.inspect(ToolCompiler.declined_after_build(pin_).kind), "Consent"),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}
