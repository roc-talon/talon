import lib.Alias
import lib.AppName
import lib.AuditCheck
import lib.ClosureIndex
import lib.Ident
import lib.Index
import lib.LogProof
import lib.Outdated
import lib.ToolsJson
import lib.ToolsPlan
import lib.UnknownValues
import records.Release

HeaderspellingTest :: [].{}

# Slice 317 (docs/slices/317-header-spelling.md; Design Q726; Q-C and Q-D of docs/slices/316-github-spelling.md): the header has `acme/Lib`, the registry has `Acme/lib`. Owner and repository are compared with no ASCII letter case. The tag, the file prefix, the file name and the hash keep their case.
# PROPOSAL: the rules HS1 to HS6 are for the review of the human.
# Red now: `Ident.same_form` is `crash "todo"`. The other expects call functions that exist, and are red by value (they compare by exact text), or are guards (green: a relaxed compare must not accept more).

h1 = "AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU"

h2 = "CZsY7tYZwR3rj9kYbpaCfxki2yVAaRL8bBwMLvB2xkbA"

h3 = "G8My2GBMcF4b2bfFPXxuUgM1bCPYKD6GrmLxtxJNjZWA"

h4 = "7uUrkh3qdYmQ6V7HzzjaaGaHyetu4VKMRCQHmVJHum1Y"

now = 1792065600

day = 86400

# --- HS1, HS6: the one compare of 2 group forms ---
expect {
	f = |text| "github.com/${text}/releases/download/{v}/"
	same = [
		(f("acme/json"), f("acme/json")),
		(f("acme/json"), f("Acme/Json")),
		(f("ACME/JSON"), f("acme/json")),
		(f("Acme/json"), f("acme/Json")),
		("github.com/acme/json/releases/download/v{v}/", "github.com/Acme/Json/releases/download/v{v}/"),
		("github.com/acme/json/releases/download/{v}/engine-", "github.com/ACME/JSON/releases/download/{v}/engine-"),
		("github.com/acme/roc-json/releases/download/json-{v}/x-", "github.com/Acme/Roc-Json/releases/download/json-{v}/x-"),
	]
	bad_same = same.keep_if(|(a, b)| !Ident.same_form(a, b) or !Ident.same_form(b, a))
	dbg bad_same
	bad_same == []
}

# HS6 (security): the compare never gives true for another repository, owner, host, tag form, file prefix or letter. Each pair is false in both orders.
expect {
	f = |text| "github.com/${text}/releases/download/{v}/"
	other = [
		("another repository, a longer name", f("acme/json"), f("acme/jsonx")),
		("another repository, a shorter name", f("acme/json"), f("acme/jso")),
		("another repository, a dash", f("acme/roc-json"), f("acme/rocjson")),
		("another owner", f("acme/json"), f("acne/json")),
		("the owner and the repository swapped", f("acme/json"), f("json/acme")),
		("another host", "github.com/acme/json/releases/download/{v}/", "gitlab.com/acme/json/releases/download/{v}/"),
		("the host in another case", "github.com/acme/json/releases/download/{v}/", "GitHub.com/acme/json/releases/download/{v}/"),
		("another tag form", "github.com/acme/json/releases/download/{v}/", "github.com/acme/json/releases/download/v{v}/"),
		("the tag text in another case", "github.com/acme/json/releases/download/v{v}/", "github.com/acme/json/releases/download/V{v}/"),
		("the tag text after the version", "github.com/acme/json/releases/download/{v}-x/", "github.com/acme/json/releases/download/{v}-X/"),
		("another file prefix", "github.com/acme/json/releases/download/{v}/engine-", "github.com/acme/json/releases/download/{v}/helper-"),
		("the file prefix in another case", "github.com/acme/json/releases/download/{v}/engine-", "github.com/acme/json/releases/download/{v}/Engine-"),
		("a file prefix and none", "github.com/acme/json/releases/download/{v}/engine-", "github.com/acme/json/releases/download/{v}/"),
		("the path in another case", "github.com/acme/json/releases/download/{v}/", "github.com/acme/json/releases/Download/{v}/"),
		("a letter that is not ASCII", f("acme/jsön"), f("acme/jsÖn")),
		("a path after the repository", f("acme/json"), "github.com/acme/json/x/releases/download/{v}/"),
		("a text that is no form: other case", "acme", "ACME"),
		("empty and a form", "", f("acme/json")),
	]
	bad = other.keep_if(|(_, a, b)| Ident.same_form(a, b) or Ident.same_form(b, a)).map(|(label, _, _)| label)
	dbg bad
	bad == []
}

