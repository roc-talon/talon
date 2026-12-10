import Age
import Channel
import Fail
import Pin
import Probe
import TomlKeys
import toml.Toml
import toml.Value

## The `config.toml` of the user (CLI 6.1, R-LY4, R-TF4). Split from `Intent` (slice 031b): the settings, and the read that checks each key.
ConfigToml :: [].{

	## The settings that `config.toml` has (CLI 6.1, R-LY4): `nightly` (R-NS10), `min-release-age` in seconds (R-C7), from slice 022, `default-roc` (R-SO6: rank 6, a full compiler id, `Pin.is_id`), and from slice 028, `gc-age` in seconds (R-GC9: `"<n>d"`, a whole number of days as `min-release-age`; a value of the wrong form is `<path>:<line>: gc-age: must be a number of days, for example "30d"`, exit 19).
	## Slice 091 (R-PT25, R-LY4): `tool_binaries` is `tool-binaries` (CLI 6.1), a boolean. A value that is not a boolean is a failure of kind `Input` (exit 19, R-TF4): `<path>:<line>: tool-binaries: must be true or false` (a proposal, TW24). The key is no unknown key (no warning). The stub reads no value.
	## A `default-roc` that is not a string, or not a full id (a prefix), is a failure of kind `Input` (exit 19, R-TF4, R-SC12): `<path>:<line>: default-roc: must be a full compiler id`. The other keys are known and not read.
	## Slice 206b (R-RG1, R-RG7 row 6): `registry` is the text of the key `registry` and its place `<path>:<line>`, for `IndexQuery.setting`, which checks it. A value that is not a string is `Err(Unset)` here (slice 206f, Design Q546: `remove` and `share *` check it with `IndexQuery.setting`, the commands that read the file for a key of their own; `list`, `cache`, `tool list` and `path` do not read it).
	## Slice 240 (R-CH11): `channels` are the user tables of the file that have all their keys.
	## Slice 294 (CLI 6.1, R-DA12, Design Q699): `progress` is `progress = auto | line | off` (default `auto`). Another value, or a value that is not a string, is a warning `<path>:<line>: progress: must be auto, line or off; auto is used` and works as `auto`, so a value of a newer `tln` does not stop an older one.
	## Slice 277b (Q277-1 (a)): `safe_roc` is `safe-roc`, a boolean: `<path>:<line>: safe-roc: must be true or false` for another type (exit 19, R-TF8 hint).
	Config : { nightly : Try(Bool, [Unset]), min_release_age : Try(U64, [Unset]), min_release_age_exclude : List(Str), default_roc : Try(Str, [Unset]), gc_age : Try(U64, [Unset]), tool_binaries : Try(Bool, [Unset]), safe_roc : Try(Bool, [Unset]), probe : Probe.Keys, registry : Try({ text : Str, at : Str }, [Unset]), log_key : Try({ text : Str, path : Str, line : U64 }, [Unset]), share : Try(Bool, [Unset]), channels : List({ name : Str, source : Str, tag_prefix : Str }), progress : [Auto, Line, Off] }

	## Reads the text of a `config.toml` (R-TF4). A key with a value of the wrong form is a failure of kind `Input` (exit 19): `<path>:<line>: <key>: <why>`.
	## An unknown top-level key is a warning: `<path>:<line>: unknown key <key>`.
	read : { path : Str, text : Str } -> Try({ config : Config, warnings : List(Str) }, Fail)
	read = |facts| read_with(facts, Bool.False)

	## Slice 305 (R-PD12, Design Q712 (J), Q715 (5)): `read` for `tln cache gc`: 2 tables of one tag-prefix with 2 sources are no failure (GC warns and goes on, `Channel.config_clashes`).
	read_gc : { path : Str, text : Str } -> Try({ config : Config, warnings : List(Str) }, Fail)
	read_gc = |facts| read_with(facts, Bool.True)

	## Slice 231 (R-TF8, Design Q607, Q609): the read of `tln tool update talon`. It never fails. A bad value is the warning `<path>:<line>: <key>: <why> (ignored)` and the key is unset. Text that is not TOML is the empty config and the warning `<path>:<line>: not valid TOML (ignored)`.
	## The warnings are in the order of the lines.
	read_lenient : { path : Str, text : Str } -> { config : Config, warnings : List(Str) }
	read_lenient = |facts| match Toml.parse(facts.text) {
		Err(TomlErr(e)) => {
			{ config: empty_config(facts.path, ""), warnings: ["${facts.path}:${e.line.to_str()}: not valid TOML (ignored)"] }
		}
		Ok(doc) => {
			found = scan(facts.path, facts.text, doc)
			ignored = found.issues.map(|n| { ..n, message: "${n.message} (ignored)" })
			{ config: found.config, warnings: shown(facts.path, ignored.concat(found.warnings)) }
		}
	}
}

