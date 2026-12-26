import lib.Intent
import lib.IntentEdit
import lib.Locked
import lib.Report
import lib.Vars

ShortkeysTest :: [].{}

# Slice 352 (Design Q753, docs/slices/352-short-keys.md): a short key of `talon.toml` (Design R-I8) with a registry.
# `Vars.short_keys` gives the short keys of the wants for the one `?short=` request (CLI R-AD34). `Vars.with_matches` puts the full name of one match
# in each short want (then the want takes the path of a full-name key, slice 347), with `stale` of R-I8. `Vars.full_name_writes` gives the edits of
# `talon.toml` (CLI R-AD40), and `IntentEdit.set_values` writes them, each key in its own table. `Vars.request_shorts` gives the values of the request (Q352-7: a repeat once).

h_cli = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h_known = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

gh = |owner, repo, version, hash| "https://github.com/${owner}/${repo}/releases/download/${version}/${hash}.tar.zst"

app_header = |entries| "app [main!] {\n${Str.join_with(entries.map(|e| "\t${e},"), "\n")}\n}\n"

member = |file, header, toml_text| {
	locked = match Locked.read({ path: file, text: header }) {
		Ok(l) => l
		Err(e) => crash e.line()
	}
	toml = match Intent.read({ path: "/p/talon.toml", text: toml_text, role: Standalone }) {
		Ok({ intent, .. }) => Ok({ path: "/p/talon.toml", intent })
		Err(e) => crash e.line()
	}
	{ file, locked, toml }
}

plain_header = app_header(["pf: platform \"${gh("roc-lang", "basic-cli", "0.25.0", h_cli)}\""])

known_header = app_header(["pf: platform \"${gh("roc-lang", "basic-cli", "0.25.0", h_cli)}\"", "known: \"${gh("acme", "known", "1.0.0", h_known)}\""])

wants_of = |members| match Vars.build({ members, priority: Err(Unset) }) {
	Ok(b) => b.wants
	Err(e) => crash e.line()
}

# R-AD34 R-I8 R-OV1 Q753 (2): the short keys, in the order of the wants (`[dependencies]`, then `[overrides]`). A key with no name in the value sends the key;
# a short name in the value sends that name. A full name, also a stale one (`kn`: the header has acme/known as `known`), is not a short key. `range` is the range of the
# value, for the texts that say what to write (`known = "<owner>/<repo>@^1.1"`, TW24).
expect {
	text = "[dependencies]\nnew = \"^1.1\"\nfoo = \"pars@^1\"\nfull = \"acme/full@^2\"\nkn = \"acme/known@^1.0\"\n\n[overrides]\nov = \"^3\"\n"
	wants = wants_of([member("/p/main.roc", known_header, text)])
	got = Vars.short_keys(wants).map(|s| (s.key, s.short, s.from, s.range))
	want = [("new", "new", "/p/talon.toml:2", "^1.1"), ("foo", "pars", "/p/talon.toml:3", "^1"), ("ov", "ov", "/p/talon.toml:8", "^3")]
	none = Vars.short_keys(wants_of([member("/p/main.roc", plain_header, "[dependencies]\nfull = \"acme/full@^2\"\n")]))
	dbg got
	got == want and none == []
}

# R-AD34 R-SN1 Q753 (2), (7): the values of the one `?short=` request: the short names of the command line, then the short keys. A repeated short name (compared with
# no letter case, as the match) is there once, in the place and the form of the first. The length of the list is the count for the limit of 50.
expect {
	values = |names, keys| Vars.request_shorts(names, keys)
	rows = [
		("names first, then keys", values(["known", "pars"], ["yaml", "ov"]), ["known", "pars", "yaml", "ov"]),
		("a key with the short name of a command name", values(["known"], ["Known", "pars"]), ["known", "pars"]),
		("2 keys with one short name", values([], ["pars", "PARS", "yaml", "pars"]), ["pars", "yaml"]),
		("a repeated command name", values(["known", "Known"], []), ["known"]),
		("nothing", values([], []), []),
	]
	bad = rows.keep_if(|(_, got, w)| got != w).map(|(label, got, w)| (label, w, got))
	dbg bad
	bad == []
}

# R-I8 R-I9 R-NI1 Q753 (1), (6): one match gives the want its full name. The range, the table, `from` and `members` stay. `stale` is the alias of a header entry
# of these members with that full name whose version the range admits (R-I8), as for a key with the full name. A want with no match, and a full-name want, stay.
expect {
	text = "[dependencies]\nnew = \"^1.1\"\nkn = \"known@^1.0\"\nfoo = \"pars@^1\"\nfull = \"acme/full@^2\"\n\n[overrides]\nov = \"known@^2\"\n"
	one = member("/p/main.roc", known_header, text)
	wants = wants_of([one])
	matches = [{ short: "new", name: "acme/new" }, { short: "known", name: "acme/known" }]
	got = Vars.with_matches([one], wants, matches).map(|w| (w.key, w.table, w.name, w.range, w.from, w.stale))
	want = [
		("new", Dependencies, Ok("acme/new"), "^1.1", "/p/talon.toml:2", Err(None)),
		("kn", Dependencies, Ok("acme/known"), "^1.0", "/p/talon.toml:3", Ok("known")),
		("foo", Dependencies, Err(Short("pars")), "^1", "/p/talon.toml:4", Err(None)),
		("full", Dependencies, Ok("acme/full"), "^2", "/p/talon.toml:5", Err(None)),
		("ov", Overrides, Ok("acme/known"), "^2", "/p/talon.toml:8", Err(None)),
	]
	dbg got
	got == want
}

