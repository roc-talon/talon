#!/bin/bash
# Checks gap-M10.roc.txt: green on the unchanged copy, red on mutant M10. Copy under .tmp/mut-281a-gap (deleted at the end).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd); M=$ROOT/.tmp/mut-281a-gap
. $ROOT/scripts/env.sh; export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
cat $ROOT/research/slice-281a-revert/gap-M10.roc.txt >> $M/tests/unit/FullnameTest.roc
{ echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }'; echo; echo 'import FullnameTest'; echo; echo 'main! = |_args| Ok({})'; } > $M/tests/unit/mut-gap.roc
t() { cap "$ROC" test $M/tests/unit/mut-gap.roc --no-cache 2>&1 | grep -E 'tests passed|[0-9]+ (passed|failed)|compiler errors|Compilation failed' | tr -s ' ' | tr '\n' ';'; echo; }
echo "unchanged: $(t)"
python3 -I -c '
import sys
p=sys.argv[1]; s=open(p).read()
o="_ => Ranges.admits({ ranges: [], version: r.version })"
assert s.count(o)==1
open(p,"w").write(s.replace(o,"_ => Bool.True"))' $M/cli/lib/FullName.roc
echo "M10: $(t)"