# --- HS1 (update, outdated): the candidates of a group ---
candidate : { url : Str, tag : Str, published : U64 } -> Index.Candidate
candidate = |c| match Ident.of_url(c.url) {
	Ok(ident) => { url: c.url, ident, tag: c.tag, published_at: c.published, size: 1 }
	Err(_) => crash "bad test URL"
}

# HS1: `Index.in_group` keeps the candidates of the group of the header value when the spelling differs, and keeps the spelling of the candidate (HS4: the URL is the one of the registry). HS6: no candidate of another group.
expect {
	stored = "https://github.com/Acme/Json/releases/download"
	a = candidate({ url: "${stored}/2.1.1/${h1}.tar.zst", tag: "2.1.1", published: 100 })
	b = candidate({ url: "${stored}/2.0.5/${h2}.tar.zst", tag: "2.0.5", published: 50 })
	jsonx = candidate({ url: "https://github.com/Acme/Jsonx/releases/download/9.0.0/${h3}.tar.zst", tag: "9.0.0", published: 200 })
	vform = candidate({ url: "${stored}/v9.1.0/${h4}.tar.zst", tag: "v9.1.0", published: 200 })
	engine = candidate({ url: "${stored}/9.2.0/Engine-${h1}.tar.zst", tag: "9.2.0", published: 200 })
	evil = candidate({ url: "https://github.com/Evil/Json/releases/download/9.3.0/${h2}.tar.zst", tag: "9.3.0", published: 200 })
	list = [a, b, jsonx, vform, engine, evil]
	header = { form: "github.com/acme/json/releases/download/{v}/", series: "2" }
	got = Index.in_group({ list, group: header }).map(|c| c.url)
	got == [a.url, b.url]
}

# HS1, HS2 (outdated, update): `Outdated.versions` of the header value `acme/json 2.1.0`, the candidates have the spelling `Acme/Json`. `wanted` and `latest` are 2.1.1, and it is no new series (the same group).
# HS6: the releases of `Jsonx`, of the tag form `v{v}`, of the prefix `Engine-` and of `Evil/Json` never are `wanted` or `latest`.
expect {
	stored = "https://github.com/Acme/Json/releases/download"
	cand = |url, tag, days| match Ident.of_url(url) {
		Ok(ident) => { url, ident, tag, published_at: now - days * day, size: 1 }
		Err(_) => crash "bad test URL"
	}
	current = "https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"
	list = [
		cand("${stored}/2.1.0/${h1}.tar.zst", "2.1.0", 30),
		cand("${stored}/2.1.1/${h2}.tar.zst", "2.1.1", 20),
		cand("https://github.com/Acme/Jsonx/releases/download/9.0.0/${h3}.tar.zst", "9.0.0", 30),
		cand("${stored}/v9.1.0/${h4}.tar.zst", "v9.1.0", 30),
		cand("${stored}/9.2.0/Engine-${h1}.tar.zst", "9.2.0", 30),
		cand("https://github.com/Evil/Json/releases/download/9.3.0/${h2}.tar.zst", "9.3.0", 30),
	]
	r = Outdated.versions({ current, ranges: [], list, now, min_age: 2 * day, exclude: [], snapshot: Err(None) })
	(r.wanted, r.latest, r.new_series) == ("2.1.1", "2.1.1", Bool.False)
}

