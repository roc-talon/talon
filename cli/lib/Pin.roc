import Channel
import Fail
import PinOrder
import Ranges
import Text

## The `roc:` pin of a header and the compiler range of `talon.toml` (Resolution 1 "The `nightly` switch", Resolution 9 "The `roc:` pin",
## Design 4.4 R-WS4, Design 7 R-PH8). In P0 the nightly is always held (R-RP2): no command moves an existing pin (R-RP1), and
## `upgrade` is P1. This module only decides what the pin is, if it is allowed, and where Talon writes it.
##
## A compiler id is a nightly tag `nightly-<year>-<month>-<day>-<sha>` (for example `nightly-2026-10-09-258ab27`), or a release version
## (`0.1.0`). The order of two nightlies is the date, then the text of the tag (R-NS1: P0 has no `published_at` of compilers).
## A release has no date in P0 (no compiler release exists), so a `AtLeast(<nightly>)` bound admits no release (question Q9).
Pin :: [].{

	## The `[toolchain] roc` of `talon.toml` (R-NS7):
	##
	## | Text | Tag | Admits |
	## | --- | --- | --- |
	## | `*` | `Any` | each nightly and each release |
	## | `>=<id>` | `AtLeast(id)` | each nightly at or after the nightly `id` |
	## | `=<id>` | `Exactly(id)` | that id only |
	## | A semver range (`0.1.*`, `^1`) | `Semver(text)` | releases only (never a nightly) |
	Req : [Any, AtLeast(Str), Exactly(Str), Semver(Str)]

	## R-NS7, R-TF4. A `>=` or `=` text that is not a compiler id, and a text that is not a range, is `Err(BadReq)`.
	## `>=nightly-2026-10-09-258ab27` is `AtLeast("nightly-2026-10-09-258ab27")`. `0.1.*` is `Semver("0.1.*")`.
	parse_req : Str -> Try(Req, [BadReq])
	parse_req = |text| {
		bound = |op| text.drop_prefix(op)
		if text == "*" {
			Ok(Any)
		} else if text.starts_with(">=") and is_compiler_id(bound(">=")) {
			Ok(AtLeast(bound(">=")))
		} else if text.starts_with("=") and !text.starts_with("=<") and is_compiler_id(bound("=")) {
			Ok(Exactly(bound("=")))
		} else if text.starts_with(">=") and Channel.user_parts(bound(">=")).is_ok() {
			# Slice 241 (R-CH7): the id of a user-channel build, read from the right (R-CH5).
			Ok(AtLeast(bound(">=")))
		} else if text.starts_with("=") and Channel.user_parts(bound("=")).is_ok() {
			Ok(Exactly(bound("=")))
		} else {
			match Ranges.check(text) {
				Ok({}) => Ok(Semver(text))
				Err(BadRange) => Err(BadReq)
			}
		}
	}

	## R-SC12, Q650 D3 (slice 269a4, B9): is the text a full compiler id that can be named: a nightly tag, a release `X.Y.Z` or a prerelease `X.Y.Z-<pre>`? A prefix (`nightly-2026-10`) and a build part (`0.1.0+x`) are not.
	is_id : Str -> Bool
	is_id = |text| Pin.is_nightly(text) or PinOrder.is_stable(text)

	## Slice 269a2 (Q648, R-CH5, R-CH7): the channel of an id: `Nightly` (both tag forms), `Stable` (`X.Y.Z`, `X.Y.Z-<pre>`), `User(name)` (a build of a user channel), else `Other`.
	line : Str -> [Nightly, Stable, User(Str), NightlySafe, StableSafe, Other]
	line = PinOrder.line

	## Slice 269c2 (Q648, B6, B7, B9): are 2 ids in one line? The nightlies (both tag forms and the `-safe` twins), the release line (releases and prereleases), or the builds of one user channel. An id of no line (`git-`, `link-`, `copy-`, any other text) is in no line, also with itself.
	same_line : Str, Str -> Bool
	same_line = |a, b| {
		key = line_key(a)
		!key.starts_with("other:") and key == line_key(b)
	}

	## Slice 269c2 (RQ7 (a), B7): do the pin texts have ids of both lines (a nightly and a release or prerelease)?
	two_lines : List(Str) -> Bool
	two_lines = |texts| {
		lines = texts.map(line_key)
		lines.contains("nightly") and lines.contains("stable")
	}

	## Slice 277a (A1, R-IK9, Q277a-1 (b)): the `-safe` twin id of a plain nightly id. Any other text: `Err(NoTwin)`.
	twin_of : Str -> Try(Str, [NoTwin])
	twin_of = PinOrder.twin_of

	## Slice 277a (A1, Q277-15 (a)): the plain nightly id of a twin id. Any other text: `Err(NotTwin)`.
	plain_of : Str -> Try(Str, [NotTwin])
	plain_of = PinOrder.plain_of

	## Slice 277a (A11, F4): a text that a user can type as a full compiler id: `is_id`, or a twin id. A twin is a name, never a pin (`is_id` is false for it).
	is_name : Str -> Bool
	is_name = |text| Pin.is_id(text) or Pin.plain_of(text).is_ok()

	## Q650 D3, RQ22 (slice 269a2): can Talon select the id by itself (a range, `*`, the newest installed)? A nightly, or a release inside the limits of the registry id. Not a prerelease, not a version over the limits, not a build.
	selectable : Str -> Bool
	selectable = |id| Pin.is_nightly(id) or (PinOrder.is_release(id) and !PinOrder.over_limit(id))

	## Is the id a nightly tag (`nightly-` and 3 parts, the form of Design 2)? A release is not.
	is_nightly : Str -> Bool
	is_nightly = PinOrder.is_nightly

	## R-CH9: does the id count as a nightly for the `nightly` switch (R-NS3)? A nightly tag, or the id of a user-channel build (R-CH5).
	counts_as_nightly : Str -> Bool
	counts_as_nightly = |id| Pin.is_nightly(id) or Channel.parse_id(id).is_ok()

	## Slice 269b3 (B10, Q647, Q650 D3, R-DL2, R-PX4): can a source give the compiler `id` for a download? A nightly tag, a user-channel build, a release `X.Y.Z` or a prerelease `X.Y.Z-<pre>` (source `roc-lang/roc`).
	## A git, link or copy build, a prefix and any other text have no source.
	has_source : Str -> Bool
	has_source = |id| Pin.counts_as_nightly(id) or PinOrder.is_stable(id) or Pin.plain_of(id).is_ok()

	## Slice 277a (Q277-7, Q277-8, Q277-17 (a)): the refusal of an operand that names a twin where only a plain id fits (`Default`: `tln roc default`, `Use`: `tln roc use`), and of a release twin text `X.Y.Z-safe` (any verb: no such build).
	## Kind `Usage` (exit 2). Any other text is `Ok({})`. The texts are a proposal (TW24).
	twin_refusal : Str, [Install, Default, Remove, Use] -> Try({}, Fail)
	twin_refusal = |text, verb| match Pin.plain_of(text) {
		Ok(plain) => match verb {
			Default => Err(Fail.new(Usage, "${text} is a -safe build, and default-roc names a plain compiler. Run: tln roc default ${plain}, and set safe-roc = true in config.toml."))
			Use => Err(Fail.new(Usage, "${text} is a -safe build, and a header pin cannot name it. Run: tln roc use ${plain}, and set safe-roc = true in config.toml."))
			Install | Remove => Ok({})
		}
		Err(NotTwin) => if text.ends_with("-safe") and PinOrder.is_release(text.drop_suffix("-safe")) {
			Err(Fail.new(Usage, "${text} is not a compiler id: a release has no -safe build. Use ${text.drop_suffix("-safe")}, or a -safe nightly."))
		} else {
			Ok({})
		}
	}

	## R-NS5, R-NS7, R-RP2, R-NS1: does the range admit the compiler id? `Any` admits all. `Exactly(a)` admits the nightly `a` in either tag form (R-CV1: the date and the sha are equal) and no other
	## id (slice 022, G1 of slice 020: `nightly-2026-July-23-abc1234` and `nightly-2026-07-23-abc1234` are one nightly). `AtLeast(a)` admits a nightly that `Pin.order` puts at or after `a`
	## (`times`: the `published_at` that the caller knows, see `Pin.order`; with no time the same date is ordered by the tag text, `a` itself included). `Semver(range)` admits a
	## release that the range admits, and no nightly.
	##
	## `times` has the `published_at` of each id that the caller knows (the `.talon.json` of an installed compiler, or the list of compilers). `[]` is allowed.
	admits : { req : Req, id : Str, times : List({ id : Str, published_at : U64 }) } -> Bool
	admits = |facts| match facts.req {
		# Slice 241 (R-CH7, Design Q612 item 3): `*`, a semver range and `>=<nightly>` never admit a user build. `=<user id>` and `>=<user id>` are over that channel only.
		# Slice 269a2 (Q650 D3, RQ22): `*`, `>=` and a semver range never admit a prerelease or a version over the limits. `=` names it.
		Any => Channel.user_parts(facts.id).is_err() and Pin.plain_of(facts.id).is_err() and !PinOrder.is_prerelease(facts.id) and !PinOrder.over_limit(facts.id)
		Exactly(a) => Pin.same_id(a, facts.id)
		AtLeast(a) => if (Channel.user_parts(a).is_ok()) Channel.user_at_least(a, facts.id, facts.times) else PinOrder.at_least(a, facts.id, facts.times)
		Semver(range) => !Pin.is_nightly(facts.id) and Channel.user_parts(facts.id).is_err() and !PinOrder.over_limit(facts.id) and Ranges.admits({ ranges: [range], version: facts.id })
	}

	## Slice 269a2 (Q648, B3, B4, R-CH7, replaces the R-NS1 order of slice 022): the order of 2 compiler ids. The lines have no order between them:
	##
	## | Pair | Order |
	## | --- | --- |
	## | The same id (`same_id`: both tag forms of a nightly) | `Same` |
	## | 2 nightlies | The date of the tag, then `published_at` in `times` when both are known and differ, then the tag text (R-NS1) |
	## | 2 releases `X.Y.Z` | The version. A date in `times` changes nothing |
	## | 2 builds of one user channel | `Channel.user_order` |
	## | Any other pair: 2 lines or channels, a prerelease, an id of no line | `Apart` |
	order : { a : Str, b : Str, times : List({ id : Str, published_at : U64 }) } -> [Before, Same, After, Apart]
	order = |facts| PinOrder.order_of(facts.a, facts.b, facts.times)

	## `order` for a caller whose rule across the 2 lines is not decided yet (RQ1, RQ2, RQ7 of slice 269a): across a nightly and a release, the date order of R-NS1 of slice 022. Any other pair with no order is `Same`.
	sort_order : { a : Str, b : Str, times : List({ id : Str, published_at : U64 }) } -> [Before, Same, After]
	sort_order = |facts| PinOrder.sort_order(facts.a, facts.b, facts.times)

	## RQ1, RQ2 (slice 269a2, the user, 2026-12-02): the newest of `ids` (the candidates that the caller allows) when nothing names a line.
	## The line of `held` first (when it has an id in the list), then the releases, then the nightlies, then the user builds. In a line: the newest by `order`.
	newest : { ids : List(Str), held : Try(Str, [None]), times : List({ id : Str, published_at : U64 }) } -> Try(Str, [None])
	newest = |facts| {
		of_line = |want| facts.ids.keep_if(|id| PinOrder.line(id) == want)
		last = |ids| match ids {
			[first, .. as rest] => Ok(rest.fold(first, |best, id| if (PinOrder.order_of(id, best, facts.times) == After) id else best))
			[] => Err(None)
		}
		users = facts.ids.keep_if(|id| Channel.user_parts(id).is_ok())
		held = match facts.held {
			Ok(id) => last(of_line(PinOrder.line(id)))
			Err(None) => Err(None)
		}
		first_ok([held, last(of_line(Stable)), last(of_line(Nightly)), last(users)])
	}

	## R-CV1 (slice 022): are the 2 ids one compiler? Equal texts, or two nightlies with the same date and the same sha (the two tag forms: `nightly-2026-July-23-abc1234` and `nightly-2026-07-23-abc1234`).
	same_id : Str, Str -> Bool
	same_id = PinOrder.same_id

	## R-NS8 to R-NS11 (slice 022): the value of the `nightly` switch and where it comes from. The first source that is set wins: the environment (`TALON_NIGHTLY`), `talon.toml`, `config.toml`, else on (`Default`).
	## `ResolveBase.settings_of` and `tln roc install` both use it.
	switch : { env : Try(Bool, [Unset]), toml : Try(Bool, [Unset]), config : Try(Bool, [Unset]) } -> { nightly : Bool, source : Source }
	switch = |facts| match (facts.env, facts.toml, facts.config) {
		(Ok(on), _, _) => { nightly: on, source: Env }
		(_, Ok(on), _) => { nightly: on, source: Toml }
		(_, _, Ok(on)) => { nightly: on, source: Config }
		_ => { nightly: Bool.True, source: Default }
	}

	## The decision for the `roc:` entries of the members (Design 4.4 R-WS4, Resolution 9 R-RP1 to R-RP3, Design 4.2 R-H6, Design 7 R-PH8).
	##
	## Input:
	##
	## | Field | Holds |
	## | --- | --- |
	## | `members` | One row for each member file, in order: its `roc:` entry text (`Err(NoPin)` when it has none), and `changes`: the command writes the header of this member for another change |
	## | `compiler` | The id of the selected compiler: in P0 the `roc` on `PATH` (R-PH8), when its id is a nightly or a release. `Err(NoCompiler)` for no compiler, or a local build id (`debug-<sha>`: R-SO11, never written). |
	## | `compiler_from` | Slice 022: the rank that selected `compiler` (`Compiler.select`): `Range` (4), `VersionFile` (5), `Default` (6) or `Path` (7). It is the `held_from` of the last table row. |
	## | `toolchain` | `ROC_TOOLCHAIN` (rank 2, R-SO2), a full compiler id that `Compiler.toolchain_of` checked. `Err(Unset)` when it is not set (slice 013) |
	## | `role` | `Lock`: the command holds and writes the nightly (`install`, `add`, `update`, `remove`). `Verify`: `tln verify`, it writes nothing (R-SO21). (slice 013) |
	## | `req` | `[toolchain] roc` of the workspace root or the project `talon.toml` |
	## | `nightly` | The `nightly` switch (R-NS8 to R-NS11), after the priority of its sources |
	## | `no_check` | `--no-check` (R-LF3, R-H6) |
	##
	## Result:
	##
	## | Case | Result |
	## | --- | --- |
	## | The members that have a pin have 2 or more different texts | Failure, kind `Usage` (exit 2, R-WS4, R-EC2): `members have different roc pins: <file> <pin>, <file> <pin>. Run tln roc use <id> or tln upgrade roc.` The members that have a pin, in the order of `members`, each with its pin. |
	## | One pin text in the workspace | `held` is that text (R-SP1: the nightly is held at the pin). The members that have no pin get it (R-WS4, last sentence) |
	## | No pin in any member | `held` is `compiler` (R-SP1: the selected compiler) |
	## | A pin that `req` does not admit, or a nightly pin with `nightly` false (R-NS5) | `outside` is `Ok(pin)`. The command decides what that means: `install` and `update` stop with exit 10 (R-RP2, `Pin.outside_failure`), `--frozen` reports it (R-LF1, R-SO17). Else `Err(None)`. |
	## | A member that has no pin, `changes` is true, `no_check` is false, and `held` is `Ok(id)` | `writes` has `{ file, id }` (R-RP3: the held value is written after the check passes. `Pin.decide` runs before the check, so the command writes only when the check passes.) |
	## | A member that has no pin, and `held` is a local build (`git-<name>`, `link-<name>`, `copy-<name>`: not a nightly, not a release) | No write, never (R-R4, R-LK3, R-SO11, R-H6: Talon never writes a local build as a pin). `held` stays the local build. |
	## | A member that has no pin, with `no_check` true (R-H6) | No write: Talon writes none if there was none |
	## | A member that has no pin, `changes` false | No write: a missing pin alone is not a change (R-RP3) |
	## | A member that has a pin | No write, never (R-RP1, R-RP2: P0 holds the nightly) |
	##
	## Slice 013 (R-SO19 to R-SO21, G-pin-gate section 3): `held` and `held_from` for each case, and the `note`:
	##
	## | Pin of the members | `toolchain` | `role` | `held` | `held_from` | `note` |
	## | --- | --- | --- | --- | --- | --- |
	## | `P` | not set, or `P` | `Lock` or `Verify` | `P` | `Pin` | `Err(None)` |
	## | `P` | `T`, not `P` | `Lock` | `P` (R-SO20: the pin stays, the probes run on it) | `Pin` | `Ok(<text>)`, see `toolchain_note` |
	## | `P` | `T`, not `P` | `Verify` | `T` (R-SO21: `verify` writes nothing, so it probes on rank 2) | `Env` | `Err(None)` |
	## | none | `T` | `Lock` or `Verify` | `T` (R-SO19: rank 2 selects the held nightly. R-SO22: no `roc` on `PATH` is needed) | `Env` | `Err(None)` |
	## | none | not set | `Lock` or `Verify` | `compiler` | `compiler_from` (slice 022: `Range`, `VersionFile`, `Default` or `Path`) | `Err(None)` |
	##
	## `outside` is the same in all rows: R-SO21 says that the pin of the header is checked also in `Verify` (R-RP2). `writes` is made from `held` (R-RP3).
	##
	## `writes` has the order of `members`.
	## `held_from` says which rank gave `held`: `Pin` needs no `gate` (G5), the other tags do (`ResolveBase.check_pin`).
	Decision : {
		held : Try(Str, [NoCompiler]),
		held_from : [Pin, Env, Range, VersionFile, Default, Path],
		note : Try(Str, [None]),
		writes : List({ file : Str, id : Str }),
		outside : Try(Str, [None]),
	}

	## Where the value of the `nightly` switch comes from (R-NS8 to R-NS10): the environment, `[toolchain] nightly` of `talon.toml`, `nightly` of `config.toml`, or the default (on).
	Source : [Env, Toml, Config, Default]

	decide : {
		members : List({ file : Str, pin : Try(Str, [NoPin]), changes : Bool }),
		compiler : Try(Str, [NoCompiler]),
		compiler_from : [Range, VersionFile, Default, Path],
		toolchain : Try(Str, [Unset]),
		role : [Lock, Verify],
		req : Try(Req, [Unset]),
		nightly : Bool,
		no_check : Bool,
	} -> Try(Decision, Fail)
	decide = |facts| {
		pins = facts.members.keep_oks(|m| m.pin.map_ok(|text| { file: m.file, text }))
		texts = Text.sorted_unique(pins.map(|p| p.text))
		if Pin.two_lines(texts) {
			# Slice 269c2 (RQ7 (a), B7, Q648): pins of 2 lines are a conflict that only a name settles: kind `NoTuple` (exit 10), the fix is `tln roc use <id>` only.
			Err(Fail.new(NoTuple, "members have roc pins of 2 lines: ${Str.join_with(pins.map(|p| "${p.file} ${p.text}"), ", ")}. Run tln roc use <id>."))
		} else if texts.len() >= 2 {
			Err(Fail.new(Usage, "members have different roc pins: ${Str.join_with(pins.map(|p| "${p.file} ${p.text}"), ", ")}. Run tln roc use <id> or tln upgrade roc."))
		} else {
			pin = match texts {
				[one] => Ok(one)
				_ => Err(NoPin)
			}
			choice = held_choice(pin, { compiler: facts.compiler, compiler_from: facts.compiler_from, toolchain: facts.toolchain, role: facts.role })
			can_write = !facts.no_check
			writes = match choice.held {
				Ok(id) if can_write and is_compiler_id(id) => facts.members.keep_if(|m| m.pin == Err(NoPin) and m.changes).map(|m| { file: m.file, id })
				_ => []
			}
			Ok({ held: choice.held, held_from: choice.held_from, note: choice.note, writes, outside: outside_pin(texts, { req: facts.req, nightly: facts.nightly }) })
		}
	}

	## R-RP2 (a nightly that the header holds is outside `[toolchain] roc`): the failure of `install`, `add`, `update` and `remove`. Kind `NoTuple`
	## (exit 10): `the roc pin <pin> is outside [toolchain] roc (<req text>). Run tln upgrade roc or tln roc use <id>.` With the switch off, the
	## text names the switch and its source (R-NS2): `the roc pin <pin> is a nightly, and nightly is false (set by <source text>). Run tln upgrade roc or tln roc use <id>.`
	## `req_text` is the text of `[toolchain] roc` (`Err(Unset)`: none). Texts are a proposal (TW24).
	outside_failure : { pin : Str, req_text : Try(Str, [Unset]), nightly : Bool, source : Source } -> Fail

	##
	## Slice 269c2 (Q269c2-3, Q269c2-5, the lead rulings): `tln upgrade roc` stays in the line of the pin, so it is named only where it is the fix. A pin of another line than a `>=` bound, or a nightly pin against a semver range (releases only, R-NS7):
	## `the roc pin <pin> is in another line than [toolchain] roc (<req text>). Run tln roc use <id>.` The switch off in `config.toml` or by `TALON_NIGHTLY` (`upgrade roc` keeps the pin there): the follow is `Run tln roc use <id>.`
	outside_failure = |facts| {
		follow = "Run tln upgrade roc or tln roc use <id>."
		if !facts.nightly and Pin.is_nightly(facts.pin) {
			switch_follow = match facts.source {
				Config | Env => "Run tln roc use <id>."
				Toml | Default => follow
			}
			Fail.new(NoTuple, "the roc pin ${facts.pin} is a nightly, and nightly is false (set by ${Pin.source_text(facts.source)}). ${switch_follow}")
		} else {
			match facts.req_text {
				Ok(text) if other_line(facts.pin, text) => Fail.new(NoTuple, "the roc pin ${facts.pin} is in another line than [toolchain] roc (${text}). Run tln roc use <id>.")
				Ok(text) => Fail.new(NoTuple, "the roc pin ${facts.pin} is outside [toolchain] roc (${text}). ${follow}")
				Err(Unset) => Fail.new(NoTuple, "the roc pin ${facts.pin} is outside [toolchain] roc. ${follow}")
			}
		}
	}

	## R-SO20: the one note of a `Lock` command that holds the header pin `pin` while `ROC_TOOLCHAIN` names `toolchain`. It names both ids and the way to change the pin. The text is a proposal (TW24).
	## Slice 026 (gap G2 of slice 024b, R-U1, R-R4, R-LK3): `tln roc use` refuses a `git-*`, `link-*` or `copy-*` id, so the note has 2 forms. The form depends on `toolchain` (`Pin.is_id`):
	##
	## | `toolchain` | Text |
	## | --- | --- |
	## | A nightly or a release | `ROC_TOOLCHAIN is <toolchain>, but the header pin is <pin>. This command keeps the pin. To change the pin, run tln roc use <toolchain>.` |
	## | `git-*`, `link-*`, `copy-*` | `ROC_TOOLCHAIN is <toolchain>, but the header pin is <pin>. This command keeps the pin. A git, link or copy build cannot be a pin, so tln roc use does not take it. Use ROC_TOOLCHAIN or tln roc default for it.` |
	toolchain_note : { pin : Str, toolchain : Str } -> Str
	toolchain_note = |facts| {
		start = "ROC_TOOLCHAIN is ${facts.toolchain}, but the header pin is ${facts.pin}. This command keeps the pin."
		if local_build(facts.toolchain) {
			"${start} A git, link or copy build cannot be a pin, so tln roc use does not take it. Use ROC_TOOLCHAIN or tln roc default for it."
		} else {
			"${start} To change the pin, run tln roc use ${facts.toolchain}."
		}
	}

	## R-U5, R-NS5, R-NS7 (slice 026b): the stop of `tln roc use` for the new compiler `id` (the full id that the operand named). `req` is `[toolchain] roc` of the root `talon.toml`, `req_text` is its text, `nightly` is the switch and `source` is where it comes from. `times` is as for `Pin.admits`. The checks, in this order.
	## `tln roc use` never edits `talon.toml`. Kind `NoTuple` (exit 10, as R-NS2, R-SO19 and `Pin.outside_failure`: review of slice 026b). The texts name the switch or the range, as `outside_failure` does (a proposal, TW24):
	##
	## | Case | Text |
	## | --- | --- |
	## | `id` is a nightly, and `nightly` is false | `tln roc use <id>: it is a nightly, and nightly is false (set by <source text>). Use a release, or change the nightly switch. tln roc use does not change talon.toml.` |
	## | `req` is set and does not admit `id` | `tln roc use <id>: it is outside [toolchain] roc (<req text>). Use a compiler in the range, or change [toolchain] roc. tln roc use does not change talon.toml.` |
	## | Else | `Ok({})` |
	use_gate : { id : Str, req : Try(Req, [Unset]), req_text : Try(Str, [Unset]), nightly : Bool, source : Source, times : List({ id : Str, published_at : U64 }) } -> Try({}, Fail)
	use_gate = |facts| {
		keep = "tln roc use does not change talon.toml."
		if Pin.counts_as_nightly(facts.id) and !facts.nightly {
			Err(Fail.new(NoTuple, "tln roc use ${facts.id}: it is a nightly, and nightly is false (set by ${Pin.source_text(facts.source)}). Use a release, or change the nightly switch. ${keep}"))
		} else {
			# Slice 243 (R-CH14, Design Q619 C1): an existing `=<user id>` or `>=<user id>` pin is replaced by `roc use`, so it never stops (a user build, or a nightly on the way back).
			replaced = match facts.req {
				Ok(Exactly(a)) => Channel.user_parts(a).is_ok()
				Ok(AtLeast(a)) => Channel.user_parts(a).is_ok()
				_ => Bool.False
			}
			match (facts.req, facts.req_text) {
				(Ok(req), Ok(text)) if !replaced and !Pin.admits({ req, id: facts.id, times: facts.times }) => match Channel.user_parts(facts.id) {
					Ok(parts) => Err(Fail.new(NoTuple, "talon.toml has [toolchain] roc = \"${text}\", which does not take the user build ${facts.id}. Only an =<id> or >=<id> pin of channel ${Channel.loose_name(parts.prefix)} does. Change [toolchain] roc first."))
					Err(_) => Err(Fail.new(NoTuple, "tln roc use ${facts.id}: it is outside [toolchain] roc (${text}). Use a compiler in the range, or change [toolchain] roc. ${keep}"))
				}
				_ => Ok({})
			}
		}
	}

	## The name of a source of the switch, for the messages.
	source_text : Source -> Str
	source_text = |source| match source {
		Env => "TALON_NIGHTLY"
		Toml => "[toolchain] nightly in talon.toml"
		Config => "nightly in config.toml"
		Default => "the default"
	}

	## R-SO13, R-NS2, R-NS3, R-PH7: the check of the selected compiler (the `roc` on `PATH`) when no member has a pin (`Decision.held_from` is `Path`).
	## P0 cannot select another compiler. The switch is checked first (R-NS2: with the switch off the domain of nightlies is empty).
	##
	## | Case | Result |
	## | --- | --- |
	## | `compiler` is a nightly, and `nightly` is false | Failure, kind `NoTuple` (exit 10): `the roc on PATH, <id>, is a nightly, and nightly is false (set by <source text>). Use a compiler release (tln roc list), or change the nightly switch.` |
	## | `req` does not admit `compiler` | Failure, kind `Consent` (exit 13, R-PH7): `the roc on PATH, <id>, is outside [toolchain] roc (<req text>). This version of tln runs only the roc on PATH, so it cannot select another compiler.` |
	## | Else | `Ok({})` |
	##
	## Slice 013 (R-SO19, R-SO13, G-pin-gate W4): `held_from` is the rank that selected `compiler`. `Path` gives the rows above. `Env` (no pin, `ROC_TOOLCHAIN` selected it) is exit 10 (kind `NoTuple`) for both a range that does not
	## admit it and a nightly with the switch off. The switch is checked first, as for `Path`. The texts name the rank (a proposal, TW24):
	##
	## | Case with `Env` | Text |
	## | --- | --- |
	## | The switch is off and `compiler` is a nightly | `the compiler <id> from ROC_TOOLCHAIN is a nightly, and nightly is false (set by <source text>). Change ROC_TOOLCHAIN or the nightly switch.` |
	## | `req` does not admit `compiler` | `the compiler <id> from ROC_TOOLCHAIN is outside [toolchain] roc (<req text>). Change ROC_TOOLCHAIN or [toolchain] roc.` |
	##
	## Slice 022 (R-SO19, R-NS2, R-NS6): the same 2 rows, exit 10 and the same text form for `VersionFile` and `Default`. The rank names and the fix are:
	##
	## | `held_from` | `from <rank>` | Fix, with the switch | Fix, with the range |
	## | --- | --- | --- | --- |
	## | `VersionFile` | `from .roc-version` | `Change .roc-version or the nightly switch.` | `Change .roc-version or [toolchain] roc.` |
	## | `Default` | `from the global default` | `Change the default (tln roc default) or the nightly switch.` | `Change the default (tln roc default) or [toolchain] roc.` |
	##
	## `Range` is always `Ok({})`: rank 4 chooses inside the range and the switch (`Compiler.select`), so it cannot fail them.
	##
	## A compiler that is not a nightly and not a release (`Pin.is_id` is false: `git-<sha8>`, `link-<name>`, `copy-<name>`, a local build) is never checked, for each `held_from` (R-NS6, R-SO19: Talon never writes it as a pin): `Ok({})`.
	##
	## The caller does not call `gate` when a header has a pin (G5: R-RP2 checks the pin, and `Compiler.require` checks the pin compiler at the first probe), and not for `Verify` with `Env` (R-NS4).
	gate : { compiler : Str, held_from : [Env, Range, VersionFile, Default, Path], req : Try(Req, [Unset]), req_text : Try(Str, [Unset]), nightly : Bool, source : Source } -> Try({}, Fail)
	gate = |facts| {
		switch_off = Pin.is_nightly(facts.compiler) and !facts.nightly
		source = Pin.source_text(facts.source)
		outside = match (facts.req, facts.req_text) {
			(Ok(req), Ok(text)) if !Pin.admits({ req, id: facts.compiler, times: [] }) => Ok(text)
			_ => Err(None)
		}
		if !Pin.is_id(facts.compiler) or facts.held_from == Range {
			Ok({})
		} else if facts.held_from == Path {
			match (switch_off, outside) {
				(Bool.True, _) => Err(Fail.new(NoTuple, "the roc on PATH, ${facts.compiler}, is a nightly, and nightly is false (set by ${source}). Use a compiler release (tln roc list), or change the nightly switch."))
				(_, Ok(text)) => Err(Fail.new(Consent, "the roc on PATH, ${facts.compiler}, is outside [toolchain] roc (${text}). This version of tln runs only the roc on PATH, so it cannot select another compiler."))
				_ => Ok({})
			}
		} else {
			words = rank_words(facts.held_from)
			head = "the compiler ${facts.compiler} from ${words.from}"
			match (switch_off, outside) {
				(Bool.True, _) => Err(Fail.new(NoTuple, "${head} is a nightly, and nightly is false (set by ${source}). Change ${words.fix} or the nightly switch."))
				(_, Ok(text)) => Err(Fail.new(NoTuple, "${head} is outside [toolchain] roc (${text}). Change ${words.fix} or [toolchain] roc."))
				_ => Ok({})
			}
		}
	}
}

