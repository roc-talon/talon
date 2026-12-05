#!/usr/bin/env bash
# Tests for install.sh and install.ps1 against a fake release on file:// URLs. No test uses the network (a fake curl answers for the URLs of the default release page).
# Rules: R-S1 R-S4 R-IS1 to R-IS8 (R-IS5 curl -#: slice 294, Design Q699) R-HF10 R-NI15 (removed by Design Q694, slice 293) R-EV10 (DESIGN-CLI.md 6.5), R-IS11 R-IS12 R-IS13 (ids, docs/install-site.md 2, slice 266), slice 052 (docs/slices/052-release-install.md), R-IS6 read check of the data files `tln setup --check` (slice 287, Design Q681, Q687).
# Usage: install/test.sh [sh ...]   shells to run install.sh with (default: dash bash busybox sh)
#        PWSH=<path to pwsh>       also tests install.ps1 (on Linux: Windows target faked)
# scripts/test.sh runs this file in its self-test (row install), with the shells of the machine and pwsh when there is one.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
pass=0 fail=0
ok() { pass=$((pass + 1)); echo "ok   $*"; }
bad() { fail=$((fail + 1)); echo "FAIL $*"; }

# Fake release: tln prints a version (and records the file it ran on, R-IS5), and `tln setup` records its arguments, its asset (the target in the file name) and whether stdin is a terminal (R-IS6).
release() { # release <dir> <version>
    mkdir -p "$1"
    for t in x64musl arm64musl x64mac arm64mac x64win.exe arm64win.exe; do
        printf '#!/bin/sh\n[ "$1" = --version ] && { echo "$0" >> "$(dirname "$0")/version.log"; echo "tln %s"; exit 0; }\necho "$*" > "$(dirname "$0")/setup.log"\necho %s > "$(dirname "$0")/asset.log"\nif [ -t 0 ]; then echo tty; else echo no-tty; fi > "$(dirname "$0")/stdin.log"\n' "$2" "$t" > "$1/tln-$t"
    done
    (cd "$1" && sha256sum tln-* > sha256sums.txt)
}
release "$W/rel/latest/download" 0.4.0
release "$W/rel/download/v0.3.1" 0.3.1
BASE="file://$W/rel"

# Slice 287 (R-IS6, Design Q681, Q687): fake releases whose tln reads the data files as a real tln does. Each call is logged in $HOME/calls.log as `<file it ran on>|<arguments>`.
# --version: prints the version and reads nothing.
# `setup --check` (mode new, 0.0.3 and later): reads tools.json, share.json (<data>), projects.json and only the user_version of compat.db (<cache>/talon; 4 bytes, big-endian, at byte 60 of the SQLite header).
#   Each file with a JSON `format` above 1 or a user_version above 1 gets the R-TF3 text (0.0.3 form, Q681 (2)) on stderr; then exit 19. Else exit 0. It writes nothing.
# `setup --check` (mode old, 0.0.1 and 0.0.2): the R-FL12 usage error, exit 2, as `Args.finish` of those releases. (mode err18): a file it cannot read, exit 18.
# Each other call (`setup ...`): reads tools.json (a newer one: exit 19, as `tln setup` does), then writes its arguments to setup.log next to itself, and exits 0.
statefake() { # statefake <file> <version> <new|old|err18>
    cat > "$1" <<EOF
#!/bin/sh
echo "\$0|\$*" >> "\$HOME/calls.log"
[ "\$1" = --version ] && { echo "tln $2"; exit 0; }
data="\${XDG_DATA_HOME:-\$HOME/.local/share}/talon"
cache="\${XDG_CACHE_HOME:-\$HOME/.cache}/roc/talon"
newer() { [ -f "\$1" ] && grep -Eq '"format"[[:space:]]*:[[:space:]]*([2-9]|[1-9][0-9]+)' "\$1"; }
tf3() { echo "tln: error: \$1: \$2 is newer than this tln (\$3). Update tln (tln tool update talon), or move \$1 away to start fresh" >&2; }
if [ "\$*" = "setup --check" ]; then
    case $3 in
        old) echo "tln: error: flag '--check' is not for 'setup'" >&2; exit 2 ;;
        err18) echo "tln: error: \$data/tools.json: cannot read the file (permission denied)" >&2; exit 18 ;;
    esac
    bad=0
    for f in "\$data/tools.json" "\$data/share.json" "\$cache/projects.json"; do
        if newer "\$f"; then tf3 "\$f" "format 2" "format 1"; bad=1; fi
    done
    if [ -f "\$cache/compat.db" ]; then
        set -- \$(od -An -tu1 -j60 -N4 "\$cache/compat.db")
        uv=\$(( (\$1 << 24) + (\$2 << 16) + (\$3 << 8) + \$4 ))
        if [ "\$uv" -gt 1 ]; then tf3 "\$cache/compat.db" "user_version \$uv" "user_version 1"; bad=1; fi
    fi
    [ \$bad = 1 ] && exit 19
    exit 0
fi
if newer "\$data/tools.json"; then tf3 "\$data/tools.json" "format 2" "format 1"; exit 19; fi
echo "\$*" > "\$(dirname "\$0")/setup.log"
exit 0
EOF
}
fakerel() { # fakerel <version> <mode>: the release download/v<version> of rel-state
    mkdir -p "$W/rel-state/download/v$1"
    for t in x64musl arm64musl x64mac arm64mac x64win.exe arm64win.exe; do statefake "$W/rel-state/download/v$1/tln-$t" "$1" "$2"; done
    (cd "$W/rel-state/download/v$1" && sha256sum tln-* > sha256sums.txt)
}
fakerel 0.3.1 new; fakerel 0.0.2 old; fakerel 0.3.2 err18
# compat.db files with user_version 1 (readable) and 2 (newer), made with the sqlite3 module of Python.
mkdb() { python3 -I -c 'import sqlite3, sys; c = sqlite3.connect(sys.argv[1]); c.execute("create table facts (x)"); c.execute("pragma user_version = " + sys.argv[2]); c.commit(); c.close()' "$1" "$2"; }
mkdb "$W/compat-1.db" 1; mkdb "$W/compat-2.db" 2
# state <home> <newer file or none>: the 4 data files with format 1 (user_version 1), and the named one with format 2 (user_version 2).
state() {
    local d="$1/.local/share/talon" c="$1/.cache/roc/talon" fmt
    mkdir -p "$d" "$c"
    fmt=1; [ "$2" = tools.json ] && fmt=2; printf '{"format":%s,"tools":{}}\n' $fmt > "$d/tools.json"
    fmt=1; [ "$2" = share.json ] && fmt=2; printf '{"format":%s}\n' $fmt > "$d/share.json"
    fmt=1; [ "$2" = projects.json ] && fmt=2; printf '{"format":%s,"projects":[]}\n' $fmt > "$c/projects.json"
    if [ "$2" = compat.db ]; then cp "$W/compat-2.db" "$c/compat.db"; else cp "$W/compat-1.db" "$c/compat.db"; fi
}
# linkedhome <home>: an installed tln 0.4.0 in the data bin dir, and the entries tln and roc of ~/.local/bin as hard links to it (as tln setup makes them, R-ST7).
linkedhome() {
    mkdir -p "$1/$BINSUB" "$1/.local/bin"
    printf '#!/bin/sh\necho "$0|$*" >> "$HOME/old-calls.log"\necho "tln 0.4.0"\n' > "$1/$BINSUB/tln"; chmod +x "$1/$BINSUB/tln"
    ln "$1/$BINSUB/tln" "$1/.local/bin/tln"; ln "$1/$BINSUB/tln" "$1/.local/bin/roc"
}
ino() { ls -i "$1" | awk '{print $1}'; }

