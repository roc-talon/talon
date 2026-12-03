#!/bin/bash
# Slice 269d2b GAP check (BAKE=1 bakes the expected files of the gap cases on the unchanged copy first; read them). Based on mutate.sh (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269d2b. The real tree is never written.
# Usage: mutate.sh [names...]  (no name: all; `base` always first; `gap` runs the gap cases). One mutant at a time.
# Every roc run is capped (16G, no swap, 600 s) and holds heavy4.lock. TMPDIR=.tmp/tmp-mut2b. Only the relevant L2 cases run (no L0: no mutant touches a pure function).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269d2b
R=$ROOT/research/slice-269d2b-revert
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp-mut2b; mkdir -p $TMPDIR
export JOBS=${JOBS:-4} TEST_TIMEOUT=${TEST_TIMEOUT:-300}
trap '[ -n "${KEEP:-}" ] || rm -rf "${M:?}"' EXIT
cap() { [ -e $ROOT/.tmp/heavy4.lock ] || touch $ROOT/.tmp/heavy4.lock; flock $ROOT/.tmp/heavy4.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout ${CAP_T:-600} env TMPDIR=$TMPDIR "$@"; }
rm -rf "${M:?}" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
WANT=" $* "
want() { [ "$WANT" = "  " ] || case "$WANT" in *" $1 "*) return 0;; *) return 1;; esac; }
rep() { O1="$2" N1="$3" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
o,n=os.environ["O1"],os.environ["N1"]
if s.count(o)!=1: sys.exit(1)
open(p,"w").write(s.replace(o,n))' "$1"; }
CASES_REL="tool/rd38 tool/rd39 probe/rd40 probe/rd41 probe/rd42 probe/rd43 probe/ps14 probe/pc2-range probe/pc3-exclude probe/pc4-range-facts probe/pd1-downloads probe/rc24 probe/rc25 tool/tr1-rebuild tool/tr2-selected tool/ti3 tool/tu1"
l2() { # tag [cases]
  tag=$1; cs=${2:-$CASES_REL}
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror|ERROR' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; : > $M/l2-$tag.fails; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh $cs > $M/l2-$tag.run.log 2>&1)
  grep -E '^FAIL' $M/l2-$tag.run.log | sed 's/^FAIL //' | sort > $M/l2-$tag.fails
  echo "$(grep -E '^commands:' $M/l2-$tag.run.log | tail -1)"
  rm -f $M/l2-$tag
}

TUF=cli/lib/ToolUpdateFlow.roc
gap() { # tag: build the app on the current copy, run the gap cases
  rm -rf "${M:?}/gapcases" && mkdir -p $M/gapcases && cp -a $R/gap/cases/tool $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  if [ -n "${BAKE:-}" ] && [ "$1" = base ]; then (cd $M && UPDATE=1 CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-bake.log 2>&1); cp -a $M/gapcases/tool/. $R/gap/cases/tool/; fi
  (cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' ')
  rm -f $M/l2-$1
}
echo "gap on unchanged copy: $(gap base)"
cp $M/$TUF $M/$TUF.orig
rep $M/$TUF 'for id in ids {
				_ = RocInstall.fetch_optional!(fx, { id, env: base.env, offline: args.offline, registry: $read })?
				$read = Later(Err(Unset))' 'for id in ids {
				_ = RocInstall.fetch_optional!(fx, { id, env: base.env, offline: args.offline, registry: $read })?
				$read = First(Err(Unset))' || echo "N3 DID NOT APPLY"
echo "gap on N3: $(gap n3)"
mv $M/$TUF.orig $M/$TUF; cp $M/$TUF $M/$TUF.orig
rep $M/$TUF 'registry: $read })?)
		$read = Later(Err(Unset))' 'registry: $read })?)
		$read = First(Err(Unset))' || echo "N4 DID NOT APPLY"
echo "gap on N4: $(gap n4)"
mv $M/$TUF.orig $M/$TUF
