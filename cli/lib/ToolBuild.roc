import Args
import BinRecord
import Clock
import ConfigToml
import Del
import DelFlow
import Fail
import Fx
import Ident
import Item
import Launch
import Locked
import Net
import Probe
import Release
import Roots
import Setup
import SetupIo
import Temp
import Text
import ToolCompiler
import ToolCompilerFlow
import ToolInstall
import ToolsJson
import WaitFlow

## Steps 7b and 10 to 13 of `tln tool install` (slice 047, cut from `ToolFlow` as the slice file plans): one build attempt, the install under the lock of `tools.json`, the check of the bin dir entry. Command code over `Fx`. `ToolFlow` gathers the facts and calls `ToolCompilerFlow.choose!` with `attempt!`, then `finish!`.
## The calls, in order: the rows 7b and 10 to 13 of the table of `ToolFlow`.
ToolBuild :: [].{

	# What the command did, as `ToolInstall.report` and `ToolInstall.data` need it.
	Done : { how : ToolInstall.How, key : Str, name : Str, version : Str, bin : Str, built : Try({ url : Str, nightly : Str, target : Str, sha256 : Str, entry : [HardLink, Copy] }, [None]) }

	# What steps 2 to 5 found. `file` is the name of the binary file and of the bin dir entry (R-ST15).
	## Slice 260 (Design Q639): `real` is the real clock (`Fx.clock!`), for the age of a cached release list page (R-DI2). A flow that does not set it uses `now`. `now` is `TALON_NOW` when it is set.
	## Slice 294 (R-HF1): `look` is the look of the build when the command knows it already (several builds in one command ask the terminal once). Left out or `Unknown`: the build asks (`WaitFlow.look_read!`).
	## Slice 296 (R-T30 step 2, R-AP4): `origin` is the registry of the compat read of the app hash (`ToolFlow.origin_for`). Left out or `Err(None)`: no read (`direct`, `--offline`, a git source).
	Facts : { env : List((Str, Str)), roots : Roots, net : Net.Settings, now : U64, os : Setup.Os, bin : Str, target : Str, entries : List(ToolsJson.Entry), min_age : U64, exclude : List(Str), probe_timeout : U64, name : Str, key : Str, file : Str, selected : Str, real ?: U64, look ?: [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], origin ?: Try(Str, [None]) }

	# The app that step 8 chose (slice 048: a release bundle or a git source). `version` is the text of the reports (`1.1.0`, `git main@dd03c09e`), `url` the bundle (for a git source the archive), `hash` the closure of the evidence (the hash of the bundle, or the commit),
	# `dir` the dir that the build runs in, `source` and `path` what `tools.json` records, then the `roc:` pin, the platform entry and the hashes of the release URL entries of the header (D13).
	# Slice 338 (R-FE4, R-SO24 case 3, Design Q742 item 1): `unpacked` is the compiler that the fetch of the bundle or of its platform downloaded for `roc unbundle` (it became `default-roc`). Left out: none.
	Bundle : { version : Str, url : Str, hash : Str, dir : Str, source : ToolsJson.Source, path : Try(Str, [None]), pin : Try(Str, [NoPin]), pf : Try(Str, [None]), hashes : List(Str), unpacked ?: Try(Str, [None]) }

	# Step 10: one build attempt in its own temp dir. A build that does not pass, or a failed call, deletes the temp dir (R-CC2). The passed attempt keeps it for the install.
	attempt! : Fx, Args, Facts, Bundle, { id : Str, first : Bool } => Try(ToolCompiler.Attempt, Fail)
	attempt! = |fx, args, facts, bundle, req| {
		hex = Temp.hex(fx.random!())
		base = ToolInstall.layout({ roots: facts.roots, bin: facts.bin, os: facts.os, key: facts.file.drop_suffix(".exe"), hash: bundle.hash, hex })
		layout = { ..base, dir: bundle.dir }
		result = build_in!(fx, args, facts, { bundle, req, layout })
		passed = match result {
			Ok(done) => match done.class {
				Pass => Bool.True
				_ => Bool.False
			}
			Err(_) => Bool.False
		}
		if !passed {
			_ = fx.delete!([layout.temp])
		}
		result
	}

	# Slice 049 (`tln x`, R-X1): the attempt that option 2 passed, else one build with the chosen compiler. A `Pass` keeps its temp dir for the caller (`finish!` installs it, `XFlow` writes an `x` entry). An attempt that does not pass has deleted its temp dir (`attempt!`).
	## Slice 294 (R-DA11, R-HF1): the look of a tool build: the flags of the command, the terminal (`tty!`) and the setting `progress`.
	look_of! : Fx, Args, Facts => [Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })]
	look_of! = |fx, args, facts| WaitFlow.look_read!(fx, WaitFlow.flags(Ok(WaitFlow.wait_of(args)), facts.env), facts.roots)

	built! : Fx, Args, Facts, Bundle, ToolCompilerFlow.Chosen => Try(ToolCompiler.Attempt, Fail)
	built! = |fx, args, facts, bundle, chosen| match chosen.passed {
		Ok(layout) => Ok({ class: Pass, errors: [], layout })
		Err(None) => {
			attempt = attempt!(fx, args, facts, bundle, { id: chosen.id, first: chosen.first })?
			# Slice 315 (U8): the line of a tool with no `roc:` pin comes after the build, also for a release that this command downloaded.
			match (attempt.class, chosen.?line) {
				(Pass, Ok(line)) => fx.err!("${line}\n")
				_ => {}
			}
			Ok(attempt)
		}
	}

	# Steps 11 to 13: the attempt that option 2 passed, else one build with the chosen compiler. Then the install under the lock for the last step only (R-CC6). The temp dir goes also after a failure (R-CC2).
	finish! : Fx, Args, Facts, Bundle, ToolCompilerFlow.Chosen => Try(Done, Fail)
	finish! = |fx, args, facts, bundle, chosen| finish_checked!(fx, args, facts, bundle, chosen, |_| Ok({}))

	# Slice 075 (R-S3): as `finish!`, and `check!` runs on the output file of a passed build, before the lock and before any write. A failed check deletes the temp dir (R-CC2) and ends the command: the old files stay.
	finish_checked! : Fx, Args, Facts, Bundle, ToolCompilerFlow.Chosen, (Str => Try({}, Fail)) => Try(Done, Fail)
	finish_checked! = |fx, args, facts, bundle, chosen, check!| {
		attempt = built!(fx, args, facts, bundle, chosen)?
		ctx = { facts, bundle, id: chosen.id, layout: attempt.layout }
		match attempt.class {
			Pass => match check!(attempt.layout.output) {
				Ok(_) => {
					result = fx.locked!(Roots.item(facts.roots, Item.ToolsJson), || install!(fx, ctx))
					_ = fx.delete!([attempt.layout.temp])
					result
				}
				Err(fail) => {
					_ = fx.delete!([attempt.layout.temp])
					Err(fail)
				}
			}
			class => Err(build_failure(ctx, class, attempt.errors))
		}
	}

	# Step 12 (R-ST7, R-CC1; slice 049: also the take-over of an `x` entry): the bin dir entry is a hard link to the binary, else a copy, at a temp name, then a rename.
	link_entry! : Fx, ToolInstall.Layout => Try([HardLink, Copy], Fail)
	link_entry! = |fx, lay| {
		form = match fx.hard_link!({ from: lay.data_file, to: lay.entry_tmp }) {
			Ok(_) => HardLink
			Err(_) => match fx.copy_file!({ from: lay.data_file, to: lay.entry_tmp }) {
				Ok(_) => Copy
				Err(err) => return Err(SetupIo.dropped!(fx, lay.entry_tmp, "cannot make ${lay.entry}: ${Str.inspect(err)}"))
			}
		}
		match fx.rename!({ from: lay.entry_tmp, to: lay.entry }) {
			Ok(_) => Ok(form)
			Err(err) => Err(SetupIo.dropped!(fx, lay.entry_tmp, "cannot make ${lay.entry}: ${Str.inspect(err)}"))
		}
	}

	# Slice 078b: where the text of `tools.json` comes from. `Fresh`: the check before the download has no text, so it reads the file when it needs the record. `Text`: the step under the lock read the text already, so there is no new call.
	Known : [Fresh, Text(Try(Str, [NotFound]))]

	# Steps 7b and 12 (R-ST6, R-ST11): may the bin dir entry be written? The same check runs before the download and again under the lock.
	entry_verdict! : Fx, Facts, ToolBuild.Known => Try({}, Fail)
	entry_verdict! = |fx, facts, known| match ToolBuild.entry_state!(fx, facts, known)? {
		Make => Ok({})
		Foreign => Err(ToolInstall.foreign_failure(Text.join(facts.bin, facts.file)))
	}

	# The calls of `entry_verdict!` without the failure text. Slice 048: `tool rebuild` and `tool update` have a text of their own for `Foreign` (no `--as`).
	entry_state! : Fx, Facts, ToolBuild.Known => Try([Make, Foreign], Fail)
	entry_state! = |fx, facts, known| Ok(ToolBuild.entry_read!(fx, facts, known)?.verdict)

	# The reads of `entry_state!` (the same calls), with what they read: the sha256 of the data file, and the bin dir entry. Slice 050c: `install!` gives `old` and `have` to `Del.replaced`.
	entry_read! : Fx, Facts, ToolBuild.Known => Try({ old : Try(Str, [NotFound]), have : Del.Have, verdict : [Make, Foreign] }, Fail)
	entry_read! = |fx, facts, known| {
		data_file = Text.join(Roots.item(facts.roots, Item.Bin), facts.file)
		listed = match fx.list_dirs!([facts.bin]) {
			[one] => SetupIo.entries_of(one, facts.bin)?
			_ => return Err(Fail.new(Internal, "list_dirs! gave no result"))
		}
		have = SetupIo.have_of!(fx, facts.bin, listed, facts.file)
		old = match fx.sha256_file!(data_file) {
			Ok(sha) => Ok(sha)
			Err(NotFound) => Err(NotFound)
			Err(err) => return Err(Fail.new(Environment, "cannot read ${data_file}: ${Str.inspect(err)}"))
		}
		verdict = match ToolInstall.verdict({ old, have }) {
			Make => Make
			Foreign => match have {
				Sha(_) => {
					pairs = ToolBuild.bin_pairs!(fx, facts.roots, known)?
					ToolBuild.verdict_in(pairs, { name: facts.file, old, have })
				}
				_ => Foreign
			}
		}
		Ok({ old, have, verdict })
	}

	# Slice 078b (R-ST11 (2), R-ST9): the record `bin` of `tools.json`, as the pairs of `BinRecord.read`. The text is the one of `known`, else one `read_files!` call.
	bin_pairs! : Fx, Roots, ToolBuild.Known => Try(List((Str, Str)), Fail)
	bin_pairs! = |fx, roots, known| {
		path = Roots.item(roots, Item.ToolsJson)
		read = match known {
			Text(given) => given
			Fresh => SetupIo.read_text!(fx, path)?
		}
		BinRecord.read({ path, text: read })
	}

	# Slice 078b: `ToolInstall.verdict_bin` for the entry `name` (a file name, with `.exe` on Windows: the record has no `.exe`).
	verdict_in : List((Str, Str)), { name : Str, old : Try(Str, [NotFound]), have : Del.Have } -> [Make, Foreign]
	verdict_in = |pairs, facts| ToolInstall.verdict_bin({ old: facts.old, have: facts.have, recorded: ToolBuild.recorded(pairs, facts.name) })

	# The sha256 that the record has for the bin dir entry `name`.
	recorded : List((Str, Str)), Str -> Try(Str, [None])
	recorded = |pairs, name| match pairs.find_first(|(key, _)| key == name.drop_suffix(".exe")) {
		Ok((_, sha)) => Ok(sha)
		Err(_) => Err(None)
	}

	# R-T1, R-T10: the header of a `main.roc` that was read. An app gives its `roc:` pin, its platform entry and the hashes of its release URL entries (D13). A package or a platform is `NotApp`. A bad header is the failure of `Release.read` or `Locked.read`.
	app_header : { path : Str, text : Str } -> Try(Try({ pin : Try(Str, [NoPin]), pf : Try(Str, [None]), hashes : List(Str) }, [NotApp]), Fail)
	app_header = |facts| {
		release = Release.read(facts)?
		match release.kind {
			App => {
				locked = Locked.read(facts)?
				hashes = locked.rows.keep_oks(
					|row| match row.what {
						Release(ident) => Ok(ident.hash)
						_ => Err(NoHash)
					},
				)
				Ok(Ok({ pin: locked.roc, pf: release.pf, hashes }))
			}
			_ => Ok(Err(NotApp))
		}
	}

	# R-T18: `probe.timeout` of `config.toml`, the timeout of the checks of option 2.
	probe_timeout : ConfigToml.Config -> U64
	probe_timeout = |config| Probe.settings({ flag_slots: Err(Unset), project: { max: Err(Unset), timeout: Err(Unset), slots: Err(Unset), max_toolchains: Err(Unset) }, user: config.probe }).timeout

	# The hash of the platform of the app (`Err(None)` for a path entry or a foreign URL).
	pf_hash : Bundle -> Try(Str, [None])
	pf_hash = |bundle| match bundle.pf {
		Ok(value) => Ident.of_url(value).map_ok(|ident| ident.hash).map_err(|Foreign| None)
		Err(None) => Err(None)
	}
}

