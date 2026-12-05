#!/usr/bin/env bash
# Smoke test of a Talon release on Linux, as a new user does it.
#
# The script runs all steps in a new container (default ubuntu:24.04), as a
# non-root user with a new HOME and SHELL=/bin/bash. It uses only the
# commands of README.md (and of DESIGN-CLI.md where README.md does not say).
#
#   1  install   The README line: curl -fsSL https://roc-talon.org/install.sh | sh
#   2  path      tln --version in a new login shell and a new interactive shell
#   3  release   tln init (Roc release 0.1.0), roc main.roc, roc build main.roc
#   4  nightly   tln roc default nightly, tln init, roc main.roc, roc build
#   5  summary   A table of the results
#
# Usage:
#   tests/smoke/release.sh [--image IMG] [--keep] [--name NAME]
#                          [--from N] [--to N] [--version V] [--mem SIZE]
#                          [--apt "PKG ..."]
#
#   --image IMG     The container image. Default: ubuntu:24.04.
#   --keep          Do not remove the container at the end (for debugging, or
#                   to continue with --from).
#   --name NAME     The container name. Default: talon-smoke-<image>-<pid>.
#                   With --from 2 or more, the container NAME must exist.
#   --from N        The first step (1 to 4). Default: 1.
#   --to N          The last step (1 to 4). Default: 4.
#   --version V     The tln version that step 2 expects. Default: Help.version
#                   of cli/lib/Help.roc.
#   --mem SIZE      The memory cap of the container. Default: 4g.
#   --apt "PKG ..." More packages to install as root before step 1. Default:
#                   none. The default set is: curl ca-certificates.
#
# Each step has its own time limit (at most 540 s), so that you can run one
# call of this script in a 600 s cap. For the full flow, run the steps in
# parts with --keep and --from/--to, with one container name.
#
# The script needs network access and docker. It passes no token and no
# TALON_* variable into the container: the user is anonymous.
#
# Results go to .tmp/smoke/<name>/ (results.tsv and one log per step).

set -u
set -o pipefail

repo=$(cd "$(dirname "$0")/../.." && pwd)
image=ubuntu:24.04
keep=0
name=""
from=1
to=4
# The default is the version of this tree, so that a version bump does not change this file.
want_version=$(sed -n 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$repo/cli/lib/Help.roc" | head -n 1)
mem=4g
apt_extra=""

die() { printf 'smoke: error: %s\n' "$*" >&2; exit 2; }

while [ $# -gt 0 ]; do
    case "$1" in
        --image) image=${2:?}; shift 2 ;;
        --keep) keep=1; shift ;;
        --name) name=${2:?}; shift 2 ;;
        --from) from=${2:?}; shift 2 ;;
        --to) to=${2:?}; shift 2 ;;
        --version) want_version=${2:?}; shift 2 ;;
        --mem) mem=${2:?}; shift 2 ;;
        --apt) apt_extra=${2:?}; shift 2 ;;
        -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

case "$from$to" in *[!0-9]*) die "--from and --to must be numbers" ;; esac
[ "$from" -ge 1 ] && [ "$to" -le 4 ] && [ "$from" -le "$to" ] || die "use 1 <= --from <= --to <= 4"
command -v docker >/dev/null || die "docker is not on PATH"

if [ -z "$name" ]; then
    name="talon-smoke-$(printf '%s' "$image" | tr -c 'a-zA-Z0-9' '-')$$"
fi

out="$repo/.tmp/smoke/$name"
mkdir -p "$out"
results="$out/results.tsv"
user=smoke
home=/home/$user

# ---------------------------------------------------------------- helpers

header() {
    printf '\n========================================================\n'
    printf '== Step %s\n' "$*"
    printf '========================================================\n'
}

# record STEP RESULT SECONDS DETAIL: add one line to the results table.
record() {
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >>"$results"
}

summary() {
    header "5: summary ($name, $image)"
    if [ ! -s "$results" ]; then
        echo "(no results)"
        return
    fi
    {
        printf 'STEP\tRESULT\tSECONDS\tDETAIL\n'
        cat "$results"
    } | column -t -s "$(printf '\t')"
    printf '\nLogs: %s\n' "$out"
}

cleanup() {
    if [ "$keep" = 1 ]; then
        printf '\nsmoke: container %s is kept. Remove it with: docker rm -f %s\n' "$name" "$name"
    else
        docker rm -f "$name" >/dev/null 2>&1 || true
    fi
}

# fail STEP SECONDS MESSAGE: record the fail, show the summary, stop.
fail() {
    record "$1" FAIL "$2" "$3"
    printf '\nsmoke: FAIL in step %s: %s\n' "$1" "$3" >&2
    summary
    cleanup
    exit 1
}

