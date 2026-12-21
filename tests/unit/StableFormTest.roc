import lib.Ident

StableFormTest :: [].{}

# Slice 329b (docs/slices/329-version-in-prefix.md section 4 V10, Design Q735, R-DI6): a group form of an old registry row (log 883, 884: a raw form such as `.../{v}/windows-0_5_0-`)
# is the same index group as the stable form when V2 (`VersionPrefix.strip`) with the version of the row makes them equal.
# PROPOSAL of the signature (for the review of the human; the design gives the rule, not the function): `Ident.stable_form : Str, Str -> Str` (a group form, the version of its row): the form
# with V2 applied to its file prefix (the text after the last `/`). `Ident.same_form` keeps its 2 inputs (slice 317, HeaderspellingTest), and a caller that compares a row group
# compares `Ident.same_form(Ident.stable_form(row.group, row.version), <form>)`. Red before 329b: `Ident.stable_form` does not exist (this driver does not compile).

win : Str
win = "github.com/lukewilliamboswell/roc-native-windows/releases/download/{v}/"

# Slice 329b. R-DI6 V10 V2 (B6): the raw form with the version of its row gives the stable form; with another version (0.4.0) it stays the raw form. A stable form, a form with no
# prefix, a form of a pre-release row and a form that is not of github.com follow V2 on the text after the last `/`. A `v{v}` tag form keeps its tag part.
expect {
	got = [
		Ident.stable_form("${win}windows-0_5_0-", "0.5.0"),
		Ident.stable_form("${win}windows-0_5_0-", "0.4.0"),
		Ident.stable_form("${win}roc-native-windows-0_5_0-", "0.5.0"),
		Ident.stable_form("${win}windows-", "0.5.0"),
		Ident.stable_form(win, "0.5.0"),
		Ident.stable_form("${win}windows-0_6_0-rc1-", "0.6.0-rc1"),
		Ident.stable_form("github.com/acme/json/releases/download/v{v}/json-1_2_0-", "1.2.0"),
		Ident.stable_form("${win}foo10_5_0-", "0.5.0"),
	]
	want = [
		"${win}windows-",
		"${win}windows-0_5_0-",
		"${win}roc-native-windows-",
		"${win}windows-",
		win,
		"${win}windows-",
		"github.com/acme/json/releases/download/v{v}/json-",
		"${win}foo10_5_0-",
	]
	if got != want {
		dbg got
	}
	got == want
}

# Slice 329b. R-DI6 V10 (B6; the test of slice 329 section 7, row `IdentTest.roc`): `.../{v}/windows-0_5_0-` (version 0.5.0) and `.../{v}/windows-` are the same group; with the version 0.4.0
# they are not. The letter case rule of slice 317 still holds after the strip (`LukeWilliamBoswell`).
expect {
	same = |raw, version, stable| Ident.same_form(Ident.stable_form(raw, version), stable)
	got = [
		same("${win}windows-0_5_0-", "0.5.0", "${win}windows-"),
		same("${win}windows-0_5_0-", "0.4.0", "${win}windows-"),
		same("github.com/LukeWilliamBoswell/roc-native-windows/releases/download/{v}/windows-0_5_0-", "0.5.0", "${win}windows-"),
		same("${win}windows-0_5_0-", "0.5.0", "${win}roc-native-windows-"),
	]
	got == [Bool.True, Bool.False, Bool.True, Bool.False]
}
