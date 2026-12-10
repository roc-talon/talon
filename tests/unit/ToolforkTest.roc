import lib.Channel
import lib.ToolInstall
import lib.ToolUpdate

ToolforkTest :: [].{}

# Slice 304, R-CH6 R-CH9 R-T11 R-T12 R-T25 R-NI17 R-DL1 R-SO10 (Design Q709): a tool app header whose `roc:` entry is a fork tag is mapped to its channel by the tag-prefix (R-CH6: the project talon.toml first, then config.toml).
# An installed build is the compiler. A build that is not installed is refused with the existing not-installed text. Talon never downloads a user-channel build for a tool.
# New names for the code agent (a proposal; until they exist this file does not compile: red on purpose). E = { name : Str, source : Str, tag_prefix : Str } (`Channel.Entry`). `installed` is `Launch.toolchains_all!` (the official ids and the user builds).
#   `ToolInstall.compiler_for : { pin : Try(Str, [NoPin]), installed : List(Str), config : List(E), project : List(E) } -> [NoPin, Use(Str), Missing(Str), NoTable(Str), TwoTables(List(Str)), ..]`
#       (as `ToolInstall.compiler`; for a fork tag the id in `Use` and in `Missing` is the id of the build, which is the tag text (slice 305, Design Q712). `NoTable(<name>)` and `TwoTables(<names>)` are the results of `Channel.header_channel`: exit 2 with the unknown-channel text and the two-tables text (Design Q710 (1), R-CH6, R-CH8). `tool update` calls `compiler_for` for the pin of each job, so it gets the same exit 2.)
#   `ToolInstall.fork_missing : Str -> Fail`   (see the test below)
#   `ToolUpdate.downloads_for : { pins : List(Str), installed : List(Str), config : List(E), project : List(E) } -> { downloads : List(Str), missing : List(Str) }`
#       (`downloads` is `ToolUpdate.downloads` of the pins that are not fork tags. `missing` are the build ids of the fork-tag pins that are not installed, in the order of `pins`, with no repeat: the command stops for them with the not-installed text, and never downloads them.)

