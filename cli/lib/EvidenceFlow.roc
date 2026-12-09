import records.Closure as Wire
import Base
import Closure
import Compiler
import Db
import Evidence
import Facts
import Fail
import Fx
import Github
import Ident
import Install
import Matrix
import Pin
import Roots
import ResolveBase
import ResolveSelect
import SafeRoc
import Text
import UnitFlow

## Command code (part C) of the evidence of `tln why` (slice 032b, E1 to E3, R-EF1, R-EF3, R-CM7, R-PH12). The pure decisions are in `Evidence`. `Why.run!` calls `blocks!` after the answers (`Why.answers`) and before the output.
## The calls, in order (the L2 cases `evidence/ev1-why` and `ev2-no-compiler` fix them). Nothing is written, nothing is downloaded and no probe runs:
##
## | Step | Does | Rule |
## | --- | --- | --- |
## | 1 | The compiler of each member, once for each member file: the `roc:` pin of its header (rank 3, the answer of the user for R-SO20: the pin wins), else `ROC_TOOLCHAIN` (rank 2, `Compiler.toolchain_of`), else `ResolveSelect.peek!` (ranks 4 to 7, with the `roc` on `PATH` from `Install.compiler!`, asked at most once for the run). `Err(None)`: no compiler, so no block for that member and no further call for it. A member with a pin or `ROC_TOOLCHAIN` makes no call for this step | E1, R-SO2, R-SO3, R-SO7, R-PH7 |
## | 2 | A member whose package is not a `Release` row (a path file, a foreign URL) has no hash: it has a compiler in the block, no line and no further call | R-H4 |
## | 3 | One `read_files!` of `<pkgs>/<hash>/main.roc` for each package that is shown with a compiler (none when there is none): `Evidence.pin_of`. An unreadable file is no pin | E3, R-EF1 rank 3 |
## | 4 | One `Facts.load!` (one `db_query!` with `Facts(keys)`) for the keys (hash, compiler, `any`) of the packages that are shown with a compiler (none when there is none). A busy or failing db: the warning of R-CC8 on stderr and no local row. `TooNew` is the failure (exit 19) | E2, R-CC8, R-TF3 |
## | 5 | Slice 068, rank 4 (R-DI8, R-EF1): one `read_files!` of `Github.hint_file` for each package that is shown with a compiler and has a `Github.hint_ref` and a `Github.hint_file` that is `Ok` (the paths in the order of the packages, the same file once). No such package: no call. The text of a file that is there is `Github.hint` of status 200 and that text, so `hint` is `Ok(id)`; a missing, unreadable or empty file, and a text with no id, is `Err(None)`. No request, never: `why` makes no index call (R-DI1, E3) | E3, R-DI8 |
## | 6 | A package with a `Local` fail that has modules: the scan of the used modules of its member (`UnitFlow.scan_in!`: one `read_files!` for each level. The text of the member is the one that the load read, so the member file is not read again) and `Evidence.ignored` with the empty baseline. Each entry is a note (`Evidence.note`). No fail row: no call | E5, R-UM1 |
## | 7 | `Evidence.of_pair` for each package, the block | R-EF3 |
##
## Slice 206e3 (Design Q499, R-EF1 ranks 2 and 6, R-EF3, R-AL8): with an `Answer` index (`Why` sent the closure query), step 3 takes the pin of a hash that the answer has from its artifact record (`roc_pin`, no read), step 7 is `Evidence.of_all` with the rank 2 rows of the answer on the compiler (`Matrix.rows`) and its `hints` (rank 6), and the block notes get `Evidence.differ` after the unit-fail notes.
##
## Wiring of the slice (the same table):
##
## | File | Change |
## | --- | --- |
## | `Ls.walk!` | A new public `Ls.walk_full!` that gives `{ closures, request, loaded }` (the `ResolveBase.Request` and the `ResolveBase.Loaded` of the walk). `walk!` calls it and keeps its signature |
## | `ResolveSelect` | A new public `peek!` : `Fx, ResolveBase.Request, ResolveBase.Loaded => Try(Str, [None])`: the steps 2 to 4 of `choose!` (the lists of the installed compilers and `Compiler.select`, one private function that `choose!` calls too) and the id, with no `ranged!` (no download). `NoCompiler` and `NoneInRange` are `Err(None)` |
## | `Why.run!` | `Ls.walk_full!` (with `notes` false), `answers`, `EvidenceFlow.blocks!`, then `Why.show` for the text or `Why.shown_data` for `--json` |
## | `UnitFlow` | A new public `scan_in!` that takes `{ roots, member : { file, kind, text }, walked }`. `scan!` calls it and keeps its signature |
## | `UnitFlow.verdict!` | The result also has `ignored : List(Evidence.Ignored)`: `Evidence.ignored` of the nodes, the facts of the round, the baseline and the scan (`[]` when `used` is `Err(NotScanned)`) |
## | `Ladder` (`probe_in_copy!`, `probe_in_place!`) | After the lines of the check and of the build, one line `note: <Evidence.note>` for each entry of `verdict.ignored` (`compiler` is `ctx.held`). So the summary of `install`, `add`, `update`, `upgrade`, `verify` and `remove` has the notes after the build line, in `data.notes` too (E5) |
EvidenceFlow :: [].{

	## A package that `why` shows: the `file` of its member, the closure of the member and the row of the package.
	Shown : { file : Str, walked : Closure.Walked, target : Closure.Row }

	## The block of each package, in the order of `shown`. See the table above.
	blocks! : Fx, { request : ResolveBase.Request, loaded : ResolveBase.Loaded }, List(EvidenceFlow.Shown) => Try(List(Evidence.Block), Fail)
	blocks! = |fx, ctx, shown| {
		files = unique(shown.map(|s| s.file))
		compilers = safe_of(ctx, compilers_of!(fx, ctx, files))
		items = shown.map(
			|s| {
				compiler = compilers.find_first(|c| c.file == s.file).map_ok(|c| c.compiler) ?? Err(None)
				hash = if (s.target.kind == Release) Ident.of_url(s.target.id).map_ok(|i| i.hash).map_err(|_| NoHash) else Err(NoHash)
				{ shown: s, compiler, hash }
			},
		)
		active = items.keep_oks(|item| active_of(item))
		answer = match ctx.request.index {
			Answer(a) => Ok(a.answer)
			_ => Err(None)
		}
		pins = pins_with!(fx, ctx.request.roots.pkgs, answer, unique(active.map(|a| a.hash)))
		keys = active.map(|a| { hash: a.hash, nightly: a.compiler, target: "any" }).fold([], |found, key| if (found.contains(key)) found else found.append(key))
		facts = Facts.load!(fx, { roots: ctx.request.roots, keys })?
		hints = hints_of!(fx, ctx.request.roots, active)
		lines_of = |a| {
			pin = pins.find_first(|(h, _)| h == a.hash).map_ok(|(_, found_pin)| found_pin) ?? Err(NoPin)
			hint = hints.find_first(|(h, _)| h == a.hash).map_ok(|(_, found_hint)| found_hint) ?? Err(None)
			match answer {
				Ok(got) => Evidence.of_all({ hash: a.hash, compiler: a.compiler, facts, pin, hint, rows: Matrix.rows({ runs: got.runs, nearest: got.nearest, domain: [{ id: a.compiler, published_at: 0, asset: Err(NoAsset) }] }), shared: got.hints })
				Err(None) => Evidence.of_pair({ hash: a.hash, compiler: a.compiler, facts, pin, hint })
			}
		}
		failing = active.keep_if(|a| lines_of(a).any(|l| l.source == Local and l.result == Fail and !l.modules.is_empty()))
		scans = scans_of!(fx, ctx, { failing, shown })
		Ok(
			items.map(
				|item| match (item.compiler, item.hash) {
					(Ok(compiler), Ok(hash)) => {
						a = { file: item.shown.file, hash, compiler }
						used = scans.find_first(|scan| scan.file == a.file).map_ok(|scan| scan.used)
						unit_notes = match used {
							Ok(found) => Evidence.ignored({ hashes: [hash], facts, nightly: compiler, baseline: [], used: found }).map(|e| Evidence.note({ path: e.path, compiler }))
							Err(_) => []
						}
						lines = lines_of(a)
						notes = unit_notes.concat(Evidence.differ({ compiler, lines }))
						safe = compilers.find_first(|c| c.file == a.file).map_ok(|c| c.safe) ?? Err(None)
						{ compiler: item.compiler, lines, notes, safe }
					}
					_ => { compiler: item.compiler, lines: [], notes: [], safe: Err(None) }
				},
			),
		)
	}
}

