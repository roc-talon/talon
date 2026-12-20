import records.Code
import records.Release as WireRelease
import AppName
import ClosureIndex
import Fail
import Ident
import Index
import Text

## Slice 314b (docs/slices/314b-tool-kind.md, Design Q723, rules K7 to K20; CLI R-T10, R-X1): which app `tln tool install owner/repo` and `tln x owner/repo` take, from the kind of each release of the R-AP1 answer.
## One pure decision over the rows (TESTING.md 2.2 part A). The kind of a row is a hint to select with: the flow still reads the header of the bundle (R-T10), so a wrong kind never makes a package run as a tool.
## Slice 314c2a: the rows of `apps` (an app whose file has no prefix) count too (`choose_apps`, `candidates_apps`); `choose` and `candidates` are the same decisions with no such row.
## `tln add --tool`, the `[tools]` step, `tln tool update` and `direct` read the GitHub list, which has no kind: they do not use this module. The tests are `tests/unit/ToolkindTest.roc` (L0) and the L2 cases `registry/k*` and `tool/k*`.
ToolKind :: [].{

	## What the flow does with the rows of the repository. `name` is the operand name (`owner/repo`, or `owner/repo/<shown>`).
	##
	## | Choice | Meaning |
	## | --- | --- |
	## | `Today` | The flow of today: no change to the candidates, no new line. For a typed `owner/repo/<shown>`, for no row, and for rows with no kind (an older or other registry) |
	## | `Bare` | A bare app (the group of `owner/repo`, no file prefix) is in the rows: the candidates are the rows of the bare name only. The bare app always wins |
	## | `Prefixed(full)` | No bare app, and the apps have one prefix: the flow goes on as if the user typed `full` (`owner/repo/<shown>`) and prints `ToolKind.line` first |
	## | `Several(names)` | No bare app, and the apps have 2 or more prefixes: exit code 2 with `ToolKind.several_failure`. `names` are the full names, each once, in byte order |
	## | `NoApp` | The kinds are known and no row is a live app: the failure of today (`ToolInstall.no_candidate`), with no download of a bundle |
	Choice : [Today, Bare, Prefixed(Str), Several(List(Str)), NoApp]

	## K8 to K16. Only a row with the kind `app` that is not yanked and not withdrawn counts as an app (K13, K20). A row with `repo` of another repository, or with a URL that is not a release URL, is not read.
	##
	## | # | Rows | Typed name | Result |
	## | --- | --- | --- | --- |
	## | 1 | any | `owner/repo/<shown>` | `Today` |
	## | 2 | no row | `owner/repo` | `Today` |
	## | 3 | a live bare app | `owner/repo` | `Bare` (also when a row of another kind is not known, and when an app with a prefix is newer) |
	## | 4 | no live bare app, and the kind of one row or more is not known | `owner/repo` | `Today` (Q-K4: the choice is made only from complete facts. This includes every row not known) |
	## | 5 | no live bare app, every kind known, apps with one prefix | `owner/repo` | `Prefixed(<full name of that prefix>)` |
	## | 6 | no live bare app, every kind known, apps with 2 or more prefixes | `owner/repo` | `Several(<full names>)` |
	## | 7 | every kind is known, no live app | `owner/repo` | `NoApp` |
	##
	## The choice is by name and not by version (Q-K5): a version selector does not change it, and the pick reports a version that the chosen name does not have.
	choose : { name : Str, rows : List(WireRelease.Row) } -> ToolKind.Choice
	choose = |facts| ToolKind.choose_apps({ name: facts.name, rows: facts.rows, apps: [] })

	## The candidates after the choice. `list` are the candidates of today (`ClosureIndex.candidates` of the rows that are not yanked). `Bare`: those with no file prefix (K8). `Prefixed(full)`: those of the name `full`, as for a typed `full` (K9). Any other choice: `list` as it is.
	candidates : { choice : ToolKind.Choice, list : List(Index.Candidate), rows : List(WireRelease.Row) } -> List(Index.Candidate)
	candidates = |facts| ToolKind.candidates_apps({ name: "", choice: facts.choice, list: facts.list, rows: facts.rows, apps: [] })

	## Slice 314c2a (N12, N14, docs/slices/314c2-tln.md): `choose` with the rows of the answer member `apps` (derived rows, slice 314c1). `rows` are the `releases`, `apps` the `apps` of the same answer. With `apps: []` the result is `choose` (same rows, same choice).
	## `name` is the operand. An app of `apps` is named by `AppName.row_name`. The order of N14, for `owner/repo`:
	##
	## | # | Rows | Result |
	## | --- | --- | --- |
	## | 1 | a live app row of `rows` with no file prefix (an older registry) | `Bare` |
	## | 2 | no such row, and a live app whose name is `AppName.of_repo(name)` (an `apps` row, or a row of `rows` with that prefix) | `Prefixed(<that name>)` |
	## | 3 | no such app, and a kind that is not known (rule 4 of `choose`) | `Today` |
	## | 4 | the apps have one name | `Prefixed(name)` |
	## | 5 | 2 names or more | `Several(names)` (byte order, each once) |
	## | 6 | the kinds are known and no app is live | `NoApp` |
	##
	## A row of `apps` is an app whatever its `kind` says. Live means not yanked and not withdrawn (K13, K20). A typed `owner/repo/<shown>` is `Today` (K14).
	choose_apps : { name : Str, rows : List(WireRelease.Row), apps : List(WireRelease.Row) } -> ToolKind.Choice
	choose_apps = |facts| match facts.name.split_on("/") {
		[_, _] => {
			read = facts.rows.keep_oks(|row| read_row(facts.name, row)).concat(facts.apps.keep_oks(|row| read_app_row(facts.name, row)))
			live = read.keep_if(|r| r.live)
			names = Text.sorted_unique(live.keep_if(|r| r.kind == Ok(App)).map(|r| r.name))
			derived = AppName.of_repo(facts.name) ?? ""
			if read.is_empty() {
				Today
			} else if names.contains(facts.name) {
				Bare
			} else if names.contains(derived) {
				Prefixed(derived)
			} else if live.any(|r| r.kind.is_err()) {
				Today
			} else {
				match names {
					[] => NoApp
					[full] => Prefixed(full)
					_ => Several(names)
				}
			}
		}
		_ => Today
	}

	## Slice 314c2a (N12): `candidates` with `apps`. `name` is the operand name.
	##
	## | Choice | Result |
	## | --- | --- |
	## | `Prefixed(full)` | The candidates of `rows` of the name `full` (`ClosureIndex.candidates`) and `AppName.app_candidates` of `apps` for `full`, none of them yanked, in the order of `log_index` of the rows. `list` is not read |
	## | `Today`, and `name` has 3 parts (a typed `owner/repo/<shown>`, K14) | `list` and `AppName.app_candidates` of the `apps` that are not yanked, for `name`, in the order of `log_index` |
	## | any other | as `candidates`: `Bare` keeps the candidates of `list` with no file prefix, the others give `list` |
	candidates_apps : { name : Str, choice : ToolKind.Choice, list : List(Index.Candidate), rows : List(WireRelease.Row), apps : List(WireRelease.Row) } -> List(Index.Candidate)
	candidates_apps = |facts| {
		live = |rows| rows.keep_if(|r| !r.yanked)
		with_apps = |list, name| match AppName.app_candidates({ apps: live(facts.apps), name }) {
			[] => list
			found => in_log_order(list.concat(found), facts.rows.concat(facts.apps))
		}
		match facts.choice {
			Bare => facts.list.keep_if(|c| c.ident.prefix.is_empty())
			Prefixed(full) => with_apps(ClosureIndex.candidates({ releases: live(facts.rows), artifacts: [], name: full }), full)
			Today => with_apps(facts.list, facts.name)
			Several(_) | NoApp => facts.list
		}
	}

	## K9 (proposal P2, TW24): the line on stderr before the flow goes on with `full`. `<typed>: the app is <full>`, for example `niclas-ahden/joy: the app is niclas-ahden/joy/joy`.
	line : { typed : Str, full : Str } -> Str
	line = |facts| "${facts.typed}: the app is ${facts.full}"

	## K10 (proposal P3, TW24): the failure for `Several`, kind `Usage` (exit code 2). `<typed> has apps with <n> names: <name>, <name>. Name one of them.` (the text of `Index.only_prefixed` has the same shape).
	several_failure : { typed : Str, names : List(Str) } -> Fail
	several_failure = |facts| Fail.new(Usage, "${facts.typed} has apps with ${facts.names.len().to_str()} names: ${Str.join_with(facts.names, ", ")}. Name one of them.")
}