reify = { name: "reify-nightly", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

# Slice 305 (Design Q712 (B), (I)): reify2 has the key of reify (one tag-prefix, one source): one channel under 2 names.
reify2 = { name: "reify2", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

other = { name: "other", source: "acme/roc-other", tag_prefix: "nightly-other-" }

tag = "nightly-reify-2026-11-30-dcc7c46"

# Slice 305 (Design Q712 (A)): the build id is the tag.
id = tag

tag2 = "nightly-reify-2026-12-01-aaaaaaa"

id2 = tag2

official = "nightly-2026-10-14-38a3029"

# R-CH6 R-T11 R-T12: the fork tag is mapped to the build id, and the build in the store is the compiler.
expect {
	compiler = |pin, installed, config, project| ToolInstall.compiler_for({ pin, installed, config, project })
	rows = [
		("installed, the table in config.toml", compiler(Ok(tag), [id, official], [reify], []), Use(id)),
		("installed, the table in the project", compiler(Ok(tag), [id], [], [reify]), Use(id)),
		("installed, a table in each file: the project first (R-CH6)", compiler(Ok(tag), [id], [other, reify], [reify]), Use(id)),
		("not installed", compiler(Ok(tag), [official], [reify], []), Missing(id)),
		("not installed, an empty store", compiler(Ok(tag), [], [reify], []), Missing(id)),
		("another build of the channel is installed: not the pin", compiler(Ok(tag), [id2], [reify], []), Missing(id)),
		("the other build is the pin", compiler(Ok(tag2), [id, id2], [reify], []), Use(id2)),
		# Design Q710 (1), R-CH6, R-CH8: no table with the tag-prefix and the build is not installed: exit 2 (slice 305: `NoTable(<tag-prefix>)`). Design Q715 (3), which replaces Q710 (1) for this case (R-CH6): an installed build with no table is used (Q712 (H)).
		("no table, not installed", compiler(Ok(tag), [official], [], []), NoTable("nightly-reify-")),
		("no table with that tag-prefix, not installed", compiler(Ok(tag), [], [other], [other]), NoTable("nightly-reify-")),
		("slice 305, Q715 (3): no table, installed: the build", compiler(Ok(tag), [id, official], [], []), Use(id)),
		("slice 305, Q715 (3): no table with that tag-prefix, installed: the build", compiler(Ok(tag), [id], [other], [other]), Use(id)),
		("slice 305 (Q712 (I)): 2 tables of one key in config.toml: one channel", compiler(Ok(tag), [id], [reify, reify2], []), Use(id)),
		("2 tables in config.toml, one in the project: the project first", compiler(Ok(tag), [id], [reify, reify2], [reify]), Use(id)),
		# The old forms do not change: an official pin is `Use` or `Missing` with its own id, no pin is `NoPin`.
		("official pin installed", compiler(Ok(official), [official, id], [reify], []), Use(official)),
		("official pin not installed", compiler(Ok(official), [id], [reify], []), Missing(official)),
		("no pin", compiler(Err(NoPin), [id], [reify], []), NoPin),
	]
	bad = rows.keep_if(|(_, got, want)| got != want)
	dbg bad
	bad == []
}

# R-T16 R-DL1 R-NI8 (Q709): the stop for a fork build that is not installed. `ToolInstall.want` cannot give it: `Pin.has_source` is true for a user id such as `nightly-reify-2026-11-30-dcc7c46`, so `want` gives `Install` for `--yes` and
# `TALON_AUTO_INSTALL=yes`, and the stop "Pass --roc pinned or --yes" for no answer. A fork build is never downloaded, so the flow must not call `want` with it. The new `ToolInstall.fork_missing : Str -> Fail` (the id of the build)
# is the text of the `Refuse` row of `want`, kind `Consent` (exit 13): `the compiler <id> is not installed. Run: tln roc install <id>.` (the existing not-installed text; the id is the build id, a TW24 proposal).
expect {
	fail = ToolInstall.fork_missing(id)
	fail.line() == "tln: error[consent]: the compiler ${id} is not installed. Run: tln roc install ${id}."
}

# R-CH6 R-NI17 R-T25 R-DL1 (Q709): `tool update`. A fork-tag pin is never a download: an installed build is nothing to do, a build that is not installed is `missing`. The official pins keep `ToolUpdate.downloads`.
expect {
	got = |pins, installed, config, project| ToolUpdate.downloads_for({ pins, installed, config, project })
	rows = [
		("fork tag, installed", got([tag], [id], [reify], []), { downloads: [], missing: [] }),
		("fork tag, not installed", got([tag], [], [reify], []), { downloads: [], missing: [id] }),
		("fork tag, the table in the project", got([tag], [], [], [reify]), { downloads: [], missing: [id] }),
		("2 tags, one repeated, one installed", got([tag, tag2, tag], [id], [reify], []), { downloads: [], missing: [id2] }),
		("an official pin and a fork tag", got([official, tag], [], [reify], []), { downloads: [official], missing: [id] }),
		("an official pin is installed, the fork build is not", got([tag, official], [official], [reify], []), { downloads: [], missing: [id] }),
		("an official pin only: as `downloads`", got([official, official], [], [reify], []), { downloads: [official], missing: [] }),
		("no pins", got([], [id], [reify], []), { downloads: [], missing: [] }),
	]
	bad = rows.keep_if(|(_, g, want)| g != want)
	dbg bad
	bad == []
}

# R-CH6 (control): the mapping that the code uses is `Channel.header_channel` (slice 301). Slice 305 (Design Q712 (A)): the id for the tag is the tag (the id of the build in the store).
expect {
	found = match Channel.header_channel({ tag, config: [reify], project: [] }) {
		Found(f) => f.id
		_ => "none"
	}
	found == id
}
