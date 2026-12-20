import AppName
import Fail
import Ident
import JsonDoc
import Lookup
import TalonFile

## `tools.json`, the manifest of the global tools (slice 046, CLI 6.4 R-T4, R-T27, R-T28, CLI 6.1 R-LY2, R-LY3, R-TF1 to R-TF3, R-CC6). Part A (TESTING.md 2.2): pure decisions. The command code is `ToolFlow`.
## Slice 027 fixed a provisional form (question Q1 of `docs/slices/027-setup.md`) and `Setup.tool_names` reads it. Slice 046 confirms it and gives the fields of each tool. The text is one line (`TalonFile.render`):
##
## ```json
## {"format":1,"tools":{"foo":{"name":"acme/foo","source":{"kind":"release","version":"1.1.0","url":"https://github.com/acme/foo/releases/download/1.1.0/<hash>.tar.zst"},"build":{"hashes":["<hash>"],"nightly":"nightly-2026-10-14-38a3029","target":"x64musl"},"sha256":"<64 hex digits>","libs":[],"installed_at":"2026-10-15T12:00:00Z"}}}
## ```
##
## | Field | Content | Rule |
## | --- | --- | --- |
## | key of `tools` | The name of the bin dir entry (R-ST15), the binary name (R-T28). `Setup.tool_names` reads the keys. | R-ST1, R-T28 |
## | `name` | The full name `owner/repo` (or `host/path`), Design 4.1 | R-T4, R-T27 |
## | `source` | `{"kind":"release","version","url"}`: the release and the URL of its app bundle (the hash of the bundle is in the URL). `{"kind":"git","commit","ref"}`: written by slice 048, read here only as a kind (R-T23, R-T27: a release install replaces it). | R-T4, R-T10 |
## | `build` | The build id (Design 4.1, R-ID6): `hashes` (the hash of each release URL entry of the app header, in header order, the platform is one of them), `nightly` (the compiler id of the build, R-T5: the compiler can be removed later), `target` (`BuildSkip.target` of the machine, R-T8: no `--target`) | R-T4, R-T1, R-T5, R-T8 |
## | `sha256` | The sha256 of the installed file in the data bin dir. It identifies this file only, Talon never compares it with the sha256 of another build (R-T4). | R-T4 |
## | `libs` | The run-time libraries of a glibc build (R-T8). Slice 046 writes `[]` (question Q4: no Fx call reads the bytes of a file). | R-T8 |
## | `installed_at` | `Clock.format_utc` of the time of Talon (`TALON_NOW`) | R-T4 |
##
## A field that Talon does not know stays when Talon writes the file (R-TF2). A newer `format` is exit 19 (R-TF3). A missing file is no tool.
ToolsJson :: [].{

	## The `format` of `tools.json` that this Talon writes (R-TF1, R-TF2).
	format : U64
	format = 1

	## What a tool was built from. `Git` is the form of slice 048 (R-T23).
	Source : [Release({ version : Str, url : Str }), Git({ commit : Str, ref : Str })]

	## Slice 232 (R-TF8): an entry of `tools` with a `source.kind` that this tln does not know. It is not used, it stays as it is when the file is written, `tool list` shows it.
	Newer : { key : Str, name : Str, kind : Str }

	## An entry of `tools` as `items` gives it: a tool that tln knows, or a `Newer` entry.
	Item : [Known(Tool), Newer(Newer)]

	## One tool as `read` gives it: the key (the binary name), the full name and the source.
	Entry : { key : Str, name : Str, source : Source }

	## One tool that a build made: the fields of the table above. `key` is the key of `tools`.
	Built : { key : Str, name : Str, version : Str, url : Str, hashes : List(Str), nightly : Str, target : Str, sha256 : Str, libs : List(Str), installed_at : Str }

	## What a binary name and a full name mean for the tools that are installed (R-T26, R-T27, R-T28, R-CC6):
	##
	## | Case | Result |
	## | --- | --- |
	## | No tool has the key and no tool has the full name | `Free` |
	## | A tool has the key and the same full name | `Same(entry)`: the same tool, a build replaces it (R-T26, R-T27) |
	## | A tool has the key and another full name | `Taken(entry)`: the binary name clash (R-T28) |
	## | No tool has the key, and a tool with the same full name has another key | `Elsewhere(entry)`: the same app under another binary name (question Q2) |
	##
	## The key is looked at first.
	Clash : [Free, Same(Entry), Taken(Entry), Elsewhere(Entry)]

	## The tools of the file. `text` is `Err(NotFound)` for a missing file (no tool). `path` is for the messages.
	##
	## | Text | Result |
	## | --- | --- |
	## | A missing file, or no `tools` field | `Ok([])` |
	## | `{"format":1,"tools":{...}}` | One `Entry` for each key of `tools`, in the order of the text |
	## | Not JSON, no integer `format` | Kind `Input` (exit 19): `<path>: the content does not parse` |
	## | A `format` above 1 | Kind `Input`: `<path>: format <n> is newer than this tln (format 1). Run: tln tool update talon, or move <path> away to start fresh` (`TalonFile.open`) |
	## | `tools` is not an object | Kind `Input`: `<path>: tools is not an object` |
	## | A tool that is not an object, or has no text `name`, or has no `source` with a known `kind` and its fields | Kind `Input`: `<path>: tool <key>: <what>` with `<what>` `is not an object`, `has no name` or `has no source that tln knows` |
	read : { path : Str, text : Try(Str, [NotFound]) } -> Try(List(Entry), Fail)
	read = |facts| Ok(
		ToolsJson.items(facts)?.keep_oks(
			|item| match item {
				Known(tool) => Ok({ key: tool.key, name: tool.name, source: tool.source })
				Newer(_) => Err(Skip)
			},
		),
	)

	## Slice 232 (R-TF8): the entries of `tools` in the order of the text, the key `talon` left out. An entry with a text `kind` of its `source` that is not `release` or `git` is `Newer`. Any other fault is a failure of `read`.
	items : { path : Str, text : Try(Str, [NotFound]) } -> Try(List(Item), Fail)
	items = |facts| match facts.text {
		Err(NotFound) => Ok([])
		Ok(text) => {
			file = open_file(facts.path, text)?
			match tools_of(facts.path, file.fields)? {
				Ok(tools) => others(tools).fold_try([], |kept, (key, doc)| Ok(kept.append(item_of(facts.path, key, doc)?)))
				Err(NoTools) => Ok([])
			}
		}
	}

	## Slice 232 (R-TF8): the first `Newer` item with the key or the full name `ref`, exact.
	newer_for : { items : List(Item), ref : Str } -> Try(Newer, [None])
	newer_for = |facts| match facts.items.find_first(
		|item| match item {
			Newer(n) => n.key == facts.ref or n.name == facts.ref
			Known(_) => Bool.False
		},
	) {
		Ok(Newer(n)) => Ok(n)
		_ => Err(None)
	}

	## Slice 232 (R-TF8, R-EC19): the failure of a command that targets a `Newer` item. Kind `Input`, with the hint of slice 231.
	newer_fail : { path : Str, item : Newer } -> Fail
	newer_fail = |facts| Fail.with_hint(Fail.new(Input, "${facts.path}: tool ${facts.item.key}: source kind \"${facts.item.kind}\" needs a newer tln"))

	## The text of the file after the tool `built` is added, or replaces the tool with the same key (R-T26, R-T27). `text` is the file as it is now. The other tools and the other top-level fields stay as they are (R-TF2), in their
	## place; a new tool is the last of `tools`. A replaced tool keeps the fields that Talon does not know, in their place (R-TF2); the fields of the table are the new ones. A file with no `tools` field gets the field at the end. A failure is the one of `read` for the parts that it reads (`TalonFile.open`).
	add : { path : Str, text : Try(Str, [NotFound]), built : Built } -> Try(Str, Fail)
	add = |facts| ToolsJson.put({ path: facts.path, text: facts.text, tool: release_tool(facts.built) })

	## The decision of the table of `Clash`. `entries` are the tools of the file, `key` is the binary name that the install wants, `name` is the full name of the app. `owner/repo` and its derived name are one app (`AppName.same_tool`, slice 314c2a, N15).
	clash : { entries : List(Entry), key : Str, name : Str } -> Clash
	clash = |facts| match facts.entries.find_first(|e| e.key == facts.key) {
		Ok(e) => if (AppName.same_tool(e.name, facts.name)) Same(e) else Taken(e)
		Err(_) => match ToolsJson.of_app({ entries: facts.entries, name: facts.name }) {
			Ok(e) => Elsewhere(e)
			Err(None) => Free
		}
	}

	## The installed tool of the app `name`: the tool with that full name, else the tool that is the same app (`AppName.same_tool`: `owner/repo` and its derived name, slice 314c2a, N15).
	of_app : { entries : List(Entry), name : Str } -> Try(Entry, [None])
	of_app = |facts| match facts.entries.find_first(|e| AppName.same_name(e.name, facts.name)) {
		Ok(e) => Ok(e)
		Err(_) => facts.entries.find_first(|e| AppName.same_tool(e.name, facts.name)).map_err(|_| None)
	}

	## R-SC3: the tools as the entities of a name lookup (`Lookup.find` with the scope `Tool`). `alias` is the key (the binary name), `name` the full name. A release tool has its version and its series (`Ident.series_of`). A git tool has no version
	## (`Err(None)`) and no series. `note` is the empty text.
	entities : List(Entry) -> List(Lookup.Entity)
	entities = |entries| entries.map(
		|e| match e.source {
			Release(rel) => { alias: e.key, name: e.name, series: Ident.series_of(rel.version) ?? "", version: Ok(rel.version), note: "" }
			Git(_) => { alias: e.key, name: e.name, series: "", version: Err(None), note: "" }
		},
	)

	## Slice 048 (R-T4, R-T7, R-T23): one tool with all the fields of the manifest. `source` is the form of the table at the top of this file. `path` is the `--path` of a git tool (R-T23): the field `path` of the object `source`. It is not there for no `--path` and for a release.
	## `hashes`, `nightly` and `target` are the build id (the object `build`). A field that is missing from the file gives the empty text (`nightly`, `target`, `sha256`, `installed_at`) or the empty list (`hashes`, `libs`).
	Tool : { key : Str, name : Str, source : Source, path : Try(Str, [None]), hashes : List(Str), nightly : Str, target : Str, sha256 : Str, libs : List(Str), installed_at : Str }

	## R-T4, R-T7: the tools of the file with all their fields, in the order of the text. The reading rules of `read` hold (a missing file is no tool, the `format`, a tool with no name or no known source: kind `Input`). The `source` of a git tool has the optional text `path`.
	manifest : { path : Str, text : Try(Str, [NotFound]) } -> Try(List(Tool), Fail)
	manifest = |facts| Ok(
		ToolsJson.items(facts)?.keep_oks(
			|item| match item {
				Known(tool) => Ok(tool)
				Newer(_) => Err(Skip)
			},
		),
	)

	## R-T4, R-T23, R-T26, R-T27, R-TF2: the text of the file after `tool` is put in `tools`. It replaces the tool with the same key in its place, else it is the last tool. The rules of `add` hold: the other tools and the other top-level fields stay, a replaced tool keeps the fields that Talon does not
	## know, a file with no `tools` field gets the field at the end, a missing file gives a new file. The object `source` is written whole from `tool.source` and `tool.path`: a git source is `{"kind":"git","commit","ref"}` and `"path"` when `tool.path` is `Ok`.
	put : { path : Str, text : Try(Str, [NotFound]), tool : Tool } -> Try(Str, Fail)
	put = |facts| match facts.text {
		Err(NotFound) => Ok(render_fields([("tools", Obj([(facts.tool.key, tool_doc(facts.tool))]))]))
		Ok(text) => {
			file = open_file(facts.path, text)?
			tools = tools_of(facts.path, file.fields)?
			Ok(render_fields(with_doc(file.fields, tools, facts.tool.key, tool_doc(facts.tool))))
		}
	}

	## Slice 049 (`XCache`: the manifests of `talon/x` use the field forms of `tools.json`). `text_of`: a text field of an object. `texts_of`: a list of texts (an item that is no text is left out; no list is `[]`). `object_of`: the fields of an object field (no such field, or no object: `[]`).
	text_of : List((Str, JsonDoc)), Str -> Try(Str, [Missing])
	text_of = |pairs, name| text_field(pairs, name)

	texts_of : List((Str, JsonDoc)), Str -> List(Str)
	texts_of = |pairs, name| texts_field(pairs, name)

	object_of : List((Str, JsonDoc)), Str -> List((Str, JsonDoc))
	object_of = |pairs, name| match pairs.find_first(|(field, _)| field == name) {
		Ok((_, Obj(found))) => found
		_ => []
	}

	## Slice 049: the object `source` of the fields, as the table at the top gives it. No object, or a `kind` that Talon does not know: `Unknown`.
	source_in : List((Str, JsonDoc)) -> Try(Source, [Unknown])
	source_in = |pairs| match object_of(pairs, "source") {
		[] => Err(Unknown)
		found => source_of(found)
	}

	## Slice 049: the version text of a source as the reports show it: the version of a release, `git <ref>` of a git build.
	source_text : Source -> Str
	source_text = |source| match source {
		Release(rel) => rel.version
		Git(git) => "git ${git.ref}"
	}

	## Slice 049: the object `source` of a source. A git source has no `path` here.
	source_json : Source -> JsonDoc
	source_json = |source| match source {
		Release(rel) => Obj([("kind", Text("release")), ("version", Text(rel.version)), ("url", Text(rel.url))])
		Git(git) => Obj([("kind", Text("git")), ("commit", Text(git.commit)), ("ref", Text(git.ref))])
	}

	## R-B6 (`tln tool rm`): the text of the file after the tool with `key` is removed from `tools`. The other tools and the other top-level fields stay as they are (R-TF2). The last tool gives `"tools":{}`. A key that is not there, and a file with no `tools` field, give the text
	## as it is. A missing file gives the empty text. A text that does not parse, and a newer `format`, are the failures of `read`.
	drop : { path : Str, text : Try(Str, [NotFound]), key : Str } -> Try(Str, Fail)
	drop = |facts| match facts.text {
		Err(NotFound) => Ok("")
		Ok(text) => {
			file = open_file(facts.path, text)?
			match tools_of(facts.path, file.fields)? {
				Err(NoTools) => Ok(text)
				Ok(pairs) => if pairs.any(|(key, _)| key == facts.key) {
					without = pairs.keep_if(|(key, _)| key != facts.key)
					Ok(render_fields(file.fields.map(|(name, doc)| if (name == "tools") (name, Obj(without)) else (name, doc))))
				} else {
					Ok(text)
				}
			}
		}
	}

	## Slice 050 (CLI 6.5, R-IS6, R-S2, R-T4): the entry `talon` of `tools.json`. Talon is a tool with its own source kinds, and it is not an `Entry` or a `Tool`: `read` and `manifest` leave the key `talon` out (so `tool list`, `tool update` with no name, the lookups and the clash test never see it, question Q-S2), and
	## `talon` and `put_talon` read and write it. The text of an entry (the same fields as a tool, the order of the table at the top):
	##
	## ```json
	## "talon":{"name":"roc-talon/talon","source":{"kind":"prebuilt","version":"0.3.2","url":"https://github.com/roc-talon/talon/releases/download/v0.3.2/tln-x64musl"},"build":{"hashes":[],"nightly":"","target":"x64musl"},"sha256":"<64 hex digits>","libs":[],"installed_at":"2026-10-15T12:00:00Z"}
	## ```
	##
	## A source build (`--from-source`) has the source of a git tool (`{"kind":"git","commit","ref","path"}`) and the `build` of its compiler. The form of the kind `prebuilt` is question Q-S1 (R-IS6 says "source: install script").
	TalonSource : [Prebuilt({ version : Str, url : Str }), Git({ commit : Str, ref : Str, path : Try(Str, [None]) })]

	Talon : { source : TalonSource, hashes : List(Str), nightly : Str, target : Str, sha256 : Str, libs : List(Str), installed_at : Str }

	## The entry `talon` of the file. A missing file, no `tools` field and no key `talon` give `Ok(Err(None))`. The failures are those of `read` for the parts that it reads (kind `Input`, exit 19), and for the entry: `<path>: tool talon: is not an object`, `<path>: tool talon: has no source that tln knows` (no object `source`, a kind other than `prebuilt` and `git`, a field of the kind that is missing).
	## A field that is missing from `build` or from the entry gives the empty text or the empty list, as `manifest`. A git source has `path` only when the object has it.
	## Slice 232 (R-TF8): an entry with a text `kind` that is not `prebuilt` or `git` is `Ok(Err(None))`, so `tool update talon` goes on.
	talon : { path : Str, text : Try(Str, [NotFound]) } -> Try(Try(Talon, [None]), Fail)
	talon = |facts| talon_read(facts, Bool.False)

	## Slice 232 (R-TF8, R-IS6): `talon`, but each fault of the entry is `Ok(Err(None))`: `tln setup` replaces an entry that it can not read. A fault of the file stays a failure.
	talon_repair : { path : Str, text : Try(Str, [NotFound]) } -> Try(Try(Talon, [None]), Fail)
	talon_repair = |facts| talon_read(facts, Bool.True)

	## The text of the file after `talon` is the entry `talon`: in its place when there is one (a field that Talon does not know stays, R-TF2), else the last entry of `tools` (a file with no `tools` field gets the field at the end, a missing file gives a new file). The other tools and the other top-level fields stay as they are. The failures are those of `put`.
	put_talon : { path : Str, text : Try(Str, [NotFound]), talon : Talon } -> Try(Str, Fail)
	put_talon = |facts| match facts.text {
		Err(NotFound) => Ok(render_fields([("tools", Obj([("talon", talon_doc(facts.talon))]))]))
		Ok(text) => {
			file = open_file(facts.path, text)?
			tools = tools_of(facts.path, file.fields)?
			Ok(render_fields(with_doc(file.fields, tools, "talon", talon_doc(facts.talon))))
		}
	}
}

