import lib.ToolCompiler

LineToolTest :: [].{}

# Slice 269c2 (docs/slices/269c-release-selection.md, "269c2 tests"), B9, R-T17, Q269c2-1 (b) (the user: a tool with a compiler pin tries its own line first, then the other line). Rules: R-T17 R-T13 R-NS3 R-NS6 Q648 RQ1.
# New signature: `ToolCompiler.candidates_for : { installed : List(Str), pin : Try(Str, [NoPin]) } -> List(Str)`. The ids that option 2 tries, from the installed ids. A local build (`git-`, `link-`, `copy-`) is dropped, a repeat is dropped.
# The line of the pin first, the other line after it. In a line: the newest first (a release by version, never by date; a nightly by the day, then the tag text). The line of the pin is a nightly or a release. With no pin: the releases first, then the nightlies (RQ1 (a)),
# the same as `candidates`. The pin itself is a candidate when it is installed (it is the newest of its line or not). This module calls a function that does not exist yet (red on purpose: a compile error), so it has the driver tests/unit/l0-16.roc.
a = "nightly-2026-10-14-38a3029"

b = "nightly-2026-10-12-2664a27"

c = "nightly-2026-10-05-aaaaaaa"

r010 = "0.1.0"

r011 = "0.1.1"

r020 = "0.2.0"

expect {
	cand = |installed, pin| ToolCompiler.candidates_for({ installed, pin })
	rows = [
		("a nightly pin: the nightlies, newest first, then the releases", cand([a, b, c, r010, r011], Ok(b)), [a, b, c, r011, r010]),
		("a release pin: the releases, newest first, then the nightlies", cand([a, b, c, r010, r011], Ok(r010)), [r011, r010, a, b, c]),
		("the order of the input does not matter", cand([r010, c, r011, a, b], Ok(r010)), [r011, r010, a, b, c]),
		("a release pin, a version is not a date or a text: 0.2.0 before 0.1.1 before 0.1.0", cand([r011, r020, r010, a], Ok(r010)), [r020, r011, r010, a]),
		("a nightly pin, no nightly installed: the releases", cand([r010, r011], Ok(a)), [r011, r010]),
		("a release pin, no release installed: the nightlies", cand([a, c], Ok(r010)), [a, c]),
		("the pin is not installed: the line of the pin is still first", cand([r010, a], Ok(b)), [a, r010]),
		("no pin: the releases first, then the nightlies (RQ1 (a))", cand([a, r010, c, r011], Err(NoPin)), [r011, r010, a, c]),
		("a local build is dropped, with a pin", cand(["git-mine", a, "link-dev", "copy-x", r010], Ok(a)), [a, r010]),
		("only local builds: none", cand(["link-dev", "git-mine"], Ok(a)), []),
		("a repeat is dropped", cand([a, a, r010, r010], Ok(a)), [a, r010]),
		("2 nightlies of one day: the tag text, as `candidates`", cand(["nightly-2026-10-12-aaaaaaa", b, "nightly-2026-10-12-0000000"], Ok(b)), ["nightly-2026-10-12-aaaaaaa", b, "nightly-2026-10-12-0000000"]),
		("nothing installed", cand([], Ok(a)), []),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
