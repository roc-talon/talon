#!/bin/bash
# Slice 269d1 mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269d1. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds a shared heavy lock.
# Order for a mutant: L0 driver tests/unit/$L0 (SafeRocTest, which also holds the ConfigToml and ClosureRequest expects); if it passes, the L2 cases that cover the mutant.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269d1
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


L2D="registry/rd"
L2W="registry/ roc/"
if want base; then
  echo "base L0 [l0-18 l0-17]: $(unit base l0-18 l0-17)"
  echo "base L2 ($L2W): $(l2 base $L2W)"
fi
run() { # name file old new "L2 filters" l0-drivers
  n=$1; f=$M/$2; o=$3; nw=$4; l2f=$5; shift 5
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n "$@")
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0: $r"; mv $f.orig $f; return; fi
  r2=$(l2 $n $l2f); echo "$n: L0 PASS; L2 [$l2f]: $r2"
  mv $f.orig $f
}
LP=cli/lib/LogProof.roc; LC=cli/lib/LogCheck.roc; NI=cli/lib/Nightlies.roc; RT=cli/lib/RegistryToolchains.roc; RI=cli/lib/RocInstall.roc
run M1 $LP 'compiler_group = |x| if (PinOrder.is_release(x.tag)) "roc-lang/roc:' 'compiler_group = |x| if (Bool.False) "roc-lang/roc:' "$L2W" l0-18 l0-17
run M2 $LP 'x.leaf_ms > x.row_ms.to_i64_wrap()' 'x.leaf_ms >= x.row_ms.to_i64_wrap()' "$L2D" l0-17 l0-18
run M3 $LC 'times.find_first(|t| t.log_index == c.log_index)' 'times.find_first(|t| t.log_index != c.log_index)' "$L2D" l0-17 l0-18
run M4 $NI '(PinOrder.is_release(tag) and !PinOrder.over_limit(tag))' 'PinOrder.is_release(tag)' "$L2W" l0-18
run M5 $NI '.keep_if(|row| PinOrder.is_release(row.tag) and !mine' '.keep_if(|row| Bool.False and !mine' "$L2W" l0-18
run M6 $NI 'yanked.any(|t| t == id or Nightlies.same_nightly(t, id))' 'yanked.any(|t| t == id)' "$L2D" l0-17
run M7 $NI 'releases.keep_if(|r| !Nightlies.is_yanked(facts.yanked, r.id))' 'releases.keep_if(|r| !facts.yanked.contains(r.id))' "$L2D" l0-17
run M8 $NI 'all_yanked = |on| Fail.new(NoTuple,' 'all_yanked = |on| Fail.new(Integrity,' "$L2D" l0-17
run M9 $NI 'if (x.target.starts_with("windows_")) ".zip" else ".tar.gz"' 'if (Bool.False) ".zip" else ".tar.gz"' "$L2D" l0-17
run M10 $NI 'if !PinOrder.is_release(x.tag) or x.name == want {' 'if x.name == want {' "$L2D" l0-17
run M11 $RT '				_ => kept.yanked' '				_ => if (kept.rows.is_empty()) kept.yanked else Err(Missing)' "$L2D" l0-17 l0-18
run M12 $RT 'changed = set.is_ok() and set != kept.yanked and !rows.is_empty()' 'changed = Bool.False' "$L2D" l0-17
run M13 $RI 'lists = { ..domain, auto: domain.auto.keep_if(|one| !Nightlies.is_yanked(found.yanked, one)) }' 'lists = { ..domain, auto: domain.auto }' "$L2D" l0-17
run M14 $RI '!pick_text.starts_with("@") and !auto_twin and Nightlies.is_yanked' '!auto_twin and Nightlies.is_yanked' "$L2D" l0-17
run M15 $RI '						Nightlies.asset_check({ tag: row.tag, target, name: row.asset_name })?
						LogCheck.compiler!(fx, { roots, base: r.origin, offline: run.offline, env: run.env, config: config.log_key, row })?' '						LogCheck.compiler!(fx, { roots, base: r.origin, offline: run.offline, env: run.env, config: config.log_key, row })?
						Nightlies.asset_check({ tag: row.tag, target, name: row.asset_name })?' "$L2D" l0-17