# R-SO19: how the gate texts name a rank, and what the user changes.
rank_words : [Env, Range, VersionFile, Default, Path] -> { from : Str, fix : Str }
rank_words = |rank| match rank {
	VersionFile => { from: ".roc-version", fix: ".roc-version" }
	Default => { from: "the global default", fix: "the default (tln roc default)" }
	_ => { from: "ROC_TOOLCHAIN", fix: "ROC_TOOLCHAIN" }
}

# R-SO19 to R-SO21: the held value, the rank that gave it, and the note (the table of `Pin.decide`).
held_choice : Try(Str, [NoPin]), { compiler : Try(Str, [NoCompiler]), compiler_from : [Range, VersionFile, Default, Path], toolchain : Try(Str, [Unset]), role : [Lock, Verify] } -> { held : Try(Str, [NoCompiler]), held_from : [Pin, Env, Range, VersionFile, Default, Path], note : Try(Str, [None]) }
held_choice = |pin, facts| match (pin, facts.toolchain) {
	(Ok(p), Ok(t)) if t != p => match facts.role {
		Lock => { held: Ok(p), held_from: Pin, note: Ok(Pin.toolchain_note({ pin: p, toolchain: t })) }
		Verify => { held: Ok(t), held_from: Env, note: Err(None) }
	}
	(Ok(p), _) => { held: Ok(p), held_from: Pin, note: Err(None) }
	(Err(NoPin), Ok(t)) => { held: Ok(t), held_from: Env, note: Err(None) }
	(Err(NoPin), Err(Unset)) => {
		from = match facts.compiler_from {
			Range => Range
			VersionFile => VersionFile
			Default => Default
			Path => Path
		}
		{ held: facts.compiler, held_from: from, note: Err(None) }
	}
}

