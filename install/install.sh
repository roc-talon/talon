#!/bin/sh
# Talon installer for Linux and macOS. Rules: DESIGN-CLI.md 6.5 (R-S1, R-IS1 to R-IS13).
#
#   curl -fsSL https://github.com/roc-talon/talon/releases/latest/download/install.sh | sh
#   curl -fsSL .../install.sh | sh -s -- --version 0.3.1      (repair, R-S4)
#
# Downloads the prebuilt tln for this machine, checks its sha256 (and the attestation when
# `gh` is available), puts it in the tool bin dir, then runs `tln setup`.
# The structure follows the rocup installer (github.com/imclerran/rocup).

set -eu

REPO="${TALON_REPO:-roc-talon/talon}"
# Base URL of the release assets. Tests and mirrors set TALON_DOWNLOAD_BASE.
BASE="${TALON_DOWNLOAD_BASE:-https://github.com/$REPO/releases}"
VERSION=""
YES=""
SETUP_ARGS=""

say() { printf '%s\n' "$*" >&2; }
die() { printf 'install.sh: error: %s\n' "$*" >&2; exit "${2:-1}"; }

usage() {
    cat >&2 <<EOF
Install Talon (tln) from the GitHub Releases of $REPO.

Usage: install.sh [--version <v>] [--yes] [--no-modify-path]

  --version <v>       Install release v (default: the newest release)
  --yes               Pass --yes to tln setup (it asks no question)
  --no-modify-path    Do not add the bin dir to PATH (passed to tln setup)

Environment: TALON_REPO, TALON_DOWNLOAD_BASE, TALON_YES=1 (the same as --yes), and the non-interactive
variables of tln (CI, DEBIAN_FRONTEND, NONINTERACTIVE, TALON_INTERACTIVE).
EOF
}

# Roc target name of this machine (R-IS2). Linux binaries are static musl, so they run on any distro.
detect_target() {
    os=$(uname -s)
    arch=$(uname -m)
    if [ "$os" = Darwin ] && [ "$arch" = x86_64 ] &&
        [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = 1 ]; then
        arch=arm64 # x86_64 shell under Rosetta on Apple silicon: use the native binary
    fi
    case "$os/$arch" in
        Linux/x86_64|Linux/amd64) echo x64musl ;;
        Linux/aarch64|Linux/arm64) echo arm64musl ;;
        Darwin/x86_64) echo x64mac ;;
        Darwin/arm64|Darwin/aarch64) echo arm64mac ;;
        *) die "no prebuilt tln for $os/$arch. Prebuilt targets: x64musl, arm64musl, x64mac, arm64mac. On Windows, use install.ps1." ;;
    esac
}

# Same rules as tln (DESIGN-CLI.md 4), except the terminal test: with `curl | sh`, stdin is
# the script, so tln setup reads its answers from /dev/tty (R-IS4, R-IS6).
interactive() {
    case "${TALON_INTERACTIVE:-}" in
        0) return 1 ;;
        1) ;;
        *)
            case "$(printf '%s' "${CI:-}" | tr '[:upper:]' '[:lower:]')" in true|1) return 1 ;; esac
            [ "${DEBIAN_FRONTEND:-}" = noninteractive ] && return 1
            case "${NONINTERACTIVE:-}" in 1|true) return 1 ;; esac
            ;;
    esac
    [ -t 2 ] && (: </dev/tty) 2>/dev/null
}

# R-IS5 (Design Q699): the download of tln shows the progress bar of curl (`-#`, not silent) when stderr is a terminal.
fetch_bar() { # fetch_bar <url> <file>
    if [ -t 2 ] && command -v curl >/dev/null 2>&1; then
        curl --proto '=https,file' --tlsv1.2 -fSL -# "$1" -o "$2"
    else
        fetch "$1" "$2"
    fi
}

fetch() { # fetch <url> <file>
    if command -v curl >/dev/null 2>&1; then
        curl --proto '=https,file' --tlsv1.2 -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$2" "$1"
    else
        die "curl or wget is required"
    fi
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d ' ' -f 1
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | cut -d ' ' -f 1
    else
        die "sha256sum or shasum is required to check the download"
    fi
}