# as_user SECONDS LOG SCRIPT: run SCRIPT with bash -c as the test user, in a
# clean environment, with a time limit inside the container. The output goes
# to the terminal and to LOG. The exit code is the exit code of SCRIPT
# (124: the time limit).
as_user() {
    local limit=$1 log=$2 script=$3
    docker exec -i -u "$user" -w "$home" \
        -e HOME="$home" -e USER="$user" -e LOGNAME="$user" -e SHELL=/bin/bash \
        "$name" timeout -k 10 "$limit" bash -c "$script" </dev/null 2>&1 | tee -a "$log"
    return "${PIPESTATUS[0]}"
}

as_root() {
    docker exec -u 0 "$name" bash -c "$1"
}

now() { date +%s; }

# ---------------------------------------------------------------- container

if [ "$from" = 1 ]; then
    : >"$results"
    header "0: container ($image, memory $mem, user $user)"
    docker rm -f "$name" >/dev/null 2>&1 || true
    docker run -d --name "$name" --memory "$mem" --memory-swap "$mem" \
        "$image" sleep infinity >/dev/null || die "docker run failed"
    t0=$(now)
    # Only what a user needs: curl and the CA certificates. The script adds
    # more packages only with --apt.
    as_root "set -e
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq >/dev/null
        apt-get install -y -qq --no-install-recommends curl ca-certificates $apt_extra >/dev/null
        useradd -m -s /bin/bash $user
        echo \"image: \$(. /etc/os-release; echo \$PRETTY_NAME), arch \$(uname -m)\"" \
        2>&1 | tee "$out/0-container.log"
    [ "${PIPESTATUS[0]}" = 0 ] || fail 0 $(( $(now) - t0 )) "container setup failed (see $out/0-container.log)"
    record 0 PASS $(( $(now) - t0 )) "$(tail -1 "$out/0-container.log"); packages: curl ca-certificates $apt_extra"
else
    docker inspect "$name" >/dev/null 2>&1 || die "container $name does not exist; run step 1 first with --keep"
fi

# ---------------------------------------------------------------- step 1

step1() {
    header "1: install with the README line (Linux, macOS row)"
    local log="$out/1-install.log" t0 rc
    : >"$log"
    t0=$(now)
    # The exact line of README.md, section Install. No terminal: the
    # script must not ask (R-IS4). A time limit finds a hang.
    as_user 300 "$log" 'curl -fsSL https://roc-talon.org/install.sh | sh'
    rc=$?
    if [ "$rc" = 124 ] || grep -q 'Proceed?' "$log"; then
        # A FINDING: the plain line asked or did not end. Try the README
        # answer once (TALON_YES=1), so that the next steps can run.
        printf '\nsmoke: the plain README line asked or hung (exit %s). Try TALON_YES=1.\n' "$rc"
        record 1a FAIL $(( $(now) - t0 )) "plain README line asked or hung (exit $rc); FINDING"
        t0=$(now)
        as_user 300 "$log" 'curl -fsSL https://roc-talon.org/install.sh | TALON_YES=1 sh'
        rc=$?
    fi
    [ "$rc" = 0 ] || fail 1 $(( $(now) - t0 )) "install line exit $rc (see $log)"
    record 1 PASS $(( $(now) - t0 )) "curl -fsSL https://roc-talon.org/install.sh | sh: exit 0, no prompt"
}

# ---------------------------------------------------------------- step 2

step2() {
    header "2: tln --version in a new login shell and a new interactive shell"
    local log="$out/2-path.log" t0 rc v
    : >"$log"
    t0=$(now)
    echo "-- the shell files that setup changed (diff against /etc/skel):"
    as_user 30 "$log" 'for f in .profile .bashrc .bash_profile .bash_login; do
            [ -e "$HOME/$f" ] || continue
            if [ -e "/etc/skel/$f" ]; then
                diff "/etc/skel/$f" "$HOME/$f" | sed "s|^|$f: |"
            else
                sed "s|^|$f (new): |" "$HOME/$f"
            fi
        done; ls -l "$HOME/.local/bin"'

    # Login shell (bash -l reads .profile or .bash_profile). Note: the
    # Ubuntu and Debian /etc/skel/.profile already add ~/.local/bin when it
    # exists, so the diff above shows if setup wrote its own line.
    echo "-- bash -lc:"
    as_user 30 "$log" 'exec bash -lc "command -v tln roc"'
    v=$(as_user 30 "$log" 'exec bash -lc "tln --version"' | tail -1)
    echo "$v"
    case "$v" in
        *"$want_version"*) ;;
        *) fail 2 $(( $(now) - t0 )) "bash -lc: tln --version does not show $want_version: $v" ;;
    esac
    local login_v=$v

    echo "-- bash -ic:"
    # stderr of bash -i without a terminal has job control warnings; keep
    # only the last line.
    v=$(as_user 30 "$log" 'exec bash -ic "tln --version" 2>/dev/null' | tail -1)
    case "$v" in
        *"$want_version"*) ;;
        *) fail 2 $(( $(now) - t0 )) "bash -ic: tln --version does not show $want_version: $v" ;;
    esac
    echo "$v"
    record 2 PASS $(( $(now) - t0 )) "bash -lc: '$login_v'; bash -ic: '$v'"
}

