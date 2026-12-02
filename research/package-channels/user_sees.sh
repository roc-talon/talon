#!/bin/sh
# What tln (a local build) prints for a prerelease, with `direct` and a local stub of the GitHub API that serves the cached basic-cli list.
# No request leaves the machine. Own HOME. user_sees.sh <tln binary>   (run from the repo root, in a capped scope)
set -u; root=$PWD/.tmp/package-channels; tln=$(readlink -f "$1"); mkdir -p "$root/stub/repos/roc-lang/basic-cli" "$root/stub/repos/o/onlypre" "$root/tlnhome" "$root/tlnproj"
python3 -I - "$root" <<'P'
import json,sys
r=sys.argv[1]; L=json.load(open(r+'/api/repos__roc-lang__basic-cli__releases__per_page__100.json'))
import os; os.makedirs(r+"/stub/repos/roc-lang/nightlies",exist_ok=True); json.dump(json.load(open(r+"/../roc-0.1.0/api/nightlies30.json")),open(r+"/stub/repos/roc-lang/nightlies/releases","w"))
json.dump(L,open(r+'/stub/repos/roc-lang/basic-cli/releases','w'))
json.dump([x for x in L if x['prerelease']],open(r+'/stub/repos/o/onlypre/releases','w'))
P
(cd "$root/stub" && exec python3 -I -m http.server 8973 --bind 127.0.0.1 >/dev/null 2>&1) & srv=$!; sleep 1
cd "$root/tlnproj"; printf 'package [] {}\n' > main.roc
run() { echo "\$ tln $*"; env -i PATH=/usr/bin:/bin HOME="$root/tlnhome" XDG_CACHE_HOME="$root/tlnhome/cache" XDG_CONFIG_HOME="$root/tlnhome/config" XDG_DATA_HOME="$root/tlnhome/data" TMPDIR="$root/tlnhome" TALON_REGISTRY=direct TALON_GITHUB_API=http://127.0.0.1:8973 DO_NOT_TRACK=1 CI=1 timeout 30 "$tln" "$@" 2>&1 | head -12; echo; }
run --version
run add o/onlypre
run add roc-lang/basic-cli@0.26.0-rc1
run add roc-lang/basic-cli@0.26.0-rc1 --platform
GITHUB_REPOSITORY=x; run add "https://github.com/roc-lang/basic-cli/releases/download/0.26.0-rc1/x.tar.zst"
kill $srv
