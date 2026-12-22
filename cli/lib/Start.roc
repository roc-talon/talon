import Answer
import Compiler
import Consent
import Fail
import Fx
import Launch
import Mode
import Nightlies
import NoRankPure
import Prompt
import RocInstall
import Pin
import Roots
import SafeRoc
import WaitFlow

## The start of a ladder run (slice 025, `Ladder.run!` and `Ladder.verify!`): the compiler that runs the first probe, with its program and its variables (R-SO22, R-PH7, R-PX2, R-PX6).
## The compiler is found in `<cache>/toolchains` or on `PATH` (`Compiler.find`). A compiler that is not installed is a required download (R-DL2, R-BL3: the baseline and the candidate run on the same compiler).
## The consent rules decide it (`Consent.required_want`, the table in its doc). The calls, in order (the L2 cases `consent/` fix them):
##
## | Step | Call | Rule |
## | --- | --- | --- |
## | 0a | `Launch.toolchains!`: one `list_dirs!` of `<cache>/toolchains` | R-SO22 |
## | 0b | `Compiler.find`. `Ok(id)`: go to 0f. `Err(Missing)`: `Consent.required_want` | R-DL2 |
## | 0c | `Refuse`: the failure of `Compiler.require`. `AutoNo`: `Consent.download_refused`. `NeedTty`: one `tty!` call, then decide again | R-NS2, R-DL5, R-HF1 |
## | 0d | `RocInstall.offer!`. `Present`: go to 0f. `NeedsConsent`: `Consent.download_stop` with the size | R-CC4, R-DL4 |
## | 0e | `Prompt.ask!` with `Consent.command_download`. `No`: `Consent.command_declined`. Then `RocInstall.install_offer!` | R-DL1, R-NI5, R-CC4 |
## | 0f | `Launch.program!`, `Launch.child_env!` | R-LK4, R-PX6 |
Start :: [].{

	## The facts of the consent rules (R-DL5). `auto` is `TALON_AUTO_INSTALL`. `allow` is `--allow-downloads`. `yes`, `mode` and `quiet` are the facts of the prompt. `offline` is `--offline`. `env` is the environment of the process.
	## Slice 206e2 (R-CV1, R-IX4, R-CV5): `list` is the source of the compiler list of the offer (`RocInstall.offer!`). Left out: `Direct`.
	## Slice 277b2 (Q277-6 (a), Q277b2-1 (a), Q277b-3 (b)): `safe` is `Mapped` when the setting `safe-roc` mapped the held compiler of the command to its twin: `source` is where the setting comes from, `text` the source text of the held id (`Base.rank_text`).
	## A twin that is not installed is then a required download as any compiler: the refusal is `Consent.mapped_refused`, and the offer asks the twin by its tag (`SafeRoc.no_twin`, exit 10, when no twin is there). Left out: `Off`.
	Downloads : { auto : [Ask, Yes, No], allow : Try(Answer, [NoFlag]), yes : Bool, mode : Mode, quiet : Bool, offline : Bool, env : List((Str, Str)), list ?: Nightlies.Source, downloader ?: [Auto, Curl, Wget, Bad(Str)], safe ?: [Off, Mapped({ source : SafeRoc.Source, text : Str })], lines ?: Bool, wait ?: { quiet : Bool, json : Bool, bird : Bool }, progress ?: [Auto, Line, Off], look ?: [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })], hidden ?: Try(Str, [None]) }

	## `id` is the compiler that runs. `installed` has the ids of `<cache>/toolchains` (also the id of a download), so `Ladder` writes `.last-use` for it (R-CC9). `downloads` is 1 after a download, else 0.
	## Slice 294 (R-DA11, R-HF1): `look` is the look of the waits when the start asked the terminal for its download (`Unknown`: not asked), so the waits after it (the probe rounds) ask no second time.
	Started : { id : Str, installed : List(Str), program : Str, env : List((Str, Str)), downloads : U64, look : [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })] }

	run! : Fx, { roots : Roots, path_roc : Try({ id : Str, path : Str }, [NoCompiler]), held : Str, downloads : Start.Downloads } => Try(Start.Started, Fail)
	run! = |fx, run| go!(fx, run, Bool.False)

	## Slice 072e (R-SO14, R-SO19, R-SO22, R-SO24): `run!` for a `held` compiler that is the pick of a run with no compiler selected (`NoRank.pick_id!`). The calls are those of `run!`, with these differences when the compiler is not installed:
	## `TALON_AUTO_INSTALL=no` is the refusal of `NoRank.gate` (exit 13), the prompt is `NoRank.prompt` (kind `Required`, default No, the text says that the compiler becomes the default), and after the download the compiler becomes
	## `default-roc` when none is set (`RocInstall.first_default!`, R-SO15).
	run_picked! : Fx, { roots : Roots, path_roc : Try({ id : Str, path : Str }, [NoCompiler]), held : Str, downloads : Start.Downloads } => Try(Start.Started, Fail)
	run_picked! = |fx, run| go!(fx, run, Bool.True)
}

