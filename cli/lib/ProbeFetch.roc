import Fail
import Fetch
import Fx
import Locked
import Probe
import Roots
import Start
import Text
import Units

## Slice 264 (Design Q644, R-FE1, R-FE4, R-AL4, R-PP2, R-P3, R-EC18). Command code over `Fx`: the packages that a unit probe needs, and the unit probes that cannot start. The decisions are in `Units` (`absent`, `unstarted`, `did_not_start`).
##
## | Function | Calls | Rule |
## | --- | --- | --- |
## | `fetch!` | `Fetch.packages!` for the URLs (one call: `random`, `list_dirs` of `<pkgs>`, and a download for a dir that is missing), `unbundler: Program(run.program)`.  | R-FE1, R-FE4, R-DA5 |
## | `probes!` | The probes, one call. A probe that did not start: one `list_dirs!` of `<pkgs>` (the check of the path, never on the normal path). A missing package dir with a URL: `fetch!` again once, the probe starts again, and a second failure is `Units.did_not_start`. A package dir that is there: one `list_dirs!` of the dir of the program. A missing program: `Units.did_not_start`, no second install | Q644, R-P3, R-EC18 |
ProbeFetch :: [].{

	## `program` is the compiler that starts the probes (it runs `roc unbundle`, R-FE4 row 1). `downloader` and `offline` are the facts of the request.
	Run : { roots : Roots, offline : Bool, downloader : [Auto, Curl, Wget, Bad(Str)], program : Str }

	## Slice 265: the fetch record of a run. `offline` and `downloader` come from `downloads` (`downloader` left out: `Auto`). `program` is the compiler that runs `roc unbundle`.
	run_of : { roots : Roots, downloads : Start.Downloads, program : Str } -> ProbeFetch.Run
	run_of = |facts| { roots: facts.roots, offline: facts.downloads.offline, downloader: facts.downloads.?downloader ?? Auto, program: facts.program }

	## One unit probe. `url` is the release URL of the package (`""`: not known, so no second fetch). `compiler` is the name of the compiler in the text of a failure.
	Entry : { node : Units.Node, url : Str, spec : Probe.Spec, compiler : Str }

	## R-FE1, R-FE2, R-FE7 (manager ruling D1): one `list_dirs!` of `<pkgs>`, `Units.absent` for the nodes of the entries, and `Fetch.packages!` only when at least one dir is absent (then for the absent ones). A round with all dirs there adds that one call.
	## The first failure in the order of the URLs is the failure (`--offline` and a missing dir: `Fetch.offline_missing`, exit 15).
	fetch! : Fx, ProbeFetch.Run, List(ProbeFetch.Entry) => Try({}, Fail)
	fetch! = |fx, run, entries| fetch_needs!(fx, run, entries.map(|e| { node: e.node, url: e.url }))

	## Slice 265 (R-BL7, R-FE1): a package that a run needs in `packages/`, with its release URL.
	Need : { node : Units.Node, url : Str }

	## Slice 265 (R-BL7, Q-C answer (a)): the walk step. The release entries of a parsed header (`rows`) whose hash is not in `seen`, once each, in the order of the rows. A cycle or a repeat gives no entry, so the walk ends.
	unseen : { rows : List(Locked.Row), seen : List(Str) } -> List(ProbeFetch.Need)
	unseen = |facts| facts.rows
		.keep_oks(
			|row| match row.what {
				Release(ident) => Ok({ node: { hash: ident.hash, name: ident.name ?? row.alias, version: ident.version, is_platform: row.is_platform }, url: ident.url })
				_ => Err(NotRelease)
			},
		)
		.fold([], |found, need| if (facts.seen.contains(need.node.hash) or found.any(|f| f.node.hash == need.node.hash)) found else found.append(need))

	## Slice 265 (R-BL7, Q-C answer (a)): the walk step. `level` are the needs of one level, `listing` is the one `list_dirs!` of `<pkgs>` of the walk. `present` have a dir, `gone` have none (in the order of `level`).
	split_level : { level : List(ProbeFetch.Need), listing : List({ name : Str, is_dir : Bool, mtime : U64 }) } -> { present : List(ProbeFetch.Need), gone : List(ProbeFetch.Need) }
	split_level = |facts| {
		missing = Units.absent({ nodes: facts.level.map(|n| n.node), listing: facts.listing })
		gone = facts.level.keep_if(|n| missing.any(|m| m.hash == n.node.hash))
		{ present: facts.level.keep_if(|n| !gone.any(|g| g.node.hash == n.node.hash)), gone }
	}

	## The one `list_dirs!` of `<pkgs>` of a walk (a dir that cannot be read is an empty listing).
	listing! : Fx, ProbeFetch.Run => List({ name : Str, is_dir : Bool, mtime : U64 })
	listing! = |fx, run| pkgs_listing!(fx, run)

	## `Fetch.packages!` for the needs whose dir is gone (`--offline`: exit 15). No need, no call.
	fetch_gone! : Fx, ProbeFetch.Run, List(ProbeFetch.Need) => Try({}, Fail)
	fetch_gone! = |fx, run, gone| fetch_urls!(fx, run, gone.map(|n| n.url))

	## `fetch!` for packages with no probe entry (the baseline fetch of the header closure, R-BL7). One `list_dirs!` of `<pkgs>`, and `Fetch.packages!` only for the absent ones. No need, no call.
	fetch_needs! : Fx, ProbeFetch.Run, List(ProbeFetch.Need) => Try({}, Fail)
	fetch_needs! = |fx, run, needs| {
		if (needs.is_empty()) return Ok({})
		gone = Units.absent({ nodes: needs.map(|n| n.node), listing: pkgs_listing!(fx, run) })
		fetch_urls!(fx, run, needs.keep_if(|n| gone.any(|g| g.hash == n.node.hash)).map(|n| n.url))
	}

	## Slice 265 (Q644, R-EC18): true when the program of a compiler is in its dir. One `list_dirs!` of the dir. A dir that cannot be read counts as a program that is there (the failure is then another one).
	program_here! : Fx, Str => Bool
	program_here! = |fx, program| match fx.list_dirs!([Text.dir_of(program)]) {
		[Ok(entries)] => entries.any(|e| e.name == Text.last_segment(program))
		[Err(NotFound)] => Bool.False
		_ => Bool.True
	}

	## Q644: the output of `lead` (not retried) and of the entries. `probe!` runs a list of specs (`UnitFlow.probes!`). The result has the outputs of `lead`, then those of the entries, in order.
	probes! : Fx, ProbeFetch.Run, (List(Probe.Spec) => List(Probe.Output)), { lead : List(Probe.Spec), entries : List(ProbeFetch.Entry) } => Try(List(Probe.Output), Fail)
	probes! = |fx, run, probe!, facts| {
		first = probe!(facts.lead.concat(facts.entries.map(|e| e.spec)))
		n = facts.lead.len()
		if (first.len() != n + facts.entries.len()) return Ok(first)
		settled = settle!(fx, run, probe!, { entries: facts.entries, outputs: first.drop_first(n) })?
		Ok(first.take_first(n).concat(settled))
	}
}

