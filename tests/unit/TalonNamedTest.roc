import lib.Clock
import lib.TalonUpdate
import lib.ToolInstall

TalonNamedTest :: [].{}

# Slice 327 (Design Q732): `tln tool update talon@<version>`, the pure decisions, and the unified age note of a named version. The expected value of each row is the design text (CLI 6.5 R-S2, R-S6, R-T9, Resolution R-C7), not the code. A wrong row prints with `dbg`.
# The names `TalonUpdate.pick_named`, `TalonUpdate.named_note` and the new fields of `ToolInstall.age_note` are a proposal of the test agent (the design gives no signature): the code agent may dispute them (TW18). The texts are proposals of the design (TW24).
# Not in this file: the operand parse (`ToolManageTest`), the flow and the output (the L2 cases `tests/commands/cases/tool/ts*-named*`).

day : U64
day = 86400

pub : Str -> U64
pub = |text| Clock.parse_utc(text) ?? 0

now : U64
now = pub("2026-12-21T12:00:00Z")

# A release of the list: a binary and a sha256sums.txt, published at `at`.
mk : Str, Str -> TalonUpdate.Release
mk = |version, at| { version, tag: "v${version}", published_at: pub(at), bin: Ok({ url: "https://h/v${version}/tln-x64musl", size: 100 }), sums: Ok("https://h/v${version}/sha256sums.txt") }