# The `tools` object of the fields of the file, or `NoTools` for a file with no such field.
tools_of : Str, List((Str, JsonDoc)) -> Try(Try(List((Str, JsonDoc)), [NoTools]), Fail)
tools_of = |path, fields| match fields.find_first(|(name, _)| name == "tools") {
	Ok((_, Obj(pairs))) => Ok(Ok(pairs))
	Ok(_) => Err(Fail.new(Input, "${path}: tools is not an object"))
	Err(_) => Ok(Err(NoTools))
}

# A file that Talon reads and writes: `format` 1 at most, and it can not be made again from nothing (R-TF3).
open_file : Str, Str -> Try({ format : U64, fields : List((Str, JsonDoc)) }, Fail)
open_file = |path, text| match TalonFile.open({ path, text, newest: ToolsJson.format, can_recreate: Bool.False })? {
	Use(file) => Ok(file)
	_ => Ok({ format: ToolsJson.format, fields: [] })
}

# The entry `talon` for `talon` and `talon_repair`. `repair` turns each fault of the entry into no entry.
talon_read : { path : Str, text : Try(Str, [NotFound]) }, Bool -> Try(Try(ToolsJson.Talon, [None]), Fail)
talon_read = |facts, repair| match facts.text {
	Err(NotFound) => Ok(Err(None))
	Ok(text) => {
		file = open_file(facts.path, text)?
		match tools_of(facts.path, file.fields)? {
			Err(NoTools) => Ok(Err(None))
			Ok(pairs) => match pairs.find_first(|(key, _)| key == "talon") {
				Err(_) => Ok(Err(None))
				Ok((_, doc)) => match talon_of(facts.path, doc) {
					Ok(entry) => Ok(Ok(entry))
					Err(_) if repair or other_kind(doc, ["prebuilt", "git"]).is_ok() => Ok(Err(None))
					Err(fail) => Err(fail)
				}
			}
		}
	}
}

