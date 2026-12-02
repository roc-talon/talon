# 275 login-shell-path

Phase: P1. Status: code (green: L0 172, L2 20, L3 setup 2 and tools/rm 3 pass; revert check 6 of 6 caught; verify open). Ids: slice 275, Q655, G-C285. Follows `docs/install-site.md` G4 and Design Q646 ("Not in this slice: `tln setup` and login shells"). Decision (Design Q655, user 2026-12-02): on stock Ubuntu a skel user's `bash -lic` may have `~/.local/bin` in `PATH` 2 times, because the skel `~/.profile` adds it with its own unguarded line after it sources `~/.bashrc`; this is accepted, and Talon's marker line stays once per file.

User request: "fix discovering `tln` on login shells".

## 1. Problem (measured)

Today `tln setup` writes one line to one file, chosen by `SHELL` (`cli/lib/Setup.roc:148-153`): `~/.bashrc`, `~/.zshrc` or `~/.config/fish/conf.d/talon.fish`. It writes nothing when the bin dir is on `PATH` (`cli/lib/SetupFlow.roc:322`).

| Shell start | Reads | Today finds `tln`? | Evidence |
| --- | --- | --- | --- |
| ubuntu:24.04, root, `bash -ic` | `/etc/bash.bashrc`, `~/.bashrc` | Yes | lead, measured |
| ubuntu:24.04, root, `bash -lc` | `/etc/profile`, `~/.profile` (root: sources `.bashrc`, no `.local/bin` part) | No: `.bashrc` returns early when not interactive (`case $- in *i*) ;; *) return;; esac`), and the line is at the end | lead and this slice, measured |
| ubuntu:24.04, user from `/etc/skel`, `bash -lc` and `sh -lc` | `~/.profile` of skel | Yes, but not by Talon: skel `.profile` adds `~/.local/bin` when the dir exists at login | this slice, measured |
| ubuntu:24.04, user, `bash -c` (not login, not interactive) | nothing | No | this slice, measured. Out of scope (6) |
| alpine:3, `sh -lc` (busybox ash) | `/etc/profile`, `~/.profile` | No: Alpine has no `/etc/skel` and no `.local/bin` part | lead, measured |
| macOS Terminal, bash | first of `~/.bash_profile`, `~/.bash_login`, `~/.profile` | No | bash(1) |
| macOS Terminal, zsh (default) | `.zshenv`, `/etc/zprofile` (`path_helper`), `.zprofile`, `.zshrc`, `.zlogin` | Yes (`.zshrc`) | zsh(1) |
| `zsh -lc` (login, not interactive) | `.zshenv`, `.zprofile`, `.zlogin` | No | zsh(1) |
| `fish -lc`, `fish -ic` | `conf.d/*.fish` always | Yes | fish(1) |

Key facts:

- bash login reads only the first of `~/.bash_profile`, `~/.bash_login`, `~/.profile`. A new `~/.bash_profile` on Linux stops bash login from reading `~/.profile` (trap: never create it).
- A new `~/.profile`, `~/.zprofile` or `~/.zshrc` shadows no other file.
- Ubuntu `~/.profile` sources `~/.bashrc` (when bash). So a line in both runs two times in an interactive login bash.

## 2. Reference tools

| Tool | Form | Files |
| --- | --- | --- |
| rustup | `~/.cargo/env` (sh, adds the dir only when it is not on `PATH`), one `. "$HOME/.cargo/env"` line in each file | `~/.profile` always; `~/.bash_profile`, `~/.bash_login`, `~/.bashrc` when they exist; `$ZDOTDIR/.zshenv` when zsh is installed; fish `conf.d/rustup.fish` |
| uv (cargo-dist installer) | `~/.local/bin/env` (sh, guarded), a source line | `~/.profile`; existing bash files; `.zshrc` and `.zshenv`; fish `conf.d` |
| deno | `~/.deno/env` (sh, guarded), a source line, asks | `.bashrc`, `.bash_profile`, `.zshrc`, fish |
| bun | raw `export` lines | `.bashrc` (macOS: `.bash_profile`), `.zshrc`, fish `config.fish` |
| nvm | raw source lines | first that exists of `.bashrc`, `.bash_profile`, `.zshrc`, `.profile` |

