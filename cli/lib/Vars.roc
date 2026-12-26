import Fail
import Ident
import Index
import Intent
import Locked
import Lookup
import Ranges
import Text

## The variables of one resolve (Resolution 1, R-VA1 to R-VA6, Design 4.3 R-I2 to R-I9, Design 4.4 R-WS1 to R-WS10) and the scope of a command
## (Resolution 9, R-SP1 to R-SP14). All functions are pure. The command code (`Resolve.run!`) reads the files and gives the members.
##
## One variable for each group (R-ID2, Design 4.1): the URL form and the series. A member entry belongs to the variable of its group,
## whatever its alias (R-WS1). Two series of one package are 2 variables (R-WS10). A platform group is a variable like a package group (R-WS9).
## The nightly is not a variable in P0: it is held (`Pin`). A package that is not in a header is not a variable (R-I6, MVS).
Vars :: [].{

	## A member of the project: a workspace member, or the project file of a standalone project (one member). `toml` is the nearest `talon.toml`
	## (`Project.toml`, R-PD6) with its text read (`Intent.read`), or `NoToml`.
	Member : { file : Str, locked : Locked, toml : Try({ path : Str, intent : Intent }, [NoToml]) }

	## One variable. `uses` are the member entries of the group (`alias`, `url`, `version` as in the header, in the order of the members).
	## `ranges` are the constraints of R-C1 and R-WS2: for each use, the range of the key of its alias in `[dependencies]` or `[overrides]` of the
	## `talon.toml` of its member (R-I3, R-WS7: this range limits the variable of all members), else the implied range of its version (R-I4).
	## A range text that an earlier row has is not repeated. `from` is `<path>:<line>` for a `talon.toml` key, `implied by <file>` for an implied
	## range, and `selector` for the range of `update X@sel`. `host` is `Index.host_kind` of the first use (R-DI11).
	## Slice 043 (R-PA4): `patched` is true when a use is an entry (not the platform) whose alias is a key of the `[patch]` table of the nearest `talon.toml` of its member (`Intent.patches`, as `Patched.entries` reads it). `scope` holds such a variable.
	Var : {
		group : { form : Str, series : Str },
		name : Try(Str, [NoName]),
		is_platform : Bool,
		host : [Indexed, Fixed(Str)],
		patched : Bool,
		uses : List({ file : Str, alias : Str, url : Str, version : Str }),
		ranges : List({ range : Str, from : Str }),
	}

	## A key of `talon.toml` that no member under that file has as an alias (Design 4.3 row "no, yes", R-I5, R-WS6). `table` is where the key is.
	## `name` is `Ok(full name)` when the value names `owner/repo` or `host/path`, else `Err(Short(text))` with the name that was typed, or the key. `range` is the range
	## of the value (`^1` for `"^1"` and for `"roc-lang/http@^1"`). `from` is `<path>:<line>`. `members` are the member files under the file whose nearest
	## `talon.toml` it is. `stale` is `Ok(alias)` when a header of these members has an entry with the same full name whose version the range admits: the key is
	## the group under another alias (R-I8, R-I9). `Err(None)` for a short name.
	## Slice 347 (Design R-I8, Q748): `group` is the group that CLI R-AD35 step 5 chose from the R-AP1 answer, with the note of R-DI6 (with a registry only, `PickFlow.prepare!`).
	## `forms_note` is the note of R-DI6 that the command prints for the key (`PickIndex.want_checked`).
	Want : {
		key : Str,
		table : [Dependencies, Overrides],
		name : Try(Str, [Short(Str)]),
		range : Str,
		from : Str,
		members : List(Str),
		stale : Try(Str, [None]),
		group ?: { form : Str, note : Try(Str, [None]) },
		forms_note ?: Str,
	}

	## The variables in the order of `priority` (R-VA6), and the wants in the order of the files and keys.
	##
	## Order of the variables: first the packages, then the platform groups, each in the order of the first use (members in order, header order); then the
	## `priority` names (aliases, `Intent.resolution.priority`) go to the front in their order. A name that matches no variable is ignored. `roc` is ignored
	## (the nightly is held in P0). R-VA6.
	##
	## No failure for R-WS6 (slice 017, slice 009 G2): `build` gives the wants of 2 or more members as it gives the others. Only `tln install` stops for them: `check_keys` (a pure check of the wants), called by the install path.
	## `update`, `upgrade` and `verify` ignore the key (R-I5).
	build : { members : List(Member), priority : Try(List(Str), [Unset]) } -> Try({ vars : List(Var), wants : List(Want) }, Fail)
	build = |facts| {
		uses = uses_of(facts.members)
		groups = ordered_groups(uses)
		vars = groups.map(|group| variable_of(facts.members, uses.keep_if(|u| u.group == group), group))
		Ok({ vars: with_priority(vars, facts.priority), wants: wants_of(facts.members) })
	}

	## R-WS6 (slice 017): the failure (kind `Usage`, exit 2) of the first want that no header has, with 2 or more members under its `talon.toml`, unless `stale` is `Ok` (then it is no failure): `<from>: the key '<key>' is in no header, and <n> members are under
	## <dir of the file>: <file>, <file>. Run tln add --file <member file> <name> for one of them.` `<dir of the file>` is the dir of the path in `from` (the text before the last `:`). `<name>` is the full name or the key. Text: the text of the old `build` failure (no change).
	## `Ok({})` for no such want. The command `install` (also `add`, question Q1 of slice 017) calls it with the `wants` of `build`; `update` and `verify` do not.
	check_keys : List(Want) -> Try({}, Fail)
	check_keys = |wants| match wants.find_first(|w| w.members.len() >= 2 and w.stale == Err(None)) {
		Ok(want) => {
			dir = match want.from.split_last(":") {
				Ok({ before, .. }) => Text.dir_of(before)
				Err(_) => ""
			}
			Err(Fail.new(Usage, "${want.from}: the key '${want.key}' is in no header, and ${want.members.len().to_str()} members are under ${dir}: ${Str.join_with(want.members, ", ")}. Run tln add --file <member file> ${want.name ?? want.key} for one of them."))
		}
		Err(_) => Ok({})
	}

	## Slice 351 (CLI R-AD39, Design Q752, R-I9, R-WS6): the wants of a command with new names (`tln add`, `tln install <names>`). `fresh` are the new names of the command, each with its key
	## (the alias of the new entry) and its range. `current` is the member file of the command. Only a want of `current` that is not stale (`stale` is `Err(None)`) is checked; the others stay.
	##
	## | # | The want | Result |
	## | --- | --- | --- |
	## | 1 | Its key is the key of a new name, and it names the same package (the full name with no ASCII letter case, R-ID2) or has no full name | It goes out: it is that new name |
	## | 2 | Its key is the key of a new name, and it names another package | Failure, kind `Usage`: `<from>: the key '<key>' names <name of the key>, not <new name>. Use --as <alias>.` |
	## | 3 | Another key that names the package of a new name, and the 2 ranges can be in one series (`same_series`, R-SC15) | Failure, kind `Usage`: `<from>: the key '<key>' already names <name of the key>, and a header has one entry for each group. Use --as <key>, or take the key out.` |
	## | 4 | Any other want | It stays, in its order |
	##
	## The texts are the TW24 proposals of slice 351.
	wants_of_add : List(Want), List({ name : Str, key : Str, range : Str }), Str -> Try(List(Want), Fail)
	wants_of_add = |wants, fresh, current| wants.fold_try(
		[],
		|kept, w| {
			checked = w.members.contains(current) and w.stale == Err(None)
			if !checked {
				Ok(kept.append(w))
			} else {
				match (fresh.find_first(|f| f.key == w.key), w.name) {
					(Ok(f), Ok(full)) if full.caseless_ascii_equals(f.name) => Ok(kept)
					(Ok(f), Ok(full)) => Err(Fail.new(Usage, "${w.from}: the key '${w.key}' names ${full}, not ${f.name}. Use --as <alias>."))
					(Ok(_), Err(Short(_))) => Ok(kept)
					(Err(_), Ok(full)) if fresh.any(|f| full.caseless_ascii_equals(f.name) and same_series(f.range, w.range)) =>
						Err(Fail.new(Usage, "${w.from}: the key '${w.key}' already names ${full}, and a header has one entry for each group. Use --as ${w.key}, or take the key out."))
					(Err(_), _) => Ok(kept.append(w))
				}
			}
		},
	)

	## Slice 352 (CLI R-AD34, Design R-I8, Q753 (2)): the short keys of the wants, for the one `?short=` request, in the order of the wants (each `talon.toml`, `[dependencies]` then `[overrides]`).
	## A want whose `name` is `Err(Short(text))` gives `{ key, short: text, from, range }`: `text` is the key for a value of only a range, else the name in the value. A full name (also a stale one) gives nothing.
	short_keys : List(Want) -> List({ key : Str, short : Str, from : Str, range : Str })
	short_keys = |wants| wants.keep_oks(
		|w| match w.name {
			Err(Short(text)) => Ok({ key: w.key, short: text, from: w.from, range: w.range })
			Ok(_) => Err(NotShort)
		},
	)

	## Slice 352 (CLI R-AD34, Registry R-SN1, Design Q753 (2), (7)): the values of the one `?short=` request: the short names of the command line (`names`), then the short keys (`keys`).
	## A value that is there before (compared with no ASCII letter case, as the match) is not sent again: the first form stays in its place. The length of the result is the count for the limit of 50.
	request_shorts : List(Str), List(Str) -> List(Str)
	request_shorts = |names, keys| names.concat(keys).fold([], |sent, text| if (sent.any(|s| s.caseless_ascii_equals(text))) sent else sent.append(text))

	## Slice 352 (Design R-I8, R-I9, Q753 (1), (6)): each want with a short name that has one match (`matches`: the short name as sent and the full name) gets `name: Ok(<full name>)`.
	## `stale` is then as for a key with that full name (R-I8): the alias of a header entry of the members of the want with that full name whose version the range admits. The range, the table, `from` and `members` stay.
	## A short want with no match, and a want with a full name, stay as they are. The match compares the short names with no ASCII letter case.
	with_matches : List(Member), List(Want), List({ short : Str, name : Str }) -> List(Want)
	with_matches = |members, wants, matches| wants.map(
		|w| match w.name {
			Err(Short(text)) => match matches.find_first(|m| m.short.caseless_ascii_equals(text)) {
				Ok(m) => {
					rows = members.keep_if(|mem| w.members.contains(mem.file)).join_map(|mem| mem.locked.rows)
					{ ..w, name: Ok(m.name), stale: stale_alias(rows, m.name, w.range) }
				}
				Err(_) => w
			}
			Ok(_) => w
		},
	)

	## Slice 352 (CLI R-AD40, Design R-I8, Q753 (1)): the edits of `talon.toml` for the short wants that have one match: the value `<full name>@<range>` (the range as written), in the table of the key.
	## `path` is the file of `from` (the text before the last `:`). A want with no match, and a want with a full name, give no edit.
	full_name_writes : List(Want), List({ short : Str, name : Str }) -> List({ path : Str, table : [Dependencies, Overrides], key : Str, value : Str })
	full_name_writes = |wants, matches| wants.keep_oks(
		|w| match w.name {
			Err(Short(text)) => match matches.find_first(|m| m.short.caseless_ascii_equals(text)) {
				Ok(m) => Ok({ path: path_of(w.from), table: w.table, key: w.key, value: "${m.name}@${w.range}" })
				Err(_) => Err(NoMatch)
			}
			Ok(_) => Err(NoMatch)
		},
	)

	## A variable with its state for one command. `free`: the command may choose its value (R-SP1). `movable`: slice 017, R-SP23: the variable is held only because the user did not name it, so the second search of a held move may move it.
	## It is false for a free variable, for a variable that has a range with `=` (an anchor, R-VA5, also a range of `talon.toml` that the key gives), and for a `Fixed` host (R-DI11). It is true for each other held variable. `any_series`: the domain is the releases of the URL form in any
	## series (`update X@sel`, R-SP5). `note` is a line for the command to print.
	Scoped : { variable : Var, free : Bool, movable : Bool, any_series : Bool, note : Try(Str, [None]) }

	## The free and held variables of a command (R-SP1 to R-SP3, R-SP5, R-SP10, R-SP11, R-SP19 to R-SP21, R-WS8, R-DI11). `names` are the aliases that the user named (the
	## command resolved them with `Lookup.find` first). `selectors` are the ranges of `X@sel` (`Selector.Range` text, `Exact` as `=<v>`, `Latest` as `*`).
	##
	## | Command | Free | Held |
	## | --- | --- | --- |
	## | `Install`, no names | A variable with an entry that is outside the intersection of its ranges (R-SP20). A key that no header has is a want, not a variable. With no `talon.toml` and one member nothing is outside (R-SP21). | All others (R-SP19) |
	## | `Update`, no names | Each variable with a `host` that is `Indexed` (R-SP2) | A `Fixed` host (R-VA5, R-DI11) |
	## | `Update`, names | The named variables (R-SP3) | All others |
	## | `Upgrade`, no names (slice 038) | Each `Indexed` variable that has no anchor (a range with a `=` prefix, R-VA5) (R-SP6, R-UP1) | A `Fixed` host (R-DI11), and an anchor (note `<alias>: anchor, held`, the alias is the first use) |
	## | `Upgrade`, names | The named variables, an anchor too (R-SP7, R-UP1). A named `Fixed` host stays held (R-DI11) | All others, with no note, except the `Fixed` host that was named |
	## | `NightlyOnly` (slice 039: `upgrade roc`, R-SP8, no other name) | None | All. A held variable that is `Indexed` and not an anchor is movable (R-SP23, `movable_of(variable, false)`) with `ranges` `[]`. `any_series` is false and there is no note (the notes of `Upgrade` belong to a run that frees the packages) |
	##
	## `Upgrade` has no range for a free variable (R-UP1: `variable.ranges` is `[]`) and `any_series` is true for it (R-UP3: every series). A held variable that is `Indexed` and not an anchor is movable (R-SP23), and its `ranges` are `[]` too
	## (R-SP23: its ranges, none in `upgrade`). A held anchor keeps its ranges. The note of an unnamed `Fixed` host (`Index.fixed_line`) is given when there are no names, and when the host is named.
	##
	## A named variable with a selector: its `ranges` are the one range of the selector (`from` is `selector`), and `any_series` is true (R-SP5). A named variable
	## with a `Fixed` host is held, with the note `Index.fixed_line(host)` (R-DI11: no command frees it, also when named).
	## The order of the result is the order of `vars`.
	##
	## Failures (kind `Usage`, exit 2): a name that is no alias of a variable: `'<x>' is not in the project` (slice 004, Q7). A name that is the alias of 2 or more
	## variables (R-WS8: members use one alias for 2 groups): `"<x>" matches <n> packages. Use a name from the list.` (the line of the tie of R-SC14: `Lookup.find` prints the list before it, so
	## this line is a backstop).
	##
	## `fixed` are the aliases of variables that are never movable (R-SP23, R-IN10: the platform that `tln init` names with a version). An alias that is no use changes nothing.
	scope : {
		command : [Install, Update, Upgrade, NightlyOnly],
		names : List(Str),
		fixed : List(Str),
		selectors : List({ alias : Str, range : Str }),
		vars : List(Var),
	} -> Try(List(Scoped), Fail)
	scope = |facts| Vars.scope_with({ command: facts.command, names: facts.names, fixed: facts.fixed, selectors: facts.selectors, vars: facts.vars, overridden: [] })

	## Slice 262b (Design Q642, D1): `scope` with `overridden`, the (file, alias) pairs whose key is in `[overrides]` and not in `[dependencies]`. An anchor that comes from an override has no held line (`tln upgrade` does not move an override).
	scope_with : {
		command : [Install, Update, Upgrade, NightlyOnly],
		names : List(Str),
		fixed : List(Str),
		selectors : List({ alias : Str, range : Str }),
		vars : List(Var),
		overridden : List({ file : Str, alias : Str }),
	} -> Try(List(Scoped), Fail)
	scope_with = |facts| {
		named = named_indexes(facts.vars, facts.names)?
		selected = facts.selectors.map_try(|sel| named_indexes(facts.vars, [sel.alias]).map_ok(|idx| (idx, sel.range)))?
		Ok(
			facts.vars.map_with_index(
				|variable, i| {
					fixed = variable.uses.any(|u| facts.fixed.contains(u.alias))
					overridden = variable.uses.any(|u| facts.overridden.contains({ file: u.file, alias: u.alias }))
					scoped_one({ command: facts.command, all: facts.names.is_empty(), is_named: named.contains(i), fixed, overridden }, selected.find_first(|(idx, _)| idx.contains(i)), variable)
				},
			),
		)
	}

	## The names that the picker of `tln update -i` lists (R-SP14, prompt R-NI2): the first alias of each variable that `Update` with no names frees, in the order of `vars`. The nightly
	## is not in the list (R-RP1).
	picker : List(Var) -> List(Str)
	picker = |vars| vars.keep_if(|v| v.host == Indexed).keep_oks(|v| v.uses.first().map_ok(|u| u.alias))
}

