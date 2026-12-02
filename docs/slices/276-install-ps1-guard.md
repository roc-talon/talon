# 276 The truncation guard of install.ps1, a CI test for it, and the install tests on every push

Phase: P2. Status: code written (install.ps1), 2026-12-02; Parse mode 26 of 27 green; Windows CI job not run yet. Ids: slice 276, Q656 (Design 9), G-C286. Rule ids R-IS14 and later are placeholders (not checked against the design).
Request of the user: "add a truncation guard and CI test for install.ps1". Parity with `install.sh` (part 3) is a scope question for the user.
Prototype and probes (not product code): `research/install-ps1-guard/` (`cutserver.py`, `irm-cut.ps1`, `cuts.ps1`, `forms.ps1`, `install-guarded.ps1`).

## 1. What was checked

Run: `mcr.microsoft.com/powershell:latest` (pwsh 7.4.2, Linux), `docker run --memory 4g`, inside the heavy slot (`systemd-run` 16G). Windows PowerShell 5.1 was NOT run (no Windows machine here).

| Question | How | Result |
| --- | --- | --- |
| Does `irm` return a cut body without an error? (pwsh 7) | `cutserver.py` serves `install.ps1` 4 ways, `irm-cut.ps1` reads each | Content-Length larger than the data sent: error `The response ended prematurely`. Chunked with no end chunk: the same error. Close-delimited (no length, no chunked): NO error, `irm` returns 3255 of 6511 characters. |
| Same on 5.1? | Not run. | Unknown. 5.1 (.NET Framework) is known to throw for a Content-Length mismatch, but it is not proven here. A close-delimited body gives no error on any client. So the guard is needed in any case. |
| Which cuts of the present `install.ps1` run install code under `iex`? | `cuts.ps1` cuts after each statement end (parser AST, 146 ends), runs each cut with `iex` in a child pwsh, dead download base | 17 of 146 cuts run install code (print `This installs`, 12 make the bin dir). They are the ends at lines 73 to 90 (before the `try`) and 138 to 145 (after the `finally`). A cut inside lines 91 to 137 is a parse error: runs nothing. The lead's reading is right. |
| Cut at 138 to 145 | Same | Cut at 138 (after the `finally`) installs `tln.exe` and never runs `tln setup`: the install is half done and says nothing. A cut at 141 to 145 runs `tln setup` without its flags (`--yes` and `--no-modify-path` are lost). |
| The same test on the prototype with the guard (part 2) | `cuts.ps1 install-guarded.ps1` | 148 cuts. Only the last cut, the whole script, runs install code. |
| Cut in the name `Install-Tal` | `forms.ps1` | `The term 'Install-Tal' is not recognized`: a command-not-found error, runs nothing, harmless. |
| `& ([scriptblock]::Create(...)) -Version 1.2.3` on the prototype | `forms.ps1` | Works: the label says `Talon 1.2.3`. Plain `iex` also works (the `param()` block at the top of an `iex` string is accepted). |
| `$ErrorActionPreference` after `iex` | `forms.ps1` | The prototype leaves the session value as it was (`Continue`): the settings are local to the function. The present script sets `Stop` and strict mode in the scope of the user (by the rules of `iex`, not run here). |
| `file://` with `Invoke-WebRequest` | `install/test.sh` comment: pwsh 7 does not read `file://`. 5.1: not run. | Do not use `file://` in the PowerShell test: use a local HTTP server on both shells. |

## 2. Decision proposals

### 2.1 The guard (Q656 part A, recommended: yes)

| Part | Rule |
| --- | --- |
| Shape | Line 1 to the `param()` block stay as they are. Then `function Install-Talon { <the whole present body, with its helper functions inside> }`. The LAST line is `Install-Talon`, with no argument. |
| Why no argument | A cut inside `Install-Talon -Version $Version -Yes:$Yes -NoModifyPath:$NoModifyPath` could drop a switch and still run. With no argument, every cut of the last line is the name `Install-Tal...` (not found) or the full call. The function reads `$Version`, `$Yes`, `$NoModifyPath` from the script scope. |
| `param()` | Stays the first statement of the script, so `& ([scriptblock]::Create((irm ...))) -Version 0.3.1` (line 6, R-S4) and `$env:TALON_VERSION` under `irm \| iex` work as now. A cut in or after `param()` defines nothing that runs. |
| `Fail` | Unchanged: `if ($PSCommandPath) { exit }` else `throw`. `exit` in a function of a file script ends the script. `throw` goes out of the function to the user. Tested in the prototype (throw form). |
| Side gain | `$ErrorActionPreference` and `Set-StrictMode` are set inside the function: they no longer leak into the shell of the user under `iex`. |
| What it does not cover | A cut that is a whole statement end AFTER the call has no later text: that is the full script. Cuts inside the comment block `<# ... #>` are parse errors. |

