#!/bin/bash
# Slice 269d3 mutation check. Mutants are made in a COPY of the tree under .tmp/mut-269d3 (deleted at the end). The real tree is never written.
# Usage: mutate.sh [names...] (no name: all; base always first unless SKIP_BASE=1). One mutant at a time.
# Every roc run: flock heavy4.lock, systemd-run scope MemoryMax=16G MemorySwapMax=0, timeout CAP_T (600). TMPDIR=.tmp/tmp-mut3.
# Order for a mutant: L0 drivers l0-5 l0-6 l0-7 l0-8 (a failing line that base does not fail = kill); then one L2 build + the filtered cases.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269d3
R=$ROOT/research/slice-269d3-revert
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp-mut3; mkdir -p $TMPDIR
export JOBS=${JOBS:-4} TEST_TIMEOUT=${TEST_TIMEOUT:-300}
trap '[ -n "${KEEP:-}" ] || rm -rf "${M:?}"' EXIT
[ -e $ROOT/.tmp/heavy4.lock ] || touch $ROOT/.tmp/heavy4.lock
cap() { flock $ROOT/.tmp/heavy4.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout ${CAP_T:-600} env TMPDIR=$TMPDIR "$@"; }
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
L0S="l0-5 l0-6 l0-7 l0-8"
unit() { tag=$1; shift; local d rc out=""
  : > $M/unit-$tag.fails
  for d in "$@"; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    grep -E 'FAIL|Failed|failed|rror' $M/unit-$tag-$d.log | grep -vE '^[0-9]+ (passed|failed)|0 failed' | sed "s/^/$d: /" | sort -u >> $M/unit-$tag.fails
    [ $rc -ne 0 ] && out="$out $d(exit $rc)"
  done
  [ -z "$out" ] && echo PASS || echo "FAIL:$out"; }
GR="rd50 probe/ps probe/sf publish/ share/sh1-flow share/sh51 share/sh6"
l2() { tag=$1; groups=$2
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror|ERROR' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; : > $M/l2-$tag.fails; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh $groups > $M/l2-$tag.run.log 2>&1)
  grep -E '^FAIL' $M/l2-$tag.run.log | sed 's/^FAIL //' | sort > $M/l2-$tag.fails
  grep -E '^commands:' $M/l2-$tag.run.log | tail -1
  rm -f $M/l2-$tag; }
if [ -z "${SKIP_BASE:-}" ]; then
echo "base L0 [$L0S]: $(unit base $L0S)"; sed 's/^/    /' $M/unit-base.fails | cut -c1-200
echo "base L2 ($GR): $(l2 base "$GR")"; sed 's/^/    /' $M/l2-base.fails
fi
run() { n=$1; f=$M/$2; o=$3; nw=$4
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $L0S)
  new0=$(comm -13 $M/unit-base.fails $M/unit-$n.fails)
  if [ -n "$new0" ]; then echo "$n: killed by L0 ($r): $(echo "$new0" | head -4 | tr '\n' ';' | cut -c1-300)"; mv $f.orig $f; return; fi
  r2=$(l2 $n "$GR")
  new2=$(comm -13 $M/l2-base.fails $M/l2-$n.fails)
  case "$r2" in BUILD*) echo "$n: L0 no new fail ($r); L2 $r2";; *)
    if [ -n "$new2" ]; then echo "$n: L0 no new fail; killed by L2: $(echo "$new2" | tr '\n' ' ')"; else echo "$n: SURVIVED (L0 $r same as base; L2 $r2 same as base)"; fi;; esac
  mv $f.orig $f; }