# A package that `why` shows with a compiler and a hash (steps 2 to 7).
Active : { file : Str, hash : Str, compiler : Str, url : Str }

active_of : { shown : EvidenceFlow.Shown, compiler : Try(Str, [None]), hash : Try(Str, [NoHash]) } -> Try(Active, [Skip])
active_of = |item| match (item.compiler, item.hash) {
	(Ok(compiler), Ok(hash)) => Ok({ file: item.shown.file, hash, compiler, url: item.shown.target.id })
	_ => Err(Skip)
}

unique : List(Str) -> List(Str)
unique = |texts| texts.fold([], |found, text| if (found.contains(text)) found else found.append(text))

# Slice 277c (A21, Q277-6 (a), U4): with the setting `safe-roc` on, the compiler of a member is its twin (`SafeRoc.held`: no list, no download), with the line of `Evidence.safe_line`.
# A release (no twin) and a compiler that `ROC_TOOLCHAIN` names stay as they are: `why` only reads.
safe_of : { request : ResolveBase.Request, loaded : ResolveBase.Loaded }, List({ file : Str, compiler : Try(Str, [None]), rank : Base.Rank }) -> List({ file : Str, compiler : Try(Str, [None]), safe : Try(Str, [None]) })
safe_of = |ctx, found| {
	switch = SafeRoc.switch({ env: SafeRoc.env_of(ctx.request.downloads.env), config: ctx.loaded.config.safe_roc })
	found.map(
		|c| match c.compiler {
			Ok(id) if switch.on => match SafeRoc.held({ on: Bool.True, source: switch.source, host: "", id, from: c.rank }) {
				Ok(done) if done.id != id => {
					line = Evidence.safe_line({ twin: done.id, plain: id, source: Base.rank_text({ id, rank: c.rank }), from: switch.source })
					{ file: c.file, compiler: Ok(done.id), safe: Ok(line) }
				}
				_ => { file: c.file, compiler: c.compiler, safe: Err(None) }
			}
			_ => { file: c.file, compiler: c.compiler, safe: Err(None) }
		},
	)
}