# The text `kind` of the object `source` of an entry, when it is not one of `known`.
other_kind : JsonDoc, List(Str) -> Try(Str, [None])
other_kind = |doc, known| match doc {
	Obj(pairs) => match text_field(object_in(pairs, "source"), "kind") {
		Ok(kind) if !known.contains(kind) => Ok(kind)
		_ => Err(None)
	}
	_ => Err(None)
}

# One entry of `tools`: `Newer` when the entry has a text name and a `source` of an unknown kind, else a tool (`tool_of` fails for a bad entry, in the order object, name, source).
item_of : Str, Str, JsonDoc -> Try(ToolsJson.Item, Fail)
item_of = |path, key, doc| {
	name = match doc {
		Obj(pairs) => text_field(pairs, "name")
		_ => Err(Missing)
	}
	match (name, other_kind(doc, ["release", "git"])) {
		(Ok(found), Ok(kind)) => Ok(Newer({ key, name: found, kind }))
		_ => Ok(Known(tool_of(path, key, doc)?))
	}
}

# One tool of the `tools` object. A check fails with the first thing that is wrong: no object, no name, no known source.
entry_of : Str, Str, JsonDoc -> Try(ToolsJson.Entry, Fail)
entry_of = |path, key, doc| {
	bad = |what| Fail.new(Input, "${path}: tool ${key}: ${what}")
	pairs = match doc {
		Obj(found) => found
		_ => return Err(bad("is not an object"))
	}
	name = match text_field(pairs, "name") {
		Ok(text) => text
		Err(_) => return Err(bad("has no name"))
	}
	match pairs.find_first(|(field, _)| field == "source") {
		Ok((_, Obj(source))) => match source_of(source) {
			Ok(known) => Ok({ key, name, source: known })
			Err(_) => Err(bad("has no source that tln knows"))
		}
		_ => Err(bad("has no source that tln knows"))
	}
}

