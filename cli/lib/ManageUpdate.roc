import Args
import Channel
import Fail
import JsonDoc
import Pin
import PinOrder
import Toolchain

## The pure texts of `tln roc update` (slice 036b3: split from `Manage`). `Manage.update_move` stays in `Manage`, because it uses `Manage.kind_of`. Texts and `data` fields are a proposal (R-OUT2, TW24).
ManageUpdate :: [].{

	## R-CM15, R-CM19 (slice 026): `roc update` takes no operand. 1 or more is a failure of kind `Usage` (exit 2): `tln roc update takes no operand, got <n>`. The text names the long form, also for `up`.
	read_update : Args -> Try({}, Fail)
	read_update = |args| match args.operands {
		[] => Ok({})
		many => Err(Fail.new(Usage, "tln roc update takes no operand, got ${many.len().to_str()}"))
	}

	## Slice 243 (R-CH15, R-CM15, R-CM19, R-CH3): the operand of `roc update`: none, or one channel name. The word `nightly` is a name. A text that R-CH3 refuses is a failure of kind `Usage` (exit 2) with the text of `tln roc channel add`: `<text> is not a channel name. A name is a-z, 0-9 and -, starts with a letter, has 2 to 24 characters and does not end with -.` (a reserved word has its own text there: `<text> is a reserved channel name`).
	## 2 or more operands: `tln roc update takes at most one channel name, got <n>`. Whether the table exists is not decided here.
	update_name : Args -> Try(Try(Str, [NoName]), Fail)
	update_name = |args| match args.operands {
		[] => Ok(Err(NoName))
		# Slice 269c1 (RQ4 (a)): the line word `stable` is a name of `roc update` too.
		[one] => if one == "nightly" or one == "stable" {
			Ok(Ok(one))
		} else {
			match Channel.name_check(one) {
				Ok({}) => Ok(Ok(one))
				Err(BadName) => Err(Fail.new(Usage, not_a_name(one)))
				# A build id (`nightly-2026-10-14-38a3029`) is no name at all, so it has the text of a bad name.
				Err(Reserved) => if (Channel.parse_id(one).is_ok()) Err(Fail.new(Usage, not_a_name(one))) else Err(Fail.new(Usage, "${one} is a reserved channel name"))
			}
		}
		many => Err(Fail.new(Usage, "tln roc update takes at most one channel name, got ${many.len().to_str()}"))
	}

	## Slice 269c1 (R-RU1, R-RU2, Q648, Q269c1-3): `roc update` never moves back and never crosses a line. `id` is the pick (the newest allowed compiler of the line of the default).
	## `Newest(default)`: the default is a nightly or a release, and `id` is not after it (older, the same, or of the other line). Else (no default, a prerelease, a git, link, copy or user build): `Take`.
	line_step : { default : Try(Str, [Unset]), id : Str, times : List({ id : Str, published_at : U64 }) } -> [Take, Newest(Str)]
	line_step = |facts| match facts.default {
		Ok(current) if Pin.line(current) == Nightly or PinOrder.is_release(current) => match Pin.order({ a: facts.id, b: current, times: facts.times }) {
			After => Take
			Before | Same | Apart => Newest(current)
		}
		_ => Take
	}

	## Slice 309 (R-RU2, R-CH8, R-C7): does the list have a build that `min-release-age` hides and that is after `newest`? `now` and `min_age` are in seconds. A build is hidden when `published_at + min_age > now`.
	## A pattern of `min-release-age-exclude` keeps a build visible, and such a build is the newest admitted one itself, so it is not after `newest`.
	hidden_newer : { newest : Str, times : List({ id : Str, published_at : U64 }), now : U64, min_age : U64 } -> Bool
	hidden_newer = |facts| facts.times.any(|row| row.published_at.plus_saturated(facts.min_age) > facts.now and Pin.order({ a: row.id, b: facts.newest, times: facts.times }) == After)

	## Slice 309 (R-CH15): the newest of the ids that the age rule and the switch admit, by `Pin.order`. `Err(None)` for no id.
	newest_of : List(Str), List({ id : Str, published_at : U64 }) -> Try(Str, [None])
	newest_of = |ids, times| ids.fold(
		Err(None),
		|best, id| match best {
			Err(None) => Ok(id)
			Ok(top) => if (Pin.order({ a: id, b: top, times }) == After) Ok(id) else best
		},
	)

	## Slice 309 (R-RU2, R-CH15, R-CH8, TW24 proposal): the line when a young build hides a newer one and the held build (`held`: the default, or a pin) is newer than the newest admitted build `newest`. `min_age` is shown in whole days.
	## `Default`: `<held> is the default and is newer than <newest>, the newest build that is old enough (min-release-age 2d). It stays the default.`
	## `Pin`: `<held> is newer than <newest>, the newest build that is old enough (min-release-age 2d). The pin stays.`
	young_line : { held : Str, newest : Str, min_age : U64, who : [Default, Pin] } -> Str
	young_line = |facts| {
		age = "${(facts.min_age // 86400).to_str()}d"
		match facts.who {
			Default => "${facts.held} is the default and is newer than ${facts.newest}, the newest build that is old enough (min-release-age ${age}). It stays the default.\n"
			Pin => "${facts.held} is newer than ${facts.newest}, the newest build that is old enough (min-release-age ${age}). The pin stays.\n"
		}
	}

	## Slice 309: `Ok(line)` for a pin `held` that is newer than the newest of `allowed` while a hidden build is newer than that one: `young_line` with `Pin`. Else `Err(None)`.
	young_pin : { held : Str, allowed : List(Str), times : List({ id : Str, published_at : U64 }), now : U64, min_age : U64 } -> Try(Str, [None])
	young_pin = |facts| match newest_of(facts.allowed, facts.times) {
		Ok(newest) => if Pin.order({ a: facts.held, b: newest, times: facts.times }) == After and hidden_newer({ newest, times: facts.times, now: facts.now, min_age: facts.min_age }) {
			Ok(young_line({ held: facts.held, newest, min_age: facts.min_age, who: Pin }))
		} else {
			Err(None)
		}
		Err(None) => Err(None)
	}

	## Slice 269c1 (R-RU2, R-CH15 (1), Q648, Q269c1-2, TW24 proposal): the note when `roc update nightly` or `roc update stable` installs `id` of the other line than the default. The default stays.
	## Same line, or a default of no line: `Err(None)`.
	line_note : { default : Str, id : Str } -> Try(Str, [None])
	line_note = |facts| match (Pin.line(facts.default), Pin.line(facts.id)) {
		(Stable, Nightly) => Ok(other_line_note(facts.default, "a release", facts.id))
		(Nightly, Stable) => Ok(other_line_note(facts.default, "a nightly", facts.id))
		_ => Err(None)
	}

	## R-RU1, R-RU2, R-OUT2 (slice 026, a proposal, answer Q1 of the review): the lines of `roc update`. `installed` is true when this run downloaded `id`. `default` is what the command did to the global default:
	## `Set` (no default was set: `update` set it, R-SO15), `Moved(old)`, `Stay(default)` (a local build is the default: R-RU2) or `Same` (the default is `id` already).
	## `compat` is the answer of the compat check of the install (`Toolchain.report`). It is shown only when `installed` is true (no install, no check). Each element is one line with its `\n`. The first line is `installed <id>` or `<id> is the newest`, then the lines of `default`:
	##
	## | `default` | Line or lines after the first line |
	## | --- | --- |
	## | `Set` | `<id> is now the default compiler` |
	## | `Moved(old)` | `the default compiler moved from <old> to <id>` |
	## | `Stay(default)` | `note: the default compiler <default> is a git, link or copy build, so it stays. To change it, run: tln roc default <id>` |
	## | `Same` | none |
	##
	## Slice 243 (R-CH15, Design Q619 U1): `Stay(default)` has 3 texts, by the id `default`. A user-channel build: `note: the default compiler <default> is a build of the channel <name>, so it stays. To change it, run: tln roc default <id>` (`<name>` is the channel of `default`).
	## A nightly or a release (the new `id` is a user build): `note: the default compiler <default> is not a build of the channel <name>, so it stays. To change it, run: tln roc default <id>` (`<name>` is the channel of `id`). `NoDefault` (no default is set, `id` is a user build):
	## `note: no default compiler is set, and <id> is a build of the channel <name>, so it is not made the default. To use it, run: tln roc default <id>`.
	##
	## Slice 277b (Q277-13 (a), M8): `default_id` is the id of the default lines when it is not `id` (the plain id of an installed twin). Left out: `id`.
	update_report : { id : Str, installed : Bool, default : [Set, Moved(Str), Stay(Str), Same, NoDefault], compat : Try(Str, [Unknown, Several(List(Str))]), default_id ?: Str } -> { stdout : List(Str), stderr : List(Str) }
	update_report = |facts| {
		first = if (facts.installed) "installed ${facts.id}\n" else "${facts.id} is the newest\n"
		to = facts.?default_id ?? facts.id
		after = match facts.default {
			Set => ["${to} is now the default compiler\n"]
			Moved(old) => ["the default compiler moved from ${old} to ${to}\n"]
			Stay(kept) => [stay_note(to, kept)]
			NoDefault => ["note: no default compiler is set, and ${to} is a build of the channel ${channel_of(to)}, so it is not made the default. To use it, run: tln roc default ${to}\n"]
			Same => []
		}
		warnings = if (facts.installed) Toolchain.report({ id: facts.id, how: Installed, default: Kept, compat: facts.compat }).stderr else []
		{ stdout: [first].concat(after), stderr: warnings }
	}

	## Slice 262b (R-RU5, Q262-6, stub of the test agent): the project hint of `roc update`. `file` is the project file, `pin` its header `roc:` pin, `other` is true when a source of
	## priority 2, 4 or 5 (ROC_TOOLCHAIN, `[toolchain] roc`, `.roc-version`) selects for the project, `default` is what the command did to the global default, `id` the new compiler.
	## `uses`: `Pin` (a header pin), `New` (no pin, no other source, the default is now `id`), `Other`. `line` is line A or line B with its `note: ` prefix and a line end, or `Err(None)`.
	project_hint : { file : Str, pin : Try(Str, [NoPin]), other : Bool, default : [Set, Moved(Str), Stay(Str), Same, NoDefault], id : Str } -> { uses : [Pin, New, Other], line : Try(Str, [None]) }
	project_hint = |facts| match facts.pin {
		Ok(pin) => {
			line = if pin == facts.id {
				Err(None)
			} else {
				Ok("note: the project ${facts.file} pins ${pin}, so it stays on that compiler. To move it with a check, run: tln upgrade roc\n")
			}
			{ uses: Pin, line }
		}
		Err(NoPin) => if facts.other {
			{ uses: Other, line: Err(None) }
		} else {
			match facts.default {
				Set | Moved(_) | Same => { uses: New, line: Ok("note: the project ${facts.file} has no roc: pin, so it uses ${facts.id} now, with no check. To check it and pin it, run: tln roc use ${facts.id}\n") }
				Stay(_) | NoDefault => { uses: Other, line: Err(None) }
			}
		}
	}

	## R-J3, R-J4, R-OUT4 (slice 026, a proposal): the `data` of `roc update --json`, the keys in this order: `id` (the newest compiler), `path` (its install dir), `installed` (true when this run downloaded it),
	## `previous` (the default before the command as text, or `null`), `changed` (true when `default-roc` was written, also the first default of R-SO15).
	update_data : { id : Str, item : Str, installed : Bool, previous : Try(Str, [Unset]), changed : Bool } -> JsonDoc
	update_data = |facts| JsonDoc.Obj(base_fields(facts))

	## Slice 262b (R-RU5, R-J3, Q262-6, R6): `update_data` and the member `project` after `changed`: `{"file", "pin", "uses"}` (`uses` is `pin`, `new` or `other`), or `null` when there is no project.
	update_data_project : { id : Str, item : Str, installed : Bool, previous : Try(Str, [Unset]), changed : Bool }, Try({ file : Str, pin : Try(Str, [NoPin]), uses : [Pin, New, Other] }, [None]) -> JsonDoc
	update_data_project = |facts, project| {
		doc = match project {
			Ok(p) => JsonDoc.Obj([
				("file", JsonDoc.Text(p.file)),
				("pin", text_of(p.pin.map_err(|NoPin| None))),
				(
					"uses",
					JsonDoc.Text(
						match p.uses {
							Pin => "pin"
							New => "new"
							Other => "other"
						},
					),
				),
			])
			Err(None) => JsonDoc.Null
		}
		JsonDoc.Obj(base_fields(facts).append(("project", doc)))
	}
}