# The whole run is in main, and the call is in a brace group: a script that is cut anywhere
# before the closing brace is a syntax error or defines functions only, so it runs nothing (R-IS11).
{
main() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --version) [ $# -ge 2 ] || die "--version needs a value" 2; VERSION="${2#v}"; shift 2 ;;
            --version=*) VERSION="${1#--version=}"; VERSION="${VERSION#v}"; shift ;;
            -y|--yes) YES=1; SETUP_ARGS="$SETUP_ARGS --yes"; shift ;;
            --no-modify-path) SETUP_ARGS="$SETUP_ARGS --no-modify-path"; shift ;;
            -h|--help) usage; exit 0 ;;
            *) usage; die "unknown argument: $1" 2 ;;
        esac
    done

    # TALON_YES=1 is the same as --yes (R-EV10, R-IS4).
    if [ "${TALON_YES:-}" = 1 ] && [ -z "$YES" ]; then YES=1; SETUP_ARGS="$SETUP_ARGS --yes"; fi

    TARGET=$(detect_target)
    ASSET="tln-$TARGET"
    if [ -n "$VERSION" ]; then
        URL="$BASE/download/v$VERSION"
        LABEL="Talon $VERSION"
    else
        URL="$BASE/latest/download"
        LABEL="the newest Talon release"
    fi
    DATA="${XDG_DATA_HOME:-$HOME/.local/share}/talon"
    BIN="$DATA/bin"

    say "This installs $LABEL ($ASSET) from $REPO:"
    say "  - tln goes in $BIN"
    say "  - tln setup then adds tln, the roc launcher and completions to ~/.local/bin,"
    say "    and the PATH line to your shell profile"
    # The script asks no question of its own (R-IS4, Design Q694): the prompts are those of tln setup.

    # A tln of another origin earlier on PATH runs before the new one (R-IS13). Only a note.
    other=$(command -v tln 2>/dev/null || true)
    case "$other" in
        "$BIN/tln"|"$HOME/.local/bin/tln") ;;
        /*) say "note: another tln is at $other; it may run before the new one" ;;
    esac

    mkdir -p "$BIN"
    # TMP and SUMS are globals: the trap runs after main has returned (R-IS12).
    # Download next to the final path, so the last step is a rename on one filesystem (R-IS5).
    TMP=""
    SUMS=$(mktemp "$BIN/.sums.XXXXXX")
    trap 'rm -f "$SUMS" "$TMP"' EXIT INT TERM

    fetch "$URL/sha256sums.txt" "$SUMS" || die "download failed: $URL/sha256sums.txt" 15
    want=$(awk -v f="$ASSET" '$2 == f || $2 == "*" f { print $1 }' "$SUMS")
    [ -n "$want" ] || die "sha256sums.txt has no line for $ASSET" 16

    # The installed tln is the release and it works: no download, no check, no rename (R-IS12).
    if [ -x "$BIN/tln" ] && [ "$(sha256_of "$BIN/tln")" = "$want" ] && ver=$("$BIN/tln" --version 2>/dev/null); then
        say "$ver is already installed at $BIN/tln (sha256 equal): download skipped"
    else
        TMP=$(mktemp "$BIN/.tln.XXXXXX")
        say "downloading $URL/$ASSET"
        fetch_bar "$URL/$ASSET" "$TMP" || die "download failed: $URL/$ASSET" 15
        got=$(sha256_of "$TMP")
        [ "$got" = "$want" ] || die "sha256 mismatch for $ASSET: expected $want, got $got" 16
        say "sha256 ok ($got)"

        # Attestation (R-S1, R-IS3, Q703): gh is usable when it is on PATH, the probe exits 0 (gh 2.49.0 or later) and it is logged in, in this order. A failed check stops the install.
        if command -v gh >/dev/null 2>&1 && gh attestation verify --repo "$REPO" --help >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
            gh attestation verify "$TMP" --repo "$REPO" >/dev/null || die "attestation check failed for $ASSET" 16
            say "attestation ok"
        else
            say "note: attestation not checked (needs gh 2.49.0 or later, logged in)"
        fi

        chmod +x "$TMP"
        # A binary that does not start never replaces a working one (R-S3).
        ver=$("$TMP" --version 2>/dev/null) || die "the downloaded tln does not start on this machine"
        # Read check (R-IS6, Q681, Q687): only the exit 19 (a data file that a newer tln wrote) stops the install.
        # Any other exit (2 from an older tln, 18, ...) goes on. The stderr of the check comes through.
        chk=0
        "$TMP" setup --check >/dev/null || chk=$?
        if [ "$chk" = 19 ]; then
            v=${ver#tln }
            say "install.sh: error: tln $v cannot read a data file that a newer tln wrote (the error above names it). The installed tln is kept."
            say "To use tln $v, move that file away to start fresh, then run install.sh again. Or install the newest release: install.sh with no --version."
            exit 19
        fi
        mv -f "$TMP" "$BIN/tln"
        TMP=""
        say "installed $ver at $BIN/tln"
    fi

    # tln setup writes the talon entry of tools.json and connects the shell (R-IS6).
    # With a terminal, its prompts (R-NI14, R-NI16) read from /dev/tty.
    # shellcheck disable=SC2086 # SETUP_ARGS is a list of flags
    if interactive; then
        "$BIN/tln" setup $SETUP_ARGS </dev/tty
    else
        "$BIN/tln" setup $SETUP_ARGS
    fi
}
main "$@"
}
