import lib.Nightlies
import lib.RegistryToolchains
import records.Toolchain

YankrowsTest :: [].{}

# Slice 269d1 (docs/slices/269d-release-registry-client.md, B11; the section "269d1 tests"). Pure: the yank of a compiler (Design Q670, Y2; Registry R-AP5): the member `yanked` of each page of `GET /v1/toolchains` (a list of tags, never null),
# the set that the client keeps in `toolchains.json`, and the choice. The wire form is `records.Toolchain.encode_yank_page` and `decode_yank_page` (they exist, commit 095f306c).
# These functions DO NOT EXIST yet: this module does not compile, so it has a driver of its own (l0-17). The names and the types are a proposal of the test agent (TW24) that the code agent may dispute (TW18):
#   RegistryToolchains.read_page : { origin : Str, body : Str } -> Try(Wire.ReadPage, Fail)     (as `page`, with the member yanked; `page` and `next` keep their types)
#   RegistryToolchains.set_after : { kept : List(Str), pages : List(Try(List(Str), [Missing])) } -> List(Str)
#   RegistryToolchains.parse_yanked : Str -> Try(List(Str), [Missing])                         (the kept set of a file text)
#   RegistryToolchains.file_text_set : List(Row), List(Str), { top : Str, rows : List(Str) } -> Str
#   Nightlies.not_yanked : { releases : List(Release), yanked : List(Str) } -> List(Release)
#   Nightlies.named_source gets the optional field `yanked ?: List(Str)`
#   Nightlies.yanked_warning : Str -> Str,  Nightlies.all_yanked : Str -> Fail
# Texts are proposals for the review (R-OUT2, TW24). Questions of the slice (TW17, not tested): Q269d1-3 the form of the member in the file for an empty set, Q269d1-4 a yank of a nightly in the other tag form.

origin = "http://127.0.0.1:9"

h1 = "40f3e43f762dbf18597201739a6f645badcd05edbf9ea353805c5453a9336cfd"

row = |tag, n| { tag, target: "linux_x86_64", asset_name: "roc-linux_x86_64-${tag}.tar.gz", sha256: h1, size: 95016159, published_at: 1796005548000, log_index: n }

r0 = row("0.1.0", 20)

r1 = row("0.1.1", 30)

row_text : Toolchain.Row -> Str
row_text = |r| "{\"tag\":\"${r.tag}\",\"target\":\"${r.target}\",\"asset_name\":\"${r.asset_name}\",\"sha256\":\"${r.sha256}\",\"size\":${r.size.to_str()},\"published_at\":${r.published_at.to_str()},\"log_index\":${r.log_index.to_str()}}"

page_text = |rows, more, tail| "{\"toolchains\":[${Str.join_with(rows.map(row_text), ",")}],\"more\":${if (more) "true" else "false"}${tail}}"

# R-AP5, R-AP51, R-AP44, Q670 Y2: the reader of a page with the set. A page with the member gives `yanked: Ok(<tags>)` (also `[]`). A page with no member (a Worker of before slice 268) gives `yanked: Err(Missing)`: the client keeps its kept set. An unknown member is ignored.
# `null`, an item that is not a text, and a body that is not a page are exit 15 (kind Network) with the text of `page`.
expect {
	one = RegistryToolchains.read_page({ origin, body: page_text([r0, r1], Bool.False, ",\"yanked\":[\"0.1.1\"]") })
	empty = RegistryToolchains.read_page({ origin, body: page_text([], Bool.False, ",\"yanked\":[]") })
	none = RegistryToolchains.read_page({ origin, body: page_text([r0], Bool.True, "") })
	extra = RegistryToolchains.read_page({ origin, body: page_text([r0], Bool.False, ",\"yanked\":[\"0.1.1\"],\"note\":\"x\"") })
	one_ok = match one {
		Ok(p) => p.toolchains == [r0, r1] and !p.more and p.yanked == Ok(["0.1.1"])
		Err(_) => Bool.False
	}
	empty_ok = match empty {
		Ok(p) => p.toolchains.is_empty() and p.yanked == Ok([])
		Err(_) => Bool.False
	}
	none_ok = match none {
		Ok(p) => p.more and p.yanked == Err(Missing)
		Err(_) => Bool.False
	}
	extra_ok = match extra {
		Ok(p) => p.yanked == Ok(["0.1.1"])
		Err(_) => Bool.False
	}
	bad = [
		page_text([], Bool.False, ",\"yanked\":null"),
		page_text([], Bool.False, ",\"yanked\":[1]"),
		page_text([], Bool.False, ",\"yanked\":\"0.1.1\""),
		"<html>",
		"",
	]
	bad_ok = bad.all(
		|body| match RegistryToolchains.read_page({ origin, body }) {
			Ok(_) => Bool.False
			Err(f) => f.kind.code() == 15 and f.message.contains(origin) and f.message.contains("is not a toolchain list")
		},
	)
	one_ok and empty_ok and none_ok and extra_ok and bad_ok
}