# The config of a text with no key. `text` is the empty text.
empty_config : Str, Str -> Config
empty_config = |path, text| match Toml.parse(text) {
	Ok(doc) => scan(path, text, doc).config
	Err(_) => crash "empty text must parse"
}

# The notes as warning texts, in the order of the lines.
shown : Str, List(TomlKeys.Note) -> List(Str)
shown = |path, notes| notes.sort_with(|a, b| TomlKeys.compare_lines(a.line, b.line)).map(|w| "${path}:${w.line.to_str()}: ${w.message}")

# The keys of a parsed `config.toml`: the config (a bad key is unset), the issues (bad values) and the warnings.
scan : Str, Str, Toml -> { config : Config, issues : List(TomlKeys.Note), warnings : List(TomlKeys.Note) }
scan = |path, file_text, doc| {
	nightly = config_field(
		doc,
		"nightly",
		|v| match v {
			Value.Boolean(b) => Ok(b)
			_ => Err("must be true or false")
		},
	)
	age = config_field(
		doc,
		"min-release-age",
		|v| match v {
			Value.String(text) => TomlKeys.days_of(text).map_err(|NotDays| "must be a number of days, for example \"2d\"")
			_ => Err("must be a number of days, for example \"2d\"")
		},
	)
	exclude = config_field(doc, "min-release-age-exclude", Age.read_list)
	default_roc = config_field(
		doc,
		"default-roc",
		|v| match v {
			Value.String(text) if is_default_id(text) => Ok(text)
			_ => Err("must be a full compiler id")
		},
	)
	gc_age = config_field(
		doc,
		"gc-age",
		|v| match v {
			Value.String(text) => TomlKeys.days_of(text).map_err(|NotDays| "must be a number of days, for example \"30d\"")
			_ => Err("must be a number of days, for example \"30d\"")
		},
	)
	tool_binaries = config_field(
		doc,
		"tool-binaries",
		|v| match v {
			Value.Boolean(b) => Ok(b)
			_ => Err("must be true or false")
		},
	)
	# Slice 277b (Q277-1 (a), R-LY3, R-LY4): `safe-roc`, a boolean. The read of the setting is `SafeRoc.switch`.
	safe_roc = config_field(
		doc,
		"safe-roc",
		|v| match v {
			Value.Boolean(b) => Ok(b)
			_ => Err("must be true or false")
		},
	)
	progress = progress_of(doc)
	probe = TomlKeys.read_probe(doc, ["probe"], "probe")
	channels = Channel.read(doc, file_text)
	unknown = Toml.table(doc).to_list().keep_if(|(key, _)| !config_keys.contains(key)).map(|(key, _)| { line: TomlKeys.key_line(doc, [key]), message: "unknown key ${key}" })
	{
		config: { nightly: nightly.value, min_release_age: age.value, min_release_age_exclude: exclude.value ?? [], default_roc: default_roc.value, gc_age: gc_age.value, tool_binaries: tool_binaries.value, safe_roc: safe_roc.value, probe: probe.value, registry: registry_of(doc, path), log_key: log_key_of(doc, path), share: share_of(doc), channels: Channel.entries(channels.tables), progress: progress.value },
		issues: nightly.issues.concat(age.issues).concat(exclude.issues).concat(default_roc.issues).concat(gc_age.issues).concat(tool_binaries.issues).concat(safe_roc.issues).concat(probe.issues).concat(channels.issues),
		warnings: unknown.concat(progress.warnings).concat(probe.warnings).concat(channels.warnings),
	}
}

