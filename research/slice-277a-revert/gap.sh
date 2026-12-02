#!/bin/bash
# Gap tests of the survivors of the slice 277a mutation check. Built in a COPY (.tmp/mut-277a-gap, deleted at the end).
# L0 gap: research/slice-277a-revert/gap/GapTwinTest.roc is put into tests/unit of the copy, run on the unchanged copy (must pass), then on each mutant (must fail).
# L2 gap: none needed.
# Usage: gap.sh [mutant names...] (no name: all of GAPS)
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd); M=$ROOT/.tmp/mut-277a-gap
. $ROOT/scripts/env.sh; export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
G=$ROOT/research/slice-277a-revert/gap
cp $G/GapTwinTest.roc $M/tests/unit/GapTwinTest.roc
# (no L2 gap case is needed for M2 and M3; a dir gap/<area>__<case>/ would go to tests/commands/cases/<area>/<case>)
L2CASES=""
for d in $G/*__*/; do [ -d "$d" ] || continue; b=$(basename $d); a=${b%%__*}; c=${b#*__}; mkdir -p $M/tests/commands/cases/$a; cp -a $d $M/tests/commands/cases/$a/$c; L2CASES="$L2CASES $a/$c"; done
rep() { O1="$2" N1="$3" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
o,n=os.environ["O1"],os.environ["N1"]
if s.count(o)!=1: sys.exit(1)
open(p,"w").write(s.replace(o,n))' "$1"; }
l0() { f=$M/tests/unit/mut-gap.roc; printf 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc", resolve: "../../packages/resolve/main.roc" }\n\nimport GapTwinTest\n\nmain! = |_args| Ok({})\n' > $f
  cap "$ROC" test $f --no-cache > $M/gap-l0.log 2>&1; rc=$?; echo "L0 exit $rc: $(grep -E '[0-9]+ (passed|failed)' $M/gap-l0.log | tr -s ' ' | tr '\n' ';')"; rm -f $f; }
l2() { [ -z "$L2CASES" ] && { echo "L2 none"; return; }
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-gap > $M/l2-gap.build.log 2>&1
  [ -x $M/l2-gap ] || { echo "L2 BUILD FAILED $(tail -3 $M/l2-gap.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-gap cap tests/commands/run.sh $L2CASES 2>&1); echo "L2: $(echo "$out" | grep -E '^(FAIL|commands:)' | tr '\n' ' ')"; rm -f $M/l2-gap; }
PO=cli/lib/PinOrder.roc; PN=cli/lib/Pin.roc; NI=cli/lib/Nightlies.roc; TC=cli/lib/Toolchain.roc; RI=cli/lib/RocInstall.roc; RM=cli/lib/RocManage.roc; MU=cli/lib/ManageUse.roc; CO=cli/lib/Compiler.roc
mutant() { # name file old new
  [ -z "${ONLY:-}" ] || case " $ONLY " in *" $1 "*) ;; *) return;; esac
  f=$M/$2; cp $f $f.orig
  if ! rep $f "$3" "$4"; then echo "$1: DID NOT APPLY"; mv $f.orig $f; return; fi
  echo "== mutant $1"; echo "L0 $(l0)"; echo "$(l2)"; mv $f.orig $f; }
ONLY="$*"
if [ -z "$ONLY" ] || [ "$ONLY" = "base" ]; then echo "== unchanged copy"; echo "$(l0)"; echo "$(l2)"; fi
[ "$ONLY" = "base" ] && exit 0
# M2 and M3 as in mutate.sh
mutant M2 $PO 'nightly_order(x, y, times.keep_oks(|row| plain_of(row.id).map_ok(|id| { id, published_at: row.published_at })))' 'nightly_order(x, y, times)'
mutant M3 $PN ' and Pin.plain_of(facts.id).is_err() and !PinOrder.is_prerelease' ' and !PinOrder.is_prerelease'
