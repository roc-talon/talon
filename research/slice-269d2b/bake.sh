#!/usr/bin/env bash
# Slice 269d2b (test agent): bake the expect/ files of the new L2 cases with the PROTOTYPE of the intended code (research/slice-269d2b/proto.patch applied to a copy of cli/, in .tmp/wt-269d2b).
# Setup of the worktree (once): mkdir -p .tmp/wt-269d2b/.work; for d in cli bot packages scripts tests; do rsync -a $d .tmp/wt-269d2b/; done; ln -sfn $PWD/.work/cache .tmp/wt-269d2b/.work/cache; ln -sfn $PWD/cloudflare-workers .tmp/wt-269d2b/cloudflare-workers; then `patch -p1 -d .tmp/wt-269d2b < research/slice-269d2b/proto.patch`.
# Usage (repo root): research/slice-269d2b/bake.sh <case dir under tests/commands/cases> ...   e.g. tool/rd38-tool-compiler-logged
# The worktree is a copy (cli, bot, packages, scripts, tests) of the working tree with the prototype applied. The result is copied back to the case dirs and cleaned of machine paths. Read each file after (TW21).
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WT=${WT:-$ROOT/.tmp/wt-269d2b}
export TMPDIR=${TMPDIR:-$WT/.tmp/tmp} WORK=$WT/.work
export ROC=${ROC:-$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc}
mkdir -p "$TMPDIR"
for c in "$@"; do
    rm -rf "${WT:?}/tests/commands/cases/$c"
    mkdir -p "$WT/tests/commands/cases/$(dirname "$c")"
    cp -a "$ROOT/tests/commands/cases/$c" "$WT/tests/commands/cases/$c"
done
cd "$WT"
UPDATE=1 flock "$ROOT/.tmp/heavy3.lock" systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 tests/commands/run.sh "$@"
for c in "$@"; do
    mkdir -p "$ROOT/tests/commands/cases/$c/expect"
    cp -a "$WT/tests/commands/cases/$c/expect/." "$ROOT/tests/commands/cases/$c/expect/"
    "$ROOT/research/slice-269d1/clean.sh" "$ROOT/tests/commands/cases/$c"
done