Most tools now use a guarded form and write both the login file and the interactive file.

## 3. Recommended design

### 3.1 Files (question 1)

`<home>` is `HOME`. `<z>` is `ZDOTDIR` when set and not empty, else `HOME` (zsh reads its files there). The same rule on Linux and macOS: no `Os` branch.

| `SHELL` (last path part) | Files that setup writes (in this order) | Created when missing |
| --- | --- | --- |
| `bash` | `<home>/.profile`; the first that exists of `<home>/.bash_profile`, `<home>/.bash_login`; `<home>/.bashrc` | `.profile`, `.bashrc`: yes. `.bash_profile`, `.bash_login`: never (only appended when it exists) |
| `zsh` | `<home>/.profile`, `<z>/.zprofile`, `<z>/.zshrc` | yes (no file shadows another) |
| `fish` | `<home>/.profile`, `<home>/.config/fish/conf.d/talon.fish` | yes |
| `sh`, `dash`, `ash`, `ksh`, `mksh`, `yash` | `<home>/.profile` | yes |
| other, or `SHELL` not set | `<home>/.profile`, and the note of today (`NoShell`) with the line | yes |

Why `~/.profile` for each shell: `sh`, `dash` and busybox `ash` login shells read only this file; bash login reads it when there is no `.bash_profile`; many Linux display managers source it, so GUI apps (an editor that runs `roc`) get the dir. rustup does the same.

Why `.zprofile` and not `.zshenv`:

| | `.zprofile` (recommended) | `.zshenv` |
| --- | --- | --- |
| `zsh -lc`, Terminal tab | yes | yes |
| `zsh -c` script (no login) | no | yes |
| Order on macOS | after `/etc/zprofile` (`path_helper`), so the dir stays first and Talon's `roc` wins (R-ST3) | before `path_helper`, which moves the dir after `/usr/local/bin` and `/opt/homebrew/bin`: a Homebrew `roc` wins |
| Runs for | login shells | every zsh, also each script |

Trade-off: a `zsh -c` script started from a GUI app does not see the dir. Question Q655-d.

### 3.2 Line form (question 2)

| Option | Pro | Con |
| --- | --- | --- |
| A. One guarded line in each file (recommended) | No new file to own and remove (R-RM8 stays "remove the marker lines"). No error at each shell start when the data dir is deleted. Same strip code as today | The logic is in user files. A later change needs an edit of each line (the marker finds them) |
| B. One env file (`<data>/talon/env`, `env.fish`) and a `. "<file>"` line in each profile | The logic can change in one place (rustup, uv, deno) | One more file for R-RM8 and R-ST6. A deleted data dir gives `No such file` at each shell start. The env file must stay in option 1 and 3 of `tool rm talon` (tools stay), so it lives in the data dir and a new owner rule is needed |

Line of option A (proposal, TW24). One line, so the marker strip works:

| Shell | Line |
| --- | --- |
| sh, bash, zsh | `case ":$PATH:" in *":<dir>:"*) ;; *) export PATH="<dir>:$PATH" ;; esac # talon: added by tln setup` |
| fish | `fish_add_path "<dir>" # talon: added by tln setup` (already idempotent) |

Checked in this slice: the line run two times gives the dir one time in `PATH` in dash, bash and busybox ash. zsh and fish: the container check of section 5 (zsh is not on this machine).

Placement: setup still appends at the end. In `.bashrc` the line stays after the early `return`, which is correct: `.bashrc` is the interactive file, and `bash -lc` gets the dir from `.profile` (or `.bash_profile`). With Ubuntu `.profile` sourcing `.bashrc` first, the guard stops a second copy.