Use : { file : Str, alias : Str, url : Str, version : Str, group : { form : Str, series : Str }, is_platform : Bool, name : Try(Str, [NoName]) }

# The release entries of all members, in the order of the members and of each header.
uses_of : List(Vars.Member) -> List(Use)
uses_of = |members| members.join_map(
	|m| m.locked.rows.keep_oks(
		|row| match row.what {
			Release(ident) => Ok({ file: m.file, alias: row.alias, url: row.value, version: ident.version, group: ident.group, is_platform: row.is_platform, name: ident.name })
			_ => Err(NotRelease)
		},
	),
)

# R-VA6: the groups in the order of the first use, the packages first, then the platforms.
ordered_groups : List(Use) -> List({ form : Str, series : Str })
ordered_groups = |uses| {
	firsts = uses.fold([], |found, u| if (found.any(|f| f.group == u.group)) found else found.append(u))
	firsts.keep_if(|u| !u.is_platform).concat(firsts.keep_if(|u| u.is_platform)).map(|u| u.group)
}

variable_of : List(Vars.Member), List(Use), { form : Str, series : Str } -> Vars.Var
variable_of = |members, uses, group| {
	first = match uses {
		[u, ..] => u
		[] => crash "a group has a use"
	}
	{
		group,
		name: first.name,
		is_platform: first.is_platform,
		host: Index.host_kind(first.url),
		patched: uses.any(|u| is_patched(members, u)),
		uses: uses.map(|u| { file: u.file, alias: u.alias, url: u.url, version: u.version }),
		ranges: uses.fold([], |found, u| add_range(found, range_of(members, u))),
	}
}

