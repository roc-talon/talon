import lib.ClosureQuery
import lib.Reads
import records.Id
import records.Release

ClosureSpellingTest :: [].{}

# W0 tests of the spelling of `owner/repo` in the closure query (slice 319, docs/slices/319-closure-spelling.md, rules RC1 to RC5; Design Q726):
# `ClosureQuery.names_group`, the members `repo`, `head` and `tail` of `groups_json`, and `ClosureQuery.keep_release`.

group : Str, Str -> Str
group = |name, rest| "github.com/${name}/releases/download/${rest}"

stored : Str
stored = group("Acme/Json", "{v}/")

# RC1: the same group in another ASCII letter case of the owner and of the repository, each way.
expect ["Acme/Json", "acme/json", "ACME/JSON", "aCME/jSON"].all(|name| ClosureQuery.names_group(group(name, "{v}/"), stored) and ClosureQuery.names_group(stored, group(name, "{v}/")))

# RC1: the tag form and the file prefix are the same text.
expect ClosureQuery.names_group(group("acme/json", "v{v}/Engine-"), group("Acme/Json", "v{v}/Engine-"))

# RC4: another owner, another repository, another tag form, another file prefix, another path, another host, letters that are not ASCII, and a text that is no group are other groups.
expect {
	others = [
		group("evil/json", "{v}/"),
		group("acme/jsonx", "{v}/"),
		group("acme/jso", "{v}/"),
		group("json/acme", "{v}/"),
		group("acme/js%n", "{v}/"),
		group("acme/j\u(017f)on", "{v}/"),
		group("acme/json", "v{v}/"),
		group("acme/json", "{V}/"),
		group("acme/json", "{v}/engine-"),
		"github.com/acme/json/Releases/download/{v}/",
		"GitHub.com/Acme/Json/releases/download/{v}/",
		"www.github.com/Acme/Json/releases/download/{v}/",
		"https://github.com/Acme/Json/releases/download/{v}/",
		"github.com/acme/json",
		"github.com/acme",
		"",
	]
	others.all(|text| !ClosureQuery.names_group(text, stored) and !ClosureQuery.names_group(stored, text))
}

# RC4: the case of the tag form and of the file prefix is exact.
expect !ClosureQuery.names_group(group("acme/json", "V{v}/"), group("Acme/Json", "v{v}/"))
expect !ClosureQuery.names_group(group("acme/json", "{v}/engine-"), group("Acme/Json", "{v}/Engine-"))

# RC4: a group on another host is compared as exact text (R-AP56).
expect {
	a = "example.com/Acme/Json/{v}/"
	ClosureQuery.names_group(a, a) and !ClosureQuery.names_group("example.com/acme/json/{v}/", a)
}

body : List(Str) -> Str
body = |groups| "{\"groups\":[${Str.join_with(groups.map(|g| "{\"group\":${Json.to_str(g)}}"), ",")}],\"hashes\":[]}"

groups_json : List(Str) -> Str
groups_json = |groups| match ClosureQuery.parse(body(groups).to_utf8()) {
	Ok(q) => q.groups_json
	Err(_) => "refused"
}

ends : Str
ends = "\"lo\":-9223372036854775808,\"hi\":9223372036854775807"

# One item of `groups_json` for a `github.com` group: `form` is the id of the text as sent, `repo` is the id of the lower-case name, `head` has the lower-case name, `tail` is the rest as sent.
item : Str, Str, Str -> Str
item = |text, name, tail| "{\"form\":${I64.to_str(Reads.form_id(text))},${ends},\"repo\":${I64.to_str(Id.name_id(3, name.to_utf8()))},\"head\":\"github.com/${name}\",\"tail\":${Json.to_str(tail)}}"

# RC1: the SQL gets what it needs to find the stored group. The id of the exact text stays, so the stored spelling is found as today.
expect groups_json([group("ACME/Json", "v{v}/Engine-")]) == "[${item(group("ACME/Json", "v{v}/Engine-"), "acme/json", "/releases/download/v{v}/Engine-")}]"

