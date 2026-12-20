import Consent
import Db
import Fail
import Mode
import Pin
import Prompt
import Toolchain
import ToolCompiler

## Slice 315 (docs/slices/315-tool-no-pin.md, Design Q725, rules U1 to U11; CLI R-T30, R-NI8, R-DL1 to R-DL6, R-SO23): the pure decisions for a tool whose app header has no `roc:` pin. Part A (TESTING.md 2.2). The command code is `ToolCompilerFlow`.
## The order is U2 (a release that is known to work: `ToolCompiler.known`, no change), U3 (the other installed releases: `try_list`, then the build), U4 (the download of `candidate`, under the consent of `decide`).
## STUB: each function says `crash "todo"` until the code agent writes it (TW18). The tests are `tests/unit/ToolnopinTest.roc` (L0) and the L2 cases `tool/np*`. The texts are proposals (TW24): P1 to P4 of the slice file.
ToolNoPin :: [].{

	## U4: the release that the download offers. `why` says where it comes from: `Registry` (the registry knows that it passes for this app hash on the host target) or `Channel` (the newest release of the channel, R-SO23).
	Candidate : { id : Str, why : [Registry, Channel] }

	## U4, U5, U11: the release that is offered for download. `passes` are the releases that a registry pass names and that are not installed (the caller takes them from `ToolCompiler.known` with the releases of the channel, so it is empty for `direct` and for a failed request: U11).
	## `channel` is the newest release of the channel (R-SO23, `Err(None)`: none). `failed` are the releases that already failed for this app on this machine (a local `fail` or `crash`, U5, and each release that this command tried). The first row that holds wins:
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `passes` has a release that is not in `failed` | the newest of them (`Pin.sort_order`), with `why` `Registry` |
	## | 2 | `channel` is `Ok(id)` and `id` is not in `failed` | `id`, with `why` `Channel` |
	## | 3 | Any other case | `Err(None)`: no candidate is left (U5) |
	candidate : { passes : List(Str), channel : Try(Str, [None]), failed : List(Str) } -> Try(ToolNoPin.Candidate, [None])
	candidate = |facts| {
		newest_first = facts.passes.sort_with(|x, y| Pin.sort_order({ a: y, b: x, times: [] }))
		open = newest_first.keep_if(|id| !facts.failed.contains(id))
		match open {
			[first, ..] => Ok({ id: first, why: Registry })
			[] => match facts.channel {
				Ok(id) if !facts.failed.contains(id) => Ok({ id, why: Channel })
				_ => Err(None)
			}
		}
	}

	## U3: the installed releases that the try runs, in the order of the try. `installed` are the ids of `Launch.toolchains!`, `selected` is the selected compiler (`""` for none). A local build is not a release (R-T30). A release with a local `fail` or `crash` of the tool in `facts`
	## (a build of the closure `digest`, or a check of the bundle; the rows of U2 that failed in this command are in `facts` too) is not tried again. A `hang` stays (R-RC3). The selected release is first, then newer before older (R-T17: no epoch of a pin, so `ToolCompiler.candidates_for` with no pin).
	try_list : { installed : List(Str), selected : Str, pf : Try(Str, [None]), digest : Str, facts : List(Db.Fact), bundle : Str } -> List(Str)
	try_list = |facts| {
		ids = ToolCompiler.candidates_for({ installed: facts.installed, pin: Err(NoPin) })
		open = ToolCompiler.tryable({ ids, pf: facts.pf, digest: facts.digest, facts: facts.facts, bundle: facts.bundle })
		ToolCompiler.try_order({ ids: open, selected: facts.selected, roc: Auto })
	}

	## U4, U7 (the flags of R-NI8 and R-T16, and `ToolCompiler.decide` for an app with a pin): what the command does with the download of the candidate `id` after the try failed. The first row that holds wins:
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `roc` is `Pinned` | `Stop(pinned_failure)` (kind `Usage`, exit 2): there is no pin |
	## | 2 | `roc` is `Installed` | `TryInstalled` (no download: a person sees the prompt, no person gets exit 13) |
	## | 3 | `--yes`, or `TALON_AUTO_INSTALL=yes` | `Download` |
	## | 4 | `TALON_AUTO_INSTALL=no` | `Stop(Consent.download_refused(id))` |
	## | 5 | a person (mode `Interactive`) | `Ask`; mode `NeedsTty`: `NeedTty` |
	## | 6 | no person, no consent | `Stop(ToolNoPin.stop)` with `tried` (kind `Consent`, exit 13) |
	decide : { id : Str, name : Str, version : Str, roc : [Auto, Pinned, Installed], auto : [Ask, Yes, No], yes : Bool, mode : Mode, tried : List(ToolCompiler.Tried) } -> ToolCompiler.Want
	decide = |run| match run.roc {
		Pinned => Stop(ToolNoPin.pinned_failure({ name: run.name, version: run.version }))
		Installed => TryInstalled
		_ => match Consent.tool_want({ id: run.id, auto: run.auto, mode: run.mode, yes: run.yes, flag: Err(NoFlag) }) {
			Install => Download
			Ask => Ask
			NeedTty => NeedTty
			AutoNo => Stop(Consent.download_refused(run.id))
			_ => Stop(ToolNoPin.stop({ name: run.name, version: run.version, id: run.id, tried: run.tried }))
		}
	}

	## U8 (proposal P1, TW24): the line on stderr after the build: `built with <id> (the app has no roc: pin)`.
	built_line : { id : Str } -> Str
	built_line = |facts| "built with ${facts.id} (the app has no roc: pin)"

	## U4 (proposal P2, TW24): the prompt of the download. Options 1 and 3 (the try ran before, so there is no option 2). Kind `Required(["--roc installed", "TALON_AUTO_INSTALL=yes"])` (`--roc pinned` is exit 2 here), default option 1, id `tool-compiler`. The question:
	##
	## ```text
	## acme/foo 1.4.0 has no roc: pin. <only Registry: The registry says that <id> builds it.><only Channel: <id> is the newest release.> It is not installed.
	## <only with becomes_default> It becomes the default compiler.
	## <only with tried> No installed compiler release built it:
	## <only with tried>   <ToolCompiler.tried_text of each, in order>
	##
	##   1) Download <id> (<size>)    [default]
	##   3) Cancel
	##
	## Select an option
	## ```
	prompt : { name : Str, version : Str, id : Str, why : [Registry, Channel], size : U64, tried : List(ToolCompiler.Tried), becomes_default : Bool } -> Prompt
	prompt = |facts| {
		size = Toolchain.size_text(facts.size)
		default_line = if (facts.becomes_default) "\nIt becomes the default compiler." else ""
		failed = if (facts.tried.is_empty()) "" else "\nNo installed compiler release built it:${facts.tried.fold("", |acc, t| "${acc}\n  ${ToolCompiler.tried_text(t)}")}"
		why = match facts.why {
			Registry => "The registry says that ${facts.id} builds it."
			Channel => "${facts.id} is the newest release."
		}
		Prompt.{
			id: "tool-compiler",
			kind: Required(["--roc installed", "TALON_AUTO_INSTALL=yes"]),
			shape: Options(3),
			default: Option(1),
			question: "${facts.name} ${facts.version} has no roc: pin. ${why} It is not installed.${default_line}${failed}\n\n  1) Download ${facts.id} (${size})    [default]\n  3) Cancel\n\nSelect an option",
			subject: "the compiler ${facts.id}",
			answer_line: |answer| match answer {
				Option(1) => "downloading ${facts.id} (${size})${if (facts.becomes_default) ", the default compiler" else ""}"
				_ => "cancelled"
			},
		}
	}

	## U4, U7 (proposal P3, TW24): the failure when the download is offered and no person and no consent can answer (also after `--roc installed`). Kind `Consent` (exit 13). It names the flags that work for a tool with no pin (`--roc pinned` does not):
	## with releases tried: `no installed compiler release built <name> <version> (<tried_text>; <tried_text>). It has no roc: pin. To download <id>, pass --yes or set TALON_AUTO_INSTALL=yes.`
	## with none tried: `no installed compiler release can build <name> <version>. It has no roc: pin. To download <id>, pass --yes or set TALON_AUTO_INSTALL=yes.`
	stop : { name : Str, version : Str, id : Str, tried : List(ToolCompiler.Tried) } -> Fail
	stop = |facts| {
		what = "${facts.name} ${facts.version}"
		tail = "It has no roc: pin. To download ${facts.id}, pass --yes or set TALON_AUTO_INSTALL=yes."
		if facts.tried.is_empty() {
			Fail.new(Consent, "no installed compiler release can build ${what}. ${tail}")
		} else {
			Fail.new(Consent, "no installed compiler release built ${what} (${Str.join_with(facts.tried.map(ToolCompiler.tried_text), "; ")}). ${tail}")
		}
	}

	## U7 (proposal P4, TW24): `--roc pinned` for an app with no pin. Kind `Usage` (exit 2): `--roc pinned needs a roc: pin, and <name> <version> has none. Leave out --roc, or pass --roc installed.`
	pinned_failure : { name : Str, version : Str } -> Fail
	pinned_failure = |facts| Fail.new(Usage, "--roc pinned needs a roc: pin, and ${facts.name} ${facts.version} has none. Leave out --roc, or pass --roc installed.")

	declined : { id : Str, built : Bool } -> Fail
	declined = |facts| Fail.new(Consent, "the compiler ${facts.id} is not installed. Nothing was downloaded${if (facts.built) "" else " and nothing was built"}. Run: tln roc install ${facts.id}, pass --yes, or set TALON_AUTO_INSTALL=yes.")

	passes = |facts| facts.known.keep_if(|id| facts.list.any(|l| Pin.same_id(l, id)) and !facts.installed.any(|i| Pin.same_id(i, id)))

	no_candidate = |facts| {
		what = "${facts.name} ${facts.version}"
		tail = "The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again."
		if facts.tried.is_empty() {
			Fail.new(AppError, "no compiler release can build ${what}: the ones that tln can use failed for it before. ${tail}")
		} else {
			Fail.new(AppError, "no compiler release built ${what} (${Str.join_with(facts.tried.map(ToolCompiler.tried_text), "; ")}). The app has no roc: pin, so tln does not know which release its author used. If you know a release that works, run: tln roc install <id>, then run this command again.")
		}
	}
}