# One tool of the `tools` object with all its fields (`manifest`). `entry_of` checks the name and the source first. A field that is missing gives the empty text or the empty list.
tool_of : Str, Str, JsonDoc -> Try(ToolsJson.Tool, Fail)
tool_of = |path, key, doc| {
	entry = entry_of(path, key, doc)?
	pairs = match doc {
		Obj(found) => found
		_ => []
	}
	build = match pairs.find_first(|(field, _)| field == "build") {
		Ok((_, Obj(found))) => found
		_ => []
	}
	source = match pairs.find_first(|(field, _)| field == "source") {
		Ok((_, Obj(found))) => found
		_ => []
	}
	Ok({
		key: entry.key,
		name: entry.name,
		source: entry.source,
		path: match entry.source {
			Git(_) => match text_field(source, "path") {
				Ok(text) => Ok(text)
				Err(_) => Err(None)
			}
			Release(_) => Err(None)
		},
		hashes: texts_field(build, "hashes"),
		nightly: text_field(build, "nightly") ?? "",
		target: text_field(build, "target") ?? "",
		sha256: text_field(pairs, "sha256") ?? "",
		libs: texts_field(pairs, "libs"),
		installed_at: text_field(pairs, "installed_at") ?? "",
	})
}

# A list of texts. Anything else gives the empty list; an item that is no text is left out.
texts_field : List((Str, JsonDoc)), Str -> List(Str)
texts_field = |pairs, name| match pairs.find_first(|(field, _)| field == name) {
	Ok((_, Arr(items))) => items.keep_oks(
		|item| match item {
			Text(text) => Ok(text)
			_ => Err(NotText)
		},
	)
	_ => []
}

