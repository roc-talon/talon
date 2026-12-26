import records.Closure as Wire
import Add
import Closure
import ClosureIndex
import Fail
import Fx
import Github
import Help
import Ident
import Index
import PickLoop
import Ranges
import ResolveBase
import Vars
import semver.Semver

## The index step of the pick (slice 031b: split from `PickFlow`): the release pages of the repos, the slots of `Pick.step`, and the new names of `add`.
PickIndex :: [].{

	# The pages of each repo that a free variable or a want needs (R-SP1: a held variable needs no index call), as candidates (R-DI3 to R-DI5).
	# Slice 206 (R-DI14, R-IX6): the index of the run (`request.index`). `Direct`: the GitHub pages. `Answer`: the release rows of the closure answer (`ClosureIndex.candidates`), with no call.
	# Slice 206d (Design Q461): with `Answer`, the registry's release of a `Label` value (a `known` URL with the same group form and version and another hash) is no candidate (`ClosureIndex.drop_labels`).
	# `Offline(origin)`: the kept copies of the registry reads (`ClosureIndex.offline!`) for the group forms of the `known` URLs of the name. In both offline forms one line `index: cached at <oldest>` (R-DI12).
	index! : Fx, ResolveBase.Request, List(Str), List(Str) => Try(List(ResolveBase.Candidates), Fail)
	index! = |fx, request, names, known| {
		got = counted!(fx, request, names, known)?
		PickIndex.cached_line!(fx, got.oldest)
		Ok(got.found)
	}

	# R-DI12: the line `index: cached at <oldest>` of the copies that an index read (`counted!` gives the time and prints nothing, so a caller can print it after more reads, slice 252).
	cached_line! : Fx, Try(U64, [None]) => {}
	cached_line! = |fx, oldest| match oldest {
		Ok(t) => fx.err!("${Github.offline_line(t)}\n")
		Err(None) => {}
	}

	# Slice 250 (R-PA13, R-C6): the lookup of one exact release by its hash (the base of a patch) is no pick: the rows are not filtered by `yanked`.
	lookup! : Fx, ResolveBase.Request, List(Str) => Try(List(ResolveBase.Candidates), Fail)
	lookup! = |fx, request, names| {
		got = gather!(fx, request, names, [], Bool.False)?
		PickIndex.cached_line!(fx, got.oldest)
		Ok(got.found)
	}

	# Slice 250 (Design Q630-4): `index!` and the count of the yanked rows that were dropped for each name of a kept copy (`Offline`). The other indexes give no count here (the flow counts an answer itself).
	# Slice 252 (R-PU28, Q252-8): `repos` are the `repos` items of the kept copies that it read (`Offline`). The other indexes give none here (an answer has its own `repos`).
	# `oldest` is the time of the oldest copy or cached page that it read (R-DI12). It prints no line: the caller prints it (`cached_line!`).
	counted! : Fx, ResolveBase.Request, List(Str), List(Str) => Try({ found : List(ResolveBase.Candidates), yanked : List({ name : Str, count : U64, groups : List({ form : Str, series : Str, count : U64 }) }), repos : List(Wire.Repo), oldest : Try(U64, [None]) }, Fail)
	counted! = |fx, request, names, known| gather!(fx, request, names, known, Bool.True)

	gather! : Fx, ResolveBase.Request, List(Str), List(Str), Bool => Try({ found : List(ResolveBase.Candidates), yanked : List({ name : Str, count : U64, groups : List({ form : Str, series : Str, count : U64 }) }), repos : List(Wire.Repo), oldest : Try(U64, [None]) }, Fail)
	gather! = |fx, request, names, known, filter| {
		var $yanked = []
		var $repos = []
		var $found = no_candidates
		var $oldest = Err(None)
		# Slice 279b (R-ID3, Q279-5): `owner/repo` and `owner/repo/<shown>` read one release list. Each repo is read once in a run.
		var $lists = no_lists
		for name in names {
			match request.index {
				Answer(a) => {
					$found = $found.append({ name, list: ClosureIndex.drop_labels({ list: ClosureIndex.candidates({ releases: if (filter) ClosureIndex.live({ releases: a.answer.releases, held: known }) else a.answer.releases, artifacts: a.answer.artifacts, name }), known }), missing: Bool.False, missing_forms: [], pages: [], rows: [] })
				}
				Offline(origin) => {
					got = ClosureIndex.offline!(fx, { roots: request.roots, origin, version: Help.version, now: request.now, name, forms: forms_of(name, known), held: known, filter })?
					$oldest = match got.oldest {
						Ok(t) => older($oldest, t)
						Err(None) => $oldest
					}
					$yanked = $yanked.append({ name, count: got.yanked, groups: got.dropped })
					$repos = $repos.concat(got.repos)
					$found = $found.append({ name, list: got.list, missing: got.missing, missing_forms: got.missing_forms, pages: [], rows: got.rows })
				}
				Direct => {
					(owner, repo) = match Ident.github_repo(name) {
						Ok(r) => (r.owner, r.repo)
						Err(NotGithub) => return Err(Fail.new(Usage, "'${name}' is not on github.com: an index of other hosts needs a registry (--registry)"))
					}
					key = "${owner}/${repo}"
					read = match $lists.find_first(|l| l.key == key) {
						Ok(l) => l
						Err(_) => {
							fetched = Github.releases!(fx, { net: request.net, roots: request.roots, owner, repo, now: request.?real ?? request.now, offline: request.offline })?
							match fetched.source {
								Cached(t) => {
									$oldest = older($oldest, t)
								}
								_ => {}
							}
							match Index.candidates({ owner, repo, pages: fetched.pages, known }) {
								Ok({ list, warnings }) => {
									for w in warnings {
										fx.err!("warning: ${w}\n")
									}
									l = { key, list, missing: fetched.source == Missing, pages: fetched.pages }
									$lists = $lists.append(l)
									l
								}
								Err(BadPage(n)) => return Err(Fail.new(Network, "the release list of ${name} (page ${n.to_str()}) is not a list of releases"))
							}
						}
					}
					# A prefixed package (`owner/repo/<shown>`) has the candidates of its own name only. `owner/repo` keeps all (R-DI6: the bare package wins a tie, P8).
					list = if (name == key) read.list else read.list.keep_if(|c| c.ident.name == Ok(name))
					$found = $found.append({ name, list, missing: read.missing, missing_forms: [], pages: read.pages, rows: [] })
				}
			}
		}
		Ok({ found: $found, yanked: $yanked, repos: $repos, oldest: $oldest })
	}

	# The slots of `Pick.step`: the variables in order, then the wants (R-VA6), then the new names of `add`.
	slots_of : List(Vars.Scoped), List(Vars.Want), List(ResolveBase.Candidates), ResolveBase.Asked, List(ResolveBase.FreshRow), ResolveBase.Settings, Try(U64, [None]), List({ file : Str, entries : List(Closure.Entry) }), Str -> PickLoop.Input
	slots_of = |scoped, wants, found, asked, fresh, settings, snapshot, unmanaged, current_file| {
		candidates_of = |name| match found.find_first(|c| c.name == name) {
			Ok(c) => c
			Err(_) => { name, list: [], missing: Bool.True, missing_forms: [], pages: [], rows: [] }
		}
		var_slots = scoped.map(
			|s| {
				v = s.variable
				cands = match v.name {
					Ok(name) => {
						c = candidates_of(name)
						group = if (s.any_series) c.list.keep_if(|x| Ident.same_form(x.ident.group.form, v.group.form)) else Index.in_group({ list: c.list, group: v.group })
						{ list: group, missing: c.missing or c.missing_forms.contains(v.group.form) }
					}
					Err(NoName) => { list: [], missing: Bool.True }
				}
				named = asked.picks.find_first(|p| v.uses.any(|u| u.alias == p.alias)) ?? { alias: "", selector: Latest }
				{
					id: match v.uses.first() {
						Ok(u) => u.alias
						Err(_) => ""
					},
					is_platform: v.is_platform,
					ranges: v.ranges.map(|r| r.range),
					current: highest_use(v.uses),
					hold: if (s.free and !cands.missing) Free else if (s.movable) Movable else Held,
					named: match named.selector {
						Exact(version) if s.any_series => Ok(version)
						_ => named_by_entry(v, fresh)
					},
					candidates: cands.list,
					files: v.uses.map(|u| u.file).fold([], |found_files, file| if (found_files.contains(file)) found_files else found_files.append(file)),
				}
			},
		)
		want_slots = wants.map(
			|w| {
				name = w.name ?? w.key
				list = match PickIndex.want_candidates({ name, list: candidates_of(name).list, range: w.range, form: want_form(w) }) {
					Ok(entry) => entry.list
					Err(NoCandidate) => []
				}
				{ id: w.key, is_platform: Bool.False, ranges: [w.range], current: Err(None), hold: Free, named: Err(None), candidates: list, files: w.members }
			},
		)
		fresh_slots = fresh.map(
			|row| {
				id: row.fresh.key,
				is_platform: row.fresh.is_platform,
				ranges: [row.fresh.range],
				current: Err(None),
				hold: Free,
				named: match row.fresh.selector {
					Ok(Exact(version)) => Ok(version)
					_ => Err(None)
				},
				candidates: row.list,
				files: [current_file],
			},
		)
		{
			slots: var_slots.concat(want_slots).concat(fresh_slots),
			strategy: settings.strategy,
			min_age: settings.min_age,
			exclude: settings.exclude,
			snapshot,
			unmanaged,
			second: Bool.False,
			want_slots: wants.map2(want_slots, |w, slot| { key: w.key, name: w.name ?? w.key, urls: slot.candidates.map(|c| c.url) }),
		}
	}

	## Slice 347 (CLI R-AD35 step 5, R-DI6, Design R-I5, R-I8, Q748-1, Q748-2): the candidates of a want (a key of `[dependencies]` or `[overrides]` that no header has) in `list`, the candidates of its name.
	##
	## | `form` | Candidates | Note |
	## | --- | --- | --- |
	## | `Ok(form)`: a registry, the URL form that R-AD35 step 5 chose from the R-AP1 rows | The candidates of that form (`Ident.same_form`). The release lines are not applied again: the closure answer can have only a part of a line (Registry R-AP17) | None here: the note comes from the R-AP1 rows (`Want.group`) |
	## | `Err(None)`: `direct`, `--offline` | `Index.new_entry` (the release lines). `Err(NoCandidate)`: the range admits no candidate | The note of `Index.new_entry` |
	want_candidates : { name : Str, list : List(Index.Candidate), range : Str, form : Try(Str, [None]) } -> Try({ list : List(Index.Candidate), note : Try(Str, [None]) }, [NoCandidate])
	want_candidates = |facts| match facts.form {
		Ok(form) => Ok({ list: facts.list.keep_if(|c| Ident.same_form(c.ident.group.form, form)), note: Err(None) })
		Err(None) => Index.new_entry({ name: facts.name, list: facts.list, range: facts.range }).map_ok(|e| { list: e.list, note: e.note })
	}

	## Slice 347 (CLI R-DI6, Design R-I8, Q748-3, Q748-4): the check of the wants after the index read, before any header read of a candidate. `found` are the candidates of the names.
	##
	## | # | Step |
	## | --- | --- |
	## | 1 | A want that names `owner/repo` whose newest admitted candidate is a prefixed package stops (exit 2, `Index.want_stop`). With a group (a registry): the newest admitted candidate of that form, as `choose!` does for `tln add`. Else: `Index.want_prefixed` |
	## | 2 | Each other want gets `forms_note`: the note of `Want.group` (a registry), else the note of `want_candidates` |
	want_checked : List(Vars.Want), List(ResolveBase.Candidates) -> Try(List(Vars.Want), Fail)
	want_checked = |wants, found| wants.map_try(
		|w| match w.name {
			Err(Short(_)) => Ok(w)
			Ok(name) => {
				list = found.find_first(|c| c.name == name).map_ok(|c| c.list) ?? []
				stop = match w.?group {
					Ok(group) => match Index.newest_admitted({ list: list.keep_if(|c| Ident.same_form(c.ident.group.form, group.form)), range: w.range }) {
						Ok(newest) if !newest.ident.prefix.is_empty() and name.split_on("/").len() == 2 => Ok(Index.want_stop({ from: w.from, key: w.key, name }, Index.prefixed_stop({ name, list, newest })))
						_ => Err(None)
					}
					Err(_) => Index.want_prefixed({ from: w.from, key: w.key, name, list, range: w.range })
				}
				match stop {
					Ok(text) => Err(Fail.new(Usage, text))
					Err(None) => {
						note = match w.?group {
							Ok(group) => group.note
							Err(_) => match PickIndex.want_candidates({ name, list, range: w.range, form: Err(None) }) {
								Ok(entry) => entry.note
								Err(NoCandidate) => Err(None)
							}
						}
						match note {
							Ok(text) => Ok({ ..w, forms_note: text })
							Err(None) => Ok(w)
						}
					}
				}
			}
		},
	)

	# The new names of `add`: the candidates of each (`choose!`: the URL form that the release lines give, R-DI6, Design Q746), then the kind of the newest candidate of that form (D6): `--platform` and a package, or a platform and no `--platform`, stop before the pick (R-AD32, R-AD33). The alias is
	# checked here too (R-AD14 to R-AD18). The header of the newest candidate is a fact for the pick.
	prepare! : Fx, ResolveBase.Request, ResolveBase.Loaded, List(ResolveBase.Fresh), List(ResolveBase.Candidates) => Try(ResolveBase.Prepared, Fail)
	prepare! = |fx, request, loaded, fresh, found| {
		header = ResolveBase.current_rows(loaded.members, request.project.file ?? "")
		var $rows = no_rows
		var $facts = ResolveBase.no_facts
		for f in fresh {
			cands = match found.find_first(|c| c.name == f.name) {
				Ok(c) => {
					# R-DI12: a new group with no cached page fails with exit 15, not as "no release".
					if (c.missing) return Err(Github.no_page_failure(f.name))
					c.list
				}
				Err(_) => []
			}
			got = choose!(fx, request, f, cands)?
			first = got.first
			read = got.read
			kind = match read {
				[fact] => if (fact.release.kind == Platform) Platform else Package
				_ => Package
			}
			_ = Add.decide({ selector: f.selector, chosen: { name: f.name, url: first.url, kind }, platform_flag: f.is_platform, no_pin: request.add.no_pin, as_alias: request.add.as_alias, header })?
			$rows = $rows.append({ fresh: f, list: got.list, note: got.note })
			$facts = $facts.concat(read)
		}
		Ok({ rows: $rows, facts: $facts })
	}
}

