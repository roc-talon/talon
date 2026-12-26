import Clock
import Ident
import JsonDoc
import Ranges
import Text
import semver.Semver

## The candidates of a repository in `direct` mode (CLI 7.3, R-DI3 to R-DI6, R-DI9 to R-DI11, R-DI14, R-DI15). The index is the
## list of the releases of a GitHub repository. These are pure decisions over the text of the pages that `Github.releases!` gives.
Index :: [].{

	## One candidate: a published release with one package asset (the same facts as a registry record, R-DI14, that the archive
	## does not give). `url` is the asset URL of the answer (question Q1), `ident` is its identity (`Ident.of_url`), `tag` the tag of the
	## release, `published_at` the time of R-DI10 in seconds since the epoch (UTC), `size` the size of the asset in bytes (R-DA6).
	Candidate : { url : Str, ident : Ident, tag : Str, published_at : U64, size : U64 }

	## Slice 279c (R-SC8, Q279-5): the candidates of a name. `owner/repo/<shown>` keeps the candidates of its own name (a prefixed package); any other name keeps the list as it is.
	of_name : List(Candidate), Str -> List(Candidate)
	of_name = |list, name| if (name.split_on("/").len() == 3) list.keep_if(|c| c.ident.name == Ok(name)) else list

	## The candidates of the pages of the release list (R-DI3 to R-DI5, R-DI10, R-DI15). `pages` are the texts of the pages, in
	## order. `owner` and `repo` name the repository in the warnings. `known` are the URLs that Talon already knows (the header entries
	## and the deps of the package headers that it has read, R-DI15). The list keeps the order of the pages and of each page.
	##
	## A release of a page (a JSON object):
	##
	## | Field | Use |
	## | --- | --- |
	## | `tag_name` | The tag (a text) |
	## | `draft`, `prerelease` | `true` skips the release (R-DI3) |
	## | `published_at` | `YYYY-MM-DDTHH:MM:SSZ`: the release time (R-DI10). Not read for a skipped release. |
	## | `assets` | The list of `{ name, size, browser_download_url }`. The other fields of an object are not read. |
	##
	## A release is a candidate when:
	##
	## | # | Test | Rule |
	## | --- | --- | --- |
	## | 1 | It is not a draft and not a prerelease | R-DI3 |
	## | 2 | A package asset is named `<prefix><hash>.tar.zst`: `<hash>` is the trailing base58 run of the name before `.tar.zst` and the roc text of a hash (`Ident.hash_text`), `<prefix>` the stable prefix of the text before it (slice 279b, U7; slice 329b, Design Q735 V2, V6: a version segment of the release is not in the prefix). Other names do not count (`docs.tar.gz`, `<hash>.tar.zst.intoto.jsonl`, a name with a bad hash). A name with a byte that a URL must percent-encode is not a package asset, with a warning (Q279-9). Each prefix (and the bare name) with exactly one asset gives one candidate, in its own group. With 2 or more assets of one prefix: no candidate of that prefix, and a warning (below). With none: no candidate and no warning. | R-DI4 |
	## | 3 | `Ident.tag_kind(<tag>)` is not `Refused` (nothing or a semver pre-release after the run, slice 281a), and `Ident.of_url(<the asset URL>)` is `Ok`: one `X.Y.Z` run, not `0.0.0`. The tag text before the run is part of the group. | R-DI5 |
	## | 4 | It is not a re-release (R-DI15): no URL of `known` has the same group and the same version with another hash | R-DI15 |
	##
	## A page that is not a JSON array of objects, or a release with no text `tag_name`, or a release that passes the test 1 to 3 and has no
	## `published_at` that `Clock.parse_utc` reads, is `Err(BadPage(n))`, with `n` the 1-based number of the page.
	##
	## Warnings, in the order of the releases (the texts are proposals, R-OUT2):
	##
	## | Case | Text |
	## | --- | --- |
	## | 2 or more package assets of one prefix (P4, slice 279b) | `<owner>/<repo> <tag>: the release has 2 package assets with the prefix <prefix> (<hash>, <hash>). They are not candidates.`, bare: `... with no prefix ...`. Slice 330 (Design Q734 (3), H1): a second line in the same text, `  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst.` The count and the hashes are in the order of the assets. |
	## | A name that a URL must percent-encode (P7, slice 279b, Q279-9) | `<owner>/<repo> <tag>: the asset <name> has a character that a URL must percent-encode. It is not a package asset.` |
	## | Re-release | `<owner>/<repo> <tag>: the release has the hash <new>, but Talon knows <known URL> with the hash <old>. It is not a candidate.` |
	candidates : { owner : Str, repo : Str, pages : List(Str), known : List(Str) } -> Try({ list : List(Candidate), warnings : List(Str) }, [BadPage(U64)])
	candidates = |facts| read_pages({ owner: facts.owner, repo: facts.repo, known: facts.known, derived: Err(None) }, facts.pages)

	## Slice 314c2a (N16, docs/slices/314c2-tln.md): the candidates of the tool `name` from the pages of the GitHub list (`tln tool install`, `tool update`, the `[tools]` step, `add --tool`, `direct`). These have no kind.
	## For a name `owner/repo/<shown>` where `<shown>` is the derived name (`AppName.of_repo`): in each release, the files with a real prefix whose shown name is `<shown>` are the candidates, as `candidates` gives them. When the release has none, the bare files (1 or 2) are candidates,
	## each with the identity of `AppName.ident_of` (the name, the prefix and the group of the derived name, the real URL), in the order of the assets, and the warning of 2 bare files is not given for them. A release with 3 bare files or more has no candidate for the derived name, and the warning of 2 or more files (Design Q727 (3)).
	## For any other name: `Index.of_name(candidates(..), name)`, no change.
	tool_candidates : { owner : Str, repo : Str, pages : List(Str), known : List(Str), name : Str } -> Try({ list : List(Candidate), warnings : List(Str) }, [BadPage(U64)])
	tool_candidates = |facts| {
		derived = if (Ident.app_name("${facts.owner}/${facts.repo}") == Ok(facts.name)) Ok(facts.name) else Err(None)
		read_pages({ owner: facts.owner, repo: facts.repo, known: facts.known, derived }, facts.pages).map_ok(|found| { ..found, list: Index.of_name(found.list, facts.name) })
	}

	## Slice 318 (docs/slices/318-unknown-repo-app.md, rule UR1 to UR4; a PROPOSAL, for the review of the human): the candidates that `tln tool install` and `tln x` SEND to the registry for a repository that it does not know (R-AD35 step 3). `FullName.read_real!` calls it in place of `candidates` for a tool command.
	## `name` is the typed name: `owner/repo` or `owner/repo/<shown>`.
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | UR1 | `name` is `owner/repo`, or the derived name of that repository (`AppName.of_repo`), and a release has no file with the real prefix of the derived name, and 1 or 2 bare files | Each bare file is a candidate, in the order of the assets. A pair gives 2 candidates: the kind is in the archive, so Talon cannot tell the app from the platform |
	## | UR2 | `name` is the derived name, and the release has 1 bare file | The file is a candidate (the name filter of `FullName.read_real!` kept no bare file) |
	## | UR3 | 3 bare files or more in a release | No candidate for them, and the warning of R-DI4 (Design Q727 (3)) |
	## | UR4 | `name` is another name of 3 parts | The result of `tool_candidates` (the names of the real prefix only) |
	##
	## Any file with a real prefix is a candidate as in `candidates`, and with a 3-part name only the files of that name stay (`of_name`). `candidates` (`tln add`, R-DI4) is not changed.
	send_candidates : { owner : Str, repo : Str, pages : List(Str), known : List(Str), name : Str } -> Try({ list : List(Candidate), warnings : List(Str) }, [BadPage(U64)])
	send_candidates = |facts| {
		own = Ident.app_name("${facts.owner}/${facts.repo}")
		derived = match own {
			Ok(shown) if facts.name == "${facts.owner}/${facts.repo}" or facts.name == shown => Ok(shown)
			_ => Err(None)
		}
		read_pages({ owner: facts.owner, repo: facts.repo, known: facts.known, derived }, facts.pages).map_ok(|found| { ..found, list: Index.of_name(found.list, facts.name) })
	}

	## Slice 221 (R-PUB2, R-DI4): the package assets of one release object (the pairs of its JSON object): the assets named `<prefix><hash>.tar.zst` (slice 279b), in the order of the assets. `hash` has no prefix. `tln publish` reads one release, not a page.
	assets_of : List((Str, JsonDoc)) -> List({ name : Str, prefix : Str, hash : Str, size : U64 })
	assets_of = |pairs| package_assets(pairs)

	## The candidates of one group (R-DI6): those whose `ident.group` equals `group`. The order stays.
	in_group : { list : List(Candidate), group : { form : Str, series : Str } } -> List(Candidate)
	in_group = |facts| facts.list.keep_if(|c| c.ident.group.series == facts.group.series and Ident.same_form(c.ident.group.form, facts.group.form))

	## The candidates for a new entry (`tln add`, R-DI6): the URL form of the candidate that the release lines give (`newest_admitted`, Design Q746) for `range`
	## (slice 281a, Q281-6 (a): a newer pre-release never gives the form), and all candidates in that URL form (`Ident.same_form`), of every series, in the order of `list`. `note` is `forms_note`. With no
	## candidate that `range` admits: `Err(NoCandidate)`. A caller with no selector gives `*`.
	new_entry : { name : Str, list : List(Candidate), range : Str } -> Try({ form : Str, list : List(Candidate), note : Try(Str, [None]) }, [NoCandidate])
	new_entry = |facts| entry_of(facts, Index.newest_admitted({ list: facts.list, range: facts.range }), Ident.same_form)

	## Slice 345 (Design Q746, Q746-1): `new_entry` with no release lines, for the tool commands (`ToolInstall.pick`): the URL form of the newest candidate of all that `range` admits, also when another line has a bare file.
	tool_entry : { name : Str, list : List(Candidate), range : Str } -> Try({ form : Str, list : List(Candidate), note : Try(Str, [None]) }, [NoCandidate])
	tool_entry = |facts| entry_of(facts, newest_of(admitted(facts.list, facts.range), newer), |a, b| a == b)

	## R-DI6 (slice 345, Design Q746, Q746-3): the note when `list` has candidates in other URL forms than `form` (`Ident.same_form`): `<name> also has releases in other URL forms: <form>, <form>` (the forms in byte order, `name` is `<owner>/<repo>`). Else `Err(None)`.
	## A form with only pre-releases is not named (Q281-14, the user, 2026-12-02).
	forms_note : { name : Str, list : List(Candidate), form : Str } -> Try(Str, [None])
	forms_note = |facts| {
		forms = Text.sorted_unique(facts.list.keep_if(|c| !c.ident.version.contains("-")).map(|c| c.ident.group.form))
		others = forms.fold([], |kept, form| if (Ident.same_form(form, facts.form) or kept.any(|k| Ident.same_form(k, form))) kept else kept.append(form))
		if (others.is_empty()) Err(None) else Ok("${facts.name} also has releases in other URL forms: ${Str.join_with(others, ", ")}")
	}

	## Slice 345 (R-DI6, Q746-2, Q746-7): the candidates without those of the URL form `form` (`Ident.same_form`). In `direct`, a bare app is left out with its whole URL form, and the choice is made again.
	without_form : List(Candidate), Str -> List(Candidate)
	without_form = |list, form| list.drop_if(|c| Ident.same_form(c.ident.group.form, form))

	## Slice 345 (R-DI6, Design Q746): the release that the release lines give. A release line is the items with one tag form: the URL form up to its last `/`, compared as `Ident.same_form` (no letter case of the owner and the repository, R-ID2).
	##
	## | # | Step |
	## | --- | --- |
	## | 1 | The newest item of each line |
	## | 2 | Of these, the newest bare one |
	## | 3 | None is bare: the newest of all |
	##
	## `form` gives the URL form of an item, `bare` says that it has no file prefix, and `beats(a, b)` says that `a` is newer than `b`. When no one of two items beats the other, the first one of `list` wins. `Err(None)`: `list` is empty.
	## `list` is the candidates (`newest_admitted`) or the rows of a registry (`FullName.closure_item`) that the selector keeps.
	of_lines : List(a), (a -> Str), (a -> Bool), (a, a -> Bool) -> Try(a, [None])
	of_lines = |list, form, bare, beats| {
		same_line = |a, b| Ident.same_form(line_of(form(a)), line_of(form(b)))
		# The newest items stay in the order of `list`, so a tie of two lines is a tie in `list`.
		leads = list.fold(
			[],
			|kept, item| match kept.find_first(|k| same_line(k, item)) {
				Err(_) => kept.append(item)
				Ok(lead) => if (beats(item, lead)) kept.drop_if(|k| same_line(k, item)).append(item) else kept
			},
		)
		match newest_of(leads.keep_if(bare), beats) {
			Ok(item) => Ok(item)
			Err(None) => newest_of(leads, beats)
		}
	}

	## Slice 263 (R-DI7, R-AD25, R-AD32, R-AD33, Design Q643): the candidate of a new name of `tln add` whose header gives the kind before the pick. It is the candidate of the release lines (`of_lines`, slice 345, Design Q746)
	## (newer: the higher `published_at`; in a tie a bare package before a prefixed one, slice 279b, R-DI6, Q279-4; else the first one wins a tie) of those that `range` admits (`Ranges.admits`). A candidate that the range does not admit is never read (R-DI7: the archive
	## is read only when the solver can ask for it). `Err(None)` when the range admits no candidate.
	newest_admitted : { list : List(Candidate), range : Str } -> Try(Candidate, [None])
	newest_admitted = |facts| Index.of_lines(admitted(facts.list, facts.range), |c| c.ident.group.form, |c| c.ident.prefix.is_empty(), newer)

	## Slice 279b (R-DI6, Q664 (3), Q279-4, text P8): `tln add owner/repo` stops when the candidate that the release lines give for `range` (`newest_admitted`, Design Q746) is a prefixed package: no line has
	## a bare package as its newest. The message is `prefixed_stop`. `Err(None)` when that candidate is bare, or when no candidate is admitted.
	only_prefixed : { name : Str, list : List(Candidate), range : Str } -> Try(Str, [None])
	only_prefixed = |facts| match Index.newest_admitted({ list: facts.list, range: facts.range }) {
		Ok(newest) if !newest.ident.prefix.is_empty() => Ok(Index.prefixed_stop({ name: facts.name, list: facts.list, newest }))
		_ => Err(None)
	}

	## Slice 347 (R-DI6, R-I8, Design Q748-3): a key of plain `tln install` that no header has and that names `owner/repo` stops as `only_prefixed` does (`direct`, `--offline`: the release lines on the whole list).
	## The text starts with the key and its line (`from` is `<path>:<line>`): `want_stop`. `owner/repo/<shown>` never stops here. `Err(None)`: no stop.
	want_prefixed : { from : Str, key : Str, name : Str, list : List(Candidate), range : Str } -> Try(Str, [None])
	want_prefixed = |facts|
		if (facts.name.split_on("/").len() != 2) Err(None)
		else Index.only_prefixed({ name: facts.name, list: facts.list, range: facts.range }).map_ok(|text| Index.want_stop({ from: facts.from, key: facts.key, name: facts.name }, text))

	## Slice 347 (R-DI6, Design Q748-3, TW24 text): the stop of a key that names `owner/repo` with only prefixed packages: `<from>: the key "<key>" names <name>. <text of prefixed_stop>`.
	want_stop : { from : Str, key : Str, name : Str }, Str -> Str
	want_stop = |want, text| "${want.from}: the key \"${want.key}\" names ${want.name}. ${text}"

	## The text of the stop of `only_prefixed` for the prefixed candidate `newest`. It names the release and the shown names (R-ID3) of the candidates of that release, in the order of `list`:
	## `<owner>/<repo> <tag> has only prefixed packages: <shown name>, <shown name>. Name one of them.`
	prefixed_stop : { name : Str, list : List(Candidate), newest : Candidate } -> Str
	prefixed_stop = |facts| {
		names = facts.list.keep_if(|c| c.tag == facts.newest.tag).map(|c| c.ident.name ?? c.url)
		"${facts.name} ${facts.newest.tag} has only prefixed packages: ${Str.join_with(names, ", ")}. Name one of them."
	}

	## Slice 314c2a (N16): the candidates with the label (group and version) of `newest`, in the order of `list`. A release with 2 bare files gives 2 candidates of one label for the derived name: one of them is the app. Any other list gives one.
	of_label : { list : List(Candidate), newest : Candidate } -> List(Candidate)
	of_label = |facts| facts.list.keep_if(|c| c.ident.group == facts.newest.ident.group and c.ident.version == facts.newest.ident.version)

	## The order in which the solver asks for candidates (R-DI9, the strategy): `Highest` is the newest version first, `Lowest` the oldest
	## version first. The version is compared by the semver precedence (`Semver.order_relative_to`, slice 281a): `1.10.0` is above `1.9.0`, and
	## `0.26.0-beta.2` < `0.26.0-rc1` < `0.26.0`. Not the release time. Candidates of one version keep their order (a version that does not parse is below each one that does). The list is for one group.
	order : List(Candidate), [Highest, Lowest] -> List(Candidate)
	order = |list, strategy| list
		.map_with_index(|c, i| (i, c))
		.sort_with(
			|(i, a), (j, b)| {
				by_version = compare_versions(a.ident.version, b.ident.version)
				match (by_version, strategy) {
					(Same, _) => compare_index(i, j)
					(Before, Lowest) | (After, Highest) => Before
					_ => After
				}
			},
		)
		.map(|(_, c)| c)

	## Whether a URL has an index in `direct` mode (R-DI11): `Indexed` for the host `github.com`, else `Fixed(host)`, with `host` the text between
	## `://` and the next `/`. The entry is an anchor at its header value.
	host_kind : Str -> [Indexed, Fixed(Str)]
	host_kind = |url| {
		after_scheme = match url.split_first("://") {
			Ok(parts) => parts.after
			Err(NotFound) => url
		}
		host = match after_scheme.split_on("/").first() {
			Ok(h) => h
			Err(_) => after_scheme
		}
		if (host == "github.com") Indexed else Fixed(host)
	}

	## The text that `tln update`, `tln upgrade` and `tln outdated` print for a `Fixed` host (R-DI11, the text of the design):
	## `fixed: <host> has no index without a registry`.
	fixed_line : Str -> Str
	fixed_line = |host| "fixed: ${host} has no index without a registry"
}