add_range : List({ range : Str, from : Str }), { range : Str, from : Str } -> List({ range : Str, from : Str })
add_range = |found, r| if (found.any(|f| f.range == r.range)) found else found.append(r)

# R-PA4, R-PA12: a release entry (not the platform) whose alias is a key of the `[patch]` table of the `talon.toml` of its member.
is_patched : List(Vars.Member), Use -> Bool
is_patched = |members, u| match members.find_first(|m| m.file == u.file) {
	Ok({ toml: Ok(t), .. }) => !u.is_platform and t.intent.patches.any(|p| p.key == u.alias)
	_ => Bool.False
}

# R-I3, R-I4: the range of the key of the alias in the `talon.toml` of the member, else the implied range of the version.
range_of : List(Vars.Member), Use -> { range : Str, from : Str }
range_of = |members, u| {
	keyed = match members.find_first(|m| m.file == u.file) {
		Ok({ toml: Ok(t), .. }) => match t.intent.deps.find_first(|d| d.key == u.alias) {
			Ok(d) => Ok({ range: d.range, from: "${t.path}:${d.line.to_str()}" })
			Err(_) => match t.intent.overrides.find_first(|d| d.key == u.alias) {
				Ok(d) => Ok({ range: d.range, from: "${t.path}:${d.line.to_str()}" })
				Err(_) => Err(NoKey)
			}
		}
		_ => Err(NoKey)
	}
	match keyed {
		Ok(r) => r
		Err(NoKey) => { range: Ranges.implied(u.version) ?? "*", from: "implied by ${u.file}" }
	}
}