source_of : List((Str, JsonDoc)) -> Try(ToolsJson.Source, [Unknown])
source_of = |pairs| match text_field(pairs, "kind") {
	Ok("release") => match (text_field(pairs, "version"), text_field(pairs, "url")) {
		(Ok(version), Ok(url)) => Ok(Release({ version, url }))
		_ => Err(Unknown)
	}
	Ok("git") => match (text_field(pairs, "commit"), text_field(pairs, "ref")) {
		(Ok(commit), Ok(ref)) => Ok(Git({ commit, ref }))
		_ => Err(Unknown)
	}
	_ => Err(Unknown)
}

text_field : List((Str, JsonDoc)), Str -> Try(Str, [Missing])
text_field = |pairs, name| match pairs.find_first(|(field, _)| field == name) {
	Ok((_, Text(text))) => Ok(text)
	_ => Err(Missing)
}

# The `tools` pairs without the key `talon`: Talon is no tool of the list (question Q-S2).
others : List((Str, JsonDoc)) -> List((Str, JsonDoc))
others = |pairs| pairs.keep_if(|(key, _)| key != "talon")

# The fields of the file with `doc` as the tool `key` in `tools`: replaced in its place, else the last tool. No `tools` field: the field is the last (R-TF2).
with_doc : List((Str, JsonDoc)), Try(List((Str, JsonDoc)), [NoTools]), Str, JsonDoc -> List((Str, JsonDoc))
with_doc = |fields, tools, key, doc| match tools {
	Err(NoTools) => fields.append(("tools", Obj([(key, doc)])))
	Ok(pairs) => {
		merged = if pairs.any(|(name, _)| name == key) {
			pairs.map(|(name, old)| if (name == key) (name, merge(old, doc)) else (name, old))
		} else {
			pairs.append((key, doc))
		}
		fields.map(|(name, old)| if (name == "tools") (name, Obj(merged)) else (name, old))
	}
}