# The release line of a URL form (slice 345, Design Q746): the form up to and including its last `/`.
line_of : Str -> Str
line_of = |form| match form.split_last("/") {
	Ok({ before, .. }) => "${before}/"
	Err(NotFound) => ""
}

# The candidates that `range` admits, in the order of `list`.
admitted : List(Index.Candidate), Str -> List(Index.Candidate)
admitted = |list, range| list.keep_if(|c| Ranges.admits({ ranges: [range], version: c.ident.version }))

# R-DI6, Q279-4: `a` is newer than `b`: a higher `published_at`, or in a tie a bare package before a prefixed one.
newer : Index.Candidate, Index.Candidate -> Bool
newer = |a, b| a.published_at > b.published_at or (a.published_at == b.published_at and a.ident.prefix.is_empty() and !b.ident.prefix.is_empty())

# The item that no other one beats. The first one wins a tie.
newest_of : List(a), (a, a -> Bool) -> Try(a, [None])
newest_of = |list, beats| match list {
	[] => Err(None)
	[first, .. as rest] => Ok(rest.fold(first, |best, item| if (beats(item, best)) item else best))
}

# The entry of `Index.new_entry` and `Index.tool_entry`: the candidates in the URL form of `newest` (`same` compares two forms), and the note.
entry_of : { name : Str, list : List(Index.Candidate), range : Str }, Try(Index.Candidate, [None]), (Str, Str -> Bool) -> Try({ form : Str, list : List(Index.Candidate), note : Try(Str, [None]) }, [NoCandidate])
entry_of = |facts, newest, same| match newest {
	Err(None) => Err(NoCandidate)
	Ok(c) => {
		form = c.ident.group.form
		Ok({ form, list: facts.list.keep_if(|x| same(x.ident.group.form, form)), note: Index.forms_note({ name: facts.name, list: facts.list, form }) })
	}
}