### 3.3 Repair of existing installs (question 3)

`M` = the known profile files (3.1 for every shell, plus the files of `Setup.profiles` today) that have the marker. `T` = the target files of 3.1 for this `SHELL`. `W` = the files of `T` without the marker.

| Bin dir on `PATH` | `M` | `W` | Result |
| --- | --- | --- | --- |
| no | any | not empty | One R-NI14 prompt for all of `W`, then the writes |
| no | any | empty | `Present` (today: `Keep`) |
| yes | empty | any | `OnPath`: no write. The user manages `PATH` (for example the skel `.profile` of Ubuntu) |
| yes | not empty | not empty | Repair: one R-NI14 prompt for all of `W`. Talon wrote a line before, so it completes its own set |
| yes | not empty | empty | `Present` |

So a user with today's `.bashrc` line who runs `install.sh` (R-IS6) or `tln setup` again in an interactive bash gets `.profile` (and an existing `.bash_profile`) added. `tln tool update talon` does not run this step (R-S3): question Q655-e.

Old line form: today's line `export PATH="<dir>:$PATH" # talon: added by tln setup` has no guard. Recommendation: setup replaces a marker line of the old form with the new form at the same place (R-ST12: "out of date"; R-ST6 allows it, Talon wrote the line). A marker line with any other text is kept. Question Q655-c.

Prompt R-NI14 (proposal, TW24): one prompt, default yes, the files in the order of 3.1:

```
Add /home/u/.local/bin to PATH in /home/u/.profile, /home/u/.bashrc? [Y/n]
```

Answer line: `adding /home/u/.local/bin to PATH in /home/u/.profile, /home/u/.bashrc`. The answer is one for all files.

### 3.4 Removal (question 4)

`tln tool rm talon --remove-tools` (R-RM8 option 2) strips the marker lines (`Setup.profile_strip`) from each of:

| File | Why |
| --- | --- |
| `<home>/.profile` | 3.1, all shells |
| `<home>/.bash_profile`, `<home>/.bash_login`, `<home>/.bashrc` | bash |
| `<z>/.zprofile`, `<z>/.zshrc`, and `<home>/.zprofile`, `<home>/.zshrc` when `<z>` is not `<home>` | zsh. `ZDOTDIR` of the day of setup is not known, so both |
| `<home>/.config/fish/conf.d/talon.fish` | fish |

A file that is empty after the strip is deleted (proposal: today it is written empty). It had only Talon's line, and an empty `.profile` or `talon.fish` has the same effect as no file. Exception: `.bash_profile` and `.bash_login` are never deleted, only written (Talon never creates them, and an empty one still stops bash login from reading `.profile`). See Q655-f. Options 1 and 3: no change (the lines stay, as today). R-RM11 (1) (`GITHUB_PATH`) is unchanged.

### 3.5 Unchanged (question 5)

| Item | Change |
| --- | --- |
| `GITHUB_PATH` (R-ST4) | None. A CI job reads no profile. It still has priority over the profile files |
| `--no-modify-path` | None in effect: no file is written. It prints the line and the list of files of `W` |
| Windows user `Path` (R-HF11, R-LY9 Windows column) | None |
| Completions (R-ST5) | None. `sh`-family shells get no completion file |
| R-ST16 (first default compiler) | None. Slice 269 owns it |

## 4. Rules (proposed text)

R-ST4 (changed): "If the bin dir is not on `PATH`, or it is on `PATH` and a profile file has the marker line (R-ST17), Talon asks one time (prompt R-NI14, default yes) to add one line to each profile file of R-ST18 that does not have the marker. The line adds the bin dir only when it is not on `PATH` (R-ST19). Each line has a marker comment, so `tln tool rm talon` can find it (6.5). On Windows, ... (unchanged). `--no-modify-path` skips it and prints the line and the files. When `GITHUB_PATH` is set ... (unchanged)."

