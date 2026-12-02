#!/bin/bash
# Slice 277b mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-277b. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds a shared heavy lock.
# Order for a mutant: L0 driver tests/unit/l0-12.roc (SafeRocTest, which also holds the ConfigToml and ClosureRequest expects); if it passes, the L2 cases that cover the mutant.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-277b
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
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
  tag=$1
  cap "$ROC" test $M/tests/unit/l0-12.roc --no-cache > $M/unit-$tag.log 2>&1; rc=$?
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag.log | tr -s ' ' | tr '\n' ';' | cut -c1-300)"; fi
}
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}
SF="proxy/sf11 proxy/sf12 proxy/sf13 proxy/sf14 proxy/sf15 proxy/sf18 roc/sf16 roc/sf19"
WIDE="$SF roc/ proxy/"
if want base; then
  echo "base L0: $(unit base)"
  echo "base L2 (sf + roc/ proxy/): $(l2 base $WIDE)"
fi
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; lf=$5
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0 [l0-12]: $r"; mv $f.orig $f; return; fi
  if [ -z "$lf" ]; then echo "$n: L0 PASS; no L2 filter"; mv $f.orig $f; return; fi
  r2=$(l2 $n $lf); echo "$n: L0 PASS; L2 [$lf]: $r2"
  mv $f.orig $f
}
SR=cli/lib/SafeRoc.roc; CT=cli/lib/ConfigToml.roc; CR=cli/lib/ClosureRequest.roc; PX=cli/lib/Proxy.roc; RI=cli/lib/RocInstall.roc
# M1 SafeRoc.switch: config over env (the source label swaps too)
run M1 $SR 'match (facts.env, facts.config) {' 'match (facts.config, facts.env) {' "$SF"
# M2 SafeRoc.map: rank 2 (ROC_TOOLCHAIN) is mapped (only rank 1 is named)
run M2 $SR 'named = sel.rank == Argument or sel.rank == Env' 'named = sel.rank == Argument' "$WIDE"
# M3 SafeRoc.default_to_set: the default is the installed twin id, not the plain id
run M3 $SR 'Err(Unset) => Ok(SafeRoc.written(run.installed))' 'Err(Unset) => Ok(run.installed)' "$SF"
# M4 SafeRoc.update_pick: rows with no twin do not stop (the plain newest is installed)
run M4 $SR 'Err(_) => Err(NoTwin(newest.id))' 'Err(_) => Ok({ default: newest.id, install: newest.id })' "$SF"
# M5 ConfigToml: the issue of a wrong type of safe-roc is dropped (no exit 19)
run M5 $CT '.concat(safe_roc.issues)' '' "$SF"
# M6 ClosureRequest: the plain window comes before the twin window
run M6 $CR '[window].concat(plain)' 'plain.concat([window])' "$SF"
# M7 Proxy.choose!: the map is not made before the PATH check (the first select is not mapped)
run M7 $PX 'first = mapped_try!(fx, run.safe, run.facts.installed, Base.select({ pin: run.pin, facts: run.facts }))?' 'first = Base.select({ pin: run.pin, facts: run.facts })' "$WIDE"
# M8 Proxy.install_missing!: a refused mapped twin has the text of Proxy.missing
run M8 $PX 'if (run.mapped.is_ok()) Err(SafeRoc.missing({ id: run.id, rank: run.rank })) else' 'if (run.mapped.is_ok() and run.id == "") Err(SafeRoc.missing({ id: run.id, rank: run.rank })) else' "$SF"
# M9 RocInstall.named_offer!: a 404 of the twin tag is the plain NoMatch, not no_twin
run M9 $RI 'Err(NotFound) => return Err(run.absent ?? Nightlies.failure(NoMatch(run.id)))' 'Err(NotFound) => return Err(Nightlies.failure(NoMatch(run.id)))' "$SF"
# M10 Proxy.offered_install!: the install for a run is not for_run (a twin sets no default)
run M10 $PX '{ ..offer, ctx: { ..offer.ctx, for_run: Bool.True } }' '{ ..offer, ctx: { ..offer.ctx, for_run: Bool.False } }' "$SF"
# M11 Proxy.choose!: the second select (with the PATH file, rank 7) is not mapped. EQUIVALENT: go! maps the chosen selection again (`mapped!(fx, safe, installed, plain)`), and the map of a twin is the twin.
run M11 $PX 'Ok(file) => mapped_try!(fx, run.safe, run.facts.installed, Base.select({ pin: run.pin, facts: { ..run.facts, path: Ok(file.id) } }))?' 'Ok(file) => Base.select({ pin: run.pin, facts: { ..run.facts, path: Ok(file.id) } })' "$WIDE"