# `derived` is the derived name of the repository when the read is for that tool (slice 314c2a, N16), else `Err(None)`.
Ctx : { owner : Str, repo : Str, known : List(Str), derived : Try(Str, [None]) }

Found : { list : List(Index.Candidate), warnings : List(Str) }

# The candidates of all pages (`Index.candidates`, `Index.tool_candidates`).
read_pages : Ctx, List(Str) -> Try(Found, [BadPage(U64)])
read_pages = |ctx, pages| pages
	.map_with_index(|text, i| (i + 1, text))
	.fold_try(
		{ list: [], warnings: [] },
		|found, (n, text)| match JsonDoc.parse(text) {
			Ok(Arr(releases)) => releases.fold_try(found, |acc, release| read_release(ctx, acc, release).map_err(|_| BadPage(n)))
			_ => Err(BadPage(n))
		},
	)

# One release of a page: the new state, or `Bad` for the cases of `BadPage`.
read_release : Ctx, Found, JsonDoc -> Try(Found, [Bad])
read_release = |ctx, found, doc| match doc {
	Obj(pairs) => {
		tag = match field(pairs, "tag_name") {
			Ok(Text(t)) => t
			_ => return Err(Bad)
		}
		# Slice 281a (R-DI5, Q662): a tag with other text after `X.Y.Z` than a semver pre-release is no candidate, with no warning.
		if is_true(pairs, "draft") or is_true(pairs, "prerelease") or Ident.tag_kind(tag) == Refused {
			Ok(found)
		} else {
			read_assets(ctx, found, pairs, tag)
		}
	}
	_ => Err(Bad)
}

