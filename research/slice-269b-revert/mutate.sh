#!/bin/bash
# Slice 269b mutation check (test agent, TW12). Mutants are made in a COPY of the tree under .tmp/mut-269b. The real tree is never written (the trap deletes the copy).
# Usage: mutate.sh [names...]   (no name: all; `base` runs the unchanged copy). One mutant at a time. Each roc run is capped (16G, no swap, 600 s) and holds the shared heavy lock.
# Order for a mutant: the L0 modules that cover it (a mini driver with only those modules); if they pass, the L2 cases that cover it.
# A mutant is one literal text replacement in one file (it must occur exactly once, else "DID NOT APPLY").
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
M=$ROOT/.tmp/mut-269b
. $ROOT/scripts/env.sh
# The pinned compilers: the CLI nightly (ROC) and the Worker nightly (ROC_WORKER, not used by these tests).
export ROC=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-13-03dce41/roc
export ROC_WORKER=$ROOT/cloudflare-workers/.cache/nightlies/nightly-2026-11-27-f79ae91/roc
export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap '[ -n "${KEEP:-}" ] || rm -rf "$M"' EXIT
NL=$'\n'; TB=$'\t'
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
RG9="registry/rg9-add-full-down registry/rg9-closure-429 registry/rg9-closure-503 registry/rg9-default-down registry/rg9-install-note registry/rg9-later-down registry/rg9-list-then-closure registry/rg9-login-down registry/rg9-logout-down registry/rg9-outdated-note registry/rg9-set-down registry/rg9-short-down registry/rg9-toolchains-down registry/rg9-upgrade-list-then-closure"
L0ALL="ReleasesTest ToolchainTest ConsentTest ProxyTest ToolTest ToolCompilerTest GcTest"
L2ALL="roc/ri1-install-unlisted roc/ri2-install-unlisted-no-consent roc/ri3-digest-mismatch roc/ri4-first-seen-other registry/ri5-listed-hash-fails registry/ri6-list-fails registry/ri7-named-nightly-unlisted roc/ri8-auto-never-github proxy/ri9-pin-release roc/ri11-use roc/ri14-direct-release-list roc/ri15-snapshot-log roc/ri16-windows-zip roc/ri17-no-asset-windows-arm64 cache/ri18-files-v2 roc/cv1-pins roc/up1-update roc/us1-use registry/rg9-toolchains-down registry/rg9-upgrade-list-then-closure cache/cv1-view"
if want base; then
  echo "base L0: $(unit base $L0ALL)"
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
NI=cli/lib/Nightlies.roc; TC=cli/lib/Toolchain.roc; RI=cli/lib/RocInstall.roc; PN=cli/lib/Pin.roc; NF=cli/lib/NightlyFlow.roc; CLN=cli/lib/Clean.roc
# M1 equal_asset: a PREFIX of the name matches (`roc-<target>-<tag>` then anything). The guard in `read_asset` takes the same prefix, so the first form of this mutant (only the `==` changed) is equivalent: it was run first and is noted in RESULT.md.
run M1 $NI 'Obj(ps) if text_field(ps, "name") == want => read_asset(want, extension, item)' 'Obj(ps) if text_field(ps, "name").starts_with("roc-${Nightlies.target(host)}-${tag}") => read_asset("roc-${Nightlies.target(host)}-${tag}", extension, item)' "ReleasesTest" "roc/ri1-install-unlisted roc/ri16-windows-zip roc/ri17-no-asset-windows-arm64"
# M2 stable_releases: a page that is no JSON array is skipped, not BadPage
run M2 $NI 'read_stable(facts.host, doc))))'"$NL$TB$TB$TB$TB"'_ => Err(BadPage(n))' 'read_stable(facts.host, doc))))'"$NL$TB$TB$TB$TB"'_ => Ok(found)' "ReleasesTest" "roc/ri14-direct-release-list"
# M3 Nightlies.order: the releases are in text order, not version order (0.10.0 before 0.9.0)
run M3 $NI 'match PinOrder.by_version(a.id, b.id) {' 'match Text.compare(a.id, b.id) {' "ReleasesTest ToolchainTest" "roc/ri14-direct-release-list roc/cv1-pins"
# M4 Toolchain.domain: a prerelease is in `auto` (it must be named)
run M4 $TC 'chosen = |id| !PinOrder.is_prerelease(id) and !PinOrder.over_limit(id) and' 'chosen = |id| !PinOrder.over_limit(id) and' "ToolchainTest ReleasesTest" "roc/ri8-auto-never-github roc/ri14-direct-release-list"
# M5 Toolchain.domain: with the switch off no release is in `auto` (the old empty domain)
run M5 $TC '(facts.nightly or !Pin.counts_as_nightly(id))' 'facts.nightly' "ToolchainTest ReleasesTest" "roc/ri14-direct-release-list"
# M6 named_source: a list that was not read counts as "not listed" (Github)
run M6 $NI 'Unread(fail) => Err(fail)' 'Unread(_) => Ok(Github(Nightlies.repo_of(facts.id) ?? "roc-lang/nightlies"))' "ReleasesTest" "registry/ri6-list-fails roc/ri1-install-unlisted registry/ri7-named-nightly-unlisted"
# M7 named_offer!: the row seen once with the source `registry` is not checked (no exit 16 for "listed before, gone now")
run M7 $RI 'if run.registry and from_registry {' 'if run.registry and from_registry and Bool.False {' "ReleasesTest" "roc/ri1-install-unlisted roc/ri3-digest-mismatch roc/ri4-first-seen-other registry/ri5-listed-hash-fails registry/ri7-named-nightly-unlisted"
# M8 named_offer!: the first-seen row is written before the consent (not after)
run M8 $RI '	item = Roots.item(run.roots, Item.Toolchain(run.id))'"$NL$TB"'ctx = { roots: run.roots, net, now: run.now, published_at: release.published_at' '	match first {'"$NL$TB$TB"'Ok(l) => match Facts.record!(fx, { roots: run.roots, listed: l }) {'"$NL$TB$TB$TB"'_ => {}'"$NL$TB$TB"'}'"$NL$TB$TB"'Err(None) => {}'"$NL$TB"'}'"$NL$TB"'item = Roots.item(run.roots, Item.Toolchain(run.id))'"$NL$TB"'ctx = { roots: run.roots, net, now: run.now, published_at: release.published_at' "ReleasesTest" "roc/ri2-install-unlisted-no-consent roc/ri1-install-unlisted"
# M9 list_of!: no fall back of R-RG9 by default (a list-only command, `outdated`, list then closure, loses the fall back)
run M9 $NI 'source: facts.source, fall: facts.?fall ?? Bool.True })' 'source: facts.source, fall: facts.?fall ?? Bool.False })' "ReleasesTest" "$RG9"
# M10 NightlyFlow.listed!: a compiler download keeps the R-RG9 fall back (it must not)
run M10 $NF 'source: ResolveBase.list_first(request), fall: Bool.False })' 'source: ResolveBase.list_first(request), fall: Bool.True })' "ReleasesTest" "registry/rg9-toolchains-down registry/rg9-upgrade-list-then-closure"
# M11 list_lines!: a failed release list stops the run (it must give the note and go on with the nightlies)
run M11 $NI 'fx.err!("${Nightlies.releases_note(fail.message)}\n")'"$NL$TB$TB$TB$TB"'([], Bool.False)' 'return Err(fail)' "ReleasesTest" "roc/ri14-direct-release-list roc/cv1-pins roc/up1-update"
# M12 Pin.has_source: the gate lets a `git-*` build pass
run M12 $PN 'has_source = |id| Pin.counts_as_nightly(id) or PinOrder.is_stable(id)' 'has_source = |id| Pin.counts_as_nightly(id) or PinOrder.is_stable(id) or id.starts_with("git-")' "ConsentTest ProxyTest ToolTest ToolCompilerTest" "proxy/ri9-pin-release roc/us1-use"
# M13 Clean.list_asks: `cache list` does not count files-v2
run M13 $CLN ' or Text.last_segment(one.path) == "files-v2")' ')' "GcTest" "cache/ri18-files-v2 cache/cv1-view"
