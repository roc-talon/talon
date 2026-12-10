import lib.Channel

PathpinTest :: [].{}

# Slice 302, R-PH8 R-CH6 R-CH9 R-CH11 R-SO10 R-SO11 R-R4 (Design Q708 item 5, Design Q709 rulings): the `roc` on `PATH` is the held compiler of a project with no `roc:` entry. When it reports a fork
# tag, it counts as the build of the channel of its tag-prefix: the tables of the project `talon.toml` first, then those of `config.toml` (as the header pin of R-CH6; no list and no download,
# so R-CH11 exit 19 does not apply). An app header gets the tag text. A package or a platform gets the key `[toolchain] roc = "=<id>"` of the root `talon.toml` (Q709 ruling Q1).
# New names for the code agent (a proposal; until they exist this file does not compile: red on purpose). E = { name : Str, source : Str, tag_prefix : Str }.
#   `Channel.path_build : { id : Str, config : List(E), project : List(E) } -> Try(Str, [NoCompiler])`   (it replaces `Channel.path_build : Str, List(E) -> ...` of slice 301: a new input `project`)
#   `Channel.path_pin : { id : Str, config : List(E), project : List(E), kind : [App, Package, Platform] } -> [Header(Str), Key(Str), NotWritten]`
#       (R-PH8: what a command writes for the held id of the `roc` on `PATH`, after `Channel.path_build`.
#        `Header(text)`: the `roc:` entry of the header: a nightly or a release (any kind of file), or, in an app, the tag text (`Channel.header_tag`) of a build of a header-pinnable channel.
#        `Key(id)`: the root `talon.toml` gets `[toolchain] roc = "=<id>"`: a build of a channel (found by the tag-prefix of the id in the tables of the project, then of config.toml; slice 305) in a package
#        or a platform, and a build of a channel that is not header-pinnable in an app (R-CH6). `NotWritten`: no table (R-SO11), or a local id.)
# Q709 rulings Q3 and Q4 (`upgrade roc` moves to the newest build; the lock commands write no pin) are checked by scenarios, not here.

reify = { name: "reify-nightly", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

# Slice 305 (Design Q712 (B), (I)): reify2 has the key of reify (one tag-prefix, one source): one channel under 2 names. 2 tables with 2 sources are exit 19 at the table read (ChannelreadTest), so no row here has them.
reify2 = { name: "reify2", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

mine = { name: "mine", source: "Karakatiza666/roc-mine", tag_prefix: "fork-" }

tag = "nightly-reify-2026-11-30-dcc7c46"

# Slice 305 (Design Q712 (A)): the id of the build is the tag.
id = tag

# R-PH8 R-CH6 R-CH14: what is written for the held id.
expect {
	rows = [
		("a nightly", Channel.path_pin({ id: "nightly-2026-10-14-38a3029", config: [reify], project: [], kind: App }), Header("nightly-2026-10-14-38a3029")),
		("a release", Channel.path_pin({ id: "0.1.0", config: [reify], project: [], kind: App }), Header("0.1.0")),
		("a fork build, an app", Channel.path_pin({ id, config: [reify], project: [], kind: App }), Header(tag)),
		("a fork build, an app, other tables too", Channel.path_pin({ id, config: [mine, reify], project: [], kind: App }), Header(tag)),
		("slice 305: one channel under 2 names in config.toml, an app", Channel.path_pin({ id, config: [reify, reify2], project: [], kind: App }), Header(tag)),
		("a nightly, a package", Channel.path_pin({ id: "nightly-2026-10-14-38a3029", config: [], project: [], kind: Package }), Header("nightly-2026-10-14-38a3029")),
		("a nightly, a platform", Channel.path_pin({ id: "nightly-2026-10-14-38a3029", config: [], project: [], kind: Platform }), Header("nightly-2026-10-14-38a3029")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q709 ruling Q1 (R-CH6): a package or a platform has no fork tag in its header (an official compiler stops with a parse error): the key of the root `talon.toml`.
# A channel that is not header-pinnable has the key also in an app.
expect {
	rows = [
		("a fork build, a package", Channel.path_pin({ id, config: [reify], project: [], kind: Package }), Key(id)),
		("a fork build, a platform", Channel.path_pin({ id, config: [reify], project: [], kind: Platform }), Key(id)),
		("a build of a channel that is not header-pinnable, an app", Channel.path_pin({ id: "fork-2026-11-30-1234567", config: [mine], project: [], kind: App }), Key("fork-2026-11-30-1234567")),
		("a build of a channel that is not header-pinnable, a package", Channel.path_pin({ id: "fork-2026-11-30-1234567", config: [mine], project: [], kind: Package }), Key("fork-2026-11-30-1234567")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# Q709 ruling Q2 (R-CH6 order): a table of the project `talon.toml` is looked up first, then `config.toml`. A table only in the project makes the build a channel build.
expect {
	rows = [
		("a table only in the project, an app", Channel.path_pin({ id, config: [], project: [reify], kind: App }), Header(tag)),
		("a table only in the project, a package", Channel.path_pin({ id, config: [], project: [reify], kind: Package }), Key(id)),
		("the project and config.toml, an app", Channel.path_pin({ id, config: [reify], project: [reify], kind: App }), Header(tag)),
		("the project has the table, config.toml has 2 tables of the key", Channel.path_pin({ id, config: [reify, reify2], project: [reify], kind: App }), Header(tag)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-SO11 R-R4: a build that no table names is never written.
expect {
	rows = [
		("a fork build, no table", Channel.path_pin({ id, config: [], project: [], kind: App }), NotWritten),
		("a fork build, other tables only", Channel.path_pin({ id, config: [mine], project: [mine], kind: App }), NotWritten),
		("a fork build, no table, a package", Channel.path_pin({ id, config: [], project: [], kind: Package }), NotWritten),
		("a local id", Channel.path_pin({ id: "debug-dcc7c46", config: [reify], project: [], kind: App }), NotWritten),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-SO10 R-SO11 (Design Q708, Q709 ruling Q2): `Channel.path_build` maps the tag that the `roc` on `PATH` reports. A fork tag is the build of the channel of its tag-prefix when the project has a
# table of it, or, with no project table, when a table of `config.toml` has it. With no table it is a local build: no compiler. Slice 305 (Design Q712): the id is the tag, and 2 tables of one key are one channel.
# Any other id is as it is.
expect {
	rows = [
		("a fork tag, one table", Channel.path_build({ id: tag, config: [reify], project: [] }), Ok(id)),
		("a fork tag, one table among others", Channel.path_build({ id: tag, config: [mine, reify], project: [] }), Ok(id)),
		("a fork tag, a table only in the project", Channel.path_build({ id: tag, config: [], project: [reify] }), Ok(id)),
		("a fork tag, the project table first", Channel.path_build({ id: tag, config: [reify, reify2], project: [reify2] }), Ok(tag)),
		("a fork tag, no table", Channel.path_build({ id: tag, config: [], project: [] }), Err(NoCompiler)),
		("a fork tag, a table of another prefix", Channel.path_build({ id: tag, config: [mine], project: [mine] }), Err(NoCompiler)),
		("slice 305 (Q712 (I)): a fork tag, 2 tables of one key in config.toml: one channel", Channel.path_build({ id: tag, config: [reify, reify2], project: [] }), Ok(tag)),
		("a nightly", Channel.path_build({ id: "nightly-2026-10-14-38a3029", config: [reify], project: [] }), Ok("nightly-2026-10-14-38a3029")),
		("a release", Channel.path_build({ id: "0.1.0", config: [], project: [] }), Ok("0.1.0")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}