read_assets : Ctx, Found, List((Str, JsonDoc)), Str -> Try(Found, [Bad])
read_assets = |ctx, found, pairs, tag| {
	name = "${ctx.owner}/${ctx.repo} ${tag}"
	base = "https://github.com/${ctx.owner}/${ctx.repo}/releases/download/${tag}"
	# Slice 329b (Design Q735 V3, V6, R-DI4): the prefix of an asset is its stable prefix (`Ident.of_url`, `VersionPrefix.strip` with the version of the release). An asset whose URL is no release URL keeps its raw prefix (it gives no candidate).
	assets = package_assets(pairs).map(|a| { ..a, prefix: Ident.of_url("${base}/${a.name}").map_ok(|i| i.prefix) ?? a.prefix })
	# Q279-9 (P7): a name that a URL must percent-encode.
	encoded = asset_names(pairs).keep_if(|n| asset_kind(n) == Encode).map(|n| "${name}: the asset ${n} has a character that a URL must percent-encode. It is not a package asset.")
	start = { ..found, warnings: found.warnings.concat(encoded) }
	# R-DI4 (slice 279b): one candidate for each prefix with exactly one asset, in the order of the first asset of each prefix.
	prefixes = assets.fold([], |seen, a| if (seen.contains(a.prefix)) seen else seen.append(a.prefix))
	# N16: the read is for the app that the repository names, and no file of this release has its real prefix: the bare files can be that app.
	bare_app = match ctx.derived {
		Ok(full) => !prefixes.any(|p| !p.is_empty() and "${ctx.owner}/${ctx.repo}/${Ident.shown(p)}" == full)
		Err(None) => Bool.False
	}
	prefixes.fold_try(
		start,
		|acc, prefix| {
			same = assets.keep_if(|a| a.prefix == prefix)
			as_app = bare_app and prefix.is_empty()
			if same.len() == 1 or (as_app and same.len() == 2) {
				same.fold_try(acc, |found_now, one| read_asset({ known: ctx.known, name, base, tag, as_app }, pairs, found_now, one))
			} else {
				hashes = Str.join_with(same.map(|a| a.hash), ", ")
				which = if (prefix.is_empty()) "with no prefix" else "with the prefix ${prefix}"
				Ok({ ..acc, warnings: acc.warnings.append("${name}: the release has ${same.len().to_str()} package assets ${which} (${hashes}). They are not candidates.\n  Give each package asset its own file prefix, for example <name>-<hash>.tar.zst.") })
			}
		},
	)
}

