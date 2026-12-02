#!/bin/bash
# Checks the L2 gap case gap-M7-seen-gone: green on the unchanged copy, red on mutant M7. Copy under .tmp/mut-269b-gap (deleted at the end).
# GEN=1: first write the expected files of the case with UPDATE=1 on the unchanged copy and save them in the case dir (read them before you use them: TW21).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd); M=$ROOT/.tmp/mut-269b-gap; D=$ROOT/research/slice-269b-revert
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
C=$M/tests/commands/cases/roc/gap-m7-seen-gone
mkdir -p $C && cp -a $D/gap-M7-seen-gone/. $C/
build() { cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2 > $M/build.log 2>&1 || tail -5 $M/build.log; }
runc() { (cd $M && L2BIN=$M/l2 cap tests/commands/run.sh roc/gap-m7-seen-gone 2>&1 | grep -E '^(FAIL|commands:)' | tr '\n' ' '); echo; }
build
if [ -n "${GEN:-}" ]; then
  (cd $M && UPDATE=1 L2BIN=$M/l2 cap tests/commands/run.sh roc/gap-m7-seen-gone > /dev/null 2>&1)
  rm -rf $D/gap-M7-seen-gone/expect; cp -a $C/expect $D/gap-M7-seen-gone/expect
fi
echo "unchanged: $(runc)"
python3 -I -c '
import sys
p,o,n=sys.argv[1:4]; s=open(p).read()
assert s.count(o)==1
open(p,"w").write(s.replace(o,n))' $M/cli/lib/RocInstall.roc 'if run.registry and from_registry {' 'if run.registry and from_registry and Bool.False {'
build
echo "M7: $(runc)"
