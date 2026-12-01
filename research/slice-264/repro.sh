#!/usr/bin/env bash
# Slice 264 repro: `tln add` with no roc on PATH, in fresh isolated dirs.
# Usage: research/slice-264/repro.sh <run-dir-name> [tln-args...]   (default: add lukewilliamboswell/roc-parser)
# Optional: PRE=<script> runs in the isolated env before tln (to build a state). TLN=<path> overrides the binary.
set -u
WD=$(cd "$(dirname "$0")/../.." && pwd)
R=$WD/.tmp/slice-264/${1:?run name}; shift
TLN=${TLN:-$WD/.tmp/readme/bin/tln}
rm -rf "$R"; mkdir -p "$R"/{home,cache,data,config,roccache,tmp,proj,bin}
# a PATH with the basic tools only, no roc
for t in env sh bash cat ls mkdir rm cp mv uname chmod date git curl wget tar zstd xz gzip sha256sum sha1sum mktemp; do p=$(command -v $t) && ln -sf "$p" "$R/bin/$t"; done
export HOME=$R/home XDG_CACHE_HOME=$R/cache XDG_DATA_HOME=$R/data XDG_CONFIG_HOME=$R/config ROC_CACHE_DIR=$R/roccache TMPDIR=$R/tmp CI=1 NO_COLOR=1
export PATH=$R/bin
unset GITHUB_TOKEN GH_TOKEN
[ -n "${PRE:-}" ] && . "$PRE"
cat > "$R/proj/main.roc" <<'ROC'
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.Stdout

main! = |_args| {
	Stdout.line!("Hello, World!")?
	Ok({})
}
ROC
cd "$R/proj"
[ $# -eq 0 ] && set -- add lukewilliamboswell/roc-parser
if [ -n "${STRACE:-}" ]; then
  /usr/bin/strace -f -e trace=execve -o "$R/strace.txt" "$TLN" "$@" >"$R/out.txt" 2>"$R/err.txt"
else
  "$TLN" "$@" >"$R/out.txt" 2>"$R/err.txt"
fi
echo "exit $?" >>"$R/err.txt"
cat "$R/out.txt" "$R/err.txt"