# R-AD40 R-OV1 Q753 (1): the edits of `talon.toml` for the short wants with one match: `<full name>@<range>` (the range as written), in the table of the key.
# The path is the file of `from`. A want with no match and a full-name want give no edit.
expect {
	text = "[dependencies]\nknown = \"^1.1\"\nfoo = \"known@^1.1\"\nbar = \"pars@^1\"\nfull = \"acme/full@^2\"\n\n[overrides]\nov = \"known@^2\"\n"
	wants = wants_of([member("/p/main.roc", plain_header, text)])
	got = Vars.full_name_writes(wants, [{ short: "known", name: "acme/known" }])
	want = [
		{ path: "/p/talon.toml", table: Dependencies, key: "known", value: "acme/known@^1.1" },
		{ path: "/p/talon.toml", table: Dependencies, key: "foo", value: "acme/known@^1.1" },
		{ path: "/p/talon.toml", table: Overrides, key: "ov", value: "acme/known@^2" },
	]
	dbg got
	got == want and Vars.full_name_writes(wants, []) == []
}

# R-AD40 R-OV3 R-CC7 Q753 (1): `IntentEdit.set_values` gives a key a new string value in its own table. A key of `[overrides]` stays there (no move, unlike
# `IntentEdit.apply`). The comment on the line, the order and all other bytes stay. The spans of the guard are `IntentEdit.table_spans` of the same keys.
expect {
	path = "/p/talon.toml"
	text = "# deps\n[dependencies]\nknown = \"^1.1\" # pin\nx = \"^1\"\n\n[overrides]\nov = \"^2\"\n"
	edit = |writes| match IntentEdit.set_values({ path, text, writes }) {
		Ok(t) => t
		Err(e) => e.line()
	}
	rows = [
		("a key of [dependencies]", edit([{ table: Dependencies, key: "known", value: "acme/known@^1.1" }]), "# deps\n[dependencies]\nknown = \"acme/known@^1.1\" # pin\nx = \"^1\"\n\n[overrides]\nov = \"^2\"\n"),
		("a key of [overrides] stays in [overrides]", edit([{ table: Overrides, key: "ov", value: "acme/ov@^2" }]), "# deps\n[dependencies]\nknown = \"^1.1\" # pin\nx = \"^1\"\n\n[overrides]\nov = \"acme/ov@^2\"\n"),
		("2 keys in one edit", edit([{ table: Dependencies, key: "known", value: "acme/known@^1.1" }, { table: Overrides, key: "ov", value: "acme/ov@^2" }]), "# deps\n[dependencies]\nknown = \"acme/known@^1.1\" # pin\nx = \"^1\"\n\n[overrides]\nov = \"acme/ov@^2\"\n"),
		("no edit: the text as it is", edit([]), text),
		("a key that is not in its table", edit([{ table: Dependencies, key: "ov", value: "acme/ov@^2" }]), "tln: error[internal]: /p/talon.toml: the key 'ov' is not there"),
	]
	bad_toml = match IntentEdit.set_values({ path, text: "[dependencies\n", writes: [{ table: Dependencies, key: "k", value: "a/b@^1" }] }) {
		Ok(_) => "ok"
		Err(e) => e.line()
	}
	spans = IntentEdit.table_spans({ text, keys: [{ table: Dependencies, key: "known" }, { table: Overrides, key: "ov" }] })
	bad = rows.keep_if(|(_, got, w)| got != w).map(|(label, got, w)| (label, w, got))
	dbg bad
	bad == [] and bad_toml == "tln: error[input]: /p/talon.toml:1: not valid TOML" and spans == ["\"^1.1\"", "\"^2\""]
}

# R-AD40 R-J3 R-AD28 Q753 (1): a `toml` item of `Report.Outcome` has the optional field `table` (`[Dependencies, Overrides]`; no field is `[dependencies]`).
# `data` gives an item of `[overrides]` the member `table` (`"overrides"`) after `path`; `[dependencies]` has no member `table`. The key is the plain key.
# `anchor_notes` takes the same items: a pin of `[overrides]` gets its note too.
expect {
	out : Report.Outcome
	out = {
		at: "log:50",
		log: Ok(50),
		probes: 0,
		downloads: 0,
		dry_run: Bool.False,
		check: Skipped,
		build: Skipped,
		added: [],
		moved: [],
		kept: [],
		pinned: Err(None),
		toml: [
			{ path: "/p/talon.toml", key: "known", value: "acme/known@^1.1" },
			{ path: "/p/talon.toml", table: Overrides, key: "ov", value: "acme/ov@^2" },
			{ path: "/p/talon.toml", table: Dependencies, key: "x", value: "acme/x@^1" },
		],
		renamed: [],
		notes: [],
		written: [],
	}
	got = Report.data(out).render()
	want = "\"toml\":[{\"path\":\"/p/talon.toml\",\"key\":\"known\",\"value\":\"acme/known@^1.1\"},{\"path\":\"/p/talon.toml\",\"table\":\"overrides\",\"key\":\"ov\",\"value\":\"acme/ov@^2\"},{\"path\":\"/p/talon.toml\",\"key\":\"x\",\"value\":\"acme/x@^1\"}]"
	notes = Report.anchor_notes([{ path: "/p/talon.toml", table: Overrides, key: "ov", value: "acme/ov@=2.0.0" }])
	dbg got
	got.contains(want) and notes == ["ov is pinned to =2.0.0: tln update keeps it there, and tln upgrade ov moves it. To start at 2.0.0 with no pin, add --no-pin."]
}
