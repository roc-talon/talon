import records.Release as WireRelease
import ClosureIndex
import Ident
import Index
import Text

## Slice 314c2a (docs/slices/314c2-tln.md, Design Q724; rules N1, N12, N14 to N16): the name of an app that has no file prefix in its release file (a bare app).
## The name comes from the repository: `niclas-ahden/joy` gives the app `niclas-ahden/joy/joy`. The registry (slice 314c1) gives such an app in the answer member `apps`, with a derived group (`.../{v}/joy-`) and the real URL (`.../<hash>.tar.zst`).
## One pure module (TESTING.md 2.2 part A). The tests are `tests/unit/AppnameTest.roc` (L0) and the L2 cases of slice 314c2a.
## The core (`app_name`, `app_of_url`, `form_name`) is in `Ident`, because `Index` and `LogProof` need it too, and this module imports `Index`.
AppName :: [].{

	## N1: the full name of the app of a repository: `owner/repo` gives `owner/repo/<shown>`. `<shown>` is `Ident.shown` of `DerivedName.prefix(repo)` (the same module as the registry uses). The spelling of `owner` and `repo` stays as typed.
	## `NoName`: the repository name has no ASCII letter and no digit (`o/--`). `NotRepo`: the text has not 2 parts (`joy`, `o/r/x`).
	of_repo : Str -> Try(Str, [NoName, NotRepo])
	of_repo = |repo| Ident.app_name(repo)

	## N16 (the names a typed `owner/repo` can mean when no list is read, for `tln x --offline`): `[name, of_repo(name)]` for a name of 2 parts with a derived name, else `[name]`.
	offline_names : Str -> List(Str)
	offline_names = |name| match AppName.of_repo(name) {
		Ok(full) => [name, full]
		Err(_) => [name]
	}

	## N12: the name of a row of `apps`, from its `group` and not from its `url`. The group `github.com/<owner>/<repo>/releases/download/<text>{v}<text>/<prefix>` gives `<owner>/<repo>/<shown prefix>`.
	## `NotDerived`: a group with no file prefix (it ends with `{v}/`), or a group that is no GitHub release group.
	row_name : WireRelease.Row -> Try(Str, [NotDerived])
	row_name = |row| if row.group.ends_with("/") {
		Err(NotDerived)
	} else {
		Ident.form_name(row.group).map_err(|_| NotDerived)
	}

	## N12, N16: the identity of the app of a file with no prefix: the identity of the URL as if the file had the derived prefix. `name` is `owner/repo/<shown>`, `prefix` is `<derived>-`, `group.form` ends with that prefix.
	## `hash`, `version`, `series` and the tag text of the group are those of the URL. `url` of the result is the real URL (the one given). `NoName`: no derived name. `Foreign`: not a release URL (`Ident.of_url`).
	ident_of : Str -> Try(Ident, [NoName, Foreign])
	ident_of = |url| Ident.app_of_url(url)

	## N12: the candidates of `apps` for the full name `name` (`owner/repo/<shown>`). A row is a candidate when `row_name` is `name`, its `repo` is the repository of `name` (lower case), it is not withdrawn, and its URL is a release URL
	## (`ClosureIndex.candidates` rules 2 and 3). `url` is the real URL of the row, `ident` is `ident_of(url)`, `tag`, `published_at` (seconds) and `size` (0, no artifacts) as `ClosureIndex.candidates`. A row that is yanked stays (the caller drops it, as for `releases`).
	## A name of 2 parts gives no candidate. The order of the rows stays.
	app_candidates : { apps : List(WireRelease.Row), name : Str } -> List(Index.Candidate)
	app_candidates = |facts| {
		name = facts.name.with_ascii_lowercased()
		is_name = |found| found.map_ok(|n| n.with_ascii_lowercased() == name) ?? Bool.False
		match Ident.github_repo(facts.name) {
			Err(NotGithub) => []
			Ok({ owner, repo }) =>
				ClosureIndex.candidates({ releases: facts.apps.keep_if(|row| is_name(AppName.row_name(row))), artifacts: [], name: "${owner}/${repo}" }).keep_oks(
					|c| match AppName.ident_of(c.url) {
						Ok(ident) if is_name(ident.name) => Ok({ ..c, ident })
						_ => Err(NotThisApp)
					},
				)
		}
	}

	## N15: are the names `a` and `b` the same tool? Equal names are. `owner/repo` and `owner/repo/<shown>` (the derived name of that repository, `of_repo`) are. Any other pair is not.
	same_tool : Str, Str -> Bool
	same_tool = |a, b| {
		# A repository with no derived name is no tool of another name: never compare a missing name.
		derived_is = |repo, other| AppName.of_repo(repo).map_ok(|shown| AppName.same_name(shown, other)) ?? Bool.False
		AppName.same_name(a, b) or derived_is(a, b) or derived_is(b, a)
	}

	## Slice 317 (HS4): are the full names `a` and `b` the same name? Equal text, or equal with no ASCII letter case in the owner and the repository (parts 1 and 2) and equal text in the rest (`acme/foo/Prefix` is not `acme/foo/prefix`). A text with less than 2 parts: equal text only.
	same_name : Str, Str -> Bool
	same_name = |a, b| a == b or match (a.split_on("/"), b.split_on("/")) {
		([oa, ra, .. as rest_a], [ob, rb, .. as rest_b]) => !oa.is_empty() and !ra.is_empty() and oa.caseless_ascii_equals(ob) and ra.caseless_ascii_equals(rb) and rest_a == rest_b
		_ => Bool.False
	}

	## Design Q727 (2) (R-T24): the name that `tln tool update` reads for an installed tool of a release. `url` is the release URL of `tools.json`. A tool `owner/repo` whose file has no prefix gives the derived name. Any other tool (a full name, a file with a prefix, a repository with no derived name) keeps its name.
	update_name : { name : Str, url : Str } -> Str
	update_name = |tool| match (Ident.of_url(tool.url), AppName.of_repo(tool.name)) {
		(Ok(ident), Ok(full)) if ident.prefix.is_empty() => full
		_ => tool.name
	}

	## Slice 314c2a, Design Q727 (4): which local build `tln x owner/repo --offline` takes. `name` is the typed name. `names` are the full names of the local builds: the installed tools and the entries of `talon/x` (may repeat). The names of `owner/repo` are compared as they are written (no letter case change).
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `name` is in `names` | `Found(name)` |
	## | 2 | `name` has 2 parts, and `of_repo(name)` is in `names` | `Found(<that name>)` |
	## | 3 | `name` has 2 parts, and `names` has exactly one other name `owner/repo/<x>` of the same repository (each name once) | `Found(<that name>)` |
	## | 4 | the same, with 2 names or more | `Several(<the names, each once, in byte order>)`. The command fails with `ToolKind.several_failure` (kind `Usage`, exit 2) |
	## | 5 | any other | `None` (the failure of today: `XCmd.offline_no_build`, exit 15) |
	##
	## A typed name of 3 parts is case 1 or case 5. A name of another repository is never read.
	local_choice : { name : Str, names : List(Str) } -> [Found(Str), Several(List(Str)), None]
	local_choice = |facts| match AppName.offline_names(facts.name).find_first(|n| facts.names.contains(n)) {
		Ok(found) => Found(found)
		Err(_) => if facts.name.split_on("/").len() != 2 {
			None
		} else {
			match Text.sorted_unique(facts.names.keep_if(|n| n.starts_with("${facts.name}/"))) {
				[] => None
				[one] => Found(one)
				names => Several(names)
			}
		}
	}

	## The repository `owner/repo` of a derived name `owner/repo/<derived>`. Any other name is the result as it is. A pattern of `min-release-age-exclude` has the form `owner/repo` (R-C12): for the derived name it compares the repository, because the two names are one tool (N15).
	repo_of : Str -> Str
	repo_of = |name| match Ident.github_repo(name) {
		Ok({ owner, repo }) if AppName.of_repo("${owner}/${repo}") == Ok(name) => "${owner}/${repo}"
		_ => name
	}
}
