#!/bin/bash
# Slice 279b mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-279b. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the L2 cases that cover it.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-279b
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
# the L2 cases of 279b (pf1 to pf9, pf7b, ht2, ad35-ingest)
L2ALL="add/pf1-named add/pf2-bare add/pf3-only update/pf4-own gc/pf5-keep publish/pf6-multi registry/pf7-add-prefixed registry/pf7b registry/pf8-offline-prefixed update/pf9-audit install/ht2-padded registry/ad35-ingest"
if want base; then
  echo "base L0: $(unit base IdentTest IndexTest ClosureindexTest ClosureTest PublishTest FullnameTest FetchTest GcTest AddTest AliasTest LookupTest PickTest RefTest)"
  echo "base L2: $(l2 base $L2ALL)"
fi
# run <name> <file> <old> <new> "<unit modules>" "<l2 filters>"; the L2 cases run when L0 passes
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
ID=cli/lib/Ident.roc; IX=cli/lib/Index.roc; FN=cli/lib/FullName.roc; CI=cli/lib/ClosureIndex.roc; AR=cli/lib/AuditResolve.roc; PB=cli/lib/Publish.roc; PF=cli/lib/PublishFlow.roc; CL=cli/lib/Closure.roc
# M1 Ident.hash keeps the prefix (cache dir packages/<H>, unbundle name <H>.tar.zst, Gc keep set)
run M1 $ID 'hash: parsed.hash(),' 'hash: "${parsed.prefix()}${parsed.hash()}",' "IdentTest IndexTest FetchTest GcTest" "add/pf1-named gc/pf5-keep"
# M2 Ident.shown: `roc-` is dropped also when nothing is left (`roc-` gives empty, not `roc`)
run M2 $ID 'if (cut.is_empty()) prefix else cut' 'cut' "IdentTest AliasTest LookupTest" "add/pf1-named"
# M3 Ident.of_url: the name of a prefixed URL is the bare `owner/repo`
run M3 $ID 'if (parsed.prefix().is_empty()) repo else "${repo}/${Ident.shown(parsed.prefix())}"' 'repo' "IdentTest IndexTest AliasTest" "add/pf1-named update/pf4-own"
# M4 Index.read_assets: 2 assets of one prefix give a candidate from the first (no P4)
run M4 $IX '|acc, prefix| match assets.keep_if(|a| a.prefix == prefix) {' '|acc, prefix| match assets.keep_if(|a| a.prefix == prefix).take_first(1) {' "IndexTest" "add/pf2-bare add/pf3-only"
# M5 Index.must_encode: `%` is a plain character (P7 does not fire for a `%` name)
run M5 $IX '"!$&'"'"'()*+,;=:@".to_utf8()' '"!$&'"'"'()*+,;=:@%".to_utf8()' "IndexTest" "add/pf2-bare"
# M6 Index.newest_admitted: no bare-first rule in a tie (the first asset wins)
run M6 $IX 'c.published_at > best.published_at or (c.published_at == best.published_at and c.ident.prefix.is_empty() and !best.ident.prefix.is_empty())' 'c.published_at > best.published_at' "IndexTest AddTest PickTest" "add/pf2-bare add/pf3-only"
# M7 FullName.closure_item: no bare-group rule in a tie (log_index decides)
run M7 $FN 'or (b.published_at == r.published_at and bare(b) and !bare(r)) or (b.published_at == r.published_at and bare(b) == bare(r) and b.log_index >= r.log_index)' 'or (b.published_at == r.published_at and bare(b) == bare(b) and b.log_index >= r.log_index)' "FullnameTest" "registry/pf7b registry/pf7-add-prefixed"
# M8 ClosureIndex.candidates: a 3-part name keeps all rows of the repo (also the rows of other prefixes)
run M8 $CI ' and (!prefixed or (Ident.of_url(row.url).map_ok(|i| (i.name ?? "").with_ascii_lowercased() == name) ?? Bool.False))' ' and (prefixed or !prefixed)' "ClosureindexTest ClosureTest FullnameTest" "registry/pf7-add-prefixed registry/pf8-offline-prefixed"
# M9 AuditResolve: a 3-part name has no pages (the old `[owner, repo]` rule)
run M9 $AR '|c| match Ident.github_repo(c.name) {' '|c| match (if (c.name.split_on("/").len() == 2) Ident.github_repo(c.name) else Err(NotGithub)) {' "" "update/pf9-audit"
# M10 Publish.assets: 2 assets of one prefix pass (P9 needs 3)
run M10 $PB 'if same.len() > 1 {' 'if same.len() > 2 {' "PublishTest" "publish/pf6-multi"
# M11 PublishFlow: the token is read again for each package (not one for all)
run M11 $PF '$token = Ok(sent.token)' '$token = Err(None)' "PublishTest" "publish/pf6-multi"
# M12 Closure.made_up: the made-up file name has no trailing base58 character
run M12 $CL '"https://talon.path/x${code}/1.0.0/x${code}x.tar.zst"' '"https://talon.path/x${code}/1.0.0/x${code}.tar.zst"' "ClosureTest" "install/ht2-padded"