# Step 1: the pin of the header of the member, else `ROC_TOOLCHAIN` (a bad value is no value, Q2), else `ResolveSelect.peek!`. The `roc` on `PATH` is asked at most once.
# Slice 277c: `rank` is the rank of the id (`Picked` with no compiler).
compilers_of! : Fx, { request : ResolveBase.Request, loaded : ResolveBase.Loaded }, List(Str) => List({ file : Str, compiler : Try(Str, [None]), rank : Base.Rank })
compilers_of! = |fx, ctx, files| {
	toolchain = match Compiler.toolchain_of(ctx.request.downloads.env) {
		Ok(found) => found
		Err(_) => Err(Unset)
	}
	# Slice 206e3b (Design Q521, R-WS4): the pins of the members that agree are the pin of the workspace: a member with no pin holds it too.
	pins = ctx.loaded.members.keep_oks(|m| m.locked.roc)
	shared = match pins {
		[first, .. as rest] => if (rest.all(|id| Pin.same_id(id, first))) Ok(first) else Err(NoPin)
		[] => Err(NoPin)
	}
	var $request = ctx.request
	var $asked = Bool.False
	var $found = []
	for file in files {
		pin = match ctx.loaded.members.find_first(|m| m.file == file) {
			Ok(member) => member.locked.roc
			Err(_) => Err(NoPin)
		}
		(compiler, rank) = match (pin, shared, toolchain) {
			(Ok(id), _, _) => (Ok(id), Pin)
			(Err(NoPin), Ok(id), _) => (ResolveSelect.peek_pin!(fx, ctx.request, ctx.loaded, id), Pin)
			(Err(NoPin), Err(NoPin), Ok(id)) => (Ok(id), Env)
			(Err(NoPin), Err(NoPin), Err(Unset)) => {
				if !$asked {
					$request = { ..$request, compiler: Install.compiler!(fx, ctx.request.roots, Ok(ctx.request.project), Bool.False) }
					$asked = Bool.True
				}
				match ResolveSelect.peek_rank!(fx, $request, ctx.loaded) {
					Ok(sel) => (Ok(sel.id), base_rank(sel.rank))
					Err(None) => (Err(None), Picked)
				}
			}
		}
		$found = $found.append({ file, compiler, rank })
	}
	$found
}

