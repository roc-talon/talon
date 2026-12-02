#!/bin/bash
# Slice 269a mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-269a. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 unit modules that cover it (a mini driver with only those modules); only when they pass, the L2 cases that cover it (`/rl` cases, one build of the L2 app).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY"). Not run: the L3 scenario compilers/rl8-pin-forms (needs the tln build).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269a
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }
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
# unit <tag> <modules...>: L0 mini driver with only these modules. Prints PASS, or FAIL with the first failing lines.
unit() {
  tag=$1; shift
  f=$M/tests/unit/mut-$tag.roc
  { echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }'; echo; for m in "$@"; do echo "import $m"; done; echo; echo 'main! = |_args| Ok({})'; } > $f
  cap "$ROC" test $f --no-cache > $M/unit-$tag.log 2>&1; rc=$?
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -m4 -E 'FAILED|failed|ERROR|expect|Expect' $M/unit-$tag.log | tr '\n' ' ' | cut -c1-300)"; fi
  rm -f $f
}
# l2 <tag> <filters...>: build the L2 app once, run the cases that match.
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}
UNITS_ALL="PinTest CompilerTest ManageTest MatrixTest EpochsTest NightliesTest LockedTest PublishTest"
if want base; then
  echo "base units: $(unit base $UNITS_ALL)"
  echo "base L2 (/rl): $(l2 base /rl)"
fi
# run <name> <file> <old> <new> "<unit modules>" "<l2 filters or empty>"
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; um=$5; lf=$6
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $um)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0 [$um]: $r"
  elif [ -n "$lf" ]; then r2=$(l2 $n $lf); echo "$n: L0 [$um] PASS; L2 [$lf]: $r2"
  else echo "$n: SURVIVED L0 [$um] (no L2 case)"; fi
  mv $f.orig $f
}
PO=cli/lib/PinOrder.roc; PI=cli/lib/Pin.roc; MA=cli/lib/Matrix.roc; EP=cli/lib/Epochs.roc; NI=cli/lib/Nightlies.roc; BA=cli/lib/Base.roc; PU=cli/lib/Publish.roc; MG=cli/lib/Manage.roc
T=$'\t'; NL=$'\n'
# M1 order_of: 2 ids of different lines have order Before (not Apart)
run M1 $PO "${T}${T}${T}_ => Apart${NL}${T}${T}}${NL}${T}}${NL}${NL}${T}## The order of \`order_of\` for a caller" "${T}${T}${T}_ => Before${NL}${T}${T}}${NL}${T}}${NL}${NL}${T}## The order of \`order_of\` for a caller" "PinTest CompilerTest MatrixTest" "/rl"
# M2 over_limit: patch bound off by one (2^25 itself is inside)
run M2 $PO 'v.patch() >= 33554432' 'v.patch() > 33554432' "PinTest CompilerTest" "/rl"
# M3 over_limit: major bound off by one (4095 is over)
run M3 $PO 'v.major() > 4095' 'v.major() >= 4095' "PinTest CompilerTest" "/rl"
# M4 is_release accepts a build part (0.1.0+x is a release)
run M4 $PO 'Ok(v) => v.pre_release().is_empty() and v.build().is_empty()' 'Ok(v) => v.pre_release().is_empty()' "PinTest CompilerTest LockedTest" "/rl"
# M5 Pin.newest: the line of the held compiler is not first
run M5 $PI 'first_ok([held, last(of_line(Stable)), last(of_line(Nightly)), last(users)])' 'first_ok([last(of_line(Stable)), held, last(of_line(Nightly)), last(users)])' "CompilerTest ManageTest PinTest" "/rl"
# M6 Manage.next_default: no held line (the removed default is not the first line)
run M6 $MG 'newest = |ids| Pin.newest({ ids, held: Ok(facts.removed), times: facts.times })' 'newest = |ids| Pin.newest({ ids, held: Err(None), times: facts.times })' "ManageTest" "/rl"
# M7 Matrix.covers: an id with no order to an end (Apart) is covered
run M7 $MA "${T}${T}_ => Bool.False${NL}${T}}${NL}${T}PinOrder.same_id(id, iv.from)" "${T}${T}_ => Bool.True${NL}${T}}${NL}${T}PinOrder.same_id(id, iv.from)" "MatrixTest" "registry/rl7"
# M8 Matrix.times_of: published_at 0 is a time
run M8 $MA 'domain.keep_if(|r| r.published_at != 0).map(' 'domain.map(' "MatrixTest" "registry/rl7"
# M9 Epochs.infer: a source may be of another line
run M9 $EP 'ctx.lines.get(p) == ctx.lines.get(r) and ' '' "EpochsTest" ""
# M10 Nightlies.prefix_of: a short version matches with no `.` boundary
run M10 $NI 'id.starts_with("${text}.")' 'id.starts_with(text)' "NightliesTest" "roc/rl5"
# M11 Nightlies.prefix_of: a full version can be a prefix
run M11 $NI 'if Semver.parse(text).is_ok() {' 'if Bool.False {' "NightliesTest" "roc/rl5"
# M12 Nightlies.read_asset: a -safe asset is taken
run M12 $NI ' and !name.ends_with("-safe${extension}")' '' "NightliesTest" ""
# M13 Base.load!: a bad pin stops every kind of load (not only Read, the proxy with no rank 1 or 2)
run M13 $BA 'if kind == Read {' 'if Bool.True {' "LockedTest" "/rl"
# M14 Publish.facts: every unit fact counts and goes (no official nightly filter)
run M14 $PU 'mine = Publish.units(input).keep_if(|f| PinOrder.is_nightly(f.nightly))' 'mine = Publish.units(input)' "PublishTest" "publish/rl1"
