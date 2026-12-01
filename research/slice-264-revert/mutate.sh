#!/bin/bash
# Slice 264 mutation check (test agent, TW12). Same layout as research/slice-263-revert/mutate.sh.
# The mutants are made in a MIRROR under .tmp/slice-264-mut (a copy of cli/lib and the test files). The real cli/ and tests/ are never written (no stash, no restore needed; the trap deletes the mirror).
# Usage: mutate.sh [mutant names...]   (no argument: all; `base` runs the unchanged mirror). Each build and run is capped (16G, no swap, 600 s) and holds the shared heavy lock. One mutant at a time.
# Tests: L2 `registry/pf` (pf1 to pf9) and `probe/pf10`; L0 `l0-2.roc` (UnitsTest) for the mutants in Units.roc.
# A mutant is one or two literal text replacements in one file (each must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/slice-264-mut
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }
rm -rf "$M" && mkdir -p $M/mut/cli $M/mut/tests $M/mut/worker
cp -r $ROOT/cli/lib $M/mut/cli/ && cp -r $ROOT/bot $M/mut/ && cp -r $ROOT/packages $M/mut/
cp -r $ROOT/tests/commands $M/mut/tests/ && rm -rf $M/mut/tests/commands/cases && cp -r $ROOT/tests/unit $M/mut/tests/ && cp $ROOT/worker/wrangler.toml $M/mut/worker/ && cp -r $ROOT/tests/fixtures $M/mut/tests/
WANT=" $* "
want() { [ "$WANT" = "  " ] || case "$WANT" in *" $1 "*) return 0;; *) return 1;; esac; }
T="registry/pf probe/pf10"
rep() { # file old new [old2 new2]
  O1="$2" N1="$3" O2="${4:-}" N2="${5:-}" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
for o,n in [(os.environ["O1"],os.environ["N1"]),(os.environ["O2"],os.environ["N2"])]:
    if not o: continue
    if s.count(o)!=1: sys.exit(1)
    s=s.replace(o,n)
open(p,"w").write(s)' "$1"
}
summ() { grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' '; }
l0() { cap "$ROC" test $1/tests/unit/l0-2.roc --no-cache 2>&1 | grep -E '^\s+[0-9]+ (passed|failed)|All \(|ERROR' | head -5 | tr -s ' \n' ' '; }
run() { # name file old new [old2 new2]
  n=$1; f=$2; shift 2
  want $n || return
  d=$M/m-$n; rm -rf "$d"; cp -r $M/mut "$d"
  rep $d/$f "$@" || { echo "$n: DID NOT APPLY"; rm -rf "$d"; return; }
  cap "$ROC" build $d/tests/commands/main.roc --no-cache --opt=dev --output=$d/l2 > $d/build.log 2>&1
  [ -x $d/l2 ] || { echo "$n: L2 BUILD FAILED"; tail -5 $d/build.log; rm -rf "$d"; return; }
  echo "$n: L2 $(cd $ROOT && L2BIN=$d/l2 cap tests/commands/run.sh $T 2>&1 | summ)"
  case $f in cli/lib/Units.roc) echo "$n: L0 $(l0 $d)";; esac
  rm -rf "$d"
}
if want base; then
  cap "$ROC" build $M/mut/tests/commands/main.roc --no-cache --opt=dev --output=$M/base-l2 > $M/base-build.log 2>&1
  echo "base L2: $(cd $ROOT && L2BIN=$M/base-l2 cap tests/commands/run.sh $T 2>&1 | summ)"
  echo "base L0: $(l0 $M/mut)"
fi
PF=cli/lib/ProbeFetch.roc; PL=cli/lib/PickLoop.roc; UN=cli/lib/Units.roc
# M1 the fetch step is removed from PickLoop (the round starts the probes at once; the re-fetch of settle! stays)
run M1 $PL '	ProbeFetch.fetch!(fx, fetching, $entries)?' '	{}'
# M2 the fetch lists all nodes (no Units.absent filter)
run M2 $PF '		gone = Units.absent({ nodes: entries.map(|e| e.node), listing: pkgs_listing!(fx, run) })
		fetch_absent!' '		gone = entries.map(|e| e.node)
		fetch_absent!'
# M3 the fetch step also covers the pairs that the budget cut
run M3 $PL '	ProbeFetch.fetch!(fx, fetching, $entries)?' '	extra = match $specs.first() {
		Ok(s) => pairs.map(|p| { node: node_of(p), url: p.id, spec: s, compiler: "" })
		Err(_) => []
	}
	ProbeFetch.fetch!(fx, fetching, $entries.concat(extra))?'
# M4 unbundler Stop instead of Program(started.program)
run M4 $PF 'offline: run.offline, unbundler: Program(run.program),' 'offline: run.offline, unbundler: Choose({ selected: "", none: Stop }),'
# M5 offline is not passed to the fetch
run M5 $PF 'urls, offline: run.offline,' 'urls, offline: Bool.False,'
# M6 a failed fetch is ignored
run M6 $PF '			Err(fail) => return Err(fail)' '			Err(_) => {}'
# M7 B4: no re-fetch of a missing package dir
run M7 $PF '		again = bad.keep_if(|e| e.url != "" and gone.any(|g| g.hash == e.node.hash))' '		again = []'
# M8 B4: the re-fetch also for a missing program (every unstarted node counts as absent)
run M8 $PF '	gone = Units.absent({ nodes: bad.map(|e| e.node), listing })
	if gone.is_empty() {' '	gone = bad.map(|e| e.node)
	if gone.is_empty() {'
# M9 B4: the package dir is fetched more than once (a second failure fetches again before the failure)
run M9 $PF '					Ok(entry) => Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: Text.join(run.roots.pkgs, entry.node.hash), cause: Package }))
					Err(_) => check_program!' '					Ok(entry) => {
						fetch_absent!(fx, run, again)?
						Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: Text.join(run.roots.pkgs, entry.node.hash), cause: Package }))
					}
					Err(_) => check_program!'
# M10 B4: a missing program gives Internal (exit 1), no path
run M10 $PF 'else Err(Units.did_not_start({ node: entry.node, compiler: entry.compiler, path: program, cause: Program(entry.spec.compiler) }))' 'else Err(Fail.new(Internal, "a probe did not start"))'
# M11 (own) a second failure after the one re-fetch is ignored (the outputs stay, no exit 18)
run M11 $PF '			if bad2.is_empty() {
				Ok(merged)' '			if Bool.True {
				Ok(merged)'
# M12 (own) the failure kind is Internal, not Environment (exit 1, not 18)
run M12 $UN 'Fail.new(Environment, "the unit check of ${label(facts.node)} on ${facts.compiler} did not start' 'Fail.new(Internal, "the unit check of ${label(facts.node)} on ${facts.compiler} did not start'
# M13 (own) Units.absent is inverted (the nodes that HAVE a dir)
run M13 $UN '.keep_if(|node| !facts.listing.any(|entry| entry.is_dir and entry.name == node.hash))' '.keep_if(|node| facts.listing.any(|entry| entry.is_dir and entry.name == node.hash))'
# M14 (own) Units.absent counts a file with the name of the hash as a package
run M14 $UN '|entry| entry.is_dir and entry.name == node.hash))' '|entry| entry.name == node.hash))'