base_rank : Compiler.Rank -> Base.Rank
base_rank = |rank| match rank {
	Argument => Argument
	Env => Env
	Range => Range
	VersionFile => VersionFile
	Default => Default
	Newest => Newest
	Path => Path
}

# Step 3 with a registry (slice 206e3, R-AL8 source 2, Design Q499): the `roc_pin` of the artifact record of the answer for each hash that the answer has (no read), then `pins_of!` for the other hashes.
pins_with! : Fx, Str, Try(Wire.Answer, [None]), List(Str) => List((Str, Try(Str, [NoPin])))
pins_with! = |fx, pkgs, answer, hashes| match answer {
	Ok(got) => {
		recorded = hashes.keep_oks(|hash| got.artifacts.find_first(|r| r.hash == hash).map_ok(|r| (hash, r.roc_pin.map_err(|_| NoPin))))
		rest = hashes.keep_if(|hash| !recorded.any(|(h, _)| h == hash))
		recorded.concat(pins_of!(fx, pkgs, rest))
	}
	Err(None) => pins_of!(fx, pkgs, hashes)
}

# Step 3: the `roc:` pin of the header of each package (one `read_files!`). An unreadable file is no pin.
pins_of! : Fx, Str, List(Str) => List((Str, Try(Str, [NoPin])))
pins_of! = |fx, pkgs, hashes| if hashes.is_empty() {
	[]
} else {
	paths = hashes.map(|hash| Text.join(Text.join(pkgs, hash), "main.roc"))
	hashes.map2(
		paths.map2(fx.read_files!(paths), |path, read| (path, read)),
		|hash, (path, read)| (
			hash,
			match read {
				Ok(text) => Evidence.pin_of({ path, text })
				Err(_) => Err(NoPin)
			},
		),
	)
}

# Step 5: the cached `.roc-version` of each package that has a GitHub release URL (one `read_files!`, the same path once, none for no path). No request, never (R-DI1).
hints_of! : Fx, Roots, List(Active) => List((Str, Try(Str, [None])))
hints_of! = |fx, roots, active| {
	refs = active.keep_oks(
		|a| match Github.hint_ref(a.url) {
			Ok(found) => Github.hint_file({ roots, owner: found.owner, repo: found.repo, tag: found.tag }).map_ok(|path| (a.hash, path)).map_err(|_| Skip)
			Err(_) => Err(Skip)
		},
	)
	paths = unique(refs.map(|(_, path)| path))
	if paths.is_empty() {
		[]
	} else {
		reads = paths.map2(fx.read_files!(paths), |path, read| (path, read))
		refs.map(
			|(hash, path)| (
				hash,
				match reads.find_first(|(p, _)| p == path) {
					Ok((_, Ok(text))) => match Github.hint({ status: 200, body: text }) {
						Ok(id) => Ok(id)
						Err(_) => Err(None)
					}
					_ => Err(None)
				},
			),
		)
	}
}

# Step 6: the used modules of each member that has a package with a fail that names modules (one scan for each member file).
scans_of! : Fx, { request : ResolveBase.Request, loaded : ResolveBase.Loaded }, { failing : List(Active), shown : List(EvidenceFlow.Shown) } => List({ file : Str, used : List({ hash : Str, path : Str }) })
scans_of! = |fx, ctx, run| {
	var $scans = []
	for file in unique(run.failing.map(|a| a.file)) {
		member = ctx.loaded.members.find_first(|m| m.file == file)
		header = ctx.loaded.headers.find_first(|h| h.path == file)
		match (member, header, run.shown.find_first(|s| s.file == file)) {
			(Ok(m), Ok(h), Ok(s)) => {
				walked = s.walked
				$scans = $scans.append({ file, used: UnitFlow.scan_in!(fx, { roots: ctx.request.roots, member: { file, kind: m.locked.kind, text: h.text }, walked }) })
			}
			_ => {}
		}
	}
	$scans
}