# RC1, R-AP16: two spellings are two items, in the order of the request.
expect groups_json([stored, group("acme/json", "{v}/")]) == "[${item(stored, "acme/json", "/releases/download/{v}/")},${item(group("acme/json", "{v}/"), "acme/json", "/releases/download/{v}/")}]"

# RC4: a quote or a backslash in a group is text in the parameter, not JSON.
expect {
	tail = "/x\",\"tail\":\"\\y/"
	groups_json(["github.com/a/b${tail}"]) == "[${item("github.com/a/b${tail}", "a/b", tail)}]"
}

# RC4: a group on another host, and a text with no owner, no repository or no path, have no `repo`, `head` and `tail`: the item of today (guard).
expect {
	["example.com/Acme/Json/{v}/", "GitHub.com/a/b/{v}/", "github.com/a", "github.com/a/b", "github.com//b/{v}/", "github.com/a//{v}/", ""].all(
		|text| groups_json([text]) == "[{\"form\":${I64.to_str(Reads.form_id(text))},${ends}}]",
	)
}

h1 : Str
h1 = "thX6LZfHDZZKUs92febYZhYRcXddmzfzF2NvTkPNE"

release : Str, Str, Str -> Release.Row
release = |text, series, version| {
	log_index: 1,
	hash: h1,
	group: text,
	series,
	version,
	url: "https://example.com/x.tar.zst",
	tag: Err(None),
	roc_version: Err(None),
	repo: Err(None),
	published_at: 0,
	yanked: Bool.False,
	yank_reason: Err(None),
	withdrawn: Err(None),
	provenance: ["ingest"],
	kind: Err(None),
}

query : List(ClosureQuery.Filter) -> ClosureQuery.Query
query = |filters| { groups_json: "", hashes_json: "", from: Err(None), to: Err(None), hash_texts: [], filters }

series_of : Str, Str -> ClosureQuery.Filter
series_of = |name, series| { group: group(name, "{v}/"), series: Ok(series), range: Err(None) }

one = release(stored, "1", "1.0.0")

two = release(stored, "2", "2.0.0")

three = release(stored, "3", "3.0.0")

# RC2, R-AP41 row 4: a filter in another spelling applies to the releases of the stored group: series and range. A hash of the request stays (R-AP63).
expect {
	by_series = query([series_of("acme/json", "1")])
	by_range = query([{ group: group("ACME/JSON", "{v}/"), series: Err(None), range: Ok("^2.0.0") }])
	ClosureQuery.keep_release(by_series, one)
		and !ClosureQuery.keep_release(by_series, two)
		and ClosureQuery.keep_release(by_range, two)
		and !ClosureQuery.keep_release(by_range, one)
		and ClosureQuery.keep_release({ ..by_series, hash_texts: [h1] }, two)
}

# RC3: two spellings with two series: the releases of both stay, not the third series. The order of the request does not count.
expect {
	a = series_of("Acme/Json", "1")
	b = series_of("acme/json", "2")
	[query([a, b]), query([b, a])].all(|q| ClosureQuery.keep_release(q, one) and ClosureQuery.keep_release(q, two) and !ClosureQuery.keep_release(q, three))
}

# RC3: one text two times: a release must fit both filters, as today (guard).
expect {
	q = query([series_of("Acme/Json", "1"), { group: stored, series: Err(None), range: Ok("^1.1.0") }])
	!ClosureQuery.keep_release(q, one) and ClosureQuery.keep_release(q, release(stored, "1", "1.1.0"))
}

# RC4: a filter of another repository, tag form or host does not touch the release (guard).
expect {
	filters = ["evil/json", "acme/jsonx"].map(|name| series_of(name, "9")).concat([{ group: group("acme/json", "v{v}/"), series: Ok("9"), range: Err(None) }, { group: "GitHub.com/Acme/Json/releases/download/{v}/", series: Ok("9"), range: Err(None) }])
	filters.all(|f| ClosureQuery.keep_release(query([f]), one))
}
