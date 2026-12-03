#!/bin/bash
# Slice 269d2 mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269d2. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all mutants; `base` is always run first; `gap` checks the gap tests). One mutant at a time.
# Each roc run is capped (16G, no swap, CAP_T s, default 600) and holds a shared heavy lock (heavy, heavy2 or heavy3). JOBS=4 and TEST_TIMEOUT=300 (the machine is loaded). A timeout is not a kill.
# Order for a mutant: L0 drivers l0-5 l0-8 l0-21 (a failing line that base does not fail is a kill); then one L2 build and the groups (a failing case that base does not fail is a kill).
# Groups: narrow = registry/rd3 norank/ setup/ init/it4 ; wide = narrow + proxy/ fetch/ (for mutants that may change other behaviour).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269d2
R=$ROOT/research/slice-269d2-revert
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
export JOBS=${JOBS:-4} TEST_TIMEOUT=${TEST_TIMEOUT:-300}
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
cap() { local n rc; while :; do for n in heavy heavy2 heavy3; do [ -e $ROOT/.tmp/$n.lock ] || touch $ROOT/.tmp/$n.lock; flock -n -E 200 $ROOT/.tmp/$n.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout ${CAP_T:-600} env TMPDIR=$TMPDIR "$@"; rc=$?; [ $rc -ne 200 ] && return $rc; done; sleep 5; done; }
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
L0S="l0-5 l0-8 l0-21"
unit() { # tag drivers...: PASS, or the failing drivers. Failing lines go to $M/unit-<tag>.fails (sorted).
  tag=$1; shift; local d rc out=""
  : > $M/unit-$tag.fails
  for d in "$@"; do
    cap "$ROC" test $M/tests/unit/$d.roc --no-cache > $M/unit-$tag-$d.log 2>&1; rc=$?
    grep -E 'FAIL|Failed|failed|rror' $M/unit-$tag-$d.log | grep -vE '^[0-9]+ (passed|failed)|0 failed' | sed "s/^/$d: /" | sort -u >> $M/unit-$tag.fails
    [ $rc -ne 0 ] && out="$out $d(exit $rc)"
  done
  [ -z "$out" ] && echo PASS || echo "FAIL:$out"
}
NARROW="registry/rd3 norank/ setup/ init/it4"
WIDE="$NARROW proxy/ fetch/"
l2() { # tag groups: failing cases go to $M/l2-<tag>.fails
  tag=$1; groups=$2
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror|ERROR' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; : > $M/l2-$tag.fails; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh $groups > $M/l2-$tag.run.log 2>&1)
  grep -E '^FAIL' $M/l2-$tag.run.log | sed 's/^FAIL //' | sort > $M/l2-$tag.fails
  echo "$(grep -E '^commands:' $M/l2-$tag.run.log | tail -1)"
  rm -f $M/l2-$tag
}
# base: the unchanged copy, with the wide groups (the fails of base are subtracted from every mutant)
echo "base L0 [$L0S]: $(unit base $L0S)"; sed 's/^/    /' $M/unit-base.fails | cut -c1-200
if want base || [ "$WANT" = "  " ] || [ -z "${SKIP_BASE:-}" ]; then
  echo "base L2 ($WIDE): $(l2 base "$WIDE")"; sed 's/^/    /' $M/l2-base.fails
