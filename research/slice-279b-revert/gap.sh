#!/bin/bash
# Checks gap-M5.roc.txt (IndexTest) and gap-M12.roc.txt (ClosureTest): green on the unchanged copy, red on the mutant. Copy under .tmp/mut-279b-gap (deleted at the end).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd); M=$ROOT/.tmp/mut-279b-gap; D=$ROOT/research/slice-279b-revert
. $ROOT/scripts/env.sh; export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
cat $D/gap-M5.roc.txt >> $M/tests/unit/IndexTest.roc
cat $D/gap-M12.roc.txt >> $M/tests/unit/ClosureTest.roc
{ echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }'; echo; echo 'import IndexTest'; echo 'import ClosureTest'; echo; echo 'main! = |_args| Ok({})'; } > $M/tests/unit/mut-gap.roc
t() { cap "$ROC" test $M/tests/unit/mut-gap.roc --no-cache 2>&1 | grep -E 'tests passed|[0-9]+ (passed|failed)|compiler errors|Compilation failed' | tr -s ' ' | tr '\n' ';'; echo; }
mut() { python3 -I -c '
import sys
p,o,n=sys.argv[1:4]; s=open(p).read()
assert s.count(o)==1
open(p,"w").write(s.replace(o,n))' "$@"; }
echo "unchanged: $(t)"
mut $M/cli/lib/Index.roc '"!$&'"'"'()*+,;=:@".to_utf8()' '"!$&'"'"'()*+,;=:@%".to_utf8()'
echo "M5: $(t)"
mut $M/cli/lib/Index.roc '"!$&'"'"'()*+,;=:@%".to_utf8()' '"!$&'"'"'()*+,;=:@".to_utf8()'
mut $M/cli/lib/Closure.roc '"https://talon.path/x${code}/1.0.0/x${code}x.tar.zst"' '"https://talon.path/x${code}/1.0.0/x${code}.tar.zst"'
echo "M12: $(t)"