Run : { roots : Roots, path_roc : Try({ id : Str, path : Str }, [NoCompiler]), held : Str, downloads : Start.Downloads }

# Steps 0a to 0f. `picked` is true for the pick of a run with no compiler selected.
go! : Fx, Run, Bool => Try(Start.Started, Fail)
go! = |fx, run, picked| {
	listed = Launch.toolchains_all!(fx, run.roots)
	have = match Compiler.find({ id: run.held, installed: listed, path: run.path_roc }) {
		Ok(id) => { id, installed: listed, downloads: 0, look: Unknown }
		Err(Missing) => download!(fx, run, listed, picked)?
	}
	program = Launch.program!(fx, { roots: run.roots, id: have.id, installed: have.installed, path: run.path_roc })?
	env = Launch.child_env!(fx, run.roots, { opted_out: Bool.False })
	Ok({ id: have.id, installed: have.installed, program, env, downloads: have.downloads, look: have.look })
}

Have : { id : Str, installed : List(Str), downloads : U64, look : [Unknown, Off, Line({ ascii : Bool, color : Bool, width : U64, strips : Bool })] }

# Steps 0b to 0e: the compiler of the first probe is not installed.
download! : Fx, Run, List(Str), Bool => Try(Have, Fail)
download! = |fx, run, listed, picked| {
	facts = run.downloads
	want = |mode| Consent.required_want({ id: run.held, auto: facts.auto, mode, yes: facts.yes, flag: facts.allow })
	first = want(facts.mode)
	# R-HF1: one `tty!` call. Slice 294: the `Fx` that goes on keeps the answer for the look of the download (R-DA11).
	(asked, mode) = if first == NeedTty {
		tty = fx.tty!()
		({ ..fx, tty!: || tty }, Mode.with_tty(facts.mode, tty))
	} else {
		(fx, facts.mode)
	}
	decided = want(mode)
	match decided {
		Refuse => {
			id = Roots.stop_try_at!(fx, run.roots, facts.env, Compiler.require({ id: run.held, installed: listed, path: run.path_roc }))?
			Ok({ id, installed: listed, downloads: 0, look: Unknown })
		}
		AutoNo => Err(Roots.stop_at!(fx, run.roots, facts.env, refused(run, picked)))
		_ => offered!(asked, run, listed, { decided, mode, picked })
	}
}

