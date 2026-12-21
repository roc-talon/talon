import records.VersionPrefix

VersionPrefixTest :: [].{}

# W0 tests of slice 329a (docs/slices/329-version-in-prefix.md, Design Q735, rules V1, V2, V7; CLI R-DI4, R-DI5): `VersionPrefix.strip`, the stable prefix of a raw file prefix.
# Red now: the stub returns its input.

strip = |prefix, version| VersionPrefix.strip({ prefix, version })

# V2 table, release 0.5.0 (R-DI4, V1, V2): the version segment at the end of the prefix is cut, with its own last separator kept in `H`.
expect {
	got = ["roc-native-windows-0_5_0-", "windows-0_5_0-", "windows-v0_5_0-", "windows_0_5_0_"].map(|p| strip(p, "0.5.0"))
	got == ["roc-native-windows-", "windows-", "windows-", "windows_"]
}

# V2 (V5): an empty H gives the empty (bare) prefix.
expect strip("0_5_0-", "0.5.0") == ""

expect strip("v0_5_0-", "0.5.0") == ""

expect strip("0_0_1-", "0.0.1") == ""

# V1 equality: the segment must spell the version of THIS release. Another version, another number, and a longer number keep the prefix (M1).
expect {
	got = ["windows-0_4_0-", "windows-0_5_1-", "windows-1_5_0-", "windows-0_5_00-", "windows-00_5_0-", "windows-0_5-"].map(|p| strip(p, "0.5.0"))
	got == ["windows-0_4_0-", "windows-0_5_1-", "windows-1_5_0-", "windows-0_5_00-", "windows-00_5_0-", "windows-0_5-"]
}

# V1 H boundary: H ends with a letter or a digit, so the segment is not cut (M2). `windowsv0_5_0-` and `windows-v0_5_0-` differ in this.
expect {
	got = ["foo10_5_0-", "windows0_5_0-", "windowsv0_5_0-", "foo1v0_5_0-"].map(|p| strip(p, "0.5.0"))
	got == ["foo10_5_0-", "windows0_5_0-", "windowsv0_5_0-", "foo1v0_5_0-"]
}

# V1 boundary at the other release number: `app-10_2_3-` is cut for 10.2.3 and is not cut for 0.2.3 (the `1` is a digit of H).
expect strip("app-10_2_3-", "10.2.3") == "app-"

expect strip("app-10_2_3-", "0.2.3") == "app-10_2_3-"

# V1 `v`: lower case only (a test of the table in section 7: `V0_5_0-` is no strip).
expect strip("V0_5_0-", "0.5.0") == "V0_5_0-"

expect strip("windows-V0_5_0-", "0.5.0") == "windows-V0_5_0-"

# V1 E: exactly one character `-`, `_` or `.` at the end. No E, a double E, and another character keep the prefix.
expect {
	got = ["windows-0_5_0", "windows-0_5_0--", "windows-0_5_0-x-", "windows-0_5_0~"].map(|p| strip(p, "0.5.0"))
	got == ["windows-0_5_0", "windows-0_5_0--", "windows-0_5_0-x-", "windows-0_5_0~"]
}

# V1 E: the 3 separators of the end.
expect {
	got = ["windows-0_5_0-", "windows-0_5_0_", "windows-0_5_0.", "windows.0_5_0-"].map(|p| strip(p, "0.5.0"))
	got == ["windows-", "windows-", "windows-", "windows."]
}

# V1 where: only at the end of the prefix (Q735-3, M3). A segment in the middle keeps the prefix.
expect {
	got = ["windows-0_5_0-x64-", "0_5_0-windows-", "a-0_5_0-b-0_5_0-"].map(|p| strip(p, "0.5.0"))
	got == ["windows-0_5_0-x64-", "0_5_0-windows-", "a-0_5_0-b-"]
}

# V1 separator inside S: `_` only (Q735-2). `-` and `.` inside S are no segment.
expect {
	got = ["windows-0-5-0-", "windows-0.5.0-", "windows-0_5.0-", "windows-0-5_0-"].map(|p| strip(p, "0.5.0"))
	got == ["windows-0-5-0-", "windows-0.5.0-", "windows-0_5.0-", "windows-0-5_0-"]
}

# V2: a `H` that holds its own separators keeps all of them (`windows--0_5_0-` gives `windows--`).
expect strip("windows--0_5_0-", "0.5.0") == "windows--"

# V2: the empty prefix stays empty, for any version.
expect strip("", "0.5.0") == "" and strip("", "0.6.0-rc1") == ""

# V1 PRE (Q662, Q735-5, M10): for a pre-release, `X_Y_Z` alone and `X_Y_Z-PRE` are both a segment. `-PRE` must be the text of the tag.
expect {
	got = ["windows-0_6_0-rc1-", "windows-0_6_0-", "windows-0_6_0-rc2-", "windows-0_6_0-rc-", "windows-0_6_0-rc1x-"].map(|p| strip(p, "0.6.0-rc1"))
	got == ["windows-", "windows-", "windows-0_6_0-rc2-", "windows-0_6_0-rc-", "windows-0_6_0-rc1x-"]
}

# V1 PRE: a pre-release text with a dot.
expect strip("windows-0_7_0-beta.2-", "0.7.0-beta.2") == "windows-" and strip("windows-0_7_0-beta.3-", "0.7.0-beta.2") == "windows-0_7_0-beta.3-"

# V1 PRE: for a final release S has no `-PRE`. A prefix with `-rc1` keeps its text in release 0.6.0.
expect strip("windows-0_6_0-rc1-", "0.6.0") == "windows-0_6_0-rc1-"

# V1 PRE: the numbers of a pre-release still must be those of the version (`0_5_0-rc1-` in 0.6.0-rc1 is another release).
expect strip("windows-0_5_0-rc1-", "0.6.0-rc1") == "windows-0_5_0-rc1-"

# V2: `v` and a pre-release together.
expect strip("windows-v0_6_0-rc1-", "0.6.0-rc1") == "windows-"

# V1: X, Y, Z are decimal numbers of 2 digits and more too, with the zero as a value (`0_10_0` is not `0_1_0`).
expect strip("lib-0_10_0-", "0.10.0") == "lib-" and strip("lib-0_10_0-", "0.1.0") == "lib-0_10_0-" and strip("lib-0_1_0-", "0.10.0") == "lib-0_1_0-"

# V7 (T3): a version text that is not a semver gives the prefix as it is (no crash, no strip).
expect {
	got = ["", "x", "0.5", "0.5.0.1", "v0.5.0", "garbage"].map(|v| strip("windows-0_5_0-", v))
	got == ["windows-0_5_0-", "windows-0_5_0-", "windows-0_5_0-", "windows-0_5_0-", "windows-0_5_0-", "windows-0_5_0-"]
}