# One row of `releases` as `choose_apps` reads it. The row is of the repository `name` and has a release URL when `ClosureIndex.candidates` takes it (R-AP49, R-DI5). `withdrawn` is read apart, because a withdrawn row is a row that was there (`NoApp` and not `Today`).
# `name` of the result is the typed name with the shown prefix, or the typed name for a file with no prefix.
Read : { live : Bool, name : Str, kind : Try(Code.Kind, [None]) }

read_row : Str, WireRelease.Row -> Try(Read, [NotRead])
read_row = |name, row| match ClosureIndex.candidates({ releases: [{ ..row, withdrawn: Err(None) }], artifacts: [], name }) {
	[c] => Ok({ live: is_live(row), name: if (c.ident.prefix.is_empty()) name else "${name}/${Ident.shown(c.ident.prefix)}", kind: row.kind })
	_ => Err(NotRead)
}

# One row of `apps`: an app of the derived name of the repository `name`, whatever its `kind` says. A row of another repository or with another group is not read.
read_app_row : Str, WireRelease.Row -> Try(Read, [NotRead])
read_app_row = |name, row| {
	full = AppName.of_repo(name).map_err(|_| NotRead)?
	match AppName.app_candidates({ apps: [{ ..row, withdrawn: Err(None) }], name: full }) {
		[_] => Ok({ live: is_live(row), name: full, kind: Ok(App) })
		_ => Err(NotRead)
	}
}

# K13, K20.
is_live : WireRelease.Row -> Bool
is_live = |row| !row.yanked and row.withdrawn.is_err()

# The candidates in the order of the `log_index` of their rows. A candidate with the same index, or with no row, keeps its place.
in_log_order : List(Index.Candidate), List(WireRelease.Row) -> List(Index.Candidate)
in_log_order = |list, rows| {
	index_of = |c| rows.find_first(|r| r.url == c.url).map_ok(|r| r.log_index) ?? 0
	before = |(i, a), (j, b)| a < b or (a == b and i < j)
	list
		.map_with_index(|c, i| ((index_of(c), i), c))
		.sort_with(|((a, i), _), ((b, j), _)| if (before((i, a), (j, b))) Before else if (before((j, b), (i, a))) After else Same)
		.map(|(_, c)| c)
}
