#!/bin/bash
# Slice 279a mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-279a. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the same modules with the staged L0-A2
# (research/slice-279a/IdentHashText.roc.txt, appended to a copy of IdentTest as IdentStagedTest); if they still pass, the L2 cases (sm9-hash-text, ht1-zero-byte-asset).
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-279a
. $ROOT/scripts/env.sh
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
# the staged L0-A2 as a module of its own (a copy of IdentTest with the block appended)
sed 's/^IdentTest ::/IdentStagedTest ::/' $M/tests/unit/IdentTest.roc > $M/tests/unit/IdentStagedTest.roc
grep -v '^#   \|^# Staged\|^# Needs\|^# Stub\|^# Note on' $ROOT/research/slice-279a/IdentHashText.roc.txt | sed 's/^# `0x` is.*//' >> $M/tests/unit/IdentStagedTest.roc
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
  if [ $rc -eq 0 ]; then echo "PASS"; else echo "FAIL(exit $rc) $(grep -m4 -E 'FAILED|failed|ERROR|expect|Expect|rror' $M/unit-$tag.log | tr '\n' ' ' | cut -c1-300)"; fi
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
L2F="probe/sm9-hash-text index/ht1-zero-byte-asset"
if want base; then
  echo "base L0 [IdentTest IndexTest FetchTest PublishTest ClosureTest InitTest ProbesmokeTest ToolsplanTest ToolbinTest]: $(unit base IdentTest IndexTest FetchTest PublishTest ClosureTest InitTest ProbesmokeTest ToolsplanTest ToolbinTest)"
  echo "base L0 staged [IdentStagedTest]: $(unit basestaged IdentStagedTest)"
  echo "base L2: $(l2 base $L2F)"
fi
# run <name> <file> <old> <new> "<unit modules>" "<l2 filters or empty>"
run() {
  n=$1; f=$M/$2; o=$3; nw=$4; um=$5; lf=$6
  want $n || return
  cp $f $f.orig
  if ! rep $f "$o" "$nw"; then echo "$n: DID NOT APPLY"; mv $f.orig $f; return; fi
  r=$(unit $n $um)
  if [ "$r" != "PASS" ]; then echo "$n: killed by L0 [$um]: $r"; mv $f.orig $f; return; fi
  r1=$(unit ${n}s IdentStagedTest)
  if [ "$r1" != "PASS" ]; then echo "$n: L0 [$um] PASS; killed only by the staged L0-A2: $r1"; mv $f.orig $f; return; fi
  if [ -n "$lf" ]; then r2=$(l2 $n $lf); echo "$n: L0 and staged PASS; L2 [$lf]: $r2"
  else echo "$n: SURVIVED L0 [$um] and staged (no L2 case)"; fi
  mv $f.orig $f
}
ID=cli/lib/Ident.roc; IX=cli/lib/Index.roc; IN=cli/lib/Init.roc; TT=cli/lib/ToolsToml.roc; PS=cli/lib/ProbeSmoke.roc
U1="IdentTest FetchTest IndexTest PublishTest ClosureTest"
# M1 floor off by one: 32 characters are Short
run M1 $ID 'if (text.count_utf8_bytes() < 32) Err(Short)' 'if (text.count_utf8_bytes() <= 32) Err(Short)' "$U1" "$L2F"
# M2 no floor: the length is not checked before the decode (a short text is NotHash or decoded)
run M2 $ID 'if (text.count_utf8_bytes() < 32) Err(Short)' 'if (text.count_utf8_bytes() < 0) Err(Short)' "$U1" "$L2F"
# M3 Padded: the leading zero bytes are not stripped (a padded 44-char text is NotHash, no P1)
run M3 $ID 'all.drop_first(all.find_first_index(|b| b != 0) ?? all.len())' 'all' "$U1" "$L2F"
# M4 Padded carries the input text, not the roc text
run M4 $ID 'Ok(roc_text) => Err(Padded(roc_text))' 'Ok(roc_text) => Err(Padded(text))' "$U1" "$L2F"
# M5 of_url does not use hash_text (a padded or short hash is a release again)
run M5 $ID ' or Ident.hash_text(parsed.hash()).is_err()) Err(Foreign)' ') Err(Foreign)' "$U1" "$L2F"
# M6 is_package_name: the stem may be padded or short (only NotHash is refused)
run M6 $IX 'Ident.hash_text(name.drop_suffix(".tar.zst")).is_ok()' 'Ident.hash_text(name.drop_suffix(".tar.zst")) != Err(NotHash)' "$U1" "$L2F"
# M7 Init.platform_header!: a padded URL gets the old text P3, not P1
run M7 $IN 'Ident.padded_message(facts.url) ?? "${facts.url} is not a package release URL"' '"${facts.url} is not a package release URL"' "InitTest FetchTest" "$L2F"
# M8 ToolsToml.read_fields: a padded url gets the old text, not P1
T8="'\${url}' is not a release URL with a version and a hash"
run M8 $TT "Ident.padded_message(url) ?? \"$T8\"" "\"$T8\"" "ToolsplanTest ToolbinTest" "$L2F"
# M9 ProbeSmoke.read: a padded URL gets the old text P3
T9="'\${operand}' is not a release URL: it needs one version X.Y.Z (R-DI5)"
run M9 $PS "Ident.padded_message(operand) ?? \"$T9\"" "\"$T9\"" "ProbesmokeTest" "$L2F"