# What the steps under the lock need.
Ctx : { facts : ToolBuild.Facts, bundle : ToolBuild.Bundle, id : Str, layout : ToolInstall.Layout }

# Step 10 (R-SE8, R-T11, R-T8): the header lines (the platform line for the first attempt only, D-E9), the compiler, one `probes!` with `ToolInstall.build_spec`.
build_in! : Fx, Args, ToolBuild.Facts, { bundle : ToolBuild.Bundle, req : { id : Str, first : Bool }, layout : ToolInstall.Layout } => Try(ToolCompiler.Attempt, Fail)
build_in! = |fx, args, facts, run| {
	id = run.req.id
	if !args.quiet {
		pf = if (run.req.first) run.bundle.pf else Err(None)
		for line in ToolInstall.header_lines({ name: facts.name, version: run.bundle.version, id, pf, hash: ToolBuild.pf_hash(run.bundle) }) {
			fx.err!("${line}\n")
		}
	}
	# Slice 304 (R-CH6): the compiler can be a user-channel build.
	installed = Launch.toolchains_all!(fx, facts.roots)
	program = Launch.program!(fx, { roots: facts.roots, id, installed, path: Err(NoCompiler) })?
	Launch.touch!(fx, facts.roots, { id, now: facts.now })
	env = Launch.child_env!(fx, facts.roots, { opted_out: Bool.False })
	spec = ToolInstall.build_spec({ id, program, env, dir: run.layout.dir, output: run.layout.output })
	match fx.make_dirs!([run.layout.temp]) {
		Ok(_) => {}
		Err(err) => return Err(Fail.new(Environment, "cannot make ${run.layout.temp}: ${Str.inspect(err)}"))
	}
	# Slice 294 (R-DA13, R-DA14): a tool build draws its 1-row line (`<name> on roc <id>`).
	look = match facts.?look {
		Ok(Line(style)) => Line(style)
		Ok(Off) => Off
		_ => ToolBuild.look_of!(fx, args, facts)
	}
	out = match WaitFlow.probes!(fx, look, { pool: 12, specs: [spec], round: [{ subject: facts.name, compiler: id, build: Bool.True }] }) {
		[one] => one
		_ => return Err(Fail.new(Internal, "probes! gave no result"))
	}
	Ok({ class: Probe.classify(out), errors: Probe.errors({ text: out.stderr, dir: run.layout.dir, pkgs: facts.roots.pkgs }), layout: run.layout })
}