# ---------------------------------------------------------------- steps 3, 4

# project_flow STEP DIR KIND PREP: make a project in DIR with tln init, check
# that the pin is of KIND (release or nightly), run it and build it.
# PREP is a command that runs first (in HOME), or empty.
project_flow() {
    local step=$1 dir=$2 kind=$3 prep=$4
    local log="$out/$step-$kind.log" t0 rc pin rocv rocv2 sec_init sec_run sec_build

    t0=$(now)
    : >"$log"
    if [ -n "$prep" ]; then
        echo "-- $prep"
        as_user 540 "$log" "exec bash -lc '$prep'"
        rc=$?
        [ "$rc" = 0 ] || fail "$step" $(( $(now) - t0 )) "'$prep' exit $rc (see $log)"
    fi

    # README quick start, section 2.
    echo "-- mkdir $dir && cd $dir && tln init"
    local t1; t1=$(now)
    as_user 540 "$log" "exec bash -lc 'mkdir $dir && cd $dir && tln init'"
    rc=$?
    sec_init=$(( $(now) - t1 ))
    [ "$rc" = 0 ] || fail "$step" $(( $(now) - t0 )) "tln init exit $rc after ${sec_init}s (see $log)"

    echo "-- main.roc:"
    as_user 10 "$log" "cat $dir/main.roc"
    pin=$(docker exec -u "$user" "$name" sed -n 's/^[[:space:]]*roc:[[:space:]]*"\([^"]*\)".*/\1/p' "$home/$dir/main.roc" | head -1)
    [ -n "$pin" ] || fail "$step" $(( $(now) - t0 )) "main.roc has no roc: pin"
    case "$kind:$pin" in
        release:0.1.0) ;;
        nightly:nightly-*) ;;
        *) fail "$step" $(( $(now) - t0 )) "the roc: pin is '$pin', expected a $kind compiler" ;;
    esac

    echo "-- tln roc list; roc version; roc --version (in $dir)"
    as_user 60 "$log" "exec bash -lc 'cd $dir && tln roc list'"
    rocv=$(as_user 60 "$log" "exec bash -lc 'cd $dir && roc version'" | tail -1)
    rocv2=$(as_user 60 "$log" "exec bash -lc 'cd $dir && roc --version'" | tail -1)
    echo "roc version: $rocv"
    echo "roc --version: $rocv2"

    # README quick start, section 4.
    echo "-- roc main.roc"
    t1=$(now)
    local o
    o=$(as_user 540 "$log" "exec bash -lc 'cd $dir && roc main.roc'")
    rc=$?
    sec_run=$(( $(now) - t1 ))
    printf '%s\n' "$o"
    [ "$rc" = 0 ] || fail "$step" $(( $(now) - t0 )) "roc main.roc exit $rc (pin $pin, see $log)"
    case "$o" in *Hello*) ;; *) fail "$step" $(( $(now) - t0 )) "roc main.roc did not print Hello (pin $pin)" ;; esac

    echo "-- roc build main.roc; ./main"
    t1=$(now)
    as_user 540 "$log" "exec bash -lc 'cd $dir && roc build main.roc && ls -l'"
    rc=$?
    sec_build=$(( $(now) - t1 ))
    [ "$rc" = 0 ] || fail "$step" $(( $(now) - t0 )) "roc build main.roc exit $rc (pin $pin, see $log)"
    o=$(as_user 30 "$log" "exec bash -lc 'cd $dir && ./main'")
    rc=$?
    printf '%s\n' "$o"
    [ "$rc" = 0 ] || fail "$step" $(( $(now) - t0 )) "./main exit $rc (pin $pin)"
    case "$o" in *Hello*) ;; *) fail "$step" $(( $(now) - t0 )) "./main did not print Hello (pin $pin)" ;; esac

    record "$step" PASS $(( $(now) - t0 )) "pin $pin; roc version: '$rocv'; roc --version: '$rocv2'; init ${sec_init}s, run ${sec_run}s, build ${sec_build}s"
}

step3() {
    header "3: release channel: tln init with Roc 0.1.0, run and build hello world"
    # With nothing installed, init tries the releases first (Resolution
    # R-NS2), so the pin must be 0.1.0.
    project_flow 3 hello release ""
}

step4() {
    header "4: nightly channel: tln roc default nightly, then tln init, run and build"
    # README.md does not say how to select the nightlies. `nightly = true`
    # is the default (Resolution R-NS11) and only allows them. DESIGN-CLI.md
    # R-CS2 and R-SC10: `tln roc default nightly` installs the newest nightly
    # and makes it the global default; init then stays in that line (R-NS2).
    project_flow 4 hello-nightly nightly "tln roc default nightly"
}

for s in 1 2 3 4; do
    if [ "$s" -ge "$from" ] && [ "$s" -le "$to" ]; then
        "step$s"
    fi
done

summary
cleanup
exit 0
