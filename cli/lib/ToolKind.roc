import records.Code
import records.Release as WireRelease
import ClosureIndex
import Fail
import Ident
import Index
import Text

## Slice 314b (docs/slices/314b-tool-kind.md, Design Q723, rules K7 to K20; CLI R-T10, R-X1): which app `tln tool install owner/repo` and `tln x owner/repo` take, from the kind of each release of the R-AP1 answer.
## One pure decision over the rows (TESTING.md 2.2 part A). The kind of a row is a hint to select with: the flow still reads the header of the bundle (R-T10), so a wrong kind never makes a package run as a tool.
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
	choose = |facts| match facts.name.split_on("/") {
		[_, _] => {
			read = facts.rows.keep_oks(|row| read_row(facts.name, row))
			live = read.keep_if(|r| r.live)
			apps = live.keep_if(|r| r.kind == Ok(App))
			if read.is_empty() {
				Today
			} else if apps.any(|r| r.prefix.is_empty()) {
				Bare
			} else if live.any(|r| r.kind.is_err()) {
				Today
			} else {
				match Text.sorted_unique(apps.map(|r| "${facts.name}/${Ident.shown(r.prefix)}")) {
					[] => NoApp
					[full] => Prefixed(full)
					names => Several(names)
				}
			}
		}
		_ => Today
	}

	## The candidates after the choice. `list` are the candidates of today (`ClosureIndex.candidates` of the rows that are not yanked). `Bare`: those with no file prefix (K8). `Prefixed(full)`: those of the name `full`, as for a typed `full` (K9). Any other choice: `list` as it is.
	candidates : { choice : ToolKind.Choice, list : List(Index.Candidate), rows : List(WireRelease.Row) } -> List(Index.Candidate)
	candidates = |facts| match facts.choice {
		Bare => facts.list.keep_if(|c| c.ident.prefix.is_empty())
		Prefixed(full) => ClosureIndex.candidates({ releases: facts.rows.keep_if(|r| !r.yanked), artifacts: [], name: full })
		Today | Several(_) | NoApp => facts.list
	}

	## K9 (proposal P2, TW24): the line on stderr before the flow goes on with `full`. `<typed>: the app is <full>`, for example `niclas-ahden/joy: the app is niclas-ahden/joy/joy`.
	line : { typed : Str, full : Str } -> Str
	line = |facts| "${facts.typed}: the app is ${facts.full}"

	## K10 (proposal P3, TW24): the failure for `Several`, kind `Usage` (exit code 2). `<typed> has apps with <n> names: <name>, <name>. Name one of them.` (the text of `Index.only_prefixed` has the same shape).
	several_failure : { typed : Str, names : List(Str) } -> Fail
	several_failure = |facts| Fail.new(Usage, "${facts.typed} has apps with ${facts.names.len().to_str()} names: ${Str.join_with(facts.names, ", ")}. Name one of them.")
}

# One row as `choose` reads it. The row is of the repository `name` and has a release URL when `ClosureIndex.candidates` takes it (R-AP49, R-DI5). `withdrawn` is read apart, because a withdrawn row is a row that was there (`NoApp` and not `Today`).
read_row : Str, WireRelease.Row -> Try({ live : Bool, prefix : Str, kind : Try(Code.Kind, [None]) }, [NotRead])
read_row = |name, row| match ClosureIndex.candidates({ releases: [{ ..row, withdrawn: Err(None) }], artifacts: [], name }) {
	[c] => Ok({ live: !row.yanked and row.withdrawn.is_err(), prefix: c.ident.prefix, kind: row.kind })
	_ => Err(NotRead)
}
