#!/bin/bash
# Gap cases of the survivors M2, M3, M4 (slice 279c mutation check). Built in a COPY (.tmp/mut-279c-gap, deleted at the end). The case dirs are made here by a copy of pc11 and pc13 with a changed fixture.
# Order: bake the expected files on the unchanged copy (UPDATE=1), show how they differ from the case that they come from, run them (must pass), then run them on each mutant (must fail).
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd); M=$ROOT/.tmp/mut-279c-gap
. $ROOT/scripts/env.sh; export TMPDIR=$ROOT/.tmp/tmp; mkdir -p $TMPDIR
trap 'rm -rf "$M"' EXIT
cap() { flock $ROOT/.tmp/heavy.lock systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 env TMPDIR=$TMPDIR "$@"; }
rm -rf "$M" && mkdir -p "$M"
rsync -a --exclude=.tmp --exclude=.git --exclude=node_modules --exclude=.work --exclude=cloudflare-workers --exclude=research --exclude=conformance --exclude=.claude --exclude=docs "$ROOT/" "$M/"
C=$M/tests/commands/cases
H=AEVCB1CEes94BPmRU1bhqgPThmYHVZ1HUziniyVwbXLU
# G2 and G4 (tool): the page of acme/qux has a second package `other-<H>` in a newer release 3.0.0
cp -a $C/tool/pc11-tool-prefixed $C/tool/gapM2-tool-two-packages
cp -a $C/tool/pc11-tool-prefixed $C/tool/gapM4-tool-no-such-package
P=repos/acme/qux/releases%3Fper_page=100
python3 -I - "$C" "$H" <<'PY'
import sys
c, h = sys.argv[1:3]
for case in ("tool/gapM2-tool-two-packages", "tool/gapM4-tool-no-such-package"):
    p = f"{c}/{case}/fx/http/api.github.com/repos/acme/qux/releases%3Fper_page=100"
    s = open(p).read().rstrip("\n")
    assert s.startswith("[") and s.endswith("]")
    new = '{"tag_name":"3.0.0","draft":false,"prerelease":false,"published_at":"2026-09-01T12:00:00Z","assets":[{"name":"other-%s.tar.zst","size":1048576,"browser_download_url":"https://github.com/acme/qux/releases/download/3.0.0/other-%s.tar.zst"}]}' % (h, h)
    open(p, "w").write("[" + new + "," + s[1:] + "\n")
PY
sed -i 's#^tool install acme/qux/engine#tool install acme/qux/nope#' $C/tool/gapM4-tool-no-such-package/fx/commands
# G3 (init): the page of acme/mpf has a second package `other-<E>` in a newer release 0.2.0
cp -a $C/init/pc13-platform-prefixed $C/init/gapM3-platform-two-packages
python3 -I - "$C" <<'PY'
import sys
c = sys.argv[1]
e = "2U9LEQSTc2dyx3AKV5sBMbQ7873QE5sjM4TKstpWqYrC"
p = f"{c}/init/gapM3-platform-two-packages/fx/http/api.github.com/repos/acme/mpf/releases%3Fper_page=100"
s = open(p).read().rstrip("\n")
new = '{"tag_name":"0.2.0","draft":false,"prerelease":false,"published_at":"2026-09-01T12:00:00Z","assets":[{"name":"other-%s.tar.zst","size":1048576,"browser_download_url":"https://github.com/acme/mpf/releases/download/0.2.0/other-%s.tar.zst"}]}' % (e, e)
open(p, "w").write("[" + new + "," + s[1:] + "\n")
PY
build() { cap "$ROC" build $M/tests/commands/main.roc --no-cache --opt=dev --output=$M/l2-$1 > $M/l2-$1.build.log 2>&1; [ -x $M/l2-$1 ] || { echo "BUILD FAILED $(tail -3 $M/l2-$1.build.log | tr '\n' ' ')"; return 1; }; }
runcases() { (cd $M && L2BIN=$M/l2-$1 cap tests/commands/run.sh gapM2 gapM3 gapM4 2>&1 | grep -E '^(FAIL|commands:)' | sed 's/^FAIL //' | tr '\n' ' '); }
build base || exit 1
(cd $M && UPDATE=1 L2BIN=$M/l2-base cap tests/commands/run.sh gapM2 gapM3 gapM4 > $M/update.log 2>&1)
echo "--- baked vs source case (the lines that differ)"
for pair in "tool/gapM2-tool-two-packages tool/pc11-tool-prefixed" "tool/gapM4-tool-no-such-package tool/pc11-tool-prefixed" "init/gapM3-platform-two-packages init/pc13-platform-prefixed"; do
  set -- $pair; echo "## $1"; diff -r $C/$2/expect $C/$1/expect | cut -c1-260 | head -40
done
echo "unchanged: $(runcases base)"
mut() { python3 -I -c '
import sys
p,o,n=sys.argv[1:4]; s=open(p).read()
assert s.count(o)==1
open(p,"w").write(s.replace(o,n))' "$@"; }
m() { # name file old new
  cp $M/$2 $M/$2.orig; mut $M/$2 "$3" "$4" || { echo "$1: DID NOT APPLY"; mv $M/$2.orig $M/$2; return; }
  build $1 && echo "$1: $(runcases $1)"; mv $M/$2.orig $M/$2; rm -f $M/l2-$1
}
m M2 cli/lib/ToolFlow.roc 'Ok(got) => { ..got, list: Index.of_name(got.list, facts.name) }' 'Ok(got) => got'
m M3 cli/lib/Init.roc 'Ok(got) => Ok({ list: Index.of_name(got.list, facts.name), warnings: got.warnings })' 'Ok(got) => Ok({ list: got.list, warnings: got.warnings })'
m M4 cli/lib/ToolFlow.roc 'url = "${facts.net.api}/repos/${repo_name}"' 'url = "${facts.net.api}/repos/${facts.name}"'
echo "--- case files (copied to research/slice-279c-revert/gap/)"
rm -rf $ROOT/research/slice-279c-revert/gap; mkdir -p $ROOT/research/slice-279c-revert/gap
cp -a $C/tool/gapM2-tool-two-packages $C/tool/gapM4-tool-no-such-package $C/init/gapM3-platform-two-packages $ROOT/research/slice-279c-revert/gap/
