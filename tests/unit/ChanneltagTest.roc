import lib.Channel
import lib.Clean

ChanneltagTest :: [].{}

# Slice 305 (docs/slices/305-tag-build-ids.md), Design Q712: the release tag `<tag-prefix><date>-<sha>` is the build id of a user channel, the key of a channel is (tag-prefix, source),
# and the reserved words are a check of the tag-prefix. R-CH3 R-CH4 R-CH5 R-CH8 R-CH10 R-CH12 R-CH13 R-CH15 R-CH17.
# New and changed names for the code agent (a proposal; until they exist this file does not compile: red on purpose). E = { name : Str, source : Str, tag_prefix : Str } (`Channel.Entry`).
#   `Channel.tag_prefix_check : Str -> Try({}, [BadTagPrefix, ReservedPrefix])`   (changed: `ReservedPrefix` for `nightly-` and for a prefix that starts with a reserved word and `-`, Q712 (C))
#   `Channel.prefix_given : { given : Str, tags : List(Str) } -> Try(Str, [BadPrefix, ReservedPrefix, NoTag])`   (changed: `--tag-prefix nightly-` and `--tag-prefix git-x-` are `ReservedPrefix`, before the tags)
#   `Channel.reserved_prefix_text : Str -> Str`   (new: the exit 2 text of `add --tag-prefix <reserved>`, TW24)
#   `Channel.prefix_taken : { prefix : Str, source : Str, config : List(E) } -> [Free, Same(Str), Other(Str)]`   (new, R-CH12 (5): the table of config.toml that has the tag-prefix; `Same(name)` when its source is
#       the source of the add, `Other(name)` else. Both are exit 2.)
#   `Channel.taken_text : { name : Str, prefix : Str, source : Str, taken : [Same(Str), Other(Str)] } -> Str`   (new: the exit 2 text, TW24)
#   `Channel.source_conflict : { prefix : Str, source : Str, installed : List({ id : Str, source : Try(Str, [Unset]) }) } -> Try({}, [Conflict(Str)])`   (changed: the field `prefix` in place of `name`)
#   `Channel.conflict_text : { name : Str, prefix : Str, source : Str, recorded : Str } -> { message : Str, hint : Str }`   (changed: a new field `prefix`)
#   `Channel.update_ref : { name : Try(Str, [NoName]), default : Try(Str, [Unset]), config : List(E), project : List(E) } -> Try(Str, [NoTable(Str)])`   (changed: the tables give the channel of the
#       default, by its tag-prefix; `NoTable(<tag-prefix>)` is exit 2, R-CH15 (3))
#   `Channel.bad_selector_text : { name : Str, prefix : Str, selector : Str } -> { message : Str, hint : Str }`   (changed: a new field `prefix` for the hint)
#   `Channel.old_dir : { name : Str, record : [NoRecord, Url(Str)], config : List(E) } -> Bool`   (new, R-CH17, Q712 (G), Q715 (1): is the `toolchains/` dir `name` an old form? A name in the user-tag form
#       is old when it is not the release tag in the GitHub download URL (`/releases/download/<tag>/`) of its `.talon.json`. With no record, or with a URL of another form, it is current only when its
#       tag-prefix has a table of `config` (the tables of config.toml).)
#   `Channel.unknown_pin_text : Str -> Try({ message : Str, hint : Str }, [NotChannelText])`   (new, R-CH17 (3), R-CH8, Q715 (4): the exit 2 text of an unknown compiler id read from `default-roc` or
#       `[toolchain] roc`: the R-CH8 text and the hint of an old 0.0.4 id, TW24. An id from the command line keeps `Channel.unknown_text` with no hint.)
#   `Clean.old_action : { dry_run : Bool, yes : Bool, terminal : Bool } -> [Show, Ask, Remove, Keep]`   (new, R-CH17 (2), Q715 (2): what `tln cache clean` does with old dirs. `yes` is `--yes` or
#       TALON_AUTO_INSTALL=yes; `terminal` is false with no terminal, and with `--json` (R-NR1). The other dirs follow R-NI7 as before.)
#   `Clean.kept_line : { path : Str, size : Str } -> Str` and `Clean.kept_note : { count : U64, size : Str } -> Str`   (new, TW24: the lines of `Keep`))