Listing : List({ name : Str, is_dir : Bool, mtime : U64 })

# The entries that did not start.
unstarted_of : List(ProbeFetch.Entry), List(Probe.Output) -> List(ProbeFetch.Entry)
unstarted_of = |entries, outputs| {
	nodes = Units.unstarted({ nodes: entries.map(|e| e.node), outputs })
	entries.keep_if(|e| nodes.any(|n| n.hash == e.node.hash))
}

# One `list_dirs!` of the packages dir. A dir that cannot be read is an empty listing (every package is absent).
pkgs_listing! : Fx, ProbeFetch.Run => Listing
pkgs_listing! = |fx, run| match fx.list_dirs!([run.roots.pkgs]) {
	[Ok(entries)] => entries
	_ => []
}

settle! : Fx, ProbeFetch.Run, (List(Probe.Spec) => List(Probe.Output)), { entries : List(ProbeFetch.Entry), outputs : List(Probe.Output) } => Try(List(Probe.Output), Fail)
settle! = |fx, run, probe!, facts| {
	bad = unstarted_of(facts.entries, facts.outputs)
	if (bad.is_empty()) return Ok(facts.outputs)
	listing = pkgs_listing!(fx, run)
	gone = Units.absent({ nodes: bad.map(|e| e.node), listing })
	if gone.is_empty() {
		# The dirs of the packages are there: the program of the compiler is the next path to check.
		check_program!(fx, bad, facts.outputs)
	} else {
		# `--offline`: nothing is fetched, so a package dir that is gone goes straight to the Q644 stop (no second fetch).
		again = if (run.offline) [] else bad.keep_if(|e| e.url != "" and gone.any(|g| g.hash == e.node.hash))
		if again.is_empty() {
			# No URL, or `--offline`: no second fetch.
			first = bad.find_first(|e| gone.any(|g| g.hash == e.node.hash))
			match first {
				Ok(entry) => Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: Text.join(run.roots.pkgs, entry.node.hash), cause: Package }))
				Err(_) => Ok(facts.outputs)
			}
		} else {
			fetch_absent!(fx, run, again)?
			second = probe!(again.map(|e| e.spec))
			if (second.len() != again.len()) return Ok(facts.outputs)
			merged = merge(facts.entries, facts.outputs, again, second)
			bad2 = unstarted_of(again, second)
			if bad2.is_empty() {
				Ok(merged)
			} else {
				gone2 = Units.absent({ nodes: bad2.map(|e| e.node), listing: pkgs_listing!(fx, run) })
				match bad2.find_first(|e| gone2.any(|g| g.hash == e.node.hash)) {
					Ok(entry) => Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: Text.join(run.roots.pkgs, entry.node.hash), cause: Package }))
					Err(_) => check_program!(fx, bad2, merged)
				}
			}
		}
	}
}