| # | Rule (new) |
| --- | --- |
| R-ST17 | Repair: when the bin dir is on `PATH` and no known profile file (R-RM8 list) has the marker, setup changes no profile file. When at least one has it, setup adds the line to each R-ST18 file without it. A marker line in the old form (no guard) is replaced with the R-ST19 form at the same place. |
| R-ST18 | The profile files, by the last part of `SHELL`: bash: `~/.profile`, the first that exists of `~/.bash_profile` and `~/.bash_login`, `~/.bashrc`. zsh: `~/.profile`, `$ZDOTDIR/.zprofile`, `$ZDOTDIR/.zshrc` (`$ZDOTDIR` else `HOME`). fish: `~/.profile`, `~/.config/fish/conf.d/talon.fish`. `sh`, `dash`, `ash`, `ksh`, `mksh`, `yash`, other or none: `~/.profile`. Talon never creates `~/.bash_profile` or `~/.bash_login`: a new one stops bash login from reading `~/.profile`. Reason: bash and zsh login shells (macOS Terminal, `bash -l`, `ssh`) and `sh` login shells do not read `.bashrc` or `.zshrc`. |
| R-ST19 | The line for sh, bash and zsh adds the bin dir only when it is not a part of `PATH`, so a file that sources another (Ubuntu `.profile` sources `.bashrc`) gives the dir one time. fish uses `fish_add_path`. |

R-RM8 (changed): the Tools row "the `PATH` line of `tln setup`" becomes "the `PATH` lines of `tln setup` in each file of R-ST18 for every shell (6.7), with `.zprofile` and `.zshrc` in both `ZDOTDIR` and `HOME`. A file that is empty after the strip is deleted."

R-NI14 (row text): "Add the bin dir to `PATH` in the shell profile files (one prompt for all files)".

R-LY9 (Linux and macOS column): "One line in each shell profile file (R-ST18)".

README `README.md:27` (proposal): "... and adds this directory to `PATH`: with one line in `~/.profile` and in the files of your shell (`.bashrc` and an existing `.bash_profile`; `.zprofile` and `.zshrc`; the fish `conf.d` file), so login shells and interactive shells find `tln`, or in your user `PATH` on Windows. A second run adds no second line. If you installed Talon before 0.0.2, run the install line again (or `tln setup`) to add the login files."

## 5. Code shape and tests (question 6)

### 5.1 Pure functions (`cli/lib/Setup.roc`), sketch

| Function | Today | New |
| --- | --- | --- |
| `Shell` | `[Bash, Zsh, Fish]` | `[Bash, Zsh, Fish, Posix]` (`Posix` = the sh family; completion functions give nothing for it) |
| `shell_of` (`:139`) | `Str -> Try(Shell, [Unknown])` | same signature; `sh`, `dash`, `ash`, `ksh`, `mksh`, `yash` give `Ok(Posix)` |
| `profile` (`:148`) | one file | removed, replaced by `candidates` and `targets` |
| new `candidates` | | `{ home : Str, zdotdir : Str } -> List(Str)`: every known profile file (the R-RM8 list). One `read_files!` of all of them |
| new `targets` | | `{ home : Str, zdotdir : Str, shell : Try(Shell, [Unknown]), exists : List(Str) } -> List({ path : Str, form : [Sh, Fish] })` (R-ST18; `exists` decides `.bash_profile` / `.bash_login`) |
| `path_line` (`:174`) | `{ shell, dir }` | `{ form : [Sh, Fish], dir : Str } -> Str` (R-ST19 guarded form) |
| `profile_edit` (`:182`) | per file, `Keep` when marker | `{ form, dir, existing } -> [Keep, Write(Str)]`; also rewrites an old-form marker line (R-ST17) |
| new `path_plan` | | `{ on_path : Bool, dir : Str, targets : List({ path, form }), files : List((Str, Try(Str, [NotFound]))) } -> [OnPath, Present, Pending(List({ path : Str, content : Str }))]` (the table of 3.3) |
| `profiles` (`:156`) | 3 files | `{ home, zdotdir } -> List(Str)` = `candidates` |
| `profile_strip` (`:160`) | `[Keep, Write(Str)]` | `Str -> [Keep, Write(Str), Delete]` |