# Slice 269c2 (RQ7 (a), Q648): the line of a pin text for the check of 2 lines. A twin is in the line of its plain id; a prerelease is in the release line (`Pin.line` is `Stable`).
line_key : Str -> Str
line_key = |text| match Pin.line(text) {
	Nightly | NightlySafe => "nightly"
	Stable | StableSafe => "stable"
	User(name) => "user:${name}"
	Other => "other:${text}"
}

# Slice 269c2 (Q269c2-5 (a), RQ2 (c), R-NS7): is the pin in the other line than the range? A `>=` bound of the other line (nightly against release), or a semver range (releases only) with a nightly pin.
other_line : Str, Str -> Bool
other_line = |pin, req_text| match Pin.parse_req(req_text) {
	Ok(AtLeast(bound)) => {
		a = line_key(pin)
		b = line_key(bound)
		(a == "nightly" and b == "stable") or (a == "stable" and b == "nightly")
	}
	Ok(Semver(_)) => line_key(pin) == "nightly"
	_ => Bool.False
}

# A git, link or copy build: its id has one of these prefixes (`Manage.kind_of`).
local_build : Str -> Bool
local_build = |id| id.starts_with("git-") or id.starts_with("link-") or id.starts_with("copy-")

# A nightly tag, or a release version `X.Y.Z`.
is_compiler_id : Str -> Bool
is_compiler_id = |text| Pin.is_nightly(text) or PinOrder.is_release(text)

# R-NS5, R-NS7: the pin of the workspace (the one text, when the members agree) against the range and the switch.
outside_pin : List(Str), { req : Try(Pin.Req, [Unset]), nightly : Bool } -> Try(Str, [None])
outside_pin = |texts, facts| match texts {
	[pin] => {
		out_of_range = match facts.req {
			Ok(req) => !Pin.admits({ req, id: pin, times: [] })
			Err(Unset) => Bool.False
		}
		if (out_of_range or (Pin.is_nightly(pin) and !facts.nightly)) Ok(pin) else Err(None)
	}
	_ => Err(None)
}

# The first `Ok` of the list, else `Err(None)`.
first_ok : List(Try(Str, [None])) -> Try(Str, [None])
first_ok = |tries| tries.keep_oks(|t| t).first().map_err(|_| None)
