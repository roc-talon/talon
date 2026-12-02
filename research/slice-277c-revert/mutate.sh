#!/bin/bash
# Slice 277c mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-277c. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy; `gap` checks the gap tests). One mutant at a time.
# Every roc run is capped (16G, no swap, 600 s) and holds the lock .tmp/heavy2.lock.
# Order for a mutant: L0 stage 1 (l0-15 l0-19); stage 2 (the older driver of the module, if the mutant lives); then one L2 build and the covering cases.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-277c
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "${M:?}"' EXIT
cap() { flock $ROOT/.tmp/heavy2.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "${M:?}" && mkdir -p "$M"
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
unit() { # tag drivers...: all must pass
  tag=$1; shift; local d rc
  for d in "$@"; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    if [ $rc -ne 0 ]; then echo "FAIL[$d](exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:|^FAIL|Failed' $M/unit-$tag-$d.log | tr -s ' ' | tr '\n' ';' | cut -c1-300)"; return; fi
  done
  echo "PASS"
}
# L2: tag, then the case filters (substring of the case path). One build, one run.
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" > $M/l2-$tag.run.log 2>&1)
  echo "$(grep -E '^(FAIL|commands:)' $M/l2-$tag.run.log | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}
L0A="l0-15 l0-19"
L2T="verify/ gc/ publish/ probe/ roc/ evidence/ install/ update/ add/ registry/ /sf2 /sf3"
L2P="$L2T"
run() { # name file old new "stage2 drivers" "L2 filters"
  n=$1; f=$M/$2; o=$3; nw=$4; s2=$5; l2f=$6
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $L0A)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0 stage 1: $r"; mv $f.orig $f; return; fi
  if [ -n "$s2" ]; then
    r=$(unit $n $s2)
    if [ "$r" != "PASS" ]; then echo "$n: killed by L0 stage 2 [$s2]: $r"; mv $f.orig $f; return; fi
  fi
  r2=$(l2 $n $l2f)
  echo "$n: L0 PASS [$L0A $s2]; L2 [$l2f]: $r2"
  mv $f.orig $f
}
MX=cli/lib/Matrix.roc; FA=cli/lib/Facts.roc; GC=cli/lib/Gc.roc; MG=cli/lib/Manage.roc; SR=cli/lib/SafeRoc.roc; PS=cli/lib/ProbeShare.roc; SQ=cli/lib/ShareQueue.roc; PF=cli/lib/PublishFlow.roc; PU=cli/lib/Publish.roc; EV=cli/lib/Evidence.roc; ST=cli/lib/Start.roc
if want base; then
  echo "base L0 [$L0A l0-5 l0-7 l0-8 l0-6 l0-12 l0-3]: $(unit base $L0A l0-5 l0-7 l0-8 l0-6 l0-12 l0-3)"
  echo "base L2 [$L2P]: $(l2 base $L2P)"