# One package asset that can be a candidate: it is added to the list, or it gives the warning of a re-release. `as_app`: a bare file that is read as the app of the repository (`Ident.app_of_url`, N16).
read_asset : { known : List(Str), name : Str, base : Str, tag : Str, as_app : Bool }, List((Str, JsonDoc)), Found, { name : Str, prefix : Str, hash : Str, size : U64 } -> Try(Found, [Bad])
read_asset = |rel, pairs, acc, one| {
	url = "${rel.base}/${one.name}"
	identity = if (rel.as_app) Ident.app_of_url(url).map_err(|_| Foreign) else Ident.of_url(url)
	match identity {
		Err(Foreign) => Ok(acc)
		Ok(ident) => {
			published_at = match field(pairs, "published_at") {
				Ok(Text(t)) => Clock.parse_utc(t).map_err(|BadTime| Bad)?
				_ => return Err(Bad)
			}
			match re_release(rel.known, ident) {
				Ok(old) => Ok({ ..acc, warnings: acc.warnings.append("${rel.name}: the release has the hash ${ident.hash}, but Talon knows ${old.url} with the hash ${old.hash}. It is not a candidate.") })
				Err(NotFound) => Ok({ ..acc, list: acc.list.append({ url, ident, tag: rel.tag, published_at, size: one.size }) })
			}
		}
	}
}