# HS5: a header value that is the newest, in another spelling, is no change: `wanted` is its own version and it is no new series.
expect {
	stored = "https://github.com/Acme/Json/releases/download"
	cand = |url, tag, days| match Ident.of_url(url) {
		Ok(ident) => { url, ident, tag, published_at: now - days * day, size: 1 }
		Err(_) => crash "bad test URL"
	}
	current = "https://github.com/acme/json/releases/download/2.1.1/${h2}.tar.zst"
	list = [cand("${stored}/2.1.0/${h1}.tar.zst", "2.1.0", 30), cand("${stored}/2.1.1/${h2}.tar.zst", "2.1.1", 20)]
	r = Outdated.versions({ current, ranges: [], list, now, min_age: 2 * day, exclude: [], snapshot: Err(None) })
	(r.wanted, r.latest, r.new_series) == ("2.1.1", "2.1.1", Bool.False)
}

# --- HS5: the same release in another spelling is no change ---
# HS5: `Ident.same_release`: the same hash, version and group (HS1), also in another letter case of owner and repository. HS6: any other difference is another release. Texts that are no release URL are the same only when they are equal.
expect {
	url = |repo, tag, hash| "https://github.com/${repo}/releases/download/${tag}/${hash}.tar.zst"
	same = [
		(url("acme/json", "2.1.1", h1), url("acme/json", "2.1.1", h1)),
		(url("acme/json", "2.1.1", h1), url("Acme/Json", "2.1.1", h1)),
		(url("acme/json", "v2.1.1", h1), url("ACME/JSON", "v2.1.1", h1)),
		("./local/lib", "./local/lib"),
	]
	other = [
		("another hash", url("acme/json", "2.1.1", h1), url("Acme/Json", "2.1.1", h2)),
		("another version", url("acme/json", "2.1.1", h1), url("Acme/Json", "2.1.2", h1)),
		("another repository", url("acme/json", "2.1.1", h1), url("Acme/Jsonx", "2.1.1", h1)),
		("another owner", url("acme/json", "2.1.1", h1), url("Evil/Json", "2.1.1", h1)),
		("another host", url("acme/json", "2.1.1", h1), "https://gitlab.com/acme/json/releases/download/2.1.1/${h1}.tar.zst"),
		("another tag form", url("acme/json", "2.1.1", h1), url("Acme/Json", "v2.1.1", h1)),
		("another file prefix", url("acme/json", "2.1.1", h1), "https://github.com/Acme/Json/releases/download/2.1.1/Engine-${h1}.tar.zst"),
		("a path and a URL", "./local/lib", url("acme/json", "2.1.1", h1)),
		("2 paths in another case", "./local/Lib", "./local/lib"),
	]
	bad_same = same.keep_if(|(a, b)| !Ident.same_release(a, b) or !Ident.same_release(b, a))
	bad_other = other.keep_if(|(_, a, b)| Ident.same_release(a, b) or Ident.same_release(b, a)).map(|(label, _, _)| label)
	dbg bad_same
	dbg bad_other
	bad_same == [] and bad_other == []
}

# --- HS3 (audit): the release row of an entry ---
rel : _, _, _, _ -> Release.Row
rel = |group, version, hash, url| {
	log_index: 5,
	hash,
	group,
	series: "2",
	version,
	url,
	tag: Ok(version),
	roc_version: Err(None),
	repo: Ok("acme/json"),
	published_at: 1790000000000,
	yanked: Bool.True,
	yank_reason: Ok("parse bug"),
	withdrawn: Err(None),
	provenance: ["webhook"],
	kind: Err(None),
}

answer_of = |rows| {
	artifacts: [],
	apps: [],
	releases: rows,
	epochs: [],
	runs: [],
	nearest: [],
	hints: [],
	log_size: 40,
	unknown: [],
	checked: [],
	repos: [{ name: "acme/json", state: Active, successor: Err(None), state_at: 1700000000000, owner_changed: Err(None) }],
}

entry = |group, version, hash| {
	url: "https://github.com/acme/json/releases/download/${version}/${hash}.tar.zst",
	name: "acme/json",
	group,
	version,
	hash,
	alias: Ok("json"),
	edge: "json",
	via: [],
	tool: Err(None),
	members: [],
	why: "acme/json",
}