# `read`, with the 2-source faults of the channel tables kept out when `clashes_pass` (slice 305, `read_gc`).
read_with : { path : Str, text : Str }, Bool -> Try({ config : ConfigToml.Config, warnings : List(Str) }, Fail)
read_with = |facts, clashes_pass| match Toml.parse(facts.text) {
	Err(TomlErr(e)) => Err(Fail.new(Input, "${facts.path}:${e.line.to_str()}: not valid TOML"))
	Ok(doc) => {
		found = scan(facts.path, facts.text, doc)
		issues = if (clashes_pass) found.issues.keep_if(|n| !Channel.is_clash(n.message)) else found.issues
		match issues.sort_with(|a, b| TomlKeys.compare_lines(a.line, b.line)) {
			# R-TF8: each failure of a value of a known key has the hint. A reserved channel name is no such value (slice 238).
			[first, ..] => {
				fail = Fail.new(Input, "${facts.path}:${first.line.to_str()}: ${first.message}")
				if (Channel.hintless(first.message)) Err(fail) else Err(Fail.with_hint(fail))
			}
			[] => Ok({ config: found.config, warnings: shown(facts.path, found.warnings) })
		}
	}
}

# R-SO6, D6: a nightly, a release, or `git-`, `link-`, `copy-` with a name. Slice 240 (R-CH5): the id of a user-channel build.
is_default_id : Str -> Bool
is_default_id = |text| Pin.is_id(text) or Channel.parse_id(text).is_ok() or ["git-", "link-", "copy-"].any(|prefix| text.starts_with(prefix) and !text.drop_prefix(prefix).is_empty())

# The keys of `config.toml` (CLI 6.1). `probe` is a table.
config_keys : List(Str)
config_keys = ["default-roc", "registry", "nightly", "min-release-age", "min-release-age-exclude", "gc-age", "tool-binaries", "safe-roc", "share", "probe", "channels", "log-key", "progress"]

# A top-level key of `config.toml`, or the reason that it is wrong.
config_field : Toml, Str, (Value -> Try(a, Str)) -> { value : Try(a, [Unset]), issues : List(TomlKeys.Note) }
config_field = |doc, key, parse| match Toml.get(doc, [key]) {
	Err(NotFound) => { value: Err(Unset), issues: [] }
	Ok(found) => match parse(found) {
		Ok(parsed) => { value: Ok(parsed), issues: [] }
		Err(why) => { value: Err(Unset), issues: [{ line: TomlKeys.key_line(doc, [key]), message: "${key}: ${why}" }] }
	}
}

# Slice 206b: the text of the key `registry` and its place, as `IndexQuery.setting` reads it.
registry_of : Toml, Str -> Try({ text : Str, at : Str }, [Unset])
registry_of = |doc, path| match Toml.get(doc, ["registry"]) {
	Ok(Value.String(text)) => Ok({ text, at: "${path}:${TomlKeys.key_line(doc, ["registry"]).to_str()}" })
	_ => Err(Unset)
}

# Slice 261c (R-LV5, R-LY4): the key `log-key`: the text and its place. A value that is not a string is `Unset` here. `LogKey.choose` checks the text.
log_key_of : Toml, Str -> Try({ text : Str, path : Str, line : U64 }, [Unset])
log_key_of = |doc, path| match Toml.get(doc, ["log-key"]) {
	Ok(Value.String(text)) => Ok({ text, path, line: TomlKeys.key_line(doc, ["log-key"]) })
	_ => Err(Unset)
}

# Slice 206e4 (R-SH1, R-SH2): the key `share` for the share hooks of the commands. A value that is not true or false is `Unset` here (`Share.setting` has the R-TF4 check for `tln share`).
share_of : Toml -> Try(Bool, [Unset])
share_of = |doc| match Toml.get(doc, ["share"]) {
	Ok(Value.Boolean(b)) => Ok(b)
	_ => Err(Unset)
}

# Slice 294 (R-DA12, Design Q699): the key `progress`. A bad value is a warning and `Auto`.
progress_of : Toml -> { value : [Auto, Line, Off], warnings : List(TomlKeys.Note) }
progress_of = |doc| match Toml.get(doc, ["progress"]) {
	Err(NotFound) => { value: Auto, warnings: [] }
	Ok(Value.String("auto")) => { value: Auto, warnings: [] }
	Ok(Value.String("line")) => { value: Line, warnings: [] }
	Ok(Value.String("off")) => { value: Off, warnings: [] }
	Ok(_) => { value: Auto, warnings: [{ line: TomlKeys.key_line(doc, ["progress"]), message: "progress: must be auto, line or off; auto is used" }] }
}