Alternative that was considered: one script block `& { ... }` with a call. Same guarantee, but the named function gives a clear error text for a cut name. Not recommended: no gain.

### 2.2 Parity with install.sh (Q656 part B, QUESTION for the user: scope)

| Item | install.sh rule | Cost in install.ps1 | Recommendation |
| --- | --- | --- | --- |
| Sums first, skip when the installed `tln.exe` has the same sha256 and starts | R-IS12 | Medium: move the `sha256sums.txt` download before the `.exe`, compare `Get-FileHash` of `$Bin\tln.exe`, run `--version`, skip rename. A running `tln.exe` can be read for a hash, so no new problem. | YES, same slice: it is the same rule text and the repair run (R-S4) becomes fast. Risk: low. |
| Note for another `tln.exe` on PATH | R-IS13 | Small: `Get-Command tln.exe` and compare the folder with `$Bin` and `~\.local\bin`. | YES, same slice. |
| Not in scope either way | | | The attestation step stays as it is. |

If the user says no, parts 3 and 4 stay the same, and only the guard cases are tested.

## 3. The test file install/test.ps1 (new)

Plain PowerShell asserts, no Pester (no module download; Pester 3.4 on 5.1 and Pester 5 on 7 differ). A small `Assert-That` and a pass/fail counter, exit 1 on a fail, the output format of `install/test.sh` (`ok   text`, `FAIL text`).
Run as `powershell -NoProfile -File install/test.ps1` and `pwsh -NoProfile -File install/test.ps1`. Parameter `-Only Parse` runs the cases that need no Windows.

### 3.1 Fakes

| Fake | How |
| --- | --- |
| Release | A folder `rel/latest/download/` and `rel/download/v0.3.1/` with `tln-x64win.exe` and `sha256sums.txt` (as `release()` in `test.sh`). Served by `python3 -m http.server` on `127.0.0.1` (the runners have Python; the same method as `test.sh` for pwsh). `TALON_DOWNLOAD_BASE=http://127.0.0.1:<port>/rel`. Not `file://`. If Python is not wanted: `System.Net.HttpListener` on `127.0.0.1` (works on 5.1 and 7; the prefix needs no admin for a loopback host, NOT verified here). |
| `tln.exe` | A `.cmd` cannot be `tln.exe`. Compile a console exe with `csc.exe` of .NET Framework 4 (`$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe`), which both shells can call. `Add-Type -OutputAssembly` is NOT used: pwsh 7 does not support it. One source, 3 builds: `/define:` for the version `0.4.0`, `0.3.1`, and `BAD` (exit 3 on `--version`). The exe: `--version` prints `tln <v>` and appends its path to `version.log`; `setup` writes its arguments to `setup.log` next to the exe. |
| Machine | `LOCALAPPDATA` = a temp folder, `HOME`/`USERPROFILE` too, `PROCESSOR_ARCHITECTURE=AMD64`, `CI=true`, PATH with no `gh` (a fake `gh.cmd` for the attestation cases, as in `test.sh`). Temp files go in `RUNNER_TEMP` or `.tmp\`, never `/tmp`. |
| Child shell | Each case runs the script in a child process of the same shell (`powershell.exe` or `pwsh`), so `exit` and a throw do not end the test. |

### 3.2 Cases

| Case | Rules | Assert | Windows only? |
| --- | --- | --- | --- |
| install the newest | R-IS1 R-IS5 R-IS6 | exit 0, `tln.exe` is the 0.4.0 exe, `setup.log` is `setup --no-modify-path`, no temp file in bin | yes (real `.exe`) |
| `-Version v0.3.1 -Yes` and `TALON_VERSION`, `TALON_YES=1` under `iex` | R-S4 R-EV10 R-NI15 | `setup.log` is `setup --yes`, 0.3.1 installed | yes |
| `& ([scriptblock]::Create(...)) -Version` form | R-S4 | same as above | yes |
| re-run, same release | R-IS12 (if B yes) | output says skipped, `version.log` has 1 line only for the `--version` of the check, setup runs | yes |
| sha256 mismatch | R-IS3 R-IS7 | exit 16 (file run), old `tln.exe` kept, no temp file | yes |
| missing release (404) | R-IS7 | exit 15 | no |
| no sha line for the asset | R-IS3 | exit 16 | no |
| does not start keeps the old one | R-S3 R-IS5 | the `BAD` exe: exit 1, old `tln.exe` kept, no temp file, no `setup.log` | yes |
| non-interactive, no prompt | R-IS4 R-NI15 | output has `Non-interactive mode: no prompt`, no `Proceed?` | no |
| throw under `iex` | R-IS7 | `iex` form in a child: the child exit code is 0 or the error is catchable, the shell is not closed; file form exits 15 | no |
| another `tln.exe` on PATH (if B yes) | R-IS13 | note in output | yes |
| arch ARM64 note, arch x86 error | R-IS2 | text and exit 1 | no |
| truncation, every statement end | R-IS14 | see 3.3 | no |
| guard present in the shipped file | R-IS14 | the AST of `install.ps1` has exactly one top-level call, the last statement is the command `Install-Talon` with no argument | no |

Revert check (TESTING.md 7, org rule): remove the guard (call the body at top level) and see the truncation case fail; then keep the guard. Run only that one mutation.

### 3.3 The truncation case

1. Parse `install.ps1` with `[Parser]::ParseInput`. Collect `EndOffset` of every `StatementAst` (nested too: 148 for the prototype).
2. For each offset, `iex` the cut in a child shell with a dead base (`http://127.0.0.1:9`) and a fresh `LOCALAPPDATA`.
3. Assert for every cut except the full text: the bin dir is not made, `setup.log` and `tln.exe` do not exist, the output has no `This installs` and no `downloading`.
4. Also cut after each token (not only each statement end) of the last 3 lines, to catch the `Install-Tal` family.
5. Assert the full text DOES start (output has `This installs`): the test must be able to fail.

