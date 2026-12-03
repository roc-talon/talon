# Talon (`tln`)

Talon is a package manager and compiler manager for the [Roc](https://www.roc-lang.org) language. Its command is `tln`. It writes pinned package URLs and the compiler version into the header of your Roc file, so that every machine builds with the same packages and the same compiler. It also installs and selects Roc compilers, and it builds Roc programs as global tools.

> **Note:** Talon 0.0.2 is not released yet. This page describes 0.0.2. The install commands below install [v0.0.1](https://github.com/roc-talon/talon/releases/tag/v0.0.1) until then. v0.0.1 does not use the registry and does no transparency-log check, so some commands and outputs on this page are different. `--version 0.0.2` does not work yet.

Status: version 0.0.2 is in preparation. It is early software. See [Status](#status).

## Install

Talon has a prebuilt binary for each target. The Linux binaries are static, so they work on any distribution.

| System | Command |
| --- | --- |
| Linux, macOS | `curl -fsSL https://roc-talon.org/install.sh \| sh` |
| Windows (PowerShell 5.1 or later) | `irm https://roc-talon.org/install.ps1 \| iex` |

`roc-talon.org` redirects to the script of the newest GitHub release. The URL `https://github.com/roc-talon/talon/releases/latest/download/install.sh` gives the same script with no redirect service in between.

The script does these steps:

1. It downloads `sha256sums.txt`. If another `tln` is on `PATH`, it prints a note, because that `tln` can run before the new one.
2. If the installed binary has the same sha256 and `tln --version` works, it downloads nothing and goes to step 6.
3. It downloads the binary for your machine and checks its sha256. If `gh` is installed and logged in, it also checks the attestation.
4. It starts the new binary with `--version`. A binary that does not start does not replace a working one.
5. It puts `tln` in the data directory (`~/.local/share/talon/bin` on Linux and macOS, `%LOCALAPPDATA%\talon\bin` on Windows).
6. It runs `tln setup`. That command links `tln` and the `roc` launcher into `~/.local/bin`, and adds this directory to `PATH` for new interactive and login shells. It adds one line to `.profile` and to the files of your shell (`SHELL`): bash `.bashrc`, and `.bash_profile` or `.bash_login` if one exists; zsh `.zprofile` and `.zshrc`; fish `conf.d/talon.fish`. On Windows, it adds the directory to your user `PATH`. A second run adds no second `PATH` line.

In an interactive shell, the script asks `Proceed? [Y/n]` first. Open a new shell after the install, so that the `PATH` change takes effect.

### Install options

| Option | `install.sh` | `install.ps1` | Meaning |
| --- | --- | --- | --- |
| Version | `--version <v>` | `-Version <v>` | Install release `v`. The default is the newest release. Use it to repair or to go back. |
| No prompt | `--yes` | `-Yes` | Do not ask for confirmation. |
| No `PATH` change | `--no-modify-path` | `-NoModifyPath` | Do not add the bin directory to `PATH`. |

To pass an option when you pipe the script, use `sh -s --`:

```sh
curl -fsSL https://roc-talon.org/install.sh | sh -s -- --version 0.0.2
```

With `irm | iex` there are no arguments. Use the environment variables instead:

| Variable | Used by | Meaning |
| --- | --- | --- |
| `TALON_VERSION` | `install.ps1` | The same as `-Version`. |
| `TALON_YES=1` | both scripts | The same as `--yes`. |
| `TALON_NO_MODIFY_PATH=1` | `install.ps1` | The same as `-NoModifyPath`. |
| `TALON_REPO` | both scripts | The GitHub repository of the release. The default is `roc-talon/talon`. |
| `TALON_DOWNLOAD_BASE` | both scripts | The base URL of the release assets. For mirrors and tests. |

### Manual download

Each release has these files:

| File | System |
| --- | --- |
| `tln-x64musl` | Linux, x86-64 |
| `tln-arm64musl` | Linux, arm64 |
| `tln-x64mac` | macOS, Intel |
| `tln-arm64mac` | macOS, Apple silicon |
| `tln-x64win.exe` | Windows, x86-64. Also used on Windows arm64 (emulation). |
| `sha256sums.txt` | The sha256 of each binary. |
| `install.sh`, `install.ps1` | The install scripts. |

To install by hand on Linux or macOS (this example is for `x64musl`):

```sh
base=https://github.com/roc-talon/talon/releases/latest/download
curl -fsSLO "$base/tln-x64musl"
curl -fsSLO "$base/sha256sums.txt"
grep ' tln-x64musl$' sha256sums.txt | sha256sum -c -        # on macOS: shasum -a 256 -c -
chmod +x tln-x64musl
./tln-x64musl --version
mkdir -p ~/.local/share/talon/bin
mv tln-x64musl ~/.local/share/talon/bin/tln
~/.local/share/talon/bin/tln setup
```

The `gh attestation verify <file> --repo roc-talon/talon` command checks the build provenance of a binary.

To update Talon later, run `tln tool update talon`. To remove Talon, run `tln tool remove talon`.

## Quick start

### 1. Check the install

```console
$ tln --version
tln 0.0.2
```

### 2. Make a new app

`tln init` writes `main.roc` and `.github/workflows/ci.yml`. The app uses the newest `roc-lang/basic-cli`. The `roc:` entry of the header is the newest compiler that works with it: a compiler release (such as `0.1.0`) when one works, else a nightly. `tln init` downloads that compiler if it is missing. In an interactive shell it asks first. With `--yes`, or in non-interactive mode, it does not ask.

```console
$ mkdir hello && cd hello
$ tln init
downloading 0.1.0 (95.0 MB)
check: passed
build: passed
~/hello/main.roc
  + roc: 0.1.0
resolved at log:429, 3 probes
created main.roc
created .github/workflows/ci.yml
```

The header of `main.roc` now has one URL for the platform and the compiler pin. The URL has the version and the hash of the release:

```roc
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	roc: "0.1.0",
}
```

The header is the lock file. Talon has no separate lock file. The versions in this README are the versions of the day of writing. You get newer ones.

### 3. Add a package

A package is a release of a GitHub repository. Name it `owner/repo`, or with a short name that the registry knows. An optional selector follows `@` (`@1.2.3`, `@^1.2`, `@latest`).

```console
$ tln add lukewilliamboswell/roc-parser
check: passed
build: skipped (recorded pass)
~/hello/main.roc
  + parser: lukewilliamboswell/roc-parser 7.0.0
resolved at log:429, 3 probes
```

Talon adds one line to the header. It does not change the other lines.

```console
$ tln list
~/hello/main.roc
  pf       roc-lang/basic-cli 0.28.1            direct
  parser   lukewilliamboswell/roc-parser 7.0.0  direct
  http     roc-lang/http 1.0.0                  via pf
  unicode  roc-lang/unicode 4.3.3               via parser
```

### 4. Build and run with the pinned compiler

`tln setup` (the install script runs it) puts a `roc` launcher in `~/.local/bin`. The launcher reads the `roc:` entry of the header and runs that compiler. It installs the compiler first if it is missing.

```sh
roc main.roc          # run the app
roc build main.roc    # build the binary
roc version           # in this folder: the pinned compiler
```

Roc has two lines of compilers: releases (`0.1.0`) and nightlies (`nightly-<date>-<commit>`). To use the newest nightly in this app, run `tln roc use nightly`. To make it your default compiler where no app pins one, run `tln roc default nightly`. `tln roc list` shows the compilers of both lines.

### 5. Update

```console
$ tln outdated
~/hello/main.roc
  all packages are up to date
$ tln update
nothing to change
```

| Command | What it moves |
| --- | --- |
| `tln update [name[@sel]...]` | Packages, inside their version ranges. |
| `tln upgrade [name...] [roc]` | Packages, also to a new major series, and the compiler to the newest one. The word `roc` frees the compiler. |
| `tln install --frozen` | Nothing. It fetches what the header names. Use it on a new machine and in CI. It exits with 14 if the header does not match `talon.toml`. |

Add `--dry-run` to see the changes and write nothing. Run `tln tool update talon` to update `tln` itself. (`tln upgrade` changes the project, not `tln`.)

## Commands

Run `tln help <command>`, or `tln <command> --help`, for the usage and the flags of one command. A command can have other names: `add` and `i` for `install`, `rm` for `remove`, `ls` for `list`, `up` for `update`.

| Command | What it does |
| --- | --- |
| `tln init [app\|package]` | Make a new app or package. |
| `tln install [name[@sel]...]` | Add packages. With no name, fetch the closure of the header. Also `add`, `i`. |
| `tln remove <name>...` | Remove packages. Also `rm`. |
| `tln update [name[@sel]...]` | Move packages inside their ranges. Also `up`. |
| `tln upgrade [name...] [roc]` | Move packages and the compiler to the newest releases. |
| `tln outdated` | Show the current, wanted and latest versions. |
| `tln why <name>` | Show why a package is in the closure. |
| `tln list [--tree]` | Show the closure. Also `ls`. |
| `tln verify` | Resolve and probe. Write nothing. Use it as a CI check. |
| `tln probe [alias\|bundle file]` | Probe an entry on the selected compiler. |
| `tln patch <alias>` | Edit a copy of a dependency. |
| `tln path <alias>` | Print the directory of a header entry. |
| `tln run [script]` | Run a script of `[scripts]` in `talon.toml`. |
| `tln x <owner/app>` | Build a Roc app and run it once. |
| `tln audit` | Report yanked and changed releases. Exit code 21 if it finds a failing item. |
| `tln roc <install\|link\|use\|list\|remove\|default\|update\|channel>` | Manage compilers. |
| `tln tool <install\|list\|update\|rebuild\|remove>` | Manage global tools. `tln tool update talon` updates `tln`. |
| `tln cache <gc\|clean\|list\|dir>` | Manage the cache. |
| `tln setup` | Install the `roc` launcher and the `PATH` line. |
| `tln share [on\|off\|login\|logout\|forget]` | Show or change the sharing of probe results. |
| `tln publish` | Register a release. It runs in GitHub Actions. |
| `tln yank <tag>` | Yank a release. It runs in a GitHub Actions `workflow_dispatch` job. |
| `tln move <old-name>` | Set the successor of a package name. It runs in a GitHub Actions `workflow_dispatch` job. |
| `tln help [command]` | Show the usage. |

Flags for every command:

| Flag | Meaning |
| --- | --- |
| `--json` | Write one JSON document to stdout. `tln x` and `tln run <name>` reject it. |
| `--yes` | Answer each prompt of the command with its default. |
| `--offline` | Use the cache only. |
| `--quiet` | Hide notes and progress. Errors and warnings stay. |
| `--registry <url\|direct>` | The registry for this command. |
| `--file <path>` | The project file. Only for commands that use a project. |
| `--help`, `-h`, `--version` | Show the usage or the version. |

A command that resolves (`install`, `remove`, `update`, `upgrade`, `verify`) also takes `--dry-run`, `--no-check`, `--no-probe`, `--strategy highest|lowest` and `--snapshot <log:N|time>`. See `tln help <command>`.

### Exit codes

The exit codes are part of the public interface. A script can use them. The last line of stderr of a failure is `tln: error[<kind>]: <message>`.

| Code | Kind | Meaning |
| --- | --- | --- |
| 0 | `ok` | The command did its work. |
| 1 | `internal` | A Talon fault, or a compiler fault with no result. |
| 2 | `usage` | A bad flag, a bad reference, or no project file. |
| 10 | `no_tuple` | No set of versions works. |
| 11 | `app_error` | A new error in an app file. |
| 12 | `budget` | The probe budget ended before a set of versions was found. |
| 13 | `consent` | A required prompt has no answer (non-interactive mode, and no `--yes` or answer flag). |
| 14 | `frozen` | The header does not match `talon.toml` (`--frozen`). |
| 15 | `network` | A registry, GitHub or download error. A later run can work. |
| 16 | `integrity` | A hash, checksum, signature or log proof does not match. |
| 17 | `conflict` | Another process changed a project file while the command ran. Run it again. |
| 18 | `environment` | A program that Talon needs is not on `PATH`. |
| 19 | `input` | A file that Talon reads (`talon.toml`, `config.toml`, a header) is not valid. |
| 20 | `rejected` | The registry refused a write. |
| 21 | `findings` | `tln audit` found a failing item. |

A command that runs a child program (the `roc` launcher, `tln x`, `tln run`) exits with the code of that program.

## Configuration

### Registry

| Source | Priority |
| --- | --- |
| `--registry <url\|direct>` | 1 (highest) |
| `TALON_REGISTRY` | 2 |
| `registry` in `config.toml` | 3 |
| The built-in default, `https://registry.roc-talon.org` | 4 |

The registry gives Talon the release lists, the compatibility facts, the yank data and the transparency log. A registry URL is `https` to any host, or `http` to `127.0.0.1`, `[::1]` or `localhost`. It has no path.

`direct` means: no registry. Talon reads the GitHub Releases of each package through the GitHub API. In `direct` mode there are no yank data, no shared compatibility facts and no log check. Without a token, GitHub allows 60 requests an hour for one IP address, so set `GITHUB_TOKEN` or `GH_TOKEN`, or log in with `gh`. Talon sends the token only to `api.github.com`.

If you set a registry and it does not answer, the command stops with exit code 15. If you set none, and the built-in default gives no answer (or a 5xx answer) to the first registry request of a command, the command goes on in `direct` mode and prints a warning. This fall back is not for a compiler download: a command that must download a compiler stops with exit code 15, and its message names `TALON_REGISTRY=direct`. If the default fails at a later request of the same command, or the log of the default does not answer, the command stops with exit code 15. `publish`, `yank`, `move` and `share login` need a registry.

### config.toml

The file is `~/.config/talon/config.toml` on Linux and macOS (`$XDG_CONFIG_HOME/talon/config.toml` if that variable is set). On Windows it is `%APPDATA%\talon\config.toml`. A flag or an environment variable wins over the file. A value in the `talon.toml` of the project wins over the file.

```toml
registry = "direct"            # or a URL
nightly = true                 # false allows compiler releases only (Roc has a release: 0.1.0)
min-release-age = "2d"         # Talon does not select a release that is younger than this
min-release-age-exclude = []   # owner/repo or owner/* patterns that skip the age
gc-age = "30d"                 # the age of `tln cache gc`: it removes what no project used in this time
share = false                  # share probe results with the registry
tool-binaries = true           # false: build project tools from source
log-key = "<name>+<key id>+<base64>"   # a log verifier key (see below)

[probe]
slots = 12
max-toolchains = 10
```

`tln roc default` writes `default-roc`, and `tln roc channel add` writes `[channels.<name>]`. You do not need to edit these by hand. Talon shares probe results of public packages by itself only when `share` is `true`. `tln share on` and `tln share off` set it. On the first interactive run, Talon asks once. `tln probe --share` sends once, also when sharing is off.

### Project files

| File | What it holds |
| --- | --- |
| The header of `main.roc` | The packages (URL, version and hash) and the `roc:` compiler pin. Talon edits it. This is the lock. |
| `talon.toml` | Your intent: version ranges (`[dependencies]`), `[toolchain]`, `[resolution]`, `[scripts]` for `tln run`, `[tools]`. Optional. `tln init` does not make it. |

### Environment variables

| Variable | Value | Effect |
| --- | --- | --- |
| `TALON_REGISTRY` | A URL, or `direct` | The registry. |
| `GITHUB_TOKEN`, `GH_TOKEN` | A token | The token for the GitHub API. Without them, Talon runs `gh auth token` if `gh` is logged in. |
| `TALON_AUTO_INSTALL` | `ask`, `yes`, `no` | What the `roc` launcher and other commands do when a compiler is missing. `yes` for CI. |
| `TALON_NIGHTLY` | `0`, `1` | The `nightly` switch. |
| `ROC_TOOLCHAIN` | A full compiler id | Select this compiler. |
| `TALON_PROXY` | `0` | The `roc` launcher does no extra work. |
| `TALON_LOG_KEY` | A log verifier key | The key for the log check. It wins over `log-key`. |
| `TALON_DOWNLOADER` | `curl`, `wget` | The program for downloads. |
| `TALON_INTERACTIVE`, `CI`, `DEBIAN_FRONTEND`, `NONINTERACTIVE` | | Interactive or non-interactive mode. In non-interactive mode Talon asks nothing: a prompt that needs an answer stops the command with exit code 13. |
| `NO_COLOR` | Any | No color. |
| `DO_NOT_TRACK` | Not empty and not `0` | Talon shares nothing by itself. |
| `XDG_CACHE_HOME`, `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `ROC_CACHE_DIR` | Paths | The directory roots. |

### Directories

| Item | Linux, macOS | Windows |
| --- | --- | --- |
| Cache (packages, compilers, indexes) | `$XDG_CACHE_HOME/roc`, else `~/.cache/roc` | `%XDG_CACHE_HOME%\roc`, else `%LOCALAPPDATA%\roc` |
| Config | `$XDG_CONFIG_HOME/talon`, else `~/.config/talon` | `%APPDATA%\talon` |
| Data (the `tln` binary, tools) | `$XDG_DATA_HOME/talon`, else `~/.local/share/talon` | `%LOCALAPPDATA%\talon` |
| Bin dir (`tln`, `roc`, tools) | `~/.local/bin` | `%USERPROFILE%\.local\bin` |

`tln cache dir` prints the cache directory. `tln cache gc` removes what no known project uses.

## The transparency log

The registry keeps an append-only log of each release and each compiler. A signature (Ed25519) covers its checkpoints. Before `tln` writes a release URL to a header (in `add`, `install`, `update`, `upgrade`, `init`, `tool install`, `tool update` and `x`), it checks that the release is in the log, with an inclusion proof against a signed checkpoint. It also checks that a new checkpoint extends the last one that it kept. So a registry cannot give you a hash that it did not log, or show you a different history than it showed before. The key of `registry.roc-talon.org` is built in. You can set another with `TALON_LOG_KEY` or `log-key`. There is no switch that turns the check off. With `--registry direct` there is no log and no check.

| Exit code | When |
| --- | --- |
| 16 | The signature, the inclusion proof or the consistency check fails, or the log entry is not the release that the registry gave. |
| 15 | The registry gives no answer or an error for the checkpoint or a tile, the checkpoint stays behind the release, or `--offline` is set and no proof is kept. Run the command again later. |

## Status

Version 0.0.2 is in preparation and is not released yet. It is early software. The output text of the commands is a proposal and can change. The exit codes and the `--json` envelope are part of the public interface (DESIGN-CLI.md, section 3). Report faults in [the issue tracker](https://github.com/roc-talon/talon/issues).

Not built yet (DESIGN.md, phase P3): advisories and the scanner hook of `tln audit`, and a mirror of release assets.

## For contributors

| File | Content |
| --- | --- |
| [DESIGN.md](DESIGN.md) | Goals, the core model, components, security. Start here. |
| [DESIGN-CLI.md](DESIGN-CLI.md) | Commands, exit codes, prompts, the toolchain manager, the fetch pipeline. |
| [DESIGN-RESOLUTION.md](DESIGN-RESOLUTION.md) | How Talon selects versions. |
| [DESIGN-REGISTRY.md](DESIGN-REGISTRY.md) | The registry on Cloudflare. |
| [TESTING.md](TESTING.md) | The test layers, the code shape, and the workflow for tests and code. Read it before you write code. |

The licence is UPL 1.0. See [LICENSE](LICENSE).