# What `choose!` gives for a new name: the candidates of its URL form, the newest admitted one with its header (`read_admitted!`), and the note of the other URL forms (R-DI6).
Chosen : { first : Index.Candidate, read : List(ResolveBase.Fact), list : List(Index.Candidate), note : Try(Str, [None]) }

# Slice 345 (R-DI6, Design Q746): the URL form of a new name, from its candidates `cands`.
#
# | Index | URL form | A bare app |
# | --- | --- | --- |
# | A registry (`f.group`) | The group that R-AD35 step 5 chose from the R-AP1 answer. The release lines are not applied to `cands`: the closure answer can have only a part of a line (R-AP17) | An app is not in the releases of a registry |
# | `direct` | The release lines of `cands` (`Index.new_entry`) | The header says it. Its whole URL form is left out and the choice is made again (Q746-2, Q746-7). When no admitted candidate is left, or only apps are, the first choice stays |
choose! : Fx, ResolveBase.Request, ResolveBase.Fresh, List(Index.Candidate) => Try(Chosen, Fail)
choose! = |fx, request, f, cands| {
	entry = match f.?group {
		Ok(group) => { list: cands.keep_if(|c| Ident.same_form(c.ident.group.form, group.form)), note: group.note }
		Err(_) => match Index.new_entry({ name: f.name, list: cands, range: f.range }) {
			Ok(found) => { list: found.list, note: found.note }
			Err(NoCandidate) => { list: [], note: Err(None) }
		}
	}
	match Index.newest_admitted({ list: entry.list, range: f.range }) {
		# Slice 263 (R-DI7, R-AD25): the header of the newest candidate that the selector admits, never a release outside the range.
		Err(None) => return Err(Add.no_release({ name: f.name, selector: f.selector, text: f.text, versions: cands.map(|c| c.ident.version) }))
		# Slice 279b (R-DI6, Q279-4, P8): `owner/repo` with no bare package stops.
		Ok(newest) if !newest.ident.prefix.is_empty() and f.name.split_on("/").len() == 2 => return Err(Fail.new(Usage, Index.prefixed_stop({ name: f.name, list: cands, newest })))
		Ok(_) => {}
	}
	got = read_admitted!(fx, request, { list: entry.list, range: f.range }, Err(None))?
	chosen = { first: got.first, read: got.read, list: got.list, note: entry.note }
	if request.index == Direct and is_bare_app(chosen) {
		rest = Index.without_form(cands, got.first.ident.group.form)
		if (Index.newest_admitted({ list: rest, range: f.range }).is_err()) return Ok(chosen)
		next = choose!(fx, request, f, rest)?
		Ok(if (is_bare_app(next)) chosen else next)
	} else {
		Ok(chosen)
	}
}