Speed: 148 child shells. pwsh start is about 0.3 s on Linux, 5.1 on Windows about 0.5 to 1 s: 1 to 2 minutes. Cheaper: one child shell for all cuts (loop with `iex` in a script block inside the child, each cut with its own env). Recommend that, because the cuts need no new process (a throw is caught with `try`).

### 3.4 What runs on Linux

| Part | pwsh on Linux | Windows needed |
| --- | --- | --- |
| Parse, AST, every truncation cut, guard shape, 404, no sha line, prompt text, arch, throw/exit codes | yes (checked here: `cuts.ps1`, `forms.ps1`) | no |
| Real `tln.exe`, 5.1 behaviour, install, re-run, mismatch, does-not-start, PATH note | existing `install/test.sh` with `PWSH=` fakes the target on Linux (shell-script fake `.exe`, `chmod +x`): the install and mismatch cases are already there | the real exe and the 5.1 differences |
| Windows PowerShell 5.1 | no | yes (`powershell.exe` on `windows-latest`) |

So `install/test.ps1 -Only Parse` runs on ubuntu in `ci.yml` and in a container here:
`docker run --rm --memory 4g -v "$PWD:/w" -w /w mcr.microsoft.com/powershell:latest pwsh -NoProfile -File install/test.ps1 -Only Parse` (inside the heavy slot).

## 4. CI

### 4.1 Facts

| Fact | Where |
| --- | --- |
| `ci.yml` (push to main/master, pull request) does NOT run `install/test.sh`: its job `fast` runs `scripts/test.sh`, which has no install step | `.github/workflows/ci.yml`, `scripts/test.sh` |
| `release.yml` job `publish` (ubuntu-latest, timeout 15) runs `install/test.sh dash bash` at tag time only | `.github/workflows/release.yml` line 84 |
| `nightly.yml` is ubuntu only, 90 minutes | `.github/workflows/nightly.yml` |

### 4.2 Proposal (Q656 part D)

A new job `install` in `ci.yml`, next to `fast`. No path filter (the job is short; a filter needs a third-party action or a second workflow; `ci.yml` has none today). Estimated time: ubuntu 2 minutes, macOS 2 minutes, Windows 3 minutes (not measured).

```yaml
  install:
    runs-on: ${{ matrix.os }}
    timeout-minutes: 15
    strategy:
      fail-fast: false
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
    defaults:
      run:
        shell: bash
    steps:
      - uses: actions/checkout@v4

      - name: Linux tools
        if: runner.os == 'Linux'
        run: sudo apt-get install -y dash busybox-static

      # install/test.sh uses sha256sum in its own helpers: GNU tools first on macOS, as in the fast job.
      - name: macOS tools
        if: runner.os == 'macOS'
        run: |
          brew install coreutils
          echo "$(brew --prefix)/opt/coreutils/libexec/gnubin" >> "$GITHUB_PATH"

      - name: install.sh (Linux)
        if: runner.os == 'Linux'
        run: PWSH="$(command -v pwsh)" install/test.sh dash bash "busybox sh"

      - name: install.sh (macOS)
        if: runner.os == 'macOS'
        run: install/test.sh /bin/sh bash

      - name: install.ps1, parse and truncation (Linux)
        if: runner.os == 'Linux'
        shell: pwsh
        run: ./install/test.ps1 -Only Parse

      - name: install.ps1 on pwsh 7
        if: runner.os == 'Windows'
        shell: pwsh
        run: ./install/test.ps1

      - name: install.ps1 on Windows PowerShell 5.1
        if: runner.os == 'Windows'
        shell: powershell
        run: ./install/test.ps1
```