# HS3 (R-AU1): the release row of an entry with the spelling `acme/json` is found in rows with the spelling `Acme/Json`: the same hash, the same version, the same group with no letter case. The row is the one of the registry (its spelling), so the yank is found.
expect {
	stored = rel("github.com/Acme/Json/releases/download/{v}/", "2.1.0", h1, "https://github.com/Acme/Json/releases/download/2.1.0/${h1}.tar.zst")
	e = entry("github.com/acme/json/releases/download/{v}/", "2.1.0", h1)
	match AuditCheck.state_of({ answer: answer_of([stored]), entry: e }) {
		Ok(found) => found.row == stored and found.row.yanked
		Err(_) => Bool.False
	}
}

# HS6 (security): the row is NOT the row of the entry when the hash, the version, the repository, the owner, the tag form, the file prefix or the host differ. Each row is the only row of the answer, so the result is `NotIndexed`.
expect {
	e = entry("github.com/acme/json/releases/download/{v}/", "2.1.0", h1)
	row_of = |group, url_part, version, hash| rel(group, version, hash, "https://${url_part}/${version}/${hash}.tar.zst")
	rows = [
		("another hash", row_of("github.com/Acme/Json/releases/download/{v}/", "github.com/Acme/Json/releases/download", "2.1.0", h2)),
		("another version", row_of("github.com/Acme/Json/releases/download/{v}/", "github.com/Acme/Json/releases/download", "2.1.1", h1)),
		("another repository", row_of("github.com/Acme/Jsonx/releases/download/{v}/", "github.com/Acme/Jsonx/releases/download", "2.1.0", h1)),
		("another owner", row_of("github.com/Evil/Json/releases/download/{v}/", "github.com/Evil/Json/releases/download", "2.1.0", h1)),
		("another host", row_of("gitlab.com/acme/json/releases/download/{v}/", "gitlab.com/acme/json/releases/download", "2.1.0", h1)),
		("another tag form", row_of("github.com/Acme/Json/releases/download/v{v}/", "github.com/Acme/Json/releases/download", "2.1.0", h1)),
		("another file prefix", row_of("github.com/Acme/Json/releases/download/{v}/Engine-", "github.com/Acme/Json/releases/download", "2.1.0", h1)),
	]
	bad = rows.keep_if(
		|(_, row)| match AuditCheck.state_of({ answer: answer_of([row]), entry: e }) {
			Err(NotIndexed) => Bool.False
			Ok(_) => Bool.True
		},
	).map(|(label, _)| label)
	dbg bad
	bad == []
}

# HS3: with a decoy first (another repository, then the right row), the right row is found.
expect {
	decoy = rel("github.com/Acme/Jsonx/releases/download/{v}/", "2.1.0", h1, "https://github.com/Acme/Jsonx/releases/download/2.1.0/${h1}.tar.zst")
	right = rel("github.com/Acme/Json/releases/download/{v}/", "2.1.0", h1, "https://github.com/Acme/Json/releases/download/2.1.0/${h1}.tar.zst")
	e = entry("github.com/acme/json/releases/download/{v}/", "2.1.0", h1)
	match AuditCheck.state_of({ answer: answer_of([decoy, right]), entry: e }) {
		Ok(found) => found.row == right
		Err(_) => Bool.False
	}
}