Command code: `SetupFlow.path_step!` (`cli/lib/SetupFlow.roc:320`) reads `candidates` in one `read_files!`, calls `targets` and `path_plan`. `PathPlan.Pending` holds a list. `write_path!` (`:452`) does one `write_atomic!` with all files. `Consent.setup_modify_path` (`cli/lib/Consent.roc:74`) takes `targets : List(Str)`. `SetupText.PathResult` (`cli/lib/SetupText.roc:14`) `Added` and `Declined` hold `targets : List(Str)`. `TalonRemoveFlow.strip_profiles!` (`cli/lib/TalonRemoveFlow.roc:307`) handles `Delete` (an `Fx` delete call).

Output proposal (TW24): human line `PATH: added <dir> to <f1>, <f2>`; declined: `PATH: not changed. To add <dir>, put this line in <f1>, <f2>: <line>`. `--json` `data`: `path` keeps its values; new field `path_files` (list of the files written, or that would be written when `declined`).

### 5.2 Tests today

| Layer | Path | Covers |
| --- | --- | --- |
| L0 | `tests/unit/SetupTest.roc:118-178` | `shell_of`, `profile`, `path_line`, `profile_edit`, `github_edit` |
| L0 | `tests/unit/SetupTest.roc:240-` | `profiles`, `profile_strip` |
| L0 | `tests/unit/TalonRemoveTest.roc` | remove plan |
| L2 | `tests/commands/cases/setup/st1-flow`, `st3-gaps` (`.bashrc` in `expect/tree.diff`), `st2`, `st4` to `st12` | the flow calls |
| L2 | `tests/commands/cases/tool/rm1-default`, `rm2-options`, `rm4-stops`, `rm7-stale-recorded` (given `.bashrc`) | R-RM8 strip |
| L3 | `tests/scenarios/setup/st1-setup-real` | real setup, `SHELL=/bin/bash`, `.bashrc` |
| L3 | `tests/scenarios/tools/rm1-remove-talon`, `rm2-remove-all`, `rm3-remove-talon-tty` | real remove |
| install | `install/test.sh` | `install.sh` runs `tln setup` |

Expected files that change (TW21, test agent): `st1-flow`, `st3-gaps`, `st1-setup-real` (`.profile` added, new line form), `rm2-options` (strip of more files).

### 5.3 Tests to add