| Job part | Risk |
| --- | --- |
| `busybox-static` name and the `busybox sh` shell of `test.sh` | not run here: check on the first run |
| `test.sh` on macOS (`/bin/sh` is bash 3.2 in POSIX mode; `mktemp`, `ls -A`, `sed`, `python3 -I` in `trun`) | NOT verified: the first red run may need small fixes in `test.sh`. If it is more than small, run macOS with `bash` only and open a question |
| `release.yml` `publish` | keep `install/test.sh dash bash`; add `PWSH=pwsh` and a step `pwsh ./install/test.ps1 -Only Parse`, so the file that is attached is the file that was tested. `publish` stays ubuntu: the Windows part already ran in `ci.yml` on the same commit. |

### 4.3 Real install of the newest release through roc-talon.org (network)

Recommendation: in `nightly.yml`, NOT in the `install` job of `ci.yml`.

| Reason | |
| --- | --- |
| A push must not fail because of the network, GitHub or the Worker | `ci.yml` has no network test today |
| It tests the release that exists, not the commit | not what a push can change |
| Today it cannot pass: README notice says 0.0.2 is not released yet | add the job after the first release |
| Where | new nightly jobs `install-real` on `macos-latest` (`curl -fsSL https://roc-talon.org/install.sh \| sh`, CI=true), `ubuntu-latest` and `windows-latest` (`irm https://roc-talon.org/install.ps1 \| iex`); then `tln --version` and `tln tool ls` |
| Rule | R-IS9 (the Worker redirects), R-IS10 stays: a CI file that is not this smoke test uses the `download/v<version>` URL |

## 5. Rule texts (proposals, TW24 for the wording)

| Id | Text |
| --- | --- |
| R-S7 (change) | After "it runs `install/test.sh`": add "and `install/test.ps1 -Only Parse`". Add: "`ci.yml` runs the install tests on each push and pull request: `install/test.sh` on Linux and macOS, `install/test.ps1` on Windows PowerShell 5.1 and PowerShell 7." |
| R-IS11 (change) | Add the second sentence of R-IS14 by reference: "`install.ps1`: R-IS14." Its title says `install.sh`: keep it and add R-IS14. |
| R-IS14 (new) | A cut `install.ps1` runs no command: the whole run is in the function `Install-Talon`, and the last statement is the call `Install-Talon` with no argument. A script that is cut before the call defines the function only. A script that is cut inside the call name is a command-not-found error. A test cuts the script at each statement end and checks that nothing runs (Design Q656). |
| R-IS12, R-IS13 (change, only if part B is yes) | Replace `install.sh` with `install.sh` and `install.ps1`. For `install.ps1`: `tln.exe`, the folder `$Bin` and `~\.local\bin`. |
| R-IS1 (change) | Add "PowerShell 7 too: both are tested in CI (R-S7)". |
| README | Optional, one sentence in the install section: "A cut download of either script runs nothing." Recommendation: no; the README states results, not mechanisms. |

## 6. Questions (TW17, to go into Design 9 as Q656)

| Id | Question | Recommendation | Blocks |
| --- | --- | --- | --- |
| Q656-A | Guard form: the function with an argument-free last call (2.1)? | Yes | the tests of the guard |
| Q656-B | Parity with install.sh: R-IS12 (sums first, skip) and R-IS13 (PATH note) in install.ps1 in this slice? | Yes, both, same slice | only the cases marked "if B yes" |
| Q656-C | Test tool: plain PowerShell asserts, Python HTTP server for the fake release, `csc.exe` for the fake `tln.exe`? | Yes | no (the HttpListener fallback is open) |
| Q656-D | Job `install` in `ci.yml` on every push, no path filter, with macOS? | Yes | no |
| Q656-E | Real install smoke test on 3 systems in `nightly.yml`, after the first release? | Yes, later | no |
| Q656-F | 5.1 `irm` behaviour on a cut body is unproven. Accept (the guard does not depend on it) or test it on the Windows runner (a server that cuts, in `test.ps1`)? | Add the test: 5.1 and 7 then show the facts in CI | no |

Blocking for the test agent: Q656-A and Q656-B. The others have a safe default.

## 7. Test list for the slice (after the review)

`install/test.ps1` cases of 3.2, the Linux part of 3.4 first (red against the present `install.ps1`: the truncation case fails with 17 cuts), then the guard (green). Revert check: one mutation (guard removed).