build_failure : Ctx, Probe.Class, List(Probe.Err) -> Fail
build_failure = |ctx, class, errors| ToolInstall.build_failed({ name: ctx.facts.name, version: ctx.bundle.version, id: ctx.id, class, errors, output: ctx.layout.output })

# Steps 11 and 12, under the lock: `tools.json` again, the clash again (R-CC6), the check of the entry again, the files, then `tools.json`.
install! : Fx, Ctx => Try(ToolBuild.Done, Fail)
install! = |fx, ctx| {
	facts = ctx.facts
	tools_file = Roots.item(facts.roots, Item.ToolsJson)
	text = SetupIo.read_text!(fx, tools_file)?
	entries = ToolsJson.read({ path: tools_file, text })?
	how = match ToolsJson.clash({ entries, key: facts.key, name: facts.name }) {
		Taken(other) => return Err(ToolInstall.clash_failure({ key: facts.key, taken: other.name, name: facts.name }))
		Elsewhere(other) => return Err(ToolInstall.elsewhere_failure({ key: other.key, name: facts.name }))
		Same(old) => Replaced(ToolsJson.source_text(old.source))
		Free => Installed
	}
	read = ToolBuild.entry_read!(fx, facts, Text(text))?
	match read.verdict {
		Make => {}
		Foreign => return Err(ToolInstall.foreign_failure(Text.join(facts.bin, facts.file)))
	}
	# Slice 050c (R-ST10): on Windows the files that exist go to `.del` names, so the new files can go in.
	_ = DelFlow.rename_away!(fx, { os: facts.os, files: Del.replaced({ data_file: ctx.layout.data_file, entry: ctx.layout.entry, old: read.old, have: read.have }) })?
	sha = write_binary!(fx, ctx)?
	form = ToolBuild.link_entry!(fx, ctx.layout)?
	tool = {
		key: facts.key,
		name: facts.name,
		source: ctx.bundle.source,
		path: ctx.bundle.path,
		hashes: ctx.bundle.hashes,
		nightly: ctx.id,
		target: facts.target,
		sha256: sha,
		libs: [],
		installed_at: Clock.format_utc(facts.now),
	}
	put = ToolsJson.put({ path: tools_file, text, tool })?
	# Slice 078 (R-T4): the record of the bin dir entry, in the same single write.
	updated = BinRecord.set({ path: tools_file, text: Ok(put), key: facts.key, bin: [(facts.file.drop_suffix(".exe"), sha)] })?
	SetupIo.write_file!(fx, tools_file, updated)?
	Ok({
		how,
		key: facts.key,
		name: facts.name,
		version: ctx.bundle.version,
		bin: ctx.layout.entry,
		built: Ok({ url: ctx.bundle.url, nightly: ctx.id, target: facts.target, sha256: sha, entry: form }),
	})
}

