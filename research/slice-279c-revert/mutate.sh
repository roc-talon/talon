#!/bin/bash
# Slice 279c mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-279c. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the L2 cases that cover it.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-279c
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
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
  [ $# -eq 0 ] && { echo "PASS (no L0 module)"; return; }
  f=$M/tests/unit/mut-$tag.roc
  { echo 'app [main!] { lib: "../../cli/lib/main.roc", records: "../../packages/records/main.roc" }'; echo; for m in "$@"; do echo "import $m"; done; echo; echo 'main! = |_args| Ok({})'; } > $f
  cap "$ROC" test $f --no-cache > $M/unit-$tag.log 2>&1; rc=$?
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -E '[0-9]+ (passed|failed)|compiler errors|Compilation failed|rror\(s\)|error:' $M/unit-$tag.log | tr -s ' ' | tr '\n' ';' | cut -c1-300) $(if ! grep -q "tests\? passed\|[0-9] failed" $M/unit-$tag.log; then tail -12 $M/unit-$tag.log | tr -s " \n" " " | cut -c1-500; fi)"; fi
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
# the L2 cases of 279c (pc10 to pc16)
L2ALL="publish/pc10 tool/pc11 x/pc12 init/pc13 registry/pc14 registry/pc15 registry/pc16"
UALL="RefTest LookupTest InitTest PublishTest IndexTest"
if want base; then
  echo "base L0: $(unit base $UALL)"
  echo "base L2: $(l2 base $L2ALL)"
fi
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; um=$5; lf=$6
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $um)
  if [ "$r" != "PASS" ] && [ "$r" != "PASS (no L0 module)" ]; then echo "$n: killed by L0 [$um]: $r"; mv $f.orig $f; return; fi
  if [ -z "$lf" ]; then echo "$n: L0 [$um] PASS; no L2 filter"; mv $f.orig $f; return; fi
  r2=$(l2 $n $lf); echo "$n: L0 [$um] PASS; L2 [$lf]: $r2"
  mv $f.orig $f
}
RF=cli/lib/Ref.roc; TF=cli/lib/ToolFlow.roc; IN=cli/lib/Init.roc; PB=cli/lib/Publish.roc; IX=cli/lib/Index.roc
# M1 Ref.form_of: `owner/repo/<shown>` is Full also in the scope Roc (tln roc has 2 parts only)
run M1 $RF '[_, _, _] if scope != Scope.Roc => Ok(Full)' '[_, _, _] => Ok(Full)' "RefTest LookupTest" "tool/pc11 x/pc12"
# M2 ToolFlow.release_list!: the list of the repo is not filtered to the own candidates (the bare asset of the same release stays)
run M2 $TF 'Ok(got) => { ..got, list: Index.of_name(got.list, facts.name) }' 'Ok(got) => got' "" "tool/pc11 x/pc12 registry/pc14 registry/pc15"
# M3 Init.github_list!: no filter by name (direct mode of init --platform)
run M3 $IN 'Ok(got) => Ok({ list: Index.of_name(got.list, facts.name), warnings: got.warnings })' 'Ok(got) => Ok({ list: got.list, warnings: got.warnings })' "InitTest" "init/pc13 registry/pc16"
# M4 ToolFlow.default_branch!: asks the API for `owner/repo/<shown>` (not the repo)
run M4 $TF 'url = "${facts.net.api}/repos/${repo_name}"' 'url = "${facts.net.api}/repos/${facts.name}"' "" "tool/pc11 x/pc12 registry/pc14 registry/pc15"
# M5 Init.is_full_name: a `.` in the owner is accepted (check 5 has no Ident.github_repo rule)
run M5 $IN 'is_full_name = |name| Ident.github_repo(name).is_ok() and !name.split_on("/").any' 'is_full_name = |name| name.split_on("/").len() >= 2 and !name.split_on("/").any' "InitTest" "init/pc13 registry/pc16"
# M6 Publish.with_published: `published` is the first member of details (not the last)
run M6 $PB 'Ok(Obj(members)) => Obj(members.append(member))' 'Ok(Obj(members)) => Obj(members.prepend(member))' "PublishTest" "publish/pc10"
# M7 Publish.with_published: an empty list adds `published: []` (the first package failed)
run M7 $PB 'if (runs.is_empty()) fail else {' 'if (Bool.False) fail else {' "PublishTest" "publish/pc10"
