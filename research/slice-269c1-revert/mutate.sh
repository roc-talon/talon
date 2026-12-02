#!/bin/bash
# Slice 269c1 mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269c1. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds a shared heavy lock.
# Order for a mutant: L0 driver tests/unit/$L0 (SafeRocTest, which also holds the ConfigToml and ClosureRequest expects); if it passes, the L2 cases that cover the mutant.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269c1
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
# takes the first free heavy slot (heavy, heavy2, heavy3); flock exits 200 when all are busy
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
[ -n "${RC12:-}" ] || rm -rf $M/tests/commands/cases/roc/rc12-update-same-day-moves   # rc12 is being re-baked by another agent: left out of the copy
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
    if [ $rc -ne 0 ]; then echo "FAIL[$d](exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag-$d.log | tr -s ' ' | tr '\n' ';' | cut -c1-300)"; return; fi
  done
  echo "PASS"
}
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}

L2S="roc/ channels/ update/"
if want base; then
  echo "base L0 [l0-13 l0-1 l0-3]: $(unit base l0-13 l0-1 l0-3)"
  echo "base L2 ($L2S): $(l2 base $L2S)"
fi
run() { # name file old new l0-drivers
  n=$1; f=$M/$2; o=$3; nw=$4; shift 4
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n "$@")
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0: $r"; mv $f.orig $f; return; fi
  r2=$(l2 $n $L2S); echo "$n: L0 PASS; L2 [$L2S]: $r2"
  mv $f.orig $f
}
MU=cli/lib/ManageUpdate.roc; NI=cli/lib/Nightlies.roc; RI=cli/lib/RocInstall.roc; RM=cli/lib/RocManage.roc
# M1 line_step: a release default is not a base (Take): Nightly only
run M1 $MU 'Pin.line(current) == Nightly or PinOrder.is_release(current) =>' 'Pin.line(current) == Nightly =>' l0-13
# M2 line_step: the times do not reach the order (same-day nightlies)
run M2 $MU 'Pin.order({ a: facts.id, b: current, times: facts.times })' 'Pin.order({ a: facts.id, b: current, times: [] })' l0-13
# M3 line_note: a note also within a line (Stable, Stable)
run M3 $MU '(Stable, Nightly) => Ok(other_line_note(facts.default, "a release", facts.id))' '(Stable, _) => Ok(other_line_note(facts.default, "a release", facts.id))' l0-13
# M4 update_name: `stable` is not a name
run M4 $MU '[one] => if one == "nightly" or one == "stable" {' '[one] => if one == "nightly" {' l0-13 l0-1
# M5 Nightlies.step_from: a step counts all ids, not the line of the base
run M5 $NI 'auto = all.keep_if(|id| PinOrder.line(id) == PinOrder.line(b))' 'auto = all' l0-13 l0-3
# M6 RocInstall.offer_line!: `stable` does not keep only releases
run M6 $RI 'auto = if (stable) arranged.keep_if(|one| PinOrder.line(one) == Stable) else arranged' 'auto = arranged' l0-13
# M7 RocInstall.offer_line!: a step with a release base does not read the release list
run M7 $RI 'reads = (run.id == "@latest" and (stable or release_line)) or (Toolchain.needs_base(run.id) and step_line)' 'reads = (run.id == "@latest" and (stable or release_line))' l0-13
# M8 RocManage.update_fetch!: the check is not made (always install)
run M8 $RM 'match (facts.check)(picked, noted.times) {' 'match (if (picked == "") (facts.check)(picked, noted.times) else Take) {' l0-13
# M9 RocManage.update_fetch!: the check does not get the times
run M9 $RM 'match (facts.check)(picked, noted.times) {' 'match (facts.check)(picked, []) {' l0-13
# M10 RocManage.moved_default!: the word does not keep the default across lines
run M10 $RM 'Ok(current) if facts.word.is_ok() and ManageUpdate.line_note' 'Ok(current) if Bool.False and ManageUpdate.line_note' l0-13