# R-VA6: the names of `priority` (aliases) go to the front, in their order. A name that matches nothing is ignored.
with_priority : List(Vars.Var), Try(List(Str), [Unset]) -> List(Vars.Var)
with_priority = |vars, priority| match priority {
	Err(Unset) => vars
	Ok(names) => {
		front = names.fold(
			[],
			|picked, name| match vars.find_first(|v| v.uses.any(|u| u.alias == name) and !picked.contains(v)) {
				Ok(v) => picked.append(v)
				Err(_) => picked
			},
		)
		front.concat(vars.keep_if(|v| !front.contains(v)))
	}
}

# R-I5, R-I8: the keys of each `talon.toml` that no member under it has as an alias. R-WS6 is `Vars.check_keys`.
wants_of : List(Vars.Member) -> List(Vars.Want)
wants_of = |members| {
	paths = members.keep_oks(|m| m.toml.map_ok(|t| t.path)).fold([], |found, path| if (found.contains(path)) found else found.append(path))
	paths.join_map(|path| wants_in(members, path))
}

# The wants of one `talon.toml`: the keys of `[dependencies]`, then of `[overrides]`.
wants_in : List(Vars.Member), Str -> List(Vars.Want)
wants_in = |members, path| {
	under = members.keep_if(|m| m.toml.map_ok(|t| t.path) == Ok(path))
	files = under.map(|m| m.file)
	rows = under.join_map(|m| m.locked.rows)
	intent = match under {
		[{ toml: Ok(t), .. }, ..] => Ok(t.intent)
		_ => Err(NoToml)
	}
	keys = match intent {
		Ok(i) => i.deps.map(|d| (Dependencies, d)).concat(i.overrides.map(|d| (Overrides, d)))
		Err(NoToml) => []
	}
	keys
		.keep_if(|(_, d)| !rows.any(|r| r.alias == d.key))
		.map(|(table, d)| want_of(table, d, path, files, rows))
}