# R-AP47, R-IX4, Q670 Y2 rule "the set of the LAST page counts": the set after a read. No page (offline) or a last page with no member: the kept set. A last page with a set (also `[]`) is the set: a tag that is no longer yanked leaves the set.
expect {
	set = |kept, pages| RegistryToolchains.set_after({ kept, pages })
	set(["0.1.1"], []) == ["0.1.1"] and set(["0.1.1"], [Err(Missing)]) == ["0.1.1"] and set([], [Ok(["0.1.1"])]) == ["0.1.1"] and set(["0.1.1"], [Ok([])]) == [] and set(["0.1.1"], [Ok(["0.1.0"]), Ok(["0.1.0", "0.1.1"])]) == ["0.1.0", "0.1.1"]
}

# R-IX4, R-TF1, R-TF2, R-TF3, Q670: the kept file with the set. `file_text_set(rows, set, extras)` is the text of `file_text_keep` with the member `yanked` after `rows`; the unknown members of the kept file (`extras` of `file_extras`) stay; the OLD member of the kept file is replaced, not copied (it is not an unknown member).
# `parse_yanked` reads the set back. No member, `null`, or a bad item is `Err(Missing)` (a file of tln 0.0.1 has no member: the set is unknown, not empty). The rows round trip with `parse_file` (a file with the member is not `Bad`, R-TF6), and the unknown member `note` stays.
expect {
	kept = "{\"format\":1,\"rows\":[${row_text(r0)}],\"yanked\":[\"old\"],\"note\":\"x\"}\n"
	text = RegistryToolchains.file_text_set([r0, r1], ["0.1.1"], RegistryToolchains.file_extras(kept))
	rows_ok = RegistryToolchains.parse_file(text) == Ok([r0, r1])
	set_ok = RegistryToolchains.parse_yanked(text) == Ok(["0.1.1"]) and !text.contains("old")
	note_ok = RegistryToolchains.file_extras(text).top.contains("\"note\":\"x\"")
	plain = RegistryToolchains.file_text_set([r0], [], { top: "", rows: [] })
	plain_ok = plain == "{\"format\":1,\"rows\":[${row_text(r0)}],\"yanked\":[]}\n" and RegistryToolchains.parse_yanked(plain) == Ok([])
	missing = [
		RegistryToolchains.file_text_keep([r0], { top: "", rows: [] }),
		"{\"format\":1,\"rows\":[],\"yanked\":null}\n",
		"{\"format\":1,\"rows\":[],\"yanked\":[1]}\n",
		"not json",
	]
	missing_ok = missing.all(|t| RegistryToolchains.parse_yanked(t) == Err(Missing))
	rows_ok and set_ok and note_ok and plain_ok and missing_ok
}

# R-NS3, Q670: an automatic choice skips a yanked compiler. `not_yanked` takes the releases that a tag in the set names out of the list; the order stays; an unknown tag in the set is ignored; an empty set changes nothing.
expect {
	list = [
		{ id: "0.1.0", published_at: 1796005548, asset: Err(NoAsset) },
		{ id: "0.1.1", published_at: 1796457600, asset: Err(NoAsset) },
		{ id: "nightly-2026-10-12-2664a27", published_at: 1791817200, asset: Err(NoAsset) },
	]
	ids = |yanked| Nightlies.not_yanked({ releases: list, yanked }).map(|r| r.id)
	ids(["0.1.1"]) == ["0.1.0", "nightly-2026-10-12-2664a27"] and ids([]) == ["0.1.0", "0.1.1", "nightly-2026-10-12-2664a27"] and ids(["9.9.9"]) == ["0.1.0", "0.1.1", "nightly-2026-10-12-2664a27"] and ids(["0.1.0", "0.1.1"]) == ["nightly-2026-10-12-2664a27"]
}