# The old object with the fields of `fresh` in their place. A field of the old object that Talon does not know stays (R-TF2). The new fields that the old object lacks follow, in the order of the table.
merge : JsonDoc, JsonDoc -> JsonDoc
merge = |old, fresh| match (old, fresh) {
	(Obj(pairs), Obj(new_fields)) => {
		replaced = pairs.map(
			|(name, doc)| match new_fields.find_first(|(key, _)| key == name) {
				Ok((_, new)) => (name, new)
				Err(_) => (name, doc)
			},
		)
		Obj(replaced.concat(new_fields.keep_if(|(key, _)| !pairs.any(|(name, _)| name == key))))
	}
	_ => fresh
}

# The tool as the table at the top of this file gives it. A git source has its `path` only with `--path`.
tool_doc : ToolsJson.Tool -> JsonDoc
tool_doc = |tool| Obj([
	("name", Text(tool.name)),
	("source", source_doc(tool)),
	("build", Obj([("hashes", Arr(tool.hashes.map(|h| Text(h)))), ("nightly", Text(tool.nightly)), ("target", Text(tool.target))])),
	("sha256", Text(tool.sha256)),
	("libs", Arr(tool.libs.map(|l| Text(l)))),
	("installed_at", Text(tool.installed_at)),
])

source_doc : ToolsJson.Tool -> JsonDoc
source_doc = |tool| match tool.source {
	Release(rel) => Obj([("kind", Text("release")), ("version", Text(rel.version)), ("url", Text(rel.url))])
	Git(git) => {
		head = [("kind", Text("git")), ("commit", Text(git.commit)), ("ref", Text(git.ref))]
		match tool.path {
			Ok(path) => Obj(head.append(("path", Text(path))))
			Err(None) => Obj(head)
		}
	}
}

