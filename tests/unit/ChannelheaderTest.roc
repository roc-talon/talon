import lib.Channel
import lib.Nightlies
import lib.Pin

ChannelheaderTest :: [].{}

# Slice 301, R-CH6 R-CH9 R-CH14 R-CH17 R-R4 R-SO10 R-SO11 R-NS7 (Design Q708): a build of a header-pinnable user channel is pinned in the app header `roc:` entry with its tag text.
# New names for the code agent (a proposal; until they exist this file does not compile: red on purpose). E = { name : Str, source : Str, tag_prefix : Str }.
#   `Channel.header_pinnable : Str -> Bool`   (R-CH6: is the tag-prefix of the form `nightly-<name>-`, with `<name>` = `[a-z][a-z0-9]*`?)
#   `Channel.fork_name : Str -> Try(Str, [NotFork])`   (R-CH6: the `<name>` of a pin text `nightly-<name>-<YYYY-MM-DD>-<sha>`; any other text is `NotFork`)
#   `Channel.header_channel : { tag : Str, config : List(E), project : List(E) } -> [NotFork, Found({ table : E, id : Str, from : [Project, Config] }), NoTable(Str), ..]`  (slice 305: the id is the tag, `NoTable` holds the tag-prefix, no `TwoTables` row)
#       (R-CH6: the channel of a header pin, by the tag-prefix. The tables of the project first, then those of config.toml. `NoTable(<name>)`: exit 2 with the unknown-channel text.
#        `TwoTables(<names in file order>)`: 2 or more tables of config.toml have the tag-prefix and no project table has it, exit 2.)
#   `Channel.header_tag : { id : Str, table : E } -> Try(Str, [NotPinnable])`   (R-CH6, R-CH14: the tag text that `roc use` and `upgrade roc` write in the header for a build id)