# Q647, Q670, D-STOP condition 1 (mutant M10): "yanked" is tested BEFORE "not listed". `named_source` with the set: a yanked id is `Listed` (a yanked compiler counts as listed), also when the list has no row of it, also with `seen` (the row was in an earlier read: no exit 16) and also with `--snapshot log:N` (no exit 10).
# It never gives `Github`. An id that is not in the set keeps the old answers (the case with no set is the test of slice 269b).
expect {
	base = { id: "0.1.1", list: Read(["0.1.0"]), seen: Bool.False, log: Err(None), yanked: [] }
	listed = |facts| Nightlies.named_source(facts) == Ok(Listed)
	yanked_ok = listed({ ..base, yanked: ["0.1.1"] }) and listed({ ..base, yanked: ["0.1.1"], seen: Bool.True }) and listed({ ..base, yanked: ["0.1.1"], log: Ok(30) })
	old_ok = Nightlies.named_source({ ..base, yanked: ["0.1.0"] }) == Ok(Github("roc-lang/roc")) and Nightlies.named_source({ ..base, yanked: [] }) == Ok(Github("roc-lang/roc")) and Nightlies.named_source({ id: "0.1.1", list: Read(["0.1.0"]), seen: Bool.False, log: Err(None) }) == Ok(Github("roc-lang/roc"))
	yanked_ok and old_ok
}

# R-OUT2, TW24 (proposals): the warning for a yanked compiler that the user names (one line, no line end) and the stop when an automatic choice finds only yanked releases (kind NoTuple, exit 10, R-NS2).
expect {
	Nightlies.yanked_warning("0.1.1") == "warning: 0.1.1 is yanked by the registry. Talon uses it because you named it."
		and Nightlies.all_yanked("linux_x86_64").kind.code() == 10
		and Nightlies.all_yanked("linux_x86_64").message == "every release that the registry lists for linux_x86_64 is yanked"
}

# Q269d1-5 (a) (the user, 2026-12-02), R-CV1: a yank holds for both tag forms of one build (`same_id`): the month-name tag `nightly-2026-July-31-123c5d7` and the number tag `nightly-2026-07-31-123c5d7` are one nightly. A yank of one form hides the release of the other form from the automatic choices.
# `named_source` takes the other form as listed too (also with no row, with `seen`, and with a snapshot). Another sha or another day is another build.
expect {
	month = "nightly-2026-July-31-123c5d7"
	number = "nightly-2026-07-31-123c5d7"
	other = "nightly-2026-07-31-aaaaaaa"
	list = [month, other, "0.1.0"].map(|id| { id, published_at: 1785500000, asset: Err(NoAsset) })
	ids = |yanked| Nightlies.not_yanked({ releases: list, yanked }).map(|r| r.id)
	hide_ok = ids([number]) == [other, "0.1.0"] and ids([month]) == [other, "0.1.0"]
	back = Nightlies.not_yanked({ releases: [{ id: number, published_at: 1785500000, asset: Err(NoAsset) }], yanked: [month] }) == []
	base = { id: number, list: Read([]), seen: Bool.False, log: Err(None), yanked: [] }
	named_ok = Nightlies.named_source({ ..base, yanked: [month] }) == Ok(Listed) and Nightlies.named_source({ ..base, yanked: [month], seen: Bool.True }) == Ok(Listed) and Nightlies.named_source({ ..base, yanked: [month], log: Ok(30) }) == Ok(Listed)
	other_ok = Nightlies.named_source({ ..base, id: other, yanked: [month] }) == Ok(Github("roc-lang/nightlies"))
	hide_ok and back and named_ok and other_ok
}
