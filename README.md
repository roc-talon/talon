<p align="center"><img src="logo/talon-logo.svg" alt="Talon logo" width="160"></p>

<h1 align="center">Talon</h1>

<p align="center"><code>tln</code>: community package and compiler manager for Roc</p>

[![ci](https://github.com/roc-talon/talon/actions/workflows/ci.yml/badge.svg)](https://github.com/roc-talon/talon/actions/workflows/ci.yml)
[![License: UPL-1.0](https://img.shields.io/badge/license-UPL--1.0-blue.svg)](LICENSE)

**Talon is a community package manager and compiler manager for [Roc](https://www.roc-lang.org).** Its command is `tln`. Talon is not affiliated with or endorsed by the Roc core team.

Roc pins packages by URL and hash in the app header, and it changes fast between compiler builds. Talon takes care of the hard part: it finds a compiler, a platform and a set of packages that work together, writes them into your header, and makes sure that every machine builds with exactly that compiler. It also installs and switches Roc compilers (releases and nightlies), and installs Roc apps as command-line tools.

```sh
tln init                                    # new app, with a compiler that works with its platform
tln add lukewilliamboswell/roc-parser       # add a package
roc main.roc                                # runs with the compiler pinned in the header
```

## Features

- **The header is the lock file.** Talon writes the exact package URLs (version + hash) and a `roc:` compiler pin into the header of `main.roc`. There is no second lock file.
- **It finds a combination that works.** Roc packages often do not say which compiler they support. Talon picks the compiler, platform and package versions together. When nothing is known about a combination, it runs `roc check` / `roc build` to find out.
- **Compiler manager.** Install, switch and remove Roc compilers: releases (`0.1.0`), nightlies, builds from a git ref, or your own local build. A `roc` launcher runs the compiler that the project pins.
- **Version ranges, if you want them.** An optional `talon.toml` holds ranges (`^2.1`, `=1.0.0`), resolution policy, scripts and project tools. A project without it works fine.
- **Updates you can trust.** `tln update`, `tln upgrade`, `tln outdated`, `tln why`, and `tln audit` for yanked or changed releases. Releases younger than 2 days are not picked by default.
- **Tools.** Install a Roc app from GitHub as a global command (`tln tool install`), run one once (`tln x`), or lock tools per project (`[tools]` in `talon.toml`).
- **Scripts.** `tln run <name>` runs the scripts of `talon.toml`, also in each workspace member.
- **Workspaces.** One resolution for many apps and packages in one repository.
- **One binary, no runtime.** Static builds for Linux, and builds for macOS and Windows.
- **Works without the registry.** Packages stay on GitHub Releases. The registry only makes things faster and safer. With `--registry direct`, Talon talks to GitHub only.
- **Scriptable.** Every command has `--json` output and stable exit codes. Non-interactive mode never hangs on a prompt.

## Installation

Linux, macOS:

```sh
curl -fsSL https://roc-talon.org/install.sh | sh
```

Windows (PowerShell 5.1 or later):

```powershell
irm https://roc-talon.org/install.ps1 | iex
```

`roc-talon.org` redirects to the install script of the newest GitHub release. If you prefer no redirect, use `https://github.com/roc-talon/talon/releases/latest/download/install.sh` (or `install.ps1`).

The script downloads the `tln` binary for your machine, checks its sha256 (and its build attestation, if the GitHub CLI `gh` is logged in), and runs `tln setup`. Setup puts `tln` and the `roc` launcher in `~/.local/bin` (Windows: `%USERPROFILE%\.local\bin`) and adds that directory to your `PATH`. **Open a new shell afterwards.**

Check the install:

```console
$ tln --version
```

### Install options

| `install.sh` | `install.ps1` | Environment variable | Meaning |
| --- | --- | --- | --- |
| `--version <v>` | `-Version <v>` | `TALON_VERSION` (ps1) | Install a specific release |
| `--yes` | `-Yes` | `TALON_YES=1` | Do not ask for confirmation |
| `--no-modify-path` | `-NoModifyPath` | `TALON_NO_MODIFY_PATH=1` (ps1) | Do not change `PATH` |

Pass options through a pipe with `sh -s --`:

```sh
curl -fsSL https://roc-talon.org/install.sh | sh -s -- --yes --version 0.0.8
```

With `irm | iex` you cannot pass arguments, so use the environment variables.

### Install in a Dockerfile

A `docker build` has no terminal, so the script and `tln` run in non-interactive mode and never prompt. Pin the version, and use the script of that release so that a new Talon release does not change your image. With `--no-modify-path`, setup does not edit shell profile files; set `PATH` with `ENV` instead.

```dockerfile
FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

ARG TLN_VERSION=0.0.8
RUN curl -fsSL https://github.com/roc-talon/talon/releases/download/v${TLN_VERSION}/install.sh \
    | sh -s -- --yes --no-modify-path --version ${TLN_VERSION}
ENV PATH="/root/.local/bin:${PATH}"

# Download a compiler now, and make it the default: a Roc release ...
RUN tln roc default 0.1.0
# ... or the newest nightly build
# RUN tln roc default nightly
```

`tln` goes in `$XDG_DATA_HOME/talon/bin` (default `~/.local/share/talon/bin`). Setup links `tln` and `roc` into `~/.local/bin`, which is the directory that you add to `PATH`. Compilers and packages go in the cache (`~/.cache/roc`). `tln roc default <version>` downloads the compiler (about 95 MB) and makes it the default, with no prompt; `roc --version` then runs. `nightly` picks the newest nightly build at the time of the build, so it changes between builds. The base image needs only `curl` and `ca-certificates`.

To download a binary by hand, take `tln-x64musl`, `tln-arm64musl` (Linux, static), `tln-x64mac`, `tln-arm64mac` (macOS) or `tln-x64win.exe` (Windows), and `sha256sums.txt` from the [GitHub release](https://github.com/roc-talon/talon/releases). Then run `tln setup`.

### Update or remove Talon

```sh
tln tool update talon     # update tln itself (tln upgrade is for your project, not for tln)
tln tool remove talon     # uninstall: asks what to keep
```

`tln tool remove talon` removes `tln`, the `roc` launcher, the installed compilers and Talon's data, and keeps your global tools (they run without Talon). Use `--remove-tools` to remove the tools too, `--keep-all` to remove only `tln`, and `--dry-run` to see the sizes first.

## Quick start

**Create an app.** `tln init` writes `main.roc` (on the newest `roc-lang/basic-cli`) and a GitHub Actions file, and pins the newest compiler that works with that platform. It downloads the compiler if needed (it asks first).

```console
$ mkdir hello && cd hello
$ tln init
```

```roc
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	roc: "0.1.0",
}
```

**Build and run.** The `roc` launcher reads the `roc:` pin and runs that compiler:

```sh
roc main.roc
roc build main.roc
```

**Add, update and remove packages.** A package is a GitHub release, named `owner/repo`. Add an optional selector after `@`: `@1.2.3`, `@^1.2`, `@latest`.

```sh
tln add lukewilliamboswell/roc-parser       # add (also: tln install, tln i)
tln list                                    # show all packages, direct and transitive
tln update                                  # newer versions within the allowed ranges
tln update parser@latest                    # one package to its newest release, also a new major version
tln upgrade                                 # also new major versions, and the newest compiler
tln remove parser                           # remove by its alias in the header
```

These commands edit the app header of the project file (usually `main.roc`). They also edit the package's key in `talon.toml`, if present; `tln add X@<version or range>` creates `talon.toml` if it is not there. Add `--dry-run` to see the changes without writing anything.

**Install a tool.**

```sh
tln tool install owner/app                  # build a Roc app and put it on PATH
tln x owner/app@latest -- --help            # or build the newest release and run it once
tln install --tool owner/app                # or lock it for this project, in [tools] of talon.toml
```

**Switch to the nightly compiler, and back.**

```sh
tln roc use nightly          # pin the newest nightly in this project (checks your code first)
tln roc default nightly      # use the newest nightly where no project pins a compiler
tln roc list                 # show installed compilers

tln roc use nightly-2026-12-16   # pin the nightly of one day (a unique prefix of its id is enough)

tln roc use 0.1.0            # back to the release, in this project
tln roc default 0.1.0        # back to the release, as the global default
```

**On a new machine or in CI**, fetch exactly what the header names:

```sh
tln install --frozen
```

## Command reference

Run `tln help <command>` or `tln <command> --help` for the full usage of a command.

### Project

| Command | Description |
| --- | --- |
| `tln init [app\|package]` | Make a new app (default) or package. `--platform <owner/repo>[@<version>]` picks another platform. |
| `tln install [<name>[@<sel>]...]` | Add packages. With no name, fetch everything the header names. Also `tln add`, `tln i`. |
| `tln remove <name>...` | Remove packages from the app header. Also `tln rm`. |
| `tln update [<name>[@<sel>]...]` | Move packages to newer versions within their ranges, and write the new URLs into the app header. `-i` to pick from a list. Also `tln up`. |
| `tln upgrade [<name>...] [roc]` | Move packages to their newest releases (also a new major version), and the compiler to the newest one. |
| `tln outdated` | Show the current, wanted and latest versions. |
| `tln list` | Show all packages of the project. `--tree` for a tree. Also `tln ls`. |
| `tln why <name>` | Show why a package is in the project. |
| `tln verify` | Resolve and check, and write nothing. Good as a CI step. |
| `tln audit` | Report yanked and changed releases (exit code 21 when it finds one). |
| `tln probe [<alias>\|<bundle file>]` | Check a package on the selected compiler. `--range` finds the compiler range. |
| `tln patch <alias>` | Make an editable copy of a dependency. `--diff` prints your changes. |
| `tln path <alias>` | Print the directory of a header entry. |
| `tln run [<script>]` | Run a script from `[scripts]` of `talon.toml`. `--each` runs it in each workspace member. |
| `tln x <owner/app>[@<sel>]` | Build a Roc app and run it once. Arguments after `--` go to the app. |

### Compilers: `tln roc`

| Command | Description |
| --- | --- |
| `tln roc install <id>\|<ref>` | Install a compiler: a release, a nightly, or `--git` a git ref of `roc-lang/roc` (built from source). |
| `tln roc use <ref>` | Check the project on a compiler and pin it in the header (`roc:`). |
| `tln roc default <ref>` | Set the global default compiler. |
| `tln roc update [nightly\|stable\|<channel>]` | Install the newest compiler of a channel. With no word, Talon uses the channel of the current default and moves the default to the new compiler. When you name another channel, Talon installs its newest compiler but does not change the default. |
| `tln roc list` | Show the installed compilers. Also `ls`. |
| `tln roc remove <id>` | Remove a compiler. Also `rm`. |
| `tln roc link <name> <path>` | Use a local `roc` build under a name. `--copy` copies the binary. |
| `tln roc channel add <name> [<URL>]` | Add a compiler channel: a GitHub repository with nightly-style builds (for example a fork). |
| `tln roc channel list` / `remove <name>` | List or remove compiler channels. |

Roc compilers come in channels: `stable` has the releases (`0.1.0`), `nightly` has the nightly builds, and you can add your own channels (`tln roc channel`). A `<ref>` is a compiler id (`0.1.0`, `nightly-2026-10-14-38a3029`; an unambiguous prefix is enough), `nightly` (the newest nightly), `latest`, a relative step such as `@-1`, or a git ref. To use one nightly build, name its id or the date part of it: `tln roc use nightly-2026-12-16` pins the full id, for example `nightly-2026-12-16-<sha>`. A form such as `nightly@2026-12-16` is an error: after `nightly@`, only `latest` or a step such as `-1` is valid. To go back to the `stable` channel, name a release id, for example `tln roc use 0.1.0`. To run one command on another installed compiler, use `roc +<id> <args>`.

### Global tools: `tln tool`

| Command | Description |
| --- | --- |
| `tln tool install <owner/app>[@<sel>]` | Build a Roc app and put it on `PATH`. `--git` for a git ref, `--as <name>` for the binary name. |
| `tln tool list` | Show the global tools. Also `ls`. |
| `tln tool update [<tool>]` | Move tools to their newest releases. `tln tool update talon` updates `tln`. Also `up`. |
| `tln tool rebuild [<tool>]` | Build tools again on the default compiler. |
| `tln tool remove <tool>` | Remove a tool. `tln tool remove talon` uninstalls Talon. Also `rm`. |

Project tools (locked in `[tools]` of `talon.toml`) use `--tool` on `install`, `remove`, `update` and `upgrade`.

### Cache, setup and sharing

| Command | Description |
| --- | --- |
| `tln cache gc` | Remove what no known project uses (older than `gc-age`, 30 days by default). |
| `tln cache clean` | Remove cache files. `--all` also removes packages and build caches. |
| `tln cache list` | Show the cache sizes. Also `ls`. |
| `tln cache dir` | Print the cache directory. |
| `tln setup` | Install the `roc` launcher and add the bin directory to `PATH`. The install script runs it. |
| `tln share [on\|off\|login\|logout\|forget]` | Show or change the sharing of compatibility results (see below). |
| `tln help [<command>]` | Show the usage. |

### For package authors (in GitHub Actions)

| Command | Description |
| --- | --- |
| `tln publish` | Register a release with the registry. Runs in a release workflow (GitHub OIDC, no secrets). |
| `tln yank <tag>` | Yank a release (`--reason <text>`, `--undo`). Runs in a `workflow_dispatch` job. |
| `tln move <old-name>` | Set the successor of a renamed package (`--to <new-name>`, `--undo`). Runs in a `workflow_dispatch` job. |

### Selectors (`name@<selector>`)

| Selector | Example | Where |
| --- | --- | --- |
| Version | `owner/repo@1.2.3` | packages, tools, compilers |
| Range or series | `owner/repo@^1.2`, `roc-lang/http@2` | packages, tools |
| `latest` | `owner/repo@latest`, `nightly@latest` | see below |
| Relative step | `@-1`, `@+2` | compilers only (`tln roc ...`) |
| Git ref | `--git owner/app@main`, `owner/app@dd03c09e` | tools, `tln roc install --git`, `tln roc default --git` |

`@latest` means the newest release that is not yanked. It works in `tln add` / `tln install` (the same as no selector), `tln update` (the newest release, also in a new major version), `tln tool install` and `tln x` (a fresh build of the newest release, no reuse of an older build), `tln install --tool`, and in `tln roc` refs (`latest`, `@latest`, `nightly@latest`, `<channel>@latest`). `tln upgrade` takes no selector, and `tln init --platform` takes only an exact version.

### Flags for every command

| Flag | Meaning |
| --- | --- |
| `--json` | Write one JSON document to stdout (not for `tln x` and `tln run <name>`). |
| `--yes` | Answer each prompt with no question: yes to a yes/no prompt (also when the default is no), and the default option of a prompt with options. It gives no consent to share. |
| `--offline` | Use the cache only. |
| `--quiet` | Hide notes and progress. |
| `--registry <url\|direct>` | The registry for this command. `direct` means GitHub only. |
| `--file <path>` | The project file, for commands that use a project. |
| `--help`, `-h`, `--version` | Show the usage or the version. |

Commands that resolve (`install`, `remove`, `update`, `upgrade`, `verify`) also take `--dry-run`, `--frozen`, `--no-check`, `--no-probe`, `--strategy highest|lowest` and `--snapshot <log:N|time>`.

**Non-interactive mode.** Talon never prompts when `CI=true`, `NONINTERACTIVE=1` or `DEBIAN_FRONTEND=noninteractive` is set, when stdin or stderr is not a terminal, or with `--json`. A safe prompt takes its default. A prompt that needs a real choice stops the command with exit code 13; pass `--yes` or the flag that answers it (for example `--allow-downloads`). `TALON_INTERACTIVE=1` or `0` overrides the environment variables.

**Exit codes** are stable: 0 ok, 1 internal, 2 usage, 10 no working combination, 11 app error, 12 probe budget, 13 needs consent, 14 frozen mismatch, 15 network, 16 integrity, 17 conflict, 18 missing program, 19 invalid input file, 20 rejected by registry, 21 audit findings. Commands that run a child program (`roc`, `tln x`, `tln run`) exit with its code.

## Configuration

### `talon.toml` (optional, per project)

```toml
[toolchain]
roc = "*"                      # allowed compilers: "*", a range such as "0.1.*", or ">=<id>"
nightly = true                 # false: compiler releases only

[dependencies]
pf = "0.28.*"                  # keys are the aliases in your header
json = "^2.1"
parser = "=7.0.0"              # an exact pin

[resolution]
strategy = "highest"           # or "lowest", for libraries
min-release-age = "3d"         # default "2d"

[scripts]
check = ["roc check main.roc", "roc test main.roc"]

[tools]                        # written by tln install --tool
```

A `[workspace]` table with `members = ["apps/*/main.roc"]` makes one resolution for many apps and packages.

### `config.toml` (per user)

`~/.config/talon/config.toml` on Linux and macOS, `%APPDATA%\talon\config.toml` on Windows. It holds settings such as `registry`, `nightly`, `min-release-age`, `share` and `default-roc`. You rarely edit it: commands such as `tln roc default` and `tln share on` write it.

### Where things are stored

| What | Linux, macOS | Windows |
| --- | --- | --- |
| Cache (packages, compilers, indexes), shared with `roc` | `~/.cache/roc` (or `$XDG_CACHE_HOME/roc`) | `%LOCALAPPDATA%\roc` |
| Config | `~/.config/talon` | `%APPDATA%\talon` |
| Data (`tln` binary, tools) | `~/.local/share/talon` | `%LOCALAPPDATA%\talon` |
| Commands (`tln`, `roc`, tools) | `~/.local/bin` | `%USERPROFILE%\.local\bin` |

Useful environment variables: `TALON_REGISTRY` (a URL or `direct`), `GITHUB_TOKEN` / `GH_TOKEN` (GitHub API token; Talon also uses `gh auth token`), `TALON_AUTO_INSTALL=yes` (install a missing compiler without asking, for CI), `ROC_TOOLCHAIN` (force a compiler id), `NO_COLOR`, `DO_NOT_TRACK`.

## How the registry works

The registry (`https://registry.roc-talon.org`) is an **index, not a store**. It lists the releases of Roc packages and compilers (version, hash, URL, dependencies) and a shared compatibility matrix. The package files themselves stay on **GitHub Release assets**, and `roc` downloads them from there.

With the registry, Talon resolves a project in one request and checks each release against a signed, append-only transparency log, so a release hash cannot be changed in secret. It also knows about yanked releases.

The registry is optional. With `--registry direct` (or `TALON_REGISTRY=direct`), Talon reads the GitHub API directly; you then get no yank data, no shared compatibility facts and no log check. Set `GITHUB_TOKEN` to avoid GitHub's limit of 60 requests an hour. If the default registry does not answer, Talon falls back to `direct` for that command and prints a warning.

## Sharing compatibility results

**Off by default.** You can opt in to share package–compiler compatibility data. When Talon does not know whether a package works with a compiler, it finds out by running `roc check` or `roc build` on that package (a "probe", for example during `tln add`, `tln update` or `tln upgrade`). With sharing on, Talon sends the results of these probes of **public** packages to the registry. Your own `roc check` and `roc build` runs through the `roc` launcher are not shared, and neither are checks of your app code.

Why it helps: the registry keeps a shared compatibility matrix. A bot fills it for popular packages on each new nightly, and shared results cover the rest. With it, Talon can pick a compiler, platform and package set that works for every user without probing on each machine. The matrix is open to all: every user gets all of it, whether they share or not.

Talon asks once, on your first interactive run. You can log in with GitHub (`tln share login`) to see how many results your account has contributed; `tln share` shows the counts.

| Command | Effect |
| --- | --- |
| `tln share` | Show whether sharing is on, and what this machine has sent. |
| `tln share on` / `off` | Turn sharing on or off. |
| `tln share login` | Optional: link your results to your GitHub account (device flow). |
| `tln share logout` | Remove the login. |
| `tln share forget` | Delete the results of this machine (or account) at the registry, and make a new id. |
| `tln probe --share` | Send the results of one probe, also with sharing off. |

What is sent: the package hash, the compiler, the target and pass/fail. No code, no error text, no private package names, no results of your own app. Each result carries a random id of this machine, not your name. The registry keeps results until `tln share forget`, or until their compiler is 12 months old. Talon never shares from CI, in `--offline` mode, with `--registry direct`, or when `DO_NOT_TRACK=1` is set.

## Status

Talon is early software (version 0.0.x), and Roc itself is not 1.0 yet. Expect changes. The exit codes and the `--json` envelope are meant to be stable; the human-readable output can change. Please report problems in the [issue tracker](https://github.com/roc-talon/talon/issues).

## Contributing

Talon is written in Roc. The design is in [DESIGN.md](DESIGN.md) (start here) and the files it lists: [DESIGN-CLI.md](DESIGN-CLI.md), [DESIGN-RESOLUTION.md](DESIGN-RESOLUTION.md) and [DESIGN-REGISTRY.md](DESIGN-REGISTRY.md). Read [TESTING.md](TESTING.md) before you write code or tests.

## License

[Universal Permissive License (UPL), Version 1.0](LICENSE).
