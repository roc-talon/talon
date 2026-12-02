#!/bin/bash
# Slice 277b2 mutation check. Mutants are made in a COPY of the tree under .tmp/mut-277b2 (deleted by a trap). The real tree is never written.
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy; `gap` runs the gap tests on base and on the failing mutants).
# Order for a mutant: L0 drivers l0-14 (SafeAgeTest) and l0-12 (SafeRocTest); then L2 narrow (sf20 to sf28); if it passes, L2 wide groups (verify/ update/ add/ registry/ probe/).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY"). Each roc run is capped (16G, no swap, 600 s) in a free heavy slot.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-277b2
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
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
unit() { # tag; runs l0-14 then l0-12
  tag=$1; local d
  for d in l0-14 l0-12; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    if [ $rc -ne 0 ]; then echo "FAIL $d (exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag-$d.log | tr -s ' ' | tr '\n' ';' | cut -c1-300)"; return; fi
  done
  echo PASS
}
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$out" > $M/l2-$tag.log
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
}
NARROW="verify/sf20 verify/sf21 verify/sf22 verify/sf25 verify/sf26 registry/sf23 probe/sf24 update/sf27 add/sf28"
WIDE="verify/ update/ add/ registry/ probe/"
if want base; then
  echo "base L0 (l0-14, l0-12): $(unit base)"
  echo "base L2 narrow: $(l2 base $NARROW)"
  echo "base L2 wide: $(l2 basew $WIDE)"
fi
run() {
  n=$1; f=$M/$2; o=$3; nw=$4
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n)
  if [ "$r" != PASS ]; then echo "$n: killed by L0: $r"; mv $f.orig $f; return; fi
  r2=$(l2 $n $NARROW)
  case "$r2" in *FAIL*|*"BUILD FAILED"*) echo "$n: L0 PASS; killed by L2 narrow: $r2"; mv $f.orig $f; return;; esac
  r3=$(l2 ${n}w $WIDE)
  echo "L0 PASS; L2 narrow [$r2]; L2 wide [$r3]" | sed "s/^/$n: /"
  mv $f.orig $f
}
NI=cli/lib/Nightlies.roc; SR=cli/lib/SafeRoc.roc; VF=cli/lib/VerifyFlow.roc; ST=cli/lib/Start.roc; IF=cli/lib/InstallFlow.roc; PF=cli/lib/PickFlow.roc; PRF=cli/lib/ProbeFlow.roc
# M1 gate_time: a twin uses its own time, not the time of its plain row
run M1 $NI 'Ok(found) => found.published_at' 'Ok(_) => r.published_at'
# M2 gate_time: a twin with no plain row in the list gets time 0 (not its own time)
run M2 $NI '		Err(_) => r.published_at
	}
	Err(NotTwin)' '		Err(_) => 0
	}
	Err(NotTwin)'
# M3 gate_time: the plain row is found by the exact id only (the other tag form of the same nightly is not seen)
run M3 $NI 'one.id == plain or Nightlies.same_nightly(one.id, plain)' 'one.id == plain'
# M4 SafeRoc.held: the source text of the consent text is made from the twin id, not the held id
run M4 $SR 'Base.rank_text({ id: run.id, rank: run.from })' 'Base.rank_text({ id, rank: run.from })'
# M5 VerifyFlow: the gate (check_pin) also runs on the mapped twin decision (order: map before the gate)
run M5 $VF 'safe = ResolveBase.safe_held!(fx, set, start.loaded, start.decision)?' 'safe = ResolveBase.safe_held!(fx, set, start.loaded, start.decision)?
		ResolveBase.check_pin(start.loaded, settings, safe.decision, Verify)?'
# M6 Start.refused: a refused mapped download has the plain text (no exit-13 text with `mapped by safe-roc`)
run M6 $ST '(_, Ok(m)) => Consent.mapped_refused({ id: run.held, source: m.text })' '(_, Ok(_)) => Consent.download_refused(run.held)'
# M7 Start.offered!: the offer is not made with safe Mapped (no ask by tag, no exit 10 for no twin)
run M7 $ST 'Ok(m) => Mapped(m.source)' 'Ok(_) => Off'
# M8 InstallFlow.finish!: the nightly move is not written as the plain id (SafeRoc.written dropped)
run M8 $IF 'after.nightly.map_ok(SafeRoc.written)' 'after.nightly'
# M9 PickFlow.held_nightly!: the nightly moves read the twin id, not the plain id
run M9 $PF 'held: SafeRoc.written(ready.setup.held ?? ""), snapshot' 'held: ready.setup.held ?? "", snapshot'
# M10 ProbeFlow.started!: the probe holds the unmapped decision (runs on the plain compiler)
run M10 $PRF 'HeldRoc.held!(fx, safe.request, prepared.loaded, safe.decision.held)?' 'HeldRoc.held!(fx, safe.request, prepared.loaded, prepared.decision.held)?'
# M11 VerifyFlow: the window of the closure query is the plain held pin
run M11 $VF 'window = match decision.held {' 'window = match start.decision.held {'
# Gap tests (research/slice-277b2-revert/gap/): they must pass on the unchanged copy and fail on the mutant.
if want gap; then
  cp $ROOT/research/slice-277b2-revert/gap/SafeAgeGapTest.roc $M/tests/unit/SafeAgeGapTest.roc
  cp $ROOT/research/slice-277b2-revert/gap/l0-gap.roc $M/tests/unit/l0-gap.roc
  gaprun() { cap "$ROC" test $M/tests/unit/l0-gap.roc --no-cache > $M/gap-$1.log 2>&1; echo "$1: gap exit $? $(grep -E '[0-9]+ (passed|failed)|rror' $M/gap-$1.log | tr -s ' ' | tr '\n' ';' | cut -c1-200)"; }
  gaprun base
  gm() { n=$1; f=$M/$NI; cp $f $f.orig; rep $f "$2" "$3" || echo "$n: DID NOT APPLY"; gaprun $n; mv $f.orig $f; }
  gm M2 '		Err(_) => r.published_at
	}
	Err(NotTwin)' '		Err(_) => 0
	}
	Err(NotTwin)'
  gm M3 'one.id == plain or Nightlies.same_nightly(one.id, plain)' 'one.id == plain'
fi
