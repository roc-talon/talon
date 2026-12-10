import Args
import Channel
import Compiler
import Fail
import JsonDoc
import Locked
import Pin

## The pure decisions of `tln roc use` (slice 026b; split from `Manage` in slice 036b3). `RocUse` has the command code. Texts and `data` fields are a proposal (R-OUT2, TW24).
ManageUse :: [].{

	## R-CS1, R-U1 (slice 026b): the operand of `roc use`: one text, as typed (a full id, a prefix, `@latest`, a step `@-1`). The checks, in this order. Each failure has kind `Usage` (exit 2, R-EC2: a bad ref). The texts are a proposal (TW24).
	##
	## | # | Case | Message |
	## | --- | --- | --- |
	## | 1 | No operand | `tln roc use needs one compiler: a full id, a prefix, @latest or a step like @-1` |
	## | 2 | 2 operands or more | `tln roc use takes one compiler, got <n>` |
	## | 3 | The text starts with `git-`, `link-` or `copy-` (R-U1, R-R4, R-LK3) | `tln roc use does not take <text>: a git, link or copy build cannot be a pin. Use ROC_TOOLCHAIN or tln roc default for it.` |
	##
	## `--no-check` is not read here: `Args.parse` stops it for `roc use` with exit 2 (R-U4, R-EC2). The other flags that `roc use` has are `--file` and `--allow-downloads`.
	read_use : Args -> Try(Str, Fail)
	read_use = |args| match args.operands {
		[] => Err(Fail.new(Usage, "tln roc use needs one compiler: a full id, a prefix, @latest or a step like @-1"))
		[one] => if (is_local_build(one)) Err(use_refused(one)) else Pin.twin_refusal(one, Use).map_ok(|_| one)
		many => Err(Fail.new(Usage, "tln roc use takes one compiler, got ${many.len().to_str()}"))
	}

	## R-U1 (slice 026b): the check of the id that the operand named (an installed prefix or the list gave a full id). A pin is a nightly or a release (`Pin.is_id`). Any other id (`git-*`, `link-*`, `copy-*`, `debug-<sha>`) is the failure of row 3 of `read_use`.
	use_pinnable : Str -> Try({}, Fail)
	use_pinnable = |id| if (Pin.is_id(id) or Channel.user_parts(id).is_ok()) Ok({}) else Err(use_refused(id))

	## R-CS1, R-U3, R-RP1, R-WS13, R-RP3, R-BL1 (slice 026b): what `roc use` does for each member file, in the order of `members`. `id` is the new compiler. `pin` is the `roc:` entry of the member. `fallback` is the compiler of a member that has no pin
	## (`ROC_TOOLCHAIN`, else the compiler that Resolution 13 selects: R-BL1).
	##
	## | Field | Holds |
	## | --- | --- |
	## | `baseline` | The compiler of the baseline check (R-BL1): the pin of the member, else `fallback` |
	## | `previous` | The pin of the member (`Err(NoPin)` for none) |
	## | `op` | `Ok(Pin(id))`: the edit of the header (`Locked.edit` sets the entry, or adds `roc: "<id>"` as the last entry: R-RP3). `Err(Same)`: the pin is `id` already (`Pin.same_id`, the other tag form of a nightly counts: R-H1, no rewrite). |
	##
	## A member with no pin when `fallback` is `Err(NoCompiler)` is the failure `Compiler.failure(NoCompiler)` (exit 18, R-SO14). The members may have different pins (R-WS4: `roc use` is the fix for it), so the baselines can differ.
	## Slice 305 (Design Q712 (A)): the tag of a header-pinnable channel is a user id too. `header` true (the build goes in the header, R-CH6) gives `Pin(id)` as for a nightly.
	use_plan : { id : Str, members : List({ file : Str, pin : Try(Str, [NoPin]) }), fallback : Try(Str, [NoCompiler]), header ?: Bool } -> Try(List(ManageUse.UseRow), Fail)
	use_plan = |facts| facts.members.map_try(
		|member| {
			baseline = match member.pin {
				Ok(pin) => pin
				Err(NoPin) => facts.fallback.map_err(|NoCompiler| Compiler.failure(NoCompiler))?
			}
			same = match member.pin {
				Ok(pin) => Pin.same_id(pin, facts.id)
				Err(NoPin) => Bool.False
			}
			# Slice 243 (R-CH14): the pin of a user-channel build is in `talon.toml`. The header entry goes (`Unpin`); a member with no entry has no header edit.
			op = if Channel.user_parts(facts.id).is_ok() and !(facts.?header ?? Bool.False) {
				match member.pin {
					Ok(_) => Ok(Unpin)
					Err(NoPin) => Err(Same)
				}
			} else if same {
				Err(Same)
			} else {
				Ok(Pin(facts.id))
			}
			Ok({ file: member.file, baseline, previous: member.pin, op })
		},
	)

	## One row of `use_plan`.
	UseRow : { file : Str, baseline : Str, previous : Try(Str, [NoPin]), op : Try(Locked.Op, [Same]) }

	## R-U6, R-OUT2 (slice 026b, a proposal): the note when `ROC_TOOLCHAIN` is set. A tln command has no compiler argument (rank 1 is for the proxy), so `ROC_TOOLCHAIN` is the one source that has a higher priority than the new pin (Resolution 13). The text, with no `note: ` prefix and no line end:
	## `ROC_TOOLCHAIN is <toolchain>. It has a higher priority than the new pin <id>, so it still selects the compiler. The pin is used when ROC_TOOLCHAIN is not set.`
	use_note : { toolchain : Str, id : Str } -> Str
	use_note = |facts| "ROC_TOOLCHAIN is ${facts.toolchain}. It has a higher priority than the new pin ${facts.id}, so it still selects the compiler. The pin is used when ROC_TOOLCHAIN is not set."

	## R-CS1, R-OUT2 (slice 026b, a proposal): the lines of `roc use` after the ladder, on stdout. `files` are the members that the command wrote, in the order of the write. `previous` is the old `roc:` entry of the member. Each element is one line with its `\n`:
	##
	## | Line | When |
	## | --- | --- |
	## | `<file>` | for each file |
	## | `  ~ roc: <old> -> <id>` | the member had a pin |
	## | `  + roc: <id>` | the member had no pin |
	## | `the roc pin is now <id>` | last, once |
	## | `the roc pin is already <id> in every member. Nothing was written.` | the only line, when `files` is empty (question Q7, review of slice 026b: no member needs a change) |
	##
	use_report : { id : Str, files : List({ file : Str, previous : Try(Str, [NoPin]) }) } -> List(Str)
	use_report = |facts| if facts.files.is_empty() {
		["the roc pin is already ${facts.id} in every member. Nothing was written.\n"]
	} else {
		lines = facts.files.map(
			|f| match f.previous {
				Ok(old) => ["${f.file}\n", "  ~ roc: ${old} -> ${facts.id}\n"]
				Err(NoPin) => ["${f.file}\n", "  + roc: ${facts.id}\n"]
			},
		)
		lines.join().append("the roc pin is now ${facts.id}\n")
	}

	## Slice 243 (R-CH14, TW24): the lines of `roc use` when the root `talon.toml` was written (a user-channel build, or the way back to a nightly over a user pin). `toml` is the file with `old` (the old text of `[toolchain] roc`), `added` and `removed` (the channel table that was added or removed, `Err(None)` for none).
	## `files` are the member files that were written, with their old header pin. Each element is one line with its `\n`:
	##
	## | Line | When |
	## | --- | --- |
	## | `<talon.toml>` | first |
	## | `  + [toolchain] roc: =<id>` or `  ~ [toolchain] roc: <old> -> =<id>` | `user` (a user-channel build is the pin) |
	## | `  - [toolchain] roc: <old>` | not `user`, and the file had the key (slice 301: a header pin of a user channel is not `user`; `id` is then its tag text) |
	## | `  - [channels.<name>]`, `  + [channels.<name>]` | `removed`, then `added` |
	## | `<file>` and `  - roc: <old>` | each member of `files` with a user pin; `  + roc: <id>` or `  ~ roc: <old> -> <id>` for a nightly |
	## | `the roc pin is now =<id> (in talon.toml)` or `the roc pin is now <id>` | last |
	use_toml_report : { id : Str, user : Bool, toml : { file : Str, old : Try(Str, [NoPin]), added : Try(Str, [None]), removed : Try(Str, [None]) }, files : List({ file : Str, previous : Try(Str, [NoPin]) }) } -> List(Str)
	use_toml_report = |facts| {
		# Slice 301 (R-CH14, Design Q708): with no old key (a header pin of a user channel moves), no `[toolchain] roc` line.
		pin = if facts.user {
			match facts.toml.old {
				Ok(old) => ["  ~ [toolchain] roc: ${old} -> =${facts.id}\n"]
				Err(NoPin) => ["  + [toolchain] roc: =${facts.id}\n"]
			}
		} else {
			match facts.toml.old {
				Ok(old) => ["  - [toolchain] roc: ${old}\n"]
				Err(NoPin) => []
			}
		}
		gone = match facts.toml.removed {
			Ok(name) => ["  - [channels.${name}]\n"]
			Err(None) => []
		}
		new = match facts.toml.added {
			Ok(name) => ["  + [channels.${name}]\n"]
			Err(None) => []
		}
		members = facts.files.map(
			|f| if facts.user {
				match f.previous {
					Ok(old) => ["${f.file}\n", "  - roc: ${old}\n"]
					Err(NoPin) => ["${f.file}\n"]
				}
			} else {
				match f.previous {
					Ok(old) => ["${f.file}\n", "  ~ roc: ${old} -> ${facts.id}\n"]
					Err(NoPin) => ["${f.file}\n", "  + roc: ${facts.id}\n"]
				}
			},
		)
		last = if (facts.user) "the roc pin is now =${facts.id} (in talon.toml)\n" else "the roc pin is now ${facts.id}\n"
		[["${facts.toml.file}\n"], pin, gone, new].join().concat(members.join()).append(last)
	}

	## Slice 299 (R-PD19, TW24 proposal): `lines` (of `use_report` or `use_toml_report`) with the line `<file>: added the header app [main!] {}` (`Locked.header_line`) before the line
	## `<file>` of each file of `headers`, the member files that got the header.
	with_header_lines : List(Str), List(Str) -> List(Str)
	with_header_lines = |lines, headers| lines.join_map(
		|line| match headers.find_first(|file| line == "${file}\n") {
			Ok(file) => ["${Locked.header_line(file)}\n", line]
			Err(_) => [line]
		},
	)

	## R-J3, R-J4, R-OUT4 (slice 026b, a proposal): the `data` of `roc use --json`, the keys in this order: `id` (the new pin), `files` (an array of `{ "path", "previous" }`, `previous` is the old pin as text or `null`), `probes` (the number of `roc` runs), `downloads` (the compilers that this run downloaded),
	## `check` (`"passed"`), `build` (`"passed"`, or `null` when no member is an app), `notes` (an array of texts).
	use_data : { id : Str, files : List({ file : Str, previous : Try(Str, [NoPin]) }), probes : U64, downloads : U64, built : Bool, notes : List(Str) } -> JsonDoc
	use_data = |facts| data_of(facts, Err(None))

	## Slice 299 (R-PD19, R-J3, Design Q707): `use_data` with the key `header_added` (true or false, the name is a TW24 proposal) after `files`. `added` is true when a member
	## got the header `app [main!] {}`. `roc use` and `upgrade roc` use it.
	use_data_header : { id : Str, files : List({ file : Str, previous : Try(Str, [NoPin]) }), probes : U64, downloads : U64, built : Bool, notes : List(Str) }, Bool -> JsonDoc
	use_data_header = |facts, added| data_of(facts, Ok(added))
}

