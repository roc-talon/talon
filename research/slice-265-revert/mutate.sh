#!/bin/bash
# Slice 265 mutation check (test agent, TW12). Same layout as research/slice-264-revert/mutate.sh.
# The mutants are made in a MIRROR under .tmp/slice-265-mut (a copy of cli/lib and the test files). The real cli/ and tests/ are never written (no stash, no restore needed; the trap deletes the mirror).
# Usage: mutate.sh [mutant names...]   (no argument: all; `base` runs the unchanged mirror). Each build and run is capped (16G, no swap, 600 s) and holds the shared heavy lock. One mutant at a time.
# Tests: L2 `registry/pf` `ladder/pf` `probe/pf`.
# Gap tests (slice 265, 2nd round): pf26, pf28, pf29 run in `ladder/pf` too.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/slice-265-mut
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }
rm -rf "$M" && mkdir -p $M/mut/cli $M/mut/tests $M/mut/worker
cp -r $ROOT/cli/lib $M/mut/cli/ && cp -r $ROOT/bot $M/mut/ && cp -r $ROOT/packages $M/mut/
cp -r $ROOT/tests/commands $M/mut/tests/ && rm -rf $M/mut/tests/commands/cases && cp -r $ROOT/tests/unit $M/mut/tests/ && cp $ROOT/worker/wrangler.toml $M/mut/worker/ && cp -r $ROOT/tests/fixtures $M/mut/tests/
WANT=" $* "
want() { [ "$WANT" = "  " ] || case "$WANT" in *" $1 "*) return 0;; *) return 1;; esac; }
T="registry/pf ladder/pf probe/pf"
rep() { # file old new
  O1="$2" N1="$3" python3 -I -c '
import os,sys
p=sys.argv[1]; s=open(p).read()
o,n=os.environ["O1"],os.environ["N1"]
if s.count(o)!=1: sys.exit(1)
open(p,"w").write(s.replace(o,n))' "$1"
}
summ() { grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' '; }
run() { # name file old new
  n=$1; f=$2; shift 2
  want $n || return
  d=$M/m-$n; rm -rf "$d"; cp -r $M/mut "$d"
  rep $d/$f "$@" || { echo "$n: DID NOT APPLY"; rm -rf "$d"; return; }
  cap "$ROC" build $d/tests/commands/main.roc --no-cache --opt=dev --output=$d/l2 > $d/build.log 2>&1
  [ -x $d/l2 ] || { echo "$n: L2 BUILD FAILED"; tail -5 $d/build.log; rm -rf "$d"; return; }
  echo "$n: L2 $(cd $ROOT && L2BIN=$d/l2 cap tests/commands/run.sh $T 2>&1 | summ)"
  # Round 2: L0 driver 2 (tests/unit/ProbefetchTest.roc is in it). `roc test` exits 0 on pass.
  cap "$ROC" test $d/tests/unit/l0-2.roc --no-cache > $d/l0.log 2>&1; l0rc=$?
  if [ $l0rc -eq 0 ]; then echo "$n: L0 l0-2 pass"; else echo "$n: L0 l0-2 FAIL (exit $l0rc): $(grep -m3 -E 'ProbefetchTest|✗|FAILED|failed' $d/l0.log | tr '\n' ' ' | cut -c1-200)"; fi
  rm -rf "$d"
}
if want base; then
  cap "$ROC" build $M/mut/tests/commands/main.roc --no-cache --opt=dev --output=$M/base-l2 > $M/base-build.log 2>&1
  echo "base L2: $(cd $ROOT && L2BIN=$M/base-l2 cap tests/commands/run.sh $T 2>&1 | summ)"
fi
LA=cli/lib/Ladder.roc; PF=cli/lib/ProbeFetch.roc; UN=cli/lib/UnitFlow.roc; LJ=cli/lib/LadderJudge.roc
# M1 UnitFlow.first! does not call ProbeFetch.fetch!
run M1 $UN 'ProbeFetch.fetch!(fx, fetching, entries)?' '{}'
# M2 the url of the entries stays ""
run M2 $UN 'url: Units.url_of({ walked: ctx.walked, node }),' 'url: "",'
# M3 offline fixed to False in the unit fetch
run M3 $UN 'fetching = ProbeFetch.run_of({ roots: ctx.roots, downloads: ctx.downloads, program: ctx.started.program })' 'fetching = { roots: ctx.roots, offline: Bool.False, downloader: Auto, program: ctx.started.program }'
# M4 the fetch lists all nodes (no Units.absent)
run M4 $PF 'gone = Units.absent({ nodes: needs.map(|n| n.node), listing: pkgs_listing!(fx, run) })' 'gone = needs.map(|n| n.node)'
# M5 LadderJudge.baseline keeps the old text (the unstarted branch is never taken)
run M5 $LA 'if unstarted and !ProbeFetch.program_here!(fx, facts.spec.program) {' 'if Bool.False {'
# M6 no baseline fetch in the run!/use! path (probe_member!)
run M6 $LA 'baseline_fetch!(fx, { roots: request.roots, downloads: request.downloads, program: pair.started.program }, { file: member.file, text: member.text })?' '{}'
# M6b no baseline fetch in the verify! path (verify_member!)
run M6b $LA 'baseline_fetch!(fx, { roots: request.roots, downloads: request.downloads, program: state.started.program }, { file: member.file, text: member.text })?' '{}'
# M7 a failure of the baseline fetch is ignored
run M7 $LA 'Err(fail) => return Err(fail)' 'Err(_) => {}'
# M8 (own) the recursive walk stops after one level
run M8 $LA '$level = ProbeFetch.unseen({ rows: before.concat(after), seen: $seen })' '$level = []'
# M9 (own) a hash is walked again (seen ignored; a cycle would not end)
run M9 $PF 'if (facts.seen.contains(need.node.hash) or found.any(|f| f.node.hash == need.node.hash)) found' 'if (found.any(|f| f.node.hash == need.node.hash)) found'
# M10 (own) --offline not passed to the baseline fetch
run M10 $LA 'fetching = ProbeFetch.run_of({ roots: run.roots, downloads: run.downloads, program: run.program })' 'fetching = { roots: run.roots, offline: Bool.False, downloader: Auto, program: run.program }'
# M11 (own) baseline-unstarted kind Internal (exit 1, not 18)
run M11 $LJ 'Fail.new(Environment, "the baseline check of' 'Fail.new(Internal, "the baseline check of'
# M12 (own) shown_path absolute (never relative to cwd)
run M12 $LA 'if (cwd != "" and file.starts_with("${cwd}/")) file.drop_prefix("${cwd}/") else file' 'file'
# M13 (own) program_here! says a missing program dir is "here" (a missing program is never found)
run M13 $PF '[Err(NotFound)] => Bool.False' '[Err(NotFound)] => Bool.True'
# M14 (own) the new dirs of the fetched level are not read (the walk never goes below the first fetched level)
run M14 $LA 'after = header_rows!(fx, run.roots, parts.gone)' 'after = []'
# M15 (own, round 2) run_of itself loses offline
run M15 $PF 'offline: facts.downloads.offline,' 'offline: Bool.False,'