want_of : [Dependencies, Overrides], Intent.Dep, Str, List(Str), List(Locked.Row) -> Vars.Want
want_of = |table, d, path, files, rows| {
	name = match d.name {
		Ok(n) => if (n.contains("/")) Ok(n) else Err(Short(n))
		Err(None) => Err(Short(d.key))
	}
	stale = match name {
		Ok(full) => stale_alias(rows, full, d.range)
		Err(_) => Err(None)
	}
	{ key: d.key, table, name, range: d.range, from: "${path}:${d.line.to_str()}", members: files, stale }
}

# R-I8: a header entry with the same full name whose version the range admits.
stale_alias : List(Locked.Row), Str, Str -> Try(Str, [None])
stale_alias = |rows, full, range| match rows.find_first(
	|r| match r.what {
		Release(ident) => ident.name == Ok(full) and Ranges.admits({ ranges: [range], version: ident.version })
		_ => Bool.False
	},
) {
	Ok(r) => Ok(r.alias)
	Err(_) => Err(None)
}

# The indexes of the variables that the names (aliases) mean. A name that means none or 2 or more variables is a usage failure (R-WS8).
named_indexes : List(Vars.Var), List(Str) -> Try(List(U64), Fail)
named_indexes = |vars, names| names.fold_try(
	[],
	|found, name| {
		matches = vars.map_with_index(|v, i| (i, v)).keep_if(|(_, v)| v.uses.any(|u| u.alias == name))
		match matches {
			[] => Err(Fail.new(Usage, "'${name}' is not in the project"))
			[(i, _)] => Ok(found.append(i))
			_ => Err(Fail.new(Usage, "\"${name}\" matches ${matches.len().to_str()} packages. Use a name from the list."))
		}
	},
)