# Q746-2: the header of the newest admitted candidate is an app, and its file has no prefix.
is_bare_app : Chosen -> Bool
is_bare_app = |chosen| chosen.first.ident.prefix.is_empty() and chosen.read.any(|fact| fact.release.kind == App)

# Slice 263 (R-IX6, R-DI12, Q643): reads the header of the newest admitted candidate. Offline, a candidate with no archive in `packages/` is skipped (dropped from the list) and the next one is read.
# When all admitted candidates are skipped, the failure is that of the first one (R-FE7, Q643-1 (a)).
read_admitted! : Fx, ResolveBase.Request, { list : List(Index.Candidate), range : Str }, Try(Fail, [None]) => Try({ first : Index.Candidate, read : List(ResolveBase.Fact), list : List(Index.Candidate) }, Fail)
read_admitted! = |fx, request, facts, skipped| match Index.newest_admitted(facts) {
	Err(None) => match skipped {
		Ok(fail) => Err(fail)
		Err(None) => Err(Fail.new(Network, "no candidate"))
	}
	Ok(c) => match ResolveBase.read_releases!(fx, request, [c.url]) {
		Ok(read) => Ok({ first: c, read, list: facts.list })
		Err(fail) =>
			if request.offline and fail.missing == Ok(c.url) {
				read_admitted!(fx, request, { ..facts, list: facts.list.keep_if(|x| x.url != c.url) }, Ok(skipped ?? fail))
			} else {
				Err(fail)
			}
	}
}

