#!/bin/bash
# Slice 269d2b mutation check (test agent). Mutants are made in a COPY of the tree under .tmp/mut-269d2b. The real tree is never written.
# Usage: mutate.sh [names...]  (no name: all; `base` always first; `gap` runs the gap cases). One mutant at a time.
# Every roc run is capped (16G, no swap, 600 s) and holds heavy4.lock. TMPDIR=.tmp/tmp-mut2b. Only the relevant L2 cases run (no L0: no mutant touches a pure function).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269d2b
R=$ROOT/research/slice-269d2b-revert
. $ROOT/scripts/env.sh
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp-mut2b; mkdir -p $TMPDIR
export JOBS=${JOBS:-4} TEST_TIMEOUT=${TEST_TIMEOUT:-300}
trap '[ -n "${KEEP:-}" ] || rm -rf "${M:?}"' EXIT
cap() { [ -e $ROOT/.tmp/heavy4.lock ] || touch $ROOT/.tmp/heavy4.lock; flock $ROOT/.tmp/heavy4.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout ${CAP_T:-600} env TMPDIR=$TMPDIR "$@"; }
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
CASES_REL="tool/rd38 tool/rd39 probe/rd40 probe/rd41 probe/rd42 probe/rd43 probe/ps14 probe/pc2-range probe/pc3-exclude probe/pc4-range-facts probe/pd1-downloads probe/rc24 probe/rc25 tool/tr1-rebuild tool/tr2-selected tool/ti3 tool/tu1"
l2() { # tag [cases]
  tag=$1; cs=${2:-$CASES_REL}
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(grep -E 'rror|ERROR' $M/l2-$tag.build.log | head -3 | tr '\n' ' ')"; : > $M/l2-$tag.fails; return; }
  (cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh $cs > $M/l2-$tag.run.log 2>&1)
  grep -E '^FAIL' $M/l2-$tag.run.log | sed 's/^FAIL //' | sort > $M/l2-$tag.fails
  echo "$(grep -E '^commands:' $M/l2-$tag.run.log | tail -1)"
  rm -f $M/l2-$tag
}
echo "base L2: $(l2 base)"; sed 's/^/    /' $M/l2-base.fails
run() { # name file old new
  n=$1; f=$M/$2; o=$3; nw=$4
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r2=$(l2 $n); new2=$(comm -13 $M/l2-base.fails $M/l2-$n.fails)
  case "$r2" in BUILD*) echo "$n: $r2";; *)
    if [ -n "$new2" ]; then echo "$n: killed by L2: $(echo "$new2" | tr '\n' ' ')"; else echo "$n: SURVIVED ($r2)"; fi;; esac
  mv $f.orig $f
}
TCF=cli/lib/ToolCompilerFlow.roc; TUF=cli/lib/ToolUpdateFlow.roc; PS=cli/lib/ProbeSearch.roc; PF=cli/lib/ProbeFlow.roc
run N1 $TCF 'offline: ctx.args.offline, registry: First(Err(Unset)) })?
			Ok(after(ctx))' 'offline: ctx.args.offline })?
			Ok(after(ctx))'
run N2 $TCF 'offline: ctx.args.offline, registry: First(Err(Unset)) })?
	match offer {' 'offline: ctx.args.offline })?
	match offer {'
run N3 $TUF 'for id in ids {
				_ = RocInstall.fetch_optional!(fx, { id, env: base.env, offline: args.offline, registry: $read })?
				$read = Later(Err(Unset))' 'for id in ids {
				_ = RocInstall.fetch_optional!(fx, { id, env: base.env, offline: args.offline, registry: $read })?
				$read = First(Err(Unset))'
run N4 $TUF 'registry: $read })?)
		$read = Later(Err(Unset))' 'registry: $read })?)
		$read = First(Err(Unset))'
run N5 $TUF 'var $read = First(Err(Unset))
			for id in ids {' 'var $read = Later(Err(Unset))
			for id in ids {'
run N6 $PS 'host, source, fall: Bool.False }' 'host, source, fall: Bool.True }'
run N7 $PS 'Ok(_) => { ..fail, message: Registry.no_flag_text(fail.message) }' 'Ok(_) => fail'
run N8 $PS 'Registry(r) => Registry({ ..r, kept: Bool.True, first: Bool.False })' 'Registry(r) => Registry({ ..r, kept: Bool.False, first: Bool.False })'
run N9 $PS 'got.releases.keep_if(|r| Pin.same_line(r.id, "0.0.0") == stable)' 'got.releases'
run N10 $PS 'got = if (stable) Nightlies.list_stable!(fx, list_facts)? else Nightlies.list!(fx, list_facts)?' 'got = Nightlies.list!(fx, list_facts)?'
run N11 $PS 'Nightlies.not_yanked({ releases: got.releases.keep_if(|r| Pin.same_line(r.id, "0.0.0") == stable), yanked: got.yanked })' 'got.releases.keep_if(|r| Pin.same_line(r.id, "0.0.0") == stable)'
run N12 $PS 'list: kept(run.?list ?? Direct) })' 'list: Direct })'
run N13 $PF '		{
			list,
			roots: request.roots,' '		{
			roots: request.roots,'
run N14 $PF 'env: request.net.registry, config: loaded.config.registry, offline: request.offline, kept: Bool.False })?' 'env: request.net.registry, config: Err(Unset), offline: request.offline, kept: Bool.False })?'
