# README 0.0.2: notes

Draft: `README.md` at the repo root. Not committed.

## How it was checked

| Item | Method |
| --- | --- |
| Help texts | Built a debug `tln` from the working tree (`cli/main.roc`, roc nightly-2026-11-13-03dce41, `--opt=dev`). Ran `tln help`, and `tln help <command>` for each command. |
| Output examples | Real runs in `.tmp/readme/` with HOME, XDG_* dirs set there (no ROC_CACHE_DIR). CI=1, no GitHub token. Registry: the built-in default (read only). |
| Quick start | `tln init --yes`, `tln add lukewilliamboswell/roc-parser`, `tln list`, `tln why`, `tln outdated`, `tln update`, `tln install --frozen`, `tln upgrade --dry-run`, `tln verify`, `tln audit`, `roc build main.roc` through the proxy (a copy of `tln` named `roc`). All passed. |
| Install scripts | Read `install/install.sh` and `install/install.ps1`. The scripts were not run (no network install, and `install/test.sh` is the test for them). |
| Design claims | Read from DESIGN-CLI.md (sections 1, 3, 4, 6.1, 6.2, 6.5, 6.7, 7.6) and DESIGN-RESOLUTION.md (R-NS1, R-NS2). |

In the shown output, the path of the project is shortened to `~/hello/main.roc`. The text is the same otherwise.

## Not verified

| Claim in README | Why not verified |
| --- | --- |
| `roc main.roc` runs the app | `roc` stopped with `inotify_init1 failed: .MFILE` on this machine (inotify instances are used up by other sessions). `roc build main.roc` worked and the binary printed `Hello, World!`. The README uses `roc main.roc` because `roc --help` says `roc [OPTIONS] [ROC_FILE]` runs the file (default main.roc). |
| `install.sh`, `install.ps1` run end to end, `gh attestation verify` line, Windows paths | Not run. Read from the scripts and the design only. |
| The manual install block (`grep ... \| sha256sum -c -`, `tln setup` after `mv`) | Not run against a real release. |
| `https://github.com/roc-talon/talon/issues` | Not checked. Issues may be off for the repo. |
| Log check exit codes 15 and 16 | From DESIGN-CLI.md 7.6 only. No test run with a bad log. `TALON_LOG_KEY=bad tln outdated` gave no error (outdated does not use the log), so the bad-key exit code (2) is not claimed in the README. |
| Interactive prompts (`Proceed? [Y/n]`, the first-run share prompt, the compiler download prompt) | Runs were non-interactive (CI=1). |
| `tln setup`, `tln tool update talon`, `tln tool remove talon` | Not run (network, and they change the bin dir). |
| Registry fallback to `direct` with a warning | Design R-RG9 only. |

## Findings (things that look wrong or unfinished)

1. `cli/lib/Help.roc` has `version = "0.0.2"` in the working tree only. The change is not committed (`git status` shows `M cli/lib/Help.roc`). HEAD still has `0.0.1`. The release guard in `release.yml` compares the tag with this constant. Commit it before the tag `v0.0.2`.
2. `tln add` of a package, when no `roc` is on PATH, fails with a text that does not help: `tln: error[internal]: the unit check of roc-lang/unicode 4.3.3 on nightly-2026-11-27-f79ae91 gave no result: not started: NotFound. Run the command again.` Running it again does not help. With a `roc` (a copy of `tln` named `roc`) first on PATH it worked. `--no-probe` also works with no `roc` on PATH. A user who ran `tln setup` has `roc` on PATH, so this is a case of a user with a new shell, or a CI job with no setup. The message should name the program that is missing, and the exit code should be 18 (`environment`). Not changed here.
3. `tln init` asks for the compiler download only in interactive mode. In the quick start the README says "it asks first, unless you use `--yes`". In non-interactive mode the download starts with no prompt (DESIGN-CLI.md R-DL4, R-NI12). This is true to the design. The README does not say it.
4. The help of `tln share` has no flags and no list of the sub words in its text (`tln help share on` exists). Not a problem for the README.
5. `tln x` help says `Flags for every command` without `--json` (it rejects it). The README says the same.

## Open questions

| # | Question |
| --- | --- |
| 1 | Is `https://github.com/roc-talon/talon/issues` the place for bug reports? The README links it. |
| 2 | The licence in `LICENSE` is UPL 1.0. Does the README need a licence line with the name? (It links `LICENSE` only.) |
| 3 | Should the README show the `--json` envelope (`schema`, `command`, `ok`, `data`, `error`)? It is in DESIGN-CLI.md 3. The draft does not show it, to stay short. |
| 4 | Should the README list a project example with `talon.toml` and `[scripts]`? The draft names the file and the tables only. |
| 5 | The draft says the design is `DESIGN-RESOLUTION.md` and `DESIGN-REGISTRY.md` too, in the contributors table. The request named three files (DESIGN.md, DESIGN-CLI.md, TESTING.md). Remove the two rows if the README must link three only. |
| 6 | The Status section says "Not built yet: advisories, scanner hook, asset mirror" (DESIGN.md phase P3). Is this list right for 0.0.2? |
| 7 | Windows: `install.ps1` installs `tln-x64win.exe` also on ARM64. The README says so in the file table only. |
| 8 | Registry-down behaviour (fallback to `direct` for the built-in default only) is in the README. Confirm this is wanted in the first public text. |

## Answers of the user (2026-12-01)

| Item | Result |
| --- | --- |
| Issues link | Kept. |
| Licence | One line added: UPL 1.0, link to `LICENSE`. |
| Contributor links | DESIGN-RESOLUTION.md and DESIGN-REGISTRY.md kept. |
| Fall back to `direct` (R-RG9) | Verified in code and tests. Code: `cli/lib/Fallback.roc:14-19` (the warning, only for the built-in default: `cli/lib/Registry.roc:257`), `cli/lib/PickFlow.roc:233-238` (only the first registry request falls back). Tests (L2): `tests/commands/cases/registry/rg9-default-down/` (exit 0, the warning on stderr) and `rg9-later-down/` (a later failure is exit 15). The old README sentence was too broad: the fall back is for the first registry request only, and for a no-answer or a 5xx. A log that does not answer is exit 15 with no fall back (`cli/lib/LogProof.roc:224`, R-LV11). The README now says this. |
| `tln add` on a fresh cache | Fails today (slice 264). The README keeps the intended behaviour. |