# The outputs with the second outputs in the place of the first ones of `again` (the same entries, the same order).
merge : List(ProbeFetch.Entry), List(Probe.Output), List(ProbeFetch.Entry), List(Probe.Output) -> List(Probe.Output)
merge = |entries, outputs, again, second| entries.map2(outputs, |entry, output| (entry, output)).fold(
	{ out: [], rest: second },
	|acc, (entry, output)| if again.any(|a| a.node.hash == entry.node.hash and a.spec.compiler == entry.spec.compiler) and Units.unstarted({ nodes: [entry.node], outputs: [output] }).len() == 1 {
		match acc.rest {
			[next, .. as later] => { out: acc.out.append(next), rest: later }
			[] => { out: acc.out.append(output), rest: [] }
		}
	} else {
		{ out: acc.out.append(output), rest: acc.rest }
	},
).out

# Q644: the program of the compiler of a probe that did not start. One `list_dirs!` of its dir. A program that is not there is the failure (no second install). Else the outputs stay (the text of `Units.results`).
check_program! : Fx, List(ProbeFetch.Entry), List(Probe.Output) => Try(List(Probe.Output), Fail)
check_program! = |fx, bad, outputs| match bad.first() {
	Err(_) => Ok(outputs)
	Ok(entry) => {
		program = entry.spec.program
		if (ProbeFetch.program_here!(fx, program)) Ok(outputs) else Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: program, cause: Program(entry.spec.compiler) }))
	}
}

# `Fetch.packages!` for the entries whose dir is known absent (the URLs with no text only). No entry, no call.
fetch_absent! : Fx, ProbeFetch.Run, List(ProbeFetch.Entry) => Try({}, Fail)
fetch_absent! = |fx, run, entries| fetch_urls!(fx, run, entries.map(|e| e.url))

# `Fetch.packages!` for the URLs (the ones with no text, once each). No URL, no call.
fetch_urls! : Fx, ProbeFetch.Run, List(Str) => Try({}, Fail)
fetch_urls! = |fx, run, all| {
	urls = all.keep_if(|url| url != "").fold([], |found, url| if (found.contains(url)) found else found.append(url))
	if (urls.is_empty()) return Ok({})
	results = Fetch.packages!(fx, { roots: run.roots, urls, offline: run.offline, unbundler: Program(run.program), downloader: run.downloader })
	for result in results {
		match result {
			Err(fail) => return Err(fail)
			Ok(_) => {}
		}
	}
	Ok({})
}
