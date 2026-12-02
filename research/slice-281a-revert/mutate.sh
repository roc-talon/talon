#!/bin/bash
# Slice 281a mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-281a. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the 4 L2 cases (tests/commands/run.sh q662).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-281a
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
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
  tag=$1; shift
  f=$M/tests/unit/mut-$tag.roc
  { echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }'; echo; for m in "$@"; do echo "import $m"; done; echo; echo 'main! = |_args| Ok({})'; } > $f
  cap "$ROC" test $f --no-cache > $M/unit-$tag.log 2>&1; rc=$?
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag.log | tr -s ' ' | tr '\n' ';' | cut -c1-300)"; fi
  rm -f $f
}
l2() {
  tag=$1; shift
  cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$tag > $M/l2-$tag.build.log 2>&1
  [ -x $M/l2-$tag ] || { echo "BUILD FAILED $(tail -3 $M/l2-$tag.build.log | tr '\n' ' ')"; return; }
  out=$(cd $M && L2BIN=$M/l2-$tag cap tests/commands/run.sh "$@" 2>&1)
  echo "$(echo "$out" | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' ')"
  rm -f $M/l2-$tag
}

L2F="q662"
if want base; then
  echo "base L0: $(unit base IdentTest IndexTest ClosureindexTest ClosureTest PublishTest RangesTest OutdatedTest PickTest AddTest FullnameTest)"
  echo "base L2: $(l2 base $L2F)"
fi
# run <name> <file> <old> <new> "<unit modules>"; then the 4 L2 cases (q662) when L0 passes
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; um=$5
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $um)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0 [$um]: $r"; mv $f.orig $f; return; fi
  r2=$(l2 $n $L2F); echo "$n: L0 [$um] PASS; L2 [$L2F]: $r2"
  mv $f.orig $f
}
ID=cli/lib/Ident.roc; IX=cli/lib/Index.roc; RG=cli/lib/Ranges.roc; CI=cli/lib/ClosureIndex.roc; PB=cli/lib/Publish.roc; FN=cli/lib/FullName.roc
T=$'\t'
IDU="IdentTest IndexTest ClosureindexTest ClosureTest PublishTest"
# M1 of_url: the version has no pre-release (`0.26.0`, not `0.26.0-rc1`)
run M1 $ID '("${final}-${pre}", ' '(final, ' "$IDU"
# M2 of_url: the pre-release stays in the group form (`{v}-rc1`), so rc and final are 2 groups
run M2 $ID '"${before}{v}${after.drop_prefix(suffix)}")' 'parsed.url_form())' "$IDU"
# M3 suffix_kind: `-rc1+b` (build metadata) is a pre-release
run M3 $ID 'else if suffix.starts_with("-") and !suffix.contains("+") {' 'else if suffix.starts_with("-") {' "$IDU"
# M4 suffix_kind: no semver check of the text after `-` (`-01`, `-`, `-a..b` are pre-releases)
run M4 $ID $'Ok(_) => PreRelease(pre)\n\t\tErr(_) => Refused' $'Ok(_) => PreRelease(pre)\n\t\tErr(_) => PreRelease(pre)' "$IDU"
# M5 Index.order: 2 pre-releases tie (input order), no semver precedence among them (`-beta.2` < `-beta.10`)
run M5 $IX '(Ok(x), Ok(y)) => x.order_relative_to(y)' $'(Ok(x), Ok(y)) => if (!x.pre_release().is_empty() and !y.pre_release().is_empty()) {\n\t\tSame\n\t} else {\n\t\tx.order_relative_to(y)\n\t}' "IndexTest PickTest AddTest"
run M5i $IX '(Ok(x), Ok(y)) => x.order_relative_to(y)' $'(Ok(x), Ok(y)) => if (!x.pre_release().is_empty() and !y.pre_release().is_empty()) {\n\t\tSame\n\t} else {\n\t\tx.order_relative_to(y)\n\t}' "IndexTest"
run M5p $IX '(Ok(x), Ok(y)) => x.order_relative_to(y)' $'(Ok(x), Ok(y)) => if (!x.pre_release().is_empty() and !y.pre_release().is_empty()) {\n\t\tSame\n\t} else {\n\t\tx.order_relative_to(y)\n\t}' "PickTest"
# M6 Ranges.admits: the empty list admits a pre-release again (only a range refuses it)
run M6 $RG 'Ok(version) if !version.pre_release().is_empty() => Bool.False' 'Ok(version) if !version.pre_release().is_empty() and !facts.ranges.is_empty() => Bool.False' "RangesTest OutdatedTest PickTest IndexTest AddTest FullnameTest ClosureTest"
# M7 Index.new_entry: the form is of the newest candidate (a pre-release too), no admission by the range
run M7 $IX 'match Index.newest_admitted({ list: facts.list, range: facts.range }) {' 'match (match facts.list { [] => Err(None), [first, .. as rest] => Ok(rest.fold(first, |best, c| if (c.published_at > best.published_at) c else best)) }) {' "IndexTest AddTest PickTest"
run M7i $IX 'match Index.newest_admitted({ list: facts.list, range: facts.range }) {' 'match (match facts.list { [] => Err(None), [first, .. as rest] => Ok(rest.fold(first, |best, c| if (c.published_at > best.published_at) c else best)) }) {' "IndexTest"
run M7p $IX 'match Index.newest_admitted({ list: facts.list, range: facts.range }) {' 'match (match facts.list { [] => Err(None), [first, .. as rest] => Ok(rest.fold(first, |best, c| if (c.published_at > best.published_at) c else best)) }) {' "PickTest"
run M7a $IX 'match Index.newest_admitted({ list: facts.list, range: facts.range }) {' 'match (match facts.list { [] => Err(None), [first, .. as rest] => Ok(rest.fold(first, |best, c| if (c.published_at > best.published_at) c else best)) }) {' "AddTest"
# M8 ClosureIndex.candidates: a Refused row is a candidate
run M8 $CI ' or Ident.url_kind(row.url) == Refused {' ' {' "ClosureindexTest ClosureTest"
# M9 Publish: a Refused tag is not refused (no exit 2)
run M9 $PB '(Refused, Ok(rest)) =>' '(Refused, Ok(rest)) if rest == "-zz" =>' "PublishTest"
# M10 FullName.closure_item: no selector keeps a pre-release row (the empty range list is not asked)
run M10 $FN '_ => Ranges.admits({ ranges: [], version: r.version })' '_ => Bool.True' "FullnameTest ClosureTest"
# M11 PickIndex.want_slots: new_entry gets "*" in place of the range of the want (a held rc does not move to a final)
run M11 cli/lib/PickIndex.roc 'Index.new_entry({ name, list: candidates_of(name).list, range: w.range })' 'Index.new_entry({ name, list: candidates_of(name).list, range: "=9.9.9" })' "PickTest OutdatedTest"
# M11 ran with the q662 L2 filter only. M11b: the same mutant with the whole update and add L2 trees (more cases), and M12 the second new_entry call of PickIndex (the header of a selector).
L2F="update add"
run M11b cli/lib/PickIndex.roc 'Index.new_entry({ name, list: candidates_of(name).list, range: w.range })' 'Index.new_entry({ name, list: candidates_of(name).list, range: "=9.9.9" })' "PickTest"
run M12 cli/lib/PickIndex.roc 'Index.new_entry({ name: f.name, list: cands, range: f.range })' 'Index.new_entry({ name: f.name, list: cands, range: "=9.9.9" })' "PickTest AddTest"
