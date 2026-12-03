#!/bin/bash
# Slice 269c3 mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269c3. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all mutants; `base` runs the unchanged copy; `gap` checks the gap tests). One mutant at a time.
# Each roc run is capped (16G, no swap, 600 s) and holds a shared heavy lock (heavy, heavy2 or heavy3).
# Order for a mutant: L0 drivers l0-20 l0-6 l0-8 (a failing test that the base copy does not fail is a kill); then one L2 build and the 4 groups proxy/ setup/ consent/ outdated/ (a failing case that base does not fail is a kill).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
# Out of the copy: the 269d2 red cases (registry/rd30..rd36, norank/nr3), consent/dl3-rank4, proxy/px2-install (re-baked by another agent). The 22 old cases with a roc-lang/roc list read fail in base too; they count only when they fail differently (not tested: base set is subtracted).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269c3
R=$ROOT/research/slice-269c3-revert
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do [ -e $ROOT/.tmp/$n.lock ] || touch $ROOT/.tmp/$n.lock; flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout ${CAP_T:-600} env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
rm -rf $M/tests/commands/cases/registry/rd3[0-6]* $M/tests/commands/cases/norank/nr3* $M/tests/commands/cases/consent/dl3-rank4 $M/tests/commands/cases/proxy/px2-install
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
L0S="l0-20 l0-6 l0-8"
# unit tag drivers...: prints PASS, or the failing driver with the lines of its failures. The failing lines go to $M/unit-<tag>.fails (sorted) for the compare with base.
unit() {
  tag=$1; shift; local d rc out=""
  : > $M/unit-$tag.fails
  for d in "$@"; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    grep -E 'FAIL|Failed|failed|rror' $M/unit-$tag-$d.log | grep -vE '^[0-9]+ (passed|failed)|0 failed' | sed "s/^/$d: /" | sort -u >> $M/unit-$tag.fails
    [ $rc -ne 0 ] && out="$out $d(exit $rc)"
  done
  [ -z "$out" ] && echo PASS || echo "FAIL:$out"
}
L2G="proxy/ setup/ consent/ outdated/"
l2() { # tag: the failing case list goes to $M/l2-<tag>.fails
  tag=$1
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror|ERROR' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; : > $M/l2-$tag.fails; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh $L2G > $M/l2-$tag.run.log 2>&1)
  grep -E '^FAIL' $M/l2-$tag.run.log | sed 's/^FAIL //' | sort > $M/l2-$tag.fails
  echo "$(grep -E '^commands:' $M/l2-$tag.run.log | tail -1)"
  rm -f $M/l2-$tag
}
if want base || [ -n "${NEED_BASE:-1}" ]; then
  echo "base L0 [$L0S]: $(unit base $L0S)"; sed 's/^/    /' $M/unit-base.fails | cut -c1-200
  echo "base L2 ($L2G): $(l2 base)"; sed 's/^/    /' $M/l2-base.fails
