#!/bin/bash
# Slice 277a mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-277a. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the L2 cases that cover it.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-277a
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
# takes the first free heavy slot (heavy, heavy2, heavy3); flock exits 200 when all are busy
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
WANT=" $* "
want() { [ "$WANT" = "  " ] || case "$WANT" in *" $1 "*) return 0;; *) return 1;; esac; }
rep() { # file old new (old must occur exactly once)
  O1="$2" N1="$3" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
o,n=os.environ["O1"],os.environ["N1"]
if s.count(o)!=1: sys.exit(1)
open(p,"w").write(s.replace(o,n))' "$1"
}
unit() {
  tag=$1; shift
  [ $# -eq 0 ] && { echo "PASS (no L0 module)"; return; }
  f=$M/tests/unit/mut-$tag.roc
  { echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc", resolve: "../../packages/resolve/main.roc" }'; echo; for m in "$@"; do echo "import $m"; done; echo; echo 'main! = |_args| Ok({})'; } > $f
  cap "$ROC" test $f --no-cache > $M/unit-$tag.log 2>&1; rc=$?
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag.log | tr -s ' ' | tr '\n' ';' | cut -c1-300) $(if ! grep -q "tests\? passed\|[0-9] failed" $M/unit-$tag.log; then tail -12 $M/unit-$tag.log | tr -s " \n" " " | cut -c1-500; fi)"; fi
  rm -f $f
}
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}
SF="roc/sf1 roc/sf2 roc/sf3 roc/sf4 roc/sf5 roc/sf6 proxy/sf7 proxy/sf8"
WIDE="roc/ proxy/"
UALL="SafeTwinTest PinTest NightliesTest ChannelreleaseTest ToolchainTest CompilerTest ManageTest"
if want base; then
  echo "base L0: $(unit base $UALL)"
  echo "base L2 (sf): $(l2 base $SF)"
  echo "base L2 (roc/ proxy/): $(l2 basew $WIDE)"
fi
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; um=$5; lf=$6
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $um)
  if [ "$r" != "PASS" ] && [ "$r" != "PASS (no L0 module)" ]; then echo "$n: killed by L0 [$um]: $r"; mv $f.orig $f; return; fi
  if [ -z "$lf" ]; then echo "$n: L0 [$um] PASS; no L2 filter"; mv $f.orig $f; return; fi
  r2=$(l2 $n $lf); echo "$n: L0 [$um] PASS; L2 [$lf]: $r2"
  mv $f.orig $f
}
PO=cli/lib/PinOrder.roc; PN=cli/lib/Pin.roc; NI=cli/lib/Nightlies.roc; TC=cli/lib/Toolchain.roc; RI=cli/lib/RocInstall.roc; RM=cli/lib/RocManage.roc; MU=cli/lib/ManageUse.roc; CO=cli/lib/Compiler.roc
# M1 PinOrder.same_id: 2 twins in the 2 tag forms are not one id
run M1 $PO '(Ok(x), Ok(y)) => same_id(x, y)' '(Ok(_), Ok(_)) => Bool.False' "SafeTwinTest PinTest" "$WIDE"
# M2 PinOrder.order_of: the times of the twin rows are not read as times of the plain ids (twin ids stay in `times`)
run M2 $PO 'nightly_order(x, y, times.keep_oks(|row| plain_of(row.id).map_ok(|id| { id, published_at: row.published_at })))' 'nightly_order(x, y, times)' "SafeTwinTest PinTest" "$WIDE"
# M3 Pin.admits Any: `*` admits a twin
run M3 $PN ' and Pin.plain_of(facts.id).is_err() and !PinOrder.is_prerelease' ' and !PinOrder.is_prerelease' "SafeTwinTest PinTest" "$WIDE"
# M4 Nightlies.read_asset: a plain id takes also a `-safe` asset (a twin still takes only `-safe`)
run M4 $NI 'and safe_name == twin and' 'and (safe_name or !twin) and' "SafeTwinTest NightliesTest ChannelreleaseTest" "$WIDE"
# M5 Nightlies.by_name: a prefix matches a twin too
run M5 $NI 'named.keep_if(|id| PinOrder.plain_of(id).is_err() and prefix_of(text, id))' 'named.keep_if(|id| prefix_of(text, id))' "SafeTwinTest NightliesTest" "$WIDE"
# M6 Toolchain.domain: a twin is in `auto`
run M6 $TC 'chosen = |id| PinOrder.plain_of(id).is_err() and !PinOrder.is_prerelease(id)' 'chosen = |id| !PinOrder.is_prerelease(id)' "SafeTwinTest ToolchainTest NightliesTest" "$WIDE"
# M7 RocInstall.install!: a twin install sets the default
run M7 $RI '_ if Pin.plain_of(ctx.id).is_ok() => Kept' '_ if Bool.False => Kept' "" "$SF"
# M8 RocManage.default_flow!: `default X-safe` is not refused
run M8 $RM 'Pin.twin_refusal(text, Default)?' '{}' "" "$SF"
# M9 ManageUse.read_use: `use X-safe` is not refused
run M9 $MU 'Pin.twin_refusal(one, Use).map_ok(|_| one)' 'Ok(one)' "SafeTwinTest ManageTest" "$SF"
# M10 Compiler.toolchain_of: ROC_TOOLCHAIN does not accept a twin name
run M10 $CO 'if Pin.is_name(text) or is_named_build(text) or Channel.user_parts(text).is_ok() {' 'if Pin.is_id(text) or is_named_build(text) or Channel.user_parts(text).is_ok() {' "SafeTwinTest CompilerTest" "$SF"