reify = { name: "reify-nightly", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

# Slice 305 (Design Q712 (B), (I)): reify2 has the key of reify (one tag-prefix, one source): one channel under 2 names. 2 sources are exit 19 at the table read (ChannelreadTest).
reify2 = { name: "reify2", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

mine = { name: "mine", source: "Karakatiza666/roc-mine", tag_prefix: "fork-" }

tag = "nightly-reify-2026-11-30-dcc7c46"

# Slice 305 (Design Q712 (A)): the build id is the tag.
id = tag

# The id of tln 0.0.4 and older (Design Q712 (F)): not a pin text.
old_id = "reify-nightly-2026-11-30-dcc7c46"

# R-CH6: the test is the form of the tag-prefix only (no probe, no channel parameter). `nightly-<name>-` with `<name>` = `[a-z][a-z0-9]*`.
# Not header-pinnable: the built-in prefix `nightly-` (no name), a name with `-`, an upper-case letter or a first digit, a prefix that does not start with `nightly-`.
expect {
	rows = [
		("nightly-reify-", Channel.header_pinnable("nightly-reify-"), Bool.True),
		("a name with a digit", Channel.header_pinnable("nightly-r2d2-"), Bool.True),
		("one letter", Channel.header_pinnable("nightly-r-"), Bool.True),
		("the built-in prefix has no name", Channel.header_pinnable("nightly-"), Bool.False),
		("a name with -", Channel.header_pinnable("nightly-re-ify-"), Bool.False),
		("a name with .", Channel.header_pinnable("nightly-re.ify-"), Bool.False),
		("a name with _", Channel.header_pinnable("nightly-re_ify-"), Bool.False),
		("upper case", Channel.header_pinnable("nightly-Reify-"), Bool.False),
		("a first digit", Channel.header_pinnable("nightly-2reify-"), Bool.False),
		("another start", Channel.header_pinnable("fork-"), Bool.False),
		("the name first", Channel.header_pinnable("reify-nightly-"), Bool.False),
		("no - at the end", Channel.header_pinnable("nightly-reify"), Bool.False),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH6 R-CH8: the `<name>` of a fork pin text, for the unknown-channel text. The date has the ISO form (R-CH4, R-CH5), the sha 7 or more hex digits.
# Not a fork pin: an official nightly in both forms, a release, a user-channel id, a name that is not `[a-z][a-z0-9]*`, a bad date, a missing sha, the `-safe` twin.
expect {
	rows = [
		("reify", Channel.fork_name(tag), Ok("reify")),
		("a name with a digit", Channel.fork_name("nightly-r2d2-2026-11-30-dcc7c46"), Ok("r2d2")),
		("an official nightly", Channel.fork_name("nightly-2026-11-30-dcc7c46"), Err(NotFork)),
		("an official nightly, month name", Channel.fork_name("nightly-2026-July-31-123c5d7"), Err(NotFork)),
		("a release", Channel.fork_name("0.1.0"), Err(NotFork)),
		("slice 305: the old id of tln 0.0.4 is no pin text", Channel.fork_name(old_id), Err(NotFork)),
		("a name with -", Channel.fork_name("nightly-re-ify-2026-11-30-dcc7c46"), Err(NotFork)),
		("upper case", Channel.fork_name("nightly-Reify-2026-11-30-dcc7c46"), Err(NotFork)),
		("month 13", Channel.fork_name("nightly-reify-2026-13-30-dcc7c46"), Err(NotFork)),
		("a month name (Q614 item 7)", Channel.fork_name("nightly-reify-2026-July-31-123c5d7"), Err(NotFork)),
		("no sha", Channel.fork_name("nightly-reify-2026-11-30"), Err(NotFork)),
		("a short sha", Channel.fork_name("nightly-reify-2026-11-30-dcc7c4"), Err(NotFork)),
		("the -safe twin", Channel.fork_name("nightly-reify-2026-11-30-dcc7c46-safe"), Err(NotFork)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH6: the channel of a header pin, by the tag-prefix. The tables of the project `talon.toml` come first, then those of `config.toml`. `from` tells the caller to print the Design Q616 warning
# (`Config`: the project has no table). Slice 305 (Design Q712): the id is the tag text (R-CH5). No table: `NoTable(<tag-prefix>)` (the caller decides with the store: Design Q712 (H)).
# 2 tables of one key in config.toml are one channel: the first table in the file (Design Q712 (I)). `TwoTables` is gone (2 sources are exit 19 at the table read).
# A text that is not a fork pin (an official nightly, a release, a tag of a channel that is not header-pinnable) is `NotFork`: the old rules decide.
expect {
	find = |t, config, project| Channel.header_channel({ tag: t, config, project })
	rows = [
		("the project table", find(tag, [reify], [reify]), Found({ table: reify, id, from: Project })),
		("only config.toml has the table", find(tag, [reify], []), Found({ table: reify, id, from: Config })),
		("only the project has the table (R-CH11 decides later)", find(tag, [], [reify]), Found({ table: reify, id, from: Project })),
		("the project table first, also with another name in config.toml", find(tag, [reify2], [reify]), Found({ table: reify, id, from: Project })),
		("no table: the tag-prefix of the pin", find(tag, [mine], [mine]), NoTable("nightly-reify-")),
		("2 tables of one key in config.toml: the first one", find(tag, [reify, mine, reify2], []), Found({ table: reify, id, from: Config })),
		("2 tables of one key in config.toml, the project has one", find(tag, [reify, reify2], [reify2]), Found({ table: reify2, id, from: Project })),
		("an official nightly", find("nightly-2026-11-30-dcc7c46", [reify], [reify]), NotFork),
		("a release", find("0.1.0", [reify], [reify]), NotFork),
		("a tag of a channel that is not header-pinnable", find("fork-2026-11-30-1234567", [mine], [mine]), NotFork),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH6 R-CH14 R-CH15: the tag text that Talon writes in the header for a build id: the tag-prefix and `<date>-<sha>`. A channel that is not header-pinnable has no
# header pin (its pin stays `[toolchain] roc = "=<id>"` in talon.toml).
expect {
	rows = [
		("reify-nightly", Channel.header_tag({ id, table: reify }), Ok(tag)),
		("reify2, the same tag-prefix", Channel.header_tag({ id, table: reify2 }), Ok(tag)),
		("mine (fork-)", Channel.header_tag({ id: "fork-2026-11-30-1234567", table: mine }), Err(NotPinnable)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH5 (slice 305, Design Q712 (A)): the tag text of a fork pin is the id of the build: `Nightlies.id_of` gives the tag, `Channel.parse_id` reads it, and it counts as a nightly for the
# `nightly` switch (R-CH9). It is still not an official nightly (`Pin.is_nightly`), so the version of roc, the consent of R-NS2 and the registry do not see it as one (R-CH9, R-NS7, R-R4).
# Its line is the user line of its tag-prefix.
expect {
	rows = [
		("id_of", Nightlies.id_of({ name: "reify-nightly", tag_prefix: "nightly-reify-", tag }) == Ok(tag), Bool.True),
		("is_nightly", Pin.is_nightly(tag), Bool.False),
		("counts_as_nightly", Pin.counts_as_nightly(tag), Bool.True),
		("parse_id", Channel.parse_id(tag).is_ok(), Bool.True),
		("line", Pin.line(tag) == User("nightly-reify-"), Bool.True),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