# R-S2 R-S6 R-T9 Q732: the release that `tln tool update talon@<version>` picks. The checks run in this order, and the first stop wins; each stop is `Usage` (exit 2):
# (1) the selector is not an exact version of 3 parts (a range, a series, `latest`, a pre-release, an empty text): `'<selector>' is not an exact version: use tln tool update talon@1.2.3, or tln tool update talon for the newest release`;
# (2) the version is lower than the installed one (the numbers, `0.9.0` is below `0.10.0`): the text of R-S6 with the install script; (3) the release list has no such release: `roc-talon/talon has no release <version>`;
# (4) the release has no asset for this machine: `roc-talon/talon <version> has no <asset>`. A leading `v` is the same version (`v0.0.6` is `0.0.6`). The version of the text has no `v`. An equal version is `Current`. `min-release-age` does not hide the named release (R-T9).
# `facts` are the facts of `pick`, with `named` (the text after the `@`, as typed) and `os` (the text of the downgrade stop has the Windows form on Windows).
expect {
	show = |list, current, named, os| match TalonUpdate.pick_named({ list, now, min_age: 2 * day, current, asset: "tln-x64musl", exclude: [], named, os }) {
		Ok(Newer(r)) => "newer ${r.version}"
		Ok(Current(r)) => "current ${r.version}"
		Err(fail) => fail.line()
	}
	no_asset = |version, at| { ..mk(version, at), bin: Err(NoAsset) }
	a = mk("0.0.4", "2026-12-01T00:00:00Z")
	b = mk("0.0.5", "2026-12-11T00:00:00Z")
	young = mk("0.0.6", "2026-12-21T00:00:00Z")
	bare = no_asset("0.0.7", "2026-12-05T00:00:00Z")
	list = [a, b, young, bare]
	usage = |text| "tln: error[usage]: ${text}"
	not_exact = |text| usage("'${text}' is not an exact version: use tln tool update talon@1.2.3, or tln tool update talon for the newest release")
	lower = |version, installed| usage("tln tool update does not install an older tln: ${version} is lower than the installed ${installed}. To go back to ${version}, run the install script with --version ${version} (R-S4): curl -fsSL https://roc-talon.org/install.sh | sh -s -- --version ${version}")
	rows = [
		# a higher version: installed, also when it is younger than min-release-age (12 hours old, min-release-age 2d)
		("higher, young: not hidden", show(list, "0.0.5", "0.0.6", Linux), "newer 0.0.6"),
		("a leading v", show(list, "0.0.5", "v0.0.6", Linux), "newer 0.0.6"),
		("higher, not the newest of the list", show(list, "0.0.3", "0.0.4", Linux), "newer 0.0.4"),
		("higher, old enough", show(list, "0.0.4", "0.0.5", Macos), "newer 0.0.5"),
		("0.10.0 is above 0.9.0 (numbers)", show([mk("0.9.0", "2026-09-01T00:00:00Z"), mk("0.10.0", "2026-10-01T00:00:00Z")], "0.9.0", "0.10.0", Linux), "newer 0.10.0"),
		# equal: the result Current (R-S6)
		("equal", show(list, "0.0.5", "0.0.5", Linux), "current 0.0.5"),
		("equal, a leading v", show(list, "0.0.5", "v0.0.5", Linux), "current 0.0.5"),
		# check 1: not exact
		("latest", show(list, "0.0.5", "latest", Linux), not_exact("latest")),
		("a range", show(list, "0.0.5", "^0.0.6", Linux), not_exact("^0.0.6")),
		("a series (1 part)", show(list, "0.0.5", "0", Linux), not_exact("0")),
		("a series (2 parts)", show(list, "0.0.5", "0.0", Linux), not_exact("0.0")),
		("a pre-release", show(list, "0.0.5", "0.4.0-rc1", Linux), not_exact("0.4.0-rc1")),
		("an empty selector", show(list, "0.0.5", "", Linux), not_exact("")),
		("a word", show(list, "0.0.5", "nightly", Linux), not_exact("nightly")),
		("check 1 is before check 2 (the range is lower than the installed)", show(list, "0.0.5", "^0.0.1", Linux), not_exact("^0.0.1")),
		# check 2: lower than installed
		("lower, Linux", show(list, "0.0.5", "0.0.4", Linux), lower("0.0.4", "0.0.5")),
		("lower, Macos", show(list, "0.0.5", "0.0.4", Macos), lower("0.0.4", "0.0.5")),
		("lower, a leading v: the text has no v", show(list, "0.0.5", "v0.0.4", Linux), lower("0.0.4", "0.0.5")),
		("lower, Windows (R-S6: TALON_VERSION and install.ps1)", show(list, "0.0.5", "0.0.4", Windows), usage("tln tool update does not install an older tln: 0.0.4 is lower than the installed 0.0.5. To go back to 0.0.4, run the install script with --version 0.0.4 (R-S4): $env:TALON_VERSION='0.0.4'; irm https://roc-talon.org/install.ps1 | iex")),
		("0.9.0 is lower than 0.10.0 (numbers)", show([mk("0.9.0", "2026-09-01T00:00:00Z"), mk("0.10.0", "2026-10-01T00:00:00Z")], "0.10.0", "0.9.0", Linux), lower("0.9.0", "0.10.0")),
		("check 2 is before check 3 (the lower version is not in the list)", show(list, "0.0.5", "0.0.1", Linux), lower("0.0.1", "0.0.5")),
		# check 3: not in the release list
		("higher, not in the list", show(list, "0.0.5", "0.0.9", Linux), usage("roc-talon/talon has no release 0.0.9")),
		("an empty list", show([], "0.0.5", "0.0.6", Linux), usage("roc-talon/talon has no release 0.0.6")),
		# check 4: no asset for this machine
		("no asset for this machine", show(list, "0.0.5", "0.0.7", Linux), usage("roc-talon/talon 0.0.7 has no tln-x64musl")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-C7 R-T9 R-S2 Q732: the note of a named release that is younger than `min-release-age`. The text has no `note: ` prefix (the flow adds it, as for `kept_note`):
# `roc-talon/talon <version> was released <n> ago, less than min-release-age (<m>) ago. It is used because the version is named.` `Err(None)` for a release that is old enough (at exactly `min_age`: old enough) and for `min_age` 0.
expect {
	note = |at, min_age| TalonUpdate.named_note({ release: mk("0.0.6", at), now, min_age })
	text = |n, m| Ok("roc-talon/talon 0.0.6 was released ${n} ago, less than min-release-age (${m}) ago. It is used because the version is named.")
	rows = [
		("15 hours old", note("2026-12-20T21:00:00Z", 2 * day), text("15h", "2d")),
		("23 hours 59 minutes old", note("2026-12-20T12:01:00Z", 2 * day), text("23h", "2d")),
		("24 hours old", note("2026-12-20T12:00:00Z", 2 * day), text("1d", "2d")),
		("47 hours old", note("2026-12-19T13:00:00Z", 2 * day), text("1d", "2d")),
		("min-release-age 36h", note("2026-12-21T02:00:00Z", 36 * 3600), text("10h", "36h")),
		("exactly min-release-age old: no note", note("2026-12-19T12:00:00Z", 2 * day), Err(None)),
		("old: no note", note("2026-12-01T00:00:00Z", 2 * day), Err(None)),
		("min-release-age 0: no note", note("2026-12-21T11:00:00Z", 0), Err(None)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-T9 R-C7 Q732: `ToolInstall.age_note`, the note of `tln tool install app@1.2.3` when the release is younger than `min-release-age`. It has the same text as the other commands, with the tool name as the id.
# It needs `now` and `min_age` (the old text had the time of the release, `was released at <time>`, and `It is installed because`).
expect {
	note = |age, min_age| ToolInstall.age_note({ name: "acme/foo", version: "1.2.0", published_at: now - age, now, min_age })
	text = |n, m| "acme/foo 1.2.0 was released ${n} ago, less than min-release-age (${m}) ago. It is used because the version is named."
	rows = [
		("1 hour", note(3600, 2 * day), text("1h", "2d")),
		("23 hours 59 minutes", note(23 * 3600 + 59 * 60, 2 * day), text("23h", "2d")),
		("24 hours", note(day, 2 * day), text("1d", "2d")),
		("47 hours", note(47 * 3600, 3 * day), text("1d", "3d")),
		("min-release-age 36h", note(5 * 3600, 36 * 3600), text("5h", "36h")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