# Step 12 (R-T3, R-CC1): the output goes to a temp name in the data bin dir, then a rename. A build that made no file is `Pass` with no output.
write_binary! : Fx, Ctx => Try(Str, Fail)
write_binary! = |fx, ctx| {
	lay = ctx.layout
	match fx.make_dirs!([lay.data_bin, lay.bin]) {
		Ok(_) => {}
		Err(err) => return Err(Fail.new(Environment, "cannot make ${lay.data_bin}: ${Str.inspect(err)}"))
	}
	match fx.copy_file!({ from: lay.output, to: lay.data_tmp }) {
		Ok(_) => {}
		Err(NotFound) => return Err(build_failure(ctx, Pass, []))
		Err(err) => return Err(Fail.new(Environment, "cannot copy ${lay.output} to ${lay.data_tmp}: ${Str.inspect(err)}"))
	}
	match fx.rename!({ from: lay.data_tmp, to: lay.data_file }) {
		Ok(_) => {}
		Err(err) => return Err(SetupIo.dropped!(fx, lay.data_tmp, "cannot make ${lay.data_file}: ${Str.inspect(err)}"))
	}
	match fx.sha256_file!(lay.data_file) {
		Ok(sha) => Ok(sha)
		Err(err) => Err(Fail.new(Environment, "cannot read ${lay.data_file}: ${Str.inspect(err)}"))
	}
}