# Steps 0d and 0e. The list is read before the question and before the lock (R-CC3 point 5).
offered! : Fx, Run, List(Str), { decided : [Refuse, AutoNo, NeedsConsent, Install, Ask, NeedTty], mode : Mode, picked : Bool } => Try(Have, Fail)
offered! = |fx, run, listed, how| {
	facts = run.downloads
	safe = match mapped_of(run) {
		Ok(m) => Mapped(m.source)
		Err(None) => Off
	}
	# Slice 294 (R-DA11): the download draws with the flags of the command (`wait`). Not set: no drawing.
	wait = facts.?wait ?? { quiet: Bool.True, json: Bool.False, bird: Bool.False }
	match RocInstall.offer!(fx, { id: run.held, env: facts.env, offline: facts.offline, list: facts.?list ?? Direct, safe, lines: facts.?lines ?? Bool.False, wait })? {
		Present(found) => Ok({ id: found.id, installed: listed.append(found.id), downloads: 0, look: Unknown })
		Download(offer) => {
			if (how.decided == NeedsConsent) return Err(Consent.download_stop({ count: 1, size: offer.size }))
			prompt = if (how.picked) NoRankPure.prompt({ id: offer.id, size: offer.size }) else Consent.command_download({ id: offer.id, count: 1, size: offer.size })
			flag = if (how.decided == Install) Ok(Yes) else Err(NoFlag)
			# Slice 294 (R-HF1): a look that the command knows already (`downloads.look`) asks no second time.
			lazy = match facts.?look {
				Ok(Line(style)) => Line(style)
				Ok(Off) => Off
				_ => offer.ctx.look
			}
			seen = WaitFlow.drawn!(fx, lazy, prompt, { mode: how.mode, yes: facts.yes, flag })
			asked = Prompt.ask!(seen.fx, seen.prompt, { mode: how.mode, yes: facts.yes, quiet: facts.quiet, flag })?
			if (asked.answer != Yes) return Err(Roots.stop_at!(fx, run.roots, facts.env, Consent.command_declined(offer.id)))
			# Slice 277c (Q277-9 (a), Q277b-4 (a), R-SO24 case 4): the pick of R-SO14 is an install for a run: a mapped twin sets `default-roc` to its plain id when none is set.
			# Slice 294 (R-DA11, R-HF1): the look is known before the download, and the result keeps it for the waits after the start.
			known = WaitFlow.resolve!(seen.fx, seen.look)
			done = RocInstall.install_offer!(known.fx, { ..offer, ctx: { ..offer.ctx, for_run: how.picked or offer.ctx.for_run, look: known.look } })?
			# Slice 338 (R-SO14, R-C7, Q742 item 2): the download of the pick prints the note of the compilers that `min-release-age` hides from it (`hidden`, from `NoRank.pick_noted!`).
			if how.picked {
				RocInstall.print_note!(fx, facts.quiet, facts.?hidden ?? Err(None))
			}
			look = match known.look {
				Line(style) => Line(style)
				Off => Off
				Ask(_) => Unknown
			}
			Ok({ id: done.id, installed: listed.append(done.id), downloads: 1, look })
		}
	}
}

# R-SO14, R-SO24: the refusal of `TALON_AUTO_INSTALL=no`. The pick of a run with no compiler selected has the text of `NoRankPure.gate` (it names `tln roc install @latest`).
refused : Run, Bool -> Fail
refused = |run, picked| {
	facts = run.downloads
	gate = NoRankPure.gate({ auto: facts.auto, yes: facts.yes, flag: facts.allow, offline: facts.offline })
	match (gate, mapped_of(run)) {
		(Stop(fail), _) if picked => fail
		(_, Ok(m)) => Consent.mapped_refused({ id: run.held, source: m.text })
		_ => Consent.download_refused(run.held)
	}
}

# Slice 277b2: the facts of the setting when `held` is a twin that the setting mapped (a named twin, `ROC_TOOLCHAIN=X-safe`, has `Off`).
mapped_of : Run -> Try({ source : SafeRoc.Source, text : Str }, [None])
mapped_of = |run| match run.downloads.?safe ?? Off {
	Mapped(m) if Pin.plain_of(run.held).is_ok() => Ok(m)
	_ => Err(None)
}
