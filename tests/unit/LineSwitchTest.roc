import lib.NightlyPlan

LineSwitchTest :: [].{}

# Slice 269c2 (docs/slices/269c-release-selection.md, "269c2 tests"), B6, Q269c2-3 (the user, split by where the switch is set). Rules: R-NS5 R-NS2 R-NS3 R-NS8 R-UP6 R-SP12 R-RP1 Q648.
# `nightly = false` with a nightly pin H, and `tln upgrade roc`:
# - the switch is set in `talon.toml` ([toolchain] nightly, the project): the pin moves to the newest fitting release (R-NS5: `upgrade roc` is the fix). `switch_line` is `Releases`: the domain of the free compiler is the release line.
# - the switch is set in `config.toml` (global) or by `TALON_NIGHTLY`: the pin stays (`Stays`), and a note names `tln roc use <release>`.
# - any other case: `Own`: the line of H (the rows of `NightlyplanTest`).
# New signatures: `NightlyPlan.switch_line : { held : Str, nightly : Bool, source : Pin.Source } -> [Own, Releases, Stays]` and `NightlyPlan.switch_note : { held : Str, nightly : Bool, source : Pin.Source } -> Try(Str, [None])`.
# The note is a proposal (TW24): `note: nightly is false (set by <source text>), so the roc pin <pin> stays. To use a release, run: tln roc use <release>` (`<source text>` is `Pin.source_text`: `TALON_NIGHTLY`, `nightly in config.toml`).
# This module calls functions that do not exist yet (red on purpose: a compile error), so it has the driver tests/unit/l0-16.roc.
n1 = "nightly-2026-10-09-258ab27"

expect {
	line = |held, nightly, source| NightlyPlan.switch_line({ held, nightly, source })
	note = |held, nightly, source| NightlyPlan.switch_note({ held, nightly, source })
	rows = [
		("nightly false in talon.toml, a nightly pin: the release line", line(n1, Bool.False, Toml), Releases),
		("nightly false in config.toml, a nightly pin: stays", line(n1, Bool.False, Config), Stays),
		("nightly false by TALON_NIGHTLY, a nightly pin: stays", line(n1, Bool.False, Env), Stays),
		("the switch is on, a nightly pin: its line", line(n1, Bool.True, Toml), Own),
		("the switch is on (config), a nightly pin", line(n1, Bool.True, Config), Own),
		("nightly false in talon.toml, a release pin: its line", line("0.1.0", Bool.False, Toml), Own),
		("nightly false in config.toml, a release pin: its line", line("0.1.0", Bool.False, Config), Own),
		("nightly false, a local build: its line (no free compiler, Q269c2-4)", line("link-dev", Bool.False, Toml), Own),
	]
	notes = [
		("config.toml: the note", note(n1, Bool.False, Config), Ok("note: nightly is false (set by nightly in config.toml), so the roc pin ${n1} stays. To use a release, run: tln roc use <release>")),
		("TALON_NIGHTLY: the note", note(n1, Bool.False, Env), Ok("note: nightly is false (set by TALON_NIGHTLY), so the roc pin ${n1} stays. To use a release, run: tln roc use <release>")),
		("talon.toml: no note, the pin moves", note(n1, Bool.False, Toml), Err(None)),
		("the switch is on: no note", note(n1, Bool.True, Config), Err(None)),
		("a release pin: no note", note("0.1.0", Bool.False, Config), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	bad_notes = notes.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	dbg bad_notes
	bad == [] and bad_notes == []
}
