#!/usr/bin/env bash
# RQ17 (slice 269b, B12): which build-cache dirs a real roc writes. Read only against the network: the basic-cli package is copied from the
# cache of research/roc-0.1.0 (.tmp/roc-0.1.0/home/cache/roc/packages), so no download is made.
# Usage (repo root, in a capped scope): research/slice-269b/rq17_measure.sh <label> <roc binary>
# Output: .tmp/slice-269b/rq17/<label>/report.txt (the tree of the cache dirs after each step).
set -u
label=$1 bin=$2
B=$PWD/.tmp/slice-269b/rq17/$label
rm -rf "$B"
mkdir -p "$B"/{cache,config,data,state,xdg,tmp,app}
H=$B
# Talon sets ROC_CACHE_DIR only when the user sets it. Run 1: no ROC_CACHE_DIR (the XDG cache). Run 2: ROC_CACHE_DIR set.
run() { env -i PATH=/usr/bin:/bin HOME="$H" XDG_CACHE_HOME="$H/cache" XDG_CONFIG_HOME="$H/config" XDG_DATA_HOME="$H/data" \
    XDG_STATE_HOME="$H/state" XDG_RUNTIME_DIR="$H/xdg" TMPDIR="$H/tmp" "$@"; }
tree_of() { (cd "$1" && find . -maxdepth 3 | LC_ALL=C sort); }
mkdir -p "$H/cache/roc/packages"
cp -a "$PWD/.tmp/roc-0.1.0/home/cache/roc/packages/." "$H/cache/roc/packages/"
: > "$H/app/empty.roc"
cp research/roc-0.1.0/apps/basic_cli_hello.roc "$H/app/hello.roc"
{
    echo "== version"; run "$bin" version
    echo "== tree before (XDG_CACHE_HOME=$H/cache, no ROC_CACHE_DIR)"; tree_of "$H/cache"
    echo "== roc check empty.roc (Talon R-GC10 learn step)"; (cd "$H/app" && run "$bin" check empty.roc; echo "exit $?")
    echo "== tree after check empty"; tree_of "$H/cache"
    echo "== roc check hello.roc"; (cd "$H/app" && run "$bin" check hello.roc; echo "exit $?")
    echo "== roc build --opt=dev hello.roc"; (cd "$H/app" && run "$bin" build --opt=dev hello.roc; echo "exit $?")
    echo "== tree after build"; tree_of "$H/cache"
    echo "== other dirs (data, state, config, tmp)"; for d in data state config tmp; do tree_of "$H/$d" | sed "s#^#$d #"; done
    mkdir -p "$H/rcd"
    echo "== ROC_CACHE_DIR=$H/rcd: roc check empty.roc"; (cd "$H/app" && run env ROC_CACHE_DIR="$H/rcd" "$bin" check empty.roc; echo "exit $?")
    echo "== tree of ROC_CACHE_DIR"; tree_of "$H/rcd"
} > "$B/report.txt" 2>&1
cat "$B/report.txt"