fi
# M1 Matrix.twin_rows: the fallback is per hash only (not per (hash, target))
run M1 $MX 'own(o) and o.hash == r.hash and o.target == r.target' 'own(o) and o.hash == r.hash' "l0-5" "$L2T"
# M2 Facts.twin_local: the fallback of local facts is per hash only
run M2 $FA 'o.hash == f.hash and o.target == f.target)' 'o.hash == f.hash)' "l0-5" "$L2T /verify/"
# M3 Facts.twin_local: a registry row of the twin (own) does not stop the plain local copy (the twin's own evidence is not first at any rank)
run M3 $FA 'and !on_held(x.local, f) and !on_held(x.own, f))' 'and !on_held(x.local, f))' "l0-5" "$L2T"
# M4 Facts.twin_local: plain BUILD facts (closure not empty) do not count for the twin
run M4 $FA 'PinOrder.same_id(f.nightly, plain) and !on_held(x.local, f)' 'PinOrder.same_id(f.nightly, plain) and f.closure.is_empty() and !on_held(x.local, f)' "l0-5" "$L2T"
# M5 Facts.load!: `own` is not passed on (the registry rows of the twin are not known to the load)
run M5 $FA 'Facts.twin_local({ held: id, local: acc, own: run.?own ?? [] })' 'Facts.twin_local({ held: id, local: acc, own: [] })' "l0-5" "$L2T"
# M6 Matrix.rank2: a twin key takes no plain rows (no twin_rows)
run M6 $MX 'from_answer = twins.fold(base, |acc, held| Matrix.twin_rows({ held, rows: acc })).keep_if(wanted)' 'from_answer = base.keep_if(wanted)' "l0-5" "$L2T"
# M7 Gc.toolchains `default`: the twin of the `default-roc` id is not kept (only the is_default row counts)
run M7 $GC 'Ok(default) => Pin.same_id(default, plain)' 'Ok(default) => Pin.same_id(default, plain) and Bool.False' "l0-7" "gc/ /sf3"
# M8 Gc.toolchains: a twin is not kept when its plain id is pinned (the plain id is not read)
run M8 $GC 'Ok(plain) => [row.id, plain]' 'Ok(_) => [row.id]' "l0-7" "gc/ /sf3"
# M9 Manage.kind_of: a twin is a release (the old bug)
run M9 $MG 'Pin.counts_as_nightly(id) or Pin.plain_of(id).is_ok()' 'Pin.counts_as_nightly(id)' "l0-3 l0-1" "roc/ /sf3"
# M10 Manage.row_doc: the twin row has no twin_of
run M10 $MG '} else if Pin.plain_of(row.id).is_ok() {' '} else if Pin.plain_of(row.id).is_ok() and Bool.False {' "l0-3 l0-1" "roc/ /sf3"
# M11 SafeRoc.held: a user-channel build has no note (only link, git, copy)
run M11 $SR 'note = if (run.on and (is_local(run.id) or Channel.user_parts(run.id).is_ok()))' 'note = if (run.on and is_local(run.id))' "l0-12" "probe/ /sf3"
# M12 ShareQueue.admit: a recorded twin is refused (filter 3 reads Compiler.kind only)
run M12 $SQ '(Compiler.kind(fact.compiler.id) == Nightly or PinOrder.plain_of(fact.compiler.id).is_ok()) and fact.compiler.recorded' 'Compiler.kind(fact.compiler.id) == Nightly and fact.compiler.recorded' "l0-8 l0-7" "probe/"
# M13 ProbeShare.closure_request: one window for all ids (a window holds 2 lines)
run M13 $PS 'windows = [window(ids.keep_if(|id| PinOrder.plain_of(id).is_err())), window(ids.keep_if(|id| PinOrder.plain_of(id).is_ok()))].keep_oks(|w| w)' 'windows = [window(ids)].keep_oks(|w| w)' "l0-7" "probe/ /sf3"
# M14 Publish.twin_listed: the list is not read (a twin goes whether listed or not)
run M14 $PU 'PinOrder.plain_of(id).is_ok() and listed.any(|one| PinOrder.same_id(one, id))' 'PinOrder.plain_of(id).is_ok()' "l0-6" "publish/"
# M15 PublishFlow: the list is read whenever a unit fact is stored (not only for a twin fact)
run M15 $PF 'Err(NotRead) if units.any(|f| Pin.plain_of(f.nightly).is_ok()) => twin_tags!(fx, input.run, roots)' 'Err(NotRead) if !units.is_empty() => twin_tags!(fx, input.run, roots)' "l0-6" "publish/"
# M16 Evidence.safe_line: the environment source names config.toml
run M16 $EV 'Env => "TALON_SAFE_ROC=1"' 'Env => "safe-roc = true in config.toml"' "l0-4" "evidence/ /sf3"
# M17 Start.offered!: the R-SO14 pick is no install for a run
run M17 $ST 'if (how.picked) { ..offer' 'if (how.picked and Bool.False) { ..offer' "" "install/ /sf3"
# Gap tests (research/slice-277c-revert/gap/): `mutate.sh gap` runs GapTwinTest (3 expects) on the unchanged copy (must pass), then on M2 (G1), M6 (G2), M16 (G3), each must fail.
# `mutate.sh gapm5` bakes the L2 gap case on the unchanged copy (BAKE=1; the baked files go back to gap/), runs it on the unchanged copy (must pass) and on M5 (must fail).
G=$ROOT/research/slice-277c-revert/gap
mutate_one() { # file old new tag drivers...
  local f=$M/$1 o=$2 nw=$3 tag=$4; shift 4
  cp $f $f.orig
  rep $f "$o" "$nw" || echo "$tag DID NOT APPLY"
  echo "gap on $tag: $(unit gap$tag "$@")"
  mv $f.orig $f
}
if want gap; then
  cp $G/GapTwinTest.roc $M/tests/unit/GapTwinTest.roc; cp $G/l0-gap.roc $M/tests/unit/l0-gap.roc
  echo "gap on unchanged copy: $(unit gapbase l0-gap)"
  mutate_one $FA 'o.hash == f.hash and o.target == f.target)' 'o.hash == f.hash)' M2 l0-gap
  mutate_one $MX 'from_answer = twins.fold(base, |acc, held| Matrix.twin_rows({ held, rows: acc })).keep_if(wanted)' 'from_answer = base.keep_if(wanted)' M6 l0-gap
  mutate_one $EV 'Env => "TALON_SAFE_ROC=1"' 'Env => "safe-roc = true in config.toml"' M16 l0-gap
fi
gapcase() { # tag: build the test app of the current copy, run the gap case
  rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $G/cases/registry $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  (cd $M && [ -n "${UPD:-}" ] && export UPDATE=1; cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' ')
  rm -f $M/l2-$1
}
if want gapm5; then
  if [ -n "${BAKE:-}" ]; then UPD="UPDATE=1" gapcase gu > /dev/null; cp -a $M/gapcases/registry/. $G/cases/registry/; fi
  echo "gapm5 on unchanged copy: $(gapcase g0)"
  cp $M/$FA $M/$FA.orig
  rep $M/$FA 'Facts.twin_local({ held: id, local: acc, own: run.?own ?? [] })' 'Facts.twin_local({ held: id, local: acc, own: [] })' || echo "M5 DID NOT APPLY"
  echo "gapm5 on M5: $(gapcase g1)"
  mv $M/$FA.orig $M/$FA
fi