field : List((Str, JsonDoc)), Str -> Try(JsonDoc, [NotFound])
field = |pairs, key| match pairs.find_first(|(k, _)| k == key) {
	Ok((_, value)) => Ok(value)
	Err(NotFound) => Err(NotFound)
}

is_true : List((Str, JsonDoc)), Str -> Bool
is_true = |pairs, key| match field(pairs, key) {
	Ok(Flag(b)) => b
	_ => Bool.False
}

# The package assets (R-DI4, G1, slice 279b): `<prefix><hash>.tar.zst` with a hash text, and no byte that a URL must percent-encode. `hash` has no prefix.
package_assets : List((Str, JsonDoc)) -> List({ name : Str, prefix : Str, hash : Str, size : U64 })
package_assets = |pairs| match field(pairs, "assets") {
	Ok(Arr(items)) => items.keep_oks(
		|item| match item {
			Obj(asset) => match field(asset, "name") {
				Ok(Text(name)) => match asset_kind(name) {
					Package({ prefix, hash }) =>
						Ok({
							name,
							prefix,
							hash,
							size: match field(asset, "size") {
								Ok(Num(n)) => if (n >= 0) n.to_u64_wrap() else 0
								_ => 0
							},
						})
					_ => Err(NotAPackage)
				}
				_ => Err(NotAPackage)
			}
			_ => Err(NotAPackage)
		},
	)
	_ => []
}