# A release build as the tool with all the fields.
release_tool : ToolsJson.Built -> ToolsJson.Tool
release_tool = |built| {
	key: built.key,
	name: built.name,
	source: Release({ version: built.version, url: built.url }),
	path: Err(None),
	hashes: built.hashes,
	nightly: built.nightly,
	target: built.target,
	sha256: built.sha256,
	libs: built.libs,
	installed_at: built.installed_at,
}

render_fields : List((Str, JsonDoc)) -> Str
render_fields = |fields| TalonFile.render({ format: ToolsJson.format, fields })

# The entry `talon` of the `tools` object (question Q-S1).
talon_of : Str, JsonDoc -> Try(ToolsJson.Talon, Fail)
talon_of = |path, doc| {
	bad = |what| Fail.new(Input, "${path}: tool talon: ${what}")
	pairs = match doc {
		Obj(found) => found
		_ => return Err(bad("is not an object"))
	}
	source_fields = object_in(pairs, "source")
	source = match talon_source(source_fields) {
		Ok(known) => known
		Err(_) => return Err(bad("has no source that tln knows"))
	}
	build = object_in(pairs, "build")
	Ok({
		source,
		hashes: texts_field(build, "hashes"),
		nightly: text_field(build, "nightly") ?? "",
		target: text_field(build, "target") ?? "",
		sha256: text_field(pairs, "sha256") ?? "",
		libs: texts_field(pairs, "libs"),
		installed_at: text_field(pairs, "installed_at") ?? "",
	})
}