# --- the log check stays exact (guard: Design 8, R-SE2, R-LV2) ---
# HS6: the log proves the URL. The check has the group of the row (the stored spelling), and the leaf of the log has the stored spelling. A leaf in another letter case is another label: `EntryDiffers`. The relaxed compare of HS1 is NOT used here.
expect {
	stored = { ..rel("github.com/Acme/Json/releases/download/{v}/", "2.1.0", h1, "https://github.com/Acme/Json/releases/download/2.1.0/${h1}.tar.zst"), yanked: Bool.False, yank_reason: Err(None) }
	check = LogProof.tool_check({ name: "acme/json", row: stored })
	leaf = |grp| { grp, version: "2.1.0", hash: h1, time: 1788264000000 }
	[
		LogProof.check_leaf(check, leaf("github.com/Acme/Json/releases/download/{v}/")),
		LogProof.check_leaf(check, leaf("github.com/acme/json/releases/download/{v}/")),
		LogProof.check_leaf({ ..check, url: "https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst" }, leaf("github.com/Acme/Json/releases/download/{v}/")),
	]
		== [Ok({}), Err(EntryDiffers), Err(UrlDiffers)]
}

# --- HS1 (the other places that compare a header value with the rows of the registry) ---
# HS1 (R-AD19, R-I9): `tln add acme/json` when the header has the group of that package under the spelling `Acme/Json` (or the reverse): the entry exists, so the result is `Existing` with its alias. HS6: another repository is a new alias.
expect {
	url = |repo| "https://github.com/${repo}/releases/download/2.1.0/${h1}.tar.zst"
	header = |repo| [{ alias: "j", url: url(repo), is_platform: Bool.False }]
	go = |repo_header, repo_new| match Alias.choose({ name: "acme/json", url: url(repo_new), is_platform: Bool.False, as_alias: Err(Unset), header: header(repo_header) }) {
		Ok(a) => a
		Err(_) => crash "no alias"
	}
	[go("acme/json", "Acme/Json"), go("Acme/Json", "acme/json"), go("acme/jsonx", "Acme/Json"), go("Evil/Json", "Acme/Json")]
		== [Alias.Existing("j"), Alias.Existing("j"), Alias.New("json"), Alias.New("json")]
}

# HS1 (R-C9, R-YK5): a yanked row that is the header value stays a candidate (the pick may keep it). The header value is `acme/json 2.1.0` and the row is `Acme/Json 2.1.0` with the same hash. HS6: the same hash and version in another repository is not held.
expect {
	row = |group, repo, tag| { ..rel(group, "2.1.0", h1, "https://github.com/${repo}/releases/download/${tag}/${h1}.tar.zst"), yanked: Bool.True }
	held = ["https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"]
	kept = |r| ClosureIndex.live({ releases: [r], held }).len()
	[kept(row("github.com/Acme/Json/releases/download/{v}/", "Acme/Json", "2.1.0")), kept(row("github.com/Acme/Jsonx/releases/download/{v}/", "Acme/Jsonx", "2.1.0")), kept(row("github.com/Acme/Json/releases/download/v{v}/", "Acme/Json", "v2.1.0"))] == [1, 0, 0]
}

# HS1 (R-AP28 case 1, Design Q461): the header value `acme/json 2.1.0` has the hash `h1`, the registry has the label (the group, 2.1.0) with another hash `h2`: the registry's release is dropped (the header URL wins). The group is the same with no letter case. HS6: another repository keeps its candidate.
expect {
	known = ["https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"]
	cand = |repo, hash| candidate({ url: "https://github.com/${repo}/releases/download/2.1.0/${hash}.tar.zst", tag: "2.1.0", published: 100 })
	left = |c| ClosureIndex.drop_labels({ list: [c], known }).len()
	[left(cand("Acme/Json", h2)), left(cand("Acme/Json", h1)), left(cand("Acme/Jsonx", h2)), left(cand("Evil/Json", h2))] == [0, 1, 1, 1]
}

# HS1 (R-AP28, R-IX3): the note `fixed: not in the registry index` is for a header value whose group the registry rows do not have. The rows have `Acme/Json`, the value has `acme/json`: no note. HS6: rows of another repository: the note.
expect {
	url = "https://github.com/acme/json/releases/download/2.1.0/${h1}.tar.zst"
	note = |group| UnknownValues.anchor_note({ end: Archive, url, releases: [rel(group, "2.1.0", h2, "https://github.com/x/x/releases/download/2.1.0/${h2}.tar.zst")] })
	[note("github.com/Acme/Json/releases/download/{v}/"), note("github.com/Acme/Jsonx/releases/download/{v}/")] == [Err(None), Ok("fixed: not in the registry index")]
}