# R-U1: the operand names a git, link or copy build.
is_local_build : Str -> Bool
is_local_build = |text| text.starts_with("git-") or text.starts_with("link-") or text.starts_with("copy-")

use_refused : Str -> Fail
use_refused = |ref| Fail.new(Usage, "tln roc use does not take ${ref}: a git, link or copy build cannot be a pin. Use ROC_TOOLCHAIN or tln roc default for it.")

text_of : Try(Str, [None]) -> JsonDoc
text_of = |id| match id {
	Ok(text) => JsonDoc.Text(text)
	Err(None) => JsonDoc.Null
}

# The `data` of `roc use`. `header` is the value of `header_added`, `Err(None)` for no such key (slice 299).
data_of : { id : Str, files : List({ file : Str, previous : Try(Str, [NoPin]) }), probes : U64, downloads : U64, built : Bool, notes : List(Str) }, Try(Bool, [None]) -> JsonDoc
data_of = |facts, header| JsonDoc.Obj(
	[
		("id", JsonDoc.Text(facts.id)),
		("files", JsonDoc.Arr(facts.files.map(|f| JsonDoc.Obj([("path", JsonDoc.Text(f.file)), ("previous", text_of(f.previous.map_err(|NoPin| None)))])))),
	].concat(
		match header {
			Ok(added) => [("header_added", JsonDoc.Flag(added))]
			Err(None) => []
		},
	).concat([
		("probes", JsonDoc.Num(facts.probes.to_i64_wrap())),
		("downloads", JsonDoc.Num(facts.downloads.to_i64_wrap())),
		("check", JsonDoc.Text("passed")),
		("build", if (facts.built) JsonDoc.Text("passed") else JsonDoc.Null),
		("notes", JsonDoc.Arr(facts.notes.map(|n| JsonDoc.Text(n)))),
	]),
)
