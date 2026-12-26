import lib.Vars

WantsaddTest :: [].{}

# Slice 351 (Design Q752): `Vars.wants_of_add` gives the wants of a command with new names (`tln add`, `tln install <names>`).
# A want of the current member whose key is the key of a new name is that new name: it goes out when it names the same package or has no full name (Q752 (1), R-AD23),
# and it is a failure when it names another package (Q752 (2), R-AD18). A want with another key that names the package of a new name in a series that the new name can share
# is a second entry of one group: a failure (Q752 (3), R-I9). The texts are the TW24 proposals of docs/slices/351-add-key-want.md.

want : Str, Try(Str, [Short(Str)]), Str, List(Str) -> Vars.Want
want = |key, name, range, members| { key, table: Dependencies, name, range, from: "/p/talon.toml:2", members, stale: Err(None) }

keys_or_line : Try(List(Vars.Want), _) -> Str
keys_or_line = |result| match result {
	Ok(wants) => Str.join_with(wants.map(|w| w.key), ",")
	Err(e) => e.line()
}

# R-AD39 R-AD23 R-I5 R-I8 R-I9 R-AD18 R-AD19 R-ID2 R-SC15 R-WS6 Q752
expect {
	a = "/p/a/main.roc"
	b = "/p/b/main.roc"
	known = want("known", Ok("acme/known"), "^1.1", [a])
	fresh = [{ name: "acme/known", key: "known", range: "^1.1" }]
	check = |wants, news, current| keys_or_line(Vars.wants_of_add(wants, news, current))
	rows = [
		("the key of a new name, the same full name: the want goes out", check([known], fresh, a), ""),
		("the full name in another ASCII letter case is the same package (R-ID2)", check([want("known", Ok("Acme/Known"), "^1", [a])], fresh, a), ""),
		("a key with no name in the value: the want goes out", check([want("known", Err(Short("known")), "^1.1", [a])], fresh, a), ""),
		("no selector (`*`): the same", check([known], [{ name: "acme/known", key: "known", range: "*" }], a), ""),
		("the other wants stay, in their order", check([want("x", Ok("acme/x"), "^1", [a]), known, want("y", Ok("acme/y"), "^2", [a])], fresh, a), "x,y"),
		("the key names another package (Q752 (2))", check([want("known", Ok("other/known"), "^1", [a])], fresh, a), "tln: error[usage]: /p/talon.toml:2: the key 'known' names other/known, not acme/known. Use --as <alias>."),
		("another key names the package of the new name (Q752 (3), R-I9)", check([known], [{ name: "acme/known", key: "other", range: "^1.1" }], a), "tln: error[usage]: /p/talon.toml:2: the key 'known' already names acme/known, and a header has one entry for each group. Use --as known, or take the key out."),
		("the same, no selector: any series can be one group", check([known], [{ name: "acme/known", key: "other", range: "*" }], a), "tln: error[usage]: /p/talon.toml:2: the key 'known' already names acme/known, and a header has one entry for each group. Use --as known, or take the key out."),
		("the same, an exact version of the series of the key", check([known], [{ name: "acme/known", key: "other", range: "=1.0.0" }], a), "tln: error[usage]: /p/talon.toml:2: the key 'known' already names acme/known, and a header has one entry for each group. Use --as known, or take the key out."),
		("another key in another series is another group (R-SC15): it stays", check([want("http2", Ok("roc-lang/http"), "^2", [a])], [{ name: "roc-lang/http", key: "http1", range: "^1" }], a), "http2"),
		("0.x series: ^0.25 and ^0.26 are 2 groups", check([want("pf2", Ok("roc-lang/basic-cli"), "^0.26", [a])], [{ name: "roc-lang/basic-cli", key: "pf1", range: "^0.25.1" }], a), "pf2"),
		("a stale want stays (R-I8: the header has the group)", check([{ ..want("kn", Ok("acme/known"), "^1", [a]), stale: Ok("k") }], fresh, a), "kn"),
		("a want of another member stays", check([want("known", Ok("other/known"), "^1", [b])], fresh, a), "known"),
		("a want of 2 members with the key of the new name goes out (R-WS6, Q752 (4))", check([want("known", Ok("acme/known"), "^1", [a, b])], fresh, a), ""),
		("no new name: each want stays", check([known, want("y", Ok("acme/y"), "^2", [a])], [], a), "known,y"),
		("no want", check([], fresh, a), ""),
	]
	bad = rows.keep_if(|(_, got, w)| got != w).map(|(label, got, w)| (label, w, got))
	dbg bad
	bad == []
}