reify = { name: "reify", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

mine = { name: "mine", source: "Karakatiza666/roc-mine", tag_prefix: "fork-" }

# Design Q712 (B): one key under another name.
reify_nightly = { name: "reify-nightly", source: "Karakatiza666/roc-reify-nightlies", tag_prefix: "nightly-reify-" }

tag = "nightly-reify-2026-11-30-dcc7c46"

# Q712 (C), R-CH4: `nightly-` (the prefix of the built-in channel) and the reserved starts are refused. A prefix that only contains a reserved word, or that starts with `nightly-` and a name, is valid.
# The form check comes first: a bad form is `BadTagPrefix` also when it starts like a reserved word.
expect {
	reserved = ["nightly-", "git-", "git-fork-", "link-", "link-x-", "copy-", "zig-", "zig-0.15-", "debug-", "local-", "compat-", "stable-", "stable-1-"]
	free = ["nightly-reify-", "nightly-git-", "my-git-", "gitfork-", "stable1-", "fork-", "reify-nightly-", "v-", "x.y_z-"]
	bad = ["nightly", "Git-", "git_", ""]
	got_reserved = reserved.map(|p| Channel.tag_prefix_check(p))
	got_free = free.map(|p| Channel.tag_prefix_check(p))
	got_bad = bad.map(|p| Channel.tag_prefix_check(p))
	dbg (got_reserved, got_free, got_bad)
	got_reserved == reserved.map(|_| Err(ReservedPrefix)) and got_free == free.map(|_| Ok({})) and got_bad == bad.map(|_| Err(BadTagPrefix))
}

# Q712 (C), R-CH12 (Q617 item 3): `--tag-prefix` with a reserved prefix is refused before the tags (exit 2, no request). The text is a proposal (TW24).
expect {
	tags = ["nightly-2026-11-02-aaaaaaa", "git-fork-2026-11-03-1111111"]
	rows = [
		("nightly-", Channel.prefix_given({ given: "nightly-", tags }), Err(ReservedPrefix)),
		("git-fork-", Channel.prefix_given({ given: "git-fork-", tags }), Err(ReservedPrefix)),
		("a bad form", Channel.prefix_given({ given: "Bad_", tags }), Err(BadPrefix)),
		("a good prefix with a tag", Channel.prefix_given({ given: "nightly-reify-", tags: [tag] }), Ok("nightly-reify-")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
		and Channel.reserved_prefix_text("git-fork-")
			== "git-fork- is a reserved tag-prefix. A tag-prefix must not be nightly- and must not start with git-, link-, copy-, zig-, debug-, local-, compat- or stable-, because the tag is the build id."
}

# Q712 (B), R-CH12 (5), R-CH13 (1): `add` refuses a tag-prefix that another table of config.toml has (exit 2, nothing is written). With the same source the text says that the channel is added already
# under its name. The texts are a proposal (TW24).
expect {
	config = [reify, mine]
	taken = |prefix, source| Channel.prefix_taken({ prefix, source, config })
	rows = [
		("a free prefix", taken("nightly-other-", "acme/roc-other"), Free),
		("the prefix of reify, the same source", taken("nightly-reify-", "Karakatiza666/roc-reify-nightlies"), Same("reify")),
		("the prefix of reify, another source", taken("nightly-reify-", "acme/roc-other"), Other("reify")),
		("the prefix of mine", taken("fork-", "acme/roc-other"), Other("mine")),
		("no table", Channel.prefix_taken({ prefix: "fork-", source: "acme/roc-other", config: [] }), Free),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
		and Channel.taken_text({ name: "reify2", prefix: "nightly-reify-", source: "Karakatiza666/roc-reify-nightlies", taken: Same("reify") })
			== "github.com/Karakatiza666/roc-reify-nightlies with the tag-prefix nightly-reify- is already added as channel reify. Use the name reify, or remove it first: tln roc channel remove reify"
		and Channel.taken_text({ name: "other", prefix: "fork-", source: "acme/roc-other", taken: Other("mine") })
			== "the tag-prefix fork- is the tag-prefix of channel mine already. A tag-prefix names one channel: pass another --tag-prefix, or remove mine first: tln roc channel remove mine"
}

# R-CH12 (exit 19), Q712 (B): the installed builds with the tag-prefix that record another source. An id is read from the right (R-CH5): the tag-prefix of `my-fork-2026-...` is `my-fork-`, not `my-`.
# An id with no recorded source (an old record) records no other source. The first other source in the order of the list is the answer. The name in a record (`channel`) is not read (Q712 (E)).
expect {
	own = "Karakatiza666/roc-reify-nightlies"
	other = "someone-else/roc-reify-nightlies"
	check = |prefix, installed| Channel.source_conflict({ prefix, source: own, installed })
	rows = [
		("another source", check("nightly-reify-", [{ id: "nightly-reify-2026-10-30-abc1234", source: Ok(other) }]), Err(Conflict(other))),
		("the same source", check("nightly-reify-", [{ id: "nightly-reify-2026-10-30-abc1234", source: Ok(own) }]), Ok({})),
		("no source recorded", check("nightly-reify-", [{ id: "nightly-reify-2026-10-30-abc1234", source: Err(Unset) }]), Ok({})),
		("an id of another tag-prefix", check("nightly-reify-", [{ id: "fork-2026-10-30-abc1234", source: Ok(other) }]), Ok({})),
		("a nightly id", check("nightly-reify-", [{ id: "nightly-2026-10-14-38a3029", source: Err(Unset) }]), Ok({})),
		("the short prefix is not the long prefix", check("my-", [{ id: "my-fork-2026-10-30-abc1234", source: Ok(other) }]), Ok({})),
		("the long prefix", check("my-fork-", [{ id: "my-fork-2026-10-30-abc1234", source: Ok(other) }]), Err(Conflict(other))),
		("2 ids, the second differs", check("nightly-reify-", [{ id: "nightly-reify-2026-10-30-abc1234", source: Ok(own) }, { id: "nightly-reify-2026-11-03-1708298", source: Ok(other) }]), Err(Conflict(other))),
		("an old id of tln 0.0.4 has the form of another tag-prefix", check("nightly-reify-", [{ id: "reify-nightly-2026-10-30-abc1234", source: Ok(other) }]), Ok({})),
		("no id", check("nightly-reify-", []), Ok({})),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH12: the text of the exit 19 failure names the tag-prefix. "or use another name" is gone: a name does not change the key (TW24).
expect {
	got = Channel.conflict_text({ name: "reify", prefix: "nightly-reify-", source: "Karakatiza666/roc-reify-nightlies", recorded: "someone-else/roc-reify-nightlies" })
	dbg got
	got
		== {
			message: "channel reify: installed builds with the tag-prefix nightly-reify- record the source someone-else/roc-reify-nightlies, not Karakatiza666/roc-reify-nightlies",
			hint: "Remove them with tln roc remove <id>.",
		}
}

# R-CH15 R-RU1 R-CH8, Q712 (A), (B): the ref that `roc update` gives to `RocInstall.offer!`. A name gives `<name>@latest`. No name: the channel of the default, found by its tag-prefix in the tables
# (the project first, Q712 (B): the project name is the name for refs). A nightly, a release, a git, link or copy default, or none: `@latest` as today. A user default with no table: `NoTable(<tag-prefix>)`
# (R-CH15 (3), exit 2). The name in the id is not read.
expect {
	ref = |name, default, config, project| Channel.update_ref({ name, default, config, project })
	rows = [
		("no name, no default", ref(Err(NoName), Err(Unset), [reify], []), Ok("@latest")),
		("no name, a nightly default", ref(Err(NoName), Ok("nightly-2026-11-05-bbbbbbb"), [reify], []), Ok("@latest")),
		("no name, a release default", ref(Err(NoName), Ok("0.1.0"), [reify], []), Ok("@latest")),
		("no name, a git default", ref(Err(NoName), Ok("git-dd03c09e"), [reify], []), Ok("@latest")),
		("no name, a user default, config.toml", ref(Err(NoName), Ok(tag), [mine, reify], []), Ok("reify@latest")),
		("no name, a user default, a project table of the key under another name: the project name", ref(Err(NoName), Ok(tag), [reify], [reify_nightly]), Ok("reify-nightly@latest")),
		("no name, a user default of fork-", ref(Err(NoName), Ok("fork-2026-11-03-1708298"), [reify, mine], []), Ok("mine@latest")),
		("no name, a user default, no table", ref(Err(NoName), Ok(tag), [mine], []), Err(NoTable("nightly-reify-"))),
		("no name, an old id of tln 0.0.4, no table of its form", ref(Err(NoName), Ok("reify-nightly-2026-11-30-dcc7c46"), [reify], []), Err(NoTable("reify-nightly-"))),
		("a name, no default", ref(Ok("reify"), Err(Unset), [], []), Ok("reify@latest")),
		("a name wins over a user default", ref(Ok("mine"), Ok(tag), [reify], []), Ok("mine@latest")),
		("nightly, a user default", ref(Ok("nightly"), Ok(tag), [reify], []), Ok("nightly@latest")),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH8 answer 3 of slice 241, Q712 (A): the hint names the full id, the release tag, with the tag-prefix of the channel (TW24).
expect {
	got = Channel.bad_selector_text({ name: "reify", prefix: "nightly-reify-", selector: "abc1234" })
	got.message == "reify@abc1234: only latest or a step (-1, +1) can follow a channel name"
		and got.hint == "To name one build, use its full id: tln roc install nightly-reify-<date>-<sha>"
}

# R-CH17, Q712 (F), (G), Q715 (1): a `toolchains/` dir of tln 0.0.4 or older has the old id `<name>-<date>-<sha>` as its name. With a GitHub record URL: the dir is old when its name is not the tag in the URL.
# So an old dir is an old form also when a table has the tag-prefix of its name (`reify-nightly-`). An old id that is equal to its tag (a channel `fork` with the tag-prefix `fork-`) is no old form.
# With no record or a URL of another form: current only when a table of config.toml has the tag-prefix of the name. Official nightlies, releases, git, link and copy builds are never old forms.
expect {
	url = |source, t| Url("https://github.com/${source}/releases/download/${t}/roc_asset.tar.gz")
	reify_src = "Karakatiza666/roc-reify-nightlies"
	old = |name, record| Channel.old_dir({ name, record, config: [reify] })
	rows = [
		("an old dir", old("reify-nightly-2026-11-30-dcc7c46", url(reify_src, tag)), Bool.True),
		("an old dir of a channel named reify", old("reify-2026-11-30-dcc7c46", url(reify_src, tag)), Bool.True),
		("an old dir, a table has the tag-prefix of its name", Channel.old_dir({ name: "reify-nightly-2026-11-30-dcc7c46", record: url(reify_src, tag), config: [reify, { name: "rn", source: reify_src, tag_prefix: "reify-nightly-" }] }), Bool.True),
		("the dir of the tag", old(tag, url(reify_src, tag)), Bool.False),
		("the dir of the tag, no table", Channel.old_dir({ name: tag, record: url(reify_src, tag), config: [] }), Bool.False),
		("an old id that is equal to the tag", old("fork-2026-11-30-abc1234", url("acme/roc-fork", "fork-2026-11-30-abc1234")), Bool.False),
		("an old dir of fork- with the channel name mine", old("mine-2026-11-30-abc1234", url("acme/roc-fork", "fork-2026-11-30-abc1234")), Bool.True),
		("Q715 (1): no record, a table has the tag-prefix", old(tag, NoRecord), Bool.False),
		("Q715 (1): no record, no table has the tag-prefix", old("mine-2026-11-01-1234567", NoRecord), Bool.True),
		("Q715 (1): no record, the old form of a table name", old("reify-2026-11-01-1234567", NoRecord), Bool.True),
		("Q715 (1): another URL form, a table has the tag-prefix", old(tag, Url("https://objects.example.org/roc/${tag}.tar.gz")), Bool.False),
		("Q715 (1): another URL form, no table has the tag-prefix", old("reify-2026-11-02-bbbbbbb", Url("https://objects.example.org/roc/reify-2026-11-02-bbbbbbb.tar.gz")), Bool.True),
		("an official nightly", old("nightly-2026-10-09-258ab27", url("roc-lang/nightlies", "nightly-2026-10-09-258ab27")), Bool.False),
		("an official nightly, no record", old("nightly-2026-10-09-258ab27", NoRecord), Bool.False),
		("a release, no record", old("0.1.0", NoRecord), Bool.False),
		("a git build", old("git-dd03c09e", NoRecord), Bool.False),
		("a link", old("link-dev", NoRecord), Bool.False),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH17 (3), R-CH8, Q715 (4): an unknown compiler id read from `default-roc` or `[toolchain] roc` gives the R-CH8 text and a hint for an old 0.0.4 id (TW24). The texts that are no id keep their rows of
# `Channel.unknown_text` (ChannelinstallTest).
expect {
	hint = "User-channel builds are now named by their release tag. If tln 0.0.4 or older wrote this id, install the build again with tln roc install <channel> and set the pin again."
	rows = [
		("an old id", Channel.unknown_pin_text("reify-nightly-2026-11-30-dcc7c46"), Ok({ message: "unknown compiler channel for reify-nightly-2026-11-30-dcc7c46: no channel table has the tag-prefix reify-nightly-. Add it: tln roc channel add <name> <URL> --tag-prefix reify-nightly-", hint })),
		("a tag", Channel.unknown_pin_text(tag), Ok({ message: "unknown compiler channel for nightly-reify-2026-11-30-dcc7c46: no channel table has the tag-prefix nightly-reify-. Add it: tln roc channel add <name> <URL> --tag-prefix nightly-reify-", hint })),
		("a nightly id", Channel.unknown_pin_text("nightly-2026-10-09-258ab27"), Err(NotChannelText)),
		("a release", Channel.unknown_pin_text("0.1.0"), Err(NotChannelText)),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
}

# R-CH17 (2), R-GC14, R-NI7, Q715 (2): `tln cache clean` with old dirs. A dry run shows them. In a terminal it asks (one prompt with the other dirs). `--yes` or TALON_AUTO_INSTALL=yes removes them.
# With no terminal (also `--json`) and no yes: Talon keeps them, with a line for each and a note (TW24).
expect {
	act = |dry_run, yes, terminal| Clean.old_action({ dry_run, yes, terminal })
	rows = [
		("dry run", act(Bool.True, Bool.False, Bool.True), Show),
		("dry run, yes", act(Bool.True, Bool.True, Bool.False), Show),
		("a terminal", act(Bool.False, Bool.False, Bool.True), Ask),
		("a terminal, yes", act(Bool.False, Bool.True, Bool.True), Remove),
		("no terminal, yes", act(Bool.False, Bool.True, Bool.False), Remove),
		("no terminal, no yes", act(Bool.False, Bool.False, Bool.False), Keep),
	]
	bad = rows.keep_if(|(_, got, want)| got != want).map(|(label, got, want)| (label, want, got))
	dbg bad
	bad == []
		and Clean.kept_line({ path: "$HOME/.cache/roc/toolchains/mine-2026-11-01-1234567", size: "40 B" })
			== "kept $HOME/.cache/roc/toolchains/mine-2026-11-01-1234567 (40 B, an old compiler dir of tln 0.0.4 or older)"
		and Clean.kept_note({ count: 2, size: "1.1 KB" })
			== "note: kept 2 old compiler dirs of tln 0.0.4 or older (1.1 KB): there is no terminal to ask. Remove them with tln cache clean --yes"
}