# run <shell> <home> [args...]: non-interactive, no gh, fake HOME. XPATH is put before PATH, XENV is a list of NAME=value for the script.
XPATH="" XENV=()
mkdir -p "$W/nogh" "$W/uname-linux"
# The default machine of the tests is Linux x86_64 (target x64musl), so the tests give the same result on macOS. busybox sh runs its own uname applet: on Linux x86_64 it gives the same.
printf '#!/bin/sh\ncase "$1" in -s) echo Linux ;; -m) echo x86_64 ;; *) echo Linux ;; esac\n' > "$W/uname-linux/uname"; chmod +x "$W/uname-linux/uname"
run() {
    local sh=$1 home=$2; shift 2
    mkdir -p "$home"
    env -i PATH="${XPATH:+$XPATH:}$W/uname-linux:$W/nogh:/usr/bin:/bin" HOME="$home" CI=true TALON_DOWNLOAD_BASE="$BASE" ${XENV[@]+"${XENV[@]}"} \
        $sh "$HERE/install.sh" "$@" > "$home/out" 2>&1
}
# trun <shell> <home> <answers> [args...]: the script under a pseudo terminal (tests/tools/ptyrun.py) that types the answers. TENV is the list of NAME=value (default: TALON_INTERACTIVE=1).
# PIPE=1 is `curl | sh`: the script is the stdin of the shell, so the answer must come from /dev/tty (R-IS4).
PTY="$HERE/../tests/tools/ptyrun.py"
TENV=(TALON_INTERACTIVE=1) PIPE=""
trun() {
    local sh=$1 home=$2 answers=$3; shift 3
    mkdir -p "$home"
    if [ -n "$PIPE" ]; then
        env -i PATH="${XPATH:+$XPATH:}$W/uname-linux:$W/nogh:/usr/bin:/bin" HOME="$home" TALON_DOWNLOAD_BASE="$BASE" ${TENV[@]+"${TENV[@]}"} \
            python3 -I "$PTY" "$answers" /bin/sh -c "cat '$HERE/install.sh' | $sh -s -- $*" > "$home/out" 2>&1
    else
        env -i PATH="${XPATH:+$XPATH:}$W/uname-linux:$W/nogh:/usr/bin:/bin" HOME="$home" TALON_DOWNLOAD_BASE="$BASE" ${TENV[@]+"${TENV[@]}"} \
            python3 -I "$PTY" "$answers" $sh "$HERE/install.sh" "$@" > "$home/out" 2>&1
    fi
}
# A fake gh (R-S1, R-IS3): `gh auth status` and `gh attestation verify` answer as asked, and each call is logged.
# The probe `gh attestation verify --repo roc-talon/talon --help` exits 0 for a new gh. The 4th word `old` is a gh before 2.49 (R-IS3, slice 297): every `gh attestation ...` call prints `unknown command "attestation" for "gh"` and exits 1.
mkgh() { # mkgh <dir> <auth ok|no> <verify ok|fail> [old]
    mkdir -p "$1"
    printf '#!/bin/sh\necho "$*" >> "%s/gh.log"\ncase "$1" in\nattestation) [ "%s" = old ] && { echo "unknown command \\"attestation\\" for \\"gh\\"" >&2; exit 1; } ;;\nesac\ncase "$1 $2" in\n"auth status") [ %s = ok ] ;;\n"attestation verify") case "$*" in *" --help") true ;; *) [ %s = ok ] ;; esac ;;\nesac\n' "$1" "${4:-new}" "$2" "$3" > "$1/gh"
    chmod +x "$1/gh"
}
BINSUB=.local/share/talon/bin
# A home with an installed tln (content: $2).
oldhome() { mkdir -p "$1/$BINSUB"; printf '%s' "$2" > "$1/$BINSUB/tln"; }
# The files in a bin dir other than tln and the logs of the fake tln: a temp file that was left would show here.
extras() { ls -A "$1/$BINSUB" | grep -v -e '^tln$' -e '[.]log$' | tr '\n' ' '; }