# R-SP1 to R-SP5, R-SP20, R-DI11: the state of one variable for the command.
scoped_one : { command : [Install, Update, Upgrade, NightlyOnly], all : Bool, is_named : Bool, fixed : Bool, overridden : Bool }, Try((List(U64), Str), [NotFound]), Vars.Var -> Vars.Scoped
scoped_one = |run, selector, variable| {
	all = run.all
	is_named = run.is_named
	movable_of = |v, free| !run.fixed and can_move(v, free)
	indexed = variable.host == Indexed
	fixed_note = match variable.host {
		Fixed(host) => Ok(Index.fixed_line(host))
		Indexed => Err(None)
	}
	match run.command {
		Install => {
			free = outside_range(variable)
			{ variable, free, movable: movable_of(variable, free), any_series: Bool.False, note: Err(None) }
		}
		Upgrade => {
			anchor = variable.patched or variable.ranges.any(|r| r.range.starts_with("="))
			free = indexed and (if (all) !anchor else is_named)
			movable = movable_of(variable, free)
			held_anchor = all and anchor and indexed
			first_alias = variable.uses.first().map_ok(|u| u.alias) ?? ""
			note = if (held_anchor and !variable.patched and (run.overridden or outside_range(variable))) fixed_note else if (held_anchor) Ok(if (variable.patched) "${first_alias}: patched, held" else held_line(first_alias, variable)) else if (all or is_named) fixed_note else Err(None)
			{ variable: if (free or movable) { ..variable, ranges: [] } else variable, free, movable, any_series: free, note }
		}
		NightlyOnly => {
			movable = movable_of(variable, Bool.False)
			{ variable: if (movable) { ..variable, ranges: [] } else variable, free: Bool.False, movable, any_series: Bool.False, note: Err(None) }
		}
		Update => {
			free = indexed and (is_named or (all and !variable.patched))
			held_patch = all and variable.patched and indexed
			# Slice 262b (Q262-3, Q262-4): the held line of an anchor that holds the entry at its header value, named or not, with no selector.
			held_pin = (all or is_named) and indexed and !variable.patched and selector.is_err() and variable.ranges.any(|r| r.range.starts_with("=")) and !run.overridden and !outside_range(variable)
			first_alias = variable.uses.first().map_ok(|u| u.alias) ?? ""
			note = if (held_patch) Ok("${first_alias}: patched, held") else if (held_pin) Ok(held_line(first_alias, variable)) else if (all or is_named) fixed_note else Err(None)
			match selector {
				Ok((_, range)) if free => { variable: { ..variable, ranges: [{ range, from: "selector" }] }, free, movable: Bool.False, any_series: Bool.True, note }
				_ => { variable, free, movable: movable_of(variable, free), any_series: Bool.False, note }
			}
		}
	}
}