| Layer | Case | Checks |
| --- | --- | --- |
| L0 | `SetupTest`: `shell_of` rows for `sh`, `dash`, `ash` | R-ST18 |
| L0 | `SetupTest`: `targets`: bash with no `.bash_profile` (no `.bash_profile` in result), with `.bash_profile`, with `.bash_login` only, with both (first only); zsh with and without `ZDOTDIR`; fish; Posix; unknown | R-ST18 |
| L0 | `SetupTest`: `path_plan`, one row per line of the 3.3 table | R-ST4, R-ST17 |
| L0 | `SetupTest`: `profile_edit` replaces an old-form marker line, keeps another marker line | R-ST17 |
| L0 | `SetupTest`: `path_line` guarded text | R-ST19 |
| L0 | `SetupTest`: `profile_strip` gives `Delete` for a file with only the marker line | R-RM8 |
| L2 | `setup/st13-login-files`: bash, empty home: one prompt, `.profile` and `.bashrc` written, no `.bash_profile` | R-ST18, R-NI14 |
| L2 | `setup/st14-repair`: `PATH` has the bin dir, `.bashrc` has the old line: one prompt, `.profile` added, `.bashrc` line rewritten | R-ST17 |
| L2 | `setup/st15-on-path-no-marker`: `PATH` has the bin dir, no marker: no prompt, no write | R-ST17 |
| L2 | `setup/st16-zsh-zdotdir`: `.zprofile`, `.zshrc` in `ZDOTDIR` | R-ST18 |
| L2 | `tool/rm8-login-files`: strip of all files, a file with only the line is deleted | R-RM8 |
| L3 | `tests/scenarios/setup/st2-login-shells`: real setup, then `sh -lc`, `bash -lc`, `bash -ic` with `HOME` set: `command -v tln` | R-ST18, R-ST19 |
| Container (manual or CI job `install-linux`) | Fresh install by `install.sh` and upgrade (seed `.bashrc` with the 0.0.1 line, then `install.sh`), each in its own HOME. Run `command -v tln` in: ubuntu:24.04 `bash -lc`, `bash -ic`, `sh -lc` (dash); alpine:3 `sh -lc`; `zsh -lc`, `zsh -ic`, `fish -lc` (packages installed in the image step). Both as root and as a skel user. Docker `--memory 4g`, capped scope | R-ST17, R-ST18 |
| CI macOS (`macos-latest`) | Same fresh and upgrade runs, then `bash -lc 'command -v tln'` and `zsh -lc 'command -v tln'`, and `zsh -lc` shows the bin dir before `/opt/homebrew/bin` | R-ST18 |

Revert checks (about 5): drop the `exists` check (creates `.bash_profile`); drop the guard; repair with `M` empty; strip of `ZDOTDIR` only; prompt per file.

## 6. Out of scope

- Non-login, non-interactive shells (`bash -c`, `zsh -c` without `.zshenv`, `ssh host cmd` with Ubuntu `.bashrc`). No profile file is read early enough. A user can use the full path or `BASH_ENV`.
- `XDG_CONFIG_HOME` for fish `conf.d` (install-site.md section 2, "XDG").
- R-ST16 and R-SO14 (slice 269).

## 7. Questions (TW17, stop until answered)

| Id | Question | Blocking | Recommendation |
| --- | --- | --- | --- |
| Q655-a | Write `~/.profile` for every shell (also zsh and fish), as rustup does? | Yes | Yes: GUI sessions and `sh -l` read it, and it shadows nothing |
| Q655-b | Line form: one guarded line in each file (A) or an env file plus source lines (B)? | Yes | A: no new owned file, and no error when the data dir is gone |
| Q655-c | Rewrite the old unguarded `.bashrc` line of 0.0.1 to the guarded form? | No | Yes, only the exact old form; else the dir is in `PATH` two times in an interactive bash under a desktop session |
| Q655-d | `.zprofile` (recommended) or `.zshenv` for zsh? | Yes | `.zprofile`: keeps the dir before Homebrew on macOS. Cost: `zsh -c` scripts do not see it |
| Q655-e | Should `tln tool update talon` also run the repair of R-ST17? | No | No. The README tells 0.0.1 users to run the install line again. A note is possible later |
| Q655-f | After the strip, delete a file that is empty? Also a `.bash_profile` or `.bash_login` that Talon did not create? | No | Delete only `.profile`, `.zprofile`, `.zshrc`, `.bashrc`, `talon.fish` when empty; never delete `.bash_profile` or `.bash_login` (an empty one still shadows `.profile`, and the user may want that) |
| Q655-g | Repair when the bin dir is on `PATH` only if a marker exists (3.3)? | Yes | Yes. Without a marker the user (or the skel `.profile`) manages `PATH`, and a prompt on each run would be noise |
| Q655-h | Unknown shell (`tcsh`, `nu`): write `~/.profile` and also print today's note? | No | Yes, both |

## Disputes (from the code agent)

## Verify results