# Slice 347 (Design Q748-2): the URL form of the group of a want (a registry), else `Err(None)`.
want_form : Vars.Want -> Try(Str, [None])
want_form = |w| match w.?group {
	Ok(group) => Ok(group.form)
	Err(_) => Err(None)
}

no_candidates : List(ResolveBase.Candidates)
no_candidates = []

no_lists : List({ key : Str, list : List(Index.Candidate), missing : Bool, pages : List(Str) })
no_lists = []

# The smaller of 2 copy times (R-DI12: the line names the oldest copy).
older : Try(U64, [None]), U64 -> Try(U64, [None])
older = |oldest, t| match oldest {
	Ok(old) if old <= t => Ok(old)
	_ => Ok(t)
}

# R-IX6 (slice 206 reading 9): the group forms of the `known` URLs whose name is `name` (any case), in the order of first appearance, each once.
forms_of : Str, List(Str) -> List(Str)
forms_of = |name, known| {
	lower = name.with_ascii_lowercased()
	known
		.keep_oks(Ident.of_url)
		.keep_if(|ident| (ident.name.map_ok(|n| n.with_ascii_lowercased() == lower) ?? Bool.False))
		.map(|ident| ident.group.form)
		.fold([], |found, form| if (found.contains(form)) found else found.append(form))
}

# D7, R-C7: a version that `add X@1.2.3` names for a new entry is named for the variable of that group too: it may move to it, and `min-release-age` does not hide it.
named_by_entry : Vars.Var, List(ResolveBase.FreshRow) -> Try(Str, [None])
named_by_entry = |v, rows| match rows.find_first(|row| v.name == Ok(row.fresh.name) and v.is_platform == row.fresh.is_platform) {
	Ok({ fresh: { selector: Ok(Exact(version)), .. }, .. }) => Ok(version)
	_ => Err(None)
}

# The use with the highest version: its URL is the value that the header holds now (R-C9).
highest_use : List({ file : Str, alias : Str, url : Str, version : Str }) -> Try(Str, [None])
highest_use = |uses| match uses {
	[] => Err(None)
	[first, .. as rest] => Ok(
		rest.fold(
			first,
			|best, u| match (Semver.parse(u.version), Semver.parse(best.version)) {
				(Ok(a), Ok(b)) => if (a.order_relative_to(b) == After) u else best
				_ => best
			},
		).url,
	)
}

no_rows : List(ResolveBase.FreshRow)
no_rows = []