text_of : Try(Str, [None]) -> JsonDoc
text_of = |id| match id {
	Ok(text) => JsonDoc.Text(text)
	Err(None) => JsonDoc.Null
}

# The channel name of a user-channel id (read from the right). Another id gives the empty text.
channel_of : Str -> Str
channel_of = |id| Channel.name_of_id(id, [])

other_line_note : Str, Str, Str -> Str
other_line_note = |kept, kind, id| "note: the default compiler ${kept} is ${kind}, so it stays. To use ${id}, run: tln roc default ${id}\n"

# R-RU2, R-CH15: the note of a default that stays. Slice 269c1 (Q269c1-2): a default of the other line than `id` has the text of `line_note`.
stay_note : Str, Str -> Str
stay_note = |id, kept| if ManageUpdate.line_note({ default: kept, id }).is_ok() {
	ManageUpdate.line_note({ default: kept, id }) ?? ""
} else if Channel.user_parts(kept).is_ok() {
	"note: the default compiler ${kept} is a build of the channel ${channel_of(kept)}, so it stays. To change it, run: tln roc default ${id}\n"
} else if Pin.is_id(kept) {
	"note: the default compiler ${kept} is not a build of the channel ${channel_of(id)}, so it stays. To change it, run: tln roc default ${id}\n"
} else {
	"note: the default compiler ${kept} is a git, link or copy build, so it stays. To change it, run: tln roc default ${id}\n"
}

not_a_name : Str -> Str
not_a_name = |text| "${text} is not a channel name. A name is a-z, 0-9 and -, starts with a letter, has 2 to 24 characters and does not end with -."

base_fields : { id : Str, item : Str, installed : Bool, previous : Try(Str, [Unset]), changed : Bool } -> List((Str, JsonDoc))
base_fields = |facts| [
	("id", JsonDoc.Text(facts.id)),
	("path", JsonDoc.Text(facts.item)),
	("installed", JsonDoc.Flag(facts.installed)),
	("previous", text_of(facts.previous.map_err(|Unset| None))),
	("changed", JsonDoc.Flag(facts.changed)),
]
