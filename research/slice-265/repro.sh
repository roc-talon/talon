#!/usr/bin/env bash
# Slice 264b repro: tln add on a fresh isolated home, no roc and no token. Read-only use of the live registry and GitHub.
# usage: research/slice-265/repro.sh <run-name>      (needs .tmp/smoke-0.0.2/bin/tln, a debug build of HEAD a855e4c1)
# Steps: init (retry once: the 30 s baseline hang on a cold cache), then add with strace.
set -u
. "$(dirname "$0")/env.sh" "$1"
cap() { flock "$R/.tmp/heavy.lock" systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }
mkdir -p "$B/work/hello" && cd "$B/work/hello" || exit 1
export TALON_AUTO_INSTALL=yes
PATH=$PATH2 cap tln init </dev/null >init1.txt 2>&1; echo "init 1 exit $?"; cat init1.txt
if grep -q "baseline check hangs" init1.txt; then PATH=$PATH2 cap tln init </dev/null >init2.txt 2>&1; echo "init 2 exit $?"; cat init2.txt; fi
# Evidence A: Talon never lists packages/ before the probe, never runs curl or unbundle (HTTP of the registry is in the process).
PATH=$PATH2 cap strace -f -s 200 -o "$B/strace.txt" -e trace=file,getdents64,execve tln add lukewilliamboswell/roc-parser </dev/null >add.txt 2>&1
echo "add exit $?"; cat add.txt
echo "--- execve of curl/wget/unbundle (expect none):"; grep -E 'execve.*(curl|wget|unbundle)' "$B/strace.txt" | grep -v ENOENT | cut -c1-160
echo "--- chdir of the probe (ENOENT):"; grep 'chdir.*ENOENT' "$B/strace.txt" | cut -c1-220
echo "--- the main process opens packages/ only AFTER the probe (settle!):"; grep -n 'open.*roc/packages", O_RDONLY.*O_DIRECTORY' "$B/strace.txt" | cut -c1-120
echo "--- packages/:"; ls "$XDG_CACHE_HOME/roc/packages"