fi
run() { # name file old new
  n=$1; f=$M/$2; o=$3; nw=$4
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $L0S)
  new0=$(comm -13 $M/unit-base.fails $M/unit-$n.fails)
  if [ -n "$new0" ]; then echo "$n: killed by L0 ($r): $(echo "$new0" | head -4 | tr '\n' ';' | cut -c1-300)"; mv $f.orig $f; return; fi
  r2=$(l2 $n)
  new2=$(comm -13 $M/l2-base.fails $M/l2-$n.fails)
  case "$r2" in BUILD*) echo "$n: L0 no new fail; L2 $r2";; *)
    if [ -n "$new2" ]; then echo "$n: L0 no new fail; killed by L2: $(echo "$new2" | tr '\n' ' ')"; else echo "$n: SURVIVED (L0 $r same as base; L2 $r2 same as base)"; fi;; esac
  mv $f.orig $f
}
CO=cli/lib/Compiler.roc; LA=cli/lib/Launch.roc; FE=cli/lib/Fetch.roc; TC=cli/lib/Toolchain.roc; OU=cli/lib/Outdated.roc; OF=cli/lib/OutdatedFlow.roc; RI=cli/lib/RocInstall.roc; RB=cli/lib/ResolveBase.roc
# M1 needs_times: the 2 tag forms of one nightly are 2 compilers (a nightly is a pair with itself)
run M1 $CO 'a.day == b.day and !Pin.same_id(a.id, b.id)' 'a.day == b.day'
# M2 needs_times: 2 nightlies of different days (not the same day)
run M2 $CO 'a.day == b.day and' 'a.day != b.day and'
# M3 newest_needs_times: every rank reads the times (not only rank 6)
run M3 $CO 'Ok({ rank: Newest, .. }) => Bool.True' 'Ok(_) => Bool.True'
# M4 Launch.newest_times!: reads always (not only when needs_times)
run M4 $LA 'newest_times! = |fx, roots, installed| if Compiler.needs_times(installed) {' 'newest_times! = |fx, roots, installed| if Bool.True {'
# M5 Fetch.unbundler: the held compiler is not the selected one
run M5 $FE 'held = if (x.selected.is_empty()) Err(None) else Ok(x.selected)' 'held = Err(None)'
# M6 Toolchain.range_pick: held is not used (releases first)
run M6 $TC 'Ok(id) if !id.is_empty() => Ok(id)' 'Ok(id) if !id.is_empty() and Bool.False => Ok(id)'
# M7 Outdated.range_of: held is not used
run M7 $OU 'Outdated.held_domain(x.domain, x.?held ?? "")' 'Outdated.held_domain(x.domain, "")'
# M8 OutdatedFlow: H of the last shown member with a pin (not the first)
run M8 $OF '.keep_oks(|m| m.locked.roc).first()' '.keep_oks(|m| m.locked.roc).last()'
# M9 OutdatedFlow: a release H in direct mode does not read the release list only
run M9 $OF 'Err(NotRead) if Pin.same_line(ctx.held, "0.0.0") and is_direct' 'Err(NotRead) if Bool.False and is_direct'
# M10 RocInstall.range_id!: `*` in direct mode reads the nightly list only
run M10 $RI $'plain = match run.req {\n\t\t\t\t\tAny => {' $'plain = match run.req {\n\t\t\t\t\tAny if Bool.False => {'
# M11 RocInstall.offer_line!: `lines` does not stop the named offer by its tag
run M11 $RI 'and PinOrder.is_stable(run.id) and !lines_read =>' 'and PinOrder.is_stable(run.id) =>'
# M12 ResolveBase.with_lines: not only a `*` range
run M12 $RB 'if (direct and star and loaded.selected.from == Range)' 'if (direct and loaded.selected.from == Range)'
# Gap tests (research/slice-269c3-revert/gap/). `mutate.sh gap`: each must pass on the unchanged copy and fail on its mutant.
# M5: gap/UnbundlerHeldGapTest.roc (driver gap/l0-gap.roc). M8: gap/cases/outdated/gap-m8-first-pin (BAKE=1 bakes its expect files on the unchanged copy first; read them).
gapcase() { # tag: build the L2 app on the current copy and run the gap case
  rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/outdated $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  (cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' ')
  rm -f $M/l2-$1
}
if want gap; then
  cp $R/gap/UnbundlerHeldGapTest.roc $M/tests/unit/; cp $R/gap/l0-gap.roc $M/tests/unit/l0-gap.roc
  echo "gap M5 on unchanged copy: $(unit gapbase l0-gap)"
  cp $M/$FE $M/$FE.orig
  rep $M/$FE 'held = if (x.selected.is_empty()) Err(None) else Ok(x.selected)' 'held = Err(None)' || echo "M5 DID NOT APPLY"
  echo "gap M5 on mutant: $(unit gapm5 l0-gap): $(grep -c . $M/unit-gapm5.fails) failure lines"
  mv $M/$FE.orig $M/$FE
  [ -n "${BAKE:-}" ] && { rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/outdated $M/gapcases/
    cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-bake > $M/l2-bake.build.log 2>&1
    (cd $M && UPDATE=1 CASES=$M/gapcases L2BIN=$M/l2-bake cap tests/commands/run.sh > $M/gap-bake.log 2>&1)
    cp -a $M/gapcases/outdated/. $R/gap/cases/outdated/; rm -f $M/l2-bake; }
  echo "gap M8 on unchanged copy: $(gapcase g0)"
  cp $M/$OF $M/$OF.orig
  rep $M/$OF '.keep_oks(|m| m.locked.roc).first()' '.keep_oks(|m| m.locked.roc).last()' || echo "M8 DID NOT APPLY"
  echo "gap M8 on mutant: $(gapcase g1)"
  mv $M/$OF.orig $M/$OF
fi