# R-SP23, R-VA5, R-DI11, R-PA4: a held variable moves, unless it is an anchor (a range with `=`), is patched or has a fixed host. `scoped_one` also holds a variable of `fixed` (R-IN10).
can_move : Vars.Var, Bool -> Bool
can_move = |variable, free| !free and variable.host == Indexed and !variable.patched and !variable.ranges.any(|r| r.range.starts_with("="))

# R-SP20, R-WS3: a use that is outside the intersection of the ranges of its variable.
outside_range : Vars.Var -> Bool
outside_range = |variable| variable.uses.any(|u| !Ranges.admits({ ranges: variable.ranges.map(|r| r.range), version: u.version }))

# Slice 262b (R-UP1, R-UP10, Q262-3, Design Q642): the held line of an anchor.
held_line : Str, Vars.Var -> Str
held_line = |alias, variable| {
	pin = variable.ranges.find_first(|r| r.range.starts_with("=")).map_ok(|r| r.range) ?? ""
	"${alias}: pinned to ${pin}, held (tln upgrade ${alias} moves it)"
}

# The path of a `from` text `<path>:<line>`: the text before the last `:`.
path_of : Str -> Str
path_of = |from| match from.split_last(":") {
	Ok({ before, .. }) => before
	Err(_) => from
}

# Slice 351 (CLI R-AD39 row 3, R-SC15): can 2 ranges give one group? Only when each range names one series (`Lookup.range_series`) and the 2 series differ, they are 2 groups (`^1` and `^2`).
same_series : Str, Str -> Bool
same_series = |a, b| match (Lookup.range_series(a), Lookup.range_series(b)) {
	(Ok(x), Ok(y)) => x == y
	_ => Bool.True
}