# The names of the assets (text names only), in order.
asset_names : List((Str, JsonDoc)) -> List(Str)
asset_names = |pairs| match field(pairs, "assets") {
	Ok(Arr(items)) => items.keep_oks(
		|item| match item {
			Obj(asset) => match field(asset, "name") {
				Ok(Text(name)) => Ok(name)
				_ => Err(NoName)
			}
			_ => Err(NoName)
		},
	)
	_ => []
}

# R-DI4 (slice 279a, 279b): an asset name `<prefix><hash>.tar.zst`. The hash is the trailing base58 run before `.tar.zst` (U7) and must pass the one hash rule (`Ident.hash_text`).
# A padded or short run is not a package. A package name with a byte that a URL must percent-encode is `Encode` (Q279-9).
asset_kind : Str -> [Package({ prefix : Str, hash : Str }), Encode, Other]
asset_kind = |name| if !name.ends_with(".tar.zst") {
	Other
} else {
	stem = name.drop_suffix(".tar.zst").to_utf8()
	var $start = stem.len()
	while $start > 0 and is_base58(stem.get($start - 1) ?? 0) {
		$start = $start - 1
	}
	hash = Str.from_utf8_lossy(stem.drop_first($start))
	if Ident.hash_text(hash).is_err() {
		Other
	} else if name.to_utf8().any(must_encode) {
		Encode
	} else {
		Package({ prefix: Str.from_utf8_lossy(stem.take_first($start)), hash })
	}
}

# A base58 character (no `0`, `O`, `I`, `l`), as roc reads a hash.
is_base58 : U8 -> Bool
is_base58 = |b| [('1', '9'), ('A', 'H'), ('J', 'N'), ('P', 'Z'), ('a', 'k'), ('m', 'z')].any(|(lo, hi)| b >= lo and b <= hi)

# Q279-9: a byte that a URL path segment must percent-encode (RFC 3986 `pchar`: the bytes that are not unreserved, not a sub-delim, not `:` or `@`). `%` counts: the name is not encoded.
must_encode : U8 -> Bool
must_encode = |b| {
	unreserved = (b >= 'a' and b <= 'z') or (b >= 'A' and b <= 'Z') or (b >= '0' and b <= '9') or b == '-' or b == '.' or b == '_' or b == '~'
	!(unreserved or "!$&'()*+,;=:@".to_utf8().contains(b))
}

# R-DI15: a known URL with the same group and version and another hash.
re_release : List(Str), Ident -> Try(Ident, [NotFound])
re_release = |known, ident| known
	.keep_oks(Ident.of_url)
	.find_first(|k| k.group == ident.group and k.version == ident.version and k.hash != ident.hash)

# R-DI9 (slice 281a): the semver precedence of 2 version texts.
compare_versions : Str, Str -> [Before, Same, After]
compare_versions = |a, b| match (Semver.parse(a), Semver.parse(b)) {
	(Ok(x), Ok(y)) => x.order_relative_to(y)
	(Ok(_), Err(_)) => After
	(Err(_), Ok(_)) => Before
	(Err(_), Err(_)) => Same
}

compare_index : U64, U64 -> [Before, Same, After]
compare_index = |i, j| if (i < j) Before else if (i > j) After else Same