object_in : List((Str, JsonDoc)), Str -> List((Str, JsonDoc))
object_in = |pairs, name| match pairs.find_first(|(field, _)| field == name) {
	Ok((_, Obj(found))) => found
	_ => []
}

talon_source : List((Str, JsonDoc)) -> Try(ToolsJson.TalonSource, [Unknown])
talon_source = |pairs| match text_field(pairs, "kind") {
	Ok("prebuilt") => match (text_field(pairs, "version"), text_field(pairs, "url")) {
		(Ok(version), Ok(url)) => Ok(Prebuilt({ version, url }))
		_ => Err(Unknown)
	}
	Ok("git") => match (text_field(pairs, "commit"), text_field(pairs, "ref")) {
		(Ok(commit), Ok(ref)) => Ok(Git({ commit, ref, path: text_field(pairs, "path").map_err(|Missing| None) }))
		_ => Err(Unknown)
	}
	_ => Err(Unknown)
}

# The entry `talon` as the doc comment of `talon` gives it. A git source has its `path` only when the entry has one.
talon_doc : ToolsJson.Talon -> JsonDoc
talon_doc = |talon| Obj([
	("name", Text("roc-talon/talon")),
	("source", talon_source_doc(talon.source)),
	("build", Obj([("hashes", Arr(talon.hashes.map(|h| Text(h)))), ("nightly", Text(talon.nightly)), ("target", Text(talon.target))])),
	("sha256", Text(talon.sha256)),
	("libs", Arr(talon.libs.map(|l| Text(l)))),
	("installed_at", Text(talon.installed_at)),
])

talon_source_doc : ToolsJson.TalonSource -> JsonDoc
talon_source_doc = |source| match source {
	Prebuilt(pre) => Obj([("kind", Text("prebuilt")), ("version", Text(pre.version)), ("url", Text(pre.url))])
	Git(git) => {
		head = [("kind", Text("git")), ("commit", Text(git.commit)), ("ref", Text(git.ref))]
		match git.path {
			Ok(path) => Obj(head.append(("path", Text(path))))
			Err(None) => Obj(head)
		}
	}
}