fi
run() { # name groups file old new
  n=$1; g=$2; f=$M/$3; o=$4; nw=$5
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $L0S)
  new0=$(comm -13 $M/unit-base.fails $M/unit-$n.fails)
  if [ -n "$new0" ]; then echo "$n: killed by L0 ($r): $(echo "$new0" | head -4 | tr '\n' ';' | cut -c1-300)"; mv $f.orig $f; return; fi
  r2=$(l2 $n "$g")
  new2=$(comm -13 $M/l2-base.fails $M/l2-$n.fails)
  case "$r2" in BUILD*) echo "$n: L0 no new fail; L2 $r2";; *)
    if [ -n "$new2" ]; then echo "$n: L0 no new fail; killed by L2: $(echo "$new2" | tr '\n' ' ')"; else echo "$n: SURVIVED (L0 $r same as base; L2 $r2 same as base)"; fi;; esac
  mv $f.orig $f
}
TC=cli/lib/Toolchain.roc; NP=cli/lib/NoRankPure.roc; RI=cli/lib/RocInstall.roc; NR=cli/lib/NoRank.roc; RG=cli/lib/Registry.roc
# M1 Toolchain.newest_auto: a tie keeps the EARLIER id (no rev)
run M1 "$NARROW" $TC 'Pin.newest({ ids: facts.ids.rev(), held: Err(None), times: facts.times })' 'Pin.newest({ ids: facts.ids, held: Err(None), times: facts.times })'
# M2 Toolchain.start_note: the note also for a release pick
run M2 "$NARROW" $TC 'if !PinOrder.is_release(facts.id) and facts.releases.any(|r| candidate(r.id)) {' 'if facts.releases.any(|r| candidate(r.id)) {'
# M3 NoRankPure.pick: a project with facts takes the last id that suits (the evidence first, but not the newest)
run M3 "$NARROW" $NP 'Ok(newest(suits) ?? latest)' 'Ok(suits.last() ?? latest)'
# M4 RocInstall.latest!: a registry list falls back to GitHub (fall true)
run M4 "$WIDE" $RI 'source, fall: Bool.False }).map_ok(|got| { releases: got.releases, source: got.source, yanked: got.yanked })' 'source, fall: Bool.True }).map_ok(|got| { releases: got.releases, source: got.source, yanked: got.yanked })'
# M5 RocInstall.latest!: the built-in default down is the unread note (exit 0), not exit 15
run M5 "$WIDE" $RI 'Ok(_) => Err({ ..fail, message: Registry.no_flag_text(fail.message) })' 'Ok(_) => Ok(Err(Unread(fail.message)))'
# M6 RocInstall.latest!: a set registry down is the failure of setup (exit 15), not the note
run M6 "$WIDE" $RI 'Err(None) => Ok(Err(Unread(fail.message)))' 'Err(None) => return Err(fail)'
# M7 RocInstall.latest!: a yanked id can be chosen
run M7 "$WIDE" $RI 'allowed = Nightlies.not_yanked({ releases: found.releases, yanked: found.yanked })' 'allowed = found.releases'
# M8 RocInstall.log_check!: no log check (shared by offer_line!, NoRank.offer!)
run M8 "$WIDE" $RI 'LogCheck.compiler!(fx, { roots: facts.roots, base: r.origin, offline: facts.offline, env: facts.env, config: facts.log_key, row })' 'Ok({})'
# M9 RocInstall.offer_line!: `@latest` with a registry list does not hold the default
run M9 "$WIDE" $RI '(Registry(_), Err(_)) => run.id == "@latest"' '(Registry(_), Err(_)) => Bool.False'
# M10 Registry.no_flag_text: the text is not changed (it names the --registry flag)
run M10 "$NARROW" $RG 'text.replace_each("Use --registry direct, or", "Set TALON_REGISTRY=direct, or")' 'text'
# M11 NoRank.offer!: a yanked id is not skipped
run M11 "$WIDE" $NR 'nightly: switch.nightly, exclude }).auto.keep_if(|one| !Nightlies.is_yanked(found.yanked, one))' 'nightly: switch.nightly, exclude }).auto'
# M12 NoRank.offer!: direct reads the nightlies list only
run M12 "$WIDE" $NR 'both = Nightlies.list_lines!(fx,' 'both = Nightlies.list!(fx,'
# M13 NoRank.offer!: no log check of the pick
run M13 "$WIDE" $NR 'RocInstall.log_check!(fx, { via: found.via, rows: found.rows, id, system, roots, offline: run.offline, env: run.env, log_key: config.log_key })?' '{}'
# M14 NoRank.ensure!: does not pass downloads.list
run M14 "$WIDE" $NR 'list: consent.?list ?? Direct })?' 'list: Direct })?'
# M15 RocInstall.latest!: direct reads the nightlies list only (setup)
run M15 "$WIDE" $RI 'Direct => Nightlies.list_lines!(fx, { net, roots, now: real, offline: run.offline, host: system }).map_ok(' 'Direct => Nightlies.list!(fx, { net, roots, now: real, offline: run.offline, host: system }).map_ok('
# Gap tests (research/slice-269d2-revert/gap/). `mutate.sh gap`: each must pass on the unchanged copy and fail on its mutant.
# M1: gap/NewestTieGapTest.roc (driver gap/l0-gap.roc). M7: gap/cases/registry/gap-m7-setup-yanked (BAKE=1 bakes its expect files on the unchanged copy first; read them).
gapcase() { # tag: build the L2 app on the current copy and run the gap case
  rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/registry $M/gapcases/
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1
  [ -x $M/l2-$1 ] || { echo "BUILD FAILED"; return; }
  (cd $M && CASES=$M/gapcases L2BIN=$M/l2-$1 cap tests/commands/run.sh > $M/gap-run-$1.log 2>&1; grep -E '^(FAIL|commands:)' $M/gap-run-$1.log | tr '\n' ' ')
  rm -f $M/l2-$1
}
if want gap; then
  cp $R/gap/NewestTieGapTest.roc $M/tests/unit/; cp $R/gap/l0-gap.roc $M/tests/unit/l0-gap.roc
  echo "gap M1 on unchanged copy: $(unit gapbase l0-gap)"
  cp $M/$TC $M/$TC.orig
  rep $M/$TC 'Pin.newest({ ids: facts.ids.rev(), held: Err(None), times: facts.times })' 'Pin.newest({ ids: facts.ids, held: Err(None), times: facts.times })' || echo "M1 DID NOT APPLY"
  echo "gap M1 on mutant: $(unit gapm1 l0-gap): $(grep -c . $M/unit-gapm1.fails) failure lines"
  mv $M/$TC.orig $M/$TC
  [ -n "${BAKE:-}" ] && { rm -rf $M/gapcases && mkdir -p $M/gapcases && cp -a $R/gap/cases/registry $M/gapcases/
    cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-bake > $M/l2-bake.build.log 2>&1
    (cd $M && UPDATE=1 CASES=$M/gapcases L2BIN=$M/l2-bake cap tests/commands/run.sh > $M/gap-bake.log 2>&1)
    cp -a $M/gapcases/registry/. $R/gap/cases/registry/; rm -f $M/l2-bake; }
  echo "gap M7 on unchanged copy: $(gapcase g0)"
  cp $M/$RI $M/$RI.orig
  rep $M/$RI 'allowed = Nightlies.not_yanked({ releases: found.releases, yanked: found.yanked })' 'allowed = found.releases' || echo "M7 DID NOT APPLY"
  echo "gap M7 on mutant: $(gapcase g1)"
  mv $M/$RI.orig $M/$RI
fi