CO=cli/lib/Compiler.roc; SQ=cli/lib/ShareQueue.roc; SM=cli/lib/Smoke.roc; PS=cli/lib/ProbeShare.roc; PF=cli/lib/ProbeShareFlow.roc; PU=cli/lib/Publish.roc; PFL=cli/lib/PublishFlow.roc
# M1 Compiler.is_official: a nightly only (a release by the tag form is refused)
run M1 $CO 'is_official = |id| Compiler.kind(id) != Local' 'is_official = |id| Compiler.kind(id) == Nightly'
# M2 ShareQueue filter 3: the twin is not accepted
run M2 $SQ '!((Compiler.is_official(fact.compiler.id) or PinOrder.plain_of(fact.compiler.id).is_ok()) and fact.compiler.recorded)' '!(Compiler.is_official(fact.compiler.id) and fact.compiler.recorded)'
# M3 ShareQueue filter 3: recorded not needed for a release (only a nightly or twin must be recorded)
run M3 $SQ '!((Compiler.is_official(fact.compiler.id) or PinOrder.plain_of(fact.compiler.id).is_ok()) and fact.compiler.recorded)' '!((Compiler.kind(fact.compiler.id) == Release or ((Compiler.kind(fact.compiler.id) == Nightly or PinOrder.plain_of(fact.compiler.id).is_ok()) and fact.compiler.recorded)))'
# M4 Smoke row 5: no recorded check
run M4 $SM '!(Compiler.is_official(k.nightly) and x.recorded.contains(k.nightly))' '!Compiler.is_official(k.nightly)'
# M5 ProbeShare.shareable: a release is not shareable
run M5 $PS 'shareable = |id| Compiler.is_official(id) or PinOrder.plain_of(id).is_ok()' 'shareable = |id| Compiler.kind(id) == Nightly or PinOrder.plain_of(id).is_ok()'
# M6 closure_request: the releases sorted by text, not by version
run M6 $PS 'sort_with(|a, b| PinOrder.by_version(a, b))' 'sort_with(|a, b| ProbeShare.by_text(a, b))'
# M7 closure_request: window order plain, releases, twins
run M7 $PS 'windows = [window(releases), window(plain), window(twins)]' 'windows = [window(plain), window(releases), window(twins)]'
# M8 closure_request: twins window first
run M8 $PS 'windows = [window(releases), window(plain), window(twins)]' 'windows = [window(twins), window(releases), window(plain)]'
# M9 ProbeShareFlow.recorded!: a release is not looked up
run M9 $PF 'tags = facts.stored.map(|f| f.nightly).keep_if(|id| Compiler.is_official(id) or Pin.plain_of(id).is_ok())' 'tags = facts.stored.map(|f| f.nightly).keep_if(|id| Compiler.kind(id) == Nightly or Pin.plain_of(id).is_ok())'
# M10 ProbeShareFlow domain: a release is not in the domain (a bot row does not stop it)
run M10 $PF 'domain = stored.map(|f| f.nightly).keep_if(|id| Compiler.is_official(id) or Pin.plain_of(id).is_ok())' 'domain = stored.map(|f| f.nightly).keep_if(|id| Compiler.kind(id) == Nightly or Pin.plain_of(id).is_ok())'
# M11 Publish.goes: a listed twin does not go
run M11 $PU 'goes = |id, listed| Compiler.is_official(id) or Publish.twin_listed(id, listed)' 'goes = |id, listed| Compiler.is_official(id)'
# M12 Publish.facts over 500: the oldest facts go whatever the kind (a release can be dropped)
run M12 $PU 'if $left > 0 and Compiler.kind(f.nightly) != Release {' 'if $left > 0 {'
# M13 Publish.facts over 500: the newest nightlies are dropped (not the oldest)
run M13 $PU '$kept.take_last(Publish.max_facts).map(wire)' '$kept.take_first(Publish.max_facts).map(wire)'
# M14 Publish.facts over 500: releases are dropped first (kind test inverted)
run M14 $PU 'if $left > 0 and Compiler.kind(f.nightly) != Release {' 'if $left > 0 and Compiler.kind(f.nightly) == Release {'
# M15 PublishFlow sent: a release is not counted as sent
run M15 $PFL 'sent = units.keep_if(|f| Publish.goes(f.nightly, listed)).len()' 'sent = units.keep_if(|f| Compiler.kind(f.nightly) == Nightly or Publish.twin_listed(f.nightly, listed)).len()'
# Gap tests (research/slice-269d3-revert/gap/). `mutate.sh gap`: each must pass on the unchanged copy and fail on its mutant.
# L0: gap/Gap3Test.roc (driver gap/l0-gap.roc): M2, M8, M11, M13. L2: gap/cases/probe/gap-m10-share-release-bot: M10.
gapcase() { # tag: build the L2 app on the current copy and run the gap case
  rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/probe $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  (cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' ')
  rm -f $M/l2-$1; }
gapmut() { # tag file old new : L0 gap on the mutant
  cp $M/$2 $M/$2.orig
  rep $M/$2 "$3" "$4" || echo "$1 DID NOT APPLY"
  echo "gap $1 on mutant: $(unit gap$1 l0-gap): $(grep -c . $M/unit-gap$1.fails) failure lines"
  mv $M/$2.orig $M/$2; }
if want gap; then
  cp $R/gap/Gap3Test.roc $M/tests/unit/; cp $R/gap/l0-gap.roc $M/tests/unit/l0-gap.roc
  echo "gap L0 on unchanged copy: $(unit gapbase l0-gap)"; cat $M/unit-gapbase.fails | cut -c1-200
  gapmut M2 $SQ '!((Compiler.is_official(fact.compiler.id) or PinOrder.plain_of(fact.compiler.id).is_ok()) and fact.compiler.recorded)' '!(Compiler.is_official(fact.compiler.id) and fact.compiler.recorded)'
  gapmut M8 $PS 'windows = [window(releases), window(plain), window(twins)]' 'windows = [window(twins), window(releases), window(plain)]'
  gapmut M11 $PU 'goes = |id, listed| Compiler.is_official(id) or Publish.twin_listed(id, listed)' 'goes = |id, listed| Compiler.is_official(id)'
  gapmut M13 $PU '$kept.take_last(Publish.max_facts).map(wire)' '$kept.take_first(Publish.max_facts).map(wire)'
  [ -n "${BAKE:-}" ] && { rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/probe $M/gapcases/
    cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-bake > $M/l2-bake.build.log 2>&1
    (cd $M && UPDATE=1 CASES=$M/gapcases L2BIN=$M/l2-bake cap tests/commands/run.sh > $M/gap-bake.log 2>&1)
    cp -a $M/gapcases/probe/. $R/gap/cases/probe/; rm -f $M/l2-bake; }
  echo "gap M10 on unchanged copy: $(gapcase g0)"
  cp $M/$PF $M/$PF.orig
  rep $M/$PF 'domain = stored.map(|f| f.nightly).keep_if(|id| Compiler.is_official(id) or Pin.plain_of(id).is_ok())' 'domain = stored.map(|f| f.nightly).keep_if(|id| Compiler.kind(id) == Nightly or Pin.plain_of(id).is_ok())' || echo "M10 DID NOT APPLY"
  echo "gap M10 on mutant: $(gapcase g1)"
  mv $M/$PF.orig $M/$PF
fi
