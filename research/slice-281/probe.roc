app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }

# Slice 281 scope probe (docs/slices/281-package-prereleases.md section 2): prints today's behaviour with dbg. Not a suite test: every expect fails on purpose.
import lib.Ident
import lib.Index
import lib.Ranges
import lib.Selector

h = "9LY5pVf1tPH1sGnyVhEC45z3R7SZc3MApWRN8QvUat17"

url = |tag| "https://github.com/acme/json/releases/download/${tag}/${h}.tar.zst"

view = |tag| match Ident.of_url(url(tag)) {
	Ok(i) => "${i.version} ${i.series} ${i.group.form}"
	Err(Foreign) => "Foreign"
}

expect {
	dbg view("0.26.0-rc1")
	Bool.False
}
expect {
	dbg view("v0.26.0-beta.2")
	Bool.False
}
expect {
	dbg view("0.26.0+meta")
	Bool.False
}
expect {
	dbg view("0.26.0.4")
	Bool.False
}
expect {
	dbg view("0.26.0_x")
	Bool.False
}
expect {
	dbg view("0.26.0-rc1+b")
	Bool.False
}

sel = |t| match Selector.parse(t, Bool.False) {
	Ok(Exact(v)) => "Exact ${v}"
	Ok(Range(r)) => "Range ${r}"
	Ok(_) => "other"
	Err(_) => "Err"
}

expect {
	dbg sel("0.26.0-rc1")
	Bool.False
}
expect {
	dbg sel("=0.26.0-rc1")
	Bool.False
}
expect {
	dbg sel("^0.26.0-rc1")
	Bool.False
}
expect {
	dbg sel("0.26.0+meta")
	Bool.False
}

adm = |r, v| Ranges.admits({ ranges: [r], version: v })

expect {
	dbg [adm("^0.26.0", "0.26.0-rc1"), adm("*", "0.26.0-rc1"), adm(">=0.26.0-rc1", "0.26.0-rc1"), adm("=0.26.0-rc1", "0.26.0-rc1"), adm("^0.26.0-rc1", "0.26.0-rc2"), adm("^0.26.0-rc1", "0.26.0"), adm("=0.26.0-rc1", "0.26.0"), adm(">=0.26.0-rc1, <0.27.0", "0.26.1")]
	Bool.False
}

expect {
	dbg Ranges.implied("0.26.0-rc1")
	Bool.False
}
expect {
	dbg Ident.series_of("0.26.0-rc1")
	Bool.False
}

rel = |tag, pre, at| "{\"tag_name\":\"${tag}\",\"draft\":false,\"prerelease\":${if (pre) "true" else "false"},\"published_at\":\"${at}\",\"assets\":[{\"name\":\"${h}.tar.zst\",\"size\":5,\"browser_download_url\":\"x\"}]}"

expect {
	pg = "[${Str.join_with([rel("0.26.0", Bool.False, "2026-10-01T00:00:00Z"), rel("0.27.0-rc1", Bool.False, "2026-11-01T00:00:00Z"), rel("0.27.0-rc2", Bool.True, "2026-11-02T00:00:00Z")], ",")}]"
	got = match Index.candidates({ owner: "acme", repo: "json", pages: [pg], known: [] }) {
		Ok(f) => f.list
		Err(_) => []
	}
	ne = match Index.new_entry({ name: "acme/json", list: got }) {
		Ok(e) => "${e.form} ${Str.join_with(e.list.map(|c| c.tag), ",")} ${e.note ?? "-"}"
		Err(_) => "none"
	}
	ord = Index.order(got, Highest).map(|c| c.tag)
	dbg (got.map(|c| "${c.tag}:${c.ident.version}:${c.ident.group.form}"), ne, ord)
	Bool.False
}

main! = |_args| Ok({})