if [ $# -gt 0 ]; then SHELLS=("$@"); else SHELLS=(dash bash "busybox sh"); fi
for sh in "${SHELLS[@]}"; do
    n=$(printf %s "$sh" | tr -c "A-Za-z0-9" _)   # the name in file names: "/bin/sh" and "busybox sh" must not make paths
    # R-IS1 R-IS2 R-IS6 R-IS4: the newest release (latest/download), setup gets the flags. Slice 293 (Design Q694, R-NI15 removed): the script asks no question in any mode, so it prints no "Non-interactive mode" line (a proposal, TW24: the line said that there was no prompt).
    h="$W/h-$n-latest"
    if run "$sh" "$h" --no-modify-path && [ -x "$h/.local/share/talon/bin/tln" ] &&
        grep -q '^setup --no-modify-path$' "$h/.local/share/talon/bin/setup.log" && grep -q 'tln 0.4.0' "$h/out" &&
        ! grep -q 'Non-interactive mode' "$h/out" && ! grep -q 'Proceed?' "$h/out"; then
        ok "$sh: latest release, setup gets the flags"
    else bad "$sh: latest release"; cat "$h/out"; fi
    # R-ST20 (slice 291, Design Q692 D9): user output names no section of the design files. The output of the run above has no "DESIGN" (the banner said "DESIGN-CLI.md 6.7").
    if ! grep -q 'DESIGN' "$h/out"; then ok "$sh: R-ST20: the output names no design file"
    else bad "$sh: R-ST20: the output names a design file"; grep 'DESIGN' "$h/out"; fi

    # R-S4 R-IS6 R-IS4: an exact version. --yes is passed to setup.
    h="$W/h-$n-ver"
    if run "$sh" "$h" --version v0.3.1 --yes && grep -q 'installed tln 0.3.1' "$h/out" &&
        grep -q '^setup --yes$' "$h/.local/share/talon/bin/setup.log"; then
        ok "$sh: --version v0.3.1 --yes"
    else bad "$sh: --version"; cat "$h/out"; fi

    # R-IS3 R-IS5 R-IS7 R-S3: a bad checksum stops with exit 16 and keeps the old binary
    h="$W/h-$n-sum"; mkdir -p "$h/.local/share/talon/bin"; echo old > "$h/.local/share/talon/bin/tln"
    cp -r "$W/rel" "$W/rel-bad-$n"; echo tampered >> "$W/rel-bad-$n/latest/download/tln-x64musl"
    BASE="file://$W/rel-bad-$n" run "$sh" "$h"; rc=$?
    if [ $rc = 16 ] && grep -q 'sha256 mismatch' "$h/out" && [ "$(cat "$h/.local/share/talon/bin/tln")" = old ] &&
        [ -z "$(ls -A "$h/.local/share/talon/bin" | grep -v '^tln$')" ]; then
        ok "$sh: sha256 mismatch, exit 16, old tln kept, no temp files"
    else bad "$sh: sha256 mismatch (rc $rc)"; cat "$h/out"; fi

    # R-IS7: a download error is exit 15
    h="$W/h-$n-404"
    run "$sh" "$h" --version 9.9.9; rc=$?
    if [ $rc = 15 ] && grep -q 'download failed' "$h/out"; then ok "$sh: missing release, exit 15"
    else bad "$sh: missing release (rc $rc)"; cat "$h/out"; fi

    # R-IS7: a bad argument is exit 2 (also a missing value). R-IS8: there is no uninstall script and no --uninstall.
    h="$W/h-$n-arg"
    run "$sh" "$h" --bogus; rc=$?
    run "$sh" "$h-b" --version; rc2=$?
    run "$sh" "$h-c" --uninstall; rc3=$?
    run "$sh" "$h-d" --help
    if [ $rc = 2 ] && [ $rc2 = 2 ] && [ $rc3 = 2 ] && ! ls "$HERE" | grep -qi uninstall && ! grep -qi uninstall "$h-d/out"; then
        ok "$sh: unknown argument, missing value and --uninstall, exit 2"
    else bad "$sh: unknown argument (rc $rc $rc2 $rc3)"; fi

    # R-IS3 R-S1: the attestation, only when gh is installed and logged in. A good one: `attestation ok`, gh is asked for the repository of Talon and for the temp file in the bin dir. A bad one: exit 16, the old tln stays, no temp file, setup is not run.
    # gh that is not logged in: the note, no attestation call.
    mkgh "$W/gh-$n-ok" ok ok; mkgh "$W/gh-$n-bad" ok fail; mkgh "$W/gh-$n-out" no ok
    h="$W/h-$n-att-ok"; XPATH="$W/gh-$n-ok" run "$sh" "$h" --yes; rc=$?
    h2="$W/h-$n-att-bad"; oldhome "$h2" old; XPATH="$W/gh-$n-bad" run "$sh" "$h2" --yes; rc2=$?
    h3="$W/h-$n-att-out"; XPATH="$W/gh-$n-out" run "$sh" "$h3" --yes; rc3=$?
    if [ $rc = 0 ] && grep -q 'attestation ok' "$h/out" && grep -q '^auth status$' "$W/gh-$n-ok/gh.log" &&
        grep -q "^attestation verify .*/talon/bin/\\.tln\\..* --repo roc-talon/talon\$" "$W/gh-$n-ok/gh.log" &&
        [ $rc2 = 16 ] && grep -q 'attestation check failed' "$h2/out" && [ "$(cat "$h2/$BINSUB/tln")" = old ] && [ -z "$(extras "$h2")" ] && [ ! -e "$h2/$BINSUB/setup.log" ] &&
        [ $rc3 = 0 ] && grep -q 'attestation not checked' "$h3/out" && ! grep -q '^attestation verify /' "$W/gh-$n-out/gh.log"; then
        ok "$sh: attestation checked with gh, a failed check is exit 16 and keeps the old tln, gh not logged in is a note"
    else bad "$sh: attestation (rc $rc $rc2 $rc3)"; cat "$h/out" "$h2/out" "$h3/out"; cat "$W/gh-$n-ok/gh.log"; fi

    # R-IS3 R-S1 (slice 297): the probe `gh attestation verify --repo roc-talon/talon --help` runs once before the login check (Design R-IS3 order), and the verify of the file runs only after a probe that exits 0.
    # A gh before 2.49 (no `attestation` command): the note with the version, no `attestation ok`, no verify of the file, exit 0, the tln is installed. A new gh: the probe is the call before the verify.
    mkgh "$W/gh-$n-old" ok ok old
    h4="$W/h-$n-att-old"; XPATH="$W/gh-$n-old" run "$sh" "$h4" --yes; rc4=$?
    if [ $rc4 = 0 ] && grep -q 'note: attestation not checked (needs gh 2.49.0 or later, logged in)' "$h4/out" && ! grep -q 'attestation ok' "$h4/out" &&
        ! grep -q 'attestation check failed' "$h4/out" && ! grep -q 'unknown command' "$h4/out" &&
        [ "$(grep -c '^attestation verify --repo roc-talon/talon --help$' "$W/gh-$n-old/gh.log")" = 1 ] && ! grep -q '^attestation verify /' "$W/gh-$n-old/gh.log" &&
        [ -x "$h4/$BINSUB/tln" ] && [ -z "$(extras "$h4")" ] &&
        [ "$(grep -e '^auth status$' -e '^attestation verify --repo roc-talon/talon --help$' "$W/gh-$n-ok/gh.log" | head -2 | tr '\n' '|')" = "attestation verify --repo roc-talon/talon --help|auth status|" ]; then
        ok "$sh: a gh before 2.49 is probed with --help, the note says so, the verify is not called, the install goes on"
    else bad "$sh: old gh (rc $rc4)"; cat "$h4/out"; cat "$W/gh-$n-old/gh.log"; fi

    # R-IS3: a sha256sums.txt with no line for the asset is exit 16
    cp -r "$W/rel" "$W/rel-noline-$n"; grep -v ' tln-x64musl$' "$W/rel/latest/download/sha256sums.txt" > "$W/rel-noline-$n/latest/download/sha256sums.txt"
    h="$W/h-$n-noline"; BASE="file://$W/rel-noline-$n" run "$sh" "$h"; rc=$?
    if [ $rc = 16 ] && grep -q 'sha256sums.txt has no line for tln-x64musl' "$h/out" && [ -z "$(extras "$h")" ]; then ok "$sh: no sha256 line for the asset, exit 16"
    else bad "$sh: no sha256 line (rc $rc)"; cat "$h/out"; fi

    # R-IS5 R-S3: the file is a temp file in the bin dir (the same file system: the last step is a rename). --version runs on it before the rename. A binary that does not start never replaces the old one and leaves no temp file.
    h="$W/h-$n-temp"; run "$sh" "$h" --yes; rc=$?
    cp -r "$W/rel" "$W/rel-broken-$n"; printf '#!/bin/sh\nexit 1\n' > "$W/rel-broken-$n/latest/download/tln-x64musl"; (cd "$W/rel-broken-$n/latest/download" && sha256sum tln-* > sha256sums.txt)
    h2="$W/h-$n-broken"; oldhome "$h2" old; BASE="file://$W/rel-broken-$n" run "$sh" "$h2"; rc2=$?
    if [ $rc = 0 ] && grep -q "^$h/$BINSUB/[.]tln[.][A-Za-z0-9]*\$" "$h/$BINSUB/version.log" && [ -z "$(extras "$h")" ] &&
        [ $rc2 = 1 ] && grep -q 'does not start' "$h2/out" && [ "$(cat "$h2/$BINSUB/tln")" = old ] && [ -z "$(extras "$h2")" ]; then
        ok "$sh: --version runs on the temp file in the bin dir, a binary that does not start keeps the old tln"
    else bad "$sh: temp file and --version (rc $rc $rc2)"; cat "$h/$BINSUB/version.log" "$h2/out"; fi

    # R-S4: the repair path. install.sh needs no working tln: with an old tln that does not start, --version 0.3.1 installs. It also goes back from a newer release (no rollback command, no copy of the old file).
    h="$W/h-$n-repair"; oldhome "$h" '#!/bin/sh
exit 127
'
    run "$sh" "$h" --version 0.3.1 --yes; rc=$?
    h2="$W/h-$n-back"; run "$sh" "$h2" --yes; run "$sh" "$h2" --version 0.3.1 --yes; rc2=$?
    if [ $rc = 0 ] && [ "$("$h/$BINSUB/tln" --version)" = "tln 0.3.1" ] && [ -z "$(extras "$h")" ] &&
        [ $rc2 = 0 ] && [ "$("$h2/$BINSUB/tln" --version)" = "tln 0.3.1" ] && [ -z "$(extras "$h2")" ]; then
        ok "$sh: --version repairs a tln that does not start and goes back from a newer release, no copy of the old file"
    else bad "$sh: repair (rc $rc $rc2)"; cat "$h/out" "$h2/out"; fi

    # R-IS3 R-IS12: the script uses the URLs of the release page and nothing else: no API call, no token. A fake curl logs its arguments and fails (exit 22, so the script ends with exit 15). The first URL is sha256sums.txt (R-IS12: the script gets it before the binary).
    mkdir -p "$W/fakecurl-$n"; printf '#!/bin/sh\necho "$*" >> "%s"\nexit 22\n' "$W/curl-$n.log" > "$W/fakecurl-$n/curl"; chmod +x "$W/fakecurl-$n/curl"
    : > "$W/curl-$n.log"
    XPATH="$W/fakecurl-$n"; XENV=(GITHUB_TOKEN=tok123 GH_TOKEN=tok123)
    BASE="" run "$sh" "$W/h-$n-u1" --yes; rc=$?
    XENV=()
    BASE="" run "$sh" "$W/h-$n-u2" --yes --version v0.3.1
    XENV=(TALON_REPO=foo/bar)
    BASE="" run "$sh" "$W/h-$n-u3" --yes
    if [ $rc = 15 ] && [ "$(wc -l < "$W/curl-$n.log" | tr -d ' ')" = 3 ] &&
        sed -n 1p "$W/curl-$n.log" | grep -q ' https://github.com/roc-talon/talon/releases/latest/download/sha256sums.txt ' &&
        sed -n 2p "$W/curl-$n.log" | grep -q ' https://github.com/roc-talon/talon/releases/download/v0.3.1/sha256sums.txt ' &&
        sed -n 3p "$W/curl-$n.log" | grep -q ' https://github.com/foo/bar/releases/latest/download/sha256sums.txt ' &&
        ! grep -q -e 'api[.]github' -e 'tok123' -e 'Authorization' -e ' -H' "$W/curl-$n.log"; then
        ok "$sh: release page URLs only (latest/download, download/v<version>, TALON_REPO), no API call, no token"
    else bad "$sh: URLs (rc $rc)"; cat "$W/curl-$n.log"; fi
    XPATH="" XENV=()

    # R-IS4 R-IS6 R-EV10 (slice 293, Design Q694 D3: R-NI15 is removed): under a terminal, `curl | sh` (the script is stdin). The script asks no question: a typed n is not read by the script
    # (it does not cancel), Enter changes nothing, the install goes on, and tln setup gets /dev/tty as stdin (R-IS6: its prompts R-NI14 and R-NI16 read from it). --yes and TALON_YES=1 pass --yes to setup.
    printf 'n\n' > "$W/ans-n"; printf '\n' > "$W/ans-enter"; : > "$W/ans-none"
    PIPE=1
    h="$W/h-$n-ask-n"; trun "$sh" "$h" "$W/ans-n" --no-modify-path; rc=$?
    h2="$W/h-$n-ask-y"; trun "$sh" "$h2" "$W/ans-enter" --no-modify-path; rc2=$?
    h3="$W/h-$n-ask-yes"; trun "$sh" "$h3" "$W/ans-none" --yes; rc3=$?
    if [ $rc = 0 ] && ! grep -q 'Proceed?' "$h/out" && ! grep -q 'cancelled' "$h/out" && grep -q 'installed tln 0.4.0' "$h/out" && [ "$(cat "$h/$BINSUB/stdin.log")" = tty ] && grep -q '^setup --no-modify-path$' "$h/$BINSUB/setup.log" &&
        [ $rc2 = 0 ] && ! grep -q 'Proceed?' "$h2/out" && grep -q 'installed tln 0.4.0' "$h2/out" && [ "$(cat "$h2/$BINSUB/stdin.log")" = tty ] && grep -q '^setup --no-modify-path$' "$h2/$BINSUB/setup.log" &&
        [ $rc3 = 0 ] && ! grep -q 'Proceed?' "$h3/out" && [ "$(cat "$h3/$BINSUB/stdin.log")" = tty ] && grep -q '^setup --yes$' "$h3/$BINSUB/setup.log"; then
        ok "$sh: curl | sh: no question (n and Enter change nothing), setup reads /dev/tty, --yes goes to setup"
    else bad "$sh: the question (rc $rc $rc2 $rc3)"; cat "$h/out" "$h2/out" "$h3/out"; fi
    TENV=(TALON_INTERACTIVE=1 TALON_YES=1)
    h="$W/h-$n-ask-env"; trun "$sh" "$h" "$W/ans-enter"; rc=$?
    if [ $rc = 0 ] && ! grep -q 'Proceed?' "$h/out" && grep -q '^setup --yes$' "$h/$BINSUB/setup.log"; then ok "$sh: TALON_YES=1 asks nothing and passes --yes to setup (R-EV10)"
    else bad "$sh: TALON_YES=1 (rc $rc)"; cat "$h/out"; fi
    # The non-interactive rules of section 4 (R-EV8): each of these is non-interactive, also under a terminal. The script asks nothing (as in each mode, slice 293) and prints no "Non-interactive mode" line (TW24 proposal).
    for e in TALON_INTERACTIVE=0 CI=true CI=1 DEBIAN_FRONTEND=noninteractive NONINTERACTIVE=1; do
        TENV=("$e"); h="$W/h-$n-ni-$e"; trun "$sh" "$h" "$W/ans-none" --no-modify-path; rc=$?
        if [ $rc = 0 ] && ! grep -q 'Proceed?' "$h/out" && ! grep -q 'Non-interactive mode' "$h/out" && grep -q 'installed tln 0.4.0' "$h/out"; then ok "$sh: $e is non-interactive, no question"
        else bad "$sh: $e (rc $rc)"; cat "$h/out"; fi
    done
    TENV=(TALON_INTERACTIVE=1) PIPE=""


    # R-IS11 (G1): a script cut by the network never changes anything. For each line count n below the total, the first n lines on stdin of sh create nothing in HOME (no file, no directory) and never print the success line. Also cuts inside the last line, and cuts at byte positions inside the body.
    total=$(wc -l < "$HERE/install.sh" | tr -d ' ')
    g1() { # g1 <home> <head option> <count>: the first part of install.sh on stdin of the shell, no network (file:// fake release)
        mkdir -p "$1"
        head "$2" "$3" "$HERE/install.sh" > "$W/g1-part-$n"
        timeout 20 env -i PATH="$W/uname-linux:$W/nogh:/usr/bin:/bin" HOME="$1" CI=true TALON_DOWNLOAD_BASE="$BASE" $sh < "$W/g1-part-$n" > "$W/g1-out-$n" 2>&1
    }
    g1_clean() { # true when the cut made nothing and printed no success line
        [ -z "$(find "$1" -mindepth 1 2>/dev/null | head -n 1)" ] && ! grep -q 'installed tln' "$W/g1-out-$n"
    }
    # A cut that keeps each byte before the trailing white space (spaces, tabs, newlines) of install.sh is the complete script: it may run and install, so it is no cut and is not judged.
    # Each part is a prefix of the file, so its byte count tells it: a part of at least full_len bytes is complete. (Without this rule, a byte cut at size - 1 failed G1 by chance.)
    full_len=$(python3 -I -c 'import sys; print(len(open(sys.argv[1], "rb").read().rstrip(b" \t\r\n")))' "$HERE/install.sh")
    g1_whole() { [ "$(wc -c < "$W/g1-part-$n" | tr -d ' ')" -ge "$full_len" ]; }
    bad_cuts=""
    i=0
    while [ $i -lt "$total" ]; do
        h="$W/g1-$n-l$i"; g1 "$h" -n $i
        g1_whole || g1_clean "$h" || bad_cuts="$bad_cuts $i"
        rm -rf "$h"; i=$((i + 1))
    done
    if [ -z "$bad_cuts" ]; then ok "$sh: G1: the first n lines (n = 0 to $((total - 1))) on stdin create nothing and print no success line"
    else bad "$sh: G1: cut at line count(s):$(echo "$bad_cuts" | cut -c 1-200)"; fi
    # A cut at each byte of the last 3 lines creates nothing, also after `main` or `main "$@` (the body is one brace group). A cut that only loses the final newline is the complete script and is not tested.
    size=$(wc -c < "$HERE/install.sh" | tr -d ' ')
    start=$(head -n $((total - 3)) "$HERE/install.sh" | wc -c | tr -d ' ')
    bad_cuts=""; k=$((start + 1))
    while [ $k -le $((size - 2)) ]; do
        h="$W/g1-$n-w$k"; g1 "$h" -c $k
        g1_whole || g1_clean "$h" || bad_cuts="$bad_cuts $k"
        rm -rf "$h"; k=$((k + 1))
    done
    if [ -z "$bad_cuts" ]; then ok "$sh: G1: a cut at each byte of the last 3 lines (bytes $((start + 1)) to $((size - 2))) creates nothing"
    else bad "$sh: G1: cut at byte(s) of the last 3 lines:$(echo "$bad_cuts" | cut -c 1-200)"; fi
    bad_cuts=""; b=40
    while [ $b -lt "$size" ]; do
        h="$W/g1-$n-b$b"; g1 "$h" -c $b
        g1_whole || g1_clean "$h" || bad_cuts="$bad_cuts $b"
        rm -rf "$h"; b=$((b + 53))
    done
    if [ -z "$bad_cuts" ]; then ok "$sh: G1: cuts at byte positions inside the body (every 53 bytes) create nothing"
    else bad "$sh: G1: byte cut(s)$(echo "$bad_cuts" | cut -c 1-200)"; fi
    # The whole file still installs.
    h="$W/g1-$n-full"; g1 "$h" -n "$total"
    if [ -x "$h/$BINSUB/tln" ] && grep -q 'installed tln 0.4.0' "$W/g1-out-$n"; then ok "$sh: G1: the whole script on stdin installs"
    else bad "$sh: G1: the whole script on stdin"; cat "$W/g1-out-$n"; fi

    # R-IS12 (G2): a second run with the same sha256 does not fetch the binary, fetches sha256sums.txt, and runs setup. A damaged installed file is fetched again. --version of another release is fetched.
    # The fake curl logs its arguments and calls the real curl.
    mkdir -p "$W/g2curl-$n"; printf '#!/bin/sh\necho "$*" >> "%s"\nexec %s "$@"\n' "$W/g2-$n.log" "$(command -v curl)" > "$W/g2curl-$n/curl"; chmod +x "$W/g2curl-$n/curl"
    h="$W/h-$n-g2"; XPATH="$W/g2curl-$n"
    run "$sh" "$h" --yes; rc1=$?
    ino1=$(ls -i "$h/$BINSUB/tln" | awk '{print $1}')
    : > "$W/g2-$n.log"; rm -f "$h/$BINSUB/setup.log" "$h/$BINSUB/version.log"
    run "$sh" "$h" --yes; rc2=$?
    ino2=$(ls -i "$h/$BINSUB/tln" | awk '{print $1}')
    if [ $rc1 = 0 ] && [ $rc2 = 0 ] && grep -q 'sha256sums.txt' "$W/g2-$n.log" && ! grep -q 'tln-x64musl' "$W/g2-$n.log" &&
        [ -f "$h/$BINSUB/setup.log" ] && grep -q '^setup --yes$' "$h/$BINSUB/setup.log" && [ "$ino1" = "$ino2" ] && [ -z "$(extras "$h")" ]; then
        ok "$sh: G2: same sha256: no binary fetch, sha256sums.txt fetched, same file (no mv), setup runs, no temp file"
    else bad "$sh: G2 same sha256 (rc $rc1 $rc2, inode $ino1 $ino2)"; cat "$W/g2-$n.log" "$h/out"; fi

    # R-IS5 (slice 294, Design Q699): when stderr is a terminal, the download of tln shows the progress bar of the downloader (`curl -#`): the curl of the binary has `-#` and is not silent
    # (no `-s`, `--silent`, or a short-flag group with `s`). With no terminal (CI), no `-#`. The fake curl logs its arguments and calls the real curl.
    mkdir -p "$W/barcurl-$n"; printf '#!/bin/sh\necho "$*" >> "%s"\nexec %s "$@"\n' "$W/bar-$n.log" "$(command -v curl)" > "$W/barcurl-$n/curl"; chmod +x "$W/barcurl-$n/curl"
    : > "$W/bar-$n.log"; save_xpath=$XPATH; XPATH="$W/barcurl-$n"; save_tenv=("${TENV[@]}"); TENV=(TALON_INTERACTIVE=1)
    hb="$W/h-$n-bar"; PIPE="" trun "$sh" "$hb" "$W/ans-none" --yes --no-modify-path; rc=$?
    mv "$W/bar-$n.log" "$W/bar-tty-$n.log"; : > "$W/bar-$n.log"
    hb2="$W/h-$n-nobar"; run "$sh" "$hb2" --yes; rc2=$?
    XPATH=$save_xpath; TENV=("${save_tenv[@]}")
    silent() { grep -E -- '(^| )(-s|--silent|-[A-Za-z]*s[A-Za-z]*)( |$)' >/dev/null; }
    binline=$(grep -- '/tln-x64musl\( \|$\)' "$W/bar-tty-$n.log" | head -1)
    binline2=$(grep -- '/tln-x64musl\( \|$\)' "$W/bar-$n.log" | head -1)
    if [ $rc = 0 ] && [ -n "$binline" ] && printf '%s\n' "$binline" | grep -q -- '\(^\| \)-#\( \|$\)' && ! printf '%s\n' "$binline" | silent &&
        [ $rc2 = 0 ] && [ -n "$binline2" ] && ! grep -q -- '\(^\| \)-#\( \|$\)' "$W/bar-$n.log"; then
        ok "$sh: R-IS5: curl -# for the tln download with a terminal, no -# without one"
    else bad "$sh: R-IS5 progress bar (rc $rc $rc2)"; cat "$W/bar-tty-$n.log" "$W/bar-$n.log" "$hb/out"; fi
    # A damaged file (other sha256) is fetched again and replaced.
    printf 'junk' >> "$h/$BINSUB/tln"
    : > "$W/g2-$n.log"; rm -f "$h/$BINSUB/setup.log"
    run "$sh" "$h" --yes; rc3=$?
    if [ $rc3 = 0 ] && grep -q 'latest/download/tln-x64musl' "$W/g2-$n.log" && grep -q 'sha256sums.txt' "$W/g2-$n.log" &&
        cmp -s "$h/$BINSUB/tln" "$W/rel/latest/download/tln-x64musl" && [ -f "$h/$BINSUB/setup.log" ] && [ -z "$(extras "$h")" ]; then
        ok "$sh: G2: a damaged installed file is fetched again and replaced, setup runs"
    else bad "$sh: G2 damaged file (rc $rc3)"; cat "$W/g2-$n.log" "$h/out"; fi
    # --version of another release is fetched (the sha256 of the installed file is not the one of that release).
    : > "$W/g2-$n.log"
    run "$sh" "$h" --yes --version 0.3.1; rc4=$?
    if [ $rc4 = 0 ] && grep -q 'download/v0.3.1/tln-x64musl' "$W/g2-$n.log" && grep -q 'download/v0.3.1/sha256sums.txt' "$W/g2-$n.log" &&
        [ "$("$h/$BINSUB/tln" --version)" = "tln 0.3.1" ]; then
        ok "$sh: G2: --version of another release is fetched and installed"
    else bad "$sh: G2 other version (rc $rc4)"; cat "$W/g2-$n.log" "$h/out"; fi
    # R-IS12: the download is skipped only when the sha256 is equal AND the installed tln works. Equal sha256 but not executable: fetched again, installed, works after.
    chmod -x "$h/$BINSUB/tln"
    : > "$W/g2-$n.log"; chmod -x "$h/$BINSUB/tln"; rm -f "$h/$BINSUB/setup.log"
    run "$sh" "$h" --yes; rc5=$?
    if [ $rc5 = 0 ] && grep -q 'latest/download/tln-x64musl' "$W/g2-$n.log" && [ -x "$h/$BINSUB/tln" ] &&
        [ "$("$h/$BINSUB/tln" --version)" = "tln 0.4.0" ] && [ -f "$h/$BINSUB/setup.log" ] && [ -z "$(extras "$h")" ]; then
        ok "$sh: G2: equal sha256 but not executable: fetched again, installed, works after"
    else bad "$sh: G2 equal sha256, not executable (rc $rc5)"; cat "$W/g2-$n.log" "$h/out"; fi
    # R-IS12 R-S3: equal sha256, executable, but --version fails (flag file $HOME/broken.flag): the download is tried. The fresh copy does not start either: exit not 0, old file kept, no temp file. With the flag gone, the next run skips the download.
    mkdir -p "$W/relflag-$n/latest/download"
    printf '#!/bin/sh\n[ "$1" = --version ] && { [ -e "$HOME/broken.flag" ] && exit 1; echo "tln 0.4.0"; exit 0; }\nexit 0\n' > "$W/relflag-$n/latest/download/tln-x64musl"
    (cd "$W/relflag-$n/latest/download" && sha256sum tln-x64musl > sha256sums.txt)
    h="$W/h-$n-g2f"; : > "$W/g2-$n.log"
    BASE="file://$W/relflag-$n" run "$sh" "$h" --yes; rcf1=$?
    touch "$h/broken.flag"; : > "$W/g2-$n.log"
    BASE="file://$W/relflag-$n" run "$sh" "$h" --yes; rcf2=$?
    keep=0; cmp -s "$h/$BINSUB/tln" "$W/relflag-$n/latest/download/tln-x64musl" && keep=1
    grep -q 'tln-x64musl' "$W/g2-$n.log" && tried=1 || tried=0
    rm -f "$h/broken.flag"; : > "$W/g2-$n.log"
    BASE="file://$W/relflag-$n" run "$sh" "$h" --yes; rcf3=$?
    if [ $rcf1 = 0 ] && [ $rcf2 != 0 ] && [ $tried = 1 ] && [ $keep = 1 ] && [ -z "$(extras "$h")" ] &&
        [ $rcf3 = 0 ] && ! grep -q 'tln-x64musl' "$W/g2-$n.log"; then
        ok "$sh: G2: equal sha256 but --version fails: download tried, old file kept, exit not 0; flag gone: download skipped"
    else bad "$sh: G2 equal sha256, does not start (rc $rcf1 $rcf2 $rcf3, tried $tried, kept $keep)"; fi
    XPATH=""

    # R-IS13 (G3): the note for a tln of another origin earlier on PATH. It is not printed for $BIN/tln or ~/.local/bin/tln. It does not change the exit code.
    note_re='^note: another tln is at '
    mkdir -p "$W/foreign-$n"; printf '#!/bin/sh\necho foreign\n' > "$W/foreign-$n/tln"; chmod +x "$W/foreign-$n/tln"
    h0="$W/h-$n-g3-none"; run "$sh" "$h0" --yes; rc0=$?
    h1="$W/h-$n-g3-foreign"; XPATH="$W/foreign-$n" run "$sh" "$h1" --yes; rc1=$?
    h2="$W/h-$n-g3-own"; oldhome "$h2" '#!/bin/sh
echo own
'; chmod +x "$h2/$BINSUB/tln"; XPATH="$h2/$BINSUB" run "$sh" "$h2" --yes; rc2=$?
    h3="$W/h-$n-g3-local"; mkdir -p "$h3/.local/bin"; printf '#!/bin/sh\necho own\n' > "$h3/.local/bin/tln"; chmod +x "$h3/.local/bin/tln"; XPATH="$h3/.local/bin" run "$sh" "$h3" --yes; rc3=$?
    XPATH=""
    if [ $rc1 = 0 ] && grep -q "^note: another tln is at $W/foreign-$n/tln; it may run before the new one\$" "$h1/out" && grep -q 'installed tln 0.4.0' "$h1/out"; then ok "$sh: G3: a foreign tln earlier on PATH gives the note with its path, the install goes on"
    else bad "$sh: G3 foreign tln (rc $rc1)"; cat "$h1/out"; fi
    if [ $rc0 = 0 ] && ! grep -q "$note_re" "$h0/out" && [ $rc2 = 0 ] && ! grep -q "$note_re" "$h2/out" && [ $rc3 = 0 ] && ! grep -q "$note_re" "$h3/out"; then ok "$sh: G3: no note when there is no tln, or the tln is \$BIN/tln or ~/.local/bin/tln"
    else bad "$sh: G3 no note (rc $rc0 $rc2 $rc3)"; cat "$h0/out" "$h2/out" "$h3/out"; fi
    # The note does not change the exit code: a failing install gives the same code with and without the foreign tln.
    h4="$W/h-$n-g3-f404"; XPATH="$W/foreign-$n" run "$sh" "$h4" --yes --version 9.9.9; rc4=$?
    h5="$W/h-$n-g3-n404"; run "$sh" "$h5" --yes --version 9.9.9; rc5=$?
    XPATH=""
    if [ $rc4 = 15 ] && [ $rc5 = 15 ]; then ok "$sh: G3: the note does not change the exit code (15 with and without a foreign tln)"
    else bad "$sh: G3 exit code (rc $rc4 $rc5)"; fi

    # R-IS6 R-IS5 R-S4 (slice 287, Design Q681, Q687): the read check `tln setup --check`. After the --version check of R-IS5 and before the rename, the script runs it on the new binary (the temp file).
    # calls <home> <file re>: the arguments of the calls on the files that match, one per line.
    calls() { grep "^$2|" "$1/calls.log" 2>/dev/null | cut -d '|' -f 2-; }
    tmp_re() { printf '%s' "$1/$BINSUB/[.]tln[.][A-Za-z0-9]*"; }
    # Readable data files (format 1): the install goes on as today. The temp file gets `--version`, then `setup --check`, nothing else. Then the rename, and `setup --yes` runs on <data>/bin/tln.
    h="$W/h-$n-is6-ok"; linkedhome "$h"; state "$h" none
    BASE="file://$W/rel-state" run "$sh" "$h" --version 0.3.1 --yes; rc=$?
    tmp_calls=$(calls "$h" "$(tmp_re "$h")" | tr '\n' ';'); setup_calls=$(calls "$h" "$h/$BINSUB/tln" | tr '\n' ';')
    if [ $rc = 0 ] && [ "$("$h/$BINSUB/tln" --version)" = "tln 0.3.1" ] && [ -z "$(extras "$h")" ] &&
        [ "$tmp_calls" = "--version;setup --check;" ] && [ "$setup_calls" = "setup --yes;" ]; then
        ok "$sh: R-IS6: readable data files: setup --check runs on the temp file after --version, then the rename and setup"
    else bad "$sh: R-IS6 readable data files (rc $rc, temp file calls [$tmp_calls], data bin calls [$setup_calls])"; cat "$h/out" "$h/calls.log" 2>/dev/null; fi

    # A data file with a newer format: the check exits 19. The script exits 19 (R-IS7), keeps the old tln (same inode, same content), the ~/.local/bin entries still are hard links to it, no temp file stays,
    # setup does not run. The stderr of the check comes through (it names the file), then the 2 lines of the script (TW24 proposal, Q687: still for the user's review).
    for f in tools.json share.json projects.json compat.db; do
        h="$W/h-$n-is6-$f"; linkedhome "$h"; state "$h" "$f"
        case "$f" in tools.json|share.json) path="$h/.local/share/talon/$f" ;; *) path="$h/.cache/roc/talon/$f" ;; esac
        old_ino=$(ino "$h/$BINSUB/tln"); old_sum=$(sha256sum "$h/$BINSUB/tln" | cut -d ' ' -f 1)
        BASE="file://$W/rel-state" run "$sh" "$h" --version 0.3.1 --yes; rc=$?
        l_tln=$(grep -nF "tln: error: $path: " "$h/out" | head -n 1 | cut -d : -f 1)
        l_one=$(grep -nF 'install.sh: error: tln 0.3.1 cannot read a data file that a newer tln wrote (the error above names it). The installed tln is kept.' "$h/out" | head -n 1 | cut -d : -f 1)
        l_two=$(grep -nF 'To use tln 0.3.1, move that file away to start fresh, then run install.sh again. Or install the newest release: install.sh with no --version.' "$h/out" | head -n 1 | cut -d : -f 1)
        if [ $rc = 19 ] && [ "$(ino "$h/$BINSUB/tln")" = "$old_ino" ] && [ "$(sha256sum "$h/$BINSUB/tln" | cut -d ' ' -f 1)" = "$old_sum" ] &&
            [ "$(ino "$h/.local/bin/tln")" = "$old_ino" ] && [ "$(ino "$h/.local/bin/roc")" = "$old_ino" ] && [ -z "$(extras "$h")" ] &&
            [ ! -e "$h/$BINSUB/setup.log" ] && [ -z "$(calls "$h" "$h/$BINSUB/tln")" ] && [ "$(calls "$h" "$(tmp_re "$h")" | tr '\n' ';')" = "--version;setup --check;" ] &&
            ! grep -q 'installed tln 0.3.1' "$h/out" &&
            [ -n "$l_tln" ] && [ -n "$l_one" ] && [ -n "$l_two" ] && [ "$l_tln" -lt "$l_one" ] && [ "$l_one" -lt "$l_two" ]; then
            ok "$sh: R-IS6: $f with a newer format: exit 19 before the rename, the old tln and its links stay, no setup, the check's stderr then the 2 lines of the script"
        else bad "$sh: R-IS6 newer $f (rc $rc, inode $old_ino -> $(ino "$h/$BINSUB/tln"), links $(ino "$h/.local/bin/tln") $(ino "$h/.local/bin/roc"), extras [$(extras "$h")], lines tln/1/2 [$l_tln/$l_one/$l_two])"; cat "$h/out"; fi
    done

    # Q687: only 19 stops the script. An older tln (0.0.2) answers `setup --check` with exit 2 (R-FL12 usage error), and a file it cannot read gives 18: the script goes on as today (rename, setup, exit 0).
    for pair in 0.0.2:2 0.3.2:18; do
        v=${pair%%:*} code=${pair##*:}
        h="$W/h-$n-is6-rc$code"; linkedhome "$h"; state "$h" none
        BASE="file://$W/rel-state" run "$sh" "$h" --version "$v" --yes; rc=$?
        tmp_calls=$(calls "$h" "$(tmp_re "$h")" | tr '\n' ';'); setup_calls=$(calls "$h" "$h/$BINSUB/tln" | tr '\n' ';')
        if [ $rc = 0 ] && [ "$("$h/$BINSUB/tln" --version)" = "tln $v" ] && [ -z "$(extras "$h")" ] &&
            [ "$tmp_calls" = "--version;setup --check;" ] && [ "$setup_calls" = "setup --yes;" ] && ! grep -q 'install.sh: error' "$h/out"; then
            ok "$sh: R-IS6: setup --check exits $code (tln $v): the script goes on, renames and runs setup, exit 0"
        else bad "$sh: R-IS6 check exit $code (rc $rc, temp file calls [$tmp_calls], data bin calls [$setup_calls])"; cat "$h/out"; fi
    done

    # R-IS12 + Q687: the path with the same sha256 (no download, no rename) runs no check: the second run calls only `--version` and `setup --yes` on <data>/bin/tln.
    h="$W/h-$n-is6-same"; state "$h" none
    BASE="file://$W/rel-state" run "$sh" "$h" --version 0.3.1 --yes; rc1=$?
    : > "$h/calls.log"
    BASE="file://$W/rel-state" run "$sh" "$h" --version 0.3.1 --yes; rc2=$?
    all_calls=$(cut -d '|' -f 2- "$h/calls.log" | tr '\n' ';')
    if [ $rc1 = 0 ] && [ $rc2 = 0 ] && grep -q 'download skipped' "$h/out" && [ "$all_calls" = "--version;setup --yes;" ]; then
        ok "$sh: R-IS6 R-IS12: same sha256: no setup --check, only --version and setup"
    else bad "$sh: R-IS6 R-IS12 same sha256 (rc $rc1 $rc2, calls [$all_calls])"; cat "$h/out"; fi

    # Unsupported platform: fake uname. busybox sh runs its own uname applet, so it skips this case.
    [ "$sh" = "busybox sh" ] && continue
    mkdir -p "$W/uname-$n"; printf '#!/bin/sh\n[ "$1" = -s ] && echo FreeBSD || echo x86_64\n' > "$W/uname-$n/uname"; chmod +x "$W/uname-$n/uname"
    h="$W/h-$n-os"; mkdir -p "$h"
    env -i PATH="$W/uname-$n:/usr/bin:/bin" HOME="$h" CI=true TALON_DOWNLOAD_BASE="$BASE" $sh "$HERE/install.sh" > "$h/out" 2>&1; rc=$?
    if [ $rc = 1 ] && grep -q 'no prebuilt tln for FreeBSD/x86_64' "$h/out" && grep -q 'x64musl, arm64musl, x64mac, arm64mac' "$h/out"; then ok "$sh: unsupported platform, the error lists the targets"
    else bad "$sh: unsupported platform (rc $rc)"; cat "$h/out"; fi

    # R-IS2 R-HF10: the target of each machine. Linux gets the musl build (any distribution), macOS the native one, and a shell under Rosetta on Apple silicon (x86_64 with sysctl.proc_translated 1) gets arm64. 5 targets, no arm64win (install.ps1 has the same rule).
    mkdir -p "$W/ut-$n"
    printf '#!/bin/sh\ncase "$1" in -s) echo "$FAKE_OS" ;; -m) echo "$FAKE_ARCH" ;; esac\n' > "$W/ut-$n/uname"
    printf '#!/bin/sh\necho "${FAKE_TRANS:-0}"\n' > "$W/ut-$n/sysctl"
    chmod +x "$W/ut-$n/uname" "$W/ut-$n/sysctl"
    bad_rows=""
    for row in "Linux x86_64 0 x64musl" "Linux amd64 0 x64musl" "Linux aarch64 0 arm64musl" "Linux arm64 0 arm64musl" "Darwin x86_64 0 x64mac" "Darwin x86_64 1 arm64mac" "Darwin arm64 0 arm64mac"; do
        set -- $row
        h="$W/h-$n-t-$1-$2-$3"
        XPATH="$W/ut-$n"; XENV=(FAKE_OS="$1" FAKE_ARCH="$2" FAKE_TRANS="$3")
        run "$sh" "$h" --yes --no-modify-path
        [ "$(cat "$h/$BINSUB/asset.log" 2>/dev/null)" = "$4" ] || bad_rows="$bad_rows [$row got $(cat "$h/$BINSUB/asset.log" 2>/dev/null)]"
    done
    XPATH="" XENV=()
    if [ -z "$bad_rows" ]; then ok "$sh: target of Linux x86_64 and arm64, macOS x86_64 and arm64, Rosetta"
    else bad "$sh: targets$bad_rows"; fi
done

if [ -n "${PWSH:-}" ]; then
    # On Linux and macOS, files that pwsh downloads are not executable (mode 0644), so the fake tln.exe (a shell script) cannot start.
    # A background loop that runs chmod would be a race: install.ps1 downloads, hashes and starts the file within a few ms.
    # So pwsh runs a -Command string. It defines a global function Invoke-WebRequest, which wins over the cmdlet.
    # The function calls the real cmdlet and then makes the -OutFile file executable, before install.ps1 can use it.
    # The test arguments are plain words (no spaces, no quotes), so they go into the string as they are.
    # `exit N` of install.ps1 sets $LASTEXITCODE, and the last statement makes it the exit code of pwsh.
    prun() { # prun <home> [args...]
        local home=$1; shift
        mkdir -p "$home/local"
        local cmd='function global:Invoke-WebRequest { Microsoft.PowerShell.Utility\Invoke-WebRequest @args; $o = $null; for ($i = 0; $i -lt $args.Count - 1; $i++) { if ($args[$i] -eq "-OutFile") { $o = $args[$i + 1] } }; if ($o -and -not $IsWindows) { chmod +x $o } }; & "'"$HERE"'/install.ps1" '"$*"'; exit $LASTEXITCODE'
        env -i PATH="${XPATH:+$XPATH:}/usr/bin:/bin" HOME="$home" CI=true LOCALAPPDATA="$home/local" PROCESSOR_ARCHITECTURE="${PROC_ARCH:-AMD64}" \
            TALON_DOWNLOAD_BASE="$PBASE" "$PWSH" -NoProfile -Command "$cmd" > "$home/out" 2>&1
    }
    # pwsh 7 does not read file:// URLs, so serve the fake releases over http on localhost
    port=$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
    python3 -I -m http.server "$port" --bind 127.0.0.1 --directory "$W" > /dev/null 2>&1 &
    srv=$!
    trap 'kill $srv 2>/dev/null; rm -rf "$W"' EXIT
    for _ in $(seq 50); do curl -fs "http://127.0.0.1:$port/" > /dev/null && break; sleep 0.1; done
    PBASE="http://127.0.0.1:$port/rel"
    h="$W/p-latest"
    if prun "$h" -NoModifyPath && grep -q 'installed tln 0.4.0' "$h/out" &&
        grep -q '^setup --no-modify-path$' "$h/local/talon/bin/setup.log"; then
        ok "pwsh: latest release, setup gets the flags"
    else bad "pwsh: latest release"; cat "$h/out"; fi

    h="$W/p-ver"
    if prun "$h" -Version v0.3.1 -Yes && grep -q 'installed tln 0.3.1' "$h/out" &&
        grep -q '^setup --yes$' "$h/local/talon/bin/setup.log"; then
        ok "pwsh: -Version v0.3.1 -Yes, replaces an existing tln.exe"
    else bad "pwsh: -Version"; cat "$h/out"; fi

    h="$W/p-sum"; mkdir -p "$h/local/talon/bin"; echo old > "$h/local/talon/bin/tln.exe"
    cp -r "$W/rel" "$W/rel-bad-p"; echo tampered >> "$W/rel-bad-p/latest/download/tln-x64win.exe"
    PBASE="http://127.0.0.1:$port/rel-bad-p" prun "$h"; rc=$?
    if [ $rc = 16 ] && grep -q 'sha256 mismatch' "$h/out" && [ "$(cat "$h/local/talon/bin/tln.exe")" = old ] &&
        [ -z "$(ls -A "$h/local/talon/bin" | grep -v '^tln.exe$')" ]; then
        ok "pwsh: sha256 mismatch, exit 16, old tln.exe kept, no temp files"
    else bad "pwsh: sha256 mismatch (rc $rc)"; cat "$h/out"; fi

    h="$W/p-404"
    prun "$h" -Version 9.9.9; rc=$?
    if [ $rc = 15 ]; then ok "pwsh: missing release, exit 15"; else bad "pwsh: missing release (rc $rc)"; cat "$h/out"; fi

    # R-IS2: Windows on ARM64 gets the x64 build
    h="$W/p-arm64"
    if PROC_ARCH=ARM64 prun "$h" && grep -q 'installs the newest Talon release (tln-x64win.exe)' "$h/out" &&
        grep -q 'runs by emulation' "$h/out" && grep -q 'installed tln 0.4.0' "$h/out"; then
        ok "pwsh: ARM64 installs the x64 build"
    else bad "pwsh: ARM64 fallback"; cat "$h/out"; fi

    # R-IS3 R-S1 R-IS7 (slice 052, not run on a machine with no pwsh): the attestation as in install.sh. A good one: `attestation ok`. A bad one: exit 16, the old tln.exe stays, no temp file.
    # A sha256sums.txt with no line for the asset: exit 16.
    mkgh "$W/pgh-ok" ok ok; mkgh "$W/pgh-bad" ok fail
    h="$W/p-att-ok"; XPATH="$W/pgh-ok" prun "$h" -Yes; rc=$?
    h2="$W/p-att-bad"; mkdir -p "$h2/local/talon/bin"; echo old > "$h2/local/talon/bin/tln.exe"; XPATH="$W/pgh-bad" prun "$h2" -Yes; rc2=$?
    if [ $rc = 0 ] && grep -q 'attestation ok' "$h/out" && grep -q '^attestation verify .* --repo roc-talon/talon$' "$W/pgh-ok/gh.log" &&
        [ $rc2 = 16 ] && grep -q 'attestation check failed' "$h2/out" && [ "$(cat "$h2/local/talon/bin/tln.exe")" = old ] &&
        [ -z "$(ls -A "$h2/local/talon/bin" | grep -v -e '^tln.exe$' -e '[.]log$')" ]; then
        ok "pwsh: attestation checked with gh, a failed check is exit 16 and keeps the old tln.exe"
    else bad "pwsh: attestation (rc $rc $rc2)"; cat "$h/out" "$h2/out"; fi
    # R-IS3 R-S1 (slice 297, not run on a machine with no pwsh): a gh before 2.49 is probed with `--help`: the note, no verify of the file, exit 0.
    mkgh "$W/pgh-old" ok ok old
    h3="$W/p-att-old"; XPATH="$W/pgh-old" prun "$h3" -Yes; rc3=$?
    if [ $rc3 = 0 ] && grep -q 'note: attestation not checked (needs gh 2.49.0 or later, logged in)' "$h3/out" && ! grep -q 'attestation ok' "$h3/out" &&
        [ "$(grep -c '^attestation verify --repo roc-talon/talon --help$' "$W/pgh-old/gh.log")" = 1 ] && ! grep -q '^attestation verify /' "$W/pgh-old/gh.log" && [ -f "$h3/local/talon/bin/tln.exe" ]; then
        ok "pwsh: a gh before 2.49 is probed with --help, the note says so, the verify is not called"
    else bad "pwsh: old gh (rc $rc3)"; cat "$h3/out"; cat "$W/pgh-old/gh.log"; fi
    XPATH=""
    cp -r "$W/rel" "$W/rel-noline-p"; grep -v ' tln-x64win.exe$' "$W/rel/latest/download/sha256sums.txt" > "$W/rel-noline-p/latest/download/sha256sums.txt"
    h="$W/p-noline"; PBASE="http://127.0.0.1:$port/rel-noline-p" prun "$h"; rc=$?
    if [ $rc = 16 ] && grep -q 'sha256sums.txt has no line for tln-x64win.exe' "$h/out"; then ok "pwsh: no sha256 line for the asset, exit 16"
    else bad "pwsh: no sha256 line (rc $rc)"; cat "$h/out"; fi

    h="$W/p-arch"; mkdir -p "$h"
    env -i PATH="/usr/bin:/bin" HOME="$h" CI=true LOCALAPPDATA="$h" PROCESSOR_ARCHITECTURE=x86 \
        TALON_DOWNLOAD_BASE="$PBASE" "$PWSH" -NoProfile -File "$HERE/install.ps1" > "$h/out" 2>&1; rc=$?
    if [ $rc = 1 ] && grep -q 'no prebuilt tln for Windows on x86' "$h/out"; then ok "pwsh: unsupported arch"
    else bad "pwsh: unsupported arch (rc $rc)"; cat "$h/out"; fi
fi

echo "$pass passed, $fail failed"
[ $fail = 0 ]
