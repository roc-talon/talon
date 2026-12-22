import Age
import Answer
import Clock
import Common
import Consent
import Db
import Facts
import Fail
import Fx
import Item
import Mode
import Net
import Nightlies
import NoRankPure
import Pin
import Prompt
import RocInstall
import Roots
import Setting
import Start
import Text
import Toolchain
import WaitFlow

## R-SO14 (slice 072b, Resolution 13): no rank selects a compiler (no installed compiler, no `roc` on `PATH`, no `default-roc`, no pin, no range, no `.roc-version`). Talon does not stop with exit code 18. It picks one compiler,
## downloads it under the consent rules R-DL1 to R-DL6, and sets it as `default-roc` when none is set (R-SO15). Exit code 18 stays in P0 only (R-PH6, R-EC18).
##
## Slice 072b wired the fetch (`Fetch.program_of!`, R-FE4, R-LF1) of the flows of `InstallFlow.install_with!` (`install`, `add`, `update`, `upgrade`, `install --frozen`). Slice 072c wires the other fetch flows that reach the fetch with no compiler:
## `list`, `why` (`Ls.walk_full!`), `outdated`, `patch`, `verify`, `remove` (their `ResolveBase.no_rank`), `path` (`PathFlow.fetch!`) and `init` (`Init`, scope `Outside`). `roc use`, `probe`, the proxy and `ResolveBase.check_pin` are slice 072d. A flow that does not run a probe gives `probe: Skip`.
## The pure decisions are `pick`, `keys`, `gate` and `prompt`. The command code is `offer!` and `ensure!`.
## Slice 080 (R-SO24): the steps (a) and (b) of slice 072c (an installed compiler that resolves, a probe of the installed compilers) are removed. `ensure!` is called only when nothing is installed: it is the download of the steps (c) and (d) of R-SO14.
NoRank :: [].{

	## Where the command runs (CLI 1, R-PD1 to R-PD8). `Project` has the hashes of the release entries of the headers of the project (the decision of the case: R-SO14 (1)). `Outside` is no project (R-SO14 (2)).
	Scope : [Outside, Project(List(Str))]

	## What the download needs: the scope, the facts of the consent rules (`Start.Downloads`: `auto` is `TALON_AUTO_INSTALL`, `allow` is `--allow-downloads`, `yes`, `mode`, `quiet`, `offline`, `env`). Slice 080 (R-SO24): there is no step (a) and no step (b), so no probe.
	## Slice 086 (R-C7, R-LY4, R-NS9): `toml` is the `talon.toml` of the project (`ResolveBase.no_rank`, `PathFlow`). No `toml` is the same as `no_toml`.
	Run : { scope : NoRank.Scope, exclude : List(Str), toml ?: NoRank.Toml, downloads : Start.Downloads }

	## Slice 086: the values of the project `talon.toml` for the pick. `min_age` is `[resolution] min-release-age` in seconds (R-C7), `nightly` is `[toolchain] nightly` (R-NS9).
	Toml : { min_age : Try(U64, [Unset]), nightly : Try(Bool, [Unset]) }

	## No project `talon.toml`, or a command with no project.
	no_toml : NoRank.Toml
	no_toml = { min_age: Err(Unset), nightly: Err(Unset) }

	## `Stop`: this flow does not apply R-SO14 yet (slice 072d, or a flow that has no fetch): the failure `Compiler.failure(NoCompiler)`, exit code 18. `Download`: R-SO14.
	Fallback : [Stop, Download(NoRank.Run)]

	## The result of `ensure!`: the compiler that Talon uses, and the installed list with it (the list that the caller read, and the id of a download).
	Got : { id : Str, installed : List(Str) }

	## R-SO14, R-EF1, R-EF3, R-RU1 (the pick): the compiler to download. `auto` are the ids of the channel, oldest first (`Toolchain.domain`, the `auto` list: the switch and `min-release-age` are applied). `facts` are the rows of
	## `compat.db` for the keys of `keys` (rows of other keys are ignored). The first row that holds wins:
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `auto` is empty | `Err(Empty)` |
	## | 2 | `scope` is `Outside` | the last id of `auto`: the latest in the channel |
	## | 3 | `scope` is `Project(hashes)`. A hash is known when `facts` has a row of that hash with the target `any` (a check row, any outcome, any compiler). A compiler suits when, for each known hash, `facts` has a row with the target `any`, the outcome `Pass`, and a compiler that is `Pin.same_id` with it (R-EF1 rank 1; a build row is no evidence, as in `Evidence.of_pair`). The newest compiler of `auto` that suits | that id |
	## | 4 | `scope` is `Project`, and no compiler suits (also: a known hash has a fail on each compiler) | the last id of `auto` |
	##
	## A project with no known hash (no fact at all, or no release entry): every compiler suits, so the result is row 2. No other source counts in P1 (R-EF1 rank 2 is the registry, P2). The reading of "a recorded pass for each hash of the header entries that has a fact" is question Q1 of slice 072b.
	pick : { auto : List(Str), scope : NoRank.Scope, facts : List(Db.Fact) } -> Try(Str, [Empty])
	pick = |run| NoRankPure.pick(run)

	## R-EF1, R-CC8: the keys of the one `db_query!` of the pick. One key for each hash and each id of `auto`: `{ hash, nightly: <id>, target: "any" }`. The hashes are sorted and have no repeat (`Text.sorted_unique`); for each hash the ids are in the order of `auto`.
	## No hash gives no key, and then no call (`Facts.load!`).
	keys : { hashes : List(Str), auto : List(Str) } -> List(Db.Key)
	keys = |run| NoRankPure.keys(run)

	## R-SO14, R-DL5, R-DL10 (the refusals that need no list): the first row that holds wins. Both are kind `Consent` (exit code 13), and no request is made (no list, no `tty!`):
	##
	## | # | Case | Result |
	## | --- | --- | --- |
	## | 1 | `offline` (`--offline`) | `Stop`: `no compiler is selected, and --offline stops the download. Run: tln roc install @latest when you are online, then tln roc default <id>.` An answer (`--yes`, `--allow-downloads`, `TALON_AUTO_INSTALL=yes`) does not help: no download can start |
	## | 2 | `Consent.auto_refuses` (`TALON_AUTO_INSTALL=no`, no `--yes`, no `--allow-downloads`) | `Stop`: `no compiler is selected. TALON_AUTO_INSTALL=no refuses the download. Run: tln roc install @latest, then tln roc default <id>, pass --allow-downloads, or set TALON_AUTO_INSTALL=yes.` |
	## | 3 | any other | `Go` |
	##
	## The texts are proposals (TW24).
	gate : { auto : [Ask, Yes, No], yes : Bool, flag : Try(Answer, [NoFlag]), offline : Bool } -> [Go, Stop(Fail)]
	gate = |run| NoRankPure.gate(run)

	## R-NI5, R-DL1, R-DL3, R-SO14 (the prompt, a proposal, TW24): kind `Required(["--allow-downloads", "TALON_AUTO_INSTALL=yes"])` (`Prompt.decide` adds `--yes`), yes/no, the interactive default is No (R-DL3: the command does not name the
	## download; the table of R-NI5 has `No`). It names the compiler and says that it becomes the default.
	##
	## | Field | Text |
	## | --- | --- |
	## | `id` | `no-rank-download` |
	## | `question` | `No compiler is selected. Download <id>, <size>? It becomes the default compiler.` (`<size>` is `Toolchain.size_text`) |
	## | `subject` | `the download of <id>` |
	## | `answer_line` | `Yes`: `downloading <id> (<size>), the default compiler`. `No`: `no download of <id>` |
	prompt : { id : Str, size : U64 } -> Prompt
	prompt = |facts| NoRankPure.prompt(facts)

	## The steps 2 to 6 of `RocInstall.offer!`, with the pick of `pick` in place of `Nightlies.pick`. The calls, in order: `clock!`, `platform!`, `RocInstall.read_config!` (one `read_files!` of `config.toml`), one `list_dirs!` of
	## `<cache>/toolchains`, then the calls of `Nightlies.list!` (the cache of the list, `compat.db`: slice 030b), then for `Project` with a key: `Facts.load!` (one `db_query!` with `facts=<n>`, `n` is the number of keys). Slice 072c (R-CV6): when `Nightlies.list!` gives `changed` tags (the sha256 of a tag changed) and the command names no tag, `offer!` prints one line `warning: <Toolchain.changed_warning>` on `stderr` for each (also before the failure `pick_failed`). The failures:
	##
	## | Case | Failure |
	## | --- | --- |
	## | The host has no asset (`Toolchain.host`) | `Toolchain.host`: kind `Environment` (exit 18) |
	## | `Nightlies.list!` fails | its failure (`Network`, exit 15) |
	## | The list is `Missing` (`--offline` and no cached page) | `Toolchain.offline_no_list` (exit 15) |
	## | `pick` gives `Err(Empty)` (no release is allowed) | `Toolchain.pick_failed` with `Empty` (exit 10, `NoTuple`: with the switch off the text names the switch and its source, R-NS2) |
	## | The asset has no digest | `Toolchain.require_digest` (exit 16) |
	##
	## The picked id is a dir of `toolchains/`: `Present`. Else `Download` with the size of the asset. `RocInstall.offer!` has the shared steps and private helpers (`toolchain_entries!`, `has_dir`, `asset_of`, `published_of`, `env_var`). `RocInstall.roc` has about 420 lines: the code agent makes the helpers public or moves them into a module that both use (each module at most 490 lines).
	## Slice 086: `toml` comes before `config.toml` for the age (R-C7, R-LY4) and the switch (R-NS9). The environment comes first for the switch (R-NS8).
	## Slice 206e2 (R-CV1, R-SO23, R-CV5): `list` is the source of the list (`Nightlies.list_of!`). Left out: `Direct`.
	offer! : Fx, { env : List((Str, Str)), offline : Bool, scope : NoRank.Scope, exclude : List(Str), toml : NoRank.Toml, list ?: Nightlies.Source } => Try(RocInstall.Offer, Fail)
	offer! = |fx, run| NoRank.offer_noted!(fx, run).map_ok(|got| got.offer)

	## Slice 338 (R-SO14, R-C7, Design Q742 item 2): `offer!` with the note of the compilers that `min-release-age` hides from the pick (`Toolchain.hidden_note`, no `note: ` prefix). The caller prints it after the download of a
	## `Download` offer only. `Present` has no note. The calls are those of `offer!`.
	offer_noted! : Fx, { env : List((Str, Str)), offline : Bool, scope : NoRank.Scope, exclude : List(Str), toml : NoRank.Toml, list ?: Nightlies.Source } => Try({ offer : RocInstall.Offer, hidden : Try(Str, [None]) }, Fail)
	offer_noted! = |fx, run| {
		roots = Roots.of_run!(fx, run.env)?
		real = fx.clock!()
		now = match Clock.now({ talon_now: RocInstall.env_var(run.env, "TALON_NOW"), real }) {
			Ok(t) => t
			Err(BadTime(text)) => return Err(Fail.new(Usage, "TALON_NOW is not a UTC time: ${text}"))
		}
		system = Toolchain.host(fx.platform!())?
		config = RocInstall.read_config!(fx, roots)?
		switch = Pin.switch({ env: Common.nightly_of(run.env), toml: run.toml.nightly, config: config.nightly })
		entries = RocInstall.toolchain_entries!(fx, Text.join(roots.cache, "toolchains"))
		list = run.?list ?? Direct
		# Slice 269b (Q651 (D)): the list is for a compiler download: no fall back of R-RG9.
		# Slice 269d2 (B6, B7, RQ14 (a), Q269d2-5 (a)): `direct` reads both GitHub lists (the nightlies, then the releases of roc-lang/roc), so a release can be the pick.
		found = match list {
			Direct => {
				both = Nightlies.list_lines!(fx, { net: Net.from_env(run.env), roots, now: real, offline: run.offline, host: system })?
				Nightlies.via({ releases: both.releases, source: both.source, changed: both.changed, dropped: both.dropped }, Direct, Err(None))
			}
			Registry(_) => Nightlies.list_of!(fx, { net: Net.from_env(run.env), roots, now: real, offline: run.offline, host: system, source: list, fall: Bool.False })?
		}
		for change in found.changed {
			fx.err!("warning: ${Toolchain.changed_warning(change)}\n")
		}
		if (found.source == Missing) return Err(Toolchain.offline_no_list({}))
		min_age = Setting.pick({ flag: Err(Unset), env: Err(Unset), project: run.toml.min_age, user: config.min_release_age }) ?? 172800
		# R-C14: the list of the project (`[]` outside a project) and the list of `config.toml`.
		exclude = Age.join({ project: run.exclude, user: config.min_release_age_exclude })
		# Slice 269d2 (B7, R-NS3, Q269d2-4 (a)): an automatic choice skips a yanked compiler of the registry list.
		auto = Toolchain.domain({ releases: found.releases, now, min_age, nightly: switch.nightly, exclude }).auto.keep_if(|one| !Nightlies.is_yanked(found.yanked, one))
		facts = match run.scope {
			Outside => []
			Project(hashes) => Facts.load!(fx, { roots, keys: NoRank.keys({ hashes, auto }) })?
		}
		id = match NoRank.pick({ auto, scope: run.scope, facts }) {
			Ok(picked) => picked
			Err(Empty) => return Err(Toolchain.pick_failed({ error: Empty, releases: found.releases, host: system, switch }))
		}
		if (RocInstall.has_dir(entries, id)) return Ok({ offer: Present({ id: id }), hidden: Err(None) })
		asset = RocInstall.asset_of(found.releases, id)?
		sha = Toolchain.require_digest({ id, asset })?
		if (run.offline) return Err(Toolchain.offline_missing(id))
		# R-C16 (slice 084): the pick of a young compiler that only a pattern kept gets the note, before the download line.
		RocInstall.print_note!(fx, Bool.False, Toolchain.kept_note({ id, releases: found.releases, now, min_age, exclude }))
		# Slice 269d2 (RQ6 (c), Q651 (F)): a nightly pick while the list has a release.
		RocInstall.print_note!(fx, Bool.False, Toolchain.start_note({ id, releases: found.releases }))
		# Slice 269d2 (B6, F-D2-1, R-LV1, Q647): the pick of a registry list is checked against the log before the prompt and the download.
		RocInstall.log_check!(fx, { via: found.via, rows: found.rows, id, system, roots, offline: run.offline, env: run.env, log_key: config.log_key })?
		item = Roots.item(roots, Item.Toolchain(id))
		ctx = { roots, net: Net.from_env(run.env), now, published_at: RocInstall.published_of(found.releases, id), typed: id, id, item, asset, sha, system, source: Nightlies.digest_source(found.via), first_seen: Err(None), github: Bool.False, for_run: Bool.False, progress: config.progress, look: Off }
		hidden = Toolchain.hidden_note({ id, releases: found.releases, now, min_age, exclude, yanked: found.yanked })
		Ok({ offer: Download({ id, size: asset.size, ctx }), hidden })
	}

	## R-SO14, R-DL1 to R-DL6, R-NI5, R-SO15, R-CC4: the compiler of a fetch when nothing is installed. `listed` is the list of `<cache>/toolchains` that the caller read. The calls, in order (the L2 cases `fetch/fe-flow` run 13 and
	## `fetch/fe-none` fix them):
	##
	## | Step | Does | Rule |
	## | --- | --- | --- |
	## | 1 | `scope` is `Project(hashes)`: one `Facts.load!` (one `db_query!`) with `keys({ hashes, auto: <the ids of listed that are compiler ids> })` (no call when there is no hash or no id). `scope` is `Outside`: step 1 and step 2 are skipped (R-SO14 (2): no project, no fact) | R-SO14 (1) (a), R-CC8 |
	## | 2 | (slice 080: the old step 2, the installed compilers and their probe, is removed: R-SO24) | |
	## | 3 | `gate`. `Stop(fail)`: that failure (exit 13), no call. The gate is after steps 1 and 2: a refusal of a download never stops a command that needs none (this revises D1 of slice 072b) | R-DL5, R-DL10 |
	## | 4 | `offer!`. A failure is returned. One warning line on `stderr` for each tag that the list dropped (R-CV6, only when the command names no tag): `warning: ` and `Toolchain.changed_warning` of the change | R-SO14, R-CV1, R-CV6 |
	## | 5 | `Present(found)`: the result. No download, no default (R-SO24: the process that installed it set the default) | R-SO14, R-SO15 |
	## | 6 | `Download(offer)`: `Consent.required_want` with the id of the offer and the consent facts. `NeedTty`: one `tty!` call, `Mode.with_tty`, then again. `NeedsConsent`: `Consent.download_stop({ count: 1, size })` (exit 13). The list was read before the question, and no lock is held at that time (R-CC3 point 5) | R-DL4, R-DL5, R-HF1 |
	## | 7 | `Prompt.ask!` with `prompt` (the flag is `Ok(Yes)` when step 6 gave `Install`, else `Err(NoFlag)`). `No`: `Consent.command_declined` (exit 13) | R-DL1, R-NI5 |
	## | 8 | `RocInstall.install_offer!` (the lock of the item, the download, the extract, the default when none is set, the rename). A default that is set stays | R-CC4, R-SO24 |
	##
	## The compiler is never a `git-`, `link-` or `copy-` build (the channel is nightlies, R-NS6). The L2 cases `norank/nr1-order`, `fetch/fe-flows` and `init/it4-nocompiler` fix the calls. Slice 080 (R-SO24): step 8 sets the default under the lock of `config.toml` before the rename (inside `RocInstall.install_offer!`), so steps 5 and 9 do not call `first_default!`.
	ensure! : Fx, { roots : Roots, run : NoRank.Run, listed : List(Str) } => Try(NoRank.Got, Fail)
	ensure! = |fx, facts| {
		consent = facts.run.downloads
		match NoRank.gate({ auto: consent.auto, yes: consent.yes, flag: consent.allow, offline: consent.offline }) {
			Stop(fail) => return Err(fail)
			Go => {}
		}
		# Slice 269d2 (B6, F-D2-1): the list of the run.
		noted = NoRank.offer_noted!(fx, { env: consent.env, offline: consent.offline, scope: facts.run.scope, exclude: facts.run.exclude, toml: facts.run.?toml ?? NoRank.no_toml, list: consent.?list ?? Direct })?
		match noted.offer {
			Present(found) => Ok({ id: found.id, installed: facts.listed.append(found.id) })
			Download(download) => {
				mode = consented!(fx, consent, { id: download.id, size: download.size })?
				# Slice 294 (R-DA11, R-DA14): the look of the download, with the `Fx` that keeps the answer of the terminal (R-HF1). With drawing, the final line takes the place of the answer line.
				flag = if (mode.decided == Install) Ok(Yes) else Err(NoFlag)
				seen = WaitFlow.drawn!(mode.fx, Ask(WaitFlow.facts(consent.?wait, download.ctx.progress, consent.env)), NoRank.prompt({ id: download.id, size: download.size }), { mode: mode.mode, yes: consent.yes, flag })
				asked = Prompt.ask!(seen.fx, seen.prompt, { mode: mode.mode, yes: consent.yes, quiet: consent.quiet, flag })?
				if (asked.answer != Yes) return Err(Roots.stop_at!(fx, facts.roots, consent.env, Consent.command_declined(download.id)))
				done = RocInstall.install_offer!(seen.fx, { ..download, ctx: { ..download.ctx, look: seen.look } })?
				# Slice 338 (R-SO14, R-C7, Q742 item 2): the note of the newer compilers that `min-release-age` hides, once, after the download line.
				RocInstall.print_note!(fx, consent.quiet, noted.hidden)
				Ok({ id: done.id, installed: facts.listed.append(done.id) })
			}
		}
	}

	## R-SO19, R-SO23, R-SL7 (slice 072e): the compiler of a command as an id, with no gate, no prompt, no download and no default. A command that runs a probe, and the proxy, use it when no compiler is selected: the download is at the first probe (R-SO22) or at the consent rules of the proxy.
	## `listed` is the list of `<cache>/toolchains` that the caller read (empty by R-SO24: no compiler is selected only when nothing is installed). Slice 080: there is no installed-first step, so the only calls are those of `offer!` (the id of `Present` or of `Download`).
	## Slice 206e2: `list` as in `offer!`.
	pick_id! : Fx, { roots : Roots, env : List((Str, Str)), offline : Bool, scope : NoRank.Scope, exclude : List(Str), toml : NoRank.Toml, listed : List(Str), list ?: Nightlies.Source } => Try(Str, Fail)
	pick_id! = |fx, facts| NoRank.pick_noted!(fx, facts).map_ok(|got| got.id)

	## Slice 338 (R-SO14, R-SO22, R-C7, Design Q742 item 2): `pick_id!` with the note of `offer_noted!` (`Err(None)` when the pick is installed). The first probe prints it after the download (`Start.run_picked!`, `Start.Downloads` `hidden`).
	pick_noted! : Fx, { roots : Roots, env : List((Str, Str)), offline : Bool, scope : NoRank.Scope, exclude : List(Str), toml : NoRank.Toml, listed : List(Str), list ?: Nightlies.Source } => Try({ id : Str, hidden : Try(Str, [None]) }, Fail)
	pick_noted! = |fx, facts| {
		noted = NoRank.offer_noted!(fx, { env: facts.env, offline: facts.offline, scope: facts.scope, exclude: facts.exclude, toml: facts.toml, list: facts.?list ?? Direct })?
		match noted.offer {
			Present(found) => Ok({ id: found.id, hidden: Err(None) })
			Download(offer) => Ok({ id: offer.id, hidden: noted.hidden })
		}
	}
}

# Step 6 of `ensure!`: `Consent.required_want` for the compiler of the offer. `NeedTty` makes one `tty!` call and asks again. `NeedsConsent` is the failure `Consent.download_stop` (exit 13).
# Slice 294 (R-HF1): `fx` of the result keeps the answer of the terminal when this step asked it.
consented! : Fx, Start.Downloads, { id : Str, size : U64 } => Try({ decided : [Refuse, AutoNo, NeedsConsent, Install, Ask, NeedTty], mode : Mode, fx : Fx }, Fail)
consented! = |fx, consent, offer| {
	want = |mode| Consent.required_want({ id: offer.id, auto: consent.auto, mode, yes: consent.yes, flag: consent.allow })
	(asked, mode) = if want(consent.mode) == NeedTty {
		tty = fx.tty!()
		({ ..fx, tty!: || tty }, Mode.with_tty(consent.mode, tty))
	} else {
		(fx, consent.mode)
	}
	decided = want(mode)
	if (decided == NeedsConsent) return Err(Consent.download_stop({ count: 1, size: offer.size }))
	Ok({ decided, mode, fx: asked })
}
