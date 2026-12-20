import records.Artifact
import records.Closure
import records.Index
import records.Release

AppsTest :: [].{}

# W0 tests of slice 314c1 (docs/slices/314c1-registry.md, Design Q724, rule N9; R-AP1, R-AP2, R-AP13, R-AP14, R-AP17, R-AP44, R-AP51): the list member `apps` of the answers.
# Red now, but the guards: the stubs read `[]` and write no member.

row : U64, Str, Str -> Release.Row
row = |log_index, hash, group| { log_index, hash, group, series: "0.35", version: "0.35.0", url: "https://github.com/acme/joy/releases/download/0.35.0/${hash}.tar.zst", tag: Ok("0.35.0"), roc_version: Err(None), repo: Ok("acme/joy"), published_at: 1000, yanked: Bool.False, yank_reason: Err(None), withdrawn: Err(None), provenance: ["webhook"], kind: Err(None) }

plain = "github.com/acme/joy/releases/download/{v}/"

plat : Release.Row
plat = { ..row(1, "H1", plain), kind: Ok(Platform) }

app_row : Release.Row
app_row = { ..row(2, "H2", "${plain}joy-"), kind: Ok(App) }

art : Artifact.Row
art = { hash: "H2", kind: App, exposed: [], platform_hash: Ok("H1"), roc_pin: Err(None), size: 10, deps: [], target_names: [] }

closure : Closure.Answer
closure = { artifacts: [], releases: [plat], apps: [app_row], epochs: [], runs: [], nearest: [], hints: [], log_size: 2, unknown: [], checked: [], repos: [] }

# N9 R-AP1 R-AP13, proposal P1: `apps` is after `releases`, each item is the record of `releases`.
expect Index.encode_releases({ releases: [plat], apps: [app_row], checked: Err(None), repos: [] }) == "{\"releases\":[${Release.encode(plat)}],\"apps\":[${Release.encode(app_row)}],\"checked\":null,\"repos\":[]}"

# N9 R-AP14, R-AP2, P1: the same place in the page and in the artifact answer.
expect {
	Index.encode_page({ releases: [], apps: [app_row], repos: [] }) == "{\"releases\":[],\"apps\":[${Release.encode(app_row)}],\"repos\":[]}"
		and Index.encode_detail({ artifact: art, releases: [], apps: [app_row], repos: [] }) == "{\"artifact\":${Artifact.encode(art)},\"releases\":[],\"apps\":[${Release.encode(app_row)}],\"repos\":[]}"
}

# N9 R-AP17, P1: the members of the closure answer are in alphabetical order, so `apps` is the first.
expect Closure.encode_answer(closure).starts_with("{\"apps\":[${Release.encode(app_row)}],\"artifacts\":[]")

# N9: what the encoders write, the decoders read back, with both lists.
expect {
	list = { releases: [plat], apps: [app_row, { ..app_row, log_index: 3 }], checked: Err(None), repos: [] }
	page = { releases: [plat], apps: [app_row], repos: [] }
	detail = { artifact: art, releases: [plat], apps: [app_row], repos: [] }
	Index.decode_releases(Index.encode_releases(list)) == Ok(list)
		and Index.decode_page(Index.encode_page(page)) == Ok(page)
		and Index.decode_detail(Index.encode_detail(detail)) == Ok(detail)
		and Closure.decode_answer(Closure.encode_answer(closure)) == Ok(closure)
}

# Guard (green now), P1 R-AP3: an empty `apps` is not written. So each answer with no bare app keeps its bytes and its ETag.
expect {
	Index.encode_releases({ releases: [plat], apps: [], checked: Err(None), repos: [] }) == "{\"releases\":[${Release.encode(plat)}],\"checked\":null,\"repos\":[]}"
		and Index.encode_page({ releases: [], apps: [], repos: [] }) == "{\"releases\":[],\"repos\":[]}"
		and Index.encode_detail({ artifact: art, releases: [], apps: [], repos: [] }) == "{\"artifact\":${Artifact.encode(art)},\"releases\":[],\"repos\":[]}"
		and !Closure.encode_answer({ ..closure, apps: [] }).contains("\"apps\"")
}

# Guard (green now), N9 R-AP44: a new reader of an answer of an old Worker: a missing member is the empty list.
expect {
	Index.decode_releases("{\"releases\":[${Release.encode(plat)}],\"checked\":null,\"repos\":[]}") == Ok({ releases: [plat], apps: [], checked: Err(None), repos: [] })
		and Index.decode_page("{\"releases\":[],\"repos\":[]}") == Ok({ releases: [], apps: [], repos: [] })
		and Closure.decode_answer(Closure.encode_answer({ ..closure, apps: [] })) == Ok({ ..closure, apps: [] })
}

# Guard (green now), N9 R-AP51: a member that is not a list of releases is a malformed answer, not the empty list: `null`, a number, an item that is no release.
expect {
	bad = |value| match Index.decode_releases("{\"releases\":[],\"apps\":${value},\"checked\":null,\"repos\":[]}") {
		Err(BadJson(_)) => Bool.True
		Ok(_) => Bool.False
	}
	bad("null") and bad("1") and bad("[{\"log_index\":1}]")
}

# Guard (green now), N9 R-AP44, design section 7: a reader of the record before 314c ignores `apps`, so an old `tln` sees no derived row and no error.
OldPage : { releases : List({ log_index : U64, hash : Str, group : Str }), repos : List({ name : Str }) }

expect {
	old : Try(OldPage, _)
	old = Json.parse("{\"releases\":[${Release.encode(plat)}],\"apps\":[${Release.encode(app_row)}],\"repos\":[]}")
	match old {
		Ok(p) => p.releases.map(|r| r.log_index) == [1]
		Err(_) => Bool.False
	}
}