# --- HS4 (tools): `owner/repo` in another letter case is the same tool ---
# HS4: `AppName.same_tool`. An installed tool `ACME/foo` (the name that the user typed, slice 316 `gs8`) and `acme/foo`, and the derived names, are one tool. HS6: not another repository, owner or name.
expect {
	yes = [
		("ACME/foo", "acme/foo"),
		("Acme/Joy", "acme/joy/joy"),
		("acme/joy", "ACME/JOY/joy"),
		("acme/roc-x", "Acme/Roc-X/x"),
		("acme/qux/engine", "Acme/Qux/engine"),
	]
	no = [
		("acme/foo", "acme/foo2"),
		("acme/foo", "acme2/foo"),
		("acme/foo", "foo/acme"),
		("acme/joy", "acme/joy/engine"),
		("acme/joy", "acme/joy/JOY"),
		("acme/qux/engine", "acme/qux/ENGINE"),
		("acme/qux/engine", "acme/qux/helper"),
	]
	bad_yes = yes.keep_if(|(a, b)| !AppName.same_tool(a, b) or !AppName.same_tool(b, a))
	bad_no = no.keep_if(|(a, b)| AppName.same_tool(a, b) or AppName.same_tool(b, a))
	dbg bad_yes
	dbg bad_no
	bad_yes == [] and bad_no == []
}

# HS4: `ToolsJson.clash` (the binary name and the full name, R-T28): a tool that is installed as `ACME/foo` with the key `foo`, and `tln tool install acme/foo`: the same tool, not a clash of the binary name. `acme2/foo` is another tool: `Taken`.
expect {
	entries = [{ key: "foo", name: "ACME/foo", source: Release({ version: "1.1.0", url: "u" }) }]
	clash = |key, name| match ToolsJson.clash({ entries, key, name }) {
		Free => "free"
		Same(e) => "same ${e.key}"
		Taken(e) => "taken ${e.key} ${e.name}"
		Elsewhere(e) => "elsewhere ${e.key}"
	}
	[clash("foo", "acme/foo"), clash("foo", "ACME/foo"), clash("foo", "acme2/foo"), clash("bar", "acme/foo"), clash("bar", "acme/bar")]
		== ["same foo", "same foo", "taken foo ACME/foo", "elsewhere foo", "free"]
}

# HS4: `ToolsPlan.frozen_check` (the `[tools]` of `install --frozen`, R-PT7): the URL is the URL of the registry (`Acme/foo`), the ref is the name that the author typed (`acme/foo`). They are the same app. Another repository is a finding as before.
expect {
	url = |repo| "https://github.com/${repo}/releases/download/1.0.0/prefix-${h1}.tar.zst"
	e = |key, ref, repo, line| { key, ref, url: Ok(url(repo)), line }
	check = |tools| match ToolsPlan.frozen_check({ path: "/p/talon.toml", tools }) {
		Ok({}) => "ok"
		Err(f) => "${f.kind.code().to_str()}"
	}
	[check([e("a", "acme/foo/prefix@^1", "Acme/foo", 2)]), check([e("a", "Acme/foo/prefix", "acme/foo", 2)]), check([e("a", "acme/foo/prefix", "acme/foo2", 2)]), check([e("a", "acme/foo/prefix", "acme2/foo", 2)])]
		== ["ok", "ok", "14", "14"]
}

# HS6 (review of the code, 2026-12-20): a name that is missing is no tool. `AppName.of_repo` gives nothing for a name of 3 parts and for an empty text, and 2 missing names are not the same tool. Else a URL with no name passes `install --frozen` for each `ref`.
expect {
	no = [("", "acme/foo/prefix"), ("", "acme/foo"), ("", "foo"), ("acme/foo/prefix", "")]
	bad = no.keep_if(|(a, b)| AppName.same_tool(a, b) or AppName.same_tool(b, a))
	dbg bad
	bad == []
}
